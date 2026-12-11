program test_HarnessX;

{ Console test runner for the HarnessX unit.
  Build: fpc -Fu../StreamX -Fu../NetX -Fu../TelnetX HarnessX.pas, then test.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, StreamX, NetX, NetXSockets, TelnetX, HarnessX;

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

{ Real-TCP connect is async: poll accept briefly instead of racing it. }
procedure AcceptWhenReady(ListenSock: TNetSocket; out AcceptedSock: TNetSocket);
var
  I: Integer;
begin
  for I := 1 to 1000 do
  begin
    try
      NetAccept(ListenSock, AcceptedSock);
      Exit;
    except
      on E: ENetError do
        Sleep(1);
    end;
  end;
  NetAccept(ListenSock, AcceptedSock);  { final attempt raises if still none }
end;

function PumpServerUntil(var S: TSession; const Needle: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to 1000 do
  begin
    SessionPumpServer(S);
    if Pos(Needle, SessionServerText(S)) > 0 then
      Exit(True);
    Sleep(1);
  end;
  Result := False;
end;

function PumpClientUntil(var S: TSession; const Needle: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to 1000 do
  begin
    SessionPumpClient(S);
    if Pos(Needle, SessionClientText(S)) > 0 then
      Exit(True);
    Sleep(1);
  end;
  Result := False;
end;

var
  S: TSession;
  Raw: TByteArray;
  N: Integer;
  Listener, Client, Accepted: TNetSocket;

begin
  PassCount := 0;
  FailCount := 0;

  SessionInit(S, 20, 5);
  Check(NetIsConnected(S.Client) and NetIsConnected(S.Server),
    'session ends connected');
  Check(SessionServerText(S) = '', 'server log initially empty');

  { Client command reaches the server log and screen }
  SessionClientSendString(S, 'ls -l');
  N := SessionPumpServer(S);
  Check(N = 5, 'server pumped 5 bytes');
  Check(SessionServerText(S) = 'ls -l', 'server received command golden');
  Check(TerminalLine(S.ServerScreen, 0) = 'ls -l',
    'server screen shows command golden');

  { 0xFF byte in data survives escaping end to end }
  SetLength(Raw, 3);
  Raw[0] := Ord('A');
  Raw[1] := 255;
  Raw[2] := Ord('B');
  SessionClientSendBytes(S, Raw);
  SessionPumpServer(S);
  Check(Length(SessionServerText(S)) = 8, 'escaped byte logged');
  Check(SessionServerText(S)[7] = Char(255), 'escaped 255 intact golden');
  Check(SessionServerText(S)[8] = 'B', 'byte after 255 intact golden');

  { Server output reaches the client screen }
  SessionServerSendString(S, 'READY');
  N := SessionPumpClient(S);
  Check(N = 5, 'client pumped 5 bytes');
  Check(SessionClientText(S) = 'READY', 'client received banner golden');
  Check(TerminalLine(S.ClientScreen, 0) = 'READY',
    'client screen shows banner golden');

  { Negotiation: client sends IAC WILL ECHO raw; server auto-DO }
  SetLength(Raw, 3);
  Raw[0] := 255; Raw[1] := 251; Raw[2] := 1;
  SessionClientSendRaw(S, Raw);
  SessionPumpServer(S);
  Check(S.ServerNegotiations = 1, 'server saw negotiation');
  Check((S.LastServerNegCommand = 251) and
    (S.LastServerNegOption = 1), 'server negotiation recorded golden');
  SessionPumpClient(S);
  Check(S.ClientNegotiations = 1, 'client saw reply negotiation');
  Check((S.LastClientNegCommand = 253) and
    (S.LastClientNegOption = 1), 'auto DO ECHO reply golden');

  { Split negotiation across sends buffers in the parser }
  SetLength(Raw, 1);
  Raw[0] := 255;
  SessionClientSendRaw(S, Raw);
  SessionPumpServer(S);
  Check(S.ServerNegotiations = 1, 'split negotiation not yet complete');
  SetLength(Raw, 2);
  Raw[0] := 253; Raw[1] := 3;
  SessionClientSendRaw(S, Raw);
  SessionPumpServer(S);
  Check(S.ServerNegotiations = 2, 'split negotiation completed golden');
  Check((S.LastServerNegCommand = 253) and
    (S.LastServerNegOption = 3), 'split negotiation recorded golden');
  { DO SGA not in accept policy -> WONT reply on client }
  SessionPumpClient(S);
  Check((S.LastClientNegCommand = 252) and
    (S.LastClientNegOption = 3), 'auto WONT reply golden');

  { AcceptEcho policy off flips the WILL ECHO reply to DONT }
  S.AcceptEcho := False;
  SetLength(Raw, 3);
  Raw[0] := 255; Raw[1] := 251; Raw[2] := 1;
  SessionClientSendRaw(S, Raw);
  SessionPumpServer(S);
  SessionPumpClient(S);
  Check((S.LastClientNegCommand = 254) and
    (S.LastClientNegOption = 1), 'policy-off DONT reply golden');

  { Empty pumps return 0 }
  Check(SessionPumpServer(S) = 0, 'empty server pump');
  Check(SessionPumpClient(S) = 0, 'empty client pump');

  { Session over a real TCP transport (NetXSockets) }
  Listener := NetSocketsCreate;
  NetBind(Listener, NetIPv4Address('127.0.0.1', 19121));
  NetListen(Listener);
  Client := NetSocketsCreate;
  NetConnect(Client, NetIPv4Address('127.0.0.1', 19121));
  AcceptWhenReady(Listener, Accepted);
  Check(NetIsConnected(Client) and NetIsConnected(Accepted),
    'tcp session ends connected');
  SessionInitWithSockets(S, Client, Accepted, 20, 5);
  Check(SessionServerText(S) = '', 'tcp server log initially empty');
  SessionClientSendString(S, 'tcp hello');
  Check(PumpServerUntil(S, 'tcp hello'), 'tcp client text reaches server');
  SessionServerSendString(S, 'tcp reply');
  Check(PumpClientUntil(S, 'tcp reply'), 'tcp server text reaches client');
  SetLength(Raw, 3);
  Raw[0] := 255; Raw[1] := 253; Raw[2] := 1;
  SessionClientSendRaw(S, Raw);
  for N := 1 to 1000 do
  begin
    SessionPumpServer(S);
    if S.ServerNegotiations >= 1 then
      Break;
    Sleep(1);
  end;
  Check(S.ServerNegotiations >= 1, 'tcp negotiation seen by server');
  for N := 1 to 1000 do
  begin
    SessionPumpClient(S);
    if S.ClientNegotiations >= 1 then
      Break;
    Sleep(1);
  end;
  Check(S.ClientNegotiations >= 1, 'tcp negotiation reply seen by client');
  NetClose(Client);
  NetClose(Accepted);
  NetClose(Listener);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
