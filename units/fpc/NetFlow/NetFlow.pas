unit NetFlow;

{ NetFlow - records of network traffic that routers export: NetFlow versions
  1, 5 and 9 and IPFIX (original code, from RFC 3954, 7011 and 7012 and
  Cisco's description of the formats).

    Collector := TFlowCollector.Create(9995);
    Packet := Collector.Receive(60);
    for Flow in Packet.Flows do
      WriteLn(Flow.ToString);

  A flow is a list of fields. Their numbers and names are those of the IPFIX
  registry for every version, sourceIPv4Address for one; the few that
  programs ask for most have functions of their own. Versions 9 and 10 (that
  is IPFIX) describe their records by templates, which come now and then in
  packets of their own: TFlowDecoder remembers them for each exporter, and
  Packet.Unknown counts the sets that it could not read yet.

  TFlowTable adds up traffic, for the hosts that send most or anything
  else. EncodeVersion5 makes packets, for tests and for simple exporters.
  The unit SFlow reads sFlow.

  Not here: export of version 9 and IPFIX, their transport over TCP and
  SCTP, the structured data of RFC 6313 (given as bytes), aggregation
  schemes of version 8. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, IpAddress, SocketX;

const
  { some numbers of fields }
  FLOW_OCTETS = 1;
  FLOW_PACKETS = 2;
  FLOW_PROTOCOL = 4;
  FLOW_TOS = 5;
  FLOW_TCP_FLAGS = 6;
  FLOW_SOURCE_PORT = 7;
  FLOW_SOURCE_IPV4 = 8;
  FLOW_SOURCE_PREFIX = 9;
  FLOW_INPUT = 10;
  FLOW_DESTINATION_PORT = 11;
  FLOW_DESTINATION_IPV4 = 12;
  FLOW_DESTINATION_PREFIX = 13;
  FLOW_OUTPUT = 14;
  FLOW_NEXT_HOP_IPV4 = 15;
  FLOW_SOURCE_AS = 16;
  FLOW_DESTINATION_AS = 17;
  { milliseconds since the exporter started }
  FLOW_LAST = 21;
  FLOW_FIRST = 22;
  FLOW_SOURCE_IPV6 = 27;
  FLOW_DESTINATION_IPV6 = 28;

type
  { a packet that does not follow the rules }
  EFlowError = class(Exception);

  TFlowKind = (fkBytes, fkUnsigned, fkSigned, fkFloat, fkBoolean, fkMac,
    fkString, fkIp, fkSeconds, fkMilliseconds, fkNtp);

  TFlowField = record
    Id: Word;
    { 0 for the fields of the registry, else the number of a company }
    Enterprise: UInt32;
    { of an options record: what the record is about }
    Scope: Boolean;
    { as it stands in the packet }
    Data: string;
    { 'sourceIPv4Address'; 'field 12.4711' for what the registry lacks }
    function Name: string;
    function Kind: TFlowKind;
    { numbers of up to 8 bytes, also the times }
    function AsUInt: UInt64;
    { addresses, numbers, strings; other bytes in hexadecimal }
    function Text: string;
  end;

  TFlow = record
    Fields: array of TFlowField;
    { from an options record: about the exporter, not about traffic }
    IsOption: Boolean;
    { index of a field, or -1 }
    function IndexOf(Id: Word; Enterprise: UInt32 = 0): Integer;
    function Has(Id: Word): Boolean;
    { 0 and '' if the field is missing }
    function Num(Id: Word): UInt64;
    function Text(Id: Word): string;
    function Text(const Name: string): string;
    { of either version of IP }
    function Source: string;
    function Destination: string;
    function SourcePort: Integer;
    function DestinationPort: Integer;
    function Protocol: Integer;
    { 'tcp', 'udp', 'icmp' or the number }
    function ProtocolName: string;
    { whichever counter the exporter uses }
    function Packets: UInt64;
    function Octets: UInt64;
    { seconds from the first packet to the last; 0 if not told }
    function Duration: Double;
    { 10.0.0.9:35676 -> 10.0.0.5:8000 tcp 6 packets 463 bytes }
    function ToString: string;
    procedure Add(Id: Word; const Data: string);
    procedure AddNum(Id: Word; Value: UInt64; Size: Integer);
  end;
  TFlows = array of TFlow;

  TFlowPacket = record
    Version: Integer;
    { milliseconds since the exporter started; IPFIX does not tell }
    SysUpTime: UInt32;
    { when it was sent, in seconds since 1970 and nanoseconds }
    UnixSeconds, UnixNanoseconds: UInt32;
    { the count of flows (1, 5, 10) or packets (9) sent before }
    Sequence: UInt32;
    { of version 5 }
    EngineType, EngineId: Byte;
    SamplingInterval: Word;
    { the source ID of version 9, the observation domain of IPFIX }
    SourceId: UInt32;
    { the address of the sender, if the packet came by a collector }
    Exporter: string;
    Flows: TFlows;
    { how many templates came with it }
    Templates: Integer;
    { how many sets were left out, because their template did not come yet }
    Unknown: Integer;
  end;

  { knows the templates that came before }
  TFlowDecoder = class
  private type
    TField = record
      Id, Size: Word;
      Enterprise: UInt32;
      Scope: Boolean;
    end;
    TTemplate = record
      Exporter: string;
      Version: Integer;
      SourceId: UInt32;
      Id: Word;
      IsOption: Boolean;
      Fields: array of TField;
    end;
  private
    FTemplates: array of TTemplate;
    function FindTemplate(const Packet: TFlowPacket; Id: Word): Integer;
    procedure Remember(const Template: TTemplate);
    procedure ReadTemplates(var Packet: TFlowPacket; const Data: string;
      IsOption: Boolean);
    procedure ReadRecords(var Packet: TFlowPacket; const Data: string;
      Id: Word);
    procedure ReadSets(var Packet: TFlowPacket; const Data: string);
    function GetTemplateCount: Integer;
  public
    { Exporter tells apart devices whose templates have the same numbers }
    function Decode(const Data: string; const Exporter: string = ''):
      TFlowPacket;
    procedure ForgetTemplates;
    property TemplateCount: Integer read GetTemplateCount;
  end;

  { waits for packets on a UDP port }
  TFlowCollector = class
  private
    FSocket: TPySocket;
    FDecoder: TFlowDecoder;
    FMalformed: Int64;
    function GetPort: Integer;
  public
    { port 0 takes a free one }
    constructor Create(APort: Integer = 2055;
      const Address: string = '0.0.0.0');
    destructor Destroy; override;
    { the next packet; False if none came within Timeout seconds. Packets
      that cannot be read are counted and passed over }
    function TryReceive(out Packet: TFlowPacket; Timeout: Double): Boolean;
    { the same; raises EPyTimeoutError }
    function Receive(Timeout: Double): TFlowPacket;
    property Port: Integer read GetPort;
    property Malformed: Int64 read FMalformed;
  end;

  TFlowTotal = record
    Key: string;
    Octets, Packets, Flows: UInt64;
  end;
  TFlowTotals = array of TFlowTotal;

  { what the traffic is added up by }
  TFlowKey = (fySource, fyDestination, fyConversation, fySourcePort,
    fyDestinationPort, fyProtocol, fyInput, fyOutput);

  { sums of traffic }
  TFlowTable = class
  private
    FKey: TFlowKey;
    FTotals: TFlowTotals;
    FCount: Integer;
  public
    constructor Create(Key: TFlowKey = fySource);
    { records about the exporter are passed over }
    procedure Add(const Flow: TFlow);
    procedure Add(const Flows: TFlows);
    procedure AddTotal(const Key: string; Octets, Packets: UInt64);
    { the largest by octets, at most Limit of them; all for 0 }
    function Top(Limit: Integer = 10): TFlowTotals;
    property Count: Integer read FCount;
  end;

{ a flow for EncodeVersion5 }
function MakeFlow(const Source: string; SourcePort: Integer;
  const Destination: string; DestinationPort, Protocol: Integer;
  Packets, Octets: UInt32): TFlow;
{ a packet of version 5 with at most 30 flows over IPv4. Of Packet the head
  and the flows are used; missing fields become 0 }
function EncodeVersion5(const Packet: TFlowPacket): string;
{ name of a field of the registry, '' if it has none, and back (0) }
function FieldName(Id: Word): string;
function FieldId(const Name: string): Word;

implementation

{$I flow_elements.inc}

const
  { a field of IPFIX whose length stands before each value }
  VARIABLE = 65535;
  { the number that marks a field of the way back, RFC 5103 }
  REVERSE = 29305;

{ ---- Reading ---- }

procedure Need(Condition: Boolean; const Message: string);
begin
  if not Condition then
    raise EFlowError.Create(Message);
end;

{ a number of Size bytes at Position }
function Num(const S: string; Position, Size: SizeInt): UInt64;
var
  I: SizeInt;
begin
  { every read goes through here, so no packet leads beyond its end }
  Need((Position >= 1) and (Position + Size - 1 <= Length(S)),
    'the packet ends too early');
  Result := 0;
  { the highest byte first }
  for I := Position to Position + Size - 1 do
    Result := (Result shl 8) or Ord(S[I]);
end;

function NumText(Value: UInt64; Size: Integer): string;
var
  I: Integer;
begin
  Result := '';
  { the same back again }
  for I := Size - 1 downto 0 do
    Result := Result + Chr((Value shr (8 * I)) and 255);
end;

{ ---- Names ---- }

function ElementIndex(Id: Word): Integer;
var
  Low, High, Middle: Integer;
begin
  { the table is sorted by number }
  Low := System.Low(ELEMENTS);
  High := System.High(ELEMENTS);
  while Low <= High do
  begin
    Middle := (Low + High) div 2;
    if ELEMENTS[Middle].Id = Id then
      Exit(Middle);
    if ELEMENTS[Middle].Id < Id then
      Low := Middle + 1
    else
      High := Middle - 1;
  end;
  Result := -1;
end;

function FieldName(Id: Word): string;
var
  I: Integer;
begin
  Result := '';
  I := ElementIndex(Id);
  if I >= 0 then
    Result := ELEMENTS[I].Name;
end;

function FieldId(const Name: string): Word;
var
  I: Integer;
begin
  { by name the table is not sorted, but this is rarely needed }
  for I := Low(ELEMENTS) to High(ELEMENTS) do
    if ELEMENTS[I].Name = Name then
      Exit(ELEMENTS[I].Id);
  Result := 0;
end;

{ ---- Fields ---- }

function TFlowField.Name: string;
begin
  Result := '';
  { the way back uses the same numbers as the way there }
  if (Enterprise = 0) or (Enterprise = REVERSE) then
    Result := FieldName(Id);
  if (Result <> '') and (Enterprise = REVERSE) then
    Result := 'reverse' + UpCase(Result[1]) + System.Copy(Result, 2, MaxInt);
  if Result = '' then
    { a field of a company, or one that is too new }
    Result := Format('field %d.%d', [Enterprise, Id]);
end;

function TFlowField.Kind: TFlowKind;
var
  I: Integer;
begin
  { what is not known is shown as bytes }
  Result := fkBytes;
  if (Enterprise = 0) or (Enterprise = REVERSE) then
  begin
    I := ElementIndex(Id);
    if I >= 0 then
      Result := ELEMENTS[I].Kind;
  end;
end;

function TFlowField.AsUInt: UInt64;
begin
  { more than eight bytes would not fit }
  if (Data = '') or (Length(Data) > 8) then
    raise EPyValueError.CreateFmt('%s is not a number', [Name]);
  Result := Num(Data, 1, Length(Data));
end;

function HexText(const S: string; const Separator: string = ''): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    if I > 1 then
      Result := Result + Separator;
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
  end;
end;

function AddressText(const S: string): string;
var
  Bytes: TByteArray;
  I: Integer;
begin
  Bytes := nil;
  SetLength(Bytes, Length(S));
  for I := 1 to Length(S) do
    { a string counts from 1, the array from 0 }
    Bytes[I - 1] := Ord(S[I]);
  Result := IpAddress.IpToString(IpAddress.IpFromPacked(Bytes));
end;

{ a number with sign, whose length may be shortened }
function SignedText(const S: string): string;
var
  Value: UInt64;
begin
  Value := Num(S, 1, Length(S));
  { the bits to the left of a shortened negative number are set again }
  if (Length(S) < 8) and (Ord(S[1]) >= 128) then
    Value := Value or (High(UInt64) shl (8 * Length(S)));
  { only the meaning of the bits changes }
  {$PUSH}{$R-}{$Q-}
  Result := IntToStr(Int64(Value));
  {$POP}
end;

function FloatText(const S: string): string;
var
  Bits32: UInt32;
  Bits64: UInt64;
  { the same bytes, read as a fraction }
  F32: Single absolute Bits32;
  F64: Double absolute Bits64;
begin
  { a fraction may be sent in short form }
  if Length(S) = 4 then
  begin
    Bits32 := UInt32(Num(S, 1, 4));
    Exit(FloatToStr(F32, DefaultFormatSettings));
  end;
  Bits64 := Num(S, 1, 8);
  Result := FloatToStr(F64, DefaultFormatSettings);
end;

{ 2023-11-14T22:13:20 and, where told, a fraction }
function TimeText(Seconds: UInt64; const Fraction: string): string;
var
  Days: UInt64;
begin
  Days := Seconds div 86400;
  { beyond the calendar of FormatDateTime }
  if Days > 2000000 then
    Exit(UIntToStr(Seconds) + Fraction);
  { day 25569 of Pascal is the first of January 1970 }
  Result := FormatDateTime('yyyy"-"mm"-"dd', 25569 + Int64(Days))
    + Format('T%.2d:%.2d:%.2d', [Seconds div 3600 mod 24,
    Seconds div 60 mod 60, Seconds mod 60]) + Fraction;
end;

function TFlowField.Text: string;
var
  Seconds: UInt64;
begin
  { a length that does not fit the kind leads to the hex text at the end }
  case Kind of
    fkUnsigned:
      if (Length(Data) >= 1) and (Length(Data) <= 8) then
        Exit(UIntToStr(AsUInt));
    fkSigned:
      if (Length(Data) >= 1) and (Length(Data) <= 8) then
        Exit(SignedText(Data));
    fkFloat:
      if (Length(Data) = 4) or (Length(Data) = 8) then
        Exit(FloatText(Data));
    fkBoolean:
      { 1 and 2 as in SNMP, not 0 and 1 }
      if Data = #1 then
        Exit('true')
      else if Data = #2 then
        Exit('false');
    fkMac: Exit(HexText(Data, ':'));
    { filled up with zeros }
    fkString: Exit(Data.TrimRight([#0]));
    fkIp:
      if (Length(Data) = 4) or (Length(Data) = 16) then
        Exit(AddressText(Data));
    fkSeconds:
      if (Length(Data) >= 1) and (Length(Data) <= 8) then
        Exit(TimeText(AsUInt, ''));
    fkMilliseconds:
      if (Length(Data) >= 1) and (Length(Data) <= 8) then
        Exit(TimeText(AsUInt div 1000, Format('.%.3d', [AsUInt mod 1000])));
    { seconds since 1900 and a binary fraction }
    fkNtp:
      if Length(Data) = 8 then
      begin
        Seconds := Num(Data, 1, 4);
        { from 1968 on the first bit is set; after 2036 it is not }
        if Seconds < 2208988800 then
          Seconds := Seconds + (UInt64(1) shl 32);
        { from 1900 to 1970; the fraction counts parts of 2 to the power of 32
          }
        Exit(TimeText(Seconds - 2208988800, Format('.%.6d', [(Num(Data, 5, 4)
          * 1000000) shr 32])));
      end;
  end;
  Result := HexText(Data);
end;

{ ---- Flows ---- }

function TFlow.IndexOf(Id: Word; Enterprise: UInt32): Integer;
begin
  { the first field of this number counts }
  for Result := 0 to High(Fields) do
    if (Fields[Result].Id = Id) and (Fields[Result].Enterprise = Enterprise)
      then
      Exit;
  Result := -1;
end;

function TFlow.Has(Id: Word): Boolean;
begin
  Result := IndexOf(Id) >= 0;
end;

function TFlow.Num(Id: Word): UInt64;
var
  I: Integer;
begin
  I := IndexOf(Id);
  if I < 0 then
    Result := 0
  else
    Result := Fields[I].AsUInt;
end;

function TFlow.Text(Id: Word): string;
var
  I: Integer;
begin
  I := IndexOf(Id);
  if I < 0 then
    Result := ''
  else
    Result := Fields[I].Text;
end;

function TFlow.Text(const Name: string): string;
var
  Id: Word;
begin
  Id := FieldId(Name);
  if Id = 0 then
    raise EPyValueError.CreateFmt('no field is called %s', [Name]);
  Result := Text(Id);
end;

function TFlow.Source: string;
begin
  Result := Text(FLOW_SOURCE_IPV4);
  { an exporter that writes both kinds leaves the one it does not use at 0 }
  if (Result = '') or ((Result = '0.0.0.0') and Has(FLOW_SOURCE_IPV6)) then
    Result := Text(FLOW_SOURCE_IPV6);
end;

function TFlow.Destination: string;
begin
  Result := Text(FLOW_DESTINATION_IPV4);
  if (Result = '') or ((Result = '0.0.0.0') and Has(FLOW_DESTINATION_IPV6))
    then
    Result := Text(FLOW_DESTINATION_IPV6);
end;

{ the generic field and those of UDP and TCP alone }
function PortOf(const Flow: TFlow; Any, Udp, Tcp: Word): Integer;
var
  Id: Word;
begin
  Id := Any;
  if not Flow.Has(Id) then
    Id := Udp;
  if not Flow.Has(Id) then
    Id := Tcp;
  Result := Integer(Flow.Num(Id) and $FFFF);
end;

function TFlow.SourcePort: Integer;
begin
  { 180 and 182 are the source ports of UDP and TCP }
  Result := PortOf(Self, FLOW_SOURCE_PORT, 180, 182);
end;

function TFlow.DestinationPort: Integer;
begin
  { 181 and 183 the same for the destination }
  Result := PortOf(Self, FLOW_DESTINATION_PORT, 181, 183);
end;

function TFlow.Protocol: Integer;
begin
  Result := Integer(Num(FLOW_PROTOCOL) and 255);
end;

function TFlow.ProtocolName: string;
begin
  { the names of IANA for the common ones }
  case Protocol of
    1: Result := 'icmp';
    2: Result := 'igmp';
    6: Result := 'tcp';
    17: Result := 'udp';
    41: Result := 'ipv6';
    47: Result := 'gre';
    50: Result := 'esp';
    51: Result := 'ah';
    58: Result := 'ipv6-icmp';
    89: Result := 'ospf';
    103: Result := 'pim';
    132: Result := 'sctp';
  else
    Result := IntToStr(Protocol);
  end;
end;

{ the first of these fields that is there }
function FirstOf(const Flow: TFlow; const Ids: array of Word): UInt64;
var
  Id: Word;
begin
  for Id in Ids do
    if Flow.Has(Id) then
      Exit(Flow.Num(Id));
  Result := 0;
end;

function TFlow.Packets: UInt64;
begin
  { the counters since the last export, the totals, or those of the way out }
  Result := FirstOf(Self, [FLOW_PACKETS, 86, 24]);
end;

function TFlow.Octets: UInt64;
begin
  { the same for bytes }
  Result := FirstOf(Self, [FLOW_OCTETS, 85, 23]);
end;

function TFlow.Duration: Double;
var
  First, Last: UInt64;
begin
  if Has(FLOW_FIRST) and Has(FLOW_LAST) then
  begin
    { the clock of the exporter may have started again }
    First := Num(FLOW_FIRST);
    Last := Num(FLOW_LAST);
    { it counts milliseconds in 32 bits, about 49 days }
    if Last < First then
      Last := Last + (UInt64(1) shl 32);
    Exit((Last - First) / 1000);
  end;
  { 152 and 153 are the start and end in milliseconds since 1970 }
  if Has(152) and Has(153) and (Num(153) >= Num(152)) then
    Exit((Num(153) - Num(152)) / 1000);
  { 150 and 151 the same in seconds }
  if Has(150) and Has(151) and (Num(151) >= Num(150)) then
    Exit(Num(151) - Num(150));
  Result := 0;
end;

function Endpoint(const Address: string; Port: Integer): string;
begin
  { an IPv6 address needs brackets before the port }
  if Pos(':', Address) > 0 then
    Result := Format('[%s]:%d', [Address, Port])
  else
    Result := Format('%s:%d', [Address, Port]);
end;

function TFlow.ToString: string;
var
  I: Integer;
begin
  { a flow in one line; options and flows without IPv4 or IPv6 as a list }
  if not IsOption and (Source <> '') then
  begin
    Result := Endpoint(Source, SourcePort) + ' -> ';
    Result := Result + Endpoint(Destination, DestinationPort);
    Exit(Result + Format(' %s %d packets %d bytes', [ProtocolName, Packets,
      Octets]));
  end;
  Result := '';
  for I := 0 to High(Fields) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Fields[I].Name + ' ' + Fields[I].Text;
  end;
end;

procedure TFlow.Add(Id: Word; const Data: string);
var
  N: Integer;
begin
  N := Length(Fields);
  SetLength(Fields, N + 1);
  Fields[N].Id := Id;
  { 0 is the list of IANA }
  Fields[N].Enterprise := 0;
  Fields[N].Scope := False;
  Fields[N].Data := Data;
end;

procedure TFlow.AddNum(Id: Word; Value: UInt64; Size: Integer);
begin
  Add(Id, NumText(Value, Size));
end;

{ ---- Versions 1 and 5 ---- }

procedure AddFixed(var Flow: TFlow; const Data: string; Position: SizeInt;
  const Ids, Sizes: array of Integer);
var
  I: Integer;
begin
  for I := 0 to High(Ids) do
  begin
    { 0 is for bytes that mean nothing }
    if Ids[I] <> 0 then
      Flow.Add(Ids[I], System.Copy(Data, Position, Sizes[I]));
    { skipped bytes still take their place }
    Inc(Position, Sizes[I]);
  end;
end;

procedure ReadFixed(var Packet: TFlowPacket; const Data: string);
var
  Count, I: Integer;
  Head, Size: SizeInt;
begin
  { the head is the same up to here }
  Count := Integer(Num(Data, 3, 2));
  Packet.SysUpTime := UInt32(Num(Data, 5, 4));
  Packet.UnixSeconds := UInt32(Num(Data, 9, 4));
  Packet.UnixNanoseconds := UInt32(Num(Data, 13, 4));
  if Packet.Version = 1 then
  begin
    Head := 16;
    Size := 48;
    { some exporters fill the records up }
    if Length(Data) = Head + Count * 52 then
      Size := 52;
  end
  else
  begin
    Head := 24;
    Size := 48;
    Packet.Sequence := UInt32(Num(Data, 17, 4));
    Packet.EngineType := Num(Data, 21, 1);
    Packet.EngineId := Num(Data, 22, 1);
    Packet.SamplingInterval := Num(Data, 23, 2);
  end;
  { before the array gets its length, as Count comes from the packet }
  Need(Length(Data) >= Head + Count * Size, 'the packet ends too early');
  SetLength(Packet.Flows, Count);
  for I := 0 to Count - 1 do
  begin
    Packet.Flows[I] := Default(TFlow);
    { both versions begin with the same fields }
    AddFixed(Packet.Flows[I], Data, Head + I * Size + 1, [FLOW_SOURCE_IPV4,
      FLOW_DESTINATION_IPV4, FLOW_NEXT_HOP_IPV4, FLOW_INPUT, FLOW_OUTPUT,
      FLOW_PACKETS, FLOW_OCTETS, FLOW_FIRST, FLOW_LAST, FLOW_SOURCE_PORT,
      FLOW_DESTINATION_PORT], [4, 4, 4, 2, 2, 4, 4, 4, 4, 2, 2]);
    { behind them the order differs }
    if Packet.Version = 1 then
      AddFixed(Packet.Flows[I], Data, Head + I * Size + 37, [0, FLOW_PROTOCOL,
        FLOW_TOS, FLOW_TCP_FLAGS], [2, 1, 1, 1])
    else
      AddFixed(Packet.Flows[I], Data, Head + I * Size + 37, [0,
        FLOW_TCP_FLAGS, FLOW_PROTOCOL, FLOW_TOS, FLOW_SOURCE_AS,
        FLOW_DESTINATION_AS, FLOW_SOURCE_PREFIX, FLOW_DESTINATION_PREFIX],
        [1, 1, 1, 1, 2, 2, 1, 1]);
  end;
end;

{ ---- Version 9 and IPFIX ---- }

function TFlowDecoder.GetTemplateCount: Integer;
begin
  Result := Length(FTemplates);
end;

procedure TFlowDecoder.ForgetTemplates;
begin
  FTemplates := nil;
end;

function TFlowDecoder.FindTemplate(const Packet: TFlowPacket; Id: Word):
  Integer;
begin
  for Result := 0 to High(FTemplates) do
    { the same number can mean something else at another exporter or source }
    if (FTemplates[Result].Id = Id)
      and (FTemplates[Result].SourceId = Packet.SourceId)
      and (FTemplates[Result].Version = Packet.Version)
      and (FTemplates[Result].Exporter = Packet.Exporter) then
      Exit;
  Result := -1;
end;

{ a template without fields takes back the one of this number }
procedure TFlowDecoder.Remember(const Template: TTemplate);
var
  Packet: TFlowPacket;
  I: Integer;
begin
  Packet := Default(TFlowPacket);
  Packet.Version := Template.Version;
  Packet.SourceId := Template.SourceId;
  Packet.Exporter := Template.Exporter;
  I := FindTemplate(Packet, Template.Id);
  if Template.Fields = nil then
  begin
    if I >= 0 then
      System.Delete(FTemplates, I, 1);
  end
  else if I >= 0 then
    { a new template of the same number replaces the old one }
    FTemplates[I] := Template
  else
    System.Insert(Template, FTemplates, Length(FTemplates));
end;

{ the contents of a set of templates }
procedure TFlowDecoder.ReadTemplates(var Packet: TFlowPacket;
  const Data: string; IsOption: Boolean);
var
  P: SizeInt;
  Template: TTemplate;
  Count, Scopes, I: Integer;
  Id: Word;
begin
  P := 1;
  { what is shorter than the head of a template fills up the set }
  while Length(Data) - P + 1 >= 4 do
  begin
    { the origin of the template belongs to its key }
    Template := Default(TTemplate);
    Template.Exporter := Packet.Exporter;
    Template.Version := Packet.Version;
    Template.SourceId := Packet.SourceId;
    Template.IsOption := IsOption;
    Id := Num(Data, P, 2);
    { zeros that fill up the set }
    if Id = 0 then
      Break;
    { 2 and 3 with no fields: IPFIX takes back all templates }
    if (Packet.Version = 10) and (Id in [2, 3]) and (Num(Data, P + 2, 2) = 0)
      then
    begin
      { from the end, as deleting moves the ones behind }
      for I := High(FTemplates) downto 0 do
        if (FTemplates[I].SourceId = Packet.SourceId)
          and (FTemplates[I].Exporter = Packet.Exporter)
          and (FTemplates[I].Version = 10)
          and (FTemplates[I].IsOption = (Id = 3)) then
          System.Delete(FTemplates, I, 1);
      Inc(P, 4);
      Continue;
    end;
    { the lower numbers mark the sets of templates }
    Need(Id >= 256, Format('a template must not have the number %d', [Id]));
    Template.Id := Id;
    Count := Integer(Num(Data, P + 2, 2));
    Inc(P, 4);
    Scopes := 0;
    if IsOption and (Count > 0) then
    begin
      Scopes := Integer(Num(Data, P, 2));
      Inc(P, 2);
      { version 9 tells the length of the scopes and of the options }
      if Packet.Version = 9 then
      begin
        { four bytes for each field: number and length }
        Need((Count mod 4 = 0) and (Scopes mod 4 = 0),
          'a template of options with a wrong length');
        I := Count;
        { version 9 gives both parts in bytes, IPFIX the sum and the scopes }
        Count := (I + Scopes) div 4;
        Scopes := I div 4;
      end;
      Need(Scopes <= Count, 'a template with more scopes than fields');
    end;
    { checked before the array gets its length }
    Need(Count <= Length(Data) div 4, 'the packet ends too early');
    SetLength(Template.Fields, Count);
    for I := 0 to Count - 1 do
    begin
      Template.Fields[I].Id := Num(Data, P, 2);
      Template.Fields[I].Size := Num(Data, P + 2, 2);
      { the scopes come first: what the options are about }
      Template.Fields[I].Scope := I < Scopes;
      Inc(P, 4);
      { the first bit says that the number of a company follows }
      if (Packet.Version = 10) and (Template.Fields[I].Id >= $8000) then
      begin
        Template.Fields[I].Id := Template.Fields[I].Id and $7FFF;
        Template.Fields[I].Enterprise := UInt32(Num(Data, P, 4));
        Inc(P, 4);
      end;
    end;
    Remember(Template);
    Inc(Packet.Templates);
  end;
end;

{ the contents of a set of data }
procedure TFlowDecoder.ReadRecords(var Packet: TFlowPacket;
  const Data: string; Id: Word);
var
  T, I, Count: Integer;
  P, Size, Least: SizeInt;
  Flow: TFlow;
begin
  T := FindTemplate(Packet, Id);
  if T < 0 then
  { its template may still come; the caller sees how many were lost }
  begin
    Inc(Packet.Unknown);
    Exit;
  end;
  { the shortest possible record }
  Least := 0;
  for I := 0 to High(FTemplates[T].Fields) do
    if (FTemplates[T].Fields[I].Size = VARIABLE) and (Packet.Version = 10) then
      { one byte for a length of 0 }
      Inc(Least)
    else
      Inc(Least, FTemplates[T].Fields[I].Size);
  { the loop below would never end }
  Need(Least > 0, 'a template whose records are empty');
  P := 1;
  Count := Length(Packet.Flows);
  { what is shorter fills up the set }
  while Length(Data) - P + 1 >= Least do
  begin
    Flow := Default(TFlow);
    Flow.IsOption := FTemplates[T].IsOption;
    SetLength(Flow.Fields, Length(FTemplates[T].Fields));
    for I := 0 to High(Flow.Fields) do
    begin
      Size := FTemplates[T].Fields[I].Size;
      { the length stands before the value: one byte, or 255 and two more }
      if (Size = VARIABLE) and (Packet.Version = 10) then
      begin
        Size := Num(Data, P, 1);
        Inc(P);
        if Size = 255 then
        begin
          Size := Num(Data, P, 2);
          Inc(P, 2);
        end;
      end;
      { the length may lead beyond the set }
      Need(P + Size - 1 <= Length(Data), 'the packet ends too early');
      Flow.Fields[I].Id := FTemplates[T].Fields[I].Id;
      Flow.Fields[I].Enterprise := FTemplates[T].Fields[I].Enterprise;
      Flow.Fields[I].Scope := FTemplates[T].Fields[I].Scope;
      Flow.Fields[I].Data := System.Copy(Data, P, Size);
      Inc(P, Size);
    end;
    { room for more, so that not every flow copies the array }
    if Count = Length(Packet.Flows) then
      SetLength(Packet.Flows, Count * 2 + 8);
    Packet.Flows[Count] := Flow;
    Inc(Count);
  end;
  { without the room that was not needed }
  SetLength(Packet.Flows, Count);
end;

procedure TFlowDecoder.ReadSets(var Packet: TFlowPacket; const Data: string);
var
  P, Size: SizeInt;
  Id: Word;
  Body: string;
begin
  P := 1;
  while P <= Length(Data) do
  begin
    Id := Num(Data, P, 2);
    { with the head of four bytes }
    Size := Num(Data, P + 2, 2);
    Need((Size >= 4) and (P + Size - 1 <= Length(Data)),
      'a set with a wrong length');
    Body := System.Copy(Data, P + 4, Size - 4);
    Inc(P, Size);
    { a number from 256 on is the one of a template }
    if Id >= 256 then
      ReadRecords(Packet, Body, Id)
    { templates have the number 0 in version 9 and 2 in IPFIX }
    else if Id = 2 * Ord(Packet.Version = 10) then
      ReadTemplates(Packet, Body, False)
    { templates of options have 1 and 3 }
    else if Id = 2 * Ord(Packet.Version = 10) + 1 then
      ReadTemplates(Packet, Body, True);
    { other numbers are kept for later versions }
  end;
end;

function TFlowDecoder.Decode(const Data: string; const Exporter: string):
  TFlowPacket;
var
  Size: SizeInt;
begin
  Result := Default(TFlowPacket);
  Result.Exporter := Exporter;
  Result.Version := Integer(Num(Data, 1, 2));
  case Result.Version of
    1, 5: ReadFixed(Result, Data);
    9:
      begin
        Result.SysUpTime := UInt32(Num(Data, 5, 4));
        Result.UnixSeconds := UInt32(Num(Data, 9, 4));
        Result.Sequence := UInt32(Num(Data, 13, 4));
        Result.SourceId := UInt32(Num(Data, 17, 4));
        { the sets begin behind the head of 20 bytes }
        ReadSets(Result, System.Copy(Data, 21, MaxInt));
      end;
    10:
      begin
        { IPFIX gives its whole length in the head }
        Size := Num(Data, 3, 2);
        Need((Size >= 16) and (Size <= Length(Data)),
          'the packet ends too early');
        Result.UnixSeconds := UInt32(Num(Data, 5, 4));
        Result.Sequence := UInt32(Num(Data, 9, 4));
        Result.SourceId := UInt32(Num(Data, 13, 4));
        ReadSets(Result, System.Copy(Data, 17, Size - 16));
      end;
  else
    raise EFlowError.CreateFmt('version %d is not known here',
      [Result.Version]);
  end;
end;

{ ---- Writing version 5 ---- }

function PackAddress(const Address: string): string;
var
  B: Byte;
begin
  Result := '';
  for B in IpAddress.IpPacked(IpAddress.ParseIpv4Address(Address)) do
    Result := Result + Chr(B);
end;

function MakeFlow(const Source: string; SourcePort: Integer;
  const Destination: string; DestinationPort, Protocol: Integer;
  Packets, Octets: UInt32): TFlow;
begin
  Result := Default(TFlow);
  Result.Add(FLOW_SOURCE_IPV4, PackAddress(Source));
  Result.Add(FLOW_DESTINATION_IPV4, PackAddress(Destination));
  Result.AddNum(FLOW_SOURCE_PORT, SourcePort, 2);
  Result.AddNum(FLOW_DESTINATION_PORT, DestinationPort, 2);
  Result.AddNum(FLOW_PROTOCOL, Protocol, 1);
  Result.AddNum(FLOW_PACKETS, Packets, 4);
  Result.AddNum(FLOW_OCTETS, Octets, 4);
end;

function EncodeVersion5(const Packet: TFlowPacket): string;
const
  { the order of a record; 0 marks bytes that mean nothing }
  IDS: array[0..19] of Integer = (FLOW_SOURCE_IPV4, FLOW_DESTINATION_IPV4,
    FLOW_NEXT_HOP_IPV4, FLOW_INPUT, FLOW_OUTPUT, FLOW_PACKETS, FLOW_OCTETS,
    FLOW_FIRST, FLOW_LAST, FLOW_SOURCE_PORT, FLOW_DESTINATION_PORT, 0,
    FLOW_TCP_FLAGS, FLOW_PROTOCOL, FLOW_TOS, FLOW_SOURCE_AS,
    FLOW_DESTINATION_AS, FLOW_SOURCE_PREFIX, FLOW_DESTINATION_PREFIX, 0);
  SIZES: array[0..19] of Integer = (4, 4, 4, 2, 2, 4, 4, 4, 4, 2, 2, 1, 1, 1,
    1, 2, 2, 1, 1, 2);
var
  I, J: Integer;
  Value: UInt64;
begin
  if Length(Packet.Flows) > 30 then
    { more would not fit into a packet of the network }
    raise EPyValueError.Create('a packet of version 5 holds 30 flows');
  Result := NumText(5, 2) + NumText(Length(Packet.Flows), 2);
  Result := Result + NumText(Packet.SysUpTime, 4);
  Result := Result + NumText(Packet.UnixSeconds, 4);
  Result := Result + NumText(Packet.UnixNanoseconds, 4);
  Result := Result + NumText(Packet.Sequence, 4);
  Result := Result + Chr(Packet.EngineType) + Chr(Packet.EngineId);
  Result := Result + NumText(Packet.SamplingInterval, 2);
  for I := 0 to High(Packet.Flows) do
    for J := 0 to High(IDS) do
    begin
      { a field that the flow lacks is 0 }
      Value := Packet.Flows[I].Num(IDS[J]);
      { rather an error than a wrong number }
      if Value >= UInt64(1) shl (8 * SIZES[J]) then
        raise EPyValueError.CreateFmt('%s does not fit version 5',
          [FieldName(IDS[J])]);
      Result := Result + NumText(Value, SIZES[J]);
    end;
end;

{ ---- The collector ---- }

constructor TFlowCollector.Create(APort: Integer; const Address: string);
begin
  inherited Create;
  FDecoder := TFlowDecoder.Create;
  { a colon only stands in IPv6 addresses }
  if Pos(':', Address) > 0 then
  begin
    FSocket := TPySocket.Create(AF_INET6, SOCK_DGRAM);
    FSocket.Bind(SocketX.Inet6Addr(Address, APort));
  end
  else
  begin
    FSocket := TPySocket.Create(AF_INET, SOCK_DGRAM);
    FSocket.Bind(SocketX.InetAddr(Address, APort));
  end;
end;

destructor TFlowCollector.Destroy;
begin
  FSocket.Free;
  FDecoder.Free;
  inherited Destroy;
end;

function TFlowCollector.GetPort: Integer;
begin
  { with port 0 the system has chosen one }
  Result := FSocket.GetSockName.Port;
end;

function TFlowCollector.TryReceive(out Packet: TFlowPacket;
  Timeout: Double): Boolean;
var
  From: TSockAddress;
  Data: string;
  Deadline, Left: Int64;
begin
  Packet := Default(TFlowPacket);
  { one limit for the whole wait, also when wrong packets arrive }
  Deadline := SocketX.MonotonicNs + Round(Timeout * 1e9);
  repeat
    Left := Deadline - SocketX.MonotonicNs;
    if Left <= 0 then
      Exit(False);
    try
      { only the time that is left }
      FSocket.SetTimeout(Left / 1e9);
      Data := FSocket.RecvFromStr(65535, From);
    except
      on E: EPyTimeoutError do
        Exit(False);
    end;
    try
      { the address of the sender separates the templates of the exporters }
      Packet := FDecoder.Decode(Data, From.Host);
      Exit(True);
    except
      on E: EFlowError do
        { anyone can send to an open port, so a wrong packet is only counted }
        Inc(FMalformed);
    end;
  until False;
end;

function TFlowCollector.Receive(Timeout: Double): TFlowPacket;
begin
  if not TryReceive(Result, Timeout) then
    raise EPyTimeoutError.Create('timed out');
end;

{ ---- Sums ---- }

constructor TFlowTable.Create(Key: TFlowKey);
begin
  inherited Create;
  FKey := Key;
end;

procedure TFlowTable.AddTotal(const Key: string; Octets, Packets: UInt64);
var
  Low, High, Middle, Order: Integer;
begin
  { a binary search }
  { sorted by key }
  Low := 0;
  High := FCount - 1;
  while Low <= High do
  begin
    Middle := (Low + High) div 2;
    Order := CompareStr(FTotals[Middle].Key, Key);
    if Order = 0 then
    begin
      Inc(FTotals[Middle].Octets, Octets);
      { Inc for each part: the key is there already }
      Inc(FTotals[Middle].Packets, Packets);
      Inc(FTotals[Middle].Flows);
      Exit;
    end;
    if Order < 0 then
      Low := Middle + 1
    else
      High := Middle - 1;
  end;
  { Low is the place where the new key belongs }
  System.Insert(Default(TFlowTotal), FTotals, Low);
  Inc(FCount);
  FTotals[Low].Key := Key;
  FTotals[Low].Octets := Octets;
  FTotals[Low].Packets := Packets;
  FTotals[Low].Flows := 1;
end;

procedure TFlowTable.Add(const Flow: TFlow);
var
  Key: string;
begin
  { options say something about the exporter, not about traffic }
  if Flow.IsOption then
    Exit;
  case FKey of
    fySource: Key := Flow.Source;
    fyDestination: Key := Flow.Destination;
    { each direction is a conversation of its own }
    fyConversation:
      begin
        Key := Flow.Source + ' -> ';
        Key := Key + Flow.Destination;
      end;
    fySourcePort: Key := IntToStr(Flow.SourcePort);
    fyDestinationPort: Key := IntToStr(Flow.DestinationPort);
    fyProtocol: Key := Flow.ProtocolName;
    fyInput: Key := Flow.Text(FLOW_INPUT);
  else
    Key := Flow.Text(FLOW_OUTPUT);
  end;
  AddTotal(Key, Flow.Octets, Flow.Packets);
end;

procedure TFlowTable.Add(const Flows: TFlows);
var
  I: Integer;
begin
  for I := 0 to High(Flows) do
    Add(Flows[I]);
end;

{ the larger first, equal ones by key }
function Before(const A, B: TFlowTotal): Boolean;
begin
  if A.Octets <> B.Octets then
    Result := A.Octets > B.Octets
  else
    Result := CompareStr(A.Key, B.Key) < 0;
end;

procedure SortTotals(var T: TFlowTotals; First, Last: Integer);
var
  I, J: Integer;
  Pivot, Other: TFlowTotal;
begin
  if First >= Last then
    Exit;
  I := First;
  J := Last;
  { quicksort around the middle value }
  Pivot := T[(First + Last) div 2];
  repeat
    while Before(T[I], Pivot) do
      Inc(I);
    while Before(Pivot, T[J]) do
      Dec(J);
    if I <= J then
    begin
      Other := T[I];
      T[I] := T[J];
      T[J] := Other;
      Inc(I);
      Dec(J);
    end;
  until I > J;
  SortTotals(T, First, J);
  SortTotals(T, I, Last);
end;

function TFlowTable.Top(Limit: Integer): TFlowTotals;
begin
  { a copy, as the table itself is sorted by key }
  Result := System.Copy(FTotals, 0, FCount);
  SortTotals(Result, 0, High(Result));
  { 0 means all of them }
  if (Limit > 0) and (Limit < Length(Result)) then
    SetLength(Result, Limit);
end;

end.
