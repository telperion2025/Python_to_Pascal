{ the transports of selector_events.py }

type
  { a transport of a loop, which can be freed before it }
  TNetTransport = class(TAsyncTransport)
  private
    FLoop: TAsyncNetLoop;        { nil when the connection is over }
    procedure SetReader(Fd: Integer; Fn: TAsyncDoneCallback);
    procedure SetWriter(Fd: Integer; Fn: TAsyncDoneCallback);
    procedure RemoveReader(Fd: Integer);
    procedure RemoveWriter(Fd: Integer);
    procedure CallSoon(const Fn: IAsyncCallable);
    procedure CallMethod(Fn: TAsyncDoneCallback;
      const Fut: IAsyncFuture = nil);
  protected
    { the descriptor it owns in the loop, or -1 }
    function UsedFd: Integer; virtual;
    { the loop goes away }
    procedure Abandon; virtual;
  public
    constructor CreateNet(ALoop: TAsyncNetLoop);
    destructor Destroy; override;
  end;

  { _FlowControlMixin }
  TFlowTransport = class(TNetTransport)
  private
    FProtocol: IAsyncProtocol;
    FProtocolPaused: Boolean;
    FHighWater, FLowWater: Int64;
    procedure SetLimits(High, Low: Int64);
    procedure MaybePauseProtocol;
    procedure MaybeResumeProtocol;
    procedure ReportError(const Message: string; const Exc: IAsyncExc);
  protected
    function ProtocolPaused: Boolean; override;
    procedure Abandon; override;
  public
    constructor CreateFlow(ALoop: TAsyncNetLoop);
    function GetProtocol: IAsyncProtocol; override;
    procedure SetProtocol(const Protocol: IAsyncProtocol); override;
    procedure GetWriteBufferLimits(out Low, High: Int64); override;
    procedure SetWriteBufferLimits(High: Int64 = -1; Low: Int64 = -1);
      override;
  end;

  TNetServer = class;

  _SelectorTransport = class(TFlowTransport)
  private
    FSock: TPySocket;
    FSockFd: Integer;
    FSockName, FPeerName: TSockAddress;
    FServer: TNetServer;
    FServerKeep: IAsyncServer;
    FConnLost: Integer;
    FClosed, FClosing, FPaused: Boolean;
    { sendfile works on the socket itself }
    FHidden: Boolean;
    FBuffer: TByteQueue;
    procedure AddReader(const Fut: IAsyncFuture);
    procedure FatalError(const Exc: IAsyncExc; const Message: string);
    procedure CallLost(const Fut: IAsyncFuture);
  protected
    procedure ReadReady(const Fut: IAsyncFuture); virtual; abstract;
    procedure CallConnectionLost(const Exc: IAsyncExc); virtual;
    procedure ClearBuffer; virtual;
    function HasBuffer: Boolean; virtual;
    procedure ForceClose(const Exc: IAsyncExc); override;
    function UsedFd: Integer; override;
    procedure Abandon; override;
  public
    { PeerName is taken from the socket when it is NoAddr }
    constructor CreateSock(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const APeerName: TSockAddress;
      AServer: TNetServer);
    destructor Destroy; override;
    function Repr: string; override;
    procedure Abort; override;
    procedure Close; override;
    function IsClosing: Boolean; override;
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
    function GetWriteBufferSize: Int64; override;
    function GetSocket: TPySocket; override;
    function GetSockName: TSockAddress; override;
    function GetPeerName: TSockAddress; override;
  end;

  _SelectorSocketTransport = class(_SelectorTransport)
  private
    FEof: Boolean;
    FEmptyWaiter: IAsyncFuture;
    procedure OnEof(const P: IAsyncProtocol);
    procedure WriteReady(const Fut: IAsyncFuture);
    procedure DoWrite;
    function MakeEmptyWaiter: IAsyncFuture;
    procedure ResetEmptyWaiter;
  protected
    procedure ReadReady(const Fut: IAsyncFuture); override;
    procedure CallConnectionLost(const Exc: IAsyncExc); override;
    function StartTlsCompatible: Boolean; override;
    function SendfileCompatible: TAsyncSendfileMode; override;
  public
    constructor CreateStream(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      const APeerName: TSockAddress; AServer: TNetServer);
    procedure Write(const Data: RawByteString); override;
    procedure WriteLines(const Data: array of RawByteString); override;
    procedure WriteEof; override;
    function CanWriteEof: Boolean; override;
  end;

  TDatagram = record
    Data: RawByteString;
    Addr: TSockAddress;
  end;

  _SelectorDatagramTransport = class(_SelectorTransport)
  private
    FAddress: TSockAddress;
    FQueue: array of TDatagram;
    FBufferSize: Int64;
    procedure SendData(const D: TDatagram);
    procedure SendtoReady(const Fut: IAsyncFuture);
  protected
    procedure ReadReady(const Fut: IAsyncFuture); override;
    procedure ClearBuffer; override;
    function HasBuffer: Boolean; override;
    procedure DoSendTo(const Data: RawByteString; const Addr: TSockAddress);
      override;
  public
    constructor CreateDatagram(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const Address: TSockAddress;
      const Waiter: IAsyncFuture);
    function GetWriteBufferSize: Int64; override;
  end;

  { base_events.Server }
  TNetServer = class(TInterfacedObject, IAsyncServer)
  private
    FRef: IAsyncLoopRef;
    FSockets: TSocketArray;
    FClosed, FServing, FWoken: Boolean;
    FActive: Integer;
    FWaiters: TAsyncFutureArray;
    FFactory: IAsyncFactory;
    FBacklog: Integer;
    FOpt: TAsyncNetOptions;
    FForever: IAsyncFuture;
    procedure Attach;
    procedure Detach;
    procedure Wakeup;
    procedure DoStartServing;
    procedure Listen(Sock: TPySocket);
    procedure Accept(Sock: TPySocket);
  public
    constructor Create(ALoop: TAsyncNetLoop; const ASockets: TSocketArray;
      const AFactory: IAsyncFactory; const Opt: TAsyncNetOptions);
    destructor Destroy; override;
    function Repr: string;
    function IsServing: Boolean;
    function SocketCount: Integer;
    function GetSocket(I: Integer): TPySocket;
    procedure Close;
    procedure StartServing;
    procedure ServeForever;
    procedure WaitClosed;
  end;

{ ---- TNetTransport ---- }

constructor TNetTransport.CreateNet(ALoop: TAsyncNetLoop);
begin
  inherited Create;
  FLoop := ALoop;
  ALoop.FTransports.Add(Self);
end;

destructor TNetTransport.Destroy;
begin
  if FLoop <> nil then
    FLoop.FTransports.Remove(Self);
  inherited Destroy;
end;

procedure TNetTransport.SetReader(Fd: Integer; Fn: TAsyncDoneCallback);
begin
  FLoop.SetEvents(Fd, EVENT_READ, TAsyncMethodCallable.Create(Fn,
    ClassName + '._read_ready', Self));
end;

procedure TNetTransport.SetWriter(Fd: Integer; Fn: TAsyncDoneCallback);
begin
  FLoop.SetEvents(Fd, EVENT_WRITE, TAsyncMethodCallable.Create(Fn,
    ClassName + '._write_ready', Self));
end;

procedure TNetTransport.RemoveReader(Fd: Integer);
begin
  if FLoop <> nil then
    FLoop.ClearEvents(Fd, EVENT_READ);
end;

procedure TNetTransport.RemoveWriter(Fd: Integer);
begin
  if FLoop <> nil then
    FLoop.ClearEvents(Fd, EVENT_WRITE);
end;

procedure TNetTransport.CallSoon(const Fn: IAsyncCallable);
begin
  if FLoop <> nil then
    FLoop.CallCallable(Fn, nil);
end;

procedure TNetTransport.CallMethod(Fn: TAsyncDoneCallback;
  const Fut: IAsyncFuture);
begin
  if FLoop <> nil then
    FLoop.CallCallable(TAsyncMethodCallable.Create(Fn, '', Self), Fut);
end;

function TNetTransport.UsedFd: Integer;
begin
  Result := -1;
end;

procedure TNetTransport.Abandon;
begin
  FLoop := nil;
end;

{ ---- TFlowTransport ---- }

constructor TFlowTransport.CreateFlow(ALoop: TAsyncNetLoop);
begin
  inherited CreateNet(ALoop);
  SetLimits(-1, -1);
end;

procedure TFlowTransport.SetLimits(High, Low: Int64);
begin
  WaterMarks(High, Low, 64);
  if not ((High >= Low) and (Low >= 0)) then
    raise EPyValueError.CreateFmt('high (%d) must be >= low (%d) must be ' +
      '>= 0', [High, Low]);
  FHighWater := High;
  FLowWater := Low;
end;

procedure TFlowTransport.ReportError(const Message: string;
  const Exc: IAsyncExc);
var
  Context: TAsyncErrorContext;
begin
  if FLoop = nil then
    Exit;
  Context := AsyncErrorContext(Message, Exc.Exc);
  AsyncAddText(Context, 'transport', Repr);
  if FProtocol <> nil then
    AsyncAddText(Context, 'protocol', FProtocol.Repr);
  FLoop.CallExceptionHandler(Context);
end;

procedure TFlowTransport.MaybePauseProtocol;
var
  P: IAsyncProtocol;
begin
  if (GetWriteBufferSize <= FHighWater) or FProtocolPaused then
    Exit;
  FProtocolPaused := True;
  P := FProtocol;
  if P = nil then
    Exit;
  try
    P.PauseWriting;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      ReportError('protocol.pause_writing() failed', AsyncCaptureExc);
    end;
  end;
end;

procedure TFlowTransport.MaybeResumeProtocol;
var
  P: IAsyncProtocol;
begin
  if not FProtocolPaused or (GetWriteBufferSize > FLowWater) then
    Exit;
  FProtocolPaused := False;
  P := FProtocol;
  if P = nil then
    Exit;
  try
    P.ResumeWriting;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      ReportError('protocol.resume_writing() failed', AsyncCaptureExc);
    end;
  end;
end;

function TFlowTransport.ProtocolPaused: Boolean;
begin
  Result := FProtocolPaused;
end;

procedure TFlowTransport.Abandon;
var
  P: IAsyncProtocol;
begin
  inherited Abandon;
  P := FProtocol;
  FProtocol := nil;
  if P <> nil then
    P.Abandoned;
end;

function TFlowTransport.GetProtocol: IAsyncProtocol;
begin
  Result := FProtocol;
end;

procedure TFlowTransport.SetProtocol(const Protocol: IAsyncProtocol);
begin
  FProtocol := Protocol;
end;

procedure TFlowTransport.GetWriteBufferLimits(out Low, High: Int64);
begin
  Low := FLowWater;
  High := FHighWater;
end;

procedure TFlowTransport.SetWriteBufferLimits(High: Int64; Low: Int64);
begin
  SetLimits(High, Low);
  MaybePauseProtocol;
end;

{ ---- _SelectorTransport ---- }

constructor _SelectorTransport.CreateSock(ALoop: TAsyncNetLoop;
  ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const APeerName: TSockAddress; AServer: TNetServer);
begin
  { the socket first: Destroy frees it when this fails }
  FSock := ASock;
  inherited CreateFlow(ALoop);
  try
    FSockName := ASock.GetSockName;
  except
    on E: EPyOSError do
      FSockName := NoAddr;
  end;
  FPeerName := APeerName;
  if APeerName.Shape = asNone then
    try
      FPeerName := ASock.GetPeerName;
    except
      on E: EPyOSError do
        FPeerName := NoAddr;
    end;
  FSockFd := ASock.Fileno;
  SetProtocol(AProtocol);
  FServer := AServer;
  FServerKeep := AServer;
  if FServer <> nil then
    FServer.Attach;
end;

destructor _SelectorTransport.Destroy;
begin
  if not FClosed and (FServer <> nil) then
    FServer.Detach;
  FSock.Free;
  inherited Destroy;
end;

function _SelectorTransport.UsedFd: Integer;
begin
  Result := -1;
  if not FHidden then
    Result := FSockFd;
end;

procedure _SelectorTransport.Abandon;
begin
  FClosing := True;
  Inc(FConnLost);
  ClearBuffer;
  FSock.Close;
  FServer := nil;
  FServerKeep := nil;
  FClosed := True;
  inherited Abandon;
end;

function _SelectorTransport.Repr: string;
const
  States: array[Boolean] of string = ('idle', 'polling');
begin
  Result := '<' + ClassName;
  if FClosed then
    Result := Result + ' closed'
  else if FClosing then
    Result := Result + ' closing';
  Result := Result + ' fd=' + IntToStr(FSockFd);
  if (FLoop <> nil) and not FLoop.IsClosed then
    Result := Result + ' read=' + States[FLoop.HasEvent(FSockFd,
      EVENT_READ)] + ' write=<' + States[FLoop.HasEvent(FSockFd,
      EVENT_WRITE)] + ', bufsize=' + IntToStr(GetWriteBufferSize) + '>';
  Result := Result + '>';
end;

procedure _SelectorTransport.Abort;
begin
  ForceClose(nil);
end;

function _SelectorTransport.IsClosing: Boolean;
begin
  Result := FClosing;
end;

function _SelectorTransport.IsReading: Boolean;
begin
  Result := not IsClosing and not FPaused;
end;

procedure _SelectorTransport.PauseReading;
begin
  if not IsReading then
    Exit;
  FPaused := True;
  RemoveReader(FSockFd);
end;

procedure _SelectorTransport.ResumeReading;
begin
  if FClosing or not FPaused then
    Exit;
  FPaused := False;
  AddReader(nil);
end;

procedure _SelectorTransport.AddReader(const Fut: IAsyncFuture);
begin
  if IsReading then
    SetReader(FSockFd, @ReadReady);
end;

function _SelectorTransport.HasBuffer: Boolean;
begin
  Result := FBuffer.Count > 0;
end;

procedure _SelectorTransport.ClearBuffer;
begin
  QueueClear(FBuffer);
end;

type
  { call_soon(self._call_connection_lost, exc) }
  TLostCall = class(TAsyncCallable)
    Transport: _SelectorTransport;
    Keep: IInterface;
    Exc: IAsyncExc;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TLostCall.Invoke(const Fut: IAsyncFuture);
begin
  Transport.CallConnectionLost(Exc);
end;

function TLostCall.Describe: string;
begin
  Result := Transport.ClassName + '._call_connection_lost(';
  if Exc = nil then
    Result := Result + 'None)'
  else
    Result := Result + Exc.Repr + ')';
end;

procedure _SelectorTransport.CallLost(const Fut: IAsyncFuture);
begin
  CallConnectionLost(nil);
end;

procedure _SelectorTransport.Close;
begin
  if FClosing then
    Exit;
  FClosing := True;
  RemoveReader(FSockFd);
  if not HasBuffer then
  begin
    Inc(FConnLost);
    RemoveWriter(FSockFd);
    CallMethod(@CallLost);
  end;
end;

procedure _SelectorTransport.FatalError(const Exc: IAsyncExc;
  const Message: string);
begin
  if not (Exc.Exc is EPyOSError) then
    ReportError(Message, Exc);
  ForceClose(Exc);
end;

procedure _SelectorTransport.ForceClose(const Exc: IAsyncExc);
var
  C: TLostCall;
begin
  if FConnLost > 0 then
    Exit;
  if HasBuffer then
  begin
    ClearBuffer;
    RemoveWriter(FSockFd);
  end;
  if not FClosing then
  begin
    FClosing := True;
    RemoveReader(FSockFd);
  end;
  Inc(FConnLost);
  C := TLostCall.Create;
  C.Transport := Self;
  C.Keep := Self;
  C.Exc := Exc;
  CallSoon(C);
end;

procedure _SelectorTransport.CallConnectionLost(const Exc: IAsyncExc);
var
  P: IAsyncProtocol;
begin
  if FClosed then
    Exit;
  P := FProtocol;
  try
    if P <> nil then
      P.ConnectionLost(Exc);
  finally
    FSock.Close;
    FClosed := True;
    FProtocol := nil;
    if FLoop <> nil then
    begin
      FLoop.FTransports.Remove(Self);
      FLoop := nil;
    end;
    if FServer <> nil then
      FServer.Detach;
    FServer := nil;
    FServerKeep := nil;
  end;
end;

function _SelectorTransport.GetWriteBufferSize: Int64;
begin
  Result := FBuffer.Count;
end;

function _SelectorTransport.GetSocket: TPySocket;
begin
  Result := FSock;
end;

function _SelectorTransport.GetSockName: TSockAddress;
begin
  Result := FSockName;
end;

function _SelectorTransport.GetPeerName: TSockAddress;
begin
  Result := FPeerName;
end;

{ ---- _SelectorSocketTransport ---- }

procedure SetNoDelay(Sock: TPySocket);
begin
  if ((Sock.Family = AF_INET) or (Sock.Family = AF_INET6)) and
    (Sock.Kind = SOCK_STREAM) and (Sock.Proto = IPPROTO_TCP) then
    Sock.SetSockOpt(IPPROTO_TCP, TCP_NODELAY, 1);
end;

constructor _SelectorSocketTransport.CreateStream(ALoop: TAsyncNetLoop;
  ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture; const APeerName: TSockAddress;
  AServer: TNetServer);
begin
  inherited CreateSock(ALoop, ASock, AProtocol, APeerName, AServer);
  SetNoDelay(ASock);
  CallSoon(MadeCall(FProtocol, Self));
  CallMethod(@AddReader);
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

function _SelectorSocketTransport.StartTlsCompatible: Boolean;
begin
  Result := True;
end;

function _SelectorSocketTransport.SendfileCompatible: TAsyncSendfileMode;
begin
  Result := smTryNative;
end;

procedure _SelectorSocketTransport.ReadReady(const Fut: IAsyncFuture);
var
  P: IAsyncProtocol;
  Data: RawByteString;
  Buf: PByte;
  Size, N: SizeInt;
  What: string;
begin
  P := FProtocol;
  if (FConnLost > 0) or (P = nil) then
    Exit;
  What := 'Fatal read error on socket transport';
  try
    if P.Buffered then
    begin
      What := 'Fatal error: protocol.get_buffer() call failed.';
      Buf := P.GetBuffer(-1, Size);
      if Size <= 0 then
        raise EPyRuntimeError.Create('get_buffer() returned an empty buffer');
      What := 'Fatal read error on socket transport';
      try
        N := FSock.RecvBuf(Buf, Size);
      except
        on E: EPyBlockingIOError do Exit;
        on E: EPyInterruptedError do Exit;
      end;
      What := 'Fatal error: protocol.buffer_updated() call failed.';
      if N > 0 then
        P.BufferUpdated(N);
    end
    else
    begin
      try
        Data := FSock.RecvStr(MAX_READ);
      except
        on E: EPyBlockingIOError do Exit;
        on E: EPyInterruptedError do Exit;
      end;
      N := Length(Data);
      What := 'Fatal error: protocol.data_received() call failed.';
      if N > 0 then
        P.DataReceived(Data);
    end;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      FatalError(AsyncCaptureExc, What);
      Exit;
    end;
  end;
  if N = 0 then
    OnEof(P);
end;

procedure _SelectorSocketTransport.OnEof(const P: IAsyncProtocol);
var
  KeepOpen: Boolean;
begin
  try
    KeepOpen := P.EofReceived;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      FatalError(AsyncCaptureExc,
        'Fatal error: protocol.eof_received() call failed.');
      Exit;
    end;
  end;
  if KeepOpen then
    RemoveReader(FSockFd)
  else
    Close;
end;

procedure _SelectorSocketTransport.Write(const Data: RawByteString);
var
  N: SizeInt;
begin
  if FEof then
    raise EPyRuntimeError.Create('Cannot call write() after write_eof()');
  if FEmptyWaiter <> nil then
    raise EPyRuntimeError.Create(
      'unable to write; sendfile is in progress');
  if Data = '' then
    Exit;
  if FConnLost > 0 then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('socket.send() raised exception.');
    Inc(FConnLost);
    Exit;
  end;
  N := 0;
  if FBuffer.Count = 0 then
  begin
    try
      N := FSock.SendStr(Data);
    except
      on E: EPyBlockingIOError do ;
      on E: EPyInterruptedError do ;
      on E: Exception do
      begin
        if AsyncIsBaseError(E) then
          raise;
        FatalError(AsyncCaptureExc,
          'Fatal write error on socket transport');
        Exit;
      end;
    end;
    if N = Length(Data) then
      Exit;
    SetWriter(FSockFd, @WriteReady);
  end;
  QueueAdd(FBuffer, PByte(Data) + N, Length(Data) - N);
  MaybePauseProtocol;
end;

procedure _SelectorSocketTransport.WriteLines(
  const Data: array of RawByteString);
var
  I: Integer;
begin
  if FEof then
    raise EPyRuntimeError.Create(
      'Cannot call writelines() after write_eof()');
  if FEmptyWaiter <> nil then
    raise EPyRuntimeError.Create(
      'unable to writelines; sendfile is in progress');
  if FConnLost > 0 then
  begin
    if Length(Data) > 0 then
      Write(Data[0]);
    Exit;
  end;
  for I := 0 to High(Data) do
    QueueAdd(FBuffer, PByte(Data[I]), Length(Data[I]));
  if FBuffer.Count = 0 then
    Exit;
  DoWrite;
  if FBuffer.Count > 0 then
  begin
    SetWriter(FSockFd, @WriteReady);
    MaybePauseProtocol;
  end;
end;

procedure _SelectorSocketTransport.WriteReady(const Fut: IAsyncFuture);
begin
  DoWrite;
end;

{ _write_sendmsg }
procedure _SelectorSocketTransport.DoWrite;
var
  N: SizeInt;
  Exc: IAsyncExc;
begin
  if (FConnLost > 0) or (FBuffer.Count = 0) then
    Exit;
  try
    N := FSock.SendBuf(QueuePtr(FBuffer), FBuffer.Count);
  except
    on E: EPyBlockingIOError do Exit;
    on E: EPyInterruptedError do Exit;
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Exc := AsyncCaptureExc;
      RemoveWriter(FSockFd);
      QueueClear(FBuffer);
      FatalError(Exc, 'Fatal write error on socket transport');
      if FEmptyWaiter <> nil then
        FEmptyWaiter.SetExc(Exc);
      Exit;
    end;
  end;
  QueueSkip(FBuffer, N);
  MaybeResumeProtocol;
  if FBuffer.Count > 0 then
    Exit;
  RemoveWriter(FSockFd);
  if FEmptyWaiter <> nil then
    FEmptyWaiter.SetResult(JsonNull);
  if FClosing then
    CallConnectionLost(nil)
  else if FEof then
    FSock.Shutdown(SHUT_WR);
end;

procedure _SelectorSocketTransport.WriteEof;
begin
  if FClosing or FEof then
    Exit;
  FEof := True;
  if FBuffer.Count = 0 then
    FSock.Shutdown(SHUT_WR);
end;

function _SelectorSocketTransport.CanWriteEof: Boolean;
begin
  Result := True;
end;

procedure _SelectorSocketTransport.CallConnectionLost(const Exc: IAsyncExc);
begin
  try
    inherited CallConnectionLost(Exc);
  finally
    if (FEmptyWaiter <> nil) and not FEmptyWaiter.Done then
      FEmptyWaiter.SetException(EPyConnectionError.Create(
        'Connection is closed by peer'));
  end;
end;

function _SelectorSocketTransport.MakeEmptyWaiter: IAsyncFuture;
begin
  if FEmptyWaiter <> nil then
    raise EPyRuntimeError.Create('Empty waiter is already set');
  FEmptyWaiter := FLoop.CreateFuture;
  if FBuffer.Count = 0 then
    FEmptyWaiter.SetResult(JsonNull);
  Result := FEmptyWaiter;
end;

procedure _SelectorSocketTransport.ResetEmptyWaiter;
begin
  FEmptyWaiter := nil;
end;

{ ---- _SelectorDatagramTransport ---- }

constructor _SelectorDatagramTransport.CreateDatagram(ALoop: TAsyncNetLoop;
  ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const Address: TSockAddress; const Waiter: IAsyncFuture);
begin
  inherited CreateSock(ALoop, ASock, AProtocol, NoAddr, nil);
  FAddress := Address;
  CallSoon(MadeCall(FProtocol, Self));
  CallMethod(@AddReader);
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

function _SelectorDatagramTransport.GetWriteBufferSize: Int64;
begin
  Result := FBufferSize;
end;

function _SelectorDatagramTransport.HasBuffer: Boolean;
begin
  Result := FQueue <> nil;
end;

procedure _SelectorDatagramTransport.ClearBuffer;
begin
  FQueue := nil;
end;

procedure _SelectorDatagramTransport.ReadReady(const Fut: IAsyncFuture);
var
  P: IAsyncProtocol;
  D: TDatagram;
begin
  P := FProtocol;
  if (FConnLost > 0) or (P = nil) then
    Exit;
  try
    D.Data := FSock.RecvFromStr(MAX_READ, D.Addr);
  except
    on E: EPyBlockingIOError do Exit;
    on E: EPyInterruptedError do Exit;
    on E: EPyOSError do
    begin
      P.ErrorReceived(AsyncCaptureExc);
      Exit;
    end;
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      FatalError(AsyncCaptureExc,
        'Fatal read error on datagram transport');
      Exit;
    end;
  end;
  P.DatagramReceived(D.Data, D.Addr);
end;

procedure _SelectorDatagramTransport.SendData(const D: TDatagram);
begin
  if FPeerName.Shape <> asNone then
    FSock.SendStr(D.Data)
  else
    FSock.SendToStr(D.Data, D.Addr);
end;

procedure _SelectorDatagramTransport.DoSendTo(const Data: RawByteString;
  const Addr: TSockAddress);
var
  D: TDatagram;
begin
  if Data = '' then
    Exit;
  D.Data := Data;
  D.Addr := Addr;
  if FAddress.Shape <> asNone then
  begin
    if (Addr.Shape <> asNone) and not SameAddr(Addr, FAddress) then
      raise EPyValueError.Create('Invalid address: must be None or ' +
        AddrRepr(FAddress));
    D.Addr := FAddress;
    if FConnLost > 0 then
    begin
      if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
        LogWarning('socket.send() raised exception.');
      Inc(FConnLost);
      Exit;
    end;
  end;
  { Python fails with a TypeError here, on a socket that is None }
  if FClosed then
    Exit;
  if FQueue = nil then
    try
      SendData(D);
      Exit;
    except
      on E: EPyBlockingIOError do
        SetWriter(FSockFd, @SendtoReady);
      on E: EPyInterruptedError do
        SetWriter(FSockFd, @SendtoReady);
      on E: EPyOSError do
      begin
        if FProtocol <> nil then
          FProtocol.ErrorReceived(AsyncCaptureExc);
        Exit;
      end;
      on E: Exception do
      begin
        if AsyncIsBaseError(E) then
          raise;
        FatalError(AsyncCaptureExc,
          'Fatal write error on datagram transport');
        Exit;
      end;
    end;
  SetLength(FQueue, Length(FQueue) + 1);
  FQueue[High(FQueue)] := D;
  Inc(FBufferSize, Length(Data));
  MaybePauseProtocol;
end;

procedure _SelectorDatagramTransport.SendtoReady(const Fut: IAsyncFuture);
var
  D: TDatagram;
begin
  while FQueue <> nil do
  begin
    D := FQueue[0];
    try
      SendData(D);
    except
      on E: EPyBlockingIOError do Break;
      on E: EPyInterruptedError do Break;
      on E: Exception do
      begin
        if AsyncIsBaseError(E) then
          raise;
        Delete(FQueue, 0, 1);
        Dec(FBufferSize, Length(D.Data));
        if not (E is EPyOSError) then
          FatalError(AsyncCaptureExc,
            'Fatal write error on datagram transport')
        else if FProtocol <> nil then
          FProtocol.ErrorReceived(AsyncCaptureExc);
        Exit;
      end;
    end;
    Delete(FQueue, 0, 1);
    Dec(FBufferSize, Length(D.Data));
  end;
  MaybeResumeProtocol;
  if FQueue = nil then
  begin
    RemoveWriter(FSockFd);
    if FClosing then
      CallConnectionLost(nil);
  end;
end;
