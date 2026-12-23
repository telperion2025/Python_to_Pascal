{ protocols.py, transports.py, trsock.py and helpers }

const
  LOG_THRESHOLD_FOR_CONNLOST_WRITES = 5;
  ACCEPT_RETRY_DELAY = 1;
  SENDFILE_FALLBACK_READBUFFER_SIZE = 256 * 1024;
  FLOW_CONTROL_HIGH_WATER_SSL_READ = 256;     { KiB }
  FLOW_CONTROL_HIGH_WATER_SSL_WRITE = 512;    { KiB }
  MAX_READ = 256 * 1024;

function IsNone(T: Double): Boolean;
begin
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
  UniqueString(Q.Data);
  if Q.Head + Q.Count + Len > Length(Q.Data) then
  begin
    if Q.Head > 0 then
    begin
      Move(PByte(Q.Data)[Q.Head], PByte(Q.Data)[0], Q.Count);
      Q.Head := 0;
    end;
    if Q.Count + Len > Length(Q.Data) then
      SetLength(Q.Data, 2 * (Q.Count + Len));
  end;
  Move(Buf^, PByte(Q.Data)[Q.Head + Q.Count], Len);
  Inc(Q.Count, Len);
end;

function QueuePtr(const Q: TByteQueue): PByte;
begin
  Result := PByte(Q.Data) + Q.Head;
end;

procedure QueueSkip(var Q: TByteQueue; Len: SizeInt);
begin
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
  Result := Default(TAsyncNetOptions);
  Result.SslHandshakeTimeout := ASYNC_NONE;
  Result.SslShutdownTimeout := ASYNC_NONE;
  Result.LocalPort := NO_PORT;
  Result.HappyEyeballsDelay := ASYNC_NONE;
  Result.Backlog := 100;
  Result.Limit := ASYNC_DEFAULT_LIMIT;
end;

function AsyncProcOptions: TAsyncProcOptions;
begin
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
  if High = -1 then
    if Low = -1 then
      High := Kb * 1024
    else
      High := 4 * Low;
  if Low = -1 then
    { // }
    if High >= 0 then
      Low := High div 4
    else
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
        Result := Protocol.Impl.ClassName + '.ConnectionLost(' + Exc.Repr +
          ')';
    nkEof: Result := Protocol.Impl.ClassName + '.EofReceived()';
    nkWaiter: Result := '_set_result_unless_cancelled(' + Waiter.Repr +
      ', None)';
  else
    Result := Protocol.Impl.ClassName + '.ErrorReceived(' + Exc.Repr + ')';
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

function AsyncSocketRepr(Sock: TPySocket): string;
var
  A: TSockAddress;

  procedure Add(const Name: string);
  begin
    if (A.Shape <> asNone) and not ((A.Shape = asUnix) and (A.Path = '')) then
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
