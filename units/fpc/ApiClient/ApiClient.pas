unit ApiClient;

{ ApiClient - a client for web APIs: an address, a login and JSON.

    Api := TApiClient.Create('https://api.example.com/v1');
    try
      Api.UseBasic('admin', 'secret');
      Reply := Api.Get('/devices');
      if Reply.Ok then
        WriteLn(Length(Reply.Json.Items));
    finally
      Api.Free;
    end;

  Covers what the books "Python for Security and Networking" and "Mastering
  Python Networking" do with requests and requests-oauthlib: a session with
  headers, a proxy, and the logins of the unit WebAuth. It is written in
  Pascal on top of UrlRequest, not translated.

  Notes:
  - A status such as 404 is no exception; look at Ok, or call Check. No
    connection at all raises EURLError of UrlRequest.
  - The login goes only to the server of the base address, and is not sent
    along when a server redirects to another place. Without a base address
    every request gets it.
  - With OAuth 2 a token that has run out is renewed before a request, by
    its refresh token or, for UseClientCredentials, by a new login.
  - Digest: the first request is refused by the server on purpose, and is
    sent again with the answer.
  - One client belongs to one thread.
  - Not here: cookies, streams, files in forms, and compressed answers,
    which are not asked for. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, UrlParser, UrlRequest, HttpClient, Ssl, WebAuth;

type
  { a request that the server did not carry out }
  EApiError = class(Exception)
  public
    Status: Integer;
    { what the server wrote }
    Body: string;
  end;

  TApiReply = record
    Status: Integer;
    { the words after it, such as Not Found }
    Reason: string;
    { after redirects }
    Url: string;
    Headers: TFields;
    { the bytes as they came }
    Text: string;
    { 200 to 299 }
    function Ok: Boolean;
    function Json: TJsonValue;
    { raises EApiError unless Ok }
    procedure Check;
  end;

  TApiClient = class
  private type
    TLogin = (NoLogin, WithBasic, WithBearer, WithDigest, WithOAuth1,
      WithOAuth2, WithAws);
  private
    FBase: string;
    FOpener: TOpenerDirector;
    FContext: TSSLContext;
    FProxy: string;
    FLogin: TLogin;
    FFixed: string;
    FDigest: TDigestAuth;
    FOAuth1: TOAuth1;
    FToken: TOAuth2Token;
    FTokenUrl, FClientId, FClientSecret: string;
    FScope: TStringArray;
    FOwnLogin: Boolean;
    FAws: TAwsKeys;
    FRegion, FService: string;
    procedure Forget;
    procedure DropOpener;
    procedure SetProxy(const Value: string);
    procedure SetContext(Value: TSSLContext);
    function Opener: TOpenerDirector;
    function FullUrl(const Path: string): string;
    function Trusted(const Url: string): Boolean;
    procedure Renew;
    function Once(const Method, Url, Body: string; const Head, Login:
      TFields): TApiReply;
    function LoginFor(const Method, Url, Body, ContentType: string):
      TFields;
  public
    { sent with every request }
    Headers: TFields;
    { seconds }
    Timeout: Double;
    constructor Create(const BaseUrl: string = '');
    destructor Destroy; override;

    { ---- who is asking ---- }
    procedure UseNoLogin;
    procedure UseBasic(const User, Password: string);
    procedure UseBearer(const Token: string);
    procedure UseDigest(const User, Password: string);
    procedure UseOAuth1(const Auth: TOAuth1);
    { a token that a user has agreed to. With the address of the token
      endpoint it can be renewed; look at Token afterwards to keep it }
    procedure UseToken(const AToken: TOAuth2Token;
      const TokenUrl: string = ''; const ClientId: string = '';
      const ClientSecret: string = '');
    { the program itself logs in, at the first request }
    procedure UseClientCredentials(const TokenUrl, ClientId, ClientSecret:
      string; const Scope: TStringArray = nil);
    procedure UseAws(const Keys: TAwsKeys; const Region, Service: string);
    { asks a token endpoint with a form of WebAuth, such as CodeForm, and
      uses the token from now on }
    function FetchToken(const TokenUrl: string; const Form: TFields;
      const ClientId: string = ''; const ClientSecret: string = ''):
      TOAuth2Token;

    { ---- requests ---- }
    { Path is added to the base address, or is a whole address }
    function Send(const Method, Path: string; const Body: string = '';
      const ContentType: string = ''): TApiReply;
    function Get(const Path: string): TApiReply;
    { with ?a=1&b=2 }
    function Get(const Path: string; const Query: TFields): TApiReply;
    function Delete(const Path: string): TApiReply;
    function PostJson(const Path: string; const Value: TJsonValue):
      TApiReply;
    function PutJson(const Path: string; const Value: TJsonValue):
      TApiReply;
    function PatchJson(const Path: string; const Value: TJsonValue):
      TApiReply;
    function PostForm(const Path: string; const Form: TFields): TApiReply;
    { a value on each line, as Elasticsearch takes them at /_bulk }
    function PostLines(const Path: string; const Values: array of
      TJsonValue): TApiReply;

    property BaseUrl: string read FBase;
    { host:port, or 'none' for no proxy; '' for that of the environment }
    property Proxy: string read FProxy write SetProxy;
    { for https; stays the caller's. nil for the default, which checks the
      certificate }
    property Context: TSSLContext read FContext write SetContext;
    property Token: TOAuth2Token read FToken;
  end;

{ a record of names and values: Fields(['q', 'router', 'size', '10']) }
function Fields(const NamesAndValues: array of string): TFields;

implementation

function Fields(const NamesAndValues: array of string): TFields;
var
  I: Integer;
begin
  if Odd(Length(NamesAndValues)) then
    raise EApiError.Create('a name without a value');
  Result.Names := nil;
  Result.Values := nil;
  for I := 0 to Length(NamesAndValues) div 2 - 1 do
    Result.Add(NamesAndValues[2 * I], NamesAndValues[2 * I + 1]);
end;

function StartsText(const Start, S: string): Boolean;
begin
  Result := SameText(Copy(S, 1, Length(Start)), Start);
end;

function IsWhole(const Url: string): Boolean;
begin
  Result := StartsText('http://', Url) or StartsText('https://', Url);
end;

{ scheme and server, as in https://host:8443 }
function OriginOf(const Url: string): string;
var
  P, Q: Integer;
begin
  P := Pos('://', Url);
  if P = 0 then
    Exit('');
  Q := P + 3;
  while (Q <= Length(Url)) and not (Url[Q] in ['/', '?', '#']) do
    Inc(Q);
  Result := LowerCase(Copy(Url, 1, Q - 1));
  if StartsText('http://', Result) and
    (Copy(Result, Length(Result) - 2, 3) = ':80') then
    SetLength(Result, Length(Result) - 3)
  else if StartsText('https://', Result) and
    (Copy(Result, Length(Result) - 3, 4) = ':443') then
    SetLength(Result, Length(Result) - 4);
end;

{ path and query }
function TargetOf(const Url: string): string;
var
  P: Integer;
begin
  P := Pos('://', Url) + 3;
  while (P <= Length(Url)) and not (Url[P] in ['/', '?', '#']) do
    Inc(P);
  Result := Copy(Url, P, Length(Url));
  P := Pos('#', Result);
  if P > 0 then
    SetLength(Result, P - 1);
  if (Result = '') or (Result[1] <> '/') then
    Result := '/' + Result;
end;

{ ---- TApiReply ---- }

{ inside the record, Json is its method }
function Parsed(const Text: string): TJsonValue;
begin
  Result := Json.JsonParse(Text);
end;

function TApiReply.Ok: Boolean;
begin
  Result := (Status >= 200) and (Status < 300);
end;

function TApiReply.Json: TJsonValue;
begin
  Result := Parsed(Text);
end;

procedure TApiReply.Check;
var
  E: EApiError;
begin
  if Ok then
    Exit;
  E := EApiError.CreateFmt('%d %s for %s', [Status, Reason, Url]);
  E.Status := Status;
  E.Body := Text;
  raise E;
end;

{ ---- TApiClient ---- }

constructor TApiClient.Create(const BaseUrl: string);
begin
  inherited Create;
  if (BaseUrl <> '') and not IsWhole(BaseUrl) then
    raise EApiError.Create('not an address of http or https: ' + BaseUrl);
  FBase := BaseUrl;
  while (FBase <> '') and (FBase[Length(FBase)] = '/') do
    SetLength(FBase, Length(FBase) - 1);
  Timeout := 30;
end;

destructor TApiClient.Destroy;
begin
  DropOpener;
  FDigest.Free;
  inherited Destroy;
end;

procedure TApiClient.DropOpener;
begin
  FreeAndNil(FOpener);
end;

procedure TApiClient.SetProxy(const Value: string);
begin
  FProxy := Value;
  DropOpener;
end;

procedure TApiClient.SetContext(Value: TSSLContext);
begin
  FContext := Value;
  DropOpener;
end;

function TApiClient.Opener: TOpenerDirector;
var
  Proxies: TUrlDict;
  Handlers: array of TBaseHandler;
begin
  if FOpener = nil then
  begin
    Handlers := nil;
    if FContext <> nil then
      Insert(THTTPSHandler.Create(FContext), Handlers, 0);
    if FProxy <> '' then
    begin
      Proxies := Default(TUrlDict);
      if FProxy <> 'none' then
      begin
        if Pos('://', FProxy) > 0 then
          Proxies.SetItem('http', FProxy)
        else
          Proxies.SetItem('http', 'http://' + FProxy);
        Proxies.SetItem('https', Proxies.Get('http'));
      end;
      Insert(TProxyHandler.Create(Proxies), Handlers, 0);
    end;
    FOpener := UrlRequest.BuildOpener(Handlers);
  end;
  Result := FOpener;
end;

function TApiClient.FullUrl(const Path: string): string;
begin
  if IsWhole(Path) then
    Exit(Path);
  if FBase = '' then
    raise EApiError.Create('no base address for ' + Path);
  if (Path = '') or (Path[1] in ['/', '?']) then
    Result := FBase + Path
  else
    Result := FBase + '/' + Path;
end;

function TApiClient.Trusted(const Url: string): Boolean;
begin
  Result := (FBase = '') or (OriginOf(FBase) = OriginOf(Url));
end;

procedure TApiClient.Forget;
begin
  FLogin := NoLogin;
  FFixed := '';
  FreeAndNil(FDigest);
  FToken := Default(TOAuth2Token);
  FTokenUrl := '';
  FClientId := '';
  FClientSecret := '';
  FScope := nil;
  FOwnLogin := False;
end;

procedure TApiClient.UseNoLogin;
begin
  Forget;
end;

procedure TApiClient.UseBasic(const User, Password: string);
begin
  Forget;
  FFixed := WebAuth.BasicAuth(User, Password);
  FLogin := WithBasic;
end;

procedure TApiClient.UseBearer(const Token: string);
begin
  Forget;
  FFixed := WebAuth.BearerAuth(Token);
  FLogin := WithBearer;
end;

procedure TApiClient.UseDigest(const User, Password: string);
begin
  Forget;
  FDigest := TDigestAuth.Create(User, Password);
  FLogin := WithDigest;
end;

procedure TApiClient.UseOAuth1(const Auth: TOAuth1);
begin
  Forget;
  FOAuth1 := Auth;
  FLogin := WithOAuth1;
end;

procedure TApiClient.UseToken(const AToken: TOAuth2Token;
  const TokenUrl, ClientId, ClientSecret: string);
var
  Keep: TOAuth2Token;
begin
  Keep := AToken;
  Forget;
  FToken := Keep;
  FTokenUrl := TokenUrl;
  FClientId := ClientId;
  FClientSecret := ClientSecret;
  FLogin := WithOAuth2;
end;

procedure TApiClient.UseClientCredentials(const TokenUrl, ClientId,
  ClientSecret: string; const Scope: TStringArray);
begin
  Forget;
  FTokenUrl := TokenUrl;
  FClientId := ClientId;
  FClientSecret := ClientSecret;
  FScope := Copy(Scope);
  FOwnLogin := True;
  FLogin := WithOAuth2;
end;

procedure TApiClient.UseAws(const Keys: TAwsKeys; const Region, Service:
  string);
begin
  Forget;
  FAws := Keys;
  FRegion := Region;
  FService := Service;
  FLogin := WithAws;
end;

function TApiClient.FetchToken(const TokenUrl: string; const Form: TFields;
  const ClientId, ClientSecret: string): TOAuth2Token;
var
  Head, Login: TFields;
  Reply: TApiReply;
begin
  Head := Fields(['Accept', 'application/json',
    'Content-Type', 'application/x-www-form-urlencoded']);
  Login := Default(TFields);
  if ClientSecret <> '' then
    Login.Add('Authorization', WebAuth.BasicAuth(ClientId, ClientSecret));
  Reply := Once('POST', FullUrl(TokenUrl), Form.Encoded, Head, Login);
  if Reply.Status >= 500 then
    Reply.Check;
  try
    Result := WebAuth.ReadToken(Reply.Text);
  except
    on EOAuth2 do
      raise;
    on Exception do
    begin
      Reply.Check;
      raise;
    end;
  end;
  if FLogin <> WithOAuth2 then
    UseToken(Result, TokenUrl, ClientId, ClientSecret)
  else
    FToken := Result;
end;

procedure TApiClient.Renew;
var
  Old: string;
  Form: TFields;
begin
  if (FToken.AccessToken <> '') and not FToken.Expired(10) then
    Exit;
  if FTokenUrl = '' then
    Exit;
  Old := FToken.RefreshToken;
  if FOwnLogin then
    Form := WebAuth.ClientCredentialsForm(FScope)
  else if Old <> '' then
  begin
    Form := WebAuth.RefreshForm(Old);
    if FClientSecret = '' then
      Form.Add('client_id', FClientId);
  end
  else
    Exit;
  FetchToken(FTokenUrl, Form, FClientId, FClientSecret);
  if FToken.RefreshToken = '' then
    FToken.RefreshToken := Old;
end;

{ one request, without a second try }
function TApiClient.Once(const Method, Url, Body: string; const Head, Login:
  TFields): TApiReply;

  procedure TakeFrom(Resp: TUrlResponse);
  var
    I: Integer;
    Data: TByteArray;
  begin
    Result.Status := Resp.Code;
    Result.Reason := Resp.Msg;
    Result.Url := Resp.Url;
    if Resp.Headers <> nil then
      for I := 0 to Resp.Headers.Count - 1 do
        Result.Headers.Add(Resp.Headers.NameAt(I), Resp.Headers.ValueAt(I));
    Data := Resp.Read;
    SetLength(Result.Text, Length(Data));
    if Data <> nil then
      Move(Data[0], Result.Text[1], Length(Data));
  end;

var
  Req: TUrlRequest;
  Resp: TUrlResponse;
  I: Integer;
begin
  Result := Default(TApiReply);
  Req := TUrlRequest.Create(Url, Method);
  try
    if (Body <> '') or (Method = 'POST') or (Method = 'PUT') or
      (Method = 'PATCH') then
      Req.Data := HttpClient.BytesBody(Body);
    for I := 0 to Headers.Count - 1 do
      Req.AddHeader(Headers.Names[I], Headers.Values[I]);
    for I := 0 to Head.Count - 1 do
      Req.AddHeader(Head.Names[I], Head.Values[I]);
    for I := 0 to Login.Count - 1 do
      Req.AddUnredirectedHeader(Login.Names[I], Login.Values[I]);
    try
      Resp := Opener.Open(Req, Timeout);
      try
        TakeFrom(Resp);
      finally
        Resp.Free;
      end;
    except
      on E: EHTTPError do
      begin
        TakeFrom(E.Fp);
        Result.Status := E.Code;
        Result.Reason := E.Msg;
        if Result.Url = '' then
          Result.Url := E.Url;
      end;
    end;
  finally
    Req.Free;
  end;
end;

function TApiClient.LoginFor(const Method, Url, Body, ContentType: string):
  TFields;
var
  Form: TFields;
begin
  Result := Default(TFields);
  case FLogin of
    WithBasic, WithBearer:
      Result.Add('Authorization', FFixed);
    WithDigest:
      if FDigest.Ready then
        Result.Add('Authorization', FDigest.Header(Method, TargetOf(Url)));
    WithOAuth1:
      begin
        Form := Default(TFields);
        if StartsText('application/x-www-form-urlencoded', ContentType) then
          Form := WebAuth.ReadForm(Body);
        Result.Add('Authorization',
          WebAuth.OAuth1Header(FOAuth1, Method, Url, Form));
      end;
    WithOAuth2:
      begin
        Renew;
        Result.Add('Authorization', FToken.Header);
      end;
    WithAws:
      begin
        Form := Default(TFields);
        if ContentType <> '' then
          Form.Add('Content-Type', ContentType);
        if Headers.Has('X-Amz-Target') then
          Form.Add('X-Amz-Target', Headers.Get('X-Amz-Target'));
        Result := WebAuth.AwsSign(FAws, FRegion, FService, Method, Url, Form,
          Body);
      end;
  else
  end;
end;

function TApiClient.Send(const Method, Path: string; const Body: string;
  const ContentType: string): TApiReply;
var
  Verb, Url: string;
  Head, Login: TFields;
  May: Boolean;
  I: Integer;
begin
  Verb := UpperCase(Method);
  Url := FullUrl(Path);
  May := Trusted(Url);
  Head := Default(TFields);
  if ContentType <> '' then
    Head.Add('Content-Type', ContentType);
  Login := Default(TFields);
  if May then
    Login := LoginFor(Verb, Url, Body, ContentType);
  Result := Once(Verb, Url, Body, Head, Login);
  if (Result.Status = 401) and May and (FLogin = WithDigest) then
    { also when the server wants a new nonce }
    for I := 0 to Result.Headers.Count - 1 do
      if SameText(Result.Headers.Names[I], 'WWW-Authenticate') and
        FDigest.Learn(Result.Headers.Values[I]) then
        Exit(Once(Verb, Url, Body, Head,
          LoginFor(Verb, Url, Body, ContentType)));
end;

function TApiClient.Get(const Path: string): TApiReply;
begin
  Result := Send('GET', Path);
end;

function TApiClient.Get(const Path: string; const Query: TFields):
  TApiReply;
begin
  if Query.Count = 0 then
    Result := Send('GET', Path)
  else if Pos('?', Path) > 0 then
    Result := Send('GET', Path + '&' + Query.Encoded)
  else
    Result := Send('GET', Path + '?' + Query.Encoded);
end;

function TApiClient.Delete(const Path: string): TApiReply;
begin
  Result := Send('DELETE', Path);
end;

function TApiClient.PostJson(const Path: string; const Value: TJsonValue):
  TApiReply;
begin
  Result := Send('POST', Path, Json.JsonDump(Value), 'application/json');
end;

function TApiClient.PutJson(const Path: string; const Value: TJsonValue):
  TApiReply;
begin
  Result := Send('PUT', Path, Json.JsonDump(Value), 'application/json');
end;

function TApiClient.PatchJson(const Path: string; const Value: TJsonValue):
  TApiReply;
begin
  Result := Send('PATCH', Path, Json.JsonDump(Value), 'application/json');
end;

function TApiClient.PostForm(const Path: string; const Form: TFields):
  TApiReply;
begin
  Result := Send('POST', Path, Form.Encoded,
    'application/x-www-form-urlencoded');
end;

function TApiClient.PostLines(const Path: string; const Values: array of
  TJsonValue): TApiReply;
var
  I: Integer;
  Text: string;
begin
  Text := '';
  for I := 0 to High(Values) do
    Text := Text + Json.JsonDump(Values[I]) + #10;
  Result := Send('POST', Path, Text, 'application/x-ndjson');
end;

end.
