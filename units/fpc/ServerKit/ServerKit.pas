unit ServerKit;

{ ServerKit - a scripted server for the tests of the network clients.

  Own infrastructure, not a Python port: the counterpart of
  src/netscript.py, which describes the scripts. The same script runs in
  Python, where real CPython answers, and here. KitRun performs the steps
  of a golden table and compares the answers; the test program gives it a
  function that performs the verbs of its client. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  TKitStep = record
    C, R: string;              { command and answer; C is '' in a title }
  end;

  { performs a verb and gives repr() of the result, or raises. The verb
    '' closes the client. }
  TKitHandler = function(const Verb: string; const A: TStringArray): string;
  { the text of an exception that is not one of PyErrors; '' if unknown }
  TKitErrorText = function(E: Exception): string;

{ runs Steps, counts in PassCount and FailCount of TestKit }
procedure KitRun(const Steps: array of TKitStep; Handler: TKitHandler;
  ErrorText: TKitErrorText = nil);
{ the answer to one step }
function KitRunStep(const Step: string; Handler: TKitHandler;
  ErrorText: TKitErrorText = nil): string;
{ the port of the running server, -1 without one }
function KitPort: Integer;
{ the path of the running server, when it has a Unix socket }
function KitPath: string;
{ adds a line to what the current step prints }
procedure KitPrint(const Line: string);
{ the certificate that signed the server's, in PEM }
function KitCaCert: string;
{ the certificate of the server and its key, in PEM }
function KitKeyCert: string;
function KitArg(const A: TStringArray; I: Integer;
  const Default: string = ''): string;
function KitBool(B: Boolean): string;
{ '[b''..'', ..]' }
function KitBytesList(const A: TStringArray): string;
function KitStrList(const A: TStringArray): string;

implementation

uses
  StringX, PyErrors, PyAudit, SocketX, Ssl, TestKit;

{$I servercerts.inc}

const
  { seconds that any one wait may take, so that a broken test fails and does
    not hang }
  WAIT = 20;

{ ends a script without an error }
type
  EKitStop = class(Exception);

  { runs on BeginThread: TThread.WaitFor of FPC 3.2.2 can miss the end of
    the thread, see Threading }
  TKitServer = class
  private
    FThread: TThreadID;
    FOps: TStringArray;
    FTls, FQuiet: Boolean;
    { the port of the connection that only ends the waiting }
    FPoke: Integer;
    FListener, FSock, FData, FDListener: TPySocket;
    FContext: TSSLContext;
    FBuf, FLog, FAddress, FHost: string;
    { a listening socket at FHost }
    function Listen: TPySocket;
    function Wrap(var Sock: TPySocket): TPySocket;
    procedure Note(S: string; const Mark: string = '');
    { reads until the first N bytes are what Verb asks for }
    function Take(const Verb: string; N: Integer = 0;
      const Stop: string = ''): string;
    function Text(const S: string): string;
    procedure Perform(const Op: string);
    procedure RunOps;
  public
    Port: Integer;
    Path: string;
    constructor Create(const Script: string; Tls: Boolean;
      const APath: string = ''; const AHost: string = '127.0.0.1');
    destructor Destroy; override;
    procedure WaitFor;
    procedure Execute;
  end;

var
  { one server at a time; the steps of a table share it }
  Server: TKitServer;
  { what the handler printed during the current step }
  Printed: string;

function SplitAt(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  { one position past the end counts as a separator too, for the last part }
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function Unescape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] <> '\' then
      Result := Result + S[I]
    else
    begin
      Inc(I);
      case S[I] of
        'r': Result := Result + #13;
        'n': Result := Result + #10;
        't': Result := Result + #9;
        { a bar separates the arguments of a step, so it needs an escape }
        'p': Result := Result + '|';
        'x':
          begin
            { two digits, as in Python }
            Result := Result + Chr(StrToInt('$' + Copy(S, I + 1, 2)));
            Inc(I, 2);
          end;
      else
        Result := Result + S[I];
      end;
    end;
    Inc(I);
  end;
end;

{ 'N TEXT' }
function Repeated(const S: string; out Count: Integer): string;
var
  P: Integer;
begin
  P := Pos(' ', S);
  Count := StrToInt(Copy(S, 1, P - 1));
  Result := Copy(S, P + 1, MaxInt);
end;

function Times(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) * Count);
  if S <> '' then
    for I := 0 to Count - 1 do
      Move(S[1], Result[I * Length(S) + 1], Length(S));
end;

{ ---- the server ---- }

{ the function that a thread can start with; it only passes on to the object }
function RunServer(P: Pointer): PtrInt;
begin
  TKitServer(P).Execute;
  Result := 0;
end;

function TKitServer.Listen: TPySocket;
begin
  if Pos(':', FHost) > 0 then
    Result := CreateServer(Inet6Addr(FHost, 0), AF_INET6)
  { port 0: the system picks a free one }
  else
    Result := CreateServer(InetAddr(FHost, 0));
end;

constructor TKitServer.Create(const Script: string; Tls: Boolean;
  const APath, AHost: string);
begin
  { a script has one operation on each line }
  FOps := SplitAt(Script, #10);
  FTls := Tls;
  Path := APath;
  FHost := AHost;
  {$IFNDEF WINDOWS}
  if Path <> '' then
  { AF_UNIX: a path in place of an address and a port }
  begin
    FListener := TPySocket.Create(AF_UNIX, SOCK_STREAM);
    FListener.Bind(UnixAddr(Path));
    FListener.Listen;
  end
  else
  {$ENDIF}
  begin
    FListener := Listen;
    Port := FListener.GetSockName.Port;
  end;
  { a client that never comes must not hold the test forever }
  FListener.SetTimeout(WAIT);
  { last, because the thread uses all of the fields above }
  FThread := BeginThread(@RunServer, Self);
end;

procedure TKitServer.WaitFor;
begin
  if FThread <> TThreadID(0) then
    WaitForThreadTerminate(FThread, 0);
  {$IFDEF WINDOWS}
  if FThread <> TThreadID(0) then
    CloseThread(FThread);
  {$ENDIF}
  { so that a second call does nothing }
  FThread := TThreadID(0);
end;

destructor TKitServer.Destroy;
begin
  { the thread must have ended before its sockets are freed }
  WaitFor;
  FSock.Free;
  FData.Free;
  FDListener.Free;
  FListener.Free;
  FContext.Free;
  { the file of a Unix socket is not removed by closing it }
  if Path <> '' then
    DeleteFile(Path);
  inherited Destroy;
end;

function TKitServer.Wrap(var Sock: TPySocket): TPySocket;
var
  Name: string;
  F: TFileStream;
begin
  { made for the first TLS connection only, and used for all of them }
  if FContext = nil then
  begin
    { a certificate chain can only come from a file }
    Name := GetTempFileName(GetTempDir(False), 'kit');
    F := TFileStream.Create(Name, fmCreate);
    F.WriteBuffer(KIT_KEYCERT[1], Length(KIT_KEYCERT));
    F.Free;
    FContext := TSSLContext.Create(PROTOCOL_TLS_SERVER);
    try
      FContext.LoadCertChain(Name);
    finally
      DeleteFile(Name);
    end;
  end;
  { the new socket has taken over the connection, so the old object is only a
    shell }
  Result := FContext.WrapSocket(Sock, True);
  FreeAndNil(Sock);
end;

{ host:port of the server becomes host:<port>, as in netscript.py }
function HidePort(const S: string; Port: Integer): string;
const
  HOSTS: array[0..2] of string = ('127.0.0.1:', 'localhost:', '[::1]:');
var
  I, J, P: Integer;
  Key: string;
begin
  Result := S;
  for I := 0 to High(HOSTS) do
  begin
    Key := HOSTS[I] + IntToStr(Port);
    J := 1;
    while True do
    begin
      P := Pos(Key, Copy(Result, J, MaxInt));
      if P = 0 then
        Break;
      P := P + J - 1;
      J := P + Length(Key);
      { 127.0.0.1:80 inside of 127.0.0.1:8080 is another port }
      if (J <= Length(Result)) and (Result[J] in ['0'..'9']) then
        Continue;
      Result := Copy(Result, 1, P - 1) + HOSTS[I] + '<port>' +
        Copy(Result, J, MaxInt);
      { 6 is the length of <port> }
      J := P + Length(HOSTS[I]) + 6;
    end;
  end;
end;

procedure TKitServer.Note(S: string; const Mark: string);
var
  P: Integer;
begin
  { the FTP client names its own port, which differs in each run: it is kept
    for dconnect, and the log gets a word in its place }
  if (Copy(S, 1, 5) = 'PORT ') or (Copy(S, 1, 5) = 'EPRT ') then
  begin
    P := Pos(#13, S);
    if P > 0 then
    begin
      FAddress := Copy(S, 6, P - 6);
      S := Copy(S, 1, 5) + '<address>' + Copy(S, P, MaxInt);
    end;
  end;
  S := HidePort(S, Port);
  if FLog <> '' then
    FLog := FLog + #10;
  FLog := FLog + Mark + PythonReprBytes(S);
end;

function TKitServer.Take(const Verb: string; N: Integer;
  const Stop: string): string;
var
  More: string;
  Have: Integer;
begin
  { look in what is there, and read more only when that is not enough }
  while True do
  begin
    Have := 0;
    case Verb of
      'line':
        Have := Pos(#10, FBuf);
      'bytes':
        if Length(FBuf) >= N then
          Have := N;
      { the end of a message in SMTP and POP3: a point alone on its line }
      'dot':
        if Copy(FBuf, 1, 3) = '.'#13#10 then
          Have := 3
        else
        begin
          Have := Pos(#13#10'.'#13#10, FBuf);
          if Have > 0 then
            Inc(Have, 4);
        end;
      { the head of an HTTP request ends with an empty line }
      'head':
        begin
          Have := Pos(#13#10#13#10, FBuf);
          if Have > 0 then
            Inc(Have, 3);
        end;
      'until':
        begin
          Have := Pos(Stop, FBuf);
          if Have > 0 then
            Inc(Have, Length(Stop) - 1);
        end;
    end;
    { eof has no case above: it always reads on until the client closes }
    if Have = 0 then
    begin
      More := FSock.RecvStr(65536);
      FBuf := FBuf + More;
      { the client closed: what is left is the answer, whole or not }
      if More = '' then
        Have := Length(FBuf)
      else
        Continue;
    end;
    { the rest stays for the next operation }
    Result := Copy(FBuf, 1, Have);
    Delete(FBuf, 1, Have);
    Exit;
  end;
end;

function TKitServer.Text(const S: string): string;
var
  P: Integer;
begin
  Result := S;
  { the address of the data connection, for the answers to PASV and EPSV }
  if FDListener <> nil then
  begin
    P := FDListener.GetSockName.Port;
    { PASV gives the port as two bytes, the higher one first }
    Result := StringReplace(Result, '%P', Format('127,0,0,1,%d,%d',
      [P shr 8, P and 255]), []);
    Result := StringReplace(Result, '%E', IntToStr(P), []);
  end;
  Result := Unescape(Result);
end;

procedure TKitServer.Perform(const Op: string);
var
  Verb, Arg, Got, More: string;
  Parts: TStringArray;
  P, N: Integer;
  Linger: TByteArray;
  Old: TPySocket;
  Peer: TSockAddress;
begin
  P := Pos(' ', Op + ' ');
  Verb := Copy(Op, 1, P - 1);
  Arg := Copy(Op, P + 1, MaxInt);
  { the operations are those of netscript.py, under the same names }
  case Verb of
    'send':
      FSock.SendAllStr(Text(Arg));
    'rep':
      begin
        Arg := Repeated(Arg, N);
        FSock.SendAllStr(Times(Text(Arg), N));
      end;
    'line', 'dot', 'head', 'eof':
      Note(Take(Verb));
    'bytes':
      Note(Take(Verb, StrToInt(Arg)));
    'until':
      Note(Take(Verb, 0, Unescape(Arg)));
    'quiet':
      FQuiet := True;
    'tls':
      FSock := Wrap(FSock);
    'untls':
      (FSock as TSSLSocket).Unwrap;
    'accept':
      begin
        { a script can take several connections, one after the other }
        FreeAndNil(FSock);
        FBuf := '';
        FSock := FListener.Accept(Peer);
        { not a client but EndServer, see there }
        if (FPoke > 0) and (Peer.Port = FPoke) then
          raise EKitStop.Create('');
        FSock.SetTimeout(WAIT);
        if FTls then
          FSock := Wrap(FSock);
      end;
    'pause':
      Sleep(StrToInt(Arg));
    'reset':
      { the client sees a connection that breaks and does not end properly }
      begin
        { struct linger: two ints, or two shorts on Windows }
        Linger := nil;
        SetLength(Linger, {$IFDEF WINDOWS} 4 {$ELSE} 8 {$ENDIF});
        { on, with a time of 0: closing sends a reset }
        Linger[0] := 1;
        FSock.SetSockOpt(SOL_SOCKET, SO_LINGER, Linger);
        FSock.Close;
        raise EKitStop.Create('');
      end;
    'listen':
      begin
        { a second port for the data, as FTP servers in passive mode have it }
        FreeAndNil(FDListener);
        FDListener := Listen;
        FDListener.SetTimeout(WAIT);
      end;
    'daccept':
      begin
        FreeAndNil(FData);
        FData := FDListener.Accept;
        FData.SetTimeout(WAIT);
      end;
    { active mode: the server connects to the port that the client named }
    'dconnect':
      begin
        { EPRT |1|address|port| against PORT a,b,c,d,high,low }
        if Pos('|', FAddress) > 0 then
          N := StrToInt(SplitAt(FAddress, '|')[3])
        else
        begin
          Parts := SplitAt(FAddress, ',');
          N := StrToInt(Parts[4]) * 256 + StrToInt(Parts[5]);
        end;
        FreeAndNil(FData);
        FData := CreateConnection(FHost, N, WAIT);
      end;
    'dtls':
      FData := Wrap(FData);
    'dsend':
      FData.SendAllStr(Unescape(Arg));
    'drep':
      begin
        Arg := Repeated(Arg, N);
        FData.SendAllStr(Times(Unescape(Arg), N));
      end;
    'dread':
      begin
        Got := '';
        repeat
          More := FData.RecvStr(65536);
          Got := Got + More;
        until More = '';
        Note(Got, 'data ');
      end;
    'dclose':
      begin
        { FData is nil before anything can fail, so the destructor will not
          free it again }
        Old := FData;
        FData := nil;
        try
          if Old is TSSLSocket then
            TSSLSocket(Old).Unwrap;
        finally
          Old.Free;
        end;
      end;
  else
    raise EPyAssertionError.Create(Op);
  end;
end;

procedure TKitServer.RunOps;
var
  I: Integer;
  Rest: string;
begin
  { every script begins with a client }
  Perform('accept');
  for I := 0 to High(FOps) do
    if FOps[I] <> '' then
      Perform(FOps[I]);
  { the client sees the end, and may still send something }
  FSock.Shutdown(SHUT_WR);
  if FSock is TSSLSocket then
    { with TLS the rest is only the shutdown message; what a client may still
      send is not logged }
    repeat
      Rest := FSock.RecvStr(65536);
    until Rest = ''
  else
  begin
    Rest := Take('eof');
    { a rest that nobody expected is shown, so that the test fails }
    if (Rest <> '') and not FQuiet then
      Note(Rest, 'rest ');
  end;
end;

procedure TKitServer.Execute;
begin
  try
    try
      RunOps;
    except
      on E: EPyOSError do
        { the client may leave when it likes };
      on E: EKitStop do
        { reset };
      { into the log and not out of the thread, where nobody would see it }
      on E: Exception do
        FLog := FLog + #10'the server failed: ' + E.Message;
    end;
  finally
    { a client that still reads or connects is to hear of the end }
    if FSock <> nil then
      FSock.Close;
    if FData <> nil then
      FData.Close;
    if FDListener <> nil then
      FDListener.Close;
    FListener.Close;
  end;
end;

{ ---- the steps ---- }

function KitPort: Integer;
begin
  Result := -1;
  if Server <> nil then
    Result := Server.Port;
end;

function KitPath: string;
begin
  { there must be a server }
  Result := Server.Path;
end;

procedure KitPrint(const Line: string);
begin
  Printed := Printed + Line + #10;
end;

function KitCaCert: string;
begin
  Result := KIT_CACERT;
end;

function KitKeyCert: string;
begin
  Result := KIT_KEYCERT;
end;

function KitArg(const A: TStringArray; I: Integer; const Default: string):
  string;
begin
  if I <= High(A) then
    Result := A[I]
  else
    Result := Default;
end;

function KitBool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function ListText(const A: TStringArray; Bytes: Boolean): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    if Bytes then
      Result := Result + PythonReprBytes(A[I])
    else
      Result := Result + PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

function KitBytesList(const A: TStringArray): string;
begin
  Result := ListText(A, True);
end;

function KitStrList(const A: TStringArray): string;
begin
  Result := ListText(A, False);
end;

function EndServer(Handler: TKitHandler): string;
var
  Poke: TPySocket;
  Addr: TSockAddress;
begin
  { '' closes the client first, because the server waits for its end }
  try
    Handler('', nil);
  except
    on E: EPyOSError do
      { it may be closed already };
  end;
  Result := '';
  { nothing to end }
  if Server = nil then
    Exit;
  if (Server.FSock = nil) and (Server.Path = '') then
  begin
    { nobody came, or the server has not seen it yet; let it stop waiting }
    Poke := nil;
    try
      try
        if Pos(':', Server.FHost) > 0 then
        begin
          Poke := TPySocket.Create(AF_INET6, SOCK_STREAM);
          Poke.Bind(Inet6Addr(Server.FHost, 0));
          Addr := Inet6Addr(Server.FHost, Server.Port);
        end
        else
        begin
          Poke := TPySocket.Create(AF_INET, SOCK_STREAM);
          Poke.Bind(InetAddr(Server.FHost, 0));
          Addr := InetAddr(Server.FHost, Server.Port);
        end;
        { its port is known before it connects, so the server can tell it from
          a client that comes at the same time }
        Server.FPoke := Poke.GetSockName.Port;
        Poke.SetTimeout(WAIT);
        Poke.Connect(Addr);
      except
        on E: EPyOSError do
          { it stopped already };
      end;
    finally
      Poke.Free;
    end;
  end;
  { the log is only complete when the thread is done }
  Server.WaitFor;
  Result := Server.FLog;
  FreeAndNil(Server);
end;

{ ---- audit events ---- }

var
  { the events whose names begin with this are recorded }
  AuditPrefix, AuditVeto, AuditLog: string;
  AuditOn, AuditHooked: Boolean;
  MainThread: TThreadID;

procedure AuditHook(const Event: string; const Args: array of const);
var
  Line: string;
  P: Integer;
begin
  if not AuditOn or (Copy(Event, 1, Length(AuditPrefix)) <> AuditPrefix) or
    (GetCurrentThreadId <> MainThread) then
    Exit;
  Line := PyAudit.AuditArgsRepr(Args);
  { the client itself }
  if Copy(Line, 1, 2) = '(<' then
  begin
    P := Pos('>', Line);
    Line := '(self' + Copy(Line, P + 1, MaxInt);
  end;
  if AuditLog <> '' then
    AuditLog := AuditLog + #10;
  AuditLog := AuditLog + Event + Line;
  if Event = AuditVeto then
    raise EPyValueError.Create('veto');
end;

procedure AuditStart(const Prefix: string);
begin
  if not AuditHooked then
  begin
    MainThread := GetCurrentThreadId;
    PyAudit.AuditAddHook(@AuditHook);
    AuditHooked := True;
  end;
  AuditPrefix := Prefix;
  AuditVeto := '';
  AuditLog := '';
  AuditOn := True;
end;

function AuditStop: string;
begin
  AuditOn := False;
  AuditVeto := '';
  Result := StringReplace(AuditLog, IntToStr(KitPort), '<port>',
    [rfReplaceAll]);
end;

{ ---- steps ---- }

function KitRunStep(const Step: string; Handler: TKitHandler;
  ErrorText: TKitErrorText): string;
var
  P, I: Integer;
  Verb, Rest: string;
  Args: TStringArray;
begin
  P := Pos('|', Step + '|');
  Verb := Copy(Step, 1, P - 1);
  Rest := Copy(Step, P + 1, MaxInt);
  Result := '';
  Printed := '';
  if (Verb = 'server') or (Verb = 'tlsserver') or (Verb = 'unixserver') or
    (Verb = 'server6') then
  begin
    { a step for a new server ends the old one }
    EndServer(Handler);
    if Verb = 'unixserver' then
      Server := TKitServer.Create(Rest, False, GetTempFileName)
    else if Verb = 'server6' then
      Server := TKitServer.Create(Rest, False, '', '::1')
    else
      Server := TKitServer.Create(Rest, Verb = 'tlsserver');
  end
  else if Verb = 'end' then
    Result := EndServer(Handler)
  else if Verb = 'audit' then
    AuditStart(Rest)
  else if Verb = 'audited' then
    Result := AuditStop
  else if Verb = 'veto' then
    AuditVeto := Rest
  else
  begin
    { a verb without a bar gets no arguments at all }
    Args := nil;
    if Rest <> '' then
      Args := SplitAt(Rest, '|');
    for I := 0 to High(Args) do
      { after the split, so that \p can stand for a bar inside of an argument
        }
      Args[I] := Unescape(Args[I]);
    try
      Result := Handler(Verb, Args);
    except
      { an exception is an answer too, written as Python shows it }
      on E: Exception do
      begin
        { what the handler had already put into its result }
        Result := '';
        if ErrorText <> nil then
          Result := ErrorText(E);
        if Result = '' then
          if E is EPyError then
            { the name that Python gives the error }
            Result := EPyError(E).PyName + ': ' + E.Message
          else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
            Result := Copy(E.ClassName, 8, 100) + ': ' + E.Message
          else
            Result := E.ClassName + ': ' + E.Message;
      end;
    end;
    { what was printed comes before the result, as on a screen }
    Result := Printed + Result;
  end;
end;

function HaveIPv6: Boolean;
begin
  try
    { the only sure test is to listen there }
    CreateServer(Inet6Addr('::1', 0), AF_INET6).Free;
    Result := True;
  except
    on E: EPyOSError do
      Result := False;
  end;
end;

procedure KitRun(const Steps: array of TKitStep; Handler: TKitHandler;
  ErrorText: TKitErrorText);
var
  I: Integer;
  Title, Got: string;
begin
  { a title says for which systems the steps after it are meant }
  Title := '';
  for I := 0 to High(Steps) do
    if Steps[I].C = '' then
      Title := Steps[I].R
    {$IFDEF WINDOWS}
    else if Pos('(Unix)', Title) > 0 then
      Continue
    {$ENDIF}
    else if (Pos('(IPv6)', Title) > 0) and not HaveIPv6 then
      Continue
    else
    begin
      Got := KitRunStep(Steps[I].C, Handler, ErrorText);
      if Got = Steps[I].R then
        Inc(PassCount)
      else
      begin
        Inc(FailCount);
        WriteLn('FAIL ', Title, ': ', Steps[I].C);
        WriteLn('  got:  ', Got);
        WriteLn('  want: ', Steps[I].R);
      end;
    end;
end;

end.
