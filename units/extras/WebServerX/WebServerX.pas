unit WebServerX;

{ WebServerX - a small Flask-style web server (original
  design, units/extras).

  Routes are patterns like '/users/<int:uid>' or
  '/files/<path:name>'; handlers receive a TWebRequest and
  return a TWebResponse. Each accepted connection runs on
  its own thread; requests on a connection are handled
  sequentially with 'Connection: close' responses (no
  keep-alive reuse). Unmatched paths get a plain-text 404;
  a path matching another method gets 405 with an Allow
  header; handler exceptions become 500s. Stop() joins the
  accept loop only; in-flight handlers finish on their own
  threads (callers should quiesce traffic before Stop). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, UrlParser, Json, RequestsX;

type
  EWebServerError = class(Exception);

  TWebRequest = class
  public
    Method: string;
    Path: string;
    QueryNames: TStringArray;
    QueryValues: TStringArray;
    ParamNames: TStringArray;
    ParamValues: TStringArray;
    Headers: TCaseInsensitiveDict;
    Body: TByteArray;
    ContentType: string;
    JsonValue: TJsonValue;
    HasJson: Boolean;
    function Param(const Name: string;
      const Default: string = ''): string;
    function ParamInt(const Name: string;
      const Default: Int64 = 0): Int64;
    function QueryGet(const Name: string;
      const Default: string = ''): string;
    function HeaderGet(const Name: string;
      const Default: string = ''): string;
    function BodyText: string;
  end;

  TWebResponse = class
  public
    StatusCode: Integer;
    Body: TByteArray;
    ContentType: string;
    ExtraHeaders: TCaseInsensitiveDict;
    constructor Create;
    destructor Destroy; override;
    procedure SetHeader(const Name, Value: string);
  end;

  TWebHandler = function(Req: TWebRequest): TWebResponse;

  TWebServer = class;

  TRoute = record
    Method: string;
    Pattern: string;
    Handler: TWebHandler;
  end;

  TConnThread = class(TThread)
  private
    FServer: TWebServer;
    FFd: Integer;
  public
    constructor Create(Server: TWebServer; Fd: Integer);
    procedure Execute; override;
  end;

  TWebServer = class
  private
    FRoutes: array of TRoute;
    FListenFd: Integer;
    FPort: Integer;
    FRunning: Boolean;
    FThread: TThread;
    FHost: string;
    procedure AcceptLoop;
    procedure HandleConnection(Fd: Integer);
    function RouteDispatch(Req: TWebRequest;
      const PathOnly: string;
      out AllowMethods: string): TWebResponse;
    function FindRoute(const Method, PathOnly: string;
      out Params: TStringArray;
      out ParamVals: TStringArray): TWebHandler;
  public
    constructor Create(const Host: string = '127.0.0.1');
    destructor Destroy; override;
    procedure Route(const Method, Pattern: string;
      Handler: TWebHandler);
    procedure Get(const Pattern: string; Handler: TWebHandler);
    procedure Post(const Pattern: string; Handler: TWebHandler);
    procedure Put(const Pattern: string; Handler: TWebHandler);
    procedure Delete(const Pattern: string; Handler: TWebHandler);
    procedure Patch(const Pattern: string; Handler: TWebHandler);
    procedure Start(Port: Integer = 0);
    procedure Stop;
    function Port: Integer;
    function BaseUrl: string;
    function IsRunning: Boolean;
  end;

function TextResponse(const S: string;
  StatusCode: Integer = 200): TWebResponse;
function JsonResponse(const JsonText: string;
  StatusCode: Integer = 200): TWebResponse;
function JsonValueResponse(const V: TJsonValue;
  StatusCode: Integer = 200): TWebResponse;
function BytesResponse(const Data: TByteArray;
  const ContentType: string = 'application/octet-stream';
  StatusCode: Integer = 200): TWebResponse;
function RedirectResponse(const Location: string;
  StatusCode: Integer = 302): TWebResponse;

implementation

uses
  BaseUnix, Sockets;

function StrBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function BytesStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function ReasonPhrase(Code: Integer): string;
begin
  case Code of
    200: Result := 'OK';
    201: Result := 'Created';
    204: Result := 'No Content';
    301: Result := 'Moved Permanently';
    302: Result := 'Found';
    303: Result := 'See Other';
    304: Result := 'Not Modified';
    307: Result := 'Temporary Redirect';
    308: Result := 'Permanent Redirect';
    400: Result := 'Bad Request';
    401: Result := 'Unauthorized';
    403: Result := 'Forbidden';
    404: Result := 'Not Found';
    405: Result := 'Method Not Allowed';
    500: Result := 'Internal Server Error';
  else
    Result := 'Status';
  end;
end;

{ ---- request accessors ---- }

function TWebRequest.Param(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
begin
  Result := Default;
  for I := 0 to High(ParamNames) do
    if ParamNames[I] = Name then
      Exit(ParamValues[I]);
end;

function TWebRequest.ParamInt(const Name: string;
  const Default: Int64 = 0): Int64;
var
  S: string;
begin
  S := Param(Name);
  if S = '' then
    Result := Default
  else
    Result := StrToInt64Def(S, Default);
end;

function TWebRequest.QueryGet(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
begin
  Result := Default;
  for I := 0 to High(QueryNames) do
    if QueryNames[I] = Name then
      Exit(QueryValues[I]);
end;

function TWebRequest.HeaderGet(const Name: string;
  const Default: string = ''): string;
begin
  Result := CIDGet(Headers, Name, Default);
end;

function TWebRequest.BodyText: string;
begin
  Result := BytesStr(Body);
end;

{ ---- response ---- }

constructor TWebResponse.Create;
begin
  inherited Create;
  StatusCode := 200;
  Body := nil;
  ContentType := 'text/plain; charset=utf-8';
  ExtraHeaders := CIDNew;
end;

destructor TWebResponse.Destroy;
begin
  inherited Destroy;
end;

procedure TWebResponse.SetHeader(const Name, Value: string);
begin
  CIDSet(ExtraHeaders, Name, Value);
end;

function TextResponse(const S: string;
  StatusCode: Integer = 200): TWebResponse;
begin
  Result := TWebResponse.Create;
  Result.StatusCode := StatusCode;
  Result.Body := StrBytes(S);
  Result.ContentType := 'text/plain; charset=utf-8';
end;

function JsonResponse(const JsonText: string;
  StatusCode: Integer = 200): TWebResponse;
begin
  Result := TWebResponse.Create;
  Result.StatusCode := StatusCode;
  Result.Body := StrBytes(JsonText);
  Result.ContentType := 'application/json';
end;

function JsonValueResponse(const V: TJsonValue;
  StatusCode: Integer = 200): TWebResponse;
begin
  Result := JsonResponse(JsonDump(V), StatusCode);
end;

function BytesResponse(const Data: TByteArray;
  const ContentType: string = 'application/octet-stream';
  StatusCode: Integer = 200): TWebResponse;
var
  I: Integer;
begin
  Result := TWebResponse.Create;
  Result.StatusCode := StatusCode;
  Result.ContentType := ContentType;
  SetLength(Result.Body, Length(Data));
  for I := 0 to High(Data) do
    Result.Body[I] := Data[I];
end;

function RedirectResponse(const Location: string;
  StatusCode: Integer = 302): TWebResponse;
begin
  Result := TextResponse('', StatusCode);
  Result.SetHeader('Location', Location);
end;

{ ---- routing ---- }

function SplitPath(const S: string;
  out Segs: TStringArray): Boolean;
var
  I, StartPos: Integer;
begin
  Segs := nil;
  StartPos := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = '/') then
    begin
      SetLength(Segs, Length(Segs) + 1);
      Segs[High(Segs)] := Copy(S, StartPos, I - StartPos);
      StartPos := I + 1;
    end;
  end;
  Result := True;
end;

function IsAllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '9') then
      Exit(False);
end;

function MatchPattern(const Pattern, Path: string;
  out ParamNames, ParamValues: TStringArray): Boolean;
var
  PSegs, OSegs: TStringArray;
  I, PI, OI: Integer;
  Seg, Conv, PName, Rest: string;
  ColonPos: Integer;
begin
  Result := False;
  ParamNames := nil;
  ParamValues := nil;
  SplitPath(Pattern, PSegs);
  SplitPath(Path, OSegs);
  PI := 0;
  OI := 0;
  while PI <= High(PSegs) do
  begin
    Seg := PSegs[PI];
    if (Length(Seg) >= 2) and (Seg[1] = '<') and
      (Seg[Length(Seg)] = '>') then
    begin
      Conv := 'str';
      PName := Copy(Seg, 2, Length(Seg) - 2);
      ColonPos := Pos(':', PName);
      if ColonPos > 0 then
      begin
        Conv := Copy(PName, 1, ColonPos - 1);
        PName := Copy(PName, ColonPos + 1,
          Length(PName) - ColonPos);
      end;
      if Conv = 'path' then
      begin
        { rest of the path, joined with '/' }
        Rest := '';
        while OI <= High(OSegs) do
        begin
          if OI > 0 then
            Rest := Rest + '/';
          { reconstruct: segments were split on '/', first
            segment is before the leading slash; joining from
            current OI needs care for the leading empty seg }
          Rest := Rest + OSegs[OI];
          Inc(OI);
        end;
        { Rest currently starts with '/' when OI began at seg 1 }
        if (Length(Rest) > 0) and (Rest[1] = '/') then
          Delete(Rest, 1, 1);
        SetLength(ParamNames, Length(ParamNames) + 1);
        SetLength(ParamValues, Length(ParamValues) + 1);
        ParamNames[High(ParamNames)] := PName;
        ParamValues[High(ParamValues)] :=
          UrlParser.Unquote(Rest);
        Inc(PI);
        Exit(True);
      end;
      if OI > High(OSegs) then
        Exit(False);
      if Conv = 'int' then
      begin
        if not IsAllDigits(OSegs[OI]) then
          Exit(False);
      end
      else if OSegs[OI] = '' then
        Exit(False);
      SetLength(ParamNames, Length(ParamNames) + 1);
      SetLength(ParamValues, Length(ParamValues) + 1);
      ParamNames[High(ParamNames)] := PName;
      ParamValues[High(ParamValues)] :=
        UrlParser.Unquote(OSegs[OI]);
      Inc(PI);
      Inc(OI);
      Continue;
    end;
    if OI > High(OSegs) then
      Exit(False);
    if Seg <> OSegs[OI] then
      Exit(False);
    Inc(PI);
    Inc(OI);
  end;
  Result := OI > High(OSegs);
end;

constructor TWebServer.Create(const Host: string = '127.0.0.1');
begin
  inherited Create;
  FHost := Host;
  FRoutes := nil;
  FListenFd := -1;
  FPort := 0;
  FRunning := False;
  FThread := nil;
end;

destructor TWebServer.Destroy;
begin
  try
    Stop;
  except
    on E: Exception do
      ;
  end;
  inherited Destroy;
end;

procedure TWebServer.Route(const Method, Pattern: string;
  Handler: TWebHandler);
begin
  SetLength(FRoutes, Length(FRoutes) + 1);
  FRoutes[High(FRoutes)].Method := UpperCase(Method);
  FRoutes[High(FRoutes)].Pattern := Pattern;
  FRoutes[High(FRoutes)].Handler := Handler;
end;

procedure TWebServer.Get(const Pattern: string;
  Handler: TWebHandler);
begin
  Route('GET', Pattern, Handler);
end;

procedure TWebServer.Post(const Pattern: string;
  Handler: TWebHandler);
begin
  Route('POST', Pattern, Handler);
end;

procedure TWebServer.Put(const Pattern: string;
  Handler: TWebHandler);
begin
  Route('PUT', Pattern, Handler);
end;

procedure TWebServer.Delete(const Pattern: string;
  Handler: TWebHandler);
begin
  Route('DELETE', Pattern, Handler);
end;

procedure TWebServer.Patch(const Pattern: string;
  Handler: TWebHandler);
begin
  Route('PATCH', Pattern, Handler);
end;

function TWebServer.IsRunning: Boolean;
begin
  Result := FRunning;
end;

function TWebServer.Port: Integer;
begin
  Result := FPort;
end;

function TWebServer.BaseUrl: string;
begin
  Result := 'http://' + FHost + ':' + IntToStr(FPort);
end;

type
  TAcceptThread = class(TThread)
  private
    FServer: TWebServer;
  public
    constructor Create(Server: TWebServer);
    procedure Execute; override;
  end;

constructor TAcceptThread.Create(Server: TWebServer);
begin
  inherited Create(False);
  FServer := Server;
  FreeOnTerminate := False;
end;

procedure TAcceptThread.Execute;
begin
  FServer.AcceptLoop;
end;

{ ---- connection handling ---- }

type
  TConnReader = record
    Fd: Integer;
    Buf: TByteArray;
    Eof: Boolean;
  end;

function ConnFill(var R: TConnReader): Boolean;
var
  Chunk: array[0..8191] of Byte;
  N: SizeInt;
begin
  Result := False;
  if R.Eof then
    Exit;
  N := fpRecv(R.Fd, @Chunk[0], SizeOf(Chunk), 0);
  if N <= 0 then
  begin
    R.Eof := True;
    Exit;
  end;
  SetLength(R.Buf, Length(R.Buf) + N);
  Move(Chunk[0], R.Buf[Length(R.Buf) - N], N);
  Result := True;
end;

function ConnReadLine(var R: TConnReader;
  out Line: string): Boolean;
var
  I, Take: Integer;
begin
  Result := False;
  Line := '';
  while True do
  begin
    for I := 0 to High(R.Buf) do
      if R.Buf[I] = 10 then
      begin
        Take := I;
        if (Take > 0) and (R.Buf[Take - 1] = 13) then
          Dec(Take);
        SetLength(Line, Take);
        if Take > 0 then
          Move(R.Buf[0], Line[1], Take);
        Delete(R.Buf, 0, I + 1);
        Exit(True);
      end;
    if not ConnFill(R) then
    begin
      if Length(R.Buf) = 0 then
        Exit(False);
      SetLength(Line, Length(R.Buf));
      Move(R.Buf[0], Line[1], Length(R.Buf));
      R.Buf := nil;
      Exit(True);
    end;
  end;
end;

function ConnReadExact(var R: TConnReader;
  Count: Integer): TByteArray;
var
  Take: Integer;
begin
  Result := nil;
  while Length(Result) < Count do
  begin
    if Length(R.Buf) = 0 then
    begin
      if not ConnFill(R) then
        Break;
    end;
    Take := Length(R.Buf);
    if Take > Count - Length(Result) then
      Take := Count - Length(Result);
    SetLength(Result, Length(Result) + Take);
    Move(R.Buf[0], Result[Length(Result) - Take], Take);
    Delete(R.Buf, 0, Take);
  end;
end;

procedure ConnSendAll(Fd: Integer; const Data: TByteArray);
var
  Off: SizeInt;
  N: SizeInt;
begin
  Off := 0;
  while Off < Length(Data) do
  begin
    N := fpSend(Fd, @Data[Off], Length(Data) - Off, 0);
    if N <= 0 then
      Break;
    Inc(Off, N);
  end;
end;

function TWebServer.FindRoute(const Method, PathOnly: string;
  out Params: TStringArray;
  out ParamVals: TStringArray): TWebHandler;
var
  I: Integer;
  PN, PV: TStringArray;
begin
  Result := nil;
  Params := nil;
  ParamVals := nil;
  for I := 0 to High(FRoutes) do
  begin
    if FRoutes[I].Method = Method then
    begin
      if MatchPattern(FRoutes[I].Pattern, PathOnly, PN, PV) then
      begin
        Params := PN;
        ParamVals := PV;
        Exit(FRoutes[I].Handler);
      end;
    end;
  end;
end;

function TWebServer.RouteDispatch(Req: TWebRequest;
  const PathOnly: string;
  out AllowMethods: string): TWebResponse;
var
  PN, PV: TStringArray;
  H: TWebHandler;
  I: Integer;
  FoundPath: Boolean;
begin
  Result := nil;
  AllowMethods := '';
  FoundPath := False;
  H := FindRoute(Req.Method, PathOnly, PN, PV);
  if Assigned(H) then
  begin
    Req.ParamNames := PN;
    Req.ParamValues := PV;
    Result := H(Req);
    Exit;
  end;
  for I := 0 to High(FRoutes) do
    if MatchPattern(FRoutes[I].Pattern, PathOnly, PN, PV) then
    begin
      FoundPath := True;
      if AllowMethods <> '' then
        AllowMethods := AllowMethods + ', ';
      AllowMethods := AllowMethods + FRoutes[I].Method;
    end;
  if FoundPath then
  begin
    Result := TextResponse('Method Not Allowed', 405);
    Result.SetHeader('Allow', AllowMethods);
  end
  else
    Result := TextResponse('Not Found', 404);
end;

procedure TWebServer.HandleConnection(Fd: Integer);
var
  R: TConnReader;
  ReqLine, Line, Method: string;
  Sp1, Sp2: Integer;
  Target, PathOnly, QueryPart: string;
  Req: TWebRequest;
  Resp: TWebResponse;
  ContentLength: Integer;
  ColonPos: Integer;
  Groups: UrlParser.TQueryGroups;
  G, V: Integer;
  AllowMethods: string;
  HeadOut: string;
  OutData: TByteArray;
  J, HI: Integer;
  HN, HV: string;
begin
  R.Fd := Fd;
  R.Buf := nil;
  R.Eof := False;
  while ConnReadLine(R, ReqLine) do
  begin
    if ReqLine = '' then
      Continue;
    Sp1 := Pos(' ', ReqLine);
    Sp2 := 0;
    if Sp1 > 0 then
    begin
      for J := Sp1 + 1 to Length(ReqLine) do
        if ReqLine[J] = ' ' then
        begin
          Sp2 := J;
          Break;
        end;
    end;
    if (Sp1 = 0) or (Sp2 = 0) then
    begin
      Break;
    end;
    Method := UpperCase(Copy(ReqLine, 1, Sp1 - 1));
    Target := Copy(ReqLine, Sp1 + 1, Sp2 - Sp1 - 1);
    Req := TWebRequest.Create;
    try
      Req.Method := Method;
      Req.Headers := CIDNew;
      ContentLength := 0;
      while ConnReadLine(R, Line) do
      begin
        if Line = '' then
          Break;
        ColonPos := Pos(':', Line);
        if ColonPos > 0 then
        begin
          HN := Trim(Copy(Line, 1, ColonPos - 1));
          HV := Trim(Copy(Line, ColonPos + 1,
            Length(Line) - ColonPos));
          CIDAppend(Req.Headers, HN, HV);
          if LowerAsciiStr(HN) = 'content-length' then
            ContentLength := StrToIntDef(HV, 0);
        end;
      end;
      Req.Body := ConnReadExact(R, ContentLength);
      Req.ContentType := Req.HeaderGet('Content-Type');
      { split target into path/query }
      Sp1 := Pos('?', Target);
      if Sp1 > 0 then
      begin
        PathOnly := Copy(Target, 1, Sp1 - 1);
        QueryPart := Copy(Target, Sp1 + 1,
          Length(Target) - Sp1);
      end
      else
      begin
        PathOnly := Target;
        QueryPart := '';
      end;
      Req.Path := PathOnly;
      Req.QueryNames := nil;
      Req.QueryValues := nil;
      if QueryPart <> '' then
      begin
        Groups := UrlParser.ParseQs(QueryPart);
        for G := 0 to High(Groups) do
          for V := 0 to High(Groups[G].Values) do
          begin
            SetLength(Req.QueryNames,
              Length(Req.QueryNames) + 1);
            SetLength(Req.QueryValues,
              Length(Req.QueryValues) + 1);
            Req.QueryNames[High(Req.QueryNames)] :=
              Groups[G].Name;
            Req.QueryValues[High(Req.QueryValues)] :=
              Groups[G].Values[V];
          end;
      end;
      { JSON body }
      Req.HasJson := False;
      if Length(Req.Body) > 0 then
      begin
        try
          Req.JsonValue :=
            JsonParse(BytesStr(Req.Body));
          Req.HasJson := True;
        except
          on E: Exception do
            Req.HasJson := False;
        end;
      end;
      try
        Resp := RouteDispatch(Req, PathOnly, AllowMethods);
      except
        on E: Exception do
          Resp := TextResponse('Internal Server Error', 500);
      end;
      if Resp = nil then
        Resp := TextResponse('Internal Server Error', 500);
      try
        HeadOut := 'HTTP/1.1 ' + IntToStr(Resp.StatusCode) +
          ' ' + ReasonPhrase(Resp.StatusCode) + #13#10 +
          'Content-Type: ' + Resp.ContentType + #13#10 +
          'Content-Length: ' + IntToStr(Length(Resp.Body)) +
          #13#10;
        for HI := 0 to High(Resp.ExtraHeaders.Entries) do
          HeadOut := HeadOut +
            Resp.ExtraHeaders.Entries[HI].Name + ': ' +
            Resp.ExtraHeaders.Entries[HI].Value + #13#10;
        HeadOut := HeadOut + 'Connection: close' + #13#10 +
          #13#10;
        ConnSendAll(Fd, StrBytes(HeadOut));
        if Length(Resp.Body) > 0 then
          ConnSendAll(Fd, Resp.Body);
      finally
        Resp.Free;
      end;
    finally
      Req.Free;
    end;
    Break; { Connection: close semantics }
  end;
end;

procedure TWebServer.AcceptLoop;
var
  ClientFd: Integer;
  Fds: TFDSet;
  TV: TTimeVal;
  R: cint;
  Worker: TConnThread;
begin
  while FRunning do
  begin
    fpFD_ZERO(Fds);
    fpFD_SET(FListenFd, Fds);
    TV.tv_sec := 0;
    TV.tv_usec := 100000;
    R := fpSelect(FListenFd + 1, @Fds, nil, nil, @TV);
    if R <= 0 then
      Continue;
    ClientFd := fpAccept(FListenFd, nil, nil);
    if ClientFd < 0 then
      Continue;
    Worker := TConnThread.Create(Self, ClientFd);
    Worker.FreeOnTerminate := True;
    Worker.Start;
  end;
end;

constructor TConnThread.Create(Server: TWebServer; Fd: Integer);
begin
  inherited Create(True);
  FServer := Server;
  FFd := Fd;
end;

procedure TConnThread.Execute;
begin
  try
    FServer.HandleConnection(FFd);
  except
    on E: Exception do
      ;
  end;
  fpClose(FFd);
end;

type
  PLongWord = ^LongWord;

function ref_getsockname_impl(afd: LongInt; aaddr: Pointer;
  alen: PLongWord): LongInt; cdecl;
  external 'c' name 'getsockname';

function GetSockPort(Fd: Integer): Integer;
var
  AddrBuf: array[0..15] of Byte;
  AddrLen: LongWord;
begin
  AddrLen := SizeOf(AddrBuf);
  if ref_getsockname_impl(Fd, @AddrBuf[0], @AddrLen) <> 0 then
    Exit(0);
  Result := (AddrBuf[2] shl 8) or AddrBuf[3];
end;

type
  PHostEntRec = ^THostEntRec;
  THostEntRec = record
    h_name: PChar;
    h_aliases: ^PChar;
    h_addrtype: cint;
    h_length: cint;
    h_addr_list: ^PChar;
  end;

function ref_gethostbyname(Name: PChar): PHostEntRec; cdecl;
  external 'c' name 'gethostbyname';

{ The address in network byte order; False when the name is not known }
function ResolveHost(const Host: string; out Addr: in_addr): Boolean;
var
  HE: PHostEntRec;
begin
  Addr.s_addr := 0;
  { an empty host means every address of this computer }
  if Host = '' then
    Exit(True);
  { StrToHostAddr would give 0.0.0.0 for a name: every address, too }
  if TryStrToHostAddr(Host, Addr) then
  begin
    Addr.s_addr := htonl(Addr.s_addr);
    Exit(True);
  end;
  HE := ref_gethostbyname(PChar(Host));
  if (HE = nil) or (HE^.h_addr_list = nil) or
    (HE^.h_addr_list^ = nil) then
    Exit(False);
  Move(HE^.h_addr_list^^, Addr.s_addr, 4);
  Result := True;
end;

procedure TWebServer.Start(Port: Integer = 0);
var
  SA: TInetSockAddr;
  Reuse: cint;
  HostAddr: in_addr;
begin
  if FRunning then
    Exit;
  { before the socket is made, so that nothing has to be closed again }
  if not ResolveHost(FHost, HostAddr) then
    raise EWebServerError.Create(Format(
      'failed to resolve host ''%s''', [FHost]));
  FListenFd := fpSocket(AF_INET, SOCK_STREAM, 0);
  if FListenFd < 0 then
    raise EWebServerError.Create('failed to create listen socket');
  Reuse := 1;
  fpSetSockOpt(FListenFd, SOL_SOCKET, SO_REUSEADDR,
    @Reuse, SizeOf(Reuse));
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(Word(Port));
  SA.sin_addr.s_addr := HostAddr.s_addr;
  if fpBind(FListenFd, PSockAddr(@SA), SizeOf(SA)) <> 0 then
    raise EWebServerError.Create(Format(
      'failed to bind %s:%d: %s',
      [FHost, Port, SysErrorMessage(fpGetErrno)]));
  if fpListen(FListenFd, 16) <> 0 then
    raise EWebServerError.Create('failed to listen');
  if Port = 0 then
    FPort := GetSockPort(FListenFd)
  else
    FPort := Port;
  FRunning := True;
  FThread := TAcceptThread.Create(Self);
end;

procedure TWebServer.Stop;
begin
  if not FRunning then
    Exit;
  FRunning := False;
  if Assigned(FThread) then
  begin
    FThread.WaitFor;
    FThread.Free;
    FThread := nil;
  end;
  if FListenFd >= 0 then
  begin
    fpClose(FListenFd);
    FListenFd := -1;
  end;
end;

end.
