{ pipes of unix_events.py, base_subprocess.py and subprocess.py }

{ ConnectPipe and LogPipe stand here, before the Unix part, because the
  subprocess transport calls them; base_subprocess.py follows, on every
  system, and MakePipeTransport and the methods of the loop stand below,
  after the Unix part }
procedure ConnectPipe(Loop: TAsyncNetLoop; const Factory: IAsyncFactory;
  Fd: Integer; Reading: Boolean; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
var
  Waiter: IAsyncFuture;
begin
  Transport := nil;
  Protocol := Factory.Make;
  Waiter := Loop.CreateFuture;
  Transport := Loop.MakePipeTransport(Fd, Reading, Protocol, Waiter);
  try
    { until ConnectionMade was called }
    Await(Waiter);
  except
    Transport.Close;
    raise;
  end;
end;

procedure LogPipe(const Name: string; Fd: Integer;
  const Transport: IAsyncTransport; const Protocol: IAsyncProtocol);
begin
  LogDebug(Name + ' pipe ' + IntToStr(Fd) + ' connected: (' +
    Transport.Repr + ', ' + Protocol.Repr + ')');
end;

{ ---- base_subprocess.py, on every system ---- }

const
  { signal.SIGTERM and signal.SIGKILL, also on Windows }
  SIGTERM_ = 15;
  SIGKILL_ = 9;

type
  BaseSubprocessTransport = class;

  { WriteSubprocessPipeProto and ReadSubprocessPipeProto }
  TPipeProto = class(TAsyncProtocol)
  private
    FProc: BaseSubprocessTransport;
    FKeep: IInterface;
    FFd: Integer;
    FPipe: IAsyncTransport;
    FDisconnected: Boolean;
  public
    function Repr: string; override;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    procedure PauseWriting; override;
    procedure ResumeWriting; override;
    procedure DataReceived(const Data: RawByteString); override;
    procedure Abandoned; override;
  end;

  TProcCallKind = (pkMade, pkData, pkPipeLost, pkExited, pkLost);

  TProcCall = class(TAsyncCallable)
    Kind: TProcCallKind;
    Transport: BaseSubprocessTransport;
    Keep: IInterface;
    Protocol: IAsyncProtocol;
    Fd: Integer;
    Data: RawByteString;
    Exc: IAsyncExc;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  { base_subprocess.BaseSubprocessTransport. What differs between Unix
    and Windows stands in the protected virtual methods. }
  BaseSubprocessTransport = class(TNetTransport, IAsyncProcessTransport)
  private
    FProtocol: IAsyncProtocol;
    FPid: Integer;
    FReaped, FHasCode, FClosed, FFinished, FConnected, FGone: Boolean;
    FReturnCode: Integer;
    FExitWaiters: TAsyncFutureArray;
    FPending: array of IAsyncCallable;
    FHasPipe: array[0..2] of Boolean;
    { the ends of this process, until they are connected }
    FFds: array[0..2] of Integer;
    FPipes: array[0..2] of TPipeProto;
    FPipeKeep: array[0..2] of IAsyncProtocol;
    FWaiter: IAsyncFuture;
    procedure ConnectPipes;
    procedure Call(Kind: TProcCallKind; Fd: Integer = -1;
      const Data: RawByteString = ''; const Exc: IAsyncExc = nil);
    procedure PipeLost(Fd: Integer; const Exc: IAsyncExc);
    procedure TryFinish;
    procedure CallConnectionLost;
    procedure CheckProc;
    function Wait: Integer;
  protected
    procedure Exited(const Fut: IAsyncFuture);
    { starts the child and sets FPid and the ends of the pipes }
    procedure StartProc(const Args: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions); virtual; abstract;
    { watches the end of the child }
    procedure WatchChild; virtual; abstract;
    { ends the child }
    procedure KillProc; virtual; abstract;
    procedure DoSignal(Signum: Integer); virtual; abstract;
    { ends the child and waits for it; Abandon calls this }
    procedure ReapNow; virtual; abstract;
    { tells in debug mode that a child is killed that still runs }
    procedure LogKill; virtual; abstract;
    procedure WarnOpen; override;
    procedure Abandon; override;
  public
    constructor CreateProcess(ALoop: TAsyncNetLoop;
      const AProtocol: IAsyncProtocol; const Args: TStringArray;
      Shell: Boolean; const Opt: TAsyncProcOptions;
      const Waiter: IAsyncFuture; const Name: string);
    destructor Destroy; override;
    function Repr: string; override;
    procedure Close; override;
    function IsClosing: Boolean; override;
    procedure SetProtocol(const Protocol: IAsyncProtocol); override;
    function GetProtocol: IAsyncProtocol; override;
    function GetPid: Integer;
    function GetReturnCode(out Code: Integer): Boolean;
    function GetPipeTransport(Fd: Integer): IAsyncTransport;
    procedure SendSignal(Signum: Integer); virtual;
    procedure Terminate; virtual;
    procedure Kill; virtual;
  end;

function TPipeProto.Repr: string;
const
  Names: array[Boolean] of string = ('Write', 'Read');
begin
  Result := '<' + Names[FFd > 0] + 'SubprocessPipeProto fd=' +
    IntToStr(FFd) + ' pipe=';
  if FPipe <> nil then
    Result := Result + FPipe.Repr + '>'
  else
    Result := Result + 'None>';
end;

procedure TPipeProto.ConnectionMade(const Transport: IAsyncTransport);
{ the pipe is known only now }
begin
  FPipe := Transport;
end;

procedure TPipeProto.ConnectionLost(const Exc: IAsyncExc);
var
  Proc: BaseSubprocessTransport;
  Keep: IInterface;
begin
  { TryFinish looks at this }
  FDisconnected := True;
  Proc := FProc;
  Keep := FKeep;
  { let go first, as the two hold each other }
  FProc := nil;
  FKeep := nil;
  if Proc <> nil then
    Proc.PipeLost(FFd, Exc);
  Keep := nil;
end;

procedure TPipeProto.PauseWriting;
{ writing to stdin stops and goes on for the whole process }
begin
  if (FProc <> nil) and (FProc.FProtocol <> nil) then
    FProc.FProtocol.PauseWriting;
end;

procedure TPipeProto.ResumeWriting;
begin
  if (FProc <> nil) and (FProc.FProtocol <> nil) then
    FProc.FProtocol.ResumeWriting;
end;

procedure TPipeProto.DataReceived(const Data: RawByteString);
begin
  if FProc <> nil then
    { with the number of the stream }
    FProc.Call(pkData, FFd, Data);
end;

procedure TPipeProto.Abandoned;
begin
  FDisconnected := True;
  FProc := nil;
  FKeep := nil;
  FPipe := nil;
end;

procedure TProcCall.Invoke(const Fut: IAsyncFuture);
begin
  case Kind of
    pkMade: Protocol.ConnectionMade(Transport);
    pkData: Protocol.PipeDataReceived(Fd, Data);
    pkPipeLost: Protocol.PipeConnectionLost(Fd, Exc);
    pkExited: Protocol.ProcessExited;
    pkLost: Transport.CallConnectionLost;
  end;
end;

function TProcCall.Describe: string;
const
  Names: array[TProcCallKind] of string = ('ConnectionMade',
    'PipeDataReceived', 'PipeConnectionLost', 'ProcessExited',
    '_call_connection_lost');
begin
  Result := 'SubprocessProtocol.' + Names[Kind] + '()';
end;

constructor BaseSubprocessTransport.CreateProcess(ALoop: TAsyncNetLoop;
  const AProtocol: IAsyncProtocol; const Args: TStringArray;
  Shell: Boolean; const Opt: TAsyncProcOptions;
  const Waiter: IAsyncFuture; const Name: string);
var
  I: Integer;
  Fn: TAsyncFn;
begin
  FPid := -1;
  { so that the destructor does nothing when the start fails }
  FClosed := True;
  for I := 0 to 2 do
    FFds[I] := -1;
  inherited CreateNet(ALoop);
  FProtocol := AProtocol;
  { sets FPid and the ends of the pipes; may raise }
  StartProc(Args, Shell, Opt);
  FClosed := False;
  FWaiter := Waiter;
  if ALoop.Debug then
    LogDebug('process ' + PythonReprStr(Name) + ' created: pid ' +
      IntToStr(FPid));
  { the pipes are connected in a task, as that has to wait }
  Fn := AsyncFn(@ConnectPipes, 'BaseSubprocessTransport._connect_pipes');
  Fn.Keep := Self as IAsyncTransport;
  ALoop.CreateTask(Coro(Fn));
  { the end of the child may come at any time }
  WatchChild;
end;

function BaseSubprocessTransport.Repr: string;
var
  I: Integer;

  function PipeText(Fd: Integer): string;
  begin
    Result := '';
    if (FPipes[Fd] <> nil) and (FPipes[Fd].FPipe <> nil) then
      Result := FPipes[Fd].FPipe.Repr;
  end;

const
  Names: array[0..2] of string = ('stdin', 'stdout', 'stderr');
begin
  Result := '<' + ClassName;
  if FClosed then
    Result := Result + ' closed';
  if FPid >= 0 then
    Result := Result + ' pid=' + IntToStr(FPid);
  { a child that has ended shows its code }
  if FHasCode then
    Result := Result + ' returncode=' + IntToStr(FReturnCode)
  else if FPid >= 0 then
    Result := Result + ' running'
  else
    Result := Result + ' not started';
  for I := 0 to 2 do
    if PipeText(I) <> '' then
      Result := Result + ' ' + Names[I] + '=' + PipeText(I);
  Result := Result + '>';
end;

procedure BaseSubprocessTransport.ConnectPipes;
var
  I: Integer;
  T: IAsyncTransport;
  P: IAsyncProtocol;
  W: IAsyncFuture;
begin
  try
    for I := 0 to 2 do
      if FHasPipe[I] then
      begin
        FPipes[I] := TPipeProto.Create;
        FPipeKeep[I] := FPipes[I];
        FPipes[I].FProc := Self;
        FPipes[I].FKeep := Self as IAsyncTransport;
        FPipes[I].FFd := I;
        { stdin is written, the other two are read }
        ConnectPipe(FLoop, FixedFactory(FPipeKeep[I]), FFds[I], I > 0, T, P);
        if (FLoop <> nil) and FLoop.Debug then
          if I > 0 then
            LogPipe('Read', FFds[I], T, P)
          else
            LogPipe('Write', FFds[I], T, P);
        FFds[I] := -1;
      end;
    { closed in the meantime }
    if FLoop = nil then
      Exit;
    { connection_made first, then what came in the meantime }
    { what comes from now on goes to the loop at once }
    FConnected := True;
    Call(pkMade);
    for I := 0 to High(FPending) do
      CallSoon(FPending[I]);
    FPending := nil;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      { tell the one who waits in SubprocessExec }
      W := FWaiter;
      FWaiter := nil;
      if (W <> nil) and not W.Cancelled then
        W.SetExc(AsyncBoxCopy(E));
      Exit;
    end;
  end;
  W := FWaiter;
  FWaiter := nil;
  if (W <> nil) and not W.Cancelled then
    W.SetResult(JsonNull);
end;

procedure BaseSubprocessTransport.Call(Kind: TProcCallKind; Fd: Integer;
  const Data: RawByteString; const Exc: IAsyncExc);
var
  C: TProcCall;
  Fn: IAsyncCallable;
begin
  C := TProcCall.Create;
  Fn := C;
  C.Kind := Kind;
  C.Transport := Self;
  C.Keep := Self as IAsyncTransport;
  C.Protocol := FProtocol;
  C.Fd := Fd;
  C.Data := Data;
  C.Exc := Exc;
  { the protocol must hear of ConnectionMade first }
  if FConnected then
    CallSoon(Fn)
  else
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := Fn;
  end;
end;

procedure BaseSubprocessTransport.PipeLost(Fd: Integer;
  const Exc: IAsyncExc);
begin
  if FProtocol = nil then
    Exit;
  Call(pkPipeLost, Fd, '', Exc);
  TryFinish;
end;

procedure BaseSubprocessTransport.Exited(const Fut: IAsyncFuture);
begin
  if (FLoop <> nil) and FLoop.Debug then
    LogInfo(Repr + ' exited with return code ' + IntToStr(FReturnCode));
  { the pipes may still hold data }
  FHasCode := True;
  Call(pkExited);
  TryFinish;
end;

procedure BaseSubprocessTransport.TryFinish;
var
  I: Integer;
begin
  { both the child and its pipes have to be done }
  if FFinished or not FHasCode then
    Exit;
  for I := 0 to 2 do
    { a pipe that is not connected yet counts as open }
    if FHasPipe[I] and ((FPipes[I] = nil) or not FPipes[I].FDisconnected) then
      Exit;
  FFinished := True;
  Call(pkLost);
end;

procedure BaseSubprocessTransport.CallConnectionLost;
var
  P: IAsyncProtocol;
  W: TAsyncFutureArray;
  I: Integer;
begin
  P := FProtocol;
  try
    if P <> nil then
      P.ConnectionLost(nil);
  finally
    { wake those that wait for the end }
    W := FExitWaiters;
    FExitWaiters := nil;
    for I := 0 to High(W) do
      if not W[I].Cancelled then
        W[I].SetResult(JsonInt(FReturnCode));
    if FLoop <> nil then
      FLoop.FTransports.Remove(Self);
    FLoop := nil;
    FProtocol := nil;
    FGone := True;
    { break the last circle of references }
    for I := 0 to 2 do
      if FPipes[I] <> nil then
        FPipes[I].FKeep := nil;
  end;
end;

function BaseSubprocessTransport.Wait: Integer;
var
  Waiter: IAsyncFuture;
begin
  { it has ended already }
  if FHasCode then
    Exit(FReturnCode);
  Waiter := FLoop.CreateFuture;
  SetLength(FExitWaiters, Length(FExitWaiters) + 1);
  FExitWaiters[High(FExitWaiters)] := Waiter;
  Result := Await(Waiter).IntValue;
end;

procedure BaseSubprocessTransport.Close;
var
  I: Integer;
begin
  if FClosed then
    Exit;
  { set first, so that a second call does nothing }
  FClosed := True;
  for I := 0 to 2 do
    if (FPipes[I] <> nil) and (FPipes[I].FPipe <> nil) then
      FPipes[I].FPipe.Close;
  { a process of a closed transport is ended, as in Python }
  LogKill;
  if not FReaped then
    KillProc;
end;

function BaseSubprocessTransport.IsClosing: Boolean;
begin
  Result := FClosed;
end;

procedure BaseSubprocessTransport.SetProtocol(
  const Protocol: IAsyncProtocol);
begin
  FProtocol := Protocol;
end;

function BaseSubprocessTransport.GetProtocol: IAsyncProtocol;
begin
  Result := FProtocol;
end;

function BaseSubprocessTransport.GetPid: Integer;
begin
  Result := FPid;
end;

function BaseSubprocessTransport.GetReturnCode(out Code: Integer): Boolean;
begin
  Code := FReturnCode;
  Result := FHasCode;
end;

function BaseSubprocessTransport.GetPipeTransport(Fd: Integer):
  IAsyncTransport;
begin
  Result := nil;
  if (Fd >= 0) and (Fd <= 2) and (FPipes[Fd] <> nil) then
    Result := FPipes[Fd].FPipe;
end;

procedure BaseSubprocessTransport.CheckProc;
begin
  { the process and its pipes are gone }
  if FGone then
    raise EPyProcessLookupError.Create('');
end;

procedure BaseSubprocessTransport.SendSignal(Signum: Integer);
begin
  CheckProc;
  { the number may belong to another process by now }
  if FReaped then
    Exit;
  DoSignal(Signum);
end;

procedure BaseSubprocessTransport.Terminate;
begin
  SendSignal(SIGTERM_);
end;

procedure BaseSubprocessTransport.Kill;
begin
  SendSignal(SIGKILL_);
end;

{ a pipe and its protocol hold each other. Repr shows the closed pipes
  as long as this object lives, so the circle is broken here. Python
  leaves it to the garbage collector }
destructor BaseSubprocessTransport.Destroy;
var
  I: Integer;
begin
  for I := 0 to 2 do
    if FPipes[I] <> nil then
      FPipes[I].FPipe := nil;
  inherited Destroy;
end;

procedure BaseSubprocessTransport.WarnOpen;
begin
  if FClosed then
    Exit;
  WarnUnclosed('unclosed transport ' + Repr);
  { __del__ closes it }
  FClosed := True;
  LogKill;
end;

procedure BaseSubprocessTransport.Abandon;
var
  P: IAsyncProtocol;
  I: Integer;
begin
  { the loop is gone, so end the child and wait for it }
  ReapNow;
  FClosed := True;
  P := FProtocol;
  FProtocol := nil;
  FPending := nil;
  FWaiter := nil;
  FExitWaiters := nil;
  FGone := True;
  for I := 0 to 2 do
  begin
    if FPipes[I] <> nil then
      { the pipes hold this object }
      FPipes[I].Abandoned;
    FPipes[I] := nil;
    FPipeKeep[I] := nil;
  end;
  inherited Abandon;
  if P <> nil then
    P.Abandoned;
end;

{ _log_subprocess }
procedure LogSubprocess(const Text: string; const Opt: TAsyncProcOptions);
var
  Info: string;

  procedure Add(const Name: string; What: Integer);
  begin
    if What = ASYNC_INHERIT then
      Exit;
    Info := Info + ' ' + Name + '=';
    case What of
      ASYNC_PIPE: Info := Info + '<pipe>';
      ASYNC_STDOUT: Info := Info + '<stdout>';
    else
      Info := Info + IntToStr(What);
    end;
  end;

begin
  Info := Text;
  Add('stdin', Opt.Stdin);
  if (Opt.Stdout <> ASYNC_INHERIT) and (Opt.Stderr = ASYNC_STDOUT) then
    Add('stdout=stderr', Opt.Stdout)
  else
  begin
    Add('stdout', Opt.Stdout);
    Add('stderr', Opt.Stderr);
  end;
  LogDebug(Info);
end;

function TAsyncNetLoop.StartLogged(const Protocol: IAsyncProtocol;
  const List: TStringArray; Shell: Boolean; const Opt: TAsyncProcOptions;
  const Text, Name: string): IAsyncProcessTransport;
var
  Info: string;
  {$IFDEF UNIX}
  Watcher: TAsyncChildWatcher;
  {$ENDIF}
begin
  Info := '';
  if Debug then
  begin
    { only the program, as the arguments may be secret or long }
    Info := Text + PythonReprStr(Name);
    LogSubprocess(Info, Opt);
  end;
  {$IFDEF UNIX}
  Watcher := UserWatcher;
  if Watcher <> nil then
  begin
    Watcher.Enter;
    try
      if not Watcher.IsActive then
        raise EPyRuntimeError.Create('asyncio.get_child_watcher() is not ' +
          'activated, subprocess support is not installed.');
      Result := StartProcess(Protocol, List, Shell, Opt, Name);
    finally
      Watcher.Leave;
    end;
  end
  else
  {$ENDIF}
    Result := StartProcess(Protocol, List, Shell, Opt, Name);
  if Debug and (Info <> '') then
    LogInfo(Info + ': ' + Result.Repr);
end;

function TAsyncNetLoop.StartProcess(const Protocol: IAsyncProtocol;
  const List: TStringArray; Shell: Boolean; const Opt: TAsyncProcOptions;
  const Name: string): IAsyncProcessTransport;
var
  T: BaseSubprocessTransport;
  Keep: IAsyncProcessTransport;
  Waiter: IAsyncFuture;
  Exc: IAsyncExc;
begin
  Waiter := CreateFuture;
  Keep := MakeProcessTransport(Protocol, List, Shell, Opt, Waiter, Name);
  T := Keep.Impl as BaseSubprocessTransport;
  Result := Keep;
  try
    { until the pipes are connected }
    Await(Waiter);
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Exc := AsyncBoxCopy(E);
    end;
  end;
  { the pipes failed: end the child and raise the error }
  if Exc <> nil then
  begin
    { this kills the child }
    T.Close;
    T.Wait;
    Exc.RaiseIt;
  end;
end;

{$IFDEF UNIX}
type
  { what the two pipe transports of unix_events.py share }
  TPipeTransport = class(TFlowTransport)
  private
    { set to -1 as soon as it is closed }
    FFd: Integer;                { -1 when closed }
    { the same number, kept for the texts after that }
    FFileno: Integer;
    FClosing: Boolean;
    procedure CheckPipe(const Message: string; out IsPipe: Boolean);
    procedure CloseWith(const Exc: IAsyncExc); virtual;
    procedure LostLater(const Exc: IAsyncExc);
    procedure CallConnectionLost(const Exc: IAsyncExc);
    procedure FatalError(const Exc: IAsyncExc; const Message: string;
      AnyOsError: Boolean);
    function ReprStart: string;
  { the start of Repr, which both classes share }
  protected
    procedure ForceClose(const Exc: IAsyncExc); override;
    function StillOpen: Boolean; override;
    procedure Abandon; override;
  public
    destructor Destroy; override;
    function IsClosing: Boolean; override;
    function GetPipe: Integer; override;
  end;

  _UnixReadPipeTransport = class(TPipeTransport)
  private
    FPaused: Boolean;
    procedure AddReader(const Fut: IAsyncFuture);
    procedure ReadReady(const Fut: IAsyncFuture);
  public
    constructor CreatePipe(ALoop: TAsyncNetLoop; Fd: Integer;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    function Repr: string; override;
    procedure Close; override;
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
    function GetWriteBufferSize: Int64; override;
  end;

  _UnixWritePipeTransport = class(TPipeTransport)
  private
    FBuffer: TByteQueue;
    FConnLost: Integer;
    { true for pipes and sockets, whose other end can go away }
    FWatched: Boolean;
    procedure CloseWith(const Exc: IAsyncExc); override;
    procedure AddReader(const Fut: IAsyncFuture);
    procedure ReadReady(const Fut: IAsyncFuture);
    procedure WriteReady(const Fut: IAsyncFuture);
  public
    constructor CreatePipe(ALoop: TAsyncNetLoop; Fd: Integer;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    function Repr: string; override;
    procedure Close; override;
    procedure Abort; override;
    procedure Write(const Data: RawByteString); override;
    procedure WriteEof; override;
    function CanWriteEof: Boolean; override;
    function GetWriteBufferSize: Int64; override;
  end;

  TPipeLostCall = class(TAsyncCallable)
    Transport: TPipeTransport;
    Keep: IInterface;
    Exc: IAsyncExc;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TPipeLostCall.Invoke(const Fut: IAsyncFuture);
begin
  Transport.CallConnectionLost(Exc);
end;

function TPipeLostCall.Describe: string;
begin
  Result := Transport.ClassName + '._call_connection_lost(';
  if Exc = nil then
    Result := Result + 'None)'
  else
    Result := Result + AsyncExcRepr(Exc.Exc) + ')';
end;

{ ---- TPipeTransport ---- }

procedure TPipeTransport.CheckPipe(const Message: string;
  out IsPipe: Boolean);
var
  Info: BaseUnix.Stat;
  Flags: Integer;
begin
  if fpFStat(FFileno, Info) <> 0 then
    { not an open descriptor }
    raise PyLastOSError;
  IsPipe := fpS_ISFIFO(Info.st_mode) or fpS_ISSOCK(Info.st_mode);
  { a plain file is always ready, so it cannot be waited for }
  if not IsPipe and not fpS_ISCHR(Info.st_mode) then
    raise EPyValueError.Create(Message);
  { the loop must never block on it }
  Flags := fpFcntl(FFileno, F_GETFL, 0);
  if (Flags < 0) or (fpFcntl(FFileno, F_SETFL, Flags or O_NONBLOCK) < 0) then
    raise PyLastOSError;
end;

destructor TPipeTransport.Destroy;
begin
  if FFd >= 0 then
    fpClose(FFd);
  inherited Destroy;
end;

function TPipeTransport.StillOpen: Boolean;
begin
  Result := FFd >= 0;
end;

procedure TPipeTransport.Abandon;
{ the loop goes away, so nobody closes it later }
begin
  FClosing := True;
  if FFd >= 0 then
    fpClose(FFd);
  FFd := -1;
  inherited Abandon;
end;

function TPipeTransport.IsClosing: Boolean;
begin
  Result := FClosing;
end;

function TPipeTransport.GetPipe: Integer;
begin
  Result := FFd;
end;

function TPipeTransport.ReprStart: string;
begin
  Result := '<' + ClassName;
  { the word comes twice for a closed one, as in Python }
  if FFd < 0 then
    Result := Result + ' closed'
  else if FClosing then
    Result := Result + ' closing';
  Result := Result + ' fd=' + IntToStr(FFileno);
  if FFd < 0 then
    Result := Result + ' closed';
end;

procedure TPipeTransport.FatalError(const Exc: IAsyncExc;
  const Message: string; AnyOsError: Boolean);
var
  Context: TAsyncErrorContext;
begin
  { a pipe that breaks is normal; all else is reported }
  if not ((Exc.Exc is EPyOSError) and (AnyOsError or
    (EPyOSError(Exc.Exc).Errno = ESysEIO))) and (FLoop <> nil) then
  begin
    Context := AsyncErrorContext(Message, Exc.Exc);
    AsyncAddText(Context, 'transport', Repr);
    if FProtocol <> nil then
      AsyncAddText(Context, 'protocol', FProtocol.Repr);
    FLoop.CallExceptionHandler(Context);
  end
  else if (FLoop <> nil) and FLoop.Debug then
    LogDebugExc(Repr + ': ' + Message, Exc);
  CloseWith(Exc);
end;

procedure TPipeTransport.ForceClose(const Exc: IAsyncExc);
begin
  CloseWith(Exc);
end;

procedure TPipeTransport.LostLater(const Exc: IAsyncExc);
var
  C: TPipeLostCall;
begin
  { the protocol hears of it in the next round, not from inside a call }
  C := TPipeLostCall.Create;
  C.Transport := Self;
  C.Keep := Self;
  C.Exc := Exc;
  CallSoon(C);
end;

procedure TPipeTransport.CloseWith(const Exc: IAsyncExc);
begin
  { no more reading, and no more data for the protocol }
  FClosing := True;
  RemoveReader(FFileno);
  LostLater(Exc);
end;

procedure TPipeTransport.CallConnectionLost(const Exc: IAsyncExc);
var
  P: IAsyncProtocol;
begin
  { the field is cleared below }
  P := FProtocol;
  try
    if P <> nil then
      P.ConnectionLost(Exc);
  finally
    { closed in any case, even when the protocol raised an exception }
    if FFd >= 0 then
      fpClose(FFd);
    FFd := -1;
    FProtocol := nil;
    if FLoop <> nil then
    begin
      { the loop forgets the transport, which may then be freed }
      FLoop.FTransports.Remove(Self);
      FLoop := nil;
    end;
  end;
end;

{ ---- _UnixReadPipeTransport ---- }

constructor _UnixReadPipeTransport.CreatePipe(ALoop: TAsyncNetLoop;
  Fd: Integer; const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
var
  IsPipe: Boolean;
begin
  { the destructor must not close the descriptor of the caller by mistake }
  FFd := -1;
  inherited CreateFlow(ALoop);
  FFileno := Fd;
  CheckPipe('Pipe transport is for pipes/sockets only.', IsPipe);
  { from here on the transport owns it }
  FFd := Fd;
  FProtocol := AProtocol;
  CallSoon(MadeCall(FProtocol, Self));
  { read only after ConnectionMade was called }
  CallMethod(@AddReader);
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

function _UnixReadPipeTransport.Repr: string;
begin
  Result := ReprStart;
  if FFd >= 0 then
    if (FLoop = nil) or FLoop.IsClosed then
      Result := Result + ' open'
    else if FLoop.HasEvent(FFileno, EVENT_READ) then
      Result := Result + ' polling'
    else
      Result := Result + ' idle';
  Result := Result + '>';
end;

function _UnixReadPipeTransport.GetWriteBufferSize: Int64;
begin
  Result := 0;
  NotImplemented;
end;

procedure _UnixReadPipeTransport.AddReader(const Fut: IAsyncFuture);
begin
  { the protocol may have paused in ConnectionMade }
  if IsReading then
    SetReader(FFileno, @ReadReady);
end;

procedure _UnixReadPipeTransport.ReadReady(const Fut: IAsyncFuture);
var
  Data: RawByteString;
  N: PtrInt;
  P: IAsyncProtocol;
begin
  P := FProtocol;
  { closed in the meantime }
  if (FFd < 0) or (P = nil) then
    Exit;
  Data := '';
  SetLength(Data, MAX_READ);
  N := fpRead(FFd, PAnsiChar(Data), MAX_READ);
  if N < 0 then
  begin
    { anything but "not now" is an error }
    if (fpGetErrno <> ESysEAGAIN) and (fpGetErrno <> ESysEINTR) then
      FatalError(TAsyncExc.Create(PyLastOSError),
        'Fatal read error on pipe transport', False);
    Exit;
  end;
  if N > 0 then
  begin
    SetLength(Data, N);
    P.DataReceived(Data);
    Exit;
  end;
  { no bytes: the other end was closed }
  if FLoop.Debug then
    LogInfo(Repr + ' was closed by peer');
  FClosing := True;
  RemoveReader(FFileno);
  CallSoon(EofCall(P));
  LostLater(nil);
end;

procedure _UnixReadPipeTransport.Close;
begin
  { a second call does nothing }
  if not FClosing then
    CloseWith(nil);
end;

function _UnixReadPipeTransport.IsReading: Boolean;
begin
  Result := not FPaused and not FClosing;
end;

procedure _UnixReadPipeTransport.PauseReading;
begin
  if not IsReading then
    Exit;
  FPaused := True;
  RemoveReader(FFileno);
  if FLoop.Debug then
    LogDebug(Repr + ' pauses reading');
end;

procedure _UnixReadPipeTransport.ResumeReading;
begin
  if FClosing or not FPaused then
    Exit;
  FPaused := False;
  AddReader(nil);
  if FLoop.Debug then
    LogDebug(Repr + ' resumes reading');
end;

{ ---- _UnixWritePipeTransport ---- }

constructor _UnixWritePipeTransport.CreatePipe(ALoop: TAsyncNetLoop;
  Fd: Integer; const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
var
  IsPipe: Boolean;
begin
  { the destructor must not close the descriptor of the caller by mistake }
  FFd := -1;
  inherited CreateFlow(ALoop);
  FFileno := Fd;
  CheckPipe('Pipe transport is only for pipes, sockets and character ' +
    'devices', IsPipe);
  FFd := Fd;
  FProtocol := AProtocol;
  CallSoon(MadeCall(FProtocol, Self));
  FWatched := IsPipe;
  { the end of the reader shows as something to read }
  if IsPipe then
    CallMethod(@AddReader);
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

function _UnixWritePipeTransport.Repr: string;
begin
  Result := ReprStart;
  if FFd >= 0 then
    if (FLoop = nil) or FLoop.IsClosed then
      Exit(Result + ' open>');
  if FFd >= 0 then
  begin
    if FLoop.HasEvent(FFileno, EVENT_WRITE) then
      Result := Result + ' polling'
    else
      Result := Result + ' idle';
    Result := Result + ' bufsize=' + IntToStr(FBuffer.Count);
  end;
  Result := Result + '>';
end;

function _UnixWritePipeTransport.GetWriteBufferSize: Int64;
begin
  Result := FBuffer.Count;
end;

procedure _UnixWritePipeTransport.AddReader(const Fut: IAsyncFuture);
begin
  if (FLoop <> nil) and (FFd >= 0) then
    SetReader(FFileno, @ReadReady);
end;

procedure _UnixWritePipeTransport.ReadReady(const Fut: IAsyncFuture);
begin
  if (FLoop <> nil) and FLoop.Debug then
    LogInfo(Repr + ' was closed by peer');
  { the reader went away before it had everything }
  if FBuffer.Count > 0 then
    CloseWith(TAsyncExc.Create(EPyBrokenPipeError.Create('')))
  else
    CloseWith(nil);
end;

procedure _UnixWritePipeTransport.Write(const Data: RawByteString);
var
  N: PtrInt;
begin
  if Data = '' then
    Exit;
  { what is written to a dead pipe is dropped }
  if (FConnLost > 0) or FClosing then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('pipe closed by peer or os.write(pipe, data) raised ' +
        'exception.');
    Inc(FConnLost);
    Exit;
  end;
  N := 0;
  { try at once; most of the time everything goes out }
  if FBuffer.Count = 0 then
  begin
    N := fpWrite(FFd, PAnsiChar(Data), Length(Data));
    if N < 0 then
    begin
      { "not now" is no error }
      if (fpGetErrno <> ESysEAGAIN) and (fpGetErrno <> ESysEINTR) then
      begin
        Inc(FConnLost);
        FatalError(TAsyncExc.Create(PyLastOSError),
          'Fatal write error on pipe transport', True);
        Exit;
      end;
      N := 0;
    end;
    if N = Length(Data) then
      Exit;
    { the rest goes out when the pipe is ready again }
    SetWriter(FFileno, @WriteReady);
  end;
  QueueAdd(FBuffer, PByte(Data) + N, Length(Data) - N);
  { ask the protocol to wait when too much is waiting }
  MaybePauseProtocol;
end;

procedure _UnixWritePipeTransport.WriteReady(const Fut: IAsyncFuture);
var
  N: PtrInt;
  Exc: IAsyncExc;
begin
  if (FFd < 0) or (FBuffer.Count = 0) then
    Exit;
  N := fpWrite(FFd, PAnsiChar(QueuePtr(FBuffer)), FBuffer.Count);
  if N < 0 then
  begin
    if (fpGetErrno = ESysEAGAIN) or (fpGetErrno = ESysEINTR) then
      Exit;
    Exc := TAsyncExc.Create(PyLastOSError);
    QueueClear(FBuffer);
    Inc(FConnLost);
    { or the loop would call this again and again }
    RemoveWriter(FFileno);
    FatalError(Exc, 'Fatal write error on pipe transport', True);
    Exit;
  end;
  { the pipe may take only a part }
  QueueSkip(FBuffer, N);
  if FBuffer.Count > 0 then
    Exit;
  RemoveWriter(FFileno);
  { there is room again }
  MaybeResumeProtocol;
  { Close was called while there were still bytes to write }
  if FClosing then
  begin
    RemoveReader(FFileno);
    CallConnectionLost(nil);
  end;
end;

function _UnixWritePipeTransport.CanWriteEof: Boolean;
begin
  Result := True;
end;

procedure _UnixWritePipeTransport.WriteEof;
begin
  if FClosing then
    Exit;
  FClosing := True;
  { otherwise WriteReady closes it after the last byte }
  if FBuffer.Count = 0 then
  begin
    RemoveReader(FFileno);
    LostLater(nil);
  end;
end;

procedure _UnixWritePipeTransport.Close;
begin
  { what is waiting still goes out }
  if (FFd >= 0) and not FClosing then
    WriteEof;
end;

procedure _UnixWritePipeTransport.Abort;
begin
  CloseWith(nil);
end;

procedure _UnixWritePipeTransport.CloseWith(const Exc: IAsyncExc);
begin
  { only then the descriptor is watched for writing }
  if FBuffer.Count > 0 then
    RemoveWriter(FFileno);
  QueueClear(FBuffer);
  inherited CloseWith(Exc);
end;

{ the Subprocess unit is not used, as it waits in its own way }
{ ---- subprocess.Popen, as far as asyncio needs it ---- }

type
  TChild = record
    Pid: Integer;
    { the ends of this process, -1 for None }
    Pipes: array[0..2] of Integer;
  end;

const
  F_DUPFD = 0;
  FD_CLOEXEC = 1;
  {$IFDEF LINUX}
  O_CLOEXEC = $80000;
  {$ELSE}
  O_CLOEXEC = 0;
  {$ENDIF}
  { close_range, for a quick close of many descriptors }
  SysCloseRange = 436;

{ In the child between fork and exec: only system calls. Errors go to
  ErrFd as errno and a flag for chdir. }
procedure RunChild(Exes: PPChar; Argv, Envp: PPChar; Cwd: PChar;
  Fds: array of LongInt; ErrFd: LongInt; NewSession: Boolean);
var
  I, Fd: LongInt;
  Err: array[0..1] of LongInt;
  Sa: SigactionRec;
  Saved: LongInt;

  procedure Fail(Flag: LongInt);
  { the parent reads these eight bytes }
  begin
    Err[0] := fpGetErrno;
    Err[1] := Flag;
    fpWrite(ErrFd, PAnsiChar(@Err), SizeOf(Err));
    { without the exit code of the program, which belongs to the parent }
    fpExit(255);
  end;

begin
  { out of the way of 0, 1 and 2 }
  for I := 0 to 2 do
    if (Fds[I] >= 0) and (Fds[I] <> I) and (Fds[I] < 3) then
    begin
      Fds[I] := fpFcntl(Fds[I], F_DUPFD, 3);
      if Fds[I] < 0 then
        Fail(0);
    end;
  for I := 0 to 2 do
    { already in place, but it would be closed by exec }
    if Fds[I] = I then
    begin
      if fpFcntl(I, F_SETFD, 0) < 0 then
        Fail(0);
    end
    else if (Fds[I] >= 0) and (fpDup2(Fds[I], I) < 0) then
      Fail(0);
  { 1 marks an error of the working directory }
  if (Cwd <> nil) and (fpChdir(Cwd) < 0) then
    Fail(1);
  { restore_signals }
  { the parent may ignore these, and exec would keep that }
  FillChar(Sa, SizeOf(Sa), 0);
  Sa.sa_handler := SigActionHandler(SIG_DFL);
  fpSigaction(SIGPIPE, @Sa, nil);
  fpSigaction(25, @Sa, nil);           { SIGXFSZ }
  if NewSession then
    fpSetsid;
  { close_fds }
  {$IFDEF LINUX}
  { all but the first three and the one for errors }
  if ErrFd > 3 then
    I := Do_SysCall(SysCloseRange, 3, ErrFd - 1, 0)
  else
    I := 0;
  { an old kernel, so close them one by one }
  if (I < 0) or (Do_SysCall(SysCloseRange, ErrFd + 1, $7FFFFFFF, 0) < 0) then
  {$ENDIF}
    for Fd := 3 to 65535 do
      if Fd <> ErrFd then
        fpClose(Fd);
  Saved := 0;
  while Exes^ <> nil do
  { try each folder of PATH }
  begin
    fpExecve(Exes^, Argv, Envp);
    { a file that is there but cannot be run counts more than a missing one }
    if (fpGetErrno <> ESysENOENT) and (fpGetErrno <> ESysENOTDIR) and
      (Saved = 0) then
      Saved := fpGetErrno;
    Inc(Exes);
  end;
  if Saved <> 0 then
    fpSetErrno(Saved);
  { exec only returns when it failed }
  Fail(0);
end;

type
  { zero ended texts, with nil at the end }
  TTextList = record
    Texts: array of RawByteString;
    Ptrs: array of PChar;
  end;

procedure AddListText(var L: TTextList; const S: RawByteString);
var
  I: Integer;
begin
  { C would end the text there }
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null byte');
  SetLength(L.Texts, Length(L.Texts) + 1);
  L.Texts[High(L.Texts)] := S;
  SetLength(L.Ptrs, Length(L.Texts) + 1);
  for I := 0 to High(L.Texts) do
    { all again, because the strings may have moved }
    L.Ptrs[I] := PChar(L.Texts[I]);
  L.Ptrs[High(L.Ptrs)] := nil;
end;

procedure MakePipe(out ReadEnd, WriteEnd: Integer);
var
  P: TFilDes;
begin
  if fpPipe(P) <> 0 then
    raise PyLastOSError;
  ReadEnd := P[0];
  WriteEnd := P[1];
  { other children must not get them }
  fpFcntl(ReadEnd, F_SETFD, FD_CLOEXEC);
  fpFcntl(WriteEnd, F_SETFD, FD_CLOEXEC);
end;

procedure CloseFd(var Fd: Integer);
begin
  if Fd >= 0 then
    fpClose(Fd);
  Fd := -1;
end;

function StartChild(const Args: TStringArray; const Opt: TAsyncProcOptions):
  TChild;
var
  Exes, Argv, Envp: TTextList;
  Modes: array[0..2] of Integer;
  Ends, Opened: array[0..2] of Integer;   { of the child; to close here }
  ErrRead, ErrWrite, I, N, DevNull: Integer;
  Err: array[0..1] of LongInt;
  Path, Item, Cwd: string;
  CwdPtr: PChar;
  P: PPChar;
begin
  Exes := Default(TTextList);
  Argv := Default(TTextList);
  Envp := Default(TTextList);
  { -1 until the child exists }
  Result.Pid := -1;
  for I := 0 to 2 do
  begin
    Result.Pipes[I] := -1;
    Ends[I] := -1;
    Opened[I] := -1;
  end;
  ErrRead := -1;
  ErrWrite := -1;
  DevNull := -1;
  if Args = nil then
    { the text of the error that args[0] gives in Python }
    raise EPyIndexError.Create('list index out of range');
  for I := 0 to High(Args) do
    AddListText(Argv, Args[I]);
  SetLength(Envp.Ptrs, 1);
  Envp.Ptrs[0] := nil;
  { only what the caller gave }
  if Opt.UseEnv then
    for I := 0 to High(Opt.Env) do
      AddListText(Envp, Opt.Env[I])
  else
  begin
    { the variables of this process }
    P := System.envp;
    while (P <> nil) and (P^ <> nil) do
    begin
      AddListText(Envp, P^);
      Inc(P);
    end;
  end;
  { with a slash it is a path and is not looked for }
  if Pos('/', Args[0]) > 0 then
    AddListText(Exes, Args[0])
  else
  begin
    { when there is no PATH }
    Path := '/bin:/usr/bin';
    for I := 0 to High(Envp.Texts) do
      if Copy(Envp.Texts[I], 1, 5) = 'PATH=' then
        Path := Copy(Envp.Texts[I], 6, MaxInt);
    { a separator at the end makes the loop simple }
    Path := Path + ':';
    while Path <> '' do
    begin
      Item := Copy(Path, 1, Pos(':', Path) - 1);
      Delete(Path, 1, Pos(':', Path));
      { an empty part means the working directory }
      if (Item <> '') and (Item[Length(Item)] <> '/') then
        Item := Item + '/';
      AddListText(Exes, Item + Args[0]);
    end;
  end;
  Cwd := Opt.Cwd;
  CwdPtr := nil;
  if Cwd <> '' then
    CwdPtr := PChar(Cwd);
  Modes[0] := Opt.Stdin;
  Modes[1] := Opt.Stdout;
  Modes[2] := Opt.Stderr;
  try
    for I := 0 to 2 do
      case Modes[I] of
        { the child uses the stream of this process }
        ASYNC_INHERIT: ;
        ASYNC_PIPE:
          begin
            { the child reads from the first one and writes to the others }
            if I = 0 then
              MakePipe(Ends[I], Result.Pipes[I])
            else
              MakePipe(Result.Pipes[I], Ends[I]);
            Opened[I] := Ends[I];
          end;
        ASYNC_DEVNULL:
          { opened once for all three }
          begin
            if DevNull < 0 then
              DevNull := fpOpen('/dev/null', O_RDWR or O_CLOEXEC);
            Ends[I] := DevNull;
          end;
        ASYNC_STDOUT:
          begin
            if I <> 2 then
              raise EPyValueError.Create(
                'STDOUT can only be used for stderr');
            { the same as stdout, or stdout of this process }
            Ends[I] := Ends[1];
            if Ends[1] < 0 then
              Ends[I] := 1;
          end;
      else
        { otherwise the number is a descriptor of the caller }
        if Modes[I] < 0 then
          raise EPyValueError.Create('invalid file descriptor');
        Ends[I] := Modes[I];
      end;
    { the child tells through this pipe when exec failed }
    MakePipe(ErrRead, ErrWrite);
    { above 2, for the child }
    if ErrWrite < 3 then
    begin
      N := fpFcntl(ErrWrite, F_DUPFD, 3);
      fpClose(ErrWrite);
      ErrWrite := N;
      fpFcntl(ErrWrite, F_SETFD, FD_CLOEXEC);
    end;
    Result.Pid := fpFork;
    { does not return }
    if Result.Pid = 0 then
      RunChild(@Exes.Ptrs[0], @Argv.Ptrs[0], @Envp.Ptrs[0], CwdPtr, Ends,
        ErrWrite, Opt.StartNewSession);
    if Result.Pid < 0 then
      raise PyLastOSError;
    { or the read below would never see the end }
    CloseFd(ErrWrite);
    repeat
      { exec closes the pipe, so no bytes mean that it worked }
      N := fpRead(ErrRead, PAnsiChar(@Err), SizeOf(Err));
    until (N >= 0) or (fpGetErrno <> ESysEINTR);
    if N > 0 then
    { the child has ended, so take its status away }
    begin
      repeat
      until (fpWaitPid(Result.Pid, N, 0) >= 0) or (fpGetErrno <> ESysEINTR);
      { the error came from chdir, so name that folder }
      if Err[1] = 1 then
        raise PyOSError(Err[0], PythonReprStr(Cwd));
      raise PyOSError(Err[0], PythonReprStr(Args[0]));
    end;
  except
    for I := 0 to 2 do
      CloseFd(Result.Pipes[I]);
    for I := 0 to 2 do
      CloseFd(Opened[I]);
    CloseFd(ErrRead);
    CloseFd(ErrWrite);
    CloseFd(DevNull);
    raise;
  end;
  { the child has its own copies }
  for I := 0 to 2 do
    CloseFd(Opened[I]);
  CloseFd(ErrRead);
  CloseFd(DevNull);
end;

{ ---- base_subprocess.py: what is only for Unix ---- }

type
  { unix_events._UnixSubprocessTransport }
  _UnixSubprocessTransport = class(BaseSubprocessTransport)
  private
    FPidFd: Integer;
    procedure WatcherCallback(Pid, ReturnCode: Integer);
    procedure ChildReady(const Fut: IAsyncFuture);
  protected
    procedure StartProc(const Args: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions); override;
    procedure WatchChild; override;
    procedure KillProc; override;
    procedure DoSignal(Signum: Integer); override;
    procedure ReapNow; override;
    procedure LogKill; override;
  public
    constructor CreateProcess(ALoop: TAsyncNetLoop;
      const AProtocol: IAsyncProtocol; const Args: TStringArray;
      Shell: Boolean; const Opt: TAsyncProcOptions;
      const Waiter: IAsyncFuture; const Name: string);
    destructor Destroy; override;
  end;

constructor _UnixSubprocessTransport.CreateProcess(ALoop: TAsyncNetLoop;
  const AProtocol: IAsyncProtocol; const Args: TStringArray;
  Shell: Boolean; const Opt: TAsyncProcOptions;
  const Waiter: IAsyncFuture; const Name: string);
begin
  FPidFd := -1;
  inherited CreateProcess(ALoop, AProtocol, Args, Shell, Opt, Waiter,
    Name);
end;

{ starts the child, as subprocess.Popen does on Unix }
{$PUSH}{$WARN 5024 OFF}
procedure _UnixSubprocessTransport.StartProc(const Args: TStringArray;
  Shell: Boolean; const Opt: TAsyncProcOptions);
var
  Child: TChild;
  I: Integer;
begin
  Child := StartChild(Args, Opt);
  FPid := Child.Pid;
  for I := 0 to 2 do
  begin
    FFds[I] := Child.Pipes[I];
    FHasPipe[I] := FFds[I] >= 0;
  end;
end;
{$POP}

procedure _UnixSubprocessTransport.KillProc;
begin
  fpKill(FPid, SIGKILL);
end;

procedure _UnixSubprocessTransport.DoSignal(Signum: Integer);
begin
  { no such process: it has just ended }
  if (fpKill(FPid, Signum) <> 0) and (fpGetErrno <> ESysESRCH) then
    raise PyLastOSError;
end;

procedure _UnixSubprocessTransport.ReapNow;
var
  Status: Integer;
begin
  if not FReaped and (FPid > 0) then
  begin
    { the loop is gone, so end the child and wait for it }
    fpKill(FPid, SIGKILL);
    repeat
    until (fpWaitPid(FPid, Status, 0) >= 0) or (fpGetErrno <> ESysEINTR);
    FReaped := True;
  end;
end;

destructor _UnixSubprocessTransport.Destroy;
var
  I, Status: Integer;
begin
  if not FClosed and (FPid > 0) then
    WarnUnclosed('unclosed transport ' + Repr);
  { __del__: an unclosed child is killed }
  { nobody would ever collect it otherwise }
  if not FClosed and not FReaped and (FPid > 0) then
    fpKill(FPid, SIGKILL);
  if (FPid > 0) and not FReaped then
    { take the status when it is there already }
    fpWaitPid(FPid, Status, WNOHANG);
  for I := 0 to 2 do
    CloseFd(FFds[I]);
  CloseFd(FPidFd);
  inherited Destroy;
end;

{ _child_watcher_callback }
procedure _UnixSubprocessTransport.WatcherCallback(Pid,
  ReturnCode: Integer);
begin
  if FReaped or (FLoop = nil) then
    Exit;
  FReaped := True;
  FReturnCode := ReturnCode;
  FLoop.CallCallable(TAsyncMethodCallable.Create(@Exited,
    'BaseSubprocessTransport._process_exited', Self as IAsyncTransport), nil);
end;

{ PidfdChildWatcher }
procedure _UnixSubprocessTransport.WatchChild;
begin
  if UserWatcher <> nil then
  begin
    UserWatcher.AddChildHandler(FPid, @WatcherCallback,
      Self as IAsyncTransport);
    Exit;
  end;
  { the descriptor is ready to read as soon as the child has ended }
  {$IFDEF LINUX}
  FPidFd := PidfdOpen(FPid);
  {$ENDIF}
  if FPidFd >= 0 then
    SetReader(FPidFd, @ChildReady)
  else
    { an older kernel or another system: look again and again }
    FLoop.CallCallableAt(FLoop.Time + 0.005, TAsyncMethodCallable.Create(
      @ChildReady, 'ChildWatcher', Self as IAsyncTransport), nil);
end;

procedure _UnixSubprocessTransport.ChildReady(const Fut: IAsyncFuture);
var
  Status, R: Integer;
begin
  if FReaped or (FLoop = nil) then
    Exit;
  repeat
    { ask without waiting }
    R := fpWaitPid(FPid, Status, WNOHANG);
  until (R >= 0) or (fpGetErrno <> ESysEINTR);
  { it still runs }
  if R = 0 then
  begin
    if FPidFd < 0 then
      FLoop.CallCallableAt(FLoop.Time + 0.02, TAsyncMethodCallable.Create(
        @ChildReady, 'ChildWatcher', Self as IAsyncTransport), nil);
    Exit;
  end;
  FReaped := True;
  if FPidFd >= 0 then
  begin
    RemoveReader(FPidFd);
    CloseFd(FPidFd);
  end;
  { somebody else has collected the child }
  if R < 0 then
  begin
    FReturnCode := 255;
    LogWarning('child process pid ' + IntToStr(FPid) + ' exit status ' +
      'already read:  will report returncode 255');
  end
  else if WIFEXITED(Status) then
    FReturnCode := WEXITSTATUS(Status)
  else
    { ended by a signal }
    FReturnCode := -WTERMSIG(Status);
  FLoop.CallCallable(TAsyncMethodCallable.Create(@Exited,
    'BaseSubprocessTransport._process_exited', Self as IAsyncTransport), nil);
end;

function c_waitid(IdType: LongInt; Id: LongWord; Info: Pointer;
  Options: LongInt): LongInt; cdecl; external 'c' name 'waitid';

{ tells in debug mode that a child is ended that still runs }
procedure _UnixSubprocessTransport.LogKill;
const
  P_PID_ = 1;
  WEXITED_ = 4;
  WNOWAIT_ = {$IFDEF LINUX}$1000000{$ELSE}$20{$ENDIF};
var
  Info: array[0..63] of LongInt;
begin
  if FReaped or FHasCode or (FPid <= 0) or (FLoop = nil) or
    not FLoop.Debug then
    Exit;
  { look whether it has ended, but leave its status }
  Info[0] := 0;
  if (c_waitid(P_PID_, FPid, @Info, WEXITED_ or WNOHANG or WNOWAIT_) = 0) and
    (Info[0] = 0) then
    LogWarning('Close running child process: kill ' + Repr);
end;

procedure TAsyncNetLoop.SubprocessExec(const Factory: IAsyncFactory;
  const Args: array of string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
var
  List: TStringArray;
  I: Integer;
begin
  Transport := nil;
  Protocol := Factory.Make;
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Transport := StartLogged(Protocol, List, False, Opt, 'execute program ',
    List[0]);
end;

procedure TAsyncNetLoop.SubprocessShell(const Factory: IAsyncFactory;
  const Cmd: string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
var
  List: TStringArray;
begin
  { as shell=True does }
  List := nil;
  SetLength(List, 3);
  List[0] := '/bin/sh';
  List[1] := '-c';
  List[2] := Cmd;
  Transport := nil;
  Protocol := Factory.Make;
  Transport := StartLogged(Protocol, List, True, Opt, 'run shell command ',
    Cmd);
end;
{$ELSE}
{$PUSH}{$WARN 5024 OFF}
procedure TAsyncNetLoop.SubprocessExec(const Factory: IAsyncFactory;
  const Args: array of string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;

procedure TAsyncNetLoop.SubprocessShell(const Factory: IAsyncFactory;
  const Cmd: string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;
{$POP}
{$ENDIF}

{ the transport of a child process; the proactor loop gives its own }
{$PUSH}{$WARN 5024 OFF}
function TAsyncNetLoop.MakeProcessTransport(
  const Protocol: IAsyncProtocol; const List: TStringArray; Shell: Boolean;
  const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture;
  const Name: string): IAsyncProcessTransport;
begin
  {$IFDEF UNIX}
  Result := _UnixSubprocessTransport.CreateProcess(Self, Protocol, List,
    Shell, Opt, Waiter, Name);
  {$ELSE}
  Result := nil;
  NotImplemented;
  {$ENDIF}
end;
{$POP}

{ ---- pipes, on every system ---- }

{ _make_read_pipe_transport and _make_write_pipe_transport; on Unix the
  two Unix transports, elsewhere NotImplementedError, as the selector
  loop of Python raises it on Windows }
function TAsyncNetLoop.MakePipeTransport(Fd: Integer; Reading: Boolean;
  const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture):
  IAsyncTransport;
begin
  {$IFDEF UNIX}
  if Reading then
    Result := _UnixReadPipeTransport.CreatePipe(Self, Fd, Protocol,
      Waiter)
  else
    Result := _UnixWritePipeTransport.CreatePipe(Self, Fd, Protocol,
      Waiter);
  {$ELSE}
  Result := nil;
  NotImplemented;
  {$ENDIF}
end;

procedure TAsyncNetLoop.ConnectReadPipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  ConnectPipe(Self, Factory, Fd, True, Transport, Protocol);
  if Debug then
    LogPipe('Read', Fd, Transport, Protocol);
end;

procedure TAsyncNetLoop.ConnectWritePipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  ConnectPipe(Self, Factory, Fd, False, Transport, Protocol);
  if Debug then
    LogPipe('Write', Fd, Transport, Protocol);
end;

{ ---- subprocess.py ---- }

type
  SubprocessStreamProtocol = class(TFlowProtocol)
  private
    FLimit: Integer;
    { of the process object, which has the last word on them }
    FStdin: IAsyncStreamWriter;
    FStdinRaw: TStreamWriter;
    FReaders: array[1..2] of IAsyncStreamReader;
    FTransport: IAsyncProcessTransport;
    FExited: Boolean;
    FOpen: array[1..2] of Boolean;
    FStdinClosed: IAsyncFuture;
    procedure MaybeCloseTransport;
  protected
    function CloseWaiter(Writer: TStreamWriter): IAsyncFuture; override;
  public
    constructor CreateFor(ALoop: TAsyncLoop; ALimit: Integer);
    destructor Destroy; override;
    function Repr: string; override;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure PipeDataReceived(Fd: Integer; const Data: RawByteString);
      override;
    procedure PipeConnectionLost(Fd: Integer; const Exc: IAsyncExc);
      override;
    procedure ProcessExited; override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    procedure Abandoned; override;
  end;

  { Process }
  TAsyncProcess = class(TInterfacedObject, IAsyncProcess)
  private
    FTransport: IAsyncProcessTransport;
    FStdin: IAsyncStreamWriter;
    FReaders: array[1..2] of IAsyncStreamReader;
    FLoop: TAsyncLoop;
  public
    function Repr: string;
    function GetStdin: IAsyncStreamWriter;
    function GetStdout: IAsyncStreamReader;
    function GetStderr: IAsyncStreamReader;
    function Pid: Integer;
    function GetReturnCode(out Code: Integer): Boolean;
    function Wait: Integer;
    procedure SendSignal(Signum: Integer);
    procedure Terminate;
    procedure Kill;
    procedure Communicate(const Input: RawByteString; HasInput: Boolean;
      out StdoutData, StderrData: RawByteString);
  end;

  { one of the coroutines of communicate() }
  TCommunicateJob = class(TInterfacedObject)
    Process: TAsyncProcess;
    Input: RawByteString;
    HasInput: Boolean;
    Output: array[1..2] of RawByteString;
    procedure FeedStdin;
    procedure ReadOut;
    procedure ReadErr;
    procedure ReadStream(Fd: Integer);
    function Coroutine(Fn: TAsyncProc; const Name: string): IAwaitable;
  end;

constructor SubprocessStreamProtocol.CreateFor(ALoop: TAsyncLoop;
  ALimit: Integer);
begin
  inherited CreateFlow(ALoop);
  FLimit := ALimit;
  FStdinClosed := FLoop.CreateFuture;
end;

function SubprocessStreamProtocol.Repr: string;
begin
  Result := '<SubprocessStreamProtocol';
  if FStdin <> nil then
    Result := Result + ' stdin=' + FStdin.Repr;
  if FReaders[1] <> nil then
    Result := Result + ' stdout=' + FReaders[1].Repr;
  if FReaders[2] <> nil then
    Result := Result + ' stderr=' + FReaders[2].Repr;
  Result := Result + '>';
end;

destructor SubprocessStreamProtocol.Destroy;
begin
  if FStdinClosed <> nil then
    { nobody may ever ask for it }
    FStdinClosed.Impl.LogTraceback := False;
  inherited Destroy;
end;

procedure SubprocessStreamProtocol.ConnectionMade(
  const Transport: IAsyncTransport);
var
  I: Integer;
  T: IAsyncTransport;
begin
  FTransport := Transport as IAsyncProcessTransport;
  { a reader for each stream that is a pipe }
  for I := 1 to 2 do
  begin
    T := FTransport.GetPipeTransport(I);
    if T <> nil then
    begin
      FReaders[I] := AsyncStreamReader(FLimit, FLoop);
      FReaders[I].SetTransport(T);
      FOpen[I] := True;
    end;
  end;
  { and a writer for stdin }
  T := FTransport.GetPipeTransport(0);
  if T <> nil then
  begin
    FStdinRaw := TStreamWriter.Create(T, Self, nil, FLoop);
    FStdin := FStdinRaw;
  end;
end;

procedure SubprocessStreamProtocol.PipeDataReceived(Fd: Integer;
  const Data: RawByteString);
begin
  if (Fd in [1, 2]) and (FReaders[Fd] <> nil) then
    FReaders[Fd].FeedData(Data);
end;

procedure SubprocessStreamProtocol.PipeConnectionLost(Fd: Integer;
  const Exc: IAsyncExc);
begin
  if Fd = 0 then
  begin
    { nothing can be written any more }
    if FStdin <> nil then
      FStdin.Close;
    { wake a coroutine that waits in Drain }
    inherited ConnectionLost(Exc);
    if Exc = nil then
      FStdinClosed.SetResult(JsonNull)
    else
    begin
      FStdinClosed.SetExc(Exc);
      { a broken pipe is no surprise here }
      FStdinClosed.Impl.LogTraceback := False;
    end;
    Exit;
  end;
  if FReaders[Fd] <> nil then
    { the reader sees the end or the error }
    if Exc = nil then
      FReaders[Fd].FeedEof
    else
      FReaders[Fd].SetExc(Exc);
  FOpen[Fd] := False;
  { close once both streams and the child have ended }
  MaybeCloseTransport;
end;

procedure SubprocessStreamProtocol.ProcessExited;
begin
  FExited := True;
  MaybeCloseTransport;
end;

procedure SubprocessStreamProtocol.MaybeCloseTransport;
begin
  if FOpen[1] or FOpen[2] or not FExited or (FTransport = nil) then
    Exit;
  FTransport.Close;
  FTransport := nil;
end;

procedure SubprocessStreamProtocol.ConnectionLost(const Exc: IAsyncExc);
begin
  inherited ConnectionLost(Exc);
  Abandoned;
end;

procedure SubprocessStreamProtocol.Abandoned;
begin
  { the writer holds this protocol }
  FStdin := nil;
  FReaders[1] := nil;
  FReaders[2] := nil;
  FTransport := nil;
end;

function SubprocessStreamProtocol.CloseWaiter(Writer: TStreamWriter):
  IAsyncFuture;
begin
  Result := nil;
  if Writer = FStdinRaw then
    { the writer asks for this in WaitClosed }
    Result := FStdinClosed;
end;

function TAsyncProcess.Repr: string;
begin
  Result := '<Process ' + IntToStr(Pid) + '>';
end;

function TAsyncProcess.GetStdin: IAsyncStreamWriter;
begin
  Result := FStdin;
end;

function TAsyncProcess.GetStdout: IAsyncStreamReader;
begin
  Result := FReaders[1];
end;

function TAsyncProcess.GetStderr: IAsyncStreamReader;
begin
  Result := FReaders[2];
end;

function TAsyncProcess.Pid: Integer;
begin
  Result := FTransport.GetPid;
end;

function TAsyncProcess.GetReturnCode(out Code: Integer): Boolean;
begin
  Result := FTransport.GetReturnCode(Code);
end;

function TAsyncProcess.Wait: Integer;
var
  Keep: IAsyncProcessTransport;
begin
  { the call below may drop the last reference }
  Keep := FTransport;
  Result := (Keep.Impl as BaseSubprocessTransport).Wait;
end;

procedure TAsyncProcess.SendSignal(Signum: Integer);
begin
  FTransport.SendSignal(Signum);
end;

procedure TAsyncProcess.Terminate;
begin
  FTransport.Terminate;
end;

procedure TAsyncProcess.Kill;
begin
  FTransport.Kill;
end;

function TCommunicateJob.Coroutine(Fn: TAsyncProc; const Name: string):
  IAwaitable;
var
  F: TAsyncFn;
begin
  F := AsyncFn(Fn, Name);
  F.Keep := Self;
  Result := Coro(F);
end;

procedure TCommunicateJob.FeedStdin;

  { communicate() ignores it }
  procedure Got(E: Exception);
  begin
    if Process.FLoop.Debug then
      LogDebug(Process.Repr + ' communicate: stdin got ' + AsyncExcRepr(E));
  end;

begin
  try
    if HasInput then
    begin
      Process.FStdin.Write(Input);
      if Process.FLoop.Debug then
        LogDebug(Process.Repr + ' communicate: feed stdin (' +
          IntToStr(Length(Input)) + ' bytes)');
    end;
    Process.FStdin.Drain;
  except
    { the child did not want all of it }
    on E: EPyBrokenPipeError do
      Got(E);
    on E: EPyConnectionResetError do
      Got(E);
  end;
  if Process.FLoop.Debug then
    LogDebug(Process.Repr + ' communicate: close stdin');
  { so that the child sees the end of its input }
  Process.FStdin.Close;
end;

procedure TCommunicateJob.ReadStream(Fd: Integer);
const
  Names: array[1..2] of string = ('stdout', 'stderr');
var
  T: IAsyncTransport;
begin
  T := Process.FTransport.GetPipeTransport(Fd);
  if Process.FLoop.Debug then
    LogDebug(Process.Repr + ' communicate: read ' + Names[Fd]);
  { until the end of the stream }
  Output[Fd] := Process.FReaders[Fd].Read;
  if Process.FLoop.Debug then
    LogDebug(Process.Repr + ' communicate: close ' + Names[Fd]);
  if T <> nil then
    T.Close;
end;

procedure TCommunicateJob.ReadOut;
begin
  ReadStream(1);
end;

procedure TCommunicateJob.ReadErr;
begin
  ReadStream(2);
end;

procedure TAsyncProcess.Communicate(const Input: RawByteString;
  HasInput: Boolean; out StdoutData, StderrData: RawByteString);
var
  Job: TCommunicateJob;
  Keep: IInterface;
  What: array of IAwaitable;
  Self_: IAsyncProcess;

  procedure Add(const A: IAwaitable);
  begin
    SetLength(What, Length(What) + 1);
    What[High(What)] := A;
  end;

begin
  { the process must live as long as this call }
  Self_ := Self;
  Job := TCommunicateJob.Create;
  Keep := Job;
  Job.Process := Self;
  Job.Input := Input;
  Job.HasInput := HasInput;
  What := nil;
  { all at once, or a full pipe would stop both sides }
  if FStdin <> nil then
    Add(Job.Coroutine(@Job.FeedStdin, 'Process._feed_stdin'));
  if FReaders[1] <> nil then
    Add(Job.Coroutine(@Job.ReadOut, 'Process._read_stream'));
  if FReaders[2] <> nil then
    Add(Job.Coroutine(@Job.ReadErr, 'Process._read_stream'));
  if What <> nil then
    Await(AsyncGather(What));
  What := nil;
  { the streams have ended, so the child ends soon }
  Wait;
  StdoutData := Job.Output[1];
  StderrData := Job.Output[2];
  Keep := nil;
  Self_ := nil;
end;

function MakeProcess(const Args: array of string; Shell: Boolean;
  const Opt: TAsyncProcOptions): IAsyncProcess;
var
  Loop: TAsyncNetLoop;
  P: SubprocessStreamProtocol;
  Keep, Same: IAsyncProtocol;
  T: IAsyncProcessTransport;
  Process: TAsyncProcess;
begin
  Loop := AsyncNetLoop;
  P := SubprocessStreamProtocol.CreateFor(Loop, Opt.Limit);
  Keep := P;
  if Shell then
    Loop.SubprocessShell(FixedFactory(Keep), Args[0], Opt, T, Same)
  else
    Loop.SubprocessExec(FixedFactory(Keep), Args, Opt, T, Same);
  Process := TAsyncProcess.Create;
  Result := Process;
  Process.FTransport := T;
  Process.FLoop := Loop;
  { set in ConnectionMade, which has run by now }
  Process.FStdin := P.FStdin;
  Process.FReaders[1] := P.FReaders[1];
  Process.FReaders[2] := P.FReaders[2];
end;

function AsyncCreateSubprocessExec(const Args: array of string;
  const Opt: TAsyncProcOptions): IAsyncProcess;
begin
  Result := MakeProcess(Args, False, Opt);
end;

function AsyncCreateSubprocessShell(const Cmd: string;
  const Opt: TAsyncProcOptions): IAsyncProcess;
begin
  Result := MakeProcess([Cmd], True, Opt);
end;
