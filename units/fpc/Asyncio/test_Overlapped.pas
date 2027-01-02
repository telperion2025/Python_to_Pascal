program test_Overlapped;

{ Tests for Overlapped, the port of CPython 3.12.13
  Modules/overlapped.c. The scenes follow
  Lib/test/test_asyncio/test_windows_utils.py and test_windows_events.py
  and the C source itself. On systems without Windows there is nothing
  to test. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF WINDOWS}
  SysUtils, PyTypes, PyErrors, SocketX, Overlapped,
  {$ENDIF}
  TestKit;

{$IFDEF WINDOWS}
const
  { the constants of Lib/asyncio/windows_utils.py and of the Windows
    headers }
  PIPE_ACCESS_INBOUND = 1;
  PIPE_ACCESS_DUPLEX = 3;
  PIPE_WAIT = 0;
  PIPE_BUFSIZE = 8192;
  NMPWAIT_WAIT_FOREVER = $FFFFFFFF;
  FILE_FLAG_FIRST_PIPE_INSTANCE = $00080000;
  FILE_FLAG_OVERLAPPED = $40000000;
  GENERIC_READ = $80000000;
  GENERIC_WRITE = $40000000;
  OPEN_EXISTING = 3;
  CREATE_ALWAYS = 2;
  FILE_ATTRIBUTE_NORMAL = $80;
  WAIT_OBJECT_0 = 0;
  { from test_windows_utils.py }
  ERROR_IO_INCOMPLETE = 996;

type
  { a scene is a procedure without arguments }
  TScene = procedure;

{ the Windows functions that the tests need besides the unit }
function c_CreateNamedPipeW(Name: PWideChar; OpenMode, PipeMode,
  MaxInstances, OutBufferSize, InBufferSize, DefaultTimeOut: LongWord;
  SecurityAttributes: Pointer): THandle; stdcall;
  external 'kernel32.dll' name 'CreateNamedPipeW';
function c_CreateFileW(Name: PWideChar; Access, ShareMode: LongWord;
  SecurityAttributes: Pointer; CreationDisposition,
  FlagsAndAttributes: LongWord; TemplateFile: THandle): THandle;
  stdcall; external 'kernel32.dll' name 'CreateFileW';
function c_WriteFile(Handle: THandle; Buffer: Pointer;
  BytesToWrite: LongWord; BytesWritten: Pointer; Overlapped: Pointer):
  LongBool; stdcall; external 'kernel32.dll' name 'WriteFile';
function c_CloseHandle(Handle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'CloseHandle';
function c_DeleteFileW(Name: PWideChar): LongBool; stdcall;
  external 'kernel32.dll' name 'DeleteFileW';
function c_WaitForMultipleObjects(Count: LongWord; Handles: Pointer;
  WaitAll: LongBool; Milliseconds: LongWord): LongWord; stdcall;
  external 'kernel32.dll' name 'WaitForMultipleObjects';
function c_GetCurrentProcessId: LongWord; stdcall;
  external 'kernel32.dll' name 'GetCurrentProcessId';

var
  PipeCounter: LongWord = 0;

{ windows_utils.pipe of Lib/asyncio/windows_utils.py: an overlapped
  pipe with a unique name from the process id and a counter. without
  Duplex the server end reads and the client end writes, as
  test_pipe_overlapped uses; with Duplex both ends read and write. }
procedure Pipe(out ServerHandle, ClientHandle: THandle; Duplex: Boolean);
var
  Address: UnicodeString;
  OpenMode, Access, OutSize, InSize: LongWord;
  Ov: TOverlapped;
begin
  ServerHandle := 0;
  ClientHandle := 0;
  Inc(PipeCounter);
  Address := UTF8Decode(Format('\\.\pipe\python-pipe-%d-%d-',
    [Int64(c_GetCurrentProcessId), Int64(PipeCounter)]));
  if Duplex then
  begin
    OpenMode := PIPE_ACCESS_DUPLEX;
    Access := GENERIC_READ or GENERIC_WRITE;
    OutSize := PIPE_BUFSIZE;
    InSize := PIPE_BUFSIZE;
  end
  else
  begin
    OpenMode := PIPE_ACCESS_INBOUND;
    Access := GENERIC_WRITE;
    OutSize := 0;
    InSize := PIPE_BUFSIZE;
  end;
  OpenMode := OpenMode or FILE_FLAG_FIRST_PIPE_INSTANCE or
    FILE_FLAG_OVERLAPPED;
  ServerHandle := c_CreateNamedPipeW(PWideChar(Address), OpenMode,
    PIPE_WAIT, 1, OutSize, InSize, NMPWAIT_WAIT_FOREVER, nil);
  if ServerHandle = Overlapped.INVALID_HANDLE_VALUE_ then
    raise PyErrors.PyLastOSError;
  try
    ClientHandle := c_CreateFileW(PWideChar(Address), Access, 0, nil,
      OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0);
    if ClientHandle = Overlapped.INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    Ov := TOverlapped.Create;
    try
      Ov.ConnectNamedPipe(ServerHandle);
      Ov.GetResult(True);
    finally
      Ov.Free;
    end;
  except
    c_CloseHandle(ServerHandle);
    ServerHandle := 0;
    if ClientHandle <> 0 then
    begin
      c_CloseHandle(ClientHandle);
      ClientHandle := 0;
    end;
    raise;
  end;
end;

{ wait for the completion of the operation with the address Expected;
  the check fails when the wait of 10000 ms ends early }
procedure WaitCompletion(Port: THandle; Expected: PtrUInt;
  const What: string);
var
  St: TCompletionStatus;
  Ok: Boolean;
begin
  Ok := Overlapped.GetQueuedCompletionStatus(Port, 10000, St);
  TestKit.Check(Ok, What + ': no completion within 10000 ms');
  if Ok then
  begin
    TestKit.Check(St.Address = Expected,
      What + ': wrong address ' + IntToStr(Int64(St.Address)));
    TestKit.Check(St.Err = 0,
      What + ': error ' + IntToStr(Int64(St.Err)));
  end;
end;

{ test_pipe_overlapped of test_windows_utils.py }
procedure TestPipeOverlapped;
var
  H1, H2, EventHandle: THandle;
  Ov1, Ov2: TOverlapped;
  Res: TOverlappedResult;
  WaitResult: LongWord;
begin
  Pipe(H1, H2, False);
  Ov1 := nil;
  Ov2 := nil;
  try
    Ov1 := TOverlapped.Create;
    TestKit.Check(not Ov1.Pending, 'pipe: fresh object is not pending');
    TestKit.Check(Ov1.Error = 0, 'pipe: fresh object has no error');
    Ov1.ReadFile(H1, 100);
    TestKit.Check(Ov1.Pending, 'pipe: the read is pending');
    TestKit.Check(Ov1.Error = Overlapped.ERROR_IO_PENDING,
      'pipe: the read error is ERROR_IO_PENDING');
    try
      Res := Ov1.GetResult(False);
      TestKit.Check(False,
        'pipe: getresult of a pending read did not raise');
    except
      on E: EPyOSError do
        TestKit.Check(E.WinError = ERROR_IO_INCOMPLETE,
          'pipe: getresult gives ERROR_IO_INCOMPLETE');
    end;
    TestKit.Check(Ov1.Error = ERROR_IO_INCOMPLETE,
      'pipe: the error stays ERROR_IO_INCOMPLETE');
    Ov2 := TOverlapped.Create;
    TestKit.Check(not Ov2.Pending, 'pipe: second object not pending');
    TestKit.Check(Ov2.Error = 0, 'pipe: second object has no error');
    Ov2.WriteFile(H2, 'hello');
    TestKit.Check((Ov2.Error = 0) or
      (Ov2.Error = Overlapped.ERROR_IO_PENDING),
      'pipe: the write error is 0 or ERROR_IO_PENDING');
    EventHandle := Ov2.Event;
    WaitResult := c_WaitForMultipleObjects(1, @EventHandle, False,
      10000);
    TestKit.Check(WaitResult = WAIT_OBJECT_0,
      'pipe: the event of the write was not signaled');
    TestKit.Check(not Ov1.Pending, 'pipe: the read is complete');
    TestKit.Check(Ov1.Error = ERROR_IO_INCOMPLETE,
      'pipe: the read error is still ERROR_IO_INCOMPLETE');
    TestKit.Check(not Ov2.Pending, 'pipe: the write is complete');
    TestKit.Check((Ov2.Error = 0) or
      (Ov2.Error = Overlapped.ERROR_IO_PENDING),
      'pipe: the write error is still 0 or ERROR_IO_PENDING');
    Res := Ov1.GetResult(False);
    TestKit.Check(Res.Data = 'hello', 'pipe: the read gives hello');
    TestKit.Check(Res.Transferred = 5, 'pipe: the read transferred 5');
    Res := Ov2.GetResult(False);
    TestKit.Check(Res.Transferred = 5, 'pipe: the write transferred 5');
  finally
    Ov2.Free;
    Ov1.Free;
    c_CloseHandle(H2);
    c_CloseHandle(H1);
  end;
end;

{ test_client_pipe_stat of test_windows_events.py and the pipe scenes
  of overlapped.c: ConnectPipe to a missing pipe, to a busy pipe, and
  ConnectNamedPipe with a client and a message both ways }
procedure TestConnectPipe;
var
  Address: UnicodeString;
  H1, H2, H3: THandle;
  Ov, OvR, OvW: TOverlapped;
  Connected: Boolean;
  Res: TOverlappedResult;
begin
  Inc(PipeCounter);
  Address := UTF8Decode(Format('\\.\pipe\overlapped-test-%d-%d',
    [Int64(c_GetCurrentProcessId), Int64(PipeCounter)]));
  H1 := 0;
  H2 := 0;
  H3 := 0;
  Ov := nil;
  OvR := nil;
  OvW := nil;
  try
    { a pipe that does not exist }
    try
      H3 := Overlapped.ConnectPipe(Address);
      TestKit.Check(False,
        'connectpipe: a missing pipe did not raise');
    except
      on EPyFileNotFoundError do
        TestKit.Check(True,
          'connectpipe: a missing pipe gives FileNotFoundError');
    end;
    if H3 <> 0 then
    begin
      c_CloseHandle(H3);
      H3 := 0;
    end;
    { a server pipe with one instance }
    H1 := c_CreateNamedPipeW(PWideChar(Address),
      PIPE_ACCESS_DUPLEX or FILE_FLAG_OVERLAPPED or
      FILE_FLAG_FIRST_PIPE_INSTANCE,
      PIPE_WAIT, 1, PIPE_BUFSIZE, PIPE_BUFSIZE,
      NMPWAIT_WAIT_FOREVER, nil);
    if H1 = Overlapped.INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    Ov := TOverlapped.Create;
    Connected := Ov.ConnectNamedPipe(H1);
    TestKit.Check(not Connected,
      'connectpipe: no client is connected yet');
    TestKit.Check(Ov.Error = Overlapped.ERROR_IO_PENDING,
      'connectpipe: the connect is pending');
    H2 := Overlapped.ConnectPipe(Address);
    Res := Ov.GetResult(True);
    TestKit.Check(Res.Transferred = 0,
      'connectpipe: the connect transferred 0');
    { a second client finds the only instance busy }
    try
      H3 := Overlapped.ConnectPipe(Address);
      TestKit.Check(False, 'connectpipe: a busy pipe did not raise');
    except
      on E: EPyOSError do
        TestKit.Check(E.WinError = Overlapped.ERROR_PIPE_BUSY,
          'connectpipe: a busy pipe gives ERROR_PIPE_BUSY');
    end;
    if H3 <> 0 then
    begin
      c_CloseHandle(H3);
      H3 := 0;
    end;
    { a message from the client to the server }
    OvR := TOverlapped.Create;
    OvW := TOverlapped.Create;
    OvR.ReadFile(H1, 100);
    OvW.WriteFile(H2, 'from client');
    Res := OvR.GetResult(True);
    TestKit.Check(Res.Data = 'from client',
      'connectpipe: the server reads from client');
    Res := OvW.GetResult(True);
    TestKit.Check(Res.Transferred = 11,
      'connectpipe: the client wrote 11 bytes');
    OvR.Free;
    OvW.Free;
    OvR := nil;
    OvW := nil;
    { a message from the server to the client }
    OvR := TOverlapped.Create;
    OvW := TOverlapped.Create;
    OvW.WriteFile(H1, 'from server');
    OvR.ReadFile(H2, 100);
    Res := OvR.GetResult(True);
    TestKit.Check(Res.Data = 'from server',
      'connectpipe: the client reads from server');
    Res := OvW.GetResult(True);
    TestKit.Check(Res.Transferred = 11,
      'connectpipe: the server wrote 11 bytes');
  finally
    OvW.Free;
    OvR.Free;
    Ov.Free;
    if H3 <> 0 then
      c_CloseHandle(H3);
    if H2 <> 0 then
      c_CloseHandle(H2);
    if H1 <> 0 then
      c_CloseHandle(H1);
  end;
end;

{ test_wait_for_handle of test_windows_events.py and
  RegisterWaitWithQueue of overlapped.c }
procedure TestWaitWithQueue;
var
  Port, Event, WaitHandle: THandle;
  Ov: TOverlapped;
  St: TCompletionStatus;
  Ok: Boolean;
begin
  Port := Overlapped.CreateIoCompletionPort(
    Overlapped.INVALID_HANDLE_VALUE_, 0, 0, 0);
  Event := 0;
  WaitHandle := 0;
  Ov := nil;
  try
    { an empty port gives None, here False }
    Ok := Overlapped.GetQueuedCompletionStatus(Port, 0, St);
    TestKit.Check(not Ok, 'wait: an empty port gives False');
    Event := Overlapped.CreateEvent(True, False);
    Ov := TOverlapped.Create;
    { time up: TimerOrWaitFired is 1 }
    WaitHandle := Overlapped.RegisterWaitWithQueue(Event, Port,
      Ov.Address, 100);
    Ok := Overlapped.GetQueuedCompletionStatus(Port, 10000, St);
    TestKit.Check(Ok, 'wait: the timeout did not post');
    if Ok then
    begin
      TestKit.Check(St.Transferred = 1, 'wait: time up gives 1');
      TestKit.Check(St.Address = Ov.Address,
        'wait: the address comes back');
      TestKit.Check(St.Key = 0, 'wait: the key is 0');
      TestKit.Check(St.Err = 0, 'wait: there is no error');
    end;
    Overlapped.UnregisterWaitEx(WaitHandle,
      Overlapped.INVALID_HANDLE_VALUE_);
    WaitHandle := 0;
    { after SetEvent: TimerOrWaitFired is 0 }
    Overlapped.SetEvent(Event);
    WaitHandle := Overlapped.RegisterWaitWithQueue(Event, Port,
      Ov.Address, 10000);
    Ok := Overlapped.GetQueuedCompletionStatus(Port, 10000, St);
    TestKit.Check(Ok, 'wait: the event did not post');
    if Ok then
    begin
      TestKit.Check(St.Transferred = 0, 'wait: SetEvent gives 0');
      TestKit.Check(St.Address = Ov.Address,
        'wait: the address comes back');
    end;
    Overlapped.UnregisterWaitEx(WaitHandle,
      Overlapped.INVALID_HANDLE_VALUE_);
    WaitHandle := 0;
    { UnregisterWait before the wait ends }
    Overlapped.ResetEvent(Event);
    WaitHandle := Overlapped.RegisterWaitWithQueue(Event, Port,
      Ov.Address, 10000);
    Overlapped.UnregisterWait(WaitHandle);
    WaitHandle := 0;
    { PostQueuedCompletionStatus comes back with its four values }
    Overlapped.PostQueuedCompletionStatus(Port, 7, 12345, 424242);
    Ok := Overlapped.GetQueuedCompletionStatus(Port, 10000, St);
    TestKit.Check(Ok, 'post: the message did not come back');
    if Ok then
    begin
      TestKit.Check(St.Err = 0, 'post: there is no error');
      TestKit.Check(St.Transferred = 7, 'post: 7 bytes');
      TestKit.Check(St.Key = 12345, 'post: the key comes back');
      TestKit.Check(St.Address = 424242, 'post: the address comes back');
    end;
  finally
    if WaitHandle <> 0 then
      Overlapped.UnregisterWaitEx(WaitHandle,
        Overlapped.INVALID_HANDLE_VALUE_);
    Ov.Free;
    if Event <> 0 then
      c_CloseHandle(Event);
    c_CloseHandle(Port);
  end;
end;

{ the TCP scene: AcceptEx with SO_UPDATE_ACCEPT_CONTEXT, BindLocal,
  ConnectEx, WSASend, WSARecv, WSARecvInto, the end of the file as an
  empty read, TransmitFile and DisconnectEx over 127.0.0.1, all
  through a completion port; after test_windows_events.py and
  overlapped.c }
procedure TestTcp;
var
  Port: THandle;
  ListenSock, ClientSock, AcceptSock: TPySocket;
  ListenH, ClientH, AcceptH: THandle;
  Addr, Target: TSockAddress;
  OvConnect, OvAccept, OvSend, OvRecv, OvSend2, OvRecvInto, OvEof,
    OvTransmit, OvRecvFile, OvDisc: TOverlapped;
  Res: TOverlappedResult;
  Buf: TByteArray;
  HandleBytes: TByteArray;
  Msg: RawByteString;
  FilePath: string;
  FileH: THandle;
  Content: RawByteString;
  Written: LongWord;
begin
  Port := Overlapped.CreateIoCompletionPort(
    Overlapped.INVALID_HANDLE_VALUE_, 0, 0, 0);
  ListenSock := nil;
  ClientSock := nil;
  AcceptSock := nil;
  OvConnect := nil;
  OvAccept := nil;
  OvSend := nil;
  OvRecv := nil;
  OvSend2 := nil;
  OvRecvInto := nil;
  OvEof := nil;
  OvTransmit := nil;
  OvRecvFile := nil;
  OvDisc := nil;
  FileH := 0;
  FilePath := '';
  try
    ListenSock := TPySocket.Create(SocketX.AF_INET,
      SocketX.SOCK_STREAM);
    ListenH := THandle(ListenSock.Fileno);
    Overlapped.BindLocal(ListenH, SocketX.AF_INET);
    ListenSock.Listen(1);
    Addr := ListenSock.GetSockName;
    Overlapped.CreateIoCompletionPort(ListenH, Port, 0, 0);
    ClientSock := TPySocket.Create(SocketX.AF_INET,
      SocketX.SOCK_STREAM);
    ClientH := THandle(ClientSock.Fileno);
    { the socket must be bound before ConnectEx }
    Overlapped.BindLocal(ClientH, SocketX.AF_INET);
    Overlapped.CreateIoCompletionPort(ClientH, Port, 0, 0);
    AcceptSock := TPySocket.Create(SocketX.AF_INET,
      SocketX.SOCK_STREAM);
    AcceptH := THandle(AcceptSock.Fileno);
    Overlapped.CreateIoCompletionPort(AcceptH, Port, 0, 0);

    { connect, as windows_events.py does }
    OvConnect := TOverlapped.Create;
    Target := SocketX.InetAddr('127.0.0.1', Addr.Port);
    OvConnect.ConnectEx(ClientH, Target);
    WaitCompletion(Port, OvConnect.Address, 'tcp connect');
    Res := OvConnect.GetResult(False);
    TestKit.Check(Res.Transferred = 0, 'tcp connect: transferred 0');
    ClientSock.SetSockOpt(SocketX.SOL_SOCKET,
      Overlapped.SO_UPDATE_CONNECT_CONTEXT, 0);

    { accept }
    OvAccept := TOverlapped.Create;
    OvAccept.AcceptEx(ListenH, AcceptH);
    WaitCompletion(Port, OvAccept.Address, 'tcp accept');
    Res := OvAccept.GetResult(False);
    TestKit.Check(Res.Transferred = 0, 'tcp accept: transferred 0');
    { SO_UPDATE_ACCEPT_CONTEXT with the handle of the listener,
      packed as a pointer, as windows_events.py does }
    SetLength(HandleBytes, SizeOf(PtrUInt));
    Move(ListenH, HandleBytes[0], SizeOf(PtrUInt));
    AcceptSock.SetSockOpt(SocketX.SOL_SOCKET,
      Overlapped.SO_UPDATE_ACCEPT_CONTEXT, HandleBytes);

    { the client sends, the server receives }
    OvSend := TOverlapped.Create;
    OvSend.WSASend(ClientH, 'hello', 0);
    WaitCompletion(Port, OvSend.Address, 'tcp send');
    Res := OvSend.GetResult(False);
    TestKit.Check(Res.Transferred = 5, 'tcp send: 5 bytes');
    OvRecv := TOverlapped.Create;
    OvRecv.WSARecv(AcceptH, 100);
    WaitCompletion(Port, OvRecv.Address, 'tcp recv');
    Res := OvRecv.GetResult(False);
    TestKit.Check(Res.Data = 'hello', 'tcp recv: hello');
    TestKit.Check(Res.Transferred = 5, 'tcp recv: 5 bytes');

    { the server sends, the client receives into a buffer }
    OvSend2 := TOverlapped.Create;
    OvSend2.WSASend(AcceptH, 'world', 0);
    WaitCompletion(Port, OvSend2.Address, 'tcp send2');
    Res := OvSend2.GetResult(False);
    TestKit.Check(Res.Transferred = 5, 'tcp send2: 5 bytes');
    SetLength(Buf, 5);
    OvRecvInto := TOverlapped.Create;
    OvRecvInto.WSARecvInto(ClientH, @Buf[0], 5, 0);
    WaitCompletion(Port, OvRecvInto.Address, 'tcp recvinto');
    Res := OvRecvInto.GetResult(False);
    TestKit.Check(Res.Transferred = 5, 'tcp recvinto: 5 bytes');
    SetString(Msg, PAnsiChar(@Buf[0]), 5);
    TestKit.Check(Msg = 'world', 'tcp recvinto: world');

    { the end of the file: the client closes its send side and the
      server reads an empty message, as test_close of
      test_windows_events.py }
    ClientSock.Shutdown(SocketX.SHUT_WR);
    OvEof := TOverlapped.Create;
    OvEof.WSARecv(AcceptH, 100);
    WaitCompletion(Port, OvEof.Address, 'tcp eof');
    Res := OvEof.GetResult(False);
    TestKit.Check(Res.Data = '', 'tcp eof: an empty read');
    TestKit.Check(Res.Transferred = 0, 'tcp eof: 0 bytes');

    { TransmitFile of a temporary file, as the sendfile of
      windows_events.py }
    Content := 'transmit me';
    Inc(PipeCounter);
    { a relative name: the file lies in the working directory }
    FilePath := Format('overlapped-test-%d-%d.tmp',
      [Int64(c_GetCurrentProcessId), Int64(PipeCounter)]);
    FileH := c_CreateFileW(PWideChar(UTF8Decode(FilePath)),
      GENERIC_READ or GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
      FILE_ATTRIBUTE_NORMAL, 0);
    if FileH = Overlapped.INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    Written := 0;
    if not c_WriteFile(FileH, PByte(Content), LongWord(Length(Content)),
      @Written, nil) then
      raise PyErrors.PyLastOSError;
    c_CloseHandle(FileH);
    FileH := c_CreateFileW(PWideChar(UTF8Decode(FilePath)),
      GENERIC_READ, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
    if FileH = Overlapped.INVALID_HANDLE_VALUE_ then
      raise PyErrors.PyLastOSError;
    OvTransmit := TOverlapped.Create;
    OvTransmit.TransmitFile(AcceptH, FileH, 0, 0,
      LongWord(Length(Content)), 0, 0);
    WaitCompletion(Port, OvTransmit.Address, 'tcp transmitfile');
    Res := OvTransmit.GetResult(False);
    TestKit.Check(Res.Transferred = LongWord(Length(Content)),
      'tcp transmitfile: all bytes');
    OvRecvFile := TOverlapped.Create;
    OvRecvFile.WSARecv(ClientH, 100);
    WaitCompletion(Port, OvRecvFile.Address, 'tcp transmit recv');
    Res := OvRecvFile.GetResult(False);
    TestKit.Check(Res.Data = Content,
      'tcp transmitfile: the content arrives');
    c_CloseHandle(FileH);
    FileH := 0;

    { DisconnectEx }
    OvDisc := TOverlapped.Create;
    OvDisc.DisconnectEx(AcceptH, 0);
    WaitCompletion(Port, OvDisc.Address, 'tcp disconnect');
    Res := OvDisc.GetResult(False);
    TestKit.Check(Res.Transferred = 0, 'tcp disconnect: 0 bytes');
  finally
    OvDisc.Free;
    OvRecvFile.Free;
    OvTransmit.Free;
    OvEof.Free;
    OvRecvInto.Free;
    OvSend2.Free;
    OvRecv.Free;
    OvSend.Free;
    OvAccept.Free;
    OvConnect.Free;
    if FileH <> 0 then
      c_CloseHandle(FileH);
    if FilePath <> '' then
      c_DeleteFileW(PWideChar(UTF8Decode(FilePath)));
    AcceptSock.Free;
    ClientSock.Free;
    ListenSock.Free;
    c_CloseHandle(Port);
  end;
end;

{ the UDP scene: BindLocal, WSASendTo, WSARecvFrom with GetResultFrom,
  WSARecvFromInto and WSAConnect over 127.0.0.1 }
procedure TestUdp;
var
  Port: THandle;
  RecvSock, SendSock, ConnSock: TPySocket;
  RecvH, SendH, ConnH: THandle;
  Addr, Target, FromAddr: TSockAddress;
  OvSendTo, OvRecvFrom, OvSendTo2, OvRecvFromInto, OvSend3,
    OvRecvFrom2: TOverlapped;
  Res: TOverlappedResult;
  Msg: RawByteString;
  Buf: TByteArray;
begin
  Port := Overlapped.CreateIoCompletionPort(
    Overlapped.INVALID_HANDLE_VALUE_, 0, 0, 0);
  RecvSock := nil;
  SendSock := nil;
  ConnSock := nil;
  OvSendTo := nil;
  OvRecvFrom := nil;
  OvSendTo2 := nil;
  OvRecvFromInto := nil;
  OvSend3 := nil;
  OvRecvFrom2 := nil;
  try
    RecvSock := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
    RecvH := THandle(RecvSock.Fileno);
    Overlapped.BindLocal(RecvH, SocketX.AF_INET);
    Addr := RecvSock.GetSockName;
    Overlapped.CreateIoCompletionPort(RecvH, Port, 0, 0);
    SendSock := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
    SendH := THandle(SendSock.Fileno);
    Overlapped.CreateIoCompletionPort(SendH, Port, 0, 0);

    { WSASendTo, then WSARecvFrom with GetResultFrom }
    OvSendTo := TOverlapped.Create;
    Target := SocketX.InetAddr('127.0.0.1', Addr.Port);
    OvSendTo.WSASendTo(SendH, 'ping', 0, Target);
    WaitCompletion(Port, OvSendTo.Address, 'udp sendto');
    Res := OvSendTo.GetResult(False);
    TestKit.Check(Res.Transferred = 4, 'udp sendto: 4 bytes');
    OvRecvFrom := TOverlapped.Create;
    OvRecvFrom.WSARecvFrom(RecvH, 100);
    WaitCompletion(Port, OvRecvFrom.Address, 'udp recvfrom');
    Msg := OvRecvFrom.GetResultFrom(FromAddr, False);
    TestKit.Check(Msg = 'ping', 'udp recvfrom: ping');
    Target := SendSock.GetSockName;
    TestKit.Check(FromAddr.Host = '127.0.0.1',
      'udp recvfrom: the host of the sender');
    TestKit.Check(FromAddr.Port = Target.Port,
      'udp recvfrom: the port of the sender');

    { WSARecvFromInto }
    OvSendTo2 := TOverlapped.Create;
    Target := SocketX.InetAddr('127.0.0.1', Addr.Port);
    OvSendTo2.WSASendTo(SendH, 'pong', 0, Target);
    WaitCompletion(Port, OvSendTo2.Address, 'udp sendto2');
    Res := OvSendTo2.GetResult(False);
    TestKit.Check(Res.Transferred = 4, 'udp sendto2: 4 bytes');
    SetLength(Buf, 4);
    OvRecvFromInto := TOverlapped.Create;
    OvRecvFromInto.WSARecvFromInto(RecvH, @Buf[0], 4, 4, 0);
    WaitCompletion(Port, OvRecvFromInto.Address, 'udp recvfrominto');
    Res := OvRecvFromInto.GetResult(False);
    TestKit.Check(Res.Transferred = 4, 'udp recvfrominto: 4 bytes');
    SetString(Msg, PAnsiChar(@Buf[0]), 4);
    TestKit.Check(Msg = 'pong', 'udp recvfrominto: pong');
    TestKit.Check(Res.Addr.Host = '127.0.0.1',
      'udp recvfrominto: the host of the sender');

    { WSAConnect binds the peer to a UDP socket }
    ConnSock := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
    ConnH := THandle(ConnSock.Fileno);
    Overlapped.CreateIoCompletionPort(ConnH, Port, 0, 0);
    Target := SocketX.InetAddr('127.0.0.1', Addr.Port);
    Overlapped.WSAConnect(ConnH, Target);
    OvSend3 := TOverlapped.Create;
    OvSend3.WSASend(ConnH, 'via connect', 0);
    WaitCompletion(Port, OvSend3.Address, 'udp send');
    Res := OvSend3.GetResult(False);
    TestKit.Check(Res.Transferred = 11, 'udp send: 11 bytes');
    OvRecvFrom2 := TOverlapped.Create;
    OvRecvFrom2.WSARecvFrom(RecvH, 100);
    WaitCompletion(Port, OvRecvFrom2.Address, 'udp recvfrom2');
    Msg := OvRecvFrom2.GetResultFrom(FromAddr, False);
    TestKit.Check(Msg = 'via connect',
      'udp WSAConnect: the message arrives');
  finally
    OvRecvFrom2.Free;
    OvSend3.Free;
    OvRecvFromInto.Free;
    OvSendTo2.Free;
    OvRecvFrom.Free;
    OvSendTo.Free;
    ConnSock.Free;
    SendSock.Free;
    RecvSock.Free;
    c_CloseHandle(Port);
  end;
end;

{ the UDP scene over IPv6: two sockets of AF_INET6, BindLocal of
  both, WSASendTo to ::1 and WSARecvFrom with GetResultFrom. a
  system without IPv6 leaves the scene with a line }
procedure TestUdp6;
var
  Port: THandle;
  RecvSock, SendSock: TPySocket;
  RecvH, SendH: THandle;
  Addr, Target, FromAddr: TSockAddress;
  OvSendTo, OvRecvFrom: TOverlapped;
  Res: TOverlappedResult;
  Msg: RawByteString;
begin
  Port := 0;
  RecvSock := nil;
  SendSock := nil;
  OvSendTo := nil;
  OvRecvFrom := nil;
  try
    { the first socket shows whether the system has IPv6 }
    try
      RecvSock := TPySocket.Create(SocketX.AF_INET6,
        SocketX.SOCK_DGRAM);
      RecvH := THandle(RecvSock.Fileno);
      Overlapped.BindLocal(RecvH, SocketX.AF_INET6);
    except
      on E: EPyOSError do
      begin
        WriteLn('udp6: no IPv6 on this system: ', E.Message);
        Exit;
      end;
    end;
    Port := Overlapped.CreateIoCompletionPort(
      Overlapped.INVALID_HANDLE_VALUE_, 0, 0, 0);
    Addr := RecvSock.GetSockName;
    Overlapped.CreateIoCompletionPort(RecvH, Port, 0, 0);
    SendSock := TPySocket.Create(SocketX.AF_INET6,
      SocketX.SOCK_DGRAM);
    SendH := THandle(SendSock.Fileno);
    Overlapped.BindLocal(SendH, SocketX.AF_INET6);
    Overlapped.CreateIoCompletionPort(SendH, Port, 0, 0);

    { WSASendTo to ::1, then WSARecvFrom with GetResultFrom }
    OvSendTo := TOverlapped.Create;
    Target := SocketX.Inet6Addr('::1', Addr.Port, 0, 0);
    OvSendTo.WSASendTo(SendH, 'ping6', 0, Target);
    WaitCompletion(Port, OvSendTo.Address, 'udp6 sendto');
    Res := OvSendTo.GetResult(False);
    TestKit.Check(Res.Transferred = 5, 'udp6 sendto: 5 bytes');
    OvRecvFrom := TOverlapped.Create;
    OvRecvFrom.WSARecvFrom(RecvH, 100);
    WaitCompletion(Port, OvRecvFrom.Address, 'udp6 recvfrom');
    Msg := OvRecvFrom.GetResultFrom(FromAddr, False);
    TestKit.Check(Msg = 'ping6', 'udp6 recvfrom: ping6');
    TestKit.Check(FromAddr.Shape = SocketX.asInet6,
      'udp6 recvfrom: the shape is asInet6');
    TestKit.Check(FromAddr.Host = '::1',
      'udp6 recvfrom: the host of the sender');
    Target := SendSock.GetSockName;
    TestKit.Check(FromAddr.Port = Target.Port,
      'udp6 recvfrom: the port of the sender');
  finally
    OvRecvFrom.Free;
    OvSendTo.Free;
    SendSock.Free;
    RecvSock.Free;
    if Port <> 0 then
      c_CloseHandle(Port);
  end;
end;

{ a connect to a closed port gives ConnectionRefusedError from
  GetResult }
procedure TestConnectRefused;
var
  Probe, ClientSock: TPySocket;
  ProbeH, ClientH: THandle;
  Addr, Target: TSockAddress;
  Ov: TOverlapped;
  Res: TOverlappedResult;
  Raised: Boolean;
begin
  Probe := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_STREAM);
  ClientSock := nil;
  Ov := nil;
  try
    ProbeH := THandle(Probe.Fileno);
    Overlapped.BindLocal(ProbeH, SocketX.AF_INET);
    Addr := Probe.GetSockName;
    Probe.Free;
    Probe := nil;
    { the port is closed now }
    ClientSock := TPySocket.Create(SocketX.AF_INET,
      SocketX.SOCK_STREAM);
    ClientH := THandle(ClientSock.Fileno);
    Overlapped.BindLocal(ClientH, SocketX.AF_INET);
    Target := SocketX.InetAddr('127.0.0.1', Addr.Port);
    Ov := TOverlapped.Create;
    Raised := False;
    try
      Ov.ConnectEx(ClientH, Target);
    except
      on EPyConnectionRefusedError do
      begin
        Raised := True;
        TestKit.Check(False,
          'refused: ConnectEx raised instead of GetResult');
      end;
    end;
    if not Raised then
    begin
      try
        Res := Ov.GetResult(True);
        TestKit.Check(False, 'refused: GetResult did not raise');
      except
        on EPyConnectionRefusedError do
          TestKit.Check(True,
            'refused: ConnectionRefusedError from GetResult');
      end;
    end;
  finally
    Ov.Free;
    ClientSock.Free;
    Probe.Free;
  end;
end;

{ cancel of overlapped.c: a pending read ends with
  ERROR_OPERATION_ABORTED; cancel before any operation does nothing }
procedure TestCancel;
var
  H1, H2: THandle;
  Ov, Ov2: TOverlapped;
  Res: TOverlappedResult;
begin
  Pipe(H1, H2, False);
  Ov := nil;
  Ov2 := nil;
  try
    Ov2 := TOverlapped.Create;
    Ov2.Cancel;
    TestKit.Check(not Ov2.Pending,
      'cancel: a fresh object is not pending');
    Ov := TOverlapped.Create;
    Ov.ReadFile(H1, 100);
    TestKit.Check(Ov.Pending, 'cancel: the read is pending');
    Ov.Cancel;
    try
      Res := Ov.GetResult(True);
      TestKit.Check(False, 'cancel: GetResult did not raise');
    except
      on E: EPyOSError do
        TestKit.Check(E.WinError = Overlapped.ERROR_OPERATION_ABORTED,
          'cancel: the WinError is ERROR_OPERATION_ABORTED');
    end;
  finally
    Ov2.Free;
    Ov.Free;
    c_CloseHandle(H2);
    c_CloseHandle(H1);
  end;
end;

{ the ValueErrors of overlapped.c }
procedure TestValueErrors;
var
  H1, H2, Event: THandle;
  Ov: TOverlapped;
  Sock: TPySocket;
  BadAddr: TSockAddress;
  Res: TOverlappedResult;
begin
  H1 := 0;
  H2 := 0;
  Event := 0;
  Ov := nil;
  Sock := nil;
  try
    { operation not yet attempted }
    Ov := TOverlapped.Create;
    try
      Res := Ov.GetResult(False);
      TestKit.Check(False, 'values: a fresh GetResult did not raise');
    except
      on E: EPyValueError do
        TestKit.Check(E.Message = 'operation not yet attempted',
          'values: operation not yet attempted');
    end;
    Ov.Free;
    Ov := nil;
    { operation already attempted }
    Pipe(H1, H2, False);
    Ov := TOverlapped.Create;
    Ov.ReadFile(H1, 100);
    try
      Ov.ReadFile(H1, 100);
      TestKit.Check(False, 'values: a second read did not raise');
    except
      on E: EPyValueError do
        TestKit.Check(E.Message = 'operation already attempted',
          'values: operation already attempted');
    end;
    Ov.Free;
    Ov := nil;
    c_CloseHandle(H2);
    H2 := 0;
    c_CloseHandle(H1);
    H1 := 0;
    { operation failed to start: an event is no file, so a read from
      an event handle fails at once and clears the type, and
      GetResult then gives this error. the event stays open, because
      a closed handle may be given out again at once }
    Event := Overlapped.CreateEvent(True, False);
    Ov := TOverlapped.Create;
    try
      Ov.ReadFile(Event, 100);
      TestKit.Check(False,
        'values: a read from an event did not raise');
    except
      on EPyOSError do
        TestKit.Check(True,
          'values: a read from an event raises');
    end;
    try
      Res := Ov.GetResult(False);
      TestKit.Check(False,
        'values: GetResult after the failure did not raise');
    except
      on E: EPyValueError do
        TestKit.Check(E.Message = 'operation failed to start',
          'values: operation failed to start');
    end;
    Ov.Free;
    Ov := nil;
    { the bad address }
    Sock := TPySocket.Create(SocketX.AF_INET, SocketX.SOCK_DGRAM);
    BadAddr := SocketX.NoAddr;
    try
      Overlapped.WSAConnect(THandle(Sock.Fileno), BadAddr);
      TestKit.Check(False, 'values: a bad address did not raise');
    except
      on E: EPyValueError do
        TestKit.Check(E.Message = 'illegal address_as_bytes argument',
          'values: illegal address_as_bytes argument');
    end;
    { the bad family }
    try
      Overlapped.BindLocal(THandle(Sock.Fileno), 999);
      TestKit.Check(False, 'values: a bad family did not raise');
    except
      on E: EPyValueError do
        TestKit.Check(E.Message = 'expected tuple of length 2 or 4',
          'values: expected tuple of length 2 or 4');
    end;
  finally
    Ov.Free;
    Sock.Free;
    if Event <> 0 then
      c_CloseHandle(Event);
    if H2 <> 0 then
      c_CloseHandle(H2);
    if H1 <> 0 then
      c_CloseHandle(H1);
  end;
end;

{ FormatMessage of overlapped.c with a code that has no message }
procedure TestFormatMessage;
begin
  TestKit.Check(Overlapped.FormatMessage($20000001) =
    'unknown error code 536870913',
    'formatmessage: unknown error code 536870913');
end;

{ freeing an object whose read is still pending: the destructor
  cancels the operation, as Overlapped_dealloc does }
procedure TestFreePending;
var
  H1, H2: THandle;
  Ov, Ov2, Ov3: TOverlapped;
  Res: TOverlappedResult;
begin
  Pipe(H1, H2, False);
  Ov := nil;
  Ov2 := nil;
  Ov3 := nil;
  try
    Ov := TOverlapped.Create;
    Ov.ReadFile(H1, 100);
    TestKit.Check(Ov.Pending, 'free: the read is pending');
    Ov.Free;
    Ov := nil;
    { the pipe still works: the cancel did not break it }
    Ov2 := TOverlapped.Create;
    Ov2.WriteFile(H2, 'x');
    Res := Ov2.GetResult(True);
    TestKit.Check(Res.Transferred = 1, 'free: the pipe still writes');
    Ov3 := TOverlapped.Create;
    Ov3.ReadFile(H1, 100);
    Res := Ov3.GetResult(True);
    TestKit.Check(Res.Data = 'x', 'free: the pipe still reads');
  finally
    Ov3.Free;
    Ov2.Free;
    Ov.Free;
    c_CloseHandle(H2);
    c_CloseHandle(H1);
  end;
end;

{ run one scene; an unexpected exception becomes a failed check, so
  that one scene does not end the whole program }
procedure RunScene(Scene: TScene; const Name: string);
begin
  try
    Scene;
  except
    on E: Exception do
      TestKit.Check(False, Name + ': ' + string(E.ClassName) +
        ': ' + string(E.Message));
  end;
end;
{$ENDIF}

begin
  {$IFDEF WINDOWS}
  RunScene(@TestPipeOverlapped, 'pipe');
  RunScene(@TestConnectPipe, 'connectpipe');
  RunScene(@TestWaitWithQueue, 'wait');
  RunScene(@TestTcp, 'tcp');
  RunScene(@TestUdp, 'udp');
  RunScene(@TestUdp6, 'udp6');
  RunScene(@TestConnectRefused, 'refused');
  RunScene(@TestCancel, 'cancel');
  RunScene(@TestValueErrors, 'values');
  RunScene(@TestFormatMessage, 'formatmessage');
  RunScene(@TestFreePending, 'free');
  {$ELSE}
  WriteLn('Overlapped: nothing to test on this system');
  {$ENDIF}
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
