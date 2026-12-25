program test_NetDevices;

{ Console test runner for NetDevices. The devices are played by this program
  over the loopback: command lines that look like IOS, Junos and a Linux
  shell, over SSH and Telnet. "test_NetDevices serve PORT" serves them for
  other programs; with that netmiko was compared
  (src/netdevices_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Json, SshKeys, Ssh,
  PExpect, NetDevices;

{$I netdevices_goldens.inc}

type
  { one session of a made-up device }
  TCli = class
  private
    FKind, FName: string;
    FEnabled, FConfig, FPaging, FChanged: Boolean;
    FContext, FNewName: string;
    function Prompt: string;
    { False at the end }
    function GetLine(Echo: Boolean; out Line: string): Boolean;
    procedure Page(const Text: string);
    procedure Ios(const Line: string);
    procedure Junos(const Line: string);
    procedure Shell(const Line: string);
  protected
    { #0 at the end }
    function GetKey: Char; virtual; abstract;
    procedure Put(const Text: string); virtual; abstract;
  public
    procedure Run(const Name: string);
  end;

  TSshCli = class(TCli)
  private
    FChannel: TSshChannel;
    FKeys: string;
  protected
    function GetKey: Char; override;
    procedure Put(const Text: string); override;
  end;

  TTelnetCli = class(TCli)
  private
    FSock: TPySocket;
    FKeys: string;
  protected
    function GetKey: Char; override;
    procedure Put(const Text: string); override;
  end;

  { the user is the name of the device: r1, r2, a1, j1, x1; the password lab }
  TFakeServer = class(TSshServer)
  public
    function CheckPassword(const User, Password: string): Boolean; override;
    function Shell(Channel: TSshChannel): Integer; override;
  end;

procedure Same(const What, Got, Want: string);
begin
  TestKit.CheckStr(Want, Got, What);
end;

procedure SameInt(const What: string; Got, Want: Integer);
begin
  TestKit.CheckInt(Want, Got, What);
end;

procedure Holds(const What: string; Cond: Boolean);
begin
  TestKit.Check(Cond, What);
end;

{ ---- The devices ---- }

function TCli.GetLine(Echo: Boolean; out Line: string): Boolean;
var
  C: Char;
begin
  Line := '';
  repeat
    C := GetKey;
    case C of
      #0: Exit(False);
      #10, #13:
        begin
          Put(#13#10);
          Exit(True);
        end;
    else
      Line := Line + C;
      if Echo then
        Put(C);
    end;
  until False;
end;

function TCli.Prompt: string;
begin
  case FKind of
    'ios':
      begin
        Result := FName + FContext;
        if FEnabled then
          Result := Result + '#'
        else
          Result := Result + '>';
      end;
    'junos':
      if FConfig then
        Result := '[edit]'#13#10 + 'lab@' + FName + '# '
      else
        Result := '{master:0}'#13#10 + 'lab@' + FName + '> ';
  else
    { colours and a title, as many shells have them }
    Result := #27'[?2004h'#27']0;lab@' + FName + #7#27'[01;32mlab@' +
      FName + #27'[00m:' + FContext;
    if FEnabled then
      Result := Result + '# '
    else
      Result := Result + '$ ';
  end;
end;

{ 24 lines at a time, unless paging is off }
procedure TCli.Page(const Text: string);
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := Text.Split([#10]);
  for I := 0 to High(Lines) do
  begin
    if FPaging and (I > 0) and (I mod 23 = 0) then
    begin
      Put(' --More-- ');
      if GetKey = #0 then
        Exit;
      Put(#8#8#8#8#8#8#8#8#8#8'          '#8#8#8#8#8#8#8#8#8#8);
    end;
    Put(Lines[I] + #13#10);
  end;
end;

procedure TCli.Ios(const Line: string);
var
  Secret, Text: string;
  I: Integer;
begin
  if FConfig then
  begin
    if Line = 'end' then
    begin
      FConfig := False;
      FContext := '';
    end
    else if Line = 'exit' then
    begin
      FConfig := FContext <> '(config)';
      if FConfig then
        FContext := '(config)'
      else
        FContext := '';
    end
    else if Line.StartsWith('interface ') then
      FContext := '(config-if)'
    else if Line.StartsWith('hostname ') then
      FName := Copy(Line, 10, MaxInt)
    else if not (Line.StartsWith('logging ') or
      Line.StartsWith('description ') or (Line = '')) then
      Put('               ^'#13#10'% Invalid input detected at ''^'' ' +
        'marker.'#13#10#13#10);
    Exit;
  end;
  case Line of
    '': ;
    'terminal width 511':
      if FName[1] = 'a' then
        Put('Width set to 511 columns.'#13#10);
    'terminal length 0':
      begin
        FPaging := False;
        if FName[1] = 'a' then
          Put('Pagination disabled.'#13#10);
      end;
    'enable':
      for I := 1 to 3 do
      begin
        Put('Password: ');
        if not GetLine(False, Secret) then
          Exit;
        if Secret = 'secret' then
        begin
          FEnabled := True;
          Exit;
        end;
        if I = 3 then
          Put('% Bad secrets'#13#10#13#10);
      end;
    'disable': FEnabled := False;
    'configure terminal':
      if FEnabled then
      begin
        Put('Enter configuration commands, one per line.  End with ' +
          'CNTL/Z.'#13#10);
        FConfig := True;
        FContext := '(config)';
      end
      else
        Put('% Invalid input detected at ''^'' marker.'#13#10#13#10);
    'show version':
      Put('Cisco IOS Software, Version 15.8(3)M2'#13#10 + FName +
        ' uptime is 4 weeks'#13#10);
    'show log':
      begin
        Text := '';
        for I := 1 to 99 do
          Text := Text + Format('%.3d: something happened on %s'#10,
            [I, FName]);
        Page(Text + '100: the last');
      end;
    'write memory', 'write mem':
      begin
        Put('Building configuration...'#13#10);
        Sleep(30);
        Put('[OK]'#13#10);
      end;
    'clear counters':
      begin
        Put('Clear "show interface" counters [confirm]');
        if GetKey <> #0 then
          Put(#13#10);
      end;
    'slow':
      begin
        Put('one'#13#10);
        Sleep(120);
        Put('two'#13#10);
      end;
    'reload': Put('Connection closed'#13#10);
  else
    Put('% Unknown command'#13#10);
  end;
end;

procedure TCli.Junos(const Line: string);
var
  Answer: string;
begin
  if FConfig then
  begin
    if Line.StartsWith('set system host-name ') then
    begin
      FNewName := Copy(Line, 22, MaxInt);
      FChanged := True;
    end
    else if Line = 'commit' then
    begin
      Put('commit complete'#13#10);
      if FNewName <> '' then
        FName := FNewName;
      FNewName := '';
      FChanged := False;
    end
    else if Line = 'show | compare' then
      Put('+  host-name ' + FNewName + ';'#13#10#13#10)
    else if Line = 'exit configuration-mode' then
    begin
      if FChanged then
      begin
        Put('The configuration has been changed but not committed'#13#10);
        Put('Exit with uncommitted changes? [yes,no] (yes) ');
        if not GetLine(True, Answer) or (Answer = 'no') then
          Exit;
      end;
      Put('Exiting configuration mode'#13#10#13#10);
      FConfig := False;
      FChanged := False;
    end
    else if Line <> '' then
      Put('                                    ^'#13#10'syntax error.' +
        #13#10);
    Exit;
  end;
  case Line of
    '': ;
    'set cli screen-width 511': Put('Screen width set to 511'#13#10);
    'set cli complete-on-space off':
      Put('Disabling complete-on-space'#13#10);
    'set cli screen-length 0': Put('Screen length set to 0'#13#10);
    'show version':
      Put('Hostname: ' + FName + #13#10'Model: olive'#13#10#13#10);
    'configure':
      begin
        Put('Entering configuration mode'#13#10#13#10);
        FConfig := True;
      end;
  else
    Put('unknown command.'#13#10);
  end;
end;

procedure TCli.Shell(const Line: string);
var
  Secret: string;
begin
  Put(#27'[?2004l');
  case Line of
    '': ;
    'cd /etc': FContext := '/etc';
    'pwd':
      if FContext = '~' then
        Put('/home/lab'#13#10)
      else
        Put(FContext + #13#10);
    'ls': Put(#27'[0m'#27'[01;34mbin'#27'[0m  notes.txt'#13#10);
    'sudo -s':
      begin
        Put('[sudo] password for lab: ');
        if not GetLine(False, Secret) then
          Exit;
        if Secret = 'secret' then
          FEnabled := True
        else
          Put('sudo: 1 incorrect password attempt'#13#10);
      end;
    'exit':
      FEnabled := False;
  else
    Put('sh: ' + Line + ': not found'#13#10);
  end;
end;

procedure TCli.Run(const Name: string);
var
  Line: string;
begin
  FName := Name;
  FPaging := True;
  case Name[1] of
    'j': FKind := 'junos';
    'x':
      begin
        FKind := 'linux';
        FContext := '~';
      end;
  else
    FKind := 'ios';
    FEnabled := (Name = 'r2') or (Name = 'a1');
  end;
  Put(#13#10'*** Only for the lab ***'#13#10#13#10);
  Put(Prompt);
  while GetLine(True, Line) do
  begin
    case FKind of
      'ios': Ios(Line);
      'junos': Junos(Line);
    else
      Shell(Line);
    end;
    if (Line = 'reload') or ((Line = 'exit') and (FKind = 'junos')) then
      Exit;
    Put(Prompt);
  end;
end;

function TSshCli.GetKey: Char;
begin
  if FKeys = '' then
    FKeys := FChannel.Recv(1000);
  if FKeys = '' then
    Exit(#0);
  Result := FKeys[1];
  Delete(FKeys, 1, 1);
end;

procedure TSshCli.Put(const Text: string);
begin
  FChannel.SendAll(Text);
end;

function TTelnetCli.GetKey: Char;
begin
  if FKeys = '' then
    FKeys := FSock.RecvStr(1000);
  if FKeys = '' then
    Exit(#0);
  Result := FKeys[1];
  Delete(FKeys, 1, 1);
  { an option that is refused }
  if Result = #255 then
  begin
    GetKey();
    GetKey();
    Exit(GetKey());
  end;
  { CR LF is one key }
  if Result = #10 then
    Result := GetKey();
end;

procedure TTelnetCli.Put(const Text: string);
begin
  FSock.SendAllStr(Text);
end;

function TFakeServer.CheckPassword(const User, Password: string): Boolean;
begin
  Result := (Length(User) = 2) and (Password = 'lab');
end;

function TFakeServer.Shell(Channel: TSshChannel): Integer;
var
  Cli: TSshCli;
begin
  Cli := TSshCli.Create;
  try
    Cli.FChannel := Channel;
    Cli.Run(Channel.Transport.User);
  finally
    Cli.Free;
  end;
  Result := 0;
end;

{ ---- Telnet ---- }

var
  TelnetListener: TPySocket;
  TelnetSessions: Integer = 3;

function TelnetServer(Unused: Pointer): PtrInt;
var
  Sock: TPySocket;
  Cli: TTelnetCli;
  User, Password: string;
  I, Tries: Integer;
begin
  Result := 0;
  for I := 1 to TelnetSessions do
  begin
    Sock := TelnetListener.Accept;
    Cli := TTelnetCli.Create;
    try
      Cli.FSock := Sock;
      try
        { WILL ECHO, WILL SGA }
        Cli.Put(#255#251#1#255#251#3#13#10'User Access Verification' +
          #13#10#13#10);
        for Tries := 1 to 2 do
        begin
          Cli.Put('Username: ');
          if not Cli.GetLine(True, User) then
            Break;
          Cli.Put('Password: ');
          if not Cli.GetLine(False, Password) then
            Break;
          if (Password = 'lab') and (User <> '') then
          begin
            Cli.Run(User);
            Break;
          end;
          Cli.Put('% Login invalid'#13#10#13#10);
        end;
      except
        on EPyError do ;
      end;
    finally
      Cli.Free;
      Sock.Free;
    end;
  end;
end;

{ ---- Tests ---- }

var
  Server: TFakeServer;
  Port, TelnetPort: Integer;

function Lab(const DeviceType, User: string): TDeviceParams;
begin
  Result := NetDevices.DeviceParams(DeviceType, '127.0.0.1', User, 'lab');
  Result.Port := Port;
  Result.Secret := 'secret';
  Result.HostKeyPolicy := hpWarn;
  Result.KnownHosts := '';
end;

{ the same steps as in src/netdevices_goldens.py; what netmiko returned }
procedure TestGoldens;
var
  Row, Step, Got: string;
  Fields: TStringArray;
  Device: TNetDevice;
  I: Integer;

  function UnHex(const S: string): string;
  var
    J: Integer;
  begin
    Result := '';
    for J := 1 to Length(S) div 2 do
      Result := Result + Chr(StrToInt('$' + Copy(S, 2 * J - 1, 2)));
  end;

begin
  Device := nil;
  try
    for I := 0 to High(GOLDENS) do
    begin
      Row := GOLDENS[I];
      Fields := Row.Split([' ']);
      Step := UnHex(Fields[1]);
      Got := '';
      case Fields[0] of
        'open':
          begin
            FreeAndNil(Device);
            Fields := Step.Split([' ']);
            Device := TNetDevice.Create(Lab(Fields[0], Fields[1]));
            Continue;
          end;
        'prompt': Got := Device.FindPrompt;
        'base': Got := Device.BasePrompt;
        'enable':
          begin
            Device.Enable;
            Got := Device.FindPrompt;
          end;
        'send': Got := Device.SendCommand(Step);
        'raw': Got := Device.SendCommand(Step, '', DEFAULT_TIMEOUT, False,
          False);
        'config':
          Got := Device.SendConfigSet(Step.Split([#10]));
        'commit': Got := BoolToStr(Pos('commit complete',
          Device.Commit) > 0, 'yes', 'no');
        'save': Got := Device.SaveConfig;
      end;
      { as the script does it }
      Got := StringReplace(TrimRight(Got), '# ', '#', [rfReplaceAll]);
      Same(Format('%d %s %s', [I, Fields[0], Step]), Got,
        UnHex(Fields[2]));
    end;
  finally
    Device.Free;
  end;
end;

procedure TestIos;
var
  D: TNetDevice;
  Text: string;
  I: Integer;
  T: Double;
begin
  D := TNetDevice.Create(Lab('cisco_ios', 'r1'));
  try
    Same('base', D.BasePrompt, 'r1');
    Holds('not enabled', not D.CheckEnableMode);
    Holds('not configuring', not D.CheckConfigMode);
    Text := D.SendCommand('show log');
    SameInt('all lines', Length(Text.Split([#10])), 100);
    Holds('no paging', Text.EndsWith(#10'100: the last'));
    Same('error text', D.SendCommand('show nothing'), '% Unknown command');
    Same('slow', D.SendCommand('slow'), 'one'#10'two');
    Text := D.SendCommandTiming('clear counters', 0.3);
    Same('asks back', Text, 'Clear "show interface" counters [confirm]');
    Same('answered', D.SendCommandTiming('y', 0.3), #10'r1>');
    try
      D.ConfigMode;
      Holds('no right to configure', False);
    except
      on ENetDeviceError do
        Holds('no right to configure', True);
    end;
    D.Enable;
    Holds('enabled', D.CheckEnableMode);
    D.ConfigMode;
    Holds('configuring', D.CheckConfigMode);
    Same('config prompt', D.FindPrompt, 'r1(config)#');
    D.ExitConfigMode;
    Holds('left', not D.CheckConfigMode);
    try
      D.SendConfigSet(['logging buffered 1', 'nonsense', 'hostname zz']);
      Holds('refused', False);
    except
      on E: EConfigRefused do
        Same('refused', E.Message, '127.0.0.1 refused "nonsense": ' +
          '% Invalid input detected at ''^'' marker.');
    end;
    Same('nothing after it', D.FindPrompt, 'r1#');
    Text := D.SendConfigSet(['interface Gi0/1', 'description to r2'], False);
    Same('stays', D.FindPrompt, 'r1(config-if)#');
    D.SendConfigSet(['hostname edge']);
    Same('new name', D.BasePrompt, 'edge');
    Same('works on', D.SendCommand('show version'), 'Cisco IOS Software, ' +
      'Version 15.8(3)M2'#10'edge uptime is 4 weeks');
    D.ExitEnable;
    Same('disabled', D.FindPrompt, 'edge>');
    { a wrong expectation ends in time }
    T := Now;
    try
      D.SendCommand('show version', 'never', 0.3);
      Holds('timeout', False);
    except
      on EExpectTimeout do
        Holds('timeout', (Now - T) * 86400 < 5);
    end;
    Same('after a timeout', D.SendCommand('slow'), 'one'#10'two');
    { as a TExpecter }
    D.SendLine('enable');
    SameInt('expect', D.Expect(['nothing', 'Pass(word)']), 1);
    D.SendLine('secret');
    D.ExpectExact('edge#');
    try
      for I := 1 to 2 do
        D.SendCommand('reload');
      Holds('closed', False);
    except
      on ENetDeviceError do
        Holds('closed', True);
      on ESshError do
        Holds('closed', True);
    end;
  finally
    D.Free;
  end;
end;

procedure TestErrors;
var
  P: TDeviceParams;

  procedure Refused(const What: string; Wanted: ExceptClass);
  begin
    try
      TNetDevice.Create(P).Free;
      Holds(What, False);
    except
      on E: Exception do
        Same(What, E.ClassName, Wanted.ClassName);
    end;
  end;

var
  D: TNetDevice;
begin
  P := Lab('cisco_ios', 'r1');
  P.Password := 'wrong';
  Refused('wrong password', EDeviceLogin);
  P := Lab('no_such', 'r1');
  Refused('no such kind', ENetDeviceError);
  P := Lab('cisco_ios', 'r1');
  P.HostKeyPolicy := hpReject;
  Refused('unknown key', EBadHostKey);
  P := Lab('cisco_ios', 'r1');
  P.Secret := 'wrong';
  D := TNetDevice.Create(P);
  try
    try
      D.Enable;
      Holds('wrong secret', False);
    except
      on ENetDeviceError do
        Holds('wrong secret', True);
    end;
    Same('still usable', D.FindPrompt, 'r1>');
    try
      D.Commit;
      Holds('no commit', False);
    except
      on ENetDeviceError do
        Holds('no commit', True);
    end;
    D.Disconnect;
    try
      D.SendCommand('show version');
      Holds('disconnected', False);
    except
      on ENetDeviceError do
        Holds('disconnected', True);
    end;
  finally
    D.Free;
  end;
end;

procedure TestTelnet;
var
  P: TDeviceParams;
  D: TNetDevice;
  Thread: TThreadID;
begin
  Thread := BeginThread(@TelnetServer);
  P := Lab('cisco_ios', 'r2');
  P.Protocol := dpTelnet;
  P.Port := TelnetPort;
  D := TNetDevice.Create(P);
  try
    Same('telnet prompt', D.FindPrompt, 'r2#');
    Holds('telnet', D.SendCommand('show version').EndsWith('4 weeks'));
    Holds('telnet config', D.SendConfigSet(['logging buffered 1'])
      .EndsWith(#10'r2#'));
  finally
    D.Free;
  end;
  P.Password := 'wrong';
  try
    TNetDevice.Create(P).Free;
    Holds('telnet refused', False);
  except
    on EDeviceLogin do
      Holds('telnet refused', True);
  end;
  P := Lab('linux', 'x1');
  P.Protocol := dpTelnet;
  P.Port := TelnetPort;
  D := TNetDevice.Create(P);
  try
    Same('telnet linux', D.SendCommand('pwd'), '/home/lab');
  finally
    D.Free;
  end;
  WaitForThreadTerminate(Thread, 0);
  CloseThread(Thread);
end;

function Uptime(Device: TNetDevice; const Host: TNetHost): string;
begin
  if Host.Name = 'odd' then
    raise ENetDeviceError.Create('not here');
  Result := NetDevices.HostData(Host, 'site', '?') + ' ' +
    Device.SendCommand('show version').Split([#10])[1];
end;

procedure TestInventory;
const
  HOSTS = '{"r1": {"hostname": "127.0.0.1", "username": "r1", ' +
    '"platform": "cisco_ios", "groups": ["edge", "lab"]}, ' +
    '"r2": {"hostname": "127.0.0.1", "username": "r2", "password": "lab",' +
    '"groups": ["core"], "data": {"site": "sea", "vlans": [1, 2]}}, ' +
    '"bad": {"hostname": "127.0.0.1", "username": "r3", ' +
    '"password": "no", "platform": "cisco_ios"}}';
  GROUPS = '{"edge": {"data": {"site": "lax", "role": "edge"}}, ' +
    '"lab": {"password": "nothing", "data": {"site": "none", "x": true}}, ' +
    '"core": {"platform": "arista_eos", "groups": ["lab"]}}';
var
  Inv, Part: TInventory;
  R: TNetResults;
  Item: TNetResult;
  I: Integer;
  Text: string;

  function Even(const Host: TNetHost): Boolean;
  begin
    Result := StrToInt(Copy(Host.Name, 2, 2)) mod 2 = 0;
  end;

begin
  Inv := TInventory.Create;
  try
    Inv.Load(Json.JsonParse(HOSTS), Json.JsonParse(GROUPS),
      Json.JsonParse(Format('{"port": %d, "password": "lab", ' +
      '"data": {"domain": "example.net"}}', [Port])));
    SameInt('hosts', Length(Inv.Hosts), 3);
    Same('platform of a group', Inv.Host('r2').Params.DeviceType,
      'arista_eos');
    Same('groups of groups', string.Join(',', Inv.Host('r2').Groups),
      'core,lab');
    SameInt('port of the defaults', Inv.Host('r2').Params.Port, Port);
    Same('password of a group', Inv.Host('r1').Params.Password, 'nothing');
    Same('data of the first group', HostData(Inv.Host('r1'), 'site'),
      'lax');
    Same('data of the host', HostData(Inv.Host('r2'), 'site'), 'sea');
    Same('data list', HostData(Inv.Host('r2'), 'vlans'), '[1, 2]');
    Same('data of a default', HostData(Inv.Host('bad'), 'domain'),
      'example.net');
    Same('no data', HostData(Inv.Host('bad'), 'site', '-'), '-');
    Part := Inv.InGroup('lab');
    SameInt('in group', Length(Part.Hosts), 2);
    Part.Free;
    Part := Inv.WithData('role', 'edge');
    SameInt('with data', Length(Part.Hosts), 1);
    Part.Free;
  finally
    Inv.Free;
  end;

  Inv := TInventory.Create;
  try
    for I := 1 to 8 do
      Inv.Add('h' + IntToStr(I), Lab('cisco_ios', 'r' + IntToStr(I)));
    Inv.Add('odd', Lab('cisco_ios', 'r1'));
    Inv.Workers := 5;
    R := Inv.Run(@Uptime);
    SameInt('results', Length(R), 9);
    for I := 0 to 7 do
      Same('result ' + IntToStr(I), R[I].Output, Format(
        '? r%d uptime is 4 weeks', [I + 1]) + R[I].Error);
    Holds('failed', R[8].Failed);
    Same('error', R[8].ErrorClass + ' ' + R[8].Error,
      'ENetDeviceError not here');
  finally
    Inv.Free;
  end;

  Inv := TInventory.Create;
  try
    for I := 1 to 4 do
      Inv.Add('h' + IntToStr(I), Lab('cisco_ios', 'r' + IntToStr(I)));
    Part := Inv.Filter(@Even);
    SameInt('filter', Length(Part.Hosts), 2);
    R := Part.RunConfig(TStringArray.Create('logging buffered 5'));
    Holds('config', (not R[0].Failed) and
      (Pos('r2(config)#logging buffered 5', R[0].Output) > 0));
    { r4 is not enabled }
    Same('config fails', R[1].ErrorClass, 'ENetDeviceError');
    Part.Workers := 1;
    R := Part.RunCommand('slow');
    for Item in R do
      Same('one after the other', Item.Output, 'one'#10'two');
    R[1].Failed := True;
    R[1].ErrorClass := 'EOops';
    R[1].Error := 'no way';
    Text := NetDevices.ResultsText(R, 'slow');
    Same('results text', Text, 'slow' + StringOfChar('*', 76) + #10'* h2 ' +
      StringOfChar('*', 75) + #10'one'#10'two'#10'^^^^ h2 ' +
      StringOfChar('^', 72) + #10'* h4 : failed ' + StringOfChar('*', 66) +
      #10'EOops: no way'#10'^^^^ h4 ' + StringOfChar('^', 72) + #10);
    Part.Free;
  finally
    Inv.Free;
  end;
end;

procedure TestText;
var
  K: TDeviceKind;
begin
  Same('colours', NetDevices.StripAnsi(#27'[1;31mred'#27'[0m '#27']0;t'#7 +
    'x'#27'(B'#27'=y'#13#10), 'red xy'#13#10);
  Same('half a sequence', NetDevices.StripAnsi('a'#27'[12'), 'a');
  SameInt('kinds', Length(NetDevices.DeviceKindNames), 11);
  K := NetDevices.DeviceKind('cisco_ios');
  K.Name := 'my_switch';
  K.EnableCommand := 'super';
  NetDevices.NewDeviceKind(K);
  Same('new kind', NetDevices.DeviceKind('my_switch').EnableCommand,
    'super');
  SameInt('one more', Length(NetDevices.DeviceKindNames), 12);
end;

var
  Fixed: Integer;
begin
  Server := TFakeServer.Create;
  try
    Server.AddHostKey(SshKeys.GenerateSshKey);
    Fixed := 0;
    if ParamStr(1) = 'serve' then
      Fixed := StrToInt(ParamStr(2));
    Port := Server.Start('127.0.0.1', Fixed);
    TelnetListener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
    TelnetPort := TelnetListener.GetSockName.Port;
    if ParamStr(1) = 'serve' then
    begin
      WriteLn('ssh on ', Port);
      ReadLn;
      Exit;
    end;
    TestText;
    TestGoldens;
    TestIos;
    TestErrors;
    TestTelnet;
    TestInventory;
  finally
    Server.Free;
    TelnetListener.Free;
  end;
  Halt(TestKit.TestFinish);
end.
