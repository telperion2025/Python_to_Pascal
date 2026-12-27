unit SocketX;

{ SocketX - Free Pascal port of Python's socket module.

  Translated from CPython 3.12 Lib/socket.py and Modules/socketmodule.c:
  the socket object with its timeout machinery (sock_call_ex with a
  monotonic deadline, connect() finished through SO_ERROR), TCP, UDP,
  IPv4, IPv6 and Unix-domain addresses, getaddrinfo and the other name
  services, makefile() over PyIO, sendfile(), sendmsg/recvmsg with
  ancillary data, create_connection, create_server, socketpair, and the
  Windows variants (select, WSA errors, share(), ioctl()).

  Adaptations:
  - An address is a TSockAddress record: InetAddr(host, port),
    Inet6Addr(host, port, flowinfo, scopeid) or UnixAddr(path). An
    address of the wrong shape for the socket's family raises the
    TypeError CPython raises. AddrRepr is repr() of the Python value.
  - None as a timeout is TimeoutNone; the "not given" default of
    create_connection is TimeoutDefault.
  - bytes are TByteArray; the ...Str methods take or give the same bytes
    as an AnsiString. RecvBuf and SendBuf are the primitives everything
    else goes through, virtual so that a TLS socket can override them.
  - A stream from MakeFile keeps a Python socket alive. Here, Close may
    be called while streams are open (the descriptor closes with the last
    of them, as in Python), and Release frees the object once the last
    stream closes. Freeing it earlier closes the descriptor; the streams
    then raise ValueError.
  - Descriptors are Integer on every platform (a Win64 SOCKET has 32
    significant bits). Exceptions are PyErrors classes plus EPyGaiError
    and EPyHError.
  - TStreamSocket, which Python does not have, is a socket over a TStream.
  - An address in an audit event is the text of AddrRepr, or the path of a
    Unix socket.
  - The ResourceWarning of an unclosed socket is not there. CPython ignores
    SIGPIPE for the process; this unit suppresses it for its own calls
    instead.

  Not ported: address families other than AF_INET, AF_INET6 and AF_UNIX
  (netlink, packet, CAN, Bluetooth, vsock, ALG, TIPC, Hyper-V); the
  ExceptionGroup of create_connection(all_errors=True), whose errors
  come as one text; Unix systems other than Linux.

  On Linux, Shutdown from another thread ends a blocking call, as in
  Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO;

const
{$IFDEF WINDOWS}
  AF_UNSPEC = 0;
  AF_INET = 2;
  AF_INET6 = 23;
  SOCK_STREAM = 1;
  SOCK_DGRAM = 2;
  SOCK_RAW = 3;
  SOCK_RDM = 4;
  SOCK_SEQPACKET = 5;
  SOL_SOCKET = 65535;
  SOL_IP = 0;
  SOL_TCP = 6;
  SOL_UDP = 17;
  SO_DEBUG = 1;
  SO_ACCEPTCONN = 2;
  SO_REUSEADDR = 4;
  SO_KEEPALIVE = 8;
  SO_DONTROUTE = 16;
  SO_BROADCAST = 32;
  SO_USELOOPBACK = 64;
  SO_LINGER = 128;
  SO_OOBINLINE = 256;
  SO_EXCLUSIVEADDRUSE = -5;
  SO_SNDBUF = 4097;
  SO_RCVBUF = 4098;
  SO_SNDLOWAT = 4099;
  SO_RCVLOWAT = 4100;
  SO_SNDTIMEO = 4101;
  SO_RCVTIMEO = 4102;
  SO_ERROR = 4103;
  SO_TYPE = 4104;
  SOMAXCONN = 2147483647;
  MSG_OOB = 1;
  MSG_PEEK = 2;
  MSG_DONTROUTE = 4;
  MSG_WAITALL = 8;
  MSG_TRUNC = 256;
  MSG_CTRUNC = 512;
  MSG_BCAST = 1024;
  MSG_MCAST = 2048;
  MSG_ERRQUEUE = 4096;
  IPPROTO_IP = 0;
  IPPROTO_HOPOPTS = 0;
  IPPROTO_ICMP = 1;
  IPPROTO_IGMP = 2;
  IPPROTO_GGP = 3;
  IPPROTO_IPV4 = 4;
  IPPROTO_TCP = 6;
  IPPROTO_EGP = 8;
  IPPROTO_PUP = 12;
  IPPROTO_UDP = 17;
  IPPROTO_IDP = 22;
  IPPROTO_IPV6 = 41;
  IPPROTO_ROUTING = 43;
  IPPROTO_FRAGMENT = 44;
  IPPROTO_ESP = 50;
  IPPROTO_AH = 51;
  IPPROTO_ICMPV6 = 58;
  IPPROTO_NONE = 59;
  IPPROTO_DSTOPTS = 60;
  IPPROTO_ND = 77;
  IPPROTO_PIM = 103;
  IPPROTO_PGM = 113;
  IPPROTO_L2TP = 115;
  IPPROTO_SCTP = 132;
  IPPROTO_RAW = 255;
  IPPORT_RESERVED = 1024;
  IPPORT_USERRESERVED = 5000;
  IP_OPTIONS = 1;
  IP_HDRINCL = 2;
  IP_TOS = 3;
  IP_TTL = 4;
  IP_MULTICAST_IF = 9;
  IP_MULTICAST_TTL = 10;
  IP_MULTICAST_LOOP = 11;
  IP_ADD_MEMBERSHIP = 12;
  IP_DROP_MEMBERSHIP = 13;
  IP_ADD_SOURCE_MEMBERSHIP = 15;
  IP_DROP_SOURCE_MEMBERSHIP = 16;
  IP_BLOCK_SOURCE = 17;
  IP_UNBLOCK_SOURCE = 18;
  IP_PKTINFO = 19;
  IP_RECVDSTADDR = 25;
  IP_RECVTOS = 40;
  IPV6_HOPOPTS = 1;
  IPV6_UNICAST_HOPS = 4;
  IPV6_MULTICAST_IF = 9;
  IPV6_MULTICAST_HOPS = 10;
  IPV6_MULTICAST_LOOP = 11;
  IPV6_JOIN_GROUP = 12;
  IPV6_LEAVE_GROUP = 13;
  IPV6_DONTFRAG = 14;
  IPV6_PKTINFO = 19;
  IPV6_HOPLIMIT = 21;
  IPV6_CHECKSUM = 26;
  IPV6_V6ONLY = 27;
  IPV6_RTHDR = 32;
  IPV6_RECVRTHDR = 38;
  IPV6_TCLASS = 39;
  IPV6_RECVTCLASS = 40;
  TCP_NODELAY = 1;
  TCP_KEEPIDLE = 3;
  TCP_MAXSEG = 4;
  TCP_FASTOPEN = 15;
  TCP_KEEPCNT = 16;
  TCP_KEEPINTVL = 17;
  EAI_AGAIN = 11002;
  EAI_BADFLAGS = 10022;
  EAI_FAIL = 11003;
  EAI_FAMILY = 10047;
  EAI_MEMORY = 8;
  EAI_NODATA = 11001;
  EAI_NONAME = 11001;
  EAI_SERVICE = 10109;
  EAI_SOCKTYPE = 10044;
  AI_PASSIVE = 1;
  AI_CANONNAME = 2;
  AI_NUMERICHOST = 4;
  AI_NUMERICSERV = 8;
  AI_ALL = 256;
  AI_ADDRCONFIG = 1024;
  AI_V4MAPPED = 2048;
  NI_NOFQDN = 1;
  NI_NUMERICHOST = 2;
  NI_NAMEREQD = 4;
  NI_NUMERICSERV = 8;
  NI_DGRAM = 16;
  SIO_RCVALL = 2550136833;
  SIO_KEEPALIVE_VALS = 2550136836;
  SIO_LOOPBACK_FAST_PATH = 2550136848;
  RCVALL_OFF = 0;
  RCVALL_ON = 1;
  RCVALL_SOCKETLEVELONLY = 2;
{$ELSE}
  AF_UNSPEC = 0;
  AF_INET = 2;
  AF_INET6 = 10;
  AF_UNIX = 1;
  AF_NETLINK = 16;
  AF_PACKET = 17;
  SOCK_STREAM = 1;
  SOCK_DGRAM = 2;
  SOCK_RAW = 3;
  SOCK_RDM = 4;
  SOCK_SEQPACKET = 5;
  SOCK_NONBLOCK = 2048;
  SOCK_CLOEXEC = 524288;
  SOL_SOCKET = 1;
  SOL_IP = 0;
  SOL_TCP = 6;
  SOL_UDP = 17;
  SO_DEBUG = 1;
  SO_REUSEADDR = 2;
  SO_TYPE = 3;
  SO_ERROR = 4;
  SO_DONTROUTE = 5;
  SO_BROADCAST = 6;
  SO_SNDBUF = 7;
  SO_RCVBUF = 8;
  SO_KEEPALIVE = 9;
  SO_OOBINLINE = 10;
  SO_PRIORITY = 12;
  SO_LINGER = 13;
  SO_REUSEPORT = 15;
  SO_PASSCRED = 16;
  SO_PEERCRED = 17;
  SO_RCVLOWAT = 18;
  SO_SNDLOWAT = 19;
  SO_RCVTIMEO = 20;
  SO_SNDTIMEO = 21;
  SO_BINDTODEVICE = 25;
  SO_ACCEPTCONN = 30;
  SO_PEERSEC = 31;
  SO_PASSSEC = 34;
  SO_MARK = 36;
  SO_PROTOCOL = 38;
  SO_DOMAIN = 39;
  SO_INCOMING_CPU = 49;
  SOMAXCONN = 4096;
  SCM_RIGHTS = 1;
  SCM_CREDENTIALS = 2;
  MSG_OOB = 1;
  MSG_PEEK = 2;
  MSG_DONTROUTE = 4;
  MSG_CTRUNC = 8;
  MSG_TRUNC = 32;
  MSG_DONTWAIT = 64;
  MSG_EOR = 128;
  MSG_WAITALL = 256;
  MSG_CONFIRM = 2048;
  MSG_ERRQUEUE = 8192;
  MSG_NOSIGNAL = 16384;
  MSG_MORE = 32768;
  MSG_FASTOPEN = 536870912;
  MSG_CMSG_CLOEXEC = 1073741824;
  IPPROTO_IP = 0;
  IPPROTO_HOPOPTS = 0;
  IPPROTO_ICMP = 1;
  IPPROTO_IGMP = 2;
  IPPROTO_IPIP = 4;
  IPPROTO_TCP = 6;
  IPPROTO_EGP = 8;
  IPPROTO_PUP = 12;
  IPPROTO_UDP = 17;
  IPPROTO_IDP = 22;
  IPPROTO_TP = 29;
  IPPROTO_IPV6 = 41;
  IPPROTO_ROUTING = 43;
  IPPROTO_FRAGMENT = 44;
  IPPROTO_RSVP = 46;
  IPPROTO_GRE = 47;
  IPPROTO_ESP = 50;
  IPPROTO_AH = 51;
  IPPROTO_ICMPV6 = 58;
  IPPROTO_NONE = 59;
  IPPROTO_DSTOPTS = 60;
  IPPROTO_PIM = 103;
  IPPROTO_SCTP = 132;
  IPPROTO_UDPLITE = 136;
  IPPROTO_RAW = 255;
  IPPROTO_MPTCP = 262;
  IPPORT_RESERVED = 1024;
  IPPORT_USERRESERVED = 5000;
  IP_TOS = 1;
  IP_TTL = 2;
  IP_HDRINCL = 3;
  IP_OPTIONS = 4;
  IP_RECVOPTS = 6;
  IP_RETOPTS = 7;
  IP_RECVRETOPTS = 7;
  IP_PKTINFO = 8;
  IP_RECVTOS = 13;
  IP_TRANSPARENT = 19;
  IP_BIND_ADDRESS_NO_PORT = 24;
  IP_MULTICAST_IF = 32;
  IP_MULTICAST_TTL = 33;
  IP_MULTICAST_LOOP = 34;
  IP_ADD_MEMBERSHIP = 35;
  IP_DROP_MEMBERSHIP = 36;
  IP_UNBLOCK_SOURCE = 37;
  IP_BLOCK_SOURCE = 38;
  IP_ADD_SOURCE_MEMBERSHIP = 39;
  IP_DROP_SOURCE_MEMBERSHIP = 40;
  IPV6_CHECKSUM = 7;
  IPV6_NEXTHOP = 9;
  IPV6_UNICAST_HOPS = 16;
  IPV6_MULTICAST_IF = 17;
  IPV6_MULTICAST_HOPS = 18;
  IPV6_MULTICAST_LOOP = 19;
  IPV6_JOIN_GROUP = 20;
  IPV6_LEAVE_GROUP = 21;
  IPV6_V6ONLY = 26;
  IPV6_RECVPKTINFO = 49;
  IPV6_PKTINFO = 50;
  IPV6_RECVHOPLIMIT = 51;
  IPV6_HOPLIMIT = 52;
  IPV6_RECVHOPOPTS = 53;
  IPV6_HOPOPTS = 54;
  IPV6_RTHDRDSTOPTS = 55;
  IPV6_RECVRTHDR = 56;
  IPV6_RTHDR = 57;
  IPV6_RECVDSTOPTS = 58;
  IPV6_DSTOPTS = 59;
  IPV6_RECVPATHMTU = 60;
  IPV6_PATHMTU = 61;
  IPV6_DONTFRAG = 62;
  IPV6_RECVTCLASS = 66;
  IPV6_TCLASS = 67;
  TCP_NODELAY = 1;
  TCP_MAXSEG = 2;
  TCP_CORK = 3;
  TCP_KEEPIDLE = 4;
  TCP_KEEPINTVL = 5;
  TCP_KEEPCNT = 6;
  TCP_SYNCNT = 7;
  TCP_LINGER2 = 8;
  TCP_DEFER_ACCEPT = 9;
  TCP_WINDOW_CLAMP = 10;
  TCP_INFO = 11;
  TCP_QUICKACK = 12;
  TCP_CONGESTION = 13;
  TCP_USER_TIMEOUT = 18;
  TCP_FASTOPEN = 23;
  TCP_NOTSENT_LOWAT = 25;
  EAI_ADDRFAMILY = -9;
  EAI_AGAIN = -3;
  EAI_BADFLAGS = -1;
  EAI_FAIL = -4;
  EAI_FAMILY = -6;
  EAI_MEMORY = -10;
  EAI_NODATA = -5;
  EAI_NONAME = -2;
  EAI_OVERFLOW = -12;
  EAI_SERVICE = -8;
  EAI_SOCKTYPE = -7;
  EAI_SYSTEM = -11;
  AI_PASSIVE = 1;
  AI_CANONNAME = 2;
  AI_NUMERICHOST = 4;
  AI_V4MAPPED = 8;
  AI_ALL = 16;
  AI_ADDRCONFIG = 32;
  AI_NUMERICSERV = 1024;
  NI_NUMERICHOST = 1;
  NI_NUMERICSERV = 2;
  NI_NOFQDN = 4;
  NI_NAMEREQD = 8;
  NI_DGRAM = 16;
{$ENDIF}
  INADDR_ANY = LongWord(0);
  INADDR_BROADCAST = LongWord($FFFFFFFF);
  INADDR_LOOPBACK = LongWord($7F000001);
  INADDR_UNSPEC_GROUP = LongWord($E0000000);
  INADDR_ALLHOSTS_GROUP = LongWord($E0000001);
  INADDR_MAX_LOCAL_GROUP = LongWord($E00000FF);
  INADDR_NONE = LongWord($FFFFFFFF);
  NI_MAXHOST = 1025;
  NI_MAXSERV = 32;
  SHUT_RD = 0;
  SHUT_WR = 1;
  SHUT_RDWR = 2;
  { has_ipv6 }
  HAS_IPV6 = True;
  { timeouts: None, and "no argument given" }
  TimeoutNone = -4503599627370496.0;
  TimeoutDefault = -4503599627370495.0;
  { count=None of SendFile, backlog=None of Listen and CreateServer }
  CountNone = Low(Int64);
  BacklogDefault = Low(Integer);

type
  { socket.gaierror and socket.herror }
  EPyGaiError = class(EPyOSError)
    function PyName: string; override;
  end;
  EPyHError = class(EPyOSError)
    function PyName: string; override;
  end;

  TAddrShape = (asNone, asInet, asInet6, asUnix, asOther);

  { A Python address value. asInet is the pair (host, port), asInet6 the
    tuple of three or four; asOther is what makesockaddr gives for a
    family it does not know, (family, bytes). }
  TSockAddress = record
    Shape: TAddrShape;
    Host: string;
    Port: Integer;
    FlowInfo, ScopeId: LongWord;
    { the bytes of the path; one that starts with a zero byte is in
      Linux's abstract namespace }
    Path: RawByteString;
    Family: Integer;           { asOther }
  end;

  TAddrInfo = record
    Family, Kind, Proto: Integer;
    CanonName: string;
    Addr: TSockAddress;
  end;
  TAddrInfoArray = array of TAddrInfo;

  THostEnt = record
    Name: string;
    Aliases, Addresses: TStringArray;
  end;

  TIfName = record
    Index: LongWord;
    Name: string;
  end;
  TIfNameArray = array of TIfName;

  { one item of ancillary data: (cmsg_level, cmsg_type, cmsg_data) }
  TControlMessage = record
    Level, Kind: Integer;
    Data: TByteArray;
  end;
  TControlMessages = array of TControlMessage;

  { a writable buffer for RecvMsgInto }
  TSockBuffer = record
    Data: PByte;
    Count: SizeInt;
  end;

  TFdArray = array of Integer;

  TSocketIO = class;
  TSockCall = class;

  { socket.socket }
  TPySocket = class
  private
    FFd: Integer;
    FFamily, FKind, FProto: Integer;
    FTimeout: Int64;                { nanoseconds; negative for None }
    FIoRefs: Integer;
    FClosed: Boolean;
    FReleased: Boolean;
    FStreams: array of TSocketIO;
    procedure InitSock(AFamily, AKind, AProto, AFileno: Integer;
      HasFileno: Boolean);
    procedure InitObject(AFd, AFamily, AKind, AProto: Integer);
    procedure InternalSetBlocking(Block: Boolean);
    procedure CallEx(Writing: Boolean; Call: TSockCall;
      Connecting: Boolean; ATimeout: Int64);
    function CallErr(Writing: Boolean; Call: TSockCall; Connecting: Boolean;
      ATimeout: Int64): Integer;
    function DoCall(Writing: Boolean; Call: TSockCall; Connecting: Boolean;
      ATimeout: Int64; Raising: Boolean): Integer;
    function InternalConnect(const Addr: TSockAddress; Raising: Boolean):
      Integer;
    procedure NeedKnownFamily;
    procedure DecRefSocketIOs(Stream: TSocketIO);
    {$IFDEF LINUX}
    function DoRecvMsg(Iov: Pointer; IovCount: Integer; AncSize: SizeInt;
      Flags: Integer; out Anc: TControlMessages; out MsgFlags: Integer;
      out Addr: TSockAddress): SizeInt;
    function SendFileUseSendFile(AFile: TIOBase; Offset, Count: Int64;
      out Sent: Int64): Boolean;
    {$ENDIF}
    procedure CheckSendFileParams(AFile: TIOBase; Count: Int64);
  protected
    { _socket.socket.close, once no stream uses the socket }
    procedure RealClose; virtual;
    { the class name repr() shows }
    function PyClass: string; virtual;
    { waits for the socket: 1 when Interval (nanoseconds, negative for no
      limit) passed, -1 on an error, else 0 }
    function InternalSelect(Writing: Boolean; Interval: Int64;
      Connecting: Boolean): Integer;
    { _sendfile_use_send }
    function SendFileUseSend(AFile: TIOBase; Offset, Count: Int64): Int64;
    { the timeout in nanoseconds, negative for None }
    property TimeoutNs: Int64 read FTimeout;
  public
    { socket(family, type, proto); -1 picks the default }
    constructor Create(AFamily: Integer = -1; AKind: Integer = -1;
      AProto: Integer = -1);
    { socket(family, type, proto, fileno): takes over a descriptor,
      detecting what is -1 }
    constructor CreateFd(AFileno: Integer; AFamily: Integer = -1;
      AKind: Integer = -1; AProto: Integer = -1);
    destructor Destroy; override;
    { frees the object now, or when the last MakeFile stream closes }
    procedure Release;
    function Accept(out Addr: TSockAddress): TPySocket; virtual;
    function Accept: TPySocket;
    { _accept(): the descriptor of the new connection }
    function AcceptFd(out Addr: TSockAddress): Integer;
    procedure Bind(const Addr: TSockAddress);
    procedure Close;
    procedure Connect(const Addr: TSockAddress); virtual;
    function ConnectEx(const Addr: TSockAddress): Integer; virtual;
    function Detach: Integer; virtual;
    function Dup: TPySocket; virtual;
    function Fileno: Integer;
    function GetBlocking: Boolean;
    procedure SetBlocking(Block: Boolean);
    function GetTimeout: Double;
    procedure SetTimeout(const Seconds: Double);
    function GetInheritable: Boolean;
    procedure SetInheritable(Inheritable: Boolean);
    function GetPeerName: TSockAddress;
    function GetSockName: TSockAddress;
    function GetSockOpt(Level, OptName: Integer): Integer;
    function GetSockOptBytes(Level, OptName, BufLen: Integer): TByteArray;
    procedure SetSockOpt(Level, OptName, Value: Integer); overload;
    procedure SetSockOpt(Level, OptName: Integer; const Value: TByteArray);
      overload;
    { setsockopt(level, optname, None, optlen) }
    procedure SetSockOptNone(Level, OptName: Integer; OptLen: LongWord);
    procedure Listen(Backlog: Integer = BacklogDefault);
    procedure Shutdown(How: Integer); virtual;
    { recv(bufsize, flags) into memory; the primitive under Recv }
    function RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; virtual;
    function Recv(BufSize: SizeInt; Flags: Integer = 0): TByteArray;
    function RecvStr(BufSize: SizeInt; Flags: Integer = 0): RawByteString;
    { recv_into; NBytes 0 fills the whole buffer }
    function RecvInto(var Buffer: TByteArray; NBytes: SizeInt = 0;
      Flags: Integer = 0): SizeInt; virtual;
    function RecvFromBuf(Buf: PByte; Count: SizeInt; Flags: Integer;
      out Addr: TSockAddress): SizeInt; virtual;
    function RecvFrom(BufSize: SizeInt; out Addr: TSockAddress;
      Flags: Integer = 0): TByteArray;
    function RecvFromStr(BufSize: SizeInt; out Addr: TSockAddress;
      Flags: Integer = 0): RawByteString;
    function RecvFromInto(var Buffer: TByteArray; out Addr: TSockAddress;
      NBytes: SizeInt = 0; Flags: Integer = 0): SizeInt; virtual;
    { send(); the primitive under every write but sendmsg and sendto }
    function SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; virtual;
    function Send(const Data: TByteArray; Flags: Integer = 0): SizeInt;
    function SendStr(const Data: RawByteString; Flags: Integer = 0): SizeInt;
    procedure SendAllBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0);
      virtual;
    procedure SendAll(const Data: TByteArray; Flags: Integer = 0);
    procedure SendAllStr(const Data: RawByteString; Flags: Integer = 0);
    function SendToBuf(Buf: PByte; Count: SizeInt; const Addr: TSockAddress;
      Flags: Integer = 0): SizeInt; virtual;
    function SendTo(const Data: TByteArray; const Addr: TSockAddress;
      Flags: Integer = 0): SizeInt;
    function SendToStr(const Data: RawByteString; const Addr: TSockAddress;
      Flags: Integer = 0): SizeInt;
    {$IFDEF LINUX}
    function SendMsg(const Buffers: array of TByteArray;
      const AncData: array of TControlMessage; Flags: Integer;
      const Addr: TSockAddress): SizeInt; virtual;
    function SendMsg(const Buffers: array of TByteArray): SizeInt;
    function RecvMsg(BufSize, AncBufSize: SizeInt; Flags: Integer;
      out AncData: TControlMessages; out MsgFlags: Integer;
      out Addr: TSockAddress): TByteArray; virtual;
    function RecvMsgInto(const Buffers: array of TSockBuffer;
      AncBufSize: SizeInt; Flags: Integer; out AncData: TControlMessages;
      out MsgFlags: Integer; out Addr: TSockAddress): SizeInt; virtual;
    {$ENDIF}
    {$IFDEF WINDOWS}
    { ioctl(control, option) }
    procedure Ioctl(Control, Option: LongWord);
    procedure IoctlKeepAlive(OnOff, KeepAliveTime, KeepAliveInterval:
      LongWord);
    { share(process_id): the bytes FromShare takes in that process }
    function Share(ProcessId: LongWord): TByteArray;
    {$ENDIF}
    { makefile(mode, buffering, encoding=, errors=, newline=). The
      stream belongs to the caller. }
    function MakeFile(const Mode: string = 'r'; Buffering: Integer = -1;
      const Encoding: string = ''; const Errors: string = '';
      const Newline: string = NewlineNone): TIOBase;
    { makefile(mode + 'b') and makefile(mode) with their real types }
    function MakeBinary(const Mode: string = 'rb'; Buffering: Integer = -1):
      TBinaryIOBase;
    function MakeText(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''; const Newline: string = NewlineNone;
      Buffering: Integer = -1): TTextIOWrapper;
    { sendfile(file, offset, count) }
    function SendFile(AFile: TIOBase; Offset: Int64 = 0;
      Count: Int64 = CountNone): Int64; virtual;
    function Repr: string;
    property Family: Integer read FFamily;
    { the type attribute }
    property Kind: Integer read FKind;
    property Proto: Integer read FProto;
    { the _closed attribute: Close was called }
    property Closed: Boolean read FClosed;
  end;

  { FPC addition: a TStream in the place of a connected socket, for
    another transport or for a test. It owns the stream, has no
    descriptor and ignores the timeout. }
  TStreamSocket = class(TPySocket)
  private
    FStream: TStream;
    procedure NeedStream;
  protected
    procedure RealClose; override;
  public
    constructor Create(AStream: TStream);
    destructor Destroy; override;
    procedure Shutdown(How: Integer); override;
    function RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; override;
    function SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; override;
    procedure SendAllBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0);
      override;
    property Stream: TStream read FStream;
  end;

  { the raw stream under makefile() }
  TSocketIO = class(TRawIOBase)
  private
    FSock: TPySocket;
    FMode: string;
    FReading, FWriting, FTimeoutOccurred: Boolean;
    procedure SockGone;
  protected
    function TryName(out AName, ARepr: string): Boolean; override;
    function TryMode(out AMode: string): Boolean; override;
  public
    constructor Create(ASock: TPySocket; const AMode: string);
    destructor Destroy; override;
    function PyClass: string; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Seekable: Boolean; override;
    function Fileno: PtrInt; override;
    procedure Close; override;
  end;

  { one system call for sock_call_ex to run and repeat }
  TSockCall = class
  public
    ResultValue: PtrInt;
    { True when the call succeeded }
    function Run(Fd: Integer): Boolean; virtual; abstract;
  end;

{ address values }
function InetAddr(const Host: string; Port: Integer): TSockAddress;
function Inet6Addr(const Host: string; Port: Integer;
  FlowInfo: LongWord = 0; ScopeId: LongWord = 0): TSockAddress;
function UnixAddr(const Path: RawByteString): TSockAddress;
function NoAddr: TSockAddress;
function AddrRepr(const Addr: TSockAddress): string;
function SameAddr(const A, B: TSockAddress): Boolean;

{ time.monotonic_ns() }
function MonotonicNs: Int64;

{ module functions }
procedure SetDefaultTimeout(const Seconds: Double);
function GetDefaultTimeout: Double;
function GetHostName: string;
{$IFDEF LINUX}
procedure SetHostName(const Name: string);
{$ENDIF}
function GetHostByName(const Name: string): string;
function GetHostByNameEx(const Name: string): THostEnt;
function GetHostByAddr(const Name: string): THostEnt;
function GetFqdn(const Name: string = ''): string;
function GetServByName(const Name: string; const Proto: string = ''):
  Integer;
function GetServByPort(Port: Integer; const Proto: string = ''): string;
function GetProtoByName(const Name: string): Integer;
{ getaddrinfo(host, port, ...): an empty service is None. }
function GetAddrInfo(const Host, Service: string; Family: Integer = 0;
  Kind: Integer = 0; Proto: Integer = 0; Flags: Integer = 0):
  TAddrInfoArray;
function GetAddrInfo(const Host: string; Port: Integer; Family: Integer = 0;
  Kind: Integer = 0; Proto: Integer = 0; Flags: Integer = 0):
  TAddrInfoArray;
{ the same with host=None }
function GetAddrInfoAny(const Service: string; Family: Integer = 0;
  Kind: Integer = 0; Proto: Integer = 0; Flags: Integer = 0):
  TAddrInfoArray;
procedure GetNameInfo(const Addr: TSockAddress; Flags: Integer;
  out Host, Service: string);
function InetAton(const Address: string): TByteArray;
function InetNtoa(const Packed_: TByteArray): string;
function InetPton(Family: Integer; const Address: string): TByteArray;
function InetNtop(Family: Integer; const Packed_: TByteArray): string;
function Htons(X: Int64): Integer;
function Ntohs(X: Int64): Integer;
function Htonl(X: Int64): LongWord;
function Ntohl(X: Int64): LongWord;
function IfNameIndex: TIfNameArray;
function IfNameToIndex(const Name: string): LongWord;
function IfIndexToName(Index: Int64): string;
{ socket.close(fd) and socket.dup(fd) }
procedure CloseSocketFd(Fd: Integer);
function DupSocketFd(Fd: Integer): Integer;
function FromFd(Fd, Family, Kind: Integer; Proto: Integer = 0): TPySocket;
{$IFDEF WINDOWS}
function FromShare(const Info: TByteArray): TPySocket;
{$ENDIF}
{ socketpair([family[, type[, proto]]]) }
procedure SocketPair(out A, B: TPySocket; Family: Integer = -1;
  Kind: Integer = SOCK_STREAM; Proto: Integer = 0);
{ the emulation over loopback TCP that Windows uses }
procedure FallbackSocketPair(out A, B: TPySocket; Family: Integer = AF_INET;
  Kind: Integer = SOCK_STREAM; Proto: Integer = 0);
function CreateConnection(const Host: string; Port: Integer;
  const Timeout: Double = TimeoutDefault; AllErrors: Boolean = False):
  TPySocket;
{ with source_address }
function CreateConnectionFrom(const Host: string; Port: Integer;
  const Source: TSockAddress; const Timeout: Double = TimeoutDefault;
  AllErrors: Boolean = False): TPySocket;
function HasDualstackIPv6: Boolean;
function CreateServer(const Addr: TSockAddress; Family: Integer = AF_INET;
  Backlog: Integer = BacklogDefault; ReusePort: Boolean = False;
  DualstackIPv6: Boolean = False): TPySocket;
{$IFDEF LINUX}
function CmsgLen(Length: Int64): Int64;
function CmsgSpace(Length: Int64): Int64;
function SendFds(Sock: TPySocket; const Buffers: array of TByteArray;
  const Fds: array of Integer): SizeInt;
function RecvFds(Sock: TPySocket; BufSize: SizeInt; MaxFds: Integer;
  out Fds: TFdArray; out MsgFlags: Integer; out Addr: TSockAddress):
  TByteArray;
{$ENDIF}

implementation

uses
  {$IFDEF LINUX}
  BaseUnix,
  {$ENDIF}
  Math, Codecs, Encodings, StringX;

type
  { room for any address: sockaddr_storage }
  TStorage = record
    case Integer of
      0: (Family: Word; Rest: array[0..125] of Byte);
      1: (InFamily, InPort: Word; InAddr: array[0..3] of Byte;
          InZero: array[0..7] of Byte);
      2: (In6Family, In6Port: Word; In6Flow: LongWord;
          In6Addr: array[0..15] of Byte; In6Scope: LongWord);
      3: (UnFamily: Word; UnPath: array[0..107] of AnsiChar);
      4: (Align_: array[0..15] of QWord);
  end;
  PStorage = ^TStorage;
  {$IFDEF WINDOWS}
  TCSock = PtrUInt;
  TCSize = LongInt;
  {$ELSE}
  TCSock = LongInt;
  TCSize = PtrUInt;
  {$ENDIF}

  PAddrInfoRec = ^TAddrInfoRec;
  { one address found by getaddrinfo; the order differs on Windows }
  TAddrInfoRec = record
    Flags, Family, SockType, Protocol: LongInt;
    {$IFDEF WINDOWS}
    AddrLen: PtrUInt;
    CanonName: PAnsiChar;
    Addr: PStorage;
    {$ELSE}
    AddrLen: LongWord;
    Addr: PStorage;
    CanonName: PAnsiChar;
    {$ENDIF}
    Next: PAddrInfoRec;
  end;

  PPAnsiCharList = ^TPAnsiCharList;
  TPAnsiCharList = array[0..65535] of PAnsiChar;

  PHostEntRec = ^THostEntRec;
  THostEntRec = record
    Name: PAnsiChar;
    Aliases: PPAnsiCharList;
    {$IFDEF WINDOWS}
    AddrType, Length: SmallInt;
    {$ELSE}
    AddrType, Length: LongInt;
    {$ENDIF}
    AddrList: PPAnsiCharList;
  end;

  PServEntRec = ^TServEntRec;
  { a service; the order differs between the two versions of Windows }
  TServEntRec = record
    Name: PAnsiChar;
    Aliases: PPAnsiCharList;
    {$IFDEF WINDOWS}
    {$IFDEF WIN64}
    Proto: PAnsiChar;
    Port: SmallInt;
    {$ELSE}
    Port: SmallInt;
    Proto: PAnsiChar;
    {$ENDIF}
    {$ELSE}
    Port: LongInt;
    Proto: PAnsiChar;
    {$ENDIF}
  end;

  PProtoEntRec = ^TProtoEntRec;
  TProtoEntRec = record
    Name: PAnsiChar;
    Aliases: PPAnsiCharList;
    {$IFDEF WINDOWS}
    Proto: SmallInt;
    {$ELSE}
    Proto: LongInt;
    {$ENDIF}
  end;

{$IFDEF LINUX}
const
  SockLib = 'c';
{$ELSE}
const
  SockLib = 'ws2_32.dll';
{$ENDIF}
{$IFDEF WINDOWS}{$DEFINE STDCALLS}{$ENDIF}

{$MACRO ON}
{ how the functions of the library are called on this system }
{$IFDEF STDCALLS}{$DEFINE SOCKCALL := stdcall}
{$ELSE}{$DEFINE SOCKCALL := cdecl}{$ENDIF}

function c_connect(S: TCSock; Addr: PStorage; Len: LongInt): LongInt;
  SOCKCALL; external SockLib name 'connect';
function c_bind(S: TCSock; Addr: PStorage; Len: LongInt): LongInt;
  SOCKCALL; external SockLib name 'bind';
function c_listen(S: TCSock; Backlog: LongInt): LongInt;
  SOCKCALL; external SockLib name 'listen';
function c_shutdown(S: TCSock; How: LongInt): LongInt;
  SOCKCALL; external SockLib name 'shutdown';
function c_getsockname(S: TCSock; Addr: PStorage; Len: PLongInt): LongInt;
  SOCKCALL; external SockLib name 'getsockname';
function c_getpeername(S: TCSock; Addr: PStorage; Len: PLongInt): LongInt;
  SOCKCALL; external SockLib name 'getpeername';
function c_getsockopt(S: TCSock; Level, Name: LongInt; Value: Pointer;
  Len: PLongInt): LongInt; SOCKCALL; external SockLib name 'getsockopt';
function c_setsockopt(S: TCSock; Level, Name: LongInt; Value: Pointer;
  Len: LongInt): LongInt; SOCKCALL; external SockLib name 'setsockopt';
function c_recv(S: TCSock; Buf: Pointer; Len: TCSize; Flags: LongInt):
  {$IFDEF WINDOWS}LongInt{$ELSE}PtrInt{$ENDIF};
  SOCKCALL; external SockLib name 'recv';
function c_send(S: TCSock; Buf: Pointer; Len: TCSize; Flags: LongInt):
  {$IFDEF WINDOWS}LongInt{$ELSE}PtrInt{$ENDIF};
  SOCKCALL; external SockLib name 'send';
function c_recvfrom(S: TCSock; Buf: Pointer; Len: TCSize; Flags: LongInt;
  Addr: PStorage; AddrLen: PLongInt):
  {$IFDEF WINDOWS}LongInt{$ELSE}PtrInt{$ENDIF};
  SOCKCALL; external SockLib name 'recvfrom';
function c_sendto(S: TCSock; Buf: Pointer; Len: TCSize; Flags: LongInt;
  Addr: PStorage; AddrLen: LongInt):
  {$IFDEF WINDOWS}LongInt{$ELSE}PtrInt{$ENDIF};
  SOCKCALL; external SockLib name 'sendto';
function c_getaddrinfo(Node, Service: PAnsiChar; Hints: PAddrInfoRec;
  out Res: PAddrInfoRec): LongInt; SOCKCALL;
  external SockLib name 'getaddrinfo';
procedure c_freeaddrinfo(Res: PAddrInfoRec); SOCKCALL;
  external SockLib name 'freeaddrinfo';
function c_getnameinfo(Addr: PStorage; AddrLen: LongInt; Host: PAnsiChar;
  HostLen: LongWord; Serv: PAnsiChar; ServLen: LongWord; Flags: LongInt):
  LongInt; SOCKCALL; external SockLib name 'getnameinfo';
function c_getservbyname(Name, Proto: PAnsiChar): PServEntRec; SOCKCALL;
  external SockLib name 'getservbyname';
function c_getservbyport(Port: LongInt; Proto: PAnsiChar): PServEntRec;
  SOCKCALL; external SockLib name 'getservbyport';
function c_getprotobyname(Name: PAnsiChar): PProtoEntRec; SOCKCALL;
  external SockLib name 'getprotobyname';
function c_inet_pton(Family: LongInt; Src: PAnsiChar; Dst: Pointer):
  LongInt; SOCKCALL; external SockLib name 'inet_pton';
function c_inet_ntop(Family: LongInt; Src: Pointer; Dst: PAnsiChar;
  Size: PtrUInt): PAnsiChar; SOCKCALL; external SockLib name 'inet_ntop';

{$IFDEF LINUX}
type
  TPollFd = record
    Fd: LongInt;
    Events, REvents: SmallInt;
  end;
  TIoVec = record
    Base: Pointer;
    Len: PtrUInt;
  end;
  TMsgHdr = record
    Name: Pointer;
    NameLen: LongWord;
    Iov: Pointer;
    IovLen: PtrUInt;
    Control: Pointer;
    ControlLen: PtrUInt;
    Flags: LongInt;
  end;
  PCmsgHdr = ^TCmsgHdr;
  TCmsgHdr = record
    Len: PtrUInt;
    Level, Kind: LongInt;
  end;
  TIfNameRec = record
    Index: LongWord;
    Name: PAnsiChar;
  end;
  PIfNameRecs = ^TIfNameRecs;
  TIfNameRecs = array[0..65535] of TIfNameRec;
  TClockSpec = record
    Sec, NSec: Int64;
  end;
  TCSigSet = array[0..15] of QWord;

const
  POLLIN = 1;
  POLLOUT = 4;
  POLLERR = 8;
  FIONBIO = $5421;
  F_GETFD = 1;
  F_SETFD = 2;
  F_DUPFD_CLOEXEC = 1030;
  FD_CLOEXEC = 1;
  CLOCK_MONOTONIC = 1;
  SIGPIPE = 13;
  SIG_BLOCK = 0;
  SIG_SETMASK = 2;
  ENXIO = 6;
  CMSG_ALIGN = SizeOf(PtrUInt);
  CMSG_HDR = SizeOf(TCmsgHdr);
  SOCKLEN_T_LIMIT = $7FFFFFFF;

function c_errno: PLongInt; cdecl; external 'c' name '__errno_location';
function c_h_errno: PLongInt; cdecl; external 'c' name '__h_errno_location';
function c_hstrerror(N: LongInt): PAnsiChar; cdecl;
  external 'c' name 'hstrerror';
function c_gai_strerror(N: LongInt): PAnsiChar; cdecl;
  external 'c' name 'gai_strerror';
function c_socket(Domain, Kind, Proto: LongInt): LongInt; cdecl;
  external 'c' name 'socket';
function c_socketpair(Domain, Kind, Proto: LongInt; Sv: PLongInt): LongInt;
  cdecl; external 'c' name 'socketpair';
function c_accept4(S: LongInt; Addr: PStorage; Len: PLongInt;
  Flags: LongInt): LongInt; cdecl; external 'c' name 'accept4';
function c_close(Fd: LongInt): LongInt; cdecl; external 'c' name 'close';
function c_poll(Fds: Pointer; N: PtrUInt; Timeout: LongInt): LongInt; cdecl;
  external 'c' name 'poll';
function c_ioctl(Fd: LongInt; Req: PtrUInt): LongInt; cdecl; varargs;
  external 'c' name 'ioctl';
function c_fcntl(Fd, Cmd: LongInt): LongInt; cdecl; varargs;
  external 'c' name 'fcntl';
function c_sendmsg(S: LongInt; Msg: Pointer; Flags: LongInt): PtrInt; cdecl;
  external 'c' name 'sendmsg';
function c_recvmsg(S: LongInt; Msg: Pointer; Flags: LongInt): PtrInt; cdecl;
  external 'c' name 'recvmsg';
function c_sendfile(OutFd, InFd: LongInt; Offset: PInt64; Count: PtrUInt):
  PtrInt; cdecl; external 'c' name 'sendfile';
function c_gethostname(Name: PAnsiChar; Len: PtrUInt): LongInt; cdecl;
  external 'c' name 'gethostname';
function c_sethostname(Name: PAnsiChar; Len: PtrUInt): LongInt; cdecl;
  external 'c' name 'sethostname';
function c_gethostbyname_r(Name: PAnsiChar; Ret: PHostEntRec; Buf: PAnsiChar;
  BufLen: PtrUInt; out Res: PHostEntRec; HErr: PLongInt): LongInt; cdecl;
  external 'c' name 'gethostbyname_r';
function c_gethostbyaddr_r(Addr: Pointer; Len: LongWord; Kind: LongInt;
  Ret: PHostEntRec; Buf: PAnsiChar; BufLen: PtrUInt; out Res: PHostEntRec;
  HErr: PLongInt): LongInt; cdecl; external 'c' name 'gethostbyaddr_r';
function c_inet_aton(Src: PAnsiChar; Dst: Pointer): LongInt; cdecl;
  external 'c' name 'inet_aton';
function c_if_nameindex: PIfNameRecs; cdecl;
  external 'c' name 'if_nameindex';
procedure c_if_freenameindex(P: PIfNameRecs); cdecl;
  external 'c' name 'if_freenameindex';
function c_if_nametoindex(Name: PAnsiChar): LongWord; cdecl;
  external 'c' name 'if_nametoindex';
function c_if_indextoname(Index: LongWord; Name: PAnsiChar): PAnsiChar;
  cdecl; external 'c' name 'if_indextoname';
function c_clock_gettime(Id: LongInt; out T: TClockSpec): LongInt; cdecl;
  external 'c' name 'clock_gettime';
function c_sigemptyset(var S: TCSigSet): LongInt; cdecl;
  external 'c' name 'sigemptyset';
function c_sigaddset(var S: TCSigSet; Sig: LongInt): LongInt; cdecl;
  external 'c' name 'sigaddset';
function c_sigismember(var S: TCSigSet; Sig: LongInt): LongInt; cdecl;
  external 'c' name 'sigismember';
function c_sigpending(out S: TCSigSet): LongInt; cdecl;
  external 'c' name 'sigpending';
function c_pthread_sigmask(How: LongInt; constref S: TCSigSet;
  Old: Pointer): LongInt; cdecl; external 'c' name 'pthread_sigmask';
function c_sigtimedwait(constref S: TCSigSet; Info: Pointer;
  constref T: TClockSpec): LongInt; cdecl; external 'c' name 'sigtimedwait';
{$ENDIF}

{$IFDEF WINDOWS}
type
  TWinFdSet = record
    { the list of sockets that select of Windows takes }
    Count: LongWord;
    Fds: array[0..63] of PtrUInt;
  end;
  TWinTimeVal = record
    Sec, USec: LongInt;
  end;
  TProtocolInfo = record
    ServiceFlags: array[0..4] of LongWord;
    ProviderId: array[0..15] of Byte;
    CatalogEntryId: LongWord;
    ProtocolChain: array[0..7] of LongWord;
    Version, AddressFamily, MaxSockAddr, MinSockAddr, SocketType, Protocol,
      ProtocolMaxOffset, NetworkByteOrder, SecurityScheme: LongInt;
    MessageSize, ProviderReserved: LongWord;
    ProtocolName: array[0..255] of WideChar;
  end;
  TWsaData = array[0..1023] of Byte;
  { MIB_IF_ROW2, of which the first two fields matter }
  PIfRow = ^TIfRow;
  TIfRow = record
    Luid: QWord;
    Index: LongWord;
    Rest: array[0..1339] of Byte;
  end;
  PIfTable = ^TIfTable;
  TIfTable = record
    Count: LongWord;
    Pad: LongWord;
    Rows: array[0..65535] of TIfRow;
  end;

const
  FIONBIO = LongInt($8004667E);
  FROM_PROTOCOL_INFO = -1;
  WSA_FLAG_OVERLAPPED = 1;
  WSA_FLAG_NO_HANDLE_INHERIT = $80;
  HANDLE_FLAG_INHERIT = 1;
  ComputerNamePhysicalDnsHostname = 5;
  MibIfTableRaw = 1;
  ENXIO = 6;

function c_WSAStartup(Version: Word; out Data: TWsaData): LongInt; stdcall;
  external SockLib name 'WSAStartup';
function c_WSACleanup: LongInt; stdcall; external SockLib name 'WSACleanup';
function c_WSAGetLastError: LongInt; stdcall;
  external SockLib name 'WSAGetLastError';
procedure c_WSASetLastError(E: LongInt); stdcall;
  external SockLib name 'WSASetLastError';
function c_WSASocketW(Af, Kind, Proto: LongInt; Info: Pointer;
  Group, Flags: LongWord): PtrUInt; stdcall;
  external SockLib name 'WSASocketW';
function c_WSADuplicateSocketW(S: PtrUInt; Pid: LongWord; Info: Pointer):
  LongInt; stdcall; external SockLib name 'WSADuplicateSocketW';
function c_WSAIoctl(S: PtrUInt; Code: LongWord; InBuf: Pointer;
  InLen: LongWord; OutBuf: Pointer; OutLen: LongWord; out Got: LongWord;
  Overlapped, Completion: Pointer): LongInt; stdcall;
  external SockLib name 'WSAIoctl';
function c_accept(S: PtrUInt; Addr: PStorage; Len: PLongInt): PtrUInt;
  stdcall; external SockLib name 'accept';
function c_closesocket(S: PtrUInt): LongInt; stdcall;
  external SockLib name 'closesocket';
function c_ioctlsocket(S: PtrUInt; Cmd: LongInt; var Arg: LongWord): LongInt;
  stdcall; external SockLib name 'ioctlsocket';
function c_select(N: LongInt; R, W, E: Pointer; T: Pointer): LongInt;
  stdcall; external SockLib name 'select';
function c_gethostbyname(Name: PAnsiChar): PHostEntRec; stdcall;
  external SockLib name 'gethostbyname';
function c_gethostbyaddr(Addr: Pointer; Len, Kind: LongInt): PHostEntRec;
  stdcall; external SockLib name 'gethostbyaddr';
function c_inet_addr(Src: PAnsiChar): LongWord; stdcall;
  external SockLib name 'inet_addr';
function c_SetHandleInformation(H: PtrUInt; Mask, Flags: LongWord): LongBool;
  stdcall; external 'kernel32.dll' name 'SetHandleInformation';
function c_GetHandleInformation(H: PtrUInt; out Flags: LongWord): LongBool;
  stdcall; external 'kernel32.dll' name 'GetHandleInformation';
function c_GetComputerNameExW(Kind: LongInt; Buf: PWideChar;
  var Size: LongWord): LongBool; stdcall;
  external 'kernel32.dll' name 'GetComputerNameExW';
function c_GetCurrentProcessId: LongWord; stdcall;
  external 'kernel32.dll' name 'GetCurrentProcessId';
function c_QueryPerformanceCounter(out T: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'QueryPerformanceCounter';
function c_QueryPerformanceFrequency(out T: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'QueryPerformanceFrequency';
function c_GetIfTable2Ex(Level: LongInt; out Table: PIfTable): LongInt;
  stdcall; external 'iphlpapi.dll' name 'GetIfTable2Ex';
procedure c_FreeMibTable(Table: Pointer); stdcall;
  external 'iphlpapi.dll' name 'FreeMibTable';
function c_ConvertInterfaceLuidToNameW(Luid: Pointer; Buf: PWideChar;
  Len: PtrUInt): LongInt; stdcall;
  external 'iphlpapi.dll' name 'ConvertInterfaceLuidToNameW';
function c_if_nametoindex(Name: PAnsiChar): LongWord; stdcall;
  external 'iphlpapi.dll' name 'if_nametoindex';
function c_if_indextoname(Index: LongWord; Name: PAnsiChar): PAnsiChar;
  stdcall; external 'iphlpapi.dll' name 'if_indextoname';
{$ENDIF}

const
  {$IFDEF WINDOWS}
  SOCK_TIMEOUT_ERR = PY_EWOULDBLOCK;
  SOCK_INPROGRESS_ERR = PY_EWOULDBLOCK;
  SockEINTR = 10004;
  SEND_FLAGS = 0;
  {$ELSE}
  SOCK_TIMEOUT_ERR = PY_EWOULDBLOCK;
  SOCK_INPROGRESS_ERR = PY_EINPROGRESS;
  SockEINTR = PY_EINTR;
  { a Python process ignores SIGPIPE; here each call asks for EPIPE }
  SEND_FLAGS = MSG_NOSIGNAL;
  {$ENDIF}
  BadFd = -1;
  SEC_TO_NS = Int64(1000000000);
  MS_TO_NS = Int64(1000000);

var
  DefaultTimeout: Int64 = -1;      { nanoseconds; negative for None }

function EPyGaiError.PyName: string;
begin
  Result := 'gaierror';
end;

function EPyHError.PyName: string;
begin
  Result := 'herror';
end;

{ ---- errors ---- }

function SockErrno: Integer;
begin
  {$IFDEF WINDOWS}
  Result := c_WSAGetLastError;
  {$ELSE}
  { each thread has an error number of its own }
  Result := c_errno^;
  {$ENDIF}
end;

procedure SetSockErrno(E: Integer);
begin
  {$IFDEF WINDOWS}
  c_WSASetLastError(E);
  {$ELSE}
  c_errno^ := E;
  {$ENDIF}
end;

{ the exception for a socket error code }
function SockErrorOf(E: Integer): EPyOSError;
begin
  {$IFDEF WINDOWS}
  { the numbers of Windows have texts of their own }
  Result := PyWindowsError(E);
  {$ELSE}
  Result := PyOSError(E);
  {$ENDIF}
end;

{ set_error }
procedure SetError;
begin
  raise SockErrorOf(SockErrno);
end;

{ set_gaierror }
procedure SetGaiError(E: Integer);
var
  Ex: EPyGaiError;
begin
  {$IFDEF LINUX}
  { the real reason is in the normal error number }
  if E = EAI_SYSTEM then
    SetError;
  Ex := EPyGaiError.CreateErrno(E, string(AnsiString(c_gai_strerror(E))));
  {$ELSE}
  Ex := EPyGaiError.CreateErrno(E, 'getaddrinfo failed');
  {$ENDIF}
  raise Ex;
end;

{ set_herror }
procedure SetHError(E: Integer);
begin
  {$IFDEF LINUX}
  raise EPyHError.CreateErrno(E, string(AnsiString(c_hstrerror(E))));
  {$ELSE}
  raise EPyHError.CreateErrno(E, 'host not found');
  {$ENDIF}
end;

{ ---- time ---- }

function MonotonicNs: Int64;
{$IFDEF WINDOWS}
var
  T, F: Int64;
begin
  c_QueryPerformanceCounter(T);
  c_QueryPerformanceFrequency(F);
  { split, so that the product does not overflow }
  Result := (T div F) * SEC_TO_NS + (T mod F) * SEC_TO_NS div F;
end;
{$ELSE}
var
  T: TClockSpec;
begin
  c_clock_gettime(CLOCK_MONOTONIC, T);
  { seconds and billionths in one number }
  Result := T.Sec * SEC_TO_NS + T.NSec;
end;
{$ENDIF}

{ _PyDeadline_Init: saturates like _PyTime_Add }
function DeadlineAfter(Timeout: Int64): Int64;
var
  Now_: Int64;
begin
  Now_ := MonotonicNs;
  { so long that it never ends }
  if Timeout > High(Int64) - Now_ then
    Result := High(Int64)
  else
    Result := Now_ + Timeout;
end;

{ _PyTime_AsMilliseconds(t, _PyTime_ROUND_CEILING) }
function CeilMs(T: Int64): Int64;
begin
  if T >= 0 then
  begin
    Result := T div MS_TO_NS;
    { rather wait a little too long than too short }
    if T mod MS_TO_NS <> 0 then
      Inc(Result);
  end
  else
    Result := T div MS_TO_NS;
end;

{ socket_parse_timeout }
function ParseTimeout(const Seconds: Double): Int64;
const
  TooLarge = 'timestamp out of range for platform time_t';
var
  D: Double;
begin
  { NaN differs from everything, so test it first }
  if IsNan(Seconds) then
    raise EPyValueError.Create('Invalid value NaN (not a number)');
  { without a limit }
  if Seconds = TimeoutNone then
    Exit(-1);
  if Abs(Seconds) > 1e18 then
    raise EPyOverflowError.Create(TooLarge);
  D := Seconds * 1e9;
  if D >= 0 then
  begin
    { larger numbers have no fraction in a Double }
    if D < 9.0e15 then
      { round away from zero, as Python does }
      if Frac(D) > 0 then
        D := Int(D) + 1;
  end
  else if D > -9.0e15 then
    if Frac(D) < 0 then
      D := Int(D) - 1;
  if (D < -9223372036854775808.0) or (D >= 9223372036854775808.0) then
    raise EPyOverflowError.Create(TooLarge);
  Result := Trunc(D);
  if Result < 0 then
    raise EPyValueError.Create('Timeout value out of range');
  {$IFDEF WINDOWS}
  if CeilMs(Result) > High(LongInt) then
    raise EPyOverflowError.Create('timeout doesn''t fit into C timeval');
  {$ENDIF}
end;

{ _PyTime_AsSecondsDouble }
function TimeoutSeconds(T: Int64): Double;
begin
  { any negative time stands for "no limit" }
  if T < 0 then
    Result := TimeoutNone
  { whole seconds without a rounding error }
  else if T mod SEC_TO_NS = 0 then
    Result := T div SEC_TO_NS
  else
    Result := T / 1e9;
end;

{ ---- addresses ---- }

function BytesReprOf(const S: RawByteString): string;
var
  I: Integer;
  Quote: Char;
begin
  Quote := '''';
  { Python prefers single quotes and changes them only when it helps }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"';
  Result := 'b' + Quote;
  for I := 1 to Length(S) do
    case S[I] of
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
    else
      if S[I] = Quote then
        Result := Result + '\' + S[I]
      else if (S[I] < ' ') or (S[I] >= #127) then
        Result := Result + '\x' + LowerCase(IntToHex(Ord(S[I]), 2))
      else
        Result := Result + S[I];
    end;
  Result := Result + Quote;
end;

function NoAddr: TSockAddress;
begin
  { no address at all, like None in Python }
  Result.Shape := asNone;
  Result.Host := '';
  Result.Port := 0;
  Result.FlowInfo := 0;
  Result.ScopeId := 0;
  Result.Path := '';
  Result.Family := AF_UNSPEC;
end;

function InetAddr(const Host: string; Port: Integer): TSockAddress;
begin
  { set all fields first, then those that count }
  Result := NoAddr;
  Result.Shape := asInet;
  Result.Family := AF_INET;
  Result.Host := Host;
  Result.Port := Port;
end;

function Inet6Addr(const Host: string; Port: Integer; FlowInfo: LongWord;
  ScopeId: LongWord): TSockAddress;
begin
  Result := NoAddr;
  Result.Shape := asInet6;
  Result.Family := AF_INET6;
  Result.Host := Host;
  Result.Port := Port;
  Result.FlowInfo := FlowInfo;
  Result.ScopeId := ScopeId;
end;

function UnixAddr(const Path: RawByteString): TSockAddress;
begin
  Result := NoAddr;
  Result.Shape := asUnix;
  { the number of AF_UNIX, also on systems without it }
  Result.Family := 1;
  Result.Path := Path;
end;

function AddrRepr(const Addr: TSockAddress): string;
begin
  case Addr.Shape of
    asInet: Result := '(' + PythonReprStr(Addr.Host) + ', ' +
      IntToStr(Addr.Port) + ')';
    asInet6: Result := '(' + PythonReprStr(Addr.Host) + ', ' +
      IntToStr(Addr.Port) + ', ' + IntToStr(Addr.FlowInfo) + ', ' +
      IntToStr(Addr.ScopeId) + ')';
    asUnix:
      { a name in the abstract space begins with a zero byte }
      if (Addr.Path <> '') and (Addr.Path[1] = #0) then
        Result := BytesReprOf(Addr.Path)
      else
        Result := PythonReprStr(Addr.Path);
    asOther: Result := '(' + IntToStr(Addr.Family) + ', ' +
      BytesReprOf(Addr.Path) + ')';
  else
    Result := 'None';
  end;
end;

{ str() of an address, as repr(socket) shows it }
function AddrStr(const Addr: TSockAddress): string;
begin
  if (Addr.Shape = asUnix) and (Copy(Addr.Path, 1, 1) <> #0) then
    Result := Addr.Path
  else
    Result := AddrRepr(Addr);
end;

function SameAddr(const A, B: TSockAddress): Boolean;
begin
  Result := (A.Shape = B.Shape) and (A.Host = B.Host) and
    (A.Port = B.Port) and (A.FlowInfo = B.FlowInfo) and
    (A.ScopeId = B.ScopeId) and (A.Path = B.Path) and
    (A.Family = B.Family);
end;

function NtoS(X: Word): Word; inline;
begin
  { the network sends the high byte first }
  Result := BEtoN(X);
end;

function AddrText(Family: Integer; Bytes: Pointer): string;
var
  Buf: array[0..63] of AnsiChar;
begin
  Buf[0] := #0;
  { the library writes the usual text form }
  if c_inet_ntop(Family, Bytes, @Buf[0], SizeOf(Buf)) = nil then
    SetError;
  Result := string(AnsiString(PAnsiChar(@Buf[0])));
end;

{ makesockaddr }
function MakeSockAddr(const S: TStorage; Len: LongInt): TSockAddress;
{$IFDEF LINUX}
var
  N: LongInt;
{$ENDIF}
begin
  { the system gave no address }
  if Len = 0 then
    Exit(NoAddr);
  case S.Family of
    AF_INET: Result := InetAddr(AddrText(AF_INET, @S.InAddr),
      NtoS(S.InPort));
    AF_INET6: Result := Inet6Addr(AddrText(AF_INET6, @S.In6Addr),
      NtoS(S.In6Port), BEtoN(S.In6Flow), S.In6Scope);
    {$IFDEF LINUX}
    AF_UNIX:
      begin
        N := Len - 2;
        Result := UnixAddr('');
        { an abstract name may hold zero bytes, so its length counts }
        if (N > 0) and (S.UnPath[0] = #0) then
          SetString(Result.Path, PAnsiChar(@S.UnPath[0]), N)
        else
        begin
          { a path ends at the first zero byte }
          N := 0;
          while (N <= High(S.UnPath)) and (S.UnPath[N] <> #0) do
            Inc(N);
          SetString(Result.Path, PAnsiChar(@S.UnPath[0]), N);
        end;
      end;
    {$ENDIF}
  else
    Result := NoAddr;
    Result.Shape := asOther;
    Result.Family := S.Family;
    { CPython shows sizeof(sa_data) bytes }
    SetString(Result.Path, PAnsiChar(@S.Rest[0]), 14);
  end;
end;

function IsAscii(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    { bytes from 128 on belong to other letters }
    if S[I] >= #128 then
      Exit(False);
  Result := True;
end;

function IdnaBytes(const Host: string): RawByteString;
var
  B: TByteArray;
begin
  { the Encodings unit registers 'idna' when the program starts; doing it
    here would change the shared codec list while other threads read it }
  try
    B := CodecEncodeText(Host, 'idna');
  except
    on E: ECodecsError do
      raise EPyUnicodeError.Create(E.Message);
  end;
  Result := BytesToRaw(B);
end;

{ idna_converter: ASCII goes through as it is }
function IdnaConvert(const Host: string): RawByteString;
begin
  if IsAscii(Host) then
    Result := Host
  else
    try
      Result := IdnaBytes(Host);
    except
      on E: EPyUnicodeError do
        raise EPyTypeError.Create('encoding of hostname failed');
    end;
  { the C functions would stop at the zero byte }
  if Pos(#0, Result) > 0 then
    raise EPyTypeError.Create('host name must not contain null character');
end;

{ setipaddr }
procedure SetIpAddr(const Name: RawByteString; out S: TStorage;
  Room, Af: Integer);
var
  Hints: TAddrInfoRec;
  Res: PAddrInfoRec;
  E: Integer;

  procedure Take;
  var
    N: PtrInt;
  begin
    { never copy more than there is room for }
    N := Room;
    if PtrInt(Res^.AddrLen) < N then
      N := Res^.AddrLen;
    Move(Res^.Addr^, S, N);
    c_freeaddrinfo(Res);
  end;

begin
  FillChar(S, SizeOf(S), 0);
  FillChar(Hints, SizeOf(Hints), 0);
  Res := nil;
  { an empty name means all addresses of this computer }
  if Name = '' then
  begin
    Hints.Family := Af;
    Hints.SockType := SOCK_DGRAM;
    Hints.Flags := AI_PASSIVE;
    E := c_getaddrinfo(nil, '0', @Hints, Res);
    if E <> 0 then
      SetGaiError(E);
    if (Res^.Family <> AF_INET) and (Res^.Family <> AF_INET6) then
    begin
      c_freeaddrinfo(Res);
      raise EPyOSError.Create('unsupported address family');
    end;
    { it must be only one }
    if Res^.Next <> nil then
    begin
      c_freeaddrinfo(Res);
      raise EPyOSError.Create('wildcard resolved to multiple address');
    end;
    Take;
    Exit;
  end;
  { all computers of the network }
  if (Name = '255.255.255.255') or (Name = '<broadcast>') then
  begin
    if (Af <> AF_INET) and (Af <> AF_UNSPEC) then
      raise EPyOSError.Create('address family mismatched');
    S.InFamily := AF_INET;
    FillChar(S.InAddr, SizeOf(S.InAddr), $FF);
    Exit;
  end;
  if (Af = AF_UNSPEC) or (Af = AF_INET) then
    { four numbers: no need to ask anybody }
    if c_inet_pton(AF_INET, PAnsiChar(Name), @S.InAddr) > 0 then
    begin
      S.InFamily := AF_INET;
      Exit;
    end;
  { the "%" names an interface, which only getaddrinfo knows }
  if ((Af = AF_UNSPEC) or (Af = AF_INET6)) and (Pos('%', Name) = 0) then
  begin
    FillChar(S, SizeOf(S), 0);
    if c_inet_pton(AF_INET6, PAnsiChar(Name), @S.In6Addr) > 0 then
    begin
      S.In6Family := AF_INET6;
      Exit;
    end;
  end;
  FillChar(S, SizeOf(S), 0);
  Hints.Family := Af;
  { a real name: ask the resolver }
  E := c_getaddrinfo(PAnsiChar(Name), nil, @Hints, Res);
  if E <> 0 then
    SetGaiError(E);
  Take;
  if (S.Family <> AF_INET) and (S.Family <> AF_INET6) then
    raise EPyOSError.Create('unknown address family');
end;

{ getsockaddrarg }
procedure GetSockAddrArg(Family: Integer; const Addr: TSockAddress;
  out S: TStorage; out Len: LongInt; const Caller: string);
const
  TypeNames: array[TAddrShape] of string = ('NoneType', 'tuple', 'tuple',
    'str', 'tuple');
var
  TypeName: string;
  Host: RawByteString;

  procedure NeedPort;
  begin
    { the port has 16 bits }
    if (Addr.Port < 0) or (Addr.Port > $FFFF) then
      raise EPyOverflowError.Create(Caller + '(): port must be 0-65535.');
  end;

begin
  Len := 0;
  FillChar(S, SizeOf(S), 0);
  TypeName := TypeNames[Addr.Shape];
  { only for the message }
  if (Addr.Shape = asUnix) and (Copy(Addr.Path, 1, 1) = #0) then
    TypeName := 'bytes';
  case Family of
    {$IFDEF LINUX}
    AF_UNIX:
      begin
        if Addr.Shape <> asUnix then
          raise EPyTypeError.Create('a bytes-like object is required, not ''' +
            TypeName + '''');
        { the length counts the family (2 bytes) as well }
        if (Addr.Path = '') or (Addr.Path[1] = #0) then
        begin
          if Length(Addr.Path) > SizeOf(S.UnPath) then
            raise EPyOSError.Create('AF_UNIX path too long');
          Len := Length(Addr.Path) + 2;
        end
        else
        begin
          if Length(Addr.Path) >= SizeOf(S.UnPath) then
            raise EPyOSError.Create('AF_UNIX path too long');
          { and the zero byte at the end }
          Len := Length(Addr.Path) + 3;
        end;
        S.UnFamily := AF_UNIX;
        if Addr.Path <> '' then
          Move(Addr.Path[1], S.UnPath[0], Length(Addr.Path));
      end;
    {$ENDIF}
    AF_INET:
      begin
        { any tuple is accepted here, so that the next message fits }
        if not (Addr.Shape in [asInet, asInet6, asOther]) then
          raise EPyTypeError.Create(Caller +
            '(): AF_INET address must be tuple, not ' + TypeName);
        { the length of the tuple is wrong }
        if Addr.Shape <> asInet then
          raise EPyTypeError.Create(
            'AF_INET address must be a pair (host, port)');
        Host := IdnaConvert(Addr.Host);
        SetIpAddr(Host, S, 16, AF_INET);
        NeedPort;
        S.InFamily := AF_INET;
        S.InPort := NtoBE(Word(Addr.Port));
        Len := 16;
      end;
    AF_INET6:
      begin
        if not (Addr.Shape in [asInet, asInet6, asOther]) then
          raise EPyTypeError.Create(Caller +
            '(): AF_INET6 address must be tuple, not ' + TypeName);
        Host := IdnaConvert(Addr.Host);
        SetIpAddr(Host, S, 28, AF_INET6);
        NeedPort;
        { the flow number has 20 bits }
        if Addr.FlowInfo > $FFFFF then
          raise EPyOverflowError.Create(Caller +
            '(): flowinfo must be 0-1048575.');
        S.In6Family := AF_INET6;
        S.In6Port := NtoBE(Word(Addr.Port));
        S.In6Flow := NtoBE(Addr.FlowInfo);
        S.In6Scope := Addr.ScopeId;
        Len := 28;
      end;
  else
    raise EPyOSError.Create(Caller + '(): bad family');
  end;
end;

{ getsockaddrlen }
function SockAddrLen(Family: Integer): LongInt;
begin
  case Family of
    {$IFDEF LINUX}
    { the size of the record for each family }
    AF_UNIX: Result := 110;
    {$ENDIF}
    AF_INET: Result := 16;
    AF_INET6: Result := 28;
  else
    raise EPyOSError.Create('getsockaddrlen: bad family');
  end;
end;

{ ---- the system calls sock_call_ex repeats ---- }

type
  TAcceptCall = class(TSockCall)
    Addr: PStorage;
    AddrLen: LongInt;
    function Run(Fd: Integer): Boolean; override;
  end;
  TConnectCall = class(TSockCall)
    function Run(Fd: Integer): Boolean; override;
  end;
  { recv and send }
  TBufCall = class(TSockCall)
    Buf: PByte;
    Count: PtrInt;
    Flags: Integer;
  end;
  TRecvCall = class(TBufCall)
    function Run(Fd: Integer): Boolean; override;
  end;
  TSendCall = class(TBufCall)
    function Run(Fd: Integer): Boolean; override;
  end;
  TRecvFromCall = class(TBufCall)
    Addr: PStorage;
    AddrLen: LongInt;
    function Run(Fd: Integer): Boolean; override;
  end;
  TSendToCall = class(TBufCall)
    Addr: PStorage;
    AddrLen: LongInt;
    function Run(Fd: Integer): Boolean; override;
  end;
  {$IFDEF LINUX}
  TMsgCall = class(TSockCall)
    Msg: ^TMsgHdr;
    Flags: Integer;
    Sending: Boolean;
    function Run(Fd: Integer): Boolean; override;
  end;
  {$ENDIF}

function TAcceptCall.Run(Fd: Integer): Boolean;
{$IFDEF WINDOWS}
var
  S: PtrUInt;
begin
  { the new socket is the result }
  S := c_accept(PtrUInt(PtrInt(Fd)), Addr, @AddrLen);
  Result := S <> PtrUInt(-1);
  ResultValue := PtrInt(S);
end;
{$ELSE}
begin
  { the new socket is closed in programs that this one starts }
  ResultValue := c_accept4(Fd, Addr, @AddrLen, SOCK_CLOEXEC);
  Result := ResultValue >= 0;
end;
{$ENDIF}

function TConnectCall.Run(Fd: Integer): Boolean;
var
  E, Size: LongInt;
begin
  E := 0;
  Size := SizeOf(E);
  { the connection was made in the background: ask how it went }
  if c_getsockopt(TCSock(PtrInt(Fd)), SOL_SOCKET, SO_ERROR, @E, @Size) <> 0
  then
    Exit(False);
  { connected already }
  if E = PY_EISCONN then
    Exit(True);
  if E <> 0 then
  begin
    { as if connect itself had failed }
    SetSockErrno(E);
    Exit(False);
  end;
  Result := True;
end;

{ Winsock counts in an int }
function CallSize(N: PtrInt): PtrInt; inline;
begin
  {$IFDEF WINDOWS}
  if N > High(LongInt) then
    N := High(LongInt);
  {$ENDIF}
  Result := N;
end;

function TRecvCall.Run(Fd: Integer): Boolean;
begin
  ResultValue := c_recv(TCSock(PtrInt(Fd)), Buf, CallSize(Count), Flags);
  Result := ResultValue >= 0;
end;

function TSendCall.Run(Fd: Integer): Boolean;
begin
  ResultValue := c_send(TCSock(PtrInt(Fd)), Buf, CallSize(Count),
    { without a signal when the other side is gone }
    Flags or SEND_FLAGS);
  Result := ResultValue >= 0;
end;

function TRecvFromCall.Run(Fd: Integer): Boolean;
begin
  { the address of the sender is filled in }
  FillChar(Addr^, AddrLen, 0);
  ResultValue := c_recvfrom(TCSock(PtrInt(Fd)), Buf, CallSize(Count), Flags,
    Addr, @AddrLen);
  Result := ResultValue >= 0;
end;

function TSendToCall.Run(Fd: Integer): Boolean;
begin
  ResultValue := c_sendto(TCSock(PtrInt(Fd)), Buf, CallSize(Count),
    Flags or SEND_FLAGS, Addr, AddrLen);
  Result := ResultValue >= 0;
end;

{$IFDEF LINUX}
function TMsgCall.Run(Fd: Integer): Boolean;
begin
  { the same record serves for both directions }
  if Sending then
    ResultValue := c_sendmsg(Fd, Msg, Flags or SEND_FLAGS)
  else
    ResultValue := c_recvmsg(Fd, Msg, Flags);
  Result := ResultValue >= 0;
end;
{$ENDIF}

{ ---- descriptors ---- }

function CloseFdRaw(Fd: Integer): Integer;
begin
  {$IFDEF WINDOWS}
  Result := c_closesocket(PtrUInt(PtrInt(Fd)));
  {$ELSE}
  Result := c_close(Fd);
  {$ENDIF}
end;

procedure CloseSocketFd(Fd: Integer);
begin
  { the other side was faster; it is closed all the same }
  if (CloseFdRaw(Fd) < 0) and (SockErrno <> PY_ECONNRESET) then
    SetError;
end;

{$IFDEF WINDOWS}
procedure NoInherit(Fd: Integer);
var
  E: EPyOSError;
begin
  { so that programs started from here do not get it }
  if not c_SetHandleInformation(PtrUInt(PtrInt(Fd)), HANDLE_FLAG_INHERIT, 0)
  then
  begin
    E := PyWindowsError(GetLastOSError);
    CloseFdRaw(Fd);
    raise E;
  end;
end;

function SocketFromInfo(const Info: TProtocolInfo): Integer;
var
  S: PtrUInt;
begin
  { make a socket from the data of another one }
  S := c_WSASocketW(FROM_PROTOCOL_INFO, FROM_PROTOCOL_INFO,
    FROM_PROTOCOL_INFO, @Info, 0, WSA_FLAG_OVERLAPPED);
  if S = PtrUInt(-1) then
    SetError;
  Result := Integer(PtrInt(S));
  NoInherit(Result);
end;
{$ENDIF}

{ an address as an argument of an audit event: a tuple as its repr(), a path
  as it is, None for no address }
procedure AuditAddr(const Event: string; Sock: TPySocket;
  const Addr: TSockAddress);
begin
  if not PyAudit.Auditing then
    Exit;
  case Addr.Shape of
    asNone: PyAudit.AuditEvent(Event, [Sock, nil]);
    asUnix: PyAudit.AuditEvent(Event, [Sock, Addr.Path]);
  else
    PyAudit.AuditEvent(Event, [Sock, AddrRepr(Addr)]);
  end;
end;

function DupSocketFd(Fd: Integer): Integer;
{$IFDEF WINDOWS}
var
  Info: TProtocolInfo;
begin
  { the way of Windows goes over that data }
  if c_WSADuplicateSocketW(PtrUInt(PtrInt(Fd)), c_GetCurrentProcessId, @Info)
    <> 0 then
    SetError;
  Result := SocketFromInfo(Info);
end;
{$ELSE}
begin
  { a new number for the same socket }
  Result := c_fcntl(Fd, F_DUPFD_CLOEXEC, LongInt(0));
  if Result < 0 then
    SetError;
end;
{$ENDIF}

{ ---- TPySocket: creation ---- }

constructor TPySocket.Create(AFamily: Integer; AKind: Integer;
  AProto: Integer);
begin
  inherited Create;
  { not open yet; the destructor looks at this }
  FFd := BadFd;
  InitSock(AFamily, AKind, AProto, 0, False);
end;

constructor TPySocket.CreateFd(AFileno: Integer; AFamily: Integer;
  AKind: Integer; AProto: Integer);
begin
  inherited Create;
  FFd := BadFd;
  InitSock(AFamily, AKind, AProto, AFileno, True);
end;

{ sock_initobj_impl }
procedure TPySocket.InitSock(AFamily, AKind, AProto, AFileno: Integer;
  HasFileno: Boolean);
var
  Fd: Integer;
  S: TStorage;
  Len, E: LongInt;
  {$IFDEF WINDOWS}
  H: PtrUInt;
  {$ENDIF}
begin
  { use a descriptor that is open already }
  if HasFileno then
  begin
    PyAudit.AuditEvent('socket.__new__', [Self, AFamily, AKind, AProto]);
    Fd := AFileno;
    if Fd < 0 then
      raise EPyValueError.Create('negative file descriptor');
    Len := SizeOf(S);
    FillChar(S, SizeOf(S), 0);
    { find out its family }
    if c_getsockname(TCSock(PtrInt(Fd)), @S, @Len) = 0 then
    begin
      if AFamily = -1 then
        AFamily := S.Family;
    end
    else
    begin
      E := SockErrno;
      if (AFamily = -1) or (E = PY_ENOTSOCK)
        { it is no socket at all }
        {$IFDEF LINUX} or (E = PY_EBADF) {$ENDIF} then
        raise SockErrorOf(E);
    end;
    if AKind = -1 then
    begin
      E := 0;
      Len := SizeOf(E);
      { find out its type }
      if c_getsockopt(TCSock(PtrInt(Fd)), SOL_SOCKET, SO_TYPE, @E, @Len) <> 0
      then
        SetError;
      AKind := E;
    end;
    {$IFDEF LINUX}
    { and its protocol }
    if AProto = -1 then
    begin
      E := 0;
      Len := SizeOf(E);
      if c_getsockopt(Fd, SOL_SOCKET, SO_PROTOCOL, @E, @Len) <> 0 then
        SetError;
      AProto := E;
    end;
    {$ELSE}
    AProto := 0;
    {$ENDIF}
    { a failure from here on closes the descriptor }
  end
  else
  begin
    { the usual values }
    if AFamily = -1 then
      AFamily := AF_INET;
    if AKind = -1 then
      AKind := SOCK_STREAM;
    if AProto = -1 then
      AProto := 0;
    PyAudit.AuditEvent('socket.__new__', [Self, AFamily, AKind, AProto]);
    {$IFDEF WINDOWS}
    H := c_WSASocketW(AFamily, AKind, AProto, nil, 0,
      WSA_FLAG_OVERLAPPED or WSA_FLAG_NO_HANDLE_INHERIT);
    if H = PtrUInt(-1) then
      SetError;
    Fd := Integer(PtrInt(H));
    {$ELSE}
    { closed in programs that this one starts }
    Fd := c_socket(AFamily, AKind or SOCK_CLOEXEC, AProto);
    if Fd < 0 then
      SetError;
    {$ENDIF}
  end;
  InitObject(Fd, AFamily, AKind, AProto);
end;

{ init_sockobject }
procedure TPySocket.InitObject(AFd, AFamily, AKind, AProto: Integer);
begin
  FFd := AFd;
  FFamily := AFamily;
  FKind := AKind;
  FProto := AProto;
  {$IFDEF LINUX}
  { the flags are not part of the type }
  FKind := FKind and not (SOCK_NONBLOCK or SOCK_CLOEXEC);
  { the caller asked for it: never wait }
  if AKind and SOCK_NONBLOCK <> 0 then
  begin
    FTimeout := 0;
    Exit;
  end;
  {$ENDIF}
  FTimeout := DefaultTimeout;
  { with a time limit the waiting is done by poll }
  if FTimeout >= 0 then
    InternalSetBlocking(False);
end;

destructor TPySocket.Destroy;
var
  I: Integer;
begin
  { the files made from this socket must not use it any more }
  for I := High(FStreams) downto 0 do
    FStreams[I].SockGone;
  FStreams := nil;
  FIoRefs := 0;
  if FFd <> BadFd then
    { a destructor does not report errors }
    CloseFdRaw(FFd);
  FFd := BadFd;
  inherited Destroy;
end;

procedure TPySocket.Release;
begin
  if FIoRefs > 0 then
  begin
    { the last reference but the streams' is gone, so is the socket's
      own hold on the descriptor }
    FReleased := True;
    FClosed := True;
  end
  else
    Free;
end;

{ ---- waiting ---- }

procedure TPySocket.InternalSetBlocking(Block: Boolean);
{$IFDEF WINDOWS}
var
  Arg: LongWord;
begin
  Arg := Ord(not Block);
  if c_ioctlsocket(PtrUInt(PtrInt(FFd)), FIONBIO, Arg) <> 0 then
    SetError;
end;
{$ELSE}
var
  Arg: LongInt;
begin
  Arg := Ord(not Block);
  if c_ioctl(FFd, FIONBIO, @Arg) = -1 then
    SetError;
end;
{$ENDIF}

{ internal_select: 0 ready, 1 timed out, -1 failed }
function TPySocket.InternalSelect(Writing: Boolean; Interval: Int64;
  Connecting: Boolean): Integer;
{$IFDEF WINDOWS}
var
  Fds, EFds: TWinFdSet;
  Tv: TWinTimeVal;
  TvP: Pointer;
  Us: Int64;
  N: Integer;
begin
  if FFd = BadFd then
    Exit(0);
  TvP := nil;
  if Interval >= 0 then
  { round up to millionths of a second }
  begin
    Us := Interval div 1000;
    if Interval mod 1000 <> 0 then
      Inc(Us);
    if Us div 1000000 > High(LongInt) then
    begin
      Tv.Sec := High(LongInt);
      Tv.USec := 999999;
    end
    else
    begin
      Tv.Sec := Us div 1000000;
      Tv.USec := Us mod 1000000;
    end;
    TvP := @Tv;
  end;
  Fds.Count := 1;
  Fds.Fds[0] := PtrUInt(PtrInt(FFd));
  { Windows reports a failed connection in the third set }
  EFds.Count := Ord(Connecting);
  EFds.Fds[0] := Fds.Fds[0];
  if Writing then
    N := c_select(0, nil, @Fds, @EFds, TvP)
  else
    N := c_select(0, @Fds, nil, @EFds, TvP);
  if N < 0 then
    Result := -1
  else
    { 0 sockets are ready: the time is over }
    Result := Ord(N = 0);
end;
{$ELSE}
var
  P: TPollFd;
  Ms: Int64;
  N: Integer;
begin
  { closed: the call itself will report the error }
  if FFd = BadFd then
    Exit(0);
  P.Fd := FFd;
  P.REvents := 0;
  if Writing then
    P.Events := POLLOUT
  else
    P.Events := POLLIN;
  { a failed connection also ends the waiting }
  if Connecting then
    P.Events := P.Events or POLLERR;
  Ms := CeilMs(Interval);
  { poll takes the time as a 32-bit number }
  if Ms > High(LongInt) then
    Ms := High(LongInt);
  if Interval < 0 then
    Ms := -1;
  N := c_poll(@P, 1, Ms);
  if N < 0 then
    Result := -1
  else
    Result := Ord(N = 0);
end;
{$ENDIF}

{ sock_call_ex. Returns 0, or the error when not Raising. }
function TPySocket.DoCall(Writing: Boolean; Call: TSockCall;
  Connecting: Boolean; ATimeout: Int64; Raising: Boolean): Integer;
var
  HasTimeout, Started: Boolean;
  Deadline, Interval: Int64;
  Res, E: Integer;
begin
  { 0 means not to wait, below 0 without a limit }
  HasTimeout := ATimeout > 0;
  Started := False;
  Deadline := 0;
  while True do
  begin
    { wait until the socket is ready }
    if HasTimeout or Connecting then
    begin
      if HasTimeout then
      begin
        { not the first round: only the rest of the time }
        if Started then
          Interval := Deadline - MonotonicNs
        else
        begin
          Started := True;
          Deadline := DeadlineAfter(ATimeout);
          Interval := ATimeout;
        end;
        if Interval >= 0 then
          Res := InternalSelect(Writing, Interval, Connecting)
        else
          Res := 1;
      end
      else
        Res := InternalSelect(Writing, ATimeout, Connecting);
      if Res = -1 then
      begin
        E := SockErrno;
        { a signal: wait again }
        if E = SockEINTR then
          Continue;
        if Raising then
          raise SockErrorOf(E);
        Exit(E);
      end;
      if Res = 1 then
      begin
        if Raising then
          raise EPyTimeoutError.Create('timed out');
        Exit(SOCK_TIMEOUT_ERR);
      end;
    end;
    { the socket is ready: make the call }
    repeat
      if Call.Run(FFd) then
        Exit(0);
      E := SockErrno;
    until E <> SockEINTR;
    { it was not ready after all: wait again }
    if (FTimeout > 0) and (E = PY_EWOULDBLOCK) then
      Continue;
    if Raising then
      raise SockErrorOf(E);
    Exit(E);
  end;
end;

procedure TPySocket.CallEx(Writing: Boolean; Call: TSockCall;
  Connecting: Boolean; ATimeout: Int64);
begin
  { the usual way: errors become exceptions }
  DoCall(Writing, Call, Connecting, ATimeout, True);
end;

function TPySocket.CallErr(Writing: Boolean; Call: TSockCall;
  Connecting: Boolean; ATimeout: Int64): Integer;
begin
  { for ConnectEx, which gives the number back }
  Result := DoCall(Writing, Call, Connecting, ATimeout, False);
end;

{ ---- methods ---- }

function TPySocket.PyClass: string;
begin
  Result := 'socket.socket';
end;

procedure TPySocket.NeedKnownFamily;
begin
  { raises an error for a family that is not known }
  SockAddrLen(FFamily);
end;

function TPySocket.AcceptFd(out Addr: TSockAddress): Integer;
var
  Call: TAcceptCall;
  S: TStorage;
begin
  FillChar(S, SizeOf(S), 0);
  Call := TAcceptCall.Create;
  try
    Call.AddrLen := SockAddrLen(FFamily);
    Call.Addr := @S;
    { wait for a client }
    CallEx(False, Call, False, FTimeout);
    Result := Integer(Call.ResultValue);
    {$IFDEF WINDOWS}
    NoInherit(Result);
    {$ENDIF}
    Addr := MakeSockAddr(S, Call.AddrLen);
  finally
    Call.Free;
  end;
end;

function TPySocket.Accept(out Addr: TSockAddress): TPySocket;
var
  Fd: Integer;
begin
  Fd := AcceptFd(Addr);
  try
    { the new object takes over the descriptor }
    Result := TPySocket.CreateFd(Fd, FFamily, FKind, FProto);
  except
    CloseFdRaw(Fd);
    raise;
  end;
  { no default timeout, but the listener had one: the new socket blocks,
    whatever the platform let it inherit }
  if (DefaultTimeout < 0) and (FTimeout > 0) then
    Result.SetBlocking(True);
end;

function TPySocket.Accept: TPySocket;
var
  Addr: TSockAddress;
begin
  Result := Accept(Addr);
end;

procedure TPySocket.Bind(const Addr: TSockAddress);
var
  S: TStorage;
  Len: LongInt;
begin
  GetSockAddrArg(FFamily, Addr, S, Len, 'bind');
  AuditAddr('socket.bind', Self, Addr);
  if c_bind(TCSock(PtrInt(FFd)), @S, Len) < 0 then
    SetError;
end;

{ internal_connect }
function TPySocket.InternalConnect(const Addr: TSockAddress;
  Raising: Boolean): Integer;
const
  Callers: array[Boolean] of string = ('connect_ex', 'connect');
var
  S: TStorage;
  Len: LongInt;
  E: Integer;
  Wait: Boolean;
  Call: TConnectCall;
begin
  GetSockAddrArg(FFamily, Addr, S, Len, Callers[Raising]);
  AuditAddr('socket.connect', Self, Addr);
  { often done at once }
  if c_connect(TCSock(PtrInt(FFd)), @S, Len) = 0 then
    Exit(0);
  E := SockErrno;
  if E = SockEINTR then
    { interrupted: the system goes on connecting }
    Wait := FTimeout <> 0
  else
    { a socket with a time limit: wait for the end here }
    Wait := (FTimeout > 0) and (E = SOCK_INPROGRESS_ERR);
  if not Wait then
  begin
    if Raising then
      raise SockErrorOf(E);
    Exit(E);
  end;
  Call := TConnectCall.Create;
  try
    if Raising then
    begin
      CallEx(True, Call, True, FTimeout);
      Result := 0;
    end
    else
      Result := CallErr(True, Call, True, FTimeout);
  finally
    Call.Free;
  end;
end;

procedure TPySocket.Connect(const Addr: TSockAddress);
begin
  InternalConnect(Addr, True);
end;

function TPySocket.ConnectEx(const Addr: TSockAddress): Integer;
begin
  Result := InternalConnect(Addr, False);
end;

procedure TPySocket.RealClose;
var
  Fd: Integer;
begin
  Fd := FFd;
  if Fd <> BadFd then
  begin
    { first, so that a second call does nothing }
    FFd := BadFd;
    CloseSocketFd(Fd);
  end;
end;

procedure TPySocket.Close;
begin
  FClosed := True;
  { files made from the socket keep it open }
  if FIoRefs <= 0 then
    RealClose;
end;

{ _decref_socketios }
procedure TPySocket.DecRefSocketIOs(Stream: TSocketIO);
var
  I, J: Integer;
begin
  for I := 0 to High(FStreams) do
    { take the file out of the list }
    if FStreams[I] = Stream then
    begin
      for J := I to High(FStreams) - 1 do
        FStreams[J] := FStreams[J + 1];
      SetLength(FStreams, Length(FStreams) - 1);
      Break;
    end;
  if FIoRefs > 0 then
    Dec(FIoRefs);
  try
    { closed before, but this file kept it open }
    if FClosed then
      Close;
  finally
    { nobody has the object any more }
    if FReleased and (FIoRefs = 0) then
      Free;
  end;
end;

function TPySocket.Detach: Integer;
begin
  FClosed := True;
  Result := FFd;
  { the caller has to close the descriptor now }
  FFd := BadFd;
end;

function TPySocket.Dup: TPySocket;
var
  Fd: Integer;
begin
  Fd := DupSocketFd(FFd);
  try
    Result := TPySocket.CreateFd(Fd, FFamily, FKind, FProto);
  except
    CloseFdRaw(Fd);
    raise;
  end;
  { the copy waits as long as this one }
  Result.SetTimeout(GetTimeout);
end;

function TPySocket.Fileno: Integer;
begin
  Result := FFd;
end;

function TPySocket.GetBlocking: Boolean;
begin
  Result := FTimeout <> 0;
end;

procedure TPySocket.SetBlocking(Block: Boolean);
begin
  if Block then
    { -1 waits without a limit }
    FTimeout := -1
  else
    FTimeout := 0;
  InternalSetBlocking(Block);
end;

function TPySocket.GetTimeout: Double;
begin
  Result := TimeoutSeconds(FTimeout);
end;

procedure TPySocket.SetTimeout(const Seconds: Double);
begin
  FTimeout := ParseTimeout(Seconds);
  { with a limit the system must not wait itself }
  InternalSetBlocking(FTimeout < 0);
end;

function TPySocket.GetInheritable: Boolean;
{$IFDEF WINDOWS}
var
  Flags: LongWord;
begin
  if not c_GetHandleInformation(PtrUInt(PtrInt(FFd)), Flags) then
    raise PyWindowsError(GetLastOSError);
  Result := Flags and HANDLE_FLAG_INHERIT <> 0;
end;
{$ELSE}
var
  Flags: LongInt;
begin
  Flags := c_fcntl(FFd, F_GETFD, LongInt(0));
  if Flags = -1 then
    SetError;
  { the flag says the opposite }
  Result := Flags and FD_CLOEXEC = 0;
end;
{$ENDIF}

procedure TPySocket.SetInheritable(Inheritable: Boolean);
begin
  {$IFDEF WINDOWS}
  if not c_SetHandleInformation(PtrUInt(PtrInt(FFd)), HANDLE_FLAG_INHERIT,
    Ord(Inheritable)) then
    raise PyWindowsError(GetLastOSError);
  {$ELSE}
  if c_fcntl(FFd, F_SETFD, LongInt(Ord(not Inheritable))) = -1 then
    SetError;
  {$ENDIF}
end;

function TPySocket.GetSockName: TSockAddress;
var
  S: TStorage;
  Len: LongInt;
begin
  Len := SockAddrLen(FFamily);
  FillChar(S, SizeOf(S), 0);
  if c_getsockname(TCSock(PtrInt(FFd)), @S, @Len) < 0 then
    SetError;
  Result := MakeSockAddr(S, Len);
end;

function TPySocket.GetPeerName: TSockAddress;
var
  S: TStorage;
  Len: LongInt;
begin
  Len := SockAddrLen(FFamily);
  FillChar(S, SizeOf(S), 0);
  if c_getpeername(TCSock(PtrInt(FFd)), @S, @Len) < 0 then
    SetError;
  Result := MakeSockAddr(S, Len);
end;

function TPySocket.GetSockOpt(Level, OptName: Integer): Integer;
var
  Flag, Len: LongInt;
begin
  Flag := 0;
  Len := SizeOf(Flag);
  if c_getsockopt(TCSock(PtrInt(FFd)), Level, OptName, @Flag, @Len) < 0 then
    SetError;
  Result := Flag;
end;

function TPySocket.GetSockOptBytes(Level, OptName, BufLen: Integer):
  TByteArray;
var
  Len: LongInt;
begin
  Result := nil;
  { Python allows no more than that }
  if (BufLen <= 0) or (BufLen > 1024) then
    raise EPyOSError.Create('getsockopt buflen out of range');
  SetLength(Result, BufLen);
  Len := BufLen;
  if c_getsockopt(TCSock(PtrInt(FFd)), Level, OptName, @Result[0], @Len) < 0
  then
    SetError;
  { as much as the system gave }
  SetLength(Result, Len);
end;

procedure TPySocket.SetSockOpt(Level, OptName, Value: Integer);
var
  Flag: LongInt;
begin
  Flag := Value;
  if c_setsockopt(TCSock(PtrInt(FFd)), Level, OptName, @Flag, SizeOf(Flag))
    < 0 then
    SetError;
end;

procedure TPySocket.SetSockOpt(Level, OptName: Integer;
  const Value: TByteArray);
var
  Empty: Byte;
  P: Pointer;
begin
  Empty := 0;
  if Length(Value) > 0 then
    P := @Value[0]
  else
    { an address is needed even for no data }
    P := @Empty;
  if c_setsockopt(TCSock(PtrInt(FFd)), Level, OptName, P, Length(Value)) < 0
  then
    SetError;
end;

procedure TPySocket.SetSockOptNone(Level, OptName: Integer;
  OptLen: LongWord);
begin
  if c_setsockopt(TCSock(PtrInt(FFd)), Level, OptName, nil, LongInt(OptLen))
    < 0 then
    SetError;
end;

procedure TPySocket.Listen(Backlog: Integer);
begin
  if Backlog = BacklogDefault then
    Backlog := 128;              { min(SOMAXCONN, 128) }
  if Backlog < 0 then
    Backlog := 0;
  if c_listen(TCSock(PtrInt(FFd)), Backlog) < 0 then
    SetError;
end;

procedure TPySocket.Shutdown(How: Integer);
begin
  if c_shutdown(TCSock(PtrInt(FFd)), How) < 0 then
    SetError;
end;

{ ---- receiving ---- }

{ sock_recv_guts }
function TPySocket.RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
var
  Call: TRecvCall;
begin
  { nothing asked for, so do not wait }
  if Count = 0 then
    Exit(0);
  Call := TRecvCall.Create;
  try
    Call.Buf := Buf;
    Call.Count := Count;
    Call.Flags := Flags;
    CallEx(False, Call, False, FTimeout);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
end;

function TPySocket.Recv(BufSize: SizeInt; Flags: Integer): TByteArray;
var
  N: SizeInt;
begin
  Result := nil;
  if BufSize < 0 then
    raise EPyValueError.Create('negative buffersize in recv');
  SetLength(Result, BufSize);
  if BufSize = 0 then
    N := RecvBuf(nil, 0, Flags)
  else
    N := RecvBuf(@Result[0], BufSize, Flags);
  { as much as came }
  SetLength(Result, N);
end;

function TPySocket.RecvStr(BufSize: SizeInt; Flags: Integer): RawByteString;
var
  B: TByteArray;
begin
  B := Recv(BufSize, Flags);
  Result := BytesToRaw(B);
end;

function CheckInto(Have, NBytes: SizeInt; const What: string): SizeInt;
begin
  if NBytes < 0 then
    raise EPyValueError.Create('negative buffersize in ' + What);
  { 0 means the whole buffer }
  if NBytes = 0 then
    NBytes := Have;
  if Have < NBytes then
    if What = 'recv_into' then
      raise EPyValueError.Create('buffer too small for requested bytes')
    else
      raise EPyValueError.Create(
        'nbytes is greater than the length of the buffer');
  Result := NBytes;
end;

function TPySocket.RecvInto(var Buffer: TByteArray; NBytes: SizeInt;
  Flags: Integer): SizeInt;
begin
  NBytes := CheckInto(Length(Buffer), NBytes, 'recv_into');
  if NBytes = 0 then
    Result := RecvBuf(nil, 0, Flags)
  else
    Result := RecvBuf(@Buffer[0], NBytes, Flags);
end;

{ sock_recvfrom_guts }
function TPySocket.RecvFromBuf(Buf: PByte; Count: SizeInt; Flags: Integer;
  out Addr: TSockAddress): SizeInt;
var
  Call: TRecvFromCall;
  S: TStorage;
begin
  Call := TRecvFromCall.Create;
  try
    Call.AddrLen := SockAddrLen(FFamily);
    Call.Addr := @S;
    Call.Buf := Buf;
    Call.Count := Count;
    Call.Flags := Flags;
    CallEx(False, Call, False, FTimeout);
    Addr := MakeSockAddr(S, Call.AddrLen);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
end;

function TPySocket.RecvFrom(BufSize: SizeInt; out Addr: TSockAddress;
  Flags: Integer): TByteArray;
var
  N: SizeInt;
  Dummy: Byte;
begin
  Result := nil;
  if BufSize < 0 then
    raise EPyValueError.Create('negative buffersize in recvfrom');
  SetLength(Result, BufSize);
  if BufSize = 0 then
    { a packet is taken from the queue even without room for it }
    N := RecvFromBuf(@Dummy, 0, Flags, Addr)
  else
    N := RecvFromBuf(@Result[0], BufSize, Flags, Addr);
  { MSG_TRUNC may report more than was asked for }
  if N < BufSize then
    SetLength(Result, N);
end;

function TPySocket.RecvFromStr(BufSize: SizeInt; out Addr: TSockAddress;
  Flags: Integer): RawByteString;
var
  B: TByteArray;
begin
  B := RecvFrom(BufSize, Addr, Flags);
  Result := BytesToRaw(B);
end;

function TPySocket.RecvFromInto(var Buffer: TByteArray;
  out Addr: TSockAddress; NBytes: SizeInt; Flags: Integer): SizeInt;
var
  Dummy: Byte;
begin
  NBytes := CheckInto(Length(Buffer), NBytes, 'recvfrom_into');
  if NBytes = 0 then
    Result := RecvFromBuf(@Dummy, 0, Flags, Addr)
  else
    Result := RecvFromBuf(@Buffer[0], NBytes, Flags, Addr);
end;

{ ---- sending ---- }

function TPySocket.SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
var
  Call: TSendCall;
begin
  Call := TSendCall.Create;
  try
    Call.Buf := Buf;
    Call.Count := Count;
    Call.Flags := Flags;
    { one call; it may send only a part }
    CallEx(True, Call, False, FTimeout);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
end;

function DataPtr(const Data: TByteArray): PByte;
const
  Nothing: Byte = 0;
begin
  if Length(Data) = 0 then
    { the address of a byte that is never read }
    Result := @Nothing
  else
    Result := @Data[0];
end;

function TPySocket.Send(const Data: TByteArray; Flags: Integer): SizeInt;
begin
  Result := SendBuf(DataPtr(Data), Length(Data), Flags);
end;

function TPySocket.SendStr(const Data: RawByteString; Flags: Integer):
  SizeInt;
begin
  Result := SendBuf(PByte(PAnsiChar(Data)), Length(Data), Flags);
end;

procedure TPySocket.SendAllBuf(Buf: PByte; Count: SizeInt; Flags: Integer);
var
  Call: TSendCall;
  HasTimeout, Started: Boolean;
  Left, Deadline: Int64;
begin
  HasTimeout := FTimeout > 0;
  Left := FTimeout;
  Started := False;
  Deadline := 0;
  Call := TSendCall.Create;
  try
    repeat
      if HasTimeout then
      begin
        if Started then
          { the limit is for all parts together }
          Left := Deadline - MonotonicNs
        else
        begin
          Started := True;
          Deadline := DeadlineAfter(Left);
        end;
        if Left <= 0 then
          raise EPyTimeoutError.Create('timed out');
      end;
      Call.Buf := Buf;
      Call.Count := Count;
      Call.Flags := Flags;
      CallEx(True, Call, False, Left);
      { go on with the part that was not sent }
      Inc(Buf, Call.ResultValue);
      Dec(Count, Call.ResultValue);
    until Count <= 0;
  finally
    Call.Free;
  end;
end;

procedure TPySocket.SendAll(const Data: TByteArray; Flags: Integer);
begin
  SendAllBuf(DataPtr(Data), Length(Data), Flags);
end;

procedure TPySocket.SendAllStr(const Data: RawByteString; Flags: Integer);
begin
  SendAllBuf(PByte(PAnsiChar(Data)), Length(Data), Flags);
end;

function TPySocket.SendToBuf(Buf: PByte; Count: SizeInt;
  const Addr: TSockAddress; Flags: Integer): SizeInt;
var
  Call: TSendToCall;
  S: TStorage;
  Len: LongInt;
begin
  { the address in the form of the system }
  GetSockAddrArg(FFamily, Addr, S, Len, 'sendto');
  AuditAddr('socket.sendto', Self, Addr);
  Call := TSendToCall.Create;
  try
    Call.Buf := Buf;
    Call.Count := Count;
    Call.Flags := Flags;
    Call.Addr := @S;
    Call.AddrLen := Len;
    CallEx(True, Call, False, FTimeout);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
end;

function TPySocket.SendTo(const Data: TByteArray; const Addr: TSockAddress;
  Flags: Integer): SizeInt;
begin
  Result := SendToBuf(DataPtr(Data), Length(Data), Addr, Flags);
end;

function TPySocket.SendToStr(const Data: RawByteString;
  const Addr: TSockAddress; Flags: Integer): SizeInt;
begin
  Result := SendToBuf(PByte(PAnsiChar(Data)), Length(Data), Addr, Flags);
end;

{$IFDEF LINUX}
{ ---- sendmsg and recvmsg ---- }

function CmsgAligned(N: Int64): Int64; inline;
begin
  { the next multiple of the size of a word }
  Result := (N + CMSG_ALIGN - 1) and not Int64(CMSG_ALIGN - 1);
end;

function CmsgLen(Length: Int64): Int64;
begin
  { larger numbers do not fit into the C type }
  if (Length < 0) or (Length > SOCKLEN_T_LIMIT - CMSG_HDR) then
    raise EPyOverflowError.Create('CMSG_LEN() argument out of range');
  Result := CmsgAligned(CMSG_HDR) + Length;
end;

{ get_CMSG_SPACE; False when out of range }
function TryCmsgSpace(Length: Int64; out Space: Int64): Boolean;
begin
  Space := 0;
  if (Length < 0) or
    (Length > SOCKLEN_T_LIMIT - (CMSG_HDR + CMSG_ALIGN)) then
    Exit(False);
  { the head and the data, both rounded up }
  Space := CmsgAligned(CMSG_HDR) + CmsgAligned(Length);
  Result := Space <= SOCKLEN_T_LIMIT;
end;

function CmsgSpace(Length: Int64): Int64;
begin
  if not TryCmsgSpace(Length, Result) then
    raise EPyOverflowError.Create('CMSG_SPACE() argument out of range');
end;

function TPySocket.SendMsg(const Buffers: array of TByteArray;
  const AncData: array of TControlMessage; Flags: Integer;
  const Addr: TSockAddress): SizeInt;
var
  Msg: TMsgHdr;
  S: TStorage;
  Len: LongInt;
  Iov: array of TIoVec;
  Control: TByteArray;
  Total, Space: Int64;
  Hdr: PCmsgHdr;
  P: PByte;
  I: Integer;
  Call: TMsgCall;
begin
  FillChar(Msg, SizeOf(Msg), 0);
  if Addr.Shape <> asNone then
  begin
    GetSockAddrArg(FFamily, Addr, S, Len, 'sendmsg');
    Msg.Name := @S;
    Msg.NameLen := Len;
  end;
  AuditAddr('socket.sendmsg', Self, Addr);
  Iov := nil;
  Control := nil;
  SetLength(Iov, Length(Buffers));
  { the parts are sent as if they were one }
  for I := 0 to High(Buffers) do
  begin
    Iov[I].Base := DataPtr(Buffers[I]);
    Iov[I].Len := Length(Buffers[I]);
  end;
  Msg.IovLen := Length(Iov);
  if Length(Iov) > 0 then
    Msg.Iov := @Iov[0];
  { how much room the extra data needs }
  Total := 0;
  for I := 0 to High(AncData) do
  begin
    if not TryCmsgSpace(Length(AncData[I].Data), Space) then
      raise EPyOSError.Create('ancillary data item too large');
    Inc(Total, Space);
    if Total > SOCKLEN_T_LIMIT then
      raise EPyOSError.Create('too much ancillary data');
  end;
  if Length(AncData) > 0 then
  begin
    SetLength(Control, Total);
    FillChar(Control[0], Total, 0);
    Msg.Control := @Control[0];
    Msg.ControlLen := Total;
    P := @Control[0];
    for I := 0 to High(AncData) do
    begin
      { one block after the other: the head, then its data }
      Hdr := PCmsgHdr(P);
      Hdr^.Len := CmsgLen(Length(AncData[I].Data));
      Hdr^.Level := AncData[I].Level;
      Hdr^.Kind := AncData[I].Kind;
      if Length(AncData[I].Data) > 0 then
        Move(AncData[I].Data[0], P[CMSG_HDR], Length(AncData[I].Data));
      Inc(P, CmsgSpace(Length(AncData[I].Data)));
    end;
  end;
  Call := TMsgCall.Create;
  try
    Call.Msg := @Msg;
    Call.Flags := Flags;
    Call.Sending := True;
    CallEx(True, Call, False, FTimeout);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
end;

function TPySocket.SendMsg(const Buffers: array of TByteArray): SizeInt;
begin
  Result := SendMsg(Buffers, [], 0, NoAddr);
end;

{ sock_recvmsg_guts }
function TPySocket.DoRecvMsg(Iov: Pointer; IovCount: Integer;
  AncSize: SizeInt; Flags: Integer; out Anc: TControlMessages;
  out MsgFlags: Integer; out Addr: TSockAddress): SizeInt;
var
  Msg: TMsgHdr;
  S: TStorage;
  Room: LongInt;
  Control: TByteArray;
  Off, Left, DataLen: Int64;
  Hdr: PCmsgHdr;
  Call: TMsgCall;
begin
  Room := SockAddrLen(FFamily);
  FillChar(S, SizeOf(S), 0);
  FillChar(Msg, SizeOf(Msg), 0);
  if (AncSize < 0) or (AncSize > SOCKLEN_T_LIMIT) then
    raise EPyValueError.Create('invalid ancillary data buffer length');
  Control := nil;
  SetLength(Control, AncSize);
  Anc := nil;
  Msg.Name := @S;
  Msg.NameLen := Room;
  Msg.Iov := Iov;
  Msg.IovLen := IovCount;
  if AncSize > 0 then
    Msg.Control := @Control[0];
  { the system changes this to the length that it used }
  Msg.ControlLen := AncSize;
  Call := TMsgCall.Create;
  try
    Call.Msg := @Msg;
    Call.Flags := Flags;
    CallEx(False, Call, False, FTimeout);
    Result := Call.ResultValue;
  finally
    Call.Free;
  end;
  Off := 0;
  while Off + CMSG_HDR <= Int64(Msg.ControlLen) do
  begin
    Hdr := PCmsgHdr(@Control[Off]);
    { not a complete head: the end }
    if Hdr^.Len < CMSG_HDR then
      Break;
    DataLen := Int64(Hdr^.Len) - CMSG_HDR;
    Left := Int64(Msg.ControlLen) - Off - CMSG_HDR;
    { a truncated item gives what there is of it, and ends the list }
    if DataLen > Left then
      DataLen := Left;
    SetLength(Anc, Length(Anc) + 1);
    Anc[High(Anc)].Level := Hdr^.Level;
    Anc[High(Anc)].Kind := Hdr^.Kind;
    SetLength(Anc[High(Anc)].Data, DataLen);
    if DataLen > 0 then
      Move(Control[Off + CMSG_HDR], Anc[High(Anc)].Data[0], DataLen);
    if Int64(Hdr^.Len) - CMSG_HDR > Left then
      Break;
    Inc(Off, CmsgAligned(Hdr^.Len));
  end;
  MsgFlags := Msg.Flags;
  { an address of another kind may be shorter }
  if LongInt(Msg.NameLen) < Room then
    Room := Msg.NameLen;
  Addr := MakeSockAddr(S, Room);
end;

function TPySocket.RecvMsg(BufSize, AncBufSize: SizeInt; Flags: Integer;
  out AncData: TControlMessages; out MsgFlags: Integer;
  out Addr: TSockAddress): TByteArray;
var
  Iov: TIoVec;
  N: SizeInt;
begin
  Result := nil;
  if BufSize < 0 then
    raise EPyValueError.Create('negative buffer size in recvmsg()');
  SetLength(Result, BufSize);
  Iov.Base := DataPtr(Result);
  Iov.Len := BufSize;
  N := DoRecvMsg(@Iov, 1, AncBufSize, Flags, AncData, MsgFlags, Addr);
  if N < BufSize then
    SetLength(Result, N);
end;

function TPySocket.RecvMsgInto(const Buffers: array of TSockBuffer;
  AncBufSize: SizeInt; Flags: Integer; out AncData: TControlMessages;
  out MsgFlags: Integer; out Addr: TSockAddress): SizeInt;
var
  Iov: array of TIoVec;
  I: Integer;
  P: Pointer;
begin
  Iov := nil;
  SetLength(Iov, Length(Buffers));
  for I := 0 to High(Buffers) do
  begin
    { the parts are filled one after the other }
    Iov[I].Base := Buffers[I].Data;
    Iov[I].Len := Buffers[I].Count;
  end;
  P := nil;
  if Length(Iov) > 0 then
    P := @Iov[0];
  Result := DoRecvMsg(P, Length(Iov), AncBufSize, Flags, AncData, MsgFlags,
    Addr);
end;

function SendFds(Sock: TPySocket; const Buffers: array of TByteArray;
  const Fds: array of Integer): SizeInt;
var
  C: TControlMessage;
begin
  { the system makes copies of the descriptors for the other side }
  C.Level := SOL_SOCKET;
  C.Kind := SCM_RIGHTS;
  C.Data := nil;
  SetLength(C.Data, Length(Fds) * SizeOf(LongInt));
  if Length(Fds) > 0 then
    Move(Fds[0], C.Data[0], Length(C.Data));
  Result := Sock.SendMsg(Buffers, [C], 0, NoAddr);
end;

function RecvFds(Sock: TPySocket; BufSize: SizeInt; MaxFds: Integer;
  out Fds: TFdArray; out MsgFlags: Integer; out Addr: TSockAddress):
  TByteArray;
var
  Anc: TControlMessages;
  I, N, Old: Integer;
begin
  Fds := nil;
  { the room for the numbers is counted in bytes }
  Result := Sock.RecvMsg(BufSize, CmsgLen(Int64(MaxFds) * SizeOf(LongInt)), 0,
    Anc, MsgFlags, Addr);
  for I := 0 to High(Anc) do
    { other messages are left out }
    if (Anc[I].Level = SOL_SOCKET) and (Anc[I].Kind = SCM_RIGHTS) then
    begin
      N := Length(Anc[I].Data) div SizeOf(LongInt);
      Old := Length(Fds);
      SetLength(Fds, Old + N);
      if N > 0 then
        { behind the ones from the message before }
        Move(Anc[I].Data[0], Fds[Old], N * SizeOf(LongInt));
    end;
end;
{$ENDIF}

{$IFDEF WINDOWS}
procedure TPySocket.Ioctl(Control, Option: LongWord);
var
  Got: LongWord;
begin
  { the only two that Python knows }
  if (Control <> SIO_RCVALL) and (Control <> SIO_LOOPBACK_FAST_PATH) then
    raise EPyValueError.Create('invalid ioctl command ' +
      IntToStr(Control));
  if c_WSAIoctl(PtrUInt(PtrInt(FFd)), Control, @Option, SizeOf(Option), nil,
    { the size of the answer does not matter }
    0, Got, nil, nil) <> 0 then
    SetError;
end;

procedure TPySocket.IoctlKeepAlive(OnOff, KeepAliveTime,
  KeepAliveInterval: LongWord);
var
  Ka: array[0..2] of LongWord;
  Got: LongWord;
begin
  Ka[0] := OnOff;
  Ka[1] := KeepAliveTime;
  Ka[2] := KeepAliveInterval;
  if c_WSAIoctl(PtrUInt(PtrInt(FFd)), SIO_KEEPALIVE_VALS, @Ka, SizeOf(Ka),
    nil, 0, Got, nil, nil) <> 0 then
    SetError;
end;

function TPySocket.Share(ProcessId: LongWord): TByteArray;
begin
  Result := nil;
  SetLength(Result, SizeOf(TProtocolInfo));
  { the bytes tell another process how to make the same socket }
  if c_WSADuplicateSocketW(PtrUInt(PtrInt(FFd)), ProcessId, @Result[0]) <> 0
  then
    SetError;
end;

function FromShare(const Info: TByteArray): TPySocket;
var
  P: TProtocolInfo;
begin
  if Length(Info) <> SizeOf(P) then
    raise EPyValueError.Create('socket descriptor string has wrong size, ' +
      'should be ' + IntToStr(SizeOf(P)) + ' bytes.');
  Move(Info[0], P, SizeOf(P));
  { without the constructor, which would open a new one }
  Result := TPySocket(TPySocket.NewInstance);
  Result.FFd := BadFd;
  Result.InitObject(SocketFromInfo(P), P.AddressFamily, P.SocketType,
    P.Protocol);
end;
{$ENDIF}

{ ---- TStreamSocket ---- }

constructor TStreamSocket.Create(AStream: TStream);
begin
  FStream := AStream;
  { no real socket, so there is no descriptor }
  InitObject(BadFd, AF_INET, SOCK_STREAM, 0);
end;

destructor TStreamSocket.Destroy;
begin
  FreeAndNil(FStream);
  inherited Destroy;
end;

procedure TStreamSocket.NeedStream;
begin
  if FStream = nil then
    { closed: the usual error }
    raise PyOSError(PY_EBADF);
end;

procedure TStreamSocket.RealClose;
begin
  FreeAndNil(FStream);
end;

procedure TStreamSocket.Shutdown(How: Integer);
begin
  NeedStream;
end;

function TStreamSocket.RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
begin
  NeedStream;
  { a stream has no flags and no time limit }
  Result := FStream.Read(Buf^, Count);
end;

function TStreamSocket.SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
begin
  NeedStream;
  Result := FStream.Write(Buf^, Count);
end;

procedure TStreamSocket.SendAllBuf(Buf: PByte; Count: SizeInt;
  Flags: Integer);
begin
  NeedStream;
  if Count > 0 then
    { all of it, or an error }
    FStream.WriteBuffer(Buf^, Count);
end;

{ ---- makefile ---- }

function TPySocket.MakeFile(const Mode: string; Buffering: Integer;
  const Encoding: string; const Errors: string; const Newline: string):
  TIOBase;
var
  I: Integer;
  Reading, Writing, Binary: Boolean;
  RawMode, Enc: string;
  Raw: TSocketIO;
  Buffer: TBinaryIOBase;
  Text: TTextIOWrapper;
begin
  for I := 1 to Length(Mode) do
    { the letters may come in any order }
    if not (Mode[I] in ['r', 'w', 'b']) then
      raise EPyValueError.Create('invalid mode ' + PythonReprStr(Mode) +
        ' (only r, w, b allowed)');
  Writing := Pos('w', Mode) > 0;
  { without any letter the file is for reading }
  Reading := (Pos('r', Mode) > 0) or not Writing;
  Binary := Pos('b', Mode) > 0;
  RawMode := '';
  if Reading then
    RawMode := 'r';
  if Writing then
    RawMode := RawMode + 'w';
  if Buffering < 0 then
    { -1 means the usual size }
    Buffering := DEFAULT_BUFFER_SIZE;
  if (Buffering = 0) and not Binary then
    raise EPyValueError.Create('unbuffered streams must be binary');
  Raw := TSocketIO.Create(Self, RawMode);
  { no buffer: give out the bare file }
  if Buffering = 0 then
    Exit(Raw);
  try
    if Reading and Writing then
      Buffer := TBufferedRWPair.Create(Raw, Raw, Buffering)
    else if Reading then
      Buffer := TBufferedReader.Create(Raw, Buffering)
    else
      Buffer := TBufferedWriter.Create(Raw, Buffering);
  except
    { the constructor of the buffer has failed }
    Raw.Free;
    raise;
  end;
  if Binary then
    { bytes: no need for an encoding }
    Exit(Buffer);
  { the usual one when none is given }
  Enc := TextEncoding(Encoding);
  try
    Text := TTextIOWrapper.Create(Buffer, Enc, Errors, Newline);
  except
    Buffer.Free;
    raise;
  end;
  Text.SetMode(Mode);
  Result := Text;
end;

function TPySocket.MakeBinary(const Mode: string; Buffering: Integer):
  TBinaryIOBase;
var
  M: string;
begin
  M := Mode;
  if Pos('b', M) = 0 then
    M := M + 'b';
  Result := MakeFile(M, Buffering) as TBinaryIOBase;
end;

function TPySocket.MakeText(const Mode: string; const Encoding: string;
  const Errors: string; const Newline: string; Buffering: Integer):
  TTextIOWrapper;
begin
  if Pos('b', Mode) > 0 then
    raise EPyValueError.Create('MakeText takes no binary mode');
  Result := MakeFile(Mode, Buffering, Encoding, Errors, Newline)
    as TTextIOWrapper;
end;

constructor TSocketIO.Create(ASock: TPySocket; const AMode: string);
begin
  { the few modes that Python allows }
  if (AMode <> 'r') and (AMode <> 'w') and (AMode <> 'rw') and
    (AMode <> 'rb') and (AMode <> 'wb') and (AMode <> 'rwb') then
    raise EPyValueError.Create('invalid mode: ' + PythonReprStr(AMode));
  inherited Create;
  FMode := AMode;
  if Pos('b', FMode) = 0 then
    FMode := FMode + 'b';
  FReading := Pos('r', FMode) > 0;
  FWriting := Pos('w', FMode) > 0;
  FSock := ASock;
  { the socket stays open as long as there are files }
  Inc(FSock.FIoRefs);
  SetLength(FSock.FStreams, Length(FSock.FStreams) + 1);
  FSock.FStreams[High(FSock.FStreams)] := Self;
end;

destructor TSocketIO.Destroy;
var
  S: TPySocket;
begin
  { reached without Close only if the constructor failed }
  { cleared first, so that nothing is done twice }
  S := FSock;
  FSock := nil;
  if S <> nil then
    S.DecRefSocketIOs(Self);
  inherited Destroy;
end;

procedure TSocketIO.SockGone;
begin
  { the socket is gone before the file }
  FSock := nil;
end;

function TSocketIO.PyClass: string;
begin
  Result := 'socket.SocketIO';
end;

function TSocketIO.TryName(out AName, ARepr: string): Boolean;
begin
  { a file of a socket is named by its number }
  if (FSock = nil) or Closed then
    AName := '-1'
  else
    AName := IntToStr(FSock.Fileno);
  ARepr := AName;
  Result := True;
end;

function TSocketIO.TryMode(out AMode: string): Boolean;
begin
  AMode := FMode;
  Result := True;
end;

function TSocketIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckClosed;
  CheckReadable;
  { some bytes may be lost, so reading on is not allowed }
  if FTimeoutOccurred then
    raise EPyOSError.Create('cannot read from timed out object');
  try
    Result := FSock.RecvBuf(Buf, Count);
  except
    on E: EPyTimeoutError do
    begin
      FTimeoutOccurred := True;
      raise;
    end;
    on E: EPyOSError do
    begin
      { nothing there yet: None in Python }
      if E.HasErrno and ((E.Errno = PY_EAGAIN) or
        (E.Errno = PY_EWOULDBLOCK)) then
        Exit(IONone);
      raise;
    end;
  end;
end;

function TSocketIO.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckClosed;
  CheckWritable;
  try
    Result := FSock.SendBuf(Buf, Count);
  except
    on E: EPyOSError do
    begin
      { no room at the moment: None in Python }
      if E.HasErrno and ((E.Errno = PY_EAGAIN) or
        (E.Errno = PY_EWOULDBLOCK)) then
      begin
        FNoneErrno := PY_EAGAIN;
        Exit(IONone);
      end;
      raise;
    end;
  end;
end;

procedure NeedOpenSocket(IsOpen: Boolean);
begin
  if not IsOpen then
    raise EPyValueError.Create('I/O operation on closed socket.');
end;

function TSocketIO.Readable: Boolean;
begin
  NeedOpenSocket((FSock <> nil) and not Closed);
  Result := FReading;
end;

function TSocketIO.Writable: Boolean;
begin
  NeedOpenSocket((FSock <> nil) and not Closed);
  Result := FWriting;
end;

function TSocketIO.Seekable: Boolean;
begin
  NeedOpenSocket((FSock <> nil) and not Closed);
  Result := False;
end;

function TSocketIO.Fileno: PtrInt;
begin
  CheckClosed;
  NeedOpenSocket(FSock <> nil);
  Result := FSock.Fileno;
end;

procedure TSocketIO.Close;
var
  S: TPySocket;
begin
  if Closed then
    Exit;
  inherited Close;
  S := FSock;
  FSock := nil;
  { the socket may close now }
  if S <> nil then
    S.DecRefSocketIOs(Self);
end;

{ ---- sendfile ---- }

procedure TPySocket.CheckSendFileParams(AFile: TIOBase; Count: Int64);
var
  M: string;
begin
  M := 'b';
  { a file without a mode is taken as binary }
  if AFile.HasMode then
    M := AFile.Mode;
  if Pos('b', M) = 0 then
    raise EPyValueError.Create('file should be opened in binary mode');
  { the test of Python; packets need another way }
  if FKind and SOCK_STREAM = 0 then
    raise EPyValueError.Create(
      'only SOCK_STREAM type sockets are supported');
  if (Count <> CountNone) and (Count <= 0) then
    raise EPyValueError.Create('count must be a positive integer (got ' +
      IntToStr(Count) + ')');
end;

{$IFDEF LINUX}
{ sendfile() has no flag against SIGPIPE: hold the signal back and take
  it off again if this call raised it }
function QuietSendFile(OutFd, InFd: Integer; Offset: Int64; Count: PtrUInt):
  PtrInt;
var
  Pipe_, Old, Pending: TCSigSet;
  Had: Boolean;
  E: Integer;
  Zero: TClockSpec;
begin
  { a set with only this signal }
  c_sigemptyset(Pipe_);
  c_sigaddset(Pipe_, SIGPIPE);
  c_sigpending(Pending);
  { it may have been waiting before the call }
  Had := c_sigismember(Pending, SIGPIPE) = 1;
  c_pthread_sigmask(SIG_BLOCK, Pipe_, @Old);
  Result := c_sendfile(OutFd, InFd, @Offset, Count);
  E := SockErrno;
  { this call has raised it: take it away }
  if (Result < 0) and (E = PY_EPIPE) and not Had then
  begin
    Zero.Sec := 0;
    Zero.NSec := 0;
    c_sigtimedwait(Pipe_, nil, Zero);
  end;
  c_pthread_sigmask(SIG_SETMASK, Old, nil);
  { the calls in between may have changed it }
  SetSockErrno(E);
end;

{ _sendfile_use_sendfile; False stands for _GiveupOnSendfile }
function TPySocket.SendFileUseSendFile(AFile: TIOBase; Offset, Count: Int64;
  out Sent: Int64): Boolean;
var
  InFd: PtrInt;
  Info: BaseUnix.Stat;
  Block, Total, FileSize: Int64;
  N: PtrInt;
  R: Integer;
begin
  Sent := 0;
  CheckSendFileParams(AFile, Count);
  try
    { a file in memory has no descriptor }
    InFd := AFile.Fileno;
  except
    on E: EPyUnsupportedOperation do
      Exit(False);
    on E: EPyAttributeError do
      Exit(False);
  end;
  if fpFStat(InFd, Info) <> 0 then
    Exit(False);
  FileSize := Info.st_size;
  { nothing to send }
  if FileSize = 0 then
    Exit(True);
  if Count = CountNone then
    Block := FileSize
  else
    Block := Count;
  { not more than one GiB at a time }
  if Block > 1 shl 30 then
    Block := 1 shl 30;
  if FTimeout = 0 then
    raise EPyValueError.Create('non-blocking sockets are not supported');
  Total := 0;
  try
    while True do
    begin
      { wait until there is room }
      if FTimeout > 0 then
      begin
        repeat
          R := InternalSelect(True, FTimeout, False);
        until (R >= 0) or (SockErrno <> SockEINTR);
        if R = 1 then
          raise EPyTimeoutError.Create('timed out');
      end;
      { not more than the program asked for }
      if Count <> CountNone then
      begin
        if Count - Total < Block then
          Block := Count - Total;
        if Block <= 0 then
          Break;
      end;
      repeat
        { the system copies from the file to the socket }
        N := QuietSendFile(FFd, InFd, Offset, Block);
      until (N >= 0) or (SockErrno <> SockEINTR);
      if N < 0 then
      begin
        if SockErrno = PY_EAGAIN then
        begin
          if FTimeout < 0 then
            InternalSelect(True, -1, False);
          Continue;
        end;
        { nothing sent yet: the other way may still work }
        if Total = 0 then
          Exit(False);
        SetError;
      end;
      { the end of the file }
      if N = 0 then
        Break;
      Inc(Offset, N);
      Inc(Total, N);
    end;
    Sent := Total;
    Result := True;
  finally
    { the file stands behind the last byte that was sent }
    if Total > 0 then
      AFile.Seek(Offset);
  end;
end;
{$ENDIF}

{ _sendfile_use_send }
function TPySocket.SendFileUseSend(AFile: TIOBase; Offset, Count: Int64):
  Int64;
var
  Block, Total: Int64;
  Data: TByteArray;
  P, N: SizeInt;
begin
  CheckSendFileParams(AFile, Count);
  { waiting is needed here }
  if FTimeout = 0 then
    raise EPyValueError.Create('non-blocking sockets are not supported');
  if Offset <> 0 then
    AFile.Seek(Offset);
  if not (AFile is TBinaryIOBase) then
    raise EPyTypeError.Create(
      'memoryview: a bytes-like object is required, not ''str''');
  Block := 8192;
  if (Count <> CountNone) and (Count < Block) then
    Block := Count;
  Total := 0;
  try
    while True do
    begin
      if Count <> CountNone then
      begin
        if Count - Total < Block then
          Block := Count - Total;
        if Block <= 0 then
          Break;
      end;
      Data := TBinaryIOBase(AFile).Read(Block);
      if Length(Data) = 0 then
        Break;
      { the socket may take the piece in several steps }
      P := 0;
      while P < Length(Data) do
      begin
        try
          N := SendBuf(@Data[P], Length(Data) - P);
        except
          on E: EPyBlockingIOError do
            Continue;
        end;
        Inc(Total, N);
        Inc(P, N);
      end;
    end;
    Result := Total;
  finally
    { back to the last byte that was sent }
    if Total > 0 then
      AFile.Seek(Offset + Total);
  end;
end;

function TPySocket.SendFile(AFile: TIOBase; Offset: Int64; Count: Int64):
  Int64;
begin
  {$IFDEF LINUX}
  { the quick way first }
  if SendFileUseSendFile(AFile, Offset, Count, Result) then
    Exit;
  {$ENDIF}
  Result := SendFileUseSend(AFile, Offset, Count);
end;

function TPySocket.Repr: string;
var
  A: TSockAddress;

  procedure Show(const Name: string);
  begin
    { no address: show nothing }
    if (A.Shape = asNone) or ((A.Shape = asUnix) and (A.Path = '')) then
      Exit;
    Result := Result + ', ' + Name + '=' + AddrStr(A);
  end;

begin
  Result := '<' + PyClass;
  if FClosed then
    Result := Result + ' [closed]';
  Result := Result + ' fd=' + IntToStr(FFd) + ', family=' +
    IntToStr(FFamily) + ', type=' + IntToStr(FKind) + ', proto=' +
    IntToStr(FProto);
  if not FClosed then
  begin
    { it may not be bound or connected }
    try
      A := GetSockName;
      Show('laddr');
    except
      on E: EPyOSError do ;
    end;
    try
      A := GetPeerName;
      Show('raddr');
    except
      on E: EPyOSError do ;
    end;
  end;
  Result := Result + '>';
end;

{ ---- module functions ---- }

procedure SetDefaultTimeout(const Seconds: Double);
begin
  { for all sockets made from now on }
  DefaultTimeout := ParseTimeout(Seconds);
end;

function GetDefaultTimeout: Double;
begin
  Result := TimeoutSeconds(DefaultTimeout);
end;

function GetHostName: string;
{$IFDEF WINDOWS}
var
  Buf: UnicodeString;
  Size: LongWord;
begin
  PyAudit.AuditEvent('socket.gethostname', []);
  Buf := '';
  SetLength(Buf, 1024);
  Size := 1024;
  if not c_GetComputerNameExW(ComputerNamePhysicalDnsHostname,
    PWideChar(Buf), Size) then
    raise PyWindowsError(GetLastOSError);
  { without the zero byte at the end }
  SetLength(Buf, Size);
  Result := string(UTF8Encode(Buf));
end;
{$ELSE}
var
  Buf: array[0..1023] of AnsiChar;
begin
  PyAudit.AuditEvent('socket.gethostname', []);
  Buf[0] := #0;
  if c_gethostname(@Buf[0], SizeOf(Buf) - 1) < 0 then
    SetError;
  { a long name may come without its end }
  Buf[SizeOf(Buf) - 1] := #0;
  Result := string(AnsiString(PAnsiChar(@Buf[0])));
end;

procedure SetHostName(const Name: string);
begin
  PyAudit.AuditEvent('socket.sethostname', [Name]);
  if c_sethostname(PAnsiChar(Name), Length(Name)) <> 0 then
    SetError;
end;
{$ENDIF}

{ the "et" argument with the idna codec }
function IdnaArg(const Name, Caller: string): RawByteString;
begin
  Result := IdnaBytes(Name);
  if Pos(#0, Result) > 0 then
    raise EPyTypeError.Create(Caller + '() argument 1 must be encoded ' +
      'string without null bytes, not str');
end;

function GetHostByName(const Name: string): string;
var
  S: TStorage;
  N: RawByteString;
begin
  N := IdnaArg(Name, 'gethostbyname');
  PyAudit.AuditEvent('socket.gethostbyname', [Name]);
  { only the first address }
  SetIpAddr(N, S, 16, AF_INET);
  Result := AddrText(AF_INET, @S.InAddr);
end;

{ sock_decode_hostname }
function HostText(P: PAnsiChar): string;
begin
  {$IFDEF WINDOWS}
  Result := string(UTF8Encode(UnicodeString(AnsiString(P))));
  {$ELSE}
  Result := string(AnsiString(P));
  {$ENDIF}
end;

{ gethost_common }
function HostEntValue(H: PHostEntRec; Af, HErr: Integer): THostEnt;
var
  I: Integer;
  Text: string;
begin
  Result.Name := '';
  Result.Aliases := nil;
  Result.Addresses := nil;
  { not found }
  if H = nil then
    SetHError(HErr);
  if H^.AddrType <> Af then
    raise PyOSError(PY_EAFNOSUPPORT);
  I := 0;
  { the other names }
  if H^.Aliases <> nil then
    while H^.Aliases^[I] <> nil do
    begin
      SetLength(Result.Aliases, I + 1);
      Result.Aliases[I] := string(AnsiString(H^.Aliases^[I]));
      Inc(I);
    end;
  I := 0;
  { the addresses }
  while H^.AddrList^[I] <> nil do
  begin
    Text := AddrText(Af, H^.AddrList^[I]);
    SetLength(Result.Addresses, I + 1);
    Result.Addresses[I] := Text;
    Inc(I);
  end;
  Result.Name := HostText(H^.Name);
end;

function GetHostByNameEx(const Name: string): THostEnt;
var
  S: TStorage;
  N: RawByteString;
  H: PHostEntRec;
  {$IFDEF LINUX}
  Rec: THostEntRec;
  Buf: array[0..2047] of QWord;
  E: LongInt;
  {$ENDIF}
begin
  N := IdnaArg(Name, 'gethostbyname_ex');
  PyAudit.AuditEvent('socket.gethostbyname', [Name]);
  SetIpAddr(N, S, SizeOf(S), AF_INET);
  {$IFDEF LINUX}
  H := nil;
  { this form does not share its result with other threads }
  c_gethostbyname_r(PAnsiChar(N), @Rec, @Buf[0], SizeOf(Buf) - 1, H, @E);
  Result := HostEntValue(H, S.Family, c_h_errno^);
  {$ELSE}
  H := c_gethostbyname(PAnsiChar(N));
  Result := HostEntValue(H, S.Family, SockErrno);
  {$ENDIF}
end;

function GetHostByAddr(const Name: string): THostEnt;
var
  S: TStorage;
  N: RawByteString;
  H: PHostEntRec;
  P: Pointer;
  Len: LongInt;
  {$IFDEF LINUX}
  Rec: THostEntRec;
  Buf: array[0..2047] of QWord;
  E: LongInt;
  {$ENDIF}
begin
  N := IdnaArg(Name, 'gethostbyaddr');
  PyAudit.AuditEvent('socket.gethostbyaddr', [Name]);
  { the text becomes a number first }
  SetIpAddr(N, S, SizeOf(S), AF_UNSPEC);
  if S.Family = AF_INET then
  begin
    P := @S.InAddr;
    Len := 4;
  end
  else
  begin
    P := @S.In6Addr;
    Len := 16;
  end;
  {$IFDEF LINUX}
  H := nil;
  c_gethostbyaddr_r(P, Len, S.Family, @Rec, @Buf[0], SizeOf(Buf) - 1, H, @E);
  Result := HostEntValue(H, S.Family, c_h_errno^);
  {$ELSE}
  H := c_gethostbyaddr(P, Len, S.Family);
  Result := HostEntValue(H, S.Family, SockErrno);
  {$ENDIF}
end;

function GetFqdn(const Name: string): string;
var
  H: THostEnt;
  I: Integer;
begin
  Result := Trim(Name);
  { these stand for this computer }
  if (Result = '') or (Result = '0.0.0.0') or (Result = '::') then
    Result := GetHostName;
  try
    H := GetHostByAddr(Result);
  except
    { not known: the name as it is }
    on E: EPyOSError do
      Exit;
  end;
  { the first name with a point is a full one }
  if Pos('.', H.Name) > 0 then
    Exit(H.Name);
  for I := 0 to High(H.Aliases) do
    if Pos('.', H.Aliases[I]) > 0 then
      Exit(H.Aliases[I]);
  Result := H.Name;
end;

function OptPtr(const S: string): PAnsiChar;
begin
  { a missing text is nil for the library }
  if S = '' then
    Result := nil
  else
    Result := PAnsiChar(S);
end;

function GetServByName(const Name: string; const Proto: string): Integer;
var
  P: PServEntRec;
begin
  if Proto = '' then
    { None }
    PyAudit.AuditEvent('socket.getservbyname', [Name, nil])
  else
    PyAudit.AuditEvent('socket.getservbyname', [Name, Proto]);
  P := c_getservbyname(PAnsiChar(Name), OptPtr(Proto));
  if P = nil then
    raise EPyOSError.Create('service/proto not found');
  { the number comes in the order of the network }
  Result := NtoS(Word(P^.Port and $FFFF));
end;

function GetServByPort(Port: Integer; const Proto: string): string;
var
  P: PServEntRec;
begin
  if (Port < 0) or (Port > $FFFF) then
    raise EPyOverflowError.Create('getservbyport: port must be 0-65535.');
  if Proto = '' then
    PyAudit.AuditEvent('socket.getservbyport', [Port, nil])
  else
    PyAudit.AuditEvent('socket.getservbyport', [Port, Proto]);
  { 0 is allowed here and will not be found }
  P := c_getservbyport(NtoS(Word(Port)), OptPtr(Proto));
  if P = nil then
    raise EPyOSError.Create('port/proto not found');
  Result := string(AnsiString(P^.Name));
end;

function GetProtoByName(const Name: string): Integer;
var
  P: PProtoEntRec;
begin
  P := c_getprotobyname(PAnsiChar(Name));
  if P = nil then
    raise EPyOSError.Create('protocol not found');
  Result := P^.Proto;
end;

function DoGetAddrInfo(Host: PAnsiChar; const Service: string; Family, Kind,
  Proto, Flags: Integer): TAddrInfoArray;
var
  Hints: TAddrInfoRec;
  Res, P: PAddrInfoRec;
  S: TStorage;
  E, N: Integer;
begin
  Result := nil;
  if Pos(#0, Service) > 0 then
    raise EPyValueError.Create(
      'getaddrinfo() port must not contain null characters');
  FillChar(Hints, SizeOf(Hints), 0);
  { what the caller wants to have }
  Hints.Family := Family;
  Hints.SockType := Kind;
  Hints.Protocol := Proto;
  Hints.Flags := Flags;
  Res := nil;
  E := c_getaddrinfo(Host, OptPtr(Service), @Hints, Res);
  if E <> 0 then
    SetGaiError(E);
  try
    P := Res;
    { the results are linked to a list }
    while P <> nil do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Family := P^.Family;
      Result[N].Kind := P^.SockType;
      Result[N].Proto := P^.Protocol;
      if P^.CanonName <> nil then
        Result[N].CanonName := string(AnsiString(P^.CanonName));
      FillChar(S, SizeOf(S), 0);
      { a copy, as the list is freed below }
      Move(P^.Addr^, S, P^.AddrLen);
      Result[N].Addr := MakeSockAddr(S, P^.AddrLen);
      P := P^.Next;
    end;
  finally
    c_freeaddrinfo(Res);
  end;
end;

{ PortIsText: the caller gave the port as a str }
function NamedAddrInfo(const Host, Service: string; PortIsText: Boolean;
  Family, Kind, Proto, Flags: Integer): TAddrInfoArray;
var
  H: RawByteString;
begin
  H := IdnaBytes(Host);
  if Pos(#0, H) > 0 then
    raise EPyValueError.Create(
      'getaddrinfo() host must not contain null characters');
  if PortIsText then
    PyAudit.AuditEvent('socket.getaddrinfo', [Host, Service, Family, Kind,
      Proto])
  else
    PyAudit.AuditEvent('socket.getaddrinfo', [Host, StrToInt(Service),
      Family, Kind, Proto]);
  Result := DoGetAddrInfo(PAnsiChar(H), Service, Family, Kind, Proto, Flags);
end;

function GetAddrInfo(const Host, Service: string; Family: Integer;
  Kind: Integer; Proto: Integer; Flags: Integer): TAddrInfoArray;
begin
  Result := NamedAddrInfo(Host, Service, True, Family, Kind, Proto, Flags);
end;

function GetAddrInfo(const Host: string; Port: Integer; Family: Integer;
  Kind: Integer; Proto: Integer; Flags: Integer): TAddrInfoArray;
begin
  { the port as text, as the library wants it }
  Result := NamedAddrInfo(Host, IntToStr(Port), False, Family, Kind, Proto,
    Flags);
end;

function GetAddrInfoAny(const Service: string; Family: Integer;
  Kind: Integer; Proto: Integer; Flags: Integer): TAddrInfoArray;
begin
  { without a host: any address of this computer }
  PyAudit.AuditEvent('socket.getaddrinfo', [nil, Service, Family, Kind,
    Proto]);
  Result := DoGetAddrInfo(nil, Service, Family, Kind, Proto, Flags);
end;

procedure GetNameInfo(const Addr: TSockAddress; Flags: Integer;
  out Host, Service: string);
var
  Hints: TAddrInfoRec;
  Res: PAddrInfoRec;
  E: Integer;
  HBuf: array[0..NI_MAXHOST - 1] of AnsiChar;
  PBuf: array[0..NI_MAXSERV - 1] of AnsiChar;
  P: AnsiString;
begin
  if not (Addr.Shape in [asInet, asInet6]) then
    raise EPyTypeError.Create('getnameinfo() argument 1 must be a tuple');
  if Addr.FlowInfo > $FFFFF then
    raise EPyOverflowError.Create(
      'getnameinfo(): flowinfo must be 0-1048575.');
  if PyAudit.Auditing then
    PyAudit.AuditEvent('socket.getnameinfo', [AddrRepr(Addr)]);
  P := IntToStr(Addr.Port);
  FillChar(Hints, SizeOf(Hints), 0);
  Hints.SockType := SOCK_DGRAM;
  { the host must be a number already }
  Hints.Flags := AI_NUMERICHOST;
  Res := nil;
  E := c_getaddrinfo(PAnsiChar(Addr.Host), PAnsiChar(P), @Hints, Res);
  if E <> 0 then
    SetGaiError(E);
  try
    { a number gives only one }
    if Res^.Next <> nil then
      raise EPyOSError.Create('sockaddr resolved to multiple addresses');
    if Res^.Family = AF_INET then
    begin
      if Addr.Shape <> asInet then
        raise EPyOSError.Create('IPv4 sockaddr must be 2 tuple');
    end
    else if Res^.Family = AF_INET6 then
    begin
      { these are not in the text of the address }
      Res^.Addr^.In6Flow := NtoBE(Addr.FlowInfo);
      Res^.Addr^.In6Scope := Addr.ScopeId;
    end;
    HBuf[0] := #0;
    PBuf[0] := #0;
    E := c_getnameinfo(Res^.Addr, Res^.AddrLen, @HBuf[0], SizeOf(HBuf),
      @PBuf[0], SizeOf(PBuf), Flags);
    if E <> 0 then
      SetGaiError(E);
    Host := HostText(@HBuf[0]);
    Service := string(AnsiString(PAnsiChar(@PBuf[0])));
  finally
    c_freeaddrinfo(Res);
  end;
end;

procedure NoNul(const S: string);
begin
  { the C functions would stop at it }
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null character');
end;

function InetAton(const Address: string): TByteArray;
{$IFDEF WINDOWS}
var
  A: LongWord;
{$ENDIF}
begin
  Result := nil;
  NoNul(Address);
  SetLength(Result, 4);
  {$IFDEF WINDOWS}
  { the library uses the same number for an error }
  if Address = '255.255.255.255' then
    A := $FFFFFFFF
  else
  begin
    A := c_inet_addr(PAnsiChar(Address));
    if A = $FFFFFFFF then
      raise EPyOSError.Create(
        'illegal IP address string passed to inet_aton');
  end;
  Move(A, Result[0], 4);
  {$ELSE}
  if c_inet_aton(PAnsiChar(Address), @Result[0]) = 0 then
    raise EPyOSError.Create('illegal IP address string passed to inet_aton');
  {$ENDIF}
end;

function InetNtoa(const Packed_: TByteArray): string;
begin
  if Length(Packed_) <> 4 then
    raise EPyOSError.Create('packed IP wrong length for inet_ntoa');
  Result := Format('%d.%d.%d.%d', [Packed_[0], Packed_[1], Packed_[2],
    Packed_[3]]);
end;

function InetPton(Family: Integer; const Address: string): TByteArray;
var
  Buf: array[0..15] of Byte;
  R: LongInt;
begin
  Result := nil;
  NoNul(Address);
  R := c_inet_pton(Family, PAnsiChar(Address), @Buf[0]);
  { the family is not known }
  if R < 0 then
    {$IFDEF WINDOWS}
    raise PyOSError(SockErrno);
    {$ELSE}
    SetError;
    {$ENDIF}
  { the text is no address }
  if R = 0 then
    raise EPyOSError.Create('illegal IP address string passed to inet_pton');
  if Family = AF_INET then
    SetLength(Result, 4)
  else if Family = AF_INET6 then
    SetLength(Result, 16)
  else
    raise EPyOSError.Create('unknown address family');
  Move(Buf[0], Result[0], Length(Result));
end;

function InetNtop(Family: Integer; const Packed_: TByteArray): string;
begin
  if (Family <> AF_INET) and (Family <> AF_INET6) then
    raise EPyValueError.Create('unknown address family ' +
      IntToStr(Family));
  if ((Family = AF_INET) and (Length(Packed_) <> 4)) or
    ((Family = AF_INET6) and (Length(Packed_) <> 16)) then
    raise EPyValueError.Create(
      'invalid length of packed IP address string');
  Result := AddrText(Family, @Packed_[0]);
end;

function Swap16(X: Int64; const Name: string): Integer;
begin
  { the same checks for both directions }
  if X < 0 then
    raise EPyOverflowError.Create(Name + ': can''t convert negative Python ' +
      'int to C 16-bit unsigned integer');
  if X > $FFFF then
    raise EPyOverflowError.Create(Name + ': Python int too large to convert ' +
      'to C 16-bit unsigned integer');
  { swapping twice gives the number back, so both ways are the same }
  Result := NtoS(Word(X));
end;

function Swap32(X: Int64): LongWord;
begin
  if X < 0 then
    raise EPyOverflowError.Create(
      'can''t convert negative value to unsigned int');
  if X > $FFFFFFFF then
    raise EPyOverflowError.Create(
      {$IFDEF WINDOWS}
      'Python int too large to convert to C unsigned long'
      {$ELSE}
      'int larger than 32 bits'
      {$ENDIF});
  Result := NtoBE(LongWord(X));
end;

function Htons(X: Int64): Integer;
begin
  Result := Swap16(X, 'htons');
end;

function Ntohs(X: Int64): Integer;
begin
  Result := Swap16(X, 'ntohs');
end;

function Htonl(X: Int64): LongWord;
begin
  Result := Swap32(X);
end;

function Ntohl(X: Int64): LongWord;
begin
  Result := Swap32(X);
end;

function IfNameIndex: TIfNameArray;
{$IFDEF WINDOWS}
var
  T: PIfTable;
  R, I: Integer;
  Buf: array[0..256] of WideChar;
begin
  Result := nil;
  R := c_GetIfTable2Ex(MibIfTableRaw, T);
  if R <> 0 then
    raise PyWindowsError(R);
  try
    for I := 0 to Integer(T^.Count) - 1 do
    begin
      Buf[0] := #0;
      R := c_ConvertInterfaceLuidToNameW(@T^.Rows[I].Luid, @Buf[0],
        Length(Buf));
      if R <> 0 then
        raise PyWindowsError(R);
      SetLength(Result, I + 1);
      Result[I].Index := T^.Rows[I].Index;
      Result[I].Name := string(UTF8Encode(UnicodeString(
        PWideChar(@Buf[0]))));
    end;
  finally
    c_FreeMibTable(T);
  end;
end;
{$ELSE}
var
  P: PIfNameRecs;
  I: Integer;
begin
  Result := nil;
  P := c_if_nameindex;
  if P = nil then
    SetError;
  I := 0;
  { the list ends with the number 0 }
  while P^[I].Index <> 0 do
  begin
    SetLength(Result, I + 1);
    Result[I].Index := P^[I].Index;
    Result[I].Name := string(AnsiString(P^[I].Name));
    Inc(I);
  end;
  c_if_freenameindex(P);
end;
{$ENDIF}

function IfNameToIndex(const Name: string): LongWord;
begin
  if Pos(#0, Name) > 0 then
    raise EPyValueError.Create('embedded null byte');
  { 0 is never the number of an interface }
  Result := c_if_nametoindex(PAnsiChar(Name));
  if Result = 0 then
    raise EPyOSError.Create('no interface with this name');
end;

function IfIndexToName(Index: Int64): string;
var
  Buf: array[0..256] of AnsiChar;
begin
  if Index < 0 then
    raise EPyOverflowError.Create(
      'can''t convert negative value to unsigned int');
  if Index > $FFFFFFFF then
    raise EPyOverflowError.Create('index is too large');
  Buf[0] := #0;
  if c_if_indextoname(LongWord(Index), @Buf[0]) = nil then
    {$IFDEF WINDOWS}
    raise PyOSError(ENXIO);
    {$ELSE}
    SetError;
    {$ENDIF}
  Result := string(AnsiString(PAnsiChar(@Buf[0])));
end;

function FromFd(Fd, Family, Kind: Integer; Proto: Integer): TPySocket;
var
  NewFd: Integer;
begin
  { the new object has a descriptor of its own }
  NewFd := DupSocketFd(Fd);
  try
    Result := TPySocket.CreateFd(NewFd, Family, Kind, Proto);
  except
    CloseFdRaw(NewFd);
    raise;
  end;
end;

procedure FallbackSocketPair(out A, B: TPySocket; Family: Integer;
  Kind: Integer; Proto: Integer);
var
  Host: string;
  L, C, S: TPySocket;
  Addr, SA, SB: TSockAddress;
begin
  A := nil;
  B := nil;
  if Family = AF_INET then
    Host := '127.0.0.1'
  else if Family = AF_INET6 then
    Host := '::1'
  else
    raise EPyValueError.Create(
      'Only AF_INET and AF_INET6 socket address families are supported');
  if Kind <> SOCK_STREAM then
    raise EPyValueError.Create('Only SOCK_STREAM socket type is supported');
  if Proto <> 0 then
    raise EPyValueError.Create('Only protocol zero is supported');
  C := nil;
  S := nil;
  L := TPySocket.Create(Family, Kind, Proto);
  try
    try
      { connect two sockets over this computer itself }
      Addr := InetAddr(Host, 0);
      L.Bind(Addr);
      L.Listen;
      Addr := L.GetSockName;
      C := TPySocket.Create(Family, Kind, Proto);
      C.SetBlocking(False);
      try
        { it goes on in the background, as nobody accepts yet }
        C.Connect(Addr);
      except
        on E: EPyBlockingIOError do ;
        on E: EPyInterruptedError do ;
      end;
      C.SetBlocking(True);
      S := L.Accept;
    finally
      L.Free;
    end;
    { another program could have connected in between }
    SA := S.GetSockName;
    SB := C.GetPeerName;
    { the same address on both sides says nothing, so compare the others }
    if SameAddr(SA, SB) then
    begin
      SA := C.GetSockName;
      SB := S.GetPeerName;
    end;
    if not SameAddr(SA, SB) then
      raise EPyConnectionError.Create('Unexpected peer connection');
  except
    S.Free;
    C.Free;
    raise;
  end;
  A := S;
  B := C;
end;

procedure SocketPair(out A, B: TPySocket; Family: Integer; Kind: Integer;
  Proto: Integer);
{$IFDEF WINDOWS}
begin
  if Family = -1 then
    Family := AF_INET;
  FallbackSocketPair(A, B, Family, Kind, Proto);
end;
{$ELSE}
var
  Sv: array[0..1] of LongInt;
begin
  A := nil;
  B := nil;
  if Family = -1 then
    Family := AF_UNIX;
  { the system makes both at once }
  if c_socketpair(Family, Kind or SOCK_CLOEXEC, Proto, @Sv[0]) < 0 then
    SetError;
  try
    A := TPySocket.CreateFd(Sv[0], Family, Kind, Proto);
    { the object closes this one now }
    Sv[0] := BadFd;
    B := TPySocket.CreateFd(Sv[1], Family, Kind, Proto);
  except
    if Sv[0] <> BadFd then
      c_close(Sv[0]);
    c_close(Sv[1]);
    FreeAndNil(A);
    raise;
  end;
end;
{$ENDIF}

function CreateConnection(const Host: string; Port: Integer;
  const Timeout: Double; AllErrors: Boolean): TPySocket;
begin
  Result := CreateConnectionFrom(Host, Port, NoAddr, Timeout, AllErrors);
end;

function CreateConnectionFrom(const Host: string; Port: Integer;
  const Source: TSockAddress; const Timeout: Double; AllErrors: Boolean):
  TPySocket;
var
  List: TAddrInfoArray;
  I, N: Integer;
  S: TPySocket;
  Last: Exception;
  All: string;
begin
  { a name can have several addresses }
  List := GetAddrInfo(Host, Port, 0, SOCK_STREAM);
  Last := nil;
  All := '';
  N := 0;
  { take the first one that answers }
  for I := 0 to High(List) do
  begin
    S := nil;
    try
      S := TPySocket.Create(List[I].Family, List[I].Kind, List[I].Proto);
      if Timeout <> TimeoutDefault then
        S.SetTimeout(Timeout);
      if Source.Shape <> asNone then
        S.Bind(Source);
      S.Connect(List[I].Addr);
      { the errors before it do not matter any more }
      Last.Free;
      Exit(S);
    except
      on E: EPyOSError do
      begin
        S.Free;
        Last.Free;
        { keep the error for the end }
        Last := Exception(AcquireExceptionObject);
        Inc(N);
        All := All + #10 + EPyError(Last).PyName + ': ' + Last.Message;
      end;
      { another kind of error ends the search }
      on E: Exception do
      begin
        S.Free;
        Last.Free;
        raise;
      end;
    end;
  end;
  if Last = nil then
    raise EPyOSError.Create('getaddrinfo returns an empty list');
  { all errors in one message }
  if AllErrors then
  begin
    Last.Free;
    if N = 1 then
      raise EPyOSError.Create(
        'create_connection failed (1 sub-exception)' + All);
    raise EPyOSError.Create('create_connection failed (' + IntToStr(N) +
      ' sub-exceptions)' + All);
  end;
  raise Last;
end;

function HasDualstackIPv6: Boolean;
var
  S: TPySocket;
begin
  try
    S := TPySocket.Create(AF_INET6, SOCK_STREAM);
    try
      { if this is allowed, one socket can serve both kinds }
      S.SetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY, 0);
    finally
      S.Free;
    end;
    Result := True;
  except
    on E: EPyOSError do
      Result := False;
  end;
end;

function CreateServer(const Addr: TSockAddress; Family: Integer;
  Backlog: Integer; ReusePort: Boolean; DualstackIPv6: Boolean): TPySocket;
var
  S: TPySocket;
begin
  {$IFDEF WINDOWS}
  if ReusePort then
    raise EPyValueError.Create('SO_REUSEPORT not supported on this platform');
  {$ENDIF}
  if DualstackIPv6 then
  begin
    if not HasDualstackIPv6 then
      raise EPyValueError.Create(
        'dualstack_ipv6 not supported on this platform');
    if Family <> AF_INET6 then
      raise EPyValueError.Create('dualstack_ipv6 requires AF_INET6 family');
  end;
  S := TPySocket.Create(Family, SOCK_STREAM);
  try
    {$IFDEF LINUX}
    try
      { allows a new start while old connections are still ending }
      S.SetSockOpt(SOL_SOCKET, SO_REUSEADDR, 1);
    except
      on E: EPyOSError do ;
    end;
    if ReusePort and ((Family = AF_INET) or (Family = AF_INET6)) then
      S.SetSockOpt(SOL_SOCKET, SO_REUSEPORT, 1);
    {$ENDIF}
    if Family = AF_INET6 then
      { without this the result would depend on the system }
      S.SetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY, Ord(not DualstackIPv6));
    try
      S.Bind(Addr);
    except
      on E: EPyOSError do
        if E.HasErrno then
          { the same error with the address in its text }
          raise PyOSErrorText(E.Errno, E.StrError +
            ' (while attempting to bind on address ' + AddrRepr(Addr) + ')')
        else
          raise EPyOSError.Create('[Errno None] None (while attempting to ' +
            'bind on address ' + AddrRepr(Addr) + ')');
    end;
    S.Listen(Backlog);
  except
    S.Free;
    raise;
  end;
  Result := S;
end;

{$IFDEF WINDOWS}
var
  WsaInfo: TWsaData;

initialization
  { the library of Windows must be started first }
  c_WSAStartup($0202, WsaInfo);

finalization
  c_WSACleanup;
{$ENDIF}

end.
