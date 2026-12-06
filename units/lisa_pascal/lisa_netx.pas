unit lisa_netx;

{ lisa_netx - Lisa Pascal (Clascal-era) dialect socket subset (M9).

  Down-port subset of units/fpc/NetX/NetX.pas (own infrastructure,
  socket API shape): address values with validation and host:port
  parsing, closed/bound/listening/connected lifecycle, in-process
  listener registry with non-blocking Connect/Accept, direct
  loopback pairs, byte send/recv/peek over lisa_streamx buffers.
  Real wire transports are documented backend seams, as in the
  FPC unit.

  Errors set lisa_LastError: 1 = bad address/port, 2 = wrong state,
  3 = connection refused, 4 = no pending connection,
  5 = no address bound.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_netx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_streamx;

const
  lisa_NErrNone = 0;
  lisa_NErrAddress = 1;
  lisa_NErrState = 2;
  lisa_NErrRefused = 3;
  lisa_NErrNoPending = 4;
  lisa_NErrNoAddress = 5;

  lisa_MaxPending = 16;

type
  lisa_NAddress = record
    Host: string[63];
    Port: LongInt;
  end;

  lisa_ByteChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  lisa_StreamPtr = ^lisa_StreamBuffer;
  lisa_SocketPtr = ^lisa_Socket;

  lisa_Socket = record
    State: Integer;   { 0 closed, 1 listening, 2 connected }
    LocalAddress: lisa_NAddress;
    RemoteAddress: lisa_NAddress;
    HasLocal: Boolean;
    HasRemote: Boolean;
    Inbound: lisa_StreamPtr;
    Outbound: lisa_StreamPtr;
    Pending: array[0..lisa_MaxPending - 1] of lisa_SocketPtr;
    PendingCount: Integer;
  end;

var
  lisa_LastError: Integer;

function lisa_NetIPv4Address(Host: string; Port: LongInt;
  var A: lisa_NAddress): Boolean;
function lisa_NetHostAddress(Host: string; Port: LongInt;
  var A: lisa_NAddress): Boolean;
function lisa_NetParseAddress(Text: string;
  var A: lisa_NAddress): Boolean;
procedure lisa_NetAddressToString(var A: lisa_NAddress;
  var S: string);
function lisa_NetAddressEqual(var A: lisa_NAddress;
  var B: lisa_NAddress): Boolean;
function lisa_NetSocketCreate: lisa_Socket;
function lisa_NetBind(var S: lisa_Socket;
  var Addr: lisa_NAddress): Boolean;
function lisa_NetListen(var S: lisa_Socket): Boolean;
function lisa_NetConnect(var S: lisa_Socket;
  var Addr: lisa_NAddress): Boolean;
function lisa_NetAccept(var S: lisa_Socket;
  var Accepted: lisa_Socket): Boolean;
procedure lisa_NetLoopbackPair(var A: lisa_Socket;
  var B: lisa_Socket);
procedure lisa_NetClose(var S: lisa_Socket);
function lisa_NetIsListening(var S: lisa_Socket): Boolean;
function lisa_NetIsConnected(var S: lisa_Socket): Boolean;
function lisa_NetLocalAddress(var S: lisa_Socket;
  var A: lisa_NAddress): Boolean;
function lisa_NetRemoteAddress(var S: lisa_Socket;
  var A: lisa_NAddress): Boolean;
function lisa_NetAvailable(var S: lisa_Socket): Integer;
function lisa_NetSend(var S: lisa_Socket;
  var Data: lisa_ByteChunk): Integer;
function lisa_NetSendString(var S: lisa_Socket;
  Text: string; var Sent: Integer): Boolean;
function lisa_NetRecv(var S: lisa_Socket; N: Integer;
  var Data: lisa_ByteChunk): Integer;
function lisa_NetRecvString(var S: lisa_Socket; N: Integer;
  var Text: string): Integer;
function lisa_NetPeekByte(var S: lisa_Socket; var B: Byte): Boolean;

implementation

var
  Listeners: array[0..15] of lisa_SocketPtr;
  ListenerCount: Integer;
  NextEphemeralPort: LongInt;

function IsAllDigits(const S: string): Boolean;
var
  I: Integer;
  Res: Boolean;
begin
  Res := Length(S) > 0;
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      Res := False;
  IsAllDigits := Res;
end;

function CheckPort(Port: LongInt): Boolean;
begin
  if (Port < 0) or (Port > 65535) then
  begin
    lisa_LastError := lisa_NErrAddress;
    CheckPort := False;
  end
  else
    CheckPort := True;
end;

function ParseOctet(const S: string; var V: LongInt): Boolean;
var
  I: Integer;
begin
  ParseOctet := False;
  if not IsAllDigits(S) then
    Exit;
  V := 0;
  for I := 1 to Length(S) do
    V := V * 10 + (Ord(S[I]) - Ord('0'));
  if V > 255 then
    Exit;
  ParseOctet := True;
end;

function ValidateIPv4(const Host: string): Boolean;
var
  Parts, I, Start: Integer;
  V: LongInt;
  Part: string;
  Ok: Boolean;
begin
  Parts := 0;
  Start := 1;
  Ok := True;
  for I := 1 to Length(Host) + 1 do
  begin
    if (I > Length(Host)) or (Host[I] = '.') then
    begin
      Part := Copy(Host, Start, I - Start);
      if not ParseOctet(Part, V) then
        Ok := False;
      Inc(Parts);
      Start := I + 1;
    end;
  end;
  ValidateIPv4 := Ok and (Parts = 4);
end;

function lisa_NetIPv4Address(Host: string; Port: LongInt;
  var A: lisa_NAddress): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetIPv4Address := False;
  if not ValidateIPv4(Host) then
  begin
    lisa_LastError := lisa_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  lisa_NetIPv4Address := True;
end;

function lisa_NetHostAddress(Host: string; Port: LongInt;
  var A: lisa_NAddress): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetHostAddress := False;
  Ok := Host <> '';
  for I := 1 to Length(Host) do
    if Host[I] = ' ' then
      Ok := False;
  if not Ok then
  begin
    lisa_LastError := lisa_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  lisa_NetHostAddress := True;
end;

function lisa_NetParseAddress(Text: string;
  var A: lisa_NAddress): Boolean;
var
  Colon, I: Integer;
  HostPart, PortPart: string;
  Port: LongInt;
  AllNumericDots: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetParseAddress := False;
  Colon := 0;
  for I := 1 to Length(Text) do
    if Text[I] = ':' then
      Colon := I;
  if Colon = 0 then
  begin
    lisa_LastError := lisa_NErrAddress;
    Exit;
  end;
  HostPart := Copy(Text, 1, Colon - 1);
  PortPart := Copy(Text, Colon + 1, Length(Text));
  if not IsAllDigits(PortPart) then
  begin
    lisa_LastError := lisa_NErrAddress;
    Exit;
  end;
  Port := 0;
  for I := 1 to Length(PortPart) do
    Port := Port * 10 + (Ord(PortPart[I]) - Ord('0'));
  AllNumericDots := HostPart <> '';
  for I := 1 to Length(HostPart) do
    if not (((HostPart[I] >= '0') and (HostPart[I] <= '9')) or
        (HostPart[I] = '.')) then
      AllNumericDots := False;
  if AllNumericDots then
    lisa_NetParseAddress := lisa_NetIPv4Address(HostPart, Port, A)
  else
    lisa_NetParseAddress := lisa_NetHostAddress(HostPart, Port, A);
end;

procedure lisa_NetAddressToString(var A: lisa_NAddress;
  var S: string);
var
  PortStr: string;
  P: LongInt;
begin
  PortStr := '';
  P := A.Port;
  if P = 0 then
    PortStr := '0';
  while P > 0 do
  begin
    PortStr := Chr(Ord('0') + Integer(P mod 10)) + PortStr;
    P := P div 10;
  end;
  S := A.Host + ':' + PortStr;
end;

function EqualTextCI(const X: string; const Y: string): Boolean;
var
  I: Integer;
  CX, CY: Char;
  Res: Boolean;
begin
  Res := Length(X) = Length(Y);
  if not Res then
  begin
    EqualTextCI := False;
    Exit;
  end;
  for I := 1 to Length(X) do
  begin
    CX := X[I];
    CY := Y[I];
    if (CX >= 'a') and (CX <= 'z') then
      CX := Chr(Ord(CX) - 32);
    if (CY >= 'a') and (CY <= 'z') then
      CY := Chr(Ord(CY) - 32);
    if CX <> CY then
      Res := False;
  end;
  EqualTextCI := Res;
end;

function lisa_NetAddressEqual(var A: lisa_NAddress;
  var B: lisa_NAddress): Boolean;
begin
  lisa_NetAddressEqual := EqualTextCI(A.Host, B.Host) and
    (A.Port = B.Port);
end;

function NewStreamPtr: lisa_StreamPtr;
var
  R: lisa_StreamPtr;
begin
  New(R);
  lisa_StreamInit(R^);
  NewStreamPtr := R;
end;

procedure InitConnected(var S: lisa_Socket;
  var LocalAddr: lisa_NAddress; var RemoteAddr: lisa_NAddress;
  MyInbound: lisa_StreamPtr;
  PeerInbound: lisa_StreamPtr);
begin
  S.State := 2;
  S.LocalAddress := LocalAddr;
  S.HasLocal := True;
  S.RemoteAddress := RemoteAddr;
  S.HasRemote := True;
  S.Inbound := MyInbound;
  S.Outbound := PeerInbound;
  S.PendingCount := 0;
end;

procedure RegisterListener(P: lisa_SocketPtr);
var
  I: Integer;
  Found: Boolean;
begin
  Found := False;
  for I := 0 to ListenerCount - 1 do
    if Listeners[I] = P then
      Found := True;
  if (not Found) and (ListenerCount < 16) then
  begin
    Listeners[ListenerCount] := P;
    Inc(ListenerCount);
  end;
end;

procedure UnregisterListener(P: lisa_SocketPtr);
var
  I, J: Integer;
begin
  for I := 0 to ListenerCount - 1 do
    if Listeners[I] = P then
    begin
      for J := I to ListenerCount - 2 do
        Listeners[J] := Listeners[J + 1];
      Dec(ListenerCount);
    end;
end;

function FindListener(var Addr: lisa_NAddress): lisa_SocketPtr;
var
  I: Integer;
begin
  FindListener := nil;
  for I := 0 to ListenerCount - 1 do
    if lisa_NetAddressEqual(Listeners[I]^.LocalAddress, Addr) then
      FindListener := Listeners[I];
end;

function lisa_NetSocketCreate: lisa_Socket;
var
  R: lisa_Socket;
begin
  R.State := 0;
  R.LocalAddress.Host := '';
  R.LocalAddress.Port := 0;
  R.RemoteAddress.Host := '';
  R.RemoteAddress.Port := 0;
  R.HasLocal := False;
  R.HasRemote := False;
  R.Inbound := nil;
  R.Outbound := nil;
  R.PendingCount := 0;
  lisa_LastError := lisa_NErrNone;
  lisa_NetSocketCreate := R;
end;

function CheckConnected(var S: lisa_Socket): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  if (S.State <> 2) or (S.Inbound = nil) or
      (S.Outbound = nil) then
  begin
    lisa_LastError := lisa_NErrState;
    CheckConnected := False;
  end
  else
    CheckConnected := True;
end;

function lisa_NetBind(var S: lisa_Socket;
  var Addr: lisa_NAddress): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetBind := False;
  if S.State <> 0 then
  begin
    lisa_LastError := lisa_NErrState;
    Exit;
  end;
  if S.HasLocal then
  begin
    lisa_LastError := lisa_NErrState;
    Exit;
  end;
  S.LocalAddress := Addr;
  S.HasLocal := True;
  lisa_NetBind := True;
end;

function lisa_NetListen(var S: lisa_Socket): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetListen := False;
  if S.State <> 0 then
  begin
    lisa_LastError := lisa_NErrState;
    Exit;
  end;
  if not S.HasLocal then
  begin
    lisa_LastError := lisa_NErrNoAddress;
    Exit;
  end;
  S.State := 1;
  RegisterListener(@S);
  lisa_NetListen := True;
end;

function lisa_NetConnect(var S: lisa_Socket;
  var Addr: lisa_NAddress): Boolean;
var
  Listener: lisa_SocketPtr;
  ServerSide: lisa_SocketPtr;
  ClientInbound, ServerInbound: lisa_StreamPtr;
  ClientAddr: lisa_NAddress;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetConnect := False;
  if S.State <> 0 then
  begin
    lisa_LastError := lisa_NErrState;
    Exit;
  end;
  Listener := FindListener(Addr);
  if Listener = nil then
  begin
    lisa_LastError := lisa_NErrRefused;
    Exit;
  end;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  lisa_NetHostAddress('127.0.0.1', NextEphemeralPort, ClientAddr);
  Inc(NextEphemeralPort);
  New(ServerSide);
  ClientInbound := NewStreamPtr;
  ServerInbound := NewStreamPtr;
  InitConnected(S, ClientAddr, Addr, ClientInbound, ServerInbound);
  InitConnected(ServerSide^, Addr, ClientAddr, ServerInbound,
    ClientInbound);
  if Listener^.PendingCount < lisa_MaxPending then
  begin
    Listener^.Pending[Listener^.PendingCount] := ServerSide;
    Inc(Listener^.PendingCount);
  end;
  lisa_NetConnect := True;
end;

function lisa_NetAccept(var S: lisa_Socket;
  var Accepted: lisa_Socket): Boolean;
var
  Head: lisa_SocketPtr;
  I: Integer;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetAccept := False;
  if S.State <> 1 then
  begin
    lisa_LastError := lisa_NErrState;
    Exit;
  end;
  if S.PendingCount = 0 then
  begin
    lisa_LastError := lisa_NErrNoPending;
    Exit;
  end;
  Head := S.Pending[0];
  Accepted := Head^;
  for I := 0 to S.PendingCount - 2 do
    S.Pending[I] := S.Pending[I + 1];
  Dec(S.PendingCount);
  Dispose(Head);
  lisa_NetAccept := True;
end;

procedure lisa_NetLoopbackPair(var A: lisa_Socket;
  var B: lisa_Socket);
var
  AInbound, BInbound: lisa_StreamPtr;
  AAddr, BAddr: lisa_NAddress;
begin
  lisa_LastError := lisa_NErrNone;
  AInbound := NewStreamPtr;
  BInbound := NewStreamPtr;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  lisa_NetIPv4Address('127.0.0.1', NextEphemeralPort, AAddr);
  Inc(NextEphemeralPort);
  lisa_NetIPv4Address('127.0.0.1', NextEphemeralPort, BAddr);
  Inc(NextEphemeralPort);
  A := lisa_NetSocketCreate;
  B := lisa_NetSocketCreate;
  InitConnected(A, AAddr, BAddr, AInbound, BInbound);
  InitConnected(B, BAddr, AAddr, BInbound, AInbound);
end;

procedure lisa_NetClose(var S: lisa_Socket);
begin
  if S.State = 1 then
    UnregisterListener(@S);
  S.State := 0;
  S.Inbound := nil;
  S.Outbound := nil;
  S.PendingCount := 0;
end;

function lisa_NetIsListening(var S: lisa_Socket): Boolean;
begin
  lisa_NetIsListening := S.State = 1;
end;

function lisa_NetIsConnected(var S: lisa_Socket): Boolean;
begin
  lisa_NetIsConnected := S.State = 2;
end;

function lisa_NetLocalAddress(var S: lisa_Socket;
  var A: lisa_NAddress): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetLocalAddress := False;
  if not S.HasLocal then
  begin
    lisa_LastError := lisa_NErrNoAddress;
    Exit;
  end;
  A := S.LocalAddress;
  lisa_NetLocalAddress := True;
end;

function lisa_NetRemoteAddress(var S: lisa_Socket;
  var A: lisa_NAddress): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetRemoteAddress := False;
  if not S.HasRemote then
  begin
    lisa_LastError := lisa_NErrNoAddress;
    Exit;
  end;
  A := S.RemoteAddress;
  lisa_NetRemoteAddress := True;
end;

function lisa_NetAvailable(var S: lisa_Socket): Integer;
begin
  if not CheckConnected(S) then
  begin
    lisa_NetAvailable := 0;
    Exit;
  end;
  lisa_NetAvailable := lisa_StreamAvailable(S.Inbound^);
end;

function lisa_NetSend(var S: lisa_Socket;
  var Data: lisa_ByteChunk): Integer;
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NetSend := 0;
  if not CheckConnected(S) then
    Exit;
  Ok := True;
  for I := 0 to Data.Count - 1 do
    Ok := lisa_StreamWriteByte(S.Outbound^, Data.Data[I]) and Ok;
  if Ok then
    lisa_NetSend := Data.Count;
end;

function lisa_NetSendString(var S: lisa_Socket;
  Text: string; var Sent: Integer): Boolean;
var
  Chunk: lisa_ByteChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  Sent := lisa_NetSend(S, Chunk);
  lisa_NetSendString := lisa_LastError = lisa_NErrNone;
end;

function lisa_NetRecv(var S: lisa_Socket; N: Integer;
  var Data: lisa_ByteChunk): Integer;
var
  I, Avail: Integer;
  B: Byte;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  Data.Count := 0;
  lisa_NetRecv := 0;
  if not CheckConnected(S) then
    Exit;
  Avail := lisa_NetAvailable(S);
  if N > Avail then
    N := Avail;
  if N > 256 then
    N := 256;
  if N < 0 then
    N := 0;
  Ok := True;
  for I := 0 to N - 1 do
  begin
    Ok := lisa_StreamReadByte(S.Inbound^, B) and Ok;
    Data.Data[I] := B;
  end;
  if Ok then
  begin
    Data.Count := N;
    lisa_NetRecv := N;
  end;
end;

function lisa_NetRecvString(var S: lisa_Socket; N: Integer;
  var Text: string): Integer;
var
  Chunk: lisa_ByteChunk;
  Got, I: Integer;
begin
  Got := lisa_NetRecv(S, N, Chunk);
  Text := '';
  for I := 0 to Got - 1 do
    Text := Text + Chr(Chunk.Data[I]);
  lisa_NetRecvString := Got;
end;

function lisa_NetPeekByte(var S: lisa_Socket; var B: Byte): Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  B := 0;
  lisa_NetPeekByte := False;
  if not CheckConnected(S) then
    Exit;
  lisa_NetPeekByte := lisa_StreamPeekByte(S.Inbound^, B);
end;

end.
