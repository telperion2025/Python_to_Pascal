unit lisa_harnessx;

{ lisa_harnessx - Lisa Pascal (Clascal-era) dialect telnet harness subset (M9).

  Down-port subset of units/fpc/HarnessX/HarnessX.pas (own
  infrastructure, Mac-Pi Phase 2 session layer) over lisa_netx +
  lisa_telnetx: client/server ends over a loopback pair, escaped
  command bytes parsed at the server end, auto-negotiation
  replies (accept-ECHO policy), received-data logs (255 chars)
  and VT100 screens at both ends, split-chunk buffering.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_harnessx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_streamx, lisa_netx, lisa_telnetx;

type
  lisa_HChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  lisa_Session = record
    Client: lisa_Socket;
    Server: lisa_Socket;
    ServerParser: lisa_Parser;
    ClientParser: lisa_Parser;
    ServerScreen: lisa_Terminal;
    ClientScreen: lisa_Terminal;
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

function lisa_SessionInit(var S: lisa_Session;
  Width: Integer; Height: Integer): Boolean;
procedure lisa_SessionClientSendString(var S: lisa_Session;
  Text: string);
procedure lisa_SessionClientSendBytes(var S: lisa_Session;
  var Data: lisa_HChunk);
procedure lisa_SessionClientSendRaw(var S: lisa_Session;
  var Data: lisa_HChunk);
procedure lisa_SessionServerSendString(var S: lisa_Session;
  Text: string);
procedure lisa_SessionServerSendRaw(var S: lisa_Session;
  var Data: lisa_HChunk);
function lisa_SessionPumpServer(var S: lisa_Session): Integer;
function lisa_SessionPumpClient(var S: lisa_Session): Integer;

implementation

function BytesToString(var Data: lisa_telnetx.lisa_ByteChunk): string;
var
  I: Integer;
  Res: string;
begin
  Res := '';
  for I := 0 to Data.Count - 1 do
    Res := Res + Chr(Data.Data[I]);
  BytesToString := Res;
end;

procedure HandleEvents(var S: lisa_Session; IsServer: Boolean;
  var Events: lisa_EventList);
var
  I: Integer;
  RespT: lisa_ByteChunk;
  RespN: lisa_netx.lisa_ByteChunk;
  Accept: Boolean;
  J: Integer;
  Text: string;
begin
  for I := 0 to Events.Count - 1 do
  begin
    if Events.Events[I].Kind = lisa_EvData then
    begin
      Text := BytesToString(Events.Events[I].Data);
      if IsServer then
      begin
        S.ServerReceived := S.ServerReceived + Text;
        lisa_TerminalFeed(S.ServerScreen, Text);
      end
      else
      begin
        S.ClientReceived := S.ClientReceived + Text;
        lisa_TerminalFeed(S.ClientScreen, Text);
      end;
    end
    else if Events.Events[I].Kind = lisa_EvNegotiation then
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
        if lisa_TelnetRespondNegotiation(
            Events.Events[I].Command,
            Events.Events[I].Option, Accept, RespT) then
        begin
          RespN.Count := RespT.Count;
          for J := 0 to RespT.Count - 1 do
            RespN.Data[J] := RespT.Data[J];
          lisa_NetSend(S.Server, RespN);
        end;
      end;
    end;
  end;
end;

function lisa_SessionInit(var S: lisa_Session;
  Width: Integer; Height: Integer): Boolean;
var
  Ok: Boolean;
begin
  lisa_SessionInit := False;
  Ok := lisa_TerminalInit(S.ServerScreen, Width, Height);
  if not Ok then
    Exit;
  Ok := lisa_TerminalInit(S.ClientScreen, Width, Height);
  if not Ok then
    Exit;
  lisa_NetLoopbackPair(S.Client, S.Server);
  lisa_TelnetParserInit(S.ServerParser);
  lisa_TelnetParserInit(S.ClientParser);
  S.ServerReceived := '';
  S.ClientReceived := '';
  S.ServerNegotiations := 0;
  S.ClientNegotiations := 0;
  S.LastServerNegCommand := 0;
  S.LastServerNegOption := 0;
  S.LastClientNegCommand := 0;
  S.LastClientNegOption := 0;
  S.AcceptEcho := True;
  lisa_SessionInit := True;
end;

procedure lisa_SessionClientSendBytes(var S: lisa_Session;
  var Data: lisa_HChunk);
var
  InT: lisa_ByteChunk;
  EscapedT: lisa_ByteChunk;
  EscapedN: lisa_netx.lisa_ByteChunk;
  I: Integer;
begin
  InT.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    InT.Data[I] := Data.Data[I];
  lisa_TelnetEscapeData(InT, EscapedT);
  EscapedN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    EscapedN.Data[I] := EscapedT.Data[I];
  lisa_NetSend(S.Client, EscapedN);
end;

procedure lisa_SessionClientSendString(var S: lisa_Session;
  Text: string);
var
  Chunk: lisa_HChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  lisa_SessionClientSendBytes(S, Chunk);
end;

procedure lisa_SessionClientSendRaw(var S: lisa_Session;
  var Data: lisa_HChunk);
var
  ChunkN: lisa_netx.lisa_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  lisa_NetSend(S.Client, ChunkN);
end;

procedure lisa_SessionServerSendString(var S: lisa_Session;
  Text: string);
var
  ChunkT: lisa_ByteChunk;
  ChunkN: lisa_netx.lisa_ByteChunk;
  EscapedT: lisa_ByteChunk;
  I: Integer;
begin
  ChunkT.Count := Length(Text);
  if ChunkT.Count > 256 then
    ChunkT.Count := 256;
  for I := 1 to ChunkT.Count do
    ChunkT.Data[I - 1] := Byte(Text[I]);
  lisa_TelnetEscapeData(ChunkT, EscapedT);
  ChunkN.Count := EscapedT.Count;
  for I := 0 to EscapedT.Count - 1 do
    ChunkN.Data[I] := EscapedT.Data[I];
  lisa_NetSend(S.Server, ChunkN);
end;

procedure lisa_SessionServerSendRaw(var S: lisa_Session;
  var Data: lisa_HChunk);
var
  ChunkN: lisa_netx.lisa_ByteChunk;
  I: Integer;
begin
  ChunkN.Count := Data.Count;
  for I := 0 to Data.Count - 1 do
    ChunkN.Data[I] := Data.Data[I];
  lisa_NetSend(S.Server, ChunkN);
end;

function lisa_SessionPumpServer(var S: lisa_Session): Integer;
var
  ChunkN: lisa_netx.lisa_ByteChunk;
  ChunkT: lisa_ByteChunk;
  Events: lisa_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := lisa_NetRecv(S.Server, 256, ChunkN);
  lisa_SessionPumpServer := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    lisa_TelnetFeed(S.ServerParser, ChunkT, Events);
    HandleEvents(S, True, Events);
  end;
end;

function lisa_SessionPumpClient(var S: lisa_Session): Integer;
var
  ChunkN: lisa_netx.lisa_ByteChunk;
  ChunkT: lisa_ByteChunk;
  Events: lisa_EventList;
  Got, I: Integer;
begin
  ChunkN.Count := 0;
  Got := lisa_NetRecv(S.Client, 256, ChunkN);
  lisa_SessionPumpClient := Got;
  if Got > 0 then
  begin
    ChunkT.Count := ChunkN.Count;
    for I := 0 to ChunkN.Count - 1 do
      ChunkT.Data[I] := ChunkN.Data[I];
    lisa_TelnetFeed(S.ClientParser, ChunkT, Events);
    HandleEvents(S, False, Events);
  end;
end;

end.
