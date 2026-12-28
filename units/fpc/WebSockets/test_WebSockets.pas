program test_WebSockets;

{ Does what src/websockets_goldens.py does with websockets 17.4 and compares
  the results. Then a client and a server of this unit talk to each other
  on this computer. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, StrUtils, Classes, PyTypes, PyErrors, PyStr, PyIO, StringX,
  Binascii, Os, Logging, Threading, SocketX, Ssl, Tempfile, TimeX, TestKit,
  WsCommon, WsDeflate, WsProtocol, WebSockets;

type
  TCertFile = record
    Name, Text: string;
  end;

{$I websockets_goldens.inc}
{$I ../Ssl/ssl_certs.inc}

var
  { of the row }
  F: TStringArray;

{ ---- texts ---- }

function Esc(const S: string): string;
begin
  Result := PyStr.Replace(S, '\', '\\');
  Result := PyStr.Replace(Result, #10, '\n');
  Result := PyStr.Replace(Result, #9, '\t');
  Result := PyStr.Replace(Result, #13, '\r');
end;

function Unesc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '\') and (I < Length(S)) then
    begin
      Inc(I);
      case S[I] of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r': Result := Result + #13;
      else
        Result := Result + S[I];
      end;
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

function Bytes(const Hex: string): RawByteString;
var
  I: Integer;
begin
  SetLength(Result, Length(Hex) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(Hex, 2 * I - 1, 2)));
end;

function Hex(const Data: RawByteString): string;
const
  Digits: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  SetLength(Result, 2 * Length(Data));
  for I := 1 to Length(Data) do
  begin
    Result[2 * I - 1] := Digits[Ord(Data[I]) shr 4];
    Result[2 * I] := Digits[Ord(Data[I]) and 15];
  end;
end;

{ bytes.decode('latin-1') and back }
function FromLatin(const Data: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(Data) do
    if Ord(Data[I]) < 128 then
      Result := Result + Data[I]
    else
      Result := Result + Chr($C0 or Ord(Data[I]) shr 6) +
        Chr($80 or Ord(Data[I]) and 63);
end;

function ToLatin(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if Ord(S[I]) < 128 then
      Result := Result + S[I]
    else
    begin
      Result := Result + Chr((Ord(S[I]) and 3) shl 6 or
        Ord(S[I + 1]) and 63);
      Inc(I);
    end;
    Inc(I);
  end;
end;

function BoolText(B: Boolean): string;
begin
  Result := 'False';
  if B then
    Result := 'True';
end;

function ErrorText(E: Exception): string;
begin
  Result := WsCommon.ErrorName(E) + ': ' + E.Message;
  if (E is EWebSocketError) and (EWebSocketError(E).CauseName <> '') then
    Result := Result + ' <- ' + EWebSocketError(E).CauseName + ': ' +
      EWebSocketError(E).CauseText;
end;

{ the date of an answer is an X }
function WithoutDates(const S: string): string;
var
  P, Q: SizeInt;
begin
  Result := S;
  P := Pos(' GMT', Result);
  while P > 0 do
  begin
    Q := P;
    while (Q > 1) and not (Result[Q] in [':', '=']) or
      (Result[Q + 1] in ['0'..'9']) do
      Dec(Q);
    if Result[Q] = ':' then
      Inc(Q);
    Delete(Result, Q + 1, P + 3 - Q);
    Insert('X', Result, Q + 1);
    P := Pos(' GMT', Result);
  end;
end;

{ ---- what the reference shows ---- }

function ShowHeaders(const H: TWsHeaders): string;
var
  Items: TWsHeaderArray;
  I: Integer;
begin
  Result := '';
  Items := H.RawItems;
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ';';
    Result := Result + Items[I].Name + '=' + Items[I].Value;
  end;
end;

function ShowRequest(const R: TWsRequest): string;
begin
  Result := R.Method + ' ' + R.Path + ' ' + R.Protocol + ' [' +
    ShowHeaders(R.Headers) + ']';
end;

function ShowResponse(const R: TWsResponse): string;
begin
  Result := IntToStr(R.StatusCode) + ' ' + R.ReasonPhrase + ' [' +
    ShowHeaders(R.Headers) + '] ' + Hex(R.Body);
end;

function ShowParams(const P: TWsExtensionParameters): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + P[I].Name;
    if P[I].HasValue then
      Result := Result + '=' + P[I].Value;
  end;
end;

function NoneOr(const S: string): string;
begin
  Result := S;
  if S = '' then
    Result := 'None';
end;

{ ---- masks and keys ---- }

var
  Counter: Integer;

function CountedBytes(Count: Integer): RawByteString;
var
  I: Integer;
begin
  Inc(Counter);
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I + 1] := Chr((Counter * 37 + I * 101 + 5) and 255);
end;

{ ---- single functions ---- }

function DoExtension(const Text: string): string;
var
  Found: TWsExtensionHeaders;
  I: Integer;
begin
  Found := WsCommon.ParseExtension(Text);
  Result := '';
  for I := 0 to High(Found) do
  begin
    if I > 0 then
      Result := Result + '|';
    Result := Result + Found[I].Name + '{' +
      ShowParams(Found[I].Parameters) + '}';
  end;
  Result := Result + ' = ' + WsCommon.BuildExtension(Found);
end;

function DoUri(const Text: string): string;
var
  U: TWsURI;
begin
  U := WsCommon.ParseUri(Text);
  Result := IntToStr(Ord(U.Secure)) + '|' + U.Host + '|' +
    IntToStr(U.Port) + '|' + U.Path + '|' + U.Query + '|';
  if U.HasUser then
    Result := Result + U.Username + '|' + U.Password
  else
    Result := Result + 'None|None';
  Result := Result + '|' + U.ResourceName;
end;

function DoProxy(const Text: string): string;
var
  P: TWsProxy;
begin
  P := WsCommon.ParseProxy(Text);
  Result := P.Scheme + '|' + P.Host + '|' + IntToStr(P.Port) + '|';
  if P.HasUser then
    Result := Result + P.Username + '|' + P.Password
  else
    Result := Result + 'None|None';
end;

function DoClose(const Data: RawByteString): string;
var
  C: TWsClose;
begin
  C := WsCommon.ParseClose(Data);
  Result := IntToStr(C.Code) + '|' + C.Reason + '|' + C.Text + '|' +
    Hex(C.Serialize);
end;

function DoFrame: string;
var
  Frame: TWsFrame;
  Rsv: Integer;
begin
  Frame := WsCommon.MakeFrame(StrToInt(F[1]), Bytes(F[2]), F[3] = '1');
  Rsv := StrToInt(F[4]);
  Frame.Rsv1 := Rsv and 4 <> 0;
  Frame.Rsv2 := Rsv and 2 <> 0;
  Frame.Rsv3 := Rsv and 1 <> 0;
  TestKit.CheckStr(F[5], Frame.Text, 'text of a frame ' + F[1] + ' ' + F[2]);
  Counter := StrToInt(F[1]);
  Result := Hex(WsCommon.SerializeFrame(Frame, False, nil)) + ' ';
  Result := Result + Hex(WsCommon.SerializeFrame(Frame, True, nil));
end;

function DoUtf8(const Data: RawByteString): string;
begin
  try
    WsCommon.CheckUtf8(Data);
    Result := 'ok';
  except
    on E: EWsUnicodeDecodeError do
      Result := Format('%s at %d: %s', [E.Reason, E.StartPos, E.Message]);
  end;
end;

{ A long run of one letter is written as (letter*count) in braces }
function LongText(const S: string): string;
var
  P, Q: SizeInt;
begin
  Result := S;
  P := Pos('{', Result);
  if (P > 0) and (Copy(Result, P + 2, 1) = '*') then
  begin
    Q := Pos('}', Result);
    Result := Copy(Result, 1, P - 1) + StringOfChar(Result[P + 1],
      StrToInt(Copy(Result, P + 3, Q - P - 3))) +
      Copy(Result, Q + 1, Length(Result));
  end;
end;

function DoHttp: string;
var
  Reader: TWsStreamReader;
  Parser: TWsHttpParser;
  Kind: TWsHttpKind;
  Data: RawByteString;
  At, N: Integer;
  Done: Boolean;
  Wire: string;
begin
  Kind := hkRequest;
  if F[1] = 'response' then
    Kind := hkResponse
  else if F[1] = 'proxied' then
    Kind := hkProxyResponse;
  Data := ToLatin(LongText(F[2]));
  Reader := TWsStreamReader.Create;
  Parser := TWsHttpParser.Create(Kind);
  try
    Done := Parser.Step(Reader);
    At := 1;
    while not Done and (At <= Length(Data)) do
    begin
      N := 1 + (At * 7 + Length(Data)) mod 60;
      Reader.FeedData(Copy(Data, At, N));
      Inc(At, N);
      Done := Parser.Step(Reader);
    end;
    if not Done then
    begin
      Reader.FeedEof;
      Done := Parser.Step(Reader);
    end;
    if not Done then
      Exit('more');
    try
      if Kind = hkRequest then
        Wire := Hex(Parser.Request.Serialize)
      else
        Wire := Hex(Parser.Response.Serialize);
    except
      on E: Exception do
        Wire := ErrorText(E);
    end;
    if Kind = hkRequest then
      Result := ShowRequest(Parser.Request)
    else
      Result := ShowResponse(Parser.Response);
    Result := Result + ' ... ' + Wire;
  finally
    Parser.Free;
    Reader.Free;
  end;
end;

{ 'server_no_context_takeover client_... server_max client_max require' }
function ClientFactory(const Spec: string): TWsClientExtensionFactory;
var
  S: TStringArray;
begin
  S := PyStr.Split(Spec, ' ');
  Result := TWsClientPerMessageDeflateFactory.Create(S[0] = '1', S[1] = '1',
    StrToInt(S[2]), StrToInt(S[3]));
end;

function ServerFactory(const Spec: string): TWsServerExtensionFactory;
var
  S: TStringArray;
begin
  S := PyStr.Split(Spec, ' ');
  Result := TWsServerPerMessageDeflateFactory.Create(S[0] = '1',
    S[1] = '1', StrToInt(S[2]), StrToInt(S[3]), S[4] = '1');
end;

function DoDeflate: string;
var
  Params, Answer: TWsExtensionParameters;
  Items: TStringArray;
  I, P: Integer;
  Client: TWsClientExtensionFactory;
  Server: TWsServerExtensionFactory;
  Extension: TWsExtension;
begin
  Params := nil;
  if F[3] <> '' then
  begin
    Items := PyStr.Split(F[3], ',');
    SetLength(Params, Length(Items));
    for I := 0 to High(Items) do
    begin
      P := Pos('=', Items[I]);
      if P > 0 then
        Params[I] := WsCommon.ExtensionParameter(Copy(Items[I], 1, P - 1),
          Copy(Items[I], P + 1, 99))
      else
        Params[I] := WsCommon.ExtensionParameter(Items[I]);
    end;
  end;
  Client := nil;
  Server := nil;
  Extension := nil;
  try
    if F[1] = 'client' then
    begin
      Client := ClientFactory(F[2]);
      Answer := Client.GetRequestParams;
      Extension := Client.ProcessResponseParams(Params, nil);
    end
    else
    begin
      Server := ServerFactory(F[2]);
      Extension := Server.ProcessRequestParams(Params, nil, Answer);
    end;
    Result := ShowParams(Answer) + ' -> ' +
      (Extension as TWsPerMessageDeflate).Repr;
  finally
    Extension.Free;
    Client.Free;
    Server.Free;
  end;
end;

{ the environment has one or more names for a proxy }
function DoGetProxy: string;
const
  Names: array[0..6] of string = ('http_proxy', 'https_proxy', 'ws_proxy',
    'wss_proxy', 'socks_proxy', 'no_proxy', 'all_proxy');
var
  Items: TStringArray;
  I, P: Integer;
begin
  for I := 0 to High(Names) do
  begin
    Os.OsEnviron.SetItem(Names[I], '');
    Os.OsEnviron.SetItem(PyStr.Upper(Names[I]), '');
    Os.OsEnviron.DelItem(Names[I]);
    if Os.OsEnviron.Contains(PyStr.Upper(Names[I])) then
      Os.OsEnviron.DelItem(PyStr.Upper(Names[I]));
  end;
  if F[2] <> '' then
  begin
    Items := PyStr.Split(F[2], ' ');
    for I := 0 to High(Items) do
    begin
      P := Pos('=', Items[I]);
      Os.OsEnviron.SetItem(Copy(Items[I], 1, P - 1),
        Copy(Items[I], P + 1, 99));
    end;
  end;
  Result := NoneOr(WebSockets.GetProxy(WsCommon.ParseUri(F[1])));
end;

function DoSingle(out Known: Boolean): string;
var
  A, B: string;
  Frame: TWsFrame;
  Data: RawByteString;
  Close: TWsClose;
  I: Integer;
begin
  Known := True;
  Result := '';
  case F[0] of
    'connection': Result := PyStr.Join('|', WsCommon.ParseConnection(F[1]));
    'upgrade': Result := PyStr.Join('|', WsCommon.ParseUpgrade(F[1]));
    'extension': Result := DoExtension(F[1]);
    'subprotocol':
      Result := PyStr.Join('|', WsCommon.ParseSubprotocol(F[1]));
    'authorization':
      begin
        WsCommon.ParseAuthorizationBasic(F[1], A, B);
        Result := A + '|' + B;
      end;
    'www': Result := WsCommon.BuildWwwAuthenticateBasic(F[1]);
    'validate':
      begin
        WsCommon.ValidateSubprotocols([F[1]]);
        Result := 'ok';
      end;
    'basic': Result := WsCommon.BuildAuthorizationBasic(F[1], F[2]);
    'host': Result := WsCommon.BuildHost(F[1], StrToInt(F[2]), F[3] = '1',
      F[4] = '1');
    'uri': Result := DoUri(F[1]);
    'proxy': Result := DoProxy(F[1]);
    'tunnel': Result := WsCommon.PrepareConnectRequest(
      WsCommon.ParseProxy(F[1]), WsCommon.ParseUri(F[2]), F[3]);
    'getproxy': Result := DoGetProxy;
    'fragment': Result := BoolText(WsCommon.IsUtf8Fragment(Bytes(F[1]),
      F[2][1] in ['1', '3'], F[2][1] in ['2', '3']));
    'utf8': Result := DoUtf8(Bytes(F[1]));
    'close': Result := DoClose(Bytes(F[1]));
    'frame': Result := DoFrame;
    'mkclose':
      begin
        Close := WsCommon.MakeClose(StrToInt(F[1]), F[2]);
        TestKit.CheckStr(F[3], Close.Text, 'text of a close ' + F[1]);
        Result := Hex(Close.Serialize);
      end;
    'length':
      begin
        Counter := StrToInt(F[1]);
        Frame := WsCommon.MakeFrame(OP_BINARY, StringOfChar(#$55, Counter));
        Data := WsCommon.SerializeFrame(Frame, True, nil);
        TestKit.CheckInt(StrToInt(F[2]), Length(Data), 'length ' + F[1]);
        TestKit.CheckStr(F[3], Hex(Copy(Data, 1, 20)), 'frame of ' + F[1]);
        Result := IntToStr(Binascii.Crc32(PyIO.BytesOf(Data)));
      end;
    'accept': Result := WsCommon.AcceptKey(F[1]);
    'http':
      begin
        try
          Result := DoHttp;
        except
          on E: Exception do
            Result := ErrorText(E);
        end;
        if Length(PyStr.CodePoints(Result)) > 1500 then
          Result := IntToStr(Length(Result)) + ' ' +
            IntToStr(Binascii.Crc32(PyIO.BytesOf(Result)));
      end;
    'deflate': Result := DoDeflate;
    'backoff':
      for I := 2 to 12 do
      begin
        if I > 2 then
          Result := Result + ' ';
        Result := Result + Format('%.6f', [WebSockets.BackoffDelay(I)],
          PyTypes.InvariantFloatSettings);
      end;
  else
    Known := False;
  end;
end;

{ ---- Headers ---- }

var
  Headers: TWsHeaders;

function ReprList(const Items: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(Items[I]);
  end;
  Result := '[' + Result + ']';
end;

function DoHeaders: string;
var
  Name, Value, Got, Wire: string;
  Other: TWsHeaders;
begin
  Name := F[2];
  Value := F[3];
  case F[1] of
    'new':
      begin
        Headers.Clear;
        Exit('');
      end;
    'repr': Exit(Headers.Repr);
  end;
  Result := '';
  try
    case F[1] of
      'set': Headers.Add(Name, Value);
      'insecure': Headers.SetInsecure(Name, Value);
      'get': Result := Headers.Get(Name);
      'tryget':
        begin
          { get() of a name that is there twice raises an error }
          Result := 'None';
          if Headers.Contains(Name) then
            Result := Headers.Get(Name);
          TestKit.CheckBool(Headers.Contains(Name),
            Headers.TryGet(Name, Got), 'TryGet ' + Name);
        end;
      'del': Headers.Delete(Name);
      'all': Result := PyStr.Join('|', Headers.GetAll(Name));
      'has': Result := BoolText(Headers.Contains(Name));
      'default': Headers.SetDefault(Name, Value);
      'update':
        begin
          Other := WsCommon.MakeHeaders([WsCommon.MakeHeader(Name, Value),
            WsCommon.MakeHeader('New', '1')]);
          Headers.Update(Other);
        end;
      'clear': Headers.Clear;
    end;
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
  try
    Wire := Hex(Headers.Serialize);
  except
    on E: Exception do
      Wire := ErrorText(E);
  end;
  Result := Result + ' / ' + IntToStr(Headers.Count) + ' ' +
    ReprList(Headers.Keys) + ' ' + Headers.Text + ' ' +
    Wire;
end;

{ ---- the protocol ---- }

type
  TKeeper = class(TLogHandler)
    Lines: TStringArray;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TSide = class
    P: TWsProtocol;
    Client: TWsClientProtocol;
    Server: TWsServerProtocol;
    Request: TWsRequest;
    ClientExtensions: TWsClientExtensionArray;
    ServerExtensions: TWsServerExtensionArray;
    constructor Create(const Config: string);
    destructor Destroy; override;
    function SelectAll(Protocol: TWsServerProtocol;
      const Offered: TStringArray): string;
    function DoOp(const Op, Arg: string): string;
    function TryOp(const Op, Arg: string): string;
    function EventTexts: TStringArray;
    function Report(const Got: string): string;
  end;

var
  Keeper: TKeeper;
  Side: TSide;
  Pair: array[0..1] of TSide;

procedure TKeeper.Emit(var Rec: TLogRecord);
var
  S: string;
begin
  S := Rec.LevelName[1] + ' ' + Logging.LogRecordGetMessage(Rec);
  if Rec.ExcInfo.TypeName <> '' then
    S := S + ' !! ' + Rec.ExcInfo.TypeName + ': ' + Rec.ExcInfo.Message;
  Insert(S, Lines, Length(Lines));
end;

function Limit(const S: string): Int64;
begin
  Result := WS_NO_LIMIT;
  if S <> '' then
    Result := StrToInt64(S);
end;

{ side|state|max size|max fragment|deflate|subprotocols|origin(s)|uri }
constructor TSide.Create(const Config: string);
var
  C, Items: TStringArray;
  State: TWsState;
  Origins: TWsOriginArray;
  I: Integer;
begin
  C := PyStr.Split(Config, '|');
  State := wsConnecting;
  while WsProtocol.StateName(State) <> C[1] do
    Inc(State);
  if C[0] = 'client' then
  begin
    Client := TWsClientProtocol.Create(WsCommon.ParseUri(C[7]), State);
    P := Client;
    if C[6] <> '' then
      Client.Origin := C[6];
    if C[5] <> '' then
      Client.AvailableSubprotocols := PyStr.Split(C[5], ',');
  end
  else
  begin
    Server := TWsServerProtocol.Create(State);
    P := Server;
    if C[5] <> '' then
      Server.AvailableSubprotocols := PyStr.Split(C[5], ',');
    if Copy(C[5], 1, 1) = '!' then
      Server.SelectSubprotocol := @SelectAll;
    if C[6] <> '' then
    begin
      Items := PyStr.Split(C[6], ' ');
      SetLength(Origins, Length(Items));
      for I := 0 to High(Items) do
        if Items[I] = 'None' then
          Origins[I] := WsProtocol.OriginNone
        else if Items[I][1] = '~' then
          Origins[I] := WsProtocol.OriginPattern(Copy(Items[I], 2, 99))
        else
          Origins[I] := WsProtocol.OriginText(Items[I]);
      Server.Origins := Origins;
    end;
  end;
  P.MaxMessageSize := Limit(C[2]);
  P.MaxFragmentSize := Limit(C[3]);
  if C[4] <> '' then
  begin
    Items := PyStr.Split(C[4], '&');
    if Client <> nil then
    begin
      SetLength(ClientExtensions, Length(Items));
      for I := 0 to High(Items) do
        ClientExtensions[I] := ClientFactory(Items[I]);
      Client.AvailableExtensions := ClientExtensions;
    end
    else
    begin
      SetLength(ServerExtensions, Length(Items));
      for I := 0 to High(Items) do
        ServerExtensions[I] := ServerFactory(Items[I]);
      Server.AvailableExtensions := ServerExtensions;
    end;
  end;
end;

destructor TSide.Destroy;
var
  I: Integer;
begin
  P.Free;
  for I := 0 to High(ClientExtensions) do
    ClientExtensions[I].Free;
  for I := 0 to High(ServerExtensions) do
    ServerExtensions[I].Free;
  inherited Destroy;
end;

function TSide.SelectAll(Protocol: TWsServerProtocol;
  const Offered: TStringArray): string;
begin
  Result := PyStr.Join('|', Offered);
end;

function TSide.DoOp(const Op, Arg: string): string;
var
  Items: TStringArray;
  I, Space: Integer;
  First, Rest: string;
  Req: TWsRequest;
  Res: TWsResponse;
  Exc: EWsConnectionClosed;
begin
  Result := '';
  Space := Pos(' ', Arg);
  First := Copy(Arg, 1, Space - 1);
  Rest := Copy(Arg, Space + 1, Length(Arg));
  case Op of
    'receive':
      begin
        Items := PyStr.Split(Arg, ' ');
        for I := 0 to High(Items) do
          P.ReceiveData(Bytes(Items[I]));
      end;
    'http': P.ReceiveData(ToLatin(Arg));
    'eof': P.ReceiveEof;
    'send_eof': P.SendEof;
    'text': P.SendText(Bytes(Rest), First = '1');
    'binary': P.SendBinary(Bytes(Rest), First = '1');
    'cont': P.SendContinuation(Bytes(Rest), First = '1');
    'ping': P.SendPing(Bytes(Arg));
    'pong': P.SendPong(Bytes(Arg));
    'close':
      if Arg = '' then
        P.SendClose
      else
        P.SendClose(StrToInt(First), Rest);
    'fail': P.Fail(StrToInt(First), Rest);
    'connect':
      begin
        Req := Client.MakeRequest;
        I := Pos('=', Arg);
        if I > 0 then
          Req.Headers.Add(Copy(Arg, 1, I - 1), Copy(Arg, I + 1, 99));
        Client.SendRequest(Req);
        Result := ShowRequest(Req);
      end;
    'accept':
      begin
        Res := Server.Accept(Request);
        I := Pos('=', Arg);
        if I > 0 then
          Res.Headers.Add(Copy(Arg, 1, I - 1), Copy(Arg, I + 1, 99));
        Server.SendResponse(Res);
        Result := ShowResponse(Res);
      end;
    'reject':
      begin
        Res := Server.Reject(StrToInt(First), Rest);
        Server.SendResponse(Res);
        Result := ShowResponse(Res);
      end;
    'end':
      begin
        if P.CloseCode = -1 then
          Result := 'None|None'
        else
          Result := IntToStr(P.CloseCode) + '|' + P.CloseReason;
        try
          Exc := P.CloseExc;
          Result := Result + '|' + ErrorText(Exc) + '|';
          Exc.Free;
        except
          on E: Exception do
            Result := Result + '|' + ErrorText(E) + '|';
        end;
        if P.ParserExcName <> '' then
        begin
          Result := Result + P.ParserExcName + ': ' + P.ParserExcText;
        end;
        Result := Result + '|';
        if P.HandshakeExc <> nil then
          Result := Result + ErrorText(P.HandshakeExc);
        Result := Result + '|';
        if P.HasOrigin then
          Result := Result + P.Origin
        else
          Result := Result + 'None';
        Result := Result + '|[';
        for I := 0 to High(P.Extensions) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + (P.Extensions[I] as TWsPerMessageDeflate).Repr;
        end;
        Result := Result + ']|' + NoneOr(P.Subprotocol);
      end;
  end;
end;

function TSide.TryOp(const Op, Arg: string): string;
begin
  try
    Result := DoOp(Op, Arg);
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

function TSide.EventTexts: TStringArray;
var
  Events: TWsEventArray;
  I: Integer;
  Frame: TWsFrame;
begin
  Events := P.EventsReceived;
  Result := nil;
  SetLength(Result, Length(Events));
  for I := 0 to High(Events) do
    case Events[I].Kind of
      ekRequest:
        begin
          Request := Events[I].Request;
          Result[I] := ShowRequest(Request);
        end;
      ekResponse: Result[I] := ShowResponse(Events[I].Response);
      ekFrame:
        begin
          Frame := Events[I].Frame;
          Result[I] := Format('%d:%s:%d%d%d%d', [Frame.Opcode,
            Hex(Frame.Data), Ord(Frame.Fin), Ord(Frame.Rsv1),
            Ord(Frame.Rsv2), Ord(Frame.Rsv3)]);
        end;
    end;
end;

function TSide.Report(const Got: string): string;
var
  Writes: TWsWrites;
  Texts: TStringArray;
  I: Integer;
begin
  Result := Got;
  Writes := P.DataToSend;
  for I := 0 to High(Writes) do
    if Writes[I] = '' then
      Result := Result + ' ~ W EOF'
    else if (Copy(Writes[I], 1, 5) = 'GET /') or
      (Copy(Writes[I], 1, 5) = 'HTTP/') then
      Result := Result + ' ~ W ' + FromLatin(Writes[I])
    else
      Result := Result + ' ~ W ' + Hex(Writes[I]);
  Texts := EventTexts;
  for I := 0 to High(Texts) do
    Result := Result + ' ~ E ' + Texts[I];
  for I := 0 to High(Keeper.Lines) do
    Result := Result + ' ~ L ' + Keeper.Lines[I];
  Keeper.Lines := nil;
  Result := WithoutDates(Result) + ' ~ ' + WsProtocol.StateName(P.State) +
    ' ' + BoolText(P.CloseExpected);
end;

function DoProtocol: string;
begin
  Side.Free;
  Side := nil;
  Counter := 0;
  Keeper.Lines := nil;
  Side := TSide.Create(F[1]);
  Result := Side.Report('');
end;

function DoPairOp: string;
var
  Busy: Boolean;
  I, J: Integer;
  Writes: TWsWrites;
  Texts: TStringArray;
  Other: TWsProtocol;
begin
  if F[2] = 'end' then
    Exit(Pair[StrToInt(F[1])].DoOp('end', ''));
  Result := Pair[StrToInt(F[1])].TryOp(F[2], F[3]);
  repeat
    Busy := False;
    for I := 0 to 1 do
    begin
      Writes := Pair[I].P.DataToSend;
      Other := Pair[1 - I].P;
      for J := 0 to High(Writes) do
      begin
        if Writes[J] <> '' then
          Busy := True;
        if Other.State <> wsClosed then
          if Writes[J] <> '' then
            Other.ReceiveData(Writes[J])
          else
            Other.ReceiveEof;
      end;
    end;
    for I := 0 to 1 do
    begin
      Texts := Pair[I].EventTexts;
      for J := 0 to High(Texts) do
        Result := Result + ' ~ ' + IntToStr(I) + ' ' + Texts[J];
    end;
  until not Busy;
  for J := 0 to High(Keeper.Lines) do
    Result := Result + ' ~ L ' + Keeper.Lines[J];
  Keeper.Lines := nil;
  Result := WithoutDates(Result);
end;

{ ---- the queue of messages ---- }

type
  TNotes = class
    Text: string;
    procedure Pause;
    procedure Resume;
  end;

var
  Notes: TNotes;
  Queue: TWsAssembler;

procedure TNotes.Pause;
begin
  if Text <> '' then
    Text := Text + ',';
  Text := Text + 'pause';
end;

procedure TNotes.Resume;
begin
  if Text <> '' then
    Text := Text + ',';
  Text := Text + 'resume';
end;

function DoQueue: string;
var
  Items: TStringArray;
  M: TWsMessage;
  Mode: TWsDecode;
  Frame: TWsFrame;
begin
  Result := '';
  if F[0] = 'assembler' then
  begin
    FreeAndNil(Queue);
    Queue := TWsAssembler.Create(StrToIntDef(F[1], -1),
      StrToIntDef(F[2], -1), @Notes.Pause, @Notes.Resume);
    Exit('ok');
  end;
  Notes.Text := '';
  try
    case F[1] of
      'put':
        begin
          Items := PyStr.Split(F[2], ' ');
          Frame := WsCommon.MakeFrame(StrToInt(Items[0]), Bytes(Items[2]),
            Items[1] = '1');
          Queue.Put(Frame);
        end;
      'close': Queue.Close;
      'get':
        begin
          Mode := dcByFrame;
          if F[2] = 'text' then
            Mode := dcText
          else if F[2] = 'bytes' then
            Mode := dcBytes;
          try
            M := Queue.Get(0, Mode);
            Result := 'bytes ';
            if M.IsText then
              Result := 'text ';
            Result := Result + Hex(M.Data);
          except
            on E: EPyTimeoutError do
              Result := 'TimeoutError';
          end;
        end;
    end;
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
  Result := Result + ' ' + Notes.Text;
end;

procedure TestGoldens;
var
  Row, J: Integer;
  Got, Where: string;
  Known: Boolean;
  Usual: TWsRandomBytes;
begin
  Usual := WsCommon.RandomBytes;
  WsCommon.RandomBytes := @CountedBytes;
  Notes := TNotes.Create;
  Keeper := TKeeper.Create;
  Logging.LogGetLogger('websockets.client').SetLevel(LOG_DEBUG);
  Logging.LogGetLogger('websockets.server').SetLevel(LOG_DEBUG);
  Logging.LogGetLogger('websockets.client').Propagate := False;
  Logging.LogGetLogger('websockets.server').Propagate := False;
  Logging.LogGetLogger('websockets.client').AddHandler(Keeper);
  Logging.LogGetLogger('websockets.server').AddHandler(Keeper);
  for Row := 0 to High(ROWS) do
  begin
    F := PyStr.Split(ROWS[Row], #9);
    for J := 0 to High(F) do
      F[J] := Unesc(F[J]);
    try
      Got := DoSingle(Known);
      if not Known then
        case F[0] of
          'headers': Got := DoHeaders;
          'protocol': Got := DoProtocol;
          'do':
            if F[1] = 'end' then
              Got := Side.DoOp('end', '')
            else
              Got := Side.Report(Side.TryOp(F[1], F[2]));
          'pair':
            begin
              FreeAndNil(Pair[0]);
              FreeAndNil(Pair[1]);
              Counter := 0;
              Keeper.Lines := nil;
              Pair[0] := TSide.Create(F[1]);
              Pair[1] := TSide.Create(F[2]);
              Got := '';
            end;
          'both': Got := DoPairOp;
          'assembler', 'queue': Got := DoQueue;
        else
          Got := 'unknown kind of row';
        end;
    except
      on E: Exception do
        Got := ErrorText(E);
    end;
    Where := Format('row %d %s', [Row, Copy(ROWS[Row], 1, 200)]);
    TestKit.CheckStr(Esc(F[High(F)]), Esc(Got), Where);
  end;
  FreeAndNil(Side);
  FreeAndNil(Pair[0]);
  FreeAndNil(Pair[1]);
  FreeAndNil(Queue);
  Notes.Free;
  Logging.LogResetForTests;
  WsCommon.RandomBytes := Usual;
end;

{ ---- a client and a server on this computer ---- }

type
  TReceiver = class(TThrThread)
    Socket: TWsConnection;
    Count: Integer;
    Sum: Int64;
    Trouble: string;
    procedure Run; override;
  end;

  { an HTTP proxy for one connection }
  TProxy = class(TThrThread)
    Listener, A, B: TPySocket;
    Answer, Seen: string;
    Forward: Boolean;
    constructor Create(const AnAnswer: string; AForward: Boolean);
    destructor Destroy; override;
    procedure Pump;
    procedure Run; override;
    function Url: string;
  end;

  TWorld = class
    Server: TWsServer;
    Base: string;
    { what the handlers noted }
    Lock: TThrLock;
    Notes: string;
    Attempts: Integer;
    Connector: TWsConnector;
    Opened: TThrEvent;
    procedure Note(const Text: string);
    procedure Handle(C: TWsServerConnection);
    function Requested(C: TWsServerConnection; const Request: TWsRequest;
      out Response: TWsResponse): Boolean;
    procedure Responded(C: TWsServerConnection; const Request: TWsRequest;
      var Response: TWsResponse);
    function Choose(C: TWsServerConnection; const Offered: TStringArray):
      string;
    function BadChunks(out Chunk: RawByteString): Boolean;
    procedure HandleClient(C: TWsClientConnection);
    function CheckPassword(const Username, Password: string): Boolean;
    procedure StartServer(const Options: TWsServeOptions;
      const Scheme: string = 'ws');
    procedure StopServer;
    constructor Create;
    destructor Destroy; override;
  end;

var
  World: TWorld;

procedure TReceiver.Run;
var
  M: TWsMessage;
begin
  try
    while Socket.Next(M) do
    begin
      Inc(Count);
      Inc(Sum, Length(M.Data));
    end;
  except
    on E: Exception do
      Trouble := ErrorText(E);
  end;
end;

constructor TProxy.Create(const AnAnswer: string; AForward: Boolean);
begin
  inherited Create;
  Answer := AnAnswer;
  Forward := AForward;
  Listener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
end;

destructor TProxy.Destroy;
begin
  Join;
  B.Free;
  A.Free;
  Listener.Free;
  inherited Destroy;
end;

function TProxy.Url: string;
begin
  Result := 'http://me:secret@127.0.0.1:' +
    IntToStr(Listener.GetSockName.Port);
end;

{ from B to A }
procedure TProxy.Pump;
var
  Data: RawByteString;
begin
  try
    repeat
      Data := B.RecvStr(4096);
      if Data <> '' then
        A.SendAllStr(Data);
    until Data = '';
    A.Shutdown(SHUT_WR);
  except
    on EPyOSError do
      ;
  end;
end;

procedure TProxy.Run;
var
  Data: RawByteString;
  Back: TThrThread;
  P: Integer;
begin
  A := Listener.Accept;
  while Pos(#13#10#13#10, Seen) = 0 do
    Seen := Seen + A.RecvStr(1000);
  A.SendAllStr(Answer);
  if not Forward then
  begin
    A.Close;
    Exit;
  end;
  P := Pos(' HTTP', Seen);
  Data := Copy(Seen, 9, P - 9);
  P := Pos(':', Data);
  B := SocketX.CreateConnection(Copy(Data, 1, P - 1),
    StrToInt(Copy(Data, P + 1, 9)), 20);
  B.SetTimeout(TimeoutNone);
  Back := TThrThread.CreateTarget(@Pump);
  Back.Start;
  try
    repeat
      Data := A.RecvStr(4096);
      if Data <> '' then
        B.SendAllStr(Data);
    until Data = '';
    B.Shutdown(SHUT_WR);
  except
    on EPyOSError do
      ;
  end;
  Back.Join;
  Back.Free;
end;

constructor TWorld.Create;
begin
  Lock := TThrLock.Create;
  Opened := TThrEvent.Create;
end;

destructor TWorld.Destroy;
begin
  Opened.Free;
  Lock.Free;
  inherited Destroy;
end;

procedure TWorld.Note(const Text: string);
begin
  Lock.Acquire;
  Notes := Notes + Text + ';';
  Lock.Release;
end;

function TWorld.BadChunks(out Chunk: RawByteString): Boolean;
begin
  Chunk := 'part';
  Inc(Attempts);
  if Attempts = 3 then
    raise EPyRuntimeError.Create('no more');
  Result := True;
end;

procedure TWorld.Handle(C: TWsServerConnection);
var
  M: TWsMessage;
  I, N: Integer;
begin
  case C.Request.Path of
    '/close': C.Close(4000, 'gone');
    '/error': raise EPyRuntimeError.Create('in the handler');
    '/leave': C.Send('and out');
    '/parts': C.SendFragments(['caf', #$C3, #$A9 + ' au ', '', 'lait']);
    '/bad-parts':
      begin
        C.SendBinary(#$FF#$FE);
        C.Next(M);
      end;
    '/many':
      begin
        N := StrToInt(C.Recv);
        for I := 1 to N do
          C.Send('message ' + IntToStr(I));
      end;
    '/ping':
      begin
        C.Send(BoolText(C.Ping('here').Wait(30)));
        C.Recv;
      end;
    '/name': C.Send(C.Username);
    '/wait':
      begin
        Opened.SetEvent;
        try
          C.Recv;
        except
          on E: Exception do
          begin
            Note(ErrorText(E));
            raise;
          end;
        end;
      end;
  else
    while C.Next(M) do
      C.SendMessage(M);
  end;
end;

function TWorld.Requested(C: TWsServerConnection; const Request: TWsRequest;
  out Response: TWsResponse): Boolean;
begin
  Result := True;
  Response := Default(TWsResponse);
  case Request.Path of
    '/missing': Response := C.Respond(404, 'not here'#10);
    '/health': Response := C.Respond(200, 'OK'#10);
    '/moved', '/loop', '/away':
      begin
        Response := C.Respond(302, '');
        if Request.Path = '/moved' then
          Response.Headers.Add('Location', 'other?place')
        else if Request.Path = '/loop' then
          Response.Headers.Add('Location', '/loop')
        else
          Response.Headers.Add('Location', 'http://example.com/');
      end;
    '/crash': raise EPyRuntimeError.Create('in the callback');
    '/busy':
      begin
        Inc(Attempts);
        if Attempts > 2 then
          Exit(False);
        Response := C.Respond(503, 'later'#10);
      end;
  else
    Result := False;
  end;
end;

procedure TWorld.Responded(C: TWsServerConnection;
  const Request: TWsRequest; var Response: TWsResponse);
begin
  Response.Headers.Add('X-Path', Request.Path);
end;

function TWorld.Choose(C: TWsServerConnection; const Offered: TStringArray):
  string;
begin
  Result := '';
  if Offered <> nil then
    Result := Offered[High(Offered)];
end;

function TWorld.CheckPassword(const Username, Password: string): Boolean;
begin
  Result := Username = Password;
end;

procedure TWorld.HandleClient(C: TWsClientConnection);
begin
  C.Send('hi');
  Note(C.Recv);
  if Pos('hi;hi;', Notes) > 0 then
    Connector.Stop;
end;

procedure TWorld.StartServer(const Options: TWsServeOptions;
  const Scheme: string);
begin
  Notes := '';
  Attempts := 0;
  Opened.Clear;
  Server := WebSockets.Serve(@Handle, '127.0.0.1', 0, Options);
  Server.Start;
  Base := Scheme + '://127.0.0.1:' + IntToStr(Server.Address.Port);
end;

procedure TWorld.StopServer;
begin
  Server.Shutdown;
  FreeAndNil(Server);
end;

{ no logs, no proxies, and no pings }
function Plain: TWsConnectOptions;
begin
  Result := WebSockets.ConnectOptions;
  Result.Proxy := '';
  Result.OpenTimeout := 30;
end;

function Open(const Path: string): TWsClientConnection;
begin
  Result := WebSockets.Connect(World.Base + Path, Plain);
end;

{ the next message, or the error }
function Next(C: TWsConnection; Timeout: Double = 30): string;
begin
  try
    Result := C.Recv(Timeout);
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

{ '' or the error of a connection that must not open }
function Fails(const Uri: string; const Options: TWsConnectOptions):
  string;
var
  C: TWsClientConnection;
begin
  Result := '';
  try
    C := WebSockets.Connect(Uri, Options);
    C.Free;
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

{ options with a TLS context, which is not used }
function SslOptions: TWsConnectOptions;
begin
  Result := Plain;
  Pointer(Result.Ssl) := @Result;
end;

function NoDelay(Attempt: Integer): Double;
begin
  Result := 0;
end;

function UnixFails: string;
begin
  Result := '';
  try
    WebSockets.UnixConnect('').Free;
  except
    on E: Exception do
      Result := ErrorText(E);
  end;
end;

{$IFDEF UNIX}
procedure TestUnix;
var
  Folder: string;
  Server: TWsServer;
  C: TWsClientConnection;
begin
  Folder := Tempfile.MkDTemp;
  Server := WebSockets.UnixServe(@World.Handle, Folder + '/s',
    WebSockets.ServeOptions);
  Server.Start;
  C := WebSockets.UnixConnect(Folder + '/s');
  CheckStr('localhost', C.Request.Headers.Get('Host'), 'Host');
  C.Send('unix');
  CheckStr('unix', Next(C), 'a Unix socket');
  C.Close;
  C.Free;
  Server.Free;
  DeleteFile(Folder + '/s');
  RemoveDir(Folder);
end;
{$ENDIF}

procedure TestEcho;
var
  C: TWsClientConnection;
  Big: RawByteString;
  I: Integer;
  M: TWsMessage;
  B: TByteArray;
  Text: string;
  Pong: IWsPong;
  E: Exception;
begin
  C := Open('/echo');
  CheckStr('OPEN', WsProtocol.StateName(C.State), 'open');
  CheckStr('/echo', C.Request.Path, 'request');
  CheckInt(101, C.Response.StatusCode, 'response');
  CheckStr('/echo', C.Response.Headers.Get('X-Path'), 'process_response');
  CheckStr(WsCommon.UserAgent, C.Request.Headers.Get('User-Agent'),
    'User-Agent');
  CheckStr(WsCommon.ServerName, C.Response.Headers.Get('Server'),
    'Server');
  CheckInt(1, Length(C.Protocol.Extensions), 'compression');
  CheckStr('', C.Subprotocol, 'no subprotocol');
  CheckInt(-1, C.CloseCode, 'close_code of an open connection');
  CheckInt(World.Server.Address.Port, C.RemoteAddress.Port,
    'remote_address');
  Check(C.LocalAddress.Port > 0, 'local_address');
  C.Send('hello');
  M := C.RecvMessage;
  Check(M.IsText, 'a text');
  CheckStr('hello', M.Data, 'echo of a text');
  B := nil;
  SetLength(B, 3);
  B[1] := 255;
  C.SendBytes(B);
  M := C.RecvMessage;
  Check(not M.IsText, 'bytes');
  CheckStr('00ff00', Hex(M.Data), 'echo of bytes');
  C.Send('as bytes');
  B := C.RecvBytes;
  CheckInt(8, Length(B), 'recv(decode=False)');
  C.SendBinary('as text');
  CheckStr('as text', C.RecvText, 'recv(decode=True)');
  C.Send('');
  CheckStr('', C.RecvText, 'an empty message');
  { a message with 700,000 bytes that do not get shorter }
  SetLength(Big, 700000);
  RandSeed := 5;
  for I := 1 to Length(Big) do
    Big[I] := Chr(Random(256));
  C.SendBinary(Big);
  Check(C.Recv = Big, 'a big message');
  { in parts }
  C.SendFragments(['a', 'bc', '', 'd']);
  CheckStr('abcd', C.Recv, 'a message in parts');
  C.SendFragments([], True);
  { pings }
  Pong := C.Ping('abc');
  Check(Pong.Wait(30), 'a pong');
  Check(Pong.IsSet, 'the pong is there');
  Check(C.Latency > 0, 'latency');
  Check(C.Ping.Wait(30), 'a ping without data');
  C.Pong('nobody asked');
  E := EPyTimeoutError.Create('');
  Check(WebSockets.IsTransientError(E), 'process_exception: try again');
  E.Free;
  E := EPyRuntimeError.Create('');
  Check(not WebSockets.IsTransientError(E), 'process_exception: raise');
  E.Free;
  { nothing comes }
  Text := Next(C, 0);
  Check(Pos('TimeoutError: timed out in ', Text) = 1, 'no time ' + Text);
  { many }
  for I := 1 to 300 do
    C.Send(IntToStr(I));
  Text := '';
  for I := 1 to 300 do
    if C.Recv <> IntToStr(I) then
      Text := Text + ' ' + IntToStr(I);
  CheckStr('', Text, 'echo of 300 messages');
  C.Close(1000, 'bye');
  CheckStr('CLOSED', WsProtocol.StateName(C.State), 'closed');
  CheckInt(1000, C.CloseCode, 'close_code');
  CheckStr('bye', C.CloseReason, 'close_reason');
  CheckStr('ConnectionClosedOK: sent 1000 (OK) bye; then received 1000 ' +
    '(OK) bye', Next(C), 'recv after close');
  try
    C.Send('x');
    Check(False, 'send after close');
  except
    on E: EWsConnectionClosedOK do
      Check(E.HasSent and E.HasRcvd and (E.Order = coSentThenRcvd),
        'send after close');
  end;
  C.Close;
  Check(not C.Next(M), 'the loop over messages ends');
  Check(C.WaitClosed(0), 'wait_closed');
  C.Free;
end;

procedure TestEnds;
var
  C: TWsClientConnection;
  M: TWsMessage;
  Got: string;
  Options: TWsConnectOptions;
  I: Integer;
begin
  C := Open('/close');
  CheckStr('ConnectionClosedError: received 4000 (private use) gone; ' +
    'then sent 4000 (private use) gone', Next(C), 'the server closes');
  C.Free;
  C := Open('/error');
  CheckStr('ConnectionClosedError: received 1011 (internal error); then ' +
    'sent 1011 (internal error)', Next(C), 'an error in the handler');
  C.Free;
  C := Open('/leave');
  CheckStr('and out', Next(C), 'the last message');
  CheckStr('ConnectionClosedOK: received 1000 (OK); then sent 1000 (OK)',
    Next(C), 'the handler ends');
  C.Free;

  { parts of a text, also with a character in two of them }
  C := Open('/parts');
  C.RecvStreaming;
  Got := '';
  while C.NextFragment(M) do
    Got := Got + M.Data + '|';
  CheckStr('caf||é au ||lait||', Got, 'recv_streaming');
  C.Free;
  C := Open('/parts');
  C.RecvStreaming;
  C.NextFragment(M);
  CheckStr('ConcurrencyError: cannot call recv while another thread is ' +
    'already running recv or recv_streaming', Next(C), 'two readers');
  C.Free;

  { not a text }
  C := Open('/bad-parts');
  try
    C.RecvText;
    Check(False, 'invalid text');
  except
    on E: Exception do
      Check(Pos('ConnectionClosedError: sent 1007 (invalid frame payload ' +
        'data) invalid start byte at position 0; ', ErrorText(E)) = 1,
        'invalid text: ' + ErrorText(E));
  end;
  C.Free;

  { a message that is too big for the server, and for the client }
  C := Open('/echo');
  C.SendBinary(StringOfChar('x', 1100000));
  Got := Next(C);
  Check(Pos('ConnectionClosedError: received 1009 (message too big)', Got) =
    1, 'too big ' + Got);
  C.Free;
  Options := Plain;
  Options.MaxSize := 10;
  C := WebSockets.Connect(World.Base + '/echo', Options);
  C.Send('0123456789A');
  Got := Next(C);
  Check(Pos('ConnectionClosedError: sent 1009 (message too big)', Got) = 1,
    'too big for the client ' + Got);
  C.Free;

  { an error while a message is sent in parts }
  C := Open('/echo');
  World.Attempts := 0;
  try
    C.SendFragments(@World.BadChunks);
    Check(False, 'an iterator with an error');
  except
    on E: Exception do
      CheckStr('RuntimeError: no more', ErrorText(E),
        'an iterator with an error');
  end;
  CheckInt(1011, C.Protocol.CloseSent.Code, 'code after the error');
  CheckStr('error in fragmented message', C.Protocol.CloseSent.Reason,
    'reason after the error');
  C.Free;

  { more messages than the queue holds }
  C := Open('/many');
  C.Send('200');
  I := 0;
  C.WaitClosed(0.05);
  while C.Next(M) do
  begin
    Inc(I);
    if M.Data <> 'message ' + IntToStr(I) then
      Check(False, 'message ' + IntToStr(I));
  end;
  CheckInt(200, I, 'a full queue');
  C.Free;

  C := Open('/ping');
  CheckStr('True', Next(C), 'a ping of the server');
  C.Free;

  { gone without a word }
  C := Open('/wait');
  Check(World.Opened.Wait(30), 'the handler runs');
  World.Notes := '';
  C.Free;
  for I := 1 to 3000 do
    if World.Notes = '' then
      TimeX.PySleep(0.01);
  Check(Pos('ConnectionClosedError: no close frame received or sent',
    World.Notes) = 1, 'a lost connection: ' + World.Notes);
end;

procedure TestHandshakes;
var
  C: TWsClientConnection;
  Options: TWsConnectOptions;
begin
  Options := Plain;
  CheckStr('InvalidStatus: server rejected WebSocket connection: HTTP 404',
    Fails(World.Base + '/missing', Options), 'status 404');
  CheckStr('InvalidStatus: server rejected WebSocket connection: HTTP 200',
    Fails(World.Base + '/health', Options), 'status 200');
  CheckStr('InvalidStatus: server rejected WebSocket connection: HTTP 500',
    Fails(World.Base + '/crash', Options), 'an error in a callback');
  CheckStr('InvalidURI: http://example.com/ isn''t a valid URI: scheme ' +
    'isn''t ws or wss', Fails(World.Base + '/away', Options),
    'a redirect to http');
  CheckStr('SecurityError: more than 10 redirects',
    Fails(World.Base + '/loop', Options), 'too many redirects');
  C := Open('/moved');
  CheckStr('/other?place', C.Request.Path, 'a redirect');
  C.Free;
  CheckStr('ValueError: ssl argument is incompatible with a ws:// URI',
    Fails('ws://h/', SslOptions), 'ssl');
  Options.Proxy := 'socks5://127.0.0.1:1';
  CheckStr('ImportError: connecting through a SOCKS proxy requires ' +
    'python-socks', Fails(World.Base, Options), 'a SOCKS proxy');
  Options := Plain;
  Options.Compression := 'zip';
  CheckStr('ValueError: unsupported compression: zip',
    Fails(World.Base, Options), 'compression');
  Options := Plain;
  Options.Compression := '';
  Options.HasOrigin := True;
  Options.Origin := 'http://origin';
  Options.UserAgentHeader := '';
  Options.AdditionalHeaders.Add('X-More', 'yes');
  SetLength(Options.Subprotocols, 2);
  Options.Subprotocols[0] := 'one';
  Options.Subprotocols[1] := 'two';
  C := WebSockets.Connect(World.Base, Options);
  CheckInt(0, Length(C.Protocol.Extensions), 'no compression');
  CheckStr('two', C.Subprotocol, 'select_subprotocol');
  CheckStr('http://origin', C.Request.Headers.Get('Origin'), 'origin');
  CheckStr('yes', C.Request.Headers.Get('X-More'), 'additional headers');
  Check(not C.Request.Headers.Contains('User-Agent'), 'no User-Agent');
  C.Send('plain');
  CheckStr('plain', Next(C), 'without compression');
  C.Free;
end;

procedure TestProxies;
var
  Proxy: TProxy;
  Options: TWsConnectOptions;
  C: TWsClientConnection;
begin
  Proxy := TProxy.Create('HTTP/1.1 200 OK'#13#10#13#10, True);
  Proxy.Start;
  Options := Plain;
  Options.Proxy := Proxy.Url;
  Options.UserAgentHeader := 'me';
  C := WebSockets.Connect(World.Base + '/echo', Options);
  C.Send('through a proxy');
  CheckStr('through a proxy', Next(C), 'a proxy');
  C.Close;
  C.Free;
  CheckStr(PyStr.Replace('CONNECT @ HTTP/1.1'#13#10'Host: @'#13#10 +
    'User-Agent: me'#13#10'Proxy-Authorization: Basic bWU6c2VjcmV0' +
    #13#10#13#10, '@', Copy(World.Base, 6, 99)), Proxy.Seen,
    'what a proxy gets');
  Proxy.Free;
  Proxy := TProxy.Create('HTTP/1.1 407 No'#13#10#13#10, False);
  Proxy.Start;
  Options.Proxy := Proxy.Url;
  CheckStr('InvalidProxyStatus: proxy rejected connection: HTTP 407',
    Fails(World.Base, Options), 'a proxy that refuses');
  Proxy.Free;
  Proxy := TProxy.Create('SSH'#13#10, False);
  Proxy.Start;
  Options.Proxy := Proxy.Url;
  CheckStr('InvalidProxyMessage: did not receive a valid HTTP response ' +
    'from proxy <- ValueError: invalid HTTP status line: SSH',
    Fails(World.Base, Options), 'no proxy at all');
  Proxy.Free;
end;

procedure TestReconnect;
var
  Options: TWsConnectOptions;
begin
  World.Notes := '';
  World.Attempts := 0;
  Options := Plain;
  Options.ReconnectDelay := @NoDelay;
  World.Connector := TWsConnector.Create(World.Base + '/busy', Options);
  try
    { two answers 503, then two connections }
    World.Connector.RunForever(@World.HandleClient);
    CheckStr('hi;hi;', World.Notes, 'reconnect');
    CheckInt(4, World.Attempts, 'attempts');
  finally
    World.Connector.Free;
  end;
  World.Connector := TWsConnector.Create(World.Base + '/missing', Options);
  try
    World.Connector.RunForever(@World.HandleClient);
    Check(False, 'an error that stays');
  except
    on E: EWsInvalidStatus do
      CheckInt(404, E.Response.StatusCode, 'an error that stays');
  end;
  World.Connector.Free;
end;

procedure TestBroadcast;
var
  C: array[0..9] of TWsClientConnection;
  Held: TWsServerConnectionArray;
  Errors: TStringArray;
  I: Integer;
  Got: string;
begin
  for I := 0 to 9 do
  begin
    C[I] := Open('/echo');
    { now the handler runs }
    C[I].Send('x');
    C[I].Recv;
  end;
  World.Server.Broadcast('to all');
  World.Server.BroadcastBinary(#1#2);
  Got := '';
  for I := 0 to 9 do
    Got := Got + Next(C[I]) + Hex(Next(C[I])) + ' ';
  CheckStr(DupeString('to all0102 ', 10), Got, 'broadcast');
  Held := World.Server.HoldConnections;
  CheckInt(10, Length(Held), 'connections');
  C[0].Close;
  WebSockets.Broadcast([Held[0], Held[1]],
    WebSockets.TextMessage('two'), Errors);
  CheckInt(0, Length(Errors), 'errors of a broadcast');
  World.Server.ReleaseConnections(Held);
  for I := 0 to 9 do
    C[I].Free;
end;

{ one thread receives while another one sends }
procedure TestBothWays(const Kind: string; const Options:
  TWsConnectOptions);
var
  C: TWsClientConnection;
  R: TReceiver;
  I: Integer;
  Text: string;
begin
  C := WebSockets.Connect(World.Base + '/echo', Options);
  R := TReceiver.Create;
  R.Socket := C;
  R.Start;
  Text := DupeString('0123456789', 500);
  for I := 1 to 200 do
    C.Send(Text);
  { everything before the pong has come back }
  C.Send('end');
  while (R.Count < 201) and R.IsAlive do
    TimeX.PySleep(0.005);
  C.Close;
  R.Join;
  CheckStr('', R.Trouble, Kind + ': trouble');
  CheckInt(201, R.Count, Kind + ': messages both ways');
  CheckInt64(1000003, R.Sum, Kind + ': bytes both ways');
  R.Free;
  C.Free;
end;

procedure TestServers;
var
  Options: TWsServeOptions;
  Auth: TWsBasicAuth;
  C: TWsClientConnection;
  Client: TWsConnectOptions;
  I: Integer;
  Base: string;
begin
  { the server closes the connections }
  World.StartServer(WebSockets.ServeOptions);
  C := Open('/wait');
  World.Opened.Wait(30);
  World.StopServer;
  CheckStr('ConnectionClosedOK: received 1001 (going away); then sent ' +
    '1001 (going away)', Next(C), 'shutdown');
  CheckStr('ConnectionClosedOK: sent 1001 (going away); then received ' +
    '1001 (going away);', World.Notes, 'shutdown at the server');
  C.Free;

  { a name and a password }
  Auth := TWsBasicAuth.Create('here', ['ada', 'bob'], ['1', 'zwei']);
  Options := WebSockets.ServeOptions;
  Options.ProcessRequest := @Auth.ProcessRequest;
  World.StartServer(Options);
  Client := Plain;
  Base := '127.0.0.1:' + IntToStr(World.Server.Address.Port) + '/name';
  C := WebSockets.Connect('ws://bob:zwei@' + Base, Client);
  CheckStr('bob', Next(C), 'the name');
  C.Free;
  for I := 1 to 4 do
  begin
    Client := Plain;
    Client.AdditionalHeaders.Clear;
    case I of
      2: Client.AdditionalHeaders.Add('Authorization', 'Digest x');
      3: Client.AdditionalHeaders.Add('Authorization',
        WsCommon.BuildAuthorizationBasic('bob', '1'));
      4: Client.AdditionalHeaders.Add('Authorization',
        WsCommon.BuildAuthorizationBasic('eve', ''));
    end;
    try
      WebSockets.Connect('ws://' + Base, Client).Free;
      Check(False, 'wrong password');
    except
      on E: EWsInvalidStatus do
      begin
        CheckInt(401, E.Response.StatusCode, 'status of a wrong password');
        CheckStr('Basic realm="here", charset="UTF-8"',
          E.Response.Headers.Get('WWW-Authenticate'), 'WWW-Authenticate');
        case I of
          1: CheckStr('Missing credentials'#10, E.Response.Body, 'none');
          2: CheckStr('Unsupported credentials'#10, E.Response.Body, 'bad');
        else
          CheckStr('Invalid credentials'#10, E.Response.Body, 'wrong');
        end;
      end;
    end;
  end;
  World.StopServer;
  Auth.Free;
  Auth := TWsBasicAuth.Create('here', @World.CheckPassword);
  Options.ProcessRequest := @Auth.ProcessRequest;
  World.StartServer(Options);
  C := WebSockets.Connect('ws://x:x@127.0.0.1:' +
    IntToStr(World.Server.Address.Port) + '/name', Plain);
  CheckStr('x', Next(C), 'check_credentials');
  C.Free;
  World.StopServer;
  Auth.Free;

  { origins; pings all the time }
  Options := WebSockets.ServeOptions;
  SetLength(Options.Origins, 1);
  Options.Origins[0] := WsProtocol.OriginText('http://good');
  Options.Connection.PingInterval := 0.001;
  World.StartServer(Options);
  Client := Plain;
  Client.HasOrigin := True;
  Client.Origin := 'http://bad';
  CheckStr('InvalidStatus: server rejected WebSocket connection: HTTP 403',
    Fails(World.Base, Client), 'a wrong origin');
  Client.Origin := 'http://good';
  Client.Connection.PingInterval := 0.001;
  C := WebSockets.Connect(World.Base, Client);
  while C.Latency = 0 do
    TimeX.PySleep(0.001);
  C.Send('good');
  CheckStr('good', Next(C), 'with keepalive');
  C.Close;
  C.Free;
  World.StopServer;

  CheckStr('ValueError: missing path argument', UnixFails, 'no path');
  {$IFDEF UNIX}
  TestUnix;
  {$ENDIF}
  { a server that never served }
  World.Server := WebSockets.Serve(@World.Handle, '127.0.0.1', 0);
  FreeAndNil(World.Server);
end;

procedure TestTls;
var
  Folder: string;
  I: Integer;
  Text: TFileStream;
  Server, Client: TSSLContext;
  Options: TWsServeOptions;
  Connecting: TWsConnectOptions;
  C: TWsClientConnection;
  Got: string;
begin
  if not Ssl.SslAvailable then
    Exit;
  Folder := Tempfile.MkDTemp;
  for I := 0 to High(CERT_FILES) do
    if (CERT_FILES[I].Name = 'keycert3.pem') or
      (CERT_FILES[I].Name = 'pycacert.pem') then
    begin
      Text := TFileStream.Create(Folder + PathDelim + CERT_FILES[I].Name,
        fmCreate);
      Text.WriteBuffer(CERT_FILES[I].Text[1], Length(CERT_FILES[I].Text));
      Text.Free;
    end;
  Server := TSSLContext.Create(PROTOCOL_TLS_SERVER);
  Client := nil;
  try
    Server.LoadCertChain(Folder + PathDelim + 'keycert3.pem');
    Client := Ssl.CreateDefaultContext(PurposeServerAuth,
      Folder + PathDelim + 'pycacert.pem');
    Options := WebSockets.ServeOptions;
    Options.Ssl := Server;
    World.StartServer(Options, 'wss');
    Connecting := Plain;
    Connecting.Ssl := Client;
    Connecting.ServerHostname := 'localhost';
    C := WebSockets.Connect(World.Base + '/echo', Connecting);
    C.Send('secret');
    CheckStr('secret', Next(C), 'TLS');
    C.SendBinary(StringOfChar('x', 300000));
    CheckInt(300000, Length(C.Recv), 'a big message with TLS');
    C.Close(4001, 'done');
    CheckInt(4001, C.CloseCode, 'the end with TLS');
    C.Free;
    TestBothWays('TLS', Connecting);
    C := WebSockets.Connect(World.Base + '/close', Connecting);
    CheckStr('ConnectionClosedError: received 4000 (private use) gone; ' +
      'then sent 4000 (private use) gone', Next(C), 'the server closes');
    C.Free;
    { a certificate that nobody knows }
    Connecting.Ssl := nil;
    Got := Fails(World.Base, Connecting);
    Check(Pos('SSLCertVerificationError', Got) = 1, 'a stranger ' + Got);
    World.StopServer;
  finally
    Client.Free;
    Server.Free;
    for I := 0 to High(CERT_FILES) do
      DeleteFile(Folder + PathDelim + CERT_FILES[I].Name);
    RemoveDir(Folder);
  end;
end;

procedure TestLive;
var
  Options: TWsServeOptions;
begin
  Logging.LogGetLogger('websockets').SetLevel(LOG_CRITICAL);
  World := TWorld.Create;
  Options := WebSockets.ServeOptions;
  Options.ProcessRequest := @World.Requested;
  Options.ProcessResponse := @World.Responded;
  Options.SelectSubprotocol := @World.Choose;
  World.StartServer(Options);
  TestEcho;
  TestEnds;
  TestHandshakes;
  TestProxies;
  TestReconnect;
  TestBroadcast;
  TestBothWays('plain', Plain);
  World.StopServer;
  TestServers;
  TestTls;
  World.Free;
end;

begin
  TestGoldens;
  TestLive;
  Halt(TestFinish);
end.
