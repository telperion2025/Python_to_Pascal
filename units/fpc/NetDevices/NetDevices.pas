unit NetDevices;

{ Logs in to routers, switches and servers over SSH or Telnet, runs commands
  there and changes their configuration, on one device or on many at once.

  In the shape of netmiko 4 (ConnectHandler: find_prompt, send_command,
  send_config_set, enable, commit, save_config) and of nornir 3 (an
  inventory with groups and defaults, tasks run in parallel, print_result).
  The behaviour of the kinds of devices was taken from netmiko (MIT
  license, LICENSE-netmiko.txt); the code is new and rests on PExpect, Ssh
  and Telnetlib.

  How it works: after the login the prompt is learned from an empty line.
  The output of a command ends when that prompt comes again at the start of
  a line and nothing follows it. What the device sends is freed of escape
  sequences and carriage returns before it is looked at.

  Adaptations:
    - TNetDevice is a TExpecter, so Expect, ExpectExact, SendLine, Before
      and After can be used for anything that has no method here.
    - Kinds of devices are records in a table; NewDeviceKind adds others.
    - SendConfigSet raises EConfigRefused if the device answers with an
      error, unless ErrorPattern is empty; netmiko only does so on demand.
    - The key of an SSH server has to be known, or HostKeyPolicy to allow
      others; netmiko accepts every key unless told not to.
    - Tasks are methods or procedures with a device and return text. A
      failure is kept in the result of its host, as in nornir.

  Not ported: TextFSM, TTP and Genie parsing of the output, file transfer
  (Sftp has it), serial lines, proxies, autodetection of the kind; of nornir
  the plugins, the configuration file and the reading of YAML (hosts can be
  read from JSON of the same shape). }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Re, TimeX, Json, SshKeys, Ssh, Telnetlib,
  PExpect;

type
  ENetDeviceError = class(EExpectError);
  { NetmikoAuthenticationException }
  EDeviceLogin = class(ENetDeviceError);
  { ConfigInvalidException }
  EConfigRefused = class(ENetDeviceError);

  { how a kind of device behaves }
  TDeviceKind = record
    Name: string;
    { what a prompt ends with, for a regular expression }
    PromptEnd: string;
    { sent after the login, separated by '|' }
    Prepare: string;
    { '' if the device has no such thing }
    EnableCommand: string;
    { the prompt of a user with all rights ends with this }
    EnableEnd: string;
    ConfigCommand, ConfigExit: string;
    { a regular expression that fits the prompt only while configuring }
    ConfigPrompt: string;
    { the answer if the device asks about changes that are not committed }
    ConfigExitAnswer: string;
    CommitCommand: string;
    { has to be in the answer to a commit, if not empty }
    CommitOk: string;
    SaveCommand: string;
    { what an error looks like in the answer to a configuration command;
      ^ and $ fit each line }
    ErrorPattern: string;
  end;

  TDeviceProtocol = (dpSsh, dpTelnet);

  { what ConnectHandler takes; start with DeviceParams }
  TDeviceParams = record
    DeviceType: string;
    Host: string;
    Port: Integer;                { 0: 22 or 23 }
    User, Password: string;
    { for enable; '' takes the password }
    Secret: string;
    KeyFile: string;
    Protocol: TDeviceProtocol;
    HostKeyPolicy: THostKeyPolicy;
    { '' for ~/.ssh/known_hosts }
    KnownHosts: string;
    { also the old algorithms, for old devices }
    AllowLegacy: Boolean;
    { seconds, for the connection and the login }
    ConnectTimeout: Double;
    { seconds, for the answer to a command }
    ReadTimeout: Double;
  end;

  { a logged in device (ConnectHandler) }
  TNetDevice = class(TExpecter)
  private
    FParams: TDeviceParams;
    FKind: TDeviceKind;
    FClient: TSshClient;
    FChannel: TSshChannel;
    FTelnet: TTelnet;
    FBase, FPrompt: string;
    FPartial: string;             { an escape sequence that is not complete }
    function Clean(const Bytes: string): string;
    function PromptPattern: string;
    { any prompt while configuring: the name may just have changed }
    function ConfigPattern: string;
    function WithoutContext(const Text: string): string;
    procedure LearnPrompt;
    { the talk of leaving the configuration }
    function LeaveConfig: string;
    procedure ConnectSsh;
    procedure ConnectTelnet;
    procedure Prepare;
    procedure Drain;
    { sends a line; the output with echo and next prompt }
    function RunRaw(const Command, ExpectString: string; Seconds: Double):
      string;
  protected
    function ReadSome(Max: Integer; Seconds: Double; out AtEnd: Boolean):
      string; override;
    procedure WriteAll(const Text: string); override;
    function Describe: string; override;
  public
    { connects, logs in and prepares the terminal }
    constructor Create(const Params: TDeviceParams);
    destructor Destroy; override;
    { the whole prompt now, such as 'r1(config)#' }
    function FindPrompt: string;
    { runs a command until the prompt comes back, or ExpectString, a regular
      expression. Seconds: DEFAULT_TIMEOUT takes ReadTimeout }
    function SendCommand(const Command: string;
      const ExpectString: string = ''; Seconds: Double = DEFAULT_TIMEOUT;
      StripPrompt: Boolean = True; StripCommand: Boolean = True): string;
    { for commands that ask back: reads until nothing came for Quiet
      seconds }
    function SendCommandTiming(const Command: string; Quiet: Double = 2;
      StripPrompt: Boolean = True; StripCommand: Boolean = True): string;
    { enters the configuration, sends the lines, and leaves it unless
      ExitConfig is False. The result is all the talk }
    function SendConfigSet(const Commands: array of string;
      ExitConfig: Boolean = True): string;
    { the lines of a file }
    function SendConfigFile(const FileName: string): string;
    { raise ENetDeviceError if it does not work }
    procedure Enable;
    procedure ExitEnable;
    procedure ConfigMode;
    procedure ExitConfigMode;
    function CheckEnableMode: Boolean;
    function CheckConfigMode: Boolean;
    function Commit: string;
    function SaveConfig: string;
    procedure Disconnect;
    { the part of the prompt that stays the same }
    property BasePrompt: string read FBase;
    property Kind: TDeviceKind read FKind;
    property Params: TDeviceParams read FParams;
    { nil over Telnet }
    property Client: TSshClient read FClient;
  end;

  { ---- Many devices ---- }

  TNetHost = record
    Name: string;
    Params: TDeviceParams;
    Groups: TStringArray;
    { anything else that is known about it }
    Keys, Values: TStringArray;
  end;
  TNetHosts = array of TNetHost;

  { runs in a thread of its own; the text is the result }
  TNetTask = function(Device: TNetDevice; const Host: TNetHost): string;
  TNetTaskMethod = function(Device: TNetDevice; const Host: TNetHost):
    string of object;
  { what a host has to be to be taken }
  TNetHostFilter = function(const Host: TNetHost): Boolean is nested;

  TNetResult = record
    Host: string;
    Output: string;
    Failed: Boolean;
    ErrorClass, Error: string;
    Seconds: Double;
  end;
  TNetResults = array of TNetResult;

  { nornir's inventory and runner }
  TInventory = class
  private
    FHosts: TNetHosts;
    FWorkers: Integer;
    function Execute(Task: TNetTask; Method: TNetTaskMethod): TNetResults;
  public
    constructor Create;
    procedure Add(const Host: TNetHost); overload;
    procedure Add(const Name: string; const Params: TDeviceParams;
      const Groups: TStringArray = nil); overload;
    { Hosts, groups and defaults in the shape of nornir's hosts.yaml,
      groups.yaml and defaults.yaml: objects with hostname, port, username,
      password, platform, groups, data. A host comes before its groups,
      the first group before the next, and the defaults last }
    procedure Load(const Hosts: TJsonValue); overload;
    procedure Load(const Hosts, Groups, Defaults: TJsonValue); overload;
    function Host(const Name: string): TNetHost;
    { new objects }
    function InGroup(const Group: string): TInventory;
    function Filter(Wanted: TNetHostFilter): TInventory;
    function WithData(const Key, Value: string): TInventory;
    { connects to every host and runs the task there, Workers at a time;
      the results are in the order of the hosts }
    function Run(Task: TNetTask): TNetResults; overload;
    function Run(Method: TNetTaskMethod): TNetResults; overload;
    function RunCommand(const Command: string): TNetResults;
    function RunConfig(const Commands: TStringArray): TNetResults;
    property Hosts: TNetHosts read FHosts;
    { 20 at first }
    property Workers: Integer read FWorkers write FWorkers;
  end;

function DeviceParams(const DeviceType, Host, User, Password: string):
  TDeviceParams;
{ only the connection and the login; a new object }
function OpenSsh(const Params: TDeviceParams; DefaultPort: Integer = 22):
  TSshClient;
{ raises ENetDeviceError if there is no such kind }
function DeviceKind(const Name: string): TDeviceKind;
function DeviceKindNames: TStringArray;
{ adds a kind, or replaces the one of this name; do so before threads run }
procedure NewDeviceKind(const Kind: TDeviceKind);
{ a value of the data of a host, or Default }
function HostData(const Host: TNetHost; const Key: string;
  const Default: string = ''): string;
{ print_result as text }
function ResultsText(const Results: TNetResults; const Title: string = ''):
  string;
{ without escape sequences of terminals }
function StripAnsi(const Text: string): string;

implementation

const
  IOS_ERRORS = '^% ?(?:Invalid|Incomplete|Ambiguous|Unknown|Error|' +
    'Bad|Unrecognized)[^\n]*|^%[^\n]*(?:[Ii]nvalid|[Rr]ejected)[^\n]*';

var
  Kinds: array of TDeviceKind;

function MakeKind(const Name, PromptEnd, Prepare, EnableCommand,
  ConfigCommand, ConfigExit, ConfigPrompt, SaveCommand,
  ErrorPattern: string): TDeviceKind;
begin
  Result.Name := Name;
  Result.PromptEnd := PromptEnd;
  Result.Prepare := Prepare;
  Result.EnableCommand := EnableCommand;
  Result.EnableEnd := '#';
  Result.ConfigCommand := ConfigCommand;
  Result.ConfigExit := ConfigExit;
  Result.ConfigPrompt := ConfigPrompt;
  Result.ConfigExitAnswer := 'no';
  Result.CommitCommand := '';
  Result.CommitOk := '';
  Result.SaveCommand := SaveCommand;
  Result.ErrorPattern := ErrorPattern;
end;

procedure NewDeviceKind(const Kind: TDeviceKind);
var
  I: Integer;
begin
  for I := 0 to High(Kinds) do
    if Kinds[I].Name = Kind.Name then
    begin
      Kinds[I] := Kind;
      Exit;
    end;
  SetLength(Kinds, Length(Kinds) + 1);
  Kinds[High(Kinds)] := Kind;
end;

procedure StandardKinds;
const
  WIDE = 'terminal width 511|terminal length 0';
var
  K: TDeviceKind;
begin
  NewDeviceKind(MakeKind('generic', '[>#$%]', '', '', '', '', '', '', ''));
  K := MakeKind('cisco_ios', '[>#]', WIDE, 'enable', 'configure terminal',
    'end', '\)#$', 'write memory', IOS_ERRORS);
  NewDeviceKind(K);
  K.Name := 'cisco_xe';
  NewDeviceKind(K);
  K.Name := 'cisco_nxos';
  K.SaveCommand := 'copy running-config startup-config';
  NewDeviceKind(K);
  K := MakeKind('cisco_xr', '[>#]', WIDE, '', 'configure terminal', 'end',
    '\)#$', '', IOS_ERRORS);
  K.CommitCommand := 'commit';
  K.ErrorPattern := K.ErrorPattern + '|^% Failed to commit[^\n]*';
  NewDeviceKind(K);
  K := MakeKind('cisco_asa', '[>#]', 'terminal pager 0', 'enable',
    'configure terminal', 'end', '\)#$', 'write memory',
    '^ERROR:[^\n]*');
  NewDeviceKind(K);
  K := MakeKind('arista_eos', '[>#]', WIDE, 'enable', 'configure terminal',
    'end', '\)#$', 'write memory', IOS_ERRORS);
  NewDeviceKind(K);
  K := MakeKind('hp_procurve', '[>#]', 'terminal width 511|no page',
    'enable', 'configure terminal', 'end', '\)#$', 'write memory',
    '^(?:Invalid|Ambiguous|Incomplete) input[^\n]*');
  NewDeviceKind(K);
  K := MakeKind('juniper_junos', '[%>$#]', 'set cli screen-width 511|' +
    'set cli complete-on-space off|set cli screen-length 0', '',
    'configure', 'exit configuration-mode', '#$', '',
    '^\s*(?:syntax error|unknown command|missing argument|' +
    'invalid value|error:)[^\n]*');
  K.CommitCommand := 'commit';
  K.CommitOk := 'commit complete';
  K.ConfigExitAnswer := 'yes';
  NewDeviceKind(K);
  K := MakeKind('vyos', '[>#$]', 'set terminal width 512|' +
    'set terminal length 0', '', 'configure', 'exit', '#$', 'save',
    '^\s*(?:Configuration path:[^\n]*(?:not valid|is empty)|' +
    'Set failed|Commit failed|Invalid command:)[^\n]*');
  K.CommitCommand := 'commit';
  NewDeviceKind(K);
  K := MakeKind('linux', '[$#]', '', 'sudo -s', '', '', '', '', '');
  NewDeviceKind(K);
end;

function DeviceKind(const Name: string): TDeviceKind;
var
  I: Integer;
begin
  for I := 0 to High(Kinds) do
    if Kinds[I].Name = Name then
      Exit(Kinds[I]);
  raise ENetDeviceError.Create('Unsupported device type: ' + Name +
    '. There are: ' + string.Join(', ', DeviceKindNames));
end;

function DeviceKindNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Kinds));
  for I := 0 to High(Kinds) do
    Result[I] := Kinds[I].Name;
end;

function DeviceParams(const DeviceType, Host, User, Password: string):
  TDeviceParams;
begin
  Result.DeviceType := DeviceType;
  Result.Host := Host;
  Result.Port := 0;
  Result.User := User;
  Result.Password := Password;
  Result.Secret := '';
  Result.KeyFile := '';
  Result.Protocol := dpSsh;
  Result.HostKeyPolicy := hpReject;
  Result.KnownHosts := '';
  Result.AllowLegacy := False;
  Result.ConnectTimeout := 15;
  Result.ReadTimeout := 10;
end;

{ ---- Text of terminals ---- }

{ The length of the escape sequence at P: 0 if there is none, -1 if it is
  not complete }
function EscapeLength(const S: string; P: Integer): Integer;
var
  I: Integer;
begin
  if S[P] <> #27 then
    Exit(0);
  if P = Length(S) then
    Exit(-1);
  case S[P + 1] of
    '[':
      begin
        I := P + 2;
        while (I <= Length(S)) and (S[I] in [' '..'?']) do
          Inc(I);
        if I > Length(S) then
          Exit(-1);
        Result := I - P + 1;
      end;
    ']':
      { a title: until BEL or ESC \ }
      begin
        I := P + 2;
        while (I <= Length(S)) and not (S[I] in [#7, #27]) do
          Inc(I);
        if (I > Length(S)) or ((S[I] = #27) and (I = Length(S))) then
          Exit(-1);
        Result := I - P + 1;
        if S[I] = #27 then
          Inc(Result);
      end;
    '(', ')', '#', ' ':
      if P + 2 > Length(S) then
        Result := -1
      else
        Result := 3;
  else
    Result := 2;
  end;
end;

{ takes out escape sequences and CR; Rest is one that is not complete }
function Plain(const S: string; out Rest: string): string;
var
  I, L, Used: Integer;
begin
  Result := '';
  Rest := '';
  SetLength(Result, Length(S));
  Used := 0;
  I := 1;
  while I <= Length(S) do
  begin
    L := EscapeLength(S, I);
    if L < 0 then
    begin
      Rest := Copy(S, I, MaxInt);
      Break;
    end;
    if L = 0 then
    begin
      if S[I] <> #13 then
      begin
        Inc(Used);
        Result[Used] := S[I];
      end;
      L := 1;
    end;
    Inc(I, L);
  end;
  SetLength(Result, Used);
end;

function StripAnsi(const Text: string): string;
var
  I, L, Start: Integer;
begin
  Result := '';
  I := 1;
  Start := 1;
  while I <= Length(Text) do
  begin
    L := EscapeLength(Text, I);
    if L = 0 then
    begin
      Inc(I);
      Continue;
    end;
    Result := Result + Copy(Text, Start, I - Start);
    if L < 0 then
      I := Length(Text) + 1
    else
      Inc(I, L);
    Start := I;
  end;
  Result := Result + Copy(Text, Start, MaxInt);
end;

function Fits(const Pattern, Text: string; Flags: Integer = 0): Boolean;
var
  M: TReMatch;
begin
  M := Re.ReCompile(Pattern, Flags).Search(Text);
  Result := M <> nil;
  M.Free;
end;

function OpenSsh(const Params: TDeviceParams; DefaultPort: Integer):
  TSshClient;
var
  Port: Integer;
begin
  Port := Params.Port;
  if Port = 0 then
    Port := DefaultPort;
  Result := TSshClient.Create;
  try
    Result.ConnectTimeout := Params.ConnectTimeout;
    Result.AllowLegacy := Params.AllowLegacy;
    Result.MissingHostKeyPolicy := Params.HostKeyPolicy;
    if Params.KnownHosts <> '' then
      Result.LoadHostKeys(Params.KnownHosts)
    else
      Result.LoadSystemHostKeys;
    Result.Connect(Params.Host, Port, Params.User, Params.Password, nil,
      Params.KeyFile);
  except
    on E: ESshAuthError do
    begin
      Result.Free;
      raise EDeviceLogin.Create('Login failed: ' + Params.Host + ': ' +
        E.Message);
    end;
    on E: Exception do
    begin
      Result.Free;
      raise;
    end;
  end;
end;

{ ---- TNetDevice ---- }

constructor TNetDevice.Create(const Params: TDeviceParams);
begin
  inherited Create;
  FParams := Params;
  FKind := DeviceKind(Params.DeviceType);
  { a device gets its lines when it is ready for them }
  DelayBeforeSend := 0;
  Timeout := Params.ConnectTimeout;
  if Params.Protocol = dpSsh then
    ConnectSsh
  else
    ConnectTelnet;
  Prepare;
  Timeout := Params.ReadTimeout;
end;

destructor TNetDevice.Destroy;
begin
  Disconnect;
  inherited Destroy;
end;

procedure TNetDevice.Disconnect;
begin
  FChannel := nil;
  FreeAndNil(FClient);
  FreeAndNil(FTelnet);
end;

function TNetDevice.Describe: string;
begin
  Result := 'device: ' + FParams.Host + ' (' + FKind.Name + ')';
end;

procedure TNetDevice.ConnectSsh;
begin
  FClient := OpenSsh(FParams);
  FChannel := FClient.InvokeShell('vt100', 511, 1000);
end;

procedure TNetDevice.ConnectTelnet;
const
  USER_PROMPT = '(?i)(?:user ?name|login|user)[^\n]*:\s*$';
  PASSWORD_PROMPT = '(?i)password[^\n]*:\s*$';
  REFUSED = '(?i)(?:login (?:incorrect|invalid|failed)|' +
    'authentication failed|bad (?:passwords|secrets)|access denied)';
var
  Port, Tries: Integer;
  UserSent, PasswordSent: Boolean;

  procedure Refuse;
  begin
    raise EDeviceLogin.Create('Login failed: ' + FParams.Host + '. It said: ' +
      Trim(Before + After));
  end;

begin
  Port := FParams.Port;
  if Port = 0 then
    Port := TELNET_PORT;
  LineSep := #13#10;
  FTelnet := TTelnet.Create(FParams.Host, Port, FParams.ConnectTimeout);
  UserSent := False;
  PasswordSent := False;
  for Tries := 1 to 8 do
    case Expect([REFUSED, USER_PROMPT, PASSWORD_PROMPT,
      '(?:^|\n)[^\n]*' + FKind.PromptEnd + '\s*$', EXPECT_EOF,
      EXPECT_TIMEOUT]) of
      1:
        begin
          { it asks again: the first try was wrong }
          if UserSent then
            Refuse;
          UserSent := True;
          SendLine(FParams.User);
        end;
      2:
        begin
          if PasswordSent then
            Refuse;
          PasswordSent := True;
          SendLine(FParams.Password);
        end;
      3: Exit;
      5:
        { some wait for a key }
        if Tries < 3 then
          SendLine
        else
          Refuse;
    else
      Refuse;
    end;
  Refuse;
end;

function TNetDevice.Clean(const Bytes: string): string;
var
  Rest: string;
begin
  Result := Plain(FPartial + Bytes, Rest);
  FPartial := Rest;
end;

function TNetDevice.ReadSome(Max: Integer; Seconds: Double;
  out AtEnd: Boolean): string;
const
  STEP = 60;
var
  Deadline, Left: Double;
  Bytes: string;
begin
  Result := '';
  AtEnd := False;
  Deadline := 0;
  if Seconds <> NO_TIMEOUT then
    Deadline := TimeX.Monotonic + Seconds;
  repeat
    Left := STEP;
    if Seconds <> NO_TIMEOUT then
    begin
      Left := Deadline - TimeX.Monotonic;
      if Left < 0 then
        Left := 0;
      if Left > STEP then
        Left := STEP;
    end;
    Bytes := '';
    if FChannel <> nil then
      try
        Bytes := FChannel.RecvAvailable(Left);
        AtEnd := (Bytes = '') and (FChannel.EofReceived or
          FChannel.Closed);
      except
        on ESshClosed do
          AtEnd := True;
      end
    else if FTelnet <> nil then
      try
        Bytes := FTelnet.ReadVeryEager;
        if (Bytes = '') and (Left > 0) then
          TimeX.PySleep(0.005);
      except
        on EPyEOFError do
          AtEnd := True;
      end
    else
      raise ENetDeviceError.Create('The device is not connected: ' +
        FParams.Host);
    Result := Clean(Bytes);
    if (Result <> '') or AtEnd then
      Exit;
  until (Seconds <> NO_TIMEOUT) and (TimeX.Monotonic >= Deadline);
end;

procedure TNetDevice.WriteAll(const Text: string);
begin
  if FChannel <> nil then
    FChannel.SendAll(Text)
  else if FTelnet <> nil then
    FTelnet.Write(Text)
  else
    raise ENetDeviceError.Create('The device is not connected: ' +
      FParams.Host);
end;

{ forgets what has come so far }
procedure TNetDevice.Drain;
var
  AtEnd: Boolean;
begin
  Buffer := '';
  while ReadSome(MaxRead, 0, AtEnd) <> '' do;
end;

function TNetDevice.PromptPattern: string;
begin
  { a prompt may be followed by nothing but blanks, or be written twice in
    the same line after an empty command }
  Result := '(?:^|\n)[^\n]{0,40}?' + Re.ReEscape(FBase) + '[^\n]{0,80}' +
    FKind.PromptEnd + '[ \t]*$';
end;

function TNetDevice.ConfigPattern: string;
begin
  Result := '(?:^|\n)[^\n]*' + FKind.ConfigPrompt;
  if Result.EndsWith('$') then
    SetLength(Result, Length(Result) - 1);
  Result := Result + '[ \t]*$';
end;

{ takes the lasting part of FPrompt }
procedure TNetDevice.LearnPrompt;
var
  Cut: Integer;
begin
  FBase := FPrompt;
  if Length(FBase) > 1 then
    SetLength(FBase, Length(FBase) - 1);
  Cut := 0;
  if FKind.Name = 'linux' then
    { the directory after the name changes }
    Cut := Pos(':', FBase)
  else if Copy(FBase, Length(FBase), 1) = ')' then
    { still configuring }
    Cut := LastDelimiter('(', FBase);
  if Cut > 1 then
    SetLength(FBase, Cut - 1);
end;

{ The last line, once nothing has come for a moment after it }
function TNetDevice.FindPrompt: string;
var
  Text, More: string;
  AtEnd: Boolean;
  Tries: Integer;
begin
  Drain;
  for Tries := 1 to 3 do
  begin
    SendLine;
    case Expect(['[^\n]*' + FKind.PromptEnd + '[ \t]*$', EXPECT_TIMEOUT],
      Timeout / 3) of
      0:
        begin
          Text := After;
          { there may be more of the same line, or a second prompt }
          repeat
            More := ReadSome(MaxRead, 0.05, AtEnd);
            Text := Text + More;
          until More = '';
          Text := Trim(Copy(Text, LastDelimiter(#10, TrimRight(Text)) + 1,
            MaxInt));
          if Text <> '' then
          begin
            FPrompt := Text;
            Exit(Text);
          end;
        end;
    end;
  end;
  raise ENetDeviceError.Create('Unable to find the prompt of ' +
    FParams.Host + '. It said: ' + Copy(Before, 1, 200));
end;

procedure TNetDevice.Prepare;
var
  Command, More: string;
  AtEnd: Boolean;
begin
  if FChannel <> nil then
  begin
    { the greeting may be long: wait for something like a prompt }
    Expect([FKind.PromptEnd + '\s*$', EXPECT_TIMEOUT], Timeout);
    if MatchIndex = 1 then
      SendLine;
    repeat
      More := ReadSome(MaxRead, 0.1, AtEnd);
    until More = '';
    if AtEnd then
      raise EDeviceLogin.Create('The device closed the connection: ' +
        FParams.Host);
  end;
  FindPrompt;
  LearnPrompt;
  for Command in FKind.Prepare.Split(['|']) do
    if Command <> '' then
      RunRaw(Command, '', Timeout);
end;

function TNetDevice.RunRaw(const Command, ExpectString: string;
  Seconds: Double): string;
var
  Pattern: string;
begin
  Drain;
  Pattern := ExpectString;
  if Pattern = '' then
    Pattern := PromptPattern;
  SendLine(Command);
  if (Expect([Pattern, EXPECT_EOF], Seconds) = 1) then
    raise ENetDeviceError.Create('The device closed the connection after "' +
      Command + '". It said: ' + Copy(Before, 1, 200));
  if ExpectString = '' then
    FPrompt := Trim(After);
  Result := StringReplace(Before + After, #8, '', [rfReplaceAll]);
end;

function WithoutCommand(const Text, Command: string): string;
var
  Line: string;
  Cut: Integer;
begin
  Result := Text;
  if Trim(Command) = '' then
    Exit;
  Cut := Pos(#10, Text);
  if Cut = 0 then
    Cut := Length(Text) + 1;
  Line := Copy(Text, 1, Cut - 1);
  if Pos(Trim(Command), Line) > 0 then
    Result := Copy(Text, Cut + 1, MaxInt);
end;

function WithoutPrompt(const Text, Base: string): string;
var
  Cut: Integer;
begin
  Result := Text;
  Cut := LastDelimiter(#10, Text);
  if Pos(Base, Copy(Text, Cut + 1, MaxInt)) > 0 then
    if Cut > 0 then
      Result := Copy(Text, 1, Cut - 1)
    else
      Result := '';
end;

{ Junos writes a line such as [edit] before its prompt }
function TNetDevice.WithoutContext(const Text: string): string;
var
  Cut: Integer;
begin
  Result := Text;
  if FKind.Name <> 'juniper_junos' then
    Exit;
  Cut := LastDelimiter(#10, TrimRight(Text));
  if Fits('^(?:\[edit.*\]|\{(?:master|backup|primary|secondary|' +
    'line ?card)(?::(?:node)?\d+)?\})\s*$', Copy(Text, Cut + 1, MaxInt)) then
    if Cut > 0 then
      Result := Copy(Text, 1, Cut - 1)
    else
      Result := '';
end;

function TNetDevice.SendCommand(const Command, ExpectString: string;
  Seconds: Double; StripPrompt, StripCommand: Boolean): string;
begin
  Result := RunRaw(Command, ExpectString, Seconds);
  if StripCommand then
    Result := WithoutCommand(Result, Command);
  if StripPrompt then
    Result := WithoutContext(WithoutPrompt(Result, FBase));
end;

function TNetDevice.SendCommandTiming(const Command: string; Quiet: Double;
  StripPrompt, StripCommand: Boolean): string;
var
  Text: string;
  AtEnd: Boolean;
begin
  Drain;
  SendLine(Command);
  Result := '';
  repeat
    Text := ReadSome(MaxRead, Quiet, AtEnd);
    Result := Result + Text;
  until Text = '';
  Result := StringReplace(Result, #8, '', [rfReplaceAll]);
  if StripCommand then
    Result := WithoutCommand(Result, Command);
  if StripPrompt then
    Result := WithoutContext(WithoutPrompt(Result, FBase));
end;

function TNetDevice.CheckEnableMode: Boolean;
begin
  Result := FindPrompt.EndsWith(FKind.EnableEnd);
end;

function TNetDevice.CheckConfigMode: Boolean;
begin
  if FKind.ConfigCommand = '' then
    Exit(False);
  FindPrompt;
  Result := Fits(FKind.ConfigPrompt, FPrompt);
end;

procedure TNetDevice.Enable;
const
  ASKS = '(?i)password[^\n]*:\s*$';
var
  Secret: string;
begin
  if FKind.EnableCommand = '' then
    Exit;
  if CheckEnableMode then
    Exit;
  Secret := FParams.Secret;
  if Secret = '' then
    Secret := FParams.Password;
  Drain;
  SendLine(FKind.EnableCommand);
  if FKind.Name = 'linux' then
  begin
    { root has another prompt }
    if Expect([ASKS, '#\s*$', EXPECT_TIMEOUT]) = 0 then
    begin
      SendLine(Secret);
      Expect(['#\s*$', ASKS, EXPECT_TIMEOUT]);
    end;
    if not CheckEnableMode then
      raise ENetDeviceError.Create('Failed to become root on ' +
        FParams.Host);
    LearnPrompt;
    Exit;
  end;
  if Expect([ASKS, PromptPattern, EXPECT_TIMEOUT]) = 0 then
  begin
    SendLine(Secret);
    if Expect([ASKS, PromptPattern, EXPECT_TIMEOUT]) = 0 then
    begin
      { it asks again: end the questions }
      SendLine;
      if Expect([ASKS, PromptPattern, EXPECT_TIMEOUT]) = 0 then
        SendLine;
    end;
  end;
  if not CheckEnableMode then
    raise ENetDeviceError.Create('Failed to enter enable mode on ' +
      FParams.Host + '. Is the secret right?');
end;

procedure TNetDevice.ExitEnable;
begin
  if (FKind.EnableCommand = '') or not CheckEnableMode then
    Exit;
  if FKind.Name = 'linux' then
  begin
    SendLine('exit');
    Expect(FKind.PromptEnd + '\s*$');
    FindPrompt;
    LearnPrompt;
  end
  else
    RunRaw('disable', '', DEFAULT_TIMEOUT);
  if CheckEnableMode then
    raise ENetDeviceError.Create('Failed to leave enable mode on ' +
      FParams.Host);
end;

procedure TNetDevice.ConfigMode;
begin
  if (FKind.ConfigCommand = '') or CheckConfigMode then
    Exit;
  RunRaw(FKind.ConfigCommand, '', DEFAULT_TIMEOUT);
  if not CheckConfigMode then
    raise ENetDeviceError.Create('Failed to enter configuration mode on ' +
      FParams.Host);
end;

function TNetDevice.LeaveConfig: string;
begin
  Drain;
  SendLine(FKind.ConfigExit);
  Result := '';
  if Expect(['(?i)uncommitted changes[^\n]*[?)\]:]\s*$', PromptPattern]) = 0
  then
  begin
    Result := Before + After;
    SendLine(FKind.ConfigExitAnswer);
    Expect(PromptPattern);
  end;
  Result := Result + Before + After;
  FPrompt := Trim(After);
  if Pos('Cannot exit', Result) > 0 then
    { VyOS }
    Result := Result + RunRaw(FKind.ConfigExit + ' discard', '',
      DEFAULT_TIMEOUT);
  if CheckConfigMode then
    raise ENetDeviceError.Create('Failed to leave configuration mode on ' +
      FParams.Host);
end;

procedure TNetDevice.ExitConfigMode;
begin
  if CheckConfigMode then
    LeaveConfig;
end;

function TNetDevice.SendConfigSet(const Commands: array of string;
  ExitConfig: Boolean): string;
var
  I: Integer;
  Text: string;
  Pattern: TRePattern;
  M: TReMatch;

  procedure Add(const More: string);
  begin
    Result := Result + More;
  end;

begin
  Result := '';
  if FKind.ConfigCommand <> '' then
    if not CheckConfigMode then
    begin
      Add(RunRaw(FKind.ConfigCommand, '', DEFAULT_TIMEOUT));
      if not CheckConfigMode then
        raise ENetDeviceError.Create('Failed to enter configuration mode ' +
          'on ' + FParams.Host + ': ' + Result);
    end;
  Pattern := nil;
  if FKind.ErrorPattern <> '' then
    Pattern := Re.ReCompile(FKind.ErrorPattern, RE_MULTILINE);
  for I := 0 to High(Commands) do
  begin
    if FKind.ConfigCommand = '' then
      Text := RunRaw(Commands[I], '', DEFAULT_TIMEOUT)
    else
      Text := RunRaw(Commands[I], '(?:' + PromptPattern + ')|(?:' +
        ConfigPattern + ')', DEFAULT_TIMEOUT);
    FPrompt := Trim(After);
    if Pos(FBase, FPrompt) = 0 then
      LearnPrompt;
    Add(Text);
    if Pattern = nil then
      Continue;
    M := Pattern.Search(WithoutCommand(Text, Commands[I]));
    if M <> nil then
      try
        Text := Trim(M.Group(0));
        if ExitConfig then
          ExitConfigMode;
        raise EConfigRefused.Create(FParams.Host + ' refused "' +
          Commands[I] + '": ' + Text);
      finally
        M.Free;
      end;
  end;
  if ExitConfig and (FKind.ConfigCommand <> '') then
    Add(LeaveConfig);
end;

function TNetDevice.SendConfigFile(const FileName: string): string;
var
  F: TextFile;
  Line: string;
  Lines: TStringArray;
begin
  Lines := nil;
  AssignFile(F, FileName);
  Reset(F);
  try
    while not Eof(F) do
    begin
      ReadLn(F, Line);
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Line;
    end;
  finally
    CloseFile(F);
  end;
  Result := SendConfigSet(Lines);
end;

function TNetDevice.Commit: string;
begin
  if FKind.CommitCommand = '' then
    raise ENetDeviceError.Create(FKind.Name + ' has no commit');
  ConfigMode;
  { this takes its time }
  Result := RunRaw(FKind.CommitCommand, ConfigPattern, 120);
  if Pos(FBase, Trim(After)) = 0 then
  begin
    FPrompt := Trim(After);
    LearnPrompt;
  end;
  if Fits(FKind.ErrorPattern, Result, RE_MULTILINE) or ((FKind.CommitOk <> '') and
    (Pos(FKind.CommitOk, Result) = 0)) then
    raise EConfigRefused.Create('Commit failed on ' + FParams.Host + ': ' +
      Trim(WithoutPrompt(WithoutCommand(Result, FKind.CommitCommand),
      FBase)));
end;

function TNetDevice.SaveConfig: string;
begin
  if FKind.SaveCommand = '' then
    raise ENetDeviceError.Create(FKind.Name + ' has no command to save');
  if FKind.Name = 'vyos' then
    ConfigMode
  else
    Enable;
  Result := WithoutPrompt(WithoutCommand(RunRaw(FKind.SaveCommand, '', 120),
    FKind.SaveCommand), FBase);
end;

{ ---- Hosts ---- }

function HostData(const Host: TNetHost; const Key, Default: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Host.Keys) do
    if Host.Keys[I] = Key then
      Exit(Host.Values[I]);
  Result := Default;
end;

constructor TInventory.Create;
begin
  inherited Create;
  FWorkers := 20;
end;

procedure TInventory.Add(const Host: TNetHost);
begin
  SetLength(FHosts, Length(FHosts) + 1);
  FHosts[High(FHosts)] := Host;
end;

procedure TInventory.Add(const Name: string; const Params: TDeviceParams;
  const Groups: TStringArray);
var
  H: TNetHost;
begin
  H.Name := Name;
  H.Params := Params;
  H.Groups := Groups;
  H.Keys := nil;
  H.Values := nil;
  Add(H);
end;

function Field(const V: TJsonValue; const Name: string;
  out Found: TJsonValue): Boolean;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Name then
      begin
        Found := V.Values[I];
        Exit(Found.Kind <> jkNull);
      end;
  Found := Json.JsonNull;
  Result := False;
end;

function AsText(const V: TJsonValue): string;
begin
  if V.Kind = jkString then
    Result := V.StringValue
  else
    Result := Json.JsonDump(V);
end;

procedure TInventory.Load(const Hosts, Groups, Defaults: TJsonValue);
var
  H: TNetHost;
  { the host, its groups in order, the defaults }
  Chain: array of TJsonValue;
  I, J: Integer;
  V: TJsonValue;

  procedure AddGroups(const Entry: TJsonValue);
  var
    List, G: TJsonValue;
    K, L: Integer;
    Name: string;
    Known: Boolean;
  begin
    if not Field(Entry, 'groups', List) then
      Exit;
    for K := 0 to High(List.Items) do
    begin
      Name := AsText(List.Items[K]);
      Known := False;
      for L := 0 to High(H.Groups) do
        Known := Known or (H.Groups[L] = Name);
      if Known then
        Continue;
      SetLength(H.Groups, Length(H.Groups) + 1);
      H.Groups[High(H.Groups)] := Name;
      if not Field(Groups, Name, G) then
        Continue;
      SetLength(Chain, Length(Chain) + 1);
      Chain[High(Chain)] := G;
      AddGroups(G);
    end;
  end;

  function First(const Name, Default: string): string;
  var
    K: Integer;
    Found: TJsonValue;
  begin
    for K := 0 to High(Chain) do
      if Field(Chain[K], Name, Found) then
        Exit(AsText(Found));
    Result := Default;
  end;

  procedure AddData(const Data: TJsonValue);
  var
    K: Integer;
  begin
    for K := 0 to High(Data.Keys) do
      if HostData(H, Data.Keys[K], #0) = #0 then
      begin
        SetLength(H.Keys, Length(H.Keys) + 1);
        SetLength(H.Values, Length(H.Keys));
        H.Keys[High(H.Keys)] := Data.Keys[K];
        H.Values[High(H.Keys)] := AsText(Data.Values[K]);
      end;
  end;

begin
  if Hosts.Kind <> jkObject then
    raise ENetDeviceError.Create('The hosts have to be an object');
  for I := 0 to High(Hosts.Keys) do
  begin
    H.Name := Hosts.Keys[I];
    H.Groups := nil;
    H.Keys := nil;
    H.Values := nil;
    Chain := nil;
    SetLength(Chain, 1);
    Chain[0] := Hosts.Values[I];
    AddGroups(Hosts.Values[I]);
    SetLength(Chain, Length(Chain) + 1);
    Chain[High(Chain)] := Defaults;
    H.Params := DeviceParams(First('platform', 'generic'),
      First('hostname', H.Name), First('username', ''),
      First('password', ''));
    H.Params.Port := StrToIntDef(First('port', '0'), 0);
    for J := 0 to High(Chain) do
      if Field(Chain[J], 'data', V) then
        AddData(V);
    Add(H);
  end;
end;

procedure TInventory.Load(const Hosts: TJsonValue);
begin
  Load(Hosts, Json.JsonNull, Json.JsonNull);
end;

function TInventory.Host(const Name: string): TNetHost;
var
  I: Integer;
begin
  for I := 0 to High(FHosts) do
    if FHosts[I].Name = Name then
      Exit(FHosts[I]);
  raise ENetDeviceError.Create('There is no host ' + Name);
end;

function TInventory.Filter(Wanted: TNetHostFilter): TInventory;
var
  I: Integer;
begin
  Result := TInventory.Create;
  Result.FWorkers := FWorkers;
  for I := 0 to High(FHosts) do
    if Wanted(FHosts[I]) then
      Result.Add(FHosts[I]);
end;

function TInventory.InGroup(const Group: string): TInventory;

  function Wanted(const Host: TNetHost): Boolean;
  var
    Name: string;
  begin
    Result := False;
    for Name in Host.Groups do
      Result := Result or (Name = Group);
  end;

begin
  Result := Filter(@Wanted);
end;

function TInventory.WithData(const Key, Value: string): TInventory;

  function Wanted(const Host: TNetHost): Boolean;
  begin
    Result := HostData(Host, Key) = Value;
  end;

begin
  Result := Filter(@Wanted);
end;

{ ---- Running ---- }

type
  TRun = class
    Hosts: TNetHosts;
    Results: TNetResults;
    Task: TNetTask;
    Method: TNetTaskMethod;
    Next: LongInt;
    procedure One(Index: Integer);
    procedure Work;
  end;

  TCommandTask = class
    Command: string;
    Lines: TStringArray;
    function Show(Device: TNetDevice; const Host: TNetHost): string;
    function Configure(Device: TNetDevice; const Host: TNetHost): string;
  end;

function TCommandTask.Show(Device: TNetDevice; const Host: TNetHost): string;
begin
  Result := Device.SendCommand(Command);
end;

function TCommandTask.Configure(Device: TNetDevice; const Host: TNetHost):
  string;
begin
  Result := Device.SendConfigSet(Lines);
end;

procedure TRun.One(Index: Integer);
var
  Device: TNetDevice;
  Start: Double;
begin
  Start := TimeX.Monotonic;
  Results[Index].Host := Hosts[Index].Name;
  Results[Index].Failed := False;
  try
    Device := TNetDevice.Create(Hosts[Index].Params);
    try
      if Assigned(Method) then
        Results[Index].Output := Method(Device, Hosts[Index])
      else
        Results[Index].Output := Task(Device, Hosts[Index]);
    finally
      Device.Free;
    end;
  except
    on E: Exception do
    begin
      Results[Index].Failed := True;
      Results[Index].ErrorClass := E.ClassName;
      Results[Index].Error := E.Message;
    end;
  end;
  Results[Index].Seconds := TimeX.Monotonic - Start;
end;

procedure TRun.Work;
var
  Index: LongInt;
begin
  repeat
    Index := InterlockedIncrement(Next);
    if Index > High(Hosts) then
      Exit;
    One(Index);
  until False;
end;

function WorkThread(Data: Pointer): PtrInt;
begin
  Result := 0;
  TRun(Data).Work;
end;

function TInventory.Execute(Task: TNetTask; Method: TNetTaskMethod):
  TNetResults;
var
  Job: TRun;
  Threads: array of TThreadID;
  I, Count: Integer;
begin
  Job := TRun.Create;
  try
    Job.Hosts := FHosts;
    Job.Task := Task;
    Job.Method := Method;
    Job.Next := -1;
    SetLength(Job.Results, Length(FHosts));
    Count := FWorkers;
    if Count > Length(FHosts) then
      Count := Length(FHosts);
    if Count <= 1 then
      Job.Work
    else
    begin
      Threads := nil;
      SetLength(Threads, Count);
      for I := 0 to Count - 1 do
        Threads[I] := BeginThread(@WorkThread, Job);
      for I := 0 to Count - 1 do
      begin
        WaitForThreadTerminate(Threads[I], 0);
        CloseThread(Threads[I]);
      end;
    end;
    Result := Job.Results;
  finally
    Job.Free;
  end;
end;

function TInventory.Run(Task: TNetTask): TNetResults;
begin
  Result := Execute(Task, nil);
end;

function TInventory.Run(Method: TNetTaskMethod): TNetResults;
begin
  Result := Execute(nil, Method);
end;

function TInventory.RunCommand(const Command: string): TNetResults;
var
  T: TCommandTask;
begin
  T := TCommandTask.Create;
  try
    T.Command := Command;
    Result := Execute(nil, @T.Show);
  finally
    T.Free;
  end;
end;

function TInventory.RunConfig(const Commands: TStringArray): TNetResults;
var
  T: TCommandTask;
begin
  T := TCommandTask.Create;
  try
    T.Lines := Commands;
    Result := Execute(nil, @T.Configure);
  finally
    T.Free;
  end;
end;

function ResultsText(const Results: TNetResults; const Title: string):
  string;
const
  WIDTH = 80;
var
  R: TNetResult;

  procedure Line(const Text: string; Fill: Char);
  var
    Rest: Integer;
  begin
    Rest := WIDTH - Length(Text);
    if Rest < 0 then
      Rest := 0;
    Result := Result + Text + StringOfChar(Fill, Rest) + #10;
  end;

begin
  Result := '';
  if Title <> '' then
    Line(Title, '*');
  for R in Results do
  begin
    if R.Failed then
    begin
      Line('* ' + R.Host + ' : failed ', '*');
      Result := Result + R.ErrorClass + ': ' + TrimRight(R.Error) + #10;
    end
    else
    begin
      Line('* ' + R.Host + ' ', '*');
      Result := Result + TrimRight(R.Output) + #10;
    end;
    Line('^^^^ ' + R.Host + ' ', '^');
  end;
end;

initialization
  StandardKinds;
end.
