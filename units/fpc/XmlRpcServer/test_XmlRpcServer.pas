program test_XmlRpcServer;

{ Console test runner for XmlRpcServer. The steps in
  xmlrpcserver_goldens.inc are performed as src/xmlrpcserver_goldens.py did
  in real CPython 3.12, with the same functions and instances. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$interfaces corba}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyTypes, PyErrors, StringX, Re,
  SocketX, SocketServer, HttpServer, Subprocess, TestKit, ServerKit, XmlRpc,
  XmlRpcValues, XmlRpcServer;

{$I xmlrpcserver_goldens.inc}

{ ---- what the servers offer ---- }

function Add(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  if Params[0].Kind = xrStr then
    Result := XrMkStr(Params[0].AsStr + Params[1].AsStr)
  else
    Result := XrMkInt(Params[0].AsInt + Params[1].AsInt);
end;

function Opt(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := XrMkList([Params[0], XrMkInt(2), XrMkStr('x, y')]);
  if Length(Params) > 1 then
    Result.Items[1] := Params[1];
end;

function Rest(const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  Others: TXmlRpcValue;
begin
  Others := XrMkList(Copy(Params, 1, MaxInt));
  Result := XrMkList([Params[0], Others]);
end;

function None(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Check(Params = nil, 'no parameters');
  Result := XrMkNone;
end;

function Boom(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  case Params[0].AsStr of
    'fault': raise EXmlRpcFault.Create(7, 'my fault');
    'value': raise EPyValueError.Create('bad <value>');
    'key': raise EPyKeyError.Create('''k''');
  else
    raise EPyError.Create(Params[0].AsStr);
  end;
  Result := XrMkNone;
end;

function One(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := XrMkInt(Length(Params));
end;

function Same(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := Params[0];
end;

{$M+}
type
  TInner = class
  published
    function Deep(const Params: TXmlRpcValueArray): TXmlRpcValue;
    function _hidden(const Params: TXmlRpcValueArray): TXmlRpcValue;
  end;

  TPlain = class
  private
    FSub: TInner;
  public
    constructor Create;
    destructor Destroy; override;
  published
    function Hello(const Params: TXmlRpcValueArray): TXmlRpcValue;
    function Zero(const Params: TXmlRpcValueArray): TXmlRpcValue;
    function _private(const Params: TXmlRpcValueArray): TXmlRpcValue;
    property Sub: TInner read FSub;
  end;

  TDispatching = class(TObject, IXmlRpcDispatch)
  public
    function DispatchCall(const Method: string;
      const Params: TXmlRpcValueArray): TXmlRpcValue;
  end;

  TListing = class(TDispatching, IXmlRpcListMethods, IXmlRpcMethodHelp)
  public
    function ListMethods: TStringArray;
    function MethodHelp(const Method: string): string;
  end;

  TArguments = class(TListing, IXmlRpcMethodArgString)
  public
    function GetMethodArgString(const Method: string): string;
  end;

  TShown = class(TPlain, IXmlRpcMethodArgString)
  public
    function GetMethodArgString(const Method: string): string;
  end;
{$M-}

function TInner.Deep(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := XrMkInt(Params[0].AsInt * 2);
end;

function TInner._hidden(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := One(Params);
end;

constructor TPlain.Create;
begin
  inherited Create;
  FSub := TInner.Create;
end;

destructor TPlain.Destroy;
begin
  FSub.Free;
  inherited Destroy;
end;

function TPlain.Hello(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := XrMkStr('hello ' + Params[0].AsStr);
end;

function TPlain.Zero(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := One(Params);
end;

function TPlain._private(const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := One(Params);
end;

function TDispatching.DispatchCall(const Method: string;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  Args: TXmlRpcValue;
begin
  if Method = 'bad' then
    raise EPyValueError.Create('bad method');
  Args := XrMkList(Params);
  Result := XrMkList([XrMkStr(Method), Args]);
end;

function TListing.ListMethods: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 'zz';
  Result[1] := 'add';
  Result[2] := 'ask';
  Result[3] := 'bare';
end;

function TListing.MethodHelp(const Method: string): string;
begin
  Result := '';
  if Method <> 'bare' then
    Result := ' help for ' + Method + #10' x';
end;

function TArguments.GetMethodArgString(const Method: string): string;
begin
  Result := '';
  if Method <> 'bare' then
    Result := '(args <of> ' + Method + ')';
end;

function TShown.GetMethodArgString(const Method: string): string;
begin
  Check(Method <> '', 'a method');
  Result := '(?)';
end;

procedure RegisterAll(D: TXmlRpcDispatcher; const Opts: string);
const
  SameDoc = 'Returns the value.'#10#10 +
    '    http://example.com/a?b=<c>&d="e" x, RFC 1234, RFC1, PEP 8, ' +
    'PEP-3107.'#10 +
    '    self.same(value) and self.other, same, a.b.same() http://x'#10 +
    '    ';
begin
  if Pos('f', Opts) > 0 then
  begin
    D.RegisterFunction(@Add, 'add', '(x, y)',
      'Adds two values, see add(1, 2) and rest().');
    D.RegisterFunction(@Opt, 'opt', '(a, b=2, *, c=''x, y'')');
    D.RegisterFunction(@Rest, 'rest', '(first, /, *others)',
      #10'    first'#9'and'#9'others'#10'        indented'#10#10 +
      '      less'#10'    ');
    D.RegisterFunction(@None, 'none', '()', 'Returns None.');
    D.RegisterFunction(@Boom, 'boom', '(kind)');
    D.RegisterFunction(@One, 'three', '(a, b, c)');
    D.RegisterFunction(@One, 'kwonly', '(*, a, b, c=1)');
    D.RegisterFunction(@Same, 'same', '(value)', SameDoc);
    D.RegisterFunction(@Same, 'a.b.same', 'same(value)', SameDoc);
  end;
  if Pos('i', Opts) > 0 then
    D.RegisterIntrospectionFunctions;
  if Pos('c', Opts) > 0 then
    D.RegisterMulticallFunctions;
end;

{ ---- the servers ---- }

type
  THandler = class(TDocXmlRpcRequestHandler)
  private
    function OwnDispatch(const Method: string;
      const Params: TXmlRpcValueArray): TXmlRpcValue;
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
    function DispatchMethod: TXmlRpcDispatchMethod; override;
  end;

  { without documentation there is no GET }
  TPostHandler = class(TSimpleXmlRpcRequestHandler)
  private
    function OwnDispatch(const Method: string;
      const Params: TXmlRpcValueArray): TXmlRpcValue;
  protected
    procedure InitAttributes; override;
    procedure WriteError(const Text: string); override;
    function DispatchMethod: TXmlRpcDispatchMethod; override;
  end;

  TServer = class(TSimpleXmlRpcServer)
  public
    procedure HandleError(Request: TServerRequest;
      const ClientAddress: TSockAddress; E: Exception); override;
    function MarshaledDispatch(const Data: RawByteString;
      DispatchMethod: TXmlRpcDispatchMethod; const Path: string):
      RawByteString; override;
  end;

  TPathServer = class(TMultiPathXmlRpcServer)
  public
    procedure HandleError(Request: TServerRequest;
      const ClientAddress: TSockAddress; E: Exception); override;
  end;

  TDocServer = class(TDocXmlRpcServer)
  public
    procedure HandleError(Request: TServerRequest;
      const ClientAddress: TSockAddress; E: Exception); override;
  end;

var
  Options: string;             { of the current server }
  Disp: TXmlRpcDispatcher;     { of Server, or of its own }
  Server: TSimpleXmlRpcServer;
  Paths: array of TXmlRpcDispatcher;
  Instance: TObject;

function HandlerAnswer(const Method: string;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
var
  Args: TXmlRpcValue;
begin
  Args := XrMkList(Params);
  Result := XrMkList([XrMkStr('handler'), XrMkStr(Method), Args]);
end;

procedure Dress(H: TSimpleXmlRpcRequestHandler);
begin
  if Pos('p', Options) > 0 then
    H.RpcPaths := nil;
  if Pos('z', Options) > 0 then
    H.EncodeThreshold := -1;
  if Pos('s', Options) > 0 then
    H.EncodeThreshold := 100;
end;

procedure PrintLog(const Text: string);
begin
  KitPrint(ReSub('\[\d\d/\w+/\d{4} [\d:]+\]', '[now]', TrimRight(Text)));
end;

procedure THandler.InitAttributes;
begin
  inherited InitAttributes;
  Dress(Self);
end;

procedure THandler.WriteError(const Text: string);
begin
  PrintLog(Text);
end;

function THandler.OwnDispatch(const Method: string;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := HandlerAnswer(Method, Params);
end;

function THandler.DispatchMethod: TXmlRpcDispatchMethod;
begin
  Result := nil;
  if Pos('o', Options) > 0 then
    Result := @OwnDispatch;
end;

procedure TPostHandler.InitAttributes;
begin
  inherited InitAttributes;
  Dress(Self);
end;

procedure TPostHandler.WriteError(const Text: string);
begin
  PrintLog(Text);
end;

function TPostHandler.OwnDispatch(const Method: string;
  const Params: TXmlRpcValueArray): TXmlRpcValue;
begin
  Result := HandlerAnswer(Method, Params);
end;

function TPostHandler.DispatchMethod: TXmlRpcDispatchMethod;
begin
  Result := nil;
  if Pos('o', Options) > 0 then
    Result := @OwnDispatch;
end;

procedure PrintProblem(E: Exception);
begin
  KitPrint('handle_error ' + (E as EPyError).PyName + ' ' + E.Message);
end;

procedure TServer.HandleError(Request: TServerRequest;
  const ClientAddress: TSockAddress; E: Exception);
begin
  PrintProblem(E);
end;

procedure TPathServer.HandleError(Request: TServerRequest;
  const ClientAddress: TSockAddress; E: Exception);
begin
  PrintProblem(E);
end;

procedure TDocServer.HandleError(Request: TServerRequest;
  const ClientAddress: TSockAddress; E: Exception);
begin
  PrintProblem(E);
end;

function TServer.MarshaledDispatch(const Data: RawByteString;
  DispatchMethod: TXmlRpcDispatchMethod; const Path: string): RawByteString;
begin
  if Pos('x', Options) > 0 then
    raise EPyValueError.Create('broken');
  Result := inherited MarshaledDispatch(Data, DispatchMethod, Path);
end;

procedure DropServer;
var
  I: Integer;
begin
  if Server <> nil then
  begin
    Server.ServerClose;
    FreeAndNil(Server);
  end
  else
    Disp.Free;
  Disp := nil;
  for I := 0 to High(Paths) do
    Paths[I].Free;
  Paths := nil;
  FreeAndNil(Instance);
end;

procedure MakeDispatcher(const Opts, Encoding: string);
begin
  DropServer;
  Options := Opts;
  if Pos('d', Opts) > 0 then
    Disp := TDocCgiXmlRpcRequestHandler.Create
  else if Pos('g', Opts) > 0 then
    Disp := TCgiXmlRpcRequestHandler.Create(Pos('n', Opts) > 0,
      Encoding, Pos('b', Opts) > 0)
  else
    Disp := TXmlRpcDispatcher.Create(Pos('n', Opts) > 0, Encoding,
      Pos('b', Opts) > 0);
  RegisterAll(Disp, Opts);
end;

procedure MakeServer(const Opts: string);
var
  Log, None, Builtin: Boolean;
begin
  DropServer;
  Options := Opts;
  Log := Pos('l', Opts) > 0;
  None := Pos('n', Opts) > 0;
  Builtin := Pos('b', Opts) > 0;
  if Pos('m', Opts) > 0 then
    Server := TPathServer.Create('127.0.0.1', 0, TPostHandler, Log, None, '',
      True, Builtin)
  else if Pos('d', Opts) > 0 then
    Server := TDocServer.Create('127.0.0.1', 0, THandler, Log, None, '',
      True, Builtin)
  else
    Server := TServer.Create('127.0.0.1', 0, TPostHandler, Log, None, '',
      True, Builtin);
  Server.SendTracebackHeader := Pos('t', Opts) > 0;
  Disp := Server.Dispatcher;
  RegisterAll(Disp, Opts);
end;

function NewInstance(const Kind: string): TObject;
begin
  case Kind of
    'plain': Result := TPlain.Create;
    'dispatching': Result := TDispatching.Create;
    'listing': Result := TListing.Create;
    'arguments': Result := TArguments.Create;
  else
    Result := TShown.Create;
  end;
end;

procedure UseInstance(const Kind: string; Dotted: Boolean);
begin
  Instance := NewInstance(Kind);
  Disp.RegisterInstance(Instance, Dotted);
  Disp.DescribeMethod('Hello', 'TPlain.Hello(self, name)', 'Greets.');
  Disp.DescribeMethod('Zero', 'TPlain.Zero(self)');
  Disp.DescribeMethod('Sub.Deep', 'TInner.Deep(self, x)', 'Goes <deep>.');
end;

procedure AddPath(const A: TStringArray);
var
  D: TXmlRpcDispatcher;
begin
  D := TXmlRpcDispatcher.Create(Pos('n', KitArg(A, 1)) > 0, KitArg(A, 2));
  SetLength(Paths, Length(Paths) + 1);
  Paths[High(Paths)] := D;
  RegisterAll(D, KitArg(A, 1));
  (Server as TMultiPathXmlRpcServer).AddDispatcher(A[0], D);
end;

{ ---- the steps ---- }

{ bytes.decode('latin-1') }
function Latin1(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if C < #128 then
      Result := Result + C
    else
      Result := Result + Chr($C0 or (Ord(C) shr 6)) +
        Chr($80 or (Ord(C) and $3F));
end;

function CallText(const Name, Spec: string): string;
var
  Packet: string;
begin
  Packet := XmlRpcDumps(XrValues(Spec), Name, False, '', True);
  Result := Latin1(Disp.MarshaledDispatch(Packet));
end;

function DocsText(const A: TStringArray): string;
var
  Docs: TXmlRpcDocGenerator;
begin
  Docs := (Disp as TDocCgiXmlRpcRequestHandler).Docs;
  if A <> nil then
  begin
    Docs.ServerTitle := A[0];
    Docs.ServerName := A[1];
    Docs.ServerDocumentation := A[2];
  end;
  Result := Docs.GenerateHtmlDocumentation;
end;

function ResolveText(const A: TStringArray): string;
var
  P: TPlain;
begin
  P := TPlain.Create;
  try
    Result := KitBool(Assigned(ResolveDottedAttribute(P, A[0],
      KitArg(A, 1, '1') = '1')));
  finally
    P.Free;
  end;
end;

function PublicText(const Kind: string): string;
var
  Obj: TObject;
begin
  Obj := NewInstance(Kind);
  Result := KitStrList(ListPublicMethods(Obj));
  Obj.Free;
end;

{ sends Data; the answer without its Date and Server }
function SendText(const Data: string): string;
var
  Sock: TPySocket;
  Got, More, Head, Body: string;
  I, J: Integer;
begin
  Sock := CreateConnection('127.0.0.1', Server.ServerAddress.Port, 20);
  try
    Sock.SendAllStr(Data);
    Sock.Shutdown(SHUT_WR);
    Server.HandleRequest;
    Got := '';
    repeat
      More := Sock.RecvStr(65536);
      Got := Got + More;
    until More = '';
  finally
    Sock.Free;
  end;
  I := Pos(#13#10#13#10, Got);
  if I = 0 then
    I := Length(Got) + 1;
  Head := Copy(Got, 1, I - 1);
  Body := Copy(Got, I + 4, MaxInt);
  Head := ReSub('\r\n(Date|Server): [^\r]*', '', Head);
  I := Pos('X-traceback: ', Head);
  if I > 0 then
  begin
    { the first line of the traceback }
    J := I;
    while not (Head[J] in [#13, #10]) do
      Inc(J);
    Head := Copy(Head, 1, J - 1) + Copy(Head,
      Pos(#10'Content-length', Head), MaxInt);
  end;
  if Pos('gzip', Head) > 0 then
  begin
    Body := 'gzip ' + XmlRpcGzipDecode(Body);
    Head := ReSub('(Content-length: )\d+', '\1<n>', Head);
  end;
  Result := PythonReprBytes(Head) + #10 + PythonReprBytes(Body);
end;

function PostText(const A: TStringArray): string;
var
  Data: string;
  I: Integer;
begin
  Data := 'POST ' + KitArg(A, 1, '/RPC2') + ' HTTP/1.0'#13#10;
  for I := 2 to High(A) do
    Data := Data + A[I] + #13#10;
  Result := SendText(Data + 'Content-Length: ' + IntToStr(Length(A[0])) +
    #13#10#13#10 + A[0]);
end;

{ runs this program as a CGI script, see the end }
function CgiText(const A: TStringArray): string;
var
  O: TRunOptions;
  Done: TCompletedProcess;
  I, N: Integer;
  Line: string;

  procedure Put(const Name, Value: string);
  begin
    SetLength(O.Popen.EnvNames, N + 1);
    SetLength(O.Popen.EnvValues, N + 1);
    O.Popen.EnvNames[N] := Name;
    O.Popen.EnvValues[N] := Value;
    Inc(N);
  end;

begin
  O := RunOptions;
  O.HasInput := True;
  O.Input := KitArg(A, 1);
  O.CaptureOutput := True;
  O.Popen.HasEnv := True;
  N := 0;
  for I := 1 to GetEnvironmentVariableCount do
  begin
    Line := GetEnvironmentString(I);
    if Pos('=', Line) > 1 then
      Put(Copy(Line, 1, Pos('=', Line) - 1),
        Copy(Line, Pos('=', Line) + 1, MaxInt));
  end;
  if A[0] <> 'none' then
    Put('REQUEST_METHOD', UpperCase(A[0]));
  if KitArg(A, 2) <> '' then
    Put('CONTENT_LENGTH', A[2]);
  Done := Run(ArgsOf([ExpandFileName(ParamStr(0)), 'cgi', Options, A[0]]),
    O);
  try
    Result := PythonReprBytes(StringReplace(Done.Stdout, #13#10, #10,
      [rfReplaceAll]));
  finally
    Done.Free;
  end;
end;

{ the child of CgiText }
procedure RunCgi;
var
  Cgi: TCgiXmlRpcRequestHandler;
  Text, Line: string;
begin
  MakeDispatcher(ParamStr(2), '');
  Cgi := Disp as TCgiXmlRpcRequestHandler;
  if ParamStr(3) = 'text' then
  begin
    Text := '';
    while not Eof do
    begin
      ReadLn(Line);
      Text := Text + Line + #10;
    end;
    Cgi.HandleRequest(Text);
  end
  else
    Cgi.HandleRequest;
  DropServer;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Text: string;
begin
  Result := 'None';
  Text := KitArg(A, 0);
  case Verb of
    '': DropServer;
    'dispatcher': MakeDispatcher(Text, KitArg(A, 1));
    'start': MakeServer(Text);
    'instance': UseInstance(Text, KitArg(A, 1) = '1');
    'path': AddPath(A);
    'call': Result := CallText(Text, KitArg(A, 1, '[]'));
    'marshaled': Result := PythonReprBytes(Disp.MarshaledDispatch(Text));
    'methods': Result := KitStrList(Disp.SystemListMethods);
    'help': Result := Disp.SystemMethodHelp(Text);
    'docs': Result := DocsText(A);
    'resolve': Result := ResolveText(A);
    'public': Result := PublicText(Text);
    'send': Result := SendText(Text);
    'post': Result := PostText(A);
    'cgi': Result := CgiText(A);
  else
    Result := 'unknown verb';
  end;
end;

begin
  if ParamStr(1) = 'cgi' then
  begin
    RunCgi;
    Halt(0);
  end;
  PassCount := 0;
  FailCount := 0;
  DefaultFormatSettings.DecimalSeparator := '.';
  KitRun(STEPS, @Handle);
  Halt(TestFinish);
end.
