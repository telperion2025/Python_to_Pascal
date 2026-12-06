program test_tp_netx;

{ Console test runner for the tp_netx unit (Turbo Pascal).
  Goldens mirror the FPC NetX unit tests.
  Build: fpc tp_streamx.pas, then tp_netx.pas, then this test.
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_streamx, tp_netx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, Server, Accepted, Client: tp_Socket;
  Addr: tp_NAddress;
  Data: tp_ByteChunk;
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

  Ok := tp_NetIPv4Address('192.168.0.1', 23, Addr);
  Check(Ok, 'ipv4 address ok');
  tp_NetAddressToString(Addr, Text);
  Check(Text = '192.168.0.1:23', 'ipv4 address string golden');
  Check(tp_NetParseAddress('example.com:8080', Addr), 'parse host ok');
  Check((Addr.Host = 'example.com') and (Addr.Port = 8080),
    'parse hostname golden');
  Check(tp_NetParseAddress('127.0.0.1:9000', Addr), 'parse ipv4 ok');
  Check(not tp_NetIPv4Address('256.0.0.1', 23, Addr), 'octet range fails');
  Check(not tp_NetIPv4Address('127.0.0.1', 70000, Addr),
    'port range fails');
  Check(not tp_NetParseAddress('no-port-here', Addr),
    'parse without port fails');

  A := tp_NetSocketCreate;
  Check(not tp_NetIsConnected(A), 'created closed golden');
  Check(not tp_NetSendString(A, 'hello', N), 'send on closed fails');

  tp_NetLoopbackPair(A, B);
  Check(tp_NetIsConnected(A) and tp_NetIsConnected(B),
    'loopback pair golden');
  Check(tp_NetAvailable(A) = 0, 'loopback empty golden');
  Check(tp_NetSendString(A, 'hello', N), 'send ok');
  Check(N = 5, 'send count golden');
  Check(tp_NetAvailable(B) = 5, 'peer available golden');
  Check(tp_NetPeekByte(B, ByteVal) and (ByteVal = 104), 'peek golden');
  N := tp_NetRecvString(B, 3, Text);
  Check((N = 3) and (Text = 'hel'), 'recv partial golden');
  N := tp_NetRecvString(B, 10, Text);
  Check((N = 2) and (Text = 'lo'), 'recv clamp golden');
  N := tp_NetRecv(B, 10, Data);
  Check(N = 0, 'recv empty nonblocking golden');
  tp_NetSendString(B, 'world', N);
  N := tp_NetRecvString(A, 5, Text);
  Check(Text = 'world', 'reverse direction golden');
  tp_NetClose(A);
  Check(not tp_NetIsConnected(A), 'close golden');
  Check(not tp_NetSendString(A, 'x', N), 'send after close fails');
  tp_NetClose(B);

  Server := tp_NetSocketCreate;
  Ok := tp_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(tp_NetBind(Server, Addr), 'bind ok');
  Check(tp_NetLocalAddress(Server, Addr) and (Addr.Port = 19001),
    'bound address golden');
  Check(tp_NetListen(Server), 'listen ok');
  Check(tp_NetIsListening(Server), 'listening golden');
  Check(not tp_NetAccept(Server, Accepted), 'accept none pending fails');
  Check(tp_LastError = tp_NErrNoPending, 'accept error code');
  Client := tp_NetSocketCreate;
  Ok := tp_NetIPv4Address('127.0.0.1', 19001, Addr);
  Check(tp_NetConnect(Client, Addr), 'connect ok');
  Check(tp_NetIsConnected(Client), 'client connected golden');
  Check(tp_NetRemoteAddress(Client, Addr) and (Addr.Port = 19001),
    'client remote golden');
  Check(tp_NetAccept(Server, Accepted), 'accept ok');
  Check(tp_NetIsConnected(Accepted), 'accepted connected golden');
  tp_NetSendString(Client, 'ping', N);
  N := tp_NetRecvString(Accepted, 4, Text);
  Check(Text = 'ping', 'client to accepted golden');
  tp_NetSendString(Accepted, 'pong', N);
  N := tp_NetRecvString(Client, 4, Text);
  Check(Text = 'pong', 'accepted to client golden');
  tp_NetClose(Client);
  tp_NetClose(Accepted);

  Client := tp_NetSocketCreate;
  Ok := tp_NetIPv4Address('127.0.0.1', 19999, Addr);
  Check(not tp_NetConnect(Client, Addr), 'connect refused fails');
  Check(tp_LastError = tp_NErrRefused, 'refused error code');
  tp_NetClose(Server);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
