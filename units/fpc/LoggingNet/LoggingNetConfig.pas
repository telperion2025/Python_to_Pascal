unit LoggingNetConfig;

{ LoggingNetConfig - lets the configurations of LoggingConfig (dictConfig and
  fileConfig) name the network handlers of LoggingNet.

  Translated from the constructors of SocketHandler, DatagramHandler,
  SysLogHandler, SMTPHandler and HTTPHandler in CPython Lib/logging/handlers.py
  (v3.12.13), per the Python_to_Pascal doctrine. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  A program that uses this unit can write, as in Python,

    "class": "logging.handlers.SysLogHandler", "address": ["localhost", 514]

  It is apart from LoggingConfig, so that a program that logs to files does
  not get the network units.

  Adaptations:
  - The values must have the right kinds: a port is a whole number, a name is
    a text. Python finds out at the first record.
  - An SSL context has no text form, so HTTPHandler's context must be None.
    The secure of SMTPHandler is a tuple or a list with up to two names of
    files, as in Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, SocketX, Logging, LoggingHandlers, LoggingConfig,
  LoggingNet;

implementation

{ None, or not given }
function IsNone(V: TLogCfgValue): Boolean;
begin
  Result := (V = nil) or (V.Kind = lcNone);
end;

function IsSequence(V: TLogCfgValue): Boolean;
begin
  Result := (V <> nil) and (V.Kind in [lcList, lcTuple]);
end;

procedure WrongKind(const Wanted: string; V: TLogCfgValue);
begin
  { DOWNPORT: raise -> error code }
  raise ELoggingError.CreatePy('TypeError', 'expected ' + Wanted +
    ', not ' + V.TypeName);
end;

function TextOf(V: TLogCfgValue): string;
begin
  if V.Kind <> lcStr then
    WrongKind('str', V);
  Result := V.S;
end;

function NumberOf(V: TLogCfgValue; Default: Integer): Integer;
begin
  if IsNone(V) then
    Exit(Default);
  if V.Kind <> lcInt then
    WrongKind('int', V);
  Result := V.I;
end;

{ host, port = V }
procedure TakePair(V: TLogCfgValue; out First, Second: TLogCfgValue);
begin
  if Length(V.Items) < 2 then
    raise ELoggingError.CreatePy('ValueError',
      'not enough values to unpack (expected 2, got ' +
      IntToStr(Length(V.Items)) + ')');
  if Length(V.Items) > 2 then
    raise ELoggingError.CreatePy('ValueError',
      'too many values to unpack (expected 2)');
  First := V.Items[0];
  Second := V.Items[1];
end;

function MakeSocketHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LoggingConfig.LogCfgObject(TLogSocketHandler.CreateSocketHandler(
    TextOf(A[0]), NumberOf(A[1], NoPort)));
end;

function MakeDatagramHandler(const A, Extra: TLogCfgValueArray):
  TLogCfgValue;
begin
  Result := LoggingConfig.LogCfgObject(
    TLogDatagramHandler.CreateSocketHandler(TextOf(A[0]),
    NumberOf(A[1], NoPort)));
end;

function MakeSysLogHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Host, Port: TLogCfgValue;
  Facility, Kind: Integer;
  Handler: TLogSysLogHandler;
begin
  Facility := NumberOf(A[1], LOG_USER);
  Kind := NumberOf(A[2], 0);
  if A[0] = nil then
    Handler := TLogSysLogHandler.CreateSysLog('localhost', SYSLOG_UDP_PORT,
      Facility, Kind)
  else if IsSequence(A[0]) then
  begin
    TakePair(A[0], Host, Port);
    Handler := TLogSysLogHandler.CreateSysLog(TextOf(Host),
      NumberOf(Port, 0), Facility, Kind);
  end
  else
    Handler := TLogSysLogHandler.CreateSysLogUnix(TextOf(A[0]), Facility,
      Kind);
  Result := LoggingConfig.LogCfgObject(Handler);
end;

function MakeSMTPHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Host, Port, User, Password: TLogCfgValue;
  ToAddrs: TStringArray;
  Timeout: Double;
  I: Integer;
  Handler: TLogSMTPHandler;
begin
  Port := nil;
  Host := A[0];
  if IsSequence(Host) then
    TakePair(A[0], Host, Port);
  ToAddrs := nil;
  { one address may stand alone }
  if IsSequence(A[2]) then
  begin
    SetLength(ToAddrs, Length(A[2].Items));
    for I := 0 to High(ToAddrs) do
      ToAddrs[I] := TextOf(A[2].Items[I]);
  end
  else
  begin
    SetLength(ToAddrs, 1);
    ToAddrs[0] := TextOf(A[2]);
  end;
  Timeout := 5.0;
  if (A[6] <> nil) and (A[6].Kind = lcFloat) then
    Timeout := A[6].F
  else if A[6] <> nil then
    Timeout := NumberOf(A[6], 5);
  User := nil;
  Password := nil;
  if IsSequence(A[4]) then
    TakePair(A[4], User, Password);
  Handler := TLogSMTPHandler.CreateSMTP(TextOf(Host), NumberOf(Port, 0),
    TextOf(A[1]), ToAddrs, TextOf(A[3]), Timeout);
  Result := LoggingConfig.LogCfgObject(Handler);
  if User <> nil then
  begin
    Handler.UserName := TextOf(User);
    Handler.Password := TextOf(Password);
  end;
  Handler.Secure := not IsNone(A[5]);
  if IsSequence(A[5]) then
  begin
    if Length(A[5].Items) > 0 then
      Handler.KeyFile := TextOf(A[5].Items[0]);
    if Length(A[5].Items) > 1 then
      Handler.CertFile := TextOf(A[5].Items[1]);
  end;
end;

function MakeHTTPHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Method: string;
  User, Password: TLogCfgValue;
  Handler: TLogHTTPHandler;
begin
  Method := 'GET';
  if A[2] <> nil then
    Method := TextOf(A[2]);
  if not IsNone(A[5]) then
    WrongKind('None', A[5]);
  Handler := TLogHTTPHandler.CreateHTTP(TextOf(A[0]), TextOf(A[1]), Method,
    (A[3] <> nil) and A[3].Truthy);
  Result := LoggingConfig.LogCfgObject(Handler);
  if IsSequence(A[4]) then
  begin
    TakePair(A[4], User, Password);
    Handler.SetCredentials(TextOf(User), TextOf(Password));
  end;
end;

procedure RegisterHandlers;
const
  FACILITIES: array[0..23] of string = ('KERN', 'USER', 'MAIL', 'DAEMON',
    'AUTH', 'SYSLOG', 'LPR', 'NEWS', 'UUCP', 'CRON', 'AUTHPRIV', 'FTP',
    'NTP', 'SECURITY', 'CONSOLE', 'SOLCRON', 'LOCAL0', 'LOCAL1', 'LOCAL2',
    'LOCAL3', 'LOCAL4', 'LOCAL5', 'LOCAL6', 'LOCAL7');
  PREFIX = 'logging.handlers.';
var
  I: Integer;

  procedure Add(const Name, InitName: string;
    const Params: array of string; Required: Integer; AClass: TClass;
    Factory: TLogCfgFactory);
  begin
    LoggingConfig.LogConfigRegister(PREFIX + Name,
      LoggingConfig.LogConfigCallable(Name, InitName + '.__init__', Params,
      Required, [], False, True, AClass, Factory));
  end;

  procedure AddNumber(const Name: string; Value: Integer);
  begin
    LoggingConfig.LogConfigRegister(Name, LoggingConfig.LogCfgInt(Value));
  end;

begin
  Add('SocketHandler', 'SocketHandler', ['host', 'port'], 2,
    TLogSocketHandler, @MakeSocketHandler);
  Add('DatagramHandler', 'DatagramHandler', ['host', 'port'], 2,
    TLogDatagramHandler, @MakeDatagramHandler);
  Add('SysLogHandler', 'SysLogHandler', ['address', 'facility', 'socktype'],
    0, TLogSysLogHandler, @MakeSysLogHandler);
  Add('SMTPHandler', 'SMTPHandler', ['mailhost', 'fromaddr', 'toaddrs',
    'subject', 'credentials', 'secure', 'timeout'], 4, TLogSMTPHandler,
    @MakeSMTPHandler);
  Add('HTTPHandler', 'HTTPHandler', ['host', 'url', 'method', 'secure',
    'credentials', 'context'], 2, TLogHTTPHandler, @MakeHTTPHandler);
  { ext://logging.handlers.SysLogHandler.LOG_LOCAL0 and so on }
  for I := 0 to High(FACILITIES) do
    AddNumber(PREFIX + 'SysLogHandler.LOG_' + FACILITIES[I], I);
  LoggingConfig.LogConfigRegisterModule('socket', False);
  AddNumber('socket.SOCK_STREAM', SOCK_STREAM);
  AddNumber('socket.SOCK_DGRAM', SOCK_DGRAM);
end;

initialization
  RegisterHandlers;
end.
