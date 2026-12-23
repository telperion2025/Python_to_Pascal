{ connections, servers and datagram endpoints of base_events.py,
  selector_events.py and unix_events.py }

{ _ipaddr_info; False for None }
{ repr() of socket.AddressFamily }
function FamilyRepr(Family: Integer): string;
begin
  if Family = AF_INET then
    Result := '<AddressFamily.AF_INET: '
  else if Family = AF_INET6 then
    Result := '<AddressFamily.AF_INET6: '
  else
    Exit(IntToStr(Family));
  Result := Result + IntToStr(Family) + '>';
end;

function IpAddrInfo(const Host, Service: string; Family, Kind,
  Proto: Integer; FlowInfo, ScopeId: LongWord; out Info: TAddrInfo): Boolean;
var
  Port, Code, I: Integer;
  Families: array[0..1] of Integer;
begin
  Result := False;
  Info := Default(TAddrInfo);
  if not ((Proto = 0) or (Proto = IPPROTO_TCP) or (Proto = IPPROTO_UDP)) or
    (Host = '') then
    Exit;
  if Kind = SOCK_STREAM then
    Proto := IPPROTO_TCP
  else if Kind = SOCK_DGRAM then
    Proto := IPPROTO_UDP
  else
    Exit;
  Port := 0;
  if Service <> '' then
  begin
    Val(Service, Port, Code);
    if Code <> 0 then
      Exit;
  end;
  if Pos('%', Host) > 0 then
    Exit;
  Families[0] := Family;
  Families[1] := Family;
  if Family = AF_UNSPEC then
  begin
    Families[0] := AF_INET;
    Families[1] := AF_INET6;
  end;
  for I := 0 to 1 do
  begin
    try
      InetPton(Families[I], Host);
    except
      on E: EPyOSError do Continue;
    end;
    Info.Family := Families[I];
    Info.Kind := Kind;
    Info.Proto := Proto;
    if Families[I] = AF_INET6 then
      Info.Addr := Inet6Addr(Host, Port, FlowInfo, ScopeId)
    else
      Info.Addr := InetAddr(Host, Port);
    Exit(True);
  end;
end;

function TAsyncNetLoop.EnsureResolved(const Host, Service: string; Family,
  Kind, Proto, Flags: Integer; FlowInfo: LongWord; ScopeId: LongWord):
  TAddrInfoArray;
var
  Info: TAddrInfo;
begin
  if IpAddrInfo(Host, Service, Family, Kind, Proto, FlowInfo, ScopeId,
    Info) then
  begin
    Result := nil;
    SetLength(Result, 1);
    Result[0] := Info;
  end
  else
    Result := GetAddrInfo(Host, Service, Family, Kind, Proto, Flags);
end;

{ _interleave_addrinfos }
function InterleaveInfos(const Infos: TAddrInfoArray; First: Integer):
  TAddrInfoArray;
var
  Families: array of Integer;
  Lists: array of TAddrInfoArray;
  I, J, N, Longest: Integer;
begin
  Families := nil;
  Lists := nil;
  for I := 0 to High(Infos) do
  begin
    J := 0;
    while (J < Length(Families)) and (Families[J] <> Infos[I].Family) do
      Inc(J);
    if J = Length(Families) then
    begin
      SetLength(Families, J + 1);
      SetLength(Lists, J + 1);
      Families[J] := Infos[I].Family;
    end;
    SetLength(Lists[J], Length(Lists[J]) + 1);
    Lists[J][High(Lists[J])] := Infos[I];
  end;
  Result := nil;
  SetLength(Result, Length(Infos));
  N := 0;
  if Lists = nil then
    Exit;
  while (First > 1) and (Lists[0] <> nil) do
  begin
    Result[N] := Lists[0][0];
    Inc(N);
    Delete(Lists[0], 0, 1);
    Dec(First);
  end;
  Longest := 0;
  for J := 0 to High(Lists) do
    if Length(Lists[J]) > Longest then
      Longest := Length(Lists[J]);
  for I := 0 to Longest - 1 do
    for J := 0 to High(Lists) do
      if I < Length(Lists[J]) then
      begin
        Result[N] := Lists[J][I];
        Inc(N);
      end;
end;

const
  {$IFDEF UNIX}
  E_NFILE = ESysENFILE;
  E_NOBUFS = ESysENOBUFS;
  {$ELSE}
  E_NFILE = 23;
  E_NOBUFS = 10055;
  {$ENDIF}

{ str(exc).lower() in the message of a new OSError }
function BindError(E: EPyOSError; const Addr: TSockAddress): EPyOSError;
var
  Msg: string;
begin
  Msg := 'error while attempting to bind on address ' + AddrRepr(Addr) +
    ': ' + LowerCase(E.Message);
  Result := PyOSErrorText(E.Errno, Msg);
end;

type
  { _connect_sock }
  TConnectJob = class(TInterfacedObject)
    Loop: TAsyncNetLoop;
    Info: TAddrInfo;
    Locals: TAddrInfoArray;
    HasLocals: Boolean;
    Sock: TPySocket;
    Errors: TAsyncExcArray;
    destructor Destroy; override;
    procedure AddError;
    procedure Bind;
    procedure Run;
  end;

destructor TConnectJob.Destroy;
begin
  Sock.Free;
  inherited Destroy;
end;

{ the exception that is being handled }
procedure TConnectJob.AddError;
begin
  SetLength(Errors, Length(Errors) + 1);
  Errors[High(Errors)] := AsyncBoxCopy(Exception(ExceptObject));
end;

procedure TConnectJob.Bind;
var
  I: Integer;
  Last: IAsyncExc;
begin
  for I := 0 to High(Locals) do
    if Locals[I].Family = Info.Family then
      try
        Sock.Bind(Locals[I].Addr);
        Exit;
      except
        on E: EPyOSError do
        begin
          SetLength(Errors, Length(Errors) + 1);
          Errors[High(Errors)] := TAsyncExc.Create(BindError(E,
            Locals[I].Addr));
        end;
      end;
  if Errors <> nil then
  begin
    Last := Errors[High(Errors)];
    SetLength(Errors, High(Errors));
    Last.RaiseIt;
  end;
  raise EPyOSError.Create('no matching local address with family=' +
    FamilyRepr(Info.Family) + ' found');
end;

procedure TConnectJob.Run;
begin
  try
    Sock := TPySocket.Create(Info.Family, Info.Kind, Info.Proto);
    Sock.SetBlocking(False);
    if HasLocals then
      Bind;
    Loop.SockConnect(Sock, Info.Addr);
  except
    on E: Exception do
    begin
      if E is EPyOSError then
        AddError;
      FreeAndNil(Sock);
      raise;
    end;
  end;
end;

function StrOfExc(const Exc: IAsyncExc): string;
begin
  Result := Exc.Exc.Message;
end;

procedure RaiseConnectErrors(const Errors: TAsyncExcArray; All: Boolean);
var
  I: Integer;
  Same: Boolean;
  Text: string;
begin
  if All then
    raise EAsyncExceptionGroup.CreateGroup('create_connection failed',
      Errors);
  Same := True;
  Text := '';
  for I := 0 to High(Errors) do
  begin
    Same := Same and (StrOfExc(Errors[I]) = StrOfExc(Errors[0]));
    if I > 0 then
      Text := Text + ', ';
    Text := Text + StrOfExc(Errors[I]);
  end;
  if Same then
    Errors[0].RaiseIt;
  raise EPyOSError.Create('Multiple exceptions: ' + Text);
end;

{ checks of create_connection and create_unix_connection }
procedure CheckSslOptions(const Opt: TAsyncNetOptions; UseSsl: Boolean);
begin
  if not IsNone(Opt.SslHandshakeTimeout) and not UseSsl then
    raise EPyValueError.Create(
      'ssl_handshake_timeout is only meaningful with ssl');
  if not IsNone(Opt.SslShutdownTimeout) and not UseSsl then
    raise EPyValueError.Create(
      'ssl_shutdown_timeout is only meaningful with ssl');
end;

function WantsSsl(const Opt: TAsyncNetOptions): Boolean;
begin
  Result := Opt.UseSsl or (Opt.Ssl <> nil);
end;

function HasHostname(const Opt: TAsyncNetOptions): Boolean;
begin
  Result := Opt.HasServerHostname or (Opt.ServerHostname <> '');
end;

procedure CheckStream(Sock: TPySocket);
begin
  if Sock.Kind <> SOCK_STREAM then
    raise EPyValueError.Create('A Stream Socket was expected, got ' +
      Sock.Repr);
end;

function PortText(Port: Integer): string;
begin
  Result := '';
  if Port <> NO_PORT then
    Result := IntToStr(Port);
end;

function TAsyncNetLoop.OpenConnection(const Host, Service: string;
  const Opt: TAsyncNetOptions): TPySocket;
var
  Infos, Locals: TAddrInfoArray;
  HasLocals: Boolean;
  Jobs: array of TConnectJob;
  Keep: array of IInterface;
  Fns: TAsyncFnArray;
  Race: TAsyncRaceResult;
  Errors: TAsyncExcArray;
  I, J, Interleave, Winner: Integer;

  procedure MakeJob(N: Integer);
  begin
    Jobs[N] := TConnectJob.Create;
    Keep[N] := Jobs[N];
    Jobs[N].Loop := Self;
    Jobs[N].Info := Infos[N];
    Jobs[N].Locals := Locals;
    Jobs[N].HasLocals := HasLocals;
  end;

begin
  Interleave := Opt.Interleave;
  if not IsNone(Opt.HappyEyeballsDelay) and (Interleave = 0) then
    Interleave := 1;
  Infos := EnsureResolved(Host, Service, Opt.Family, SOCK_STREAM, Opt.Proto,
    Opt.Flags);
  if Infos = nil then
    raise EPyOSError.Create('getaddrinfo() returned empty list');
  Locals := nil;
  HasLocals := (Opt.LocalHost <> '') or (Opt.LocalPort <> NO_PORT);
  if HasLocals then
  begin
    Locals := EnsureResolved(Opt.LocalHost, PortText(Opt.LocalPort),
      Opt.Family, SOCK_STREAM, Opt.Proto, Opt.Flags);
    if Locals = nil then
      raise EPyOSError.Create('getaddrinfo() returned empty list');
  end;
  if Interleave > 0 then
    Infos := InterleaveInfos(Infos, Interleave);
  Jobs := nil;
  Keep := nil;
  SetLength(Jobs, Length(Infos));
  SetLength(Keep, Length(Infos));
  Winner := -1;
  if IsNone(Opt.HappyEyeballsDelay) then
  begin
    I := 0;
    while (I < Length(Infos)) and (Winner < 0) do
    begin
      MakeJob(I);
      try
        Jobs[I].Run;
        Winner := I;
      except
        on E: EPyOSError do ;
      end;
      Inc(I);
    end;
  end
  else
  begin
    Fns := nil;
    SetLength(Fns, Length(Infos));
    for I := 0 to High(Infos) do
    begin
      MakeJob(I);
      Fns[I] := AsyncFn(@Jobs[I].Run, 'BaseEventLoop._connect_sock');
      Fns[I].Keep := Keep[I];
    end;
    Race := AsyncStaggeredRace(Fns, Opt.HappyEyeballsDelay);
    Winner := Race.Winner;
  end;
  if Winner >= 0 then
  begin
    Result := Jobs[Winner].Sock;
    Jobs[Winner].Sock := nil;
    Exit;
  end;
  Result := nil;
  Errors := nil;
  for I := 0 to High(Jobs) do
    if Jobs[I] <> nil then
      for J := 0 to High(Jobs[I].Errors) do
      begin
        SetLength(Errors, Length(Errors) + 1);
        Errors[High(Errors)] := Jobs[I].Errors[J];
      end;
  RaiseConnectErrors(Errors, Opt.AllErrors);
end;

{ _create_connection_transport; takes Sock over }
procedure TAsyncNetLoop.MakeConnection(var Sock: TPySocket;
  const Factory: IAsyncFactory; const Opt: TAsyncNetOptions; UseSsl,
  ServerSide: Boolean; const ServerHostname: string;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
var
  Waiter: IAsyncFuture;
  Ssl_: SSLProtocol;
  Keep: IAsyncProtocol;
  Raw: IAsyncTransport;
  S: TPySocket;
begin
  Transport := nil;
  Protocol := nil;
  Sock.SetBlocking(False);
  Protocol := Factory.Make;
  Waiter := CreateFuture;
  CheckFd(Sock.Fileno);
  if UseSsl then
  begin
    Ssl_ := SSLProtocol.CreateSsl(Self, Protocol, Opt.Ssl, Waiter,
      ServerSide, ServerHostname, True, Opt.SslHandshakeTimeout,
      Opt.SslShutdownTimeout);
    Keep := Ssl_;
    Transport := Ssl_.FAppKeep;
    S := Sock;
    Sock := nil;
    Raw := _SelectorSocketTransport.CreateStream(Self, S, Keep, nil, NoAddr,
      nil);
    Raw := nil;
  end
  else
  begin
    S := Sock;
    Sock := nil;
    Transport := _SelectorSocketTransport.CreateStream(Self, S, Protocol,
      Waiter, NoAddr, nil);
  end;
  try
    Await(Waiter);
  except
    Transport.Close;
    raise;
  end;
end;

procedure TAsyncNetLoop.CreateConnection(const Factory: IAsyncFactory;
  const Host: string; Port: Integer; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
begin
  CreateConnection(Factory, Host, PortText(Port), Opt, Transport, Protocol);
end;

procedure TAsyncNetLoop.CreateConnection(const Factory: IAsyncFactory;
  const Host, Service: string; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
var
  Sock: TPySocket;
  UseSsl: Boolean;
  Name: string;
begin
  Transport := nil;
  Protocol := nil;
  Sock := Opt.Sock;
  try
    UseSsl := WantsSsl(Opt);
    if HasHostname(Opt) and not UseSsl then
      raise EPyValueError.Create(
        'server_hostname is only meaningful with ssl');
    Name := Opt.ServerHostname;
    if not HasHostname(Opt) and UseSsl then
    begin
      if Host = '' then
        raise EPyValueError.Create('You must set server_hostname when ' +
          'using ssl without a host');
      Name := Host;
    end;
    CheckSslOptions(Opt, UseSsl);
    if Sock <> nil then
      CheckSslSocket(Sock);
    if (Host <> '') or (Service <> '') then
    begin
      if Sock <> nil then
        raise EPyValueError.Create('host/port and sock can not be ' +
          'specified at the same time');
      Sock := OpenConnection(Host, Service, Opt);
    end
    else
    begin
      if Sock = nil then
        raise EPyValueError.Create('host and port was not specified and ' +
          'no sock specified');
      CheckStream(Sock);
    end;
    MakeConnection(Sock, Factory, Opt, UseSsl, False, Name, Transport,
      Protocol);
  finally
    Sock.Free;
  end;
end;

procedure TAsyncNetLoop.ConnectAcceptedSocket(const Factory: IAsyncFactory;
  Sock: TPySocket; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
var
  UseSsl: Boolean;
begin
  Transport := nil;
  Protocol := nil;
  try
    CheckStream(Sock);
    UseSsl := WantsSsl(Opt);
    CheckSslOptions(Opt, UseSsl);
    CheckSslSocket(Sock);
    MakeConnection(Sock, Factory, Opt, UseSsl, True, '', Transport,
      Protocol);
  finally
    Sock.Free;
  end;
end;

type
  { transport.resume_reading as a callback }
  TResumeCall = class(TAsyncCallable)
    Transport: IAsyncTransport;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TResumeCall.Invoke(const Fut: IAsyncFuture);
begin
  Transport.ResumeReading;
end;

function TResumeCall.Describe: string;
begin
  Result := Transport.Impl.ClassName + '.ResumeReading()';
end;

function TAsyncNetLoop.StartTls(const Transport: IAsyncTransport;
  const Protocol: IAsyncProtocol; Context: TSSLContext;
  ServerSide: Boolean; const ServerHostname: string;
  HandshakeTimeout: Double; ShutdownTimeout: Double): IAsyncTransport;
var
  Waiter: IAsyncFuture;
  Ssl_: SSLProtocol;
  Keep: IAsyncProtocol;
  ConMade, Resume: IAsyncHandle;
  R: TResumeCall;
begin
  if Context = nil then
    raise EPyTypeError.Create('sslcontext is expected to be an instance of ' +
      'ssl.SSLContext, got None');
  if not Transport.Impl.StartTlsCompatible then
    raise EPyTypeError.Create('transport ' + Transport.Repr +
      ' is not supported by start_tls()');
  Waiter := CreateFuture;
  Ssl_ := SSLProtocol.CreateSsl(Self, Protocol, Context, Waiter, ServerSide,
    ServerHostname, False, HandshakeTimeout, ShutdownTimeout);
  Keep := Ssl_;
  Result := Ssl_.FAppKeep;
  Transport.PauseReading;
  Transport.SetProtocol(Keep);
  ConMade := CallCallable(MadeCall(Keep, Transport), nil);
  R := TResumeCall.Create;
  R.Transport := Transport;
  Resume := CallCallable(R, nil);
  try
    Await(Waiter);
  except
    Transport.Close;
    ConMade.Cancel;
    Resume.Cancel;
    raise;
  end;
end;

{ ---- servers ---- }

type
  { _accept_connection and _accept_connection2 }
  TAcceptCall = class(TAsyncCallable)
    Server: TNetServer;
    Keep: IAsyncServer;
    Sock: TPySocket;
    Again: Boolean;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  TAcceptJob = class(TInterfacedObject)
    Loop: TAsyncNetLoop;
    Server: TNetServer;
    Keep: IAsyncServer;
    Conn: TPySocket;
    Addr: TSockAddress;
    destructor Destroy; override;
    procedure Run;
  end;

procedure TAcceptCall.Invoke(const Fut: IAsyncFuture);
begin
  if Again then
  begin
    if not Server.FClosed then
      Server.Listen(Sock);
  end
  else
    Server.Accept(Sock);
end;

function TAcceptCall.Describe: string;
begin
  Result := 'BaseSelectorEventLoop._accept_connection()';
end;

destructor TAcceptJob.Destroy;
begin
  Conn.Free;
  inherited Destroy;
end;

procedure TAcceptJob.Run;
var
  Protocol, Wrapped: IAsyncProtocol;
  Transport, Raw: IAsyncTransport;
  Waiter: IAsyncFuture;
  Ssl_: SSLProtocol;
  Context: TAsyncErrorContext;
  C: TPySocket;
begin
  try
    Protocol := Server.FFactory.Make;
    Waiter := Loop.CreateFuture;
    Loop.CheckFd(Conn.Fileno);
    if Server.FOpt.Ssl <> nil then
    begin
      Ssl_ := SSLProtocol.CreateSsl(Loop, Protocol, Server.FOpt.Ssl, Waiter,
        True, '', True, Server.FOpt.SslHandshakeTimeout,
        Server.FOpt.SslShutdownTimeout);
      Wrapped := Ssl_;
      Transport := Ssl_.FAppKeep;
      C := Conn;
      Conn := nil;
      Raw := _SelectorSocketTransport.CreateStream(Loop, C, Wrapped, nil,
        Addr, Server);
      Raw := nil;
    end
    else
    begin
      C := Conn;
      Conn := nil;
      Transport := _SelectorSocketTransport.CreateStream(Loop, C, Protocol,
        Waiter, Addr, Server);
    end;
    try
      Await(Waiter);
    except
      Transport.Close;
      raise;
    end;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      if (E is EAsyncGeneratorExit) or not Loop.Debug then
        Exit;
      Context := AsyncErrorContext('Error on transport creation for ' +
        'incoming connection', E);
      if Protocol <> nil then
        AsyncAddText(Context, 'protocol', Protocol.Repr);
      if Transport <> nil then
        AsyncAddText(Context, 'transport', Transport.Repr);
      Loop.CallExceptionHandler(Context);
    end;
  end;
end;

constructor TNetServer.Create(ALoop: TAsyncNetLoop;
  const ASockets: TSocketArray; const AFactory: IAsyncFactory;
  const Opt: TAsyncNetOptions);
begin
  inherited Create;
  FRef := ALoop.Ref;
  FSockets := ASockets;
  FFactory := AFactory;
  FOpt := Opt;
  FBacklog := Opt.Backlog;
end;

destructor TNetServer.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FSockets) do
    FSockets[I].Free;
  inherited Destroy;
end;

function TNetServer.Repr: string;
var
  I: Integer;
begin
  if FClosed then
    Exit('<Server sockets=()>');
  Result := '<Server sockets=(';
  for I := 0 to High(FSockets) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + AsyncSocketRepr(FSockets[I]);
  end;
  if Length(FSockets) = 1 then
    Result := Result + ',';
  Result := Result + ')>';
end;

procedure TNetServer.Attach;
begin
  Inc(FActive);
end;

procedure TNetServer.Detach;
begin
  Dec(FActive);
  if (FActive = 0) and FClosed then
    Wakeup;
end;

procedure TNetServer.Wakeup;
var
  W: TAsyncFutureArray;
  I: Integer;
begin
  W := FWaiters;
  FWaiters := nil;
  FWoken := True;
  for I := 0 to High(W) do
    if not W[I].Done and (FRef.Loop <> nil) and not FRef.Loop.IsClosed then
      W[I].SetResult(JsonNull);
end;

{ loop._start_serving }
procedure TNetServer.Listen(Sock: TPySocket);
var
  C: TAcceptCall;
begin
  C := TAcceptCall.Create;
  C.Server := Self;
  C.Keep := Self;
  C.Sock := Sock;
  TAsyncNetLoop(FRef.Loop).SetEvents(Sock.Fileno, EVENT_READ, C);
end;

procedure TNetServer.Accept(Sock: TPySocket);
var
  I: Integer;
  Conn: TPySocket;
  Addr: TSockAddress;
  Loop: TAsyncNetLoop;
  Job: TAcceptJob;
  Keep: IInterface;
  Context: TAsyncErrorContext;
  Again: TAcceptCall;
  Fn: TAsyncFn;
begin
  Loop := TAsyncNetLoop(FRef.Loop);
  for I := 1 to FBacklog do
  begin
    { a server that was closed by a protocol }
    if FClosed then
      Exit;
    Conn := nil;
    try
      Conn := Sock.Accept(Addr);
      Conn.SetBlocking(False);
    except
      on E: EPyBlockingIOError do Exit;
      on E: EPyInterruptedError do Exit;
      on E: EPyConnectionAbortedError do Exit;
      on E: EPyOSError do
      begin
        Conn.Free;
        if not ((E.Errno = PY_EMFILE) or (E.Errno = E_NFILE) or
          (E.Errno = E_NOBUFS) or (E.Errno = PY_ENOMEM)) then
          raise;
        Context := AsyncErrorContext('socket.accept() out of system ' +
          'resource', E);
        AsyncAddText(Context, 'socket', AsyncSocketRepr(Sock));
        Loop.CallExceptionHandler(Context);
        Loop.ClearEvents(Sock.Fileno, EVENT_READ);
        Again := TAcceptCall.Create;
        Again.Server := Self;
        Again.Keep := Self;
        Again.Sock := Sock;
        Again.Again := True;
        Loop.CallCallableAt(Loop.Time + ACCEPT_RETRY_DELAY, Again, nil);
        { Python goes on and raises again; the reader is gone }
        Exit;
      end;
    end;
    Job := TAcceptJob.Create;
    Keep := Job;
    Job.Loop := Loop;
    Job.Server := Self;
    Job.Keep := Self;
    Job.Conn := Conn;
    Job.Addr := Addr;
    Fn := AsyncFn(@Job.Run, 'BaseSelectorEventLoop._accept_connection2');
    Fn.Keep := Keep;
    Loop.CreateTask(Coro(Fn));
  end;
end;

procedure TNetServer.DoStartServing;
var
  I: Integer;
begin
  if FServing then
    Exit;
  FServing := True;
  for I := 0 to High(FSockets) do
  begin
    FSockets[I].Listen(FBacklog);
    Listen(FSockets[I]);
  end;
end;

function TNetServer.IsServing: Boolean;
begin
  Result := FServing;
end;

function TNetServer.SocketCount: Integer;
begin
  Result := 0;
  if not FClosed then
    Result := Length(FSockets);
end;

function TNetServer.GetSocket(I: Integer): TPySocket;
begin
  if (I < 0) or (I >= SocketCount) then
    raise EPyIndexError.Create('tuple index out of range');
  Result := FSockets[I];
end;

procedure TNetServer.Close;
var
  I: Integer;
  Keep: IAsyncServer;
begin
  if FClosed then
    Exit;
  Keep := Self;
  FClosed := True;
  for I := 0 to High(FSockets) do
  begin
    if FRef.Loop <> nil then
      TAsyncNetLoop(FRef.Loop).ClearEvents(FSockets[I].Fileno, EVENT_READ);
    FSockets[I].Close;
  end;
  FServing := False;
  if (FForever <> nil) and not FForever.Done and (FRef.Loop <> nil) then
    FForever.Cancel;
  FForever := nil;
  if FActive = 0 then
    Wakeup;
  Keep := nil;
end;

procedure TNetServer.StartServing;
begin
  if FClosed then
    raise EPyRuntimeError.Create('server ' + Repr + ' is closed');
  DoStartServing;
  AsyncSleep(0);
end;

procedure TNetServer.ServeForever;
var
  Exc: IAsyncExc;
begin
  if FForever <> nil then
    raise EPyRuntimeError.Create('server ' + Repr +
      ' is already being awaited on serve_forever()');
  if FClosed then
    raise EPyRuntimeError.Create('server ' + Repr + ' is closed');
  DoStartServing;
  FForever := FRef.Loop.CreateFuture;
  try
    try
      Await(FForever);
    except
      on E: EAsyncCancelledError do
        Exc := AsyncCaptureExc;
    end;
    if Exc = nil then
      Exit;
    try
      Close;
      WaitClosed;
    finally
      Exc.RaiseIt;
    end;
  finally
    FForever := nil;
  end;
end;

procedure TNetServer.WaitClosed;
var
  W: IAsyncFuture;
begin
  if FWoken then
    Exit;
  W := FRef.Loop.CreateFuture;
  SetLength(FWaiters, Length(FWaiters) + 1);
  FWaiters[High(FWaiters)] := W;
  Await(W);
end;

procedure SetReusePort(Sock: TPySocket);
begin
  {$IFDEF LINUX}
  try
    Sock.SetSockOpt(SOL_SOCKET, SO_REUSEPORT, 1);
  except
    on E: EPyOSError do
      raise EPyValueError.Create('reuse_port not supported by socket ' +
        'module, SO_REUSEPORT defined but not implemented.');
  end;
  {$ELSE}
  if Sock <> nil then
    raise EPyValueError.Create(
      'reuse_port not supported by socket module');
  {$ENDIF}
end;

procedure FreeSockets(var Socks: TSocketArray);
var
  I: Integer;
begin
  for I := 0 to High(Socks) do
    Socks[I].Free;
  Socks := nil;
end;

function StartServer(Loop: TAsyncNetLoop; var Socks: TSocketArray;
  const Factory: IAsyncFactory; const Opt: TAsyncNetOptions): IAsyncServer;
var
  I: Integer;
  S: TNetServer;
begin
  for I := 0 to High(Socks) do
    Socks[I].SetBlocking(False);
  S := TNetServer.Create(Loop, Socks, Factory, Opt);
  Result := S;
  Socks := nil;
  if not Opt.NoStartServing then
  begin
    S.DoStartServing;
    AsyncSleep(0);
  end;
end;

function TAsyncNetLoop.CreateServer(const Factory: IAsyncFactory;
  const Host: string; Port: Integer; const Opt: TAsyncNetOptions):
  IAsyncServer;
begin
  Result := CreateServer(Factory, [Host], Port, Opt);
end;

type
  { _create_server_getaddrinfo }
  TServerInfoJob = class(TInterfacedObject)
    Loop: TAsyncNetLoop;
    Host, Service: string;
    Family, Flags: Integer;
    Infos: TAddrInfoArray;
    procedure Run;
  end;

procedure TServerInfoJob.Run;
begin
  Infos := Loop.EnsureResolved(Host, Service, Family, SOCK_STREAM, 0, Flags);
  if Infos = nil then
    raise EPyOSError.Create('getaddrinfo(' + PythonReprStr(Host) +
      ') returned empty list');
end;

function TAsyncNetLoop.CreateServer(const Factory: IAsyncFactory;
  const Hosts: array of string; Port: Integer; const Opt: TAsyncNetOptions):
  IAsyncServer;
var
  Socks: TSocketArray;
  Jobs: array of TServerInfoJob;
  Coros: array of IAwaitable;
  Infos: TAddrInfoArray;
  Fn: TAsyncFn;
  Keep: IInterface;
  I, J, K: Integer;
  Reuse, Known: Boolean;
  Sock: TPySocket;
  Text: string;
  Err: EPyOSError;
begin
  Socks := nil;
  if Opt.Sock <> nil then
  begin
    SetLength(Socks, 1);
    Socks[0] := Opt.Sock;
  end;
  try
    if Opt.UseSsl then
      raise EPyTypeError.Create(
        'ssl argument must be an SSLContext or None');
    CheckSslOptions(Opt, Opt.Ssl <> nil);
    if Opt.Sock <> nil then
      CheckSslSocket(Opt.Sock);
    if (Port = NO_PORT) and (Length(Hosts) = 1) and (Hosts[0] = '') then
    begin
      if Opt.Sock = nil then
        raise EPyValueError.Create(
          'Neither host/port nor sock were specified');
      CheckStream(Opt.Sock);
      Exit(StartServer(Self, Socks, Factory, Opt));
    end;
    if Opt.Sock <> nil then
      raise EPyValueError.Create('host/port and sock can not be specified ' +
        'at the same time');
    Reuse := Opt.ReuseAddress = atTrue;
    {$IFDEF UNIX}
    if Opt.ReuseAddress = atDefault then
      Reuse := True;
    {$ENDIF}
    Jobs := nil;
    Coros := nil;
    SetLength(Jobs, Length(Hosts));
    SetLength(Coros, Length(Hosts));
    for I := 0 to High(Hosts) do
    begin
      Jobs[I] := TServerInfoJob.Create;
      Keep := Jobs[I];
      Jobs[I].Loop := Self;
      Jobs[I].Host := Hosts[I];
      Jobs[I].Service := PortText(Port);
      Jobs[I].Family := Opt.Family;
      Jobs[I].Flags := AI_PASSIVE;
      if Opt.HasFlags or (Opt.Flags <> 0) then
        Jobs[I].Flags := Opt.Flags;
      Fn := AsyncFn(@Jobs[I].Run,
        'BaseEventLoop._create_server_getaddrinfo');
      Fn.Keep := Keep;
      Coros[I] := Coro(Fn);
    end;
    Fn := Default(TAsyncFn);
    Keep := nil;
    Await(AsyncGather(Coros));
    { a set in Python }
    Infos := nil;
    for I := 0 to High(Jobs) do
      for J := 0 to High(Jobs[I].Infos) do
      begin
        Known := False;
        for K := 0 to High(Infos) do
          Known := Known or ((Infos[K].Family = Jobs[I].Infos[J].Family) and
            SameAddr(Infos[K].Addr, Jobs[I].Infos[J].Addr));
        if Known then
          Continue;
        SetLength(Infos, Length(Infos) + 1);
        Infos[High(Infos)] := Jobs[I].Infos[J];
      end;
    Coros := nil;
    for I := 0 to High(Infos) do
    begin
      try
        Sock := TPySocket.Create(Infos[I].Family, Infos[I].Kind,
          Infos[I].Proto);
      except
        on E: EPyOSError do Continue;
      end;
      SetLength(Socks, Length(Socks) + 1);
      Socks[High(Socks)] := Sock;
      if Reuse then
        Sock.SetSockOpt(SOL_SOCKET, SO_REUSEADDR, 1);
      if (Opt.ReusePort = atTrue) and ((Infos[I].Family = AF_INET) or
        (Infos[I].Family = AF_INET6)) then
        SetReusePort(Sock);
      if Infos[I].Family = AF_INET6 then
        Sock.SetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY, 1);
      Err := nil;
      try
        Sock.Bind(Infos[I].Addr);
      except
        on E: EPyOSError do
          if E.Errno = PY_EADDRNOTAVAIL then
          begin
            Sock.Free;
            SetLength(Socks, High(Socks));
          end
          else
            Err := BindError(E, Infos[I].Addr);
      end;
      if Err <> nil then
        raise Err;
    end;
    if Socks = nil then
    begin
      Text := '';
      for I := 0 to High(Infos) do
      begin
        if I > 0 then
          Text := Text + ', ';
        Text := Text + AddrRepr(Infos[I].Addr);
      end;
      raise EPyOSError.Create('could not bind on any address out of [' +
        Text + ']');
    end;
    Result := StartServer(Self, Socks, Factory, Opt);
  finally
    FreeSockets(Socks);
  end;
end;

{ ---- Unix sockets ---- }

{$IFDEF UNIX}
{ removes a socket that nobody uses any more }
procedure UnlinkSocket(const Path: RawByteString);
var
  Info: BaseUnix.Stat;
  Err: Integer;
  Box: IAsyncExc;
begin
  Err := 0;
  if fpStat(Path, Info) <> 0 then
    Err := fpGetErrno
  else if fpS_ISSOCK(Info.st_mode) and (fpUnlink(Path) <> 0) then
    Err := fpGetErrno;
  if (Err <> 0) and (Err <> ESysENOENT) then
  begin
    Box := TAsyncExc.Create(PyOSError(Err, PythonReprStr(Path)));
    LogGetLogger('asyncio').Error('Unable to check or remove stale UNIX ' +
      'socket ' + PythonReprStr(Path) + ': ' + Box.Repr);
  end;
end;

procedure CheckUnixSocket(Sock: TPySocket);
begin
  if (Sock.Family <> AF_UNIX) or (Sock.Kind <> SOCK_STREAM) then
    raise EPyValueError.Create('A UNIX Domain Stream Socket was expected, ' +
      'got ' + Sock.Repr);
end;

procedure TAsyncNetLoop.CreateUnixConnection(const Factory: IAsyncFactory;
  const Path: RawByteString; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
var
  Sock: TPySocket;
  UseSsl: Boolean;
begin
  Transport := nil;
  Protocol := nil;
  Sock := Opt.Sock;
  try
    UseSsl := WantsSsl(Opt);
    if UseSsl then
    begin
      if not HasHostname(Opt) then
        raise EPyValueError.Create(
          'you have to pass server_hostname when using ssl');
    end
    else if HasHostname(Opt) then
      raise EPyValueError.Create(
        'server_hostname is only meaningful with ssl');
    CheckSslOptions(Opt, UseSsl);
    if Path <> '' then
    begin
      if Sock <> nil then
        raise EPyValueError.Create('path and sock can not be specified at ' +
          'the same time');
      Sock := TPySocket.Create(AF_UNIX, SOCK_STREAM, 0);
      Sock.SetBlocking(False);
      SockConnect(Sock, UnixAddr(Path));
    end
    else
    begin
      if Sock = nil then
        raise EPyValueError.Create('no path and sock were specified');
      CheckUnixSocket(Sock);
    end;
    MakeConnection(Sock, Factory, Opt, UseSsl, False, Opt.ServerHostname,
      Transport, Protocol);
  finally
    Sock.Free;
  end;
end;

function TAsyncNetLoop.CreateUnixServer(const Factory: IAsyncFactory;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
var
  Socks: TSocketArray;
  Err: EPyOSError;
begin
  Socks := nil;
  if Opt.Sock <> nil then
  begin
    SetLength(Socks, 1);
    Socks[0] := Opt.Sock;
  end;
  try
    if Opt.UseSsl then
      raise EPyTypeError.Create(
        'ssl argument must be an SSLContext or None');
    CheckSslOptions(Opt, Opt.Ssl <> nil);
    if Path <> '' then
    begin
      if Opt.Sock <> nil then
        raise EPyValueError.Create('path and sock can not be specified at ' +
          'the same time');
      SetLength(Socks, 1);
      Socks[0] := nil;
      Socks[0] := TPySocket.Create(AF_UNIX, SOCK_STREAM);
      if Path[1] <> #0 then
        UnlinkSocket(Path);
      Err := nil;
      try
        Socks[0].Bind(UnixAddr(Path));
      except
        on E: EPyOSError do
        begin
          if E.Errno <> PY_EADDRINUSE then
            raise;
          Err := PyOSErrorText(E.Errno, 'Address ' + PythonReprStr(Path) +
            ' is already in use');
        end;
      end;
      if Err <> nil then
        raise Err;
    end
    else
    begin
      if Opt.Sock = nil then
        raise EPyValueError.Create(
          'path was not specified, and no sock specified');
      CheckUnixSocket(Opt.Sock);
    end;
    Result := StartServer(Self, Socks, Factory, Opt);
  finally
    FreeSockets(Socks);
  end;
end;
{$ELSE}
{$PUSH}{$WARN 5024 OFF}{$WARN 5033 OFF}
procedure TAsyncNetLoop.CreateUnixConnection(const Factory: IAsyncFactory;
  const Path: RawByteString; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;

function TAsyncNetLoop.CreateUnixServer(const Factory: IAsyncFactory;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
begin
  Result := nil;
  NotImplemented;
end;
{$POP}
{$ENDIF}

{ ---- datagrams ---- }

procedure TAsyncNetLoop.CreateDatagramEndpoint(const Factory: IAsyncFactory;
  const Local, Remote: TSockAddress; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
type
  TPair = record
    Family, Proto: Integer;
    Addrs: array[0..1] of TSockAddress;
  end;
var
  Pairs: array of TPair;
  Sock, S: TPySocket;
  Waiter: IAsyncFuture;
  First: IAsyncExc;
  I, J, K, N: Integer;
  Infos: TAddrInfoArray;
  Remote_: TSockAddress;
  Text: string;

  procedure AddText(const Name, Value: string);
  begin
    if Text <> '' then
      Text := Text + ', ';
    Text := Text + Name + '=' + Value;
  end;

  function Given(Which: Integer): TSockAddress;
  begin
    if Which = 0 then
      Result := Local
    else
      Result := Remote;
  end;

  function Pair(AFamily, AProto: Integer): Integer;
  begin
    Result := 0;
    while (Result < Length(Pairs)) and not
      ((Pairs[Result].Family = AFamily) and
      (Pairs[Result].Proto = AProto)) do
      Inc(Result);
    if Result < Length(Pairs) then
      Exit;
    SetLength(Pairs, Result + 1);
    Pairs[Result].Family := AFamily;
    Pairs[Result].Proto := AProto;
    Pairs[Result].Addrs[0] := NoAddr;
    Pairs[Result].Addrs[1] := NoAddr;
  end;

  { the socket for one pair; an OSError is kept }
  function Open(const P: TPair): Boolean;
  begin
    Result := False;
    try
      Sock := TPySocket.Create(P.Family, SOCK_DGRAM, P.Proto);
      if Opt.ReusePort = atTrue then
        SetReusePort(Sock);
      if Opt.AllowBroadcast then
        Sock.SetSockOpt(SOL_SOCKET, SO_BROADCAST, 1);
      Sock.SetBlocking(False);
      if Local.Shape <> asNone then
        Sock.Bind(P.Addrs[0]);
      if Remote.Shape <> asNone then
      begin
        if not Opt.AllowBroadcast then
          SockConnect(Sock, P.Addrs[1]);
        Remote_ := P.Addrs[1];
      end;
      Result := True;
    except
      on E: EPyOSError do
      begin
        FreeAndNil(Sock);
        if First = nil then
          First := AsyncBoxCopy(E);
      end;
    end;
  end;

begin
  Transport := nil;
  Protocol := nil;
  Pairs := nil;
  Remote_ := NoAddr;
  Sock := Opt.Sock;
  try
    if Sock <> nil then
    begin
      if Sock.Kind = SOCK_STREAM then
        raise EPyValueError.Create('A datagram socket was expected, got ' +
          Sock.Repr);
      Text := '';
      if Local.Shape <> asNone then
        AddText('local_addr', AddrRepr(Local));
      if Remote.Shape <> asNone then
        AddText('remote_addr', AddrRepr(Remote));
      if Opt.Family <> 0 then
        AddText('family', IntToStr(Opt.Family));
      if Opt.Proto <> 0 then
        AddText('proto', IntToStr(Opt.Proto));
      if Opt.Flags <> 0 then
        AddText('flags', IntToStr(Opt.Flags));
      if Opt.ReusePort = atTrue then
        AddText('reuse_port', 'True');
      if Opt.AllowBroadcast then
        AddText('allow_broadcast', 'True');
      if Text <> '' then
        raise EPyValueError.Create('socket modifier keyword arguments can ' +
          'not be used when sock is specified. (' + Text + ')');
      Sock.SetBlocking(False);
    end
    else
    begin
      if (Local.Shape = asNone) and (Remote.Shape = asNone) then
      begin
        if Opt.Family = 0 then
          raise EPyValueError.Create('unexpected address family');
        Pair(Opt.Family, Opt.Proto);
      end
      else if (Local.Shape = asUnix) or (Remote.Shape = asUnix) then
      begin
        {$IFDEF UNIX}
        K := Pair(AF_UNIX, Opt.Proto);
        Pairs[K].Addrs[0] := Local;
        Pairs[K].Addrs[1] := Remote;
        if (Local.Path <> '') and (Local.Path[1] <> #0) then
          UnlinkSocket(Local.Path);
        {$ENDIF}
      end
      else
      begin
        for I := 0 to 1 do
          if Given(I).Shape <> asNone then
          begin
            Infos := EnsureResolved(Given(I).Host, IntToStr(Given(I).Port),
              Opt.Family, SOCK_DGRAM, Opt.Proto, Opt.Flags);
            if Infos = nil then
              raise EPyOSError.Create('getaddrinfo() returned empty list');
            for J := 0 to High(Infos) do
            begin
              K := Pair(Infos[J].Family, Infos[J].Proto);
              Pairs[K].Addrs[I] := Infos[J].Addr;
            end;
          end;
        N := 0;
        for I := 0 to High(Pairs) do
          if not (((Local.Shape <> asNone) and
            (Pairs[I].Addrs[0].Shape = asNone)) or
            ((Remote.Shape <> asNone) and
            (Pairs[I].Addrs[1].Shape = asNone))) then
          begin
            Pairs[N] := Pairs[I];
            Inc(N);
          end;
        SetLength(Pairs, N);
        if N = 0 then
          raise EPyValueError.Create('can not get address information');
      end;
      for I := 0 to High(Pairs) do
        if Open(Pairs[I]) then
          Break;
      if Sock = nil then
        First.RaiseIt;
    end;
    Protocol := Factory.Make;
    Waiter := CreateFuture;
    CheckFd(Sock.Fileno);
    S := Sock;
    Sock := nil;
    Transport := _SelectorDatagramTransport.CreateDatagram(Self, S,
      Protocol, Remote_, Waiter);
  finally
    Sock.Free;
  end;
  try
    Await(Waiter);
  except
    Transport.Close;
    raise;
  end;
end;
