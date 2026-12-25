program test_DeviceApi;

{ Console test runner for DeviceApi. A server on this computer plays
  the switch, with the answers of the book Mastering Python Networking.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyIO, TestKit, Json, Threading, HttpServer,
  ApiClient, DeviceApi;

type
  {$M+}
  TSite = class(TBaseHTTPRequestHandler)
  private
    procedure Answer(Code: Integer; const Text, Name, Value: string);
    function BodyOf: string;
  protected
    procedure WriteError(const Text: string); override;
  published
    procedure do_POST;
  end;
  {$M-}

  TServing = class(TThrThread)
  protected
    procedure Run; override;
  end;

var
  Server: THTTPServer;
  Serving: TServing;
  Host: string;

procedure TServing.Run;
begin
  Server.ServeForever(0.02);
end;

procedure TSite.WriteError(const Text: string);
begin
  if Text = '' then
    Exit;
end;

function TSite.BodyOf: string;
var
  Data: TByteArray;
begin
  Data := RFile.Read(StrToIntDef(Headers.Get('Content-Length'), 0));
  Result := '';
  SetLength(Result, Length(Data));
  if Data <> nil then
    Move(Data[0], Result[1], Length(Data));
end;

procedure TSite.Answer(Code: Integer; const Text, Name, Value: string);
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(Text));
  if Text <> '' then
    Move(Text[1], Data[0], Length(Text));
  SendResponse(Code);
  if Name <> '' then
    SendHeader(Name, Value);
  SendHeader('Content-Length', Length(Data));
  EndHeaders;
  if Data <> nil then
    WFile.Write(Data);
end;

const
  VERSION_ANSWER = '{"modelName": "DCS-7050QX-32-F", "version": "4.16.6M"}';
  NX_VERSION = '{"jsonrpc": "2.0", "result": {"body": ' +
    '{"kickstart_ver_str": "7.3(0)D1(1)"}}, "id": 1}';

var
  { what came last }
  Asked, Kind: string;

procedure TSite.do_POST;
var
  V, First: TJsonValue;
begin
  Asked := BodyOf;
  Kind := Headers.Get('Content-Type');
  V := Json.JsonParse(Asked);
  if Path = '/command-api' then
  begin
    First := Json.JsonGet(Json.JsonGet(V, 'params'), 'cmds').Items[0];
    if First.StringValue = 'show version' then
      Answer(200, '{"jsonrpc": "2.0", "id": 1, "result": [' +
        VERSION_ANSWER + ']}', '', '')
    else if First.StringValue = 'show verzion' then
      Answer(200, '{"jsonrpc": "2.0", "id": 1, "error": {"code": 1002, ' +
        '"message": "CLI command 2 of 2 ''show verzion'' failed: invalid ' +
        'command", "data": [{}, {"errors": ["Invalid input"]}]}}', '', '')
    else
      Answer(200, '{"jsonrpc": "2.0", "id": "1", "result": [{}, {}]}', '',
        '');
  end
  else if Path = '/other' then
    Answer(200, '{"jsonrpc": "2.0", "id": 9, "result": 1}', '', '')
  else if Path = '/login' then
    Answer(401, 'who are you?', '', '')
  else if V.Items[0].Values[2].Values[0].StringValue = 'show version' then
    Answer(200, NX_VERSION, '', '')
  else if V.Items[0].Values[1].StringValue = 'cli_ascii' then
    Answer(200, '{"jsonrpc": "2.0", "result": {"msg": "hostname lax"}, ' +
      '"id": 1}', '', '')
  else if V.Items[0].Values[2].Values[0].StringValue = 'wrong' then
    Answer(500, '[{"jsonrpc": "2.0", "result": null, "id": 1}, ' +
      '{"jsonrpc": "2.0", "error": {"code": -32602, "message": ' +
      '"Invalid params", "data": {"msg": "% Invalid command"}}, "id": 2}]',
      '', '')
  else
    Answer(200, '[{"jsonrpc": "2.0", "result": null, "id": 1}, ' +
      '{"jsonrpc": "2.0", "result": {"body": {"a": 1}}, "id": 2}]', '', '');
end;

procedure TestText;
var
  Got: string;
begin
  TestKit.CheckStr('{"jsonrpc": "2.0", "method": "add", "params": [1, 2], ' +
    '"id": 5}', DeviceApi.RpcRequest('add', Json.JsonParse('[1, 2]'), 5),
    'request');
  TestKit.CheckInt(3, DeviceApi.RpcResult(
    '{"jsonrpc": "2.0", "result": 3, "id": 5}', 5).IntValue, 'result');
  Got := '';
  try
    { from the JSON-RPC specification }
    DeviceApi.RpcResult('{"jsonrpc": "2.0", "error": {"code": -32601, ' +
      '"message": "Method not found"}, "id": "1"}');
  except
    on E: EDeviceApi do
      Got := Format('%d %s', [E.Code, E.Message]);
  end;
  TestKit.CheckStr('-32601 Method not found', Got, 'error');
  Got := '';
  try
    DeviceApi.RpcResult('[]');
  except
    on E: EDeviceApi do
      Got := E.Message;
  end;
  TestKit.CheckStr('no answer of JSON-RPC', Got, 'something else');
end;

procedure TestEapi;
var
  Api: TApiClient;
  Got: TJsonValues;
  Said: string;
begin
  Api := TApiClient.Create(Host);
  try
    Got := DeviceApi.RunEapi(Api, ['show version']);
    TestKit.CheckStr('{"jsonrpc": "2.0", "method": "runCmds", "params": ' +
      '{"version": 1, "cmds": ["show version"], "format": "json"}, ' +
      '"id": 1}', Asked, 'eAPI: request');
    TestKit.CheckStr('application/json', Kind, 'eAPI: type');
    TestKit.CheckInt(1, Length(Got), 'eAPI: one answer');
    TestKit.CheckStr(VERSION_ANSWER, Json.JsonDump(Got[0]), 'eAPI: answer');
    DeviceApi.ConfigureEapi(Api, ['interface ethernet 1/3',
      'switchport access vlan 100'], 'geheim');
    TestKit.CheckStr('{"jsonrpc": "2.0", "method": "runCmds", "params": ' +
      '{"version": 1, "cmds": [{"cmd": "enable", "input": "geheim"}, ' +
      '"configure", "interface ethernet 1/3", "switchport access vlan 100"' +
      ', "end"], "format": "json"}, "id": 1}', Asked, 'eAPI: configure');
    Said := '';
    try
      DeviceApi.RunEapi(Api, ['show verzion'], True);
    except
      on E: EDeviceApi do
        Said := Format('%d %d %s', [E.Code, Length(E.Answers),
          Json.JsonDump(E.Data)]);
    end;
    TestKit.CheckStr('1002 1 [{}, {"errors": ["Invalid input"]}]', Said,
      'eAPI: wrong command');
    TestKit.Check(Pos('"format": "text"', Asked) > 0, 'eAPI: as text');
    Said := '';
    try
      DeviceApi.CallRpc(Api, '/other', 'x', Json.JsonNull);
    except
      on E: EDeviceApi do
        Said := E.Message;
    end;
    TestKit.CheckStr('the answer to another request', Said, 'wrong number');
    Said := '';
    try
      DeviceApi.CallRpc(Api, '/login', 'x', Json.JsonNull);
    except
      on E: EApiError do
        Said := IntToStr(E.Status);
    end;
    TestKit.CheckStr('401', Said, 'not logged in');
  finally
    Api.Free;
  end;
end;

procedure TestNxApi;
var
  Api: TApiClient;
  Got: TJsonValues;
  Said: string;
begin
  Api := TApiClient.Create(Host);
  try
    Got := DeviceApi.RunNxApi(Api, ['show version']);
    { the payload of cisco_nxapi_2.py }
    TestKit.CheckStr('[{"jsonrpc": "2.0", "method": "cli", "params": ' +
      '{"cmd": "show version", "version": 1.2}, "id": 1}]', Asked,
      'NX-API: request');
    TestKit.CheckStr('application/json-rpc', Kind, 'NX-API: type');
    TestKit.CheckStr('7.3(0)D1(1)',
      Json.JsonGet(Got[0], 'kickstart_ver_str').StringValue,
      'NX-API: version');
    Got := DeviceApi.RunNxApi(Api, ['interface ethernet 2/12',
      'description foo-bar']);
    TestKit.CheckStr('null {"a": 1}', Json.JsonDump(Got[0]) + ' ' +
      Json.JsonDump(Got[1]), 'NX-API: two commands');
    Got := DeviceApi.RunNxApi(Api, ['show run | i hostname'], True);
    TestKit.CheckStr('hostname lax', Got[0].StringValue, 'NX-API: text');
    Said := '';
    try
      DeviceApi.RunNxApi(Api, ['wrong', 'worse']);
    except
      on E: EDeviceApi do
        Said := Format('%d %s %d', [E.Code, E.Message, Length(E.Answers)]);
    end;
    TestKit.CheckStr('-32602 Invalid params 1', Said,
      'NX-API: wrong command');
    Said := '';
    try
      DeviceApi.RunNxApi(Api, ['a', 'b', 'c']);
    except
      on E: EDeviceApi do
        Said := E.Message;
    end;
    TestKit.CheckStr('fewer answers than commands', Said,
      'NX-API: an answer is missing');
    TestKit.CheckInt(0, Length(DeviceApi.RunNxApi(Api, [])), 'no commands');
  finally
    Api.Free;
  end;
end;

begin
  Server := THTTPServer.Create('127.0.0.1', 0, TSite);
  Host := 'http://127.0.0.1:' + IntToStr(Server.ServerPort);
  Serving := TServing.Create;
  Serving.Start;
  try
    TestText;
    TestEapi;
    TestNxApi;
  finally
    Server.Shutdown;
    Serving.Join;
    Serving.Free;
    Server.ServerClose;
    Server.Free;
  end;
  Halt(TestKit.TestFinish);
end.
