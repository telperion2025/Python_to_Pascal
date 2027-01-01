{ sslproto.py }

type
  TSslState = (ssUnwrapped, ssDoHandshake, ssWrapped, ssFlushing,
    ssShutdown);
  { what the protocol of the program was told so far }
  TSslAppState = (saInit, saConMade, saEof, saConLost);

  _SSLProtocolTransport = class;

  SSLProtocol = class(TAsyncProtocol)
  private
    FLoop: TAsyncNetLoop;
    { the encrypted bytes come in here }
    FBuf: TByteArray;
    FHandshakeTimer, FShutdownTimer: IAsyncHandle;
    FHandshakeTimeout, FShutdownTimeout: Double;
    FHandshakeStart: Double;
    FContext: TSSLContext;
    FOwnsContext: Boolean;
    { bytes of the program that are not encrypted yet }
    FBacklog: TByteQueue;
    { how much of FOutgoing comes from the program and not from TLS itself }
    FOutgoingAppSize: Int64;
    FWaiter: IAsyncFuture;
    FAppProtocol: IAsyncProtocol;
    FAppTransport: _SSLProtocolTransport;
    FAppKeep: IAsyncTransport;
    FTransport: IAsyncTransport;
    { TLS reads from the first and writes to the second one }
    FIncoming, FOutgoing: TMemoryBIO;
    FSslObj: TSSLObject;
    FState: TSslState;
    FAppState: TSslAppState;
    FConnLost: Integer;
    { the handshake went well at least once }
    FHandshaken: Boolean;
    FSslWritingPaused, FAppReadingPaused, FSslReadingPaused: Boolean;
    FAppWritingPaused, FEofReceived: Boolean;
    FIncomingHigh, FIncomingLow, FOutgoingHigh, FOutgoingLow: Int64;
    procedure WakeupWaiter(const Exc: IAsyncExc);
    procedure SetState(NewState: TSslState);
    procedure StartHandshake;
    procedure CheckHandshakeTimeout(const Fut: IAsyncFuture);
    procedure DoHandshake;
    procedure OnHandshakeComplete(Exc: IAsyncExc);
    procedure StartShutdown;
    procedure CheckShutdownTimeout(const Fut: IAsyncFuture);
    procedure DoFlush;
    procedure DoShutdown;
    procedure OnShutdownComplete(const Exc: IAsyncExc);
    procedure CloseTransport(const Fut: IAsyncFuture);
    procedure AbortIt(const Exc: IAsyncExc);
    procedure WriteAppdata(const Data: array of RawByteString);
    procedure DoWrite;
    procedure ProcessOutgoing;
    procedure DoRead;
    procedure DoReadLater(const Fut: IAsyncFuture);
    procedure DoReadBuffered;
    procedure DoReadCopied;
    procedure CallEofReceived;
    procedure ControlAppWriting;
    function WriteBufferSize: Int64;
    procedure SetWriteLimits(High, Low: Int64);
    procedure ResumeAppReading;
    procedure Resume(const Fut: IAsyncFuture);
    procedure ControlSslReading;
    procedure FatalError(const Exc: IAsyncExc;
      const Message: string = 'Fatal error on transport');
    procedure CancelTimers;
    function MethodCall(Fn: TAsyncDoneCallback): IAsyncCallable;
  public
    constructor CreateSsl(ALoop: TAsyncNetLoop;
      const AppProtocol: IAsyncProtocol; AContext: TSSLContext;
      const AWaiter: IAsyncFuture; ServerSide: Boolean;
      const ServerHostname: string; CallConnectionMade: Boolean;
      HandshakeTimeout, ShutdownTimeout: Double);
    destructor Destroy; override;
    function Repr: string; override;
    function Buffered: Boolean; override;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    function GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
      override;
    procedure BufferUpdated(Count: SizeInt); override;
    function EofReceived: Boolean; override;
    procedure PauseWriting; override;
    procedure ResumeWriting; override;
    procedure Abandoned; override;
  end;

  { the transport that the program sees; the real one is below }
  _SSLProtocolTransport = class(TAsyncTransport)
  private
    FSsl: SSLProtocol;
    FKeep: IAsyncProtocol;
    FClosed: Boolean;
  protected
    procedure ForceClose(const Exc: IAsyncExc); override;
    function StartTlsCompatible: Boolean; override;
    function SendfileCompatible: TAsyncSendfileMode; override;
    function ProtocolPaused: Boolean; override;
  public
    constructor CreateSsl(ASsl: SSLProtocol);
    procedure Close; override;
    function IsClosing: Boolean; override;
    procedure Abort; override;
    procedure SetProtocol(const Protocol: IAsyncProtocol); override;
    function GetProtocol: IAsyncProtocol; override;
    function Repr: string; override;
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
    procedure Write(const Data: RawByteString); override;
    procedure WriteLines(const Data: array of RawByteString); override;
    function CanWriteEof: Boolean; override;
    function GetWriteBufferSize: Int64; override;
    procedure GetWriteBufferLimits(out Low, High: Int64); override;
    procedure SetWriteBufferLimits(High: Int64 = -1; Low: Int64 = -1);
      override;
    function GetSocket: TPySocket; override;
    function GetSockName: TSockAddress; override;
    function GetPeerName: TSockAddress; override;
    function GetSslContext: TSSLContext; override;
    function GetSslObject: TSSLObject; override;
  end;

{ ---- _SSLProtocolTransport ---- }

constructor _SSLProtocolTransport.CreateSsl(ASsl: SSLProtocol);
begin
  inherited Create;
  FSsl := ASsl;
  { the two hold each other until the connection ends }
  FKeep := ASsl;
end;

procedure _SSLProtocolTransport.ForceClose(const Exc: IAsyncExc);
begin
  FClosed := True;
  FSsl.AbortIt(Exc);
end;

function _SSLProtocolTransport.StartTlsCompatible: Boolean;
begin
  Result := True;
end;

function _SSLProtocolTransport.SendfileCompatible: TAsyncSendfileMode;
begin
  { the system cannot encrypt, so the bytes have to pass through here }
  Result := smFallback;
end;

function _SSLProtocolTransport.ProtocolPaused: Boolean;
begin
  Result := FSsl.FAppWritingPaused;
end;

function _SSLProtocolTransport.Repr: string;
begin
  Result := ObjectRepr('asyncio.sslproto._SSLProtocolTransport', Self);
end;

procedure _SSLProtocolTransport.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  FSsl.StartShutdown;
end;

function _SSLProtocolTransport.IsClosing: Boolean;
begin
  { or the connection below is closing }
  Result := FClosed or ((FSsl.FTransport <> nil) and
    FSsl.FTransport.IsClosing);
end;

procedure _SSLProtocolTransport.Abort;
begin
  ForceClose(nil);
end;

procedure _SSLProtocolTransport.SetProtocol(const Protocol: IAsyncProtocol);
begin
  FSsl.FAppProtocol := Protocol;
end;

function _SSLProtocolTransport.GetProtocol: IAsyncProtocol;
begin
  Result := FSsl.FAppProtocol;
end;

function _SSLProtocolTransport.IsReading: Boolean;
begin
  Result := not FSsl.FAppReadingPaused;
end;

procedure _SSLProtocolTransport.PauseReading;
begin
  { bytes that come in now wait inside TLS }
  FSsl.FAppReadingPaused := True;
end;

procedure _SSLProtocolTransport.ResumeReading;
begin
  FSsl.ResumeAppReading;
end;

procedure _SSLProtocolTransport.Write(const Data: RawByteString);
begin
  if Data <> '' then
    FSsl.WriteAppdata([Data]);
end;

procedure _SSLProtocolTransport.WriteLines(
  const Data: array of RawByteString);
begin
  FSsl.WriteAppdata(Data);
end;

function _SSLProtocolTransport.CanWriteEof: Boolean;
begin
  { TLS cannot close only one direction }
  Result := False;
end;

function _SSLProtocolTransport.GetWriteBufferSize: Int64;
begin
  Result := FSsl.WriteBufferSize;
end;

procedure _SSLProtocolTransport.GetWriteBufferLimits(out Low, High: Int64);
begin
  Low := FSsl.FOutgoingLow;
  High := FSsl.FOutgoingHigh;
end;

procedure _SSLProtocolTransport.SetWriteBufferLimits(High: Int64;
  Low: Int64);
begin
  FSsl.SetWriteLimits(High, Low);
  FSsl.ControlAppWriting;
end;

function _SSLProtocolTransport.GetSocket: TPySocket;
begin
  Result := nil;
  if FSsl.FTransport <> nil then
    Result := FSsl.FTransport.Socket;
end;

function _SSLProtocolTransport.GetSockName: TSockAddress;
begin
  Result := NoAddr;
  if FSsl.FTransport <> nil then
    Result := FSsl.FTransport.SockName;
end;

function _SSLProtocolTransport.GetPeerName: TSockAddress;
begin
  Result := NoAddr;
  if FSsl.FTransport <> nil then
    Result := FSsl.FTransport.PeerName;
end;

function _SSLProtocolTransport.GetSslContext: TSSLContext;
begin
  Result := FSsl.FContext;
end;

function _SSLProtocolTransport.GetSslObject: TSSLObject;
begin
  Result := nil;
  { not before, as nothing is known about the connection yet }
  if FSsl.FHandshaken then
    Result := FSsl.FSslObj;
end;

{ ---- SSLProtocol ---- }

procedure CheckSslTimeout(var Value: Double; Default_: Double;
  const Name: string);
begin
  { None: take the default }
  if IsNone(Value) then
    Value := Default_
  else if Value <= 0 then
    raise EPyValueError.Create(Name + ' should be a positive number, got ' +
      PythonFloatRepr(Value));
end;

{ high >= low >= 0 of add_flowcontrol_defaults }
procedure SslWaterMarks(var High, Low: Int64; Kb: Int64);
begin
  WaterMarks(High, Low, Kb);
  if not ((High >= Low) and (Low >= 0)) then
    raise EPyValueError.CreateFmt('high (%d) must be >= low (%d) must be ' +
      '>= 0', [High, Low]);
end;

constructor SSLProtocol.CreateSsl(ALoop: TAsyncNetLoop;
  const AppProtocol: IAsyncProtocol; AContext: TSSLContext;
  const AWaiter: IAsyncFuture; ServerSide: Boolean;
  const ServerHostname: string; CallConnectionMade: Boolean;
  HandshakeTimeout, ShutdownTimeout: Double);
var
  Name: string;
begin
  inherited Create;
  CheckSslTimeout(HandshakeTimeout, ASYNC_SSL_HANDSHAKE_TIMEOUT,
    'ssl_handshake_timeout');
  CheckSslTimeout(ShutdownTimeout, ASYNC_SSL_SHUTDOWN_TIMEOUT,
    'ssl_shutdown_timeout');
  if AContext = nil then
  begin
    { a server cannot do without a certificate }
    if ServerSide then
      raise EPyValueError.Create(
        'Server side SSL needs a valid SSLContext');
    AContext := CreateDefaultContext;
    FOwnsContext := True;
    { without a name there is nothing to compare }
    if ServerHostname = '' then
      AContext.CheckHostname := False;
  end;
  FContext := AContext;
  FLoop := ALoop;
  FHandshakeTimeout := HandshakeTimeout;
  FShutdownTimeout := ShutdownTimeout;
  SetLength(FBuf, MAX_READ);
  FWaiter := AWaiter;
  FAppProtocol := AppProtocol;
  FIncoming := TMemoryBIO.Create;
  FOutgoing := TMemoryBIO.Create;
  FState := ssUnwrapped;
  FAppState := saConMade;
  { with start_tls the program was told long ago }
  if CallConnectionMade then
    FAppState := saInit;
  Name := '';
  { a server does not know the name in advance }
  if not ServerSide then
    Name := ServerHostname;
  { TLS works on two buffers in memory, not on the socket }
  FSslObj := FContext.WrapBio(FIncoming, FOutgoing, ServerSide, Name);
  FIncomingHigh := -1;
  FIncomingLow := -1;
  SslWaterMarks(FIncomingHigh, FIncomingLow,
    FLOW_CONTROL_HIGH_WATER_SSL_READ);
  SetWriteLimits(-1, -1);
  FAppTransport := _SSLProtocolTransport.CreateSsl(Self);
  FAppKeep := FAppTransport;
end;

{ the object uses both buffers, so it goes first }
destructor SSLProtocol.Destroy;
begin
  FSslObj.Free;
  FIncoming.Free;
  FOutgoing.Free;
  if FOwnsContext then
    FContext.Free;
  inherited Destroy;
end;

function SSLProtocol.Repr: string;
begin
  Result := ObjectRepr('asyncio.sslproto.SSLProtocol', Self);
end;

function SSLProtocol.Buffered: Boolean;
begin
  { the transport below reads right into FBuf }
  Result := True;
end;

function SSLProtocol.MethodCall(Fn: TAsyncDoneCallback): IAsyncCallable;
begin
  Result := TAsyncMethodCallable.Create(Fn, '', Self);
end;

procedure SSLProtocol.WakeupWaiter(const Exc: IAsyncExc);
var
  W: IAsyncFuture;
begin
  { only once }
  W := FWaiter;
  FWaiter := nil;
  if (W = nil) or W.Cancelled then
    Exit;
  if Exc <> nil then
    W.SetExc(Exc)
  else
    W.SetResult(JsonNull);
end;

procedure SSLProtocol.CancelTimers;
begin
  if FShutdownTimer <> nil then
    FShutdownTimer.Cancel;
  FShutdownTimer := nil;
  if FHandshakeTimer <> nil then
    FHandshakeTimer.Cancel;
  FHandshakeTimer := nil;
end;

procedure SSLProtocol.ConnectionMade(const Transport: IAsyncTransport);
begin
  FTransport := Transport;
  StartHandshake;
end;

procedure SSLProtocol.ConnectionLost(const Exc: IAsyncExc);
begin
  { what was not sent is lost }
  QueueClear(FBacklog);
  FOutgoing.Read;
  { later writes only count }
  Inc(FConnLost);
  if FAppTransport <> nil then
    FAppTransport.FClosed := True;
  { tell the program, but only when it knew of the connection }
  if (FState <> ssDoHandshake) and (FAppState in [saConMade, saEof]) then
  begin
    FAppState := saConLost;
    FLoop.CallCallable(LostCall(FAppProtocol, Exc), nil);
  end;
  SetState(ssUnwrapped);
  FTransport := nil;
  FAppTransport := nil;
  FAppKeep := nil;
  FAppProtocol := nil;
  { a waiter means that the handshake was not done }
  WakeupWaiter(Exc);
  CancelTimers;
end;

procedure SSLProtocol.Abandoned;
var
  P: IAsyncProtocol;
begin
  { let go first, as the calls may drop this object }
  P := FAppProtocol;
  FAppProtocol := nil;
  FTransport := nil;
  FState := ssUnwrapped;
  Inc(FConnLost);
  QueueClear(FBacklog);
  FWaiter := nil;
  FHandshakeTimer := nil;
  FShutdownTimer := nil;
  if FAppTransport <> nil then
  begin
    if not FAppTransport.FClosed then
      WarnUnclosed('unclosed transport <asyncio._SSLProtocolTransport ' +
        'object>');
    FAppTransport.FAbandoned := True;
    FAppTransport.FClosed := True;
  end;
  FAppTransport := nil;
  FAppKeep := nil;
  if P <> nil then
    P.Abandoned;
end;

function SSLProtocol.GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
begin
  Size := Length(FBuf);
  Result := @FBuf[0];
end;

procedure SSLProtocol.BufferUpdated(Count: SizeInt);
begin
  { hand the bytes to TLS }
  FIncoming.Write(Copy(FBuf, 0, Count));
  { what comes next depends on the state }
  case FState of
    ssDoHandshake: DoHandshake;
    ssWrapped: DoRead;
    ssFlushing: DoFlush;
    ssShutdown: DoShutdown;
    ssUnwrapped: ;
  end;
end;

function SSLProtocol.EofReceived: Boolean;
begin
  Result := False;
  FEofReceived := True;
  try
    if FLoop.Debug then
      LogDebug(Repr + ' received EOF');
    case FState of
      ssDoHandshake:
        { closed in the middle of the handshake }
        OnHandshakeComplete(TAsyncExc.Create(
          EPyConnectionResetError.Create('')));
      ssWrapped:
        begin
          { the other side has closed, so close as well }
          SetState(ssFlushing);
          { the program does not read now, so keep the connection for later }
          if FAppReadingPaused then
            Exit(True);
          DoFlush;
        end;
      ssFlushing:
        begin
          { send what is waiting, then say goodbye }
          DoWrite;
          SetState(ssShutdown);
          DoShutdown;
        end;
      ssShutdown: DoShutdown;
      ssUnwrapped: ;
    end;
  except
    { raise the error, but never leave the socket open }
    if FTransport <> nil then
      FTransport.Close;
    raise;
  end;
end;

procedure SSLProtocol.SetState(NewState: TSslState);
const
  Names: array[TSslState] of string = ('UNWRAPPED', 'DO_HANDSHAKE',
    'WRAPPED', 'FLUSHING', 'SHUTDOWN');
begin
  { the states come one after the other; only the first one may follow any }
  if (NewState <> ssUnwrapped) and (Ord(NewState) <> Ord(FState) + 1) then
    raise EPyRuntimeError.Create('cannot switch state from ' +
      'SSLProtocolState.' + Names[FState] + ' to SSLProtocolState.' +
      Names[NewState]);
  FState := NewState;
end;

procedure SSLProtocol.StartHandshake;
begin
  FHandshakeStart := ASYNC_NONE;
  if FLoop.Debug then
  begin
    LogDebug(Repr + ' starts SSL handshake');
    FHandshakeStart := FLoop.Time;
  end;
  SetState(ssDoHandshake);
  { a time limit, as the other side may never answer }
  FHandshakeTimer := FLoop.CallCallableAt(FLoop.Time + FHandshakeTimeout,
    MethodCall(@CheckHandshakeTimeout), nil);
  DoHandshake;
end;

procedure SSLProtocol.CheckHandshakeTimeout(const Fut: IAsyncFuture);
begin
  if FState = ssDoHandshake then
    FatalError(TAsyncExc.Create(EPyConnectionAbortedError.Create(
      'SSL handshake is taking longer than ' +
      PythonFloatRepr(FHandshakeTimeout) +
      ' seconds: aborting the connection')));
end;

procedure SSLProtocol.DoHandshake;
var
  Exc: IAsyncExc;
begin
  try
    { as far as the bytes at hand allow }
    FSslObj.DoHandshake;
  except
    { it waits for the other side, so send what it has written }
    on E: ESSLWantReadError do
    begin
      ProcessOutgoing;
      Exit;
    end;
    on E: ESSLSyscallError do
    begin
      ProcessOutgoing;
      Exit;
    end;
    on E: ESSLError do
      Exc := AsyncCaptureExc;
  end;
  OnHandshakeComplete(Exc);
end;

procedure SSLProtocol.OnHandshakeComplete(Exc: IAsyncExc);
var
  Msg: string;
begin
  if FHandshakeTimer <> nil then
    FHandshakeTimer.Cancel;
  FHandshakeTimer := nil;
  { nil means that all went well }
  if Exc = nil then
    try
      SetState(ssWrapped);
    except
      on E: Exception do
        Exc := AsyncCaptureExc;
    end;
  if Exc <> nil then
  begin
    { back to the start, so that nothing is sent }
    SetState(ssUnwrapped);
    Msg := 'SSL handshake failed';
    if Exc.Exc is ESSLCertVerificationError then
      Msg := 'SSL handshake failed on verifying the certificate';
    FatalError(Exc, Msg);
    WakeupWaiter(Exc);
    Exit;
  end;
  FHandshaken := True;
  if FLoop.Debug and not IsNone(FHandshakeStart) then
    LogDebug(Repr + ': SSL handshake took ' +
      FormatX.FormatFloatFixed((FLoop.Time - FHandshakeStart) * 1000, 1,
      False) + ' ms');
  if FAppState = saInit then
  begin
    { now the program can use the connection }
    FAppState := saConMade;
    FAppProtocol.ConnectionMade(FAppKeep);
  end;
  { the one who waits in CreateConnection can go on }
  WakeupWaiter(nil);
  { the last packet may hold data already }
  DoRead;
end;

procedure SSLProtocol.StartShutdown;
begin
  { closing already, or closed }
  if FState in [ssFlushing, ssShutdown, ssUnwrapped] then
    Exit;
  if FAppTransport <> nil then
    FAppTransport.FClosed := True;
  { there is nothing to say goodbye to }
  if FState = ssDoHandshake then
    AbortIt(nil)
  else
  begin
    SetState(ssFlushing);
    { the other side may never answer the goodbye }
    FShutdownTimer := FLoop.CallCallableAt(FLoop.Time + FShutdownTimeout,
      MethodCall(@CheckShutdownTimeout), nil);
    DoFlush;
  end;
end;

procedure SSLProtocol.CheckShutdownTimeout(const Fut: IAsyncFuture);
begin
  if (FState in [ssFlushing, ssShutdown]) and (FTransport <> nil) then
    { close without waiting any longer }
    FTransport.Impl.ForceClose(TAsyncExc.Create(EPyTimeoutError.Create(
      'SSL shutdown timed out')));
end;

procedure SSLProtocol.DoFlush;
begin
  { data may have come in with the last packet }
  DoRead;
  SetState(ssShutdown);
  DoShutdown;
end;

procedure SSLProtocol.DoShutdown;
begin
  try
    if not FEofReceived then
      { sends the goodbye and waits for the other one }
      FSslObj.Unwrap;
  except
    { the answer has not come yet }
    on E: ESSLWantReadError do
    begin
      ProcessOutgoing;
      Exit;
    end;
    on E: ESSLSyscallError do
    begin
      ProcessOutgoing;
      Exit;
    end;
    on E: ESSLError do
    begin
      OnShutdownComplete(AsyncCaptureExc);
      Exit;
    end;
  end;
  ProcessOutgoing;
  { the program hears that no more data comes }
  CallEofReceived;
  OnShutdownComplete(nil);
end;

procedure SSLProtocol.OnShutdownComplete(const Exc: IAsyncExc);
begin
  if FShutdownTimer <> nil then
    FShutdownTimer.Cancel;
  FShutdownTimer := nil;
  if Exc <> nil then
    FatalError(Exc)
  else
    { in the next round, so that the last bytes can go out }
    FLoop.CallCallable(MethodCall(@CloseTransport), nil);
end;

procedure SSLProtocol.CloseTransport(const Fut: IAsyncFuture);
begin
  if FTransport <> nil then
    FTransport.Close;
end;

procedure SSLProtocol.AbortIt(const Exc: IAsyncExc);
begin
  { no goodbye: the socket is closed at once }
  SetState(ssUnwrapped);
  if FTransport <> nil then
    FTransport.Impl.ForceClose(Exc);
end;

procedure SSLProtocol.WriteAppdata(const Data: array of RawByteString);
var
  I: Integer;
begin
  { what is written to a closed connection is dropped }
  if FState in [ssFlushing, ssShutdown, ssUnwrapped] then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('SSL connection is closed');
    Inc(FConnLost);
    Exit;
  end;
  for I := 0 to High(Data) do
    QueueAdd(FBacklog, PByte(Data[I]), Length(Data[I]));
  try
    { during the handshake the bytes wait }
    if FState = ssWrapped then
      DoWrite;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) or (E is EAsyncCancelledError) then
        raise;
      FatalError(AsyncCaptureExc, 'Fatal error on SSL protocol');
    end;
  end;
end;

procedure SSLProtocol.DoWrite;
var
  Pending: Int64;
  N: SizeInt;
begin
  Pending := FOutgoing.Pending;
  try
    while FBacklog.Count > 0 do
    begin
      { in pieces, as one call takes no more than 2 GiB }
      N := FBacklog.Count;
      if N > 1 shl 20 then
        N := 1 shl 20;
      N := FSslObj.Conn.Write(QueuePtr(FBacklog), N);
      QueueSkip(FBacklog, N);
    end;
  except
    { TLS has to read first; the rest waits }
    on E: ESSLWantReadError do ;
    on E: ESSLSyscallError do ;
  end;
  { count what the program has caused }
  Inc(FOutgoingAppSize, Int64(FOutgoing.Pending) - Pending);
  ProcessOutgoing;
end;

procedure SSLProtocol.ProcessOutgoing;
var
  Data: RawByteString;
begin
  { the transport below has too much to send }
  if not FSslWritingPaused then
  begin
    Data := FOutgoing.ReadStr;
    FOutgoingAppSize := 0;
    if (Data <> '') and (FTransport <> nil) then
      FTransport.Write(Data);
  end;
  ControlAppWriting;
end;

procedure SSLProtocol.DoRead;
begin
  { no data in the other states }
  if not (FState in [ssWrapped, ssFlushing]) then
    Exit;
  try
    { it stays inside TLS until the program reads again }
    if not FAppReadingPaused then
    begin
      if FAppProtocol = nil then
        Exit;
      if FAppProtocol.Buffered then
        DoReadBuffered
      else
        DoReadCopied;
      { reading may have made it possible to write again }
      if FBacklog.Count > 0 then
        DoWrite
      else
        ProcessOutgoing;
    end;
    { stop the reading below when too much is waiting }
    ControlSslReading;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) or (E is EAsyncCancelledError) then
        raise;
      FatalError(AsyncCaptureExc, 'Fatal error on SSL protocol');
    end;
  end;
end;

procedure SSLProtocol.DoReadLater(const Fut: IAsyncFuture);
begin
  DoRead;
end;

procedure SSLProtocol.DoReadBuffered;
var
  P: IAsyncProtocol;
  Buf: PByte;
  Offset, Count, Wants: SizeInt;
begin
  P := FAppProtocol;
  Offset := 0;
  { 1 means that the end has not come }
  Count := 1;
  { the memory of the program, so nothing is copied twice }
  Buf := P.GetBuffer(FIncoming.Pending, Wants);
  try
    Count := FSslObj.ReadBuf(Buf, Wants);
    if Count > 0 then
    begin
      Offset := Count;
      { fill it as far as possible }
      while Offset < Wants do
      begin
        Count := FSslObj.ReadBuf(Buf + Offset, Wants - Offset);
        if Count = 0 then
          Break;
        Inc(Offset, Count);
      end;
      { full: there may be more, but let others run first }
      if Offset >= Wants then
        FLoop.CallCallable(MethodCall(@DoReadLater), nil);
    end;
  except
    { no more data at hand }
    on E: ESSLWantReadError do ;
    on E: ESSLSyscallError do ;
  end;
  if Offset > 0 then
    P.BufferUpdated(Offset);
  { the other side said goodbye }
  if Count = 0 then
  begin
    CallEofReceived;
    StartShutdown;
  end;
end;

procedure SSLProtocol.DoReadCopied;
var
  P: IAsyncProtocol;
  Q: TByteQueue;
  N: SizeInt;
begin
  P := FAppProtocol;
  Q := Default(TByteQueue);
  { more than 0 so that the loop begins }
  N := 1;
  try
    while N > 0 do
    begin
      { FBuf is free: its bytes are in the BIO }
      N := FSslObj.ReadBuf(@FBuf[0], Length(FBuf));
      QueueAdd(Q, @FBuf[0], N);
    end;
  except
    on E: ESSLWantReadError do ;
    on E: ESSLSyscallError do ;
  end;
  { all in one piece }
  if Q.Count > 0 then
    P.DataReceived(QueueTake(Q, Q.Count));
  if N = 0 then
  begin
    CallEofReceived;
    StartShutdown;
  end;
end;

procedure SSLProtocol.CallEofReceived;
begin
  try
    if (FAppState = saConMade) and (FAppProtocol <> nil) then
    begin
      FAppState := saEof;
      { the connection is closed in any case }
      if FAppProtocol.EofReceived then
        LogWarning('returning true from eof_received() has no effect ' +
          'when using ssl');
    end;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      FatalError(AsyncCaptureExc, 'Error calling eof_received()');
    end;
  end;
end;

procedure SSLProtocol.ControlAppWriting;
var
  Size: Int64;
  Msg: string;
  Context: TAsyncErrorContext;
begin
  { both what is encrypted and what is not }
  Size := WriteBufferSize;
  Msg := '';
  try
    { too much: ask the program to wait }
    if (Size >= FOutgoingHigh) and not FAppWritingPaused then
    begin
      FAppWritingPaused := True;
      Msg := 'protocol.pause_writing() failed';
      if FAppProtocol <> nil then
        FAppProtocol.PauseWriting;
    end
    { little enough: let it go on }
    else if (Size <= FOutgoingLow) and FAppWritingPaused then
    begin
      FAppWritingPaused := False;
      Msg := 'protocol.resume_writing() failed';
      if FAppProtocol <> nil then
        FAppProtocol.ResumeWriting;
    end;
  except
    { an error of the program is reported and does no other harm }
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Context := AsyncErrorContext(Msg, E);
      if FAppTransport <> nil then
        AsyncAddText(Context, 'transport', FAppTransport.Repr);
      AsyncAddText(Context, 'protocol', Repr);
      FLoop.CallExceptionHandler(Context);
    end;
  end;
end;

function SSLProtocol.WriteBufferSize: Int64;
begin
  { waiting in TLS and in front of it }
  Result := Int64(FOutgoing.Pending) + FBacklog.Count;
end;

procedure SSLProtocol.SetWriteLimits(High, Low: Int64);
begin
  SslWaterMarks(High, Low, FLOW_CONTROL_HIGH_WATER_SSL_WRITE);
  FOutgoingHigh := High;
  FOutgoingLow := Low;
end;

procedure SSLProtocol.ResumeAppReading;
begin
  if not FAppReadingPaused then
    Exit;
  FAppReadingPaused := False;
  { in the next round, not from inside the call of the program }
  if FState <> ssUnwrapped then
    FLoop.CallCallable(MethodCall(@Resume), nil);
end;

procedure SSLProtocol.Resume(const Fut: IAsyncFuture);
begin
  case FState of
    ssWrapped: DoRead;
    ssFlushing: DoFlush;
    ssShutdown: DoShutdown;
    ssUnwrapped, ssDoHandshake: ;
  end;
end;

procedure SSLProtocol.ControlSslReading;
var
  Size: Int64;
begin
  { without the bytes of the program, which have their own limit }
  Size := Int64(FIncoming.Pending) + Int64(FOutgoing.Pending) -
    FOutgoingAppSize;
  { the program does not read fast enough }
  if (Size >= FIncomingHigh) and not FSslReadingPaused then
  begin
    FSslReadingPaused := True;
    if FTransport <> nil then
      FTransport.PauseReading;
  end
  else if (Size <= FIncomingLow) and FSslReadingPaused then
  begin
    FSslReadingPaused := False;
    if FTransport <> nil then
      FTransport.ResumeReading;
  end;
end;

procedure SSLProtocol.PauseWriting;
begin
  FSslWritingPaused := True;
end;

procedure SSLProtocol.ResumeWriting;
begin
  FSslWritingPaused := False;
  { what was held back goes out now }
  ProcessOutgoing;
  ControlSslReading;
end;

procedure SSLProtocol.FatalError(const Exc: IAsyncExc;
  const Message: string);
var
  Context: TAsyncErrorContext;
begin
  if FTransport <> nil then
    { no goodbye after an error }
    FTransport.Impl.ForceClose(Exc);
  { a broken connection is normal; all else is reported }
  if Exc.Exc is EPyOSError then
  begin
    if FLoop.Debug then
      LogDebugExc(Repr + ': ' + Message, Exc);
    Exit;
  end;
  if Exc.Exc is EAsyncCancelledError then
    Exit;
  Context := AsyncErrorContext(Message, Exc.Exc);
  if FTransport <> nil then
    AsyncAddText(Context, 'transport', FTransport.Repr);
  AsyncAddText(Context, 'protocol', Repr);
  FLoop.CallExceptionHandler(Context);
end;
