unit HarnessX;

{ HarnessX - Mac-Pi telnet harness session layer (own infrastructure).

  Composes the Field B stack (NetX transport + TelnetX protocol +
  StreamX buffers) into a client/server session: the client sends
  command bytes (data-escaped), the server end parses them with the
  TelnetX IAC parser, answers negotiation with the TelnetX responder
  policy, and mirrors data into a server-side terminal; the server
  sends output back the same way and the client end renders it.

  v0.1 transport is the NetX in-process loopback pair. Real wire
  transports (FPC Sockets / MacTCP / Lisa serial) plug in behind the
  NetX socket shape without changing this layer: SessionInitWithSockets
  takes an already-connected client/server pair (for example one end of
  a NetXSockets listener/accept and its connecting peer). This unit is
  original project work (MIT); not a CPython port.

  Layers: portable core over NetX + TelnetX. Down-port seams:
    - exceptions -> error codes (raise sites are marked in NetX) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, StreamX, NetX, TelnetX;

type
  EHarnessError = class(EArgumentException);

  TSession = record
    Client: TNetSocket;
    Server: TNetSocket;
    ServerParser: TTelnetParser;
    ClientParser: TTelnetParser;
    ServerScreen: TTerminal;
    ClientScreen: TTerminal;
    ServerReceived: string;   { all data bytes received by server }
    ClientReceived: string;   { all data bytes received by client }
    ServerNegotiations: Integer;
    ClientNegotiations: Integer;
    LastServerNegCommand: Byte;
    LastServerNegOption: Byte;
    LastClientNegCommand: Byte;
    LastClientNegOption: Byte;
    AcceptEcho: Boolean;
  end;

procedure SessionInit(var S: TSession; Width, Height: Integer);
procedure SessionInitWithSockets(var S: TSession;
  const Client, Server: TNetSocket; Width, Height: Integer);
procedure SessionClientSendString(var S: TSession; const Text: string);
procedure SessionClientSendBytes(var S: TSession;
  const Data: TByteArray);
procedure SessionClientSendRaw(var S: TSession;
  const Data: TByteArray);   { unescaped protocol bytes }
procedure SessionServerSendString(var S: TSession; const Text: string);
procedure SessionServerSendRaw(var S: TSession;
  const Data: TByteArray);
function SessionPumpServer(var S: TSession): Integer;
function SessionPumpClient(var S: TSession): Integer;
function SessionServerText(const S: TSession): string;
function SessionClientText(const S: TSession): string;

implementation

function BytesToString(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data));
  { the bytes as they are }
  for I := 1 to Length(Data) do
    Result[I] := Char(Data[I - 1]);
end;

procedure HandleEvents(var S: TSession; IsServer: Boolean;
  const Events: TTelnetEvents);
var
  I: Integer;
  Resp: TByteArray;
  Accept: Boolean;
begin
  { what the parser has found in the data }
  for I := 0 to High(Events) do
    case Events[I].Kind of
      tekData:
        begin
          if IsServer then
          begin
            S.ServerReceived := S.ServerReceived +
              BytesToString(Events[I].Data);
            { the screen shows the text as a terminal would }
            TerminalFeed(S.ServerScreen, BytesToString(Events[I].Data));
          end
          else
          begin
            S.ClientReceived := S.ClientReceived +
              BytesToString(Events[I].Data);
            TerminalFeed(S.ClientScreen, BytesToString(Events[I].Data));
          end;
        end;
      tekNegotiation:
        begin
          if IsServer then
          begin
            { keep the last one, so that a test can look at it }
            Inc(S.ServerNegotiations);
            S.LastServerNegCommand := Events[I].Command;
            S.LastServerNegOption := Events[I].Option;
          end
          else
          begin
            Inc(S.ClientNegotiations);
            S.LastClientNegCommand := Events[I].Command;
            S.LastClientNegOption := Events[I].Option;
          end;
          { Only the server end auto-responds in v0.1 }
          if IsServer then
          begin
            { option 1 is the echo; all others are refused }
            Accept := S.AcceptEcho and (Events[I].Option = 1);
            Resp := TelnetRespondNegotiation(Events[I].Command,
              Events[I].Option, Accept);
            { there may be nothing to answer }
            if Length(Resp) > 0 then
              NetSend(S.Server, Resp);
          end;
        end;
      tekSubnegotiation:
        begin
          { recorded nowhere in v0.1; consumed by the parser }
        end;
    end;
end;

procedure SessionInitWithSockets(var S: TSession;
  const Client, Server: TNetSocket; Width, Height: Integer);
begin
  S.Client := Client;
  S.Server := Server;
  { each side reads with a parser of its own }
  TelnetParserInit(S.ServerParser);
  TelnetParserInit(S.ClientParser);
  TerminalInit(S.ServerScreen, Width, Height);
  TerminalInit(S.ClientScreen, Width, Height);
  S.ServerReceived := '';
  S.ClientReceived := '';
  S.ServerNegotiations := 0;
  S.ClientNegotiations := 0;
  S.LastServerNegCommand := 0;
  S.LastServerNegOption := 0;
  S.LastClientNegCommand := 0;
  S.LastClientNegOption := 0;
  S.AcceptEcho := True;
end;

procedure SessionInit(var S: TSession; Width, Height: Integer);
var
  Client, Server: TNetSocket;
begin
  { both ends lie in this program }
  NetLoopbackPair(Client, Server);
  SessionInitWithSockets(S, Client, Server, Width, Height);
end;

procedure SessionClientSendBytes(var S: TSession;
  const Data: TByteArray);
begin
  { a byte of 255 is doubled, as Telnet wants it }
  NetSend(S.Client, TelnetEscapeData(Data));
end;

procedure SessionClientSendString(var S: TSession; const Text: string);
var
  Data: TByteArray = nil;
  I: Integer;
begin
  SetLength(Data, Length(Text));
  for I := 1 to Length(Text) do
    Data[I - 1] := Byte(Text[I]);
  SessionClientSendBytes(S, Data);
end;

procedure SessionClientSendRaw(var S: TSession;
  const Data: TByteArray);
begin
  { without that, so that a test can send commands }
  NetSend(S.Client, Data);
end;

procedure SessionServerSendString(var S: TSession; const Text: string);
var
  Data: TByteArray = nil;
  I: Integer;
begin
  SetLength(Data, Length(Text));
  for I := 1 to Length(Text) do
    Data[I - 1] := Byte(Text[I]);
  NetSend(S.Server, TelnetEscapeData(Data));
end;

procedure SessionServerSendRaw(var S: TSession;
  const Data: TByteArray);
begin
  NetSend(S.Server, Data);
end;

function SessionPumpServer(var S: TSession): Integer;
var
  Chunk: TByteArray;
  Events: TTelnetEvents;
begin
  { one block only; the caller goes on until it has all }
  Result := NetRecv(S.Server, 4096, Chunk);
  if Result > 0 then
  begin
    TelnetFeed(S.ServerParser, Chunk, Events);
    HandleEvents(S, True, Events);
  end;
end;

function SessionPumpClient(var S: TSession): Integer;
var
  Chunk: TByteArray;
  Events: TTelnetEvents;
begin
  Result := NetRecv(S.Client, 4096, Chunk);
  if Result > 0 then
  begin
    TelnetFeed(S.ClientParser, Chunk, Events);
    HandleEvents(S, False, Events);
  end;
end;

function SessionServerText(const S: TSession): string;
begin
  Result := S.ServerReceived;
end;

function SessionClientText(const S: TSession): string;
begin
  Result := S.ClientReceived;
end;

end.
