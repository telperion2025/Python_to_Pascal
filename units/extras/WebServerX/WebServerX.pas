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
  { one byte for each character; the text is taken as it is, without a change
    of encoding }
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    { only A to Z, for names of headers are ASCII }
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
  { the short text after the status code; clients do not use it }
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
    { any other code gets a neutral word, the line must have one }
    Result := 'Status';
  end;
end;

{ ---- request accessors ---- }

function TWebRequest.Param(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
begin
  { names in the pattern are compared exactly, with case }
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
    { text that is not a number also gives the default }
    Result := StrToInt64Def(S, Default);
end;

function TWebRequest.QueryGet(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
begin
  Result := Default;
  { the first value wins when a name comes more than once }
  for I := 0 to High(QueryNames) do
    if QueryNames[I] = Name then
      Exit(QueryValues[I]);
end;

function TWebRequest.HeaderGet(const Name: string;
  const Default: string = ''): string;
begin
  { names of headers are compared without case }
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
  { a new response is an empty 200 with plain text }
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
  { written as text first, then sent like any other JSON }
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
  { a copy, so that the caller can go on using its own array }
  SetLength(Result.Body, Length(Data));
  for I := 0 to High(Data) do
    Result.Body[I] := Data[I];
end;

function RedirectResponse(const Location: string;
  StatusCode: Integer = 302): TWebResponse;
begin
  { the client follows the Location header; the body stays empty }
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
  { one step past the end, so that the last piece is taken too }
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = '/') then
    begin
      { empty pieces are kept: the path /a gives an empty one and a }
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
  { an empty text has no digits and is not a number }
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
  { pattern and path are compared piece by piece }
  SplitPath(Pattern, PSegs);
  SplitPath(Path, OSegs);
  PI := 0;
  OI := 0;
  while PI <= High(PSegs) do
  begin
    Seg := PSegs[PI];
    { a piece in angle brackets is a variable, <name> or <kind:name> }
    if (Length(Seg) >= 2) and (Seg[1] = '<') and
      (Seg[Length(Seg)] = '>') then
    begin
      { without a kind it is a text without a slash }
      Conv := 'str';
      PName := Copy(Seg, 2, Length(Seg) - 2);
      ColonPos := Pos(':', PName);
      if ColonPos > 0 then
      begin
        Conv := Copy(PName, 1, ColonPos - 1);
        PName := Copy(PName, ColonPos + 1,
          Length(PName) - ColonPos);
      end;
      { the kind path takes all that is left, slashes included }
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
        { %20 and the like are decoded only now, after the split, so an
          encoded slash does not split }
        ParamValues[High(ParamValues)] :=
          UrlParser.Unquote(Rest);
        Inc(PI);
        Exit(True);
      end;
      { the path is shorter than the pattern }
      if OI > High(OSegs) then
        Exit(False);
      { int takes digits only, so a negative number does not match }
      if Conv = 'int' then
      begin
        if not IsAllDigits(OSegs[OI]) then
          Exit(False);
      end
      { a text must not be empty }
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
    { a fixed piece must be there and be equal }
    if OI > High(OSegs) then
      Exit(False);
    if Seg <> OSegs[OI] then
      Exit(False);
    Inc(PI);
    Inc(OI);
  end;
  { a match only when nothing of the path is left over }
  Result := OI > High(OSegs);
end;

constructor TWebServer.Create(const Host: string = '127.0.0.1');
begin
  inherited Create;
  FHost := Host;
  FRoutes := nil;
  { -1: no socket yet }
  FListenFd := -1;
  FPort := 0;
  FRunning := False;
  FThread := nil;
end;

destructor TWebServer.Destroy;
begin
  try
    { a destructor must not raise, so an error while stopping is dropped }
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
  { routes are tried in the order in which they were added }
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
  { False: the thread starts at once }
  inherited Create(False);
  FServer := Server;
  { Stop waits for the thread and then frees it }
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
  { waits until at least one byte is there }
  N := fpRecv(R.Fd, @Chunk[0], SizeOf(Chunk), 0);
  if N <= 0 then
  begin
    { 0 is the end of the data, a negative number an error; both end the
      reading }
    R.Eof := True;
    Exit;
  end;
  { the new bytes go behind those that were not used yet }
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
    { look for a line feed in what is there already }
    for I := 0 to High(R.Buf) do
      if R.Buf[I] = 10 then
      begin
        Take := I;
        { the CR before it belongs to the end of the line }
        if (Take > 0) and (R.Buf[Take - 1] = 13) then
          Dec(Take);
        SetLength(Line, Take);
        if Take > 0 then
          Move(R.Buf[0], Line[1], Take);
        { what follows the line stays in the buffer }
        Delete(R.Buf, 0, I + 1);
        Exit(True);
      end;
    { no line feed yet: get more }
    if not ConnFill(R) then
    begin
      if Length(R.Buf) = 0 then
        Exit(False);
      { the connection ended without a line feed; the rest is the last line }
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
  { a body that ends too early is given back as far as it came }
  while Length(Result) < Count do
  begin
    if Length(R.Buf) = 0 then
    begin
      if not ConnFill(R) then
        Break;
    end;
    Take := Length(R.Buf);
    { never take more than was asked for }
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
    { the system may take only a part, so go on from there }
    N := fpSend(Fd, @Data[Off], Length(Data) - Off, 0);
    if N <= 0 then
      { the client is gone; the rest cannot be delivered }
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
    { the method must be equal, then the path must match }
    if FRoutes[I].Method = Method then
    begin
      { the first route that fits wins }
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
    { the variables of the path are given to the handler in the request }
    Req.ParamNames := PN;
    Req.ParamValues := PV;
    Result := H(Req);
    Exit;
  end;
  { no route for this method: look if the path is known with other methods }
  for I := 0 to High(FRoutes) do
    if MatchPattern(FRoutes[I].Pattern, PathOnly, PN, PV) then
    begin
      FoundPath := True;
      if AllowMethods <> '' then
        AllowMethods := AllowMethods + ', ';
      AllowMethods := AllowMethods + FRoutes[I].Method;
    end;
  { known path: 405, and the methods that would work in Allow }
  if FoundPath then
  begin
    Result := TextResponse('Method Not Allowed', 405);
    Result.SetHeader('Allow', AllowMethods);
  end
  else
    { 404 when no route has this path }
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
    { empty lines before a request are allowed and skipped }
    if ReqLine = '' then
      Continue;
    { the request line is method, target, version, with one blank between them
      }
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
    { not HTTP: close without an answer }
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
        { an empty line ends the headers }
        if Line = '' then
          Break;
        ColonPos := Pos(':', Line);
        { a line without a colon is ignored }
        if ColonPos > 0 then
        begin
          HN := Trim(Copy(Line, 1, ColonPos - 1));
          HV := Trim(Copy(Line, ColonPos + 1,
            Length(Line) - ColonPos));
          CIDAppend(Req.Headers, HN, HV);
          { needed to know how long the body is; a bad number counts as no
            body }
          if LowerAsciiStr(HN) = 'content-length' then
            ContentLength := StrToIntDef(HV, 0);
        end;
      end;
      { only bodies with a Content-Length are read, not chunked ones }
      Req.Body := ConnReadExact(R, ContentLength);
      Req.ContentType := Req.HeaderGet('Content-Type');
      { split target into path/query }
      { what follows the question mark is the query }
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
        { each value of a name is one entry, so ?a=1&a=2 gives two }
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
      { every body is tried as JSON, whatever its Content-Type; if it is none,
        HasJson stays False }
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
      { an error in a handler must not end the server; the client gets a 500
        without details }
      try
        Resp := RouteDispatch(Req, PathOnly, AllowMethods);
      except
        on E: Exception do
          Resp := TextResponse('Internal Server Error', 500);
      end;
      { a handler that gives back nothing is an error of the program, too }
      if Resp = nil then
        Resp := TextResponse('Internal Server Error', 500);
      try
        { status line and the headers that every response has }
        HeadOut := 'HTTP/1.1 ' + IntToStr(Resp.StatusCode) +
          ' ' + ReasonPhrase(Resp.StatusCode) + #13#10 +
          'Content-Type: ' + Resp.ContentType + #13#10 +
          'Content-Length: ' + IntToStr(Length(Resp.Body)) +
          #13#10;
        { the headers set by the handler }
        for HI := 0 to High(Resp.ExtraHeaders.Entries) do
          HeadOut := HeadOut +
            Resp.ExtraHeaders.Entries[HI].Name + ': ' +
            Resp.ExtraHeaders.Entries[HI].Value + #13#10;
        { one request for each connection; the client knows it from this
          header }
        HeadOut := HeadOut + 'Connection: close' + #13#10 +
          #13#10;
        { head first, then the body }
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
    { wait at most 0.1 seconds, so that Stop is noticed soon }
    R := fpSelect(FListenFd + 1, @Fds, nil, nil, @TV);
    if R <= 0 then
      Continue;
    { who the client is does not matter here }
    ClientFd := fpAccept(FListenFd, nil, nil);
    if ClientFd < 0 then
      Continue;
    { each connection has its own thread, so a slow client does not hold up
      the others }
    Worker := TConnThread.Create(Self, ClientFd);
    { nobody waits for these threads, they free themselves }
    Worker.FreeOnTerminate := True;
    Worker.Start;
  end;
end;

constructor TConnThread.Create(Server: TWebServer; Fd: Integer);
begin
  { True: it starts only when Start is called, after FreeOnTerminate is set }
  inherited Create(True);
  FServer := Server;
  FFd := Fd;
end;

procedure TConnThread.Execute;
begin
  try
    { an error in one connection ends only that connection }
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
  { bytes 2 and 3 of an IPv4 address record are the port, the larger byte
    first }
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
  { a second Start does nothing }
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
  { without this a new start would fail while old connections are still in
    TIME_WAIT }
  fpSetSockOpt(FListenFd, SOL_SOCKET, SO_REUSEADDR,
    @Reuse, SizeOf(Reuse));
  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  { the network wants the larger byte first }
  SA.sin_port := htons(Word(Port));
  SA.sin_addr.s_addr := HostAddr.s_addr;
  if fpBind(FListenFd, PSockAddr(@SA), SizeOf(SA)) <> 0 then
    raise EWebServerError.Create(Format(
      'failed to bind %s:%d: %s',
      [FHost, Port, SysErrorMessage(fpGetErrno)]));
  { up to 16 connections may wait to be accepted }
  if fpListen(FListenFd, 16) <> 0 then
    raise EWebServerError.Create('failed to listen');
  { port 0 lets the system choose; ask which one it was }
  if Port = 0 then
    FPort := GetSockPort(FListenFd)
  else
    FPort := Port;
  { before the thread starts, for its loop ends when this is False }
  FRunning := True;
  FThread := TAcceptThread.Create(Self);
end;

procedure TWebServer.Stop;
begin
  if not FRunning then
    Exit;
  { the loop of the thread sees this after at most 0.1 seconds }
  FRunning := False;
  if Assigned(FThread) then
  begin
    FThread.WaitFor;
    FThread.Free;
    FThread := nil;
  end;
  { the socket is closed only when nobody uses it any more }
  if FListenFd >= 0 then
  begin
    fpClose(FListenFd);
    FListenFd := -1;
  end;
end;

end.
