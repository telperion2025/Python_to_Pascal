program test_Dns;

{ Console test runner for Dns. Names, records and messages are compared with
  dnspython 2.9.2 (src/dns_goldens.py). The queries go to name servers of
  this program on the loopback.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Dns;

{$I dns_goldens.inc}

var
  F: TStringArray;
  Row: string;
  UdpSocket, TcpSocket, SilentSocket: TPySocket;
  Port: Integer;
  { how often the servers were asked }
  UdpCount: LongInt = 0;
  TcpCount: LongInt = 0;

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

procedure DoName;
var
  Got: string;
begin
  try
    Got := Dns.AbsoluteName(B(1));
  except
    on E: EDnsFormError do
      Got := 'error';
  end;
  Same(B(2), Got, B(1));
end;

procedure DoRecord;
var
  R: TDnsRecord;
begin
  R := Dns.MakeRecord('x.', 1, Dns.TypeFromText(B(1)), B(2));
  Same(Hex(B(3)), Hex(R.Data), B(1) + ' data');
  Same(B(4), Dns.RecordText(R), B(1) + ' text');
end;

procedure DoMessage;
var
  M: TDnsMessage;
begin
  M := TDnsMessage.FromWire(B(1));
  Same(B(2), M.ToText, 'text');
  Same(Hex(B(1)), Hex(M.ToWire), 'wire');
  M.Free;
end;

procedure DoWire;
var
  M: TDnsMessage;
  Got: string;
begin
  try
    M := TDnsMessage.FromWire(B(1));
    Got := M.ToText;
    M.Free;
  except
    on E: EDnsFormError do
      Got := 'error';
  end;
  Same(B(2), Got, 'message');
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
      'name': DoName;
      'sub': Same(B(3), IntToStr(Ord(Dns.IsSubdomain(B(1), B(2)))), B(1));
      'reverse':
        begin
          Same(B(2), Dns.ReverseName(B(1)), 'name');
          Same(B(3), Dns.ReverseToAddress(B(2)), 'address');
        end;
      'record': DoRecord;
      'message': DoMessage;
      'wire': DoWire;
    else
      TestKit.Check(False, 'unknown golden ' + F[0]);
    end;
  end;
end;

{ ---- Name servers ---- }

procedure Add(var Records: TDnsRecords; const Name, Kind, Text: string;
  Ttl: LongWord = 300);
begin
  SetLength(Records, Length(Records) + 1);
  Records[High(Records)] := Dns.MakeRecord(Name, Ttl,
    Dns.TypeFromText(Kind), Text);
end;

function Reply(const Wire: string; Tcp: Boolean): TDnsMessage;
var
  Q: TDnsMessage;
  I: Integer;
begin
  Q := TDnsMessage.FromWire(Wire);
  Result := TDnsMessage.ResponseTo(Q);
  case LowerCase(Q.Questions[0].Name) + Dns.TypeText(Q.Questions[0].Kind) of
    'www.test.A':
      begin
        Add(Result.Answer, 'www.test', 'CNAME', 'web.test.', 20);
        Add(Result.Answer, 'WEB.test', 'CNAME', 'host.test.', 10);
        Add(Result.Answer, 'host.test', 'A', '192.0.2.1');
        Add(Result.Answer, 'host.test', 'A', '192.0.2.2');
      end;
    'loop.test.A':
      begin
        Add(Result.Answer, 'loop.test', 'CNAME', 'b.test.');
        Add(Result.Answer, 'b.test', 'CNAME', 'loop.test.');
      end;
    'www.test.CNAME': Add(Result.Answer, 'www.test', 'CNAME', 'web.test.');
    'test.MX': Add(Result.Answer, 'test', 'MX', '10 mail.test.');
    '1.2.0.192.in-addr.arpa.PTR':
      Add(Result.Answer, '1.2.0.192.in-addr.arpa', 'PTR', 'host.test.');
    'big.test.TXT':
      if Tcp then
        for I := 1 to 20 do
          Add(Result.Answer, 'big.test', 'TXT', '"' + StringOfChar('x', 200) +
            '"')
      else
        Result.Flags := Result.Flags or DNS_TC;
    'refused.test.A': Result.SetRCode(RCODE_REFUSED);
    'empty.test.A': ;
  else
    Result.SetRCode(RCODE_NXDOMAIN);
  end;
  Q.Free;
end;

function UdpServer(Data: Pointer): PtrInt;
var
  From: TSockAddress;
  Wire: string;
  M: TDnsMessage;
begin
  Result := 0;
  repeat
    Wire := UdpSocket.RecvFromStr(2000, From);
    if Wire = 'stop' then
      Exit;
    InterlockedIncrement(UdpCount);
    M := Reply(Wire, False);
    { first an answer to someone else's question, and noise }
    M.Id := M.Id xor 1;
    UdpSocket.SendToStr(M.ToWire, From);
    UdpSocket.SendToStr('noise', From);
    M.Id := M.Id xor 1;
    UdpSocket.SendToStr(M.ToWire, From);
    M.Free;
  until False;
end;

procedure SendZone(C: TPySocket; Q: TDnsMessage);
var
  Part: Integer;
  M: TDnsMessage;
  Wire: string;
begin
  for Part := 1 to 3 do
  begin
    M := TDnsMessage.ResponseTo(Q);
    if Q.Questions[0].Name <> 'zone.test.' then
      M.SetRCode(RCODE_REFUSED)
    else
      case Part of
        1:
          begin
            Add(M.Answer, 'zone.test', 'SOA', 'ns.test. a.test. 1 2 3 4 5');
            Add(M.Answer, 'zone.test', 'NS', 'ns.test.');
          end;
        2: Add(M.Answer, 'a.zone.test', 'A', '192.0.2.7');
        3: Add(M.Answer, 'zone.test', 'SOA', 'ns.test. a.test. 1 2 3 4 5');
      end;
    Wire := M.ToWire;
    C.SendAllStr(Chr(Length(Wire) shr 8) + Chr(Length(Wire) and 255) + Wire);
    M.Free;
    if Q.Questions[0].Name <> 'zone.test.' then
      Break;
  end;
end;

function TcpServer(Data: Pointer): PtrInt;
var
  C: TPySocket;
  From: TSockAddress;
  Wire: string;
  M, Q: TDnsMessage;
  Stop: Boolean;
begin
  Result := 0;
  repeat
    C := TcpSocket.Accept(From);
    Wire := '';
    while (Length(Wire) < 2) or (Length(Wire) < 2 + Ord(Wire[1]) * 256 +
      Ord(Wire[2])) do
      Wire := Wire + C.RecvStr(2000);
    Delete(Wire, 1, 2);
    Stop := Wire = 'stop';
    if not Stop then
    begin
      InterlockedIncrement(TcpCount);
      Q := TDnsMessage.FromWire(Wire);
      if Q.Questions[0].Kind = DNS_AXFR then
        SendZone(C, Q)
      else
      begin
        M := Reply(Wire, True);
        Wire := M.ToWire;
        C.SendAllStr(Chr(Length(Wire) shr 8) + Chr(Length(Wire) and 255) +
          Wire);
        M.Free;
      end;
      Q.Free;
    end;
    C.Free;
  until Stop;
end;

function ResolveError(R: TDnsResolver; const Name, Kind: string): string;
begin
  Result := '';
  try
    R.Resolve(Name, Kind);
  except
    on E: EDnsError do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

procedure TestQueries;
var
  Threads: array[0..1] of TThreadID;
  Ids: TThreadID;
  R: TDnsResolver;
  A: TDnsAnswer;
  Zone: TDnsRecords;
  S: TPySocket;
  Got: string;
  I: Integer;
begin
  { the same port over UDP and TCP; another try if it is taken. The ports are
    from all over the place: Windows keeps whole ranges of ports for itself,
    others for TCP than for UDP, and the ports that it gives one after the
    other can all lie in one of them. }
  Randomize;
  for I := 1 to 200 do
  begin
    Port := 10000 + Random(50000);
    TcpSocket := TPySocket.Create(AF_INET, SOCK_STREAM);
    UdpSocket := TPySocket.Create(AF_INET, SOCK_DGRAM);
    try
      TcpSocket.Bind(SocketX.InetAddr('127.0.0.1', Port));
      UdpSocket.Bind(SocketX.InetAddr('127.0.0.1', Port));
      Break;
    except
      on E: EPyOSError do
      begin
        FreeAndNil(UdpSocket);
        FreeAndNil(TcpSocket);
      end;
    end;
  end;
  if TcpSocket = nil then
    raise Exception.Create('no port is free over both UDP and TCP');
  TcpSocket.Listen(5);
  Threads[0] := BeginThread(@UdpServer, nil, Ids);
  Threads[1] := BeginThread(@TcpServer, nil, Ids);

  R := TDnsResolver.Create(False);
  R.NameServers := TStringArray.Create('127.0.0.1');
  R.Port := Port;
  A := R.Resolve('www.test');
  TestKit.CheckStr('192.0.2.1 192.0.2.2', string.Join(' ', A.Texts), 'A');
  TestKit.CheckStr('host.test.', A.CanonicalName, 'canonical name');
  TestKit.CheckStr('www.test.', A.Name, 'name');
  TestKit.CheckInt(10, A.Ttl, 'smallest TTL');
  TestKit.CheckStr('127.0.0.1', A.NameServer, 'server');
  TestKit.CheckStr('host.test.', R.CanonicalName('www.test'),
    'CanonicalName');
  A := R.Resolve('test', 'mx');
  TestKit.CheckStr('10 mail.test.', A.Texts[0], 'MX');
  TestKit.CheckStr('10|mail.test.', string.Join('|',
    Dns.RecordFields(A.Records[0])), 'its fields');
  A := R.Resolve('www.test', 'CNAME');
  TestKit.CheckStr('web.test.', A.Texts[0], 'CNAME itself');
  TestKit.CheckStr('host.test.', R.ResolveAddress('192.0.2.1')[0],
    'address');
  TestKit.CheckInt(0, TcpCount, 'no TCP so far');
  A := R.Resolve('big.test', 'TXT');
  TestKit.CheckInt(20, A.Count, 'a long answer');
  TestKit.CheckInt(1, TcpCount, 'came over TCP');
  A := R.Resolve('www.test', 'A', True);
  TestKit.CheckInt(2, A.Count, 'TCP on request');

  TestKit.CheckStr('EDnsNXDomain: The DNS query name does not exist: ' +
    'none.test.', ResolveError(R, 'none.test', 'A'), 'no such name');
  TestKit.CheckStr('EDnsNoAnswer: The DNS response does not contain an' +
    ' answer to the question: empty.test. IN A', ResolveError(R,
    'empty.test', 'A'), 'no answer');
  TestKit.CheckStr('EDnsNoNameservers: All nameservers failed to answer' +
    ' the query refused.test. IN A: Server 127.0.0.1 port ' +
    IntToStr(Port) + ' answered REFUSED', ResolveError(R, 'refused.test',
    'A'), 'refused');
  TestKit.CheckStr('EDnsError: The DNS CNAME chain is too long.',
    ResolveError(R, 'loop.test', 'A'), 'names in a circle');
  TestKit.CheckStr('EDnsError: DNS resource record type is unknown: ''Q''',
    ResolveError(R, 'www.test', 'Q'), 'unknown type');
  R.Payload := 1232;
  A := R.Resolve('www.test');
  TestKit.CheckInt(2, A.Count, 'with EDNS');

  { a server that says nothing, then one that answers }
  SilentSocket := TPySocket.Create(AF_INET, SOCK_DGRAM);
  SilentSocket.Bind(SocketX.InetAddr('127.0.0.1', 0));
  R.Port := SilentSocket.GetSockName.Port;
  R.Timeout := 0.05;
  R.Lifetime := 0.3;
  Got := ResolveError(R, 'www.test', 'A');
  TestKit.Check(Pos('EDnsTimeout: The resolution lifetime expired after 0.',
    Got) = 1, 'timeout: ' + Got);
  R.Free;

  Zone := Dns.Transfer('127.0.0.1', 'zone.test', 10, Port);
  TestKit.CheckInt(3, Length(Zone), 'records of a zone');
  TestKit.CheckStr('a.zone.test. 300 IN A 192.0.2.7',
    Dns.RecordLine(Zone[2]), 'the last one');
  Got := '';
  try
    Dns.Transfer('127.0.0.1', 'other.test', 10, Port);
  except
    on E: EDnsTransfer do
      Got := E.Message;
  end;
  TestKit.CheckStr('Zone transfer error: REFUSED', Got, 'refused transfer');

  S := TPySocket.Create(AF_INET, SOCK_DGRAM);
  S.SendToStr('stop', SocketX.InetAddr('127.0.0.1', Port));
  S.Free;
  S := SocketX.CreateConnection('127.0.0.1', Port);
  S.SendAllStr(#0#4'stop');
  WaitForThreadTerminate(Threads[0], 0);
  WaitForThreadTerminate(Threads[1], 0);
  S.Free;
  UdpSocket.Free;
  TcpSocket.Free;
  SilentSocket.Free;
end;

procedure TestErrors;
var
  Got, Text: string;
  I: Integer;
begin
  I := 0;
  for Text in TStringArray.Create('10', '10 a. b.', 'x a.', '70000 a.',
    '-1 a.', '\# 2 01', '\# 1 0g') do
  begin
    Got := '';
    try
      Dns.MakeRecord('a', 1, DNS_MX, Text);
    except
      on E: EDnsFormError do
        Got := 'error';
    end;
    TestKit.CheckStr('error', Got, Format('bad MX %d: %s', [I, Text]));
    Inc(I);
  end;
  Got := '';
  try
    Dns.ReverseToAddress('www.test.');
  except
    on E: EDnsFormError do
      Got := E.Message;
  end;
  TestKit.CheckStr('unknown reverse-map address family: ''www.test.''', Got,
    'not a reverse name');
  { may be empty, must not fail }
  TestKit.Check(Length(Dns.SystemNameServers) >= 0, 'SystemNameServers');
  TestKit.CheckStr('TYPE4711', Dns.TypeText(4711), 'TYPE4711');
  TestKit.CheckInt(4711, Dns.TypeFromText('type4711'), 'and back');
end;

begin
  RunGoldens;
  TestErrors;
  TestQueries;
  Halt(TestKit.TestFinish);
end.
