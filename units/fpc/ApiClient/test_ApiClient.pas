program test_ApiClient;

{ Console test runner for ApiClient. A server on this computer, from the
  unit HttpServer, asks for each login and checks what it gets.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, PyIO, TestKit, Json, SocketServer, Threading,
  HttpClient, HttpServer, UrlRequest, WebAuth, ApiClient;

type
  {$M+}
  TSite = class(TBaseHTTPRequestHandler)
  private
    procedure Answer(Code: Integer; const Text: string;
      const Extra: array of string);
    function BodyOf: string;
    procedure Serve;
  protected
    procedure WriteError(const Text: string); override;
  published
    procedure do_GET;
    procedure do_POST;
    procedure do_PUT;
    procedure do_PATCH;
    procedure do_DELETE;
  end;
  {$M-}

  TServing = class(TThrThread)
  protected
    procedure Run; override;
  end;

const
  AWS_ID = 'AKIDEXAMPLE';
  AWS_SECRET = 'wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY';

var
  Server: THTTPServer;
  Serving: TServing;
  Host, OtherHost: string;
  { how often the token endpoint was asked }
  Tokens: Integer = 0;
  Nonces: Integer = 0;

procedure TServing.Run;
begin
  Server.ServeForever(0.02);
end;

procedure TSite.WriteError(const Text: string);
begin
  if Text = '' then
    Exit;
end;

function Raw(const Text: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(Text));
  Move(Text[1], Result[0], Length(Text));
end;

function TSite.BodyOf: string;
var
  N: Integer;
  Data: TByteArray;
begin
  Result := '';
  N := StrToIntDef(Headers.Get('Content-Length'), 0);
  if N = 0 then
    Exit;
  Data := RFile.Read(N);
  SetLength(Result, Length(Data));
  Move(Data[0], Result[1], Length(Data));
end;

procedure TSite.Answer(Code: Integer; const Text: string;
  const Extra: array of string);
var
  I: Integer;
begin
  SendResponse(Code);
  for I := 0 to Length(Extra) div 2 - 1 do
    SendHeader(Extra[2 * I], Extra[2 * I + 1]);
  SendHeader('Content-Length', Length(Text));
  EndHeaders;
  if Text <> '' then
    WFile.Write(Raw(Text));
end;

procedure TSite.Serve;
var
  Body, Auth, User, Password, Want: string;
  Head, Form: TFields;
  Time: TDateTime;
begin
  Body := BodyOf;
  Auth := Headers.Get('Authorization');
  if Copy(Path, 1, 5) = '/echo' then
    Answer(200, Command + ' ' + Path + '|' + Headers.Get('Content-Type') +
      '|' + Auth + '|' + Headers.Get('X-Team') + '|' + Body,
      ['X-Seen', 'yes'])
  else if Path = '/missing' then
    Answer(404, '{"error": "nothing here"}', [])
  else if Path = '/basic' then
  begin
    if WebAuth.ReadBasic(Auth, User, Password) and (User = 'admin') and
      (Password = 'geheim') then
      Answer(200, 'welcome', [])
    else
      Answer(401, '', ['WWW-Authenticate', 'Basic realm="x"']);
  end
  else if Copy(Path, 1, 7) = '/digest' then
  begin
    { a nonce is good for two requests }
    if WebAuth.CheckDigest(Auth, Command, 'admin', 'geheim') and
      (Pos('nonce="n' + IntToStr(Nonces div 2) + '"', Auth) > 0) then
    begin
      Inc(Nonces);
      Answer(200, 'welcome', []);
    end
    else
      Answer(401, '', ['WWW-Authenticate',
        'Digest realm="r", qop="auth", algorithm=SHA-256, nonce="n' +
        IntToStr(Nonces div 2) + '"']);
  end
  else if Path = '/token' then
  begin
    Inc(Tokens);
    Form := WebAuth.ReadForm(Body);
    if not (WebAuth.ReadBasic(Auth, User, Password) and
      (Password = 'app secret')) then
      Answer(401, '{"error": "invalid_client"}', [])
    else if (Form.Get('grant_type') = 'refresh_token') and
      (Form.Get('refresh_token') <> 'again') then
      Answer(400, '{"error": "invalid_grant", "error_description": "old"}',
        [])
    else
      Answer(200, Format('{"access_token": "%s-%d", "token_type": "Bearer",' +
        ' "expires_in": %d}', [Form.Get('grant_type'), Tokens,
        3600 * (Tokens mod 2)]), []);
  end
  else if Path = '/broken/token' then
    Answer(503, 'come back later', [])
  else if Path = '/away' then
    Answer(302, '', ['Location', OtherHost + '/echo'])
  else if Path = '/here' then
    Answer(302, '', ['Location', '/echo/new'])
  else if Copy(Path, 1, 4) = '/aws' then
  begin
    { signs it once more, at the time that the client named }
    Want := Headers.Get('X-Amz-Date');
    Time := EncodeDate(StrToInt(Copy(Want, 1, 4)),
      StrToInt(Copy(Want, 5, 2)), StrToInt(Copy(Want, 7, 2))) +
      EncodeTime(StrToInt(Copy(Want, 10, 2)), StrToInt(Copy(Want, 12, 2)),
      StrToInt(Copy(Want, 14, 2)), 0);
    Head := Default(TFields);
    if Headers.Get('Content-Type') <> '' then
      Head.Add('Content-Type', Headers.Get('Content-Type'));
    Head := WebAuth.AwsSign(WebAuth.AwsKeys(AWS_ID, AWS_SECRET),
      'eu-west-1', 'ec2', Command, 'http://' + Headers.Get('Host') + Path,
      Head, Body, Round((Time - 25569) * 86400));
    if Head.Get('Authorization') = Auth then
      Answer(200, 'signed', [])
    else
      Answer(403, Head.Get('Authorization') + #10 + Auth, []);
  end
  else
    { as a proxy: the whole address is the path }
    Answer(200, 'for ' + Path, []);
end;

procedure TSite.do_GET;
begin
  Serve;
end;

procedure TSite.do_POST;
begin
  Serve;
end;

procedure TSite.do_PUT;
begin
  Serve;
end;

procedure TSite.do_PATCH;
begin
  Serve;
end;

procedure TSite.do_DELETE;
begin
  Serve;
end;

{ ---- the tests ---- }

procedure TestRequests;
var
  Api: TApiClient;
  Reply: TApiReply;
  V: TJsonValue;
  Got: string;
begin
  Api := TApiClient.Create(Host + '/');
  try
    TestKit.CheckStr(Host, Api.BaseUrl, 'base address');
    Api.Headers.Add('X-Team', 'net');
    Reply := Api.Get('/echo');
    TestKit.CheckInt(200, Reply.Status, 'status');
    TestKit.Check(Reply.Ok, 'ok');
    TestKit.CheckStr('GET /echo|||net|', Reply.Text, 'get');
    TestKit.CheckStr('yes', Reply.Headers.Get('x-seen'), 'its header');
    TestKit.CheckStr('OK', Reply.Reason, 'reason');
    TestKit.CheckStr('GET /echo?q=a+b%26c&n=1|||net|',
      Api.Get('echo', ApiClient.Fields(['q', 'a b&c', 'n', '1'])).Text,
      'query');
    TestKit.CheckStr('GET /echo?x=1&n=1|||net|',
      Api.Get('echo?x=1', ApiClient.Fields(['n', '1'])).Text,
      'more query');
    V := Json.JsonParse('{"a": [1, "\u00e4"]}');
    TestKit.CheckStr('POST /echo|application/json||net|{"a": [1, "\u00e4"]}',
      Api.PostJson('/echo', V).Text, 'post');
    TestKit.CheckStr('PUT /echo|application/json||net|{"a": [1, "\u00e4"]}',
      Api.PutJson('/echo', V).Text, 'put');
    TestKit.CheckStr('PATCH /echo|application/json||net|' +
      '{"a": [1, "\u00e4"]}', Api.PatchJson('/echo', V).Text, 'patch');
    TestKit.CheckStr('DELETE /echo/7|||net|', Api.Delete('/echo/7').Text,
      'delete');
    TestKit.CheckStr('POST /echo|application/x-www-form-urlencoded||net|' +
      'a=1+2', Api.PostForm('/echo', ApiClient.Fields(['a', '1 2'])).Text,
      'form');
    TestKit.CheckStr('POST /echo|application/x-ndjson||net|' +
      '{"a": [1, "\u00e4"]}'#10'null'#10,
      Api.PostLines('/echo', [V, Json.JsonNull]).Text, 'lines');

    Reply := Api.Get('/missing');
    TestKit.CheckInt(404, Reply.Status, 'not there');
    TestKit.Check(not Reply.Ok, 'not ok');
    TestKit.CheckStr('nothing here',
      Json.JsonGet(Reply.Json, 'error').StringValue, 'what it says');
    Got := '';
    try
      Reply.Check;
    except
      on E: EApiError do
        Got := Format('%d|%s|%s', [E.Status, E.Message, E.Body]);
    end;
    TestKit.CheckStr('404|404 Not Found for ' + Host + '/missing|' +
      '{"error": "nothing here"}', Got, 'Check');
    TestKit.CheckStr('GET /echo/new|||net|', Api.Get('/here').Text,
      'redirect');
    TestKit.CheckStr(Host + '/echo/new', Api.Get('/here').Url,
      'where it led');

    Api.Proxy := Copy(Host, 8, Length(Host));
    TestKit.CheckStr('for http://device.invalid/x',
      Api.Get('http://device.invalid/x').Text, 'proxy');
    Api.Proxy := 'none';
    TestKit.CheckStr('GET /echo|||net|', Api.Get('/echo').Text, 'no proxy');
  finally
    Api.Free;
  end;

  Got := '';
  try
    TApiClient.Create('file:///etc').Free;
  except
    on E: EApiError do
      Got := 'refused';
  end;
  TestKit.CheckStr('refused', Got, 'a file is no server');
  Api := TApiClient.Create;
  try
    Got := '';
    try
      Api.Get('/x');
    except
      on E: EApiError do
        Got := E.Message;
    end;
    TestKit.CheckStr('no base address for /x', Got, 'no base');
    Got := '';
    Api.Timeout := 2;
    try
      { nobody listens at port 1 }
      Api.Get('http://127.0.0.1:1/');
    except
      on E: EURLError do
        Got := 'no connection';
    end;
    TestKit.CheckStr('no connection', Got, 'no server');
  finally
    Api.Free;
  end;
end;

procedure TestLogins;
var
  Api: TApiClient;
  Got: string;
begin
  Api := TApiClient.Create(Host);
  try
    TestKit.CheckInt(401, Api.Get('/basic').Status, 'no login');
    Api.UseBasic('admin', 'wrong');
    TestKit.CheckInt(401, Api.Get('/basic').Status, 'wrong password');
    Api.UseBasic('admin', 'geheim');
    TestKit.CheckStr('welcome', Api.Get('/basic').Text, 'Basic');
    Api.UseBearer('abc');
    TestKit.CheckStr('GET /echo||Bearer abc||', Api.Get('/echo').Text,
      'Bearer');
    { the login stays with its server }
    TestKit.CheckStr('GET /echo||||', Api.Get('/away').Text,
      'not after a redirect');
    TestKit.CheckStr('GET /echo||||', Api.Get(OtherHost + '/echo').Text,
      'not to another server');
    TestKit.CheckStr('GET /echo||Bearer abc||', Api.Get(Host + '/echo').Text,
      'whole address');

    Api.UseDigest('admin', 'geheim');
    TestKit.CheckStr('welcome', Api.Get('/digest').Text, 'Digest');
    TestKit.CheckStr('welcome', Api.Get('/digest?a=1&b=%20').Text,
      'Digest again');
    TestKit.CheckStr('welcome', Api.Send('POST', '/digest', 'x').Text,
      'a new nonce');
    Api.UseDigest('admin', 'wrong');
    TestKit.CheckInt(401, Api.Get('/digest').Status, 'Digest refused');

    Api.UseOAuth1(WebAuth.OAuth1('key', 'secret', 'tok', 'toksecret'));
    Got := Api.Get('/echo').Text;
    TestKit.Check(Pos('GET /echo||OAuth ', Got) = 1, 'OAuth 1');
    TestKit.Check(Pos('oauth_signature="', Got) > 0, 'its signature');

    Api.UseAws(WebAuth.AwsKeys(AWS_ID, AWS_SECRET), 'eu-west-1', 'ec2');
    TestKit.CheckStr('signed',
      Api.Get('/aws/?Action=DescribeInstances&Version=2016-11-15').Text,
      'AWS');
    TestKit.CheckStr('signed', Api.PostForm('/aws/',
      ApiClient.Fields(['Action', 'DescribeInstances'])).Text, 'AWS form');
    Api.UseNoLogin;
    TestKit.CheckStr('GET /echo||||', Api.Get('/echo').Text,
      'no login any more');
  finally
    Api.Free;
  end;
end;

procedure TestOAuth2;
var
  Api: TApiClient;
  Token: TOAuth2Token;
  Got: string;
begin
  Api := TApiClient.Create(Host);
  try
    Tokens := 0;
    Api.UseClientCredentials('/token', 'app', 'app secret');
    TestKit.CheckInt(0, Tokens, 'not yet');
    TestKit.CheckStr('GET /echo||Bearer client_credentials-1||',
      Api.Get('/echo').Text, 'logs in');
    TestKit.CheckStr('GET /echo||Bearer client_credentials-1||',
      Api.Get('/echo').Text, 'keeps the token');
    TestKit.CheckInt(1, Tokens, 'asked once');

    { a token that has run out }
    Token := Default(TOAuth2Token);
    Token.AccessToken := 'old';
    Token.TokenType := 'Bearer';
    Token.RefreshToken := 'again';
    Token.ExpiresAt := 1000;
    Tokens := 0;
    Api.UseToken(Token, '/token', 'app', 'app secret');
    TestKit.CheckStr('GET /echo||Bearer refresh_token-1||',
      Api.Get('/echo').Text, 'refreshes');
    TestKit.CheckStr('again', Api.Token.RefreshToken,
      'keeps the refresh token');
    { without the endpoint it is sent as it is }
    Api.UseToken(Token);
    TestKit.CheckStr('GET /echo||Bearer old||', Api.Get('/echo').Text,
      'cannot refresh');
    Token.RefreshToken := 'stolen';
    Api.UseToken(Token, '/token', 'app', 'app secret');
    Got := '';
    try
      Api.Get('/echo');
    except
      on E: EOAuth2 do
        Got := E.Code;
    end;
    TestKit.CheckStr('invalid_grant', Got, 'refused');

    Tokens := 0;
    Api.UseNoLogin;
    Api.FetchToken('/token', WebAuth.PasswordForm('u', 'p'), 'app',
      'app secret');
    TestKit.CheckStr('GET /echo||Bearer password-1||', Api.Get('/echo').Text,
      'password');
    Got := '';
    try
      Api.FetchToken('/token', WebAuth.PasswordForm('u', 'p'), 'app', 'no');
    except
      on E: EOAuth2 do
        Got := E.Code;
    end;
    TestKit.CheckStr('invalid_client', Got, 'unknown program');
    Got := '';
    try
      Api.FetchToken('/broken/token', WebAuth.PasswordForm('u', 'p'));
    except
      on E: EApiError do
        Got := IntToStr(E.Status);
    end;
    TestKit.CheckStr('503', Got, 'endpoint does not work');
  finally
    Api.Free;
  end;
end;

begin
  Server := TThreadingHTTPServer.Create('127.0.0.1', 0, TSite);
  Host := 'http://127.0.0.1:' + IntToStr(Server.ServerPort);
  { the same server by another name is another origin }
  OtherHost := 'http://localhost:' + IntToStr(Server.ServerPort);
  Serving := TServing.Create;
  Serving.Start;
  try
    TestRequests;
    TestLogins;
    TestOAuth2;
  finally
    Server.Shutdown;
    Serving.Join;
    Serving.Free;
    Server.ServerClose;
    Server.Free;
  end;
  Halt(TestKit.TestFinish);
end.
