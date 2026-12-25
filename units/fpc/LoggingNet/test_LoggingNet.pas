program test_LoggingNet;

{ Console test runner for LoggingNet. The steps in loggingnet_goldens.inc
  talk to the scripted server of ServerKit or to a UDP socket, as
  src/loggingnet_goldens.py did in real CPython 3.12; see there for the
  verbs. Steps with '(Unix)' in the title do not run on Windows. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Json, StringX, Re, SocketX, TestKit, ServerKit,
  Logging, LoggingNet;

{$I loggingnet_goldens.inc}

const
  NOW = 1700000000.25;

type
  { fails to connect where nobody listens }
  TRetryHandler = class(TLogSocketHandler)
  protected
    function MakeSocket: TPySocket; override;
  end;

var
  Rec: TLogRecord;
  Handler: TLogHandler;
  Receiver: TPySocket;
  UnixPath: string;
  Clock: Double;
  Errors: TStringStream;
  Refuse: Boolean;

function FixedTime: Double;
begin
  Result := Clock;
end;

function TRetryHandler.MakeSocket: TPySocket;
var
  Spare: TPySocket;
  FreePort: Integer;
begin
  if not Refuse then
    Exit(inherited MakeSocket);
  { a port that was free a moment ago }
  Spare := TPySocket.Create(AF_INET, SOCK_STREAM);
  Spare.Bind(SocketX.InetAddr('127.0.0.1', 0));
  FreePort := Spare.GetSockName.Port;
  Spare.Free;
  Result := SocketX.CreateConnection('127.0.0.1', FreePort, 1);
end;

procedure CloseAll;
begin
  if Handler <> nil then
    Handler.Close;
  FreeAndNil(Handler);
  FreeAndNil(Receiver);
  if UnixPath <> '' then
    DeleteFile(UnixPath);
  UnixPath := '';
end;

function PortNow: Integer;
begin
  if Receiver <> nil then
    Result := Receiver.GetSockName.Port
  else
    Result := KitPort;
end;

{ the Unix socket of the script }
function PathNow: string;
begin
  Result := UnixPath;
  if Result = '' then
    Result := KitPath;
end;

procedure MakeRecord(const A: TStringArray);
var
  Args: array of TLogValue;
  I, Level: Integer;
begin
  Args := nil;
  SetLength(Args, Length(A) - 3);
  for I := 0 to High(Args) do
    Args[I] := Json.JsonString(A[I + 3]);
  Level := StrToInt(A[1]);
  Rec := Logging.LogMakeLogRecord(['name', 'msg', 'args', 'levelno',
    'levelname', 'pathname', 'filename', 'module', 'lineno', 'funcName',
    'created', 'msecs', 'relativeCreated', 'thread', 'threadName',
    'processName', 'process', 'taskName'], [Json.JsonString(A[0]),
    Json.JsonString(A[2]), StringX.PyTuple(Args), Json.JsonInt(Level),
    Json.JsonString(Logging.LogGetLevelName(Level)),
    Json.JsonString('/src/app.py'), Json.JsonString('app.py'),
    Json.JsonString('app'), Json.JsonInt(42), Json.JsonString('run'),
    Json.JsonNumber(NOW), Json.JsonNumber(250.0), Json.JsonNumber(12.5),
    Json.JsonInt(140000000000001), Json.JsonString('MainThread'),
    Json.JsonString('MainProcess'), Json.JsonInt(4321), Json.JsonNull]);
end;

{ the second line of what handleError prints, as 'error Type: text' }
function TakeErrors: string;
var
  Lines: TStringList;
  I: Integer;
begin
  Result := '';
  Lines := TStringList.Create;
  try
    Lines.Text := Errors.DataString;
    for I := 0 to Lines.Count - 2 do
      if Lines[I] = '--- Logging error ---' then
        Result := Result + 'error ' + Lines[I + 1] + #10;
  finally
    Lines.Free;
  end;
  Errors.Size := 0;
end;

function NewReceiver: string;
begin
  Receiver := TPySocket.Create(AF_INET, SOCK_DGRAM);
  Receiver.Bind(SocketX.InetAddr('127.0.0.1', 0));
  Receiver.SetTimeout(20);
  Result := '';
end;

function NewUnixReceiver: string;
begin
  {$IFDEF UNIX}
  UnixPath := GetTempFileName;
  DeleteFile(UnixPath);
  Receiver := TPySocket.Create(AF_UNIX, SOCK_DGRAM);
  Receiver.Bind(SocketX.UnixAddr(UnixPath));
  Receiver.SetTimeout(20);
  {$ENDIF}
  Result := '';
end;

function BytesText(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ handler verbs that make one }
function NewHandler(const Verb: string; const A: TStringArray): string;
var
  Kind, Facility: Integer;
  Smtp: TLogSMTPHandler;
  Http: TLogHTTPHandler;
begin
  if Handler <> nil then
    Handler.Close;
  FreeAndNil(Handler);
  case Verb of
    'socket':
      if A = nil then
        Handler := TRetryHandler.CreateSocketHandler(PathNow)
      else
        Handler := TRetryHandler.CreateSocketHandler(A[0], PortNow);
    'datagram':
      if A = nil then
        Handler := TLogDatagramHandler.CreateSocketHandler(PathNow)
      else
        Handler := TLogDatagramHandler.CreateSocketHandler(A[0], PortNow);
    'syslog':
      begin
        Kind := 0;
        if KitArg(A, 2) = 'tcp' then
          Kind := SOCK_STREAM;
        Facility := StrToInt(KitArg(A, 1, '1'));
        if A = nil then
          Handler := TLogSysLogHandler.CreateSysLogUnix(PathNow)
        else
          Handler := TLogSysLogHandler.CreateSysLog(A[0], PortNow, Facility,
            Kind);
      end;
    'smtp':
      begin
        Smtp := TLogSMTPHandler.CreateSMTP('127.0.0.1', PortNow,
          'app@example.com', A[0].Split([';']), KitArg(A, 1, 'log'), 20);
        Handler := Smtp;
        Smtp.UserName := KitArg(A, 2);
        Smtp.Password := KitArg(A, 3);
        Smtp.Secure := KitArg(A, 4) <> '';
      end;
    'http':
      begin
        Http := TLogHTTPHandler.CreateHTTP('127.0.0.1:' + IntToStr(PortNow),
          A[0], KitArg(A, 1, 'GET'));
        Handler := Http;
        if KitArg(A, 2) <> '' then
          Http.SetCredentials(A[2], KitArg(A, 3));
        Exit(Http.Method);
      end;
  end;
  Result := StringReplace(Handler.Repr, 'TRetryHandler', 'SocketHandler',
    []);
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Sender: TLogSocketHandler;
  I: Integer;
  T: Double;
begin
  Result := '';
  case Verb of
    '': CloseAll;
    'rec': MakeRecord(A);
    'exc': Rec.ExcInfo := Logging.LogExcInfo(A[0], A[1]);
    'extra': Logging.LogRecordSetAttr(Rec, A[0], Json.JsonString(A[1]));
    'udp': NewReceiver;
    'unixudp': NewUnixReceiver;
    'recv': Result := StringX.PythonReprBytes(Receiver.RecvStr(65536));
    'socket', 'datagram', 'syslog', 'smtp', 'http':
      Result := NewHandler(Verb, A);
    'pickle':
      begin
        Sender := TLogSocketHandler.CreateSocketHandler('x', 1);
        try
          Result := StringX.PythonReprBytes(BytesText(
            Sender.MakePickle(Rec)));
        finally
          Sender.Free;
        end;
      end;
    'ident':
      begin
        (Handler as TLogSysLogHandler).Ident := KitArg(A, 0);
        (Handler as TLogSysLogHandler).AppendNul := KitArg(A, 1, '1') = '1';
      end;
    'format': Handler.SetFormatter(TLogFormatter.Create(A[0]));
    'priority':
      begin
        { it needs no server: this one only makes its socket }
        Handler := TLogSysLogHandler.CreateSysLog('127.0.0.1', 1);
        try
          Result := IntToStr((Handler as TLogSysLogHandler).EncodePriority(
            A[0], A[1]));
        finally
          FreeAndNil(Handler);
        end;
      end;
    'emit':
      begin
        for I := 1 to StrToInt(KitArg(A, 0, '1')) do
          Handler.Emit(Rec);
        Result := TakeErrors;
      end;
    'drop': (Handler as TLogSocketHandler).Sock.Close;
    'connected':
      Result := KitBool((Handler as TLogSocketHandler).Sock <> nil);
    'retry':
      begin
        Clock := NOW + StrToFloat(A[0]);
        Refuse := True;
        Sender := Handler as TLogSocketHandler;
        Sender.CreateSocket;
        Refuse := False;
        Clock := NOW;
        Sender.GetRetryTime(T);
        Result := '(' + Json.PythonFloatRepr(T - NOW) + ', ' +
          Json.PythonFloatRepr(Sender.RetryPeriod) + ', ' +
          KitBool(Sender.Sock = nil) + ')';
      end;
  else
    raise Exception.Create('unknown verb ' + Verb);
  end;
end;

{ the answers of the server without the name of this computer and the time }
function Neutral(const S: string): string;
begin
  Result := Re.ReSub('(?i)(ehlo|helo) .*?\\r', '\1 <host>\\r', S);
  Result := Re.ReSub('Date: Tue, 14 Nov 2023 \d\d:\d\d:20 [-+]\d{4}',
    'Date: <date>', Result);
  { in a zone well east of Greenwich it is the next day }
  Result := Re.ReSub('Date: Wed, 15 Nov 2023 \d\d:\d\d:20 [-+]\d{4}',
    'Date: <date>', Result);
end;

procedure RunGoldens;
var
  I: Integer;
  Title, Got: string;
begin
  Title := '';
  for I := 0 to High(STEPS) do
  begin
    if STEPS[I].C = '' then
    begin
      Title := STEPS[I].R;
      Continue;
    end;
    {$IFDEF WINDOWS}
    if Pos('(Unix)', Title) > 0 then
      Continue;
    {$ENDIF}
    Got := ServerKit.KitRunStep(STEPS[I].C, @Handle);
    if STEPS[I].C = 'end' then
      Got := Neutral(Got);
    CheckStr(STEPS[I].R, Got, Title + ': ' + STEPS[I].C);
  end;
end;

{ what the goldens do not show }
procedure TestOwn;
var
  Sender: TLogSocketHandler;
begin
  { after an error of its own, the handler drops the connection only if it is
    told to }
  Sender := TLogSocketHandler.CreateSocketHandler('127.0.0.1', 1);
  try
    Sender.Sock := TPySocket.Create(AF_INET, SOCK_STREAM);
    Sender.HandleError(Rec);
    Check(Sender.Sock <> nil, 'the socket stays');
    Check(Errors.Size > 0, 'the error is printed');
    Errors.Size := 0;
    Sender.CloseOnError := True;
    Sender.HandleError(Rec);
    Check(Sender.Sock = nil, 'the socket is closed');
    CheckInt(0, Errors.Size, 'nothing is printed');
  finally
    Sender.Free;
  end;
  {$IFDEF UNIX}
  { a syslog socket that comes later than the handler }
  UnixPath := GetTempFileName;
  DeleteFile(UnixPath);
  Handler := TLogSysLogHandler.CreateSysLogUnix(UnixPath);
  Handler.Emit(Rec);
  CheckStr('error FileNotFoundError: [Errno 2] No such file or directory'#10,
    TakeErrors, 'no syslog daemon');
  Receiver := TPySocket.Create(AF_UNIX, SOCK_DGRAM);
  Receiver.Bind(SocketX.UnixAddr(UnixPath));
  Receiver.SetTimeout(20);
  Handler.Emit(Rec);
  CheckStr('<14>x1'#0, Receiver.RecvStr(100), 'the daemon is there');
  CloseAll;
  {$ENDIF}
end;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Clock := NOW;
  LogTimeHook := @FixedTime;
  Errors := TStringStream.Create('');
  LogStderr := Errors;
  RunGoldens;
  TestOwn;
  LogStderr := nil;
  Errors.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
