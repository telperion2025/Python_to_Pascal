unit NetXSockets;

{ NetXSockets - real TCP transport for NetX (Field B, Mac-Pi Phase 1).

  This is the first real-wire backend behind the NetX transport seam:
  TNetTransport is implemented with FPC's Sockets unit (plus BaseUnix on
  Unix and a few ws2_32 calls on Windows), so
  NetX's address validation, lifecycle checks and error wording stay in
  the portable core while bytes travel over the OS TCP stack.

  Usage:
    S := NetSocketsCreate;                   (* real TCP transport *)
    NetBind(S, NetIPv4Address('0.0.0.0', 2323));
    NetListen(S);
    ...
    C := NetSocketsCreate;
    NetConnect(C, NetIPv4Address('127.0.0.1', 2323));
    NetAccept(S, A);

  Behaviour follows the NetX core contract: Accept and Recv are
  non-blocking (Accept raises 'cannot accept: no pending connection'
  when nothing is queued; Recv returns 0 when nothing is available).
  Connect waits up to NetSocketsConnectTimeoutMs for the TCP handshake;
  Send waits up to NetSocketsSendTimeoutMs for buffer space, then raises.
  A hostname in a TNetAddress is resolved with the system IPv4 resolver.

  Scope: TCP/IPv4 only. UDP, TLS, timeouts on Recv, and IPv6 are
  documented gaps. This unit is OS-specific by design (the seam), and is
  not used by the portable core.

  Errors: ENetError (from NetX), with syscall text appended where useful.

  Verified by test_NetX.pas (loopback over 127.0.0.1, send/recv, close,
  non-blocking accept, connect-refused) on FPC 3.2.2. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Sockets, {$IFDEF UNIX}BaseUnix{$ELSE}ctypes{$ENDIF}, StreamX, NetX;

type
  ENetSocketsError = class(ENetError);

var
  NetSocketsConnectTimeoutMs: Integer = 5000;
  NetSocketsSendTimeoutMs: Integer = 5000;
  NetSocketsListenBacklog: Integer = 16;

{ The transport record; attach it to a socket or use NetSocketsCreate. }
function NetSocketsTransport: PNetTransport;
function NetSocketsCreate: TNetSocket;

implementation

{ the FPC units have no resolver of their own that also reads /etc/hosts and
  asks the servers of the system in the same way as other programs, so that of
  libc is used }
{$IFDEF UNIX}
{ ---- libc resolver (Unix) ---- }

type
  PHostEnt = ^THostEnt;
  THostEnt = record
    h_name: PChar;
    h_aliases: ^PChar;
    h_addrtype: cint;
    h_length: cint;
    h_addr_list: ^PChar;
  end;

function gethostbyname(Name: PChar): PHostEnt; cdecl;
  external 'c' name 'gethostbyname';
{$ELSE}
{ ---- Winsock (Windows) ----
  FPC's Sockets unit covers socket/bind/listen/connect/accept/send/recv
  over Winsock and calls WSAStartup itself. The rest is declared here
  from ws2_32.dll rather than through the WinSock2 unit, whose type names
  clash with Sockets'. }

type
  PHostEnt = ^THostEnt;
  THostEnt = record         { Winsock hostent: 16-bit type and length }
    h_name: PChar;
    h_aliases: ^PChar;
    h_addrtype: SmallInt;
    h_length: SmallInt;
    h_addr_list: ^PChar;
  end;
  TWsFdSet = record
    { Winsock has a list of handles here, not a set of bits as in Unix }
    fd_count: Cardinal;
    fd_array: array[0..63] of PtrUInt;
  end;
  TWsTimeVal = record
    tv_sec, tv_usec: LongInt;
  end;

const
  { turns waiting on or off for a socket }
  WSA_FIONBIO = LongInt($8004667E);
  WSAEWOULDBLOCK = 10035;
  { a non-blocking connect/accept/recv that would block reports
    WSAEWOULDBLOCK on Windows where POSIX uses EINPROGRESS/EAGAIN }
  ESysEAGAIN = WSAEWOULDBLOCK;
  ESysEINPROGRESS = WSAEWOULDBLOCK;

function gethostbyname(Name: PChar): PHostEnt; stdcall;
  external 'ws2_32.dll' name 'gethostbyname';
function ws_ioctlsocket(S: PtrUInt; Cmd: LongInt;
  var Arg: Cardinal): Integer; stdcall;
  external 'ws2_32.dll' name 'ioctlsocket';
function ws_select(Nfds: Integer; ReadFds, WriteFds, ExceptFds: Pointer;
  Timeout: Pointer): Integer; stdcall;
  external 'ws2_32.dll' name 'select';
function ws_closesocket(S: PtrUInt): Integer; stdcall;
  external 'ws2_32.dll' name 'closesocket';
function ws_WSAGetLastError: Integer; stdcall;
  external 'ws2_32.dll' name 'WSAGetLastError';
{$ENDIF}

var
  SocketsTransport: TNetTransport;

{ ---- Helpers ---- }

{ the last error of a socket call; Windows keeps it apart from other errors }
function SockErr: Integer;
begin
  {$IFDEF UNIX}
  Result := fpGetErrno;
  {$ELSE}
  Result := ws_WSAGetLastError;
  {$ENDIF}
end;

function ErrText: string;
begin
  Result := SysErrorMessage(SockErr);
end;

{ Tag holds the descriptor }
function SocketHandle(S: PNetSocket): cint;
begin
  Result := cint(S^.Tag);
end;

{ no call may wait, since the whole interface of NetX does not wait }
procedure SetNonBlocking(Fd: cint);
{$IFDEF UNIX}
begin
  { reads the flags first, so that the others stay as they are }
  fpFcntl(Fd, F_SetFl, fpFcntl(Fd, F_GetFl, 0) or O_NONBLOCK);
end;
{$ELSE}
var
  On: Cardinal;
begin
  On := 1;
  ws_ioctlsocket(PtrUInt(Fd), WSA_FIONBIO, On);
end;
{$ENDIF}

procedure CloseFd(Fd: cint);
begin
  if Fd >= 0 then
    {$IFDEF UNIX}fpClose(Fd){$ELSE}ws_closesocket(PtrUInt(Fd)){$ENDIF};
end;

{ Returns the IPv4 address in host byte order. }
function ResolveIPv4(const Host: string; out Addr: LongWord): Boolean;
var
  HE: PHostEnt;
  Written: in_addr;
  Raw: LongWord;
begin
  Addr := 0;
  { an empty host means every address of this computer }
  if Host = '' then
    Exit(True);
  { StrToHostAddr would give 0.0.0.0 for a name, which is this computer }
  if TryStrToHostAddr(Host, Written) then
  begin
    Addr := Written.s_addr;
    Exit(True);
  end;
  { a name; only the first address is used }
  HE := gethostbyname(PChar(Host));
  if (HE = nil) or (HE^.h_addr_list = nil) or
     (HE^.h_addr_list^ = nil) then
    Exit(False);
  Raw := 0;
  { the address comes in network order }
  Move(HE^.h_addr_list^^, Raw, SizeOf(Raw));
  Addr := ntohl(Raw);
  Result := True;
end;

function ToSockAddr(const Addr: TNetAddress;
  out SA: TInetSockAddr): Boolean;
var
  IA: LongWord;
begin
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(Word(Addr.Port));
  if not ResolveIPv4(Addr.Host, IA) then
    Exit(False);
  { an address and a port as the system wants them, in network byte order }
  SA.sin_addr.s_addr := htonl(IA);
  Result := True;
end;

{ and back into text }
function FromSockAddr(const SA: TInetSockAddr): TNetAddress;
var
  A: LongWord;
begin
  A := ntohl(SA.sin_addr.s_addr);
  Result.Host := IntToStr((A shr 24) and $FF) + '.' +
    IntToStr((A shr 16) and $FF) + '.' +
    IntToStr((A shr 8) and $FF) + '.' +
    IntToStr(A and $FF);
  Result.Port := ntohs(SA.sin_port);
end;

{ the address on our side, which the system has chosen; 0.0.0.0:0 if it cannot
  be found out }
function LocalSockAddr(Fd: cint): TNetAddress;
var
  SA: TInetSockAddr;
  Len: TSockLen;
begin
  FillChar(SA, SizeOf(SA), 0);
  Len := SizeOf(SA);
  try
    if fpGetSockName(Fd, PSockAddr(@SA), @Len) = 0 then
      Result := FromSockAddr(SA)
    else
      Result.Host := '';
  except
    Result.Host := '';
  end;
  if Result.Host = '' then
  begin
    Result.Host := '0.0.0.0';
    Result.Port := 0;
  end;
end;

{ the same for the other side }
function PeerSockAddr(Fd: cint): TNetAddress;
var
  SA: TInetSockAddr;
  Len: TSockLen;
begin
  FillChar(SA, SizeOf(SA), 0);
  Len := SizeOf(SA);
  try
    if fpGetPeerName(Fd, PSockAddr(@SA), @Len) = 0 then
      Result := FromSockAddr(SA)
    else
      Result.Host := '';
  except
    Result.Host := '';
  end;
  if Result.Host = '' then
  begin
    Result.Host := '0.0.0.0';
    Result.Port := 0;
  end;
end;

{$IFDEF UNIX}
{ waits until the socket can be written to; also how a connection reports that
  it is ready }
function WaitWritable(Fd: cint; TimeoutMs: Integer): Boolean;
var
  Fds: TFDSet;
  TV: TTimeVal;
begin
  fpFD_ZERO(Fds);
  fpFD_SET(Fd, Fds);
  TV.tv_sec := TimeoutMs div 1000;
  TV.tv_usec := (TimeoutMs mod 1000) * 1000;
  { the set for writing is the third argument }
  Result := fpSelect(Fd + 1, nil, @Fds, nil, @TV) > 0;
end;

{ whether something can be read right now, without waiting; the end of a
  connection counts too }
function WaitReadable(Fd: cint): Boolean;
var
  Fds: TFDSet;
  TV: TTimeVal;
begin
  fpFD_ZERO(Fds);
  fpFD_SET(Fd, Fds);
  TV.tv_sec := 0;
  TV.tv_usec := 0;
  Result := fpSelect(Fd + 1, @Fds, nil, nil, @TV) > 0;
end;
{$ELSE}
{ A refused non-blocking connect is reported in the exception set on
  Windows (it never becomes writable), so watch both; SO_ERROR then
  tells refused from connected. }
function WaitWritable(Fd: cint; TimeoutMs: Integer): Boolean;
var
  W, E: TWsFdSet;
  TV: TWsTimeVal;
begin
  W.fd_count := 1;
  W.fd_array[0] := PtrUInt(Fd);
  E := W;
  TV.tv_sec := TimeoutMs div 1000;
  TV.tv_usec := (TimeoutMs mod 1000) * 1000;
  { Windows ignores the first argument }
  Result := ws_select(0, nil, @W, @E, @TV) > 0;
end;

function WaitReadable(Fd: cint): Boolean;
var
  R: TWsFdSet;
  TV: TWsTimeVal;
begin
  R.fd_count := 1;
  R.fd_array[0] := PtrUInt(Fd);
  TV.tv_sec := 0;
  TV.tv_usec := 0;
  Result := ws_select(0, @R, nil, nil, @TV) > 0;
end;
{$ENDIF}

{ ---- Transport callbacks ---- }

procedure TransportBind(S: PNetSocket; const Addr: TNetAddress);
var
  Fd: cint;
  SA: TInetSockAddr;
  Reuse: cint;
begin
  if not ToSockAddr(Addr, SA) then
    raise ENetSocketsError.CreateFmt('cannot resolve host ''%s''', [Addr.Host]);
  Fd := fpSocket(AF_INET, SOCK_STREAM, 0);
  if Fd < 0 then
    raise ENetSocketsError.Create('socket: ' + ErrText);
  { a server can start again while old connections are still being closed }
  Reuse := 1;
  fpSetSockOpt(Fd, SOL_SOCKET, SO_REUSEADDR, @Reuse, SizeOf(Reuse));
  SetNonBlocking(Fd);
  if fpBind(Fd, PSockAddr(@SA), SizeOf(SA)) <> 0 then
  begin
    CloseFd(Fd);
    raise ENetSocketsError.CreateFmt('cannot bind %s: %s',
      [NetAddressToString(Addr), ErrText]);
  end;
  S^.Tag := PtrInt(Fd);
  S^.HasLocal := True;
  { asked for, because port 0 lets the system choose }
  S^.LocalAddress := LocalSockAddr(Fd);
end;

procedure TransportListen(S: PNetSocket);
begin
  if fpListen(SocketHandle(S), NetSocketsListenBacklog) <> 0 then
    raise ENetSocketsError.Create('cannot listen: ' + ErrText);
end;

procedure TransportConnect(S: PNetSocket; const Addr: TNetAddress);
var
  Fd: cint;
  SA: TInetSockAddr;
  R, ErrVal, Len: cint;
begin
  { a name is resolved here, and that can wait }
  if not ToSockAddr(Addr, SA) then
    raise ENetSocketsError.CreateFmt('cannot resolve host ''%s''', [Addr.Host]);
  Fd := fpSocket(AF_INET, SOCK_STREAM, 0);
  if Fd < 0 then
    raise ENetSocketsError.Create('socket: ' + ErrText);
  SetNonBlocking(Fd);
  R := fpConnect(Fd, PSockAddr(@SA), SizeOf(SA));
  { a connection takes time, so an error is the usual answer here }
  if R <> 0 then
  begin
    { only this one means that it is still on its way }
    if SockErr <> ESysEINPROGRESS then
    begin
      CloseFd(Fd);
      raise ENetSocketsError.CreateFmt('connection refused: %s',
        [NetAddressToString(Addr)]);
    end;
    if not WaitWritable(Fd, NetSocketsConnectTimeoutMs) then
    begin
      CloseFd(Fd);
      raise ENetSocketsError.CreateFmt('connection timed out: %s',
        [NetAddressToString(Addr)]);
    end;
    { writable means only that it is decided; the result is in SO_ERROR }
    ErrVal := 0;
    Len := SizeOf(ErrVal);
    fpGetSockOpt(Fd, SOL_SOCKET, SO_ERROR, @ErrVal, @Len);
    if ErrVal <> 0 then
    begin
      CloseFd(Fd);
      raise ENetSocketsError.CreateFmt('connection refused: %s',
        [NetAddressToString(Addr)]);
    end;
  end;
  S^.Tag := PtrInt(Fd);
  S^.State := nssConnected;
  S^.RemoteAddress := Addr;
  S^.HasRemote := True;
  S^.LocalAddress := LocalSockAddr(Fd);
  S^.HasLocal := True;
  { no streams of this process are involved }
  S^.Inbound := nil;
  S^.Outbound := nil;
end;

procedure TransportAccept(S: PNetSocket; out Accepted: TNetSocket);
var
  Fd, NewFd: cint;
  SA: TInetSockAddr;
  Len: TSockLen;
begin
  Fd := SocketHandle(S);
  { looked at first, because NetAccept must not wait }
  if not WaitReadable(Fd) then
    raise ENetSocketsError.Create('cannot accept: no pending connection');
  Len := SizeOf(SA);
  FillChar(SA, SizeOf(SA), 0);
  NewFd := fpAccept(Fd, PSockAddr(@SA), @Len);
  if NewFd < 0 then
  begin
    { the client may have given up in the meantime }
    if SockErr = ESysEAGAIN then
      raise ENetSocketsError.Create('cannot accept: no pending connection');
    raise ENetSocketsError.Create('cannot accept: ' + ErrText);
  end;
  SetNonBlocking(NewFd);
  Accepted := NetSocketCreate;
  { the new socket uses the same transport }
  NetAttachTransport(Accepted, S^.Transport);
  Accepted.Tag := PtrInt(NewFd);
  Accepted.State := nssConnected;
  Accepted.LocalAddress := LocalSockAddr(NewFd);
  Accepted.HasLocal := True;
  Accepted.RemoteAddress := FromSockAddr(SA);
  Accepted.HasRemote := True;
end;

procedure TransportClose(S: PNetSocket);
var
  Fd: cint;
begin
  Fd := SocketHandle(S);
  if Fd >= 0 then
    CloseFd(Fd);
  S^.Tag := 0;
end;

{ sends all of Data, waiting if the buffer of the system is full }
function TransportSend(S: PNetSocket; const Data: TByteArray): Integer;
var
  Fd: cint;
  Sent: SizeInt;
  Offset: SizeInt;
begin
  if Length(Data) = 0 then
    Exit(0);
  Fd := SocketHandle(S);
  Offset := 0;
  while Offset < Length(Data) do
  begin
    Sent := fpSend(Fd, @Data[Offset], Length(Data) - Offset, 0);
    if Sent < 0 then
    begin
      { full: wait until there is room, but not for ever }
      if SockErr = ESysEAGAIN then
      begin
        if not WaitWritable(Fd, NetSocketsSendTimeoutMs) then
          raise ENetSocketsError.Create('send timed out');
        Continue;
      end;
      raise ENetSocketsError.Create('send failed: ' + ErrText);
    end;
    if Sent = 0 then
      raise ENetSocketsError.Create('send failed: connection closed');
    Inc(Offset, Sent);
  end;
  Result := Length(Data);
end;

{ what is there, up to N bytes; an empty answer means either nothing yet or
  the end }
function TransportRecv(S: PNetSocket; N: Integer;
  out Data: TByteArray): Integer;
var
  Fd: cint;
  R: SizeInt;
begin
  Data := nil;
  if N <= 0 then
    Exit(0);
  Fd := SocketHandle(S);
  if not WaitReadable(Fd) then
    Exit(0);
  SetLength(Data, N);
  R := fpRecv(Fd, @Data[0], N, 0);
  if R < 0 then
  begin
    SetLength(Data, 0);
    { the bytes may be gone since WaitReadable, for example if a checksum was
      wrong }
    if SockErr = ESysEAGAIN then
      Exit(0);
    raise ENetSocketsError.Create('recv failed: ' + ErrText);
  end;
  SetLength(Data, R);
  Result := R;
end;

{ up to 4096: the bytes are only looked at and stay in the system }
function TransportAvailable(S: PNetSocket): Integer;
var
  Fd: cint;
  Buf: array[0..4095] of Byte;
  R: SizeInt;
begin
  Fd := SocketHandle(S);
  if not WaitReadable(Fd) then
    Exit(0);
  R := fpRecv(Fd, @Buf[0], SizeOf(Buf), MSG_PEEK);
  if R < 0 then
    Exit(0);
  Result := R;
end;

function TransportPeek(S: PNetSocket; out B: Byte): Boolean;
var
  Fd: cint;
  R: SizeInt;
begin
  B := 0;
  Fd := SocketHandle(S);
  if not WaitReadable(Fd) then
    Exit(False);
  R := fpRecv(Fd, @B, 1, MSG_PEEK);
  Result := R = 1;
end;

{ ---- Public seam ---- }

{ pointers into this unit, valid for the whole run }
function NetSocketsTransport: PNetTransport;
begin
  Result := @SocketsTransport;
end;

function NetSocketsCreate: TNetSocket;
begin
  Result := NetSocketCreate;
  NetAttachTransport(Result, @SocketsTransport);
end;

{ the table that NetX calls }
initialization
  FillChar(SocketsTransport, SizeOf(SocketsTransport), 0);
  SocketsTransport.Name := 'sockets';
  SocketsTransport.Bind := @TransportBind;
  SocketsTransport.Listen := @TransportListen;
  SocketsTransport.Connect := @TransportConnect;
  SocketsTransport.Accept := @TransportAccept;
  SocketsTransport.Close := @TransportClose;
  SocketsTransport.Send := @TransportSend;
  SocketsTransport.Recv := @TransportRecv;
  SocketsTransport.Available := @TransportAvailable;
  SocketsTransport.Peek := @TransportPeek;

end.
