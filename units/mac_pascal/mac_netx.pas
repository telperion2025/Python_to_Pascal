unit mac_netx;

{ mac_netx - Macintosh Pascal dialect socket subset (M9).

  Down-port subset of units/fpc/NetX/NetX.pas (own infrastructure,
  socket API shape): address values with validation and host:port
  parsing, closed/bound/listening/connected lifecycle, in-process
  listener registry with non-blocking Connect/Accept, direct
  loopback pairs, byte send/recv/peek over mac_streamx buffers.
  Real wire transports are documented backend seams, as in the
  FPC unit.

  Errors set mac_LastError: 1 = bad address/port, 2 = wrong state,
  3 = connection refused, 4 = no pending connection,
  5 = no address bound.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_streamx;

const
  mac_NErrNone = 0;
  mac_NErrAddress = 1;
  mac_NErrState = 2;
  mac_NErrRefused = 3;
  mac_NErrNoPending = 4;
  mac_NErrNoAddress = 5;

  mac_MaxPending = 16;

type
  mac_NAddress = record
    Host: string[63];
    Port: LongInt;
  end;

  mac_ByteChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  mac_StreamPtr = ^mac_StreamBuffer;
  mac_SocketPtr = ^mac_Socket;

  mac_Socket = record
    State: Integer;   { 0 closed, 1 listening, 2 connected }
    LocalAddress: mac_NAddress;
    RemoteAddress: mac_NAddress;
    HasLocal: Boolean;
    HasRemote: Boolean;
    Inbound: mac_StreamPtr;
    Outbound: mac_StreamPtr;
    Pending: array[0..mac_MaxPending - 1] of mac_SocketPtr;
    PendingCount: Integer;
  end;

var
  mac_LastError: Integer;

function mac_NetIPv4Address(Host: string; Port: LongInt;
  var A: mac_NAddress): Boolean;
function mac_NetHostAddress(Host: string; Port: LongInt;
  var A: mac_NAddress): Boolean;
function mac_NetParseAddress(Text: string;
  var A: mac_NAddress): Boolean;
procedure mac_NetAddressToString(var A: mac_NAddress;
  var S: string);
function mac_NetAddressEqual(var A: mac_NAddress;
  var B: mac_NAddress): Boolean;
function mac_NetSocketCreate: mac_Socket;
function mac_NetBind(var S: mac_Socket;
  var Addr: mac_NAddress): Boolean;
function mac_NetListen(var S: mac_Socket): Boolean;
function mac_NetConnect(var S: mac_Socket;
  var Addr: mac_NAddress): Boolean;
function mac_NetAccept(var S: mac_Socket;
  var Accepted: mac_Socket): Boolean;
procedure mac_NetLoopbackPair(var A: mac_Socket;
  var B: mac_Socket);
procedure mac_NetClose(var S: mac_Socket);
function mac_NetIsListening(var S: mac_Socket): Boolean;
function mac_NetIsConnected(var S: mac_Socket): Boolean;
function mac_NetLocalAddress(var S: mac_Socket;
  var A: mac_NAddress): Boolean;
function mac_NetRemoteAddress(var S: mac_Socket;
  var A: mac_NAddress): Boolean;
function mac_NetAvailable(var S: mac_Socket): Integer;
function mac_NetSend(var S: mac_Socket;
  var Data: mac_ByteChunk): Integer;
function mac_NetSendString(var S: mac_Socket;
  Text: string; var Sent: Integer): Boolean;
function mac_NetRecv(var S: mac_Socket; N: Integer;
  var Data: mac_ByteChunk): Integer;
function mac_NetRecvString(var S: mac_Socket; N: Integer;
  var Text: string): Integer;
function mac_NetPeekByte(var S: mac_Socket; var B: Byte): Boolean;

implementation

var
  Listeners: array[0..15] of mac_SocketPtr;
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
    mac_LastError := mac_NErrAddress;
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

function mac_NetIPv4Address(Host: string; Port: LongInt;
  var A: mac_NAddress): Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetIPv4Address := False;
  if not ValidateIPv4(Host) then
  begin
    mac_LastError := mac_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  mac_NetIPv4Address := True;
end;

function mac_NetHostAddress(Host: string; Port: LongInt;
  var A: mac_NAddress): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetHostAddress := False;
  Ok := Host <> '';
  for I := 1 to Length(Host) do
    if Host[I] = ' ' then
      Ok := False;
  if not Ok then
  begin
    mac_LastError := mac_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  mac_NetHostAddress := True;
end;

function mac_NetParseAddress(Text: string;
  var A: mac_NAddress): Boolean;
var
  Colon, I: Integer;
  HostPart, PortPart: string;
  Port: LongInt;
  AllNumericDots: Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetParseAddress := False;
  Colon := 0;
  for I := 1 to Length(Text) do
    if Text[I] = ':' then
      Colon := I;
  if Colon = 0 then
  begin
    mac_LastError := mac_NErrAddress;
    Exit;
  end;
  HostPart := Copy(Text, 1, Colon - 1);
  PortPart := Copy(Text, Colon + 1, Length(Text));
  if not IsAllDigits(PortPart) then
  begin
    mac_LastError := mac_NErrAddress;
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
    mac_NetParseAddress := mac_NetIPv4Address(HostPart, Port, A)
  else
    mac_NetParseAddress := mac_NetHostAddress(HostPart, Port, A);
end;

procedure mac_NetAddressToString(var A: mac_NAddress;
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

function mac_NetAddressEqual(var A: mac_NAddress;
  var B: mac_NAddress): Boolean;
begin
  mac_NetAddressEqual := EqualTextCI(A.Host, B.Host) and
    (A.Port = B.Port);
end;

function NewStreamPtr: mac_StreamPtr;
var
  R: mac_StreamPtr;
begin
  New(R);
  mac_StreamInit(R^);
  NewStreamPtr := R;
end;

procedure InitConnected(var S: mac_Socket;
  var LocalAddr: mac_NAddress; var RemoteAddr: mac_NAddress;
  MyInbound: mac_StreamPtr;
  PeerInbound: mac_StreamPtr);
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

procedure RegisterListener(P: mac_SocketPtr);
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

procedure UnregisterListener(P: mac_SocketPtr);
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

function FindListener(var Addr: mac_NAddress): mac_SocketPtr;
var
  I: Integer;
begin
  FindListener := nil;
  for I := 0 to ListenerCount - 1 do
    if mac_NetAddressEqual(Listeners[I]^.LocalAddress, Addr) then
      FindListener := Listeners[I];
end;

function mac_NetSocketCreate: mac_Socket;
var
  R: mac_Socket;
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
  mac_LastError := mac_NErrNone;
  mac_NetSocketCreate := R;
end;

function CheckConnected(var S: mac_Socket): Boolean;
begin
  mac_LastError := mac_NErrNone;
  if (S.State <> 2) or (S.Inbound = nil) or
      (S.Outbound = nil) then
  begin
    mac_LastError := mac_NErrState;
    CheckConnected := False;
  end
  else
    CheckConnected := True;
end;

function mac_NetBind(var S: mac_Socket;
  var Addr: mac_NAddress): Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetBind := False;
  if S.State <> 0 then
  begin
    mac_LastError := mac_NErrState;
    Exit;
  end;
  if S.HasLocal then
  begin
    mac_LastError := mac_NErrState;
    Exit;
  end;
  S.LocalAddress := Addr;
  S.HasLocal := True;
  mac_NetBind := True;
end;

function mac_NetListen(var S: mac_Socket): Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetListen := False;
  if S.State <> 0 then
  begin
    mac_LastError := mac_NErrState;
    Exit;
  end;
  if not S.HasLocal then
  begin
    mac_LastError := mac_NErrNoAddress;
    Exit;
  end;
  S.State := 1;
  RegisterListener(@S);
  mac_NetListen := True;
end;

function mac_NetConnect(var S: mac_Socket;
  var Addr: mac_NAddress): Boolean;
var
  Listener: mac_SocketPtr;
  ServerSide: mac_SocketPtr;
  ClientInbound, ServerInbound: mac_StreamPtr;
  ClientAddr: mac_NAddress;
begin
  mac_LastError := mac_NErrNone;
  mac_NetConnect := False;
  if S.State <> 0 then
  begin
    mac_LastError := mac_NErrState;
    Exit;
  end;
  Listener := FindListener(Addr);
  if Listener = nil then
  begin
    mac_LastError := mac_NErrRefused;
    Exit;
  end;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  mac_NetHostAddress('127.0.0.1', NextEphemeralPort, ClientAddr);
  Inc(NextEphemeralPort);
  New(ServerSide);
  ClientInbound := NewStreamPtr;
  ServerInbound := NewStreamPtr;
  InitConnected(S, ClientAddr, Addr, ClientInbound, ServerInbound);
  InitConnected(ServerSide^, Addr, ClientAddr, ServerInbound,
    ClientInbound);
  if Listener^.PendingCount < mac_MaxPending then
  begin
    Listener^.Pending[Listener^.PendingCount] := ServerSide;
    Inc(Listener^.PendingCount);
  end;
  mac_NetConnect := True;
end;

function mac_NetAccept(var S: mac_Socket;
  var Accepted: mac_Socket): Boolean;
var
  Head: mac_SocketPtr;
  I: Integer;
begin
  mac_LastError := mac_NErrNone;
  mac_NetAccept := False;
  if S.State <> 1 then
  begin
    mac_LastError := mac_NErrState;
    Exit;
  end;
  if S.PendingCount = 0 then
  begin
    mac_LastError := mac_NErrNoPending;
    Exit;
  end;
  Head := S.Pending[0];
  Accepted := Head^;
  for I := 0 to S.PendingCount - 2 do
    S.Pending[I] := S.Pending[I + 1];
  Dec(S.PendingCount);
  Dispose(Head);
  mac_NetAccept := True;
end;

procedure mac_NetLoopbackPair(var A: mac_Socket;
  var B: mac_Socket);
var
  AInbound, BInbound: mac_StreamPtr;
  AAddr, BAddr: mac_NAddress;
begin
  mac_LastError := mac_NErrNone;
  AInbound := NewStreamPtr;
  BInbound := NewStreamPtr;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  mac_NetIPv4Address('127.0.0.1', NextEphemeralPort, AAddr);
  Inc(NextEphemeralPort);
  mac_NetIPv4Address('127.0.0.1', NextEphemeralPort, BAddr);
  Inc(NextEphemeralPort);
  A := mac_NetSocketCreate;
  B := mac_NetSocketCreate;
  InitConnected(A, AAddr, BAddr, AInbound, BInbound);
  InitConnected(B, BAddr, AAddr, BInbound, AInbound);
end;

procedure mac_NetClose(var S: mac_Socket);
begin
  if S.State = 1 then
    UnregisterListener(@S);
  S.State := 0;
  S.Inbound := nil;
  S.Outbound := nil;
  S.PendingCount := 0;
end;

function mac_NetIsListening(var S: mac_Socket): Boolean;
begin
  mac_NetIsListening := S.State = 1;
end;

function mac_NetIsConnected(var S: mac_Socket): Boolean;
begin
  mac_NetIsConnected := S.State = 2;
end;

function mac_NetLocalAddress(var S: mac_Socket;
  var A: mac_NAddress): Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetLocalAddress := False;
  if not S.HasLocal then
  begin
    mac_LastError := mac_NErrNoAddress;
    Exit;
  end;
  A := S.LocalAddress;
  mac_NetLocalAddress := True;
end;

function mac_NetRemoteAddress(var S: mac_Socket;
  var A: mac_NAddress): Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetRemoteAddress := False;
  if not S.HasRemote then
  begin
    mac_LastError := mac_NErrNoAddress;
    Exit;
  end;
  A := S.RemoteAddress;
  mac_NetRemoteAddress := True;
end;

function mac_NetAvailable(var S: mac_Socket): Integer;
begin
  if not CheckConnected(S) then
  begin
    mac_NetAvailable := 0;
    Exit;
  end;
  mac_NetAvailable := mac_StreamAvailable(S.Inbound^);
end;

function mac_NetSend(var S: mac_Socket;
  var Data: mac_ByteChunk): Integer;
var
  I: Integer;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NetSend := 0;
  if not CheckConnected(S) then
    Exit;
  Ok := True;
  for I := 0 to Data.Count - 1 do
    Ok := mac_StreamWriteByte(S.Outbound^, Data.Data[I]) and Ok;
  if Ok then
    mac_NetSend := Data.Count;
end;

function mac_NetSendString(var S: mac_Socket;
  Text: string; var Sent: Integer): Boolean;
var
  Chunk: mac_ByteChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  Sent := mac_NetSend(S, Chunk);
  mac_NetSendString := mac_LastError = mac_NErrNone;
end;

function mac_NetRecv(var S: mac_Socket; N: Integer;
  var Data: mac_ByteChunk): Integer;
var
  I, Avail: Integer;
  B: Byte;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  Data.Count := 0;
  mac_NetRecv := 0;
  if not CheckConnected(S) then
    Exit;
  Avail := mac_NetAvailable(S);
  if N > Avail then
    N := Avail;
  if N > 256 then
    N := 256;
  if N < 0 then
    N := 0;
  Ok := True;
  for I := 0 to N - 1 do
  begin
    Ok := mac_StreamReadByte(S.Inbound^, B) and Ok;
    Data.Data[I] := B;
  end;
  if Ok then
  begin
    Data.Count := N;
    mac_NetRecv := N;
  end;
end;

function mac_NetRecvString(var S: mac_Socket; N: Integer;
  var Text: string): Integer;
var
  Chunk: mac_ByteChunk;
  Got, I: Integer;
begin
  Got := mac_NetRecv(S, N, Chunk);
  Text := '';
  for I := 0 to Got - 1 do
    Text := Text + Chr(Chunk.Data[I]);
  mac_NetRecvString := Got;
end;

function mac_NetPeekByte(var S: mac_Socket; var B: Byte): Boolean;
begin
  mac_LastError := mac_NErrNone;
  B := 0;
  mac_NetPeekByte := False;
  if not CheckConnected(S) then
    Exit;
  mac_NetPeekByte := mac_StreamPeekByte(S.Inbound^, B);
end;

end.
