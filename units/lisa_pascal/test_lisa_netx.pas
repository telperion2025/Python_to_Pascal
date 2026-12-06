program test_lisa_netx;

{ Console test runner for the lisa_netx unit (Lisa Pascal).
  Goldens mirror the FPC NetX unit tests.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_streamx, lisa_netx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, Server, Accepted, Client: lisa_Socket;
  Addr: lisa_NAddress;
  Data: lisa_ByteChunk;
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

  Ok := lisa_NetIPv4Address('192.168.0.1', 23, Addr);
  Check(Ok, 'ipv4 address ok');
  lisa_NetAddressToString(Addr, Text);
  Check(Text = '192.168.0.1:23', 'ipv4 address string golden');
  Check(lisa_NetParseAddress('example.com:8080', Addr), 'parse host ok');
  Check((Addr.Host = 'example.com') and (Addr.Port = 8080),
    'parse hostname golden');
  Check(lisa_NetParseAddress('127.0.0.1:9000', Addr), 'parse ipv4 ok');
  Check(not lisa_NetIPv4Address('256.0.0.1', 23, Addr), 'octet range fails');
  Check(not lisa_NetIPv4Address('127.0.0.1', 70000, Addr),
    'port range fails');
  Check(not lisa_NetParseAddress('no-port-here', Addr),
    'parse without port fails');

  A := lisa_NetSocketCreate;
  Check(not lisa_NetIsConnected(A), 'created closed golden');
  Check(not lisa_NetSendString(A, 'hello', N), 'send on closed fails');

  lisa_NetLoopbackPair(A, B);
  Check(lisa_NetIsConnected(A) and lisa_NetIsConnected(B),
    'loopback pair golden');
  Check(lisa_NetAvailable(A) = 0, 'loopback empty golden');
  Check(lisa_NetSendString(A, 'hello', N), 'send ok');
  Check(N = 5, 'send count golden');
  Check(lisa_NetAvailable(B) = 5, 'peer available golden');
  Check(lisa_NetPeekByte(B, ByteVal) and (ByteVal = 104), 'peek golden');
  N := lisa_NetRecvString(B, 3, Text);
  Check((N = 3) and (Text = 'hel'), 'recv partial golden');
  N := lisa_NetRecvString(B, 10, Text);
  Check((N = 2) and (Text = 'lo'), 'recv clamp golden');
  N := lisa_NetRecv(B, 10, Data);
  Check(N = 0, 'recv empty nonblocking golden');
  lisa_NetSendString(B, 'world', N);
  N := lisa_NetRecvString(A, 5, Text);
  Check(Text = 'world', 'reverse direction golden');
  lisa_NetClose(A);
  Check(not lisa_NetIsConnected(A), 'close golden');
  Check(not lisa_NetSendString(A, 'x', N), 'send after close fails');
  lisa_NetClose(B);

  Server := lisa_NetSocketCreate;
  Ok := lisa_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(lisa_NetBind(Server, Addr), 'bind ok');
  Check(lisa_NetLocalAddress(Server, Addr) and (Addr.Port = 19001),
    'bound address golden');
  Check(lisa_NetListen(Server), 'listen ok');
  Check(lisa_NetIsListening(Server), 'listening golden');
  Check(not lisa_NetAccept(Server, Accepted), 'accept none pending fails');
  Check(lisa_LastError = lisa_NErrNoPending, 'accept error code');
  Client := lisa_NetSocketCreate;
  Ok := lisa_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(lisa_NetConnect(Client, Addr), 'connect ok');
  Check(lisa_NetIsConnected(Client), 'client connected golden');
  Check(lisa_NetRemoteAddress(Client, Addr) and (Addr.Port = 19001),
    'client remote golden');
  Check(lisa_NetAccept(Server, Accepted), 'accept ok');
  Check(lisa_NetIsConnected(Accepted), 'accepted connected golden');
  lisa_NetSendString(Client, 'ping', N);
  N := lisa_NetRecvString(Accepted, 4, Text);
  Check(Text = 'ping', 'client to accepted golden');
  lisa_NetSendString(Accepted, 'pong', N);
  N := lisa_NetRecvString(Client, 4, Text);
  Check(Text = 'pong', 'accepted to client golden');
  lisa_NetClose(Client);
  lisa_NetClose(Accepted);

  Client := lisa_NetSocketCreate;
  Ok := lisa_NetIPv4Address('127.0.0.1', 19999, Addr);
  Check(not lisa_NetConnect(Client, Addr), 'connect refused fails');
  Check(lisa_LastError = lisa_NErrRefused, 'refused error code');
  lisa_NetClose(Server);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
