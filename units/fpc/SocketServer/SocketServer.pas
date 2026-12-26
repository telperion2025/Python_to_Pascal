unit SocketServer;

{ SocketServer - Free Pascal port of Python's socketserver module.

  Translated from CPython 3.12 Lib/socketserver.py: servers for TCP, UDP
  and Unix sockets that handle a request at once, in a thread or in a
  process, and the classes that handle requests.

  Adaptations:
  - An address is a TSockAddress of SocketX; Create also takes a host and
    a port.
  - A request is a TServerRequest: the socket of a connection, or the
    packet of a datagram and the server's socket. The server frees it, a
    handler never does.
  - The class attributes (timeout, address_family, socket_type,
    request_queue_size, allow_reuse_address, ...) are properties. A
    subclass sets them in InitAttributes, which the constructor calls
    first; so do the handlers, with Timeout, RBufSize and the others.
  - The mix-ins are part of TBaseServer: Concurrency says how a class
    handles requests, and TThreadingTCPServer, TForkingUDPServer and the
    others only override it. In Python the constructor of a handler does
    all its work; here FinishRequest creates one and calls its Run.
  - __exit__ is ServerClose, which Destroy also calls. The server must
    outlive the threads of its requests: ServerClose waits for them unless
    DaemonThreads or not BlockOnClose.
  - HandleError gets the exception and shows no lines of a traceback.
    EAbort does what an exception of Python does that is no Exception: it
    ends the request and goes on to the caller of the server.
  - Servers with processes and for Unix sockets are not on Windows, as in
    Python. A process is made by fork(), so only the thread that handles
    the request exists there; it must not wait for others. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  PyIO, SocketX, Threading;

type
  TBaseServer = class;

  TServerRequest = class
  private
    FSock: TPySocket;
    FPacket: TByteArray;
    FIsPacket: Boolean;
    FKept: Boolean;
  public
    { a connection, which the request then owns }
    constructor Create(ASock: TPySocket);
    { a packet, and the socket that it came from }
    constructor Create(const APacket: TByteArray; ASock: TPySocket);
    destructor Destroy; override;
    property Sock: TPySocket read FSock;
    property Packet: TByteArray read FPacket;
    property IsPacket: Boolean read FIsPacket;
    { someone else frees the request, after process_request has returned }
    property Kept: Boolean read FKept write FKept;
  end;

  { socketserver.BaseRequestHandler }
  TBaseRequestHandler = class
  private
    FRequest: TServerRequest;
    FClientAddress: TSockAddress;
    FServer: TBaseServer;
  public
    constructor Create(ARequest: TServerRequest;
      const AClientAddress: TSockAddress; AServer: TBaseServer); virtual;
    { Setup, Handle and Finish, which the constructor calls in Python }
    procedure Run;
    procedure Setup; virtual;
    procedure Handle; virtual;
    procedure Finish; virtual;
    property Request: TServerRequest read FRequest;
    property ClientAddress: TSockAddress read FClientAddress;
    property Server: TBaseServer read FServer;
  end;
  TRequestHandlerClass = class of TBaseRequestHandler;

  { socketserver.StreamRequestHandler }
  TStreamRequestHandler = class(TBaseRequestHandler)
  private
    FRFile, FWFile: TBinaryIOBase;
    FRBufSize, FWBufSize: Integer;
    FTimeout: Double;
    FDisableNagle: Boolean;
    function GetConnection: TPySocket;
  protected
    procedure InitAttributes; virtual;
  public
    constructor Create(ARequest: TServerRequest;
      const AClientAddress: TSockAddress; AServer: TBaseServer); override;
    destructor Destroy; override;
    procedure Setup; override;
    procedure Finish; override;
    { a line of RFile, with its end }
    function ReadLine: string;
    property Connection: TPySocket read GetConnection;
    property RFile: TBinaryIOBase read FRFile;
    property WFile: TBinaryIOBase read FWFile;
    { default buffer sizes for RFile (-1: buffered) and WFile (0: every
      write is sent at once) }
    property RBufSize: Integer read FRBufSize write FRBufSize;
    property WBufSize: Integer read FWBufSize write FWBufSize;
    { applied to the connection, if it is not TimeoutNone }
    property Timeout: Double read FTimeout write FTimeout;
    property DisableNagleAlgorithm: Boolean read FDisableNagle
      write FDisableNagle;
  end;

  { socketserver.DatagramRequestHandler: Finish sends what is in WFile }
  TDatagramRequestHandler = class(TBaseRequestHandler)
  private
    FRFile, FWFile: TBytesIO;
    function GetPacket: TByteArray;
    function GetSocket: TPySocket;
  public
    destructor Destroy; override;
    procedure Setup; override;
    procedure Finish; override;
    property Packet: TByteArray read GetPacket;
    property Socket: TPySocket read GetSocket;
    property RFile: TBytesIO read FRFile;
    property WFile: TBytesIO read FWFile;
  end;

  { how requests are handled: one at a time, by ThreadingMixIn or by
    ForkingMixIn }
  TServerConcurrency = (scNone, scThreading, scForking);

  { a thread of ThreadingMixIn }
  TRequestThread = class(TThrThread)
  private
    FServer: TBaseServer;
    FRequest: TServerRequest;
    FClientAddress: TSockAddress;
  public
    procedure Run; override;
  end;

  { socketserver.BaseServer, with the attributes of TCPServer }
  TBaseServer = class
  private
    FServerAddress: TSockAddress;
    FHandlerClass: TRequestHandlerClass;
    FSocket: TPySocket;
    FIsShutDown: TThrEvent;
    FShutdownRequest: Boolean;
    FTimeout: Double;
    FAddressFamily, FSocketType: Integer;
    FRequestQueueSize, FMaxPacketSize: Integer;
    FReuseAddress, FReusePort: Boolean;
    FBlockOnClose: Boolean;
    FDaemonThreads: Boolean;
    FThreads: array of TRequestThread;
    procedure ReapThreads;
    procedure JoinThreads;
    procedure HandleRequestNoblock;
    {$IFDEF UNIX}
  private
    FChildren: array of TPid;
    FMaxChildren: Integer;
    procedure DiscardChild(Pid: TPid);
    procedure ProcessInChild(Request: TServerRequest;
      const ClientAddress: TSockAddress);
  public
    { waits for children that have exited }
    procedure CollectChildren(Blocking: Boolean = False);
    { the number of children not waited for }
    function ActiveChildren: Integer;
    property MaxChildren: Integer read FMaxChildren write FMaxChildren;
    {$ENDIF}
  protected
    { sets the class attributes }
    procedure InitAttributes; virtual;
    class function Concurrency: TServerConcurrency; virtual;
    { where HandleError writes: the standard error stream }
    procedure PrintError(const Line: string); virtual;
  public
    constructor Create(const Address: TSockAddress;
      HandlerClass: TRequestHandlerClass; BindAndActivate: Boolean = True);
    constructor Create(const Host: string; Port: Integer;
      HandlerClass: TRequestHandlerClass; BindAndActivate: Boolean = True);
    destructor Destroy; override;
    { called by the constructor }
    procedure ServerBind; virtual;
    procedure ServerActivate; virtual;
    { one request at a time until Shutdown; polls for it every PollInterval
      seconds and ignores Timeout }
    procedure ServeForever(const PollInterval: Double = 0.5);
    { stops ServeForever, which another thread must be running }
    procedure Shutdown;
    { called by the loop of ServeForever }
    procedure ServiceActions; virtual;
    { one request, possibly blocking; respects Timeout }
    procedure HandleRequest;
    procedure HandleTimeout; virtual;
    function GetRequest(out ClientAddress: TSockAddress): TServerRequest;
      virtual;
    { whether to go on with this request }
    function VerifyRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress): Boolean; virtual;
    procedure ProcessRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress); virtual;
    { what a thread does; exception handling included }
    procedure ProcessRequestThread(Request: TServerRequest;
      const ClientAddress: TSockAddress); virtual;
    procedure FinishRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress); virtual;
    procedure ShutdownRequest(Request: TServerRequest); virtual;
    procedure CloseRequest(Request: TServerRequest); virtual;
    procedure HandleError(Request: TServerRequest;
      const ClientAddress: TSockAddress; E: Exception); virtual;
    procedure ServerClose; virtual;
    function Fileno: Integer;
    property ServerAddress: TSockAddress read FServerAddress;
    property RequestHandlerClass: TRequestHandlerClass read FHandlerClass
      write FHandlerClass;
    property Socket: TPySocket read FSocket;
    { of HandleRequest; TimeoutNone or seconds }
    property Timeout: Double read FTimeout write FTimeout;
    { these are for InitAttributes }
    property AddressFamily: Integer read FAddressFamily write FAddressFamily;
    property SocketType: Integer read FSocketType write FSocketType;
    { these work until ServerBind and ServerActivate }
    property RequestQueueSize: Integer read FRequestQueueSize
      write FRequestQueueSize;
    property AllowReuseAddress: Boolean read FReuseAddress
      write FReuseAddress;
    property AllowReusePort: Boolean read FReusePort write FReusePort;
    property MaxPacketSize: Integer read FMaxPacketSize write FMaxPacketSize;
    { threads: whether they are daemons, for which ServerClose does not
      wait. Threads and processes: whether ServerClose waits for them. }
    property DaemonThreads: Boolean read FDaemonThreads write FDaemonThreads;
    property BlockOnClose: Boolean read FBlockOnClose write FBlockOnClose;
  end;

  TTCPServer = class(TBaseServer)
  end;

  TUDPServer = class(TTCPServer)
  protected
    procedure InitAttributes; override;
  public
    procedure ServerActivate; override;
    function GetRequest(out ClientAddress: TSockAddress): TServerRequest;
      override;
    procedure ShutdownRequest(Request: TServerRequest); override;
    procedure CloseRequest(Request: TServerRequest); override;
  end;

  TThreadingTCPServer = class(TTCPServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TThreadingUDPServer = class(TUDPServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  {$IFDEF UNIX}
  TForkingTCPServer = class(TTCPServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TForkingUDPServer = class(TUDPServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  { the address is UnixAddr(Path) }
  TUnixStreamServer = class(TTCPServer)
  protected
    procedure InitAttributes; override;
  end;

  TUnixDatagramServer = class(TUDPServer)
  protected
    procedure InitAttributes; override;
  end;

  TThreadingUnixStreamServer = class(TUnixStreamServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TThreadingUnixDatagramServer = class(TUnixDatagramServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TForkingUnixStreamServer = class(TUnixStreamServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TForkingUnixDatagramServer = class(TUnixDatagramServer)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;
  {$ENDIF}

  { _SocketWriter: a file that sends every write at once }
  TSocketWriter = class(TBufferedIOBase)
  private
    FSock: TPySocket;
  public
    constructor Create(ASock: TPySocket);
    function PyClass: string; override;
    function Writable: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Fileno: PtrInt; override;
  end;

implementation

uses
  Selectors;

type
  { poll/select have the advantage of not requiring any extra file
    descriptor, contrarily to epoll/kqueue (also, they require a single
    syscall). }
  TServerSelector = {$IFDEF UNIX} TPollSelector {$ELSE} TSelectSelector
    {$ENDIF};

{ ---- requests ---- }

constructor TServerRequest.Create(ASock: TPySocket);
begin
  inherited Create;
  { a connection of its own }
  FSock := ASock;
end;

constructor TServerRequest.Create(const APacket: TByteArray;
  ASock: TPySocket);
begin
  inherited Create;
  FPacket := APacket;
  { a packet; the socket belongs to the server }
  FSock := ASock;
  FIsPacket := True;
end;

destructor TServerRequest.Destroy;
begin
  { only a connection is closed here }
  if not FIsPacket then
    FSock.Free;
  inherited Destroy;
end;

{ ---- the server ---- }

constructor TBaseServer.Create(const Address: TSockAddress;
  HandlerClass: TRequestHandlerClass; BindAndActivate: Boolean);
begin
  inherited Create;
  { the values that Python's classes have }
  FTimeout := TimeoutNone;
  FAddressFamily := AF_INET;
  FSocketType := SOCK_STREAM;
  FRequestQueueSize := 5;
  FMaxPacketSize := 8192;
  FBlockOnClose := True;
  {$IFDEF UNIX}
  FMaxChildren := 40;
  {$ENDIF}
  if Concurrency = scForking then
    { collect old children now and then }
    FTimeout := 300;
  { a class of the program can change them before the socket is made }
  InitAttributes;
  FServerAddress := Address;
  FHandlerClass := HandlerClass;
  { not set yet, as the server has not run }
  FIsShutDown := TThrEvent.Create;
  FSocket := TPySocket.Create(FAddressFamily, FSocketType);
  if BindAndActivate then
  begin
    { the destructor calls ServerClose if one of them raises }
    ServerBind;
    ServerActivate;
  end;
end;

constructor TBaseServer.Create(const Host: string; Port: Integer;
  HandlerClass: TRequestHandlerClass; BindAndActivate: Boolean);
begin
  { a host and a port make the address }
  Create(InetAddr(Host, Port), HandlerClass, BindAndActivate);
end;

destructor TBaseServer.Destroy;
var
  I: Integer;
begin
  { not closed by the program }
  if (FSocket <> nil) and not FSocket.Closed then
    try
      ServerClose;
    except
      on E: EPyOSError do
        { a destructor does not raise };
    end;
  { a thread that still runs cannot be freed }
  for I := 0 to High(FThreads) do
    if not FThreads[I].IsAlive then
      FThreads[I].Free;
  FSocket.Free;
  FIsShutDown.Free;
  inherited Destroy;
end;

procedure TBaseServer.InitAttributes;
begin
end;

class function TBaseServer.Concurrency: TServerConcurrency;
begin
  { one request after the other }
  Result := scNone;
end;

procedure TBaseServer.ServerBind;
begin
  if FReuseAddress then
    { allows a new start while old connections are still ending }
    FSocket.SetSockOpt(SOL_SOCKET, SO_REUSEADDR, 1);
  {$IFDEF UNIX}
  { Since Linux 6.12.9, SO_REUSEPORT is not allowed on other address
    families than AF_INET/AF_INET6. }
  if FReusePort and ((FAddressFamily = AF_INET) or
    (FAddressFamily = AF_INET6)) then
    FSocket.SetSockOpt(SOL_SOCKET, SO_REUSEPORT, 1);
  {$ENDIF}
  FSocket.Bind(FServerAddress);
  { the port is known only now if it was 0 }
  FServerAddress := FSocket.GetSockName;
end;

procedure TBaseServer.ServerActivate;
begin
  FSocket.Listen(FRequestQueueSize);
end;

function TBaseServer.Fileno: Integer;
begin
  Result := FSocket.Fileno;
end;

procedure TBaseServer.ServeForever(const PollInterval: Double);
var
  Selector: TServerSelector;
  Ready: Boolean;
begin
  { Shutdown waits for this event }
  FIsShutDown.Clear;
  try
    { XXX: Consider using another file descriptor or connecting to the
      socket to wake this up instead of polling. Polling reduces our
      responsiveness to a shutdown request and wastes cpu at all other
      times. }
    Selector := TServerSelector.Create;
    try
      Selector.RegisterFd(Fileno, EVENT_READ);
      while not FShutdownRequest do
      begin
        if PollInterval = TimeoutNone then
          { nil means that nothing came }
          Ready := Selector.SelectNone <> nil
        else
          Ready := Selector.SelectTimeout(PollInterval) <> nil;
        { bpo-35017: shutdown() called during select(), exit
          immediately. }
        if FShutdownRequest then
          Break;
        if Ready then
          { take the request }
          HandleRequestNoblock;
        { a place for regular work of the program }
        ServiceActions;
      end;
    finally
      Selector.Free;
    end;
  finally
    { ready for another start }
    FShutdownRequest := False;
    FIsShutDown.SetEvent;
  end;
end;

procedure TBaseServer.Shutdown;
{ tell the loop to stop and wait until it has }
begin
  FShutdownRequest := True;
  FIsShutDown.Wait;
end;

procedure TBaseServer.ServiceActions;
begin
  {$IFDEF UNIX}
  { children that have ended are collected in each round }
  if Concurrency = scForking then
    CollectChildren;
  {$ENDIF}
end;

procedure TBaseServer.HandleTimeout;
begin
  {$IFDEF UNIX}
  if Concurrency = scForking then
    CollectChildren;
  {$ENDIF}
end;

{ The distinction between handling, getting, processing and finishing a
  request is fairly arbitrary. Remember:

  - HandleRequest is the top-level call. It calls selector.select(),
    GetRequest, VerifyRequest and ProcessRequest
  - GetRequest is different for stream or datagram sockets
  - ProcessRequest is the place that may fork a new process or create a new
    thread to finish the request
  - FinishRequest creates the request handler, which handles the request }
procedure TBaseServer.HandleRequest;
var
  Selector: TServerSelector;
  Limit, Remaining: Double;
  Deadline: Int64;
  Ready: Boolean;
begin
  { Support people who used socket.settimeout() to escape HandleRequest
    before Timeout was available. }
  { the shorter one of the two times counts }
  Limit := FSocket.GetTimeout;
  if Limit = TimeoutNone then
    Limit := FTimeout
  else if (FTimeout <> TimeoutNone) and (FTimeout < Limit) then
    Limit := FTimeout;
  Deadline := MonotonicNs;
  if Limit <> TimeoutNone then
    Deadline := Deadline + Round(Limit * 1E9);
  Remaining := Limit;
  Selector := TServerSelector.Create;
  try
    { wait until a client comes }
    Selector.RegisterFd(Fileno, EVENT_READ);
    repeat
      if Limit = TimeoutNone then
        Ready := Selector.SelectNone <> nil
      else
        Ready := Selector.SelectTimeout(Remaining) <> nil;
      if Ready then
      begin
        HandleRequestNoblock;
        Exit;
      end;
      if Limit <> TimeoutNone then
      begin
        { nobody came in time }
        if MonotonicNs >= Deadline then
        begin
          HandleTimeout;
          Exit;
        end;
        Remaining := (Deadline - MonotonicNs) / 1E9;
      end;
    until False;
  finally
    Selector.Free;
  end;
end;

{ The selector has said that the socket is readable, so there should be no
  risk of blocking in GetRequest. }
procedure TBaseServer.HandleRequestNoblock;
var
  Request: TServerRequest;
  ClientAddress: TSockAddress;
begin
  try
    { the client may be gone again }
    Request := GetRequest(ClientAddress);
  except
    on E: EPyOSError do
      Exit;
  end;
  try
    if VerifyRequest(Request, ClientAddress) then
      { an error in a request must not stop the server }
      try
        ProcessRequest(Request, ClientAddress);
      except
        { this one stops the program, so pass it on }
        on E: EAbort do
        begin
          ShutdownRequest(Request);
          raise;
        end;
        on E: Exception do
        begin
          HandleError(Request, ClientAddress, E);
          ShutdownRequest(Request);
        end;
      end
    else
      ShutdownRequest(Request);
  finally
    { a thread that still uses it will free it }
    if not Request.Kept then
      Request.Free;
  end;
end;

function TBaseServer.GetRequest(out ClientAddress: TSockAddress):
  TServerRequest;
begin
  { wait for the client and get its address }
  Result := TServerRequest.Create(FSocket.Accept(ClientAddress));
end;

function TBaseServer.VerifyRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress): Boolean;
begin
  { a program can refuse clients here }
  Result := True;
end;

procedure TBaseServer.ProcessRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress);
var
  Thread: TRequestThread;
begin
  case Concurrency of
    scNone:
      begin
        { answer first, then close the connection }
        FinishRequest(Request, ClientAddress);
        ShutdownRequest(Request);
      end;
    scThreading:
      begin
        { tidy up, so that the list does not grow for ever }
        ReapThreads;
        { the thread frees the request }
        Request.Kept := True;
        Thread := TRequestThread.Create;
        Thread.FServer := Self;
        Thread.FRequest := Request;
        Thread.FClientAddress := ClientAddress;
        { a daemon does not keep the program from ending }
        Thread.Daemon := FDaemonThreads;
        SetLength(FThreads, Length(FThreads) + 1);
        FThreads[High(FThreads)] := Thread;
        Thread.Start;
      end;
    scForking:
      {$IFDEF UNIX}
      { the child process does the work }
      ProcessInChild(Request, ClientAddress);
      {$ELSE}
      raise EPyNotImplementedError.Create('no fork() on Windows');
      {$ENDIF}
  end;
end;

procedure TBaseServer.FinishRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress);
var
  Handler: TBaseRequestHandler;
begin
  { a new handler for each request }
  Handler := FHandlerClass.Create(Request, ClientAddress, Self);
  try
    Handler.Run;
  finally
    Handler.Free;
  end;
end;

procedure TBaseServer.ShutdownRequest(Request: TServerRequest);
begin
  try
    { explicitly shutdown. socket.close() merely releases the socket and
      waits for GC to perform the actual close. }
    { no more data will come, but the client can still read }
    Request.Sock.Shutdown(SHUT_WR);
  except
    on E: EPyOSError do
      { some platforms may raise ENOTCONN here };
  end;
  CloseRequest(Request);
end;

procedure TBaseServer.CloseRequest(Request: TServerRequest);
begin
  { the socket goes, the object stays }
  Request.Sock.Close;
end;

procedure TBaseServer.PrintError(const Line: string);
begin
  WriteLn(ErrOutput, Line);
  Flush(ErrOutput);
end;

procedure TBaseServer.HandleError(Request: TServerRequest;
  const ClientAddress: TSockAddress; E: Exception);
var
  Name, Rule, Client: string;
begin
  Rule := StringOfChar('-', 40);
  { print() shows a path as it is }
  Client := AddrRepr(ClientAddress);
  if (ClientAddress.Shape = asUnix) and
    (Copy(ClientAddress.Path, 1, 1) <> #0) then
    { a path without quotes }
    Client := ClientAddress.Path;
  Name := E.ClassName;
  { the name of the Python class if there is one }
  if E is EPyError then
    Name := EPyError(E).PyName;
  if E.Message <> '' then
    Name := Name + ': ' + E.Message;
  { one write, so that the lines of two threads do not mix }
  PrintError(Rule + LineEnding +
    'Exception occurred during processing of request from ' + Client +
    LineEnding + Name + LineEnding + Rule);
end;

procedure TBaseServer.ServerClose;
begin
  { no more clients }
  FSocket.Close;
  { let the running requests finish }
  if FBlockOnClose then
    JoinThreads;
  {$IFDEF UNIX}
  if Concurrency = scForking then
    CollectChildren(FBlockOnClose);
  {$ENDIF}
end;

{ ---- threads ---- }

procedure TRequestThread.Run;
begin
  { the work of the thread }
  FServer.ProcessRequestThread(FRequest, FClientAddress);
end;

procedure TBaseServer.ProcessRequestThread(Request: TServerRequest;
  const ClientAddress: TSockAddress);
begin
  try
    try
      try
        FinishRequest(Request, ClientAddress);
      except
        on E: EAbort do
          { as above: this one is not hidden }
          raise;
        on E: Exception do
          HandleError(Request, ClientAddress, E);
      end;
    finally
      ShutdownRequest(Request);
    end;
  finally
    Request.Free;
  end;
end;

{ forgets the threads that have ended }
procedure TBaseServer.ReapThreads;
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to High(FThreads) do
    { keep the ones that run, moved to the front }
    if FThreads[I].IsAlive then
    begin
      FThreads[N] := FThreads[I];
      Inc(N);
    end
    else
      FThreads[I].Free;
  SetLength(FThreads, N);
end;

{ waits for the threads that are no daemons }
procedure TBaseServer.JoinThreads;
var
  I: Integer;
begin
  for I := 0 to High(FThreads) do
    { daemons are left alone }
    if not FThreads[I].Daemon then
      FThreads[I].Join;
  ReapThreads;
end;

{ ---- processes ---- }

{$IFDEF UNIX}
function TBaseServer.ActiveChildren: Integer;
begin
  { how many children are still running }
  Result := Length(FChildren);
end;

procedure TBaseServer.DiscardChild(Pid: TPid);
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to High(FChildren) do
    { close the gap }
    if FChildren[I] <> Pid then
    begin
      FChildren[N] := FChildren[I];
      Inc(N);
    end;
  SetLength(FChildren, N);
end;

{ os.waitpid: 0 if the child still runs, or -1 }
function WaitForChild(Pid: TPid; Flags: Integer): TPid;
var
  Status: LongInt;
begin
  repeat
    Status := 0;
    Result := FpWaitPid(Pid, Status, Flags);
  { a signal interrupted the waiting: try again }
  until (Result >= 0) or (FpGetErrno <> ESysEINTR);
end;

procedure TBaseServer.CollectChildren(Blocking: Boolean);
var
  I: Integer;
  Pid: TPid;
  Children: array of TPid;
begin
  { If we're above the max number of children, wait and reap them until we
    go back below threshold. Note that we use waitpid(-1) below to be able
    to collect children in size(<defunct children>) syscalls instead of
    size(<children>): the downside is that this might reap children which
    we didn't spawn, which is why we only resort to this when we're above
    max_children. }
  while (FChildren <> nil) and (Length(FChildren) >= FMaxChildren) do
  begin
    Pid := WaitForChild(-1, 0);
    if Pid > 0 then
      DiscardChild(Pid)
    else if FpGetErrno = ESysECHILD then
      { we don't have any children, we're done }
      FChildren := nil
    else
      Break;
  end;
  { Now reap all defunct children. }
  Children := Copy(FChildren);
  for I := 0 to High(Children) do
  begin
    if Blocking then
      Pid := WaitForChild(Children[I], 0)
    else
      { if the child hasn't exited yet, Pid will be 0 and ignored by
        DiscardChild below }
      Pid := WaitForChild(Children[I], WNOHANG);
    { someone else reaped it }
    if (Pid < 0) and (FpGetErrno = ESysECHILD) then
      Pid := Children[I];
    DiscardChild(Pid);
  end;
end;

procedure TBaseServer.ProcessInChild(Request: TServerRequest;
  const ClientAddress: TSockAddress);
var
  Pid: TPid;
  Status: Integer;
begin
  { what is in the buffers must not be written twice }
  Flush(Output);
  Flush(ErrOutput);
  Pid := FpFork;
  if Pid < 0 then
    { no new process: report the error }
    raise EPyOSError.CreateErrno(FpGetErrno, SysErrorMessage(FpGetErrno));
  if Pid > 0 then
  begin
    { Parent process }
    SetLength(FChildren, Length(FChildren) + 1);
    FChildren[High(FChildren)] := Pid;
    { the child has a copy of the connection }
    CloseRequest(Request);
    Exit;
  end;
  { Child process. This must never return, hence FpExit! }
  Status := 1;
  try
    try
      FinishRequest(Request, ClientAddress);
      Status := 0;
    except
      on E: Exception do
        HandleError(Request, ClientAddress, E);
    end;
  finally
    try
      ShutdownRequest(Request);
    finally
      Flush(Output);
      Flush(ErrOutput);
      FpExit(Status);
    end;
  end;
end;
{$ENDIF}

{ ---- UDP ---- }

procedure TUDPServer.InitAttributes;
begin
  inherited InitAttributes;
  { packets instead of a stream }
  SocketType := SOCK_DGRAM;
end;

procedure TUDPServer.ServerActivate;
begin
  { No need to call listen() for UDP. }
end;

function TUDPServer.GetRequest(out ClientAddress: TSockAddress):
  TServerRequest;
var
  Data: TByteArray;
begin
  { a packet is a whole request }
  Data := Socket.RecvFrom(MaxPacketSize, ClientAddress);
  Result := TServerRequest.Create(Data, Socket);
end;

procedure TUDPServer.ShutdownRequest(Request: TServerRequest);
begin
  { No need to shutdown anything. }
  CloseRequest(Request);
end;

procedure TUDPServer.CloseRequest(Request: TServerRequest);
begin
  { No need to close anything: the socket is the server's. }
  Assert(Request.IsPacket);
end;

{ ---- the other servers ---- }

class function TThreadingTCPServer.Concurrency: TServerConcurrency;
begin
  { only the way of handling requests differs }
  Result := scThreading;
end;

class function TThreadingUDPServer.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

{$IFDEF UNIX}
class function TForkingTCPServer.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;

class function TForkingUDPServer.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;

procedure TUnixStreamServer.InitAttributes;
begin
  inherited InitAttributes;
  { a path in the file system instead of a host }
  AddressFamily := AF_UNIX;
end;

procedure TUnixDatagramServer.InitAttributes;
begin
  { the same for packets }
  inherited InitAttributes;
  AddressFamily := AF_UNIX;
end;

class function TThreadingUnixStreamServer.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

class function TThreadingUnixDatagramServer.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

class function TForkingUnixStreamServer.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;

class function TForkingUnixDatagramServer.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;
{$ENDIF}

{ ---- handlers ---- }

constructor TBaseRequestHandler.Create(ARequest: TServerRequest;
  const AClientAddress: TSockAddress; AServer: TBaseServer);
begin
  inherited Create;
  FRequest := ARequest;
  { kept for Handle, which has no parameters }
  FClientAddress := AClientAddress;
  FServer := AServer;
end;

procedure TBaseRequestHandler.Run;
begin
  { Finish runs even when Handle fails }
  Setup;
  try
    Handle;
  finally
    Finish;
  end;
end;

procedure TBaseRequestHandler.Setup;
begin
end;

procedure TBaseRequestHandler.Handle;
begin
end;

procedure TBaseRequestHandler.Finish;
begin
end;

{ The following two classes make it possible to use the same service class
  for stream or datagram servers. Each class sets up RFile, from which the
  request is read, and WFile, to which the reply is written. }

constructor TStreamRequestHandler.Create(ARequest: TServerRequest;
  const AClientAddress: TSockAddress; AServer: TBaseServer);
begin
  inherited Create(ARequest, AClientAddress, AServer);
  { We default RFile to buffered because otherwise it could be really slow
    for large data (a recv() call per byte); we make WFile unbuffered
    because (a) often after a write() we want to read and we need to flush
    the line; (b) big writes to unbuffered files are typically optimized by
    stdio even when big reads aren't. }
  FRBufSize := -1;
  FWBufSize := 0;
  FTimeout := TimeoutNone;
  { a class of the program can change them }
  InitAttributes;
end;

destructor TStreamRequestHandler.Destroy;
begin
  FWFile.Free;
  FRFile.Free;
  inherited Destroy;
end;

procedure TStreamRequestHandler.InitAttributes;
begin
end;

function TStreamRequestHandler.GetConnection: TPySocket;
begin
  { another name for the same socket }
  Result := Request.Sock;
end;

procedure TStreamRequestHandler.Setup;
begin
  { the time limit of the handler, not of the server }
  if FTimeout <> TimeoutNone then
    Connection.SetTimeout(FTimeout);
  if FDisableNagle then
    Connection.SetSockOpt(IPPROTO_TCP, TCP_NODELAY, 1);
  { one file to read from and one to write to }
  FRFile := Connection.MakeBinary('rb', FRBufSize);
  if FWBufSize = 0 then
    FWFile := TSocketWriter.Create(Connection)
  else
    FWFile := Connection.MakeBinary('wb', FWBufSize);
end;

procedure TStreamRequestHandler.Finish;
begin
  { the handler may have closed it itself }
  if not FWFile.Closed then
    try
      FWFile.Flush;
    except
      on E: EPyOSError do
        { A final socket error may have occurred here, such as the local
          error ECONNABORTED. };
    end;
  FWFile.Close;
  FRFile.Close;
end;

function TStreamRequestHandler.ReadLine: string;
var
  Line: TByteArray;
begin
  { the bytes of a line, with its line end }
  Line := FRFile.ReadLine;
  Result := '';
  SetString(Result, PAnsiChar(Line), Length(Line));
end;

constructor TSocketWriter.Create(ASock: TPySocket);
begin
  inherited Create;
  FSock := ASock;
end;

function TSocketWriter.PyClass: string;
begin
  Result := 'socketserver._SocketWriter';
end;

function TSocketWriter.Writable: Boolean;
begin
  Result := True;
end;

function TSocketWriter.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  { sends everything, so no part is left over }
  FSock.SendAllBuf(Buf, Count);
  Result := Count;
end;

function TSocketWriter.Fileno: PtrInt;
begin
  Result := FSock.Fileno;
end;

destructor TDatagramRequestHandler.Destroy;
begin
  FWFile.Free;
  FRFile.Free;
  inherited Destroy;
end;

function TDatagramRequestHandler.GetPacket: TByteArray;
begin
  Result := Request.Packet;
end;

function TDatagramRequestHandler.GetSocket: TPySocket;
begin
  Result := Request.Sock;
end;

procedure TDatagramRequestHandler.Setup;
begin
  { the packet is read like a file }
  FRFile := TBytesIO.Create(Packet);
  FWFile := TBytesIO.Create;
end;

procedure TDatagramRequestHandler.Finish;
begin
  { everything that was written goes back as one packet }
  Socket.SendTo(FWFile.GetValue, ClientAddress);
end;

end.
