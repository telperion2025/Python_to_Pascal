program llm_demo;

{ LLMClient demo: a chat with a language model that calls a tool of this
  program, with the answer shown as it comes.

  Without arguments the model is a stand-in, a small server inside this
  program with fixed answers, so that the demo runs anywhere and always
  prints the same. To talk to a real one:

      llm_demo ollama qwen3             a model on this computer
      llm_demo claude claude-opus-5-6   needs ANTHROPIC_API_KEY
      llm_demo openai MODEL             needs OPENAI_API_KEY }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  SysUtils, Json, LLMClient, WebServerX;

{ ---- the tool ---- }

{ what the model may call: the arguments come as JSON, the result goes back as
  text }
function StockOf(const Args: TJsonValue): string;
var
  Item: string;
begin
  Item := LLMClient.ArgStr(Args, 'item');
  WriteLn('  [the model asks for the stock of ', Item, ']');
  case LowerCase(Item) of
    'apples': Result := '12';
    'pears': Result := '0';
  else
    { this goes to the model as an error }
    raise Exception.Create('we do not sell ' + Item);
  end;
end;

{ called for each piece of the answer as soon as it has come }
procedure ShowPiece(const Piece: string);
begin
  Write(Piece);
  Flush(Output);
end;

{ ---- the stand-in ---- }

{ one event of the stream, in the form that OpenAI uses }
function Chunk(const Delta, Finish: string): string;
begin
  Result := 'data: {"id":"demo","model":"stand-in","choices":[{"index":0,' +
    '"delta":{' + Delta + '},"finish_reason":' + Finish + '}]}'#10#10;
end;

{ looks at the last message only: a question is answered with two calls of the
  tool, the result of a tool with a sentence }
function StandIn(Req: TWebRequest): TWebResponse;
var
  Messages, Last: TJsonValue;
  Text: string;
begin
  Messages := Json.JsonGet(Json.JsonParse(Req.BodyText), 'messages');
  Last := Messages.Items[High(Messages.Items)];
  if Json.JsonGet(Last, 'role').StringValue = 'tool' then
    Text := Chunk('"content":"There are 12 apples, "', 'null') +
      Chunk('"content":"but the pears are sold out."', 'null') +
      Chunk('', '"stop"')
  else
    Text := Chunk('"content":"Let me look.\n","tool_calls":[' +
      '{"index":0,"id":"call_1","type":"function","function":' +
      '{"name":"stock_of","arguments":"{\"item\": \"apples\"}"}},' +
      '{"index":1,"id":"call_2","type":"function","function":' +
      '{"name":"stock_of","arguments":"{\"item\": \"pears\"}"}}]', 'null') +
      Chunk('', '"tool_calls"');
  { an event of its own marks the end }
  Result := WebServerX.TextResponse(Text + 'data: [DONE]'#10#10);
  Result.ContentType := 'text/event-stream';
end;

{ ---- the chat ---- }

var
  Server: TWebServer;
  Client: TLLMClient;
  Chat: TLLMChat;
  Reply: TLLMReply;
  Schema: TJsonValue;
begin
  Server := nil;
  { the first argument chooses where the model is; everything after that is
    the same }
  case ParamStr(1) of
    'ollama': Client := LLMClient.NewOllama(ParamStr(2));
    'claude': Client := LLMClient.NewAnthropic(ParamStr(2));
    'openai': Client := LLMClient.NewOpenAI(ParamStr(2));
  else
    Server := TWebServer.Create('127.0.0.1');
    Server.Post('/v1/chat/completions', @StandIn);
    { a free port on this computer }
    Server.Start(0);
    Client := LLMClient.NewCompatible(Server.BaseUrl + '/v1', 'stand-in');
  end;
  Chat := TLLMChat.Create(Client);
  try
    try
      Chat.System := 'You work in a fruit shop. Answer in one sentence.';
      { the description of the tool that the model gets to read }
      Schema := LLMClient.ToolSchema;
      LLMClient.AddParam(Schema, 'item', 'string', 'What to look for');
      Chat.AddTool('stock_of', 'How many of an item are in the shop', Schema,
        @StockOf);

      WriteLn('> Do you have apples and pears?');
      { Ask goes on by itself until the model has an answer: it runs the tools
        the model wants and sends their results }
      Reply := Chat.Ask('Do you have apples and pears?', @ShowPiece);
      WriteLn;
      { for example when the longest answer allowed was reached }
      if Reply.Stop <> lsEnd then
        WriteLn('stopped: ', Reply.StopReason);
      WriteLn(Length(Chat.Messages.Items), ' messages in the conversation');
    except
      on E: ELLMError do
      begin
        WriteLn(StdErr, E.Message);
        ExitCode := 1;
      end;
    end;
  { the chat uses the client, so it goes first }
  finally
    Chat.Free;
    Client.Free;
    Server.Free;
  end;
end.
