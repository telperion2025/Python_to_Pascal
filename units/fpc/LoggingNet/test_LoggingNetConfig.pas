program test_LoggingNetConfig;

{ Console test runner for LoggingNetConfig: configurations that name the
  handlers of LoggingNet. The errors are those of CPython 3.12.13. Nothing
  is sent. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, Json, SocketX, TestKit, Logging,
  LoggingConfig, LoggingNet, LoggingNetConfig;

function Config(const Handler: string): TJsonValue;
begin
  Result := Json.JsonParse('{"version": 1, "handlers": {"h": ' + Handler +
    '}, "root": {"handlers": ["h"], "level": "INFO"}}');
end;

{ the handler that the configuration makes }
function Make(const Handler: string): TLogHandler;
begin
  LoggingConfig.LogDictConfig(Config(Handler));
  Result := Logging.LogRoot.Handlers[0];
end;

procedure Fails(const Handler, Expected: string);
var
  Got: string;
begin
  Got := 'no error';
  try
    Make(Handler);
  except
    on E: ELoggingError do
    begin
      Got := E.PyType + ': ' + E.Message;
      if E.Cause is ELoggingError then
        Got := Got + ' / ' + ELoggingError(E.Cause).PyType + ': ' +
          E.Cause.Message
      else if E.Cause is EPyError then
        Got := Got + ' / ' + EPyError(E.Cause).PyName + ': ' +
          E.Cause.Message;
    end;
  end;
  CheckStr(Expected, Got, 'fails: ' + Handler);
end;

procedure TestHandlers;
var
  H: TLogHandler;
  Sys: TLogSysLogHandler;
  Mail: TLogSMTPHandler;
  Web: TLogHTTPHandler;
begin
  H := Make('{"class": "logging.handlers.SocketHandler", ' +
    '"host": "localhost", "port": 9020, "level": "ERROR"}');
  CheckStr('TLogSocketHandler', H.ClassName, 'SocketHandler');
  CheckStr('localhost', TLogSocketHandler(H).Host, 'its host');
  CheckInt(9020, TLogSocketHandler(H).Port, 'its port');
  CheckInt(LOG_ERROR, H.Level, 'its level');

  H := Make('{"class": "logging.handlers.DatagramHandler", ' +
    '"host": "/tmp/socket", "port": null}');
  CheckStr('TLogDatagramHandler', H.ClassName, 'DatagramHandler');
  CheckInt(NoPort, TLogSocketHandler(H).Port, 'no port');

  Sys := Make('{"class": "logging.handlers.SysLogHandler", ' +
    '"address": ["127.0.0.1", 9514], ' +
    '"facility": "ext://logging.handlers.SysLogHandler.LOG_LOCAL3"}')
    as TLogSysLogHandler;
  CheckInt(LOG_LOCAL3, Sys.Facility, 'SysLogHandler');
  Check(Sys.Sock <> nil, 'its socket');
  Sys := Make('{"class": "logging.handlers.SysLogHandler", ' +
    '"address": ["127.0.0.1", 9514], ' +
    '"socktype": "ext://socket.SOCK_DGRAM"}') as TLogSysLogHandler;
  CheckInt(LOG_USER, Sys.Facility, 'the default facility');
  CheckInt(SOCK_DGRAM, Sys.SockType, 'socktype');

  Mail := Make('{"class": "logging.handlers.SMTPHandler", ' +
    '"mailhost": ["mail.example.org", 587], "fromaddr": "a@example.org", ' +
    '"toaddrs": ["b@example.org", "c@example.org"], "subject": "Oh no", ' +
    '"credentials": ["user", "word"], "secure": ["key.pem", "cert.pem"], ' +
    '"timeout": 2.5}') as TLogSMTPHandler;
  CheckStr('mail.example.org', Mail.MailHost, 'SMTPHandler');
  CheckInt(587, Mail.MailPort, 'mail port');
  CheckInt(2, Length(Mail.ToAddrs), 'toaddrs');
  CheckStr('user word', Mail.UserName + ' ' + Mail.Password, 'credentials');
  Check(Mail.Secure, 'secure');
  CheckStr('key.pem cert.pem', Mail.KeyFile + ' ' + Mail.CertFile, 'files');
  Check(Mail.Timeout = 2.5, 'timeout');
  Mail := Make('{"class": "logging.handlers.SMTPHandler", ' +
    '"mailhost": "mail.example.org", "fromaddr": "a@example.org", ' +
    '"toaddrs": "b@example.org", "subject": "Oh no"}') as TLogSMTPHandler;
  CheckInt(0, Mail.MailPort, 'the port of smtplib');
  CheckStr('b@example.org', Mail.ToAddrs[0], 'one address');
  Check(not Mail.Secure and (Mail.Timeout = 5), 'the defaults');

  Web := Make('{"class": "logging.handlers.HTTPHandler", ' +
    '"host": "example.org:8080", "url": "/log", "method": "post", ' +
    '"credentials": ["user", "word"]}') as TLogHTTPHandler;
  CheckStr('example.org:8080 /log POST', Web.Host + ' ' + Web.Url + ' ' +
    Web.Method, 'HTTPHandler');
  Check(Web.HasCredentials and not Web.Secure, 'its credentials');
end;

procedure TestErrors;
begin
  Fails('{"class": "logging.handlers.HTTPHandler", "host": "h", ' +
    '"url": "/", "method": "PUT"}',
    'ValueError: Unable to configure handler ''h'' / ' +
    'ValueError: method must be GET or POST');
  Fails('{"class": "logging.handlers.SocketHandler", "host": "h"}',
    'ValueError: Unable to configure handler ''h'' / ' +
    'TypeError: SocketHandler.__init__() missing 1 required positional ' +
    'argument: ''port''');
  Fails('{"class": "logging.handlers.SysLogHandler", "address": ["h"]}',
    'ValueError: Unable to configure handler ''h'' / ' +
    'ValueError: not enough values to unpack (expected 2, got 1)');
  Fails('{"class": "logging.handlers.SMTPHandler", "mailhost": [1, 2, 3], ' +
    '"fromaddr": "a", "toaddrs": "b", "subject": "s"}',
    'ValueError: Unable to configure handler ''h'' / ' +
    'ValueError: too many values to unpack (expected 2)');
end;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  TestHandlers;
  TestErrors;
  if TestFinish <> 0 then
    Halt(1);
end.
