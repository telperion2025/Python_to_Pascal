{ pipes of unix_events.py, base_subprocess.py and subprocess.py }

{$IFDEF UNIX}
type
  { what the two pipe transports of unix_events.py share }
  TPipeTransport = class(TFlowTransport)
  private
    FFd: Integer;                { -1 when closed }
    FFileno: Integer;
    FClosing: Boolean;
    procedure CheckPipe(const Message: string; out IsPipe: Boolean);
    procedure CloseWith(const Exc: IAsyncExc); virtual;
    procedure LostLater(const Exc: IAsyncExc);
    procedure CallConnectionLost(const Exc: IAsyncExc);
    procedure FatalError(const Exc: IAsyncExc; const Message: string;
      AnyOsError: Boolean);
    function ReprStart: string;
  protected
    procedure ForceClose(const Exc: IAsyncExc); override;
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
    Result := Result + Exc.Repr + ')';
end;

{ ---- TPipeTransport ---- }

procedure TPipeTransport.CheckPipe(const Message: string;
  out IsPipe: Boolean);
var
  Info: BaseUnix.Stat;
  Flags: Integer;
begin
  if fpFStat(FFileno, Info) <> 0 then
    raise PyLastOSError;
  IsPipe := fpS_ISFIFO(Info.st_mode) or fpS_ISSOCK(Info.st_mode);
  if not IsPipe and not fpS_ISCHR(Info.st_mode) then
    raise EPyValueError.Create(Message);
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

procedure TPipeTransport.Abandon;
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
  if not ((Exc.Exc is EPyOSError) and (AnyOsError or
    (EPyOSError(Exc.Exc).Errno = ESysEIO))) and (FLoop <> nil) then
  begin
    Context := AsyncErrorContext(Message, Exc.Exc);
    AsyncAddText(Context, 'transport', Repr);
    if FProtocol <> nil then
      AsyncAddText(Context, 'protocol', FProtocol.Repr);
    FLoop.CallExceptionHandler(Context);
  end;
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
  C := TPipeLostCall.Create;
  C.Transport := Self;
  C.Keep := Self;
  C.Exc := Exc;
  CallSoon(C);
end;

procedure TPipeTransport.CloseWith(const Exc: IAsyncExc);
begin
  FClosing := True;
  RemoveReader(FFileno);
  LostLater(Exc);
end;

procedure TPipeTransport.CallConnectionLost(const Exc: IAsyncExc);
var
  P: IAsyncProtocol;
begin
  P := FProtocol;
  try
    if P <> nil then
      P.ConnectionLost(Exc);
  finally
    if FFd >= 0 then
      fpClose(FFd);
    FFd := -1;
    FProtocol := nil;
    if FLoop <> nil then
    begin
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
  FFd := -1;
  inherited CreateFlow(ALoop);
  FFileno := Fd;
  CheckPipe('Pipe transport is for pipes/sockets only.', IsPipe);
  FFd := Fd;
  FProtocol := AProtocol;
  CallSoon(MadeCall(FProtocol, Self));
  CallMethod(@AddReader);
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

function _UnixReadPipeTransport.Repr: string;
begin
  Result := ReprStart;
  if FFd >= 0 then
    if (FLoop <> nil) and FLoop.HasEvent(FFileno, EVENT_READ) then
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
  if (FFd < 0) or (P = nil) then
    Exit;
  Data := '';
  SetLength(Data, MAX_READ);
  N := fpRead(FFd, PAnsiChar(Data), MAX_READ);
  if N < 0 then
  begin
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
  FClosing := True;
  RemoveReader(FFileno);
  CallSoon(EofCall(P));
  LostLater(nil);
end;

procedure _UnixReadPipeTransport.Close;
begin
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
end;

procedure _UnixReadPipeTransport.ResumeReading;
begin
  if FClosing or not FPaused then
    Exit;
  FPaused := False;
  AddReader(nil);
end;

{ ---- _UnixWritePipeTransport ---- }

constructor _UnixWritePipeTransport.CreatePipe(ALoop: TAsyncNetLoop;
  Fd: Integer; const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
var
  IsPipe: Boolean;
begin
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
  begin
    if (FLoop <> nil) and FLoop.HasEvent(FFileno, EVENT_WRITE) then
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
  if (FConnLost > 0) or FClosing then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('pipe closed by peer or os.write(pipe, data) raised ' +
        'exception.');
    Inc(FConnLost);
    Exit;
  end;
  N := 0;
  if FBuffer.Count = 0 then
  begin
    N := fpWrite(FFd, PAnsiChar(Data), Length(Data));
    if N < 0 then
    begin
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
    SetWriter(FFileno, @WriteReady);
  end;
  QueueAdd(FBuffer, PByte(Data) + N, Length(Data) - N);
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
    RemoveWriter(FFileno);
    FatalError(Exc, 'Fatal write error on pipe transport', True);
    Exit;
  end;
  QueueSkip(FBuffer, N);
  if FBuffer.Count > 0 then
    Exit;
  RemoveWriter(FFileno);
  MaybeResumeProtocol;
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
  if FBuffer.Count = 0 then
  begin
    RemoveReader(FFileno);
    LostLater(nil);
  end;
end;

procedure _UnixWritePipeTransport.Close;
begin
  if (FFd >= 0) and not FClosing then
    WriteEof;
end;

procedure _UnixWritePipeTransport.Abort;
begin
  CloseWith(nil);
end;

procedure _UnixWritePipeTransport.CloseWith(const Exc: IAsyncExc);
begin
  if FBuffer.Count > 0 then
    RemoveWriter(FFileno);
  QueueClear(FBuffer);
  inherited CloseWith(Exc);
end;

procedure ConnectPipe(Loop: TAsyncNetLoop; const Factory: IAsyncFactory;
  Fd: Integer; Reading: Boolean; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
var
  Waiter: IAsyncFuture;
begin
  Transport := nil;
  Protocol := Factory.Make;
  Waiter := Loop.CreateFuture;
  if Reading then
    Transport := _UnixReadPipeTransport.CreatePipe(Loop, Fd, Protocol,
      Waiter)
  else
    Transport := _UnixWritePipeTransport.CreatePipe(Loop, Fd, Protocol,
      Waiter);
  try
    Await(Waiter);
  except
    Transport.Close;
    raise;
  end;
end;

procedure TAsyncNetLoop.ConnectReadPipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  ConnectPipe(Self, Factory, Fd, True, Transport, Protocol);
end;

procedure TAsyncNetLoop.ConnectWritePipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  ConnectPipe(Self, Factory, Fd, False, Transport, Protocol);
end;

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
  SysCloseRange = 436;
  SysPidfdOpen = 434;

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
  begin
    Err[0] := fpGetErrno;
    Err[1] := Flag;
    fpWrite(ErrFd, PAnsiChar(@Err), SizeOf(Err));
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
    if Fds[I] = I then
    begin
      if fpFcntl(I, F_SETFD, 0) < 0 then
        Fail(0);
    end
    else if (Fds[I] >= 0) and (fpDup2(Fds[I], I) < 0) then
      Fail(0);
  if (Cwd <> nil) and (fpChdir(Cwd) < 0) then
    Fail(1);
  { restore_signals }
  FillChar(Sa, SizeOf(Sa), 0);
  Sa.sa_handler := SigActionHandler(SIG_DFL);
  fpSigaction(SIGPIPE, @Sa, nil);
  fpSigaction(25, @Sa, nil);           { SIGXFSZ }
  if NewSession then
    fpSetsid;
  { close_fds }
  {$IFDEF LINUX}
  if ErrFd > 3 then
    I := Do_SysCall(SysCloseRange, 3, ErrFd - 1, 0)
  else
    I := 0;
  if (I < 0) or (Do_SysCall(SysCloseRange, ErrFd + 1, $7FFFFFFF, 0) < 0) then
  {$ENDIF}
    for Fd := 3 to 65535 do
      if Fd <> ErrFd then
        fpClose(Fd);
  Saved := 0;
  while Exes^ <> nil do
  begin
    fpExecve(Exes^, Argv, Envp);
    if (fpGetErrno <> ESysENOENT) and (fpGetErrno <> ESysENOTDIR) and
      (Saved = 0) then
      Saved := fpGetErrno;
    Inc(Exes);
  end;
  if Saved <> 0 then
    fpSetErrno(Saved);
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
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null byte');
  SetLength(L.Texts, Length(L.Texts) + 1);
  L.Texts[High(L.Texts)] := S;
  SetLength(L.Ptrs, Length(L.Texts) + 1);
  for I := 0 to High(L.Texts) do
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
    raise EPyIndexError.Create('list index out of range');
  for I := 0 to High(Args) do
    AddListText(Argv, Args[I]);
  SetLength(Envp.Ptrs, 1);
  Envp.Ptrs[0] := nil;
  if Opt.UseEnv then
    for I := 0 to High(Opt.Env) do
      AddListText(Envp, Opt.Env[I])
  else
  begin
    P := System.envp;
    while (P <> nil) and (P^ <> nil) do
    begin
      AddListText(Envp, P^);
      Inc(P);
    end;
  end;
  if Pos('/', Args[0]) > 0 then
    AddListText(Exes, Args[0])
  else
  begin
    Path := '/bin:/usr/bin';
    for I := 0 to High(Envp.Texts) do
      if Copy(Envp.Texts[I], 1, 5) = 'PATH=' then
        Path := Copy(Envp.Texts[I], 6, MaxInt);
    Path := Path + ':';
    while Path <> '' do
    begin
      Item := Copy(Path, 1, Pos(':', Path) - 1);
      Delete(Path, 1, Pos(':', Path));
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
        ASYNC_INHERIT: ;
        ASYNC_PIPE:
          begin
            if I = 0 then
              MakePipe(Ends[I], Result.Pipes[I])
            else
              MakePipe(Result.Pipes[I], Ends[I]);
            Opened[I] := Ends[I];
          end;
        ASYNC_DEVNULL:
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
            Ends[I] := Ends[1];
            if Ends[1] < 0 then
              Ends[I] := 1;
          end;
      else
        if Modes[I] < 0 then
          raise EPyValueError.Create('invalid file descriptor');
        Ends[I] := Modes[I];
      end;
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
    if Result.Pid = 0 then
      RunChild(@Exes.Ptrs[0], @Argv.Ptrs[0], @Envp.Ptrs[0], CwdPtr, Ends,
        ErrWrite, Opt.StartNewSession);
    if Result.Pid < 0 then
      raise PyLastOSError;
    CloseFd(ErrWrite);
    repeat
      N := fpRead(ErrRead, PAnsiChar(@Err), SizeOf(Err));
    until (N >= 0) or (fpGetErrno <> ESysEINTR);
    if N > 0 then
    begin
      repeat
      until (fpWaitPid(Result.Pid, N, 0) >= 0) or (fpGetErrno <> ESysEINTR);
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
  for I := 0 to 2 do
    CloseFd(Opened[I]);
  CloseFd(ErrRead);
  CloseFd(DevNull);
end;

{ ---- base_subprocess.py ---- }

type
  _UnixSubprocessTransport = class;

  { WriteSubprocessPipeProto and ReadSubprocessPipeProto }
  TPipeProto = class(TAsyncProtocol)
  private
    FProc: _UnixSubprocessTransport;
    FKeep: IInterface;
    FFd: Integer;
    FPipe: IAsyncTransport;
    FDisconnected: Boolean;
  public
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
    Transport: _UnixSubprocessTransport;
    Keep: IInterface;
    Protocol: IAsyncProtocol;
    Fd: Integer;
    Data: RawByteString;
    Exc: IAsyncExc;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  _UnixSubprocessTransport = class(TNetTransport, IAsyncProcessTransport)
  private
    FProtocol: IAsyncProtocol;
    FPid, FPidFd: Integer;
    FReaped, FHasCode, FClosed, FFinished, FConnected, FGone: Boolean;
    FReturnCode: Integer;
    FExitWaiters: TAsyncFutureArray;
    FPending: array of IAsyncCallable;
    FHasPipe: array[0..2] of Boolean;
    FFds: array[0..2] of Integer;    { until they are connected }
    FPipes: array[0..2] of TPipeProto;
    FPipeKeep: array[0..2] of IAsyncProtocol;
    FWaiter: IAsyncFuture;
    procedure ConnectPipes;
    procedure Call(Kind: TProcCallKind; Fd: Integer = -1;
      const Data: RawByteString = ''; const Exc: IAsyncExc = nil);
    procedure PipeLost(Fd: Integer; const Exc: IAsyncExc);
    procedure WatchChild;
    procedure ChildReady(const Fut: IAsyncFuture);
    procedure Exited(const Fut: IAsyncFuture);
    procedure TryFinish;
    procedure CallConnectionLost;
    procedure CheckProc;
    function Wait: Integer;
  protected
    procedure Abandon; override;
  public
    constructor CreateProcess(ALoop: TAsyncNetLoop;
      const AProtocol: IAsyncProtocol; const Args: TStringArray;
      const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture);
    destructor Destroy; override;
    function Repr: string; override;
    procedure Close; override;
    function IsClosing: Boolean; override;
    procedure SetProtocol(const Protocol: IAsyncProtocol); override;
    function GetProtocol: IAsyncProtocol; override;
    function GetPid: Integer;
    function GetReturnCode(out Code: Integer): Boolean;
    function GetPipeTransport(Fd: Integer): IAsyncTransport;
    procedure SendSignal(Signum: Integer);
    procedure Terminate;
    procedure Kill;
  end;

procedure TPipeProto.ConnectionMade(const Transport: IAsyncTransport);
begin
  FPipe := Transport;
end;

procedure TPipeProto.ConnectionLost(const Exc: IAsyncExc);
var
  Proc: _UnixSubprocessTransport;
  Keep: IInterface;
begin
  FDisconnected := True;
  Proc := FProc;
  Keep := FKeep;
  FProc := nil;
  FKeep := nil;
  if Proc <> nil then
    Proc.PipeLost(FFd, Exc);
  Keep := nil;
end;

procedure TPipeProto.PauseWriting;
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

constructor _UnixSubprocessTransport.CreateProcess(ALoop: TAsyncNetLoop;
  const AProtocol: IAsyncProtocol; const Args: TStringArray;
  const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture);
var
  Child: TChild;
  I: Integer;
  Fn: TAsyncFn;
begin
  FPid := -1;
  FPidFd := -1;
  FClosed := True;
  for I := 0 to 2 do
    FFds[I] := -1;
  inherited CreateNet(ALoop);
  FProtocol := AProtocol;
  Child := StartChild(Args, Opt);
  FClosed := False;
  FPid := Child.Pid;
  for I := 0 to 2 do
  begin
    FFds[I] := Child.Pipes[I];
    FHasPipe[I] := FFds[I] >= 0;
  end;
  FWaiter := Waiter;
  Fn := AsyncFn(@ConnectPipes, 'BaseSubprocessTransport._connect_pipes');
  Fn.Keep := Self as IAsyncTransport;
  ALoop.CreateTask(Coro(Fn));
  WatchChild;
end;

destructor _UnixSubprocessTransport.Destroy;
var
  I, Status: Integer;
begin
  { __del__: an unclosed child is killed }
  if not FClosed and not FReaped and (FPid > 0) then
    fpKill(FPid, SIGKILL);
  if (FPid > 0) and not FReaped then
    fpWaitPid(FPid, Status, WNOHANG);
  for I := 0 to 2 do
    CloseFd(FFds[I]);
  CloseFd(FPidFd);
  inherited Destroy;
end;

procedure _UnixSubprocessTransport.Abandon;
var
  P: IAsyncProtocol;
  I, Status: Integer;
begin
  if not FReaped and (FPid > 0) then
  begin
    fpKill(FPid, SIGKILL);
    repeat
    until (fpWaitPid(FPid, Status, 0) >= 0) or (fpGetErrno <> ESysEINTR);
    FReaped := True;
  end;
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
      FPipes[I].Abandoned;
    FPipes[I] := nil;
    FPipeKeep[I] := nil;
  end;
  inherited Abandon;
  if P <> nil then
    P.Abandoned;
end;

function _UnixSubprocessTransport.Repr: string;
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

procedure _UnixSubprocessTransport.ConnectPipes;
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
        ConnectPipe(FLoop, FixedFactory(FPipeKeep[I]), FFds[I], I > 0, T, P);
        FFds[I] := -1;
      end;
    if FLoop = nil then
      Exit;
    { connection_made first, then what came in the meantime }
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

procedure _UnixSubprocessTransport.Call(Kind: TProcCallKind; Fd: Integer;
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
  if FConnected then
    CallSoon(Fn)
  else
  begin
    SetLength(FPending, Length(FPending) + 1);
    FPending[High(FPending)] := Fn;
  end;
end;

procedure _UnixSubprocessTransport.PipeLost(Fd: Integer;
  const Exc: IAsyncExc);
begin
  if FProtocol = nil then
    Exit;
  Call(pkPipeLost, Fd, '', Exc);
  TryFinish;
end;

{ PidfdChildWatcher }
procedure _UnixSubprocessTransport.WatchChild;
begin
  {$IFDEF LINUX}
  FPidFd := Do_SysCall(SysPidfdOpen, FPid, 0);
  {$ENDIF}
  if FPidFd >= 0 then
    SetReader(FPidFd, @ChildReady)
  else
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
    R := fpWaitPid(FPid, Status, WNOHANG);
  until (R >= 0) or (fpGetErrno <> ESysEINTR);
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
  if R < 0 then
  begin
    FReturnCode := 255;
    LogWarning('child process pid ' + IntToStr(FPid) + ' exit status ' +
      'already read:  will report returncode 255');
  end
  else if WIFEXITED(Status) then
    FReturnCode := WEXITSTATUS(Status)
  else
    FReturnCode := -WTERMSIG(Status);
  FLoop.CallCallable(TAsyncMethodCallable.Create(@Exited,
    'BaseSubprocessTransport._process_exited', Self as IAsyncTransport), nil);
end;

procedure _UnixSubprocessTransport.Exited(const Fut: IAsyncFuture);
begin
  FHasCode := True;
  Call(pkExited);
  TryFinish;
end;

procedure _UnixSubprocessTransport.TryFinish;
var
  I: Integer;
begin
  if FFinished or not FHasCode then
    Exit;
  for I := 0 to 2 do
    if FHasPipe[I] and ((FPipes[I] = nil) or not FPipes[I].FDisconnected) then
      Exit;
  FFinished := True;
  Call(pkLost);
end;

procedure _UnixSubprocessTransport.CallConnectionLost;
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
    for I := 0 to 2 do
      if FPipes[I] <> nil then
        FPipes[I].FKeep := nil;
  end;
end;

function _UnixSubprocessTransport.Wait: Integer;
var
  Waiter: IAsyncFuture;
begin
  if FHasCode then
    Exit(FReturnCode);
  Waiter := FLoop.CreateFuture;
  SetLength(FExitWaiters, Length(FExitWaiters) + 1);
  FExitWaiters[High(FExitWaiters)] := Waiter;
  Result := Await(Waiter).IntValue;
end;

procedure _UnixSubprocessTransport.Close;
var
  I: Integer;
begin
  if FClosed then
    Exit;
  FClosed := True;
  for I := 0 to 2 do
    if (FPipes[I] <> nil) and (FPipes[I].FPipe <> nil) then
      FPipes[I].FPipe.Close;
  if not FReaped then
    fpKill(FPid, SIGKILL);
end;

function _UnixSubprocessTransport.IsClosing: Boolean;
begin
  Result := FClosed;
end;

procedure _UnixSubprocessTransport.SetProtocol(
  const Protocol: IAsyncProtocol);
begin
  FProtocol := Protocol;
end;

function _UnixSubprocessTransport.GetProtocol: IAsyncProtocol;
begin
  Result := FProtocol;
end;

function _UnixSubprocessTransport.GetPid: Integer;
begin
  Result := FPid;
end;

function _UnixSubprocessTransport.GetReturnCode(out Code: Integer): Boolean;
begin
  Code := FReturnCode;
  Result := FHasCode;
end;

function _UnixSubprocessTransport.GetPipeTransport(Fd: Integer):
  IAsyncTransport;
begin
  Result := nil;
  if (Fd >= 0) and (Fd <= 2) and (FPipes[Fd] <> nil) then
    Result := FPipes[Fd].FPipe;
end;

procedure _UnixSubprocessTransport.CheckProc;
begin
  if FGone then
    raise EPyProcessLookupError.Create('');
end;

procedure _UnixSubprocessTransport.SendSignal(Signum: Integer);
begin
  CheckProc;
  if FReaped then
    Exit;
  if (fpKill(FPid, Signum) <> 0) and (fpGetErrno <> ESysESRCH) then
    raise PyLastOSError;
end;

procedure _UnixSubprocessTransport.Terminate;
begin
  SendSignal(SIGTERM);
end;

procedure _UnixSubprocessTransport.Kill;
begin
  SendSignal(SIGKILL);
end;

procedure TAsyncNetLoop.SubprocessExec(const Factory: IAsyncFactory;
  const Args: array of string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
var
  T: _UnixSubprocessTransport;
  Waiter: IAsyncFuture;
  List: TStringArray;
  I: Integer;
  Exc: IAsyncExc;
begin
  Transport := nil;
  Protocol := Factory.Make;
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Waiter := CreateFuture;
  T := _UnixSubprocessTransport.CreateProcess(Self, Protocol, List, Opt,
    Waiter);
  Transport := T;
  try
    Await(Waiter);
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
    T.Close;
    T.Wait;
    Exc.RaiseIt;
  end;
end;

procedure TAsyncNetLoop.SubprocessShell(const Factory: IAsyncFactory;
  const Cmd: string; const Opt: TAsyncProcOptions;
  out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
begin
  SubprocessExec(Factory, ['/bin/sh', '-c', Cmd], Opt, Transport, Protocol);
end;
{$ELSE}
{$PUSH}{$WARN 5024 OFF}
procedure TAsyncNetLoop.ConnectReadPipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;

procedure TAsyncNetLoop.ConnectWritePipe(const Factory: IAsyncFactory;
  Fd: Integer; out Transport: IAsyncTransport;
  out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;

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

destructor SubprocessStreamProtocol.Destroy;
begin
  if FStdinClosed <> nil then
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
    if FStdin <> nil then
      FStdin.Close;
    inherited ConnectionLost(Exc);
    if Exc = nil then
      FStdinClosed.SetResult(JsonNull)
    else
    begin
      FStdinClosed.SetExc(Exc);
      FStdinClosed.Impl.LogTraceback := False;
    end;
    Exit;
  end;
  if FReaders[Fd] <> nil then
    if Exc = nil then
      FReaders[Fd].FeedEof
    else
      FReaders[Fd].SetExc(Exc);
  FOpen[Fd] := False;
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
{$IFDEF UNIX}
var
  Keep: IAsyncProcessTransport;
begin
  Keep := FTransport;
  Result := (Keep.Impl as _UnixSubprocessTransport).Wait;
end;
{$ELSE}
begin
  Result := 0;
  NotImplemented;
end;
{$ENDIF}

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
begin
  try
    if HasInput then
      Process.FStdin.Write(Input);
    Process.FStdin.Drain;
  except
    on E: EPyBrokenPipeError do ;
    on E: EPyConnectionResetError do ;
  end;
  Process.FStdin.Close;
end;

procedure TCommunicateJob.ReadStream(Fd: Integer);
var
  T: IAsyncTransport;
begin
  T := Process.FTransport.GetPipeTransport(Fd);
  Output[Fd] := Process.FReaders[Fd].Read;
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
  Self_ := Self;
  Job := TCommunicateJob.Create;
  Keep := Job;
  Job.Process := Self;
  Job.Input := Input;
  Job.HasInput := HasInput;
  What := nil;
  if FStdin <> nil then
    Add(Job.Coroutine(@Job.FeedStdin, 'Process._feed_stdin'));
  if FReaders[1] <> nil then
    Add(Job.Coroutine(@Job.ReadOut, 'Process._read_stream'));
  if FReaders[2] <> nil then
    Add(Job.Coroutine(@Job.ReadErr, 'Process._read_stream'));
  if What <> nil then
    Await(AsyncGather(What));
  What := nil;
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
