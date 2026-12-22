program test_HttpClient;

{ Console test runner for HttpClient. The steps in httpclient_goldens.inc
  talk to the scripted server of ServerKit, as src/httpclient_goldens.py
  did in real CPython 3.12; see there for the verbs. The cases of
  HTTPResponse over a stream, further down, are from CPython 3.12 too,
  probed 2026-12-13 (they were the tests of the Http unit).
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  PyIO, StringX, Math, Ssl, SocketX, TestKit, ServerKit, HttpClient;

{$I httpclient_goldens.inc}

type
  TPrinter = class
    procedure Print(const Line: string);
  end;

var
  Conn: THTTPConnection;
  Resp: THTTPResponse;
  Resps: array of THTTPResponse;
  Files: array of TIOBase;
  Printer: TPrinter;
  Checking, Unverified: TSSLContext;

{ host:port of the server becomes host:<port>, as in the generator }
function Hide(const S: string): string;
const
  HOSTS: array[0..2] of string = ('127.0.0.1:', 'localhost:', '[::1]:');
var
  I, J, P: Integer;
  Key: string;
begin
  Result := S;
  if KitPort <= 0 then
    Exit;
  for I := 0 to High(HOSTS) do
  begin
    Key := HOSTS[I] + IntToStr(KitPort);
    J := 1;
    while True do
    begin
      P := Pos(Key, Copy(Result, J, MaxInt));
      if P = 0 then
        Break;
      P := P + J - 1;
      J := P + Length(Key);
      if (J <= Length(Result)) and (Result[J] in ['0'..'9']) then
        Continue;
      Result := Copy(Result, 1, P - 1) + HOSTS[I] + '<port>' +
        Copy(Result, J, MaxInt);
      J := P + Length(HOSTS[I]) + 6;
    end;
  end;
end;

procedure TPrinter.Print(const Line: string);
begin
  KitPrint(Hide(Line));
end;

function Arg(const S: string): string;
begin
  Result := StringReplace(S, '%P', IntToStr(KitPort), [rfReplaceAll]);
end;

function PortArg(const S: string): Integer;
begin
  if S = '' then
    Result := -1
  else
    Result := StrToInt(Arg(S));
end;

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function OptInt(V: Int64): string;
begin
  if V < 0 then
    Result := 'None'
  else
    Result := IntToStr(V);
end;

function BytesText(const B: TByteArray): string;
var
  S: RawByteString;
begin
  S := '';
  SetLength(S, Length(B));
  if B <> nil then
    Move(B[0], S[1], Length(B));
  Result := PythonReprBytes(S);
end;

function SplitComma(const S: string): TStringArray;
var
  P, J: Integer;
begin
  Result := nil;
  J := 1;
  repeat
    P := Pos(',', Copy(S, J, MaxInt));
    SetLength(Result, Length(Result) + 1);
    if P = 0 then
      Result[High(Result)] := Copy(S, J, MaxInt)
    else
    begin
      Result[High(Result)] := Copy(S, J, P - 1);
      J := J + P;
    end;
  until P = 0;
end;

function Keep(F: TIOBase): TIOBase;
begin
  SetLength(Files, Length(Files) + 1);
  Files[High(Files)] := F;
  Result := F;
end;

function Body(const Spec: string): THTTPBody;
var
  Kind, Text: string;
  Parts: TStringArray;
  B: TByteArray;
begin
  if Spec = '-' then
    Exit(NoBody);
  Kind := Copy(Spec, 1, 2);
  Text := Copy(Spec, 3, MaxInt);
  case Kind of
    'b:': Result := BytesBody(Text);
    's:': Result := TextBody(Text);
    'f:':
      begin
        B := nil;
        SetLength(B, Length(Text));
        if Text <> '' then
          Move(Text[1], B[0], Length(Text));
        Result := FileBody(TBinaryIOBase(Keep(TBytesIO.Create(B))));
      end;
    't:': Result := TextFileBody(TTextIOBase(Keep(TStringIO.Create(Text))));
    'l:':
      begin
        if Text = '' then
          Parts := nil
        else
          Parts := SplitComma(Text);
        Result := ChunksBody(Parts);
      end;
  else
    raise Exception.Create('body ' + Spec);
  end;
end;

function Value(const Spec: string): THTTPValue;
var
  Kind, Text: string;
begin
  Kind := Copy(Spec, 1, 2);
  Text := Copy(Spec, 3, MaxInt);
  case Kind of
    's:': Result := HText(Text);
    'b:': Result := HBytes(Text);
    'i:': Result := HInt(StrToInt64(Text));
  else
    raise Exception.Create('value ' + Spec);
  end;
end;

function Summary(R: THTTPResponse): string;
begin
  Result := Format('%d %s %d close=%s chunked=%s length=%s',
    [R.Status, PythonReprStr(R.Reason), R.Version, BoolText(R.WillClose),
    BoolText(R.Chunked), OptInt(R.Length)]);
end;

function StrList(const A: TStringArray): string;
begin
  Result := KitStrList(A);
end;

function ItemsText(M: THTTPMessage): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to M.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(M.NameAt(I)) + ', ' +
      PythonReprStr(M.ValueAt(I)) + ')';
  end;
  Result := Result + ']';
end;

function ByteLines(const L: TBytesList): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + BytesText(L[I]);
  end;
  Result := Result + ']';
end;

function Made: string;
begin
  if (KitPort > 0) and (Conn.Port = KitPort) then
    Result := PythonReprStr(Conn.Host) + ' <port>'
  else
    Result := PythonReprStr(Conn.Host) + ' ' + IntToStr(Conn.Port);
end;

procedure DropAll;
var
  I: Integer;
  C: THTTPConnection;
begin
  try
    for I := 0 to High(Resps) do
      try
        Resps[I].Close;
      finally
        Resps[I].Free;
      end;
  finally
    Resps := nil;
    Resp := nil;
    C := Conn;
    Conn := nil;
    try
      if C <> nil then
        C.Close;
    finally
      C.Free;
    end;
  end;
end;

procedure Request(const A: TStringArray; Chunked: Boolean);
var
  Hs: array of THTTPHeader;
  I, P: Integer;
  H, Spec: string;
begin
  Hs := nil;
  for I := 3 to High(A) do
  begin
    H := Copy(A[I], 3, MaxInt);
    P := Pos(':', H);
    SetLength(Hs, Length(Hs) + 1);
    Hs[High(Hs)] := Header(Copy(H, 1, P - 1),
      Value(Copy(A[I], 1, 2) + Copy(H, P + 1, MaxInt)));
  end;
  Spec := KitArg(A, 2, '-');
  Conn.Request(A[0], Arg(A[1]), Body(Spec), Hs, Chunked);
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Ctx: TSSLContext;
  Vals: array of THTTPValue;
  Hs: array of THTTPHeader;
  I, P: Integer;
  B: TByteArray;
  N: SizeInt;
  M: THTTPMessage;
  Fp: TBytesIO;
  Raw: string;
begin
  Result := '';
  case Verb of
    '':
      DropAll;
    'conn':
      begin
        Conn := THTTPConnection.Create(Arg(KitArg(A, 0)), PortArg(KitArg(A, 1)),
          StrToFloatDef(KitArg(A, 2), TimeoutDefault),
          StrToIntDef(KitArg(A, 3), 8192));
        Conn.OnDebug := @Printer.Print;
        Result := Made;
      end;
    'https':
      begin
        case KitArg(A, 2) of
          'check': Ctx := Checking;
          'none': Ctx := Unverified;
        else
          Ctx := nil;
        end;
        Conn := THTTPSConnection.Create(Arg(A[0]), PortArg(KitArg(A, 1)),
          20, Ctx);
        Conn.OnDebug := @Printer.Print;
        Result := Made;
      end;
    'debug':
      Conn.SetDebuglevel(StrToInt(A[0]));
    'vsn':
      begin
        Conn.HttpVsn := StrToInt(A[0]);
        Conn.HttpVsnStr := 'HTTP/' + A[0][1] + '.' + A[0][2];
      end;
    'autoopen':
      Conn.AutoOpen := A[0] <> '0';
    'tunnel':
      begin
        Hs := nil;
        for I := 2 to High(A) do
        begin
          P := Pos(':', A[I]);
          SetLength(Hs, Length(Hs) + 1);
          Hs[High(Hs)] := Header(Copy(A[I], 1, P - 1),
            Copy(A[I], P + 1, MaxInt));
        end;
        Conn.SetTunnel(Arg(A[0]), PortArg(KitArg(A, 1)), Hs);
        Result := '(' + PythonReprStr(Conn.TunnelHost) + ', ' +
          IntToStr(Conn.TunnelPort) + ')';
      end;
    'proxyheaders':
      begin
        M := Conn.GetProxyResponseHeaders;
        if M = nil then
          Result := 'None'
        else
          try
            Result := ItemsText(M);
          finally
            M.Free;
          end;
      end;
    'connect':
      Conn.Connect;
    'close':
      begin
        Conn.Close;
        if Conn.Sock = nil then
          Result := 'None'
        else
          Result := 'socket';
      end;
    'state':
      Result := Conn.State;
    'request':
      Request(A, False);
    'requestc':
      Request(A, True);
    'putrequest':
      Conn.PutRequest(A[0], Arg(A[1]), KitArg(A, 2) <> '',
        KitArg(A, 3) <> '');
    'putheader':
      begin
        Vals := nil;
        SetLength(Vals, Length(A) - 1);
        for I := 1 to High(A) do
          Vals[I - 1] := Value(A[I]);
        Conn.PutHeader(Value(A[0]), Vals);
      end;
    'endheaders':
      Conn.EndHeaders(Body(KitArg(A, 0, '-')), KitArg(A, 1) <> '');
    'send':
      Conn.Send(Body(A[0]));
    'getresponse':
      begin
        Resp := Conn.GetResponse;
        SetLength(Resps, Length(Resps) + 1);
        Resps[High(Resps)] := Resp;
        Result := Summary(Resp);
      end;
    'status':
      Result := Summary(Resp);
    'read':
      if A = nil then
        Result := BytesText(Resp.Read)
      else
        Result := BytesText(Resp.Read(StrToInt64(A[0])));
    'readlen':
      begin
        if A = nil then
          B := Resp.Read
        else
          B := Resp.Read(StrToInt64(A[0]));
        Result := IntToStr(Length(B)) + ' ' +
          BytesText(Copy(B, Max(0, Length(B) - 20), 20));
      end;
    'read1':
      Result := BytesText(Resp.Read1(StrToInt64(KitArg(A, 0, '-1'))));
    'readinto', 'readinto1':
      begin
        B := nil;
        SetLength(B, StrToInt(A[0]));
        if Verb = 'readinto' then
          N := Resp.ReadInto(PByte(B), Length(B))
        else
          N := Resp.ReadInto1(PByte(B), Length(B));
        SetLength(B, N);
        Result := IntToStr(N) + ' ' + BytesText(B);
      end;
    'peek':
      begin
        B := Resp.Peek(StrToInt64(A[0]));
        if Length(B) > StrToInt(A[0]) then
          SetLength(B, StrToInt(A[0]));
        Result := BytesText(B);
      end;
    'readline':
      Result := BytesText(Resp.ReadLine(StrToInt64(KitArg(A, 0, '-1'))));
    'readlines':
      Result := ByteLines(Resp.ReadLines(StrToInt64(KitArg(A, 0, '-1'))));
    'lines':
      Result := ByteLines(Resp.ReadLines);
    'getheader':
      if Length(A) > 1 then
        Result := PythonReprStr(Resp.GetHeader(A[0], A[1]))
      else if Resp.TryGetHeader(A[0], Raw) then
        Result := PythonReprStr(Raw)
      else
        Result := 'None';
    'getheaders':
      Result := ItemsText(Resp.Headers);
    'msg':
      begin
        M := Resp.Msg;
        case A[0] of
          'get':
            if M.TryGet(A[1], Raw) then
              Result := PythonReprStr(Raw)
            else
              Result := 'None';
          'all':
            if M.GetAll(A[1]) = nil then
              Result := 'None'
            else
              Result := StrList(M.GetAll(A[1]));
          'in': Result := BoolText(M.Contains(A[1]));
          'keys': Result := StrList(M.Keys);
          'len': Result := IntToStr(M.Count);
          'match': Result := StrList(M.GetAllMatchingHeaders(A[1]));
        end;
      end;
    'rclose':
      begin
        Resp.Close;
        Result := BoolText(Resp.Closed) + ' ' + BoolText(Resp.IsClosed);
      end;
    'isclosed':
      Result := BoolText(Resp.Closed) + ' ' + BoolText(Resp.IsClosed);
    'flush':
      Resp.Flush;
    'info':
      Result := Format('%d %d %s', [Resp.GetCode, Resp.Code,
        BoolText(Resp.Info = Resp.Headers)]);
    'geturl':
      Result := Resp.Url;
    'parse':
      begin
        Raw := KitArg(A, 0);
        B := nil;
        SetLength(B, Length(Raw));
        if Raw <> '' then
          Move(Raw[1], B[0], Length(Raw));
        Fp := TBytesIO.Create(B);
        try
          M := ParseHeaders(Fp);
          try
            if M.UnixFrom = '' then
              Raw := 'None'
            else
              Raw := PythonReprStr(M.UnixFrom);
            Result := ItemsText(M) + ' ' + Raw + ' ' + BytesText(Fp.Read);
          finally
            M.Free;
          end;
        finally
          Fp.Free;
        end;
      end;
  else
    Result := 'unknown verb ' + Verb;
  end;
  Result := Hide(Result);
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := Copy(E.ClassName, 8, 100) + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
  if E is EHTTPIncompleteRead then
    if Length(EHTTPIncompleteRead(E).Partial) > 100 then
      Result := Result + Format(' partial=<%d bytes>',
        [Length(EHTTPIncompleteRead(E).Partial)])
    else
      Result := Result + ' partial=' +
        BytesText(EHTTPIncompleteRead(E).Partial);
  Result := Hide(Result);
end;

procedure FreeFiles;
var
  I: Integer;
begin
  for I := 0 to High(Files) do
    Files[I].Free;
  Files := nil;
end;

function Step(const Verb: string; const A: TStringArray): string;
begin
  try
    Result := Handle(Verb, A);
  finally
    FreeFiles;
  end;
end;

{ ---- HTTPResponse over a stream ---- }

function HexOf(const B: TByteArray): string;
const
  H: string = '0123456789abcdef';
var
  J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;

function BoolS(B: Boolean): string;
begin
  if B then Result := '1' else Result := '0';
end;

function ErrSummary(E: Exception): string;
begin
  if E is EHTTPIncompleteRead then
    Result := 'ERR IncompleteRead partial=' +
      HexOf(EHTTPIncompleteRead(E).Partial) +
      ' expected=' + IntToStr(EHTTPIncompleteRead(E).Expected) +
      ' repr=' + E.Message
  else if E is ERemoteDisconnected then
    Result := 'ERR RemoteDisconnected line=' +
      PythonReprStr(ERemoteDisconnected(E).Line) +
      ' msg=' + PythonReprStr(E.Message)
  else if E is EHTTPBadStatusLine then
    Result := 'ERR BadStatusLine line=' +
      PythonReprStr(EHTTPBadStatusLine(E).Line) +
      ' msg=' + PythonReprStr(E.Message)
  else if E is EHTTPLineTooLong then
    Result := 'ERR LineTooLong ' + E.Message
  else if E is EHTTPUnknownProtocol then
    Result := 'ERR UnknownProtocol ' + E.Message +
      ' ver=' + EHTTPUnknownProtocol(E).Version
  else if E is EHTTPException then
    Result := 'ERR HTTPException ' + E.Message
  else
    Result := 'ERR Other ' + E.ClassName + ' ' + E.Message;
end;

function RunResp(const Raw: string; const Method: string;
  const StepsSpec: string): string;
var
  Sock: TStreamSocket;
  R: THttpResponse;
  Toks, Names, Values: TStringArray;
  Steps: string;
  Buf: TByteArray;
  I, NN: Integer;
  Acc, Hdrs: string;
begin
  Sock := TStreamSocket.Create(TStringStream.Create(Raw));
  R := nil;
  try
    try
      R := THTTPResponse.Create(Sock, 0, Method);
      R.Url := 'http://x/';
      R.BeginResponse;
      Result := 'OK ver=' + IntToStr(R.Version) + ' st=' +
        IntToStr(R.Status) + ' rsn=' + R.Reason + ' len=' +
        IntToStr(R.Length) + ' known=' + BoolS(R.Length >= 0) +
        ' chk=' + BoolS(R.Chunked) + ' wc=' + BoolS(R.WillClose);
      R.GetHeaderList(Names, Values);
      Hdrs := '';
      for I := 0 to High(Names) do
      begin
        if I > 0 then
          Hdrs := Hdrs + '||';
        Hdrs := Hdrs + Names[I] + ': ' + Values[I];
      end;
      Result := Result + ' hdrs=[' + Hdrs + '] gh=' +
        R.GetHeader('x-a', 'None') + ' ghd=' +
        R.GetHeader('x-missing', 'DEF') + ' body=';
      Toks := SplitComma(StepsSpec);
      Steps := '';
      for I := 0 to High(Toks) do
      begin
        if I > 0 then
          Steps := Steps + '/';
        if Toks[I] = 'all' then
          Steps := Steps + HexOf(R.Read)
        else if Toks[I] = 'line' then
          Steps := Steps + HexOf(R.ReadLine(-1))
        else if Toks[I] = 'r1' then
          Steps := Steps + HexOf(R.Read1(-1))
        else if Toks[I] = 'into3' then
        begin
          Acc := '';
          repeat
            Buf := nil;
            SetLength(Buf, 3);
            NN := R.ReadInto(PByte(Buf), 3);
            if Acc <> '' then
              Acc := Acc + '/';
            Acc := Acc + IntToStr(NN) + ':' + HexOf(Copy(Buf, 0, NN));
          until NN = 0;
          Steps := Steps + Acc;
        end
        else
          Steps := Steps + HexOf(R.Read(StrToInt64(Toks[I])));
      end;
      Result := Result + Steps + ' closed=' + BoolS(R.IsClosed);
    except
      on E: Exception do
        Result := ErrSummary(E);
    end;
  finally
    R.Free;
    Sock.Close;
    Sock.Release;
  end;
end;

procedure RunStreamCases;
begin
  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'helloEXTRA', '', 'all'), 'resp case 1');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 2');
  CheckStr('OK ver=10 st=404 rsn=Not Found len=-1 known=0 chk=0 wc=1 hdrs=[] gh=None ghd=DEF body=626f647921 closed=1', RunResp('HTTP/1.0 404 Not Found' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'body!', '', 'all'), 'resp case 3');
  CheckStr('OK ver=11 st=204 rsn=No Content len=0 known=1 chk=0 wc=0 hdrs=[Content-Length: 9] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 204 No Content' + Chr(13) + '' + Chr(10) + 'Content-Length: 9' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '123456789', '', 'all'), 'resp case 4');
  CheckStr('ERR IncompleteRead partial=6162 expected=1 repr=IncompleteRead(2 bytes read, 1 more expected)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 3' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'ab', '', 'all'), 'resp case 5');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', 'HEAD', 'all'), 'resp case 6');
  CheckStr('ERR RemoteDisconnected line="''''" msg=''Remote end closed connection without response''', RunResp('', '', 'all'), 'resp case 7');
  CheckStr('ERR BadStatusLine line=''GARBAGE' + Chr(92) + 'r' + Chr(92) + 'n'' msg=''GARBAGE' + Chr(92) + 'r' + Chr(92) + 'n''', RunResp('GARBAGE' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 8');
  CheckStr('ERR UnknownProtocol HTTP/2.0 ver=HTTP/2.0', RunResp('HTTP/2.0 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 9');
  CheckStr('OK ver=11 st=200 rsn=OK len=2 known=1 chk=0 wc=0 hdrs=[Content-Length: 2] gh=None ghd=DEF body=6869 closed=1', RunResp('HTTP/1.1 100 Continue' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 2' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hi', '', 'all'), 'resp case 10');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=68656c6c6f627965 closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5;ext=1' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'bye' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + 'X-Trailer: v' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 11');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=0 wc=1 hdrs=[] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'BadHeaderLine' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'all'), 'resp case 12');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[X-A: 1||X-A: 2||Content-Length: 0] gh=1, 2 ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'X-A: 1' + Chr(13) + '' + Chr(10) + 'X-A: 2' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 13');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=0 wc=1 hdrs=[Content-Length: abc] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: abc' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'all'), 'resp case 14');
  CheckStr('ERR IncompleteRead partial= expected=-1 repr=IncompleteRead(0 bytes read)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5' + Chr(13) + '' + Chr(10) + 'hel', '', 'all'), 'resp case 15');
  CheckStr('ERR IncompleteRead partial= expected=-1 repr=IncompleteRead(0 bytes read)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'ZZ' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 16');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[X-Fold: one' + Chr(13) + '' + Chr(10) + '' + Chr(9) + 'two||Content-Length: 0] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'X-Fold: one' + Chr(13) + '' + Chr(10) + '' + Chr(9) + 'two' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 17');
  CheckStr('OK ver=11 st=200 rsn=OK len=10 known=1 chk=0 wc=0 hdrs=[Content-Length: 10] gh=None ghd=DEF body=303132/33343536/373839/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 10' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '0123456789', '', '3,4,all,1'), 'resp case 18');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=6162/6364/65/66/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'abc' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'def' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', '2,2,1,1,all'), 'resp case 19');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=3:616263/3:646566/1:67/0: closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '7' + Chr(13) + '' + Chr(10) + 'abcdefg' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'into3'), 'resp case 20');
  CheckStr('OK ver=11 st=200 rsn=OK len=12 known=1 chk=0 wc=0 hdrs=[Content-Length: 12] gh=None ghd=DEF body=6c696e65310a/6c696e65320a/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 12' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'line1' + Chr(10) + 'line2' + Chr(10) + 'rest', '', 'line,line,all'), 'resp case 21');
  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body=68656c6c6f/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'r1,r1'), 'resp case 22');
  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5||X-A: z] gh=z ghd=DEF body=/6865/6c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + 'X-A: z' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', '0,2,all'), 'resp case 23');
  CheckStr('OK ver=11 st=301 rsn=Moved len=0 known=1 chk=0 wc=0 hdrs=[Location: /x||Content-Length: 0] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 301 Moved' + Chr(13) + '' + Chr(10) + 'Location: /x' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 24');
end;

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  Printer := TPrinter.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Unverified := CreateUnverifiedContext;
  RunStreamCases;
  KitRun(STEPS, @Step, @ErrorText);
  Unverified.Free;
  Checking.Free;
  Printer.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
