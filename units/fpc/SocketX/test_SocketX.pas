{ test_SocketX - replays the CPython sessions of socket_goldens.inc over
  real sockets, then hand-written checks: IPv6, threads, large transfers,
  timeouts that expire, stream lifetime, the fallback socketpair.
  The sessions run in <temp>/socketx_<pid>, removed at the end. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

program test_SocketX;

uses
  {$IFDEF UNIX}
  cthreads, BaseUnix,
  {$ENDIF}
  SysUtils, Classes, Math, PyTypes, PyErrors, ExceptionGroups, PyIO,
  SocketX, TestKit;

{$I socket_goldens.inc}

const
  BoolStr: array[Boolean] of string = ('False', 'True');

function Esc(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] in ['a'..'z', 'A'..'Z', '0'..'9', '.', '_', '-', '+', ':', '/',
      '=', ',', '(', ')', '<', '>', '[', ']', '*'] then
      Result := Result + S[I]
    else
      Result := Result + '%' + IntToHex(Ord(S[I]), 2);
end;

function Unesc(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
    if S[I] = '%' then
    begin
      Result := Result + Chr(StrToInt('$' + Copy(S, I + 1, 2)));
      Inc(I, 3);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
end;

function PyExcName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
  begin
    Result := E.ClassName;
    if Copy(Result, 1, 7) = 'ECodecs' then
      Delete(Result, 1, 7);
  end;
end;

type
  { one session: its objects by name, and the names of its ports }
  TSession = class
  private
    FNames: TStringList;
    FPorts: TStringList;
    FMaskPorts: Boolean;
    A: TStringArray;            { the operation and its arguments }
    function Obj(const Name: string): TObject;
    function Sock(const Name: string): TPySocket;
    function Stream(const Name: string): TIOBase;
    function Bin(const Name: string): TBinaryIOBase;
    procedure Keep(const Name: string; O: TObject);
    function PortName(const Port: string): string;
    function Mask(const S: string): string;
    function AddrArg(const T: string): TSockAddress;
    function Num(I: Integer): Integer;
    function Bytes(I: Integer): TByteArray;
    function Run: string;
    function SocketOp(S: TPySocket): string;
    function StreamOp(F: TIOBase): string;
    function FunctionOp: string;
    function ShowAddr(const Addr: TSockAddress): string;
    function ShowList(const L: TAddrInfoArray): string;
    {$IFDEF LINUX}
    function MessageOp(S: TPySocket): string;
    {$ENDIF}
  public
    constructor Create(MaskPorts: Boolean);
    destructor Destroy; override;
    function RunLine(const Line: string): string;
  end;

constructor TSession.Create(MaskPorts: Boolean);
begin
  inherited Create;
  FNames := TStringList.Create;
  FPorts := TStringList.Create;
  FMaskPorts := MaskPorts;
end;

destructor TSession.Destroy;
var
  I: Integer;
  R: TSearchRec;
  O: TObject;
begin
  { streams before the sockets they read }
  for I := FNames.Count - 1 downto 0 do
  begin
    O := FNames.Objects[I];
    if O is TIOBase then
    begin
      FNames.Objects[I] := nil;
      try
        O.Free;
      except
        on E: Exception do ;
      end;
    end;
  end;
  for I := FNames.Count - 1 downto 0 do
    if FNames.Objects[I] is TPySocket then
      FNames.Objects[I].Free;
  FNames.Free;
  FPorts.Free;
  if FMaskPorts then
  begin
    if FindFirst('*', faAnyFile, R) = 0 then
      repeat
        if (R.Attr and faDirectory) = 0 then
          SysUtils.DeleteFile(R.Name);
      until FindNext(R) <> 0;
    SysUtils.FindClose(R);
  end;
  inherited Destroy;
end;

function TSession.Obj(const Name: string): TObject;
var
  I: Integer;
begin
  I := FNames.IndexOf(Name);
  if I < 0 then
    raise Exception.Create('no object ' + Name);
  Result := FNames.Objects[I];
end;

function TSession.Sock(const Name: string): TPySocket;
begin
  Result := Obj(Name) as TPySocket;
end;

function TSession.Stream(const Name: string): TIOBase;
begin
  Result := Obj(Name) as TIOBase;
end;

function TSession.Bin(const Name: string): TBinaryIOBase;
begin
  Result := Obj(Name) as TBinaryIOBase;
end;

procedure TSession.Keep(const Name: string; O: TObject);
begin
  FNames.AddObject(Name, O);
end;

function TSession.PortName(const Port: string): string;
var
  I: Integer;
begin
  if not FMaskPorts or (StrToInt(Port) < 1024) then
    Exit(Port);
  I := FPorts.IndexOf(Port);
  if I < 0 then
    I := FPorts.Add(Port);
  Result := 'P' + IntToStr(I + 1);
end;

{ ('1.2.3.4', 4567) with the port named; fd=5 and name=5 as fd=#, name=# }
function TSession.Mask(const S: string): string;
var
  I, J: Integer;

  function Digits(From: Integer): Integer;
  begin
    Result := From;
    while (Result <= Length(S)) and (S[Result] in ['0'..'9']) do
      Inc(Result);
  end;

begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if Copy(S, I, 2) = '(''' then
    begin
      J := I + 2;
      while (J <= Length(S)) and (S[J] in ['0'..'9', '.']) do
        Inc(J);
      if (J > I + 2) and (Copy(S, J, 3) = ''', ') and
        (Digits(J + 3) > J + 3) then
      begin
        Result := Result + Copy(S, I, J + 3 - I);
        I := Digits(J + 3);
        Result := Result + PortName(Copy(S, J + 3, I - J - 3));
        Continue;
      end;
    end;
    J := 0;
    if FMaskPorts then
      if Copy(S, I, 3) = 'fd=' then
        J := 3
      else if Copy(S, I, 5) = 'name=' then
        J := 5;
    if (J > 0) and (Digits(I + J) > I + J) then
    begin
      Result := Result + Copy(S, I, J) + '#';
      I := Digits(I + J);
      Continue;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

function TSession.AddrArg(const T: string): TSockAddress;
var
  P: TStringArray;
  Port: Integer;
begin
  P := T.Split([':']);
  if P[0] = 'N' then
    Exit(NoAddr);
  if P[0] = 'U' then
    Exit(UnixAddr(Unesc(P[1])));
  if P[2][1] = '$' then
    Port := Sock(Copy(P[2], 2, MaxInt)).GetSockName.Port
  else
    Port := StrToInt(P[2]);
  if P[0] = 'I' then
    Result := InetAddr(Unesc(P[1]), Port)
  else
    Result := Inet6Addr(Unesc(P[1]), Port, StrToInt(P[3]), StrToInt(P[4]));
end;

function TSession.Num(I: Integer): Integer;
begin
  Result := StrToInt(A[I]);
end;

function TSession.Bytes(I: Integer): TByteArray;
begin
  Result := BytesOf(Unesc(A[I]));
end;

function ShowBytes(const B: TByteArray): string;
begin
  Result := 'b:' + Esc(BytesToRaw(B));
end;

function TSession.ShowAddr(const Addr: TSockAddress): string;
begin
  Result := 'a:' + Esc(Mask(AddrRepr(Addr)));
end;

{ repr(float) of the timeouts used here }
function ShowTimeout(const T: Double): string;
begin
  if T = TimeoutNone then
    Exit('None');
  if T <> 0 then
    if T < 1e-4 then
      Exit('f' + IntToStr(Round(T * 1e9)) + 'e-09');
  Result := FloatToStrF(T, ffGeneral, 15, 0);
  if StrToFloat(Result) <> T then
    Result := FloatToStrF(T, ffGeneral, 17, 0);
  if Pos('.', Result) = 0 then
    Result := Result + '.0';
  Result := 'f' + Result;
end;

function TimeoutArg(const S: string): Double;
begin
  if S = 'None' then
    Result := TimeoutNone
  else
    Result := StrToFloat(S);
end;

function MakeBuffer(N: Integer): TByteArray;
begin
  Result := nil;
  SetLength(Result, N);
  if N > 0 then
    FillChar(Result[0], N, Ord('.'));
end;

function TSession.RunLine(const Line: string): string;
begin
  A := Line.Split([' ']);
  try
    Result := Run;
  except
    on E: Exception do
      Result := '!' + PyExcName(E) + ':' + Esc(Mask(E.Message));
  end;
end;

function TSession.Run: string;
var
  S, T: TPySocket;
  F: TIOBase;
  Backlog: Integer;
  O: TObject;
begin
  Result := 'None';
  if not FMaskPorts then
    Exit(FunctionOp);
  case A[0] of
    'new': Keep(A[1], TPySocket.Create(Num(2), Num(3), Num(4)));
    'pair':
      begin
        SocketPair(S, T, Num(3), Num(4));
        Keep(A[1], S);
        Keep(A[2], T);
      end;
    'file':
      begin
        F := OpenBinary(A[1], 'wb+');
        Keep(A[1], F);
        TBinaryIOBase(F).Write(Bytes(2));
        F.Flush;
        F.Seek(0);
      end;
    'bio': Keep(A[1], TBytesIO.Create(Bytes(2)));
    'conn': Keep(A[1], CreateConnectionFrom(AddrArg(A[2]).Host,
      AddrArg(A[2]).Port, AddrArg(A[4]), TimeoutArg(A[3])));
    'serve':
      begin
        Backlog := BacklogDefault;
        if A[4] <> 'None' then
          Backlog := Num(4);
        Keep(A[1], CreateServer(AddrArg(A[2]), Num(3), Backlog,
          A[5] = '1'));
      end;
  else
    O := Obj(A[1]);
    if O is TPySocket then
      Result := SocketOp(TPySocket(O))
    else
      Result := StreamOp(TIOBase(O));
  end;
end;

function TSession.SocketOp(S: TPySocket): string;
var
  N: TPySocket;
  Addr: TSockAddress;
  B: TByteArray;
  Count: SizeInt;
  Fd: Integer;
  Enc, Nl: string;
  Limit: Int64;
begin
  Result := 'None';
  case A[0] of
    'accept':
      begin
        N := S.Accept(Addr);
        Keep(A[2], N);
        Result := '{' + ShowAddr(Addr) + ';' + ShowTimeout(N.GetTimeout) +
          '}';
      end;
    'dup':
      begin
        N := S.Dup;
        Keep(A[2], N);
        Result := ShowTimeout(N.GetTimeout);
      end;
    'refd':
      begin
        N := TPySocket.CreateFd(S.Detach);
        Keep(A[2], N);
        Result := '{' + IntToStr(N.Family) + ';' + IntToStr(N.Kind) + ';' +
          IntToStr(N.Proto) + '}';
      end;
    'bind': S.Bind(AddrArg(A[2]));
    'connect': S.Connect(AddrArg(A[2]));
    'connect_ex': Result := IntToStr(S.ConnectEx(AddrArg(A[2])));
    'listen':
      if Length(A) > 2 then
        S.Listen(Num(2))
      else
        S.Listen;
    'close': S.Close;
    'detach':
      begin
        Fd := S.Detach;
        if Fd >= 0 then
          CloseSocketFd(Fd);
        Result := BoolStr[Fd >= 0];
      end;
    'shutdown': S.Shutdown(Num(2));
    'send': Result := IntToStr(S.Send(Bytes(2), Num(3)));
    'sendall': S.SendAll(Bytes(2), Num(3));
    'sendto': Result := IntToStr(S.SendTo(Bytes(2), AddrArg(A[4]), Num(3)));
    'recv': Result := ShowBytes(S.Recv(Num(2), Num(3)));
    'recv_into':
      begin
        B := MakeBuffer(Num(2));
        Count := S.RecvInto(B, Num(3), Num(4));
        Result := '{' + IntToStr(Count) + ';' + ShowBytes(B) + '}';
      end;
    'recvfrom':
      begin
        B := S.RecvFrom(Num(2), Addr, Num(3));
        Result := '{' + ShowBytes(B) + ';' + ShowAddr(Addr) + '}';
      end;
    'recvfrom_into':
      begin
        B := MakeBuffer(Num(2));
        Count := S.RecvFromInto(B, Addr, Num(3), Num(4));
        Result := '{' + IntToStr(Count) + ';' + ShowBytes(B) + ';' +
          ShowAddr(Addr) + '}';
      end;
    'timeout': S.SetTimeout(TimeoutArg(A[2]));
    'gettimeout': Result := ShowTimeout(S.GetTimeout);
    'blocking': S.SetBlocking(A[2] = '1');
    'getblocking': Result := BoolStr[S.GetBlocking];
    'name': Result := ShowAddr(S.GetSockName);
    'peer': Result := ShowAddr(S.GetPeerName);
    'getopt': Result := IntToStr(S.GetSockOpt(Num(2), Num(3)));
    'getoptb': Result := ShowBytes(S.GetSockOptBytes(Num(2), Num(3),
      Num(4)));
    'setopt': S.SetSockOpt(Num(2), Num(3), Num(4));
    'setoptb': S.SetSockOpt(Num(2), Num(3), Bytes(4));
    'setoptn': S.SetSockOptNone(Num(2), Num(3), Num(4));
    'inherit': Result := BoolStr[S.GetInheritable];
    'setinherit': S.SetInheritable(A[2] = '1');
    'fileno': Result := BoolStr[S.Fileno >= 0];
    'repr': Result := 's:' + Esc(Mask(S.Repr));
    'makefile':
      begin
        Fd := -1;
        if A[4] <> 'None' then
          Fd := Num(4);
        Enc := A[5];
        if Enc = '-' then
          Enc := '';
        Nl := NewlineNone;
        if A[6] <> 'N' then
          Nl := Unesc(Copy(A[6], 2, MaxInt));
        Keep(A[2], S.MakeFile(Unesc(A[3]), Fd, Enc, '', Nl));
      end;
    'sendfile':
      begin
        Limit := CountNone;
        if A[4] <> 'None' then
          Limit := Num(4);
        Limit := S.SendFile(Stream(A[2]), Num(3), Limit);
        Result := '{' + IntToStr(Limit) + ';' + IntToStr(Stream(A[2]).Tell) +
          '}';
      end;
  else
    {$IFDEF LINUX}
    Result := MessageOp(S);
    {$ELSE}
    raise Exception.Create('unknown operation ' + A[0]);
    {$ENDIF}
  end;
end;

{$IFDEF LINUX}
function TSession.MessageOp(S: TPySocket): string;
var
  P: TStringArray;
  Bufs, Out_: TBytesList;
  Vec: array of TSockBuffer;
  Anc: TControlMessages;
  Flags, I: Integer;
  Addr: TSockAddress;
  B: TByteArray;
  Count: SizeInt;
  Fds: TFdArray;
  F: TBinaryIOBase;
begin
  Result := 'None';
  Bufs := nil;
  Out_ := nil;
  Vec := nil;
  Fds := nil;
  P := nil;
  case A[0] of
    'sendmsg':
      begin
        P := A[2].Split([',']);
        SetLength(Bufs, Length(P));
        for I := 0 to High(P) do
          Bufs[I] := BytesOf(Unesc(P[I]));
        Result := IntToStr(S.SendMsg(Bufs, [], Num(3), AddrArg(A[4])));
      end;
    'recvmsg':
      begin
        B := S.RecvMsg(Num(2), Num(3), Num(4), Anc, Flags, Addr);
        CheckInt(0, Length(Anc), 'no ancillary data');
        Result := '{' + ShowBytes(B) + ';{};' +
          IntToStr(Flags and not MSG_CMSG_CLOEXEC) + ';' + ShowAddr(Addr) +
          '}';
      end;
    'recvmsg_into':
      begin
        P := A[2].Split([',']);
        SetLength(Out_, Length(P));
        SetLength(Vec, Length(P));
        for I := 0 to High(P) do
        begin
          Out_[I] := MakeBuffer(StrToInt(P[I]));
          Vec[I].Data := PByte(Out_[I]);
          Vec[I].Count := Length(Out_[I]);
        end;
        Count := S.RecvMsgInto(Vec, 0, Num(3), Anc, Flags, Addr);
        Result := '{' + IntToStr(Count) + ';{';
        for I := 0 to High(Out_) do
        begin
          if I > 0 then
            Result := Result + ';';
          Result := Result + ShowBytes(Out_[I]);
        end;
        Result := Result + '};' + IntToStr(Flags) + ';' + ShowAddr(Addr) +
          '}';
      end;
    'send_fds':
      begin
        P := A[3].Split([',']);
        SetLength(Fds, Length(P));
        for I := 0 to High(P) do
          Fds[I] := Stream(P[I]).Fileno;
        SetLength(Bufs, 1);
        Bufs[0] := Bytes(2);
        Result := IntToStr(SendFds(S, Bufs, Fds));
      end;
    'recv_fds':
      begin
        B := RecvFds(S, Num(2), Num(3), Fds, Flags, Addr);
        Result := '{' + ShowBytes(B) + ';{';
        for I := 0 to High(Fds) do
        begin
          F := IoOpenFd(Fds[I], 'rb') as TBinaryIOBase;
          F.Seek(0);
          if I > 0 then
            Result := Result + ';';
          Result := Result + ShowBytes(F.Read(100));
          F.Free;
        end;
        Result := Result + '};' + IntToStr(Flags and not MSG_CMSG_CLOEXEC) +
          ';' + ShowAddr(Addr) + '}';
      end;
  else
    raise Exception.Create('unknown operation ' + A[0]);
  end;
end;
{$ENDIF}

function TSession.StreamOp(F: TIOBase): string;
var
  B: TByteArray;
  N: SizeInt;
  Txt: TTextIOBase;

  function OptBytes(Got: Boolean): string;
  begin
    if Got then
      Result := ShowBytes(B)
    else
      Result := 'None';
  end;

begin
  Result := 'None';
  Txt := nil;
  if F is TTextIOBase then
    Txt := TTextIOBase(F);
  case A[0] of
    'fread':
      if Txt <> nil then
        Result := 's:' + Esc(Mask(Txt.Read(Num(2))))
      else
        Result := OptBytes(Bin(A[1]).TryRead(Num(2), B));
    'fread1': Result := OptBytes(Bin(A[1]).TryRead1(Num(2), B));
    'freadline':
      if Txt <> nil then
        Result := 's:' + Esc(Mask(Txt.ReadLine(Num(2))))
      else
        Result := ShowBytes(Bin(A[1]).ReadLine(Num(2)));
    'freadinto':
      begin
        B := MakeBuffer(Num(2));
        N := Bin(A[1]).ReadInto(PByte(B), Length(B));
        if N = IONone then
          Result := '{None;' + ShowBytes(B) + '}'
        else
          Result := '{' + IntToStr(N) + ';' + ShowBytes(B) + '}';
      end;
    'fwrite':
      begin
        N := Bin(A[1]).Write(Bytes(2));
        if N <> IONone then
          Result := IntToStr(N);
      end;
    'fwritet': Result := IntToStr(Txt.Write(Unesc(A[2])));
    'fflush': F.Flush;
    'fclose': F.Close;
    'fmode': Result := 's:' + Esc(F.Mode);
    'fname': Result := BoolStr[F.Name <> '-1'];
    'fflags': Result := '{' + BoolStr[F.Closed] + ';' +
      BoolStr[F.Readable] + ';' + BoolStr[F.Writable] + ';' +
      BoolStr[F.Seekable] + '}';
    'ffileno': Result := BoolStr[F.Fileno >= 0];
    'frepr': Result := 's:' + Esc(Mask(F.Repr));
  else
    raise Exception.Create('unknown operation ' + A[0]);
  end;
end;

{ The resolver orders the families by the routes the machine has (RFC 6724),
  so a host with IPv6 may put ::1 first. The goldens come from one without:
  IPv4 first. Each family keeps its own order. }
function TSession.ShowList(const L: TAddrInfoArray): string;
var
  I: Integer;
  V6: Boolean;
begin
  Result := '';
  for V6 := False to True do
    for I := 0 to High(L) do
      if (L[I].Family = AF_INET6) = V6 then
      begin
        if Result <> '' then
          Result := Result + ';';
        Result := Result + '{' + IntToStr(L[I].Family) + ';' +
          IntToStr(L[I].Kind) + ';' + IntToStr(L[I].Proto) + ';s:' +
          Esc(L[I].CanonName) + ';' + ShowAddr(L[I].Addr) + '}';
      end;
  Result := '{' + Result + '}';
end;

function TSession.FunctionOp: string;
var
  X: Int64;
  Fam: Integer;
  Addr: TSockAddress;
  H, S: string;
begin
  Result := '';
  X := 0;
  if (Length(A) > 1) then
    TryStrToInt64(A[1], X);
  Fam := 0;
  if (A[0] = 'ntop') or (A[0] = 'pton') then
    Fam := X;
  if Fam = 6 then
    Fam := AF_INET6;
  case A[0] of
    'htons': Result := IntToStr(Htons(X));
    'ntohs': Result := IntToStr(Ntohs(X));
    'htonl', 'ntoh32': Result := IntToStr(Htonl(X));
    'ntohl': Result := IntToStr(Ntohl(X));
    'ntop': Result := 's:' + Esc(InetNtop(Fam, Bytes(2)));
    'ntoa': Result := 's:' + Esc(InetNtoa(Bytes(1)));
    'aton': Result := ShowBytes(InetAton(Unesc(A[1])));
    'pton': Result := ShowBytes(InetPton(Fam, Unesc(A[2])));
    'byname': Result := 's:' + Esc(GetHostByName(Unesc(A[1])));
    'gai':
      if A[1] = '-' then
        Result := ShowList(GetAddrInfoAny(Unesc(A[2]), Num(3), Num(4),
          Num(5), Num(6)))
      else
      begin
        H := A[1];
        if H[1] = '=' then
          Delete(H, 1, 1);
        Result := ShowList(GetAddrInfo(Unesc(H), string(Unesc(A[2])),
          Num(3), Num(4), Num(5), Num(6)));
      end;
    'gni':
      begin
        if A[1] = 'I' then
        begin
          Addr := InetAddr(Unesc(A[2]), Num(3));
          GetNameInfo(Addr, Num(4), H, S);
        end
        else
        begin
          Addr := Inet6Addr(Unesc(A[2]), Num(3), Num(4), Num(5));
          GetNameInfo(Addr, Num(6), H, S);
        end;
        Result := '{s:' + Esc(H) + ';s:' + Esc(S) + '}';
      end;
    'serv': Result := IntToStr(GetServByName(A[1], A[2]));
    'port': Result := 's:' + Esc(GetServByPort(Num(1), A[2]));
    'proto': Result := IntToStr(GetProtoByName(A[1]));
    {$IFDEF LINUX}
    'cmsglen': Result := IntToStr(CmsgLen(X));
    'cmsgspace': Result := IntToStr(CmsgSpace(X));
    {$ENDIF}
    'ifidx': Result := IntToStr(IfNameToIndex(A[1]));
    'ifname': Result := 's:' + Esc(IfIndexToName(X));
  else
    raise Exception.Create('unknown function ' + A[0]);
  end;
end;

procedure TestGoldens;
var
  I, P: Integer;
  Line, Got, Want, Header: string;
  S: TSession;
  Skip, PosixOnly: Boolean;
begin
  S := nil;
  Skip := False;
  Header := '';
  for I := 0 to High(SOCKET_GOLDENS) do
  begin
    P := Pos('|', SOCKET_GOLDENS[I]);
    Line := Copy(SOCKET_GOLDENS[I], 1, P - 1);
    Want := Copy(SOCKET_GOLDENS[I], P + 1, MaxInt);
    if Line[1] = '!' then
    begin
      FreeAndNil(S);
      Header := Line + ' at ' + IntToStr(I + 4);
      PosixOnly := Line[2] in ['P', 'G'];
      Skip := {$IFDEF WINDOWS} PosixOnly {$ELSE} PosixOnly and False
        {$ENDIF};
      S := TSession.Create(Line[2] in ['P', 'W']);
      Continue;
    end;
    if Skip then
      Continue;
    Got := S.RunLine(Line);
    if Got = Want then
      Check(True, Line)
    else
    begin
      CheckStr(Want, Got, 'line ' + IntToStr(I + 5) + ' ' + Line + ' of ' +
        Header);
      { the rest of a session means nothing now }
      Skip := S.FMaskPorts;
    end;
  end;
  S.Free;
end;

{ ---- hand-written checks ---- }

type
  TProc = procedure;

function ErrorOf(P: TProc): string;
begin
  Result := 'no error';
  try
    P;
  except
    on E: Exception do
      Result := PyExcName(E) + ': ' + E.Message;
  end;
end;

type
  { reads a socket to its end }
  TReader = class(TThread)
  public
    Sock: TPySocket;
    Total: Int64;
    Sum: LongWord;
    Failure: string;
    procedure Execute; override;
  end;

  { accepts one connection and sends back what it reads, line by line }
  TEcho = class(TThread)
  public
    Listener: TPySocket;
    Failure: string;
    procedure Execute; override;
  end;

  {$IFDEF UNIX}
  TCloser = class(TThread)
  public
    Sock: TPySocket;
    procedure Execute; override;
  end;
  {$ENDIF}

procedure TReader.Execute;
var
  B: TByteArray;
  I: Integer;
begin
  try
    repeat
      B := Sock.Recv(65536);
      Inc(Total, Length(B));
      for I := 0 to High(B) do
        Sum := (Sum * 31 + B[I]) and $FFFFFFF;
    until Length(B) = 0;
  except
    on E: Exception do
      Failure := PyExcName(E) + ': ' + E.Message;
  end;
end;

procedure TEcho.Execute;
var
  C: TPySocket;
  F: TBinaryIOBase;
  Line: TByteArray;
begin
  try
    C := Listener.Accept;
    F := C.MakeBinary('rwb');
    C.Release;                 { the stream keeps the connection }
    while F.NextLine(Line) do
    begin
      F.Write(Line);
      F.Flush;
    end;
    F.Free;
  except
    on E: Exception do
      Failure := PyExcName(E) + ': ' + E.Message;
  end;
end;

{$IFDEF UNIX}
procedure TCloser.Execute;
begin
  Sleep(50);
  Sock.Shutdown(SHUT_RDWR);
end;
{$ENDIF}

{ SendAll of more than any socket buffer holds }
procedure TestBig(WithTimeout, UseFile: Boolean);
var
  A, B: TPySocket;
  R: TReader;
  Data: TByteArray;
  I: Integer;
  Sum: LongWord;
  F: TBytesIO;
begin
  SocketPair(A, B);
  Data := nil;
  SetLength(Data, 3000000);
  Sum := 0;
  for I := 0 to High(Data) do
  begin
    Data[I] := Byte(I * 7 + I div 251);
    Sum := (Sum * 31 + Data[I]) and $FFFFFFF;
  end;
  R := TReader.Create(True);
  R.Sock := B;
  R.Start;
  if WithTimeout then
    A.SetTimeout(20);
  if UseFile then
  begin
    F := TBytesIO.Create(Data);
    CheckInt64(Length(Data), A.SendFile(F), 'sendfile sends it all');
    CheckInt64(Length(Data), F.Tell, 'sendfile leaves the position');
    F.Free;
  end
  else
    A.SendAll(Data);
  A.Shutdown(SHUT_WR);
  R.WaitFor;
  CheckStr('', R.Failure, 'reader');
  CheckInt64(Length(Data), R.Total, 'all bytes arrived');
  CheckBool(True, R.Sum = Sum, 'the same bytes');
  R.Free;
  A.Free;
  B.Free;
end;

{ sendfile() from a real file, larger than the socket's buffer }
procedure TestSendRealFile(const Dir: string);
var
  A, B: TPySocket;
  R: TReader;
  F: TBinaryIOBase;
  Data: TByteArray;
  I: Integer;
begin
  Data := nil;
  SetLength(Data, 1500000);
  for I := 0 to High(Data) do
    Data[I] := Byte(I);
  F := OpenBinary(Dir + 'big', 'wb');
  F.Write(Data);
  F.Free;
  F := OpenBinary(Dir + 'big');
  SocketPair(A, B);
  A.SetTimeout(20);
  R := TReader.Create(True);
  R.Sock := B;
  R.Start;
  CheckInt64(1000000, A.SendFile(F, 1000, 1000000), 'sendfile count');
  CheckInt64(1001000, F.Tell, 'position after sendfile');
  A.Close;
  R.WaitFor;
  CheckInt64(1000000, R.Total, 'sendfile bytes');
  F.Free;
  R.Free;
  A.Free;
  B.Free;
  SysUtils.DeleteFile(Dir + 'big');
end;

procedure TestEcho;
var
  L, C: TPySocket;
  E: TEcho;
  F: TTextIOWrapper;
  I, Port: Integer;
  Ok: Boolean;
begin
  L := CreateServer(InetAddr('127.0.0.1', 0));
  E := TEcho.Create(True);
  E.Listener := L;
  E.Start;
  C := CreateConnection('127.0.0.1', L.GetSockName.Port, 20);
  CheckInt({$IFDEF WINDOWS} 0 {$ELSE} 6 {$ENDIF}, C.Proto,
    'create_connection uses the protocol getaddrinfo gave');
  F := C.MakeText('rw', 'utf-8', '', #10);
  Ok := True;
  for I := 1 to 200 do
  begin
    F.Write('line ' + IntToStr(I) + ' '#$C3#$A9#10);
    F.Flush;
    Ok := Ok and (F.ReadLine = 'line ' + IntToStr(I) + ' '#$C3#$A9#10);
  end;
  CheckBool(True, Ok, 'the echoed lines');
  Port := C.GetSockName.Port;
  C.Release;
  CheckBool(True, Port > 0, 'released, but the stream keeps it');
  F.Write('again'#10);
  F.Flush;
  CheckStr('again'#10, F.ReadLine, 'and can go on');
  F.Free;                      { and closes it: the echo thread ends }
  E.WaitFor;
  CheckStr('', E.Failure, 'echo thread');
  E.Free;
  L.Free;
end;

procedure TestTimeouts;
var
  A, B: TPySocket;
  T: QWord;
  S: string;
  Data: TByteArray;
  F: TBinaryIOBase;
  I: Integer;
  {$IFDEF UNIX}
  C: TCloser;
  {$ENDIF}
begin
  SocketPair(A, B);
  A.SetTimeout(0.2);
  T := GetTickCount64;
  S := '';
  try
    A.Recv(1);
  except
    on E: EPyTimeoutError do
      S := E.Message;
  end;
  T := GetTickCount64 - T;
  CheckStr('timed out', S, 'recv times out');
  CheckBool(True, (T >= 150) and (T < 5000), 'after about 0.2 s, not ' +
    IntToStr(T));
  { sendall: the deadline is for the whole call }
  Data := nil;
  SetLength(Data, 30000000);
  S := '';
  try
    { Winsock may take a whole call's data while its buffer is empty }
    for I := 1 to 5 do
      A.SendAll(Data);
  except
    on E: EPyTimeoutError do
      S := E.Message;
  end;
  CheckStr('timed out', S, 'sendall times out');
  F := A.MakeBinary;
  S := '';
  try
    F.Read(1);
  except
    on E: EPyTimeoutError do
      S := E.Message;
  end;
  CheckStr('timed out', S, 'a stream read times out');
  S := '';
  try
    F.Read(1);
  except
    on E: EPyOSError do
      S := E.PyName + ': ' + E.Message;
  end;
  CheckStr('OSError: cannot read from timed out object', S,
    'and the stream stays unusable');
  F.Free;
  A.Free;
  B.Free;
  {$IFDEF UNIX}
  { shutdown() from another thread ends a blocking recv() }
  SocketPair(A, B);
  C := TCloser.Create(True);
  C.Sock := A;
  C.Start;
  CheckInt(0, Length(A.Recv(10)), 'shutdown wakes recv');
  C.WaitFor;
  C.Free;
  A.Free;
  B.Free;
  {$ENDIF}
  { the default timeout reaches new sockets }
  CheckBool(True, GetDefaultTimeout = TimeoutNone, 'no default timeout');
  SetDefaultTimeout(2.5);
  A := TPySocket.Create;
  CheckBool(True, A.GetTimeout = 2.5, 'default timeout');
  A.Free;
  SetDefaultTimeout(TimeoutNone);
  A := TPySocket.Create;
  CheckBool(True, A.GetTimeout = TimeoutNone, 'default timeout cleared');
  A.Free;
end;

procedure TestLifetime;
var
  A, B: TPySocket;
  F, G: TBinaryIOBase;
  S: string;
begin
  SocketPair(A, B);
  F := A.MakeBinary;
  A.Close;
  CheckBool(True, A.Closed, 'closed');
  CheckBool(True, A.Fileno >= 0, 'but open while a stream is');
  B.SendAllStr('data');
  CheckStr('data', BytesToRaw(F.Read(4)), 'read after close()');
  F.Close;
  CheckInt(-1, A.Fileno, 'the last stream closed it');
  F.Free;
  A.Free;
  B.Free;
  { freeing the socket under a stream }
  SocketPair(A, B);
  F := A.MakeBinary('rb');
  G := A.MakeBinary('wb', 0);
  A.Free;
  S := '';
  try
    F.Read(1);
  except
    on E: EPyValueError do
      S := E.Message;
  end;
  CheckStr('I/O operation on closed socket.', S, 'read on a freed socket');
  F.Free;
  G.Free;
  CheckInt(0, Length(B.Recv(1)), 'its peer sees the end');
  B.Free;
  { Release without streams frees at once }
  SocketPair(A, B);
  A.Release;
  CheckInt(0, Length(B.Recv(1)), 'released');
  B.Free;
end;

procedure TestIPv6;
var
  L, C, S, U: TPySocket;
  Addr: TSockAddress;
  R: string;
begin
  try
    L := CreateServer(Inet6Addr('::1', 0), AF_INET6);
  except
    on E: EPyOSError do
    begin
      WriteLn('no IPv6 loopback here: ', E.Message);
      Exit;
    end;
  end;
  Addr := L.GetSockName;
  CheckStr('::1', Addr.Host, 'IPv6 host');
  CheckBool(True, Addr.Shape = asInet6, 'IPv6 shape');
  CheckInt(1, L.GetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY), 'V6ONLY is set');
  L.SetTimeout(10);
  C := TPySocket.Create(AF_INET6);
  C.SetTimeout(10);
  { an IPv6 socket takes (host, port) too }
  C.Connect(InetAddr('::1', Addr.Port));
  S := L.Accept(Addr);
  CheckStr(AddrRepr(C.GetSockName), AddrRepr(Addr), 'accept''s address');
  CheckStr(AddrRepr(Inet6Addr('::1', Addr.Port, 0, 0)), AddrRepr(Addr),
    'its repr');
  C.SendAllStr('six');
  CheckStr('six', S.RecvStr(3, MSG_WAITALL), 'IPv6 data');
  R := C.Repr;
  CheckBool(True, Pos(', laddr=(''::1'', ', R) > 0, 'repr ' + R);
  S.Free;
  C.Free;
  R := '';
  C := TPySocket.Create(AF_INET6);
  try
    C.Connect(Inet6Addr('::1', 80, $100000));
  except
    on E: EPyOverflowError do
      R := E.Message;
  end;
  CheckStr('connect(): flowinfo must be 0-1048575.', R, 'flowinfo');
  R := '';
  try
    C.Connect(UnixAddr('x'));
  except
    on E: EPyTypeError do
      R := E.Message;
  end;
  CheckStr('connect(): AF_INET6 address must be tuple, not str', R,
    'IPv6 address type');
  C.Free;
  L.Free;
  C := CreateServer(Inet6Addr('::1', 0), AF_INET6);
  S := CreateConnection('::1', C.GetSockName.Port, 10);
  CheckInt(AF_INET6, S.Family, 'create_connection picks IPv6');
  S.Free;
  C.Free;
  U := TPySocket.Create(AF_INET6, SOCK_DGRAM);
  U.SetTimeout(10);
  U.Bind(Inet6Addr('::1', 0));
  Addr := U.GetSockName;
  U.SendToStr('dgram', Addr);
  CheckStr('dgram', U.RecvFromStr(100, Addr), 'IPv6 datagram');
  CheckStr('::1', Addr.Host, 'from ::1');
  U.Free;
  if HasDualstackIPv6 then
  begin
    L := CreateServer(Inet6Addr('', 0), AF_INET6, BacklogDefault, False,
      True);
    L.SetTimeout(10);
    C := CreateConnection('127.0.0.1', L.GetSockName.Port, 10);
    S := L.Accept(Addr);
    CheckStr('::ffff:127.0.0.1', Addr.Host, 'dual-stack server');
    S.Free;
    C.Free;
    L.Free;
  end;
  FallbackSocketPair(C, S, AF_INET6);
  C.SendAllStr('x');
  CheckStr('x', S.RecvStr(1), 'IPv6 fallback socketpair');
  C.Free;
  S.Free;
end;

procedure BadFallbackFamily;
var
  A, B: TPySocket;
begin
  FallbackSocketPair(A, B, 77);
end;

procedure BadFallbackKind;
var
  A, B: TPySocket;
begin
  FallbackSocketPair(A, B, AF_INET, SOCK_DGRAM);
end;

procedure BadFallbackProto;
var
  A, B: TPySocket;
begin
  FallbackSocketPair(A, B, AF_INET, SOCK_STREAM, 1);
end;

procedure NegativeFd;
begin
  TPySocket.CreateFd(-1).Free;
end;

procedure NullHost;
begin
  GetAddrInfo('a'#0'b', 80);
end;

procedure NanTimeout;
var
  S: TPySocket;
begin
  S := TPySocket.Create;
  try
    
    S.SetTimeout(NaN);

  finally
    S.Free;
  end;
end;

procedure RefusedGroup;
var
  S: TPySocket;
begin
  { bound but not listening }
  S := TPySocket.Create;
  try
    S.Bind(InetAddr('127.0.0.1', 0));
    CreateConnection('127.0.0.1', S.GetSockName.Port, 5, True).Free;
  finally
    S.Free;
  end;
end;

procedure RefusedConnection;
var
  S: TPySocket;
begin
  S := TPySocket.Create;
  try
    S.Bind(InetAddr('127.0.0.1', 0));
    CreateConnection('127.0.0.1', S.GetSockName.Port, 5).Free;
  finally
    S.Free;
  end;
end;

procedure DualstackIPv4;
begin
  CreateServer(InetAddr('127.0.0.1', 0), AF_INET, BacklogDefault, False,
    True).Free;
end;

procedure BusyAddress;
var
  S: TPySocket;
  Msg, Want: string;
begin
  S := CreateServer(InetAddr('127.0.0.1', 0));
  Msg := '';
  Want := ' (while attempting to bind on address ' + AddrRepr(S.GetSockName)
    + ')';
  try
    CreateServer(S.GetSockName).Free;
  except
    on E: EPyOSError do
      Msg := E.Message;
  end;
  S.Free;
  CheckBool(True, Copy(Msg, Length(Msg) - Length(Want) + 1, MaxInt) = Want,
    'create_server names the address: ' + Msg);
end;

procedure TestFunctions;
var
  A, B: TPySocket;
  H: THostEnt;
  N: TIfNameArray;
  I: Integer;
  Ok: Boolean;
  Host, Serv, S: string;
  {$IFDEF WINDOWS}
  Info: TByteArray;
  {$ENDIF}
begin
  CheckStr('ValueError: Only AF_INET and AF_INET6 socket address families ' +
    'are supported', ErrorOf(@BadFallbackFamily), 'fallback family');
  CheckStr('ValueError: Only SOCK_STREAM socket type is supported',
    ErrorOf(@BadFallbackKind), 'fallback type');
  CheckStr('ValueError: Only protocol zero is supported',
    ErrorOf(@BadFallbackProto), 'fallback proto');
  CheckStr('ValueError: negative file descriptor', ErrorOf(@NegativeFd),
    'negative descriptor');
  CheckStr('ValueError: getaddrinfo() host must not contain null characters',
    ErrorOf(@NullHost), 'null in a host');
  CheckStr('ValueError: Invalid value NaN (not a number)',
    ErrorOf(@NanTimeout), 'NaN timeout');
  S := ErrorOf(@RefusedConnection);
  CheckStr('ConnectionRefusedError', Copy(S, 1, 22), 'refused: ' + S);
  try
    RefusedGroup;
    TestKit.CheckBool(True, False, 'all_errors raises');
  except
    on E: EExceptionGroup do
    begin
      TestKit.CheckStr('create_connection failed (1 sub-exception)',
        E.Message, 'all_errors');
      TestKit.Check((E.Count = 1) and (E[0] is EPyConnectionRefusedError),
        'with the error');
    end;
  end;
  S := ErrorOf(@DualstackIPv4);
  CheckBool(True, (S = 'ValueError: dualstack_ipv6 requires AF_INET6 family')
    or (S = 'ValueError: dualstack_ipv6 not supported on this platform'),
    'dual stack: ' + S);
  BusyAddress;
  FallbackSocketPair(A, B);
  A.SendAllStr('ping');
  CheckStr('ping', B.RecvStr(4), 'fallback socketpair');
  CheckStr(AddrRepr(A.GetPeerName), AddrRepr(B.GetSockName),
    'its addresses');
  A.Free;
  B.Free;
  CheckBool(True, GetHostName <> '', 'gethostname');
  CheckBool(True, GetFqdn <> '', 'getfqdn');
  CheckStr('no.such.name.invalid', GetFqdn(' no.such.name.invalid '),
    'getfqdn of an unknown name');
  H := GetHostByNameEx('127.0.0.1');
  CheckInt(1, Length(H.Addresses), 'gethostbyname_ex');
  CheckStr('127.0.0.1', H.Addresses[0], 'gethostbyname_ex address');
  H := GetHostByAddr('127.0.0.1');
  CheckStr('127.0.0.1', H.Addresses[0], 'gethostbyaddr');
  CheckStr('127.0.0.1', GetHostByName('localhost'), 'localhost');
  GetNameInfo(InetAddr('127.0.0.1', 80), NI_NUMERICHOST, Host, Serv);
  CheckStr('http', Serv, 'getnameinfo service');
  N := IfNameIndex;
  CheckBool(True, Length(N) > 0, 'if_nameindex');
  Ok := True;
  for I := 0 to High(N) do
    Ok := Ok and (IfNameToIndex(N[I].Name) = N[I].Index) and
      (IfIndexToName(N[I].Index) = N[I].Name);
  CheckBool(True, Ok, 'interface names and indexes');
  A := TPySocket.Create;
  B := FromFd(A.Fileno, A.Family, A.Kind);
  CheckBool(True, B.Fileno <> A.Fileno, 'fromfd duplicates');
  CheckBool(False, B.GetInheritable, 'and is not inheritable');
  {$IFDEF WINDOWS}
  B.Free;
  Info := A.Share(GetProcessID);
  B := FromShare(Info);
  CheckInt(AF_INET, B.Family, 'fromshare family');
  CheckInt(SOCK_STREAM, B.Kind, 'fromshare type');
  A.IoctlKeepAlive(1, 100, 100);
  {$ENDIF}
  B.Free;
  A.Free;
end;

type
  { looks a host up again and again, beside other threads that do }
  TLookup = class(TThread)
  public
    Failure: string;
    procedure Execute; override;
  end;

procedure TLookup.Execute;
var
  I: Integer;
begin
  try
    for I := 1 to 25 do
      if Length(GetAddrInfo('127.0.0.1', 80)) = 0 then
        Failure := 'no address';
  except
    on E: Exception do
      Failure := E.ClassName + ': ' + E.Message;
  end;
end;

{ A host lookup leaves the codec list alone. Each one used to register
  every encoding again: the heap grew without end, and two lookups at once
  corrupted it, so that the program crashed or hung. }
procedure TestLookupThreads;
const
  NThreads = 8;
  WaitMs = 60000;
var
  T: array[1..NThreads] of TLookup;
  I, Waited: Integer;
  Before, After: PtrUInt;
  AllDone: Boolean;
begin
  GetAddrInfo('127.0.0.1', 80);
  Before := GetFPCHeapStatus.CurrHeapUsed;
  for I := 1 to 20 do
    GetAddrInfo('127.0.0.1', 80);
  After := GetFPCHeapStatus.CurrHeapUsed;
  CheckBool(True, After < Before + 65536, 'lookups do not grow the heap');
  for I := 1 to NThreads do
    T[I] := TLookup.Create(True);
  for I := 1 to NThreads do
    T[I].Start;
  Waited := 0;
  repeat
    Sleep(10);
    Inc(Waited, 10);
    AllDone := True;
    for I := 1 to NThreads do
      AllDone := AllDone and T[I].Finished;
  until AllDone or (Waited >= WaitMs);
  if not AllDone then
  begin
    { a hung lookup can hold the heap lock: end without using the heap }
    WriteLn('FAIL: lookups from several threads hang');
    Flush(Output);
    {$IFDEF UNIX}
    fpKill(fpGetPid, SIGKILL);
    {$ENDIF}
    Halt(1);
  end;
  for I := 1 to NThreads do
  begin
    T[I].WaitFor;
    CheckStr('', T[I].Failure, 'lookup thread ' + IntToStr(I));
    T[I].Free;
  end;
end;

{ a send to a closed peer must not kill the program }
procedure TestNoSigPipe(const Dir: string);
{$IFDEF UNIX}
var
  A, B: TPySocket;
  F: TBinaryIOBase;
  S: string;
begin
  SocketPair(A, B);
  B.Free;
  S := '';
  try
    A.SendStr('x');
  except
    on E: EPyBrokenPipeError do
      S := E.Message;
  end;
  CheckStr('[Errno 32] Broken pipe', S, 'send to a closed peer');
  F := OpenBinary(Dir + 'pipe', 'wb');
  F.WriteStr('data');
  F.Free;
  F := OpenBinary(Dir + 'pipe');
  S := '';
  try
    A.SendFile(F);
  except
    on E: EPyBrokenPipeError do
      S := E.Message;
  end;
  CheckStr('[Errno 32] Broken pipe', S, 'sendfile to a closed peer');
  F.Free;
  A.Free;
  SysUtils.DeleteFile(Dir + 'pipe');
end;
{$ELSE}
begin
  CheckBool(True, Dir <> '', 'no signals here');
end;
{$ENDIF}

var
  TempDir, Old: string;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  TempDir := IncludeTrailingPathDelimiter(GetTempDir) + 'socketx_' +
    IntToStr(GetProcessID);
  ForceDirectories(TempDir);
  Old := GetCurrentDir;
  SetCurrentDir(TempDir);
  {$IFDEF UNIX}
  fpUMask(&77);
  {$ENDIF}
  TestGoldens;
  SetCurrentDir(Old);
  TestFunctions;
  TestIPv6;
  TestEcho;
  TestTimeouts;
  TestLifetime;
  TestBig(False, False);
  TestBig(True, False);
  TestBig(True, True);
  TestSendRealFile(TempDir + PathDelim);
  TestNoSigPipe(TempDir + PathDelim);
  TestLookupThreads;
  RemoveDir(TempDir);
  Halt(TestFinish);
end.
