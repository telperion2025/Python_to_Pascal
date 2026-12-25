program test_RequestsX;

{ Console test runner for RequestsX (units/extras). Runs against
  an embedded raw-socket HTTP server on 127.0.0.1 (ephemeral
  port); expected behaviours/messages probed from real
  `requests` 2.34.2 against the same routes on 2026-12-11.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  cthreads, SysUtils, Classes, BaseUnix, Sockets, PyTypes,
  TestKit, UrlParser, Json, RequestsX;

type
  TServerThread = class(TThread)
    procedure Execute; override;
  end;

var
  ListenFd: cint;
  ServerPort: Integer;
  ServerThread: TServerThread;
  LastMethod, LastTarget, LastHeaders, LastBody: string;
  BaseUrl: string;

type
  PLongWord = ^LongWord;

function ref_getsockname(afd: LongInt; aaddr: Pointer;
  alen: PLongWord): LongInt; cdecl; external 'c' name 'getsockname';

function LowerS(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

procedure SendAllFd(Fd: cint; const S: string);
var
  Off: Integer;
  N: SizeInt;
begin
  Off := 1;
  while Off <= Length(S) do
  begin
    N := fpSend(Fd, @S[Off], Length(S) - Off + 1, 0);
    if N <= 0 then
      Break;
    Off := Off + Integer(N);
  end;
end;

procedure Respond(Fd: cint; Code: Integer; const Reason,
  Body: string; const ExtraHeaders: string;
  Chunked: Boolean);
var
  Head: string;
begin
  if Chunked then
  begin
    Head := 'HTTP/1.1 ' + IntToStr(Code) + ' ' + Reason + #13#10 +
      'Content-Type: text/plain' + #13#10 +
      'Transfer-Encoding: chunked' + #13#10 + ExtraHeaders +
      'Connection: close' + #13#10 + #13#10;
    SendAllFd(Fd, Head);
    SendAllFd(Fd, '5' + #13#10 + 'hello' + #13#10 +
      '8' + #13#10 + ' chunked' + #13#10 + '0' + #13#10 + #13#10);
  end
  else
  begin
    Head := 'HTTP/1.1 ' + IntToStr(Code) + ' ' + Reason + #13#10 +
      'Content-Type: text/plain' + #13#10 +
      'Content-Length: ' + IntToStr(Length(Body)) + #13#10 +
      ExtraHeaders + 'Connection: close' + #13#10 + #13#10;
    SendAllFd(Fd, Head + Body);
  end;
end;

procedure HandleConn(Fd: cint);
var
  Buf, Acc: string;
  Chunk: array[0..8191] of Byte;
  N: SizeInt;
  HeadEnd, CL, Sp1, Sp2: Integer;
  PathOnly: string;
  LowerHead: string;
begin
  Acc := '';
  HeadEnd := 0;
  while HeadEnd = 0 do
  begin
    N := fpRecv(Fd, @Chunk[0], SizeOf(Chunk), 0);
    if N <= 0 then
      Exit;
    SetLength(Buf, N);
    Move(Chunk[0], Buf[1], N);
    Acc := Acc + Buf;
    HeadEnd := Pos(#13#10#13#10, Acc);
  end;
  LastHeaders := Copy(Acc, 1, HeadEnd + 3);
  LowerHead := LowerS(LastHeaders);
  CL := 0;
  Sp1 := Pos('content-length:', LowerHead);
  if Sp1 > 0 then
  begin
    Sp2 := Pos(#13#10, Copy(LowerHead, Sp1, Length(LowerHead) - Sp1));
    CL := StrToIntDef(Trim(Copy(LastHeaders, Sp1 + 15,
      Sp2 - 16)), 0);
  end;
  LastBody := Copy(Acc, HeadEnd + 4, Length(Acc));
  while Length(LastBody) < CL do
  begin
    N := fpRecv(Fd, @Chunk[0], SizeOf(Chunk), 0);
    if N <= 0 then
      Break;
    SetLength(Buf, N);
    Move(Chunk[0], Buf[1], N);
    LastBody := LastBody + Buf;
  end;
  Sp1 := Pos(' ', Acc);
  Sp2 := Pos(' ', Copy(Acc, Sp1 + 1, Length(Acc) - Sp1));
  LastMethod := Copy(Acc, 1, Sp1 - 1);
  LastTarget := Copy(Acc, Sp1 + 1, Sp2 - 1);
  PathOnly := LastTarget;
  Sp1 := Pos('?', PathOnly);
  if Sp1 > 0 then
    PathOnly := Copy(PathOnly, 1, Sp1 - 1);

  if PathOnly = '/hello' then
    Respond(Fd, 200, 'OK', 'hello world',
      'X-Test: yes' + #13#10, False)
  else if PathOnly = '/redirect' then
    Respond(Fd, 302, 'Found', '', 'Location: /hello' + #13#10, False)
  else if PathOnly = '/redirect-host' then
    Respond(Fd, 302, 'Found', '', 'Location: http://localhost:' +
      IntToStr(ServerPort) + '/echo' + #13#10, False)
  else if PathOnly = '/redirect-echo' then
    Respond(Fd, 302, 'Found', '', 'Location: /echo' + #13#10, False)
  else if PathOnly = '/redirect-loop' then
    Respond(Fd, 302, 'Found', '', 'Location: /redirect-loop' + #13#10, False)
  else if PathOnly = '/redirect-post' then
    Respond(Fd, 307, 'Temporary Redirect', '',
      'Location: /echo' + #13#10, False)
  else if PathOnly = '/status404' then
    Respond(Fd, 404, 'Not Found', 'nope', '', False)
  else if PathOnly = '/json' then
  begin
    Buf := '{"a": 1, "b": [1, 2]}';
    SendAllFd(Fd, 'HTTP/1.1 200 OK' + #13#10 +
      'Content-Type: application/json' + #13#10 +
      'Content-Length: ' + IntToStr(Length(Buf)) + #13#10 +
      'Connection: close' + #13#10 + #13#10 + Buf);
  end
  else if PathOnly = '/echo' then
    Respond(Fd, 200, 'OK',
      LastMethod + ' ' + LastTarget + #10 + LastHeaders +
      'BODY:' + LastBody, '', False)
  else if PathOnly = '/submit' then
    Respond(Fd, 201, 'Created', 'created:' + LastBody, '', False)
  else if PathOnly = '/cookie' then
    Respond(Fd, 200, 'OK', 'had-cookie',
      'Set-Cookie: sid=abc123; Path=/' + #13#10, False)
  else if PathOnly = '/query' then
    Respond(Fd, 200, 'OK', LastTarget, '', False)
  else if PathOnly = '/slow' then
  begin
    Sleep(2000);
    Respond(Fd, 200, 'OK', 'slow', '', False);
  end
  else if PathOnly = '/chunked' then
    Respond(Fd, 200, 'OK', '', '', True)
  else if PathOnly = '/big' then
    Respond(Fd, 200, 'OK', StringOfChar('x', 50000), '', False)
  else
    Respond(Fd, 404, 'Not Found', 'unknown', '', False);
end;

procedure TServerThread.Execute;
var
  ClientFd: cint;
  Fds: TFDSet;
  TV: TTimeVal;
  R: cint;
begin
  while not Terminated do
  begin
    fpFD_ZERO(Fds);
    fpFD_SET(ListenFd, Fds);
    TV.tv_sec := 0;
    TV.tv_usec := 100000;
    R := fpSelect(ListenFd + 1, @Fds, nil, nil, @TV);
    if R <= 0 then
      Continue;
    ClientFd := fpAccept(ListenFd, nil, nil);
    if ClientFd < 0 then
      Continue;
    HandleConn(ClientFd);
    fpClose(ClientFd);
  end;
end;

procedure StartServer;
var
  SA: TInetSockAddr;
  Reuse: cint;
  AddrBuf: array[0..15] of Byte;
  AddrLen: LongWord;
begin
  ListenFd := fpSocket(AF_INET, SOCK_STREAM, 0);
  Reuse := 1;
  fpSetSockOpt(ListenFd, SOL_SOCKET, SO_REUSEADDR, @Reuse, SizeOf(Reuse));
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(0);
  SA.sin_addr.s_addr := htonl($7F000001);
  if fpBind(ListenFd, PSockAddr(@SA), SizeOf(SA)) <> 0 then
    raise Exception.Create('test server bind failed');
  if fpListen(ListenFd, 16) <> 0 then
    raise Exception.Create('test server listen failed');
  AddrLen := SizeOf(AddrBuf);
  if ref_getsockname(ListenFd, @AddrBuf[0], @AddrLen) <> 0 then
    raise Exception.Create('test server getsockname failed');
  ServerPort := (AddrBuf[2] shl 8) or AddrBuf[3];
  BaseUrl := 'http://127.0.0.1:' + IntToStr(ServerPort);
  ServerThread := TServerThread.Create(False);
end;

procedure StopServer;
begin
  ServerThread.Terminate;
  ServerThread.WaitFor;
  ServerThread.Free;
  fpClose(ListenFd);
end;

var
  Resp: TResponse;
  Opts: TRequestOptions;
  Sess: TRequestSession;
  CID: TCaseInsensitiveDict;
  EMsg: string;
  Caught: Boolean;
  JV: TJsonValue;
  T0: QWord;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  StartServer;

  { CaseInsensitiveDict }
  CID := CIDNew;
  CIDSet(CID, 'Content-Type', 'text/plain');
  CIDSet(CID, 'content-type', 'text/html');
  CheckStr('text/html', CIDGet(CID, 'CONTENT-TYPE'),
    'cid case-insensitive replace golden');
  Check(CIDLen(CID) = 1, 'cid len unique golden');
  CIDAppend(CID, 'X-A', '1');
  CIDAppend(CID, 'x-a', '2');
  CheckStr('2', CIDGet(CID, 'X-A'), 'cid append last-wins golden');
  CIDDel(CID, 'content-type');
  Check(not CIDContains(CID, 'Content-Type'), 'cid del golden');

  { basic GET }
  Resp := HttpGet(BaseUrl + '/hello');
  CheckInt(200, Resp.StatusCode, 'hello status golden');
  CheckStr('hello world', Resp.Text, 'hello text golden');
  CheckStr('yes', CIDGet(Resp.Headers, 'x-test'),
    'hello header case-insens golden');
  Check(Resp.Ok, 'hello ok golden');
  CheckInt(0, Length(Resp.History), 'hello history empty golden');
  CheckStr(BaseUrl + '/hello', Resp.Url, 'hello url golden');
  Check(Pos('User-Agent: RequestsX/1.0', LastHeaders) > 0,
    'hello UA sent golden');
  Check(Pos('Accept-Encoding: identity', LastHeaders) > 0,
    'hello accept-encoding sent golden');
  Resp.Free;

  { a host given by name }
  Resp := RequestsX.HttpGet('http://localhost:' + IntToStr(ServerPort) +
    '/hello');
  CheckStr('hello world', Resp.Text, 'host name');
  Resp.Free;

  { a name that does not exist must not end at this computer }
  ResetCatch;
  try
    Resp := RequestsX.HttpGet('http://no-such-host.invalid:' +
      IntToStr(ServerPort) + '/hello');
    Resp.Free;
  except
    on E: EConnectionError do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'unknown host raises');
  CheckStr('Failed to resolve host ''no-such-host.invalid''', EMsg,
    'unknown host message');

  { params encoding }
  Opts := NewRequestOptions;
  Opts.ParamNames := ['a', 'b'];
  Opts.ParamValues := ['1 2', 'x/y'];
  Resp := HttpGet(BaseUrl + '/query', Opts);
  CheckStr('/query?a=1+2&b=x%2Fy', Resp.Text, 'params encoding golden');
  Resp.Free;

  { redirect follow + history }
  Resp := HttpGet(BaseUrl + '/redirect');
  CheckInt(200, Resp.StatusCode, 'redirect final golden');
  CheckStr(BaseUrl + '/hello', Resp.Url, 'redirect url golden');
  CheckInt(1, Length(Resp.History), 'redirect history len golden');
  CheckInt(302, Resp.History[0].StatusCode, 'redirect history status golden');
  Resp.Free;

  { the Authorization header stays with the host it is meant for }
  Opts := RequestsX.NewRequestOptions;
  RequestsX.CIDSet(Opts.ExtraHeaders, 'Authorization', 'Bearer secret');
  Resp := RequestsX.HttpGet(BaseUrl + '/redirect-echo', Opts);
  Check(Pos('Bearer secret', Resp.Text) > 0, 'same host keeps the header');
  Resp.Free;
  Resp := RequestsX.HttpGet(BaseUrl + '/redirect-host', Opts);
  CheckInt(200, Resp.StatusCode, 'redirect to another host');
  Check(Pos('Bearer secret', Resp.Text) = 0,
    'another host does not get the header');
  Resp.Free;

  { redirect not followed }
  Opts := NewRequestOptions;
  Opts.AllowRedirectsSet := True;
  Opts.AllowRedirects := False;
  Resp := HttpGet(BaseUrl + '/redirect', Opts);
  CheckInt(302, Resp.StatusCode, 'redirect off status golden');
  CheckStr('/hello', CIDGet(Resp.Headers, 'Location'),
    'redirect off location golden');
  Check(Resp.Ok, 'redirect ok<400 golden');
  Resp.Free;

  { redirect loop }
  Sess := TRequestSession.Create;
  Sess.MaxRedirects := 3;
  ResetCatch;
  try
    Resp := Sess.Get(BaseUrl + '/redirect-loop');
    Resp.Free;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.ClassName + ':' + E.Message;
    end;
  end;
  Check(Caught, 'redirect loop raises golden');
  CheckStr('ETooManyRedirects:Exceeded 3 redirects.', EMsg,
    'redirect loop msg golden');
  Sess.Free;

  { 404 + RaiseForStatus }
  Resp := HttpGet(BaseUrl + '/status404');
  CheckInt(404, Resp.StatusCode, '404 status golden');
  CheckStr('nope', Resp.Text, '404 body golden');
  Check(not Resp.Ok, '404 not ok golden');
  ResetCatch;
  try
    Resp.RaiseForStatus;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.ClassName + ':' + E.Message;
    end;
  end;
  CheckStr('EHTTPError:404 Client Error: Not Found for url: ' +
    BaseUrl + '/status404', EMsg, '404 raise msg golden');
  Resp.Free;

  { JSON }
  Resp := HttpGet(BaseUrl + '/json');
  JV := Resp.Json;
  Check((JV.Kind = jkObject) and
    (JsonGet(JV, 'a').NumberValue = 1) and
    (Length(JsonGet(JV, 'b').Items) = 2), 'json parse golden');
  Resp.Free;
  Resp := HttpGet(BaseUrl + '/hello');
  ResetCatch;
  try
    JV := Resp.Json;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.ClassName;
    end;
  end;
  Check(Caught and (EMsg = 'ERequestException'),
    'json invalid raises golden');
  Resp.Free;

  { POST form }
  Opts := NewRequestOptions;
  Opts.FormNames := ['x', 'y'];
  Opts.FormValues := ['1', 'a b'];
  Resp := HttpPost(BaseUrl + '/submit', Opts);
  CheckInt(201, Resp.StatusCode, 'post form status golden');
  CheckStr('created:x=1&y=a+b', Resp.Text, 'post form body golden');
  Check(Pos('Content-Type: application/x-www-form-urlencoded',
    LastHeaders) > 0, 'post form content-type golden');
  Resp.Free;

  { POST json + echo headers }
  Opts := NewRequestOptions;
  Opts.HasJson := True;
  Opts.JsonText := '{"a": 1}';
  Resp := HttpPost(BaseUrl + '/echo', Opts);
  Check(Pos('Content-Type: application/json', Resp.Text) > 0,
    'post json content-type golden');
  Check(Pos('BODY:{"a": 1}', Resp.Text) > 0,
    'post json body golden');
  Resp.Free;

  { POST raw body }
  Opts := NewRequestOptions;
  Opts.HasBody := True;
  Opts.BodyText := 'raw!';
  Resp := HttpPost(BaseUrl + '/submit', Opts);
  CheckStr('created:raw!', Resp.Text, 'post raw body golden');
  Resp.Free;

  { 302 POST becomes GET }
  Opts := NewRequestOptions;
  Opts.FormNames := ['x'];
  Opts.FormValues := ['1'];
  Resp := HttpPost(BaseUrl + '/redirect', Opts);
  CheckStr('GET', LastMethod, 'post-302 becomes GET golden');
  Resp.Free;

  { 307 preserves method/body }
  Resp := HttpPost(BaseUrl + '/redirect-post', Opts);
  CheckStr('POST', LastMethod, 'post-307 preserved golden');
  CheckStr('x=1', LastBody, 'post-307 body preserved golden');
  Resp.Free;

  { HEAD }
  Opts := NewRequestOptions;
  Resp := HttpRequest('HEAD', BaseUrl + '/hello', Opts);
  CheckInt(200, Resp.StatusCode, 'head status golden');
  CheckInt(0, Length(Resp.Content), 'head empty body golden');
  Resp.Free;

  { chunked + big bodies }
  Resp := HttpGet(BaseUrl + '/chunked');
  CheckStr('hello chunked', Resp.Text, 'chunked decode golden');
  Resp.Free;
  Resp := HttpGet(BaseUrl + '/big');
  CheckInt(50000, Length(Resp.Content), 'big body len golden');
  Check((Resp.Content[0] = Byte('x')) and
    (Resp.Content[49999] = Byte('x')), 'big body bytes golden');
  Resp.Free;

  { cookies via session }
  Sess := TRequestSession.Create;
  Resp := Sess.Get(BaseUrl + '/cookie');
  Check((Length(Resp.CookieNames) = 1) and
    (Resp.CookieNames[0] = 'sid') and
    (Resp.CookieValues[0] = 'abc123'), 'cookie parsed golden');
  Resp.Free;
  Resp := Sess.Get(BaseUrl + '/echo');
  Check(Pos('Cookie: sid=abc123', LastHeaders) > 0,
    'cookie sent by session golden');
  Resp.Free;
  { session header + per-request override }
  CIDSet(Sess.Headers, 'X-Auth', 'session-token');
  Resp := Sess.Get(BaseUrl + '/echo');
  Check(Pos('X-Auth: session-token', LastHeaders) > 0,
    'session header sent golden');
  Resp.Free;
  Opts := NewRequestOptions;
  CIDSet(Opts.ExtraHeaders, 'X-Auth', 'request-token');
  Resp := Sess.Get(BaseUrl + '/echo', Opts);
  Check(Pos('X-Auth: request-token', LastHeaders) > 0,
    'request header overrides session golden');
  Resp.Free;
  Sess.Free;

  { timeout }
  Opts := NewRequestOptions;
  Opts.TimeoutSec := 0.2;
  T0 := GetTickCount64;
  ResetCatch;
  try
    Resp := HttpGet(BaseUrl + '/slow', Opts);
    Resp.Free;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.ClassName;
    end;
  end;
  Check(Caught and (EMsg = 'ERequestTimeout'), 'timeout raises golden');
  Check(GetTickCount64 - T0 < 1500, 'timeout prompt golden');

  { URL validation messages (requests behaviour) }
  ResetCatch;
  try Resp := HttpGet('example.com'); Resp.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EMissingSchema:Invalid URL ''example.com'': No scheme supplied. Perhaps you meant https://example.com?',
    EMsg, 'missing schema msg golden');
  ResetCatch;
  try Resp := HttpGet('ftp://example.com/x'); Resp.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EInvalidSchema:No connection adapters were found for ''ftp://example.com/x''',
    EMsg, 'invalid schema msg golden');
  ResetCatch;
  try Resp := HttpGet('http:///path'); Resp.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EInvalidURL:Invalid URL ''http:///path'': No host supplied',
    EMsg, 'invalid url msg golden');

  { connection refused }
  ResetCatch;
  try Resp := HttpGet('http://127.0.0.1:9/x'); Resp.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName; end; end;
  Check(Caught and (EMsg = 'EConnectionError'),
    'connection refused raises golden');

  StopServer;

  if TestFinish <> 0 then
    Halt(1);
end.
