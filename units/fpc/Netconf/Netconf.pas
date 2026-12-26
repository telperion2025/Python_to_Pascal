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
  { ends a message in NETCONF 1.0. It cannot occur in well-formed XML }
  END_MARK = ']]>]]>';

{ & first, or the entities of the other two would be escaped again }
function Escape(const Text: string): string;
begin
  Result := StringReplace(Text, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
end;

{ an element as text; Attributes has names and values in turn, and Inside is
  XML already }
function Element(const Name, Inside: string;
  const Attributes: array of string): string;
var
  I: Integer;
begin
  Result := '<' + Name;
  for I := 0 to Length(Attributes) div 2 - 1 do
    { quotes are escaped only here, since attributes stand between them }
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
  { a declaration may only stand at the very start of a document, so it is cut
    off }
  Result := Trim(Xml);
  if Copy(Result, 1, 5) = '<?xml' then
  begin
    Cut := Pos('?>', Result);
    Result := Trim(Copy(Result, Cut + 2, MaxInt));
  end;
  { parsed within an element of its own, with the prefix nc declared as in the
    request. Text such as </nc:config> would end up outside and is refused }
  try
    E := ElemTree.FromString(Element('nc:x', Result, ['xmlns:nc', NC_BASE]));
    E.Release;
  except
    on X: Exception do
      raise ENetconf.Create('This is not well-formed XML: ' + X.Message);
  end;
end;

{ <nc:target><nc:running/></nc:target>, or a url element }
{ the name of a datastore or a URL }
function Place(const Which, Name: string): string;
begin
  if Pos('://', Name) > 0 then
    Result := Element('nc:' + Which, Element('nc:url', Escape(Name)))
  else
    Result := Element('nc:' + Which, Element('nc:' + Name));
end;

{ a filter that starts with < is a subtree, any other text is XPath }
function FilterXml(const Name, Filter: string): string;
begin
  if Filter = '' then
    Exit('');
  if TrimLeft(Filter)[1] = '<' then
    Result := Element(Name, Fragment(Filter), ['type', 'subtree'])
  else
    Result := Element(Name, '', ['type', 'xpath', 'select', Filter]);
end;

{ checked here, as a device often answers a wrong word with a vague error }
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

{ parses the answer of a device }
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
  { errors are only collected here; Rpc decides what to raise }
  ReadErrors;
end;

destructor TNetconfReply.Destroy;
begin
  if FRoot <> nil then
    FRoot.Release;
  inherited Destroy;
end;

{ the list of the rpc-error elements, RFC 6241, 4.3 }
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
    { the severity if none is given }
    P.Severity := 'error';
    for I := 0 to E.Len - 1 do
    begin
      { the parts come in any order }
      Part := E.ChildAt(I);
      Value := Trim(Part.Text);
      case LocalName(Part) of
        'error-type': P.ErrorType := Value;
        'error-tag': P.Tag := Value;
        'error-severity': P.Severity := Value;
        'error-app-tag': P.AppTag := Value;
        'error-path': P.Path := Value;
        'error-message': P.Message := Value;
        { XML of its own, kept as text }
        'error-info': P.Info := Trim(ElemTree.ToString(Part));
      end;
    end;
    SetLength(FErrors, Length(FErrors) + 1);
    FErrors[High(FErrors)] := P;
  end;
end;

{ warnings do not make an answer a failure }
function TNetconfReply.GetOk: Boolean;
var
  P: TNetconfProblem;
begin
  Result := True;
  for P in FErrors do
    if P.Severity <> 'warning' then
      Exit(False);
end;

{ nil if the answer has no data, only ok }
function TNetconfReply.GetData: TElement;
begin
  Result := FRoot.Find('{*}data');
end;

{ the text of the first element with this name, at any depth }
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

{ the texts of all of them }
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

{ connects and logs in as for a device, then opens the subsystem }
constructor TNetconf.Create(const Params: TDeviceParams);
begin
  inherited Create;
  FHost := Params.Host;
  { port 830 unless the parameters say otherwise }
  FClient := NetDevices.OpenSsh(Params, NETCONF_PORT);
  FChannel := FClient.Transport.OpenSession;
  FChannel.InvokeSubsystem('netconf');
  FTimeout := Params.ReadTimeout;
  Open(Params.ConnectTimeout);
end;

{ on a channel that the caller has; the connection is not closed at the end }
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

{ asks for the end politely, then closes }
procedure TNetconf.CloseSession;
begin
  if FChannel = nil then
    Exit;
  try
    if not FChannel.Closed then
      { a destructor calls this too and ignores errors }
      Done(Element('nc:close-session'));
  finally
    { also after an error, so that a second call does nothing }
    FChannel := nil;
    if FClient <> nil then
      FClient.Close;
  end;
end;

{ the greeting, which both sides send at once }
procedure TNetconf.Open(Timeout: Double);
var
  Hello: TElement;
  E: TElement;
begin
  { hello is always framed in the old way, whatever is agreed on after it }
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
    { the session number, needed by others to kill this session }
    FSessionId := Trim(Hello.FindText('{*}session-id'));
    { what the device can do, as URIs }
    for E in Hello.FindAll('.//{*}capability') do
    begin
      SetLength(FCapabilities, Length(FCapabilities) + 1);
      FCapabilities[High(FCapabilities)] := Trim(E.Text);
    end;
  finally
    Hello.Release;
  end;
  { chunks if both sides have base:1.1; ours was offered above }
  FChunked := HasCapability(CAP_BASE_11);
end;

{ takes the whole URI, one without its parameters, or the short form of RFC
  6241 such as :candidate }
function TNetconf.HasCapability(const Name: string): Boolean;
var
  Item, Plain, Short: string;
  Cut: SizeInt;
  Prefix: string;
begin
  for Item in FCapabilities do
  begin
    Plain := Item;
    { parameters such as ?module=... are not part of the name }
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
      { from the colon on: the last character of the prefix }
      Short := Copy(Plain, Length(Prefix), MaxInt);
      { urn:ietf:params:netconf:capability:candidate:1.0 becomes
        :candidate:1.0 }
      if Copy(Short, 1, 12) = ':capability:' then
        Short := Copy(Short, 12, MaxInt);
      { without the version, which is after the last colon }
      if (Short = Name) or (Copy(Short, 1, LastDelimiter(':', Short) - 1) =
        Name) then
        Exit(True);
    end;
  end;
  Result := False;
end;

{ the value of a parameter in a capability, such as basic-mode; '' if there is
  none }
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
    { the URI comes out of XML, but some devices escape it twice }
    for Part in Copy(Item, Cut + 1, MaxInt).Replace('&amp;', '&')
      .Split(['&']) do
      if Copy(Part, 1, Length(Parameter) + 1) = Parameter + '=' then
        Exit(Copy(Part, Length(Parameter) + 2, MaxInt));
  end;
  Result := '';
end;

{ an error here is clearer than what a device answers to an unknown element }
procedure TNetconf.NeedCapability(const Name: string);
begin
  if not HasCapability(Name) then
    raise ENetconf.Create('The device does not support ' + Name);
end;

{ ---- Messages ---- }

{ sends one message in the framing that was agreed on }
procedure TNetconf.SendMessage(const Xml: string);
begin
  if FChannel = nil then
    raise ENetconf.Create('The session is closed');
  { LF # size LF, the data, and LF # # LF as the end; the size is in bytes }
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
    { one wait of at most Left seconds }
    Bytes := FChannel.RecvAvailable(Left);
  except
    on E: ESshClosed do
      raise ENetconf.Create('The device closed the connection');
  end;
  { nothing came and nothing will }
  if (Bytes = '') and (FChannel.EofReceived or FChannel.Closed) then
    raise ENetconf.Create('The device closed the session');
  FBuffer := FBuffer + Bytes;
  Result := Bytes <> '';
end;

{ the next whole message in either framing }
{ '' if none came in time }
function TNetconf.NextMessage(Deadline: Double): string;
var
  Cut, Searched: SizeInt;
  Size: Int64;

  { half a message: the session cannot be used any further }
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

  { a character in the middle of a message, which has to come }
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
  { the old framing: all until the end mark }
  if not FChunked then
  begin
    Searched := 1;
    repeat
      Cut := Pos(END_MARK, FBuffer, Searched);
      if Cut > 0 then
        Break;
      { the mark may have been cut, so the next search starts a few characters
        before the end }
      Searched := Length(FBuffer) - Length(END_MARK) + 1;
      if Searched < 1 then
        Searched := 1;
      if not MoreBytes(Deadline) then
      begin
        { with an empty buffer there was simply no message }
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
    { the size starts at the third character }
    Cut := 3;
    C := Need(Cut);
    { ## is the end; there must have been a chunk before it }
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
      { RFC 6242 allows 4294967295 at most }
      if Size > High(LongWord) then
        Bad;
      Inc(Cut);
      C := Need(Cut);
    end;
    { a size of 0 is not allowed }
    if (C <> #10) or (Size = 0) then
      Bad;
    { the data are after the LF at Cut }
    while Length(FBuffer) < Cut + Size do
      if not MoreBytes(Deadline) then
        Late;
    { a message may come in many chunks, cut anywhere }
    Result := Result + Copy(FBuffer, Cut + 1, Size);
    Delete(FBuffer, 1, Cut + Size);
    First := False;
  until False;
end;

{ puts a notification into the queue; False if it is something else }
function TNetconf.KeepNotification(const Xml: string): Boolean;
var
  Root: TElement;
  N: TNetconfNotification;
begin
  { a cheap look first, so that a long answer is not parsed twice }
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

{ one question and its answer. Raises if the answer has errors }
function TNetconf.Rpc(const Operation: string): TNetconfReply;
var
  Id, Got, Text: string;
  Deadline: Double;
  E: ENetconfError;
  P: TNetconfProblem;
begin
  { each question has a number, which the answer repeats }
  Inc(FNextId);
  Id := IntToStr(FNextId);
  SendMessage('<?xml version="1.0" encoding="UTF-8"?>' + Element('nc:rpc',
    Operation, ['xmlns:nc', NC_BASE, 'message-id', Id]));
  { one deadline for all that comes, notifications included }
  Deadline := TimeX.Monotonic + FTimeout;
  repeat
    Text := NextMessage(Deadline);
    if Text = '' then
    begin
      Str(FTimeout: 0: 1, Text);
      raise ENetconf.Create(FHost + ' did not answer within ' + Text +
        ' seconds');
    end;
    { notifications can come between a question and its answer }
    if KeepNotification(Text) then
      Continue;
    Result := TNetconfReply.Create(Text);
    Got := Result.Root.Get('message-id');
    { some devices put the attribute into the namespace }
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
  { all errors in one text, while the exception has the list as well }
  Text := '';
  for P in Result.Errors do
  begin
    if P.Severity = 'warning' then
      Continue;
    if Text <> '' then
      Text := Text + '; ';
    { a message is optional, the tag is not }
    if P.Message <> '' then
      Text := Text + P.Message
    else
      Text := Text + P.Tag;
  end;
  E := ENetconfError.Create(Text);
  E.Problems := Result.Errors;
  { the tag of the first real error }
  for P in Result.Errors do
    if (P.Severity <> 'warning') and (E.Tag = '') then
      E.Tag := P.Tag;
  Result.Free;
  { the caller frees the answer only if there was no exception }
  raise E;
end;

{ for operations that answer only with ok }
procedure TNetconf.Done(const Operation: string);
begin
  Rpc(Operation).Free;
end;

{ ---- Operations ---- }

{ get and get-config, which share the filter and the treatment of default
  values, RFC 6243 }
function TNetconf.Filtered(const Name, Inside, Filter,
  WithDefaults: string): TNetconfReply;
var
  Body, Modes: string;
begin
  Body := Inside + FilterXml('nc:filter', Filter);
  if WithDefaults <> '' then
  begin
    NeedCapability(':with-defaults');
    { the mode that is always there, and those that can be asked for }
    Modes := CapabilityParameter('with-defaults', 'basic-mode') + ',' +
      CapabilityParameter('with-defaults', 'also-supported');
    { with commas around, so that report-all does not fit report-all-tagged }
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

{ Source is a datastore such as running, or a URL }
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
    { exactly one element, called config, in the namespace or in none }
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

{ changes a datastore; an empty option leaves the choice to the device }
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
    { test-only came with version 1.1 }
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
  { target and options come before the config, in the order of the schema }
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

{ nobody else can change it until Unlock or the end of the session }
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
  { a configuration as text, or the name of a datastore }
  if Copy(TrimLeft(Source), 1, 1) = '<' then
    Done(Element('nc:validate', Element('nc:source', ConfigXml(Source))))
  else
    Done(Element('nc:validate', Place('source', Source)));
end;

{ a plain commit, with none of the options }
procedure TNetconf.Commit;
var
  Options: TNetconfCommit;
begin
  Options := Default(TNetconfCommit);
  Commit(Options);
end;

{ a confirmed commit is undone unless a second one follows in time; that
  protects against locking oneself out }
procedure TNetconf.Commit(const Options: TNetconfCommit);
var
  Body: string;
begin
  NeedCapability(':candidate');
  { Persist starts a commit that another session can confirm, PersistId is
    that confirmation }
  if (Options.Persist <> '') and (Options.PersistId <> '') then
    raise ENetconf.Create('Persist and PersistId exclude each other');
  Body := '';
  if Options.Confirmed then
  begin
    NeedCapability(':confirmed-commit');
    Body := Element('nc:confirmed');
    { seconds; the device takes 600 if none is given }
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

{ the candidate becomes a copy of the running configuration again }
procedure TNetconf.DiscardChanges;
begin
  NeedCapability(':candidate');
  Done(Element('nc:discard-changes'));
end;

{ a YANG module of the device, RFC 6022 }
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
    { the text of the module }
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

{ asks for events, RFC 5277; from here on they come by themselves }
procedure TNetconf.CreateSubscription(const Stream, Filter, StartTime,
  StopTime: string);
var
  Body: string;
begin
  NeedCapability(':notification');
  { a stop makes sense only for a replay of old events }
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

{ the oldest event, waiting for one if there is none; False if none came in
  time }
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
  { an answer that nobody waits for any more is dropped by KeepNotification }
  while FNotifications = nil do
  begin
    Text := NextMessage(Deadline);
    if Text = '' then
      Exit(False);
    KeepNotification(Text);
  end;
  Notification := FNotifications[0];
  { the queue moves up }
  for I := 1 to High(FNotifications) do
    FNotifications[I - 1] := FNotifications[I];
  SetLength(FNotifications, Length(FNotifications) - 1);
  Result := True;
end;

{ ---- Junos ---- }

{ operations that only Junos has, in the manner of ncclient and PyEZ. This one
  is a command of the command line }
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
  { set commands are always text, whatever Format says }
  if Action = 'set' then
  begin
    Kind := 'text';
    Body := Element('nc:configuration-set', Escape(Config));
  end
  else if Kind = 'xml' then
    { XML goes in as elements, the other formats as escaped text }
    Body := Element('nc:configuration', Fragment(Config))
  else if Kind = 'json' then
    Body := Element('nc:configuration-json', Escape(Config))
  else
    Body := Element('nc:configuration-text', Escape(Config));
  Done(Element('nc:load-configuration', Body, ['action', Action, 'format',
    Kind]));
end;

{ the difference between the candidate and an earlier configuration, as show |
  compare writes it }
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
  { undone after so many minutes unless a commit follows }
  if ConfirmMinutes > 0 then
  begin
    NeedCapability(':confirmed-commit');
    Body := Element('confirmed') + Element('confirm-timeout',
      IntToStr(ConfirmMinutes));
  end;
  if Comment <> '' then
    Body := Body + Element('log', Escape(Comment));
  { on both routing engines }
  if Synchronize then
    Body := Body + Element('synchronize');
  { only checks, without taking it into use }
  if CheckOnly then
    Body := Body + Element('check');
  Done(Element('commit-configuration', Body));
end;

{ loads an earlier configuration into the candidate; it still needs a commit }
procedure TNetconf.Rollback(Number: Integer);
begin
  Done(Element('nc:load-configuration', '', ['rollback',
    IntToStr(Number)]));
end;

{ what the device says about itself }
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
