program test_NetFlow;

{ Console test runner for NetFlow and SFlow. Packets that softflowd exported
  are compared with what the package netflow reads from them, sFlow with what
  sflowtool prints (src/netflow_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Packets, NetFlow, SFlow;

{$I netflow_goldens.inc}

var
  F: TStringArray;
  Row: string;
  Decoder: TFlowDecoder;

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  for J := 1 to Length(F[I]) div 2 do
    Result := Result + Chr(StrToInt('$' + System.Copy(F[I], 2 * J, 2)));
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

procedure Same(const Expected, Actual, What: string);
begin
  TestKit.CheckStr(Expected, Actual, System.Copy(Row, 1, 30) + ' ' + What);
end;

{ hexadecimal without zeros in front }
function Plain(const Data: string): string;
begin
  Result := Hex(Data).TrimLeft(['0']);
  if Result = '' then
    Result := '0';
end;

{ ---- NetFlow and IPFIX ---- }

procedure DoFlow;
var
  Packet, Again: TFlowPacket;
  Lines, Parts: TStringArray;
  I, J, Id, Field: Integer;
  Got: string;
begin
  Packet := Decoder.Decode(B(3), '192.0.2.1');
  Same(B(1), IntToStr(Packet.Version), 'version');
  Same(B(2), IntToStr(Packet.Sequence), 'sequence');
  TestKit.CheckInt(0, Packet.Unknown, 'no unknown set');
  { netflow keeps the records of version 9 about the exporter apart }
  if Packet.Version = 9 then
  begin
    TestKit.CheckBool(True, Packet.Flows[0].IsOption, 'an option first');
    System.Delete(Packet.Flows, 0, 1);
  end;
  Lines := B(4).Split([';']);
  TestKit.CheckInt(Length(Lines), Length(Packet.Flows), B(1)
    + ' count of flows');
  for I := 0 to High(Lines) do
  begin
    Parts := Lines[I].Split([',', '=']);
    for J := 0 to High(Parts) div 2 do
    begin
      Id := StrToInt(Parts[2 * J]);
      Got := 'missing';
      Field := Packet.Flows[I].IndexOf(Id);
      if Field >= 0 then
        Got := Plain(Packet.Flows[I].Fields[Field].Data);
      Same(Parts[2 * J + 1], Got, Format('flow %d field %d', [I, Id]));
    end;
  end;
  { cut packets raise EFlowError and nothing else }
  Got := B(3);
  J := 0;
  for I := 0 to Length(Got) - 1 do
    try
      Decoder.Decode(System.Copy(Got, 1, I));
    except
      on E: EFlowError do
        Inc(J);
    end;
  TestKit.Check(J > Length(Got) div 2, 'cut packets');
  if Packet.Version = 5 then
  begin
    Same(Hex(Got), Hex(NetFlow.EncodeVersion5(Packet)), 'encoded again');
    TestKit.CheckStr('10.0.0.5:8000 -> 10.0.0.9:35676 tcp 4 packets 220 bytes',
      Packet.Flows[0].ToString, 'ToString');
    { from the first of its four packets to the last }
    TestKit.CheckNear(1.75, Packet.Flows[0].Duration, 'Duration');
    Again := Packet;
    SetLength(Again.Flows, 31);
    Got := '';
    try
      NetFlow.EncodeVersion5(Again);
    except
      on E: EPyValueError do
        Got := E.Message;
    end;
    TestKit.CheckStr('a packet of version 5 holds 30 flows', Got, '31 flows');
  end;
end;

{ ---- sFlow ---- }

function Expand(const Address: string): string;
var
  Part: string;
  Colons: Integer;
begin
  { sflowtool writes all the zeros }
  if Pos(':', Address) = 0 then
    Exit(Address);
  Result := '';
  Colons := Length(Address.Split([':']));
  for Part in Address.Split([':']) do
  begin
    if Result <> '' then
      Result := Result + ':';
    if Part = '' then
      while Colons <= 8 do
      begin
        Result := Result + '0000';
        if Colons < 8 then
          Result := Result + ':';
        Inc(Colons);
      end
    else
      Result := Result + StringOfChar('0', 4 - Length(Part)) + Part;
  end;
end;

procedure DoSFlow;
var
  Datagram: TSFlowDatagram;
  Line, Key, Value, Got: string;
  S, R, I, Counter, Failed: Integer;
  Packet: TPacket;

  function Next: string;
  begin
    if (S < 0) or (Counter > High(Datagram.Samples[S].Counters))
      or (Datagram.Samples[S].Counters[Counter].Name <> Key) then
      Exit('other counter');
    Result := Datagram.Samples[S].Counters[Counter].Value;
    Inc(Counter);
  end;

begin
  Datagram := SFlow.DecodeSFlow(B(1));
  S := -1;
  R := -1;
  Counter := 0;
  Packet := nil;
  for Line in B(2).Split([#10]) do
  begin
    Key := Line.Split([' '])[0];
    Value := System.Copy(Line, Length(Key) + 2, MaxInt);
    case Key of
      'datagramVersion': Got := IntToStr(Datagram.Version);
      'agentSubId': Got := UIntToStr(Datagram.SubAgent);
      'agent': Got := Expand(Datagram.Agent);
      'packetSequenceNo': Got := UIntToStr(Datagram.Sequence);
      'sysUpTime': Got := UIntToStr(Datagram.UpTime);
      'samplesInPacket': Got := IntToStr(Length(Datagram.Samples));
      'sampleType_tag':
        begin
          Inc(S);
          R := -1;
          Counter := 0;
          Got := Format('%d:%d', [Datagram.Samples[S].Enterprise,
            Datagram.Samples[S].SampleType]);
        end;
      'sampleType':
        if Datagram.Samples[S].IsFlow then
          Got := 'FLOWSAMPLE'
        else if Datagram.Samples[S].IsCounters then
          Got := 'COUNTERSSAMPLE'
        else
          Got := '?';
      'sampleSequenceNo': Got := UIntToStr(Datagram.Samples[S].Sequence);
      'sourceId': Got := Format('%d:%d', [Datagram.Samples[S].SourceType,
        Datagram.Samples[S].SourceIndex]);
      'meanSkipCount': Got := UIntToStr(Datagram.Samples[S].SamplingRate);
      'samplePool': Got := UIntToStr(Datagram.Samples[S].SamplePool);
      'dropEvents': Got := UIntToStr(Datagram.Samples[S].Drops);
      'inputPort': Got := UIntToStr(Datagram.Samples[S].InputPort);
      'outputPort':
        begin
          Got := UIntToStr(Datagram.Samples[S].OutputPort);
          if Datagram.Samples[S].OutputFormat = 2 then
            Got := 'multiple ' + Got;
        end;
      'flowBlock_tag', 'counterBlock_tag':
        begin
          Inc(R);
          Got := Format('%d:%d', [Datagram.Samples[S].Records[R].Enterprise,
            Datagram.Samples[S].Records[R].Format]);
        end;
      'headerProtocol':
        Got := UIntToStr(Datagram.Samples[S].HeaderProtocol);
      'sampledPacketSize': Got := UIntToStr(Datagram.Samples[S].FrameLength);
      'strippedBytes': Got := UIntToStr(Datagram.Samples[S].Stripped);
      'headerLen': Got := IntToStr(Length(Datagram.Samples[S].Header));
      'headerBytes':
        begin
          Value := LowerCase(Value.Replace('-', ''));
          Got := Hex(Datagram.Samples[S].Header);
          Packet.Free;
          Packet := Datagram.Samples[S].GetPacket;
        end;
      'srcMAC':
        begin
          Value := LowerCase(Value);
          Got := Packet['Ether.src'].Replace(':', '');
        end;
      'srcIP': Got := Packet['IP.src'];
      'dstIP6': Got := Expand(Packet['IPv6.dst']);
      'TCPDstPort': Got := IntToStr(Packet.Num['TCP.dport']);
      'UDPSrcPort': Got := IntToStr(Packet.Num['UDP.sport']);
      { what sflowtool works out of the header, and headings }
      'flowSampleType', 'extendedType', 'skipping', 'dstMAC', 'ethernet_type',
      'IPSize', 'ip.tot_len', 'dstIP', 'IPProtocol', 'IPTOS', 'IPTTL', 'IPID',
      'TCPSrcPort', 'TCPFlags', 'IP6_label', 'IPV6_payloadLen', 'srcIP6',
      'UDPDstPort', 'UDPBytes': Got := Value;
    else
      Got := Next;
    end;
    Same(Value, Got, Key);
  end;
  Packet.Free;
  Failed := 0;
  for I := 0 to Length(B(1)) - 1 do
    try
      SFlow.DecodeSFlow(System.Copy(B(1), 1, I));
    except
      on E: EFlowError do
        Inc(Failed);
    end;
  { the filling at the end may be missing }
  TestKit.Check(Length(B(1)) - Failed <= 3, 'cut datagrams');
end;

procedure RunGoldens;
var
  I: Integer;
begin
  Decoder := TFlowDecoder.Create;
  for I := 0 to High(GOLDENS) do
  begin
    Row := GOLDENS[I];
    F := Row.Split([' ']);
    case F[0] of
      'flow': DoFlow;
      'forget': Decoder.ForgetTemplates;
      'sflow': DoSFlow;
    end;
  end;
  Decoder.Free;
end;

{ ---- What softflowd does not send ---- }

function U16(Value: Integer): string;
begin
  Result := Chr(Value shr 8 and 255) + Chr(Value and 255);
end;

function MakeSet(Id: Integer; const Body: string): string;
begin
  Result := U16(Id) + U16(Length(Body) + 4) + Body;
end;

{ a message of IPFIX, RFC 7011 }
function Message(const Sets: string; Domain: Integer = 7): string;
begin
  Result := U16(10) + U16(Length(Sets) + 16) + #0#0#0#1#0#0#0#2#0#0
    + U16(Domain) + Sets;
end;

procedure TestTemplates;
var
  D: TFlowDecoder;
  Packet: TFlowPacket;
  Template, Data, Got: string;
begin
  D := TFlowDecoder.Create;
  { interfaceName of any length, a field of company 4711, a time, a
    number with sign and a float }
  Template := U16(300) + U16(6) + U16(82) + U16(65535) + U16($8001) + U16(2)
    + #0#0 + U16(4711) + U16(154) + U16(8) + U16(434) + U16(2) + U16(311)
    + U16(4) + U16(276) + U16(1);
  Data := #4'eth0' + #1#2 + #$E8#$FE#$6F#$80#$80#0#0#0 + #$FF#$FE
    + #0#0#0#9 + #1 + #255 + U16(3) + 'abc' + #0#0 + StringOfChar(#0, 8)
    + #0#5 + #0#0#0#0 + #2;
  Packet := D.Decode(Message(MakeSet(300, Data)));
  TestKit.CheckInt(1, Packet.Unknown, 'data before the template');
  TestKit.CheckInt(0, Length(Packet.Flows), 'nothing read');
  Packet := D.Decode(Message(MakeSet(2, Template) + MakeSet(300, Data)));
  TestKit.CheckInt(1, Packet.Templates, 'a template');
  TestKit.CheckInt(2, Length(Packet.Flows), 'two flows');
  TestKit.CheckStr('eth0', Packet.Flows[0].Text('interfaceName'), 'a string');
  TestKit.CheckStr('abc', Packet.Flows[1].Text(82), 'long form of a length');
  TestKit.CheckStr('field 4711.1', Packet.Flows[0].Fields[1].Name,
    'a field of a company');
  TestKit.CheckStr('0102', Packet.Flows[0].Fields[1].Text, 'its bytes');
  TestKit.CheckStr('2023-11-14T22:13:20.500000', Packet.Flows[0].Text(
    'flowStartMicroseconds'), 'a time');
  TestKit.CheckStr('true', Packet.Flows[0].Fields[5].Text, 'true');
  TestKit.CheckStr('false', Packet.Flows[1].Fields[5].Text, 'false');
  { the templates of another device are its own }
  Packet := D.Decode(Message(MakeSet(300, Data)), '192.0.2.9');
  TestKit.CheckInt(1, Packet.Unknown, 'another exporter');
  Packet := D.Decode(Message(MakeSet(300, Data), 8));
  TestKit.CheckInt(1, Packet.Unknown, 'another domain');
  { taken back }
  D.Decode(Message(MakeSet(2, U16(300) + U16(0))));
  TestKit.CheckInt(0, D.TemplateCount, 'template taken back');
  D.Decode(Message(MakeSet(2, Template)));
  D.Decode(Message(MakeSet(2, U16(2) + U16(0))));
  TestKit.CheckInt(0, D.TemplateCount, 'all templates taken back');
  { options }
  D.Decode(Message(MakeSet(3, U16(400) + U16(2) + U16(1) + U16(10) + U16(4)
    + U16(82) + U16(6))));
  Packet := D.Decode(Message(MakeSet(400, #0#0#0#3'eth1'#0#0)));
  TestKit.CheckBool(True, Packet.Flows[0].IsOption, 'an option');
  TestKit.CheckBool(True, Packet.Flows[0].Fields[0].Scope, 'its scope');
  TestKit.CheckStr('ingressInterface 3, interfaceName eth1',
    Packet.Flows[0].ToString, 'its text');
  { both ways of a connection in one record }
  D.Decode(Message(MakeSet(2, U16(600) + U16(2) + U16(1) + U16(2)
    + U16($8001) + U16(2) + #0#0 + U16(29305))));
  Packet := D.Decode(Message(MakeSet(600, #0#5#0#7)));
  TestKit.CheckStr('octetDeltaCount 5, reverseOctetDeltaCount 7',
    Packet.Flows[0].ToString, 'both ways');
  TestKit.CheckInt64(5, Packet.Flows[0].Octets, 'this way');
  { records without contents would never end }
  Got := '';
  try
    D.Decode(Message(MakeSet(2, U16(500) + U16(1) + U16(1) + U16(0))
      + MakeSet(500, 'x')));
  except
    on E: EFlowError do
      Got := E.Message;
  end;
  TestKit.CheckStr('a template whose records are empty', Got, 'no contents');
  Got := '';
  try
    D.Decode(#0#8#0#0);
  except
    on E: EFlowError do
      Got := E.Message;
  end;
  TestKit.CheckStr('version 8 is not known here', Got, 'version 8');
  D.Free;
  TestKit.CheckStr('sourceIPv4Address', NetFlow.FieldName(8), 'FieldName');
  TestKit.CheckInt(8, NetFlow.FieldId('sourceIPv4Address'), 'FieldId');
  TestKit.CheckStr('', NetFlow.FieldName(30000), 'no such field');
  TestKit.CheckInt(0, NetFlow.FieldId('nothing'), 'no such name');
end;

procedure TestTable;
var
  Packet: TFlowPacket;
  Table: TFlowTable;
  Total: TFlowTotal;
  Got: string;
  Key: TFlowKey;
const
  EXPECTED: array[TFlowKey] of string = (
    '10.0.0.5=1500/3/2 10.0.0.9=600/6/1 10.0.0.1=20/1/1 ',
    '10.0.0.9=1020/3/2 10.0.0.5=600/6/1 10.0.0.1=500/1/1 ',
    '10.0.0.5 -> 10.0.0.9=1000/2/1 10.0.0.9 -> 10.0.0.5=600/6/1 '
      + '10.0.0.5 -> 10.0.0.1=500/1/1 10.0.0.1 -> 10.0.0.9=20/1/1 ',
    '80=1000/2/1 1234=600/6/1 53=500/1/1 0=20/1/1 ',
    '1234=1000/2/1 80=600/6/1 9=500/1/1 0=20/1/1 ',
    'tcp=1600/8/2 udp=500/1/1 icmp=20/1/1 ',
    '=2120/10/4 ', '=2120/10/4 ');
begin
  Packet := Default(TFlowPacket);
  SetLength(Packet.Flows, 4);
  Packet.Flows[0] := NetFlow.MakeFlow('10.0.0.9', 1234, '10.0.0.5', 80, 6, 6,
    600);
  Packet.Flows[1] := NetFlow.MakeFlow('10.0.0.5', 80, '10.0.0.9', 1234, 6, 2,
    1000);
  Packet.Flows[2] := NetFlow.MakeFlow('10.0.0.5', 53, '10.0.0.1', 9, 17, 1,
    500);
  Packet.Flows[3] := NetFlow.MakeFlow('10.0.0.1', 0, '10.0.0.9', 0, 1, 1, 20);
  for Key := Low(TFlowKey) to High(TFlowKey) do
  begin
    Table := TFlowTable.Create(Key);
    Table.Add(Packet.Flows);
    Got := '';
    for Total in Table.Top(0) do
      Got := Got + Format('%s=%d/%d/%d ', [Total.Key, Total.Octets,
        Total.Packets, Total.Flows]);
    TestKit.CheckStr(EXPECTED[Key], Got, Format('sums %d', [Ord(Key)]));
    TestKit.CheckInt(1, Length(Table.Top(1)), 'the first');
    Table.Free;
  end;
end;

procedure TestCollectors;
var
  Flows: TFlowCollector;
  Samples: TSFlowCollector;
  S: TPySocket;
  Packet: TFlowPacket;
  Datagram: TSFlowDatagram;
  Got: string;
begin
  S := TPySocket.Create(AF_INET, SOCK_DGRAM);
  Flows := TFlowCollector.Create(0, '127.0.0.1');
  Packet := Default(TFlowPacket);
  Packet.Sequence := 9;
  SetLength(Packet.Flows, 1);
  Packet.Flows[0] := NetFlow.MakeFlow('10.0.0.9', 1, '10.0.0.5', 2, 17, 3, 4);
  S.SendToStr('nonsense', SocketX.InetAddr('127.0.0.1', Flows.Port));
  S.SendToStr(NetFlow.EncodeVersion5(Packet), SocketX.InetAddr('127.0.0.1',
    Flows.Port));
  Packet := Flows.Receive(5);
  TestKit.CheckStr('10.0.0.9:1 -> 10.0.0.5:2 udp 3 packets 4 bytes',
    Packet.Flows[0].ToString, 'received');
  TestKit.CheckStr('127.0.0.1', Packet.Exporter, 'from');
  TestKit.CheckInt64(1, Flows.Malformed, 'nonsense is counted');
  TestKit.CheckBool(False, Flows.TryReceive(Packet, 0.01), 'nothing more');
  Got := '';
  try
    Flows.Receive(0.01);
  except
    on E: EPyTimeoutError do
      Got := E.Message;
  end;
  TestKit.CheckStr('timed out', Got, 'Receive');
  Flows.Free;

  Samples := TSFlowCollector.Create(0, '127.0.0.1');
  { the last golden but five }
  F := GOLDENS[High(GOLDENS) - 5].Split([' ']);
  S.SendToStr('nonsense', SocketX.InetAddr('127.0.0.1', Samples.Port));
  S.SendToStr(B(1), SocketX.InetAddr('127.0.0.1', Samples.Port));
  Datagram := Samples.Receive(5);
  TestKit.CheckStr('192.0.2.1', Datagram.Agent, 'sFlow received');
  TestKit.CheckStr('flow, interface 3 to 5, 1 in 512, 1518 bytes: Ether / IP '
    + '/ TCP 10.0.0.9:1 > 10.0.0.5:http S / Raw',
    Datagram.Samples[0].ToString, 'its text');
  TestKit.CheckStr('10', Datagram.Samples[0].Counter('in_vlan'), 'Counter');
  TestKit.CheckInt64(1, Samples.Malformed, 'sFlow nonsense');
  Samples.Free;
  S.Free;
end;

begin
  RunGoldens;
  TestTemplates;
  TestTable;
  TestCollectors;
  Halt(TestKit.TestFinish);
end.
