{ windows_events.py and proactor_events.py: the proactor event loop of
  Windows. TProactorOp is one overlapped operation with its results,
  TOverlappedFuture, TBaseWaitHandleFuture, TWaitCancelFuture and
  TWaitHandleFuture are the futures of windows_events.py, TIocpProactor
  is IocpProactor, and TAsyncProactorLoop is ProactorEventLoop with
  BaseProactorEventLoop.

  Deviations from the Python source:
  - There is no recv_into and no recvfrom_into: after a cancel the
    kernel may still write, and here the caller owns the buffer and
    may have freed it. The data goes into the string of the op and is
    copied after the await, so SockRecvInto and SockRecvFromInto are
    made from Recv and RecvFrom.
  - _registered is a WeakSet of objects; here handles are numbers and
    are used again after they are closed. CreateIoCompletionPort is
    called every time; WinError 87 (ERROR_INVALID_PARAMETER) is
    ignored when this proactor registered that handle number before,
    and raised otherwise.
  - _stopped_serving is a WeakSet too; StopServing marks the ops in
    the cache that work on that handle.
  - When an accept future is cancelled Python closes the accepted
    socket in a task; here the op closes it in its destructor.
  - The futures carry a TJsonValue, so the typed results live in the
    op and the callers read them from there after the await. As in
    Python, SetResult lets the future go of its op, and the caller
    holds its own reference.
  - The bytes that the read of the self pipe brings are handled as
    ReadFromSelf handles them; CPython discards them.
  - The timeout of the listener for Accept travels in the op, and
    SO_UPDATE_ACCEPT_CONTEXT and SO_UPDATE_CONNECT_CONTEXT are set
    with setsockopt on the handle.
  - The last frame of the source traceback is not dropped, because
    TAsyncFuture keeps it private to unit Asyncio.
  - TWaitCancelFuture clears its done callback after calling it;
    Pascal has no garbage collector to break the cycle.
  - WaitForHandle rounds the timeout up to whole milliseconds without
    the checks of Poll, as Python does; a negative timeout wraps
    here, where the argument converter of Python raises. The same
    holds for a negative or too large byte count: it wraps in the
    LongWord cast, where the converter of Python raises. }

{$IFDEF WINDOWS}

const
  { WinError 87, ERROR_INVALID_PARAMETER }
  ERROR_INVALID_PARAMETER_ = 87;
  { errno.WSAEINVAL }
  WSAEINVAL_ = 10022;
  { the delays of ConnectPipe, in seconds }
  CONNECT_PIPE_INIT_DELAY = 0.001;
  CONNECT_PIPE_MAX_DELAY = 0.1;
  { WaitForSingleObject gives this for a signaled object }
  WAIT_OBJECT_0_ = 0;
  { how much the read of the self pipe takes at once }
  SELF_READ_SIZE = 4096;

{ the Windows functions that the Overlapped unit does not give out }
function c_CloseHandle(Handle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'CloseHandle';
function c_WaitForSingleObject(Handle: THandle;
  Milliseconds: LongWord): LongWord; stdcall;
  external 'kernel32.dll' name 'WaitForSingleObject';
function c_GetFileSizeEx(Handle: THandle; out Size: Int64): LongBool;
  stdcall; external 'kernel32.dll' name 'GetFileSizeEx';
function c_setsockopt(S: PtrUInt; Level, Name: LongInt; Value: Pointer;
  Len: LongInt): LongInt; stdcall;
  external 'ws2_32.dll' name 'setsockopt';
function c_WSAGetLastError: LongInt; stdcall;
  external 'ws2_32.dll' name 'WSAGetLastError';

type
  PPtrUInt = ^PtrUInt;

  { how the end of an operation is processed }
  TProactorOpKind = (pkSocket, pkRecvFrom, pkAccept, pkConnect,
    pkAcceptPipe, pkWaitHandle);

  { one overlapped operation and what it brings back. The cache of the
    proactor holds a reference to the op and to its future, exactly as
    long as Python's _cache does: that reference is what keeps the
    memory alive while the kernel uses it. }
  TProactorOp = class(TInterfacedObject)
  public
    Ov: TOverlapped;         { freed with the op }
    Handle: THandle;         { the handle it works on }
    Kind: TProactorOpKind;   { how its end is processed }
    Conn: TPySocket;         { the accepted socket; the caller takes it }
    Timeout: Double;         { the timeout of the listener, for Accept }
    Stopped: Boolean;        { StopServing marked this operation }
    { the results; read them from the op after the await }
    Data: RawByteString;
    Count: LongWord;
    Addr: TSockAddress;
    constructor Create;
    destructor Destroy; override;
  end;

  { an entry of the cache, keyed by the address of the overlapped }
  TProactorEntry = record
    Address: PtrUInt;
    Op: TProactorOp;
    Keep: IInterface;        { keeps the op alive }
    Fut: IAsyncFuture;
  end;

  { an operation that was unregistered; Keep holds the op, and with it
    the overlapped, until the next Poll }
  TUnregisteredOp = record
    Address: PtrUInt;
    Keep: IInterface;
  end;

  TIocpProactor = class;

  { _OverlappedFuture }
  TOverlappedFuture = class(TAsyncFuture)
  private
    FOp: TProactorOp;
    FOpKeep: IInterface;
    procedure CancelOverlapped;
  protected
    function ClassText: string; override;
    function ReprInfo: TStringArray; override;
  public
    constructor CreateOp(ALoop: TAsyncLoop; AOp: TProactorOp);
    function Cancel(const Msg: string = ''): Boolean; override;
    procedure SetResult(const V: TJsonValue); override;
    procedure SetExc(const E: IAsyncExc); override;
  end;

  { _BaseWaitHandleFuture }
  TBaseWaitHandleFuture = class(TAsyncFuture)
  private
    FOp: TProactorOp;
    FOpKeep: IInterface;
    FHandle: THandle;
    FWaitHandle: THandle;
    FRegistered: Boolean;
    function PollHandle: Boolean;
  protected
    procedure UnregisterWaitCb(const Fut: IAsyncFuture); virtual;
    procedure UnregisterWait; virtual;
    function ClassText: string; override;
    function ReprInfo: TStringArray; override;
  public
    constructor CreateWait(ALoop: TAsyncLoop; AOp: TProactorOp;
      AHandle, AWaitHandle: THandle);
    function Cancel(const Msg: string = ''): Boolean; override;
    procedure SetResult(const V: TJsonValue); override;
    procedure SetExc(const E: IAsyncExc); override;
  end;

  { _WaitCancelFuture }
  TWaitCancelFuture = class(TBaseWaitHandleFuture)
  private
    FDoneCallback: TAsyncDoneCallback;
    FDoneKeep: IInterface;
  protected
    function ClassText: string; override;
  public
    function Cancel(const Msg: string = ''): Boolean; override;
    procedure SetResult(const V: TJsonValue); override;
    procedure SetExc(const E: IAsyncExc); override;
  end;

  { _WaitHandleFuture }
  TWaitHandleFuture = class(TBaseWaitHandleFuture)
  private
    FProactor: TIocpProactor;
    FEvent: THandle;
    FEventFut: IAsyncFuture;
  protected
    procedure UnregisterWaitCb(const Fut: IAsyncFuture); override;
    procedure UnregisterWait; override;
    function ClassText: string; override;
  public
    constructor CreateWaitHandle(ALoop: TAsyncLoop; AOp: TProactorOp;
      AHandle, AWaitHandle: THandle; AProactor: TIocpProactor);
    destructor Destroy; override;
  end;

  { IocpProactor }
  TIocpProactor = class
  private
    FLoop: TAsyncLoop;
    FIocp: THandle;
    FCache: array of TProactorEntry;
    FResults: TAsyncFutureArray;
    FUnregistered: array of TUnregisteredOp;
    FRegistered: array of THandle;
    function TakeFromCache(Address: PtrUInt;
      out Entry: TProactorEntry): Boolean;
    procedure RemoveFromCache(Address: PtrUInt);
    procedure AddToCache(const Entry: TProactorEntry);
    procedure AddResult(const Fut: IAsyncFuture);
    function FinishSocketResult(Op: TProactorOp): TOverlappedResult;
    function FinishOp(Op: TProactorOp): TJsonValue;
    function WaitForHandleImpl(Handle: THandle; Timeout: Double;
      IsCancel: Boolean; DoneCallback: TAsyncDoneCallback;
      const DoneKeep: IInterface): IAsyncFuture;
  public
    constructor Create;
    destructor Destroy; override;
    procedure CheckClosed;
    procedure SetLoop(ALoop: TAsyncLoop);
    function Repr: string;
    function ResultFuture(const V: TJsonValue): IAsyncFuture;
    procedure RegisterWithIocp(Handle: THandle);
    function Register(Op: TProactorOp): IAsyncFuture;
    procedure Unregister(Op: TProactorOp);
    procedure StopServing(Handle: THandle);
    function Recv(Handle: THandle; IsSocket: Boolean; N: LongWord;
      out Op: TProactorOp; out Keep: IInterface): IAsyncFuture;
    function Send(Handle: THandle; IsSocket: Boolean;
      const Data: RawByteString; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function RecvFrom(Sock: TPySocket; N: LongWord; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function SendTo(Sock: TPySocket; const Data: RawByteString;
      const Addr: TSockAddress; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function Accept(Listener: TPySocket; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function Connect(Sock: TPySocket; const Addr: TSockAddress;
      out Op: TProactorOp; out Keep: IInterface): IAsyncFuture;
    function SendFile(Sock: TPySocket; FileHandle: THandle;
      Offset, Count: Int64; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function AcceptPipe(Pipe: THandle; out Op: TProactorOp;
      out Keep: IInterface): IAsyncFuture;
    function ConnectPipe(const Address: string): THandle;
    function WaitForHandle(Handle: THandle; Timeout: Double):
      IAsyncFuture;
    function WaitCancel(Event: THandle; DoneCallback: TAsyncDoneCallback;
      const Keep: IInterface): IAsyncFuture;
    function Select(Timeout: Double): TAsyncFutureArray;
    procedure Poll(Timeout: Double);
    procedure Close;
  end;

{ the proactor of a loop }
function ProactorOf(Loop: TAsyncProactorLoop): TIocpProactor;
begin
  Result := TIocpProactor(Loop.FProactor);
end;

{ math.ceil(Timeout * 1e3), without the overflow of Trunc }
function CeilMs(Timeout: Double): Int64;
var
  D: Double;
begin
  D := Timeout * 1000;
  if D > 9.0e18 then
    Exit(High(Int64));
  if D < -9.0e18 then
    Exit(Low(Int64));
  Result := Trunc(D);
  if D > Result then
    Inc(Result);
end;

procedure AddInfo(var List: TStringArray; const S: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

{ setsockopt on a handle; the error is raised as Python raises it }
procedure SetSockOptHandle(Handle: THandle; Level, Name: LongInt;
  Value: Pointer; Len: LongInt);
begin
  if c_setsockopt(PtrUInt(Handle), Level, Name, Value, Len) <> 0 then
    raise PyErrors.PyWindowsError(c_WSAGetLastError, '', '');
end;

{ ---- TProactorOp ---- }

constructor TProactorOp.Create;
begin
  inherited Create;
  Ov := nil;
  Handle := 0;
  Kind := pkSocket;
  Conn := nil;
  Timeout := 0;
  Stopped := False;
  Data := '';
  Count := 0;
  Addr := SocketX.NoAddr;
end;

destructor TProactorOp.Destroy;
begin
  { when an accept is cancelled the socket goes with the op; Python
    closes it in a task }
  Conn.Free;
  Ov.Free;
  inherited Destroy;
end;

{ ---- TOverlappedFuture ---- }

constructor TOverlappedFuture.CreateOp(ALoop: TAsyncLoop;
  AOp: TProactorOp);
begin
  inherited Create(ALoop);
  FOp := AOp;
  FOpKeep := AOp;
end;

function TOverlappedFuture.ClassText: string;
begin
  Result := '_OverlappedFuture';
end;

function TOverlappedFuture.ReprInfo: TStringArray;
var
  Base: TStringArray;
  State: string;
  I: Integer;
begin
  Base := inherited ReprInfo;
  if (FOp = nil) or (Length(Base) = 0) then
    Exit(Base);
  if FOp.Ov.Pending then
    State := 'pending'
  else
    State := 'completed';
  { insert at index 1, as list.insert(1, ...) does }
  SetLength(Result, Length(Base) + 1);
  Result[0] := Base[0];
  Result[1] := 'overlapped=<' + State + ', 0x' +
    LowerCase(IntToHex(Int64(FOp.Ov.Address), 1)) + '>';
  for I := 2 to High(Result) do
    Result[I] := Base[I - 1];
end;

procedure TOverlappedFuture.CancelOverlapped;
var
  Context: TAsyncErrorContext;
begin
  if FOp = nil then
    Exit;
  try
    FOp.Ov.Cancel;
  except
    on Exc: EPyOSError do
      if GetLoop <> nil then
      begin
        Context := Asyncio.AsyncErrorContext(
          'Cancelling an overlapped future failed', Exc);
        Asyncio.AsyncAddText(Context, 'future', Repr);
        GetLoop.CallExceptionHandler(Context);
      end;
  end;
  FOpKeep := nil;
  FOp := nil;
end;

function TOverlappedFuture.Cancel(const Msg: string): Boolean;
begin
  CancelOverlapped;
  Result := inherited Cancel(Msg);
end;

procedure TOverlappedFuture.SetResult(const V: TJsonValue);
begin
  inherited SetResult(V);
  { as in Python, the future goes of the overlapped; the caller holds
    its own reference to the op }
  FOpKeep := nil;
  FOp := nil;
end;

procedure TOverlappedFuture.SetExc(const E: IAsyncExc);
begin
  inherited SetExc(E);
  CancelOverlapped;
end;

{ ---- TBaseWaitHandleFuture ---- }

constructor TBaseWaitHandleFuture.CreateWait(ALoop: TAsyncLoop;
  AOp: TProactorOp; AHandle, AWaitHandle: THandle);
begin
  inherited Create(ALoop);
  { the op stays alive until the wait is unregistered }
  FOp := AOp;
  FOpKeep := AOp;
  FHandle := AHandle;
  FWaitHandle := AWaitHandle;
  FRegistered := True;
end;

function TBaseWaitHandleFuture.PollHandle: Boolean;
begin
  { a wait that does not block }
  Result := c_WaitForSingleObject(FHandle, 0) = WAIT_OBJECT_0_;
end;

function TBaseWaitHandleFuture.ClassText: string;
begin
  Result := '_BaseWaitHandleFuture';
end;

function TBaseWaitHandleFuture.ReprInfo: TStringArray;
begin
  Result := inherited ReprInfo;
  AddInfo(Result, 'handle=0x' +
    LowerCase(IntToHex(Int64(FHandle), 1)));
  if FHandle <> 0 then
    if PollHandle then
      AddInfo(Result, 'signaled')
    else
      AddInfo(Result, 'waiting');
  if FWaitHandle <> 0 then
    AddInfo(Result, 'wait_handle=0x' +
      LowerCase(IntToHex(Int64(FWaitHandle), 1)));
end;

procedure TBaseWaitHandleFuture.UnregisterWaitCb(const Fut: IAsyncFuture);
begin
  { the wait was unregistered: it is not safe to destroy the
    overlapped before }
  FOpKeep := nil;
  FOp := nil;
end;

procedure TBaseWaitHandleFuture.UnregisterWait;
var
  W: THandle;
  Context: TAsyncErrorContext;
begin
  if not FRegistered then
    Exit;
  FRegistered := False;
  W := FWaitHandle;
  FWaitHandle := 0;
  try
    Overlapped.UnregisterWait(W);
  except
    on Exc: EPyOSError do
    begin
      if Exc.WinError <> ERROR_IO_PENDING then
      begin
        if GetLoop <> nil then
        begin
          Context := Asyncio.AsyncErrorContext(
            'Failed to unregister the wait handle', Exc);
          Asyncio.AsyncAddText(Context, 'future', Repr);
          GetLoop.CallExceptionHandler(Context);
        end;
        Exit;
      end;
      { ERROR_IO_PENDING means that the unregister is pending }
    end;
  end;
  UnregisterWaitCb(nil);
end;

function TBaseWaitHandleFuture.Cancel(const Msg: string): Boolean;
begin
  UnregisterWait;
  Result := inherited Cancel(Msg);
end;

procedure TBaseWaitHandleFuture.SetResult(const V: TJsonValue);
begin
  UnregisterWait;
  inherited SetResult(V);
end;

procedure TBaseWaitHandleFuture.SetExc(const E: IAsyncExc);
begin
  UnregisterWait;
  inherited SetExc(E);
end;

{ ---- TWaitCancelFuture ---- }

function TWaitCancelFuture.ClassText: string;
begin
  Result := '_WaitCancelFuture';
end;

function TWaitCancelFuture.Cancel(const Msg: string): Boolean;
begin
  Result := False;
  raise EPyRuntimeError.Create('_WaitCancelFuture must not be cancelled');
end;

procedure TWaitCancelFuture.SetResult(const V: TJsonValue);
var
  Cb: TAsyncDoneCallback;
begin
  inherited SetResult(V);
  if Assigned(FDoneCallback) then
  begin
    { clear it after the call, so that the wait future stays alive
      while the callback runs }
    Cb := FDoneCallback;
    Cb(Self);
    FDoneCallback := nil;
    FDoneKeep := nil;
  end;
end;

procedure TWaitCancelFuture.SetExc(const E: IAsyncExc);
var
  Cb: TAsyncDoneCallback;
begin
  inherited SetExc(E);
  if Assigned(FDoneCallback) then
  begin
    Cb := FDoneCallback;
    Cb(Self);
    FDoneCallback := nil;
    FDoneKeep := nil;
  end;
end;

{ ---- TWaitHandleFuture ---- }

constructor TWaitHandleFuture.CreateWaitHandle(ALoop: TAsyncLoop;
  AOp: TProactorOp; AHandle, AWaitHandle: THandle;
  AProactor: TIocpProactor);
begin
  inherited CreateWait(ALoop, AOp, AHandle, AWaitHandle);
  FProactor := AProactor;
  FEvent := Overlapped.CreateEvent(True, False);
  FEventFut := nil;
end;

destructor TWaitHandleFuture.Destroy;
begin
  { Python would leak the handle here; close it }
  if FEvent <> 0 then
    c_CloseHandle(FEvent);
  inherited Destroy;
end;

function TWaitHandleFuture.ClassText: string;
begin
  Result := '_WaitHandleFuture';
end;

procedure TWaitHandleFuture.UnregisterWaitCb(const Fut: IAsyncFuture);
begin
  if FEvent <> 0 then
  begin
    c_CloseHandle(FEvent);
    FEvent := 0;
    FEventFut := nil;
  end;
  { if the wait was cancelled it may never be signaled, so it must be
    unregistered; otherwise Close would wait for an event that never
    comes. If the proactor already received the event, it is safe to
    unregister, because the op keeps the overlapped alive }
  if FProactor <> nil then
  begin
    if FOp <> nil then
      FProactor.Unregister(FOp);
    FProactor := nil;
  end;
  inherited UnregisterWaitCb(Fut);
end;

procedure TWaitHandleFuture.UnregisterWait;
var
  W: THandle;
  Context: TAsyncErrorContext;
begin
  if not FRegistered then
    Exit;
  FRegistered := False;
  W := FWaitHandle;
  FWaitHandle := 0;
  try
    Overlapped.UnregisterWaitEx(W, FEvent);
  except
    on Exc: EPyOSError do
    begin
      if Exc.WinError <> ERROR_IO_PENDING then
      begin
        if GetLoop <> nil then
        begin
          Context := Asyncio.AsyncErrorContext(
            'Failed to unregister the wait handle', Exc);
          Asyncio.AsyncAddText(Context, 'future', Repr);
          GetLoop.CallExceptionHandler(Context);
        end;
        Exit;
      end;
      { ERROR_IO_PENDING is not an error: the wait was unregistered }
    end;
  end;
  if FProactor <> nil then
    FEventFut := FProactor.WaitCancel(FEvent, @UnregisterWaitCb, Self);
end;

{ ---- TIocpProactor ---- }

constructor TIocpProactor.Create;
begin
  inherited Create;
  FLoop := nil;
  FIocp := Overlapped.CreateIoCompletionPort(INVALID_HANDLE_VALUE_,
    0, 0, INFINITE_);
  FCache := nil;
  FResults := nil;
  FUnregistered := nil;
  FRegistered := nil;
end;

destructor TIocpProactor.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TIocpProactor.CheckClosed;
begin
  if FIocp = 0 then
    raise EPyRuntimeError.Create('IocpProactor is closed');
end;

procedure TIocpProactor.SetLoop(ALoop: TAsyncLoop);
begin
  FLoop := ALoop;
end;

function TIocpProactor.Repr: string;
begin
  Result := '<IocpProactor overlapped#=' + IntToStr(Length(FCache)) +
    ' result#=' + IntToStr(Length(FResults));
  if FIocp = 0 then
    Result := Result + ' closed';
  Result := Result + '>';
end;

function TIocpProactor.ResultFuture(const V: TJsonValue): IAsyncFuture;
begin
  Result := FLoop.CreateFuture;
  Result.SetResult(V);
end;

function TIocpProactor.TakeFromCache(Address: PtrUInt;
  out Entry: TProactorEntry): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FCache) do
    if FCache[I].Address = Address then
    begin
      Entry := FCache[I];
      { swap with the last and shorten }
      FCache[I] := FCache[High(FCache)];
      SetLength(FCache, High(FCache));
      Exit(True);
    end;
  Result := False;
end;

procedure TIocpProactor.RemoveFromCache(Address: PtrUInt);
var
  I: Integer;
begin
  for I := 0 to High(FCache) do
    if FCache[I].Address = Address then
    begin
      FCache[I] := FCache[High(FCache)];
      SetLength(FCache, High(FCache));
      Exit;
    end;
end;

procedure TIocpProactor.AddToCache(const Entry: TProactorEntry);
begin
  SetLength(FCache, Length(FCache) + 1);
  FCache[High(FCache)] := Entry;
end;

procedure TIocpProactor.AddResult(const Fut: IAsyncFuture);
begin
  SetLength(FResults, Length(FResults) + 1);
  FResults[High(FResults)] := Fut;
end;

{ finish_socket_func }
function TIocpProactor.FinishSocketResult(Op: TProactorOp):
  TOverlappedResult;
begin
  try
    Result := Op.Ov.GetResult;
  except
    on E: EPyOSError do
    begin
      if (E.WinError = ERROR_NETNAME_DELETED) or
        (E.WinError = ERROR_OPERATION_ABORTED) then
        { ConnectionResetError with the same winerror, errno and text }
        raise EPyConnectionResetError.CreateWin(E.WinError, E.Errno,
          E.StrError, '');
      raise;
    end;
  end;
end;

function TIocpProactor.FinishOp(Op: TProactorOp): TJsonValue;
var
  Res: TOverlappedResult;
  Buf: TByteArray;
  Zero: Integer;
begin
  case Op.Kind of
    pkSocket:
      begin
        Res := FinishSocketResult(Op);
        Op.Data := Res.Data;
        Op.Count := Res.Transferred;
        Result := Json.JsonNull;
      end;
    pkRecvFrom:
      begin
        try
          Res := FinishSocketResult(Op);
        except
          on E: EPyOSError do
          begin
            { WSARecvFrom reports ERROR_PORT_UNREACHABLE when the same
              socket was used to send to an address that is not
              listening }
            if E.WinError <> ERROR_PORT_UNREACHABLE then
              raise;
            Op.Data := '';
            Op.Count := 0;
            Op.Addr := SocketX.NoAddr;
            Exit(Json.JsonNull);
          end;
        end;
        Op.Data := Res.Data;
        Op.Count := Res.Transferred;
        Op.Addr := Res.Addr;
        Result := Json.JsonNull;
      end;
    pkAccept:
      begin
        { raw, without the mapping of finish_socket_func }
        Res := Op.Ov.GetResult;
        Op.Count := Res.Transferred;
        { SO_UPDATE_ACCEPT_CONTEXT, so that GetSockName and the like
          work; the handle of the listener as a pointer }
        SetLength(Buf, SizeOf(PtrUInt));
        PPtrUInt(@Buf[0])^ := PtrUInt(Op.Handle);
        SetSockOptHandle(THandle(Op.Conn.Fileno), SOL_SOCKET,
          SO_UPDATE_ACCEPT_CONTEXT, @Buf[0], Length(Buf));
        Op.Conn.SetTimeout(Op.Timeout);
        Op.Addr := Op.Conn.GetPeerName;
        Result := Json.JsonNull;
      end;
    pkConnect:
      begin
        { raw, without the mapping of finish_socket_func }
        Res := Op.Ov.GetResult;
        Op.Count := Res.Transferred;
        { SO_UPDATE_CONNECT_CONTEXT, so that GetSockName works }
        Zero := 0;
        SetSockOptHandle(Op.Handle, SOL_SOCKET,
          SO_UPDATE_CONNECT_CONTEXT, @Zero, SizeOf(Zero));
        Result := Json.JsonNull;
      end;
    pkAcceptPipe:
      begin
        { raw }
        Res := Op.Ov.GetResult;
        Op.Count := Res.Transferred;
        Result := Json.JsonNull;
      end;
    pkWaitHandle:
      { the second wait; only for handle types where a successful wait
        has no effect, so events and processes are all right }
      Result := Json.JsonBool(c_WaitForSingleObject(Op.Handle, 0) =
        WAIT_OBJECT_0_);
  end;
end;

procedure TIocpProactor.RegisterWithIocp(Handle: THandle);
var
  I: Integer;
  Known: Boolean;
begin
  CheckClosed;
  { _registered is a WeakSet of objects in Python; here handles are
    numbers and are used again after they are closed, so
    CreateIoCompletionPort is called every time. WinError 87 is
    ignored when this proactor registered that handle number before }
  Known := False;
  for I := 0 to High(FRegistered) do
    if FRegistered[I] = Handle then
    begin
      Known := True;
      Break;
    end;
  try
    Overlapped.CreateIoCompletionPort(Handle, FIocp, 0, 0);
  except
    on E: EPyOSError do
      if (E.WinError <> ERROR_INVALID_PARAMETER_) or not Known then
        raise;
  end;
  if not Known then
  begin
    SetLength(FRegistered, Length(FRegistered) + 1);
    FRegistered[High(FRegistered)] := Handle;
  end;
end;

procedure TIocpProactor.Unregister(Op: TProactorOp);
var
  U: TUnregisteredOp;
begin
  CheckClosed;
  { the event may be signaled already (pending in the queue of the
    port), or never (because it was cancelled); the op stays alive
    until the next Poll }
  U.Address := Op.Ov.Address;
  U.Keep := Op;
  SetLength(FUnregistered, Length(FUnregistered) + 1);
  FUnregistered[High(FUnregistered)] := U;
end;

procedure TIocpProactor.StopServing(Handle: THandle);
var
  I: Integer;
begin
  { _stopped_serving is a WeakSet in Python; here the ops in the cache
    that work on that handle are marked }
  for I := 0 to High(FCache) do
    if (FCache[I].Op.Handle = Handle) and
      (FCache[I].Op.Kind <> pkWaitHandle) then
      FCache[I].Op.Stopped := True;
end;

{ _register }
function TIocpProactor.Register(Op: TProactorOp): IAsyncFuture;
var
  Keep: IInterface;
  Fut: IAsyncFuture;
  Value: TJsonValue;
  Entry: TProactorEntry;
begin
  CheckClosed;
  { the local reference keeps the op alive across SetResult, which lets
    the future go of it, as Python's local ov does }
  Keep := Op;
  Fut := TOverlappedFuture.CreateOp(FLoop, Op);
  Result := Fut;
  if not Op.Ov.Pending then
  begin
    { the operation has completed already, so no need to postpone the
      work }
    try
      Value := FinishOp(Op);
      Fut.SetResult(Value);
    except
      on E: EPyOSError do
        Fut.SetExc(Asyncio.AsyncCaptureExc);
    end;
    { even when GetOverlappedResult was called, the notification of the
      completion must still be waited for in GetQueuedCompletionStatus;
      the cache keeps the memory of the overlapped alive }
  end;
  Entry.Address := Op.Ov.Address;
  Entry.Op := Op;
  Entry.Keep := Op;
  Entry.Fut := Result;
  AddToCache(Entry);
  Keep := nil;
end;

function TIocpProactor.Recv(Handle: THandle; IsSocket: Boolean;
  N: LongWord; out Op: TProactorOp; out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
begin
  RegisterWithIocp(Handle);
  O := TProactorOp.Create;
  O.Kind := pkSocket;
  O.Handle := Handle;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    if IsSocket then
      O.Ov.WSARecv(Handle, N, 0)
    else
      O.Ov.ReadFile(Handle, N);
  except
    on E: EPyBrokenPipeError do
    begin
      { a broken pipe at the start of a read gives a future that is
        done, with an empty result }
      Op := O;
      Exit(ResultFuture(Json.JsonNull));
    end;
    on E: Exception do
    begin
      Keep := nil;
      raise;
    end;
  end;
  try
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.Send(Handle: THandle; IsSocket: Boolean;
  const Data: RawByteString; out Op: TProactorOp;
  out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
begin
  RegisterWithIocp(Handle);
  O := TProactorOp.Create;
  O.Kind := pkSocket;
  O.Handle := Handle;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    if IsSocket then
      O.Ov.WSASend(Handle, Data, 0)
    else
      O.Ov.WriteFile(Handle, Data);
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.RecvFrom(Sock: TPySocket; N: LongWord;
  out Op: TProactorOp; out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
  H: THandle;
begin
  H := THandle(Sock.Fileno);
  RegisterWithIocp(H);
  O := TProactorOp.Create;
  O.Kind := pkRecvFrom;
  O.Handle := H;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    O.Ov.WSARecvFrom(H, N, 0);
  except
    on E: EPyBrokenPipeError do
    begin
      { an empty result and no address }
      Op := O;
      Exit(ResultFuture(Json.JsonNull));
    end;
    on E: Exception do
    begin
      Keep := nil;
      raise;
    end;
  end;
  try
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.SendTo(Sock: TPySocket; const Data: RawByteString;
  const Addr: TSockAddress; out Op: TProactorOp;
  out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
  H: THandle;
begin
  H := THandle(Sock.Fileno);
  RegisterWithIocp(H);
  O := TProactorOp.Create;
  O.Kind := pkSocket;
  O.Handle := H;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    O.Ov.WSASendTo(H, Data, 0, Addr);
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.Accept(Listener: TPySocket; out Op: TProactorOp;
  out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
  Conn: TPySocket;
  H: THandle;
begin
  H := THandle(Listener.Fileno);
  RegisterWithIocp(H);
  { a new socket, non-blocking, as _get_accept_socket makes it }
  Conn := TPySocket.Create(Listener.Family);
  try
    Conn.SetBlocking(False);
    O := TProactorOp.Create;
    Keep := O;
    try
      O.Kind := pkAccept;
      O.Handle := H;
      O.Conn := Conn;
      Conn := nil;          { the op owns the socket now }
      O.Timeout := Listener.GetTimeout;
      O.Ov := TOverlapped.Create(0);
      O.Ov.AcceptEx(H, THandle(O.Conn.Fileno));
      Result := Register(O);
    except
      Keep := nil;
      raise;
    end;
    Op := O;
  finally
    Conn.Free;
  end;
end;

function TIocpProactor.Connect(Sock: TPySocket; const Addr: TSockAddress;
  out Op: TProactorOp; out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
  H: THandle;
  Bound: TSockAddress;
begin
  H := THandle(Sock.Fileno);
  if Sock.Kind = SOCK_DGRAM then
  begin
    { WSAConnect completes at once for UDP sockets, so no overlapped
      operation is needed }
    Overlapped.WSAConnect(H, Addr);
    Op := nil;
    Keep := nil;
    Exit(ResultFuture(Json.JsonNull));
  end;
  RegisterWithIocp(H);
  { the socket must be bound locally before ConnectEx }
  try
    Overlapped.BindLocal(H, Sock.Family);
  except
    on E: EPyOSError do
    begin
      if E.WinError <> WSAEINVAL_ then
        raise;
      { probably bound already; look at GetSockName }
      Bound := Sock.GetSockName;
      if Bound.Port = 0 then
        raise;
    end;
  end;
  O := TProactorOp.Create;
  O.Kind := pkConnect;
  O.Handle := H;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    O.Ov.ConnectEx(H, Addr);
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.SendFile(Sock: TPySocket; FileHandle: THandle;
  Offset, Count: Int64; out Op: TProactorOp;
  out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
  H: THandle;
begin
  H := THandle(Sock.Fileno);
  RegisterWithIocp(H);
  O := TProactorOp.Create;
  O.Kind := pkSocket;
  O.Handle := H;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    O.Ov.TransmitFile(H, FileHandle, LongWord(Offset and $FFFFFFFF),
      LongWord((Offset shr 32) and $FFFFFFFF), LongWord(Count), 0, 0);
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.AcceptPipe(Pipe: THandle; out Op: TProactorOp;
  out Keep: IInterface): IAsyncFuture;
var
  O: TProactorOp;
begin
  RegisterWithIocp(Pipe);
  O := TProactorOp.Create;
  O.Kind := pkAcceptPipe;
  O.Handle := Pipe;
  Keep := O;
  try
    O.Ov := TOverlapped.Create(0);
    if O.Ov.ConnectNamedPipe(Pipe) then
    begin
      { ERROR_PIPE_CONNECTED: the pipe is connected already; there is
        nothing to wait for }
      Op := O;
      Exit(ResultFuture(Json.JsonNull));
    end;
    Result := Register(O);
  except
    Keep := nil;
    raise;
  end;
  Op := O;
end;

function TIocpProactor.ConnectPipe(const Address: string): THandle;
var
  Delay: Double;
begin
  { there is no overlapped connect to a pipe; call CreateFile in a loop
    until it does not fail with ERROR_PIPE_BUSY }
  Delay := CONNECT_PIPE_INIT_DELAY;
  while True do
  begin
    try
      Exit(Overlapped.ConnectPipe(UTF8Decode(Address)));
    except
      on E: EPyOSError do
        if E.WinError <> ERROR_PIPE_BUSY then
          raise;
    end;
    { ConnectPipe failed with ERROR_PIPE_BUSY: retry later }
    Delay := Delay * 2;
    if Delay > CONNECT_PIPE_MAX_DELAY then
      Delay := CONNECT_PIPE_MAX_DELAY;
    Asyncio.AsyncSleep(Delay);
  end;
end;

function TIocpProactor.WaitForHandleImpl(Handle: THandle;
  Timeout: Double; IsCancel: Boolean; DoneCallback: TAsyncDoneCallback;
  const DoneKeep: IInterface): IAsyncFuture;
var
  Ms: LongWord;
  Op: TProactorOp;
  Keep: IInterface;
  WaitHandle: THandle;
  F: IAsyncFuture;
  WC: TWaitCancelFuture;
  WH: TWaitHandleFuture;
  Entry: TProactorEntry;
begin
  CheckClosed;
  if IsNone(Timeout) then
    Ms := INFINITE_
  else
    { RegisterWaitWithQueue has a resolution of 1 millisecond; round
      away from zero, to wait at least Timeout seconds }
    Ms := LongWord(CeilMs(Timeout));
  { the overlapped only gives the address, the key of the cache }
  Op := TProactorOp.Create;
  Keep := Op;
  try
    Op.Kind := pkWaitHandle;
    Op.Handle := Handle;
    Op.Ov := TOverlapped.Create(0);
    WaitHandle := Overlapped.RegisterWaitWithQueue(Handle, FIocp,
      Op.Ov.Address, Ms);
    if IsCancel then
    begin
      WC := TWaitCancelFuture.CreateWait(FLoop, Op, Handle, WaitHandle);
      { AddDoneCallback cannot be used, because the wait may only
        complete in Close, while the loop is not running }
      WC.FDoneCallback := DoneCallback;
      WC.FDoneKeep := DoneKeep;
      F := WC;
    end
    else
    begin
      WH := TWaitHandleFuture.CreateWaitHandle(FLoop, Op, Handle,
        WaitHandle, Self);
      F := WH;
    end;
    Entry.Address := Op.Ov.Address;
    Entry.Op := Op;
    Entry.Keep := Op;
    Entry.Fut := F;
    AddToCache(Entry);
    Result := F;
  finally
    Keep := nil;
  end;
end;

function TIocpProactor.WaitForHandle(Handle: THandle;
  Timeout: Double): IAsyncFuture;
begin
  Result := WaitForHandleImpl(Handle, Timeout, False, nil, nil);
end;

function TIocpProactor.WaitCancel(Event: THandle;
  DoneCallback: TAsyncDoneCallback; const Keep: IInterface): IAsyncFuture;
begin
  Result := WaitForHandleImpl(Event, ASYNC_NONE, True, DoneCallback,
    Keep);
end;

function TIocpProactor.Select(Timeout: Double): TAsyncFutureArray;
begin
  if Length(FResults) = 0 then
    Poll(Timeout);
  Result := FResults;
  FResults := nil;
end;

{ _poll }
procedure TIocpProactor.Poll(Timeout: Double);
var
  Ms: LongWord;
  M: Int64;
  Status: TCompletionStatus;
  Entry: TProactorEntry;
  Found, Failed: Boolean;
  Value: TJsonValue;
  I: Integer;
  Context: TAsyncErrorContext;
  StatusText: string;
begin
  if IsNone(Timeout) then
    Ms := INFINITE_
  else if Timeout < 0 then
    raise EPyValueError.Create('negative timeout')
  else
  begin
    { GetQueuedCompletionStatus has a resolution of 1 millisecond;
      round away from zero, to wait at least Timeout seconds }
    M := CeilMs(Timeout);
    if M >= Int64(INFINITE_) then
      raise EPyValueError.Create('timeout too big');
    Ms := LongWord(M);
  end;
  while True do
  begin
    if not Overlapped.GetQueuedCompletionStatus(FIocp, Ms, Status) then
      Break;
    Ms := 0;
    Found := TakeFromCache(Status.Address, Entry);
    if not Found then
    begin
      if (FLoop <> nil) and FLoop.Debug then
      begin
        StatusText := 'err=' + IntToStr(Status.Err) +
          ' transferred=' + IntToStr(Status.Transferred) +
          ' key=0x' + LowerCase(IntToHex(Int64(Status.Key), 1)) +
          ' address=0x' +
          LowerCase(IntToHex(Int64(Status.Address), 1));
        Context := Asyncio.AsyncErrorContext(
          'GetQueuedCompletionStatus() returned an unexpected event',
          nil);
        Asyncio.AsyncAddText(Context, 'status', StatusText);
        FLoop.CallExceptionHandler(Context);
      end;
      { the key is either zero or a pipe handle that must be closed,
        to avoid a leak }
      if (Status.Key <> 0) and
        (Status.Key <> PtrUInt(INVALID_HANDLE_VALUE_)) then
        c_CloseHandle(THandle(Status.Key));
      Continue;
    end;
    if Entry.Op.Stopped then
      Entry.Fut.Cancel
    else if not Entry.Fut.Done then
    begin
      { do not call the finish when Register already read the result or
        when the overlapped was cancelled }
      Failed := False;
      Value := Json.JsonNull;
      try
        Value := FinishOp(Entry.Op);
      except
        on E: EPyOSError do
        begin
          Entry.Fut.SetExc(Asyncio.AsyncCaptureExc);
          Failed := True;
        end;
      end;
      if not Failed then
        Entry.Fut.SetResult(Value);
      AddResult(Entry.Fut);
    end;
  end;
  { remove the unregistered operations }
  for I := 0 to High(FUnregistered) do
    RemoveFromCache(FUnregistered[I].Address);
  FUnregistered := nil;
end;

procedure TIocpProactor.Close;
var
  Entries: array of TProactorEntry;
  I: Integer;
  Context: TAsyncErrorContext;
  StartTime, NextMsg, Now: Double;
begin
  if FIocp = 0 then
    { already closed }
    Exit;
  { cancel the operations that are left }
  Entries := Copy(FCache);
  for I := 0 to High(Entries) do
  begin
    if Entries[I].Fut.Cancelled then
      { nothing to do with cancelled futures }
      Continue
    else if Entries[I].Fut.Impl is TWaitCancelFuture then
      { a TWaitCancelFuture must not be cancelled }
      Continue
    else
      try
        Entries[I].Fut.Cancel;
      except
        on E: EPyOSError do
          if FLoop <> nil then
          begin
            Context := Asyncio.AsyncErrorContext(
              'Cancelling a future failed', E);
            Asyncio.AsyncAddText(Context, 'future',
              Entries[I].Fut.Repr);
            FLoop.CallExceptionHandler(Context);
          end;
      end;
  end;
  { wait until all the cancelled overlapped operations complete: do not
    go out with running overlapped operations, to prevent a crash; tell
    about the progress every second }
  StartTime := SocketX.MonotonicNs * 1e-9;
  NextMsg := StartTime + 1;
  while Length(FCache) > 0 do
  begin
    Now := SocketX.MonotonicNs * 1e-9;
    if NextMsg <= Now then
    begin
      LogDebug(Repr + ' is running after closing for ' +
        FormatX.FormatFloatFixed(Now - StartTime, 1, False) + ' seconds');
      NextMsg := Now + 1;
    end;
    { handle a few events, or time out }
    Poll(1);
  end;
  FResults := nil;
  c_CloseHandle(FIocp);
  FIocp := 0;
end;

{ ---- TAsyncProactorLoop ---- }

constructor TAsyncProactorLoop.Create;
begin
  { the inherited constructor calls MakeSelector and WatchSelf, which
    do nothing here }
  inherited Create;
  FProactor := TIocpProactor.Create;
  LogDebug('Using proactor: IocpProactor');
  ProactorOf(Self).SetLoop(Self);
end;

destructor TAsyncProactorLoop.Destroy;
begin
  try
    inherited Destroy;
  finally
    FSelfReadingFuture := nil;
    FSelfReadKeep := nil;
    FSelfReadOp := nil;
    FAcceptFutures := nil;
    FProactor.Free;
    FProactor := nil;
  end;
end;

function TAsyncProactorLoop.ClassText: string;
begin
  Result := 'ProactorEventLoop';
end;

{ no selector; the proactor waits for the completions }
procedure TAsyncProactorLoop.MakeSelector;
begin
end;

{ the self pipe is read through the proactor, from RunForever }
procedure TAsyncProactorLoop.WatchSelf;
begin
end;

function TAsyncProactorLoop.SelectEvents(Timeout: Double;
  HasTimeout: Boolean): TSelectorReadyArray;
begin
  { the proactor gives the futures that completed, and their callbacks
    are already queued; there are no descriptors to watch, as
    _process_events of BaseProactorEventLoop does nothing }
  if HasTimeout then
    ProactorOf(Self).Select(Timeout)
  else
    ProactorOf(Self).Select(ASYNC_NONE);
  Result := nil;
end;

{$PUSH}{$WARN 5024 OFF}{$WARN 5033 OFF}
function TAsyncProactorLoop.SetEvents(Fd, Event: Integer;
  const Fn: IAsyncCallable): IAsyncHandle;
begin
  Result := nil;
  NotImplemented;
end;
{$POP}

procedure TAsyncProactorLoop.RunForever;
var
  Op: TProactorOp;
  Keep: IInterface;
begin
  try
    if FSelfReadingFuture <> nil then
      raise EPyAssertionError.Create('');
    { the first read of the self pipe }
    CallCallable(TAsyncMethodCallable.Create(@LoopSelfReading,
      'BaseProactorEventLoop._loop_self_reading'), nil);
    inherited RunForever;
  finally
    if FSelfReadingFuture <> nil then
    begin
      { the read of the self pipe always uses the port, so even
        cancelled the message of the port must be received, so that the
        kernel does not hold the memory; unregister only when the I/O
        is complete in all respects }
      Op := nil;
      Keep := nil;
      if FSelfReadingFuture.Impl is TOverlappedFuture then
      begin
        Op := TOverlappedFuture(FSelfReadingFuture.Impl).FOp;
        if Op <> nil then
          Keep := Op;
      end;
      FSelfReadingFuture.Cancel;
      if (Op <> nil) and not Op.Ov.Pending then
        ProactorOf(Self).Unregister(Op);
      FSelfReadingFuture := nil;
      FSelfReadOp := nil;
      FSelfReadKeep := nil;
      Keep := nil;
    end;
  end;
end;

{ _loop_self_reading }
procedure TAsyncProactorLoop.LoopSelfReading(const Fut: IAsyncFuture);
var
  F: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
  Data: RawByteString;
  I: Integer;
  Context: TAsyncErrorContext;
begin
  try
    if Fut <> nil then
      { may raise }
      Fut.GetResult;
    if FSelfReadingFuture <> Fut then
      { when this callback was scheduled, the future was assigned to
        FSelfReadingFuture; if it is not there now, something tried to
        cancel the loop while this callback was still in the queue; stop
        here instead of scheduling a new round }
      Exit;
    if Fut <> nil then
    begin
      { the bytes that came in; zero only wakes the loop, any other byte
        is the number of a signal, as ReadFromSelf handles it }
      if FSelfReadOp <> nil then
      begin
        Data := TProactorOp(FSelfReadOp).Data;
        for I := 1 to Length(Data) do
          if Data[I] <> #0 then
            HandleSignal(Ord(Data[I]));
      end;
    end;
    F := ProactorOf(Self).Recv(THandle(SSock.Fileno), True,
      SELF_READ_SIZE, Op, Keep);
  except
    on E: EAsyncCancelledError do
      { CloseSelfPipe was called; stop waiting for data }
      Exit;
    on E: Exception do
    begin
      { SystemExit and KeyboardInterrupt go through }
      if Asyncio.AsyncIsBaseError(E) then
        raise;
      Context := Asyncio.AsyncErrorContext(
        'Error on reading from the event loop self pipe', E);
      Asyncio.AsyncAddText(Context, 'loop', Repr);
      CallExceptionHandler(Context);
      Exit;
    end;
  end;
  FSelfReadOp := Op;
  FSelfReadKeep := Keep;
  FSelfReadingFuture := F;
  F.AddDoneCallback(@LoopSelfReading);
end;

{ _close_self_pipe }
procedure TAsyncProactorLoop.CloseSelfPipe;
begin
  if FSelfReadingFuture <> nil then
  begin
    FSelfReadingFuture.Cancel;
    FSelfReadingFuture := nil;
  end;
  FSelfReadKeep := nil;
  FSelfReadOp := nil;
  { other threads may be writing to the socket just now }
  CloseSelfSockets;
end;

{ _stop_accept_futures }
procedure TAsyncProactorLoop.StopAcceptFutures;
var
  I: Integer;
begin
  for I := 0 to High(FAcceptFutures) do
    FAcceptFutures[I].Cancel;
  FAcceptFutures := nil;
end;

procedure TAsyncProactorLoop.Close;
begin
  if IsRunning then
    raise EPyRuntimeError.Create('Cannot close a running event loop');
  if IsClosed then
    Exit;
  { these may schedule callbacks, so they run before the inherited
    close, which forbids them }
  StopAcceptFutures;
  CloseSelfPipe;
  if FProactor <> nil then
    TIocpProactor(FProactor).Close;
  inherited Close;
end;

{$PUSH}{$WARN 5024 OFF}{$WARN 5033 OFF}
function TAsyncProactorLoop.AddReader(Fd: Integer;
  const Fn: TAsyncFn): IAsyncHandle;
begin
  Result := nil;
  NotImplemented;
end;

function TAsyncProactorLoop.RemoveReader(Fd: Integer): Boolean;
begin
  Result := False;
  NotImplemented;
end;

function TAsyncProactorLoop.AddWriter(Fd: Integer;
  const Fn: TAsyncFn): IAsyncHandle;
begin
  Result := nil;
  NotImplemented;
end;

function TAsyncProactorLoop.RemoveWriter(Fd: Integer): Boolean;
begin
  Result := False;
  NotImplemented;
end;
{$POP}

function TAsyncProactorLoop.SockRecv(Sock: TPySocket;
  N: SizeInt): RawByteString;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Fut := ProactorOf(Self).Recv(THandle(Sock.Fileno), True, LongWord(N),
    Op, Keep);
  Asyncio.Await(Fut);
  Result := Op.Data;
end;

function TAsyncProactorLoop.SockRecvInto(Sock: TPySocket; Buf: PByte;
  Count: SizeInt): SizeInt;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
  N: SizeInt;
begin
  { there is no recv_into: the data goes into the string of the op and
    is copied here, after the await, because after a cancel the kernel
    may still write and the caller may have freed the buffer }
  Fut := ProactorOf(Self).Recv(THandle(Sock.Fileno), True,
    LongWord(Count), Op, Keep);
  Asyncio.Await(Fut);
  N := Length(Op.Data);
  if N > Count then
    N := Count;
  if N > 0 then
    Move(PByte(Op.Data)^, Buf^, N);
  Result := N;
end;

function TAsyncProactorLoop.SockRecvFrom(Sock: TPySocket; N: SizeInt;
  out Addr: TSockAddress): RawByteString;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Fut := ProactorOf(Self).RecvFrom(Sock, LongWord(N), Op, Keep);
  Asyncio.Await(Fut);
  Addr := Op.Addr;
  Result := Op.Data;
end;

function TAsyncProactorLoop.SockRecvFromInto(Sock: TPySocket; Buf: PByte;
  Count: SizeInt; out Addr: TSockAddress): SizeInt;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
  N: SizeInt;
begin
  Fut := ProactorOf(Self).RecvFrom(Sock, LongWord(Count), Op, Keep);
  Asyncio.Await(Fut);
  Addr := Op.Addr;
  N := Length(Op.Data);
  if N > Count then
    N := Count;
  if N > 0 then
    Move(PByte(Op.Data)^, Buf^, N);
  Result := N;
end;

procedure TAsyncProactorLoop.SockSendAll(Sock: TPySocket;
  const Data: RawByteString);
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Fut := ProactorOf(Self).Send(THandle(Sock.Fileno), True, Data, Op,
    Keep);
  Asyncio.Await(Fut);
end;

function TAsyncProactorLoop.SockSendTo(Sock: TPySocket;
  const Data: RawByteString; const Addr: TSockAddress): SizeInt;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Fut := ProactorOf(Self).SendTo(Sock, Data, Addr, Op, Keep);
  Asyncio.Await(Fut);
  Result := Op.Count;
end;

procedure TAsyncProactorLoop.SockConnect(Sock: TPySocket;
  const Addr: TSockAddress);
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  { no name is resolved here, and the debug check is only here, as in
    Python }
  if Debug and (Sock.GetTimeout <> 0) then
    raise EPyValueError.Create('the socket must be non-blocking');
  Fut := ProactorOf(Self).Connect(Sock, Addr, Op, Keep);
  Asyncio.Await(Fut);
end;

function TAsyncProactorLoop.SockAccept(Sock: TPySocket;
  out Addr: TSockAddress): TPySocket;
var
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Fut := ProactorOf(Self).Accept(Sock, Op, Keep);
  Asyncio.Await(Fut);
  Addr := Op.Addr;
  Result := Op.Conn;
  { the caller owns the socket from here on }
  Op.Conn := nil;
end;

{ _sock_sendfile_native }
function TAsyncProactorLoop.SendfileNative(Sock: TPySocket;
  AFile: TBinaryIOBase; Offset, Count: Int64): Int64;
var
  Handle: THandle;
  FSize, Block, EndPos, Cap: Int64;
  Fut: IAsyncFuture;
  Op: TProactorOp;
  Keep: IInterface;
begin
  Handle := 0;
  try
    { Fileno gives a Windows handle in this library }
    Handle := THandle(AFile.Fileno);
  except
    on E: EPyUnsupportedOperation do
      raise EAsyncSendfileNotAvailableError.Create('not a regular file');
  end;
  if not c_GetFileSizeEx(Handle, FSize) then
    raise EAsyncSendfileNotAvailableError.Create('not a regular file');
  Block := Count;
  { no count: the whole file }
  if Count <= 0 then
    Block := FSize;
  if Block = 0 then
    Exit(0);
  if Block > $FFFFFFFF then
    Block := $FFFFFFFF;
  Cap := Block;
  if Count > 0 then
  begin
    EndPos := Offset + Count;
    if EndPos > FSize then
      EndPos := FSize;
  end
  else
    EndPos := FSize;
  if Offset > FSize then
    Offset := FSize;
  Result := 0;
  try
    while True do
    begin
      Block := EndPos - Offset;
      if Block > Cap then
        Block := Cap;
      if Block <= 0 then
        Exit;
      Fut := ProactorOf(Self).SendFile(Sock, Handle, Offset, Block, Op,
        Keep);
      Asyncio.Await(Fut);
      Inc(Offset, Block);
      Inc(Result, Block);
    end;
  finally
    { leave the file behind the last byte that was sent }
    if Result > 0 then
      AFile.Seek(Offset);
  end;
end;

{$PUSH}{$WARN 5024 OFF}{$WARN 5033 OFF}
function TAsyncProactorLoop.StartServingPipe(const Factory: IAsyncFactory;
  const Address: string): IAsyncPipeServer;
begin
  Result := nil;
  NotImplemented;
end;

procedure TAsyncProactorLoop.CreatePipeConnection(
  const Factory: IAsyncFactory; const Address: string;
  out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
begin
  Transport := nil;
  Protocol := nil;
  NotImplemented;
end;

procedure AsyncWinPipe(out ReadEnd, WriteEnd: Integer; OverlappedRead,
  OverlappedWrite, Duplex: Boolean);
begin
  ReadEnd := 0;
  WriteEnd := 0;
  NotImplemented;
end;
{$POP}

{$ENDIF}
