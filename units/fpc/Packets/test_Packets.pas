program test_Packets;

{ Console test runner for Packets, Pcap and Capture. Packets, their text,
  capture files and filters are compared with scapy 2.8.0 and tcpdump
  (src/packets_goldens.py). The tests of the network run on the loopback, on
  Linux with the rights to capture; elsewhere they are left out.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, TestKit, SocketX, Dns, Packets,
  Pcap, Capture;

{$I packets_goldens.inc}

var
  F: TStringArray;
  Row: string;
  { the capture that the filters are for }
  Captured: TPacketList;

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  for J := 1 to Length(F[I]) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F[I], 2 * J, 2)));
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
  TestKit.CheckStr(Expected, Actual, Row + ' ' + What);
end;

procedure DoPacket;
var
  P: TPacket;
  Path: string;
begin
  P := TPacket.FromBytes(B(2), StrToInt(F[1]));
  Same(B(3), P.Summary, 'summary');
  if B(4) <> '' then
    Same(B(4), P.ShowText, 'text');
  Same(Hex(B(2)), Hex(P.Build), 'bytes');
  { computed once more }
  for Path in TStringArray.Create('Ethernet.type', 'Dot1Q.type', 'IP.ihl',
    'IP.len', 'IP.chksum', 'IPv6.plen', 'TCP.dataofs', 'TCP.chksum',
    'UDP.len', 'UDP.chksum', 'ICMP.chksum', 'IPerror.len',
    'IPerror.chksum', 'UDPerror.chksum', 'ICMPerror.chksum',
    'CookedLinux.proto') do
    if P.HasField(Path) and not (P.HasField('IP.flags') and (Pos('UDP',
      Path) = 1) and ((P['IP.flags'] = 'MF') or (P.Num['IP.frag'] > 0)))
      and (P.LayerCount > 1) and not ((Path = 'Ethernet.type') and
      (P.Layers[1].Kind = lkRaw)) then
      P.SetAuto(Path);
  Same(Hex(B(2)), Hex(P.Build), 'computed');
  P.Free;
end;

procedure DoIcmp6;
var
  P: TPacket;
begin
  P := TPacket.FromBytes(B(1), LINK_RAW);
  Same(Hex(B(1)), Hex(P.Build), 'bytes');
  if P.Has('ICMPv6') then
    P.SetAuto('ICMPv6.cksum')
  else
    P.SetAuto('UDP.chksum');
  P.SetAuto('IPv6.plen');
  Same(Hex(B(1)), Hex(P.Build), 'computed');
  P.Free;
end;

procedure DoText;
var
  P: TPacket;
begin
  P := TPacket.FromBytes(B(1));
  if F[0] = 'sprintf' then
    Same(B(3), P.SPrintF(B(2)), B(2))
  else
    Same(B(2), Packets.HexDump(B(1)), '');
  P.Free;
end;

procedure DoSession;
var
  P: TPacket;
begin
  P := TPacket.FromBytes(B(2), StrToInt(F[1]));
  Same(B(3), P.Session, '');
  P.Free;
end;

procedure DoPcap;
var
  S, Copied: TStringStream;
  R: TPcapReader;
  W: TPcapWriter;
  L: TPacketList;
  P: TPacket;
  I: Integer;
begin
  S := TStringStream.Create(B(1));
  R := TPcapReader.Create(S);
  L := TPacketList.Create;
  repeat
    P := R.NextPacket;
    if P <> nil then
      L.Add(P);
  until P = nil;
  Same(F[2], IntToStr(L.Count), 'count');
  for I := 0 to L.Count - 1 do
    Same(IntToStr(1700000000 + I) + '.25', FloatToStr(L[I].Time), 'time');
  if Captured = nil then
  begin
    Captured := L;
    { the file written again is the same }
    Copied := TStringStream.Create('');
    W := TPcapWriter.Create(Copied);
    for I := 0 to L.Count - 1 do
      W.WritePacket(L[I]);
    W.Free;
    TestKit.Check(Copied.DataString = B(1), Row + ' written');
    Copied.Free;
  end
  else
  begin
    for I := 0 to L.Count - 1 do
      Same(Captured[I].Summary, L[I].Summary, 'packet');
    L.Free;
  end;
  R.Free;
  S.Free;
end;

procedure DoFilter;
var
  Filter: TPacketFilter;
  Got: string;
  I: Integer;
begin
  Filter := TPacketFilter.Create(B(1));
  Got := '';
  for I := 0 to Captured.Count - 1 do
    if Filter.Matches(Captured[I]) then
      Got := Got + ' ' + IntToStr(I);
  Same(B(2), Trim(Got), B(1));
  Filter.Free;
end;

procedure DoBadFilter;
var
  Got: string;
begin
  Got := 'accepted';
  try
    TPacketFilter.Create(B(1)).Free;
  except
    on E: EPacketFilter do
      Got := 'refused';
  end;
  Same('refused', Got, B(1));
end;

procedure RunGoldens;
var
  I: Integer;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    Row := Format('%d %s', [I, F[0]]);
    case F[0] of
      'packet': DoPacket;
      'icmp6': DoIcmp6;
      'session': DoSession;
      'sprintf', 'hexdump': DoText;
      'pcap': DoPcap;
      'filter': DoFilter;
      'badfilter': DoBadFilter;
    else
      TestKit.Check(False, 'unknown golden ' + F[0]);
    end;
  end;
end;

{ the first packet of the goldens with this summary }
function GoldenWire(const Summary: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    if (F[0] = 'packet') and (B(3) = Summary) then
      Exit(Hex(B(2)));
  end;
end;

{ ---- Making packets ---- }

procedure CheckMade(P: TPacket; const Summary: string);
begin
  TestKit.CheckStr(GoldenWire(Summary), Hex(P.Build), 'made: ' + Summary);
  P.Free;
end;

procedure TestMaking;
const
  A = '00:11:22:33:44:55';
  C = '00:11:22:33:44:66';
var
  P, Q: TPacket;
  M: TDnsMessage;
begin
  CheckMade(TPacket.Create.Ether(BROADCAST_MAC, A).Arp('10.0.0.2',
    '10.0.0.1', A), 'Ether / ARP who has 10.0.0.2 says 10.0.0.1');
  P := TPacket.Create.Ether(C, A).Vlan(5, 3).IP('10.0.0.2',
    '10.0.0.1').Tcp(80, 40000, 'PA').TcpOption(2, #5#$B4).TcpOption(1)
    .TcpOption(3, #7).TcpOption(4).TcpOption(8, #0#0#0#1#0#0#0#2)
    .TcpOption(77, 'ab').TcpOption(5, #0#0#0#5#0#0#0#9)
    .Raw('GET / HTTP/1.0'#13#10#13#10);
  P['IP.flags'] := 'DF';
  P['IP.tos'] := '0x10';
  P.Num['TCP.seq'] := 1;
  P.Num['TCP.ack'] := 4294967295;
  CheckMade(P, 'Ether / Dot1Q / IP / TCP 10.0.0.1:40000 > 10.0.0.2:http PA' +
    ' / Raw');
  CheckMade(TPacket.Create.IP('10.0.0.2', '10.0.0.1').Icmp(0, 0, 5, 2),
    'IP / ICMP 10.0.0.1 > 10.0.0.2 echo-reply 0');
  P := TPacket.Create.Ether(C, A).IP('10.0.0.2', '10.0.0.1').Udp(53, 50000)
    .DnsQuery('www.a.org', 'AAAA');
  P.Message.Id := 7;
  CheckMade(P, 'Ether / IP / UDP / DNS Qry b''www.a.org.''');
  M := TDnsMessage.Create;
  M.Id := 8;
  M.Flags := DNS_QR;
  M.SetRCode(RCODE_NXDOMAIN);
  M.AddQuestion('no.a.org', DNS_A);
  { scapy sets RD in a new message }
  M.Flags := M.Flags or DNS_RD;
  CheckMade(TPacket.Create.IP('10.0.0.2', '10.0.0.1').Udp(4444, 53)
    .DnsMessage(M), 'IP / UDP / DNS Ans name-error');
  P := TPacket.Create.Ether(C, A).IP('255.255.255.255', '0.0.0.0').Udp(67,
    68).Bootp(A, 77).DhcpOption(53, #1).DhcpOption(61, #1'abc').DhcpOption(
    12, 'pc').DhcpOption(50, #10#0#0#9).DhcpOption(51, #0#0#14#16)
    .DhcpOption(55, #1#3#6);
  P['BOOTP.flags'] := 'B';
  TestKit.CheckStr('discover', P.DhcpText(53), 'type of DHCP');
  TestKit.CheckStr('10.0.0.9', P.DhcpText(50), 'address in DHCP');
  TestKit.CheckStr('pc', P.DhcpText(12), 'name in DHCP');
  TestKit.CheckStr('', P.DhcpText(1), 'option that is not there');
  CheckMade(P, 'Ether / IP / UDP / BOOTP / DHCP Discover');

  P := TPacket.Create.IP('127.0.0.1').Udp(9, 1000);
  P.Build;
  TestKit.CheckStr('127.0.0.1', P['IP.src'], 'own address');
  TestKit.CheckStr('discard', P['UDP.dport'], 'name of a port');
  TestKit.CheckInt(9, P.Num['UDP.dport'], 'its number');
  P['UDP.dport'] := 'domain';
  TestKit.CheckInt(53, P.Num['UDP.dport'], 'set by name');
  P['IP.dst'] := '10.9.8.7';
  TestKit.CheckStr('10.9.8.7', P['IP.dst'], 'set address');
  TestKit.CheckInt64($0A090807, P.Num['IP.dst'], 'address as number');
  P.Free;

  { answers }
  P := TPacket.Create.IP('10.0.0.2', '10.0.0.1').Icmp(8, 0, 5, 2);
  Q := TPacket.Create.IP('10.0.0.1', '10.0.0.2').Icmp(0, 0, 5, 2);
  TestKit.Check(Q.Answers(P) and not P.Answers(Q), 'echo');
  Q.Num['ICMP.seq'] := 3;
  TestKit.Check(not Q.Answers(P), 'echo of another');
  Q.Free;
  Q := TPacket.FromBytes(#$45#0#0#56#0#1#0#0#64#1#0#0#9#9#9#9#10#0#0#1 +
    #11#0#0#0#0#0#0#0 + P.Build, LINK_RAW);
  TestKit.Check(Q.Answers(P), 'error about it');
  TestKit.CheckStr('10.0.0.2', Q['IPerror.dst'], 'inner address');
  TestKit.CheckStr('9.9.9.9', Q['IP.src'], 'outer address');
  P.Num['IP.id'] := 9;
  TestKit.Check(not Q.Answers(P), 'error about another');
  Q.Free;
  P.Free;
  P := TPacket.Create.IP('10.0.0.2', '10.0.0.1').Tcp(80, 1000, 'S');
  Q := TPacket.Create.IP('10.0.0.1', '10.0.0.2').Tcp(1000, 80, 'SA');
  TestKit.Check(Q.Answers(P), 'SYN and ACK');
  Q['TCP.flags'] := 'RA';
  TestKit.Check(Q.Answers(P), 'RST');
  Q['TCP.flags'] := 'S';
  TestKit.Check(not Q.Answers(P), 'another SYN');
  Q.Free;
  P.Free;
end;

function ErrorOf(Number: Integer): string;
var
  P: TPacket;
begin
  Result := '';
  P := TPacket.Create;
  try
    try
      case Number of
        0: P.IP('10.0.0.1').Num['IP.none'];
        1: P.IP('10.0.0.1').Num['TCP.sport'];
        2: P.IP('10.0.0.1').Num['IP.ttl'] := 256;
        3: P.Tcp(1, 2, 'SX');
        4: P.Ether('00:11');
        5: P.IP('10.0.0.1')['IP.proto'] := 'none';
        6: P.IP('10.0.0.1').SetAuto('IP.ttl');
        7: P.IP('10.0.0.1').TcpOption(1);
        8: P.SPrintF('%IP.src');
        9: P.IP('10.0.0.1').Icmp(3).Num['ICMP.id'];
      end;
    except
      on E: EPacketError do
        Result := E.Message;
    end;
  finally
    P.Free;
  end;
end;

procedure TestErrors;
var
  S: TStringStream;
  R: TPcapReader;
  Rec: TPcapRecord;
  Got, Data, Wire: string;
  I, J: Integer;
  P: TPacket;
begin
  TestKit.CheckStr('the packet has no field IP.none', ErrorOf(0), 'field');
  TestKit.CheckStr('the packet has no field TCP.sport', ErrorOf(1),
    'layer');
  TestKit.CheckStr('256 does not fit into the field ttl', ErrorOf(2),
    'large number');
  TestKit.CheckStr('unknown TCP flag ''X''', ErrorOf(3), 'flag');
  TestKit.CheckStr('not a hardware address: ''00:11''', ErrorOf(4), 'MAC');
  TestKit.CheckStr('proto cannot be ''none''', ErrorOf(5), 'name');
  TestKit.CheckStr('IP.ttl is never automatic', ErrorOf(6), 'SetAuto');
  TestKit.CheckStr('the packet has no layer TCP', ErrorOf(7), 'option');
  TestKit.CheckStr('Bad format string [%IP.src]', ErrorOf(8), 'SPrintF');
  TestKit.CheckStr('the packet has no field ICMP.id', ErrorOf(9),
    'field of another type');

  { capture files with something wrong }
  for Data in TStringArray.Create('', 'abcd', #$D4#$C3#$B2#$A1#2,
    #$D4#$C3#$B2#$A1#2#0#4#0#0#0#0#0#0#0#0#0#0#0#1#0#1#0#0#0#1#0#0,
    #$D4#$C3#$B2#$A1#2#0#4#0#0#0#0#0#0#0#0#0#0#0#1#0#1#0#0#0 +
    #1#0#0#0#0#0#0#0#5#0#0#0#5#0#0#0'abc',
    #$D4#$C3#$B2#$A1#2#0#4#0#0#0#0#0#0#0#0#0#0#0#1#0#1#0#0#0 +
    #1#0#0#0#0#0#0#0#255#255#255#255#5#0#0#0'abc',
    #$0A#$0D#$0D#$0A#28#0#0#0#$4D#$3C#$2B#$1A#0#0#0#0) do
  begin
    S := TStringStream.Create(Data);
    Got := '';
    R := nil;
    try
      R := TPcapReader.Create(S);
      while R.Next(Rec) do;
    except
      on E: EPcapError do
        Got := E.Message;
    end;
    R.Free;
    TestKit.Check(Got <> '', 'bad file: ' + Got);
    S.Free;
  end;

  { packets that are cut anywhere, or have a wrong byte anywhere, must not
    do harm }
  for I := 0 to Captured.Count - 1 do
  begin
    Wire := Captured[I].Build;
    for J := 0 to Length(Wire) - 1 do
    begin
      P := TPacket.FromBytes(Copy(Wire, 1, J));
      if P.Build <> Copy(Wire, 1, J) then
        TestKit.Check(False, Format('packet %d cut after %d', [I, J]));
      P.Summary;
      P.ShowText;
      P.Free;
      Data := Wire;
      Data[J + 1] := Chr(Ord(Data[J + 1]) xor $FF);
      P := TPacket.FromBytes(Data);
      P.Summary;
      P.ShowText;
      P.Session;
      P.Free;
    end;
  end;
  TestKit.Check(True, 'damaged packets');
end;

procedure TestFiles;
var
  Name: string;
  L: TPacketList;
  Few: TPacketArray;
begin
  Name := IncludeTrailingPathDelimiter(GetTempDir) + 'packets_test_' +
    IntToStr(GetProcessID) + '.pcap';
  Few := Captured.Select('arp');
  TestKit.CheckInt(3, Length(Few), 'Select');
  Pcap.WritePcap(Name, Few);
  Pcap.WritePcap(Name, Few, True);
  L := Pcap.ReadPcap(Name);
  TestKit.CheckInt(6, L.Count, 'written and appended');
  TestKit.CheckStr('0000 ' + Few[0].Summary, Copy(L.Summary(True), 1,
    Length(Few[0].Summary) + 5), 'Summary');
  TestKit.CheckInt(2, Length(L.Sessions), 'Sessions');
  L.Free;
  L := Pcap.ReadPcap(Name, 2);
  TestKit.CheckInt(2, L.Count, 'the first two');
  L.Free;
  SysUtils.DeleteFile(Name);
end;

{ ---- The network ---- }

procedure TestArpWatch;
var
  W: TArpWatch;
  P: TPacket;

  function Said(const Address, Mac, Sender: string; Op: Word): string;
  begin
    P := TPacket.Create.Ether(BROADCAST_MAC, Sender).Arp('10.0.0.1',
      Address, Mac, ZERO_MAC, Op);
    Result := W.Check(P);
    P.Free;
  end;

const
  M1 = '00:11:22:33:44:01';
  M2 = '00:11:22:33:44:02';
begin
  W := TArpWatch.Create;
  W.Add('10.0.0.254', 'AA:11:22:33:44:01');
  TestKit.CheckStr('', Said('10.0.0.5', M1, M1, 2), 'something new');
  TestKit.CheckStr(M1, W.MacOf('10.0.0.5'), 'learnt');
  TestKit.CheckStr('', Said('10.0.0.5', M1, M1, 1), 'the same again');
  TestKit.CheckStr('', Said('0.0.0.0', M2, M2, 1), 'a probe');
  TestKit.CheckStr('10.0.0.5 had ' + M1 + ' and now claims ' + M2,
    Said('10.0.0.5', M2, M2, 2), 'another address');
  TestKit.CheckStr('10.0.0.254 had aa:11:22:33:44:01 and now claims ' + M2,
    Said('10.0.0.254', M2, M2, 2), 'the gateway');
  TestKit.CheckStr(M2 + ' says that 10.0.0.5 has ' + M1,
    Said('10.0.0.5', M1, M2, 2), 'someone speaks for another');
  P := TPacket.Create.IP('10.0.0.1', '10.0.0.2').Udp;
  TestKit.CheckStr('', W.Check(P), 'not ARP');
  P.Free;
  W.Free;
end;

type
  TCounter = class
    Seen: Integer;
    function Take(Packet: TPacket): Boolean;
  end;

function TCounter.Take(Packet: TPacket): Boolean;
begin
  Inc(Seen);
  Result := Seen < 2;
end;

{ sends to itself while the test captures }
function Talk(Data: Pointer): PtrInt;
var
  S: TPySocket;
  I: Integer;
begin
  Result := 0;
  S := TPySocket.Create(AF_INET, SOCK_DGRAM);
  for I := 1 to 40 do
  begin
    S.SendToStr('hello', SocketX.InetAddr('127.0.0.1', 40404));
    Sleep(10);
  end;
  S.Free;
end;

procedure TestNetwork;
var
  C: TCapture;
  P, Reply: TPacket;
  L: TPacketList;
  Counter: TCounter;
  Hops: THopArray;
  Id, Worker: TThreadID;
  Server: TPySocket;
  Port: Integer;
  Allowed: Boolean;
begin
  Allowed := False;
  C := nil;
  {$IFDEF LINUX}
  try
    C := TCapture.Create('lo');
    Allowed := True;
  except
    on E: EPyPermissionError do;
    on E: ECaptureError do;
  end;
  C.Free;
  {$ENDIF}
  if not Allowed then
  begin
    WriteLn('no right to capture: the tests of the network are left out');
    Exit;
  end;
  TestKit.Check(Length(Capture.ListDevices) > 0, 'devices');
  Worker := BeginThread(@Talk, nil, Id);
  L := Capture.Sniff('lo', 'udp dst port 40404', 3, 5);
  TestKit.CheckInt(3, L.Count, 'Sniff');
  if L.Count > 0 then
  begin
    TestKit.CheckStr('hello', L[0].Payload, 'what was sent');
    TestKit.CheckStr('127.0.0.1', L[0]['IP.dst'], 'where to');
    TestKit.Check(Abs(L[0].Time - L[2].Time) < 5, 'when');
  end;
  L.Free;
  Counter := TCounter.Create;
  Capture.SniffEach(@Counter.Take, '', 'port 40404', 5);
  TestKit.CheckInt(2, Counter.Seen, 'SniffEach on any device');
  Counter.Free;
  WaitForThreadTerminate(Worker, 0);
  L := Capture.Sniff('lo', 'udp port 1', 0, 0.05);
  TestKit.CheckInt(0, L.Count, 'nothing in time');
  L.Free;

  TestKit.Check(Capture.Ping('127.0.0.1') >= 0, 'Ping');
  Hops := Capture.TraceRoute('127.0.0.1');
  TestKit.CheckInt(1, Length(Hops), 'TraceRoute');
  TestKit.Check(Hops[0].Reached and (Hops[0].Address = '127.0.0.1'),
    'its target');

  Server := TPySocket.Create(AF_INET, SOCK_STREAM);
  Server.Bind(SocketX.InetAddr('127.0.0.1', 0));
  Port := Server.GetSockName.Port;
  Server.Listen(5);
  P := TPacket.Create.IP('127.0.0.1').Tcp(Port, 40405, 'S');
  Reply := Capture.SendReceive(P, 2);
  TestKit.Check((Reply <> nil) and (Reply['TCP.flags'] = 'SA'),
    'a port that is open');
  Reply.Free;
  Server.Close;
  Reply := Capture.SendReceive(P, 2);
  TestKit.Check((Reply <> nil) and (Reply['TCP.flags'] = 'RA'),
    'and closed');
  Reply.Free;
  P.Free;
  Server.Free;
end;

begin
  RunGoldens;
  TestMaking;
  TestErrors;
  TestFiles;
  TestArpWatch;
  TestNetwork;
  Captured.Free;
  Halt(TestKit.TestFinish);
end.
