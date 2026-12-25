program test_WebServerX;

{ Console test runner for WebServerX (units/extras). Uses the
  RequestsX client against a live local server.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  cthreads, SysUtils, Classes, PyTypes, TestKit, Json,
  RequestsX, WebServerX;

function HelloHandler(Req: TWebRequest): TWebResponse;
begin
  Result := TextResponse('hello ' + Req.Param('name', 'world'));
end;

function UserHandler(Req: TWebRequest): TWebResponse;
begin
  Result := JsonValueResponse(
    JsonObject(['uid'], [JsonInt(Req.ParamInt('uid', -1))]));
end;

function FileHandler(Req: TWebRequest): TWebResponse;
begin
  Result := TextResponse(Req.Param('name'));
end;

function EchoHandler(Req: TWebRequest): TWebResponse;
begin
  Result := TextResponse(Req.Method + ' ' + Req.BodyText);
end;

function JsonEchoHandler(Req: TWebRequest): TWebResponse;
begin
  if not Req.HasJson then
    Exit(TextResponse('no json', 400));
  Result := JsonValueResponse(
    JsonObject(['a'], [JsonGet(Req.JsonValue, 'a')]));
end;

function RedirectHandler(Req: TWebRequest): TWebResponse;
begin
  Result := RedirectResponse('/hello/world');
end;

function QueryHandler(Req: TWebRequest): TWebResponse;
begin
  Result := TextResponse(Req.QueryGet('q', 'none'));
end;

function BoomHandler(Req: TWebRequest): TWebResponse;
begin
  Result := nil;
  raise Exception.Create('boom');
end;

var
  Srv: TWebServer;
  Resp: TResponse;
  Opts: TRequestOptions;
  JV: TJsonValue;
  StoppedOk, Raised: Boolean;

begin
  Srv := TWebServer.Create('127.0.0.1');
  try
    Srv.Get('/hello/<name>', @HelloHandler);
    Srv.Get('/users/<int:uid>', @UserHandler);
    Srv.Get('/files/<path:name>', @FileHandler);
    Srv.Post('/echo', @EchoHandler);
    Srv.Post('/json-echo', @JsonEchoHandler);
    Srv.Get('/redir', @RedirectHandler);
    Srv.Get('/q', @QueryHandler);
    Srv.Get('/boom', @BoomHandler);
    Srv.Start(0);
    Check(Srv.IsRunning and (Srv.Port > 0), 'server running golden');

    Resp := HttpGet(Srv.BaseUrl + '/hello/world');
    Check((Resp.StatusCode = 200) and (Resp.Text = 'hello world'),
      'hello route golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/users/42');
    JV := Resp.Json;
    CheckInt64(42, JsonGet(JV, 'uid').IntValue, 'int route json golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/users/abc');
    CheckInt(404, Resp.StatusCode, 'int converter rejects golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/files/a/b/c.txt');
    CheckStr('a/b/c.txt', Resp.Text, 'path converter golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/nope');
    Check((Resp.StatusCode = 404) and (Resp.Text = 'Not Found'),
      '404 golden');
    Resp.Free;

    Opts := NewRequestOptions;
    Opts.HasBody := True;
    Opts.BodyText := 'payload';
    Resp := HttpPost(Srv.BaseUrl + '/echo', Opts);
    CheckStr('POST payload', Resp.Text, 'post echo golden');
    Resp.Free;

    Opts := NewRequestOptions;
    Opts.HasJson := True;
    Opts.JsonText := '{"a": 5}';
    Resp := HttpPost(Srv.BaseUrl + '/json-echo', Opts);
    JV := Resp.Json;
    CheckInt64(5, JsonGet(JV, 'a').IntValue, 'json echo golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/redir');
    CheckStr('hello world', Resp.Text, 'redirect follow golden');
    CheckInt(1, Length(Resp.History), 'redirect history golden');
    Resp.Free;

    Opts := NewRequestOptions;
    Opts.AllowRedirectsSet := True;
    Opts.AllowRedirects := False;
    Resp := HttpGet(Srv.BaseUrl + '/redir', Opts);
    Check((Resp.StatusCode = 302) and
      (CIDGet(Resp.Headers, 'Location') = '/hello/world'),
      'redirect off golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/q?q=hello+world');
    CheckStr('hello world', Resp.Text, 'query param golden');
    Resp.Free;

    Resp := HttpGet(Srv.BaseUrl + '/boom');
    Check((Resp.StatusCode = 500) and
      (Resp.Text = 'Internal Server Error'), 'handler exception 500 golden');
    Resp.Free;

    Opts := NewRequestOptions;
    Resp := HttpRequest('DELETE', Srv.BaseUrl + '/hello/world', Opts);
    Check((Resp.StatusCode = 405) and
      (Pos('GET', CIDGet(Resp.Headers, 'Allow')) > 0),
      'method not allowed golden');
    Resp.Free;
  finally
    Srv.Stop;
    StoppedOk := not Srv.IsRunning;
    Srv.Free;
  end;
  Check(StoppedOk, 'server stopped golden');

  { a host name is looked up; localhost is this computer only }
  Srv := TWebServer.Create('localhost');
  try
    Srv.Get('/hello/<name>', @HelloHandler);
    Srv.Start(0);
    Resp := RequestsX.HttpGet('http://127.0.0.1:' + IntToStr(Srv.Port) +
      '/hello/name');
    CheckStr('hello name', Resp.Text, 'localhost answers');
    Resp.Free;
    { 127.0.0.2 is this computer, too, but another address: only a server on
      all addresses answers there }
    Raised := False;
    try
      Resp := RequestsX.HttpGet('http://127.0.0.2:' + IntToStr(Srv.Port) +
        '/hello/name');
      Resp.Free;
    except
      on E: EConnectionError do
        Raised := True;
    end;
    Check(Raised, 'localhost is not open to other addresses');
  finally
    Srv.Stop;
    Srv.Free;
  end;

  Srv := TWebServer.Create('no-such-host.invalid');
  try
    Raised := False;
    try
      Srv.Start(0);
    except
      on E: EWebServerError do
        Raised := True;
    end;
    Check(Raised and not Srv.IsRunning, 'unknown host raises');
  finally
    Srv.Free;
  end;

  if TestFinish <> 0 then
    Halt(1);
end.
