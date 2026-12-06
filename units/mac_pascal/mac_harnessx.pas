unit mac_harnessx;

{ mac_harnessx - Macintosh Pascal dialect telnet harness subset (M9).

  Down-port subset of units/fpc/HarnessX/HarnessX.pas (own
  infrastructure, Mac-Pi Phase 2 session layer) over mac_netx +
  mac_telnetx: client/server ends over a loopback pair, escaped
  command bytes parsed at the server end, auto-negotiation
  replies (accept-ECHO policy), received-data logs (255 chars)
  and VT100 screens at both ends, split-chunk buffering.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_streamx, mac_netx, mac_telnetx;

type
  mac_HChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  mac_Session = record
    Client: mac_Socket;
    Server: mac_Socket;
    ServerParser: mac_Parser;
    ClientParser: mac_Parser;
    ServerScreen: mac_Terminal;
    ClientScreen: mac_Terminal;
    ServerReceived: string[255];
    ClientReceived: string[255];
    ServerNegotiations: Integer;
    ClientNegotiations: Integer;
    LastServerNegCommand: Byte;
    LastServerNegOption: Byte;
    LastClientNegCommand: Byte;
    LastClientNegOption: Byte;
    AcceptEcho: Boolean;
  end;

function mac_SessionInit(var S: mac_Session;
  Width: Integer; Height: Integer): Boolean;
procedure mac_SessionClientSendString(var S: mac_Session;
  Text: string);
procedure mac_SessionClientSendBytes(var S: mac_Session;
  var Data: mac_HChunk);
procedure mac_SessionClientSendRaw(var S: mac_Session;
  var Data: mac_HChunk);
procedure mac_SessionServerSendString(var S: mac_Session;
  Text: string);
procedure mac_SessionServerSendRaw(var S: mac_Session;
  var Data: mac_HChunk);
function mac_SessionPumpServer(var S: mac_Session): Integer;
function mac_SessionPumpClient(var S: mac_Session): Integer;

implementation

function BytesToString(var Data: mac_telnetx.mac_ByteChunk): string;
var
  I: Integer;
  Res: string;
begin
  Res := '';
  for I := 0 to Data.Count - 1 do
    Res := Res + Chr(Data.Data[I]);
  BytesToString := Res;
end;

procedure HandleEvents(var S: mac_Session; IsServer: Boolean;
  var Events: mac_EventList);
var
  I: Integer;
  RespT: mac_ByteChunk;
  RespN: mac_netx.mac_ByteChunk;
  Accept: Boolean;
  J: Integer;
  Text: string;
begin
  for I := 0 to Events.Count - 1 do
  begin
    if Events.Events[I].Kind = mac_EvData then
    begin
      Text := BytesToString(Events.Events[I].Data);
      if IsServer then
      begin
        S.ServerReceived := S.ServerReceived + Text;
        mac_TerminalFeed(S.ServerScreen, Text);
      end
      else
      begin
        S.ClientReceived := S.ClientReceived + Text;
        mac_TerminalFeed(S.ClientScreen, Text);
      end;
    end
    else if Events.Events[I].Kind = mac_EvNegotiation then
    begin
      if IsServer then
      begin
        Inc(S.ServerNegotiations);
        S.LastServerNegCommand := Events.Events[I].Command;
        S.LastServerNegOption := Events.Events[I].Option;
      end
      else
      begin
        Inc(S.ClientNegotiations);
        S.LastClientNegCommand := Events.Events[I].Command;
        S.LastClientNegOption := Events.Events[I].Option;
      end;
      if IsServer then
      begin
        Accept := S.AcceptEcho and
          (Events.Events[I].Option = 1);
        if mac_TelnetRespondNegotiation(
            Events.Events[I].Command,
            Events.Events[I].Option, Accept, RespT) then
        begin
          RespN.Count := RespT.Count;
          for J := 0 to RespT.Count - 1 do
            RespN.Data[J] := RespT.Data[J];
          mac_NetSend(S.Server, RespN);
        end;
      end;
    end;
  end;
end;

function mac_SessionInit(var S: mac_Session;
  Width: Integer; Height: Integer): Boolean;
var
  Ok: Boolean;
begin
  mac_SessionInit := False;
  Ok := mac_TerminalInit(S.ServerScreen, Width, Height);
  if not Ok then
    Exit;
  Ok := mac_TerminalInit(S.ClientScreen, Width, Height);
  if not Ok then
    Exit;
  mac_NetLoopbackPair(S.Client, S.Server);
  mac_TelnetParserInit(S.ServerParser);
  mac_TelnetParserInit(S.ClientParser);
  S.ServerReceived := '';
  S.ClientReceived := '';
  S.ServerNegotiations := 0;
  S.ClientNegotiations := 0;
  S.LastServerNegCommand := 0;
  S.LastServerNegOption := 0;
  S.LastClientNegCommand := 0;
  S.LastClientNegOption := 0;
  S.AcceptEcho := True;
  mac_SessionInit := True;
end;

procedure mac_SessionClientSendBytes(var S: mac_Session;
  var Data: mac_HChunk);
var
  InT: mac_ByteChunk;
  EscapedT: mac_ByteChunk;
  EscapedN: mac_netx.mac_ByteChunk;
  I: Integer;
begin
  InT.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    InT.Data[I] := Data.Data[I];
  mac_TelnetEscapeData(InT, EscapedT);
  EscapedN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    EscapedN.Data[I] := EscapedT.Data[I];
  mac_NetSend(S.Client, EscapedN);
end;

procedure mac_SessionClientSendString(var S: mac_Session;
  Text: string);
var
  Chunk: mac_HChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  mac_SessionClientSendBytes(S, Chunk);
end;

procedure mac_SessionClientSendRaw(var S: mac_Session;
  var Data: mac_HChunk);
var
  ChunkN: mac_netx.mac_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  mac_NetSend(S.Client, ChunkN);
end;

procedure mac_SessionServerSendString(var S: mac_Session;
  Text: string);
var
  ChunkT: mac_ByteChunk;
  ChunkN: mac_netx.mac_ByteChunk;
  EscapedT: mac_ByteChunk;
  I: Integer;
begin
  ChunkT.Count := Length(Text);
  if ChunkT.Count > 256 then
    ChunkT.Count := 256;
  for I := 1 to ChunkT.Count do
    ChunkT.Data[I - 1] := Byte(Text[I]);
  mac_TelnetEscapeData(ChunkT, EscapedT);
  ChunkN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    ChunkN.Data[I] := EscapedT.Data[I];
  mac_NetSend(S.Server, ChunkN);
end;

procedure mac_SessionServerSendRaw(var S: mac_Session;
  var Data: mac_HChunk);
var
  ChunkN: mac_netx.mac_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  mac_NetSend(S.Server, ChunkN);
end;

function mac_SessionPumpServer(var S: mac_Session): Integer;
var
  ChunkN: mac_netx.mac_ByteChunk;
  ChunkT: mac_ByteChunk;
  Events: mac_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := mac_NetRecv(S.Server, 256, ChunkN);
  mac_SessionPumpServer := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    mac_TelnetFeed(S.ServerParser, ChunkT, Events);
    HandleEvents(S, True, Events);
  end;
end;

function mac_SessionPumpClient(var S: mac_Session): Integer;
var
  ChunkN: mac_netx.mac_ByteChunk;
  ChunkT: mac_ByteChunk;
  Events: mac_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := mac_NetRecv(S.Client, 256, ChunkN);
  mac_SessionPumpClient := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    mac_TelnetFeed(S.ClientParser, ChunkT, Events);
    HandleEvents(S, False, Events);
  end;
end;

end.
