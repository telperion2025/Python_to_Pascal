program test_Wsgiref;

{ Console test runner for Wsgiref. The steps in wsgiref_goldens.inc are
  what src/wsgiref_goldens.py did to wsgiref in real CPython 3.12; see
  there for the verbs and the applications, which are the same here. Run
  with --cgi APP [iis], the program is the CGI script of the cgi verb.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  PyIO, StringX, SocketX, Threading, Os, Warnings, Subprocess, TestKit,
  ServerKit, HttpServer, Wsgiref;

{$I wsgiref_goldens.inc}

type
  { the application NAME[:ARG] of the Python program }
  TApp = class
  private
    FName, FArg: string;
  public
    constructor Create(const Spec: string);
    function Call(Environ: TWsgiEnviron;
      StartResponse: TWsgiStartResponse): TWsgiIterable;
  end;

  { a result with close() }
  TCloser = class(TWsgiList)
  private
    FErrors: TTextIOBase;
  public
    function HasClose: Boolean; override;
    procedure Close; override;
  end;

  TCapture = class(TWSGIRequestHandler)
  protected
    procedure WriteError(const Text: string); override;
  public
    function GetStderr: TTextIOBase; override;
  end;

  TServeThread = class(TThrThread)
  public
    procedure Run; override;
  end;

  { what start_response of the demo was given; the warnings }
  TCatcher = class
  public
    Calls: string;
    Caught: TStringArray;
    function StartResponse(const Status: string;
      const Headers: TWsgiHeaderList; ExcInfo: Exception = nil): TWsgiWrite;
    procedure ShowWarning(const Rec: TWarningRecord);
  end;

const
  VARIES: array[0..2] of string = ('SERVER_NAME', 'SERVER_PORT',
    'HTTP_HOST');

var
  Env: TWsgiEnviron;
  H: THeaders;
  EmptyEnv: TWsgiEnviron;
  Server: TWSGIServer;
  ServerApp: TApp;
  Serving: TServeThread;
  Errors: TStringIO;
  LogLock: TRTLCriticalSection;
  Log: string;
  Catcher: TCatcher;

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    System.Move(S[1], Result[0], Length(S));
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    System.Move(B[0], Result[1], Length(B));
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

{ str.partition(Sep): False when Sep is not there }
function Partition(const S: string; Sep: Char; out A, B: string): Boolean;
var
  P: Integer;
begin
  P := Pos(Sep, S);
  Result := P > 0;
  if Result then
  begin
    A := Copy(S, 1, P - 1);
    B := Copy(S, P + 1, MaxInt);
  end
  else
  begin
    A := S;
    B := '';
  end;
end;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
end;

function HeaderListRepr(const L: TWsgiHeaderList): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(L[I].Name) + ', ' + R(L[I].Value) + ')';
  end;
  Result := Result + ']';
end;

function StrListRepr(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(L[I]);
  end;
  Result := Result + ']';
end;

function ErrText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := Copy(E.ClassName, 8, 100) + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

function StartsAt(const S: string; I: Integer; const Sub: string): Boolean;
begin
  Result := Copy(S, I, Length(Sub)) = Sub;
end;

function IsDigit(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsWord(C: Char): Boolean;
begin
  Result := IsDigit(C) or (C in ['a'..'z', 'A'..'Z', '_']);
end;

{ the bracketed date of a log line at I: [dd/Mon/yyyy hh:mm:ss] }
function IsLogDate(const S: string; I: Integer): Boolean;
const
  SHAPE = '[99/www/9999 99:99:99]';
var
  K: Integer;
begin
  if I + Length(SHAPE) - 1 > Length(S) then
    Exit(False);
  for K := 1 to Length(SHAPE) do
    case SHAPE[K] of
      '9': if not IsDigit(S[I + K - 1]) then Exit(False);
      'w': if not IsWord(S[I + K - 1]) then Exit(False);
    else
      if S[I + K - 1] <> SHAPE[K] then
        Exit(False);
    end;
  Result := True;
end;

{ tidy() of the Python program }
function Tidy(const S: string): string;
const
  TB = 'Traceback (most recent call last):'#10;
  SV = 'Server: ' + SERVER_VERSION + ' ';
var
  I, J: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
    if StartsAt(S, I, TB) then
    begin
      Inc(I, Length(TB));
      { (?:  .*\n)* }
      while StartsAt(S, I, '  ') do
      begin
        J := I;
        while (J <= Length(S)) and (S[J] <> #10) do
          Inc(J);
        if J > Length(S) then
          Break;
        I := J + 1;
      end;
    end
    else if StartsAt(S, I, 'Date: ') or StartsAt(S, I, SV) then
    begin
      if S[I] = 'D' then
        Result := Result + 'Date: <date>'
      else
        Result := Result + 'Server: <software>';
      while (I <= Length(S)) and not (S[I] in [#13, #10]) do
        Inc(I);
    end
    else if (S[I] = '[') and IsLogDate(S, I) then
    begin
      Result := Result + '[<date>]';
      Inc(I, 22);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
end;

{ show() of the Python program }
function Show(Environ: TWsgiEnviron; const Keys: TStringArray;
  AllKeys: Boolean): string;
var
  Names: TStringArray;
  K, V: string;
  Hidden: Boolean;
begin
  if AllKeys then
    Names := Environ.SortedKeys
  else
    Names := Keys;
  Result := '';
  for K in Names do
  begin
    Hidden := False;
    for V in VARIES do
      if K = V then
        Hidden := True;
    if not Environ.Contains(K) then
      Result := Result + K + ' = <missing>'#10
    else if (K = 'wsgi.input') or (K = 'wsgi.errors') then
      Result := Result + K + ' = <stream>'#10
    else if Hidden then
      Result := Result + K + ' = <varies>'#10
    else
      Result := Result + K + ' = ' + WsgiValueRepr(Environ.Item(K)) + #10;
  end;
  if Names = nil then
    Result := #10;
end;

{ fields() of the Python program: K=V;K=V }
function Fields(const Text: string; out Names, Values: TStringArray):
  Integer;
var
  Item, K, V: string;
begin
  Names := nil;
  Values := nil;
  if Text <> '' then
    for Item in SplitOn(Text, ';') do
    begin
      Partition(Item, '=', K, V);
      SetLength(Names, Length(Names) + 1);
      SetLength(Values, Length(Values) + 1);
      Names[High(Names)] := K;
      Values[High(Values)] := V;
    end;
  Result := Length(Names);
end;

function FieldGet(const Names, Values: TStringArray; const K: string;
  out V: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = K then
    begin
      V := Values[I];
      Exit(True);
    end;
  V := '';
  Result := False;
end;

{ ---- the applications ---- }

function TCloser.HasClose: Boolean;
begin
  Result := True;
end;

procedure TCloser.Close;
begin
  FErrors.Write('closed'#10);
end;

constructor TApp.Create(const Spec: string);
begin
  inherited Create;
  Partition(Spec, ':', FName, FArg);
end;

function TextHeaders: TWsgiHeaderList;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := WsgiHeader('Content-Type', 'text/plain');
end;

function Plus(const L: TWsgiHeaderList; const N, V: string):
  TWsgiHeaderList;
begin
  Result := System.Copy(L);
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := WsgiHeader(N, V);
end;

function TApp.Call(Environ: TWsgiEnviron;
  StartResponse: TWsgiStartResponse): TWsgiIterable;
var
  W: TWsgiWrite;
  N, V: string;
  Got: TStringArray;
  Inp: TBinaryIOBase;
  Body: TByteArray;
  Keys: TStringArray;
  C: TCloser;
begin
  Result := nil;
  if FName = 'hello' then
  begin
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create(['hello']);
  end
  else if FName = 'two' then
  begin
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create(['a', 'bc']);
  end
  else if FName = 'empty' then
  begin
    StartResponse('204 No Content', nil);
    Result := TWsgiList.Create([]);
  end
  else if FName = 'write' then
  begin
    W := StartResponse('200 OK', TextHeaders);
    W('written ');
    W('twice ');
    Result := TWsgiList.Create(['and returned']);
  end
  else if FName = 'raise_before' then
    raise EPyValueError.Create('boom')
  else if FName = 'raise_after' then
  begin
    W := StartResponse('200 OK', TextHeaders);
    W('partial');
    raise EPyValueError.Create('late');
  end
  else if FName = 'excinfo' then
  begin
    StartResponse('200 OK', TextHeaders);
    try
      raise EPyKeyError.Create('''k''');
    except
      on E: EPyKeyError do
        StartResponse('500 Oops', TextHeaders, E);
    end;
    Result := TWsgiList.Create(['replaced']);
  end
  else if FName = 'excinfo_sent' then
  begin
    W := StartResponse('200 OK', TextHeaders);
    W('sent');
    try
      raise EPyKeyError.Create('''again''');
    except
      on E: EPyKeyError do
        StartResponse('500 Oops', TextHeaders, E);
    end;
    Result := TWsgiList.Create(['never']);
  end
  else if FName = 'double' then
  begin
    StartResponse('200 OK', TextHeaders);
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create([]);
  end
  else if FName = 'status' then
  begin
    StartResponse(FArg, TextHeaders);
    Result := TWsgiList.Create(['x']);
  end
  else if FName = 'header' then
  begin
    Partition(FArg, '=', N, V);
    StartResponse('200 OK', Plus(TextHeaders, N, V));
    Result := TWsgiList.Create(['h']);
  end
  else if FName = 'length' then
  begin
    StartResponse('200 OK', Plus(TextHeaders, 'Content-Length', '10'));
    Result := TWsgiList.Create([]);
  end
  else if FName = 'filewrap' then
  begin
    StartResponse('200 OK', TextHeaders);
    { environ['wsgi.file_wrapper'](io.BytesIO(b'file data'), 4) }
    if Environ.Item('wsgi.file_wrapper').Cls <> TFileWrapper then
      raise EPyTypeError.Create('not FileWrapper');
    Result := TFileWrapper.Create(TBytesIO.Create(BytesOf('file data')), 4);
  end
  else if FName = 'echo' then
  begin
    N := Environ.GetStr('CONTENT_LENGTH', '');
    if N = '' then
      N := '0';
    Body := TBinaryIOBase(Environ.Item('wsgi.input').Obj).Read(
      StrToInt(N));
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create(['got ' + StrOf(Body)]);
  end
  else if FName = 'lines' then
  begin
    Inp := TBinaryIOBase(Environ.Item('wsgi.input').Obj);
    Got := nil;
    SetLength(Got, 2);
    Got[0] := StrOf(Inp.ReadLine);
    Got[1] := StrOf(Inp.ReadLine);
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create([KitBytesList(Got)]);
  end
  else if FName = 'environ' then
  begin
    StartResponse('200 OK', TextHeaders);
    Keys := nil;
    if FArg <> '' then
      Keys := SplitOn(FArg, ',');
    Result := TWsgiList.Create([Show(Environ, Keys, FArg = '')]);
  end
  else if FName = 'closer' then
  begin
    StartResponse('200 OK', TextHeaders);
    C := TCloser.Create(['one', 'two']);
    C.FErrors := TTextIOBase(Environ.Item('wsgi.errors').Obj);
    Result := C;
  end
  else if FName = 'errors' then
  begin
    TTextIOBase(Environ.Item('wsgi.errors').Obj).Write('to errors'#10);
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create(['e']);
  end
  else if FName = 'uri' then
  begin
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create([RequestUri(Environ) + ' ' +
      ApplicationUri(Environ)]);
  end
  else if FName = 'method' then
  begin
    StartResponse('200 OK', TextHeaders);
    Result := TWsgiList.Create([Environ.Str('REQUEST_METHOD')]);
  end
  else
    raise Exception.Create('unknown application ' + FName);
end;

{ ---- the server ---- }

procedure TCapture.WriteError(const Text: string);
begin
  EnterCriticalSection(LogLock);
  try
    Log := Log + Tidy(Text);
  finally
    LeaveCriticalSection(LogLock);
  end;
end;

function TCapture.GetStderr: TTextIOBase;
begin
  Result := Errors;
end;

procedure TServeThread.Run;
begin
  Server.ServeForever(0.05);
end;

function TCatcher.StartResponse(const Status: string;
  const Headers: TWsgiHeaderList; ExcInfo: Exception): TWsgiWrite;
begin
  if Calls <> '' then
    Calls := Calls + ', ';
  Calls := Calls + '(' + R(Status) + ', ' + HeaderListRepr(Headers) + ')';
  Result := nil;
end;

procedure TCatcher.ShowWarning(const Rec: TWarningRecord);
begin
  SetLength(Caught, Length(Caught) + 1);
  Caught[High(Caught)] := Rec.CategoryName + ': ' + Rec.Message;
end;

{ ---- the verbs ---- }

function DoSet(const A: TStringArray): string;
var
  Item, K, V: string;
begin
  for Item in A do
  begin
    Partition(Item, '=', K, V);
    Env.SetStr(K, V);
  end;
  Result := '';
end;

function DoShift: string;
var
  Name: string;
  V: TWsgiValue;
begin
  if ShiftPathInfo(Env, Name) then
    Result := R(Name)
  else
    Result := 'None';
  if Env.TryGet('SCRIPT_NAME', V) then
    Result := Result + ' ' + WsgiValueRepr(V)
  else
    Result := Result + ' None';
  if Env.TryGet('PATH_INFO', V) then
    Result := Result + ' ' + WsgiValueRepr(V)
  else
    Result := Result + ' None';
end;

function DoFileWrapper(const Data: string; Blksize: Integer): string;
var
  F: TBytesIO;
  W: TFileWrapper;
  Parts: TStringArray;
  B: RawByteString;
begin
  F := TBytesIO.Create(BytesOf(Data));
  W := TFileWrapper.Create(F, Blksize);
  try
    Parts := nil;
    while W.Next(B) do
    begin
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := B;
    end;
    Result := KitBytesList(Parts);
  finally
    W.Free;
    F.Free;
  end;
end;

function DoReadEnv(const K, V: string): string;
var
  E: TWsgiEnviron;
begin
  OsEnviron.SetItem(K, V);
  E := nil;
  try
    E := ReadEnviron;
    Result := R(E.Str(K));
  finally
    E.Free;
    OsEnviron.DelItem(K);
  end;
end;

function DoDemo: string;
var
  C: TCatcher;
  Res: TWsgiIterable;
  B: RawByteString;
begin
  C := TCatcher.Create;
  try
    Res := TWsgiDemo.DemoApp(Env, @C.StartResponse);
    Res.Free;
    Result := '[' + C.Calls + '] ';
    Res := TWsgiDemo.DemoApp(Env, @C.StartResponse);
    try
      Res.Next(B);
      Result := Result + B;
    finally
      Res.Free;
    end;
  finally
    C.Free;
  end;
end;

function DoHdrs(const A: TStringArray): string;
var
  L: TWsgiHeaderList;
  I: Integer;
  New: THeaders;
begin
  L := nil;
  SetLength(L, Length(A) div 2);
  for I := 0 to High(L) do
    L[I] := WsgiHeader(A[2 * I], A[2 * I + 1]);
  New := THeaders.Create(L);
  H.Free;
  H := New;
  Result := '';
end;

function DoHAdd(const A: TStringArray): string;
var
  Names, Values: TStringArray;
  Has: array of Boolean;
  I: Integer;
  K, V: string;
begin
  Names := nil;
  Values := nil;
  Has := nil;
  for I := 2 to High(A) do
  begin
    SetLength(Names, Length(Names) + 1);
    SetLength(Values, Length(Values) + 1);
    SetLength(Has, Length(Has) + 1);
    Has[High(Has)] := Partition(A[I], '=', K, V);
    Names[High(Names)] := K;
    Values[High(Values)] := V;
  end;
  H.AddHeader(A[0], A[1] <> '@none', A[1], Names, Values, Has);
  Result := '';
end;

function DoHGet(const N: string): string;
var
  V: string;
begin
  if H.TryGet(N, V) then
    Result := R(V)
  else
    Result := 'None';
end;

function DoHandle(const Opts, Spec, Data: string): string;
var
  Names, Values: TStringArray;
  V: string;
  Stdin, Stdout: TBytesIO;
  Stderr: TStringIO;
  Copied: TWsgiEnviron;
  Handler: TSimpleHandler;
  App: TApp;
  Lint: TWsgiValidator;
  Caught: TStringArray;
  Item: string;
begin
  Fields(Opts, Names, Values);
  Stdin := TBytesIO.Create(BytesOf(Data));
  Stdout := TBytesIO.Create;
  Stderr := TStringIO.Create;
  Copied := Env.Copy;
  if FieldGet(Names, Values, 'cgi', V) then
    Handler := TBaseCGIHandler.Create(Stdin, Stdout, Stderr, Copied)
  else
    Handler := TSimpleHandler.Create(Stdin, Stdout, Stderr, Copied);
  App := TApp.Create(Spec);
  Lint := nil;
  Caught := nil;
  try
    Handler.OsEnviron := EmptyEnv;
    if FieldGet(Names, Values, 'http', V) then
      Handler.HttpVersion := V;
    if FieldGet(Names, Values, 'software', V) then
      Handler.ServerSoftware := V;
    if FieldGet(Names, Values, 'fw0', V) then
      Handler.WsgiFileWrapper := nil;
    if FieldGet(Names, Values, 'errstatus', V) then
      Handler.ErrorStatus := V;
    if FieldGet(Names, Values, 'errbody', V) then
      Handler.ErrorBody := V;
    Catcher.Caught := nil;
    DefaultWarnings.SimpleFilter(waAlways);
    DefaultWarnings.OnShowWarning := @Catcher.ShowWarning;
    try
      try
        if FieldGet(Names, Values, 'lint', V) then
        begin
          Lint := Validator(@App.Call);
          Handler.Run(@Lint.LintApp);
        end
        else
          Handler.Run(@App.Call);
      except
        on E: Exception do
        begin
          SetLength(Caught, 1);
          Caught[0] := ErrText(E);
        end;
      end;
    finally
      DefaultWarnings.OnShowWarning := nil;
      DefaultWarnings.ResetFilters;
    end;
    for Item in Catcher.Caught do
    begin
      SetLength(Caught, Length(Caught) + 1);
      Caught[High(Caught)] := Item;
    end;
    Result := PythonReprBytes(Tidy(StrOf(Stdout.GetValue))) + ' | ' +
      R(Tidy(Stderr.GetValue));
    for Item in Caught do
      Result := Result + ' | ' + Item;
  finally
    Handler.Free;
    Lint.Free;
    App.Free;
    Copied.Free;
    Stdin.Free;
    Stdout.Free;
    Stderr.Free;
  end;
end;

function DoServe(const Spec: string): string;
begin
  ServerApp := TApp.Create(Spec);
  Server := MakeServer('127.0.0.1', 0, @ServerApp.Call, nil, TCapture);
  Serving := TServeThread.Create;
  Serving.Start;
  Result := Server.BaseEnviron.Str('GATEWAY_INTERFACE') + ' ' +
    KitBool(Server.BaseEnviron.Str('SCRIPT_NAME') = '');
end;

function DoReq(const Raw: string): string;
var
  Client: TPySocket;
  Got: RawByteString;
  B: TByteArray;
begin
  EnterCriticalSection(LogLock);
  Log := '';
  LeaveCriticalSection(LogLock);
  Errors.Free;
  Errors := TStringIO.Create;
  Client := CreateConnection('127.0.0.1', Server.ServerPort);
  try
    Client.SendAllStr(Raw);
    Got := '';
    repeat
      B := Client.Recv(65536);
      Got := Got + StrOf(B);
    until B = nil;
    Client.Close;
  finally
    Client.Free;
  end;
  EnterCriticalSection(LogLock);
  try
    Result := PythonReprBytes(Tidy(Got)) + ' | ' + Log +
      Tidy(Errors.GetValue);
  finally
    LeaveCriticalSection(LogLock);
  end;
end;

procedure DoStop;
begin
  Server.Shutdown;
  Serving.Join;
  FreeAndNil(Serving);
  Server.ServerClose;
  FreeAndNil(Server);
  FreeAndNil(ServerApp);
end;

function DoCgi(const Spec, EnvText, Data, Iis: string): string;
var
  O: TPopenOptions;
  Names, Values: TStringArray;
  K, V: string;
  P: TPopen;
  Res: TCommunicateResult;
  Args: array of string;
begin
  Fields(EnvText, Names, Values);
  for K in TStringArray.Create('SystemRoot', 'PATH') do
    if OsEnviron.GetHas(K, V) then
    begin
      SetLength(Names, Length(Names) + 1);
      SetLength(Values, Length(Values) + 1);
      Names[High(Names)] := K;
      Values[High(Values)] := V;
    end;
  O := PopenOptions;
  O.Stdin := StdPipe;
  O.Stdout := StdPipe;
  O.Stderr := StdPipe;
  O.EnvNames := Names;
  O.EnvValues := Values;
  O.HasEnv := True;
  Args := nil;
  SetLength(Args, 3);
  Args[0] := ParamStr(0);
  Args[1] := '--cgi';
  Args[2] := Spec;
  if Iis <> '' then
  begin
    SetLength(Args, 4);
    Args[3] := Iis;
  end;
  P := TPopen.Create(Args, O);
  try
    Res := P.Communicate(Data);
  finally
    P.Free;
  end;
  { sys.stderr of Windows writes \r\n }
  Result := PythonReprBytes(Tidy(Res.Stdout)) + ' | ' +
    R(Tidy(StringReplace(Res.Stderr, #13#10, #10, [rfReplaceAll])));
end;

function Step(const Verb: string; const A: TStringArray): string;
begin
  Result := '';
  if Verb = 'env' then
  begin
    Env.Clear;
    Result := DoSet(A);
  end
  else if Verb = 'set' then
    Result := DoSet(A)
  else if Verb = 'unset' then
    Env.Delete(KitArg(A, 0))
  else if Verb = 'show' then
    Result := Show(Env, nil, True)
  else if Verb = 'scheme' then
    Result := GuessScheme(Env)
  else if Verb = 'appuri' then
    Result := ApplicationUri(Env)
  else if Verb = 'requri' then
    Result := RequestUri(Env, KitArg(A, 0, '1') = '1')
  else if Verb = 'shift' then
    Result := DoShift
  else if Verb = 'testing' then
  begin
    SetupTestingDefaults(Env);
    Result := Show(Env, nil, True);
  end
  else if Verb = 'hop' then
    Result := KitBool(IsHopByHop(KitArg(A, 0)))
  else if Verb = 'filewrapper' then
    Result := DoFileWrapper(KitArg(A, 0), StrToInt(KitArg(A, 1)))
  else if Verb = 'date' then
    Result := FormatDateTime(StrToFloat(KitArg(A, 0)))
  else if Verb = 'readenv' then
    Result := DoReadEnv(KitArg(A, 0), KitArg(A, 1))
  else if Verb = 'demo' then
    Result := DoDemo
  else if Verb = 'hdrs' then
    Result := DoHdrs(A)
  else if Verb = 'hset' then
    H.SetItem(KitArg(A, 0), KitArg(A, 1))
  else if Verb = 'hdel' then
    H.DelItem(KitArg(A, 0))
  else if Verb = 'hget' then
    Result := DoHGet(KitArg(A, 0))
  else if Verb = 'hall' then
    Result := StrListRepr(H.GetAll(KitArg(A, 0)))
  else if Verb = 'hin' then
    Result := KitBool(H.Contains(KitArg(A, 0)))
  else if Verb = 'hkeys' then
    Result := StrListRepr(H.Keys)
  else if Verb = 'hvalues' then
    Result := StrListRepr(H.Values)
  else if Verb = 'hitems' then
    Result := HeaderListRepr(H.Items)
  else if Verb = 'hrepr' then
    Result := H.Repr
  else if Verb = 'hstr' then
    Result := R(H.AsString)
  else if Verb = 'hbytes' then
    Result := PythonReprBytes(H.AsBytes)
  else if Verb = 'hlen' then
    Result := IntToStr(H.Count)
  else if Verb = 'hsetdefault' then
    Result := R(H.SetDefault(KitArg(A, 0), KitArg(A, 1)))
  else if Verb = 'hadd' then
    Result := DoHAdd(A)
  else if Verb = 'handle' then
    Result := DoHandle(KitArg(A, 0), KitArg(A, 1), KitArg(A, 2))
  else if Verb = 'serve' then
    Result := DoServe(KitArg(A, 0))
  else if Verb = 'req' then
    Result := DoReq(KitArg(A, 0))
  else if Verb = 'stop' then
    DoStop
  else if Verb = 'cgi' then
    Result := DoCgi(KitArg(A, 0), KitArg(A, 1), KitArg(A, 2), KitArg(A, 3))
  else if Verb <> '' then
    raise Exception.Create('unknown verb ' + Verb);
end;

{ --cgi APP [iis]: cgi_main() of the Python program }
procedure CgiMain;
var
  App: TApp;
  Handler: TBaseCGIHandler;
begin
  App := TApp.Create(ParamStr(2));
  if ParamStr(3) = 'iis' then
    Handler := TIISCGIHandler.Create
  else
    Handler := TCGIHandler.Create;
  try
    Handler.Run(@App.Call);
  finally
    Handler.Free;
    App.Free;
  end;
end;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  if ParamStr(1) = '--cgi' then
  begin
    CgiMain;
    Exit;
  end;
  PassCount := 0;
  FailCount := 0;
  InitCriticalSection(LogLock);
  { the handlers' os_environ would put this process's environment into
    every request }
  BaseOsEnviron.Clear;
  Env := TWsgiEnviron.Create;
  EmptyEnv := TWsgiEnviron.Create;
  H := THeaders.Create;
  Errors := TStringIO.Create;
  Catcher := TCatcher.Create;
  KitRun(STEPS, @Step, nil);
  Catcher.Free;
  Errors.Free;
  H.Free;
  EmptyEnv.Free;
  Env.Free;
  DoneCriticalSection(LogLock);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
