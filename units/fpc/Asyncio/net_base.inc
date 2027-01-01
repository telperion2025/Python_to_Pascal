{ protocols.py, transports.py, trsock.py and helpers }

const
  { a warning is logged once this many writes to a dead connection were
    dropped }
  LOG_THRESHOLD_FOR_CONNLOST_WRITES = 5;
  ACCEPT_RETRY_DELAY = 1;
  SENDFILE_FALLBACK_READBUFFER_SIZE = 256 * 1024;
  FLOW_CONTROL_HIGH_WATER_SSL_READ = 256;     { KiB }
  FLOW_CONTROL_HIGH_WATER_SSL_WRITE = 512;    { KiB }
  MAX_READ = 256 * 1024;

function IsNone(T: Double): Boolean;
begin
  { ASYNC_NONE stands for None }
  Result := T < -1e299;
end;

procedure NotImplemented;
begin
  raise EPyNotImplementedError.Create('');
end;

procedure LogWarning(const Text: string);
begin
  LogGetLogger('asyncio').Warning(Text);
end;

procedure LogDebug(const Text: string);
begin
  LogGetLogger('asyncio').Debug(Text);
end;

procedure LogInfo(const Text: string);
begin
  LogGetLogger('asyncio').Info(Text);
end;

{ "%r: %s" with exc_info=True }
procedure LogDebugExc(const Text: string; const Exc: IAsyncExc);
begin
  LogGetLogger('asyncio').Debug(Text, [], LogKwExcInfo(LogExcInfo(
    AsyncExcName(Exc.Exc), Exc.Exc.Message)));
end;

{ a ResourceWarning of a destructor, which must not raise }
procedure WarnUnclosed(const Text: string);
begin
  try
    Warn(Text, EResourceWarning);
  except
    on E: Exception do
      { the program turns warnings into errors: "Exception ignored in" }
      LogGetLogger('asyncio').Error('Exception ignored: ' + E.Message);
  end;
end;

{ ---- a queue of bytes ---- }

type
  TByteQueue = record
    Data: RawByteString;       { the bytes are Data[Head+1..Head+Count] }
    Head, Count: SizeInt;
  end;

procedure QueueClear(var Q: TByteQueue);
begin
  Q.Data := '';
  Q.Head := 0;
  Q.Count := 0;
end;

procedure QueueAdd(var Q: TByteQueue; Buf: PByte; Len: SizeInt);
begin
  if Len = 0 then
    Exit;
  { the string may be shared, and the bytes are changed in place below }
  UniqueString(Q.Data);
  { no room behind the last byte }
  if Q.Head + Q.Count + Len > Length(Q.Data) then
  begin
    { first use the free part at the front }
    if Q.Head > 0 then
    begin
      Move(PByte(Q.Data)[Q.Head], PByte(Q.Data)[0], Q.Count);
      Q.Head := 0;
    end;
    { still too small: make it twice as big, so that adding stays quick }
    if Q.Count + Len > Length(Q.Data) then
      SetLength(Q.Data, 2 * (Q.Count + Len));
  end;
  { behind the bytes that are waiting }
  Move(Buf^, PByte(Q.Data)[Q.Head + Q.Count], Len);
  Inc(Q.Count, Len);
end;

function QueuePtr(const Q: TByteQueue): PByte;
begin
  Result := PByte(Q.Data) + Q.Head;
end;

procedure QueueSkip(var Q: TByteQueue; Len: SizeInt);
begin
  { only the head moves; the bytes stay where they are }
  Inc(Q.Head, Len);
  Dec(Q.Count, Len);
  if Q.Count = 0 then
  begin
    Q.Head := 0;
    { a big buffer goes back }
    if Length(Q.Data) > 1024 * 1024 then
      Q.Data := '';
  end;
end;

function QueueTake(var Q: TByteQueue; Len: SizeInt): RawByteString;
begin
  Result := '';
  { at most what is there }
  if Len > Q.Count then
    Len := Q.Count;
  if Len = 0 then
    Exit;
  SetLength(Result, Len);
  Move(QueuePtr(Q)^, PByte(Result)^, Len);
  QueueSkip(Q, Len);
end;

{ ---- factories ---- }

type
  TFactory = class(TInterfacedObject, IAsyncFactory)
    FClass: TAsyncProtocolClass;
    FMethod: TAsyncFactoryMethod;
    FNested: TAsyncFactoryNested;
    { the same protocol each time }
    FFixed: IAsyncProtocol;
    function Make: IAsyncProtocol;
  end;

function TFactory.Make: IAsyncProtocol;
begin
  if FFixed <> nil then
    Result := FFixed
  else if FClass <> nil then
    Result := FClass.Create
  { the class came first, then a method, then a nested function }
  else if Assigned(FMethod) then
    Result := FMethod()
  else
    Result := FNested();
end;

function AsyncFactory(AClass: TAsyncProtocolClass): IAsyncFactory;
var
  F: TFactory;
begin
  F := TFactory.Create;
  F.FClass := AClass;
  Result := F;
end;

function AsyncFactory(Fn: TAsyncFactoryMethod): IAsyncFactory;
var
  F: TFactory;
begin
  F := TFactory.Create;
  F.FMethod := Fn;
  Result := F;
end;

function AsyncFactory(Fn: TAsyncFactoryNested): IAsyncFactory;
var
  F: TFactory;
begin
  F := TFactory.Create;
  F.FNested := Fn;
  Result := F;
end;

function FixedFactory(const Protocol: IAsyncProtocol): IAsyncFactory;
var
  F: TFactory;
begin
  F := TFactory.Create;
  F.FFixed := Protocol;
  Result := F;
end;

{ ---- options ---- }

function AsyncOptions: TAsyncNetOptions;
begin
  { every field starts at zero, which means "not given" for most }
  Result := Default(TAsyncNetOptions);
  Result.SslHandshakeTimeout := ASYNC_NONE;
  Result.SslShutdownTimeout := ASYNC_NONE;
  { 0 is a real port, so another number stands for None }
  Result.LocalPort := NO_PORT;
  Result.HappyEyeballsDelay := ASYNC_NONE;
  Result.Backlog := 100;
  Result.Limit := ASYNC_DEFAULT_LIMIT;
end;

function AsyncProcOptions: TAsyncProcOptions;
begin
  { all three streams are pipes }
  Result := AsyncProcOptions(ASYNC_PIPE, ASYNC_PIPE, ASYNC_PIPE);
end;

function AsyncProcOptions(Stdin, Stdout, Stderr: Integer): TAsyncProcOptions;
begin
  Result := Default(TAsyncProcOptions);
  Result.Stdin := Stdin;
  Result.Stdout := Stdout;
  Result.Stderr := Stderr;
  Result.Limit := ASYNC_DEFAULT_LIMIT;
end;

function AsyncNetLoop: TAsyncNetLoop;
begin
  { a loop of another class has no connections }
  Result := AsyncGetRunningLoop as TAsyncNetLoop;
end;

{ ---- protocols ---- }

constructor TAsyncProtocol.Create;
begin
  inherited Create;
end;

function TAsyncProtocol.Impl: TAsyncProtocol;
begin
  Result := Self;
end;

{ object.__repr__() }
function ObjectRepr(const Name: string; Obj: TObject): string;
begin
  Result := '<' + Name + ' object at 0x' +
    LowerCase(Format('%x', [PtrUInt(Obj)])) + '>';
end;

function TAsyncProtocol.Repr: string;
begin
  Result := ObjectRepr(ClassName, Self);
end;

function TAsyncProtocol.Buffered: Boolean;
begin
  Result := False;
end;

{$PUSH}{$WARN 5024 OFF}
{ the methods below do nothing; a protocol overrides those it needs }
procedure TAsyncProtocol.ConnectionMade(const Transport: IAsyncTransport);
begin
end;

procedure TAsyncProtocol.ConnectionLost(const Exc: IAsyncExc);
begin
end;

procedure TAsyncProtocol.PauseWriting;
begin
end;

procedure TAsyncProtocol.ResumeWriting;
begin
end;

procedure TAsyncProtocol.DataReceived(const Data: RawByteString);
begin
end;

function TAsyncProtocol.EofReceived: Boolean;
begin
  { False: the transport may close itself }
  Result := False;
end;

function TAsyncProtocol.GetBuffer(SizeHint: SizeInt; out Size: SizeInt):
  PByte;
begin
  Size := 0;
  Result := nil;
end;

procedure TAsyncProtocol.BufferUpdated(Count: SizeInt);
begin
end;

procedure TAsyncProtocol.DatagramReceived(const Data: RawByteString;
  const Addr: TSockAddress);
begin
end;

procedure TAsyncProtocol.ErrorReceived(const Exc: IAsyncExc);
begin
end;

procedure TAsyncProtocol.PipeDataReceived(Fd: Integer;
  const Data: RawByteString);
begin
end;

procedure TAsyncProtocol.PipeConnectionLost(Fd: Integer;
  const Exc: IAsyncExc);
begin
end;

procedure TAsyncProtocol.ProcessExited;
begin
end;

procedure TAsyncProtocol.Abandoned;
begin
end;

{ ---- transports ---- }

{ the transports override what they can do; the rest raises, as in Python }
procedure TAsyncTransport.ForceClose(const Exc: IAsyncExc);
begin
  NotImplemented;
end;

function TAsyncTransport.StartTlsCompatible: Boolean;
begin
  Result := False;
end;

function TAsyncTransport.SendfileCompatible: TAsyncSendfileMode;
begin
  Result := smUnsupported;
{ a sendfile through this transport is not possible }
end;

function TAsyncTransport.ProtocolPaused: Boolean;
begin
  Result := False;
end;

procedure TAsyncTransport.DoSendTo(const Data: RawByteString;
  const Addr: TSockAddress);
begin
  NotImplemented;
end;

function TAsyncTransport.Repr: string;
begin
  Result := ObjectRepr(ClassName, Self);
end;

function TAsyncTransport.Impl: TAsyncTransport;
begin
  Result := Self;
end;

procedure TAsyncTransport.Close;
begin
  NotImplemented;
end;

function TAsyncTransport.IsClosing: Boolean;
begin
  Result := False;
  NotImplemented;
end;

procedure TAsyncTransport.Abort;
begin
  NotImplemented;
end;

procedure TAsyncTransport.SetProtocol(const Protocol: IAsyncProtocol);
begin
  NotImplemented;
end;

function TAsyncTransport.GetProtocol: IAsyncProtocol;
begin
  Result := nil;
  NotImplemented;
end;

function TAsyncTransport.IsReading: Boolean;
begin
  Result := False;
  NotImplemented;
end;

procedure TAsyncTransport.PauseReading;
begin
  NotImplemented;
end;

procedure TAsyncTransport.ResumeReading;
begin
  NotImplemented;
end;

procedure TAsyncTransport.Write(const Data: RawByteString);
begin
  NotImplemented;
end;

procedure TAsyncTransport.WriteLines(const Data: array of RawByteString);
var
  All: RawByteString;
  I: Integer;
begin
  { one string, so that it goes out in one call }
  All := '';
  for I := 0 to High(Data) do
    All := All + Data[I];
  Write(All);
end;

procedure TAsyncTransport.WriteEof;
begin
  NotImplemented;
end;

function TAsyncTransport.CanWriteEof: Boolean;
begin
  Result := False;
  NotImplemented;
end;

function TAsyncTransport.GetWriteBufferSize: Int64;
begin
  Result := 0;
  NotImplemented;
end;

procedure TAsyncTransport.GetWriteBufferLimits(out Low, High: Int64);
begin
  Low := 0;
  High := 0;
  NotImplemented;
end;

procedure TAsyncTransport.SetWriteBufferLimits(High: Int64; Low: Int64);
begin
  NotImplemented;
end;
{$POP}

procedure TAsyncTransport.SendTo(const Data: RawByteString);
begin
  DoSendTo(Data, NoAddr);
end;

procedure TAsyncTransport.SendTo(const Data: RawByteString;
  const Addr: TSockAddress);
begin
  DoSendTo(Data, Addr);
end;

function TAsyncTransport.GetSocket: TPySocket;
begin
  Result := nil;
end;

function TAsyncTransport.GetSockName: TSockAddress;
begin
  Result := NoAddr;
end;

function TAsyncTransport.GetPeerName: TSockAddress;
begin
  Result := NoAddr;
end;

function TAsyncTransport.GetPipe: Integer;
begin
  Result := -1;
end;

function TAsyncTransport.GetSslContext: TSSLContext;
begin
  Result := nil;
end;

function TAsyncTransport.GetSslObject: TSSLObject;
begin
  Result := nil;
end;

{ high and low of _set_write_buffer_limits and add_flowcontrol_defaults }
procedure WaterMarks(var High, Low: Int64; Kb: Int64);
begin
  { -1 stands for None; when neither is given the default counts }
  if High = -1 then
    if Low = -1 then
      High := Kb * 1024
    else
      { only the lower mark is given }
      High := 4 * Low;
  if Low = -1 then
    { // }
    if High >= 0 then
      Low := High div 4
    else
      { the quotient is rounded down for negative numbers too, as in Python }
      Low := -((3 - High) div 4);
end;

{ ---- calls that the loop makes later ---- }

type
  TNetCallKind = (nkMade, nkLost, nkEof, nkWaiter, nkError);

  TNetCall = class(TAsyncCallable)
    Kind: TNetCallKind;
    Protocol: IAsyncProtocol;
    Transport: IAsyncTransport;
    Exc: IAsyncExc;
    Waiter: IAsyncFuture;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TNetCall.Invoke(const Fut: IAsyncFuture);
begin
  case Kind of
    nkMade: Protocol.ConnectionMade(Transport);
    nkLost: Protocol.ConnectionLost(Exc);
    nkEof: Protocol.EofReceived;
    nkWaiter: AsyncSetResultUnlessCancelled(Waiter, JsonNull);
    nkError: Protocol.ErrorReceived(Exc);
  end;
end;

function TNetCall.Describe: string;
begin
  case Kind of
    nkMade: Result := Protocol.Impl.ClassName + '.ConnectionMade(' +
      Transport.Repr + ')';
    nkLost: if Exc = nil then
        Result := Protocol.Impl.ClassName + '.ConnectionLost(None)'
      else
        Result := Protocol.Impl.ClassName + '.ConnectionLost(' +
          AsyncExcRepr(Exc.Exc) +
          ')';
    nkEof: Result := Protocol.Impl.ClassName + '.EofReceived()';
    nkWaiter: Result := '_set_result_unless_cancelled(' + Waiter.Repr +
      ', None)';
  else
    Result := Protocol.Impl.ClassName + '.ErrorReceived(' +
      AsyncExcRepr(Exc.Exc) + ')';
  end;
end;

function MadeCall(const Protocol: IAsyncProtocol;
  const Transport: IAsyncTransport): IAsyncCallable;
var
  C: TNetCall;
begin
  C := TNetCall.Create;
  Result := C;
  C.Kind := nkMade;
  C.Protocol := Protocol;
  C.Transport := Transport;
end;

function LostCall(const Protocol: IAsyncProtocol; const Exc: IAsyncExc):
  IAsyncCallable;
var
  C: TNetCall;
begin
  C := TNetCall.Create;
  Result := C;
  C.Kind := nkLost;
  C.Protocol := Protocol;
  C.Exc := Exc;
end;

function WaiterCall(const Waiter: IAsyncFuture): IAsyncCallable;
var
  C: TNetCall;
begin
  C := TNetCall.Create;
  Result := C;
  C.Kind := nkWaiter;
  C.Waiter := Waiter;
end;

function EofCall(const Protocol: IAsyncProtocol): IAsyncCallable;
var
  C: TNetCall;
begin
  C := TNetCall.Create;
  Result := C;
  C.Kind := nkEof;
  C.Protocol := Protocol;
end;

{ ---- sockets as texts ---- }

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

function KindRepr(Kind: Integer): string;
begin
  if Kind = SOCK_STREAM then
    Result := '<SocketKind.SOCK_STREAM: '
  else if Kind = SOCK_DGRAM then
    Result := '<SocketKind.SOCK_DGRAM: '
  else
    Exit(IntToStr(Kind));
  Result := Result + IntToStr(Kind) + '>';
end;

{ repr() of socket.AddressInfo, or of a number with other bits }
function FlagsRepr(Flags: Integer): string;
begin
  Result := IntToStr(Flags);
  if Flags = AI_PASSIVE then
    Result := '<AddressInfo.AI_PASSIVE: ' + Result + '>';
end;

{ str() of a host }
function HostText(const Host: string): string;
begin
  Result := Host;
  if Host = '' then
    Result := 'None';
end;

{ repr() of a port }
function PortRepr(const Service: string): string;
var
  Port, Code: Integer;
begin
  if Service = '' then
    Exit('None');
  Val(Service, Port, Code);
  if Code = 0 then
    Result := IntToStr(Port)
  else
    Result := PythonReprStr(Service);
end;

function AsyncSocketRepr(Sock: TPySocket): string;
var
  A: TSockAddress;

  procedure Add(const Name: string);
  begin
    { an address that does not exist or is empty is left out }
    if (A.Shape <> asNone) and not ((A.Shape = asUnix) and (A.Path = '')) then
      { str() of the address }
      if A.Shape = asUnix then
        Result := Result + ', ' + Name + '=' + A.Path
      else
        Result := Result + ', ' + Name + '=' + AddrRepr(A);
  end;

begin
  Result := '<asyncio.TransportSocket fd=' + IntToStr(Sock.Fileno) +
    ', family=' + IntToStr(Sock.Family) + ', type=' + IntToStr(Sock.Kind) +
    ', proto=' + IntToStr(Sock.Proto);
  if Sock.Fileno <> -1 then
  begin
    try
      A := Sock.GetSockName;
      Add('laddr');
    except
      { a socket without this address }
      on E: EPyOSError do ;
    end;
    try
      A := Sock.GetPeerName;
      Add('raddr');
    except
      on E: EPyOSError do ;
    end;
  end;
  Result := Result + '>';
end;
