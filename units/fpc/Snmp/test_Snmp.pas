program test_Snmp;

{ Console test runner for Snmp. Messages are compared with pysnmp 7.1 and
  printed values with Net-SNMP 5.9 (src/snmp_goldens.py). The client asks
  agents of this program on the loopback.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, TestKit, SocketX, Snmp;

{$I snmp_goldens.inc}

const
  PLACE = '1.3.6.1.4.1.8072.9.1';

var
  F: TStringArray;
  Row: string;

function B(I: Integer): string;
var
  J: Integer;
begin
  Result := '';
  for J := 1 to Length(F[I]) div 2 do
    Result := Result + Chr(StrToInt('$' + System.Copy(F[I], 2 * J, 2)));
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
  TestKit.CheckStr(Expected, Actual, System.Copy(Row, 1, 60) + ' ' + What);
end;

function MakeValue(const Kind, Plain: string): TSnmpBind;
begin
  case Kind of
    'int': Result := Snmp.IntegerBind(PLACE, StrToInt(Plain));
    'c32': Result := Snmp.Counter32Bind(PLACE, StrToDWord(Plain));
    'g32': Result := Snmp.Gauge32Bind(PLACE, StrToDWord(Plain));
    'ticks': Result := Snmp.TimeTicksBind(PLACE, StrToDWord(Plain));
    'c64': Result := Snmp.Counter64Bind(PLACE, StrToQWord(Plain));
    'oid': Result := Snmp.OidBind(PLACE, Plain);
    'ip': Result := Snmp.IpAddressBind(PLACE, Plain);
    'str': Result := Snmp.StringBind(PLACE, Plain);
  else
    Result := Snmp.NullBind(PLACE);
  end;
end;

procedure DoValue;
var
  Message: TSnmpMessage;
begin
  Message := Default(TSnmpMessage);
  Message.Version := svV2c;
  Message.Community := 'public';
  Message.Kind := SNMP_RESPONSE;
  Message.RequestId := 1;
  SetLength(Message.Binds, 1);
  Message.Binds[0] := MakeValue(B(1), B(2));
  { pyasn1 writes these two with a byte more than X.690 allows }
  if (B(1) = 'int') and ((B(2) = '-128') or (B(2) = '-2147483648')) then
    TestKit.CheckInt(Length(B(3)) - 1, Length(Message.ToWire), 'shortest form')
  else
    Same(Hex(B(3)), Hex(Message.ToWire), 'encoded');
  Message := Snmp.DecodeMessage(B(3));
  Same(B(2), Message.Binds[0].Text, 'text');
  Same(B(4), Message.Binds[0].ToString, 'printed');
  if B(1) = 'int' then
    Same(B(2), IntToStr(Message.Binds[0].AsInt), 'AsInt');
  if B(1) = 'c64' then
    Same(B(2), UIntToStr(Message.Binds[0].AsUInt), 'AsUInt');
end;

procedure DoMark;
var
  Message: TSnmpMessage;
begin
  Message := Snmp.DecodeMessage(B(1));
  TestKit.CheckBool(False, Message.Binds[0].Exists, B(2));
  Same(B(2), Message.Binds[0].Text, 'text');
  Same(B(3), Message.Binds[0].ToString, 'printed');
  Same(Hex(B(1)), Hex(Message.ToWire), 'encoded');
end;

procedure DoMessage;
var
  Message, Back: TSnmpMessage;
begin
  Message := Default(TSnmpMessage);
  Message.Kind := StrToInt(B(1));
  Message.Version := TSnmpVersion(StrToInt(B(2)));
  Message.Community := B(3);
  Message.RequestId := StrToInt(B(4));
  Message.ErrorStatus := StrToInt(B(5));
  Message.ErrorIndex := StrToInt(B(6));
  SetLength(Message.Binds, 2);
  Message.Binds[0] := Snmp.NullBind('sysUpTime.0');
  Message.Binds[1] := Snmp.NullBind('enterprises.9.2.1.61.0');
  Same(Hex(B(7)), Hex(Message.ToWire), 'encoded');
  Back := Snmp.DecodeMessage(B(7));
  Same(Hex(B(7)), Hex(Back.ToWire), 'and back');
  TestKit.CheckInt(Message.RequestId, Back.RequestId, 'request id');
  Same(B(3), Back.Community, 'community');
end;

procedure DoTrap;
var
  Message: TSnmpMessage;
begin
  Message := Snmp.DecodeMessage(B(1));
  Same('1.3.6.1.4.1.9', Message.Enterprise, 'enterprise');
  Same('192.0.2.9', Message.AgentAddress, 'address');
  TestKit.CheckInt(6, Message.GenericTrap, 'generic trap');
  TestKit.CheckInt(17, Message.SpecificTrap, 'specific trap');
  TestKit.CheckInt64(3000000000, Message.TimeStamp, 'time stamp');
  { RFC 2576, 3.1 }
  Same('1.3.6.1.4.1.9.0.17', Message.TrapOid, 'name');
  Same(Hex(B(1)), Hex(Message.ToWire), 'encoded');
  Message.GenericTrap := 2;
  Same('IF-MIB::linkDown', Snmp.NameOf(Message.TrapOid), 'linkDown');
end;

procedure RunGoldens;
var
  I, J: Integer;
begin
  for I := 0 to High(GOLDENS) do
  begin
    Row := GOLDENS[I];
    F := Row.Split([' ']);
    for J := 1 to High(F) do
      if F[J][1] <> 'x' then
        raise Exception.Create('bad golden');
    case F[0] of
      'value': DoValue;
      'mark': DoMark;
      'message': DoMessage;
      'trap1': DoTrap;
    end;
  end;
end;

{ ---- Names ---- }

function OidError(const Name: string): string;
begin
  Result := '';
  try
    Result := 'none: ' + Snmp.OidOf(Name);
  except
    on E: ESnmpError do
      Result := E.Message;
  end;
end;

procedure TestNames;
const
  BAD: array[0..8] of string = ('', '.', '1..3', '1.3.', 'nothing.0',
    '1.3.6.1.99999999999', '1.3.-6', 'sysName.x', '7');
var
  I: Integer;
begin
  TestKit.CheckStr('1.3.6.1.2.1.1.5.0', Snmp.OidOf('sysName.0'), 'sysName.0');
  TestKit.CheckStr('1.3.6.1.2.1.1.5.0', Snmp.OidOf('SNMPv2-MIB::sysName.0'),
    'with its module');
  TestKit.CheckStr('1.3.6.1.4.1.9', Snmp.OidOf('.1.3.6.1.4.1.9'),
    'leading dot');
  TestKit.CheckStr('1.3.6.1', Snmp.OidOf('iso.3.6.1'), 'iso');
  TestKit.CheckStr('SNMPv2-MIB::sysUpTime.0',
    Snmp.NameOf('1.3.6.1.2.1.1.3.0'), 'sysUpTime.0');
  TestKit.CheckStr('SNMPv2-SMI::enterprises.9.2.1.61.0',
    Snmp.NameOf('1.3.6.1.4.1.9.2.1.61.0'), 'enterprises');
  TestKit.CheckStr('IF-MIB::ifInOctets.12',
    Snmp.NameOf('1.3.6.1.2.1.2.2.1.10.12'), 'ifInOctets, not ifIndex');
  TestKit.CheckStr('iso.0.8802', Snmp.NameOf('1.0.8802'), 'unknown');
  for I := 0 to High(BAD) do
    TestKit.CheckStr('unknown object identifier: ' + BAD[I],
      OidError(BAD[I]), 'bad name "' + BAD[I] + '"');
  TestKit.CheckInt(-1, Snmp.CompareOid('1.3.9', '1.3.10'), '9 before 10');
  TestKit.CheckInt(-1, Snmp.CompareOid('1.3', '1.3.0'), 'parent before child');
  TestKit.CheckInt(1, Snmp.CompareOid('1.4', '1.3.99'), '1.4 after 1.3.99');
  TestKit.CheckInt(0, Snmp.CompareOid('1.4', '1.4'), 'the same');
  TestKit.CheckBool(False, Snmp.IsBelow('1.3.10', '1.3.1'), '1.3.10');
  TestKit.CheckBool(True, Snmp.IsBelow('1.3.1.0', '1.3.1'), '1.3.1.0');
  TestKit.CheckStr('noSuchName', Snmp.StatusName(2), 'StatusName');
  TestKit.CheckStr('99', Snmp.StatusName(99), 'unknown status');
end;

{ damaged messages raise ESnmpFormError and nothing else }
procedure TestDamage;
var
  Good, Bad: string;
  I, Failed: Integer;
begin
  Row := GOLDENS[High(GOLDENS) - 1];
  F := Row.Split([' ']);
  Good := B(7);
  Failed := 0;
  for I := 0 to Length(Good) - 1 do
    try
      Snmp.DecodeMessage(System.Copy(Good, 1, I));
    except
      on E: ESnmpFormError do
        Inc(Failed);
    end;
  TestKit.CheckInt(Length(Good), Failed, 'cut messages');
  RandSeed := 5;
  Failed := 0;
  for I := 1 to 3000 do
  begin
    Bad := Good;
    Bad[Random(Length(Bad)) + 1] := Chr(Random(256));
    Bad[Random(Length(Bad)) + 1] := Chr(Random(256));
    try
      Snmp.DecodeMessage(Bad);
    except
      on E: ESnmpFormError do;
      on E: Exception do
      begin
        Inc(Failed);
        WriteLn(E.ClassName, ' ', E.Message, ' ', Hex(Bad));
      end;
    end;
  end;
  TestKit.CheckInt(0, Failed, 'changed messages');
end;

{ ---- Client and agent ---- }

type
  TUpdater = class
    Calls: Integer;
    procedure Refresh(Agent: TSnmpAgent);
  end;

var
  Agent: TSnmpAgent;
  Stop: Boolean = False;

procedure TUpdater.Refresh(Agent: TSnmpAgent);
begin
  Inc(Calls);
  Agent.Put(Snmp.TimeTicksBind('sysUpTime.0', Calls));
end;

function Serve(Data: Pointer): PtrInt;
begin
  Result := 0;
  while not Stop do
    TSnmpAgent(Data).ServeOne(0.05);
end;

{ class name and message of what a call raises }
function StatusOf(Client: TSnmpClient; const Bind: TSnmpBind): string;
begin
  Result := '';
  try
    Client.SetValue(Bind);
  except
    on E: ESnmpError do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

procedure TestClient;
var
  Client: TSnmpClient;
  Updater: TUpdater;
  Thread, Id: TThreadID;
  Binds, Bulk: TSnmpBinds;
  Bind: TSnmpBind;
  Version: TSnmpVersion;
  I: Integer;
  Got: string;
  Message: TSnmpMessage;
  Receiver: TPySocket;
begin
  Updater := TUpdater.Create;
  Agent := TSnmpAgent.Create('public', 'private');
  Agent.OnRefresh := @Updater.Refresh;
  Agent.Put(Snmp.StringBind('sysName.0', 'router'), True);
  Agent.Put(Snmp.StringBind('sysDescr.0', 'a test'));
  for I := 60 downto 1 do
  begin
    Agent.Put(Snmp.StringBind('ifDescr.' + IntToStr(I), 'eth' + IntToStr(I)));
    Agent.Put(Snmp.Counter32Bind('ifInOctets.' + IntToStr(I), I * 1000));
  end;
  Agent.Put(Snmp.Counter64Bind('ifHCInOctets.1', UInt64(1) shl 63));
  Agent.Put(Snmp.IntegerBind(PLACE + '.0', 5), True);
  Agent.Listen('127.0.0.1', 0);
  Thread := BeginThread(@Serve, Agent, Id);

  for Version := svV1 to svV2c do
  begin
    Client := TSnmpClient.Create('127.0.0.1', 'public', Version, Agent.Port);
    TestKit.CheckStr('a test', Client.Get('sysDescr.0').Text, 'Get');
    Binds := Client.Get(['sysName.0', 'ifDescr.7']);
    TestKit.CheckInt(2, Length(Binds), 'two values');
    TestKit.CheckStr('.1.3.6.1.2.1.2.2.1.2.7 = STRING: "eth7"',
      Binds[1].ToString, 'the second');
    Binds := Client.GetNext(['system', 'ifDescr.9']);
    TestKit.CheckStr('a test', Binds[0].Text, 'GetNext');
    TestKit.CheckStr('eth10', Binds[1].Text, '10 comes after 9');
    Binds := Client.Walk('ifDescr');
    TestKit.CheckInt(60, Length(Binds), 'Walk');
    TestKit.CheckStr('eth60', Binds[59].Text, 'last of the walk');
    TestKit.CheckInt(0, Length(Client.Walk('ifAlias')), 'empty walk');
    { to the end of the table }
    TestKit.CheckInt(1, Length(Client.Walk('enterprises')), 'walk at the end');
    { version 1 cannot tell a Counter64 }
    TestKit.CheckInt(Ord(Version), Length(Client.Walk('ifXTable')),
      'Counter64');
    Client.Free;
  end;

  Client := TSnmpClient.Create('127.0.0.1', 'public', svV1, Agent.Port);
  Got := '';
  try
    Client.Get(['sysName.0', 'sysName.1']);
  except
    on E: ESnmpStatus do
      Got := Format('%s %d %d', [E.Message, E.Status, E.Index]);
  end;
  TestKit.CheckStr('noSuchName at 1.3.6.1.2.1.1.5.1 2 2', Got,
    'version 1: no such name');
  Got := '';
  try
    Client.BulkWalk('system');
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('version 1 of SNMP has no GETBULK', Got, 'GETBULK');
  Client.Free;

  Client := TSnmpClient.Create('127.0.0.1', 'public', svV2c, Agent.Port);
  TestKit.CheckInt64(9223372036854775807, Client.Get('ifHCInOctets.1').AsUInt
    - 1, 'Counter64');
  TestKit.CheckInt(SNMP_NO_SUCH_INSTANCE, Client.Get('sysName.1').Kind,
    'no such instance');
  TestKit.CheckInt(SNMP_NO_SUCH_OBJECT, Client.Get('sysContact.0').Kind,
    'no such object');
  TestKit.Check(Client.Get('sysUpTime.0').AsInt > 1, 'values are refreshed');
  Bulk := Client.BulkWalk('mib-2');
  Binds := Client.Walk('mib-2');
  TestKit.CheckInt(124, Length(Bulk), 'BulkWalk');
  TestKit.CheckInt(124, Length(Binds), 'Walk of the same');
  Got := '';
  for I := 0 to High(Bulk) do
    if (Bulk[I].Oid <> Binds[I].Oid) or ((Bulk[I].Data <> Binds[I].Data)
      and (Bulk[I].Kind <> SNMP_TIMETICKS)) then
      Got := Got + Bulk[I].Oid + ' ';
  TestKit.CheckStr('', Got, 'both walks give the same');
  Client.MaxRepetitions := 3;
  TestKit.CheckInt(60, Length(Client.BulkWalk('ifInOctets')),
    'BulkWalk in small steps');
  { one of the first, two each of the others }
  Binds := Client.GetBulk(1, 2, ['system', 'ifDescr', 'ifInOctets']);
  Got := '';
  for Bind in Binds do
    Got := Got + Bind.Text + ' ';
  TestKit.CheckStr('a test eth1 1000 eth2 2000 ', Got, 'GetBulk');
  { the community that may read may not write }
  TestKit.CheckStr('ESnmpStatus: noAccess at 1.3.6.1.2.1.1.5.0',
    StatusOf(Client, Snmp.StringBind('sysName.0', 'x')), 'not allowed');
  Client.Free;

  Client := TSnmpClient.Create('127.0.0.1', 'private', svV2c, Agent.Port);
  TestKit.CheckStr('switch', Client.SetValue(Snmp.StringBind('sysName.0',
    'switch')).Text, 'SetValue');
  TestKit.CheckStr('switch', Client.Get('sysName.0').Text, 'was set');
  TestKit.CheckStr('ESnmpStatus: wrongType at 1.3.6.1.2.1.1.5.0',
    StatusOf(Client, Snmp.IntegerBind('sysName.0', 1)), 'wrong type');
  TestKit.CheckStr('ESnmpStatus: notWritable at 1.3.6.1.2.1.1.1.0',
    StatusOf(Client, Snmp.StringBind('sysDescr.0', 'x')), 'not writable');
  { all or none }
  SetLength(Binds, 2);
  Binds[0] := Snmp.IntegerBind(PLACE + '.0', 6);
  Binds[1] := Snmp.StringBind('sysDescr.0', 'x');
  Got := '';
  try
    Client.SetValues(Binds);
  except
    on E: ESnmpStatus do
      Got := E.Oid;
  end;
  TestKit.CheckStr('1.3.6.1.2.1.1.1.0', Got, 'the second is to blame');
  TestKit.CheckInt64(5, Client.Get(PLACE + '.0').AsInt, 'none was set');
  Client.Free;

  Client := TSnmpClient.Create('127.0.0.1', 'wrong', svV2c, Agent.Port);
  Client.Timeout := 0.1;
  Client.Retries := 1;
  Got := '';
  try
    Client.Get('sysName.0');
  except
    on E: ESnmpTimeout do
      Got := E.Message;
  end;
  TestKit.CheckStr('No SNMP response received from 127.0.0.1 before timeout',
    Got, 'wrong community');
  Client.Free;

  TestKit.CheckStr('switch', Snmp.SnmpGet('127.0.0.1', 'public', 'sysName.0',
    Agent.Port), 'SnmpGet');
  Stop := True;
  WaitForThreadTerminate(Thread, 10000);
  CloseThread(Thread);

  { a trap to a socket of this test }
  Receiver := TPySocket.Create(AF_INET, SOCK_DGRAM);
  Receiver.Bind(SocketX.InetAddr('127.0.0.1', 0));
  Receiver.SetTimeout(5);
  Client := TSnmpClient.Create('127.0.0.1', 'public', svV2c,
    Receiver.GetSockName.Port);
  SetLength(Binds, 1);
  Binds[0] := Snmp.IntegerBind('ifIndex.3', 3);
  Client.Trap('linkDown', 4711, Binds);
  Message := Snmp.DecodeMessage(Receiver.RecvStr(65535));
  TestKit.CheckInt(SNMP_TRAP, Message.Kind, 'a trap');
  TestKit.CheckStr('IF-MIB::linkDown', Snmp.NameOf(Message.TrapOid),
    'its name');
  TestKit.CheckInt(3, Length(Message.Binds), 'its values');
  TestKit.CheckInt64(4711, Message.Binds[0].AsInt, 'its time');
  Client.Free;
  Receiver.Free;
  Agent.Free;
  Updater.Free;
end;

begin
  RunGoldens;
  TestNames;
  TestDamage;
  TestClient;
  Halt(TestKit.TestFinish);
end.
