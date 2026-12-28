unit WebSockets;

{ WebSockets - WebSocket clients and servers.

  Translated from the package websockets 17.4 for Python (BSD-3-Clause; see
  NOTICE.md and LICENSE-websockets.txt): the interface with threads,
  websockets.sync, over the protocol without input and output that all
  interfaces of the package share. This unit has sync/connection.py,
  sync/messages.py, sync/client.py, sync/server.py and sync/utils.py; the
  units WsCommon, WsDeflate and WsProtocol have the rest.

  A client:

    Ws := WebSockets.Connect('ws://localhost:8765/');
    try
      Ws.Send('hello');
      WriteLn(Ws.Recv);
      Ws.Close;
    finally
      Ws.Free;
    end;

  A server, whose handler runs in a thread for each connection:

    Server := WebSockets.Serve(@Chat.Handle, 'localhost', 8765);
    Server.ServeForever;

  On Unix a program must have the unit cthreads first in its uses clause.

  Adaptations:
  - The many arguments of connect() and serve() are the fields of a record,
    which ConnectOptions and ServeOptions fill with the usual values. A
    time of THR_NONE and a size of -1 stand for None, as does an empty text
    or list.
  - Connect gives an open connection, which the caller closes and frees.
    Free without Close drops the connection. The connection of a server
    belongs to the server, which closes it after the handler.
  - The class reconnect is TWsConnector. The loop "for websocket in
    reconnect(...)" is RunForever, with the body of the loop as a method.
  - recv() gives a text or bytes in Python. Here Recv gives the data of
    either, RecvMessage tells which it was, and RecvText and RecvBytes are
    recv(decode=True) and recv(decode=False). RecvStreaming is a loop over
    NextFragment.
  - send() is Send for text, and SendBytes and SendBinary for bytes;
    SendFragments takes the parts of a message from a function.
  - ping() gives an interface, which counts its users itself.
  - A server that has no handler running a connection any more frees it, so
    a list of connections must be asked for with HoldConnections and given
    back. Broadcast of a server does that.
  - Start, which Python does not have, serves in a thread of its own.
  - Two threads may use a TLS connection at once, one to receive and one to
    send; OpenSSL does not allow that, so here they take turns.

  Not there: the interfaces of the package with asyncio and trio and the old
  one (legacy), the router (it needs the package werkzeug), TLS inside the
  TLS of an https proxy, and warnings for old names. A SOCKS proxy raises
  ImportError, as in Python without the package python-socks. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Threading, QueueX, SocketX, Ssl, Logging,
  Selectors, WsCommon, WsDeflate, WsProtocol;

const
  { the proxy of the environment, as proxy=True }
  WS_PROXY_AUTO = '*';

type
  { Deadline }
  TWsDeadline = record
    HasEnd: Boolean;
    EndTime: Double;
  end;

  TWsMessage = record
    IsText: Boolean;
    Data: RawByteString;
  end;

  { which kind of data recv() should check: text must be UTF-8 }
  TWsDecode = (dcByFrame, dcText, dcBytes);

  TWsNotify = procedure of object;
  { the next part of a message; False at the end }
  TWsNextChunk = function(out Chunk: RawByteString): Boolean of object;

  { Assembler: puts messages together from frames. One thread puts them,
    another gets the messages. }
  TWsAssembler = class
  private type
    TFrameQueue = specialize TPySimpleQueue<TWsFrame>;
  private
    FMutex: TThrLock;
    FFrames: TFrameQueue;
    FHigh, FLow: Integer;
    FPause, FResume: TWsNotify;
    FPaused, FGetInProgress, FClosed: Boolean;
    { of a message that is read in parts }
    FStreaming, FStreamDone: Boolean;
    FStreamMode: TWsDecode;
    FStreamRest: RawByteString;
    function GetNextFrame(const Deadline: TWsDeadline): TWsFrame;
    procedure ResetQueue(const Frames: array of TWsFrame);
    procedure StartGet;
    procedure MaybePause;
    procedure MaybeResume;
  public
    { Pause is called with more than High frames, and Resume when only Low
      are left. -1 for None; without Low it is a quarter of High. }
    constructor Create(High: Integer = -1; Low: Integer = -1;
      Pause: TWsNotify = nil; Resume: TWsNotify = nil);
    destructor Destroy; override;
    { the next message; raises EPyEOFError at the end }
    function Get(Timeout: Double = THR_NONE; Decode: TWsDecode = dcByFrame):
      TWsMessage;
    { get_iter(): the next message in parts, each as NextFragment gives it;
      False behind the last part }
    procedure BeginStream(Decode: TWsDecode = dcByFrame);
    function NextFragment(out Data: TWsMessage): Boolean;
    procedure Put(const Frame: TWsFrame);
    procedure Close;
    property Paused: Boolean read FPaused;
  end;

  { What ping() gives: whether the pong came }
  IWsPong = interface
    ['{0F1B7E52-6F43-4B0D-9A52-3B1C0B8B7A11}']
    function IsSet: Boolean;
    { False if it did not come in time. Without the option AckOnClose of
      Ping it never comes on a connection that was closed. }
    function Wait(Timeout: Double = THR_NONE): Boolean;
  end;

  { the arguments that a client and a server share }
  TWsConnectionOptions = record
    PingInterval, PingTimeout, CloseTimeout: Double;
    { frames to keep before this side stops to receive }
    MaxQueue, MaxQueueLow: Integer;
  end;

  TWsConnection = class
  private type
    TSendKind = (skNothing, skText, skBinary, skContinuation, skClose,
      skPing, skPong, skFail, skRequest, skResponse);
    { what is done while the connection is held }
    TSendOp = record
      Kind: TSendKind;
      Data: RawByteString;
      Fin: Boolean;
      { a message in parts starts or ends }
      Starts, Ends: Boolean;
      Code: Integer;
      Reason: string;
      HasData, AckOnClose: Boolean;
      Pong: IWsPong;
      Request: TWsRequest;
      Response: TWsResponse;
    end;
    TPendingPing = record
      Data: RawByteString;
      Pong: IWsPong;
      Time: Double;
      AckOnClose: Boolean;
    end;
  private
    FSocket: TPySocket;
    { a TLS context made for this connection only }
    FOwnContext: TSSLContext;
    FProtocol: TWsProtocol;
    FOptions: TWsConnectionOptions;
    FLogger: TLogLogger;
    FMutex, FRecvFlowControl, FTlsLock: TThrLock;
    FMessages: TWsAssembler;
    FHasDeadline: Boolean;
    FCloseDeadline: TWsDeadline;
    FSendInProgress: Boolean;
    FPings: array of TPendingPing;
    FLatency: Double;
    FReceiver, FKeepalive: TThrThread;
    { set when the thread that receives is done }
    FReceived: TThrEvent;
    FHasConnectionExc: Boolean;
    FConnectionExcName, FConnectionExcText: string;
    FWatcher, FNotifier: TPySocket;
    FPoller: TDefaultSelector;
    { the socket and the protocol are its own from the end of CreateBase }
    FOwns: Boolean;
    FCloseLock: TThrLock;
    FSocketClosed: Boolean;
    FHasRequest, FHasResponse: Boolean;
    FRequest: TWsRequest;
    FResponse: TWsResponse;
    function GetState: TWsState;
    function GetSubprotocol: string;
    function GetCloseCode: Integer;
    function GetCloseReason: string;
    function ReadSocket(out Data: RawByteString): Boolean;
    procedure WriteSocket(const Data: RawByteString);
    function WaitForData: Boolean;
    procedure ReceiveAll;
    procedure ReceiverMain;
    procedure KeepaliveMain;
    procedure SendData;
    procedure DoOp(var Op: TSendOp);
    procedure SendContext(var Op: TSendOp;
      ExpectedState: TWsState = wsOpen);
    procedure SendMessage(Kind: TSendKind; const Data: RawByteString);
    procedure FailWith(E: Exception; Code: Integer; const Reason: string);
    procedure SetConnectionExc(E: Exception);
    function MakeCloseExc: EWsConnectionClosed;
    procedure AcknowledgePings(const Data: RawByteString);
    procedure TerminatePendingPings;
    procedure StartKeepalive;
    procedure RaiseBusy(const What: string);
    procedure PauseReceiving;
    procedure ResumeReceiving;
  protected
    procedure ProcessEvent(const Event: TWsEvent); virtual;
    { runs at the end of the thread that receives }
    procedure ReceiverDone; virtual;
    procedure CloseSocket;
  public
    { takes over the socket and the protocol }
    constructor CreateBase(ASocket: TPySocket; AProtocol: TWsProtocol;
      const AOptions: TWsConnectionOptions);
    destructor Destroy; override;

    { ---- receiving ---- }
    { The next message. When the connection is closed, raises
      EWsConnectionClosedOK, or EWsConnectionClosedError after an error;
      EPyTimeoutError if no message comes in time. }
    function Recv(Timeout: Double = THR_NONE): RawByteString;
    function RecvMessage(Timeout: Double = THR_NONE;
      Decode: TWsDecode = dcByFrame): TWsMessage;
    function RecvText(Timeout: Double = THR_NONE): string;
    function RecvBytes(Timeout: Double = THR_NONE): TByteArray;
    { "for message in connection": False when the connection was closed
      without an error }
    function Next(out Message: TWsMessage): Boolean;
    { a message in parts: after RecvStreaming, NextFragment until it is
      False }
    procedure RecvStreaming(Decode: TWsDecode = dcByFrame);
    function NextFragment(out Fragment: TWsMessage): Boolean;

    { ---- sending ---- }
    { a text, in UTF-8 }
    procedure Send(const Text: string);
    procedure SendBytes(const Data: TByteArray);
    procedure SendBinary(const Data: RawByteString);
    { the data of RecvMessage, for an echo }
    procedure SendMessage(const Message: TWsMessage); overload;
    { one message in parts }
    procedure SendFragments(NextChunk: TWsNextChunk; IsText: Boolean = True);
      overload;
    procedure SendFragments(const Chunks: array of RawByteString;
      IsText: Boolean = True); overload;
    { without data, four random bytes }
    function Ping(AckOnClose: Boolean = False): IWsPong; overload;
    function Ping(const Data: RawByteString; AckOnClose: Boolean = False):
      IWsPong; overload;
    procedure Pong(const Data: RawByteString = '');
    { the closing handshake; nothing on a closed connection }
    procedure Close(Code: Integer = CLOSE_NORMAL_CLOSURE;
      const Reason: string = '');
    { False if it is not closed in time }
    function WaitClosed(Timeout: Double = THR_NONE): Boolean;

    function LocalAddress: TSockAddress;
    function RemoteAddress: TSockAddress;
    property Socket: TPySocket read FSocket;
    property Protocol: TWsProtocol read FProtocol;
    property Logger: TLogLogger read FLogger;
    property State: TWsState read GetState;
    { of the opening handshake }
    property HasRequest: Boolean read FHasRequest;
    property Request: TWsRequest read FRequest;
    property HasResponse: Boolean read FHasResponse;
    property Response: TWsResponse read FResponse;
    { '' for None }
    property Subprotocol: string read GetSubprotocol;
    { -1 for None }
    property CloseCode: Integer read GetCloseCode;
    property CloseReason: string read GetCloseReason;
    { the time in seconds of the last ping and its pong }
    property Latency: Double read FLatency;
  end;
  TWsConnectionArray = array of TWsConnection;

  { ---- clients ---- }

  TWsClientConnection = class(TWsConnection)
  private
    FResponseRcvd: TThrEvent;
  protected
    procedure ProcessEvent(const Event: TWsEvent); override;
    procedure ReceiverDone; override;
  public
    constructor Create(ASocket: TPySocket; AProtocol: TWsClientProtocol;
      const AOptions: TWsConnectionOptions); virtual;
    destructor Destroy; override;
    { AUserAgent '' for no such header }
    procedure Handshake(const AdditionalHeaders: TWsHeaders;
      const AUserAgent: string; Timeout: Double = THR_NONE);
  end;
  TWsClientConnectionClass = class of TWsClientConnection;

  { whether to try again after an error }
  TWsRetryFilter = function(E: Exception): Boolean;
  { the times to wait before attempt 1, 2, ... after errors }
  TWsReconnectDelay = function(Attempt: Integer): Double;

  TWsConnectOptions = record
    { a connected socket to use; the connection takes it over }
    Socket: TPySocket;
    { another place to connect to than the one in the URI }
    Host: string;
    Port: Integer;
    { a Unix socket }
    UnixPath: string;
    { for wss; it stays the caller's. nil for the usual one }
    Ssl: TSSLContext;
    ServerHostname: string;
    HasOrigin: Boolean;
    Origin: string;
    { they stay the caller's }
    Extensions: TWsClientExtensionArray;
    Subprotocols: TStringArray;
    { 'deflate', or '' for None }
    Compression: string;
    AdditionalHeaders: TWsHeaders;
    UserAgentHeader: string;
    { WS_PROXY_AUTO, a URL, or '' for none }
    Proxy: string;
    ProxySsl: TSSLContext;
    ProxyServerHostname: string;
    RetryFilter: TWsRetryFilter;
    ReconnectDelay: TWsReconnectDelay;
    OpenTimeout: Double;
    Connection: TWsConnectionOptions;
    MaxSize, MaxFragmentSize: Int64;
    { nil for websockets.client }
    Logger: TLogLogger;
    ConnectionClass: TWsClientConnectionClass;
  end;

  TWsClientHandler = procedure(Connection: TWsClientConnection) of object;

  { reconnect: opens connections to a URI }
  TWsConnector = class
  private
    FUriText: string;
    FUri: TWsURI;
    FOptions: TWsConnectOptions;
    FOwnDeflate: TWsClientExtensionFactory;
    FLogger: TLogLogger;
    FStopped: Boolean;
    { the socket of the options has been used }
    FSocketGiven: Boolean;
    { a TLS context made for a proxy }
    FProxyContext: TSSLContext;
    function OpenHttpProxy(const Proxy: TWsProxy;
      const Deadline: TWsDeadline): TPySocket;
    function OpenSocket(const Deadline: TWsDeadline): TPySocket;
    function OpenConnection(const Deadline: TWsDeadline):
      TWsClientConnection;
    function ProcessRedirect(E: EWsInvalidStatus; out NewUri: string):
      Boolean;
  public
    constructor Create(const AUri: string;
      const AOptions: TWsConnectOptions);
    destructor Destroy; override;
    function Connect: TWsClientConnection;
    { Connects, calls Handler and closes the connection, again and again.
      After an error that may pass it waits and tries again; other errors
      are raised. Stop, or an error from Handler, ends it. }
    procedure RunForever(Handler: TWsClientHandler);
    procedure Stop;
    property Uri: TWsURI read FUri;
    { they change with a redirect }
    property Options: TWsConnectOptions read FOptions;
  end;

  { ---- servers ---- }

  TWsServer = class;
  TWsServerConnection = class;

  TWsHandler = procedure(Connection: TWsServerConnection) of object;
  TWsHandlerProc = procedure(Connection: TWsServerConnection);
  { True to answer the request with Response, and not to open a WebSocket }
  TWsProcessRequest = function(Connection: TWsServerConnection;
    const Request: TWsRequest; out Response: TWsResponse): Boolean
    of object;
  { may change the answer }
  TWsProcessResponse = procedure(Connection: TWsServerConnection;
    const Request: TWsRequest; var Response: TWsResponse) of object;
  { the protocol to use; '' for None }
  TWsSelectForConnection = function(Connection: TWsServerConnection;
    const Offered: TStringArray): string of object;

  TWsServerConnection = class(TWsConnection)
  private
    FRequestRcvd: TThrEvent;
    FServer: TWsServer;
    { who else uses it }
    FHolders: Integer;
    FUsername: string;
    function SelectForProtocol(AProtocol: TWsServerProtocol;
      const Offered: TStringArray): string;
  protected
    procedure ProcessEvent(const Event: TWsEvent); override;
    procedure ReceiverDone; override;
  public
    constructor Create(ASocket: TPySocket; AProtocol: TWsServerProtocol;
      AServer: TWsServer; const AOptions: TWsConnectionOptions); virtual;
    destructor Destroy; override;
    { an answer for a TWsProcessRequest }
    function Respond(Status: Integer; const Text: string): TWsResponse;
    procedure Handshake(ProcessRequest: TWsProcessRequest;
      ProcessResponse: TWsProcessResponse; const AServerName: string;
      Timeout: Double = THR_NONE);
    property Server: TWsServer read FServer;
    { set by TWsBasicAuth }
    property Username: string read FUsername write FUsername;
  end;
  TWsServerConnectionClass = class of TWsServerConnection;
  TWsServerConnectionArray = array of TWsServerConnection;

  TWsServeOptions = record
    { a listening socket to use; the server takes it over }
    Socket: TPySocket;
    { a Unix socket }
    UnixPath: string;
    { for wss; it stays the caller's }
    Ssl: TSSLContext;
    Origins: TWsOriginArray;
    { they stay the caller's }
    Extensions: TWsServerExtensionArray;
    Subprotocols: TStringArray;
    SelectSubprotocol: TWsSelectForConnection;
    { 'deflate', or '' for None }
    Compression: string;
    ProcessRequest: TWsProcessRequest;
    ProcessResponse: TWsProcessResponse;
    ServerHeader: string;
    OpenTimeout: Double;
    Connection: TWsConnectionOptions;
    MaxSize, MaxFragmentSize: Int64;
    { nil for websockets.server }
    Logger: TLogLogger;
    ConnectionClass: TWsServerConnectionClass;
  end;

  TWsServer = class
  private type
    THandlerThread = class(TThrThread)
    private
      FServer: TWsServer;
      FSocket: TPySocket;
      FDone: Boolean;
    public
      procedure Run; override;
    end;
  private
    FSocket: TPySocket;
    FTls: Boolean;
    FOptions: TWsServeOptions;
    FHandler: TWsHandler;
    FHandlerProc: TWsHandlerProc;
    FOwnDeflate: TWsServerExtensionFactory;
    FLogger: TLogLogger;
    FLock: TThrLock;
    { over FLock: a connection is given back }
    FReleased: TThrCondition;
    FConnections: TWsServerConnectionArray;
    FThreads: array of THandlerThread;
    FWatcher, FNotifier: TPySocket;
    FSocketClosed: TThrEvent;
    FServing, FShut: Boolean;
    FServeThread: TThrThread;
    procedure FreeThreads(All: Boolean);
    function RunningThreads: Integer;
    procedure HandleSocket(ASocket: TPySocket);
    function OpenConnection(ASocket: TPySocket;
      const Deadline: TWsDeadline): TWsServerConnection;
    procedure RunConnection(Connection: TWsServerConnection);
    procedure Forget(Connection: TWsServerConnection);
  public
    constructor Create(ASocket: TPySocket; AHandler: TWsHandler;
      const AOptions: TWsServeOptions);
    { shuts down first }
    destructor Destroy; override;
    { until Shutdown is called, in another thread }
    procedure ServeForever;
    procedure Start;
    { Stops the server. Without CloseConnections it waits until the
      handlers are done. }
    procedure Shutdown(CloseConnections: Boolean = True;
      Code: Integer = CLOSE_GOING_AWAY; const Reason: string = '');
    { The open connections. They stay until they are given back. }
    function HoldConnections: TWsServerConnectionArray;
    procedure ReleaseConnections(const List: TWsServerConnectionArray);
    { to all open connections }
    procedure Broadcast(const Text: string);
    procedure BroadcastBinary(const Data: RawByteString);
    { where it listens }
    function Address: TSockAddress;
    property Socket: TPySocket read FSocket;
    property Logger: TLogLogger read FLogger;
  end;

  TWsCheckCredentials = function(const Username, Password: string): Boolean
    of object;

  { basic_auth(): a name and a password before the connection opens. Its
    ProcessRequest is for the option of that name. }
  TWsBasicAuth = class
  private
    FRealm: string;
    FNames, FPasswords: TStringArray;
    FCheck: TWsCheckCredentials;
  public
    constructor Create(const ARealm: string; const Names,
      Passwords: array of string); overload;
    constructor Create(const ARealm: string; ACheck: TWsCheckCredentials);
      overload;
    function ProcessRequest(Connection: TWsServerConnection;
      const Request: TWsRequest; out Response: TWsResponse): Boolean;
  end;

var
  { WEBSOCKETS_MAX_FRAGMENTS and WEBSOCKETS_MAX_REDIRECTS }
  MaxFragments: Integer = 4096;
  MaxRedirects: Integer = 10;

function ConnectOptions: TWsConnectOptions;
function Connect(const Uri: string): TWsClientConnection; overload;
function Connect(const Uri: string; const Options: TWsConnectOptions):
  TWsClientConnection; overload;
{ over a Unix socket; Uri '' for ws://localhost/ }
function UnixConnect(const Path: string; const Uri: string = ''):
  TWsClientConnection; overload;
function UnixConnect(const Path, Uri: string;
  const Options: TWsConnectOptions): TWsClientConnection; overload;
{ process_exception: whether an error may pass }
function IsTransientError(E: Exception): Boolean;
{ backoff }
function BackoffDelay(Attempt: Integer): Double;
{ get_proxy: '' for None }
function GetProxy(const Uri: TWsURI): string;

function ServeOptions: TWsServeOptions;
{ Port 0 lets the system choose; Address of the server tells it }
function Serve(Handler: TWsHandler; const Host: string; Port: Integer):
  TWsServer; overload;
function Serve(Handler: TWsHandler; const Host: string; Port: Integer;
  const Options: TWsServeOptions): TWsServer; overload;
function Serve(Handler: TWsHandlerProc; const Host: string; Port: Integer):
  TWsServer; overload;
function Serve(Handler: TWsHandlerProc; const Host: string; Port: Integer;
  const Options: TWsServeOptions): TWsServer; overload;
function UnixServe(Handler: TWsHandler; const Path: string;
  const Options: TWsServeOptions): TWsServer;

{ Sends a message to many connections, some at a time, so that a slow one
  does not hold up the others. A connection that fails is passed over with a
  warning in its log; with Errors, the errors are there instead. }
procedure Broadcast(const Connections: array of TWsConnection;
  const Message: TWsMessage); overload;
procedure Broadcast(const Connections: array of TWsConnection;
  const Message: TWsMessage; out Errors: TStringArray); overload;
function TextMessage(const Text: string): TWsMessage;
function BinaryMessage(const Data: RawByteString): TWsMessage;

function StartDeadline(Timeout: Double): TWsDeadline;
{ the seconds that are left, or THR_NONE. Raises EPyTimeoutError when there
  are none, unless RaiseIfElapsed is False. }
function TimeLeft(const Deadline: TWsDeadline; RaiseIfElapsed: Boolean =
  True): Double;

implementation

uses
  PyIO, Secrets, TimeX, UrlParser, UrlRequest;

const
  RecvBufSize = 65536;
  { how often Shutdown looks for connections that are still opening }
  ShutdownPollingInterval = 0.1;

type
  TPong = class(TInterfacedObject, IWsPong)
  private
    FEvent: TThrEvent;
  public
    constructor Create;
    destructor Destroy; override;
    function IsSet: Boolean;
    function Wait(Timeout: Double = THR_NONE): Boolean;
    procedure SetDone;
  end;

  { runs a method for each of some numbers, in a few threads }
  TPoolTask = procedure(Index: Integer) of object;
  TPool = class
  private
    FLock: TThrLock;
    FNext, FCount: Integer;
    FTask: TPoolTask;
    procedure Work;
  public
    constructor Create(ATask: TPoolTask; ACount: Integer);
    destructor Destroy; override;
    procedure Run;
  end;

{ ---- Deadline ---- }

function StartDeadline(Timeout: Double): TWsDeadline;
begin
  Result.HasEnd := Timeout > -1e299;
  Result.EndTime := 0;
  if Result.HasEnd then
    Result.EndTime := TimeX.Monotonic + Timeout;
end;

function TimeLeft(const Deadline: TWsDeadline; RaiseIfElapsed: Boolean):
  Double;
begin
  if not Deadline.HasEnd then
    Exit(THR_NONE);
  Result := Deadline.EndTime - TimeX.Monotonic;
  if RaiseIfElapsed and (Result <= 0) then
    { DOWNPORT: raise -> error code }
    raise EPyTimeoutError.Create('timed out');
end;

{ the same for a socket }
function SocketTime(Seconds: Double): Double;
begin
  Result := Seconds;
  if Seconds < -1e299 then
    Result := TimeoutNone;
end;

function TextMessage(const Text: string): TWsMessage;
begin
  Result.IsText := True;
  Result.Data := Text;
end;

function BinaryMessage(const Data: RawByteString): TWsMessage;
begin
  Result.IsText := False;
  Result.Data := Data;
end;

procedure LogProblem(Logger: TLogLogger; const Text: string; E: Exception);
begin
  Logger.Error(Text, [], Logging.LogKwExcInfo(
    Logging.LogExcInfo(WsCommon.ErrorName(E), E.Message)));
end;

procedure LogDetail(Logger: TLogLogger; const Text: string; E: Exception);
begin
  Logger.Debug(Text, [], Logging.LogKwExcInfo(
    Logging.LogExcInfo(WsCommon.ErrorName(E), E.Message)));
end;

{ ---- TPong ---- }

constructor TPong.Create;
begin
  inherited Create;
  FEvent := TThrEvent.Create;
end;

destructor TPong.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

function TPong.IsSet: Boolean;
begin
  Result := FEvent.IsSet;
end;

function TPong.Wait(Timeout: Double): Boolean;
begin
  Result := FEvent.Wait(Timeout);
end;

procedure TPong.SetDone;
begin
  FEvent.SetEvent;
end;

{ ---- TPool ---- }

constructor TPool.Create(ATask: TPoolTask; ACount: Integer);
begin
  inherited Create;
  FLock := TThrLock.Create;
  FTask := ATask;
  FCount := ACount;
end;

destructor TPool.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TPool.Work;
var
  Index: Integer;
begin
  while True do
  begin
    FLock.Acquire;
    Index := FNext;
    Inc(FNext);
    FLock.Release;
    if Index >= FCount then
      Break;
    FTask(Index);
  end;
end;

procedure TPool.Run;
const
  MaxWorkers = 32;
var
  Workers: array[0..MaxWorkers - 1] of TThrThread;
  I, N: Integer;
begin
  { one needs no thread }
  if FCount < 2 then
  begin
    Work;
    Exit;
  end;
  N := FCount;
  if N > MaxWorkers then
    N := MaxWorkers;
  for I := 0 to N - 1 do
  begin
    Workers[I] := TThrThread.CreateTarget(@Work, '', tdTrue);
    Workers[I].Start;
  end;
  for I := 0 to N - 1 do
  begin
    Workers[I].Join;
    Workers[I].Free;
  end;
end;

{ ---- TWsAssembler ---- }

constructor TWsAssembler.Create(High: Integer; Low: Integer;
  Pause: TWsNotify; Resume: TWsNotify);
begin
  inherited Create;
  FMutex := TThrLock.Create;
  FFrames := TFrameQueue.Create;
  if (High >= 0) and (Low = -1) then
    Low := High div 4;
  if (High = -1) and (Low >= 0) then
    High := Low * 4;
  if High <> -1 then
  begin
    if Low < 0 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('low must be positive or equal to zero');
    if High < Low then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('high must be greater than or equal to ' +
        'low');
  end;
  FHigh := High;
  FLow := Low;
  FPause := Pause;
  FResume := Resume;
end;

destructor TWsAssembler.Destroy;
begin
  FFrames.Free;
  FMutex.Free;
  inherited Destroy;
end;

{ A frame with an opcode of -1 marks the end }
function TWsAssembler.GetNextFrame(const Deadline: TWsDeadline): TWsFrame;
var
  Timeout: Double;
begin
  if FClosed then
  begin
    if not FFrames.TryGet(Result) then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create('stream of frames ended');
  end
  else
  begin
    Timeout := TimeLeft(Deadline, False);
    try
      if Deadline.HasEnd and (Timeout <= 0) then
        Result := FFrames.GetNowait
      else
        Result := FFrames.Get(True, Timeout);
    except
      on EQueueEmpty do
        { DOWNPORT: raise -> error code }
        raise EPyTimeoutError.Create(Format('timed out in %.1fs',
          [Timeout], PyTypes.InvariantFloatSettings));
    end;
  end;
  if Result.Opcode = -1 then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('stream of frames ended');
end;

{ puts frames back before the others }
procedure TWsAssembler.ResetQueue(const Frames: array of TWsFrame);
var
  Queued: array of TWsFrame;
  Frame: TWsFrame;
  I: Integer;
begin
  Queued := nil;
  FMutex.Acquire;
  try
    while FFrames.TryGet(Frame) do
    begin
      SetLength(Queued, Length(Queued) + 1);
      Queued[System.High(Queued)] := Frame;
    end;
    for I := 0 to System.High(Frames) do
      FFrames.Put(Frames[I]);
    for I := 0 to System.High(Queued) do
      FFrames.Put(Queued[I]);
  finally
    FMutex.Release;
  end;
end;

procedure TWsAssembler.StartGet;
begin
  FMutex.Acquire;
  try
    if FGetInProgress then
      { DOWNPORT: raise -> error code }
      raise EWsConcurrencyError.Create(
        'get() or get_iter() is already running');
    FGetInProgress := True;
  finally
    FMutex.Release;
  end;
end;

function TWsAssembler.Get(Timeout: Double; Decode: TWsDecode): TWsMessage;
var
  Deadline: TWsDeadline;
  Frames: array of TWsFrame;
  Count, I: Integer;
  Size, At: SizeInt;
  Frame: TWsFrame;
begin
  Result := Default(TWsMessage);
  Frames := nil;
  StartGet;
  try
    Deadline := StartDeadline(Timeout);
    Frame := GetNextFrame(Deadline);
    MaybeResume;
    if (Frame.Opcode <> OP_TEXT) and (Frame.Opcode <> OP_BINARY) then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create('');
    Result.IsText := Frame.Opcode = OP_TEXT;
    SetLength(Frames, 1);
    Frames[0] := Frame;
    Count := 1;
    while not Frame.Fin do
    begin
      try
        Frame := GetNextFrame(Deadline);
      except
        on EPyTimeoutError do
        begin
          { the frames that came stay for the next time }
          SetLength(Frames, Count);
          ResetQueue(Frames);
          raise;
        end;
      end;
      MaybeResume;
      if Frame.Opcode <> OP_CONT then
        { DOWNPORT: raise -> error code }
        raise EPyAssertionError.Create('');
      if Count >= MaxFragments then
        { DOWNPORT: raise -> error code }
        raise EWsTooManyFragments.CreateLimit(MaxFragments);
      if Count = Length(Frames) then
        SetLength(Frames, Count * 2);
      Frames[Count] := Frame;
      Inc(Count);
    end;
  finally
    FGetInProgress := False;
  end;
  if Count = 1 then
    Result.Data := Frames[0].Data
  else
  begin
    Size := 0;
    for I := 0 to Count - 1 do
      Inc(Size, Length(Frames[I].Data));
    SetLength(Result.Data, Size);
    At := 1;
    for I := 0 to Count - 1 do
      if Frames[I].Data <> '' then
      begin
        Move(Frames[I].Data[1], Result.Data[At], Length(Frames[I].Data));
        Inc(At, Length(Frames[I].Data));
      end;
  end;
  if Decode <> dcByFrame then
    Result.IsText := Decode = dcText;
  if Result.IsText then
    WsCommon.CheckUtf8(Result.Data);
end;

procedure TWsAssembler.BeginStream(Decode: TWsDecode);
begin
  StartGet;
  FStreaming := False;
  FStreamDone := False;
  FStreamMode := Decode;
  FStreamRest := '';
end;

{ If the caller stops before the end, no other message can be read, as in
  Python }
function TWsAssembler.NextFragment(out Data: TWsMessage): Boolean;
var
  Frame: TWsFrame;
begin
  Data := Default(TWsMessage);
  if FStreamDone then
    Exit(False);
  if not FGetInProgress then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('no message is being read in parts');
  Frame := GetNextFrame(StartDeadline(THR_NONE));
  MaybeResume;
  if (Frame.Opcode = OP_CONT) <> FStreaming then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  if not FStreaming then
  begin
    if FStreamMode = dcByFrame then
      if Frame.Opcode = OP_TEXT then
        FStreamMode := dcText
      else
        FStreamMode := dcBytes;
    FStreaming := True;
  end;
  Data.IsText := FStreamMode = dcText;
  Data.Data := Frame.Data;
  if Data.IsText then
  begin
    { a character may be in two frames }
    Data.Data := FStreamRest + Data.Data;
    if Frame.Fin then
      WsCommon.CheckUtf8(Data.Data)
    else
    begin
      WsCommon.CheckUtf8Part(Data.Data, FStreamRest);
      SetLength(Data.Data, Length(Data.Data) - Length(FStreamRest));
    end;
  end;
  if Frame.Fin then
  begin
    FStreamDone := True;
    FGetInProgress := False;
  end;
  Result := True;
end;

procedure TWsAssembler.Put(const Frame: TWsFrame);
begin
  FMutex.Acquire;
  try
    if FClosed then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create('stream of frames ended');
    FFrames.Put(Frame);
    MaybePause;
  finally
    FMutex.Release;
  end;
end;

procedure TWsAssembler.MaybePause;
begin
  if FHigh = -1 then
    Exit;
  if (FFrames.QSize > FHigh) and not FPaused then
  begin
    FPaused := True;
    if FPause <> nil then
      FPause();
  end;
end;

procedure TWsAssembler.MaybeResume;
begin
  if FLow = -1 then
    Exit;
  FMutex.Acquire;
  try
    if (FFrames.QSize <= FLow) and FPaused then
    begin
      FPaused := False;
      if FResume <> nil then
        FResume();
    end;
  finally
    FMutex.Release;
  end;
end;

procedure TWsAssembler.Close;
var
  Mark: TWsFrame;
begin
  FMutex.Acquire;
  try
    if FClosed then
      Exit;
    FClosed := True;
    if FGetInProgress then
    begin
      { wakes the thread that waits }
      Mark := WsCommon.MakeFrame(-1, '');
      FFrames.Put(Mark);
    end;
    if FPaused then
    begin
      FPaused := False;
      if FResume <> nil then
        FResume();
    end;
  finally
    FMutex.Release;
  end;
end;

{ ---- TWsConnection ---- }

constructor TWsConnection.CreateBase(ASocket: TPySocket;
  AProtocol: TWsProtocol; const AOptions: TWsConnectionOptions);
begin
  inherited Create;
  FSocket := ASocket;
  FProtocol := AProtocol;
  FOptions := AOptions;
  FLogger := AProtocol.Logger;
  FMutex := TThrLock.Create;
  FTlsLock := TThrLock.Create;
  FCloseLock := TThrLock.Create;
  FRecvFlowControl := TThrLock.Create;
  FReceived := TThrEvent.Create;
  FMessages := TWsAssembler.Create(FOptions.MaxQueue, FOptions.MaxQueueLow,
    @PauseReceiving, @ResumeReceiving);
  SocketX.SocketPair(FWatcher, FNotifier);
  FReceiver := TThrThread.CreateTarget(@ReceiverMain, '', tdTrue,
    'recv_events');
  FReceiver.Start;
  FOwns := True;
end;

destructor TWsConnection.Destroy;
begin
  if FOwns then
  begin
    CloseSocket;
    FReceiver.Join;
  end;
  FReceiver.Free;
  if FKeepalive <> nil then
  begin
    FKeepalive.Join;
    FKeepalive.Free;
  end;
  FWatcher.Free;
  FNotifier.Free;
  FMessages.Free;
  FReceived.Free;
  FRecvFlowControl.Free;
  FCloseLock.Free;
  FTlsLock.Free;
  FMutex.Free;
  FPings := nil;
  if FOwns then
  begin
    FProtocol.Free;
    FSocket.Free;
    FOwnContext.Free;
  end;
  inherited Destroy;
end;

procedure TWsConnection.PauseReceiving;
begin
  FRecvFlowControl.Acquire;
end;

procedure TWsConnection.ResumeReceiving;
begin
  FRecvFlowControl.Release;
end;

function TWsConnection.GetState: TWsState;
begin
  Result := FProtocol.State;
end;

function TWsConnection.GetSubprotocol: string;
begin
  Result := FProtocol.Subprotocol;
end;

function TWsConnection.GetCloseCode: Integer;
begin
  Result := FProtocol.CloseCode;
end;

function TWsConnection.GetCloseReason: string;
begin
  Result := FProtocol.CloseReason;
end;

function TWsConnection.LocalAddress: TSockAddress;
begin
  Result := FSocket.GetSockName;
end;

function TWsConnection.RemoteAddress: TSockAddress;
begin
  Result := FSocket.GetPeerName;
end;

{ ---- the socket ---- }

{ Data that is there, '' at the end; False if a TLS socket had only a part
  of a record }
function TWsConnection.ReadSocket(out Data: RawByteString): Boolean;
var
  Before: Double;
begin
  Result := True;
  if not (FSocket is TSSLSocket) then
  begin
    Data := FSocket.RecvStr(RecvBufSize);
    Exit;
  end;
  Data := '';
  FTlsLock.Acquire;
  try
    { a thread that wants to send must not wait for the rest of a record }
    Before := FSocket.GetTimeout;
    FSocket.SetTimeout(0);
    try
      try
        Data := FSocket.RecvStr(RecvBufSize);
      except
        on ESSLWantReadError do
          Result := False;
        on ESSLWantWriteError do
          Result := False;
      end;
    finally
      if not FSocket.Closed then
        FSocket.SetTimeout(Before);
    end;
  finally
    FTlsLock.Release;
  end;
end;

{ '' ends what this side sends }
procedure TWsConnection.WriteSocket(const Data: RawByteString);
begin
  FTlsLock.Acquire;
  try
    if Data <> '' then
    begin
      { a connection that is closing must not wait for ever }
      if FHasDeadline then
        FSocket.SetTimeout(SocketTime(TimeLeft(FCloseDeadline)));
      FSocket.SendAllStr(Data);
    end
    else
      try
        FSocket.Shutdown(SHUT_WR);
      except
        on EPyOSError do
          { the other side has closed already }
          ;
      end;
  finally
    FTlsLock.Release;
  end;
end;

{ send_data; with the mutex held }
procedure TWsConnection.SendData;
var
  Writes: TWsWrites;
  I: Integer;
begin
  Writes := FProtocol.DataToSend;
  for I := 0 to High(Writes) do
    WriteSocket(Writes[I]);
end;

{ May be called more than once, and by any thread }
procedure TWsConnection.CloseSocket;
var
  First: Boolean;
begin
  FCloseLock.Acquire;
  First := not FSocketClosed;
  FSocketClosed := True;
  if First then
  begin
    try
      FNotifier.SendAllStr('x');
    except
      on EPyOSError do
        ;
    end;
    try
      FNotifier.Close;
    except
      on EPyOSError do
        ;
    end;
    { ends a call of another thread, which holds the mutex }
    if not (FSocket is TSSLSocket) then
    begin
      try
        FSocket.Shutdown(SHUT_RDWR);
      except
        on EPyOSError do
          ;
      end;
      { ReceiverMain closes it: a thread that is about to receive would wait
        for ever for a closed socket, or read from a new one with the same
        number }
    end
    else
      try
        FSocket.Close;
      except
        on EPyOSError do
          ;
      end;
  end;
  FCloseLock.Release;
  FMutex.Acquire;
  try
    FProtocol.ReceiveEof;
    FMessages.Close;
    TerminatePendingPings;
  finally
    FMutex.Release;
  end;
end;

{ ---- receiving ---- }

{ Waits for the socket; False when the connection is being closed }
function TWsConnection.WaitForData: Boolean;
var
  Ready: TSelectorReadyArray;
  I: Integer;
begin
  Ready := nil;
  while Ready = nil do
    Ready := FPoller.SelectNone;
  for I := 0 to High(Ready) do
    if Ready[I].Key.Data <> nil then
      Exit(True);
  Result := False;
end;

{ recv_events, without its end }
procedure TWsConnection.ReceiveAll;
var
  Data: RawByteString;
  Events: TWsEventArray;
  I: Integer;
  Stop: Boolean;
begin
  FPoller.RegisterFd(FWatcher.Fileno, EVENT_READ);
  try
    FPoller.RegisterFd(FSocket.Fileno, EVENT_READ, Pointer(Self));
  except
    on Exception do
      { it was closed in the meantime }
      Exit;
  end;
  Stop := False;
  while not Stop do
  begin
    try
      { while the queue of messages is full, wait here }
      FRecvFlowControl.Acquire;
      FRecvFlowControl.Release;
      if not WaitForData then
        Break;
      if not ReadSocket(Data) then
        Continue;
    except
      on E: Exception do
      begin
        if FProtocol.Debug then
          LogDetail(FLogger, '! error while receiving data', E);
        FMutex.Acquire;
        SetConnectionExc(E);
        FMutex.Release;
        Break;
      end;
    end;
    if Data = '' then
      Break;
    FMutex.Acquire;
    try
      FProtocol.ReceiveData(Data);
      Events := FProtocol.EventsReceived;
      try
        { a pong, or the answer to a close }
        SendData;
      except
        on E: Exception do
        begin
          if FProtocol.Debug then
            LogDetail(FLogger, '! error while sending data', E);
          SetConnectionExc(E);
          Stop := True;
        end;
      end;
      if not Stop and FProtocol.CloseExpected and not FHasDeadline then
      begin
        FCloseDeadline := StartDeadline(FOptions.CloseTimeout);
        FHasDeadline := True;
      end;
    finally
      FMutex.Release;
    end;
    if not Stop then
      for I := 0 to High(Events) do
        ProcessEvent(Events[I]);
  end;
  FMutex.Acquire;
  try
    FProtocol.ReceiveEof;
    Events := FProtocol.EventsReceived;
    SendData;
  finally
    FMutex.Release;
  end;
  for I := 0 to High(Events) do
    ProcessEvent(Events[I]);
end;

procedure TWsConnection.ReceiverMain;
begin
  try
    try
      FPoller := TDefaultSelector.Create;
      try
        ReceiveAll;
      except
        on E: Exception do
        begin
          { an error of this unit }
          LogProblem(FLogger, 'unexpected internal error', E);
          FMutex.Acquire;
          SetConnectionExc(E);
          FMutex.Release;
        end;
      end;
    finally
      CloseSocket;
      FPoller.Close;
      FreeAndNil(FPoller);
      if not FSocket.Closed then
        try
          FSocket.Close;
        except
          on EPyOSError do
            ;
        end;
      FWatcher.Close;
    end;
  finally
    ReceiverDone;
    FReceived.SetEvent;
  end;
end;

procedure TWsConnection.ReceiverDone;
begin
end;

procedure TWsConnection.ProcessEvent(const Event: TWsEvent);
begin
  if Event.Kind <> ekFrame then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  case Event.Frame.Opcode of
    OP_CONT, OP_TEXT, OP_BINARY:
      try
        FMessages.Put(Event.Frame);
      except
        on EPyEOFError do
          { this side has closed the connection; nobody will read it }
          ;
      end;
    OP_PONG: AcknowledgePings(Event.Frame.Data);
  end;
end;

{ with the mutex held }
procedure TWsConnection.SetConnectionExc(E: Exception);
begin
  if FHasConnectionExc then
    Exit;
  FHasConnectionExc := True;
  FConnectionExcName := WsCommon.ErrorName(E);
  FConnectionExcText := E.Message;
end;

function TWsConnection.MakeCloseExc: EWsConnectionClosed;
begin
  Result := FProtocol.CloseExc;
  if FHasConnectionExc then
  begin
    Result.CauseName := FConnectionExcName;
    Result.CauseText := FConnectionExcText;
  end;
end;

procedure TWsConnection.RaiseBusy(const What: string);
begin
  { DOWNPORT: raise -> error code }
  raise EWsConcurrencyError.Create('cannot call ' + What + ' while ' +
    'another thread is already running recv or recv_streaming');
end;

{ Ends the connection because of a message that cannot be read }
procedure TWsConnection.FailWith(E: Exception; Code: Integer;
  const Reason: string);
var
  Op: TSendOp;
begin
  FMutex.Acquire;
  SetConnectionExc(E);
  FMutex.Release;
  Op := Default(TSendOp);
  Op.Kind := skFail;
  Op.Code := Code;
  Op.Reason := Reason;
  SendContext(Op);
end;

function TWsConnection.RecvMessage(Timeout: Double; Decode: TWsDecode):
  TWsMessage;
begin
  try
    Exit(FMessages.Get(Timeout, Decode));
  except
    on EPyEOFError do
      ;
    on EWsConcurrencyError do
      RaiseBusy('recv');
    on E: EWsTooManyFragments do
      FailWith(E, CLOSE_MESSAGE_TOO_BIG, 'too many fragments');
    on E: EWsUnicodeDecodeError do
      FailWith(E, CLOSE_INVALID_DATA, E.Reason + ' at position ' +
        IntToStr(E.StartPos));
  end;
  { until the protocol knows how the connection ended }
  FReceived.Wait;
  { DOWNPORT: raise -> error code }
  raise MakeCloseExc;
end;

function TWsConnection.Recv(Timeout: Double): RawByteString;
begin
  Result := RecvMessage(Timeout).Data;
end;

function TWsConnection.RecvText(Timeout: Double): string;
begin
  Result := RecvMessage(Timeout, dcText).Data;
end;

function TWsConnection.RecvBytes(Timeout: Double): TByteArray;
begin
  Result := PyIO.BytesOf(RecvMessage(Timeout, dcBytes).Data);
end;

function TWsConnection.Next(out Message: TWsMessage): Boolean;
begin
  Message := Default(TWsMessage);
  try
    Message := RecvMessage;
    Result := True;
  except
    on EWsConnectionClosedOK do
      Result := False;
  end;
end;

procedure TWsConnection.RecvStreaming(Decode: TWsDecode);
begin
  try
    FMessages.BeginStream(Decode);
  except
    on EWsConcurrencyError do
      RaiseBusy('recv_streaming');
  end;
end;

function TWsConnection.NextFragment(out Fragment: TWsMessage): Boolean;
begin
  try
    Exit(FMessages.NextFragment(Fragment));
  except
    on EPyEOFError do
      ;
    on E: EWsUnicodeDecodeError do
      FailWith(E, CLOSE_INVALID_DATA, E.Reason + ' at position ' +
        IntToStr(E.StartPos));
  end;
  FReceived.Wait;
  { DOWNPORT: raise -> error code }
  raise MakeCloseExc;
end;

{ ---- sending ---- }

{ The body of the "with self.send_context()" of Python }
procedure TWsConnection.DoOp(var Op: TSendOp);
var
  I, N: Integer;
  Known: Boolean;
begin
  if (Op.Kind in [skText, skBinary]) and FSendInProgress then
    { DOWNPORT: raise -> error code }
    raise EWsConcurrencyError.Create(
      'cannot call send while another thread is already running send');
  if Op.Starts then
    FSendInProgress := True;
  case Op.Kind of
    skText: FProtocol.SendText(Op.Data, Op.Fin);
    skBinary: FProtocol.SendBinary(Op.Data, Op.Fin);
    skContinuation: FProtocol.SendContinuation(Op.Data, Op.Fin);
    skClose:
      if FSendInProgress then
        FProtocol.Fail(CLOSE_INTERNAL_ERROR,
          'close during fragmented message')
      else
        FProtocol.SendClose(Op.Code, Op.Reason);
    skPing:
      begin
        repeat
          if not Op.HasData then
            Op.Data := WsCommon.RandomBytes(4);
          Known := False;
          for I := 0 to High(FPings) do
            if FPings[I].Data = Op.Data then
              Known := True;
          if Known and Op.HasData then
            { DOWNPORT: raise -> error code }
            raise EWsConcurrencyError.Create(
              'already waiting for a pong with the same data');
        until not Known;
        Op.Pong := TPong.Create;
        N := Length(FPings);
        SetLength(FPings, N + 1);
        FPings[N].Data := Op.Data;
        FPings[N].Pong := Op.Pong;
        { a ping can be faster than a step of Monotonic on Windows }
        FPings[N].Time := TimeX.PerfCounter;
        FPings[N].AckOnClose := Op.AckOnClose;
        FProtocol.SendPing(Op.Data);
      end;
    skPong: FProtocol.SendPong(Op.Data);
    skFail: FProtocol.Fail(Op.Code, Op.Reason);
    skRequest: (FProtocol as TWsClientProtocol).SendRequest(Op.Request);
    skResponse:
      (FProtocol as TWsServerProtocol).SendResponse(Op.Response);
  end;
  if Op.Ends then
    FSendInProgress := False;
end;

{ send_context: everything that sends goes through here. It sees to it that
  only one thread at a time uses the protocol, sends what the protocol wants
  to send, waits if the connection closes, and raises EWsConnectionClosed if
  it is closed. }
procedure TWsConnection.SendContext(var Op: TSendOp;
  ExpectedState: TWsState);
var
  WaitForClose, RaiseCloseExc: Boolean;
  Late: EPyTimeoutError;
begin
  WaitForClose := False;
  RaiseCloseExc := False;
  FMutex.Acquire;
  try
    if FProtocol.State = ExpectedState then
    begin
      try
        DoOp(Op);
      except
        { errors of the caller, before anything was sent }
        on EWsProtocolError do
          raise;
        on EWsConcurrencyError do
          raise;
        on E: Exception do
        begin
          LogProblem(FLogger, 'unexpected internal error', E);
          RaiseCloseExc := True;
          SetConnectionExc(E);
        end;
      end;
      if not RaiseCloseExc then
      begin
        { wait_for_close is only about the other side: this one has sent
          its close frame then }
        if FProtocol.CloseExpected then
        begin
          WaitForClose := True;
          FCloseDeadline := StartDeadline(FOptions.CloseTimeout);
          FHasDeadline := True;
        end;
        try
          SendData;
        except
          on E: Exception do
          begin
            if FProtocol.Debug then
              LogDetail(FLogger, '! error while sending data', E);
            WaitForClose := False;
            RaiseCloseExc := True;
            SetConnectionExc(E);
          end;
        end;
      end;
    end
    else
    begin
      { it is closing: wait for the end, which tells the reason }
      WaitForClose := True;
      if not FHasDeadline then
      begin
        FCloseDeadline := StartDeadline(FOptions.CloseTimeout);
        FHasDeadline := True;
      end;
      RaiseCloseExc := True;
    end;
  finally
    FMutex.Release;
  end;
  if WaitForClose then
    if not WaitClosed(TimeLeft(FCloseDeadline, False)) then
    begin
      RaiseCloseExc := True;
      Late := EPyTimeoutError.Create('timed out while closing connection');
      FMutex.Acquire;
      SetConnectionExc(Late);
      FMutex.Release;
      Late.Free;
    end;
  if RaiseCloseExc then
  begin
    CloseSocket;
    FReceived.Wait;
    { DOWNPORT: raise -> error code }
    raise MakeCloseExc;
  end;
end;

procedure TWsConnection.SendMessage(Kind: TSendKind;
  const Data: RawByteString);
var
  Op: TSendOp;
begin
  Op := Default(TSendOp);
  Op.Kind := Kind;
  Op.Data := Data;
  Op.Fin := True;
  SendContext(Op);
end;

procedure TWsConnection.Send(const Text: string);
begin
  SendMessage(skText, Text);
end;

procedure TWsConnection.SendBinary(const Data: RawByteString);
begin
  SendMessage(skBinary, Data);
end;

procedure TWsConnection.SendBytes(const Data: TByteArray);
begin
  SendMessage(skBinary, PyIO.BytesToRaw(Data));
end;

procedure TWsConnection.SendMessage(const Message: TWsMessage);
begin
  if Message.IsText then
    SendMessage(skText, Message.Data)
  else
    SendMessage(skBinary, Message.Data);
end;

procedure TWsConnection.SendFragments(NextChunk: TWsNextChunk;
  IsText: Boolean);
var
  Op, Failure: TSendOp;
  Chunk: RawByteString;
begin
  if not NextChunk(Chunk) then
    Exit;
  try
    Op := Default(TSendOp);
    Op.Kind := skBinary;
    if IsText then
      Op.Kind := skText;
    Op.Data := Chunk;
    Op.Starts := True;
    SendContext(Op);
    Op := Default(TSendOp);
    Op.Kind := skContinuation;
    while NextChunk(Chunk) do
    begin
      Op.Data := Chunk;
      SendContext(Op);
    end;
    { an empty frame ends the message, for only now it is known that there
      are no more }
    Op.Data := '';
    Op.Fin := True;
    Op.Ends := True;
    SendContext(Op);
  except
    on EWsConcurrencyError do
      raise;
    on Exception do
    begin
      { the message cannot be finished, and so no other can be sent }
      Failure := Default(TSendOp);
      Failure.Kind := skFail;
      Failure.Code := CLOSE_INTERNAL_ERROR;
      Failure.Reason := 'error in fragmented message';
      SendContext(Failure);
      raise;
    end;
  end;
end;

type
  TChunkList = class
    Chunks: array of RawByteString;
    At: Integer;
    function Next(out Chunk: RawByteString): Boolean;
  end;

function TChunkList.Next(out Chunk: RawByteString): Boolean;
begin
  Chunk := '';
  Result := At < Length(Chunks);
  if Result then
    Chunk := Chunks[At];
  Inc(At);
end;

procedure TWsConnection.SendFragments(const Chunks: array of RawByteString;
  IsText: Boolean);
var
  List: TChunkList;
  I: Integer;
begin
  List := TChunkList.Create;
  try
    SetLength(List.Chunks, Length(Chunks));
    for I := 0 to High(Chunks) do
      List.Chunks[I] := Chunks[I];
    SendFragments(@List.Next, IsText);
  finally
    List.Free;
  end;
end;

procedure TWsConnection.Close(Code: Integer; const Reason: string);
var
  Op: TSendOp;
begin
  Op := Default(TSendOp);
  Op.Kind := skClose;
  Op.Code := Code;
  Op.Reason := Reason;
  try
    SendContext(Op);
  except
    on EWsConnectionClosed do
      { closed already }
      ;
  end;
end;

function TWsConnection.WaitClosed(Timeout: Double): Boolean;
begin
  if (Timeout > -1e299) and (Timeout < 0) then
    Timeout := 0;
  Result := FReceived.Wait(Timeout);
end;

{ ---- pings ---- }

function TWsConnection.Ping(AckOnClose: Boolean): IWsPong;
var
  Op: TSendOp;
begin
  Op := Default(TSendOp);
  Op.Kind := skPing;
  Op.AckOnClose := AckOnClose;
  SendContext(Op);
  Result := Op.Pong;
end;

function TWsConnection.Ping(const Data: RawByteString; AckOnClose: Boolean):
  IWsPong;
var
  Op: TSendOp;
begin
  Op := Default(TSendOp);
  Op.Kind := skPing;
  Op.HasData := True;
  Op.Data := Data;
  Op.AckOnClose := AckOnClose;
  SendContext(Op);
  Result := Op.Pong;
end;

procedure TWsConnection.Pong(const Data: RawByteString);
begin
  SendMessage(skPong, Data);
end;

procedure SetPong(const Pong: IWsPong);
begin
  (Pong as TPong).SetDone;
end;

{ A pong is for its ping and all that were sent before }
procedure TWsConnection.AcknowledgePings(const Data: RawByteString);
var
  Now: Double;
  I, J, Found: Integer;
begin
  FMutex.Acquire;
  try
    Found := -1;
    for I := 0 to High(FPings) do
      if FPings[I].Data = Data then
        Found := I;
    { nobody asked for it }
    if Found = -1 then
      Exit;
    Now := TimeX.PerfCounter;
    { first, for a thread that waits may ask for it }
    FLatency := Now - FPings[Found].Time;
    for I := 0 to Found do
      SetPong(FPings[I].Pong);
    J := 0;
    for I := Found + 1 to High(FPings) do
    begin
      FPings[J] := FPings[I];
      Inc(J);
    end;
    SetLength(FPings, J);
  finally
    FMutex.Release;
  end;
end;

{ with the mutex held }
procedure TWsConnection.TerminatePendingPings;
var
  I: Integer;
begin
  for I := 0 to High(FPings) do
    if FPings[I].AckOnClose then
      SetPong(FPings[I].Pong);
  FPings := nil;
end;

{ keepalive }
procedure TWsConnection.KeepaliveMain;
var
  Answer: IWsPong;
  Op: TSendOp;
begin
  try
    { WaitClosed ends this thread together with the connection }
    while not WaitClosed(FOptions.PingInterval - FLatency) do
    begin
      try
        { ack_on_close: a connection that closes is no timeout }
        Answer := Ping(True);
      except
        on EWsConnectionClosed do
          Break;
      end;
      if FProtocol.Debug then
        FLogger.Debug('%% sent keepalive ping', []);
      if FOptions.PingTimeout < -1e299 then
        Continue;
      if Answer.Wait(FOptions.PingTimeout) then
      begin
        if FProtocol.Debug then
          FLogger.Debug('%% received keepalive pong', []);
      end
      else
      begin
        if FProtocol.Debug then
          FLogger.Debug('- timed out waiting for keepalive pong', []);
        Op := Default(TSendOp);
        Op.Kind := skFail;
        Op.Code := CLOSE_INTERNAL_ERROR;
        Op.Reason := 'keepalive ping timeout';
        try
          SendContext(Op);
        except
          on EWsConnectionClosed do
            { the usual end, for the other side does not answer }
            ;
        end;
        Break;
      end;
    end;
  except
    on E: Exception do
      LogProblem(FLogger, 'keepalive ping failed', E);
  end;
end;

procedure TWsConnection.StartKeepalive;
begin
  if FOptions.PingInterval < -1e299 then
    Exit;
  FKeepalive := TThrThread.CreateTarget(@KeepaliveMain, '', tdTrue,
    'keepalive');
  FKeepalive.Start;
end;

{ ---- broadcast ---- }

type
  TBroadcast = class
    Connections: TWsConnectionArray;
    Message: TWsMessage;
    { for each connection; '' without an error }
    Errors: TStringArray;
    Quiet: Boolean;
    procedure SendOne(Index: Integer);
  end;

procedure TBroadcast.SendOne(Index: Integer);
var
  C: TWsConnection;
begin
  C := Connections[Index];
  C.FMutex.Acquire;
  try
    if C.FProtocol.State <> wsOpen then
      Exit;
    if C.FSendInProgress then
    begin
      Errors[Index] := 'sending a fragmented message';
      if not Quiet then
        C.FLogger.Warning('skipped broadcast: sending a fragmented message',
          []);
      Exit;
    end;
    try
      if Message.IsText then
        C.FProtocol.SendText(Message.Data)
      else
        C.FProtocol.SendBinary(Message.Data);
      C.SendData;
    except
      on E: Exception do
      begin
        Errors[Index] := 'failed to write message: ' +
          WsCommon.ErrorName(E) + ': ' + E.Message;
        if not Quiet then
          C.FLogger.Warning('skipped broadcast: failed to write message: ' +
            '%s', [WsCommon.ErrorName(E) + ': ' + E.Message]);
      end;
    end;
  finally
    C.FMutex.Release;
  end;
end;

procedure DoBroadcast(const Connections: array of TWsConnection;
  const Message: TWsMessage; Quiet: Boolean; out Errors: TStringArray);
var
  B: TBroadcast;
  Pool: TPool;
  I, N: Integer;
begin
  Errors := nil;
  Pool := nil;
  B := TBroadcast.Create;
  try
    SetLength(B.Connections, Length(Connections));
    SetLength(B.Errors, Length(Connections));
    for I := 0 to High(Connections) do
      B.Connections[I] := Connections[I];
    B.Message := Message;
    B.Quiet := Quiet;
    Pool := TPool.Create(@B.SendOne, Length(Connections));
    Pool.Run;
    SetLength(Errors, Length(Connections));
    N := 0;
    for I := 0 to High(Connections) do
      if B.Errors[I] <> '' then
      begin
        Errors[N] := B.Errors[I];
        Inc(N);
      end;
    SetLength(Errors, N);
  finally
    Pool.Free;
    B.Free;
  end;
end;

procedure Broadcast(const Connections: array of TWsConnection;
  const Message: TWsMessage);
var
  Errors: TStringArray;
begin
  DoBroadcast(Connections, Message, False, Errors);
end;

procedure Broadcast(const Connections: array of TWsConnection;
  const Message: TWsMessage; out Errors: TStringArray);
begin
  DoBroadcast(Connections, Message, True, Errors);
end;

{ ---- TWsClientConnection ---- }

constructor TWsClientConnection.Create(ASocket: TPySocket;
  AProtocol: TWsClientProtocol; const AOptions: TWsConnectionOptions);
begin
  { before the thread starts }
  FResponseRcvd := TThrEvent.Create;
  CreateBase(ASocket, AProtocol, AOptions);
end;

destructor TWsClientConnection.Destroy;
begin
  inherited Destroy;
  FResponseRcvd.Free;
end;

procedure TWsClientConnection.ProcessEvent(const Event: TWsEvent);
begin
  { the first event is the answer to the handshake }
  if not FHasResponse then
  begin
    if Event.Kind <> ekResponse then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create('');
    FResponse := Event.Response;
    FHasResponse := True;
    FResponseRcvd.SetEvent;
  end
  else
    inherited ProcessEvent(Event);
end;

procedure TWsClientConnection.ReceiverDone;
begin
  { if there was no answer, the handshake waits no longer }
  FResponseRcvd.SetEvent;
end;

procedure TWsClientConnection.Handshake(const AdditionalHeaders: TWsHeaders;
  const AUserAgent: string; Timeout: Double);
var
  Op: TSendOp;
begin
  FRequest := (FProtocol as TWsClientProtocol).MakeRequest;
  FRequest.Headers.Update(AdditionalHeaders);
  if AUserAgent <> '' then
    FRequest.Headers.SetDefault('User-Agent', AUserAgent);
  FHasRequest := True;
  Op := Default(TSendOp);
  Op.Kind := skRequest;
  Op.Request := FRequest;
  SendContext(Op, wsConnecting);
  if not FResponseRcvd.Wait(Timeout) then
    { DOWNPORT: raise -> error code }
    raise EPyTimeoutError.Create(
      'timed out while waiting for handshake response');
  if FProtocol.HandshakeExc <> nil then
    { DOWNPORT: raise -> error code }
    raise FProtocol.HandshakeExc.Clone;
end;

{ ---- TWsConnector ---- }

function DefaultConnectionOptions: TWsConnectionOptions;
begin
  Result.PingInterval := 20;
  Result.PingTimeout := 20;
  Result.CloseTimeout := 10;
  Result.MaxQueue := 16;
  Result.MaxQueueLow := -1;
end;

function ConnectOptions: TWsConnectOptions;
begin
  Result := Default(TWsConnectOptions);
  Result.Compression := 'deflate';
  Result.UserAgentHeader := WsCommon.UserAgent;
  Result.Proxy := WS_PROXY_AUTO;
  Result.RetryFilter := @IsTransientError;
  Result.ReconnectDelay := @BackoffDelay;
  Result.OpenTimeout := 10;
  Result.Connection := DefaultConnectionOptions;
  Result.MaxSize := 1 shl 20;
  Result.MaxFragmentSize := WS_NO_LIMIT;
  Result.ConnectionClass := TWsClientConnection;
end;

function Connect(const Uri: string): TWsClientConnection;
begin
  Result := Connect(Uri, ConnectOptions);
end;

function Connect(const Uri: string; const Options: TWsConnectOptions):
  TWsClientConnection;
var
  Connector: TWsConnector;
begin
  Connector := TWsConnector.Create(Uri, Options);
  try
    Result := Connector.Connect;
  finally
    Connector.Free;
  end;
end;

function UnixConnect(const Path, Uri: string;
  const Options: TWsConnectOptions): TWsClientConnection;
var
  O: TWsConnectOptions;
  Address: string;
begin
  O := Options;
  if (Path = '') and (O.Socket = nil) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('missing path argument');
  if (Path <> '') and (O.Socket <> nil) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('path is incompatible with sock');
  O.UnixPath := Path;
  Address := Uri;
  if Address = '' then
    if O.Ssl = nil then
      Address := 'ws://localhost/'
    else
      Address := 'wss://localhost/';
  Result := Connect(Address, O);
end;

function UnixConnect(const Path: string; const Uri: string):
  TWsClientConnection;
begin
  Result := UnixConnect(Path, Uri, ConnectOptions);
end;

function IsTransientError(E: Exception): Boolean;
begin
  if E is EPyOSError then
    Exit(True);
  if E is EWsInvalidMessage then
    Exit(EWsInvalidMessage(E).CauseName = 'EOFError');
  if E is EWsInvalidStatus then
    case EWsInvalidStatus(E).Response.StatusCode of
      500, 502, 503, 504: Exit(True);
    end;
  Result := False;
end;

function BackoffDelay(Attempt: Integer): Double;
const
  InitialDelay = 5.0;
  MinDelay = 3.1;
  MaxDelay = 90.0;
  Factor = 1.618;
var
  I: Integer;
begin
  { at random, so that not all clients come back at once }
  if Attempt <= 1 then
    Exit(Secrets.RandBelow(1 shl 30) / (1 shl 30) * InitialDelay);
  Result := MinDelay;
  for I := 3 to Attempt do
  begin
    Result := Result * Factor;
    if Result >= MaxDelay then
      Exit(MaxDelay);
  end;
end;

function GetProxy(const Uri: TWsURI): string;
const
  { the first one that is set }
  ForWss: array[0..2] of string = ('wss', 'socks', 'https');
  ForWs: array[0..3] of string = ('ws', 'socks', 'https', 'http');
var
  Proxies: TUrlDict;

  function Find(const Schemes: array of string): string;
  var
    I: Integer;
  begin
    for I := 0 to High(Schemes) do
      if Proxies.TryGet(Schemes[I], Result) then
      begin
        { macOS gives a SOCKS proxy like this }
        if (Schemes[I] = 'socks') and (Copy(Result, 1, 7) = 'http://') then
          Result := 'socks5h://' + Copy(Result, 8, Length(Result));
        Exit;
      end;
    Result := '';
  end;

begin
  if UrlRequest.ProxyBypass(Uri.Host + ':' + IntToStr(Uri.Port)) then
    Exit('');
  Proxies := UrlRequest.GetProxies;
  if Uri.Secure then
    Result := Find(ForWss)
  else
    Result := Find(ForWs);
end;

constructor TWsConnector.Create(const AUri: string;
  const AOptions: TWsConnectOptions);
var
  I: Integer;
  Found: Boolean;
begin
  inherited Create;
  FUriText := AUri;
  FOptions := AOptions;
  FUri := WsCommon.ParseUri(AUri);
  if not FUri.Secure and (FOptions.Ssl <> nil) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'ssl argument is incompatible with a ws:// URI');
  WsCommon.ValidateSubprotocols(FOptions.Subprotocols);
  if FOptions.Compression = 'deflate' then
  begin
    { enable_client_permessage_deflate: behind the others, unless it is
      there }
    Found := False;
    for I := 0 to High(FOptions.Extensions) do
      if FOptions.Extensions[I].Name = DEFLATE_NAME then
        Found := True;
    if not Found then
    begin
      FOwnDeflate := WsDeflate.DefaultClientDeflate;
      I := Length(FOptions.Extensions);
      SetLength(FOptions.Extensions, I + 1);
      FOptions.Extensions[I] := FOwnDeflate;
    end;
  end
  else if FOptions.Compression <> '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unsupported compression: ' +
      FOptions.Compression);
  FLogger := FOptions.Logger;
  if FLogger = nil then
    FLogger := Logging.LogGetLogger('websockets.client');
  if FOptions.ConnectionClass = nil then
    FOptions.ConnectionClass := TWsClientConnection;
end;

destructor TWsConnector.Destroy;
begin
  FOwnDeflate.Free;
  inherited Destroy;
end;

{ Frees the socket and gives the TLS one in its place }
function StartTls(var Sock: TPySocket; Context: TSSLContext;
  const Hostname: string; const Deadline: TWsDeadline): TPySocket;
begin
  Sock.SetTimeout(SocketTime(TimeLeft(Deadline)));
  Result := Context.WrapSocket(Sock, False, Hostname);
  Sock.Free;
  Sock := Result;
  Result.SetTimeout(TimeoutNone);
end;

{ read_connect_response }
procedure ReadConnectResponse(Sock: TPySocket; const Deadline: TWsDeadline);
var
  Reader: TWsStreamReader;
  Parser: TWsHttpParser;
  Data: RawByteString;
  Outer: EWsInvalidProxyMessage;
begin
  Reader := TWsStreamReader.Create;
  Parser := TWsHttpParser.Create(hkProxyResponse);
  try
    try
      repeat
        Sock.SetTimeout(SocketTime(TimeLeft(Deadline)));
        Data := Sock.RecvStr(4096);
        if Data <> '' then
          Reader.FeedData(Data)
        else
          Reader.FeedEof;
      until Parser.Step(Reader);
    except
      on EPyTimeoutError do
        { DOWNPORT: raise -> error code }
        raise EPyTimeoutError.Create(
          'timed out while connecting to HTTP proxy');
      on E: Exception do
      begin
        Outer := EWsInvalidProxyMessage.Create(
          'did not receive a valid HTTP response from proxy');
        Outer.SetCause(E);
        { DOWNPORT: raise -> error code }
        raise Outer;
      end;
    end;
    Sock.SetTimeout(TimeoutNone);
    if (Parser.Response.StatusCode < 200) or
      (Parser.Response.StatusCode >= 300) then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidProxyStatus.CreateResponse(Parser.Response);
  finally
    Parser.Free;
    Reader.Free;
  end;
end;

{ connect_http_proxy }
function TWsConnector.OpenHttpProxy(const Proxy: TWsProxy;
  const Deadline: TWsDeadline): TPySocket;
var
  Context: TSSLContext;
  Hostname: string;
begin
  Result := SocketX.CreateConnection(Proxy.Host, Proxy.Port,
    SocketTime(TimeLeft(Deadline)));
  try
    if Proxy.Scheme = 'https' then
    begin
      Hostname := FOptions.ProxyServerHostname;
      if Hostname = '' then
        Hostname := Proxy.Host;
      Context := FOptions.ProxySsl;
      if Context = nil then
      begin
        FProxyContext := Ssl.CreateDefaultContext;
        Context := FProxyContext;
      end;
      StartTls(Result, Context, Hostname, Deadline);
    end;
    Result.SendAllStr(WsCommon.PrepareConnectRequest(Proxy, FUri,
      FOptions.UserAgentHeader));
    ReadConnectResponse(Result, Deadline);
  except
    FreeAndNil(Result);
    raise;
  end;
end;

function TWsConnector.OpenSocket(const Deadline: TWsDeadline): TPySocket;
var
  ProxyText, Host: string;
  Proxy: TWsProxy;
  Port: Integer;
begin
  Result := nil;
  if FOptions.UnixPath <> '' then
  begin
    {$IFDEF UNIX}
    Result := TPySocket.Create(AF_UNIX, SOCK_STREAM);
    try
      Result.SetTimeout(SocketTime(TimeLeft(Deadline)));
      Result.Connect(SocketX.UnixAddr(FOptions.UnixPath));
      Result.SetTimeout(TimeoutNone);
    except
      FreeAndNil(Result);
      raise;
    end;
    Exit;
    {$ELSE}
    { DOWNPORT: raise -> error code }
    raise EPyNotImplementedError.Create(
      'there are no Unix sockets on this system');
    {$ENDIF}
  end;
  ProxyText := FOptions.Proxy;
  if ProxyText = WS_PROXY_AUTO then
    ProxyText := GetProxy(FUri);
  if ProxyText <> '' then
  begin
    Proxy := WsCommon.ParseProxy(ProxyText);
    if Copy(Proxy.Scheme, 1, 5) = 'socks' then
      { DOWNPORT: raise -> error code }
      raise EPyImportError.Create(
        'connecting through a SOCKS proxy requires python-socks');
    if (Proxy.Scheme <> 'https') and (FOptions.ProxySsl <> nil) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(
        'proxy_ssl argument is incompatible with an http:// proxy');
    if (Proxy.Scheme = 'https') and FUri.Secure then
      { DOWNPORT: raise -> error code }
      raise EPyNotImplementedError.Create('a wss:// URI through an ' +
        'https:// proxy is not supported');
    Result := OpenHttpProxy(Proxy, Deadline);
  end
  else
  begin
    Host := FOptions.Host;
    if Host = '' then
      Host := FUri.Host;
    Port := FOptions.Port;
    if Port = 0 then
      Port := FUri.Port;
    Result := SocketX.CreateConnection(Host, Port,
      SocketTime(TimeLeft(Deadline)));
  end;
  Result.SetTimeout(TimeoutNone);
end;

procedure SetNoDelay(Sock: TPySocket);
begin
  if (Sock.Family = AF_INET) or (Sock.Family = AF_INET6) then
    Sock.SetSockOpt(IPPROTO_TCP, TCP_NODELAY, 1);
end;

function TWsConnector.OpenConnection(const Deadline: TWsDeadline):
  TWsClientConnection;
var
  Sock: TPySocket;
  Context, Own: TSSLContext;
  Protocol: TWsClientProtocol;
  Hostname: string;
begin
  Own := nil;
  Protocol := nil;
  FProxyContext := nil;
  if FOptions.Socket <> nil then
  begin
    Sock := FOptions.Socket;
    { it is used up }
    FSocketGiven := True;
    FOptions.Socket := nil;
  end
  else
    Sock := nil;
  try
    if Sock = nil then
      Sock := OpenSocket(Deadline);
    Own := FProxyContext;
    SetNoDelay(Sock);
    if FUri.Secure then
    begin
      Context := FOptions.Ssl;
      if Context = nil then
      begin
        Own := Ssl.CreateDefaultContext;
        Context := Own;
      end;
      Hostname := FOptions.ServerHostname;
      if Hostname = '' then
        Hostname := FUri.Host;
      StartTls(Sock, Context, Hostname, Deadline);
    end;
    Protocol := TWsClientProtocol.Create(FUri, wsConnecting, FLogger);
    if FOptions.HasOrigin then
      Protocol.Origin := FOptions.Origin;
    Protocol.AvailableExtensions := FOptions.Extensions;
    Protocol.AvailableSubprotocols := FOptions.Subprotocols;
    Protocol.MaxMessageSize := FOptions.MaxSize;
    Protocol.MaxFragmentSize := FOptions.MaxFragmentSize;
    { from here on it owns the socket and the protocol }
    Result := FOptions.ConnectionClass.Create(Sock, Protocol,
      FOptions.Connection);
    Result.FOwnContext := Own;
  except
    Protocol.Free;
    Sock.Free;
    if Own <> FProxyContext then
      Own.Free;
    FProxyContext.Free;
    raise;
  end;
  try
    Result.Handshake(FOptions.AdditionalHeaders, FOptions.UserAgentHeader,
      TimeLeft(Deadline));
  except
    FreeAndNil(Result);
    raise;
  end;
end;

{ True to go on with another URI. Raises an error for a redirect that must
  not be followed. }
function TWsConnector.ProcessRedirect(E: EWsInvalidStatus;
  out NewUri: string): Boolean;
const
  Secrets: array[0..2] of string = ('authorization', 'cookie',
    'proxy-authorization');
var
  Target: TWsURI;
  I: Integer;
begin
  NewUri := '';
  Result := False;
  case E.Response.StatusCode of
    300, 301, 302, 303, 307, 308: ;
  else
    Exit;
  end;
  if not E.Response.Headers.Contains('Location') then
    Exit;
  NewUri := UrlParser.UrlJoin(FUriText, E.Response.Headers.Get('Location'));
  Target := WsCommon.ParseUri(NewUri);
  if FSocketGiven then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('cannot follow redirect to ' + NewUri +
      ' with a preexisting socket');
  if FUri.Secure and not Target.Secure then
    { DOWNPORT: raise -> error code }
    raise EWsSecurityError.Create('cannot follow redirect to non-secure ' +
      'URI ' + NewUri);
  { another server }
  if (FUri.Secure <> Target.Secure) or (FUri.Host <> Target.Host) or
    (FUri.Port <> Target.Port) then
  begin
    if FOptions.UnixPath <> '' then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('cannot follow cross-origin redirect to ' +
        NewUri + ' with a Unix socket');
    if (FOptions.Host <> '') or (FOptions.Port <> 0) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('cannot follow cross-origin redirect to ' +
        NewUri + ' with an explicit host and port');
    { it must not learn what is for the first one }
    for I := 0 to High(Secrets) do
      if FOptions.AdditionalHeaders.Contains(Secrets[I]) then
        FOptions.AdditionalHeaders.Delete(Secrets[I]);
  end;
  Result := True;
end;

function TWsConnector.Connect: TWsClientConnection;
var
  Deadline: TWsDeadline;
  I: Integer;
  NewUri: string;
begin
  Deadline := StartDeadline(FOptions.OpenTimeout);
  for I := 1 to MaxRedirects do
  begin
    try
      Result := OpenConnection(Deadline);
      Result.StartKeepalive;
      Exit;
    except
      on E: EWsInvalidStatus do
        if not ProcessRedirect(E, NewUri) then
          raise;
    end;
    FUriText := NewUri;
    FUri := WsCommon.ParseUri(NewUri);
  end;
  { DOWNPORT: raise -> error code }
  raise EWsSecurityError.CreateFmt('more than %d redirects',
    [MaxRedirects]);
end;

procedure TWsConnector.Stop;
begin
  FStopped := True;
end;

procedure TWsConnector.RunForever(Handler: TWsClientHandler);
var
  Connection: TWsClientConnection;
  Attempt: Integer;
  Delay, Left, Step: Double;
  Handling: Boolean;
begin
  Attempt := 0;
  Handling := False;
  FStopped := False;
  while not FStopped do
  begin
    try
      Connection := Connect;
      { errors from here on are not for the filter }
      Handling := True;
      try
        try
          Handler(Connection);
        except
          Connection.Close(CLOSE_INTERNAL_ERROR);
          raise;
        end;
        Connection.Close;
      finally
        Connection.Free;
      end;
      Handling := False;
      Attempt := 0;
    except
      on E: Exception do
      begin
        if Handling or not FOptions.RetryFilter(E) then
          raise;
        Inc(Attempt);
        Delay := FOptions.ReconnectDelay(Attempt);
        FLogger.Info('connect failed; reconnecting in %.1f seconds: %s',
          [Delay, WsCommon.ErrorName(E) + ': ' + E.Message]);
        { Stop is noticed soon }
        Left := Delay;
        while (Left > 0) and not FStopped do
        begin
          Step := Left;
          if Step > 0.1 then
            Step := Double(0.1);
          TimeX.PySleep(Step);
          Left := Left - Step;
        end;
      end;
    end;
  end;
end;

{ ---- TWsServerConnection ---- }

constructor TWsServerConnection.Create(ASocket: TPySocket;
  AProtocol: TWsServerProtocol; AServer: TWsServer;
  const AOptions: TWsConnectionOptions);
begin
  { before the thread starts }
  FRequestRcvd := TThrEvent.Create;
  FServer := AServer;
  CreateBase(ASocket, AProtocol, AOptions);
end;

destructor TWsServerConnection.Destroy;
begin
  inherited Destroy;
  FRequestRcvd.Free;
end;

function TWsServerConnection.SelectForProtocol(
  AProtocol: TWsServerProtocol; const Offered: TStringArray): string;
begin
  Result := FServer.FOptions.SelectSubprotocol(Self, Offered);
end;

procedure TWsServerConnection.ProcessEvent(const Event: TWsEvent);
begin
  { the first event is the request of the handshake }
  if not FHasRequest then
  begin
    if Event.Kind <> ekRequest then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create('');
    FRequest := Event.Request;
    FHasRequest := True;
    FRequestRcvd.SetEvent;
  end
  else
    inherited ProcessEvent(Event);
end;

procedure TWsServerConnection.ReceiverDone;
begin
  { if there was no request, the handshake waits no longer }
  FRequestRcvd.SetEvent;
end;

function TWsServerConnection.Respond(Status: Integer; const Text: string):
  TWsResponse;
begin
  Result := (FProtocol as TWsServerProtocol).Reject(Status, Text);
end;

procedure TWsServerConnection.Handshake(ProcessRequest: TWsProcessRequest;
  ProcessResponse: TWsProcessResponse; const AServerName: string;
  Timeout: Double);
const
  InternalError = 'Failed to open a WebSocket connection.'#10 +
    'See server log for more information.'#10;
var
  Op: TSendOp;
  Answered: Boolean;
begin
  if not FRequestRcvd.Wait(Timeout) then
    { DOWNPORT: raise -> error code }
    raise EPyTimeoutError.Create(
      'timed out while waiting for handshake request');
  if not FHasRequest then
    Exit;
  Answered := False;
  if ProcessRequest <> nil then
    try
      Answered := ProcessRequest(Self, FRequest, FResponse);
    except
      on E: Exception do
      begin
        LogProblem(FLogger, 'process_request failed', E);
        FResponse := Respond(500, InternalError);
        Answered := True;
      end;
    end;
  if not Answered then
    FResponse := (FProtocol as TWsServerProtocol).Accept(FRequest);
  if AServerName <> '' then
    FResponse.Headers.Add('Server', AServerName);
  if ProcessResponse <> nil then
    try
      ProcessResponse(Self, FRequest, FResponse);
    except
      on E: Exception do
      begin
        LogProblem(FLogger, 'process_response failed', E);
        FResponse := Respond(500, InternalError);
      end;
    end;
  { a server that is stopping opens nothing more }
  if (FResponse.StatusCode = 101) and FServer.FSocketClosed.IsSet then
    FResponse := Respond(503, 'Server is shutting down.'#10);
  FHasResponse := True;
  if State = wsConnecting then
  begin
    Op := Default(TSendOp);
    Op.Kind := skResponse;
    Op.Response := FResponse;
    SendContext(Op, wsConnecting);
  end;
end;

{ ---- TWsServer ---- }

function ServeOptions: TWsServeOptions;
begin
  Result := Default(TWsServeOptions);
  Result.Compression := 'deflate';
  Result.ServerHeader := WsCommon.ServerName;
  Result.OpenTimeout := 10;
  Result.Connection := DefaultConnectionOptions;
  Result.MaxSize := 1 shl 20;
  Result.MaxFragmentSize := WS_NO_LIMIT;
  Result.ConnectionClass := TWsServerConnection;
end;

{ The socket of the options, or a new one }
function ListenOn(const Host: string; Port: Integer;
  const Options: TWsServeOptions): TPySocket;
begin
  if Options.Socket <> nil then
  begin
    if Host <> '' then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('host is incompatible with sock');
    if Port <> 0 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('port is incompatible with sock');
    if Options.UnixPath <> '' then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('path is incompatible with sock');
    Exit(Options.Socket);
  end;
  if Options.UnixPath <> '' then
  begin
    {$IFDEF UNIX}
    Exit(SocketX.CreateServer(SocketX.UnixAddr(Options.UnixPath), AF_UNIX));
    {$ELSE}
    { DOWNPORT: raise -> error code }
    raise EPyNotImplementedError.Create(
      'there are no Unix sockets on this system');
    {$ENDIF}
  end;
  Result := SocketX.CreateServer(SocketX.InetAddr(Host, Port));
end;

function Serve(Handler: TWsHandler; const Host: string; Port: Integer;
  const Options: TWsServeOptions): TWsServer;
begin
  Result := TWsServer.Create(ListenOn(Host, Port, Options), Handler,
    Options);
end;

function Serve(Handler: TWsHandler; const Host: string; Port: Integer):
  TWsServer;
begin
  Result := Serve(Handler, Host, Port, ServeOptions);
end;

function Serve(Handler: TWsHandlerProc; const Host: string; Port: Integer;
  const Options: TWsServeOptions): TWsServer;
begin
  Result := TWsServer.Create(ListenOn(Host, Port, Options), nil, Options);
  Result.FHandlerProc := Handler;
end;

function Serve(Handler: TWsHandlerProc; const Host: string; Port: Integer):
  TWsServer;
begin
  Result := Serve(Handler, Host, Port, ServeOptions);
end;

function UnixServe(Handler: TWsHandler; const Path: string;
  const Options: TWsServeOptions): TWsServer;
var
  O: TWsServeOptions;
begin
  O := Options;
  O.UnixPath := Path;
  if (Path = '') and (O.Socket = nil) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('missing path argument');
  Result := Serve(Handler, '', 0, O);
end;

constructor TWsServer.Create(ASocket: TPySocket; AHandler: TWsHandler;
  const AOptions: TWsServeOptions);
var
  I: Integer;
  Found: Boolean;
begin
  inherited Create;
  { first, so that it is freed if something fails }
  FSocket := ASocket;
  FHandler := AHandler;
  FOptions := AOptions;
  FShut := True;
  FLogger := FOptions.Logger;
  if FLogger = nil then
    FLogger := Logging.LogGetLogger('websockets.server');
  WsCommon.ValidateSubprotocols(FOptions.Subprotocols);
  if FOptions.Compression = 'deflate' then
  begin
    { enable_server_permessage_deflate }
    Found := False;
    for I := 0 to High(FOptions.Extensions) do
      if FOptions.Extensions[I].Name = DEFLATE_NAME then
        Found := True;
    if not Found then
    begin
      FOwnDeflate := WsDeflate.DefaultServerDeflate;
      I := Length(FOptions.Extensions);
      SetLength(FOptions.Extensions, I + 1);
      FOptions.Extensions[I] := FOwnDeflate;
    end;
  end
  else if FOptions.Compression <> '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unsupported compression: ' +
      FOptions.Compression);
  if FOptions.ConnectionClass = nil then
    FOptions.ConnectionClass := TWsServerConnection;
  if FOptions.Ssl <> nil then
  begin
    { the handshake is for the thread of the connection }
    FSocket := FOptions.Ssl.WrapSocket(ASocket, True, '', False);
    ASocket.Free;
  end;
  FLock := TThrLock.Create;
  FReleased := TThrCondition.Create(FLock);
  FSocketClosed := TThrEvent.Create;
  SocketX.SocketPair(FWatcher, FNotifier);
  FShut := False;
end;

destructor TWsServer.Destroy;
begin
  if not FShut then
    Shutdown;
  if FServeThread <> nil then
  begin
    FServeThread.Join;
    FServeThread.Free;
  end;
  if FLock <> nil then
    FreeThreads(True);
  FWatcher.Free;
  FNotifier.Free;
  FSocketClosed.Free;
  FReleased.Free;
  FLock.Free;
  FOwnDeflate.Free;
  FSocket.Free;
  inherited Destroy;
end;

function TWsServer.Address: TSockAddress;
begin
  Result := FSocket.GetSockName;
end;

{ get_socket_name }
function SocketName(Sock: TPySocket): string;
var
  A: TSockAddress;
begin
  A := Sock.GetSockName;
  case A.Shape of
    asInet: Result := A.Host + ':' + IntToStr(A.Port);
    asInet6: Result := '[' + A.Host + ']:' + IntToStr(A.Port);
  else
    Result := A.Path;
  end;
end;

{ ---- threads ---- }

procedure TWsServer.THandlerThread.Run;
begin
  try
    FServer.HandleSocket(FSocket);
  finally
    FServer.FLock.Acquire;
    FDone := True;
    FServer.FLock.Release;
  end;
end;

{ the threads that are done, or all of them, which waits for them }
procedure TWsServer.FreeThreads(All: Boolean);
var
  Old: array of THandlerThread;
  I, N, K: Integer;
begin
  Old := nil;
  FLock.Acquire;
  SetLength(Old, Length(FThreads));
  N := 0;
  K := 0;
  for I := 0 to High(FThreads) do
    if All or FThreads[I].FDone then
    begin
      Old[N] := FThreads[I];
      Inc(N);
    end
    else
    begin
      FThreads[K] := FThreads[I];
      Inc(K);
    end;
  SetLength(FThreads, K);
  FLock.Release;
  for I := 0 to N - 1 do
  begin
    Old[I].Join;
    Old[I].Free;
  end;
end;

function TWsServer.RunningThreads: Integer;
var
  I: Integer;
begin
  Result := 0;
  FLock.Acquire;
  for I := 0 to High(FThreads) do
    if not FThreads[I].FDone then
      Inc(Result);
  FLock.Release;
end;

procedure TWsServer.ServeForever;
var
  Poller: TDefaultSelector;
  Sock: TPySocket;
  Thread: THandlerThread;
  Peer: TSockAddress;
begin
  FLock.Acquire;
  FServing := True;
  FLock.Release;
  Poller := TDefaultSelector.Create;
  try
    try
      Poller.RegisterFd(FWatcher.Fileno, EVENT_READ);
      Poller.RegisterFd(FSocket.Fileno, EVENT_READ);
      FLogger.Info('server listening on %s', [SocketName(FSocket)]);
    except
      on Exception do
        { shut down before it started }
        Exit;
    end;
    while True do
    begin
      if Poller.SelectNone = nil then
        Continue;
      if FShut then
        Break;
      try
        Sock := FSocket.Accept(Peer);
      except
        on EPyOSError do
          Break;
      end;
      FreeThreads(False);
      Thread := THandlerThread.Create;
      Thread.FServer := Self;
      Thread.FSocket := Sock;
      FLock.Acquire;
      SetLength(FThreads, Length(FThreads) + 1);
      FThreads[High(FThreads)] := Thread;
      FLock.Release;
      Thread.Start;
    end;
  finally
    Poller.Close;
    Poller.Free;
    FSocketClosed.SetEvent;
  end;
end;

procedure TWsServer.Start;
begin
  if FServeThread <> nil then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('the server has been started');
  FServeThread := TThrThread.CreateTarget(@ServeForever, '', tdTrue,
    'serve_forever');
  FLock.Acquire;
  FServing := True;
  FLock.Release;
  FServeThread.Start;
end;

type
  TCloser = class
    Connections: TWsServerConnectionArray;
    Code: Integer;
    Reason: string;
    procedure CloseOne(Index: Integer);
  end;

procedure TCloser.CloseOne(Index: Integer);
begin
  try
    Connections[Index].Close(Code, Reason);
  except
    on Exception do
      ;
  end;
end;

procedure TWsServer.Shutdown(CloseConnections: Boolean; Code: Integer;
  const Reason: string);
var
  Closer: TCloser;
  Pool: TPool;
  Waits: Boolean;
begin
  FShut := True;
  FLogger.Info('server closing', []);
  { no new connections }
  try
    FNotifier.SendAllStr('x');
  except
    on EPyOSError do
      { a second call }
      ;
  end;
  FNotifier.Close;
  FLock.Acquire;
  Waits := FServing;
  FLock.Release;
  { Python waits for ever if the server never ran }
  if Waits then
    FSocketClosed.Wait
  else
    FSocketClosed.SetEvent;
  { not before, as ServeForever may be about to use it }
  FSocket.Close;
  if CloseConnections then
    { connections that are opening get an answer 503, or their time runs
      out }
    while RunningThreads > 0 do
    begin
      Closer := TCloser.Create;
      Closer.Code := Code;
      Closer.Reason := Reason;
      Closer.Connections := HoldConnections;
      try
        if Closer.Connections = nil then
          TimeX.PySleep(Double(ShutdownPollingInterval))
        else
        begin
          Pool := TPool.Create(@Closer.CloseOne,
            Length(Closer.Connections));
          try
            Pool.Run;
          finally
            Pool.Free;
          end;
        end;
      finally
        ReleaseConnections(Closer.Connections);
        Closer.Free;
      end;
    end;
  FreeThreads(True);
  FLogger.Info('server closed', []);
end;

{ ---- the connections of a server ---- }

function TWsServer.HoldConnections: TWsServerConnectionArray;
var
  I, N: Integer;
begin
  Result := nil;
  FLock.Acquire;
  SetLength(Result, Length(FConnections));
  N := 0;
  for I := 0 to High(FConnections) do
    if FConnections[I].State = wsOpen then
    begin
      Inc(FConnections[I].FHolders);
      Result[N] := FConnections[I];
      Inc(N);
    end;
  SetLength(Result, N);
  FLock.Release;
end;

procedure TWsServer.ReleaseConnections(const List:
  TWsServerConnectionArray);
var
  I: Integer;
begin
  if List = nil then
    Exit;
  FLock.Acquire;
  for I := 0 to High(List) do
    Dec(List[I].FHolders);
  FReleased.NotifyAll;
  FLock.Release;
end;

{ takes a connection out and waits until nobody else uses it }
procedure TWsServer.Forget(Connection: TWsServerConnection);
var
  I, J: Integer;
begin
  FLock.Acquire;
  try
    J := 0;
    for I := 0 to High(FConnections) do
      if FConnections[I] <> Connection then
      begin
        FConnections[J] := FConnections[I];
        Inc(J);
      end;
    SetLength(FConnections, J);
    while Connection.FHolders > 0 do
      FReleased.Wait;
  finally
    FLock.Release;
  end;
end;

procedure SendToAll(Server: TWsServer; const Message: TWsMessage);
var
  List: TWsServerConnectionArray;
  Plain: TWsConnectionArray;
  I: Integer;
begin
  List := Server.HoldConnections;
  try
    Plain := nil;
    SetLength(Plain, Length(List));
    for I := 0 to High(List) do
      Plain[I] := List[I];
    WebSockets.Broadcast(Plain, Message);
  finally
    Server.ReleaseConnections(List);
  end;
end;

procedure TWsServer.Broadcast(const Text: string);
begin
  SendToAll(Self, TextMessage(Text));
end;

procedure TWsServer.BroadcastBinary(const Data: RawByteString);
begin
  SendToAll(Self, BinaryMessage(Data));
end;

{ nil if it fails; the socket is freed then }
function TWsServer.OpenConnection(ASocket: TPySocket;
  const Deadline: TWsDeadline): TWsServerConnection;
var
  Protocol: TWsServerProtocol;
begin
  Protocol := nil;
  try
    SetNoDelay(ASocket);
    if FOptions.Ssl <> nil then
    begin
      ASocket.SetTimeout(SocketTime(TimeLeft(Deadline)));
      (ASocket as TSSLSocket).DoHandshake;
      ASocket.SetTimeout(TimeoutNone);
    end;
    Protocol := TWsServerProtocol.Create(wsConnecting, FLogger);
    Protocol.Origins := FOptions.Origins;
    Protocol.AvailableExtensions := FOptions.Extensions;
    Protocol.AvailableSubprotocols := FOptions.Subprotocols;
    Protocol.MaxMessageSize := FOptions.MaxSize;
    Protocol.MaxFragmentSize := FOptions.MaxFragmentSize;
    Result := FOptions.ConnectionClass.Create(ASocket, Protocol, Self,
      FOptions.Connection);
    if FOptions.SelectSubprotocol <> nil then
      Protocol.SelectSubprotocol := @Result.SelectForProtocol;
  except
    on Exception do
    begin
      Protocol.Free;
      ASocket.Free;
      Result := nil;
    end;
  end;
end;

{ sock_handler }
procedure TWsServer.HandleSocket(ASocket: TPySocket);
var
  Deadline: TWsDeadline;
  Connection: TWsServerConnection;
begin
  Deadline := StartDeadline(FOptions.OpenTimeout);
  Connection := OpenConnection(ASocket, Deadline);
  if Connection = nil then
    Exit;
  try
    try
      Connection.Handshake(FOptions.ProcessRequest,
        FOptions.ProcessResponse, FOptions.ServerHeader,
        TimeLeft(Deadline));
      if Connection.State = wsOpen then
        RunConnection(Connection);
    except
      on Exception do
        { the connection is gone; the handler has not run }
        ;
    end;
  finally
    Connection.Free;
  end;
end;

procedure TWsServer.RunConnection(Connection: TWsServerConnection);
begin
  FLock.Acquire;
  SetLength(FConnections, Length(FConnections) + 1);
  FConnections[High(FConnections)] := Connection;
  FLock.Release;
  try
    Connection.StartKeepalive;
    try
      try
        if FHandlerProc <> nil then
          FHandlerProc(Connection)
        else
          FHandler(Connection);
      except
        Connection.Close(CLOSE_INTERNAL_ERROR);
        raise;
      end;
      Connection.Close;
    except
      on E: Exception do
        LogProblem(FLogger, 'connection handler failed', E);
    end;
  finally
    Forget(Connection);
  end;
end;

{ ---- TWsBasicAuth ---- }

constructor TWsBasicAuth.Create(const ARealm: string; const Names,
  Passwords: array of string);
var
  I: Integer;
begin
  inherited Create;
  if Length(Names) <> Length(Passwords) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('invalid credentials argument');
  FRealm := ARealm;
  SetLength(FNames, Length(Names));
  SetLength(FPasswords, Length(Names));
  for I := 0 to High(Names) do
  begin
    FNames[I] := Names[I];
    FPasswords[I] := Passwords[I];
  end;
end;

constructor TWsBasicAuth.Create(const ARealm: string;
  ACheck: TWsCheckCredentials);
begin
  inherited Create;
  if ACheck = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'provide either credentials or check_credentials');
  FRealm := ARealm;
  FCheck := ACheck;
end;

function TWsBasicAuth.ProcessRequest(Connection: TWsServerConnection;
  const Request: TWsRequest; out Response: TWsResponse): Boolean;

  procedure Refuse(const Text: string);
  begin
    Response := Connection.Respond(401, Text);
    Response.Headers.Add('WWW-Authenticate',
      WsCommon.BuildWwwAuthenticateBasic(FRealm));
  end;

var
  Authorization, User, Password: string;
  I: Integer;
  Good: Boolean;
begin
  Response := Default(TWsResponse);
  Result := True;
  if not Request.Headers.TryGet('Authorization', Authorization) then
  begin
    Refuse('Missing credentials'#10);
    Exit;
  end;
  try
    WsCommon.ParseAuthorizationBasic(Authorization, User, Password);
  except
    on EWsInvalidHeader do
    begin
      Refuse('Unsupported credentials'#10);
      Exit;
    end;
  end;
  Good := False;
  if FCheck <> nil then
    Good := FCheck(User, Password)
  else
    { the last one with a name counts, as in a dict }
    for I := 0 to High(FNames) do
      if FNames[I] = User then
        Good := Secrets.CompareDigest(PyIO.BytesOf(FPasswords[I]),
          PyIO.BytesOf(Password));
  if not Good then
  begin
    Refuse('Invalid credentials'#10);
    Exit;
  end;
  Connection.Username := User;
  Result := False;
end;

end.
