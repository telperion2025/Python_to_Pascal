unit SFlow;

{ SFlow - samples of traffic and counters that switches send as sFlow
  version 5 (original code, from the specification of sflow.org and its
  extension for hosts; the names of the counters are the ones that InMon's
  sflowtool prints).

    Collector := TSFlowCollector.Create;
    Datagram := Collector.Receive(60);
    for Sample in Datagram.Samples do
      WriteLn(Sample.ToString);

  A flow sample holds the beginning of one packet of the many that the
  switch forwarded; GetPacket takes it apart. A counter sample holds the
  counters of an interface, of the processor and of a host. Other records
  are kept as bytes.

  Not here: versions 2 and 4, writing sFlow. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, SocketX, Packets, NetFlow;

type
  { one record of a sample, as it stands in the datagram }
  TSFlowRecord = record
    Enterprise, Format: UInt32;
    Data: string;
  end;

  TSFlowCounter = record
    Name, Value: string;
  end;

  TSFlowSample = record
    { of the types that are not known only the number is told }
    Enterprise, SampleType: UInt32;
    IsFlow, IsCounters: Boolean;
    Sequence: UInt32;
    { 0 and an ifIndex for an interface }
    SourceType, SourceIndex: UInt32;
    { of a flow sample: one packet in SamplingRate was taken, SamplePool
      went through, Drops were lost for want of time }
    SamplingRate, SamplePool, Drops: UInt32;
    { ifIndex, 0 if not known }
    InputPort, OutputPort: UInt32;
    { how the output is told: 0 an interface, 1 dropped, 2 to several, whose
      count is OutputPort }
    OutputFormat: UInt32;
    { 1 for Ethernet, 11 for IPv4, 12 for IPv6 }
    HeaderProtocol: UInt32;
    { the length of the whole packet, and what of it was cut off on purpose }
    FrameLength, Stripped: UInt32;
    { the beginning of the packet }
    Header: string;
    Counters: array of TSFlowCounter;
    Records: array of TSFlowRecord;
    { the value of a counter, '' if it was not sent }
    function Counter(const Name: string): string;
    { the header taken apart, which the caller frees; nil if there is none }
    function GetPacket: TPacket;
    function ToString: string;
  end;
  TSFlowSamples = array of TSFlowSample;

  TSFlowDatagram = record
    Version: Integer;
    { the address of the switch, and the part of it that sends }
    Agent: string;
    SubAgent: UInt32;
    Sequence: UInt32;
    { milliseconds since the start }
    UpTime: UInt32;
    { where it came from, if it came by a collector }
    Sender: string;
    Samples: TSFlowSamples;
  end;

  { waits for datagrams on a UDP port }
  TSFlowCollector = class
  private
    FSocket: TPySocket;
    FMalformed: Int64;
    function GetPort: Integer;
  public
    { port 0 takes a free one }
    constructor Create(APort: Integer = 6343;
      const Address: string = '0.0.0.0');
    destructor Destroy; override;
    { the next datagram; False if none came within Timeout seconds. What
      cannot be read is counted and passed over }
    function TryReceive(out Datagram: TSFlowDatagram; Timeout: Double):
      Boolean;
    { the same; raises EPyTimeoutError }
    function Receive(Timeout: Double): TSFlowDatagram;
    property Port: Integer read GetPort;
    property Malformed: Int64 read FMalformed;
  end;

{ raises EFlowError }
function DecodeSFlow(const Data: string): TSFlowDatagram;

implementation

type
  { reads what stands in Data one after the other }
  TXdrReader = record
    Data: string;
    Position: SizeInt;
    function Left: SizeInt;
    function Bytes(Count: SizeInt): string;
    function Number(Size: Integer): UInt64;
    function U32: UInt32;
    { with its length in front, filled up to a multiple of four }
    function Opaque: string;
    function Address: string;
  end;

const
  { the counters of a record: the name and a letter for its kind, 4 and 8 a
    number of so many bytes, p hundredths of a percent, f a number with
    fraction, m the like of 4 that is not known when all bits are set }
  COUNTER_RECORDS: array[0..7] of record
    Format: UInt32;
    Layout: string;
  end = (
    (Format: 1; Layout: 'ifIndex 4 networkType 4 ifSpeed 8 ifDirection 4 '
      + 'ifStatus 4 ifInOctets 8 ifInUcastPkts 4 ifInMulticastPkts 4 '
      + 'ifInBroadcastPkts 4 ifInDiscards 4 ifInErrors 4 '
      + 'ifInUnknownProtos 4 ifOutOctets 8 ifOutUcastPkts 4 '
      + 'ifOutMulticastPkts 4 ifOutBroadcastPkts 4 ifOutDiscards 4 '
      + 'ifOutErrors 4 ifPromiscuousMode 4'),
    (Format: 2; Layout: 'dot3StatsAlignmentErrors 4 dot3StatsFCSErrors 4 '
      + 'dot3StatsSingleCollisionFrames 4 '
      + 'dot3StatsMultipleCollisionFrames 4 dot3StatsSQETestErrors 4 '
      + 'dot3StatsDeferredTransmissions 4 dot3StatsLateCollisions 4 '
      + 'dot3StatsExcessiveCollisions 4 '
      + 'dot3StatsInternalMacTransmitErrors 4 '
      + 'dot3StatsCarrierSenseErrors 4 dot3StatsFrameTooLongs 4 '
      + 'dot3StatsInternalMacReceiveErrors 4 dot3StatsSymbolErrors 4'),
    (Format: 5; Layout: 'in_vlan 4 octets 8 ucastPkts 4 multicastPkts 4 '
      + 'broadcastPkts 4 discards 4'),
    (Format: 1001; Layout: '5s_cpu p 1m_cpu p 5m_cpu p total_memory_bytes 8 '
      + 'free_memory_bytes 8'),
    (Format: 2003; Layout: 'cpu_load_one f cpu_load_five f '
      + 'cpu_load_fifteen f cpu_proc_run 4 cpu_proc_total 4 cpu_num 4 '
      + 'cpu_speed 4 cpu_uptime 4 cpu_user 4 cpu_nice 4 cpu_system 4 '
      + 'cpu_idle 4 cpu_wio 4 cpuintr 4 cpu_sintr 4 cpuinterrupts 4 '
      + 'cpu_contexts 4'),
    (Format: 2004; Layout: 'mem_total 8 mem_free 8 mem_shared 8 '
      + 'mem_buffers 8 mem_cached 8 swap_total 8 swap_free 8 page_in 4 '
      + 'page_out 4 swap_in 4 swap_out 4'),
    (Format: 2005; Layout: 'disk_total 8 disk_free 8 disk_partition_max_used '
      + 'p disk_reads 4 disk_bytes_read 8 disk_read_time 4 disk_writes 4 '
      + 'disk_bytes_written 8 disk_write_time 4'),
    (Format: 2006; Layout: 'nio_bytes_in 8 nio_pkts_in 4 nio_errs_in 4 '
      + 'nio_drops_in 4 nio_bytes_out 8 nio_pkts_out 4 nio_errs_out 4 '
      + 'nio_drops_out 4'));

{ ---- Reading ---- }

function TXdrReader.Left: SizeInt;
begin
  Result := Length(Data) - Position + 1;
end;

function TXdrReader.Bytes(Count: SizeInt): string;
begin
  { every read goes through here, so no datagram leads beyond its end }
  if (Count < 0) or (Count > Left) then
    raise EFlowError.Create('the datagram ends too early');
  Result := System.Copy(Data, Position, Count);
  Inc(Position, Count);
end;

function TXdrReader.Number(Size: Integer): UInt64;
var
  C: Char;
begin
  Result := 0;
  for C in Bytes(Size) do
    { the highest byte first }
    Result := (Result shl 8) or Ord(C);
end;

function TXdrReader.U32: UInt32;
begin
  Result := UInt32(Number(4));
end;

function TXdrReader.Opaque: string;
var
  Size: SizeInt;
begin
  Size := U32;
  Result := Bytes(Size);
  { some senders leave out the filling at the end }
  { the bytes up to the next multiple of four }
  Size := (4 - Size and 3) and 3;
  if Size > Left then
    Size := Left;
  Bytes(Size);
end;

function TXdrReader.Address: string;
var
  { the field knows how to write an address }
  Field: TFlowField;
begin
  Field := Default(TFlowField);
  case U32 of
    { no address }
    0: Exit('');
    1:
      begin
        Field.Id := FLOW_SOURCE_IPV4;
        Field.Data := Bytes(4);
      end;
    2:
      begin
        Field.Id := FLOW_SOURCE_IPV6;
        Field.Data := Bytes(16);
      end;
  else
    raise EFlowError.Create('an address of an unknown kind');
  end;
  Result := Field.Text;
end;

function NewReader(const Data: string): TXdrReader;
begin
  Result.Data := Data;
  Result.Position := 1;
end;

{ a number that says enterprise and format }
procedure SplitTag(Tag: UInt32; out Enterprise, Format: UInt32);
begin
  { 20 bits for the company, 12 for the format }
  Enterprise := Tag shr 12;
  Format := Tag and $FFF;
end;

{ ---- Samples ---- }

procedure AddCounter(var Sample: TSFlowSample; const Name, Value: string);
var
  N: Integer;
begin
  N := Length(Sample.Counters);
  SetLength(Sample.Counters, N + 1);
  Sample.Counters[N].Name := Name;
  Sample.Counters[N].Value := Value;
end;

{ as sflowtool prints it }
function CounterText(var Reader: TXdrReader; Kind: Char): string;
var
  Settings: TFormatSettings;
  Bits: UInt32;
  Fraction: Single absolute Bits;
begin
  Settings := DefaultFormatSettings;
  { the point, whatever the computer is set to }
  Settings.DecimalSeparator := '.';
  case Kind of
    '8': Result := UIntToStr(Reader.Number(8));
    'p':
      begin
        Bits := Reader.U32;
        { not known }
        { all bits set }
        if Bits = High(UInt32) then
          Exit('-1.00');
        Result := FormatFloat('0.00', Bits / 100, Settings);
      end;
    'f':
      begin
        { Fraction lies over the same bytes }
        Bits := Reader.U32;
        Result := FormatFloat('0.000', Fraction, Settings);
      end;
  else
    Result := UIntToStr(Reader.U32);
  end;
end;

procedure ReadCounters(var Sample: TSFlowSample; const Item: TSFlowRecord);
var
  I, J: Integer;
  Parts: TStringArray;
  Reader: TXdrReader;
begin
  { only the records of sFlow itself have a known layout }
  if Item.Enterprise <> 0 then
    Exit;
  for I := 0 to High(COUNTER_RECORDS) do
    if COUNTER_RECORDS[I].Format = Item.Format then
    begin
      { name and letter by turns }
      Parts := COUNTER_RECORDS[I].Layout.Split([' ']);
      Reader := NewReader(Item.Data);
      for J := 0 to High(Parts) div 2 do
        AddCounter(Sample, Parts[2 * J], CounterText(Reader,
          Parts[2 * J + 1][1]));
    end;
end;

procedure ReadFlow(var Sample: TSFlowSample; const Item: TSFlowRecord);
var
  Reader: TXdrReader;
begin
  { 1 is a sampled header, 1001 data of the switch, 1002 of the router }
  if (Item.Enterprise <> 0) or not ((Item.Format = 1) or (Item.Format = 1001)
    or (Item.Format = 1002)) then
    Exit;
  Reader := NewReader(Item.Data);
  case Item.Format of
    1:
      begin
        Sample.HeaderProtocol := Reader.U32;
        { the length on the wire, of which only the beginning was sent }
        Sample.FrameLength := Reader.U32;
        Sample.Stripped := Reader.U32;
        Sample.Header := Reader.Opaque;
      end;
    1001:
      begin
        AddCounter(Sample, 'in_vlan', UIntToStr(Reader.U32));
        AddCounter(Sample, 'in_priority', UIntToStr(Reader.U32));
        AddCounter(Sample, 'out_vlan', UIntToStr(Reader.U32));
        AddCounter(Sample, 'out_priority', UIntToStr(Reader.U32));
      end;
    1002:
      begin
        AddCounter(Sample, 'nextHop', Reader.Address);
        AddCounter(Sample, 'srcSubnetMask', UIntToStr(Reader.U32));
        AddCounter(Sample, 'dstSubnetMask', UIntToStr(Reader.U32));
      end;
  end;
end;

function ReadSample(Tag: UInt32; const Data: string): TSFlowSample;
var
  Reader: TXdrReader;
  Expanded: Boolean;
  Count, Value: UInt32;
  I: Integer;
begin
  Result := Default(TSFlowSample);
  SplitTag(Tag, Result.Enterprise, Result.SampleType);
  { records of companies are kept, but not read }
  if (Result.Enterprise <> 0) or not (Result.SampleType in [1..4]) then
    Exit;
  { 1 and 3 are flows, 2 and 4 counters }
  Result.IsFlow := Odd(Result.SampleType);
  Result.IsCounters := not Result.IsFlow;
  { 3 and 4 have more room for the numbers of interfaces }
  Expanded := Result.SampleType >= 3;
  Reader := NewReader(Data);
  Result.Sequence := Reader.U32;
  Result.SourceType := Reader.U32;
  if Expanded then
    Result.SourceIndex := Reader.U32
  else
  begin
    { the short form has both in one number }
    Result.SourceIndex := Result.SourceType and $FFFFFF;
    Result.SourceType := Result.SourceType shr 24;
  end;
  if Result.IsFlow then
  begin
    { one packet of so many was taken }
    Result.SamplingRate := Reader.U32;
    Result.SamplePool := Reader.U32;
    Result.Drops := Reader.U32;
    if Expanded then
    begin
      { the format of the input port is not kept }
      Reader.U32;
      Result.InputPort := Reader.U32;
      Result.OutputFormat := Reader.U32;
      Result.OutputPort := Reader.U32;
    end
    else
    begin
      { the two highest bits are the format }
      Result.InputPort := Reader.U32 and $3FFFFFFF;
      Value := Reader.U32;
      Result.OutputFormat := Value shr 30;
      Result.OutputPort := Value and $3FFFFFFF;
    end;
  end;
  Count := Reader.U32;
  { each record needs eight bytes, so Count cannot be true }
  if Count > Reader.Left div 8 then
    raise EFlowError.Create('the datagram ends too early');
  SetLength(Result.Records, Count);
  for I := 0 to Integer(Count) - 1 do
  begin
    SplitTag(Reader.U32, Result.Records[I].Enterprise,
      Result.Records[I].Format);
    { with its length, so an unknown record does no harm }
    Result.Records[I].Data := Reader.Opaque;
    if Result.IsFlow then
      ReadFlow(Result, Result.Records[I])
    else
      ReadCounters(Result, Result.Records[I]);
  end;
end;

function DecodeSFlow(const Data: string): TSFlowDatagram;
var
  Reader: TXdrReader;
  Count, Tag: UInt32;
  I: Integer;
begin
  Result := Default(TSFlowDatagram);
  Reader := NewReader(Data);
  Tag := Reader.U32;
  { the older versions have another head }
  if Tag <> 5 then
    raise EFlowError.CreateFmt('version %d of sFlow is not known here', [Tag]);
  Result.Version := 5;
  Result.Agent := Reader.Address;
  Result.SubAgent := Reader.U32;
  Result.Sequence := Reader.U32;
  Result.UpTime := Reader.U32;
  Count := Reader.U32;
  { the same check for the samples }
  if Count > Reader.Left div 8 then
    raise EFlowError.Create('the datagram ends too early');
  SetLength(Result.Samples, Count);
  for I := 0 to Integer(Count) - 1 do
  begin
    Tag := Reader.U32;
    Result.Samples[I] := ReadSample(Tag, Reader.Opaque);
  end;
end;

function TSFlowSample.Counter(const Name: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Counters) do
    if Counters[I].Name = Name then
      Exit(Counters[I].Value);
  Result := '';
end;

function TSFlowSample.GetPacket: TPacket;
begin
  { a sample of counters has no packet }
  if Header = '' then
    Exit(nil);
  { 1 is Ethernet, 11 IPv4 and 12 IPv6 }
  case HeaderProtocol of
    1: Result := TPacket.FromBytes(Header, LINK_ETHERNET);
    11: Result := TPacket.FromBytes(Header, LINK_RAW);
    12: Result := TPacket.FromBytes(Header, LINK_IPV6);
  else
    { an unknown kind stays a row of bytes }
    Result := TPacket.Create.Raw(Header);
  end;
end;

function TSFlowSample.ToString: string;
var
  Packet: TPacket;
  I: Integer;
begin
  if IsFlow then
  begin
    Result := Format('flow, interface %d to %d, 1 in %d, %d bytes',
      [InputPort, OutputPort, SamplingRate, FrameLength]);
    Packet := GetPacket;
    if Packet <> nil then
    begin
      Result := Result + ': ' + Packet.Summary;
      { the packet belongs to the caller }
      Packet.Free;
    end;
  end
  else if IsCounters then
  begin
    Result := Format('counters of source %d:%d', [SourceType, SourceIndex]);
    for I := 0 to High(Counters) do
      Result := Result + ' ' + Counters[I].Name + ' ' + Counters[I].Value;
  end
  else
    Result := Format('sample %d:%d', [Enterprise, SampleType]);
end;

{ ---- The collector ---- }

constructor TSFlowCollector.Create(APort: Integer; const Address: string);
begin
  inherited Create;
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

destructor TSFlowCollector.Destroy;
begin
  FSocket.Free;
  inherited Destroy;
end;

function TSFlowCollector.GetPort: Integer;
begin
  Result := FSocket.GetSockName.Port;
end;

function TSFlowCollector.TryReceive(out Datagram: TSFlowDatagram;
  Timeout: Double): Boolean;
var
  From: TSockAddress;
  Data: string;
  Deadline, Left: Int64;
begin
  Datagram := Default(TSFlowDatagram);
  { one limit for the whole wait, also when wrong datagrams arrive }
  Deadline := SocketX.MonotonicNs + Round(Timeout * 1e9);
  repeat
    Left := Deadline - SocketX.MonotonicNs;
    if Left <= 0 then
      Exit(False);
    try
      FSocket.SetTimeout(Left / 1e9);
      Data := FSocket.RecvFromStr(65535, From);
    except
      on E: EPyTimeoutError do
        Exit(False);
    end;
    try
      Datagram := DecodeSFlow(Data);
      Datagram.Sender := From.Host;
      Exit(True);
    except
      on E: EFlowError do
        { anyone can send to an open port, so a wrong datagram is only counted
          }
        Inc(FMalformed);
    end;
  until False;
end;

function TSFlowCollector.Receive(Timeout: Double): TSFlowDatagram;
begin
  if not TryReceive(Result, Timeout) then
    raise EPyTimeoutError.Create('timed out');
end;

end.
