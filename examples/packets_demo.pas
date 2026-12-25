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
  PC = '00:11:22:33:44:55';
  ROUTER = '00:11:22:33:44:66';
  STRANGER = '00:11:22:33:44:77';

{ the packets of a small conversation }
procedure WriteCapture(Stream: TStream);
var
  Writer: TPcapWriter;
  Moment: Integer;
  Answer: TDnsMessage;

  procedure Put(Packet: TPacket);
  begin
    Inc(Moment);
    Writer.Write(Packet.Build, 1700000000 + Moment);
    Packet.Free;
  end;

begin
  Moment := 0;
  Writer := TPcapWriter.Create(Stream);
  Put(TPacket.Create.Ether(BROADCAST_MAC, PC).Arp('10.0.0.1', '10.0.0.5',
    PC));
  Put(TPacket.Create.Ether(PC, ROUTER).Arp('10.0.0.5', '10.0.0.1', ROUTER,
    PC, 2));
  Put(TPacket.Create.Ether(ROUTER, PC).IP('10.0.0.1', '10.0.0.5').Udp(53,
    40000).DnsQuery('www.example.org'));
  Answer := TDnsMessage.Create;
  Answer.Flags := DNS_QR;
  Answer.AddQuestion('www.example.org', DNS_A);
  SetLength(Answer.Answer, 1);
  Answer.Answer[0] := Dns.MakeRecord('www.example.org', 300, DNS_A,
    '192.0.2.7');
  Put(TPacket.Create.Ether(PC, ROUTER).IP('10.0.0.5', '10.0.0.1').Udp(40000,
    53).DnsMessage(Answer));
  Put(TPacket.Create.Ether('00:11:22:33:44:66', PC).IP('192.0.2.7',
    '10.0.0.5').Tcp(443, 40001, 'S').TcpOption(2, #5#$B4));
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
  Stream.Position := 0;
  Reader := TPcapReader.Create(Stream);
  List := TPacketList.Create;
  repeat
    Packet := Reader.NextPacket;
    if Packet <> nil then
      List.Add(Packet);
  until Packet = nil;
  Reader.Free;

  WriteLn(List.Summary(True));
  WriteLn;
  WriteLn('Filter "udp and port 53":');
  for Packet in List.Select('udp and port 53') do
    WriteLn('  ', Packet.SPrintF('%IP.src% to %IP.dst%, %UDP.len% bytes'));
  WriteLn;
  WriteLn(List[4].ShowText);

  Watch := TArpWatch.Create;
  for I := 0 to List.Count - 1 do
    if Watch.Check(List[I]) <> '' then
      WriteLn('ARP spoofing? ', Watch.Check(List[I]));
  Watch.Free;
  List.Free;
  Stream.Free;
end.
