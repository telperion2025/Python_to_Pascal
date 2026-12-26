program web_demo;

{ WebServerX + RequestsX demo: start a tiny routed server
  on an ephemeral loopback port, then talk to it with the
  requests-style client. Exits non-zero if a response does
  not match expectations. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  cthreads, SysUtils, Classes, Json, RequestsX, WebServerX;

{ the part of the address between the slashes comes as a parameter }
function HelloHandler(Req: TWebRequest): TWebResponse;
begin
  Result := WebServerX.TextResponse('hello ' + Req.Param('name', 'world'));
end;

{ says how it was asked and what was sent }
function EchoHandler(Req: TWebRequest): TWebResponse;
begin
  Result := WebServerX.TextResponse(Req.Method + ' ' + Req.BodyText);
end;

var
  Srv: TWebServer;
  Resp: TResponse;
  Opts: TRequestOptions;

{ stops the program with an error when an answer is not the expected one }
procedure ExpectText(Resp: TResponse; const Expected: string;
  const What: string);
begin
  if Resp.Text <> Expected then
  begin
    WriteLn('FAIL ', What, ': expected [', Expected,
      '] got [', Resp.Text, ']');
    Halt(1);
  end;
end;

begin
  Srv := TWebServer.Create('127.0.0.1');
  try
    { the routes: which function answers which address }
    Srv.Get('/hello/<name>', @HelloHandler);
    Srv.Post('/echo', @EchoHandler);
    { 0: the system chooses a free port }
    Srv.Start(0);
    { the server works in threads of its own, so the program goes on and can
      be its client }
    WriteLn('listening on ', Srv.BaseUrl);

    Resp := RequestsX.HttpGet(Srv.BaseUrl + '/hello/world');
    WriteLn('GET /hello/world -> ', Resp.StatusCode, ' ',
      Resp.Text);
    ExpectText(Resp, 'hello world', 'hello route');
    Resp.Free;

    { a request with something in it: the text goes as the body }
    Opts := RequestsX.NewRequestOptions;
    Opts.HasBody := True;
    Opts.BodyText := 'payload';
    Resp := RequestsX.HttpPost(Srv.BaseUrl + '/echo', Opts);
    WriteLn('POST /echo -> ', Resp.StatusCode, ' ', Resp.Text);
    ExpectText(Resp, 'POST payload', 'echo route');
    Resp.Free;
  { also after an error the threads of the server have to end }
  finally
    Srv.Stop;
    Srv.Free;
  end;
  WriteLn('done');
end.
