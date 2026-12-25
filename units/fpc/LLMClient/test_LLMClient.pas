program test_LLMClient;

{ Console test runner for LLMClient and LLMTransport. A server in this
  program plays the services, with answers in the forms that the
  documentation of the Claude Messages API, the OpenAI Responses API and
  Chat Completions gives; nothing leaves the computer. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

{$IF DEFINED(LINUX) OR DEFINED(WINDOWS)}{$DEFINE LLM_SOCKETX}{$ENDIF}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  SysUtils, Classes, SyncObjs, Sockets, PyTypes, Json, TestKit,
  {$IFDEF LLM_SOCKETX} SocketX, Ssl, {$ENDIF}
  LLMTransport, LLMClient;

{$IFDEF LLM_SOCKETX}
type
  TCertFile = record
    Name, Text: string;
  end;

{$I ../Ssl/ssl_certs.inc}
{$ENDIF}

{ ---- the server ---- }

type
  TAnswer = record
    { the status line without HTTP/1.1, and the headers }
    Head: string;
    Pieces: TStringArray;
    { before the second piece, wait until the client has the first }
    Gated: Boolean;
    { keep the connection open without a word }
    Silent: Boolean;
  end;

  TMock = class(TThread)
  private
    FLock: TCriticalSection;
    FAnswers: array of TAnswer;
    FListener, FConn: LongInt;
    FStopping: Boolean;
    procedure Serve;
  protected
    procedure Open; virtual;
    function Accept: Boolean; virtual;
    function Recv: string; virtual;
    procedure Send(const S: string); virtual;
    procedure CloseConn; virtual;
    procedure CloseListener; virtual;
    procedure Execute; override;
  public
    Port: Integer;
    Requests: TStringArray;
    Gate: TEvent;
    { ends a silent answer; stays set until the server has seen it }
    Hush: TEvent;
    { the gate did not open }
    Stuck: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Push(const Answer: TAnswer);
    { a stream, in pieces of the size given }
    procedure Stream(const Events: string; PieceSize: Integer = 100000);
    procedure Plain(const Status, Body: string; const Headers: string = '');
    function Count: Integer;
    { the JSON body of a request, counted from 0 }
    function Body(I: Integer): TJsonValue;
    function Head(I: Integer): string;
    procedure Reset;
  end;

constructor TMock.Create;
begin
  FLock := TCriticalSection.Create;
  Gate := TEvent.Create(nil, True, False, '');
  Hush := TEvent.Create(nil, False, False, '');
  Open;
  inherited Create(False);
end;

destructor TMock.Destroy;
var
  S: LongInt;
  Addr: TInetSockAddr;
begin
  { a last connection wakes the thread }
  FStopping := True;
  Gate.SetEvent;
  Hush.SetEvent;
  S := fpSocket(AF_INET, SOCK_STREAM, 0);
  FillChar(Addr, SizeOf(Addr), 0);
  Addr.sin_family := AF_INET;
  Addr.sin_port := htons(Port);
  Addr.sin_addr := StrToNetAddr('127.0.0.1');
  fpConnect(S, @Addr, SizeOf(Addr));
  CloseSocket(S);
  WaitFor;
  CloseListener;
  Gate.Free;
  Hush.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TMock.Open;
var
  Addr: TInetSockAddr;
  Len: TSockLen;
begin
  FListener := fpSocket(AF_INET, SOCK_STREAM, 0);
  FillChar(Addr, SizeOf(Addr), 0);
  Addr.sin_family := AF_INET;
  Addr.sin_addr := StrToNetAddr('127.0.0.1');
  if (fpBind(FListener, @Addr, SizeOf(Addr)) <> 0) or
    (fpListen(FListener, 5) <> 0) then
    raise Exception.Create('the test server cannot listen');
  Len := SizeOf(Addr);
  fpGetSockName(FListener, @Addr, @Len);
  Port := ntohs(Addr.sin_port);
end;

function TMock.Accept: Boolean;
begin
  FConn := fpAccept(FListener, nil, nil);
  Result := FConn >= 0;
end;

function TMock.Recv: string;
var
  N: Integer;
begin
  SetLength(Result, 65536);
  N := fpRecv(FConn, @Result[1], Length(Result), 0);
  if N < 0 then
    N := 0;
  SetLength(Result, N);
end;

procedure TMock.Send(const S: string);
var
  Done, N: Integer;
begin
  Done := 0;
  while Done < Length(S) do
  begin
    N := fpSend(FConn, @S[Done + 1], Length(S) - Done,
      {$IFDEF LINUX} MSG_NOSIGNAL {$ELSE} 0 {$ENDIF});
    if N <= 0 then
      Exit;
    Inc(Done, N);
  end;
end;

procedure TMock.CloseConn;
begin
  fpShutdown(FConn, 1);
  CloseSocket(FConn);
end;

procedure TMock.CloseListener;
begin
  CloseSocket(FListener);
end;

procedure TMock.Serve;
var
  Request, Piece: string;
  P, Q, Size, I: Integer;
  Answer: TAnswer;
  Found: Boolean;
begin
  Request := '';
  repeat
    Piece := Recv;
    if Piece = '' then
      Exit;
    Request := Request + Piece;
    P := Pos(#13#10#13#10, Request);
    Size := 0;
    Q := Pos('content-length:', LowerCase(Request));
    if (P > 0) and (Q > 0) then
      Size := StrToInt(Trim(Copy(Request, Q + 15,
        Pos(#13, Copy(Request, Q + 15, 30)) - 1)));
  until (P > 0) and (Length(Request) >= P + 3 + Size);

  FLock.Acquire;
  try
    Insert(Request, Requests, Length(Requests));
    Found := FAnswers <> nil;
    if Found then
    begin
      Answer := FAnswers[0];
      Delete(FAnswers, 0, 1);
    end;
  finally
    FLock.Release;
  end;
  { without an answer left, the connection just closes }
  if not Found then
    Exit;
  if Answer.Silent then
  begin
    Hush.WaitFor(20000);
    Exit;
  end;
  Send('HTTP/1.1 ' + Answer.Head + #13#10#13#10);
  for I := 0 to High(Answer.Pieces) do
  begin
    if Answer.Gated and (I = 1) then
      if Gate.WaitFor(20000) <> wrSignaled then
        Stuck := True;
    Send(Answer.Pieces[I]);
  end;
end;

procedure TMock.Execute;
begin
  while not FStopping do
    if Accept then
      try
        if not FStopping then
          Serve;
      finally
        CloseConn;
      end;
end;

procedure TMock.Push(const Answer: TAnswer);
begin
  FLock.Acquire;
  try
    Insert(Answer, FAnswers, Length(FAnswers));
  finally
    FLock.Release;
  end;
end;

procedure TMock.Stream(const Events: string; PieceSize: Integer);
var
  Answer: TAnswer;
  I: Integer;
begin
  Answer := Default(TAnswer);
  Answer.Head := '200 OK'#13#10'Content-Type: text/event-stream; ' +
    'charset=utf-8'#13#10'Connection: close';
  I := 1;
  while I <= Length(Events) do
  begin
    Insert(Copy(Events, I, PieceSize), Answer.Pieces, Length(Answer.Pieces));
    Inc(I, PieceSize);
  end;
  Push(Answer);
end;

procedure TMock.Plain(const Status, Body, Headers: string);
var
  Answer: TAnswer;
begin
  Answer := Default(TAnswer);
  Answer.Head := Status + #13#10'Content-Type: application/json'#13#10 +
    Headers + 'Content-Length: ' + IntToStr(Length(Body));
  Answer.Pieces := TStringArray.Create(Body);
  Push(Answer);
end;

function TMock.Count: Integer;
begin
  FLock.Acquire;
  Result := Length(Requests);
  FLock.Release;
end;

function TMock.Body(I: Integer): TJsonValue;
var
  S: string;
begin
  FLock.Acquire;
  try
    S := '{}';
    if I <= High(Requests) then
      S := Copy(Requests[I], Pos(#13#10#13#10, Requests[I]) + 4, MaxInt);
  finally
    FLock.Release;
  end;
  Result := Json.JsonParse(S);
end;

function TMock.Head(I: Integer): string;
begin
  FLock.Acquire;
  try
    Result := '';
    if I <= High(Requests) then
      Result := Copy(Requests[I], 1, Pos(#13#10#13#10, Requests[I]) + 1);
  finally
    FLock.Release;
  end;
end;

procedure TMock.Reset;
begin
  FLock.Acquire;
  Requests := nil;
  FAnswers := nil;
  Gate.ResetEvent;
  FLock.Release;
end;

{$IFDEF LLM_SOCKETX}
type
  TTlsMock = class(TMock)
  private
    FServer, FSock: TPySocket;
    FContext: TSSLContext;
  protected
    procedure Open; override;
    function Accept: Boolean; override;
    function Recv: string; override;
    procedure Send(const S: string); override;
    procedure CloseConn; override;
    procedure CloseListener; override;
  public
    CertFile: string;
    constructor Create(const ACertFile: string);
  end;

constructor TTlsMock.Create(const ACertFile: string);
begin
  CertFile := ACertFile;
  inherited Create;
end;

procedure TTlsMock.Open;
begin
  FContext := Ssl.CreateDefaultContext(PurposeClientAuth);
  FContext.LoadCertChain(CertFile);
  FServer := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := FServer.GetSockName.Port;
end;

function TTlsMock.Accept: Boolean;
var
  Peer: TSockAddress;
  Raw: TPySocket;
begin
  FSock := nil;
  Raw := FServer.Accept(Peer);
  try
    { a client that does not trust the certificate leaves here }
    try
      FSock := FContext.WrapSocket(Raw, True);
      Result := True;
    except
      on Exception do
        Result := False;
    end;
  finally
    Raw.Free;
  end;
end;

function TTlsMock.Recv: string;
begin
  try
    Result := FSock.RecvStr(65536);
  except
    on Exception do
      Result := '';
  end;
end;

procedure TTlsMock.Send(const S: string);
begin
  try
    FSock.SendAllStr(S);
  except
    on Exception do
      ;
  end;
end;

procedure TTlsMock.CloseConn;
begin
  FreeAndNil(FSock);
end;

procedure TTlsMock.CloseListener;
begin
  FServer.Free;
  FContext.Free;
end;
{$ENDIF}

{ ---- helpers ---- }

{ JSON with ` for " }
function J(const S: string): string;
begin
  Result := StringReplace(S, '`', '"', [rfReplaceAll]);
end;

function Ev(const Data: string; const Name: string = ''): string;
begin
  Result := '';
  if Name <> '' then
    Result := 'event: ' + Name + #10;
  Result := Result + 'data: ' + J(Data) + #10#10;
end;

{ a value inside a JSON value: 'messages.0.role'; '' if it is not there }
function At(const V: TJsonValue; const Path: string): string;
var
  Cur, Next: TJsonValue;
  Part: string;
  I, N: Integer;
  Found: Boolean;
begin
  Cur := V;
  for Part in Path.Split(['.']) do
  begin
    Found := False;
    if (Cur.Kind = jkArray) and TryStrToInt(Part, N) and
      (N < Length(Cur.Items)) then
    begin
      Next := Cur.Items[N];
      Found := True;
    end
    else if Cur.Kind = jkObject then
      for I := 0 to High(Cur.Keys) do
        if Cur.Keys[I] = Part then
        begin
          Next := Cur.Values[I];
          Found := True;
        end;
    if not Found then
      Exit('');
    Cur := Next;
  end;
  if Cur.Kind = jkString then
    Result := Cur.StringValue
  else
    Result := Json.JsonDump(Cur, -1, True);
end;

type
  TProbe = class
  public
    Text, Thoughts: string;
    Pieces: Integer;
    Deny: Boolean;
    Asked: string;
    CancelIn: TLLMChat;
    Opens: TEvent;
    procedure OnText(const Piece: string);
    procedure OnThinking(const Piece: string);
    procedure OnCall(const Call: TLLMToolCall; var Allow: Boolean);
    function Weather(const Args: TJsonValue): string;
    procedure Clear;
  end;

procedure TProbe.OnText(const Piece: string);
begin
  Text := Text + Piece;
  Inc(Pieces);
  if Opens <> nil then
    Opens.SetEvent;
  if CancelIn <> nil then
    CancelIn.Cancel;
end;

procedure TProbe.OnThinking(const Piece: string);
begin
  Thoughts := Thoughts + Piece;
end;

procedure TProbe.OnCall(const Call: TLLMToolCall; var Allow: Boolean);
begin
  Asked := Asked + Call.Name + ' ' + Call.ArgumentsText + ';';
  Allow := not Deny;
end;

function TProbe.Weather(const Args: TJsonValue): string;
begin
  Result := 'Sunny in ' + LLMClient.ArgStr(Args, 'location');
end;

procedure TProbe.Clear;
begin
  Text := '';
  Thoughts := '';
  Pieces := 0;
  Asked := '';
  CancelIn := nil;
  Opens := nil;
end;

function Add(const Args: TJsonValue): string;
begin
  Result := IntToStr(LLMClient.ArgInt(Args, 'a') +
    LLMClient.ArgInt(Args, 'b', 10));
end;

function Stops(const Args: TJsonValue): string;
begin
  Result := '';
  Abort;
end;

var
  PlainText: string;

procedure TakePlain(const Piece: string);
begin
  PlainText := PlainText + Piece;
end;

var
  Mock: TMock;
  Probe: TProbe;
  { which backend the clients get }
  UseFcl: Boolean;
  Backend: string;

function Client(Protocol: TLLMProtocol): TLLMClient;
begin
  Result := TLLMClient.Create(Protocol, Format('http://127.0.0.1:%d/v1',
    [Mock.Port]), 'test-model', 'key-1');
  Result.TimeoutSec := 20;
  Result.RetryDelaySec := 0.01;
  if UseFcl then
    Result.Transport := TLLMFclTransport.Create;
end;

function LocationSchema: TJsonValue;
begin
  Result := LLMClient.ToolSchema;
  LLMClient.AddParam(Result, 'location', 'string', 'City name');
end;

function NewChat(C: TLLMClient): TLLMChat;
begin
  Result := TLLMChat.Create(C);
  Result.OnText := @Probe.OnText;
  Result.OnThinking := @Probe.OnThinking;
  Probe.Clear;
  Mock.Reset;
end;

{ ---- streams, as in the documentation ---- }

function ClaudeStart: string;
begin
  Result := Ev('{`type`:`message_start`,`message`:{`id`:`msg_01`,`type`:' +
    '`message`,`role`:`assistant`,`model`:`claude-x`,`stop_sequence`:null,' +
    '`usage`:{`input_tokens`:472,`cache_read_input_tokens`:100,' +
    '`output_tokens`:2},`content`:[],`stop_reason`:null}}', 'message_start');
end;

function ClaudeBlock(Index: Integer; const Start: string;
  const Deltas: array of string): string;
var
  I: Integer;
begin
  Result := Ev(Format('{`type`:`content_block_start`,`index`:%d,' +
    '`content_block`:%s}', [Index, Start]), 'content_block_start');
  for I := 0 to High(Deltas) do
    Result := Result + Ev(Format('{`type`:`content_block_delta`,`index`:%d,' +
      '`delta`:%s}', [Index, Deltas[I]]), 'content_block_delta');
  Result := Result + Ev(Format('{`type`:`content_block_stop`,`index`:%d}',
    [Index]), 'content_block_stop');
end;

function ClaudeEnd(const Reason: string; const More: string = ''): string;
begin
  Result := Ev('{`type`:`message_delta`,`delta`:{`stop_reason`:`' + Reason +
    '`,`stop_sequence`:null' + More + '},`usage`:{`output_tokens`:89}}',
    'message_delta') + Ev('{`type`:`message_stop`}', 'message_stop');
end;

function ClaudeText(const Text: string; const Reason: string = 'end_turn'):
  string;
begin
  Result := ClaudeStart + ClaudeBlock(0, '{`type`:`text`,`text`:``}',
    ['{`type`:`text_delta`,`text`:`' + Text + '`}']) + ClaudeEnd(Reason);
end;

function ClaudeTool: string;
begin
  Result := ClaudeStart +
    ClaudeBlock(0, '{`type`:`thinking`,`thinking`:``,`signature`:``}',
      ['{`type`:`thinking_delta`,`thinking`:`I need `}',
       '{`type`:`thinking_delta`,`thinking`:`the weather.`}',
       '{`type`:`signature_delta`,`signature`:`EqQBCg==`}']) +
    Ev('{`type`: `ping`}', 'ping') +
    Ev('{`type`: `not_known_yet`, `x`: [1]}', 'not_known_yet') +
    ClaudeBlock(1, '{`type`:`text`,`text`:``}',
      ['{`type`:`text_delta`,`text`:`Okay`}',
       '{`type`:`text_delta`,`text`:`, d\u00e9j\u00e0 vu:`}']) +
    ClaudeBlock(2, '{`type`:`tool_use`,`id`:`toolu_1`,`name`:`get_weather`,' +
      '`input`:{}}',
      ['{`type`:`input_json_delta`,`partial_json`:``}',
       '{`type`:`input_json_delta`,`partial_json`:`{\`location\`:`}',
       '{`type`:`input_json_delta`,`partial_json`:` \`San`}',
       '{`type`:`input_json_delta`,`partial_json`:` Francisco\`}`}']) +
    ClaudeBlock(3, '{`type`:`tool_use`,`id`:`toolu_2`,`name`:`get_weather`,' +
      '`input`:{}}', []) +
    ClaudeEnd('tool_use');
end;

{ ---- server-sent events ---- }

function Events(const S: string; Size: Integer): string;
var
  Parser: TSSEParser;
  I: Integer;
  Event, Data: string;
begin
  Result := '';
  Parser := TSSEParser.Create;
  try
    I := 1;
    while I <= Length(S) do
    begin
      Parser.Feed(Copy(S, I, Size));
      Inc(I, Size);
      while Parser.Next(Event, Data) do
        Result := Result + Event + '=' + Data + '|';
    end;
  finally
    Parser.Free;
  end;
end;

procedure TestSSE;
const
  Source: array[0..8, 0..1] of string = (
    ('data: a'#10#10, 'message=a|'),
    ('event: x'#10'data: a'#10'data: b'#10#10'data:c'#10#10,
      'x=a'#10'b|message=c|'),
    ('data: a'#13#10#13#10'data: b'#13#10#13#10, 'message=a|message=b|'),
    ('data: a'#13#13'data: b'#13#13, 'message=a|message=b|'),
    (#$EF#$BB#$BF'data: a'#10#10, 'message=a|'),
    (': comment'#10'id: 1'#10'retry: 5'#10'data:  two'#10#10,
      'message= two|'),
    { an event without data is none, and loses its name }
    ('event: x'#10#10'data: a'#10#10, 'message=a|'),
    ('data'#10#10'data: '#10#10, 'message=|message=|'),
    { the last one is not complete }
    ('data: a'#10#10'data: b'#10, 'message=a|'));
var
  I, Size: Integer;
begin
  for I := 0 to High(Source) do
    for Size in TIntArray.Create(1, 2, 3, 7, 1000) do
      TestKit.CheckStr(Source[I, 1], Events(Source[I, 0], Size),
        Format('sse %d in pieces of %d', [I, Size]));
  TestKit.CheckStr('', Events('', 1), 'sse empty');
end;

{ ---- Claude ---- }

procedure TestClaude;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
  B: TJsonValue;
  Size: Integer;
begin
  for Size in TIntArray.Create(1, 17, 100000) do
  begin
    C := Client(lpAnthropic);
    Chat := NewChat(C);
    try
      if Size = 1 then
        C.SetHeader('anthropic-beta', 'some-beta');
      Chat.System := 'Be brief.';
      Chat.AddTool('get_weather', 'Weather', LocationSchema, @Probe.Weather);
      Mock.Stream(ClaudeTool, Size);
      Mock.Stream(ClaudeText('Sunny.'), Size);
      Reply := Chat.Ask('What is the weather?');
      TestKit.CheckStr('Sunny.', Reply.Text, Backend + 'claude text');
      TestKit.CheckStr('Okay, d'#$C3#$A9'j'#$C3#$A0' vu:Sunny.', Probe.Text,
        Backend + 'claude pieces');
      TestKit.CheckStr('I need the weather.', Probe.Thoughts,
        Backend + 'claude thinking');
      TestKit.Check(Reply.Stop = lsEnd, Backend + 'claude stop');
      TestKit.Check(Reply.Kept, Backend + 'claude kept');
      TestKit.CheckStr('msg_01', Reply.Id, 'claude id');
      TestKit.CheckStr('claude-x', Reply.Model, 'claude model');
      TestKit.CheckInt64(572, Reply.Usage.InputTokens, 'claude input tokens');
      TestKit.CheckInt64(100, Reply.Usage.CachedTokens, 'claude cached');
      TestKit.CheckInt64(89, Reply.Usage.OutputTokens, 'claude output');
      TestKit.CheckInt64(178, Chat.Usage.OutputTokens, 'claude sum');

      TestKit.CheckInt(2, Mock.Count, Backend + 'claude requests');
      TestKit.Check(Pos('POST /v1/messages HTTP/1.1'#13#10, Mock.Head(0)) = 1,
        Backend + 'claude path');
      TestKit.Check(Pos('x-api-key: key-1'#13#10, Mock.Head(0)) > 0,
        Backend + 'claude key');
      TestKit.Check(Pos('anthropic-version: 2026-10-21'#13#10,
        Mock.Head(0)) > 0, Backend + 'claude version');
      TestKit.CheckBool(Size = 1, Pos('anthropic-beta: some-beta',
        Mock.Head(0)) > 0, Backend + 'claude header of the caller');
      B := Mock.Body(0);
      TestKit.CheckStr(J('{`model`:`test-model`,`max_tokens`:64000,' +
        '`system`:`Be brief.`,`tools`:[{`name`:`get_weather`,`description`:' +
        '`Weather`,`input_schema`:{`type`:`object`,`properties`:{`location`:' +
        '{`type`:`string`,`description`:`City name`}},`required`:' +
        '[`location`],`additionalProperties`:false}}],`messages`:[{`role`:' +
        '`user`,`content`:`What is the weather?`}],`stream`:true}'),
        Json.JsonDump(B, -1, True), Backend + 'claude first request');
      { the answer goes back as it came, the results in one message }
      B := Mock.Body(1);
      TestKit.CheckStr(J('[{`type`:`thinking`,`thinking`:`I need the ' +
        'weather.`,`signature`:`EqQBCg==`},{`type`:`text`,`text`:`Okay, ' +
        'd\u00e9j\u00e0 vu:`},{`type`:`tool_use`,`id`:`toolu_1`,`name`:' +
        '`get_weather`,`input`:{`location`:`San Francisco`}},{`type`:' +
        '`tool_use`,`id`:`toolu_2`,`name`:`get_weather`,`input`:{}}]'),
        At(B, 'messages.1.content'), Backend + 'claude replay');
      TestKit.CheckStr(J('[{`type`:`tool_result`,`tool_use_id`:`toolu_1`,' +
        '`content`:`Sunny in San Francisco`},{`type`:`tool_result`,' +
        '`tool_use_id`:`toolu_2`,`content`:`the argument location is ' +
        'missing`,`is_error`:true}]'), At(B, 'messages.2.content'),
        Backend + 'claude results');
      TestKit.CheckInt(4, Length(Chat.Messages.Items), 'claude history');
    finally
      Chat.Free;
      C.Free;
    end;
  end;
end;

procedure TestClaudeStops;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
begin
  C := Client(lpAnthropic);
  Chat := NewChat(C);
  try
    Chat.AddTool('get_weather', 'Weather', LocationSchema, @Probe.Weather);

    { cut off in the text: kept }
    Mock.Stream(ClaudeText('Once upon', 'max_tokens'));
    Reply := Chat.Ask('Tell a story');
    TestKit.Check((Reply.Stop = lsLength) and Reply.Kept, 'cut text');
    TestKit.CheckInt(2, Length(Chat.Messages.Items), 'cut text history');

    { cut off in reasoning after the text: only the text goes back }
    Mock.Stream(ClaudeStart + ClaudeBlock(0, '{`type`:`text`,`text`:``}',
      ['{`type`:`text_delta`,`text`:`Well`}']) + ClaudeBlock(1,
      '{`type`:`thinking`,`thinking`:``,`signature`:``}',
      ['{`type`:`thinking_delta`,`thinking`:`hm`}']) +
      ClaudeEnd('max_tokens'));
    Reply := Chat.Ask('Go on');
    TestKit.CheckStr(J('[{`type`:`text`,`text`:`Well`}]'),
      At(Chat.Messages, '3.content'), 'cut reasoning');

    { cut off inside a call: not run, not kept }
    Mock.Stream(ClaudeStart + ClaudeBlock(0, '{`type`:`tool_use`,`id`:`t`,' +
      '`name`:`get_weather`,`input`:{}}', ['{`type`:`input_json_delta`,' +
      '`partial_json`:`{\`location\`: \`Pa`}']) + ClaudeEnd('max_tokens'));
    Reply := Chat.Ask('Weather?');
    TestKit.Check((Reply.Stop = lsLength) and not Reply.Kept, 'cut call');
    TestKit.CheckInt(4, Length(Chat.Messages.Items), 'cut call history');
    TestKit.CheckInt(3, Mock.Count, 'cut call not run');

    { refused }
    Mock.Stream(ClaudeStart + ClaudeEnd('refusal',
      ',`stop_details`:{`type`:`refusal`,`category`:`cyber`,`explanation`:' +
      '`Not this.`}'));
    Reply := Chat.Ask('Something bad');
    TestKit.Check((Reply.Stop = lsRefusal) and not Reply.Kept, 'refusal');
    TestKit.CheckStr('Not this.', Reply.Refusal, 'refusal text');
    TestKit.CheckInt(4, Length(Chat.Messages.Items), 'refusal history');

    { a tool of the service pauses }
    Mock.Stream(ClaudeText('Searching', 'pause_turn'));
    Mock.Stream(ClaudeText('Found'));
    Reply := Chat.Ask('Search');
    TestKit.CheckStr('Found', Reply.Text, 'pause');
    TestKit.CheckInt(7, Length(Chat.Messages.Items), 'pause history');

    { nothing to say: no empty message goes back }
    Mock.Stream(ClaudeStart + ClaudeEnd('end_turn'));
    Reply := Chat.Ask('Fine.');
    TestKit.Check((Reply.Stop = lsEnd) and Reply.Kept and (Reply.Text = ''),
      'empty answer');
    TestKit.CheckInt(8, Length(Chat.Messages.Items), 'empty history');

    { a stop reason of the future }
    Mock.Stream(ClaudeText('Hm', 'new_reason'));
    Reply := Chat.Ask('?');
    TestKit.Check((Reply.Stop = lsOther) and (Reply.StopReason =
      'new_reason'), 'other stop');

    Chat.Clear;
    TestKit.CheckInt(0, Length(Chat.Messages.Items), 'clear');
  finally
    Chat.Free;
    C.Free;
  end;
end;

{ ---- OpenAI Responses ---- }

const
  Reasoning = '{`id`:`rs_1`,`type`:`reasoning`,`encrypted_content`:`gAAA`,' +
    '`summary`:[{`type`:`summary_text`,`text`:`Think.`}]}';
  Call1 = '{`id`:`fc_1`,`type`:`function_call`,`status`:`completed`,' +
    '`call_id`:`call_1`,`name`:`get_weather`,`arguments`:' +
    '`{\`location\`:\`Paris\`}`}';
  Usage1 = '`usage`:{`input_tokens`:50,`input_tokens_details`:' +
    '{`cached_tokens`:20},`output_tokens`:7,`total_tokens`:57}';

function OpenAIMessage(const Text: string): string;
begin
  Result := '{`id`:`msg_1`,`type`:`message`,`status`:`completed`,`role`:' +
    '`assistant`,`content`:[{`type`:`output_text`,`text`:`' + Text +
    '`,`annotations`:[]}]}';
end;

function OpenAIAnswer(const Output: string): string;
begin
  Result := '{`id`:`resp_1`,`object`:`response`,`status`:`completed`,' +
    '`error`:null,`incomplete_details`:null,`model`:`gpt-x`,`output`:[' +
    Output + '],' + Usage1 + '}';
end;

procedure TestOpenAI;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
  B: TJsonValue;
begin
  C := Client(lpOpenAI);
  Chat := NewChat(C);
  try
    C.Effort := 'low';
    C.ShowThinking := True;
    C.MaxTokens := 500;
    Chat.System := 'Be brief.';
    Chat.AddTool('get_weather', 'Weather', LocationSchema, @Probe.Weather);
    Mock.Stream(
      Ev('{`type`:`response.created`,`response`:{`id`:`resp_1`,`status`:' +
        '`in_progress`,`output`:[]},`sequence_number`:0}') +
      Ev('{`type`:`response.reasoning_summary_text.delta`,`item_id`:`rs_1`,' +
        '`output_index`:0,`summary_index`:0,`delta`:`Think.`}') +
      Ev('{`type`:`response.output_item.done`,`output_index`:0,`item`:' +
        Reasoning + '}') +
      Ev('{`type`:`response.function_call_arguments.delta`,`item_id`:' +
        '`fc_1`,`output_index`:1,`delta`:`{\`loc`}') +
      Ev('{`type`:`response.output_item.done`,`output_index`:1,`item`:' +
        Call1 + '}') +
      { the output may be left out at the end }
      Ev('{`type`:`response.completed`,`response`:' + OpenAIAnswer('') +
        '}'), 11);
    Mock.Stream(
      Ev('{`type`:`response.output_text.delta`,`item_id`:`msg_1`,' +
        '`output_index`:0,`content_index`:0,`delta`:`Sun`}') +
      Ev('{`type`:`response.output_text.delta`,`item_id`:`msg_1`,' +
        '`output_index`:0,`content_index`:0,`delta`:`ny.`}') +
      Ev('{`type`:`response.completed`,`response`:' +
        OpenAIAnswer(OpenAIMessage('Sunny.')) + '}'));
    PlainText := '';
    Reply := Chat.Ask('Weather in Paris?', @TakePlain);
    TestKit.CheckStr('Sunny.', Reply.Text, Backend + 'openai text');
    TestKit.CheckStr('Sunny.', Probe.Text, Backend + 'openai pieces');
    TestKit.CheckStr('Sunny.', PlainText, Backend + 'openai plain procedure');
    TestKit.CheckStr('Think.', Probe.Thoughts, Backend + 'openai thinking');
    TestKit.Check(Reply.Stop = lsEnd, 'openai stop');
    TestKit.CheckInt64(50, Reply.Usage.InputTokens, 'openai input tokens');
    TestKit.CheckInt64(20, Reply.Usage.CachedTokens, 'openai cached');
    TestKit.CheckInt64(14, Chat.Usage.OutputTokens, 'openai sum');
    TestKit.Check(Pos('POST /v1/responses ', Mock.Head(0)) = 1,
      'openai path');
    TestKit.Check(Pos('Authorization: Bearer key-1'#13#10, Mock.Head(0)) > 0,
      'openai key');
    TestKit.CheckStr(J('{`model`:`test-model`,`max_output_tokens`:500,' +
      '`instructions`:`Be brief.`,`tools`:[{`type`:`function`,`name`:' +
      '`get_weather`,`description`:`Weather`,`parameters`:{`type`:`object`,' +
      '`properties`:{`location`:{`type`:`string`,`description`:' +
      '`City name`}},`required`:[`location`],`additionalProperties`:false},' +
      '`strict`:false}],`input`:[{`role`:`user`,`content`:' +
      '`Weather in Paris?`}],`store`:false,`include`:' +
      '[`reasoning.encrypted_content`],`reasoning`:{`effort`:`low`,' +
      '`summary`:`auto`},`stream`:true}'),
      Json.JsonDump(Mock.Body(0), -1, True), 'openai first request');
    B := Mock.Body(1);
    TestKit.CheckStr(Json.JsonDump(Json.JsonParse(J('[{`role`:`user`,' +
      '`content`:`Weather in Paris?`},' + Reasoning + ',' + Call1 +
      ',{`type`:`function_call_output`,`call_id`:`call_1`,`output`:' +
      '`Sunny in Paris`}]')), -1, True), At(B, 'input'), 'openai replay');

    { without a stream }
    C.Stream := False;
    Probe.Clear;
    Mock.Reset;
    Mock.Plain('200 OK', J(OpenAIAnswer(OpenAIMessage('Hi.'))));
    Reply := Chat.Ask('Hello');
    TestKit.CheckStr('Hi.', Reply.Text, 'openai whole');
    TestKit.CheckStr('Hi.', Probe.Text, 'openai whole, passed on');
    TestKit.CheckStr('', At(Mock.Body(0), 'stream'), 'openai no stream');

    { cut off, refused, failed }
    Mock.Plain('200 OK', J(StringReplace(StringReplace(
      OpenAIAnswer(OpenAIMessage('Half')), '`completed`,`error`',
      '`incomplete`,`error`', []), '`incomplete_details`:null',
      '`incomplete_details`:{`reason`:`max_output_tokens`}', [])));
    Reply := Chat.Ask('More');
    TestKit.Check((Reply.Stop = lsLength) and Reply.Kept, 'openai length');
    Mock.Plain('200 OK', J(OpenAIAnswer('{`type`:`message`,`role`:' +
      '`assistant`,`content`:[{`type`:`refusal`,`refusal`:`No.`}]}')));
    Reply := Chat.Ask('Bad');
    TestKit.Check((Reply.Stop = lsRefusal) and not Reply.Kept and
      (Reply.Refusal = 'No.'), 'openai refusal');
    C.MaxRetries := 0;
    C.Stream := True;
    Mock.Stream(Ev('{`type`:`response.failed`,`response`:{`id`:`r`,' +
      '`status`:`failed`,`error`:{`code`:`server_error`,`message`:' +
      '`It failed.`},`output`:[]}}'));
    try
      Chat.Ask('Again');
      TestKit.Check(False, 'openai failed');
    except
      on E: ELLMApiError do
        TestKit.CheckStr('server_error: It failed.', E.Message,
          'openai failed');
    end;
  finally
    Chat.Free;
    C.Free;
  end;

  { a model that does not reason }
  C := Client(lpOpenAI);
  Chat := NewChat(C);
  try
    Mock.Plain('400 Bad Request', J('{`error`:{`message`:`Encrypted content ' +
      'is not supported with this model.`,`type`:`invalid_request_error`,' +
      '`param`:`include`,`code`:null}}'));
    Mock.Plain('200 OK', J(OpenAIAnswer(OpenAIMessage('One'))));
    Mock.Plain('200 OK', J(OpenAIAnswer(OpenAIMessage('Two'))));
    TestKit.CheckStr('One', Chat.Ask('1').Text, 'no encrypted reasoning');
    TestKit.CheckStr('Two', Chat.Ask('2').Text, 'no encrypted reasoning 2');
    TestKit.CheckInt(3, Mock.Count, 'include is left out at once');
    TestKit.CheckStr('', At(Mock.Body(2), 'include'), 'no include');
  finally
    Chat.Free;
    C.Free;
  end;
end;

{ ---- Chat Completions ---- }

function Chunk(const Delta: string; const Finish: string = ''): string;
begin
  Result := '{`id`:`chatcmpl-1`,`object`:`chat.completion.chunk`,`model`:' +
    '`llama`,`choices`:[{`index`:0,`delta`:{' + Delta +
    '},`finish_reason`:';
  if Finish = '' then
    Result := Ev(Result + 'null}]}')
  else
    Result := Ev(Result + '`' + Finish + '`}]}');
end;

function ChatText(const Text: string): string;
begin
  Result := Chunk('`role`:`assistant`,`content`:`' + Text + '`') +
    Chunk('', 'stop') + 'data: [DONE]'#10#10;
end;

procedure TestChat;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
  B, Schema: TJsonValue;
begin
  C := Client(lpChat);
  Chat := NewChat(C);
  try
    C.MaxTokens := 99;
    C.SetOption('temperature', Json.JsonNumber(0.5));
    C.SetOption('stream_options', Json.JsonNull);
    Chat.System := 'Be brief.';
    Schema := LLMClient.ToolSchema;
    LLMClient.AddParam(Schema, 'a', 'integer', 'first');
    LLMClient.AddParam(Schema, 'b', 'integer', 'second', False);
    Chat.AddTool('add', 'Add', Schema, @Add);
    { two calls in turns, reasoning, a field of the service's own }
    Mock.Stream(
      Chunk('`role`:`assistant`,`content`:null,`reasoning_content`:`Hm`') +
      Chunk('`tool_calls`:[{`index`:0,`id`:`c1`,`type`:`function`,' +
        '`extra_content`:{`s`:1},`function`:{`name`:`add`,`arguments`:``}}]') +
      Chunk('`tool_calls`:[{`index`:1,`id`:`c2`,`type`:`function`,' +
        '`function`:{`name`:`add`,`arguments`:`{\`a\`:`}}]') +
      Chunk('`tool_calls`:[{`index`:0,`function`:{`arguments`:' +
        '`{\`a\`:1,\`b\`:2}`}}]') +
      Chunk('`tool_calls`:[{`index`:1,`function`:{`arguments`:`5}`}}]') +
      Chunk('', 'tool_calls') +
      Ev('{`id`:`chatcmpl-1`,`model`:`llama`,`choices`:[],`usage`:' +
        '{`prompt_tokens`:30,`completion_tokens`:4,`total_tokens`:34}}') +
      'data: [DONE]'#10#10, 5);
    Mock.Stream(ChatText('3 and 15'));
    Reply := Chat.Ask('Add');
    TestKit.CheckStr('3 and 15', Reply.Text, Backend + 'chat text');
    TestKit.CheckStr('Hm', Probe.Thoughts, Backend + 'chat thinking');
    TestKit.CheckInt64(30, Chat.Usage.InputTokens, 'chat input tokens');
    TestKit.Check(Pos('POST /v1/chat/completions ', Mock.Head(0)) = 1,
      'chat path');
    TestKit.CheckStr(J('{`model`:`test-model`,`max_tokens`:99,`tools`:' +
      '[{`type`:`function`,`function`:{`name`:`add`,`description`:`Add`,' +
      '`parameters`:{`type`:`object`,`properties`:{`a`:{`type`:`integer`,' +
      '`description`:`first`},`b`:{`type`:`integer`,`description`:' +
      '`second`}},`required`:[`a`],`additionalProperties`:false}}}],' +
      '`messages`:[{`role`:`system`,`content`:`Be brief.`},{`role`:`user`,' +
      '`content`:`Add`}],`stream`:true,`temperature`:0.5}'),
      Json.JsonDump(Mock.Body(0), -1, True), 'chat first request');
    B := Mock.Body(1);
    TestKit.CheckStr(J('{`role`:`assistant`,`content`:``,' +
      '`reasoning_content`:`Hm`,`tool_calls`:[{`id`:`c1`,`type`:`function`,' +
      '`extra_content`:{`s`:1},`function`:{`name`:`add`,`arguments`:' +
      '`{\`a\`:1,\`b\`:2}`}},{`id`:`c2`,`type`:`function`,`function`:' +
      '{`name`:`add`,`arguments`:`{\`a\`:5}`}}]}'), At(B, 'messages.2'),
      'chat replay');
    TestKit.CheckStr(J('{`role`:`tool`,`tool_call_id`:`c1`,`content`:`3`}'),
      At(B, 'messages.3'), 'chat result');
    TestKit.CheckStr('15', At(B, 'messages.4.content'), 'chat result 2');
    TestKit.CheckStr('0.5', At(B, 'temperature'), 'option');
  finally
    Chat.Free;
    C.Free;
  end;

  { servers that go their own way }
  C := Client(lpChat);
  Chat := NewChat(C);
  try
    C.Effort := 'high';
    Chat.AddTool('add', 'Add', Schema, @Add);
    Chat.OnToolCall := @Probe.OnCall;
    { every call has the index 0 or none and all in one piece; stop instead
      of tool_calls; no [DONE] }
    Mock.Stream(
      Chunk('`tool_calls`:[{`index`:0,`id`:`c1`,`function`:{`name`:`add`,' +
        '`arguments`:`{\`a\`:1}`}}]') +
      Chunk('`tool_calls`:[{`index`:0,`id`:`c2`,`function`:{`name`:`add`,' +
        '`arguments`:`{\`a\`:2}`}}]') +
      Chunk('', 'stop'));
    { no ids; arguments that are not JSON, a tool that is not there and an
      argument of the wrong type }
    Mock.Plain('200 OK', J('{`id`:`x`,`choices`:[{`message`:{`role`:' +
      '`assistant`,`content`:null,`tool_calls`:[{`function`:{`name`:`add`,' +
      '`arguments`:`a=1`}},{`function`:{`name`:`sub`,`arguments`:`{}`}},' +
      '{`function`:{`name`:`add`,`arguments`:{`a`:`x`}}}]},' +
      '`finish_reason`:`tool_calls`}]}'));
    Mock.Stream(ChatText('Done'));
    Reply := Chat.Ask('Go');
    TestKit.CheckStr('Done', Reply.Text, 'odd servers');
    TestKit.CheckStr('high', At(Mock.Body(0), 'reasoning_effort'), 'effort');
    TestKit.CheckStr(J('{`include_usage`:true}'), At(Mock.Body(0),
      'stream_options'), 'usage asked for');
    B := Mock.Body(1);
    TestKit.CheckStr('11', At(B, 'messages.2.content'), 'same index');
    TestKit.CheckStr('12', At(B, 'messages.3.content'), 'same index 2');
    TestKit.CheckStr('function', At(B, 'messages.1.tool_calls.0.type'),
      'type filled in');
    B := Mock.Body(2);
    TestKit.CheckStr('{}',
      At(B, 'messages.4.tool_calls.0.function.arguments'),
      'arguments that are not JSON do not go back');
    TestKit.CheckStr('Error: The arguments are not a JSON object: a=1',
      At(B, 'messages.5.content'), 'arguments that are not JSON');
    TestKit.CheckStr('Error: There is no tool sub.',
      At(B, 'messages.6.content'), 'tool that is not there');
    TestKit.CheckStr('Error: the argument a must be of type integer',
      At(B, 'messages.7.content'), 'wrong type');
    TestKit.Check((At(B, 'messages.5.tool_call_id') <> '') and
      (At(B, 'messages.5.tool_call_id') =
      At(B, 'messages.4.tool_calls.0.id')) and
      (At(B, 'messages.5.tool_call_id') <>
      At(B, 'messages.6.tool_call_id')), 'ids made up');

    { a call that is not allowed }
    Probe.Clear;
    Probe.Deny := True;
    Mock.Reset;
    Mock.Stream(Chunk('`tool_calls`:[{`index`:0,`id`:`c9`,`function`:' +
      '{`name`:`add`,`arguments`:`{\`a\`:1}`}}]') +
      Chunk('', 'tool_calls') + 'data: [DONE]'#10#10);
    Mock.Stream(ChatText('Pity'));
    Chat.Ask('Go');
    Probe.Deny := False;
    TestKit.CheckStr(J('add {`a`:1};'), Probe.Asked, 'asked');
    B := Mock.Body(1);
    TestKit.CheckStr('Error: The user did not allow this call.',
      At(B, Format('messages.%d.content',
      [High(Json.JsonGet(B, 'messages').Items)])), 'not allowed');
  finally
    Chat.Free;
    C.Free;
  end;
end;

{ ---- tools run by the program, exceptions, cancelling ---- }

procedure TestByHand;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
  Before: string;
  B: TJsonValue;

  procedure Fails(const What, Expected: string; Resume: Boolean = False);
  begin
    try
      if Resume then
        Chat.Resume
      else
        Chat.Ask('Next');
      TestKit.Check(False, What);
    except
      on E: Exception do
        TestKit.CheckStr(Expected, E.ClassName + ': ' + E.Message, What);
    end;
    TestKit.CheckStr(Before, Json.JsonDump(Chat.Messages), What +
      ', history');
  end;

begin
  C := Client(lpAnthropic);
  Chat := NewChat(C);
  try
    C.MaxRetries := 0;
    Chat.AddTool('get_weather', 'Weather', LocationSchema);
    Chat.AddTool('stops', 'Stops', LLMClient.ToolSchema, @Stops);
    Before := '[]';
    Fails('nothing to resume', 'ELLMError: there is nothing to resume', True);

    Mock.Stream(ClaudeTool);
    Reply := Chat.Ask('Weather?');
    TestKit.Check(Reply.Stop = lsToolUse, 'by hand');
    TestKit.CheckInt(2, Length(Reply.ToolCalls), 'by hand, calls');
    TestKit.CheckStr('San Francisco', LLMClient.ArgStr(
      Reply.ToolCalls[0].Arguments, 'location'), 'by hand, argument');
    Before := Json.JsonDump(Chat.Messages);
    Fails('not answered',
      'ELLMError: the call of get_weather still waits for its result');
    Chat.ToolResult(Reply.ToolCalls[1], 'Which city?', True);
    Fails('not all answered',
      'ELLMError: the call of get_weather still waits for its result', True);
    Chat.ToolResult(Reply.ToolCalls[0], 'Fog');
    try
      Chat.ToolResult(Reply.ToolCalls[0], 'Fog');
      TestKit.Check(False, 'answered twice');
    except
      on E: ELLMError do
        TestKit.Check(True, 'answered twice');
    end;

    { an error leaves the results waiting, so Resume can be tried again }
    Mock.Plain('500 Oops', '{}');
    Fails('server error', 'ELLMApiError: HTTP 500, {}', True);
    Mock.Reset;
    Mock.Stream(ClaudeText('Foggy.'));
    Reply := Chat.Ask('In the first one, I mean.');
    TestKit.CheckStr('Foggy.', Reply.Text, 'by hand, answer');
    B := Mock.Body(0);
    TestKit.CheckStr(J('[{`type`:`tool_result`,`tool_use_id`:`toolu_2`,' +
      '`content`:`Which city?`,`is_error`:true},{`type`:`tool_result`,' +
      '`tool_use_id`:`toolu_1`,`content`:`Fog`},{`type`:`text`,`text`:' +
      '`In the first one, I mean.`}]'), At(B, 'messages.2.content'),
      'results and a question');

    { a handler that ends it all }
    Before := Json.JsonDump(Chat.Messages);
    Mock.Stream(ClaudeStart + ClaudeBlock(0, '{`type`:`tool_use`,`id`:`t`,' +
      '`name`:`stops`,`input`:{}}', []) + ClaudeEnd('tool_use'));
    try
      Chat.Ask('Stop');
      TestKit.Check(False, 'abort');
    except
      on E: EAbort do
        TestKit.CheckStr(Before, Json.JsonDump(Chat.Messages), 'abort');
    end;

    { cancelled with the first piece }
    Probe.Clear;
    Probe.CancelIn := Chat;
    Mock.Stream(ClaudeTool);
    Fails(Backend + 'cancel', 'ELLMCancelled: cancelled');
    TestKit.CheckStr('Okay', Probe.Text, Backend + 'cancel at once');
    Probe.CancelIn := nil;

    { a model that never stops calling }
    Chat.MaxRounds := 2;
    Chat.OnToolCall := @Probe.OnCall;
    Probe.Deny := True;
    Mock.Reset;
    for Before in TStringArray.Create('1', '2', '3') do
      Mock.Stream(ClaudeStart + ClaudeBlock(0, '{`type`:`tool_use`,`id`:`t' +
        Before + '`,`name`:`stops`,`input`:{}}', []) + ClaudeEnd('tool_use'));
    Before := Json.JsonDump(Chat.Messages);
    Fails('rounds', 'ELLMError: no answer after 2 requests (MaxRounds)');
    TestKit.CheckInt(2, Mock.Count, 'rounds counted');
    Probe.Deny := False;
  finally
    Chat.Free;
    C.Free;
  end;
end;

{ ---- the network ---- }

procedure TestNetwork;
var
  C: TLLMClient;
  Chat: TLLMChat;
  Answer: TAnswer;
  Half: string;

  procedure Fails(const What: string; Kind: ExceptClass;
    const Expected: string);
  begin
    try
      Chat.Ask('Hi');
      TestKit.Check(False, Backend + What);
    except
      on E: Exception do
      begin
        TestKit.CheckStr(Kind.ClassName, E.ClassName, Backend + What);
        TestKit.Check(Pos(Expected, E.Message) > 0, Backend + What + ': ' +
          E.Message);
      end;
    end;
    TestKit.CheckInt(0, Length(Chat.Messages.Items), Backend + What +
      ', history');
  end;

begin
  C := Client(lpAnthropic);
  Chat := NewChat(C);
  try
    { the first piece is there before the server sends the second }
    Answer := Default(TAnswer);
    Answer.Head := '200 OK'#13#10'Content-Type: text/event-stream'#13#10 +
      'Transfer-Encoding: chunked';
    Half := ClaudeText('One');
    Half := Copy(Half, 1, Pos('event: content_block_stop', Half) - 1);
    Answer.Pieces := TStringArray.Create(
      LowerCase(IntToHex(Length(Half), 1)) + #13#10 + Half + #13#10,
      LowerCase(IntToHex(Length(ClaudeEnd('end_turn')), 1)) + #13#10 +
      ClaudeEnd('end_turn') + #13#10'0'#13#10#13#10);
    Answer.Gated := True;
    Probe.Opens := Mock.Gate;
    Mock.Push(Answer);
    TestKit.CheckStr('One', Chat.Ask('Hi').Text, Backend + 'chunked');
    TestKit.Check(not Mock.Stuck, Backend + 'text comes at once');
    Probe.Opens := nil;
    Chat.Clear;

    { tried again }
    Mock.Reset;
    Mock.Plain('529 Overloaded', J('{`type`:`error`,`error`:{`type`:' +
      '`overloaded_error`,`message`:`Overloaded`}}'));
    Mock.Plain('429 Slow down', '{}', 'Retry-After: 0'#13#10);
    Mock.Stream(ClaudeText('Two'));
    TestKit.CheckStr('Two', Chat.Ask('Hi').Text, Backend + 'retried');
    TestKit.CheckInt(3, Mock.Count, Backend + 'retried twice');
    Chat.Clear;
    { an error in the stream before any text }
    Mock.Reset;
    Mock.Stream(ClaudeStart + Ev('{`type`:`error`,`error`:{`type`:' +
      '`overloaded_error`,`message`:`Overloaded`}}', 'error'));
    Mock.Stream(ClaudeText('Three'));
    TestKit.CheckStr('Three', Chat.Ask('Hi').Text, 'retried stream');
    Chat.Clear;

    { not tried again }
    Mock.Reset;
    Mock.Plain('401 Unauthorized', J('{`type`:`error`,`error`:{`type`:' +
      '`authentication_error`,`message`:`invalid x-api-key`}}'),
      'request-id: req_7'#13#10);
    try
      Chat.Ask('Hi');
      TestKit.Check(False, 'api error');
    except
      on E: ELLMApiError do
      begin
        TestKit.CheckStr('HTTP 401, authentication_error: invalid x-api-key',
          E.Message, Backend + 'api error');
        TestKit.CheckInt(401, E.Status, Backend + 'api error status');
        TestKit.CheckStr('authentication_error', E.ErrorType, 'error type');
        TestKit.CheckStr('req_7', E.RequestId, Backend + 'request id');
      end;
    end;
    TestKit.CheckInt(1, Mock.Count, 'api error once');
    Mock.Plain('429 Slow down', J('{`error`:`come back tomorrow`}'),
      'Retry-After: 86400'#13#10);
    Fails('long wait', ELLMApiError, 'come back tomorrow');
    Mock.Plain('503 No', 'plain text', 'x-should-retry: false'#13#10);
    Fails('told not to', ELLMApiError, 'HTTP 503, plain text');
    TestKit.CheckInt(3, Mock.Count, 'not tried again');
    { a redirect would take the key elsewhere }
    Mock.Plain('302 Found', '{}', Format('Location: http://127.0.0.1:%d/x' +
      #13#10, [Mock.Port]));
    Fails('redirect', ELLMApiError, 'HTTP 302');
    TestKit.CheckInt(4, Mock.Count, 'redirect not followed');

    { text was passed on, so it is not said twice }
    Mock.Reset;
    Mock.Stream(Half);
    Mock.Stream(ClaudeText('Four'));
    Fails('broken stream', ELLMConnectionError, 'broke off');
    TestKit.CheckInt(1, Mock.Count, Backend + 'broken stream once');

    Mock.Reset;
    C.MaxRetries := 1;
    Fails('closed', ELLMConnectionError, '127.0.0.1');
    TestKit.CheckInt(2, Mock.Count, Backend + 'closed, tried again');
    C.MaxRetries := 0;
    Mock.Plain('200 OK', '<html>');
    Fails('not JSON', ELLMConnectionError, 'not JSON: <html>');
    Mock.Stream('data: {oops'#10#10);
    Fails('event not JSON', ELLMError, 'not JSON: {oops');

    Mock.Reset;
    Answer := Default(TAnswer);
    Answer.Silent := True;
    Mock.Push(Answer);
    C.TimeoutSec := 0.5;
    Fails('silence', ELLMTimeoutError, 'in 0.5 seconds');
    Mock.Hush.SetEvent;
    C.TimeoutSec := 20;

    C.ApiKey := 'a'#10'b';
    Fails('line break', ELLMError, 'line break in the header x-api-key');
    C.ApiKey := '';
    C.BaseUrl := AnthropicUrl;
    Fails('no key', ELLMError, 'ANTHROPIC_API_KEY');
    C.BaseUrl := 'ftp://127.0.0.1';
    Fails('scheme', ELLMError, 'not an http');
  finally
    Chat.Free;
    C.Free;
  end;

  C := Client(lpChat);
  try
    Mock.Reset;
    C.ApiKey := '';
    Mock.Stream(ChatText('Yes'));
    TestKit.CheckStr('Yes', C.Ask('Are you there?', 'Be brief.'),
      Backend + 'one question');
    TestKit.Check(Pos('uthorization', Mock.Head(0)) = 0, 'no key, no header');
  finally
    C.Free;
  end;
end;

{ ---- arguments ---- }

procedure TestArguments;
var
  A: TJsonValue;

  procedure Fails(const Name, Expected: string; Kind: Integer);
  begin
    try
      case Kind of
        0: LLMClient.ArgStr(A, Name);
        1: LLMClient.ArgInt(A, Name);
        2: LLMClient.ArgFloat(A, Name);
      else
        LLMClient.ArgBool(A, Name);
      end;
      TestKit.Check(False, Expected);
    except
      on E: ELLMArgument do
        TestKit.CheckStr(Expected, E.Message, Expected);
    end;
  end;

begin
  A := Json.JsonParse(J('{`s`:`x`,`i`:3,`f`:2.5,`w`:4.0,`b`:true,`n`:null}'));
  TestKit.CheckStr('x', LLMClient.ArgStr(A, 's'), 'ArgStr');
  TestKit.CheckStr('d', LLMClient.ArgStr(A, 'n', 'd'), 'ArgStr default');
  TestKit.CheckInt64(3, LLMClient.ArgInt(A, 'i'), 'ArgInt');
  TestKit.CheckInt64(4, LLMClient.ArgInt(A, 'w'), 'ArgInt 4.0');
  TestKit.CheckInt64(9, LLMClient.ArgInt(A, 'q', 9), 'ArgInt default');
  TestKit.CheckNear(2.5, LLMClient.ArgFloat(A, 'f'), 'ArgFloat');
  TestKit.CheckNear(3, LLMClient.ArgFloat(A, 'i'), 'ArgFloat 3');
  TestKit.CheckNear(1.5, LLMClient.ArgFloat(A, 'q', 1.5), 'ArgFloat default');
  TestKit.CheckBool(True, LLMClient.ArgBool(A, 'b'), 'ArgBool');
  TestKit.CheckBool(True, LLMClient.ArgBool(A, 'q', True), 'ArgBool default');
  Fails('q', 'the argument q is missing', 0);
  Fails('i', 'the argument i must be of type string', 0);
  Fails('f', 'the argument f must be of type integer', 1);
  Fails('s', 'the argument s must be of type number', 2);
  Fails('n', 'the argument n is missing', 3);
end;

{ ---- https ---- }

{$IFDEF LLM_SOCKETX}
procedure TestTls;
var
  Dir: string;
  Tls: TTlsMock;
  C: TLLMClient;
  I: Integer;
  F: TFileStream;
  Name: string;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('llmclient%d', [GetProcessID]);
  ForceDirectories(Dir);
  for I := 0 to High(CERT_FILES) do
    if (CERT_FILES[I].Name = 'keycert3.pem') or
      (CERT_FILES[I].Name = 'pycacert.pem') then
    begin
      F := TFileStream.Create(Dir + PathDelim + CERT_FILES[I].Name, fmCreate);
      F.WriteBuffer(CERT_FILES[I].Text[1], Length(CERT_FILES[I].Text));
      F.Free;
    end;
  Tls := TTlsMock.Create(Dir + PathDelim + 'keycert3.pem');
  try
    C := TLLMClient.Create(lpChat, Format('https://localhost:%d/v1',
      [Tls.Port]), 'm');
    try
      C.TimeoutSec := 20;
      C.MaxRetries := 0;
      if UseFcl then
        C.Transport := TLLMFclTransport.Create;
      { not signed by anyone the system knows }
      try
        C.Ask('Hi');
        TestKit.Check(False, Backend + 'unknown certificate');
      except
        on E: ELLMConnectionError do
          TestKit.CheckInt(0, Tls.Count, Backend +
            'unknown certificate: nothing was sent');
      end;
      C.Transport.CaFile := Dir + PathDelim + 'pycacert.pem';
      Tls.Stream(ChatText('Secret'));
      TestKit.CheckStr('Secret', C.Ask('Hi'), Backend + 'https');
      TestKit.CheckInt(1, Tls.Count, Backend + 'https request');
      { the certificate is for localhost, not for its address }
      C.BaseUrl := Format('https://127.0.0.1:%d/v1', [Tls.Port]);
      try
        C.Ask('Hi');
        TestKit.Check(False, Backend + 'wrong name');
      except
        on E: ELLMConnectionError do
          TestKit.CheckInt(1, Tls.Count, Backend +
            'wrong name: nothing was sent');
      end;
    finally
      C.Free;
    end;
  finally
    Tls.Free;
    for Name in TStringArray.Create('keycert3.pem', 'pycacert.pem') do
      DeleteFile(Dir + PathDelim + Name);
    RemoveDir(Dir);
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
{ ---- a server that does not take the connection ---- }

procedure TestConnectTimeout;
var
  Listener: LongInt;
  Waiting: LongInt;
  Addr: TInetSockAddr;
  Len: TSockLen;
  C: TLLMClient;
begin
  { Linux leaves further connections unanswered once the queue is full }
  Listener := fpSocket(AF_INET, SOCK_STREAM, 0);
  Addr := Default(TInetSockAddr);
  Addr.sin_family := AF_INET;
  Addr.sin_addr := StrToNetAddr('127.0.0.1');
  if (fpBind(Listener, @Addr, SizeOf(Addr)) <> 0) or
    (fpListen(Listener, 0) <> 0) then
    raise Exception.Create('the full server cannot listen');
  Len := SizeOf(Addr);
  fpGetSockName(Listener, @Addr, @Len);
  Waiting := fpSocket(AF_INET, SOCK_STREAM, 0);
  fpConnect(Waiting, @Addr, SizeOf(Addr));
  C := TLLMClient.Create(lpChat, Format('http://127.0.0.1:%d/v1',
    [ntohs(Addr.sin_port)]), 'm');
  try
    C.TimeoutSec := 0.5;
    C.MaxRetries := 0;
    if UseFcl then
      C.Transport := TLLMFclTransport.Create;
    try
      C.Ask('Hi');
      TestKit.Check(False, Backend + 'no connection');
    except
      on E: Exception do
      begin
        TestKit.CheckStr('ELLMTimeoutError', E.ClassName, Backend +
          'no connection');
        TestKit.Check(Pos('in 0.5 seconds', E.Message) > 0, Backend +
          'no connection: ' + E.Message);
      end;
    end;
  finally
    C.Free;
    CloseSocket(Waiting);
    CloseSocket(Listener);
  end;
end;
{$ENDIF}

procedure TestAll;
begin
  TestClaude;
  TestClaudeStops;
  TestOpenAI;
  TestChat;
  TestByHand;
  TestNetwork;
  {$IFDEF LINUX}
  TestConnectTimeout;
  {$ENDIF}
end;

begin
  Probe := TProbe.Create;
  Mock := TMock.Create;
  try
    TestSSE;
    TestArguments;
    {$IFDEF LLM_SOCKETX}
    Backend := 'socket: ';
    TestAll;
    TestTls;
    {$ENDIF}
    UseFcl := True;
    Backend := 'fcl: ';
    TestAll;
    {$IFDEF LINUX}
    TestTls;
    {$ENDIF}
  finally
    Mock.Free;
    Probe.Free;
  end;
  Halt(TestKit.TestFinish);
end.
