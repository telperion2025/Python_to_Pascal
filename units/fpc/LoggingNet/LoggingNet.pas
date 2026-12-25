unit LoggingNet;

{ LoggingNet - the network handlers of Python's logging.handlers.

  Translated from CPython Lib/logging/handlers.py (v3.12.13), per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt). The handlers for
  files and queues are in LoggingHandlers; these are apart from them, so that
  a program that logs to files does not get the network units.

    H := TLogSysLogHandler.CreateSysLogUnix('/dev/log');
    H.Ident := 'myprogram: ';
    Logging.LogRoot.AddHandler(H);

  Here are SocketHandler, DatagramHandler, SysLogHandler, SMTPHandler and
  HTTPHandler. NTEventLogHandler is left out: Python gets the event log from
  the pywin32 package, which is not in its standard library.

  Adaptations:
  - An address that Python takes as a (host, port) tuple is two arguments.
    A port of NoPort is None: the host is then the path of a Unix socket. On
    Windows this raises AttributeError, as socket.AF_UNIX does there.
  - SysLogHandler's socktype is a kind of SocketX, or 0 for None.
    encodePriority takes numbers or names, in overloads.
  - The credentials of SMTPHandler and HTTPHandler are fields. An SMTP login
    is made if UserName is not empty; Secure starts TLS before it, with
    KeyFile and CertFile if they are set. HTTP sends the credentials if
    HasCredentials is set.
  - makePickle gives the bytes that Python's pickler writes if no two values
    of the record are the same object.
  - HTTPHandler.mapLogRecord gives names and values. An SSL context stays the
    caller's.
  - LoggingConfig does not know these classes. A configuration that names one
    needs a factory from the program (LogConfigRegister).
  - HTTPHandler and SMTPHandler close their connections also after an
    error. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, SocketX, Ssl, HttpClient, Logging, LoggingHandlers;

const
  { None as a port }
  NoPort = -1;

type
  { SocketHandler: sends each record as a pickle with its length before it }
  TLogSocketHandler = class(TLogHandler)
  private
    FHasRetryTime: Boolean;
    FRetryTime: Double;
  protected
    function Address: TSockAddress;
    function MakeSocket: TPySocket; virtual;
    procedure DropSocket;
  public
    Host: string;
    Port: Integer;
    { nil while there is no connection }
    Sock: TPySocket;
    { after an error, close the socket and connect again for the next
      record }
    CloseOnError: Boolean;
    { seconds; the wait before another attempt grows by the factor }
    RetryStart, RetryMax, RetryFactor: Double;
    RetryPeriod: Double;
    constructor CreateSocketHandler(const AHost: string;
      APort: Integer = NoPort);
    procedure CreateSocket; virtual;
    procedure Send(const Data: TByteArray); virtual;
    function MakePickle(var Rec: TLogRecord): TByteArray; virtual;
    procedure HandleError(const Rec: TLogRecord); override;
    procedure Emit(var Rec: TLogRecord); override;
    procedure Close; override;
    { retryTime: False for None }
    function GetRetryTime(out T: Double): Boolean;
  end;

  { DatagramHandler }
  TLogDatagramHandler = class(TLogSocketHandler)
  protected
    function MakeSocket: TPySocket; override;
  public
    procedure Send(const Data: TByteArray); override;
  end;

const
  { priorities }
  LOG_EMERG = 0;           { the system cannot be used }
  LOG_ALERT = 1;           { action must be taken immediately }
  LOG_CRIT = 2;
  LOG_ERR = 3;
  SYSLOG_WARNING = 4;      { LOG_WARNING is a level of Logging }
  LOG_NOTICE = 5;          { normal but significant }
  SYSLOG_INFO = 6;
  SYSLOG_DEBUG = 7;

  { facilities }
  LOG_KERN = 0;            { kernel messages }
  LOG_USER = 1;            { random messages of users }
  LOG_MAIL = 2;
  LOG_DAEMON = 3;
  LOG_AUTH = 4;            { security messages }
  LOG_SYSLOG = 5;          { made by syslogd itself }
  LOG_LPR = 6;             { line printer }
  LOG_NEWS = 7;
  LOG_UUCP = 8;
  LOG_CRON = 9;
  LOG_AUTHPRIV = 10;       { security messages (private) }
  LOG_FTP = 11;
  LOG_NTP = 12;
  LOG_SECURITY = 13;       { log audit }
  LOG_CONSOLE = 14;        { log alert }
  LOG_SOLCRON = 15;        { scheduling daemon of Solaris }
  { 16 to 23 are for local use }
  LOG_LOCAL0 = 16;
  LOG_LOCAL1 = 17;
  LOG_LOCAL2 = 18;
  LOG_LOCAL3 = 19;
  LOG_LOCAL4 = 20;
  LOG_LOCAL5 = 21;
  LOG_LOCAL6 = 22;
  LOG_LOCAL7 = 23;

type
  { SysLogHandler }
  TLogSysLogHandler = class(TLogHandler)
  private
    FHost: string;
    FPort: Integer;
    FKind: Integer;
    FSock: TPySocket;
    procedure ConnectUnix;
  public
    Facility: Integer;
    { before every message }
    Ident: string;
    { some old syslog daemons expect a zero byte at the end }
    AppendNul: Boolean;
    { a syslog server; AKind 0 is SOCK_DGRAM }
    constructor CreateSysLog(const AHost: string; APort: Integer;
      AFacility: Integer = LOG_USER; AKind: Integer = 0);
    { a Unix socket, such as '/dev/log'; AKind 0 tries both kinds }
    constructor CreateSysLogUnix(const APath: string;
      AFacility: Integer = LOG_USER; AKind: Integer = 0);
    procedure CreateSocket; virtual;
    function EncodePriority(AFacility, Priority: Integer): Integer;
    { KeyError for a name that is not there }
    function EncodePriority(const AFacility, Priority: string): Integer;
    { the syslog name of the level, 'warning' for another one }
    function MapPriority(const ALevelName: string): string; virtual;
    procedure Emit(var Rec: TLogRecord); override;
    procedure Close; override;
    property Sock: TPySocket read FSock;
    { 0 for None }
    property SockType: Integer read FKind;
  end;

  { SMTPHandler }
  TLogSMTPHandler = class(TLogHandler)
  public
    MailHost: string;
    { 0 for the port of smtplib }
    MailPort: Integer;
    FromAddr: string;
    ToAddrs: TStringArray;
    Subject: string;
    UserName, Password: string;
    Secure: Boolean;
    KeyFile, CertFile: string;
    Timeout: Double;
    constructor CreateSMTP(const AMailHost: string; AMailPort: Integer;
      const AFromAddr: string; const AToAddrs: array of string;
      const ASubject: string; const ATimeout: Double = 5.0);
    { override this for a subject that depends on the record }
    function GetSubject(var Rec: TLogRecord): string; virtual;
    procedure Emit(var Rec: TLogRecord); override;
  end;

  { HTTPHandler }
  TLogHTTPHandler = class(TLogHandler)
  public
    Host: string;
    Url: string;
    Method: string;
    Secure: Boolean;
    HasCredentials: Boolean;
    UserName, Password: string;
    Context: TSSLContext;
    constructor CreateHTTP(const AHost, AUrl: string;
      const AMethod: string = 'GET'; ASecure: Boolean = False;
      AContext: TSSLContext = nil);
    procedure SetCredentials(const AUserName, APassword: string);
    { what is sent of the record; all of it by default }
    procedure MapLogRecord(var Rec: TLogRecord; out Names: TStringArray;
      out Values: TLogValueArray); virtual;
    { override this for a connection of another kind, such as through a
      proxy }
    function GetConnection(const AHost: string; ASecure: Boolean):
      THTTPConnection; virtual;
    procedure Emit(var Rec: TLogRecord); override;
  end;

implementation

uses
  PyErrors, PyIO, Json, StringX, Pickle, Base64X, UrlParser, Email, Smtplib;

{ ---- SocketHandler ---- }

constructor TLogSocketHandler.CreateSocketHandler(const AHost: string;
  APort: Integer);
begin
  { the empty handler first, with its lock }
  Create;
  Host := AHost;
  Port := APort;
  { the parameters of the exponential backoff }
  RetryStart := 1.0;
  RetryMax := 30.0;
  RetryFactor := 2.0;
end;

{ a Unix socket, or the error of Python where there are none }
function NewUnixSocket(Kind: Integer): TPySocket;
begin
  {$IFDEF UNIX}
  Result := TPySocket.Create(AF_UNIX, Kind);
  {$ELSE}
  Result := nil;
  { DOWNPORT: raise -> error code }
  raise EPyAttributeError.Create('module ''socket'' has no attribute ' +
    '''AF_UNIX''');
  {$ENDIF}
end;

function TLogSocketHandler.Address: TSockAddress;
begin
  { without a port, the host is the path of a Unix socket }
  if Port = NoPort then
    Result := SocketX.UnixAddr(Host)
  else
    Result := SocketX.InetAddr(Host, Port);
end;

function TLogSocketHandler.MakeSocket: TPySocket;
begin
  if Port <> NoPort then
    { one second at most, as the program waits for it }
    Exit(SocketX.CreateConnection(Host, Port, 1));
  Result := NewUnixSocket(SOCK_STREAM);
  try
    Result.SetTimeout(1);
    Result.Connect(Address);
  { do not leave the socket open after an error }
  except
    Result.Free;
    raise;
  end;
end;

procedure TLogSocketHandler.CreateSocket;
var
  Now: Double;
begin
  Now := Logging.LogTime;
  { Without a retry time, this is the first time after a disconnect. With one,
    it must have come. }
  if FHasRetryTime and (Now < FRetryTime) then
    Exit;
  try
    Sock := MakeSocket;
    { next time, no delay before trying }
    FHasRetryTime := False;
  except
    on EPyOSError do
    begin
      { the first failure of a row }
      if not FHasRetryTime then
        RetryPeriod := RetryStart
      else
      begin
        { wait twice as long each time, up to the limit }
        RetryPeriod := RetryPeriod * RetryFactor;
        if RetryPeriod > RetryMax then
          RetryPeriod := RetryMax;
      end;
      FRetryTime := Now + RetryPeriod;
      FHasRetryTime := True;
    end;
  end;
end;

function TLogSocketHandler.GetRetryTime(out T: Double): Boolean;
begin
  Result := FHasRetryTime;
  T := FRetryTime;
end;

procedure TLogSocketHandler.DropSocket;
var
  Old: TPySocket;
begin
  { the field is nil before the socket goes }
  Old := Sock;
  Sock := nil;
  Old.Free;
end;

procedure TLogSocketHandler.Send(const Data: TByteArray);
begin
  if Sock = nil then
    CreateSocket;
  { it can still be nil, if the retry time has not come or if connecting
    failed again }
  if Sock = nil then
    Exit;
  try
    Sock.SendAll(Data);
  except
    { the next message connects again }
    on EPyOSError do
      DropSocket;
  end;
end;

{ A value of a record for the pickler. In Python, two texts that are equal,
  such as the name and the module, are two objects. Fresh says so. }
function PickleOf(const V: TLogValue): TPickleValue;
var
  I: Integer;
begin
  case V.Kind of
    jkBool: Result := Pickle.PickleBool(V.BoolValue);
    jkNumber:
      if V.IsInt then
        { a whole number stays whole }
        Result := Pickle.PickleInt(V.IntValue)
      else
        Result := Pickle.PickleFloat(V.NumberValue);
    jkString: Result := Pickle.PickleStr(V.StringValue);
    jkArray:
      begin
        if StringX.IsPyTuple(V) then
          Result := Pickle.PickleTuple
        else
          Result := Pickle.PickleList;
        SetLength(Result.Items, Length(V.Items));
        { one level deeper }
        for I := 0 to High(V.Items) do
          Result.Items[I] := PickleOf(V.Items[I]);
      end;
    jkObject:
      begin
        Result := Pickle.PickleDict;
        for I := 0 to High(V.Keys) do
          Pickle.PickleDictSet(Result, Pickle.PickleStr(V.Keys[I]),
            PickleOf(V.Values[I]));
      end;
  else
    Result := Pickle.PickleNone;
  end;
  { nothing in here was seen before }
  Result.Fresh := True;
end;

function TLogSocketHandler.MakePickle(var Rec: TLogRecord): TByteArray;
var
  Names: TStringArray;
  Values: TLogValueArray;
  D: TPickleValue;
  Data: TByteArray;
  I, N: Integer;
begin
  if Rec.ExcInfo.Present then
    { only for the text of the traceback, which this keeps in ExcText }
    FormatRecord(Rec);
  { The message and its arguments may not be available at the other end, so
    their text goes there. 'message' would only repeat it. }
  Logging.LogRecordDict(Rec, Names, Values);
  D := Pickle.PickleDict;
  for I := 0 to High(Names) do
    case Names[I] of
      'msg': Pickle.PickleDictSet(D, Pickle.PickleStr('msg'),
          { the finished text in place of the format }
          PickleOf(Json.JsonString(Logging.LogRecordGetMessage(Rec))));
      { the text already has them in it }
      'args', 'exc_info': Pickle.PickleDictSet(D,
          Pickle.PickleStr(Names[I]), Pickle.PickleNone);
      'message': ;
    else
      Pickle.PickleDictSet(D, Pickle.PickleStr(Names[I]),
        PickleOf(Values[I]));
    end;
  { protocol 1, which all versions of Python can read }
  Data := Pickle.PickleDumps(D, 1);
  N := Length(Data);
  Result := nil;
  SetLength(Result, N + 4);
  { the length in 4 bytes, the highest byte first }
  for I := 0 to 3 do
    Result[I] := (N shr (24 - 8 * I)) and $FF;
  Move(Data[0], Result[4], N);
end;

procedure TLogSocketHandler.HandleError(const Rec: TLogRecord);
begin
  if CloseOnError and (Sock <> nil) then
    { connect again next time }
    DropSocket
  else
    inherited HandleError(Rec);
end;

procedure TLogSocketHandler.Emit(var Rec: TLogRecord);
begin
  try
    Send(MakePickle(Rec));
  except
    on E: Exception do
      HandleError(Rec);
  end;
end;

procedure TLogSocketHandler.Close;
begin
  Acquire;
  try
    { the socket is closed under the lock, as others may write }
    DropSocket;
    inherited Close;
  finally
    Release;
  end;
end;

{ ---- DatagramHandler ---- }

function TLogDatagramHandler.MakeSocket: TPySocket;
begin
  if Port = NoPort then
    { a message in one packet, without a connection }
    Result := NewUnixSocket(SOCK_DGRAM)
  else
    Result := TPySocket.Create(AF_INET, SOCK_DGRAM);
end;

procedure TLogDatagramHandler.Send(const Data: TByteArray);
begin
  if Sock = nil then
    CreateSocket;
  if Sock = nil then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''sendto''');
  { each packet names its goal }
  Sock.SendTo(Data, Address);
end;

{ ---- SysLogHandler ---- }

type
  TSysLogName = record
    Name: string;
    Code: Integer;
  end;

{ names as in the C header, with their numbers }
const
  PriorityNames: array[0..11] of TSysLogName = (
    (Name: 'alert'; Code: LOG_ALERT),
    (Name: 'crit'; Code: LOG_CRIT),
    (Name: 'critical'; Code: LOG_CRIT),
    (Name: 'debug'; Code: SYSLOG_DEBUG),
    (Name: 'emerg'; Code: LOG_EMERG),
    (Name: 'err'; Code: LOG_ERR),
    (Name: 'error'; Code: LOG_ERR),
    (Name: 'info'; Code: SYSLOG_INFO),
    (Name: 'notice'; Code: LOG_NOTICE),
    (Name: 'panic'; Code: LOG_EMERG),
    (Name: 'warn'; Code: SYSLOG_WARNING),
    (Name: 'warning'; Code: SYSLOG_WARNING));

  FacilityNames: array[0..23] of TSysLogName = (
    (Name: 'auth'; Code: LOG_AUTH),
    (Name: 'authpriv'; Code: LOG_AUTHPRIV),
    (Name: 'console'; Code: LOG_CONSOLE),
    (Name: 'cron'; Code: LOG_CRON),
    (Name: 'daemon'; Code: LOG_DAEMON),
    (Name: 'ftp'; Code: LOG_FTP),
    (Name: 'kern'; Code: LOG_KERN),
    (Name: 'lpr'; Code: LOG_LPR),
    (Name: 'mail'; Code: LOG_MAIL),
    (Name: 'news'; Code: LOG_NEWS),
    (Name: 'ntp'; Code: LOG_NTP),
    (Name: 'security'; Code: LOG_SECURITY),
    (Name: 'solaris-cron'; Code: LOG_SOLCRON),
    (Name: 'syslog'; Code: LOG_SYSLOG),
    (Name: 'user'; Code: LOG_USER),
    (Name: 'uucp'; Code: LOG_UUCP),
    (Name: 'local0'; Code: LOG_LOCAL0),
    (Name: 'local1'; Code: LOG_LOCAL1),
    (Name: 'local2'; Code: LOG_LOCAL2),
    (Name: 'local3'; Code: LOG_LOCAL3),
    (Name: 'local4'; Code: LOG_LOCAL4),
    (Name: 'local5'; Code: LOG_LOCAL5),
    (Name: 'local6'; Code: LOG_LOCAL6),
    (Name: 'local7'; Code: LOG_LOCAL7));

function CodeOf(const Names: array of TSysLogName; const Name: string):
  Integer;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I].Name = Name then
      Exit(Names[I].Code);
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(StringX.PythonReprStr(Name));
end;

constructor TLogSysLogHandler.CreateSysLog(const AHost: string;
  APort: Integer; AFacility: Integer; AKind: Integer);
begin
  Create;
  FHost := AHost;
  FPort := APort;
  Facility := AFacility;
  FKind := AKind;
  { some servers want a zero at the end }
  AppendNul := True;
  CreateSocket;
end;

constructor TLogSysLogHandler.CreateSysLogUnix(const APath: string;
  AFacility: Integer; AKind: Integer);
begin
  CreateSysLog(APath, NoPort, AFacility, AKind);
end;

procedure TLogSysLogHandler.ConnectUnix;

  procedure Attempt(Kind: Integer);
  begin
    FSock := NewUnixSocket(Kind);
    FSock.Connect(SocketX.UnixAddr(FHost));
    { it worked, so this is the kind from here on }
    FKind := Kind;
  end;

begin
  try
    { packets first, then a stream }
    if FKind = 0 then
      Attempt(SOCK_DGRAM)
    else
      Attempt(FKind);
  except
    on EPyOSError do
    begin
      { no half made socket }
      FreeAndNil(FSock);
      if FKind <> 0 then
        { the user did not ask to fall back }
        raise;
      try
        Attempt(SOCK_STREAM);
      except
        FreeAndNil(FSock);
        raise;
      end;
    end;
  end;
end;

procedure TLogSysLogHandler.CreateSocket;
var
  Infos: TAddrInfoArray;
  Kind, I: Integer;
begin
  if FPort = NoPort then
  begin
    { The server may not be there yet. openlog() of C ignores that as well. }
    try
      { the first message tries again }
      ConnectUnix;
    except
      on EPyOSError do ;
    end;
    Exit;
  end;
  Kind := FKind;
  { the usual way of syslog is UDP }
  if Kind = 0 then
    Kind := SOCK_DGRAM;
  Infos := SocketX.GetAddrInfo(FHost, FPort, 0, Kind);
  if Infos = nil then
    { DOWNPORT: raise -> error code }
    raise EPyOSError.Create('getaddrinfo returns an empty list');
  { the host can have more than one address }
  for I := 0 to High(Infos) do
    try
      FSock := TPySocket.Create(Infos[I].Family, Infos[I].Kind,
        Infos[I].Proto);
      { UDP needs no connection }
      if Infos[I].Kind = SOCK_STREAM then
        FSock.Connect(Infos[I].Addr);
      FKind := Infos[I].Kind;
      Break;
    except
      on EPyOSError do
      begin
        FreeAndNil(FSock);
        { none of them has worked }
        if I = High(Infos) then
          raise;
      end;
    end;
end;

function TLogSysLogHandler.EncodePriority(AFacility, Priority: Integer):
  Integer;
begin
  { the place in the upper bits, the priority in the lower three }
  Result := (AFacility shl 3) or Priority;
end;

function TLogSysLogHandler.EncodePriority(const AFacility,
  Priority: string): Integer;
begin
  Result := EncodePriority(CodeOf(FacilityNames, AFacility),
    CodeOf(PriorityNames, Priority));
end;

function TLogSysLogHandler.MapPriority(const ALevelName: string): string;
begin
  case ALevelName of
    'DEBUG': Result := 'debug';
    'INFO': Result := 'info';
    'ERROR': Result := 'error';
    'CRITICAL': Result := 'critical';
  else
    { all other levels, also those of the program }
    Result := 'warning';
  end;
end;

procedure TLogSysLogHandler.Emit(var Rec: TLogRecord);
var
  Msg: string;
begin
  try
    { the name of the program can stand in front }
    Msg := Ident + FormatRecord(Rec);
    if AppendNul then
      Msg := Msg + #0;
    { the number in angle brackets comes first }
    Msg := '<' + IntToStr(EncodePriority(Facility, CodeOf(PriorityNames,
      MapPriority(Rec.LevelName)))) + '>' + Msg;
    if FPort = NoPort then
    begin
      { a socket that went away is made again, once }
      { try the old socket, and fall through to a new one on an error }
      if FSock <> nil then
        try
          FSock.SendStr(Msg);
          Exit;
        except
          on EPyOSError do
            FreeAndNil(FSock);
        end;
      ConnectUnix;
      FSock.SendStr(Msg);
      Exit;
    end;
    if FSock = nil then
      CreateSocket;
    if FKind = SOCK_DGRAM then
      { the goal must be named in each packet }
      FSock.SendToStr(Msg, SocketX.InetAddr(FHost, FPort))
    else
      FSock.SendAllStr(Msg);
  except
    on E: Exception do
      { a log message must never stop the program }
      HandleError(Rec);
  end;
end;

procedure TLogSysLogHandler.Close;
begin
  Acquire;
  try
    FreeAndNil(FSock);
    inherited Close;
  finally
    Release;
  end;
end;

{ ---- SMTPHandler ---- }

constructor TLogSMTPHandler.CreateSMTP(const AMailHost: string;
  AMailPort: Integer; const AFromAddr: string;
  const AToAddrs: array of string; const ASubject: string;
  const ATimeout: Double);
var
  I: Integer;
begin
  Create;
  MailHost := AMailHost;
  MailPort := AMailPort;
  FromAddr := AFromAddr;
  SetLength(ToAddrs, Length(AToAddrs));
  for I := 0 to High(AToAddrs) do
    ToAddrs[I] := AToAddrs[I];
  Subject := ASubject;
  Timeout := ATimeout;
end;

function TLogSMTPHandler.GetSubject(var Rec: TLogRecord): string;
begin
  Result := Subject;
end;

procedure TLogSMTPHandler.Emit(var Rec: TLogRecord);
var
  Client: TSMTPClient;
  Msg: TEmailMessage;
  TlsContext: TSSLContext;
begin
  { so that the end can free what is there }
  Client := nil;
  Msg := nil;
  TlsContext := nil;
  try
    try
      Client := TSMTPClient.Create(MailHost, MailPort, '', Timeout);
      Msg := TEmailMessage.Create;
      Msg.SetItem('From', FromAddr);
      { all receivers in one line }
      Msg.SetItem('To', string.Join(',', ToAddrs));
      Msg.SetItem('Subject', GetSubject(Rec));
      { email.utils.localtime() }
      Msg.SetItem('Date', Email.FormatDate(Logging.LogTime, True));
      Msg.SetContent(Email.ContentStr(FormatRecord(Rec)));
      { log in only when a name is given }
      if UserName <> '' then
      begin
        if Secure then
        begin
          TlsContext := Ssl.CreateUnverifiedContext;
          if (KeyFile <> '') and (CertFile = '') then
            { DOWNPORT: raise -> error code }
            raise EPyValueError.Create('certfile must be specified');
          if CertFile <> '' then
            TlsContext.LoadCertChain(CertFile, KeyFile);
          { greet again, as the first greeting was not encrypted }
          Client.Ehlo;
          Client.StartTls(TlsContext);
          Client.Ehlo;
        end;
        Client.Login(UserName, Password);
      end;
      Client.SendMessage(string(Msg.AsBytes));
      Client.Quit;
    finally
      Client.Free;
      { the client goes first, as it still uses this }
      TlsContext.Free;
      Msg.Free;
    end;
  except
    on E: Exception do
      HandleError(Rec);
  end;
end;

{ ---- HTTPHandler ---- }

constructor TLogHTTPHandler.CreateHTTP(const AHost, AUrl: string;
  const AMethod: string; ASecure: Boolean; AContext: TSSLContext);
begin
  Create;
  Method := UpperCase(AMethod);
  if (Method <> 'GET') and (Method <> 'POST') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('method must be GET or POST');
  if not ASecure and (AContext <> nil) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('context parameter only makes sense with ' +
      'secure=True');
  Host := AHost;
  Url := AUrl;
  Secure := ASecure;
  Context := AContext;
end;

procedure TLogHTTPHandler.SetCredentials(const AUserName,
  APassword: string);
begin
  HasCredentials := True;
  UserName := AUserName;
  Password := APassword;
end;

procedure TLogHTTPHandler.MapLogRecord(var Rec: TLogRecord;
  out Names: TStringArray; out Values: TLogValueArray);
begin
  { a class below can choose other fields }
  Logging.LogRecordDict(Rec, Names, Values);
end;

function TLogHTTPHandler.GetConnection(const AHost: string;
  ASecure: Boolean): THTTPConnection;
begin
  if ASecure then
    Result := THTTPSConnection.Create(AHost, -1, TimeoutDefault, Context)
  else
    Result := THTTPConnection.Create(AHost);
end;

procedure TLogHTTPHandler.Emit(var Rec: TLogRecord);
var
  Conn: THTTPConnection;
  Names: TStringArray;
  Values: TLogValueArray;
  Pairs: TNameValueArray;
  Data, Target: string;
  Raw: TByteArray;
  I: Integer;
begin
  { so that the end can free what is there }
  Conn := nil;
  try
    try
      Conn := GetConnection(Host, Secure);
      MapLogRecord(Rec, Names, Values);
      Pairs := nil;
      SetLength(Pairs, Length(Names));
      for I := 0 to High(Names) do
      begin
        Pairs[I].Name := Names[I];
        { the arguments have a form of their own }
        if Names[I] = 'args' then
          Pairs[I].Value := Logging.LogArgsStr(Values[I])
        else
          Pairs[I].Value := Logging.LogValueStr(Values[I]);
      end;
      Data := UrlParser.UrlEncode(Pairs);
      Target := Url;
      { with GET the data stands in the address }
      if Method = 'GET' then
        if Pos('?', Target) > 0 then
          Target := Target + '&' + Data
        else
          Target := Target + '?' + Data;
      { this sends the Host header as well }
      Conn.PutRequest(Method, Target);
      if Method = 'POST' then
      begin
        Conn.PutHeader('Content-type', 'application/x-www-form-urlencoded');
        Conn.PutHeader('Content-length', IntToStr(Length(Data)));
      end;
      if HasCredentials then
      begin
        Raw := PyIO.BytesOf(UserName + ':' + Password);
        { name and password in one text, as Base64 }
        Conn.PutHeader('Authorization', 'Basic ' +
          Base64X.B64Encode(Raw));
      end;
      Conn.EndHeaders;
      { with POST it follows after the headers }
      if Method = 'POST' then
        Conn.Send(HttpClient.BytesBody(Data));
      { nothing can be done with the answer }
      { read it, so that the server can finish }
      Conn.GetResponse.Free;
    finally
      Conn.Free;
    end;
  except
    { a log message must never stop the program }
    on E: Exception do
      HandleError(Rec);
  end;
end;

end.
