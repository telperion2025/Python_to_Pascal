unit AsyncNet;

{ AsyncNet - the network and subprocess half of Python's package asyncio.

  Translated from CPython 3.12 (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt):
  Lib/asyncio protocols, transports, streams, sslproto, trsock, subprocess
  and base_subprocess, with the parts of base_events, selector_events and
  unix_events that make connections, servers, datagram endpoints, pipes and
  child processes. The event loop itself is in unit Asyncio; using this unit
  makes TAsyncNetLoop the class of new loops.

  Adaptations:
  - Protocols, transports, servers, stream readers and writers and processes
    are interfaces and free themselves. A protocol is a descendant of
    TAsyncProtocol, which has the methods of all kinds of protocols; one
    whose Buffered returns True gets GetBuffer and BufferUpdated instead of
    DataReceived.
  - protocol_factory is made with AsyncFactory from a class or a function.
  - The keyword arguments are in records, AsyncOptions and AsyncProcOptions
    with the defaults. ssl=True is UseSsl.
  - Host '' and port NO_PORT stand for None.
  - An exception in ConnectionLost, ErrorReceived and so on is a box
    (IAsyncExc), nil for None.
  - get_extra_info is a property each: Socket, SockName, PeerName, Pipe,
    SslContext and SslObject, which also gives the certificate and cipher.
  - A socket or descriptor that is given to the loop belongs to the loop from
    then on, a socket also when the call fails.
  - The callback of a stream server always runs as a coroutine, in a task.
  - create_server keeps the order of the addresses that getaddrinfo gives.
  - The ResourceWarnings about transports that were not closed come when the
    loop is freed, as an object has no __del__ of its own here. A child that
    still runs is ended then; Python leaves it running.
  - A TLS transport that was closed twice, which a stream does by itself,
    still answers; in Python 3.12 its methods raise AttributeError. What is
    written to it is dropped.
  - writelines() after the connection is lost is counted like write().
  - On Windows the proactor loop is the default, as in Python, and pipes
    and child processes work with it. The selector loop, TAsyncNetLoop,
    raises NotImplementedError for them, as Python's does. Unix sockets
    and signal handlers raise NotImplementedError on Windows, as in
    Python. On Unix a child is waited for with a pidfd, or on older
    systems with a timer in the loop; on Windows with a wait of the
    proactor on the handle of the process.
  - A new loop makes the process ignore SIGPIPE if no handler is set, as
    Python does when it starts. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Asyncio, SocketX, Ssl, PyIO,
  Threading, Signal, Selectors;

const
  NO_PORT = -1;
  ASYNC_DEFAULT_LIMIT = 65536;
  ASYNC_SSL_HANDSHAKE_TIMEOUT = 60.0;
  ASYNC_SSL_SHUTDOWN_TIMEOUT = 30.0;
  { stdin, stdout and stderr of a process; also a descriptor }
  ASYNC_PIPE = -1;
  ASYNC_STDOUT = -2;
  ASYNC_DEVNULL = -3;
  ASYNC_INHERIT = -4;        { None }

type
  TAsyncNetLoop = class;
  TAsyncTransport = class;
  TAsyncProtocol = class;

  TRawByteStringArray = array of RawByteString;

  IAsyncProtocol = interface;

  IAsyncTransport = interface
    ['{6B0C2C1E-5D0B-4B53-9B35-1B5C5E4B8A01}']
    function Repr: string;
    function Impl: TAsyncTransport;
    procedure Close;
    function IsClosing: Boolean;
    procedure Abort;
    procedure SetProtocol(const Protocol: IAsyncProtocol);
    function GetProtocol: IAsyncProtocol;
    function IsReading: Boolean;
    procedure PauseReading;
    procedure ResumeReading;
    procedure Write(const Data: RawByteString);
    procedure WriteLines(const Data: array of RawByteString);
    procedure WriteEof;
    function CanWriteEof: Boolean;
    function GetWriteBufferSize: Int64;
    procedure GetWriteBufferLimits(out Low, High: Int64);
    { -1 for None }
    procedure SetWriteBufferLimits(High: Int64 = -1; Low: Int64 = -1);
    { datagrams; without an address to the one of the endpoint }
    procedure SendTo(const Data: RawByteString); overload;
    procedure SendTo(const Data: RawByteString; const Addr: TSockAddress);
      overload;
    { get_extra_info(); they belong to the transport and are nil, NoAddr or
      -1 for None }
    function GetSocket: TPySocket;
    function GetSockName: TSockAddress;
    function GetPeerName: TSockAddress;
    function GetPipe: Integer;
    function GetSslContext: TSSLContext;
    function GetSslObject: TSSLObject;
    property Socket: TPySocket read GetSocket;
    property SockName: TSockAddress read GetSockName;
    property PeerName: TSockAddress read GetPeerName;
    property Pipe: Integer read GetPipe;
    property SslContext: TSSLContext read GetSslContext;
    property SslObject: TSSLObject read GetSslObject;
  end;

  IAsyncProcessTransport = interface(IAsyncTransport)
    ['{6B0C2C1E-5D0B-4B53-9B35-1B5C5E4B8A02}']
    function GetPid: Integer;
    { False for None }
    function GetReturnCode(out Code: Integer): Boolean;
    { nil for None }
    function GetPipeTransport(Fd: Integer): IAsyncTransport;
    procedure SendSignal(Signum: Integer);
    procedure Terminate;
    procedure Kill;
  end;

  IAsyncProtocol = interface
    function Impl: TAsyncProtocol;
    function Repr: string;
    function Buffered: Boolean;
    procedure ConnectionMade(const Transport: IAsyncTransport);
    procedure ConnectionLost(const Exc: IAsyncExc);
    procedure PauseWriting;
    procedure ResumeWriting;
    procedure DataReceived(const Data: RawByteString);
    { True keeps the transport open }
    function EofReceived: Boolean;
    { a buffer of Size bytes, more than none }
    function GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
    procedure BufferUpdated(Count: SizeInt);
    procedure DatagramReceived(const Data: RawByteString;
      const Addr: TSockAddress);
    procedure ErrorReceived(const Exc: IAsyncExc);
    procedure PipeDataReceived(Fd: Integer; const Data: RawByteString);
    procedure PipeConnectionLost(Fd: Integer; const Exc: IAsyncExc);
    procedure ProcessExited;
    { the loop was freed while the connection was open; references to
      transports have to go }
    procedure Abandoned;
  end;

  { BaseProtocol, Protocol, BufferedProtocol, DatagramProtocol and
    SubprocessProtocol }
  TAsyncProtocol = class(TInterfacedObject, IAsyncProtocol)
  public
    constructor Create; virtual;
    function Impl: TAsyncProtocol;
    function Repr: string; virtual;
    function Buffered: Boolean; virtual;
    procedure ConnectionMade(const Transport: IAsyncTransport); virtual;
    procedure ConnectionLost(const Exc: IAsyncExc); virtual;
    procedure PauseWriting; virtual;
    procedure ResumeWriting; virtual;
    procedure DataReceived(const Data: RawByteString); virtual;
    function EofReceived: Boolean; virtual;
    function GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
      virtual;
    procedure BufferUpdated(Count: SizeInt); virtual;
    procedure DatagramReceived(const Data: RawByteString;
      const Addr: TSockAddress); virtual;
    procedure ErrorReceived(const Exc: IAsyncExc); virtual;
    procedure PipeDataReceived(Fd: Integer; const Data: RawByteString);
      virtual;
    procedure PipeConnectionLost(Fd: Integer; const Exc: IAsyncExc);
      virtual;
    procedure ProcessExited; virtual;
    procedure Abandoned; virtual;
  end;
  TAsyncProtocolClass = class of TAsyncProtocol;

  IAsyncFactory = interface
    function Make: IAsyncProtocol;
  end;
  TAsyncFactoryMethod = function: IAsyncProtocol of object;
  TAsyncFactoryNested = function: IAsyncProtocol is nested;

  TAsyncSendfileMode = (smUnsupported, smTryNative, smFallback);

  { Transport and its relatives: what a kind of transport does not have
    raises NotImplementedError }
  TAsyncTransport = class(TInterfacedObject, IAsyncTransport)
  private
    { the loop went away before it was closed; a writer has warned of it }
    FAbandoned, FWarned: Boolean;
  protected
    procedure ForceClose(const Exc: IAsyncExc); virtual;
    function StartTlsCompatible: Boolean; virtual;
    function SendfileCompatible: TAsyncSendfileMode; virtual;
    function ProtocolPaused: Boolean; virtual;
    procedure DoSendTo(const Data: RawByteString; const Addr: TSockAddress);
      virtual;
  public
    function Repr: string; virtual;
    function Impl: TAsyncTransport;
    procedure Close; virtual;
    function IsClosing: Boolean; virtual;
    procedure Abort; virtual;
    procedure SetProtocol(const Protocol: IAsyncProtocol); virtual;
    function GetProtocol: IAsyncProtocol; virtual;
    function IsReading: Boolean; virtual;
    procedure PauseReading; virtual;
    procedure ResumeReading; virtual;
    procedure Write(const Data: RawByteString); virtual;
    procedure WriteLines(const Data: array of RawByteString); virtual;
    procedure WriteEof; virtual;
    function CanWriteEof: Boolean; virtual;
    function GetWriteBufferSize: Int64; virtual;
    procedure GetWriteBufferLimits(out Low, High: Int64); virtual;
    procedure SetWriteBufferLimits(High: Int64 = -1; Low: Int64 = -1);
      virtual;
    procedure SendTo(const Data: RawByteString); overload;
    procedure SendTo(const Data: RawByteString; const Addr: TSockAddress);
      overload;
    function GetSocket: TPySocket; virtual;
    function GetSockName: TSockAddress; virtual;
    function GetPeerName: TSockAddress; virtual;
    function GetPipe: Integer; virtual;
    function GetSslContext: TSSLContext; virtual;
    function GetSslObject: TSSLObject; virtual;
  end;

  IAsyncServer = interface
    function Repr: string;
    function IsServing: Boolean;
    function SocketCount: Integer;
    { belongs to the server }
    function GetSocket(I: Integer): TPySocket;
    procedure Close;
    { these three await }
    procedure StartServing;
    procedure ServeForever;
    procedure WaitClosed;
    property Sockets[I: Integer]: TPySocket read GetSocket;
  end;

  { ---- keyword arguments ---- }

  TAsyncTri = (atDefault, atFalse, atTrue);

  TAsyncNetOptions = record
    { True is ssl=True; Ssl also without it }
    UseSsl: Boolean;
    Ssl: TSSLContext;
    { '' for None, unless HasServerHostname }
    ServerHostname: string;
    HasServerHostname: Boolean;
    SslHandshakeTimeout, SslShutdownTimeout: Double;
    Family, Proto, Flags: Integer;
    { AI_PASSIVE is the default of servers }
    HasFlags: Boolean;
    Sock: TPySocket;
    { connections }
    LocalHost: string;
    LocalPort: Integer;
    HappyEyeballsDelay: Double;
    Interleave: Integer;       { 0 for None }
    AllErrors: Boolean;
    { servers }
    Backlog: Integer;
    ReuseAddress, ReusePort: TAsyncTri;
    NoStartServing: Boolean;
    { datagram endpoints }
    AllowBroadcast: Boolean;
    { streams }
    Limit: Integer;
  end;

  TAsyncProcOptions = record
    Stdin, Stdout, Stderr: Integer;
    Cwd: string;
    { NAME=value, the whole environment, with UseEnv }
    Env: TStringArray;
    UseEnv: Boolean;
    StartNewSession: Boolean;
    Limit: Integer;
  end;

  TSocketArray = array of TPySocket;

  TAsyncNetLoop = class(TAsyncLoop)
  private
    FTransports: TFPList;
    function FdTransport(Fd: Integer): TAsyncTransport;
    function StartLogged(const Protocol: IAsyncProtocol;
      const List: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions;
      const Text, Name: string): IAsyncProcessTransport;
    function StartProcess(const Protocol: IAsyncProtocol;
      const List: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions;
      const Name: string): IAsyncProcessTransport;
    procedure CheckSock(Sock: TPySocket);
    procedure DoSockConnect(Sock: TPySocket; const Addr: TSockAddress);
      virtual;
    procedure WaitWritable(Fd: Integer);
    function SendfileNative(Sock: TPySocket; AFile: TBinaryIOBase;
      Offset, Count: Int64): Int64; virtual;
    function SendfileSockFallback(Sock: TPySocket; AFile: TBinaryIOBase;
      Offset, Count: Int64): Int64;
    function SendfileFallback(const Transport: IAsyncTransport;
      AFile: TBinaryIOBase; Offset, Count: Int64): Int64;
    function EnsureResolved(const Host, Service: string; Family, Kind, Proto,
      Flags: Integer; FlowInfo: LongWord = 0; ScopeId: LongWord = 0):
      TAddrInfoArray;
    procedure MakeConnection(var Sock: TPySocket;
      const Factory: IAsyncFactory; const Opt: TAsyncNetOptions;
      UseSsl, ServerSide: Boolean; const ServerHostname: string;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
    function OpenConnection(const Host, Service: string;
      const Opt: TAsyncNetOptions): TPySocket;
  protected
    procedure CheckFd(Fd: Integer); override;
    { the transports and the listening; the proactor loop gives its
      own. Server is nil or the server of the connection }
    function MakeSocketTransport(Sock: TPySocket;
      const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      const PeerName: TSockAddress; Server: TObject): IAsyncTransport;
      virtual;
    function MakeDatagramTransport(Sock: TPySocket;
      const Protocol: IAsyncProtocol; const Address: TSockAddress;
      const Waiter: IAsyncFuture): IAsyncTransport; virtual;
    function MakePipeTransport(Fd: Integer; Reading: Boolean;
      const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture):
      IAsyncTransport; virtual;
    procedure StartListening(Server: TObject; Sock: TPySocket); virtual;
    procedure StopListening(Sock: TPySocket); virtual;
    { _sendfile_native }
    function SendfileTransport(const Transport: IAsyncTransport;
      AFile: TBinaryIOBase; Offset, Count: Int64): Int64; virtual;
    { the transport of a child process; the proactor loop gives its own }
    function MakeProcessTransport(const Protocol: IAsyncProtocol;
      const List: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture;
      const Name: string): IAsyncProcessTransport; virtual;
  public
    constructor Create; override;
    destructor Destroy; override;

    { ---- names; in a thread ---- }
    function GetAddrInfo(const Host, Service: string; Family: Integer = 0;
      Kind: Integer = 0; Proto: Integer = 0; Flags: Integer = 0):
      TAddrInfoArray;
    procedure GetNameInfo(const Addr: TSockAddress; Flags: Integer;
      out Host, Service: string);

    { ---- sockets that do not block ---- }
    function SockRecv(Sock: TPySocket; N: SizeInt): RawByteString;
      virtual;
    function SockRecvInto(Sock: TPySocket; Buf: PByte; Count: SizeInt):
      SizeInt; virtual;
    function SockRecvFrom(Sock: TPySocket; N: SizeInt;
      out Addr: TSockAddress): RawByteString; virtual;
    function SockRecvFromInto(Sock: TPySocket; Buf: PByte; Count: SizeInt;
      out Addr: TSockAddress): SizeInt; virtual;
    procedure SockSendAll(Sock: TPySocket; const Data: RawByteString);
      virtual;
    function SockSendTo(Sock: TPySocket; const Data: RawByteString;
      const Addr: TSockAddress): SizeInt; virtual;
    procedure SockConnect(Sock: TPySocket; const Addr: TSockAddress);
      virtual;
    { the new socket belongs to the caller }
    function SockAccept(Sock: TPySocket; out Addr: TSockAddress): TPySocket;
      virtual;
    { Count -1 for None }
    function SockSendFile(Sock: TPySocket; AFile: TBinaryIOBase;
      Offset: Int64 = 0; Count: Int64 = -1; Fallback: Boolean = True): Int64;

    { ---- connections and servers ---- }
    procedure CreateConnection(const Factory: IAsyncFactory;
      const Host: string; Port: Integer; const Opt: TAsyncNetOptions;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
      overload;
    procedure CreateConnection(const Factory: IAsyncFactory;
      const Host, Service: string; const Opt: TAsyncNetOptions;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
      overload;
    function CreateServer(const Factory: IAsyncFactory; const Host: string;
      Port: Integer; const Opt: TAsyncNetOptions): IAsyncServer; overload;
    function CreateServer(const Factory: IAsyncFactory;
      const Hosts: array of string; Port: Integer;
      const Opt: TAsyncNetOptions): IAsyncServer; overload;
    procedure ConnectAcceptedSocket(const Factory: IAsyncFactory;
      Sock: TPySocket; const Opt: TAsyncNetOptions;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
    { the transport that takes the place of Transport }
    function StartTls(const Transport: IAsyncTransport;
      const Protocol: IAsyncProtocol; Context: TSSLContext;
      ServerSide: Boolean = False; const ServerHostname: string = '';
      HandshakeTimeout: Double = ASYNC_NONE;
      ShutdownTimeout: Double = ASYNC_NONE): IAsyncTransport;
    function SendFile(const Transport: IAsyncTransport;
      AFile: TBinaryIOBase; Offset: Int64 = 0; Count: Int64 = -1;
      Fallback: Boolean = True): Int64;
    { NoAddr for None }
    procedure CreateDatagramEndpoint(const Factory: IAsyncFactory;
      const Local, Remote: TSockAddress; const Opt: TAsyncNetOptions;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);

    { ---- Unix sockets ---- }
    procedure CreateUnixConnection(const Factory: IAsyncFactory;
      const Path: RawByteString; const Opt: TAsyncNetOptions;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
    function CreateUnixServer(const Factory: IAsyncFactory;
      const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;

    { ---- pipes and processes ---- }
    procedure ConnectReadPipe(const Factory: IAsyncFactory; Fd: Integer;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
    procedure ConnectWritePipe(const Factory: IAsyncFactory; Fd: Integer;
      out Transport: IAsyncTransport; out Protocol: IAsyncProtocol);
    procedure SubprocessExec(const Factory: IAsyncFactory;
      const Args: array of string; const Opt: TAsyncProcOptions;
      out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
      virtual;
    procedure SubprocessShell(const Factory: IAsyncFactory;
      const Cmd: string; const Opt: TAsyncProcOptions;
      out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
      virtual;
  end;

  {$IFDEF WINDOWS}
  { ---- the proactor loop of Windows ---- }

  { a server of pipes }
  IAsyncPipeServer = interface
    ['{6B0C2C1E-5D0B-4B53-9B35-1B5C5E4B8A03}']
    procedure Close;
  end;

  { a listening socket and the future of its running accept }
  TAcceptFuture = record
    Fd: Integer;
    Fut: IAsyncFuture;
  end;
  TAcceptFutureArray = array of TAcceptFuture;

  { ProactorEventLoop with BaseProactorEventLoop }
  TAsyncProactorLoop = class(TAsyncNetLoop)
  private
    FProactor: TObject;
    FSelfReadingFuture: IAsyncFuture;
    FSelfReadOp: TObject;
    FSelfReadKeep: IInterface;
    FAcceptFutures: TAcceptFutureArray;
    procedure LoopSelfReading(const Fut: IAsyncFuture);
    procedure CloseSelfPipe;
    procedure StopAcceptFutures;
    function SendfileNative(Sock: TPySocket; AFile: TBinaryIOBase;
      Offset, Count: Int64): Int64; override;
  protected
    function ClassText: string; override;
    procedure MakeSelector; override;
    procedure WatchSelf; override;
    function SelectEvents(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; override;
    function SetEvents(Fd, Event: Integer; const Fn: IAsyncCallable):
      IAsyncHandle; override;
    function MakeSocketTransport(Sock: TPySocket;
      const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture;
      const PeerName: TSockAddress; Server: TObject): IAsyncTransport;
      override;
    function MakeDatagramTransport(Sock: TPySocket;
      const Protocol: IAsyncProtocol; const Address: TSockAddress;
      const Waiter: IAsyncFuture): IAsyncTransport; override;
    function MakePipeTransport(Fd: Integer; Reading: Boolean;
      const Protocol: IAsyncProtocol; const Waiter: IAsyncFuture):
      IAsyncTransport; override;
    procedure StartListening(Server: TObject; Sock: TPySocket); override;
    procedure StopListening(Sock: TPySocket); override;
    function SendfileTransport(const Transport: IAsyncTransport;
      AFile: TBinaryIOBase; Offset, Count: Int64): Int64; override;
    function MakeProcessTransport(const Protocol: IAsyncProtocol;
      const List: TStringArray; Shell: Boolean;
      const Opt: TAsyncProcOptions; const Waiter: IAsyncFuture;
      const Name: string): IAsyncProcessTransport; override;
  public
    constructor Create; override;
    destructor Destroy; override;
    procedure RunForever; override;
    procedure Close; override;
    function AddReader(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
      override;
    function RemoveReader(Fd: Integer): Boolean; override;
    function AddWriter(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
      override;
    function RemoveWriter(Fd: Integer): Boolean; override;
    function SockRecv(Sock: TPySocket; N: SizeInt): RawByteString;
      override;
    function SockRecvInto(Sock: TPySocket; Buf: PByte; Count: SizeInt):
      SizeInt; override;
    function SockRecvFrom(Sock: TPySocket; N: SizeInt;
      out Addr: TSockAddress): RawByteString; override;
    function SockRecvFromInto(Sock: TPySocket; Buf: PByte; Count: SizeInt;
      out Addr: TSockAddress): SizeInt; override;
    procedure SockSendAll(Sock: TPySocket; const Data: RawByteString);
      override;
    function SockSendTo(Sock: TPySocket; const Data: RawByteString;
      const Addr: TSockAddress): SizeInt; override;
    procedure SockConnect(Sock: TPySocket; const Addr: TSockAddress);
      override;
    function SockAccept(Sock: TPySocket; out Addr: TSockAddress): TPySocket;
      override;
    { pipes }
    function StartServingPipe(const Factory: IAsyncFactory;
      const Address: string): IAsyncPipeServer;
    procedure CreatePipeConnection(const Factory: IAsyncFactory;
      const Address: string; out Transport: IAsyncTransport;
      out Protocol: IAsyncProtocol);
    { processes }
    procedure SubprocessExec(const Factory: IAsyncFactory;
      const Args: array of string; const Opt: TAsyncProcOptions;
      out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
      override;
    procedure SubprocessShell(const Factory: IAsyncFactory;
      const Cmd: string; const Opt: TAsyncProcOptions;
      out Transport: IAsyncProcessTransport; out Protocol: IAsyncProtocol);
      override;
  end;
  {$ENDIF}

  { ---- streams ---- }

  IAsyncStreamReader = interface
    function Repr: string;
    { nil for None }
    function GetExc: IAsyncExc;
    procedure SetExc(const Exc: IAsyncExc);
    procedure SetTransport(const Transport: IAsyncTransport);
    procedure FeedData(const Data: RawByteString);
    procedure FeedEof;
    function AtEof: Boolean;
    { these await }
    function Read(N: Int64 = -1): RawByteString;
    function ReadLine: RawByteString;
    function ReadExactly(N: Int64): RawByteString;
    function ReadUntil(const Separator: RawByteString = #10): RawByteString;
    { async for; False at the end }
    function Next(out Line: RawByteString): Boolean;
  end;

  IAsyncStreamWriter = interface
    function Repr: string;
    function GetTransport: IAsyncTransport;
    procedure Write(const Data: RawByteString);
    procedure WriteLines(const Data: array of RawByteString);
    procedure WriteEof;
    function CanWriteEof: Boolean;
    procedure Close;
    function IsClosing: Boolean;
    { these await }
    procedure WaitClosed;
    procedure Drain;
    procedure StartTls(Context: TSSLContext;
      const ServerHostname: string = '';
      HandshakeTimeout: Double = ASYNC_NONE;
      ShutdownTimeout: Double = ASYNC_NONE);
    property Transport: IAsyncTransport read GetTransport;
  end;

  { client_connected_cb, which may await }
  TAsyncClientConnected = procedure(const Reader: IAsyncStreamReader;
    const Writer: IAsyncStreamWriter) of object;
  TAsyncClientConnectedNested = procedure(const Reader: IAsyncStreamReader;
    const Writer: IAsyncStreamWriter) is nested;

  { ---- processes ---- }

  IAsyncProcess = interface
    function Repr: string;
    function GetStdin: IAsyncStreamWriter;
    function GetStdout: IAsyncStreamReader;
    function GetStderr: IAsyncStreamReader;
    function Pid: Integer;
    { False for None }
    function GetReturnCode(out Code: Integer): Boolean;
    function Wait: Integer;
    procedure SendSignal(Signum: Integer);
    procedure Terminate;
    procedure Kill;
    procedure Communicate(const Input: RawByteString; HasInput: Boolean;
      out StdoutData, StderrData: RawByteString);
    property Stdin: IAsyncStreamWriter read GetStdin;
    property Stdout: IAsyncStreamReader read GetStdout;
    property Stderr: IAsyncStreamReader read GetStderr;
  end;

  {$IFDEF UNIX}
  { ---- watchers of child processes ---- }

  TAsyncChildCallback = procedure(Pid, ReturnCode: Integer) of object;

  { AbstractChildWatcher. Without one of these a loop watches its children
    itself, as PidfdChildWatcher does. }
  TAsyncChildWatcher = class
  public
    { calls Callback when the child has ended. Keep lives as long. }
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); virtual; abstract;
    { False when there was none }
    function RemoveChildHandler(Pid: Integer): Boolean; virtual; abstract;
    { nil detaches it }
    procedure AttachLoop(Loop: TAsyncLoop); virtual; abstract;
    procedure Close; virtual; abstract;
    function IsActive: Boolean; virtual; abstract;
    { "with watcher", around the start of a process }
    procedure Enter; virtual;
    procedure Leave; virtual;
  end;

  { a descriptor for each child; Linux 5.3 and later }
  TAsyncPidfdChildWatcher = class(TAsyncChildWatcher)
  public
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); override;
    function RemoveChildHandler(Pid: Integer): Boolean; override;
    procedure AttachLoop(Loop: TAsyncLoop); override;
    procedure Close; override;
    function IsActive: Boolean; override;
  end;

  { a thread for each child }
  TAsyncThreadedChildWatcher = class(TAsyncChildWatcher)
  private
    FCounter: Integer;
    FThreads: IInterface;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); override;
    function RemoveChildHandler(Pid: Integer): Boolean; override;
    procedure AttachLoop(Loop: TAsyncLoop); override;
    procedure Close; override;
    function IsActive: Boolean; override;
  end;

  TAsyncChildEntry = record
    Pid: Integer;
    Callback: TAsyncChildCallback;
    Keep: IInterface;
    Ref: IAsyncLoopRef;
  end;

  { the three below hear of an end by the signal SIGCHLD }
  TAsyncSignalChildWatcher = class(TAsyncChildWatcher)
  private
    FEntries: array of TAsyncChildEntry;
    function Find(Pid: Integer): Integer;
    procedure Put(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface; const Ref: IAsyncLoopRef);
    function Take(Pid: Integer; out Entry: TAsyncChildEntry): Boolean;
    procedure WaitAll; virtual; abstract;
  public
    function RemoveChildHandler(Pid: Integer): Boolean; override;
  end;

  { BaseChildWatcher: the loop it is attached to gets the signal }
  TAsyncBaseChildWatcher = class(TAsyncSignalChildWatcher)
  private
    FLoop: TAsyncLoop;
    procedure ChildSignal;
  public
    destructor Destroy; override;
    procedure AttachLoop(Loop: TAsyncLoop); override;
    procedure Close; override;
    function IsActive: Boolean; override;
  end;

  { asks for each child that it knows }
  TAsyncSafeChildWatcher = class(TAsyncBaseChildWatcher)
  private
    procedure WaitAll; override;
    procedure WaitFor(Expected: Integer);
  public
    constructor Create;
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); override;
  end;

  { takes the end of any child, also of those that others have started }
  TAsyncFastChildWatcher = class(TAsyncBaseChildWatcher)
  private
    FForks: Integer;
    FZombies: array of array[0..1] of Integer;
    procedure WaitAll; override;
  public
    constructor Create;
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); override;
    procedure Close; override;
    procedure Enter; override;
    procedure Leave; override;
  end;

  { for loops in several threads. The main thread has to run a loop, or to
    call SignalCheckSignals. }
  TAsyncMultiLoopChildWatcher = class(TAsyncSignalChildWatcher)
  private
    FSaved: TSignalDisposition;
    FAttached: Boolean;
    procedure WaitAll; override;
    procedure WaitFor(Expected: Integer);
    procedure ChildSignal(Signum: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddChildHandler(Pid: Integer; Callback: TAsyncChildCallback;
      const Keep: IInterface = nil); override;
    procedure AttachLoop(Loop: TAsyncLoop); override;
    procedure Close; override;
    function IsActive: Boolean; override;
  end;

{ of the policy; the first call makes one of the two that Python prefers }
function AsyncGetChildWatcher: TAsyncChildWatcher;
{ closes the one before. The program frees what it gives here, after another
  call with nil. }
procedure AsyncSetChildWatcher(Watcher: TAsyncChildWatcher);
function AsyncCanUsePidfd: Boolean;
  {$ENDIF}

  {$IFDEF WINDOWS}
{ two pipe handles, as windows_utils.pipe }
procedure AsyncWinPipe(out ReadEnd, WriteEnd: Integer; OverlappedRead,
  OverlappedWrite, Duplex: Boolean);
  {$ENDIF}

{ Repr of TransportSocket }
function AsyncSocketRepr(Sock: TPySocket): string;

function AsyncFactory(AClass: TAsyncProtocolClass): IAsyncFactory; overload;
function AsyncFactory(Fn: TAsyncFactoryMethod): IAsyncFactory; overload;
function AsyncFactory(Fn: TAsyncFactoryNested): IAsyncFactory; overload;

function AsyncOptions: TAsyncNetOptions;
{ with pipes, the default of the loop's methods }
function AsyncProcOptions: TAsyncProcOptions; overload;
function AsyncProcOptions(Stdin, Stdout, Stderr: Integer):
  TAsyncProcOptions; overload;
{ the running loop as a TAsyncNetLoop }
function AsyncNetLoop: TAsyncNetLoop;

function AsyncStreamReader(Limit: Integer = ASYNC_DEFAULT_LIMIT;
  Loop: TAsyncLoop = nil): IAsyncStreamReader;
{ StreamReaderProtocol, for a writer of its own }
function AsyncStreamProtocol(const Reader: IAsyncStreamReader;
  Loop: TAsyncLoop = nil): IAsyncProtocol;
{ Protocol from AsyncStreamProtocol; Reader nil for None }
function AsyncStreamWriter(const Transport: IAsyncTransport;
  const Protocol: IAsyncProtocol; const Reader: IAsyncStreamReader;
  Loop: TAsyncLoop): IAsyncStreamWriter;

procedure AsyncOpenConnection(const Host: string; Port: Integer;
  out Reader: IAsyncStreamReader; out Writer: IAsyncStreamWriter);
procedure AsyncOpenConnection(const Host: string; Port: Integer;
  const Opt: TAsyncNetOptions; out Reader: IAsyncStreamReader;
  out Writer: IAsyncStreamWriter);
function AsyncStartServer(Fn: TAsyncClientConnected; const Host: string;
  Port: Integer): IAsyncServer; overload;
function AsyncStartServer(Fn: TAsyncClientConnected; const Host: string;
  Port: Integer; const Opt: TAsyncNetOptions): IAsyncServer; overload;
function AsyncStartServer(Fn: TAsyncClientConnectedNested;
  const Host: string; Port: Integer): IAsyncServer; overload;
function AsyncStartServer(Fn: TAsyncClientConnectedNested;
  const Host: string; Port: Integer; const Opt: TAsyncNetOptions):
  IAsyncServer; overload;
procedure AsyncOpenUnixConnection(const Path: RawByteString;
  const Opt: TAsyncNetOptions; out Reader: IAsyncStreamReader;
  out Writer: IAsyncStreamWriter);
function AsyncStartUnixServer(Fn: TAsyncClientConnected;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
  overload;
function AsyncStartUnixServer(Fn: TAsyncClientConnectedNested;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
  overload;

function AsyncCreateSubprocessExec(const Args: array of string;
  const Opt: TAsyncProcOptions): IAsyncProcess;
function AsyncCreateSubprocessShell(const Cmd: string;
  const Opt: TAsyncProcOptions): IAsyncProcess;

implementation

uses
  {$IFDEF UNIX}BaseUnix, {$ENDIF}{$IFDEF LINUX}Syscall, {$ENDIF}
  StringX, ReprLib, Logging, Warnings, FormatX, Tempfile
  {$IFDEF WINDOWS}, Overlapped, Subprocess{$ENDIF};

{$I net_base.inc}
{$I net_selector.inc}
{$I net_ssl.inc}
{$I net_sock.inc}
{$I net_proactor.inc}
{$I net_connect.inc}
{$I net_proactor_pipes.inc}
{$I net_streams.inc}
{$I net_watchers.inc}
{$I net_process.inc}
{$I net_proactor_process.inc}

initialization
  { loading this unit is enough: every new loop knows connections; on
    Windows the proactor loop is the default, as in Python }
  {$IFDEF WINDOWS}
  AsyncLoopClass := TAsyncProactorLoop;
  {$ELSE}
  AsyncLoopClass := TAsyncNetLoop;
  {$ENDIF}
  {$IFDEF UNIX}
  InitCriticalSection(WatcherLock);
  AsyncAttachWatcher := @AttachWatcher;

finalization
  MadeWatcher.Free;
  DoneCriticalSection(WatcherLock);
  {$ENDIF}
end.
