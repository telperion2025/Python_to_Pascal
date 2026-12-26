program packets_demo;

{ Packets as in scapy and names as in dnspython, without touching the
  network: a question to a name server is built, written to a capture file
  in memory, read again, taken apart and filtered, and ARP spoofing is
  noticed. The unit Capture does the same with packets from the network. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Dns, Packets, Pcap, Capture;

const
  { the addresses of the three devices; the stranger wants to be taken for the
    router }
  PC = '00:11:22:33:44:55';
  ROUTER = '00:11:22:33:44:66';
  STRANGER = '00:11:22:33:44:77';

{ the packets of a small conversation }
procedure WriteCapture(Stream: TStream);
var
  Writer: TPcapWriter;
  Moment: Integer;
  Answer: TDnsMessage;

  { writes a packet one second after the last one and frees it }
  procedure Put(Packet: TPacket);
  begin
    Inc(Moment);
    Writer.Write(Packet.Build, 1700000000 + Moment);
    Packet.Free;
  end;

begin
  Moment := 0;
  Writer := TPcapWriter.Create(Stream);
  { the PC asks everybody who has the address 10.0.0.1 }
  Put(TPacket.Create.Ether(BROADCAST_MAC, PC).Arp('10.0.0.1', '10.0.0.5',
    PC));
  { the router answers: 2 marks an answer }
  Put(TPacket.Create.Ether(PC, ROUTER).Arp('10.0.0.5', '10.0.0.1', ROUTER,
    PC, 2));
  { the PC asks the name server, which is the router, for an address }
  Put(TPacket.Create.Ether(ROUTER, PC).IP('10.0.0.1', '10.0.0.5').Udp(53,
    40000).DnsQuery('www.example.org'));
  { the answer of the name server: a message that is marked as an answer, with
    the question and one record }
  Answer := TDnsMessage.Create;
  Answer.Flags := DNS_QR;
  Answer.AddQuestion('www.example.org', DNS_A);
  SetLength(Answer.Answer, 1);
  Answer.Answer[0] := Dns.MakeRecord('www.example.org', 300, DNS_A,
    '192.0.2.7');
  Put(TPacket.Create.Ether(PC, ROUTER).IP('10.0.0.5', '10.0.0.1').Udp(40000,
    53).DnsMessage(Answer));
  { the beginning of a TCP connection to that address; option 2 is the largest
    segment, $05B4 = 1460 bytes }
  Put(TPacket.Create.Ether('00:11:22:33:44:66', PC).IP('192.0.2.7',
    '10.0.0.5').Tcp(443, 40001, 'S').TcpOption(2, #5#$B4));
  { and now the stranger says that 10.0.0.1 is theirs }
  Put(TPacket.Create.Ether(PC, STRANGER).Arp('10.0.0.5', '10.0.0.1',
    STRANGER, PC, 2));
  Writer.Free;
end;

var
  Stream: TMemoryStream;
  Reader: TPcapReader;
  List: TPacketList;
  Packet: TPacket;
  Watch: TArpWatch;
  I: Integer;
begin
  Stream := TMemoryStream.Create;
  WriteCapture(Stream);
  { the same stream is read from its beginning }
  Stream.Position := 0;
  Reader := TPcapReader.Create(Stream);
  List := TPacketList.Create;
  { the packets go into a list, which frees them later }
  repeat
    Packet := Reader.NextPacket;
    if Packet <> nil then
      List.Add(Packet);
  until Packet = nil;
  Reader.Free;

  { one line for each packet }
  WriteLn(List.Summary(True));
  WriteLn;
  { the filter language is that of tcpdump }
  WriteLn('Filter "udp and port 53":');
  for Packet in List.Select('udp and port 53') do
    WriteLn('  ', Packet.SPrintF('%IP.src% to %IP.dst%, %UDP.len% bytes'));
  WriteLn;
  { one packet with all its fields }
  WriteLn(List[4].ShowText);

  { remembers which hardware address belongs to which IP address and reports a
    change }
  Watch := TArpWatch.Create;
  for I := 0 to List.Count - 1 do
    { the watch believes the first claim, so a second question about the same
      packet gets the same answer }
    if Watch.Check(List[I]) <> '' then
      WriteLn('ARP spoofing? ', Watch.Check(List[I]));
  Watch.Free;
  List.Free;
  Stream.Free;
end.
