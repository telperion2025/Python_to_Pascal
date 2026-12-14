unit Ssl;

{ Ssl - Pascal port of CPython 3.12 Lib/ssl.py (subset).
  Configuration surface only: constants, exceptions,
  SSLContext attribute semantics (protocol defaults,
  verify_mode/check_hostname coupling, TLSVersion
  setters, options/verify_flags), create_default_context
  and _create_unverified_context logic, hostname/IP
  matching helpers, default verify path resolution.

  Deviations:
  - TLS handshake backend loads the system OpenSSL
    (libssl/libcrypto) dynamically when available;
    without it, WrapFd/LoadCertChain/LoadVerifyLocations/
    SetCiphers raise ESSLError and LoadDefaultCerts/
    SetDefaultVerifyPaths are no-ops. WrapBio and
    GetCaCerts/CertStoreStats still raise backend
    errors. WrapFd takes a raw fd (CPython takes a
    socket object); cadata and password-protected keys
    are not supported.
  - Constant values are baked from the CPython 3.12
    oracle host's linked OpenSSL (see sslconsts.inc);
    OP_* masks and default option bits follow that
    OpenSSL version.
  - Deprecation warnings (PROTOCOL_TLS, no-arg
    SSLContext, NPN) are not emitted.
  - SSLSocket/SSLObject/MemoryBIO/SSLSession, cert
    parsing (getpeercert), sni/msg callbacks and the
    RAND_* helpers are not ported. CertificateError
    drops CPython's multiple inheritance from ValueError.
  - Purpose is a plain record with the two X509v3
    extended-key-usage objects; unknown ASN.1 names
    raise ValueError instead of SSLError.
  - GetDefaultVerifyPaths default locations are baked
    from the oracle host (SSL_CERT_FILE/SSL_CERT_DIR
    environment overrides still win). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ESSLError = class(Exception);
  ESSLEOFError = class(ESSLError);
  ESSLZeroReturnError = class(ESSLError);
  ESSLWantReadError = class(ESSLError);
  ESSLWantWriteError = class(ESSLError);
  ESSLSyscallError = class(ESSLError);
  ESSLCertificateError = class(ESSLError);
  ESSLValueError = class(Exception);
  ESSLTypeError = class(Exception);
  ESSLOverflowError = class(Exception);

{$I sslconsts.inc}

const
  SslDefaultOptions = 2186412112;

type
  TPurpose = record
    Nid: Integer;
    ShortName: string;
    LongName: string;
    Oid: string;
  end;

const
  PurposeServerAuth: TPurpose = (Nid: 129;
    ShortName: 'serverAuth';
    LongName: 'TLS Web Server Authentication';
    Oid: '1.3.6.1.5.5.7.3.1');
  PurposeClientAuth: TPurpose = (Nid: 130;
    ShortName: 'clientAuth';
    LongName: 'TLS Web Client Authentication';
    Oid: '1.3.6.1.5.5.7.3.2');

type
  TSSLStream = class;
  TServernameCallbackMethod = function(SSLObj: TObject;
    const ServerName: string; Ctx: TObject): Integer of object;

  TSSLContext = class
  private
    FProtocol: Int64;
    FVerifyMode: Int64;
    FCheckHostname: Boolean;
    FOptions: Int64;
    FVerifyFlags: UInt64;
    FMinVersion: Int64;
    FMaxVersion: Int64;
    FHncc: Boolean;
    FKeylogFilename: string;
    FNativeCtx: Pointer;
    FSniCallback: TServernameCallbackMethod;
    procedure EnsureNative;
    procedure ApplyNativeConfig;
    procedure SetVerifyFlags(V: UInt64);
    procedure SetVerifyMode(V: Int64);
    procedure SetCheckHostname(V: Boolean);
    procedure SetOptions(V: Int64);
    procedure SetMinimumVersion(V: Int64);
    procedure SetMaximumVersion(V: Int64);
    procedure ValidateTlsVersion(V: Int64);
  public
    constructor Create(Protocol: Int64);
    destructor Destroy; override;
    property Protocol: Int64 read FProtocol;
    property VerifyMode: Int64
      read FVerifyMode write SetVerifyMode;
    property CheckHostname: Boolean
      read FCheckHostname write SetCheckHostname;
    property Options: Int64
      read FOptions write SetOptions;
    property VerifyFlags: UInt64
      read FVerifyFlags write SetVerifyFlags;
    property MinimumVersion: Int64
      read FMinVersion write SetMinimumVersion;
    property MaximumVersion: Int64
      read FMaxVersion write SetMaximumVersion;
    property HostnameChecksCommonName: Boolean
      read FHncc write FHncc;
    property KeylogFilename: string
      read FKeylogFilename write FKeylogFilename;
    property SniCallback: TServernameCallbackMethod
      read FSniCallback write FSniCallback;
    procedure LoadDefaultCerts(const Purpose: TPurpose);
    procedure SetDefaultVerifyPaths;
    procedure LoadVerifyLocations(const Cafile: string = '';
      const Capath: string = '';
      const Cadata: string = '');
    procedure LoadCertChain(const Certfile: string;
      const Keyfile: string = '';
      const Password: string = '');
    procedure SetCiphers(const Ciphers: string);
    procedure SetAlpnProtocols(const Protocols: TStringArray);
    procedure SetNpnProtocols(const Protocols: TStringArray);
    procedure SetServernameCallback(
      Callback: TServernameCallbackMethod);
    function GetCaCerts: TStringArray;
    function CertStoreStats: string;
    function WrapFd(Fd: Longint;
      ServerSide: Boolean = False;
      const ServerHostname: string = ''): TSSLStream;
    function WrapBio(Incoming, Outgoing: TStream;
      ServerSide: Boolean = False;
      const ServerHostname: string = ''): TStream;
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

function CreateDefaultContext(const Purpose: TPurpose;
  const Cafile: string = '';
  const Capath: string = '';
  const Cadata: string = ''): TSSLContext;
function CreateUnverifiedContext(Protocol: Int64;
  CertReqs: Int64;
  CheckHostname: Boolean;
  const Purpose: TPurpose;
  const Certfile: string;
  const Keyfile: string;
  const Cafile: string;
  const Capath: string;
  const Cadata: string): TSSLContext;
function DnsnameMatch(const Dn, Hostname: string): Boolean;
function InetPaton(const Ipname: string): TByteArray;
function IpaddressMatch(const CertIpaddress: string;
  const HostIp: TByteArray): Boolean;
function GetDefaultVerifyPaths: TDefaultVerifyPaths;
function PurposeFromName(const Name: string): TPurpose;
function PurposeFromNid(Nid: Integer): TPurpose;
function PurposeIsServerAuth(const P: TPurpose): Boolean;
function PurposeIsClientAuth(const P: TPurpose): Boolean;
function SslBackendError: ESSLError;

type
  TSSLStream = class(TStream)
  private
    FSSL: Pointer;
    FOwnerCtx: TSSLContext;
    FFd: Longint;
    FOwnFd: Boolean;
    function RaiseForError(Ret: Longint): Integer;
  public
    constructor CreateNative(SSLPtr: Pointer;
      Owner: TSSLContext; Fd: Longint; OwnFd: Boolean);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetVersion: string;
    function GetCipherName: string;
    function GetVerifyResult: Int64;
    procedure Shutdown;
  end;

function SslBackendAvailable: Boolean;

implementation

uses
  StringX, DynLibs;

function SslBackendError: ESSLError;
begin
  Result := ESSLError.Create(
    'TLS backend not available in this build');
end;

{ ---- OpenSSL dynamic backend ---- }

type
  TfTLSMethod = function: Pointer; cdecl;
  TfSSLCTXNew = function(Method: Pointer): Pointer; cdecl;
  TfSSLCTXFree = procedure(Ctx: Pointer); cdecl;
  TfSSLCTXCtrl = function(Ctx: Pointer; Cmd: Longint;
    Larg: Longint; Parg: Pointer): Longint; cdecl;
  TfSSLCTXSetOptions = function(Ctx: Pointer;
    Op: Int64): Int64; cdecl;
  TfSSLCTXSetVerify = procedure(Ctx: Pointer;
    Mode: Longint; Callback: Pointer); cdecl;
  TfSSLCTXSetDefaultVerify = function(
    Ctx: Pointer): Longint; cdecl;
  TfSSLCTXLoadVerify = function(Ctx: Pointer;
    Cafile: PChar; Capath: PChar): Longint; cdecl;
  TfSSLCTXUseCertChain = function(Ctx: Pointer;
    F: PChar): Longint; cdecl;
  TfSSLCTXUseKeyFile = function(Ctx: Pointer;
    F: PChar; Typ: Longint): Longint; cdecl;
  TfSSLCTXCheckKey = function(Ctx: Pointer): Longint; cdecl;
  TfSSLCTXSetCipherList = function(Ctx: Pointer;
    Str: PChar): Longint; cdecl;
  TfSSLCTXSetProtos = function(Ctx: Pointer;
    Protos: Pointer; Len: Longint): Longint; cdecl;
  TfSSLNew = function(Ctx: Pointer): Pointer; cdecl;
  TfSSLFree = procedure(SSL: Pointer); cdecl;
  TfSSLSetFd = function(SSL: Pointer;
    Fd: Longint): Longint; cdecl;
  TfSSLConnect = function(SSL: Pointer): Longint; cdecl;
  TfSSLRead = function(SSL: Pointer; Buf: Pointer;
    Num: Longint): Longint; cdecl;
  TfSSLShutdown = function(SSL: Pointer): Longint; cdecl;
  TfSSLGetError = function(SSL: Pointer;
    Ret: Longint): Longint; cdecl;
  TfSSLSet1Host = function(SSL: Pointer;
    Name: PChar): Longint; cdecl;
  TfSSLCtrl = function(SSL: Pointer; Cmd: Longint;
    Larg: Longint; Parg: Pointer): Longint; cdecl;
  TfSSLGetStr = function(SSL: Pointer): PChar; cdecl;
  TfSSLGetVerifyResult = function(SSL: Pointer): Longint; cdecl;
  TfSSLCTXGet0Param = function(Ctx: Pointer): Pointer; cdecl;
  TfX509ParamFlags = procedure(Param: Pointer;
    Flags: UInt64); cdecl;
  TfERRGetError = function: UInt64; cdecl;
  TfERRErrorStringN = procedure(E: UInt64;
    Buf: PChar; Len: Longint); cdecl;
  TfERRClear = procedure; cdecl;

var
  FLibSslH: TLibHandle = 0;
  FLibCryptoH: TLibHandle = 0;
  FBackendTried: Boolean = False;
  FBackendOk: Boolean = False;
  P_TLS_client_method: TfTLSMethod = nil;
  P_TLS_server_method: TfTLSMethod = nil;
  P_TLS_method: TfTLSMethod = nil;
  P_SSL_CTX_new: TfSSLCTXNew = nil;
  P_SSL_CTX_free: TfSSLCTXFree = nil;
  P_SSL_CTX_ctrl: TfSSLCTXCtrl = nil;
  P_SSL_CTX_set_options: TfSSLCTXSetOptions = nil;
  P_SSL_CTX_set_verify: TfSSLCTXSetVerify = nil;
  P_SSL_CTX_set_default_verify_paths:
    TfSSLCTXSetDefaultVerify = nil;
  P_SSL_CTX_load_verify_locations:
    TfSSLCTXLoadVerify = nil;
  P_SSL_CTX_use_certificate_chain_file:
    TfSSLCTXUseCertChain = nil;
  P_SSL_CTX_use_PrivateKey_file:
    TfSSLCTXUseKeyFile = nil;
  P_SSL_CTX_check_private_key: TfSSLCTXCheckKey = nil;
  P_SSL_CTX_set_cipher_list:
    TfSSLCTXSetCipherList = nil;
  P_SSL_CTX_set_alpn_protos: TfSSLCTXSetProtos = nil;
  P_SSL_CTX_set_next_protos: TfSSLCTXSetProtos = nil;
  P_SSL_new: TfSSLNew = nil;
  P_SSL_free: TfSSLFree = nil;
  P_SSL_set_fd: TfSSLSetFd = nil;
  P_SSL_connect: TfSSLConnect = nil;
  P_SSL_accept: TfSSLConnect = nil;
  P_SSL_read: TfSSLRead = nil;
  P_SSL_write: TfSSLRead = nil;
  P_SSL_shutdown: TfSSLShutdown = nil;
  P_SSL_get_error: TfSSLGetError = nil;
  P_SSL_set1_host: TfSSLSet1Host = nil;
  P_SSL_ctrl: TfSSLCtrl = nil;
  P_SSL_get_version: TfSSLGetStr = nil;
  P_SSL_get_cipher_name: TfSSLGetStr = nil;
  P_SSL_get_current_cipher: TfSSLGetStr = nil;
  P_SSL_CIPHER_get_name: TfSSLGetStr = nil;
  P_SSL_get_verify_result: TfSSLGetVerifyResult = nil;
  P_SSL_CTX_get0_param: TfSSLCTXGet0Param = nil;
  P_X509_VERIFY_PARAM_set_flags: TfX509ParamFlags = nil;
  P_X509_VERIFY_PARAM_clear_flags: TfX509ParamFlags = nil;
  P_ERR_get_error: TfERRGetError = nil;
  P_ERR_error_string_n: TfERRErrorStringN = nil;
  P_ERR_clear_error: TfERRClear = nil;

function c_closeS(fd: Longint): Longint;
  cdecl; external 'c' name 'close';

function TryLibNames(const Names: array of string): TLibHandle;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Names) do
  begin
    Result := LoadLibrary(PChar(Names[I]));
    if Result <> 0 then
      Exit;
  end;
end;

function SymPtr(H: TLibHandle;
  const Name: string): Pointer;
begin
  if H = 0 then
    Result := nil
  else
    Result := GetProcAddress(H, PChar(Name));
end;

function EnsureBackend: Boolean;
{$IFDEF DARWIN}
  { Absolute paths only: loading the dyld-cache system
    libssl by leaf name aborts in some runner contexts
    ('loading libcrypto in an unsafe way'). }
const
  SslNames: array[0..2] of string = (
    '/opt/local/lib/libssl.dylib',
    '/opt/local/lib/libssl.3.dylib',
    '/usr/local/lib/libssl.dylib');
  CryptoNames: array[0..2] of string = (
    '/opt/local/lib/libcrypto.dylib',
    '/opt/local/lib/libcrypto.3.dylib',
    '/usr/local/lib/libcrypto.dylib');
{$ELSE}
const
  SslNames: array[0..5] of string = (
    'libssl.so.3', 'libssl.so',
    '/opt/local/lib/libssl.dylib', 'libssl.dylib',
    '/usr/lib/libssl.dylib', 'libssl.so.1.1');
  CryptoNames: array[0..5] of string = (
    'libcrypto.so.3', 'libcrypto.so',
    '/opt/local/lib/libcrypto.dylib', 'libcrypto.dylib',
    '/usr/lib/libcrypto.dylib', 'libcrypto.so.1.1');
{$ENDIF}
begin
  if FBackendTried then
    Exit(FBackendOk);
  FBackendTried := True;
  FLibCryptoH := TryLibNames(CryptoNames);
  FLibSslH := TryLibNames(SslNames);
  if FLibSslH = 0 then
    Exit(False);
  P_TLS_client_method := TfTLSMethod(
    SymPtr(FLibSslH, 'TLS_client_method'));
  P_TLS_server_method := TfTLSMethod(
    SymPtr(FLibSslH, 'TLS_server_method'));
  P_TLS_method := TfTLSMethod(
    SymPtr(FLibSslH, 'TLS_method'));
  P_SSL_CTX_new := TfSSLCTXNew(
    SymPtr(FLibSslH, 'SSL_CTX_new'));
  P_SSL_CTX_free := TfSSLCTXFree(
    SymPtr(FLibSslH, 'SSL_CTX_free'));
  P_SSL_CTX_ctrl := TfSSLCTXCtrl(
    SymPtr(FLibSslH, 'SSL_CTX_ctrl'));
  P_SSL_CTX_set_options := TfSSLCTXSetOptions(
    SymPtr(FLibSslH, 'SSL_CTX_set_options'));
  P_SSL_CTX_set_verify := TfSSLCTXSetVerify(
    SymPtr(FLibSslH, 'SSL_CTX_set_verify'));
  P_SSL_CTX_set_default_verify_paths :=
    TfSSLCTXSetDefaultVerify(SymPtr(FLibSslH,
      'SSL_CTX_set_default_verify_paths'));
  P_SSL_CTX_load_verify_locations := TfSSLCTXLoadVerify(
    SymPtr(FLibSslH, 'SSL_CTX_load_verify_locations'));
  P_SSL_CTX_use_certificate_chain_file :=
    TfSSLCTXUseCertChain(SymPtr(FLibSslH,
      'SSL_CTX_use_certificate_chain_file'));
  P_SSL_CTX_use_PrivateKey_file := TfSSLCTXUseKeyFile(
    SymPtr(FLibSslH, 'SSL_CTX_use_PrivateKey_file'));
  P_SSL_CTX_check_private_key := TfSSLCTXCheckKey(
    SymPtr(FLibSslH, 'SSL_CTX_check_private_key'));
  P_SSL_CTX_set_cipher_list := TfSSLCTXSetCipherList(
    SymPtr(FLibSslH, 'SSL_CTX_set_cipher_list'));
  P_SSL_CTX_set_alpn_protos := TfSSLCTXSetProtos(
    SymPtr(FLibSslH, 'SSL_CTX_set_alpn_protos'));
  P_SSL_CTX_set_next_protos := TfSSLCTXSetProtos(
    SymPtr(FLibSslH, 'SSL_CTX_set_next_protos'));
  P_SSL_new := TfSSLNew(SymPtr(FLibSslH, 'SSL_new'));
  P_SSL_free := TfSSLFree(SymPtr(FLibSslH, 'SSL_free'));
  P_SSL_set_fd := TfSSLSetFd(
    SymPtr(FLibSslH, 'SSL_set_fd'));
  P_SSL_connect := TfSSLConnect(
    SymPtr(FLibSslH, 'SSL_connect'));
  P_SSL_accept := TfSSLConnect(
    SymPtr(FLibSslH, 'SSL_accept'));
  P_SSL_read := TfSSLRead(SymPtr(FLibSslH, 'SSL_read'));
  P_SSL_write := TfSSLRead(SymPtr(FLibSslH, 'SSL_write'));
  P_SSL_shutdown := TfSSLShutdown(
    SymPtr(FLibSslH, 'SSL_shutdown'));
  P_SSL_get_error := TfSSLGetError(
    SymPtr(FLibSslH, 'SSL_get_error'));
  P_SSL_set1_host := TfSSLSet1Host(
    SymPtr(FLibSslH, 'SSL_set1_host'));
  P_SSL_ctrl := TfSSLCtrl(SymPtr(FLibSslH, 'SSL_ctrl'));
  P_SSL_get_version := TfSSLGetStr(
    SymPtr(FLibSslH, 'SSL_get_version'));
  P_SSL_get_cipher_name := TfSSLGetStr(
    SymPtr(FLibSslH, 'SSL_get_cipher_name'));
  P_SSL_get_current_cipher := TfSSLGetStr(
    SymPtr(FLibSslH, 'SSL_get_current_cipher'));
  P_SSL_CIPHER_get_name := TfSSLGetStr(
    SymPtr(FLibSslH, 'SSL_CIPHER_get_name'));
  P_SSL_get_verify_result := TfSSLGetVerifyResult(
    SymPtr(FLibSslH, 'SSL_get_verify_result'));
  P_SSL_CTX_get0_param := TfSSLCTXGet0Param(
    SymPtr(FLibSslH, 'SSL_CTX_get0_param'));
  P_X509_VERIFY_PARAM_set_flags := TfX509ParamFlags(
    SymPtr(FLibSslH, 'X509_VERIFY_PARAM_set_flags'));
  P_X509_VERIFY_PARAM_clear_flags := TfX509ParamFlags(
    SymPtr(FLibSslH, 'X509_VERIFY_PARAM_clear_flags'));
  if FLibCryptoH <> 0 then
  begin
    P_ERR_get_error := TfERRGetError(
      SymPtr(FLibCryptoH, 'ERR_get_error'));
    P_ERR_error_string_n := TfERRErrorStringN(
      SymPtr(FLibCryptoH, 'ERR_error_string_n'));
    P_ERR_clear_error := TfERRClear(
      SymPtr(FLibCryptoH, 'ERR_clear_error'));
  end;
  if (@P_TLS_client_method = nil) or
    (@P_SSL_CTX_new = nil) or (@P_SSL_CTX_free = nil) or
    (@P_SSL_new = nil) or (@P_SSL_free = nil) or
    (@P_SSL_set_fd = nil) or (@P_SSL_connect = nil) or
    (@P_SSL_accept = nil) or (@P_SSL_read = nil) or
    (@P_SSL_write = nil) or (@P_SSL_shutdown = nil) or
    (@P_SSL_get_error = nil) or (@P_SSL_CTX_ctrl = nil) or
    (@P_SSL_CTX_set_verify = nil) then
    Exit(False);
  FBackendOk := True;
  Result := True;
end;

function SslBackendAvailable: Boolean;
begin
  Result := EnsureBackend;
end;

function SslErrString: string;
var
  E: UInt64;
  Buf: array[0..255] of Char;
begin
  Result := '';
  if (@P_ERR_get_error = nil) or
    (@P_ERR_error_string_n = nil) then
    Exit;
  E := P_ERR_get_error();
  if E = 0 then
    Exit;
  FillChar(Buf, System.SizeOf(Buf), 0);
  P_ERR_error_string_n(E, @Buf[0], 256);
  Result := Buf;
end;

function SslErrStringOr(const Def: string): string;
begin
  Result := SslErrString;
  if Result = '' then
    Result := Def;
end;

procedure SslClearErrors;
begin
  if @P_ERR_clear_error <> nil then
    P_ERR_clear_error();
end;


function PurposeIsServerAuth(const P: TPurpose): Boolean;
begin
  Result := (P.Nid = 129) and
    (P.Oid = '1.3.6.1.5.5.7.3.1');
end;

function PurposeIsClientAuth(const P: TPurpose): Boolean;
begin
  Result := (P.Nid = 130) and
    (P.Oid = '1.3.6.1.5.5.7.3.2');
end;

function PurposeFromNid(Nid: Integer): TPurpose;
begin
  if Nid = 129 then
    Exit(PurposeServerAuth);
  if Nid = 130 then
    Exit(PurposeClientAuth);
  raise ESSLValueError.Create(Format(
    'unknown ASN.1 object nid: %d', [Nid]));
end;

function PurposeFromName(const Name: string): TPurpose;
begin
  if (Name = 'serverAuth') or
    (Name = 'TLS Web Server Authentication') or
    (Name = '1.3.6.1.5.5.7.3.1') then
    Exit(PurposeServerAuth);
  if (Name = 'clientAuth') or
    (Name = 'TLS Web Client Authentication') or
    (Name = '1.3.6.1.5.5.7.3.2') then
    Exit(PurposeClientAuth);
  raise ESSLValueError.Create(Format(
    'unknown ASN.1 object name: %s', [PythonReprStr(Name)]));
end;

function HexLowerW(V: UInt64): string;
const
  H: string = '0123456789abcdef';
var
  Tmp: string;
  Started: Boolean;
  I: Integer;
  D: Integer;
begin
  if V = 0 then
    Exit('0');
  Tmp := '';
  Started := False;
  for I := 15 downto 0 do
  begin
    D := Integer((V shr (I * 4)) and 15);
    if (D <> 0) or Started then
    begin
      Tmp := Tmp + H[D + 1];
      Started := True;
    end;
  end;
  Result := Tmp;
end;

constructor TSSLContext.Create(Protocol: Int64);
begin
  inherited Create;
  if (Protocol <> PROTOCOL_TLS) and
    (Protocol <> PROTOCOL_TLSv1) and
    (Protocol <> PROTOCOL_TLSv1_1) and
    (Protocol <> PROTOCOL_TLSv1_2) and
    (Protocol <> PROTOCOL_TLS_CLIENT) and
    (Protocol <> PROTOCOL_TLS_SERVER) then
    raise ESSLValueError.Create(Format(
      'invalid or unsupported protocol version %d',
      [Protocol]));
  FProtocol := Protocol;
  FOptions := SslDefaultOptions;
  FVerifyFlags := VERIFY_X509_TRUSTED_FIRST;
  if (Protocol = PROTOCOL_TLSv1) or
    (Protocol = PROTOCOL_TLSv1_1) or
    (Protocol = PROTOCOL_TLSv1_2) then
    FMinVersion := TLSVersion_MINIMUM_SUPPORTED
  else
    FMinVersion := TLSVersion_TLSv1_2;
  FMaxVersion := TLSVersion_MAXIMUM_SUPPORTED;
  FHncc := True;
  FKeylogFilename := '';
  FSniCallback := nil;
  if Protocol = PROTOCOL_TLS_CLIENT then
  begin
    FVerifyMode := CERT_REQUIRED;
    FCheckHostname := True;
  end
  else
  begin
    FVerifyMode := CERT_NONE;
    FCheckHostname := False;
  end;
  FNativeCtx := nil;
  EnsureNative;
end;

procedure TSSLContext.SetVerifyMode(V: Int64);
begin
  if (V <> CERT_NONE) and (V <> CERT_OPTIONAL) and
    (V <> CERT_REQUIRED) then
    raise ESSLValueError.Create(
      'invalid value for verify_mode');
  if (V = CERT_NONE) and FCheckHostname then
    raise ESSLValueError.Create(
      'Cannot set verify_mode to CERT_NONE when ' +
      'check_hostname is enabled.');
  FVerifyMode := V;
  ApplyNativeConfig;
end;

procedure TSSLContext.SetCheckHostname(V: Boolean);
begin
  if V then
    FVerifyMode := CERT_REQUIRED;
  FCheckHostname := V;
  ApplyNativeConfig;
end;

procedure TSSLContext.SetOptions(V: Int64);
begin
  if V < 0 then
    raise ESSLOverflowError.Create(
      'can''t convert negative int to unsigned');
  FOptions := V;
  ApplyNativeConfig;
end;

procedure TSSLContext.ValidateTlsVersion(V: Int64);
begin
  if (V = -2) or (V = -1) or
    ((V >= TLSVersion_SSLv3) and (V <= TLSVersion_TLSv1_3)) then
    Exit;
  raise ESSLValueError.Create(
    'Unsupported TLS/SSL version 0x' +
    HexLowerW(UInt64(UInt32(V))));
end;

procedure TSSLContext.SetMinimumVersion(V: Int64);
begin
  ValidateTlsVersion(V);
  if V = TLSVersion_SSLv3 then
    FOptions := FOptions and (not Int64(OP_NO_SSLv3));
  if V = TLSVersion_MAXIMUM_SUPPORTED then
    FMinVersion := TLSVersion_TLSv1_3
  else
    FMinVersion := V;
  ApplyNativeConfig;
end;

procedure TSSLContext.SetMaximumVersion(V: Int64);
begin
  ValidateTlsVersion(V);
  if V = TLSVersion_MINIMUM_SUPPORTED then
    FMaxVersion := TLSVersion_TLSv1
  else
    FMaxVersion := V;
  ApplyNativeConfig;
end;

{ ---- native context lifecycle ---- }

procedure TSSLContext.EnsureNative;
var
  Method: Pointer;
begin
  if FNativeCtx <> nil then
    Exit;
  if not EnsureBackend then
    Exit;
  Method := nil;
  if FProtocol = PROTOCOL_TLS_SERVER then
    Method := P_TLS_server_method()
  else if (FProtocol = PROTOCOL_TLS_CLIENT) then
    Method := P_TLS_client_method()
  else if P_TLS_method <> nil then
    Method := P_TLS_method()
  else
    Method := P_TLS_client_method();
  SslClearErrors;
  FNativeCtx := P_SSL_CTX_new(Method);
  if FNativeCtx = nil then
    raise ESSLError.Create(SslErrStringOr(
      'failed to create SSL context'));
  ApplyNativeConfig;
end;

procedure TSSLContext.ApplyNativeConfig;
var
  MinV, MaxV: Longint;
  Param: Pointer;
begin
  if FNativeCtx = nil then
    Exit;
  if @P_SSL_CTX_set_options <> nil then
    P_SSL_CTX_set_options(FNativeCtx, FOptions);
  if FMinVersion = TLSVersion_MINIMUM_SUPPORTED then
    MinV := 0
  else
    MinV := Longint(FMinVersion);
  if FMaxVersion = TLSVersion_MAXIMUM_SUPPORTED then
    MaxV := 0
  else
    MaxV := Longint(FMaxVersion);
  P_SSL_CTX_ctrl(FNativeCtx, 123, MinV, nil);
  P_SSL_CTX_ctrl(FNativeCtx, 124, MaxV, nil);
  P_SSL_CTX_set_verify(FNativeCtx,
    Longint(FVerifyMode), nil);
  if (@P_SSL_CTX_get0_param <> nil) and
    (@P_X509_VERIFY_PARAM_set_flags <> nil) then
  begin
    Param := P_SSL_CTX_get0_param(FNativeCtx);
    if Param <> nil then
    begin
      if @P_X509_VERIFY_PARAM_clear_flags <> nil then
        P_X509_VERIFY_PARAM_clear_flags(Param,
          UInt64($FFFFFFFFFFFFFFFF));
      P_X509_VERIFY_PARAM_set_flags(Param, FVerifyFlags);
    end;
  end;
end;

destructor TSSLContext.Destroy;
begin
  if FNativeCtx <> nil then
  begin
    P_SSL_CTX_free(FNativeCtx);
    FNativeCtx := nil;
  end;
  inherited Destroy;
end;

procedure TSSLContext.SetVerifyFlags(V: UInt64);
begin
  FVerifyFlags := V;
  ApplyNativeConfig;
end;

function PCharOrNilS(const S: string): PChar;
begin
  if S = '' then
    Result := nil
  else
    Result := PChar(S);
end;

procedure TSSLContext.LoadDefaultCerts(
  const Purpose: TPurpose);
begin
  if EnsureBackend then
  begin
    EnsureNative;
    if @P_SSL_CTX_set_default_verify_paths <> nil then
      P_SSL_CTX_set_default_verify_paths(FNativeCtx);
  end;
end;

procedure TSSLContext.SetDefaultVerifyPaths;
begin
  if EnsureBackend then
  begin
    EnsureNative;
    if @P_SSL_CTX_set_default_verify_paths <> nil then
      P_SSL_CTX_set_default_verify_paths(FNativeCtx);
  end;
end;

procedure TSSLContext.LoadVerifyLocations(
  const Cafile: string = '';
  const Capath: string = '';
  const Cadata: string = '');
begin
  if Cadata <> '' then
    raise ESSLError.Create(
      'cadata is not supported in this build');
  if not EnsureBackend then
    raise SslBackendError;
  EnsureNative;
  SslClearErrors;
  if P_SSL_CTX_load_verify_locations(FNativeCtx,
    PCharOrNilS(Cafile), PCharOrNilS(Capath)) <> 1 then
    raise ESSLError.Create(SslErrStringOr(
      'failed to load verify locations'));
end;

procedure TSSLContext.LoadCertChain(
  const Certfile: string;
  const Keyfile: string = '';
  const Password: string = '');
var
  KeyF: string;
begin
  if Password <> '' then
    raise ESSLError.Create(
      'password-protected keys are not supported in this build');
  if not EnsureBackend then
    raise SslBackendError;
  EnsureNative;
  SslClearErrors;
  if P_SSL_CTX_use_certificate_chain_file(FNativeCtx,
    PChar(Certfile)) <> 1 then
    raise ESSLError.Create(SslErrStringOr(
      'failed to load certificate'));
  KeyF := Keyfile;
  if KeyF = '' then
    KeyF := Certfile;
  if P_SSL_CTX_use_PrivateKey_file(FNativeCtx,
    PChar(KeyF), 1) <> 1 then
    raise ESSLError.Create(SslErrStringOr(
      'failed to load private key'));
  if P_SSL_CTX_check_private_key(FNativeCtx) <> 1 then
    raise ESSLError.Create(SslErrStringOr(
      'private key check failed'));
end;

procedure TSSLContext.SetCiphers(const Ciphers: string);
begin
  if not EnsureBackend then
    raise SslBackendError;
  EnsureNative;
  SslClearErrors;
  if P_SSL_CTX_set_cipher_list(FNativeCtx,
    PChar(Ciphers)) <> 1 then
    raise ESSLError.Create(SslErrStringOr(
      'No cipher can be selected'));
end;

procedure CheckProtosW(const Protocols: TStringArray;
  const What: string);
var
  I: Integer;
begin
  for I := 0 to High(Protocols) do
    if (System.Length(Protocols[I]) < 1) or
      (System.Length(Protocols[I]) > 255) then
      raise ESSLError.Create(What +
        ' protocols must be 1 to 255 in length');
end;

procedure TSSLContext.SetAlpnProtocols(
  const Protocols: TStringArray);
var
  Wire: TByteArray;
  I, J, P: Integer;
begin
  CheckProtosW(Protocols, 'ALPN');
  if (not EnsureBackend) or
    (@P_SSL_CTX_set_alpn_protos = nil) then
    raise SslBackendError;
  EnsureNative;
  Wire := nil;
  for I := 0 to High(Protocols) do
  begin
    J := System.Length(Wire);
    SetLength(Wire, J + System.Length(Protocols[I]) + 1);
    Wire[J] := Byte(System.Length(Protocols[I]));
    for P := 1 to System.Length(Protocols[I]) do
      Wire[J + P] := Byte(Protocols[I][P]);
  end;
  SslClearErrors;
  if P_SSL_CTX_set_alpn_protos(FNativeCtx,
    @Wire[0], System.Length(Wire)) <> 0 then
    raise ESSLError.Create(SslErrStringOr(
      'failed to set ALPN protocols'));
end;

procedure TSSLContext.SetServernameCallback(
  Callback: TServernameCallbackMethod);
begin
  FSniCallback := Callback;
end;

procedure TSSLContext.SetNpnProtocols(
  const Protocols: TStringArray);
begin
  CheckProtosW(Protocols, 'NPN');
  raise SslBackendError;
end;

{ ---- TSSLStream ---- }

constructor TSSLStream.CreateNative(SSLPtr: Pointer;
  Owner: TSSLContext; Fd: Longint; OwnFd: Boolean);
begin
  inherited Create;
  FSSL := SSLPtr;
  FOwnerCtx := Owner;
  FFd := Fd;
  FOwnFd := OwnFd;
end;

destructor TSSLStream.Destroy;
begin
  Shutdown;
  if FSSL <> nil then
  begin
    P_SSL_free(FSSL);
    FSSL := nil;
  end;
  if FOwnFd and (FFd >= 0) then
    c_closeS(FFd);
  inherited Destroy;
end;

procedure TSSLStream.Shutdown;
begin
  if FSSL <> nil then
    P_SSL_shutdown(FSSL);
end;

function TSSLStream.RaiseForError(Ret: Longint): Integer;
var
  ErrCode: Longint;
  Msg: string;
begin
  Result := 0;
  ErrCode := P_SSL_get_error(FSSL, Ret);
  case ErrCode of
    6: Exit(0);        { ZERO_RETURN: orderly EOF }
    2, 3: Exit(-2);    { WANT_READ / WANT_WRITE retry }
    5:
      begin
        Msg := SslErrString;
        if Msg = '' then
          Exit(0);
        raise ESSLSyscallError.Create(Msg);
      end;
  else
    raise ESSLError.Create(SslErrStringOr('SSL error'));
  end;
end;

function TSSLStream.Read(var Buffer;
  Count: LongInt): LongInt;
var
  Ret: Longint;
  R: Integer;
begin
  Result := 0;
  if Count <= 0 then
    Exit;
  while True do
  begin
    Ret := P_SSL_read(FSSL, @Buffer, Count);
    if Ret > 0 then
      Exit(Ret);
    R := RaiseForError(Ret);
    if R = 0 then
      Exit(0);
  end;
end;

function TSSLStream.Write(const Buffer;
  Count: LongInt): LongInt;
var
  Ret: Longint;
  R: Integer;
  Off: Integer;
begin
  Result := 0;
  Off := 0;
  while Off < Count do
  begin
    Ret := P_SSL_write(FSSL,
      Pointer(PtrUInt(@Buffer) + PtrUInt(Off)),
      Longint(Count - Off));
    if Ret > 0 then
    begin
      Inc(Off, Ret);
      Continue;
    end;
    R := RaiseForError(Ret);
    if R = 0 then
      Break;
  end;
  Result := Off;
end;

function TSSLStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  Result := 0;
  raise ESSLError.Create('cannot seek an SSL stream');
end;

function TSSLStream.GetVersion: string;
var
  P: PChar;
begin
  Result := '';
  if @P_SSL_get_version <> nil then
  begin
    P := P_SSL_get_version(FSSL);
    if P <> nil then
      Result := P;
  end;
end;

function TSSLStream.GetCipherName: string;
var
  P: PChar;
  Cipher: Pointer;
begin
  Result := '';
  if (@P_SSL_get_current_cipher <> nil) and
    (@P_SSL_CIPHER_get_name <> nil) then
  begin
    Cipher := Pointer(P_SSL_get_current_cipher(FSSL));
    if Cipher <> nil then
    begin
      P := P_SSL_CIPHER_get_name(Cipher);
      if P <> nil then
        Result := P;
    end;
  end
  else if @P_SSL_get_cipher_name <> nil then
  begin
    P := P_SSL_get_cipher_name(FSSL);
    if P <> nil then
      Result := P;
  end;
end;

function TSSLStream.GetVerifyResult: Int64;
begin
  Result := 0;
  if @P_SSL_get_verify_result <> nil then
    Result := P_SSL_get_verify_result(FSSL);
end;

function TSSLContext.WrapFd(Fd: Longint;
  ServerSide: Boolean = False;
  const ServerHostname: string = ''): TSSLStream;
var
  SSLPtr: Pointer;
  Ret: Longint;
  ErrCode: Longint;
  Msg: string;
begin
  Result := nil;
  if not EnsureBackend then
    raise SslBackendError;
  EnsureNative;
  SslClearErrors;
  SSLPtr := P_SSL_new(FNativeCtx);
  if SSLPtr = nil then
    raise ESSLError.Create(SslErrStringOr(
      'failed to create SSL object'));
  if P_SSL_set_fd(SSLPtr, Fd) <> 1 then
  begin
    Msg := SslErrStringOr('SSL_set_fd failed');
    P_SSL_free(SSLPtr);
    raise ESSLError.Create(Msg);
  end;
  if (not ServerSide) and (ServerHostname <> '') then
  begin
    P_SSL_ctrl(SSLPtr, 55, 0, PChar(ServerHostname));
    if FCheckHostname and (P_SSL_set1_host <> nil) then
      P_SSL_set1_host(SSLPtr, PChar(ServerHostname));
  end;
  if ServerSide then
    Ret := P_SSL_accept(SSLPtr)
  else
    Ret := P_SSL_connect(SSLPtr);
  if Ret <> 1 then
  begin
    ErrCode := P_SSL_get_error(SSLPtr, Ret);
    Msg := SslErrStringOr('SSL handshake failed');
    if (@P_SSL_get_verify_result <> nil) and
      (P_SSL_get_verify_result(SSLPtr) <> 0) then
    begin
      P_SSL_free(SSLPtr);
      raise ESSLCertificateError.Create(Msg);
    end;
    P_SSL_free(SSLPtr);
    case ErrCode of
      6: raise ESSLZeroReturnError.Create(Msg);
      5: raise ESSLSyscallError.Create(Msg);
    else
      raise ESSLError.Create(Msg);
    end;
  end;
  Result := TSSLStream.CreateNative(SSLPtr, Self, Fd, True);
end;


function TSSLContext.GetCaCerts: TStringArray;
begin
  Result := nil;
  raise SslBackendError;
end;

function TSSLContext.CertStoreStats: string;
begin
  Result := '';
  raise SslBackendError;
end;

function TSSLContext.WrapBio(Incoming, Outgoing: TStream;
  ServerSide: Boolean = False;
  const ServerHostname: string = ''): TStream;
begin
  Result := nil;
  raise SslBackendError;
end;

function c_getenvW(name: PChar): PChar;
  cdecl; external 'c' name 'getenv';

function LibcGetenvW(const Name: string): string;
var
  P: PChar;
begin
  P := c_getenvW(PChar(Name));
  if P = nil then
    Result := ''
  else
    Result := P;
end;

type
  TInAddrW = record
    SAddr: array[0..3] of Byte;
  end;

function c_inet_atonW(cp: PChar; inp: Pointer): Longint;
  cdecl; external 'c' name 'inet_aton';
function c_inet_ptonW(af: Longint; src: PChar;
  dst: Pointer): Longint;
  cdecl; external 'c' name 'inet_pton';

function BytesToStrW(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function StrToBytesW(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function InetPaton(const Ipname: string): TByteArray;
var
  Addr4: TInAddrW;
  Buf16: array[0..15] of Byte;
  NtoaStr: string;
  I: Integer;
begin
  Result := nil;
  FillChar(Addr4, System.SizeOf(Addr4), 0);
  if c_inet_atonW(PChar(Ipname), @Addr4) <> 0 then
  begin
    NtoaStr := IntToStr(Addr4.SAddr[0]) + '.' +
      IntToStr(Addr4.SAddr[1]) + '.' +
      IntToStr(Addr4.SAddr[2]) + '.' +
      IntToStr(Addr4.SAddr[3]);
    if NtoaStr <> Ipname then
      raise ESSLValueError.Create(Format(
        '%s is not a quad-dotted IPv4 address.',
        [PythonReprStr(Ipname)]));
    SetLength(Result, 4);
    for I := 0 to 3 do
      Result[I] := Addr4.SAddr[I];
    Exit;
  end;
  FillChar(Buf16, System.SizeOf(Buf16), 0);
{$IFDEF DARWIN}
  if c_inet_ptonW(30, PChar(Ipname), @Buf16) = 1 then
{$ELSE}
  if c_inet_ptonW(10, PChar(Ipname), @Buf16) = 1 then
{$ENDIF}
  begin
    SetLength(Result, 16);
    for I := 0 to 15 do
      Result[I] := Buf16[I];
    Exit;
  end;
  raise ESSLValueError.Create(Format(
    '%s is neither an IPv4 nor an IP6 address.',
    [PythonReprStr(Ipname)]));
end;

function BytesEqualW(const A, B: TByteArray): Boolean;
var
  I: Integer;
begin
  Result := False;
  if System.Length(A) <> System.Length(B) then
    Exit;
  for I := 0 to High(A) do
    if A[I] <> B[I] then
      Exit;
  Result := True;
end;

function LowerAsciiW(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function TrimRightWsW(const S: string): string;
var
  B: Integer;
begin
  B := System.Length(S);
  while (B >= 1) and (S[B] in [' ', #9, #10, #11, #12, #13]) do
    Dec(B);
  Result := Copy(S, 1, B);
end;

function DnsnameMatch(const Dn, Hostname: string): Boolean;
var
  Wildcards, P, Dot1, Dot2: Integer;
  Left, Rem: string;
begin
  if Dn = '' then
    Exit(False);
  Wildcards := 0;
  for P := 1 to System.Length(Dn) do
    if Dn[P] = '*' then
      Inc(Wildcards);
  if Wildcards = 0 then
    Exit(LowerAsciiW(Dn) = LowerAsciiW(Hostname));
  if Wildcards > 1 then
    raise ESSLCertificateError.Create(Format(
      'too many wildcards in certificate DNS name: %s.',
      [PythonReprStr(Dn)]));
  Dot1 := Pos('.', Dn);
  if Dot1 > 0 then
  begin
    Left := Copy(Dn, 1, Dot1 - 1);
    Rem := Copy(Dn, Dot1 + 1, System.Length(Dn) - Dot1);
  end
  else
  begin
    Left := Dn;
    Rem := '';
  end;
  if Dot1 = 0 then
  begin
    if Left = '*' then
      raise ESSLCertificateError.Create(Format(
        'sole wildcard without additional labels are not support: %s.',
        [PythonReprStr(Dn)]));
    raise ESSLCertificateError.Create(Format(
      'partial wildcards in leftmost label are not supported: %s.',
      [PythonReprStr(Dn)]));
  end;
  if Left <> '*' then
    raise ESSLCertificateError.Create(Format(
      'partial wildcards in leftmost label are not supported: %s.',
      [PythonReprStr(Dn)]));
  Dot2 := Pos('.', Hostname);
  if Dot2 > 0 then
    Left := Copy(Hostname, 1, Dot2 - 1)
  else
    Left := Hostname;
  if (Left = '') or (Dot2 = 0) then
    Exit(False);
  Rem := Copy(Hostname, Dot2 + 1,
    System.Length(Hostname) - Dot2);
  Result := LowerAsciiW(Copy(Dn, Dot1 + 1,
    System.Length(Dn) - Dot1)) = LowerAsciiW(Rem);
end;

function IpaddressMatch(const CertIpaddress: string;
  const HostIp: TByteArray): Boolean;
var
  Ip: TByteArray;
begin
  Ip := InetPaton(TrimRightWsW(CertIpaddress));
  Result := BytesEqualW(Ip, HostIp);
end;

function FileExistsW(const Path: string): Boolean;
begin
  Result := False;
  if Path = '' then
    Exit;
  try
    Result := SysUtils.FileExists(Path);
  except
    Result := False;
  end;
end;

function DirExistsW(const Path: string): Boolean;
begin
  Result := False;
  if Path = '' then
    Exit;
  try
    Result := SysUtils.DirectoryExists(Path);
  except
    Result := False;
  end;
end;

function GetDefaultVerifyPaths: TDefaultVerifyPaths;
var
  EnvCafile, EnvCapath: string;
begin
  Result.OpensslCafileEnv := 'SSL_CERT_FILE';
  Result.OpensslCafile :=
    '/opt/local/libexec/openssl3/etc/openssl/cert.pem';
  Result.OpensslCapathEnv := 'SSL_CERT_DIR';
  Result.OpensslCapath :=
    '/opt/local/libexec/openssl3/etc/openssl/certs';
  EnvCafile := LibcGetenvW(Result.OpensslCafileEnv);
  if EnvCafile <> '' then
    Result.Cafile := EnvCafile
  else
    Result.Cafile := Result.OpensslCafile;
  EnvCapath := LibcGetenvW(Result.OpensslCapathEnv);
  if EnvCapath <> '' then
    Result.Capath := EnvCapath
  else
    Result.Capath := Result.OpensslCapath;
  Result.HasCafile := FileExistsW(Result.Cafile);
  if not Result.HasCafile then
    Result.Cafile := '';
  Result.HasCapath := DirExistsW(Result.Capath);
  if not Result.HasCapath then
    Result.Capath := '';
end;

procedure ApplyKeylogEnv(Ctx: TSSLContext);
var
  V: string;
begin
  V := LibcGetenvW('SSLKEYLOGFILE');
  if V <> '' then
    Ctx.KeylogFilename := V;
end;

function CreateDefaultContext(const Purpose: TPurpose;
  const Cafile: string = '';
  const Capath: string = '';
  const Cadata: string = ''): TSSLContext;
begin
  if PurposeIsServerAuth(Purpose) then
  begin
    Result := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
    try
      Result.VerifyMode := CERT_REQUIRED;
      Result.CheckHostname := True;
    except
      Result.Free;
      raise;
    end;
  end
  else if PurposeIsClientAuth(Purpose) then
    Result := TSSLContext.Create(PROTOCOL_TLS_SERVER)
  else
    raise ESSLValueError.Create(Format(
      'unsupported purpose: %s', [PythonReprStr(Purpose.Oid)]));
  try
    if (Cafile <> '') or (Capath <> '') or (Cadata <> '') then
      Result.LoadVerifyLocations(Cafile, Capath, Cadata)
    else if Result.VerifyMode <> CERT_NONE then
      Result.LoadDefaultCerts(Purpose);
  except
    Result.Free;
    raise;
  end;
  ApplyKeylogEnv(Result);
end;

function CreateUnverifiedContext(Protocol: Int64;
  CertReqs: Int64;
  CheckHostname: Boolean;
  const Purpose: TPurpose;
  const Certfile: string;
  const Keyfile: string;
  const Cafile: string;
  const Capath: string;
  const Cadata: string): TSSLContext;
begin
  if PurposeIsServerAuth(Purpose) then
  begin
    if Protocol = -9999 then
      Protocol := PROTOCOL_TLS_CLIENT;
  end
  else if PurposeIsClientAuth(Purpose) then
  begin
    if Protocol = -9999 then
      Protocol := PROTOCOL_TLS_SERVER;
  end
  else
    raise ESSLValueError.Create(Format(
      'unsupported purpose: %s', [PythonReprStr(Purpose.Oid)]));
  Result := TSSLContext.Create(Protocol);
  try
    Result.CheckHostname := CheckHostname;
    if CertReqs <> -9999 then
      Result.VerifyMode := CertReqs;
    if CheckHostname then
      Result.CheckHostname := True;
    if (Keyfile <> '') and (Certfile = '') then
      raise ESSLValueError.Create('certfile must be specified');
    if (Certfile <> '') or (Keyfile <> '') then
      Result.LoadCertChain(Certfile, Keyfile);
    if (Cafile <> '') or (Capath <> '') or (Cadata <> '') then
      Result.LoadVerifyLocations(Cafile, Capath, Cadata)
    else if Result.VerifyMode <> CERT_NONE then
      Result.LoadDefaultCerts(Purpose);
  except
    Result.Free;
    raise;
  end;
  ApplyKeylogEnv(Result);
end;


function c_signalS(sig: Longint; handler: Pointer): Pointer;
  cdecl; external 'c' name 'signal';

initialization
  c_signalS(13, Pointer(1));

end.
