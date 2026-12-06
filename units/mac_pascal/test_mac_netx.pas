program test_mac_netx;

{ Console test runner for the mac_netx unit (Macintosh Pascal).
  Goldens mirror the FPC NetX unit tests.
  Build: fpc mac_streamx.pas, then mac_netx.pas, then this test.
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_streamx, mac_netx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, Server, Accepted, Client: mac_Socket;
  Addr: mac_NAddress;
  Data: mac_ByteChunk;
  Text: string;
  ByteVal: Byte;
  N: Integer;
  Ok: Boolean;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Ok := mac_NetIPv4Address('192.168.0.1', 23, Addr);
  Check(Ok, 'ipv4 address ok');
  mac_NetAddressToString(Addr, Text);
  Check(Text = '192.168.0.1:23', 'ipv4 address string golden');
  Check(mac_NetParseAddress('example.com:8080', Addr), 'parse host ok');
  Check((Addr.Host = 'example.com') and (Addr.Port = 8080),
    'parse hostname golden');
  Check(mac_NetParseAddress('127.0.0.1:9000', Addr), 'parse ipv4 ok');
  Check(not mac_NetIPv4Address('256.0.0.1', 23, Addr), 'octet range fails');
  Check(not mac_NetIPv4Address('127.0.0.1', 70000, Addr),
    'port range fails');
  Check(not mac_NetParseAddress('no-port-here', Addr),
    'parse without port fails');

  A := mac_NetSocketCreate;
  Check(not mac_NetIsConnected(A), 'created closed golden');
  Check(not mac_NetSendString(A, 'hello', N), 'send on closed fails');

  mac_NetLoopbackPair(A, B);
  Check(mac_NetIsConnected(A) and mac_NetIsConnected(B),
    'loopback pair golden');
  Check(mac_NetAvailable(A) = 0, 'loopback empty golden');
  Check(mac_NetSendString(A, 'hello', N), 'send ok');
  Check(N = 5, 'send count golden');
  Check(mac_NetAvailable(B) = 5, 'peer available golden');
  Check(mac_NetPeekByte(B, ByteVal) and (ByteVal = 104), 'peek golden');
  N := mac_NetRecvString(B, 3, Text);
  Check((N = 3) and (Text = 'hel'), 'recv partial golden');
  N := mac_NetRecvString(B, 10, Text);
  Check((N = 2) and (Text = 'lo'), 'recv clamp golden');
  N := mac_NetRecv(B, 10, Data);
  Check(N = 0, 'recv empty nonblocking golden');
  mac_NetSendString(B, 'world', N);
  N := mac_NetRecvString(A, 5, Text);
  Check(Text = 'world', 'reverse direction golden');
  mac_NetClose(A);
  Check(not mac_NetIsConnected(A), 'close golden');
  Check(not mac_NetSendString(A, 'x', N), 'send after close fails');
  mac_NetClose(B);

  Server := mac_NetSocketCreate;
  Ok := mac_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(mac_NetBind(Server, Addr), 'bind ok');
  Check(mac_NetLocalAddress(Server, Addr) and (Addr.Port = 19001),
    'bound address golden');
  Check(mac_NetListen(Server), 'listen ok');
  Check(mac_NetIsListening(Server), 'listening golden');
  Check(not mac_NetAccept(Server, Accepted), 'accept none pending fails');
  Check(mac_LastError = mac_NErrNoPending, 'accept error code');
  Client := mac_NetSocketCreate;
  Ok := mac_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(mac_NetConnect(Client, Addr), 'connect ok');
  Check(mac_NetIsConnected(Client), 'client connected golden');
  Check(mac_NetRemoteAddress(Client, Addr) and (Addr.Port = 19001),
    'client remote golden');
  Check(mac_NetAccept(Server, Accepted), 'accept ok');
  Check(mac_NetIsConnected(Accepted), 'accepted connected golden');
  mac_NetSendString(Client, 'ping', N);
  N := mac_NetRecvString(Accepted, 4, Text);
  Check(Text = 'ping', 'client to accepted golden');
  mac_NetSendString(Accepted, 'pong', N);
  N := mac_NetRecvString(Client, 4, Text);
  Check(Text = 'pong', 'accepted to client golden');
  mac_NetClose(Client);
  mac_NetClose(Accepted);

  Client := mac_NetSocketCreate;
  Ok := mac_NetIPv4Address('127.0.0.1', 19999, Addr);
  Check(not mac_NetConnect(Client, Addr), 'connect refused fails');
  Check(mac_LastError = mac_NErrRefused, 'refused error code');
  mac_NetClose(Server);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
