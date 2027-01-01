{ reduction.py and resource_sharer.py: handles on their way to a process
  that runs already }

{$IF DEFINED(LINUX) OR DEFINED(WINDOWS)}
  {$DEFINE HAVE_SEND_HANDLE}
{$ENDIF}

{$IFDEF HAVE_SEND_HANDLE}
type
  { a copy of a descriptor, on Windows of a socket, until somebody asks for
    it }
  TSharedResource = record
    Key: Int64;
    {$IFDEF WINDOWS}
    Copy_: TPySocket;
    {$ELSE}
    Copy_: LongInt;
    {$ENDIF}
  end;

  { _ResourceSharer: a thread that hands out the copies }
  TResourceSharer = class(TMpObject)
  private
    FLock: TThrLock;
    FKey: Int64;
    FCache: array of TSharedResource;
    FListener: TMpListener;
    FAddress: TPickleValue;
    FThread: TThrThread;
    FBusy: Boolean;
    procedure Start;
    procedure Serve;
    { False if it asked for the end }
    function ServeClient(C: TMpConnection): Boolean;
    procedure ClearCache;
    function Take(Key: Int64): TSharedResource;
  protected
    procedure AfterFork; override;
  public
    constructor Create;
    destructor Destroy; override;
    { gives the address and the number under which it is kept }
    function Register_(const R: TSharedResource): TPickleValue;
    procedure Stop(Timeout: Double);
    { lets the thread finish with a client, so that it does not need memory
      while the program ends }
    procedure Settle;
  end;

var
  Sharer: TResourceSharer = nil;

{ ---- a handle over a connection ---- }

{$IFDEF LINUX}
procedure MpSendHandle(C: TMpConnection; Handle: TMpHandle;
  DestinationPid: Integer);
var
  S: TPySocket;
begin
  C.CheckClosed;
  { the system needs no process for it }
  if DestinationPid < 0 then
    raise EPyValueError.Create('invalid process id');
  S := SocketX.FromFd(C.Fileno, AF_UNIX, SOCK_STREAM);
  try
    SendDescriptors(S, [LongInt(Handle)]);
  finally
    S.Free;
  end;
end;

function MpRecvHandle(C: TMpConnection): TMpHandle;
var
  S: TPySocket;
begin
  C.CheckClosed;
  S := SocketX.FromFd(C.Fileno, AF_UNIX, SOCK_STREAM);
  try
    Result := RecvDescriptors(S, 1)[0];
  finally
    S.Free;
  end;
end;
{$ELSE}
{ a copy of a handle of the process Source for the process Target }
function CopyHandle(Source, Target: Integer; Handle: TMpHandle;
  Options: DWORD): TMpHandle;
const
  PROCESS_DUP_HANDLE_ = $40;
var
  P, Q, H: THandle;

  function ProcessOf(Id: Integer): THandle;
  begin
    if Id = CurrentPid then
      Exit(GetCurrentProcess);
    Result := OpenProcess(PROCESS_DUP_HANDLE_, False, Id);
    if Result = 0 then
      RaiseLastError;
  end;

begin
  H := 0;
  P := ProcessOf(Source);
  Q := ProcessOf(Target);
  try
    if not DuplicateHandle(P, THandle(Handle), Q, @H, 0, False,
      DUPLICATE_SAME_ACCESS or Options) then
      RaiseLastError;
  finally
    if Source <> CurrentPid then
      CloseHandle(P);
    if Target <> CurrentPid then
      CloseHandle(Q);
  end;
  Result := TMpHandle(H);
end;

{ DupHandle: the number, and the process in which it is good }
function DupHandleState(Handle: TMpHandle; Pid: Integer): TPickleValue;
begin
  Result := MpArgs([Int64(CopyHandle(CurrentPid, Pid, Handle, 0)), Pid]);
end;

{ DupHandle.detach }
function DetachHandle(const State: TPickleValue): TMpHandle;
begin
  Result := MpInt(State.Items[0]);
  { not made for us, so take it out of the other process }
  if MpInt(State.Items[1]) <> CurrentPid then
    Result := CopyHandle(MpInt(State.Items[1]), CurrentPid, Result,
      DUPLICATE_CLOSE_SOURCE);
end;

procedure MpSendHandle(C: TMpConnection; Handle: TMpHandle;
  DestinationPid: Integer);
begin
  C.Send(DupHandleState(Handle, DestinationPid));
end;

function MpRecvHandle(C: TMpConnection): TMpHandle;
begin
  Result := DetachHandle(C.Recv);
end;
{$ENDIF}

{ ---- the thread that hands them out ---- }

constructor TResourceSharer.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
  { a child must not hand out what belongs to its parent }
  WatchForks;
end;

destructor TResourceSharer.Destroy;
begin
  ClearCache;
  FLock.Free;
  inherited Destroy;
end;

procedure CloseResource(const R: TSharedResource);
begin
  {$IFDEF WINDOWS}
  R.Copy_.Free;
  {$ELSE}
  fpClose(R.Copy_);
  {$ENDIF}
end;

procedure TResourceSharer.ClearCache;
var
  I: Integer;
begin
  for I := 0 to High(FCache) do
    CloseResource(FCache[I]);
  FCache := nil;
end;

procedure TResourceSharer.AfterFork;
begin
  ClearCache;
  { the thread is not here, and the listener is that of the parent }
  FLock := TThrLock.Create;
  FListener := nil;
  FThread := nil;
  FAddress := PickleNone;
end;

procedure TResourceSharer.Start;
begin
  Debug('starting listener and thread for sending handles');
  FListener := TMpListener.Create(PickleNone, '', 128,
    MpCurrentProcess.Authkey);
  FAddress := FListener.Address;
  FThread := TThrThread.CreateTarget(@Serve, '', tdTrue, '_serve');
  FBusy := True;
  FThread.Start;
end;

function TResourceSharer.Register_(const R: TSharedResource): TPickleValue;
begin
  FLock.Acquire;
  try
    if FListener = nil then
      Start;
    Inc(FKey);
    SetLength(FCache, Length(FCache) + 1);
    FCache[High(FCache)] := R;
    FCache[High(FCache)].Key := FKey;
    Result := MpArgs([@FAddress, FKey]);
  finally
    FLock.Release;
  end;
end;

function TResourceSharer.Take(Key: Int64): TSharedResource;
var
  I: Integer;
begin
  FLock.Acquire;
  try
    for I := 0 to High(FCache) do
      if FCache[I].Key = Key then
      begin
        Result := FCache[I];
        { each can only be fetched once }
        Delete(FCache, I, 1);
        Exit;
      end;
  finally
    FLock.Release;
  end;
  raise EPyKeyError.Create(IntToStr(Key));
end;

function TResourceSharer.ServeClient(C: TMpConnection): Boolean;
var
  Msg: TPickleValue;
  R: TSharedResource;
  Pid: Integer;
begin
  Msg := C.Recv;
  Result := Msg.Kind <> pkNone;
  if not Result then
    { somebody calls Stop }
    Exit;
  Pid := MpInt(Msg.Items[1]);
  R := Take(MpInt(Msg.Items[0]));
  try
    {$IFDEF WINDOWS}
    { made for that process alone }
    C.SendBytes(R.Copy_.Share(Pid));
    {$ELSE}
    MpSendHandle(C, R.Copy_, Pid);
    {$ENDIF}
  finally
    CloseResource(R);
  end;
end;

procedure TResourceSharer.Serve;
var
  C: TMpConnection;
  {$IFDEF UNIX}
  All: TSigSet;
  {$ENDIF}
begin
  {$IFDEF UNIX}
  { signals are for the other threads }
  fpSigFillSet(All);
  fpSigProcMask(SIG_BLOCK, @All, nil);
  {$ENDIF}
  while True do
    try
      FBusy := False;
      C := FListener.Accept;
      FBusy := True;
      try
        if not ServeClient(C) then
          Break;
      finally
        C.Free;
      end;
    except
      on E: Exception do
      begin
        if Exiting then
          Break;
        { one client without success does not stop it }
        PrintExc(E);
      end;
    end;
end;

procedure TResourceSharer.Settle;
var
  I: Integer;
begin
  { at most a second: a client may hang }
  for I := 1 to 1000 do
  begin
    ReadWriteBarrier;
    if (FThread = nil) or not FBusy then
      Exit;
    Sleep(1);
  end;
end;

procedure TResourceSharer.Stop(Timeout: Double);
var
  C: TMpConnection;
begin
  FLock.Acquire;
  try
    if FListener = nil then
      Exit;
    C := MpClient(FAddress, '', MpCurrentProcess.Authkey);
    try
      C.Send(PickleNone);
    finally
      C.Free;
    end;
    FThread.Join(Timeout);
    if FThread.IsAlive then
      LogIt(MP_SUBWARNING, '_ResourceSharer thread did not stop when asked')
    else
      FreeAndNil(FThread);
    FThread := nil;
    FreeAndNil(FListener);
    FAddress := PickleNone;
    ClearCache;
  finally
    FLock.Release;
  end;
end;

{ the connection over which the resource comes }
function SharerConnection(const Ident: TPickleValue): TMpConnection;
begin
  Result := MpClient(Ident.Items[0], '', MpCurrentProcess.Authkey);
  Result.Send(MpArgs([@Ident.Items[1], CurrentPid]));
end;

function TheSharer: TResourceSharer;
begin
  EnterCriticalSection(SharerLock);
  if Sharer = nil then
    Sharer := TResourceSharer.Create;
  Result := Sharer;
  LeaveCriticalSection(SharerLock);
end;

{$IFDEF LINUX}
{ DupFd }
function DupFdState(Fd: LongInt): TPickleValue;
var
  R: TSharedResource;
begin
  if SpawningPopen <> nil then
    { the new process gets the descriptor itself }
    Exit(PickleInt(SpawningPopen.DuplicateForChild(Fd)));
  R.Key := 0;
  R.Copy_ := fpDup(Fd);
  if R.Copy_ < 0 then
    raise PyOSError(fpGetErrno);
  SetCloseOnExec(R.Copy_);
  Result := TheSharer.Register_(R);
end;

{ DupFd.detach }
function DetachFd(const State: TPickleValue): LongInt;
var
  C: TMpConnection;
begin
  if State.Kind = pkInt then
    Exit(InheritedHandle(MpInt(State)));
  C := SharerConnection(State);
  try
    Result := MpRecvHandle(C);
  finally
    C.Free;
  end;
end;
{$ELSE}
{ DupSocket }
function DupSocketState(S: TPySocket): TPickleValue;
var
  R: TSharedResource;
begin
  R.Key := 0;
  R.Copy_ := S.Dup;
  Result := TheSharer.Register_(R);
end;

{ DupSocket.detach }
function DetachSocket(const State: TPickleValue): TPySocket;
var
  C: TMpConnection;
begin
  C := SharerConnection(State);
  try
    Result := FromShare(C.RecvBytes);
  finally
    C.Free;
  end;
end;
{$ENDIF}
{$ENDIF}

procedure SettleSharer;
begin
  {$IFDEF HAVE_SEND_HANDLE}
  if Sharer <> nil then
    Sharer.Settle;
  {$ENDIF}
end;

procedure MpStopSharer(Timeout: Double);
begin
  {$IFDEF HAVE_SEND_HANDLE}
  if Sharer <> nil then
    Sharer.Stop(Timeout);
  {$ELSE}
  if Timeout < 0 then
    Exit;
  {$ENDIF}
end;

{ ---- connections ---- }

{$IFNDEF HAVE_SEND_HANDLE}
procedure CannotSend;
begin
  raise EPyValueError.Create('SCM_RIGHTS appears not to be available');
end;

procedure MpSendHandle(C: TMpConnection; Handle: TMpHandle;
  DestinationPid: Integer);
begin
  CannotSend;
end;

function MpRecvHandle(C: TMpConnection): TMpHandle;
begin
  CannotSend;
  Result := -1;
end;
{$ENDIF}

function TMpConnection.GetState: TPickleValue;
var
  H: TPickleValue;
begin
  CheckClosed;
  {$IFDEF LINUX}
  H := DupFdState(FHandle);
  {$ELSE}
  if SpawningPopen = nil then
    {$IFDEF WINDOWS}
    { the other process takes the copy out of this one }
    H := DupHandleState(FHandle, CurrentPid)
    {$ELSE}
    CannotSend
    {$ENDIF}
  else
    { the child gets its own number for it }
    H := PickleInt(SpawningPopen.DuplicateForChild(FHandle));
  {$ENDIF}
  Result := MpArgs([@H, FReadable, FWritable]);
end;

procedure TMpConnection.SetState(const State: TPickleValue);
begin
  FClosed := True;
  {$IFDEF LINUX}
  FHandle := DetachFd(State.Items[0]);
  {$ELSE}
  {$IFDEF WINDOWS}
  if State.Items[0].Kind = pkTuple then
    FHandle := DetachHandle(State.Items[0])
  else
  {$ENDIF}
    FHandle := InheritedHandle(MpInt(State.Items[0]));
  {$ENDIF}
  FReadable := State.Items[1].BoolValue;
  FWritable := State.Items[2].BoolValue;
  FClosed := False;
end;

{$IFDEF WINDOWS}
function TMpStreamConnection.GetState: TPickleValue;
var
  S: TPySocket;
  H: TPickleValue;
begin
  CheckClosed;
  { a socket is not like other handles }
  S := TPySocket.CreateFd(FHandle);
  try
    H := DupSocketState(S);
  finally
    S.Detach;
    S.Free;
  end;
  Result := MpArgs([@H, FReadable, FWritable]);
end;

procedure TMpStreamConnection.SetState(const State: TPickleValue);
var
  S: TPySocket;
begin
  FClosed := True;
  S := DetachSocket(State.Items[0]);
  try
    FHandle := S.Detach;
  finally
    S.Free;
  end;
  FReadable := State.Items[1].BoolValue;
  FWritable := State.Items[2].BoolValue;
  FClosed := False;
end;
{$ENDIF}

{ ---- sockets ---- }

constructor TMpSocket.Create(ASocket: TPySocket; AOwned: Boolean);
begin
  inherited Create;
  FSocket := ASocket;
  FOwned := AOwned;
end;

destructor TMpSocket.Destroy;
begin
  if FOwned then
    FSocket.Free;
  inherited Destroy;
end;

function TMpSocket.Detach: TPySocket;
begin
  Result := FSocket;
  FOwned := False;
end;

function TMpSocket.PyType: string;
begin
  Result := 'socket';
end;

function TMpSocket.Repr: string;
begin
  Result := FSocket.Repr;
end;

{$IFDEF HAVE_SEND_HANDLE}
function TMpSocket.GetState: TPickleValue;
var
  H: TPickleValue;
begin
  {$IFDEF LINUX}
  H := DupFdState(FSocket.Fileno);
  {$ELSE}
  H := DupSocketState(FSocket);
  {$ENDIF}
  Result := MpArgs([@H, FSocket.Family, FSocket.Kind, FSocket.Proto]);
end;

procedure TMpSocket.SetState(const State: TPickleValue);
begin
  {$IFDEF LINUX}
  FSocket := TPySocket.CreateFd(DetachFd(State.Items[0]),
    MpInt(State.Items[1]), MpInt(State.Items[2]), MpInt(State.Items[3]));
  {$ELSE}
  FSocket := DetachSocket(State.Items[0]);
  {$ENDIF}
  FOwned := True;
end;
{$ENDIF}
