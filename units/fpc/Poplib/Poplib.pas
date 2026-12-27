unit Poplib;

{ Poplib - Free Pascal port of Python's poplib module.

  Translated from CPython 3.12 Lib/poplib.py: the POP3 client over a
  socket, POP3_SSL and STLS over the Ssl unit.

  Adaptations:
  - POP3(host, port, timeout) is TPOP3Client.Create(Host, Port, Timeout),
    POP3_SSL is TPOP3SSLClient. As in Python, the constructor connects and
    reads the greeting.
  - Create(Stream) talks over any TStream instead, which the client then
    owns. It reads nothing: call ConnectWelcome for the greeting. The host
    is empty, so STLS over a stream is not possible.
  - Responses and message lines are bytes, held in a string as they came.
    Commands are text and go out in EncodingName.
  - list() and uidl() are ListAll/UidlAll without a message number, and
    ListOne/UidlOne with one. Message numbers may be integers or strings.
  - The int() of STAT stops at 64 bits: a larger size is an OverflowError.
  - Without OpenSSL, Stls raises the error of a Python without ssl, and
    TPOP3SSLClient the error of the Ssl unit.
  - What set_debuglevel() prints goes to OnDebug, or to the standard
    output without one.
  - Text and bytes are the same in the audit events. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl;

type
  { poplib.error_proto }
  EPop3ErrorProto = class(EPyError)
  public
    function PyName: string; override;
  end;

const
  POP3_PORT = 110;
  POP3_SSL_PORT = 995;
  { _MAXLINE }
  Pop3MaxLine = 2048;

type
  { ['response', ['line', ...], octets] }
  TPop3LongResult = record
    Resp: string;
    Lines: TStringArray;
    Octets: Integer;
  end;

  { the dictionary of capa(), in its order }
  TPop3Caps = record
    Keys: TStringArray;
    Values: array of TStringArray;
  end;

  TPop3DebugEvent = procedure(const Line: string) of object;

  { poplib.POP3 }
  TPOP3Client = class
  private
    FHost: string;
    FPort: Integer;
    FSock: TPySocket;
    FFile: TBinaryIOBase;
    FOwnContext: TSSLContext;
    FWelcome: string;
    FDebugging: Integer;
    FEncoding: string;
    FTlsEstablished: Boolean;
    FOnDebug: TPop3DebugEvent;
    procedure Debug(const Line: string);
    procedure PutLine(const Line: RawByteString);
    procedure PutCmd(const Line: string);
    function GetLine(out Octets: Integer): string;
    function GetResp: string;
    function GetLongResp: TPop3LongResult;
    function ShortCmd(const Line: string): string;
    function LongCmd(const Line: string): TPop3LongResult;
  protected
    { _create_socket }
    function CreateSocket(const Timeout: Double): TPySocket; virtual;
  public
    constructor Create(const AHost: string; APort: Integer = POP3_PORT;
      const Timeout: Double = TimeoutDefault);
    { FPC addition; see the header }
    constructor Create(Stream: TStream; const Encoding: string = 'utf-8');
    { closes the connection, without QUIT }
    destructor Destroy; override;
    { reads the greeting; for Create(Stream) only }
    function ConnectWelcome: string;
    function GetWelcome: string;
    procedure SetDebuglevel(Level: Integer);
    function User(const AUser: string): string;
    function Pass_(const Pswd: string): string;
    { True, always: it raises instead of giving False }
    function Stat(out NumMessages: Integer; out SizeMessages: Int64):
      Boolean;
    function ListAll: TPop3LongResult;
    function ListOne(const Which: string): string; overload;
    function ListOne(Which: Integer): string; overload;
    function Retr(const Which: string): TPop3LongResult; overload;
    function Retr(Which: Integer): TPop3LongResult; overload;
    function Dele(const Which: string): string; overload;
    function Dele(Which: Integer): string; overload;
    function Noop: string;
    function Rset: string;
    function Quit: string;
    procedure Close;
    function Rpop(const AUser: string): string;
    function Apop(const AUser, Password: string): string;
    function Top(const Which: string; Howmuch: Integer): TPop3LongResult;
      overload;
    function Top(Which, Howmuch: Integer): TPop3LongResult; overload;
    function UidlAll: TPop3LongResult;
    function UidlOne(const Which: string): string; overload;
    function UidlOne(Which: Integer): string; overload;
    function Utf8: string;
    function Capa: TPop3Caps;
    { stls(context); nil for the default, which verifies nothing. A given
      context stays the caller's and must outlive the client. }
    function Stls(Context: TSSLContext = nil): string; virtual;
    property Host: string read FHost;
    property Port: Integer read FPort;
    property Welcome: string read FWelcome;
    property EncodingName: string read FEncoding write FEncoding;
    { nil after Close }
    property Sock: TPySocket read FSock;
    property OnDebug: TPop3DebugEvent read FOnDebug write FOnDebug;
  end;

  { poplib.POP3_SSL }
  TPOP3SSLClient = class(TPOP3Client)
  private
    FContext: TSSLContext;
  protected
    function CreateSocket(const Timeout: Double): TPySocket; override;
  public
    { AContext as for Stls }
    constructor Create(const AHost: string; APort: Integer = POP3_SSL_PORT;
      const Timeout: Double = TimeoutDefault; AContext: TSSLContext = nil);
    { raises: the connection has TLS already }
    function Stls(AContext: TSSLContext = nil): string; override;
    property Context: TSSLContext read FContext;
  end;

implementation

uses
  Codecs, HashLib, StringX;

function EPop3ErrorProto.PyName: string;
begin
  Result := 'error_proto';
end;

{ ---- the connection ---- }

constructor TPOP3Client.Create(const AHost: string; APort: Integer;
  const Timeout: Double);
begin
  inherited Create;
  FEncoding := 'UTF-8';
  FHost := AHost;
  FPort := APort;
  PyAudit.AuditEvent('poplib.connect', [Self, FHost, FPort]);
  FSock := CreateSocket(Timeout);
  FFile := FSock.MakeBinary('rb');
  { the server speaks first }
  FWelcome := GetResp;
end;

constructor TPOP3Client.Create(Stream: TStream; const Encoding: string);
begin
  inherited Create;
  FEncoding := Encoding;
  { any stream can stand in for the server }
  FSock := TStreamSocket.Create(Stream);
  FFile := FSock.MakeBinary('rb');
end;

destructor TPOP3Client.Destroy;
begin
  try
    Close;
  except
    on E: EPyOSError do
      { a destructor does not raise };
  end;
  { one that this client made itself }
  FOwnContext.Free;
  inherited Destroy;
end;

function TPOP3Client.CreateSocket(const Timeout: Double): TPySocket;
begin
  { all reading here waits for the server }
  if Timeout = 0 then
    raise EPyValueError.Create(
      'Non-blocking socket (timeout=0) is not supported');
  Result := CreateConnection(FHost, FPort, Timeout);
end;

procedure TPOP3Client.Close;
var
  F: TBinaryIOBase;
  S: TPySocket;
begin
  { empty the fields first, so a second call does nothing }
  F := FFile;
  FFile := nil;
  S := FSock;
  FSock := nil;
  try
    try
      if F <> nil then
        F.Close;
    finally
      F.Free;
      if S <> nil then
        try
          S.Shutdown(SHUT_RDWR);
        except
          { the server might have closed the connection already; on Windows
            this may result in WSAEINVAL }
          on E: EPyOSError do
            if (E.Errno <> PY_ENOTCONN) and (E.WinError <> 10022) then
              raise;
        end;
    end;
  finally
    if S <> nil then
      S.Close;
    S.Free;
  end;
end;

{ ---- lines ---- }

procedure TPOP3Client.Debug(const Line: string);
begin
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    Flush(Output);
  end;
end;

procedure TPOP3Client.PutLine(const Line: RawByteString);
begin
  { level 1 shows the commands only, level 2 all lines }
  if FDebugging > 1 then
    Debug('*put* ' + PythonReprBytes(Line));
  PyAudit.AuditEvent('poplib.putline', [Self, Line]);
  if FSock = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''sendall''');
  FSock.SendAllStr(Line + #13#10);
end;

procedure TPOP3Client.PutCmd(const Line: string);
var
  Data: TByteArray;
  Bytes: RawByteString;
begin
  if FDebugging <> 0 then
    Debug('*cmd* ' + PythonReprStr(Line));
  Data := CodecEncodeText(Line, FEncoding);
  Bytes := '';
  SetString(Bytes, PAnsiChar(Data), Length(Data));
  PutLine(Bytes);
end;

{ a line without its CRLF, and its length with it }
function TPOP3Client.GetLine(out Octets: Integer): string;
var
  Data: TByteArray;
  Line: string;
begin
  if FFile = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''readline''');
  { one more, to see that a line is too long }
  Data := FFile.ReadLine(Pop3MaxLine + 1);
  Octets := Length(Data);
  if Octets > Pop3MaxLine then
    raise EPop3ErrorProto.Create('line too long');
  Line := '';
  SetString(Line, PAnsiChar(Data), Octets);
  if FDebugging > 1 then
    Debug('*get* ' + PythonReprBytes(Line));
  { the server has closed the connection }
  if Line = '' then
    raise EPop3ErrorProto.Create('-ERR EOF');
  { the server can send any combination of CR and LF, but a line ends in
    LF: ...LF, ...CRLF and CR...LF are left }
  if Copy(Line, Octets - 1, 2) = #13#10 then
    Result := Copy(Line, 1, Octets - 2)
  else if Line[1] = #13 then
    Result := Copy(Line, 2, Octets - 2)
  else
    Result := Copy(Line, 1, Octets - 1);
end;

function TPOP3Client.GetResp: string;
var
  O: Integer;
begin
  Result := GetLine(O);
  if FDebugging > 1 then
    Debug('*resp* ' + PythonReprBytes(Result));
  { all good answers start with + }
  if Copy(Result, 1, 1) <> '+' then
    raise EPop3ErrorProto.Create(PythonReprBytes(Result));
end;

function TPOP3Client.GetLongResp: TPop3LongResult;
var
  Line: string;
  O, Count: Integer;
begin
  Result.Lines := nil;
  Result.Octets := 0;
  Result.Resp := GetResp;
  Count := 0;
  Line := GetLine(O);
  { a dot alone ends the text }
  while Line <> '.' do
  begin
    { a line that starts with a dot was sent with a second one }
    if Copy(Line, 1, 2) = '..' then
    begin
      Dec(O);
      Delete(Line, 1, 1);
    end;
    Inc(Result.Octets, O);
    { grow in large steps, which is faster }
    if Count = Length(Result.Lines) then
      SetLength(Result.Lines, Count * 2 + 16);
    Result.Lines[Count] := Line;
    Inc(Count);
    Line := GetLine(O);
  end;
  SetLength(Result.Lines, Count);
end;

function TPOP3Client.ShortCmd(const Line: string): string;
begin
  PutCmd(Line);
  Result := GetResp;
end;

function TPOP3Client.LongCmd(const Line: string): TPop3LongResult;
begin
  PutCmd(Line);
  Result := GetLongResp;
end;

function TPOP3Client.ConnectWelcome: string;
begin
  FWelcome := GetResp;
  Result := FWelcome;
end;

function TPOP3Client.GetWelcome: string;
begin
  Result := FWelcome;
end;

procedure TPOP3Client.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

{ ---- the commands ---- }

function TPOP3Client.User(const AUser: string): string;
begin
  Result := ShortCmd('USER ' + AUser);
end;

function TPOP3Client.Pass_(const Pswd: string): string;
begin
  Result := ShortCmd('PASS ' + Pswd);
end;

function TPOP3Client.Stat(out NumMessages: Integer;
  out SizeMessages: Int64): Boolean;
var
  Rets: TStringArray;
  Text: string;
  I: Integer;
  Number: Int64;
begin
  NumMessages := 0;
  SizeMessages := 0;
  Rets := PythonSplit(ShortCmd('STAT'));
  if FDebugging <> 0 then
  begin
    Text := '';
    for I := 0 to High(Rets) do
    begin
      { as Python shows a list }
      if I > 0 then
        Text := Text + ', ';
      Text := Text + PythonReprBytes(Rets[I]);
    end;
    Debug('*stat* [' + Text + ']');
  end;
  { RFC 1939 wants three fields, and allows more after them }
  if Length(Rets) < 3 then
    raise EPop3ErrorProto.Create('Invalid STAT response format');
  if not PythonInt(Rets[1], Number) or
    not PythonInt(Rets[2], SizeMessages) then
    raise EPop3ErrorProto.Create(
      'Invalid STAT response data: non-numeric values');
  if (Number > High(Integer)) or (Number < Low(Integer)) then
    raise EPyOverflowError.Create('int too large for Integer');
  NumMessages := Number;
  Result := True;
end;

function TPOP3Client.ListAll: TPop3LongResult;
begin
  Result := LongCmd('LIST');
end;

function TPOP3Client.ListOne(const Which: string): string;
begin
  Result := ShortCmd('LIST ' + Which);
end;

function TPOP3Client.ListOne(Which: Integer): string;
begin
  Result := ListOne(IntToStr(Which));
end;

function TPOP3Client.Retr(const Which: string): TPop3LongResult;
begin
  Result := LongCmd('RETR ' + Which);
end;

function TPOP3Client.Retr(Which: Integer): TPop3LongResult;
begin
  Result := Retr(IntToStr(Which));
end;

function TPOP3Client.Dele(const Which: string): string;
begin
  Result := ShortCmd('DELE ' + Which);
end;

function TPOP3Client.Dele(Which: Integer): string;
begin
  Result := Dele(IntToStr(Which));
end;

function TPOP3Client.Noop: string;
begin
  Result := ShortCmd('NOOP');
end;

function TPOP3Client.Rset: string;
begin
  Result := ShortCmd('RSET');
end;

function TPOP3Client.Quit: string;
begin
  Result := ShortCmd('QUIT');
  Close;
end;

function TPOP3Client.Rpop(const AUser: string): string;
begin
  Result := ShortCmd('RPOP ' + AUser);
end;

{ the group of \+OK.[^<]*(<.*>); '' when it does not match }
function TimestampOf(const Welcome: string): string;
var
  First, Last: Integer;
begin
  Result := '';
  if Copy(Welcome, 1, 3) <> '+OK' then
    Exit;
  { +OK and at least one more character }
  First := Pos('<', Welcome, 5);
  if First = 0 then
    Exit;
  Last := Length(Welcome);
  { the last > in the line }
  while (Last > First) and (Welcome[Last] <> '>') do
    Dec(Last);
  if Last > First then
    Result := Copy(Welcome, First, Last - First + 1);
end;

function TPOP3Client.Apop(const AUser, Password: string): string;
var
  Secret, Whole: TByteArray;
  Stamp: string;
begin
  Secret := CodecEncodeText(Password, FEncoding);
  Stamp := TimestampOf(FWelcome);
  if Stamp = '' then
    raise EPop3ErrorProto.Create('-ERR APOP not supported by server');
  Whole := nil;
  { the password never goes over the line, only this hash }
  SetLength(Whole, Length(Stamp) + Length(Secret));
  Move(Stamp[1], Whole[0], Length(Stamp));
  if Secret <> nil then
    Move(Secret[0], Whole[Length(Stamp)], Length(Secret));
  Result := ShortCmd('APOP ' + AUser + ' ' + Md5(Whole).HexDigest);
end;

function TPOP3Client.Top(const Which: string; Howmuch: Integer):
  TPop3LongResult;
begin
  Result := LongCmd('TOP ' + Which + ' ' + IntToStr(Howmuch));
end;

function TPOP3Client.Top(Which, Howmuch: Integer): TPop3LongResult;
begin
  Result := Top(IntToStr(Which), Howmuch);
end;

function TPOP3Client.UidlAll: TPop3LongResult;
begin
  Result := LongCmd('UIDL');
end;

function TPOP3Client.UidlOne(const Which: string): string;
begin
  Result := ShortCmd('UIDL ' + Which);
end;

function TPOP3Client.UidlOne(Which: Integer): string;
begin
  Result := UidlOne(IntToStr(Which));
end;

function TPOP3Client.Utf8: string;
begin
  Result := ShortCmd('UTF8');
end;

function TPOP3Client.Capa: TPop3Caps;
var
  Lines, Words: TStringArray;
  Line: TByteArray;
  I, K: Integer;
begin
  Result.Keys := nil;
  Result.Values := nil;
  try
    Lines := LongCmd('CAPA').Lines;
  except
    on E: EPop3ErrorProto do
      raise EPop3ErrorProto.Create('-ERR CAPA not supported by server');
  end;
  for I := 0 to High(Lines) do
  begin
    Line := nil;
    SetLength(Line, Length(Lines[I]));
    if Line <> nil then
      Move(Lines[I][1], Line[0], Length(Line));
    { a name, and then its parameters }
    Words := PythonSplit(CodecDecodeBytes(Line, 'ascii'), True);
    if Words = nil then
      raise EPyIndexError.Create('list index out of range');
    K := 0;
    { a name that is there gets the new values }
    while (K < Length(Result.Keys)) and (Result.Keys[K] <> Words[0]) do
      Inc(K);
    if K = Length(Result.Keys) then
    begin
      SetLength(Result.Keys, K + 1);
      SetLength(Result.Values, K + 1);
      Result.Keys[K] := Words[0];
    end;
    Result.Values[K] := Copy(Words, 1, Length(Words) - 1);
  end;
end;

function TPOP3Client.Stls(Context: TSSLContext): string;
var
  Caps: TPop3Caps;
  I: Integer;
  Found: Boolean;
  Wrapped: TPySocket;
begin
  if not SslAvailable then
    raise EPop3ErrorProto.Create('-ERR TLS support missing');
  if FTlsEstablished then
    raise EPop3ErrorProto.Create('-ERR TLS session already established');
  { the server must know it }
  Caps := Capa;
  Found := False;
  for I := 0 to High(Caps.Keys) do
    Found := Found or (Caps.Keys[I] = 'STLS');
  if not Found then
    raise EPop3ErrorProto.Create('-ERR STLS not supported by server');
  { one of our own, which checks no certificate }
  if Context = nil then
  begin
    if FOwnContext = nil then
      FOwnContext := CreateUnverifiedContext;
    Context := FOwnContext;
  end;
  Result := ShortCmd('STLS');
  { from here on all is encrypted }
  Wrapped := Context.WrapSocket(FSock, False, FHost);
  { what the old file has buffered was not sent under TLS, and goes }
  FreeAndNil(FFile);
  FSock.Free;
  FSock := Wrapped;
  FFile := FSock.MakeBinary('rb');
  FTlsEstablished := True;
end;

{ ---- POP3_SSL ---- }

constructor TPOP3SSLClient.Create(const AHost: string; APort: Integer;
  const Timeout: Double; AContext: TSSLContext);
begin
  if AContext = nil then
  begin
    FOwnContext := CreateUnverifiedContext;
    AContext := FOwnContext;
  end;
  FContext := AContext;
  { the socket is made there, so the context must be set before }
  inherited Create(AHost, APort, Timeout);
end;

function TPOP3SSLClient.CreateSocket(const Timeout: Double): TPySocket;
var
  Plain: TPySocket;
begin
  Plain := inherited CreateSocket(Timeout);
  try
    Result := FContext.WrapSocket(Plain, False, FHost);
  { the new socket has taken the connection over }
  finally
    Plain.Free;
  end;
end;

function TPOP3SSLClient.Stls(AContext: TSSLContext): string;
begin
  Result := '';
  raise EPop3ErrorProto.Create('-ERR TLS session already established');
end;

end.
