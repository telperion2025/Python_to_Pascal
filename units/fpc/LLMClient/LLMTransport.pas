unit LLMTransport;

{ LLMTransport - the HTTP side of LLMClient: one POST whose answer is
  given to a sink piece by piece, as it comes from the network.
  ORIGINAL Pascal code, not a port.

  Two backends, because no single one works everywhere:

  - TLLMSocketTransport goes over HttpClient and Ssl, the ports of
    Python's http.client and ssl. Linux and Windows, the default there.
    Certificates are checked against the system's store, as in Python.
  - TLLMFclTransport goes over Free Pascal's own fphttpclient. The default
    on macOS and other systems, which SocketX does not cover; it can be
    used on Linux and Windows too. fphttpclient checks no certificates by
    itself, so this unit turns the check on (chain and host name) and
    needs a file of trusted certificates: CaFile, else the environment
    variable SSL_CERT_FILE, else the usual places of macOS and Linux.
    On macOS, OpenSSL is taken from Homebrew or MacPorts, never from the
    system, whose own copy may not be loaded.

  Every request has its own connection. Redirects are not followed, so
  that an API key never goes to another host. Proxies are not supported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

{$IF DEFINED(LINUX) OR DEFINED(WINDOWS)}{$DEFINE LLM_SOCKETX}{$ENDIF}

interface

uses
  SysUtils, Classes, PyTypes;

type
  { the ancestor of every exception of LLMTransport and LLMClient }
  ELLMError = class(Exception);
  { no connection, or it broke before the answer was complete }
  ELLMConnectionError = class(ELLMError);
  { nothing came for TimeoutSec seconds }
  ELLMTimeoutError = class(ELLMConnectionError);

  TLLMHttpRequest = record
    Url: string;
    HeaderNames, HeaderValues: TStringArray;
    Body: RawByteString;
    { the longest wait for the connection and for each piece }
    TimeoutSec: Double;
  end;

  { takes the answer }
  TLLMSink = class
  public
    { once, before any data }
    procedure Head(Status: Integer; const Names, Values: TStringArray);
      virtual; abstract;
    { a piece of the body; False ends the request }
    function Data(const Piece: RawByteString): Boolean; virtual; abstract;
  end;

  TLLMTransport = class
  private
    FCaFile: string;
  public
    { Send the request and pass on the answer, whatever its status. Raises
      ELLMConnectionError or ELLMTimeoutError; exceptions of the sink go
      through. }
    procedure Post(const Request: TLLMHttpRequest; Sink: TLLMSink);
      virtual; abstract;
    { trusted certificates (PEM) in place of the system's, for a server
      with a certificate of its own }
    property CaFile: string read FCaFile write FCaFile;
  end;

  {$IFDEF LLM_SOCKETX}
  TLLMSocketTransport = class(TLLMTransport)
  public
    procedure Post(const Request: TLLMHttpRequest; Sink: TLLMSink); override;
  end;
  {$ENDIF}

  TLLMFclTransport = class(TLLMTransport)
  public
    procedure Post(const Request: TLLMHttpRequest; Sink: TLLMSink); override;
  end;

{ the backend for this system; the caller frees it }
function DefaultTransport: TLLMTransport;

{ the value of a header, '' without it; the case of Name does not matter }
function HeaderValue(const Names, Values: TStringArray;
  const Name: string): string;

implementation

uses
  {$IFDEF LLM_SOCKETX}
  PyErrors, UrlParser, SocketX, Ssl, HttpClient,
  {$ENDIF}
  Math, dynlibs, ssockets, sslsockets, openssl, opensslsockets, fphttpclient;

function DefaultTransport: TLLMTransport;
begin
  {$IFDEF LLM_SOCKETX}
  Result := TLLMSocketTransport.Create;
  {$ELSE}
  Result := TLLMFclTransport.Create;
  {$ENDIF}
end;

function HeaderValue(const Names, Values: TStringArray;
  const Name: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if SameText(Names[I], Name) then
      Exit(Values[I]);
  Result := '';
end;

{ A line break in a header would start another one. }
procedure CheckHeaders(const Request: TLLMHttpRequest);
var
  I: Integer;
begin
  for I := 0 to High(Request.HeaderNames) do
    if (Pos(#10, Request.HeaderNames[I] + Request.HeaderValues[I]) > 0) or
      (Pos(#13, Request.HeaderNames[I] + Request.HeaderValues[I]) > 0) then
      raise ELLMError.Create('line break in the header ' +
        Trim(Request.HeaderNames[I]));
end;

{ ---- HttpClient ---- }

{$IFDEF LLM_SOCKETX}
procedure TLLMSocketTransport.Post(const Request: TLLMHttpRequest;
  Sink: TLLMSink);
var
  Parts: TSplitResult;
  Conn: THTTPConnection;
  Response: THTTPResponse;
  Context: TSSLContext;
  Headers: array of THTTPHeader;
  Names, Values: TStringArray;
  Path: string;
  Piece: TByteArray;
  Text: RawByteString;
  I: Integer;
  InSink: Boolean;
begin
  CheckHeaders(Request);
  Conn := nil;
  Response := nil;
  Context := nil;
  InSink := False;
  try
    try
      Parts := UrlParser.UrlSplit(Request.Url);
      Path := Parts.Path;
      if Path = '' then
        Path := '/';
      if Parts.Query <> '' then
        Path := Path + '?' + Parts.Query;
      if Parts.Scheme = 'https' then
      begin
        if CaFile <> '' then
          Context := Ssl.CreateDefaultContext(PurposeServerAuth, CaFile);
        Conn := THTTPSConnection.Create(Parts.Netloc, -1, Request.TimeoutSec,
          Context);
      end
      else if Parts.Scheme = 'http' then
        Conn := THTTPConnection.Create(Parts.Netloc, -1, Request.TimeoutSec)
      else
        raise ELLMError.Create('not an http or https address: ' +
          Request.Url);

      SetLength(Headers, Length(Request.HeaderNames));
      for I := 0 to High(Headers) do
        Headers[I] := HttpClient.Header(Request.HeaderNames[I],
          Request.HeaderValues[I]);
      Conn.Request('POST', Path, HttpClient.BytesBody(Request.Body), Headers);
      Response := Conn.GetResponse;
      Response.GetHeaderList(Names, Values);
      InSink := True;
      Sink.Head(Response.Status, Names, Values);
      InSink := False;
      repeat
        { read1: what is there, waiting only when nothing is }
        if not Response.TryRead1(65536, Piece) or (Length(Piece) = 0) then
          Break;
        SetString(Text, PAnsiChar(@Piece[0]), Length(Piece));
        InSink := True;
        if not Sink.Data(Text) then
          Break;
        InSink := False;
      until False;
    except
      on E: ELLMError do
        raise;
      on E: EPyTimeoutError do
        if InSink then
          raise
        else
          raise ELLMTimeoutError.CreateFmt('no answer from %s in %g seconds',
            [Parts.Netloc, Request.TimeoutSec]);
      on E: EPyError do
        if InSink then
          raise
        else
          raise ELLMConnectionError.CreateFmt('%s: %s', [Parts.Netloc,
            E.Message]);
    end;
  finally
    Response.Free;
    Conn.Free;
    Context.Free;
  end;
end;
{$ENDIF}

{ ---- fphttpclient ---- }

type
  { TLS with the certificate checked: OpenSSL compares the chain and the
    name during the handshake, before the request is sent }
  TCheckedHandler = class(TOpenSSLSocketHandler)
  protected
    function InitContext(NeedCertificate: Boolean): Boolean; override;
  public
    HostName: string;
  end;

  { fphttpclient writes the body here as it comes }
  TSinkStream = class(TStream)
  private
    FHttp: TFPHTTPClient;
    FSink: TLLMSink;
    FHeadDone: Boolean;
  public
    InSink: Boolean;
    { when the last piece came }
    LastTick: QWord;
    procedure Head;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

  TFclCall = class
  public
    CaFile, HostName: string;
    procedure MakeHandler(Sender: TObject; const UseSSL: Boolean;
      out AHandler: TSocketHandler);
  end;

  { ends a request from within Write }
  ESinkStop = class(Exception);

  TSetHost = function(Ssl: Pointer; Name: PAnsiChar): LongInt; cdecl;
  TGetParam = function(Ssl: Pointer): Pointer; cdecl;

const
  CaPlaces: array[0..4] of string = (
    '/etc/ssl/cert.pem',
    '/etc/ssl/certs/ca-certificates.crt',
    '/etc/pki/tls/certs/ca-bundle.crt',
    '/opt/homebrew/etc/openssl@3/cert.pem',
    '/usr/local/etc/openssl@3/cert.pem');

function IsAddress(const Host: string): Boolean;
var
  I: Integer;
begin
  Result := Host <> '';
  for I := 1 to Length(Host) do
    if not (Host[I] in ['0'..'9', '.']) then
      Exit(Pos(':', Host) > 0);
end;

function TCheckedHandler.InitContext(NeedCertificate: Boolean): Boolean;
var
  SetHost, SetIp: TSetHost;
  GetParam: TGetParam;
  Done: LongInt;
begin
  Result := inherited InitContext(NeedCertificate);
  if not Result then
    Exit;
  Done := 0;
  if IsAddress(HostName) then
  begin
    Pointer(GetParam) := GetProcedureAddress(SSLLibHandle, 'SSL_get0_param');
    Pointer(SetIp) := GetProcedureAddress(SSLUtilHandle,
      'X509_VERIFY_PARAM_set1_ip_asc');
    if Assigned(GetParam) and Assigned(SetIp) then
      Done := SetIp(GetParam(SSL.FSSL), PAnsiChar(HostName));
  end
  else
  begin
    Pointer(SetHost) := GetProcedureAddress(SSLLibHandle, 'SSL_set1_host');
    if Assigned(SetHost) then
      Done := SetHost(SSL.FSSL, PAnsiChar(HostName));
  end;
  if Done <> 1 then
    raise ELLMConnectionError.Create(
      'this OpenSSL cannot check host names; 1.1.0 or later is needed');
end;

procedure TFclCall.MakeHandler(Sender: TObject; const UseSSL: Boolean;
  out AHandler: TSocketHandler);
var
  Handler: TCheckedHandler;
begin
  AHandler := nil;
  if not UseSSL then
    Exit;
  Handler := TCheckedHandler.Create;
  Handler.HostName := HostName;
  Handler.VerifyPeerCert := True;
  Handler.CertificateData.CertCA.FileName := CaFile;
  AHandler := Handler;
end;

procedure TSinkStream.Head;
var
  Names, Values: TStringArray;
  I, Colon, N: Integer;
  Line: string;
begin
  if FHeadDone then
    Exit;
  FHeadDone := True;
  Names := nil;
  Values := nil;
  SetLength(Names, FHttp.ResponseHeaders.Count);
  SetLength(Values, FHttp.ResponseHeaders.Count);
  N := 0;
  for I := 0 to FHttp.ResponseHeaders.Count - 1 do
  begin
    Line := FHttp.ResponseHeaders[I];
    Colon := Pos(':', Line);
    if Colon = 0 then
      Continue;
    Names[N] := Trim(Copy(Line, 1, Colon - 1));
    Values[N] := Trim(Copy(Line, Colon + 1, Length(Line)));
    Inc(N);
  end;
  SetLength(Names, N);
  SetLength(Values, N);
  InSink := True;
  FSink.Head(FHttp.ResponseStatusCode, Names, Values);
  InSink := False;
end;

function TSinkStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := 0;
end;

function TSinkStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := 0;
end;

function TSinkStream.Write(const Buffer; Count: LongInt): LongInt;
var
  Piece: RawByteString;
begin
  Head;
  SetString(Piece, PAnsiChar(@Buffer), Count);
  InSink := True;
  if not FSink.Data(Piece) then
    raise ESinkStop.Create('');
  InSink := False;
  LastTick := GetTickCount64;
  Result := Count;
end;

{$IF DEFINED(UNIX) AND NOT DEFINED(DARWIN)}
{ Free Pascal 3.2.2 does not know OpenSSL 3; it takes the place of the last
  version in the list, 0.9.x. }
procedure FindOpenSsl;
begin
  if not openssl.IsSSLloaded then
    openssl.DLLVersions[High(openssl.DLLVersions)] := '.3';
end;
{$ENDIF}

{$IFDEF DARWIN}
{ macOS stops a program that loads the system's libssl without a version. }
procedure FindOpenSsl;
const
  Places: array[0..4] of string = ('/opt/homebrew/opt/openssl@3/lib/',
    '/usr/local/opt/openssl@3/lib/', '/opt/homebrew/lib/', '/usr/local/lib/',
    '/opt/local/lib/');
var
  I: Integer;
begin
  if openssl.IsSSLloaded or (Pos('/', openssl.DLLSSLName) > 0) then
    Exit;
  for I := 0 to High(Places) do
    if FileExists(Places[I] + 'libssl.dylib') and
      FileExists(Places[I] + 'libcrypto.dylib') then
    begin
      openssl.DLLSSLName := Places[I] + 'libssl';
      openssl.DLLUtilName := Places[I] + 'libcrypto';
      Exit;
    end;
  raise ELLMConnectionError.Create('https needs OpenSSL, which was not ' +
    'found; "brew install openssl@3" installs it');
end;
{$ENDIF}

function UrlHost(const Url: string): string;
var
  P: Integer;
begin
  Result := Copy(Url, Pos('://', Url) + 3, Length(Url));
  P := 1;
  while (P <= Length(Result)) and not (Result[P] in ['/', '?', '#']) do
    Inc(P);
  SetLength(Result, P - 1);
  P := LastDelimiter('@', Result);
  Delete(Result, 1, P);
  P := LastDelimiter(':', Result);
  if (P > 0) and (P > LastDelimiter(']', Result)) then
    SetLength(Result, P - 1);
end;

procedure TLLMFclTransport.Post(const Request: TLLMHttpRequest;
  Sink: TLLMSink);
var
  Http: TFPHTTPClient;
  Call: TFclCall;
  Body: TStringStream;
  Answer: TSinkStream;
  I: Integer;
  Text: string;
begin
  CheckHeaders(Request);
  Call := TFclCall.Create;
  Http := TFPHTTPClient.Create(nil);
  Body := TStringStream.Create(Request.Body);
  Answer := TSinkStream.Create;
  Answer.LastTick := GetTickCount64;
  try
    try
      if SameText(Copy(Request.Url, 1, 8), 'https://') then
      begin
        Call.HostName := UrlHost(Request.Url);
        Call.CaFile := CaFile;
        if Call.CaFile = '' then
          Call.CaFile := GetEnvironmentVariable('SSL_CERT_FILE');
        for I := 0 to High(CaPlaces) do
          if (Call.CaFile = '') and FileExists(CaPlaces[I]) then
            Call.CaFile := CaPlaces[I];
        if not FileExists(Call.CaFile) then
          raise ELLMConnectionError.Create('no file of trusted ' +
            'certificates found; set CaFile or SSL_CERT_FILE');
        {$IFDEF UNIX}
        FindOpenSsl;
        {$ENDIF}
      end
      else if not SameText(Copy(Request.Url, 1, 7), 'http://') then
        raise ELLMError.Create('not an http or https address: ' +
          Request.Url);
      Answer.FHttp := Http;
      Answer.FSink := Sink;
      Http.OnGetSocketHandler := @Call.MakeHandler;
      Http.AllowRedirect := False;
      { the FCL waits whole seconds for a connection and drops the rest, so
        that half a second would be no wait at all }
      Http.ConnectTimeout := Ceil(Request.TimeoutSec) * 1000;
      Http.IOTimeout := Round(Request.TimeoutSec * 1000);
      for I := 0 to High(Request.HeaderNames) do
        Http.AddHeader(Request.HeaderNames[I], Request.HeaderValues[I]);
      Http.RequestBody := Body;
      Http.HTTPMethod('POST', Request.Url, Answer, []);
      if Http.ResponseStatusCode = 0 then
        raise ELLMConnectionError.Create(UrlHost(Request.Url) +
          ': the connection was closed without an answer');
      { an answer without a body }
      Answer.Head;
    except
      on E: ESinkStop do
        ;
      on E: ELLMError do
        raise;
      on E: Exception do
      begin
        if Answer.InSink then
          raise;
        { a timeout while reading is an ordinary read error here }
        if ((E is ESocketError) and
          (ESocketError(E).Code = seConnectTimeOut)) or
          (GetTickCount64 - Answer.LastTick >= Request.TimeoutSec * 1000) then
          raise ELLMTimeoutError.CreateFmt('no answer from %s in %g seconds',
            [UrlHost(Request.Url), Request.TimeoutSec]);
        Text := E.Message;
        raise ELLMConnectionError.CreateFmt('%s: %s', [UrlHost(Request.Url),
          Text]);
      end;
    end;
  finally
    Answer.Free;
    Body.Free;
    Http.Free;
    Call.Free;
  end;
end;

end.
