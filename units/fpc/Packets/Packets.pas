unit Packets;

{ Packets - network packets built and taken apart layer by layer, in the
  shape of scapy (original code, from RFC 768, 791, 792, 826, 1071, 2131,
  2132, 4443, 4861, 8200 and 9293 and IEEE 802.1Q; none of scapy's is
  translated).

    P := TPacket.Create.IP('192.0.2.1').Tcp(80, 40000, 'S');
    Wire := P.Build;
    Q := TPacket.FromBytes(Wire, LINK_RAW);
    WriteLn(Q.Summary, Q['IP.ttl'], Q.Num['TCP.dport']);
    Q.Show;

  Layers: Ethernet, 802.1Q, ARP, IP, IPv6 with its extension headers, TCP,
  UDP, ICMP, ICMPv6, DNS (unit Dns), BOOTP and DHCP, and Raw for the rest;
  the packet inside an ICMP error too. A field is named 'Layer.field' with
  the names that scapy has; P[...] is its text and P.Num[...] its number.

  Lengths, checksums, the types that name the next layer and the source
  address are filled in by Build, unless the program or a received packet
  has set them; SetAuto makes one automatic again.

  TPacketFilter understands filters as tcpdump has them: tcp and (port 80 or
  port 443). TPacketList holds the packets of a capture. The unit Pcap reads
  and writes files, the unit Capture the network.

  Differences from scapy:
  - Show and Summary show what Build makes (show2), never None.
  - One layer ICMPv6 for all its types, with the fields id and seq of an
    echo and tgt of neighbour messages.
  - Names of ports are those of a table in here, not of the system.
  - The first layer of captures from the loopback or from any interface
    (CookedLinux, Loopback) is shown with numbers.
  - ICMP extensions, 802.3 frames and other protocols are Raw.

  Bytes are strings. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateUtils, PyTypes, PyErrors, IpAddress, SocketX, Dns;

const
  { what a capture begins with (LINKTYPE_ of libpcap) }
  LINK_NULL = 0;
  LINK_ETHERNET = 1;
  LINK_RAW = 101;
  LINK_LOOP = 108;
  LINK_SLL = 113;
  LINK_IPV4 = 228;
  LINK_IPV6 = 229;
  LINK_SLL2 = 276;

  ETHER_IP = $0800;
  ETHER_ARP = $0806;
  ETHER_VLAN = $8100;
  ETHER_IPV6 = $86DD;

  ICMP_ECHO_REPLY = 0;
  ICMP_UNREACHABLE = 3;
  ICMP_REDIRECT = 5;
  ICMP_ECHO_REQUEST = 8;
  ICMP_TIME_EXCEEDED = 11;
  ICMP6_ECHO_REQUEST = 128;
  ICMP6_ECHO_REPLY = 129;
  ICMP6_NEIGHBOR_SOLICITATION = 135;
  ICMP6_NEIGHBOR_ADVERTISEMENT = 136;

  BROADCAST_MAC = 'ff:ff:ff:ff:ff:ff';
  ZERO_MAC = '00:00:00:00:00:00';

type
  EPacketError = class(Exception);
  { no such layer or field }
  EPacketField = class(EPacketError);
  { a filter that is not understood }
  EPacketFilter = class(EPacketError);

  TLayerKind = (lkEthernet, lkVlan, lkArp, lkIP, lkIPv6, lkExtension, lkTcp,
    lkUdp, lkIcmp, lkIcmp6, lkDns, lkBootp, lkDhcp, lkCooked, lkCooked2, lkLoopback, lkRaw,
    lkPadding);

  { one layer; the fields are reached through the packet }
  TPacketLayer = class
  private
    FKind: TLayerKind;
    { inside an ICMP error }
    FInError: Boolean;
    FNumbers: array of Int64;
    { addresses and strings as bytes }
    FBytes: array of string;
    FAuto: array of Boolean;
    FDns: TDnsMessage;
    { the bytes of a message that came from the network }
    FWire: string;
    { whether a packet of this type has the field }
    function HasField(Index: Integer): Boolean;
    function FieldText(Index: Integer): string;
    procedure SetFieldText(Index: Integer; const Text: string);
    function FindField(const Name: string): Integer;
    function Fixed: string;
    procedure Parse(const Data: string; Size: Integer);
    function GetNum(const Name: string): Int64;
    procedure PutNum(const Name: string; Value: Int64);
    procedure PutBytes(const Name, Value: string);
    function GetBytes(const Name: string): string;
    function IsAuto(const Name: string): Boolean;
  public
    constructor Create(AKind: TLayerKind);
    destructor Destroy; override;
    { the name for fields, as IP; IPerror in an ICMP error }
    function Name: string;
    { the name in Show, as IP in ICMP }
    function Title: string;
    function FieldNames: TStringArray;
    property Kind: TLayerKind read FKind;
  end;

  TPacket = class
  private
    FLayers: array of TPacketLayer;
    function Add(Kind: TLayerKind): TPacketLayer;
    { the field Path; EPacketField if there is none }
    function Find(const Path: string; out Index: Integer): TPacketLayer;
    function FirstOf(Kind: TLayerKind): TPacketLayer;
    function GetText(const Path: string): string;
    procedure SetText(const Path, Value: string);
    function GetNumber(const Path: string): Int64;
    procedure SetNumber(const Path: string; Value: Int64);
    function GetLayer(Index: Integer): TPacketLayer;
    procedure ParseEtherType(const Data: string; EtherType: Word);
    procedure ParseIP(const Data: string; InError: Boolean = False);
    procedure ParseIPv6(const Data: string; InError: Boolean = False);
    procedure ParseUpper(const Data: string; Protocol: Integer;
      InError: Boolean; Fragment: Boolean);
    procedure ParseTransport(const Data: string; Port, Other: Integer);
    procedure ParseRest(Kind: TLayerKind; const Data: string);
    function BuildFrom(Index: Integer): string;
    function LayerSummary(Index: Integer): string;
    procedure Resolve;
  public
    { when it was captured, in seconds since 1970 }
    Time: Double;
    { its length on the wire, if the capture was cut; else 0 }
    WireLength: Integer;
    { the interface it came from, if known }
    Device: string;
    LinkType: Integer;
    constructor Create;
    { takes a packet apart; what is not understood becomes Raw }
    constructor FromBytes(const Data: string; ALinkType: Integer =
      LINK_ETHERNET);
    destructor Destroy; override;
    { ---- layers are added below the last one. Each returns the packet.
      '' for a source means: find it out when the packet is built }
    function Ether(const Dst: string = BROADCAST_MAC; const Src: string =
      ''): TPacket;
    function Vlan(Id: Word; Priority: Byte = 0): TPacket;
    function Arp(const PDst: string; const PSrc: string = ''; const HwSrc:
      string = ''; const HwDst: string = ZERO_MAC; Op: Word = 1): TPacket;
    { Dst may be a host name }
    function IP(const Dst: string; const Src: string = ''; Ttl: Byte = 64):
      TPacket;
    function IPv6(const Dst: string; const Src: string = ''; HopLimit:
      Byte = 64): TPacket;
    { Flags: letters of FSRPAUECN }
    function Tcp(DPort: Word = 80; SPort: Word = 20; const Flags: string =
      'S'): TPacket;
    { an option of the TCP layer: 2 with the number of bytes is MSS }
    function TcpOption(Kind: Byte; const Data: string = ''): TPacket;
    function Udp(DPort: Word = 53; SPort: Word = 53): TPacket;
    function Icmp(Kind: Byte = ICMP_ECHO_REQUEST; Code: Byte = 0; Id: Word =
      0; Seq: Word = 0): TPacket;
    function Icmp6(Kind: Byte = ICMP6_ECHO_REQUEST; Code: Byte = 0; Id:
      Word = 0; Seq: Word = 0): TPacket;
    { a question to a name server }
    function DnsQuery(const Name: string; const Kind: string = 'A'):
      TPacket;
    { any message, which then belongs to the packet }
    function DnsMessage(Message: TDnsMessage): TPacket;
    { BOOTP and DHCP; Op 1 asks, 2 answers }
    function Bootp(const ClientMac: string; Xid: LongWord; Op: Byte = 1):
      TPacket;
    { adds the DHCP layer at the first call; the end mark comes by itself }
    function DhcpOption(Code: Byte; const Data: string): TPacket;
    function Raw(const Data: string): TPacket;

    { ---- fields ---- }
    { 'IP', 'TCP' and so on, IPerror and UDPerror inside ICMP }
    function Has(const Layer: string): Boolean;
    function HasField(const Path: string): Boolean;
    property Text[const Path: string]: string read GetText write SetText;
      default;
    property Num[const Path: string]: Int64 read GetNumber write SetNumber;
    { the bytes of a field: 'Raw.load', 'TCP.options' }
    function FieldBytes(const Path: string): string;
    { back to what Build computes }
    procedure SetAuto(const Path: string);
    { what follows TCP or UDP or the last known layer, or '' }
    function Payload: string;
    { the DNS message, or nil; it belongs to the packet }
    function Message: TDnsMessage;
    { an option of DHCP as text, by number; '' if it is not there }
    function DhcpText(Code: Byte): string;
    function LayerCount: Integer;
    property Layers[Index: Integer]: TPacketLayer read GetLayer;

    { ---- the packet as a whole ---- }
    function Build: string;
    function Summary: string;
    { all fields, as scapy's show2 }
    function ShowText: string;
    procedure Show;
    { scapy's sprintf: %IP.src%, %-15s,IP.src%, %r,TCP.flags% as number,
      %.time%; ?? for a field that is not there }
    function SPrintF(const Format: string): string;
    { the conversation it belongs to, as scapy's sessions() names it }
    function Session: string;
    { whether this is the answer to Request (scapy's answers) }
    function Answers(Request: TPacket): Boolean;
  end;

  TPacketFilterNode = record
    { a test, or ! & | on the nodes A and B }
    Test: Char;
    A, B: Integer;
    { s source, d destination, o either, b both }
    Side: Char;
    { the protocol a port or a host is for; '' for any }
    Proto: string;
    Low, High: Int64;
    Net: TIpNetwork;
    Mac: string;
  end;

  { a filter of tcpdump: names of protocols, [src|dst] host, net, port and
    portrange, ether host, vlan, proto, less, greater, broadcast, multicast,
    not, and, or, brackets }
  TPacketFilter = class
  private
    FNodes: array of TPacketFilterNode;
    FRoot: Integer;
    FWords: TStringArray;
    FPos: Integer;
    { of the last word test, for 'port 80 or 443' }
    FLast: TPacketFilterNode;
    FHasLast: Boolean;
    { whether the expression speaks of vlan. As in tcpdump, packets with a
      tag are otherwise no packets of IP }
    FVlan: Boolean;
    function NewNode(const Node: TPacketFilterNode): Integer;
    function Join(Test: Char; A, B: Integer): Integer;
    function Peek: string;
    function Take: string;
    function ParseOr: Integer;
    function ParseNot: Integer;
    function ParseTest: Integer;
    function ParseValue(Node: TPacketFilterNode; const Word: string):
      Integer;
    function Test(Packet: TPacket; Index: Integer): Boolean;
  public
    { '' takes every packet }
    constructor Create(const Expression: string);
    function Matches(Packet: TPacket): Boolean;
  end;

  TPacketArray = array of TPacket;

  { the packets of a capture, which it frees }
  TPacketList = class
  private
    FItems: TPacketArray;
    FCount: Integer;
    function GetItem(Index: Integer): TPacket;
  public
    destructor Destroy; override;
    procedure Add(Packet: TPacket);
    { a line for each packet, as show() of scapy's lists }
    function Summary(Numbered: Boolean = False): string;
    { the packets that match; they stay in this list }
    function Select(const Expression: string): TPacketArray;
    { the names of the conversations, in the order they begin }
    function Sessions: TStringArray;
    property Count: Integer read FCount;
    property Items[Index: Integer]: TPacket read GetItem; default;
  end;

{ the Internet checksum of RFC 1071 }
function Checksum(const Data: string): Word;
{ text and bytes of hardware addresses; EPacketError }
function MacToBytes(const Mac: string): string;
function BytesToMac(const Data: string): string;
{ bytes as Python prints them: b'GET /\r\n' }
function BytesRepr(const Data: string): string;
{ rows of 16 bytes with their characters, as scapy's hexdump }
function HexDump(const Data: string): string;

implementation

type
  TFieldKind = (fkNumber, fkHex, fkEnum, fkFlags, fkIp4, fkIp6, fkMac,
    fkBytes);
  TField = record
    Layer: TLayerKind;
    Name: string;
    { 0 for what follows the fixed fields }
    Bits: Integer;
    Kind: TFieldKind;
    Default: Int64;
    { computed by Build until it is set }
    Auto: Boolean;
  end;

const
  { the fixed part of a layer is the sum of its bits }
  FIELDS: array[0..107] of TField = (
    (Layer: lkEthernet; Name: 'dst'; Bits: 48; Kind: fkMac; Default: 0; Auto:
      False),
    (Layer: lkEthernet; Name: 'src'; Bits: 48; Kind: fkMac; Default: 0; Auto:
      False),
    (Layer: lkEthernet; Name: 'type'; Bits: 16; Kind: fkEnum; Default: $9000;
      Auto: True),
    (Layer: lkVlan; Name: 'prio'; Bits: 3; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkVlan; Name: 'dei'; Bits: 1; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkVlan; Name: 'vlan'; Bits: 12; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkVlan; Name: 'type'; Bits: 16; Kind: fkEnum; Default: 0; Auto:
      True),
    (Layer: lkArp; Name: 'hwtype'; Bits: 16; Kind: fkEnum; Default: 1; Auto:
      False),
    (Layer: lkArp; Name: 'ptype'; Bits: 16; Kind: fkEnum; Default: ETHER_IP;
      Auto: False),
    (Layer: lkArp; Name: 'hwlen'; Bits: 8; Kind: fkNumber; Default: 6; Auto:
      False),
    (Layer: lkArp; Name: 'plen'; Bits: 8; Kind: fkNumber; Default: 4; Auto:
      False),
    (Layer: lkArp; Name: 'op'; Bits: 16; Kind: fkEnum; Default: 1; Auto:
      False),
    (Layer: lkArp; Name: 'hwsrc'; Bits: 48; Kind: fkMac; Default: 0; Auto:
      False),
    (Layer: lkArp; Name: 'psrc'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkArp; Name: 'hwdst'; Bits: 48; Kind: fkMac; Default: 0; Auto:
      False),
    (Layer: lkArp; Name: 'pdst'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkIP; Name: 'version'; Bits: 4; Kind: fkNumber; Default: 4; Auto:
      False),
    (Layer: lkIP; Name: 'ihl'; Bits: 4; Kind: fkNumber; Default: 5; Auto:
      True),
    (Layer: lkIP; Name: 'tos'; Bits: 8; Kind: fkHex; Default: 0; Auto: False),
    (Layer: lkIP; Name: 'len'; Bits: 16; Kind: fkNumber; Default: 0; Auto:
      True),
    (Layer: lkIP; Name: 'id'; Bits: 16; Kind: fkNumber; Default: 1; Auto:
      False),
    (Layer: lkIP; Name: 'flags'; Bits: 3; Kind: fkFlags; Default: 0; Auto:
      False),
    (Layer: lkIP; Name: 'frag'; Bits: 13; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIP; Name: 'ttl'; Bits: 8; Kind: fkNumber; Default: 64; Auto:
      False),
    (Layer: lkIP; Name: 'proto'; Bits: 8; Kind: fkEnum; Default: 0; Auto:
      True),
    (Layer: lkIP; Name: 'chksum'; Bits: 16; Kind: fkHex; Default: 0; Auto:
      True),
    (Layer: lkIP; Name: 'src'; Bits: 32; Kind: fkIp4; Default: 0; Auto: False),
    (Layer: lkIP; Name: 'dst'; Bits: 32; Kind: fkIp4; Default: 0; Auto: False),
    (Layer: lkIP; Name: 'options'; Bits: 0; Kind: fkBytes; Default: 0; Auto:
      False),
    (Layer: lkIPv6; Name: 'version'; Bits: 4; Kind: fkNumber; Default: 6;
      Auto: False),
    (Layer: lkIPv6; Name: 'tc'; Bits: 8; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIPv6; Name: 'fl'; Bits: 20; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIPv6; Name: 'plen'; Bits: 16; Kind: fkNumber; Default: 0; Auto:
      True),
    (Layer: lkIPv6; Name: 'nh'; Bits: 8; Kind: fkEnum; Default: 59; Auto:
      True),
    (Layer: lkIPv6; Name: 'hlim'; Bits: 8; Kind: fkNumber; Default: 64; Auto:
      False),
    (Layer: lkIPv6; Name: 'src'; Bits: 128; Kind: fkIp6; Default: 0; Auto:
      False),
    (Layer: lkIPv6; Name: 'dst'; Bits: 128; Kind: fkIp6; Default: 0; Auto:
      False),
    (Layer: lkExtension; Name: 'nh'; Bits: 8; Kind: fkEnum; Default: 59;
      Auto: True),
    (Layer: lkExtension; Name: 'len'; Bits: 8; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkExtension; Name: 'data'; Bits: 0; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkTcp; Name: 'sport'; Bits: 16; Kind: fkEnum; Default: 20; Auto:
      False),
    (Layer: lkTcp; Name: 'dport'; Bits: 16; Kind: fkEnum; Default: 80; Auto:
      False),
    (Layer: lkTcp; Name: 'seq'; Bits: 32; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkTcp; Name: 'ack'; Bits: 32; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkTcp; Name: 'dataofs'; Bits: 4; Kind: fkNumber; Default: 5;
      Auto: True),
    (Layer: lkTcp; Name: 'reserved'; Bits: 3; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkTcp; Name: 'flags'; Bits: 9; Kind: fkFlags; Default: 2; Auto:
      False),
    (Layer: lkTcp; Name: 'window'; Bits: 16; Kind: fkNumber; Default: 8192;
      Auto: False),
    (Layer: lkTcp; Name: 'chksum'; Bits: 16; Kind: fkHex; Default: 0; Auto:
      True),
    (Layer: lkTcp; Name: 'urgptr'; Bits: 16; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkTcp; Name: 'options'; Bits: 0; Kind: fkBytes; Default: 0; Auto:
      False),
    (Layer: lkUdp; Name: 'sport'; Bits: 16; Kind: fkEnum; Default: 53; Auto:
      False),
    (Layer: lkUdp; Name: 'dport'; Bits: 16; Kind: fkEnum; Default: 53; Auto:
      False),
    (Layer: lkUdp; Name: 'len'; Bits: 16; Kind: fkNumber; Default: 0; Auto:
      True),
    (Layer: lkUdp; Name: 'chksum'; Bits: 16; Kind: fkHex; Default: 0; Auto:
      True),
    (Layer: lkIcmp; Name: 'type'; Bits: 8; Kind: fkEnum; Default: 8; Auto:
      False),
    (Layer: lkIcmp; Name: 'code'; Bits: 8; Kind: fkEnum; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'chksum'; Bits: 16; Kind: fkHex; Default: 0; Auto:
      True),
    { the four bytes after the checksum of ICMP; the fields below are
      windows on it, by the type }
    (Layer: lkIcmp; Name: 'rest'; Bits: 32; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'id'; Bits: -1; Kind: fkHex; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'seq'; Bits: -1; Kind: fkHex; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'gw'; Bits: -1; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'ptr'; Bits: -1; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIcmp; Name: 'reserved'; Bits: -1; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkIcmp; Name: 'length'; Bits: -1; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkIcmp; Name: 'nexthopmtu'; Bits: -1; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkIcmp; Name: 'unused'; Bits: -1; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkIcmp6; Name: 'type'; Bits: 8; Kind: fkEnum; Default: 128; Auto:
      False),
    (Layer: lkIcmp6; Name: 'code'; Bits: 8; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIcmp6; Name: 'cksum'; Bits: 16; Kind: fkHex; Default: 0; Auto:
      True),
    (Layer: lkIcmp6; Name: 'rest'; Bits: 32; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkIcmp6; Name: 'id'; Bits: -1; Kind: fkHex; Default: 0; Auto:
      False),
    (Layer: lkIcmp6; Name: 'seq'; Bits: -1; Kind: fkHex; Default: 0; Auto:
      False),
    (Layer: lkIcmp6; Name: 'mtu'; Bits: -1; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkIcmp6; Name: 'tgt'; Bits: 0; Kind: fkIp6; Default: 0; Auto:
      False),
    { the hardware address in the option of a neighbour message }
    (Layer: lkIcmp6; Name: 'lladdr'; Bits: 0; Kind: fkMac; Default: 0; Auto:
      False),
    (Layer: lkDns; Name: 'message'; Bits: 0; Kind: fkBytes; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'op'; Bits: 8; Kind: fkEnum; Default: 1; Auto:
      False),
    (Layer: lkBootp; Name: 'htype'; Bits: 8; Kind: fkEnum; Default: 1; Auto:
      False),
    (Layer: lkBootp; Name: 'hlen'; Bits: 8; Kind: fkNumber; Default: 6; Auto:
      False),
    (Layer: lkBootp; Name: 'hops'; Bits: 8; Kind: fkNumber; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'xid'; Bits: 32; Kind: fkHex; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'secs'; Bits: 16; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkBootp; Name: 'flags'; Bits: 16; Kind: fkFlags; Default: 0;
      Auto: False),
    (Layer: lkBootp; Name: 'ciaddr'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'yiaddr'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'siaddr'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'giaddr'; Bits: 32; Kind: fkIp4; Default: 0; Auto:
      False),
    (Layer: lkBootp; Name: 'chaddr'; Bits: 128; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkBootp; Name: 'sname'; Bits: 512; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkBootp; Name: 'file'; Bits: 1024; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkBootp; Name: 'options'; Bits: 0; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkDhcp; Name: 'options'; Bits: 0; Kind: fkBytes; Default: 0;
      Auto: False),
    (Layer: lkCooked; Name: 'pkttype'; Bits: 16; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked; Name: 'lladdrtype'; Bits: 16; Kind: fkNumber; Default: 1;
      Auto: False),
    (Layer: lkCooked; Name: 'lladdrlen'; Bits: 16; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked; Name: 'src'; Bits: 64; Kind: fkBytes; Default: 0; Auto:
      False),
    (Layer: lkCooked; Name: 'proto'; Bits: 16; Kind: fkEnum; Default: 0; Auto:
      True),
    (Layer: lkCooked2; Name: 'proto'; Bits: 16; Kind: fkEnum; Default: 0; Auto:
      True),
    (Layer: lkCooked2; Name: 'reserved'; Bits: 16; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked2; Name: 'ifindex'; Bits: 32; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked2; Name: 'lladdrtype'; Bits: 16; Kind: fkNumber; Default:
      1; Auto: False),
    (Layer: lkCooked2; Name: 'pkttype'; Bits: 8; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked2; Name: 'lladdrlen'; Bits: 8; Kind: fkNumber; Default: 0;
      Auto: False),
    (Layer: lkCooked2; Name: 'src'; Bits: 64; Kind: fkBytes; Default: 0; Auto:
      False),
    { the address family, in the byte order of the computer it came from }
    (Layer: lkLoopback; Name: 'type'; Bits: 32; Kind: fkHex; Default: 2; Auto:
      False),
    (Layer: lkRaw; Name: 'load'; Bits: 0; Kind: fkBytes; Default: 0; Auto:
      False),
    (Layer: lkPadding; Name: 'load'; Bits: 0; Kind: fkBytes; Default: 0;
      Auto: False));

  { the names that scapy uses }
  LAYER_NAMES: array[TLayerKind] of string = ('Ethernet', 'Dot1Q', 'ARP',
    'IP', 'IPv6', 'IPv6Ext', 'TCP', 'UDP', 'ICMP', 'ICMPv6', 'DNS', 'BOOTP',
    'DHCP', 'CookedLinux', 'CookedLinuxV2', 'Loopback', 'Raw', 'Padding');
  { these four bytes follow BOOTP if DHCP comes next }
  DHCP_MAGIC = #$63#$82#$53#$63;

type
  TNamed = record
    Value: Integer;
    Name: string;
  end;

const
  { the names that scapy prints }
  ETHER_TYPES: array[0..11] of TNamed = (
    (Value: ETHER_IP; Name: 'IPv4'), (Value: ETHER_ARP; Name: 'ARP'),
    (Value: ETHER_VLAN; Name: 'n_802_1Q'), (Value: ETHER_IPV6; Name:
    'IPv6'), (Value: $8035; Name: 'RARP'), (Value: $809B; Name: 'ATALK'),
    (Value: $8847; Name: 'MPLS'), (Value: $8863; Name: 'PPP_DISC'),
    (Value: $8864; Name: 'PPP_SES'), (Value: $888E; Name: 'EAPOL'),
    (Value: $88A8; Name: '802_1AD'), (Value: $88CC; Name: 'LLDP'));
  PROTOCOLS: array[0..16] of TNamed = (
    (Value: 0; Name: 'hopopt'), (Value: 1; Name: 'icmp'), (Value: 2; Name:
    'igmp'), (Value: 4; Name: 'ipencap'), (Value: 6; Name: 'tcp'), (Value:
    8; Name: 'egp'), (Value: 17; Name: 'udp'), (Value: 41; Name: 'ipv6'),
    (Value: 47; Name: 'gre'), (Value: 50; Name: 'esp'), (Value: 51; Name:
    'ah'), (Value: 58; Name: 'ipv6_icmp'), (Value: 88; Name: 'eigrp'),
    (Value: 89; Name: 'ospf'), (Value: 103; Name: 'pim'), (Value: 112; Name:
    'vrrp'), (Value: 132; Name: 'sctp'));
  NEXT_HEADERS: array[0..13] of TNamed = (
    (Value: 0; Name: 'Hop-by-Hop Option Header'), (Value: 4; Name: 'IP'),
    (Value: 6; Name: 'TCP'), (Value: 17; Name: 'UDP'), (Value: 41; Name:
    'IPv6'), (Value: 43; Name: 'Routing Header'), (Value: 44; Name:
    'Fragment Header'), (Value: 47; Name: 'GRE'), (Value: 50; Name: 'ESP' +
    ' Header'), (Value: 51; Name: 'AH Header'), (Value: 58; Name: 'ICMPv6'),
    (Value: 59; Name: 'No Next Header'), (Value: 60; Name: 'Destination' +
    ' Option Header'), (Value: 132; Name: 'SCTP'));
  ICMP_TYPES: array[0..10] of TNamed = (
    (Value: 0; Name: 'echo-reply'), (Value: 3; Name: 'dest-unreach'),
    (Value: 4; Name: 'source-quench'), (Value: 5; Name: 'redirect'),
    (Value: 8; Name: 'echo-request'), (Value: 9; Name:
    'router-advertisement'), (Value: 10; Name: 'router-solicitation'),
    (Value: 11; Name: 'time-exceeded'), (Value: 12; Name:
    'parameter-problem'), (Value: 13; Name: 'timestamp-request'), (Value:
    14; Name: 'timestamp-reply'));
  { type times 256 plus code }
  ICMP_CODES: array[0..21] of TNamed = (
    (Value: $300; Name: 'network-unreachable'), (Value: $301; Name:
    'host-unreachable'), (Value: $302; Name: 'protocol-unreachable'),
    (Value: $303; Name: 'port-unreachable'), (Value: $304; Name:
    'fragmentation-needed'), (Value: $305; Name: 'source-route-failed'),
    (Value: $306; Name: 'network-unknown'), (Value: $307; Name:
    'host-unknown'), (Value: $309; Name: 'network-prohibited'), (Value:
    $30A; Name: 'host-prohibited'), (Value: $30B; Name:
    'TOS-network-unreachable'), (Value: $30C; Name: 'TOS-host-unreachable'),
    (Value: $30D; Name: 'communication-prohibited'), (Value: $30E; Name:
    'host-precedence-violation'), (Value: $30F; Name: 'precedence-cutoff'),
    (Value: $500; Name: 'network-redirect'), (Value: $501; Name:
    'host-redirect'), (Value: $502; Name: 'TOS-network-redirect'), (Value:
    $503; Name: 'TOS-host-redirect'), (Value: $B00; Name:
    'ttl-zero-during-transit'), (Value: $B01; Name:
    'ttl-zero-during-reassembly'), (Value: $C00; Name: 'ip-header-bad'));
  ICMP6_TYPES: array[0..13] of TNamed = (
    (Value: 1; Name: 'Destination unreachable'), (Value: 2; Name: 'Packet' +
    ' too big'), (Value: 3; Name: 'Time exceeded'), (Value: 4; Name:
    'Parameter problem'), (Value: 128; Name: 'Echo Request'), (Value: 129;
    Name: 'Echo Reply'), (Value: 130; Name: 'MLD Query'), (Value: 131; Name:
    'MLD Report'), (Value: 132; Name: 'MLD Done'), (Value: 133; Name:
    'Router Solicitation'), (Value: 134; Name: 'Router Advertisement'),
    (Value: 135; Name: 'Neighbor Solicitation'), (Value: 136; Name:
    'Neighbor Advertisement'), (Value: 143; Name: 'MLD Report Version 2'));
  ARP_OPS: array[0..3] of TNamed = ((Value: 1; Name: 'who-has'), (Value: 2;
    Name: 'is-at'), (Value: 3; Name: 'RARP-req'), (Value: 4; Name:
    'RARP-rep'));
  HARDWARE: array[0..1] of TNamed = ((Value: 1; Name: 'Ethernet (10Mb)'),
    (Value: 6; Name: 'IEEE 802 Networks'));
  BOOTP_OPS: array[0..1] of TNamed = ((Value: 1; Name: 'BOOTREQUEST'),
    (Value: 2; Name: 'BOOTREPLY'));
  SERVICES: array[0..57] of TNamed = (
    (Value: 7; Name: 'echo'), (Value: 9; Name: 'discard'), (Value: 13; Name:
    'daytime'), (Value: 19; Name: 'chargen'), (Value: 20; Name: 'ftp_data'),
    (Value: 21; Name: 'ftp'), (Value: 22; Name: 'ssh'), (Value: 23; Name:
    'telnet'), (Value: 25; Name: 'smtp'), (Value: 37; Name: 'time'), (Value:
    43; Name: 'whois'), (Value: 49; Name: 'tacacs'), (Value: 53; Name:
    'domain'), (Value: 67; Name: 'bootps'), (Value: 68; Name: 'bootpc'),
    (Value: 69; Name: 'tftp'), (Value: 70; Name: 'gopher'), (Value: 79;
    Name: 'finger'), (Value: 80; Name: 'http'), (Value: 88; Name:
    'kerberos'), (Value: 110; Name: 'pop3'), (Value: 111; Name: 'sunrpc'),
    (Value: 119; Name: 'nntp'), (Value: 123; Name: 'ntp'), (Value: 135;
    Name: 'epmap'), (Value: 137; Name: 'netbios_ns'), (Value: 138; Name:
    'netbios_dgm'), (Value: 139; Name: 'netbios_ssn'), (Value: 143; Name:
    'imap2'), (Value: 161; Name: 'snmp'), (Value: 162; Name: 'snmp_trap'),
    (Value: 179; Name: 'bgp'), (Value: 389; Name: 'ldap'), (Value: 443;
    Name: 'https'), (Value: 445; Name: 'microsoft_ds'), (Value: 465; Name:
    'submissions'), (Value: 500; Name: 'isakmp'), (Value: 514; Name:
    'syslog'), (Value: 546; Name: 'dhcpv6_client'), (Value: 547; Name:
    'dhcpv6_server'), (Value: 587; Name: 'submission'), (Value: 631; Name:
    'ipp'), (Value: 636; Name: 'ldaps'), (Value: 853; Name: 'domain_s'),
    (Value: 873; Name: 'rsync'), (Value: 990; Name: 'ftps'), (Value: 993;
    Name: 'imaps'), (Value: 995; Name: 'pop3s'), (Value: 1194; Name:
    'openvpn'), (Value: 1433; Name: 'ms_sql_s'), (Value: 1812; Name:
    'radius'), (Value: 1813; Name: 'radius_acct'), (Value: 3306; Name:
    'mysql'), (Value: 3389; Name: 'ms_wbt_server'), (Value: 5060; Name:
    'sip'), (Value: 5353; Name: 'mdns'), (Value: 5432; Name: 'postgresql'),
    (Value: 8080; Name: 'http_alt'));

type
  TDhcpOption = record
    Code: Byte;
    Name: string;
    { a addresses, 1 2 4 numbers, s text, l a list of bytes, m the type of
      the message }
    Form: Char;
  end;

const
  DHCP_OPTIONS: array[0..23] of TDhcpOption = (
    (Code: 1; Name: 'subnet_mask'; Form: 'a'),
    (Code: 3; Name: 'router'; Form: 'a'),
    (Code: 4; Name: 'time_server'; Form: 'a'),
    (Code: 6; Name: 'name_server'; Form: 'a'),
    (Code: 12; Name: 'hostname'; Form: 's'),
    (Code: 15; Name: 'domain'; Form: 's'),
    (Code: 26; Name: 'interface-mtu'; Form: '2'),
    (Code: 28; Name: 'broadcast_address'; Form: 'a'),
    (Code: 42; Name: 'NTP_server'; Form: 'a'),
    (Code: 43; Name: 'vendor_specific'; Form: 's'),
    (Code: 44; Name: 'NetBIOS_server'; Form: 'a'),
    (Code: 50; Name: 'requested_addr'; Form: 'a'),
    (Code: 51; Name: 'lease_time'; Form: '4'),
    (Code: 53; Name: 'message-type'; Form: 'm'),
    (Code: 54; Name: 'server_id'; Form: 'a'),
    (Code: 55; Name: 'param_req_list'; Form: 'l'),
    (Code: 56; Name: 'error_message'; Form: 's'),
    (Code: 57; Name: 'max_dhcp_size'; Form: '2'),
    (Code: 58; Name: 'renewal_time'; Form: '4'),
    (Code: 59; Name: 'rebinding_time'; Form: '4'),
    (Code: 60; Name: 'vendor_class_id'; Form: 's'),
    (Code: 61; Name: 'client_id'; Form: 's'),
    (Code: 66; Name: 'tftp_server_name'; Form: 's'),
    (Code: 67; Name: 'boot-file-name'; Form: 's'));
  { the values of option 53 }
  DHCP_TYPES: array[1..8] of string = ('discover', 'offer', 'request',
    'decline', 'ack', 'nak', 'release', 'inform');

{ ---- bytes and names ---- }

function Lookup(const Table: array of TNamed; Value: Int64): string;
var
  I: Integer;
begin
  for I := 0 to High(Table) do
    if Table[I].Value = Value then
      Exit(Table[I].Name);
  Result := '';
end;

function LookupName(const Table: array of TNamed; const Name: string;
  out Value: Int64): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Table) do
    if Table[I].Name = Name then
    begin
      Value := Table[I].Value;
      Exit(True);
    end;
  Result := False;
end;

function Put16(Value: Word): string;
begin
  { the high byte first, as everywhere in a packet }
  Result := Chr(Value shr 8) + Chr(Value and 255);
end;

function Get16(const S: string; At: SizeInt): Word;
begin
  Result := Ord(S[At]) shl 8 or Ord(S[At + 1]);
end;

function BigEndian(const S: string): Int64;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    { more than eight bytes lose the first ones }
    Result := Result shl 8 or Ord(C);
end;

function Checksum(const Data: string): Word;
var
  Sum: Int64;
  I: SizeInt;
begin
  Sum := 0;
  I := 1;
  { the sum of all pairs of bytes }
  while I < Length(Data) do
  begin
    Inc(Sum, Ord(Data[I]) shl 8 or Ord(Data[I + 1]));
    Inc(I, 2);
  end;
  { a last single byte counts as if a 0 followed }
  if I = Length(Data) then
    Inc(Sum, Ord(Data[I]) shl 8);
  { what does not fit is added at the lower end }
  while Sum > $FFFF do
    Sum := Sum and $FFFF + Sum shr 16;
  { the complement of the sum }
  Result := Word(not Sum and $FFFF);
end;

function MacToBytes(const Mac: string): string;
var
  Parts: TStringArray;
  Part: string;
  Value: Integer;
begin
  { colons or dashes between them }
  Parts := Mac.Split([':', '-']);
  Result := '';
  if Length(Parts) = 6 then
    for Part in Parts do
      if (Length(Part) in [1, 2]) and TryStrToInt('$' + Part, Value) then
        Result := Result + Chr(Value);
  { a wrong part was left out, so the length tells }
  if Length(Result) <> 6 then
    raise EPacketError.CreateFmt('not a hardware address: ''%s''', [Mac]);
end;

function BytesToMac(const Data: string): string;
var
  C: Char;
begin
  Result := '';
  for C in Data do
  begin
    if Result <> '' then
      Result := Result + ':';
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
  end;
end;

function BytesRepr(const Data: string): string;
var
  C, Quote: Char;
begin
  { the text that Python prints for bytes }
  Quote := '''';
  { the other quote if that saves the backslashes }
  if (Pos('''', Data) > 0) and (Pos('"', Data) = 0) then
    Quote := '"';
  Result := 'b' + Quote;
  for C in Data do
    case C of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
      { all that can be printed, except for the backslash }
      ' '..'[', ']'..'~':
        if C = Quote then
          Result := Result + '\' + C
        else
          Result := Result + C;
    else
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2));
    end;
  Result := Result + Quote;
end;

function HexDump(const Data: string): string;
var
  I, J: SizeInt;
  Line, Shown: string;
begin
  Result := '';
  I := 0;
  while I < Length(Data) do
  begin
    { the position, 16 bytes in hex, and the same as text }
    Line := IntToHex(I, 4) + '  ';
    Shown := '';
    for J := I + 1 to I + 16 do
      if J <= Length(Data) then
      begin
        Line := Line + IntToHex(Ord(Data[J]), 2) + ' ';
        if Data[J] in [' '..'~'] then
          Shown := Shown + Data[J]
        else
          Shown := Shown + '.';
      end
      else
        { the last line is filled up, so that the text stays in its column }
        Line := Line + '   ';
    if Result <> '' then
      Result := Result + #10;
    Result := Result + Line + ' ' + Shown;
    Inc(I, 16);
  end;
end;

function PackedBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function AddressText(const Raw: string): string;
var
  A: TIpAddress;
begin
  A := IpAddress.IpFromPacked(PackedBytes(Raw));
  Result := IpAddress.IpToString(A);
end;

function AddressBytes(const Text: string; V6: Boolean): string;
var
  A: TIpAddress;
  B: TByteArray;
begin
  if V6 then
    A := IpAddress.ParseIpv6Address(Text)
  else
    A := IpAddress.ParseIpv4Address(Text);
  { four or sixteen bytes in the order of the network }
  B := IpAddress.IpPacked(A);
  Result := '';
  SetLength(Result, Length(B));
  Move(B[0], Result[1], Length(B));
end;

{ the address of a host, given as such or by its name }
function HostBytes(const Host: string; V6: Boolean): string;
var
  Text: string;
  Found: TAddrInfoArray;
  Family: Integer;
begin
  try
    { a name has no address form, so this decides }
    Exit(AddressBytes(Host, V6));
  except
    on E: EIpError do;
  end;
  if V6 then
    Family := AF_INET6
  else
    Family := AF_INET;
  { the kind of socket hardly matters, but one keeps the answers few }
  Found := SocketX.GetAddrInfo(Host, '', Family, SOCK_DGRAM);
  Text := Found[0].Addr.Host;
  Result := AddressBytes(Text, V6);
end;

{ the address this computer sends from to Dst; nothing is sent }
function SourceFor(const Dst: string; V6: Boolean): string;
var
  S: TPySocket;
  A: TSockAddress;
  Host: string;
begin
  Result := '';
  Host := AddressText(Dst);
  try
    if V6 then
      S := TPySocket.Create(AF_INET6, SOCK_DGRAM)
    else
      S := TPySocket.Create(AF_INET, SOCK_DGRAM);
    try
      if V6 then
        { any port will do; for UDP connect only chooses the way }
        A := SocketX.Inet6Addr(Host, 9)
      else
        A := SocketX.InetAddr(Host, 9);
      S.Connect(A);
      A := S.GetSockName;
      Result := AddressBytes(A.Host, V6);
    finally
      S.Free;
    end;
  except
    { no way to that address, or not allowed to look }
    on E: EPyOSError do;
  end;
  if Result = '' then
    if V6 then
      Result := AddressBytes('::1', True)
    else
      { 127.0.0.1 }
      Result := #127#0#0#1;
end;

{ ---- layers ---- }

function FieldsOf(Kind: TLayerKind; out First: Integer): Integer;
var
  I: Integer;
begin
  First := -1;
  Result := 0;
  for I := 0 to High(FIELDS) do
    { the fields of a layer stand together in the table }
    if FIELDS[I].Layer = Kind then
    begin
      if First < 0 then
        First := I;
      Inc(Result);
    end;
end;

{ bytes of the fixed part }
function FixedSize(Kind: TLayerKind): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FIELDS) do
    { fields without a fixed size and windows do not count }
    if (FIELDS[I].Layer = Kind) and (FIELDS[I].Bits > 0) then
      Inc(Result, FIELDS[I].Bits);
  Result := Result div 8;
end;

constructor TPacketLayer.Create(AKind: TLayerKind);
var
  First, Count, I: Integer;
begin
  inherited Create;
  FKind := AKind;
  Count := FieldsOf(AKind, First);
  SetLength(FNumbers, Count);
  SetLength(FBytes, Count);
  SetLength(FAuto, Count);
  for I := 0 to Count - 1 do
  begin
    { the values of scapy when nothing is given }
    FNumbers[I] := FIELDS[First + I].Default;
    FAuto[I] := FIELDS[First + I].Auto;
    { fields of bytes have zeros in their full length }
    if (FIELDS[First + I].Kind in [fkMac, fkIp4, fkIp6, fkBytes]) and
      (FIELDS[First + I].Bits > 0) then
      FBytes[I] := StringOfChar(#0, FIELDS[First + I].Bits div 8);
  end;
end;

destructor TPacketLayer.Destroy;
begin
  { only a layer of DNS has one }
  FDns.Free;
  inherited Destroy;
end;

function TPacketLayer.Name: string;
begin
  Result := LAYER_NAMES[FKind];
  { scapy calls the packet inside an error message IPerror and so on }
  if FInError then
    Result := Result + 'error';
end;

function TPacketLayer.Title: string;
begin
  case FKind of
    lkVlan: Result := '802.1Q';
    lkDhcp: Result := 'DHCP options';
    lkExtension: Result := 'IPv6 Extension Header';
  else
    Result := LAYER_NAMES[FKind];
  end;
  if FInError then
    Result := Result + ' in ICMP';
end;

function TPacketLayer.FindField(const Name: string): Integer;
var
  First, Count: Integer;
begin
  Count := FieldsOf(FKind, First);
  for Result := 0 to Count - 1 do
    if FIELDS[First + Result].Name = Name then
      Exit;
  Result := -1;
end;

function TPacketLayer.HasField(Index: Integer): Boolean;
var
  First, Shape: Integer;
begin
  { False for -1, too }
  Result := (Index >= 0) and (Index < FieldsOf(FKind, First));
  if not Result or not (FKind in [lkIcmp, lkIcmp6]) then
    Exit;
  { the type of the message decides what the other fields mean }
  Shape := FNumbers[0];
  if FKind = lkIcmp then
    { 0 and 8 are the echo, 13 to 18 other questions and answers }
    case FIELDS[First + Index].Name of
      'id', 'seq': Result := Shape in [0, 8, 13, 14, 15, 16, 17, 18];
      'gw': Result := Shape = 5;
      'ptr': Result := Shape = 12;
      'reserved': Result := Shape in [3, 11];
      'length': Result := Shape in [3, 11, 12];
      'nexthopmtu': Result := Shape = 3;
      'unused': Result := not (Shape in [0, 3, 5, 8, 13..18]);
      { only shown through its windows }
      'rest': Result := False;
    end
  else
    case FIELDS[First + Index].Name of
      'id', 'seq': Result := Shape in [128, 129];
      'mtu': Result := Shape = 2;
      'tgt': Result := Shape in [135, 136];
      { only when the option is there }
      'lladdr': Result := (Shape in [133..136]) and (FBytes[Index] <> '');
      'rest': Result := not (Shape in [2, 128, 129, 135]);
    end;
end;

function TPacketLayer.FieldNames: TStringArray;
var
  First, Count, I, N: Integer;
begin
  Result := nil;
  Count := FieldsOf(FKind, First);
  SetLength(Result, Count);
  N := 0;
  for I := 0 to Count - 1 do
    if HasField(I) then
    begin
      Result[N] := FIELDS[First + I].Name;
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ the part of rest that a field of ICMP stands for }
procedure Window(const Name: string; Icmp6: Boolean; out Shift: Integer;
  out Mask: Int64);
begin
  Shift := 0;
  Mask := $FFFF;
  { the four bytes are id and sequence, one address, or single bytes }
  case Name of
    'id': Shift := 16;
    'seq', 'nexthopmtu': ;
    'gw', 'mtu': Mask := $FFFFFFFF;
    'ptr', 'reserved':
      begin
        Shift := 24;
        Mask := 255;
      end;
    'length':
      begin
        Shift := 16;
        Mask := 255;
      end;
    'unused': ;
  end;
end;

function TPacketLayer.GetNum(const Name: string): Int64;
var
  First, I, Shift: Integer;
  Mask: Int64;
begin
  I := FindField(Name);
  FieldsOf(FKind, First);
  { a window: look at the four bytes behind it }
  if FIELDS[First + I].Bits = -1 then
  begin
    Window(Name, FKind = lkIcmp6, Shift, Mask);
    { only for these types a length stands in front of the unused part }
    if (Name = 'unused') and not (FNumbers[0] in [11, 12]) then
      Mask := $FFFFFFFF;
    Exit(FNumbers[FindField('rest')] shr Shift and Mask);
  end;
  if FIELDS[First + I].Kind in [fkMac, fkIp4, fkIp6, fkBytes] then
    { an address as a number }
    Result := BigEndian(FBytes[I])
  else
    Result := FNumbers[I];
end;

procedure TPacketLayer.PutNum(const Name: string; Value: Int64);
var
  First, I, J, Shift: Integer;
  Mask: Int64;
begin
  I := FindField(Name);
  FieldsOf(FKind, First);
  if FIELDS[First + I].Bits = -1 then
  begin
    Window(Name, FKind = lkIcmp6, Shift, Mask);
    if (Name = 'unused') and not (FNumbers[0] in [11, 12]) then
      Mask := $FFFFFFFF;
    J := FindField('rest');
    { clear the place of the window, then put the value in }
    FNumbers[J] := FNumbers[J] and not (Mask shl Shift) or
      (Value and Mask) shl Shift;
    Exit;
  end;
  { an address needs text or bytes }
  if FIELDS[First + I].Kind in [fkMac, fkIp4, fkIp6, fkBytes] then
    raise EPacketField.CreateFmt('the field %s is not a number', [Name]);
  FNumbers[I] := Value;
  if FIELDS[First + I].Bits > 0 then
    { any bit above the size of the field }
    if (Value < 0) or (Value shr FIELDS[First + I].Bits <> 0) then
      raise EPacketError.CreateFmt('%d does not fit into the field %s',
        [Value, Name]);
  { what is set by hand stays, right or wrong }
  FAuto[I] := False;
end;

function TPacketLayer.GetBytes(const Name: string): string;
begin
  Result := FBytes[FindField(Name)];
end;

procedure TPacketLayer.PutBytes(const Name, Value: string);
begin
  FBytes[FindField(Name)] := Value;
end;

function TPacketLayer.IsAuto(const Name: string): Boolean;
begin
  Result := FAuto[FindField(Name)];
end;

{ the fixed part as bytes }
function TPacketLayer.Fixed: string;
var
  First, Count, I, J, Held: Integer;
  Hold: Int64;
begin
  Count := FieldsOf(FKind, First);
  Result := '';
  Hold := 0;
  Held := 0;
  for I := 0 to Count - 1 do
    if FIELDS[First + I].Bits > 0 then
      if FIELDS[First + I].Kind in [fkMac, fkIp4, fkIp6, fkBytes] then
        { fields of bytes always begin at a full byte }
        Result := Result + FBytes[I]
      else
      begin
        { smaller fields are collected until the bytes are full }
        Hold := Hold shl FIELDS[First + I].Bits or FNumbers[I];
        Inc(Held, FIELDS[First + I].Bits);
        if Held mod 8 = 0 then
        begin
          { the highest byte first }
          for J := Held div 8 - 1 downto 0 do
            Result := Result + Chr(Hold shr (8 * J) and 255);
          Hold := 0;
          Held := 0;
        end;
      end;
end;

{ fills the fixed part from Data, which is long enough }
procedure TPacketLayer.Parse(const Data: string; Size: Integer);
var
  First, Count, I, At, Bits, Take: Integer;
  Value: Int64;
begin
  Count := FieldsOf(FKind, First);
  { counts the bits }
  At := 0;
  for I := 0 to Count - 1 do
  begin
    { what was read is not computed again }
    FAuto[I] := False;
    Bits := FIELDS[First + I].Bits;
    if Bits <= 0 then
      Continue;
    if FIELDS[First + I].Kind in [fkMac, fkIp4, fkIp6, fkBytes] then
    begin
      FBytes[I] := Copy(Data, At div 8 + 1, Bits div 8);
      Inc(At, Bits);
      Continue;
    end;
    Value := 0;
    while Bits > 0 do
    begin
      { as much as is left of this byte, or of the field }
      Take := 8 - At mod 8;
      if Take > Bits then
        Take := Bits;
      { those bits, moved to the right end of the byte }
      Value := Value shl Take or (Ord(Data[At div 8 + 1]) shr (8 - At mod 8 -
        Take) and ((1 shl Take) - 1));
      Inc(At, Take);
      Dec(Bits, Take);
    end;
    FNumbers[I] := Value;
  end;
end;

{ the letters or names of the bits that are set }
function FlagsText(Kind: TLayerKind; Value: Int64): string;
const
  { from the lowest bit on; N is the ninth }
  TCP_LETTERS = 'FSRPAUECN';
var
  I: Integer;
begin
  Result := '';
  case Kind of
    lkTcp:
      for I := 1 to Length(TCP_LETTERS) do
        if Value shr (I - 1) and 1 <> 0 then
          Result := Result + TCP_LETTERS[I];
    lkIP:
      begin
        { the lowest bit: more fragments; then: do not fragment }
        if Value and 1 <> 0 then
          Result := 'MF';
        if Value and 2 <> 0 then
          Result := Result + '+DF';
        if Value and 4 <> 0 then
          { the reserved bit, after the joke in RFC 3514 }
          Result := Result + '+evil';
      end;
    lkBootp:
      { the answer should go to all }
      if Value and $8000 <> 0 then
        Result := 'B';
  end;
  { no plus sign in front }
  if (Result <> '') and (Result[1] = '+') then
    Delete(Result, 1, 1);
end;

function FlagsFromText(Kind: TLayerKind; const Text: string): Int64;
const
  TCP_LETTERS = 'FSRPAUECN';
var
  Part: string;
  C: Char;
begin
  Result := 0;
  case Kind of
    lkTcp:
      for C in Text do
      begin
        { a letter that is no flag }
        if Pos(C, TCP_LETTERS) = 0 then
          raise EPacketError.CreateFmt('unknown TCP flag ''%s''', [C]);
        Result := Result or Int64(1) shl (Pos(C, TCP_LETTERS) - 1);
      end;
  else
    if Text <> '' then
      for Part in Text.Split(['+']) do
        case Part of
          'MF': Result := Result or 1;
          'DF': Result := Result or 2;
          'evil': Result := Result or 4;
          'B': Result := Result or $8000;
        else
          raise EPacketError.CreateFmt('unknown flag ''%s''', [Part]);
        end;
  end;
end;

{ the text that scapy prints }
function TcpOptionsText(const Data: string): string;
var
  I, Size: Integer;
  Kind: Byte;
  Value, Shown, Name: string;
begin
  Result := '';
  I := 1;
  while I <= Length(Data) do
  begin
    Kind := Ord(Data[I]);
    if Result <> '' then
      Result := Result + ', ';
    { the end of the list, whatever follows }
    if Kind = 0 then
    begin
      Result := Result + '(''EOL'', None)';
      Break;
    end;
    { a single byte that only fills up }
    if Kind = 1 then
    begin
      Result := Result + '(''NOP'', None)';
      Inc(I);
      Continue;
    end;
    { the length counts the two bytes in front; less cannot be }
    Size := 2;
    if (I < Length(Data)) and (Ord(Data[I + 1]) > 2) then
      Size := Ord(Data[I + 1]);
    Value := Copy(Data, I + 2, Size - 2);
    Inc(I, Size);
    Name := '';
    { as bytes, if nothing better is known }
    Shown := BytesRepr(Value);
    case Kind of
      2:
        begin
          Name := 'MSS';
          if Length(Value) = 2 then
            Shown := IntToStr(BigEndian(Value));
        end;
      3:
        begin
          Name := 'WScale';
          if Length(Value) = 1 then
            Shown := IntToStr(BigEndian(Value));
        end;
      4: Name := 'SAckOK';
      5:
        begin
          Name := 'SAck';
          if (Length(Value) mod 8 = 0) and (Value <> '') then
          { pairs of numbers: the parts that have arrived }
          begin
            Shown := '';
            while Value <> '' do
            begin
              if Shown <> '' then
                Shown := Shown + ', ';
              Shown := Shown + IntToStr(BigEndian(Copy(Value, 1, 4)));
              Delete(Value, 1, 4);
            end;
            Shown := '(' + Shown + ')';
          end;
        end;
      8:
        begin
          Name := 'Timestamp';
          if Length(Value) = 8 then
            Shown := Format('(%d, %d)', [BigEndian(Copy(Value, 1, 4)),
              BigEndian(Copy(Value, 5, 4))]);
        end;
    end;
    { unknown ones by their number }
    if Name = '' then
      Name := IntToStr(Kind)
    else
      Name := '''' + Name + '''';
    Result := Result + '(' + Name + ', ' + Shown + ')';
  end;
  Result := '[' + Result + ']';
end;

function DhcpIndex(Code: Byte): Integer;
begin
  for Result := 0 to High(DHCP_OPTIONS) do
    if DHCP_OPTIONS[Result].Code = Code then
      Exit;
  Result := -1;
end;

function DhcpValue(Code: Byte; const Data: string; Repr: Boolean): string;
var
  Form: Char;
  I: Integer;
begin
  { unknown options are shown as text }
  Form := 's';
  if DhcpIndex(Code) >= 0 then
    Form := DHCP_OPTIONS[DhcpIndex(Code)].Form;
  Result := '';
  case Form of
    'a':
      { each address has four bytes }
      if (Length(Data) mod 4 = 0) and (Data <> '') then
      begin
        for I := 0 to Length(Data) div 4 - 1 do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + AddressText(Copy(Data, 4 * I + 1, 4));
        end;
        Exit;
      end;
    '2', '4':
      { 2 or 4 bytes, as the letter says }
      if Length(Data) = Ord(Form) - Ord('0') then
        Exit(IntToStr(BigEndian(Data)));
    'm':
      if (Length(Data) = 1) and (Data[1] in [#1..#8]) then
        Exit(DHCP_TYPES[Ord(Data[1])]);
    'l':
      begin
        for I := 1 to Length(Data) do
        begin
          if I > 1 then
            Result := Result + ', ';
          Result := Result + IntToStr(Ord(Data[I]));
        end;
        Exit('[' + Result + ']');
      end;
  end;
  { text for the eye, or as it is }
  if Repr then
    Result := BytesRepr(Data)
  else
    Result := Data;
end;

{ the next option of Data at At; False after the last. Code 0 and 255 have
  no data }
function NextDhcp(const Data: string; var At: Integer; out Code: Byte;
  out Value: string): Boolean;
var
  Size: Integer;
begin
  Result := At <= Length(Data);
  Value := '';
  Code := 0;
  if not Result then
    Exit;
  Code := Ord(Data[At]);
  Inc(At);
  if Code in [0, 255] then
    Exit;
  Size := 0;
  if At <= Length(Data) then
    { the length byte may be missing at a cut end }
    Size := Ord(Data[At]);
  Value := Copy(Data, At + 1, Size);
  Inc(At, Size + 1);
end;

function DhcpOptionsText(const Data: string): string;
var
  At: Integer;
  Code: Byte;
  Value, Name: string;
begin
  Result := '';
  At := 1;
  while NextDhcp(Data, At, Code, Value) do
  begin
    if Result <> '' then
      Result := Result + ' ';
    case Code of
      { the two codes without a value }
      0: Result := Result + 'pad';
      255: Result := Result + 'end';
    else
      Name := IntToStr(Code);
      if DhcpIndex(Code) >= 0 then
        Name := DHCP_OPTIONS[DhcpIndex(Code)].Name;
      Result := Result + Name + '=' + DhcpValue(Code, Value, True);
    end;
  end;
  Result := '[' + Result + ']';
end;

function HexNumber(Value: Int64): string;
begin
  Result := LowerCase(IntToHex(Value, 1));
  Result := '0x' + Result;
end;

function TPacketLayer.FieldText(Index: Integer): string;
var
  First: Integer;
  Field: string;
  Value: Int64;
begin
  FieldsOf(FKind, First);
  Field := FIELDS[First + Index].Name;
  Value := 0;
  { only these kinds have a number }
  if FIELDS[First + Index].Kind in [fkNumber, fkHex, fkEnum, fkFlags] then
    Value := GetNum(Field);
  case FIELDS[First + Index].Kind of
    fkNumber: Result := IntToStr(Value);
    fkHex: Result := HexNumber(Value);
    fkFlags: Result := FlagsText(FKind, Value);
    fkMac: Result := BytesToMac(FBytes[Index]);
    fkIp6: Result := AddressText(FBytes[Index]);
    fkIp4:
      { a window of ICMP: the four bytes behind the checksum }
      if FIELDS[First + Index].Bits = -1 then
        Result := AddressText(Copy(Fixed, 5, 4))
      else
        Result := AddressText(FBytes[Index]);
    { a name if there is one }
    fkEnum:
      begin
        Result := '';
        case FKind of
          lkEthernet, lkVlan, lkCooked, lkCooked2: Result := Lookup(
            ETHER_TYPES, Value);
          lkArp:
            case Field of
              'hwtype': Result := Lookup(HARDWARE, Value);
              'ptype': Result := Lookup(ETHER_TYPES, Value);
              'op': Result := Lookup(ARP_OPS, Value);
            end;
          lkIP: Result := Lookup(PROTOCOLS, Value);
          lkIPv6, lkExtension: Result := Lookup(NEXT_HEADERS, Value);
          lkTcp, lkUdp: Result := Lookup(SERVICES, Value);
          lkIcmp:
            if Field = 'type' then
              Result := Lookup(ICMP_TYPES, Value)
            else
              { the meaning of a code depends on the type }
              Result := Lookup(ICMP_CODES, FNumbers[0] shl 8 or Value);
          lkIcmp6: Result := Lookup(ICMP6_TYPES, Value);
          lkBootp:
            if Field = 'op' then
              Result := Lookup(BOOTP_OPS, Value)
            else
              Result := Lookup(HARDWARE, Value);
        end;
        { no name: ether types in hex, the others as they are }
        if Result = '' then
          if (FKind in [lkEthernet, lkVlan, lkCooked, lkCooked2]) or (Field = 'ptype') then
            Result := HexNumber(Value)
          else
            Result := IntToStr(Value);
      end;
    fkBytes:
      case FKind of
        lkTcp: Result := TcpOptionsText(FBytes[Index]);
        lkDhcp: Result := DhcpOptionsText(FBytes[Index]);
        lkRaw, lkPadding, lkIP, lkExtension, lkCooked, lkCooked2:
          Result := BytesRepr(FBytes[Index]);
        lkBootp:
          case Field of
            'chaddr':
              begin
                Result := FBytes[Index];
                { six bytes of an address in a field of sixteen }
                if (FNumbers[FindField('hlen')] = 6) and (Length(Result) =
                  16) then
                  Result := BytesToMac(Copy(Result, 1, 6)) +
                    ' (+ 10 nul pad)'
                else
                  Result := BytesRepr(Result);
              end;
            'options':
              begin
                Result := BytesRepr(FBytes[Index]);
                if FBytes[Index] = DHCP_MAGIC then
                  Result := Result + ' (DHCP magic)';
              end;
          else
            Result := FBytes[Index];
            { the names are filled up with zeros }
            while (Result <> '') and (Result[Length(Result)] = #0) do
              SetLength(Result, Length(Result) - 1);
            Result := BytesRepr(Result);
          end;
      else
        Result := '';
      end;
  end;
end;

procedure TPacketLayer.SetFieldText(Index: Integer; const Text: string);
var
  First, Size: Integer;
  Field: string;
  Value: Int64;
  Known: Boolean;
begin
  FieldsOf(FKind, First);
  Field := FIELDS[First + Index].Name;
  { set by hand, so it is not computed }
  FAuto[Index] := False;
  case FIELDS[First + Index].Kind of
    fkMac: FBytes[Index] := MacToBytes(Text);
    fkIp6: FBytes[Index] := HostBytes(Text, True);
    fkIp4:
      if FIELDS[First + Index].Bits = -1 then
        PutNum(Field, BigEndian(HostBytes(Text, False)))
      else
        FBytes[Index] := HostBytes(Text, False);
    fkFlags: PutNum(Field, FlagsFromText(FKind, Text));
    fkBytes:
      begin
        FBytes[Index] := Text;
        Size := FIELDS[First + Index].Bits div 8;
        if Size > 0 then
          { filled up or cut to the size of the field }
          FBytes[Index] := Copy(Text + StringOfChar(#0, Size), 1, Size);
      end;
  else
    { a number, also in hex as in Python }
    if not TryStrToInt64(StringReplace(Text, '0x', '$', []), Value) then
    begin
      Known := False;
      case FKind of
        lkEthernet, lkVlan, lkCooked, lkCooked2: Known := LookupName(ETHER_TYPES, Text, Value);
        lkArp: Known := LookupName(ARP_OPS, Text, Value);
        lkIP: Known := LookupName(PROTOCOLS, Text, Value);
        lkIPv6, lkExtension: Known := LookupName(NEXT_HEADERS, Text, Value);
        lkTcp, lkUdp: Known := LookupName(SERVICES, Text, Value);
        lkIcmp:
          if Field = 'type' then
            Known := LookupName(ICMP_TYPES, Text, Value)
          else
          begin
            Known := LookupName(ICMP_CODES, Text, Value);
            { the table holds the type as well }
            Value := Value and 255;
          end;
        lkIcmp6: Known := LookupName(ICMP6_TYPES, Text, Value);
        lkBootp: Known := LookupName(BOOTP_OPS, Text, Value);
      end;
      if not Known then
        raise EPacketError.CreateFmt('%s cannot be ''%s''', [Field, Text]);
    end;
    PutNum(Field, Value);
  end;
end;

{ ---- TPacket: making ---- }

constructor TPacket.Create;
begin
  inherited Create;
  { used when a packet is written to a file }
  LinkType := LINK_ETHERNET;
  Time := DateTimeToUnix(Now, False);
end;

destructor TPacket.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FLayers) do
    FLayers[I].Free;
  inherited Destroy;
end;

function TPacket.Add(Kind: TLayerKind): TPacketLayer;
begin
  Result := TPacketLayer.Create(Kind);
  { a packet that begins with IP has no Ethernet head }
  if FLayers = nil then
    if Kind in [lkIP, lkIPv6] then
      LinkType := LINK_RAW;
  SetLength(FLayers, Length(FLayers) + 1);
  FLayers[High(FLayers)] := Result;
end;

function TPacket.FirstOf(Kind: TLayerKind): TPacketLayer;
var
  I: Integer;
begin
  for I := 0 to High(FLayers) do
    { not the ones inside an error message }
    if (FLayers[I].FKind = Kind) and not FLayers[I].FInError then
      Exit(FLayers[I]);
  Result := nil;
end;

function TPacket.Ether(const Dst, Src: string): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkEthernet);
  L.PutBytes('dst', MacToBytes(Dst));
  if Src <> '' then
    L.PutBytes('src', MacToBytes(Src));
  { returns itself, so that the calls can be chained }
  Result := Self;
end;

function TPacket.Vlan(Id: Word; Priority: Byte): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkVlan);
  L.PutNum('vlan', Id);
  L.PutNum('prio', Priority);
  Result := Self;
end;

function TPacket.Arp(const PDst, PSrc, HwSrc, HwDst: string; Op: Word):
  TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkArp);
  L.PutBytes('pdst', HostBytes(PDst, False));
  { empty means: find out when building }
  L.PutBytes('psrc', '');
  if PSrc <> '' then
    L.PutBytes('psrc', HostBytes(PSrc, False));
  if HwSrc <> '' then
    L.PutBytes('hwsrc', MacToBytes(HwSrc));
  L.PutBytes('hwdst', MacToBytes(HwDst));
  L.PutNum('op', Op);
  Result := Self;
end;

function TPacket.IP(const Dst, Src: string; Ttl: Byte): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkIP);
  L.PutBytes('dst', HostBytes(Dst, False));
  { the same here: this computer fills it in }
  L.PutBytes('src', '');
  if Src <> '' then
    L.PutBytes('src', HostBytes(Src, False));
  L.PutNum('ttl', Ttl);
  Result := Self;
end;

function TPacket.IPv6(const Dst, Src: string; HopLimit: Byte): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkIPv6);
  L.PutBytes('dst', HostBytes(Dst, True));
  L.PutBytes('src', '');
  if Src <> '' then
    L.PutBytes('src', HostBytes(Src, True));
  L.PutNum('hlim', HopLimit);
  Result := Self;
end;

function TPacket.Tcp(DPort, SPort: Word; const Flags: string): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkTcp);
  L.PutNum('dport', DPort);
  L.PutNum('sport', SPort);
  L.PutNum('flags', FlagsFromText(lkTcp, Flags));
  Result := Self;
end;

function TPacket.TcpOption(Kind: Byte; const Data: string): TPacket;
var
  L: TPacketLayer;
  Option: string;
begin
  { belongs to the TCP layer that is there }
  L := FirstOf(lkTcp);
  if L = nil then
    raise EPacketField.Create('the packet has no layer TCP');
  Option := Chr(Kind);
  { 0 and 1 have neither length nor data }
  if Kind > 1 then
    Option := Option + Chr(Length(Data) + 2) + Data;
  L.PutBytes('options', L.GetBytes('options') + Option);
  { the field for the length of the head allows no more }
  if Length(L.GetBytes('options')) > 40 then
    raise EPacketError.Create('the options of TCP have 40 bytes at most');
  Result := Self;
end;

function TPacket.Udp(DPort, SPort: Word): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkUdp);
  L.PutNum('dport', DPort);
  L.PutNum('sport', SPort);
  Result := Self;
end;

function TPacket.Icmp(Kind, Code: Byte; Id, Seq: Word): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkIcmp);
  L.PutNum('type', Kind);
  L.PutNum('code', Code);
  L.PutNum('id', Id);
  L.PutNum('seq', Seq);
  Result := Self;
end;

function TPacket.Icmp6(Kind, Code: Byte; Id, Seq: Word): TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkIcmp6);
  L.PutNum('type', Kind);
  L.PutNum('code', Code);
  L.PutNum('id', Id);
  L.PutNum('seq', Seq);
  { these two carry an address after the four bytes }
  if Kind in [ICMP6_NEIGHBOR_SOLICITATION, ICMP6_NEIGHBOR_ADVERTISEMENT] then
    L.PutBytes('tgt', StringOfChar(#0, 16));
  Result := Self;
end;

function TPacket.DnsMessage(Message: TDnsMessage): TPacket;
begin
  { the packet owns the message from now on }
  Add(lkDns).FDns := Message;
  Result := Self;
end;

function TPacket.DnsQuery(const Name, Kind: string): TPacket;
begin
  Result := DnsMessage(TDnsMessage.Query(Name, Dns.TypeFromText(Kind)));
end;

function TPacket.Bootp(const ClientMac: string; Xid: LongWord; Op: Byte):
  TPacket;
var
  L: TPacketLayer;
begin
  L := Add(lkBootp);
  L.PutNum('op', Op);
  L.PutNum('xid', Xid);
  { the field has 16 bytes, the address only six }
  L.PutBytes('chaddr', MacToBytes(ClientMac) + StringOfChar(#0, 10));
  Result := Self;
end;

function TPacket.DhcpOption(Code: Byte; const Data: string): TPacket;
var
  L: TPacketLayer;
  Options: string;
begin
  L := FirstOf(lkDhcp);
  { the first option begins the layer }
  if L = nil then
  begin
    if FirstOf(lkBootp) = nil then
      raise EPacketField.Create('the packet has no layer BOOTP');
    FirstOf(lkBootp).PutBytes('options', DHCP_MAGIC);
    L := Add(lkDhcp);
  end;
  Options := L.GetBytes('options');
  { the new option goes before the end mark }
  if (Options <> '') and (Options[Length(Options)] = #255) then
    SetLength(Options, Length(Options) - 1);
  L.PutBytes('options', Options + Chr(Code) + Chr(Length(Data)) + Data +
    #255);
  Result := Self;
end;

function TPacket.Raw(const Data: string): TPacket;
begin
  Add(lkRaw).PutBytes('load', Data);
  Result := Self;
end;

{ ---- TPacket: fields ---- }

function TPacket.Find(const Path: string; out Index: Integer): TPacketLayer;
var
  Layer, Field: string;
  I: Integer;
begin
  I := Pos('.', Path);
  Layer := Copy(Path, 1, I - 1);
  { the name of the class in scapy }
  if Layer = 'Ether' then
    Layer := 'Ethernet';
  Field := Copy(Path, I + 1, MaxInt);
  for I := 0 to High(FLayers) do
    { the first layer of this name that has the field }
    if FLayers[I].Name = Layer then
    begin
      Index := FLayers[I].FindField(Field);
      if FLayers[I].HasField(Index) then
        Exit(FLayers[I]);
    end;
  raise EPacketField.CreateFmt('the packet has no field %s', [Path]);
end;

function TPacket.Has(const Layer: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FLayers) do
    if (FLayers[I].Name = Layer) or (Layer = 'Ether') and (FLayers[I].FKind =
      lkEthernet) then
      Exit(True);
  Result := False;
end;

function TPacket.HasField(const Path: string): Boolean;
var
  Index: Integer;
begin
  Result := True;
  try
    { the same search, so both always agree }
    Find(Path, Index);
  except
    on E: EPacketField do
      Result := False;
  end;
end;

function TPacket.GetText(const Path: string): string;
var
  Index: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  Result := L.FieldText(Index);
end;

procedure TPacket.SetText(const Path, Value: string);
var
  Index: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  L.SetFieldText(Index, Value);
end;

function TPacket.GetNumber(const Path: string): Int64;
var
  Index: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  Result := L.GetNum(Copy(Path, Pos('.', Path) + 1, MaxInt));
end;

procedure TPacket.SetNumber(const Path: string; Value: Int64);
var
  Index: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  L.PutNum(Copy(Path, Pos('.', Path) + 1, MaxInt), Value);
end;

function TPacket.FieldBytes(const Path: string): string;
var
  Index: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  Result := L.FBytes[Index];
end;

procedure TPacket.SetAuto(const Path: string);
var
  Index, First: Integer;
  L: TPacketLayer;
begin
  L := Find(Path, Index);
  FieldsOf(L.FKind, First);
  { only fields that Build can compute }
  if not FIELDS[First + Index].Auto then
    raise EPacketField.CreateFmt('%s is never automatic', [Path]);
  L.FAuto[Index] := True;
  { back to the default until then }
  L.FNumbers[Index] := FIELDS[First + Index].Default;
end;

function TPacket.Payload: string;
var
  I: Integer;
begin
  { the first layer that nobody has explained }
  for I := 0 to High(FLayers) do
    if FLayers[I].FKind = lkRaw then
      Exit(FLayers[I].GetBytes('load'));
  Result := '';
end;

function TPacket.Message: TDnsMessage;
var
  L: TPacketLayer;
begin
  L := FirstOf(lkDns);
  Result := nil;
  if L <> nil then
    Result := L.FDns;
end;

function TPacket.DhcpText(Code: Byte): string;
var
  L: TPacketLayer;
  At: Integer;
  Found: Byte;
  Value: string;
begin
  Result := '';
  L := FirstOf(lkDhcp);
  if L = nil then
    Exit;
  At := 1;
  while NextDhcp(L.GetBytes('options'), At, Found, Value) do
    { the first option of this number }
    if (Found = Code) and not (Code in [0, 255]) then
      Exit(DhcpValue(Code, Value, False));
end;

function TPacket.LayerCount: Integer;
begin
  Result := Length(FLayers);
end;

function TPacket.GetLayer(Index: Integer): TPacketLayer;
begin
  Result := FLayers[Index];
end;

{ ---- TPacket: taking apart ---- }

procedure TPacket.ParseRest(Kind: TLayerKind; const Data: string);
begin
  { no layer without content }
  if Data <> '' then
    Add(Kind).PutBytes('load', Data);
end;

constructor TPacket.FromBytes(const Data: string; ALinkType: Integer);
var
  L: TPacketLayer;
  Family: LongWord;
begin
  inherited Create;
  LinkType := ALinkType;
  case ALinkType of
    LINK_ETHERNET:
      { too short for a head, so it stays as it is }
      if Length(Data) < 14 then
        ParseRest(lkRaw, Data)
      else
      begin
        L := Add(lkEthernet);
        L.Parse(Data, 14);
        ParseEtherType(Copy(Data, 15, MaxInt), L.GetNum('type'));
      end;
    LINK_NULL, LINK_LOOP:
      if Length(Data) < 4 then
        ParseRest(lkRaw, Data)
      else
      begin
        Add(lkLoopback).Parse(Data, 4);
        { the four bytes may be in either order; 2 is IPv4 everywhere }
        Family := Get16(Data, 1) or Get16(Data, 3);
        if (Family = 2) or (Family = $200) then
          ParseIP(Copy(Data, 5, MaxInt))
        else
          { the numbers for IPv6 differ from system to system }
          ParseIPv6(Copy(Data, 5, MaxInt));
      end;
    LINK_SLL:
      if Length(Data) < 16 then
        ParseRest(lkRaw, Data)
      else
      begin
        L := Add(lkCooked);
        L.Parse(Data, 16);
        ParseEtherType(Copy(Data, 17, MaxInt), L.GetNum('proto'));
      end;
    LINK_SLL2:
      if Length(Data) < 20 then
        ParseRest(lkRaw, Data)
      else
      begin
        L := Add(lkCooked2);
        L.Parse(Data, 20);
        ParseEtherType(Copy(Data, 21, MaxInt), L.GetNum('proto'));
      end;
    { the version in the first four bits decides }
    LINK_RAW, 12, 14, LINK_IPV4, LINK_IPV6:
      if (Data <> '') and (Ord(Data[1]) shr 4 = 6) then
        ParseIPv6(Data)
      else
        ParseIP(Data);
  else
    ParseRest(lkRaw, Data);
  end;
end;

procedure TPacket.ParseEtherType(const Data: string; EtherType: Word);
var
  L: TPacketLayer;
begin
  case EtherType of
    ETHER_IP: ParseIP(Data);
    ETHER_IPV6: ParseIPv6(Data);
    { $88A8 is the outer one of two tags }
    ETHER_VLAN, $88A8:
      if Length(Data) < 4 then
        ParseRest(lkRaw, Data)
      else
      begin
        L := Add(lkVlan);
        L.Parse(Data, 4);
        { behind the tag comes another type }
        ParseEtherType(Copy(Data, 5, MaxInt), L.GetNum('type'));
      end;
    ETHER_ARP:
      { only addresses of Ethernet and IPv4 }
      if (Length(Data) < 28) or (Data[5] <> #6) or (Data[6] <> #4) then
        ParseRest(lkRaw, Data)
      else
      begin
        L := Add(lkArp);
        L.Parse(Data, 28);
        { Ethernet fills short frames up }
        ParseRest(lkPadding, Copy(Data, 29, MaxInt));
      end;
  else
    ParseRest(lkRaw, Data);
  end;
end;

procedure TPacket.ParseIP(const Data: string; InError: Boolean);
var
  L: TPacketLayer;
  Head, Total: Integer;
begin
  { too short, or not version 4 }
  if (Length(Data) < 20) or (Ord(Data[1]) shr 4 <> 4) then
  begin
    ParseRest(lkRaw, Data);
    Exit;
  end;
  L := Add(lkIP);
  L.FInError := InError;
  L.Parse(Data, 20);
  { the head counts in words of four bytes }
  Head := L.GetNum('ihl') * 4;
  if Head < 20 then
    Head := 20;
  L.PutBytes('options', Copy(Data, 21, Head - 20));
  Total := L.GetNum('len');
  { zero when the network card cuts the packets; more than there is when the
    capture was cut }
  if (Total < Head) or (Total > Length(Data)) then
    Total := Length(Data);
  { a later fragment does not begin with a head of TCP or UDP }
  ParseUpper(Copy(Data, Head + 1, Total - Head), L.GetNum('proto'), InError,
    L.GetNum('frag') > 0);
  ParseRest(lkPadding, Copy(Data, Total + 1, MaxInt));
end;

procedure TPacket.ParseIPv6(const Data: string; InError: Boolean);
var
  L: TPacketLayer;
  Next, At, Size, Total: Integer;
  Fragment: Boolean;
begin
  if (Length(Data) < 40) or (Ord(Data[1]) shr 4 <> 6) then
  begin
    ParseRest(lkRaw, Data);
    Exit;
  end;
  L := Add(lkIPv6);
  L.FInError := InError;
  L.Parse(Data, 40);
  Next := L.GetNum('nh');
  Total := 40 + L.GetNum('plen');
  { 0 is allowed for very large packets }
  if (Total = 40) or (Total > Length(Data)) then
    Total := Length(Data);
  At := 41;
  Fragment := False;
  { options, routing, fragment, destination options }
  while (Next in [0, 43, 44, 60]) and (At + 7 <= Total) do
  begin
    Size := 8;
    { the fragment header has no length, always eight bytes }
    if Next <> 44 then
      Size := 8 * (Ord(Data[At + 1]) + 1)
    else
      { the place within the whole, without the lowest three bits }
      Fragment := Get16(Data, At + 2) and $FFF8 <> 0;
    { cut off, so no longer readable }
    if At + Size - 1 > Total then
      Break;
    L := Add(lkExtension);
    L.FInError := InError;
    { the next number and the length, then the data }
    L.Parse(Copy(Data, At, 2), 2);
    L.PutBytes('data', Copy(Data, At + 2, Size - 2));
    Next := L.GetNum('nh');
    Inc(At, Size);
  end;
  ParseUpper(Copy(Data, At, Total - At + 1), Next, InError, Fragment);
  ParseRest(lkPadding, Copy(Data, Total + 1, MaxInt));
end;

procedure TPacket.ParseUpper(const Data: string; Protocol: Integer;
  InError, Fragment: Boolean);
var
  L: TPacketLayer;
  Head, I: Integer;
begin
  { the middle of something; its head is in another packet }
  if Fragment then
  begin
    ParseRest(lkRaw, Data);
    Exit;
  end;
  case Protocol of
    IPPROTO_TCP:
      if Length(Data) >= 20 then
      begin
        L := Add(lkTcp);
        L.FInError := InError;
        L.Parse(Data, 20);
        { again in words of four bytes }
        Head := L.GetNum('dataofs') * 4;
        if Head < 20 then
          Head := 20;
        L.PutBytes('options', Copy(Data, 21, Head - 20));
        { TCP is a stream, so its content is not taken apart }
        ParseTransport(Copy(Data, Head + 1, MaxInt), -1, -1);
        Exit;
      end;
    IPPROTO_UDP:
      if Length(Data) >= 8 then
      begin
        L := Add(lkUdp);
        L.FInError := InError;
        L.Parse(Data, 8);
        { an error message holds only the beginning }
        if InError then
          ParseRest(lkRaw, Copy(Data, 9, MaxInt))
        else
          ParseTransport(Copy(Data, 9, MaxInt), L.GetNum('dport'),
            L.GetNum('sport'));
        Exit;
      end;
    IPPROTO_ICMP:
      if Length(Data) >= 8 then
      begin
        L := Add(lkIcmp);
        L.FInError := InError;
        L.Parse(Data, 8);
        { errors carry the head of the packet they are about }
        if not InError and (Ord(Data[1]) in [3, 4, 5, 11, 12]) and
          (Length(Data) >= 28) then
          ParseIP(Copy(Data, 9, MaxInt), True)
        else
          ParseRest(lkRaw, Copy(Data, 9, MaxInt));
        Exit;
      end;
    IPPROTO_ICMPV6:
      if Length(Data) >= 8 then
      begin
        L := Add(lkIcmp6);
        L.FInError := InError;
        L.Parse(Data, 8);
        I := 9;
        { the address that is asked for, or answered }
        if (Ord(Data[1]) in [135, 136]) and (Length(Data) >= 24) then
        begin
          L.PutBytes('tgt', Copy(Data, 9, 16));
          I := 25;
          { the option with the hardware address, if it is the only one }
          if (Length(Data) = 32) and (Data[25] in [#1, #2]) and (Data[26] =
            #1) then
          begin
            L.PutBytes('lladdr', Copy(Data, 27, 6));
            I := 33;
          end;
        end;
        { the errors of ICMPv6, again with the packet inside }
        if not InError and (Ord(Data[1]) in [1..4]) and (Length(Data) >= 48)
          then
          ParseIPv6(Copy(Data, 9, MaxInt), True)
        else
          ParseRest(lkRaw, Copy(Data, I, MaxInt));
        Exit;
      end;
  end;
  { an unknown protocol, or a head that is cut off }
  ParseRest(lkRaw, Data);
end;

{ what is inside UDP }
procedure TPacket.ParseTransport(const Data: string; Port, Other: Integer);
var
  L: TPacketLayer;
  M: TDnsMessage;

  function On(Wanted: Integer): Boolean;
  begin
    Result := (Port = Wanted) or (Other = Wanted);
  end;

begin
  { DNS, its multicast form, and the one of Windows }
  if (Port >= 0) and (Length(Data) >= 12) and (On(53) or On(5353) or
    On(5355)) then
  begin
    M := nil;
    try
      M := TDnsMessage.FromWire(Data);
    except
      { something else on this port }
      on E: EDnsFormError do;
    end;
    if M <> nil then
    begin
      L := Add(lkDns);
      L.FDns := M;
      { kept, as names could be shortened in another way }
      L.FWire := Data;
      Exit;
    end;
  end;
  { 235 bytes and less cannot be BOOTP }
  if (Port >= 0) and (Length(Data) >= 236) and (On(67) or On(68)) then
  begin
    L := Add(lkBootp);
    L.Parse(Data, 236);
    if Copy(Data, 237, 4) = DHCP_MAGIC then
    begin
      L.PutBytes('options', DHCP_MAGIC);
      { only with the magic bytes the rest is DHCP }
      Add(lkDhcp).PutBytes('options', Copy(Data, 241, MaxInt));
    end
    else
      L.PutBytes('options', Copy(Data, 237, MaxInt));
    Exit;
  end;
  ParseRest(lkRaw, Data);
end;

{ ---- TPacket: building ---- }

{ fills in the source addresses that were left out }
procedure TPacket.Resolve;
var
  I: Integer;
  L: TPacketLayer;
begin
  for I := 0 to High(FLayers) do
  begin
    L := FLayers[I];
    case L.FKind of
      lkIP, lkIPv6:
        { left empty by the caller }
        if L.GetBytes('src') = '' then
          L.PutBytes('src', SourceFor(L.GetBytes('dst'), L.FKind = lkIPv6));
      lkArp:
        if L.GetBytes('psrc') = '' then
          L.PutBytes('psrc', SourceFor(L.GetBytes('pdst'), False));
    end;
  end;
end;

{ the bytes of the layers from Index on }
function TPacket.BuildFrom(Index: Integer): string;
var
  L, Under: TPacketLayer;
  Inner, Head: string;
  I: Integer;
  Next: TLayerKind;
  HasNext: Boolean;

  procedure Fill(const Name: string; Value: Int64);
  begin
    { a value set by hand is not touched }
    if L.IsAuto(Name) then
      L.FNumbers[L.FindField(Name)] := Value;
  end;

  { the checksum over the addresses, the length and the data }
  function PseudoSum(Protocol: Byte; const Data: string): Word;
  var
    Pseudo: string;
  begin
    if Under = nil then
      Exit(0);
    if Under.FKind = lkIP then
      { IPv4: 0, the protocol and the length in 16 bits }
      Pseudo := Under.GetBytes('src') + Under.GetBytes('dst') + #0 +
        Chr(Protocol) + Put16(Length(Data) and $FFFF)
    else
      { IPv6: the length in 32 bits, three zeros and the protocol }
      Pseudo := Under.GetBytes('src') + Under.GetBytes('dst') +
        Put16(Length(Data) shr 16) + Put16(Length(Data) and $FFFF) +
        #0#0#0 + Chr(Protocol);
    Result := Checksum(Pseudo + Data);
  end;

  function NextProtocol: Integer;
  begin
    { the number in the outer head comes from the layer inside }
    if HasNext then
      case Next of
        lkIP: Exit(4);
        lkIPv6: Exit(41);
        lkTcp: Exit(IPPROTO_TCP);
        lkUdp: Exit(IPPROTO_UDP);
        lkIcmp: Exit(IPPROTO_ICMP);
        lkIcmp6: Exit(IPPROTO_ICMPV6);
      end;
    Result := -1;
  end;

  procedure SetEtherType(const Name: string);
  begin
    if HasNext then
      case Next of
        lkIP: Fill(Name, ETHER_IP);
        lkIPv6: Fill(Name, ETHER_IPV6);
        lkArp: Fill(Name, ETHER_ARP);
        lkVlan: Fill(Name, ETHER_VLAN);
      end;
  end;

begin
  if Index > High(FLayers) then
    { behind the last layer }
    Exit('');
  L := FLayers[Index];
  Inner := '';
  { padding is behind everything and counts nowhere }
  { from the inside out, as lengths and sums need the content }
  if (Index < High(FLayers)) and (FLayers[Index + 1].FKind <> lkPadding) then
    Inner := BuildFrom(Index + 1);
  HasNext := Index < High(FLayers);
  Next := lkRaw;
  if HasNext then
    Next := FLayers[Index + 1].FKind;
  Under := nil;
  { the closest IP layer outside, for its addresses }
  for I := Index - 1 downto 0 do
    if FLayers[I].FKind in [lkIP, lkIPv6] then
    begin
      Under := FLayers[I];
      Break;
    end;
  Head := '';
  case L.FKind of
    lkEthernet, lkVlan:
      begin
        SetEtherType('type');
        Head := L.Fixed;
      end;
    lkCooked, lkCooked2:
      begin
        SetEtherType('proto');
        Head := L.Fixed;
      end;
    lkArp, lkLoopback: Head := L.Fixed;
    lkIP:
      begin
        Head := L.GetBytes('options');
        { the options must fill whole words }
        while L.IsAuto('ihl') and (Length(Head) mod 4 <> 0) do
          Head := Head + #0;
        Fill('ihl', 5 + Length(Head) div 4);
        Fill('len', 20 + Length(Head) + Length(Inner));
        if NextProtocol >= 0 then
          Fill('proto', NextProtocol);
        { the sum is taken with a 0 in its own place }
        Fill('chksum', 0);
        if L.IsAuto('chksum') then
          { only over the head }
          Fill('chksum', Checksum(L.Fixed + Head));
        Head := L.Fixed + Head;
      end;
    lkIPv6:
      begin
        Fill('plen', Length(Inner));
        if NextProtocol >= 0 then
          Fill('nh', NextProtocol);
        Head := L.Fixed;
      end;
    lkExtension:
      begin
        if NextProtocol >= 0 then
          Fill('nh', NextProtocol);
        Head := L.Fixed + L.GetBytes('data');
      end;
    lkTcp:
      { length and sum cover the content as well }
      begin
        Head := L.GetBytes('options');
        while L.IsAuto('dataofs') and (Length(Head) mod 4 <> 0) do
          Head := Head + #0;
        Fill('dataofs', 5 + Length(Head) div 4);
        Fill('chksum', 0);
        if L.IsAuto('chksum') then
          Fill('chksum', PseudoSum(IPPROTO_TCP, L.Fixed + Head +
            Inner));
        Head := L.Fixed + Head;
      end;
    lkUdp:
      begin
        Fill('len', 8 + Length(Inner));
        Fill('chksum', 0);
        if L.IsAuto('chksum') and (Under <> nil) then
        begin
          Fill('chksum', PseudoSum(IPPROTO_UDP, L.Fixed + Inner));
          { 0 means that there is none }
          if L.GetNum('chksum') = 0 then
            { a sum of 0 is written as all ones }
            Fill('chksum', $FFFF);
        end;
        Head := L.Fixed;
      end;
    lkIcmp:
      begin
        Fill('chksum', 0);
        if L.IsAuto('chksum') then
          { ICMP of IPv4 does not count the addresses }
          Fill('chksum', Checksum(L.Fixed + Inner));
        Head := L.Fixed;
      end;
    lkIcmp6:
      begin
        Head := L.GetBytes('tgt');
        if L.GetBytes('lladdr') <> '' then
          { 1 the address of the sender, 2 of the target }
          Head := Head + Chr(1 + Ord(L.GetNum('type') = 136)) + #1 +
            L.GetBytes('lladdr');
        Fill('cksum', 0);
        if L.IsAuto('cksum') then
          Fill('cksum', PseudoSum(IPPROTO_ICMPV6, L.Fixed + Head +
            Inner));
        Head := L.Fixed + Head;
      end;
    lkDns:
      begin
        { as it was received, if it was }
        Head := L.FWire;
        if Head = '' then
          Head := L.FDns.ToWire;
      end;
    lkBootp: Head := L.Fixed + L.GetBytes('options');
    lkDhcp: Head := L.GetBytes('options');
    lkRaw, lkPadding: Head := L.GetBytes('load');
  end;
  Result := Head + Inner;
end;

function TPacket.Build: string;
var
  I: Integer;
begin
  Resolve;
  Result := BuildFrom(0);
  if Length(FLayers) > 1 then
    { the padding that was left out above }
    for I := High(FLayers) downto 1 do
      if FLayers[I].FKind = lkPadding then
      begin
        Result := Result + FLayers[I].GetBytes('load');
        Break;
      end;
end;

{ ---- TPacket: text ---- }

function DnsName(const Name: string): string;
begin
  Result := BytesRepr(Name);
end;

{ the text of the data as scapy has it }
function DnsData(const R: TDnsRecord): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  case R.Kind of
    { addresses stay plain, all other data is shown as bytes }
    DNS_A, DNS_AAAA: Result := Dns.RecordText(R);
    DNS_TXT:
      begin
        Parts := Dns.RecordFields(R);
        Result := '';
        for I := 0 to High(Parts) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + BytesRepr(Parts[I]);
        end;
        Result := '[' + Result + ']';
      end;
  else
    Result := BytesRepr(Dns.RecordText(R));
  end;
end;

function Padded(const Name: string; Width: Integer = 10): string;
begin
  Result := Name;
  { a longer name is not cut }
  if Length(Name) < Width then
    Result := Name + StringOfChar(' ', Width - Length(Name));
end;

function DnsText(M: TDnsMessage; const Indent: string): string;
const
  RCODE_NAMES: array[0..5] of string = ('ok', 'format-error',
    'server-failure', 'name-error', 'not-implemented', 'refused');
  OPCODE_NAMES: array[0..2] of string = ('QUERY', 'IQUERY', 'STATUS');
var
  Text: string;
  I: Integer;

  procedure Line(const Name, Value: string; const Bar: string = '');
  begin
    Text := Text + Indent + Bar + Padded(Name) + '= ' + Value + #10;
  end;

  procedure Bit(const Name: string; Mask: Word);
  begin
    Line(Name, IntToStr(Ord(M.Flags and Mask <> 0)));
  end;

  procedure Section(const Name: string; const Records: TDnsRecords);
  var
    J: Integer;
  begin
    Text := Text + Indent + '\' + Padded(Name) + '\'#10;
    for J := 0 to High(Records) do
    begin
      Text := Text + Indent + ' |###[ DNS Resource Record ]###'#10;
      Line('rrname', DnsName(Records[J].Name), ' |  ');
      Line('type', Dns.TypeText(Records[J].Kind), ' |  ');
      { the highest bit has a meaning in multicast DNS }
      Line('cacheflush', IntToStr(Records[J].RClass shr 15), ' |  ');
      Line('rclass', Dns.ClassText(Records[J].RClass and $7FFF), ' |  ');
      Line('ttl', IntToStr(Records[J].Ttl), ' |  ');
      Line('rdlen', 'None', ' |  ');
      Line('rdata', DnsData(Records[J]), ' |  ');
    end;
  end;

begin
  Text := '';
  Line('id', IntToStr(M.Id));
  Bit('qr', DNS_QR);
  if M.Opcode <= 2 then
    Line('opcode', OPCODE_NAMES[M.Opcode])
  else
    Line('opcode', IntToStr(M.Opcode));
  Bit('aa', DNS_AA);
  Bit('tc', DNS_TC);
  Bit('rd', DNS_RD);
  Bit('ra', DNS_RA);
  Bit('z', $40);
  Bit('ad', DNS_AD);
  Bit('cd', DNS_CD);
  if M.Flags and 15 <= 5 then
    Line('rcode', RCODE_NAMES[M.Flags and 15])
  else
    Line('rcode', IntToStr(M.Flags and 15));
  Line('qdcount', IntToStr(Length(M.Questions)));
  Line('ancount', IntToStr(Length(M.Answer)));
  Line('nscount', IntToStr(Length(M.Authority)));
  { the options of EDNS count as one record more }
  Line('arcount', IntToStr(Length(M.Additional) + Ord(M.Payload <> 0)));
  Text := Text + Indent + '\' + Padded('qd') + '\'#10;
  for I := 0 to High(M.Questions) do
  begin
    Text := Text + Indent + ' |###[ DNS Question Record ]###'#10;
    Line('qname', DnsName(M.Questions[I].Name), ' |  ');
    Line('qtype', Dns.TypeText(M.Questions[I].Kind), ' |  ');
    Line('unicastresponse', IntToStr(M.Questions[I].QClass shr 15), ' |  ');
    Line('qclass', Dns.ClassText(M.Questions[I].QClass and $7FFF), ' |  ');
  end;
  Section('an', M.Answer);
  Section('ns', M.Authority);
  Section('ar', M.Additional);
  Result := Text;
end;

function TPacket.ShowText: string;
var
  I, J: Integer;
  L: TPacketLayer;
  Indent, Name: string;
begin
  { so that lengths and checksums are filled in }
  Build;
  Result := '';
  for I := 0 to High(FLayers) do
  begin
    L := FLayers[I];
    { each layer three places further in }
    Indent := StringOfChar(' ', 2 + 3 * I);
    Result := Result + '###[ ' + L.Title + ' ]###'#10;
    if L.FKind = lkDns then
    begin
      Result := Result + DnsText(L.FDns, Indent);
      Continue;
    end;
    for Name in L.FieldNames do
    begin
      J := L.FindField(Name);
      { scapy writes an empty list this way }
      if (L.FKind = lkIP) and (Name = 'options') and (L.FBytes[J] = '') then
        Result := Result + Indent + '\options   \'#10
      else
        Result := Result + Indent + Padded(Name) + '= ' + L.FieldText(J) +
          #10;
    end;
  end;
end;

procedure TPacket.Show;
begin
  WriteLn(ShowText);
end;

function TPacket.LayerSummary(Index: Integer): string;
var
  L, Under: TPacketLayer;
  Code: string;

  function Ports: string;
  begin
    { without IP only the ports }
    if Under = nil then
      Exit(Format('%s %s > %s', [L.Name, L.FieldText(0), L.FieldText(1)]));
    Result := Format('%s %s:%s > %s:%s', [L.Name, AddressText(
      Under.GetBytes('src')), L.FieldText(0), AddressText(Under.GetBytes(
      'dst')), L.FieldText(1)]);
  end;

begin
  L := FLayers[Index];
  Under := nil;
  if (Index > 0) and (FLayers[Index - 1].FKind in [lkIP, lkIPv6]) then
    Under := FLayers[Index - 1];
  Result := '';
  { the packet inside an error tells nothing here }
  if L.FInError then
    Exit;
  case L.FKind of
    lkEthernet: Result := Format('%s > %s (%s)', [L.FieldText(1),
      L.FieldText(0), L.FieldText(2)]);
    lkArp:
      case L.GetNum('op') of
        1: Result := 'ARP who has ' + AddressText(L.GetBytes('pdst')) +
          ' says ' + AddressText(L.GetBytes('psrc'));
        2: Result := 'ARP is at ' + BytesToMac(L.GetBytes('hwsrc')) +
          ' says ' + AddressText(L.GetBytes('psrc'));
      else
        Result := Format('ARP %s %s > %s', [L.FieldText(L.FindField('op')),
          AddressText(L.GetBytes('psrc')), AddressText(L.GetBytes('pdst'))]);
      end;
    lkIP:
      begin
        Result := AddressText(L.GetBytes('src')) + ' > ' + AddressText(
          L.GetBytes('dst')) + ' ' + L.FieldText(L.FindField('proto'));
        if L.GetNum('frag') > 0 then
          Result := Result + ' frag:' + IntToStr(L.GetNum('frag'));
      end;
    lkIPv6: Result := Format('%s > %s (%d)', [AddressText(L.GetBytes(
      'src')), AddressText(L.GetBytes('dst')), L.GetNum('nh')]);
    lkTcp: Result := Ports + ' ' + L.FieldText(L.FindField('flags'));
    lkUdp: Result := Ports;
    lkIcmp:
      begin
        Code := L.FieldText(0) + ' ' + L.FieldText(1);
        if Under <> nil then
          Result := Format('ICMP %s > %s %s', [AddressText(Under.GetBytes(
            'src')), AddressText(Under.GetBytes('dst')), Code])
        else
          Result := 'ICMP ' + Code;
      end;
    lkIcmp6:
      begin
        Result := 'ICMPv6 ' + L.FieldText(0);
        if L.GetNum('type') in [128, 129] then
          Result := Result + Format(' (id: %s seq: %s)', [HexNumber(
            L.GetNum('id')), HexNumber(L.GetNum('seq'))])
        else if L.GetNum('type') in [135, 136] then
          Result := Result + ' ' + AddressText(L.GetBytes('tgt'));
      end;
    lkDns:
      begin
        if (Index > 0) and (FLayers[Index - 1].FKind = lkUdp) and
          { multicast DNS is called mDNS }
          (FLayers[Index - 1].GetNum('dport') = 5353) then
          Result := 'm';
        if L.FDns.Flags and DNS_QR <> 0 then
        begin
          Result := Result + 'DNS Ans';
          { the first answer, or else what went wrong }
          if L.FDns.Answer <> nil then
            Result := Result + ' ' + DnsData(L.FDns.Answer[0])
          else if L.FDns.Flags and 15 <> 0 then
            case L.FDns.Flags and 15 of
              1: Result := Result + ' format-error';
              2: Result := Result + ' server-failure';
              3: Result := Result + ' name-error';
              4: Result := Result + ' not-implemented';
              5: Result := Result + ' refused';
            else
              Result := Result + ' ' + IntToStr(L.FDns.Flags and 15);
            end;
        end
        else
        begin
          Result := Result + 'DNS Qry';
          if L.FDns.Questions <> nil then
            Result := Result + ' ' + DnsName(L.FDns.Questions[0].Name);
        end;
      end;
    lkDhcp:
      if DhcpText(53) <> '' then
        { with a capital letter, such as Discover }
        Result := 'DHCP ' + UpperCase(Copy(DhcpText(53), 1, 1)) + Copy(
          DhcpText(53), 2, MaxInt);
  end;
end;

{ from the innermost layer that has something to say outwards, only the names
  of the layers }
function TPacket.Summary: string;
var
  I: Integer;
  Told, Name: string;
begin
  Build;
  Result := '';
  Told := '';
  for I := High(FLayers) downto 0 do
  begin
    Name := FLayers[I].Name;
    if FLayers[I].FKind = lkEthernet then
      Name := 'Ether';
    { once told, the layers outside only give their names }
    if Told = '' then
    begin
      Told := LayerSummary(I);
      if Told <> '' then
        Name := Told;
    end;
    if Result = '' then
      Result := Name
    else
      Result := Name + ' / ' + Result;
  end;
end;

function TPacket.SPrintF(const Format: string): string;
var
  I, J, Index: Integer;
  Form, Path, Value: string;
  L: TPacketLayer;
  Number: Boolean;
  Moment: Double;
begin
  Result := '';
  I := 1;
  while I <= Length(Format) do
  begin
    { text between the fields }
    if Format[I] <> '%' then
    begin
      Result := Result + Format[I];
      Inc(I);
      Continue;
    end;
    { two signs stand for one }
    if Copy(Format, I + 1, 1) = '%' then
    begin
      Result := Result + '%';
      Inc(I, 2);
      Continue;
    end;
    { the field ends at the next one }
    J := Pos('%', Format, I + 1);
    if J = 0 then
      raise EPacketError.CreateFmt('Bad format string [%s]', [Copy(Format, I,
        25)]);
    Path := Copy(Format, I + 1, J - I - 1);
    I := J + 1;
    Form := 's';
    { a form such as 04x in front of the name }
    J := Pos(',', Path);
    if J > 0 then
    begin
      Form := Copy(Path, 1, J - 1);
      Delete(Path, 1, J);
    end;
    { r in the form asks for the raw number }
    Number := (Form <> '') and (Form[Length(Form)] = 'r');
    if Number then
      SetLength(Form, Length(Form) - 1);
    if (Path = '.time') or (Path = 'time') then
    begin
      Moment := Frac(Time);
      { local time with six digits after the point }
      Value := FormatDateTime('hh:nn:ss', UnixToDateTime(Trunc(Time),
        False)) + '.' + SysUtils.Format('%.6d', [Trunc(Moment * 1000000)]);
      Number := False;
    end
    else
    begin
      { what the packet does not have, as in scapy }
      Value := '??';
      if not HasField(Path) then
        Number := False
      else
      begin
        L := Find(Path, Index);
        { flags stay letters unless a form for numbers is given }
        if Number and (Form = '') and (Copy(Path, Pos('.', Path) + 1,
          MaxInt) = 'flags') then
          Number := False;
        if Number then
          Value := IntToStr(L.GetNum(Copy(Path, Pos('.', Path) + 1, MaxInt)))
        else
          Value := L.FieldText(Index);
      end;
    end;
    { %d and %x of a number, %-15s of a text }
    if Number and (Form <> '') and (Form[Length(Form)] in ['x', 'X', 'd'])
      then
    begin
      J := 1;
      { the letter alone: hex without a width }
      if Form[Length(Form)] <> 'd' then
        Value := IntToHex(StrToInt64(Value), 1);
      if Form[Length(Form)] = 'x' then
        Value := LowerCase(Value);
      SetLength(Form, Length(Form) - 1);
      { a leading 0 asks for zeros instead of spaces }
      Number := Copy(Form, J, 1) = '0';
      J := StrToIntDef(Form, 0);
      while Length(Value) < J do
        if Number then
          Value := '0' + Value
        else
          Value := ' ' + Value;
      Result := Result + Value;
    end
    else
    begin
      if (Form <> '') and (Form[Length(Form)] = 's') then
        SetLength(Form, Length(Form) - 1);
      J := StrToIntDef(Form, 0);
      { a negative width means left aligned }
      if J < 0 then
        Result := Result + Padded(Value, -J)
      else
        Result := Result + StringOfChar(' ', J - Length(Value)) + Value;
    end;
  end;
end;

{ the names that the sessions of scapy have }
function TPacket.Session: string;
var
  Src, Dst: string;
begin
  Src := '';
  Dst := '';
  if Has('IP') then
  begin
    Src := GetText('IP.src');
    Dst := GetText('IP.dst');
  end
  else if Has('IPv6') then
  begin
    Src := GetText('IPv6.src');
    Dst := GetText('IPv6.dst');
  end;
  { the most precise description first }
  if Src <> '' then
    if Has('TCP') then
      Result := Format('TCP %s:%d > %s:%d', [Src, GetNumber('TCP.sport'),
        Dst, GetNumber('TCP.dport')])
    else if Has('UDP') then
      Result := Format('UDP %s:%d > %s:%d', [Src, GetNumber('UDP.sport'),
        Dst, GetNumber('UDP.dport')])
    else if Has('ICMP') then
      Result := Format('ICMP %s > %s type=%d code=%d id=%s', [Src, Dst,
        GetNumber('ICMP.type'), GetNumber('ICMP.code'),
        SPrintF('%ICMP.id%')])
    else if Has('IPv6') then
      Result := Format('IPv6 %s > %s nh=%s', [Src, Dst, GetText('IPv6.nh')])
    else
      Result := Format('IP %s > %s proto=%s', [Src, Dst,
        GetText('IP.proto')])
  else if Has('ARP') then
    Result := Format('ARP %s > %s', [GetText('ARP.psrc'),
      GetText('ARP.pdst')])
  else if Has('Ethernet') then
    Result := 'Ethernet type=' + LowerCase(IntToHex(GetNumber(
      'Ethernet.type'), 4))
  else
    Result := 'Other';
end;

function TPacket.Answers(Request: TPacket): Boolean;
var
  Mine, Theirs: string;

  { an error about the request }
  function IsAbout: Boolean;
  begin
    Result := False;
    { only errors that carry a packet of IPv4 }
    if not Has('IPerror') or not Request.Has('IP') then
      Exit;
    { the same addresses, number and protocol }
    if (GetText('IPerror.dst') <> Request.GetText('IP.dst')) or
      (GetText('IPerror.src') <> Request.GetText('IP.src')) or
      (GetNumber('IPerror.id') <> Request.GetNumber('IP.id')) or
      (GetNumber('IPerror.proto') <> Request.GetNumber('IP.proto')) then
      Exit;
    { then the ports, as far as the error holds them }
    if Has('UDPerror') then
      Exit((GetNumber('UDPerror.sport') = Request.GetNumber('UDP.sport')) and
        (GetNumber('UDPerror.dport') = Request.GetNumber('UDP.dport')));
    if Has('TCPerror') then
      Exit((GetNumber('TCPerror.sport') = Request.GetNumber('TCP.sport')) and
        (GetNumber('TCPerror.dport') = Request.GetNumber('TCP.dport')));
    if Has('ICMPerror') then
      Exit((GetNumber('ICMPerror.type') = Request.GetNumber('ICMP.type')) and
        (SPrintF('%ICMPerror.id% %ICMPerror.seq%') = Request.SPrintF(
        '%ICMP.id% %ICMP.seq%')));
    Result := True;
  end;

begin
  Result := False;
  { the answer to a question of ARP, from the one it asked for }
  if Request.Has('ARP') then
    Exit(Has('ARP') and (GetNumber('ARP.op') = Request.GetNumber('ARP.op') +
      1) and (GetText('ARP.psrc') = Request.GetText('ARP.pdst')));
  if IsAbout then
    Exit(True);
  Mine := 'IP';
  if Has('IPv6') then
    Mine := 'IPv6';
  Theirs := 'IP';
  if Request.Has('IPv6') then
    Theirs := 'IPv6';
  { the same version, with source and destination exchanged }
  if (Mine <> Theirs) or not Has(Mine) or not Request.Has(Mine) or
    (GetText(Mine + '.src') <> Request.GetText(Mine + '.dst')) or
    (GetText(Mine + '.dst') <> Request.GetText(Mine + '.src')) then
    Exit;
  if Request.Has('TCP') then
  begin
    if not Has('TCP') or (GetNumber('TCP.sport') <> Request.GetNumber(
      'TCP.dport')) or (GetNumber('TCP.dport') <> Request.GetNumber(
      'TCP.sport')) then
      Exit;
    { a SYN alone is not an answer to a SYN }
    Exit(GetNumber('TCP.flags') and $12 <> 2);
  end;
  { the ports exchanged, and for DNS the same number }
  if Request.Has('UDP') then
    Exit(Has('UDP') and (GetNumber('UDP.sport') = Request.GetNumber(
      'UDP.dport')) and (GetNumber('UDP.dport') = Request.GetNumber(
      'UDP.sport')) and ((Request.Message = nil) or (Message <> nil) and
      (Message.Id = Request.Message.Id) and (Message.Flags and DNS_QR <>
      0)));
  { 0 answers an echo, 14 a question for the time }
  if Request.Has('ICMP') and Request.HasField('ICMP.id') then
    Exit(HasField('ICMP.id') and (GetNumber('ICMP.type') in [0, 14]) and
      (GetNumber('ICMP.type') <> Request.GetNumber('ICMP.type')) and
      (GetNumber('ICMP.id') = Request.GetNumber('ICMP.id')) and
      (GetNumber('ICMP.seq') = Request.GetNumber('ICMP.seq')));
  { 129 is the echo of ICMPv6 }
  if Request.Has('ICMPv6') and Request.HasField('ICMPv6.id') then
    Exit(HasField('ICMPv6.id') and (GetNumber('ICMPv6.type') = 129) and
      (GetNumber('ICMPv6.id') = Request.GetNumber('ICMPv6.id')) and
      (GetNumber('ICMPv6.seq') = Request.GetNumber('ICMPv6.seq')));
end;

{ ---- TPacketFilter ---- }

constructor TPacketFilter.Create(const Expression: string);
var
  C: Char;
  Word: string;

  procedure Finish;
  begin
    { two separators, one after the other }
    if Word = '' then
      Exit;
    SetLength(FWords, Length(FWords) + 1);
    FWords[High(FWords)] := Word;
    Word := '';
  end;

begin
  inherited Create;
  Word := '';
  { brackets and ! are words of their own }
  for C in Expression do
    case C of
      ' ', #9, #10, #13: Finish;
      '(', ')', '!':
        begin
          Finish;
          Word := C;
          Finish;
        end;
    else
      Word := Word + C;
    end;
  Finish;
  { -1: no filter, so everything fits }
  FRoot := -1;
  if FWords = nil then
    Exit;
  FRoot := ParseOr;
  { words are left over }
  if FPos <= High(FWords) then
    raise EPacketFilter.CreateFmt('syntax error in filter expression at' +
      ' ''%s''', [Peek]);
end;

function TPacketFilter.NewNode(const Node: TPacketFilterNode): Integer;
begin
  Result := Length(FNodes);
  { the nodes stand in an array and refer to each other by number }
  SetLength(FNodes, Result + 1);
  FNodes[Result] := Node;
end;

function TPacketFilter.Join(Test: Char; A, B: Integer): Integer;
var
  N: TPacketFilterNode;
begin
  { A and B are the numbers of the two parts }
  N := Default(TPacketFilterNode);
  N.Test := Test;
  N.A := A;
  N.B := B;
  Result := NewNode(N);
end;

function TPacketFilter.Peek: string;
begin
  Result := '';
  if FPos <= High(FWords) then
    Result := FWords[FPos];
end;

function TPacketFilter.Take: string;
begin
  Result := Peek;
  if Result = '' then
    raise EPacketFilter.Create('the filter expression ends too early');
  Inc(FPos);
end;

{ and, or have the same rank and go from left to right, as in tcpdump }
function TPacketFilter.ParseOr: Integer;
var
  Word: string;
  Right: Integer;
begin
  { first the part on the left }
  Result := ParseNot;
  repeat
    Word := Peek;
    if (Word <> 'and') and (Word <> '&&') and (Word <> 'or') and
      (Word <> '||') then
      Exit;
    Take;
    Right := ParseNot;
    if (Word = 'and') or (Word = '&&') then
      Result := Join('&', Result, Right)
    else
      Result := Join('|', Result, Right);
  until False;
end;

function TPacketFilter.ParseNot: Integer;
begin
  if (Peek = 'not') or (Peek = '!') then
  begin
    Take;
    { not binds more tightly than and }
    Exit(Join('!', ParseNot(), -1));
  end;
  if Peek = '(' then
  begin
    Take;
    { inside the brackets it begins anew }
    Result := ParseOr;
    if Take <> ')' then
      raise EPacketFilter.Create('a bracket of the filter is not closed');
    Exit;
  end;
  Result := ParseTest;
end;

function ProtocolNumber(const Name: string): Integer;
begin
  case Name of
    'icmp': Result := 1;
    'igmp': Result := 2;
    'tcp': Result := 6;
    'udp': Result := 17;
    'gre': Result := 47;
    'esp': Result := 50;
    'ah': Result := 51;
    'icmp6': Result := 58;
    'sctp': Result := 132;
  else
    { or the number itself }
    if not TryStrToInt(Name, Result) or (Result < 0) or (Result > 255) then
      raise EPacketFilter.CreateFmt('unknown ip proto ''%s''', [Name]);
  end;
end;

function PortNumber(const Text: string): Integer;
var
  Value: Int64;
begin
  if TryStrToInt(Text, Result) then
  begin
    if (Result < 0) or (Result > $FFFF) then
      raise EPacketFilter.CreateFmt('illegal port number %s', [Text]);
    Exit;
  end;
  { the table has underscores where the names have dashes }
  if not LookupName(SERVICES, StringReplace(Text, '-', '_', [
    rfReplaceAll]), Value) then
    raise EPacketFilter.CreateFmt('unknown port ''%s''', [Text]);
  Result := Value;
end;

{ the value of a test whose kind and side are known }
function TPacketFilter.ParseValue(Node: TPacketFilterNode; const Word:
  string): Integer;
var
  I: Integer;
  Text, Low: string;
begin
  { for a filter such as port 80 or 443 }
  FLast := Node;
  FHasLast := True;
  case Node.Test of
    'p':
      begin
        I := Pos('-', Word);
        Low := Word;
        Text := Word;
        { a range of numbers; names may have dashes themselves }
        if (I > 1) and (Word[1] in ['0'..'9']) then
        begin
          Low := Copy(Word, 1, I - 1);
          Text := Copy(Word, I + 1, MaxInt);
        end;
        Node.Low := PortNumber(Low);
        Node.High := PortNumber(Text);
      end;
    'h', 'n':
      begin
        Text := Word;
        { only net allows an address that is cut short }
        if (Node.Test = 'n') and (Pos(':', Word) = 0) and (Pos('/', Word) =
          0) then
        begin
          { net 192.168 is 192.168.0.0/16 }
          I := Length(Text.Split(['.']));
          while Length(Text.Split(['.'])) < 4 do
            Text := Text + '.0';
          Text := Text + '/' + IntToStr(8 * I);
        end;
        try
          Node.Net := IpAddress.ParseIpNetworkStr(Text, True);
        except
          on E: EIpError do
            raise EPacketFilter.CreateFmt('not an address for a filter:' +
              ' ''%s''', [Word]);
        end;
      end;
    'e':
      try
        { one way of writing, so that texts can be compared }
        Node.Mac := BytesToMac(MacToBytes(Word));
      except
        on E: EPacketError do
          raise EPacketFilter.Create(E.Message);
      end;
  end;
  Result := NewNode(Node);
end;

function TPacketFilter.ParseTest: Integer;
var
  N: TPacketFilterNode;
  Word: string;
  Start: Integer;
  Number: Int64;
  Sided: Boolean;
begin
  Start := FPos;
  N := Default(TPacketFilterNode);
  { either side, if nothing else is said }
  N.Side := 'o';
  Word := Take;
  { bytes by their position, which only tcpdump can do }
  if (Pos('[', Word) > 0) then
    raise EPacketFilter.CreateFmt('this kind of filter is not supported:' +
      ' ''%s''', [Word]);
  case Word of
    'less', 'greater':
      begin
        N.Test := Word[1];
        if not TryStrToInt64(Take, N.Low) then
          raise EPacketFilter.Create('a length is missing in the filter');
        Exit(NewNode(N));
      end;
    'broadcast', 'multicast':
      begin
        N.Test := Word[1];
        Exit(NewNode(N));
      end;
    'vlan':
      begin
        N.Test := 'v';
        FVlan := True;
        { any number, unless one follows }
        N.Low := -1;
        if TryStrToInt64(Peek, Number) then
        begin
          N.Low := Number;
          Take;
        end;
        Exit(NewNode(N));
      end;
  end;
  { a protocol, which may qualify what follows }
  if (Word = 'ether') then
  begin
    N.Proto := 'ether';
    N.Test := 'e';
    if (Peek = 'broadcast') or (Peek = 'multicast') then
    begin
      N.Test := Take[1];
      Exit(NewNode(N));
    end;
    if Peek = 'src' then
      { s or d }
      N.Side := Take[1]
    else if Peek = 'dst' then
      N.Side := Take[1];
    { the word may be left out }
    if Peek = 'host' then
      Take;
    Exit(ParseValue(N, Take));
  end;
  Sided := False;
  if (Word = 'ip') or (Word = 'ip6') or (Word = 'arp') or (Word = 'rarp') or
    (Word = 'tcp') or (Word = 'udp') or (Word = 'icmp') or (Word = 'icmp6')
    or (Word = 'igmp') or (Word = 'sctp') then
  begin
    N.Proto := Word;
    if Peek = 'proto' then
    begin
      Take;
      N.Test := 'P';
      { tcpdump needs a backslash before names that are words, too }
      N.Low := ProtocolNumber(StringReplace(Take, '\', '', []));
      Exit(NewNode(N));
    end;
    { the protocol alone }
    if (Peek <> 'src') and (Peek <> 'dst') and (Peek <> 'port') and
      (Peek <> 'portrange') and (Peek <> 'host') and (Peek <> 'net') then
    begin
      N.Test := 'k';
      Exit(NewNode(N));
    end;
    Word := Take;
  end;
  if (Word = 'src') or (Word = 'dst') then
  begin
    Sided := True;
    N.Side := Word[1];
    { src or dst port 80, and the same with and }
    if (Peek = 'or') or (Peek = 'and') then
      if (FPos < High(FWords)) and ((FWords[FPos + 1] = 'dst') or
        (FWords[FPos + 1] = 'src')) and (FPos + 2 <= High(FWords)) and
        ((FWords[FPos + 2] = 'port') or (FWords[FPos + 2] = 'host') or
        (FWords[FPos + 2] = 'net') or (FWords[FPos + 2] = 'portrange')) then
      begin
        { b: both sides must fit }
        if Take = 'and' then
          N.Side := 'b'
        else
          N.Side := 'o';
        Take;
      end;
    Word := Take;
  end;
  case Word of
    'port', 'portrange': N.Test := 'p';
    'host': N.Test := 'h';
    'net': N.Test := 'n';
    'proto':
      begin
        N.Test := 'P';
        N.Low := ProtocolNumber(StringReplace(Take, '\', '', []));
        Exit(NewNode(N));
      end;
  else
    { src 10.0.0.1, or 443 after port 80 or }
    { a side was named, so an address follows without a word for it }
    if Sided then
    begin
      N.Test := 'h';
      if Pos('/', Word) > 0 then
        N.Test := 'n';
      Exit(ParseValue(N, Word));
    end;
    { only a value, so the last test is repeated with it }
    if FHasLast and (N.Proto = '') and (Start > 0) then
      Exit(ParseValue(FLast, Word));
    raise EPacketFilter.CreateFmt('syntax error in filter expression at' +
      ' ''%s''', [Word]);
  end;
  Result := ParseValue(N, Take);
end;

function TPacketFilter.Test(Packet: TPacket; Index: Integer): Boolean;
var
  N: TPacketFilterNode;
  Src, Dst, Port: string;

  function IsProtocol(const Name: string): Boolean;
  var
    Ip: TPacketLayer;
  begin
    case Name of
      '': Exit(True);
      'ip': Exit(Packet.Has('IP'));
      'ip6': Exit(Packet.Has('IPv6'));
      'arp': Exit(Packet.Has('ARP'));
      'rarp': Exit(Packet.Has('Ethernet') and (Packet.Num[
        'Ethernet.type'] = $8035));
    end;
    Result := False;
    Ip := Packet.FirstOf(lkIP);
    { ICMPv6 does not exist in IPv4, nor the other way round }
    if (Ip <> nil) and (Name <> 'icmp6') then
      Result := Ip.GetNum('proto') = ProtocolNumber(Name)
    else if (Name <> 'icmp') and (Name <> 'igmp') then
    begin
      Ip := Packet.FirstOf(lkIPv6);
      Result := (Ip <> nil) and (Ip.GetNum('nh') = ProtocolNumber(Name));
    end;
  end;

  function InNet(const Address: string): Boolean;
  var
    A: TIpAddress;
  begin
    if Address = '' then
      Exit(False);
    A := IpAddress.ParseIpAddressStr(Address);
    Result := IpAddress.NetContainsAddr(N.Net, A);
  end;

  function InRange(const Path: string): Boolean;
  begin
    { one port is a range as well }
    Result := (Packet.Num[Path] >= N.Low) and (Packet.Num[Path] <= N.High);
  end;

  function Sides(A, B: Boolean): Boolean;
  begin
    case N.Side of
      's': Result := A;
      'd': Result := B;
      'b': Result := A and B;
    else
      Result := A or B;
    end;
  end;

  function Size: Integer;
  begin
    Result := Packet.WireLength;
    { a packet that was made here }
    if Result = 0 then
      Result := Length(Packet.Build);
  end;

begin
  N := FNodes[Index];
  Result := False;
  { tcpdump looks behind a tag only if the filter says vlan }
  if (N.Test in ['k', 'P', 'h', 'n', 'p']) and not FVlan and
    Packet.Has('Dot1Q') then
    Exit;
  case N.Test of
    '&': Result := Test(Packet, N.A) and Test(Packet, N.B);
    '|': Result := Test(Packet, N.A) or Test(Packet, N.B);
    '!': Result := not Test(Packet, N.A);
    'k': Result := IsProtocol(N.Proto);
    'P':
      begin
        { without a protocol both versions count }
        if N.Proto <> 'ip6' then
          Result := Packet.Has('IP') and (Packet.Num['IP.proto'] = N.Low);
        if N.Proto <> 'ip' then
          Result := Result or Packet.Has('IPv6') and (Packet.Num[
            'IPv6.nh'] = N.Low);
      end;
    'l': Result := Size <= N.Low;
    'g': Result := Size >= N.Low;
    'v': Result := Packet.Has('Dot1Q') and ((N.Low < 0) or (Packet.Num[
      'Dot1Q.vlan'] = N.Low));
    'b': Result := Packet.Has('Ethernet') and (Packet['Ethernet.dst'] =
      BROADCAST_MAC);
    { the lowest bit of the first byte marks a group }
    'm': Result := Packet.Has('Ethernet') and Odd(Ord(Packet.FieldBytes(
      'Ethernet.dst')[1]));
    'e': Result := Packet.Has('Ethernet') and Sides(Packet[
      'Ethernet.src'] = N.Mac, Packet['Ethernet.dst'] = N.Mac);
    'h', 'n':
      begin
        Src := '';
        Dst := '';
        { the addresses of ARP count as well, unless ip is asked for }
        if Packet.Has('IP') and (N.Proto <> 'arp') then
        begin
          Src := Packet['IP.src'];
          Dst := Packet['IP.dst'];
        end
        else if Packet.Has('IPv6') then
        begin
          Src := Packet['IPv6.src'];
          Dst := Packet['IPv6.dst'];
        end
        else if Packet.Has('ARP') and (N.Proto <> 'ip') then
        begin
          Src := Packet['ARP.psrc'];
          Dst := Packet['ARP.pdst'];
        end;
        Result := (Src <> '') and IsProtocol(N.Proto) and Sides(InNet(Src),
          InNet(Dst));
      end;
    'p':
      begin
        { TCP or UDP, if the filter does not name one }
        if (Packet.FirstOf(lkTcp) <> nil) and (N.Proto <> 'udp') then
          Port := 'TCP'
        else if (Packet.FirstOf(lkUdp) <> nil) and (N.Proto <> 'tcp') then
          Port := 'UDP'
        else
          Exit(False);
        Result := Sides(InRange(Port + '.sport'), InRange(Port + '.dport'));
      end;
  end;
end;

function TPacketFilter.Matches(Packet: TPacket): Boolean;
begin
  Result := (FRoot < 0) or Test(Packet, FRoot);
end;

{ ---- TPacketList ---- }

destructor TPacketList.Destroy;
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    { the list owns its packets }
    FItems[I].Free;
  inherited Destroy;
end;

procedure TPacketList.Add(Packet: TPacket);
begin
  if FCount = Length(FItems) then
    { room for more, so that the array rarely moves }
    SetLength(FItems, 2 * FCount + 16);
  FItems[FCount] := Packet;
  Inc(FCount);
end;

function TPacketList.GetItem(Index: Integer): TPacket;
begin
  if (Index < 0) or (Index >= FCount) then
    raise EPyIndexError.Create('list index out of range');
  Result := FItems[Index];
end;

function TPacketList.Summary(Numbered: Boolean): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := nil;
  SetLength(Lines, FCount);
  for I := 0 to FCount - 1 do
  begin
    Lines[I] := FItems[I].Summary;
    if Numbered then
      Lines[I] := Format('%.4d %s', [I, Lines[I]]);
  end;
  Result := string.Join(#10, Lines);
end;

{ the packets still belong to the list }
function TPacketList.Select(const Expression: string): TPacketArray;
var
  F: TPacketFilter;
  I, N: Integer;
begin
  Result := nil;
  F := TPacketFilter.Create(Expression);
  try
    SetLength(Result, FCount);
    N := 0;
    for I := 0 to FCount - 1 do
      if F.Matches(FItems[I]) then
      begin
        Result[N] := FItems[I];
        Inc(N);
      end;
    SetLength(Result, N);
  finally
    F.Free;
  end;
end;

function TPacketList.Sessions: TStringArray;
var
  I, J, N: Integer;
  Name: string;
begin
  Result := nil;
  N := 0;
  for I := 0 to FCount - 1 do
  begin
    Name := FItems[I].Session;
    J := 0;
    { each one once, in the order of appearance }
    while (J < N) and (Result[J] <> Name) do
      Inc(J);
    if J < N then
      Continue;
    SetLength(Result, N + 1);
    Result[N] := Name;
    Inc(N);
  end;
end;

end.
