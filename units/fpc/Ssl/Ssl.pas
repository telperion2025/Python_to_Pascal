unit Ssl;

{ Ssl - Pascal port of CPython 3.12 Lib/ssl.py (subset).
  Configuration surface only: constants, exceptions,
  SSLContext attribute semantics (protocol defaults,
  verify_mode/check_hostname coupling, TLSVersion
  setters, options/verify_flags), create_default_context
  and _create_unverified_context logic, hostname/IP
  matching helpers, default verify path resolution.

  Deviations:
  - No TLS handshake backend (no _ssl/OpenSSL binding):
    WrapSocket/WrapBio/LoadCertChain/LoadVerifyLocations/
    SetCiphers/GetCaCerts/CertStoreStats raise ESSLError
    ('TLS backend not available in this build').
    LoadDefaultCerts/SetDefaultVerifyPaths are no-ops
    (verify paths are not actually loaded), which keeps
    create_default_context's observable attributes
    identical to CPython's.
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
    FSniCallback: TServernameCallbackMethod;
    procedure SetVerifyMode(V: Int64);
    procedure SetCheckHostname(V: Boolean);
    procedure SetOptions(V: Int64);
    procedure SetMinimumVersion(V: Int64);
    procedure SetMaximumVersion(V: Int64);
    procedure ValidateTlsVersion(V: Int64);
  public
    constructor Create(Protocol: Int64);
    property Protocol: Int64 read FProtocol;
    property VerifyMode: Int64
      read FVerifyMode write SetVerifyMode;
    property CheckHostname: Boolean
      read FCheckHostname write SetCheckHostname;
    property Options: Int64
      read FOptions write SetOptions;
    property VerifyFlags: UInt64
      read FVerifyFlags write FVerifyFlags;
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
    function WrapSocket(Sock: TStream;
      ServerSide: Boolean = False;
      const ServerHostname: string = ''): TStream;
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

implementation

uses
  StringX;

function SslBackendError: ESSLError;
begin
  Result := ESSLError.Create(
    'TLS backend not available in this build');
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
end;

procedure TSSLContext.SetCheckHostname(V: Boolean);
begin
  if V then
    FVerifyMode := CERT_REQUIRED;
  FCheckHostname := V;
end;

procedure TSSLContext.SetOptions(V: Int64);
begin
  if V < 0 then
    raise ESSLOverflowError.Create(
      'can''t convert negative int to unsigned');
  FOptions := V;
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
end;

procedure TSSLContext.SetMaximumVersion(V: Int64);
begin
  ValidateTlsVersion(V);
  if V = TLSVersion_MINIMUM_SUPPORTED then
    FMaxVersion := TLSVersion_TLSv1
  else
    FMaxVersion := V;
end;

procedure TSSLContext.LoadDefaultCerts(const Purpose: TPurpose);
begin
end;

procedure TSSLContext.SetDefaultVerifyPaths;
begin
end;

procedure TSSLContext.LoadVerifyLocations(const Cafile: string = '';
  const Capath: string = '';
  const Cadata: string = '');
begin
  raise SslBackendError;
end;

procedure TSSLContext.LoadCertChain(const Certfile: string;
  const Keyfile: string = '';
  const Password: string = '');
begin
  raise SslBackendError;
end;

procedure TSSLContext.SetCiphers(const Ciphers: string);
begin
  raise SslBackendError;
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
begin
  CheckProtosW(Protocols, 'ALPN');
  raise SslBackendError;
end;

procedure TSSLContext.SetNpnProtocols(
  const Protocols: TStringArray);
begin
  CheckProtosW(Protocols, 'NPN');
  raise SslBackendError;
end;

procedure TSSLContext.SetServernameCallback(
  Callback: TServernameCallbackMethod);
begin
  FSniCallback := Callback;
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

function TSSLContext.WrapSocket(Sock: TStream;
  ServerSide: Boolean = False;
  const ServerHostname: string = ''): TStream;
begin
  Result := nil;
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

end.
