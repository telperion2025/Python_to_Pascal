unit Netconf;

{ NETCONF: reading and changing the configuration of network devices as XML,
  over SSH.

  Written from RFC 6241 (operations), 6242 (SSH and framing), 4741 (version
  1.0), 5277 (notifications), 6022 (get-schema) and 6243 (with-defaults). The
  names of the methods follow ncclient 0.7 (manager.connect, get_config,
  edit_config ...), and the requests were compared with those it sends; no
  source of it was translated. Of the additions of vendors, those of Junos
  that ncclient and PyEZ offer are here: command, load_configuration,
  commit_configuration, compare_configuration, rollback and a few facts.

  Usage:
    Conn := TNetconf.Create(NetDevices.DeviceParams('juniper_junos',
      '192.0.2.1', 'user', 'password'));
    Reply := Conn.GetConfig('running', '<system/>');
    WriteLn(Reply.Text('host-name'));
    Reply.Free;

  Notes:
    - Everything is asked and answered in turn, in one thread.
    - Replies are objects that the caller frees. A reply with an error is
      raised as ENetconfError with all that the device said; warnings stay in
      Reply.Errors.
    - A filter that begins with '<' is a subtree, any other text an XPath.
    - Elements in replies have a namespace. Text and Texts of a reply look
      for names in any; for paths of ElemTree see its wildcard for them.
    - The host, the login and the check of the key of the server are those of
      NetDevices; the port is 830 if none is given.

  Not here: call home, TLS transport (RFC 7589), RESTCONF, YANG models,
  devices other than Junos with commands of their own (Rpc sends any). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, TimeX, ElemTree, Ssh, NetDevices;

const
  NETCONF_PORT = 830;
  NC_BASE = 'urn:ietf:params:xml:ns:netconf:base:1.0';
  NC_NOTIFICATION = 'urn:ietf:params:xml:ns:netconf:notification:1.0';
  NC_MONITORING = 'urn:ietf:params:xml:ns:yang:ietf-netconf-monitoring';
  NC_WITH_DEFAULTS =
    'urn:ietf:params:xml:ns:yang:ietf-netconf-with-defaults';
  CAP_BASE_10 = 'urn:ietf:params:netconf:base:1.0';
  CAP_BASE_11 = 'urn:ietf:params:netconf:base:1.1';

type
  { the talk itself failed: closed, late, not understood, not supported }
  ENetconf = class(Exception);

  { one rpc-error }
  TNetconfProblem = record
    { transport, rpc, protocol or application }
    ErrorType: string;
    { such as 'lock-denied' }
    Tag: string;
    { error or warning }
    Severity: string;
    AppTag, Path, Message: string;
    { the XML of error-info }
    Info: string;
  end;
  TNetconfProblems = array of TNetconfProblem;

  { the device refused (RPCError) }
  ENetconfError = class(ENetconf)
  public
    Problems: TNetconfProblems;
    { the first tag }
    Tag: string;
  end;

  { RPCReply }
  TNetconfReply = class
  private
    FXml: string;
    FRoot: TElement;
    FErrors: TNetconfProblems;
    function GetOk: Boolean;
    function GetData: TElement;
    procedure ReadErrors;
  public
    constructor Create(const Xml: string);
    destructor Destroy; override;
    { no rpc-error; an <ok/> is not needed for that }
    property Ok: Boolean read GetOk;
    { errors and warnings }
    property Errors: TNetconfProblems read FErrors;
    property Xml: string read FXml;
    property Root: TElement read FRoot;
    { the data element, or nil; it belongs to the reply }
    property Data: TElement read GetData;
    { the text of the first element with this name, whatever its namespace }
    function Text(const LocalName: string; const Default: string = ''):
      string;
    { of all of them }
    function Texts(const LocalName: string): TStringArray;
  end;

  TNetconfCommit = record
    { undone after Timeout seconds unless confirmed by another commit }
    Confirmed: Boolean;
    Timeout: Integer;             { 0: the 600 of the device }
    { a name under which another session may confirm it }
    Persist, PersistId: string;
  end;

  TNetconfNotification = record
    EventTime: string;
    Xml: string;
  end;

  TJunosFacts = record
    HostName, Model, OsName, OsVersion, SerialNumber: string;
  end;

  { a session (Manager) }
  TNetconf = class
  private
    FClient: TSshClient;
    FChannel: TSshChannel;
    FHost: string;
    FCapabilities: TStringArray;
    FSessionId: string;
    FChunked: Boolean;
    FBuffer: string;
    FTimeout: Double;
    FNextId: Integer;
    FNotifications: array of TNetconfNotification;
    procedure Open(Timeout: Double);
    function MoreBytes(Deadline: Double): Boolean;
    function NextMessage(Deadline: Double): string;
    procedure SendMessage(const Xml: string);
    { True if it was a notification, which is then kept }
    function KeepNotification(const Xml: string): Boolean;
    { for what is only done or refused }
    procedure Done(const Operation: string);
    function Filtered(const Name, Inside, Filter, WithDefaults: string):
      TNetconfReply;
  public
    { connects, logs in and exchanges the hello }
    constructor Create(const Params: TDeviceParams);
    { over a channel whose subsystem runs; it stays with the caller }
    constructor CreateOn(Channel: TSshChannel; Timeout: Double = 30);
    destructor Destroy; override;

    { one operation in XML, with namespaces of its own; the prefix nc is
      that of NETCONF. Raises ENetconfError }
    function Rpc(const Operation: string): TNetconfReply;
    { ':candidate' or ':validate:1.1' for the standard ones, or a whole
      URI without its parameters }
    function HasCapability(const Name: string): Boolean;
    { the value of a parameter of a capability, or '' }
    function CapabilityParameter(const Name, Parameter: string): string;
    procedure NeedCapability(const Name: string);

    { state and configuration }
    function Get(const Filter: string = '';
      const WithDefaults: string = ''): TNetconfReply;
    { running, candidate, startup, or a URL }
    function GetConfig(const Source: string = 'running';
      const Filter: string = ''; const WithDefaults: string = ''):
      TNetconfReply;
    { Config is one or more elements, in a config element or without.
      DefaultOperation: merge, replace, none; TestOption: test-then-set,
      set, test-only; ErrorOption: stop-on-error, continue-on-error,
      rollback-on-error }
    procedure EditConfig(const Config: string; const Target: string =
      'candidate'; const DefaultOperation: string = '';
      const TestOption: string = ''; const ErrorOption: string = '');
    procedure CopyConfig(const Source, Target: string);
    procedure DeleteConfig(const Target: string);
    procedure Lock(const Target: string = 'candidate');
    procedure Unlock(const Target: string = 'candidate');
    { a datastore, a URL, or a config element }
    procedure Validate(const Source: string = 'candidate');
    procedure Commit; overload;
    procedure Commit(const Options: TNetconfCommit); overload;
    procedure CancelCommit(const PersistId: string = '');
    procedure DiscardChanges;
    { the text of a YANG module }
    function GetSchema(const Identifier: string; const Version: string = '';
      const Format: string = ''): string;
    procedure KillSession(const Id: string);
    { says goodbye and disconnects; Destroy does so too }
    procedure CloseSession;

    { notifications (RFC 5277) }
    procedure CreateSubscription(const Stream: string = '';
      const Filter: string = ''; const StartTime: string = '';
      const StopTime: string = '');
    { False if none came in time }
    function TakeNotification(Seconds: Double;
      out Notification: TNetconfNotification): Boolean;

    { Junos }
    { a line of the command line; Format: text, xml or json }
    function Command(const Line: string; const Format: string = 'xml'):
      TNetconfReply;
    function GetConfiguration(const Format: string = 'xml';
      const Filter: string = ''): TNetconfReply;
    { Action: merge, replace, override, update or set, which takes lines of
      set commands; Format: xml, text or json }
    procedure LoadConfiguration(const Config: string;
      const Action: string = 'merge'; const Format: string = 'xml');
    { what would change against an earlier configuration }
    function CompareConfiguration(Rollback: Integer = 0;
      const Format: string = 'text'): string;
    { ConfirmMinutes: undone after that time unless committed again }
    procedure CommitConfiguration(const Comment: string = '';
      CheckOnly: Boolean = False; ConfirmMinutes: Integer = 0;
      Synchronize: Boolean = False);
    procedure Rollback(Number: Integer = 0);
    function Facts: TJunosFacts;

    property ServerCapabilities: TStringArray read FCapabilities;
    property SessionId: string read FSessionId;
    { version 1.1, with messages in chunks }
    property Chunked: Boolean read FChunked;
    { seconds, for each answer }
    property Timeout: Double read FTimeout write FTimeout;
    property Client: TSshClient read FClient;
  end;

{ XML out of texts: <Name Attributes>Inside</Name>. Attributes come as name,
  value, name, value; Inside is XML already }
function Element(const Name: string; const Inside: string = ''): string;
  overload;
function Element(const Name, Inside: string;
  const Attributes: array of string): string; overload;
{ text for use inside of an element }
function Escape(const Text: string): string;

implementation

const
  END_MARK = ']]>]]>';

function Escape(const Text: string): string;
begin
  Result := StringReplace(Text, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
end;

function Element(const Name, Inside: string;
  const Attributes: array of string): string;
var
  I: Integer;
begin
  Result := '<' + Name;
  for I := 0 to Length(Attributes) div 2 - 1 do
    Result := Result + ' ' + Attributes[2 * I] + '="' +
      StringReplace(Escape(Attributes[2 * I + 1]), '"', '&quot;',
      [rfReplaceAll]) + '"';
  if Inside = '' then
    Result := Result + '/>'
  else
    Result := Result + '>' + Inside + '</' + Name + '>';
end;

function Element(const Name, Inside: string): string;
begin
  Result := Element(Name, Inside, []);
end;

{ the name without the namespace }
function LocalName(E: TElement): string;
begin
  Result := Copy(E.Tag, Pos('}', E.Tag) + 1, MaxInt);
end;

{ XML that is put into a request must not break it }
function Fragment(const Xml: string): string;
var
  Cut: SizeInt;
  E: TElement;
begin
  Result := Trim(Xml);
  if Copy(Result, 1, 5) = '<?xml' then
  begin
    Cut := Pos('?>', Result);
    Result := Trim(Copy(Result, Cut + 2, MaxInt));
  end;
  try
    E := ElemTree.FromString(Element('nc:x', Result, ['xmlns:nc', NC_BASE]));
    E.Release;
  except
    on X: Exception do
      raise ENetconf.Create('This is not well-formed XML: ' + X.Message);
  end;
end;

{ the name of a datastore or a URL }
function Place(const Which, Name: string): string;
begin
  if Pos('://', Name) > 0 then
    Result := Element('nc:' + Which, Element('nc:url', Escape(Name)))
  else
    Result := Element('nc:' + Which, Element('nc:' + Name));
end;

function FilterXml(const Name, Filter: string): string;
begin
  if Filter = '' then
    Exit('');
  if TrimLeft(Filter)[1] = '<' then
    Result := Element(Name, Fragment(Filter), ['type', 'subtree'])
  else
    Result := Element(Name, '', ['type', 'xpath', 'select', Filter]);
end;

{ '' or one of the words }
procedure CheckWord(const What, Value: string;
  const Words: array of string);
var
  I: Integer;
begin
  if Value = '' then
    Exit;
  for I := 0 to High(Words) do
    if Words[I] = Value then
      Exit;
  raise ENetconf.Create('Invalid value "' + Value + '" for ' + What);
end;

{ ---- Replies ---- }

constructor TNetconfReply.Create(const Xml: string);
begin
  inherited Create;
  FXml := Xml;
  try
    FRoot := ElemTree.FromString(Xml);
  except
    on E: Exception do
      raise ENetconf.Create('The device sent what is no XML: ' + E.Message);
  end;
  ReadErrors;
end;

destructor TNetconfReply.Destroy;
begin
  if FRoot <> nil then
    FRoot.Release;
  inherited Destroy;
end;

procedure TNetconfReply.ReadErrors;
var
  E, Part: TElement;
  P: TNetconfProblem;
  I: Integer;
  Value: string;
begin
  { Junos also puts them deeper }
  for E in FRoot.FindAll('.//{*}rpc-error') do
  begin
    P := Default(TNetconfProblem);
    P.Severity := 'error';
    for I := 0 to E.Len - 1 do
    begin
      Part := E.ChildAt(I);
      Value := Trim(Part.Text);
      case LocalName(Part) of
        'error-type': P.ErrorType := Value;
        'error-tag': P.Tag := Value;
        'error-severity': P.Severity := Value;
        'error-app-tag': P.AppTag := Value;
        'error-path': P.Path := Value;
        'error-message': P.Message := Value;
        'error-info': P.Info := Trim(ElemTree.ToString(Part));
      end;
    end;
    SetLength(FErrors, Length(FErrors) + 1);
    FErrors[High(FErrors)] := P;
  end;
end;

function TNetconfReply.GetOk: Boolean;
var
  P: TNetconfProblem;
begin
  Result := True;
  for P in FErrors do
    if P.Severity <> 'warning' then
      Exit(False);
end;

function TNetconfReply.GetData: TElement;
begin
  Result := FRoot.Find('{*}data');
end;

function TNetconfReply.Text(const LocalName, Default: string): string;
var
  E: TElement;
begin
  E := FRoot.Find('.//{*}' + LocalName);
  if E = nil then
    Result := Default
  else
    Result := E.Text;
end;

function TNetconfReply.Texts(const LocalName: string): TStringArray;
var
  Found: TElementArray;
  I: Integer;
begin
  Found := FRoot.FindAll('.//{*}' + LocalName);
  Result := nil;
  SetLength(Result, Length(Found));
  for I := 0 to High(Found) do
    Result[I] := Found[I].Text;
end;

{ ---- The session ---- }

constructor TNetconf.Create(const Params: TDeviceParams);
begin
  inherited Create;
  FHost := Params.Host;
  FClient := NetDevices.OpenSsh(Params, NETCONF_PORT);
  FChannel := FClient.Transport.OpenSession;
  FChannel.InvokeSubsystem('netconf');
  FTimeout := Params.ReadTimeout;
  Open(Params.ConnectTimeout);
end;

constructor TNetconf.CreateOn(Channel: TSshChannel; Timeout: Double);
begin
  inherited Create;
  FHost := 'the device';
  FChannel := Channel;
  FTimeout := Timeout;
  Open(Timeout);
end;

destructor TNetconf.Destroy;
begin
  try
    CloseSession;
  except
    { it may be gone already }
    on Exception do ;
  end;
  FClient.Free;
  inherited Destroy;
end;

procedure TNetconf.CloseSession;
begin
  if FChannel = nil then
    Exit;
  try
    if not FChannel.Closed then
      Done(Element('nc:close-session'));
  finally
    FChannel := nil;
    if FClient <> nil then
      FClient.Close;
  end;
end;

procedure TNetconf.Open(Timeout: Double);
var
  Hello: TElement;
  E: TElement;
begin
  SendMessage('<?xml version="1.0" encoding="UTF-8"?>' + Element('nc:hello',
    Element('nc:capabilities', Element('nc:capability', CAP_BASE_10) +
    Element('nc:capability', CAP_BASE_11)), ['xmlns:nc', NC_BASE]));
  try
    Hello := ElemTree.FromString(NextMessage(TimeX.Monotonic + Timeout));
  except
    on E: EParseError do
      raise ENetconf.Create('The device greeted with what is no XML: ' +
        E.Message);
  end;
  try
    if LocalName(Hello) <> 'hello' then
      raise ENetconf.Create('The device did not say hello');
    FSessionId := Trim(Hello.FindText('{*}session-id'));
    for E in Hello.FindAll('.//{*}capability') do
    begin
      SetLength(FCapabilities, Length(FCapabilities) + 1);
      FCapabilities[High(FCapabilities)] := Trim(E.Text);
    end;
  finally
    Hello.Release;
  end;
  FChunked := HasCapability(CAP_BASE_11);
end;

function TNetconf.HasCapability(const Name: string): Boolean;
var
  Item, Plain, Short: string;
  Cut: SizeInt;
  Prefix: string;
begin
  for Item in FCapabilities do
  begin
    Plain := Item;
    Cut := Pos('?', Plain);
    if Cut > 0 then
      SetLength(Plain, Cut - 1);
    if (Plain = Name) or (Item = Name) then
      Exit(True);
    for Prefix in TStringArray.Create('urn:ietf:params:netconf:',
      'urn:ietf:params:xml:ns:netconf:') do
    begin
      if Copy(Plain, 1, Length(Prefix)) <> Prefix then
        Continue;
      { ':candidate:1.0', or ':candidate' for any version }
      Short := Copy(Plain, Length(Prefix), MaxInt);
      if Copy(Short, 1, 12) = ':capability:' then
        Short := Copy(Short, 12, MaxInt);
      if (Short = Name) or (Copy(Short, 1, LastDelimiter(':', Short) - 1) =
        Name) then
        Exit(True);
    end;
  end;
  Result := False;
end;

function TNetconf.CapabilityParameter(const Name, Parameter: string):
  string;
var
  Item, Part: string;
  Cut: SizeInt;
begin
  for Item in FCapabilities do
  begin
    Cut := Pos('?', Item);
    if (Cut = 0) or (Pos(Name, Copy(Item, 1, Cut - 1)) = 0) then
      Continue;
    for Part in Copy(Item, Cut + 1, MaxInt).Replace('&amp;', '&')
      .Split(['&']) do
      if Copy(Part, 1, Length(Parameter) + 1) = Parameter + '=' then
        Exit(Copy(Part, Length(Parameter) + 2, MaxInt));
  end;
  Result := '';
end;

procedure TNetconf.NeedCapability(const Name: string);
begin
  if not HasCapability(Name) then
    raise ENetconf.Create('The device does not support ' + Name);
end;

{ ---- Messages ---- }

procedure TNetconf.SendMessage(const Xml: string);
begin
  if FChannel = nil then
    raise ENetconf.Create('The session is closed');
  if FChunked then
    FChannel.SendAll(#10'#' + IntToStr(Length(Xml)) + #10 + Xml + #10'##'#10)
  else
    FChannel.SendAll(Xml + END_MARK);
end;

{ False if none came in time }
function TNetconf.MoreBytes(Deadline: Double): Boolean;
var
  Left: Double;
  Bytes: string;
begin
  if FChannel = nil then
    raise ENetconf.Create('The session is closed');
  Left := Deadline - TimeX.Monotonic;
  if Left < 0 then
    Left := 0;
  try
    Bytes := FChannel.RecvAvailable(Left);
  except
    on E: ESshClosed do
      raise ENetconf.Create('The device closed the connection');
  end;
  if (Bytes = '') and (FChannel.EofReceived or FChannel.Closed) then
    raise ENetconf.Create('The device closed the session');
  FBuffer := FBuffer + Bytes;
  Result := Bytes <> '';
end;

{ '' if none came in time }
function TNetconf.NextMessage(Deadline: Double): string;
var
  Cut, Searched: SizeInt;
  Size: Int64;

  procedure Late;
  begin
    raise ENetconf.Create('The device stopped within a message');
  end;

  { the character at P, waiting for it }
  function At(P: SizeInt; out C: Char): Boolean;
  begin
    while Length(FBuffer) < P do
      if not MoreBytes(Deadline) then
        Exit(False);
    C := FBuffer[P];
    Result := True;
  end;

  function Need(P: SizeInt): Char;
  begin
    if not At(P, Result) then
      Late;
  end;

  procedure Bad;
  begin
    raise ENetconf.Create('The device broke the framing of RFC 6242');
  end;

var
  C: Char;
  First: Boolean;
begin
  Result := '';
  if not FChunked then
  begin
    Searched := 1;
    repeat
      Cut := Pos(END_MARK, FBuffer, Searched);
      if Cut > 0 then
        Break;
      Searched := Length(FBuffer) - Length(END_MARK) + 1;
      if Searched < 1 then
        Searched := 1;
      if not MoreBytes(Deadline) then
      begin
        if FBuffer <> '' then
          Late;
        Exit('');
      end;
    until False;
    Result := Trim(Copy(FBuffer, 1, Cut - 1));
    Delete(FBuffer, 1, Cut + Length(END_MARK) - 1);
    Exit;
  end;
  { LF # size LF bytes ... LF # # LF }
  First := True;
  repeat
    { only before the first chunk may it be late }
    if not At(1, C) then
    begin
      if First and (FBuffer = '') then
        Exit('');
      Late;
    end;
    if (C <> #10) or (Need(2) <> '#') then
      Bad;
    Cut := 3;
    C := Need(Cut);
    if C = '#' then
    begin
      if First or (Need(4) <> #10) then
        Bad;
      Delete(FBuffer, 1, 4);
      Exit(Trim(Result));
    end;
    Size := 0;
    while C in ['0'..'9'] do
    begin
      Size := Size * 10 + Ord(C) - Ord('0');
      if Size > High(LongWord) then
        Bad;
      Inc(Cut);
      C := Need(Cut);
    end;
    if (C <> #10) or (Size = 0) then
      Bad;
    while Length(FBuffer) < Cut + Size do
      if not MoreBytes(Deadline) then
        Late;
    Result := Result + Copy(FBuffer, Cut + 1, Size);
    Delete(FBuffer, 1, Cut + Size);
    First := False;
  until False;
end;

function TNetconf.KeepNotification(const Xml: string): Boolean;
var
  Root: TElement;
  N: TNetconfNotification;
begin
  if Pos('notification', Copy(Xml, 1, 500)) = 0 then
    Exit(False);
  Root := ElemTree.FromString(Xml);
  try
    Result := LocalName(Root) = 'notification';
    if Result then
    begin
      N.EventTime := Trim(Root.FindText('{*}eventTime'));
      N.Xml := Xml;
      SetLength(FNotifications, Length(FNotifications) + 1);
      FNotifications[High(FNotifications)] := N;
    end;
  finally
    Root.Release;
  end;
end;

function TNetconf.Rpc(const Operation: string): TNetconfReply;
var
  Id, Got, Text: string;
  Deadline: Double;
  E: ENetconfError;
  P: TNetconfProblem;
begin
  Inc(FNextId);
  Id := IntToStr(FNextId);
  SendMessage('<?xml version="1.0" encoding="UTF-8"?>' + Element('nc:rpc',
    Operation, ['xmlns:nc', NC_BASE, 'message-id', Id]));
  Deadline := TimeX.Monotonic + FTimeout;
  repeat
    Text := NextMessage(Deadline);
    if Text = '' then
    begin
      Str(FTimeout: 0: 1, Text);
      raise ENetconf.Create(FHost + ' did not answer within ' + Text +
        ' seconds');
    end;
    if KeepNotification(Text) then
      Continue;
    Result := TNetconfReply.Create(Text);
    Got := Result.Root.Get('message-id');
    if Got = '' then
      Got := Result.Root.Get('{' + NC_BASE + '}message-id');
    { one without a number can only belong to this question }
    if (Got = Id) or (Got = '') then
      Break;
    { an answer that came too late for an earlier question }
    Result.Free;
  until False;
  if Result.Ok then
    Exit;
  Text := '';
  for P in Result.Errors do
  begin
    if P.Severity = 'warning' then
      Continue;
    if Text <> '' then
      Text := Text + '; ';
    if P.Message <> '' then
      Text := Text + P.Message
    else
      Text := Text + P.Tag;
  end;
  E := ENetconfError.Create(Text);
  E.Problems := Result.Errors;
  for P in Result.Errors do
    if (P.Severity <> 'warning') and (E.Tag = '') then
      E.Tag := P.Tag;
  Result.Free;
  raise E;
end;

procedure TNetconf.Done(const Operation: string);
begin
  Rpc(Operation).Free;
end;

{ ---- Operations ---- }

function TNetconf.Filtered(const Name, Inside, Filter,
  WithDefaults: string): TNetconfReply;
var
  Body, Modes: string;
begin
  Body := Inside + FilterXml('nc:filter', Filter);
  if WithDefaults <> '' then
  begin
    NeedCapability(':with-defaults');
    Modes := CapabilityParameter('with-defaults', 'basic-mode') + ',' +
      CapabilityParameter('with-defaults', 'also-supported');
    if Pos(',' + WithDefaults + ',', ',' + Modes + ',') = 0 then
      raise ENetconf.Create('The device knows for with-defaults only: ' +
        Modes);
    Body := Body + Element('with-defaults', Escape(WithDefaults),
      ['xmlns', NC_WITH_DEFAULTS]);
  end;
  Result := Rpc(Element('nc:' + Name, Body));
end;

function TNetconf.Get(const Filter, WithDefaults: string): TNetconfReply;
begin
  Result := Filtered('get', '', Filter, WithDefaults);
end;

function TNetconf.GetConfig(const Source, Filter, WithDefaults: string):
  TNetconfReply;
begin
  if Pos('://', Source) > 0 then
    NeedCapability(':url');
  Result := Filtered('get-config', Place('source', Source), Filter,
    WithDefaults);
end;

{ within a config element, if it is not }
function ConfigXml(const Config: string): string;
var
  E, Child: TElement;
  Wrapped: Boolean;
begin
  Result := Fragment(Config);
  E := ElemTree.FromString(Element('nc:x', Result, ['xmlns:nc', NC_BASE]));
  try
    Wrapped := False;
    if E.Len = 1 then
    begin
      Child := E.ChildAt(0);
      Wrapped := (Child.Tag = 'config') or
        (Child.Tag = '{' + NC_BASE + '}config');
    end;
  finally
    E.Release;
  end;
  if not Wrapped then
    Result := Element('nc:config', Result)
  else if (Copy(Result, 1, 7) = '<config') and Result.EndsWith('</config>')
    then
    { it belongs to NETCONF, also when that was not said }
    Result := '<nc:' + Copy(Result, 2, Length(Result) - 10) +
      '</nc:config>';
end;

procedure TNetconf.EditConfig(const Config, Target, DefaultOperation,
  TestOption, ErrorOption: string);
var
  Body: string;
begin
  if Pos('://', Target) > 0 then
    NeedCapability(':url');
  CheckWord('default-operation', DefaultOperation, ['merge', 'replace',
    'none']);
  CheckWord('test-option', TestOption, ['test-then-set', 'set',
    'test-only']);
  CheckWord('error-option', ErrorOption, ['stop-on-error',
    'continue-on-error', 'rollback-on-error']);
  Body := Place('target', Target);
  if DefaultOperation <> '' then
    Body := Body + Element('nc:default-operation', DefaultOperation);
  if TestOption <> '' then
  begin
    NeedCapability(':validate');
    if TestOption = 'test-only' then
      NeedCapability(':validate:1.1');
    Body := Body + Element('nc:test-option', TestOption);
  end;
  if ErrorOption <> '' then
  begin
    if ErrorOption = 'rollback-on-error' then
      NeedCapability(':rollback-on-error');
    Body := Body + Element('nc:error-option', ErrorOption);
  end;
  Done(Element('nc:edit-config', Body + ConfigXml(Config)));
end;

procedure TNetconf.CopyConfig(const Source, Target: string);
begin
  if (Pos('://', Source) > 0) or (Pos('://', Target) > 0) then
    NeedCapability(':url');
  Done(Element('nc:copy-config', Place('target', Target) + Place('source',
    Source)));
end;

procedure TNetconf.DeleteConfig(const Target: string);
begin
  if Pos('://', Target) > 0 then
    NeedCapability(':url');
  Done(Element('nc:delete-config', Place('target', Target)));
end;

procedure TNetconf.Lock(const Target: string);
begin
  Done(Element('nc:lock', Place('target', Target)));
end;

procedure TNetconf.Unlock(const Target: string);
begin
  Done(Element('nc:unlock', Place('target', Target)));
end;

procedure TNetconf.Validate(const Source: string);
begin
  NeedCapability(':validate');
  if Copy(TrimLeft(Source), 1, 1) = '<' then
    Done(Element('nc:validate', Element('nc:source', ConfigXml(Source))))
  else
    Done(Element('nc:validate', Place('source', Source)));
end;

procedure TNetconf.Commit;
var
  Options: TNetconfCommit;
begin
  Options := Default(TNetconfCommit);
  Commit(Options);
end;

procedure TNetconf.Commit(const Options: TNetconfCommit);
var
  Body: string;
begin
  NeedCapability(':candidate');
  if (Options.Persist <> '') and (Options.PersistId <> '') then
    raise ENetconf.Create('Persist and PersistId exclude each other');
  Body := '';
  if Options.Confirmed then
  begin
    NeedCapability(':confirmed-commit');
    Body := Element('nc:confirmed');
    if Options.Timeout > 0 then
      Body := Body + Element('nc:confirm-timeout',
        IntToStr(Options.Timeout));
    if Options.Persist <> '' then
      Body := Body + Element('nc:persist', Escape(Options.Persist));
  end;
  if Options.PersistId <> '' then
    Body := Body + Element('nc:persist-id', Escape(Options.PersistId));
  Done(Element('nc:commit', Body));
end;

procedure TNetconf.CancelCommit(const PersistId: string);
var
  Body: string;
begin
  NeedCapability(':candidate');
  NeedCapability(':confirmed-commit');
  Body := '';
  if PersistId <> '' then
    Body := Element('nc:persist-id', Escape(PersistId));
  Done(Element('nc:cancel-commit', Body));
end;

procedure TNetconf.DiscardChanges;
begin
  NeedCapability(':candidate');
  Done(Element('nc:discard-changes'));
end;

function TNetconf.GetSchema(const Identifier, Version, Format: string):
  string;
var
  Body: string;
  Reply: TNetconfReply;
begin
  Body := Element('identifier', Escape(Identifier));
  if Version <> '' then
    Body := Body + Element('version', Escape(Version));
  if Format <> '' then
    Body := Body + Element('format', Escape(Format));
  Reply := Rpc(Element('get-schema', Body, ['xmlns', NC_MONITORING]));
  try
    Result := Reply.Text('data');
  finally
    Reply.Free;
  end;
end;

procedure TNetconf.KillSession(const Id: string);
begin
  Done(Element('nc:kill-session', Element('nc:session-id', Escape(Id))));
end;

{ ---- Notifications ---- }

procedure TNetconf.CreateSubscription(const Stream, Filter, StartTime,
  StopTime: string);
var
  Body: string;
begin
  NeedCapability(':notification');
  if (StopTime <> '') and (StartTime = '') then
    raise ENetconf.Create('StopTime needs a StartTime');
  Body := FilterXml('nc:filter', Filter);
  if Stream <> '' then
    Body := Body + Element('stream', Escape(Stream));
  if StartTime <> '' then
    Body := Body + Element('startTime', Escape(StartTime));
  if StopTime <> '' then
    Body := Body + Element('stopTime', Escape(StopTime));
  Done(Element('create-subscription', Body, ['xmlns', NC_NOTIFICATION]));
end;

function TNetconf.TakeNotification(Seconds: Double;
  out Notification: TNetconfNotification): Boolean;
var
  Deadline: Double;
  Text: string;
  I: Integer;
begin
  Deadline := TimeX.Monotonic + Seconds;
  Notification.EventTime := '';
  Notification.Xml := '';
  while FNotifications = nil do
  begin
    Text := NextMessage(Deadline);
    if Text = '' then
      Exit(False);
    KeepNotification(Text);
  end;
  Notification := FNotifications[0];
  for I := 1 to High(FNotifications) do
    FNotifications[I - 1] := FNotifications[I];
  SetLength(FNotifications, Length(FNotifications) - 1);
  Result := True;
end;

{ ---- Junos ---- }

function TNetconf.Command(const Line, Format: string): TNetconfReply;
begin
  Result := Rpc(Element('nc:command', Escape(Line), ['format', Format]));
end;

function TNetconf.GetConfiguration(const Format, Filter: string):
  TNetconfReply;
var
  Body: string;
begin
  Body := '';
  if Filter <> '' then
    Body := Fragment(Filter);
  Result := Rpc(Element('nc:get-configuration', Body, ['format', Format]));
end;

procedure TNetconf.LoadConfiguration(const Config, Action, Format: string);
var
  Body, Kind: string;
begin
  CheckWord('action', Action, ['merge', 'replace', 'override', 'update',
    'set']);
  CheckWord('format', Format, ['xml', 'text', 'json']);
  Kind := Format;
  if Action = 'set' then
  begin
    Kind := 'text';
    Body := Element('nc:configuration-set', Escape(Config));
  end
  else if Kind = 'xml' then
    Body := Element('nc:configuration', Fragment(Config))
  else if Kind = 'json' then
    Body := Element('nc:configuration-json', Escape(Config))
  else
    Body := Element('nc:configuration-text', Escape(Config));
  Done(Element('nc:load-configuration', Body, ['action', Action, 'format',
    Kind]));
end;

function TNetconf.CompareConfiguration(Rollback: Integer;
  const Format: string): string;
var
  Reply: TNetconfReply;
begin
  Reply := Rpc(Element('nc:get-configuration', '', ['compare', 'rollback',
    'format', Format, 'rollback', IntToStr(Rollback)]));
  try
    Result := Reply.Text('configuration-output');
  finally
    Reply.Free;
  end;
end;

procedure TNetconf.CommitConfiguration(const Comment: string;
  CheckOnly: Boolean; ConfirmMinutes: Integer; Synchronize: Boolean);
var
  Body: string;
begin
  NeedCapability(':candidate');
  Body := '';
  if ConfirmMinutes > 0 then
  begin
    NeedCapability(':confirmed-commit');
    Body := Element('confirmed') + Element('confirm-timeout',
      IntToStr(ConfirmMinutes));
  end;
  if Comment <> '' then
    Body := Body + Element('log', Escape(Comment));
  if Synchronize then
    Body := Body + Element('synchronize');
  if CheckOnly then
    Body := Body + Element('check');
  Done(Element('commit-configuration', Body));
end;

procedure TNetconf.Rollback(Number: Integer);
begin
  Done(Element('nc:load-configuration', '', ['rollback',
    IntToStr(Number)]));
end;

function TNetconf.Facts: TJunosFacts;
var
  Reply: TNetconfReply;
begin
  Reply := Rpc(Element('nc:get-system-information'));
  try
    Result.HostName := Trim(Reply.Text('host-name'));
    Result.Model := Trim(Reply.Text('hardware-model'));
    Result.OsName := Trim(Reply.Text('os-name'));
    Result.OsVersion := Trim(Reply.Text('os-version'));
    Result.SerialNumber := Trim(Reply.Text('serial-number'));
  finally
    Reply.Free;
  end;
end;

end.
