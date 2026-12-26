program automation_demo;

{ Configuring a network, without one: an inventory and a template give the
  configuration of each router, two made-up routers take it over SSH at the
  same time, and a third is asked over NETCONF. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, Json, Templates, SshKeys, Ssh, NetDevices,
  Netconf;

const
  { the inventory: each host has groups and data of its own }
  HOSTS =
    '{"bern":  {"groups": ["branch"], "data": {"loopback": "10.0.0.1"}},' +
    ' "aarau": {"groups": ["branch"], "data": {"loopback": "10.0.0.2"}}}';
  { what a group gives to its members }
  GROUPS = '{"branch": {"platform": "cisco_ios", "username": "lab"}}';
  { what all have unless they say something else }
  DEFAULTS = '{"hostname": "127.0.0.1", "password": "lab"}';

  { what all routers have in common }
  COMMON = '{"domain": "example.com", "vlans": [' +
    '{"id": 10, "name": "users"}, {"id": 20, "name": "voice"}]}';

  { the double braces are filled in, the lines with percent signs are the loop
    over the vlans }
  TEMPLATE =
    'hostname {{ host }}'#10 +
    'ip domain name {{ domain }}'#10 +
    'interface Loopback0'#10 +
    ' ip address {{ loopback }} 255.255.255.255'#10 +
    '{% for vlan in vlans %}'#10 +
    'vlan {{ vlan.id }}'#10 +
    ' name {{ vlan.name | upper }}'#10 +
    '{% endfor %}'#10;

type
  { every login gets a router of its own, which keeps what it is told }
  TRouters = class(TSshServer)
  public
    function CheckPassword(const User, Password: string): Boolean; override;
    function Shell(Channel: TSshChannel): Integer; override;
    function HasSubsystem(const Name: string): Boolean; override;
    function Subsystem(Channel: TSshChannel; const Name: string): Integer;
      override;
  end;

  { what is done with each router }
  TSetup = class
    function Configure(Device: TNetDevice; const Host: TNetHost): string;
  end;

{ who may log in }
function TRouters.CheckPassword(const User, Password: string): Boolean;
begin
  Result := (User = 'lab') and (Password = 'lab');
end;

{ a command line as on a router: it prints a prompt, shows what is typed and
  knows a few commands }
function TRouters.Shell(Channel: TSshChannel): Integer;
var
  Name, Context, Line, Keys, Config: string;
  C: Char;
begin
  Result := 0;
  Name := 'router';
  Context := '';
  Config := '';
  Line := '';
  Channel.SendAll(Name + '#');
  repeat
    { empty when the other side has closed }
    Keys := Channel.Recv(1000);
    for C in Keys do
    begin
      { a character is sent back, as a terminal expects it }
      if C <> #10 then
      begin
        Line := Line + C;
        Channel.SendAll(C);
        Continue;
      end;
      Channel.SendAll(#13#10);
      { the prompt shows in which part of the configuration one is }
      if Line = 'configure terminal' then
        Context := '(config)'
      else if Line = 'end' then
        Context := ''
      else if Line = 'show running-config' then
        Channel.SendAll(Config)
      { any other line in the configuration is taken over }
      else if (Context <> '') and (Line <> '') then
      begin
        Config := Config + Line + #13#10;
        { a new name also changes the prompt }
        if Line.StartsWith('hostname ') then
          Name := Copy(Line, 10, MaxInt)
        else if Line.StartsWith('interface ') then
          Context := '(config-if)'
        else if Line.StartsWith('vlan ') then
          Context := '(config-vlan)';
      end;
      { ready for the next line }
      Line := '';
      Channel.SendAll(Name + Context + '#');
    end;
  until Keys = '';
end;

function TRouters.HasSubsystem(const Name: string): Boolean;
begin
  Result := Name = 'netconf';
end;

{ NETCONF: XML messages with a mark at their end }
function TRouters.Subsystem(Channel: TSshChannel; const Name: string):
  Integer;
const
  BASE = 'urn:ietf:params:xml:ns:netconf:base:1.0';
  MARK = ']]>]]>';
var
  Asked, Id: string;
  P: Integer;
begin
  Result := 0;
  { both sides begin with a hello }
  Channel.SendAll('<hello xmlns="' + BASE + '"><capabilities><capability>' +
    'urn:ietf:params:netconf:base:1.0</capability></capabilities>' +
    '<session-id>7</session-id></hello>' + MARK);
  Asked := '';
  repeat
    Id := Channel.Recv(4000);
    { the connection was closed }
    if Id = '' then
      Exit;
    Asked := Asked + Id;
    P := Pos('message-id="', Asked);
    { the message is not complete yet, or it was the hello of the client }
    if (P = 0) or not Asked.EndsWith(MARK) then
      Continue;
    { the answer carries the number of the question }
    Id := Copy(Asked, P + 12, MaxInt);
    Id := Copy(Id, 1, Pos('"', Id) - 1);
    Asked := '';
    { whatever was asked, it is the same data }
    Channel.SendAll('<rpc-reply xmlns="' + BASE + '" message-id="' + Id +
      '"><data><system xmlns="http://example.com/system"><name>zug</name>' +
      '<uptime>28</uptime></system></data></rpc-reply>' + MARK);
  until False;
end;

{ the task that is run for each host }
function TSetup.Configure(Device: TNetDevice; const Host: TNetHost): string;
var
  Lines: TStringArray;
  Env: TTemplateEnv;
begin
  { this runs in a thread of its own }
  Env := TTemplateEnv.Create;
  try
    { the lines of the loop itself leave no blank lines }
    Env.TrimBlocks := True;
    { what differs from host to host }
    Env.SetGlobal('host', Json.JsonString(Host.Name));
    Env.SetGlobal('loopback', Json.JsonString(NetDevices.HostData(Host,
      'loopback')));
    { one command for each line of the text }
    Lines := Env.RenderText(TEMPLATE, Json.JsonParse(COMMON)).Trim.Split([#10]);
  finally
    Env.Free;
  end;
  { enters the configuration, sends the lines and leaves it again }
  Device.SendConfigSet(Lines);
  { what the router says it has now }
  Result := Device.SendCommand('show running-config');
end;

var
  Server: TRouters;
  Known, Inventory: TInventory;
  Setup: TSetup;
  Results: TNetResults;
  R: TNetResult;
  Host, Changed: TNetHost;
  Session: TNetconf;
  Reply: TNetconfReply;
  Params: TDeviceParams;
  Port: Integer;
begin
  Server := TRouters.Create;
  { a new key on each run }
  Server.AddHostKey(SshKeys.GenerateSshKey);
  Port := Server.Start('127.0.0.1', 0);

  Known := TInventory.Create;
  { hosts, groups and the defaults together }
  Known.Load(Json.JsonParse(HOSTS), Json.JsonParse(GROUPS), Json.JsonParse(
    DEFAULTS));
  { the port is only known now, and these keys are new each time; a real
    router has its key in ~/.ssh/known_hosts }
  Inventory := TInventory.Create;
  for Host in Known.Hosts do
  begin
    Changed := Host;
    { all three are this program }
    Changed.Params.Port := Port;
    Changed.Params.HostKeyPolicy := hpAutoAdd;
    Inventory.Add(Changed);
  end;
  Known.Free;
  Setup := TSetup.Create;
  { all hosts at the same time; the results come in the order of the hosts }
  Results := Inventory.Run(@Setup.Configure);
  for R in Results do
  begin
    WriteLn('--- ', R.Host);
    { one host that fails does not stop the others }
    if R.Failed then
      WriteLn(R.Error)
    else
      WriteLn(R.Output);
  end;
  Setup.Free;
  Inventory.Free;

  WriteLn('--- NETCONF');
  Params := NetDevices.DeviceParams('cisco_ios', '127.0.0.1', 'lab', 'lab');
  Params.Port := Port;
  Params.HostKeyPolicy := hpAutoAdd;
  { the hellos are exchanged here }
  Session := TNetconf.Create(Params);
  { all the data there is }
  Reply := Session.Get;
  { elements by their names }
  WriteLn(Reply.Text('name'), ' is up for ', Reply.Text('uptime'), ' days');
  Reply.Free;
  Session.Free;
  Server.Free;
end.
