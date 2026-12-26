unit NetX;

{ NetX - socket-style networking core (own infrastructure unit, Field B, M8).

  The portable state machine and API shape that transports sit behind
  (see ARCHITECTURE.md backend seam): address values with validation
  and "host:port" parsing, a closed/bound/listening/connected socket
  lifecycle, and byte send/receive over StreamX buffers.

  v0.1 transport: an in-process loopback. NetConnect/NetListen/NetAccept
  work through a unit-level listener registry, and NetLoopbackPair
  creates a directly cross-linked socket pair; both deliver bytes
  through heap-linked TByteStream buffers. The API is deliberately
  non-blocking: NetRecv returns what is available (0 when none) rather
  than waiting. Stream buffers for a pair are owned by the pair and
  are not disposed by NetClose (documented; harness-scale lifetimes).

  Transport seam (added 2026-12-10): a socket created with
  NetAttachTransport dispatches lifecycle and byte operations through
  a TNetTransport record of plain procedures/functions (the portable
  equivalent of a vtable). The default remains the in-process loopback;
  units/fpc/NetX/NetXSockets.pas supplies a real TCP transport backed by
  FPC's Sockets/BaseUnix units, outside this OS-free core. A transport
  owns its own OS handle in TNetSocket.Tag; stream buffers stay nil for
  transport sockets.

  Documented gaps / backend seams:
    - Real wire transports (FPC Sockets unit, MacTCP, Lisa serial) are
      per-target backends implementing this same shape; they are not in
      this portable core, and no OS-specific units are used here.
    - No DNS resolution (hostnames are carried as text), no UDP, no
      TLS. The sockets backend resolves IPv4 hostnames via the system
      resolver; other transports may not.
    - NetAccept raises when no connection is pending (non-blocking).

  Layers: this unit is portable core plus a transport seam. Down-port
  seams:
    - exceptions -> error codes (raise sites are marked)
    - unit-level listener registry -> per-target transport table
    - TNetTransport -> per-target transport record }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, StreamX;

type
  ENetError = class(EArgumentException);
  PByteStream = ^TByteStream;

  TNetAddress = record
    Host: string;
    Port: Integer;
  end;

  TNetSocketState = (nssClosed, nssListening, nssConnected);

  PNetTransport = ^TNetTransport;
  PNetSocket = ^TNetSocket;
  TNetSocket = record
    State: TNetSocketState;
    LocalAddress: TNetAddress;
    RemoteAddress: TNetAddress;
    HasLocal: Boolean;
    HasRemote: Boolean;
    Inbound: PByteStream;    { bytes arriving at this socket }
    Outbound: PByteStream;   { peer's Inbound buffer }
    Pending: array of PNetSocket;  { listening only: queued accepts }
    Transport: PNetTransport; { nil = in-process loopback }
    Tag: PtrInt;             { transport-private handle }
  end;

  { Backend seam. A transport supplies real wire operations; the core
    keeps address validation, lifecycle checks and error wording. All
    callbacks receive the socket by pointer so the backend can update
    the caller's record. }
  TNetTransport = record
    Name: string;
    Bind: procedure(S: PNetSocket; const Addr: TNetAddress);
    Listen: procedure(S: PNetSocket);
    Connect: procedure(S: PNetSocket; const Addr: TNetAddress);
    Accept: procedure(S: PNetSocket; out Accepted: TNetSocket);
    Close: procedure(S: PNetSocket);
    Send: function(S: PNetSocket; const Data: TByteArray): Integer;
    Recv: function(S: PNetSocket; N: Integer;
      out Data: TByteArray): Integer;
    Available: function(S: PNetSocket): Integer;
    Peek: function(S: PNetSocket; out B: Byte): Boolean;
  end;

{ ---- Transport seam ---- }
procedure NetAttachTransport(var S: TNetSocket; T: PNetTransport);
function NetTransportName(const S: TNetSocket): string;
function NetHasTransport(const S: TNetSocket): Boolean;

{ ---- Addresses ---- }
function NetIPv4Address(const Host: string; Port: Integer): TNetAddress;
function NetHostAddress(const Host: string; Port: Integer): TNetAddress;
function NetParseAddress(const Text: string): TNetAddress;
function NetAddressToString(const A: TNetAddress): string;
function NetAddressEqual(const A, B: TNetAddress): Boolean;

{ ---- Socket lifecycle ---- }
function NetSocketCreate: TNetSocket;
procedure NetBind(var S: TNetSocket; const Addr: TNetAddress);
procedure NetListen(var S: TNetSocket);
procedure NetConnect(var S: TNetSocket; const Addr: TNetAddress);
procedure NetAccept(var S: TNetSocket; out Accepted: TNetSocket);
procedure NetLoopbackPair(out A, B: TNetSocket);
procedure NetClose(var S: TNetSocket);
function NetIsListening(const S: TNetSocket): Boolean;
function NetIsConnected(const S: TNetSocket): Boolean;
function NetLocalAddress(const S: TNetSocket): TNetAddress;
function NetRemoteAddress(const S: TNetSocket): TNetAddress;

{ ---- Byte transfer (non-blocking) ---- }
function NetAvailable(const S: TNetSocket): Integer;
function NetSend(var S: TNetSocket; const Data: TByteArray): Integer;
function NetSendString(var S: TNetSocket; const Text: string): Integer;
function NetRecv(var S: TNetSocket; N: Integer;
  out Data: TByteArray): Integer;
function NetRecvString(var S: TNetSocket; N: Integer;
  out Text: string): Integer;
function NetPeekByte(const S: TNetSocket; out B: Byte): Boolean;

implementation

{ without a transport all sockets live in this process: a connection is a pair
  of byte streams, and this list replaces the network }
{ ---- Private state: listener registry (in-process transport) ---- }

var
  Listeners: array of PNetSocket;
  { the port of the next client, counted up; the range is that of dynamic
    ports }
  NextEphemeralPort: Integer = 50000;

{ the pointer must stay valid until NetClose, so a listener must not be moved
  }
procedure RegisterListener(P: PNetSocket);
var
  I: Integer;
begin
  { not twice }
  for I := 0 to High(Listeners) do
    if Listeners[I] = P then
      Exit;
  SetLength(Listeners, Length(Listeners) + 1);
  Listeners[High(Listeners)] := P;
end;

procedure UnregisterListener(P: PNetSocket);
var
  I, J: Integer;
begin
  for I := 0 to High(Listeners) do
    if Listeners[I] = P then
    begin
      { closes the gap and keeps the order }
      for J := I to High(Listeners) - 1 do
        Listeners[J] := Listeners[J + 1];
      SetLength(Listeners, Length(Listeners) - 1);
      Exit;
    end;
end;

function FindListener(const Addr: TNetAddress): PNetSocket;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Listeners) do
    { the address itself, and nothing for all interfaces }
    if NetAddressEqual(Listeners[I]^.LocalAddress, Addr) then
    begin
      Result := Listeners[I];
      Exit;
    end;
end;

{ ---- Private helpers ---- }

procedure CheckPort(Port: Integer);  { entry point }
begin
  if (Port < 0) or (Port > 65535) then
    raise ENetError.CreateFmt('port %d out of range (0..65535)', [Port]);
end;

{ an empty string is no number }
function IsAllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  Result := Length(S) > 0;
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      Result := False;
end;

function ParseOctet(const S: string): Integer;  { entry point }
var
  V, I: Integer;
begin
  if not IsAllDigits(S) then
    raise ENetError.CreateFmt('invalid IPv4 octet ''%s''', [S]);
  V := 0;
  { may be written with zeros in front, as in 010, which is 10 here }
  for I := 1 to Length(S) do
    V := V * 10 + (Ord(S[I]) - Ord('0'));
  if V > 255 then
    raise ENetError.CreateFmt('IPv4 octet %d out of range (0..255)', [V]);
  Result := V;
end;

procedure ValidateIPv4(const Host: string);  { entry point }
var
  Parts: Integer;
  I, Start: Integer;
  Part: string;
begin
  Parts := 0;
  Start := 1;
  { one step past the end, to finish the last part }
  for I := 1 to Length(Host) + 1 do
  begin
    if (I > Length(Host)) or (Host[I] = '.') then
    begin
      Part := Copy(Host, Start, I - Start);
      ParseOctet(Part);
      Inc(Parts);
      Start := I + 1;
    end;
  end;
  if Parts <> 4 then
    raise ENetError.CreateFmt(
      'IPv4 address ''%s'' must have 4 octets', [Host]);
end;

{ only the crudest mistakes; whether a name exists is found out when it is
  used }
procedure ValidateHostname(const Host: string);  { entry point }
var
  I: Integer;
begin
  if Host = '' then
    raise ENetError.Create('host must not be empty');
  for I := 1 to Length(Host) do
    if Host[I] = ' ' then
      raise ENetError.CreateFmt(
        'invalid host name ''%s''', [Host]);
end;

{ a stream on the heap, since both sockets of a connection point to it }
function NewStream: PByteStream;
begin
  New(Result);
  Result^ := StreamCreate;
end;

{ a socket at one end of a connection. What one side writes is what the other
  one reads, so the caller passes the same two streams crosswise }
procedure InitConnected(var S: TNetSocket;
  const LocalAddr, RemoteAddr: TNetAddress;
  MyInbound, PeerInbound: PByteStream);
begin
  S.State := nssConnected;
  S.LocalAddress := LocalAddr;
  S.HasLocal := True;
  S.RemoteAddress := RemoteAddr;
  S.HasRemote := True;
  S.Inbound := MyInbound;
  S.Outbound := PeerInbound;
  S.Pending := nil;
  S.Transport := nil;
  S.Tag := 0;
end;

{ with a transport the streams are not used }
procedure CheckConnected(const S: TNetSocket);  { entry point }
begin
  if S.State <> nssConnected then
    raise ENetError.Create('socket is not connected');
  if (S.Transport = nil) and ((S.Inbound = nil) or (S.Outbound = nil)) then
    raise ENetError.Create('socket transport is not available');
end;

{ ---- Transport seam ---- }

{ from here on every call goes to the functions in T }
procedure NetAttachTransport(var S: TNetSocket; T: PNetTransport);
begin
  S.Transport := T;
  S.Tag := 0;
end;

function NetTransportName(const S: TNetSocket): string;
begin
  if S.Transport = nil then
    Result := 'loopback'
  else
    Result := S.Transport^.Name;
end;

function NetHasTransport(const S: TNetSocket): Boolean;
begin
  Result := S.Transport <> nil;
end;

{ ---- Addresses ---- }

function NetIPv4Address(const Host: string; Port: Integer): TNetAddress;
begin
  ValidateIPv4(Host);
  CheckPort(Port);
  Result.Host := Host;
  Result.Port := Port;
end;

function NetHostAddress(const Host: string; Port: Integer): TNetAddress;
begin
  ValidateHostname(Host);
  CheckPort(Port);
  Result.Host := Host;
  Result.Port := Port;
end;

function NetParseAddress(const Text: string): TNetAddress;
var
  Colon, I: Integer;
  HostPart, PortPart: string;
  Port: Integer;
  AllNumericDots: Boolean;
begin
  { the last colon parts host and port }
  Colon := 0;
  for I := 1 to Length(Text) do
    if Text[I] = ':' then
      Colon := I;
  if Colon = 0 then
    raise ENetError.CreateFmt(
      'address ''%s'' must have the form host:port', [Text]);
  HostPart := Copy(Text, 1, Colon - 1);
  PortPart := Copy(Text, Colon + 1, Length(Text));
  if not IsAllDigits(PortPart) then
    raise ENetError.CreateFmt('invalid port ''%s''', [PortPart]);
  Port := 0;
  { a port of very many digits would overflow here; CheckPort sees the result
    }
  for I := 1 to Length(PortPart) do
    Port := Port * 10 + (Ord(PortPart[I]) - Ord('0'));
  { only digits and dots: then it must be a real IPv4 address, and 1.2.3 is an
    error, no name }
  AllNumericDots := True;
  if HostPart = '' then
    AllNumericDots := False;
  for I := 1 to Length(HostPart) do
    if not (((HostPart[I] >= '0') and (HostPart[I] <= '9')) or
        (HostPart[I] = '.')) then
      AllNumericDots := False;
  if AllNumericDots then
    Result := NetIPv4Address(HostPart, Port)
  else
    Result := NetHostAddress(HostPart, Port);
end;

function NetAddressToString(const A: TNetAddress): string;
begin
  Result := A.Host + ':' + IntToStr(A.Port);
end;

function NetAddressEqual(const A, B: TNetAddress): Boolean;
begin
  { names of hosts do not care about capitals }
  Result := (CompareText(A.Host, B.Host) = 0) and (A.Port = B.Port);
end;

{ ---- Socket lifecycle ---- }

{ a socket that is closed and has no address yet }
function NetSocketCreate: TNetSocket;
begin
  Result.State := nssClosed;
  Result.LocalAddress.Host := '';
  Result.LocalAddress.Port := 0;
  Result.RemoteAddress.Host := '';
  Result.RemoteAddress.Port := 0;
  Result.HasLocal := False;
  Result.HasRemote := False;
  Result.Inbound := nil;
  Result.Outbound := nil;
  Result.Pending := nil;
  Result.Transport := nil;
  Result.Tag := 0;
end;

procedure NetBind(var S: TNetSocket; const Addr: TNetAddress);
begin
  { the same order of calls as with real sockets: bind, listen, accept }
  if S.State <> nssClosed then
    raise ENetError.Create('cannot bind: socket is not closed');
  if S.HasLocal then
    raise ENetError.Create('cannot bind: address already bound');
  { a transport sets the address itself, as the system may pick the port }
  if S.Transport <> nil then
    S.Transport^.Bind(@S, Addr)
  else
  begin
    S.LocalAddress := Addr;
    S.HasLocal := True;
  end;
end;

procedure NetListen(var S: TNetSocket);
begin
  if S.State <> nssClosed then
    raise ENetError.Create('cannot listen: socket is not closed');
  if not S.HasLocal then
    raise ENetError.Create('cannot listen: socket is not bound');
  if S.Transport <> nil then
    S.Transport^.Listen(@S)
  else
    RegisterListener(@S);
  S.State := nssListening;
end;

{ connects at once: the listener has only to be in the list. The connection
  waits there for Accept }
procedure NetConnect(var S: TNetSocket; const Addr: TNetAddress);
var
  Listener: PNetSocket;
  ServerSide: PNetSocket;
  ClientInbound, ServerInbound: PByteStream;
  ClientAddr: TNetAddress;
begin
  if S.State <> nssClosed then
    raise ENetError.Create('cannot connect: socket is not closed');
  if S.Transport <> nil then
  begin
    S.Transport^.Connect(@S, Addr);
    Exit;
  end;
  Listener := FindListener(Addr);
  { what a real network says if nobody listens }
  if Listener = nil then
    raise ENetError.CreateFmt('connection refused: %s',
      [NetAddressToString(Addr)]);
  ClientAddr := NetHostAddress('127.0.0.1', NextEphemeralPort);
  Inc(NextEphemeralPort);
  { the socket for the other side, handed out by NetAccept }
  New(ServerSide);
  ClientInbound := NewStream;
  ServerInbound := NewStream;
  { the streams are swapped between the two }
  InitConnected(S, ClientAddr, Addr, ClientInbound, ServerInbound);
  InitConnected(ServerSide^, Addr, ClientAddr, ServerInbound, ClientInbound);
  SetLength(Listener^.Pending, Length(Listener^.Pending) + 1);
  Listener^.Pending[High(Listener^.Pending)] := ServerSide;
end;

procedure NetAccept(var S: TNetSocket; out Accepted: TNetSocket);
var
  Head: PNetSocket;
  I: Integer;
begin
  if S.State <> nssListening then
    raise ENetError.Create('cannot accept: socket is not listening');
  if S.Transport <> nil then
  begin
    S.Transport^.Accept(@S, Accepted);
    Exit;
  end;
  { never waits: without a connection it is an error }
  if Length(S.Pending) = 0 then
    raise ENetError.Create('cannot accept: no pending connection');
  { the one that has waited longest }
  Head := S.Pending[0];
  Accepted := Head^;
  for I := 0 to High(S.Pending) - 1 do
    S.Pending[I] := S.Pending[I + 1];
  SetLength(S.Pending, Length(S.Pending) - 1);
  { only the record; the streams go on in Accepted }
  Dispose(Head);
end;

{ two connected sockets without a listener, good for tests }
procedure NetLoopbackPair(out A, B: TNetSocket);
var
  AInbound, BInbound: PByteStream;
  AAddr, BAddr: TNetAddress;
begin
  AInbound := NewStream;
  BInbound := NewStream;
  AAddr := NetIPv4Address('127.0.0.1', NextEphemeralPort);
  Inc(NextEphemeralPort);
  BAddr := NetIPv4Address('127.0.0.1', NextEphemeralPort);
  Inc(NextEphemeralPort);
  A := NetSocketCreate;
  B := NetSocketCreate;
  { the streams crosswise, so each side reads what the other one writes }
  InitConnected(A, AAddr, BAddr, AInbound, BInbound);
  InitConnected(B, BAddr, AAddr, BInbound, AInbound);
end;

{ the streams are not freed, since the other side may still read from them }
procedure NetClose(var S: TNetSocket);
begin
  if S.Transport <> nil then
    S.Transport^.Close(@S)
  else if S.State = nssListening then
    UnregisterListener(@S);
  S.State := nssClosed;
  S.Inbound := nil;
  S.Outbound := nil;
  S.Pending := nil;
  { with sockets of the system the tag held the descriptor }
  S.Tag := 0;
end;

function NetIsListening(const S: TNetSocket): Boolean;
begin
  Result := S.State = nssListening;
end;

function NetIsConnected(const S: TNetSocket): Boolean;
begin
  Result := S.State = nssConnected;
end;

function NetLocalAddress(const S: TNetSocket): TNetAddress;
begin
  if not S.HasLocal then
    raise ENetError.Create('socket has no local address');
  Result := S.LocalAddress;
end;

function NetRemoteAddress(const S: TNetSocket): TNetAddress;
begin
  if not S.HasRemote then
    raise ENetError.Create('socket has no remote address');
  Result := S.RemoteAddress;
end;

{ ---- Byte transfer (non-blocking) ---- }

{ the bytes that can be read without waiting }
function NetAvailable(const S: TNetSocket): Integer;
begin
  CheckConnected(S);
  if S.Transport <> nil then
    Result := S.Transport^.Available(@S)
  else
    Result := StreamAvailable(S.Inbound^);
end;

function NetSend(var S: TNetSocket; const Data: TByteArray): Integer;
begin
  CheckConnected(S);
  if S.Transport <> nil then
    Result := S.Transport^.Send(@S, Data)
  else
  begin
    { a stream takes everything, so all has been sent }
    StreamWriteBytes(S.Outbound^, Data);
    Result := Length(Data);
  end;
end;

function NetSendString(var S: TNetSocket; const Text: string): Integer;
var
  Data: TByteArray = nil;
  I: Integer;
begin
  SetLength(Data, Length(Text));
  for I := 1 to Length(Text) do
    { byte by byte, without looking at the encoding }
    Data[I - 1] := Byte(Text[I]);
  Result := NetSend(S, Data);
end;

{ up to N bytes; 0 if there is nothing at the moment }
function NetRecv(var S: TNetSocket; N: Integer;
  out Data: TByteArray): Integer;
begin
  CheckConnected(S);
  if S.Transport <> nil then
    Result := S.Transport^.Recv(@S, N, Data)
  else
    Result := StreamRead(S.Inbound^, N, Data);
end;

function NetRecvString(var S: TNetSocket; N: Integer;
  out Text: string): Integer;
var
  Data: TByteArray = nil;
  I: Integer;
begin
  CheckConnected(S);
  if S.Transport <> nil then
  begin
    Result := S.Transport^.Recv(@S, N, Data);
    Text := '';
    SetLength(Text, Length(Data));
    for I := 0 to High(Data) do
      Text[I + 1] := Char(Data[I]);
  end
  else
    Result := StreamReadString(S.Inbound^, N, Text);
end;

{ looks at the next byte without taking it }
function NetPeekByte(const S: TNetSocket; out B: Byte): Boolean;
begin
  CheckConnected(S);
  if S.Transport <> nil then
    Result := S.Transport^.Peek(@S, B)
  else
    Result := StreamPeekByte(S.Inbound^, B);
end;

end.
