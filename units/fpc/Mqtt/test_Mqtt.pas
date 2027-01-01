program test_Mqtt;

{ Console test runner for MqttTypes and Mqtt. Packets, texts and whole
  sessions are compared with paho-mqtt 2.2 (src/mqtt_goldens.py); then
  clients talk to a small broker of this program on the loopback, over TCP,
  TLS, WebSockets and a Unix socket.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Ssl, Threading, Logging,
  Dns, WsCommon, WsProtocol, MqttTypes, Mqtt;

{$I mqtt_goldens.inc}
type
  TCertFile = record
    Name, Text: string;
  end;

{$I ../Ssl/ssl_certs.inc}

type
  { writes down what a client does }
  TWatcher = class
  private
    FLock: TThrLock;
    FText: string;
    FFinals: Integer;
  public
    { adds the lines of the log }
    WithLog: Boolean;
    { raises an error in OnMessage }
    Angry: Boolean;
    Connects, ConnectFails, Published, Messages, Disconnects: Integer;
    LastReason, Topic: string;
    LastPayload: RawByteString;
    constructor Create;
    destructor Destroy; override;
    procedure Watch(Client: TMqttClient);
    procedure Line(const S: string);
    { what was written since the last time }
    function Take: string;
    function Peek: string;
    procedure Connected(Client: TMqttClient; SessionPresent: Boolean;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure ConnectFailed(Client: TMqttClient);
    procedure Disconnected(Client: TMqttClient; FromServer: Boolean;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure DidPublish(Client: TMqttClient; Mid: Integer;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure Subscribed(Client: TMqttClient; Mid: Integer;
      const Reasons: TMqttReasons; Props: TMqttProperties);
    procedure Unsubscribed(Client: TMqttClient; Mid: Integer;
      const Reasons: TMqttReasons; Props: TMqttProperties);
    procedure Write(const Name: string; Message: TMqttMessage);
    procedure Arrived(Client: TMqttClient; Message: TMqttMessage);
    procedure Home(Client: TMqttClient; Message: TMqttMessage);
    procedure Logged(Client: TMqttClient; Level: Integer;
      const Text: string);
    procedure SocketOpen(Client: TMqttClient; Handle: Integer);
    procedure SocketClose(Client: TMqttClient; Handle: Integer);
    procedure RegisterWrite(Client: TMqttClient; Handle: Integer);
    procedure UnregisterWrite(Client: TMqttClient; Handle: Integer);
    procedure PreConnect(Client: TMqttClient);
    { ends after the message 'end' }
    procedure UntilEnd(Client: TMqttClient; Message: TMqttMessage);
  end;

  TBroker = class;

  { a client as the broker sees it }
  TGuest = class
  private
    FBroker: TBroker;
    FSocket: TPySocket;
    FWs: TWsServerProtocol;
    FThread: TThrThread;
    FLock: TThrRLock;
    FReceived: RawByteString;
    FMid: Integer;
    FFilters: TStringArray;
    FLevels: array of Integer;
    procedure Fill;
    function Get(Count: SizeInt): RawByteString;
    procedure Put(Head: Byte; const Body: RawByteString);
    procedure Run;
    procedure Serve;
    procedure DoConnect(const Body: RawByteString);
    procedure DoSubscribe(const Body: RawByteString);
    procedure DoUnsubscribe(const Body: RawByteString);
    procedure DoPublish(Head: Byte; const Body: RawByteString);
    procedure Deliver(Message: TMqttMessage; Retained: Boolean);
  public
    ClientId: string;
    Version: Integer;
    constructor Create(ABroker: TBroker; ASocket: TPySocket);
    destructor Destroy; override;
  end;

  TBroker = class
  private
    FListener: TPySocket;
    FThread: TThrThread;
    FStop: Boolean;
    FLock: TThrRLock;
    FKept: array of TMqttMessage;
    procedure Run;
  public
    Guests: array of TGuest;
    Port: Integer;
    Context: TSSLContext;
    WebSockets: Boolean;
    { answers no ping }
    Mute: Boolean;
    { refuses versions above this one }
    MaxVersion: Integer;
    Password: string;
    { PUBREC has this reason with MQTT 5 }
    PubrecCode: Byte;
    Pings, Logins, Pongs: Integer;
    LastWill: string;
    constructor Create(const APath: string = '');
    destructor Destroy; override;
    { ends all connections }
    procedure Kick;
    procedure Route(Message: TMqttMessage);
  end;

  { raises its error in the events that it is for }
  TRowText = TStringArray;

{ ---- helpers ---- }

function FromHex(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function ToHex(const S: RawByteString): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(HexStr(Ord(C), 2));
end;

{ the parts between Mark; an empty text has none }
function Parts(const S: string; Mark: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  N := 0;
  SetLength(Result, S.CountChar(Mark) + 1);
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Mark) then
    begin
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function IntBool(Value: Boolean): string;
begin
  Result := IntToStr(Ord(Value));
end;

function ReasonNames(const Reasons: TMqttReasons): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Reasons) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Reasons[I].Name;
  end;
end;

function PropsText(Props: TMqttProperties): string;
begin
  if Props = nil then
    Result := 'None'
  else
    Result := Props.Text;
end;

{ sets a property from its text in a row: 2=60 or 3=<hex> }
procedure SetProp(Props: TMqttProperties; const Line: string);
var
  Id, Mark: Integer;
  Value: string;
  Pair: TStringArray;
begin
  Mark := Pos('=', Line);
  Id := StrToInt(Copy(Line, 1, Mark - 1));
  Value := Copy(Line, Mark + 1, MaxInt);
  case Id of
    PROP_PAYLOAD_FORMAT_INDICATOR:
      Props.PayloadFormatIndicator := StrToInt64(Value);
    PROP_MESSAGE_EXPIRY_INTERVAL:
      Props.MessageExpiryInterval := StrToInt64(Value);
    PROP_CONTENT_TYPE: Props.ContentType := FromHex(Value);
    PROP_RESPONSE_TOPIC: Props.ResponseTopic := FromHex(Value);
    PROP_CORRELATION_DATA: Props.CorrelationData := FromHex(Value);
    PROP_SUBSCRIPTION_IDENTIFIER:
      Props.AddSubscriptionIdentifier(StrToInt64(Value));
    PROP_SESSION_EXPIRY_INTERVAL:
      Props.SessionExpiryInterval := StrToInt64(Value);
    PROP_ASSIGNED_CLIENT_IDENTIFIER:
      Props.AssignedClientIdentifier := FromHex(Value);
    PROP_SERVER_KEEP_ALIVE: Props.ServerKeepAlive := StrToInt64(Value);
    PROP_AUTHENTICATION_METHOD:
      Props.AuthenticationMethod := FromHex(Value);
    PROP_AUTHENTICATION_DATA: Props.AuthenticationData := FromHex(Value);
    PROP_REQUEST_PROBLEM_INFORMATION:
      Props.RequestProblemInformation := StrToInt64(Value);
    PROP_WILL_DELAY_INTERVAL:
      Props.WillDelayInterval := StrToInt64(Value);
    PROP_REQUEST_RESPONSE_INFORMATION:
      Props.RequestResponseInformation := StrToInt64(Value);
    PROP_RESPONSE_INFORMATION: Props.ResponseInformation := FromHex(Value);
    PROP_SERVER_REFERENCE: Props.ServerReference := FromHex(Value);
    PROP_REASON_STRING: Props.ReasonString := FromHex(Value);
    PROP_RECEIVE_MAXIMUM: Props.ReceiveMaximum := StrToInt64(Value);
    PROP_TOPIC_ALIAS_MAXIMUM: Props.TopicAliasMaximum := StrToInt64(Value);
    PROP_TOPIC_ALIAS: Props.TopicAlias := StrToInt64(Value);
    PROP_MAXIMUM_QOS: Props.MaximumQoS := StrToInt64(Value);
    PROP_RETAIN_AVAILABLE: Props.RetainAvailable := StrToInt64(Value);
    PROP_USER_PROPERTY:
      begin
        Pair := Parts(Value, ',');
        Props.AddUserProperty(FromHex(Pair[0]), FromHex(Pair[1]));
      end;
    PROP_MAXIMUM_PACKET_SIZE: Props.MaximumPacketSize := StrToInt64(Value);
    PROP_WILDCARD_SUBSCRIPTION_AVAILABLE:
      Props.WildcardSubscriptionAvailable := StrToInt64(Value);
    PROP_SUBSCRIPTION_IDENTIFIER_AVAILABLE:
      Props.SubscriptionIdentifierAvailable := StrToInt64(Value);
    PROP_SHARED_SUBSCRIPTION_AVAILABLE:
      Props.SharedSubscriptionAvailable := StrToInt64(Value);
  else
    raise Exception.Create('property ' + Line);
  end;
end;

function MakeProps(PacketType: Byte; const Spec: string; Mark: Char):
  TMqttProperties;
var
  Line: string;
begin
  Result := TMqttProperties.Create(PacketType);
  for Line in Parts(Spec, Mark) do
    SetProp(Result, Line);
end;

{ waits for a number that another thread changes }
function Reaches(var Value: Integer; Wanted: Integer): Boolean;
var
  Turns: Integer;
begin
  Turns := 0;
  while (Value < Wanted) and (Turns < 1000) do
  begin
    Sleep(10);
    Inc(Turns);
  end;
  Result := Value >= Wanted;
end;

procedure Raised(E, Wanted: ExceptClass; const What: string);
begin
  TestKit.Check((E <> nil) and E.InheritsFrom(Wanted), What);
end;

{ ---- TWatcher ---- }

constructor TWatcher.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
end;

destructor TWatcher.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TWatcher.Watch(Client: TMqttClient);
begin
  Client.OnConnect := @Connected;
  Client.OnConnectFail := @ConnectFailed;
  Client.OnDisconnect := @Disconnected;
  Client.OnPublish := @DidPublish;
  Client.OnSubscribe := @Subscribed;
  Client.OnUnsubscribe := @Unsubscribed;
  Client.OnMessage := @Arrived;
  Client.OnLog := @Logged;
end;

procedure TWatcher.Line(const S: string);
begin
  FLock.Acquire;
  if FText <> '' then
    FText := FText + #10;
  FText := FText + S;
  FLock.Release;
end;

function TWatcher.Take: string;
begin
  FLock.Acquire;
  Result := FText;
  FText := '';
  FLock.Release;
end;

function TWatcher.Peek: string;
begin
  FLock.Acquire;
  Result := FText;
  FLock.Release;
end;

procedure TWatcher.Connected(Client: TMqttClient; SessionPresent: Boolean;
  const Reason: TMqttReason; Props: TMqttProperties);
begin
  Line('connect ' + IntBool(SessionPresent) + ' ' + Reason.Name + ' '
    + Props.Text);
  LastReason := Reason.Name;
  if not Reason.IsFailure and (Topic <> '') then
    Client.Subscribe(Topic, 2);
  Inc(Connects);
end;

procedure TWatcher.ConnectFailed(Client: TMqttClient);
begin
  Inc(ConnectFails);
end;

procedure TWatcher.Disconnected(Client: TMqttClient; FromServer: Boolean;
  const Reason: TMqttReason; Props: TMqttProperties);
begin
  Line('disconnect ' + IntBool(FromServer) + ' ' + Reason.Name + ' '
    + Props.Text);
  LastReason := Reason.Name;
  Inc(Disconnects);
end;

procedure TWatcher.DidPublish(Client: TMqttClient; Mid: Integer;
  const Reason: TMqttReason; Props: TMqttProperties);
begin
  Line('publish ' + IntToStr(Mid) + ' ' + Reason.Name + ' ' + Props.Text);
  LastReason := Reason.Name;
  Inc(Published);
end;

procedure TWatcher.Subscribed(Client: TMqttClient; Mid: Integer;
  const Reasons: TMqttReasons; Props: TMqttProperties);
begin
  Line('subscribe ' + IntToStr(Mid) + ' ' + ReasonNames(Reasons) + ' '
    + Props.Text);
  Inc(FFinals);
end;

procedure TWatcher.Unsubscribed(Client: TMqttClient; Mid: Integer;
  const Reasons: TMqttReasons; Props: TMqttProperties);
begin
  Line('unsubscribe ' + IntToStr(Mid) + ' ' + ReasonNames(Reasons) + ' '
    + Props.Text);
  Inc(FFinals);
end;

procedure TWatcher.Write(const Name: string; Message: TMqttMessage);
begin
  LastPayload := Message.Payload;
  if Length(Message.Payload) > 1000 then
    Line(Name + ' long')
  else
    Line(Format('%s %s %s %d %d %d %d %s', [Name, Message.Topic,
      ToHex(Message.Payload), Message.QoS, Ord(Message.Retain),
      Ord(Message.Dup), Message.Mid, PropsText(Message.Properties)]));
  Inc(Messages);
end;

procedure TWatcher.Arrived(Client: TMqttClient; Message: TMqttMessage);
begin
  Write('message', Message);
  if Angry then
    raise Exception.Create('no more');
end;

procedure TWatcher.Home(Client: TMqttClient; Message: TMqttMessage);
begin
  Write('home', Message);
end;

procedure TWatcher.UntilEnd(Client: TMqttClient; Message: TMqttMessage);
begin
  Write('message', Message);
  if Message.Payload = 'end' then
    Client.Disconnect;
end;

procedure TWatcher.Logged(Client: TMqttClient; Level: Integer;
  const Text: string);
begin
  if WithLog then
    Line('log ' + IntToStr(Level) + ' ' + Text);
end;

procedure TWatcher.SocketOpen(Client: TMqttClient; Handle: Integer);
begin
  TestKit.CheckInt(Handle, Client.SocketHandle, 'handle of open');
  Line('open');
end;

procedure TWatcher.SocketClose(Client: TMqttClient; Handle: Integer);
begin
  Line('close');
end;

procedure TWatcher.RegisterWrite(Client: TMqttClient; Handle: Integer);
begin
  Line('register');
end;

procedure TWatcher.UnregisterWrite(Client: TMqttClient; Handle: Integer);
begin
  Line('unregister');
end;

procedure TWatcher.PreConnect(Client: TMqttClient);
begin
  Line('pre');
end;

{ ---- the broker ---- }

constructor TGuest.Create(ABroker: TBroker; ASocket: TPySocket);
begin
  inherited Create;
  FBroker := ABroker;
  FSocket := ASocket;
  FLock := TThrRLock.Create;
  Version := MQTT_V311;
  if FBroker.WebSockets then
  begin
    FWs := TWsServerProtocol.Create;
    FWs.MaxMessageSize := -1;
    FWs.AvailableSubprotocols := ['mqtt'];
  end;
  FThread := TThrThread.CreateTarget(@Run, 'guest', tdTrue);
end;

destructor TGuest.Destroy;
begin
  FThread.Join;
  FThread.Free;
  FWs.Free;
  FSocket.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TGuest.Run;
var
  Safe: TPySocket;
begin
  try
    FSocket.SetTimeout(30);
    if FBroker.Context <> nil then
    begin
      Safe := FBroker.Context.WrapSocket(FSocket, True);
      FSocket.Free;
      FSocket := Safe;
    end;
    Serve;
  except
    { the client has gone, or the broker ends }
  end;
  try
    FSocket.Shutdown(SHUT_RDWR);
  except
  end;
end;

{ reads more, through the WebSocket if there is one }
procedure TGuest.Fill;
var
  Data, Part: RawByteString;
  Event: TWsEvent;
begin
  Data := FSocket.RecvStr(65536);
  if Data = '' then
    raise Exception.Create('end');
  if FWs = nil then
  begin
    FReceived := FReceived + Data;
    Exit;
  end;
  FLock.Acquire;
  try
    FWs.ReceiveData(Data);
    for Event in FWs.EventsReceived do
      if Event.Kind = ekRequest then
        FWs.SendResponse(FWs.Accept(Event.Request))
      else if Event.Frame.Opcode = OP_PONG then
        Inc(FBroker.Pongs)
      else
        FReceived := FReceived + Event.Frame.Data;
    for Part in FWs.DataToSend do
      FSocket.SendAllStr(Part);
  finally
    FLock.Release;
  end;
end;

function TGuest.Get(Count: SizeInt): RawByteString;
begin
  while Length(FReceived) < Count do
    Fill;
  Result := Copy(FReceived, 1, Count);
  Delete(FReceived, 1, Count);
end;

procedure TGuest.Put(Head: Byte; const Body: RawByteString);
var
  Data, Part: RawByteString;
begin
  Data := Chr(Head) + MqttTypes.PackLength(Length(Body)) + Body;
  FLock.Acquire;
  try
    if FWs = nil then
      FSocket.SendAllStr(Data)
    else
    begin
      { in two frames, as a server may do }
      FWs.SendBinary(Copy(Data, 1, 1), False);
      FWs.SendContinuation(Copy(Data, 2, MaxInt), True);
      for Part in FWs.DataToSend do
        FSocket.SendAllStr(Part);
    end;
  finally
    FLock.Release;
  end;
end;

procedure TGuest.Serve;
var
  Head, Digit: Byte;
  Length_: RawByteString;
  Body: RawByteString;
  At: SizeInt;
begin
  repeat
    Head := Ord(Get(1)[1]);
    Length_ := '';
    repeat
      Digit := Ord(Get(1)[1]);
      Length_ := Length_ + Chr(Digit);
    until Digit < 128;
    At := 1;
    Body := Get(MqttTypes.UnpackLength(Length_, At));
    case Head shr 4 of
      PT_CONNECT: DoConnect(Body);
      PT_SUBSCRIBE: DoSubscribe(Body);
      PT_UNSUBSCRIBE: DoUnsubscribe(Body);
      PT_PUBLISH: DoPublish(Head, Body);
      PT_PUBREC: Put($62, Copy(Body, 1, 2));
      PT_PUBREL: Put($70, Copy(Body, 1, 2));
      PT_PINGREQ:
        begin
          Inc(FBroker.Pings);
          if not FBroker.Mute then
            Put($D0, '');
        end;
      PT_DISCONNECT: Exit;
    end;
  until False;
end;

{ a text at At, which moves on }
function TakeText(const Body: RawByteString; var At: SizeInt): RawByteString;
var
  Count: Integer;
begin
  Count := Ord(Body[At]) * 256 + Ord(Body[At + 1]);
  Result := Copy(Body, At + 2, Count);
  Inc(At, Count + 2);
end;

procedure SkipProps(const Body: RawByteString; var At: SizeInt;
  Version: Integer);
var
  Count: Integer;
begin
  if Version <> MQTT_V5 then
    Exit;
  Count := MqttTypes.UnpackLength(Body, At);
  Inc(At, Count);
end;

procedure TGuest.DoConnect(const Body: RawByteString);
var
  At: SizeInt;
  Flags, Code: Byte;
  Secret: string;
begin
  At := 1;
  TakeText(Body, At);
  Version := Ord(Body[At]);
  Flags := Ord(Body[At + 1]);
  Inc(At, 4);
  SkipProps(Body, At, Version);
  ClientId := TakeText(Body, At);
  if Flags and 4 <> 0 then
  begin
    SkipProps(Body, At, Version);
    FBroker.LastWill := TakeText(Body, At) + '=';
    FBroker.LastWill := FBroker.LastWill + TakeText(Body, At);
  end;
  Secret := '';
  if Flags and $80 <> 0 then
    TakeText(Body, At);
  if Flags and $40 <> 0 then
    Secret := TakeText(Body, At);
  Code := 0;
  if Secret <> FBroker.Password then
    Code := 4;
  if Version > FBroker.MaxVersion then
    Code := 1;
  if (Code = 4) and (Version = MQTT_V5) then
    Code := 134;
  if (Version = MQTT_V5) and (Code <> 1) then
    Put($20, #0 + Chr(Code) + #0)
  else
    Put($20, #0 + Chr(Code));
  if Code <> 0 then
    raise Exception.Create('refused');
  Inc(FBroker.Logins);
end;

procedure TGuest.DoSubscribe(const Body: RawByteString);
var
  At: SizeInt;
  I, First: Integer;
  Answer: RawByteString;
begin
  At := 3;
  SkipProps(Body, At, Version);
  Answer := Copy(Body, 1, 2);
  if Version = MQTT_V5 then
    Answer := Answer + #0;
  FLock.Acquire;
  First := Length(FFilters);
  while At <= Length(Body) do
  begin
    Insert(string(TakeText(Body, At)), FFilters, Length(FFilters));
    Insert(Ord(Body[At]) and 3, FLevels, Length(FLevels));
    Answer := Answer + Chr(Ord(Body[At]) and 3);
    Inc(At);
  end;
  FLock.Release;
  Put($90, Answer);
  FBroker.FLock.Acquire;
  try
    for I := 0 to High(FBroker.FKept) do
      for At := First to High(FFilters) do
        if MqttTypes.TopicMatchesSub(FFilters[At], FBroker.FKept[I].Topic)
        then
          Deliver(FBroker.FKept[I], True);
  finally
    FBroker.FLock.Release;
  end;
end;

procedure TGuest.DoUnsubscribe(const Body: RawByteString);
var
  At: SizeInt;
  I: Integer;
  Topic: string;
  Answer: RawByteString;
begin
  At := 3;
  SkipProps(Body, At, Version);
  Answer := Copy(Body, 1, 2);
  if Version = MQTT_V5 then
    Answer := Answer + #0;
  FLock.Acquire;
  while At <= Length(Body) do
  begin
    Topic := TakeText(Body, At);
    for I := High(FFilters) downto 0 do
      if FFilters[I] = Topic then
      begin
        Delete(FFilters, I, 1);
        Delete(FLevels, I, 1);
      end;
    if Version = MQTT_V5 then
      Answer := Answer + #0;
  end;
  FLock.Release;
  { goes out with the answer }
  if FWs <> nil then
    FWs.SendPing('hello');
  Put($B0, Answer);
end;

procedure TGuest.DoPublish(Head: Byte; const Body: RawByteString);
var
  Message: TMqttMessage;
  Mid: RawByteString;
begin
  Message := MqttTypes.DecodePublish(Head, Body, Version);
  try
    Mid := MqttTypes.PackWord(Message.Mid);
    if Message.QoS = 1 then
      Put($40, Mid)
    else if (Message.QoS = 2) and (FBroker.PubrecCode <> 0) then
    begin
      Put($50, Mid + Chr(FBroker.PubrecCode));
      Exit;
    end
    else if Message.QoS = 2 then
      Put($50, Mid);
    FBroker.Route(Message);
  finally
    Message.Free;
  end;
end;

procedure TGuest.Deliver(Message: TMqttMessage; Retained: Boolean);
var
  I, Level: Integer;
  Body: RawByteString;
begin
  Level := -1;
  FLock.Acquire;
  try
    for I := 0 to High(FFilters) do
      if (FLevels[I] > Level)
        and MqttTypes.TopicMatchesSub(FFilters[I], Message.Topic) then
        Level := FLevels[I];
    if Level < 0 then
      Exit;
    if Message.QoS < Level then
      Level := Message.QoS;
    Body := MqttTypes.PackText(Message.Topic);
    if Level > 0 then
    begin
      Inc(FMid);
      Body := Body + MqttTypes.PackWord(FMid);
    end;
    if (Version = MQTT_V5) and (Message.Properties <> nil) then
      Body := Body + Message.Properties.Pack
    else if Version = MQTT_V5 then
      Body := Body + #0;
    try
      Put($30 or (Level shl 1) or Ord(Retained), Body + Message.Payload);
    except
      { this one has gone }
    end;
  finally
    FLock.Release;
  end;
end;

constructor TBroker.Create(const APath: string);
begin
  inherited Create;
  MaxVersion := MQTT_V5;
  FLock := TThrRLock.Create;
  {$IFDEF UNIX}
  if APath <> '' then
  begin
    FListener := TPySocket.Create(AF_UNIX, SOCK_STREAM);
    FListener.Bind(SocketX.UnixAddr(APath));
    FListener.Listen(16);
    Port := 1;
  end
  else
  {$ENDIF}
  begin
    FListener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
    Port := FListener.GetSockName.Port;
  end;
  FListener.SetTimeout(0.05);
  FThread := TThrThread.CreateTarget(@Run, 'broker', tdTrue);
  FThread.Start;
end;

destructor TBroker.Destroy;
var
  I: Integer;
begin
  FStop := True;
  FThread.Join;
  FThread.Free;
  Kick;
  for I := 0 to High(Guests) do
    Guests[I].Free;
  for I := 0 to High(FKept) do
    FKept[I].Free;
  FListener.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TBroker.Run;
var
  Socket: TPySocket;
  Guest: TGuest;
begin
  while not FStop do
  begin
    try
      Socket := FListener.Accept;
    except
      on EPyTimeoutError do
        Continue;
    end;
    Guest := TGuest.Create(Self, Socket);
    FLock.Acquire;
    Insert(Guest, Guests, Length(Guests));
    FLock.Release;
    Guest.FThread.Start;
  end;
end;

procedure TBroker.Kick;
var
  I: Integer;
begin
  FLock.Acquire;
  for I := 0 to High(Guests) do
    try
      Guests[I].FSocket.Shutdown(SHUT_RDWR);
    except
    end;
  FLock.Release;
end;

procedure TBroker.Route(Message: TMqttMessage);
var
  I: Integer;
  Kept: TMqttMessage;
begin
  FLock.Acquire;
  try
    for I := 0 to High(Guests) do
      Guests[I].Deliver(Message, False);
    if not Message.Retain then
      Exit;
    Kept := TMqttMessage.Create;
    Kept.Topic := Message.Topic;
    Kept.Payload := Message.Payload;
    Kept.QoS := Message.QoS;
    Insert(Kept, FKept, Length(FKept));
  finally
    FLock.Release;
  end;
end;

{ ---- the recorded values ---- }

var
  F: TStringArray;    { the fields of a row }

function Field(I: Integer): RawByteString;
begin
  Result := FromHex(Copy(F[I], 2, MaxInt));
end;

function Number(I: Integer): Int64;
begin
  Result := StrToInt64(Field(I));
end;

procedure DoReasons;
var
  Value, Mark: Integer;
  Wanted: TStringArray;
  Line: string;
  Known: array[0..255] of string;
  Reason: TMqttReason;
begin
  TestKit.CheckStr(Field(2), MqttTypes.PacketName(Number(1)), 'packet');
  for Value := 0 to 255 do
    Known[Value] := '';
  Wanted := Parts(Field(3), #10);
  for Line in Wanted do
  begin
    Mark := Pos('=', Line);
    Known[StrToInt(Copy(Line, 1, Mark - 1))] := Copy(Line, Mark + 1,
      MaxInt);
  end;
  for Value := 0 to 255 do
    try
      Reason := MqttTypes.ReasonCode(Number(1), Value);
      TestKit.CheckStr(Known[Value], Reason.Name, 'reason');
      TestKit.CheckBool(Value >= 128, Reason.IsFailure, 'failure');
      TestKit.CheckInt(Value, MqttTypes.ReasonByName(Number(1),
        Reason.Name).Value, 'by name');
      TestKit.CheckStr('ReasonCode(' + Field(2) + ', ''' + Known[Value]
        + ''')', Reason.Repr, 'repr of a reason');
    except
      on EMqttError do
        TestKit.CheckStr(Known[Value], '', 'no reason');
    end;
end;

procedure DoProps;
var
  Props, Other: TMqttProperties;
  At: SizeInt;
begin
  Props := MakeProps(Number(1), Field(2), #10);
  TestKit.CheckStr(ToHex(Field(3)), ToHex(Props.Pack), 'pack');
  TestKit.CheckStr(Field(4), Props.Text, 'text of properties');
  TestKit.CheckBool(Field(2) = '', Props.IsEmpty, 'empty');
  Other := Props.Clone;
  TestKit.CheckStr(Props.Text, Other.Text, 'clone');
  At := 3;
  Other.Unpack('ab' + Field(3) + 'c', At);
  TestKit.CheckStr(Field(4), Other.Text, 'unpack');
  TestKit.CheckInt(3 + Length(Field(3)), At, 'place after properties');
  Props.Free;
  Other.Free;
end;

procedure DoUnpack;
var
  Props: TMqttProperties;
  At: SizeInt;
  Got: string;
begin
  Props := TMqttProperties.Create(Number(1));
  At := 1;
  try
    Props.Unpack(Field(2), At);
    Got := IntToStr(At - 1) + ' ' + Props.Text;
  except
    on EMqttError do
      Got := 'error';
  end;
  Props.Free;
  TestKit.CheckStr(Field(3), Got, 'unpack ' + F[2] + ' of ' + Field(1));
end;

procedure DoLimit;
var
  Props: TMqttProperties;
  Refused: Boolean;
begin
  Props := TMqttProperties.Create(Number(1));
  Refused := False;
  try
    SetProp(Props, Field(2) + '=' + Field(3));
  except
    on EMqttError do
      Refused := True;
  end;
  Props.Free;
  TestKit.CheckBool(Field(4) = '1', Refused, 'limit ' + Field(1) + ' '
    + Field(2) + ' ' + Field(3));
end;

function DecodeText(Kind, Version: Integer; Head: Byte;
  const Body: RawByteString): string;
var
  Message: TMqttMessage;
  Props: TMqttProperties;
  Flags, Code: Byte;
  Reason: TMqttReason;
  Reasons: TMqttReasons;
  Mid: Integer;
  HasReason: Boolean;

  { an empty list where there are none }
  function TextOf: string;
  begin
    Result := '[]';
    if Props <> nil then
      Result := Props.Text;
  end;

begin
  Props := nil;
  case Kind of
    PT_PUBLISH:
      begin
        Message := MqttTypes.DecodePublish(Head, Body, Version);
        Result := Format('%d %d %d %d %s %s %s', [Ord(Message.Dup),
          Message.QoS, Ord(Message.Retain), Message.Mid,
          ToHex(Message.Topic), ToHex(Message.Payload),
          PropsText(Message.Properties)]);
        Message.Free;
      end;
    PT_CONNACK:
      begin
        Props := MqttTypes.DecodeConnack(Body, Version, Flags, Code,
          Reason);
        Result := Format('%d %d %s %s', [Flags, Code, Reason.Name,
          PropsText(Props)]);
      end;
    PT_DISCONNECT:
      begin
        Props := MqttTypes.DecodeDisconnect(Body, HasReason, Reason);
        Result := 'None';
        if HasReason then
          Result := Reason.Name;
        Result := Result + ' ' + PropsText(Props);
      end;
    PT_SUBACK, PT_UNSUBACK:
      begin
        if Kind = PT_SUBACK then
          Props := MqttTypes.DecodeSuback(Body, Version, Mid, Reasons)
        else
          Props := MqttTypes.DecodeUnsuback(Body, Version, Mid, Reasons);
        Result := IntToStr(Mid) + ' ' + ReasonNames(Reasons) + ' '
          + TextOf;
      end;
  else
    Props := MqttTypes.DecodeAck(Kind, Body, Version, Mid, Reason);
    Result := IntToStr(Mid) + ' ' + Reason.Name + ' ' + TextOf;
  end;
  Props.Free;
end;

procedure DoDecode;
var
  Got: string;
begin
  try
    Got := DecodeText(Number(1), Number(2), Number(3), Field(4));
  except
    on EMqttMalformed do
      Got := 'error';
  end;
  TestKit.CheckStr(Field(5), Got, 'packet ' + Field(1) + ' of version '
    + Field(2) + ' ' + F[4]);
end;

procedure DoMatch;
var
  Got, Name: string;
begin
  Got := '';
  for Name in Parts(Field(3), #10) do
    Got := Got + IntBool(MqttTypes.TopicMatchesSub(Field(1), Name));
  TestKit.CheckStr(Field(2), Got, 'match of ' + Field(1));
end;

procedure DoFilter;
var
  Client: TMqttClient;
  Good: Boolean;
begin
  Client := TMqttClient.Create;
  Good := True;
  try
    Client.Subscribe(Field(1));
  except
    on EPyValueError do
      Good := False;
  end;
  Client.Free;
  TestKit.CheckBool(Field(2) = '1', Good, 'filter ' + Field(1));
end;

procedure DoOptions;
var
  Options, Back: TMqttSubscribeOptions;
  Got: string;
begin
  try
    Options := MqttTypes.SubscribeOptions(Number(1), Number(2) and 1 > 0,
      Number(2) and 2 > 0, Number(3));
    Got := Chr(Options.Pack);
    TestKit.CheckStr(Field(5), Options.Text, 'text of options');
    Back.Unpack(Options.Pack);
    TestKit.CheckStr(Options.Text, Back.Text, 'unpacked options');
  except
    on EPyValueError do
      Got := 'error';
  end;
  TestKit.CheckStr(Field(4), Got, 'options');
end;

{ ---- the recorded sessions ---- }

var
  Player: TMqttClient;
  Watcher: TWatcher;
  Listener, Peer: TPySocket;
  Infos: array of IMqttMessageInfo;

procedure EndSession;
begin
  FreeAndNil(Player);
  FreeAndNil(Watcher);
  FreeAndNil(Peer);
  Infos := nil;
end;

procedure DoSession;
var
  Settings, Will: TStringArray;
  Props: TMqttProperties;
begin
  EndSession;
  if Listener = nil then
    Listener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Settings := Parts(Field(4), #10);
  Player := TMqttClient.Create(Field(3), Number(1), Field(2) = '1');
  Player.MaxInflightMessages := StrToInt(Settings[0]);
  Player.MaxQueuedMessages := StrToInt(Settings[1]);
  Player.ManualAck := Settings[2] = '1';
  Player.BridgeMode := Settings[3] = '1';
  if Field(6) <> '' then
    Player.UsernamePwSet(Field(5), Field(6))
  else if Field(5) <> '' then
    Player.UsernamePwSet(Field(5));
  Will := Parts(Field(7), #10);
  if Will <> nil then
  begin
    Props := nil;
    if Number(1) = MQTT_V5 then
      Props := MakeProps(PT_WILLMESSAGE, Field(8), #10);
    Player.WillSet(Will[0], Will[1], StrToInt(Will[2]), Will[3] = '1',
      Props);
    Props.Free;
  end;
  Watcher := TWatcher.Create;
  Watcher.WithLog := True;
  Watcher.Watch(Player);
  Player.MessageCallbackAdd('home/#', @Watcher.Home);
end;

procedure DoStep;
var
  A: TStringArray;
  Props: TMqttProperties;
  Info: IMqttMessageInfo;
  Topics: array of TMqttSubscription;
  Names: TStringArray;
  Sent, Data: RawByteString;
  Rc, Mid, I, Turns: Integer;
  Clean: TMqttCleanStart;

  { arguments that miss at the end are empty }
  function Arg(I: Integer): string;
  begin
    Result := '';
    if I <= High(A) then
      Result := A[I];
  end;

begin
  A := Parts(Field(2), #10);
  Props := nil;
  case Field(1) of
    'connect', 'reconnect':
      begin
        Clean := csFirstOnly;
        if Arg(1) = '1' then
          Clean := csAlways
        else if Arg(1) = '0' then
          Clean := csNever;
        if Field(1) = 'reconnect' then
          Player.Reconnect
        else
        begin
          if Player.Version = MQTT_V5 then
            Props := MakeProps(PT_CONNECT, Arg(2), ';');
          Player.Connect('127.0.0.1', Listener.GetSockName.Port,
            StrToInt(Arg(0)), Props, Clean);
        end;
        Peer.Free;
        Peer := Listener.Accept;
      end;
    'feed':
      try
        Peer.SendAllStr(FromHex(Arg(0)));
      except
        on EPyOSError do;
      end;
    'publish':
      begin
        if Arg(4) = '1' then
          Props := MakeProps(PT_PUBLISH, Arg(5), ';');
        Info := Player.Publish(Arg(0), FromHex(Arg(1)), StrToInt(Arg(2)),
          Arg(3) = '1', Props);
        Insert(Info, Infos, Length(Infos));
        Watcher.Line(Format('info %d %d', [Info.Mid, Info.Rc]));
      end;
    'subscribe':
      begin
        if Player.Version = MQTT_V5 then
          Props := MakeProps(PT_SUBSCRIBE, Arg(2), ';');
        Names := Parts(Arg(0), ',');
        Topics := nil;
        SetLength(Topics, Length(Names));
        for I := 0 to High(Names) do
        begin
          Topics[I].Topic := Names[I];
          Topics[I].Options.Unpack(StrToInt(Arg(1)));
        end;
        if Length(Names) = 1 then
          Rc := Player.Subscribe(Names[0], Topics[0].Options, Mid, Props)
        else
          Rc := Player.SubscribeMany(Topics, Mid, Props);
        Watcher.Line(Format('result %d %d', [Rc, Mid]));
      end;
    'unsubscribe':
      begin
        if Player.Version = MQTT_V5 then
          Props := MakeProps(PT_UNSUBSCRIBE, Arg(1), ';');
        Rc := Player.Unsubscribe(Parts(Arg(0), ','), Mid, Props);
        Watcher.Line(Format('result %d %d', [Rc, Mid]));
      end;
    'ack':
      Watcher.Line('result ' + IntToStr(Player.Ack(StrToInt(Arg(0)),
        StrToInt(Arg(1)))));
    'hangup': FreeAndNil(Peer);
    'disconnect':
      begin
        if Arg(1) = '1' then
          Props := MakeProps(PT_DISCONNECT, Arg(2), ';');
        Watcher.Line('result ' + IntToStr(Player.Disconnect(
          StrToInt(Arg(0)), Props)));
      end;
  end;
  Props.Free;
  { goes on until all is there; what comes too much shows with the next
    step }
  Sent := '';
  Turns := 0;
  repeat
    if Player.SocketHandle >= 0 then
      Player.Loop(0);
    if Peer <> nil then
    begin
      Peer.SetTimeout(0);
      try
        repeat
          Data := Peer.RecvStr(65536);
          Sent := Sent + Data;
        until Data = '';
      except
        on EPyOSError do;
      end;
      Peer.SetTimeout(5);
    end;
    Inc(Turns);
    if (Turns > 1) and (Length(Sent) >= Length(Field(3)))
      and (Length(Watcher.Peek) >= Length(Field(4))) then
      Break;
    if Turns > 20 then
      Sleep(5);
  until Turns > 1000;
  TestKit.CheckStr(ToHex(Field(3)), ToHex(Sent), 'sent after ' + Field(1)
    + ' ' + Field(2));
  TestKit.CheckStr(Field(4), Watcher.Take, 'events after ' + Field(1));
end;

procedure DoInfos;
var
  I: Integer;
  Got: string;
  Done: Boolean;
begin
  Got := '';
  for I := 0 to High(Infos) do
  begin
    try
      Done := Infos[I].IsPublished;
    except
      { it was lost with the connection, or never sent }
      on EPyError do
        Done := Infos[I].Rc = MQTT_ERR_CONN_LOST;
    end;
    if I > 0 then
      Got := Got + ' ';
    Got := Got + IntToStr(Infos[I].Mid) + ':' + IntBool(Done);
  end;
  TestKit.CheckStr(Field(1), Got, 'published');
end;

procedure RunGoldens;
var
  I: Integer;
  At: SizeInt;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := Parts(GOLDENS[I], ' ');
    case F[0] of
      'reasons': DoReasons;
      'error':
        begin
          TestKit.CheckStr(Field(2), MqttTypes.ErrorString(Number(1)),
            'error');
          TestKit.CheckInt(Number(3), MqttTypes.DisconnectReason(
            Number(1)).Value, 'reason for an error');
        end;
      'connack':
        begin
          TestKit.CheckStr(Field(2), MqttTypes.ConnackString(Number(1)),
            'connack');
          TestKit.CheckInt(Number(3), MqttTypes.ConnackReason(
            Number(1)).Value, 'reason for a connack');
        end;
      'length':
        begin
          TestKit.CheckStr(Field(2), MqttTypes.PackLength(Number(1)),
            'length');
          At := 1;
          TestKit.CheckInt64(Number(1), MqttTypes.UnpackLength(Field(2),
            At), 'length back');
        end;
      'props': DoProps;
      'unpack': DoUnpack;
      'limit': DoLimit;
      'decode': DoDecode;
      'match': DoMatch;
      'filter': DoFilter;
      'options': DoOptions;
      'session': DoSession;
      'step': DoStep;
      'infos': DoInfos;
    else
      TestKit.Check(False, 'row ' + F[0]);
    end;
  end;
  EndSession;
  FreeAndNil(Listener);
end;

{ ---- by hand ---- }

procedure TestTypes;
var
  Matcher: TMqttMatcher;
  Props: TMqttProperties;
  A, B, C: TObject;
  Error: ExceptClass;
  At: SizeInt;
begin
  A := TObject.Create;
  B := TObject.Create;
  C := TObject.Create;
  Matcher := TMqttMatcher.Create;
  Matcher.Add('a/b', A);
  Matcher.Add('a/+', B);
  Matcher.Add('a/#', C);
  TestKit.CheckInt(3, Length(Matcher.Match('a/b')), 'three filters');
  TestKit.Check(Matcher.Match('a/b')[0] = A, 'the exact one first');
  TestKit.CheckInt(1, Length(Matcher.Match('a')), 'a/# for a');
  TestKit.Check(Matcher.Find('a/+') = B, 'find');
  TestKit.Check(Matcher.Find('a') = nil, 'find a part');
  TestKit.CheckBool(False, Matcher.Remove('a'), 'remove a part');
  TestKit.CheckBool(False, Matcher.Remove('x/y'), 'remove nothing');
  TestKit.CheckBool(True, Matcher.Remove('a/+'), 'remove');
  TestKit.CheckBool(False, Matcher.Remove('a/+'), 'remove again');
  TestKit.CheckInt(2, Length(Matcher.Match('a/b')), 'two filters');
  Matcher.Add('a/b', B);
  TestKit.Check(Matcher.Find('a/b') = B, 'another value');
  Matcher.Free;
  Matcher := TMqttMatcher.Create(True);
  Matcher.Add('x', A);
  Matcher.Add('x/y', B);
  Matcher.Add('x/y', C);
  Matcher.Free;

  Props := TMqttProperties.Create(PT_PUBLISH);
  TestKit.CheckInt64(0, Props.MessageExpiryInterval, 'not there');
  TestKit.CheckBool(False, Props.Has(PROP_MESSAGE_EXPIRY_INTERVAL), 'has');
  Props.MessageExpiryInterval := 0;
  TestKit.CheckBool(True, Props.Has(PROP_MESSAGE_EXPIRY_INTERVAL),
    'has a zero');
  Props.AddUserProperty('k', '1');
  Props.AddUserProperty('k', '2');
  TestKit.CheckStr('1', Props.UserProperty('k'), 'first value');
  TestKit.CheckStr('', Props.UserProperty('x'), 'no value');
  Props.AddSubscriptionIdentifier(7);
  TestKit.CheckInt(7, Props.SubscriptionIdentifiers[0], 'identifier');
  Props.Remove(PROP_USER_PROPERTY);
  TestKit.CheckInt(0, Length(Props.UserProperties), 'removed');
  Props.Clear;
  TestKit.CheckBool(True, Props.IsEmpty, 'cleared');
  Error := nil;
  try
    Props.ContentType := StringOfChar('x', 65536);
    Props.Pack;
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyValueError, 'text too long');
  Error := nil;
  At := 1;
  try
    Props.Unpack(#3#3#0#1#$FF, At);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EMqttMalformed, 'no UTF-8');
  Props.Free;
  TestKit.CheckInt(PROP_MAXIMUM_QOS, MqttTypes.PropertyId('Maximum QoS'),
    'id of a name');
  TestKit.CheckInt(-1, MqttTypes.PropertyId('Nothing'), 'id of no name');
  TestKit.CheckStr('MaximumQoS', MqttTypes.PropertyName(PROP_MAXIMUM_QOS),
    'name of an id');
  Error := nil;
  try
    MqttTypes.PackLength(MQTT_MAX_LENGTH + 1);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyValueError, 'length too great');
end;

type
  TBadUse = (buTopic, buWildcard, buQoS, buTooLong, buQoSOfSub, buNoTopics,
    buUnsubNone, buUnsubEmpty, buWillTopic, buWillQoS, buPort, buHost,
    buKeepalive, buInflight, buQueued, buTimeout, buBind, buClean, buProps,
    buReconnect, buInsecure, buLoop, buCallback, buSession5, buSession,
    buVersion, buCount, buNoMessages, buSubQoS);

procedure Misuse(Client: TMqttClient; Use: TBadUse);
var
  Mid: Integer;
  Nothing: TStringArray;
  Props: TMqttProperties;
begin
  Nothing := nil;
  case Use of
    buTopic: Client.Publish('');
    buWildcard: Client.Publish('a/+');
    buQoS: Client.Publish('a', '', 3);
    buTooLong: Client.Publish(StringOfChar('a', 65536));
    buQoSOfSub: Client.Subscribe('a', 3);
    buNoTopics: Client.SubscribeMany(Nothing);
    buUnsubNone: Client.Unsubscribe([], Mid);
    buUnsubEmpty: Client.Unsubscribe('');
    buWillTopic: Client.WillSet('');
    buWillQoS: Client.WillSet('a', '', 4);
    buPort: Client.Port := 0;
    buHost: Client.Host := '';
    buKeepalive: Client.Keepalive := -1;
    buInflight: Client.MaxInflightMessages := -1;
    buQueued: Client.MaxQueuedMessages := -1;
    buTimeout: Client.ConnectTimeout := 0;
    buBind: Client.ConnectAsync('x', 1, 1, nil, csFirstOnly, '', -1);
    buClean: Client.Connect('x', 1, 1, nil, csAlways);
    buProps:
      begin
        Props := TMqttProperties.Create(PT_CONNECT);
        try
          Client.Connect('x', 1, 1, Props);
        finally
          Props.Free;
        end;
      end;
    buReconnect: Client.Reconnect;
    buInsecure: Client.TlsInsecureSet(True);
    buLoop: Client.Loop(-1);
    buCallback: Client.MessageCallbackAdd('a', nil);
    buSession5: TMqttClient.Create('a', MQTT_V5, False);
    buSession: TMqttClient.Create('', MQTT_V311, False);
    buVersion: TMqttClient.Create('', 6);
    buCount: Mqtt.SubscribeSimple(['a'], 0, Mqtt.Options);
    buNoMessages: Mqtt.PublishMultiple([], Mqtt.Options);
    buSubQoS: Mqtt.SubscribeSimple(['a'], 1, Mqtt.Options, 3);
  end;
end;

procedure TestMisuse;
var
  Client: TMqttClient;
  Use: TBadUse;
  Error: ExceptClass;
  Mid: Integer;
begin
  Client := TMqttClient.Create;
  for Use in TBadUse do
  begin
    Error := nil;
    try
      Misuse(Client, Use);
    except
      on E: Exception do
        Error := ExceptClass(E.ClassType);
    end;
    Raised(Error, EPyValueError, 'misuse ' + IntToStr(Ord(Use)));
  end;
  { without a connection }
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.Subscribe('a'), 'subscribe');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.Unsubscribe(['a'], Mid),
    'unsubscribe');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.Loop(0), 'loop');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.LoopRead, 'read');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.LoopWrite, 'write');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.LoopMisc, 'misc');
  TestKit.CheckInt(MQTT_ERR_INVAL, Client.LoopStop, 'stop');
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.Disconnect, 'disconnect');
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.Ack(1, 1), 'ack');
  Client.Free;
  Client := TMqttClient.Create('', MQTT_V31);
  TestKit.CheckInt(22, Length(Client.ClientId), 'random name');
  Client.WillSet('a', 'b');
  TestKit.CheckStr('a', Client.WillTopic, 'topic of the will');
  Client.WillClear;
  TestKit.CheckStr('', Client.WillTopic, 'no will');
  Client.Free;
end;

procedure TestQueue;
var
  Client: TMqttClient;
  Info, Last: IMqttMessageInfo;
  Error: ExceptClass;
  Dropped: TMqttMessages;
  I: Integer;
begin
  Client := TMqttClient.Create('q');
  Client.MaxQueuedMessages := 2;
  Info := Client.Publish('a', '1', 1);
  Client.Publish('a', '2', 2);
  Last := Client.Publish('a', '3', 1);
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Info.Rc, 'no connection yet');
  TestKit.CheckInt(MQTT_ERR_QUEUE_SIZE, Last.Rc, 'queue full');
  Error := nil;
  try
    Last.WaitForPublish(0);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyValueError, 'wait for a refused one');
  Error := nil;
  try
    Info.IsPublished;
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyRuntimeError, 'not sent');
  Dropped := Client.DropOutMessages;
  TestKit.CheckInt(2, Length(Dropped), 'dropped');
  TestKit.CheckStr('2', Dropped[1].Payload, 'the second');
  for I := 0 to High(Dropped) do
    Dropped[I].Free;
  TestKit.CheckInt(MQTT_ERR_NO_CONN, Client.Publish('a', '4', 1).Rc,
    'room again');
  Client.Free;
  { the info outlives its client }
  TestKit.CheckInt(1, Info.Mid, 'info alone');
end;

{ ---- with the broker ---- }

type
  TWay = (wyTcp, wyTls, wyWs, wyWss, wyUnix);

const
  WAYS: array[TWay] of string = ('tcp', 'tls', 'ws', 'wss', 'unix');

var
  ServerContext: TSSLContext;
  CaPath: string;

{ with the number of the process, as the tests may run twice at a time }
function TempName: string;
begin
  Result := SysUtils.GetTempFileName('', 'mqtt'
    + IntToStr(System.GetProcessID) + '_');
end;

procedure WriteText(const Path, Text: string);
var
  Stream: THandle;
begin
  Stream := FileCreate(Path);
  FileWrite(Stream, Text[1], Length(Text));
  FileClose(Stream);
end;

function PemOf(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(CERT_FILES) do
    if CERT_FILES[I].Name = Name then
      Result := CERT_FILES[I].Text;
end;

procedure MakeContexts;
begin
  CaPath := TempName;
  WriteText(CaPath, PemOf('keycert3.pem'));
  ServerContext := TSSLContext.Create(PROTOCOL_TLS_SERVER);
  ServerContext.LoadCertChain(CaPath);
  WriteText(CaPath, PemOf('pycacert.pem'));
end;

procedure TestWay(Way: TWay; Version: Integer);
var
  Broker: TBroker;
  Client: TMqttClient;
  Watcher: TWatcher;
  Info: IMqttMessageInfo;
  Props: TMqttProperties;
  Big: RawByteString;
  Transport: TMqttTransport;
  Host, What: string;
  I, Mid: Integer;
begin
  What := WAYS[Way] + ' ' + IntToStr(Version) + ' ';
  Host := 'localhost';
  Transport := mtTcp;
  if Way = wyUnix then
  begin
    Host := TempName;
    SysUtils.DeleteFile(Host);
    Transport := mtUnix;
    Broker := TBroker.Create(Host);
  end
  else
    Broker := TBroker.Create;
  if Way in [wyTls, wyWss] then
    Broker.Context := ServerContext;
  if Way in [wyWs, wyWss] then
  begin
    Broker.WebSockets := True;
    Transport := mtWebSockets;
  end;
  Broker.Password := 'secret';
  Watcher := TWatcher.Create;
  Watcher.Topic := 'home/#';
  Client := TMqttClient.Create('one', Version, True, Transport);
  Client.UsernamePwSet('me', 'secret');
  Client.WillSet('state', 'gone');
  if Way in [wyTls, wyWss] then
    Client.TlsSet(CaPath);
  Watcher.Watch(Client);
  Client.ConnectAsync(Host, Broker.Port);
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.LoopStart, What + 'start');
  TestKit.CheckInt(MQTT_ERR_INVAL, Client.LoopStart, What + 'start twice');
  TestKit.Check(Reaches(Watcher.FFinals, 1), What + 'subscribed');
  TestKit.CheckBool(True, Client.IsConnected, What + 'connected');
  TestKit.CheckStr('state=gone', Broker.LastWill, What + 'will');
  for I := 0 to 2 do
  begin
    Props := nil;
    if Version = MQTT_V5 then
    begin
      Props := TMqttProperties.Create(PT_PUBLISH);
      Props.ContentType := 'text/plain';
    end;
    Info := Client.Publish('home/' + IntToStr(I), 'v' + IntToStr(I), I,
      False, Props);
    Props.Free;
    TestKit.CheckBool(True, Info.WaitForPublish(10), What + 'published');
    TestKit.CheckBool(True, Info.IsPublished, What + 'is published');
  end;
  TestKit.Check(Reaches(Watcher.Messages, 3), What + 'three messages');
  TestKit.CheckStr('v2', Watcher.LastPayload, What + 'the last one');
  { more than fits into the buffers of a socket }
  Big := '';
  SetLength(Big, 3000000);
  for I := 1 to Length(Big) do
    Big[I] := Chr((I * 7 + I shr 8) and 255);
  TestKit.CheckBool(True, Client.Publish('home/big', Big, 1)
    .WaitForPublish(30), What + 'long one published');
  TestKit.Check(Reaches(Watcher.Messages, 4), What + 'long one came');
  TestKit.Check(Watcher.LastPayload = Big, What + 'long one is whole');
  { many at once }
  for I := 1 to 100 do
    Info := Client.Publish('home/n', IntToStr(I), I mod 3);
  Info.WaitForPublish(30);
  TestKit.Check(Reaches(Watcher.Messages, 104), What + 'a hundred');
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.Unsubscribe(['home/#', 'x'],
    Mid), What + 'unsubscribe');
  TestKit.Check(Reaches(Watcher.FFinals, 2), What + 'unsubscribed');
  Client.Publish('home/1', 'x', 1).WaitForPublish(10);
  TestKit.CheckInt(104, Watcher.Messages, What + 'no more messages');
  if Broker.WebSockets then
    TestKit.Check(Reaches(Broker.Pongs, 1), What + 'pong');
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.Disconnect, What
    + 'disconnect');
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.LoopStop, What + 'stop');
  TestKit.CheckInt(1, Watcher.Disconnects, What + 'end');
  TestKit.CheckStr('Normal disconnection', Watcher.LastReason, What
    + 'reason of the end');
  TestKit.Check(Client.State = msDisconnected, What + 'state');
  Client.Free;
  Watcher.Free;
  Broker.Free;
  if Way = wyUnix then
    SysUtils.DeleteFile(Host);
end;

procedure TestReconnect;
var
  Broker: TBroker;
  Client: TMqttClient;
  Watcher: TWatcher;
  Info: IMqttMessageInfo;
begin
  Broker := TBroker.Create;
  Watcher := TWatcher.Create;
  Watcher.Topic := 't';
  Client := TMqttClient.Create('again');
  Client.ReconnectDelaySet(0.02, 0.05);
  Watcher.Watch(Client);
  { a loop that starts before the connection }
  Client.LoopStart;
  Sleep(30);
  Client.Connect('127.0.0.1', Broker.Port);
  TestKit.Check(Reaches(Watcher.FFinals, 1), 'subscribed');
  Broker.Kick;
  TestKit.Check(Reaches(Watcher.Disconnects, 1), 'lost');
  Info := Client.Publish('t', 'later', 2);
  TestKit.Check(Reaches(Watcher.Connects, 2), 'connected again');
  TestKit.Check(Reaches(Watcher.Messages, 1), 'sent later');
  TestKit.CheckStr('later', Watcher.LastPayload, 'what was sent later');
  TestKit.Check(Reaches(Watcher.Published, 1), 'and published');
  TestKit.CheckBool(True, Info.IsPublished, 'the info knows');
  TestKit.CheckInt(2, Broker.Logins, 'logins');
  Client.Disconnect;
  Client.LoopStop;

  { a broker that says nothing }
  Broker.Mute := True;
  Client.Connect('127.0.0.1', Broker.Port, 1);
  Client.ReconnectOnFailure := False;
  TestKit.CheckInt(MQTT_ERR_CONN_LOST, Client.LoopForever(0.1),
    'no answer to a ping');
  TestKit.CheckStr('Keep alive timeout', Watcher.LastReason, 'reason');
  TestKit.CheckInt(1, Broker.Pings, 'one ping');
  Broker.Mute := False;
  Client.Connect('127.0.0.1', Broker.Port, 1);
  Client.LoopStart;
  TestKit.Check(Reaches(Broker.Pings, 3), 'more pings');
  TestKit.CheckBool(True, Client.IsConnected, 'the connection lives');
  { without Disconnect and LoopStop }
  Client.Free;
  Watcher.Free;
  Broker.Free;
end;

procedure TestRefused;
var
  Broker: TBroker;
  Client: TMqttClient;
  Watcher: TWatcher;
  Error: ExceptClass;
  Text: string;
  Options: TMqttOptions;
  Free: TPySocket;
  Port: Integer;
begin
  Broker := TBroker.Create;
  Broker.Password := 'right';
  Watcher := TWatcher.Create;
  Client := TMqttClient.Create('who', MQTT_V5);
  Client.ReconnectOnFailure := False;
  Watcher.Watch(Client);
  Client.UsernamePwSet('me', 'wrong');
  Client.Connect('127.0.0.1', Broker.Port);
  Client.LoopForever(0.1);
  TestKit.Check(Pos('connect 0 Bad user name or password []',
    Watcher.Take) = 1, 'wrong password');
  Client.Free;

  Options := Mqtt.Options('127.0.0.1', Broker.Port);
  Options.Username := 'me';
  Options.Password := 'wrong';
  Text := '';
  try
    Mqtt.PublishSingle('a', 'b', Options);
  except
    on E: EMqttError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Bad user name or password', Text, 'publish refused');
  Text := '';
  try
    Mqtt.SubscribeSimple(['a'], 1, Options);
  except
    on E: EMqttError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Bad user name or password', Text, 'subscribe refused');
  Broker.Password := '';

  { an old broker }
  Broker.MaxVersion := MQTT_V31;
  Client := TMqttClient.Create;
  Watcher.Watch(Client);
  Client.Connect('127.0.0.1', Broker.Port);
  while not Client.IsConnected and (Client.Loop(1) = MQTT_ERR_SUCCESS) do;
  TestKit.CheckInt(MQTT_V31, Client.Version, 'down to 3.1');
  TestKit.CheckBool(True, Client.IsConnected, 'an old broker');
  Client.Disconnect;
  Client.Free;

  { a server that is no WebSocket }
  Client := TMqttClient.Create('', MQTT_V311, True, mtWebSockets);
  Client.ConnectTimeout := 0.3;
  Error := nil;
  try
    Client.Connect('127.0.0.1', Broker.Port);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyOSError, 'no WebSocket');
  Client.Free;
  Broker.Free;

  { nobody there }
  Free := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := Free.GetSockName.Port;
  Free.Free;
  Client := TMqttClient.Create;
  Watcher.Watch(Client);
  Client.ReconnectDelaySet(0.01, 0.02);
  Client.ConnectTimeout := 1;
  Client.ConnectAsync('127.0.0.1', Port);
  Error := nil;
  try
    Client.LoopForever;
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyOSError, 'nobody there');
  TestKit.CheckInt(1, Watcher.ConnectFails, 'one failure');
  Client.ConnectAsync('127.0.0.1', Port);
  Client.LoopStart;
  TestKit.Check(Reaches(Watcher.ConnectFails, 3), 'more failures');
  Client.Disconnect;
  Client.LoopStop;
  Client.Free;
  Watcher.Free;
end;

{ a certificate that does not fit }
procedure TestCertificates;
var
  Broker: TBroker;
  Client: TMqttClient;
  Error: ExceptClass;
  Context: TSSLContext;
begin
  Broker := TBroker.Create;
  Broker.Context := ServerContext;
  Client := TMqttClient.Create;
  Client.TlsSet(CaPath);
  Error := nil;
  try
    Client.Connect('127.0.0.1', Broker.Port);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyOSError, 'certificate for another host');
  Client.TlsInsecureSet(True);
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.Connect('127.0.0.1',
    Broker.Port), 'without the name');
  Error := nil;
  try
    Client.TlsSet;
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyValueError, 'TLS twice');
  Client.Free;
  Context := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  Client := TMqttClient.Create;
  Client.TlsSetContext(Context);
  Error := nil;
  try
    Client.Connect('localhost', Broker.Port);
  except
    on E: Exception do
      Error := ExceptClass(E.ClassType);
  end;
  Raised(Error, EPyOSError, 'unknown authority');
  Client.Free;
  Context.Free;
  Broker.Free;
end;

type
  { sends from a thread of its own }
  TSender = class
  public
    Client: TMqttClient;
    Failures: Integer;
    procedure Run;
  end;

procedure TSender.Run;
var
  I: Integer;
begin
  for I := 1 to 100 do
    if not Client.Publish('t', 'x', I mod 3).WaitForPublish(30) then
      Inc(Failures);
end;

procedure TestThreads;
var
  Broker: TBroker;
  Client: TMqttClient;
  Watcher: TWatcher;
  Sender: TSender;
  Threads: array[0..3] of TThrThread;
  I: Integer;
begin
  Broker := TBroker.Create;
  Watcher := TWatcher.Create;
  Watcher.Topic := 't';
  Client := TMqttClient.Create('many', MQTT_V5);
  Client.MaxInflightMessages := 2;
  Watcher.Watch(Client);
  Client.Connect('127.0.0.1', Broker.Port);
  Client.LoopStart;
  TestKit.Check(Reaches(Watcher.FFinals, 1), 'subscribed');
  Sender := TSender.Create;
  Sender.Client := Client;
  for I := 0 to High(Threads) do
  begin
    Threads[I] := TThrThread.CreateTarget(@Sender.Run, 'sender', tdTrue);
    Threads[I].Start;
  end;
  for I := 0 to High(Threads) do
  begin
    Threads[I].Join;
    Threads[I].Free;
  end;
  TestKit.CheckInt(0, Sender.Failures, 'all sent');
  TestKit.Check(Reaches(Watcher.Messages, 400), 'all came');
  TestKit.CheckInt(400, Watcher.Messages, 'none twice');
  TestKit.CheckInt(400, Watcher.Published, 'events of all');

  { the broker does not want a message }
  Broker.PubrecCode := 135;
  TestKit.CheckBool(True, Client.Publish('t', 'x', 2).WaitForPublish(10),
    'refused message ends');
  TestKit.Check(Reaches(Watcher.Published, 401), 'event of a refused one');
  TestKit.CheckStr('Not authorized', Watcher.LastReason, 'why');
  Client.Disconnect;
  Client.LoopStop;
  Sender.Free;
  Client.Free;
  Watcher.Free;
  Broker.Free;
end;

procedure TestHelpers;
var
  Broker: TBroker;
  Options: TMqttOptions;
  Messages: array of TMqttSimpleMessage;
  Got: TMqttSimpleMessages;
  Watcher: TWatcher;
  I: Integer;
begin
  Broker := TBroker.Create;
  Options := Mqtt.Options('127.0.0.1', Broker.Port);
  Messages := nil;
  SetLength(Messages, 4);
  for I := 0 to 3 do
  begin
    Messages[I].Topic := 'kept/' + IntToStr(I);
    Messages[I].Payload := IntToStr(I);
    Messages[I].QoS := I mod 3;
    Messages[I].Retain := True;
  end;
  Mqtt.PublishMultiple(Messages, Options);
  Options.Version := MQTT_V5;
  Mqtt.PublishSingle('other', 'end', Options, 1, True);
  Got := Mqtt.SubscribeSimple(['kept/#'], 4, Options, 2);
  TestKit.CheckInt(4, Length(Got), 'four messages');
  { the one of QoS 2 comes later than the last one }
  for I := 0 to 3 do
  begin
    TestKit.CheckStr('kept/' + Got[I].Payload, Got[I].Topic, 'topic');
    TestKit.CheckInt(StrToInt(Got[I].Payload) mod 3, Got[I].QoS, 'QoS');
    TestKit.CheckBool(True, Got[I].Retain, 'retain');
  end;
  Watcher := TWatcher.Create;
  Mqtt.SubscribeCallback(['kept/#', 'other'], @Watcher.UntilEnd, Options);
  TestKit.CheckInt(5, Watcher.Messages, 'until the end');
  Watcher.Free;
  Broker.Free;
end;

procedure TestEvents;
var
  Broker: TBroker;
  Client: TMqttClient;
  Watcher: TWatcher;
  Text: string;
begin
  Broker := TBroker.Create;
  Watcher := TWatcher.Create;
  Watcher.Angry := True;
  Watcher.Topic := 't';
  Client := TMqttClient.Create('events');
  Watcher.Watch(Client);
  Client.OnPreConnect := @Watcher.PreConnect;
  Client.OnSocketOpen := @Watcher.SocketOpen;
  Client.OnSocketClose := @Watcher.SocketClose;
  Client.Connect('127.0.0.1', Broker.Port);
  while Watcher.FFinals = 0 do
    Client.Loop(1);
  Watcher.Take;
  Client.Publish('t', 'x');
  Text := '';
  try
    Client.LoopForever(0.1);
  except
    on E: Exception do
      Text := E.Message;
  end;
  TestKit.CheckStr('no more', Text, 'an error of an event');
  Client.SuppressExceptions := True;
  Watcher.WithLog := True;
  Watcher.Take;
  Client.Publish('t', 'x');
  while Pos('Caught', Watcher.Peek) = 0 do
    Client.Loop(1);
  TestKit.Check(Pos('log 8 Caught exception in on_message: no more',
    Watcher.Take) > 0, 'and its log');
  Watcher.WithLog := False;
  TestKit.CheckBool(True, Client.IsConnected, 'the client goes on');
  Client.Disconnect;
  TestKit.CheckStr('disconnect 0 Normal disconnection []'#10'close',
    Watcher.Take, 'end');

  { a program with its own loop }
  Client.OnSocketRegisterWrite := @Watcher.RegisterWrite;
  Client.OnSocketUnregisterWrite := @Watcher.UnregisterWrite;
  Client.Connect('127.0.0.1', Broker.Port);
  TestKit.CheckStr('pre'#10'open'#10'register', Watcher.Take, 'open');
  TestKit.CheckBool(True, Client.WantWrite, 'something to write');
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.LoopWrite, 'write');
  TestKit.CheckStr('unregister', Watcher.Take, 'written');
  TestKit.CheckBool(False, Client.WantWrite, 'nothing to write');
  while not Client.IsConnected do
  begin
    Client.LoopRead;
    Sleep(5);
  end;
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.LoopMisc, 'misc');
  Text := '';
  try
    Client.Port := 5;
  except
    on E: EPyRuntimeError do
      Text := E.Message;
  end;
  TestKit.CheckStr('updating port on established connection is not '
    + 'supported', Text, 'too late');
  Client.Free;
  Watcher.Free;
  Broker.Free;
end;

type
  { a name server with one answer }
  TNameServer = class
  public
    Socket: TPySocket;
    Port: Integer;
    Asked: string;
    procedure Run;
  end;

procedure TNameServer.Run;
var
  Sender: TSockAddress;
  Data: RawByteString;
  Question, Answer: TDnsMessage;
begin
  Data := Socket.RecvFromStr(4096, Sender);
  Question := TDnsMessage.FromWire(Data);
  Asked := Question.Questions[0].Name;
  Answer := TDnsMessage.ResponseTo(Question);
  SetLength(Answer.Answer, 2);
  Answer.Answer[0] := Dns.MakeRecord(Asked, 60, DNS_SRV,
    '20 0 ' + IntToStr(Port) + ' localhost.');
  { the first one to try, where nobody is }
  Answer.Answer[1] := Dns.MakeRecord(Asked, 60, DNS_SRV,
    '10 0 1 localhost.');
  Socket.SendToStr(Answer.ToWire, Sender);
  Question.Free;
  Answer.Free;
end;

procedure TestSrv;
var
  Broker: TBroker;
  Server: TNameServer;
  Thread: TThrThread;
  Resolver: TDnsResolver;
  Client: TMqttClient;
begin
  Broker := TBroker.Create;
  Server := TNameServer.Create;
  Server.Port := Broker.Port;
  Server.Socket := TPySocket.Create(AF_INET, SOCK_DGRAM);
  Server.Socket.Bind(SocketX.InetAddr('127.0.0.1', 0));
  Server.Socket.SetTimeout(10);
  Thread := TThrThread.CreateTarget(@Server.Run, 'names', tdTrue);
  Thread.Start;
  Resolver := TDnsResolver.Create(False);
  Resolver.NameServers := ['127.0.0.1'];
  Resolver.Port := Server.Socket.GetSockName.Port;
  Client := TMqttClient.Create;
  TestKit.CheckInt(MQTT_ERR_SUCCESS, Client.ConnectSrv('example.org', 60,
    nil, csFirstOnly, Resolver), 'by SRV');
  Thread.Join;
  TestKit.CheckStr('_mqtt._tcp.example.org.', Server.Asked, 'question');
  TestKit.CheckInt(Broker.Port, Client.Port, 'the second server');
  Client.Free;
  Resolver.Free;
  Thread.Free;
  Server.Socket.Free;
  Server.Free;
  Broker.Free;
end;

var
  Way: TWay;

begin
  RunGoldens;
  TestTypes;
  TestMisuse;
  TestQueue;
  MakeContexts;
  for Way in TWay do
  begin
    {$IFNDEF UNIX}
    if Way = wyUnix then
      Continue;
    {$ENDIF}
    TestWay(Way, MQTT_V311);
    TestWay(Way, MQTT_V5);
  end;
  TestReconnect;
  TestRefused;
  TestCertificates;
  TestThreads;
  TestHelpers;
  TestEvents;
  TestSrv;
  ServerContext.Free;
  SysUtils.DeleteFile(CaPath);
  Halt(TestKit.TestFinish);
end.
