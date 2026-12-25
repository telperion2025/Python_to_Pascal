program test_Nmap;

{ Console test runner for Nmap. Results of nmap are read and compared with
  what python-nmap makes of them (src/nmap_goldens.py). nmap itself runs only
  if it is installed; the check of ports without it always runs.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Nmap;

{$I nmap_goldens.inc}

var
  F: TStringArray;

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  for J := 1 to Length(F[I]) div 2 do
    Result := Result + Chr(StrToInt('$' + System.Copy(F[I], 2 * J, 2)));
end;

{ as json.dumps writes it, without the quotes }
function Escaped(const S: string): string;
begin
  Result := S.Replace('\', '\\').Replace('"', '\"').Replace(#10, '\n');
end;

{ ---- What stands at a place of python-nmap's dictionary ---- }

function LookPort(const Port: TNmapPort; const Path: TStringArray): string;
begin
  case Path[4] of
    'state': Result := Port.State;
    'reason': Result := Port.Reason;
    'name': Result := Port.Name;
    'product': Result := Port.Product;
    'version': Result := Port.Version;
    'extrainfo': Result := Port.ExtraInfo;
    'conf':
      if Port.Confidence >= 0 then
        Result := IntToStr(Port.Confidence)
      else
        Result := '';
    'cpe':
      if Port.Cpes = nil then
        Result := ''
      else
        Result := Port.Cpes[High(Port.Cpes)];
    'script': Result := Port.Script(Path[5]);
  else
    Result := '?';
  end;
end;

function LookOs(const Match: TNmapOsMatch; const Path: TStringArray): string;
var
  C: Integer;
begin
  case Path[4] of
    'name': Exit(Match.Name);
    'accuracy': Exit(IntToStr(Match.Accuracy));
  end;
  C := StrToInt(Path[5]);
  case Path[6] of
    'type': Result := Match.Classes[C].Kind;
    'vendor': Result := Match.Classes[C].Vendor;
    'osfamily': Result := Match.Classes[C].Family;
    'osgen': Result := Match.Classes[C].Generation;
    'accuracy': Result := IntToStr(Match.Classes[C].Accuracy);
    'cpe': Result := Match.Classes[C].Cpes[StrToInt(Path[7])];
  else
    Result := '?';
  end;
end;

function LookHost(const Host: TNmapHost; const Path: TStringArray): string;
var
  I: Integer;
begin
  Result := '?';
  case Path[2] of
    'hostnames':
      begin
        { python-nmap has an empty name for a host that has none }
        if Host.Hostnames = nil then
          Exit('');
        I := StrToInt(Path[3]);
        if Path[4] = 'name' then
          Result := Host.Hostnames[I].Name
        else
          Result := Host.Hostnames[I].Kind;
      end;
    'addresses':
      for I := 0 to High(Host.Addresses) do
        if Host.Addresses[I].Kind = Path[3] then
          Result := Host.Addresses[I].Address;
    'vendor':
      for I := 0 to High(Host.Addresses) do
        if Host.Addresses[I].Address = Path[3] then
          Result := Host.Addresses[I].Vendor;
    'status':
      if Path[3] = 'state' then
        Result := Host.State
      else
        Result := Host.Reason;
    'uptime':
      if Path[3] = 'seconds' then
        Result := IntToStr(Host.UpTime)
      else
        Result := Host.LastBoot;
    'hostscript':
      if Path[4] = 'id' then
        Result := Host.Scripts[StrToInt(Path[3])].Id
      else
        Result := Host.Scripts[StrToInt(Path[3])].Output;
    'osmatch': Result := LookOs(Host.OsMatches[StrToInt(Path[3])], Path);
  else
    I := Host.IndexOf(StrToInt(Path[3]), Path[2]);
    if I >= 0 then
      Result := LookPort(Host.Ports[I], Path);
  end;
end;

function LookScan(Scan: TNmapScan; const Path: TStringArray): string;
var
  I: Integer;
begin
  Result := '?';
  if Path[0] = 'scan' then
    Exit(LookHost(Scan.Host(Path[1]), Path));
  case Path[1] of
    'command_line': Result := Scan.CommandLine;
    'scaninfo':
      for I := 0 to High(Scan.Info) do
        if Scan.Info[I].Protocol = Path[2] then
          if Path[3] = 'method' then
            Result := Scan.Info[I].Method
          else
            Result := Scan.Info[I].Services;
    'scanstats':
      case Path[2] of
        'timestr': Result := Scan.TimeText;
        'elapsed': Result := Scan.Elapsed;
        'uphosts': Result := IntToStr(Scan.HostsUp);
        'downhosts': Result := IntToStr(Scan.HostsDown);
        'totalhosts': Result := IntToStr(Scan.HostsTotal);
      end;
  end;
end;

procedure RunGoldens;
var
  I: Integer;
  Scan: TNmapScan;
  Line, Path, Value: string;
  P: SizeInt;
begin
  for I := 0 to High(GOLDENS) do
  begin
    F := GOLDENS[I].Split([' ']);
    Scan := Nmap.ParseXml(B(0));
    for Line in B(1).Split([#10]) do
    begin
      P := Pos('=', Line);
      Path := System.Copy(Line, 2, P - 2);
      Value := System.Copy(Line, P + 1, MaxInt);
      { the ports that nmap looked at the system through, and the line in
        its data file, are not kept }
      if (Pos('/portused/', Line) = 0) and not Path.EndsWith('/line') then
        TestKit.CheckStr(Value, Escaped(LookScan(Scan, Path.Split(['/']))),
          Format('scan %d: %s', [I, Path]));
    end;
    { python-nmap leaves an empty line at the end }
    TestKit.CheckStr(B(2).TrimRight([#10]), Scan.Csv.Replace(#13#10, #10)
      .TrimRight([#10]), Format('scan %d: Csv', [I]));
    TestKit.CheckStr(B(3), string.Join(' ', Scan.AllHosts),
      Format('scan %d: AllHosts', [I]));
    Scan.Free;
  end;
end;

function ParseError(const Text: string): string;
begin
  Result := '';
  try
    Nmap.ParseXml(Text).Free;
  except
    on E: ENmapError do
      Result := E.Message;
  end;
end;

function IntsText(const A: TIntArray): string;
var
  N: Integer;
begin
  Result := '';
  for N in A do
    Result := Result + IntToStr(N) + ' ';
end;

procedure TestHost;
var
  Scan: TNmapScan;
  Host: TNmapHost;
  Got: string;
begin
  F := GOLDENS[0].Split([' ']);
  Scan := Nmap.ParseXml(B(0));
  Host := Scan.Host('host.example.org');
  TestKit.CheckStr('192.0.2.2', Host.Address, 'found by a name');
  TestKit.CheckStr('www.example.org', Host.Hostname, 'the first name');
  TestKit.CheckStr('open', Host.PortState(22), 'PortState');
  TestKit.CheckStr('unknown', Host.PortState(53), 'not over TCP');
  TestKit.CheckStr('open|filtered', Host.PortState(53, 'udp'), 'over UDP');
  TestKit.CheckStr('22 ', IntsText(Host.OpenPorts), 'OpenPorts');
  TestKit.CheckStr('tcp udp', string.Join(' ', Host.Protocols), 'Protocols');
  TestKit.CheckStr('', Host.Ports[0].Script('none'), 'no such script');
  TestKit.CheckInt(2, Length(Host.Ports[0].Cpes), 'both CPEs');
  Got := '';
  try
    Scan.Host('192.0.2.99');
  except
    on E: ENmapError do
      Got := E.Message;
  end;
  TestKit.CheckStr('the scan has no host 192.0.2.99', Got, 'no such host');
  Scan.Free;
  TestKit.CheckStr('not a result of nmap', ParseError('<html/>'),
    'another document');
  TestKit.Check(Pos('not a result of nmap: ', ParseError('')) = 1, 'nothing');
  TestKit.Check(Pos('not a result of nmap: ', ParseError(System.Copy(B(0), 1,
    900))) = 1, 'a part');
end;

function JobError(const Hosts, Arguments: string): string;
begin
  Result := '';
  try
    TNmapJob.Create(Hosts, '', Arguments).Free;
  except
    on E: EPyValueError do
      Result := E.Message;
  end;
end;

function PortsError(const Text: string): string;
begin
  Result := '';
  try
    Nmap.ParsePorts(Text);
  except
    on E: EPyValueError do
      Result := E.Message;
  end;
end;

procedure TestPorts;
var
  Servers: array[0..2] of TPySocket;
  Closed: TPySocket;
  Ports: TIntArray;
  Expected, Text: string;
  I, J, Low, Port: Integer;
  Scan: TNmapScan;
  Job: TNmapJob;
begin
  TestKit.CheckStr('22 80 8000 8001 8002 ', IntsText(Nmap.ParsePorts(
    '22, 80,8000-8002')), 'ParsePorts');
  for Text in TStringArray.Create('', '1,', '0', '65536', '9-5', '1-2-3',
    'http', '-5') do
    TestKit.CheckStr('not a list of ports: ' + Text, PortsError(Text),
      'bad list ' + Text);

  for I := 0 to 2 do
  begin
    Servers[I] := TPySocket.Create(AF_INET, SOCK_STREAM);
    Servers[I].Bind(SocketX.InetAddr('127.0.0.1', 0));
    Servers[I].Listen(5);
  end;
  Closed := TPySocket.Create(AF_INET, SOCK_STREAM);
  Closed.Bind(SocketX.InetAddr('127.0.0.1', 0));
  { open ports in order }
  Ports := nil;
  SetLength(Ports, 5);
  for I := 0 to 2 do
    Ports[I] := Servers[I].GetSockName.Port;
  Expected := '';
  Low := 0;
  for J := 0 to 2 do
  begin
    Port := 65536;
    for I := 0 to 2 do
      if (Ports[I] > Low) and (Ports[I] < Port) then
        Port := Ports[I];
    Expected := Expected + IntToStr(Port) + ' ';
    Low := Port;
  end;
  Ports[3] := Closed.GetSockName.Port;
  Ports[4] := Ports[0];
  TestKit.CheckStr(Expected, IntsText(Nmap.OpenPorts('127.0.0.1', Ports, 2)),
    'OpenPorts');
  TestKit.CheckStr(Expected, IntsText(Nmap.OpenPorts('127.0.0.1', Ports, 2,
    1)), 'OpenPorts, one after the other');
  TestKit.CheckStr('', IntsText(Nmap.OpenPorts('127.0.0.1', [], 1)),
    'no ports');

  if Nmap.NmapFound then
  begin
    TestKit.Check(StrToIntDef(Nmap.NmapVersion.Split(['.'])[0], 0) >= 5,
      'NmapVersion');
    { -sT works without special rights }
    Text := IntToStr(Ports[0]) + ',' + IntToStr(Ports[3]);
    Scan := Nmap.Scan('127.0.0.1', Text, '-sT -n -Pn');
    TestKit.CheckStr('open', Scan.Hosts[0].PortState(Ports[0]),
      'nmap finds the open port');
    TestKit.CheckStr('closed', Scan.Hosts[0].PortState(Ports[3]),
      'and the closed one');
    TestKit.CheckStr('nmap -oX - -p ' + Text + ' -sT -n -Pn 127.0.0.1',
      Scan.CommandLine.Replace(Scan.CommandLine.Split([' '])[0], 'nmap'),
      'CommandLine');
    Scan.Free;
    TestKit.CheckStr('192.0.2.8 192.0.2.9', string.Join(' ',
      Nmap.ListScan('192.0.2.8/31')), 'ListScan');
    Job := TNmapJob.Create('127.0.0.1', Text, '-sT -n -Pn');
    TestKit.CheckBool(True, Job.Wait(60), 'Wait');
    TestKit.CheckBool(False, Job.StillScanning, 'StillScanning');
    Scan := Job.GetResult;
    TestKit.CheckInt(1, Scan.HostsUp, 'the result of a job');
    Scan.Free;
    Job.Free;
    { stopped by Free }
    Job := TNmapJob.Create('127.0.0.1', Text, '-sT -n -Pn --scan-delay 5s');
    TestKit.CheckBool(False, Job.Wait(0.01), 'still at work');
    Job.Free;
    Text := '';
    try
      Nmap.Scan('127.0.0.1', '', '--no-such-option').Free;
    except
      on E: ENmapError do
        Text := E.Message;
    end;
    TestKit.Check(Pos('no-such-option', Text) > 0, 'the words of nmap');
    TestKit.CheckStr('no host to scan', JobError('', ''), 'no host');
    TestKit.CheckStr('-iL is not a host', JobError('-iL /etc/passwd', ''),
      'an option for a host');
    TestKit.Check(Pos('options -o are not allowed', JobError('127.0.0.1',
      '-oN x')) > 0, 'an output of its own');
  end
  else
    WriteLn('  nmap is not installed: its runs are left out');
  for I := 0 to 2 do
    Servers[I].Free;
  Closed.Free;
end;

begin
  RunGoldens;
  TestHost;
  TestPorts;
  Halt(TestKit.TestFinish);
end.
