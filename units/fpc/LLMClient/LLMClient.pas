unit LLMClient;

{ LLMClient - talk to large language models: chat, streaming and tool
  calls, with hosted services and with servers on your own computer.
  ORIGINAL Pascal code written from the providers' public API
  documentation (read December 2026); no SDK code is ported.

  Three protocols:

  - lpAnthropic: the Claude Messages API (POST /v1/messages, version
    2026-10-21).
  - lpOpenAI: the OpenAI Responses API (POST /responses). OpenAI's newer
    models take tools only here, not in Chat Completions.
  - lpChat: OpenAI Chat Completions (POST /chat/completions), which Ollama,
    llama.cpp, LM Studio, vLLM and many hosted services speak.

  In short:

      Client := LLMClient.NewOllama('qwen3');
      Chat := TLLMChat.Create(Client);
      Chat.System := 'Answer in one sentence.';
      Chat.AddTool('get_weather', 'The weather in a city', Schema, @Weather);
      Reply := Chat.Ask('Do I need an umbrella in Paris?', @PrintPiece);

  Ask adds the question to the conversation, streams the answer to
  PrintPiece, runs the tools the model calls, sends their results back and
  returns when the model has answered.

  Notes:

  - The conversation is kept in the form of the protocol, and what the
    model sent goes back unchanged: Claude and OpenAI check that their
    reasoning comes back as it was. So change neither System nor the tools
    in the middle of a conversation.
  - If Ask or Resume raises an exception, the conversation is as it was
    before the call. It is also left so after a refusal and after an
    answer cut off before any text or inside a tool call; Reply.Kept is
    then False.
  - A tool is run only when the model finished its call. What a handler
    raises goes to the model as an error, except EAbort and ELLMError,
    which end Ask. Arguments come from the model: check them as you would
    check any input from outside.
  - OpenAI requests are sent with store=false, so OpenAI does not keep the
    conversation for later retrieval; its reasoning comes back encrypted.
  - Failed requests are sent again, MaxRetries times, when that can help
    (no connection, 408, 409, 429 and 5xx) and no text was passed on yet.
  - Anything else the API takes can be set with SetOption.
  - Text is UTF-8. A client and its chats belong to one thread.
  - Not there: images and files as input, embeddings, proxies. AddRaw takes
    any message of the protocol. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, LLMTransport;

const
  AnthropicVersion = '2026-10-21';
  AnthropicUrl = 'https://api.anthropic.com/v1';
  OpenAIUrl = 'https://api.openai.com/v1';
  OllamaUrl = 'http://localhost:11434/v1';

type
  ELLMError = LLMTransport.ELLMError;
  ELLMConnectionError = LLMTransport.ELLMConnectionError;
  ELLMTimeoutError = LLMTransport.ELLMTimeoutError;

  { the service answered with an error }
  ELLMApiError = class(ELLMError)
  public
    { the HTTP status; 0 for an error in the middle of a stream }
    Status: Integer;
    { the service's name for it, such as rate_limit_error }
    ErrorType: string;
    { the field of the request it is about, if the service says }
    Param: string;
    { to quote to the service's support }
    RequestId: string;
  end;

  { TLLMChat.Cancel was called }
  ELLMCancelled = class(ELLMError);

  TLLMProtocol = (lpAnthropic, lpOpenAI, lpChat);

  { why the model stopped }
  TLLMStop = (
    lsEnd,       { it has finished }
    lsToolUse,   { it waits for the results of ToolCalls }
    lsLength,    { MaxTokens or the context window was used up }
    lsRefusal,   { it, or a filter, refused }
    lsPause,     { a tool of the service needs another round }
    lsOther);    { see StopReason }

  TLLMToolCall = record
    Id: string;
    Name: string;
    { an object, if Valid }
    Arguments: TJsonValue;
    { as the model wrote them }
    ArgumentsText: string;
    { False when the model did not write a JSON object }
    Valid: Boolean;
  end;
  TLLMToolCallArray = array of TLLMToolCall;

  TLLMUsage = record
    { the whole input, with what came from the cache }
    InputTokens: Int64;
    { with the reasoning }
    OutputTokens: Int64;
    { the part of InputTokens read from the cache }
    CachedTokens: Int64;
  end;

  TLLMReply = record
    { the answer; '' if there is none }
    Text: string;
    { reasoning, where the service shows it }
    Thinking: string;
    { what the service says about a refusal, may be '' }
    Refusal: string;
    Stop: TLLMStop;
    { the service's own word for it }
    StopReason: string;
    { the calls the program has to answer; see TLLMChat.AddTool }
    ToolCalls: TLLMToolCallArray;
    { False when the exchange was left out of the conversation }
    Kept: Boolean;
    { of the last request; TLLMChat.Usage has the sum }
    Usage: TLLMUsage;
    Id: string;
    Model: string;
    { the whole answer of the service }
    Raw: TJsonValue;
  end;

  TLLMTextProc = procedure(const Piece: string);
  TLLMTextEvent = procedure(const Piece: string) of object;
  { the result goes to the model }
  TLLMToolFunc = function(const Args: TJsonValue): string;
  TLLMToolMethod = function(const Args: TJsonValue): string of object;
  { before a tool runs; Allow = False tells the model that it may not }
  TLLMToolEvent = procedure(const Call: TLLMToolCall; var Allow: Boolean)
    of object;

  { Server-sent events, as the HTML standard defines them. Feed takes the
    bytes in pieces of any size; Next gives the events they complete. }
  TSSEParser = class
  private
    FBuffer: RawByteString;
    FPos: Integer;
    FStarted, FSkipLF, FHasData: Boolean;
    FEvent, FData: string;
    function NextLine(out Line: string): Boolean;
  public
    procedure Feed(const Piece: RawByteString);
    { Event is 'message' when the server gives no name }
    function Next(out Event, Data: string): Boolean;
  end;

  TLLMChat = class;

  { A service and a model. The settings may be changed at any time. }
  TLLMClient = class
  private
    FProtocol: TLLMProtocol;
    FTransport: TLLMTransport;
    FOptions: TJsonValue;
    FHeaderNames, FHeaderValues: TStringArray;
    FNoEncrypted: Boolean;
    procedure SetTransport(ATransport: TLLMTransport);
    function HttpRequest(const Body: TJsonValue): TLLMHttpRequest;
    function Send(const Body: TJsonValue; Chat: TLLMChat): TJsonValue;
  public
    { the address up to /v1 }
    BaseUrl: string;
    ApiKey: string;
    Model: string;
    { the longest answer, reasoning included. 0 leaves it to the service;
      Claude needs a number and gets 64000, or 16000 without Stream. }
    MaxTokens: Integer;
    { low, medium, high and so on, as the model has them; '' for its
      default }
    Effort: string;
    { ask Claude and OpenAI for a summary of the reasoning (Claude 4.6 and
      later) }
    ShowThinking: Boolean;
    { get the answer in pieces; True by default }
    Stream: Boolean;
    { the longest wait for the next piece, 600 by default }
    TimeoutSec: Double;
    { 2 by default }
    MaxRetries: Integer;
    { before the first retry, doubled for each one after it }
    RetryDelaySec: Double;
    constructor Create(AProtocol: TLLMProtocol; const ABaseUrl, AModel: string;
      const AApiKey: string = '');
    destructor Destroy; override;
    { a field of the request, over what the unit puts there; null takes
      the field out }
    procedure SetOption(const Name: string; const Value: TJsonValue);
    { a header of the request; '' takes it out }
    procedure SetHeader(const Name, Value: string);
    { one question without a conversation }
    function Ask(const Text: string; const System: string = ''): string;
    property Protocol: TLLMProtocol read FProtocol;
    { owned by the client }
    property Transport: TLLMTransport read FTransport write SetTransport;
  end;

  { A conversation. The client stays the caller's and must outlive it. }
  TLLMChat = class
  private
    type
      TTool = record
        Name, Description: string;
        Schema: TJsonValue;
        Strict: Boolean;
        Func: TLLMToolFunc;
        Method: TLLMToolMethod;
      end;
      TToolResult = record
        Id, Text: string;
        IsError: Boolean;
      end;
      TState = record
        Count: Integer;
        Results: array of TToolResult;
        Open: TLLMToolCallArray;
      end;
    var
      FClient: TLLMClient;
      FItems: array of TJsonValue;
      FTools: array of TTool;
      FRawTools: array of TJsonValue;
      FResults: array of TToolResult;
      FOpen: TLLMToolCallArray;
      FUsage: TLLMUsage;
      FCancelled: Boolean;
      FTextProc: TLLMTextProc;
      FDelivered: Boolean;
    procedure Item(const V: TJsonValue);
    procedure Save(out State: TState);
    procedure Restore(const State: TState);
    procedure CheckAnswered;
    procedure Flush(const UserText: string; HasText: Boolean);
    procedure KeepReply(const Reply: TLLMReply);
    function FindTool(const Name: string): Integer;
    procedure DoAddTool(const Tool: TTool);
    procedure Text(const Piece: string);
    procedure Thinking(const Piece: string);
    procedure CheckCancelled;
    function Body: TJsonValue;
    function Run(const State: TState): TLLMReply;
    function GetMessages: TJsonValue;
  public
    { the instructions the model gets before the conversation }
    System: string;
    { the most requests that one Ask may take; 20 by default }
    MaxRounds: Integer;
    OnText: TLLMTextEvent;
    OnThinking: TLLMTextEvent;
    OnToolCall: TLLMToolEvent;
    constructor Create(AClient: TLLMClient);

    { Schema is the JSON Schema of the arguments, see ToolSchema. Strict
      makes a hosted service keep to it exactly. }
    procedure AddTool(const Name, Description: string;
      const Schema: TJsonValue; Func: TLLMToolFunc; Strict: Boolean = False);
      overload;
    procedure AddTool(const Name, Description: string;
      const Schema: TJsonValue; Method: TLLMToolMethod;
      Strict: Boolean = False); overload;
    { A tool that the program runs itself: Ask returns with the calls in
      Reply.ToolCalls. Answer every one with RunTool or ToolResult, then
      call Resume. }
    procedure AddTool(const Name, Description: string;
      const Schema: TJsonValue; Strict: Boolean = False); overload;
    { a tool of the service, such as web search, in the protocol's form }
    procedure AddRawTool(const Tool: TJsonValue);

    function Ask(const Question: string): TLLMReply; overload;
    function Ask(const Question: string; TextProc: TLLMTextProc): TLLMReply;
      overload;
    { go on after the tool results, or after AddRaw }
    function Resume: TLLMReply; overload;
    function Resume(TextProc: TLLMTextProc): TLLMReply; overload;
    procedure ToolResult(const Call: TLLMToolCall; const Output: string;
      IsError: Boolean = False);
    { run the handler of the call and keep its result }
    procedure RunTool(const Call: TLLMToolCall);

    { Stop the answer that is coming; Ask raises ELLMCancelled. For event
      handlers and tools: it takes effect with the next piece. }
    procedure Cancel;
    { a message in the protocol's form }
    procedure AddRaw(const Message: TJsonValue);
    { forget the conversation, not the tools }
    procedure Clear;
    property Client: TLLMClient read FClient;
    { an array, in the protocol's form }
    property Messages: TJsonValue read GetMessages;
    { of all requests so far }
    property Usage: TLLMUsage read FUsage;
  end;

{ Claude; without a key, ANTHROPIC_API_KEY is used }
function NewAnthropic(const Model: string; const ApiKey: string = ''):
  TLLMClient;
{ OpenAI; without a key, OPENAI_API_KEY is used }
function NewOpenAI(const Model: string; const ApiKey: string = ''): TLLMClient;
{ Ollama on this computer, or at BaseUrl }
function NewOllama(const Model: string; const BaseUrl: string = OllamaUrl):
  TLLMClient;
{ any service with Chat Completions; BaseUrl usually ends in /v1 }
function NewCompatible(const BaseUrl, Model: string;
  const ApiKey: string = ''): TLLMClient;

{ the schema of a tool without arguments, to be filled with AddParam }
function ToolSchema: TJsonValue;
{ Kind is string, integer, number, boolean, array or object }
procedure AddParam(var Schema: TJsonValue; const Name, Kind,
  Description: string; Required: Boolean = True);

{ An argument of a tool call. Without it, or with one of another type, they
  raise ELLMArgument, which tells the model what is wrong; the versions with
  a default give that for a missing one. }
type
  ELLMArgument = class(Exception);

function ArgStr(const Args: TJsonValue; const Name: string): string; overload;
function ArgStr(const Args: TJsonValue; const Name, Default: string): string;
  overload;
function ArgInt(const Args: TJsonValue; const Name: string): Int64; overload;
function ArgInt(const Args: TJsonValue; const Name: string;
  Default: Int64): Int64; overload;
function ArgFloat(const Args: TJsonValue; const Name: string): Double;
  overload;
function ArgFloat(const Args: TJsonValue; const Name: string;
  Default: Double): Double; overload;
function ArgBool(const Args: TJsonValue; const Name: string): Boolean;
  overload;
function ArgBool(const Args: TJsonValue; const Name: string;
  Default: Boolean): Boolean; overload;

implementation

type
  PJsonValue = ^TJsonValue;

{ ---- JSON helpers ---- }

{ the field of an object; nil if it is missing or null }
{ a pointer into V, so it holds only as long as V is not changed }
function Field(const V: TJsonValue; const Key: string): PJsonValue;
var
  I: Integer;
begin
  Result := nil;
  if V.Kind <> jkObject then
    Exit;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      if V.Values[I].Kind <> jkNull then
        Result := @V.Values[I];
      Exit;
    end;
end;

{ '' when the field is missing or is no string; a caller that cares about the
  difference uses Field }
function Str(const V: TJsonValue; const Key: string): string;
var
  P: PJsonValue;
begin
  Result := '';
  P := Field(V, Key);
  if (P <> nil) and (P^.Kind = jkString) then
    Result := P^.StringValue;
end;

{ 0 when the field is missing or is no whole number }
function Num(const V: TJsonValue; const Key: string): Int64;
var
  P: PJsonValue;
begin
  Result := 0;
  P := Field(V, Key);
  if (P <> nil) and (P^.Kind = jkNumber) and P^.IsInt then
    Result := P^.IntValue;
end;

function NewObject: TJsonValue;
begin
  Result := Json.JsonObject(nil, []);
end;

function NewArray: TJsonValue;
begin
  Result := Json.JsonArray([]);
end;

{ sets a field: the place of an old one is kept, a new one goes to the end }
procedure Put(var Obj: TJsonValue; const Key: string; const V: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = Key then
    begin
      Obj.Values[I] := V;
      Exit;
    end;
  { not there yet }
  I := Length(Obj.Keys);
  SetLength(Obj.Keys, I + 1);
  SetLength(Obj.Values, I + 1);
  Obj.Keys[I] := Key;
  Obj.Values[I] := V;
end;

procedure PutStr(var Obj: TJsonValue; const Key, Value: string);
begin
  Put(Obj, Key, Json.JsonString(Value));
end;

procedure Drop(var Obj: TJsonValue; const Key: string);
var
  I, J: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = Key then
    begin
      { close the gap, so that the order of the others stays }
      for J := I to High(Obj.Keys) - 1 do
      begin
        Obj.Keys[J] := Obj.Keys[J + 1];
        Obj.Values[J] := Obj.Values[J + 1];
      end;
      SetLength(Obj.Values, Length(Obj.Keys) - 1);
      SetLength(Obj.Keys, Length(Obj.Keys) - 1);
      Exit;
    end;
end;

procedure Append(var Arr: TJsonValue; const V: TJsonValue);
begin
  SetLength(Arr.Items, Length(Arr.Items) + 1);
  Arr.Items[High(Arr.Items)] := V;
end;

{ a string, or the text parts of an array }
function TextOf(P: PJsonValue): string;
var
  I: Integer;
begin
  Result := '';
  if P = nil then
    Exit;
  if P^.Kind = jkString then
    Result := P^.StringValue
  else if P^.Kind = jkArray then
    for I := 0 to High(P^.Items) do
      Result := Result + Str(P^.Items[I], 'text');
end;

{ compact, on one line }
function Dump(const V: TJsonValue): string;
begin
  Result := Json.JsonDump(V, -1, True);
end;

{ the arguments of a call; a call without any may come as '' }
function ParseArguments(const Text: string; out Args: TJsonValue): Boolean;
begin
  if Trim(Text) = '' then
  begin
    Args := NewObject;
    Exit(True);
  end;
  { the model may have stopped in the middle of a call, or made a mistake }
  try
    Args := Json.JsonParse(Text);
    Result := Args.Kind = jkObject;
  except
    on EJsonError do
      Result := False;
  end;
  if not Result then
    Args := NewObject;
end;

{ ---- tool schemas and arguments ---- }

function ToolSchema: TJsonValue;
begin
  Result := NewObject;
  PutStr(Result, 'type', 'object');
  Put(Result, 'properties', NewObject);
  Put(Result, 'required', NewArray);
  Put(Result, 'additionalProperties', Json.JsonBool(False));
end;

procedure AddParam(var Schema: TJsonValue; const Name, Kind,
  Description: string; Required: Boolean);
var
  Part, List: TJsonValue;
begin
  { a schema for one argument: its type and what it is for }
  Part := NewObject;
  PutStr(Part, 'type', Kind);
  PutStr(Part, 'description', Description);
  { the records are values, so the list is taken out, changed and put back }
  List := Json.JsonGet(Schema, 'properties');
  Put(List, Name, Part);
  Put(Schema, 'properties', List);
  if Required then
  begin
    List := Json.JsonGet(Schema, 'required');
    Append(List, Json.JsonString(Name));
    Put(Schema, 'required', List);
  end;
end;

function Arg(const Args: TJsonValue; const Name, Kind: string;
  Needed: Boolean): PJsonValue;
var
  Good: Boolean;
begin
  Result := Field(Args, Name);
  if Result = nil then
  begin
    if Needed then
      raise ELLMArgument.CreateFmt('the argument %s is missing', [Name]);
    Exit;
  end;
  { the model does not always keep to the schema, so the type is checked here
    }
  case Kind of
    'string': Good := Result^.Kind = jkString;
    'boolean': Good := Result^.Kind = jkBool;
    'integer': Good := (Result^.Kind = jkNumber) and (Result^.IsInt or
      { 3.0 is an integer in JSON Schema }
      ((Frac(Result^.NumberValue) = 0) and (Abs(Result^.NumberValue) < 1e15)));
  { number: whole numbers count as well }
  else
    Good := Result^.Kind = jkNumber;
  end;
  if not Good then
    raise ELLMArgument.CreateFmt('the argument %s must be of type %s',
      [Name, Kind]);
end;

function IntOf(P: PJsonValue): Int64;
begin
  if P^.IsInt then
    Result := P^.IntValue
  else
    Result := Trunc(P^.NumberValue);
end;

function ArgStr(const Args: TJsonValue; const Name: string): string;
begin
  Result := Arg(Args, Name, 'string', True)^.StringValue;
end;

function ArgStr(const Args: TJsonValue; const Name, Default: string): string;
var
  P: PJsonValue;
begin
  P := Arg(Args, Name, 'string', False);
  if P = nil then
    Result := Default
  else
    Result := P^.StringValue;
end;

function ArgInt(const Args: TJsonValue; const Name: string): Int64;
begin
  Result := IntOf(Arg(Args, Name, 'integer', True));
end;

function ArgInt(const Args: TJsonValue; const Name: string;
  Default: Int64): Int64;
var
  P: PJsonValue;
begin
  P := Arg(Args, Name, 'integer', False);
  if P = nil then
    Result := Default
  else
    Result := IntOf(P);
end;

function ArgFloat(const Args: TJsonValue; const Name: string): Double;
begin
  Result := Arg(Args, Name, 'number', True)^.NumberValue;
end;

function ArgFloat(const Args: TJsonValue; const Name: string;
  Default: Double): Double;
var
  P: PJsonValue;
begin
  P := Arg(Args, Name, 'number', False);
  if P = nil then
    Result := Default
  else
    Result := P^.NumberValue;
end;

function ArgBool(const Args: TJsonValue; const Name: string): Boolean;
begin
  Result := Arg(Args, Name, 'boolean', True)^.BoolValue;
end;

function ArgBool(const Args: TJsonValue; const Name: string;
  Default: Boolean): Boolean;
var
  P: PJsonValue;
begin
  P := Arg(Args, Name, 'boolean', False);
  if P = nil then
    Result := Default
  else
    Result := P^.BoolValue;
end;

{ ---- TSSEParser ---- }

procedure TSSEParser.Feed(const Piece: RawByteString);
begin
  { what was read already is thrown away only here, not after every line }
  if FPos > 0 then
  begin
    Delete(FBuffer, 1, FPos);
    FPos := 0;
  end;
  FBuffer := FBuffer + Piece;
end;

{ A line ends in CR LF, LF or CR. After a CR at the end of the buffer, an LF
  may still come. }
function TSSEParser.NextLine(out Line: string): Boolean;
var
  I: Integer;
begin
  Line := '';
  { the LF of a CR LF whose CR ended the line before }
  if FSkipLF and (FPos < Length(FBuffer)) then
  begin
    if FBuffer[FPos + 1] = #10 then
      Inc(FPos);
    FSkipLF := False;
  end;
  I := FPos + 1;
  while (I <= Length(FBuffer)) and not (FBuffer[I] in [#10, #13]) do
    Inc(I);
  Result := I <= Length(FBuffer);
  { no whole line yet: it stays in the buffer until the next piece }
  if not Result then
    Exit;
  Line := Copy(FBuffer, FPos + 1, I - FPos - 1);
  FSkipLF := FBuffer[I] = #13;
  { the position of the last character that was used, the line end }
  FPos := I;
  if not FStarted then
  begin
    FStarted := True;
    { a byte order mark may stand at the very start of the stream }
    if Copy(Line, 1, 3) = #$EF#$BB#$BF then
      Delete(Line, 1, 3);
  end;
end;

function TSSEParser.Next(out Event, Data: string): Boolean;
var
  Line, Name: string;
  P: Integer;
begin
  Event := '';
  Data := '';
  while NextLine(Line) do
  begin
    { an empty line ends an event }
    if Line = '' then
    begin
      { an event without data is dropped, as the standard says }
      Result := FHasData;
      if Result then
      begin
        Event := FEvent;
        if Event = '' then
          Event := 'message';
        Data := FData;
      end;
      FEvent := '';
      FData := '';
      FHasData := False;
      if Result then
        Exit;
      Continue;
    end;
    { field: value; a line without a colon is a field with an empty value }
    P := Pos(':', Line);
    if P = 0 then
      P := Length(Line) + 1;
    Name := Copy(Line, 1, P - 1);
    { one space after the colon does not belong to the value }
    if (P < Length(Line)) and (Line[P + 1] = ' ') then
      Inc(P);
    Delete(Line, 1, P);
    { several data lines make one text with line breaks between them }
    if Name = 'data' then
    begin
      if FHasData then
        FData := FData + #10;
      FData := FData + Line;
      FHasData := True;
    end
    { id and retry, and comments, which begin with a colon, are passed over }
    else if Name = 'event' then
      FEvent := Line;
  end;
  Result := False;
end;

{ ---- errors ---- }

{ the error in an answer: an object, or just a text }
function ApiError(const Answer: TJsonValue; Status: Integer;
  const RequestId: string): ELLMApiError;
var
  P: PJsonValue;
  Text, Kind, Param: string;
begin
  Kind := '';
  Param := '';
  P := Field(Answer, 'error');
  if P = nil then
    { some servers put the fields of the error at the top }
    P := @Answer;
  if P^.Kind = jkString then
    Text := P^.StringValue
  else
  begin
    Text := Str(P^, 'message');
    Kind := Str(P^, 'type');
    { an event of the Responses API has the type error, and a code }
    if (Kind = '') or (Kind = 'error') then
      Kind := Str(P^, 'code');
    Param := Str(P^, 'param');
  end;
  { nothing known in it: show the start of the answer itself }
  if Text = '' then
    Text := Copy(Dump(Answer), 1, 500);
  if Kind <> '' then
    Text := Kind + ': ' + Text;
  if Status <> 0 then
    Text := Format('HTTP %d, %s', [Status, Text]);
  Result := ELLMApiError.Create(Text);
  Result.Status := Status;
  Result.ErrorType := Kind;
  Result.Param := Param;
  Result.RequestId := RequestId;
end;

{ ---- from a stream to the whole answer ---- }

type
  { Takes the events of a stream, passes the text on and puts together the
    answer that the service gives without a stream. }
  TAssembler = class
  public
    Chat: TLLMChat;
    Answer: TJsonValue;
    Done: Boolean;
    constructor Create(AChat: TLLMChat); virtual;
    procedure Event(const Data: string); virtual;
    procedure Take(const V: TJsonValue); virtual; abstract;
    { after the last event }
    procedure Finish; virtual;
  end;
  TAssemblerClass = class of TAssembler;

  TAnthropicAssembler = class(TAssembler)
  private
    type
      TBlock = record
        { the block as it was announced; the pieces are gathered beside it and
          put into it at the end }
        Start: TJsonValue;
        Text, Input, Signature: string;
        Stopped: Boolean;
      end;
    var
      FBlocks: array of TBlock;
      FUsage: TJsonValue;
    procedure MergeUsage(P: PJsonValue);
    procedure Delta(var Block: TBlock; const D: TJsonValue);
  public
    procedure Take(const V: TJsonValue); override;
    procedure Finish; override;
  end;

  TOpenAIAssembler = class(TAssembler)
  private
    { the finished items, for a last event that comes without them }
    FOutput: TJsonValue;
  public
    constructor Create(AChat: TLLMChat); override;
    procedure Take(const V: TJsonValue); override;
  end;

  TChatAssembler = class(TAssembler)
  private
    type
      TCall = record
        { the number that tells the pieces of parallel calls apart }
        Index: Int64;
        Start: TJsonValue;
        Id, Name, Arguments: string;
      end;
    var
      FCalls: array of TCall;
      { the name of the reasoning field is kept, because it has to go back
        under the same name }
      FContent, FReasoning, FReasoningKey, FRefusal, FFinish: string;
    procedure TakeCall(const V: TJsonValue; Position: Integer);
  public
    procedure Event(const Data: string); override;
    procedure Take(const V: TJsonValue); override;
    procedure Finish; override;
  end;

constructor TAssembler.Create(AChat: TLLMChat);
begin
  inherited Create;
  Chat := AChat;
  Answer := NewObject;
end;

procedure TAssembler.Event(const Data: string);
var
  V: TJsonValue;
begin
  try
    V := Json.JsonParse(Data);
  except
    on E: EJsonError do
      raise ELLMError.Create('the service sent an event that is not JSON: ' +
        Copy(Data, 1, 200));
  end;
  Take(V);
end;

procedure TAssembler.Finish;
begin
end;

procedure TAnthropicAssembler.MergeUsage(P: PJsonValue);
var
  I: Integer;
begin
  if (P = nil) or (P^.Kind <> jkObject) then
    Exit;
  if FUsage.Kind <> jkObject then
    FUsage := NewObject;
  { the counts come in two events: a later one replaces the earlier one, and
    what only the first had stays }
  for I := 0 to High(P^.Keys) do
    if P^.Values[I].Kind <> jkNull then
      Put(FUsage, P^.Keys[I], P^.Values[I]);
end;

procedure TAnthropicAssembler.Delta(var Block: TBlock; const D: TJsonValue);
var
  Piece: string;
  List: TJsonValue;
  P: PJsonValue;
begin
  { what a delta adds depends on its type; unknown types are passed over }
  case Str(D, 'type') of
    'text_delta':
      begin
        Piece := Str(D, 'text');
        Block.Text := Block.Text + Piece;
        Chat.Text(Piece);
      end;
    'thinking_delta':
      begin
        Piece := Str(D, 'thinking');
        Block.Text := Block.Text + Piece;
        Chat.Thinking(Piece);
      end;
    'signature_delta':
      { the signature proves to the service that the thinking is its own }
      Block.Signature := Block.Signature + Str(D, 'signature');
    'input_json_delta':
      { the arguments are parts of a JSON text, which cannot be parsed before
        the end }
      Block.Input := Block.Input + Str(D, 'partial_json');
    'citations_delta':
      begin
        P := Field(D, 'citation');
        if P = nil then
          Exit;
        { citations come one at a time and are added to the list of the block
          }
        List := NewArray;
        if Field(Block.Start, 'citations') <> nil then
          List := Field(Block.Start, 'citations')^;
        Append(List, P^);
        Put(Block.Start, 'citations', List);
      end;
  end;
end;

procedure TAnthropicAssembler.Take(const V: TJsonValue);
var
  Kind: string;
  P: PJsonValue;
  I, N: Integer;
begin
  Kind := Str(V, 'type');
  case Kind of
    { the frame of the answer: id, model and the first counts, with no content
      yet }
    'message_start':
      if Field(V, 'message') <> nil then
      begin
        Answer := Field(V, 'message')^;
        MergeUsage(Field(Answer, 'usage'));
      end;
    'content_block_start':
      begin
        N := Num(V, 'index');
        { blocks are numbered from 0 and come one after the other }
        if (N <> Length(FBlocks)) or (Field(V, 'content_block') = nil) then
          raise ELLMError.Create('the service sent its blocks out of order');
        SetLength(FBlocks, N + 1);
        FBlocks[N].Start := Field(V, 'content_block')^;
        { usually empty here }
        case Str(FBlocks[N].Start, 'type') of
          'text':
            begin
              FBlocks[N].Text := Str(FBlocks[N].Start, 'text');
              Chat.Text(FBlocks[N].Text);
            end;
          'thinking':
            begin
              FBlocks[N].Text := Str(FBlocks[N].Start, 'thinking');
              Chat.Thinking(FBlocks[N].Text);
            end;
        end;
      end;
    'content_block_delta':
      begin
        N := Num(V, 'index');
        P := Field(V, 'delta');
        if (P <> nil) and (N >= 0) and (N <= High(FBlocks)) then
          Delta(FBlocks[N], P^);
      end;
    'content_block_stop':
      begin
        N := Num(V, 'index');
        if (N >= 0) and (N <= High(FBlocks)) then
          FBlocks[N].Stopped := True;
      end;
    { the reason for the stop, and the final counts of tokens }
    'message_delta':
      begin
        P := Field(V, 'delta');
        if P <> nil then
          for I := 0 to High(P^.Keys) do
            Put(Answer, P^.Keys[I], P^.Values[I]);
        MergeUsage(Field(V, 'usage'));
      end;
    'message_stop':
      Done := True;
    'error':
      raise ApiError(V, 0, '');
  end;
  { ping and kinds that are not known yet mean nothing here }
end;

procedure TAnthropicAssembler.Finish;
var
  Content, Args: TJsonValue;
  I: Integer;
begin
  { now the pieces are put into the blocks, and the blocks into the answer }
  Content := NewArray;
  for I := 0 to High(FBlocks) do
  begin
    case Str(FBlocks[I].Start, 'type') of
      'text':
        PutStr(FBlocks[I].Start, 'text', FBlocks[I].Text);
      'thinking':
        begin
          PutStr(FBlocks[I].Start, 'thinking', FBlocks[I].Text);
          if FBlocks[I].Signature <> '' then
            PutStr(FBlocks[I].Start, 'signature', FBlocks[I].Signature);
        end;
    else
      { a tool call, of the program or of the service }
      if FBlocks[I].Input <> '' then
      begin
        { text that broke off at the limit of tokens is no error of the
          service; the stop reason tells the caller }
        if not ParseArguments(FBlocks[I].Input, Args) and
          (Str(Answer, 'stop_reason') = 'tool_use') then
          raise ELLMError.Create('the service sent a tool call that is not ' +
            'JSON: ' + Copy(FBlocks[I].Input, 1, 200));
        Put(FBlocks[I].Start, 'input', Args);
      end;
    end;
    Append(Content, FBlocks[I].Start);
  end;
  Put(Answer, 'content', Content);
  if FUsage.Kind = jkObject then
    Put(Answer, 'usage', FUsage);
end;

constructor TOpenAIAssembler.Create(AChat: TLLMChat);
begin
  inherited Create(AChat);
  FOutput := NewArray;
end;

procedure TOpenAIAssembler.Take(const V: TJsonValue);
var
  P: PJsonValue;
begin
  { the pieces are only shown; the whole answer comes with the last event }
  case Str(V, 'type') of
    'response.output_text.delta', 'response.refusal.delta':
      Chat.Text(Str(V, 'delta'));
    'response.reasoning_summary_text.delta', 'response.reasoning_text.delta':
      Chat.Thinking(Str(V, 'delta'));
    'response.output_item.done':
      if Field(V, 'item') <> nil then
        Append(FOutput, Field(V, 'item')^);
    'response.completed', 'response.incomplete', 'response.failed':
      if Field(V, 'response') <> nil then
      begin
        Answer := Field(V, 'response')^;
        { with nothing stored at OpenAI the output may be empty here, so what
          came before is used }
        P := Field(Answer, 'output');
        if (P = nil) or (Length(P^.Items) = 0) then
          Put(Answer, 'output', FOutput);
        Done := True;
      end;
    'error':
      raise ApiError(V, 0, '');
  end;
end;

procedure TChatAssembler.Event(const Data: string);
begin
  if Trim(Data) = '[DONE]' then
    Done := True
  else
    inherited Event(Data);
end;

{ A call comes in pieces with the same index, the id and name in the first.
  Some servers leave the index out or give every call the index 0, so a new
  id starts a new call too. }
procedure TChatAssembler.TakeCall(const V: TJsonValue; Position: Integer);
var
  Index: Int64;
  Id, Name: string;
  I, N: Integer;
  F: PJsonValue;
begin
  if Field(V, 'index') <> nil then
    Index := Num(V, 'index')
  else
    Index := Position;
  Id := Str(V, 'id');
  N := -1;
  for I := 0 to High(FCalls) do
    if FCalls[I].Index = Index then
      N := I;
  { the same index but another id: a new call }
  if (N >= 0) and (Id <> '') and (FCalls[N].Id <> '') and
    (FCalls[N].Id <> Id) then
    N := -1;
  if N < 0 then
  begin
    N := Length(FCalls);
    { the first piece also has fields that the unit does not know; they are
      kept }
    SetLength(FCalls, N + 1);
    FCalls[N].Index := Index;
    FCalls[N].Start := V;
    Drop(FCalls[N].Start, 'index');
  end;
  if Id <> '' then
    FCalls[N].Id := Id;
  F := Field(V, 'function');
  if F = nil then
    Exit;
  Name := Str(F^, 'name');
  if Name <> '' then
    FCalls[N].Name := Name;
  { arguments come as pieces of text, or whole as an object from some servers
    }
  F := Field(F^, 'arguments');
  if F = nil then
    Exit;
  if F^.Kind = jkString then
    FCalls[N].Arguments := FCalls[N].Arguments + F^.StringValue
  else
    FCalls[N].Arguments := Dump(F^);
end;

procedure TChatAssembler.Take(const V: TJsonValue);
var
  P, D: PJsonValue;
  Piece, Key: string;
  I: Integer;
begin
  if Field(V, 'error') <> nil then
    raise ApiError(V, 0, '');
  { everything beside the choices, such as the id, the model and the usage }
  for I := 0 to High(V.Keys) do
    if (V.Keys[I] <> 'choices') and (V.Values[I].Kind <> jkNull) then
      Put(Answer, V.Keys[I], V.Values[I]);
  P := Field(V, 'choices');
  { the last piece may have the usage alone }
  if (P = nil) or (Length(P^.Items) = 0) then
    Exit;
  { there is only one choice, because the unit never asks for more }
  P := @P^.Items[0];
  if Str(P^, 'finish_reason') <> '' then
    FFinish := Str(P^, 'finish_reason');
  D := Field(P^, 'delta');
  if D = nil then
    Exit;
  Piece := TextOf(Field(D^, 'content'));
  if Piece <> '' then
  begin
    FContent := FContent + Piece;
    Chat.Text(Piece);
  end;
  Piece := Str(D^, 'refusal');
  if Piece <> '' then
  begin
    FRefusal := FRefusal + Piece;
    Chat.Text(Piece);
  end;
  { the name of the field depends on the server }
  { a server that sends both names sends the same text twice, so the first
    name that comes decides }
  for Key in TStringArray.Create('reasoning_content', 'reasoning') do
  begin
    Piece := Str(D^, Key);
    if (Piece <> '') and ((FReasoningKey = '') or (FReasoningKey = Key)) then
    begin
      FReasoningKey := Key;
      FReasoning := FReasoning + Piece;
      Chat.Thinking(Piece);
    end;
  end;
  D := Field(D^, 'tool_calls');
  if D <> nil then
    for I := 0 to High(D^.Items) do
      TakeCall(D^.Items[I], I);
end;

procedure TChatAssembler.Finish;
var
  Message, Choice, Choices, Calls, Call, Func: TJsonValue;
  I: Integer;
begin
  { some servers end the stream without [DONE] }
  if FFinish <> '' then
    Done := True;
  { the same form as an answer without a stream, so that ReadChat needs only
    one way }
  Message := NewObject;
  PutStr(Message, 'role', 'assistant');
  PutStr(Message, 'content', FContent);
  if FRefusal <> '' then
    PutStr(Message, 'refusal', FRefusal);
  if FReasoning <> '' then
    PutStr(Message, FReasoningKey, FReasoning);
  if FCalls <> nil then
  begin
    Calls := NewArray;
    for I := 0 to High(FCalls) do
    begin
      Call := FCalls[I].Start;
      PutStr(Call, 'id', FCalls[I].Id);
      Func := NewObject;
      if Field(Call, 'function') <> nil then
        Func := Field(Call, 'function')^;
      PutStr(Func, 'name', FCalls[I].Name);
      PutStr(Func, 'arguments', FCalls[I].Arguments);
      Put(Call, 'function', Func);
      Append(Calls, Call);
    end;
    Put(Message, 'tool_calls', Calls);
  end;
  Choice := NewObject;
  Put(Choice, 'message', Message);
  PutStr(Choice, 'finish_reason', FFinish);
  Choices := NewArray;
  Append(Choices, Choice);
  Put(Answer, 'choices', Choices);
end;

{ ---- the answer of one request ---- }

const
  Assemblers: array[TLLMProtocol] of TAssemblerClass = (TAnthropicAssembler,
    TOpenAIAssembler, TChatAssembler);

type
  TAnswerSink = class(TLLMSink)
  private
    FChat: TLLMChat;
    FParser: TSSEParser;
    FAssembler: TAssembler;
    FBody: RawByteString;
    FStreaming: Boolean;
  public
    Status: Integer;
    RequestId, RetryAfter, ShouldRetry: string;
    constructor Create(AProtocol: TLLMProtocol; AChat: TLLMChat);
    destructor Destroy; override;
    procedure Head(AStatus: Integer; const Names, Values: TStringArray);
      override;
    function Data(const Piece: RawByteString): Boolean; override;
    { the whole answer; raises ELLMApiError for an error }
    function Answer: TJsonValue;
  end;

constructor TAnswerSink.Create(AProtocol: TLLMProtocol; AChat: TLLMChat);
begin
  inherited Create;
  FChat := AChat;
  FParser := TSSEParser.Create;
  FAssembler := Assemblers[AProtocol].Create(AChat);
end;

destructor TAnswerSink.Destroy;
begin
  FAssembler.Free;
  FParser.Free;
  inherited Destroy;
end;

procedure TAnswerSink.Head(AStatus: Integer; const Names,
  Values: TStringArray);
begin
  Status := AStatus;
  RequestId := LLMTransport.HeaderValue(Names, Values, 'request-id');
  if RequestId = '' then
    RequestId := LLMTransport.HeaderValue(Names, Values, 'x-request-id');
  RetryAfter := LLMTransport.HeaderValue(Names, Values, 'retry-after');
  ShouldRetry := LLMTransport.HeaderValue(Names, Values, 'x-should-retry');
  { an error, and the answer of a server that cannot stream, is plain JSON }
  FStreaming := (Status div 100 = 2) and (Pos('text/event-stream',
    LowerCase(LLMTransport.HeaderValue(Names, Values, 'content-type'))) = 1);
end;

function TAnswerSink.Data(const Piece: RawByteString): Boolean;
var
  Event, Text: string;
begin
  { an exception from here ends the request }
  FChat.CheckCancelled;
  Result := True;
  if not FStreaming then
  begin
    FBody := FBody + Piece;
    Exit;
  end;
  FParser.Feed(Piece);
  while not FAssembler.Done and FParser.Next(Event, Text) do
  begin
    FAssembler.Event(Text);
    FChat.CheckCancelled;
  end;
  { False: nothing more is wanted, the connection may be closed }
  Result := not FAssembler.Done;
end;

function TAnswerSink.Answer: TJsonValue;
var
  Text: string;
begin
  if FStreaming then
  begin
    FAssembler.Finish;
    { the stream ended before its last event, so a part of the answer is
      missing }
    if not FAssembler.Done then
      raise ELLMConnectionError.Create('the answer broke off');
    Exit(FAssembler.Answer);
  end;
  try
    Result := Json.JsonParse(FBody);
  except
    on EJsonError do
    begin
      Text := Trim(Copy(FBody, 1, 500));
      { an error page of a proxy is often HTML; its start is put into the
        message }
      if Status div 100 = 2 then
        raise ELLMConnectionError.Create('the answer is not JSON: ' + Text);
      Result := Json.JsonString(Text);
    end;
  end;
  if Status div 100 <> 2 then
    raise ApiError(Result, Status, RequestId);
end;

{ ---- TLLMClient ---- }

constructor TLLMClient.Create(AProtocol: TLLMProtocol; const ABaseUrl,
  AModel: string; const AApiKey: string);
begin
  inherited Create;
  FProtocol := AProtocol;
  BaseUrl := ABaseUrl;
  Model := AModel;
  ApiKey := AApiKey;
  Stream := True;
  { long, because a model may think for minutes before the first word }
  TimeoutSec := 600;
  MaxRetries := 2;
  RetryDelaySec := 0.5;
  FOptions := NewObject;
  FTransport := LLMTransport.DefaultTransport;
end;

destructor TLLMClient.Destroy;
begin
  FTransport.Free;
  inherited Destroy;
end;

procedure TLLMClient.SetTransport(ATransport: TLLMTransport);
begin
  if ATransport = FTransport then
    Exit;
  { the client owns its transport, so the old one goes }
  FTransport.Free;
  FTransport := ATransport;
end;

procedure TLLMClient.SetOption(const Name: string; const Value: TJsonValue);
begin
  Put(FOptions, Name, Value);
end;

procedure TLLMClient.SetHeader(const Name, Value: string);
var
  I: Integer;
begin
  { names of headers do not depend on case }
  for I := 0 to High(FHeaderNames) do
    if SameText(FHeaderNames[I], Name) then
    begin
      FHeaderValues[I] := Value;
      Exit;
    end;
  Insert(Name, FHeaderNames, Length(FHeaderNames));
  Insert(Value, FHeaderValues, Length(FHeaderValues));
end;

function TLLMClient.HttpRequest(const Body: TJsonValue): TLLMHttpRequest;
var
  Names, Values: TStringArray;

  procedure Header(const Name, Value: string);
  begin
    Insert(Name, Names, Length(Names));
    Insert(Value, Values, Length(Values));
  end;

const
  Paths: array[TLLMProtocol] of string = ('/messages', '/responses',
    '/chat/completions');
var
  Key, Url: string;
  I, J: Integer;
begin
  Names := nil;
  Values := nil;
  { a key read from a file often has a line break }
  Key := Trim(ApiKey);
  Url := BaseUrl;
  { so that an address with a / at the end works too }
  while (Url <> '') and (Url[Length(Url)] = '/') do
    SetLength(Url, Length(Url) - 1);
  { other servers, such as Ollama, need no key }
  if Key = '' then
    if Url = AnthropicUrl then
      raise ELLMError.Create('no API key: set ANTHROPIC_API_KEY or ApiKey')
    else if Url = OpenAIUrl then
      raise ELLMError.Create('no API key: set OPENAI_API_KEY or ApiKey');

  Header('Content-Type', 'application/json');
  if Stream then
    Header('Accept', 'text/event-stream')
  else
    Header('Accept', 'application/json');
  Header('User-Agent', 'PythonToPascal-LLMClient');
  if FProtocol = lpAnthropic then
  begin
    Header('anthropic-version', AnthropicVersion);
    if Key <> '' then
      Header('x-api-key', Key);
  end
  else if Key <> '' then
    Header('Authorization', 'Bearer ' + Key);
  { the headers of the caller replace those of the unit; an empty one takes a
    header out }
  for I := 0 to High(FHeaderNames) do
  begin
    for J := High(Names) downto 0 do
      if SameText(Names[J], FHeaderNames[I]) then
      begin
        Delete(Names, J, 1);
        Delete(Values, J, 1);
      end;
    if FHeaderValues[I] <> '' then
      Header(FHeaderNames[I], FHeaderValues[I]);
  end;

  Result.Url := Url + Paths[FProtocol];
  Result.HeaderNames := Names;
  Result.HeaderValues := Values;
  Result.Body := Dump(Body);
  Result.TimeoutSec := TimeoutSec;
end;

{ whether the same request may succeed a moment later }
function CanRetry(E: Exception; const ShouldRetry: string): Boolean;
var
  Api: ELLMApiError;
begin
  { the wait was as long as the caller allowed; another one would double it }
  if E is ELLMTimeoutError then
    Exit(False);
  if E is ELLMConnectionError then
    Exit(True);
  if not (E is ELLMApiError) then
    Exit(False);
  { the service itself says whether it makes sense }
  if ShouldRetry <> '' then
    Exit(SameText(ShouldRetry, 'true'));
  Api := ELLMApiError(E);
  case Api.Status of
    { no status: the error came in the middle of a stream that began with 200
      }
    0: Result := (Api.ErrorType = 'overloaded_error') or
      (Api.ErrorType = 'api_error') or (Api.ErrorType = 'rate_limit_error') or
      (Api.ErrorType = 'server_error') or
      (Api.ErrorType = 'rate_limit_exceeded');
    { too slow, a conflict or too many requests }
    408, 409, 429: Result := True;
  else
    Result := Api.Status >= 500;
  end;
end;

function TLLMClient.Send(const Body: TJsonValue; Chat: TLLMChat): TJsonValue;
var
  Request: TLLMHttpRequest;
  Current: TJsonValue;
  Sink: TAnswerSink;
  Attempt: Integer;
  Delay, Asked: Double;
  Plain: TFormatSettings;
begin
  { a copy: the body of the caller stays as it is }
  Current := Body;
  if FNoEncrypted then
    Drop(Current, 'include');
  Request := HttpRequest(Current);
  { the header Retry-After has a point, whatever the system uses }
  Plain := DefaultFormatSettings;
  Plain.DecimalSeparator := '.';
  Attempt := 0;
  Delay := RetryDelaySec;
  repeat
    { -1: the service named no time }
    Asked := -1;
    { a new sink for each attempt, without anything from the one before }
    Sink := TAnswerSink.Create(FProtocol, Chat);
    try
      try
        FTransport.Post(Request, Sink);
        Exit(Sink.Answer);
      except
        on E: ELLMError do
        begin
          { OpenAI models that do not reason refuse to include reasoning }
          if (FProtocol = lpOpenAI) and not FNoEncrypted and
            (E is ELLMApiError) and (ELLMApiError(E).Status = 400) and
            (Pos('include', ELLMApiError(E).Param) = 1) and
            (Field(FOptions, 'include') = nil) then
          begin
            FNoEncrypted := True;
            Drop(Current, 'include');
            Request := HttpRequest(Current);
            { this is not counted as an attempt, and the next one starts at
              once }
            Asked := 0;
          end
          else
          begin
            { once text was passed on, a second attempt would show it twice }
            if (Attempt >= MaxRetries) or Chat.FDelivered or
              not CanRetry(E, Sink.ShouldRetry) then
              raise;
            Inc(Attempt);
            Asked := StrToFloatDef(Sink.RetryAfter, -1, Plain);
            { nobody wants to wait that long without being told }
            if Asked > 60 then
              raise;
          end;
        end;
      end;
    finally
      Sink.Free;
    end;
    { without word from the service each pause is twice as long as the last }
    if Asked < 0 then
    begin
      Asked := Delay;
      Delay := Delay * 2;
    end;
    Sleep(Round(Asked * 1000));
    Chat.CheckCancelled;
  until False;
end;

function TLLMClient.Ask(const Text: string; const System: string): string;
var
  Chat: TLLMChat;
begin
  Chat := TLLMChat.Create(Self);
  try
    Chat.System := System;
    Result := Chat.Ask(Text).Text;
  finally
    Chat.Free;
  end;
end;

{ ---- reading an answer ---- }

procedure AddCall(var Reply: TLLMReply; const Id, Name, Text: string);
var
  Call: TLLMToolCall;
begin
  Call.Id := Id;
  Call.Name := Name;
  Call.ArgumentsText := Text;
  { arguments that are no object do not raise here: the model is told, and may
    try again }
  Call.Valid := ParseArguments(Text, Call.Arguments);
  SetLength(Reply.ToolCalls, Length(Reply.ToolCalls) + 1);
  Reply.ToolCalls[High(Reply.ToolCalls)] := Call;
end;

procedure ReadAnthropic(var Reply: TLLMReply);
var
  P: PJsonValue;
  I: Integer;
begin
  P := Field(Reply.Raw, 'content');
  if P <> nil then
    for I := 0 to High(P^.Items) do
      case Str(P^.Items[I], 'type') of
        'text': Reply.Text := Reply.Text + Str(P^.Items[I], 'text');
        'thinking':
          Reply.Thinking := Reply.Thinking + Str(P^.Items[I], 'thinking');
        'tool_use':
          { a call without arguments may lack the field }
          if Field(P^.Items[I], 'input') = nil then
            AddCall(Reply, Str(P^.Items[I], 'id'), Str(P^.Items[I], 'name'),
              '')
          else
            AddCall(Reply, Str(P^.Items[I], 'id'), Str(P^.Items[I], 'name'),
              Dump(Field(P^.Items[I], 'input')^));
      end;
  Reply.StopReason := Str(Reply.Raw, 'stop_reason');
  case Reply.StopReason of
    { the words of the service become the five kinds that a program has to
      tell apart }
    'end_turn', 'stop_sequence': Reply.Stop := lsEnd;
    'tool_use': Reply.Stop := lsToolUse;
    'max_tokens', 'model_context_window_exceeded': Reply.Stop := lsLength;
    'refusal':
      begin
        Reply.Stop := lsRefusal;
        P := Field(Reply.Raw, 'stop_details');
        if P <> nil then
          Reply.Refusal := Str(P^, 'explanation');
      end;
    'pause_turn': Reply.Stop := lsPause;
  end;
  P := Field(Reply.Raw, 'usage');
  if P <> nil then
  begin
    Reply.Usage.CachedTokens := Num(P^, 'cache_read_input_tokens');
    { Anthropic counts the tokens from the cache and those written to it apart
      from the others }
    Reply.Usage.InputTokens := Num(P^, 'input_tokens') +
      Num(P^, 'cache_creation_input_tokens') + Reply.Usage.CachedTokens;
    Reply.Usage.OutputTokens := Num(P^, 'output_tokens');
  end;
end;

procedure ReadOpenAI(var Reply: TLLMReply);
var
  P, Parts: PJsonValue;
  I, J: Integer;
begin
  if (Field(Reply.Raw, 'error') <> nil) or
    (Str(Reply.Raw, 'status') = 'failed') then
    { a failed answer comes with the status 200 as well }
    raise ApiError(Reply.Raw, 0, '');
  P := Field(Reply.Raw, 'output');
  if P <> nil then
    for I := 0 to High(P^.Items) do
      case Str(P^.Items[I], 'type') of
        'message':
          begin
            Parts := Field(P^.Items[I], 'content');
            if Parts <> nil then
              for J := 0 to High(Parts^.Items) do
              begin
                Reply.Text := Reply.Text + Str(Parts^.Items[J], 'text');
                Reply.Refusal := Reply.Refusal +
                  Str(Parts^.Items[J], 'refusal');
              end;
          end;
        'reasoning':
          Reply.Thinking := Reply.Thinking +
            TextOf(Field(P^.Items[I], 'summary'));
        'function_call':
          { the result has to name call_id, not the id of the item }
          AddCall(Reply, Str(P^.Items[I], 'call_id'),
            Str(P^.Items[I], 'name'), Str(P^.Items[I], 'arguments'));
      end;
  Reply.StopReason := Str(Reply.Raw, 'status');
  { this service has no word of its own for tool calls; they are found in the
    output }
  if Reply.StopReason = 'completed' then
    Reply.Stop := lsEnd
  else
  begin
    P := Field(Reply.Raw, 'incomplete_details');
    if P <> nil then
      Reply.StopReason := Str(P^, 'reason');
    case Reply.StopReason of
      'max_output_tokens': Reply.Stop := lsLength;
      'content_filter': Reply.Stop := lsRefusal;
    end;
  end;
  if Reply.Refusal <> '' then
    Reply.Stop := lsRefusal
  else if (Reply.Stop = lsEnd) and (Reply.ToolCalls <> nil) then
    Reply.Stop := lsToolUse;
  P := Field(Reply.Raw, 'usage');
  if P <> nil then
  begin
    { here the count includes the cached tokens }
    Reply.Usage.InputTokens := Num(P^, 'input_tokens');
    Reply.Usage.OutputTokens := Num(P^, 'output_tokens');
    P := Field(P^, 'input_tokens_details');
    if P <> nil then
      Reply.Usage.CachedTokens := Num(P^, 'cached_tokens');
  end;
end;

procedure ReadChat(var Reply: TLLMReply);
var
  P, M, F: PJsonValue;
  I: Integer;
  Text: string;
begin
  if Field(Reply.Raw, 'error') <> nil then
    raise ApiError(Reply.Raw, 0, '');
  P := Field(Reply.Raw, 'choices');
  if (P = nil) or (Length(P^.Items) = 0) then
    raise ELLMError.Create('the answer has no choices: ' +
      Copy(Dump(Reply.Raw), 1, 200));
  P := @P^.Items[0];
  Reply.StopReason := Str(P^, 'finish_reason');
  M := Field(P^, 'message');
  if M <> nil then
  begin
    Reply.Text := TextOf(Field(M^, 'content'));
    Reply.Refusal := Str(M^, 'refusal');
    Reply.Thinking := Str(M^, 'reasoning_content');
    if Reply.Thinking = '' then
      Reply.Thinking := Str(M^, 'reasoning');
    M := Field(M^, 'tool_calls');
  end;
  if M <> nil then
    for I := 0 to High(M^.Items) do
    begin
      F := Field(M^.Items[I], 'function');
      if F = nil then
        Continue;
      Text := Str(F^, 'arguments');
      { some servers send an object in place of its text }
      if (Field(F^, 'arguments') <> nil) and
        (Field(F^, 'arguments')^.Kind = jkObject) then
        Text := Dump(Field(F^, 'arguments')^);
      AddCall(Reply, Str(M^.Items[I], 'id'), Str(F^, 'name'), Text);
    end;
  case Reply.StopReason of
    { some servers say stop when there are tool calls }
    'stop', 'tool_calls', 'function_call', 'eos':
      if Reply.ToolCalls <> nil then
        Reply.Stop := lsToolUse
      else
        Reply.Stop := lsEnd;
    'length': Reply.Stop := lsLength;
    'content_filter': Reply.Stop := lsRefusal;
  end;
  if Reply.Refusal <> '' then
    Reply.Stop := lsRefusal;
  P := Field(Reply.Raw, 'usage');
  if P <> nil then
  begin
    Reply.Usage.InputTokens := Num(P^, 'prompt_tokens');
    Reply.Usage.OutputTokens := Num(P^, 'completion_tokens');
    P := Field(P^, 'prompt_tokens_details');
    if P <> nil then
      Reply.Usage.CachedTokens := Num(P^, 'cached_tokens');
  end;
end;

{ ---- TLLMChat ---- }

constructor TLLMChat.Create(AClient: TLLMClient);
begin
  inherited Create;
  FClient := AClient;
  { a model that calls tools again and again is stopped after this many
    requests }
  MaxRounds := 20;
end;

procedure TLLMChat.Item(const V: TJsonValue);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := V;
end;

procedure TLLMChat.Save(out State: TState);
begin
  { the messages are only ever added at the end, so their number is enough to
    go back }
  State.Count := Length(FItems);
  { Copy, because otherwise both would share one array }
  State.Results := Copy(FResults);
  State.Open := Copy(FOpen);
end;

procedure TLLMChat.Restore(const State: TState);
begin
  SetLength(FItems, State.Count);
  FResults := Copy(State.Results);
  FOpen := Copy(State.Open);
end;

procedure TLLMChat.Cancel;
begin
  { only a mark: the next piece or the next tool sees it }
  FCancelled := True;
end;

procedure TLLMChat.CheckCancelled;
begin
  if FCancelled then
    raise ELLMCancelled.Create('cancelled');
end;

procedure TLLMChat.Clear;
begin
  FItems := nil;
  FResults := nil;
  FOpen := nil;
end;

function TLLMChat.GetMessages: TJsonValue;
var
  I: Integer;
begin
  Result := NewArray;
  SetLength(Result.Items, Length(FItems));
  for I := 0 to High(FItems) do
    Result.Items[I] := FItems[I];
end;

procedure TLLMChat.Text(const Piece: string);
begin
  if Piece = '' then
    Exit;
  { something reached the program, so the request must not be repeated }
  if Assigned(OnText) or Assigned(FTextProc) then
    FDelivered := True;
  if Assigned(OnText) then
    OnText(Piece);
  if Assigned(FTextProc) then
    FTextProc(Piece);
end;

procedure TLLMChat.Thinking(const Piece: string);
begin
  if (Piece = '') or not Assigned(OnThinking) then
    Exit;
  FDelivered := True;
  OnThinking(Piece);
end;

{ ---- tools ---- }

function TLLMChat.FindTool(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FTools) do
    if FTools[I].Name = Name then
      Exit(I);
  Result := -1;
end;

procedure TLLMChat.DoAddTool(const Tool: TTool);
begin
  if FindTool(Tool.Name) >= 0 then
    raise ELLMError.Create('there is a tool ' + Tool.Name + ' already');
  if Tool.Schema.Kind <> jkObject then
    raise ELLMError.Create('the schema of ' + Tool.Name +
      ' is not a JSON object');
  SetLength(FTools, Length(FTools) + 1);
  FTools[High(FTools)] := Tool;
end;

procedure TLLMChat.AddTool(const Name, Description: string;
  const Schema: TJsonValue; Func: TLLMToolFunc; Strict: Boolean);
var
  Tool: TTool;
begin
  Tool.Name := Name;
  Tool.Description := Description;
  Tool.Schema := Schema;
  Tool.Strict := Strict;
  Tool.Func := Func;
  { a tool has a function, a method or neither; the last one is left to the
    program }
  Tool.Method := nil;
  DoAddTool(Tool);
end;

procedure TLLMChat.AddTool(const Name, Description: string;
  const Schema: TJsonValue; Method: TLLMToolMethod; Strict: Boolean);
var
  Tool: TTool;
begin
  Tool.Name := Name;
  Tool.Description := Description;
  Tool.Schema := Schema;
  Tool.Strict := Strict;
  Tool.Func := nil;
  Tool.Method := Method;
  DoAddTool(Tool);
end;

procedure TLLMChat.AddTool(const Name, Description: string;
  const Schema: TJsonValue; Strict: Boolean);
var
  Tool: TTool;
begin
  Tool.Name := Name;
  Tool.Description := Description;
  Tool.Schema := Schema;
  Tool.Strict := Strict;
  Tool.Func := nil;
  Tool.Method := nil;
  DoAddTool(Tool);
end;

procedure TLLMChat.AddRawTool(const Tool: TJsonValue);
begin
  SetLength(FRawTools, Length(FRawTools) + 1);
  FRawTools[High(FRawTools)] := Tool;
end;

procedure TLLMChat.ToolResult(const Call: TLLMToolCall; const Output: string;
  IsError: Boolean);
var
  I, N: Integer;
begin
  N := -1;
  { only a call that the model made, and only once }
  for I := 0 to High(FOpen) do
    if FOpen[I].Id = Call.Id then
      N := I;
  if N < 0 then
    raise ELLMError.Create('no call ' + Call.Id + ' waits for a result');
  Delete(FOpen, N, 1);
  N := Length(FResults);
  SetLength(FResults, N + 1);
  FResults[N].Id := Call.Id;
  FResults[N].Text := Output;
  FResults[N].IsError := IsError;
end;

procedure TLLMChat.RunTool(const Call: TLLMToolCall);
var
  N: Integer;
  Allow: Boolean;
  Output: string;
begin
  { a wrong name or wrong arguments are told to the model, which usually
    corrects itself }
  N := FindTool(Call.Name);
  if N < 0 then
  begin
    ToolResult(Call, 'There is no tool ' + Call.Name + '.', True);
    Exit;
  end;
  if not Call.Valid then
  begin
    ToolResult(Call, 'The arguments are not a JSON object: ' +
      Call.ArgumentsText, True);
    Exit;
  end;
  if not Assigned(FTools[N].Func) and not Assigned(FTools[N].Method) then
    raise ELLMError.Create('the tool ' + Call.Name + ' has no handler');
  Allow := True;
  { the program may ask its user first }
  if Assigned(OnToolCall) then
    OnToolCall(Call, Allow);
  if not Allow then
  begin
    ToolResult(Call, 'The user did not allow this call.', True);
    Exit;
  end;
  try
    if Assigned(FTools[N].Func) then
      Output := FTools[N].Func(Call.Arguments)
    else
      Output := FTools[N].Method(Call.Arguments);
  except
    { these two are meant for the program, not for the model }
    on EAbort do
      raise;
    on ELLMError do
      raise;
    { any other error is the result of the tool, and the model can react to it
      }
    on E: Exception do
    begin
      ToolResult(Call, E.Message, True);
      Exit;
    end;
  end;
  ToolResult(Call, Output);
end;

{ ---- the conversation in the form of the protocol ---- }

{ The tool results that wait, then the question. Claude takes them in one
  message, results first. }
procedure TLLMChat.Flush(const UserText: string; HasText: Boolean);
var
  V, Content, Part: TJsonValue;
  I: Integer;
begin
  Content := NewArray;
  for I := 0 to High(FResults) do
  begin
    V := NewObject;
    case FClient.Protocol of
      lpAnthropic:
        begin
          PutStr(V, 'type', 'tool_result');
          PutStr(V, 'tool_use_id', FResults[I].Id);
          PutStr(V, 'content', FResults[I].Text);
          if FResults[I].IsError then
            Put(V, 'is_error', Json.JsonBool(True));
          { for Claude all results become parts of one message; the other two
            get a message for each result }
          Append(Content, V);
          Continue;
        end;
      lpOpenAI:
        begin
          PutStr(V, 'type', 'function_call_output');
          PutStr(V, 'call_id', FResults[I].Id);
        end;
      lpChat:
        begin
          PutStr(V, 'role', 'tool');
          PutStr(V, 'tool_call_id', FResults[I].Id);
        end;
    end;
    { these two have no mark for an error }
    if FResults[I].IsError then
      Part := Json.JsonString('Error: ' + FResults[I].Text)
    else
      Part := Json.JsonString(FResults[I].Text);
    if FClient.Protocol = lpOpenAI then
      Put(V, 'output', Part)
    else
      Put(V, 'content', Part);
    Item(V);
  end;
  FResults := nil;

  { nothing to say: the results are in the list already, or there were none }
  if (Content.Items = nil) and not HasText then
    Exit;
  V := NewObject;
  PutStr(V, 'role', 'user');
  { a question alone may be plain text }
  if Content.Items = nil then
    PutStr(V, 'content', UserText)
  else
  begin
    if HasText then
    begin
      Part := NewObject;
      PutStr(Part, 'type', 'text');
      PutStr(Part, 'text', UserText);
      Append(Content, Part);
    end;
    Put(V, 'content', Content);
  end;
  Item(V);
end;

{ what the model said, as it has to go back }
procedure TLLMChat.KeepReply(const Reply: TLLMReply);
var
  V, Content, Calls, Call, Func: TJsonValue;
  P: PJsonValue;
  I, N: Integer;
  Key: string;
begin
  case FClient.Protocol of
    lpAnthropic:
      begin
        P := Field(Reply.Raw, 'content');
        if P = nil then
          Exit;
        Content := P^;
        { reasoning that was cut off has no signature }
        N := Length(Content.Items);
        { blocks of thinking at the end are dropped until something whole
          remains }
        if Reply.Stop = lsLength then
          while (N > 0) and (Str(Content.Items[N - 1], 'type') =
            'thinking') do
            Dec(N);
        SetLength(Content.Items, N);
        if N = 0 then
          Exit;
        V := NewObject;
        PutStr(V, 'role', 'assistant');
        Put(V, 'content', Content);
        Item(V);
      end;
    lpOpenAI:
      begin
        P := Field(Reply.Raw, 'output');
        { the items go back as they came, calls included }
        if P <> nil then
          for I := 0 to High(P^.Items) do
            { without its encrypted content, reasoning that OpenAI did not
              store cannot go back }
            if (Str(P^.Items[I], 'type') <> 'reasoning') or
              (Str(P^.Items[I], 'encrypted_content') <> '') then
              Item(P^.Items[I]);
      end;
    lpChat:
      begin
        if (Reply.Text = '') and (Reply.ToolCalls = nil) then
          Exit;
        { not nil here: ReadChat raised already if there were no choices }
        P := @Field(Reply.Raw, 'choices')^.Items[0];
        P := Field(P^, 'message');
        V := NewObject;
        PutStr(V, 'role', 'assistant');
        PutStr(V, 'content', Reply.Text);
        { DeepSeek needs it back }
        for Key in TStringArray.Create('reasoning_content', 'reasoning') do
          if Str(P^, Key) <> '' then
            PutStr(V, Key, Str(P^, Key));
        P := Field(P^, 'tool_calls');
        if (P <> nil) and (Reply.ToolCalls <> nil) then
        begin
          { N counts the calls that have a function, as in Reply.ToolCalls }
          Calls := NewArray;
          N := 0;
          for I := 0 to High(P^.Items) do
          begin
            Call := P^.Items[I];
            if Field(Call, 'function') = nil then
              Continue;
            { with fields of the service's own, such as Gemini's thought
              signature }
            Func := Field(Call, 'function')^;
            { servers refuse arguments that are not JSON }
            if Reply.ToolCalls[N].Valid and
              (Trim(Reply.ToolCalls[N].ArgumentsText) <> '') then
              PutStr(Func, 'arguments', Reply.ToolCalls[N].ArgumentsText)
            else
              PutStr(Func, 'arguments', '{}');
            Put(Call, 'function', Func);
            { the id may be one that Run made up; the result has to name the
              same one }
            PutStr(Call, 'id', Reply.ToolCalls[N].Id);
            PutStr(Call, 'type', 'function');
            Append(Calls, Call);
            Inc(N);
          end;
          Put(V, 'tool_calls', Calls);
        end;
        Item(V);
      end;
  end;
end;

function TLLMChat.Body: TJsonValue;
const
  ListNames: array[TLLMProtocol] of string = ('messages', 'input',
    'messages');
var
  V, List, Tool, Func: TJsonValue;
  I: Integer;
  Limit: Integer;
begin
  Result := NewObject;
  PutStr(Result, 'model', FClient.Model);

  Limit := FClient.MaxTokens;
  { the field is required there. The limit is lower without a stream, because
    a long answer without a sign of life runs into timeouts }
  if (Limit <= 0) and (FClient.Protocol = lpAnthropic) then
    if FClient.Stream then
      Limit := 64000
    else
      Limit := 16000;
  if Limit > 0 then
    case FClient.Protocol of
      lpAnthropic: Put(Result, 'max_tokens', Json.JsonInt(Limit));
      lpOpenAI: Put(Result, 'max_output_tokens', Json.JsonInt(Limit));
      lpChat:
        { OpenAI has a new name for it, the others the old one }
        if Pos('api.openai.com', FClient.BaseUrl) > 0 then
          Put(Result, 'max_completion_tokens', Json.JsonInt(Limit))
        else
          Put(Result, 'max_tokens', Json.JsonInt(Limit));
    end;

  { the third protocol has it as the first message of the list, further down }
  if System <> '' then
    case FClient.Protocol of
      lpAnthropic: PutStr(Result, 'system', System);
      lpOpenAI: PutStr(Result, 'instructions', System);
    end;

  if (FTools <> nil) or (FRawTools <> nil) then
  begin
    List := NewArray;
    for I := 0 to High(FTools) do
    begin
      Tool := NewObject;
      { the same tool in three forms: flat with input_schema, flat with
        parameters, or inside of function }
      if FClient.Protocol = lpAnthropic then
      begin
        PutStr(Tool, 'name', FTools[I].Name);
        PutStr(Tool, 'description', FTools[I].Description);
        Put(Tool, 'input_schema', FTools[I].Schema);
        if FTools[I].Strict then
          Put(Tool, 'strict', Json.JsonBool(True));
      end
      else
      begin
        Func := NewObject;
        if FClient.Protocol = lpOpenAI then
          PutStr(Func, 'type', 'function');
        PutStr(Func, 'name', FTools[I].Name);
        PutStr(Func, 'description', FTools[I].Description);
        Put(Func, 'parameters', FTools[I].Schema);
        { Responses is strict unless told otherwise }
        if FTools[I].Strict or (FClient.Protocol = lpOpenAI) then
          Put(Func, 'strict', Json.JsonBool(FTools[I].Strict));
        if FClient.Protocol = lpOpenAI then
          Tool := Func
        else
        begin
          PutStr(Tool, 'type', 'function');
          Put(Tool, 'function', Func);
        end;
      end;
      Append(List, Tool);
    end;
    { tools of the service itself go along unchanged }
    for I := 0 to High(FRawTools) do
      Append(List, FRawTools[I]);
    Put(Result, 'tools', List);
  end;

  List := NewArray;
  if (FClient.Protocol = lpChat) and (System <> '') then
  begin
    V := NewObject;
    PutStr(V, 'role', 'system');
    PutStr(V, 'content', System);
    Append(List, V);
  end;
  for I := 0 to High(FItems) do
    Append(List, FItems[I]);
  Put(Result, ListNames[FClient.Protocol], List);

  V := NewObject;
  case FClient.Protocol of
    lpAnthropic:
      { how much to think, and whether to show it }
      begin
        if FClient.ShowThinking then
        begin
          PutStr(V, 'type', 'adaptive');
          PutStr(V, 'display', 'summarized');
          Put(Result, 'thinking', V);
        end;
        if FClient.Effort <> '' then
        begin
          V := NewObject;
          PutStr(V, 'effort', FClient.Effort);
          Put(Result, 'output_config', V);
        end;
      end;
    lpOpenAI:
      begin
        { nothing is stored at OpenAI; the reasoning goes back and forth in
          encrypted form instead }
        Put(Result, 'store', Json.JsonBool(False));
        List := NewArray;
        Append(List, Json.JsonString('reasoning.encrypted_content'));
        Put(Result, 'include', List);
        if FClient.Effort <> '' then
          PutStr(V, 'effort', FClient.Effort);
        if FClient.ShowThinking then
          PutStr(V, 'summary', 'auto');
        if V.Keys <> nil then
          Put(Result, 'reasoning', V);
      end;
    lpChat:
      begin
        if FClient.Effort <> '' then
          PutStr(Result, 'reasoning_effort', FClient.Effort);
        { without this a stream says nothing about the tokens }
        if FClient.Stream then
        begin
          Put(V, 'include_usage', Json.JsonBool(True));
          Put(Result, 'stream_options', V);
        end;
      end;
  end;
  if FClient.Stream then
    Put(Result, 'stream', Json.JsonBool(True));

  { last, so that the options of the caller win over everything above }
  for I := 0 to High(FClient.FOptions.Keys) do
    if FClient.FOptions.Values[I].Kind = jkNull then
      Drop(Result, FClient.FOptions.Keys[I])
    else
      Put(Result, FClient.FOptions.Keys[I], FClient.FOptions.Values[I]);
end;

{ ---- asking ---- }

procedure TLLMChat.CheckAnswered;
begin
  if FOpen <> nil then
    raise ELLMError.Create('the call of ' + FOpen[0].Name +
      ' still waits for its result');
end;

function TLLMChat.Run(const State: TState): TLLMReply;
var
  Round, I, N: Integer;
  ByHand: Boolean;
begin
  { one request in each round: the model asks for tools, gets the results, and
    goes on }
  for Round := 1 to MaxRounds do
  begin
    CheckCancelled;
    FDelivered := False;
    Result := Default(TLLMReply);
    Result.Stop := lsOther;
    { with a stream the text reaches the program during this call }
    Result.Raw := FClient.Send(Body, Self);
    if Result.Raw.Kind <> jkObject then
      raise ELLMError.Create('the answer is not a JSON object');
    case FClient.Protocol of
      lpAnthropic: ReadAnthropic(Result);
      lpOpenAI: ReadOpenAI(Result);
      lpChat: ReadChat(Result);
    end;
    Result.Id := Str(Result.Raw, 'id');
    Result.Model := Str(Result.Raw, 'model');
    Inc(FUsage.InputTokens, Result.Usage.InputTokens);
    Inc(FUsage.OutputTokens, Result.Usage.OutputTokens);
    Inc(FUsage.CachedTokens, Result.Usage.CachedTokens);
    { a server without ids still needs to tell the calls apart }
    for I := 0 to High(Result.ToolCalls) do
      if Result.ToolCalls[I].Id = '' then
        Result.ToolCalls[I].Id := Format('call_%d_%d', [Length(FItems), I]);
    { without a call there is nothing to run, and asking again would change
      nothing }
    if (Result.Stop = lsToolUse) and (Result.ToolCalls = nil) then
      Result.Stop := lsEnd;

    { only a whole exchange is kept: a refusal, or a call that was cut off,
      would spoil the requests after it }
    case Result.Stop of
      lsEnd, lsLength, lsOther:
        Result.Kept := (Result.ToolCalls = nil) and
          ((Result.Text <> '') or (Result.Stop = lsEnd));
      lsToolUse, lsPause: Result.Kept := True;
    else
      Result.Kept := False;
    end;
    { a stream passed it on already }
    if not FDelivered then
    begin
      Thinking(Result.Thinking);
      Text(Result.Text);
      Text(Result.Refusal);
    end;
    if not Result.Kept then
    begin
      { back to the state before the question }
      Restore(State);
      Exit;
    end;
    KeepReply(Result);
    { the service wants to go on with its own tools: send everything again }
    if Result.Stop = lsPause then
      Continue;
    if Result.Stop <> lsToolUse then
      Exit;

    FOpen := Copy(Result.ToolCalls);
    { one tool without a handler is enough: then the program gets all the
      calls, so that they run in one place }
    ByHand := False;
    for I := 0 to High(Result.ToolCalls) do
    begin
      N := FindTool(Result.ToolCalls[I].Name);
      if (N >= 0) and not Assigned(FTools[N].Func) and
        not Assigned(FTools[N].Method) then
        ByHand := True;
    end;
    if ByHand then
      Exit;
    for I := 0 to High(Result.ToolCalls) do
    begin
      CheckCancelled;
      RunTool(Result.ToolCalls[I]);
    end;
    { the results become messages, and the next round sends them }
    Flush('', False);
  end;
  raise ELLMError.CreateFmt('no answer after %d requests (MaxRounds)',
    [MaxRounds]);
end;

function TLLMChat.Ask(const Question: string; TextProc: TLLMTextProc):
  TLLMReply;
var
  State: TState;
begin
  { a question between a call and its result is refused by every service }
  CheckAnswered;
  Save(State);
  FCancelled := False;
  FTextProc := TextProc;
  try
    try
      { results that still wait go along with the question }
      Flush(Question, True);
      Result := Run(State);
    except
      { after an error the conversation is as if the question had never been
        asked, so it can be asked again }
      Restore(State);
      raise;
    end;
  finally
    { the procedure was for this question only }
    FTextProc := nil;
  end;
end;

function TLLMChat.Ask(const Question: string): TLLMReply;
begin
  Result := Ask(Question, nil);
end;

function TLLMChat.Resume(TextProc: TLLMTextProc): TLLMReply;
var
  State: TState;
begin
  CheckAnswered;
  Save(State);
  FCancelled := False;
  FTextProc := TextProc;
  try
    try
      { the results that were given by hand }
      Flush('', False);
      if FItems = nil then
        raise ELLMError.Create('there is nothing to resume');
      Result := Run(State);
    except
      Restore(State);
      raise;
    end;
  finally
    FTextProc := nil;
  end;
end;

function TLLMChat.Resume: TLLMReply;
begin
  Result := Resume(nil);
end;

procedure TLLMChat.AddRaw(const Message: TJsonValue);
begin
  CheckAnswered;
  { results come before the message, in the order in which things happened }
  Flush('', False);
  Item(Message);
end;

{ ---- services ---- }

function NewAnthropic(const Model: string; const ApiKey: string): TLLMClient;
begin
  Result := TLLMClient.Create(lpAnthropic, AnthropicUrl, Model, ApiKey);
  { the environment only counts when the program gives no key }
  if ApiKey = '' then
    Result.ApiKey := GetEnvironmentVariable('ANTHROPIC_API_KEY');
end;

function NewOpenAI(const Model: string; const ApiKey: string): TLLMClient;
begin
  Result := TLLMClient.Create(lpOpenAI, OpenAIUrl, Model, ApiKey);
  if ApiKey = '' then
    Result.ApiKey := GetEnvironmentVariable('OPENAI_API_KEY');
end;

function NewOllama(const Model: string; const BaseUrl: string): TLLMClient;
begin
  { no key: the server runs on the user's own machine }
  Result := TLLMClient.Create(lpChat, BaseUrl, Model);
end;

function NewCompatible(const BaseUrl, Model: string; const ApiKey: string):
  TLLMClient;
begin
  Result := TLLMClient.Create(lpChat, BaseUrl, Model, ApiKey);
end;

end.
