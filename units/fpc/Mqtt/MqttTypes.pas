unit MqttTypes;

{ MqttTypes - the packets of MQTT 3.1, 3.1.1 and 5 with what is in them:
  reason codes, properties, options of a subscription, messages and topic
  filters. The unit Mqtt has the client.

  Translated from the package paho-mqtt 2.2.0 for Python (EDL-1.0, a BSD
  license; see NOTICE.md and LICENSE-paho-mqtt.txt): enums.py,
  reasoncodes.py, properties.py, subscribeoptions.py, matcher.py and
  _packet.py.

    Props := TMqttProperties.Create(PT_PUBLISH);
    Props.MessageExpiryInterval := 60;
    Props.AddUserProperty('unit', 'C');
    ...
    if MqttTypes.TopicMatchesSub('home/+/temp', Message.Topic) then ...
    WriteLn(Reason.Name);           // Not authorized
    if Reason.IsFailure then ...

  Adaptations:
  - Topics and text are UTF-8 in strings, a payload is a string of bytes.
  - A property that is not there reads as 0 or ''; Has tells the two
    apart. The properties that may come several times are arrays.
  - An unknown property in a packet is a malformed packet with a message
    that says so.
  - Decoding gives the values through parameters. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { what the calls of a client return }
  MQTT_ERR_AGAIN = -1;
  MQTT_ERR_SUCCESS = 0;
  MQTT_ERR_NOMEM = 1;
  MQTT_ERR_PROTOCOL = 2;
  MQTT_ERR_INVAL = 3;
  MQTT_ERR_NO_CONN = 4;
  MQTT_ERR_CONN_REFUSED = 5;
  MQTT_ERR_NOT_FOUND = 6;
  MQTT_ERR_CONN_LOST = 7;
  MQTT_ERR_TLS = 8;
  MQTT_ERR_PAYLOAD_SIZE = 9;
  MQTT_ERR_NOT_SUPPORTED = 10;
  MQTT_ERR_AUTH = 11;
  MQTT_ERR_ACL_DENIED = 12;
  MQTT_ERR_UNKNOWN = 13;
  MQTT_ERR_ERRNO = 14;
  MQTT_ERR_QUEUE_SIZE = 15;
  MQTT_ERR_KEEPALIVE = 16;

  { versions of the protocol }
  MQTT_V31 = 3;
  MQTT_V311 = 4;
  MQTT_V5 = 5;

  { packets }
  PT_CONNECT = 1;
  PT_CONNACK = 2;
  PT_PUBLISH = 3;
  PT_PUBACK = 4;
  PT_PUBREC = 5;
  PT_PUBREL = 6;
  PT_PUBCOMP = 7;
  PT_SUBSCRIBE = 8;
  PT_SUBACK = 9;
  PT_UNSUBSCRIBE = 10;
  PT_UNSUBACK = 11;
  PT_PINGREQ = 12;
  PT_PINGRESP = 13;
  PT_DISCONNECT = 14;
  PT_AUTH = 15;
  { no packet: for the properties of a will }
  PT_WILLMESSAGE = 99;

  { answers of a broker of MQTT 3 to a connection }
  CONNACK_ACCEPTED = 0;
  CONNACK_REFUSED_PROTOCOL_VERSION = 1;
  CONNACK_REFUSED_IDENTIFIER_REJECTED = 2;
  CONNACK_REFUSED_SERVER_UNAVAILABLE = 3;
  CONNACK_REFUSED_BAD_USERNAME_PASSWORD = 4;
  CONNACK_REFUSED_NOT_AUTHORIZED = 5;

  { when the broker sends the kept messages of a new subscription }
  RETAIN_SEND_ON_SUBSCRIBE = 0;
  RETAIN_SEND_IF_NEW_SUB = 1;
  RETAIN_DO_NOT_SEND = 2;

  { the numbers of the properties }
  PROP_PAYLOAD_FORMAT_INDICATOR = 1;
  PROP_MESSAGE_EXPIRY_INTERVAL = 2;
  PROP_CONTENT_TYPE = 3;
  PROP_RESPONSE_TOPIC = 8;
  PROP_CORRELATION_DATA = 9;
  PROP_SUBSCRIPTION_IDENTIFIER = 11;
  PROP_SESSION_EXPIRY_INTERVAL = 17;
  PROP_ASSIGNED_CLIENT_IDENTIFIER = 18;
  PROP_SERVER_KEEP_ALIVE = 19;
  PROP_AUTHENTICATION_METHOD = 21;
  PROP_AUTHENTICATION_DATA = 22;
  PROP_REQUEST_PROBLEM_INFORMATION = 23;
  PROP_WILL_DELAY_INTERVAL = 24;
  PROP_REQUEST_RESPONSE_INFORMATION = 25;
  PROP_RESPONSE_INFORMATION = 26;
  PROP_SERVER_REFERENCE = 28;
  PROP_REASON_STRING = 31;
  PROP_RECEIVE_MAXIMUM = 33;
  PROP_TOPIC_ALIAS_MAXIMUM = 34;
  PROP_TOPIC_ALIAS = 35;
  PROP_MAXIMUM_QOS = 36;
  PROP_RETAIN_AVAILABLE = 37;
  PROP_USER_PROPERTY = 38;
  PROP_MAXIMUM_PACKET_SIZE = 39;
  PROP_WILDCARD_SUBSCRIPTION_AVAILABLE = 40;
  PROP_SUBSCRIPTION_IDENTIFIER_AVAILABLE = 41;
  PROP_SHARED_SUBSCRIPTION_AVAILABLE = 42;

  { the greatest number of variable length, and the longest packet }
  MQTT_MAX_LENGTH = 268435455;

type
  EMqttError = class(Exception);
  { a packet that breaks the rules }
  EMqttMalformed = class(EMqttError);

  { the answer of a broker, with the numbers of MQTT 5 in every version }
  TMqttReason = record
    PacketType: Byte;
    Value: Byte;
    function Name: string;
    function IsFailure: Boolean;
    { ReasonCode(Connack, 'Success') }
    function Repr: string;
  end;
  TMqttReasons = array of TMqttReason;

  TMqttPair = record
    Name, Value: string;
  end;
  TMqttPairs = array of TMqttPair;
  TMqttNumbers = array of LongWord;

  { the properties of a packet of MQTT 5 }
  TMqttProperties = class
  private
    FPacketType: Byte;
    FThere: array[1..42] of Boolean;
    FNumbers: array[1..42] of LongWord;
    FTexts: array[1..42] of RawByteString;
    FPairs: TMqttPairs;
    FIds: TMqttNumbers;
    function GetNumber(Id: Integer): Int64;
    procedure SetNumber(Id: Integer; Value: Int64);
    function GetText(Id: Integer): RawByteString;
    procedure SetText(Id: Integer; const Value: RawByteString);
    procedure CheckPacket(Id: Integer);
  public
    { PT_PUBLISH etc.: the packet that they are for }
    constructor Create(APacketType: Byte);
    function Clone: TMqttProperties;
    function Has(Id: Integer): Boolean;
    procedure Remove(Id: Integer);
    procedure Clear;
    function IsEmpty: Boolean;
    procedure AddUserProperty(const Name, Value: string);
    procedure AddSubscriptionIdentifier(Value: Int64);
    { the first value of a user property, '' without one }
    function UserProperty(const Name: string): string;
    { the bytes with their length in front }
    function Pack: RawByteString;
    { reads them from Data at Pos and moves Pos behind them }
    procedure Unpack(const Data: RawByteString; var Pos: SizeInt);
    { [MessageExpiryInterval : 60, UserProperty : [('unit', 'C')]] }
    function Text: string;

    property PacketType: Byte read FPacketType;
    property PayloadFormatIndicator: Int64
      index PROP_PAYLOAD_FORMAT_INDICATOR read GetNumber write SetNumber;
    property MessageExpiryInterval: Int64
      index PROP_MESSAGE_EXPIRY_INTERVAL read GetNumber write SetNumber;
    property ContentType: RawByteString
      index PROP_CONTENT_TYPE read GetText write SetText;
    property ResponseTopic: RawByteString
      index PROP_RESPONSE_TOPIC read GetText write SetText;
    property CorrelationData: RawByteString
      index PROP_CORRELATION_DATA read GetText write SetText;
    property SubscriptionIdentifiers: TMqttNumbers read FIds;
    property SessionExpiryInterval: Int64
      index PROP_SESSION_EXPIRY_INTERVAL read GetNumber write SetNumber;
    property AssignedClientIdentifier: RawByteString
      index PROP_ASSIGNED_CLIENT_IDENTIFIER read GetText write SetText;
    property ServerKeepAlive: Int64
      index PROP_SERVER_KEEP_ALIVE read GetNumber write SetNumber;
    property AuthenticationMethod: RawByteString
      index PROP_AUTHENTICATION_METHOD read GetText write SetText;
    property AuthenticationData: RawByteString
      index PROP_AUTHENTICATION_DATA read GetText write SetText;
    property RequestProblemInformation: Int64
      index PROP_REQUEST_PROBLEM_INFORMATION read GetNumber
      write SetNumber;
    property WillDelayInterval: Int64
      index PROP_WILL_DELAY_INTERVAL read GetNumber write SetNumber;
    property RequestResponseInformation: Int64
      index PROP_REQUEST_RESPONSE_INFORMATION read GetNumber
      write SetNumber;
    property ResponseInformation: RawByteString
      index PROP_RESPONSE_INFORMATION read GetText write SetText;
    property ServerReference: RawByteString
      index PROP_SERVER_REFERENCE read GetText write SetText;
    property ReasonString: RawByteString
      index PROP_REASON_STRING read GetText write SetText;
    property ReceiveMaximum: Int64
      index PROP_RECEIVE_MAXIMUM read GetNumber write SetNumber;
    property TopicAliasMaximum: Int64
      index PROP_TOPIC_ALIAS_MAXIMUM read GetNumber write SetNumber;
    property TopicAlias: Int64
      index PROP_TOPIC_ALIAS read GetNumber write SetNumber;
    property MaximumQoS: Int64
      index PROP_MAXIMUM_QOS read GetNumber write SetNumber;
    property RetainAvailable: Int64
      index PROP_RETAIN_AVAILABLE read GetNumber write SetNumber;
    property UserProperties: TMqttPairs read FPairs;
    property MaximumPacketSize: Int64
      index PROP_MAXIMUM_PACKET_SIZE read GetNumber write SetNumber;
    property WildcardSubscriptionAvailable: Int64
      index PROP_WILDCARD_SUBSCRIPTION_AVAILABLE read GetNumber
      write SetNumber;
    property SubscriptionIdentifierAvailable: Int64
      index PROP_SUBSCRIPTION_IDENTIFIER_AVAILABLE read GetNumber
      write SetNumber;
    property SharedSubscriptionAvailable: Int64
      index PROP_SHARED_SUBSCRIPTION_AVAILABLE read GetNumber
      write SetNumber;
  end;

  { the options of a subscription in MQTT 5 }
  TMqttSubscribeOptions = record
    QoS: Integer;
    { no messages that this client sent itself }
    NoLocal: Boolean;
    { the retain flag stays as the sender set it }
    RetainAsPublished: Boolean;
    { RETAIN_SEND_ON_SUBSCRIBE etc. }
    RetainHandling: Integer;
    function Pack: Byte;
    procedure Unpack(Value: Byte);
    function Text: string;
  end;

  TMqttMessage = class
  public
    Topic: RawByteString;
    Payload: RawByteString;
    QoS: Integer;
    { the broker had kept this message; it is not a new one }
    Retain: Boolean;
    { the message may have come before }
    Dup: Boolean;
    Mid: Integer;
    { of MQTT 5, otherwise nil. They belong to the message }
    Properties: TMqttProperties;
    { when it came, in seconds of a clock that is only for differences }
    Timestamp: Double;
    destructor Destroy; override;
  end;

  { finds the topic filters that match a topic }
  TMqttMatcher = class
  private type
    TNode = class
      Name: string;
      Children: array of TNode;     { sorted by name }
      Value: TObject;
      destructor Destroy; override;
      function Find(const AName: string; out At: Integer): TNode;
    end;
    TObjects = array of TObject;
  private
    FRoot: TNode;
    FOwnsValues: Boolean;
    procedure FreeValues(Node: TNode);
    procedure Search(Node: TNode; const Parts: TStringArray;
      Level: Integer; Normal: Boolean; var Found: TObjects);
  public
    { with OwnsValues the matcher frees the values }
    constructor Create(AOwnsValues: Boolean = False);
    destructor Destroy; override;
    { sets the value of a filter; it must not be nil }
    procedure Add(const Filter: string; Value: TObject);
    { nil without this filter }
    function Find(const Filter: string): TObject;
    { False without this filter }
    function Remove(const Filter: string): Boolean;
    { the values of all filters that match }
    function Match(const Topic: string): TObjects;
  end;

{ the text for MQTT_ERR_SUCCESS etc. }
function ErrorString(Code: Integer): string;
{ the text for CONNACK_ACCEPTED etc. }
function ConnackString(Code: Integer): string;
{ Connect for PT_CONNECT }
function PacketName(PacketType: Byte): string;
function TopicMatchesSub(const Sub, Topic: string): Boolean;
{ whether the bytes are UTF-8 }
function IsUtf8(const Data: RawByteString): Boolean;

{ EMqttError for a code that this packet does not have }
function ReasonCode(PacketType, Value: Byte): TMqttReason;
{ by its name, as 'Not authorized' }
function ReasonByName(PacketType: Byte; const Name: string): TMqttReason;
{ the reason for an answer of MQTT 3 to a connection }
function ConnackReason(Code: Integer): TMqttReason;
{ the reason that a client gives when it ends a connection }
function DisconnectReason(Code: Integer): TMqttReason;

{ ReceiveMaximum for PROP_RECEIVE_MAXIMUM }
function PropertyName(Id: Integer): string;
{ the other way; -1 for an unknown name. Blanks do not matter }
function PropertyId(const Name: string): Integer;

function SubscribeOptions(QoS: Integer = 0; NoLocal: Boolean = False;
  RetainAsPublished: Boolean = False;
  RetainHandling: Integer = RETAIN_SEND_ON_SUBSCRIBE):
  TMqttSubscribeOptions;

{ ---- the bytes of a packet ---- }
{ a number of one to four bytes; EPyValueError if it is too great }
function PackLength(Value: Int64): RawByteString;
function UnpackLength(const Data: RawByteString; var Pos: SizeInt):
  LongWord;
{ two bytes, the higher one first }
function PackWord(Value: Integer): RawByteString;
{ text with its length in two bytes in front; EPyValueError above 65535 }
function PackText(const Data: RawByteString): RawByteString;

{ ---- packets of a broker, without the first byte and the length ----
  All raise EMqttMalformed. Header is the first byte. The properties, nil in
  MQTT 3, and the message belong to the caller. }
function DecodePublish(Header: Byte; const Packet: RawByteString;
  Version: Integer): TMqttMessage;
{ Code is the number as it came }
function DecodeConnack(const Packet: RawByteString; Version: Integer;
  out Flags, Code: Byte; out Reason: TMqttReason): TMqttProperties;
{ HasReason is False for a packet without one }
function DecodeDisconnect(const Packet: RawByteString;
  out HasReason: Boolean; out Reason: TMqttReason): TMqttProperties;
function DecodeSuback(const Packet: RawByteString; Version: Integer;
  out Mid: Integer; out Reasons: TMqttReasons): TMqttProperties;
function DecodeUnsuback(const Packet: RawByteString; Version: Integer;
  out Mid: Integer; out Reasons: TMqttReasons): TMqttProperties;
{ PUBACK, PUBREC, PUBREL and PUBCOMP }
function DecodeAck(PacketType: Byte; const Packet: RawByteString;
  Version: Integer; out Mid: Integer; out Reason: TMqttReason):
  TMqttProperties;

implementation

type
  TPacketSet = set of 0..15;
  TReasonRow = record
    Value: Byte;
    Name: string;
    Packets: TPacketSet;
  end;
  TPropKind = (pkByte, pkWord, pkLong, pkLength, pkBytes, pkText, pkPair);
  TPropRow = record
    Id: Integer;
    Name: string;
    Kind: TPropKind;
    { PT_WILLMESSAGE is 0 here }
    Packets: TPacketSet;
  end;

const
  WILL = 0;
  PACKET_NAMES: array[0..15] of string = ('reserved', 'Connect', 'Connack',
    'Publish', 'Puback', 'Pubrec', 'Pubrel', 'Pubcomp', 'Subscribe',
    'Suback', 'Unsubscribe', 'Unsuback', 'Pingreq', 'Pingresp',
    'Disconnect', 'Auth');

  REASONS: array[0..44] of TReasonRow = (
    (Value: 0; Name: 'Success'; Packets: [PT_CONNACK, PT_PUBACK, PT_PUBREC,
      PT_PUBREL, PT_PUBCOMP, PT_UNSUBACK, PT_AUTH]),
    (Value: 0; Name: 'Normal disconnection'; Packets: [PT_DISCONNECT]),
    (Value: 0; Name: 'Granted QoS 0'; Packets: [PT_SUBACK]),
    (Value: 1; Name: 'Granted QoS 1'; Packets: [PT_SUBACK]),
    (Value: 2; Name: 'Granted QoS 2'; Packets: [PT_SUBACK]),
    (Value: 4; Name: 'Disconnect with will message';
      Packets: [PT_DISCONNECT]),
    (Value: 16; Name: 'No matching subscribers';
      Packets: [PT_PUBACK, PT_PUBREC]),
    (Value: 17; Name: 'No subscription found'; Packets: [PT_UNSUBACK]),
    (Value: 24; Name: 'Continue authentication'; Packets: [PT_AUTH]),
    (Value: 25; Name: 'Re-authenticate'; Packets: [PT_AUTH]),
    (Value: 128; Name: 'Unspecified error'; Packets: [PT_CONNACK, PT_PUBACK,
      PT_PUBREC, PT_SUBACK, PT_UNSUBACK, PT_DISCONNECT]),
    (Value: 129; Name: 'Malformed packet';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 130; Name: 'Protocol error';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 131; Name: 'Implementation specific error';
      Packets: [PT_CONNACK, PT_PUBACK, PT_PUBREC, PT_SUBACK, PT_UNSUBACK,
      PT_DISCONNECT]),
    (Value: 132; Name: 'Unsupported protocol version';
      Packets: [PT_CONNACK]),
    (Value: 133; Name: 'Client identifier not valid';
      Packets: [PT_CONNACK]),
    (Value: 134; Name: 'Bad user name or password'; Packets: [PT_CONNACK]),
    (Value: 135; Name: 'Not authorized'; Packets: [PT_CONNACK, PT_PUBACK,
      PT_PUBREC, PT_SUBACK, PT_UNSUBACK, PT_DISCONNECT]),
    (Value: 136; Name: 'Server unavailable'; Packets: [PT_CONNACK]),
    (Value: 137; Name: 'Server busy'; Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 138; Name: 'Banned'; Packets: [PT_CONNACK]),
    (Value: 139; Name: 'Server shutting down'; Packets: [PT_DISCONNECT]),
    (Value: 140; Name: 'Bad authentication method';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 141; Name: 'Keep alive timeout'; Packets: [PT_DISCONNECT]),
    (Value: 142; Name: 'Session taken over'; Packets: [PT_DISCONNECT]),
    (Value: 143; Name: 'Topic filter invalid';
      Packets: [PT_SUBACK, PT_UNSUBACK, PT_DISCONNECT]),
    (Value: 144; Name: 'Topic name invalid';
      Packets: [PT_CONNACK, PT_PUBACK, PT_PUBREC, PT_DISCONNECT]),
    (Value: 145; Name: 'Packet identifier in use';
      Packets: [PT_PUBACK, PT_PUBREC, PT_SUBACK, PT_UNSUBACK]),
    (Value: 146; Name: 'Packet identifier not found';
      Packets: [PT_PUBREL, PT_PUBCOMP]),
    (Value: 147; Name: 'Receive maximum exceeded';
      Packets: [PT_DISCONNECT]),
    (Value: 148; Name: 'Topic alias invalid'; Packets: [PT_DISCONNECT]),
    (Value: 149; Name: 'Packet too large';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 150; Name: 'Message rate too high'; Packets: [PT_DISCONNECT]),
    (Value: 151; Name: 'Quota exceeded'; Packets: [PT_CONNACK, PT_PUBACK,
      PT_PUBREC, PT_SUBACK, PT_DISCONNECT]),
    (Value: 152; Name: 'Administrative action'; Packets: [PT_DISCONNECT]),
    (Value: 153; Name: 'Payload format invalid';
      Packets: [PT_PUBACK, PT_PUBREC, PT_DISCONNECT]),
    (Value: 154; Name: 'Retain not supported';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 155; Name: 'QoS not supported';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 156; Name: 'Use another server';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 157; Name: 'Server moved';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 158; Name: 'Shared subscription not supported';
      Packets: [PT_SUBACK, PT_DISCONNECT]),
    (Value: 159; Name: 'Connection rate exceeded';
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Value: 160; Name: 'Maximum connect time'; Packets: [PT_DISCONNECT]),
    (Value: 161; Name: 'Subscription identifiers not supported';
      Packets: [PT_SUBACK, PT_DISCONNECT]),
    (Value: 162; Name: 'Wildcard subscription not supported';
      Packets: [PT_SUBACK, PT_DISCONNECT]));

  { in the order in which they go into a packet }
  PROPS: array[0..26] of TPropRow = (
    (Id: 1; Name: 'PayloadFormatIndicator'; Kind: pkByte;
      Packets: [PT_PUBLISH, WILL]),
    (Id: 2; Name: 'MessageExpiryInterval'; Kind: pkLong;
      Packets: [PT_PUBLISH, WILL]),
    (Id: 3; Name: 'ContentType'; Kind: pkText;
      Packets: [PT_PUBLISH, WILL]),
    (Id: 8; Name: 'ResponseTopic'; Kind: pkText;
      Packets: [PT_PUBLISH, WILL]),
    (Id: 9; Name: 'CorrelationData'; Kind: pkBytes;
      Packets: [PT_PUBLISH, WILL]),
    (Id: 11; Name: 'SubscriptionIdentifier'; Kind: pkLength;
      Packets: [PT_PUBLISH, PT_SUBSCRIBE]),
    (Id: 17; Name: 'SessionExpiryInterval'; Kind: pkLong;
      Packets: [PT_CONNECT, PT_CONNACK, PT_DISCONNECT]),
    (Id: 18; Name: 'AssignedClientIdentifier'; Kind: pkText;
      Packets: [PT_CONNACK]),
    (Id: 19; Name: 'ServerKeepAlive'; Kind: pkWord; Packets: [PT_CONNACK]),
    (Id: 21; Name: 'AuthenticationMethod'; Kind: pkText;
      Packets: [PT_CONNECT, PT_CONNACK, PT_AUTH]),
    (Id: 22; Name: 'AuthenticationData'; Kind: pkBytes;
      Packets: [PT_CONNECT, PT_CONNACK, PT_AUTH]),
    (Id: 23; Name: 'RequestProblemInformation'; Kind: pkByte;
      Packets: [PT_CONNECT]),
    (Id: 24; Name: 'WillDelayInterval'; Kind: pkLong; Packets: [WILL]),
    (Id: 25; Name: 'RequestResponseInformation'; Kind: pkByte;
      Packets: [PT_CONNECT]),
    (Id: 26; Name: 'ResponseInformation'; Kind: pkText;
      Packets: [PT_CONNACK]),
    (Id: 28; Name: 'ServerReference'; Kind: pkText;
      Packets: [PT_CONNACK, PT_DISCONNECT]),
    (Id: 31; Name: 'ReasonString'; Kind: pkText;
      Packets: [PT_CONNACK, PT_PUBACK, PT_PUBREC, PT_PUBREL, PT_PUBCOMP,
      PT_SUBACK, PT_UNSUBACK, PT_DISCONNECT, PT_AUTH]),
    (Id: 33; Name: 'ReceiveMaximum'; Kind: pkWord;
      Packets: [PT_CONNECT, PT_CONNACK]),
    (Id: 34; Name: 'TopicAliasMaximum'; Kind: pkWord;
      Packets: [PT_CONNECT, PT_CONNACK]),
    (Id: 35; Name: 'TopicAlias'; Kind: pkWord; Packets: [PT_PUBLISH]),
    (Id: 36; Name: 'MaximumQoS'; Kind: pkByte; Packets: [PT_CONNACK]),
    (Id: 37; Name: 'RetainAvailable'; Kind: pkByte; Packets: [PT_CONNACK]),
    (Id: 38; Name: 'UserProperty'; Kind: pkPair;
      Packets: [PT_CONNECT, PT_CONNACK, PT_PUBLISH, PT_PUBACK, PT_PUBREC,
      PT_PUBREL, PT_PUBCOMP, PT_SUBSCRIBE, PT_SUBACK, PT_UNSUBSCRIBE,
      PT_UNSUBACK, PT_DISCONNECT, PT_AUTH, WILL]),
    (Id: 39; Name: 'MaximumPacketSize'; Kind: pkLong;
      Packets: [PT_CONNECT, PT_CONNACK]),
    (Id: 40; Name: 'WildcardSubscriptionAvailable'; Kind: pkByte;
      Packets: [PT_CONNACK]),
    (Id: 41; Name: 'SubscriptionIdentifierAvailable'; Kind: pkByte;
      Packets: [PT_CONNACK]),
    (Id: 42; Name: 'SharedSubscriptionAvailable'; Kind: pkByte;
      Packets: [PT_CONNACK]));

{ ---- names and texts ---- }

function ErrorString(Code: Integer): string;
begin
  case Code of
    MQTT_ERR_SUCCESS: Result := 'No error.';
    MQTT_ERR_NOMEM: Result := 'Out of memory.';
    MQTT_ERR_PROTOCOL: Result := 'A network protocol error occurred when '
      + 'communicating with the broker.';
    MQTT_ERR_INVAL: Result := 'Invalid function arguments provided.';
    MQTT_ERR_NO_CONN: Result := 'The client is not currently connected.';
    MQTT_ERR_CONN_REFUSED: Result := 'The connection was refused.';
    MQTT_ERR_NOT_FOUND: Result := 'Message not found (internal error).';
    MQTT_ERR_CONN_LOST: Result := 'The connection was lost.';
    MQTT_ERR_TLS: Result := 'A TLS error occurred.';
    MQTT_ERR_PAYLOAD_SIZE: Result := 'Payload too large.';
    MQTT_ERR_NOT_SUPPORTED: Result := 'This feature is not supported.';
    MQTT_ERR_AUTH: Result := 'Authorisation failed.';
    MQTT_ERR_ACL_DENIED: Result := 'Access denied by ACL.';
    MQTT_ERR_ERRNO: Result := 'Error defined by errno.';
    MQTT_ERR_QUEUE_SIZE: Result := 'Message queue full.';
    MQTT_ERR_KEEPALIVE: Result := 'Client or broker did not communicate '
      + 'in the keepalive interval.';
  else
    Result := 'Unknown error.';
  end;
end;

function ConnackString(Code: Integer): string;
begin
  case Code of
    CONNACK_ACCEPTED: Result := 'Connection Accepted.';
    CONNACK_REFUSED_PROTOCOL_VERSION:
      Result := 'Connection Refused: unacceptable protocol version.';
    CONNACK_REFUSED_IDENTIFIER_REJECTED:
      Result := 'Connection Refused: identifier rejected.';
    CONNACK_REFUSED_SERVER_UNAVAILABLE:
      Result := 'Connection Refused: broker unavailable.';
    CONNACK_REFUSED_BAD_USERNAME_PASSWORD:
      Result := 'Connection Refused: bad user name or password.';
    CONNACK_REFUSED_NOT_AUTHORIZED:
      Result := 'Connection Refused: not authorised.';
  else
    Result := 'Connection Refused: unknown reason.';
  end;
end;

function PacketName(PacketType: Byte): string;
begin
  if PacketType <= High(PACKET_NAMES) then
    Result := PACKET_NAMES[PacketType]
  else if PacketType = PT_WILLMESSAGE then
    Result := 'Will'
  else
    Result := 'Unknown';
end;

{ Data as Python shows it }
function Quoted(const Data: RawByteString; IsText: Boolean): string;
var
  C, Quote: Char;
begin
  Quote := '''';
  if (Pos('''', Data) > 0) and (Pos('"', Data) = 0) then
    Quote := '"';
  Result := '';
  for C in Data do
    case C of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
      #0..#8, #11, #12, #14..#31, #127:
        Result := Result + '\x' + LowerCase(HexStr(Ord(C), 2));
      #128..#255:
        if IsText then
          Result := Result + C
        else
          Result := Result + '\x' + LowerCase(HexStr(Ord(C), 2));
    else
      if C = Quote then
        Result := Result + '\';
      Result := Result + C;
    end;
  Result := Quote + Result + Quote;
  if not IsText then
    Result := 'b' + Result;
end;

{ ---- reason codes ---- }

function FindReason(PacketType, Value: Byte): Integer;
var
  I: Integer;
begin
  if PacketType <= 15 then
    for I := 0 to High(REASONS) do
      if (REASONS[I].Value = Value) and (PacketType in REASONS[I].Packets)
      then
        Exit(I);
  Result := -1;
end;

function ReasonCode(PacketType, Value: Byte): TMqttReason;
begin
  if FindReason(PacketType, Value) < 0 then
    raise EMqttError.CreateFmt('%s has no reason code %d',
      [PacketName(PacketType), Value]);
  Result.PacketType := PacketType;
  Result.Value := Value;
end;

function ReasonByName(PacketType: Byte; const Name: string): TMqttReason;
var
  I: Integer;
begin
  if PacketType <= 15 then
    for I := 0 to High(REASONS) do
      if (REASONS[I].Name = Name) and (PacketType in REASONS[I].Packets) then
      begin
        Result.PacketType := PacketType;
        Result.Value := REASONS[I].Value;
        Exit;
      end;
  raise EMqttError.Create('Reason code name not found: ' + Name);
end;

function ConnackReason(Code: Integer): TMqttReason;
const
  { the numbers of MQTT 5 for 0 to 5 }
  VALUES: array[0..5] of Byte = (0, 132, 133, 136, 134, 135);
begin
  if (Code >= 0) and (Code <= 5) then
    Result := ReasonCode(PT_CONNACK, VALUES[Code])
  else
    Result := ReasonCode(PT_CONNACK, 128);
end;

function DisconnectReason(Code: Integer): TMqttReason;
begin
  case Code of
    MQTT_ERR_SUCCESS: Result := ReasonCode(PT_DISCONNECT, 0);
    MQTT_ERR_KEEPALIVE: Result := ReasonCode(PT_DISCONNECT, 141);
    MQTT_ERR_PROTOCOL: Result := ReasonCode(PT_DISCONNECT, 130);
  else
    Result := ReasonCode(PT_DISCONNECT, 128);
  end;
end;

function TMqttReason.Name: string;
var
  At: Integer;
begin
  At := FindReason(PacketType, Value);
  if At < 0 then
    Result := IntToStr(Value)
  else
    Result := REASONS[At].Name;
end;

function TMqttReason.IsFailure: Boolean;
begin
  Result := Value >= $80;
end;

function TMqttReason.Repr: string;
begin
  Result := 'ReasonCode(' + PacketName(PacketType) + ', '
    + Quoted(Name, True) + ')';
end;

{ ---- the bytes of a packet ---- }

function PackLength(Value: Int64): RawByteString;
var
  Digit: Byte;
begin
  if (Value < 0) or (Value > MQTT_MAX_LENGTH) then
    raise EPyValueError.CreateFmt('Value %d must be in range 0-268435455',
      [Value]);
  Result := '';
  repeat
    Digit := Value and 127;
    Value := Value shr 7;
    if Value > 0 then
      Digit := Digit or 128;
    Result := Result + Chr(Digit);
  until Value = 0;
end;

function UnpackLength(const Data: RawByteString; var Pos: SizeInt):
  LongWord;
var
  Digit: Byte;
  Shift: Integer;
begin
  Result := 0;
  Shift := 0;
  repeat
    if Shift > 21 then
      raise EMqttMalformed.Create(
        'Variable Byte Integer is more than four bytes long');
    if Pos > Length(Data) then
      raise EMqttMalformed.Create(
        'Not enough data to decode Variable Byte Integer');
    Digit := Ord(Data[Pos]);
    Inc(Pos);
    Result := Result or (LongWord(Digit and 127) shl Shift);
    Inc(Shift, 7);
  until Digit < 128;
end;

function PackWord(Value: Integer): RawByteString;
begin
  if (Value < 0) or (Value > 65535) then
    raise EPyValueError.CreateFmt('Value %d must be in range 0-65535',
      [Value]);
  Result := '';
  SetLength(Result, 2);
  Result[1] := Chr(Value shr 8);
  Result[2] := Chr(Value and 255);
end;

function PackLong(Value: LongWord): RawByteString;
begin
  Result := PackWord(Value shr 16) + PackWord(Value and $FFFF);
end;

function PackText(const Data: RawByteString): RawByteString;
begin
  if Length(Data) > 65535 then
    raise EPyValueError.CreateFmt('A text of %d bytes is too long, the '
      + 'limit is 65535', [Length(Data)]);
  Result := PackWord(Length(Data)) + Data;
end;

function IsUtf8(const Data: RawByteString): Boolean;
var
  I, More: SizeInt;
  Low, High: Byte;
begin
  I := 1;
  while I <= Length(Data) do
  begin
    { the limits of the second byte keep out the surrogates, longer forms
      than needed and what is above U+10FFFF }
    Low := $80;
    High := $BF;
    case Ord(Data[I]) of
      $00..$7F: More := 0;
      $C2..$DF: More := 1;
      $E0..$EF: More := 2;
      $F0..$F4: More := 3;
    else
      Exit(False);
    end;
    case Ord(Data[I]) of
      $E0: Low := $A0;
      $ED: High := $9F;
      $F0: Low := $90;
      $F4: High := $8F;
    end;
    if I + More > Length(Data) then
      Exit(False);
    Inc(I);
    while More > 0 do
    begin
      if (Ord(Data[I]) < Low) or (Ord(Data[I]) > High) then
        Exit(False);
      Low := $80;
      High := $BF;
      Inc(I);
      Dec(More);
    end;
  end;
  Result := True;
end;

{ Count bytes as a number; Last is the end of what may be read }
function TakeNumber(const Data: RawByteString; var Pos: SizeInt;
  Last: SizeInt; Count: Integer): LongWord;
var
  I: Integer;
begin
  if Pos + Count - 1 > Last then
    raise EMqttMalformed.Create('Not enough data to read a number');
  Result := 0;
  for I := 1 to Count do
  begin
    Result := (Result shl 8) or Ord(Data[Pos]);
    Inc(Pos);
  end;
end;

function TakeBytes(const Data: RawByteString; var Pos: SizeInt;
  Last: SizeInt; IsText: Boolean): RawByteString;
var
  Count: SizeInt;
begin
  if Pos + 1 > Last then
    if IsText then
      raise EMqttMalformed.Create('Not enough data to read string length')
    else
      raise EMqttMalformed.Create(
        'Not enough data to read binary data length');
  Count := TakeNumber(Data, Pos, Last, 2);
  if Pos + Count - 1 > Last then
    if IsText then
      raise EMqttMalformed.Create('Length delimited string too long')
    else
      raise EMqttMalformed.Create('Length delimited binary data too long');
  Result := Copy(Data, Pos, Count);
  Inc(Pos, Count);
  if not IsText then
    Exit;
  if not IsUtf8(Result) then
    raise EMqttMalformed.Create('A text is not valid UTF-8');
  if System.Pos(#0, Result) > 0 then
    raise EMqttMalformed.Create(
      '[MQTT-1.5.4-2] Null found in UTF-8 data');
  if System.Pos(RawByteString(#$EF#$BB#$BF), Result) > 0 then
    raise EMqttMalformed.Create('[MQTT-1.5.4-3] U+FEFF in UTF-8 data');
end;

{ ---- properties ---- }

function PropRow(Id: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(PROPS) do
    if PROPS[I].Id = Id then
      Exit(I);
  Result := -1;
end;

function PropertyName(Id: Integer): string;
var
  Row: Integer;
begin
  Row := PropRow(Id);
  if Row < 0 then
    raise EMqttError.CreateFmt('There is no property %d', [Id]);
  Result := PROPS[Row].Name;
end;

function PropertyId(const Name: string): Integer;
var
  I: Integer;
  Wanted: string;
begin
  Wanted := StringReplace(Name, ' ', '', [rfReplaceAll]);
  for I := 0 to High(PROPS) do
    if PROPS[I].Name = Wanted then
      Exit(PROPS[I].Id);
  Result := -1;
end;

constructor TMqttProperties.Create(APacketType: Byte);
begin
  inherited Create;
  FPacketType := APacketType;
end;

function TMqttProperties.Clone: TMqttProperties;
begin
  Result := TMqttProperties.Create(FPacketType);
  Result.FThere := FThere;
  Result.FNumbers := FNumbers;
  Result.FTexts := FTexts;
  Result.FPairs := Copy(FPairs);
  Result.FIds := Copy(FIds);
end;

function TMqttProperties.Has(Id: Integer): Boolean;
begin
  Result := (Id >= 1) and (Id <= High(FThere)) and FThere[Id];
end;

procedure TMqttProperties.Remove(Id: Integer);
begin
  if not Has(Id) then
    Exit;
  FThere[Id] := False;
  FNumbers[Id] := 0;
  FTexts[Id] := '';
  if Id = PROP_USER_PROPERTY then
    FPairs := nil;
  if Id = PROP_SUBSCRIPTION_IDENTIFIER then
    FIds := nil;
end;

procedure TMqttProperties.Clear;
var
  I: Integer;
begin
  for I := 1 to High(FThere) do
    Remove(I);
end;

function TMqttProperties.IsEmpty: Boolean;
var
  I: Integer;
begin
  for I := 1 to High(FThere) do
    if FThere[I] then
      Exit(False);
  Result := True;
end;

procedure TMqttProperties.CheckPacket(Id: Integer);
var
  Packet: Integer;
begin
  Packet := FPacketType;
  if Packet = PT_WILLMESSAGE then
    Packet := WILL
  else if Packet = WILL then
    Packet := 16;
  if (Packet > 15) or not (Packet in PROPS[PropRow(Id)].Packets) then
    raise EMqttError.CreateFmt(
      'Property %s does not apply to packet type %s',
      [PropertyName(Id), PacketName(FPacketType)]);
end;

function TMqttProperties.GetNumber(Id: Integer): Int64;
begin
  Result := FNumbers[Id];
end;

procedure TMqttProperties.SetNumber(Id: Integer; Value: Int64);
var
  Low, High: Int64;
begin
  CheckPacket(Id);
  Low := 0;
  case Id of
    PROP_RECEIVE_MAXIMUM, PROP_TOPIC_ALIAS:
      begin
        Low := 1;
        High := 65535;
      end;
    PROP_MAXIMUM_PACKET_SIZE, PROP_SUBSCRIPTION_IDENTIFIER:
      begin
        Low := 1;
        High := MQTT_MAX_LENGTH;
      end;
    PROP_REQUEST_RESPONSE_INFORMATION, PROP_REQUEST_PROBLEM_INFORMATION,
    PROP_PAYLOAD_FORMAT_INDICATOR:
      High := 1;
  else
    case PROPS[PropRow(Id)].Kind of
      pkByte: High := 255;
      pkWord: High := 65535;
    else
      High := $FFFFFFFF;
    end;
  end;
  if (Value < Low) or (Value > High) then
    if High = 1 then
      raise EMqttError.CreateFmt('%s property value must be 0 or 1',
        [PropertyName(Id)])
    else
      raise EMqttError.CreateFmt(
        '%s property value must be in the range %d-%d',
        [PropertyName(Id), Low, High]);
  FNumbers[Id] := Value;
  FThere[Id] := True;
end;

function TMqttProperties.GetText(Id: Integer): RawByteString;
begin
  Result := FTexts[Id];
end;

procedure TMqttProperties.SetText(Id: Integer; const Value: RawByteString);
begin
  CheckPacket(Id);
  FTexts[Id] := Value;
  FThere[Id] := True;
end;

procedure TMqttProperties.AddUserProperty(const Name, Value: string);
var
  N: Integer;
begin
  CheckPacket(PROP_USER_PROPERTY);
  N := Length(FPairs);
  SetLength(FPairs, N + 1);
  FPairs[N].Name := Name;
  FPairs[N].Value := Value;
  FThere[PROP_USER_PROPERTY] := True;
end;

procedure TMqttProperties.AddSubscriptionIdentifier(Value: Int64);
var
  N: Integer;
begin
  SetNumber(PROP_SUBSCRIPTION_IDENTIFIER, Value);
  N := Length(FIds);
  SetLength(FIds, N + 1);
  FIds[N] := Value;
end;

function TMqttProperties.UserProperty(const Name: string): string;
var
  I: Integer;
begin
  for I := 0 to High(FPairs) do
    if FPairs[I].Name = Name then
      Exit(FPairs[I].Value);
  Result := '';
end;

function TMqttProperties.Pack: RawByteString;
var
  Row: TPropRow;
  I: Integer;
begin
  Result := '';
  for Row in PROPS do
    if FThere[Row.Id] then
      case Row.Kind of
        pkByte: Result := Result + Chr(Row.Id) + Chr(FNumbers[Row.Id]);
        pkWord:
          Result := Result + Chr(Row.Id) + PackWord(FNumbers[Row.Id]);
        pkLong:
          Result := Result + Chr(Row.Id) + PackLong(FNumbers[Row.Id]);
        pkBytes, pkText:
          Result := Result + Chr(Row.Id) + PackText(FTexts[Row.Id]);
        pkLength:
          for I := 0 to High(FIds) do
            Result := Result + Chr(Row.Id) + PackLength(FIds[I]);
        pkPair:
          for I := 0 to High(FPairs) do
            Result := Result + Chr(Row.Id) + PackText(FPairs[I].Name)
              + PackText(FPairs[I].Value);
      end;
  Result := PackLength(Length(Result)) + Result;
end;

procedure TMqttProperties.Unpack(const Data: RawByteString;
  var Pos: SizeInt);
var
  Count: LongWord;
  Last: SizeInt;
  Id, Row: Integer;
  Name, Value: string;
begin
  Clear;
  Count := UnpackLength(Data, Pos);
  Last := Pos + Count - 1;
  if Last > Length(Data) then
    raise EMqttMalformed.Create('Not enough data to read the properties');
  while Pos <= Last do
  begin
    Id := UnpackLength(Data, Pos);
    Row := PropRow(Id);
    if Row < 0 then
      raise EMqttMalformed.CreateFmt('Unknown property %d', [Id]);
    if FThere[Id] and not (PROPS[Row].Kind in [pkLength, pkPair]) then
      raise EMqttMalformed.CreateFmt(
        'Property ''%s'' must not exist more than once', [PROPS[Row].Name]);
    case PROPS[Row].Kind of
      pkByte: SetNumber(Id, TakeNumber(Data, Pos, Last, 1));
      pkWord: SetNumber(Id, TakeNumber(Data, Pos, Last, 2));
      pkLong: SetNumber(Id, TakeNumber(Data, Pos, Last, 4));
      pkBytes: SetText(Id, TakeBytes(Data, Pos, Last, False));
      pkText: SetText(Id, TakeBytes(Data, Pos, Last, True));
      pkLength: AddSubscriptionIdentifier(UnpackLength(Data, Pos));
      pkPair:
        begin
          Name := TakeBytes(Data, Pos, Last, True);
          Value := TakeBytes(Data, Pos, Last, True);
          AddUserProperty(Name, Value);
        end;
    end;
  end;
  if Pos <> Last + 1 then
    raise EMqttMalformed.Create('A property is longer than the properties');
end;

function TMqttProperties.Text: string;
var
  Row: TPropRow;
  I: Integer;
  Value: string;
begin
  Result := '';
  for Row in PROPS do
  begin
    if not FThere[Row.Id] then
      Continue;
    Value := '';
    case Row.Kind of
      pkBytes: Value := Quoted(FTexts[Row.Id], False);
      pkText: Value := FTexts[Row.Id];
      pkLength:
        begin
          for I := 0 to High(FIds) do
          begin
            if I > 0 then
              Value := Value + ', ';
            Value := Value + IntToStr(FIds[I]);
          end;
          Value := '[' + Value + ']';
        end;
      pkPair:
        begin
          for I := 0 to High(FPairs) do
          begin
            if I > 0 then
              Value := Value + ', ';
            Value := Value + '(' + Quoted(FPairs[I].Name, True) + ', '
              + Quoted(FPairs[I].Value, True) + ')';
          end;
          Value := '[' + Value + ']';
        end;
    else
      Value := IntToStr(FNumbers[Row.Id]);
    end;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Row.Name + ' : ' + Value;
  end;
  Result := '[' + Result + ']';
end;

{ ---- subscriptions and messages ---- }

function SubscribeOptions(QoS: Integer; NoLocal, RetainAsPublished: Boolean;
  RetainHandling: Integer): TMqttSubscribeOptions;
begin
  Result.QoS := QoS;
  Result.NoLocal := NoLocal;
  Result.RetainAsPublished := RetainAsPublished;
  Result.RetainHandling := RetainHandling;
  Result.Pack;
end;

function TMqttSubscribeOptions.Pack: Byte;
begin
  if (RetainHandling < 0) or (RetainHandling > 2) then
    raise EPyValueError.CreateFmt(
      'Retain handling should be 0, 1 or 2, not %d', [RetainHandling]);
  if (QoS < 0) or (QoS > 2) then
    raise EPyValueError.CreateFmt('QoS should be 0, 1 or 2, not %d', [QoS]);
  Result := (RetainHandling shl 4) or (Ord(RetainAsPublished) shl 3)
    or (Ord(NoLocal) shl 2) or QoS;
end;

procedure TMqttSubscribeOptions.Unpack(Value: Byte);
begin
  RetainHandling := (Value shr 4) and 3;
  RetainAsPublished := Value and 8 <> 0;
  NoLocal := Value and 4 <> 0;
  QoS := Value and 3;
  { checks them }
  Pack;
end;

function TMqttSubscribeOptions.Text: string;
begin
  Result := Format('{QoS=%d, noLocal=%s, retainAsPublished=%s, '
    + 'retainHandling=%d}', [QoS, BoolToStr(NoLocal, 'True', 'False'),
    BoolToStr(RetainAsPublished, 'True', 'False'), RetainHandling]);
end;

destructor TMqttMessage.Destroy;
begin
  Properties.Free;
  inherited Destroy;
end;

{ ---- topic filters ---- }

{ the levels of a topic; an empty one is a level too }
function Levels(const Topic: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  SetLength(Result, Topic.CountChar('/') + 1);
  Start := 1;
  for I := 1 to Length(Topic) + 1 do
    if (I > Length(Topic)) or (Topic[I] = '/') then
    begin
      Result[N] := Copy(Topic, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

destructor TMqttMatcher.TNode.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(Children) do
    Children[I].Free;
  inherited Destroy;
end;

{ nil if there is none; At is where it would be }
function TMqttMatcher.TNode.Find(const AName: string; out At: Integer):
  TNode;
var
  Low, High, Middle, Order: Integer;
begin
  Low := 0;
  High := Length(Children) - 1;
  while Low <= High do
  begin
    Middle := (Low + High) div 2;
    Order := CompareStr(Children[Middle].Name, AName);
    if Order = 0 then
    begin
      At := Middle;
      Exit(Children[Middle]);
    end;
    if Order < 0 then
      Low := Middle + 1
    else
      High := Middle - 1;
  end;
  At := Low;
  Result := nil;
end;

constructor TMqttMatcher.Create(AOwnsValues: Boolean);
begin
  inherited Create;
  FOwnsValues := AOwnsValues;
  FRoot := TNode.Create;
end;

destructor TMqttMatcher.Destroy;
begin
  if FOwnsValues and (FRoot <> nil) then
    FreeValues(FRoot);
  FRoot.Free;
  inherited Destroy;
end;

procedure TMqttMatcher.FreeValues(Node: TNode);
var
  I: Integer;
begin
  FreeAndNil(Node.Value);
  for I := 0 to High(Node.Children) do
    FreeValues(Node.Children[I]);
end;

procedure TMqttMatcher.Add(const Filter: string; Value: TObject);
var
  Node, Child: TNode;
  Part: string;
  At: Integer;
begin
  if Value = nil then
    raise EPyValueError.Create('A topic filter needs a value');
  Node := FRoot;
  for Part in Levels(Filter) do
  begin
    Child := Node.Find(Part, At);
    if Child = nil then
    begin
      Child := TNode.Create;
      Child.Name := Part;
      Insert(Child, Node.Children, At);
    end;
    Node := Child;
  end;
  if FOwnsValues and (Node.Value <> Value) then
    Node.Value.Free;
  Node.Value := Value;
end;

function TMqttMatcher.Find(const Filter: string): TObject;
var
  Node: TNode;
  Part: string;
  At: Integer;
begin
  Node := FRoot;
  for Part in Levels(Filter) do
  begin
    Node := Node.Find(Part, At);
    if Node = nil then
      Exit(nil);
  end;
  Result := Node.Value;
end;

function TMqttMatcher.Remove(const Filter: string): Boolean;
var
  Parts: TStringArray;
  Path: array of TNode;
  I, At: Integer;
  Node: TNode;
begin
  Parts := Levels(Filter);
  Path := nil;
  SetLength(Path, Length(Parts) + 1);
  Path[0] := FRoot;
  for I := 0 to High(Parts) do
  begin
    Path[I + 1] := Path[I].Find(Parts[I], At);
    if Path[I + 1] = nil then
      Exit(False);
  end;
  Node := Path[High(Path)];
  if Node.Value = nil then
    Exit(False);
  if FOwnsValues then
    Node.Value.Free;
  Node.Value := nil;
  { the branches that nobody needs any more }
  for I := High(Parts) downto 0 do
  begin
    Node := Path[I + 1];
    if (Node.Value <> nil) or (Length(Node.Children) > 0) then
      Break;
    Path[I].Find(Parts[I], At);
    Delete(Path[I].Children, At, 1);
    Node.Free;
  end;
  Result := True;
end;

procedure TMqttMatcher.Search(Node: TNode; const Parts: TStringArray;
  Level: Integer; Normal: Boolean; var Found: TObjects);
var
  At: Integer;
  Child: TNode;
begin
  if Level = Length(Parts) then
  begin
    if Node.Value <> nil then
      Insert(Node.Value, Found, Length(Found));
  end
  else
  begin
    Child := Node.Find(Parts[Level], At);
    if Child <> nil then
      Search(Child, Parts, Level + 1, Normal, Found);
    if Normal or (Level > 0) then
    begin
      Child := Node.Find('+', At);
      if Child <> nil then
        Search(Child, Parts, Level + 1, Normal, Found);
    end;
  end;
  if Normal or (Level > 0) then
  begin
    Child := Node.Find('#', At);
    if (Child <> nil) and (Child.Value <> nil) then
      Insert(Child.Value, Found, Length(Found));
  end;
end;

function TMqttMatcher.Match(const Topic: string): TObjects;
begin
  Result := nil;
  { a topic such as $SYS/uptime matches no filter that starts with a
    wildcard }
  Search(FRoot, Levels(Topic), 0, Copy(Topic, 1, 1) <> '$', Result);
end;

function TopicMatchesSub(const Sub, Topic: string): Boolean;
var
  Matcher: TMqttMatcher;
begin
  Matcher := TMqttMatcher.Create;
  try
    Matcher.Add(Sub, Matcher);
    Result := Length(Matcher.Match(Topic)) > 0;
  finally
    Matcher.Free;
  end;
end;

{ ---- packets of a broker ---- }

{ an error of the values in a packet is an error of the packet }
procedure Malformed(E: Exception);
begin
  { DOWNPORT: raise -> error code }
  raise EMqttMalformed.Create(E.Message);
end;

function DecodePublish(Header: Byte; const Packet: RawByteString;
  Version: Integer): TMqttMessage;
var
  At, Count: SizeInt;
begin
  Result := TMqttMessage.Create;
  try
    Result.Dup := Header and 8 <> 0;
    Result.QoS := (Header and 6) shr 1;
    Result.Retain := Header and 1 <> 0;
    At := 1;
    Count := TakeNumber(Packet, At, Length(Packet), 2);
    if At + Count - 1 > Length(Packet) then
      raise EMqttMalformed.Create('The topic is longer than the packet');
    Result.Topic := Copy(Packet, At, Count);
    Inc(At, Count);
    if (Version <> MQTT_V5) and (Result.Topic = '') then
      raise EMqttMalformed.Create('topic can''t be empty in MQTTv3');
    if Result.QoS > 0 then
      Result.Mid := TakeNumber(Packet, At, Length(Packet), 2);
    if Version = MQTT_V5 then
    begin
      Result.Properties := TMqttProperties.Create(PT_PUBLISH);
      Result.Properties.Unpack(Packet, At);
    end;
    Result.Payload := Copy(Packet, At, MaxInt);
  except
    on E: Exception do
    begin
      Result.Free;
      if E is EMqttMalformed then
        raise;
      Malformed(E);
    end;
  end;
end;

{ the properties of a packet at At, which moves on }
function TakeProperties(PacketType: Byte; const Packet: RawByteString;
  var At: SizeInt): TMqttProperties;
begin
  Result := TMqttProperties.Create(PacketType);
  try
    Result.Unpack(Packet, At);
  except
    on E: Exception do
    begin
      Result.Free;
      if E is EMqttMalformed then
        raise;
      Malformed(E);
    end;
  end;
end;

function TakeReason(PacketType: Byte; Value: Char): TMqttReason;
begin
  if FindReason(PacketType, Ord(Value)) < 0 then
    raise EMqttMalformed.CreateFmt('%s has no reason code %d',
      [PacketName(PacketType), Ord(Value)]);
  Result.PacketType := PacketType;
  Result.Value := Ord(Value);
end;

function DecodeConnack(const Packet: RawByteString; Version: Integer;
  out Flags, Code: Byte; out Reason: TMqttReason): TMqttProperties;
var
  At: SizeInt;
begin
  Result := nil;
  if (Version = MQTT_V5) and (Length(Packet) < 2) then
    raise EMqttMalformed.Create('CONNACK packet is too small');
  if (Version <> MQTT_V5) and (Length(Packet) <> 2) then
    raise EMqttMalformed.Create('CONNACK packet size is wrong');
  Flags := Ord(Packet[1]);
  Code := Ord(Packet[2]);
  { 1 comes from a broker that does not know MQTT 5 }
  if (Version <> MQTT_V5) or (Code = 1) then
    Reason := ConnackReason(Code)
  else
  begin
    Reason := TakeReason(PT_CONNACK, Packet[2]);
    At := 3;
    Result := TakeProperties(PT_CONNACK, Packet, At);
  end;
end;

function DecodeDisconnect(const Packet: RawByteString;
  out HasReason: Boolean; out Reason: TMqttReason): TMqttProperties;
var
  At: SizeInt;
begin
  Result := nil;
  Reason := ReasonCode(PT_DISCONNECT, 0);
  HasReason := Packet <> '';
  if not HasReason then
    Exit;
  Reason := TakeReason(PT_DISCONNECT, Packet[1]);
  At := 2;
  if Length(Packet) > 1 then
    Result := TakeProperties(PT_DISCONNECT, Packet, At);
end;

procedure TakeReasons(PacketType: Byte; const Packet: RawByteString;
  At: SizeInt; out Reasons: TMqttReasons);
var
  I: SizeInt;
begin
  Reasons := nil;
  SetLength(Reasons, Length(Packet) - At + 1);
  for I := At to Length(Packet) do
    Reasons[I - At] := TakeReason(PacketType, Packet[I]);
end;

function DecodeSuback(const Packet: RawByteString; Version: Integer;
  out Mid: Integer; out Reasons: TMqttReasons): TMqttProperties;
var
  At: SizeInt;
begin
  Result := nil;
  Reasons := nil;
  At := 1;
  Mid := TakeNumber(Packet, At, Length(Packet), 2);
  if Version = MQTT_V5 then
    Result := TakeProperties(PT_SUBACK, Packet, At);
  try
    TakeReasons(PT_SUBACK, Packet, At, Reasons);
  except
    Result.Free;
    raise;
  end;
end;

function DecodeUnsuback(const Packet: RawByteString; Version: Integer;
  out Mid: Integer; out Reasons: TMqttReasons): TMqttProperties;
var
  At: SizeInt;
begin
  Result := nil;
  Reasons := nil;
  if ((Version = MQTT_V5) and (Length(Packet) < 4))
    or ((Version <> MQTT_V5) and (Length(Packet) <> 2)) then
    raise EMqttMalformed.Create('wrong size of packet');
  At := 1;
  Mid := TakeNumber(Packet, At, Length(Packet), 2);
  if Version <> MQTT_V5 then
    Exit;
  Result := TakeProperties(PT_UNSUBACK, Packet, At);
  try
    TakeReasons(PT_UNSUBACK, Packet, At, Reasons);
  except
    Result.Free;
    raise;
  end;
end;

function DecodeAck(PacketType: Byte; const Packet: RawByteString;
  Version: Integer; out Mid: Integer; out Reason: TMqttReason):
  TMqttProperties;
var
  At: SizeInt;
begin
  Result := nil;
  if ((Version = MQTT_V5) and (Length(Packet) < 2))
    or ((Version <> MQTT_V5) and (Length(Packet) <> 2)) then
    raise EMqttMalformed.Create('wrong size of packet');
  At := 1;
  Mid := TakeNumber(Packet, At, Length(Packet), 2);
  Reason := ReasonCode(PacketType, 0);
  if Length(Packet) > 2 then
    Reason := TakeReason(PacketType, Packet[3]);
  At := 4;
  if Length(Packet) > 3 then
    Result := TakeProperties(PacketType, Packet, At);
end;

end.
