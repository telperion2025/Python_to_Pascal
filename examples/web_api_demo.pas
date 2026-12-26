program web_api_demo;

{ Logs in to a web service and asks it for devices, as the books "Python for
  Security and Networking" and "Mastering Python Networking" do with
  requests. The service runs in this program: it takes a name and a password
  by HTTP Basic, gives out a signed token, and wants that token for
  everything else. One of its addresses is a switch that takes commands by
  Arista's eAPI. At the end a vulnerability of that switch is scored.
  Prints the same on every run. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyIO, Json, Threading, HttpServer, Jwt, WebAuth,
  ApiClient, DeviceApi, Cvss;

type
  { the methods do_GET and do_POST are found by their names, which needs this
    }
  {$M+}
  TService = class(TBaseHTTPRequestHandler)
  private
    procedure Answer(Code: Integer; const Text: string);
    { who sent the token; '' if it is missing or not good }
    function Caller: string;
  protected
    procedure WriteError(const Text: string); override;
  published
    procedure do_GET;
    procedure do_POST;
  end;
  {$M-}

  { the server runs in a thread, so that the program can ask it }
  TServing = class(TThrThread)
  protected
    procedure Run; override;
  end;

const
  { of the service alone; a real one is random and kept in a safe place }
  SIGNING_KEY = 'only for this demo, 32 bytes long';

var
  Server: THTTPServer;

procedure TServing.Run;
begin
  { looks every 0.02 seconds whether it should stop }
  Server.ServeForever(0.02);
end;

procedure TService.WriteError(const Text: string);
begin
  { the log would have the time in it }
  if Text = '' then
    Exit;
end;

procedure TService.Answer(Code: Integer; const Text: string);
var
  { the body goes out as bytes }
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(Text));
  Move(Text[1], Data[0], Length(Text));
  SendResponse(Code);
  SendHeader('Content-Type', 'application/json');
  { the client has to know where the answer ends }
  SendHeader('Content-Length', Length(Data));
  EndHeaders;
  WFile.Write(Data);
end;

function TService.Caller: string;
var
  Claims: TJsonValue;
begin
  { checks the signature with the key of the service; only this algorithm is
    allowed }
  try
    Claims := Jwt.Decode(WebAuth.ReadBearer(Headers.Get('Authorization')),
      SIGNING_KEY, PyTypes.TStringArray.Create('HS256'));
    Result := Json.JsonGet(Claims, 'sub').StringValue;
  except
    { changed, expired or no token at all }
    on E: EJwtError do
      Result := '';
  end;
end;

procedure TService.do_GET;
begin
  { everything needs the token }
  if Caller = '' then
    Answer(401, '{"error": "log in first"}')
  else if Path = '/devices?site=ulm' then
    Answer(200, '[{"name": "leaf1", "model": "DCS-7050QX-32-F"}, ' +
      '{"name": "leaf2", "model": "DCS-7050QX-32-F"}]')
  else
    Answer(404, '{"error": "nothing here"}');
end;

procedure TService.do_POST;
var
  Body: TByteArray;
  Text, User, Password: string;
  First: TJsonValue;
begin
  { the length is in the header; without it nothing is read }
  Body := RFile.Read(StrToIntDef(Headers.Get('Content-Length'), 0));
  Text := '';
  SetLength(Text, Length(Body));
  if Body <> nil then
    Move(Body[0], Text[1], Length(Body));
  { the only address that works without a token }
  if Path = '/login' then
  begin
    { name and password come with HTTP Basic }
    if WebAuth.ReadBasic(Headers.Get('Authorization'), User, Password) and
      (User = 'ann') and (Password = 'geheim') then
      { a real token would also have an end: exp }
      { the token says who it is, and is signed }
      Answer(200, '{"token": "' + Jwt.Encode(
        Json.JsonParse('{"sub": "ann", "role": "operator"}'),
        SIGNING_KEY) + '"}')
    else
      Answer(401, '{"error": "wrong name or password"}');
    Exit;
  end;
  { from here on the address is that of a switch }
  if Caller = '' then
  begin
    Answer(401, '{"error": "log in first"}');
    Exit;
  end;
  { the command stands in params, cmds, as eAPI wants it }
  First := Json.JsonGet(Json.JsonGet(Json.JsonParse(Text), 'params'),
    'cmds').Items[0];
  if First.StringValue = 'show version' then
    Answer(200, '{"jsonrpc": "2.0", "id": 1, "result": [{"modelName": ' +
      '"DCS-7050QX-32-F", "version": "4.16.6M"}]}')
  else
    { a real switch reports wrong commands like this, still with the status
      200 }
    Answer(200, '{"jsonrpc": "2.0", "id": 1, "error": {"code": 1002, ' +
      '"message": "CLI command 1 of 1 failed: invalid command"}}');
end;

procedure Ask(Api: TApiClient);
var
  Reply: TApiReply;
  List: TJsonValue;
  Answers: TJsonValues;
  Token: string;
  I: Integer;
begin
  { first without anything }
  Reply := Api.Get('/devices?site=ulm');
  WriteLn('without a login: ', Reply.Status, ' ', Reply.Reason, ', ',
    Json.JsonGet(Reply.Json, 'error').StringValue);

  { then with a wrong password }
  Api.UseBasic('ann', 'wrong');
  WriteLn('wrong password: ', Api.Send('POST', '/login').Status);
  Api.UseBasic('ann', 'geheim');
  Reply := Api.Send('POST', '/login');
  { raises an error unless the status says that all is well }
  Reply.Check;
  Token := Json.JsonGet(Reply.Json, 'token').StringValue;
  { the content of a token can be read by everybody; it is only protected
    against changes }
  WriteLn('the token says: ', Json.JsonDump(Jwt.UnverifiedClaims(Token)));

  Api.UseBearer(Token);
  { the client puts the fields into the address }
  List := Api.Get('/devices', ApiClient.Fields(['site', 'ulm'])).Json;
  for I := 0 to High(List.Items) do
    WriteLn('device ', Json.JsonGet(List.Items[I], 'name').StringValue, ', ',
      Json.JsonGet(List.Items[I], 'model').StringValue);

  { eAPI at another address than the usual one }
  Answers := DeviceApi.RunEapi(Api, ['show version'], False, '/leaf1');
  WriteLn('leaf1 runs EOS ',
    Json.JsonGet(Answers[0], 'version').StringValue);
  { a command with a spelling mistake }
  try
    DeviceApi.RunEapi(Api, ['show verzion'], False, '/leaf1');
  except
    on E: EDeviceApi do
      WriteLn('leaf1 says: ', E.Message);
  end;

  { one letter changed, and the signature does not fit any more }
  Token[Length(Token) div 2] := 'x';
  Api.UseBearer(Token);
  WriteLn('a changed token: ', Api.Get('/devices?site=ulm').Status);
end;

var
  Serving: TServing;
  Api: TApiClient;
  Score: TCvss;
begin
  { port 0: the system chooses a free one }
  Server := THTTPServer.Create('127.0.0.1', 0, TService);
  Serving := TServing.Create;
  Serving.Start;
  Api := TApiClient.Create('http://127.0.0.1:' +
    IntToStr(Server.ServerPort));
  try
    Ask(Api);
  finally
    Api.Free;
    { first the loop is told to stop, then the thread is waited for }
    Server.Shutdown;
    Serving.Join;
    Serving.Free;
    Server.ServerClose;
    Server.Free;
  end;

  { the letters say how it is reached and what it does }
  { reachable over the network, by anybody, and all is lost }
  Score := Cvss.ParseCvss('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H');
  WriteLn('score of the hole in it: ', Score.Base:0:1, ' ',
    Cvss.Severity(Score.Base));
end.
