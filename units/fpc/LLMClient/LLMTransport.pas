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
  { the first one with that name }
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
  { all nil first, so that finally can free whatever was made }
  Response := nil;
  Context := nil;
  { whether an exception comes from the sink; it then goes out unchanged }
  InSink := False;
  try
    try
      Parts := UrlParser.UrlSplit(Request.Url);
      { the request line needs a path, and the query belongs to it }
      Path := Parts.Path;
      if Path = '' then
        Path := '/';
      if Parts.Query <> '' then
        Path := Path + '?' + Parts.Query;
      if Parts.Scheme = 'https' then
      begin
        { without a file the connection takes the certificates of the system }
        if CaFile <> '' then
          Context := Ssl.CreateDefaultContext(PurposeServerAuth, CaFile);
        Conn := THTTPSConnection.Create(Parts.Netloc, -1, Request.TimeoutSec,
          { -1: the port is in the address, or is the usual one }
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
      { the sink sees the status before any part of the body }
      Sink.Head(Response.Status, Names, Values);
      InSink := False;
      repeat
        { read1: what is there, waiting only when nothing is }
        if not Response.TryRead1(65536, Piece) or (Length(Piece) = 0) then
          Break;
        SetString(Text, PAnsiChar(@Piece[0]), Length(Piece));
        InSink := True;
        { the sink has what it wants; the rest is not read }
        if not Sink.Data(Text) then
          Break;
        InSink := False;
      until False;
    except
      on E: ELLMError do
        raise;
      { a timeout is told apart from other errors, because it is not tried
        again }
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
    { the response first: it reads from the connection }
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
    { only digits and points: an IPv4 address; a colon can only be in IPv6 }
    if not (Host[I] in ['0'..'9', '.']) then
      Exit(Pos(':', Host) > 0);
end;

function TCheckedHandler.InitContext(NeedCertificate: Boolean): Boolean;
var
  SetHost, SetIp: TSetHost;
  GetParam: TGetParam;
  Done: LongInt;
begin
  { the context is ready here, and the handshake has not begun }
  Result := inherited InitContext(NeedCertificate);
  if not Result then
    Exit;
  Done := 0;
  { a certificate names addresses in another field than host names, and
    OpenSSL has another function for them }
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
  { no quiet way on without the check: anybody with a valid certificate could
    pose as the server }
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
    { nil: fphttpclient takes its plain socket }
    Exit;
  Handler := TCheckedHandler.Create;
  Handler.HostName := HostName;
  { without this the FCL accepts every certificate }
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
  { only once, before the first piece of the body or, without a body, at the
    end }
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
    { a line without a colon is no header }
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
  { the headers are complete when the first piece comes }
  Head;
  SetString(Piece, PAnsiChar(@Buffer), Count);
  InSink := True;
  { fphttpclient has no other way to end a request early }
  if not FSink.Data(Piece) then
    raise ESinkStop.Create('');
  InSink := False;
  { the time to the next piece counts from here }
  LastTick := GetTickCount64;
  Result := Count;
end;

{$IF DEFINED(UNIX) AND NOT DEFINED(DARWIN)}
{ Free Pascal 3.2.2 does not know OpenSSL 3; it takes the place of the last
  version in the list, 0.9.x. }
procedure FindOpenSsl;
begin
  { only while the library is not loaded; later it would change nothing }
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
  { loaded already, or the program chose a library itself }
  if openssl.IsSSLloaded or (Pos('/', openssl.DLLSSLName) > 0) then
    Exit;
  { both files have to be in the same place }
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
  { the part after :// up to the path }
  Result := Copy(Url, Pos('://', Url) + 3, Length(Url));
  P := 1;
  while (P <= Length(Result)) and not (Result[P] in ['/', '?', '#']) do
    Inc(P);
  SetLength(Result, P - 1);
  { without a user name and a password in front }
  P := LastDelimiter('@', Result);
  Delete(Result, 1, P);
  { a colon inside of [ ] belongs to an IPv6 address and not to a port }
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
    { the outer block frees, the inner one turns exceptions into those of this
      unit }
    try
      if SameText(Copy(Request.Url, 1, 8), 'https://') then
      begin
        Call.HostName := UrlHost(Request.Url);
        Call.CaFile := CaFile;
        { first the file of the caller, then the environment, then the usual
          places }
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
      { an API does not redirect; following one could take the key to another
        server }
      Http.AllowRedirect := False;
      { the FCL waits whole seconds for a connection and drops the rest, so
        that half a second would be no wait at all }
      Http.ConnectTimeout := Ceil(Request.TimeoutSec) * 1000;
      Http.IOTimeout := Round(Request.TimeoutSec * 1000);
      for I := 0 to High(Request.HeaderNames) do
        Http.AddHeader(Request.HeaderNames[I], Request.HeaderValues[I]);
      Http.RequestBody := Body;
      { no list of allowed codes: every status goes to the sink }
      Http.HTTPMethod('POST', Request.Url, Answer, []);
      if Http.ResponseStatusCode = 0 then
        raise ELLMConnectionError.Create(UrlHost(Request.Url) +
          ': the connection was closed without an answer');
      { an answer without a body }
      Answer.Head;
    except
      { the sink had enough: this is a normal end }
      on E: ESinkStop do
        ;
      on E: ELLMError do
        raise;
      on E: Exception do
      begin
        { an exception of the sink or of the program goes out as it is }
        if Answer.InSink then
          raise;
        { a timeout while reading is an ordinary read error here }
        if ((E is ESocketError) and
          (ESocketError(E).Code = seConnectTimeOut)) or
          { the only sign of a timeout is that the last piece came that long
            ago }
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
