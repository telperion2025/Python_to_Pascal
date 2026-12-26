unit DeviceApi;

{ DeviceApi - commands for network devices over HTTP: Arista's eAPI and
  Cisco's NX-API, and JSON-RPC in general.

    Api := TApiClient.Create('https://192.0.2.10');
    Api.UseBasic('admin', 'secret');
    Answers := DeviceApi.RunEapi(Api, ['show version']);
    WriteLn(Json.JsonGet(Answers[0], 'serialNumber').StringValue);

  Covers what chapter 3 of the book "Mastering Python Networking" does with
  jsonrpclib, pyeapi and requests. Written in Pascal from the JSON-RPC 2.0
  specification and from the requests and answers that the book shows; not
  translated from those packages. APIs with plain addresses, such as those
  of Cisco ACI and Meraki, need only ApiClient.

  Notes:
  - Devices often have a certificate of their own. Give the client a context
    that knows it, or one of Ssl.CreateUnverifiedContext in a laboratory.
  - A command that a device refuses raises EDeviceApi, with the answers to
    the commands before it.
  - Not here: batches and notifications of JSON-RPC, and NX-API's own
    message format of XML or ins_api. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, ApiClient;

type
  TJsonValues = array of TJsonValue;

  { the error of an answer }
  EDeviceApi = class(Exception)
  public
    { such as -32601 for a method that is not there }
    Code: Int64;
    { error.data, or null }
    Data: TJsonValue;
    { what the commands before the wrong one gave }
    Answers: TJsonValues;
  end;

{ the text of a request }
function RpcRequest(const Method: string; const Params: TJsonValue;
  Id: Int64 = 1): string;
{ the result in an answer; raises EDeviceApi for an error, or for the answer
  to another request }
function RpcResult(const Text: string; Id: Int64 = 1): TJsonValue;
{ both, over HTTP }
function CallRpc(Api: TApiClient; const Path, Method: string;
  const Params: TJsonValue): TJsonValue;

{ eAPI: runCmds. One answer for each command, as JSON; with AsText the
  screen is in the member output }
function RunEapi(Api: TApiClient; const Commands: array of string;
  AsText: Boolean = False; const Path: string = '/command-api'):
  TJsonValues;
{ enable, configure, the commands, end. EnablePassword: '' if none is
  asked for }
procedure ConfigureEapi(Api: TApiClient; const Commands: array of string;
  const EnablePassword: string = ''; const Path: string = '/command-api');

{ NX-API: the method cli, or cli_ascii with AsText. One answer for each
  command: the body of the result, or null if there is none }
function RunNxApi(Api: TApiClient; const Commands: array of string;
  AsText: Boolean = False; const Path: string = '/ins'): TJsonValues;

implementation

{ an object out of names and values in the same order }
function Named(const Names: array of string; const Values: array of
  TJsonValue): TJsonValue;
var
  Keys: TStringArray;
  I: Integer;
begin
  Keys := nil;
  SetLength(Keys, Length(Names));
  for I := 0 to High(Names) do
    Keys[I] := Names[I];
  Result := Json.JsonObject(Keys, Values);
end;

{ null also if V is no object or has no such member, so calls can be nested
  without checks }
function Member(const V: TJsonValue; const Name: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Name then
        Exit(V.Values[I]);
  Result := Json.JsonNull;
end;

{ a request of JSON-RPC 2.0 }
function RequestValue(const Method: string; const Params: TJsonValue;
  Id: Int64): TJsonValue;
var
  Version, Verb, Number: TJsonValue;
begin
  Version := Json.JsonString('2.0');
  Verb := Json.JsonString(Method);
  Number := Json.JsonInt(Id);
  { in the order of the examples of the makers }
  Result := Named(['jsonrpc', 'method', 'params', 'id'],
    [Version, Verb, Params, Number]);
end;

function RpcRequest(const Method: string; const Params: TJsonValue;
  Id: Int64): string;
begin
  Result := Json.JsonDump(RequestValue(Method, Params, Id));
end;

{ raises for an error; Before is what was already there }
procedure CheckError(const Answer: TJsonValue; const Before: TJsonValues);
var
  Err, Text: TJsonValue;
  E: EDeviceApi;
begin
  Err := Member(Answer, 'error');
  { a missing error is null too }
  if Err.Kind = jkNull then
    Exit;
  Text := Member(Err, 'message');
  if Text.Kind = jkString then
    E := EDeviceApi.Create(Text.StringValue)
  else
    E := EDeviceApi.Create('error: ' + Json.JsonDump(Err));
  { 0 if there is no code }
  E.Code := Member(Err, 'code').IntValue;
  { kept as it is, since each maker puts something else there }
  E.Data := Member(Err, 'data');
  E.Answers := Before;
  raise E;
end;

function IsAnswer(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkObject) and (Member(V, 'jsonrpc').Kind = jkString);
end;

{ the result out of an answer; raises if it is an error or belongs to another
  request }
function RpcResult(const Text: string; Id: Int64): TJsonValue;
var
  V, Got: TJsonValue;
begin
  V := Json.JsonParse(Text);
  if not IsAnswer(V) then
    raise EDeviceApi.Create('no answer of JSON-RPC');
  { before the number, as an error can come with the number null }
  CheckError(V, nil);
  Got := Member(V, 'id');
  { some devices send the number back as a text }
  if not ((Got.Kind = jkNumber) and (Got.IntValue = Id)) and
    not ((Got.Kind = jkString) and (Got.StringValue = IntToStr(Id))) then
    raise EDeviceApi.Create('the answer to another request');
  Result := Member(V, 'result');
end;

{ An error may come with a status of 400 or 500: then what is written in the
  answer says more. A login that was refused has no such answer. }
function Post(Api: TApiClient; const Path, Body, ContentType: string):
  string;
var
  Reply: TApiReply;
  V: TJsonValue;
  Useful: Boolean;
begin
  Reply := Api.Send('POST', Path, Body, ContentType);
  if not Reply.Ok then
  begin
    Useful := False;
    try
      V := Json.JsonParse(Reply.Text);
      { NX-API answers a list of requests with a list }
      if V.Kind = jkArray then
        Useful := (V.Items <> nil) and IsAnswer(V.Items[0])
      else
        Useful := IsAnswer(V);
    except
      { not JSON: probably a page of a web server }
      on EJsonError do
        ;
    end;
    if not Useful then
      { raises with the status }
      Reply.Check;
  end;
  Result := Reply.Text;
end;

{ one call of any method }
function CallRpc(Api: TApiClient; const Path, Method: string;
  const Params: TJsonValue): TJsonValue;
begin
  Result := RpcResult(Post(Api, Path, RpcRequest(Method, Params),
    'application/json'));
end;

{ Arista EOS: one request with a list of commands, which all run in one
  session }
{ ---- eAPI ---- }

function RunValues(Api: TApiClient; const Commands: array of TJsonValue;
  AsText: Boolean; const Path: string): TJsonValues;
var
  List, Version, Form, Params, Got: TJsonValue;
  I: Integer;
begin
  List := Json.JsonArray(Commands);
  { the version of the format of the answers; 1 stays the same between
    releases }
  Version := Json.JsonInt(1);
  if AsText then
    Form := Json.JsonString('text')
  else
    Form := Json.JsonString('json');
  Params := Named(['version', 'cmds', 'format'], [Version, List, Form]);
  Result := nil;
  try
    Got := CallRpc(Api, Path, 'runCmds', Params);
  except
    on E: EDeviceApi do
    begin
      { data holds the answers, and last the one with what went wrong }
      if E.Data.Kind = jkArray then
      begin
        { the answers before the failure go into the exception, as those
          commands did run }
        SetLength(E.Answers, Length(E.Data.Items));
        for I := 0 to High(E.Data.Items) do
          E.Answers[I] := E.Data.Items[I];
        if (E.Answers <> nil) and
          (Member(E.Answers[High(E.Answers)], 'errors').Kind = jkArray) then
          SetLength(E.Answers, Length(E.Answers) - 1);
      end;
      { the same exception, now with the answers }
      raise;
    end;
  end;
  if Got.Kind <> jkArray then
    raise EDeviceApi.Create('no list of answers');
  SetLength(Result, Length(Got.Items));
  for I := 0 to High(Got.Items) do
    Result[I] := Got.Items[I];
end;

function RunEapi(Api: TApiClient; const Commands: array of string;
  AsText: Boolean; const Path: string): TJsonValues;
var
  Values: TJsonValues;
  I: Integer;
begin
  Values := nil;
  SetLength(Values, Length(Commands));
  for I := 0 to High(Commands) do
    Values[I] := Json.JsonString(Commands[I]);
  Result := RunValues(Api, Values, AsText, Path);
end;

{ enable, configure, the commands, end; nothing is done after the first that
  fails }
procedure ConfigureEapi(Api: TApiClient; const Commands: array of string;
  const EnablePassword: string; const Path: string);
var
  Values: TJsonValues;
  Command, Input: TJsonValue;
  I: Integer;
begin
  Values := nil;
  SetLength(Values, Length(Commands) + 3);
  Command := Json.JsonString('enable');
  if EnablePassword = '' then
    Values[0] := Command
  else
  begin
    { a command with input, for the question about the password }
    Input := Json.JsonString(EnablePassword);
    Values[0] := Named(['cmd', 'input'], [Command, Input]);
  end;
  Values[1] := Json.JsonString('configure');
  for I := 0 to High(Commands) do
    Values[I + 2] := Json.JsonString(Commands[I]);
  Values[High(Values)] := Json.JsonString('end');
  RunValues(Api, Values, False, Path);
end;

{ Cisco NX-OS: a request for each command, all sent together }
{ ---- NX-API ---- }

function RunNxApi(Api: TApiClient; const Commands: array of string;
  AsText: Boolean; const Path: string): TJsonValues;
var
  Requests, Answers: TJsonValues;
  Command, Version, Params, V, Got, Body: TJsonValue;
  Method: string;
  I: Integer;
begin
  Result := nil;
  if Length(Commands) = 0 then
    Exit;
  Method := 'cli';
  if AsText then
    { the output as text and not as JSON }
    Method := 'cli_ascii';
  Requests := nil;
  SetLength(Requests, Length(Commands));
  for I := 0 to High(Commands) do
  begin
    Command := Json.JsonString(Commands[I]);
    { the version of the command, fixed by Cisco }
    Version := Json.JsonNumber(1.2);
    Params := Named(['cmd', 'version'], [Command, Version]);
    { the numbers start at 1 and tell the order }
    Requests[I] := RequestValue(Method, Params, I + 1);
  end;
  V := Json.JsonArray(Requests);
  V := Json.JsonParse(Post(Api, Path, Json.JsonDump(V),
    'application/json-rpc'));
  Answers := nil;
  { a list only if there were several requests }
  if V.Kind = jkArray then
  begin
    SetLength(Answers, Length(V.Items));
    for I := 0 to High(V.Items) do
      Answers[I] := V.Items[I];
  end
  else
  begin
    SetLength(Answers, 1);
    Answers[0] := V;
  end;
  for I := 0 to High(Answers) do
  begin
    if not IsAnswer(Answers[I]) then
      raise EDeviceApi.Create('no answer of JSON-RPC');
    { with the answers up to here }
    CheckError(Answers[I], Result);
    Got := Member(Answers[I], 'result');
    if AsText then
      Body := Member(Got, 'msg')
    else
      Body := Member(Got, 'body');
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Body;
  end;
  { the device stops after an error, but also says so; this is for all other
    cases }
  if Length(Result) <> Length(Commands) then
    raise EDeviceApi.Create('fewer answers than commands');
end;

end.
