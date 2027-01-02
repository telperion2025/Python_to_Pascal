{ the sock_ methods of the loop, getaddrinfo and sendfile }

type
  TSockOpKind = (soRecv, soRecvInto, soRecvFrom, soRecvFromInto, soSendAll,
    soSendTo, soConnect, soAccept, soWritable);

  { one operation on a socket that does not block }
  TSockOp = class(TInterfacedObject)
    Loop: TAsyncNetLoop;
    Kind: TSockOpKind;
    Sock: TPySocket;
    Fd: Integer;
    Data: RawByteString;
    Buf: PByte;
    { Pos counts the bytes that were received or sent }
    Count, Pos: SizeInt;
    Addr: TSockAddress;
    Conn: TPySocket;
    { set while the operation waits }
    Fut: IAsyncFuture;
    Handle: IAsyncHandle;
    destructor Destroy; override;
    function Attempt: Boolean;
    procedure Ready(const F: IAsyncFuture);
    procedure Finished(const F: IAsyncFuture);
    procedure Wait;
    { attempts and waits }
    procedure Run;
  end;

destructor TSockOp.Destroy;
begin
  { nil when the caller has taken it }
  Conn.Free;
  inherited Destroy;
end;

{ False when it would block }
function TSockOp.Attempt: Boolean;
var
  Err: Integer;
begin
  Result := True;
  try
    case Kind of
      soRecv: Data := Sock.RecvStr(Count);
      soRecvInto: Pos := Sock.RecvBuf(Buf, Count);
      soRecvFrom: Data := Sock.RecvFromStr(Count, Addr);
      soRecvFromInto: Pos := Sock.RecvFromBuf(Buf, Count, 0, Addr);
      soSendAll:
        begin
          if Pos < Length(Data) then
            { the socket may take only a part }
            Inc(Pos, Sock.SendBuf(PByte(Data) + Pos, Length(Data) - Pos));
          Result := Pos = Length(Data);
        end;
      soSendTo: Pos := Sock.SendToStr(Data, Addr);
      soConnect:
        { the first time start it, the second time look how it went }
        if Fut = nil then
          Sock.Connect(Addr)
        else
        begin
          { the system keeps the error of the attempt here }
          Err := Sock.GetSockOpt(SOL_SOCKET, SO_ERROR);
          if Err <> 0 then
            raise PyOSErrorText(Err, 'Connect call failed ' +
              AddrRepr(Addr));
        end;
      soAccept:
        begin
          Conn := Sock.Accept(Addr);
          Conn.SetBlocking(False);
        end;
      { only the second time, when the loop says that it is ready }
      soWritable: Result := Fut <> nil;
    end;
  except
    on E: EPyBlockingIOError do
      Result := False;
    on E: EPyInterruptedError do
      Result := False;
  end;
end;

procedure TSockOp.Ready(const F: IAsyncFuture);
begin
  { cancelled in the meantime }
  if (Fut = nil) or Fut.Done then
    Exit;
  try
    { otherwise the loop calls again }
    if Attempt then
      Fut.SetResult(JsonNull);
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Fut.SetExc(AsyncCaptureExc);
    end;
  end;
end;

procedure TSockOp.Finished(const F: IAsyncFuture);
begin
  { another operation has taken the place in the loop }
  if (Handle = nil) or Handle.Cancelled then
    Exit;
  { stop watching the direction that was used }
  if Kind in [soSendAll, soSendTo, soConnect, soWritable] then
    Loop.RemoveWriter(Fd)
  else
    Loop.RemoveReader(Fd);
end;

procedure TSockOp.Wait;
var
  Event: Integer;
  Name: string;
begin
  Fut := Loop.CreateFuture;
  try
    { a transport may use the same descriptor }
    Loop.CheckFd(Fd);
    Event := EVENT_READ;
    Name := 'BaseSelectorEventLoop._sock_recv';
    { these four wait until writing is possible }
    if Kind in [soSendAll, soSendTo, soConnect, soWritable] then
    begin
      Event := EVENT_WRITE;
      Name := 'BaseSelectorEventLoop._sock_send';
    end;
    { the operation lives as long as the loop watches }
    Handle := Loop.SetEvents(Fd, Event,
      TAsyncMethodCallable.Create(@Ready, Name, Self));
    Fut.AddCallable(TAsyncMethodCallable.Create(@Finished,
      'BaseSelectorEventLoop._sock_done', Self));
    { let the other coroutines run }
    Await(Fut);
  finally
    Fut := nil;
  end;
end;

procedure TSockOp.Run;
begin
  { most operations are done at once }
  if not Attempt then
    Wait;
end;

type
  { a call in a thread }
  TNetJobKind = (njAddrInfo, njNameInfo, njRead);
  TNetJob = class(TInterfacedObject)
    Kind: TNetJobKind;
    Host, Service: string;
    Family, SockKind, Proto, Flags: Integer;
    Addr: TSockAddress;
    Infos: TAddrInfoArray;
    AFile: TBinaryIOBase;
    Buf: TByteArray;
    Count: SizeInt;
    procedure Work;
    procedure Run(Loop: TAsyncLoop);
  end;

procedure TNetJob.Work;
begin
  { runs in a thread of the executor, so it may block }
  case Kind of
    njAddrInfo:
      { an empty host means all addresses of the machine }
      if Host = '' then
        Infos := GetAddrInfoAny(Service, Family, SockKind, Proto, Flags)
      else
        Infos := GetAddrInfo(Host, Service, Family, SockKind, Proto, Flags);
    njNameInfo: GetNameInfo(Addr, Flags, Host, Service);
    njRead: Count := AFile.ReadInto(@Buf[0], Count);
  end;
end;

procedure TNetJob.Run(Loop: TAsyncLoop);
const
  Names: array[TNetJobKind] of string = ('getaddrinfo', 'getnameinfo',
    'readinto');
var
  Fn: TAsyncFn;
begin
  Fn := AsyncFn(@Work, Names[Kind]);
  Fn.Keep := Self;
  { nil is the default executor of the loop }
  Await(Loop.RunInExecutor(nil, Fn));
end;

{ ---- the loop ---- }

constructor TAsyncNetLoop.Create;
{$IFDEF UNIX}
var
  Old: SigActionRec;
begin
  { as the interpreter does when it starts }
  { a write to a closed connection must give an error, not end the program }
  if (fpSigaction(SIGPIPE, nil, @Old) = 0) and
    { a handler of the program is left alone }
    (PtrUInt(Pointer(Old.sa_handler)) = SIG_DFL) then
    fpSignal(SIGPIPE, SignalHandler(SIG_IGN));
{$ELSE}
begin
{$ENDIF}
  { the inherited constructor may use it already }
  FTransports := TFPList.Create;
  inherited Create;
end;

destructor TAsyncNetLoop.Destroy;
var
  I: Integer;
  T: TNetTransport;
  Keep: IAsyncTransport;
begin
  if FTransports <> nil then
    for I := 0 to FTransports.Count - 1 do
      TNetTransport(FTransports[I]).WarnOpen;
  { end the connections that are left, the newest first }
  while (FTransports <> nil) and (FTransports.Count > 0) do
  begin
    T := TNetTransport(FTransports[FTransports.Count - 1]);
    { the transport must live until Abandon has returned }
    Keep := T;
    FTransports.Delete(FTransports.Count - 1);
    { stop watching the socket before it is closed }
    if not IsClosed and (T.UsedFd >= 0) then
    begin
      ClearEvents(T.UsedFd, EVENT_READ);
      ClearEvents(T.UsedFd, EVENT_WRITE);
    end;
    T.Abandon;
    Keep := nil;
  end;
  { the inherited one may still use the list }
  inherited Destroy;
  FTransports.Free;
end;

function TAsyncNetLoop.FdTransport(Fd: Integer): TAsyncTransport;
var
  I: Integer;
begin
  { the newest is the most likely one }
  for I := FTransports.Count - 1 downto 0 do
  begin
    Result := TAsyncTransport(FTransports[I]);
    if TNetTransport(Result).UsedFd = Fd then
      Exit;
  end;
  Result := nil;
end;

{ _ensure_fd_no_transport }
procedure TAsyncNetLoop.CheckFd(Fd: Integer);
var
  T: TAsyncTransport;
begin
  if Fd < 0 then
    Exit;
  T := FdTransport(Fd);
  { one that is closing does not use it any more }
  if (T <> nil) and not T.IsClosing then
    raise EPyRuntimeError.Create('File descriptor ' + IntToStr(Fd) +
      ' is used by transport ' + T.Repr);
end;

procedure CheckSslSocket(Sock: TPySocket);
begin
  if Sock is TSSLSocket then
    raise EPyTypeError.Create('Socket cannot be of type SSLSocket');
end;

procedure TAsyncNetLoop.CheckSock(Sock: TPySocket);
begin
  CheckSslSocket(Sock);
  { a socket that blocks would stop the whole loop }
  if Debug and (Sock.GetTimeout <> 0) then
    raise EPyValueError.Create('the socket must be non-blocking');
end;

function AddrInfoRepr(const Infos: TAddrInfoArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Infos) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + FamilyRepr(Infos[I].Family) + ', ' +
      KindRepr(Infos[I].Kind) + ', ' + IntToStr(Infos[I].Proto) + ', ' +
      PythonReprStr(Infos[I].CanonName) + ', ' + AddrRepr(Infos[I].Addr) +
      ')';
  end;
  Result := Result + ']';
end;

function TAsyncNetLoop.GetAddrInfo(const Host, Service: string;
  Family: Integer; Kind: Integer; Proto: Integer; Flags: Integer):
  TAddrInfoArray;
var
  Job: TNetJob;
  Keep: IInterface;
  Info: string;
  Start: Double;
begin
  Info := '';
  Start := 0;
  Job := TNetJob.Create;
  Keep := Job;
  Job.Kind := njAddrInfo;
  Job.Host := Host;
  Job.Service := Service;
  Job.Family := Family;
  Job.SockKind := Kind;
  Job.Proto := Proto;
  Job.Flags := Flags;
  if Debug then
  begin
    Info := HostText(Host) + ':' + PortRepr(Service);
    if Family <> 0 then
      Info := Info + ', family=' + FamilyRepr(Family);
    if Kind <> 0 then
      Info := Info + ', type=' + KindRepr(Kind);
    if Proto <> 0 then
      Info := Info + ', proto=' + IntToStr(Proto);
    if Flags <> 0 then
      Info := Info + ', flags=' + FlagsRepr(Flags);
    LogDebug('Get address info ' + Info);
    Start := Time;
  end;
  { waits for the thread }
  Job.Run(Self);
  Result := Job.Infos;
  if Info <> '' then
  begin
    Start := Time - Start;
    Info := 'Getting address info ' + Info + ' took ' +
      FormatX.FormatFloatFixed(Start * 1000, 3, False) + 'ms: ' +
      AddrInfoRepr(Result);
    if Start >= SlowCallbackDuration then
      LogInfo(Info)
    else
      LogDebug(Info);
  end;
  Keep := nil;
end;

procedure TAsyncNetLoop.GetNameInfo(const Addr: TSockAddress; Flags: Integer;
  out Host, Service: string);
var
  Job: TNetJob;
  Keep: IInterface;
begin
  Job := TNetJob.Create;
  Keep := Job;
  Job.Kind := njNameInfo;
  Job.Addr := Addr;
  Job.Flags := Flags;
  Job.Run(Self);
  Host := Job.Host;
  Service := Job.Service;
  Keep := nil;
end;

function NewSockOp(Loop: TAsyncNetLoop; Kind: TSockOpKind; Sock: TPySocket;
  out Keep: IInterface): TSockOp;
begin
  Loop.CheckSock(Sock);
  Result := TSockOp.Create;
  { the caller holds the operation through this reference }
  Keep := Result;
  Result.Loop := Loop;
  Result.Kind := Kind;
  Result.Sock := Sock;
  Result.Fd := Sock.Fileno;
end;

function TAsyncNetLoop.SockRecv(Sock: TPySocket; N: SizeInt): RawByteString;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soRecv, Sock, Keep);
  Op.Count := N;
  Op.Run;
  Result := Op.Data;
end;

function TAsyncNetLoop.SockRecvInto(Sock: TPySocket; Buf: PByte;
  Count: SizeInt): SizeInt;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soRecvInto, Sock, Keep);
  Op.Buf := Buf;
  Op.Count := Count;
  Op.Run;
  Result := Op.Pos;
end;

function TAsyncNetLoop.SockRecvFrom(Sock: TPySocket; N: SizeInt;
  out Addr: TSockAddress): RawByteString;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soRecvFrom, Sock, Keep);
  Op.Count := N;
  Op.Run;
  Addr := Op.Addr;
  Result := Op.Data;
end;

function TAsyncNetLoop.SockRecvFromInto(Sock: TPySocket; Buf: PByte;
  Count: SizeInt; out Addr: TSockAddress): SizeInt;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soRecvFromInto, Sock, Keep);
  Op.Buf := Buf;
  Op.Count := Count;
  Op.Run;
  Addr := Op.Addr;
  Result := Op.Pos;
end;

procedure TAsyncNetLoop.SockSendAll(Sock: TPySocket;
  const Data: RawByteString);
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soSendAll, Sock, Keep);
  Op.Data := Data;
  Op.Run;
end;

function TAsyncNetLoop.SockSendTo(Sock: TPySocket; const Data: RawByteString;
  const Addr: TSockAddress): SizeInt;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soSendTo, Sock, Keep);
  Op.Data := Data;
  Op.Addr := Addr;
  Op.Run;
  Result := Op.Pos;
end;

procedure TAsyncNetLoop.DoSockConnect(Sock: TPySocket;
  const Addr: TSockAddress);
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soConnect, Sock, Keep);
  Op.Addr := Addr;
  Op.Run;
end;

procedure TAsyncNetLoop.SockConnect(Sock: TPySocket;
  const Addr: TSockAddress);
var
  Infos: TAddrInfoArray;
begin
  CheckSock(Sock);
  { look the host up first, so that connect does not block }
  if (Sock.Family = AF_INET) or (Sock.Family = AF_INET6) then
  begin
    Infos := EnsureResolved(Addr.Host, IntToStr(Addr.Port), Sock.Family,
      Sock.Kind, Sock.Proto, 0, Addr.FlowInfo, Addr.ScopeId);
    { only the first address is tried, as in Python }
    DoSockConnect(Sock, Infos[0].Addr);
  end
  else
    DoSockConnect(Sock, Addr);
end;

function TAsyncNetLoop.SockAccept(Sock: TPySocket; out Addr: TSockAddress):
  TPySocket;
var
  Op: TSockOp;
  Keep: IInterface;
begin
  Op := NewSockOp(Self, soAccept, Sock, Keep);
  Op.Run;
  Addr := Op.Addr;
  Result := Op.Conn;
  { the caller owns the socket from here on }
  Op.Conn := nil;
end;

procedure TAsyncNetLoop.WaitWritable(Fd: Integer);
var
  Op: TSockOp;
  Keep: IInterface;
begin
  { without a socket object, as only the descriptor is known }
  Op := TSockOp.Create;
  Keep := Op;
  Op.Loop := Self;
  Op.Kind := soWritable;
  Op.Fd := Fd;
  Op.Wait;
end;

{ ---- sendfile ---- }

procedure CheckSendfileParams(Sock: TPySocket; Offset, Count: Int64);
begin
  if Sock.Kind <> SOCK_STREAM then
    raise EPyValueError.Create(
      'only SOCK_STREAM type sockets are supported');
  if (Count <> -1) and (Count <= 0) then
    raise EPyValueError.CreateFmt(
      'count must be a positive integer (got %d)', [Count]);
  if Offset < 0 then
    raise EPyValueError.CreateFmt(
      'offset must be a non-negative integer (got %d)', [Offset]);
end;

function TAsyncNetLoop.SockSendFile(Sock: TPySocket; AFile: TBinaryIOBase;
  Offset: Int64; Count: Int64; Fallback: Boolean): Int64;
begin
  CheckSock(Sock);
  CheckSendfileParams(Sock, Offset, Count);
  try
    { first let the system do it }
    Exit(SendfileNative(Sock, AFile, Offset, Count));
  except
    { not with this file or socket; copy the bytes here }
    on E: EAsyncSendfileNotAvailableError do
      if not Fallback then
        raise;
  end;
  Result := SendfileSockFallback(Sock, AFile, Offset, Count);
end;

{$IFDEF LINUX}
function c_sendfile(OutFd, InFd: LongInt; Offset: PInt64; Count: PtrUInt):
  PtrInt; cdecl; external 'c' name 'sendfile64';
function c_errno: PLongInt; cdecl; external 'c' name '__errno_location';

{ _sock_sendfile_native and _sock_sendfile_native_impl }
function TAsyncNetLoop.SendfileNative(Sock: TPySocket; AFile: TBinaryIOBase;
  Offset, Count: Int64): Int64;
var
  Info: BaseUnix.Stat;
  InFd: PtrInt;
  Block, Start: Int64;
  Sent: PtrInt;
  Err, Fd: Integer;
begin
  Result := 0;
  try
    InFd := AFile.Fileno;
  except
    { a file in memory }
    on E: EPyUnsupportedOperation do
      InFd := -1;
  end;
  { a closed descriptor or the like }
  if (InFd < 0) or (fpFStat(InFd, Info) <> 0) then
    raise EAsyncSendfileNotAvailableError.Create('not a regular file');
  Block := Count;
  { no count: the whole file }
  if Count <= 0 then
    Block := Info.st_size;
  if Block = 0 then
    Exit;
  Fd := Sock.Fileno;
  try
    while True do
    begin
      { only what is still missing }
      if Count > 0 then
      begin
        Block := Count - Result;
        if Block <= 0 then
          Exit;
      end;
      { the call changes the variable, so give it a copy }
      Start := Offset;
      Sent := c_sendfile(Fd, InFd, @Start, Block);
      { the end of the file }
      if Sent = 0 then
        Exit;
      if Sent > 0 then
      begin
        Inc(Offset, Sent);
        Inc(Result, Sent);
      end
      else
      begin
        Err := c_errno^;
        if (Err <> ESysEAGAIN) and (Err <> ESysEINTR) then
        begin
          { nothing was sent, so copying is still possible }
          if Result = 0 then
            raise EAsyncSendfileNotAvailableError.Create(
              'os.sendfile call failed');
          if Err = ESysENOTCONN then
            raise EPyConnectionError.CreateErrno(Err,
              'socket is not connected');
          raise PyOSError(Err);
        end;
      end;
      { wait until the socket has room, also between the pieces }
      WaitWritable(Fd);
    end;
  finally
    { leave the file behind the last byte that was sent }
    if Result > 0 then
      fpLSeek(InFd, Offset, SEEK_SET);
  end;
end;
{$ELSE}
function TAsyncNetLoop.SendfileNative(Sock: TPySocket; AFile: TBinaryIOBase;
  Offset, Count: Int64): Int64;
begin
  Result := 0;
  raise EAsyncSendfileNotAvailableError.Create(
    'syscall sendfile is not available for socket ' + Sock.Repr);
end;
{$ENDIF}

type
  { reads from a file in a thread }
  TFileReader = class
    Job: TNetJob;
    Keep: IInterface;
    Block, Count, Offset, Total: Int64;
    constructor Create(AFile: TBinaryIOBase; AOffset, ACount,
      ABlock: Int64);
    { '' at the end }
    function Next(Loop: TAsyncLoop): RawByteString;
    procedure Finish;
  end;

constructor TFileReader.Create(AFile: TBinaryIOBase; AOffset, ACount,
  ABlock: Int64);
begin
  inherited Create;
  Offset := AOffset;
  Count := ACount;
  Block := ABlock;
  { no larger than what was asked for }
  if (Count > 0) and (Count < Block) then
    Block := Count;
  Job := TNetJob.Create;
  { Keep holds it, as Job is a plain reference }
  Keep := Job;
  Job.Kind := njRead;
  Job.AFile := AFile;
  SetLength(Job.Buf, Block);
  if Offset <> 0 then
    AFile.Seek(Offset);
end;

function TFileReader.Next(Loop: TAsyncLoop): RawByteString;
begin
  Result := '';
  if Count > 0 then
  begin
    if Count - Total < Block then
      Block := Count - Total;
    if Block <= 0 then
      Exit;
  end;
  Job.Count := Block;
  Job.Run(Loop);
  { fewer bytes than asked for at the end of the file }
  if Job.Count > 0 then
    SetString(Result, PAnsiChar(@Job.Buf[0]), Job.Count);
end;

procedure TFileReader.Finish;
begin
  { leave the file behind the last byte that was sent }
  if Total > 0 then
    Job.AFile.Seek(Offset + Total);
end;

function TAsyncNetLoop.SendfileSockFallback(Sock: TPySocket;
  AFile: TBinaryIOBase; Offset, Count: Int64): Int64;
var
  Reader: TFileReader;
  Data: RawByteString;
begin
  Reader := TFileReader.Create(AFile, Offset, Count,
    SENDFILE_FALLBACK_READBUFFER_SIZE);
  try
    try
      while True do
      begin
        Data := Reader.Next(Self);
        if Data = '' then
          Break;
        { waits until all of it went out }
        SockSendAll(Sock, Data);
        Inc(Reader.Total, Length(Data));
      end;
      Result := Reader.Total;
    finally
      Reader.Finish;
    end;
  finally
    Reader.Free;
  end;
end;

type
  { stands in for the protocol while a file goes out }
  _SendfileFallbackProtocol = class(TAsyncProtocol)
  private
    FTransport: IAsyncTransport;
    FProto: IAsyncProtocol;
    FLoop: TAsyncLoop;
    FResumeReading, FResumeWriting: Boolean;
    FReadyFut: IAsyncFuture;
  public
    constructor CreateFor(ALoop: TAsyncLoop;
      const ATransport: IAsyncTransport);
    procedure Attach;
    procedure Drain;
    procedure Restore;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    procedure PauseWriting; override;
    procedure ResumeWriting; override;
    procedure DataReceived(const Data: RawByteString); override;
    function EofReceived: Boolean; override;
    procedure Abandoned; override;
  end;

constructor _SendfileFallbackProtocol.CreateFor(ALoop: TAsyncLoop;
  const ATransport: IAsyncTransport);
begin
  inherited Create;
  FLoop := ALoop;
  FTransport := ATransport;
  { remember what has to be set back }
  FProto := ATransport.GetProtocol;
  FResumeReading := ATransport.IsReading;
  FResumeWriting := ATransport.Impl.ProtocolPaused;
end;

procedure _SendfileFallbackProtocol.Attach;
begin
  { answers of the other side wait in the meantime }
  FTransport.PauseReading;
  FTransport.SetProtocol(Self);
  { the old protocol was asked to wait, so wait here as well }
  if FResumeWriting then
    FReadyFut := FLoop.CreateFuture;
end;

procedure _SendfileFallbackProtocol.Drain;
var
  Fut: IAsyncFuture;
begin
  if FTransport.IsClosing then
    raise EPyConnectionError.Create('Connection closed by peer');
  { set while the transport has too much to send }
  Fut := FReadyFut;
  if Fut <> nil then
    Await(Fut);
end;

procedure _SendfileFallbackProtocol.ConnectionMade(
  const Transport: IAsyncTransport);
begin
  raise EPyRuntimeError.Create('Invalid state: connection should have ' +
    'been established already.');
end;

procedure _SendfileFallbackProtocol.ConnectionLost(const Exc: IAsyncExc);
begin
  { let Drain end }
  if (FReadyFut <> nil) and not FReadyFut.Done then
    if Exc = nil then
      FReadyFut.SetException(EPyConnectionError.Create(
        'Connection is closed by peer'))
    else
      FReadyFut.SetExc(Exc);
  { the real protocol has to know it too }
  if FProto <> nil then
    FProto.ConnectionLost(Exc);
end;

procedure _SendfileFallbackProtocol.PauseWriting;
begin
  if FReadyFut = nil then
    FReadyFut := FLoop.CreateFuture;
end;

procedure _SendfileFallbackProtocol.ResumeWriting;
var
  Fut: IAsyncFuture;
begin
  Fut := FReadyFut;
  FReadyFut := nil;
  if Fut <> nil then
    AsyncSetResultUnlessCancelled(Fut, JsonBool(False));
end;

procedure _SendfileFallbackProtocol.DataReceived(const Data: RawByteString);
begin
  raise EPyRuntimeError.Create('Invalid state: reading should be paused');
end;

function _SendfileFallbackProtocol.EofReceived: Boolean;
begin
  Result := False;
  raise EPyRuntimeError.Create('Invalid state: reading should be paused');
end;

procedure _SendfileFallbackProtocol.Abandoned;
begin
  FTransport := nil;
  if FProto <> nil then
    FProto.Abandoned;
  FProto := nil;
end;

procedure _SendfileFallbackProtocol.Restore;
begin
  { the loop has ended in the meantime }
  if FTransport = nil then
    Exit;
  { nil when the connection was lost }
  if FTransport.GetProtocol <> nil then
    FTransport.SetProtocol(FProto);
  if FResumeReading then
    FTransport.ResumeReading;
  if FReadyFut <> nil then
    FReadyFut.Cancel;
  { the old protocol still thinks that it has to wait }
  if FResumeWriting then
    FProto.ResumeWriting;
  FTransport := nil;
end;

function TAsyncNetLoop.SendfileFallback(const Transport: IAsyncTransport;
  AFile: TBinaryIOBase; Offset, Count: Int64): Int64;
var
  Reader: TFileReader;
  Data: RawByteString;
  Proto: _SendfileFallbackProtocol;
  Keep: IAsyncProtocol;
begin
  { 16 KiB, as for the transport the data is written in pieces }
  Reader := TFileReader.Create(AFile, Offset, Count, 16384);
  try
    Proto := _SendfileFallbackProtocol.CreateFor(Self, Transport);
    Keep := Proto;
    Proto.Attach;
    try
      while True do
      begin
        Data := Reader.Next(Self);
        if Data = '' then
          Break;
        Transport.Write(Data);
        { do not read faster than it goes out }
        Proto.Drain;
        Inc(Reader.Total, Length(Data));
      end;
      Result := Reader.Total;
    finally
      Reader.Finish;
      Proto.Restore;
    end;
  finally
    Reader.Free;
  end;
  Keep := nil;
end;

{ _sendfile_native of the selector loop }
function TAsyncNetLoop.SendfileTransport(const Transport: IAsyncTransport;
  AFile: TBinaryIOBase; Offset, Count: Int64): Int64;
var
  T: _SelectorSocketTransport;
  Reading: Boolean;
begin
  T := Transport.Impl as _SelectorSocketTransport;
  { the transport must not stand in the way of its own socket }
  T.FHidden := True;
  Reading := T.IsReading;
  T.PauseReading;
  try
    { first what is waiting already, or the order would be wrong }
    Await(T.MakeEmptyWaiter);
    Result := SockSendFile(T.FSock, AFile, Offset, Count, False);
  finally
    { also when it failed or was cancelled }
    T.ResetEmptyWaiter;
    if Reading then
      T.ResumeReading;
    T.FHidden := False;
  end;
end;

function TAsyncNetLoop.SendFile(const Transport: IAsyncTransport;
  AFile: TBinaryIOBase; Offset: Int64; Count: Int64; Fallback: Boolean):
  Int64;
begin
  if Transport.IsClosing then
    raise EPyRuntimeError.Create('Transport is closing');
  if Transport.Impl.SendfileCompatible = smUnsupported then
    raise EPyRuntimeError.Create('sendfile is not supported for transport ' +
      Transport.Repr);
  if Transport.Impl.SendfileCompatible = smTryNative then
    try
      Exit(SendfileTransport(Transport, AFile, Offset, Count));
    except
      on E: EAsyncSendfileNotAvailableError do
        if not Fallback then
          raise;
    end;
  if not Fallback then
    raise EPyRuntimeError.Create('fallback is disabled and native ' +
      'sendfile is not supported for transport ' + Transport.Repr);
  Result := SendfileFallback(Transport, AFile, Offset, Count);
end;
