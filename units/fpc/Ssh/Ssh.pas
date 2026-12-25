unit Ssh;

{ Ssh - SSH version 2, client and server, in the shape of paramiko (original
  code, from RFC 4251 to 4254, 4256, 4344, 5647, 5656, 8268, 8308, 8332,
  8731 and the PROTOCOL file of OpenSSH).

  TSshClient connects, checks the key of the host against known_hosts, logs
  in with a key or a password and runs commands. TSshChannel is a session:
  a command, a shell or a subsystem such as SFTP (unit Sftp). TSshServer is
  the base of a server: a class of the program says who may log in and what
  a command does. SshAudit asks a server for its algorithms and names the
  weak ones.

  Algorithms: key exchange over X25519, the NIST curves and Diffie-Hellman
  groups 14, 16 and negotiated ones; Ed25519, ECDSA and RSA (SHA-2) keys;
  AES in GCM and CTR; HMAC-SHA-2, also in the encrypt-then-MAC form; strict
  key exchange (CVE-2023-48795). AllowLegacy adds what old routers and
  switches need: SHA-1, CBC and Triple DES. All cryptography is that of
  OpenSSL (unit Cryptography).

  Differences from paramiko:
  - There is no thread behind a connection. Packets are read while a method
    waits for something, so a transport and its channels belong to one
    thread. Several connections in several threads are fine.
  - A host without a known key is refused (RejectPolicy), as in paramiko; a
    changed or revoked key is refused under every policy.
  - Exec returns the whole output, the errors and the exit status in one
    call; ExecCommand returns the channel.
  - A server serves one channel of a connection after the other.
  - Timeouts are in seconds; -1 waits for ever. One that passes raises
    EPyTimeoutError.

  Not here: agents, forwarding other than OpenDirectTcpip, X11, compression,
  GSSAPI, certificates, chacha20-poly1305, post-quantum key exchange, and
  the configuration file ~/.ssh/config.

  Bytes are strings. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF UNIX}BaseUnix,{$ELSE}Selectors,{$ENDIF}
  SysUtils, PyTypes, PyErrors, SocketX, Cryptography, SshKeys;

const
  SSH_WAIT_FOREVER = -1.0;
  SSH_CLIENT_VERSION = 'SSH-2.0-PascalSsh_1.0';
  { the exit status of a command that a signal ended, or that gave none }
  SSH_NO_STATUS = -1;

type
  { the connection was closed, by the other side or by an error }
  ESshClosed = class(ESshError);
  { AuthenticationException }
  ESshAuthError = class(ESshError)
  public
    { what the server would still take }
    AllowedMethods: string;
  end;
  { BadHostKeyException, and 'not found in known_hosts' }
  EBadHostKey = class(ESshError);
  { the two sides have no algorithm in common }
  EIncompatiblePeer = class(ESshError);

  { what a side offers, best first }
  TSshAlgorithms = record
    Kex, HostKeys, Ciphers, Macs: TStringArray;
  end;

  TSshTransport = class;

  { one direction of an encrypted connection }
  TSshDirection = record
    Cipher, Mac: string;
    Ctx: TCipherContext;
    Gcm, Etm: Boolean;
    Key, Iv: string;
    MacKey: string;
    MacHash: THashName;
    MacSize: Integer;
    Block: Integer;
    Seq: LongWord;
    Bytes: Int64;
  end;

  TSshChannel = class
  private
    FTransport: TSshTransport;
    FLocalId, FRemoteId: LongWord;
    FOpen, FOpenFailed: Boolean;
    FFailure: string;
    FOut, FErr: string;
    FOutPos, FErrPos: SizeInt;        { bytes already taken }
    FLocalWindow, FConsumed: Int64;
    FRemoteWindow: Int64;
    FRemotePacket: LongWord;
    FEofIn, FEofOut, FCloseIn, FCloseOut: Boolean;
    FReplies, FWanted: Integer;       { answers to requests }
    FLastReply: Boolean;
    FHasStatus: Boolean;
    FStatus: Integer;
    FSignal: string;
    FTimeout: Double;
    FKind: string;
    FEnvNames, FEnvValues: TStringArray;
    FTerm: string;
    FColumns, FRows: Integer;
    procedure Data(const Bytes: string; Error: Boolean);
    procedure Took(Count: SizeInt);
    function Take(Count: SizeInt; Error: Boolean): string;
    function DoRecv(Count: SizeInt; Error: Boolean): string;
    procedure DoSend(const Bytes: string; Error: Boolean);
    procedure Request(const Kind, Fields: string; WantReply: Boolean);
  public
    { ---- requests of a client; ESshError if the server refuses ---- }
    procedure GetPty(const Term: string = 'vt100'; Columns: Integer = 80;
      Rows: Integer = 24);
    procedure ResizePty(Columns, Rows: Integer);
    procedure SetEnvironment(const Name, Value: string);
    procedure ExecCommand(const Command: string);
    procedure InvokeShell;
    procedure InvokeSubsystem(const Name: string);
    { ---- data ---- }
    { up to Count bytes, at least one; '' at the end of the output }
    function Recv(Count: SizeInt): string;
    function RecvStderr(Count: SizeInt): string;
    { all until the end }
    function ReadAll: string;
    function ReadAllStderr: string;
    { what is there now, or arrives within Seconds }
    function RecvAvailable(Seconds: Double = 0): string;
    function RecvReady: Boolean;
    function RecvStderrReady: Boolean;
    procedure SendAll(const Bytes: string);
    procedure SendStderr(const Bytes: string);
    { no more input for the other side }
    procedure ShutdownWrite;
    procedure Close;
    { waits for the end of the command; SSH_NO_STATUS if it has no status }
    function RecvExitStatus: Integer;
    function ExitStatusReady: Boolean;
    { of a server }
    procedure SendExitStatus(Status: Integer);
    { the name of the signal that ended the command, or '' }
    property ExitSignal: string read FSignal;
    property Closed: Boolean read FCloseIn;
    { the other side sends no more; there may still be data to take }
    property EofReceived: Boolean read FEofIn;
    { for each wait of this channel }
    property Timeout: Double read FTimeout write FTimeout;
    property Transport: TSshTransport read FTransport;
    { what the client of a server asked for }
    property Term: string read FTerm;
    property Columns: Integer read FColumns;
    property Rows: Integer read FRows;
    function Environment(const Name: string): string;
  end;

  TSshServer = class;

  { a command, shell or subsystem that waits to be served }
  TSshStart = record
    Channel: TSshChannel;
    Kind, Argument: string;
  end;

  { The protocol under client and server (paramiko.Transport) }
  TSshTransport = class
  private
    FSock: TPySocket;
    FServer: TSshServer;
    FOffer: TSshAlgorithms;
    FLegacy: Boolean;
    FIn: string;                      { received and not yet used }
    FInPos: SizeInt;
    FFirst: string;                   { first block, already decrypted }
    FRecv, FSend: TSshDirection;
    FLocalVersion, FRemoteVersion: string;
    FSessionId: string;
    FInKex, FStrict, FFirstKex: Boolean;
    FHeld: TStringArray;              { messages that wait for a key }
    FPeerKexInit: string;
    FPeer: TSshAlgorithms;
    FKexName, FHostKeyName: string;
    FHostKeyBlob: string;
    FHostKeys: array of TSshKey;      { of a server }
    FPeerExtInfo: Boolean;
    FServerSigAlgs: TStringArray;
    FAuthenticated, FClosed: Boolean;
    FUser: string;
    FChannels: array of TSshChannel;
    FNextId: LongWord;
    FStarts: array of TSshStart;
    FTimeout: Double;
    FRekeyBytes: Int64;
    FKexCount: Integer;
    FBannerText: string;
    procedure Fill(Count: SizeInt; Deadline: Int64);
    procedure ReadSome;
    procedure RawSend(const Bytes: string);
    function ReadPacket(Deadline: Int64): string;
    procedure WritePacket(const Payload: string);
    procedure ExchangeVersions(Deadline: Int64);
    function KexInitMessage: string;
    procedure KeyExchange(const Theirs: string; Deadline: Int64);
    function KexReply(Kind: Byte; Deadline: Int64): string;
    procedure Agree(const Mine: string; out Kex, HostKey, CipherOut,
      CipherIn, MacOut, MacIn: string; out SkipNext: Boolean);
    procedure RunKex(const Kex, HostKey, ClientInit, ServerInit: string;
      Deadline: Int64; out Secret, Hash: string; out HashKind: THashName);
    procedure NewDirection(var D: TSshDirection; const Cipher, Mac: string;
      const Secret, Hash: string; HashKind: THashName; ToServer,
      Sending: Boolean);
    function NextMessage(Deadline: Int64): string;
    procedure DispatchChannel(const Msg: string);
    procedure ServerRequest(Channel: TSshChannel; const Kind: string;
      const Fields: string; WantReply: Boolean);
    function FindChannel(Id: LongWord): TSshChannel;
    procedure Fail(const Message: string);
    procedure Start(Deadline: Int64);
    procedure RequestService(const Name: string; Deadline: Int64);
    procedure AuthResult(Deadline: Int64; out Msg: string);
    procedure ServeAuth(Deadline: Int64);
    function OpenChannel(const Kind, Fields: string): TSshChannel;
  public
    { Sock belongs to the transport from now on }
    constructor Create(Sock: TPySocket);
    destructor Destroy; override;
    { versions and keys. After it, RemoteKey is the key of the server, whose
      signature was checked; whether it is the right one is up to the
      caller }
    procedure StartClient(Timeout: Double = 30);
    { a new object }
    function RemoteKey: TSshKey;
    { these raise ESshAuthError }
    procedure AuthNone(const User: string);
    procedure AuthPassword(const User, Password: string);
    procedure AuthPublicKey(const User: string; Key: TSshKey);
    { answers every question that is not to be shown with the password }
    procedure AuthInteractive(const User, Password: string);
    { objects of the transport, which frees them }
    function OpenSession: TSshChannel;
    { a connection from the server to another host }
    function OpenDirectTcpip(const Host: string; Port: Integer):
      TSshChannel;
    { reads and handles one message; False if none came in time }
    function Pump(Timeout: Double): Boolean;
    { new keys now; otherwise after each gigabyte }
    procedure Rekey;
    { a packet that the other side ignores, to keep a connection open }
    procedure SendIgnore;
    procedure Close;
    { what is offered: change it before StartClient }
    property Offer: TSshAlgorithms read FOffer write FOffer;
    { adds SHA-1, CBC and 3DES at the end of the offer }
    procedure AllowLegacy;
    property RemoteVersion: string read FRemoteVersion;
    property LocalVersion: string read FLocalVersion write FLocalVersion;
    property PeerOffer: TSshAlgorithms read FPeer;
    { what was agreed }
    property KexName: string read FKexName;
    property HostKeyAlgorithm: string read FHostKeyName;
    property CipherIn: string read FRecv.Cipher;
    property CipherOut: string read FSend.Cipher;
    property MacIn: string read FRecv.Mac;
    property MacOut: string read FSend.Mac;
    property StrictKex: Boolean read FStrict;
    property KexCount: Integer read FKexCount;
    property RekeyBytes: Int64 read FRekeyBytes write FRekeyBytes;
    property IsAuthenticated: Boolean read FAuthenticated;
    property User: string read FUser;
    { the text a server shows before the login }
    property Banner: string read FBannerText;
    property Closed: Boolean read FClosed;
    { for each wait outside a channel }
    property Timeout: Double read FTimeout write FTimeout;
    property Sock: TPySocket read FSock;
  end;

  { what to do with a host that is not in known_hosts: RejectPolicy,
    WarningPolicy, AutoAddPolicy. hpWarn accepts it and leaves a message in
    Warning; hpAutoAdd also adds the key to HostKeys, and to the file given
    to LoadHostKeys }
  THostKeyPolicy = (hpReject, hpWarn, hpAutoAdd);

  TSshOutput = record
    StdOut, StdErr: string;
    ExitStatus: Integer;
  end;

  { SSHClient }
  TSshClient = class
  private
    FTransport: TSshTransport;
    FSystemKeys, FHostKeys: THostKeys;
    FPolicy: THostKeyPolicy;
    FWarning: string;
    FLegacy: Boolean;
    FConnectTimeout: Double;
    procedure CheckHost(const Host: string; Port: Integer);
    procedure Login(const User, Password: string; Key: TSshKey;
      const KeyFile: string);
    function NeedTransport: TSshTransport;
  public
    constructor Create;
    destructor Destroy; override;
    { ~/.ssh/known_hosts, or another file, which is never written }
    procedure LoadSystemHostKeys(const FileName: string = '');
    procedure LoadHostKeys(const FileName: string);
    { Key stays with the caller. Without key and password the usual files
      ~/.ssh/id_ed25519, id_ecdsa and id_rsa are tried. With a KeyFile the
      password is also that of the file }
    procedure Connect(const Host: string; Port: Integer; const User: string;
      const Password: string = ''; Key: TSshKey = nil;
      const KeyFile: string = '');
    { over a socket that is connected already; it goes to the client }
    procedure ConnectSocket(Sock: TPySocket; const Host: string;
      Port: Integer; const User, Password: string; Key: TSshKey = nil;
      const KeyFile: string = '');
    { runs a command to its end }
    function Exec(const Command: string; const Input: string = '';
      Timeout: Double = SSH_WAIT_FOREVER): TSshOutput;
    { the session of a running command }
    function ExecCommand(const Command: string): TSshChannel;
    { a shell in a terminal, as network devices want it }
    function InvokeShell(const Term: string = 'vt100';
      Columns: Integer = 80; Rows: Integer = 24): TSshChannel;
    procedure Close;
    property Transport: TSshTransport read FTransport;
    property HostKeys: THostKeys read FHostKeys;
    property MissingHostKeyPolicy: THostKeyPolicy read FPolicy
      write FPolicy;
    property Warning: string read FWarning;
    { also the old algorithms, see TSshTransport.AllowLegacy }
    property AllowLegacy: Boolean read FLegacy write FLegacy;
    { for the connection, the keys and the login; 30 at first }
    property ConnectTimeout: Double read FConnectTimeout
      write FConnectTimeout;
  end;

  { Base of a server: override what it should allow. Its methods are called
    from the thread of a connection, so several at once }
  TSshServer = class
  private
    FKeys: array of TSshKey;
    FListener: TPySocket;
    FThread: TThreadID;
    FRunning, FStopping: Boolean;
    FLock: TRTLCriticalSection;
    FSocks: array of TPySocket;
    FThreads: array of TThreadID;
    FLoginSeconds: Double;
    FBannerText: string;
    procedure AcceptLoop;
    procedure ServeOne(Sock: TPySocket);
  public
    constructor Create;
    destructor Destroy; override;
    { a private key; the server frees it }
    procedure AddHostKey(Key: TSshKey);
    { refuse everybody unless overridden }
    function CheckNone(const User: string): Boolean; virtual;
    function CheckPassword(const User, Password: string): Boolean; virtual;
    function CheckPublicKey(const User: string; Key: TSshKey): Boolean;
      virtual;
    { what a client may try, as 'publickey,password' }
    function AllowedMethods(const User: string): string; virtual;
    { these do the work over the channel; the result is the exit status }
    function Exec(Channel: TSshChannel; const Command: string): Integer;
      virtual;
    function Shell(Channel: TSshChannel): Integer; virtual;
    { False if there is no such subsystem }
    function HasSubsystem(const Name: string): Boolean; virtual;
    function Subsystem(Channel: TSshChannel; const Name: string): Integer;
      virtual;
    { an error in a connection; does nothing unless overridden }
    procedure ConnectionError(E: Exception); virtual;
    { serves one connection to its end in this thread }
    procedure Serve(Sock: TPySocket);
    { listens and serves each connection in its own thread; port 0 picks a
      free one. Returns the port }
    function Start(const Host: string; Port: Integer): Integer;
    { ends every connection; also done by Destroy }
    procedure Stop;
    { how long a client may take to log in }
    property LoginSeconds: Double read FLoginSeconds write FLoginSeconds;
    property Banner: string read FBannerText write FBannerText;
  end;

  TSshAuditItem = record
    Kind, Name: string;               { 'kex', 'key', 'cipher', 'mac' }
    Problem: string;                  { '' if nothing is known }
  end;

  { what a server says before the login }
  TSshAuditReport = record
    Version: string;
    Offer: TSshAlgorithms;
    StrictKex: Boolean;
    Items: array of TSshAuditItem;
  end;

{ the algorithms this unit offers }
function DefaultAlgorithms: TSshAlgorithms;
{ what is wrong with an algorithm, or '' }
function AlgorithmProblem(const Name: string): string;
{ the version and the algorithms of a server, without a login }
function SshAudit(const Host: string; Port: Integer = 22;
  Timeout: Double = 10): TSshAuditReport;
function SshAuditText(const Report: TSshAuditReport): string;

implementation

const
  MSG_DISCONNECT = 1;
  MSG_IGNORE = 2;
  MSG_UNIMPLEMENTED = 3;
  MSG_DEBUG = 4;
  MSG_SERVICE_REQUEST = 5;
  MSG_SERVICE_ACCEPT = 6;
  MSG_EXT_INFO = 7;
  MSG_KEXINIT = 20;
  MSG_NEWKEYS = 21;
  MSG_KEX_INIT = 30;                  { KEXDH_INIT, KEX_ECDH_INIT }
  MSG_KEX_REPLY = 31;                 { also KEX_DH_GEX_GROUP }
  MSG_GEX_INIT = 32;
  MSG_GEX_REPLY = 33;
  MSG_GEX_REQUEST = 34;
  MSG_USERAUTH_REQUEST = 50;
  MSG_USERAUTH_FAILURE = 51;
  MSG_USERAUTH_SUCCESS = 52;
  MSG_USERAUTH_BANNER = 53;
  MSG_USERAUTH_PK_OK = 60;            { also INFO_REQUEST }
  MSG_USERAUTH_INFO_RESPONSE = 61;
  MSG_GLOBAL_REQUEST = 80;
  MSG_REQUEST_SUCCESS = 81;
  MSG_REQUEST_FAILURE = 82;
  MSG_CHANNEL_OPEN = 90;
  MSG_CHANNEL_OPEN_CONFIRMATION = 91;
  MSG_CHANNEL_OPEN_FAILURE = 92;
  MSG_CHANNEL_WINDOW_ADJUST = 93;
  MSG_CHANNEL_DATA = 94;
  MSG_CHANNEL_EXTENDED_DATA = 95;
  MSG_CHANNEL_EOF = 96;
  MSG_CHANNEL_CLOSE = 97;
  MSG_CHANNEL_REQUEST = 98;
  MSG_CHANNEL_SUCCESS = 99;
  MSG_CHANNEL_FAILURE = 100;

  MAX_PACKET = 256 * 1024;
  CHANNEL_WINDOW = 2 * 1024 * 1024;
  CHANNEL_PACKET = 32768;
  MAX_CHANNELS = 100;
  MAX_LOGINS = 6;
  REKEY_BYTES = Int64(1) shl 30;
  { packets under one key, far below the 2^32 after which numbers repeat }
  REKEY_PACKETS = LongWord(1) shl 30;

  STRICT_CLIENT = 'kex-strict-c-v00@openssh.com';
  STRICT_SERVER = 'kex-strict-s-v00@openssh.com';

  { RFC 2409 and 3526 }
  PRIME_HEAD = 'ffffffffffffffffc90fdaa22168c234c4c6628b80dc1cd129024e08' +
    '8a67cc74020bbea63b139b22514a08798e3404ddef9519b3cd3a431b302b0a6df25f' +
    '14374fe1356d6d51c245e485b576625e7ec6f44c42e9a637ed6b0bff5cb6f406b7ed' +
    'ee386bfb5a899fa5ae9f24117c4b1fe649286651ece';
  PRIME_1 = PRIME_HEAD + '65381ffffffffffffffff';
  PRIME_MIDDLE = PRIME_HEAD + '45b3dc2007cb8a163bf0598da48361c55d39a69163f' +
    'a8fd24cf5f83655d23dca3ad961c62f356208552bb9ed529077096966d670c354e4a' +
    'bc9804f1746c08ca18217c32905e462e36ce3be39e772c180e86039b2783a2ec07a2' +
    '8fb5c55df06f4c52c9de2bcbf6955817183995497cea956ae515d2261898fa051015' +
    '728e5a8a';
  PRIME_14 = PRIME_MIDDLE + 'acaa68ffffffffffffffff';
  PRIME_16 = PRIME_MIDDLE + 'aac42dad33170d04507a33a85521abdf1cba64ecfb85' +
    '0458dbef0a8aea71575d060c7db3970f85a6e1e4c7abf5ae8cdb0933d71e8c94e04a' +
    '25619dcee3d2261ad2ee6bf12ffa06d98a0864d87602733ec86a64521f2b18177b20' +
    '0cbbe117577a615d6c770988c0bad946e208e24fa074e5ab3143db5bfce0fd108e4b' +
    '82d120a92108011a723c12a787e6d788719a10bdba5b2699c327186af4e23c1a9468' +
    '34b6150bda2583e9ca2ad44ce8dbbbc2db04de8ef92e8efc141fbecaa6287c59474e' +
    '6bc05d99b2964fa090c3a2233ba186515be7ed1f612970cee2d7afb81bdd76217048' +
    '1cd0069127d5b05aa993b4ea988d8fddc186ffb7dc90a6c08f4df435c93406319' +
    '9ffffffffffffffff';

{ ---- Small helpers ---- }

function NowNs: Int64;
begin
  Result := SocketX.MonotonicNs;
end;

function DeadlineIn(Seconds: Double): Int64;
begin
  if (Seconds < 0) or (Seconds > 1e9) then
    Result := High(Int64)
  else
    Result := NowNs + Round(Seconds * 1e9);
end;

function Has(const List: TStringArray; const Name: string): Boolean;
var
  S: string;
begin
  for S in List do
    if S = Name then
      Exit(True);
  Result := False;
end;

function JoinLists(const A, B: TStringArray): TStringArray;
var
  I, N: Integer;
begin
  Result := System.Copy(A, 0, Length(A));
  for I := 0 to High(B) do
    if not Has(Result, B[I]) then
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := B[I];
    end;
end;

{ waits for a socket; False if the time is over }
function WaitSocket(Fd: Integer; Reading, Writing: Boolean; Deadline: Int64;
  out CanRead, CanWrite: Boolean): Boolean;
var
  Left: Int64;
  {$IFDEF UNIX}
  P: TPollFd;
  N: Integer;
  {$ELSE}
  S: TSelectSelector;
  R: TSelectorReadyArray;
  Events: Integer;
  {$ENDIF}
begin
  CanRead := False;
  CanWrite := False;
  repeat
    Left := -1;
    if Deadline <> High(Int64) then
    begin
      { rounded up, so that a wait does not end too early }
      Left := (Deadline - NowNs + 999999) div 1000000;
      if Left < 0 then
        Left := 0
      else if Left > 1000000000 then
        Left := 1000000000;
    end;
    {$IFDEF UNIX}
    P.fd := Fd;
    P.events := 0;
    P.revents := 0;
    if Reading then
      P.events := POLLIN;
    if Writing then
      P.events := P.events or POLLOUT;
    N := FpPoll(@P, 1, Left);
    if N > 0 then
    begin
      CanRead := Reading and
        (P.revents and (POLLIN or POLLHUP or POLLERR) <> 0);
      CanWrite := Writing and
        (P.revents and (POLLOUT or POLLHUP or POLLERR) <> 0);
      if P.revents and POLLNVAL <> 0 then
        raise ESshClosed.Create('the connection is closed');
      Exit(True);
    end;
    if (N < 0) and (FpGetErrno <> ESysEINTR) then
      raise ESshClosed.CreateFmt('poll failed: %d', [FpGetErrno]);
    {$ELSE}
    Events := 0;
    if Reading then
      Events := EVENT_READ;
    if Writing then
      Events := Events or EVENT_WRITE;
    S := TSelectSelector.Create;
    try
      S.RegisterFd(Fd, Events);
      if Left < 0 then
        R := S.SelectNone
      else
        R := S.SelectTimeout(Left / 1000);
      if Length(R) > 0 then
      begin
        CanRead := R[0].Events and EVENT_READ <> 0;
        CanWrite := R[0].Events and EVENT_WRITE <> 0;
        Exit(True);
      end;
    finally
      S.Free;
    end;
    {$ENDIF}
  until (Left = 0) or ((Deadline <> High(Int64)) and (NowNs >= Deadline));
  Result := False;
end;

{ A < B for big-endian numbers }
function LessThan(A, B: string): Boolean;
begin
  while (A <> '') and (A[1] = #0) do
    System.Delete(A, 1, 1);
  while (B <> '') and (B[1] = #0) do
    System.Delete(B, 1, 1);
  if Length(A) <> Length(B) then
    Exit(Length(A) < Length(B));
  Result := A < B;
end;

{ ---- Algorithms ---- }

function DefaultAlgorithms: TSshAlgorithms;
begin
  Result.Kex := TStringArray.Create('curve25519-sha256',
    'curve25519-sha256@libssh.org', 'ecdh-sha2-nistp256',
    'ecdh-sha2-nistp384', 'ecdh-sha2-nistp521',
    'diffie-hellman-group16-sha512', 'diffie-hellman-group-exchange-sha256',
    'diffie-hellman-group14-sha256');
  Result.HostKeys := TStringArray.Create('ssh-ed25519',
    'ecdsa-sha2-nistp256', 'ecdsa-sha2-nistp384', 'ecdsa-sha2-nistp521',
    'rsa-sha2-512', 'rsa-sha2-256');
  Result.Ciphers := TStringArray.Create('aes128-gcm@openssh.com',
    'aes256-gcm@openssh.com', 'aes128-ctr', 'aes192-ctr', 'aes256-ctr');
  Result.Macs := TStringArray.Create('hmac-sha2-256-etm@openssh.com',
    'hmac-sha2-512-etm@openssh.com', 'hmac-sha2-256', 'hmac-sha2-512');
end;

function LegacyAlgorithms: TSshAlgorithms;
begin
  Result.Kex := TStringArray.Create('diffie-hellman-group-exchange-sha1',
    'diffie-hellman-group14-sha1', 'diffie-hellman-group1-sha1');
  Result.HostKeys := TStringArray.Create('ssh-rsa');
  Result.Ciphers := TStringArray.Create('aes128-cbc', 'aes192-cbc',
    'aes256-cbc', '3des-cbc');
  Result.Macs := TStringArray.Create('hmac-sha1');
end;

function AlgorithmProblem(const Name: string): string;
begin
  Result := '';
  if Pos('group1-sha1', Name) > 0 then
    Exit('1024-bit group, broken (Logjam)');
  if Copy(Name, 1, 4) = 'gss-' then
    Exit;
  if (Name = 'ssh-dss') or (Copy(Name, 1, 8) = 'ssh-dss-') then
    Exit('DSA of 1024 bits');
  if (Name = 'ssh-rsa') or (Copy(Name, 1, 13) = 'ssh-rsa-cert-') then
    Exit('signatures with SHA-1');
  if Pos('md5', Name) > 0 then
    Exit('MD5');
  if Pos('sha1', Name) > 0 then
    Exit('SHA-1');
  if (Pos('-cbc', Name) > 0) or (Name = 'rijndael-cbc@lysator.liu.se') then
  begin
    if Pos('aes', Name) = 1 then
      Exit('CBC mode, open to CVE-2008-5161');
    if Name = 'rijndael-cbc@lysator.liu.se' then
      Exit('CBC mode, open to CVE-2008-5161');
    Exit('blocks of 64 bits or an outdated cipher, in CBC mode');
  end;
  if Pos('arcfour', Name) = 1 then
    Exit('RC4');
  if Name = 'none' then
    Exit('no protection');
  if Pos('umac-64', Name) = 1 then
    Exit('a tag of 64 bits');
end;

procedure CipherData(const Name: string; out Alg: TCipherAlgorithm;
  out Mode: TCipherMode; out KeySize, Block: Integer);
begin
  Alg := caAES;
  Block := 16;
  case Name of
    'aes128-gcm@openssh.com', 'aes256-gcm@openssh.com': Mode := cmGCM;
    '3des-cbc':
      begin
        Alg := caTripleDES;
        Mode := cmCBC;
        KeySize := 24;
        Block := 8;
        Exit;
      end;
  else
    if Copy(Name, 8, 3) = 'cbc' then
      Mode := cmCBC
    else
      Mode := cmCTR;
  end;
  KeySize := StrToInt(Copy(Name, 4, 3)) div 8;
end;

procedure MacData(const Name: string; out Hash: THashName; out Size: Integer;
  out Etm: Boolean);
begin
  Etm := Pos('-etm@', Name) > 0;
  if Pos('hmac-sha2-256', Name) = 1 then
    Hash := hnSHA256
  else if Pos('hmac-sha2-512', Name) = 1 then
    Hash := hnSHA512
  else
    Hash := hnSHA1;
  Size := Cryptography.DigestSize(Hash);
end;

{ ---- Transport: bytes and packets ---- }

procedure ClearDirection(var D: TSshDirection);
begin
  D.Cipher := '';
  D.Mac := '';
  D.Ctx := nil;
  D.Gcm := False;
  D.Etm := False;
  D.Key := '';
  D.Iv := '';
  D.MacKey := '';
  D.MacHash := hnSHA256;
  D.MacSize := 0;
  D.Block := 8;
  D.Seq := 0;
  D.Bytes := 0;
end;

constructor TSshTransport.Create(Sock: TPySocket);
begin
  inherited Create;
  FSock := Sock;
  FOffer := DefaultAlgorithms;
  FLocalVersion := SSH_CLIENT_VERSION;
  FInPos := 1;
  FTimeout := SSH_WAIT_FOREVER;
  FRekeyBytes := REKEY_BYTES;
  FFirstKex := True;
  ClearDirection(FRecv);
  ClearDirection(FSend);
  FSock.SetTimeout(0);
  if FSock.Fileno >= 0 then
    try
      FSock.SetSockOpt(IPPROTO_TCP, TCP_NODELAY, 1);
    except
      { a socket of another family }
      on E: EPyOSError do;
    end;
end;

destructor TSshTransport.Destroy;
var
  I: Integer;
begin
  Close;
  for I := 0 to High(FChannels) do
    FChannels[I].Free;
  FRecv.Ctx.Free;
  FSend.Ctx.Free;
  FSock.Free;
  inherited Destroy;
end;

procedure TSshTransport.AllowLegacy;
var
  More: TSshAlgorithms;
begin
  FLegacy := True;
  More := LegacyAlgorithms;
  FOffer.Kex := JoinLists(FOffer.Kex, More.Kex);
  FOffer.HostKeys := JoinLists(FOffer.HostKeys, More.HostKeys);
  FOffer.Ciphers := JoinLists(FOffer.Ciphers, More.Ciphers);
  FOffer.Macs := JoinLists(FOffer.Macs, More.Macs);
end;

procedure TSshTransport.Close;
begin
  if FClosed then
    Exit;
  if FRemoteVersion <> '' then
    try
      WritePacket(Chr(MSG_DISCONNECT) + SshKeys.PutUInt32(11) +
        SshKeys.PutString('closed by the user') + SshKeys.PutString(''));
    except
      { the other side may be gone already }
      on E: Exception do;
    end;
  FClosed := True;
  FSock.Close;
end;

{ ends the connection because of an error }
procedure TSshTransport.Fail(const Message: string);
begin
  Close;
  raise ESshError.Create(Message);
end;

{ takes what the socket has, without waiting }
procedure TSshTransport.ReadSome;
var
  Buf: array[0..32767] of Byte;
  N: SizeInt;
  Old: SizeInt;
begin
  try
    N := FSock.RecvBuf(@Buf[0], SizeOf(Buf));
  except
    on E: EPyBlockingIOError do
      Exit;
    on E: EPyOSError do
    begin
      FClosed := True;
      FSock.Close;
      raise ESshClosed.CreateFmt('the connection was lost: %s', [E.Message]);
    end;
  end;
  if N = 0 then
  begin
    FClosed := True;
    FSock.Close;
    raise ESshClosed.Create('the other side closed the connection');
  end;
  if FInPos > 65536 then
  begin
    System.Delete(FIn, 1, FInPos - 1);
    FInPos := 1;
  end;
  Old := Length(FIn);
  SetLength(FIn, Old + N);
  Move(Buf[0], FIn[Old + 1], N);
end;

{ until Count unused bytes are there }
procedure TSshTransport.Fill(Count: SizeInt; Deadline: Int64);
var
  CanRead, CanWrite: Boolean;
begin
  while Length(FIn) - FInPos + 1 < Count do
  begin
    if FClosed then
      raise ESshClosed.Create('the connection is closed');
    if not WaitSocket(FSock.Fileno, True, False, Deadline, CanRead,
      CanWrite) then
      raise EPyTimeoutError.Create('timed out');
    ReadSome;
  end;
end;

{ Reads on while the other side does not, or two large transfers that meet
  would wait for each other }
procedure TSshTransport.RawSend(const Bytes: string);
var
  Done, N: SizeInt;
  CanRead, CanWrite: Boolean;
begin
  if FClosed then
    raise ESshClosed.Create('the connection is closed');
  Done := 0;
  while Done < Length(Bytes) do
    try
      N := FSock.SendBuf(@Bytes[Done + 1], Length(Bytes) - Done);
      Inc(Done, N);
    except
      on E: EPyBlockingIOError do
      begin
        WaitSocket(FSock.Fileno, True, True, High(Int64), CanRead, CanWrite);
        if CanRead then
          ReadSome;
      end;
      on E: EPyOSError do
      begin
        FClosed := True;
        FSock.Close;
        raise ESshClosed.CreateFmt('the connection was lost: %s',
          [E.Message]);
      end;
    end;
end;

procedure NextGcmIv(var Iv: string);
var
  I: Integer;
begin
  UniqueString(Iv);
  for I := 12 downto 5 do
    if Iv[I] = #255 then
      Iv[I] := #0
    else
    begin
      Iv[I] := Chr(Ord(Iv[I]) + 1);
      Break;
    end;
end;

{ the payload of the next packet. A timeout leaves everything as it was, so
  that the packet can be read later }
function TSshTransport.ReadPacket(Deadline: Int64): string;
var
  Len, Head, Tail: SizeInt;
  Data, Mac: string;

  function Length32(const S: string): SizeInt;
  begin
    Result := SizeInt(Ord(S[1])) shl 24 or SizeInt(Ord(S[2])) shl 16 or
      SizeInt(Ord(S[3])) shl 8 or SizeInt(Ord(S[4]));
  end;

  procedure CheckLength(Multiple: Integer);
  begin
    if (Len < 5) or (Len > MAX_PACKET) or (Multiple mod FRecv.Block <> 0)
      then
      Fail('Invalid packet length');
  end;

  procedure CheckMac(const Text: string);
  begin
    if not Cryptography.BytesEqual(Mac, Cryptography.Hmac(FRecv.MacKey,
      SshKeys.PutUInt32(FRecv.Seq) + Text, FRecv.MacHash)) then
      Fail('Mismatched MAC');
  end;

begin
  Tail := FRecv.MacSize;
  Mac := '';
  if FRecv.Gcm or FRecv.Etm then
  begin
    { the length is not encrypted }
    Fill(4, Deadline);
    Len := Length32(Copy(FIn, FInPos, 4));
    CheckLength(Len);
    Fill(4 + Len + Tail, Deadline);
    Data := Copy(FIn, FInPos, 4 + Len);
    if FRecv.Gcm then
    begin
      try
        Data := Cryptography.AeadDecrypt(aaAESGCM, FRecv.Key, FRecv.Iv,
          Copy(FIn, FInPos + 4, Len + Tail), Copy(Data, 1, 4));
      except
        on E: EInvalidTag do
          Fail('Mismatched MAC');
      end;
      NextGcmIv(FRecv.Iv);
    end
    else
    begin
      Mac := Copy(FIn, FInPos + 4 + Len, Tail);
      CheckMac(Data);
      Data := FRecv.Ctx.Update(Copy(Data, 5, Len));
    end;
    Inc(FInPos, 4 + Len + Tail);
    Head := 4;
  end
  else
  begin
    if FFirst = '' then
    begin
      Fill(FRecv.Block, Deadline);
      FFirst := Copy(FIn, FInPos, FRecv.Block);
      if FRecv.Ctx <> nil then
        FFirst := FRecv.Ctx.Update(FFirst);
      Inc(FInPos, FRecv.Block);
    end;
    Len := Length32(FFirst);
    CheckLength(Len + 4);
    Head := Len + 4 - FRecv.Block;
    Fill(Head + Tail, Deadline);
    Data := Copy(FIn, FInPos, Head);
    if FRecv.Ctx <> nil then
      Data := FRecv.Ctx.Update(Data);
    Data := FFirst + Data;
    FFirst := '';
    if Tail > 0 then
    begin
      Mac := Copy(FIn, FInPos + Head, Tail);
      CheckMac(Data);
    end;
    Inc(FInPos, Head + Tail);
    Data := Copy(Data, 5, Len);
  end;
  if FInPos > Length(FIn) then
  begin
    FIn := '';
    FInPos := 1;
  end;
  {$PUSH}{$R-}{$Q-}
  FRecv.Seq := FRecv.Seq + 1;
  {$POP}
  Inc(FRecv.Bytes, Len + 4);
  { Data: the length of the padding, the payload, the padding }
  if Ord(Data[1]) + 2 > Len then
    Fail('Invalid padding');
  Result := Copy(Data, 2, Len - 1 - Ord(Data[1]));
end;

procedure TSshTransport.WritePacket(const Payload: string);
var
  Pad, Fixed: Integer;
  Body, Head: string;
begin
  Fixed := 5;
  if FSend.Gcm or FSend.Etm then
    Fixed := 1;
  Pad := FSend.Block - (Fixed + Length(Payload)) mod FSend.Block;
  if Pad < 4 then
    Inc(Pad, FSend.Block);
  Body := Chr(Pad) + Payload + Cryptography.RandomBytes(Pad);
  Head := SshKeys.PutUInt32(Length(Body));
  if FSend.Gcm then
  begin
    Body := Head + Cryptography.AeadEncrypt(aaAESGCM, FSend.Key, FSend.Iv,
      Body, Head);
    NextGcmIv(FSend.Iv);
  end
  else if FSend.Ctx = nil then
    Body := Head + Body
  else if FSend.Etm then
  begin
    Body := Head + FSend.Ctx.Update(Body);
    Body := Body + Cryptography.Hmac(FSend.MacKey,
      SshKeys.PutUInt32(FSend.Seq) + Body, FSend.MacHash);
  end
  else
  begin
    Body := Head + Body;
    Head := Cryptography.Hmac(FSend.MacKey, SshKeys.PutUInt32(FSend.Seq) +
      Body, FSend.MacHash);
    Body := FSend.Ctx.Update(Body) + Head;
  end;
  {$PUSH}{$R-}{$Q-}
  FSend.Seq := FSend.Seq + 1;
  {$POP}
  Inc(FSend.Bytes, Length(Body));
  RawSend(Body);
end;

{ Sends a message of the layers above: not while keys are changing }
procedure SendMessage(T: TSshTransport; const Msg: string);
begin
  if T.FInKex then
  begin
    SetLength(T.FHeld, Length(T.FHeld) + 1);
    T.FHeld[High(T.FHeld)] := Msg;
    Exit;
  end;
  T.WritePacket(Msg);
  if T.FAuthenticated and ((T.FSend.Bytes > T.FRekeyBytes) or
    (T.FRecv.Bytes > T.FRekeyBytes) or (T.FSend.Seq > REKEY_PACKETS) or
    (T.FRecv.Seq > REKEY_PACKETS)) then
    T.Rekey;
end;

{ ---- Transport: versions and key exchange ---- }

procedure TSshTransport.ExchangeVersions(Deadline: Int64);
var
  Line: string;
  Count: Integer;

  function ReadLine: string;
  var
    I: SizeInt;
  begin
    I := 0;
    repeat
      Fill(I + 1, Deadline);
      while (FInPos + I <= Length(FIn)) and (FIn[FInPos + I] <> #10) do
        Inc(I);
      if I > 8192 then
        Fail('the other side does not speak SSH');
    until FInPos + I <= Length(FIn);
    Result := Copy(FIn, FInPos, I);
    Inc(FInPos, I + 1);
    if (Result <> '') and (Result[Length(Result)] = #13) then
      SetLength(Result, Length(Result) - 1);
  end;

begin
  RawSend(FLocalVersion + #13#10);
  Count := 0;
  repeat
    Line := ReadLine;
    Inc(Count);
    { a server may say something first }
    if (Count > 100) or ((FServer <> nil) and (Copy(Line, 1, 4) <> 'SSH-'))
      then
      Fail('the other side does not speak SSH');
  until Copy(Line, 1, 4) = 'SSH-';
  if (Copy(Line, 1, 8) <> 'SSH-2.0-') and (Copy(Line, 1, 9) <> 'SSH-1.99-')
    then
    raise EIncompatiblePeer.CreateFmt('Incompatible version (%s instead of' +
      ' 2.0)', [Copy(Line, 5, 3)]);
  FRemoteVersion := Line;
end;

function TSshTransport.KexInitMessage: string;
var
  Kex: TStringArray;
begin
  Kex := FOffer.Kex;
  if FFirstKex then
    if FServer = nil then
      Kex := JoinLists(Kex, TStringArray.Create('ext-info-c', STRICT_CLIENT))
    else
      Kex := JoinLists(Kex, TStringArray.Create(STRICT_SERVER));
  Result := Chr(MSG_KEXINIT) + Cryptography.RandomBytes(16) +
    SshKeys.PutNames(Kex) + SshKeys.PutNames(FOffer.HostKeys) +
    SshKeys.PutNames(FOffer.Ciphers) + SshKeys.PutNames(FOffer.Ciphers) +
    SshKeys.PutNames(FOffer.Macs) + SshKeys.PutNames(FOffer.Macs) +
    SshKeys.PutNames(['none']) + SshKeys.PutNames(['none']) +
    SshKeys.PutNames([]) + SshKeys.PutNames([]) + SshKeys.PutBool(False) +
    SshKeys.PutUInt32(0);
end;

{ the algorithms of both sides: the first of the client that the server has }
procedure TSshTransport.Agree(const Mine: string; out Kex, HostKey,
  CipherOut, CipherIn, MacOut, MacIn: string; out SkipNext: Boolean);
type
  TLists = array[0..7] of TStringArray;

  function Lists(const Msg: string; out Follows: Boolean): TLists;
  var
    R: TSshReader;
    I: Integer;
  begin
    R := SshKeys.NewSshReader(Msg);
    R.ReadBytes(17);
    for I := 0 to 7 do
      Result[I] := R.ReadNames;
    R.ReadNames;
    R.ReadNames;
    Follows := R.ReadBool;
  end;

  { '' if there is none }
  function Common(const ClientSide, ServerSide: TStringArray): string;
  var
    S: string;
  begin
    for S in ClientSide do
      if Has(ServerSide, S) and (S <> 'ext-info-c') and
        (S <> 'ext-info-s') and (Pos('kex-strict-', S) <> 1) then
        Exit(S);
    Result := '';
  end;

  function CommonOf(I: Integer; const What: string; const A, B: TLists):
    string;
  begin
    Result := Common(A[I], B[I]);
    if Result <> '' then
      Exit;
    Close;
    if FServer = nil then
      raise EIncompatiblePeer.CreateFmt('Incompatible ssh peer (no' +
        ' acceptable %s); the server has: %s',
        [What, string.Join(', ', B[I])])
    else
      raise EIncompatiblePeer.CreateFmt('Incompatible ssh peer (no' +
        ' acceptable %s); the client has: %s',
        [What, string.Join(', ', A[I])]);
  end;

var
  C, S: TLists;
  Follows, Dummy: Boolean;
  First: Integer;
begin
  if FServer = nil then
  begin
    C := Lists(Mine, Dummy);
    S := Lists(FPeerKexInit, Follows);
    First := 0;
  end
  else
  begin
    C := Lists(FPeerKexInit, Follows);
    S := Lists(Mine, Dummy);
    First := 1;
  end;
  Kex := CommonOf(0, 'kex algorithm', C, S);
  HostKey := CommonOf(1, 'host key', C, S);
  { lists 2 and 4 are from client to server, 3 and 5 the other way }
  if First = 0 then
  begin
    CipherOut := CommonOf(2, 'ciphers', C, S);
    CipherIn := CommonOf(3, 'ciphers', C, S);
  end
  else
  begin
    CipherOut := CommonOf(3, 'ciphers', C, S);
    CipherIn := CommonOf(2, 'ciphers', C, S);
  end;
  MacOut := '';
  MacIn := '';
  if Pos('gcm', CipherOut) = 0 then
    MacOut := CommonOf(4 + First, 'macs', C, S);
  if Pos('gcm', CipherIn) = 0 then
    MacIn := CommonOf(5 - First, 'macs', C, S);
  { the other side may have sent the first message of an algorithm that it
    guessed; if it guessed wrong, that message is to be ignored }
  SkipNext := Follows and ((Length(C[0]) = 0) or (Length(S[0]) = 0) or
    (C[0][0] <> S[0][0]) or (C[1][0] <> S[1][0]));
end;

{ the next message, which must be of this kind }
function TSshTransport.KexReply(Kind: Byte; Deadline: Int64): string;
var
  R: TSshReader;
begin
  repeat
    Result := ReadPacket(Deadline);
    if Result = '' then
      Fail('an empty message');
    if Ord(Result[1]) = Kind then
      Exit;
    case Ord(Result[1]) of
      MSG_DISCONNECT:
        begin
          R := SshKeys.NewSshReader(Result);
          R.ReadBytes(5);
          Close;
          raise ESshClosed.CreateFmt('disconnected: %s', [R.ReadString]);
        end;
      MSG_IGNORE, MSG_UNIMPLEMENTED, MSG_DEBUG:
        { with strict key exchange nothing may come in between }
        if FStrict and FFirstKex then
          Fail('a message that does not belong into the key exchange');
    else
      Fail(Format('message %d instead of %d in the key exchange',
        [Ord(Result[1]), Kind]));
    end;
  until False;
end;

{ Runs one key exchange. Hash is H of RFC 4253, Secret the shared secret as
  an mpint; the host key and its signature are checked here }
procedure TSshTransport.RunKex(const Kex, HostKey, ClientInit,
  ServerInit: string; Deadline: Int64; out Secret, Hash: string;
  out HashKind: THashName);
var
  R: TSshReader;
  Opening, Middle, Mine, Theirs, P, G, X, KeyBlob, Signature, Msg: string;
  Size, Minimum, Maximum: LongWord;
  InitKind, ReplyKind: Byte;
  Own: TPrivateKey;
  OwnPublic, Peer: TPublicKey;
  Key, Signer: TSshKey;
  I: Integer;
  Elliptic: Boolean;

  { of the number of the other side; mine must be secret and random }
  function Shared: string;
  var
    Raw: string;
  begin
    if Elliptic then
    begin
      try
        if Own.Kind = kkX25519 then
          Peer := Cryptography.X25519PublicKey(Theirs)
        else
          Peer := Cryptography.EcPublicKey(Own.Curve, Theirs);
        try
          Raw := Own.Exchange(Peer);
        finally
          Peer.Free;
        end;
      except
        on E: EPyValueError do
          Fail('the other side sent an invalid key');
      end;
    end
    else
    begin
      { 1 < Theirs < P - 1 }
      if not LessThan(#1, Theirs) or
        not LessThan(Theirs, Copy(P, 1, Length(P) - 1) +
        Chr(Ord(P[Length(P)]) and $FE)) then
        Fail('the other side sent an invalid key');
      Raw := Cryptography.ModExp(Theirs, X, P);
      if not LessThan(#1, Raw) then
        Fail('the other side sent an invalid key');
    end;
    Result := SshKeys.PutMpint(Raw);
  end;

  function Encoded(const Number: string): string;
  begin
    if Elliptic then
      Result := SshKeys.PutString(Number)
    else
      Result := SshKeys.PutMpint(Number);
  end;

  function ReadNumber(var From: TSshReader): string;
  begin
    if Elliptic then
      Result := From.ReadString
    else
      Result := From.ReadMpint;
  end;

begin
  HashKind := hnSHA256;
  if Pos('sha1', Kex) > 0 then
    HashKind := hnSHA1
  else if (Pos('nistp384', Kex) > 0) then
    HashKind := hnSHA384
  else if (Pos('sha512', Kex) > 0) or (Pos('nistp521', Kex) > 0) then
    HashKind := hnSHA512;
  InitKind := MSG_KEX_INIT;
  ReplyKind := MSG_KEX_REPLY;
  Middle := '';
  P := '';
  G := #2;
  X := '';
  Own := nil;
  Peer := nil;
  Elliptic := (Pos('curve25519', Kex) = 1) or (Pos('ecdh-', Kex) = 1);
  try
    if Pos('curve25519', Kex) = 1 then
      Own := Cryptography.GenerateX25519Key
    else if Kex = 'ecdh-sha2-nistp256' then
      Own := Cryptography.GenerateEcKey(cvP256)
    else if Kex = 'ecdh-sha2-nistp384' then
      Own := Cryptography.GenerateEcKey(cvP384)
    else if Kex = 'ecdh-sha2-nistp521' then
      Own := Cryptography.GenerateEcKey(cvP521)
    else if Kex = 'diffie-hellman-group1-sha1' then
      P := Cryptography.FromHex(PRIME_1)
    else if Pos('diffie-hellman-group14', Kex) = 1 then
      P := Cryptography.FromHex(PRIME_14)
    else if Pos('diffie-hellman-group16', Kex) = 1 then
      P := Cryptography.FromHex(PRIME_16)
    else
    begin
      { a group that the server picks, RFC 4419 }
      InitKind := MSG_GEX_INIT;
      ReplyKind := MSG_GEX_REPLY;
      if FServer = nil then
      begin
        Minimum := 2048;
        if FLegacy then
          Minimum := 1024;
        Size := 3072;
        Maximum := 8192;
        WritePacket(Chr(MSG_GEX_REQUEST) + SshKeys.PutUInt32(Minimum) +
          SshKeys.PutUInt32(Size) + SshKeys.PutUInt32(Maximum));
        R := SshKeys.NewSshReader(KexReply(MSG_KEX_REPLY, Deadline));
        R.ReadByte;
        P := R.ReadMpint;
        G := R.ReadMpint;
        if (Length(P) * 8 < Minimum) or (Length(P) * 8 > Maximum) or
          not Odd(Ord(P[Length(P)])) or not LessThan(#1, G) or
          not LessThan(G, P) then
          Fail('the server picked an unsuitable group');
      end
      else
      begin
        R := SshKeys.NewSshReader(KexReply(MSG_GEX_REQUEST, Deadline));
        R.ReadByte;
        Minimum := R.ReadUInt32;
        Size := R.ReadUInt32;
        Maximum := R.ReadUInt32;
        if (Minimum > 4096) or (Maximum < 2048) or (Minimum > Maximum) then
          Fail('no group of the size the client wants');
        if (Minimum > 2048) or ((Size > 2048) and (Maximum >= 4096)) then
          P := Cryptography.FromHex(PRIME_16)
        else
          P := Cryptography.FromHex(PRIME_14);
        WritePacket(Chr(MSG_KEX_REPLY) + SshKeys.PutMpint(P) +
          SshKeys.PutMpint(G));
      end;
      Middle := SshKeys.PutUInt32(Minimum) + SshKeys.PutUInt32(Size) +
        SshKeys.PutUInt32(Maximum) + SshKeys.PutMpint(P) +
        SshKeys.PutMpint(G);
    end;
    if Own <> nil then
    begin
      OwnPublic := Own.PublicKey;
      Mine := OwnPublic.RawBytes;
      OwnPublic.Free;
    end
    else
    begin
      { 512 bits are twice the strength of every hash used here }
      X := Cryptography.RandomBytes(64);
      Mine := Cryptography.ModExp(G, X, P);
    end;

    if FServer = nil then
    begin
      Opening := SshKeys.PutString(FLocalVersion) +
        SshKeys.PutString(FRemoteVersion) + SshKeys.PutString(ClientInit) +
        SshKeys.PutString(ServerInit);
      WritePacket(Chr(InitKind) + Encoded(Mine));
      Msg := KexReply(ReplyKind, Deadline);
      R := SshKeys.NewSshReader(Msg);
      R.ReadByte;
      KeyBlob := R.ReadString;
      Theirs := ReadNumber(R);
      Signature := R.ReadString;
      Secret := Shared;
      Hash := Cryptography.Digest(Opening + SshKeys.PutString(KeyBlob) +
        Middle + Encoded(Mine) + Encoded(Theirs) + Secret, HashKind);
      Key := SshKeys.KeyFromBlob(KeyBlob);
      try
        if not Has(Key.Algorithms, HostKey) or
          not Key.Verify(Hash, Signature, HostKey) then
          Fail('Signature verification (' + HostKey + ') failed.');
        if (Key.KeyType = 'ssh-rsa') and (Key.Bits < 2048) and
          not FLegacy then
          Fail(Format('the RSA key of the server has only %d bits',
            [Key.Bits]));
      finally
        Key.Free;
      end;
      if (FHostKeyBlob <> '') and (FHostKeyBlob <> KeyBlob) then
        Fail('the server changed its key during the connection');
      FHostKeyBlob := KeyBlob;
    end
    else
    begin
      Opening := SshKeys.PutString(FRemoteVersion) +
        SshKeys.PutString(FLocalVersion) + SshKeys.PutString(ClientInit) +
        SshKeys.PutString(ServerInit);
      Msg := KexReply(InitKind, Deadline);
      R := SshKeys.NewSshReader(Msg);
      R.ReadByte;
      Theirs := ReadNumber(R);
      Secret := Shared;
      Signer := nil;
      for I := 0 to High(FHostKeys) do
        if Has(FHostKeys[I].Algorithms, HostKey) then
          Signer := FHostKeys[I];
      if Signer = nil then
        Fail('no host key for ' + HostKey);
      KeyBlob := Signer.Blob;
      Hash := Cryptography.Digest(Opening + SshKeys.PutString(KeyBlob) +
        Middle + Encoded(Theirs) + Encoded(Mine) + Secret, HashKind);
      WritePacket(Chr(ReplyKind) + SshKeys.PutString(KeyBlob) +
        Encoded(Mine) + SshKeys.PutString(Signer.Sign(Hash, HostKey)));
    end;
  finally
    Own.Free;
  end;
end;

{ takes the keys of RFC 4253, 7.2, into use for one direction }
procedure TSshTransport.NewDirection(var D: TSshDirection; const Cipher,
  Mac: string; const Secret, Hash: string; HashKind: THashName; ToServer,
  Sending: Boolean);
var
  Alg: TCipherAlgorithm;
  Mode: TCipherMode;
  KeySize: Integer;
  C: TCipher;

  function Derive(Letter: Char; Size: Integer): string;
  begin
    Result := Cryptography.Digest(Secret + Hash + Letter + FSessionId,
      HashKind);
    while Length(Result) < Size do
      Result := Result + Cryptography.Digest(Secret + Hash + Result,
        HashKind);
    SetLength(Result, Size);
  end;

  function Letter(ForServer, ForClient: Char): Char;
  begin
    if ToServer then
      Result := ForServer
    else
      Result := ForClient;
  end;

begin
  D.Ctx.Free;
  D.Ctx := nil;
  D.Cipher := Cipher;
  D.Mac := Mac;
  D.Etm := False;
  D.Bytes := 0;
  CipherData(Cipher, Alg, Mode, KeySize, D.Block);
  D.Gcm := Mode = cmGCM;
  D.Key := Derive(Letter('C', 'D'), KeySize);
  if D.Gcm then
  begin
    D.Iv := Derive(Letter('A', 'B'), 12);
    D.MacSize := 16;
    D.MacKey := '';
    Exit;
  end;
  D.Iv := Derive(Letter('A', 'B'), D.Block);
  C := TCipher.Create(Alg, D.Key, Mode, D.Iv);
  try
    if Sending then
      D.Ctx := C.Encryptor
    else
      D.Ctx := C.Decryptor;
  finally
    C.Free;
  end;
  MacData(Mac, D.MacHash, D.MacSize, D.Etm);
  D.MacKey := Derive(Letter('E', 'F'), D.MacSize);
end;

{ Theirs: their KEXINIT if it came already, or '' }
procedure TSshTransport.KeyExchange(const Theirs: string; Deadline: Int64);
var
  Mine, Kex, HostKey, COut, CIn, MOut, MIn, Secret, Hash, Msg: string;
  HashKind: THashName;
  Skip: Boolean;
  R: TSshReader;
  Held: TStringArray;
  I: Integer;
begin
  FInKex := True;
  Mine := KexInitMessage;
  WritePacket(Mine);
  FPeerKexInit := Theirs;
  while FPeerKexInit = '' do
    if FFirstKex then
    begin
      FPeerKexInit := KexReply(MSG_KEXINIT, Deadline);
    end
    else
    begin
      { what was under way before the other side saw our message }
      Msg := ReadPacket(Deadline);
      if Msg = '' then
        Fail('an empty message');
      if Ord(Msg[1]) = MSG_KEXINIT then
        FPeerKexInit := Msg
      else if Ord(Msg[1]) = MSG_DISCONNECT then
      begin
        Close;
        raise ESshClosed.Create('the other side disconnected');
      end
      else if Ord(Msg[1]) >= MSG_GLOBAL_REQUEST then
        DispatchChannel(Msg);
    end;
  R := SshKeys.NewSshReader(FPeerKexInit);
  R.ReadBytes(17);
  FPeer.Kex := R.ReadNames;
  FPeer.HostKeys := R.ReadNames;
  FPeer.Ciphers := R.ReadNames;
  R.ReadNames;
  FPeer.Macs := R.ReadNames;
  if FFirstKex then
  begin
    if FServer = nil then
      FStrict := Has(FPeer.Kex, STRICT_SERVER)
    else
    begin
      FStrict := Has(FPeer.Kex, STRICT_CLIENT);
      FPeerExtInfo := Has(FPeer.Kex, 'ext-info-c');
    end;
    { their KEXINIT must have been their very first packet }
    if FStrict and (FRecv.Seq <> 1) then
      Fail('a message before the key exchange');
  end;
  Agree(Mine, Kex, HostKey, COut, CIn, MOut, MIn, Skip);
  if Skip then
    ReadPacket(Deadline);
  if FServer = nil then
    RunKex(Kex, HostKey, Mine, FPeerKexInit, Deadline, Secret, Hash,
      HashKind)
  else
    RunKex(Kex, HostKey, FPeerKexInit, Mine, Deadline, Secret, Hash,
      HashKind);
  if FSessionId = '' then
    FSessionId := Hash;
  FKexName := Kex;
  FHostKeyName := HostKey;

  WritePacket(Chr(MSG_NEWKEYS));
  NewDirection(FSend, COut, MOut, Secret, Hash, HashKind, FServer = nil,
    True);
  if FStrict then
    FSend.Seq := 0;
  KexReply(MSG_NEWKEYS, Deadline);
  NewDirection(FRecv, CIn, MIn, Secret, Hash, HashKind, FServer <> nil,
    False);
  if FStrict then
    FRecv.Seq := 0;
  if FFirstKex and FPeerExtInfo then
    WritePacket(Chr(MSG_EXT_INFO) + SshKeys.PutUInt32(1) +
      SshKeys.PutString('server-sig-algs') + SshKeys.PutNames(
      ['ssh-ed25519', 'ecdsa-sha2-nistp256', 'ecdsa-sha2-nistp384',
      'ecdsa-sha2-nistp521', 'rsa-sha2-512', 'rsa-sha2-256']));
  FFirstKex := False;
  FInKex := False;
  Inc(FKexCount);
  Held := FHeld;
  FHeld := nil;
  for I := 0 to High(Held) do
    SendMessage(Self, Held[I]);
end;

procedure TSshTransport.Rekey;
begin
  if FInKex then
    Exit;
  KeyExchange('', High(Int64));
end;

procedure TSshTransport.SendIgnore;
begin
  SendMessage(Self, Chr(MSG_IGNORE) + SshKeys.PutString(''));
end;

procedure TSshTransport.Start(Deadline: Int64);
begin
  try
    ExchangeVersions(Deadline);
    KeyExchange('', Deadline);
  except
    Close;
    raise;
  end;
end;

procedure TSshTransport.StartClient(Timeout: Double);
begin
  Start(DeadlineIn(Timeout));
end;

function TSshTransport.RemoteKey: TSshKey;
begin
  if FHostKeyBlob = '' then
    raise ESshError.Create('No existing session');
  Result := SshKeys.KeyFromBlob(FHostKeyBlob);
end;

{ ---- Transport: messages ---- }

{ the next message for the layers above }
function TSshTransport.NextMessage(Deadline: Int64): string;
var
  R: TSshReader;
  I, Count: LongWord;
  Name: string;
  Seq: LongWord;
begin
  repeat
    Seq := FRecv.Seq;
    Result := ReadPacket(Deadline);
    if Result = '' then
      Fail('an empty message');
    R := SshKeys.NewSshReader(Result);
    case R.ReadByte of
      MSG_DISCONNECT:
        begin
          R.ReadUInt32;
          Name := R.ReadString;
          Close;
          raise ESshClosed.CreateFmt('disconnected: %s', [Name]);
        end;
      MSG_IGNORE, MSG_UNIMPLEMENTED, MSG_DEBUG: ;
      MSG_EXT_INFO:
        begin
          Count := R.ReadUInt32;
          I := 0;
          while I < Count do
          begin
            Name := R.ReadString;
            if Name = 'server-sig-algs' then
              FServerSigAlgs := R.ReadNames
            else
              R.ReadString;
            Inc(I);
          end;
        end;
      MSG_KEXINIT: KeyExchange(Result, High(Int64));
      MSG_SERVICE_REQUEST, MSG_SERVICE_ACCEPT, 50..79: Exit;
      80..127:
        begin
          if not FAuthenticated then
            Fail('a message before the login');
          Exit;
        end;
    else
      WritePacket(Chr(MSG_UNIMPLEMENTED) + SshKeys.PutUInt32(Seq));
    end;
  until False;
end;

function TSshTransport.Pump(Timeout: Double): Boolean;
var
  Msg: string;
begin
  try
    Msg := NextMessage(DeadlineIn(Timeout));
  except
    on E: EPyTimeoutError do
      Exit(False);
  end;
  if Ord(Msg[1]) >= MSG_GLOBAL_REQUEST then
    DispatchChannel(Msg);
  Result := True;
end;

{ ---- Transport: login ---- }

procedure TSshTransport.RequestService(const Name: string; Deadline: Int64);
var
  Msg: string;
begin
  WritePacket(Chr(MSG_SERVICE_REQUEST) + SshKeys.PutString(Name));
  Msg := NextMessage(Deadline);
  if Ord(Msg[1]) <> MSG_SERVICE_ACCEPT then
    Fail('the server does not offer ' + Name);
end;

{ the answer to a login; other kinds of messages of the method go back in
  Msg, else it is '' }
procedure TSshTransport.AuthResult(Deadline: Int64; out Msg: string);
var
  R: TSshReader;
  Methods: string;
  Partial: Boolean;
  Error: ESshAuthError;
begin
  repeat
    Msg := NextMessage(Deadline);
    R := SshKeys.NewSshReader(Msg);
    case R.ReadByte of
      MSG_USERAUTH_BANNER: FBannerText := FBannerText + R.ReadString;
      MSG_USERAUTH_SUCCESS:
        begin
          FAuthenticated := True;
          Msg := '';
          Exit;
        end;
      MSG_USERAUTH_FAILURE:
        begin
          Methods := R.ReadString;
          Partial := R.ReadBool;
          if Partial then
            Error := ESshAuthError.Create('Partial authentication: the' +
              ' server also wants one of ' + Methods)
          else
            Error := ESshAuthError.Create('Authentication failed.');
          Error.AllowedMethods := Methods;
          raise Error;
        end;
    else
      Exit;
    end;
  until False;
end;

procedure NeedService(T: TSshTransport);
begin
  if T.FHostKeyBlob = '' then
    raise ESshError.Create('No existing session');
  { asked for once }
  if T.FUser = '' then
    T.RequestService('ssh-userauth', DeadlineIn(T.FTimeout));
end;

function AuthRequest(const User, Method: string): string;
begin
  Result := Chr(MSG_USERAUTH_REQUEST) + SshKeys.PutString(User) +
    SshKeys.PutString('ssh-connection') + SshKeys.PutString(Method);
end;

procedure TSshTransport.AuthNone(const User: string);
var
  Msg: string;
begin
  NeedService(Self);
  FUser := User;
  WritePacket(AuthRequest(User, 'none'));
  AuthResult(DeadlineIn(FTimeout), Msg);
end;

procedure TSshTransport.AuthPassword(const User, Password: string);
var
  Msg: string;
begin
  NeedService(Self);
  FUser := User;
  WritePacket(AuthRequest(User, 'password') + SshKeys.PutBool(False) +
    SshKeys.PutString(Password));
  AuthResult(DeadlineIn(FTimeout), Msg);
  if Msg <> '' then
    raise ESshAuthError.Create('the server wants a new password');
end;

procedure TSshTransport.AuthPublicKey(const User: string; Key: TSshKey);
var
  Msg, Algorithm, Name: string;
begin
  if not Key.CanSign then
    raise ESshAuthError.Create('a login needs the private key');
  NeedService(Self);
  FUser := User;
  Algorithm := '';
  for Name in Key.Algorithms do
    if (Name <> 'ssh-rsa') and ((Length(FServerSigAlgs) = 0) or
      Has(FServerSigAlgs, Name)) then
    begin
      Algorithm := Name;
      Break;
    end;
  { servers from before RFC 8308 say nothing and know only ssh-rsa }
  if FLegacy and (Key.KeyType = 'ssh-rsa') and
    ((Algorithm = '') or (Length(FServerSigAlgs) = 0)) then
    Algorithm := 'ssh-rsa';
  if Algorithm = '' then
    raise ESshAuthError.CreateFmt('the server takes no signatures of %s',
      [Key.KeyType]);
  Msg := AuthRequest(User, 'publickey') + SshKeys.PutBool(True) +
    SshKeys.PutString(Algorithm) + SshKeys.PutString(Key.Blob);
  WritePacket(Msg + SshKeys.PutString(Key.Sign(
    SshKeys.PutString(FSessionId) + Msg, Algorithm)));
  AuthResult(DeadlineIn(FTimeout), Msg);
  if Msg <> '' then
    raise ESshAuthError.Create('Authentication failed.');
end;

procedure TSshTransport.AuthInteractive(const User, Password: string);
var
  Msg, Answers: string;
  R: TSshReader;
  I, Count: LongWord;
begin
  NeedService(Self);
  FUser := User;
  WritePacket(AuthRequest(User, 'keyboard-interactive') +
    SshKeys.PutString('') + SshKeys.PutString(''));
  repeat
    AuthResult(DeadlineIn(FTimeout), Msg);
    if Msg = '' then
      Exit;
    R := SshKeys.NewSshReader(Msg);
    if R.ReadByte <> MSG_USERAUTH_PK_OK then
      raise ESshAuthError.Create('Authentication failed.');
    R.ReadString;
    R.ReadString;
    R.ReadString;
    Count := R.ReadUInt32;
    if Count > 32 then
      Fail('too many questions');
    Answers := '';
    I := 0;
    while I < Count do
    begin
      R.ReadString;
      if R.ReadBool then
        Answers := Answers + SshKeys.PutString('')
      else
        Answers := Answers + SshKeys.PutString(Password);
      Inc(I);
    end;
    WritePacket(Chr(MSG_USERAUTH_INFO_RESPONSE) + SshKeys.PutUInt32(Count) +
      Answers);
  until False;
end;

{ ---- Transport: channels ---- }

function TSshTransport.FindChannel(Id: LongWord): TSshChannel;
var
  I: Integer;
begin
  for I := 0 to High(FChannels) do
    if FChannels[I].FLocalId = Id then
      Exit(FChannels[I]);
  Result := nil;
  Fail(Format('a message for channel %d, which does not exist', [Id]));
end;

function NewChannel(T: TSshTransport): TSshChannel;
begin
  Result := TSshChannel.Create;
  Result.FTransport := T;
  Result.FLocalId := T.FNextId;
  Inc(T.FNextId);
  Result.FLocalWindow := CHANNEL_WINDOW;
  Result.FTimeout := SSH_WAIT_FOREVER;
  Result.FStatus := SSH_NO_STATUS;
  SetLength(T.FChannels, Length(T.FChannels) + 1);
  T.FChannels[High(T.FChannels)] := Result;
end;

function TSshTransport.OpenChannel(const Kind, Fields: string): TSshChannel;
var
  Deadline: Int64;
begin
  if not FAuthenticated then
    raise ESshError.Create('SSH session not active');
  Result := NewChannel(Self);
  SendMessage(Self, Chr(MSG_CHANNEL_OPEN) + SshKeys.PutString(Kind) +
    SshKeys.PutUInt32(Result.FLocalId) + SshKeys.PutUInt32(CHANNEL_WINDOW) +
    SshKeys.PutUInt32(CHANNEL_PACKET) + Fields);
  Deadline := DeadlineIn(FTimeout);
  { a wait below zero would never end, so look at the clock first }
  while not (Result.FOpen or Result.FOpenFailed) do
    if Deadline = High(Int64) then
      Pump(SSH_WAIT_FOREVER)
    else if (NowNs >= Deadline) or
      not Pump((Deadline - NowNs) / 1e9) then
      raise ESshError.Create('Timeout opening channel.');
  if Result.FOpenFailed then
    raise ESshError.CreateFmt('the channel was refused: %s',
      [Result.FFailure]);
end;

function TSshTransport.OpenSession: TSshChannel;
begin
  Result := OpenChannel('session', '');
end;

function TSshTransport.OpenDirectTcpip(const Host: string; Port: Integer):
  TSshChannel;
begin
  Result := OpenChannel('direct-tcpip', SshKeys.PutString(Host) +
    SshKeys.PutUInt32(Port) + SshKeys.PutString('127.0.0.1') +
    SshKeys.PutUInt32(0));
end;

procedure TSshTransport.DispatchChannel(const Msg: string);
var
  R: TSshReader;
  Kind: Byte;
  C: TSshChannel;
  Name, Text: string;
  Sender, Window, Size, Code: LongWord;
  Reply: Boolean;
begin
  R := SshKeys.NewSshReader(Msg);
  Kind := R.ReadByte;
  case Kind of
    MSG_GLOBAL_REQUEST:
      begin
        R.ReadString;
        if R.ReadBool then
          SendMessage(Self, Chr(MSG_REQUEST_FAILURE));
        Exit;
      end;
    MSG_REQUEST_SUCCESS, MSG_REQUEST_FAILURE: Exit;
    MSG_CHANNEL_OPEN:
      begin
        Name := R.ReadString;
        Sender := R.ReadUInt32;
        Window := R.ReadUInt32;
        Size := R.ReadUInt32;
        if (FServer = nil) or (Name <> 'session') or
          (Length(FChannels) >= MAX_CHANNELS) or (Size < 1) then
        begin
          SendMessage(Self, Chr(MSG_CHANNEL_OPEN_FAILURE) +
            SshKeys.PutUInt32(Sender) + SshKeys.PutUInt32(1) +
            SshKeys.PutString('not allowed') + SshKeys.PutString(''));
          Exit;
        end;
        C := NewChannel(Self);
        C.FRemoteId := Sender;
        C.FRemoteWindow := Window;
        C.FRemotePacket := Size;
        C.FOpen := True;
        SendMessage(Self, Chr(MSG_CHANNEL_OPEN_CONFIRMATION) +
          SshKeys.PutUInt32(Sender) + SshKeys.PutUInt32(C.FLocalId) +
          SshKeys.PutUInt32(CHANNEL_WINDOW) +
          SshKeys.PutUInt32(CHANNEL_PACKET));
        Exit;
      end;
  end;
  if (Kind < MSG_CHANNEL_OPEN) or (Kind > MSG_CHANNEL_FAILURE) then
  begin
    { no message this unit knows }
    WritePacket(Chr(MSG_UNIMPLEMENTED) + SshKeys.PutUInt32(FRecv.Seq - 1));
    Exit;
  end;
  C := FindChannel(R.ReadUInt32);
  case Kind of
    MSG_CHANNEL_OPEN_CONFIRMATION:
      begin
        if C.FOpen then
          Fail('a channel that is open was opened again');
        C.FRemoteId := R.ReadUInt32;
        C.FRemoteWindow := R.ReadUInt32;
        C.FRemotePacket := R.ReadUInt32;
        if C.FRemotePacket < 1 then
          Fail('a channel without room for packets');
        C.FOpen := True;
      end;
    MSG_CHANNEL_OPEN_FAILURE:
      begin
        Code := R.ReadUInt32;
        C.FFailure := R.ReadString;
        if C.FFailure = '' then
          C.FFailure := 'reason ' + IntToStr(Code);
        C.FOpenFailed := True;
        C.FCloseIn := True;
        C.FCloseOut := True;
      end;
    MSG_CHANNEL_WINDOW_ADJUST:
      begin
        Inc(C.FRemoteWindow, R.ReadUInt32);
        if C.FRemoteWindow > High(LongWord) then
          Fail('a window above 4 GB');
      end;
    MSG_CHANNEL_DATA: C.Data(R.ReadString, False);
    MSG_CHANNEL_EXTENDED_DATA:
      begin
        Code := R.ReadUInt32;
        Text := R.ReadString;
        C.Data(Text, True);
        if Code <> 1 then
          { of a kind that nobody reads }
          C.Take(Length(Text), True);
      end;
    MSG_CHANNEL_EOF: C.FEofIn := True;
    MSG_CHANNEL_CLOSE:
      begin
        C.FEofIn := True;
        C.FCloseIn := True;
        C.Close;
      end;
    MSG_CHANNEL_SUCCESS, MSG_CHANNEL_FAILURE:
      begin
        C.FLastReply := Kind = MSG_CHANNEL_SUCCESS;
        Inc(C.FReplies);
      end;
    MSG_CHANNEL_REQUEST:
      begin
        Name := R.ReadString;
        Reply := R.ReadBool;
        if FServer <> nil then
          ServerRequest(C, Name, R.Rest, Reply)
        else
        begin
          if Name = 'exit-status' then
          begin
            Code := R.ReadUInt32;
            {$PUSH}{$R-}
            C.FStatus := Integer(Code);
            {$POP}
            C.FHasStatus := True;
          end
          else if Name = 'exit-signal' then
          begin
            C.FSignal := R.ReadString;
            C.FHasStatus := True;
          end;
          if Reply then
            SendMessage(Self, Chr(MSG_CHANNEL_FAILURE) +
              SshKeys.PutUInt32(C.FRemoteId));
        end;
      end;
  end;
end;

{ ---- Channels ---- }

procedure TSshChannel.Data(const Bytes: string; Error: Boolean);
begin
  if FEofIn or FCloseIn then
    FTransport.Fail('data after the end of a channel');
  if Length(Bytes) > FLocalWindow then
    FTransport.Fail('more data than the window of the channel allows');
  Dec(FLocalWindow, Length(Bytes));
  if Error then
    FErr := FErr + Bytes
  else
    FOut := FOut + Bytes;
end;

{ gives the other side room again }
procedure TSshChannel.Took(Count: SizeInt);
var
  N: Int64;
begin
  Inc(FConsumed, Count);
  if (FConsumed < CHANNEL_WINDOW div 4) or FEofIn or FCloseOut then
    Exit;
  N := FConsumed;
  FConsumed := 0;
  Inc(FLocalWindow, N);
  SendMessage(FTransport, Chr(MSG_CHANNEL_WINDOW_ADJUST) +
    SshKeys.PutUInt32(FRemoteId) + SshKeys.PutUInt32(N));
end;

function TSshChannel.Take(Count: SizeInt; Error: Boolean): string;

  procedure From(var Buffer: string; var Position: SizeInt);
  begin
    if Count > Length(Buffer) - Position then
      Count := Length(Buffer) - Position;
    Result := Copy(Buffer, Position + 1, Count);
    Inc(Position, Count);
    if Position = Length(Buffer) then
    begin
      Buffer := '';
      Position := 0;
    end
    else if Position > 65536 then
    begin
      System.Delete(Buffer, 1, Position);
      Position := 0;
    end;
  end;

begin
  Result := '';
  if Error then
    From(FErr, FErrPos)
  else
    From(FOut, FOutPos);
  if Result <> '' then
    Took(Length(Result));
end;

function TSshChannel.RecvReady: Boolean;
begin
  Result := Length(FOut) > FOutPos;
end;

function TSshChannel.RecvStderrReady: Boolean;
begin
  Result := Length(FErr) > FErrPos;
end;

function TSshChannel.DoRecv(Count: SizeInt; Error: Boolean): string;
var
  Deadline: Int64;

  function Ready: Boolean;
  begin
    if Error then
      Result := RecvStderrReady
    else
      Result := RecvReady;
  end;

begin
  if Count <= 0 then
    Exit('');
  Deadline := DeadlineIn(FTimeout);
  while not Ready do
  begin
    if FEofIn then
      Exit('');
    if Deadline = High(Int64) then
      FTransport.Pump(SSH_WAIT_FOREVER)
    else if (NowNs >= Deadline) or
      not FTransport.Pump((Deadline - NowNs) / 1e9) then
      raise EPyTimeoutError.Create('timed out');
  end;
  Result := Take(Count, Error);
end;

function TSshChannel.Recv(Count: SizeInt): string;
begin
  Result := DoRecv(Count, False);
end;

function TSshChannel.RecvStderr(Count: SizeInt): string;
begin
  Result := DoRecv(Count, True);
end;

function TSshChannel.ReadAll: string;
var
  Part: string;
begin
  Result := '';
  repeat
    Part := Recv(MaxInt);
    Result := Result + Part;
  until Part = '';
end;

function TSshChannel.ReadAllStderr: string;
var
  Part: string;
begin
  Result := '';
  repeat
    Part := RecvStderr(MaxInt);
    Result := Result + Part;
  until Part = '';
end;

function TSshChannel.RecvAvailable(Seconds: Double): string;
var
  Deadline: Int64;
begin
  Deadline := DeadlineIn(Seconds);
  { all that has arrived, then wait only for the first bytes }
  while (not FEofIn) and FTransport.Pump(0) do;
  while not (RecvReady or FEofIn) and (NowNs < Deadline) do
    if not FTransport.Pump((Deadline - NowNs) / 1e9) then
      Break;
  Result := Take(MaxInt, False);
end;

procedure TSshChannel.DoSend(const Bytes: string; Error: Boolean);
var
  Done, N: Int64;
  Head: string;
  Deadline: Int64;
begin
  Done := 0;
  Head := Chr(MSG_CHANNEL_DATA) + SshKeys.PutUInt32(FRemoteId);
  if Error then
    Head := Chr(MSG_CHANNEL_EXTENDED_DATA) + SshKeys.PutUInt32(FRemoteId) +
      SshKeys.PutUInt32(1);
  while Done < Length(Bytes) do
  begin
    Deadline := DeadlineIn(FTimeout);
    while (FRemoteWindow = 0) and not FCloseIn do
      if Deadline = High(Int64) then
        FTransport.Pump(SSH_WAIT_FOREVER)
      else if (NowNs >= Deadline) or
        not FTransport.Pump((Deadline - NowNs) / 1e9) then
        raise EPyTimeoutError.Create('timed out');
    if FCloseIn or FCloseOut or FEofOut then
      raise ESshClosed.Create('Socket is closed');
    N := Length(Bytes) - Done;
    if N > FRemoteWindow then
      N := FRemoteWindow;
    if N > FRemotePacket then
      N := FRemotePacket;
    if N > CHANNEL_PACKET then
      N := CHANNEL_PACKET;
    Dec(FRemoteWindow, N);
    SendMessage(FTransport, Head +
      SshKeys.PutString(Copy(Bytes, Done + 1, N)));
    Inc(Done, N);
  end;
end;

procedure TSshChannel.SendAll(const Bytes: string);
begin
  DoSend(Bytes, False);
end;

procedure TSshChannel.SendStderr(const Bytes: string);
begin
  DoSend(Bytes, True);
end;

procedure TSshChannel.ShutdownWrite;
begin
  if FEofOut or FCloseOut then
    Exit;
  FEofOut := True;
  SendMessage(FTransport, Chr(MSG_CHANNEL_EOF) +
    SshKeys.PutUInt32(FRemoteId));
end;

procedure TSshChannel.Close;
begin
  if FCloseOut or not FOpen then
    Exit;
  FCloseOut := True;
  FEofOut := True;
  if not FTransport.Closed then
    SendMessage(FTransport, Chr(MSG_CHANNEL_CLOSE) +
      SshKeys.PutUInt32(FRemoteId));
end;

procedure TSshChannel.Request(const Kind, Fields: string;
  WantReply: Boolean);
var
  Deadline: Int64;
begin
  if FCloseOut or FCloseIn then
    raise ESshClosed.Create('Channel is not open');
  SendMessage(FTransport, Chr(MSG_CHANNEL_REQUEST) +
    SshKeys.PutUInt32(FRemoteId) + SshKeys.PutString(Kind) +
    SshKeys.PutBool(WantReply) + Fields);
  if not WantReply then
    Exit;
  Inc(FWanted);
  Deadline := DeadlineIn(FTimeout);
  while (FReplies < FWanted) and not FCloseIn do
    if Deadline = High(Int64) then
      FTransport.Pump(SSH_WAIT_FOREVER)
    else if (NowNs >= Deadline) or
      not FTransport.Pump((Deadline - NowNs) / 1e9) then
      raise EPyTimeoutError.Create('timed out');
  if (FReplies < FWanted) or not FLastReply then
    raise ESshError.CreateFmt('the server refused the request %s', [Kind]);
end;

procedure TSshChannel.GetPty(const Term: string; Columns, Rows: Integer);
begin
  Request('pty-req', SshKeys.PutString(Term) + SshKeys.PutUInt32(Columns) +
    SshKeys.PutUInt32(Rows) + SshKeys.PutUInt32(0) + SshKeys.PutUInt32(0) +
    SshKeys.PutString(#0), True);
end;

procedure TSshChannel.ResizePty(Columns, Rows: Integer);
begin
  Request('window-change', SshKeys.PutUInt32(Columns) +
    SshKeys.PutUInt32(Rows) + SshKeys.PutUInt32(0) + SshKeys.PutUInt32(0),
    False);
end;

procedure TSshChannel.SetEnvironment(const Name, Value: string);
begin
  Request('env', SshKeys.PutString(Name) + SshKeys.PutString(Value), True);
end;

procedure TSshChannel.ExecCommand(const Command: string);
begin
  Request('exec', SshKeys.PutString(Command), True);
end;

procedure TSshChannel.InvokeShell;
begin
  Request('shell', '', True);
end;

procedure TSshChannel.InvokeSubsystem(const Name: string);
begin
  Request('subsystem', SshKeys.PutString(Name), True);
end;

function TSshChannel.ExitStatusReady: Boolean;
begin
  Result := FHasStatus or FCloseIn;
end;

function TSshChannel.RecvExitStatus: Integer;
var
  Deadline: Int64;
begin
  Deadline := DeadlineIn(FTimeout);
  while not ExitStatusReady do
    if Deadline = High(Int64) then
      FTransport.Pump(SSH_WAIT_FOREVER)
    else if (NowNs >= Deadline) or
      not FTransport.Pump((Deadline - NowNs) / 1e9) then
      raise EPyTimeoutError.Create('timed out');
  Result := FStatus;
end;

procedure TSshChannel.SendExitStatus(Status: Integer);
begin
  {$PUSH}{$R-}
  Request('exit-status', SshKeys.PutUInt32(LongWord(Status)), False);
  {$POP}
end;

function TSshChannel.Environment(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FEnvNames) do
    if FEnvNames[I] = Name then
      Result := FEnvValues[I];
end;

{ ---- Client ---- }

constructor TSshClient.Create;
begin
  inherited Create;
  FSystemKeys := THostKeys.Create;
  FHostKeys := THostKeys.Create;
  FConnectTimeout := 30;
end;

destructor TSshClient.Destroy;
begin
  FTransport.Free;
  FSystemKeys.Free;
  FHostKeys.Free;
  inherited Destroy;
end;

procedure TSshClient.LoadSystemHostKeys(const FileName: string);
begin
  if FileName <> '' then
    FSystemKeys.Load(FileName)
  else if FileExists(SshKeys.DefaultKnownHosts) then
    { as in paramiko, no error if there is none }
    FSystemKeys.Load(SshKeys.DefaultKnownHosts);
end;

procedure TSshClient.LoadHostKeys(const FileName: string);
begin
  FHostKeys.Load(FileName);
end;

function TSshClient.NeedTransport: TSshTransport;
begin
  if (FTransport = nil) or FTransport.Closed then
    raise ESshError.Create('SSH session not active');
  Result := FTransport;
end;

procedure TSshClient.CheckHost(const Host: string; Port: Integer);
var
  Key: TSshKey;
  Name: string;
  S1, S2: THostKeyState;
begin
  Name := SshKeys.HostKeyName(Host, Port);
  Key := FTransport.RemoteKey;
  try
    S1 := FSystemKeys.Check(Name, Key);
    S2 := FHostKeys.Check(Name, Key);
    if (S1 = hkRevoked) or (S2 = hkRevoked) then
      raise EBadHostKey.CreateFmt('Host key for server %s is revoked: %s',
        [Name, Key.Fingerprint]);
    if (S1 = hkGood) or (S2 = hkGood) then
      Exit;
    if (S1 = hkChanged) or (S2 = hkChanged) then
      raise EBadHostKey.CreateFmt('Host key for server %s does not match:' +
        ' got %s', [Name, Key.Fingerprint]);
    case FPolicy of
      hpReject:
        raise EBadHostKey.CreateFmt('Server %s not found in known_hosts' +
          ' (its key is %s %s)', [Name, Key.KeyType, Key.Fingerprint]);
      hpWarn:
        FWarning := Format('Unknown %s host key for %s: %s',
          [Key.KeyType, Name, Key.Fingerprint]);
      hpAutoAdd:
        begin
          FHostKeys.Add(Name, Key);
          if FHostKeys.FileName <> '' then
            FHostKeys.Save(FHostKeys.FileName);
        end;
    end;
  finally
    Key.Free;
  end;
end;

procedure TSshClient.Login(const User, Password: string; Key: TSshKey;
  const KeyFile: string);
var
  Files: TStringArray;
  Name, Dir: string;
  Loaded: TSshKey;
  Last: string;

  { False: refused, and something else may be tried }
  function Tried(K: TSshKey): Boolean;
  begin
    Result := True;
    try
      FTransport.AuthPublicKey(User, K);
    except
      on E: ESshAuthError do
      begin
        Result := False;
        Last := E.Message;
      end;
    end;
  end;

begin
  Last := 'No authentication methods available';
  if Key <> nil then
    if Tried(Key) then
      Exit;
  if KeyFile <> '' then
  begin
    Loaded := SshKeys.LoadPrivateKey(KeyFile, Password);
    try
      if Tried(Loaded) then
        Exit;
    finally
      Loaded.Free;
    end;
  end;
  if (Key = nil) and (KeyFile = '') and (Password = '') then
  begin
    Dir := ExtractFilePath(SshKeys.DefaultKnownHosts);
    Files := TStringArray.Create('id_ed25519', 'id_ecdsa', 'id_rsa');
    for Name in Files do
      if FileExists(Dir + Name) then
      begin
        Loaded := nil;
        try
          Loaded := SshKeys.LoadPrivateKey(Dir + Name);
        except
          { one that cannot be read does not stop the others }
          on E: Exception do
            Last := E.Message;
        end;
        if Loaded <> nil then
          try
            if Tried(Loaded) then
              Exit;
          finally
            Loaded.Free;
          end;
      end;
  end;
  if Password <> '' then
    try
      FTransport.AuthPassword(User, Password);
      Exit;
    except
      on E: ESshAuthError do
      begin
        if (Pos('keyboard-interactive', E.AllowedMethods) = 0) or
          (Pos('password', E.AllowedMethods) > 0) then
          raise;
        { the server has only this form of a password }
        FTransport.AuthInteractive(User, Password);
        Exit;
      end;
    end;
  raise ESshAuthError.Create(Last);
end;

procedure TSshClient.ConnectSocket(Sock: TPySocket; const Host: string;
  Port: Integer; const User, Password: string; Key: TSshKey;
  const KeyFile: string);
var
  Known, First, Rest: TStringArray;
  Name, Item: string;
  Offered: TSshAlgorithms;

  procedure Put(var List: TStringArray; const S: string);
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := S;
  end;

begin
  FreeAndNil(FTransport);
  FWarning := '';
  FTransport := TSshTransport.Create(Sock);
  if FLegacy then
    FTransport.AllowLegacy;
  { ask for a key of a type that is known, or a host with several keys would
    look unknown }
  Name := SshKeys.HostKeyName(Host, Port);
  Known := JoinLists(FSystemKeys.KeyTypes(Name), FHostKeys.KeyTypes(Name));
  if Length(Known) > 0 then
  begin
    Offered := FTransport.Offer;
    First := nil;
    Rest := nil;
    for Item in Offered.HostKeys do
      if Has(Known, Item) or ((Pos('rsa', Item) > 0) and
        Has(Known, 'ssh-rsa')) then
        Put(First, Item)
      else
        Put(Rest, Item);
    Offered.HostKeys := JoinLists(First, Rest);
    FTransport.Offer := Offered;
  end;
  try
    FTransport.StartClient(FConnectTimeout);
    CheckHost(Host, Port);
    FTransport.Timeout := FConnectTimeout;
    Login(User, Password, Key, KeyFile);
  except
    FTransport.Close;
    raise;
  end;
end;

procedure TSshClient.Connect(const Host: string; Port: Integer;
  const User: string; const Password: string; Key: TSshKey;
  const KeyFile: string);
begin
  ConnectSocket(SocketX.CreateConnection(Host, Port, FConnectTimeout), Host,
    Port, User, Password, Key, KeyFile);
end;

function TSshClient.ExecCommand(const Command: string): TSshChannel;
begin
  Result := NeedTransport.OpenSession;
  Result.ExecCommand(Command);
end;

function TSshClient.Exec(const Command: string; const Input: string;
  Timeout: Double): TSshOutput;
var
  C: TSshChannel;
begin
  C := ExecCommand(Command);
  C.Timeout := Timeout;
  try
    if Input <> '' then
      try
        C.SendAll(Input);
      except
        { a command may end before it has read everything }
        on E: ESshClosed do
          if FTransport.Closed then
            raise;
      end;
    if not C.Closed then
      C.ShutdownWrite;
    Result.StdOut := C.ReadAll;
    Result.StdErr := C.ReadAllStderr;
    Result.ExitStatus := C.RecvExitStatus;
  finally
    C.Close;
  end;
end;

function TSshClient.InvokeShell(const Term: string; Columns, Rows: Integer):
  TSshChannel;
begin
  Result := NeedTransport.OpenSession;
  Result.GetPty(Term, Columns, Rows);
  Result.InvokeShell;
end;

procedure TSshClient.Close;
begin
  if FTransport <> nil then
    FTransport.Close;
end;

{ ---- Server: login ---- }

procedure TSshTransport.ServeAuth(Deadline: Int64);
var
  Msg, Name, Service, Method, Algorithm, Blob, Signature, Signed: string;
  R: TSshReader;
  Tries: Integer;
  Ok, HasSignature: Boolean;
  Key: TSshKey;
begin
  Msg := NextMessage(Deadline);
  R := SshKeys.NewSshReader(Msg);
  if (R.ReadByte <> MSG_SERVICE_REQUEST) or
    (R.ReadString <> 'ssh-userauth') then
    Fail('a login was expected');
  WritePacket(Chr(MSG_SERVICE_ACCEPT) + SshKeys.PutString('ssh-userauth'));
  if FServer.Banner <> '' then
    WritePacket(Chr(MSG_USERAUTH_BANNER) + SshKeys.PutString(FServer.Banner)
      + SshKeys.PutString(''));
  Tries := 0;
  repeat
    Msg := NextMessage(Deadline);
    R := SshKeys.NewSshReader(Msg);
    if R.ReadByte <> MSG_USERAUTH_REQUEST then
      Fail('a login was expected');
    Name := R.ReadString;
    Service := R.ReadString;
    Method := R.ReadString;
    if Service <> 'ssh-connection' then
      Fail('no such service: ' + Service);
    Ok := False;
    case Method of
      'none': Ok := FServer.CheckNone(Name);
      'password':
        if not R.ReadBool then
          Ok := FServer.CheckPassword(Name, R.ReadString);
      'publickey':
        begin
          HasSignature := R.ReadBool;
          Algorithm := R.ReadString;
          Blob := R.ReadString;
          Key := nil;
          try
            Key := SshKeys.KeyFromBlob(Blob);
          except
            { a type this unit does not know }
            on E: ESshError do;
          end;
          if Key <> nil then
            try
              if Has(Key.Algorithms, Algorithm) and
                ((Algorithm <> 'ssh-rsa') or FLegacy) and
                FServer.CheckPublicKey(Name, Key) then
                if HasSignature then
                begin
                  Signature := R.ReadString;
                  Signed := SshKeys.PutString(FSessionId) +
                    Copy(Msg, 1, Length(Msg) - Length(Signature) - 4);
                  Ok := Key.Verify(Signed, Signature, Algorithm);
                end
                else
                begin
                  { only a question whether this key would do }
                  WritePacket(Chr(MSG_USERAUTH_PK_OK) +
                    SshKeys.PutString(Algorithm) + SshKeys.PutString(Blob));
                  Continue;
                end;
            finally
              Key.Free;
            end;
        end;
    end;
    if Ok then
    begin
      FUser := Name;
      FAuthenticated := True;
      WritePacket(Chr(MSG_USERAUTH_SUCCESS));
      Exit;
    end;
    if Method <> 'none' then
      Inc(Tries);
    if Tries >= MAX_LOGINS then
      Fail('too many failed logins');
    WritePacket(Chr(MSG_USERAUTH_FAILURE) +
      SshKeys.PutString(FServer.AllowedMethods(Name)) +
      SshKeys.PutBool(False));
  until False;
end;

procedure TSshTransport.ServerRequest(Channel: TSshChannel;
  const Kind: string; const Fields: string; WantReply: Boolean);
var
  R: TSshReader;
  Ok: Boolean;
  Argument: string;
  N: Integer;
begin
  R := SshKeys.NewSshReader(Fields);
  Ok := False;
  Argument := '';
  case Kind of
    'pty-req':
      begin
        Channel.FTerm := R.ReadString;
        Channel.FColumns := R.ReadUInt32 and $FFFF;
        Channel.FRows := R.ReadUInt32 and $FFFF;
        Ok := True;
      end;
    'window-change':
      begin
        Channel.FColumns := R.ReadUInt32 and $FFFF;
        Channel.FRows := R.ReadUInt32 and $FFFF;
        Ok := True;
      end;
    'env':
      if Length(Channel.FEnvNames) < 100 then
      begin
        N := Length(Channel.FEnvNames);
        SetLength(Channel.FEnvNames, N + 1);
        SetLength(Channel.FEnvValues, N + 1);
        Channel.FEnvNames[N] := R.ReadString;
        Channel.FEnvValues[N] := R.ReadString;
        Ok := True;
      end;
    'exec', 'subsystem', 'shell':
      { one of them for each channel }
      if Channel.FKind = '' then
      begin
        if Kind <> 'shell' then
          Argument := R.ReadString;
        Ok := (Kind <> 'subsystem') or FServer.HasSubsystem(Argument);
      end;
  end;
  if WantReply then
    if Ok then
      SendMessage(Self, Chr(MSG_CHANNEL_SUCCESS) +
        SshKeys.PutUInt32(Channel.FRemoteId))
    else
      SendMessage(Self, Chr(MSG_CHANNEL_FAILURE) +
        SshKeys.PutUInt32(Channel.FRemoteId));
  if Ok and ((Kind = 'exec') or (Kind = 'subsystem') or (Kind = 'shell'))
    then
  begin
    Channel.FKind := Kind;
    N := Length(FStarts);
    SetLength(FStarts, N + 1);
    FStarts[N].Channel := Channel;
    FStarts[N].Kind := Kind;
    FStarts[N].Argument := Argument;
  end;
end;

{ ---- Server ---- }

constructor TSshServer.Create;
begin
  inherited Create;
  InitCriticalSection(FLock);
  FLoginSeconds := 120;
end;

destructor TSshServer.Destroy;
var
  I: Integer;
begin
  Stop;
  for I := 0 to High(FKeys) do
    FKeys[I].Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TSshServer.AddHostKey(Key: TSshKey);
begin
  if not Key.CanSign then
    raise ESshError.Create('a server needs the private key');
  SetLength(FKeys, Length(FKeys) + 1);
  FKeys[High(FKeys)] := Key;
end;

function TSshServer.CheckNone(const User: string): Boolean;
begin
  Result := False;
end;

function TSshServer.CheckPassword(const User, Password: string): Boolean;
begin
  Result := False;
end;

function TSshServer.CheckPublicKey(const User: string; Key: TSshKey):
  Boolean;
begin
  Result := False;
end;

function TSshServer.AllowedMethods(const User: string): string;
begin
  Result := 'publickey,password';
end;

function TSshServer.Exec(Channel: TSshChannel; const Command: string):
  Integer;
begin
  Channel.SendStderr('commands are not allowed'#10);
  Result := 1;
end;

function TSshServer.Shell(Channel: TSshChannel): Integer;
begin
  Channel.SendStderr('a shell is not allowed'#13#10);
  Result := 1;
end;

function TSshServer.HasSubsystem(const Name: string): Boolean;
begin
  Result := False;
end;

function TSshServer.Subsystem(Channel: TSshChannel; const Name: string):
  Integer;
begin
  Result := 1;
end;

procedure TSshServer.ConnectionError(E: Exception);
begin
end;

procedure TSshServer.Serve(Sock: TPySocket);
var
  T: TSshTransport;
  Offered: TSshAlgorithms;
  Names: TStringArray;
  I, Status: Integer;
  Item: TSshStart;
  Deadline: Int64;
begin
  if Length(FKeys) = 0 then
  begin
    Sock.Free;
    raise ESshError.Create('a server needs a host key');
  end;
  T := TSshTransport.Create(Sock);
  try
    T.FServer := Self;
    SetLength(T.FHostKeys, Length(FKeys));
    Names := nil;
    for I := 0 to High(FKeys) do
    begin
      T.FHostKeys[I] := FKeys[I];
      Names := JoinLists(Names, FKeys[I].Algorithms);
    end;
    Offered := T.Offer;
    Offered.HostKeys := nil;
    for I := 0 to High(Names) do
      if Names[I] <> 'ssh-rsa' then
        Offered.HostKeys := JoinLists(Offered.HostKeys,
          TStringArray.Create(Names[I]));
    T.Offer := Offered;
    try
      Deadline := DeadlineIn(FLoginSeconds);
      T.Start(Deadline);
      T.ServeAuth(Deadline);
      repeat
        while Length(T.FStarts) > 0 do
        begin
          Item := T.FStarts[0];
          System.Delete(T.FStarts, 0, 1);
          Status := 1;
          case Item.Kind of
            'exec': Status := Exec(Item.Channel, Item.Argument);
            'shell': Status := Shell(Item.Channel);
            'subsystem': Status := Subsystem(Item.Channel, Item.Argument);
          end;
          if not (Item.Channel.FCloseIn or Item.Channel.FCloseOut) then
          begin
            Item.Channel.SendExitStatus(Status);
            Item.Channel.ShutdownWrite;
            Item.Channel.Close;
          end;
        end;
        T.Pump(SSH_WAIT_FOREVER);
        { channels that both sides have closed make room }
        if Length(T.FStarts) = 0 then
          for I := High(T.FChannels) downto 0 do
            if T.FChannels[I].FCloseIn and T.FChannels[I].FCloseOut then
            begin
              T.FChannels[I].Free;
              System.Delete(T.FChannels, I, 1);
            end;
      until False;
    except
      { the usual end }
      on E: ESshClosed do;
      on E: Exception do
        ConnectionError(E);
    end;
  finally
    EnterCriticalSection(FLock);
    try
      for I := High(FSocks) downto 0 do
        if FSocks[I] = Sock then
          System.Delete(FSocks, I, 1);
    finally
      LeaveCriticalSection(FLock);
    end;
    T.Free;
  end;
end;

type
  TSshJob = class
    Server: TSshServer;
    Sock: TPySocket;
  end;

function RunConnection(P: Pointer): PtrInt;
var
  Job: TSshJob;
begin
  Job := TSshJob(P);
  try
    Job.Server.ServeOne(Job.Sock);
  finally
    Job.Free;
  end;
  Result := 0;
end;

function RunAccept(P: Pointer): PtrInt;
begin
  TSshServer(P).AcceptLoop;
  Result := 0;
end;

procedure TSshServer.ServeOne(Sock: TPySocket);
begin
  try
    Serve(Sock);
  except
    on E: Exception do
      ConnectionError(E);
  end;
end;

procedure TSshServer.AcceptLoop;
var
  Sock: TPySocket;
  Job: TSshJob;
begin
  while not FStopping do
  begin
    Sock := nil;
    try
      Sock := FListener.Accept;
    except
      on E: EPyTimeoutError do;
      on E: EPyOSError do
        if not FStopping then
          { too many open files, perhaps: not in a tight loop }
          Sleep(100);
    end;
    if Sock = nil then
      Continue;
    Job := TSshJob.Create;
    Job.Server := Self;
    Job.Sock := Sock;
    EnterCriticalSection(FLock);
    try
      SetLength(FSocks, Length(FSocks) + 1);
      FSocks[High(FSocks)] := Sock;
      SetLength(FThreads, Length(FThreads) + 1);
      FThreads[High(FThreads)] := BeginThread(@RunConnection, Job);
    finally
      LeaveCriticalSection(FLock);
    end;
  end;
end;

function TSshServer.Start(const Host: string; Port: Integer): Integer;
begin
  if FRunning then
    raise ESshError.Create('the server is running already');
  if Length(FKeys) = 0 then
    raise ESshError.Create('a server needs a host key');
  FListener := SocketX.CreateServer(SocketX.InetAddr(Host, Port));
  { so that Stop is noticed on every system }
  FListener.SetTimeout(0.1);
  Result := FListener.GetSockName.Port;
  FStopping := False;
  FRunning := True;
  FThread := BeginThread(@RunAccept, Self);
end;

procedure TSshServer.Stop;
var
  I: Integer;
begin
  if not FRunning then
    Exit;
  FStopping := True;
  WaitForThreadTerminate(FThread, 0);
  CloseThread(FThread);
  FreeAndNil(FListener);
  EnterCriticalSection(FLock);
  try
    for I := 0 to High(FSocks) do
      try
        FSocks[I].Shutdown(SHUT_RDWR);
      except
        on E: EPyOSError do;
      end;
  finally
    LeaveCriticalSection(FLock);
  end;
  for I := 0 to High(FThreads) do
  begin
    WaitForThreadTerminate(FThreads[I], 0);
    CloseThread(FThreads[I]);
  end;
  FThreads := nil;
  FRunning := False;
end;

{ ---- Audit ---- }

function SshAudit(const Host: string; Port: Integer; Timeout: Double):
  TSshAuditReport;
var
  T: TSshTransport;
  Deadline: Int64;
  R: TSshReader;

  procedure Look(const Kind: string; const Names: TStringArray);
  var
    Name: string;
    N: Integer;
  begin
    for Name in Names do
    begin
      if (Pos('kex-strict-', Name) = 1) or (Pos('ext-info-', Name) = 1) then
        Continue;
      N := Length(Result.Items);
      SetLength(Result.Items, N + 1);
      Result.Items[N].Kind := Kind;
      Result.Items[N].Name := Name;
      Result.Items[N].Problem := AlgorithmProblem(Name);
    end;
  end;

begin
  Result.Items := nil;
  T := TSshTransport.Create(SocketX.CreateConnection(Host, Port, Timeout));
  try
    Deadline := DeadlineIn(Timeout);
    T.ExchangeVersions(Deadline);
    Result.Version := T.RemoteVersion;
    R := SshKeys.NewSshReader(T.KexReply(MSG_KEXINIT, Deadline));
    R.ReadBytes(17);
    Result.Offer.Kex := R.ReadNames;
    Result.Offer.HostKeys := R.ReadNames;
    Result.Offer.Ciphers := R.ReadNames;
    Result.Offer.Ciphers := JoinLists(Result.Offer.Ciphers, R.ReadNames);
    Result.Offer.Macs := R.ReadNames;
    Result.Offer.Macs := JoinLists(Result.Offer.Macs, R.ReadNames);
    Result.StrictKex := Has(Result.Offer.Kex, STRICT_SERVER);
  finally
    T.Free;
  end;
  Look('kex', Result.Offer.Kex);
  Look('key', Result.Offer.HostKeys);
  Look('cipher', Result.Offer.Ciphers);
  Look('mac', Result.Offer.Macs);
end;

function SshAuditText(const Report: TSshAuditReport): string;
var
  I: Integer;
  Line: string;
  Open: Boolean;
begin
  Result := '(gen) banner: ' + Report.Version + #10;
  Open := False;
  for I := 0 to High(Report.Items) do
  begin
    Line := Format('(%s) %s', [Report.Items[I].Kind, Report.Items[I].Name]);
    if Report.Items[I].Problem <> '' then
      Line := Format('%-52s -- [weak] %s', [Line, Report.Items[I].Problem]);
    Result := Result + Line + #10;
    { the ciphers that CVE-2023-48795 is about }
    if (Report.Items[I].Kind = 'cipher') and
      (Report.Items[I].Name = 'chacha20-poly1305@openssh.com') then
      Open := True;
  end;
  for I := 0 to High(Report.Offer.Macs) do
    if Pos('-etm@', Report.Offer.Macs[I]) > 0 then
      Open := Open or (Pos('-cbc',
        string.Join(',', Report.Offer.Ciphers)) > 0);
  if Open and not Report.StrictKex then
    Result := Result + '(gen) no strict key exchange: open to' +
      ' CVE-2023-48795 (Terrapin)'#10;
end;

end.
