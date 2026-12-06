unit tp_harnessx;

{ tp_harnessx - Turbo Pascal dialect telnet harness subset (M9).

  Down-port subset of units/fpc/HarnessX/HarnessX.pas (own
  infrastructure, Mac-Pi Phase 2 session layer) over tp_netx +
  tp_telnetx: client/server ends over a loopback pair, escaped
  command bytes parsed at the server end, auto-negotiation
  replies (accept-ECHO policy), received-data logs (255 chars)
  and VT100 screens at both ends, split-chunk buffering.

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_streamx, tp_netx, tp_telnetx;

type
  tp_HChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  tp_Session = record
    Client: tp_Socket;
    Server: tp_Socket;
    ServerParser: tp_Parser;
    ClientParser: tp_Parser;
    ServerScreen: tp_Terminal;
    ClientScreen: tp_Terminal;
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

function tp_SessionInit(var S: tp_Session;
  Width: Integer; Height: Integer): Boolean;
procedure tp_SessionClientSendString(var S: tp_Session;
  Text: string);
procedure tp_SessionClientSendBytes(var S: tp_Session;
  var Data: tp_HChunk);
procedure tp_SessionClientSendRaw(var S: tp_Session;
  var Data: tp_HChunk);
procedure tp_SessionServerSendString(var S: tp_Session;
  Text: string);
procedure tp_SessionServerSendRaw(var S: tp_Session;
  var Data: tp_HChunk);
function tp_SessionPumpServer(var S: tp_Session): Integer;
function tp_SessionPumpClient(var S: tp_Session): Integer;

implementation

function BytesToString(var Data: tp_telnetx.tp_ByteChunk): string;
var
  I: Integer;
  Res: string;
begin
  Res := '';
  for I := 0 to Data.Count - 1 do
    Res := Res + Chr(Data.Data[I]);
  BytesToString := Res;
end;

procedure HandleEvents(var S: tp_Session; IsServer: Boolean;
  var Events: tp_EventList);
var
  I: Integer;
  RespT: tp_ByteChunk;
  RespN: tp_netx.tp_ByteChunk;
  Accept: Boolean;
  J: Integer;
  Text: string;
begin
  for I := 0 to Events.Count - 1 do
  begin
    if Events.Events[I].Kind = tp_EvData then
    begin
      Text := BytesToString(Events.Events[I].Data);
      if IsServer then
      begin
        S.ServerReceived := S.ServerReceived + Text;
        tp_TerminalFeed(S.ServerScreen, Text);
      end
      else
      begin
        S.ClientReceived := S.ClientReceived + Text;
        tp_TerminalFeed(S.ClientScreen, Text);
      end;
    end
    else if Events.Events[I].Kind = tp_EvNegotiation then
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
        if tp_TelnetRespondNegotiation(
            Events.Events[I].Command,
            Events.Events[I].Option, Accept, RespT) then
        begin
          RespN.Count := RespT.Count;
          for J := 0 to RespT.Count - 1 do
            RespN.Data[J] := RespT.Data[J];
          tp_NetSend(S.Server, RespN);
        end;
      end;
    end;
  end;
end;

function tp_SessionInit(var S: tp_Session;
  Width: Integer; Height: Integer): Boolean;
var
  Ok: Boolean;
begin
  tp_SessionInit := False;
  Ok := tp_TerminalInit(S.ServerScreen, Width, Height);
  if not Ok then
    Exit;
  Ok := tp_TerminalInit(S.ClientScreen, Width, Height);
  if not Ok then
    Exit;
  tp_NetLoopbackPair(S.Client, S.Server);
  tp_TelnetParserInit(S.ServerParser);
  tp_TelnetParserInit(S.ClientParser);
  S.ServerReceived := '';
  S.ClientReceived := '';
  S.ServerNegotiations := 0;
  S.ClientNegotiations := 0;
  S.LastServerNegCommand := 0;
  S.LastServerNegOption := 0;
  S.LastClientNegCommand := 0;
  S.LastClientNegOption := 0;
  S.AcceptEcho := True;
  tp_SessionInit := True;
end;

procedure tp_SessionClientSendBytes(var S: tp_Session;
  var Data: tp_HChunk);
var
  InT: tp_ByteChunk;
  EscapedT: tp_ByteChunk;
  EscapedN: tp_netx.tp_ByteChunk;
  I: Integer;
begin
  InT.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    InT.Data[I] := Data.Data[I];
  tp_TelnetEscapeData(InT, EscapedT);
  EscapedN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    EscapedN.Data[I] := EscapedT.Data[I];
  tp_NetSend(S.Client, EscapedN);
end;

procedure tp_SessionClientSendString(var S: tp_Session;
  Text: string);
var
  Chunk: tp_HChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  tp_SessionClientSendBytes(S, Chunk);
end;

procedure tp_SessionClientSendRaw(var S: tp_Session;
  var Data: tp_HChunk);
var
  ChunkN: tp_netx.tp_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  tp_NetSend(S.Client, ChunkN);
end;

procedure tp_SessionServerSendString(var S: tp_Session;
  Text: string);
var
  ChunkT: tp_ByteChunk;
  ChunkN: tp_netx.tp_ByteChunk;
  EscapedT: tp_ByteChunk;
  I: Integer;
begin
  ChunkT.Count := Length(Text);
  if ChunkT.Count > 256 then
    ChunkT.Count := 256;
  for I := 1 to ChunkT.Count do
    ChunkT.Data[I - 1] := Byte(Text[I]);
  tp_TelnetEscapeData(ChunkT, EscapedT);
  ChunkN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    ChunkN.Data[I] := EscapedT.Data[I];
  tp_NetSend(S.Server, ChunkN);
end;

procedure tp_SessionServerSendRaw(var S: tp_Session;
  var Data: tp_HChunk);
var
  ChunkN: tp_netx.tp_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  tp_NetSend(S.Server, ChunkN);
end;

function tp_SessionPumpServer(var S: tp_Session): Integer;
var
  ChunkN: tp_netx.tp_ByteChunk;
  ChunkT: tp_ByteChunk;
  Events: tp_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := tp_NetRecv(S.Server, 256, ChunkN);
  tp_SessionPumpServer := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    tp_TelnetFeed(S.ServerParser, ChunkT, Events);
    HandleEvents(S, True, Events);
  end;
end;

function tp_SessionPumpClient(var S: tp_Session): Integer;
var
  ChunkN: tp_netx.tp_ByteChunk;
  ChunkT: tp_ByteChunk;
  Events: tp_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := tp_NetRecv(S.Client, 256, ChunkN);
  tp_SessionPumpClient := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    tp_TelnetFeed(S.ClientParser, ChunkT, Events);
    HandleEvents(S, False, Events);
  end;
end;

end.
