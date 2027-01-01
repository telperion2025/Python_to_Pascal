unit Ssl;

{ Ssl - Free Pascal port of Python's ssl module over OpenSSL.

  Translated from CPython 3.12 Lib/ssl.py, Modules/_ssl.c,
  Modules/_ssl/cert.c and Modules/_ssl/debughelpers.c: contexts, TLS
  sockets (a TPySocket of SocketX), TLS over memory buffers, certificate
  decoding, sessions, ALPN, SNI, client certificates and post-handshake
  authentication, the message and key-log callbacks, and the Windows
  certificate stores.

  OpenSSL 1.1.1 or later is loaded when it is first needed (libssl.so.3
  or .1.1, libssl-3-x64.dll and so on; UseSslLibraries names other
  files). Without one every call raises EPyImportError, and SslAvailable
  is False. On Linux, loading it makes the process ignore SIGPIPE if no
  handler is set, as a Python process does, because OpenSSL writes to
  sockets with write().

  Adaptations:
  - Objects have owners instead of reference counts. A context must
    outlive its sockets, objects and sessions. WrapSocket detaches the
    socket it is given, as in Python; that (now empty) object still
    belongs to the caller. GetSession gives a new object to free.
  - An empty string is None for file names, passwords given as text, and
    server_hostname. LoadVerifyData is load_verify_locations(cadata=)
    with bytes.
  - getpeercert() is a TSSLCert record: State tells None, the empty dict
    of an unverified certificate and a decoded one apart. CertRepr is
    repr() of the Python value.
  - An SNI callback answers SniOk (None) or the number of an alert. If it
    raises, the exception goes to SslUnraisableHook, which takes the place
    of sys.unraisablehook and prints it, and the handshake fails.
  - Exceptions are PyErrors classes; ESSLError has the reason, library,
    verify_code and verify_message attributes. The line numbers in the
    messages are those of CPython 3.12.3.
  - Warnings go through the unit Warnings. TSSLContext.Create without an
    argument is SSLContext() and warns about it.
  - Constants are plain integers. The unit SslEnums has them as enums, for
    their names and their repr().

  Behaviour follows the head of the 3.12 branch where it differs from
  3.12.3: system errors reported through OpenSSL's queue, options above
  bit 32, the checks of WrapBio, sessions before the handshake, and the
  list of distrusted intermediate keys.

  Platforms: Linux and Windows, as SocketX. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, SocketX;

{$I sslconsts.inc}

const
  SslDefaultOptions = 2186412112;
  { protocol=None and cert_reqs=None of CreateUnverifiedContext }
  ProtocolNone = -9999;
  CertReqsNone = -9999;
  { the answer of an SNI callback that means None }
  SniOk = -1;

type
  { ssl.SSLError }
  ESSLError = class(EPyOSError)
  public
    Reason: string;            { '' for None }
    Library_: string;
    { SSLCertVerificationError only }
    VerifyCode: Integer;
    VerifyMessage: string;
    { SSLError(errno, text): str() is the text }
    constructor CreateSsl(AErrno: Integer; const Text: string);
    function PyName: string; override;
  end;
  ESSLErrorClass = class of ESSLError;
  ESSLEOFError = class(ESSLError)
    function PyName: string; override;
  end;
  ESSLZeroReturnError = class(ESSLError)
    function PyName: string; override;
  end;
  ESSLWantReadError = class(ESSLError)
    function PyName: string; override;
  end;
  ESSLWantWriteError = class(ESSLError)
    function PyName: string; override;
  end;
  ESSLSyscallError = class(ESSLError)
    function PyName: string; override;
  end;
  ESSLCertVerificationError = class(ESSLError)
    function PyName: string; override;
  end;
  { ssl.CertificateError }
  ESSLCertificateError = ESSLCertVerificationError;
  ESSLValueError = EPyValueError;
  ESSLTypeError = EPyTypeError;
  ESSLOverflowError = EPyOverflowError;

  { ssl._ASN1Object }
  TPurpose = record
    Nid: Integer;
    ShortName: string;
    LongName: string;
    Oid: string;
  end;

const
  PurposeServerAuth: TPurpose = (Nid: 129; ShortName: 'serverAuth';
    LongName: 'TLS Web Server Authentication'; Oid: '1.3.6.1.5.5.7.3.1');
  PurposeClientAuth: TPurpose = (Nid: 130; ShortName: 'clientAuth';
    LongName: 'TLS Web Client Authentication'; Oid: '1.3.6.1.5.5.7.3.2');

type
  { ---- certificates ---- }

  TSSLNameAttr = record
    Key: string;
    Value: string;
    IsBytes: Boolean;          { a bit string, which Python gives as bytes }
  end;
  { a relative distinguished name, and a whole name }
  TSSLRdn = array of TSSLNameAttr;
  TSSLName = array of TSSLRdn;

  TSSLAltName = record
    Kind: string;              { 'DNS', 'IP Address', 'DirName', ... }
    Value: string;
    DirName: TSSLName;         { for 'DirName', instead of Value }
  end;
  TSSLAltNames = array of TSSLAltName;

  { None, an empty dict, or a decoded certificate }
  TSSLCertState = (csNone, csEmpty, csFull);

  TSSLCert = record
    State: TSSLCertState;
    Subject, Issuer: TSSLName;
    Version: Integer;
    SerialNumber, NotBefore, NotAfter: string;
    { a key that is not in the dict has no items here }
    HasSubjectAltName: Boolean;
    SubjectAltName: TSSLAltNames;
    OCSP, CaIssuers, CrlDistributionPoints: TStringArray;
  end;
  TSSLCerts = array of TSSLCert;
  TBytesArray = array of TByteArray;

  { ---- ciphers and statistics ---- }

  { cipher(): Name is '' for None }
  TSSLCipher = record
    Name, Protocol: string;
    Bits: Integer;
  end;
  TSSLCiphers = array of TSSLCipher;

  { an item of get_ciphers(); '' is None }
  TSSLCipherInfo = record
    Id: LongWord;
    Name, Protocol, Description: string;
    StrengthBits, AlgBits: Integer;
    Aead: Boolean;
    Symmetric, Digest, Kea, Auth: string;
  end;
  TSSLCipherInfos = array of TSSLCipherInfo;

  TSSLStoreStats = record
    X509, Crl, X509Ca: Integer;
  end;

  TSSLSessionStats = record
    Number, Connect, ConnectGood, ConnectRenegotiate, Accept, AcceptGood,
      AcceptRenegotiate, Hits, Misses, Timeouts, CacheFull: Int64;
  end;

  TSSLContext = class;
  TSSLSocket = class;
  TSSLObject = class;
  TSSLSocketClass = class of TSSLSocket;
  TSSLObjectClass = class of TSSLObject;

  { ---- callbacks. Sock is the TSSLSocket or TSSLObject. ---- }

  { sni_callback(sslsocket, server_name, sslcontext); HasName is False
    where Python passes None. Returns SniOk or an ALERT_DESCRIPTION_. }
  TSniCallback = function(Sock: TObject; const ServerName: string;
    HasName: Boolean; Ctx: TSSLContext): Integer of object;
  TServernameCallbackMethod = TSniCallback;
  { _msg_callback(conn, direction, version, content_type, msg_type, data);
    the types are TLSContentType_, TLSAlertType_ and TLSMessageType_ }
  TSSLMsgCallback = procedure(Sock: TObject; const Direction: string;
    Version, ContentType, MsgType: Integer; const Data: TByteArray)
    of object;
  { the password argument as a callable }
  TSSLPasswordCallback = function: RawByteString of object;

  { ssl.SSLSession }
  TSSLSession = class
  private
    FSession, FCtx: Pointer;
    function GetId: TByteArray;
    function GetTime: Int64;
    function GetTimeout: Int64;
    function GetHint: Int64;
    function GetHasTicket: Boolean;
  public
    { for this unit only }
    constructor CreateNative(ASession, ACtx: Pointer);
    destructor Destroy; override;
    { the == of two sessions }
    function Equals(Obj: TObject): Boolean; override;
    property Id: TByteArray read GetId;
    property Time: Int64 read GetTime;
    property Timeout: Int64 read GetTimeout;
    property TicketLifetimeHint: Int64 read GetHint;
    property HasTicket: Boolean read GetHasTicket;
  end;

  { ssl.MemoryBIO }
  TMemoryBIO = class
  private
    FBio: Pointer;
    FEofWritten: Boolean;
    function GetPending: PtrUInt;
    function GetEof: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    { read(size): everything there is with -1 }
    function Read(Size: Integer = -1): TByteArray;
    function ReadStr(Size: Integer = -1): RawByteString;
    function Write(const Data: TByteArray): Integer;
    function WriteStr(const Data: RawByteString): Integer;
    procedure WriteEof;
    property Pending: PtrUInt read GetPending;
    property Eof: Boolean read GetEof;
  end;

  { _ssl._SSLSocket: one TLS connection. TSSLSocket and TSSLObject are
    the two ways to it; Conn of either gives the few calls that only
    exist here. }
  TSSLConnection = class
  private
    FSsl: Pointer;
    FCtx: TSSLContext;
    FSock: TSSLSocket;
    FOwner: TObject;
    FServerSide, FSeenZero: Boolean;
    FServerHostname: string;
    FExc: Exception;           { raised by a callback, for later }
    FErrSsl, FErrC, FErrWs: Integer;
    FRefs: LongInt;
    procedure ConfigureHostname(const Name: string);
    procedure NoteError(Failed: Boolean; Ret: LongInt);
    procedure SetError(Ret: LongInt; Line: Integer);
    procedure Verdict(Failed: Boolean; Ret: LongInt; Line: Integer);
    function BeginCall(out Timeout, Deadline: Int64): Boolean;
    function Wait(Writing: Boolean; Timeout: Int64): Integer;
    procedure DropRef;
  public
    { for this unit only }
    constructor CreateNative(ACtx: TSSLContext; ASock: TSSLSocket;
      AServerSide: Boolean; const AHostname: string; AOwner: TObject;
      ASession: TSSLSession; InBio, OutBio: TMemoryBIO);
    destructor Destroy; override;
    procedure DoHandshake;
    function Read(Buf: PByte; Count: SizeInt): SizeInt;
    function Write(Buf: PByte; Count: SizeInt): SizeInt;
    function Pending: Integer;
    procedure Shutdown;
    function GetPeerCert: TSSLCert;
    { getpeercert(True); nil for None }
    function GetPeerCertDer: TByteArray;
    { get_verified_chain() and get_unverified_chain(), in DER }
    function GetVerifiedChain: TBytesArray;
    function GetUnverifiedChain: TBytesArray;
    function Cipher: TSSLCipher;
    { shared_ciphers(); False for None }
    function SharedCiphers(out List: TSSLCiphers): Boolean;
    function Version: string;
    function SelectedAlpnProtocol: string;
    function Compression: string;
    function GetChannelBinding(const CbType: string = 'tls-unique'):
      TByteArray;
    procedure VerifyClientPostHandshake;
    function GetSession: TSSLSession;
    procedure SetSession(Session: TSSLSession);
    function SessionReused: Boolean;
    procedure SetContext(Ctx: TSSLContext);
    property Context: TSSLContext read FCtx write SetContext;
    property ServerSide: Boolean read FServerSide;
    property ServerHostname: string read FServerHostname;
  end;

  { ssl.SSLContext }
  TSSLContext = class
  private
    FCtx: Pointer;
    FProtocol: Int64;
    FCheckHostname: Boolean;
    FHostFlags: LongWord;
    FPostHandshakeAuth: Boolean;
    FKeylogFilename: string;
    FKeylog: TFileIO;
    FAlpn: RawByteString;
    FSniCallback: TSniCallback;
    FSniEncode: Boolean;       { set by SetServernameCallback }
    FMsgCallback: TSSLMsgCallback;
    FPwText: RawByteString;    { while LoadCertChain runs }
    FPwCallback: TSSLPasswordCallback;
    FPwExc: Exception;
    function GetVerifyMode: Int64;
    procedure SetVerifyMode(V: Int64);
    procedure StoreVerifyMode(V: Int64);
    procedure SetCheckHostname(V: Boolean);
    function GetOptions: Int64;
    procedure SetOptions(V: Int64);
    function GetVerifyFlags: UInt64;
    procedure SetVerifyFlags(V: UInt64);
    function GetMinimumVersion: Int64;
    function GetMaximumVersion: Int64;
    procedure SetMinimumVersion(V: Int64);
    procedure SetMaximumVersion(V: Int64);
    procedure SetVersion(V: Int64; Maximum: Boolean);
    procedure SetHostFlags(V: LongWord);
    function GetHncc: Boolean;
    procedure SetHncc(V: Boolean);
    function GetNumTickets: Int64;
    procedure SetNumTickets(V: Int64);
    function GetSecurityLevel: Integer;
    procedure SetKeylogFilename(const V: string);
    procedure SetSniCallback(V: TSniCallback);
    procedure SetMsgCallback(V: TSSLMsgCallback);
    procedure DoLoadCertChain(const Certfile, Keyfile: string;
      WithPassword: Boolean);
    procedure AddCaCerts(P: Pointer; Len: SizeInt; Pem: Boolean);
    procedure LoadLocations(const Cafile, Capath: string);
    function EncodeHostname(const Name: string): string;
  public
    { sslsocket_class and sslobject_class: what WrapSocket and WrapBio
      make; TSSLSocket and TSSLObject at first }
    SSLSocketClass: TSSLSocketClass;
    SSLObjectClass: TSSLObjectClass;
    { without a protocol: PROTOCOL_TLS, with a DeprecationWarning }
    constructor Create;
    constructor Create(Protocol: Int64);
    destructor Destroy; override;
    procedure LoadDefaultCerts; overload;
    procedure LoadDefaultCerts(const Purpose: TPurpose); overload;
    procedure SetDefaultVerifyPaths;
    { load_verify_locations(cafile, capath, cadata) with PEM text }
    procedure LoadVerifyLocations(const Cafile: string = '';
      const Capath: string = ''; const Cadata: string = '');
    { load_verify_locations(cadata=bytes), in DER }
    procedure LoadVerifyData(const Der: TByteArray);
    procedure LoadCertChain(const Certfile: string;
      const Keyfile: string = ''); overload;
    procedure LoadCertChain(const Certfile, Keyfile: string;
      const Password: RawByteString); overload;
    procedure LoadCertChain(const Certfile, Keyfile: string;
      Password: TSSLPasswordCallback); overload;
    procedure LoadDhParams(const Path: string);
    procedure SetEcdhCurve(const Name: string);
    procedure SetCiphers(const Ciphers: string);
    function GetCiphers: TSSLCipherInfos;
    procedure SetAlpnProtocols(const Protocols: array of string);
    { raises AttributeError for a valid list: OpenSSL has no NPN now }
    procedure SetNpnProtocols(const Protocols: array of string);
    procedure SetServernameCallback(Callback: TSniCallback);
    function CertStoreStats: TSSLStoreStats;
    function SessionStats: TSSLSessionStats;
    function GetCaCerts: TSSLCerts;
    { get_ca_certs(binary_form=True) }
    function GetCaCertsDer: TBytesArray;
    { wrap_socket(sock, ...) }
    function WrapSocket(Sock: TPySocket; ServerSide: Boolean = False;
      const ServerHostname: string = '';
      DoHandshakeOnConnect: Boolean = True;
      SuppressRaggedEofs: Boolean = True;
      Session: TSSLSession = nil): TSSLSocket;
    { wrap_bio(incoming, outgoing, ...) }
    function WrapBio(Incoming, Outgoing: TMemoryBIO;
      ServerSide: Boolean = False; const ServerHostname: string = '';
      Session: TSSLSession = nil): TSSLObject;
    property Protocol: Int64 read FProtocol;
    property VerifyMode: Int64 read GetVerifyMode write SetVerifyMode;
    property CheckHostname: Boolean read FCheckHostname
      write SetCheckHostname;
    property Options: Int64 read GetOptions write SetOptions;
    property VerifyFlags: UInt64 read GetVerifyFlags write SetVerifyFlags;
    property MinimumVersion: Int64 read GetMinimumVersion
      write SetMinimumVersion;
    property MaximumVersion: Int64 read GetMaximumVersion
      write SetMaximumVersion;
    property HostnameChecksCommonName: Boolean read GetHncc write SetHncc;
    { _host_flags }
    property HostFlags: LongWord read FHostFlags write SetHostFlags;
    property PostHandshakeAuth: Boolean read FPostHandshakeAuth
      write FPostHandshakeAuth;
    property NumTickets: Int64 read GetNumTickets write SetNumTickets;
    property SecurityLevel: Integer read GetSecurityLevel;
    property KeylogFilename: string read FKeylogFilename
      write SetKeylogFilename;
    property SniCallback: TSniCallback read FSniCallback
      write SetSniCallback;
    property MsgCallback: TSSLMsgCallback read FMsgCallback
      write SetMsgCallback;
    { the SSL_CTX }
    property Handle: Pointer read FCtx;
  end;

  { ssl.SSLSocket. Every method of TPySocket works on it. }
  TSSLSocket = class(TPySocket)
  private
    FContext: TSSLContext;
    FSession: TSSLSession;
    FConn: TSSLConnection;
    FConnected, FServerSide, FDoHandshake, FSuppress: Boolean;
    FServerHostname: string;
    FLock: TRTLCriticalSection;
    function Grab: TSSLConnection;
    function Need(const Attr: string): TSSLConnection;
    procedure SetConn(AConn: TSSLConnection);
    procedure CheckConnected;
    function RealConnect(const Addr: TSockAddress; Ex: Boolean): Integer;
    procedure SetContext(ACtx: TSSLContext);
  protected
    procedure RealClose; override;
    function PyClass: string; override;
  public
    { _create(): called by the context; a descendant may override it }
    constructor CreateWrapped(ACtx: TSSLContext; Sock: TPySocket;
      AServerSide: Boolean; const AHostname: string;
      ADoHandshake, ASuppress: Boolean; ASession: TSSLSession); virtual;
    destructor Destroy; override;
    function Accept(out Addr: TSockAddress): TPySocket; override;
    procedure Connect(const Addr: TSockAddress); override;
    function ConnectEx(const Addr: TSockAddress): Integer; override;
    function Dup: TPySocket; override;
    procedure Shutdown(How: Integer); override;
    function RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; override;
    function RecvInto(var Buffer: TByteArray; NBytes: SizeInt = 0;
      Flags: Integer = 0): SizeInt; override;
    function RecvFromBuf(Buf: PByte; Count: SizeInt; Flags: Integer;
      out Addr: TSockAddress): SizeInt; override;
    function RecvFromInto(var Buffer: TByteArray; out Addr: TSockAddress;
      NBytes: SizeInt = 0; Flags: Integer = 0): SizeInt; override;
    function SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0):
      SizeInt; override;
    procedure SendAllBuf(Buf: PByte; Count: SizeInt; Flags: Integer = 0);
      override;
    function SendToBuf(Buf: PByte; Count: SizeInt; const Addr: TSockAddress;
      Flags: Integer = 0): SizeInt; override;
    {$IFDEF LINUX}
    function SendMsg(const Buffers: array of TByteArray;
      const AncData: array of TControlMessage; Flags: Integer;
      const Addr: TSockAddress): SizeInt; override;
    function RecvMsg(BufSize, AncBufSize: SizeInt; Flags: Integer;
      out AncData: TControlMessages; out MsgFlags: Integer;
      out Addr: TSockAddress): TByteArray; override;
    function RecvMsgInto(const Buffers: array of TSockBuffer;
      AncBufSize: SizeInt; Flags: Integer; out AncData: TControlMessages;
      out MsgFlags: Integer; out Addr: TSockAddress): SizeInt; override;
    {$ENDIF}
    function SendFile(AFile: TIOBase; Offset: Int64 = 0;
      Count: Int64 = CountNone): Int64; override;
    { read(len) and write(data) }
    function Read(Len: SizeInt = 1024): TByteArray;
    function ReadBuf(Buf: PByte; Count: SizeInt): SizeInt;
    function Write(const Data: TByteArray): SizeInt;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
    procedure DoHandshake(Block: Boolean = False);
    { unwrap(): this same socket, which speaks clear text from now on }
    function Unwrap: TPySocket;
    function GetPeerCert: TSSLCert;
    { getpeercert(True); nil for None }
    function GetPeerCertDer: TByteArray;
    { the functions that may give None give '' }
    function SelectedAlpnProtocol: string;
    function SelectedNpnProtocol: string;
    function Cipher: TSSLCipher;
    { shared_ciphers(); False for None }
    function SharedCiphers(out List: TSSLCiphers): Boolean;
    function Compression: string;
    function Pending: Integer;
    function GetChannelBinding(const CbType: string = 'tls-unique'):
      TByteArray;
    { the version() of the protocol, 'TLSv1.3' }
    function Version: string;
    procedure VerifyClientPostHandshake;
    { session; the caller frees it. nil for None }
    function GetSession: TSSLSession;
    procedure SetSession(ASession: TSSLSession);
    { False also where Python gives None, before connect() }
    function SessionReused: Boolean;
    property Context: TSSLContext read FContext write SetContext;
    property ServerSide: Boolean read FServerSide;
    property ServerHostname: string read FServerHostname;
    property DoHandshakeOnConnect: Boolean read FDoHandshake;
    property SuppressRaggedEofs: Boolean read FSuppress;
    { _sslobj; nil before connect() and after unwrap() }
    property Conn: TSSLConnection read FConn;
  end;

  { ssl.SSLObject }
  TSSLObject = class
  private
    FConn: TSSLConnection;
    function GetContext: TSSLContext;
    procedure SetContext(ACtx: TSSLContext);
    function GetServerSide: Boolean;
    function GetServerHostname: string;
  public
    { _create(): called by the context; a descendant may override it }
    constructor CreateWrapped(ACtx: TSSLContext; Incoming,
      Outgoing: TMemoryBIO; AServerSide: Boolean; const AHostname: string;
      ASession: TSSLSession); virtual;
    destructor Destroy; override;
    function Read(Len: SizeInt = 1024): TByteArray;
    function ReadStr(Len: SizeInt = 1024): RawByteString;
    function ReadBuf(Buf: PByte; Count: SizeInt): SizeInt;
    function Write(const Data: TByteArray): SizeInt;
    function WriteStr(const Data: RawByteString): SizeInt;
    procedure DoHandshake;
    procedure Unwrap;
    function GetPeerCert: TSSLCert;
    function GetPeerCertDer: TByteArray;
    function SelectedAlpnProtocol: string;
    function SelectedNpnProtocol: string;
    function Cipher: TSSLCipher;
    function SharedCiphers(out List: TSSLCiphers): Boolean;
    function Compression: string;
    function Pending: Integer;
    function GetChannelBinding(const CbType: string = 'tls-unique'):
      TByteArray;
    function Version: string;
    procedure VerifyClientPostHandshake;
    function GetSession: TSSLSession;
    procedure SetSession(ASession: TSSLSession);
    function SessionReused: Boolean;
    property Context: TSSLContext read GetContext write SetContext;
    property ServerSide: Boolean read GetServerSide;
    property ServerHostname: string read GetServerHostname;
    property Conn: TSSLConnection read FConn;
  end;

  TDefaultVerifyPaths = record
    Cafile: string;
    HasCafile: Boolean;
    Capath: string;
    HasCapath: Boolean;
    OpensslCafileEnv: string;
    OpensslCafile: string;
    OpensslCapathEnv: string;
    OpensslCapath: string;
  end;

  {$IFDEF WINDOWS}
  { an item of enum_certificates() }
  TWinCertificate = record
    Data: TByteArray;
    Encoding: string;          { 'x509_asn', 'pkcs_7_asn' or a number }
    TrustAll: Boolean;         { trust is True }
    Trust: TStringArray;       { else the OIDs it is trusted for }
  end;
  TWinCertificates = array of TWinCertificate;
  { an item of enum_crls() }
  TWinCrl = record
    Data: TByteArray;
    Encoding: string;
  end;
  TWinCrls = array of TWinCrl;
  {$ENDIF}

{ ---- the library ---- }

{ True when OpenSSL could be loaded }
function SslAvailable: Boolean;
{ the files to load, in place of the usual names; before anything else }
procedure UseSslLibraries(const SslFile, CryptoFile: string);
{ OPENSSL_VERSION, OPENSSL_VERSION_NUMBER and OPENSSL_VERSION_INFO of the
  library that was loaded }
function OpenSSLVersion: string;
function OpenSSLVersionNumber: QWord;
function OpenSSLVersionInfo: TIntArray;
{ The address of a function of libcrypto, nil if it has none of that name;
  for units that use more of OpenSSL (not in CPython) }
function CryptoEntryPoint(const Name: string): Pointer;

{ ---- contexts ---- }

function CreateDefaultContext: TSSLContext; overload;
function CreateDefaultContext(const Purpose: TPurpose;
  const Cafile: string = ''; const Capath: string = '';
  const Cadata: string = ''): TSSLContext; overload;
{ _create_unverified_context, which is _create_stdlib_context too }
function CreateUnverifiedContext: TSSLContext; overload;
function CreateUnverifiedContext(Protocol: Int64;
  CertReqs: Int64 = CERT_NONE; CheckHostname: Boolean = False): TSSLContext;
  overload;
function CreateUnverifiedContext(Protocol: Int64; CertReqs: Int64;
  CheckHostname: Boolean; const Purpose: TPurpose; const Certfile: string;
  const Keyfile: string; const Cafile: string; const Capath: string;
  const Cadata: string): TSSLContext; overload;

{ ---- certificates ---- }

{ _ssl._test_decode_cert: the first certificate of a PEM file }
function DecodeCertFile(const Path: string): TSSLCert;
function DecodeCert(const Der: TByteArray): TSSLCert;
function CertRepr(const Cert: TSSLCert): string;
function CertTimeToSeconds(const CertTime: string): Int64;
function DerCertToPemCert(const Der: TByteArray): string;
function PemCertToDerCert(const Pem: string): TByteArray;
function GetServerCertificate(const Host: string; Port: Integer;
  SslVersion: Int64 = PROTOCOL_TLS_CLIENT; const CaCerts: string = '';
  const Timeout: Double = TimeoutDefault): string;
function GetProtocolName(Code: Int64): string;
function GetDefaultVerifyPaths: TDefaultVerifyPaths;
{$IFDEF WINDOWS}
function EnumCertificates(const StoreName: string): TWinCertificates;
function EnumCrls(const StoreName: string): TWinCrls;
{$ENDIF}

{ ---- names and addresses ---- }

{ _dnsname_match, _inet_paton and _ipaddress_match }
function DnsnameMatch(const Dn, Hostname: string): Boolean;
function InetPaton(const Ipname: string): TByteArray;
function IpaddressMatch(const CertIpaddress: string;
  const HostIp: TByteArray): Boolean;

{ ---- ASN.1 objects ---- }

{ _ASN1Object(oid), .fromname(name) and .fromnid(nid) }
function PurposeFromOid(const Oid: string): TPurpose;
function PurposeFromName(const Name: string): TPurpose;
function PurposeFromNid(Nid: Integer): TPurpose;
function PurposeIsServerAuth(const P: TPurpose): Boolean;
function PurposeIsClientAuth(const P: TPurpose): Boolean;

{ ---- random numbers ---- }

procedure RandAdd(const Data: TByteArray; const Entropy: Double);
function RandBytes(Num: Integer): TByteArray;
function RandStatus: Boolean;

type
  TSslUnraisableHook = procedure(E: Exception; const Where: string);

var
  { gets the exception of an SNI callback, which has nobody to go to. At
    first it writes the exception to the standard error. }
  SslUnraisableHook: TSslUnraisableHook;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} ctypes, DynLibs, StringX, Codecs, Encodings,
  Base64X, Calendar, Warnings;

{$I sslerrors.inc}

{ ---- OpenSSL ---- }

type
  { in which of the two files a function is; "maybe" may be missing }
  TEntryKind = (skSsl, skCrypto, skMaybe);
  TEntryPoint = record
    Lib: TEntryKind;
    Name, Old: string;         { Old: its name before OpenSSL 3 }
    Entry: PPointer;
  end;

  { the layouts _ssl.c reads itself }
  PAsn1String = ^TAsn1String;
  TAsn1String = record
    Length, Kind: LongInt;
    Data: PByte;
  end;
  PGeneralName = ^TGeneralName;
  TGeneralName = record
    Kind: LongInt;
    D: Pointer;
  end;
  PAccessDescription = ^TAccessDescription;
  TAccessDescription = record
    Method: Pointer;
    Location: PGeneralName;
  end;
  PDistPointName = ^TDistPointName;
  TDistPointName = record
    Kind: LongInt;
    FullName: Pointer;
  end;
  PDistPoint = ^TDistPoint;
  TDistPoint = record
    DistPoint: PDistPointName;
  end;

const
  SSL_CTRL_SET_TMP_DH = 3;
  SSL_CTRL_SESS_NUMBER = 20;
  SSL_CTRL_SESS_CONNECT = 21;
  SSL_CTRL_SESS_CONNECT_GOOD = 22;
  SSL_CTRL_SESS_CONNECT_RENEGOTIATE = 23;
  SSL_CTRL_SESS_ACCEPT = 24;
  SSL_CTRL_SESS_ACCEPT_GOOD = 25;
  SSL_CTRL_SESS_ACCEPT_RENEGOTIATE = 26;
  SSL_CTRL_SESS_HIT = 27;
  SSL_CTRL_SESS_MISSES = 29;
  SSL_CTRL_SESS_TIMEOUTS = 30;
  SSL_CTRL_SESS_CACHE_FULL = 31;
  SSL_CTRL_MODE = 33;
  SSL_CTRL_SET_TLSEXT_SERVERNAME_CB = 53;
  SSL_CTRL_SET_TLSEXT_HOSTNAME = 55;
  SSL_CTRL_SET_GROUPS = 91;
  SSL_CTRL_SET_MIN_PROTO_VERSION = 123;
  SSL_CTRL_SET_MAX_PROTO_VERSION = 124;
  SSL_CTRL_GET_MIN_PROTO_VERSION = 130;
  SSL_CTRL_GET_MAX_PROTO_VERSION = 131;
  SSL_MODE_ACCEPT_MOVING_WRITE_BUFFER = 2;
  SSL_MODE_AUTO_RETRY = 4;
  SSL_MODE_RELEASE_BUFFERS = 16;
  SSL_VERIFY_NONE = 0;
  SSL_VERIFY_PEER = 1;
  SSL_VERIFY_FAIL_IF_NO_PEER_CERT = 2;
  SSL_VERIFY_POST_HANDSHAKE = 8;
  SSL_SENT_SHUTDOWN = 1;
  SSL_RECEIVED_SHUTDOWN = 2;
  SSL_FILETYPE_PEM = 1;
  SSL_TLSEXT_ERR_OK = 0;
  SSL_TLSEXT_ERR_ALERT_FATAL = 2;
  SSL_TLSEXT_ERR_NOACK = 3;
  SSL3_RT_CHANGE_CIPHER_SPEC = 20;
  SSL3_RT_ALERT = 21;
  SSL3_RT_HANDSHAKE = 22;
  OPENSSL_NPN_NEGOTIATED = 1;
  BIO_CTRL_RESET = 1;
  BIO_CTRL_EOF = 2;
  BIO_C_SET_NBIO = 102;
  BIO_C_SET_BUF_MEM_EOF_RETURN = 130;
  BIO_FLAGS_READ = 1;
  BIO_FLAGS_RWS = 7;
  BIO_FLAGS_SHOULD_RETRY = 8;
  X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS = 4;
  X509_CHECK_FLAG_NEVER_CHECK_SUBJECT = $20;
  X509_V_ERR_UNSPECIFIED = 1;
  X509_V_ERR_CERT_REJECTED = 28;
  X509_V_ERR_HOSTNAME_MISMATCH = 62;
  X509_V_ERR_IP_ADDRESS_MISMATCH = 64;
  X509_LU_X509 = 1;
  X509_LU_CRL = 2;
  V_ASN1_BIT_STRING = 3;
  NID_subject_alt_name = 85;
  NID_crl_distribution_points = 103;
  NID_info_access = 177;
  NID_ad_OCSP = 178;
  NID_ad_ca_issuers = 179;
  GEN_EMAIL = 1;
  GEN_DNS = 2;
  GEN_DIRNAME = 4;
  GEN_URI = 6;
  GEN_IPADD = 7;
  GEN_RID = 8;
  ERR_LIB_SYS = 2;
  ERR_LIB_PEM = 9;
  ERR_LIB_X509 = 11;
  ERR_LIB_SSL = 20;
  SSL_R_CERTIFICATE_VERIFY_FAILED = 134;
  SSL_R_UNEXPECTED_EOF_WHILE_READING = 294;
  X509_R_CERT_ALREADY_IN_HASH_TABLE = 101;
  PEM_R_NO_START_LINE = 108;
  { the oldest version the library may still speak }
  PROTO_MINIMUM_AVAILABLE = TLSVersion_TLSv1;
  PROTO_MAXIMUM_AVAILABLE = TLSVersion_TLSv1_3;
  HANDLE_NONE = TLibHandle(0);
  SocketNotConnected = {$IFDEF WINDOWS} 10057 {$ELSE} 107 {$ENDIF};
  SocketInvalid = {$IFDEF WINDOWS} 10022 {$ELSE} 22 {$ENDIF};


{ the functions of the library, filled in by LoadPair }
var
  TLS_method: function: Pointer; cdecl;
  TLS_client_method: function: Pointer; cdecl;
  TLS_server_method: function: Pointer; cdecl;
  TLSv1_method: function: Pointer; cdecl;
  TLSv1_1_method: function: Pointer; cdecl;
  TLSv1_2_method: function: Pointer; cdecl;
  SSL_CTX_new: function(Method: Pointer): Pointer; cdecl;
  SSL_CTX_free: procedure(Ctx: Pointer); cdecl;
  SSL_CTX_up_ref: function(Ctx: Pointer): LongInt; cdecl;
  SSL_CTX_ctrl: function(Ctx: Pointer; Cmd: LongInt; L: CLong; P: Pointer):
    CLong; cdecl;
  SSL_CTX_callback_ctrl: function(Ctx: Pointer; Cmd: LongInt; Fn: Pointer):
    CLong; cdecl;
  SSL_CTX_get_options: function(Ctx: Pointer): QWord; cdecl;
  SSL_CTX_set_options: function(Ctx: Pointer; Op: QWord): QWord; cdecl;
  SSL_CTX_clear_options: function(Ctx: Pointer; Op: QWord): QWord; cdecl;
  SSL_CTX_set_verify: procedure(Ctx: Pointer; Mode: LongInt; Fn: Pointer);
    cdecl;
  SSL_CTX_get_verify_mode: function(Ctx: Pointer): LongInt; cdecl;
  SSL_CTX_set_cipher_list: function(Ctx: Pointer; S: PAnsiChar): LongInt;
    cdecl;
  SSL_CTX_set_session_id_context: function(Ctx: Pointer; P: PAnsiChar; Len:
    LongWord): LongInt; cdecl;
  SSL_CTX_get0_param: function(Ctx: Pointer): Pointer; cdecl;
  SSL_CTX_set_alpn_protos: function(Ctx: Pointer; P: Pointer; Len: LongWord):
    LongInt; cdecl;
  SSL_CTX_set_alpn_select_cb: procedure(Ctx: Pointer; Fn, Arg: Pointer);
    cdecl;
  SSL_select_next_proto: function(Res: PPointer; ResLen: PByte; Server:
    Pointer; ServerLen: LongWord; Client: Pointer; ClientLen: LongWord):
    LongInt; cdecl;
  SSL_CTX_set_num_tickets: function(Ctx: Pointer; N: PtrUInt): LongInt; cdecl;
  SSL_CTX_get_num_tickets: function(Ctx: Pointer): PtrUInt; cdecl;
  SSL_CTX_get_security_level: function(Ctx: Pointer): LongInt; cdecl;
  SSL_CTX_set_default_passwd_cb: procedure(Ctx, Fn: Pointer); cdecl;
  SSL_CTX_set_default_passwd_cb_userdata: procedure(Ctx, P: Pointer); cdecl;
  SSL_CTX_use_certificate_chain_file: function(Ctx: Pointer; Name: PAnsiChar):
    LongInt; cdecl;
  SSL_CTX_use_PrivateKey_file: function(Ctx: Pointer; Name: PAnsiChar; Kind:
    LongInt): LongInt; cdecl;
  SSL_CTX_check_private_key: function(Ctx: Pointer): LongInt; cdecl;
  SSL_CTX_get_cert_store: function(Ctx: Pointer): Pointer; cdecl;
  SSL_CTX_load_verify_locations: function(Ctx: Pointer; F, D: PAnsiChar):
    LongInt; cdecl;
  SSL_CTX_set_default_verify_paths: function(Ctx: Pointer): LongInt; cdecl;
  SSL_CTX_set_keylog_callback: procedure(Ctx, Fn: Pointer); cdecl;
  SSL_CTX_set_msg_callback: procedure(Ctx, Fn: Pointer); cdecl;
  SSL_new: function(Ctx: Pointer): Pointer; cdecl;
  SSL_free: procedure(S: Pointer); cdecl;
  SSL_get_error: function(S: Pointer; Ret: LongInt): LongInt; cdecl;
  SSL_ctrl: function(S: Pointer; Cmd: LongInt; L: CLong; P: Pointer): CLong;
    cdecl;
  SSL_set_fd: function(S: Pointer; Fd: LongInt): LongInt; cdecl;
  SSL_set_bio: procedure(S, R, W: Pointer); cdecl;
  SSL_get_rbio: function(S: Pointer): Pointer; cdecl;
  SSL_get_wbio: function(S: Pointer): Pointer; cdecl;
  SSL_get_verify_mode: function(S: Pointer): LongInt; cdecl;
  SSL_get_verify_callback: function(S: Pointer): Pointer; cdecl;
  SSL_set_verify: procedure(S: Pointer; Mode: LongInt; Fn: Pointer); cdecl;
  SSL_set_post_handshake_auth: procedure(S: Pointer; V: LongInt); cdecl;
  SSL_set_connect_state: procedure(S: Pointer); cdecl;
  SSL_set_accept_state: procedure(S: Pointer); cdecl;
  SSL_get0_param: function(S: Pointer): Pointer; cdecl;
  SSL_set_ex_data: function(S: Pointer; Idx: LongInt; P: Pointer): LongInt;
    cdecl;
  SSL_get_ex_data: function(S: Pointer; Idx: LongInt): Pointer; cdecl;
  SSL_do_handshake: function(S: Pointer): LongInt; cdecl;
  SSL_is_init_finished: function(S: Pointer): LongInt; cdecl;
  SSL_get1_peer_certificate: function(S: Pointer): Pointer; cdecl;
  SSL_get_SSL_CTX: function(S: Pointer): Pointer; cdecl;
  SSL_set_SSL_CTX: function(S, Ctx: Pointer): Pointer; cdecl;
  SSL_get0_verified_chain: function(S: Pointer): Pointer; cdecl;
  SSL_get_peer_cert_chain: function(S: Pointer): Pointer; cdecl;
  SSL_get_ciphers: function(S: Pointer): Pointer; cdecl;
  SSL_get_client_ciphers: function(S: Pointer): Pointer; cdecl;
  SSL_get_current_cipher: function(S: Pointer): Pointer; cdecl;
  SSL_CIPHER_get_name: function(C: Pointer): PAnsiChar; cdecl;
  SSL_CIPHER_get_version: function(C: Pointer): PAnsiChar; cdecl;
  SSL_CIPHER_get_id: function(C: Pointer): LongWord; cdecl;
  SSL_CIPHER_get_bits: function(C: Pointer; Alg: PLongInt): LongInt; cdecl;
  SSL_CIPHER_description: function(C: Pointer; Buf: PAnsiChar; Len: LongInt):
    PAnsiChar; cdecl;
  SSL_CIPHER_is_aead: function(C: Pointer): LongInt; cdecl;
  SSL_CIPHER_get_cipher_nid: function(C: Pointer): LongInt; cdecl;
  SSL_CIPHER_get_digest_nid: function(C: Pointer): LongInt; cdecl;
  SSL_CIPHER_get_kx_nid: function(C: Pointer): LongInt; cdecl;
  SSL_CIPHER_get_auth_nid: function(C: Pointer): LongInt; cdecl;
  SSL_get_version: function(S: Pointer): PAnsiChar; cdecl;
  SSL_get0_alpn_selected: procedure(S: Pointer; Res: PPointer; Len:
    PLongWord); cdecl;
  SSL_get_current_compression: function(S: Pointer): Pointer; cdecl;
  SSL_write_ex: function(S, Buf: Pointer; Num: PtrUInt; Written: PPtrUInt):
    LongInt; cdecl;
  SSL_read_ex: function(S, Buf: Pointer; Num: PtrUInt; Got: PPtrUInt):
    LongInt; cdecl;
  SSL_pending: function(S: Pointer): LongInt; cdecl;
  SSL_shutdown: function(S: Pointer): LongInt; cdecl;
  SSL_get_shutdown: function(S: Pointer): LongInt; cdecl;
  SSL_set_shutdown: procedure(S: Pointer; Mode: LongInt); cdecl;
  SSL_set_read_ahead: procedure(S: Pointer; Yes: LongInt); cdecl;
  SSL_session_reused: function(S: Pointer): LongInt; cdecl;
  SSL_get_finished: function(S, Buf: Pointer; Num: PtrUInt): PtrUInt; cdecl;
  SSL_get_peer_finished: function(S, Buf: Pointer; Num: PtrUInt): PtrUInt;
    cdecl;
  SSL_verify_client_post_handshake: function(S: Pointer): LongInt; cdecl;
  SSL_get1_session: function(S: Pointer): Pointer; cdecl;
  SSL_set_session: function(S, Sess: Pointer): LongInt; cdecl;
  SSL_SESSION_free: procedure(Sess: Pointer); cdecl;
  SSL_SESSION_get_id: function(Sess: Pointer; Len: PLongWord): Pointer; cdecl;
  SSL_SESSION_get_time: function(Sess: Pointer): CLong; cdecl;
  SSL_SESSION_get_timeout: function(Sess: Pointer): CLong; cdecl;
  SSL_SESSION_get_ticket_lifetime_hint: function(Sess: Pointer): CULong;
    cdecl;
  SSL_SESSION_has_ticket: function(Sess: Pointer): LongInt; cdecl;
  SSL_get_servername: function(S: Pointer; Kind: LongInt): PAnsiChar; cdecl;
  SSL_get_verify_result: function(S: Pointer): CLong; cdecl;
  SSL_set_msg_callback: procedure(S, Fn: Pointer); cdecl;
  ERR_peek_last_error: function: CULong; cdecl;
  ERR_get_error: function: CULong; cdecl;
  ERR_clear_error: procedure; cdecl;
  ERR_reason_error_string: function(E: CULong): PAnsiChar; cdecl;
  OpenSSL_version: function(Kind: LongInt): PAnsiChar; cdecl;
  OpenSSL_version_num: function: CULong; cdecl;
  X509_VERIFY_PARAM_set_flags: function(P: Pointer; F: CULong): LongInt;
    cdecl;
  X509_VERIFY_PARAM_clear_flags: function(P: Pointer; F: CULong): LongInt;
    cdecl;
  X509_VERIFY_PARAM_get_flags: function(P: Pointer): CULong; cdecl;
  X509_VERIFY_PARAM_set_hostflags: procedure(P: Pointer; F: LongWord); cdecl;
  X509_VERIFY_PARAM_set1_host: function(P: Pointer; Name: PAnsiChar; Len:
    PtrUInt): LongInt; cdecl;
  X509_VERIFY_PARAM_set1_ip: function(P, Ip: Pointer; Len: PtrUInt): LongInt;
    cdecl;
  X509_verify_cert_error_string: function(N: CLong): PAnsiChar; cdecl;
  X509_STORE_CTX_get_current_cert: function(X: Pointer): Pointer; cdecl;
  X509_STORE_CTX_set_error: procedure(X: Pointer; E: LongInt); cdecl;
  X509_get_X509_PUBKEY: function(X: Pointer): Pointer; cdecl;
  i2d_X509_PUBKEY: function(K: Pointer; Res: PPointer): LongInt; cdecl;
  EVP_sha256: function: Pointer; cdecl;
  EVP_Digest: function(Data: Pointer; Count: PtrUInt; Md: Pointer; Size:
    PLongWord; Kind, Engine: Pointer): LongInt; cdecl;
  a2i_IPADDRESS: function(S: PAnsiChar): Pointer; cdecl;
  ASN1_STRING_free: procedure(S: Pointer); cdecl;
  ASN1_STRING_get0_data: function(S: Pointer): Pointer; cdecl;
  ASN1_STRING_length: function(S: Pointer): LongInt; cdecl;
  ASN1_STRING_type: function(S: Pointer): LongInt; cdecl;
  ASN1_STRING_to_UTF8: function(Res: PPointer; S: Pointer): LongInt; cdecl;
  CRYPTO_free: procedure(P: Pointer; F: PAnsiChar; Line: LongInt); cdecl;
  X509_NAME_entry_count: function(N: Pointer): LongInt; cdecl;
  X509_NAME_get_entry: function(N: Pointer; Loc: LongInt): Pointer; cdecl;
  X509_NAME_ENTRY_set: function(E: Pointer): LongInt; cdecl;
  X509_NAME_ENTRY_get_object: function(E: Pointer): Pointer; cdecl;
  X509_NAME_ENTRY_get_data: function(E: Pointer): Pointer; cdecl;
  OBJ_obj2txt: function(Buf: PAnsiChar; Len: LongInt; O: Pointer; NoName:
    LongInt): LongInt; cdecl;
  OBJ_obj2nid: function(O: Pointer): LongInt; cdecl;
  OBJ_sn2nid: function(S: PAnsiChar): LongInt; cdecl;
  OBJ_nid2sn: function(N: LongInt): PAnsiChar; cdecl;
  OBJ_nid2ln: function(N: LongInt): PAnsiChar; cdecl;
  OBJ_txt2obj: function(S: PAnsiChar; NoName: LongInt): Pointer; cdecl;
  OBJ_nid2obj: function(N: LongInt): Pointer; cdecl;
  ASN1_OBJECT_free: procedure(O: Pointer); cdecl;
  COMP_get_type: function(M: Pointer): LongInt; cdecl;
  X509_get_ext_d2i: function(X: Pointer; Nid: LongInt; Crit, Idx: PLongInt):
    Pointer; cdecl;
  GENERAL_NAMES_free: procedure(P: Pointer); cdecl;
  AUTHORITY_INFO_ACCESS_free: procedure(P: Pointer); cdecl;
  CRL_DIST_POINTS_free: procedure(P: Pointer); cdecl;
  i2t_ASN1_OBJECT: function(Buf: PAnsiChar; Len: LongInt; O: Pointer):
    LongInt; cdecl;
  GENERAL_NAME_print: function(B, N: Pointer): LongInt; cdecl;
  OPENSSL_sk_num: function(St: Pointer): LongInt; cdecl;
  OPENSSL_sk_value: function(St: Pointer; I: LongInt): Pointer; cdecl;
  OPENSSL_sk_find: function(St, P: Pointer): LongInt; cdecl;
  X509_get_subject_name: function(X: Pointer): Pointer; cdecl;
  X509_get_issuer_name: function(X: Pointer): Pointer; cdecl;
  X509_get_version: function(X: Pointer): CLong; cdecl;
  X509_get_serialNumber: function(X: Pointer): Pointer; cdecl;
  i2a_ASN1_INTEGER: function(B, N: Pointer): LongInt; cdecl;
  X509_get0_notBefore: function(X: Pointer): Pointer; cdecl;
  X509_get0_notAfter: function(X: Pointer): Pointer; cdecl;
  ASN1_TIME_print: function(B, T: Pointer): LongInt; cdecl;
  X509_free: procedure(X: Pointer); cdecl;
  i2d_X509: function(X: Pointer; Res: PPointer): LongInt; cdecl;
  X509_check_ca: function(X: Pointer): LongInt; cdecl;
  X509_STORE_add_cert: function(St, X: Pointer): LongInt; cdecl;
  X509_STORE_lock: function(St: Pointer): LongInt; cdecl;
  X509_STORE_unlock: function(St: Pointer): LongInt; cdecl;
  X509_STORE_get0_objects: function(St: Pointer): Pointer; cdecl;
  X509_OBJECT_get_type: function(O: Pointer): LongInt; cdecl;
  X509_OBJECT_get0_X509: function(O: Pointer): Pointer; cdecl;
  BIO_new: function(M: Pointer): Pointer; cdecl;
  BIO_s_mem: function: Pointer; cdecl;
  BIO_new_mem_buf: function(P: Pointer; Len: LongInt): Pointer; cdecl;
  BIO_free: function(B: Pointer): LongInt; cdecl;
  BIO_up_ref: function(B: Pointer): LongInt; cdecl;
  BIO_ctrl: function(B: Pointer; Cmd: LongInt; L: CLong; P: Pointer): CLong;
    cdecl;
  BIO_ctrl_pending: function(B: Pointer): PtrUInt; cdecl;
  BIO_read: function(B, Buf: Pointer; Len: LongInt): LongInt; cdecl;
  BIO_write: function(B, Buf: Pointer; Len: LongInt): LongInt; cdecl;
  BIO_gets: function(B: Pointer; Buf: PAnsiChar; Len: LongInt): LongInt;
    cdecl;
  BIO_set_flags: procedure(B: Pointer; F: LongInt); cdecl;
  BIO_clear_flags: procedure(B: Pointer; F: LongInt); cdecl;
  PEM_read_bio_X509: function(B, X, Fn, U: Pointer): Pointer; cdecl;
  d2i_X509_bio: function(B, X: Pointer): Pointer; cdecl;
  PEM_read_bio_DHparams: function(B, X, Fn, U: Pointer): Pointer; cdecl;
  DH_free: procedure(D: Pointer); cdecl;
  X509_get_default_cert_file_env: function: PAnsiChar; cdecl;
  X509_get_default_cert_file: function: PAnsiChar; cdecl;
  X509_get_default_cert_dir_env: function: PAnsiChar; cdecl;
  X509_get_default_cert_dir: function: PAnsiChar; cdecl;
  RAND_add_: procedure(Buf: Pointer; Num: LongInt; Entropy: Double); cdecl;
  RAND_bytes_: function(Buf: Pointer; Num: LongInt): LongInt; cdecl;
  RAND_status_: function: LongInt; cdecl;

{ name and variable of each function }
const
  ENTRY_POINTS: array[0..185] of TEntryPoint = (
    (Lib: skSsl; Name: 'TLS_method'; Old: ''; Entry: @TLS_method),
    (Lib: skSsl; Name: 'TLS_client_method'; Old: ''; Entry:
      @TLS_client_method),
    (Lib: skSsl; Name: 'TLS_server_method'; Old: ''; Entry:
      @TLS_server_method),
    (Lib: skMaybe; Name: 'TLSv1_method'; Old: ''; Entry: @TLSv1_method),
    (Lib: skMaybe; Name: 'TLSv1_1_method'; Old: ''; Entry: @TLSv1_1_method),
    (Lib: skMaybe; Name: 'TLSv1_2_method'; Old: ''; Entry: @TLSv1_2_method),
    (Lib: skSsl; Name: 'SSL_CTX_new'; Old: ''; Entry: @SSL_CTX_new),
    (Lib: skSsl; Name: 'SSL_CTX_free'; Old: ''; Entry: @SSL_CTX_free),
    (Lib: skSsl; Name: 'SSL_CTX_up_ref'; Old: ''; Entry: @SSL_CTX_up_ref),
    (Lib: skSsl; Name: 'SSL_CTX_ctrl'; Old: ''; Entry: @SSL_CTX_ctrl),
    (Lib: skSsl; Name: 'SSL_CTX_callback_ctrl'; Old: ''; Entry:
      @SSL_CTX_callback_ctrl),
    (Lib: skSsl; Name: 'SSL_CTX_get_options'; Old: ''; Entry:
      @SSL_CTX_get_options),
    (Lib: skSsl; Name: 'SSL_CTX_set_options'; Old: ''; Entry:
      @SSL_CTX_set_options),
    (Lib: skSsl; Name: 'SSL_CTX_clear_options'; Old: ''; Entry:
      @SSL_CTX_clear_options),
    (Lib: skSsl; Name: 'SSL_CTX_set_verify'; Old: ''; Entry:
      @SSL_CTX_set_verify),
    (Lib: skSsl; Name: 'SSL_CTX_get_verify_mode'; Old: ''; Entry:
      @SSL_CTX_get_verify_mode),
    (Lib: skSsl; Name: 'SSL_CTX_set_cipher_list'; Old: ''; Entry:
      @SSL_CTX_set_cipher_list),
    (Lib: skSsl; Name: 'SSL_CTX_set_session_id_context'; Old: ''; Entry:
      @SSL_CTX_set_session_id_context),
    (Lib: skSsl; Name: 'SSL_CTX_get0_param'; Old: ''; Entry:
      @SSL_CTX_get0_param),
    (Lib: skSsl; Name: 'SSL_CTX_set_alpn_protos'; Old: ''; Entry:
      @SSL_CTX_set_alpn_protos),
    (Lib: skSsl; Name: 'SSL_CTX_set_alpn_select_cb'; Old: ''; Entry:
      @SSL_CTX_set_alpn_select_cb),
    (Lib: skSsl; Name: 'SSL_select_next_proto'; Old: ''; Entry:
      @SSL_select_next_proto),
    (Lib: skSsl; Name: 'SSL_CTX_set_num_tickets'; Old: ''; Entry:
      @SSL_CTX_set_num_tickets),
    (Lib: skSsl; Name: 'SSL_CTX_get_num_tickets'; Old: ''; Entry:
      @SSL_CTX_get_num_tickets),
    (Lib: skSsl; Name: 'SSL_CTX_get_security_level'; Old: ''; Entry:
      @SSL_CTX_get_security_level),
    (Lib: skSsl; Name: 'SSL_CTX_set_default_passwd_cb'; Old: ''; Entry:
      @SSL_CTX_set_default_passwd_cb),
    (Lib: skSsl; Name: 'SSL_CTX_set_default_passwd_cb_userdata'; Old: '';
      Entry: @SSL_CTX_set_default_passwd_cb_userdata),
    (Lib: skSsl; Name: 'SSL_CTX_use_certificate_chain_file'; Old: ''; Entry:
      @SSL_CTX_use_certificate_chain_file),
    (Lib: skSsl; Name: 'SSL_CTX_use_PrivateKey_file'; Old: ''; Entry:
      @SSL_CTX_use_PrivateKey_file),
    (Lib: skSsl; Name: 'SSL_CTX_check_private_key'; Old: ''; Entry:
      @SSL_CTX_check_private_key),
    (Lib: skSsl; Name: 'SSL_CTX_get_cert_store'; Old: ''; Entry:
      @SSL_CTX_get_cert_store),
    (Lib: skSsl; Name: 'SSL_CTX_load_verify_locations'; Old: ''; Entry:
      @SSL_CTX_load_verify_locations),
    (Lib: skSsl; Name: 'SSL_CTX_set_default_verify_paths'; Old: ''; Entry:
      @SSL_CTX_set_default_verify_paths),
    (Lib: skSsl; Name: 'SSL_CTX_set_keylog_callback'; Old: ''; Entry:
      @SSL_CTX_set_keylog_callback),
    (Lib: skSsl; Name: 'SSL_CTX_set_msg_callback'; Old: ''; Entry:
      @SSL_CTX_set_msg_callback),
    (Lib: skSsl; Name: 'SSL_new'; Old: ''; Entry: @SSL_new),
    (Lib: skSsl; Name: 'SSL_free'; Old: ''; Entry: @SSL_free),
    (Lib: skSsl; Name: 'SSL_get_error'; Old: ''; Entry: @SSL_get_error),
    (Lib: skSsl; Name: 'SSL_ctrl'; Old: ''; Entry: @SSL_ctrl),
    (Lib: skSsl; Name: 'SSL_set_fd'; Old: ''; Entry: @SSL_set_fd),
    (Lib: skSsl; Name: 'SSL_set_bio'; Old: ''; Entry: @SSL_set_bio),
    (Lib: skSsl; Name: 'SSL_get_rbio'; Old: ''; Entry: @SSL_get_rbio),
    (Lib: skSsl; Name: 'SSL_get_wbio'; Old: ''; Entry: @SSL_get_wbio),
    (Lib: skSsl; Name: 'SSL_get_verify_mode'; Old: ''; Entry:
      @SSL_get_verify_mode),
    (Lib: skSsl; Name: 'SSL_get_verify_callback'; Old: ''; Entry:
      @SSL_get_verify_callback),
    (Lib: skSsl; Name: 'SSL_set_verify'; Old: ''; Entry: @SSL_set_verify),
    (Lib: skSsl; Name: 'SSL_set_post_handshake_auth'; Old: ''; Entry:
      @SSL_set_post_handshake_auth),
    (Lib: skSsl; Name: 'SSL_set_connect_state'; Old: ''; Entry:
      @SSL_set_connect_state),
    (Lib: skSsl; Name: 'SSL_set_accept_state'; Old: ''; Entry:
      @SSL_set_accept_state),
    (Lib: skSsl; Name: 'SSL_get0_param'; Old: ''; Entry: @SSL_get0_param),
    (Lib: skSsl; Name: 'SSL_set_ex_data'; Old: ''; Entry: @SSL_set_ex_data),
    (Lib: skSsl; Name: 'SSL_get_ex_data'; Old: ''; Entry: @SSL_get_ex_data),
    (Lib: skSsl; Name: 'SSL_do_handshake'; Old: ''; Entry: @SSL_do_handshake),
    (Lib: skSsl; Name: 'SSL_is_init_finished'; Old: ''; Entry:
      @SSL_is_init_finished),
    (Lib: skSsl; Name: 'SSL_get1_peer_certificate'; Old:
      'SSL_get_peer_certificate'; Entry: @SSL_get1_peer_certificate),
    (Lib: skSsl; Name: 'SSL_get_SSL_CTX'; Old: ''; Entry: @SSL_get_SSL_CTX),
    (Lib: skSsl; Name: 'SSL_set_SSL_CTX'; Old: ''; Entry: @SSL_set_SSL_CTX),
    (Lib: skSsl; Name: 'SSL_get0_verified_chain'; Old: ''; Entry:
      @SSL_get0_verified_chain),
    (Lib: skSsl; Name: 'SSL_get_peer_cert_chain'; Old: ''; Entry:
      @SSL_get_peer_cert_chain),
    (Lib: skSsl; Name: 'SSL_get_ciphers'; Old: ''; Entry: @SSL_get_ciphers),
    (Lib: skSsl; Name: 'SSL_get_client_ciphers'; Old: ''; Entry:
      @SSL_get_client_ciphers),
    (Lib: skSsl; Name: 'SSL_get_current_cipher'; Old: ''; Entry:
      @SSL_get_current_cipher),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_name'; Old: ''; Entry:
      @SSL_CIPHER_get_name),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_version'; Old: ''; Entry:
      @SSL_CIPHER_get_version),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_id'; Old: ''; Entry:
      @SSL_CIPHER_get_id),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_bits'; Old: ''; Entry:
      @SSL_CIPHER_get_bits),
    (Lib: skSsl; Name: 'SSL_CIPHER_description'; Old: ''; Entry:
      @SSL_CIPHER_description),
    (Lib: skSsl; Name: 'SSL_CIPHER_is_aead'; Old: ''; Entry:
      @SSL_CIPHER_is_aead),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_cipher_nid'; Old: ''; Entry:
      @SSL_CIPHER_get_cipher_nid),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_digest_nid'; Old: ''; Entry:
      @SSL_CIPHER_get_digest_nid),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_kx_nid'; Old: ''; Entry:
      @SSL_CIPHER_get_kx_nid),
    (Lib: skSsl; Name: 'SSL_CIPHER_get_auth_nid'; Old: ''; Entry:
      @SSL_CIPHER_get_auth_nid),
    (Lib: skSsl; Name: 'SSL_get_version'; Old: ''; Entry: @SSL_get_version),
    (Lib: skSsl; Name: 'SSL_get0_alpn_selected'; Old: ''; Entry:
      @SSL_get0_alpn_selected),
    (Lib: skSsl; Name: 'SSL_get_current_compression'; Old: ''; Entry:
      @SSL_get_current_compression),
    (Lib: skSsl; Name: 'SSL_write_ex'; Old: ''; Entry: @SSL_write_ex),
    (Lib: skSsl; Name: 'SSL_read_ex'; Old: ''; Entry: @SSL_read_ex),
    (Lib: skSsl; Name: 'SSL_pending'; Old: ''; Entry: @SSL_pending),
    (Lib: skSsl; Name: 'SSL_shutdown'; Old: ''; Entry: @SSL_shutdown),
    (Lib: skSsl; Name: 'SSL_get_shutdown'; Old: ''; Entry: @SSL_get_shutdown),
    (Lib: skSsl; Name: 'SSL_set_shutdown'; Old: ''; Entry: @SSL_set_shutdown),
    (Lib: skSsl; Name: 'SSL_set_read_ahead'; Old: ''; Entry:
      @SSL_set_read_ahead),
    (Lib: skSsl; Name: 'SSL_session_reused'; Old: ''; Entry:
      @SSL_session_reused),
    (Lib: skSsl; Name: 'SSL_get_finished'; Old: ''; Entry: @SSL_get_finished),
    (Lib: skSsl; Name: 'SSL_get_peer_finished'; Old: ''; Entry:
      @SSL_get_peer_finished),
    (Lib: skSsl; Name: 'SSL_verify_client_post_handshake'; Old: ''; Entry:
      @SSL_verify_client_post_handshake),
    (Lib: skSsl; Name: 'SSL_get1_session'; Old: ''; Entry: @SSL_get1_session),
    (Lib: skSsl; Name: 'SSL_set_session'; Old: ''; Entry: @SSL_set_session),
    (Lib: skSsl; Name: 'SSL_SESSION_free'; Old: ''; Entry: @SSL_SESSION_free),
    (Lib: skSsl; Name: 'SSL_SESSION_get_id'; Old: ''; Entry:
      @SSL_SESSION_get_id),
    (Lib: skSsl; Name: 'SSL_SESSION_get_time'; Old: ''; Entry:
      @SSL_SESSION_get_time),
    (Lib: skSsl; Name: 'SSL_SESSION_get_timeout'; Old: ''; Entry:
      @SSL_SESSION_get_timeout),
    (Lib: skSsl; Name: 'SSL_SESSION_get_ticket_lifetime_hint'; Old: ''; Entry:
      @SSL_SESSION_get_ticket_lifetime_hint),
    (Lib: skSsl; Name: 'SSL_SESSION_has_ticket'; Old: ''; Entry:
      @SSL_SESSION_has_ticket),
    (Lib: skSsl; Name: 'SSL_get_servername'; Old: ''; Entry:
      @SSL_get_servername),
    (Lib: skSsl; Name: 'SSL_get_verify_result'; Old: ''; Entry:
      @SSL_get_verify_result),
    (Lib: skSsl; Name: 'SSL_set_msg_callback'; Old: ''; Entry:
      @SSL_set_msg_callback),
    (Lib: skCrypto; Name: 'ERR_peek_last_error'; Old: ''; Entry:
      @ERR_peek_last_error),
    (Lib: skCrypto; Name: 'ERR_get_error'; Old: ''; Entry: @ERR_get_error),
    (Lib: skCrypto; Name: 'ERR_clear_error'; Old: ''; Entry: @ERR_clear_error),
    (Lib: skCrypto; Name: 'ERR_reason_error_string'; Old: ''; Entry:
      @ERR_reason_error_string),
    (Lib: skCrypto; Name: 'OpenSSL_version'; Old: ''; Entry: @OpenSSL_version),
    (Lib: skCrypto; Name: 'OpenSSL_version_num'; Old: ''; Entry:
      @OpenSSL_version_num),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_set_flags'; Old: ''; Entry:
      @X509_VERIFY_PARAM_set_flags),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_clear_flags'; Old: ''; Entry:
      @X509_VERIFY_PARAM_clear_flags),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_get_flags'; Old: ''; Entry:
      @X509_VERIFY_PARAM_get_flags),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_set_hostflags'; Old: ''; Entry:
      @X509_VERIFY_PARAM_set_hostflags),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_set1_host'; Old: ''; Entry:
      @X509_VERIFY_PARAM_set1_host),
    (Lib: skCrypto; Name: 'X509_VERIFY_PARAM_set1_ip'; Old: ''; Entry:
      @X509_VERIFY_PARAM_set1_ip),
    (Lib: skCrypto; Name: 'X509_verify_cert_error_string'; Old: ''; Entry:
      @X509_verify_cert_error_string),
    (Lib: skCrypto; Name: 'X509_STORE_CTX_get_current_cert'; Old: ''; Entry:
      @X509_STORE_CTX_get_current_cert),
    (Lib: skCrypto; Name: 'X509_STORE_CTX_set_error'; Old: ''; Entry:
      @X509_STORE_CTX_set_error),
    (Lib: skCrypto; Name: 'X509_get_X509_PUBKEY'; Old: ''; Entry:
      @X509_get_X509_PUBKEY),
    (Lib: skCrypto; Name: 'i2d_X509_PUBKEY'; Old: ''; Entry: @i2d_X509_PUBKEY),
    (Lib: skCrypto; Name: 'EVP_sha256'; Old: ''; Entry: @EVP_sha256),
    (Lib: skCrypto; Name: 'EVP_Digest'; Old: ''; Entry: @EVP_Digest),
    (Lib: skCrypto; Name: 'a2i_IPADDRESS'; Old: ''; Entry: @a2i_IPADDRESS),
    (Lib: skCrypto; Name: 'ASN1_STRING_free'; Old: ''; Entry:
      @ASN1_STRING_free),
    (Lib: skCrypto; Name: 'ASN1_STRING_get0_data'; Old: ''; Entry:
      @ASN1_STRING_get0_data),
    (Lib: skCrypto; Name: 'ASN1_STRING_length'; Old: ''; Entry:
      @ASN1_STRING_length),
    (Lib: skCrypto; Name: 'ASN1_STRING_type'; Old: ''; Entry:
      @ASN1_STRING_type),
    (Lib: skCrypto; Name: 'ASN1_STRING_to_UTF8'; Old: ''; Entry:
      @ASN1_STRING_to_UTF8),
    (Lib: skCrypto; Name: 'CRYPTO_free'; Old: ''; Entry: @CRYPTO_free),
    (Lib: skCrypto; Name: 'X509_NAME_entry_count'; Old: ''; Entry:
      @X509_NAME_entry_count),
    (Lib: skCrypto; Name: 'X509_NAME_get_entry'; Old: ''; Entry:
      @X509_NAME_get_entry),
    (Lib: skCrypto; Name: 'X509_NAME_ENTRY_set'; Old: ''; Entry:
      @X509_NAME_ENTRY_set),
    (Lib: skCrypto; Name: 'X509_NAME_ENTRY_get_object'; Old: ''; Entry:
      @X509_NAME_ENTRY_get_object),
    (Lib: skCrypto; Name: 'X509_NAME_ENTRY_get_data'; Old: ''; Entry:
      @X509_NAME_ENTRY_get_data),
    (Lib: skCrypto; Name: 'OBJ_obj2txt'; Old: ''; Entry: @OBJ_obj2txt),
    (Lib: skCrypto; Name: 'OBJ_obj2nid'; Old: ''; Entry: @OBJ_obj2nid),
    (Lib: skCrypto; Name: 'OBJ_sn2nid'; Old: ''; Entry: @OBJ_sn2nid),
    (Lib: skCrypto; Name: 'OBJ_nid2sn'; Old: ''; Entry: @OBJ_nid2sn),
    (Lib: skCrypto; Name: 'OBJ_nid2ln'; Old: ''; Entry: @OBJ_nid2ln),
    (Lib: skCrypto; Name: 'OBJ_txt2obj'; Old: ''; Entry: @OBJ_txt2obj),
    (Lib: skCrypto; Name: 'OBJ_nid2obj'; Old: ''; Entry: @OBJ_nid2obj),
    (Lib: skCrypto; Name: 'ASN1_OBJECT_free'; Old: ''; Entry:
      @ASN1_OBJECT_free),
    (Lib: skCrypto; Name: 'COMP_get_type'; Old: ''; Entry: @COMP_get_type),
    (Lib: skCrypto; Name: 'X509_get_ext_d2i'; Old: ''; Entry:
      @X509_get_ext_d2i),
    (Lib: skCrypto; Name: 'GENERAL_NAMES_free'; Old: ''; Entry:
      @GENERAL_NAMES_free),
    (Lib: skCrypto; Name: 'AUTHORITY_INFO_ACCESS_free'; Old: ''; Entry:
      @AUTHORITY_INFO_ACCESS_free),
    (Lib: skCrypto; Name: 'CRL_DIST_POINTS_free'; Old: ''; Entry:
      @CRL_DIST_POINTS_free),
    (Lib: skCrypto; Name: 'i2t_ASN1_OBJECT'; Old: ''; Entry: @i2t_ASN1_OBJECT),
    (Lib: skCrypto; Name: 'GENERAL_NAME_print'; Old: ''; Entry:
      @GENERAL_NAME_print),
    (Lib: skCrypto; Name: 'OPENSSL_sk_num'; Old: ''; Entry: @OPENSSL_sk_num),
    (Lib: skCrypto; Name: 'OPENSSL_sk_value'; Old: ''; Entry:
      @OPENSSL_sk_value),
    (Lib: skCrypto; Name: 'OPENSSL_sk_find'; Old: ''; Entry: @OPENSSL_sk_find),
    (Lib: skCrypto; Name: 'X509_get_subject_name'; Old: ''; Entry:
      @X509_get_subject_name),
    (Lib: skCrypto; Name: 'X509_get_issuer_name'; Old: ''; Entry:
      @X509_get_issuer_name),
    (Lib: skCrypto; Name: 'X509_get_version'; Old: ''; Entry:
      @X509_get_version),
    (Lib: skCrypto; Name: 'X509_get_serialNumber'; Old: ''; Entry:
      @X509_get_serialNumber),
    (Lib: skCrypto; Name: 'i2a_ASN1_INTEGER'; Old: ''; Entry:
      @i2a_ASN1_INTEGER),
    (Lib: skCrypto; Name: 'X509_get0_notBefore'; Old: ''; Entry:
      @X509_get0_notBefore),
    (Lib: skCrypto; Name: 'X509_get0_notAfter'; Old: ''; Entry:
      @X509_get0_notAfter),
    (Lib: skCrypto; Name: 'ASN1_TIME_print'; Old: ''; Entry: @ASN1_TIME_print),
    (Lib: skCrypto; Name: 'X509_free'; Old: ''; Entry: @X509_free),
    (Lib: skCrypto; Name: 'i2d_X509'; Old: ''; Entry: @i2d_X509),
    (Lib: skCrypto; Name: 'X509_check_ca'; Old: ''; Entry: @X509_check_ca),
    (Lib: skCrypto; Name: 'X509_STORE_add_cert'; Old: ''; Entry:
      @X509_STORE_add_cert),
    (Lib: skCrypto; Name: 'X509_STORE_lock'; Old: ''; Entry: @X509_STORE_lock),
    (Lib: skCrypto; Name: 'X509_STORE_unlock'; Old: ''; Entry:
      @X509_STORE_unlock),
    (Lib: skCrypto; Name: 'X509_STORE_get0_objects'; Old: ''; Entry:
      @X509_STORE_get0_objects),
    (Lib: skCrypto; Name: 'X509_OBJECT_get_type'; Old: ''; Entry:
      @X509_OBJECT_get_type),
    (Lib: skCrypto; Name: 'X509_OBJECT_get0_X509'; Old: ''; Entry:
      @X509_OBJECT_get0_X509),
    (Lib: skCrypto; Name: 'BIO_new'; Old: ''; Entry: @BIO_new),
    (Lib: skCrypto; Name: 'BIO_s_mem'; Old: ''; Entry: @BIO_s_mem),
    (Lib: skCrypto; Name: 'BIO_new_mem_buf'; Old: ''; Entry: @BIO_new_mem_buf),
    (Lib: skCrypto; Name: 'BIO_free'; Old: ''; Entry: @BIO_free),
    (Lib: skCrypto; Name: 'BIO_up_ref'; Old: ''; Entry: @BIO_up_ref),
    (Lib: skCrypto; Name: 'BIO_ctrl'; Old: ''; Entry: @BIO_ctrl),
    (Lib: skCrypto; Name: 'BIO_ctrl_pending'; Old: ''; Entry:
      @BIO_ctrl_pending),
    (Lib: skCrypto; Name: 'BIO_read'; Old: ''; Entry: @BIO_read),
    (Lib: skCrypto; Name: 'BIO_write'; Old: ''; Entry: @BIO_write),
    (Lib: skCrypto; Name: 'BIO_gets'; Old: ''; Entry: @BIO_gets),
    (Lib: skCrypto; Name: 'BIO_set_flags'; Old: ''; Entry: @BIO_set_flags),
    (Lib: skCrypto; Name: 'BIO_clear_flags'; Old: ''; Entry: @BIO_clear_flags),
    (Lib: skCrypto; Name: 'PEM_read_bio_X509'; Old: ''; Entry:
      @PEM_read_bio_X509),
    (Lib: skCrypto; Name: 'd2i_X509_bio'; Old: ''; Entry: @d2i_X509_bio),
    (Lib: skMaybe; Name: 'PEM_read_bio_DHparams'; Old: ''; Entry:
      @PEM_read_bio_DHparams),
    (Lib: skMaybe; Name: 'DH_free'; Old: ''; Entry: @DH_free),
    (Lib: skCrypto; Name: 'X509_get_default_cert_file_env'; Old: ''; Entry:
      @X509_get_default_cert_file_env),
    (Lib: skCrypto; Name: 'X509_get_default_cert_file'; Old: ''; Entry:
      @X509_get_default_cert_file),
    (Lib: skCrypto; Name: 'X509_get_default_cert_dir_env'; Old: ''; Entry:
      @X509_get_default_cert_dir_env),
    (Lib: skCrypto; Name: 'X509_get_default_cert_dir'; Old: ''; Entry:
      @X509_get_default_cert_dir),
    (Lib: skCrypto; Name: 'RAND_add'; Old: ''; Entry: @RAND_add_),
    (Lib: skCrypto; Name: 'RAND_bytes'; Old: ''; Entry: @RAND_bytes_),
    (Lib: skCrypto; Name: 'RAND_status'; Old: ''; Entry: @RAND_status_));

var
  LibLock, KeylogLock: TRTLCriticalSection;
  LibSsl, LibCrypto: TLibHandle;
  LibTried, LibOk: Boolean;
  LibMajor: Integer;
  SslFileName, CryptoFileName: string;

{$IFDEF UNIX}
function c_errno: PLongInt; cdecl; external 'c' name '__errno_location';
{$ELSE}
var
  { errno of the C runtime OpenSSL uses }
  c_errno: function: PLongInt; cdecl;
{$ENDIF}

procedure ClearErrno;
begin
  {$IFDEF WINDOWS}
  { the C runtime was not found }
  if c_errno = nil then
    Exit;
  {$ENDIF}
  c_errno()^ := 0;
end;

function GetErrno: Integer;
begin
  {$IFDEF WINDOWS}
  if c_errno = nil then
    Exit(0);
  {$ENDIF}
  Result := c_errno()^;
end;

{ Loads both files and every entry point, or nothing. }
function LoadPair(const SslFile, CryptoFile: string): Boolean;
var
  I: Integer;
  P: Pointer;
  H: TLibHandle;
begin
  Result := False;
  { the second file needs the first, so load that one first }
  LibCrypto := LoadLibrary(CryptoFile);
  if LibCrypto = HANDLE_NONE then
    Exit;
  LibSsl := LoadLibrary(SslFile);
  if LibSsl <> HANDLE_NONE then
  begin
    Result := True;
    for I := 0 to High(ENTRY_POINTS) do
    begin
      H := LibSsl;
      if ENTRY_POINTS[I].Lib = skCrypto then
        H := LibCrypto;
      P := GetProcAddress(H, ENTRY_POINTS[I].Name);
      { older libraries know it by another name }
      if (P = nil) and (ENTRY_POINTS[I].Old <> '') then
        P := GetProcAddress(H, ENTRY_POINTS[I].Old);
      { a function that may be missing stays nil }
      if (P = nil) and (ENTRY_POINTS[I].Lib = skMaybe) then
        P := GetProcAddress(LibCrypto, ENTRY_POINTS[I].Name)
      else if P = nil then
      begin
        { one is missing: the files are of no use }
        Result := False;
        Break;
      end;
      ENTRY_POINTS[I].Entry^ := P;
    end;
    if not Result then
      UnloadLibrary(LibSsl);
  end;
  if not Result then
    UnloadLibrary(LibCrypto);
end;

{$IFDEF UNIX}
{ OpenSSL writes with write(), which has no way to refuse SIGPIPE }
procedure IgnoreSigPipe;
var
  Old: SigActionRec;
begin
  { only if the program has not chosen something itself }
  if (FpSigAction(SIGPIPE, nil, @Old) = 0) and
    (PtrUInt(Pointer(Old.sa_handler)) = SIG_DFL) then
    FpSignal(SIGPIPE, SignalHandler(SIG_IGN));
end;
{$ENDIF}

function LoadOpenSsl: Boolean;
const
  {$IFDEF WINDOWS}
    {$IFDEF WIN64}
      {$IFDEF CPUAARCH64}
  FILES: array[0..1, 0..1] of string = (
    ('libssl-3-arm64.dll', 'libcrypto-3-arm64.dll'),
    ('libssl-1_1-arm64.dll', 'libcrypto-1_1-arm64.dll'));
      {$ELSE}
  FILES: array[0..1, 0..1] of string = (
    ('libssl-3-x64.dll', 'libcrypto-3-x64.dll'),
    ('libssl-1_1-x64.dll', 'libcrypto-1_1-x64.dll'));
      {$ENDIF}
    {$ELSE}
  FILES: array[0..1, 0..1] of string = (
    ('libssl-3.dll', 'libcrypto-3.dll'),
    ('libssl-1_1.dll', 'libcrypto-1_1.dll'));
    {$ENDIF}
  {$ELSE}
  FILES: array[0..1, 0..1] of string = (
    ('libssl.so.3', 'libcrypto.so.3'),
    ('libssl.so.1.1', 'libcrypto.so.1.1'));
  {$ENDIF}
var
  I: Integer;
begin
  Result := False;
  { the program named the files itself }
  if SslFileName <> '' then
    Result := LoadPair(SslFileName, CryptoFileName)
  else
    for I := 0 to High(FILES) do
    begin
      { the newest version first }
      Result := LoadPair(FILES[I, 0], FILES[I, 1]);
      if Result then
        Break;
    end;
  if not Result then
    Exit;
  { the first digits of the version number }
  LibMajor := OpenSSL_version_num() shr 28;
  {$IFDEF UNIX}
  IgnoreSigPipe;
  {$ELSE}
  Pointer(c_errno) := GetProcAddress(LoadLibrary('ucrtbase.dll'), '_errno');
  {$ENDIF}
end;

function SslAvailable: Boolean;
begin
  EnterCriticalSection(LibLock);
  try
    { look for the library only once }
    if not LibTried then
    begin
      LibTried := True;
      LibOk := LoadOpenSsl;
    end;
    Result := LibOk;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

procedure NeedSsl;
begin
  if not SslAvailable then
    raise EPyImportError.Create('OpenSSL 1.1.1 or later was not found');
end;

function CryptoEntryPoint(const Name: string): Pointer;
begin
  NeedSsl;
  Result := GetProcAddress(LibCrypto, Name);
end;

procedure UseSslLibraries(const SslFile, CryptoFile: string);
begin
  EnterCriticalSection(LibLock);
  try
    { too late to take other files }
    if LibTried and LibOk then
      raise EPyRuntimeError.Create('OpenSSL is already loaded');
    { look again, now with the new names }
    LibTried := False;
    SslFileName := SslFile;
    CryptoFileName := CryptoFile;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

function OpenSSLVersion: string;
begin
  NeedSsl;
  Result := OpenSSL_version(0);
end;

function OpenSSLVersionNumber: QWord;
begin
  NeedSsl;
  Result := OpenSSL_version_num();
end;

{ parse_openssl_version }
function OpenSSLVersionInfo: TIntArray;
var
  V: QWord;
begin
  V := OpenSSLVersionNumber;
  Result := nil;
  SetLength(Result, 5);
  { five fields packed into one number }
  Result[4] := V and $F;
  Result[3] := (V shr 4) and $FF;
  Result[2] := (V shr 12) and $FF;
  Result[1] := (V shr 20) and $FF;
  Result[0] := (V shr 28) and $FF;
end;

{ ---- exceptions ---- }

constructor ESSLError.CreateSsl(AErrno: Integer; const Text: string);
begin
  CreateErrno(AErrno, Text);
  { CreateErrno would put the number in front of the text }
  Message := Text;
end;

function ESSLError.PyName: string;
begin
  Result := 'SSLError';
end;

function ESSLEOFError.PyName: string;
begin
  Result := 'SSLEOFError';
end;

function ESSLZeroReturnError.PyName: string;
begin
  Result := 'SSLZeroReturnError';
end;

function ESSLWantReadError.PyName: string;
begin
  Result := 'SSLWantReadError';
end;

function ESSLWantWriteError.PyName: string;
begin
  Result := 'SSLWantWriteError';
end;

function ESSLSyscallError.PyName: string;
begin
  Result := 'SSLSyscallError';
end;

function ESSLCertVerificationError.PyName: string;
begin
  Result := 'SSLCertVerificationError';
end;

{ ERR_GET_LIB and ERR_GET_REASON }
procedure SplitError(Code: QWord; out Lib, Reason: LongWord);
begin
  { the number is built in another way since version 3 }
  if LibMajor < 3 then
  begin
    Lib := (Code shr 24) and $FF;
    Reason := Code and $FFF;
  end
  { this bit marks an error of the system }
  else if Code and $80000000 <> 0 then
  begin
    Lib := ERR_LIB_SYS;
    Reason := Code and $7FFFFFFF;
  end
  else
  begin
    Lib := (Code shr 23) and $FF;
    Reason := Code and $7FFFFF;
  end;
end;

function IsError(Code: QWord; Lib, Reason: LongWord): Boolean;
var
  L, R: LongWord;
begin
  SplitError(Code, L, R);
  Result := (L = Lib) and (R = Reason);
end;

function LibraryName(Lib: LongWord): string;
var
  I: Integer;
begin
  for I := 0 to High(SSL_LIBRARY_NAMES) do
    if SSL_LIBRARY_NAMES[I].Lib = Lib then
      Exit(SSL_LIBRARY_NAMES[I].Name);
  Result := '';
end;

function ReasonName(Lib, Reason: LongWord): string;
var
  Lo, Hi, Mid: Integer;
  Key, Have: QWord;
begin
  Result := '';
  { one number for both, as the table is sorted by it }
  Key := QWord(Lib) shl 32 or Reason;
  Lo := 0;
  Hi := High(SSL_REASON_NAMES);
  { halve the range until it is found }
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Have := QWord(SSL_REASON_NAMES[Mid].Lib) shl 32 or
      SSL_REASON_NAMES[Mid].Reason;
    if Have = Key then
      Exit(SSL_REASON_NAMES[Mid].Name);
    if Have < Key then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
end;

{ fill_and_set_sslerror. Conn may be nil. }
function NewSslError(Conn: TSSLConnection; Cls: ESSLErrorClass;
  AErrno: Integer; Text: string; Line: Integer; Code: QWord): ESSLError;
var
  Lib, Reason: LongWord;
  LibName, RName, Verify, Msg: string;
  VerifyCode: Integer;
  P: PAnsiChar;
begin
  LibName := '';
  RName := '';
  Verify := '';
  VerifyCode := 0;
  if Code <> 0 then
  begin
    SplitError(Code, Lib, Reason);
    RName := ReasonName(Lib, Reason);
    LibName := LibraryName(Lib);
    { without a text of our own take the one of the library }
    if Text = '' then
    begin
      P := ERR_reason_error_string(CULong(Code));
      if P <> nil then
        Text := P;
    end;
  end;
  if Text = '' then
    Text := 'unknown error';
  { say why the certificate was refused }
  if (Conn <> nil) and (Cls = ESSLCertVerificationError) then
  begin
    VerifyCode := SSL_get_verify_result(Conn.FSsl);
    case VerifyCode of
      X509_V_ERR_HOSTNAME_MISMATCH:
        Verify := 'Hostname mismatch, certificate is not valid for ''' +
          Conn.FServerHostname + '''.';
      X509_V_ERR_IP_ADDRESS_MISMATCH:
        Verify := 'IP address mismatch, certificate is not valid for ''' +
          Conn.FServerHostname + '''.';
    else
      Verify := X509_verify_cert_error_string(VerifyCode);
    end;
  end;
  { the text begins with what is known of the error }
  if (Verify <> '') and (RName <> '') and (LibName <> '') then
    Msg := Format('[%s: %s] %s: %s (_ssl.c:%d)',
      [LibName, RName, Text, Verify, Line])
  else if (RName <> '') and (LibName <> '') then
    Msg := Format('[%s: %s] %s (_ssl.c:%d)', [LibName, RName, Text, Line])
  else if LibName <> '' then
    Msg := Format('[%s] %s (_ssl.c:%d)', [LibName, Text, Line])
  else
    Msg := Format('%s (_ssl.c:%d)', [Text, Line]);
  Result := Cls.CreateSsl(AErrno, Msg);
  Result.Reason := RName;
  Result.Library_ := LibName;
  Result.VerifyCode := VerifyCode;
  Result.VerifyMessage := Verify;
end;

{ _setSSLError(state, NULL, 0, ...): the last error in OpenSSL's queue }
procedure RaiseLastError(Line: Integer);
var
  Code: QWord;
  Lib, Reason: LongWord;
  E: ESSLError;
begin
  Code := ERR_peek_last_error();
  SplitError(Code, Lib, Reason);
  E := NewSslError(nil, ESSLError, Integer(Reason), '', Line, Code);
  { the next call must not find this error again }
  ERR_clear_error();
  raise E;
end;

{ _setSSLError(state, text, 0, ...) }
procedure RaiseTextError(const Text: string; Line: Integer);
begin
  ERR_clear_error();
  raise NewSslError(nil, ESSLError, 0, Text, Line, 0);
end;

{ after a call that reads files: the C error if there is one }
procedure RaiseFileError(Line: Integer);
var
  E: Integer;
begin
  E := GetErrno;
  { the system knows the reason best }
  if E <> 0 then
  begin
    ERR_clear_error();
    raise PyOSError(E);
  end;
  RaiseLastError(Line);
end;

{ keeps the exception being handled; it comes out of the TLS call that is
  on the stack }
procedure Keep(var Slot: Exception);
begin
  { only the last one is kept }
  FreeAndNil(Slot);
  Slot := Exception(AcquireExceptionObject);
end;

procedure RaiseKept(var Slot: Exception);
var
  E: Exception;
begin
  E := Slot;
  { cleared first, so that it is raised only once }
  Slot := nil;
  raise E;
end;

{ ---- small helpers ---- }

function Str(P: PAnsiChar): string;
begin
  if P = nil then
    Result := ''
  else
    Result := P;
end;

function RawToBytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function BytesToRaw(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

function MemToBytes(P: Pointer; Len: SizeInt): TByteArray;
begin
  Result := nil;
  SetLength(Result, Len);
  if Len > 0 then
    Move(P^, Result[0], Len);
end;

{ PyUnicode_FromStringAndSize: only valid UTF-8 passes }
function Utf8Of(P: Pointer; Len: SizeInt): string;
var
  B: TByteArray;
begin
  B := MemToBytes(P, Len);
  Result := CodecDecodeBytes(B, 'utf-8');
end;

function DataOf(const B: TByteArray): PByte;
begin
  if B = nil then
    Result := nil
  else
    Result := @B[0];
end;

{ a memory BIO over B; BIO_new_mem_buf wants an address even for nothing }
function BioOf(const B: TByteArray): Pointer;
begin
  { any address will do }
  if B = nil then
    Result := BIO_new_mem_buf(PAnsiChar(''), 0)
  else
    Result := BIO_new_mem_buf(@B[0], Length(B));
end;

function PyHex(V: Int64): string;
begin
  Result := '0x' + LowerCase(HexStr(LongWord(V and $FFFFFFFF), 8));
  { without the zeros in front }
  while (Length(Result) > 3) and (Result[3] = '0') do
    Delete(Result, 3, 1);
end;

procedure AddStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ ---- certificates ---- }

{ _asn1obj2py }
function ObjText(Obj: Pointer; NoName: LongInt): string;
var
  Len: LongInt;
begin
  Result := '';
  { the first call only asks for the length }
  Len := OBJ_obj2txt(nil, 0, Obj, NoName);
  if Len < 0 then
    RaiseLastError(1020);
  if Len = 0 then
    Exit;
  { one more for the zero byte at the end }
  SetLength(Result, Len + 1);
  Len := OBJ_obj2txt(PAnsiChar(Result), Len + 1, Obj, NoName);
  if Len < 0 then
    RaiseLastError(1035);
  SetLength(Result, Len);
end;

{ _create_tuple_for_X509_NAME }
function DecodeName(Name: Pointer): TSSLName;
var
  I, Level, Len: Integer;
  Entry, Value, Buf: Pointer;
  Rdn: TSSLRdn;
  Attr: TSSLNameAttr;
begin
  Result := nil;
  Rdn := nil;
  Level := -1;
  for I := 0 to X509_NAME_entry_count(Name) - 1 do
  begin
    Entry := X509_NAME_get_entry(Name, I);
    { this part belongs to another group than the last one }
    if (Level >= 0) and (Level <> X509_NAME_ENTRY_set(Entry)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Rdn;
      Rdn := nil;
    end;
    Level := X509_NAME_ENTRY_set(Entry);
    Value := X509_NAME_ENTRY_get_data(Entry);
    Attr.Key := ObjText(X509_NAME_ENTRY_get_object(Entry), 0);
    Attr.IsBytes := ASN1_STRING_type(Value) = V_ASN1_BIT_STRING;
    { these are no text }
    if Attr.IsBytes then
      Attr.Value := BytesToRaw(MemToBytes(ASN1_STRING_get0_data(Value),
        ASN1_STRING_length(Value)))
    else
    begin
      Buf := nil;
      Len := ASN1_STRING_to_UTF8(@Buf, Value);
      if Len < 0 then
        RaiseLastError(1073);
      try
        Attr.Value := Utf8Of(Buf, Len);
      finally
        CRYPTO_free(Buf, 'ssl', 0);
      end;
    end;
    SetLength(Rdn, Length(Rdn) + 1);
    Rdn[High(Rdn)] := Attr;
  end;
  { the last group }
  if Rdn <> nil then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Rdn;
  end;
end;

{ what a print function wrote to Bio }
function BioLine(Bio: Pointer; Line: Integer): string;
var
  Buf: array[0..2047] of AnsiChar;
  Len: LongInt;
begin
  Len := BIO_gets(Bio, @Buf[0], SizeOf(Buf) - 1);
  if Len < 0 then
    RaiseLastError(Line);
  Result := Utf8Of(@Buf[0], Len);
end;

function IpText(P: PByte; Len: LongInt): string;
var
  I: Integer;
  H: string;
begin
  Result := '';
  if Len = 4 then
    Result := Format('%d.%d.%d.%d', [P[0], P[1], P[2], P[3]])
  else if Len = 16 then
    for I := 0 to 7 do
    begin
      { two bytes in capital letters, without zeros in front }
      H := UpperCase(Copy(PyHex(P[2 * I] shl 8 or P[2 * I + 1]), 3, 4));
      if I > 0 then
        Result := Result + ':';
      Result := Result + H;
    end
  else
    Result := '<invalid>';
end;

{ _get_peer_alt_names }
procedure DecodeAltNames(Cert, Bio: Pointer; var Res: TSSLCert);
var
  Names: Pointer;
  G: PGeneralName;
  S: PAsn1String;
  Item: TSSLAltName;
  Buf: array[0..2047] of AnsiChar;
  I, P: Integer;
  Len: LongInt;
  Text: string;
begin
  Names := X509_get_ext_d2i(Cert, NID_subject_alt_name, nil, nil);
  { the certificate has no other names }
  if Names = nil then
    Exit;
  Res.HasSubjectAltName := True;
  try
    for I := 0 to OPENSSL_sk_num(Names) - 1 do
    begin
      G := OPENSSL_sk_value(Names, I);
      { most kinds hold a text; the others are read in their own way }
      S := G^.D;
      Item.Value := '';
      Item.DirName := nil;
      case G^.Kind of
        GEN_DIRNAME:
          begin
            Item.Kind := 'DirName';
            Item.DirName := DecodeName(G^.D);
          end;
        GEN_EMAIL, GEN_DNS, GEN_URI:
          begin
            case G^.Kind of
              GEN_EMAIL: Item.Kind := 'email';
              GEN_DNS: Item.Kind := 'DNS';
            else
              Item.Kind := 'URI';
            end;
            Item.Value := Utf8Of(S^.Data, S^.Length);
          end;
        GEN_RID:
          begin
            Item.Kind := 'Registered ID';
            Len := i2t_ASN1_OBJECT(@Buf[0], SizeOf(Buf) - 1, G^.D);
            if Len < 0 then
              RaiseLastError(1303);
            if Len >= SizeOf(Buf) then
              Item.Value := '<INVALID>'
            else
              Item.Value := Utf8Of(@Buf[0], Len);
          end;
        GEN_IPADD:
          begin
            Item.Kind := 'IP Address';
            Item.Value := IpText(S^.Data, S^.Length);
          end;
      { the library writes the rare kinds as "kind:value" }
      else
        BIO_ctrl(Bio, BIO_CTRL_RESET, 0, nil);
        GENERAL_NAME_print(Bio, G);
        Text := BioLine(Bio, 1383);
        P := Pos(':', Text);
        if P = 0 then
          raise EPyValueError.Create('Invalid value ' + Copy(Text, 1, 200));
        Item.Kind := Copy(Text, 1, P - 1);
        Item.Value := Copy(Text, P + 1, MaxInt);
      end;
      SetLength(Res.SubjectAltName, I + 1);
      Res.SubjectAltName[I] := Item;
    end;
  finally
    GENERAL_NAMES_free(Names);
  end;
end;

{ _get_aia_uri }
function DecodeAia(Cert: Pointer; Nid: LongInt): TStringArray;
var
  Info: Pointer;
  D: PAccessDescription;
  S: PAsn1String;
  I: Integer;
begin
  Result := nil;
  Info := X509_get_ext_d2i(Cert, NID_info_access, nil, nil);
  if Info = nil then
    Exit;
  try
    for I := 0 to OPENSSL_sk_num(Info) - 1 do
    begin
      D := OPENSSL_sk_value(Info, I);
      { another service, or no address }
      if (OBJ_obj2nid(D^.Method) <> Nid) or
        (D^.Location^.Kind <> GEN_URI) then
        Continue;
      S := D^.Location^.D;
      AddStr(Result, Utf8Of(S^.Data, S^.Length));
    end;
  finally
    AUTHORITY_INFO_ACCESS_free(Info);
  end;
end;

{ _get_crl_dp }
function DecodeCrlDp(Cert: Pointer): TStringArray;
var
  Dps, Names: Pointer;
  Dp: PDistPoint;
  G: PGeneralName;
  S: PAsn1String;
  I, J: Integer;
begin
  Result := nil;
  Dps := X509_get_ext_d2i(Cert, NID_crl_distribution_points, nil, nil);
  if Dps = nil then
    Exit;
  try
    for I := 0 to OPENSSL_sk_num(Dps) - 1 do
    begin
      Dp := OPENSSL_sk_value(Dps, I);
      { a relative name is no list of general names }
      if (Dp^.DistPoint = nil) or (Dp^.DistPoint^.Kind <> 0) then
        Continue;
      Names := Dp^.DistPoint^.FullName;
      for J := 0 to OPENSSL_sk_num(Names) - 1 do
      begin
        G := OPENSSL_sk_value(Names, J);
        if G^.Kind <> GEN_URI then
          Continue;
        S := G^.D;
        AddStr(Result, Utf8Of(S^.Data, S^.Length));
      end;
    end;
  finally
    CRL_DIST_POINTS_free(Dps);
  end;
end;

function EmptyCert(State: TSSLCertState): TSSLCert;
begin
  Result.State := State;
  Result.Subject := nil;
  Result.Issuer := nil;
  Result.Version := 0;
  Result.SerialNumber := '';
  Result.NotBefore := '';
  Result.NotAfter := '';
  Result.HasSubjectAltName := False;
  Result.SubjectAltName := nil;
  Result.OCSP := nil;
  Result.CaIssuers := nil;
  Result.CrlDistributionPoints := nil;
end;

{ _decode_certificate }
function DecodeX509(Cert: Pointer): TSSLCert;
var
  Bio: Pointer;
begin
  Result := EmptyCert(csFull);
  Result.Subject := DecodeName(X509_get_subject_name(Cert));
  Result.Issuer := DecodeName(X509_get_issuer_name(Cert));
  { the number in the file begins with 0 }
  Result.Version := X509_get_version(Cert) + 1;
  Bio := BIO_new(BIO_s_mem());
  if Bio = nil then
    raise ESSLError.Create('failed to allocate BIO');
  try
    i2a_ASN1_INTEGER(Bio, X509_get_serialNumber(Cert));
    Result.SerialNumber := BioLine(Bio, 1623);
    { empty it for the next text }
    BIO_ctrl(Bio, BIO_CTRL_RESET, 0, nil);
    ASN1_TIME_print(Bio, X509_get0_notBefore(Cert));
    Result.NotBefore := BioLine(Bio, 1640);
    BIO_ctrl(Bio, BIO_CTRL_RESET, 0, nil);
    ASN1_TIME_print(Bio, X509_get0_notAfter(Cert));
    Result.NotAfter := BioLine(Bio, 1657);
    DecodeAltNames(Cert, Bio, Result);
    Result.OCSP := DecodeAia(Cert, NID_ad_OCSP);
    Result.CaIssuers := DecodeAia(Cert, NID_ad_ca_issuers);
    Result.CrlDistributionPoints := DecodeCrlDp(Cert);
  finally
    BIO_free(Bio);
  end;
end;

{ _certificate_to_der }
function X509ToDer(Cert: Pointer): TByteArray;
var
  Buf: Pointer;
  Len: LongInt;
begin
  Buf := nil;
  Len := i2d_X509(Cert, @Buf);
  if Len < 0 then
    RaiseLastError(1739);
  Result := MemToBytes(Buf, Len);
  CRYPTO_free(Buf, 'ssl', 0);
end;

function DecodeCertFile(const Path: string): TSSLCert;
var
  F: TFileIO;
  Data: TByteArray;
  Bio, Cert: Pointer;
begin
  NeedSsl;
  { any trouble with the file gives the same error }
  try
    F := TFileIO.Create(Path);
  except
    on E: EPyOSError do
      raise ESSLError.Create('Can''t open file');
  end;
  try
    Data := F.ReadAll;
  finally
    F.Free;
  end;
  Bio := BioOf(Data);
  Cert := nil;
  if Bio <> nil then
  begin
    Cert := PEM_read_bio_X509(Bio, nil, nil, nil);
    BIO_free(Bio);
  end;
  if Cert = nil then
  begin
    ERR_clear_error();
    raise ESSLError.Create('Error decoding PEM-encoded file');
  end;
  try
    Result := DecodeX509(Cert);
  finally
    X509_free(Cert);
  end;
end;

function DecodeCert(const Der: TByteArray): TSSLCert;
var
  Bio, Cert: Pointer;
begin
  NeedSsl;
  Bio := BioOf(Der);
  Cert := nil;
  if Bio <> nil then
  begin
    Cert := d2i_X509_bio(Bio, nil);
    BIO_free(Bio);
  end;
  if Cert = nil then
  begin
    ERR_clear_error();
    raise ESSLError.Create('Error decoding DER-encoded data');
  end;
  try
    Result := DecodeX509(Cert);
  finally
    X509_free(Cert);
  end;
end;

function BytesReprRaw(const S: RawByteString): string;
var
  I: Integer;
  Q: AnsiChar;
begin
  Q := '''';
  { single quotes, unless this saves a backslash }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"';
  Result := 'b' + Q;
  for I := 1 to Length(S) do
    case S[I] of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
      { all plain letters but the backslash }
      ' '..'[', ']'..'~':
        if S[I] = Q then
          Result := Result + '\' + Q
        else
          Result := Result + S[I];
    else
      Result := Result + '\x' + LowerCase(HexStr(Ord(S[I]), 2));
    end;
  Result := Result + Q;
end;

{ the repr of a tuple of ready items }
function TupleRepr(const Items: TStringArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Items[I];
  end;
  { a tuple with one item needs the comma }
  if Length(Items) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function NameRepr(const Name: TSSLName): string;
var
  I, J: Integer;
  Rdns, Attrs: TStringArray;
  V: string;
begin
  Rdns := nil;
  for I := 0 to High(Name) do
  begin
    Attrs := nil;
    for J := 0 to High(Name[I]) do
    begin
      if Name[I][J].IsBytes then
        V := BytesReprRaw(Name[I][J].Value)
      else
        V := PythonReprStr(Name[I][J].Value);
      AddStr(Attrs, '(' + PythonReprStr(Name[I][J].Key) + ', ' + V + ')');
    end;
    AddStr(Rdns, TupleRepr(Attrs));
  end;
  Result := TupleRepr(Rdns);
end;

function CertRepr(const Cert: TSSLCert): string;
var
  I: Integer;
  Items: TStringArray;

  procedure Add(const Key, Value: string);
  begin
    if Result <> '{' then
      Result := Result + ', ';
    Result := Result + PythonReprStr(Key) + ': ' + Value;
  end;

  procedure AddList(const Key: string; const List: TStringArray);
  var
    J: Integer;
  begin
    { Python leaves an empty list out }
    if List = nil then
      Exit;
    Items := nil;
    for J := 0 to High(List) do
      AddStr(Items, PythonReprStr(List[J]));
    Add(Key, TupleRepr(Items));
  end;

begin
  if Cert.State = csNone then
    Exit('None');
  Result := '{';
  if Cert.State = csFull then
  begin
    Add('subject', NameRepr(Cert.Subject));
    Add('issuer', NameRepr(Cert.Issuer));
    Add('version', IntToStr(Cert.Version));
    Add('serialNumber', PythonReprStr(Cert.SerialNumber));
    Add('notBefore', PythonReprStr(Cert.NotBefore));
    Add('notAfter', PythonReprStr(Cert.NotAfter));
    if Cert.HasSubjectAltName then
    begin
      Items := nil;
      for I := 0 to High(Cert.SubjectAltName) do
        if Cert.SubjectAltName[I].Kind = 'DirName' then
          AddStr(Items, '(''DirName'', ' +
            NameRepr(Cert.SubjectAltName[I].DirName) + ')')
        else
          AddStr(Items, '(' + PythonReprStr(Cert.SubjectAltName[I].Kind) +
            ', ' + PythonReprStr(Cert.SubjectAltName[I].Value) + ')');
      Add('subjectAltName', TupleRepr(Items));
    end;
    AddList('OCSP', Cert.OCSP);
    AddList('caIssuers', Cert.CaIssuers);
    AddList('crlDistributionPoints', Cert.CrlDistributionPoints);
  end;
  Result := Result + '}';
end;

{ ---- distrusted keys ---- }

const
  { Modules/_ssl/distrusted_spki.h: the SHA-256 of public keys no chain
    may contain, whatever the root store says }
  DISTRUSTED_SPKI: array[0..7, 0..31] of Byte = (
    { CN=EM OV TLS CA - G3B,O=eMudhra BV,C=NL }
    ($43, $BF, $FA, $19, $D6, $EF, $65, $14, $51, $F6, $84, $1E,
     $01, $99, $31, $E9, $6F, $6F, $2E, $AE, $FF, $28, $AB, $4B,
     $6F, $1C, $E4, $57, $6D, $E2, $71, $7B),
    { CN=EM DV TLS CA - G3C,O=eMudhra Inc,C=US }
    ($49, $DD, $35, $3D, $C2, $B9, $19, $A3, $77, $06, $45, $11,
     $7D, $0E, $60, $C1, $61, $15, $E7, $D1, $BC, $25, $9E, $EF,
     $E7, $34, $B0, $0E, $A4, $34, $FE, $5F),
    { CN=EM EV TLS CA - G3C,O=eMudhra Inc,C=US }
    ($5C, $06, $60, $A2, $B1, $64, $91, $0D, $8F, $F5, $89, $C1,
     $8E, $14, $55, $2E, $9E, $0E, $C2, $37, $DC, $EF, $E2, $CB,
     $73, $6D, $41, $A4, $81, $1F, $81, $A0),
    { CN=EM OV TLS CA - G3C,O=eMudhra Inc,C=US }
    ($63, $EC, $EF, $EE, $43, $1D, $49, $52, $3B, $C1, $13, $6C,
     $4E, $72, $D0, $20, $6A, $47, $70, $86, $CA, $F6, $06, $CD,
     $5C, $F0, $25, $68, $6C, $10, $9C, $F8),
    { CN=EM OV CS CA - G3C,O=eMudhra Inc,C=US }
    ($92, $C0, $63, $D6, $7E, $8F, $14, $DB, $71, $D2, $88, $E1,
     $12, $66, $FF, $DA, $F6, $9C, $BF, $11, $5F, $7B, $AB, $14,
     $F3, $BC, $2F, $68, $D2, $5E, $0E, $30),
    { CN=EM EV TLS CA - G3B,O=eMudhra BV,C=NL }
    ($E0, $25, $4C, $7F, $CD, $C2, $65, $E2, $F0, $F8, $A4, $28,
     $DA, $BB, $75, $AB, $4A, $E0, $39, $B4, $87, $2D, $62, $F5,
     $EE, $57, $F0, $87, $7D, $5A, $8A, $41),
    { CN=EM DV TLS CA - G3B,O=eMudhra BV,C=NL }
    ($EB, $ED, $64, $75, $C2, $C2, $D8, $0F, $CB, $19, $9F, $3F,
     $E8, $DD, $6E, $6B, $3C, $E6, $0B, $77, $EB, $15, $D4, $E4,
     $2C, $3D, $EC, $0C, $6F, $5B, $51, $05),
    { CN=EM OV CS CA - G3B,O=eMudhra BV,C=NL }
    ($EC, $4F, $FA, $1A, $D0, $AC, $88, $08, $13, $14, $B7, $AA,
     $FF, $EF, $6A, $91, $F9, $7C, $D5, $72, $91, $BB, $5B, $A6,
     $86, $C5, $41, $5F, $5E, $B4, $F6, $B6));

function HasDistrustedKey(Cert: Pointer): Integer;
var
  Spki: Pointer;
  Len: LongInt;
  Digest: array[0..63] of Byte;
  DigestLen: LongWord;
  Ok: LongInt;
  I: Integer;
begin
  Spki := nil;
  { the public key in the form that the sums were made from }
  Len := i2d_X509_PUBKEY(X509_get_X509_PUBKEY(Cert), @Spki);
  if (Len <= 0) or (Spki = nil) then
    Exit(-1);
  DigestLen := 0;
  Ok := EVP_Digest(Spki, Len, @Digest[0], @DigestLen, EVP_sha256(), nil);
  CRYPTO_free(Spki, 'ssl', 0);
  if (Ok = 0) or (DigestLen <> 32) then
    Exit(-1);
  for I := 0 to High(DISTRUSTED_SPKI) do
    { the key is on the list }
    if CompareByte(Digest[0], DISTRUSTED_SPKI[I][0], 32) = 0 then
      Exit(1);
  Result := 0;
end;

{ _ssl_verify_callback }
function VerifyCallback(PreverifyOk: LongInt; Store: Pointer): LongInt;
  cdecl;
var
  Cert: Pointer;
begin
  Result := PreverifyOk;
  { refused already }
  if PreverifyOk = 0 then
    Exit;
  Cert := X509_STORE_CTX_get_current_cert(Store);
  if Cert = nil then
    Exit;
  { trust nothing that cannot be checked }
  case HasDistrustedKey(Cert) of
    0: ;
    1:
      begin
        X509_STORE_CTX_set_error(Store, X509_V_ERR_CERT_REJECTED);
        Result := 0;
      end;
  else
    X509_STORE_CTX_set_error(Store, X509_V_ERR_UNSPECIFIED);
    Result := 0;
  end;
end;

{ ---- sessions ---- }

constructor TSSLSession.CreateNative(ASession, ACtx: Pointer);
begin
  inherited Create;
  FSession := ASession;
  FCtx := ACtx;
  { the session needs the context as long as it lives }
  SSL_CTX_up_ref(FCtx);
end;

destructor TSSLSession.Destroy;
begin
  if FSession <> nil then
    SSL_SESSION_free(FSession);
  if FCtx <> nil then
    SSL_CTX_free(FCtx);
  inherited Destroy;
end;

function TSSLSession.Equals(Obj: TObject): Boolean;
var
  A, B: TByteArray;
begin
  { the same object }
  if Obj = Self then
    Exit(True);
  if not (Obj is TSSLSession) then
    Exit(False);
  A := Id;
  B := TSSLSession(Obj).Id;
  { the same name of the session }
  Result := (Length(A) = Length(B)) and
    ((A = nil) or (CompareByte(A[0], B[0], Length(A)) = 0));
end;

function TSSLSession.GetId: TByteArray;
var
  P: Pointer;
  Len: LongWord;
begin
  P := SSL_SESSION_get_id(FSession, @Len);
  Result := MemToBytes(P, Len);
end;

function TSSLSession.GetTime: Int64;
begin
  Result := SSL_SESSION_get_time(FSession);
end;

function TSSLSession.GetTimeout: Int64;
begin
  Result := SSL_SESSION_get_timeout(FSession);
end;

function TSSLSession.GetHint: Int64;
begin
  Result := SSL_SESSION_get_ticket_lifetime_hint(FSession);
end;

function TSSLSession.GetHasTicket: Boolean;
begin
  Result := SSL_SESSION_has_ticket(FSession) <> 0;
end;

{ ---- memory BIOs ---- }

constructor TMemoryBIO.Create;
begin
  inherited Create;
  NeedSsl;
  FBio := BIO_new(BIO_s_mem());
  if FBio = nil then
    raise EPyMemoryError.Create('failed to allocate BIO');
  { an empty read means "no data yet", not the end }
  BIO_set_flags(FBio, BIO_FLAGS_READ or BIO_FLAGS_SHOULD_RETRY);
  BIO_ctrl(FBio, BIO_C_SET_BUF_MEM_EOF_RETURN, -1, nil);
end;

destructor TMemoryBIO.Destroy;
begin
  if FBio <> nil then
    BIO_free(FBio);
  inherited Destroy;
end;

function TMemoryBIO.GetPending: PtrUInt;
begin
  Result := BIO_ctrl_pending(FBio);
end;

function TMemoryBIO.GetEof: Boolean;
begin
  { nothing left, and nothing more will come }
  Result := (BIO_ctrl_pending(FBio) = 0) and FEofWritten;
end;

function TMemoryBIO.Read(Size: Integer): TByteArray;
var
  Avail: PtrUInt;
  Got: LongInt;
begin
  Result := nil;
  Avail := BIO_ctrl_pending(FBio);
  if Avail > High(LongInt) then
    Avail := High(LongInt);
  { not more than there is }
  if (Size < 0) or (PtrUInt(Size) > Avail) then
    Size := Avail;
  if Size = 0 then
    Exit;
  SetLength(Result, Size);
  Got := BIO_read(FBio, @Result[0], Size);
  if Got < 0 then
    RaiseLastError(4877);
  SetLength(Result, Got);
end;

function TMemoryBIO.ReadStr(Size: Integer): RawByteString;
begin
  Result := BytesToRaw(Read(Size));
end;

function TMemoryBIO.Write(const Data: TByteArray): Integer;
begin
  if Length(Data) > High(LongInt) then
    raise EPyOverflowError.CreateFmt('string longer than %d bytes',
      [High(LongInt)]);
  { after the end nothing may follow }
  if FEofWritten then
    raise ESSLError.Create('cannot write() after write_eof()');
  Result := BIO_write(FBio, DataOf(Data), Length(Data));
  if Result < 0 then
    RaiseLastError(4923);
end;

function TMemoryBIO.WriteStr(const Data: RawByteString): Integer;
begin
  Result := Write(RawToBytes(Data));
end;

procedure TMemoryBIO.WriteEof;
begin
  FEofWritten := True;
  { from now on an empty read is the end }
  BIO_clear_flags(FBio, BIO_FLAGS_RWS or BIO_FLAGS_SHOULD_RETRY);
  BIO_ctrl(FBio, BIO_C_SET_BUF_MEM_EOF_RETURN, 0, nil);
end;

{ ---- callbacks from OpenSSL ---- }

{ _PySSL_msg_callback }
procedure MsgCallbackC(WriteP, Version, ContentType: LongInt; Buf: PByte;
  Len: PtrUInt; S, Arg: Pointer); cdecl;
var
  Conn: TSSLConnection;
  MsgType: Integer;
  Direction: string;
begin
  Conn := TSSLConnection(SSL_get_ex_data(S, 0));
  { the program does not want to see the messages }
  if (Conn = nil) or not Assigned(Conn.FCtx.FMsgCallback) then
    Exit;
  { where the kind of the message stands }
  case ContentType of
    SSL3_RT_CHANGE_CIPHER_SPEC: MsgType := TLSMessageType_CHANGE_CIPHER_SPEC;
    SSL3_RT_ALERT: MsgType := ShortInt(Buf[1]);
    SSL3_RT_HANDSHAKE, TLSContentType_INNER_CONTENT_TYPE:
      MsgType := ShortInt(Buf[0]);
    TLSContentType_HEADER:
      begin
        { the version is in the head of the record }
        Version := ShortInt(Buf[1]) * 256 or ShortInt(Buf[2]);
        MsgType := ShortInt(Buf[0]);
      end;
  else
    MsgType := -1;
  end;
  if WriteP <> 0 then
    Direction := 'write'
  else
    Direction := 'read';
  try
    Conn.FCtx.FMsgCallback(Conn.FOwner, Direction, Version, ContentType,
      MsgType, MemToBytes(Buf, Len));
  { no exception may go through the library; raise it later }
  except
    Keep(Conn.FExc);
  end;
  if Arg <> nil then ;
end;

{ _PySSL_keylog_callback }
procedure KeylogCallbackC(S: Pointer; Line: PAnsiChar); cdecl;
var
  Conn: TSSLConnection;
  Data: TByteArray;
begin
  Conn := TSSLConnection(SSL_get_ex_data(S, 0));
  if (Conn = nil) or (Conn.FCtx.FKeylog = nil) then
    Exit;
  { lines of several threads must not mix }
  EnterCriticalSection(KeylogLock);
  try
    try
      Data := RawToBytes(RawByteString(Line) + LineEnding);
      Conn.FCtx.FKeylog.WriteBuf(@Data[0], Length(Data));
    except
      Keep(Conn.FExc);
    end;
  finally
    LeaveCriticalSection(KeylogLock);
  end;
end;

{ _ssl_deprecated }
procedure Deprecated(const Msg: string);
begin
  Warnings.Warn(Msg, EDeprecationWarning);
end;

procedure DefaultUnraisable(E: Exception; const Where: string);
var
  Name, Text: string;
begin
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName;
  Text := 'Exception ignored in: ' + Where + #10 + Name + ': ' + E.Message +
    #10;
  { sys.stderr, if the program has it }
  if Assigned(StderrHook) then
    StderrHook(Text)
  else
    Write(ErrOutput, Text);
end;

{ _servername_callback }
function ServernameCallbackC(S: Pointer; Al: PLongInt; Arg: Pointer):
  LongInt; cdecl;
var
  Conn: TSSLConnection;
  Ctx: TSSLContext;
  Name: PAnsiChar;
  Host: string;
  I, Answer: Integer;
begin
  { go on with the handshake, unless told otherwise }
  Result := SSL_TLSEXT_ERR_OK;
  Name := SSL_get_servername(S, 0);
  Conn := TSSLConnection(SSL_get_ex_data(S, 0));
  if Conn = nil then
    Exit;
  Ctx := Conn.FCtx;
  if not Assigned(Ctx.FSniCallback) then
    Exit;
  Host := Str(Name);
  for I := 1 to Length(Host) do
    if Ord(Host[I]) >= 128 then
    begin
      { not ASCII }
      Al^ := ALERT_DESCRIPTION_INTERNAL_ERROR;
      Exit(SSL_TLSEXT_ERR_ALERT_FATAL);
    end;
  try
    { the older kind of callback wants the encoded name }
    if Ctx.FSniEncode then
      Host := Ctx.EncodeHostname(Host);
    Answer := Ctx.FSniCallback(Conn.FOwner, Host, Name <> nil, Ctx);
    { the program refuses with a number of its own }
    if Answer <> SniOk then
    begin
      Al^ := Answer;
      Result := SSL_TLSEXT_ERR_ALERT_FATAL;
    end;
  except
    { nobody can catch it, and the handshake is over }
    on E: Exception do
    begin
      if Assigned(SslUnraisableHook) then
        SslUnraisableHook(E, 'the SNI callback');
      Al^ := ALERT_DESCRIPTION_HANDSHAKE_FAILURE;
      Result := SSL_TLSEXT_ERR_ALERT_FATAL;
    end;
  end;
  if Arg <> nil then ;
end;

{ _selectALPN_cb }
function SelectAlpnC(S: Pointer; Res: PPointer; ResLen: PByte;
  Client: Pointer; ClientLen: LongWord; Arg: Pointer): LongInt; cdecl;
var
  Ctx: TSSLContext;
begin
  Ctx := TSSLContext(Arg);
  Result := SSL_TLSEXT_ERR_OK;
  { the first of our names that the other side knows too }
  if SSL_select_next_proto(Res, ResLen, PAnsiChar(Ctx.FAlpn),
    Length(Ctx.FAlpn), Client, ClientLen) <> OPENSSL_NPN_NEGOTIATED then
    Result := SSL_TLSEXT_ERR_NOACK;
  if S <> nil then ;
end;

{ _password_callback }
function PasswordCallbackC(Buf: PAnsiChar; Size, RwFlag: LongInt;
  Arg: Pointer): LongInt; cdecl;
var
  Ctx: TSSLContext;
begin
  Ctx := TSSLContext(Arg);
  { OpenSSL may ask again after a failure }
  { no second try }
  if Ctx.FPwExc <> nil then
    Exit(-1);
  try
    { a text was given, or a function that finds it }
    if Assigned(Ctx.FPwCallback) then
      Ctx.FPwText := Ctx.FPwCallback();
    if Length(Ctx.FPwText) > Size then
      raise EPyValueError.CreateFmt(
        'password cannot be longer than %d bytes', [Size]);
    Result := Length(Ctx.FPwText);
    if Result > 0 then
      Move(Ctx.FPwText[1], Buf^, Result);
  except
    Keep(Ctx.FPwExc);
    { tells the library that there is no password }
    Result := -1;
  end;
  if RwFlag <> 0 then ;
end;

{ ---- connections ---- }

const
  { timeout_state }
  WAIT_NONBLOCKING = 0;
  WAIT_BLOCKING = 1;
  WAIT_TIMED_OUT = 2;
  WAIT_CLOSED = 3;
  WAIT_OK = 4;

{ newPySSLSocket }
constructor TSSLConnection.CreateNative(ACtx: TSSLContext;
  ASock: TSSLSocket; AServerSide: Boolean; const AHostname: string;
  AOwner: TObject; ASession: TSSLSession; InBio, OutBio: TMemoryBIO);
var
  Mode: LongInt;
begin
  inherited Create;
  { more than one call may use the connection at a time }
  FRefs := 1;
  if Pos(#0, AHostname) > 0 then
    raise EPyValueError.Create('embedded null character');
  { the context is only for the other side }
  if AServerSide and (ACtx.FProtocol = PROTOCOL_TLS_CLIENT) then
    RaiseTextError('Cannot create a server socket with a ' +
      'PROTOCOL_TLS_CLIENT context', 799);
  if not AServerSide and (ACtx.FProtocol = PROTOCOL_TLS_SERVER) then
    RaiseTextError('Cannot create a client socket with a ' +
      'PROTOCOL_TLS_SERVER context', 806);
  FCtx := ACtx;
  FSock := ASock;
  FOwner := AOwner;
  FServerSide := AServerSide;
  ERR_clear_error();
  FSsl := SSL_new(ACtx.FCtx);
  if FSsl = nil then
    RaiseLastError(832);
  { so that the callbacks find this object }
  SSL_set_ex_data(FSsl, 0, Self);
  { the library reads and writes the socket itself }
  if ASock <> nil then
    SSL_set_fd(FSsl, ASock.Fileno)
  else
  begin
    { SSL_free drops these references }
    BIO_up_ref(InBio.FBio);
    BIO_up_ref(OutBio.FBio);
    SSL_set_bio(FSsl, InBio.FBio, OutBio.FBio);
  end;
  { a call that is repeated may use another buffer }
  SSL_ctrl(FSsl, SSL_CTRL_MODE,
    SSL_MODE_ACCEPT_MOVING_WRITE_BUFFER or SSL_MODE_AUTO_RETRY, nil);
  { the server may ask for a certificate later }
  if ACtx.FPostHandshakeAuth then
    if AServerSide then
    begin
      Mode := SSL_get_verify_mode(FSsl);
      if Mode and SSL_VERIFY_PEER <> 0 then
        SSL_set_verify(FSsl, Mode or SSL_VERIFY_POST_HANDSHAKE,
          SSL_get_verify_callback(FSsl));
    end
    else
      SSL_set_post_handshake_auth(FSsl, 1);
  if AHostname <> '' then
    ConfigureHostname(AHostname);
  { with a time limit the waiting is done here }
  if (ASock <> nil) and (ASock.TimeoutNs >= 0) then
  begin
    BIO_ctrl(SSL_get_rbio(FSsl), BIO_C_SET_NBIO, 1, nil);
    BIO_ctrl(SSL_get_wbio(FSsl), BIO_C_SET_NBIO, 1, nil);
  end;
  if AServerSide then
    SSL_set_accept_state(FSsl)
  else
    SSL_set_connect_state(FSsl);
  if ASession <> nil then
    SetSession(ASession);
end;

destructor TSSLConnection.Destroy;
begin
  if FSsl <> nil then
  begin
    { without this SSL_free would make the session useless }
    SSL_set_shutdown(FSsl, SSL_SENT_SHUTDOWN or SSL_get_shutdown(FSsl));
    SSL_free(FSsl);
  end;
  FExc.Free;
  inherited Destroy;
end;

procedure TSSLConnection.DropRef;
begin
  { the last one that uses it cleans up }
  if InterlockedDecrement(FRefs) = 0 then
    Free;
end;

{ _ssl_configure_hostname }
procedure TSSLConnection.ConfigureHostname(const Name: string);
var
  Ip, Param: Pointer;
begin
  if Name[1] = '.' then
    raise EPyValueError.Create('server_hostname cannot be an empty string ' +
      'or start with a leading dot.');
  { a failed look at the name must not leave an error behind }
  Ip := a2i_IPADDRESS(PAnsiChar(Name));
  if Ip = nil then
    ERR_clear_error();
  try
    FServerHostname := Name;
    { SNI is for names only }
    if Ip = nil then
      if SSL_ctrl(FSsl, SSL_CTRL_SET_TLSEXT_HOSTNAME, 0,
        PAnsiChar(Name)) = 0 then
        RaiseLastError(756);
    if FCtx.FCheckHostname then
    begin
      Param := SSL_get0_param(FSsl);
      if Ip = nil then
      begin
        if X509_VERIFY_PARAM_set1_host(Param, PAnsiChar(Name),
          Length(Name)) = 0 then
          RaiseLastError(765);
      end
      else if X509_VERIFY_PARAM_set1_ip(Param, ASN1_STRING_get0_data(Ip),
        ASN1_STRING_length(Ip)) = 0 then
        RaiseLastError(771);
    end;
  finally
    if Ip <> nil then
      ASN1_STRING_free(Ip);
  end;
end;

{ _PySSL_errno, right after the call }
procedure TSSLConnection.NoteError(Failed: Boolean; Ret: LongInt);
begin
  if Failed then
  begin
    { the numbers must be read before any other call changes them }
    {$IFDEF WINDOWS}
    FErrWs := GetLastOSError;
    {$ENDIF}
    FErrC := GetErrno;
    FErrSsl := SSL_get_error(FSsl, Ret);
  end
  else
  begin
    FErrWs := 0;
    FErrC := 0;
    FErrSsl := 0;
  end;
end;

{ PySSL_SetError }
procedure TSSLConnection.SetError(Ret: LongInt; Line: Integer);
var
  Code: QWord;
  Lib, Reason: LongWord;
  Cls: ESSLErrorClass;
  Number: Integer;
  Text: string;
  E: Exception;
begin
  { a callback's exception would be the __context__ of this one }
  FreeAndNil(FExc);
  Code := ERR_peek_last_error();
  SplitError(Code, Lib, Reason);
  { what is raised when nothing better is known }
  Cls := ESSLError;
  Number := FErrSsl;
  Text := '';
  E := nil;
  case FErrSsl of
    SSL_ERROR_ZERO_RETURN:
      begin
        Cls := ESSLZeroReturnError;
        Text := 'TLS/SSL connection has been closed (EOF)';
      end;
    SSL_ERROR_WANT_READ:
      begin
        Cls := ESSLWantReadError;
        Text := 'The operation did not complete (read)';
      end;
    SSL_ERROR_WANT_WRITE:
      begin
        Cls := ESSLWantWriteError;
        Text := 'The operation did not complete (write)';
      end;
    SSL_ERROR_WANT_X509_LOOKUP:
      Text := 'The operation did not complete (X509 lookup)';
    SSL_ERROR_WANT_CONNECT:
      Text := 'The operation did not complete (connect)';
    SSL_ERROR_SYSCALL:
      { the library itself has no error to report }
      if Code = 0 then
      begin
        if (Ret = -1) and (FSock <> nil) and
          { the system has one }
          ((FErrC <> 0) or (FErrWs <> 0)) then
        begin
          {$IFDEF WINDOWS}
          if FErrWs <> 0 then
            E := PyWindowsError(FErrWs)
          else
          {$ENDIF}
            E := PyOSError(FErrC);
        end
        { the other side went away without saying so }
        else if (Ret = 0) or (FSock <> nil) then
        begin
          Number := SSL_ERROR_EOF;
          Cls := ESSLEOFError;
          Text := 'EOF occurred in violation of protocol';
        end
        else
        begin
          Cls := ESSLSyscallError;
          Text := 'Some I/O error occurred';
        end;
      end
      { an error of the system in the list of the library }
      else if Lib = ERR_LIB_SYS then
        E := PyOSError(Integer(Reason))
      else if IsError(Code, ERR_LIB_SSL, SSL_R_CERTIFICATE_VERIFY_FAILED)
      then
        Cls := ESSLCertVerificationError;
    SSL_ERROR_SSL:
      begin
        if Code = 0 then
          Text := 'A failure in the SSL library occurred';
        if IsError(Code, ERR_LIB_SSL, SSL_R_CERTIFICATE_VERIFY_FAILED) then
          Cls := ESSLCertVerificationError;
        if IsError(Code, ERR_LIB_SSL, SSL_R_UNEXPECTED_EOF_WHILE_READING)
        then
        begin
          Number := SSL_ERROR_EOF;
          Cls := ESSLEOFError;
          Text := 'EOF occurred in violation of protocol';
        end;
        if (Code <> 0) and (Lib = ERR_LIB_SYS) then
          E := PyOSError(Integer(Reason));
      end;
  else
    Number := SSL_ERROR_INVALID_ERROR_CODE;
    Text := 'Invalid error code';
  end;
  if E = nil then
    { all but the errors of the system }
    E := NewSslError(Self, Cls, Number, Text, Line, Code);
  ERR_clear_error();
  raise E;
end;

{ the end of every call that may have run a callback }
procedure TSSLConnection.Verdict(Failed: Boolean; Ret: LongInt;
  Line: Integer);
begin
  { the error of the library comes first }
  if Failed then
    SetError(Ret, Line);
  if FExc <> nil then
    RaiseKept(FExc);
end;

{ the start of every call that may touch the network: the blocking state
  of the socket may have changed. True if there is a deadline. }
function TSSLConnection.BeginCall(out Timeout, Deadline: Int64): Boolean;
var
  NonBlocking: Integer;
begin
  Timeout := 0;
  Deadline := 0;
  if FSock <> nil then
  begin
    Timeout := FSock.TimeoutNs;
    { with a time limit no call may wait inside the library }
    NonBlocking := Ord(Timeout >= 0);
    BIO_ctrl(SSL_get_rbio(FSsl), BIO_C_SET_NBIO, NonBlocking, nil);
    BIO_ctrl(SSL_get_wbio(FSsl), BIO_C_SET_NBIO, NonBlocking, nil);
  end;
  Result := Timeout > 0;
  if Result then
  begin
    Deadline := MonotonicNs;
    { so long that it never ends }
    if Deadline > High(Int64) - Timeout then
      Deadline := High(Int64)
    else
      Inc(Deadline, Timeout);
  end;
end;

{ PySSL_select }
function TSSLConnection.Wait(Writing: Boolean; Timeout: Int64): Integer;
begin
  { without a socket the program must bring the data }
  if (FSock = nil) or (Timeout = 0) then
    Exit(WAIT_NONBLOCKING);
  { no time is left, or there is no limit }
  if Timeout < 0 then
    if FSock.TimeoutNs > 0 then
      Exit(WAIT_TIMED_OUT)
    else
      Exit(WAIT_BLOCKING);
  if FSock.Fileno < 0 then
    Exit(WAIT_CLOSED);
  if FSock.InternalSelect(Writing, Timeout, False) = 1 then
    Result := WAIT_TIMED_OUT
  else
    Result := WAIT_OK;
end;

procedure TSSLConnection.DoHandshake;
var
  Ret: LongInt;
  State: Integer;
  Timeout, Deadline: Int64;
  HasTimeout: Boolean;
begin
  HasTimeout := BeginCall(Timeout, Deadline);
  repeat
    Ret := SSL_do_handshake(FSsl);
    NoteError(Ret < 1, Ret);
    if HasTimeout then
      { the rest of the time }
      Timeout := Deadline - MonotonicNs;
    { the library says what it is waiting for }
    case FErrSsl of
      SSL_ERROR_WANT_READ: State := Wait(False, Timeout);
      SSL_ERROR_WANT_WRITE: State := Wait(True, Timeout);
    else
      State := WAIT_OK;
    end;
    case State of
      WAIT_TIMED_OUT:
        begin
          FreeAndNil(FExc);
          raise EPyTimeoutError.Create(
            '_ssl.c:983: The handshake operation timed out');
        end;
      WAIT_CLOSED:
        begin
          FreeAndNil(FExc);
          raise ESSLError.Create(
            '_ssl.c:987: Underlying socket has been closed.');
        end;
      { the program tries again itself }
      WAIT_NONBLOCKING: Break;
    end;
  until (FErrSsl <> SSL_ERROR_WANT_READ) and
    (FErrSsl <> SSL_ERROR_WANT_WRITE);
  Verdict(Ret < 1, Ret, 1000);
end;

function TSSLConnection.Write(Buf: PByte; Count: SizeInt): SizeInt;
var
  Ret: LongInt;
  State: Integer;
  Timeout, Deadline: Int64;
  HasTimeout: Boolean;
  Done: PtrUInt;

  procedure Judge;
  begin
    { end with the right message }
    case State of
      WAIT_TIMED_OUT:
        begin
          FreeAndNil(FExc);
          raise EPyTimeoutError.Create('The write operation timed out');
        end;
      WAIT_CLOSED:
        begin
          FreeAndNil(FExc);
          raise ESSLError.Create('Underlying socket has been closed.');
        end;
    end;
  end;

begin
  HasTimeout := BeginCall(Timeout, Deadline);
  { wait for room before the first try }
  State := Wait(True, Timeout);
  Judge;
  Done := 0;
  repeat
    Ret := SSL_write_ex(FSsl, Buf, Count, @Done);
    NoteError(Ret = 0, Ret);
    if HasTimeout then
      Timeout := Deadline - MonotonicNs;
    case FErrSsl of
      SSL_ERROR_WANT_READ: State := Wait(False, Timeout);
      SSL_ERROR_WANT_WRITE: State := Wait(True, Timeout);
    else
      State := WAIT_OK;
    end;
    Judge;
    if State = WAIT_NONBLOCKING then
      Break;
  until (FErrSsl <> SSL_ERROR_WANT_READ) and
    (FErrSsl <> SSL_ERROR_WANT_WRITE);
  Verdict(Ret = 0, Ret, 2406);
  Result := Done;
end;

function TSSLConnection.Pending: Integer;
begin
  Result := SSL_pending(FSsl);
  NoteError(Result < 0, Result);
  if Result < 0 then
    SetError(Result, 2436);
end;

function TSSLConnection.Read(Buf: PByte; Count: SizeInt): SizeInt;
var
  Ret: LongInt;
  State: Integer;
  Timeout, Deadline: Int64;
  HasTimeout: Boolean;
  Got: PtrUInt;
begin
  if Count < 0 then
    raise EPyValueError.Create('size should not be negative');
  { nothing wanted }
  if Count = 0 then
    Exit(0);
  HasTimeout := BeginCall(Timeout, Deadline);
  Got := 0;
  repeat
    Ret := SSL_read_ex(FSsl, Buf, Count, @Got);
    NoteError(Ret = 0, Ret);
    if HasTimeout then
      Timeout := Deadline - MonotonicNs;
    if FErrSsl = SSL_ERROR_WANT_READ then
      State := Wait(False, Timeout)
    else if FErrSsl = SSL_ERROR_WANT_WRITE then
      State := Wait(True, Timeout)
    else if (FErrSsl = SSL_ERROR_ZERO_RETURN) and
      (SSL_get_shutdown(FSsl) = SSL_RECEIVED_SHUTDOWN) then
      { the peer said goodbye }
      Exit(0)
    else
      State := WAIT_OK;
    if State = WAIT_TIMED_OUT then
    begin
      FreeAndNil(FExc);
      raise EPyTimeoutError.Create('The read operation timed out');
    end;
    if State = WAIT_NONBLOCKING then
      Break;
  until (FErrSsl <> SSL_ERROR_WANT_READ) and
    (FErrSsl <> SSL_ERROR_WANT_WRITE);
  Verdict(Ret = 0, Ret, 2559);
  Result := Got;
end;

procedure TSSLConnection.Shutdown;
var
  Ret: LongInt;
  Zeros, State: Integer;
  Timeout, Deadline: Int64;
  HasTimeout: Boolean;
begin
  if (FSock <> nil) and (FSock.Fileno < 0) then
    RaiseTextError('Underlying socket connection gone', 2605);
  HasTimeout := BeginCall(Timeout, Deadline);
  Zeros := 0;
  while True do
  begin
    { no read-ahead, or clear text after the end of TLS would be lost }
    if FSeenZero then
      SSL_set_read_ahead(FSsl, 0);
    Ret := SSL_shutdown(FSsl);
    NoteError(Ret < 0, Ret);
    { both sides are done }
    if Ret > 0 then
      Break;
    if Ret = 0 then
    begin
      { sent; now receive the peer's. Only two tries. }
      Inc(Zeros);
      if Zeros > 1 then
        Break;
      FSeenZero := True;
      Continue;
    end;
    { the rest of the time }
    if HasTimeout then
      Timeout := Deadline - MonotonicNs;
    if FErrSsl = SSL_ERROR_WANT_READ then
      State := Wait(False, Timeout)
    else if FErrSsl = SSL_ERROR_WANT_WRITE then
      State := Wait(True, Timeout)
    else
      Break;
    if State = WAIT_TIMED_OUT then
    begin
      FreeAndNil(FExc);
      if FErrSsl = SSL_ERROR_WANT_READ then
        raise EPyTimeoutError.Create('The read operation timed out');
      raise EPyTimeoutError.Create('The write operation timed out');
    end;
    if State <> WAIT_OK then
      Break;
  end;
  Verdict(Ret < 0, Ret, 2685);
end;

{ the peer's certificate, to be freed; nil when there is none }
function TakePeerCert(S: Pointer): Pointer;
begin
  { there is no certificate before the handshake }
  if SSL_is_init_finished(S) = 0 then
    raise EPyValueError.Create('handshake not done yet');
  Result := SSL_get1_peer_certificate(S);
end;

function TSSLConnection.GetPeerCert: TSSLCert;
var
  Cert: Pointer;
begin
  Cert := TakePeerCert(FSsl);
  if Cert = nil then
    Exit(EmptyCert(csNone));
  try
    { not checked, so show nothing of it }
    if SSL_CTX_get_verify_mode(SSL_get_SSL_CTX(FSsl)) and
      SSL_VERIFY_PEER = 0 then
      Result := EmptyCert(csEmpty)
    else
      Result := DecodeX509(Cert);
  finally
    X509_free(Cert);
  end;
end;

function TSSLConnection.GetPeerCertDer: TByteArray;
var
  Cert: Pointer;
begin
  Cert := TakePeerCert(FSsl);
  if Cert = nil then
    Exit(nil);
  try
    Result := X509ToDer(Cert);
  finally
    X509_free(Cert);
  end;
end;

function ChainToDer(Chain: Pointer): TBytesArray;
var
  I: Integer;
begin
  Result := nil;
  if Chain = nil then
    Exit;
  SetLength(Result, OPENSSL_sk_num(Chain));
  for I := 0 to High(Result) do
    Result[I] := X509ToDer(OPENSSL_sk_value(Chain, I));
end;

function TSSLConnection.GetVerifiedChain: TBytesArray;
begin
  Result := ChainToDer(SSL_get0_verified_chain(FSsl));
end;

function TSSLConnection.GetUnverifiedChain: TBytesArray;
var
  Peer: Pointer;
  Chain: TBytesArray;
  I: Integer;
begin
  Result := ChainToDer(SSL_get_peer_cert_chain(FSsl));
  if (Result = nil) or not FServerSide then
    Exit;
  { OpenSSL leaves the peer's own certificate out on the server side }
  Peer := SSL_get1_peer_certificate(FSsl);
  if Peer = nil then
    Exit;
  Chain := Result;
  { put it in front of the others }
  Result := nil;
  SetLength(Result, Length(Chain) + 1);
  try
    Result[0] := X509ToDer(Peer);
  finally
    X509_free(Peer);
  end;
  for I := 0 to High(Chain) do
    Result[I + 1] := Chain[I];
end;

{ cipher_to_tuple }
function CipherTuple(C: Pointer): TSSLCipher;
begin
  Result.Name := '';
  Result.Protocol := '';
  Result.Bits := 0;
  if C = nil then
    Exit;
  Result.Name := Str(SSL_CIPHER_get_name(C));
  Result.Protocol := Str(SSL_CIPHER_get_version(C));
  Result.Bits := SSL_CIPHER_get_bits(C, nil);
end;

function TSSLConnection.Cipher: TSSLCipher;
begin
  Result := CipherTuple(SSL_get_current_cipher(FSsl));
end;

function TSSLConnection.SharedCiphers(out List: TSSLCiphers): Boolean;
var
  Server, Client, C: Pointer;
  I: Integer;
begin
  List := nil;
  Server := SSL_get_ciphers(FSsl);
  Client := SSL_get_client_ciphers(FSsl);
  { not known on the side of the client }
  if (Server = nil) or (Client = nil) then
    Exit(False);
  for I := 0 to OPENSSL_sk_num(Server) - 1 do
  begin
    C := OPENSSL_sk_value(Server, I);
    { only those that both sides have }
    if OPENSSL_sk_find(Client, C) < 0 then
      Continue;
    SetLength(List, Length(List) + 1);
    List[High(List)] := CipherTuple(C);
  end;
  Result := True;
end;

function TSSLConnection.Version: string;
begin
  if SSL_is_init_finished(FSsl) = 0 then
    Exit('');
  Result := Str(SSL_get_version(FSsl));
  { Python shows nothing in this case }
  if Result = 'unknown' then
    Result := '';
end;

function TSSLConnection.SelectedAlpnProtocol: string;
var
  P: Pointer;
  Len: LongWord;
begin
  P := nil;
  Len := 0;
  SSL_get0_alpn_selected(FSsl, @P, @Len);
  { the two sides did not agree on one }
  if P = nil then
    Result := ''
  else
    Result := Utf8Of(P, Len);
end;

function TSSLConnection.Compression: string;
var
  M: Pointer;
begin
  Result := '';
  M := SSL_get_current_compression(FSsl);
  if (M <> nil) and (COMP_get_type(M) <> 0) then
    Result := Str(OBJ_nid2sn(COMP_get_type(M)));
end;

function TSSLConnection.GetChannelBinding(const CbType: string): TByteArray;
var
  Buf: array[0..127] of Byte;
  Len: PtrUInt;
begin
  if CbType <> 'tls-unique' then
    raise EPyValueError.Create('''' + CbType +
      ''' channel binding type not implemented');
  { the first of the two final messages counts }
  if SessionReused xor not FServerSide then
    Len := SSL_get_finished(FSsl, @Buf[0], SizeOf(Buf))
  else
    Len := SSL_get_peer_finished(FSsl, @Buf[0], SizeOf(Buf));
  Result := MemToBytes(@Buf[0], Len);
end;

procedure TSSLConnection.VerifyClientPostHandshake;
begin
  if SSL_verify_client_post_handshake(FSsl) = 0 then
    RaiseLastError(2760);
end;

{ PySSL_get_session }
function TSSLConnection.GetSession: TSSLSession;
var
  S: Pointer;
begin
  S := SSL_get1_session(FSsl);
  if S = nil then
    Exit(nil);
  Result := TSSLSession.CreateNative(S, FCtx.FCtx);
end;

{ PySSL_set_session }
procedure TSSLConnection.SetSession(Session: TSSLSession);
begin
  if Session = nil then
    raise EPyTypeError.Create('Value is not a SSLSession.');
  { a session works only with the context it was made with }
  if FCtx.FCtx <> Session.FCtx then
    raise EPyValueError.Create('Session refers to a different SSLContext.');
  if FServerSide then
    raise EPyValueError.Create(
      'Cannot set session for server-side SSLSocket.');
  { too late }
  if SSL_is_init_finished(FSsl) <> 0 then
    raise EPyValueError.Create('Cannot set session after handshake.');
  if SSL_set_session(FSsl, Session.FSession) = 0 then
    RaiseLastError(2882);
end;

function TSSLConnection.SessionReused: Boolean;
begin
  Result := SSL_session_reused(FSsl) <> 0;
end;

{ PySSL_set_context }
procedure TSSLConnection.SetContext(Ctx: TSSLContext);
begin
  if Ctx = nil then
    raise EPyTypeError.Create('The value must be a SSLContext');
  { for a server with several names }
  FCtx := Ctx;
  SSL_set_SSL_CTX(FSsl, Ctx.FCtx);
  if Assigned(Ctx.FMsgCallback) then
    SSL_set_msg_callback(FSsl, @MsgCallbackC)
  else
    SSL_set_msg_callback(FSsl, nil);
end;

{ ---- contexts ---- }

{ PyUnicode_FSConverter }
function FsPath(const Name: string): PAnsiChar;
begin
  if Pos(#0, Name) > 0 then
    raise EPyValueError.Create('embedded null byte');
  Result := PAnsiChar(Name);
end;

function FsPathOrNil(const Name: string): PAnsiChar;
begin
  if Name = '' then
    Result := nil
  else
    Result := FsPath(Name);
end;

constructor TSSLContext.Create;
begin
  Deprecated('ssl.SSLContext() without protocol argument is deprecated.');
  Create(PROTOCOL_TLS);
end;

constructor TSSLContext.Create(Protocol: Int64);
var
  Method, Param: Pointer;
begin
  inherited Create;
  NeedSsl;
  Method := nil;
  case Protocol of
    PROTOCOL_TLSv1:
      { the old versions may be missing in the library }
      if Assigned(TLSv1_method) then
      begin
        Deprecated('ssl.PROTOCOL_TLSv1 is deprecated');
        Method := TLSv1_method();
      end;
    PROTOCOL_TLSv1_1:
      if Assigned(TLSv1_1_method) then
      begin
        Deprecated('ssl.PROTOCOL_TLSv1_1 is deprecated');
        Method := TLSv1_1_method();
      end;
    PROTOCOL_TLSv1_2:
      if Assigned(TLSv1_2_method) then
      begin
        Deprecated('ssl.PROTOCOL_TLSv1_2 is deprecated');
        Method := TLSv1_2_method();
      end;
    PROTOCOL_TLS:
      begin
        Deprecated('ssl.PROTOCOL_TLS is deprecated');
        Method := TLS_method();
      end;
    PROTOCOL_TLS_CLIENT: Method := TLS_client_method();
    PROTOCOL_TLS_SERVER: Method := TLS_server_method();
  end;
  if Method = nil then
    raise EPyValueError.CreateFmt('invalid or unsupported protocol ' +
      'version %d', [Protocol]);
  FCtx := SSL_CTX_new(Method);
  if FCtx = nil then
    RaiseLastError(3076);
  FHostFlags := X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS;
  FProtocol := Protocol;
  SSLSocketClass := TSSLSocket;
  SSLObjectClass := TSSLObject;
  { a client checks the server unless told otherwise }
  if Protocol = PROTOCOL_TLS_CLIENT then
  begin
    FCheckHostname := True;
    StoreVerifyMode(CERT_REQUIRED);
  end
  else
    StoreVerifyMode(CERT_NONE);
  { the settings that Python uses }
  SSL_CTX_set_options(FCtx, OP_ALL or OP_NO_SSLv2 or OP_NO_SSLv3 or
    OP_NO_COMPRESSION or OP_CIPHER_SERVER_PREFERENCE or OP_SINGLE_DH_USE or
    OP_SINGLE_ECDH_USE);
  SetCiphers(SslDefaultCiphers);
  { the older versions are not safe any more }
  if (Protocol = PROTOCOL_TLS) or (Protocol = PROTOCOL_TLS_CLIENT) or
    (Protocol = PROTOCOL_TLS_SERVER) then
    if SSL_CTX_ctrl(FCtx, SSL_CTRL_SET_MIN_PROTO_VERSION,
      TLSVersion_TLSv1_2, nil) = 0 then
      raise EPyValueError.Create('Failed to set minimum protocol 0x303');
  SSL_CTX_ctrl(FCtx, SSL_CTRL_MODE, SSL_MODE_RELEASE_BUFFERS, nil);
  { sizeof("Python"): with the final zero }
  SSL_CTX_set_session_id_context(FCtx, 'Python', 7);
  Param := SSL_CTX_get0_param(FCtx);
  X509_VERIFY_PARAM_set_flags(Param, VERIFY_X509_TRUSTED_FIRST);
  X509_VERIFY_PARAM_set_hostflags(Param, FHostFlags);
end;

destructor TSSLContext.Destroy;
begin
  if FCtx <> nil then
  begin
    { the SSL_CTX may live on in a socket that changed its context }
    SSL_CTX_callback_ctrl(FCtx, SSL_CTRL_SET_TLSEXT_SERVERNAME_CB, nil);
    SSL_CTX_set_keylog_callback(FCtx, nil);
    SSL_CTX_set_msg_callback(FCtx, nil);
    SSL_CTX_free(FCtx);
  end;
  FKeylog.Free;
  FPwExc.Free;
  inherited Destroy;
end;

function TSSLContext.GetVerifyMode: Int64;
begin
  { only the two bits that Python knows }
  case SSL_CTX_get_verify_mode(FCtx) and
    (SSL_VERIFY_PEER or SSL_VERIFY_FAIL_IF_NO_PEER_CERT) of
    SSL_VERIFY_NONE: Result := CERT_NONE;
    SSL_VERIFY_PEER: Result := CERT_OPTIONAL;
    SSL_VERIFY_PEER or SSL_VERIFY_FAIL_IF_NO_PEER_CERT:
      Result := CERT_REQUIRED;
  else
    raise ESSLError.Create(
      'invalid return value from SSL_CTX_get_verify_mode');
  end;
end;

{ _set_verify_mode }
procedure TSSLContext.StoreVerifyMode(V: Int64);
var
  Mode: LongInt;
begin
  { "required" sets one more bit than "optional" }
  case V of
    CERT_NONE: Mode := SSL_VERIFY_NONE;
    CERT_OPTIONAL: Mode := SSL_VERIFY_PEER;
    CERT_REQUIRED:
      Mode := SSL_VERIFY_PEER or SSL_VERIFY_FAIL_IF_NO_PEER_CERT;
  else
    raise EPyValueError.Create('invalid value for verify_mode');
  end;
  SSL_CTX_set_verify(FCtx, Mode, @VerifyCallback);
end;

procedure TSSLContext.SetVerifyMode(V: Int64);
begin
  { the name of the host means nothing without the certificate }
  if (V = CERT_NONE) and FCheckHostname then
    raise EPyValueError.Create('Cannot set verify_mode to CERT_NONE when ' +
      'check_hostname is enabled.');
  StoreVerifyMode(V);
end;

procedure TSSLContext.SetCheckHostname(V: Boolean);
begin
  { checking the name needs the certificate }
  if V and (SSL_CTX_get_verify_mode(FCtx) = SSL_VERIFY_NONE) then
    StoreVerifyMode(CERT_REQUIRED);
  FCheckHostname := V;
end;

function TSSLContext.GetOptions: Int64;
begin
  Result := Int64(SSL_CTX_get_options(FCtx));
end;

procedure TSSLContext.SetOptions(V: Int64);
var
  Old, Clear, Add: QWord;
begin
  if V < 0 then
    raise EPyOverflowError.Create(
      'can''t convert negative int to unsigned');
  Old := SSL_CTX_get_options(FCtx);
  { the bits to take away and the bits to add }
  Clear := Old and not QWord(V);
  Add := not Old and QWord(V);
  if Add and (OP_NO_SSLv3 or OP_NO_TLSv1 or OP_NO_TLSv1_1 or
    OP_NO_TLSv1_2 or OP_NO_TLSv1_3) <> 0 then
    Deprecated('ssl.OP_NO_SSL*/ssl.OP_NO_TLS* options are deprecated');
  if Clear <> 0 then
    SSL_CTX_clear_options(FCtx, Clear);
  if Add <> 0 then
    SSL_CTX_set_options(FCtx, Add);
end;

function TSSLContext.GetVerifyFlags: UInt64;
begin
  Result := X509_VERIFY_PARAM_get_flags(SSL_CTX_get0_param(FCtx));
end;

procedure TSSLContext.SetVerifyFlags(V: UInt64);
var
  Param: Pointer;
  Old, Clear, Add, Want: CULong;
begin
  Want := CULong(V);
  Param := SSL_CTX_get0_param(FCtx);
  Old := X509_VERIFY_PARAM_get_flags(Param);
  Clear := Old and not Want;
  Add := not Old and Want;
  if (Clear <> 0) and (X509_VERIFY_PARAM_clear_flags(Param, Clear) = 0) then
    RaiseLastError(3426);
  if (Add <> 0) and (X509_VERIFY_PARAM_set_flags(Param, Add) = 0) then
    RaiseLastError(3432);
end;

function TSSLContext.GetMinimumVersion: Int64;
begin
  Result := SSL_CTX_ctrl(FCtx, SSL_CTRL_GET_MIN_PROTO_VERSION, 0, nil);
  { 0 means no limit }
  if Result = 0 then
    Result := TLSVersion_MINIMUM_SUPPORTED;
end;

function TSSLContext.GetMaximumVersion: Int64;
begin
  Result := SSL_CTX_ctrl(FCtx, SSL_CTRL_GET_MAX_PROTO_VERSION, 0, nil);
  if Result = 0 then
    Result := TLSVersion_MAXIMUM_SUPPORTED;
end;

{ set_min_max_proto_version }
procedure TSSLContext.SetVersion(V: Int64; Maximum: Boolean);
var
  Cmd: LongInt;
begin
  if V > High(LongInt) then
    raise EPyOverflowError.Create('Option is too long');
  { the other protocols have only one version }
  if (FProtocol <> PROTOCOL_TLS_CLIENT) and
    (FProtocol <> PROTOCOL_TLS_SERVER) and (FProtocol <> PROTOCOL_TLS) then
    raise EPyValueError.Create('The context''s protocol doesn''t support ' +
      'modification of highest and lowest version.');
  case V of
    TLSVersion_SSLv3: Deprecated('ssl.TLSVersion.SSLv3 is deprecated');
    TLSVersion_TLSv1: Deprecated('ssl.TLSVersion.TLSv1 is deprecated');
    TLSVersion_TLSv1_1: Deprecated('ssl.TLSVersion.TLSv1_1 is deprecated');
    TLSVersion_TLSv1_2, TLSVersion_TLSv1_3: ;
    { 0 means no limit in this direction }
    TLSVersion_MINIMUM_SUPPORTED:
      if Maximum then
        V := PROTO_MINIMUM_AVAILABLE
      else
        V := 0;
    TLSVersion_MAXIMUM_SUPPORTED:
      if Maximum then
        V := 0
      else
        V := PROTO_MAXIMUM_AVAILABLE;
  else
    raise EPyValueError.Create('Unsupported TLS/SSL version ' + PyHex(V));
  end;
  { the same way for both limits }
  if Maximum then
    Cmd := SSL_CTRL_SET_MAX_PROTO_VERSION
  else
    Cmd := SSL_CTRL_SET_MIN_PROTO_VERSION;
  if SSL_CTX_ctrl(FCtx, Cmd, V, nil) = 0 then
    raise EPyValueError.Create('Unsupported protocol version ' + PyHex(V));
end;

procedure TSSLContext.SetMinimumVersion(V: Int64);
begin
  { the option would forbid it all the same }
  if V = TLSVersion_SSLv3 then
    SetOptions(GetOptions and not Int64(OP_NO_SSLv3));
  SetVersion(V, False);
end;

procedure TSSLContext.SetMaximumVersion(V: Int64);
begin
  SetVersion(V, True);
end;

procedure TSSLContext.SetHostFlags(V: LongWord);
begin
  FHostFlags := V;
  X509_VERIFY_PARAM_set_hostflags(SSL_CTX_get0_param(FCtx), V);
end;

function TSSLContext.GetHncc: Boolean;
begin
  { the bit says the opposite }
  Result := FHostFlags and HOSTFLAG_NEVER_CHECK_SUBJECT = 0;
end;

procedure TSSLContext.SetHncc(V: Boolean);
begin
  if V then
    SetHostFlags(FHostFlags and not LongWord(HOSTFLAG_NEVER_CHECK_SUBJECT))
  else
    SetHostFlags(FHostFlags or HOSTFLAG_NEVER_CHECK_SUBJECT);
end;

function TSSLContext.GetNumTickets: Int64;
begin
  Result := SSL_CTX_get_num_tickets(FCtx);
end;

procedure TSSLContext.SetNumTickets(V: Int64);
begin
  if V < 0 then
    raise EPyValueError.Create('value must be non-negative');
  if FProtocol <> PROTOCOL_TLS_SERVER then
    raise EPyValueError.Create('SSLContext is not a server context.');
  if SSL_CTX_set_num_tickets(FCtx, V) <> 1 then
    raise EPyValueError.Create('failed to set num tickets.');
end;

function TSSLContext.GetSecurityLevel: Integer;
begin
  Result := SSL_CTX_get_security_level(FCtx);
end;

procedure TSSLContext.SetKeylogFilename(const V: string);
const
  HEADER: string = '# TLS secrets log file, generated by OpenSSL / Python';
var
  Data: TByteArray;
begin
  { stop writing before the file is closed }
  SSL_CTX_set_keylog_callback(FCtx, nil);
  FKeylogFilename := '';
  FreeAndNil(FKeylog);
  if V = '' then
    Exit;
  FKeylog := TFileIO.Create(V, 'a');
  FKeylogFilename := V;
  { a header for an empty file, but not for a pipe }
  if FKeylog.Seekable and (FKeylog.Tell = 0) then
  begin
    Data := RawToBytes(HEADER + LineEnding);
    FKeylog.WriteBuf(@Data[0], Length(Data));
  end;
  SSL_CTX_set_keylog_callback(FCtx, @KeylogCallbackC);
end;

procedure TSSLContext.SetSniCallback(V: TSniCallback);
begin
  if FProtocol = PROTOCOL_TLS_CLIENT then
    raise EPyValueError.Create(
      'sni_callback cannot be set on TLS_CLIENT context');
  { the newer kind gets the name as it is }
  FSniCallback := V;
  FSniEncode := False;
  if Assigned(V) then
    SSL_CTX_callback_ctrl(FCtx, SSL_CTRL_SET_TLSEXT_SERVERNAME_CB,
      @ServernameCallbackC)
  else
    SSL_CTX_callback_ctrl(FCtx, SSL_CTRL_SET_TLSEXT_SERVERNAME_CB, nil);
end;

procedure TSSLContext.SetServernameCallback(Callback: TSniCallback);
begin
  SetSniCallback(Callback);
  { shim_cb }
  { the older kind gets the encoded name }
  FSniEncode := True;
end;

procedure TSSLContext.SetMsgCallback(V: TSSLMsgCallback);
begin
  FMsgCallback := V;
  if Assigned(V) then
    SSL_CTX_set_msg_callback(FCtx, @MsgCallbackC)
  else
    SSL_CTX_set_msg_callback(FCtx, nil);
end;

function TSSLContext.EncodeHostname(const Name: string): string;
begin
  if Name = '' then
    Exit('');
  { names with other letters go into plain letters }
  Result := BytesToRaw(CodecEncodeText(Name, 'idna'));
end;

procedure TSSLContext.DoLoadCertChain(const Certfile, Keyfile: string;
  WithPassword: Boolean);

  procedure Fail(Line: Integer);
  var
    E: Integer;
  begin
    { read it before any other call changes it }
    E := GetErrno;
    { the error of the program that was asked for the password }
    if FPwExc <> nil then
    begin
      ERR_clear_error();
      RaiseKept(FPwExc);
    end;
    if E <> 0 then
    begin
      ERR_clear_error();
      raise PyOSError(E);
    end;
    RaiseLastError(Line);
  end;

var
  Cert, Key: PAnsiChar;
begin
  FreeAndNil(FPwExc);
  ERR_clear_error();
  Cert := FsPath(Certfile);
  { both are in one file }
  if Keyfile = '' then
    Key := Cert
  else
    Key := FsPath(Keyfile);
  { without a password the library would ask at the terminal }
  if WithPassword then
  begin
    SSL_CTX_set_default_passwd_cb(FCtx, @PasswordCallbackC);
    SSL_CTX_set_default_passwd_cb_userdata(FCtx, Self);
  end;
  try
    ClearErrno;
    if SSL_CTX_use_certificate_chain_file(FCtx, Cert) <> 1 then
      Fail(3895);
    if SSL_CTX_use_PrivateKey_file(FCtx, Key, SSL_FILETYPE_PEM) <> 1 then
      Fail(3916);
    { the key must belong to the certificate }
    if SSL_CTX_check_private_key(FCtx) <> 1 then
      RaiseLastError(3924);
  finally
    SSL_CTX_set_default_passwd_cb(FCtx, nil);
    SSL_CTX_set_default_passwd_cb_userdata(FCtx, nil);
    { no copy of the password stays behind }
    if FPwText <> '' then
    begin
      { other variables may share the text }
      UniqueString(AnsiString(FPwText));
      FillChar(FPwText[1], Length(FPwText), 0);
    end;
    FPwText := '';
    FPwCallback := nil;
  end;
end;

procedure TSSLContext.LoadCertChain(const Certfile: string;
  const Keyfile: string);
begin
  DoLoadCertChain(Certfile, Keyfile, False);
end;

procedure TSSLContext.LoadCertChain(const Certfile, Keyfile: string;
  const Password: RawByteString);
begin
  FPwText := Password;
  DoLoadCertChain(Certfile, Keyfile, True);
end;

procedure TSSLContext.LoadCertChain(const Certfile, Keyfile: string;
  Password: TSSLPasswordCallback);
begin
  FPwCallback := Password;
  DoLoadCertChain(Certfile, Keyfile, True);
end;

{ _add_ca_certs }
procedure TSSLContext.AddCaCerts(P: Pointer; Len: SizeInt; Pem: Boolean);
var
  Bio, Store, Cert: Pointer;
  Loaded, R: Integer;
  AtEof: Boolean;
  Code: QWord;
begin
  if Len <= 0 then
    raise EPyValueError.Create('Empty certificate data');
  if Len > High(LongInt) then
    raise EPyOverflowError.Create('Certificate data is too long.');
  Bio := BIO_new_mem_buf(P, Len);
  if Bio = nil then
    RaiseTextError('Can''t allocate buffer', 3965);
  Store := SSL_CTX_get_cert_store(FCtx);
  { count what was found }
  Loaded := 0;
  AtEof := False;
  try
    while True do
    begin
      { one after the other until the end }
      if Pem then
        Cert := PEM_read_bio_X509(Bio, nil, nil, nil)
      else
      begin
        if BIO_ctrl(Bio, BIO_CTRL_EOF, 0, nil) <> 0 then
        begin
          AtEof := True;
          Break;
        end;
        Cert := d2i_X509_bio(Bio, nil);
      end;
      { the end or an error; this is found out below }
      if Cert = nil then
        Break;
      R := X509_STORE_add_cert(Store, Cert);
      X509_free(Cert);
      if R = 0 then
      begin
        { one that is there already does no harm }
        if not IsError(ERR_peek_last_error(), ERR_LIB_X509,
          X509_R_CERT_ALREADY_IN_HASH_TABLE) then
          Break;
        ERR_clear_error();
      end;
      Inc(Loaded);
    end;
    Code := ERR_peek_last_error();
    if Loaded = 0 then
    begin
      if Pem then
        RaiseTextError('no start line: cadata does not contain a ' +
          'certificate', 4014)
      else
        RaiseTextError('not enough data: cadata does not contain a ' +
          'certificate', 4014);
    end;
    { this is how the end of the data looks }
    if (not Pem and AtEof) or
      (Pem and IsError(Code, ERR_LIB_PEM, PEM_R_NO_START_LINE)) then
      ERR_clear_error()
    else if Code <> 0 then
      RaiseLastError(4027);
  finally
    BIO_free(Bio);
  end;
end;

procedure TSSLContext.LoadLocations(const Cafile, Capath: string);
var
  F, D: PAnsiChar;
begin
  F := FsPathOrNil(Cafile);
  D := FsPathOrNil(Capath);
  ClearErrno;
  if SSL_CTX_load_verify_locations(FCtx, F, D) <> 1 then
    { the system may know why }
    RaiseFileError(4146);
end;

procedure TSSLContext.LoadVerifyLocations(const Cafile, Capath,
  Cadata: string);
var
  I: Integer;
begin
  if (Cafile = '') and (Capath = '') and (Cadata = '') then
    raise EPyTypeError.Create(
      'cafile, capath and cadata cannot be all omitted');
  if Cadata <> '' then
  begin
    for I := 1 to Length(Cadata) do
      { bytes from 128 on are no text of a certificate }
      if Ord(Cadata[I]) >= 128 then
        raise EPyTypeError.Create('cadata should be an ASCII string or a ' +
          'bytes-like object');
    AddCaCerts(PAnsiChar(Cadata), Length(Cadata), True);
  end;
  { the files come after the text }
  if (Cafile <> '') or (Capath <> '') then
    LoadLocations(Cafile, Capath);
end;

procedure TSSLContext.LoadVerifyData(const Der: TByteArray);
begin
  AddCaCerts(DataOf(Der), Length(Der), False);
end;

procedure TSSLContext.SetDefaultVerifyPaths;
begin
  if SSL_CTX_set_default_verify_paths(FCtx) = 0 then
    RaiseLastError(4336);
end;

procedure TSSLContext.LoadDefaultCerts;
begin
  LoadDefaultCerts(PurposeServerAuth);
end;

procedure TSSLContext.LoadDefaultCerts(const Purpose: TPurpose);
{$IFDEF WINDOWS}
const
  STORES: array[0..1] of string = ('CA', 'ROOT');
var
  I, J, K: Integer;
  Certs: TWinCertificates;
  Use: Boolean;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  for I := 0 to 1 do
    try
      Certs := EnumCertificates(STORES[I]);
      for J := 0 to High(Certs) do
      begin
        { may be used for all, or for this purpose }
        Use := Certs[J].TrustAll;
        for K := 0 to High(Certs[J].Trust) do
          Use := Use or (Certs[J].Trust[K] = Purpose.Oid);
        if not Use or (Certs[J].Encoding <> 'x509_asn') then
          Continue;
        try
          LoadVerifyData(Certs[J].Data);
        except
          on E: ESSLError do
            Warnings.Warn('Bad certificate in Windows certificate store: ' +
              E.Message);
        end;
      end;
    except
      on E: EPyPermissionError do
        Warnings.Warn('unable to enumerate Windows certificate store');
    end;
  {$ELSE}
  { the purpose only chooses among the Windows stores }
  if Purpose.Nid = 0 then ;
  {$ENDIF}
  SetDefaultVerifyPaths;
end;

procedure TSSLContext.LoadDhParams(const Path: string);
var
  F: TFileIO;
  Data: TByteArray;
  Bio, Dh: Pointer;
  Ok: Boolean;
begin
  F := TFileIO.Create(Path);
  try
    Data := F.ReadAll;
  finally
    F.Free;
  end;
  Bio := BioOf(Data);
  if Bio = nil then
    RaiseLastError(4194);
  Dh := PEM_read_bio_DHparams(Bio, nil, nil, nil);
  BIO_free(Bio);
  if Dh = nil then
    RaiseLastError(4194);
  Ok := SSL_CTX_ctrl(FCtx, SSL_CTRL_SET_TMP_DH, 0, Dh) <> 0;
  DH_free(Dh);
  if not Ok then
    RaiseLastError(4200);
end;

procedure TSSLContext.SetEcdhCurve(const Name: string);
var
  Nid: LongInt;
begin
  { the short name of the curve }
  Nid := OBJ_sn2nid(FsPath(Name));
  if Nid = 0 then
    raise EPyValueError.Create('unknown elliptic curve name ' +
      PythonReprStr(Name));
  if SSL_CTX_ctrl(FCtx, SSL_CTRL_SET_GROUPS, 1, @Nid) = 0 then
    RaiseLastError(4375);
end;

procedure TSSLContext.SetCiphers(const Ciphers: string);
begin
  if Pos(#0, Ciphers) > 0 then
    raise EPyValueError.Create('embedded null character');
  if SSL_CTX_set_cipher_list(FCtx, PAnsiChar(Ciphers)) = 0 then
  begin
    ERR_clear_error();
    raise ESSLError.Create('No cipher can be selected.');
  end;
end;

{ cipher_to_dict }
function CipherInfo(C: Pointer): TSSLCipherInfo;
var
  Buf: array[0..511] of AnsiChar;

  function LongName(Nid: LongInt): string;
  begin
    { not known, or none }
    if Nid = 0 then
      Result := ''
    else
      Result := Str(OBJ_nid2ln(Nid));
  end;

begin
  Result.Name := Str(SSL_CIPHER_get_name(C));
  Result.Protocol := Str(SSL_CIPHER_get_version(C));
  Result.Id := SSL_CIPHER_get_id(C);
  FillChar(Buf, SizeOf(Buf), 0);
  SSL_CIPHER_description(C, @Buf[0], SizeOf(Buf) - 1);
  Result.Description := PAnsiChar(@Buf[0]);
  { without the end of the line }
  if (Length(Result.Description) > 1) and
    (Result.Description[Length(Result.Description)] = #10) then
    SetLength(Result.Description, Length(Result.Description) - 1);
  Result.AlgBits := 0;
  Result.StrengthBits := SSL_CIPHER_get_bits(C, @Result.AlgBits);
  Result.Aead := SSL_CIPHER_is_aead(C) <> 0;
  Result.Symmetric := LongName(SSL_CIPHER_get_cipher_nid(C));
  Result.Digest := LongName(SSL_CIPHER_get_digest_nid(C));
  Result.Kea := LongName(SSL_CIPHER_get_kx_nid(C));
  Result.Auth := LongName(SSL_CIPHER_get_auth_nid(C));
end;

function TSSLContext.GetCiphers: TSSLCipherInfos;
var
  S, Stack: Pointer;
  I: Integer;
begin
  Result := nil;
  { only a connection has the full list }
  S := SSL_new(FCtx);
  if S = nil then
    RaiseLastError(3272);
  try
    Stack := SSL_get_ciphers(S);
    if Stack = nil then
      Exit;
    SetLength(Result, OPENSSL_sk_num(Stack));
    for I := 0 to High(Result) do
      Result[I] := CipherInfo(OPENSSL_sk_value(Stack, I));
  finally
    SSL_free(S);
  end;
end;

{ the wire form of a protocol list }
function JoinProtocols(const Protocols: array of string;
  const What: string): RawByteString;
var
  I: Integer;
  B: TByteArray;
begin
  Result := '';
  for I := 0 to High(Protocols) do
  begin
    B := CodecEncodeText(Protocols[I], 'ascii');
    { the length must fit into one byte }
    if (B = nil) or (Length(B) > 255) then
      raise ESSLError.Create(What +
        ' protocols must be 1 to 255 in length');
    { the length, then the name }
    Result := Result + AnsiChar(Length(B)) + Protocols[I];
  end;
end;

procedure TSSLContext.SetAlpnProtocols(const Protocols: array of string);
begin
  FAlpn := JoinProtocols(Protocols, 'ALPN');
  if SSL_CTX_set_alpn_protos(FCtx, PAnsiChar(FAlpn), Length(FAlpn)) <> 0 then
    raise EPyMemoryError.Create('');
  { the server chooses with the callback }
  SSL_CTX_set_alpn_select_cb(FCtx, @SelectAlpnC, Self);
end;

procedure TSSLContext.SetNpnProtocols(const Protocols: array of string);
begin
  Deprecated('ssl NPN is deprecated, use ALPN instead');
  { Python checks the names and then fails, so do the same }
  JoinProtocols(Protocols, 'NPN');
  raise EPyAttributeError.Create(
    '''SSLContext'' object has no attribute ''_set_npn_protocols''');
end;

{ X509_STORE_get1_objects: the caller unlocks }
function LockObjects(Ctx: Pointer; out Store: Pointer): Pointer;
begin
  Store := SSL_CTX_get_cert_store(Ctx);
  if X509_STORE_lock(Store) = 0 then
    raise EPyMemoryError.Create('failed to query cert store');
  Result := X509_STORE_get0_objects(Store);
end;

function TSSLContext.CertStoreStats: TSSLStoreStats;
var
  Store, Objs, Obj: Pointer;
  I: Integer;
begin
  Result.X509 := 0;
  Result.Crl := 0;
  Result.X509Ca := 0;
  Objs := LockObjects(FCtx, Store);
  for I := 0 to OPENSSL_sk_num(Objs) - 1 do
  begin
    Obj := OPENSSL_sk_value(Objs, I);
    case X509_OBJECT_get_type(Obj) of
      X509_LU_X509:
        begin
          Inc(Result.X509);
          { certificates that may sign others }
          if X509_check_ca(X509_OBJECT_get0_X509(Obj)) <> 0 then
            Inc(Result.X509Ca);
        end;
      X509_LU_CRL: Inc(Result.Crl);
    end;
  end;
  X509_STORE_unlock(Store);
end;

function TSSLContext.GetCaCertsDer: TBytesArray;
var
  Store, Objs, Obj, Cert: Pointer;
  I: Integer;
begin
  Result := nil;
  Objs := LockObjects(FCtx, Store);
  try
    for I := 0 to OPENSSL_sk_num(Objs) - 1 do
    begin
      Obj := OPENSSL_sk_value(Objs, I);
      if X509_OBJECT_get_type(Obj) <> X509_LU_X509 then
        Continue;
      Cert := X509_OBJECT_get0_X509(Obj);
      { only those that may sign others }
      if X509_check_ca(Cert) = 0 then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := X509ToDer(Cert);
    end;
  finally
    X509_STORE_unlock(Store);
  end;
end;

function TSSLContext.GetCaCerts: TSSLCerts;
var
  Ders: TBytesArray;
  I: Integer;
begin
  Result := nil;
  { as bytes first, as the list is locked meanwhile }
  Ders := GetCaCertsDer;
  SetLength(Result, Length(Ders));
  for I := 0 to High(Ders) do
    Result[I] := DecodeCert(Ders[I]);
end;

function TSSLContext.SessionStats: TSSLSessionStats;

  function Get(Cmd: LongInt): Int64;
  begin
    Result := SSL_CTX_ctrl(FCtx, Cmd, 0, nil);
  end;

begin
  Result.Number := Get(SSL_CTRL_SESS_NUMBER);
  Result.Connect := Get(SSL_CTRL_SESS_CONNECT);
  Result.ConnectGood := Get(SSL_CTRL_SESS_CONNECT_GOOD);
  Result.ConnectRenegotiate := Get(SSL_CTRL_SESS_CONNECT_RENEGOTIATE);
  Result.Accept := Get(SSL_CTRL_SESS_ACCEPT);
  Result.AcceptGood := Get(SSL_CTRL_SESS_ACCEPT_GOOD);
  Result.AcceptRenegotiate := Get(SSL_CTRL_SESS_ACCEPT_RENEGOTIATE);
  Result.Hits := Get(SSL_CTRL_SESS_HIT);
  Result.Misses := Get(SSL_CTRL_SESS_MISSES);
  Result.Timeouts := Get(SSL_CTRL_SESS_TIMEOUTS);
  Result.CacheFull := Get(SSL_CTRL_SESS_CACHE_FULL);
end;

procedure CheckClientOnly(ServerSide: Boolean; const Hostname: string;
  Session: TSSLSession);
begin
  { a client may have both }
  if not ServerSide then
    Exit;
  if Hostname <> '' then
    raise EPyValueError.Create(
      'server_hostname can only be specified in client mode');
  if Session <> nil then
    raise EPyValueError.Create(
      'session can only be specified in client mode');
end;

function TSSLContext.WrapSocket(Sock: TPySocket; ServerSide: Boolean;
  const ServerHostname: string; DoHandshakeOnConnect: Boolean;
  SuppressRaggedEofs: Boolean; Session: TSSLSession): TSSLSocket;
begin
  if Sock.GetSockOpt(SOL_SOCKET, SO_TYPE) <> SOCK_STREAM then
    raise EPyNotImplementedError.Create('only stream sockets are supported');
  CheckClientOnly(ServerSide, ServerHostname, Session);
  { there would be nothing to compare }
  if FCheckHostname and (ServerHostname = '') then
    raise EPyValueError.Create('check_hostname requires server_hostname');
  Result := SSLSocketClass.CreateWrapped(Self, Sock, ServerSide, ServerHostname,
    DoHandshakeOnConnect, SuppressRaggedEofs, Session);
end;

function TSSLContext.WrapBio(Incoming, Outgoing: TMemoryBIO;
  ServerSide: Boolean; const ServerHostname: string;
  Session: TSSLSession): TSSLObject;
var
  Name: string;
begin
  Name := EncodeHostname(ServerHostname);
  CheckClientOnly(ServerSide, Name, Session);
  Result := SSLObjectClass.CreateWrapped(Self, Incoming, Outgoing, ServerSide,
    Name, Session);
end;

{ ---- SSLSocket ---- }

{ SSLSocket._create }
constructor TSSLSocket.CreateWrapped(ACtx: TSSLContext; Sock: TPySocket;
  AServerSide: Boolean; const AHostname: string; ADoHandshake,
  ASuppress: Boolean; ASession: TSSLSession);
const
  EARLY = 'Closed before TLS handshake with data in recv buffer.';
var
  Timeout: Double;
  WasBlocking, IsConnected: Boolean;
  Got: SizeInt;
  B: Byte;
  E: ESSLError;
  Number: Integer;
begin
  { first of all: the destructor needs it }
  InitCriticalSection(FLock);
  Timeout := Sock.GetTimeout;
  { take over the open socket }
  inherited CreateFd(Sock.Fileno, Sock.Family, Sock.Kind, Sock.Proto);
  { the old object has nothing left to close }
  Sock.Detach;
  FContext := ACtx;
  FSession := ASession;
  FServerSide := AServerSide;
  FServerHostname := ACtx.EncodeHostname(AHostname);
  FDoHandshake := ADoHandshake;
  FSuppress := ASuppress;
  Number := 0;
  try
    GetPeerName;
  { is the socket connected? }
  except
    on X: EPyOSError do
      if X.Errno = SocketNotConnected then
        Number := X.Errno
      else
        raise;
  end;
  IsConnected := Number = 0;
  if not IsConnected then
  begin
    { look without waiting }
    WasBlocking := GetBlocking;
    SetBlocking(False);
    Got := 0;
    try
      { one byte is enough to know }
      Got := RecvBuf(@B, 1);
    except
      on X: EPyOSError do
        if (X.Errno <> SocketNotConnected) and (X.Errno <> SocketInvalid)
        then
          raise;
    end;
    SetBlocking(WasBlocking);
    if Got > 0 then
    begin
      { the clear text must not pass for the peer's }
      E := ESSLError.CreateSsl(Number, EARLY);
      E.Reason := EARLY;
      raise E;
    end;
  end;
  SetTimeout(Timeout);
  FConnected := IsConnected;
  if IsConnected then
  begin
    { now begin with TLS }
    SetConn(TSSLConnection.CreateNative(ACtx, Self, AServerSide,
      FServerHostname, Self, ASession, nil, nil));
    if ADoHandshake then
    begin
      { the handshake needs to wait }
      if TimeoutNs = 0 then
        raise EPyValueError.Create('do_handshake_on_connect should not be ' +
          'specified for non-blocking sockets');
      DoHandshake;
    end;
  end;
end;

destructor TSSLSocket.Destroy;
begin
  { before the socket under it is closed }
  SetConn(nil);
  inherited Destroy;
  DoneCriticalSection(FLock);
end;

{ the connection, kept alive until DropRef; nil for None }
function TSSLSocket.Grab: TSSLConnection;
begin
  EnterCriticalSection(FLock);
  { nobody may take it away in between }
  Result := FConn;
  if Result <> nil then
    InterlockedIncrement(Result.FRefs);
  LeaveCriticalSection(FLock);
end;

{ self._sslobj.Attr }
function TSSLSocket.Need(const Attr: string): TSSLConnection;
begin
  Result := Grab;
  if Result = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''' + Attr + '''');
end;

procedure TSSLSocket.SetConn(AConn: TSSLConnection);
var
  Old: TSSLConnection;
begin
  EnterCriticalSection(FLock);
  Old := FConn;
  FConn := AConn;
  LeaveCriticalSection(FLock);
  { freed when the last call is done }
  if Old <> nil then
    Old.DropRef;
end;

procedure TSSLSocket.RealClose;
begin
  SetConn(nil);
  inherited RealClose;
end;

function TSSLSocket.PyClass: string;
begin
  Result := 'ssl.SSLSocket';
end;

procedure TSSLSocket.CheckConnected;
begin
  { ENOTCONN if it really is not }
  if not FConnected then
    GetPeerName;
end;

procedure TSSLSocket.SetContext(ACtx: TSSLContext);
var
  C: TSSLConnection;
begin
  FContext := ACtx;
  C := Need('context');
  try
    C.SetContext(ACtx);
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.Accept(out Addr: TSockAddress): TPySocket;
var
  Plain: TPySocket;
begin
  { the usual way first, then put TLS around it }
  Plain := inherited Accept(Addr);
  try
    Result := FContext.WrapSocket(Plain, True, '', FDoHandshake, FSuppress);
  finally
    Plain.Free;
  end;
end;

{ _real_connect }
function TSSLSocket.RealConnect(const Addr: TSockAddress; Ex: Boolean):
  Integer;
begin
  if FServerSide then
    raise EPyValueError.Create('can''t connect in server-side mode');
  { only once }
  if FConnected or (FConn <> nil) then
    raise EPyValueError.Create(
      'attempt to connect already-connected SSLSocket!');
  { the object is there before the connection }
  SetConn(TSSLConnection.CreateNative(FContext, Self, False,
    FServerHostname, Self, FSession, nil, nil));
  Result := 0;
  try
    if Ex then
      Result := inherited ConnectEx(Addr)
    else
      inherited Connect(Addr);
    if Result = 0 then
    begin
      FConnected := True;
      if FDoHandshake then
        DoHandshake;
    end;
  except
    on E: Exception do
    begin
      { back to an open socket without TLS }
      if (E is EPyOSError) or (E is EPyValueError) then
        SetConn(nil);
      raise;
    end;
  end;
end;

procedure TSSLSocket.Connect(const Addr: TSockAddress);
begin
  RealConnect(Addr, False);
end;

function TSSLSocket.ConnectEx(const Addr: TSockAddress): Integer;
begin
  Result := RealConnect(Addr, True);
end;

function TSSLSocket.Dup: TPySocket;
begin
  { the state of TLS cannot be doubled }
  raise EPyNotImplementedError.Create('Can''t dup() SSLSocket instances');
  Result := nil;
end;

procedure TSSLSocket.Shutdown(How: Integer);
begin
  { go on without TLS }
  SetConn(nil);
  inherited Shutdown(How);
end;

procedure NoFlags(Flags: Integer; const Name: string);
begin
  if Flags <> 0 then
    raise EPyValueError.Create('non-zero flags not allowed in calls to ' +
      Name + '() on <class ''ssl.SSLSocket''>');
end;

function NotAllowed(const Name: string): string;
begin
  Result := Name + ' not allowed on instances of <class ''ssl.SSLSocket''>';
end;

function TSSLSocket.ReadBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  C: TSSLConnection;
begin
  C := Grab;
  if C = nil then
    raise EPyValueError.Create('Read on closed or unwrapped SSL socket.');
  try
    try
      Result := C.Read(Buf, Count);
    except
      on E: ESSLError do
        { many servers end without saying so }
        if FSuppress and (E.Errno = SSL_ERROR_EOF) then
          Result := 0
        else
          raise;
    end;
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.Read(Len: SizeInt): TByteArray;
var
  Got: SizeInt;
begin
  Result := nil;
  if Len > 0 then
    SetLength(Result, Len);
  Got := ReadBuf(DataOf(Result), Len);
  SetLength(Result, Got);
end;

function TSSLSocket.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  C: TSSLConnection;
begin
  C := Grab;
  if C = nil then
    raise EPyValueError.Create('Write on closed or unwrapped SSL socket.');
  try
    Result := C.Write(Buf, Count);
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.Write(const Data: TByteArray): SizeInt;
begin
  Result := WriteBuf(DataOf(Data), Length(Data));
end;

function TSSLSocket.RecvBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
begin
  { without TLS it is a normal socket }
  if FConn = nil then
    Exit(inherited RecvBuf(Buf, Count, Flags));
  NoFlags(Flags, 'recv');
  Result := ReadBuf(Buf, Count);
end;

function TSSLSocket.RecvInto(var Buffer: TByteArray; NBytes: SizeInt;
  Flags: Integer): SizeInt;
begin
  { the same in the calls below }
  if FConn = nil then
    Exit(inherited RecvInto(Buffer, NBytes, Flags));
  NoFlags(Flags, 'recv_into');
  { _ssl reads into the whole buffer unless told less }
  if (NBytes <= 0) or (NBytes > Length(Buffer)) then
    NBytes := Length(Buffer);
  Result := ReadBuf(DataOf(Buffer), NBytes);
end;

function TSSLSocket.RecvFromBuf(Buf: PByte; Count: SizeInt; Flags: Integer;
  out Addr: TSockAddress): SizeInt;
begin
  if FConn <> nil then
    raise EPyValueError.Create(NotAllowed('recvfrom'));
  Result := inherited RecvFromBuf(Buf, Count, Flags, Addr);
end;

function TSSLSocket.RecvFromInto(var Buffer: TByteArray;
  out Addr: TSockAddress; NBytes: SizeInt; Flags: Integer): SizeInt;
begin
  if FConn <> nil then
    raise EPyValueError.Create(NotAllowed('recvfrom_into'));
  Result := inherited RecvFromInto(Buffer, Addr, NBytes, Flags);
end;

function TSSLSocket.SendBuf(Buf: PByte; Count: SizeInt; Flags: Integer):
  SizeInt;
begin
  if FConn = nil then
    { a normal socket }
    Exit(inherited SendBuf(Buf, Count, Flags));
  NoFlags(Flags, 'send');
  Result := WriteBuf(Buf, Count);
end;

procedure TSSLSocket.SendAllBuf(Buf: PByte; Count: SizeInt; Flags: Integer);
var
  Done: SizeInt;
begin
  if FConn = nil then
  begin
    inherited SendAllBuf(Buf, Count, Flags);
    Exit;
  end;
  NoFlags(Flags, 'sendall');
  Done := 0;
  { the record may be sent in parts }
  while Done < Count do
    Inc(Done, SendBuf(Buf + Done, Count - Done));
end;

function TSSLSocket.SendToBuf(Buf: PByte; Count: SizeInt;
  const Addr: TSockAddress; Flags: Integer): SizeInt;
begin
  if FConn <> nil then
    raise EPyValueError.Create(NotAllowed('sendto'));
  Result := inherited SendToBuf(Buf, Count, Addr, Flags);
end;

{$IFDEF LINUX}
{$PUSH}{$WARN 5024 OFF}{$WARN 5058 OFF}{$WARN 5057 OFF}
function TSSLSocket.SendMsg(const Buffers: array of TByteArray;
  const AncData: array of TControlMessage; Flags: Integer;
  const Addr: TSockAddress): SizeInt;
begin
  raise EPyNotImplementedError.Create(NotAllowed('sendmsg'));
  Result := 0;
end;

function TSSLSocket.RecvMsg(BufSize, AncBufSize: SizeInt; Flags: Integer;
  out AncData: TControlMessages; out MsgFlags: Integer;
  out Addr: TSockAddress): TByteArray;
begin
  AncData := nil;
  MsgFlags := 0;
  Addr := NoAddr;
  raise EPyNotImplementedError.Create(NotAllowed('recvmsg'));
  Result := nil;
end;

function TSSLSocket.RecvMsgInto(const Buffers: array of TSockBuffer;
  AncBufSize: SizeInt; Flags: Integer; out AncData: TControlMessages;
  out MsgFlags: Integer; out Addr: TSockAddress): SizeInt;
begin
  AncData := nil;
  MsgFlags := 0;
  Addr := NoAddr;
  raise EPyNotImplementedError.Create(NotAllowed('recvmsg_into'));
  Result := 0;
end;
{$POP}
{$ENDIF}

function TSSLSocket.SendFile(AFile: TIOBase; Offset, Count: Int64): Int64;
begin
  { the system cannot encrypt, so send it piece by piece }
  if FConn <> nil then
    Result := SendFileUseSend(AFile, Offset, Count)
  else
    Result := inherited SendFile(AFile, Offset, Count);
end;

procedure TSSLSocket.DoHandshake(Block: Boolean);
var
  Timeout: Double;
  C: TSSLConnection;
begin
  CheckConnected;
  Timeout := GetTimeout;
  try
    { wait for this one time }
    if (TimeoutNs = 0) and Block then
      SetTimeout(TimeoutNone);
    C := Need('do_handshake');
    try
      C.DoHandshake;
    finally
      C.DropRef;
    end;
  finally
    SetTimeout(Timeout);
  end;
end;

function TSSLSocket.Unwrap: TPySocket;
var
  C: TSSLConnection;
begin
  C := Grab;
  if C = nil then
    raise EPyValueError.Create('No SSL wrapper around ' + Repr);
  try
    C.Shutdown;
  finally
    C.DropRef;
  end;
  { the clear socket stays open }
  SetConn(nil);
  Result := Self;
end;

function TSSLSocket.GetPeerCert: TSSLCert;
var
  C: TSSLConnection;
begin
  CheckConnected;
  C := Need('getpeercert');
  try
    Result := C.GetPeerCert;
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.GetPeerCertDer: TByteArray;
var
  C: TSSLConnection;
begin
  CheckConnected;
  C := Need('getpeercert');
  try
    Result := C.GetPeerCertDer;
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.SelectedAlpnProtocol: string;
var
  C: TSSLConnection;
begin
  Result := '';
  C := Grab;
  if C <> nil then
    try
      Result := C.SelectedAlpnProtocol;
    finally
      C.DropRef;
    end;
end;

function TSSLSocket.SelectedNpnProtocol: string;
begin
  { this older way is not in use any more }
  Deprecated('ssl NPN is deprecated, use ALPN instead');
  Result := '';
end;

function TSSLSocket.Cipher: TSSLCipher;
var
  C: TSSLConnection;
begin
  C := Grab;
  if C = nil then
    Exit(CipherTuple(nil));
  try
    Result := C.Cipher;
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.SharedCiphers(out List: TSSLCiphers): Boolean;
var
  C: TSSLConnection;
begin
  List := nil;
  C := Grab;
  if C = nil then
    Exit(False);
  try
    Result := C.SharedCiphers(List);
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.Compression: string;
var
  C: TSSLConnection;
begin
  Result := '';
  C := Grab;
  if C <> nil then
    try
      Result := C.Compression;
    finally
      C.DropRef;
    end;
end;

function TSSLSocket.Pending: Integer;
var
  C: TSSLConnection;
begin
  Result := 0;
  C := Grab;
  if C <> nil then
    try
      Result := C.Pending;
    finally
      C.DropRef;
    end;
end;

function TSSLSocket.GetChannelBinding(const CbType: string): TByteArray;
var
  C: TSSLConnection;
begin
  Result := nil;
  C := Grab;
  if C <> nil then
    try
      Result := C.GetChannelBinding(CbType);
    finally
      C.DropRef;
    end
  { Python checks the name even without a connection }
  else if CbType <> 'tls-unique' then
    raise EPyValueError.Create(CbType +
      ' channel binding type not implemented');
end;

function TSSLSocket.Version: string;
var
  C: TSSLConnection;
begin
  Result := '';
  C := Grab;
  if C <> nil then
    try
      Result := C.Version;
    finally
      C.DropRef;
    end;
end;

procedure TSSLSocket.VerifyClientPostHandshake;
var
  C: TSSLConnection;
begin
  C := Grab;
  if C = nil then
    raise EPyValueError.Create('No SSL wrapper around ' + Repr);
  try
    C.VerifyClientPostHandshake;
  finally
    C.DropRef;
  end;
end;

function TSSLSocket.GetSession: TSSLSession;
var
  C: TSSLConnection;
begin
  Result := nil;
  C := Grab;
  if C <> nil then
    try
      Result := C.GetSession;
    finally
      C.DropRef;
    end;
end;

procedure TSSLSocket.SetSession(ASession: TSSLSession);
var
  C: TSSLConnection;
begin
  { used for the next connection }
  FSession := ASession;
  C := Grab;
  if C <> nil then
    try
      C.SetSession(ASession);
    finally
      C.DropRef;
    end;
end;

function TSSLSocket.SessionReused: Boolean;
var
  C: TSSLConnection;
begin
  Result := False;
  C := Grab;
  if C <> nil then
    try
      Result := C.SessionReused;
    finally
      C.DropRef;
    end;
end;

{ ---- SSLObject ---- }

constructor TSSLObject.CreateWrapped(ACtx: TSSLContext; Incoming,
  Outgoing: TMemoryBIO; AServerSide: Boolean; const AHostname: string;
  ASession: TSSLSession);
begin
  inherited Create;
  { the data goes through memory, so there is no socket }
  FConn := TSSLConnection.CreateNative(ACtx, nil, AServerSide, AHostname,
    Self, ASession, Incoming, Outgoing);
end;

destructor TSSLObject.Destroy;
begin
  if FConn <> nil then
    FConn.DropRef;
  inherited Destroy;
end;

function TSSLObject.GetContext: TSSLContext;
begin
  Result := FConn.Context;
end;

procedure TSSLObject.SetContext(ACtx: TSSLContext);
begin
  FConn.SetContext(ACtx);
end;

function TSSLObject.GetServerSide: Boolean;
begin
  Result := FConn.ServerSide;
end;

function TSSLObject.GetServerHostname: string;
begin
  Result := FConn.ServerHostname;
end;

function TSSLObject.ReadBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := FConn.Read(Buf, Count);
end;

function TSSLObject.Read(Len: SizeInt): TByteArray;
var
  Got: SizeInt;
begin
  Result := nil;
  if Len > 0 then
    SetLength(Result, Len);
  Got := FConn.Read(DataOf(Result), Len);
  SetLength(Result, Got);
end;

function TSSLObject.ReadStr(Len: SizeInt): RawByteString;
begin
  Result := BytesToRaw(Read(Len));
end;

function TSSLObject.Write(const Data: TByteArray): SizeInt;
begin
  Result := FConn.Write(DataOf(Data), Length(Data));
end;

function TSSLObject.WriteStr(const Data: RawByteString): SizeInt;
begin
  Result := Write(RawToBytes(Data));
end;

procedure TSSLObject.DoHandshake;
begin
  FConn.DoHandshake;
end;

procedure TSSLObject.Unwrap;
begin
  FConn.Shutdown;
end;

function TSSLObject.GetPeerCert: TSSLCert;
begin
  Result := FConn.GetPeerCert;
end;

function TSSLObject.GetPeerCertDer: TByteArray;
begin
  Result := FConn.GetPeerCertDer;
end;

function TSSLObject.SelectedAlpnProtocol: string;
begin
  Result := FConn.SelectedAlpnProtocol;
end;

function TSSLObject.SelectedNpnProtocol: string;
begin
  Deprecated('ssl NPN is deprecated, use ALPN instead');
  Result := '';
end;

function TSSLObject.Cipher: TSSLCipher;
begin
  Result := FConn.Cipher;
end;

function TSSLObject.SharedCiphers(out List: TSSLCiphers): Boolean;
begin
  Result := FConn.SharedCiphers(List);
end;

function TSSLObject.Compression: string;
begin
  Result := FConn.Compression;
end;

function TSSLObject.Pending: Integer;
begin
  Result := FConn.Pending;
end;

function TSSLObject.GetChannelBinding(const CbType: string): TByteArray;
begin
  Result := FConn.GetChannelBinding(CbType);
end;

function TSSLObject.Version: string;
begin
  Result := FConn.Version;
end;

procedure TSSLObject.VerifyClientPostHandshake;
begin
  FConn.VerifyClientPostHandshake;
end;

function TSSLObject.GetSession: TSSLSession;
begin
  Result := FConn.GetSession;
end;

procedure TSSLObject.SetSession(ASession: TSSLSession);
begin
  FConn.SetSession(ASession);
end;

function TSSLObject.SessionReused: Boolean;
begin
  Result := FConn.SessionReused;
end;

{ ---- ASN.1 objects ---- }

{ asn1obj2py }
function PurposeOf(Obj: Pointer): TPurpose;
begin
  Result.Nid := OBJ_obj2nid(Obj);
  { 0 stands for "not known" }
  if Result.Nid = 0 then
    raise EPyValueError.Create('Unknown object');
  Result.ShortName := Str(OBJ_nid2sn(Result.Nid));
  Result.LongName := Str(OBJ_nid2ln(Result.Nid));
  Result.Oid := ObjText(Obj, 1);
end;

{ txt2obj }
function PurposeFromText(const Text: string; NoName: LongInt): TPurpose;
var
  Obj: Pointer;
begin
  NeedSsl;
  if Pos(#0, Text) > 0 then
    raise EPyValueError.Create('embedded null character');
  { a name or a number with points }
  Obj := OBJ_txt2obj(PAnsiChar(Text), NoName);
  if Obj = nil then
  begin
    ERR_clear_error();
    raise EPyValueError.Create('unknown object ''' + Copy(Text, 1, 100) +
      '''');
  end;
  try
    Result := PurposeOf(Obj);
  finally
    ASN1_OBJECT_free(Obj);
  end;
end;

function PurposeFromOid(const Oid: string): TPurpose;
begin
  Result := PurposeFromText(Oid, 1);
end;

function PurposeFromName(const Name: string): TPurpose;
begin
  Result := PurposeFromText(Name, 0);
end;

function PurposeFromNid(Nid: Integer): TPurpose;
var
  Obj: Pointer;
begin
  NeedSsl;
  if Nid < 0 then
    raise EPyValueError.Create('NID must be positive.');
  Obj := OBJ_nid2obj(Nid);
  if Obj = nil then
  begin
    ERR_clear_error();
    raise EPyValueError.CreateFmt('unknown NID %d', [Nid]);
  end;
  try
    Result := PurposeOf(Obj);
  finally
    ASN1_OBJECT_free(Obj);
  end;
end;

function SamePurpose(const A, B: TPurpose): Boolean;
begin
  Result := (A.Nid = B.Nid) and (A.ShortName = B.ShortName) and
    (A.LongName = B.LongName) and (A.Oid = B.Oid);
end;

function PurposeIsServerAuth(const P: TPurpose): Boolean;
begin
  Result := SamePurpose(P, PurposeServerAuth);
end;

function PurposeIsClientAuth(const P: TPurpose): Boolean;
begin
  Result := SamePurpose(P, PurposeClientAuth);
end;

procedure BadPurpose(const P: TPurpose);
begin
  { the text of the object in Python }
  raise EPyValueError.Create('_ASN1Object(nid=' + IntToStr(P.Nid) +
    ', shortname=' + PythonReprStr(P.ShortName) + ', longname=' +
    PythonReprStr(P.LongName) + ', oid=' + PythonReprStr(P.Oid) + ')');
end;

{ ---- contexts with defaults ---- }

{ os.environ; False when the name is not there }
function EnvLookup(const Name: string; out Value: string): Boolean;
var
  I, P: Integer;
  S: string;
begin
  Value := '';
  I := 1;
  { GetEnvironmentVariableCount counts only once }
  { until the list ends }
  S := GetEnvironmentString(I);
  while S <> '' do
  begin
    P := Pos('=', S);
    { capital letters do not count on Windows }
    if (P > 1) and
      {$IFDEF WINDOWS} SameText(Copy(S, 1, P - 1), Name)
      {$ELSE} (Copy(S, 1, P - 1) = Name) {$ENDIF} then
    begin
      Value := Copy(S, P + 1, MaxInt);
      Exit(True);
    end;
    Inc(I);
    S := GetEnvironmentString(I);
  end;
  Result := False;
end;

{ the common end of both kinds of context }
procedure AddRoots(Ctx: TSSLContext; const Purpose: TPurpose;
  const Cafile, Capath, Cadata: string);
var
  LogFile: string;
begin
  { what the program gave, or else the certificates of the system }
  if (Cafile <> '') or (Capath <> '') or (Cadata <> '') then
    Ctx.LoadVerifyLocations(Cafile, Capath, Cadata)
  else if Ctx.VerifyMode <> CERT_NONE then
    Ctx.LoadDefaultCerts(Purpose);
  { for looking into the traffic while testing }
  if EnvLookup('SSLKEYLOGFILE', LogFile) and (LogFile <> '') then
    Ctx.KeylogFilename := LogFile;
end;

function CreateDefaultContext: TSSLContext;
begin
  Result := CreateDefaultContext(PurposeServerAuth);
end;

function CreateDefaultContext(const Purpose: TPurpose; const Cafile: string;
  const Capath: string; const Cadata: string): TSSLContext;
begin
  Result := nil;
  { the purpose tells the side of the other one }
  if PurposeIsServerAuth(Purpose) then
    Result := TSSLContext.Create(PROTOCOL_TLS_CLIENT)
  else if PurposeIsClientAuth(Purpose) then
    Result := TSSLContext.Create(PROTOCOL_TLS_SERVER)
  else
    BadPurpose(Purpose);
  try
    AddRoots(Result, Purpose, Cafile, Capath, Cadata);
  except
    Result.Free;
    raise;
  end;
end;

function CreateUnverifiedContext: TSSLContext;
begin
  Result := CreateUnverifiedContext(ProtocolNone);
end;

function CreateUnverifiedContext(Protocol: Int64; CertReqs: Int64;
  CheckHostname: Boolean): TSSLContext;
begin
  Result := CreateUnverifiedContext(Protocol, CertReqs, CheckHostname,
    PurposeServerAuth, '', '', '', '', '');
end;

function CreateUnverifiedContext(Protocol: Int64; CertReqs: Int64;
  CheckHostname: Boolean; const Purpose: TPurpose; const Certfile: string;
  const Keyfile: string; const Cafile: string; const Capath: string;
  const Cadata: string): TSSLContext;
begin
  if PurposeIsServerAuth(Purpose) then
  begin
    { choose the side only if the program has not }
    if Protocol = ProtocolNone then
      Protocol := PROTOCOL_TLS_CLIENT;
  end
  else if PurposeIsClientAuth(Purpose) then
  begin
    if Protocol = ProtocolNone then
      Protocol := PROTOCOL_TLS_SERVER;
  end
  else
    BadPurpose(Purpose);
  Result := TSSLContext.Create(Protocol);
  try
    { off first, as "none" is not allowed while it is on }
    Result.CheckHostname := CheckHostname;
    if CertReqs <> CertReqsNone then
      Result.VerifyMode := CertReqs;
    if CheckHostname then
      Result.CheckHostname := True;
    { the key alone is of no use }
    if (Keyfile <> '') and (Certfile = '') then
      raise EPyValueError.Create('certfile must be specified');
    if Certfile <> '' then
      Result.LoadCertChain(Certfile, Keyfile);
    AddRoots(Result, Purpose, Cafile, Capath, Cadata);
  except
    Result.Free;
    raise;
  end;
end;

{ ---- certificate text ---- }

{ time.strptime(S, ' %d %H:%M:%S %Y GMT') and calendar.timegm }
function CertTimeToSeconds(const CertTime: string): Int64;
const
  FMT = ' %d %H:%M:%S %Y GMT';
  MONTHS: array[1..12] of string[3] = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
var
  M, Month, P, Day, Hour, Minute, Second, Year: Integer;
  S: string;
  Ok: Boolean;

  procedure Spaces;
  var
    From: Integer;
  begin
    From := P;
    { the blanks of Python }
    while (P <= Length(S)) and (S[P] in [#9..#13, #28..#32]) do
      Inc(P);
    Ok := Ok and (P > From);
  end;

  { up to two digits, as many as give at most Limit }
  function Num(Limit: Integer): Integer;
  begin
    Result := 0;
    { at least one digit }
    if (P > Length(S)) or not (S[P] in ['0'..'9']) then
    begin
      Ok := False;
      Exit;
    end;
    Result := Ord(S[P]) - 48;
    Inc(P);
    { a second one only if the number stays in range }
    if (P <= Length(S)) and (S[P] in ['0'..'9']) and
      (Result * 10 + Ord(S[P]) - 48 <= Limit) then
    begin
      Result := Result * 10 + Ord(S[P]) - 48;
      Inc(P);
    end;
  end;

  procedure Colon;
  begin
    Ok := Ok and (P <= Length(S)) and (S[P] = ':');
    Inc(P);
  end;

begin
  Month := 0;
  { the names of the months do not depend on the language }
  for M := 1 to 12 do
    if SameText(Copy(CertTime, 1, 3), MONTHS[M]) then
      Month := M;
  if Month = 0 then
    raise EPyValueError.Create('time data ' + PythonReprStr(CertTime) +
      ' does not match format "%b' + FMT + '"');
  S := Copy(CertTime, 4, MaxInt);
  P := 1;
  Ok := True;
  Spaces;
  Day := Num(31);
  Ok := Ok and (Day > 0);
  Spaces;
  Hour := Num(23);
  Colon;
  Minute := Num(59);
  Colon;
  { Python allows leap seconds }
  Second := Num(61);
  Spaces;
  Year := 0;
  { always four digits }
  for M := 1 to 4 do
  begin
    if (P <= Length(S)) and (S[P] in ['0'..'9']) then
      Year := Year * 10 + Ord(S[P]) - 48
    else
      Ok := False;
    Inc(P);
  end;
  Spaces;
  Ok := Ok and SameText(Copy(S, P, 3), 'GMT');
  Inc(P, 3);
  if not Ok then
    raise EPyValueError.Create('time data ' + PythonReprStr(S) +
      ' does not match format ' + PythonReprStr(FMT));
  { nothing may follow }
  if P <= Length(S) then
    raise EPyValueError.Create('unconverted data remains: ' +
      Copy(S, P, MaxInt));
  if Year = 0 then
    raise EPyValueError.Create('year 0 is out of range');
  Result := TimeGm(Year, Month, Day, Hour, Minute, Second);
end;

const
  PEM_HEADER = '-----BEGIN CERTIFICATE-----';
  PEM_FOOTER = '-----END CERTIFICATE-----';

function DerCertToPemCert(const Der: TByteArray): string;
var
  F: string;
  I: Integer;
begin
  F := StandardB64Encode(Der);
  Result := PEM_HEADER + #10;
  I := 1;
  while I <= Length(F) do
  begin
    { lines of 64 letters }
    Result := Result + Copy(F, I, 64) + #10;
    Inc(I, 64);
  end;
  Result := Result + PEM_FOOTER + #10;
end;

function PemCertToDerCert(const Pem: string): TByteArray;
var
  First, Last: Integer;
  S: string;
  B: TByteArray;
begin
  if Copy(Pem, 1, Length(PEM_HEADER)) <> PEM_HEADER then
    raise EPyValueError.Create('Invalid PEM encoding; must start with ' +
      PEM_HEADER);
  First := 1;
  Last := Length(Pem);
  { blanks at the end do not matter }
  while (Last >= First) and (Pem[Last] in [#9..#13, #28..#32]) do
    Dec(Last);
  S := Copy(Pem, First, Last - First + 1);
  if (Length(S) < Length(PEM_FOOTER)) or (Copy(S, Length(S) -
    Length(PEM_FOOTER) + 1, MaxInt) <> PEM_FOOTER) then
    raise EPyValueError.Create('Invalid PEM encoding; must end with ' +
      PEM_FOOTER);
  S := Copy(S, Length(PEM_HEADER) + 1, Length(S) - Length(PEM_HEADER) -
    Length(PEM_FOOTER));
  { only ASCII gets through }
  B := CodecEncodeText(S, 'ascii');
  Result := B64Decode(BytesToRaw(B));
end;

function GetServerCertificate(const Host: string; Port: Integer;
  SslVersion: Int64; const CaCerts: string; const Timeout: Double): string;
var
  Ctx: TSSLContext;
  Sock: TPySocket;
  Tls: TSSLSocket;
  Reqs: Int64;
  Der: TByteArray;
begin
  Reqs := CERT_NONE;
  { check only if there is something to check with }
  if CaCerts <> '' then
    Reqs := CERT_REQUIRED;
  Sock := nil;
  Tls := nil;
  { the name of the host is not checked here }
  Ctx := CreateUnverifiedContext(SslVersion, Reqs, False, PurposeServerAuth,
    '', '', CaCerts, '', '');
  try
    Sock := CreateConnection(Host, Port, Timeout);
    Tls := Ctx.WrapSocket(Sock, False, Host);
    Der := Tls.GetPeerCertDer;
  finally
    Tls.Free;
    Sock.Free;
    Ctx.Free;
  end;
  Result := DerCertToPemCert(Der);
end;

function GetProtocolName(Code: Int64): string;
{ only for messages }
begin
  case Code of
    PROTOCOL_TLS: Result := 'PROTOCOL_TLS';
    PROTOCOL_TLSv1: Result := 'PROTOCOL_TLSv1';
    PROTOCOL_TLSv1_1: Result := 'PROTOCOL_TLSv1_1';
    PROTOCOL_TLSv1_2: Result := 'PROTOCOL_TLSv1_2';
    PROTOCOL_TLS_CLIENT: Result := 'PROTOCOL_TLS_CLIENT';
    PROTOCOL_TLS_SERVER: Result := 'PROTOCOL_TLS_SERVER';
  else
    Result := '<unknown>';
  end;
end;

function GetDefaultVerifyPaths: TDefaultVerifyPaths;
begin
  NeedSsl;
  Result.OpensslCafileEnv := Str(X509_get_default_cert_file_env());
  Result.OpensslCafile := Str(X509_get_default_cert_file());
  Result.OpensslCapathEnv := Str(X509_get_default_cert_dir_env());
  Result.OpensslCapath := Str(X509_get_default_cert_dir());
  { the environment wins over the values of the library }
  if not EnvLookup(Result.OpensslCafileEnv, Result.Cafile) then
    Result.Cafile := Result.OpensslCafile;
  if not EnvLookup(Result.OpensslCapathEnv, Result.Capath) then
    Result.Capath := Result.OpensslCapath;
  { only what is really there }
  Result.HasCafile := FileExists(Result.Cafile) and
    not DirectoryExists(Result.Cafile);
  if not Result.HasCafile then
    Result.Cafile := '';
  Result.HasCapath := (Result.Capath <> '') and
    DirectoryExists(Result.Capath);
  if not Result.HasCapath then
    Result.Capath := '';
end;

{ ---- names and addresses ---- }

function DnsnameMatch(const Dn, Hostname: string): Boolean;
var
  I, Stars, Dot: Integer;
  Rest: string;

  procedure Fail(const Text: string);
  begin
    raise ESSLCertificateError.Create(Text + PythonReprStr(Dn) + '.');
  end;

begin
  if Dn = '' then
    Exit(False);
  Stars := 0;
  for I := 1 to Length(Dn) do
    if Dn[I] = '*' then
      Inc(Stars);
  { no star: a plain comparison }
  if Stars = 0 then
    Exit(LowerCase(Dn) = LowerCase(Hostname));
  if Stars > 1 then
    Fail('too many wildcards in certificate DNS name: ');
  Dot := Pos('.', Dn);
  Rest := '';
  { all behind the first point }
  if Dot > 0 then
    Rest := Copy(Dn, Dot + 1, MaxInt);
  if Pos('*', Rest) > 0 then
    Fail('wildcard can only be present in the leftmost label: ');
  if Dot = 0 then
    Fail('sole wildcard without additional labels are not support: ');
  if Copy(Dn, 1, Dot - 1) <> '*' then
    Fail('partial wildcards in leftmost label are not supported: ');
  { the star stands for exactly one part of the name }
  Dot := Pos('.', Hostname);
  { the wildcard must match something }
  if Dot <= 1 then
    Exit(False);
  Result := LowerCase(Rest) = LowerCase(Copy(Hostname, Dot + 1, MaxInt));
end;

function InetPaton(const Ipname: string): TByteArray;
begin
  { the older form first }
  try
    Result := InetAton(Ipname);
  except
    on E: EPyOSError do
      Result := nil;
  end;
  if Result <> nil then
  begin
    { no short forms, nothing after the address }
    if InetNtoa(Result) <> Ipname then
      raise EPyValueError.Create(PythonReprStr(Ipname) +
        ' is not a quad-dotted IPv4 address.');
    Exit;
  end;
  try
    Result := InetPton(AF_INET6, Ipname);
  except
    on E: EPyOSError do
      raise EPyValueError.Create(PythonReprStr(Ipname) +
        ' is neither an IPv4 nor an IP6 address.');
  end;
end;

function IpaddressMatch(const CertIpaddress: string;
  const HostIp: TByteArray): Boolean;
var
  Ip: TByteArray;
  Last: Integer;
begin
  Last := Length(CertIpaddress);
  while (Last > 0) and (CertIpaddress[Last] in [#9..#13, #28..#32]) do
    Dec(Last);
  Ip := InetPaton(Copy(CertIpaddress, 1, Last));
  { both have the same number of bytes }
  Result := (Length(Ip) = Length(HostIp)) and
    (CompareByte(Ip[0], HostIp[0], Length(Ip)) = 0);
end;

{ ---- random numbers ---- }

procedure RandAdd(const Data: TByteArray; const Entropy: Double);
begin
  NeedSsl;
  RAND_add_(DataOf(Data), Length(Data), Entropy);
end;

function RandBytes(Num: Integer): TByteArray;
var
  Code: QWord;
  E: ESSLError;
begin
  NeedSsl;
  Result := nil;
  if Num < 0 then
    raise EPyValueError.Create('num must be positive');
  SetLength(Result, Num);
  { 1 is the only good answer }
  if RAND_bytes_(DataOf(Result), Num) <> 1 then
  begin
    Code := ERR_get_error();
    E := ESSLError.CreateSsl(Integer(Code and $7FFFFFFF),
      Str(ERR_reason_error_string(CULong(Code))));
    raise E;
  end;
end;

function RandStatus: Boolean;
begin
  NeedSsl;
  Result := RAND_status_() = 1;
end;

{$IFDEF WINDOWS}
{ ---- the Windows certificate stores ---- }

type
  PCertContext = ^TCertContext;
  TCertContext = record
    Encoding: LongWord;
    Data: PByte;
    Size: LongWord;
    Info: Pointer;
    Store: Pointer;
  end;
  PKeyUsage = ^TKeyUsage;
  TKeyUsage = record
    Count: LongWord;
    Ids: ^PAnsiChar;
  end;

const
  CRYPT32 = 'crypt32.dll';
  X509_ASN_ENCODING = 1;
  PKCS_7_ASN_ENCODING = $10000;
  CERT_STORE_PROV_SYSTEM_A = 9;
  CERT_STORE_PROV_COLLECTION = 11;
  CERT_STORE_READONLY_FLAG = $8000;
  CERT_CLOSE_STORE_FORCE_FLAG = 1;
  CERT_PHYSICAL_STORE_ADD_ENABLE_FLAG = 1;
  CERT_FIND_EXT_ONLY_ENHKEY_USAGE_FLAG = 2;
  CERT_FIND_PROP_ONLY_ENHKEY_USAGE_FLAG = 4;
  CRYPT_E_NOT_FOUND = LongWord($80092004);
  { local machine, enterprise, its group policy, current user, its group
    policy, services, users }
  SYSTEM_STORES: array[0..6] of LongWord = ($20000, $90000, $80000, $10000,
    $70000, $50000, $60000);

function CertOpenStore(Provider: PAnsiChar; Encoding: LongWord; Prov: PtrUInt;
  Flags: LongWord; Para: Pointer): Pointer; stdcall; external CRYPT32;
function CertCloseStore(Store: Pointer; Flags: LongWord): LongBool; stdcall;
  external CRYPT32;
function CertAddStoreToCollection(Collection, Store: Pointer; Flags,
  Priority: LongWord): LongBool; stdcall; external CRYPT32;
function CertEnumCertificatesInStore(Store: Pointer; Prev: PCertContext):
  PCertContext; stdcall; external CRYPT32;
function CertFreeCertificateContext(C: PCertContext): LongBool; stdcall;
  external CRYPT32;
function CertEnumCRLsInStore(Store: Pointer; Prev: PCertContext):
  PCertContext; stdcall; external CRYPT32;
function CertGetEnhancedKeyUsage(C: PCertContext; Flags: LongWord;
  Usage: PKeyUsage; Size: PLongWord): LongBool; stdcall; external CRYPT32;

function EncodingName(Encoding: LongWord): string;
begin
  case Encoding of
    X509_ASN_ENCODING: Result := 'x509_asn';
    PKCS_7_ASN_ENCODING: Result := 'pkcs_7_asn';
  else
    Result := IntToStr(LongInt(Encoding));
  end;
end;

{ ssl_collect_certificates }
function OpenStores(const Name: string): Pointer;
var
  I, Added: Integer;
  Store: Pointer;
  Code: Integer;
begin
  if Pos(#0, Name) > 0 then
    raise EPyValueError.Create('embedded null character');
  { a list that takes in the other stores }
  Result := CertOpenStore(PAnsiChar(PtrUInt(CERT_STORE_PROV_COLLECTION)), 0,
    0, 0, nil);
  if Result = nil then
    raise PyWindowsError(GetLastOSError);
  Added := 0;
  Code := 0;
  for I := 0 to High(SYSTEM_STORES) do
  begin
    Store := CertOpenStore(PAnsiChar(PtrUInt(CERT_STORE_PROV_SYSTEM_A)), 0,
      0, CERT_STORE_READONLY_FLAG or SYSTEM_STORES[I], PAnsiChar(Name));
    { one that is missing does no harm }
    if Store = nil then
      Code := GetLastOSError
    else
    begin
      if CertAddStoreToCollection(Result, Store,
        CERT_PHYSICAL_STORE_ADD_ENABLE_FLAG, 0) then
        Inc(Added);
      CertCloseStore(Store, 0);
    end;
  end;
  { not a single one }
  if Added = 0 then
  begin
    CertCloseStore(Result, CERT_CLOSE_STORE_FORCE_FLAG);
    raise PyWindowsError(Code);
  end;
end;

{ parseKeyUsage; False stands for True, any use }
function KeyUsage(C: PCertContext; Flags: LongWord; out Oids: TStringArray):
  Boolean;
var
  Size: LongWord;
  Buf: TByteArray;
  Usage: PKeyUsage;
  I: Integer;
  Code: Integer;
begin
  Oids := nil;
  Size := 0;
  Buf := nil;
  { the first call only asks for the size }
  Result := CertGetEnhancedKeyUsage(C, Flags, nil, @Size);
  if Result then
  begin
    SetLength(Buf, Size);
    Usage := PKeyUsage(DataOf(Buf));
    Result := CertGetEnhancedKeyUsage(C, Flags, Usage, @Size);
  end;
  if not Result then
  begin
    Code := GetLastOSError;
    { no list means any use }
    if LongWord(Code) <> CRYPT_E_NOT_FOUND then
      raise PyWindowsError(Code);
    Exit;
  end;
  for I := 0 to Integer(Usage^.Count) - 1 do
    if Usage^.Ids[I] <> nil then
      AddStr(Oids, Usage^.Ids[I]);
end;

function EnumCertificates(const StoreName: string): TWinCertificates;
var
  Store: Pointer;
  C: PCertContext;
  Item: TWinCertificate;
  I: Integer;
  Seen: Boolean;
begin
  Result := nil;
  Store := OpenStores(StoreName);
  C := nil;
  try
    while True do
    begin
      C := CertEnumCertificatesInStore(Store, C);
      if C = nil then
        Break;
      Item.Data := MemToBytes(C^.Data, C^.Size);
      Item.Encoding := EncodingName(C^.Encoding);
      Item.TrustAll := not KeyUsage(C,
        CERT_FIND_PROP_ONLY_ENHKEY_USAGE_FLAG, Item.Trust) and
        not KeyUsage(C, CERT_FIND_EXT_ONLY_ENHKEY_USAGE_FLAG, Item.Trust);
      { a set: a certificate of several stores comes once }
      Seen := False;
      for I := 0 to High(Result) do
        if (Length(Result[I].Data) = Length(Item.Data)) and
          (CompareByte(Result[I].Data[0], Item.Data[0],
          Length(Item.Data)) = 0) and
          (Result[I].TrustAll = Item.TrustAll) and
          (TupleRepr(Result[I].Trust) = TupleRepr(Item.Trust)) then
          Seen := True;
      if Seen then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Item;
    end;
  finally
    if C <> nil then
      CertFreeCertificateContext(C);
    CertCloseStore(Store, CERT_CLOSE_STORE_FORCE_FLAG);
  end;
end;

function EnumCrls(const StoreName: string): TWinCrls;
var
  Store: Pointer;
  C: PCertContext;
  Item: TWinCrl;
  I: Integer;
  Seen: Boolean;
begin
  Result := nil;
  Store := OpenStores(StoreName);
  C := nil;
  while True do
  begin
    { the same first fields as a certificate context }
    C := CertEnumCRLsInStore(Store, C);
    if C = nil then
      Break;
    Item.Data := MemToBytes(C^.Data, C^.Size);
    Item.Encoding := EncodingName(C^.Encoding);
    Seen := False;
    { only once each }
    for I := 0 to High(Result) do
      if (Length(Result[I].Data) = Length(Item.Data)) and
        (CompareByte(Result[I].Data[0], Item.Data[0],
        Length(Item.Data)) = 0) then
        Seen := True;
    if Seen then
      Continue;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Item;
  end;
  CertCloseStore(Store, CERT_CLOSE_STORE_FORCE_FLAG);
end;
{$ENDIF}

initialization
  InitCriticalSection(LibLock);
  InitCriticalSection(KeylogLock);
  SslUnraisableHook := @DefaultUnraisable;

finalization
  { the library stays: objects may outlive this unit }
  DoneCriticalSection(KeylogLock);
  DoneCriticalSection(LibLock);

end.
