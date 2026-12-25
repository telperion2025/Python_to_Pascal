unit Snmp;

{ Snmp - values of network devices over SNMP, in the shape of pysnmp's
  command generator and of the commands of Net-SNMP (original code, from
  RFC 1157, 1901, 2578, 3416 and 3417).

    Client := TSnmpClient.Create('192.0.2.1', 'public');
    WriteLn(Client.Get('sysName.0').Text);
    for Bind in Client.Walk('ifDescr') do
      WriteLn(Bind.ToString);

  TSnmpClient speaks versions 1 and 2c: Get, GetNext, GetBulk, Walk,
  BulkWalk and SetValue. TSnmpAgent answers such questions from a table of
  values; it serves for tests and for programs that want to be asked. Trap
  sends a notification, and TSnmpMessage reads and writes the messages.

  Differences from pysnmp:
  - What pysnmp returns as errorIndication and errorStatus is raised, as
    ESnmpTimeout and ESnmpStatus.
  - Of the MIBs only the names of the system and interfaces groups and of
    the standard traps are known (OidOf, NameOf); others go by numbers.
  Not here: version 3, compiling MIBs, informs. The community of versions 1
  and 2c travels in the clear and is no protection. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, IpAddress, SocketX, Secrets, Asn1;

const
  { kinds of values }
  SNMP_INTEGER = $02;
  SNMP_STRING = $04;
  SNMP_NULL = $05;
  SNMP_OID = $06;
  SNMP_IPADDRESS = $40;
  SNMP_COUNTER32 = $41;
  SNMP_GAUGE32 = $42;
  SNMP_TIMETICKS = $43;
  SNMP_OPAQUE = $44;
  SNMP_COUNTER64 = $46;
  { version 2c marks what it does not have with these }
  SNMP_NO_SUCH_OBJECT = $80;
  SNMP_NO_SUCH_INSTANCE = $81;
  SNMP_END_OF_MIB_VIEW = $82;

  { kinds of messages }
  SNMP_GET = $A0;
  SNMP_GETNEXT = $A1;
  SNMP_RESPONSE = $A2;
  SNMP_SET = $A3;
  SNMP_TRAP_V1 = $A4;
  SNMP_GETBULK = $A5;
  SNMP_INFORM = $A6;
  SNMP_TRAP = $A7;

type
  ESnmpError = class(Exception);
  { a message that does not follow the rules }
  ESnmpFormError = class(ESnmpError);
  ESnmpTimeout = class(ESnmpError);
  { the agent refused; Index counts from 1, 0 if none is to blame }
  ESnmpStatus = class(ESnmpError)
  private
    FStatus, FIndex: Integer;
    FOid: string;
  public
    constructor Create(AStatus, AIndex: Integer; const AOid: string);
    property Status: Integer read FStatus;
    property Index: Integer read FIndex;
    property Oid: string read FOid;
  end;

  TSnmpVersion = (svV1, svV2c);

  { the name of a value and the value }
  TSnmpBind = record
    { numbers without a leading dot }
    Oid: string;
    Kind: Byte;
    { the contents of the value as they stand in a message }
    Data: string;
    { False for the marks of version 2c }
    function Exists: Boolean;
    { of INTEGER, the counters, gauges and time ticks }
    function AsInt: Int64;
    { of Counter64, whose values may be larger than AsInt can tell }
    function AsUInt: UInt64;
    { the value alone, as str() of pysnmp gives it: strings as they are }
    function Text: string;
    { the value with its kind, as Net-SNMP prints it: STRING: "eth0" }
    function TypedText: string;
    { .1.3.6.1.2.1.1.5.0 = STRING: "router" }
    function ToString: string;
  end;
  TSnmpBinds = array of TSnmpBind;

  { one message }
  TSnmpMessage = record
    Version: TSnmpVersion;
    Community: string;
    Kind: Byte;
    RequestId: Integer;
    { of a GETBULK these are non-repeaters and max-repetitions }
    ErrorStatus, ErrorIndex: Integer;
    { of a trap of version 1 alone }
    Enterprise, AgentAddress: string;
    GenericTrap, SpecificTrap: Integer;
    TimeStamp: UInt32;
    Binds: TSnmpBinds;
    function ToWire: string;
    { of a trap of either version, the OID that names it (RFC 2576) }
    function TrapOid: string;
  end;

  TSnmpClient = class
  private
    FHost, FCommunity: string;
    FPort, FRetries, FMaxRepetitions: Integer;
    FVersion: TSnmpVersion;
    FTimeout: Double;
    FSocket: TPySocket;
    FNextId: Integer;
    function Ask(Kind: Byte; const Binds: TSnmpBinds; NonRepeaters: Integer = 0;
      MaxRepetitions: Integer = 0; AcceptErrors: Boolean = False): TSnmpMessage;
    function DoWalk(const Root: string; Bulk: Boolean): TSnmpBinds;
  public
    { the time limit in seconds holds for each try }
    constructor Create(const Host: string; const Community: string = 'public';
      Version: TSnmpVersion = svV2c; Port: Integer = 161);
    destructor Destroy; override;
    { the names may be numbers or those that OidOf knows }
    function Get(const Oid: string): TSnmpBind;
    function Get(const Oids: array of string): TSnmpBinds;
    function GetNext(const Oids: array of string): TSnmpBinds;
    { version 2c: one row for the first NonRepeaters names, up to
      MaxRepetitions for each of the others }
    function GetBulk(NonRepeaters, MaxRepetitions: Integer;
      const Oids: array of string): TSnmpBinds;
    { everything below a name, by GETNEXT and by GETBULK }
    function Walk(const Root: string): TSnmpBinds;
    function BulkWalk(const Root: string): TSnmpBinds;
    { returns what the agent answered }
    function SetValue(const Bind: TSnmpBind): TSnmpBind;
    function SetValues(const Binds: TSnmpBinds): TSnmpBinds;
    { a notification of version 2c, sent once and not confirmed }
    procedure Trap(const TrapOid: string; UpTime: UInt32;
      const Binds: TSnmpBinds);
    property Timeout: Double read FTimeout write FTimeout;
    property Retries: Integer read FRetries write FRetries;
    { of BulkWalk }
    property MaxRepetitions: Integer read FMaxRepetitions
      write FMaxRepetitions;
  end;

  TSnmpAgent = class;
  { called before a question is answered, to bring values up to date }
  TSnmpRefresh = procedure(Agent: TSnmpAgent) of object;

  { a table of values that answers questions }
  TSnmpAgent = class
  private
    FBinds: TSnmpBinds;
    FWritable: array of Boolean;
    FReadCommunity, FWriteCommunity: string;
    FSocket: TPySocket;
    FOnRefresh: TSnmpRefresh;
    function Find(const Oid: string; out Index: Integer): Boolean;
    function PortNumber: Integer;
  public
    { an empty WriteCommunity forbids SET }
    constructor Create(const ReadCommunity: string = 'public';
      const WriteCommunity: string = '');
    destructor Destroy; override;
    { adds a value or replaces it }
    procedure Put(const Bind: TSnmpBind; Writable: Boolean = False);
    function TryGet(const Oid: string; out Bind: TSnmpBind): Boolean;
    { the answer to a message, or '' if none is due }
    function Handle(const Wire: string): string;
    { port 0 takes a free one, see Port }
    procedure Listen(const Address: string = '0.0.0.0'; APort: Integer = 161);
    { answers one question; False if none came in time }
    function ServeOne(Timeout: Double): Boolean;
    property Port: Integer read PortNumber;
    property OnRefresh: TSnmpRefresh read FOnRefresh write FOnRefresh;
  end;

{ ---- Values ---- }

function IntegerBind(const Oid: string; Value: Integer): TSnmpBind;
function StringBind(const Oid, Value: string): TSnmpBind;
function OidBind(const Oid, Value: string): TSnmpBind;
function IpAddressBind(const Oid, Value: string): TSnmpBind;
function Counter32Bind(const Oid: string; Value: UInt32): TSnmpBind;
function Gauge32Bind(const Oid: string; Value: UInt32): TSnmpBind;
{ hundredths of a second }
function TimeTicksBind(const Oid: string; Value: UInt32): TSnmpBind;
function Counter64Bind(const Oid: string; Value: UInt64): TSnmpBind;
function NullBind(const Oid: string): TSnmpBind;

{ ---- Names ---- }

{ the numbers of a name: 'ifDescr.2', '.1.3.6.1' and 'iso.3.6.1' too }
function OidOf(const Name: string): string;
{ 'SNMPv2-MIB::sysUpTime.0'; 'iso.' and numbers if the name is not known }
function NameOf(const Oid: string): string;
{ below 0, 0, above 0, in the order of a walk }
function CompareOid(const A, B: string): Integer;
{ True if Oid is Root or below it }
function IsBelow(const Oid, Root: string): Boolean;
{ 'noSuchName' for 2 and so on }
function StatusName(Status: Integer): string;

{ ---- Messages ---- }

function DecodeMessage(const Wire: string): TSnmpMessage;

{ one value, in one call: TSnmpClient for a single question }
function SnmpGet(const Host, Community, Oid: string;
  Port: Integer = 161): string;

implementation

const
  { names and numbers; a name stands behind the module that defines it }
  NAMES: array[0..72] of record
    Oid, Module, Name: string;
  end = (
    (Oid: '1.3.6.1.2.1'; Module: 'SNMPv2-SMI'; Name: 'mib-2'),
    (Oid: '1.3.6.1.4.1'; Module: 'SNMPv2-SMI'; Name: 'enterprises'),
    (Oid: '1.3.6.1.2.1.1'; Module: 'SNMPv2-MIB'; Name: 'system'),
    (Oid: '1.3.6.1.2.1.1.1'; Module: 'SNMPv2-MIB'; Name: 'sysDescr'),
    (Oid: '1.3.6.1.2.1.1.2'; Module: 'SNMPv2-MIB'; Name: 'sysObjectID'),
    (Oid: '1.3.6.1.2.1.1.3'; Module: 'SNMPv2-MIB'; Name: 'sysUpTime'),
    (Oid: '1.3.6.1.2.1.1.4'; Module: 'SNMPv2-MIB'; Name: 'sysContact'),
    (Oid: '1.3.6.1.2.1.1.5'; Module: 'SNMPv2-MIB'; Name: 'sysName'),
    (Oid: '1.3.6.1.2.1.1.6'; Module: 'SNMPv2-MIB'; Name: 'sysLocation'),
    (Oid: '1.3.6.1.2.1.1.7'; Module: 'SNMPv2-MIB'; Name: 'sysServices'),
    (Oid: '1.3.6.1.2.1.1.8'; Module: 'SNMPv2-MIB'; Name: 'sysORLastChange'),
    (Oid: '1.3.6.1.2.1.1.9.1.2'; Module: 'SNMPv2-MIB'; Name: 'sysORID'),
    (Oid: '1.3.6.1.2.1.1.9.1.3'; Module: 'SNMPv2-MIB'; Name: 'sysORDescr'),
    (Oid: '1.3.6.1.2.1.1.9.1.4'; Module: 'SNMPv2-MIB'; Name: 'sysORUpTime'),
    (Oid: '1.3.6.1.2.1.2'; Module: 'IF-MIB'; Name: 'interfaces'),
    (Oid: '1.3.6.1.2.1.2.1'; Module: 'IF-MIB'; Name: 'ifNumber'),
    (Oid: '1.3.6.1.2.1.2.2'; Module: 'IF-MIB'; Name: 'ifTable'),
    (Oid: '1.3.6.1.2.1.2.2.1'; Module: 'IF-MIB'; Name: 'ifEntry'),
    (Oid: '1.3.6.1.2.1.2.2.1.1'; Module: 'IF-MIB'; Name: 'ifIndex'),
    (Oid: '1.3.6.1.2.1.2.2.1.2'; Module: 'IF-MIB'; Name: 'ifDescr'),
    (Oid: '1.3.6.1.2.1.2.2.1.3'; Module: 'IF-MIB'; Name: 'ifType'),
    (Oid: '1.3.6.1.2.1.2.2.1.4'; Module: 'IF-MIB'; Name: 'ifMtu'),
    (Oid: '1.3.6.1.2.1.2.2.1.5'; Module: 'IF-MIB'; Name: 'ifSpeed'),
    (Oid: '1.3.6.1.2.1.2.2.1.6'; Module: 'IF-MIB'; Name: 'ifPhysAddress'),
    (Oid: '1.3.6.1.2.1.2.2.1.7'; Module: 'IF-MIB'; Name: 'ifAdminStatus'),
    (Oid: '1.3.6.1.2.1.2.2.1.8'; Module: 'IF-MIB'; Name: 'ifOperStatus'),
    (Oid: '1.3.6.1.2.1.2.2.1.9'; Module: 'IF-MIB'; Name: 'ifLastChange'),
    (Oid: '1.3.6.1.2.1.2.2.1.10'; Module: 'IF-MIB'; Name: 'ifInOctets'),
    (Oid: '1.3.6.1.2.1.2.2.1.11'; Module: 'IF-MIB'; Name: 'ifInUcastPkts'),
    (Oid: '1.3.6.1.2.1.2.2.1.12'; Module: 'IF-MIB'; Name: 'ifInNUcastPkts'),
    (Oid: '1.3.6.1.2.1.2.2.1.13'; Module: 'IF-MIB'; Name: 'ifInDiscards'),
    (Oid: '1.3.6.1.2.1.2.2.1.14'; Module: 'IF-MIB'; Name: 'ifInErrors'),
    (Oid: '1.3.6.1.2.1.2.2.1.15'; Module: 'IF-MIB'; Name: 'ifInUnknownProtos'),
    (Oid: '1.3.6.1.2.1.2.2.1.16'; Module: 'IF-MIB'; Name: 'ifOutOctets'),
    (Oid: '1.3.6.1.2.1.2.2.1.17'; Module: 'IF-MIB'; Name: 'ifOutUcastPkts'),
    (Oid: '1.3.6.1.2.1.2.2.1.18'; Module: 'IF-MIB'; Name: 'ifOutNUcastPkts'),
    (Oid: '1.3.6.1.2.1.2.2.1.19'; Module: 'IF-MIB'; Name: 'ifOutDiscards'),
    (Oid: '1.3.6.1.2.1.2.2.1.20'; Module: 'IF-MIB'; Name: 'ifOutErrors'),
    (Oid: '1.3.6.1.2.1.2.2.1.21'; Module: 'IF-MIB'; Name: 'ifOutQLen'),
    (Oid: '1.3.6.1.2.1.2.2.1.22'; Module: 'IF-MIB'; Name: 'ifSpecific'),
    (Oid: '1.3.6.1.2.1.31.1.1'; Module: 'IF-MIB'; Name: 'ifXTable'),
    (Oid: '1.3.6.1.2.1.31.1.1.1'; Module: 'IF-MIB'; Name: 'ifXEntry'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.1'; Module: 'IF-MIB'; Name: 'ifName'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.2'; Module: 'IF-MIB'; Name:
      'ifInMulticastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.3'; Module: 'IF-MIB'; Name:
      'ifInBroadcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.4'; Module: 'IF-MIB'; Name:
      'ifOutMulticastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.5'; Module: 'IF-MIB'; Name:
      'ifOutBroadcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.6'; Module: 'IF-MIB'; Name: 'ifHCInOctets'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.7'; Module: 'IF-MIB'; Name:
      'ifHCInUcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.8'; Module: 'IF-MIB'; Name:
      'ifHCInMulticastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.9'; Module: 'IF-MIB'; Name:
      'ifHCInBroadcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.10'; Module: 'IF-MIB'; Name: 'ifHCOutOctets'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.11'; Module: 'IF-MIB'; Name:
      'ifHCOutUcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.12'; Module: 'IF-MIB'; Name:
      'ifHCOutMulticastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.13'; Module: 'IF-MIB'; Name:
      'ifHCOutBroadcastPkts'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.14'; Module: 'IF-MIB'; Name:
      'ifLinkUpDownTrapEnable'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.15'; Module: 'IF-MIB'; Name: 'ifHighSpeed'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.16'; Module: 'IF-MIB'; Name:
      'ifPromiscuousMode'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.17'; Module: 'IF-MIB'; Name:
      'ifConnectorPresent'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.18'; Module: 'IF-MIB'; Name: 'ifAlias'),
    (Oid: '1.3.6.1.2.1.31.1.1.1.19'; Module: 'IF-MIB'; Name:
      'ifCounterDiscontinuityTime'),
    (Oid: '1.3.6.1.6.3.1.1.4.1'; Module: 'SNMPv2-MIB'; Name: 'snmpTrapOID'),
    (Oid: '1.3.6.1.6.3.1.1.4.3'; Module: 'SNMPv2-MIB'; Name:
      'snmpTrapEnterprise'),
    (Oid: '1.3.6.1.6.3.1.1.5.1'; Module: 'SNMPv2-MIB'; Name: 'coldStart'),
    (Oid: '1.3.6.1.6.3.1.1.5.2'; Module: 'SNMPv2-MIB'; Name: 'warmStart'),
    (Oid: '1.3.6.1.6.3.1.1.5.3'; Module: 'IF-MIB'; Name: 'linkDown'),
    (Oid: '1.3.6.1.6.3.1.1.5.4'; Module: 'IF-MIB'; Name: 'linkUp'),
    (Oid: '1.3.6.1.6.3.1.1.5.5'; Module: 'SNMPv2-MIB'; Name:
      'authenticationFailure'),
    (Oid: '1.3.6.1.2.1.25.1.1'; Module: 'HOST-RESOURCES-MIB'; Name:
      'hrSystemUptime'),
    (Oid: '1.3.6.1.2.1.25.2.2'; Module: 'HOST-RESOURCES-MIB'; Name:
      'hrMemorySize'),
    (Oid: '1.3.6.1.2.1.25.3.3.1.2'; Module: 'HOST-RESOURCES-MIB'; Name:
      'hrProcessorLoad'),
    (Oid: '1.3.6.1.2.1.25.4.2.1.2'; Module: 'HOST-RESOURCES-MIB'; Name:
      'hrSWRunName'),
    (Oid: '1.3.6.1'; Module: 'SNMPv2-SMI'; Name: 'internet'));

  { the names of RFC 3416 by their number }
  STATUS_NAMES: array[0..18] of string = ('noError', 'tooBig', 'noSuchName',
    'badValue', 'readOnly', 'genErr', 'noAccess', 'wrongType', 'wrongLength',
    'wrongEncoding', 'wrongValue', 'noCreation', 'inconsistentValue',
    'resourceUnavailable', 'commitFailed', 'undoFailed',
    'authorizationError', 'notWritable', 'inconsistentName');

  ERR_TOO_BIG = 1;
  ERR_NO_SUCH_NAME = 2;
  ERR_GEN = 5;
  ERR_NO_ACCESS = 6;
  ERR_WRONG_TYPE = 7;
  ERR_NOT_WRITABLE = 17;

  SYS_UP_TIME = '1.3.6.1.2.1.1.3.0';
  SNMP_TRAP_OID = '1.3.6.1.6.3.1.1.4.1.0';
  SNMP_TRAPS = '1.3.6.1.6.3.1.1.5';

  { the largest answer of an agent, which fits every IPv4 network }
  MAX_ANSWER = 1400;

{ ---- Names ---- }

{ the number that begins at P; P goes behind it and the dot }
function NextArc(const Oid: string; var P: SizeInt): Int64;
begin
  Result := 0;
  while (P <= Length(Oid)) and (Oid[P] <> '.') do
  begin
    Result := Result * 10 + Ord(Oid[P]) - Ord('0');
    Inc(P);
  end;
  { behind the dot }
  Inc(P);
end;

function CompareOid(const A, B: string): Integer;
var
  P, Q: SizeInt;
  X, Y: Int64;
begin
  P := 1;
  Q := 1;
  while (P <= Length(A)) and (Q <= Length(B)) do
  begin
    { number by number, as 10 comes after 9 }
    X := NextArc(A, P);
    Y := NextArc(B, Q);
    if X < Y then
      Exit(-1);
    if X > Y then
      Exit(1);
  end;
  { if one is the beginning of the other, the shorter one comes first }
  Result := Ord(P <= Length(A)) - Ord(Q <= Length(B));
end;

function IsBelow(const Oid, Root: string): Boolean;
begin
  { with the dot, so that 1.3.61 is not below 1.3.6 }
  Result := (Oid = Root) or (System.Copy(Oid, 1, Length(Root) + 1)
    = Root + '.');
end;

{ digits and single dots between them, and no number above 32 bits }
function IsNumeric(const S: string): Boolean;
var
  Part: string;
  N: Int64;
begin
  if S = '' then
    Exit(False);
  for Part in S.Split(['.']) do
    { a sign or a space would pass the conversion, so the first digit counts }
    if (Length(Part) = 0) or (Length(Part) > 10) or not (Part[1] in
      ['0'..'9']) or not TryStrToInt64(Part, N) or (N > High(UInt32)) then
      Exit(False);
  Result := True;
end;

function OidOf(const Name: string): string;
var
  Head, Rest: string;
  P: SizeInt;
  I: Integer;
begin
  Result := Name;
  if (Result <> '') and (Result[1] = '.') then
    Delete(Result, 1, 1);
  P := Pos('::', Result);
  { IF-MIB::ifDescr: the module adds nothing, as the names are unique }
  if P > 0 then
    Delete(Result, 1, P + 1);
  P := Pos('.', Result);
  if P = 0 then
    P := Length(Result) + 1;
  { the name before the first dot, and the rest behind it }
  Head := System.Copy(Result, 1, P - 1);
  Rest := System.Copy(Result, P, MaxInt);
  { the root of the tree }
  if Head = 'iso' then
    Result := '1' + Rest
  else
    for I := Low(NAMES) to High(NAMES) do
      if NAMES[I].Name = Head then
        Result := NAMES[I].Oid + Rest;
  { anything but 1 alone needs at least two numbers }
  if not IsNumeric(Result) or ((Pos('.', Result) = 0) and (Result <> '1')) then
    raise ESnmpError.CreateFmt('unknown object identifier: %s', [Name]);
end;

function NameOf(const Oid: string): string;
var
  Plain: string;
  I, Best: Integer;
begin
  Plain := OidOf(Oid);
  Best := -1;
  { the longest name that fits says most }
  for I := Low(NAMES) to High(NAMES) do
    if IsBelow(Plain, NAMES[I].Oid) and ((Best < 0) or (Length(NAMES[I].Oid)
      > Length(NAMES[Best].Oid))) then
      Best := I;
  if Best >= 0 then
    Result := NAMES[Best].Module + '::' + NAMES[Best].Name
      + System.Copy(Plain, Length(NAMES[Best].Oid) + 1, MaxInt)
  else
    { iso stands for the 1 }
    Result := 'iso' + System.Copy(Plain, 2, MaxInt);
end;

function StatusName(Status: Integer): string;
begin
  if (Status >= 0) and (Status <= High(STATUS_NAMES)) then
    Result := STATUS_NAMES[Status]
  else
    Result := IntToStr(Status);
end;

{ ---- Errors ---- }

constructor ESnmpStatus.Create(AStatus, AIndex: Integer; const AOid: string);
begin
  { the words of pysnmp }
  if AOid = '' then
    inherited CreateFmt('%s at ?', [StatusName(AStatus)])
  else
    inherited CreateFmt('%s at %s', [StatusName(AStatus), AOid]);
  FStatus := AStatus;
  FIndex := AIndex;
  FOid := AOid;
end;

{ ---- Values ---- }

function MakeBind(const Oid: string; Kind: Byte;
  const Data: string): TSnmpBind;
begin
  Result.Oid := OidOf(Oid);
  Result.Kind := Kind;
  Result.Data := Data;
end;

function PackAddress(const Address: string): string;
var
  Bytes: TByteArray;
  I: Integer;
begin
  { four bytes in the order of the network }
  Bytes := IpAddress.IpPacked(IpAddress.ParseIpv4Address(Address));
  Result := '';
  for I := 0 to High(Bytes) do
    Result := Result + Chr(Bytes[I]);
end;

{ the contents of an encoded value }
function ContentsOf(const Tlv: string): string;
var
  Tag: Byte;
begin
  { the bind keeps kind and contents apart }
  Result := Asn1.NewReader(Tlv).Next(Tag);
end;

function IntegerBind(const Oid: string; Value: Integer): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_INTEGER, ContentsOf(Asn1.EncodeInteger(Value)));
end;

function StringBind(const Oid, Value: string): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_STRING, Value);
end;

function OidBind(const Oid, Value: string): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_OID, ContentsOf(Asn1.EncodeOid(OidOf(Value))));
end;

function IpAddressBind(const Oid, Value: string): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_IPADDRESS, PackAddress(Value));
end;

function Counter32Bind(const Oid: string; Value: UInt32): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_COUNTER32,
    ContentsOf(Asn1.EncodeUInt64(Value)));
end;

function Gauge32Bind(const Oid: string; Value: UInt32): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_GAUGE32, ContentsOf(Asn1.EncodeUInt64(Value)));
end;

function TimeTicksBind(const Oid: string; Value: UInt32): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_TIMETICKS,
    ContentsOf(Asn1.EncodeUInt64(Value)));
end;

function Counter64Bind(const Oid: string; Value: UInt64): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_COUNTER64,
    ContentsOf(Asn1.EncodeUInt64(Value)));
end;

function NullBind(const Oid: string): TSnmpBind;
begin
  Result := MakeBind(Oid, SNMP_NULL, '');
end;

function TSnmpBind.Exists: Boolean;
begin
  { version 2c answers these instead of an error }
  Result := not (Kind in [SNMP_NO_SUCH_OBJECT, SNMP_NO_SUCH_INSTANCE,
    SNMP_END_OF_MIB_VIEW]);
end;

function TSnmpBind.AsInt: Int64;
var
  U: UInt64;
begin
  if Kind = SNMP_INTEGER then
    { with sign }
    Exit(Asn1.IntegerValue(Data));
  U := AsUInt;
  if U > High(Int64) then
    raise EPyValueError.CreateFmt('%s does not fit a signed number', [Text]);
  Result := Int64(U);
end;

function TSnmpBind.AsUInt: UInt64;
var
  I: Integer;
begin
  { all counters are without sign }
  if Kind in [SNMP_COUNTER32, SNMP_GAUGE32, SNMP_TIMETICKS,
    SNMP_COUNTER64] then
  begin
    { some agents leave out the zero in front of a set first bit }
    if (Data = '') or (Length(Data) > 9) or ((Length(Data) = 9)
      and (Data[1] <> #0)) then
      raise ESnmpFormError.Create('a number of wrong length');
    Result := 0;
    for I := 1 to Length(Data) do
      Result := (Result shl 8) or Ord(Data[I]);
  end
  { an INTEGER counts as well, if it is not negative }
  else if (Kind = SNMP_INTEGER) and (Asn1.IntegerValue(Data) >= 0) then
    Result := UInt64(Asn1.IntegerValue(Data))
  else
    raise EPyValueError.CreateFmt('%s is not a number without sign',
      [TypedText]);
end;

function AddressText(const Data: string): string;
begin
  if Length(Data) <> 4 then
    raise ESnmpFormError.Create('an address of wrong length');
  Result := Format('%d.%d.%d.%d', [Ord(Data[1]), Ord(Data[2]), Ord(Data[3]),
    Ord(Data[4])]);
end;

function TSnmpBind.Text: string;
begin
  { the kinds as pysnmp prints them }
  case Kind of
    SNMP_INTEGER: Result := IntToStr(AsInt);
    SNMP_COUNTER32, SNMP_GAUGE32, SNMP_TIMETICKS, SNMP_COUNTER64:
      Result := UIntToStr(AsUInt);
    SNMP_OID: Result := Asn1.OidValue(Data);
    SNMP_IPADDRESS: Result := AddressText(Data);
    SNMP_NO_SUCH_OBJECT:
      Result := 'No Such Object currently exists at this OID';
    SNMP_NO_SUCH_INSTANCE:
      Result := 'No Such Instance currently exists at this OID';
    SNMP_END_OF_MIB_VIEW: Result := 'No more variables left in this MIB View';
  else
    { texts and opaque data as they are }
    Result := Data;
  end;
end;

{ a string as Net-SNMP prints it when it knows nothing about it }
function OctetsText(const Data: string): string;
var
  C: Char;
  I: Integer;
  Printable: Boolean;
begin
  if Data = '' then
    Exit('""');
  Printable := True;
  for C in Data do
    { also tabs and line ends }
    if not (C in [#9..#13, ' '..'~']) then
      Printable := False;
  if Printable then
  begin
    Result := '';
    for C in Data do
    begin
      { the quote and the backslash get one in front }
      if C in ['"', '\'] then
        Result := Result + '\';
      Result := Result + C;
    end;
    Exit('STRING: "' + Result + '"');
  end;
  Result := 'Hex-STRING: ';
  for I := 1 to Length(Data) do
  begin
    Result := Result + IntToHex(Ord(Data[I]), 2) + ' ';
    { 16 bytes in a line }
    if (I mod 16 = 0) and (I < Length(Data)) then
      Result := Result + #10;
  end;
end;

{ (8640123) 1 day, 0:00:01.23 }
function TicksText(Ticks: UInt64): string;
var
  Days: UInt64;
begin
  { the ticks are hundredths of a second }
  Days := Ticks div 8640000;
  Result := Format('%d:%.2d:%.2d.%.2d', [Ticks div 360000 mod 24,
    Ticks div 6000 mod 60, Ticks div 100 mod 60, Ticks mod 100]);
  if Days = 1 then
    Result := '1 day, ' + Result
  else if Days > 1 then
    Result := Format('%d days, ', [Days]) + Result;
  Result := Format('(%d) ', [Ticks]) + Result;
end;

function TSnmpBind.TypedText: string;
begin
  { the words of the program snmpget }
  case Kind of
    SNMP_INTEGER: Result := 'INTEGER: ' + Text;
    SNMP_STRING: Result := OctetsText(Data);
    SNMP_NULL: Result := 'NULL';
    SNMP_OID: Result := 'OID: .' + Text;
    SNMP_IPADDRESS: Result := 'IpAddress: ' + Text;
    SNMP_COUNTER32: Result := 'Counter32: ' + Text;
    SNMP_GAUGE32: Result := 'Gauge32: ' + Text;
    SNMP_TIMETICKS: Result := 'Timeticks: ' + TicksText(AsUInt);
    SNMP_COUNTER64: Result := 'Counter64: ' + Text;
    SNMP_NO_SUCH_OBJECT:
      Result := 'No Such Object available on this agent at this OID';
    SNMP_NO_SUCH_INSTANCE:
      Result := 'No Such Instance currently exists at this OID';
    SNMP_END_OF_MIB_VIEW: Result := 'No more variables left in this MIB View'
      + ' (It is past the end of the MIB tree)';
  else
    Result := 'OPAQUE: ' + OctetsText(Data);
  end;
end;

function TSnmpBind.ToString: string;
begin
  Result := '.' + Oid + ' = ' + TypedText;
end;

{ ---- Messages ---- }

function EncodeBinds(const Binds: TSnmpBinds): string;
var
  I: Integer;
  Body, Value: string;
begin
  { a list of pairs, each a name and a value }
  Body := '';
  for I := 0 to High(Binds) do
  begin
    Value := Asn1.EncodeTlv(Binds[I].Kind, Binds[I].Data);
    Body := Body + Asn1.EncodeSequence(Asn1.EncodeOid(Binds[I].Oid) + Value);
  end;
  Result := Asn1.EncodeSequence(Body);
end;

function TSnmpMessage.ToWire: string;
var
  Body: string;
begin
  { a trap of version 1 has a head of its own }
  if Kind = SNMP_TRAP_V1 then
  begin
    Body := Asn1.EncodeOid(Enterprise);
    Body := Body + Asn1.EncodeTlv(SNMP_IPADDRESS,
      PackAddress(AgentAddress));
    Body := Body + Asn1.EncodeInteger(GenericTrap);
    Body := Body + Asn1.EncodeInteger(SpecificTrap);
    Body := Body + Asn1.EncodeUInt64(TimeStamp, SNMP_TIMETICKS);
  end
  else
  begin
    { all others: number, error and its place }
    Body := Asn1.EncodeInteger(RequestId);
    Body := Body + Asn1.EncodeInteger(ErrorStatus);
    Body := Body + Asn1.EncodeInteger(ErrorIndex);
  end;
  Body := Asn1.EncodeTlv(Kind, Body + EncodeBinds(Binds));
  Result := Asn1.EncodeInteger(Ord(Version));
  Result := Result + Asn1.EncodeOctets(Community);
  { around it the version and the community }
  Result := Asn1.EncodeSequence(Result + Body);
end;

function TSnmpMessage.TrapOid: string;
var
  I: Integer;
begin
  if Kind = SNMP_TRAP_V1 then
  begin
    { 6 means a trap of the company itself }
    if GenericTrap = 6 then
      Exit(Format('%s.0.%d', [Enterprise, SpecificTrap]));
    { 0 to 5 are those of the standard, which count from 1 in version 2c }
    Exit(Format('%s.%d', [SNMP_TRAPS, GenericTrap + 1]));
  end;
  { version 2c sends its name as a value }
  for I := 0 to High(Binds) do
    if (Binds[I].Oid = SNMP_TRAP_OID) and (Binds[I].Kind = SNMP_OID) then
      Exit(Binds[I].Text);
  Result := '';
end;

{ a number that must fit 32 bits with sign }
function ReadInt32(var Reader: TAsn1Reader): Integer;
var
  N: Int64;
begin
  N := Reader.ReadInteger;
  if (N < Low(Integer)) or (N > High(Integer)) then
    raise ESnmpFormError.Create('a number is too large');
  Result := Integer(N);
end;

{ raises an error if the contents do not fit the kind }
procedure CheckValue(const Bind: TSnmpBind);
begin
  { Text converts and so finds what is wrong }
  case Bind.Kind of
    SNMP_INTEGER, SNMP_COUNTER32, SNMP_GAUGE32, SNMP_TIMETICKS,
      SNMP_COUNTER64, SNMP_OID, SNMP_IPADDRESS: Bind.Text;
    SNMP_NULL, SNMP_NO_SUCH_OBJECT, SNMP_NO_SUCH_INSTANCE,
      SNMP_END_OF_MIB_VIEW:
      if Bind.Data <> '' then
        raise ESnmpFormError.Create('a value where none belongs');
    SNMP_STRING, SNMP_OPAQUE: ;
  else
    raise ESnmpFormError.CreateFmt('unknown kind of value 0x%.2x',
      [Bind.Kind]);
  end;
end;

function DecodeParts(const Wire: string): TSnmpMessage;
var
  Whole, Outer, Pdu, List, One: TAsn1Reader;
  Version: Int64;
  Ticks: TSnmpBind;
  Tag: Byte;
  Count: Integer;
begin
  Result := Default(TSnmpMessage);
  Whole := Asn1.NewReader(Wire);
  Outer := Whole.Enter;
  Version := Outer.ReadInteger;
  { 0 is version 1, and 1 is version 2c }
  if (Version <> 0) and (Version <> 1) then
    raise ESnmpFormError.CreateFmt('version %d is not known here', [Version]);
  Result.Version := TSnmpVersion(Version);
  { the community is a kind of password, sent in the open }
  Result.Community := Outer.Expect(ASN1_OCTET_STRING);
  Result.Kind := Outer.PeekTag;
  { the tag tells what the message wants }
  if not (Result.Kind in [SNMP_GET..SNMP_TRAP]) then
    raise ESnmpFormError.CreateFmt('unknown kind of message 0x%.2x',
      [Result.Kind]);
  Pdu := Outer.Enter(Result.Kind);
  if Result.Kind = SNMP_TRAP_V1 then
  begin
    Result.Enterprise := Pdu.ReadOid;
    Result.AgentAddress := AddressText(Pdu.Expect(SNMP_IPADDRESS));
    Result.GenericTrap := ReadInt32(Pdu);
    Result.SpecificTrap := ReadInt32(Pdu);
    { through a bind, as its conversion allows a missing zero }
    Ticks := Default(TSnmpBind);
    Ticks.Kind := SNMP_TIMETICKS;
    Ticks.Data := Pdu.Expect(SNMP_TIMETICKS);
    if Ticks.AsUInt > High(UInt32) then
      raise ESnmpFormError.Create('a number is too large');
    Result.TimeStamp := UInt32(Ticks.AsUInt);
  end
  else
  begin
    Result.RequestId := ReadInt32(Pdu);
    Result.ErrorStatus := ReadInt32(Pdu);
    Result.ErrorIndex := ReadInt32(Pdu);
  end;
  List := Pdu.Enter;
  Count := 0;
  { the pairs of name and value }
  while not List.AtEnd do
  begin
    One := List.Enter;
    { room for more, so that not every pair copies the array }
    if Count = Length(Result.Binds) then
      SetLength(Result.Binds, Count * 2 + 4);
    Result.Binds[Count].Oid := One.ReadOid;
    Result.Binds[Count].Data := One.Next(Tag);
    Result.Binds[Count].Kind := Tag;
    { so that a wrong value does not show up only later }
    CheckValue(Result.Binds[Count]);
    One.Finish;
    Inc(Count);
  end;
  SetLength(Result.Binds, Count);
  { nothing may be left over in the message }
  Pdu.Finish;
  Outer.Finish;
end;

function DecodeMessage(const Wire: string): TSnmpMessage;
begin
  try
    Result := DecodeParts(Wire);
  except
    on E: EAsn1Error do
      { one kind of error for the caller }
      raise ESnmpFormError.Create(E.Message);
  end;
end;

{ ---- The client ---- }

function FamilyOf(const Host: string; Port: Integer;
  out Address: TSockAddress): Integer;
var
  Infos: TAddrInfoArray;
begin
  Infos := SocketX.GetAddrInfo(Host, Port, AF_UNSPEC, SOCK_DGRAM);
  Address := Infos[0].Addr;
  Result := Infos[0].Family;
end;

constructor TSnmpClient.Create(const Host: string; const Community: string;
  Version: TSnmpVersion; Port: Integer);
begin
  inherited Create;
  FHost := Host;
  FCommunity := Community;
  FVersion := Version;
  FPort := Port;
  { the defaults of Net-SNMP }
  FTimeout := 1;
  FRetries := 5;
  { so many rows with each GETBULK }
  FMaxRepetitions := 25;
  { a random start, so that old or forged answers do not fit }
  FNextId := Secrets.RandBelow(1 shl 30);
end;

destructor TSnmpClient.Destroy;
begin
  FSocket.Free;
  inherited Destroy;
end;

function SecondsLeft(Deadline: Int64): Double;
begin
  Result := (Deadline - Int64(GetTickCount64)) / 1000;
  { 0 would mean not to wait at all }
  if Result < 0.001 then
    Result := 0.001;
end;

function TSnmpClient.Ask(Kind: Byte; const Binds: TSnmpBinds;
  NonRepeaters, MaxRepetitions: Integer; AcceptErrors: Boolean): TSnmpMessage;
var
  Question: TSnmpMessage;
  Wire, Oid: string;
  Address: TSockAddress;
  Attempt: Integer;
  Deadline: Int64;
begin
  { the socket is made with the first question and kept }
  if FSocket = nil then
  begin
    Address := Default(TSockAddress);
    FSocket := TPySocket.Create(FamilyOf(FHost, FPort, Address), SOCK_DGRAM);
    try
      { connected, so that only this agent can answer }
      FSocket.Connect(Address);
    except
      FreeAndNil(FSocket);
      raise;
    end;
  end;
  { the number stays positive and below 2 to the power of 30 }
  FNextId := (FNextId + 1) and $3FFFFFFF;
  Question := Default(TSnmpMessage);
  Question.Version := FVersion;
  Question.Community := FCommunity;
  Question.Kind := Kind;
  Question.RequestId := FNextId;
  { GETBULK uses these two places for its own numbers }
  Question.ErrorStatus := NonRepeaters;
  Question.ErrorIndex := MaxRepetitions;
  Question.Binds := Binds;
  Wire := Question.ToWire;
  { nobody answers a trap }
  if Kind = SNMP_TRAP then
  begin
    FSocket.SendStr(Wire);
    Exit(Question);
  end;
  { a datagram can get lost, so ask again }
  for Attempt := 0 to FRetries do
  begin
    Deadline := Int64(GetTickCount64) + Round(FTimeout * 1000);
    try
      FSocket.SetTimeout(FTimeout);
      FSocket.SendStr(Wire);
      repeat
        { what is left of this attempt }
        FSocket.SetTimeout(SecondsLeft(Deadline));
        try
          Result := DecodeMessage(FSocket.RecvStr(65535));
        except
          on E: ESnmpFormError do
            { not a message, so go on waiting }
            Continue;
        end;
        { a late answer to an earlier question has another number }
        if (Result.Kind = SNMP_RESPONSE)
          and (Result.RequestId = Question.RequestId) then
        begin
          { a walk of version 1 ends with an error, so it looks itself }
          if (Result.ErrorStatus = 0) or AcceptErrors then
            Exit;
          Oid := '';
          { counts from 1; 0 names no value }
          if (Result.ErrorIndex >= 1)
            and (Result.ErrorIndex <= Length(Result.Binds)) then
            Oid := Result.Binds[Result.ErrorIndex - 1].Oid;
          raise ESnmpStatus.Create(Result.ErrorStatus, Result.ErrorIndex, Oid);
        end;
        if Int64(GetTickCount64) >= Deadline then
          Break;
      until False;
    except
      { the next attempt }
      on E: EPyTimeoutError do;
      { nobody listens on the port; the agent may be starting }
      on E: EPyConnectionError do
        if Attempt < FRetries then
          Sleep(Round(SecondsLeft(Deadline) * 1000));
    end;
  end;
  { the words of pysnmp }
  raise ESnmpTimeout.CreateFmt('No SNMP response received from %s before '
    + 'timeout', [FHost]);
end;

function NullBinds(const Oids: array of string): TSnmpBinds;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Oids));
  for I := 0 to High(Oids) do
    { a question needs names only }
    Result[I] := NullBind(Oids[I]);
end;

function TSnmpClient.Get(const Oids: array of string): TSnmpBinds;
begin
  Result := Ask(SNMP_GET, NullBinds(Oids)).Binds;
end;

function TSnmpClient.Get(const Oid: string): TSnmpBind;
var
  Binds: TSnmpBinds;
begin
  Binds := Get([Oid]);
  { an agent may answer anything }
  if Length(Binds) <> 1 then
    raise ESnmpFormError.Create('the answer does not fit the question');
  Result := Binds[0];
end;

function TSnmpClient.GetNext(const Oids: array of string): TSnmpBinds;
begin
  Result := Ask(SNMP_GETNEXT, NullBinds(Oids)).Binds;
end;

procedure NeedVersion2(Version: TSnmpVersion);
begin
  if Version = svV1 then
    raise EPyValueError.Create('version 1 of SNMP has no GETBULK');
end;

function TSnmpClient.GetBulk(NonRepeaters, MaxRepetitions: Integer;
  const Oids: array of string): TSnmpBinds;
begin
  NeedVersion2(FVersion);
  { the first oids once, the others again and again }
  Result := Ask(SNMP_GETBULK, NullBinds(Oids), NonRepeaters,
    MaxRepetitions).Binds;
end;

function TSnmpClient.DoWalk(const Root: string; Bulk: Boolean): TSnmpBinds;
var
  Answer: TSnmpMessage;
  Top, Last: string;
  Count, I: Integer;
begin
  Result := nil;
  Count := 0;
  Top := OidOf(Root);
  { each question begins behind the last answer }
  Last := Top;
  repeat
    if Bulk then
      { many rows at once }
      Answer := Ask(SNMP_GETBULK, NullBinds([Last]), 0, FMaxRepetitions)
    else
      { one after the other }
      Answer := Ask(SNMP_GETNEXT, NullBinds([Last]), 0, 0, True);
    { version 1 says so at its end }
    if Answer.ErrorStatus = ERR_NO_SUCH_NAME then
      Break;
    if Answer.ErrorStatus <> 0 then
      raise ESnmpStatus.Create(Answer.ErrorStatus, Answer.ErrorIndex, Last);
    if Answer.Binds = nil then
      Break;
    for I := 0 to High(Answer.Binds) do
    begin
      { the end of the tree, or an object behind it }
      if not Answer.Binds[I].Exists or not IsBelow(Answer.Binds[I].Oid, Top)
        then
      begin
        SetLength(Result, Count);
        Exit;
      end;
      { an agent that goes back would keep the walk going for ever }
      if CompareOid(Answer.Binds[I].Oid, Last) <= 0 then
        raise ESnmpError.CreateFmt('OID not increasing: %s after %s',
          [Answer.Binds[I].Oid, Last]);
      Last := Answer.Binds[I].Oid;
      { room for more }
      if Count = Length(Result) then
        SetLength(Result, Count * 2 + 16);
      Result[Count] := Answer.Binds[I];
      Inc(Count);
    end;
  until False;
  SetLength(Result, Count);
end;

function TSnmpClient.Walk(const Root: string): TSnmpBinds;
begin
  Result := DoWalk(Root, False);
end;

function TSnmpClient.BulkWalk(const Root: string): TSnmpBinds;
begin
  NeedVersion2(FVersion);
  Result := DoWalk(Root, True);
end;

function TSnmpClient.SetValues(const Binds: TSnmpBinds): TSnmpBinds;
begin
  Result := Ask(SNMP_SET, Binds).Binds;
end;

function TSnmpClient.SetValue(const Bind: TSnmpBind): TSnmpBind;
var
  Binds: TSnmpBinds;
begin
  SetLength(Binds, 1);
  Binds[0] := Bind;
  Binds := SetValues(Binds);
  if Length(Binds) <> 1 then
    raise ESnmpFormError.Create('the answer does not fit the question');
  Result := Binds[0];
end;

procedure TSnmpClient.Trap(const TrapOid: string; UpTime: UInt32;
  const Binds: TSnmpBinds);
var
  All: TSnmpBinds;
  I: Integer;
begin
  NeedVersion2(FVersion);
  SetLength(All, Length(Binds) + 2);
  { a trap of version 2c begins with these two }
  All[0] := TimeTicksBind(SYS_UP_TIME, UpTime);
  All[1] := OidBind(SNMP_TRAP_OID, TrapOid);
  for I := 0 to High(Binds) do
    All[I + 2] := Binds[I];
  Ask(SNMP_TRAP, All);
end;

function SnmpGet(const Host, Community, Oid: string; Port: Integer): string;
var
  Client: TSnmpClient;
begin
  Client := TSnmpClient.Create(Host, Community, svV2c, Port);
  try
    Result := Client.Get(Oid).Text;
  finally
    Client.Free;
  end;
end;

{ ---- The agent ---- }

constructor TSnmpAgent.Create(const ReadCommunity, WriteCommunity: string);
begin
  inherited Create;
  FReadCommunity := ReadCommunity;
  FWriteCommunity := WriteCommunity;
end;

destructor TSnmpAgent.Destroy;
begin
  FSocket.Free;
  inherited Destroy;
end;

{ the values stand in the order of the tree }
{ Index is where Oid stands or would stand }
function TSnmpAgent.Find(const Oid: string; out Index: Integer): Boolean;
var
  Low, High, Order: Integer;
begin
  { a binary search }
  Low := 0;
  High := Length(FBinds) - 1;
  while Low <= High do
  begin
    Index := (Low + High) div 2;
    Order := CompareOid(FBinds[Index].Oid, Oid);
    if Order = 0 then
      Exit(True);
    if Order < 0 then
      Low := Index + 1
    else
      High := Index - 1;
  end;
  { the place where it belongs }
  Index := Low;
  Result := False;
end;

procedure TSnmpAgent.Put(const Bind: TSnmpBind; Writable: Boolean);
var
  Index: Integer;
begin
  { a known value is replaced }
  if not Find(Bind.Oid, Index) then
  begin
    System.Insert(Bind, FBinds, Index);
    System.Insert(Writable, FWritable, Index);
  end;
  FBinds[Index] := Bind;
  FWritable[Index] := Writable;
end;

function TSnmpAgent.TryGet(const Oid: string; out Bind: TSnmpBind): Boolean;
var
  Index: Integer;
begin
  Bind := Default(TSnmpBind);
  Result := Find(OidOf(Oid), Index);
  if Result then
    Bind := FBinds[Index];
end;

function TSnmpAgent.Handle(const Wire: string): string;
var
  Question, Answer: TSnmpMessage;

  { version 1 refuses the whole question and gives it back }
  procedure Refuse(Status, Index: Integer);
  begin
    { the first error counts }
    if Answer.ErrorStatus <> 0 then
      Exit;
    Answer.ErrorStatus := Status;
    Answer.ErrorIndex := Index;
    Answer.Binds := Question.Binds;
  end;

  { the value after Oid }
  function Following(const Oid: string): TSnmpBind;
  var
    Index: Integer;
  begin
    { the value itself, or the place where it would stand }
    if Find(Oid, Index) then
      Inc(Index);
    { version 1 has no Counter64 }
    while (Question.Version = svV1) and (Index < Length(FBinds))
      and (FBinds[Index].Kind = SNMP_COUNTER64) do
      Inc(Index);
    { nothing behind it: the end of the view }
    if Index < Length(FBinds) then
      Exit(FBinds[Index]);
    Result.Oid := Oid;
    Result.Kind := SNMP_END_OF_MIB_VIEW;
    Result.Data := '';
  end;

  { whether the value at Index is a row of the object that Oid asks for }
  function Sibling(Index: Integer; const Oid: string): Boolean;
  begin
    Result := (Index >= 0) and (Index < Length(FBinds))
      { the same object up to the last dot }
      and IsBelow(FBinds[Index].Oid, System.Copy(Oid, 1,
      Oid.LastIndexOf('.')));
  end;

  procedure AnswerGet;
  var
    I, Index: Integer;
  begin
    for I := 0 to High(Question.Binds) do
      { version 1 cannot read a Counter64, so it does not exist there }
      if Find(Question.Binds[I].Oid, Index) and ((Question.Version <> svV1)
        or (FBinds[Index].Kind <> SNMP_COUNTER64)) then
        Answer.Binds[I] := FBinds[Index]
      else if Question.Version = svV1 then
        { the place counts from 1 }
        Refuse(ERR_NO_SUCH_NAME, I + 1)
      else
      begin
        Answer.Binds[I].Data := '';
        Answer.Binds[I].Kind := SNMP_NO_SUCH_OBJECT;
        { the object is there if another row of it is }
        if Sibling(Index - 1, Question.Binds[I].Oid)
          or Sibling(Index, Question.Binds[I].Oid) then
          Answer.Binds[I].Kind := SNMP_NO_SUCH_INSTANCE;
      end;
  end;

  procedure AnswerNext;
  var
    I: Integer;
  begin
    for I := 0 to High(Question.Binds) do
    begin
      Answer.Binds[I] := Following(Question.Binds[I].Oid);
      if not Answer.Binds[I].Exists and (Question.Version = svV1) then
        Refuse(ERR_NO_SUCH_NAME, I + 1);
    end;
  end;

  procedure AnswerBulk;
  var
    Row, I, Repeats, Fixed, Size: Integer;
    Last: array of string;
    Bind: TSnmpBind;
    Alive: Boolean;

    { False if the answer is full }
    function Append: Boolean;
    begin
      { about the size in the message }
      Inc(Size, Length(Bind.Oid) + Length(Bind.Data) + 8);
      { at least one value, however large it is }
      Result := (Size <= MAX_ANSWER) or (Answer.Binds = nil);
      if Result then
        System.Insert(Bind, Answer.Binds, Length(Answer.Binds));
    end;

  begin
    Answer.Binds := nil;
    Size := 0;
    { in GETBULK the places of the error hold the two numbers }
    Fixed := Question.ErrorStatus;
    { numbers from outside, so they are brought into range }
    if Fixed < 0 then
      Fixed := 0;
    if Fixed > Length(Question.Binds) then
      Fixed := Length(Question.Binds);
    Repeats := Question.ErrorIndex;
    { the first ones are asked once }
    for I := 0 to Fixed - 1 do
    begin
      Bind := Following(Question.Binds[I].Oid);
      if not Append then
        Exit;
    end;
    { the others go on, each from its last answer }
    Last := nil;
    SetLength(Last, Length(Question.Binds));
    for I := Fixed to High(Last) do
      Last[I] := Question.Binds[I].Oid;
    for Row := 1 to Repeats do
    begin
      Alive := False;
      for I := Fixed to High(Last) do
      begin
        Bind := Following(Last[I]);
        Last[I] := Bind.Oid;
        Alive := Alive or Bind.Exists;
        if not Append then
          Exit;
      end;
      { all have reached the end, so more rows would be the same }
      if not Alive then
        Exit;
    end;
  end;

  { all values or none }
  procedure AnswerSet;
  var
    I, Index: Integer;
    { an error of version 2c, and what version 1 calls it }
    procedure RefuseSet(Status: Integer);
    begin
      { version 1 has fewer names for errors }
      if Question.Version = svV1 then
        if Status = ERR_WRONG_TYPE then
          { badValue }
          Status := 3
        else
          Status := ERR_NO_SUCH_NAME;
      Refuse(Status, I + 1);
    end;
  begin
    { first all checks, then all changes }
    for I := 0 to High(Question.Binds) do
      if (FWriteCommunity = '') or (Question.Community <> FWriteCommunity) then
        RefuseSet(ERR_NO_ACCESS)
      else if not Find(Question.Binds[I].Oid, Index)
        or not FWritable[Index] then
        RefuseSet(ERR_NOT_WRITABLE)
      else if FBinds[Index].Kind <> Question.Binds[I].Kind then
        RefuseSet(ERR_WRONG_TYPE);
    if Answer.ErrorStatus = 0 then
      for I := 0 to High(Question.Binds) do
        if Find(Question.Binds[I].Oid, Index) then
          FBinds[Index] := Question.Binds[I];
  end;

begin
  try
    Question := DecodeMessage(Wire);
  except
    on E: ESnmpFormError do
      { what is no message gets no answer }
      Exit('');
  end;
  { who does not know the community gets no answer }
  if (Question.Community <> FReadCommunity) and ((FWriteCommunity = '')
    or (Question.Community <> FWriteCommunity)) then
    Exit('');
  { answers and traps are not for an agent }
  if not (Question.Kind in [SNMP_GET, SNMP_GETNEXT, SNMP_SET, SNMP_GETBULK])
    or ((Question.Kind = SNMP_GETBULK) and (Question.Version = svV1)) then
    Exit('');
  { the program can bring its values up to date }
  if Assigned(FOnRefresh) then
    FOnRefresh(Self);
  { number, version and community go back as they came }
  Answer := Question;
  Answer.Binds := System.Copy(Question.Binds);
  Answer.Kind := SNMP_RESPONSE;
  Answer.ErrorStatus := 0;
  Answer.ErrorIndex := 0;
  case Question.Kind of
    SNMP_GET: AnswerGet;
    SNMP_GETNEXT: AnswerNext;
    SNMP_GETBULK: AnswerBulk;
  else
    AnswerSet;
  end;
  Result := Answer.ToWire;
  { more does not fit into a datagram }
  if Length(Result) > 65000 then
  begin
    Answer.ErrorStatus := ERR_TOO_BIG;
    Answer.Binds := nil;
    Result := Answer.ToWire;
  end;
end;

procedure TSnmpAgent.Listen(const Address: string; APort: Integer);
var
  Place: TSockAddress;
begin
  { an agent can move to another place }
  FreeAndNil(FSocket);
  Place := Default(TSockAddress);
  FSocket := TPySocket.Create(FamilyOf(Address, APort, Place), SOCK_DGRAM);
  try
    FSocket.Bind(Place);
  except
    FreeAndNil(FSocket);
    raise;
  end;
end;

function TSnmpAgent.PortNumber: Integer;
begin
  if FSocket = nil then
    raise ESnmpError.Create('the agent does not listen');
  { with port 0 the system has chosen one }
  Result := FSocket.GetSockName.Port;
end;

function TSnmpAgent.ServeOne(Timeout: Double): Boolean;
var
  From: TSockAddress;
  Answer: string;
begin
  if FSocket = nil then
    raise ESnmpError.Create('the agent does not listen');
  FSocket.SetTimeout(Timeout);
  try
    Answer := Handle(FSocket.RecvFromStr(65535, From));
    { an empty answer means to stay silent }
    if Answer <> '' then
      FSocket.SendToStr(Answer, From);
    Result := True;
  except
    on E: EPyTimeoutError do
      { nothing has come }
      Result := False;
  end;
end;

end.
