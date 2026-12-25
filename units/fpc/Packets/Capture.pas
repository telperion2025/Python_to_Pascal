unit Capture;

{ Capture - packets from the network and onto it, in the shape of scapy's
  sniff, send and sr1 and of pcapy (original code).

    List := Sniff('eth0', 'tcp port 80', 10);
    Reply := SendReceive(TPacket.Create.IP('192.0.2.1').Icmp);

  TCapture opens an interface. On Linux it uses a packet socket of the
  kernel; on other systems, or when asked to, the library libpcap (Npcap on
  Windows), which is loaded at run time. Both need the rights of an
  administrator (on Linux the capability CAP_NET_RAW); without them the
  calls raise EPyPermissionError.

  Sniff collects packets that match a filter. Send and SendReceive send
  packets that begin with Ethernet on an interface, and packets that begin
  with IP by the routes of the system; the latter work on Linux alone. Over
  these are Ping, TraceRoute, MacAddressOf and ArpScan. TArpWatch finds
  answers of ARP that contradict what was known, the sign of ARP spoofing.

  Capture only networks that are yours or whose owner allows it.

  Not here: VLAN tags that the network card of a Linux computer has taken
  off, sending IPv6 by route, and monitor mode of wireless cards. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF LINUX}BaseUnix, Unix, UnixType, Sockets,{$ENDIF}
  SysUtils, DateUtils, DynLibs, PyTypes, PyErrors, IpAddress, SocketX,
  Secrets, Packets, Pcap;

const
  { every interface of a Linux computer }
  ANY_DEVICE = 'any';

type
  ECaptureError = class(EPacketError);

  TCaptureBackend = (cbDefault, cbLibPcap);

  { pcapy.open_live }
  TCapture = class
  private
    FDevice: string;
    FLinkType: Integer;
    { the packet socket }
    FFd: LongInt;
    FIndex: LongInt;
    { the handle of libpcap }
    FPcap: Pointer;
    FSnapLen: Integer;
  public
    constructor Create(const Device: string; SnapLen: Integer = 65535;
      Promiscuous: Boolean = True; Backend: TCaptureBackend = cbDefault);
    destructor Destroy; override;
    { the next one within Timeout seconds, or False }
    function Next(out Rec: TPcapRecord; Timeout: Double): Boolean;
    { taken apart; nil if none came in time }
    function NextPacket(Timeout: Double): TPacket;
    { a whole frame with its Ethernet header }
    procedure Send(const Frame: string);
    property Device: string read FDevice;
    { of the interface; on Linux each packet has its own }
    property LinkType: Integer read FLinkType;
  end;

  { return False to end the capture }
  TPacketHandler = function(Packet: TPacket): Boolean of object;

  THop = record
    Number: Integer;
    { '' if nobody answered }
    Address: string;
    Milliseconds: Double;
    Reached: Boolean;
  end;
  THopArray = array of THop;

  TNeighbour = record
    Address, Mac: string;
  end;
  TNeighbourArray = array of TNeighbour;

  { remembers which hardware address belongs to which address, and tells when
    an answer of ARP says something else }
  TArpWatch = class
  private
    FKnown: TNeighbourArray;
  public
    { something that is known to be right, as the gateway }
    procedure Add(const Address, Mac: string);
    { '' if it is not known }
    function MacOf(const Address: string): string;
    { a warning, or '' if there is nothing wrong with the packet. New
      addresses are learnt }
    function Check(Packet: TPacket): string;
  end;

{ the interfaces of this computer }
function ListDevices: TStringArray;
{ sniff: up to Count packets (0 for no limit) that match Filter, for Timeout
  seconds (negative for no limit). Device '' means the first that is up and
  not the loopback, or any on Linux }
function Sniff(const Device: string = ''; const Filter: string = '';
  Count: Integer = 0; Timeout: Double = -1): TPacketList;
{ calls Handler with each packet, which is freed afterwards }
procedure SniffEach(Handler: TPacketHandler; const Device: string = '';
  const Filter: string = ''; Timeout: Double = -1);
{ send and sendp; the packet stays with the caller }
procedure SendPacket(Packet: TPacket; const Device: string = '');
{ sr1 and srp1: the first answer within Timeout seconds, or nil. The answer
  belongs to the caller }
function SendReceive(Packet: TPacket; Timeout: Double = 2;
  const Device: string = ''): TPacket;
{ milliseconds to the answer of an ICMP echo, or -1 }
function Ping(const Host: string; Timeout: Double = 2): Double;
{ the routers on the way to Host, found with UDP packets of growing time to
  live }
function TraceRoute(const Host: string; MaxHops: Integer = 30;
  Timeout: Double = 1): THopArray;
{ asks an address of the local network for its hardware address; '' if it is
  silent }
function MacAddressOf(const Address, Device: string; Timeout: Double = 1):
  string;
{ asks every address of a network, at most 1024 }
function ArpScan(const Network, Device: string; Timeout: Double = 2):
  TNeighbourArray;

implementation

{ ---- libpcap ---- }

type
  PPcapHeader = ^TPcapHeader;
  { as in pcap.h; the time stamp has another size on each system }
  TPcapHeader = record
    {$IFDEF WINDOWS}
    Seconds, Micros: LongInt;
    {$ELSE}
    Seconds: PtrInt;
    {$IFDEF DARWIN}
    Micros: LongInt;
    Filler: LongInt;
    {$ELSE}
    Micros: PtrInt;
    {$ENDIF}
    {$ENDIF}
    { how much was captured, and how long the packet was }
    Kept, Length: LongWord;
  end;
  PPcapDevice = ^TPcapDevice;
  TPcapDevice = record
    { a linked list, as the C library gives it }
    Next: PPcapDevice;
    Name, Description: PAnsiChar;
    Addresses: Pointer;
    Flags: LongWord;
  end;

var
  PcapLib: TLibHandle = NilHandle;
  { loaded when needed, so that programs start without libpcap }
  pcap_open_live: function(Device: PAnsiChar; SnapLen, Promisc, Ms: LongInt;
    Error: PAnsiChar): Pointer; cdecl;
  pcap_next_ex: function(P: Pointer; out Header: PPcapHeader; out Data:
    PAnsiChar): LongInt; cdecl;
  pcap_close: procedure(P: Pointer); cdecl;
  pcap_datalink: function(P: Pointer): LongInt; cdecl;
  pcap_sendpacket: function(P: Pointer; Data: PAnsiChar; Size: LongInt):
    LongInt; cdecl;
  pcap_setnonblock: function(P: Pointer; NonBlock: LongInt; Error:
    PAnsiChar): LongInt; cdecl;
  pcap_geterr: function(P: Pointer): PAnsiChar; cdecl;
  pcap_findalldevs: function(out Devices: PPcapDevice; Error: PAnsiChar):
    LongInt; cdecl;
  pcap_freealldevs: procedure(Devices: PPcapDevice); cdecl;

procedure NeedPcap;

  function Entry(const Name: string): Pointer;
  begin
    Result := GetProcedureAddress(PcapLib, Name);
    if Result = nil then
      raise EPyImportError.Create('libpcap has no function ' + Name);
  end;

var
  Name: string;
  Lib: TLibHandle;
begin
  { loaded already }
  if PcapLib <> NilHandle then
    Exit;
  Lib := NilHandle;
  { the names under which the systems have it }
  for Name in TStringArray.Create(
    {$IF DEFINED(WINDOWS)}
    SysUtils.GetEnvironmentVariable('SystemRoot') +
    '\System32\Npcap\wpcap.dll', 'wpcap.dll'
    {$ELSEIF DEFINED(DARWIN)}
    'libpcap.dylib', '/usr/lib/libpcap.A.dylib'
    {$ELSE}
    'libpcap.so.1', 'libpcap.so.0.8', 'libpcap.so'
    {$ENDIF}) do
  begin
    Lib := LoadLibrary(Name);
    if Lib <> NilHandle then
      Break;
  end;
  if Lib = NilHandle then
    raise EPyImportError.Create('libpcap is not installed' +
      {$IFDEF WINDOWS} ' (on Windows it comes with Npcap)' {$ELSE} ''
      {$ENDIF});
  { kept from now on; the variables below point into it }
  PcapLib := Lib;
  Pointer(pcap_open_live) := Entry('pcap_open_live');
  Pointer(pcap_next_ex) := Entry('pcap_next_ex');
  Pointer(pcap_close) := Entry('pcap_close');
  Pointer(pcap_datalink) := Entry('pcap_datalink');
  Pointer(pcap_sendpacket) := Entry('pcap_sendpacket');
  Pointer(pcap_setnonblock) := Entry('pcap_setnonblock');
  Pointer(pcap_geterr) := Entry('pcap_geterr');
  Pointer(pcap_findalldevs) := Entry('pcap_findalldevs');
  Pointer(pcap_freealldevs) := Entry('pcap_freealldevs');
end;

{ ---- the packet socket of Linux ---- }

{$IFDEF LINUX}
const
  { the numbers from the headers of the kernel }
  ETH_P_ALL = 3;
  SOL_PACKET = 263;
  PACKET_ADD_MEMBERSHIP = 1;
  PACKET_MR_PROMISC = 1;
  PACKET_OUTGOING = 4;
  ARPHRD_ETHER = 1;
  ARPHRD_LOOPBACK = 772;

type
  { sockaddr_ll, the address of an interface }
  TLinkAddress = packed record
    Family, Protocol: Word;
    Index: LongInt;
    Hardware: Word;
    PacketType, Size: Byte;
    Address: array[0..7] of Byte;
  end;
  { packet_mreq, which asks for a mode of an interface }
  TMembership = packed record
    Index: LongInt;
    Kind, Size: Word;
    Address: array[0..7] of Byte;
  end;

procedure Refused(const What: string);
var
  Code: LongInt;
begin
  Code := FpGetErrNo;
  { the usual reason, so it gets an exception of its own }
  if (Code = ESysEPERM) or (Code = ESysEACCES) then
    raise EPyPermissionError.CreateFmt('[Errno %d] Operation not' +
      ' permitted: %s needs administrator rights', [Code, What]);
  raise ECaptureError.CreateFmt('%s: %s', [What, SysErrorMessage(Code)]);
end;

{ a value from /sys/class/net, or -1 }
function DeviceValue(const Device, Name: string): LongInt;
var
  F: TextFile;
  Line: string;
begin
  Result := -1;
  { no such interface, or it has no such value }
  if not FileExists('/sys/class/net/' + Device + '/' + Name) then
    Exit;
  AssignFile(F, '/sys/class/net/' + Device + '/' + Name);
  Reset(F);
  ReadLn(F, Line);
  CloseFile(F);
  Result := StrToIntDef(Trim(Line), -1);
end;

function LinkOf(Hardware: LongInt): Integer;
begin
  { the loopback puts an empty Ethernet head in front }
  if (Hardware = ARPHRD_ETHER) or (Hardware = ARPHRD_LOOPBACK) then
    Result := LINK_ETHERNET
  else
    { others, such as tunnels, give the IP packet itself }
    Result := LINK_RAW;
end;
{$ENDIF}

constructor TCapture.Create(const Device: string; SnapLen: Integer;
  Promiscuous: Boolean; Backend: TCaptureBackend);
var
  Error: array[0..255] of AnsiChar;
  Text: string;
  {$IFDEF LINUX}
  Address: TLinkAddress;
  Member: TMembership;
  {$ENDIF}
begin
  inherited Create;
  { so that Destroy knows what is open, whatever happens here }
  FFd := -1;
  FDevice := Device;
  FSnapLen := SnapLen;
  if SnapLen < 1 then
    raise EPyValueError.Create('the snap length must be positive');
  {$IFDEF LINUX}
  { the kernel does it alone; libpcap is only used when asked for }
  if Backend = cbDefault then
  begin
    { 0 stands for all interfaces }
    FIndex := 0;
    FLinkType := LINK_ETHERNET;
    if Device <> ANY_DEVICE then
    begin
      FIndex := DeviceValue(Device, 'ifindex');
      if FIndex < 0 then
        raise ECaptureError.CreateFmt('%s: No such device exists',
          [Device]);
      FLinkType := LinkOf(DeviceValue(Device, 'type'));
    end;
    { the protocol in the byte order of the network }
    FFd := fpSocket(AF_PACKET, SOCK_RAW, htons(ETH_P_ALL));
    if FFd < 0 then
      Refused('capturing packets');
    { no byte may be left to chance }
    FillChar(Address, SizeOf(Address), 0);
    Address.Family := AF_PACKET;
    Address.Protocol := htons(ETH_P_ALL);
    Address.Index := FIndex;
    if FIndex > 0 then
    begin
      { only the packets of this interface }
      if fpBind(FFd, @Address, SizeOf(Address)) <> 0 then
        Refused(Device);
      if Promiscuous then
      begin
        FillChar(Member, SizeOf(Member), 0);
        Member.Index := FIndex;
        Member.Kind := PACKET_MR_PROMISC;
        { an interface that has no such mode is read without it }
        fpSetSockOpt(FFd, SOL_PACKET, PACKET_ADD_MEMBERSHIP, @Member,
          SizeOf(Member));
      end;
    end;
    { the socket is all that is needed }
    Exit;
  end;
  {$ENDIF}
  NeedPcap;
  FillChar(Error, SizeOf(Error), 0);
  { waits 10 ms at most before it hands packets over }
  FPcap := pcap_open_live(PAnsiChar(Device), SnapLen, Ord(Promiscuous), 10,
    @Error[0]);
  if FPcap = nil then
  begin
    Text := string(PAnsiChar(@Error[0]));
    { the words differ from version to version, their endings do not }
    if (Pos('ermission', Text) > 0) or (Pos('ermitted', Text) > 0) then
      raise EPyPermissionError.Create(Text);
    raise ECaptureError.Create(Text);
  end;
  { its own timeout does not end a wait on every system }
  if pcap_setnonblock(FPcap, 1, @Error[0]) <> 0 then
    raise ECaptureError.Create(string(PAnsiChar(@Error[0])));
  { what each packet begins with }
  FLinkType := pcap_datalink(FPcap);
  { the numbers of raw IP differ from system to system }
  if (FLinkType = 12) or (FLinkType = 14) then
    FLinkType := LINK_RAW;
end;

destructor TCapture.Destroy;
begin
  {$IFDEF LINUX}
  if FFd >= 0 then
    fpClose(FFd);
  {$ENDIF}
  if FPcap <> nil then
    pcap_close(FPcap);
  inherited Destroy;
end;

function Clock: Double;
begin
  { a clock that is never set back }
  Result := SocketX.MonotonicNs / 1e9;
end;

function TCapture.Next(out Rec: TPcapRecord; Timeout: Double): Boolean;
var
  Deadline, Rest: Double;
  Header: PPcapHeader;
  Data: PAnsiChar;
  Got: LongInt;
  {$IFDEF LINUX}
  Poll: tpollfd;
  Address: TLinkAddress;
  Size: TSockLen;
  Buffer: string;
  Stamp: ttimeval;
  {$ENDIF}
begin
  Rec := Default(TPcapRecord);
  Result := False;
  { one limit for the whole wait }
  Deadline := Clock + Timeout;
  repeat
    Rest := Deadline - Clock;
    if Rest < 0 then
      Rest := 0;
    {$IFDEF LINUX}
    if FFd >= 0 then
    begin
      Poll.fd := FFd;
      Poll.events := POLLIN;
      Poll.revents := 0;
      { no limit: wait again and again, a second each time }
      if Timeout < 0 then
        Got := fpPoll(@Poll, 1, 1000)
      else
        { rounded up, so that the last wait is not a loop }
        Got := fpPoll(@Poll, 1, LongInt(Trunc(Rest * 1000) + 1));
      if Got > 0 then
      begin
        Buffer := '';
        SetLength(Buffer, 65536);
        Size := SizeOf(Address);
        { MSG_TRUNC: tells the whole length, even if it does not fit }
        Got := fpRecvFrom(FFd, @Buffer[1], Length(Buffer), MSG_TRUNC,
          @Address, @Size);
        if Got < 0 then
        begin
          { an interface that goes down is no reason to stop }
          if FpGetErrNo <> ESysENETDOWN then
            Refused(FDevice);
          Got := 0;
        end
        { the loopback shows each packet going out and coming in }
        else if (Address.Hardware <> ARPHRD_LOOPBACK) or
          (Address.PacketType <> PACKET_OUTGOING) then
        begin
          { the length on the wire, before anything is cut off }
          Rec.WireLength := Got;
          if Got > Length(Buffer) then
            Got := Length(Buffer);
          if Got > FSnapLen then
            Got := FSnapLen;
          Rec.Data := Copy(Buffer, 1, Got);
          { the time of day, as Wireshark shows it }
          fpGetTimeOfDay(@Stamp, nil);
          Rec.Time := Stamp.tv_sec + Stamp.tv_usec / 1e6;
          { with all interfaces, each packet may begin differently }
          Rec.LinkType := LinkOf(Address.Hardware);
          Exit(True);
        end;
      end;
    end
    else
    {$ENDIF}
    begin
      { 1: a packet, 0: none yet, below 0: an error }
      Got := pcap_next_ex(FPcap, Header, Data);
      if Got < 0 then
        raise ECaptureError.Create(string(pcap_geterr(FPcap)));
      if Got = 1 then
      begin
        SetString(Rec.Data, Data, Header^.Kept);
        { the memory belongs to libpcap, so SetString has copied it }
        Rec.WireLength := Header^.Length;
        Rec.Time := Header^.Seconds + Header^.Micros / 1e6;
        Rec.LinkType := FLinkType;
        Exit(True);
      end;
      { a short rest, as this capture does not wait itself }
      if (Timeout < 0) or (Clock < Deadline) then
        Sleep(1);
    end;
  until (Timeout >= 0) and (Clock >= Deadline);
end;

function TCapture.NextPacket(Timeout: Double): TPacket;
var
  Rec: TPcapRecord;
begin
  Result := nil;
  { nothing came in time }
  if not Next(Rec, Timeout) then
    Exit;
  Result := TPacket.FromBytes(Rec.Data, Rec.LinkType);
  Result.Time := Rec.Time;
  { the packet itself may be shorter }
  Result.WireLength := Rec.WireLength;
  Result.Device := FDevice;
end;

procedure TCapture.Send(const Frame: string);
{$IFDEF LINUX}
var
  Address: TLinkAddress;
{$ENDIF}
begin
  {$IFDEF LINUX}
  if FFd >= 0 then
  begin
    { the capture listens on all of them }
    if FIndex = 0 then
      raise ECaptureError.Create('a frame needs one interface to go out on');
    FillChar(Address, SizeOf(Address), 0);
    Address.Family := AF_PACKET;
    Address.Index := FIndex;
    if fpSendTo(FFd, PAnsiChar(Frame), Length(Frame), 0, @Address,
      SizeOf(Address)) < 0 then
      Refused(FDevice);
    Exit;
  end;
  {$ENDIF}
  if pcap_sendpacket(FPcap, PAnsiChar(Frame), Length(Frame)) <> 0 then
    raise ECaptureError.Create(string(pcap_geterr(FPcap)));
end;

{ ---- functions ---- }

{$IFDEF LINUX}
function ListDevices: TStringArray;
var
  Found: TSearchRec;
  N, I, J: Integer;
  Swap: string;
begin
  Result := nil;
  N := 0;
  { the kernel shows each interface as a directory }
  if FindFirst('/sys/class/net/*', faAnyFile, Found) = 0 then
  begin
    repeat
      if (Found.Name = '.') or (Found.Name = '..') or not FileExists(
        '/sys/class/net/' + Found.Name + '/ifindex') then
        Continue;
      SetLength(Result, N + 1);
      Result[N] := Found.Name;
      Inc(N);
    until FindNext(Found) <> 0;
    SysUtils.FindClose(Found);
  end;
  { sorted by number, so the loopback mostly comes first }
  for I := 1 to N - 1 do
    for J := I downto 1 do
      if DeviceValue(Result[J], 'ifindex') < DeviceValue(Result[J - 1],
        'ifindex') then
      begin
        Swap := Result[J];
        Result[J] := Result[J - 1];
        Result[J - 1] := Swap;
      end;
end;
{$ELSE}
function ListDevices: TStringArray;
var
  First, P: PPcapDevice;
  Error: array[0..255] of AnsiChar;
  N: Integer;
begin
  NeedPcap;
  FillChar(Error, SizeOf(Error), 0);
  { the list belongs to libpcap until it is given back }
  if pcap_findalldevs(First, @Error[0]) <> 0 then
    raise ECaptureError.Create(string(PAnsiChar(@Error[0])));
  Result := nil;
  N := 0;
  P := First;
  while P <> nil do
  begin
    SetLength(Result, N + 1);
    Result[N] := string(P^.Name);
    Inc(N);
    P := P^.Next;
  end;
  pcap_freealldevs(First);
end;
{$ENDIF}

function DefaultDevice: string;
{$IFNDEF LINUX}
var
  All: TStringArray;
{$ENDIF}
begin
  {$IFDEF LINUX}
  { Linux can listen on all at once }
  Result := ANY_DEVICE;
  {$ELSE}
  All := ListDevices;
  if All = nil then
    raise ECaptureError.Create('there is no interface to capture from');
  { the first one, which libpcap thinks most useful }
  Result := All[0];
  {$ENDIF}
end;

type
  TCollector = class
    List: TPacketList;
    Count: Integer;
  end;

{ the loop under Sniff and SniffEach }
procedure Run(const Device, Filter: string; Timeout: Double;
  Handler: TPacketHandler; Collector: TCollector);
var
  C: TCapture;
  F: TPacketFilter;
  P: TPacket;
  Name: string;
  Deadline, Rest: Double;
begin
  Name := Device;
  if Name = '' then
    { no name given }
    Name := DefaultDevice;
  C := nil;
  F := TPacketFilter.Create(Filter);
  { the filter is checked before the capture needs any rights }
  try
    C := TCapture.Create(Name);
    Deadline := Clock + Timeout;
    repeat
      { below 0: wait without a limit }
      Rest := -1;
      if Timeout >= 0 then
      begin
        Rest := Deadline - Clock;
        if Rest < 0 then
          Exit;
      end;
      P := C.NextPacket(Rest);
      if P = nil then
        Continue;
      { what does not fit is thrown away at once }
      if not F.Matches(P) then
      begin
        P.Free;
        Continue;
      end;
      if Collector <> nil then
      begin
        { the list owns it now }
        Collector.List.Add(P);
        if Collector.List.Count = Collector.Count then
          Exit;
      end
      else
        try
          { False from the handler ends the loop }
          if not Handler(P) then
            Exit;
        finally
          P.Free;
        end;
    until False;
  finally
    C.Free;
    F.Free;
  end;
end;

function Sniff(const Device, Filter: string; Count: Integer;
  Timeout: Double): TPacketList;
var
  C: TCollector;
begin
  { the packets of the loop below come here }
  C := TCollector.Create;
  C.List := TPacketList.Create;
  C.Count := Count;
  try
    try
      Run(Device, Filter, Timeout, nil, C);
    except
      { an error must not leave the packets behind }
      C.List.Free;
      raise;
    end;
    Result := C.List;
  finally
    C.Free;
  end;
end;

procedure SniffEach(Handler: TPacketHandler; const Device, Filter: string;
  Timeout: Double);
begin
  Run(Device, Filter, Timeout, Handler, nil);
end;

procedure SendRaw(Packet: TPacket);
{$IFDEF LINUX}
var
  Fd: LongInt;
  Address: TInetSockAddr;
  Wire, Dst: string;
begin
  if not Packet.Has('IP') then
    raise ECaptureError.Create('only IPv4 packets can be sent by route');
  { may fill in the source address, so before the socket }
  Wire := Packet.Build;
  Dst := Packet.FieldBytes('IP.dst');
  { the packet has an IP head of its own, so the kernel adds none }
  Fd := fpSocket(AF_INET, SOCK_RAW, IPPROTO_RAW);
  if Fd < 0 then
    Refused('sending packets');
  try
    FillChar(Address, SizeOf(Address), 0);
    Address.sin_family := AF_INET;
    { the four bytes are in the order of the network already }
    Move(Dst[1], Address.sin_addr, 4);
    if fpSendTo(Fd, PAnsiChar(Wire), Length(Wire), 0, @Address,
      SizeOf(Address)) < 0 then
      Refused(Packet['IP.dst']);
  finally
    fpClose(Fd);
  end;
end;
{$ELSE}
begin
  raise EPyNotImplementedError.Create('packets without an Ethernet layer' +
    ' can be sent on Linux only: ' + Packet.Summary);
end;
{$ENDIF}

procedure SendPacket(Packet: TPacket; const Device: string);
var
  C: TCapture;
begin
  { from IP on the kernel finds the way itself }
  if not Packet.Has('Ethernet') then
  begin
    SendRaw(Packet);
    Exit;
  end;
  { an Ethernet frame does not know where to go out }
  if Device = '' then
    raise EPyValueError.Create('a packet with an Ethernet layer needs an' +
      ' interface');
  { nothing is received here, so no special mode is needed }
  C := TCapture.Create(Device, 65535, False);
  try
    C.Send(Packet.Build);
  finally
    C.Free;
  end;
end;

function SendReceive(Packet: TPacket; Timeout: Double;
  const Device: string): TPacket;
var
  C: TCapture;
  P: TPacket;
  Deadline, Rest: Double;
  Name: string;
begin
  Result := nil;
  Name := Device;
  if Packet.Has('Ethernet') then
  begin
    if Name = '' then
      raise EPyValueError.Create('a packet with an Ethernet layer needs an' +
        ' interface');
  end
  else if Name = '' then
    Name := DefaultDevice;
  { listening first, so that no answer is missed }
  C := TCapture.Create(Name, 65535, False);
  try
    if Packet.Has('Ethernet') then
      C.Send(Packet.Build)
    else
      SendRaw(Packet);
    Deadline := Clock + Timeout;
    repeat
      Rest := Deadline - Clock;
      if Rest <= 0 then
        Exit;
      P := C.NextPacket(Rest);
      if P = nil then
        Continue;
      { all other traffic is passed over }
      if P.Answers(Packet) then
        Exit(P);
      P.Free;
    until False;
  finally
    C.Free;
  end;
end;

function RandomNumber: Word;
begin
  { never 0, which often means that none is set }
  Result := Secrets.RandBelow(65535) + 1;
end;

function Ping(const Host: string; Timeout: Double): Double;
var
  P, Reply: TPacket;
  Started: Double;
begin
  { -1: no answer }
  Result := -1;
  Reply := nil;
  P := TPacket.Create.IP(Host).Icmp(ICMP_ECHO_REQUEST, 0, RandomNumber,
    { some data, as some hosts do not answer empty questions }
    1).Raw('ping from Pascal');
  try
    P.Num['IP.id'] := RandomNumber;
    { the name is looked up before the clock starts }
    P.Build;
    Started := Clock;
    Reply := SendReceive(P, Timeout);
    { an error message is also an answer, but not this one }
    if (Reply <> nil) and (Reply.Num['ICMP.type'] = ICMP_ECHO_REPLY) then
      Result := (Clock - Started) * 1000;
  finally
    Reply.Free;
    P.Free;
  end;
end;

function TraceRoute(const Host: string; MaxHops: Integer; Timeout: Double):
  THopArray;
var
  Hop: Integer;
  P, Reply: TPacket;
  Started: Double;
  Target: string;
begin
  Result := nil;
  { one address for all steps, even if the name has several }
  Target := SocketX.GetHostByName(Host);
  for Hop := 1 to MaxHops do
  begin
    { one step more each time; the packet dies there and we are told }
    SetLength(Result, Hop);
    Result[Hop - 1] := Default(THop);
    Result[Hop - 1].Number := Hop;
    Reply := nil;
    { a port that hardly anyone uses, another one for each step }
    P := TPacket.Create.IP(Target, '', Hop).Udp(33433 + Hop, 1024 +
      RandomNumber mod 60000).Raw('trace');
    try
      P.Num['IP.id'] := RandomNumber;
      Started := Clock;
      Reply := SendReceive(P, Timeout);
      { a step without an answer stays empty }
      if Reply <> nil then
      begin
        Result[Hop - 1].Address := Reply['IP.src'];
        Result[Hop - 1].Milliseconds := (Clock - Started) * 1000;
        { anything but 'the time to live has run out' is from the target, or
          from someone who lets nothing through }
        Result[Hop - 1].Reached := not Reply.Has('ICMP') or (Reply.Num[
          'ICMP.type'] <> ICMP_TIME_EXCEEDED);
      end;
    finally
      Reply.Free;
      P.Free;
    end;
    if Result[Hop - 1].Reached then
      Exit;
  end;
end;

{ the hardware address of one of our own interfaces }
function OwnMac(const Device: string): string;
{$IFDEF LINUX}
var
  F: TextFile;
begin
  if not FileExists('/sys/class/net/' + Device + '/address') then
    raise ECaptureError.CreateFmt('%s: No such device exists', [Device]);
  AssignFile(F, '/sys/class/net/' + Device + '/address');
  Reset(F);
  ReadLn(F, Result);
  CloseFile(F);
  Result := Trim(Result);
end;
{$ELSE}
begin
  raise EPyNotImplementedError.CreateFmt('the hardware address of %s is' +
    ' known on Linux only', [Device]);
  Result := '';
end;
{$ENDIF}

function MacAddressOf(const Address, Device: string; Timeout: Double):
  string;
var
  P, Reply: TPacket;
  Mac: string;
begin
  Result := '';
  Mac := OwnMac(Device);
  Reply := nil;
  { the question goes to all, the answer only to us }
  P := TPacket.Create.Ether(BROADCAST_MAC, Mac).Arp(Address, '', Mac);
  try
    Reply := SendReceive(P, Timeout, Device);
    if Reply <> nil then
      Result := Reply['ARP.hwsrc'];
  finally
    Reply.Free;
    P.Free;
  end;
end;

function ArpScan(const Network, Device: string; Timeout: Double):
  TNeighbourArray;
var
  Net: TIpNetwork;
  A, First: TIpAddress;
  Base: Int64;
  I, J, Count: Integer;
  C: TCapture;
  P: TPacket;
  Mac, Address: string;
  Deadline: Double;
  Known: Boolean;
begin
  Result := nil;
  Net := IpAddress.ParseIpv4Network(Network, False);
  Count := 0;
  { a larger network would take long and be a nuisance }
  if IpAddress.NetNumAddresses64(Net) <= 1024 then
    Count := IpAddress.NetNumAddresses64(Net);
  if Count = 0 then
    raise EPyValueError.Create('a network of more than 1024 addresses');
  First := IpAddress.NetNetworkAddress(Net);
  Base := 0;
  { the first address as a number, so that the others follow by adding }
  for Address in IpAddress.IpToString(First).Split(['.']) do
    Base := Base shl 8 or StrToInt(Address);
  Mac := OwnMac(Device);
  { listening before the first question goes out }
  C := TCapture.Create(Device, 65535, False);
  try
    for I := 0 to Count - 1 do
    begin
      { the network and its broadcast address are nobody's }
      if (Count > 2) and ((I = 0) or (I = Count - 1)) then
        Continue;
      A := IpAddress.Ipv4FromInt64(Base + I);
      P := TPacket.Create.Ether(BROADCAST_MAC, Mac).Arp(
        IpAddress.IpToString(A), '', Mac);
      try
        C.Send(P.Build);
      finally
        P.Free;
      end;
    end;
    Deadline := Clock + Timeout;
    while Clock < Deadline do
    begin
      { only as long as there is time left }
      P := C.NextPacket(Deadline - Clock);
      if P = nil then
        Break;
      try
        { 2 is an answer }
        if not P.Has('ARP') or (P.Num['ARP.op'] <> 2) then
          Continue;
        Address := P['ARP.psrc'];
        A := IpAddress.ParseIpv4Address(Address);
        { an answer to someone else }
        if not IpAddress.NetContainsAddr(Net, A) then
          Continue;
        Known := False;
        for J := 0 to High(Result) do
          { several answers of the same host count once }
          if Result[J].Address = Address then
            Known := True;
        if Known then
          Continue;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)].Address := Address;
        Result[High(Result)].Mac := P['ARP.hwsrc'];
      finally
        P.Free;
      end;
    end;
  finally
    C.Free;
  end;
end;

{ ---- TArpWatch ---- }

procedure TArpWatch.Add(const Address, Mac: string);
var
  I: Integer;
begin
  for I := 0 to High(FKnown) do
    { a known address gets the new hardware address }
    if FKnown[I].Address = Address then
    begin
      { small letters, so that both can be compared }
      FKnown[I].Mac := LowerCase(Mac);
      Exit;
    end;
  SetLength(FKnown, Length(FKnown) + 1);
  FKnown[High(FKnown)].Address := Address;
  FKnown[High(FKnown)].Mac := LowerCase(Mac);
end;

function TArpWatch.MacOf(const Address: string): string;
var
  I: Integer;
begin
  for I := 0 to High(FKnown) do
    if FKnown[I].Address = Address then
      Exit(FKnown[I].Mac);
  Result := '';
end;

function TArpWatch.Check(Packet: TPacket): string;
var
  Address, Mac, Known: string;
begin
  Result := '';
  if not Packet.Has('ARP') then
    Exit;
  Address := Packet['ARP.psrc'];
  Mac := Packet['ARP.hwsrc'];
  { a question that only asks whether an address is free }
  if Address = '0.0.0.0' then
    Exit;
  { the frame comes from another card than the one it praises }
  if Packet.Has('Ethernet') and (Packet['Ethernet.src'] <> Mac) and
    (Packet.Num['ARP.op'] = 2) then
    Exit(Format('%s says that %s has %s', [Packet['Ethernet.src'], Address,
      Mac]));
  Known := MacOf(Address);
  { the first claim is believed }
  if Known = '' then
    Add(Address, Mac)
  { the same address at another card: a new device, or an attack }
  else if Known <> Mac then
    Result := Format('%s had %s and now claims %s', [Address, Known, Mac]);
end;

end.
