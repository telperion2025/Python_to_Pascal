{ The connection behind socket://, included by SerialPort.pas: a client for
  TCP with time limits. SocketX of this library does much more, but not on
  macOS. }

type
  { struct addrinfo; its order is not the same everywhere }
  {$PACKRECORDS C}
  PAddressInfo = ^TAddressInfo;
  TAddressInfo = record
    Flags, Family, Kind, Protocol: LongInt;
    {$IFDEF LINUX}
    AddressSize: LongWord;
    Address: Sockets.PSockAddr;
    Name: PChar;
    {$ELSE}
    AddressSize: {$IFDEF WINDOWS}PtrUInt{$ELSE}LongWord{$ENDIF};
    Name: PChar;
    Address: Sockets.PSockAddr;
    {$ENDIF}
    Next: PAddressInfo;
  end;
  {$PACKRECORDS DEFAULT}

{$IFDEF UNIX}
function c_getaddrinfo(Node, Service: PChar; Hints: PAddressInfo;
  out List: PAddressInfo): LongInt; cdecl; external 'c' name 'getaddrinfo';
procedure c_freeaddrinfo(List: PAddressInfo); cdecl;
  external 'c' name 'freeaddrinfo';
{$ELSE}
function c_getaddrinfo(Node, Service: PChar; Hints: PAddressInfo;
  out List: PAddressInfo): LongInt; stdcall;
  external 'ws2_32.dll' name 'getaddrinfo';
procedure c_freeaddrinfo(List: PAddressInfo); stdcall;
  external 'ws2_32.dll' name 'freeaddrinfo';
{$ENDIF}

const
  NO_SOCKET = TTcpSocket(-1);
  {$IFDEF LINUX}
  { a connection that is gone gives an error, and not a signal that would
    end the program; macOS has an option of the socket for it }
  SEND_FLAGS = $4000;
  {$ELSE}
  SEND_FLAGS = 0;
  {$ENDIF}

{ would the call have had to wait? }
function MustWait(Error: Integer): Boolean;
begin
  {$IFDEF UNIX}
  Result := (Error = ESysEAGAIN) or (Error = ESysEINPROGRESS) or
    (Error = ESysEINTR);
  {$ELSE}
  { WSAEWOULDBLOCK, WSAEINPROGRESS }
  Result := (Error = 10035) or (Error = 10036);
  {$ENDIF}
end;

function TcpErrorText(Error: Integer): string;
begin
  {$IFDEF UNIX}
  Result := PyErrors.PyStrError(Error);
  {$ELSE}
  Result := Trim(SysUtils.SysErrorMessage(Error));
  {$ENDIF}
end;

{ waits until the socket can be read or written. False when the time is
  over; negative Seconds wait for ever }
function TcpWait(Socket: TTcpSocket; ForWriting: Boolean;
  const Seconds: Double): Boolean;
var
  {$IFDEF UNIX}
  Poll: TPollFd;
  Millis: Int64;
  {$ELSE}
  Ready, Failed: WinSock2.TFDSet;
  Limit: WinSock2.TTimeVal;
  LimitPointer: WinSock2.PTimeVal;
  {$ENDIF}
begin
  {$IFDEF UNIX}
  Poll.fd := Socket;
  Poll.events := POLLIN;
  if ForWriting then
    Poll.events := POLLOUT;
  Poll.revents := 0;
  Millis := -1;
  if Seconds >= 0 then
    Millis := Round(Seconds * 1000);
  if Millis > MaxInt then
    Millis := MaxInt;
  Result := BaseUnix.fpPoll(@Poll, 1, Millis) > 0;
  {$ELSE}
  Ready.fd_count := 1;
  Ready.fd_array[0] := Socket;
  { a connection that fails is told of here }
  Failed := Ready;
  LimitPointer := nil;
  if Seconds >= 0 then
  begin
    Limit.tv_sec := Trunc(Seconds);
    Limit.tv_usec := Trunc(Frac(Seconds) * 1000000);
    LimitPointer := @Limit;
  end;
  if ForWriting then
    Result := WinSock2.select(0, nil, @Ready, @Failed, LimitPointer) > 0
  else
    Result := WinSock2.select(0, @Ready, nil, @Failed, LimitPointer) > 0;
  {$ENDIF}
end;

{ connects to the first address of the host that answers }
function TcpConnect(const Host: string; PortNumber: Integer;
  const Seconds: Double): TTcpSocket;
var
  Hints: TAddressInfo;
  List, Item: PAddressInfo;
  Error, Value: LongInt;
  Size: Sockets.TSockLen;
  {$IFDEF WINDOWS}
  On_: LongWord;
  {$ENDIF}
begin
  Result := NO_SOCKET;
  Hints := Default(TAddressInfo);
  Hints.Kind := SOCK_STREAM;
  List := nil;
  { the system looks the name up, so names such as raspberrypi.local are
    found too }
  if c_getaddrinfo(PChar(Host), PChar(IntToStr(PortNumber)), @Hints,
      List) <> 0 then
    raise ESerialError.Create('host not found: ' + Host);
  Error := 0;
  Item := List;
  while Item <> nil do
  begin
    Result := Sockets.fpSocket(Item^.Family, SOCK_STREAM, 0);
    if Result <> NO_SOCKET then
    begin
      { from now on no call waits; TcpWait does }
      {$IFDEF UNIX}
      BaseUnix.fpFcntl(Result, F_SETFD, 1);
      BaseUnix.fpFcntl(Result, F_SETFL, O_NONBLOCK);
      {$ELSE}
      On_ := 1;
      WinSock2.ioctlsocket(Result, LongInt(WinSock2.FIONBIO), @On_);
      {$ENDIF}
      Value := 1;
      {$IFDEF DARWIN}
      { SO_NOSIGPIPE }
      Sockets.fpSetSockOpt(Result, SOL_SOCKET, $1022, @Value,
        SizeOf(Value));
      {$ENDIF}
      { small messages should leave at once }
      Sockets.fpSetSockOpt(Result, IPPROTO_TCP, TCP_NODELAY, @Value,
        SizeOf(Value));
      Error := 0;
      if Sockets.fpConnect(Result, Item^.Address, Item^.AddressSize) <> 0
      then
      begin
        Error := Sockets.SocketError;
        if MustWait(Error) then
          if TcpWait(Result, True, Seconds) then
          begin
            Size := SizeOf(Error);
            Sockets.fpGetSockOpt(Result, SOL_SOCKET, SO_ERROR, @Error,
              @Size);
          end
          else
            Error := {$IFDEF UNIX}ESysETIMEDOUT{$ELSE}10060{$ENDIF};
      end;
      if Error = 0 then
        Break;
      Sockets.CloseSocket(Result);
      Result := NO_SOCKET;
    end
    else
      Error := Sockets.SocketError;
    Item := Item^.Next;
  end;
  c_freeaddrinfo(List);
  if Result = NO_SOCKET then
    raise ESerialError.CreateErrno(Error, TcpErrorText(Error));
end;
