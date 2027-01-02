{ proactor_events.py and windows_events.py: the transports, the servers
  and the pipes of the proactor loop of Windows. _ProactorBasePipeTransport
  and its descendants are the transports of proactor_events.py, IPipeHandle
  with TPipeHandle is windows_utils.PipeHandle, TPipeServer is
  windows_events.PipeServer, and the methods of TAsyncProactorLoop below
  are _make_socket_transport, _make_datagram_transport,
  _make_pipe_transport, _start_serving, _stop_serving, _sendfile_native,
  start_serving_pipe, create_pipe_connection and windows_utils.pipe.
  FeedDataToBufferedProto is protocols._feed_data_to_buffered_proto of
  CPython 3.12.

  Deviations from the Python source:
  - There is no recv_into: a read goes into the string of the op and is
    copied after the await, as in net_proactor.inc.
  - Pascal has no multiple inheritance. The code for reading stands in
    _ProactorBasePipeTransport as protected methods, and the classes
    that can read call it in their overrides.
  - _ProactorWritePipeTransport starts the read that watches the other
    end in StartWatch, not in the constructor: the constructor has
    scheduled ConnectionMade already, and a failed constructor frees
    the object.
  - The futures carry a TJsonValue: a socket operation gives the number
    of bytes transferred. The data and the address of a receive live
    in the op, as in net_proactor.inc.
  - ConnectReadPipe and ConnectWritePipe take a raw handle here, where
    Python wraps it in a PipeHandle; the duplex transports of
    StartServingPipe and CreatePipeConnection take the handle out of
    the PipeHandle, because they hold a raw handle.
  - When a transport was not closed, Python collects the socket or the
    PipeHandle inside it before the transport. WarnOpen therefore
    closes a socket first and then warns 'unclosed transport ' + Repr,
    which shows fd=-1. For a pipe it warns 'unclosed <PipeHandle
    handle=N>' and closes the handle, as the __del__ of the PipeHandle
    does; the transport gives no warning of its own, because its repr
    raises on the closed handle.
  - The name of a pipe of AsyncWinPipe ends with the random characters
    of Tempfile.NextCandidateName, as tempfile.mktemp makes them.
  - The asserts of Python are raises of EPyAssertionError where they
    are kept.
  - _force_close sets _buffer to None in Python. ForceClose and Abandon
    of _ProactorDatagramTransport empty the queue of datagrams and
    reset its size, so that the repr shows no write_bufsize after
    Abort.
  - A pipe server that is never closed forms a circle: the server holds
    the accept future, the future holds the callback, and the callback
    holds the server. Python's garbage collector frees it. Here the
    close of the loop breaks the circle: the proactor cancels the
    accept future, and the callback lets go of the server when it runs
    and when it is freed with the queue of the loop, so the server is
    freed at the latest when the loop is closed or freed, also when it
    never runs again. }

{$IFDEF WINDOWS}

const
  { the constants of windows_utils.py and of the Windows headers }
  PIPE_ACCESS_INBOUND_ = 1;
  PIPE_ACCESS_DUPLEX_ = 3;
  PIPE_WAIT_ = 0;
  PIPE_TYPE_MESSAGE_ = $00000004;
  PIPE_READMODE_MESSAGE_ = $00000002;
  PIPE_UNLIMITED_INSTANCES_ = 255;
  NMPWAIT_WAIT_FOREVER_ = $FFFFFFFF;
  FILE_FLAG_FIRST_PIPE_INSTANCE_ = $00080000;
  FILE_FLAG_OVERLAPPED_ = $40000000;
  GENERIC_READ_ = $80000000;
  GENERIC_WRITE_ = $40000000;
  OPEN_EXISTING_ = 3;
  { the buffer of windows_utils.pipe }
  PIPE_BUFSIZE_ = 8192;
  { how much a read of a pipe transport takes at once }
  PIPE_READ_SIZE = 65536;
  { the read that watches the other end of a write pipe }
  PIPE_WATCH_SIZE = 16;

{ the Windows functions that the Overlapped unit does not give out;
  c_CloseHandle comes from net_proactor.inc }
function c_CreateNamedPipeW(Name: PWideChar; OpenMode, PipeMode,
  MaxInstances, OutBufferSize, InBufferSize, DefaultTimeOut: LongWord;
  SecurityAttributes: Pointer): THandle; stdcall;
  external 'kernel32.dll' name 'CreateNamedPipeW';
function c_CreateFileW(Name: PWideChar; Access, ShareMode: LongWord;
  SecurityAttributes: Pointer; CreationDisposition,
  FlagsAndAttributes: LongWord; TemplateFile: THandle): THandle;
  stdcall; external 'kernel32.dll' name 'CreateFileW';
function c_GetCurrentProcessId: LongWord; stdcall;
  external 'kernel32.dll' name 'GetCurrentProcessId';

var
  { the counter of the pipe names of AsyncWinPipe }
  PipeCounter: LongWord;

type
  { windows_utils.PipeHandle, behind an interface that frees itself }
  IPipeHandle = interface
    ['{6B0C2C1E-5D0B-4B53-9B35-1B5C5E4B8A04}']
    function Repr: string;
    { raises EPyValueError when closed }
    function Fileno: THandle;
    { gives the handle out, without closing it }
    function Detach: THandle;
    procedure Close;
    function GetHandle: THandle;
    property Handle: THandle read GetHandle;
  end;

  TPipeHandle = class(TInterfacedObject, IPipeHandle)
  private
    FHandle: THandle;         { 0 when closed }
    function GetHandle: THandle;
  public
    constructor Create(AHandle: THandle);
    destructor Destroy; override;
    function Repr: string;
    function Fileno: THandle;
    function Detach: THandle;
    procedure Close;
  end;

  { _ProactorBasePipeTransport }
  _ProactorBasePipeTransport = class(TFlowTransport)
  private
    FProactor: TIocpProactor;
    FSock: TPySocket;         { nil when this is a pipe or closed }
    { the socket object itself, until the transport is freed; GetSocket
      gives it, also when it is closed }
    FSockKeep: TPySocket;
    FPipe: THandle;           { 0 when this is a socket or closed }
    FSockName, FPeerName: TSockAddress;
    FServer: TNetServer;
    FServerKeep: IAsyncServer;
    FReadFut, FWriteFut: IAsyncFuture;
    FReadOp, FWriteOp: TProactorOp;
    FReadKeep, FWriteKeep: IInterface;
    FBuffer: RawByteString;
    FPendingWrite: SizeInt;
    { above 0: the connection is over; it also counts the writes since
      then }
    FConnLost: Integer;
    FClosing, FCalledConnectionLost, FEofWritten: Boolean;
    FEmptyWaiter: IAsyncFuture;
    { the reading machinery; the classes that read use it }
    FPaused: Boolean;
    FPendingData: RawByteString;
    FPendingDataLength: SizeInt;    { -1 when there is none }
    function OwnHandle: THandle;
    function OwnsSocket: Boolean;
    procedure AskNames(ASock: TPySocket; const APeerName: TSockAddress);
    procedure CallSoonMethod(Fn: TAsyncDoneCallback; const Name: string);
    procedure CallLostSoon(const Exc: IAsyncExc);
  protected
    { reading; the classes that can read call these methods }
    function ReadingActive: Boolean;
    procedure DoPauseReading;
    procedure DoResumeReading;
    procedure LoopReading(const Fut: IAsyncFuture);
    procedure DataReceived(const Data: RawByteString);
    procedure EofReceived;
    procedure FatalError(const Exc: IAsyncExc; const Message: string);
    procedure CallConnectionLost(const Exc: IAsyncExc);
    procedure ForceClose(const Exc: IAsyncExc); override;
    { the size that the repr shows as write_bufsize, -1 for none }
    function ReprBufferSize: Int64; virtual;
    function UsedFd: Integer; override;
    function StillOpen: Boolean; override;
    procedure WarnOpen; override;
    procedure Abandon; override;
  public
    constructor CreateBase(ALoop: TAsyncNetLoop;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      AServer: TNetServer);
    constructor CreateSock(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      const APeerName: TSockAddress; AServer: TNetServer);
    constructor CreatePipe(ALoop: TAsyncNetLoop; APipe: THandle;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    destructor Destroy; override;
    function Repr: string; override;
    procedure Close; override;
    function IsClosing: Boolean; override;
    function GetWriteBufferSize: Int64; override;
    function GetSocket: TPySocket; override;
    function GetSockName: TSockAddress; override;
    function GetPeerName: TSockAddress; override;
    function GetPipe: Integer; override;
  end;

  { _ProactorReadPipeTransport }
  _ProactorReadPipeTransport = class(_ProactorBasePipeTransport)
  public
    constructor CreateRead(ALoop: TAsyncNetLoop; APipe: THandle;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
  end;

  { _ProactorBaseWritePipeTransport }
  _ProactorBaseWritePipeTransport = class(_ProactorBasePipeTransport)
  private
    procedure LoopWriting(const Fut: IAsyncFuture);
    procedure DoLoopWriting(const Fut: IAsyncFuture;
      const Data: RawByteString; HasData: Boolean);
  public
    procedure Write(const Data: RawByteString); override;
    procedure WriteLines(const Data: array of RawByteString); override;
    procedure WriteEof; override;
    function CanWriteEof: Boolean; override;
    procedure Abort; override;
    function StartTlsCompatible: Boolean; override;
    { sendfile waits for these; TAsyncProactorLoop calls them }
    function MakeEmptyWaiter: IAsyncFuture;
    procedure ResetEmptyWaiter;
  end;

  { _ProactorWritePipeTransport }
  _ProactorWritePipeTransport = class(_ProactorBaseWritePipeTransport)
  private
    procedure PipeClosed(const Fut: IAsyncFuture);
  public
    constructor CreateWrite(ALoop: TAsyncNetLoop; APipe: THandle;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    { the read that watches the other end; MakePipeTransport calls it
      when it holds the transport }
    procedure StartWatch;
  end;

  { _ProactorDuplexPipeTransport }
  _ProactorDuplexPipeTransport = class(_ProactorBaseWritePipeTransport)
  public
    constructor CreateDuplex(ALoop: TAsyncNetLoop; APipe: THandle;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture);
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
    function CanWriteEof: Boolean; override;
    procedure WriteEof; override;
  end;

  { _ProactorSocketTransport }
  _ProactorSocketTransport = class(_ProactorBaseWritePipeTransport)
  public
    constructor CreateStream(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      const APeerName: TSockAddress; AServer: TNetServer);
    function IsReading: Boolean; override;
    procedure PauseReading; override;
    procedure ResumeReading; override;
    function CanWriteEof: Boolean; override;
    procedure WriteEof; override;
    function SendfileCompatible: TAsyncSendfileMode; override;
  end;

  { _ProactorDatagramTransport }
  _ProactorDatagramTransport = class(_ProactorBasePipeTransport)
  private
    FAddress: TSockAddress;
    FQueue: array of TDatagram;
    FBufferSize: Int64;
    procedure DatagramReading(const Fut: IAsyncFuture);
    procedure DatagramWriting(const Fut: IAsyncFuture);
  protected
    procedure DoSendTo(const Data: RawByteString;
      const Addr: TSockAddress); override;
    function ReprBufferSize: Int64; override;
    { Python's _force_close sets _buffer to None }
    procedure ForceClose(const Exc: IAsyncExc); override;
    procedure Abandon; override;
  public
    constructor CreateDatagram(ALoop: TAsyncNetLoop; ASock: TPySocket;
      const AProtocol: IAsyncProtocol; const Address: TSockAddress;
      const Waiter: IAsyncFuture);
    function GetWriteBufferSize: Int64; override;
    procedure Abort; override;
  end;

  { call_soon(self._call_connection_lost, exc) }
  TProactorLostCall = class(TAsyncCallable)
    Transport: _ProactorBasePipeTransport;
    Keep: IInterface;
    Exc: IAsyncExc;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  { call_soon(self._data_received, data, length) }
  TProactorDataCall = class(TAsyncCallable)
    Transport: _ProactorBasePipeTransport;
    Keep: IInterface;
    Data: RawByteString;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  { windows_events.PipeServer }
  TPipeServer = class(TInterfacedObject, IAsyncPipeServer)
  private
    FAddress: string;         { '' when closed }
    FFreeInstances: array of IPipeHandle;
    FPipe: IPipeHandle;
    FAcceptPipeFuture: IAsyncFuture;
    function Closed: Boolean;
    function ServerPipeHandle(First: Boolean): IPipeHandle;
    function GetUnconnectedPipe: IPipeHandle;
    procedure RemoveFreeInstance(const P: IPipeHandle);
  public
    constructor Create(const AAddress: string);
    destructor Destroy; override;
    procedure Close;
  end;

  { BaseProactorEventLoop._start_serving.<locals>.loop }
  TAcceptLoopCall = class(TAsyncCallable)
    Loop: TAsyncProactorLoop;
    Server: TNetServer;
    Keep: IAsyncServer;
    Sock: TPySocket;
    { the op of the running accept }
    Op: TProactorOp;
    OpKeep: IInterface;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  { ProactorEventLoop.start_serving_pipe.<locals>.loop_accept_pipe }
  TAcceptPipeCall = class(TAsyncCallable)
    Loop: TAsyncProactorLoop;
    Server: TPipeServer;
    Keep: IAsyncPipeServer;
    Factory: IAsyncFactory;
    { the pipe of the running accept }
    Pipe: IPipeHandle;
    Op: TProactorOp;
    OpKeep: IInterface;
    { lets go of the server when the accept ends without a new one }
    procedure LetGo(const Fut: IAsyncFuture);
    destructor Destroy; override;
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

{ ---- TPipeHandle ---- }

constructor TPipeHandle.Create(AHandle: THandle);
begin
  inherited Create;
  FHandle := AHandle;
end;

destructor TPipeHandle.Destroy;
begin
  { __del__ warns and closes, as Python does }
  if FHandle <> 0 then
  begin
    WarnUnclosed('unclosed ' + Repr);
    Close;
  end;
  inherited Destroy;
end;

function TPipeHandle.GetHandle: THandle;
begin
  Result := FHandle;
end;

function TPipeHandle.Repr: string;
begin
  if FHandle <> 0 then
    Result := '<PipeHandle handle=' + IntToStr(Int64(FHandle)) + '>'
  else
    Result := '<PipeHandle closed>';
end;

function TPipeHandle.Fileno: THandle;
begin
  if FHandle = 0 then
    raise EPyValueError.Create('I/O operation on closed pipe');
  Result := FHandle;
end;

function TPipeHandle.Detach: THandle;
begin
  Result := FHandle;
  FHandle := 0;
end;

procedure TPipeHandle.Close;
begin
  if FHandle <> 0 then
  begin
    c_CloseHandle(FHandle);
    FHandle := 0;
  end;
end;

{ ---- helpers ---- }

{ protocols._feed_data_to_buffered_proto }
procedure FeedDataToBufferedProto(const P: IAsyncProtocol;
  const Data: RawByteString);
var
  Buf: PByte;
  BufLen, DataLen, Offset: SizeInt;
begin
  DataLen := Length(Data);
  Offset := 0;
  while DataLen > 0 do
  begin
    Buf := P.GetBuffer(DataLen, BufLen);
    if BufLen = 0 then
      raise EPyRuntimeError.Create('get_buffer() returned an empty buffer');
    if BufLen >= DataLen then
    begin
      Move(Data[Offset + 1], Buf^, DataLen);
      P.BufferUpdated(DataLen);
      Exit;
    end;
    { the buffer is smaller: fill it and go on with the rest }
    Move(Data[Offset + 1], Buf^, BufLen);
    P.BufferUpdated(BufLen);
    Inc(Offset, BufLen);
    Dec(DataLen, BufLen);
  end;
end;

{ logger.warning(text, exc_info=True) }
procedure LogWarningExc(const Text: string; E: Exception);
begin
  Logging.LogGetLogger('asyncio').Warning(Text, [],
    Logging.LogKwExcInfo(Logging.LogExcInfo(Asyncio.AsyncExcName(E),
    E.Message)));
end;

{ the entry of the accept futures with this descriptor, -1 for none }
function AcceptFutureIndex(Loop: TAsyncProactorLoop; Fd: Integer):
  Integer;
var
  I: Integer;
begin
  for I := 0 to High(Loop.FAcceptFutures) do
    if Loop.FAcceptFutures[I].Fd = Fd then
      Exit(I);
  Result := -1;
end;

{ ---- _ProactorBasePipeTransport ---- }

constructor _ProactorBasePipeTransport.CreateBase(ALoop: TAsyncNetLoop;
  const AProtocol: IAsyncProtocol; const Waiter: IAsyncFuture;
  AServer: TNetServer);
begin
  inherited CreateFlow(ALoop);
  FProactor := ProactorOf(TAsyncProactorLoop(ALoop));
  FReadFut := nil;
  FWriteFut := nil;
  FReadOp := nil;
  FWriteOp := nil;
  FReadKeep := nil;
  FWriteKeep := nil;
  FBuffer := '';
  FPendingWrite := 0;
  FConnLost := 0;
  FClosing := False;
  FCalledConnectionLost := False;
  FEofWritten := False;
  FEmptyWaiter := nil;
  FPaused := True;
  FPendingData := '';
  FPendingDataLength := -1;
  SetProtocol(AProtocol);
  FServer := AServer;
  FServerKeep := AServer;
  { the server counts its connections }
  if FServer <> nil then
    FServer.Attach;
  { ConnectionMade first, then the one who waits }
  CallSoon(MadeCall(FProtocol, Self));
  if Waiter <> nil then
    CallSoon(WaiterCall(Waiter));
end;

constructor _ProactorBasePipeTransport.CreateSock(ALoop: TAsyncNetLoop;
  ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture; const APeerName: TSockAddress;
  AServer: TNetServer);
begin
  { the socket first: Destroy frees it when this fails }
  FSock := ASock;
  FSockKeep := ASock;
  FPipe := 0;
  AskNames(ASock, APeerName);
  CreateBase(ALoop, AProtocol, Waiter, AServer);
end;

constructor _ProactorBasePipeTransport.CreatePipe(ALoop: TAsyncNetLoop;
  APipe: THandle; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture);
begin
  { the handle first: Destroy closes it when this fails }
  FPipe := APipe;
  FSock := nil;
  FSockKeep := nil;
  FSockName := SocketX.NoAddr;
  FPeerName := SocketX.NoAddr;
  CreateBase(ALoop, AProtocol, Waiter, nil);
end;

procedure _ProactorBasePipeTransport.AskNames(ASock: TPySocket;
  const APeerName: TSockAddress);
begin
  { the names now, as they cannot be asked once the socket is closed }
  try
    FSockName := ASock.GetSockName;
  except
    on E: EPyOSError do
      FSockName := SocketX.NoAddr;
  end;
  FPeerName := APeerName;
  { the server knows the address from accept }
  if APeerName.Shape = asNone then
    try
      FPeerName := ASock.GetPeerName;
    except
      on E: EPyOSError do
        FPeerName := SocketX.NoAddr;
    end;
end;

function _ProactorBasePipeTransport.OwnHandle: THandle;
begin
  if FSock <> nil then
    Result := THandle(FSock.Fileno)
  else
    Result := FPipe;
end;

function _ProactorBasePipeTransport.OwnsSocket: Boolean;
begin
  Result := FSock <> nil;
end;

procedure _ProactorBasePipeTransport.CallSoonMethod(
  Fn: TAsyncDoneCallback; const Name: string);
begin
  if FLoop <> nil then
    FLoop.CallCallable(TAsyncMethodCallable.Create(Fn, Name, Self), nil);
end;

procedure _ProactorBasePipeTransport.CallLostSoon(const Exc: IAsyncExc);
var
  C: TProactorLostCall;
begin
  C := TProactorLostCall.Create;
  C.Transport := Self;
  C.Keep := Self;
  C.Exc := Exc;
  CallSoon(C);
end;

destructor _ProactorBasePipeTransport.Destroy;
begin
  { only when the connection was not ended before }
  if not FCalledConnectionLost and (FServer <> nil) then
    FServer.Detach;
  FSock := nil;
  FSockKeep.Free;
  if FPipe <> 0 then
    c_CloseHandle(FPipe);
  inherited Destroy;
end;

function _ProactorBasePipeTransport.Repr: string;
var
  N: Int64;
begin
  Result := '<' + ClassName;
  if (FSock = nil) and (FPipe = 0) then
    Result := Result + ' closed'
  else if FClosing then
    Result := Result + ' closing';
  if FSock <> nil then
    Result := Result + ' fd=' + IntToStr(FSock.Fileno)
  else if FPipe <> 0 then
    Result := Result + ' fd=' + IntToStr(Int64(FPipe));
  if FReadFut <> nil then
    Result := Result + ' read=' + FReadFut.Repr;
  if FWriteFut <> nil then
    Result := Result + ' write=' + FWriteFut.Repr;
  N := ReprBufferSize;
  if N >= 0 then
    Result := Result + ' write_bufsize=' + IntToStr(N);
  if FEofWritten then
    Result := Result + ' EOF written';
  Result := Result + '>';
end;

function _ProactorBasePipeTransport.ReprBufferSize: Int64;
begin
  if FBuffer = '' then
    Result := -1
  else
    Result := Length(FBuffer);
end;

function _ProactorBasePipeTransport.UsedFd: Integer;
begin
  { Python does not check descriptors in this loop }
  Result := -1;
end;

function _ProactorBasePipeTransport.StillOpen: Boolean;
begin
  Result := (FSock <> nil) or (FPipe <> 0);
end;

{ __del__ of the transport. Python collects the socket or the PipeHandle
  inside it before the transport itself: a socket is closed first, so
  that the repr shows fd=-1, and a PipeHandle warns of itself and
  closes, after which the repr of the transport raises on the closed
  handle. So a pipe gives the warning of the PipeHandle, and the
  transport gives none of its own. }
procedure _ProactorBasePipeTransport.WarnOpen;
begin
  if FSock <> nil then
  begin
    FSock.Close;
    WarnUnclosed('unclosed transport ' + Repr);
  end
  else if FPipe <> 0 then
  begin
    WarnUnclosed('unclosed <PipeHandle handle=' +
      IntToStr(Int64(FPipe)) + '>');
    c_CloseHandle(FPipe);
    FPipe := 0;
  end;
end;

procedure _ProactorBasePipeTransport.Abandon;
begin
  { the loop is gone: no message to the protocol. A late Write must not
    touch the proactor, so the transport counts as closed and lost, as
    _SelectorTransport.Abandon does. The socket object stays in
    FSockKeep until the transport is freed }
  FClosing := True;
  FCalledConnectionLost := True;
  Inc(FConnLost);
  FReadFut := nil;
  FWriteFut := nil;
  FReadOp := nil;
  FReadKeep := nil;
  FWriteOp := nil;
  FWriteKeep := nil;
  FEmptyWaiter := nil;
  FBuffer := '';
  if FSock <> nil then
  begin
    FSock.Close;
    FSock := nil;
  end;
  if FPipe <> 0 then
  begin
    c_CloseHandle(FPipe);
    FPipe := 0;
  end;
  FServer := nil;
  FServerKeep := nil;
  FProactor := nil;
  inherited Abandon;
end;

procedure _ProactorBasePipeTransport.Close;
begin
  if FClosing then
    Exit;
  FClosing := True;
  Inc(FConnLost);
  { otherwise the end comes after the last byte }
  if (FBuffer = '') and (FWriteFut = nil) then
    CallLostSoon(nil);
  if FReadFut <> nil then
  begin
    FReadFut.Cancel;
    FReadFut := nil;
    { the op stays in FReadKeep, because a callback of the future may
      still be waiting in the queue }
  end;
end;

function _ProactorBasePipeTransport.IsClosing: Boolean;
begin
  Result := FClosing;
end;

procedure _ProactorBasePipeTransport.FatalError(const Exc: IAsyncExc;
  const Message: string);
begin
  try
    { an error of the system only means that the connection broke }
    if not (Exc.Exc is EPyOSError) then
      ReportError(Message, Exc)
    else if (FLoop <> nil) and FLoop.Debug then
      LogDebugExc(Repr + ': ' + Message, Exc);
  finally
    ForceClose(Exc);
  end;
end;

procedure _ProactorBasePipeTransport.ForceClose(const Exc: IAsyncExc);
begin
  if (FEmptyWaiter <> nil) and not FEmptyWaiter.Done then
    if Exc = nil then
      FEmptyWaiter.SetResult(Json.JsonNull)
    else
      FEmptyWaiter.SetExc(Exc);
  if FClosing and FCalledConnectionLost then
    Exit;
  FClosing := True;
  Inc(FConnLost);
  if FWriteFut <> nil then
  begin
    FWriteFut.Cancel;
    FWriteFut := nil;
    FWriteOp := nil;
    FWriteKeep := nil;
  end;
  if FReadFut <> nil then
  begin
    FReadFut.Cancel;
    FReadFut := nil;
    { the op stays in FReadKeep, as in Close }
  end;
  FPendingWrite := 0;
  FBuffer := '';
  CallLostSoon(Exc);
end;

procedure _ProactorBasePipeTransport.CallConnectionLost(
  const Exc: IAsyncExc);
var
  P: IAsyncProtocol;
begin
  if FCalledConnectionLost then
    Exit;
  { the field is cleared below }
  P := FProtocol;
  try
    if P <> nil then
      P.ConnectionLost(Exc);
  { closed in any case, even when the protocol raised an exception }
  finally
    { a shutdown first, so that a pending overlapped read on the other
      end does not fail with ERROR_NETNAME_DELETED }
    if FSock <> nil then
    begin
      if FSock.Fileno <> -1 then
        FSock.Shutdown(SHUT_RDWR);
      FSock.Close;
      FSock := nil;
    end;
    if FPipe <> 0 then
    begin
      c_CloseHandle(FPipe);
      FPipe := 0;
    end;
    { a server that is closed may be waiting for the last connection }
    if FServer <> nil then
    begin
      FServer.Detach;
      FServer := nil;
      FServerKeep := nil;
    end;
    FCalledConnectionLost := True;
    if FLoop <> nil then
    begin
      FLoop.FTransports.Remove(Self);
      FLoop := nil;
    end;
  end;
end;

function _ProactorBasePipeTransport.GetWriteBufferSize: Int64;
begin
  Result := FPendingWrite;
  if FBuffer <> '' then
    Result := Result + Length(FBuffer);
end;

function _ProactorBasePipeTransport.GetSocket: TPySocket;
begin
  { the object, also when the socket is closed }
  Result := FSockKeep;
end;

function _ProactorBasePipeTransport.GetSockName: TSockAddress;
begin
  Result := FSockName;
end;

function _ProactorBasePipeTransport.GetPeerName: TSockAddress;
begin
  Result := FPeerName;
end;

function _ProactorBasePipeTransport.GetPipe: Integer;
begin
  if FPipe <> 0 then
    Result := Integer(FPipe)
  else
    Result := -1;
end;

{ ---- the reading machinery ---- }

function _ProactorBasePipeTransport.ReadingActive: Boolean;
begin
  Result := not FPaused and not FClosing;
end;

procedure _ProactorBasePipeTransport.DoPauseReading;
begin
  if FClosing or FPaused then
    Exit;
  FPaused := True;
  { bpo-33694: the read future is not cancelled, because cancelling an
    overlapped read can lose data }
  if (FLoop <> nil) and FLoop.Debug then
    LogDebug(Repr + ' pauses reading');
end;

procedure _ProactorBasePipeTransport.DoResumeReading;
var
  D: RawByteString;
  HasData: Boolean;
  C: TProactorDataCall;
begin
  if FClosing or not FPaused then
    Exit;
  FPaused := False;
  if FReadFut = nil then
    CallSoonMethod(@LoopReading,
      '_ProactorReadPipeTransport._loop_reading');
  D := FPendingData;
  HasData := FPendingDataLength > -1;
  FPendingData := '';
  FPendingDataLength := -1;
  if HasData then
  begin
    { the protocol hears of the data after the read is scheduled,
      because it may pause reading again }
    C := TProactorDataCall.Create;
    C.Transport := Self;
    C.Keep := Self;
    C.Data := D;
    CallSoon(C);
  end;
  if (FLoop <> nil) and FLoop.Debug then
    LogDebug(Repr + ' resumes reading');
end;

procedure _ProactorBasePipeTransport.EofReceived;
var
  P: IAsyncProtocol;
  KeepOpen: Boolean;
begin
  if (FLoop <> nil) and FLoop.Debug then
    LogDebug(Repr + ' received EOF');
  P := FProtocol;
  if P = nil then
    Exit;
  try
    { the protocol says whether it still wants to write }
    KeepOpen := P.EofReceived;
  except
    on E: Exception do
    begin
      if Asyncio.AsyncIsBaseError(E) then
        raise;
      FatalError(Asyncio.AsyncCaptureExc,
        'Fatal error: protocol.eof_received() call failed.');
      Exit;
    end;
  end;
  if not KeepOpen then
    Close;
end;

procedure _ProactorBasePipeTransport.DataReceived(
  const Data: RawByteString);
var
  P: IAsyncProtocol;
  Len: SizeInt;
begin
  Len := Length(Data);
  if FPaused then
  begin
    { no protocol method while reading is paused; resume_reading
      delivers the data }
    FPendingData := Data;
    FPendingDataLength := Len;
    Exit;
  end;
  if Len = 0 then
  begin
    EofReceived;
    Exit;
  end;
  P := FProtocol;
  if P = nil then
    Exit;
  if P.Buffered then
    try
      FeedDataToBufferedProto(P, Data);
    except
      on E: Exception do
      begin
        if Asyncio.AsyncIsBaseError(E) then
          raise;
        FatalError(Asyncio.AsyncCaptureExc,
          'Fatal error: protocol.buffer_updated() call failed.');
        Exit;
      end;
    end
  else
    { an error of the protocol is not caught here, as in Python }
    P.DataReceived(Data);
end;

procedure _ProactorBasePipeTransport.LoopReading(const Fut: IAsyncFuture);
var
  Data: RawByteString;
  Len: SizeInt;

  procedure Body;
  var
    F: IAsyncFuture;
    Op: TProactorOp;
    Keep: IInterface;
  begin
    if Fut <> nil then
    begin
      { assert FReadFut = Fut or (FReadFut = nil and FClosing) }
      FReadFut := nil;
      if Fut.Done then
      begin
        { may raise; the op is still held by FReadKeep }
        Fut.GetResult;
        if FReadOp = nil then
          raise EPyAssertionError.Create('');
        Data := FReadOp.Data;
        Len := Length(Data);
        FReadOp := nil;
        FReadKeep := nil;
        if Len = 0 then
          { end of file: no new read, but the finally below still
            tells the protocol }
          Exit;
      end
      else
        { the future is replaced by the next read }
        Fut.Cancel;
    end;
    if FClosing then
      { close was called: any read data is ignored }
      Exit;
    if not FPaused then
    begin
      { a new read; there is no recv_into, so the data goes into the
        string of the op }
      F := FProactor.Recv(OwnHandle, OwnsSocket, PIPE_READ_SIZE, Op,
        Keep);
      FReadFut := F;
      FReadOp := Op;
      FReadKeep := Keep;
      F.AddCallable(TAsyncMethodCallable.Create(@LoopReading,
        '_ProactorReadPipeTransport._loop_reading', Self));
    end;
  end;

begin
  Len := -1;
  Data := '';
  try
    try
      Body;
    except
      on E: EPyConnectionAbortedError do
      begin
        if not FClosing then
          FatalError(Asyncio.AsyncCaptureExc,
            'Fatal read error on pipe transport')
        else if (FLoop <> nil) and FLoop.Debug then
          LogDebugExc('Read error on pipe transport while closing',
            Asyncio.AsyncCaptureExc);
      end;
      on E: EPyConnectionResetError do
        ForceClose(Asyncio.AsyncCaptureExc);
      on E: EPyOSError do
        FatalError(Asyncio.AsyncCaptureExc,
          'Fatal read error on pipe transport');
      on E: EAsyncCancelledError do
        if not FClosing then
          raise;
    end;
  finally
    if Len > -1 then
      DataReceived(Data);
  end;
end;

{ ---- _ProactorReadPipeTransport ---- }

constructor _ProactorReadPipeTransport.CreateRead(ALoop: TAsyncNetLoop;
  APipe: THandle; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture);
begin
  CreatePipe(ALoop, APipe, AProtocol, Waiter);
  { the first read is scheduled, as Python schedules _loop_reading }
  CallSoonMethod(@LoopReading,
    '_ProactorReadPipeTransport._loop_reading');
  FPaused := False;
end;

function _ProactorReadPipeTransport.IsReading: Boolean;
begin
  Result := ReadingActive;
end;

procedure _ProactorReadPipeTransport.PauseReading;
begin
  DoPauseReading;
end;

procedure _ProactorReadPipeTransport.ResumeReading;
begin
  DoResumeReading;
end;

{ ---- _ProactorBaseWritePipeTransport ---- }

procedure _ProactorBaseWritePipeTransport.Write(const Data: RawByteString);
begin
  if FEofWritten then
    raise EPyRuntimeError.Create('write_eof() already called');
  if FEmptyWaiter <> nil then
    raise EPyRuntimeError.Create('unable to write; sendfile is in ' +
      'progress');
  if Data = '' then
    Exit;
  { what is written to a dead connection is dropped }
  if FConnLost > 0 then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('socket.send() raised exception.');
    Inc(FConnLost);
    Exit;
  end;
  if FWriteFut = nil then
    { IDLE -> WRITING; Python calls _loop_writing(data=...) at once }
    DoLoopWriting(nil, Data, True)
  else if FBuffer = '' then
  begin
    { WRITING -> BACKED UP }
    FBuffer := Data;
    MaybePauseProtocol;
  end
  else
  begin
    { BACKED UP }
    FBuffer := FBuffer + Data;
    MaybePauseProtocol;
  end;
end;

{ transports.WriteTransport.writelines: one string, one write }
procedure _ProactorBaseWritePipeTransport.WriteLines(
  const Data: array of RawByteString);
var
  All: RawByteString;
  I: Integer;
begin
  All := '';
  for I := 0 to High(Data) do
    All := All + Data[I];
  Write(All);
end;

procedure _ProactorBaseWritePipeTransport.LoopWriting(
  const Fut: IAsyncFuture);
begin
  DoLoopWriting(Fut, '', False);
end;

procedure _ProactorBaseWritePipeTransport.DoLoopWriting(
  const Fut: IAsyncFuture; const Data: RawByteString; HasData: Boolean);
var
  D: RawByteString;
  F: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  try
    if (Fut <> nil) and (FWriteFut = nil) and FClosing then
      { most likely ForceClose was called, which cleared the field }
      Exit;
    { assert Fut = FWriteFut }
    FWriteFut := nil;
    FWriteOp := nil;
    FWriteKeep := nil;
    FPendingWrite := 0;
    if Fut <> nil then
      { may raise }
      Fut.GetResult;
    if HasData then
      D := Data
    else
    begin
      D := FBuffer;
      FBuffer := '';
    end;
    if D = '' then
    begin
      if FClosing then
        CallLostSoon(nil);
      if FEofWritten and (FSock <> nil) then
        FSock.Shutdown(SHUT_WR);
      { last, because the protocol may add more data }
      MaybeResumeProtocol;
    end
    else
    begin
      F := FProactor.Send(OwnHandle, OwnsSocket, D, Op, Keep);
      FWriteFut := F;
      FWriteOp := Op;
      FWriteKeep := Keep;
      if not F.Done then
      begin
        FPendingWrite := Length(D);
        F.AddCallable(TAsyncMethodCallable.Create(@LoopWriting,
          '_ProactorBaseWritePipeTransport._loop_writing', Self));
        MaybePauseProtocol;
      end
      else
        F.AddCallable(TAsyncMethodCallable.Create(@LoopWriting,
          '_ProactorBaseWritePipeTransport._loop_writing', Self));
    end;
    if (FEmptyWaiter <> nil) and (FWriteFut = nil) then
      FEmptyWaiter.SetResult(Json.JsonNull);
  except
    on E: EPyConnectionResetError do
      ForceClose(Asyncio.AsyncCaptureExc);
    on E: EPyOSError do
      FatalError(Asyncio.AsyncCaptureExc,
        'Fatal write error on pipe transport');
  end;
end;

function _ProactorBaseWritePipeTransport.CanWriteEof: Boolean;
begin
  Result := True;
end;

procedure _ProactorBaseWritePipeTransport.WriteEof;
begin
  Close;
end;

procedure _ProactorBaseWritePipeTransport.Abort;
begin
  ForceClose(nil);
end;

function _ProactorBaseWritePipeTransport.StartTlsCompatible: Boolean;
begin
  Result := True;
end;

function _ProactorBaseWritePipeTransport.MakeEmptyWaiter: IAsyncFuture;
begin
  if FEmptyWaiter <> nil then
    raise EPyRuntimeError.Create('Empty waiter is already set');
  FEmptyWaiter := FLoop.CreateFuture;
  { nothing is waiting, so sendfile can start at once }
  if FWriteFut = nil then
    FEmptyWaiter.SetResult(Json.JsonNull);
  Result := FEmptyWaiter;
end;

procedure _ProactorBaseWritePipeTransport.ResetEmptyWaiter;
begin
  FEmptyWaiter := nil;
end;

{ ---- _ProactorWritePipeTransport ---- }

constructor _ProactorWritePipeTransport.CreateWrite(ALoop: TAsyncNetLoop;
  APipe: THandle; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture);
begin
  CreatePipe(ALoop, APipe, AProtocol, Waiter);
  { the read that watches the other end is started by StartWatch, not
    here: this constructor has scheduled ConnectionMade already, and
    a failed constructor frees the object }
end;

procedure _ProactorWritePipeTransport.StartWatch;
var
  F: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  { a read of 16 bytes; when it ends, the other end is gone }
  F := FProactor.Recv(FPipe, False, PIPE_WATCH_SIZE, Op, Keep);
  FReadFut := F;
  FReadOp := Op;
  FReadKeep := Keep;
  F.AddCallable(TAsyncMethodCallable.Create(@PipeClosed,
    '_ProactorWritePipeTransport._pipe_closed', Self));
end;

procedure _ProactorWritePipeTransport.PipeClosed(const Fut: IAsyncFuture);
begin
  if Fut.Cancelled then
    { the transport was closed }
    Exit;
  { the read brings no data, as Python asserts }
  Fut.GetResult;
  if (FReadOp <> nil) and (FReadOp.Data <> '') then
    raise EPyAssertionError.Create('');
  if FClosing then
    Exit;
  FReadFut := nil;
  FReadOp := nil;
  FReadKeep := nil;
  if FWriteFut <> nil then
    ForceClose(TAsyncExc.Create(EPyBrokenPipeError.Create('')))
  else
    Close;
end;

{ ---- _ProactorDuplexPipeTransport ---- }

constructor _ProactorDuplexPipeTransport.CreateDuplex(
  ALoop: TAsyncNetLoop; APipe: THandle; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture);
begin
  CreatePipe(ALoop, APipe, AProtocol, Waiter);
  CallSoonMethod(@LoopReading,
    '_ProactorReadPipeTransport._loop_reading');
  FPaused := False;
end;

function _ProactorDuplexPipeTransport.IsReading: Boolean;
begin
  Result := ReadingActive;
end;

procedure _ProactorDuplexPipeTransport.PauseReading;
begin
  DoPauseReading;
end;

procedure _ProactorDuplexPipeTransport.ResumeReading;
begin
  DoResumeReading;
end;

function _ProactorDuplexPipeTransport.CanWriteEof: Boolean;
begin
  Result := False;
end;

procedure _ProactorDuplexPipeTransport.WriteEof;
begin
  NotImplemented;
end;

{ ---- _ProactorSocketTransport ---- }

constructor _ProactorSocketTransport.CreateStream(ALoop: TAsyncNetLoop;
  ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const Waiter: IAsyncFuture; const APeerName: TSockAddress;
  AServer: TNetServer);
begin
  CreateSock(ALoop, ASock, AProtocol, Waiter, APeerName, AServer);
  CallSoonMethod(@LoopReading,
    '_ProactorReadPipeTransport._loop_reading');
  FPaused := False;
  { send small pieces at once }
  SetNoDelay(ASock);
end;

function _ProactorSocketTransport.IsReading: Boolean;
begin
  Result := ReadingActive;
end;

procedure _ProactorSocketTransport.PauseReading;
begin
  DoPauseReading;
end;

procedure _ProactorSocketTransport.ResumeReading;
begin
  DoResumeReading;
end;

function _ProactorSocketTransport.CanWriteEof: Boolean;
begin
  Result := True;
end;

procedure _ProactorSocketTransport.WriteEof;
begin
  if FClosing or FEofWritten then
    Exit;
  FEofWritten := True;
  { otherwise DoLoopWriting does it after the last byte }
  if (FWriteFut = nil) and (FSock <> nil) then
    FSock.Shutdown(SHUT_WR);
end;

function _ProactorSocketTransport.SendfileCompatible: TAsyncSendfileMode;
begin
  { the system can send a file to a plain socket by itself }
  Result := smTryNative;
end;

{ ---- _ProactorDatagramTransport ---- }

constructor _ProactorDatagramTransport.CreateDatagram(
  ALoop: TAsyncNetLoop; ASock: TPySocket; const AProtocol: IAsyncProtocol;
  const Address: TSockAddress; const Waiter: IAsyncFuture);
begin
  FSock := ASock;
  FSockKeep := ASock;
  FPipe := 0;
  FAddress := Address;
  FBufferSize := 0;
  AskNames(ASock, SocketX.NoAddr);
  CreateBase(ALoop, AProtocol, Waiter, nil);
  { the datagrams wait in FQueue, not in FBuffer }
  CallSoonMethod(@DatagramReading,
    '_ProactorDatagramTransport._loop_reading');
end;

function _ProactorDatagramTransport.GetWriteBufferSize: Int64;
begin
  Result := FBufferSize;
end;

function _ProactorDatagramTransport.ReprBufferSize: Int64;
begin
  { len() of the deque of Python counts the datagrams }
  if FQueue = nil then
    Result := -1
  else
    Result := Length(FQueue);
end;

{ _force_close sets _buffer to None in Python; the queue of datagrams is
  the buffer here, so it is emptied and the repr shows no write_bufsize
  after Abort }
procedure _ProactorDatagramTransport.ForceClose(const Exc: IAsyncExc);
begin
  FQueue := nil;
  FBufferSize := 0;
  inherited ForceClose(Exc);
end;

procedure _ProactorDatagramTransport.Abandon;
begin
  FQueue := nil;
  FBufferSize := 0;
  inherited Abandon;
end;

procedure _ProactorDatagramTransport.Abort;
begin
  ForceClose(nil);
end;

procedure _ProactorDatagramTransport.DoSendTo(const Data: RawByteString;
  const Addr: TSockAddress);
var
  D: TDatagram;
begin
  if Data = '' then
    Exit;
  { a fixed address was given when the endpoint was made }
  if (FAddress.Shape <> asNone) and (Addr.Shape <> asNone) and
    not SocketX.SameAddr(Addr, FAddress) then
    raise EPyValueError.Create('Invalid address: must be None or ' +
      SocketX.AddrRepr(FAddress));
  if (FConnLost > 0) and (FAddress.Shape <> asNone) then
  begin
    if FConnLost >= LOG_THRESHOLD_FOR_CONNLOST_WRITES then
      LogWarning('socket.sendto() raised exception.');
    Inc(FConnLost);
    Exit;
  end;
  D.Data := Data;
  D.Addr := Addr;
  SetLength(FQueue, Length(FQueue) + 1);
  FQueue[High(FQueue)] := D;
  Inc(FBufferSize, Length(Data));
  if FWriteFut = nil then
    { no write is running: kick one off }
    DatagramWriting(nil);
  MaybePauseProtocol;
end;

procedure _ProactorDatagramTransport.DatagramWriting(
  const Fut: IAsyncFuture);
var
  D: TDatagram;
  F: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  try
    if FConnLost > 0 then
      Exit;
    { assert Fut = FWriteFut }
    FWriteFut := nil;
    FWriteOp := nil;
    FWriteKeep := nil;
    if Fut <> nil then
      { may raise }
      Fut.GetResult;
    if (FQueue = nil) or
      ((FConnLost > 0) and (FAddress.Shape <> asNone)) then
    begin
      { the connection has been closed }
      if FClosing then
        CallLostSoon(nil);
      Exit;
    end;
    { the oldest datagram first }
    D := FQueue[0];
    Delete(FQueue, 0, 1);
    Dec(FBufferSize, Length(D.Data));
    if FAddress.Shape <> asNone then
      F := FProactor.Send(OwnHandle, True, D.Data, Op, Keep)
    else
      F := FProactor.SendTo(FSock, D.Data, D.Addr, Op, Keep);
    FWriteFut := F;
    FWriteOp := Op;
    FWriteKeep := Keep;
  except
    on E: EPyOSError do
    begin
      { for datagrams an error does not end anything }
      if FProtocol <> nil then
        FProtocol.ErrorReceived(Asyncio.AsyncCaptureExc);
      Exit;
    end;
    on E: EAsyncCancelledError do
      { BaseException in Python: it is not caught here }
      raise;
    on E: Exception do
    begin
      if Asyncio.AsyncIsBaseError(E) then
        raise;
      FatalError(Asyncio.AsyncCaptureExc,
        'Fatal write error on datagram transport');
      Exit;
    end;
  end;
  { no exception: the next round }
  FWriteFut.AddCallable(TAsyncMethodCallable.Create(@DatagramWriting,
    '_ProactorDatagramTransport._loop_writing', Self));
  MaybeResumeProtocol;
end;

procedure _ProactorDatagramTransport.DatagramReading(
  const Fut: IAsyncFuture);
var
  Data: RawByteString;
  Addr: TSockAddress;
  HasData: Boolean;

  procedure Body;
  var
    F: IAsyncFuture;
    Op: TProactorOp;
    Keep: IInterface;
  begin
    if FConnLost > 0 then
      Exit;
    { assert FReadFut = Fut or (FReadFut = nil and FClosing) }
    FReadFut := nil;
    if Fut <> nil then
    begin
      { may raise }
      Fut.GetResult;
      if FClosing then
        { close was called: the data is ignored }
        Exit;
      if FReadOp = nil then
        raise EPyAssertionError.Create('');
      Data := FReadOp.Data;
      if FAddress.Shape <> asNone then
        Addr := FAddress
      else
        Addr := FReadOp.Addr;
      FReadOp := nil;
      FReadKeep := nil;
      { an empty datagram is not delivered, as in Python }
      HasData := Data <> '';
    end;
    if FConnLost > 0 then
      Exit;
    if FAddress.Shape <> asNone then
      F := FProactor.Recv(OwnHandle, True, MAX_READ, Op, Keep)
    else
      F := FProactor.RecvFrom(FSock, MAX_READ, Op, Keep);
    FReadFut := F;
    FReadOp := Op;
    FReadKeep := Keep;
    F.AddCallable(TAsyncMethodCallable.Create(@DatagramReading,
      '_ProactorDatagramTransport._loop_reading', Self));
  end;

begin
  Data := '';
  Addr := SocketX.NoAddr;
  HasData := False;
  try
    try
      Body;
    except
      on E: EPyOSError do
        if FProtocol <> nil then
          FProtocol.ErrorReceived(Asyncio.AsyncCaptureExc);
      on E: EAsyncCancelledError do
        if not FClosing then
          raise;
    end;
  finally
    if HasData and (FProtocol <> nil) then
      FProtocol.DatagramReceived(Data, Addr);
  end;
end;

{ ---- TProactorLostCall and TProactorDataCall ---- }

procedure TProactorLostCall.Invoke(const Fut: IAsyncFuture);
begin
  Transport.CallConnectionLost(Exc);
end;

function TProactorLostCall.Describe: string;
begin
  Result := '_ProactorBasePipeTransport._call_connection_lost(';
  if Exc = nil then
    Result := Result + 'None)'
  else
    Result := Result + Asyncio.AsyncExcRepr(Exc.Exc) + ')';
end;

procedure TProactorDataCall.Invoke(const Fut: IAsyncFuture);
begin
  Transport.DataReceived(Data);
end;

function TProactorDataCall.Describe: string;
begin
  Result := '_ProactorReadPipeTransport._data_received()';
end;

{ ---- TPipeServer ---- }

constructor TPipeServer.Create(const AAddress: string);
begin
  inherited Create;
  FAddress := AAddress;
  FPipe := nil;
  FAcceptPipeFuture := nil;
  { the first instance of the pipe }
  FPipe := ServerPipeHandle(True);
end;

destructor TPipeServer.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TPipeServer.Closed: Boolean;
begin
  Result := FAddress = '';
end;

function TPipeServer.ServerPipeHandle(First: Boolean): IPipeHandle;
var
  Flags: LongWord;
  H: THandle;
  P: IPipeHandle;
begin
  if Closed then
    Exit(nil);
  Flags := PIPE_ACCESS_DUPLEX_ or FILE_FLAG_OVERLAPPED_;
  if First then
    Flags := Flags or FILE_FLAG_FIRST_PIPE_INSTANCE_;
  H := c_CreateNamedPipeW(PWideChar(UTF8Decode(FAddress)), Flags,
    PIPE_TYPE_MESSAGE_ or PIPE_READMODE_MESSAGE_ or PIPE_WAIT_,
    PIPE_UNLIMITED_INSTANCES_, PIPE_BUFSIZE_, PIPE_BUFSIZE_,
    NMPWAIT_WAIT_FOREVER_, nil);
  if H = INVALID_HANDLE_VALUE_ then
    raise PyErrors.PyLastOSError;
  P := TPipeHandle.Create(H);
  { the unconnected pipes are kept until they are accepted or the
    server is closed }
  SetLength(FFreeInstances, Length(FFreeInstances) + 1);
  FFreeInstances[High(FFreeInstances)] := P;
  Result := P;
end;

function TPipeServer.GetUnconnectedPipe: IPipeHandle;
var
  Tmp: IPipeHandle;
begin
  { a new instance takes the place of the previous one, so that there
    is always one pipe handle for the address }
  Tmp := FPipe;
  FPipe := ServerPipeHandle(False);
  Result := Tmp;
end;

procedure TPipeServer.RemoveFreeInstance(const P: IPipeHandle);
var
  I: Integer;
begin
  for I := 0 to High(FFreeInstances) do
    if FFreeInstances[I] = P then
    begin
      { swap with the last and shorten }
      FFreeInstances[I] := FFreeInstances[High(FFreeInstances)];
      SetLength(FFreeInstances, High(FFreeInstances));
      Exit;
    end;
end;

procedure TPipeServer.Close;
var
  I: Integer;
begin
  if FAcceptPipeFuture <> nil then
  begin
    FAcceptPipeFuture.Cancel;
    FAcceptPipeFuture := nil;
  end;
  if FAddress <> '' then
  begin
    { the instances that no client connected to }
    for I := 0 to High(FFreeInstances) do
      FFreeInstances[I].Close;
    FFreeInstances := nil;
    FPipe := nil;
    FAddress := '';
  end;
end;

{ ---- TAcceptLoopCall ---- }

procedure TAcceptLoopCall.Invoke(const Fut: IAsyncFuture);
var
  Conn, C: TPySocket;
  Addr: TSockAddress;
  Protocol, Wrapped: IAsyncProtocol;
  Raw: IAsyncTransport;
  Ssl_: SSLProtocol;
  F: IAsyncFuture;
  NewOp: TProactorOp;
  NewKeep: IInterface;
  Context: TAsyncErrorContext;
  I: Integer;
begin
  try
    if Fut <> nil then
    begin
      { may raise }
      Fut.GetResult;
      Conn := Op.Conn;
      Addr := Op.Addr;
      { the transport owns the socket from here on }
      Op.Conn := nil;
      try
        if Loop.Debug then
          LogDebug(Server.Repr + ' got a new connection from ' +
            SocketX.AddrRepr(Addr) + ': ' + Conn.Repr);
        { a new protocol for each connection }
        Protocol := Server.FFactory.Make;
        if Server.FOpt.Ssl <> nil then
        begin
          Ssl_ := SSLProtocol.CreateSsl(Loop, Protocol, Server.FOpt.Ssl,
            nil, True, '', True, Server.FOpt.SslHandshakeTimeout,
            Server.FOpt.SslShutdownTimeout);
          Wrapped := Ssl_;
          C := Conn;
          Conn := nil;
          Raw := Loop.MakeSocketTransport(C, Wrapped, nil, Addr, Server);
          Raw := nil;
        end
        else
        begin
          C := Conn;
          Conn := nil;
          Raw := Loop.MakeSocketTransport(C, Protocol, nil, Addr, Server);
          Raw := nil;
        end;
      finally
        { when the making failed, the socket is still here }
        Conn.Free;
      end;
    end;
    if Loop.IsClosed then
      Exit;
    F := ProactorOf(Loop).Accept(Sock, NewOp, NewKeep);
    Op := NewOp;
    OpKeep := NewKeep;
  except
    on E: EPyOSError do
    begin
      if Sock.Fileno <> -1 then
      begin
        Context := Asyncio.AsyncErrorContext('Accept failed on a socket',
          E);
        Asyncio.AsyncAddText(Context, 'socket', AsyncSocketRepr(Sock));
        Loop.CallExceptionHandler(Context);
        Sock.Close;
      end
      else if Loop.Debug then
        LogDebugExc('Accept failed on socket ' + Sock.Repr,
          Asyncio.AsyncCaptureExc);
      Exit;
    end;
    on E: EAsyncCancelledError do
    begin
      Sock.Close;
      Exit;
    end;
  end;
  { no exception: the new accept takes the place of the old future,
    as the dict of Python has one future per descriptor }
  I := AcceptFutureIndex(Loop, Sock.Fileno);
  if I < 0 then
  begin
    I := Length(Loop.FAcceptFutures);
    SetLength(Loop.FAcceptFutures, I + 1);
    Loop.FAcceptFutures[I].Fd := Sock.Fileno;
  end;
  Loop.FAcceptFutures[I].Fut := F;
  F.AddCallable(Self);
end;

function TAcceptLoopCall.Describe: string;
begin
  Result := 'BaseProactorEventLoop._start_serving.<locals>.loop()';
end;

{ ---- TAcceptPipeCall ---- }

{ the accept has ended without a new one: let go of the server, so that
  the circle server -> accept future -> callback -> server is broken.
  With Fut = nil (from the destructor) the field of the server is
  cleared in any case: no future holds the callback any more then. }
procedure TAcceptPipeCall.LetGo(const Fut: IAsyncFuture);
begin
  if Server <> nil then
  begin
    if (Fut = nil) or (Server.FAcceptPipeFuture = Fut) then
      Server.FAcceptPipeFuture := nil;
    Server := nil;
  end;
  Pipe := nil;
  Op := nil;
  OpKeep := nil;
  Factory := nil;
  Keep := nil;
  Loop := nil;
end;

{ freed without running, as when the queue of the loop is cleared at its
  close: let go all the same, so that the server is freed with the loop
  at the latest }
destructor TAcceptPipeCall.Destroy;
begin
  LetGo(nil);
  inherited Destroy;
end;

procedure TAcceptPipeCall.Invoke(const Fut: IAsyncFuture);
var
  P: IPipeHandle;
  Protocol: IAsyncProtocol;
  Transport: IAsyncTransport;
  F: IAsyncFuture;
  NewOp: TProactorOp;
  NewKeep: IInterface;
  Context: TAsyncErrorContext;
  Text: string;
begin
  P := nil;
  try
    if Fut <> nil then
    begin
      { may raise }
      Fut.GetResult;
      P := Pipe;
      Pipe := nil;
      { the accepted pipe is not one of the free instances any more }
      Server.RemoveFreeInstance(P);
      if Server.Closed then
      begin
        { a client connected before the server was closed: drop it }
        P.Close;
        LetGo(Fut);
        Exit;
      end;
      Protocol := Factory.Make;
      { the transport takes the handle out of the wrapper }
      Transport := _ProactorDuplexPipeTransport.CreateDuplex(Loop,
        P.Detach, Protocol, nil);
      Transport := nil;
      P := nil;
    end;
    P := Server.GetUnconnectedPipe;
    if P = nil then
    begin
      { the server is closed }
      LetGo(Fut);
      Exit;
    end;
    Pipe := P;
    F := ProactorOf(Loop).AcceptPipe(P.Handle, NewOp, NewKeep);
    Op := NewOp;
    OpKeep := NewKeep;
  except
    on E: EPyBrokenPipeError do
    begin
      if (P <> nil) and (P.Handle <> 0) then
        P.Close;
      Loop.CallCallable(Self, nil);
      Exit;
    end;
    on E: EPyOSError do
    begin
      if (P <> nil) and (P.Handle <> 0) then
      begin
        Context := Asyncio.AsyncErrorContext('Pipe accept failed', E);
        Asyncio.AsyncAddText(Context, 'pipe', P.Repr);
        Loop.CallExceptionHandler(Context);
        P.Close;
      end
      else if Loop.Debug then
      begin
        if P <> nil then
          Text := P.Repr
        else
          Text := 'None';
        LogWarningExc('Accept pipe failed on pipe ' + Text, E);
      end;
      Loop.CallCallable(Self, nil);
      Exit;
    end;
    on E: EAsyncCancelledError do
    begin
      if P <> nil then
        P.Close;
      LetGo(Fut);
      Exit;
    end;
  end;
  { no exception: the new accept is registered }
  Server.FAcceptPipeFuture := F;
  F.AddCallable(Self);
end;

function TAcceptPipeCall.Describe: string;
begin
  Result := 'ProactorEventLoop.start_serving_pipe.<locals>.' +
    'loop_accept_pipe()';
end;

{ ---- the methods of TAsyncProactorLoop ---- }

function TAsyncProactorLoop.MakeSocketTransport(Sock: TPySocket;
  const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture;
  const PeerName: TSockAddress; Server: TObject): IAsyncTransport;
begin
  Result := _ProactorSocketTransport.CreateStream(Self, Sock, Protocol,
    Waiter, PeerName, TNetServer(Server));
end;

function TAsyncProactorLoop.MakeDatagramTransport(Sock: TPySocket;
  const Protocol: IAsyncProtocol; const Address: TSockAddress;
  const Waiter: IAsyncFuture): IAsyncTransport;
begin
  Result := _ProactorDatagramTransport.CreateDatagram(Self, Sock,
    Protocol, Address, Waiter);
end;

function TAsyncProactorLoop.MakePipeTransport(Fd: Integer;
  Reading: Boolean; const Protocol: IAsyncProtocol;
  const Waiter: IAsyncFuture): IAsyncTransport;
var
  W: _ProactorWritePipeTransport;
begin
  if Reading then
    Result := _ProactorReadPipeTransport.CreateRead(Self, THandle(Fd),
      Protocol, Waiter)
  else
  begin
    W := _ProactorWritePipeTransport.CreateWrite(Self, THandle(Fd),
      Protocol, Waiter);
    Result := W;
    { the read that watches the other end; it may fail, and then the
      transport goes with the exception }
    W.StartWatch;
  end;
end;

{ _sendfile_native }
function TAsyncProactorLoop.SendfileTransport(
  const Transport: IAsyncTransport; AFile: TBinaryIOBase; Offset,
  Count: Int64): Int64;
var
  T: _ProactorSocketTransport;
  Reading: Boolean;
begin
  T := Transport.Impl as _ProactorSocketTransport;
  Reading := T.IsReading;
  T.PauseReading;
  { outside the try, as in Python }
  Asyncio.Await(T.MakeEmptyWaiter);
  try
    Result := SockSendFile(T.FSock, AFile, Offset, Count, False);
  finally
    T.ResetEmptyWaiter;
    if Reading then
      T.ResumeReading;
  end;
end;

{ _start_serving }
procedure TAsyncProactorLoop.StartListening(Server: TObject;
  Sock: TPySocket);
var
  C: TAcceptLoopCall;
begin
  C := TAcceptLoopCall.Create;
  C.Loop := Self;
  C.Server := TNetServer(Server);
  { the callable keeps the server alive while it listens }
  C.Keep := TNetServer(Server);
  C.Sock := Sock;
  { the first round, as Python call_soon(loop) does }
  CallCallable(C, nil);
end;

{ _stop_serving }
procedure TAsyncProactorLoop.StopListening(Sock: TPySocket);
var
  I: Integer;
  F: IAsyncFuture;
begin
  { the future of this descriptor comes out of the list }
  F := nil;
  I := AcceptFutureIndex(Self, Sock.Fileno);
  if I >= 0 then
  begin
    F := FAcceptFutures[I].Fut;
    { swap with the last and shorten }
    FAcceptFutures[I] := FAcceptFutures[High(FAcceptFutures)];
    SetLength(FAcceptFutures, High(FAcceptFutures));
  end;
  if F <> nil then
    F.Cancel;
  ProactorOf(Self).StopServing(THandle(Sock.Fileno));
  Sock.Close;
end;

{ start_serving_pipe }
function TAsyncProactorLoop.StartServingPipe(const Factory: IAsyncFactory;
  const Address: string): IAsyncPipeServer;
var
  S: TPipeServer;
  C: TAcceptPipeCall;
begin
  S := TPipeServer.Create(Address);
  Result := S;
  C := TAcceptPipeCall.Create;
  C.Loop := Self;
  C.Server := S;
  { the callable keeps the server alive while it listens }
  C.Keep := S;
  C.Factory := Factory;
  { the first round }
  CallCallable(C, nil);
end;

{ create_pipe_connection }
procedure TAsyncProactorLoop.CreatePipeConnection(
  const Factory: IAsyncFactory; const Address: string;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
var
  H: THandle;
  P: IPipeHandle;
begin
  Transport := nil;
  Protocol := nil;
  { there is no overlapped connect to a pipe; ConnectPipe retries }
  H := ProactorOf(Self).ConnectPipe(Address);
  P := TPipeHandle.Create(H);
  Protocol := Factory.Make;
  { the transport takes the handle out of the wrapper; the interface
    frees the wrapper itself }
  Transport := _ProactorDuplexPipeTransport.CreateDuplex(Self,
    P.Detach, Protocol, nil);
end;

{ windows_utils.pipe }
procedure AsyncWinPipe(out ReadEnd, WriteEnd: Integer; OverlappedRead,
  OverlappedWrite, Duplex: Boolean);
var
  Address: UnicodeString;
  OpenMode, Access, OutSize, InSize, Flags: LongWord;
  H1, H2: THandle;
  Ov: TOverlapped;
begin
  ReadEnd := 0;
  WriteEnd := 0;
  H1 := 0;
  H2 := 0;
  Inc(PipeCounter);
  { tempfile.mktemp with this prefix: random characters at the end }
  Address := UTF8Decode('\\.\pipe\python-pipe-' +
    IntToStr(Int64(c_GetCurrentProcessId)) + '-' +
    IntToStr(Int64(PipeCounter)) + '-' + Tempfile.NextCandidateName);
  if Duplex then
  begin
    OpenMode := PIPE_ACCESS_DUPLEX_;
    Access := GENERIC_READ_ or GENERIC_WRITE_;
    OutSize := PIPE_BUFSIZE_;
    InSize := PIPE_BUFSIZE_;
  end
  else
  begin
    OpenMode := PIPE_ACCESS_INBOUND_;
    Access := GENERIC_WRITE_;
    OutSize := 0;
    InSize := PIPE_BUFSIZE_;
  end;
  OpenMode := OpenMode or FILE_FLAG_FIRST_PIPE_INSTANCE_;
  if OverlappedRead then
    OpenMode := OpenMode or FILE_FLAG_OVERLAPPED_;
  if OverlappedWrite then
    Flags := FILE_FLAG_OVERLAPPED_
  else
    Flags := 0;
  try
    H1 := c_CreateNamedPipeW(PWideChar(Address), OpenMode, PIPE_WAIT_,
      1, OutSize, InSize, NMPWAIT_WAIT_FOREVER_, nil);
    if H1 = INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    H2 := c_CreateFileW(PWideChar(Address), Access, 0, nil,
      OPEN_EXISTING_, Flags, 0);
    if H2 = INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    Ov := TOverlapped.Create;
    try
      { True means that the client is connected already: no operation
        is running, and there is nothing to wait for }
      if not Ov.ConnectNamedPipe(H1) then
        Ov.GetResult(True);
    finally
      Ov.Free;
    end;
  except
    if H1 <> 0 then
      c_CloseHandle(H1);
    if H2 <> 0 then
      c_CloseHandle(H2);
    raise;
  end;
  ReadEnd := Integer(H1);
  WriteEnd := Integer(H2);
end;

{$ENDIF}
