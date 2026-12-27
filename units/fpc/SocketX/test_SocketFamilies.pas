program test_SocketFamilies;

{ The address families of SocketX beyond the internet and Unix ones: the C
  record of an address, the address in a C record, and the messages of
  CPython for addresses of the wrong kind, all from
  src/socket_families_goldens.py. The sockets are ordinary ones that are
  only said to be of the family, so the kernel need not know it. At the end
  come real sockets of the families that this computer has. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, SocketX, TestKit;

{$IFDEF LINUX}
{$I socket_families_goldens.inc}
{$ENDIF}

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  if Length(B) > 0 then
    SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

function Hex(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function UnHex(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) div 2 do
    Result := Result + AnsiChar(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function PackedText(Sock: TPySocket; const Addr: TSockAddress): string;
begin
  try
    Result := Hex(SocketX.SockAddrBytes(Sock, Addr));
  except
    on E: EPyError do
      Result := E.PyName + ': ' + E.Message;
  end;
end;

function UnpackedText(Sock: TPySocket; const Bytes: RawByteString): string;
begin
  try
    Result := SocketX.AddrRepr(SocketX.SockAddrFromBytes(Sock, Bytes));
  except
    on E: EPyError do
      Result := E.PyName + ': ' + E.Message;
  end;
end;

{$IFDEF LINUX}
const
  BdNames: array[0..23] of string = ('00:11:22:33:44:55',
    'aA:bB:Cc:0:1:fF', '1:2:3:4:5:6', '1:2:3:4:5', '1:2:3:4:5:6:7',
    '1:2:3:4:5:6 ', ' 1: 2:'#9'3:4:5:6', '1 :2:3:4:5:6',
    '0x1:0X2f:3:4:5:6', '+1:+2:3:4:5:6', '-1:2:3:4:5:6', '-0:2:3:4:5:6',
    '100:2:3:4:5:6', '1:2:3:4:5:100', '100000001:2:3:4:5:6',
    '10000000000000001:2:3:4:5:6', '000000000000000000001:2:3:4:5:6',
    '-FFFFFFFFFFFFFFFF:2:3:4:5:6', '', ':::::', '1:2:3:4:5:',
    '1-2-3-4-5-6', 'g:2:3:4:5:6', '1:2:3:4:5:6g');

var
  Addrs: array of TSockAddress;

procedure Add(const Addr: TSockAddress);
begin
  SetLength(Addrs, Length(Addrs) + 1);
  Addrs[High(Addrs)] := Addr;
end;

{ the same addresses, in the same order, as in the script }
procedure MakeAddrs;
var
  Other: TSockAddress;
  I: Integer;
begin
  Add(SocketX.NoAddr);
  Add(SocketX.UnixAddr('path'));
  Add(SocketX.UnixAddr(#0'name'));
  Add(SocketX.InetAddr('127.0.0.1', 80));
  Add(SocketX.InetAddr('', 0));
  Add(SocketX.InetAddr('127.0.0.1', -1));
  Add(SocketX.InetAddr('127.0.0.1', 65536));
  Add(SocketX.Inet6Addr('::1', 80));
  Add(SocketX.Inet6Addr('::1', 443, $FFFFF, 7));
  Add(SocketX.Inet6Addr('::1', 80, $100000, 0));
  Add(SocketX.Inet6Addr('::1', 70000));
  Other := SocketX.NoAddr;
  Other.Shape := asOther;
  Other.Family := 99;
  Other.Path := #1#2;
  Add(Other);
  Add(SocketX.NetlinkAddr(0, 0));
  Add(SocketX.NetlinkAddr(1, 2));
  Add(SocketX.VsockAddr(4294967295, 4294967294));
  Add(SocketX.QrtrAddr(305419896, 2596069104));
  Add(SocketX.PacketAddr('lo', 3));
  Add(SocketX.PacketAddr('lo', 2048, 4, 772, #1#2#3#4#5#6));
  Add(SocketX.PacketAddr('lo', 65535, 255, 65535, '12345678'));
  Add(SocketX.PacketAddr('lo', 1, 0, 0, '123456789'));
  Add(SocketX.PacketAddr('lo', -1));
  Add(SocketX.PacketAddr('lo', 65536));
  Add(SocketX.PacketAddr('lo', 1, 256, 65537));
  Add(SocketX.PacketAddr('lo', 1, -1, -2));
  Add(SocketX.PacketAddr('nosuchif0', 1));
  Add(SocketX.PacketAddr('', 1));
  Add(SocketX.PacketAddr('l'#0'o', 1));
  Add(SocketX.PacketAddr('nosuchif0nosuchif0nosuchif0', 1));
  Add(SocketX.TipcAddr(1, 10, 20, 30));
  Add(SocketX.TipcAddr(2, 10, 20, 30, 3));
  Add(SocketX.TipcAddr(3, 10, 20, 30, 1));
  Add(SocketX.TipcAddr(4, 10, 20, 30));
  Add(SocketX.TipcAddr(257, 10, 20, 30));
  Add(SocketX.TipcAddr(1, 10, 20, 30, 4294967295));
  Add(SocketX.TipcAddr(3, 4294967295, 4294967294, 0, 200));
  Add(SocketX.CanAddr(''));
  Add(SocketX.CanAddr('lo'));
  Add(SocketX.CanAddr('nosuchif0'));
  Add(SocketX.CanAddr('fifteen_letters'));
  Add(SocketX.CanAddr('sixteen__letters'));
  Add(SocketX.CanAddr('l'#0'o'));
  Add(SocketX.CanIsoTpAddr('', 1, 2));
  Add(SocketX.CanIsoTpAddr('lo', 4294967295, 305419896));
  Add(SocketX.CanIsoTpAddr('nosuchif0', 1, 2));
  Add(SocketX.CanIsoTpAddr('sixteen__letters', 1, 2));
  Add(SocketX.CanIsoTpAddr('l'#0'o', 1, 2));
  Add(SocketX.CanJ1939Addr('', 0, $40000, 255));
  Add(SocketX.CanJ1939Addr('lo', QWord($FFEEDDCCBBAA9988), $3FFFF, 254));
  Add(SocketX.CanJ1939Addr('nosuchif0', 1, 2, 3));
  Add(SocketX.CanJ1939Addr('sixteen__letters', 1, 2, 3));
  Add(SocketX.AlgAddr('hash', 'sha256'));
  Add(SocketX.AlgAddr('skcipher', 'cbc(aes)', 1, 2));
  Add(SocketX.AlgAddr('', '', 65535, 65535));
  Add(SocketX.AlgAddr('thirteen_char', StringOfChar('x', 63)));
  Add(SocketX.AlgAddr('fourteen_chars', 'x'));
  Add(SocketX.AlgAddr('hash', StringOfChar('x', 64)));
  Add(SocketX.AlgAddr('fourteen_chars', StringOfChar('x', 64)));
  Add(SocketX.AlgAddr('ha'#0'sh', 'x'));
  Add(SocketX.AlgAddr('hash', 'x'#0));
  Add(SocketX.HciAddr(0));
  Add(SocketX.HciAddr(1));
  Add(SocketX.HciAddr(65535));
  Add(SocketX.HyperVAddr('a', 'b'));
  for I := 0 to High(BdNames) do
    Add(SocketX.BluetoothAddr(BdNames[I], 5));
  Add(SocketX.BluetoothAddr('1:2:3:4:5:6', 255));
  Add(SocketX.BluetoothAddr('1:2:3:4:5:6', 256));
  Add(SocketX.BluetoothAddr('1:2:3:4:5:6', 65535));
  Add(SocketX.BluetoothAddr('1:2:3:4:5:6', 65536));
  Add(SocketX.BluetoothAddr('1:2:3:4:5:6', -1));
end;

{ a|b|c|rest; the rest may hold bars }
function Field(var Row: string): string;
var
  P: Integer;
begin
  P := Pos('|', Row);
  Result := Copy(Row, 1, P - 1);
  Delete(Row, 1, P);
end;

{ an ordinary socket that is said to be of the family }
function SocketOf(Family, Proto: Integer): TPySocket;
var
  Real: TPySocket;
begin
  Real := TPySocket.Create(AF_UNIX, SOCK_DGRAM);
  Result := TPySocket.CreateFd(Real.Detach, Family, SOCK_RAW, Proto);
  Real.Free;
end;

procedure TestGoldens;
var
  I, N, Family, Proto: Integer;
  Row, What, Bytes: string;
  Sock: TPySocket;
  Addr: TSockAddress;
begin
  MakeAddrs;
  for I := 0 to High(Packs) do
  begin
    Row := Packs[I];
    Family := StrToInt(Field(Row));
    Proto := StrToInt(Field(Row));
    N := StrToInt(Field(Row));
    { a name for the resolver }
    if Row = '-' then
      Continue;
    if N >= 1000 then
      Addr := SocketX.ScoAddr(BdNames[N - 1000])
    else
      Addr := Addrs[N];
    Sock := SocketOf(Family, Proto);
    What := Format('family %d, protocol %d, address %d %s', [Family, Proto,
      N, SocketX.AddrRepr(Addr)]);
    TestKit.CheckStr(Row, PackedText(Sock, Addr), What);
    Sock.Free;
  end;
  for I := 0 to High(Unpacks) do
  begin
    Row := Unpacks[I];
    Family := StrToInt(Field(Row));
    Proto := StrToInt(Field(Row));
    Bytes := Field(Row);
    { getsockname() asks for the length first }
    if Pos('getsockaddrlen', Row) > 0 then
      Continue;
    Sock := SocketOf(Family, Proto);
    TestKit.CheckStr(Row, UnpackedText(Sock, UnHex(Bytes)), Format(
      'family %d, protocol %d, record %s', [Family, Proto, Bytes]));
    Sock.Free;
  end;
end;

procedure TestControls;
var
  I, Op, Assoc: Integer;
  Row, Iv, S, Got: string;
begin
  for I := 0 to High(Controls) do
  begin
    Row := Controls[I];
    Op := StrToInt(Field(Row));
    Iv := Field(Row);
    S := Field(Row);
    if S = '' then
      Assoc := AssocLenNone
    else
      Assoc := StrToInt(S);
    try
      Got := Hex(StrOf(SocketX.AfAlgControl(Op,
        BytesOf(Iv), Assoc)));
    except
      on E: EPyError do
        Got := E.PyName + ': ' + E.Message;
    end;
    TestKit.CheckStr(Row, Got, 'sendmsg_afalg ' + Controls[I]);
  end;
end;

{ a call on a socket of a family that has no getsockaddrlen }
procedure TestUnknown;
var
  Sock: TPySocket;
  Msg: string;

  procedure Ask(Family, Proto: Integer; const Want: string);
  begin
    Sock := SocketOf(Family, Proto);
    try
      Msg := SocketX.AddrRepr(Sock.GetSockName);
    except
      on E: EPyOSError do
        Msg := E.Message;
    end;
    TestKit.CheckStr(Want, Msg, 'getsockname of an unknown kind');
    Sock.Free;
  end;

begin
  Ask(AF_IPX, 0, 'getsockaddrlen: bad family');
  Ask(AF_BLUETOOTH, 9, 'getsockaddrlen: unknown BT protocol');
end;

{ a socket of the family, or nil when this kernel does not have it }
function TryFamily(Family, Kind, Proto: Integer; const Name: string):
  TPySocket;
begin
  Result := nil;
  try
    Result := TPySocket.Create(Family, Kind, Proto);
  except
    on E: EPyOSError do
      WriteLn('no ', Name, ' here: ', E.Message);
  end;
end;

procedure TestNetlink;
var
  S: TPySocket;
  A, From: TSockAddress;
  Ask, Got: TByteArray;
begin
  { NETLINK_ROUTE }
  S := TryFamily(AF_NETLINK, SOCK_RAW, 0, 'AF_NETLINK');
  if S = nil then
    Exit;
  try
    S.SetTimeout(20);
    S.Bind(SocketX.NetlinkAddr(0, 0));
    A := S.GetSockName;
    TestKit.Check((A.Shape = asPair) and (A.Nums[0] > 0) and (A.Nums[1] = 0),
      'the kernel gives a number: ' + SocketX.AddrRepr(A));
    { nlmsghdr: length 20, type RTM_GETLINK, flags REQUEST and DUMP }
    Ask := BytesOf(#20#0#0#0 + #18#0 + #1#3 + #7#0#0#0 +
      #0#0#0#0 + #0#0#0#0);
    TestKit.CheckStr('20', IntToStr(S.SendTo(Ask, SocketX.NetlinkAddr(0, 0))),
      'the question for the interfaces');
    Got := S.RecvFrom(65536, From);
    TestKit.CheckStr('(0, 0)', SocketX.AddrRepr(From),
      'the answer of the kernel');
    TestKit.Check((Length(Got) > 16) and (Got[8] = 7), 'to this question');
  except
    on E: EPyOSError do
      WriteLn('AF_NETLINK cannot be used here: ', E.Message);
  end;
  S.Free;
end;

procedure TestPacket;
var
  S: TPySocket;
  A: TSockAddress;
begin
  { needs a privilege }
  S := TryFamily(AF_PACKET, SOCK_RAW, 0, 'AF_PACKET');
  if S = nil then
    Exit;
  TestKit.CheckStr('('''', 0, 0, 0, b'''')', SocketX.AddrRepr(S.GetSockName),
    'a new packet socket');
  try
    S.Bind(SocketX.PacketAddr('lo', ETHERTYPE_ARP));
    A := S.GetSockName;
    TestKit.CheckStr('(''lo'', 2054, 0, 772, b''\x00\x00\x00\x00\x00\x00'')',
      SocketX.AddrRepr(A), 'bound to the loopback interface');
  except
    on E: EPyOSError do
      WriteLn('AF_PACKET cannot be bound here: ', E.Message);
  end;
  S.Free;
end;

procedure TestVsock;
var
  S: TPySocket;
  A: TSockAddress;
begin
  S := TryFamily(AF_VSOCK, SOCK_STREAM, 0, 'AF_VSOCK');
  if S = nil then
    Exit;
  try
    S.Bind(SocketX.VsockAddr(VMADDR_CID_ANY, VMADDR_PORT_ANY));
    A := S.GetSockName;
    TestKit.Check((A.Shape = asPair) and (A.Nums[0] = VMADDR_CID_ANY) and
      (A.Nums[1] >= 1024), 'a vsock port: ' + SocketX.AddrRepr(A));
  except
    on E: EPyOSError do
      WriteLn('AF_VSOCK cannot be bound here: ', E.Message);
  end;
  S.Free;
end;

{ LinuxKernelCryptoAPI in Lib/test/test_socket.py }
function AlgSocket(const Kind, Name: string): TPySocket;
begin
  Result := TryFamily(AF_ALG, SOCK_SEQPACKET, 0, 'AF_ALG');
  if Result = nil then
    Exit;
  try
    Result.Bind(SocketX.AlgAddr(Kind, Name));
  except
    on E: EPyOSError do
    begin
      WriteLn(Name, ' is not there: ', E.Message);
      FreeAndNil(Result);
    end;
  end;
end;

procedure TestAlg;
var
  Algo, Op: TPySocket;
  A: TSockAddress;
begin
  Algo := AlgSocket('hash', 'sha256');
  if Algo <> nil then
  begin
    Op := Algo.Accept(A);
    TestKit.CheckStr('None', SocketX.AddrRepr(A), 'accept gives no address');
    Op.SendAllStr('abc');
    TestKit.CheckStr('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb4' +
      '10ff61f20015ad', Hex(Op.RecvStr(512)), 'sha256 by the kernel');
    Op.Free;
    Algo.Free;
  end;
  Algo := AlgSocket('skcipher', 'cbc(aes)');
  if Algo <> nil then
  begin
    Algo.SetSockOpt(SOL_ALG, ALG_SET_KEY,
      BytesOf(UnHex('06a9214036b8a15b512e03d534120006')));
    Op := Algo.Accept;
    TestKit.CheckStr('16', IntToStr(Op.SendMsgAfAlg(
      [BytesOf('Single block msg')], ALG_OP_ENCRYPT,
      BytesOf(UnHex('3dafba429d9eb430b422da802c9fac41')))),
      'sendmsg_afalg');
    TestKit.CheckStr('e353779c1079aeb82708942dbe77181a', Hex(Op.RecvStr(16)),
      'aes by the kernel');
    Op.Free;
    Algo.Free;
  end;
end;

procedure TestNotAlg;
var
  S: TPySocket;
  Msg: string;
begin
  S := TPySocket.Create;
  Msg := '';
  try
    S.SendMsgAfAlg([], ALG_OP_ENCRYPT);
  except
    on E: EPyOSError do
      Msg := E.Message;
  end;
  TestKit.CheckStr('algset is only supported for AF_ALG', Msg,
    'another family');
  S.Free;
end;
{$ENDIF}

{$IFDEF WINDOWS}
{ There is no recording from Windows here: these records are written after
  the C structures SOCKADDR_BTH and SOCKADDR_HV. }
type
  { on Windows a descriptor does not keep the protocol that is given }
  TSaidSocket = class(TPySocket)
    constructor CreateSaid(AFamily, AProto: Integer);
  end;

constructor TSaidSocket.CreateSaid(AFamily, AProto: Integer);
var
  Real: TPySocket;
begin
  inherited Create(AF_INET, SOCK_DGRAM);
  Real := TPySocket.Create(AF_INET, SOCK_DGRAM);
  { the first descriptor is not needed any more }
  Close;
  InitObject(Real.Detach, AFamily, SOCK_STREAM, AProto);
  Real.Free;
end;

procedure TestWindows;
const
  Vm = '00112233-4455-6677-8899-aabbccddeeff';
var
  S: TPySocket;

  procedure Say(Family, Proto: Integer);
  begin
    S := TSaidSocket.CreateSaid(Family, Proto);
  end;

begin
  Say(AF_BLUETOOTH, BTPROTO_RFCOMM);
  TestKit.CheckStr('2000' + '5544332211000000' + StringOfChar('0', 32) +
    '07000000',
    PackedText(S, SocketX.BluetoothAddr('00:11:22:33:44:55', 7)),
    'SOCKADDR_BTH');
  TestKit.CheckStr('(''00:11:22:33:44:55'', 7)', UnpackedText(S, UnHex('2000' +
    '5544332211000000' + StringOfChar('0', 32) + '07000000')),
    'SOCKADDR_BTH to an address');
  TestKit.CheckStr('OSError: bad bluetooth address', PackedText(S,
    SocketX.BluetoothAddr('00:11:22:33:44', 7)), 'a short address');
  TestKit.CheckStr('OSError: bind(): wrong format', PackedText(S,
    SocketX.UnixAddr('x')), 'no pair');
  S.Free;
  Say(AF_BLUETOOTH, 0);
  TestKit.CheckStr('OSError: bind(): unknown Bluetooth protocol', PackedText(S,
    SocketX.BluetoothAddr('00:11:22:33:44:55', 7)), 'only RFCOMM');
  S.Free;
  Say(AF_HYPERV, HV_PROTOCOL_RAW);
  TestKit.CheckStr('22000000' + '33221100554477668899aabbccddeeff' +
    '898bdb90350d794f8ce949ea0ac8b7cd', PackedText(S,
    SocketX.HyperVAddr(Vm, HV_GUID_CHILDREN)), 'SOCKADDR_HV');
  TestKit.CheckStr('(''' + Vm + ''', ''' + LowerCase(HV_GUID_CHILDREN) + ''')',
    UnpackedText(S, UnHex('22000000' + '33221100554477668899aabbccddeeff' +
    '898bdb90350d794f8ce949ea0ac8b7cd')), 'SOCKADDR_HV to an address');
  TestKit.CheckStr('ValueError: bind(): AF_HYPERV address vm_id is not a ' +
    'valid UUID string', PackedText(S, SocketX.HyperVAddr('x', Vm)),
    'a bad vm_id');
  TestKit.CheckStr('ValueError: bind(): AF_HYPERV address service_id is not ' +
    'a valid UUID string', PackedText(S, SocketX.HyperVAddr(Vm, '')),
    'a bad service_id');
  TestKit.CheckStr('TypeError: bind(): AF_HYPERV address must be tuple, ' +
    'not str',
    PackedText(S, SocketX.UnixAddr('x')), 'no tuple');
  TestKit.CheckStr('TypeError: AF_HYPERV address must be a str tuple (vm_id, ' +
    'service_id)', PackedText(S, SocketX.InetAddr('x', 1)), 'a number');
  S.Free;
  Say(AF_HYPERV, 5);
  TestKit.CheckStr('OSError: bind(): unsupported AF_HYPERV protocol: 5',
    PackedText(S, SocketX.HyperVAddr(Vm, Vm)), 'another protocol');
  S.Free;
end;
{$ENDIF}

begin
  {$IFDEF LINUX}
  TestGoldens;
  TestControls;
  TestUnknown;
  TestNetlink;
  TestPacket;
  TestVsock;
  TestAlg;
  TestNotAlg;
  {$ENDIF}
  {$IFDEF WINDOWS}
  TestWindows;
  {$ENDIF}
  TestKit.Check(SocketX.SameAddr(SocketX.VsockAddr(1, 2),
    SocketX.VsockAddr(1, 2)) and not SocketX.SameAddr(
    SocketX.VsockAddr(1, 2), SocketX.VsockAddr(1, 3)), 'the numbers count');
  Halt(TestKit.TestFinish);
end.
