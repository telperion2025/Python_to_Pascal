unit Smtplib;

{ Smtplib - Free Pascal port of Python's smtplib module.

  Translated from CPython 3.12 Lib/smtplib.py: the SMTP and ESMTP client
  over a socket, SMTP_SSL and STARTTLS over the Ssl unit, and LMTP over
  TCP or a Unix socket.

  Adaptations:
  - SMTP(host, port, local_hostname, timeout, source_address) is
    TSMTPClient.Create with the same arguments in the same order. As in
    Python it connects when there is a host, and raises SMTPConnectError
    unless the answer is 220. SMTP_SSL is TSMTPSSLClient, LMTP is
    TLMTPClient.
  - Create(Stream) talks over any TStream instead, which the client then
    owns. It reads nothing: call ConnectWelcome for the greeting.
  - Replies are TSmtpReply records; their text is bytes, held in a string
    as they came. An empty string stands for None as a host name or
    address, nil for no options and for to_addrs=None.
  - The dictionary of refused recipients is a TSmtpRefused record, in the
    order of the addresses.
  - Data and SendMail take the message as a string, a str of ASCII whose
    line ends become CRLF, or as TByteArray, bytes that stay as they are.
  - SendMessage takes a message of the Email unit, one of Mailbox, or the
    text of a message, which is read as message_from_bytes does. When an
    address is not ASCII, a message with the policy compat32 (the default)
    raises Python's TypeError; a text or a message of Mailbox, which have
    no policy, are sent with SMTPUTF8 then, their headers as they are.
  - __exit__ is CloseWithQuit. The auth methods are Boolean functions,
    False for None.
  - What set_debuglevel() prints goes to OnDebug, or to the standard
    error stream without one. A level above 1 puts the time before it.
  - Without OpenSSL, TLS raises the error of the Ssl unit.
  - Text and bytes are the same in the audit events. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl, Mailbox,
  Email;

type
  { a subclass of OSError in Python too }
  ESMTPException = class(EPyOSError)
  public
    function PyName: string; override;
  end;
  ESMTPNotSupportedError = class(ESMTPException)
  public
    function PyName: string; override;
  end;
  ESMTPServerDisconnected = class(ESMTPException)
  public
    function PyName: string; override;
  end;
  ESMTPResponseException = class(ESMTPException)
  public
    SmtpCode: Integer;
    SmtpError: string;
    constructor Create(Code: Integer; const Msg: string);
    function PyName: string; override;
  end;
  ESMTPSenderRefused = class(ESMTPResponseException)
  public
    Sender: string;
    constructor Create(Code: Integer; const Msg, ASender: string);
    function PyName: string; override;
  end;
  ESMTPRecipientsRefused = class(ESMTPException)
  public
    RecipKeys: TStringArray;
    RecipCodes: array of Integer;
    RecipMsgs: TStringArray;
    constructor Create(const Keys, Msgs: TStringArray;
      const Codes: array of Integer);
    function PyName: string; override;
  end;
  ESMTPDataError = class(ESMTPResponseException)
  public
    function PyName: string; override;
  end;
  ESMTPConnectError = class(ESMTPResponseException)
  public
    function PyName: string; override;
  end;
  ESMTPHeloError = class(ESMTPResponseException)
  public
    function PyName: string; override;
  end;
  ESMTPAuthenticationError = class(ESMTPResponseException)
  public
    function PyName: string; override;
  end;
  ESMTPValueError = EPyValueError;

const
  SMTP_PORT = 25;
  SMTP_SSL_PORT = 465;
  LMTP_PORT = 2003;
  { _MAXLINE and _MAXCHALLENGE }
  SmtpMaxLine = 8192;
  SmtpMaxChallenge = 5;

type
  TSmtpReply = record
    Code: Integer;
    Msg: string;
  end;

  { an authobject: False for None. HasChallenge is False for the call
    without a challenge. }
  TAuthObject = function(const Challenge: TByteArray;
    HasChallenge: Boolean; out Resp: string): Boolean of object;

  TSmtpRefused = record
    Keys: TStringArray;
    Codes: array of Integer;
    Msgs: TStringArray;
  end;

  TSmtpDebugEvent = procedure(const Line: string) of object;

  { smtplib.SMTP }
  TSMTPClient = class
  private
    FHost: string;
    FTimeout: Double;
    FSource: TSockAddress;
    FSock: TPySocket;
    FFile: TBinaryIOBase;
    FOwnContext: TSSLContext;
    FDebug: Integer;
    FLocalHostname: string;
    FHeloResp, FEhloResp: string;
    FHasHelo, FHasEhlo, FDoesEsmtp: Boolean;
    FFeatureKeys, FFeatureVals: TStringArray;
    FCommandEncoding: string;
    FAuthCount: Integer;
    FUser, FPassword: string;
    FOnDebug: TSmtpDebugEvent;
    procedure InitFields;
    procedure FindLocalHostname(const Given: string);
    procedure PrintDebug(const Line: string);
    procedure SendRaw(const S: RawByteString);
    procedure ForgetSession;
    function WrapTls(Context: TSSLContext; Sock: TPySocket): TPySocket;
    function FeatureIndex(const Name: string): Integer;
    procedure SetFeature(const Name, Params: string; Append: Boolean);
    procedure ParseEhlo;
    function SendData(const Msg: RawByteString): TSmtpReply;
    { send_message; the policy of a text is not known to the caller }
    function SendParsed(Msg: Email.TMessage; IsText: Boolean;
      const FromAddr: string; const ToAddrs, MailOptions,
      RcptOptions: TStringArray): TSmtpRefused;
    function SendMailRaw(const FromAddr: string; const ToAddrs: TStringArray;
      const Msg: RawByteString; const MailOptions, RcptOptions:
      TStringArray): TSmtpRefused;
  protected
    { ehlo_msg and default_port }
    function EhloMsg: string; virtual;
    function DefaultPort: Integer; virtual;
    { _get_socket }
    function GetSocket(const Host: string; Port: Integer;
      const ATimeout: Double): TPySocket; virtual;
  public
    constructor Create(const AHost: string = ''; Port: Integer = 0;
      const ALocalHostname: string = '';
      const ATimeout: Double = TimeoutDefault);
    { with source_address }
    constructor Create(const AHost: string; Port: Integer;
      const ALocalHostname: string; const ATimeout: Double;
      const SourceAddress: TSockAddress);
    { FPC addition; see the header }
    constructor Create(Stream: TStream; const ALocalHostname: string = '');
    { closes the connection, without QUIT }
    destructor Destroy; override;
    { reads the greeting; for Create(Stream) only }
    function ConnectWelcome: TSmtpReply;
    function Connect(const AHost: string = 'localhost'; Port: Integer = 0):
      TSmtpReply; virtual;
    function ConnectFrom(const AHost: string; Port: Integer;
      const SourceAddress: TSockAddress): TSmtpReply;
    procedure SetDebuglevel(Level: Integer);
    { send() of a str, in the command encoding, and of bytes }
    procedure Send(const S: string); overload;
    procedure Send(const S: TByteArray); overload;
    procedure PutCmd(const Cmd: string; const Args: string = '');
    function GetReply: TSmtpReply;
    function Docmd(const Cmd: string; const Args: string = ''): TSmtpReply;
    function Helo(const Name: string = ''): TSmtpReply;
    function Ehlo(const Name: string = ''): TSmtpReply;
    function HasExtn(const Opt: string): Boolean;
    { esmtp_features[opt] }
    function FeatureValue(const Opt: string; out Val: string): Boolean;
    { repr(sorted(esmtp_features.items())) }
    function FeaturesRepr: string;
    procedure EhloOrHeloIfNeeded;
    function Help(const Args: string = ''): string;
    function Rset: TSmtpReply;
    { _rset }
    procedure RsetQuiet;
    function Noop: TSmtpReply;
    function Mail(const Sender: string; const Options: TStringArray = nil):
      TSmtpReply;
    function Rcpt(const Recip: string; const Options: TStringArray = nil):
      TSmtpReply;
    function Data(const Msg: TByteArray): TSmtpReply; overload;
    function Data(const Msg: string): TSmtpReply; overload;
    function Verify(const Address: string): TSmtpReply;
    function Vrfy(const Address: string): TSmtpReply;
    function Expn(const Address: string): TSmtpReply;
    function Auth(const Mechanism: string; AuthObj: TAuthObject;
      InitialResponseOk: Boolean = True): TSmtpReply;
    { the authobjects of login(); they use User and Password }
    function AuthCramMd5(const Challenge: TByteArray; HasChallenge: Boolean;
      out Resp: string): Boolean;
    function AuthPlain(const Challenge: TByteArray; HasChallenge: Boolean;
      out Resp: string): Boolean;
    function AuthLogin(const Challenge: TByteArray; HasChallenge: Boolean;
      out Resp: string): Boolean;
    function Login(const AUser, APassword: string;
      InitialResponseOk: Boolean = True): TSmtpReply;
    { starttls(context); nil for the default, which verifies nothing. A
      given context stays the caller's and must outlive the client. }
    function StartTls(Context: TSSLContext = nil): TSmtpReply;
    function SendMail(const FromAddr: string; const ToAddrs: TStringArray;
      const Msg: string; const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    function SendMail(const FromAddr: string; const ToAddrs: TStringArray;
      const Msg: TByteArray; const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    function SendMail(const FromAddr, ToAddr, Msg: string;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    { Msg stays as it is, with its blind copies }
    function SendMessage(Msg: Email.TMessage; const FromAddr: string = '';
      const ToAddrs: TStringArray = nil;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    function SendMessage(Msg: TMailboxMessage; const FromAddr: string = '';
      const ToAddrs: TStringArray = nil;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    { message_from_bytes(RawMsg) }
    function SendMessage(const RawMsg: string; const FromAddr: string = '';
      const ToAddrs: TStringArray = nil;
      const MailOptions: TStringArray = nil;
      const RcptOptions: TStringArray = nil): TSmtpRefused; overload;
    function Quit: TSmtpReply;
    procedure Close;
    { __exit__ }
    procedure CloseWithQuit;
    property LocalHostname: string read FLocalHostname write FLocalHostname;
    property HeloResp: string read FHeloResp;
    property EhloResp: string read FEhloResp;
    property DoesEsmtp: Boolean read FDoesEsmtp;
    property DebugLevel: Integer read FDebug;
    property CommandEncoding: string read FCommandEncoding
      write FCommandEncoding;
    property User: string read FUser write FUser;
    property Password: string read FPassword write FPassword;
    property Timeout: Double read FTimeout write FTimeout;
    { nil while there is no connection }
    property Sock: TPySocket read FSock;
    property OnDebug: TSmtpDebugEvent read FOnDebug write FOnDebug;
  end;

  { smtplib.SMTP_SSL. The certificate is checked against the host given to
    Create, so a client without one cannot connect later, as in Python. }
  TSMTPSSLClient = class(TSMTPClient)
  private
    FContext: TSSLContext;
  protected
    function DefaultPort: Integer; override;
    function GetSocket(const Host: string; Port: Integer;
      const ATimeout: Double): TPySocket; override;
  public
    { AContext as for StartTls }
    constructor Create(const AHost: string = ''; Port: Integer = 0;
      const ALocalHostname: string = '';
      const ATimeout: Double = TimeoutDefault; AContext: TSSLContext = nil);
    constructor Create(const AHost: string; Port: Integer;
      const ALocalHostname: string; const ATimeout: Double;
      const SourceAddress: TSockAddress; AContext: TSSLContext = nil);
    property Context: TSSLContext read FContext;
  end;

  { smtplib.LMTP. A host that begins with '/' is a Unix socket. }
  TLMTPClient = class(TSMTPClient)
  protected
    function EhloMsg: string; override;
  public
    constructor Create(const AHost: string = ''; Port: Integer = LMTP_PORT;
      const ALocalHostname: string = '';
      const ATimeout: Double = TimeoutDefault);
    function Connect(const AHost: string = 'localhost'; Port: Integer = 0):
      TSmtpReply; override;
  end;

{ quoteaddr, _addr_only, quotedata, _quote_periods and _fix_eols }
function SmtpQuoteAddr(const AddrString: string): string;
function SmtpAddrOnly(const AddrString: string): string;
function SmtpQuotedata(const Data: string): string;
function SmtpQuotePeriods(const Data: string): string;
function SmtpFixEols(const Data: string): string;

implementation

uses
  Codecs, HashLib, StringX, EmailAddr, Base64X, Binascii;

{ ---- helpers ---- }

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  { copy the bytes of a string }
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function TextOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetString(Result, PAnsiChar(B), Length(B));
end;

function Encoded(const S, Encoding: string): RawByteString;
begin
  { text in an encoding, as bytes in a string }
  Result := TextOf(CodecEncodeText(S, Encoding));
end;

{ str.strip() }
function Stripped(const S: string): string;
var
  Words: TStringArray;
  First, Last, I: Integer;
begin
  { the words tell what Python counts as white space }
  Words := PythonSplit(S, True);
  if Words = nil then
    Exit('');
  First := Pos(Words[0], S);
  Last := Length(S);
  { the last word begins where nothing follows it but white space }
  I := High(Words);
  while Copy(S, Last - Length(Words[I]) + 1, Length(Words[I])) <> Words[I] do
    Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

function SmtpFixEols(const Data: string): string;
var
  I, N: Integer;

  { add one character }
  procedure Put(C: Char);
  begin
    Inc(N);
    Result[N] := C;
  end;

begin
  Result := '';
  { at worst every character becomes two }
  SetLength(Result, Length(Data) * 2);
  N := 0;
  for I := 1 to Length(Data) do
    case Data[I] of
      #13:
        begin
          Put(#13);
          Put(#10);
        end;
      { the second half of CR LF was written already }
      #10:
        if (I = 1) or (Data[I - 1] <> #13) then
        begin
          Put(#13);
          Put(#10);
        end;
    else
      Put(Data[I]);
    end;
  { the length that was really used }
  SetLength(Result, N);
end;

function SmtpQuotePeriods(const Data: string): string;
var
  I, N: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data) * 2);
  N := 0;
  for I := 1 to Length(Data) do
  begin
    { a point alone on a line ends the message, so double it at the start }
    if (Data[I] = '.') and ((I = 1) or (Data[I - 1] = #10)) then
    begin
      Inc(N);
      Result[N] := '.';
    end;
    Inc(N);
    Result[N] := Data[I];
  end;
  SetLength(Result, N);
end;

function SmtpQuotedata(const Data: string): string;
begin
  { as the server wants the text }
  Result := SmtpQuotePeriods(SmtpFixEols(Data));
end;

function SmtpQuoteAddr(const AddrString: string): string;
var
  Pair: TEmailPair;
begin
  Pair := ParseAddr(AddrString);
  if (Pair.RealName = '') and (Pair.Address = '') then
  begin
    { it cannot be parsed, so use it as it is and hope for the best }
    if Copy(Stripped(AddrString), 1, 1) = '<' then
      Result := AddrString
    else
      Result := '<' + AddrString + '>';
  end
  else
    Result := '<' + Pair.Address + '>';
end;

function SmtpAddrOnly(const AddrString: string): string;
var
  Pair: TEmailPair;
begin
  Pair := ParseAddr(AddrString);
  { it cannot be parsed, so send it as it is }
  if (Pair.RealName = '') and (Pair.Address = '') then
    Result := AddrString
  else
    Result := Pair.Address;
end;

function ReplyRepr(const R: TSmtpReply): string;
begin
  Result := Format('(%d, %s)', [R.Code, PythonReprBytes(R.Msg)]);
end;

function IsSuccess(const R: TSmtpReply): Boolean;
begin
  { all numbers from 200 to 299 }
  Result := (R.Code >= 200) and (R.Code <= 299);
end;

function RecipientsRepr(const Keys, Msgs: TStringArray;
  const Codes: array of Integer): string;
var
  I: Integer;
begin
  { as Python shows a dictionary }
  Result := '{';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Format('%s: (%d, %s)', [PythonReprStr(Keys[I]),
      Codes[I], PythonReprBytes(Msgs[I])]);
  end;
  Result := Result + '}';
end;

{ ---- exceptions ---- }

function ESMTPException.PyName: string;
{ the names of the Python classes, for messages }
begin
  Result := 'SMTPException';
end;

function ESMTPNotSupportedError.PyName: string;
begin
  Result := 'SMTPNotSupportedError';
end;

function ESMTPServerDisconnected.PyName: string;
begin
  Result := 'SMTPServerDisconnected';
end;

constructor ESMTPResponseException.Create(Code: Integer; const Msg: string);
begin
  { the message looks like the arguments in Python }
  inherited Create(Format('(%d, %s)', [Code, PythonReprBytes(Msg)]));
  SmtpCode := Code;
  SmtpError := Msg;
end;

function ESMTPResponseException.PyName: string;
begin
  Result := 'SMTPResponseException';
end;

constructor ESMTPSenderRefused.Create(Code: Integer;
  const Msg, ASender: string);
begin
  inherited Create(Code, Msg);
  Sender := ASender;
  { with the sender as well }
  Message := Format('(%d, %s, %s)', [Code, PythonReprBytes(Msg),
    PythonReprStr(ASender)]);
end;

function ESMTPSenderRefused.PyName: string;
begin
  Result := 'SMTPSenderRefused';
end;

constructor ESMTPRecipientsRefused.Create(const Keys, Msgs: TStringArray;
  const Codes: array of Integer);
var
  I: Integer;
begin
  { one entry for each recipient that was refused }
  inherited Create(RecipientsRepr(Keys, Msgs, Codes));
  RecipKeys := Copy(Keys);
  RecipMsgs := Copy(Msgs);
  SetLength(RecipCodes, Length(Codes));
  for I := 0 to High(Codes) do
    RecipCodes[I] := Codes[I];
end;

function ESMTPRecipientsRefused.PyName: string;
begin
  Result := 'SMTPRecipientsRefused';
end;

function ESMTPDataError.PyName: string;
begin
  Result := 'SMTPDataError';
end;

function ESMTPConnectError.PyName: string;
begin
  Result := 'SMTPConnectError';
end;

function ESMTPHeloError.PyName: string;
begin
  Result := 'SMTPHeloError';
end;

function ESMTPAuthenticationError.PyName: string;
begin
  Result := 'SMTPAuthenticationError';
end;

{ ---- the connection ---- }

procedure TSMTPClient.InitFields;
begin
  { the values that Python has by default }
  FTimeout := TimeoutDefault;
  FSource := NoAddr;
  FCommandEncoding := 'ascii';
end;

constructor TSMTPClient.Create(const AHost: string; Port: Integer;
  const ALocalHostname: string; const ATimeout: Double);
begin
  Create(AHost, Port, ALocalHostname, ATimeout, NoAddr);
end;

constructor TSMTPClient.Create(const AHost: string; Port: Integer;
  const ALocalHostname: string; const ATimeout: Double;
  const SourceAddress: TSockAddress);
var
  R: TSmtpReply;
begin
  inherited Create;
  InitFields;
  FHost := AHost;
  FTimeout := ATimeout;
  FSource := SourceAddress;
  if AHost <> '' then
  begin
    { a host means: connect at once }
    R := Connect(AHost, Port);
    { 220 is the greeting of a server that is ready }
    if R.Code <> 220 then
    begin
      Close;
      raise ESMTPConnectError.Create(R.Code, R.Msg);
    end;
  end;
  { needed for the first command }
  FindLocalHostname(ALocalHostname);
end;

constructor TSMTPClient.Create(Stream: TStream;
  const ALocalHostname: string);
begin
  inherited Create;
  InitFields;
  { talk over a stream that is there already }
  FSock := TStreamSocket.Create(Stream);
  FindLocalHostname(ALocalHostname);
end;

destructor TSMTPClient.Destroy;
begin
  try
    Close;
  except
    on E: EPyOSError do
      { a destructor does not raise };
  end;
  FOwnContext.Free;
  inherited Destroy;
end;

{ RFC 2821 says to use the FQDN in EHLO, or else a domain literal }
procedure TSMTPClient.FindLocalHostname(const Given: string);
var
  Name: string;
begin
  { the caller knows it better }
  if Given <> '' then
  begin
    FLocalHostname := Given;
    Exit;
  end;
  Name := GetFqdn;
  { no full name: use the address in brackets }
  if Pos('.', Name) = 0 then
  begin
    Name := '127.0.0.1';
    try
      { the address may not be known either }
      Name := GetHostByName(GetHostName);
    except
      on E: EPyGaiError do
        { keep that };
    end;
    Name := '[' + Name + ']';
  end;
  FLocalHostname := Name;
end;

function TSMTPClient.EhloMsg: string;
begin
  Result := 'ehlo';
end;

function TSMTPClient.DefaultPort: Integer;
begin
  Result := SMTP_PORT;
end;

function TSMTPClient.GetSocket(const Host: string; Port: Integer;
  const ATimeout: Double): TPySocket;
var
  Source: string;
begin
  if ATimeout = 0 then
    raise EPyValueError.Create(
      { the client always waits for answers }
      'Non-blocking socket (timeout=0) is not supported');
  if FDebug > 0 then
  begin
    { only for the message }
    Source := 'None';
    if FSource.Family <> NoAddr.Family then
      Source := AddrRepr(FSource);
    PrintDebug(Format('connect: to (%s, %d) %s', [PythonReprStr(Host), Port,
      Source]));
  end;
  if FSource.Family <> NoAddr.Family then
    Result := CreateConnectionFrom(Host, Port, FSource, ATimeout)
  else
    Result := CreateConnection(Host, Port, ATimeout);
end;

function TSMTPClient.Connect(const AHost: string; Port: Integer): TSmtpReply;
var
  Host: string;
  P: Integer;
  Number: Int64;
begin
  Host := AHost;
  P := Pos(':', Host);
  if (Port = 0) and (P > 0) and (Pos(':', Host, P + 1) = 0) then
  begin
    if not PythonInt(Copy(Host, P + 1, MaxInt), Number) then
      raise EPyOSError.Create('nonnumeric port');
    { the part behind the only colon is the port }
    Host := Copy(Host, 1, P - 1);
    if (Number < Low(Integer)) or (Number > High(Integer)) then
      raise EPyOverflowError.Create('Python int too large to convert to C int');
    Port := Number;
  end;
  if Port = 0 then
    Port := DefaultPort;
  PyAudit.AuditEvent('smtplib.connect', [Self, Host, Port]);
  { Python drops the old socket without closing it, which closes it }
  Close;
  FSock := GetSocket(Host, Port, FTimeout);
  { the server speaks first }
  Result := GetReply;
  if FDebug > 0 then
    PrintDebug('connect: ' + PythonReprBytes(Result.Msg));
end;

function TSMTPClient.ConnectFrom(const AHost: string; Port: Integer;
  const SourceAddress: TSockAddress): TSmtpReply;
begin
  FSource := SourceAddress;
  Result := Connect(AHost, Port);
end;

function TSMTPClient.ConnectWelcome: TSmtpReply;
{ for a client that got its stream from the caller }
begin
  Result := GetReply;
  if FDebug > 0 then
    PrintDebug('connect: ' + PythonReprBytes(Result.Msg));
  if Result.Code <> 220 then
  begin
    Close;
    raise ESMTPConnectError.Create(Result.Code, Result.Msg);
  end;
end;

procedure TSMTPClient.Close;
var
  F: TBinaryIOBase;
  S: TPySocket;
begin
  { clear the fields first, so that a second call does nothing }
  F := FFile;
  FFile := nil;
  S := FSock;
  FSock := nil;
  try
    if F <> nil then
      F.Close;
  finally
    F.Free;
    if S <> nil then
      S.Close;
    S.Free;
  end;
end;

procedure TSMTPClient.CloseWithQuit;
var
  R: TSmtpReply;
begin
  { be polite and say goodbye }
  try
    try
      R := Docmd('QUIT');
      if R.Code <> 221 then
        raise ESMTPResponseException.Create(R.Code, R.Msg);
    except
      on E: ESMTPServerDisconnected do
        { that is what was wanted };
    end;
  finally
    Close;
  end;
end;

{ ---- lines ---- }

procedure TSMTPClient.SetDebuglevel(Level: Integer);
begin
  FDebug := Level;
end;

procedure TSMTPClient.PrintDebug(const Line: string);
var
  S: string;
begin
  S := Line;
  if FDebug > 1 then
    { with the time in front }
    S := SysUtils.FormatDateTime('hh":"nn":"ss"."zzz', SysUtils.Time) + '000 ' + S;
  if Assigned(FOnDebug) then
    FOnDebug(S)
  else
  begin
    { to the error output, as in Python }
    WriteLn(StdErr, S);
    Flush(StdErr);
  end;
end;

procedure TSMTPClient.SendRaw(const S: RawByteString);
begin
  PyAudit.AuditEvent('smtplib.send', [Self, S]);
  try
    FSock.SendAllStr(S);
  except
    on E: EPyOSError do
    begin
      { the connection is of no use any more }
      Close;
      raise ESMTPServerDisconnected.Create('Server not connected');
    end;
  end;
end;

procedure TSMTPClient.Send(const S: string);
begin
  if FDebug > 0 then
    PrintDebug('send: ' + PythonReprStr(S));
  if FSock = nil then
    raise ESMTPServerDisconnected.Create('please run connect() first');
  { commands are ASCII unless the server allows more }
  SendRaw(Encoded(S, FCommandEncoding));
end;

procedure TSMTPClient.Send(const S: TByteArray);
var
  Raw: RawByteString;
begin
  Raw := TextOf(S);
  if FDebug > 0 then
    PrintDebug('send: ' + PythonReprBytes(Raw));
  if FSock = nil then
    raise ESMTPServerDisconnected.Create('please run connect() first');
  { bytes go out as they are }
  SendRaw(Raw);
end;

procedure TSMTPClient.PutCmd(const Cmd: string; const Args: string);
var
  S: string;
begin
  S := Cmd;
  if Args <> '' then
    S := S + ' ' + Args;
  { a line break would start another command }
  if (Pos(#13, S) > 0) or (Pos(#10, S) > 0) then
    raise EPyValueError.Create('command and arguments contain prohibited ' +
      'newline characters: ' + StringReplace(StringReplace(S, #10, '\n',
      [rfReplaceAll]), #13, '\r', [rfReplaceAll]));
  Send(S + #13#10);
end;

function TSMTPClient.GetReply: TSmtpReply;
var
  Line, Part: string;
  Code: Int64;
  First: Boolean;
  Refusal: ESMTPResponseException;
begin
  { the file is made once, as it reads ahead }
  if FFile = nil then
  begin
    if FSock = nil then
      raise EPyAttributeError.Create(
        '''NoneType'' object has no attribute ''makefile''');
    FFile := FSock.MakeBinary('rb');
  end;
  Result.Msg := '';
  First := True;
  repeat
    try
      { one byte more than allowed, to notice a line that is too long }
      Line := TextOf(FFile.ReadLine(SmtpMaxLine + 1));
    except
      on E: EPyOSError do
      begin
        Close;
        raise ESMTPServerDisconnected.Create(
          'Connection unexpectedly closed: ' + E.Message);
      end;
    end;
    { nothing more to read: the server has closed the connection }
    if Line = '' then
    begin
      Close;
      raise ESMTPServerDisconnected.Create('Connection unexpectedly closed');
    end;
    if FDebug > 0 then
      PrintDebug('reply: ' + PythonReprBytes(Line));
    if Length(Line) > SmtpMaxLine then
    begin
      Close;
      Refusal := ESMTPResponseException.Create(500, 'Line too long.');
      { this text is a str in Python, not bytes }
      Refusal.Message := '(500, ''Line too long.'')';
      raise Refusal;
    end;
    { behind the code and the "-" or the blank }
    Part := Copy(Line, 5, MaxInt);
    while (Part <> '') and (Part[1] in [' ', #9, #13, #10]) do
      Delete(Part, 1, 1);
    while (Part <> '') and (Part[Length(Part)] in [' ', #9, #13, #10]) do
      SetLength(Part, Length(Part) - 1);
    if not First then
      Result.Msg := Result.Msg + #10;
    Result.Msg := Result.Msg + Part;
    First := False;
    { no continuation line is read when the code is broken }
    if not PythonInt(Copy(Line, 1, 3), Code) then
    begin
      Code := -1;
      Break;
    end;
  { a "-" behind the code says that more lines follow }
  until Copy(Line, 4, 1) <> '-';
  Result.Code := Code;
  if FDebug > 0 then
    PrintDebug('reply: retcode (' + IntToStr(Code) + '); Msg: ' +
      PythonReprBytes(Result.Msg));
end;

function TSMTPClient.Docmd(const Cmd: string; const Args: string):
  TSmtpReply;
begin
  PutCmd(Cmd, Args);
  Result := GetReply;
end;

{ ---- the commands ---- }

function TSMTPClient.Helo(const Name: string): TSmtpReply;
begin
  { without a name use the one of this computer }
  if Name <> '' then
    PutCmd('helo', Name)
  else
    PutCmd('helo', FLocalHostname);
  Result := GetReply;
  FHeloResp := Result.Msg;
  FHasHelo := True;
end;

function TSMTPClient.Ehlo(const Name: string): TSmtpReply;
begin
  { forget what the server could do before }
  FFeatureKeys := nil;
  FFeatureVals := nil;
  if Name <> '' then
    PutCmd(EhloMsg, Name)
  else
    PutCmd(EhloMsg, FLocalHostname);
  Result := GetReply;
  { according to RFC 1869 some badly written servers disconnect on EHLO }
  if (Result.Code = -1) and (Result.Msg = '') then
  begin
    Close;
    raise ESMTPServerDisconnected.Create('Server not connected');
  end;
  FEhloResp := Result.Msg;
  FHasEhlo := True;
  { a server that does not know EHLO gets a HELO later }
  if Result.Code <> 250 then
    Exit;
  FDoesEsmtp := True;
  ParseEhlo;
end;

procedure TSMTPClient.ParseEhlo;
var
  Text, Each, Name: string;
  P, Finish: Integer;
begin
  { the bytes as characters, whatever they are }
  Text := CodecDecodeBytes(BytesOf(FEhloResp), 'latin-1');
  { the first line is the greeting }
  P := Pos(#10, Text);
  while P > 0 do
  { from line to line }
  begin
    Finish := Pos(#10, Text, P + 1);
    if Finish = 0 then
      Each := Copy(Text, P + 1, MaxInt)
    else
      Each := Copy(Text, P + 1, Finish - P - 1);
    P := Finish;
    { the old style of advertising, 'auth=...', confuses the parser below,
      and there are servers that only have the supported methods there }
    if LowerCase(Copy(Each, 1, 5)) = 'auth=' then
    begin
      SetFeature('auth', ' ' + Copy(Each, 6, MaxInt), True);
      Continue;
    end;
    { the name: letters, digits and "-", but no "-" at the start }
    Name := '';
    while (Length(Name) < Length(Each)) and
      ((Each[Length(Name) + 1] in ['A'..'Z', 'a'..'z', '0'..'9']) or
      ((Each[Length(Name) + 1] = '-') and (Name <> ''))) do
      Name := Copy(Each, 1, Length(Name) + 1);
    if Name = '' then
      Continue;
    { the rest of the line belongs to the feature }
    Each := Stripped(Copy(Each, Length(Name) + 1, MaxInt));
    Name := LowerCase(Name);
    { there may be several lines with methods }
    if Name = 'auth' then
      SetFeature(Name, ' ' + Each, True)
    else
      SetFeature(Name, Each, False);
  end;
end;

function TSMTPClient.FeatureIndex(const Name: string): Integer;
begin
  { the place of the feature, or -1 }
  Result := High(FFeatureKeys);
  while (Result >= 0) and (FFeatureKeys[Result] <> Name) do
    Dec(Result);
end;

procedure TSMTPClient.SetFeature(const Name, Params: string;
  Append: Boolean);
var
  I: Integer;
begin
  { a new one, or change the one that is there }
  I := FeatureIndex(Name);
  if I < 0 then
  begin
    I := Length(FFeatureKeys);
    SetLength(FFeatureKeys, I + 1);
    SetLength(FFeatureVals, I + 1);
    FFeatureKeys[I] := Name;
  end;
  if Append then
    FFeatureVals[I] := FFeatureVals[I] + Params
  else
    FFeatureVals[I] := Params;
end;

function TSMTPClient.HasExtn(const Opt: string): Boolean;
begin
  { the names are kept in lower case }
  Result := FeatureIndex(LowerCase(Opt)) >= 0;
end;

function TSMTPClient.FeatureValue(const Opt: string; out Val: string):
  Boolean;
var
  I: Integer;
begin
  I := FeatureIndex(LowerCase(Opt));
  Result := I >= 0;
  Val := '';
  if Result then
    Val := FFeatureVals[I];
end;

function TSMTPClient.FeaturesRepr: string;
var
  Order: array of Integer;
  I, J, K: Integer;
begin
  Order := nil;
  { sort the names; only the order of the places changes }
  SetLength(Order, Length(FFeatureKeys));
  for I := 0 to High(Order) do
  begin
    J := I;
    while (J > 0) and (FFeatureKeys[Order[J - 1]] > FFeatureKeys[I]) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
  end;
  Result := '[';
  for I := 0 to High(Order) do
  begin
    K := Order[I];
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(FFeatureKeys[K]) + ', ' +
      PythonReprStr(FFeatureVals[K]) + ')';
  end;
  Result := Result + ']';
end;

function TSMTPClient.Help(const Args: string): string;
begin
  PutCmd('help', Args);
  Result := GetReply.Msg;
end;

function TSMTPClient.Rset: TSmtpReply;
begin
  { the next message begins with plain ASCII }
  FCommandEncoding := 'ascii';
  Result := Docmd('rset');
end;

{ a server that has gone is an error of the next command, not of this }
procedure TSMTPClient.RsetQuiet;
begin
  try
    Rset;
  except
    on E: ESMTPServerDisconnected do
      { see above };
  end;
end;

function TSMTPClient.Noop: TSmtpReply;
begin
  Result := Docmd('noop');
end;

function JoinOptions(const Options: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Options) do
    { each with a blank in front }
    Result := Result + ' ' + Options[I];
end;

function TSMTPClient.Mail(const Sender: string; const Options: TStringArray):
  TSmtpReply;
var
  List: string;
  I: Integer;
  WantsUtf8: Boolean;
begin
  List := '';
  { old servers do not know options }
  if (Options <> nil) and FDoesEsmtp then
  begin
    WantsUtf8 := False;
    for I := 0 to High(Options) do
      { addresses with letters outside of ASCII }
      WantsUtf8 := WantsUtf8 or (LowerCase(Options[I]) = 'smtputf8');
    if WantsUtf8 then
    begin
      if not HasExtn('smtputf8') then
        raise ESMTPNotSupportedError.Create(
          'SMTPUTF8 not supported by server');
      FCommandEncoding := 'utf-8';
    end;
    List := JoinOptions(Options);
  end;
  PutCmd('mail', 'FROM:' + SmtpQuoteAddr(Sender) + List);
  Result := GetReply;
end;

function TSMTPClient.Rcpt(const Recip: string; const Options: TStringArray):
  TSmtpReply;
var
  List: string;
begin
  List := '';
  if FDoesEsmtp then
    { options only when the server knows them }
    List := JoinOptions(Options);
  PutCmd('rcpt', 'TO:' + SmtpQuoteAddr(Recip) + List);
  Result := GetReply;
end;

function TSMTPClient.SendData(const Msg: RawByteString): TSmtpReply;
var
  Q: RawByteString;
begin
  Q := SmtpQuotePeriods(Msg);
  { the point needs a line of its own }
  if Copy(Q, Length(Q) - 1, 2) <> #13#10 then
    Q := Q + #13#10;
  Q := Q + '.'#13#10;
  Send(BytesOf(Q));
  Result := GetReply;
  if FDebug > 0 then
    PrintDebug('data: ' + ReplyRepr(Result));
end;

function TSMTPClient.Data(const Msg: TByteArray): TSmtpReply;
var
  R: TSmtpReply;
begin
  { ask first; 354 means "go on" }
  PutCmd('data');
  R := GetReply;
  if FDebug > 0 then
    PrintDebug('data: ' + ReplyRepr(R));
  if R.Code <> 354 then
    raise ESMTPDataError.Create(R.Code, R.Msg);
  Result := SendData(TextOf(Msg));
end;

function TSMTPClient.Data(const Msg: string): TSmtpReply;
var
  R: TSmtpReply;
begin
  PutCmd('data');
  R := GetReply;
  if FDebug > 0 then
    PrintDebug('data: ' + ReplyRepr(R));
  if R.Code <> 354 then
    raise ESMTPDataError.Create(R.Code, R.Msg);
  { a string gets the right line ends and must be ASCII }
  Result := SendData(Encoded(SmtpFixEols(Msg), 'ascii'));
end;

function TSMTPClient.Verify(const Address: string): TSmtpReply;
begin
  PutCmd('vrfy', SmtpAddrOnly(Address));
  Result := GetReply;
end;

function TSMTPClient.Vrfy(const Address: string): TSmtpReply;
begin
  Result := Verify(Address);
end;

function TSMTPClient.Expn(const Address: string): TSmtpReply;
begin
  PutCmd('expn', SmtpAddrOnly(Address));
  Result := GetReply;
end;

procedure TSMTPClient.EhloOrHeloIfNeeded;
var
  R: TSmtpReply;
begin
  { done already }
  if FHasHelo or FHasEhlo then
    Exit;
  { first the new greeting, then the old one }
  R := Ehlo;
  if IsSuccess(R) then
    Exit;
  R := Helo;
  if not IsSuccess(R) then
    raise ESMTPHeloError.Create(R.Code, R.Msg);
end;

{ ---- authentication ---- }

function TSMTPClient.Auth(const Mechanism: string; AuthObj: TAuthObject;
  InitialResponseOk: Boolean): TSmtpReply;
var
  Name, Response: string;
  Challenge: TByteArray;
begin
  { RFC 4954 allows an initial response. A method that has one gives
    something for no challenge. }
  Name := UpperCase(Mechanism);
  Response := '';
  { send the answer together with the command }
  if InitialResponseOk and AuthObj(nil, False, Response) then
  begin
    Response := B64Encode(CodecEncodeText(Response, 'ascii'));
    Result := Docmd('AUTH', Name + ' ' + Response);
    FAuthCount := 1;
  end
  else
  begin
    Result := Docmd('AUTH', Name);
    FAuthCount := 0;
  end;
  { 334 is a question of the server }
  while Result.Code = 334 do
  begin
    Inc(FAuthCount);
    { questions and answers are in base64 }
    Challenge := A2bBase64(Result.Msg);
    if not AuthObj(Challenge, True, Response) then
      raise EPyAttributeError.Create(
        '''NoneType'' object has no attribute ''encode''');
    Result := Docmd(B64Encode(CodecEncodeText(Response, 'ascii')));
    { a server that keeps sending challenges has something wrong }
    if FAuthCount > SmtpMaxChallenge then
      raise ESMTPException.Create('Server AUTH mechanism infinite loop. ' +
        'Last response: ' + ReplyRepr(Result));
  end;
  { 235 is success, 503 means that it was done already }
  if (Result.Code <> 235) and (Result.Code <> 503) then
    raise ESMTPAuthenticationError.Create(Result.Code, Result.Msg);
end;

function TSMTPClient.AuthCramMd5(const Challenge: TByteArray;
  HasChallenge: Boolean; out Resp: string): Boolean;
var
  H: THmac;
begin
  Resp := '';
  { there is no initial response in CRAM-MD5 }
  Result := HasChallenge;
  if not HasChallenge then
    Exit;
  H := THmac.Create(CodecEncodeText(FPassword, 'ascii'), haMd5);
  try
    { the password signs the question and is never sent itself }
    H.Update(Challenge);
    Resp := FUser + ' ' + H.HexDigest;
  finally
    H.Free;
  end;
end;

function TSMTPClient.AuthPlain(const Challenge: TByteArray;
  HasChallenge: Boolean; out Resp: string): Boolean;
begin
  { name and password in one answer }
  Resp := #0 + FUser + #0 + FPassword;
  Result := True;
end;

function TSMTPClient.AuthLogin(const Challenge: TByteArray;
  HasChallenge: Boolean; out Resp: string): Boolean;
begin
  { the first question is for the name, the second for the password }
  if not HasChallenge or (FAuthCount < 2) then
    Resp := FUser
  else
    Resp := FPassword;
  Result := True;
end;

function TSMTPClient.Login(const AUser, APassword: string;
  InitialResponseOk: Boolean): TSmtpReply;
const
  { in the order of preference }
  METHODS: array[0..2] of string = ('CRAM-MD5', 'PLAIN', 'LOGIN');
var
  Advertised: TStringArray;
  Value, Msg: string;
  I, J, Code: Integer;
  Offered, Tried: Boolean;
  Method: TAuthObject;
begin
  EhloOrHeloIfNeeded;
  if not FeatureValue('auth', Value) then
    raise ESMTPNotSupportedError.Create(
      'SMTP AUTH extension not supported by server.');
  { the methods that the server offers }
  Advertised := PythonSplit(Value, True);
  Tried := False;
  Code := 0;
  Msg := '';
  { some servers advertise methods they do not really support, so go on
    until all were tried }
  for I := 0 to High(METHODS) do
  begin
    Offered := False;
    for J := 0 to High(Advertised) do
      Offered := Offered or (Advertised[J] = METHODS[I]);
    if not Offered then
      Continue;
    Tried := True;
    { the methods below use these fields }
    FUser := AUser;
    FPassword := APassword;
    case I of
      0: Method := @AuthCramMd5;
      1: Method := @AuthPlain;
    else
      Method := @AuthLogin;
    end;
    try
      { the first one that works is enough }
      Exit(Auth(METHODS[I], Method, InitialResponseOk));
    except
      on E: ESMTPAuthenticationError do
      begin
        { keep the error for the end }
        Code := E.SmtpCode;
        Msg := E.SmtpError;
      end;
    end;
  end;
  if not Tried then
    raise ESMTPException.Create('No suitable authentication method found.');
  raise ESMTPAuthenticationError.Create(Code, Msg);
end;

{ ---- TLS ---- }

{ the name checked is the host given to the constructor }
function TSMTPClient.WrapTls(Context: TSSLContext; Sock: TPySocket):
  TPySocket;
begin
  if (FHost = '') or (FHost[1] = '.') then
    raise EPyValueError.Create('server_hostname cannot be an empty string ' +
      'or start with a leading dot.');
  { checks the name if the context wants it }
  Result := Context.WrapSocket(Sock, False, FHost);
end;

procedure TSMTPClient.ForgetSession;
begin
  { everything that the greeting has told }
  FHeloResp := '';
  FEhloResp := '';
  FHasHelo := False;
  FHasEhlo := False;
  FFeatureKeys := nil;
  FFeatureVals := nil;
  FDoesEsmtp := False;
end;

function TSMTPClient.StartTls(Context: TSSLContext): TSmtpReply;
var
  Wrapped: TPySocket;
begin
  EhloOrHeloIfNeeded;
  if not HasExtn('starttls') then
    raise ESMTPNotSupportedError.Create(
      'STARTTLS extension not supported by server.');
  Result := Docmd('STARTTLS');
  { RFC 3207: 501 Syntax error (no parameters allowed), or 454 TLS not
    available due to temporary reason }
  if Result.Code <> 220 then
    raise ESMTPResponseException.Create(Result.Code, Result.Msg);
  { without a context the certificate is not checked, as in Python }
  if Context = nil then
  begin
    if FOwnContext = nil then
      FOwnContext := CreateUnverifiedContext;
    Context := FOwnContext;
  end;
  { the new socket takes over the connection }
  Wrapped := WrapTls(Context, FSock);
  FreeAndNil(FFile);
  FSock.Free;
  FSock := Wrapped;
  { RFC 3207: the client MUST discard any knowledge obtained from the
    server which was not obtained from the TLS negotiation itself }
  ForgetSession;
end;

{ ---- whole messages ---- }

procedure AddRefused(var R: TSmtpRefused; const Key: string;
  const Reply: TSmtpReply);
var
  I: Integer;
begin
  I := 0;
  { a recipient may be in the list twice; the last answer counts }
  while (I < Length(R.Keys)) and (R.Keys[I] <> Key) do
    Inc(I);
  if I = Length(R.Keys) then
  begin
    SetLength(R.Keys, I + 1);
    SetLength(R.Codes, I + 1);
    SetLength(R.Msgs, I + 1);
    R.Keys[I] := Key;
  end;
  R.Codes[I] := Reply.Code;
  R.Msgs[I] := Reply.Msg;
end;

{ sendmail() after ehlo_or_helo_if_needed() }
function TSMTPClient.SendMailRaw(const FromAddr: string;
  const ToAddrs: TStringArray; const Msg: RawByteString;
  const MailOptions, RcptOptions: TStringArray): TSmtpRefused;
var
  Options: TStringArray;
  R: TSmtpReply;
  I: Integer;
begin
  Result.Keys := nil;
  Result.Codes := nil;
  Result.Msgs := nil;
  Options := nil;
  if FDoesEsmtp then
  begin
    { so that the server can refuse a large message at once }
    if HasExtn('size') then
    begin
      SetLength(Options, 1);
      Options[0] := 'size=' + IntToStr(Length(Msg));
    end;
    Options := Concat(Options, MailOptions);
  end;
  R := Mail(FromAddr, Options);
  { the sender was refused }
  if R.Code <> 250 then
  begin
    { 421: the server is going to close the connection }
    if R.Code = 421 then
      Close
    else
      RsetQuiet;
    raise ESMTPSenderRefused.Create(R.Code, R.Msg, FromAddr);
  end;
  for I := 0 to High(ToAddrs) do
  begin
    R := Rcpt(ToAddrs[I], RcptOptions);
    { 251: the server passes the message on }
    if (R.Code <> 250) and (R.Code <> 251) then
      AddRefused(Result, ToAddrs[I], R);
    if R.Code = 421 then
    begin
      Close;
      raise ESMTPRecipientsRefused.Create(Result.Keys, Result.Msgs,
        Result.Codes);
    end;
  end;
  if Length(Result.Keys) = Length(ToAddrs) then
  begin
    { the server refused all the recipients }
    RsetQuiet;
    raise ESMTPRecipientsRefused.Create(Result.Keys, Result.Msgs,
      Result.Codes);
  end;
  { the message itself }
  R := Data(BytesOf(Msg));
  if R.Code <> 250 then
  begin
    if R.Code = 421 then
      Close
    else
      RsetQuiet;
    raise ESMTPDataError.Create(R.Code, R.Msg);
  end;
end;

function TSMTPClient.SendMail(const FromAddr: string;
  const ToAddrs: TStringArray; const Msg: string;
  const MailOptions, RcptOptions: TStringArray): TSmtpRefused;
begin
  { a greeting is needed to know what the server can do }
  EhloOrHeloIfNeeded;
  Result := SendMailRaw(FromAddr, ToAddrs, Encoded(SmtpFixEols(Msg),
    'ascii'), MailOptions, RcptOptions);
end;

function TSMTPClient.SendMail(const FromAddr: string;
  const ToAddrs: TStringArray; const Msg: TByteArray;
  const MailOptions, RcptOptions: TStringArray): TSmtpRefused;
begin
  EhloOrHeloIfNeeded;
  Result := SendMailRaw(FromAddr, ToAddrs, TextOf(Msg), MailOptions,
    RcptOptions);
end;

function TSMTPClient.SendMail(const FromAddr, ToAddr, Msg: string;
  const MailOptions, RcptOptions: TStringArray): TSmtpRefused;
var
  One: TStringArray;
begin
  One := nil;
  SetLength(One, 1);
  { a list with one recipient }
  One[0] := ToAddr;
  Result := SendMail(FromAddr, One, Msg, MailOptions, RcptOptions);
end;

function IsAscii(const S: string): Boolean;
var
  C: Char;
begin
  { bytes from 128 on are not ASCII }
  for C in S do
    if C >= #128 then
      Exit(False);
  Result := True;
end;

{ the bytes of a str that surrogateescape made }
function EscapedBytes(const S: string): string;
var
  B: TByteArray;
begin
  B := Codecs.CodecEncodeText(S, 'utf-8', 'surrogateescape');
  Result := '';
  SetString(Result, PAnsiChar(B), Length(B));
end;

function TSMTPClient.SendParsed(Msg: Email.TMessage; IsText: Boolean;
  const FromAddr: string; const ToAddrs, MailOptions,
  RcptOptions: TStringArray): TSmtpRefused;
const
  TO_FIELDS: array[0..2] of string = ('To', 'Bcc', 'Cc');
var
  Prefix, From, Value: string;
  Recipients, Fields, Options: TStringArray;
  Resent: Email.TFieldValues;
  Pairs: EmailAddr.TEmailPairs;
  Dup: Email.TMessage;
  Policy: Email.TPolicy;
  Generator: Email.TBytesGenerator;
  Flat: TStringStream;
  I: Integer;
  International: Boolean;

  { msg[Name]; False for None }
  function Header(const Name: string; out Text: string): Boolean;
  var
    F: Email.TField;
    V: Email.TFieldValue;
  begin
    Text := '';
    if IsText then
    begin
      { compat32 would put a question mark for each byte that is not
        ASCII }
      for F in Msg.RawItems do
        if SameText(F.Name, Name) then
        begin
          Text := EscapedBytes(Email.FVText(F.Value));
          Exit(True);
        end;
      Exit(False);
    end;
    V := Msg.GetItem(Name);
    Result := not V.IsNone;
    if Result then
      Text := Email.FVText(V);
  end;

begin
  EhloOrHeloIfNeeded;
  { a message with Resent-Date is sent with the 'Resent-' fields. With
    several such blocks nobody can tell which is the latest, so there is
    no guessing. }
  Prefix := '';
  if Msg.GetAll('Resent-Date', Resent) then
  begin
    if Length(Resent) <> 1 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(
        'message has more than one ''Resent-'' header block');
    Prefix := 'Resent-';
  end;
  From := FromAddr;
  if From = '' then
  begin
    { RFC 2822:3.6.2 prefers the sender field. str(None) is what Python
      parses when there is no From either. }
    if not Header(Prefix + 'Sender', Value) and
      not Header(Prefix + 'From', Value) then
      Value := 'None';
    Pairs := EmailAddr.GetAddresses([Value]);
    if Pairs = nil then
      { DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('list index out of range');
    From := Pairs[0].Address;
  end;
  { without a list take the recipients from the message }
  Recipients := ToAddrs;
  if Recipients = nil then
  begin
    Fields := nil;
    for I := 0 to High(TO_FIELDS) do
      if Header(Prefix + TO_FIELDS[I], Value) then
      begin
        SetLength(Fields, Length(Fields) + 1);
        Fields[High(Fields)] := Value;
      end;
    Pairs := EmailAddr.GetAddresses(Fields);
    SetLength(Recipients, Length(Pairs));
    for I := 0 to High(Pairs) do
      Recipients[I] := Pairs[I].Address;
  end;
  { one address with other letters is enough }
  International := not IsAscii(From);
  for I := 0 to High(Recipients) do
    International := International or not IsAscii(Recipients[I]);
  Options := MailOptions;
  Policy := nil;
  Generator := nil;
  Flat := nil;
  { the blind copies must stay secret: they are deleted from a copy of the
    message }
  Dup := Msg.DeepCopy;
  try
    Dup.DelItem('Bcc');
    Dup.DelItem('Resent-Bcc');
    if International then
    begin
      if not HasExtn('smtputf8') then
        { DOWNPORT: raise -> error code }
        raise ESMTPNotSupportedError.Create('One or more source or ' +
          'delivery addresses require internationalized email support, ' +
          'but the server does not advertise the required SMTPUTF8 ' +
          'capability');
      if not IsText then
        Policy := Msg.Policy.Clone(['utf8', 'True']);
      Options := Copy(MailOptions);
      SetLength(Options, Length(Options) + 2);
      Options[High(Options) - 1] := 'SMTPUTF8';
      Options[High(Options)] := 'BODY=8BITMIME';
    end;
    Flat := TStringStream.Create('');
    Generator := Email.TBytesGenerator.Create(Flat, Email.mfNone, -1,
      Policy);
    Generator.Flatten(Dup, False, #13#10);
    Value := Flat.DataString;
  finally
    Generator.Free;
    Flat.Free;
    Dup.Free;
    Policy.Free;
  end;
  Result := SendMailRaw(From, Recipients, Value, Options, RcptOptions);
end;

function TSMTPClient.SendMessage(Msg: Email.TMessage;
  const FromAddr: string; const ToAddrs, MailOptions,
  RcptOptions: TStringArray): TSmtpRefused;
begin
  Result := SendParsed(Msg, False, FromAddr, ToAddrs, MailOptions,
    RcptOptions);
end;

function TSMTPClient.SendMessage(Msg: TMailboxMessage;
  const FromAddr: string; const ToAddrs, MailOptions,
  RcptOptions: TStringArray): TSmtpRefused;
begin
  Result := SendMessage(Msg.Flatten, FromAddr, ToAddrs, MailOptions,
    RcptOptions);
end;

function TSMTPClient.SendMessage(const RawMsg: string;
  const FromAddr: string; const ToAddrs, MailOptions,
  RcptOptions: TStringArray): TSmtpRefused;
var
  Msg: Email.TMessage;
begin
  { read the text as a message first }
  Msg := Email.MessageFromBytes(RawMsg);
  try
    Result := SendParsed(Msg, True, FromAddr, ToAddrs, MailOptions,
      RcptOptions);
  finally
    Msg.Free;
  end;
end;

function TSMTPClient.Quit: TSmtpReply;
begin
  Result := Docmd('quit');
  { a new EHLO is required after reconnecting }
  ForgetSession;
  Close;
end;

{ ---- SMTP_SSL ---- }

constructor TSMTPSSLClient.Create(const AHost: string; Port: Integer;
  const ALocalHostname: string; const ATimeout: Double;
  AContext: TSSLContext);
begin
  Create(AHost, Port, ALocalHostname, ATimeout, NoAddr, AContext);
end;

constructor TSMTPSSLClient.Create(const AHost: string; Port: Integer;
  const ALocalHostname: string; const ATimeout: Double;
  const SourceAddress: TSockAddress; AContext: TSSLContext);
begin
  { the first call of GetSocket needs the context already }
  if AContext = nil then
  begin
    FOwnContext := CreateUnverifiedContext;
    AContext := FOwnContext;
  end;
  FContext := AContext;
  inherited Create(AHost, Port, ALocalHostname, ATimeout, SourceAddress);
end;

function TSMTPSSLClient.DefaultPort: Integer;
begin
  Result := SMTP_SSL_PORT;
end;

function TSMTPSSLClient.GetSocket(const Host: string; Port: Integer;
  const ATimeout: Double): TPySocket;
var
  Plain: TPySocket;
begin
  if FDebug > 0 then
    PrintDebug(Format('connect: (%s, %d)', [PythonReprStr(Host), Port]));
  Plain := inherited GetSocket(Host, Port, ATimeout);
  try
    { TLS from the first byte on }
    Result := WrapTls(FContext, Plain);
  finally
    Plain.Free;
  end;
end;

{ ---- LMTP ---- }

constructor TLMTPClient.Create(const AHost: string; Port: Integer;
  const ALocalHostname: string; const ATimeout: Double);
begin
  inherited Create(AHost, Port, ALocalHostname, ATimeout);
end;

function TLMTPClient.EhloMsg: string;
begin
  Result := 'lhlo';
end;

function TLMTPClient.Connect(const AHost: string; Port: Integer):
  TSmtpReply;
begin
  if AHost = '' then
    raise EPyIndexError.Create('string index out of range');
  { a name that is no path: as for SMTP }
  if AHost[1] <> '/' then
    Exit(inherited Connect(AHost, Port));
  if FTimeout = 0 then
    raise EPyValueError.Create(
      'Non-blocking socket (timeout=0) is not supported');
  {$IFDEF WINDOWS}
  raise EPyAttributeError.Create(
    'module ''socket'' has no attribute ''AF_UNIX''');
  {$ELSE}
  { a path: a socket in the file system }
  Close;
  FSock := TPySocket.Create(AF_UNIX, SOCK_STREAM);
  try
    if FTimeout <> TimeoutDefault then
      FSock.SetTimeout(FTimeout);
    FSock.Connect(UnixAddr(AHost));
  except
    on E: EPyOSError do
    begin
      if FDebug > 0 then
        PrintDebug('connect fail: ' + AHost);
      Close;
      raise;
    end;
  end;
  Result := GetReply;
  if FDebug > 0 then
    PrintDebug('connect: ' + PythonReprBytes(Result.Msg));
  {$ENDIF}
end;

end.
