unit tp_netx;

{ tp_netx - Turbo Pascal dialect socket subset (M9).

  Down-port subset of units/fpc/NetX/NetX.pas (own infrastructure,
  socket API shape): address values with validation and host:port
  parsing, closed/bound/listening/connected lifecycle, in-process
  listener registry with non-blocking Connect/Accept, direct
  loopback pairs, byte send/recv/peek over tp_streamx buffers.
  Real wire transports are documented backend seams, as in the
  FPC unit.

  Errors set tp_LastError: 1 = bad address/port, 2 = wrong state,
  3 = connection refused, 4 = no pending connection,
  5 = no address bound.

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_streamx;

const
  tp_NErrNone = 0;
  tp_NErrAddress = 1;
  tp_NErrState = 2;
  tp_NErrRefused = 3;
  tp_NErrNoPending = 4;
  tp_NErrNoAddress = 5;

  tp_MaxPending = 16;

type
  tp_NAddress = record
    Host: string[63];
    Port: LongInt;
  end;

  tp_ByteChunk = record
    Data: array[0..255] of Byte;
    Count: Integer;
  end;

  tp_StreamPtr = ^tp_StreamBuffer;
  tp_SocketPtr = ^tp_Socket;

  tp_Socket = record
    State: Integer;   { 0 closed, 1 listening, 2 connected }
    LocalAddress: tp_NAddress;
    RemoteAddress: tp_NAddress;
    HasLocal: Boolean;
    HasRemote: Boolean;
    Inbound: tp_StreamPtr;
    Outbound: tp_StreamPtr;
    Pending: array[0..tp_MaxPending - 1] of tp_SocketPtr;
    PendingCount: Integer;
  end;

var
  tp_LastError: Integer;

function tp_NetIPv4Address(Host: string; Port: LongInt;
  var A: tp_NAddress): Boolean;
function tp_NetHostAddress(Host: string; Port: LongInt;
  var A: tp_NAddress): Boolean;
function tp_NetParseAddress(Text: string;
  var A: tp_NAddress): Boolean;
procedure tp_NetAddressToString(var A: tp_NAddress;
  var S: string);
function tp_NetAddressEqual(var A: tp_NAddress;
  var B: tp_NAddress): Boolean;
function tp_NetSocketCreate: tp_Socket;
function tp_NetBind(var S: tp_Socket;
  var Addr: tp_NAddress): Boolean;
function tp_NetListen(var S: tp_Socket): Boolean;
function tp_NetConnect(var S: tp_Socket;
  var Addr: tp_NAddress): Boolean;
function tp_NetAccept(var S: tp_Socket;
  var Accepted: tp_Socket): Boolean;
procedure tp_NetLoopbackPair(var A: tp_Socket;
  var B: tp_Socket);
procedure tp_NetClose(var S: tp_Socket);
function tp_NetIsListening(var S: tp_Socket): Boolean;
function tp_NetIsConnected(var S: tp_Socket): Boolean;
function tp_NetLocalAddress(var S: tp_Socket;
  var A: tp_NAddress): Boolean;
function tp_NetRemoteAddress(var S: tp_Socket;
  var A: tp_NAddress): Boolean;
function tp_NetAvailable(var S: tp_Socket): Integer;
function tp_NetSend(var S: tp_Socket;
  var Data: tp_ByteChunk): Integer;
function tp_NetSendString(var S: tp_Socket;
  Text: string; var Sent: Integer): Boolean;
function tp_NetRecv(var S: tp_Socket; N: Integer;
  var Data: tp_ByteChunk): Integer;
function tp_NetRecvString(var S: tp_Socket; N: Integer;
  var Text: string): Integer;
function tp_NetPeekByte(var S: tp_Socket; var B: Byte): Boolean;

implementation

var
  Listeners: array[0..15] of tp_SocketPtr;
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
    tp_LastError := tp_NErrAddress;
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

function tp_NetIPv4Address(Host: string; Port: LongInt;
  var A: tp_NAddress): Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetIPv4Address := False;
  if not ValidateIPv4(Host) then
  begin
    tp_LastError := tp_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  tp_NetIPv4Address := True;
end;

function tp_NetHostAddress(Host: string; Port: LongInt;
  var A: tp_NAddress): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetHostAddress := False;
  Ok := Host <> '';
  for I := 1 to Length(Host) do
    if Host[I] = ' ' then
      Ok := False;
  if not Ok then
  begin
    tp_LastError := tp_NErrAddress;
    Exit;
  end;
  if not CheckPort(Port) then
    Exit;
  A.Host := Host;
  A.Port := Port;
  tp_NetHostAddress := True;
end;

function tp_NetParseAddress(Text: string;
  var A: tp_NAddress): Boolean;
var
  Colon, I: Integer;
  HostPart, PortPart: string;
  Port: LongInt;
  AllNumericDots: Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetParseAddress := False;
  Colon := 0;
  for I := 1 to Length(Text) do
    if Text[I] = ':' then
      Colon := I;
  if Colon = 0 then
  begin
    tp_LastError := tp_NErrAddress;
    Exit;
  end;
  HostPart := Copy(Text, 1, Colon - 1);
  PortPart := Copy(Text, Colon + 1, Length(Text));
  if not IsAllDigits(PortPart) then
  begin
    tp_LastError := tp_NErrAddress;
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
    tp_NetParseAddress := tp_NetIPv4Address(HostPart, Port, A)
  else
    tp_NetParseAddress := tp_NetHostAddress(HostPart, Port, A);
end;

procedure tp_NetAddressToString(var A: tp_NAddress;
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

function tp_NetAddressEqual(var A: tp_NAddress;
  var B: tp_NAddress): Boolean;
begin
  tp_NetAddressEqual := EqualTextCI(A.Host, B.Host) and
    (A.Port = B.Port);
end;

function NewStreamPtr: tp_StreamPtr;
var
  R: tp_StreamPtr;
begin
  New(R);
  tp_StreamInit(R^);
  NewStreamPtr := R;
end;

procedure InitConnected(var S: tp_Socket;
  var LocalAddr: tp_NAddress; var RemoteAddr: tp_NAddress;
  MyInbound: tp_StreamPtr;
  PeerInbound: tp_StreamPtr);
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

procedure RegisterListener(P: tp_SocketPtr);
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

procedure UnregisterListener(P: tp_SocketPtr);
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

function FindListener(var Addr: tp_NAddress): tp_SocketPtr;
var
  I: Integer;
begin
  FindListener := nil;
  for I := 0 to ListenerCount - 1 do
    if tp_NetAddressEqual(Listeners[I]^.LocalAddress, Addr) then
      FindListener := Listeners[I];
end;

function tp_NetSocketCreate: tp_Socket;
var
  R: tp_Socket;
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
  tp_LastError := tp_NErrNone;
  tp_NetSocketCreate := R;
end;

function CheckConnected(var S: tp_Socket): Boolean;
begin
  tp_LastError := tp_NErrNone;
  if (S.State <> 2) or (S.Inbound = nil) or
      (S.Outbound = nil) then
  begin
    tp_LastError := tp_NErrState;
    CheckConnected := False;
  end
  else
    CheckConnected := True;
end;

function tp_NetBind(var S: tp_Socket;
  var Addr: tp_NAddress): Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetBind := False;
  if S.State <> 0 then
  begin
    tp_LastError := tp_NErrState;
    Exit;
  end;
  if S.HasLocal then
  begin
    tp_LastError := tp_NErrState;
    Exit;
  end;
  S.LocalAddress := Addr;
  S.HasLocal := True;
  tp_NetBind := True;
end;

function tp_NetListen(var S: tp_Socket): Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetListen := False;
  if S.State <> 0 then
  begin
    tp_LastError := tp_NErrState;
    Exit;
  end;
  if not S.HasLocal then
  begin
    tp_LastError := tp_NErrNoAddress;
    Exit;
  end;
  S.State := 1;
  RegisterListener(@S);
  tp_NetListen := True;
end;

function tp_NetConnect(var S: tp_Socket;
  var Addr: tp_NAddress): Boolean;
var
  Listener: tp_SocketPtr;
  ServerSide: tp_SocketPtr;
  ClientInbound, ServerInbound: tp_StreamPtr;
  ClientAddr: tp_NAddress;
begin
  tp_LastError := tp_NErrNone;
  tp_NetConnect := False;
  if S.State <> 0 then
  begin
    tp_LastError := tp_NErrState;
    Exit;
  end;
  Listener := FindListener(Addr);
  if Listener = nil then
  begin
    tp_LastError := tp_NErrRefused;
    Exit;
  end;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  tp_NetHostAddress('127.0.0.1', NextEphemeralPort, ClientAddr);
  Inc(NextEphemeralPort);
  New(ServerSide);
  ClientInbound := NewStreamPtr;
  ServerInbound := NewStreamPtr;
  InitConnected(S, ClientAddr, Addr, ClientInbound, ServerInbound);
  InitConnected(ServerSide^, Addr, ClientAddr, ServerInbound,
    ClientInbound);
  if Listener^.PendingCount < tp_MaxPending then
  begin
    Listener^.Pending[Listener^.PendingCount] := ServerSide;
    Inc(Listener^.PendingCount);
  end;
  tp_NetConnect := True;
end;

function tp_NetAccept(var S: tp_Socket;
  var Accepted: tp_Socket): Boolean;
var
  Head: tp_SocketPtr;
  I: Integer;
begin
  tp_LastError := tp_NErrNone;
  tp_NetAccept := False;
  if S.State <> 1 then
  begin
    tp_LastError := tp_NErrState;
    Exit;
  end;
  if S.PendingCount = 0 then
  begin
    tp_LastError := tp_NErrNoPending;
    Exit;
  end;
  Head := S.Pending[0];
  Accepted := Head^;
  for I := 0 to S.PendingCount - 2 do
    S.Pending[I] := S.Pending[I + 1];
  Dec(S.PendingCount);
  Dispose(Head);
  tp_NetAccept := True;
end;

procedure tp_NetLoopbackPair(var A: tp_Socket;
  var B: tp_Socket);
var
  AInbound, BInbound: tp_StreamPtr;
  AAddr, BAddr: tp_NAddress;
begin
  tp_LastError := tp_NErrNone;
  AInbound := NewStreamPtr;
  BInbound := NewStreamPtr;
  if NextEphemeralPort = 0 then
    NextEphemeralPort := 50000;
  tp_NetIPv4Address('127.0.0.1', NextEphemeralPort, AAddr);
  Inc(NextEphemeralPort);
  tp_NetIPv4Address('127.0.0.1', NextEphemeralPort, BAddr);
  Inc(NextEphemeralPort);
  A := tp_NetSocketCreate;
  B := tp_NetSocketCreate;
  InitConnected(A, AAddr, BAddr, AInbound, BInbound);
  InitConnected(B, BAddr, AAddr, BInbound, AInbound);
end;

procedure tp_NetClose(var S: tp_Socket);
begin
  if S.State = 1 then
    UnregisterListener(@S);
  S.State := 0;
  S.Inbound := nil;
  S.Outbound := nil;
  S.PendingCount := 0;
end;

function tp_NetIsListening(var S: tp_Socket): Boolean;
begin
  tp_NetIsListening := S.State = 1;
end;

function tp_NetIsConnected(var S: tp_Socket): Boolean;
begin
  tp_NetIsConnected := S.State = 2;
end;

function tp_NetLocalAddress(var S: tp_Socket;
  var A: tp_NAddress): Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetLocalAddress := False;
  if not S.HasLocal then
  begin
    tp_LastError := tp_NErrNoAddress;
    Exit;
  end;
  A := S.LocalAddress;
  tp_NetLocalAddress := True;
end;

function tp_NetRemoteAddress(var S: tp_Socket;
  var A: tp_NAddress): Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetRemoteAddress := False;
  if not S.HasRemote then
  begin
    tp_LastError := tp_NErrNoAddress;
    Exit;
  end;
  A := S.RemoteAddress;
  tp_NetRemoteAddress := True;
end;

function tp_NetAvailable(var S: tp_Socket): Integer;
begin
  if not CheckConnected(S) then
  begin
    tp_NetAvailable := 0;
    Exit;
  end;
  tp_NetAvailable := tp_StreamAvailable(S.Inbound^);
end;

function tp_NetSend(var S: tp_Socket;
  var Data: tp_ByteChunk): Integer;
var
  I: Integer;
  Ok: Boolean;
begin
  tp_LastError := tp_NErrNone;
  tp_NetSend := 0;
  if not CheckConnected(S) then
    Exit;
  Ok := True;
  for I := 0 to Data.Count - 1 do
    Ok := tp_StreamWriteByte(S.Outbound^, Data.Data[I]) and Ok;
  if Ok then
    tp_NetSend := Data.Count;
end;

function tp_NetSendString(var S: tp_Socket;
  Text: string; var Sent: Integer): Boolean;
var
  Chunk: tp_ByteChunk;
  I: Integer;
begin
  Chunk.Count := Length(Text);
  if Chunk.Count > 256 then
    Chunk.Count := 256;
  for I := 1 to Chunk.Count do
    Chunk.Data[I - 1] := Byte(Text[I]);
  Sent := tp_NetSend(S, Chunk);
  tp_NetSendString := tp_LastError = tp_NErrNone;
end;

function tp_NetRecv(var S: tp_Socket; N: Integer;
  var Data: tp_ByteChunk): Integer;
var
  I, Avail: Integer;
  B: Byte;
  Ok: Boolean;
begin
  tp_LastError := tp_NErrNone;
  Data.Count := 0;
  tp_NetRecv := 0;
  if not CheckConnected(S) then
    Exit;
  Avail := tp_NetAvailable(S);
  if N > Avail then
    N := Avail;
  if N > 256 then
    N := 256;
  if N < 0 then
    N := 0;
  Ok := True;
  for I := 0 to N - 1 do
  begin
    Ok := tp_StreamReadByte(S.Inbound^, B) and Ok;
    Data.Data[I] := B;
  end;
  if Ok then
  begin
    Data.Count := N;
    tp_NetRecv := N;
  end;
end;

function tp_NetRecvString(var S: tp_Socket; N: Integer;
  var Text: string): Integer;
var
  Chunk: tp_ByteChunk;
  Got, I: Integer;
begin
  Got := tp_NetRecv(S, N, Chunk);
  Text := '';
  for I := 0 to Got - 1 do
    Text := Text + Chr(Chunk.Data[I]);
  tp_NetRecvString := Got;
end;

function tp_NetPeekByte(var S: tp_Socket; var B: Byte): Boolean;
begin
  tp_LastError := tp_NErrNone;
  B := 0;
  tp_NetPeekByte := False;
  if not CheckConnected(S) then
    Exit;
  tp_NetPeekByte := tp_StreamPeekByte(S.Inbound^, B);
end;

end.
