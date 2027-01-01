{ forkserver.py and popen_forkserver.py: a process that has only one thread
  and forks itself for each new process }

{$IFDEF LINUX}
const
  MAXFDS_TO_SEND = 256;

type
  TFds = array of LongInt;

{ ---- descriptors over a socket ---- }

procedure SendDescriptors(S: TPySocket; const Fds: array of LongInt);
var
  Msg: TByteArray;
begin
  { one byte has to go with them, so it is their number }
  Msg := [Byte(Length(Fds))];
  SendFds(S, [Msg], Fds);
end;

function RecvDescriptors(S: TPySocket; Size: Integer): TFds;
var
  Msg: TByteArray;
  Got: TFdArray;
  Flags, I: Integer;
  Addr: TSockAddress;
begin
  Msg := RecvFds(S, 1, Size, Got, Flags, Addr);
  if (Msg = nil) and (Got = nil) then
    raise EPyEOFError.Create('');
  if Got = nil then
    raise EPyRuntimeError.Create('received 0 items of ancdata');
  if Length(Got) mod 256 <> Msg[0] then
    raise EPyAssertionError.Create(Format('Len is %d but msg[0] is %d',
      [Length(Got), Msg[0]]));
  Result := nil;
  SetLength(Result, Length(Got));
  for I := 0 to High(Got) do
  begin
    Result[I] := Got[I];
    SetCloseOnExec(Got[I]);
  end;
end;

{ ---- numbers in a pipe ---- }

procedure WriteSigned(Fd: LongInt; N: Int64);
var
  Done, Size: SizeInt;
begin
  Done := 0;
  while Done < SizeOf(N) do
  begin
    Size := fpWrite(Fd, PByte(@N)[Done], SizeOf(N) - Done);
    if Size >= 0 then
      Inc(Done, Size)
    else if fpGetErrno <> ESysEINTR then
      raise PyOSError(fpGetErrno);
  end;
end;

function ReadSigned(Fd: LongInt): Int64;
var
  Done, Size: SizeInt;
begin
  Result := 0;
  Done := 0;
  while Done < SizeOf(Result) do
  begin
    Size := fpRead(Fd, PByte(@Result)[Done], SizeOf(Result) - Done);
    if Size > 0 then
      Inc(Done, Size)
    else if Size = 0 then
      raise EPyEOFError.Create('unexpected EOF')
    else if fpGetErrno <> ESysEINTR then
      raise PyOSError(fpGetErrno);
  end;
end;

{ ---- the side of the clients ---- }

procedure StartForkServer;
var
  Listener: TPySocket;
  Address, Exe: string;
  AliveR, AliveW, Status: LongInt;
  Args: TStringArray;
  I: Integer;
begin
  MpTrackerEnsureRunning;
  if ForkServerPid > 0 then
  begin
    { does it still run }
    if fpWaitPid(ForkServerPid, Status, WNOHANG) = 0 then
      Exit;
    fpClose(ForkServerAlive);
    ForkServerPid := 0;
    ForkServerAlive := -1;
    ForkServerAddress := '';
  end;
  Listener := TPySocket.Create(AF_UNIX, SOCK_STREAM);
  try
    Address := MpText(ArbitraryAddress('AF_UNIX'));
    Listener.Bind(UnixAddr(Address));
    { nobody else may use it }
    fpChmod(Address, &600);
    Listener.Listen;
    { each client has the end that writes, so the server sees when the last
      one has gone }
    OpenPipe(AliveR, AliveW);
    Exe := MpGetExecutable;
    Args := [Exe, FORKSERVER_OPTION, IntToStr(Listener.Fileno),
      IntToStr(AliveR)];
    for I := 0 to High(Preload) do
      Insert(Preload[I], Args, Length(Args));
    try
      ForkServerPid := SpawnPassFds(Exe, Args, [Listener.Fileno, AliveR]);
    except
      fpClose(AliveW);
      fpClose(AliveR);
      raise;
    end;
    fpClose(AliveR);
    ForkServerAddress := Address;
    ForkServerAlive := AliveW;
  finally
    Listener.Free;
  end;
end;

{ makes sure that there is one for this process }
procedure MpForkserverEnsureRunning;
begin
  EnterCriticalSection(ForkServerLock);
  try
    StartForkServer;
  finally
    LeaveCriticalSection(ForkServerLock);
  end;
end;

{ asks the server for a new process, which gets Fds; StatusR gives its pid
  and later its exit code, and DataW takes its work }
procedure ConnectToNewProcess(const Fds: array of LongInt; out StatusR,
  DataW: LongInt);
var
  Client: TPySocket;
  ChildR, ChildW, I: LongInt;
  All: TFds;
begin
  MpForkserverEnsureRunning;
  if Length(Fds) + 4 >= MAXFDS_TO_SEND then
    raise EPyValueError.Create('too many fds');
  Client := TPySocket.Create(AF_UNIX, SOCK_STREAM);
  try
    Client.Connect(UnixAddr(ForkServerAddress));
    OpenPipe(StatusR, ChildW);
    OpenPipe(ChildR, DataW);
    try
      All := [ChildR, ChildW, ForkServerAlive, MpTrackerGetFd];
      for I := 0 to High(Fds) do
        Insert(Fds[I], All, Length(All));
      try
        SendDescriptors(Client, All);
      except
        fpClose(StatusR);
        fpClose(DataW);
        raise;
      end;
    finally
      fpClose(ChildR);
      fpClose(ChildW);
    end;
  finally
    Client.Free;
  end;
end;

procedure TMpPopen.LaunchForkserver(P: TMpProcess);
var
  Data: TByteArray;
  R, W: LongInt;
  Pipe: TMpStreamConnection;
begin
  IgnoreSigPipe;
  FForkserver := True;
  { so that objects know for whom they are pickled }
  SpawningPopen := Self;
  try
    Data := MpDumps(SpawnData(P));
  finally
    SpawningPopen := nil;
  end;
  ConnectToNewProcess(FFds, R, W);
  FSentinel := R;
  FOther := W;
  { the child waits for its work }
  Pipe := TMpStreamConnection.Create(FOther, False);
  try
    Pipe.SendBytes(Data);
  finally
    { the pipe itself stays open until the end of the process }
    Pipe.FClosed := True;
    Pipe.Free;
  end;
  { the server sends it as soon as it has forked }
  FPid := ReadSigned(FSentinel);
end;

function TMpPopen.WaitForkserver(Timeout: Double): Boolean;
var
  Box: TMpHandleBox;
  Ready: Boolean;
begin
  if FHasReturnCode then
    Exit(True);
  Box := TMpHandleBox.Create(FSentinel);
  try
    Ready := MpWait([Box], Timeout) <> nil;
  finally
    Box.Free;
  end;
  { another thread may have read it in the meantime }
  if Ready and not FHasReturnCode then
  begin
    try
      FReturnCode := ReadSigned(FSentinel);
    except
      { the server itself was killed }
      on E: Exception do
        FReturnCode := 255;
    end;
    FHasReturnCode := True;
  end;
  Result := FHasReturnCode;
end;

{ ---- the server ---- }

var
  { the end of the pipe that tells of ended children }
  SignalW: LongInt = -1;

procedure ChildHasEnded(Sig: LongInt); cdecl;
var
  B: Byte;
  Err: LongInt;
begin
  Err := fpGetErrno;
  B := Sig;
  fpWrite(SignalW, B, 1);
  fpSetErrno(Err);
end;

{ the work of a process that the server has forked; does not come back }
procedure ServeOne(ChildR: LongInt; const Fds: TFds);
var
  P: TMpProcess;
  Pipe: TMpStreamConnection;
  Code, I: Integer;
begin
  Code := 1;
  try
    fpSignal(SIGCHLD, SignalHandler(SIG_DFL));
    fpSignal(SIGINT, SignalHandler(SIG_DFL));
    ForkServerAlive := Fds[2];
    { it did not start this tracker, and must not wait for it }
    TrackerFd := Fds[3];
    TrackerPid := 0;
    ForkServerPid := 0;
    SetLength(InheritedFds, Length(Fds) - 4);
    for I := 0 to High(InheritedFds) do
      InheritedFds[I] := Fds[4 + I];
    Inheriting := True;
    Pipe := TMpStreamConnection.Create(ChildR, True, False);
    P := PrepareSpawned(Pipe.RecvBytes);
    Inheriting := False;
    { it becomes readable when the parent has ended }
    Pipe.FClosed := True;
    Pipe.Free;
    Code := P.Bootstrap(ChildR);
  except
    on E: Exception do
      PrintExc(E);
  end;
  FlushStreams;
  c_exit(Code);
end;

type
  TServed = record
    Pid: TPid;
    Fd: LongInt;
  end;

{ main }
procedure RunForkServer;
var
  Listener, Client: TPySocket;
  Served: array of TServed;
  AliveR, SignalR, Status, I: LongInt;
  Poll: array[0..2] of TPollFd;
  Buf: array[0..1023] of Byte;
  Fds: TFds;
  Pid: TPid;
  Code: Int64;

  procedure Tell(Fd: LongInt; N: Int64);
  begin
    try
      WriteSigned(Fd, N);
    except
      { the client has gone }
      on E: EPyBrokenPipeError do
        ;
    end;
  end;

begin
  Listener := TPySocket.CreateFd(StrToInt(ParamStr(2)), AF_UNIX,
    SOCK_STREAM);
  AliveR := StrToInt(ParamStr(3));
  { what the programs want to have done once for all processes }
  for I := 4 to ParamCount do
    try
      CallIt(FunctionOf(PickleStr(ParamStr(I))), PickleTuple, PickleDict);
    except
      { as a module that cannot be imported }
      on E: EPyAttributeError do
        ;
    end;
  Inheriting := False;
  CloseStdin;
  IgnoreSigPipe;
  OpenPipe(SignalR, SignalW);
  fpFcntl(SignalR, F_SETFL, O_NONBLOCK);
  fpFcntl(SignalW, F_SETFL, O_NONBLOCK);
  fpSignal(SIGCHLD, SignalHandler(@ChildHasEnded));
  { ctrl-C is for the programs }
  fpSignal(SIGINT, SignalHandler(SIG_IGN));
  ForkServerAddress := Listener.GetSockName.Path;
  Served := nil;
  Poll[0].fd := Listener.Fileno;
  Poll[1].fd := AliveR;
  Poll[2].fd := SignalR;
  for I := 0 to 2 do
    Poll[I].events := POLLIN;
  repeat
    for I := 0 to 2 do
      Poll[I].revents := 0;
    if fpPoll(@Poll[0], 3, -1) < 0 then
    begin
      if fpGetErrno = ESysEINTR then
        Continue;
      raise PyOSError(fpGetErrno);
    end;
    if Poll[1].revents <> 0 then
      { no client is left }
      Break;
    if Poll[2].revents <> 0 then
    begin
      while fpRead(SignalR, Buf, SizeOf(Buf)) > 0 do
        ;
      { one signal can stand for more than one child }
      repeat
        Pid := fpWaitPid(-1, Status, WNOHANG);
        if Pid <= 0 then
          Break;
        for I := High(Served) downto 0 do
          if Served[I].Pid = Pid then
          begin
            if wifexited(Status) then
              Code := wexitstatus(Status)
            else
              Code := -wtermsig(Status);
            Tell(Served[I].Fd, Code);
            fpClose(Served[I].Fd);
            Delete(Served, I, 1);
          end;
      until False;
    end;
    if Poll[0].revents <> 0 then
    begin
      Client := Listener.Accept;
      try
        Fds := RecvDescriptors(Client, MAXFDS_TO_SEND + 1);
      finally
        Client.Free;
      end;
      if Length(Fds) > MAXFDS_TO_SEND then
        raise EPyRuntimeError.Create(Format('Too many (%d) fds to send',
          [Length(Fds)]));
      Pid := ForkHere(Status);
      if Pid = 0 then
      begin
        { these are for the server only }
        Listener.Free;
        fpClose(AliveR);
        fpClose(SignalR);
        fpClose(SignalW);
        fpClose(Fds[1]);
        for I := 0 to High(Served) do
          fpClose(Served[I].Fd);
        ServeOne(Fds[0], Fds);
      end;
      if Pid < 0 then
        raise PyOSError(Status);
      Tell(Fds[1], Pid);
      SetLength(Served, Length(Served) + 1);
      Served[High(Served)].Pid := Pid;
      Served[High(Served)].Fd := Fds[1];
      fpClose(Fds[0]);
      for I := 2 to High(Fds) do
        fpClose(Fds[I]);
    end;
  until False;
  FlushStreams;
  c_exit(0);
end;
{$ENDIF}

procedure MpSetForkserverPreload(const Names: array of string);
{$IFDEF LINUX}
var
  I: Integer;
begin
  SetLength(Preload, Length(Names));
  for I := 0 to High(Names) do
    Preload[I] := Names[I];
end;
{$ELSE}
begin
  { there is no such start method on this system }
  if Length(Names) < 0 then
    Exit;
end;
{$ENDIF}
