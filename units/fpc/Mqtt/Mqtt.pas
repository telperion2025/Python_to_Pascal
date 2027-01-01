unit Mqtt;

{ Mqtt - a client for MQTT brokers, for sensors, home automation and other
  messages between machines: MQTT 3.1, 3.1.1 and 5 over TCP, TLS,
  WebSockets and Unix sockets, with all three levels of delivery.

  Translated from the package paho-mqtt 2.2.0 for Python (EDL-1.0, a BSD
  license; see NOTICE.md and LICENSE-paho-mqtt.txt): client.py, publish.py
  and subscribe.py. The unit MqttTypes has the packets, the properties and
  the numbers that the calls return.

    Client := TMqttClient.Create('garden');
    try
      Client.OnConnect := @Self.Connected;
      Client.OnMessage := @Self.Arrived;
      Client.Connect('192.168.1.5');
      Client.LoopForever;
    finally
      Client.Free;
    end;

    procedure TGarden.Connected(Client: TMqttClient;
      SessionPresent: Boolean; const Reason: TMqttReason;
      Props: TMqttProperties);
    begin
      if not Reason.IsFailure then
        Client.Subscribe('garden/+/moisture', 1);
    end;

    procedure TGarden.Arrived(Client: TMqttClient; Message: TMqttMessage);
    begin
      WriteLn(Message.Topic, ' ', Message.Payload);
    end;

  LoopStart does the same work in a thread, so that the program can go on:

    Client.Connect('broker.example.org', 8883);
    Client.LoopStart;
    Info := Client.Publish('garden/pump', 'on', 1);
    Info.WaitForPublish(5);
    Client.Disconnect;
    Client.LoopStop;

  And for a single message or two:

    Mqtt.PublishSingle('garden/pump', 'on', Mqtt.Options('192.168.1.5'));
    Got := Mqtt.SubscribeSimple(['garden/+/moisture'], 1,
      Mqtt.Options('192.168.1.5'));

  Set the events before the loop starts. With LoopStart they are called in
  the thread of the loop, one at a time. An error in an event ends the loop
  unless SuppressExceptions is set. The properties and the message that an
  event gets are gone after it; so copy what is needed longer. Properties
  that are given to a client are copied and still belong to the caller.
  Do not free a client in one of its events.

  Adaptations:
  - The events have the parameters of paho's callback API version 2. What
    paho hands over as userdata is the property UserData.
  - Publish returns an interface, so nobody has to free it.
  - The messages that come again after a new connection keep to
    MaxInflightMessages too, and dropping messages makes room for others.
  - If a broker of MQTT 5 refuses a message of QoS 2, this ends its
    delivery, as the standard wants, and OnPublish gets the reason.
  - Over WebSockets, a packet that the network takes only in parts goes out
    whole.
  - A loop that starts before Connect notices the connection by itself and
    does not open a second one.
  - ConnectSrv tries the servers in the order of their priority.

  Not here: callback API version 1, which paho gives up as well, and
  proxies. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, SocketX, Ssl, Threading, Logging, Dns,
  WsCommon, MqttTypes;

const
  { for OnLog }
  MQTT_LOG_INFO = $01;
  MQTT_LOG_NOTICE = $02;
  MQTT_LOG_WARNING = $04;
  MQTT_LOG_ERR = $08;
  MQTT_LOG_DEBUG = $10;

type
  TMqttClient = class;

  TMqttTransport = (mtTcp, mtWebSockets, mtUnix);
  { whether the broker forgets the session of this client when it connects,
    for MQTT 5: only at the first time, always or never }
  TMqttCleanStart = (csFirstOnly, csAlways, csNever);
  TMqttState = (msNew, msConnectAsync, msConnecting, msConnected,
    msConnectionLost, msDisconnecting, msDisconnected);

  { what became of a message that was published }
  IMqttMessageInfo = interface
    ['{5B0C5E0D-93E1-4E1C-9F07-3C1D1C1B8F52}']
    function Mid: Integer;
    { MQTT_ERR_SUCCESS etc.; it may still change }
    function Rc: Integer;
    { waits until the message has been delivered, for QoS 0 until it has
      been sent. False after Timeout seconds. EPyRuntimeError if it could
      not be sent }
    function WaitForPublish(const Timeout: Double = THR_NONE): Boolean;
    function IsPublished: Boolean;
  end;

  TMqttClientEvent = procedure(Client: TMqttClient) of object;
  TMqttConnectEvent = procedure(Client: TMqttClient;
    SessionPresent: Boolean; const Reason: TMqttReason;
    Props: TMqttProperties) of object;
  { FromServer: the broker ended the connection and said why }
  TMqttDisconnectEvent = procedure(Client: TMqttClient;
    FromServer: Boolean; const Reason: TMqttReason;
    Props: TMqttProperties) of object;
  TMqttMessageEvent = procedure(Client: TMqttClient;
    Message: TMqttMessage) of object;
  TMqttPublishEvent = procedure(Client: TMqttClient; Mid: Integer;
    const Reason: TMqttReason; Props: TMqttProperties) of object;
  { the answer to a Subscribe or an Unsubscribe, with a reason for each
    topic. MQTT 3 has none for Unsubscribe }
  TMqttSubscribeEvent = procedure(Client: TMqttClient; Mid: Integer;
    const Reasons: TMqttReasons; Props: TMqttProperties) of object;
  TMqttLogEvent = procedure(Client: TMqttClient; Level: Integer;
    const Text: string) of object;
  { Handle is the number of the socket, for a loop of the program }
  TMqttSocketEvent = procedure(Client: TMqttClient; Handle: Integer)
    of object;

  { a topic for SubscribeMany }
  TMqttSubscription = record
    Topic: string;
    Options: TMqttSubscribeOptions;
  end;

  { the connection under a client: a socket, or a WebSocket on one }
  IMqttLink = interface
    ['{0E5E3B0B-6C3E-4C0E-8F58-6E2D8B7F1A34}']
    { up to Count bytes, '' after the end. EPyBlockingIOError without any }
    function Recv(Count: SizeInt): RawByteString;
    { sends Data from Start on and returns how much of it has gone. The
      same call has to follow until all is sent }
    function Send(const Data: RawByteString; Start: SizeInt): SizeInt;
    { bytes that Recv has already, so that no select would tell of them }
    function Pending: SizeInt;
    { sends what the link itself has to say; False if something is left }
    function Flush: Boolean;
    function Handle: Integer;
    procedure Close;
  end;

  TMqttMessages = array of TMqttMessage;

  TMqttClient = class
  private type
    TOutState = (osPublish, osWaitForPuback, osWaitForPubrec,
      osResendPubrel, osWaitForPubcomp, osQueued);
    { a message of QoS 1 or 2 on its way }
    TStoredMessage = class(TMqttMessage)
      State: TOutState;
      Info: IMqttMessageInfo;
      Next, Previous, NextInBucket: TStoredMessage;
    end;
    { messages in the order in which they came, found by their number }
    TStore = class
    private
      FBuckets: array[0..255] of TStoredMessage;
      FFirst, FLast: TStoredMessage;
      FCount: Integer;
    public
      destructor Destroy; override;
      procedure Add(Message: TStoredMessage);
      function Find(Mid: Integer): TStoredMessage;
      { does not free it }
      procedure Take(Message: TStoredMessage);
      procedure Clear;
      property First: TStoredMessage read FFirst;
      property Count: Integer read FCount;
    end;
    { a packet that waits to be sent }
    TOutPacket = class
      Command: Byte;
      Mid, QoS: Integer;
      Data: RawByteString;
      Start: SizeInt;
      Info: IMqttMessageInfo;
      Next: TOutPacket;
    end;
    { the packet that comes in }
    TInPacket = record
      HasCommand, HasLength: Boolean;
      Command: Byte;
      LengthBytes: Integer;
      Size: LongWord;
      Data: RawByteString;
      Filled: SizeInt;
    end;
    TFilter = class
      Event: TMqttMessageEvent;
    end;
    TMessageEvents = array of TMqttMessageEvent;
  private
    FClientId, FHost, FBindAddress: string;
    FPort, FBindPort, FKeepalive: Integer;
    FConnectTimeout: Double;
    FTransport: TMqttTransport;
    FVersion: Integer;
    FBridgeMode, FManualAck, FReconnectOnFailure: Boolean;
    FSuppressExceptions: Boolean;
    FCleanSession, FFirstConnect: Boolean;
    FCleanStart: TMqttCleanStart;
    FConnectProps, FWillProps: TMqttProperties;
    FHasUsername, FHasPassword: Boolean;
    FUsername, FPassword: string;
    FHasWill, FWillRetain: Boolean;
    FWillTopic: string;
    FWillPayload: RawByteString;
    FWillQoS: Integer;
    FMaxInflight, FMaxQueued, FInflight: Integer;
    FState: TMqttState;
    FWebSocketPath: string;
    FWebSocketHeaders: TWsHeaders;
    FTlsContext: TSSLContext;
    FOwnsContext: Boolean;
    FLogger: TLogLogger;
    FUserData: Pointer;

    { FLink, the times and the last number }
    FStateLock: TRTLCriticalSection;
    FLink: IMqttLink;
    FLastIn, FLastOut, FPingTime: Double;
    FLastMid: Integer;
    FReconnectMin, FReconnectMax, FReconnectDelay: Double;
    { the packets that go out }
    FOutLock: TRTLCriticalSection;
    FOutFirst, FOutLast: TOutPacket;
    { the messages and the number of those in flight }
    FMessageLock: TRTLCriticalSection;
    FOutMessages, FInMessages: TStore;
    { FMatcher }
    FFilterLock: TRTLCriticalSection;
    FMatcher: TMqttMatcher;
    { held while an event runs, by the thread FCallbackThread }
    FCallbackLock: TThrLock;
    FCallbackThread: TThreadID;
    FCallbackDepth: Integer;

    FIn: TInPacket;
    FWakeRead, FWakeWrite: TPySocket;
    FRegisteredWrite: Boolean;
    FThread: TThrThread;
    FThreadRunning, FTerminate, FAbandon: Boolean;
    { a call of Connect or Reconnect is at work }
    FConnecting: Boolean;

    FOnPreConnect, FOnConnectFail: TMqttClientEvent;
    FOnConnect: TMqttConnectEvent;
    FOnDisconnect: TMqttDisconnectEvent;
    FOnMessage: TMqttMessageEvent;
    FOnPublish: TMqttPublishEvent;
    FOnSubscribe, FOnUnsubscribe: TMqttSubscribeEvent;
    FOnLog: TMqttLogEvent;
    FOnSocketOpen, FOnSocketClose: TMqttSocketEvent;
    FOnSocketRegisterWrite, FOnSocketUnregisterWrite: TMqttSocketEvent;

    procedure SetHost(const Value: string);
    procedure SetPort(Value: Integer);
    procedure SetKeepalive(Value: Integer);
    procedure SetTransport(Value: TMqttTransport);
    procedure SetConnectTimeout(const Value: Double);
    procedure SetMaxInflight(Value: Integer);
    procedure SetMaxQueued(Value: Integer);
    procedure NeedClosed(const What: string);
    function IsClosed: Boolean;

    procedure Log(Level: Integer; const Fmt: string;
      const Args: array of const);
    { logs an error of an event. False to raise it again }
    function EventFailed(const Name: string; E: Exception): Boolean;
    procedure EnterCallback;
    procedure LeaveCallback;
    function CallbackIdle: Boolean;
    procedure CallClientEvent(Event: TMqttClientEvent; const Name: string);
    procedure CallSocketEvent(Event: TMqttSocketEvent; const Name: string;
      Handle: Integer);
    procedure DoOnConnect(SessionPresent: Boolean;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure DoOnDisconnect(FromServer: Boolean; const Reason: TMqttReason;
      Props: TMqttProperties);
    procedure DoOnPublish(Mid: Integer; const Reason: TMqttReason;
      Props: TMqttProperties);
    procedure DoOnSubscribe(Event: TMqttSubscribeEvent; const Name: string;
      PacketType: Byte; Mid: Integer; const Reasons: TMqttReasons;
      Props: TMqttProperties);
    procedure DoOnMessage(Message: TMqttMessage);

    function GetLink: IMqttLink;
    procedure SetLink(const ALink: IMqttLink);
    function CreateLink: IMqttLink;
    procedure CloseLink;
    procedure ClosePair;
    procedure NeedPair;
    procedure Wake;
    procedure RegisterWrite;
    procedure UnregisterWrite(Handle: Integer);
    procedure MarkTimes(Incoming, Outgoing: Boolean);
    procedure ClearOut;
    procedure ResetMessages;
    function CleanNow: Boolean;
    function NextMid: Integer;

    { puts a packet behind the others }
    function Enqueue(Command: Byte; const Body: RawByteString;
      Mid: Integer = 0; QoS: Integer = 0;
      const Info: IMqttMessageInfo = nil): Integer;
    { sends them now if this thread may do so, or wakes the loop }
    function FlushOut: Integer;
    function EnqueuePublish(Message: TMqttMessage;
      const PackedProps: RawByteString; const Info: IMqttMessageInfo):
      Integer;
    function PackProps(Props: TMqttProperties): RawByteString;
    function EnqueueConnect: Integer;
    function EnqueueStored(Message: TStoredMessage): Integer;
    function EnqueueAck(Command: Byte; Mid: Integer): Integer;
    { sends queued messages while there is room for them }
    function UpdateInflight: Integer;
    function SubscribeTopics(const Topics: array of TMqttSubscription;
      out Mid: Integer; Props: TMqttProperties): Integer;

    function DoLoop(const Timeout: Double): Integer;
    function HandleRc(Rc: Integer): Integer;
    function ReadPacket: Integer;
    function FillPacket: Integer;
    function WritePackets: Integer;
    procedure CheckKeepalive;
    function HandlePacket: Integer;
    function HandleConnack: Integer;
    function ResendMessages: Integer;
    function HandlePublish: Integer;
    function HandlePubrel: Integer;
    function HandlePubrec: Integer;
    function HandlePubackComp(PacketType: Byte): Integer;
    function HandleSuback(PacketType: Byte): Integer;
    function HandleDisconnect: Integer;
    function FinishMessage(Mid: Integer; const Reason: TMqttReason;
      Props: TMqttProperties): Integer;
    procedure WaitToReconnect;
    function ShouldExit: Boolean;
    procedure ThreadMain;
    procedure StopThread;
  public
    { AClientId '' lets the broker choose a name; it must be given with
      CleanSession False. CleanSession is for MQTT 3; the broker then
      forgets the subscriptions and messages of the client at the end }
    constructor Create(const AClientId: string = '';
      AVersion: Integer = MQTT_V311; ACleanSession: Boolean = True;
      ATransport: TMqttTransport = mtTcp);
    destructor Destroy; override;

    { ---- settings ---- }
    procedure UsernamePwSet(const AUsername: string); overload;
    procedure UsernamePwSet(const AUsername, APassword: string); overload;
    procedure UsernamePwClear;
    { the message that the broker sends if the connection of this client
      breaks }
    procedure WillSet(const Topic: string; const Payload: RawByteString = '';
      QoS: Integer = 0; Retain: Boolean = False;
      Props: TMqttProperties = nil);
    procedure WillClear;
    { ACaCerts '' for the certificates of the system. A client certificate
      is for brokers that ask for one }
    procedure TlsSet(const ACaCerts: string = ''; const ACertFile: string =
      ''; const AKeyFile: string = ''; const AKeyPassword: string = '');
    { the context still belongs to the caller; nil for a default one }
    procedure TlsSetContext(AContext: TSSLContext = nil);
    { True takes a certificate for another host, which is not safe }
    procedure TlsInsecureSet(Value: Boolean);
    { the path for mtWebSockets, '/mqtt' at the beginning, and headers for
      the request. They replace those of the same name }
    procedure WsSetOptions(const APath: string); overload;
    procedure WsSetOptions(const APath: string; const AHeaders: TWsHeaders);
      overload;
    { seconds before a new connection: Min, twice as long each time, at
      most Max }
    procedure ReconnectDelaySet(const Min: Double = 1;
      const Max: Double = 120);
    { ALogger nil for the logger 'mqtt' }
    procedure EnableLogger(ALogger: TLogLogger = nil);
    procedure DisableLogger;

    { ---- connection ---- }
    { Opens the connection and asks the broker in. The answer comes with
      the loop, to OnConnect. For mtUnix, AHost is the path. EPyOSError if
      there is no connection }
    function Connect(const AHost: string; APort: Integer = 1883;
      AKeepalive: Integer = 60; Props: TMqttProperties = nil;
      ACleanStart: TMqttCleanStart = csFirstOnly;
      const ABindAddress: string = ''; ABindPort: Integer = 0): Integer;
    { the same, but LoopForever or LoopStart open the connection }
    procedure ConnectAsync(const AHost: string; APort: Integer = 1883;
      AKeepalive: Integer = 60; Props: TMqttProperties = nil;
      ACleanStart: TMqttCleanStart = csFirstOnly;
      const ABindAddress: string = ''; ABindPort: Integer = 0);
    { finds the broker of a domain by its SRV records. Resolver nil asks
      the name servers of the system }
    function ConnectSrv(const Domain: string; AKeepalive: Integer = 60;
      Props: TMqttProperties = nil; ACleanStart: TMqttCleanStart =
      csFirstOnly; Resolver: TDnsResolver = nil): Integer;
    { connects again with the values of the last time }
    function Reconnect: Integer;
    { ReasonValue of MQTT 5, -1 for none. OnDisconnect follows when the
      loop has sent it }
    function Disconnect(ReasonValue: Integer = -1;
      Props: TMqttProperties = nil): Integer;
    function IsConnected: Boolean;

    { ---- messages ---- }
    function Publish(const Topic: string; const Payload: RawByteString = '';
      QoS: Integer = 0; Retain: Boolean = False;
      Props: TMqttProperties = nil): IMqttMessageInfo;
    { Subscribe and Unsubscribe return MQTT_ERR_SUCCESS or
      MQTT_ERR_NO_CONN. Mid is the number that comes back in OnSubscribe }
    function Subscribe(const Topic: string; QoS: Integer = 0): Integer;
      overload;
    function Subscribe(const Topic: string; QoS: Integer; out Mid: Integer;
      Props: TMqttProperties = nil): Integer; overload;
    { with the options of MQTT 5 }
    function Subscribe(const Topic: string;
      const Options: TMqttSubscribeOptions; out Mid: Integer;
      Props: TMqttProperties = nil): Integer; overload;
    function SubscribeMany(const Topics: array of string; QoS: Integer = 0):
      Integer; overload;
    function SubscribeMany(const Topics: array of TMqttSubscription;
      out Mid: Integer; Props: TMqttProperties = nil): Integer; overload;
    function Unsubscribe(const Topic: string): Integer; overload;
    function Unsubscribe(const Topics: array of string; out Mid: Integer;
      Props: TMqttProperties = nil): Integer; overload;
    { an event of its own for the messages of a topic filter; they do not
      go to OnMessage then }
    procedure MessageCallbackAdd(const Sub: string;
      Event: TMqttMessageEvent);
    procedure MessageCallbackRemove(const Sub: string);
    { confirms a message if ManualAck is set }
    function Ack(Mid, QoS: Integer): Integer;
    { forgets the messages of QoS 1 and 2 that are not delivered yet. They
      belong to the caller }
    function DropOutMessages: TMqttMessages;

    { ---- the loop ---- }
    { does the work until the client disconnects, and connects again after
      a loss. The first connection raises an error if it fails, unless
      RetryFirstConnection is set }
    function LoopForever(const Timeout: Double = 1.0;
      RetryFirstConnection: Boolean = False): Integer;
    { LoopForever in a thread }
    function LoopStart: Integer;
    { ends the thread, once the messages on their way are delivered. Call
      Disconnect before it to end the connection too }
    function LoopStop: Integer;
    { waits up to Timeout seconds for something to do, and does it }
    function Loop(const Timeout: Double = 1.0): Integer;
    { the parts of a loop for programs with their own: when the socket can
      be read, when it can be written to, and about once in a second }
    function LoopRead: Integer;
    function LoopWrite: Integer;
    function LoopMisc: Integer;
    function WantWrite: Boolean;
    { the number of the socket, -1 without a connection }
    function SocketHandle: Integer;

    property ClientId: string read FClientId;
    property State: TMqttState read FState;
    { MQTT_V31, MQTT_V311 or MQTT_V5. A broker that does not know 3.1.1
      brings it down to 3.1 }
    property Version: Integer read FVersion;
    { these can only change without a connection }
    property Host: string read FHost write SetHost;
    property Port: Integer read FPort write SetPort;
    { seconds without a message after which the client pings the broker; 0
      for never }
    property Keepalive: Integer read FKeepalive write SetKeepalive;
    property Transport: TMqttTransport read FTransport write SetTransport;
    property ConnectTimeout: Double read FConnectTimeout
      write SetConnectTimeout;
    { messages of QoS 1 and 2 that may be on their way at once; 0 for any
      number }
    property MaxInflightMessages: Integer read FMaxInflight
      write SetMaxInflight;
    { messages of QoS 1 and 2 that may wait in all; 0 for any number }
    property MaxQueuedMessages: Integer read FMaxQueued write SetMaxQueued;

    property Username: string read FUsername;
    property WillTopic: string read FWillTopic;
    property WillPayload: RawByteString read FWillPayload;
    { tells the broker that this client is a bridge; not every broker
      knows that }
    property BridgeMode: Boolean read FBridgeMode write FBridgeMode;
    { messages are confirmed with Ack and not by themselves }
    property ManualAck: Boolean read FManualAck write FManualAck;
    { True at the beginning }
    property ReconnectOnFailure: Boolean read FReconnectOnFailure
      write FReconnectOnFailure;
    { an error in an event is only logged }
    property SuppressExceptions: Boolean read FSuppressExceptions
      write FSuppressExceptions;
    property Logger: TLogLogger read FLogger write FLogger;
    { for the program }
    property UserData: Pointer read FUserData write FUserData;

    property OnPreConnect: TMqttClientEvent read FOnPreConnect
      write FOnPreConnect;
    { the broker answered: look at the reason }
    property OnConnect: TMqttConnectEvent read FOnConnect write FOnConnect;
    { LoopForever found no broker }
    property OnConnectFail: TMqttClientEvent read FOnConnectFail
      write FOnConnectFail;
    property OnDisconnect: TMqttDisconnectEvent read FOnDisconnect
      write FOnDisconnect;
    property OnMessage: TMqttMessageEvent read FOnMessage write FOnMessage;
    { a message was delivered, or with QoS 0 sent }
    property OnPublish: TMqttPublishEvent read FOnPublish write FOnPublish;
    property OnSubscribe: TMqttSubscribeEvent read FOnSubscribe
      write FOnSubscribe;
    property OnUnsubscribe: TMqttSubscribeEvent read FOnUnsubscribe
      write FOnUnsubscribe;
    property OnLog: TMqttLogEvent read FOnLog write FOnLog;
    { for programs with their own loop }
    property OnSocketOpen: TMqttSocketEvent read FOnSocketOpen
      write FOnSocketOpen;
    property OnSocketClose: TMqttSocketEvent read FOnSocketClose
      write FOnSocketClose;
    property OnSocketRegisterWrite: TMqttSocketEvent
      read FOnSocketRegisterWrite write FOnSocketRegisterWrite;
    property OnSocketUnregisterWrite: TMqttSocketEvent
      read FOnSocketUnregisterWrite write FOnSocketUnregisterWrite;
  end;

  { ---- without a client of one's own ---- }

  TMqttSimpleMessage = record
    Topic: string;
    Payload: RawByteString;
    QoS: Integer;
    Retain: Boolean;
  end;
  TMqttSimpleMessages = array of TMqttSimpleMessage;

  { how the functions below connect }
  TMqttOptions = record
    Host: string;
    Port: Integer;
    ClientId: string;
    Keepalive: Integer;
    { '' for none }
    Username, Password: string;
    { a will if the topic is not '' }
    Will: TMqttSimpleMessage;
    { TLS, if one of these is set }
    Tls: Boolean;
    TlsContext: TSSLContext;
    CaCerts, CertFile, KeyFile: string;
    TlsInsecure: Boolean;
    Version: Integer;
    Transport: TMqttTransport;
    WebSocketPath: string;
    CleanSession: Boolean;
  end;

function Options(const Host: string = 'localhost'; Port: Integer = 1883):
  TMqttOptions;
{ sends one message or several to a broker and ends the connection }
procedure PublishSingle(const Topic: string; const Payload: RawByteString;
  const Options: TMqttOptions; QoS: Integer = 0; Retain: Boolean = False);
procedure PublishMultiple(const Messages: array of TMqttSimpleMessage;
  const Options: TMqttOptions);
{ waits for Count messages and returns them. Retained False leaves out those
  that the broker had kept }
function SubscribeSimple(const Topics: array of string; Count: Integer;
  const Options: TMqttOptions; QoS: Integer = 0; Retained: Boolean = True):
  TMqttSimpleMessages;
{ calls Event for each message, until Event calls Client.Disconnect }
procedure SubscribeCallback(const Topics: array of string;
  Event: TMqttMessageEvent; const Options: TMqttOptions; QoS: Integer = 0;
  UserData: Pointer = nil);

implementation

uses
  Math, Select, Secrets, WsProtocol;

const
  { how long the client sleeps at once before a new connection }
  TICK = 0.1;
  CLIENT_ID_CHARS: string = '0123456789abcdefghijklmnopqrstuvwxyz'
    + 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

type
  TMessageInfo = class(TInterfacedObject, IMqttMessageInfo)
  private
    FMid, FRc: Integer;
    FPublished: Boolean;
    FCondition: TThrCondition;
    procedure Check;
  public
    constructor Create(AMid: Integer);
    destructor Destroy; override;
    function Mid: Integer;
    function Rc: Integer;
    function WaitForPublish(const Timeout: Double = THR_NONE): Boolean;
    function IsPublished: Boolean;
    procedure SetPublished;
  end;

  TSocketLink = class(TInterfacedObject, IMqttLink)
  protected
    FSocket: TPySocket;
    { a socket with TLS serves one thread at a time. No call waits here }
    FUse: TRTLCriticalSection;
  public
    { takes the socket over }
    constructor Create(ASocket: TPySocket);
    destructor Destroy; override;
    function Recv(Count: SizeInt): RawByteString; virtual;
    function Send(const Data: RawByteString; Start: SizeInt): SizeInt;
      virtual;
    function Pending: SizeInt; virtual;
    function Flush: Boolean; virtual;
    function Handle: Integer;
    procedure Close;
  end;

  { each packet of MQTT goes in a binary message }
  TWebSocketLink = class(TSocketLink)
  private
    FLock: TRTLCriticalSection;
    FProtocol: TWsClientProtocol;
    { what has come; the first FTaken bytes are gone }
    FReceived: RawByteString;
    FTaken: SizeInt;
    { what has to go, from FSent on }
    FOut: RawByteString;
    FSent: SizeInt;
    { the size of the data that a call of Send began to send }
    FOwed: SizeInt;
    FEnded: Boolean;
    procedure Handshake(const AHeaders: TWsHeaders; const Timeout: Double);
    procedure TakeWrites;
    procedure TakeEvents;
    { with FLock held }
    function SendOut: Boolean;
  public
    constructor Create(ASocket: TPySocket; const AHost: string;
      APort: Integer; ASecure: Boolean; const APath: string;
      const AHeaders: TWsHeaders; const Timeout: Double);
    destructor Destroy; override;
    function Recv(Count: SizeInt): RawByteString; override;
    function Send(const Data: RawByteString; Start: SizeInt): SizeInt;
      override;
    function Pending: SizeInt; override;
    function Flush: Boolean; override;
  end;

function Seconds: Double;
begin
  Result := SocketX.MonotonicNs / Double(1e9);
end;

function InfoObject(const Info: IMqttMessageInfo): TMessageInfo;
begin
  Result := Info as TMessageInfo;
end;

{ ---- TMessageInfo ---- }

constructor TMessageInfo.Create(AMid: Integer);
begin
  inherited Create;
  FMid := AMid;
  FCondition := TThrCondition.Create;
end;

destructor TMessageInfo.Destroy;
begin
  FCondition.Free;
  inherited Destroy;
end;

function TMessageInfo.Mid: Integer;
begin
  Result := FMid;
end;

function TMessageInfo.Rc: Integer;
begin
  Result := FRc;
end;

procedure TMessageInfo.SetPublished;
begin
  FCondition.Acquire;
  FPublished := True;
  FCondition.NotifyAll;
  FCondition.Release;
end;

procedure TMessageInfo.Check;
begin
  if FRc = MQTT_ERR_QUEUE_SIZE then
    raise EPyValueError.Create(
      'Message is not queued due to ERR_QUEUE_SIZE');
  if FRc > 0 then
    raise EPyRuntimeError.Create('Message publish failed: '
      + MqttTypes.ErrorString(FRc));
end;

function TMessageInfo.WaitForPublish(const Timeout: Double): Boolean;
var
  Deadline, Left: Double;
begin
  Check;
  Deadline := 0;
  if Timeout <> THR_NONE then
    Deadline := Seconds + Timeout;
  FCondition.Acquire;
  try
    while not FPublished do
      if Timeout = THR_NONE then
        FCondition.Wait
      else
      begin
        Left := Deadline - Seconds;
        if Left <= 0 then
          Break;
        FCondition.Wait(Left);
      end;
    Result := FPublished;
  finally
    FCondition.Release;
  end;
  Check;
end;

function TMessageInfo.IsPublished: Boolean;
begin
  Check;
  FCondition.Acquire;
  Result := FPublished;
  FCondition.Release;
end;

{ ---- TSocketLink ---- }

constructor TSocketLink.Create(ASocket: TPySocket);
begin
  inherited Create;
  FSocket := ASocket;
  InitCriticalSection(FUse);
end;

destructor TSocketLink.Destroy;
begin
  FSocket.Free;
  DoneCriticalSection(FUse);
  inherited Destroy;
end;

function TSocketLink.Recv(Count: SizeInt): RawByteString;
begin
  EnterCriticalSection(FUse);
  try
    Result := FSocket.RecvStr(Count);
  finally
    LeaveCriticalSection(FUse);
  end;
end;

function TSocketLink.Send(const Data: RawByteString; Start: SizeInt):
  SizeInt;
begin
  EnterCriticalSection(FUse);
  try
    Result := FSocket.SendBuf(PByte(Data) + Start, Length(Data) - Start);
  finally
    LeaveCriticalSection(FUse);
  end;
end;

function TSocketLink.Pending: SizeInt;
begin
  Result := 0;
  if not (FSocket is TSSLSocket) then
    Exit;
  EnterCriticalSection(FUse);
  try
    { it may have been closed by another thread }
    if FSocket.Fileno >= 0 then
      Result := TSSLSocket(FSocket).Pending;
  finally
    LeaveCriticalSection(FUse);
  end;
end;

function TSocketLink.Flush: Boolean;
begin
  Result := True;
end;

function TSocketLink.Handle: Integer;
begin
  Result := FSocket.Fileno;
end;

procedure TSocketLink.Close;
begin
  EnterCriticalSection(FUse);
  try
    FSocket.Close;
  finally
    LeaveCriticalSection(FUse);
  end;
end;

{ ---- TWebSocketLink ---- }

constructor TWebSocketLink.Create(ASocket: TPySocket; const AHost: string;
  APort: Integer; ASecure: Boolean; const APath: string;
  const AHeaders: TWsHeaders; const Timeout: Double);
var
  Uri: TWsURI;
  Mark, DefaultPort: Integer;
  Origin: string;
begin
  inherited Create(ASocket);
  InitCriticalSection(FLock);
  Uri := Default(TWsURI);
  Uri.Secure := ASecure;
  Uri.Host := AHost;
  Uri.Port := APort;
  Uri.Path := APath;
  Mark := System.Pos('?', APath);
  if Mark > 0 then
  begin
    Uri.Path := Copy(APath, 1, Mark - 1);
    Uri.Query := Copy(APath, Mark + 1, MaxInt);
  end;
  FProtocol := TWsClientProtocol.Create(Uri);
  FProtocol.MaxMessageSize := -1;
  FProtocol.AvailableSubprotocols := ['mqtt'];
  Origin := 'http://';
  DefaultPort := 80;
  if ASecure then
  begin
    Origin := 'https://';
    DefaultPort := 443;
  end;
  Origin := Origin + AHost;
  if APort <> DefaultPort then
    Origin := Origin + ':' + IntToStr(APort);
  FProtocol.Origin := Origin;
  Handshake(AHeaders, Timeout);
end;

destructor TWebSocketLink.Destroy;
begin
  FProtocol.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TWebSocketLink.Handshake(const AHeaders: TWsHeaders;
  const Timeout: Double);
var
  Request: TWsRequest;
  Name, Value, Data: string;
  Deadline: Double;
begin
  Request := FProtocol.MakeRequest;
  for Name in AHeaders.Keys do
  begin
    Request.Headers.Delete(Name);
    for Value in AHeaders.GetAll(Name) do
      Request.Headers.Add(Name, Value);
  end;
  FProtocol.SendRequest(Request);
  TakeWrites;
  FSocket.SetTimeout(Timeout);
  FSocket.SendAllStr(FOut);
  FOut := '';
  Deadline := Seconds + Timeout;
  while (FProtocol.State = wsConnecting) and (FProtocol.HandshakeExc = nil)
  do
  begin
    if Seconds > Deadline then
      raise EPyTimeoutError.Create('WebSocket handshake timed out');
    Data := FSocket.RecvStr(4096);
    if Data = '' then
      FProtocol.ReceiveEof
    else
      FProtocol.ReceiveData(Data);
  end;
  if FProtocol.HandshakeExc <> nil then
    raise EPyConnectionError.Create('WebSocket handshake error, '
      + FProtocol.HandshakeExc.Message);
  { a message may have come right behind the answer }
  TakeEvents;
end;

procedure TWebSocketLink.TakeWrites;
var
  Part: RawByteString;
begin
  for Part in FProtocol.DataToSend do
    FOut := FOut + Part;
end;

procedure TWebSocketLink.TakeEvents;
var
  Event: TWsEvent;
begin
  for Event in FProtocol.EventsReceived do
    if (Event.Kind = ekFrame)
      and (Event.Frame.Opcode in [OP_BINARY, OP_CONT]) then
    begin
      Delete(FReceived, 1, FTaken);
      FTaken := 0;
      FReceived := FReceived + Event.Frame.Data;
    end;
  if FProtocol.State in [wsClosing, wsClosed] then
    FEnded := True;
end;

function TWebSocketLink.SendOut: Boolean;
begin
  while FSent < Length(FOut) do
    try
      Inc(FSent, inherited Send(FOut, FSent));
    except
      on EPyBlockingIOError do
        Exit(False);
      on ESSLWantReadError do
        Exit(False);
      on ESSLWantWriteError do
        Exit(False);
    end;
  FOut := '';
  FSent := 0;
  Result := True;
end;

function TWebSocketLink.Recv(Count: SizeInt): RawByteString;
var
  Data: RawByteString;
begin
  while FTaken = Length(FReceived) do
  begin
    if FEnded then
      Exit('');
    Data := inherited Recv(65536);
    EnterCriticalSection(FLock);
    try
      if Data = '' then
        FEnded := True
      else
      begin
        FProtocol.ReceiveData(Data);
        TakeEvents;
        { the answer to a ping, or to the end }
        TakeWrites;
        SendOut;
      end;
    finally
      LeaveCriticalSection(FLock);
    end;
  end;
  Result := Copy(FReceived, FTaken + 1, Count);
  Inc(FTaken, Length(Result));
end;

function TWebSocketLink.Send(const Data: RawByteString; Start: SizeInt):
  SizeInt;
begin
  Result := 0;
  EnterCriticalSection(FLock);
  try
    if FOwed = 0 then
    begin
      if FProtocol.State <> wsOpen then
        raise EPyConnectionError.Create('The WebSocket is closed');
      FOwed := Length(Data) - Start;
      FProtocol.SendBinary(Copy(Data, Start + 1, FOwed));
      TakeWrites;
    end;
    if SendOut then
    begin
      Result := FOwed;
      FOwed := 0;
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TWebSocketLink.Pending: SizeInt;
begin
  Result := Length(FReceived) - FTaken + inherited Pending;
end;

function TWebSocketLink.Flush: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := SendOut;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

{ ---- TMqttClient.TStore ---- }

destructor TMqttClient.TStore.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TMqttClient.TStore.Add(Message: TStoredMessage);
var
  Bucket: Integer;
begin
  Bucket := Message.Mid and 255;
  Message.NextInBucket := FBuckets[Bucket];
  FBuckets[Bucket] := Message;
  Message.Previous := FLast;
  Message.Next := nil;
  if FLast = nil then
    FFirst := Message
  else
    FLast.Next := Message;
  FLast := Message;
  Inc(FCount);
end;

function TMqttClient.TStore.Find(Mid: Integer): TStoredMessage;
begin
  Result := FBuckets[Mid and 255];
  while (Result <> nil) and (Result.Mid <> Mid) do
    Result := Result.NextInBucket;
end;

procedure TMqttClient.TStore.Take(Message: TStoredMessage);
var
  Bucket: Integer;
  Other: TStoredMessage;
begin
  Bucket := Message.Mid and 255;
  Other := FBuckets[Bucket];
  if Other = Message then
    FBuckets[Bucket] := Message.NextInBucket
  else
  begin
    while Other.NextInBucket <> Message do
      Other := Other.NextInBucket;
    Other.NextInBucket := Message.NextInBucket;
  end;
  if Message.Previous = nil then
    FFirst := Message.Next
  else
    Message.Previous.Next := Message.Next;
  if Message.Next = nil then
    FLast := Message.Previous
  else
    Message.Next.Previous := Message.Previous;
  Dec(FCount);
end;

procedure TMqttClient.TStore.Clear;
var
  Message: TStoredMessage;
begin
  while FFirst <> nil do
  begin
    Message := FFirst;
    Take(Message);
    Message.Free;
  end;
end;

{ ---- TMqttClient: settings ---- }

{ 22 letters and digits }
function RandomClientId: string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to 22 do
    Result := Result + CLIENT_ID_CHARS[Secrets.RandBelow(62) + 1];
end;

constructor TMqttClient.Create(const AClientId: string; AVersion: Integer;
  ACleanSession: Boolean; ATransport: TMqttTransport);
begin
  inherited Create;
  InitCriticalSection(FStateLock);
  InitCriticalSection(FOutLock);
  InitCriticalSection(FMessageLock);
  InitCriticalSection(FFilterLock);
  FCallbackLock := TThrLock.Create;
  FOutMessages := TStore.Create;
  FInMessages := TStore.Create;
  FMatcher := TMqttMatcher.Create(True);
  if not (AVersion in [MQTT_V31, MQTT_V311, MQTT_V5]) then
    raise EPyValueError.CreateFmt('There is no version %d of the protocol',
      [AVersion]);
  if not ACleanSession and (AVersion = MQTT_V5) then
    raise EPyValueError.Create('Clean session is not used for MQTT 5.0');
  if not ACleanSession and (AClientId = '') then
    raise EPyValueError.Create(
      'A client id must be provided if clean session is False.');
  FClientId := AClientId;
  if (AClientId = '') and (AVersion = MQTT_V31) then
    FClientId := RandomClientId;
  FVersion := AVersion;
  FCleanSession := ACleanSession;
  FTransport := ATransport;
  FReconnectOnFailure := True;
  FFirstConnect := True;
  FPort := 1883;
  FKeepalive := 60;
  FConnectTimeout := 5;
  FMaxInflight := 20;
  FReconnectMin := 1;
  FReconnectMax := 120;
  FWebSocketPath := '/mqtt';
  MarkTimes(True, True);
end;

destructor TMqttClient.Destroy;
begin
  FAbandon := True;
  StopThread;
  FOnSocketClose := nil;
  FOnSocketUnregisterWrite := nil;
  FOnLog := nil;
  if FCallbackLock <> nil then
    CloseLink;
  ClosePair;
  ClearOut;
  FOutMessages.Free;
  FInMessages.Free;
  FMatcher.Free;
  FCallbackLock.Free;
  FConnectProps.Free;
  FWillProps.Free;
  if FOwnsContext then
    FTlsContext.Free;
  DoneCriticalSection(FFilterLock);
  DoneCriticalSection(FMessageLock);
  DoneCriticalSection(FOutLock);
  DoneCriticalSection(FStateLock);
  inherited Destroy;
end;

function TMqttClient.IsClosed: Boolean;
begin
  Result := (FState = msNew) or ((FState in [msDisconnecting,
    msDisconnected]) and (GetLink = nil));
end;

procedure TMqttClient.NeedClosed(const What: string);
begin
  if not IsClosed then
    raise EPyRuntimeError.CreateFmt(
      'updating %s on established connection is not supported', [What]);
end;

procedure TMqttClient.SetHost(const Value: string);
begin
  NeedClosed('host');
  if Value = '' then
    raise EPyValueError.Create('Invalid host.');
  FHost := Value;
end;

procedure TMqttClient.SetPort(Value: Integer);
begin
  NeedClosed('port');
  if Value <= 0 then
    raise EPyValueError.Create('Invalid port number.');
  FPort := Value;
end;

procedure TMqttClient.SetKeepalive(Value: Integer);
begin
  NeedClosed('keepalive');
  if (Value < 0) or (Value > 65535) then
    raise EPyValueError.Create('Keepalive must be in the range 0-65535.');
  FKeepalive := Value;
end;

procedure TMqttClient.SetTransport(Value: TMqttTransport);
begin
  NeedClosed('transport');
  FTransport := Value;
end;

procedure TMqttClient.SetConnectTimeout(const Value: Double);
begin
  NeedClosed('connect_timeout');
  if Value <= 0 then
    raise EPyValueError.Create('timeout must be a positive number');
  FConnectTimeout := Value;
end;

procedure TMqttClient.SetMaxInflight(Value: Integer);
begin
  NeedClosed('max_inflight_messages');
  if Value < 0 then
    raise EPyValueError.Create('Invalid inflight.');
  FMaxInflight := Value;
end;

procedure TMqttClient.SetMaxQueued(Value: Integer);
begin
  NeedClosed('max_queued_messages');
  if Value < 0 then
    raise EPyValueError.Create('Invalid queue size.');
  FMaxQueued := Value;
end;

procedure TMqttClient.UsernamePwSet(const AUsername: string);
begin
  FHasUsername := True;
  FUsername := AUsername;
  FHasPassword := False;
  FPassword := '';
end;

procedure TMqttClient.UsernamePwSet(const AUsername, APassword: string);
begin
  UsernamePwSet(AUsername);
  FHasPassword := True;
  FPassword := APassword;
end;

procedure TMqttClient.UsernamePwClear;
begin
  UsernamePwSet('');
  FHasUsername := False;
end;

procedure CheckQoS(QoS: Integer);
begin
  if (QoS < 0) or (QoS > 2) then
    raise EPyValueError.Create('Invalid QoS level.');
end;

procedure TMqttClient.WillSet(const Topic: string;
  const Payload: RawByteString; QoS: Integer; Retain: Boolean;
  Props: TMqttProperties);
begin
  if Topic = '' then
    raise EPyValueError.Create('Invalid topic.');
  CheckQoS(QoS);
  FreeAndNil(FWillProps);
  if Props <> nil then
    FWillProps := Props.Clone;
  FHasWill := True;
  FWillTopic := Topic;
  FWillPayload := Payload;
  FWillQoS := QoS;
  FWillRetain := Retain;
end;

procedure TMqttClient.WillClear;
begin
  FHasWill := False;
  FWillTopic := '';
  FWillPayload := '';
  FWillQoS := 0;
  FWillRetain := False;
  FreeAndNil(FWillProps);
end;

procedure TMqttClient.TlsSet(const ACaCerts, ACertFile, AKeyFile,
  AKeyPassword: string);
var
  Context: TSSLContext;
begin
  Context := TSSLContext.Create(PROTOCOL_TLS_CLIENT);
  try
    if (ACertFile <> '') and (AKeyPassword <> '') then
      Context.LoadCertChain(ACertFile, AKeyFile, AKeyPassword)
    else if ACertFile <> '' then
      Context.LoadCertChain(ACertFile, AKeyFile);
    if ACaCerts <> '' then
      Context.LoadVerifyLocations(ACaCerts)
    else
      Context.LoadDefaultCerts;
    TlsSetContext(Context);
    FOwnsContext := True;
  except
    Context.Free;
    raise;
  end;
end;

procedure TMqttClient.TlsSetContext(AContext: TSSLContext);
begin
  if FTlsContext <> nil then
    raise EPyValueError.Create('SSL/TLS has already been configured.');
  FOwnsContext := AContext = nil;
  if AContext = nil then
    AContext := Ssl.CreateDefaultContext;
  FTlsContext := AContext;
end;

procedure TMqttClient.TlsInsecureSet(Value: Boolean);
begin
  if FTlsContext = nil then
    raise EPyValueError.Create(
      'Must configure SSL context before using tls_insecure_set.');
  FTlsContext.CheckHostname := not Value;
end;

procedure TMqttClient.WsSetOptions(const APath: string);
begin
  FWebSocketPath := APath;
end;

procedure TMqttClient.WsSetOptions(const APath: string;
  const AHeaders: TWsHeaders);
begin
  FWebSocketPath := APath;
  FWebSocketHeaders := AHeaders;
end;

procedure TMqttClient.ReconnectDelaySet(const Min, Max: Double);
begin
  EnterCriticalSection(FStateLock);
  FReconnectMin := Min;
  FReconnectMax := Max;
  FReconnectDelay := 0;
  LeaveCriticalSection(FStateLock);
end;

procedure TMqttClient.EnableLogger(ALogger: TLogLogger);
begin
  if (ALogger = nil) and (FLogger = nil) then
    ALogger := Logging.LogGetLogger('mqtt');
  if ALogger <> nil then
    FLogger := ALogger;
end;

procedure TMqttClient.DisableLogger;
begin
  FLogger := nil;
end;

{ ---- TMqttClient: events and logs ---- }

procedure TMqttClient.Log(Level: Integer; const Fmt: string;
  const Args: array of const);
var
  Text: string;
begin
  if not Assigned(FOnLog) and (FLogger = nil) then
    Exit;
  Text := SysUtils.Format(Fmt, Args);
  if Assigned(FOnLog) then
    try
      FOnLog(Self, Level, Text);
    except
      { an error of a log does not stop the client }
    end;
  if FLogger = nil then
    Exit;
  case Level of
    MQTT_LOG_DEBUG: FLogger.Log(LOG_DEBUG, Text);
    MQTT_LOG_WARNING: FLogger.Log(LOG_WARNING, Text);
    MQTT_LOG_ERR: FLogger.Log(LOG_ERROR, Text);
  else
    FLogger.Log(LOG_INFO, Text);
  end;
end;

function TMqttClient.EventFailed(const Name: string; E: Exception): Boolean;
begin
  Log(MQTT_LOG_ERR, 'Caught exception in %s: %s', [Name, E.Message]);
  Result := FSuppressExceptions;
end;

procedure TMqttClient.EnterCallback;
begin
  if (FCallbackDepth > 0) and (FCallbackThread = GetCurrentThreadId) then
  begin
    Inc(FCallbackDepth);
    Exit;
  end;
  FCallbackLock.Acquire;
  FCallbackThread := GetCurrentThreadId;
  FCallbackDepth := 1;
end;

procedure TMqttClient.LeaveCallback;
begin
  Dec(FCallbackDepth);
  if FCallbackDepth = 0 then
    FCallbackLock.Release;
end;

function TMqttClient.CallbackIdle: Boolean;
begin
  Result := FCallbackLock.Acquire(False);
  if Result then
    FCallbackLock.Release;
end;

procedure TMqttClient.CallClientEvent(Event: TMqttClientEvent;
  const Name: string);
begin
  if not Assigned(Event) then
    Exit;
  EnterCallback;
  try
    Event(Self);
  except
    on E: Exception do
      if not EventFailed(Name, E) then
      begin
        LeaveCallback;
        raise;
      end;
  end;
  LeaveCallback;
end;

procedure TMqttClient.CallSocketEvent(Event: TMqttSocketEvent;
  const Name: string; Handle: Integer);
begin
  if not Assigned(Event) then
    Exit;
  EnterCallback;
  try
    Event(Self, Handle);
  except
    on E: Exception do
      if not EventFailed(Name, E) then
      begin
        LeaveCallback;
        raise;
      end;
  end;
  LeaveCallback;
end;

{ Props, or an empty list that Own keeps }
function PropsOrEmpty(Props: TMqttProperties; PacketType: Byte;
  out Own: TMqttProperties): TMqttProperties;
begin
  Own := nil;
  if Props = nil then
    Own := TMqttProperties.Create(PacketType);
  if Props = nil then
    Result := Own
  else
    Result := Props;
end;

procedure TMqttClient.DoOnConnect(SessionPresent: Boolean;
  const Reason: TMqttReason; Props: TMqttProperties);
var
  Own: TMqttProperties;
begin
  if not Assigned(FOnConnect) then
    Exit;
  Props := PropsOrEmpty(Props, PT_CONNACK, Own);
  EnterCallback;
  try
    try
      FOnConnect(Self, SessionPresent, Reason, Props);
    except
      on E: Exception do
        if not EventFailed('on_connect', E) then
          raise;
    end;
  finally
    LeaveCallback;
    Own.Free;
  end;
end;

procedure TMqttClient.DoOnDisconnect(FromServer: Boolean;
  const Reason: TMqttReason; Props: TMqttProperties);
var
  Own: TMqttProperties;
begin
  if not Assigned(FOnDisconnect) then
    Exit;
  Props := PropsOrEmpty(Props, PT_DISCONNECT, Own);
  EnterCallback;
  try
    try
      FOnDisconnect(Self, FromServer, Reason, Props);
    except
      on E: Exception do
        if not EventFailed('on_disconnect', E) then
          raise;
    end;
  finally
    LeaveCallback;
    Own.Free;
  end;
end;

procedure TMqttClient.DoOnPublish(Mid: Integer; const Reason: TMqttReason;
  Props: TMqttProperties);
var
  Own: TMqttProperties;
begin
  if not Assigned(FOnPublish) then
    Exit;
  Props := PropsOrEmpty(Props, PT_PUBACK, Own);
  EnterCallback;
  try
    try
      FOnPublish(Self, Mid, Reason, Props);
    except
      on E: Exception do
        if not EventFailed('on_publish', E) then
          raise;
    end;
  finally
    LeaveCallback;
    Own.Free;
  end;
end;

procedure TMqttClient.DoOnSubscribe(Event: TMqttSubscribeEvent;
  const Name: string; PacketType: Byte; Mid: Integer;
  const Reasons: TMqttReasons; Props: TMqttProperties);
var
  Own: TMqttProperties;
begin
  if not Assigned(Event) then
    Exit;
  Props := PropsOrEmpty(Props, PacketType, Own);
  EnterCallback;
  try
    try
      Event(Self, Mid, Reasons, Props);
    except
      on E: Exception do
        if not EventFailed(Name, E) then
          raise;
    end;
  finally
    LeaveCallback;
    Own.Free;
  end;
end;

procedure TMqttClient.DoOnMessage(Message: TMqttMessage);
var
  Events: TMessageEvents;
  Event: TMqttMessageEvent;
  Found: TObject;
  Name: string;
begin
  Events := nil;
  Name := 'the event of a topic filter';
  { a topic that is no UTF-8 fits no filter }
  if MqttTypes.IsUtf8(Message.Topic) then
  begin
    EnterCriticalSection(FFilterLock);
    try
      for Found in FMatcher.Match(Message.Topic) do
        Insert(TFilter(Found).Event, Events, Length(Events));
    finally
      LeaveCriticalSection(FFilterLock);
    end;
  end;
  if (Events = nil) and Assigned(FOnMessage) then
  begin
    Events := [FOnMessage];
    Name := 'on_message';
  end;
  for Event in Events do
  begin
    EnterCallback;
    try
      try
        Event(Self, Message);
      except
        on E: Exception do
          if not EventFailed(Name, E) then
            raise;
      end;
    finally
      LeaveCallback;
    end;
  end;
end;

procedure TMqttClient.MessageCallbackAdd(const Sub: string;
  Event: TMqttMessageEvent);
var
  Filter: TFilter;
begin
  if not Assigned(Event) or (Sub = '') then
    raise EPyValueError.Create('sub and callback must both be defined.');
  Filter := TFilter.Create;
  Filter.Event := Event;
  EnterCriticalSection(FFilterLock);
  try
    FMatcher.Add(Sub, Filter);
  finally
    LeaveCriticalSection(FFilterLock);
  end;
end;

procedure TMqttClient.MessageCallbackRemove(const Sub: string);
begin
  EnterCriticalSection(FFilterLock);
  try
    FMatcher.Remove(Sub);
  finally
    LeaveCriticalSection(FFilterLock);
  end;
end;

{ ---- TMqttClient: connection ---- }

function TMqttClient.GetLink: IMqttLink;
begin
  EnterCriticalSection(FStateLock);
  Result := FLink;
  LeaveCriticalSection(FStateLock);
end;

procedure TMqttClient.SetLink(const ALink: IMqttLink);
var
  Old: IMqttLink;
begin
  { the old one ends outside of the lock }
  EnterCriticalSection(FStateLock);
  Old := FLink;
  FLink := ALink;
  LeaveCriticalSection(FStateLock);
  Old := nil;
end;

procedure TMqttClient.CloseLink;
var
  Link: IMqttLink;
begin
  EnterCriticalSection(FStateLock);
  Link := FLink;
  FLink := nil;
  LeaveCriticalSection(FStateLock);
  if Link = nil then
    Exit;
  try
    UnregisterWrite(Link.Handle);
    CallSocketEvent(FOnSocketClose, 'on_socket_close', Link.Handle);
  finally
    Link.Close;
  end;
end;

procedure TMqttClient.NeedPair;
begin
  if FWakeRead <> nil then
    Exit;
  SocketX.SocketPair(FWakeRead, FWakeWrite);
  FWakeRead.SetBlocking(False);
  FWakeWrite.SetBlocking(False);
end;

procedure TMqttClient.ClosePair;
begin
  FreeAndNil(FWakeRead);
  FreeAndNil(FWakeWrite);
end;

procedure TMqttClient.Wake;
begin
  if FWakeWrite <> nil then
    try
      FWakeWrite.SendStr('0');
    except
      on EPyBlockingIOError do
        { enough is there to wake the loop };
    end;
end;

procedure TMqttClient.RegisterWrite;
var
  Link: IMqttLink;
begin
  Link := GetLink;
  if (Link = nil) or FRegisteredWrite then
    Exit;
  FRegisteredWrite := True;
  CallSocketEvent(FOnSocketRegisterWrite, 'on_socket_register_write',
    Link.Handle);
end;

procedure TMqttClient.UnregisterWrite(Handle: Integer);
begin
  if not FRegisteredWrite then
    Exit;
  FRegisteredWrite := False;
  CallSocketEvent(FOnSocketUnregisterWrite, 'on_socket_unregister_write',
    Handle);
end;

procedure TMqttClient.MarkTimes(Incoming, Outgoing: Boolean);
var
  Now: Double;
begin
  Now := Seconds;
  EnterCriticalSection(FStateLock);
  if Incoming then
    FLastIn := Now;
  if Outgoing then
    FLastOut := Now;
  LeaveCriticalSection(FStateLock);
end;

function TMqttClient.CreateLink: IMqttLink;
var
  Sock, Plain: TPySocket;
begin
  if FTransport = mtUnix then
  begin
    {$IFDEF UNIX}
    Sock := TPySocket.Create(AF_UNIX, SOCK_STREAM);
    try
      Sock.SetTimeout(FConnectTimeout);
      Sock.Connect(SocketX.UnixAddr(FHost));
    except
      Sock.Free;
      raise;
    end;
    {$ELSE}
    raise EPyValueError.Create('"unix" transport not supported');
    {$ENDIF}
  end
  else if (FBindAddress = '') and (FBindPort = 0) then
    Sock := SocketX.CreateConnection(FHost, FPort, FConnectTimeout)
  else
    Sock := SocketX.CreateConnectionFrom(FHost, FPort,
      SocketX.InetAddr(FBindAddress, FBindPort), FConnectTimeout);
  if FTlsContext <> nil then
  begin
    Plain := Sock;
    try
      Sock := FTlsContext.WrapSocket(Plain, False, FHost, False);
    finally
      Plain.Free;
    end;
    try
      Sock.SetTimeout(FConnectTimeout);
      (Sock as TSSLSocket).DoHandshake;
    except
      Sock.Free;
      raise;
    end;
  end;
  { a link frees the socket, also if its Create fails }
  if FTransport = mtWebSockets then
    Result := TWebSocketLink.Create(Sock, FHost, FPort, FTlsContext <> nil,
      FWebSocketPath, FWebSocketHeaders, FConnectTimeout)
  else
    Result := TSocketLink.Create(Sock);
  Sock.SetBlocking(False);
end;

function TMqttClient.Connect(const AHost: string; APort,
  AKeepalive: Integer; Props: TMqttProperties; ACleanStart: TMqttCleanStart;
  const ABindAddress: string; ABindPort: Integer): Integer;
begin
  if FVersion = MQTT_V5 then
    FFirstConnect := True
  else
  begin
    if ACleanStart <> csFirstOnly then
      raise EPyValueError.Create('Clean start only applies to MQTT V5');
    if Props <> nil then
      raise EPyValueError.Create('Properties only apply to MQTT V5');
  end;
  FConnecting := True;
  try
    ConnectAsync(AHost, APort, AKeepalive, Props, ACleanStart, ABindAddress,
      ABindPort);
    Result := Reconnect;
  finally
    FConnecting := False;
  end;
end;

procedure TMqttClient.ConnectAsync(const AHost: string; APort,
  AKeepalive: Integer; Props: TMqttProperties; ACleanStart: TMqttCleanStart;
  const ABindAddress: string; ABindPort: Integer);
begin
  if ABindPort < 0 then
    raise EPyValueError.Create('Invalid bind port number.');
  CloseLink;
  FState := msNew;
  Host := AHost;
  Port := APort;
  Keepalive := AKeepalive;
  FBindAddress := ABindAddress;
  FBindPort := ABindPort;
  FCleanStart := ACleanStart;
  FreeAndNil(FConnectProps);
  if Props <> nil then
    FConnectProps := Props.Clone;
  FState := msConnectAsync;
end;

function TMqttClient.ConnectSrv(const Domain: string; AKeepalive: Integer;
  Props: TMqttProperties; ACleanStart: TMqttCleanStart;
  Resolver: TDnsResolver): Integer;
var
  Own: TDnsResolver;
  Answer: TDnsAnswer;
  Name, Target: string;
  Fields: TStringArray;
  Servers: array of TStringArray;
  I, J: Integer;
begin
  if FTlsContext <> nil then
    Name := '_secure-mqtt._tcp.' + Domain
  else
    Name := '_mqtt._tcp.' + Domain;
  Own := nil;
  if Resolver = nil then
  begin
    Own := TDnsResolver.Create;
    Resolver := Own;
  end;
  try
    try
      Answer := Resolver.Resolve(Name, 'SRV');
    except
      on E: EDnsError do
        raise EPyValueError.CreateFmt('No answer/NXDOMAIN for SRV in %s',
          [Domain]);
    end;
  finally
    Own.Free;
  end;
  { priority, weight, port, target; the lowest priority first, and those
    of the same one with the greatest weight first }
  Servers := nil;
  for I := 0 to High(Answer.Records) do
  begin
    Fields := Dns.RecordFields(Answer.Records[I]);
    J := 0;
    while (J < Length(Servers)) and ((StrToInt(Servers[J][0]) <
      StrToInt(Fields[0])) or ((StrToInt(Servers[J][0]) =
      StrToInt(Fields[0])) and (StrToInt(Servers[J][1]) >=
      StrToInt(Fields[1])))) do
      Inc(J);
    Insert(Fields, Servers, J);
  end;
  for I := 0 to High(Servers) do
  begin
    Target := Servers[I][3];
    if Target.EndsWith('.') then
      SetLength(Target, Length(Target) - 1);
    try
      Exit(Connect(Target, StrToInt(Servers[I][2]), AKeepalive, Props,
        ACleanStart));
    except
      on E: EPyOSError do
        Log(MQTT_LOG_DEBUG, 'No connection to %s: %s', [Target, E.Message]);
    end;
  end;
  raise EPyValueError.Create('No SRV hosts responded');
end;

procedure TMqttClient.ClearOut;
var
  Packet: TOutPacket;
begin
  EnterCriticalSection(FOutLock);
  try
    while FOutFirst <> nil do
    begin
      Packet := FOutFirst;
      FOutFirst := Packet.Next;
      { nobody will send this message again }
      if Packet.Info <> nil then
      begin
        InfoObject(Packet.Info).FRc := MQTT_ERR_CONN_LOST;
        InfoObject(Packet.Info).SetPublished;
      end;
      Packet.Free;
    end;
    FOutLast := nil;
  finally
    LeaveCriticalSection(FOutLock);
  end;
end;

function TMqttClient.CleanNow: Boolean;
begin
  if FVersion <> MQTT_V5 then
    Exit(FCleanSession);
  case FCleanStart of
    csFirstOnly: Result := FFirstConnect;
    csAlways: Result := True;
  else
    Result := False;
  end;
end;

{ what has to be sent again with a new connection }
procedure TMqttClient.ResetMessages;
var
  Message: TStoredMessage;
  Kept: Integer;
begin
  EnterCriticalSection(FMessageLock);
  try
    FInflight := 0;
    Kept := 0;
    Message := FOutMessages.First;
    while Message <> nil do
    begin
      Inc(Kept);
      if (FMaxInflight > 0) and (Kept > FMaxInflight) then
        Message.State := osQueued
      else if Message.QoS = 1 then
      begin
        if Message.State = osWaitForPuback then
          Message.Dup := True;
        Message.State := osPublish;
      end
      else if CleanNow then
      begin
        if Message.State in [osWaitForPubrec, osWaitForPubcomp,
          osResendPubrel] then
          Message.Dup := True;
        Message.State := osPublish;
      end
      else if Message.State in [osWaitForPubcomp, osResendPubrel] then
        Message.State := osResendPubrel
      else
      begin
        if Message.State = osWaitForPubrec then
          Message.Dup := True;
        Message.State := osPublish;
      end;
      Message := Message.Next;
    end;
    if CleanNow then
      FInMessages.Clear;
  finally
    LeaveCriticalSection(FMessageLock);
  end;
end;

function TMqttClient.Reconnect: Integer;
var
  Link: IMqttLink;
begin
  if FHost = '' then
    raise EPyValueError.Create('Invalid host.');
  FConnecting := True;
  try
    FIn := Default(TInPacket);
    FPingTime := 0;
    FState := msConnecting;
    CloseLink;
    ClearOut;
    MarkTimes(True, True);
    ResetMessages;
    CallClientEvent(FOnPreConnect, 'on_pre_connect');
    Link := CreateLink;
    FRegisteredWrite := False;
    SetLink(Link);
  finally
    FConnecting := False;
  end;
  CallSocketEvent(FOnSocketOpen, 'on_socket_open', Link.Handle);
  Result := EnqueueConnect;
  if Result = MQTT_ERR_SUCCESS then
    Result := FlushOut;
end;

function TMqttClient.IsConnected: Boolean;
begin
  Result := FState = msConnected;
end;

function TMqttClient.SocketHandle: Integer;
var
  Link: IMqttLink;
begin
  Link := GetLink;
  if Link = nil then
    Result := -1
  else
    Result := Link.Handle;
end;

{ ---- TMqttClient: packets that go out ---- }

function TMqttClient.NextMid: Integer;
begin
  EnterCriticalSection(FStateLock);
  FLastMid := FLastMid mod 65535 + 1;
  Result := FLastMid;
  LeaveCriticalSection(FStateLock);
end;

function PropsText(Props: TMqttProperties): string;
begin
  if Props = nil then
    Result := 'None'
  else
    Result := Props.Text;
end;

function TMqttClient.PackProps(Props: TMqttProperties): RawByteString;
begin
  if FVersion <> MQTT_V5 then
    Result := ''
  else if Props = nil then
    Result := #0
  else
    Result := Props.Pack;
end;

function TMqttClient.Enqueue(Command: Byte; const Body: RawByteString;
  Mid, QoS: Integer; const Info: IMqttMessageInfo): Integer;
var
  Packet: TOutPacket;
  Head: RawByteString;
begin
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  Head := Chr(Command) + MqttTypes.PackLength(Length(Body));
  Packet := TOutPacket.Create;
  Packet.Command := Command;
  Packet.Data := Head + Body;
  Packet.Mid := Mid;
  Packet.QoS := QoS;
  Packet.Info := Info;
  EnterCriticalSection(FOutLock);
  if FOutLast = nil then
    FOutFirst := Packet
  else
    FOutLast.Next := Packet;
  FOutLast := Packet;
  LeaveCriticalSection(FOutLock);
  Result := MQTT_ERR_SUCCESS;
end;

function TMqttClient.FlushOut: Integer;
begin
  Wake;
  if not FThreadRunning and not Assigned(FOnSocketRegisterWrite)
    and CallbackIdle then
  begin
    Result := LoopWrite;
    { a loop in a thread may have sent the last packet and ended since the
      packet was queued }
    if Result = MQTT_ERR_NO_CONN then
      Result := MQTT_ERR_SUCCESS;
    Exit;
  end;
  RegisterWrite;
  Result := MQTT_ERR_SUCCESS;
end;

function TMqttClient.EnqueueConnect: Integer;
var
  Flags, Level: Byte;
  Body: RawByteString;
  Text: string;
begin
  Flags := 0;
  if CleanNow then
    Flags := Flags or $02;
  if FHasWill then
    Flags := Flags or $04 or (FWillQoS shl 3) or (Ord(FWillRetain) shl 5);
  if FHasUsername then
    Flags := Flags or $80;
  if FHasUsername and FHasPassword then
    Flags := Flags or $40;
  Level := FVersion;
  if FBridgeMode then
    Level := Level or $80;
  if FVersion = MQTT_V31 then
    Body := MqttTypes.PackText('MQIsdp')
  else
    Body := MqttTypes.PackText('MQTT');
  Body := Body + Chr(Level) + Chr(Flags) + MqttTypes.PackWord(FKeepalive)
    + PackProps(FConnectProps) + MqttTypes.PackText(FClientId);
  if FHasWill then
    Body := Body + PackProps(FWillProps) + MqttTypes.PackText(FWillTopic)
      + MqttTypes.PackText(FWillPayload);
  if FHasUsername then
    Body := Body + MqttTypes.PackText(FUsername);
  if FHasUsername and FHasPassword then
    Body := Body + MqttTypes.PackText(FPassword);
  Text := '';
  if FVersion = MQTT_V5 then
    Text := ' properties=' + PropsText(FConnectProps);
  Log(MQTT_LOG_DEBUG, 'Sending CONNECT (u%d, p%d, wr%d, wq%d, wf%d, c%d, '
    + 'k%d) client_id=%s%s', [(Flags shr 7) and 1, (Flags shr 6) and 1,
    (Flags shr 5) and 1, (Flags shr 3) and 3, (Flags shr 2) and 1,
    (Flags shr 1) and 1, FKeepalive, FClientId, Text]);
  Result := Enqueue(PT_CONNECT shl 4, Body);
end;

function TMqttClient.Disconnect(ReasonValue: Integer;
  Props: TMqttProperties): Integer;
var
  Body: RawByteString;
  Text: string;
begin
  if GetLink = nil then
  begin
    FState := msDisconnected;
    Exit(MQTT_ERR_NO_CONN);
  end;
  Body := '';
  Text := '';
  if FVersion = MQTT_V5 then
  begin
    Text := ' reasonCode=None';
    if ReasonValue >= 0 then
      Text := ' reasonCode=' + MqttTypes.ReasonCode(PT_DISCONNECT,
        ReasonValue).Name;
    Text := Text + ' properties=' + PropsText(Props);
    if (ReasonValue >= 0) or (Props <> nil) then
      Body := Chr(Max(ReasonValue, 0));
    if Props <> nil then
      Body := Body + Props.Pack;
  end;
  FState := msDisconnecting;
  Log(MQTT_LOG_DEBUG, 'Sending DISCONNECT%s', [Text]);
  Result := Enqueue(PT_DISCONNECT shl 4, Body);
  if Result = MQTT_ERR_SUCCESS then
    Result := FlushOut;
end;

function TMqttClient.EnqueuePublish(Message: TMqttMessage;
  const PackedProps: RawByteString; const Info: IMqttMessageInfo): Integer;
var
  Body: RawByteString;
  Text: string;
begin
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  Text := '';
  if FVersion = MQTT_V5 then
    Text := ', properties=' + PropsText(Message.Properties);
  if Message.Payload = '' then
    Text := Text + ' (NULL payload)'
  else
    Text := Text + SysUtils.Format(', ... (%d bytes)',
      [Length(Message.Payload)]);
  Log(MQTT_LOG_DEBUG, 'Sending PUBLISH (d%d, q%d, r%d, m%d), ''%s''%s',
    [Ord(Message.Dup), Message.QoS, Ord(Message.Retain), Message.Mid,
    Message.Topic, Text]);
  Body := MqttTypes.PackText(Message.Topic);
  if Message.QoS > 0 then
    Body := Body + MqttTypes.PackWord(Message.Mid);
  Body := Body + PackedProps + Message.Payload;
  Result := Enqueue((PT_PUBLISH shl 4) or (Ord(Message.Dup) shl 3)
    or (Message.QoS shl 1) or Ord(Message.Retain), Body, Message.Mid,
    Message.QoS, Info);
end;

function TMqttClient.Publish(const Topic: string;
  const Payload: RawByteString; QoS: Integer; Retain: Boolean;
  Props: TMqttProperties): IMqttMessageInfo;
var
  Message: TStoredMessage;
  PackedProps: RawByteString;
  Info: TMessageInfo;
  Stored: Boolean;
  Rc: Integer;
begin
  if (FVersion <> MQTT_V5) and (Topic = '') then
    raise EPyValueError.Create('Invalid topic.');
  if (Pos('+', Topic) > 0) or (Pos('#', Topic) > 0) then
    raise EPyValueError.Create('Publish topic cannot contain wildcards.');
  if Length(Topic) > 65535 then
    raise EPyValueError.Create('Publish topic is too long.');
  CheckQoS(QoS);
  PackedProps := PackProps(Props);
  { the longest head: the topic with its length, and the number }
  if Length(Payload) + Length(Topic) + 4 + Length(PackedProps) >
    MQTT_MAX_LENGTH then
    raise EPyValueError.Create('Payload too large.');
  Info := TMessageInfo.Create(NextMid);
  Result := Info;
  Stored := False;
  Rc := MQTT_ERR_SUCCESS;
  Message := TStoredMessage.Create;
  try
    Message.Mid := Info.FMid;
    Message.Topic := Topic;
    Message.Payload := Payload;
    Message.QoS := QoS;
    Message.Retain := Retain;
    if Props <> nil then
      Message.Properties := Props.Clone;
    if QoS = 0 then
      Rc := EnqueuePublish(Message, PackedProps, Result)
    else
    begin
      Message.Info := Result;
      EnterCriticalSection(FMessageLock);
      try
        if ((FMaxQueued > 0) and (FOutMessages.Count >= FMaxQueued))
          or (FOutMessages.Find(Message.Mid) <> nil) then
        begin
          Info.FRc := MQTT_ERR_QUEUE_SIZE;
          Exit;
        end;
        FOutMessages.Add(Message);
        Stored := True;
        if (FMaxInflight > 0) and (FInflight >= FMaxInflight) then
        begin
          Message.State := osQueued;
          Exit;
        end;
        Rc := EnqueueStored(Message);
        { it goes out with the next connection }
        if Rc = MQTT_ERR_NO_CONN then
          Info.FRc := Rc;
      finally
        LeaveCriticalSection(FMessageLock);
      end;
    end;
  finally
    if not Stored then
      Message.Free;
  end;
  if Rc = MQTT_ERR_SUCCESS then
    Rc := FlushOut;
  { a message of QoS 0 may have been lost in the meantime }
  if Rc <> MQTT_ERR_SUCCESS then
    Info.FRc := Rc;
end;

{ sends a message of the store; its state tells what to send }
function TMqttClient.EnqueueStored(Message: TStoredMessage): Integer;
begin
  if Message.State = osResendPubrel then
  begin
    Message.State := osWaitForPubcomp;
    Result := EnqueueAck(PT_PUBREL, Message.Mid);
  end
  else
  begin
    if Message.QoS = 1 then
      Message.State := osWaitForPuback
    else
      Message.State := osWaitForPubrec;
    Result := EnqueuePublish(Message, PackProps(Message.Properties), nil);
  end;
  if Result = MQTT_ERR_SUCCESS then
    Inc(FInflight)
  else
    Message.State := osPublish;
end;

function TMqttClient.UpdateInflight: Integer;
var
  Message: TStoredMessage;
begin
  Result := MQTT_ERR_SUCCESS;
  Message := FOutMessages.First;
  while (Message <> nil) and ((FMaxInflight = 0)
    or (FInflight < FMaxInflight)) do
  begin
    if Message.State = osQueued then
    begin
      Result := EnqueueStored(Message);
      if Result <> MQTT_ERR_SUCCESS then
        Exit;
    end;
    Message := Message.Next;
  end;
end;

function TMqttClient.EnqueueAck(Command: Byte; Mid: Integer): Integer;
begin
  Log(MQTT_LOG_DEBUG, 'Sending %s (Mid: %d)',
    [UpperCase(MqttTypes.PacketName(Command)), Mid]);
  { a bit that the standard wants for this packet }
  Result := Enqueue((Command shl 4) or (Ord(Command = PT_PUBREL) shl 1),
    MqttTypes.PackWord(Mid), Mid, 1);
end;

function TMqttClient.Ack(Mid, QoS: Integer): Integer;
begin
  Result := MQTT_ERR_SUCCESS;
  if not FManualAck then
    Exit;
  if QoS = 1 then
    Result := EnqueueAck(PT_PUBACK, Mid)
  else if QoS = 2 then
    Result := EnqueueAck(PT_PUBCOMP, Mid)
  else
    Exit;
  if Result = MQTT_ERR_SUCCESS then
    Result := FlushOut;
end;

function TMqttClient.DropOutMessages: TMqttMessages;
var
  Message: TStoredMessage;
  I: Integer;
begin
  Result := nil;
  EnterCriticalSection(FMessageLock);
  try
    SetLength(Result, FOutMessages.Count);
    for I := 0 to High(Result) do
    begin
      Message := FOutMessages.First;
      FOutMessages.Take(Message);
      Result[I] := Message;
    end;
    FInflight := 0;
  finally
    LeaveCriticalSection(FMessageLock);
  end;
end;

procedure CheckFilter(const Topic: string);
var
  I, Start: Integer;
  Bad: Boolean;
begin
  Bad := (Topic = '') or (Length(Topic) > 65535) or (Pos('#/', Topic) > 0);
  { a wildcard stands alone between two slashes }
  Start := 0;
  for I := 1 to Length(Topic) + 1 do
    if (I > Length(Topic)) or (Topic[I] = '/') then
      Start := I
    else if (Topic[I] in ['+', '#']) and ((Start <> I - 1)
      or ((I < Length(Topic)) and (Topic[I + 1] <> '/'))) then
      Bad := True;
  if Bad then
    raise EPyValueError.Create('Invalid subscription filter.');
end;

function TMqttClient.SubscribeTopics(
  const Topics: array of TMqttSubscription; out Mid: Integer;
  Props: TMqttProperties): Integer;
var
  I: Integer;
  Body: RawByteString;
  Text, Part: string;
begin
  Mid := 0;
  if Length(Topics) = 0 then
    raise EPyValueError.Create('Empty topic list');
  Body := PackProps(Props);
  Text := '';
  for I := 0 to High(Topics) do
  begin
    CheckQoS(Topics[I].Options.QoS);
    CheckFilter(Topics[I].Topic);
    Body := Body + MqttTypes.PackText(Topics[I].Topic);
    if FVersion = MQTT_V5 then
    begin
      Body := Body + Chr(Topics[I].Options.Pack);
      Part := Topics[I].Options.Text;
    end
    else
    begin
      Body := Body + Chr(Topics[I].Options.QoS);
      Part := IntToStr(Topics[I].Options.QoS);
    end;
    if I > 0 then
      Text := Text + ', ';
    Text := Text + '(''' + Topics[I].Topic + ''', ' + Part + ')';
  end;
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  Mid := NextMid;
  Log(MQTT_LOG_DEBUG, 'Sending SUBSCRIBE (d0, m%d) [%s]', [Mid, Text]);
  Result := Enqueue((PT_SUBSCRIBE shl 4) or 2, MqttTypes.PackWord(Mid)
    + Body, Mid, 1);
  if Result = MQTT_ERR_SUCCESS then
    Result := FlushOut;
end;

function TMqttClient.Subscribe(const Topic: string; QoS: Integer): Integer;
var
  Mid: Integer;
begin
  Result := Subscribe(Topic, QoS, Mid);
end;

function TMqttClient.Subscribe(const Topic: string; QoS: Integer;
  out Mid: Integer; Props: TMqttProperties): Integer;
begin
  CheckQoS(QoS);
  Result := Subscribe(Topic, MqttTypes.SubscribeOptions(QoS), Mid, Props);
end;

function TMqttClient.Subscribe(const Topic: string;
  const Options: TMqttSubscribeOptions; out Mid: Integer;
  Props: TMqttProperties): Integer;
var
  Item: TMqttSubscription;
begin
  Item.Topic := Topic;
  Item.Options := Options;
  Result := SubscribeTopics([Item], Mid, Props);
end;

function TMqttClient.SubscribeMany(const Topics: array of string;
  QoS: Integer): Integer;
var
  Items: array of TMqttSubscription;
  I, Mid: Integer;
begin
  CheckQoS(QoS);
  Items := nil;
  SetLength(Items, Length(Topics));
  for I := 0 to High(Topics) do
  begin
    Items[I].Topic := Topics[I];
    Items[I].Options := MqttTypes.SubscribeOptions(QoS);
  end;
  Result := SubscribeTopics(Items, Mid, nil);
end;

function TMqttClient.SubscribeMany(const Topics: array of TMqttSubscription;
  out Mid: Integer; Props: TMqttProperties): Integer;
begin
  Result := SubscribeTopics(Topics, Mid, Props);
end;

function TMqttClient.Unsubscribe(const Topic: string): Integer;
var
  Mid: Integer;
begin
  Result := Unsubscribe([Topic], Mid);
end;

function TMqttClient.Unsubscribe(const Topics: array of string;
  out Mid: Integer; Props: TMqttProperties): Integer;
var
  I: Integer;
  Body: RawByteString;
  Text: string;
begin
  Mid := 0;
  if Length(Topics) = 0 then
    raise EPyValueError.Create('Empty topic list');
  Body := PackProps(Props);
  Text := '';
  for I := 0 to High(Topics) do
  begin
    if Topics[I] = '' then
      raise EPyValueError.Create('Invalid topic.');
    Body := Body + MqttTypes.PackText(Topics[I]);
    if I > 0 then
      Text := Text + ', ';
    Text := Text + '''' + Topics[I] + '''';
  end;
  Text := '[' + Text + ']';
  if FVersion = MQTT_V5 then
    Text := PropsText(Props) + ' ' + Text;
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  Mid := NextMid;
  Log(MQTT_LOG_DEBUG, 'Sending UNSUBSCRIBE (d0, m%d) %s', [Mid, Text]);
  Result := Enqueue((PT_UNSUBSCRIBE shl 4) or 2, MqttTypes.PackWord(Mid)
    + Body, Mid, 1);
  if Result = MQTT_ERR_SUCCESS then
    Result := FlushOut;
end;

{ ---- TMqttClient: the loop ---- }

function TMqttClient.WantWrite: Boolean;
begin
  EnterCriticalSection(FOutLock);
  Result := FOutFirst <> nil;
  LeaveCriticalSection(FOutLock);
end;

function TMqttClient.HandleRc(Rc: Integer): Integer;
begin
  { an answer that could not be sent has ended the connection already }
  if GetLink = nil then
    Exit(Rc);
  if Rc <> MQTT_ERR_SUCCESS then
  begin
    CloseLink;
    if FState in [msDisconnecting, msDisconnected] then
    begin
      FState := msDisconnected;
      Rc := MQTT_ERR_SUCCESS;
    end;
    DoOnDisconnect(False, MqttTypes.DisconnectReason(Rc), nil);
  end;
  if Rc = MQTT_ERR_CONN_LOST then
    FState := msConnectionLost;
  Result := Rc;
end;

function TMqttClient.Loop(const Timeout: Double): Integer;
begin
  NeedPair;
  Result := DoLoop(Timeout);
end;

function TMqttClient.DoLoop(const Timeout: Double): Integer;
const
  STATE_NAMES: array[TMqttState] of string = ('MQTT_CS_NEW',
    'MQTT_CS_CONNECT_ASYNC', 'MQTT_CS_CONNECTING', 'MQTT_CS_CONNECTED',
    'MQTT_CS_CONNECTION_LOST', 'MQTT_CS_DISCONNECTING',
    'MQTT_CS_DISCONNECTED');
var
  Link: IMqttLink;
  Wait: Double;
  Handle: Integer;
  Reads, Writes, CanRead, CanWrite, Errors: TFdArray;
  Woken: Boolean;

  function Has(const List: TFdArray; Item: Integer): Boolean;
  var
    I: Integer;
  begin
    for I := 0 to High(List) do
      if List[I] = Item then
        Exit(True);
    Result := False;
  end;

begin
  if Timeout < 0 then
    raise EPyValueError.Create('Invalid timeout.');
  Link := GetLink;
  if Link = nil then
  begin
    if not (FState in [msDisconnecting, msDisconnected]) then
      Log(MQTT_LOG_ERR, 'Client is not connected. Last known Connection '
        + 'State: %s', [STATE_NAMES[FState]]);
    Exit(MQTT_ERR_NO_CONN);
  end;
  Handle := Link.Handle;
  Wait := Timeout;
  if Link.Pending > 0 then
    Wait := 0;
  Reads := [Handle];
  if FWakeRead <> nil then
    Reads := [Handle, FWakeRead.Fileno];
  Writes := nil;
  if WantWrite or not Link.Flush then
    Writes := [Handle];
  try
    Select.SelectFds(Reads, Writes, [], Wait, True, CanRead, CanWrite,
      Errors);
  except
    on E: Exception do
    begin
      { another thread closed the socket }
      if not (FState in [msDisconnecting, msDisconnected]) then
        FState := msConnectionLost;
      Exit(MQTT_ERR_CONN_LOST);
    end;
  end;
  Woken := False;
  if (FWakeRead <> nil) and Has(CanRead, FWakeRead.Fileno) then
  begin
    Woken := True;
    try
      FWakeRead.RecvStr(10000);
    except
      on EPyBlockingIOError do
        { another loop was faster };
    end;
  end;
  if Has(CanRead, Handle) or (Link.Pending > 0) then
  begin
    Result := LoopRead;
    if (Result <> MQTT_ERR_SUCCESS) or (GetLink = nil) then
      Exit;
  end;
  if Has(CanWrite, Handle) or Woken then
  begin
    Result := LoopWrite;
    if (Result <> MQTT_ERR_SUCCESS) or (GetLink = nil) then
      Exit;
  end;
  Result := LoopMisc;
end;

function TMqttClient.LoopRead: Integer;
var
  Left: Integer;
  Link: IMqttLink;
begin
  EnterCriticalSection(FMessageLock);
  Left := Max(1, FOutMessages.Count + FInMessages.Count);
  LeaveCriticalSection(FMessageLock);
  repeat
    Link := GetLink;
    if Link = nil then
      Exit(MQTT_ERR_NO_CONN);
    Result := ReadPacket;
    if Result > 0 then
      Exit(HandleRc(Result));
    if Result = MQTT_ERR_AGAIN then
      Exit(MQTT_ERR_SUCCESS);
    Dec(Left);
    Link := GetLink;
    { what the link holds already would not wake a select }
  until (Left <= 0) and ((Link = nil) or (Link.Pending = 0));
end;

function TMqttClient.LoopWrite: Integer;
begin
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  try
    Result := WritePackets;
    if Result = MQTT_ERR_AGAIN then
      Result := MQTT_ERR_SUCCESS
    else if Result > 0 then
      Result := HandleRc(Result);
  finally
    if WantWrite then
      RegisterWrite
    else
      UnregisterWrite(SocketHandle);
  end;
end;

function TMqttClient.WritePackets: Integer;
var
  Link: IMqttLink;
  Packet: TOutPacket;
  Sent: SizeInt;
  Error: string;
begin
  repeat
    Packet := nil;
    Error := '';
    EnterCriticalSection(FOutLock);
    try
      Link := GetLink;
      if Link = nil then
        Exit(MQTT_ERR_SUCCESS);
      Sent := 0;
      try
        if FOutFirst = nil then
        begin
          if not Link.Flush then
            Exit(MQTT_ERR_AGAIN);
          Break;
        end;
        Sent := Link.Send(FOutFirst.Data, FOutFirst.Start);
      except
        on EPyBlockingIOError do
          Exit(MQTT_ERR_AGAIN);
        on ESSLWantReadError do
          Exit(MQTT_ERR_AGAIN);
        on ESSLWantWriteError do
          Exit(MQTT_ERR_AGAIN);
        on E: EPyOSError do
          Error := E.Message;
      end;
      if (Error = '') and (Sent = 0) then
        Exit(MQTT_ERR_AGAIN);
      if Error = '' then
        Inc(FOutFirst.Start, Sent);
      if (Error = '') and (FOutFirst.Start = Length(FOutFirst.Data)) then
      begin
        Packet := FOutFirst;
        FOutFirst := Packet.Next;
        if FOutFirst = nil then
          FOutLast := nil;
      end;
    finally
      LeaveCriticalSection(FOutLock);
    end;
    if Error <> '' then
    begin
      Log(MQTT_LOG_ERR, 'failed to send on socket: %s', [Error]);
      Exit(MQTT_ERR_CONN_LOST);
    end;
    MarkTimes(False, True);
    if Packet = nil then
      Continue;
    try
      if Packet.Info <> nil then
      begin
        try
          DoOnPublish(Packet.Mid, MqttTypes.ReasonCode(PT_PUBACK, 0), nil);
        finally
          InfoObject(Packet.Info).SetPublished;
        end;
      end;
      if Packet.Command shr 4 = PT_DISCONNECT then
      begin
        try
          DoOnDisconnect(False, MqttTypes.DisconnectReason(MQTT_ERR_SUCCESS),
            nil);
        finally
          CloseLink;
          if FState = msDisconnecting then
            FState := msDisconnected;
        end;
        Exit(MQTT_ERR_SUCCESS);
      end;
    finally
      Packet.Free;
    end;
  until False;
  Result := MQTT_ERR_SUCCESS;
end;

function TMqttClient.LoopMisc: Integer;
begin
  if GetLink = nil then
    Exit(MQTT_ERR_NO_CONN);
  CheckKeepalive;
  if GetLink = nil then
    Exit(MQTT_ERR_CONN_LOST);
  if (FPingTime > 0) and (Seconds - FPingTime >= FKeepalive) then
  begin
    { the broker did not answer the ping }
    CloseLink;
    if FState in [msDisconnecting, msDisconnected] then
    begin
      FState := msDisconnected;
      Result := MQTT_ERR_SUCCESS;
    end
    else
    begin
      FState := msConnectionLost;
      Result := MQTT_ERR_KEEPALIVE;
    end;
    FPingTime := 0;
    DoOnDisconnect(False, MqttTypes.DisconnectReason(Result), nil);
    Exit(MQTT_ERR_CONN_LOST);
  end;
  Result := MQTT_ERR_SUCCESS;
end;

procedure TMqttClient.CheckKeepalive;
var
  Now, LastIn, LastOut: Double;
  Rc: Integer;
begin
  if FKeepalive = 0 then
    Exit;
  Now := Seconds;
  EnterCriticalSection(FStateLock);
  LastIn := FLastIn;
  LastOut := FLastOut;
  LeaveCriticalSection(FStateLock);
  if (Now - LastOut < FKeepalive) and (Now - LastIn < FKeepalive) then
    Exit;
  if (FState = msConnected) and (FPingTime = 0) then
  begin
    Log(MQTT_LOG_DEBUG, 'Sending PINGREQ', []);
    FPingTime := Now;
    if Enqueue(PT_PINGREQ shl 4, '') = MQTT_ERR_SUCCESS then
      FlushOut;
    MarkTimes(True, True);
  end
  else if FPingTime = 0 then
  begin
    { the broker never answered the connection }
    CloseLink;
    if FState in [msDisconnecting, msDisconnected] then
    begin
      FState := msDisconnected;
      Rc := MQTT_ERR_SUCCESS;
    end
    else
    begin
      FState := msConnectionLost;
      Rc := MQTT_ERR_KEEPALIVE;
    end;
    DoOnDisconnect(False, MqttTypes.DisconnectReason(Rc), nil);
  end;
end;

function TMqttClient.ShouldExit: Boolean;
begin
  Result := (FState in [msDisconnecting, msDisconnected]) or FTerminate;
end;

{ seconds that grow with each attempt }
procedure TMqttClient.WaitToReconnect;
var
  Deadline: Double;
begin
  EnterCriticalSection(FStateLock);
  if FReconnectDelay = 0 then
    FReconnectDelay := FReconnectMin
  else
    FReconnectDelay := Min(FReconnectDelay * 2, FReconnectMax);
  Deadline := Seconds + FReconnectDelay;
  LeaveCriticalSection(FStateLock);
  while not ShouldExit and (GetLink = nil) and (Seconds < Deadline) do
    Sleep(Round(Max(0, Min(TICK, Deadline - Seconds)) * 1000));
end;

function TMqttClient.LoopForever(const Timeout: Double;
  RetryFirstConnection: Boolean): Integer;
var
  Run, Empty: Boolean;
begin
  Result := MQTT_ERR_SUCCESS;
  if not FThreadRunning then
    FTerminate := False;
  while not FTerminate and (FState = msConnectAsync)
    and not FConnecting do
    try
      Reconnect;
    except
      on E: EPyOSError do
      begin
        CallClientEvent(FOnConnectFail, 'on_connect_fail');
        if not RetryFirstConnection then
          raise;
        Log(MQTT_LOG_DEBUG, 'Connection failed, retrying', []);
        WaitToReconnect;
        if not ShouldExit and (GetLink = nil) then
          FState := msConnectAsync;
      end;
    end;
  Run := True;
  while Run do
  begin
    repeat
      Result := DoLoop(Timeout);
      EnterCriticalSection(FMessageLock);
      Empty := FOutMessages.Count = 0;
      LeaveCriticalSection(FMessageLock);
      if FTerminate and (FAbandon or (Empty and not WantWrite)) then
        Exit(MQTT_ERR_NOMEM);
    until Result <> MQTT_ERR_SUCCESS;
    if ShouldExit or not FReconnectOnFailure then
      Exit;
    WaitToReconnect;
    if ShouldExit then
      Exit;
    { another thread may have called Connect while this one waited, or not
      yet }
    if (GetLink = nil) and not FConnecting and (FHost <> '') then
      try
        Reconnect;
      except
        on E: EPyOSError do
        begin
          CallClientEvent(FOnConnectFail, 'on_connect_fail');
          Log(MQTT_LOG_DEBUG, 'Connection failed, retrying', []);
        end;
      end;
  end;
end;

procedure TMqttClient.ThreadMain;
begin
  try
    LoopForever(1.0, True);
  finally
    FThreadRunning := False;
  end;
end;

function TMqttClient.LoopStart: Integer;
begin
  if FThreadRunning then
    Exit(MQTT_ERR_INVAL);
  StopThread;
  NeedPair;
  FTerminate := False;
  FThreadRunning := True;
  FThread := TThrThread.CreateTarget(@ThreadMain, 'mqtt client ' + FClientId,
    tdTrue);
  FThread.Start;
  Result := MQTT_ERR_SUCCESS;
end;

procedure TMqttClient.StopThread;
begin
  if FThread = nil then
    Exit;
  FTerminate := True;
  Wake;
  FThread.Join;
  FreeAndNil(FThread);
end;

function TMqttClient.LoopStop: Integer;
begin
  if FThread = nil then
    Exit(MQTT_ERR_INVAL);
  FTerminate := True;
  { an event of the client cannot wait for its own thread }
  if FThread.Ident <> Threading.ThreadingGetIdent then
    StopThread;
  Result := MQTT_ERR_SUCCESS;
end;

{ ---- TMqttClient: packets that come ---- }

{ reads what is there of a packet. MQTT_ERR_SUCCESS when it is complete }
function TMqttClient.FillPacket: Integer;
var
  Link: IMqttLink;
  Data: RawByteString;
  Turns: Integer;

  { False at the end of the connection }
  function Get(Count: SizeInt): Boolean;
  begin
    Data := Link.Recv(Count);
    Result := Data <> '';
  end;

begin
  Link := GetLink;
  if Link = nil then
    Exit(MQTT_ERR_CONN_LOST);
  try
    if not FIn.HasCommand then
    begin
      if not Get(1) then
        Exit(MQTT_ERR_CONN_LOST);
      FIn.Command := Ord(Data[1]);
      FIn.HasCommand := True;
    end;
    while not FIn.HasLength do
    begin
      if not Get(1) then
        Exit(MQTT_ERR_CONN_LOST);
      if FIn.LengthBytes = 4 then
        Exit(MQTT_ERR_PROTOCOL);
      FIn.Size := FIn.Size or (LongWord(Ord(Data[1]) and 127)
        shl (7 * FIn.LengthBytes));
      Inc(FIn.LengthBytes);
      if Ord(Data[1]) < 128 then
        FIn.HasLength := True;
    end;
    { a long packet lets the rest of the loop work in between }
    Turns := 100;
    while FIn.Filled < FIn.Size do
    begin
      if Turns = 0 then
        Exit(MQTT_ERR_AGAIN);
      Dec(Turns);
      if not Get(Min(FIn.Size - FIn.Filled, 65536)) then
        Exit(MQTT_ERR_CONN_LOST);
      { room grows with what comes, not with what the head announces }
      if Length(FIn.Data) < FIn.Filled + Length(Data) then
        SetLength(FIn.Data, Min(FIn.Size, Max(2 * Length(FIn.Data),
          FIn.Filled + Length(Data))));
      Move(Data[1], FIn.Data[FIn.Filled + 1], Length(Data));
      Inc(FIn.Filled, Length(Data));
      MarkTimes(True, False);
    end;
    SetLength(FIn.Data, FIn.Filled);
    Result := MQTT_ERR_SUCCESS;
  except
    on EPyBlockingIOError do
      Result := MQTT_ERR_AGAIN;
    on ESSLWantReadError do
      Result := MQTT_ERR_AGAIN;
    on ESSLWantWriteError do
    begin
      RegisterWrite;
      Result := MQTT_ERR_AGAIN;
    end;
    on E: EPyOSError do
    begin
      Log(MQTT_LOG_ERR, 'failed to receive on socket: %s', [E.Message]);
      Result := MQTT_ERR_CONN_LOST;
    end;
  end;
end;

function TMqttClient.ReadPacket: Integer;
begin
  Result := FillPacket;
  if Result <> MQTT_ERR_SUCCESS then
    Exit;
  try
    try
      Result := HandlePacket;
    except
      on E: EMqttMalformed do
      begin
        Log(MQTT_LOG_DEBUG, 'Received malformed packet: %s', [E.Message]);
        Result := MQTT_ERR_PROTOCOL;
      end;
    end;
  finally
    FIn := Default(TInPacket);
    MarkTimes(True, False);
  end;
  { the answers that the packet asked for }
  if (Result = MQTT_ERR_SUCCESS) and WantWrite then
    Result := FlushOut;
end;

function TMqttClient.HandlePacket: Integer;
var
  Kind: Byte;
begin
  Kind := FIn.Command shr 4;
  case Kind of
    PT_PINGREQ, PT_PINGRESP:
      begin
        if FIn.Data <> '' then
          Exit(MQTT_ERR_PROTOCOL);
        Log(MQTT_LOG_DEBUG, 'Received %s',
          [UpperCase(MqttTypes.PacketName(Kind))]);
        if Kind = PT_PINGRESP then
        begin
          FPingTime := 0;
          Exit(MQTT_ERR_SUCCESS);
        end;
        Log(MQTT_LOG_DEBUG, 'Sending PINGRESP', []);
        Result := Enqueue(PT_PINGRESP shl 4, '');
      end;
    PT_PUBACK, PT_PUBCOMP: Result := HandlePubackComp(Kind);
    PT_PUBLISH: Result := HandlePublish;
    PT_PUBREC: Result := HandlePubrec;
    PT_PUBREL: Result := HandlePubrel;
    PT_CONNACK: Result := HandleConnack;
    PT_SUBACK, PT_UNSUBACK: Result := HandleSuback(Kind);
  else
    if (Kind = PT_DISCONNECT) and (FVersion = MQTT_V5) then
      Exit(HandleDisconnect);
    Log(MQTT_LOG_ERR, 'Error: Unrecognised command %d', [Kind shl 4]);
    Result := MQTT_ERR_PROTOCOL;
  end;
end;

function TMqttClient.HandleConnack: Integer;
var
  Flags, Code: Byte;
  Reason: TMqttReason;
  Props: TMqttProperties;
begin
  Props := MqttTypes.DecodeConnack(FIn.Data, FVersion, Flags, Code, Reason);
  try
    if (Props <> nil) and Props.Has(PROP_SERVER_KEEP_ALIVE) then
      FKeepalive := Props.ServerKeepAlive;
    if (FVersion = MQTT_V311)
      and (Code = CONNACK_REFUSED_PROTOCOL_VERSION) then
    begin
      if not FReconnectOnFailure then
        Exit(MQTT_ERR_PROTOCOL);
      Log(MQTT_LOG_DEBUG, 'Received CONNACK (%d, %d), attempting '
        + 'downgrade to MQTT v3.1.', [Flags, Code]);
      FVersion := MQTT_V31;
      if FClientId = '' then
        FClientId := RandomClientId;
      Exit(Reconnect);
    end;
    if (FVersion = MQTT_V311) and (FClientId = '')
      and (Code = CONNACK_REFUSED_IDENTIFIER_REJECTED) then
    begin
      if not FReconnectOnFailure then
        Exit(MQTT_ERR_PROTOCOL);
      Log(MQTT_LOG_DEBUG, 'Received CONNACK (%d, %d), attempting to use '
        + 'non-empty CID', [Flags, Code]);
      FClientId := RandomClientId;
      Exit(Reconnect);
    end;
    if Code = 0 then
    begin
      FState := msConnected;
      EnterCriticalSection(FStateLock);
      FReconnectDelay := 0;
      LeaveCriticalSection(FStateLock);
    end;
    if FVersion = MQTT_V5 then
      Log(MQTT_LOG_DEBUG, 'Received CONNACK (%d, %s) properties=%s',
        [Flags, Reason.Name, PropsText(Props)])
    else
      Log(MQTT_LOG_DEBUG, 'Received CONNACK (%d, %d)', [Flags, Code]);
    FFirstConnect := False;
    DoOnConnect(Flags and 1 = 1, Reason, Props);
  finally
    Props.Free;
  end;
  if Code = 0 then
    Result := ResendMessages
  else if Code < 6 then
    Result := MQTT_ERR_CONN_REFUSED
  else
    Result := MQTT_ERR_PROTOCOL;
end;

{ what was on its way when the last connection ended }
function TMqttClient.ResendMessages: Integer;
var
  Message: TStoredMessage;
begin
  Result := MQTT_ERR_SUCCESS;
  EnterCriticalSection(FMessageLock);
  try
    Message := FOutMessages.First;
    while (Message <> nil) and (Message.State <> osQueued) do
    begin
      if Message.State in [osPublish, osResendPubrel] then
      begin
        Result := EnqueueStored(Message);
        if Result <> MQTT_ERR_SUCCESS then
          Exit;
      end;
      Message := Message.Next;
    end;
  finally
    LeaveCriticalSection(FMessageLock);
  end;
end;

function TMqttClient.HandlePublish: Integer;
var
  Message, Old: TStoredMessage;
  Came: TMqttMessage;
  Topic, Text: string;
begin
  Came := MqttTypes.DecodePublish(FIn.Command, FIn.Data, FVersion);
  try
    Came.Timestamp := Seconds;
    Topic := Came.Topic;
    if not MqttTypes.IsUtf8(Topic) then
      Topic := 'TOPIC WITH INVALID UTF-8: ' + Topic;
    Text := '';
    if FVersion = MQTT_V5 then
      Text := ', properties=' + PropsText(Came.Properties);
    Log(MQTT_LOG_DEBUG, 'Received PUBLISH (d%d, q%d, r%d, m%d), ''%s''%s, '
      + '...  (%d bytes)', [Ord(Came.Dup), Came.QoS, Ord(Came.Retain),
      Came.Mid, Topic, Text, Length(Came.Payload)]);
    Result := MQTT_ERR_SUCCESS;
    case Came.QoS of
      0: DoOnMessage(Came);
      1:
        begin
          DoOnMessage(Came);
          if not FManualAck then
            Result := EnqueueAck(PT_PUBACK, Came.Mid);
        end;
      2:
        begin
          { it is handed over when the broker releases it }
          Result := EnqueueAck(PT_PUBREC, Came.Mid);
          Message := TStoredMessage.Create;
          Message.Topic := Came.Topic;
          Message.Payload := Came.Payload;
          Message.QoS := Came.QoS;
          Message.Retain := Came.Retain;
          Message.Dup := Came.Dup;
          Message.Mid := Came.Mid;
          Message.Timestamp := Came.Timestamp;
          Message.Properties := Came.Properties;
          Came.Properties := nil;
          EnterCriticalSection(FMessageLock);
          Old := FInMessages.Find(Message.Mid);
          if Old <> nil then
            FInMessages.Take(Old);
          FInMessages.Add(Message);
          LeaveCriticalSection(FMessageLock);
          Old.Free;
        end;
    else
      Result := MQTT_ERR_PROTOCOL;
    end;
  finally
    Came.Free;
  end;
end;

function TMqttClient.HandlePubrel: Integer;
var
  Mid: Integer;
  Reason: TMqttReason;
  Message: TStoredMessage;
begin
  MqttTypes.DecodeAck(PT_PUBREL, FIn.Data, FVersion, Mid, Reason).Free;
  Log(MQTT_LOG_DEBUG, 'Received PUBREL (Mid: %d)', [Mid]);
  EnterCriticalSection(FMessageLock);
  Message := FInMessages.Find(Mid);
  if Message <> nil then
    FInMessages.Take(Message);
  LeaveCriticalSection(FMessageLock);
  if Message <> nil then
    try
      DoOnMessage(Message);
    finally
      Message.Free;
    end;
  Result := MQTT_ERR_SUCCESS;
  if not FManualAck then
    Result := EnqueueAck(PT_PUBCOMP, Mid);
end;

function TMqttClient.HandlePubrec: Integer;
var
  Mid: Integer;
  Reason: TMqttReason;
  Props: TMqttProperties;
  Message: TStoredMessage;
begin
  Props := MqttTypes.DecodeAck(PT_PUBREC, FIn.Data, FVersion, Mid, Reason);
  try
    Log(MQTT_LOG_DEBUG, 'Received PUBREC (Mid: %d)', [Mid]);
    { the broker does not want this message }
    if Reason.IsFailure then
      Exit(FinishMessage(Mid, Reason, Props));
    Result := MQTT_ERR_SUCCESS;
    EnterCriticalSection(FMessageLock);
    try
      Message := FOutMessages.Find(Mid);
      if Message = nil then
        Exit;
      Message.State := osWaitForPubcomp;
    finally
      LeaveCriticalSection(FMessageLock);
    end;
    Result := EnqueueAck(PT_PUBREL, Mid);
  finally
    Props.Free;
  end;
end;

function TMqttClient.HandlePubackComp(PacketType: Byte): Integer;
var
  Mid: Integer;
  Reason: TMqttReason;
  Props: TMqttProperties;
begin
  Props := MqttTypes.DecodeAck(PacketType, FIn.Data, FVersion, Mid, Reason);
  try
    Log(MQTT_LOG_DEBUG, 'Received %s (Mid: %d)',
      [UpperCase(MqttTypes.PacketName(PacketType)), Mid]);
    Result := FinishMessage(Mid, Reason, Props);
  finally
    Props.Free;
  end;
end;

{ the way of a message of QoS 1 or 2 is at its end }
function TMqttClient.FinishMessage(Mid: Integer; const Reason: TMqttReason;
  Props: TMqttProperties): Integer;
var
  Message: TStoredMessage;
begin
  EnterCriticalSection(FMessageLock);
  Message := FOutMessages.Find(Mid);
  if Message <> nil then
    FOutMessages.Take(Message);
  LeaveCriticalSection(FMessageLock);
  if Message = nil then
    Exit(MQTT_ERR_SUCCESS);
  try
    DoOnPublish(Mid, Reason, Props);
  finally
    InfoObject(Message.Info).FRc := MQTT_ERR_SUCCESS;
    InfoObject(Message.Info).SetPublished;
    Message.Free;
  end;
  EnterCriticalSection(FMessageLock);
  try
    if FInflight > 0 then
      Dec(FInflight);
    Result := UpdateInflight;
  finally
    LeaveCriticalSection(FMessageLock);
  end;
end;

function TMqttClient.HandleSuback(PacketType: Byte): Integer;
var
  Mid: Integer;
  Reasons: TMqttReasons;
  Props: TMqttProperties;
begin
  Props := nil;
  Result := MQTT_ERR_SUCCESS;
  try
    if PacketType = PT_SUBACK then
    begin
      Props := MqttTypes.DecodeSuback(FIn.Data, FVersion, Mid, Reasons);
      Log(MQTT_LOG_DEBUG, 'Received SUBACK', []);
      DoOnSubscribe(FOnSubscribe, 'on_subscribe', PacketType, Mid, Reasons,
        Props);
    end
    else
    begin
      Props := MqttTypes.DecodeUnsuback(FIn.Data, FVersion, Mid, Reasons);
      Log(MQTT_LOG_DEBUG, 'Received UNSUBACK (Mid: %d)', [Mid]);
      DoOnSubscribe(FOnUnsubscribe, 'on_unsubscribe', PacketType, Mid,
        Reasons, Props);
    end;
  finally
    Props.Free;
  end;
end;

function TMqttClient.HandleDisconnect: Integer;
var
  HasReason: Boolean;
  Reason: TMqttReason;
  Props: TMqttProperties;
  Text: string;
begin
  Props := MqttTypes.DecodeDisconnect(FIn.Data, HasReason, Reason);
  try
    Text := 'None';
    if HasReason then
      Text := Reason.Name;
    Log(MQTT_LOG_DEBUG, 'Received DISCONNECT %s %s',
      [Text, PropsText(Props)]);
    CloseLink;
    DoOnDisconnect(True, Reason, Props);
  finally
    Props.Free;
  end;
  Result := MQTT_ERR_SUCCESS;
end;

{ ---- without a client of one's own ---- }

type
  { sends its messages one after the other }
  TPublishJob = class
  public
    Messages: TMqttSimpleMessages;
    Next: Integer;
    { a message is on its way }
    Waiting: Boolean;
    procedure SendNext(Client: TMqttClient);
    procedure Connected(Client: TMqttClient; SessionPresent: Boolean;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure Published(Client: TMqttClient; Mid: Integer;
      const Reason: TMqttReason; Props: TMqttProperties);
  end;

  TSubscribeJob = class
  public
    Topics: TStringArray;
    QoS, Count: Integer;
    Retained: Boolean;
    Messages: TMqttSimpleMessages;
    procedure Connected(Client: TMqttClient; SessionPresent: Boolean;
      const Reason: TMqttReason; Props: TMqttProperties);
    procedure Arrived(Client: TMqttClient; Message: TMqttMessage);
  end;

procedure TPublishJob.SendNext(Client: TMqttClient);
var
  Message: TMqttSimpleMessage;
begin
  Waiting := Next <= High(Messages);
  if not Waiting then
  begin
    Client.Disconnect;
    Exit;
  end;
  Message := Messages[Next];
  Inc(Next);
  Client.Publish(Message.Topic, Message.Payload, Message.QoS,
    Message.Retain);
end;

procedure TPublishJob.Connected(Client: TMqttClient;
  SessionPresent: Boolean; const Reason: TMqttReason;
  Props: TMqttProperties);
begin
  if Reason.Value <> 0 then
    raise EMqttError.Create(Reason.Name);
  { after a loss, a message with QoS goes out again by itself }
  if Waiting and (Messages[Next - 1].QoS > 0) then
    Exit;
  if Waiting then
    Dec(Next);
  SendNext(Client);
end;

procedure TPublishJob.Published(Client: TMqttClient; Mid: Integer;
  const Reason: TMqttReason; Props: TMqttProperties);
begin
  SendNext(Client);
end;

procedure TSubscribeJob.Connected(Client: TMqttClient;
  SessionPresent: Boolean; const Reason: TMqttReason;
  Props: TMqttProperties);
var
  Topic: string;
begin
  if Reason.Value <> 0 then
    raise EMqttError.Create(Reason.Name);
  for Topic in Topics do
    Client.Subscribe(Topic, QoS);
end;

procedure TSubscribeJob.Arrived(Client: TMqttClient; Message: TMqttMessage);
var
  Got: TMqttSimpleMessage;
begin
  if (Length(Messages) = Count) or (Message.Retain and not Retained) then
    Exit;
  Got.Topic := Message.Topic;
  Got.Payload := Message.Payload;
  Got.QoS := Message.QoS;
  Got.Retain := Message.Retain;
  Insert(Got, Messages, Length(Messages));
  if Length(Messages) = Count then
    Client.Disconnect;
end;

function Options(const Host: string; Port: Integer): TMqttOptions;
begin
  Result := Default(TMqttOptions);
  Result.Host := Host;
  Result.Port := Port;
  Result.Keepalive := 60;
  Result.Version := MQTT_V311;
  Result.WebSocketPath := '/mqtt';
  Result.CleanSession := True;
end;

function ClientFor(const Options: TMqttOptions): TMqttClient;
begin
  Result := TMqttClient.Create(Options.ClientId, Options.Version,
    Options.CleanSession, Options.Transport);
  try
    Result.EnableLogger;
    Result.WsSetOptions(Options.WebSocketPath);
    if (Options.Username <> '') and (Options.Password <> '') then
      Result.UsernamePwSet(Options.Username, Options.Password)
    else if Options.Username <> '' then
      Result.UsernamePwSet(Options.Username);
    if Options.Will.Topic <> '' then
      Result.WillSet(Options.Will.Topic, Options.Will.Payload,
        Options.Will.QoS, Options.Will.Retain);
    if Options.TlsContext <> nil then
      Result.TlsSetContext(Options.TlsContext)
    else if Options.Tls or (Options.CaCerts <> '')
      or (Options.CertFile <> '') then
      Result.TlsSet(Options.CaCerts, Options.CertFile, Options.KeyFile);
    if Options.TlsInsecure then
      Result.TlsInsecureSet(True);
  except
    Result.Free;
    raise;
  end;
end;

procedure PublishSingle(const Topic: string; const Payload: RawByteString;
  const Options: TMqttOptions; QoS: Integer; Retain: Boolean);
var
  Message: TMqttSimpleMessage;
begin
  Message.Topic := Topic;
  Message.Payload := Payload;
  Message.QoS := QoS;
  Message.Retain := Retain;
  PublishMultiple([Message], Options);
end;

procedure PublishMultiple(const Messages: array of TMqttSimpleMessage;
  const Options: TMqttOptions);
var
  Client: TMqttClient;
  Job: TPublishJob;
  I: Integer;
begin
  if Length(Messages) = 0 then
    raise EPyValueError.Create('msgs is empty');
  Job := TPublishJob.Create;
  Client := nil;
  try
    SetLength(Job.Messages, Length(Messages));
    for I := 0 to High(Messages) do
      Job.Messages[I] := Messages[I];
    Client := ClientFor(Options);
    Client.OnConnect := @Job.Connected;
    Client.OnPublish := @Job.Published;
    Client.Connect(Options.Host, Options.Port, Options.Keepalive);
    Client.LoopForever;
  finally
    Client.Free;
    Job.Free;
  end;
end;

procedure RunSubscribeJob(Job: TSubscribeJob; const Topics: array of string;
  Event: TMqttMessageEvent; const Options: TMqttOptions; QoS: Integer;
  UserData: Pointer);
var
  Client: TMqttClient;
  I: Integer;
begin
  if (QoS < 0) or (QoS > 2) then
    raise EPyValueError.Create('qos must be in the range 0-2');
  SetLength(Job.Topics, Length(Topics));
  for I := 0 to High(Topics) do
    Job.Topics[I] := Topics[I];
  Job.QoS := QoS;
  Client := ClientFor(Options);
  try
    Client.UserData := UserData;
    Client.OnConnect := @Job.Connected;
    Client.OnMessage := Event;
    Client.Connect(Options.Host, Options.Port, Options.Keepalive);
    Client.LoopForever;
  finally
    Client.Free;
  end;
end;

function SubscribeSimple(const Topics: array of string; Count: Integer;
  const Options: TMqttOptions; QoS: Integer; Retained: Boolean):
  TMqttSimpleMessages;
var
  Job: TSubscribeJob;
begin
  if Count < 1 then
    raise EPyValueError.Create('msg_count must be > 0');
  Job := TSubscribeJob.Create;
  try
    Job.Count := Count;
    Job.Retained := Retained;
    RunSubscribeJob(Job, Topics, @Job.Arrived, Options, QoS, nil);
    Result := Job.Messages;
  finally
    Job.Free;
  end;
end;

procedure SubscribeCallback(const Topics: array of string;
  Event: TMqttMessageEvent; const Options: TMqttOptions; QoS: Integer;
  UserData: Pointer);
var
  Job: TSubscribeJob;
begin
  Job := TSubscribeJob.Create;
  try
    RunSubscribeJob(Job, Topics, Event, Options, QoS, UserData);
  finally
    Job.Free;
  end;
end;

end.
