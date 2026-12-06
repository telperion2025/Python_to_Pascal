program test_NetX;

{ Console test runner for the NetX unit.
  Builds: fpc -Fu../StreamX NetX.pas && fpc -Fu../StreamX test_NetX.pas
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, StreamX, NetX;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

var
  A, B, Server, Accepted, Client: TNetSocket;
  Addr: TNetAddress;
  Data: TByteArray;
  Text: string;
  Raised: Boolean;
  ByteVal: Byte;
  N: Integer;

begin
  PassCount := 0;
  FailCount := 0;

  // Addresses
  Addr := NetIPv4Address('192.168.0.1', 23);
  Check(NetAddressToString(Addr) = '192.168.0.1:23',
    'ipv4 address string');
  Addr := NetParseAddress('example.com:8080');
  Check((Addr.Host = 'example.com') and (Addr.Port = 8080),
    'parse hostname address');
  Addr := NetParseAddress('127.0.0.1:9000');
  Check((Addr.Host = '127.0.0.1') and (Addr.Port = 9000),
    'parse ipv4 address');
  Raised := False;
  try
    NetIPv4Address('256.0.0.1', 23);
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'ipv4 octet range raises');
  Raised := False;
  try
    NetIPv4Address('127.0.0.1', 70000);
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'port range raises');
  Raised := False;
  try
    NetParseAddress('no-port-here');
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'parse without port raises');

  // Closed socket errors
  A := NetSocketCreate;
  Check(not NetIsConnected(A), 'created socket closed');
  Raised := False;
  try
    NetSendString(A, 'hello');
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'send on closed raises');
  Raised := False;
  try
    NetRemoteAddress(A);
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'remote address of unconnected raises');

  // Loopback pair
  NetLoopbackPair(A, B);
  Check(NetIsConnected(A) and NetIsConnected(B), 'loopback pair connected');
  Check(NetAvailable(A) = 0, 'loopback initially empty');
  N := NetSendString(A, 'hello');
  Check(N = 5, 'send returns byte count');
  Check(NetAvailable(B) = 5, 'peer sees available bytes');
  Check(NetPeekByte(B, ByteVal) and (ByteVal = Ord('h')), 'peek byte');
  N := NetRecvString(B, 3, Text);
  Check((N = 3) and (Text = 'hel'), 'recv partial');
  N := NetRecvString(B, 10, Text);
  Check((N = 2) and (Text = 'lo'), 'recv clamps to available');
  N := NetRecv(B, 10, Data);
  Check(N = 0, 'recv empty returns 0 (non-blocking)');
  NetSendString(B, 'world');
  N := NetRecvString(A, 5, Text);
  Check(Text = 'world', 'reverse direction works');
  NetClose(A);
  Check(not NetIsConnected(A), 'close disconnects');
  Raised := False;
  try
    NetSendString(A, 'x');
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'send after close raises');
  NetClose(B);

  // Listen / connect / accept flow
  Server := NetSocketCreate;
  NetBind(Server, NetIPv4Address('127.0.0.1', 19001));
  Check(NetLocalAddress(Server).Port = 19001, 'bound local address');
  NetListen(Server);
  Check(NetIsListening(Server), 'listening state');
  Raised := False;
  try
    NetAccept(Server, Accepted);
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'accept with none pending raises');
  Client := NetSocketCreate;
  NetConnect(Client, NetIPv4Address('127.0.0.1', 19001));
  Check(NetIsConnected(Client), 'client connected');
  Check(NetRemoteAddress(Client).Port = 19001, 'client remote port');
  NetAccept(Server, Accepted);
  Check(NetIsConnected(Accepted), 'accepted socket connected');
  NetSendString(Client, 'ping');
  N := NetRecvString(Accepted, 4, Text);
  Check(Text = 'ping', 'client to accepted direction');
  NetSendString(Accepted, 'pong');
  N := NetRecvString(Client, 4, Text);
  Check(Text = 'pong', 'accepted to client direction');
  NetClose(Client);
  NetClose(Accepted);

  // Connection refused when nobody listens
  Client := NetSocketCreate;
  Raised := False;
  try
    NetConnect(Client, NetIPv4Address('127.0.0.1', 19999));
  except
    on E: ENetError do
      Raised := True;
  end;
  Check(Raised, 'connect refused raises');
  NetClose(Server);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
