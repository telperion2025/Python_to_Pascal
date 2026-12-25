program test_Netconf;

{ Console test runner for Netconf. The device is played by this program over
  the loopback. "test_Netconf serve PORT" serves it for other programs and
  prints what they ask; with that the requests of ncclient were recorded
  (src/netconf_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, TestKit, ElemTree, SshKeys, Ssh, NetDevices, Netconf;

{$I netconf_goldens.inc}

type
  { the user says what the device does: 'old' speaks 1.0 only, 'odd' sends
    small pieces, 'rude' breaks the rules }
  TFakeServer = class(TSshServer)
  public
    function CheckPassword(const User, Password: string): Boolean; override;
    function HasSubsystem(const Name: string): Boolean; override;
    function Subsystem(Channel: TSshChannel; const Name: string): Integer;
      override;
  end;

var
  Server: TFakeServer;
  Port: Integer;
  { the last request, see Plain }
  Asked: string;
  Printing: Boolean;

procedure Same(const What, Got, Want: string);
begin
  TestKit.CheckStr(Want, Got, What);
end;

procedure Holds(const What: string; Cond: Boolean);
begin
  TestKit.Check(Cond, What);
end;

{ an element in one form, however it was written; without the message-id }
function Plain(E: TElement): string;
var
  I: Integer;
  Names: TStringArray;
  Name: string;
begin
  Result := E.Tag;
  Names := E.Keys;
  for Name in Names do
    if Name <> 'message-id' then
      Result := Result + ' ' + Name + '=' + E.Get(Name);
  Result := Result + '[' + Trim(E.Text);
  for I := 0 to E.Len - 1 do
    Result := Result + Plain(E.ChildAt(I));
  Result := Result + ']';
end;

{ ---- The device ---- }

function TFakeServer.CheckPassword(const User, Password: string): Boolean;
begin
  Result := Password = 'lab';
end;

function TFakeServer.HasSubsystem(const Name: string): Boolean;
begin
  Result := Name = 'netconf';
end;

function Capabilities(Old: Boolean): string;
const
  STANDARD = 'urn:ietf:params:netconf:capability:';
var
  Name: string;
begin
  Result := '<capability>urn:ietf:params:netconf:base:1.0</capability>';
  if not Old then
    Result := Result +
      '<capability>urn:ietf:params:netconf:base:1.1</capability>';
  for Name in TStringArray.Create('candidate:1.0', 'confirmed-commit:1.1',
    'validate:1.1', 'rollback-on-error:1.0', 'url:1.0?scheme=file',
    'xpath:1.0', 'notification:1.0',
    'with-defaults:1.0?basic-mode=explicit&amp;also-supported=trim') do
    Result := Result + '<capability>' + STANDARD + Name + '</capability>';
  Result := Result + '<capability>http://example.com/x?module=x&amp;' +
    'revision=2020-01-01</capability>';
end;

function Problem(const Tag, Severity, Message: string): string;
begin
  Result := '<rpc-error><error-type>protocol</error-type><error-tag>' + Tag +
    '</error-tag><error-severity>' + Severity + '</error-severity>' +
    '<error-app-tag>7</error-app-tag><error-path>/a/b</error-path>' +
    '<error-message xml:lang="en">'#10 + Message + #10'</error-message>' +
    '<error-info><session-id>9</session-id></error-info></rpc-error>';
end;

{ what is inside of the reply }
function Answer(Request: TElement; var Locked: Boolean): string;
const
  X = '<top xmlns="http://example.com/x">';
var
  Name, Mark: string;
begin
  Name := Copy(Request.Tag, Pos('}', Request.Tag) + 1, MaxInt);
  case Name of
    'get-config', 'get':
      Result := '<data>' + X + '<name>r1</name><if><name>eth0</name></if>' +
        '<if><name>eth1</name></if><note>a &lt; b' + #195#164 +
        '</note></top></data>';
    'lock':
      begin
        if Locked then
          Exit(Problem('lock-denied', 'error', 'Lock is already held'));
        Locked := True;
        Result := '<ok/>';
      end;
    'unlock':
      begin
        Locked := False;
        Result := '<ok/>';
      end;
    'edit-config':
      if Pos('broken', Plain(Request)) > 0 then
        Result := Problem('bad-element', 'error', 'what is broken?') +
          Problem('data-missing', 'error', 'something is missing')
      else if Pos('dubious', Plain(Request)) > 0 then
        Result := Problem('operation-failed', 'warning', 'are you sure?') +
          '<ok/>'
      else
        Result := '<ok/>';
    'get-schema':
      Result := '<data xmlns="' + NC_MONITORING + '">module x { }</data>';
    'command':
      Result := '<output>'#10'Hostname: r1'#10'Model: olive'#10'</output>';
    'get-configuration':
      if Request.Get('compare') <> '' then
        Result := '<configuration-information><configuration-output>'#10 +
          '-  a;'#10'+  b;'#10'</configuration-output>' +
          '</configuration-information>'
      else
        Result := '<configuration><version>12.1</version></configuration>';
    'load-configuration':
      Result := '<load-configuration-results><ok/>' +
        '</load-configuration-results>';
    'commit-configuration':
      begin
        Mark := '';
        if Pos('log[fail', Plain(Request)) > 0 then
          { Junos hides its errors like this }
          Mark := Problem('operation-failed', 'error', 'commit failed');
        Result := '<commit-results><routing-engine>' + Mark +
          '<name>re0</name></routing-engine></commit-results>';
      end;
    'get-system-information':
      Result := '<system-information><hardware-model>olive' +
        '</hardware-model><os-name>junos</os-name><os-version>12.1R1.9' +
        '</os-version><serial-number>S1</serial-number><host-name>r1' +
        '</host-name></system-information>';
    'copy-config', 'delete-config', 'validate', 'commit', 'cancel-commit',
      'discard-changes', 'close-session', 'create-subscription',
      'kill-session':
      Result := '<ok/>';
  else
    Result := Problem('operation-not-supported', 'error', 'no ' + Name);
  end;
end;

function TFakeServer.Subsystem(Channel: TSshChannel; const Name: string):
  Integer;
var
  Input, User, Id: string;
  NewFraming, Locked: Boolean;

  function Receive: string;
  var
    Cut, Size: Integer;
    Part, Mark: string;
  begin
    Result := '';
    Mark := ']]>]]>';
    if NewFraming then
      Mark := #10'##'#10;
    while Pos(Mark, Input) = 0 do
    begin
      Part := Channel.Recv(10000);
      if Part = '' then
        Exit('');
      Input := Input + Part;
    end;
    if not NewFraming then
    begin
      Cut := Pos(Mark, Input);
      Result := Copy(Input, 1, Cut - 1);
      Delete(Input, 1, Cut + 5);
      Exit;
    end;
    repeat
      if Copy(Input, 1, 4) = Mark then
      begin
        Delete(Input, 1, 4);
        Exit;
      end;
      Delete(Input, 1, 2);
      Cut := Pos(#10, Input);
      Size := StrToInt(Copy(Input, 1, Cut - 1));
      Result := Result + Copy(Input, Cut + 1, Size);
      Delete(Input, 1, Cut + Size);
    until False;
  end;

  procedure Send(const Text: string);
  var
    I: Integer;
    Bytes: string;
  begin
    if not NewFraming then
      Bytes := Text + #10']]>]]>'
    else if User = 'odd' then
    begin
      { chunks of seven bytes, sent in pieces that do not fit them }
      Bytes := '';
      I := 1;
      while I <= Length(Text) do
      begin
        Bytes := Bytes + Format(#10'#%d'#10'%s', [Length(Copy(Text, I, 7)),
          Copy(Text, I, 7)]);
        Inc(I, 7);
      end;
      Bytes := Bytes + #10'##'#10;
    end
    else
      Bytes := Format(#10'#%d'#10, [Length(Text)]) + Text + #10'##'#10;
    if User <> 'odd' then
    begin
      Channel.SendAll(Bytes);
      Exit;
    end;
    I := 1;
    while I <= Length(Bytes) do
    begin
      Channel.SendAll(Copy(Bytes, I, 5));
      Inc(I, 5);
    end;
  end;

  procedure Notify(Number: Integer);
  begin
    Send(Format('<notification xmlns="%s"><eventTime>2026-01-01T00:00:0%d' +
      'Z</eventTime><event xmlns="http://example.com/x">%d</event>' +
      '</notification>', [NC_NOTIFICATION, Number, Number]));
  end;

var
  Text: string;
  Root: TElement;
  Bye: Boolean;
begin
  Result := 0;
  User := Channel.Transport.User;
  Input := '';
  Locked := False;
  NewFraming := False;
  Bye := False;
  Send('<?xml version="1.0"?>'#10'<hello xmlns="' + NC_BASE +
    '"><capabilities>' + Capabilities(User = 'old') + '</capabilities>' +
    '<session-id>42</session-id></hello>');
  Text := Receive;
  NewFraming := (User <> 'old') and (Pos('base:1.1', Text) > 0);
  while not Bye do
  begin
    Text := Receive;
    if Text = '' then
      Break;
    Root := ElemTree.FromString(Trim(Text));
    try
      Id := Root.Get('message-id');
      Asked := Plain(Root);
      if Printing then
      begin
        WriteLn(Asked);
        Flush(Output);
      end;
      Bye := Pos('close-session', Asked) > 0;
      if Pos('create-subscription', Asked) > 0 then
        Notify(1);
      if User = 'rude' then
      begin
        if Pos('late', Asked) > 0 then
        begin
          { the answer to nothing first }
          Send('<rpc-reply xmlns="' + NC_BASE + '" message-id="777"/>');
        end
        else if Pos('silent', Asked) > 0 then
          Continue
        else if Pos('garbage', Asked) > 0 then
        begin
          Channel.SendAll('no chunk at all');
          Continue;
        end
        else if Pos('nonsense', Asked) > 0 then
        begin
          Send('this is <no xml');
          Continue;
        end
        else if Pos('hangup', Asked) > 0 then
          Exit;
      end;
      Send('<rpc-reply xmlns="' + NC_BASE + '" message-id="' + Id + '">' +
        Answer(Root.ChildAt(0), Locked) + '</rpc-reply>');
      if Pos('create-subscription', Asked) > 0 then
      begin
        Notify(2);
        Notify(3);
      end;
    finally
      Root.Release;
    end;
  end;
end;

{ ---- Tests ---- }

function Lab(const User: string): TDeviceParams;
begin
  Result := NetDevices.DeviceParams('juniper_junos', '127.0.0.1', User,
    'lab');
  Result.Port := Port;
  Result.HostKeyPolicy := hpWarn;
end;

{ the same calls as in src/netconf_goldens.py; what ncclient sent }
procedure TestRequests;
var
  N: TNetconf;
  Options: TNetconfCommit;
  I: Integer;

  procedure Check(const What: string);
  begin
    Same('request ' + What, Asked, REQUESTS[I]);
    Inc(I);
  end;

const
  TOP = '<top xmlns="http://example.com/x"><a>1</a></top>';
begin
  I := 0;
  N := TNetconf.Create(Lab('new'));
  try
    N.GetConfig.Free;
    Check('get-config');
    N.GetConfig('candidate', TOP).Free;
    Check('get-config subtree');
    N.Get('/a/b[c="d"]').Free;
    Check('get xpath');
    N.Get.Free;
    Check('get');
    N.GetConfig('running', '', 'trim').Free;
    Check('get-config with-defaults');
    N.Get(TOP, 'explicit').Free;
    Check('get with-defaults');
    N.EditConfig('<config>' + TOP + '</config>');
    Check('edit-config');
    N.EditConfig('<nc:config xmlns:nc="' + NC_BASE + '">' + TOP +
      '</nc:config>', 'running', 'none', 'test-then-set',
      'rollback-on-error');
    Check('edit-config with options');
    N.CopyConfig('running', 'startup');
    Check('copy-config');
    N.CopyConfig('running', 'file:///tmp/x?a=1&b=2');
    Check('copy-config to a url');
    N.DeleteConfig('startup');
    Check('delete-config');
    N.Lock;
    Check('lock');
    N.Unlock;
    Check('unlock');
    N.Validate;
    Check('validate');
    N.Commit;
    Check('commit');
    Options := Default(TNetconfCommit);
    Options.Confirmed := True;
    Options.Timeout := 120;
    Options.Persist := 'me & you';
    N.Commit(Options);
    Check('commit confirmed');
    Options := Default(TNetconfCommit);
    Options.PersistId := 'x';
    N.Commit(Options);
    Check('commit persist-id');
    N.CancelCommit;
    Check('cancel-commit');
    N.DiscardChanges;
    Check('discard-changes');
    Same('schema', N.GetSchema('x', '2020-01-01', 'yang'), 'module x { }');
    Check('get-schema');
    N.KillSession('7');
    Check('kill-session');
    N.CreateSubscription('NETCONF', '', '2026-01-01T00:00:00Z');
    Check('create-subscription');
    { Junos }
    N.Command('show version | match "a<b"', 'text').Free;
    Check('command');
    N.GetConfiguration.Free;
    Check('get-configuration');
    N.GetConfiguration('text', '<configuration><system/></configuration>')
      .Free;
    Check('get-configuration filter');
    N.LoadConfiguration('<system><host-name>r2</host-name></system>');
    Check('load-configuration');
    N.LoadConfiguration('system { host-name r2; }', 'replace', 'text');
    Check('load-configuration text');
    N.LoadConfiguration('set system host-name r2', 'set');
    Check('load-configuration set');
    Same('compare', N.CompareConfiguration, #10'-  a;'#10'+  b;'#10);
    Check('compare');
    N.CommitConfiguration;
    Check('commit-configuration');
    N.CommitConfiguration('a note', True, 0, True);
    Check('commit-configuration check');
    N.CommitConfiguration('', False, 5);
    Check('commit-configuration confirmed');
    N.Rollback(3);
    Check('rollback');
    N.CloseSession;
    Check('close-session');
    TestKit.CheckInt(Length(REQUESTS), I, 'all requests');
  finally
    N.Free;
  end;
end;

procedure TestReplies(const User: string);
var
  N: TNetconf;
  R: TNetconfReply;
  E: TElement;
  Note: TNetconfNotification;
  I: Integer;
  F: TJunosFacts;
begin
  N := TNetconf.Create(Lab(User));
  try
    Same('session id', N.SessionId, '42');
    TestKit.CheckBool(User <> 'old', N.Chunked, User + ' chunked');
    Holds('candidate', N.HasCapability(':candidate'));
    Holds('candidate 1.0', N.HasCapability(':candidate:1.0'));
    Holds('no candidate 2.0', not N.HasCapability(':candidate:2.0'));
    Holds('no startup', not N.HasCapability(':startup'));
    Holds('module', N.HasCapability('http://example.com/x'));
    Same('parameter', N.CapabilityParameter('http://example.com/x',
      'revision'), '2020-01-01');
    Same('second parameter', N.CapabilityParameter('with-defaults',
      'also-supported'), 'trim');

    R := N.GetConfig;
    try
      Holds('ok', R.Ok);
      Same('data', R.Data.FindText('{*}top/{*}name'), 'r1');
      Same('text', R.Text('note'), 'a < b'#195#164);
      Same('no text', R.Text('nothing', '?'), '?');
      Same('texts', string.Join(',', R.Texts('name')), 'r1,eth0,eth1');
      E := R.Root.Find('.//{http://example.com/x}if');
      Holds('namespace', E <> nil);
    finally
      R.Free;
    end;

    N.Lock;
    try
      N.Lock;
      Holds('locked twice', False);
    except
      on X: ENetconfError do
      begin
        Same('message', X.Message, 'Lock is already held');
        Same('tag', X.Tag, 'lock-denied');
        TestKit.CheckInt(1, Length(X.Problems), 'problems');
        Same('details', X.Problems[0].ErrorType + X.Problems[0].AppTag +
          X.Problems[0].Path, 'protocol7/a/b');
        Holds('info', Pos('session-id', X.Problems[0].Info) > 0);
      end;
    end;
    N.Unlock;
    try
      N.EditConfig('<broken/>');
      Holds('broken', False);
    except
      on X: ENetconfError do
        Same('two messages', X.Message,
          'what is broken?; something is missing');
    end;
    { a warning is no error }
    R := N.Rpc('<nc:edit-config><dubious/></nc:edit-config>');
    Holds('warning', R.Ok and (R.Errors[0].Severity = 'warning'));
    R.Free;
    try
      N.CommitConfiguration('fail please');
      Holds('hidden error', False);
    except
      on X: ENetconfError do
        Same('hidden error', X.Message, 'commit failed');
    end;
    try
      N.Rpc('<make-coffee xmlns="x"/>').Free;
      Holds('not supported', False);
    except
      on X: ENetconfError do
        Same('not supported', X.Tag, 'operation-not-supported');
    end;

    N.CreateSubscription;
    for I := 1 to 3 do
    begin
      Holds('notification', N.TakeNotification(5, Note));
      Same('event time', Note.EventTime, Format('2026-01-01T00:00:0%dZ',
        [I]));
      Holds('event', Pos('>' + IntToStr(I) + '</', Note.Xml) > 0);
    end;
    Holds('no more', not N.TakeNotification(0.02, Note));
    R := N.Command('show version', 'text');
    Same('command', R.Text('output'), #10'Hostname: r1'#10 +
      'Model: olive'#10);
    R.Free;
    F := N.Facts;
    Same('facts', F.HostName + ' ' + F.Model + ' ' + F.OsName + ' ' +
      F.OsVersion + ' ' + F.SerialNumber, 'r1 olive junos 12.1R1.9 S1');
  finally
    N.Free;
  end;
end;

procedure TestErrors;
var
  N: TNetconf;
  Good: Integer;

  procedure Raises(const What, Operation: string);
  var
    Got: string;
  begin
    Got := '';
    try
      N.Rpc(Operation).Free;
    except
      on E: ENetconf do
        Got := E.Message;
    end;
    Same(What, Copy(Got, 1, Length(What)), What);
  end;

begin
  N := TNetconf.Create(Lab('rude'));
  try
    N.Timeout := 0.2;
    { an old answer is passed over }
    N.Rpc('<nc:commit late="1"/>').Free;
    Raises('127.0.0.1 did not answer within 0.2 seconds', '<silent/>');
    N.Timeout := 5;
    N.Commit;
    Raises('The device sent what is no XML', '<nonsense/>');
    N.Commit;
    Raises('The device closed the session', '<hangup/>');
  finally
    N.Free;
  end;
  N := TNetconf.Create(Lab('rude'));
  try
    Raises('The device broke the framing', '<garbage/>');
  finally
    N.Free;
  end;

  N := TNetconf.Create(Lab('new'));
  try
    Good := 0;
    try
      N.EditConfig('<a><b></a>');
    except
      on ENetconf do Inc(Good);
    end;
    { what would end the request before its time }
    try
      N.EditConfig('</nc:x><a/>');
    except
      on ENetconf do Inc(Good);
    end;
    try
      N.EditConfig('<a/>', 'running', 'destroy');
    except
      on ENetconf do Inc(Good);
    end;
    try
      N.GetConfig('running', '', 'report-all').Free;
    except
      on ENetconf do Inc(Good);
    end;
    try
      N.NeedCapability(':startup');
    except
      on ENetconf do Inc(Good);
    end;
    try
      N.LoadConfiguration('x', 'erase');
    except
      on ENetconf do Inc(Good);
    end;
    try
      N.CreateSubscription('', '', '', '2026-01-01T00:00:00Z');
    except
      on ENetconf do Inc(Good);
    end;
    TestKit.CheckInt(7, Good, 'refused here');
    N.CloseSession;
    try
      N.Commit;
      Holds('closed', False);
    except
      on ENetconf do
        Holds('closed', True);
    end;
  finally
    N.Free;
  end;
end;

procedure TestElement;
begin
  Same('element', Netconf.Element('a'), '<a/>');
  Same('attributes', Netconf.Element('a', Netconf.Escape('1<2&3'), ['b',
    '"<']), '<a b="&quot;&lt;">1&lt;2&amp;3</a>');
end;

var
  Fixed: Integer;
begin
  Server := TFakeServer.Create;
  try
    Server.AddHostKey(SshKeys.GenerateSshKey);
    Printing := ParamStr(1) = 'serve';
    Fixed := 0;
    if Printing then
      Fixed := StrToInt(ParamStr(2));
    Port := Server.Start('127.0.0.1', Fixed);
    if Printing then
    begin
      WriteLn('ready');
      Flush(Output);
      ReadLn;
      Exit;
    end;
    TestElement;
    TestRequests;
    TestReplies('new');
    TestReplies('old');
    TestReplies('odd');
    TestErrors;
  finally
    Server.Free;
  end;
  Halt(TestKit.TestFinish);
end.
