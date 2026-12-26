unit Nmap;

{ Nmap - runs the port scanner nmap and reads its results, in the shape of
  python-nmap (original code; names of the fields and the table of Csv
  follow python-nmap, whose behaviour was observed by running it).

    Scan := Nmap.Scan('192.0.2.0/28', '22,80,443', '-sV');
    for Host in Scan.Hosts do
      for Port in Host.Ports do
        WriteLn(Host.Address, ' ', Port.Number, ' ', Port.State);
    Scan.Free;

  Scan waits for the end of the scan; TNmapJob runs one while the program
  goes on. ParseXml reads the results of a scan that was made before with
  nmap -oX. OpenPorts tries TCP ports without nmap, by connecting to them.

  Differences from python-nmap:
  - Results are objects and arrays and not dictionaries; ports stand in the
    order of nmap's output, with their protocol.
  - Without arguments nmap runs as nmap does; python-nmap adds -sV.

  The program nmap is not part of this library and has to be installed. It
  has a license of its own. Scan only hosts that are yours or whose owner
  allows it.

  Not here: routes of --traceroute, output of scripts as tables (their text
  is there). }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Selectors, PyTypes, PyErrors, SocketX, Subprocess, Shutil, Shlex,
  ElemTree, Tempfile;

type
  { nmap is missing, or did not give a result }
  ENmapError = class(Exception);

  TNmapScript = record
    Id, Output: string;
  end;
  TNmapScripts = array of TNmapScript;

  TNmapPort = record
    { 'tcp', 'udp' or 'sctp' }
    Protocol: string;
    Number: Integer;
    { 'open', 'closed', 'filtered' and so on, and how that is known }
    State, Reason: string;
    { of the service }
    Name, Product, Version, ExtraInfo: string;
    { 10 if asked for, 3 if only taken from the number of the port, -1 if
      nmap knows no service }
    Confidence: Integer;
    { the last one is the one that python-nmap shows }
    Cpes: TStringArray;
    Scripts: TNmapScripts;
    { the output of a script, '' if it did not run }
    function Script(const Id: string): string;
  end;

  TNmapOsClass = record
    Kind, Vendor, Family, Generation: string;
    { percent }
    Accuracy: Integer;
    Cpes: TStringArray;
  end;

  TNmapOsMatch = record
    Name: string;
    Accuracy: Integer;
    Classes: array of TNmapOsClass;
  end;

  TNmapAddress = record
    { 'ipv4', 'ipv6' or 'mac' }
    Kind, Address, Vendor: string;
  end;

  TNmapHostname = record
    { Kind is 'user' for one that was asked for, 'PTR' for one found }
    Name, Kind: string;
  end;

  TNmapHost = record
    { 'up' or 'down' }
    State, Reason: string;
    Addresses: array of TNmapAddress;
    Hostnames: array of TNmapHostname;
    Ports: array of TNmapPort;
    { of -O, the most likely first }
    OsMatches: array of TNmapOsMatch;
    { scripts about the host and not about a port }
    Scripts: TNmapScripts;
    { seconds, -1 if not known }
    UpTime: Int64;
    LastBoot: string;
    { the IPv4 address, else the IPv6 address, else the MAC address }
    function Address: string;
    { the first name, or '' }
    function Hostname: string;
    { index in Ports, or -1 }
    function IndexOf(Number: Integer; const Protocol: string = 'tcp'):
      Integer;
    { 'unknown' if the scan has not got the port }
    function PortState(Number: Integer; const Protocol: string = 'tcp'):
      string;
    function OpenPorts(const Protocol: string = 'tcp'): TIntArray;
    function Protocols: TStringArray;
  end;

  TNmapInfo = record
    Protocol, Method, Services: string;
  end;

  TNmapScan = class
  private
    procedure Load(Root: TElement);
  public
    CommandLine, Version: string;
    Info: array of TNmapInfo;
    Hosts: array of TNmapHost;
    { when it ended and how many seconds it took }
    TimeText, Elapsed: string;
    HostsUp, HostsDown, HostsTotal: Integer;
    { what nmap printed beside the results }
    Messages: string;
    { by address or name; -1 if the scan has not got it }
    function IndexOf(const Host: string): Integer;
    { the same; raises ENmapError }
    function Host(const Address: string): TNmapHost;
    { addresses, sorted }
    function AllHosts: TStringArray;
    { a table with ; between the columns and a line for each port }
    function Csv: string;
  end;

  { a scan while the program goes on }
  TNmapJob = class
  private
    FProcess: TPopen;
    FOutput: TNamedTemporaryFile;
    FErrors: TNamedTemporaryFile;
    FDone: Boolean;
    function TakeText(var Source: TNamedTemporaryFile): string;
  public
    constructor Create(const Hosts: string; const Ports: string = '';
      const Arguments: string = '');
    { a scan that still runs is ended }
    destructor Destroy; override;
    function StillScanning: Boolean;
    { True if the scan has ended within Timeout seconds }
    function Wait(Timeout: Double): Boolean;
    { waits for the end; the caller frees the result. Can be asked once }
    function GetResult: TNmapScan;
    procedure Stop;
  end;

{ runs nmap on Hosts, which is written as for nmap: names, addresses and
  ranges with spaces between them. Ports is for the option -p, Arguments
  holds others as in a shell. The caller frees the result }
function Scan(const Hosts: string; const Ports: string = '';
  const Arguments: string = ''): TNmapScan;
{ the text that nmap -oX writes; the caller frees the result }
function ParseXml(const Text: string): TNmapScan;
{ the hosts that a scan would look at, by nmap -sL }
function ListScan(const Hosts: string): TStringArray;
{ '7.94SVN'; raises ENmapError if nmap is missing }
function NmapVersion: string;
function NmapFound: Boolean;

{ the ports among Ports that take a TCP connection. Up to Parallel are tried
  at once, each for Timeout seconds. Needs no nmap }
function OpenPorts(const Host: string; const Ports: array of Integer;
  Timeout: Double = 1; Parallel: Integer = 100): TIntArray;
{ '22,80,8000-8002' }
function ParsePorts(const Text: string): TIntArray;

implementation

{ ---- Reading the results ---- }

{ a number, or Default if there is none }
function NumberOf(E: TElement; const Key: string; Default: Int64 = 0): Int64;
begin
  Result := StrToInt64Def(E.Get(Key), Default);
end;

function TextsOf(const Elements: TElementArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Elements));
  { the texts of the elements in their order }
  for I := 0 to High(Elements) do
    Result[I] := Elements[I].Text;
end;

function ReadScripts(E: TElement): TNmapScripts;
var
  Items: TElementArray;
  I: Integer;
begin
  Result := nil;
  Items := E.FindAll('script');
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
  begin
    Result[I].Id := Items[I].Get('id');
    Result[I].Output := Items[I].Get('output');
  end;
end;

function ReadPort(E: TElement): TNmapPort;
var
  Part: TElement;
begin
  Result := Default(TNmapPort);
  Result.Protocol := E.Get('protocol');
  Result.Number := Integer(NumberOf(E, 'portid'));
  { -1: nmap was not asked for the service }
  Result.Confidence := -1;
  { parts can be missing, depending on the options of the scan }
  Part := E.Find('state');
  if Part <> nil then
  begin
    Result.State := Part.Get('state');
    Result.Reason := Part.Get('reason');
  end;
  Part := E.Find('service');
  if Part <> nil then
  begin
    Result.Name := Part.Get('name');
    Result.Product := Part.Get('product');
    Result.Version := Part.Get('version');
    Result.ExtraInfo := Part.Get('extrainfo');
    { from 0 to 10, how sure nmap is }
    Result.Confidence := Integer(NumberOf(Part, 'conf', -1));
    Result.Cpes := TextsOf(Part.FindAll('cpe'));
  end;
  Result.Scripts := ReadScripts(E);
end;

function ReadOsMatch(E: TElement): TNmapOsMatch;
var
  Items: TElementArray;
  I: Integer;
begin
  Result := Default(TNmapOsMatch);
  Result.Name := E.Get('name');
  Result.Accuracy := Integer(NumberOf(E, 'accuracy'));
  Items := E.FindAll('osclass');
  SetLength(Result.Classes, Length(Items));
  for I := 0 to High(Items) do
  begin
    Result.Classes[I].Kind := Items[I].Get('type');
    Result.Classes[I].Vendor := Items[I].Get('vendor');
    Result.Classes[I].Family := Items[I].Get('osfamily');
    Result.Classes[I].Generation := Items[I].Get('osgen');
    Result.Classes[I].Accuracy := Integer(NumberOf(Items[I], 'accuracy'));
    Result.Classes[I].Cpes := TextsOf(Items[I].FindAll('cpe'));
  end;
end;

function ReadHost(E: TElement): TNmapHost;
var
  Items: TElementArray;
  Part: TElement;
  I: Integer;
begin
  Result := Default(TNmapHost);
  Part := E.Find('status');
  if Part <> nil then
  begin
    Result.State := Part.Get('state');
    Result.Reason := Part.Get('reason');
  end;
  { IPv4, IPv6 and the address of the network card }
  Items := E.FindAll('address');
  SetLength(Result.Addresses, Length(Items));
  for I := 0 to High(Items) do
  begin
    Result.Addresses[I].Kind := Items[I].Get('addrtype');
    Result.Addresses[I].Address := Items[I].Get('addr');
    Result.Addresses[I].Vendor := Items[I].Get('vendor');
  end;
  Items := E.FindAll('hostnames/hostname');
  SetLength(Result.Hostnames, Length(Items));
  for I := 0 to High(Items) do
  begin
    Result.Hostnames[I].Name := Items[I].Get('name');
    Result.Hostnames[I].Kind := Items[I].Get('type');
  end;
  Items := E.FindAll('ports/port');
  SetLength(Result.Ports, Length(Items));
  for I := 0 to High(Items) do
    Result.Ports[I] := ReadPort(Items[I]);
  Items := E.FindAll('os/osmatch');
  SetLength(Result.OsMatches, Length(Items));
  for I := 0 to High(Items) do
    Result.OsMatches[I] := ReadOsMatch(Items[I]);
  { scripts that look at the whole host, not at one port }
  Part := E.Find('hostscript');
  if Part <> nil then
    Result.Scripts := ReadScripts(Part);
  { -1: not known }
  Result.UpTime := -1;
  Part := E.Find('uptime');
  if Part <> nil then
  begin
    Result.UpTime := NumberOf(Part, 'seconds', -1);
    Result.LastBoot := Part.Get('lastboot');
  end;
end;

procedure TNmapScan.Load(Root: TElement);
var
  Items: TElementArray;
  Part: TElement;
  I: Integer;
begin
  CommandLine := Root.Get('args');
  Version := Root.Get('version');
  { one for each method of scanning }
  Items := Root.FindAll('scaninfo');
  SetLength(Info, Length(Items));
  for I := 0 to High(Items) do
  begin
    Info[I].Protocol := Items[I].Get('protocol');
    Info[I].Method := Items[I].Get('type');
    Info[I].Services := Items[I].Get('services');
  end;
  Part := Root.Find('runstats/finished');
  if Part <> nil then
  begin
    TimeText := Part.Get('timestr');
    Elapsed := Part.Get('elapsed');
  end;
  { how many hosts have answered }
  Part := Root.Find('runstats/hosts');
  if Part <> nil then
  begin
    HostsUp := Integer(NumberOf(Part, 'up'));
    HostsDown := Integer(NumberOf(Part, 'down'));
    HostsTotal := Integer(NumberOf(Part, 'total'));
  end;
  Items := Root.FindAll('host');
  SetLength(Hosts, Length(Items));
  for I := 0 to High(Items) do
    Hosts[I] := ReadHost(Items[I]);
end;

function ParseXml(const Text: string): TNmapScan;
var
  Root: TElement;
begin
  try
    Root := ElemTree.XMLBytes(Text);
  except
    on E: EParseError do
      { the reason of the parser goes along }
      raise ENmapError.Create('not a result of nmap: ' + E.Message);
  end;
  try
    { other XML is no result either }
    if Root.Tag <> 'nmaprun' then
      raise ENmapError.Create('not a result of nmap');
    Result := TNmapScan.Create;
    try
      Result.Load(Root);
    except
      { no half filled object is left behind }
      Result.Free;
      raise;
    end;
  finally
    { the tree is needed no longer }
    Root.Release;
  end;
end;

{ ---- Asking them ---- }

function FindScript(const Scripts: TNmapScripts; const Id: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Scripts) do
    if Scripts[I].Id = Id then
      Exit(Scripts[I].Output);
  Result := '';
end;

function TNmapPort.Script(const Id: string): string;
begin
  Result := FindScript(Scripts, Id);
end;

function TNmapHost.Address: string;
const
  KINDS: array[0..2] of string = ('ipv4', 'ipv6', 'mac');
var
  Kind, I: Integer;
begin
  { IPv4 first, the address of the card only if nothing else is there }
  for Kind := 0 to High(KINDS) do
    for I := 0 to High(Addresses) do
      if Addresses[I].Kind = KINDS[Kind] then
        Exit(Addresses[I].Address);
  Result := '';
end;

function TNmapHost.Hostname: string;
begin
  if Hostnames = nil then
    Result := ''
  else
    { the name from the command line, if there was one }
    Result := Hostnames[0].Name;
end;

function TNmapHost.IndexOf(Number: Integer; const Protocol: string): Integer;
begin
  for Result := 0 to High(Ports) do
    { the same number exists for tcp and udp }
    if (Ports[Result].Number = Number) and (Ports[Result].Protocol = Protocol)
      then
      Exit;
  Result := -1;
end;

function TNmapHost.PortState(Number: Integer; const Protocol: string): string;
var
  I: Integer;
begin
  I := IndexOf(Number, Protocol);
  if I < 0 then
    { the scan did not look at it or has left it out }
    Result := 'unknown'
  else
    Result := Ports[I].State;
end;

function TNmapHost.OpenPorts(const Protocol: string): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Ports) do
    { not those that may be open or filtered }
    if (Ports[I].Protocol = Protocol) and (Ports[I].State = 'open') then
      System.Insert(Ports[I].Number, Result, Length(Result));
end;

function TNmapHost.Protocols: TStringArray;
var
  I, J: Integer;
  Known: Boolean;
begin
  Result := nil;
  for I := 0 to High(Ports) do
  begin
    Known := False;
    for J := 0 to High(Result) do
      { each one once, in the order of appearance }
      Known := Known or (Result[J] = Ports[I].Protocol);
    if not Known then
      System.Insert(Ports[I].Protocol, Result, Length(Result));
  end;
end;

function TNmapScan.IndexOf(const Host: string): Integer;
var
  J: Integer;
begin
  for Result := 0 to High(Hosts) do
  begin
    for J := 0 to High(Hosts[Result].Addresses) do
      { by address or by name, in any case }
      if SameText(Hosts[Result].Addresses[J].Address, Host) then
        Exit;
    for J := 0 to High(Hosts[Result].Hostnames) do
      if SameText(Hosts[Result].Hostnames[J].Name, Host) then
        Exit;
  end;
  Result := -1;
end;

function TNmapScan.Host(const Address: string): TNmapHost;
var
  I: Integer;
begin
  I := IndexOf(Address);
  if I < 0 then
    raise ENmapError.CreateFmt('the scan has no host %s', [Address]);
  Result := Hosts[I];
end;

function TNmapScan.AllHosts: TStringArray;
var
  I, J: Integer;
  Address: string;
begin
  Result := nil;
  SetLength(Result, Length(Hosts));
  for I := 0 to High(Hosts) do
  begin
    Address := Hosts[I].Address;
    J := I;
    { insertion sort by text, as python-nmap does }
    while (J > 0) and (CompareStr(Result[J - 1], Address) > 0) do
    begin
      Result[J] := Result[J - 1];
      Dec(J);
    end;
    Result[J] := Address;
  end;
end;

{ in quotes where they are needed }
function Cell(const S: string): string;
begin
  Result := S;
  { a quote inside a cell is doubled }
  if S.IndexOfAny([';', '"', #10, #13]) >= 0 then
    Result := '"' + S.Replace('"', '""') + '"';
end;

function ConfidenceText(Confidence: Integer): string;
begin
  Result := '';
  if Confidence >= 0 then
    Result := IntToStr(Confidence);
end;

function TNmapScan.Csv: string;
var
  I, J, K: Integer;
  Names: array of TNmapHostname;
  Head, Middle, Cpe: string;
begin
  { the head line of python-nmap }
  Result := 'host;hostname;hostname_type;protocol;port;name;state;product;'
    + 'extrainfo;reason;version;conf;cpe'#13#10;
  for I := 0 to High(Hosts) do
  begin
    Names := Hosts[I].Hostnames;
    { a host without a name has one line too }
    if Names = nil then
      SetLength(Names, 1);
    for K := 0 to High(Hosts[I].Ports) do
      { one line for each port and each name }
      for J := 0 to High(Names) do
      begin
        Cpe := '';
        if Hosts[I].Ports[K].Cpes <> nil then
          { the last one is the most precise }
          Cpe := Hosts[I].Ports[K].Cpes[High(Hosts[I].Ports[K].Cpes)];
        Head := string.Join(';', TStringArray.Create(
          Cell(Hosts[I].Address), Cell(Names[J].Name), Cell(Names[J].Kind),
          Hosts[I].Ports[K].Protocol, IntToStr(Hosts[I].Ports[K].Number),
          Cell(Hosts[I].Ports[K].Name), Hosts[I].Ports[K].State));
        Middle := string.Join(';', TStringArray.Create(
          Cell(Hosts[I].Ports[K].Product), Cell(Hosts[I].Ports[K].ExtraInfo),
          Hosts[I].Ports[K].Reason, Cell(Hosts[I].Ports[K].Version),
          ConfidenceText(Hosts[I].Ports[K].Confidence), Cell(Cpe)));
        Result := Result + Head + ';' + Middle + #13#10;
      end;
  end;
end;

{ ---- Running nmap ---- }

function FindNmap: string;
begin
  { looks through the PATH like a shell }
  Result := Shutil.Which('nmap');
  if Result = '' then
    raise ENmapError.Create('the program nmap was not found in the PATH');
end;

function NmapFound: Boolean;
begin
  Result := Shutil.Which('nmap') <> '';
end;

function NmapVersion: string;
var
  Text: string;
  P: SizeInt;
begin
  Text := Subprocess.CheckOutput(Subprocess.ArgsOf([FindNmap,
    '-V']), Subprocess.RunOptions);
  P := Pos('Nmap version ', Text);
  if P = 0 then
    raise ENmapError.Create('nmap does not tell its version');
  { the text behind these 13 letters, up to the next space }
  Text := System.Copy(Text, P + 13, 100);
  Result := Text.Split([' ', #10, #13])[0];
end;

procedure Append(var List: TStringArray; const Items: TStringArray);
var
  S: string;
begin
  for S in Items do
    System.Insert(S, List, Length(List));
end;

constructor TNmapJob.Create(const Hosts: string; const Ports: string;
  const Arguments: string);
var
  Command, Targets, Extra: TStringArray;
  Options: TPopenOptions;
  S: string;
begin
  inherited Create;
  { split like a shell does, but without one, so nothing is run by it }
  Targets := Shlex.ShlexSplit(Hosts);
  if Targets = nil then
    raise EPyValueError.Create('no host to scan');
  { so that a name cannot be taken for an option }
  for S in Targets do
    if (S <> '') and (S[1] = '-') then
      raise EPyValueError.CreateFmt('%s is not a host', [S]);
  { the other options are the free choice of the caller }
  Extra := Shlex.ShlexSplit(Arguments);
  for S in Extra do
    { -oN, -oG and so on would write files or disturb the result }
    if (Length(S) >= 3) and (System.Copy(S, 1, 2) = '-o') then
      raise EPyValueError.Create('the output of nmap belongs to this unit; '
        + 'options -o are not allowed');
  { -oX - gives the XML on the standard output }
  Command := TStringArray.Create(FindNmap, '-oX', '-');
  if Ports <> '' then
    Append(Command, TStringArray.Create('-p', Ports));
  Append(Command, Extra);
  Append(Command, Targets);
  { files and not pipes, which would fill up while nobody reads }
  FOutput := TNamedTemporaryFile.Create;
  FErrors := TNamedTemporaryFile.Create;
  Options := Subprocess.PopenOptions;
  { nmap must not wait for a key }
  Options.Stdin := Subprocess.StdDevnull;
  Options.Stdout := Subprocess.StdFd(PtrInt(FOutput.Stream.Handle));
  Options.Stderr := Subprocess.StdFd(PtrInt(FErrors.Stream.Handle));
  FProcess := TPopen.Create(Command, Options);
end;

destructor TNmapJob.Destroy;
begin
  if FProcess <> nil then
  begin
    { a scan does not go on without its job }
    Stop;
    FProcess.Free;
  end;
  FOutput.Free;
  FErrors.Free;
  inherited Destroy;
end;

procedure TNmapJob.Stop;
begin
  if StillScanning then
  begin
    FProcess.Kill;
    { so that no dead process stays in the list of the system }
    FProcess.Wait;
  end;
end;

function TNmapJob.StillScanning: Boolean;
begin
  { Poll is True when the process has ended }
  Result := not FProcess.Poll;
end;

function TNmapJob.Wait(Timeout: Double): Boolean;
begin
  try
    { waits no longer than Timeout }
    FProcess.Wait(Timeout);
    Result := True;
  except
    on E: ETimeoutExpired do
      Result := False;
  end;
end;

function TNmapJob.TakeText(var Source: TNamedTemporaryFile): string;
begin
  Result := '';
  { the process has written; read from the start }
  Source.Stream.Position := 0;
  SetLength(Result, Source.Stream.Size);
  if Result <> '' then
    Source.Stream.ReadBuffer(Result[1], Length(Result));
  { closed and deleted }
  FreeAndNil(Source);
end;

function TNmapJob.GetResult: TNmapScan;
var
  Text, Errors: string;
begin
  { the files are gone after the first time }
  if FDone then
    raise ENmapError.Create('the result was already taken');
  { to the end, however long it takes }
  FProcess.Wait;
  FDone := True;
  Text := TakeText(FOutput);
  Errors := Trim(TakeText(FErrors));
  try
    { what is no XML is explained by the messages }
    Result := ParseXml(Text);
  except
    on E: ENmapError do
    begin
      { why it did not scan }
      if Errors <> '' then
        raise ENmapError.Create(Errors);
      raise;
    end;
  end;
  { warnings are for the caller to read }
  Result.Messages := Errors;
  { a scan with an error and without hosts }
  if (FProcess.ReturnCode <> 0) and (Result.Hosts = nil) and (Errors <> '')
    then
  begin
    Result.Free;
    raise ENmapError.Create(Errors);
  end;
end;

function Scan(const Hosts: string; const Ports: string;
  const Arguments: string): TNmapScan;
var
  Job: TNmapJob;
begin
  Job := TNmapJob.Create(Hosts, Ports, Arguments);
  try
    Result := Job.GetResult;
  finally
    Job.Free;
  end;
end;

function ListScan(const Hosts: string): TStringArray;
var
  List: TNmapScan;
begin
  { only lists the addresses, sends nothing to them }
  List := Scan(Hosts, '', '-sL');
  try
    Result := List.AllHosts;
  finally
    List.Free;
  end;
end;

{ ---- Without nmap ---- }

function ParsePorts(const Text: string): TIntArray;
var
  Part: string;
  Ends: TStringArray;
  First, Last, Port: Integer;
begin
  Result := nil;
  for Part in Text.Split([',']) do
  begin
    Ends := Part.Split(['-']);
    { one number, or two with a dash }
    if (Length(Ends) > 2) or not TryStrToInt(Trim(Ends[0]), First)
      or not TryStrToInt(Trim(Ends[High(Ends)]), Last) or (First < 1)
      or (Last > 65535) or (First > Last) then
      raise EPyValueError.CreateFmt('not a list of ports: %s', [Text]);
    for Port := First to Last do
      System.Insert(Port, Result, Length(Result));
  end;
end;

type
  TAttempt = record
    Socket: TPySocket;
    Port: Integer;
    { in nanoseconds of the monotonic clock }
    Deadline: Int64;
  end;

function OpenPorts(const Host: string; const Ports: array of Integer;
  Timeout: Double; Parallel: Integer): TIntArray;
var
  Address: TSockAddress;
  Family, Next, I, J: Integer;
  Infos: TAddrInfoArray;
  Running: array of TAttempt;
  Selector: TDefaultSelector;
  Ready: TSelectorReadyArray;
  Attempt: TAttempt;
  Open: array of Boolean;
  Wait: Int64;

  { ends the attempt at Index }
  procedure Finish(Index: Integer; IsOpen: Boolean);
  begin
    { closed ports are simply not marked }
    if IsOpen then
      Open[Running[Index].Port] := True;
    { before the socket is closed, as its number may be used again }
    Selector.Unregister(Running[Index].Socket.Fileno);
    Running[Index].Socket.Free;
    System.Delete(Running, Index, 1);
  end;

begin
  Result := nil;
  { a name may have several addresses; the first one counts }
  Infos := SocketX.GetAddrInfo(Host, '', AF_UNSPEC, SOCK_STREAM);
  Family := Infos[0].Family;
  Address := Infos[0].Addr;
  Open := nil;
  { by number, so the result is sorted and each port once }
  SetLength(Open, 65536);
  Running := nil;
  if Parallel < 1 then
    Parallel := 1;
  Next := 0;
  Selector := TDefaultSelector.Create;
  try
    while (Next <= High(Ports)) or (Running <> nil) do
    begin
      { start new attempts as long as there is room }
      while (Next <= High(Ports)) and (Length(Running) < Parallel) do
      begin
        if (Ports[Next] < 1) or (Ports[Next] > 65535) then
          raise EPyValueError.CreateFmt('%d is not a port', [Ports[Next]]);
        Attempt.Port := Ports[Next];
        Inc(Next);
        { each attempt has its own limit }
        Attempt.Deadline := SocketX.MonotonicNs + Round(Timeout * 1e9);
        Attempt.Socket := TPySocket.Create(Family, SOCK_STREAM);
        { connect must not wait }
        Attempt.Socket.SetBlocking(False);
        Address.Port := Attempt.Port;
        { 0 at once is an open port on this computer; anything else shows
          when the socket can be written }
        if Attempt.Socket.ConnectEx(Address) = 0 then
        begin
          Open[Attempt.Port] := True;
          Attempt.Socket.Free;
          Continue;
        end;
        Selector.RegisterFd(Attempt.Socket.Fileno, EVENT_WRITE);
        System.Insert(Attempt, Running, Length(Running));
      end;
      { all of them were open at once }
      if Running = nil then
        Continue;
      { the first one began first, so it ends first }
      Wait := Running[0].Deadline - SocketX.MonotonicNs;
      if Wait < 0 then
        Wait := 0;
      Ready := Selector.SelectTimeout(Wait / 1e9);
      for J := 0 to High(Ready) do
        { from the end, as Finish deletes }
        for I := High(Running) downto 0 do
          if Running[I].Socket.Fileno = Ready[J].Key.Fd then
          begin
            { no error means that the connection stands }
            Finish(I, Running[I].Socket.GetSockOpt(SOL_SOCKET, SO_ERROR) = 0);
            Break;
          end;
      { they are in the order of their time limits }
      { no answer in time: filtered, or a lost packet }
      while (Running <> nil) and (Running[0].Deadline <= SocketX.MonotonicNs)
        do
        Finish(0, False);
    end;
  finally
    { only after an error is something left here }
    for I := High(Running) downto 0 do
      Running[I].Socket.Free;
    Selector.Free;
  end;
  for I := 1 to 65535 do
    if Open[I] then
      System.Insert(I, Result, Length(Result));
end;

end.
