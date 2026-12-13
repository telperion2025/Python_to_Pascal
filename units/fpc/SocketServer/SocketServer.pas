unit SocketServer;

{ SocketServer - Pascal port of Python's socketserver
  module (subset).

  Ported from CPython 3.12 Lib/socketserver.py: BaseServer
  (server_bind/server_activate lifecycle,
  handle_request, serve_forever with shutdown flag,
  server_close), TCPServer/UDPServer, StreamRequestHandler
  (buffered rfile via a buffered fd reader, unbuffered
  wfile), DatagramRequestHandler, and the threading
  mixins (ThreadingTCPServer/ThreadingUDPServer with
  daemon-thread joining on close).

  Documented gaps and adaptations:
  - Addresses are TServerAddress records (Host string,
    Port integer) for AF_INET instead of (host, port)
    tuples; AF_INET6/Unix servers are not ported.
  - Handlers are Pascal classes created by the server;
    the server driver calls Setup/Handle/Finish in
    order (CPython runs them from the handler
    constructor). RequestHandlerClass is a class
    reference type.
  - Request/response streams are TStream objects over
    the accepted fd (rfile is buffered like CPython's
    default rbufsize=-1; wfile is the raw fd stream,
    matching wbufsize=0).
  - ForkingMixIn is not ported. StreamRequestHandler
    timeout handling is not ported (blocking sockets).
  - Errors raise ESocketServerOSError with CPython
    '[Errno N] ...' message text. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Sockets, SyncObjs;

type
  ESocketServerError = class(Exception);
  ESocketServerOSError = class(ESocketServerError);

  TServerAddress = record
    Host: string;
    Port: Integer;
  end;

  TBaseServer = class;

  TRequestHandler = class
  protected
    FServer: TBaseServer;
    FRequestFd: Integer;
    FClientAddress: TServerAddress;
    FRFile: TStream;
    FWFile: TStream;
    FPacket: TByteArray;
  public
    constructor Create(AServer: TBaseServer;
      AFd: Integer; const AClientAddress: TServerAddress);
    destructor Destroy; override;
    procedure Setup; virtual;
    procedure Handle; virtual; abstract;
    procedure Finish; virtual;
    property Server: TBaseServer read FServer;
    property RequestFd: Integer read FRequestFd;
    property ClientAddress: TServerAddress
      read FClientAddress;
    property RFile: TStream read FRFile;
    property WFile: TStream read FWFile;
    property Packet: TByteArray read FPacket
      write FPacket;
  end;

  TRequestHandlerClass = class of TRequestHandler;

  TStreamRequestHandler = class(TRequestHandler)
  public
    procedure Setup; override;
    procedure Finish; override;
    function ReadLine: string;
  end;

  TDatagramRequestHandler = class(TRequestHandler)
  public
    procedure SendResponse(const Data: TByteArray);
  end;

  TBaseServer = class
  protected
    FServerAddress: TServerAddress;
    FHandlerClass: TRequestHandlerClass;
    FSocketFd: Integer;
    FRequestQueueSize: Integer;
    FAllowReuseAddress: Boolean;
    FShutdownRequested: Integer;
    FStreamServer: Boolean;
    function SocketType: Integer; virtual;
    procedure FinishRequest(Handler: TRequestHandler);
    function GetRequestStream(
      out ClientAddress: TServerAddress): Integer; virtual;
    function GetRequestDatagram(
      out Data: TByteArray;
      out ClientAddress: TServerAddress): Boolean; virtual;
    procedure ProcessOneReady;
  public
    constructor Create(const Address: TServerAddress;
      HandlerClass: TRequestHandlerClass;
      BindAndActivate: Boolean = True);
    destructor Destroy; override;
    procedure ServerBind; virtual;
    procedure ServerActivate; virtual;
    function GetRequest: Integer; virtual;
    procedure ProcessRequest(RequestFd: Integer;
      const ClientAddress: TServerAddress); virtual;
    procedure ProcessRequestPacket(const Data: TByteArray;
      const ClientAddress: TServerAddress); virtual;
    { Non-virtual workers (thread entry points must not
      re-dispatch to the threading overrides). }
    procedure FinishRequestOnFd(RequestFd: Integer;
      const ClientAddress: TServerAddress);
    procedure FinishPacketOnFd(const Data: TByteArray;
      const ClientAddress: TServerAddress);
    procedure HandleRequest;
    procedure ServeForever(PollInterval: Double = 0.5);
    procedure Shutdown;
    procedure ServerClose; virtual;
    property ServerAddress: TServerAddress
      read FServerAddress;
    property RequestQueueSize: Integer
      read FRequestQueueSize write FRequestQueueSize;
    property AllowReuseAddress: Boolean
      read FAllowReuseAddress write FAllowReuseAddress;
    property SocketFd: Integer read FSocketFd;
    property RequestHandlerClass: TRequestHandlerClass
      read FHandlerClass;
    function BuildSockAddr(const Addr: TServerAddress;
      out SockLen: Integer): TInetSockAddr;
  end;

  TTCPServer = class(TBaseServer)
  public
    constructor Create(const Address: TServerAddress;
      HandlerClass: TRequestHandlerClass;
      BindAndActivate: Boolean = True);
  protected
    function SocketType: Integer; override;
  end;

  TUDPServer = class(TBaseServer)
  public
    constructor Create(const Address: TServerAddress;
      HandlerClass: TRequestHandlerClass;
      BindAndActivate: Boolean = True);
    procedure ServerActivate; override;
  protected
    function SocketType: Integer; override;
  end;

  TThreadingMixIn = class
  protected
    procedure TrackThreadBegin(AThread: TThread);
    procedure TrackThreadEnd(AThread: TThread);
  public
    FThreads: TList;
    FThreadLock: TCriticalSection;
    FDaemonThreads: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure JoinThreads;
  end;

  TThreadingTCPServer = class;
  TThreadingUDPServer = class;

  TThreadingTCPServer = class(TTCPServer)
  private
    FMixin: TThreadingMixIn;
  public
    constructor Create(const Address: TServerAddress;
      HandlerClass: TRequestHandlerClass;
      BindAndActivate: Boolean = True);
    destructor Destroy; override;
    procedure ProcessRequest(RequestFd: Integer;
      const ClientAddress: TServerAddress); override;
    procedure ServerClose; override;
    function GetDaemonThreads: Boolean;
    procedure SetDaemonThreads(V: Boolean);
    property DaemonThreads: Boolean
      read GetDaemonThreads write SetDaemonThreads;
  end;

  TThreadingUDPServer = class(TUDPServer)
  private
    FMixin: TThreadingMixIn;
  public
    constructor Create(const Address: TServerAddress;
      HandlerClass: TRequestHandlerClass;
      BindAndActivate: Boolean = True);
    destructor Destroy; override;
    procedure ProcessRequestPacket(const Data: TByteArray;
      const ClientAddress: TServerAddress); override;
    procedure ServerClose; override;
    function GetDaemonThreads: Boolean;
    procedure SetDaemonThreads(V: Boolean);
    property DaemonThreads: Boolean
      read GetDaemonThreads write SetDaemonThreads;
  end;

implementation

uses
  BaseUnix, UnixType;

type
  TFdStream = class(TStream)
  private
    FFd: Integer;
    FOwnFd: Boolean;
  public
    constructor CreateFd(AFd: Integer; OwnFd: Boolean);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetSize: Int64; override;
  end;

constructor TFdStream.CreateFd(AFd: Integer; OwnFd: Boolean);
begin
  inherited Create;
  FFd := AFd;
  FOwnFd := OwnFd;
end;

destructor TFdStream.Destroy;
begin
  if FOwnFd and (FFd >= 0) then
    FpClose(FFd);
  inherited Destroy;
end;

function TFdStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := FpRead(FFd, Buffer, NativeUInt(Count));
end;

function TFdStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FpWrite(FFd, Buffer, NativeUInt(Count));
end;

function TFdStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  case Origin of
    soBeginning: Result := FpLseek(FFd, Offset, 0);
    soCurrent: Result := FpLseek(FFd, Offset, 1);
  else
    Result := FpLseek(FFd, Offset, 2);
  end;
end;

function TFdStream.GetSize: Int64;
begin
  Result := 0;
end;

type
  TBufferedReader = class(TStream)
  private
    FInner: TStream;
    FBuf: array[0..8191] of Byte;
    FPos, FLen: Integer;
  public
    constructor Create(AInner: TStream);
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function ReadLineBytes: TByteArray;
  end;

constructor TBufferedReader.Create(AInner: TStream);
begin
  inherited Create;
  FInner := AInner;
  FPos := 0;
  FLen := 0;
end;

function TBufferedReader.Read(var Buffer;
  Count: LongInt): LongInt;
var
  Dest: PByte;
  N, Take: Integer;
begin
  Result := 0;
  Dest := @Buffer;
  while Count > 0 do
  begin
    if FPos >= FLen then
    begin
      FLen := FInner.Read(FBuf, SizeOf(FBuf));
      FPos := 0;
      if FLen <= 0 then
        Exit;
    end;
    Take := FLen - FPos;
    if Take > Count then
      Take := Count;
    Move(FBuf[FPos], Dest^, Take);
    Inc(FPos, Take);
    Inc(Dest, Take);
    Inc(Result, Take);
    Dec(Count, Take);
  end;
end;

function TBufferedReader.Write(const Buffer;
  Count: LongInt): LongInt;
begin
  Result := 0;
end;

function TBufferedReader.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  Result := 0;
end;

function TBufferedReader.ReadLineBytes: TByteArray;
var
  B: Byte;
  N: Integer;
begin
  Result := nil;
  while True do
  begin
    N := Read(B, 1);
    if N = 0 then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := B;
    if B = 10 then
      Exit;
  end;
end;

function AddrStrOf(const SA: TInetSockAddr): string; forward;

function OSErrorOf(const Msg: string): ESocketServerOSError;
begin
  Result := ESocketServerOSError.Create(Format(
    '[Errno %d] %s', [GetLastOSError,
    SysErrorMessage(GetLastOSError)]));
end;

{ ---- handlers ---- }

constructor TRequestHandler.Create(AServer: TBaseServer;
  AFd: Integer; const AClientAddress: TServerAddress);
begin
  inherited Create;
  FServer := AServer;
  FRequestFd := AFd;
  FClientAddress := AClientAddress;
  FRFile := nil;
  FWFile := nil;
  FPacket := nil;
end;

destructor TRequestHandler.Destroy;
begin
  inherited Destroy;
end;

procedure TRequestHandler.Setup;
begin
end;

procedure TRequestHandler.Finish;
begin
end;

procedure TStreamRequestHandler.Setup;
var
  FdStream: TFdStream;
begin
  FdStream := TFdStream.CreateFd(FRequestFd, False);
  FWFile := FdStream;
  FRFile := TBufferedReader.Create(FdStream);
end;

procedure TStreamRequestHandler.Finish;
begin
  { wfile is unbuffered (wbufsize=0): nothing to flush }
  if FRFile <> nil then
  begin
    FRFile.Free;
    FRFile := nil;
  end;
  if FWFile <> nil then
  begin
    FWFile.Free;
    FWFile := nil;
  end;
end;

function TStreamRequestHandler.ReadLine: string;
var
  Data: TByteArray;
  I: Integer;
begin
  Data := TBufferedReader(FRFile).ReadLineBytes;
  Result := '';
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I + 1] := Chr(Data[I]);
end;

procedure TDatagramRequestHandler.SendResponse(
  const Data: TByteArray);
var
  SA: TInetSockAddr;
  Len: Integer;
  Sent: Integer;
begin
  if FServer.SocketFd < 0 then
    Exit;
  SA := FServer.BuildSockAddr(FClientAddress, Len);
  Sent := fpSendTo(FServer.SocketFd, Pointer(Data),
    Length(Data), 0, PSockAddr(@SA), Len);
  if Sent < 0 then
    raise OSErrorOf('');
end;

{ ---- base server ---- }

constructor TBaseServer.Create(
  const Address: TServerAddress;
  HandlerClass: TRequestHandlerClass;
  BindAndActivate: Boolean);
begin
  inherited Create;
  FServerAddress := Address;
  FHandlerClass := HandlerClass;
  FSocketFd := -1;
  FRequestQueueSize := 5;
  FAllowReuseAddress := False;
  FShutdownRequested := 0;
  FStreamServer := SocketType = SOCK_STREAM;
  if BindAndActivate then
  begin
    ServerBind;
    ServerActivate;
  end;
end;

destructor TBaseServer.Destroy;
begin
  ServerClose;
  inherited Destroy;
end;

function TBaseServer.SocketType: Integer;
begin
  Result := SOCK_STREAM;
end;

function TBaseServer.BuildSockAddr(
  const Addr: TServerAddress;
  out SockLen: Integer): TInetSockAddr;
var
  Host: TInAddr;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.sin_family := AF_INET;
  Result.sin_port := htons(Word(Addr.Port));
  if (Addr.Host = '') or (Addr.Host = '0.0.0.0') then
    Result.sin_addr.s_addr := 0
  else
  begin
    Host := StrToHostAddr(Addr.Host);
    Result.sin_addr.s_addr := htonl(Host.s_addr);
  end;
  SockLen := SizeOf(Result);
end;

procedure TBaseServer.ServerBind;
var
  SA: TInetSockAddr;
  SockLen: Integer;
  Reuse: cint;
  BoundAddr: TInetSockAddr;
  BoundLen: LongWord;
begin
  FSocketFd := fpSocket(AF_INET, SocketType, 0);
  if FSocketFd < 0 then
    raise OSErrorOf('');
  if FAllowReuseAddress then
  begin
    Reuse := 1;
    fpSetSockOpt(FSocketFd, SOL_SOCKET, SO_REUSEADDR,
      @Reuse, SizeOf(Reuse));
  end;
  SA := BuildSockAddr(FServerAddress, SockLen);
  if fpBind(FSocketFd, PSockAddr(@SA), SockLen) <> 0 then
  begin
    fpClose(FSocketFd);
    FSocketFd := -1;
    raise OSErrorOf('');
  end;
  FillChar(BoundAddr, SizeOf(BoundAddr), 0);
  BoundLen := SizeOf(BoundAddr);
  if fpGetSockName(FSocketFd, PSockAddr(@BoundAddr),
    @BoundLen) = 0 then
  begin
    FServerAddress.Port := ntohs(BoundAddr.sin_port);
    if FServerAddress.Host = '' then
      FServerAddress.Host := AddrStrOf(BoundAddr);
  end;
end;

procedure TBaseServer.ServerActivate;
begin
  if fpListen(FSocketFd, FRequestQueueSize) <> 0 then
    raise OSErrorOf('');
end;

function AddrStrOf(const SA: TInetSockAddr): string;
var
  A: Cardinal;
begin
  A := ntohl(SA.sin_addr.s_addr);
  Result := IntToStr((A shr 24) and $FF) + '.' +
    IntToStr((A shr 16) and $FF) + '.' +
    IntToStr((A shr 8) and $FF) + '.' +
    IntToStr(A and $FF);
end;

function AddrOf(const SA: TInetSockAddr): TServerAddress;
begin
  Result.Host := AddrStrOf(SA);
  Result.Port := ntohs(SA.sin_port);
end;

function TBaseServer.GetRequestStream(
  out ClientAddress: TServerAddress): Integer;
var
  SA: TInetSockAddr;
  Len: LongWord;
begin
  FillChar(SA, SizeOf(SA), 0);
  Len := SizeOf(SA);
  Result := fpAccept(FSocketFd, PSockAddr(@SA), @Len);
  if Result < 0 then
    raise OSErrorOf('');
  ClientAddress := AddrOf(SA);
end;

function TBaseServer.GetRequestDatagram(
  out Data: TByteArray;
  out ClientAddress: TServerAddress): Boolean;
var
  SA: TInetSockAddr;
  Len: LongWord;
  Buf: array[0..65534] of Byte;
  N: Integer;
begin
  FillChar(SA, SizeOf(SA), 0);
  Len := SizeOf(SA);
  N := fpRecvFrom(FSocketFd, @Buf[0], SizeOf(Buf), 0,
    PSockAddr(@SA), @Len);
  if N < 0 then
    raise OSErrorOf('');
  SetLength(Data, N);
  if N > 0 then
    Move(Buf[0], Data[0], N);
  ClientAddress := AddrOf(SA);
  Result := True;
end;

function TBaseServer.GetRequest: Integer;
var
  Addr: TServerAddress;
begin
  Result := GetRequestStream(Addr);
end;

procedure TBaseServer.FinishRequest(Handler: TRequestHandler);
begin
  Handler.Setup;
  Handler.Handle;
  Handler.Finish;
end;

procedure TBaseServer.ProcessRequest(RequestFd: Integer;
  const ClientAddress: TServerAddress);
begin
  FinishRequestOnFd(RequestFd, ClientAddress);
end;

procedure TBaseServer.FinishRequestOnFd(RequestFd: Integer;
  const ClientAddress: TServerAddress);
var
  Handler: TRequestHandler;
begin
  Handler := FHandlerClass.Create(Self, RequestFd,
    ClientAddress);
  try
    FinishRequest(Handler);
  finally
    Handler.Free;
    if RequestFd >= 0 then
    begin
      fpShutdown(RequestFd, 2);
      fpClose(RequestFd);
    end;
  end;
end;

procedure TBaseServer.ProcessRequestPacket(
  const Data: TByteArray;
  const ClientAddress: TServerAddress);
begin
  FinishPacketOnFd(Data, ClientAddress);
end;

procedure TBaseServer.FinishPacketOnFd(
  const Data: TByteArray;
  const ClientAddress: TServerAddress);
var
  Handler: TRequestHandler;
begin
  Handler := FHandlerClass.Create(Self, FSocketFd,
    ClientAddress);
  Handler.Packet := System.Copy(Data);
  try
    FinishRequest(Handler);
  finally
    Handler.Free;
  end;
end;

procedure TBaseServer.ProcessOneReady;
var
  Addr: TServerAddress;
  Fd: Integer;
  Data: TByteArray;
begin
  if FStreamServer then
  begin
    Fd := GetRequestStream(Addr);
    ProcessRequest(Fd, Addr);
  end
  else
  begin
    GetRequestDatagram(Data, Addr);
    ProcessRequestPacket(Data, Addr);
  end;
end;

procedure TBaseServer.HandleRequest;
begin
  ProcessOneReady;
end;

procedure TBaseServer.ServeForever(PollInterval: Double);
var
  Pfd: TPollFd;
  Rc: Integer;
  TimeoutMs: Integer;
begin
  TimeoutMs := Integer(Round(PollInterval * 1000));
  if TimeoutMs < 0 then
    TimeoutMs := 0;
  while FShutdownRequested = 0 do
  begin
    Pfd.fd := FSocketFd;
    Pfd.events := POLLIN;
    Pfd.revents := 0;
    Rc := FpPoll(@Pfd, 1, TimeoutMs);
    if Rc < 0 then
    begin
      if GetLastOSError = 4 then
        Continue;
      Raise OSErrorOf('');
    end;
    if Rc > 0 then
    begin
      try
        ProcessOneReady;
      except
        on E: ESocketServerOSError do
          ;
      end;
    end;
  end;
end;

procedure TBaseServer.Shutdown;
begin
  InterlockedCompareExchange(FShutdownRequested, 1, 0);
end;

procedure TBaseServer.ServerClose;
begin
  if FSocketFd >= 0 then
  begin
    fpClose(FSocketFd);
    FSocketFd := -1;
  end;
end;

{ ---- TCP / UDP ---- }

constructor TTCPServer.Create(
  const Address: TServerAddress;
  HandlerClass: TRequestHandlerClass;
  BindAndActivate: Boolean);
begin
  inherited Create(Address, HandlerClass, BindAndActivate);
end;

function TTCPServer.SocketType: Integer;
begin
  Result := SOCK_STREAM;
end;

constructor TUDPServer.Create(
  const Address: TServerAddress;
  HandlerClass: TRequestHandlerClass;
  BindAndActivate: Boolean);
begin
  inherited Create(Address, HandlerClass, BindAndActivate);
end;

function TUDPServer.SocketType: Integer;
begin
  Result := SOCK_DGRAM;
end;

procedure TUDPServer.ServerActivate;
begin
  { datagram servers do not listen }
end;

{ ---- threading mixin ---- }

constructor TThreadingMixIn.Create;
begin
  FThreads := TList.Create;
  FThreadLock := TCriticalSection.Create;
  FDaemonThreads := False;
end;

destructor TThreadingMixIn.Destroy;
begin
  JoinThreads;
  FThreads.Free;
  FThreadLock.Free;
end;

procedure TThreadingMixIn.TrackThreadBegin(AThread: TThread);
begin
  FThreadLock.Acquire;
  try
    FThreads.Add(AThread);
  finally
    FThreadLock.Release;
  end;
end;

procedure TThreadingMixIn.TrackThreadEnd(AThread: TThread);
begin
  FThreadLock.Acquire;
  try
    FThreads.Remove(AThread);
  finally
    FThreadLock.Release;
  end;
end;

function TThreadingTCPServer.GetDaemonThreads: Boolean;
begin
  Result := FMixin.FDaemonThreads;
end;

procedure TThreadingTCPServer.SetDaemonThreads(V: Boolean);
begin
  FMixin.FDaemonThreads := V;
end;

function TThreadingUDPServer.GetDaemonThreads: Boolean;
begin
  Result := FMixin.FDaemonThreads;
end;

procedure TThreadingUDPServer.SetDaemonThreads(V: Boolean);
begin
  FMixin.FDaemonThreads := V;
end;

procedure TThreadingMixIn.JoinThreads;
var
  Threads: TList;
  I: Integer;
begin
  if FDaemonThreads then
    Exit;
  FThreadLock.Acquire;
  try
    Threads := TList.Create;
    Threads.AddList(FThreads);
  finally
    FThreadLock.Release;
  end;
  try
    for I := 0 to Threads.Count - 1 do
      TThread(Threads[I]).WaitFor;
  finally
    Threads.Free;
  end;
end;

type
  TRequestThread = class(TThread)
  private
    FServer: TBaseServer;
    FMixin: TThreadingMixIn;
    FIsThreadingTCP: Boolean;
    FFd: Integer;
    FAddr: TServerAddress;
    FData: TByteArray;
    FIsDatagram: Boolean;
  public
    constructor CreateTCP(AServer: TThreadingTCPServer;
      AFd: Integer; const AAddr: TServerAddress);
    constructor CreateUDP(AServer: TThreadingUDPServer;
      const AData: TByteArray;
      const AAddr: TServerAddress);
    procedure Execute; override;
  end;

constructor TRequestThread.CreateTCP(
  AServer: TThreadingTCPServer; AFd: Integer;
  const AAddr: TServerAddress);
begin
  inherited Create(True);
  FServer := AServer;
  FMixin := AServer.FMixin;
  FIsThreadingTCP := True;
  FFd := AFd;
  FAddr := AAddr;
  FIsDatagram := False;
  FreeOnTerminate := False;
end;

constructor TRequestThread.CreateUDP(
  AServer: TThreadingUDPServer;
  const AData: TByteArray;
  const AAddr: TServerAddress);
begin
  inherited Create(True);
  FServer := AServer;
  FMixin := AServer.FMixin;
  FIsThreadingTCP := False;
  FFd := -1;
  FData := System.Copy(AData);
  FAddr := AAddr;
  FIsDatagram := True;
  FreeOnTerminate := False;
end;

procedure TRequestThread.Execute;
begin
  try
    if FIsDatagram then
      FServer.FinishPacketOnFd(FData, FAddr)
    else
      FServer.FinishRequestOnFd(FFd, FAddr);
  finally
    FMixin.TrackThreadEnd(Self);
  end;
end;

constructor TThreadingTCPServer.Create(
  const Address: TServerAddress;
  HandlerClass: TRequestHandlerClass;
  BindAndActivate: Boolean);
begin
  FMixin := TThreadingMixIn.Create;
  inherited Create(Address, HandlerClass, BindAndActivate);
end;

destructor TThreadingTCPServer.Destroy;
begin
  inherited Destroy;
  FMixin.Free;
end;

procedure TThreadingTCPServer.ProcessRequest(
  RequestFd: Integer;
  const ClientAddress: TServerAddress);
var
  Th: TRequestThread;
begin
  Th := TRequestThread.CreateTCP(Self, RequestFd,
    ClientAddress);
  FMixin.TrackThreadBegin(Th);
  Th.Start;
end;

procedure TThreadingTCPServer.ServerClose;
begin
  inherited ServerClose;
  FMixin.JoinThreads;
end;

constructor TThreadingUDPServer.Create(
  const Address: TServerAddress;
  HandlerClass: TRequestHandlerClass;
  BindAndActivate: Boolean);
begin
  FMixin := TThreadingMixIn.Create;
  inherited Create(Address, HandlerClass, BindAndActivate);
end;

destructor TThreadingUDPServer.Destroy;
begin
  inherited Destroy;
  FMixin.Free;
end;

procedure TThreadingUDPServer.ProcessRequestPacket(
  const Data: TByteArray;
  const ClientAddress: TServerAddress);
var
  Th: TRequestThread;
begin
  Th := TRequestThread.CreateUDP(Self, Data, ClientAddress);
  FMixin.TrackThreadBegin(Th);
  Th.Start;
end;

procedure TThreadingUDPServer.ServerClose;
begin
  inherited ServerClose;
  FMixin.JoinThreads;
end;

function libc_signal(Sig: Integer;
  Handler: Pointer): Pointer; cdecl;
  external 'c' name 'signal';

initialization
{$ifdef unix}
  libc_signal(SIGPIPE, Pointer(1));
{$endif}

end.
