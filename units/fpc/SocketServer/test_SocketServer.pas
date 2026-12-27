program test_SocketServer;

{ Console test runner for SocketServer. The steps in socketserver_goldens.inc
  ran in real CPython 3.12 first; src/socketserver_goldens.py explains them.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyTypes, PyErrors, PyIO,
  StringX, SocketX, Threading, TestKit, ServerKit, SocketServer;

{$I socketserver_goldens.inc}

const
  WAIT = 20;

type
  TServerClass = class of TBaseServer;

  TBase = class(TBaseRequestHandler)
  public
    procedure Setup; override;
    procedure Handle; override;
    procedure Finish; override;
  end;

  TFail = class(TBase)
  public
    procedure Handle; override;
  end;

  TFailSetup = class(TBase)
  public
    procedure Setup; override;
  end;

  TFailFinish = class(TBase)
  public
    procedure Finish; override;
  end;

  TFailEmpty = class(TBase)
  public
    procedure Handle; override;
  end;

  TQuit = class(TBase)
  public
    procedure Handle; override;
  end;

  TLogged = class(TStreamRequestHandler)
  public
    procedure Setup; override;
    procedure Finish; override;
  end;

  TEcho = class(TLogged)
  public
    procedure Handle; override;
  end;

  TPlain = class(TStreamRequestHandler)
  public
    procedure Handle; override;
  end;

  TOnce = class(TLogged)
  public
    procedure Handle; override;
  end;

  TSlow = class(TOnce)
  protected
    procedure InitAttributes; override;
  end;

  TBuffered = class(TLogged)
  protected
    procedure InitAttributes; override;
  public
    procedure Handle; override;
  end;

  TInfo = class(TLogged)
  public
    procedure Handle; override;
  end;

  TGate = class(TLogged)
  public
    procedure Handle; override;
  end;

  TStop = class(TLogged)
  public
    procedure Handle; override;
  end;

  TDgram = class(TDatagramRequestHandler)
  public
    procedure Setup; override;
    procedure Handle; override;
    procedure Finish; override;
  end;

  TPlainDgram = class(TDatagramRequestHandler)
  public
    procedure Handle; override;
  end;

  TMute = class(TDatagramRequestHandler)
  end;

  { the servers whose hooks write a log; the body is the same for both,
    which a mix-in would do in Python }
  {$DEFINE DECLARATION}
  THookedTCP = class(TTCPServer)
  {$I socketserver_hooks.inc}
  end;

  THookedUDP = class(TUDPServer)
  {$I socketserver_hooks.inc}
  end;
  {$UNDEF DECLARATION}

  THookedThreadingTCP = class(THookedTCP)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  THookedThreadingUDP = class(THookedUDP)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  THookedForkingTCP = class(THookedTCP)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  THookedForkingUDP = class(THookedUDP)
  protected
    class function Concurrency: TServerConcurrency; override;
  end;

  TServeThread = class(TThrThread)
  public
    procedure Run; override;
  end;

  TName = record
    { what shows in a text, and the name instead }
    Shown, Name: string;
  end;

  TLogPart = record
    Client, Text: string;
  end;

  TClient = record
    Name: string;
    Sock: TPySocket;
  end;

var
  Server: TBaseServer = nil;
  Kind, Options, Served: string;
  Serviced: Boolean = False;
  Thread: TServeThread = nil;
  Taken: TPySocket = nil;
  Gate: TThrEvent;
  Lock: TThrLock;
  Names: array of TName;
  Paths: TStringArray;
  Logs: array of TLogPart;
  Clients: array of TClient;

threadvar
  { the number of the client in Names, plus 1, in the thread of a request }
  LogClient: Integer;

{ repr() of the few timeouts there are }
function FloatText(const T: Double): string;
begin
  Result := FloatToStr(T);
  if Frac(T) = 0 then
    Result := Result + '.0';
end;

function HasOption(const Name: string): Boolean;
begin
  Result := Pos(',' + Name + ',', ',' + Options + ',') > 0;
end;

{ the value of NAME=VALUE, in the text of Python }
function OptionValue(const Name, Default: string): string;
var
  S: string;
  P: Integer;
begin
  S := ',' + Options + ',';
  P := Pos(',' + Name + '=', S);
  if P = 0 then
    Exit(Default);
  S := Copy(S, P + Length(Name) + 2, MaxInt);
  Result := Copy(S, 1, Pos(',', S) - 1);
end;

{ ---- names and the log ---- }

function Hide(const Text: string): string;
var
  I: Integer;
begin
  Result := Text;
  for I := 0 to High(Names) do
    if Names[I].Shown[1] = ',' then
      Result := StringReplace(Result, Names[I].Shown,
        ', <' + Names[I].Name + '>)', [rfReplaceAll])
    else
      Result := StringReplace(Result, Names[I].Shown,
        '<' + Names[I].Name + '>', [rfReplaceAll]);
end;

procedure AddName(const Address: TSockAddress; const Name: string);
var
  Shown: string;
begin
  if Address.Shape = asUnix then
    Shown := Address.Path
  else
    Shown := Format(', %d)', [Address.Port]);
  if Shown = '' then
    Exit;
  Lock.Acquire;
  try
    SetLength(Names, Length(Names) + 1);
    Names[High(Names)].Shown := Shown;
    Names[High(Names)].Name := Name;
  finally
    Lock.Release;
  end;
end;

function NameOf(const Address: TSockAddress): string;
begin
  Lock.Acquire;
  try
    Result := Hide(AddrRepr(Address));
  finally
    Lock.Release;
  end;
end;

procedure NoteClient(const Address: TSockAddress);
var
  I: Integer;
begin
  Lock.Acquire;
  try
    for I := 0 to High(Names) do
      if Pos(Names[I].Shown, AddrRepr(Address)) > 0 then
        LogClient := I + 1;
  finally
    Lock.Release;
  end;
end;

{ leaves out the lines of the traceback }
function NoFrames(const Text: string): string;
var
  Line: string;
begin
  Result := '';
  for Line in Text.Split([#10]) do
    if (Pos('Traceback ', Line) <> 1) and (Pos('  ', Line) <> 1) then
      Result := Result + Line + #10;
  SetLength(Result, Length(Result) - 1);
end;

procedure Log(const Text: string);
begin
  Lock.Acquire;
  try
    SetLength(Logs, Length(Logs) + 1);
    if LogClient > 0 then
      Logs[High(Logs)].Client := Names[LogClient - 1].Name;
    Logs[High(Logs)].Text := Text;
  finally
    Lock.Release;
  end;
end;

{ the entries by client, those of the server's own thread first }
function TakeLog: string;
var
  I: Integer;
  C: Char;
  Key: string;
begin
  Result := '';
  Lock.Acquire;
  try
    for C := Pred('a') to 'c' do
    begin
      Key := '';
      if C >= 'a' then
        Key := C;
      for I := 0 to High(Logs) do
        if Logs[I].Client = Key then
        begin
          if Result <> '' then
            Result := Result + #10;
          if Key <> '' then
            Result := Result + Key + ' ';
          Result := Result + Logs[I].Text;
        end;
    end;
    Logs := nil;
  finally
    Lock.Release;
  end;
end;

{ ---- handlers ---- }

procedure TBase.Setup;
begin
  Log('setup');
  inherited Setup;
end;

procedure TBase.Handle;
begin
  Log('handle ' + NameOf(ClientAddress) + ' ' +
    KitBool(Server = test_SocketServer.Server));
end;

procedure TBase.Finish;
begin
  Log('finish');
  inherited Finish;
end;

procedure TFail.Handle;
begin
  inherited Handle;
  raise EPyValueError.Create('boom');
end;

procedure TFailSetup.Setup;
begin
  inherited Setup;
  raise EPyValueError.Create('no setup');
end;

procedure TFailFinish.Finish;
begin
  inherited Finish;
  raise EPyKeyError.Create('''no finish''');
end;

procedure TFailEmpty.Handle;
begin
  raise EPyRuntimeError.Create('');
end;

procedure TQuit.Handle;
begin
  inherited Handle;
  raise EAbort.Create('bye');
end;

procedure TLogged.Setup;
begin
  Log('setup');
  inherited Setup;
end;

procedure TLogged.Finish;
begin
  Log('finish');
  inherited Finish;
end;

procedure EchoLines(Handler: TStreamRequestHandler);
var
  Line: string;
begin
  Line := Handler.ReadLine;
  while Line <> '' do
  begin
    Handler.WFile.WriteStr(UpperCase(Line));
    Line := Handler.ReadLine;
  end;
end;

procedure TEcho.Handle;
begin
  Log('handle');
  EchoLines(Self);
end;

procedure TPlain.Handle;
begin
  EchoLines(Self);
end;

procedure TOnce.Handle;
begin
  Log('handle ' + PythonReprBytes(ReadLine));
  WFile.WriteStr('done'#10);
end;

procedure TSlow.InitAttributes;
begin
  Timeout := 0.1;
end;

procedure TBuffered.InitAttributes;
begin
  WBufSize := -1;
  RBufSize := 0;
  DisableNagleAlgorithm := True;
  Timeout := 5;
end;

procedure TBuffered.Handle;
begin
  Log('handle ' + KitBool(Connection.GetSockOpt(IPPROTO_TCP, TCP_NODELAY) <>
    0) + ' ' + FloatText(Connection.GetTimeout));
  WFile.WriteStr('one ');
  WFile.WriteStr('two'#10);
end;

procedure TInfo.Handle;
const
  CALLS: array[0..6] of string = ('read', 'tell', 'readline', 'isatty',
    'flush', 'close', 'flush');
var
  Name, S: string;
begin
  Log('same ' + KitBool(Connection = Request.Sock));
  Log('write ' + IntToStr(WFile.WriteStr('abc')));
  Log('write ' + IntToStr(WFile.WriteStr('')));
  Log(Format('about %s %s %s %s %s', [KitBool(WFile.Writable),
    KitBool(WFile.Readable), KitBool(WFile.Seekable), KitBool(WFile.Closed),
    KitBool(WFile.Fileno = Connection.Fileno)]));
  for Name in CALLS do
  begin
    S := 'None';
    try
      case Name of
        'read': WFile.Read;
        'tell': WFile.Tell;
        'readline': WFile.ReadLine;
        'isatty': S := KitBool(WFile.IsATty);
        'flush': WFile.Flush;
        'close': WFile.Close;
      end;
    except
      on E: EPyError do
        S := E.PyName + ': ' + E.Message;
    end;
    Log(Name + ' ' + S);
  end;
  WFile.WriteStr('def');
  Log('written');
end;

procedure TGate.Handle;
begin
  WFile.WriteStr('waiting'#10);
  Gate.Wait(WAIT);
  WFile.WriteStr('gone'#10);
end;

procedure TStop.Handle;
begin
  Server.Shutdown;
  WFile.WriteStr('stopped'#10);
end;

procedure TDgram.Setup;
begin
  Log('setup');
  inherited Setup;
end;

procedure TDgram.Handle;
var
  Line: TByteArray;
begin
  Log('handle ' + NameOf(ClientAddress) + ' ' + PythonReprBytes(BytesToRaw(Packet)) +
    ' ' + KitBool(Socket = Server.Socket));
  Line := RFile.ReadLine;
  while Line <> nil do
  begin
    WFile.WriteStr(UpperCase(BytesToRaw(Line)));
    Line := RFile.ReadLine;
  end;
end;

procedure TDgram.Finish;
begin
  Log('finish');
  inherited Finish;
end;

procedure TPlainDgram.Handle;
begin
  WFile.WriteStr(UpperCase(BytesToRaw(RFile.Read)));
end;

{ ---- servers ---- }

procedure SetAttributes(S: TBaseServer);
begin
  S.AllowReuseAddress := OptionValue('allow_reuse_address', '') = 'True';
  S.AllowReusePort := OptionValue('allow_reuse_port', '') = 'True';
  S.DaemonThreads := OptionValue('daemon_threads', '') = 'True';
  S.BlockOnClose := OptionValue('block_on_close', '') <> 'False';
  if OptionValue('timeout', '') <> '' then
    S.Timeout := StrToFloat(OptionValue('timeout', ''));
  S.RequestQueueSize := StrToInt(OptionValue('request_queue_size', '5'));
  S.MaxPacketSize := StrToInt(OptionValue('max_packet_size', '8192'));
  {$IFDEF UNIX}
  S.MaxChildren := StrToInt(OptionValue('max_children', '40'));
  if Pos('_unix', Kind) > 0 then
    S.AddressFamily := AF_UNIX;
  {$ENDIF}
end;

{$MACRO ON}
{$DEFINE HOOKED := THookedTCP}
{$I socketserver_hooks.inc}
{$DEFINE HOOKED := THookedUDP}
{$I socketserver_hooks.inc}

class function THookedThreadingTCP.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

class function THookedThreadingUDP.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

class function THookedForkingTCP.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;

class function THookedForkingUDP.Concurrency: TServerConcurrency;
begin
  Result := scForking;
end;

{ ---- the verbs ---- }

function HandlerOf(const Name: string): TRequestHandlerClass;
begin
  case Name of
    'base': Result := TBase;
    'fail': Result := TFail;
    'failsetup': Result := TFailSetup;
    'failfinish': Result := TFailFinish;
    'failempty': Result := TFailEmpty;
    'quit': Result := TQuit;
    'echo': Result := TEcho;
    'plain': Result := TPlain;
    'once': Result := TOnce;
    'slow': Result := TSlow;
    'buffered': Result := TBuffered;
    'info': Result := TInfo;
    'gate': Result := TGate;
    'stop': Result := TStop;
    'dgram': Result := TDgram;
    'plaindgram': Result := TPlainDgram;
    'mute': Result := TMute;
  else
    raise Exception.Create('no handler ' + Name);
  end;
end;

function ServerOf(const Name: string): TServerClass;
begin
  case Name of
    '*tcp': Result := TTCPServer;
    '*udp': Result := TUDPServer;
    '*thread_tcp': Result := TThreadingTCPServer;
    '*thread_udp': Result := TThreadingUDPServer;
    'tcp', 'tcp_unix': Result := THookedTCP;
    'udp', 'udp_unix': Result := THookedUDP;
    'thread_tcp': Result := THookedThreadingTCP;
    'thread_udp': Result := THookedThreadingUDP;
    'fork_tcp': Result := THookedForkingTCP;
    'fork_udp': Result := THookedForkingUDP;
    {$IFDEF UNIX}
    '*fork_tcp': Result := TForkingTCPServer;
    '*fork_udp': Result := TForkingUDPServer;
    '*tcp_unix': Result := TUnixStreamServer;
    '*udp_unix': Result := TUnixDatagramServer;
    '*thread_tcp_unix': Result := TThreadingUnixStreamServer;
    '*thread_udp_unix': Result := TThreadingUnixDatagramServer;
    '*fork_tcp_unix': Result := TForkingUnixStreamServer;
    '*fork_udp_unix': Result := TForkingUnixDatagramServer;
    {$ENDIF}
  else
    raise Exception.Create('no server ' + Name);
  end;
end;

{ an address of the family of the server }
function NewAddress: TSockAddress;
begin
  Result := InetAddr('127.0.0.1', 0);
  if Pos('_unix', Kind) = 0 then
    Exit;
  SetLength(Paths, Length(Paths) + 1);
  Paths[High(Paths)] := Format('%ssocketserver%d_%d', [GetTempDir,
    GetProcessID, Length(Paths)]);
  Result := UnixAddr(Paths[High(Paths)]);
end;

procedure NewServer(const AKind, Handler, AOptions: string);
var
  Address: TSockAddress;
  Bind: Boolean;
begin
  Kind := AKind;
  Options := AOptions;
  Address := NewAddress;
  if Address.Shape = asUnix then
    AddName(Address, 'server');
  if HasOption('taken') then
  begin
    Taken := CreateServer(Address);
    Address := Taken.GetSockName;
  end;
  Bind := not HasOption('nobind') and not HasOption('noactivate');
  if (Address.Shape = asInet) and not HasOption('taken') then
    { this constructor needs a test as well }
    Server := ServerOf(Kind).Create(Address.Host, Address.Port,
      HandlerOf(Handler), Bind)
  else
    Server := ServerOf(Kind).Create(Address, HandlerOf(Handler), Bind);
  if HasOption('noactivate') then
    Server.ServerBind;
  if (Address.Shape = asInet) and (Server.ServerAddress.Port <> 0) then
    AddName(Server.ServerAddress, 'server');
end;

function TimeText(const T: Double): string;
begin
  if T = TimeoutNone then
    Result := 'None'
  else if Frac(T) = 0 then
    Result := IntToStr(Trunc(T))
  else
    Result := FloatText(T);
end;

function Attributes: string;
begin
  Result := 'AF_INET';
  if Server.AddressFamily <> AF_INET then
    Result := 'AF_UNIX';
  if Server.SocketType = SOCK_DGRAM then
    Result := Result + ' SOCK_DGRAM'
  else
    Result := Result + ' SOCK_STREAM';
  Result := Result + ' timeout=' + TimeText(Server.Timeout) +
    ' request_queue_size=' + IntToStr(Server.RequestQueueSize) +
    ' allow_reuse_address=' + KitBool(Server.AllowReuseAddress) +
    ' allow_reuse_port=' + KitBool(Server.AllowReusePort);
  if Server is TUDPServer then
    Result := Result + ' max_packet_size=' + IntToStr(Server.MaxPacketSize);
  if Pos('thread', Kind) > 0 then
    Result := Result + ' daemon_threads=' + KitBool(Server.DaemonThreads);
  {$IFDEF UNIX}
  if Pos('fork', Kind) > 0 then
    Result := Result + ' max_children=' + IntToStr(Server.MaxChildren);
  {$ENDIF}
  if (Pos('fork', Kind) > 0) or (Pos('thread', Kind) > 0) then
    Result := Result + ' block_on_close=' + KitBool(Server.BlockOnClose);
end;

procedure SetAttribute(const Name, Value: string);
begin
  case Name of
    'timeout': Server.Timeout := StrToFloat(Value);
    'socket_timeout': Server.Socket.SetTimeout(StrToFloat(Value));
  end;
end;

procedure NewClient(const Name: string);
var
  Sock: TPySocket;
begin
  Sock := TPySocket.Create(Server.AddressFamily, Server.SocketType);
  SetLength(Clients, Length(Clients) + 1);
  Clients[High(Clients)].Name := Name;
  Clients[High(Clients)].Sock := Sock;
  Sock.SetTimeout(WAIT);
  if Server is TUDPServer then
    Sock.Bind(NewAddress);
  { the address is known before a server can log it }
  if Server.AddressFamily = AF_INET then
  begin
    if not (Server is TUDPServer) then
      Sock.Bind(NewAddress);
  end;
  AddName(Sock.GetSockName, Name);
  Sock.Connect(Server.ServerAddress);
end;

function ClientSock(const Name: string): TPySocket;
var
  I: Integer;
begin
  for I := 0 to High(Clients) do
    if Clients[I].Name = Name then
      Exit(Clients[I].Sock);
  raise Exception.Create('no client ' + Name);
end;

function ReadClientLine(Sock: TPySocket): string;
var
  S: string;
begin
  Result := '';
  repeat
    S := Sock.RecvStr(1);
    Result := Result + S;
  until (S = '') or (S = #10);
  Result := PythonReprBytes(Result);
end;

function ReadClient(Sock: TPySocket): string;
var
  S: string;
begin
  Result := Sock.RecvStr(65536);
  if not (Server is TUDPServer) and (Result <> '') then
    repeat
      S := Sock.RecvStr(65536);
      Result := Result + S;
    until S = '';
  Result := PythonReprBytes(Result);
end;

procedure TServeThread.Run;
begin
  try
    Server.ServeForever(0.02);
    Served := '';
  except
    on E: EAbort do
      Served := 'SystemExit: ' + E.Message;
    on E: EPyError do
      Served := E.PyName + ': ' + E.Message;
  end;
end;

function Over: string;
begin
  Thread.Join(WAIT);
  Check(not Thread.IsAlive, 'the server ends');
  FreeAndNil(Thread);
  Result := Served;
  if Serviced then
    Result := Result + ' served';
end;

{ every request that a handler thread took has been closed }
function AllClosed: Boolean;
var
  I, Open: Integer;
begin
  Open := 0;
  Lock.Acquire;
  try
    for I := 0 to High(Logs) do
      if Copy(Logs[I].Text, 1, 16) = 'process_request ' then
        Inc(Open)
      else if Logs[I].Text = 'close_request' then
        Dec(Open);
  finally
    Lock.Release;
  end;
  Result := Open <= 0;
end;

procedure EndAll;
var
  I: Integer;
begin
  Gate.SetEvent;
  for I := 0 to High(Clients) do
    Clients[I].Sock.Close;
  if Thread <> nil then
  begin
    Server.Shutdown;
    Over;
  end;
  { a server that does not wait for its threads must outlive them }
  I := 0;
  while (I < 500) and not AllClosed do
  begin
    Sleep(2);
    Inc(I);
  end;
  FreeAndNil(Server);
  FreeAndNil(Taken);
  for I := 0 to High(Clients) do
    Clients[I].Sock.Free;
  for I := 0 to High(Paths) do
    DeleteFile(Paths[I]);
  Clients := nil;
  Paths := nil;
  Names := nil;
  Logs := nil;
  Serviced := False;
  Gate.Clear;
end;

function DoStep(const Verb: string; const A: TStringArray): string;
var
  Text: string;
begin
  Result := '';
  Text := KitArg(A, 0);
  case Verb of
    '': EndAll;
    'new':
      begin
        NewServer(Text, KitArg(A, 1), KitArg(A, 2));
        Result := AddrRepr(Server.ServerAddress);
      end;
    'attrs': Result := Attributes;
    'socket':
      begin
        { Windows does not know SO_ACCEPTCONN of a datagram socket }
        Text := '-';
        if not (Server is TUDPServer) then
          Text := KitBool(Server.Socket.GetSockOpt(SOL_SOCKET,
            SO_ACCEPTCONN) <> 0);
        Result := KitBool(Server.Socket.GetSockOpt(SOL_SOCKET,
          SO_REUSEADDR) <> 0) + ' ' + Text + ' ' +
          KitBool(Server.Fileno = Server.Socket.Fileno);
      end;
    {$IFDEF UNIX}
    'reuseport':
      Result := KitBool(Server.Socket.GetSockOpt(SOL_SOCKET,
        SO_REUSEPORT) <> 0);
    'active': Result := IntToStr(Server.ActiveChildren);
    'collect':
      begin
        Server.CollectChildren(Text = '1');
        Result := IntToStr(Server.ActiveChildren);
      end;
    {$ENDIF}
    'set': SetAttribute(Text, KitArg(A, 1));
    'client': NewClient(Text);
    'send': ClientSock(Text).SendAllStr(KitArg(A, 1));
    'line': Result := ReadClientLine(ClientSock(Text));
    'recv': Result := ReadClient(ClientSock(Text));
    'shut': ClientSock(Text).Shutdown(SHUT_WR);
    'close': ClientSock(Text).Close;
    'handle': Server.HandleRequest;
    'serve':
      begin
        Thread := TServeThread.Create;
        Thread.Start;
      end;
    'stop':
      begin
        Server.Shutdown;
        Result := Over;
      end;
    'over': Result := Over;
    'gate': Gate.SetEvent;
    'shutserver':
      begin
        Server.ServerClose;
        Result := KitBool(Server.Fileno < 0);
      end;
    'log': Result := TakeLog;
  else
    Result := 'unknown verb';
  end;
  Result := Hide(Result);
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is EAbort then
    Result := 'SystemExit: ' + E.Message;
end;

{ HandleError of the module itself, on the standard error stream }
procedure CheckStderr;
var
  Name: string;
  Saved: Text;
  F: Text;
  S, Line: string;
begin
  Name := GetTempDir + Format('socketserver%d_err', [GetProcessID]);
  NewServer('*tcp', 'failempty', '');
  Saved := ErrOutput;
  Assign(ErrOutput, Name);
  Rewrite(ErrOutput);
  try
    try
      raise EPyValueError.Create('boom');
    except
      on E: Exception do
        Server.HandleError(nil, InetAddr('127.0.0.1', 80), E);
    end;
  finally
    Close(ErrOutput);
    ErrOutput := Saved;
  end;
  EndAll;
  S := '';
  Assign(F, Name);
  Reset(F);
  while not Eof(F) do
  begin
    ReadLn(F, Line);
    if Pos('  ', Line) <> 1 then
      S := S + Line + '|';
  end;
  Close(F);
  DeleteFile(Name);
  CheckStr(StringOfChar('-', 40) + '|Exception occurred during processing ' +
    'of request from (''127.0.0.1'', 80)|' +
    'Traceback (most recent call last):|ValueError: boom|' +
    StringOfChar('-', 40) + '|', S, 'HandleError');
end;

begin
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  Gate := TThrEvent.Create;
  Lock := TThrLock.Create;
  KitRun(STEPS, @DoStep, @ErrorText);
  CheckStderr;
  Lock.Free;
  Gate.Free;
  Halt(TestFinish);
end.
