{ connections, servers and datagram endpoints of base_events.py,
  selector_events.py and unix_events.py }

{ _ipaddr_info; False for None }
function IpAddrInfo(const Host, Service: string; Family, Kind,
  Proto: Integer; FlowInfo, ScopeId: LongWord; out Info: TAddrInfo): Boolean;
var
  Port, Code, I: Integer;
  Families: array[0..1] of Integer;
begin
  { False: ask the resolver instead }
  Result := False;
  Info := Default(TAddrInfo);
  if not ((Proto = 0) or (Proto = IPPROTO_TCP) or (Proto = IPPROTO_UDP)) or
    (Host = '') then
    Exit;
  { only these two kinds are handled here }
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
    { a service with a name needs the resolver }
    if Code <> 0 then
      Exit;
  end;
  { an address with a zone, such as fe80::1%eth0 }
  if Pos('%', Host) > 0 then
    Exit;
  Families[0] := Family;
  Families[1] := Family;
  { try both kinds of address }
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
      { not an address of this kind }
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
  { a host that is an address already needs no lookup }
  if IpAddrInfo(Host, Service, Family, Kind, Proto, FlowInfo, ScopeId,
    Info) then
  begin
    Result := nil;
    SetLength(Result, 1);
    Result[0] := Info;
  end
  else
    { this may take a while; it blocks the loop unless it is overridden }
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
  { one list for each family, in the order in which they come up }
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
  { take a few more of the first family at the start }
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
  { then one of each family in turn }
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
  { nil when the connection has taken the socket over }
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
    { only addresses of the same family fit }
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
    { raise the last error, as all have been tried }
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
    { lets the other coroutines run until the connection stands }
    Loop.SockConnect(Sock, Info.Addr);
  except
    on E: Exception do
    begin
      if E is EPyOSError then
        { the error is kept for the message at the end }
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
  { the caller wants every error in a group }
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
  { all the same, so one of them says it all }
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
  { UseSsl asks for a default context }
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
  { how many of the first family come before the others }
  Interleave := Opt.Interleave;
  if not IsNone(Opt.HappyEyeballsDelay) and (Interleave = 0) then
    Interleave := 1;
  { more than one address may belong to the host }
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
  { one address after the other }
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
        { this one failed; try the next }
        on E: EPyOSError do ;
      end;
      Inc(I);
    end;
  end
  { several at once, each one a little later than the one before }
  else
  begin
    Fns := nil;
    SetLength(Fns, Length(Infos));
    for I := 0 to High(Infos) do
    begin
      MakeJob(I);
      { the race keeps the job alive through Keep }
      Fns[I] := AsyncFn(@Jobs[I].Run, 'BaseEventLoop._connect_sock');
      Fns[I].Keep := Keep[I];
    end;
    Race := AsyncStaggeredRace(Fns, Opt.HappyEyeballsDelay);
    Winner := Race.Winner;
  end;
  if Winner >= 0 then
  begin
    { take the socket out of the job, or it would be closed with it }
    Result := Jobs[Winner].Sock;
    Jobs[Winner].Sock := nil;
    Exit;
  end;
  Result := nil;
  Errors := nil;
  { nobody has won: collect all errors }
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
{ _make_socket_transport of the selector loop }
function TAsyncNetLoop.MakeSocketTransport(Sock: TPySocket;
  const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture;
  const PeerName: TSockAddress; Server: TObject): IAsyncTransport;
begin
  Result := _SelectorSocketTransport.CreateStream(Self, Sock, Protocol,
    Waiter, PeerName, TNetServer(Server));
end;

{ _make_datagram_transport of the selector loop }
function TAsyncNetLoop.MakeDatagramTransport(Sock: TPySocket;
  const Protocol: IAsyncProtocol; const Address: TSockAddress;
  const Waiter: IAsyncFuture): IAsyncTransport;
begin
  Result := _SelectorDatagramTransport.CreateDatagram(Self, Sock,
    Protocol, Address, Waiter);
end;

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
  { the loop must never block on it }
  Sock.SetBlocking(False);
  Protocol := Factory.Make;
  Waiter := CreateFuture;
  CheckFd(Sock.Fileno);
  if UseSsl then
  { the protocol of the user sits on top of the one for TLS }
  begin
    Ssl_ := SSLProtocol.CreateSsl(Self, Protocol, Opt.Ssl, Waiter,
      ServerSide, ServerHostname, True, Opt.SslHandshakeTimeout,
      Opt.SslShutdownTimeout);
    { the transport below holds it later; until then this variable does }
    Keep := Ssl_;
    Transport := Ssl_.FAppKeep;
    { from here on the transport owns the socket }
    S := Sock;
    Sock := nil;
    { no waiter here, as the handshake wakes it later }
    Raw := MakeSocketTransport(S, Keep, nil, NoAddr, nil);
    Raw := nil;
  end
  else
  begin
    S := Sock;
    Sock := nil;
    Transport := MakeSocketTransport(S, Protocol, Waiter, NoAddr, nil);
  end;
  try
    { wait until ConnectionMade was called, or the handshake is done }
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
    { the name that the certificate has to match }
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
      { the program must not pass a TLS socket }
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
      { a socket that is connected already }
      CheckStream(Sock);
    end;
    MakeConnection(Sock, Factory, Opt, UseSsl, False, Name, Transport,
      Protocol);
    if Debug then
      LogDebug(AsyncSocketRepr(Transport.GetSocket) + ' connected to ' +
        HostText(Host) + ':' + PortRepr(Service) + ': (' + Transport.Repr +
        ', ' + Protocol.Repr + ')');
  { nil when a transport has taken it }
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
    if Debug then
      LogDebug(AsyncSocketRepr(Transport.GetSocket) + ' handled: (' +
        Transport.Repr + ', ' + Protocol.Repr + ')');
  finally
    { also closed when an option was wrong }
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
  { there is no default here }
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
  { the program talks to this one from now on }
  Result := Ssl_.FAppKeep;
  { no byte may be read before the protocol was changed }
  Transport.PauseReading;
  Transport.SetProtocol(Keep);
  { these two run in this order, after the change }
  ConMade := CallCallable(MadeCall(Keep, Transport), nil);
  R := TResumeCall.Create;
  R.Transport := Transport;
  Resume := CallCallable(R, nil);
  try
    Await(Waiter);
  except
    Transport.Close;
    { the calls may still be waiting in the queue }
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
  { try again after a lack of descriptors }
  if Again then
  begin
    if not Server.FClosed then
      Server.Listen(Sock);
  end
  else
    { somebody wants to connect }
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
    { a new protocol for each connection }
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
      { the transport owns it from here on }
      Conn := nil;
      Raw := Loop.MakeSocketTransport(C, Wrapped, nil, Addr, Server);
      Raw := nil;
    end
    else
    begin
      C := Conn;
      Conn := nil;
      Transport := Loop.MakeSocketTransport(C, Protocol, Waiter, Addr,
        Server);
    end;
    try
      { for TLS this waits until the handshake is done }
      Await(Waiter);
    except
      Transport.Close;
      raise;
    end;
  except
    on E: Exception do
    begin
      { KeyboardInterrupt and its like go on }
      if AsyncIsBaseError(E) then
        raise;
      { a failed handshake is common, so it shows in debug mode only }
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
  { a tuple of one keeps its comma }
  if Length(FSockets) = 1 then
    Result := Result + ',';
  Result := Result + ')>';
end;

procedure TNetServer.Attach;
begin
  { one more connection of this server }
  Inc(FActive);
end;

procedure TNetServer.Detach;
begin
  Dec(FActive);
  { the last connection is gone, and no new one can come }
  if (FActive = 0) and FClosed then
    Wakeup;
end;

procedure TNetServer.Wakeup;
var
  W: TAsyncFutureArray;
  I: Integer;
begin
  { a new waiter may be added while these are woken }
  W := FWaiters;
  FWaiters := nil;
  FWoken := True;
  for I := 0 to High(W) do
    { the loop may be gone when the program ends }
    if not W[I].Done and (FRef.Loop <> nil) and not FRef.Loop.IsClosed then
      W[I].SetResult(JsonNull);
end;

{ _start_serving of the selector loop }
procedure TAsyncNetLoop.StartListening(Server: TObject; Sock: TPySocket);
var
  C: TAcceptCall;
begin
  C := TAcceptCall.Create;
  C.Server := TNetServer(Server);
  { the handle keeps the server alive while it listens }
  C.Keep := TNetServer(Server);
  C.Sock := Sock;
  SetEvents(Sock.Fileno, EVENT_READ, C);
end;

{ _stop_serving of the selector loop }
procedure TAsyncNetLoop.StopListening(Sock: TPySocket);
begin
  ClearEvents(Sock.Fileno, EVENT_READ);
  Sock.Close;
end;

procedure TNetServer.Listen(Sock: TPySocket);
begin
  TAsyncNetLoop(FRef.Loop).StartListening(Self, Sock);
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
  { take as many as are waiting, but not for ever }
  for I := 1 to FBacklog do
  begin
    { a server that was closed by a protocol }
    if FClosed then
      Exit;
    Conn := nil;
    try
      Conn := Sock.Accept(Addr);
      if Loop.Debug then
        LogDebug(Repr + ' got a new connection from ' + AddrRepr(Addr) +
          ': ' + Conn.Repr);
      Conn.SetBlocking(False);
    except
      { nobody is waiting any more }
      on E: EPyBlockingIOError do Exit;
      on E: EPyInterruptedError do Exit;
      { the other side gave up already }
      on E: EPyConnectionAbortedError do Exit;
      on E: EPyOSError do
      begin
        { nil unless SetBlocking failed }
        Conn.Free;
        { any other error is a real one }
        if not ((E.Errno = PY_EMFILE) or (E.Errno = E_NFILE) or
          (E.Errno = E_NOBUFS) or (E.Errno = PY_ENOMEM)) then
          raise;
        Context := AsyncErrorContext('socket.accept() out of system ' +
          'resource', E);
        AsyncAddText(Context, 'socket', AsyncSocketRepr(Sock));
        Loop.CallExceptionHandler(Context);
        { stop listening for a moment, or this would come up again and again }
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
    { the connection is set up in a task, so that others can be accepted }
    Fn := AsyncFn(@Job.Run, 'BaseSelectorEventLoop._accept_connection2');
    Fn.Keep := Keep;
    Loop.CreateTask(Coro(Fn));
  end;
end;

procedure TNetServer.DoStartServing;
var
  I: Integer;
begin
  { a second call does nothing }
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
  { a closed server has no sockets, as in Python }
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
  { the last reference may be dropped below }
  Keep := Self;
  FClosed := True;
  for I := 0 to High(FSockets) do
    { the loop may be freed before the server }
    if FRef.Loop <> nil then
      TAsyncNetLoop(FRef.Loop).StopListening(FSockets[I])
    else
      FSockets[I].Close;
  FServing := False;
  { let ServeForever end }
  if (FForever <> nil) and not FForever.Done and (FRef.Loop <> nil) then
    FForever.Cancel;
  FForever := nil;
  { no connection is left, so WaitClosed can go on }
  if FActive = 0 then
    Wakeup;
  Keep := nil;
end;

procedure TNetServer.StartServing;
begin
  if FClosed then
    raise EPyRuntimeError.Create('server ' + Repr + ' is closed');
  DoStartServing;
  { let the loop run once, so that it listens when this returns }
  AsyncSleep(0);
end;

procedure TNetServer.ServeForever;
var
  Exc: IAsyncExc;
begin
  { only one coroutine may wait here }
  if FForever <> nil then
    raise EPyRuntimeError.Create('server ' + Repr +
      ' is already being awaited on serve_forever()');
  if FClosed then
    raise EPyRuntimeError.Create('server ' + Repr + ' is closed');
  DoStartServing;
  { nothing sets a result, so this waits until it is cancelled }
  FForever := FRef.Loop.CreateFuture;
  try
    try
      Await(FForever);
    except
      on E: EAsyncCancelledError do
        Exc := AsyncCaptureExc;
    end;
    { a normal end cannot happen, but do no harm }
    if Exc = nil then
      Exit;
    try
      { a cancelled server closes and then passes the cancellation on }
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
  { the last connection has ended before }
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
  { a very old system may know the name but not the option }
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
  { the server owns the sockets from here on }
  S := TNetServer.Create(Loop, Socks, Factory, Opt);
  Result := S;
  { so that the caller does not free them }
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
    { what to look up for one of the hosts }
    Host, Service: string;
    Family, Flags: Integer;
    Infos: TAddrInfoArray;
    procedure Run;
  end;

procedure TServerInfoJob.Run;
begin
  { this one is passive: it finds addresses to listen on }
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
    { freed below when something is wrong, as in Python }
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
    { no address at all: use the socket of the caller }
    if (Port = NO_PORT) and (Length(Hosts) = 1) and (Hosts[0] = '') then
    begin
      if Opt.Sock = nil then
        raise EPyValueError.Create(
          'Neither host/port nor sock were specified');
      CheckStream(Opt.Sock);
      Result := StartServer(Self, Socks, Factory, Opt);
      if Debug then
        LogInfo(Result.Repr + ' is serving');
      Exit;
    end;
    if Opt.Sock <> nil then
      raise EPyValueError.Create('host/port and sock can not be specified ' +
        'at the same time');
    Reuse := Opt.ReuseAddress = atTrue;
    {$IFDEF UNIX}
    if Opt.ReuseAddress = atDefault then
      { on by default, so that a server can start again at once }
      Reuse := True;
    {$ENDIF}
    Jobs := nil;
    Coros := nil;
    SetLength(Jobs, Length(Hosts));
    SetLength(Coros, Length(Hosts));
    for I := 0 to High(Hosts) do
    begin
      { look up all hosts at the same time }
      Jobs[I] := TServerInfoJob.Create;
      Keep := Jobs[I];
      Jobs[I].Loop := Self;
      Jobs[I].Host := Hosts[I];
      Jobs[I].Service := PortText(Port);
      Jobs[I].Family := Opt.Family;
      { an empty host means all addresses of this machine }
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
    { raises the first error of a lookup }
    Await(AsyncGather(Coros));
    { a set in Python }
    Infos := nil;
    for I := 0 to High(Jobs) do
      for J := 0 to High(Jobs[I].Infos) do
      begin
        { the same address may come from two hosts }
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
        { the system may lack this family }
        on E: EPyOSError do
        begin
          if Debug then
            LogWarning('create_server() failed to create socket.socket(' +
              FamilyRepr(Infos[I].Family) + ', ' + KindRepr(Infos[I].Kind) +
              ', ' + IntToStr(Infos[I].Proto) + ')');
          Continue;
        end;
      end;
      SetLength(Socks, Length(Socks) + 1);
      Socks[High(Socks)] := Sock;
      if Reuse then
        Sock.SetSockOpt(SOL_SOCKET, SO_REUSEADDR, 1);
      if (Opt.ReusePort = atTrue) and ((Infos[I].Family = AF_INET) or
        (Infos[I].Family = AF_INET6)) then
        SetReusePort(Sock);
      { or it would take the same port of IPv4 as well }
      if Infos[I].Family = AF_INET6 then
        Sock.SetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY, 1);
      Err := nil;
      try
        Sock.Bind(Infos[I].Addr);
      except
        on E: EPyOSError do
          { an address that this machine does not have is skipped }
          if E.Errno = PY_EADDRNOTAVAIL then
          begin
            Sock.Free;
            SetLength(Socks, High(Socks));
            if Debug then
            begin
              Err := BindError(E, Infos[I].Addr);
              { str() of an OSError with two arguments has the number }
              LogWarning(Err.StrError);
              FreeAndNil(Err);
            end;
          end
          else
            Err := BindError(E, Infos[I].Addr);
      end;
      { raised out here, so that the text of the new error counts }
      if Err <> nil then
        raise Err;
    end;
    { not a single address could be used }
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
    if Debug then
      LogInfo(Result.Repr + ' is serving');
  finally
    { nil when the server has them }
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
  { stat follows links, as in Python }
  if fpStat(Path, Info) <> 0 then
    Err := fpGetErrno
  { remove it only when it is a socket, never a file }
  else if fpS_ISSOCK(Info.st_mode) and (fpUnlink(Path) <> 0) then
    Err := fpGetErrno;
  { a path that does not exist is what we want }
  if (Err <> 0) and (Err <> ESysENOENT) then
  begin
    Box := TAsyncExc.Create(PyOSError(Err, PythonReprStr(Path)));
    LogGetLogger('asyncio').Error('Unable to check or remove stale UNIX ' +
      'socket ' + PythonReprStr(Path) + ': ' + AsyncExcRepr(Box.Exc));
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
          { there is no host whose name could be used }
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
      { a name that starts with a zero byte is no file }
      if Path[1] <> #0 then
        UnlinkSocket(Path);
      Err := nil;
      try
        Socks[0].Bind(UnixAddr(Path));
      except
        on E: EPyOSError do
        begin
          { other errors stay as they are }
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

function AddrOrNone(const A: TSockAddress): string;
begin
  if A.Shape = asNone then
    Result := 'None'
  else
    Result := AddrRepr(A);
end;

procedure TAsyncNetLoop.CreateDatagramEndpoint(const Factory: IAsyncFactory;
  const Local, Remote: TSockAddress; const Opt: TAsyncNetOptions;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
type
  TPair = record
    { the two addresses must be of the same family to be used together }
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

  { the number of the pair, which is added when it is new }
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
        { with broadcast the address may be one that cannot be connected to }
        if not Opt.AllowBroadcast then
          SockConnect(Sock, P.Addrs[1]);
        Remote_ := P.Addrs[1];
      end;
      Result := True;
    except
      on E: EPyOSError do
      begin
        FreeAndNil(Sock);
        { only the first error is raised at the end }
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
    { with a socket of the caller nothing else may be given }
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
      { a socket without any address needs a family }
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
          { look up the local address first, then the other one }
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
        { keep only the pairs that have all addresses that were asked for }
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
      { the first pair that works is taken }
      for I := 0 to High(Pairs) do
        if Open(Pairs[I]) then
          Break;
      { none of them worked }
      if Sock = nil then
        First.RaiseIt;
    end;
    Protocol := Factory.Make;
    Waiter := CreateFuture;
    CheckFd(Sock.Fileno);
    { the transport owns the socket from here on }
    S := Sock;
    Sock := nil;
    Transport := MakeDatagramTransport(S, Protocol, Remote_, Waiter);
  finally
    Sock.Free;
  end;
  if Debug then
  begin
    Text := ' created: (' + Transport.Repr + ', ' + Protocol.Repr + ')';
    Text := 'remote_addr=' + AddrOrNone(Remote) + Text;
    if Local.Shape <> asNone then
      LogInfo('Datagram endpoint local_addr=' + AddrOrNone(Local) + ' ' + Text)
    else
      LogDebug('Datagram endpoint ' + Text);
  end;
  try
    Await(Waiter);
  except
    Transport.Close;
    raise;
  end;
end;
