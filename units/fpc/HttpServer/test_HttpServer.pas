program test_HttpServer;

{ Console test runner for HttpServer. The steps in httpserver_goldens.inc
  are what src/httpserver_goldens.py did to http.server in real CPython
  3.12, with plain sockets for clients; see there for the verbs. Exits 0
  on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, DateUtils, Math, PyTypes,
  PyErrors, PyIO, StringX, Codecs, SocketX, SocketServer, Threading, Os,
  UrlParser, TestKit, ServerKit, HttpClient, Mimetypes,
  ArgParse, Signal, HttpServer;

{$I httpserver_goldens.inc}

type
  {$M+}
  TProbe = class(TBaseHTTPRequestHandler)
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
  public
    function HandleExpect100: Boolean; override;
    procedure Act;
  published
    procedure do_GET;
    procedure do_HEAD;
    procedure do_POST;
    procedure do_PUT;
  end;

  TPlain = class(TBaseHTTPRequestHandler)
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
  public
    function HandleExpect100: Boolean; override;
  end;

  TSimple = class(TSimpleHTTPRequestHandler)
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
  public
    function HandleExpect100: Boolean; override;
  end;

  TCgi = class(TCGIHTTPRequestHandler)
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
  end;
  {$M-}

  { the server of the command line, which tells the test what it prints }
  TMainServer = class(TCommandServer)
  protected
    procedure Print(const Text: string); override;
  public
    Interrupted: Boolean;
    procedure ServiceActions; override;
  end;

  TServeThread = class(TThrThread)
  public
    procedure Run; override;
  end;

var
  LogLock: TRTLCriticalSection;
  Log: string;
  Server: THTTPServer;
  Serving: TServeThread;
  { TMainServer is about to serve }
  Started: TThrEvent;
  Client: TPySocket;
  Tree: string;
  OptP11, OptD10, OptFmt, OptReject, OptNoFork: Boolean;
  OptTimeout: Double;
  SysVersionText: string;

procedure Note(const Text: string);
begin
  EnterCriticalSection(LogLock);
  try
    Log := Log + Text;
  finally
    LeaveCriticalSection(LogLock);
  end;
end;

function TakeLog: string;
begin
  EnterCriticalSection(LogLock);
  try
    Result := Log;
    Log := '';
  finally
    LeaveCriticalSection(LogLock);
  end;
end;

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ str.split(Sep) }
function SplitOn(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function PyFloat(const S: string): Double;
begin
  if LowerCase(S) = 'nan' then
    Result := NaN
  else
    Result := StrToFloat(S);
end;

function PyBool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
end;

procedure ApplyOptions(H: TBaseHTTPRequestHandler);
begin
  SysVersionText := H.SysVersion;
  if OptP11 then
    H.ProtocolVersion := 'HTTP/1.1';
  if OptTimeout > 0 then
    H.Timeout := OptTimeout;
  if OptD10 then
    H.DefaultRequestVersion := 'HTTP/1.0';
  if OptFmt then
  begin
    H.ErrorMessageFormat := '%(code)s|%(message)r|%(explain)s|%%';
    H.ErrorContentType := 'text/plain';
  end;
end;

function Rejected(H: TBaseHTTPRequestHandler): Boolean;
begin
  Result := OptReject;
  if Result then
    H.SendError(417);
end;

{ ---- the handlers ---- }

procedure TProbe.InitAttributes;
begin
  inherited InitAttributes;
  ApplyOptions(Self);
end;

procedure TProbe.WriteError(const Text: string);
begin
  Note(Text);
end;

function TProbe.HandleExpect100: Boolean;
begin
  if Rejected(Self) then
    Exit(False);
  Result := inherited HandleExpect100;
end;

procedure TProbe.Act;
var
  Items, What, Message, Explain, P: string;
  Parts: TStringArray;
  I, N: Integer;
  Body: TByteArray;
  HasMessage, HasExplain: Boolean;
begin
  Note(Format('%s %s %s %s close=%s'#10, ['do_' + Command, R(Path),
    R(RequestVersion), R(RequestLine), PyBool(CloseConnection)]));
  Items := '';
  for I := 0 to Headers.Count - 1 do
  begin
    if I > 0 then
      Items := Items + ', ';
    Items := Items + '(' + R(Headers.NameAt(I)) + ', ' +
      R(Headers.ValueAt(I)) + ')';
  end;
  Note('headers [' + Items + ']'#10);
  P := Path;
  I := Pos('?', P);
  if I > 0 then
    P := Copy(P, 1, I - 1);
  Parts := SplitOn(P, '/');
  Parts := Copy(Parts, 1, Length(Parts));
  for I := 0 to High(Parts) do
    Parts[I] := Unquote(Parts[I]);
  What := '';
  if Length(Parts) > 0 then
    What := Parts[0];
  if What = 'ok' then
  begin
    SendResponse(200);
    SendHeader('Content-Type', 'text/plain');
    SendHeader('Content-Length', '5');
    EndHeaders;
    if Command <> 'HEAD' then
      WFile.Write(BytesOf('hello'));
  end
  else if What = 'err' then
  begin
    HasMessage := (Length(Parts) > 2) and (Parts[2] <> '-');
    HasExplain := (Length(Parts) > 3) and (Parts[3] <> '-');
    Message := '';
    Explain := '';
    if HasMessage then
      Message := Parts[2];
    if HasExplain then
      Explain := Parts[3];
    SendErrorEx(StrToInt(Parts[1]), HasMessage, Message, HasExplain,
      Explain);
  end
  else if What = 'only' then
  begin
    if Length(Parts) > 2 then
      SendResponseOnly(StrToInt(Parts[1]), Parts[2])
    else
      SendResponseOnly(StrToInt(Parts[1]));
    EndHeaders;
  end
  else if What = 'hdr' then
  begin
    SendResponse(200);
    SendHeader(Parts[1], Parts[2]);
    SendHeader('Content-Length', '0');
    EndHeaders;
    Note('close=' + PyBool(CloseConnection) + #10);
  end
  else if What = 'body' then
  begin
    N := StrToInt(Headers.Get('Content-Length', '0'));
    Body := RFile.Read(N);
    Note('body ' + PythonReprBytes(StrOf(Body)) + #10);
    SendResponse(200);
    SendHeader('Content-Length', '0');
    EndHeaders;
  end
  else if What = 'log' then
  begin
    LogMessage(Parts[1]);
    SendResponse(204);
    EndHeaders;
  end
  else if What = 'flush' then
  begin
    SendResponse(200);
    FlushHeaders;
    WFile.Write(BytesOf('raw'));
  end
  else if What = 'nobuf' then
  begin
    try
      EndHeaders;
    except
      on E: EPyAttributeError do
        Note('AttributeError: ' + E.Message + #10);
    end;
    SendResponse(204);
    EndHeaders;
  end
  else if What = 'enc' then
  begin
    try
      SendResponse(200, Parts[1]);
    except
      on E: ECodecsUnicodeEncodeError do
        Note('UnicodeEncodeError: ' + E.Message + #10);
    end;
    SendResponse(204);
    EndHeaders;
  end
  else if What = 'version' then
  begin
    Note(VersionString + ' ' + AddressString + #10);
    SendResponse(204);
    EndHeaders;
  end
  else
    SendError(404);
end;

procedure TProbe.do_GET;
begin
  Act;
end;

procedure TProbe.do_HEAD;
begin
  Act;
end;

procedure TProbe.do_POST;
begin
  Act;
end;

procedure TProbe.do_PUT;
begin
  Act;
end;

procedure TPlain.InitAttributes;
begin
  inherited InitAttributes;
  ApplyOptions(Self);
end;

procedure TPlain.WriteError(const Text: string);
begin
  Note(Text);
end;

function TPlain.HandleExpect100: Boolean;
begin
  if Rejected(Self) then
    Exit(False);
  Result := inherited HandleExpect100;
end;

procedure TSimple.InitAttributes;
begin
  inherited InitAttributes;
  ApplyOptions(Self);
  Directory := Tree;
end;

procedure TSimple.WriteError(const Text: string);
begin
  Note(Text);
end;

function TSimple.HandleExpect100: Boolean;
begin
  if Rejected(Self) then
    Exit(False);
  Result := inherited HandleExpect100;
end;

procedure TCgi.InitAttributes;
begin
  inherited InitAttributes;
  ApplyOptions(Self);
  Directory := Tree;
  if OptNoFork then
  begin
    HaveFork := False;
    PythonExecutable := Tree + '/pythonw.exe';
  end;
end;

procedure TCgi.WriteError(const Text: string);
begin
  Note(Text);
end;

procedure TServeThread.Run;
begin
  if Server is TMainServer then
    TMainServer(Server).ServeUntilInterrupt(0.05)
  else
    Server.ServeForever(0.05);
end;

procedure TMainServer.Print(const Text: string);
begin
  { the port differs each time }
  Note(StringReplace(Text, IntToStr(ServerPort), '<port>',
    [rfReplaceAll]) + #10);
  Started.SetEvent;
end;

procedure TMainServer.ServiceActions;
begin
  if Interrupted then
    Signal.SignalDefaultIntHandler(2);
end;

{ the arguments with ' ' between them }
function ArgsOf(const Text: string): TStringArray;
begin
  Result := nil;
  if Text <> '' then
    Result := SplitOn(Text, ' ');
end;

{ HttpServerOptions, as text }
function DoOptions(const Args: string): string;
var
  O: THTTPServerOptions;
begin
  try
    O := HttpServer.HttpServerOptions(ArgsOf(Args));
  except
    on E: EArgParseHelp do
      Exit(E.Message + 'exit 0');
    on E: EArgumentError do
      Exit(E.StderrText + 'exit 2');
  end;
  if O.Directory = Os.OsGetcwd then
    O.Directory := '<cwd>';
  Result := Format('%s %d %s %s %s', [Copy(O.HandlerClass.ClassName, 2, 99),
    O.Port, StringX.PythonReprStr(O.Bind), O.Directory, O.Protocol]);
end;

procedure ClearOptions;
begin
  OptP11 := False;
  OptD10 := False;
  OptFmt := False;
  OptReject := False;
  OptNoFork := False;
  OptTimeout := 0;
end;

{ the command itself, with handlers that tell the test what they log }
procedure DoMain(const Args: string);
var
  O: THTTPServerOptions;
begin
  ClearOptions;
  O := HttpServer.HttpServerOptions(ArgsOf(StringReplace(Args, '<tree>',
    Tree, [])));
  if O.HandlerClass = TCGIHTTPRequestHandler then
    O.HandlerClass := TCgi
  else
    O.HandlerClass := TSimple;
  Server := TMainServer.Create(O);
  Started.Clear;
  Serving := TServeThread.Create;
  Serving.Start;
  Started.Wait;
end;

{ ---- the tree of files ---- }

procedure PutFile(const Name, Data: string);
var
  Path: string;
  F: TBinaryIOBase;
begin
  Path := Tree + '/' + Name;
  ForceDirectories(ExtractFileDir(Path));
  { PyIO, whose names are UTF-8 on Windows too }
  F := OpenBinary(Path, 'wb');
  try
    F.Write(BytesOf(Data));
    F.Close;
  finally
    F.Free;
  end;
  OsUtime(Path, 1700000000, 1700000000);
end;

procedure MakeTree;
begin
  Tree := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'httpserver' + IntToStr(GetProcessID) + '_' +
    IntToStr(DateTimeToUnix(Now));
  ForceDirectories(Tree);
  PutFile('a.txt', 'hello'#10);
  PutFile('b.html', '<p>b</p>'#10);
  PutFile('c.gz', 'gz');
  PutFile('d.Z', 'zz');
  PutFile('e.png', 'png');
  PutFile('data', 'raw');
  PutFile('up.TXT', 'upper');
  PutFile('Odd & name%.txt', 'odd');
  PutFile(#$C3#$A9'.txt', 'e acute');
  PutFile('sub/index.html', 'index'#10);
  PutFile('dir2/x.txt', 'x');
  PutFile('dir2/zeta.json', '{}');
  PutFile('dir2/Inner/y.txt', 'y');
  PutFile('dir2/inner2/z.txt', 'z');
  ForceDirectories(Tree + '/links');
  {$IFDEF UNIX}
  OsSymlink(Tree + '/a.txt', Tree + '/links/to-a');
  OsSymlink(Tree + '/sub', Tree + '/links/to-sub');
  {$ENDIF}
end;

{ the scripts of the CGI server; those that are no .txt and no .py can be
  run }
procedure MakeScripts;

  procedure PutScript(const Name, Text: string);
  begin
    PutFile(Name, Text);
    if (ExtractFileExt(Name) <> '.txt') and
      (ExtractFileExt(Name) <> '.py') then
      Os.OsChmod(Tree + '/' + Name, &755);
  end;

begin
  PutScript('cgi-bin/env.sh',
    '#!/bin/sh'#10 +
    'echo ''Content-Type: text/plain'''#10 +
    'echo'#10 +
    'echo "$# <$1> <$2>"'#10 +
    'for v in GATEWAY_INTERFACE SERVER_SOFTWARE SERVER_PROTOCOL \'#10 +
    '  REQUEST_METHOD PATH_INFO PATH_TRANSLATED SCRIPT_NAME QUERY_STRING REMOTE_HOST \'#10 +
    '  REMOTE_ADDR AUTH_TYPE REMOTE_USER CONTENT_TYPE CONTENT_LENGTH \'#10 +
    '  HTTP_REFERER HTTP_ACCEPT HTTP_USER_AGENT HTTP_COOKIE'#10 +
    'do'#10 +
    '  eval "echo \"$v=\${$v-unset}\""'#10 +
    'done'#10);
  PutScript('cgi-bin/body.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'printf ''got <'''#10 +
    'cat'#10 +
    'printf ''>'''#10);
  PutScript('cgi-bin/skip.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo skipped'#10);
  PutScript('cgi-bin/fail.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo failing'#10 +
    'exit 3'#10);
  PutScript('cgi-bin/kill.sh',
    '#!/bin/sh'#10 +
    'kill -9 $$'#10);
  PutScript('cgi-bin/err.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo "it''s wrong" >&2'#10 +
    'exit 200'#10);
  PutScript('cgi-bin/bad',
    'no script'#10);
  PutScript('cgi-bin/hi.py',
    'no matter'#10);
  PutScript('cgi-bin/inner/x.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo "inner $SCRIPT_NAME $PATH_INFO"'#10);
  PutScript('htbin/y.sh',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo "htbin $*"'#10);
  PutScript('cgi-bin/plain.txt',
    'text'#10);
  PutScript('python.exe',
    '#!/bin/sh'#10 +
    'echo'#10 +
    'echo "python $*" | sed "s:${PATH_TRANSLATED%/}:<tree>:"'#10);
end;

procedure RemoveTree(const Dir: string);
var
  Name, Path: string;
begin
  for Name in OsListdir(Dir) do
  begin
    Path := Dir + '/' + Name;
    if (OsLstat(Path).st_mode and $F000) = $4000 then
      RemoveTree(Path)
    else
      OsRemove(Path);
  end;
  OsRmdir(Dir);
end;

{ ---- normalizing ---- }

function Tidy(const S: string): string;
var
  I: Integer;
  T: string;

  function IsDate(const D: string): Boolean;
  const
    { [dd/Mon/yyyy hh:mm:ss] }
    Shape = '[99/aaa/9999 99:99:99]';
  var
    K: Integer;
  begin
    Result := Length(D) = Length(Shape);
    if Result then
      for K := 1 to Length(Shape) do
        case Shape[K] of
          '9': if not (D[K] in ['0'..'9']) then Exit(False);
          'a': if not (D[K] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
              Exit(False);
        else
          if D[K] <> Shape[K] then
            Exit(False);
        end;
  end;

begin
  T := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '[') and IsDate(Copy(S, I, 22)) then
    begin
      T := T + '[<date>]';
      Inc(I, 22);
    end
    else
    begin
      T := T + S[I];
      Inc(I);
    end;
  end;
  Result := T;
  if Tree <> '' then
    Result := StringReplace(Result, Tree, '<tree>', [rfReplaceAll]);
  if SysVersionText <> '' then
    Result := StringReplace(Result, SysVersionText, '<sys>', [rfReplaceAll]);
end;

{ the Date headers of a response become <date> }
function HideDates(const S: RawByteString): RawByteString;
const
  Key = #13#10'Date: ';
var
  P, Q: Integer;
  Rest: RawByteString;
begin
  Result := '';
  Rest := S;
  repeat
    P := Pos(Key, Rest);
    if P = 0 then
      Break;
    Q := P + Length(Key);
    while (Q <= Length(Rest)) and (Rest[Q] <> #13) do
      Inc(Q);
    if Copy(Rest, Q, 2) <> #13#10 then
      Break;
    Result := Result + Copy(Rest, 1, P - 1) + Key + '<date>'#13#10;
    Rest := Copy(Rest, Q + 2, MaxInt);
  until False;
  Result := Result + Rest;
end;

{ the AN and HN in braces of the bytes of a client }
function Expand(const S: string): string;
var
  I, J, N, K: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '{') and (I < Length(S)) and (S[I + 1] in ['A', 'H']) then
    begin
      J := I + 2;
      while (J <= Length(S)) and (S[J] in ['0'..'9']) do
        Inc(J);
      if (J <= Length(S)) and (S[J] = '}') and (J > I + 2) then
      begin
        N := StrToInt(Copy(S, I + 2, J - I - 2));
        if S[I + 1] = 'A' then
          Result := Result + StringOfChar('a', N)
        else
          for K := 0 to N - 1 do
            Result := Result + 'H' + IntToStr(K) + ': v'#13#10;
        I := J + 1;
        Continue;
      end;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

{ ---- the verbs ---- }

function NewHandler: TSimpleHTTPRequestHandler;
var
  Addr: TSockAddress;
begin
  Addr := InetAddr('127.0.0.1', 0);
  Result := TSimpleHTTPRequestHandler.Create(nil, Addr, nil);
  Result.Directory := '/srv';
end;

function DoServe(const A: TStringArray): string;
var
  Kind, Options, O: string;
  Threaded: Boolean;
  Cls: TRequestHandlerClass;
begin
  Kind := KitArg(A, 0, '');
  Options := KitArg(A, 1, '');
  ClearOptions;
  for O in SplitOn(Options, ',') do
    if O = 'p11' then
      OptP11 := True
    else if O = 'd10' then
      OptD10 := True
    else if O = 'fmt' then
      OptFmt := True
    else if O = 'reject' then
      OptReject := True
    else if O = 'nofork' then
      OptNoFork := True
    else if Copy(O, 1, 8) = 'timeout=' then
      OptTimeout := StrToFloat(Copy(O, 9, MaxInt));
  Threaded := Copy(Kind, 1, 7) = 'thread_';
  if Threaded then
    Delete(Kind, 1, 7);
  if Kind = 'probe' then
    Cls := TProbe
  else if Kind = 'plain' then
    Cls := TPlain
  else if Kind = 'cgi' then
    Cls := TCgi
  else
    Cls := TSimple;
  if Threaded then
  begin
    Server := TThreadingHTTPServer.Create('127.0.0.1', 0, Cls);
    Serving := TServeThread.Create;
    Serving.Start;
  end
  else
    Server := THTTPServer.Create('127.0.0.1', 0, Cls);
  Result := '';
end;

procedure Connect(const Data: string);
begin
  Client := CreateConnection('127.0.0.1', Server.ServerAddress.Port);
  Client.SendAllStr(Expand(Data));
end;

function DoRecv: string;
var
  Got: RawByteString;
  B: TByteArray;
begin
  Got := '';
  repeat
    B := Client.Recv(65536);
    Got := Got + StrOf(B);
  until B = nil;
  Client.Close;
  FreeAndNil(Client);
  Result := PythonReprBytes(HideDates(Got));
end;

function DoParseDate(const Text: string): string;
var
  Secs: Int64;
  HasTz: Boolean;
  Tz: Integer;
begin
  if not ParseDateToDateTime(Text, Secs, HasTz, Tz) then
    Exit('error');
  Result := IntToStr(Secs) + ' ';
  if HasTz then
    Result := Result + IntToStr(Tz)
  else
    Result := Result + 'None';
end;

function DoResponses(Code: Integer): string;
var
  ShortMsg, LongMsg: string;
begin
  if TBaseHTTPRequestHandler.Responses(Code, ShortMsg, LongMsg) then
    Result := '(' + R(ShortMsg) + ', ' + R(LongMsg) + ')'
  else
    Result := 'None';
end;

function DoCgi(const Verb, Text: string): string;
var
  Addr: TSockAddress;
  H: TCGIHTTPRequestHandler;
begin
  Addr := SocketX.InetAddr('127.0.0.1', 0);
  H := TCGIHTTPRequestHandler.Create(nil, Addr, nil);
  try
    if Verb = 'ispython' then
      Exit(PyBool(H.IsPython(Text)));
    H.Path := Text;
    if H.IsCgi then
      Result := 'True (' + R(H.CgiDir) + ', ' + R(H.CgiRest) + ')'
    else
      Result := 'False None';
  finally
    H.Free;
  end;
end;

function Inner(const Verb: string; const A: TStringArray): string;
var
  H: TSimpleHTTPRequestHandler;
begin
  Result := '';
  if Verb = 'serve' then
    Result := DoServe(A)
  else if Verb = 'name' then
    Result := PyBool(Server.ServerName = GetFqdn('127.0.0.1')) + ' ' +
      PyBool((Server.ServerPort = Server.ServerAddress.Port) and
        (Server.ServerPort > 0))
  else if Verb = 'client' then
  begin
    Connect(KitArg(A, 0, ''));
    Client.Shutdown(SHUT_WR);
  end
  else if Verb = 'hold' then
    Connect(KitArg(A, 0, ''))
  else if Verb = 'handle' then
    Server.HandleRequest
  else if Verb = 'recv' then
    Result := DoRecv
  else if Verb = 'options' then
    Result := DoOptions(ServerKit.KitArg(A, 0, ''))
  else if Verb = 'main' then
    DoMain(ServerKit.KitArg(A, 0, ''))
  else if Verb = 'interrupt' then
  begin
    TMainServer(Server).Interrupted := True;
    Serving.Join;
    FreeAndNil(Serving);
    FreeAndNil(Server);
  end
  else if Verb = 'stop' then
  begin
    Server.Shutdown;
    Serving.Join;
    FreeAndNil(Serving);
  end
  else if Verb = 'close' then
  begin
    Server.ServerClose;
    FreeAndNil(Server);
  end
  else if Verb = 'tree' then
    MakeTree
  else if Verb = 'scripts' then
    MakeScripts
  else if Verb = 'collapse' then
    Result := HttpServer.UrlCollapsePath(KitArg(A, 0, ''))
  else if (Verb = 'iscgi') or (Verb = 'ispython') then
    Result := DoCgi(Verb, KitArg(A, 0, ''))
  else if Verb = 'translate' then
  begin
    H := NewHandler;
    try
      Result := StringReplace(H.TranslatePath(KitArg(A, 0, '')),
        PathDelim, '/', [rfReplaceAll]);
    finally
      H.Free;
    end;
  end
  else if Verb = 'guess' then
  begin
    H := NewHandler;
    try
      Result := H.GuessType(KitArg(A, 0, ''));
    finally
      H.Free;
    end;
  end
  else if Verb = 'datestr' then
  begin
    H := NewHandler;
    try
      SysVersionText := H.SysVersion;
      Result := H.DateTimeString(PyFloat(KitArg(A, 0, '')));
    finally
      H.Free;
    end;
  end
  else if Verb = 'responses' then
    Result := DoResponses(StrToInt(KitArg(A, 0, '')))
  else if Verb = 'parsedate' then
    Result := DoParseDate(KitArg(A, 0, ''))
  else if Verb <> '' then
    raise Exception.Create('unknown verb ' + Verb);
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Got: string;
begin
  try
    Got := Inner(Verb, A);
  except
    on E: Exception do
      if E is EPyError then
        Got := EPyError(E).PyName + ': ' + E.Message
      else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
        Got := Copy(E.ClassName, 8, 100) + ': ' + E.Message
      else
        Got := E.ClassName + ': ' + E.Message;
  end;
  if (Serving <> nil) and ((Verb = 'client') or (Verb = 'hold')) then
    { the thread of the server may be quicker than this one, so what it
      writes counts as part of the next answer }
    Result := Tidy(Got)
  else
    Result := Tidy(TakeLog + Got);
end;

{$IFDEF WINDOWS}
{ a script that the shell of Windows runs }
procedure TestWindowsCgi;
var
  Answer, Shown: string;
begin
  PutFile('cgi-bin/hello.bat', '@echo off'#13#10'echo.'#13#10 +
    'echo hello %REQUEST_METHOD% %PATH_INFO% %QUERY_STRING%'#13#10);
  Step('serve', TStringArray.Create('cgi'));
  Step('client', TStringArray.Create(
    'GET /cgi-bin/hello.bat/x?a=b HTTP/1.0'#13#10#13#10));
  Shown := Step('handle', nil);
  Answer := Step('recv', nil);
  Step('close', nil);
  Check(Pos('hello GET /x a=b', Answer) > 0, 'a batch file: ' + Answer);
  Check(Pos('CGI script exited OK', Shown) > 0,
    'the log of a batch file: ' + Shown);
end;
{$ENDIF}

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  InitCriticalSection(LogLock);
{$IFDEF WINDOWS}
  { mimetypes reads the registry, as in Python, and a program there may have
    given .z a type (application/x-compress on the CI machine). The answers
    come from a system where it has none, which is what guess_type gives. }
  Mimetypes.MimetypesAddType('application/octet-stream', '.z');
{$ENDIF}
  Started := TThrEvent.Create;
  KitRun(STEPS, @Step, nil);
{$IFDEF WINDOWS}
  TestWindowsCgi;
{$ENDIF}
  if Tree <> '' then
    RemoveTree(Tree);
  Started.Free;
  DoneCriticalSection(LogLock);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
