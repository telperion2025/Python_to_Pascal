unit Ftplib;

{ Ftplib - Free Pascal port of Python's ftplib module.

  Translated from CPython 3.12 Lib/ftplib.py: the FTP client over a
  socket, with passive and active transfers over IPv4 and IPv6, and
  FTP_TLS over the Ssl unit.

  Adaptations:
  - FTP(host, user, passwd, acct, timeout, encoding=) is
    TFTPClient.Create with the same arguments in the same order. As in
    Python it connects when there is a host, and logs in when there is a
    user. source_address is the property SourceAddress, or an argument of
    Connect. FTP_TLS is TFTPTLSClient.
  - Create(Stream) talks over any TStream instead, which the client then
    owns. It reads nothing: call ConnectWelcome for the greeting. A
    TFTPDataConnector gives the streams of the data connections; without
    one they are sockets, and passive ones go to PeerHost.
  - Text is UTF-8. Data goes to method pointers, or comes back whole from
    RetrBinaryAll, RetrLinesAll, Nlst and Mlsd; Mlsd is no generator.
  - rest=None is HasRest = False. A size that is None is a Boolean result
    or SizeKnown = False.
  - The names of the facts of Mlsd get lower case in their ASCII letters
    only. A fact that comes twice counts once, as in the dictionary.
  - __exit__ is CloseWithQuit. all_errors is FtpAllErrors(E).
  - The class attribute FTP.port is the class variable DefaultPort.
  - What set_debuglevel() prints goes to OnDebug, or to the standard
    output without one.
  - The program test() is not there. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl;

type
  { ftplib.Error }
  EFtpError = class(EPyError)
  public
    function PyName: string; override;
  end;
  { unexpected [123]xx reply }
  EFtpErrorReply = class(EFtpError)
  public
    function PyName: string; override;
  end;
  { 4xx errors }
  EFtpErrorTemp = class(EFtpError)
  public
    function PyName: string; override;
  end;
  { 5xx errors }
  EFtpErrorPerm = class(EFtpError)
  public
    function PyName: string; override;
  end;
  { response does not begin with [1-5] }
  EFtpErrorProto = class(EFtpError)
  public
    function PyName: string; override;
  end;

const
  FTP_PORT = 21;
  FTP_MAXLINE = 8192;
  { timeout=-999 of connect(): the one the client has }
  FtpTimeoutKeep = -999.0;

{ parse150(resp); False for None }
function FtpParse150(const Resp: string; out ASize: Int64): Boolean;
procedure FtpParse227(const Resp: string; out Host: string;
  out Port: Integer);
procedure FtpParse229(const Resp, PeerHost: string; out Host: string;
  out Port: Integer);
function FtpParse257(const Resp: string): string;
{ E is one of ftplib.all_errors }
function FtpAllErrors(E: Exception): Boolean;

type
  TFTPDataCallback = procedure(const Data: TByteArray) of object;
  TFTPLineCallback = procedure(const Line: string) of object;
  TFTPDebugEvent = procedure(const Line: string) of object;

  TFTPClient = class;

  { FPC addition: data connections of a client over a TStream. The client
    frees the streams. }
  TFTPDataConnector = class
  public
    function ConnectPassive(const Host: string; Port: Integer): TStream;
      virtual;
    { sends the PORT or EPRT command, and returns a stream that stands for
      the listening socket }
    function BeginActive(Client: TFTPClient): TStream; virtual;
    function AcceptActive(ListenStream: TStream): TStream; virtual;
  end;

  TFTPMlsdEntry = record
    Name: string;
    FactKeys, FactValues: TStringArray;
  end;
  TFTPMlsdArray = array of TFTPMlsdEntry;

  { ftplib.FTP }
  TFTPClient = class
  private
    FHost: string;
    FPort: Integer;
    FMaxLine: Integer;
    FSock: TPySocket;
    FFile: TTextIOWrapper;
    FWelcome, FLastResp: string;
    FPassive, FTrustPasv: Boolean;
    FEncoding: string;
    FSourceAddress: TSockAddress;
    FTimeout: Double;
    FFamily: Integer;
    FDebugging: Integer;
    FPeerHost: string;
    FConnector: TFTPDataConnector;
    FOnDebug: TFTPDebugEvent;
    procedure Init(const AEncoding: string);
    procedure Debug(const Line: string);
    procedure SendLine(const Line: string);
    function GetPeerHost: string;
    procedure NeedFamily;
    procedure SetSocketTimeout(Sock: TPySocket);
    procedure StoreLines(const Cmd: string; Fp: TBinaryIOBase;
      Callback: TFTPDataCallback);
    function AbortReply: string;
  protected
    function PyClass: string; virtual;
  public
    class var DefaultPort: Integer;
    constructor Create(const AHost: string = ''; const User: string = '';
      const Passwd: string = ''; const AcctName: string = '';
      const ATimeout: Double = TimeoutDefault;
      const Encoding: string = 'utf-8');
    { FPC addition; see the header. The connector stays the caller's. }
    constructor Create(Stream: TStream; const AHost: string = '';
      Connector: TFTPDataConnector = nil;
      const Encoding: string = 'utf-8');
    { closes the connection, without QUIT }
    destructor Destroy; override;
    { __exit__ }
    procedure CloseWithQuit;
    { an empty host and port 0 keep those of the client }
    function Connect(const AHost: string = ''; APort: Integer = 0;
      const ATimeout: Double = FtpTimeoutKeep): string;
    function Connect(const AHost: string; APort: Integer;
      const ATimeout: Double; const ASource: TSockAddress): string;
    { reads the greeting; for Create(Stream) only }
    function ConnectWelcome: string;
    function GetWelcome: string;
    procedure SetDebuglevel(Level: Integer);
    procedure SetPasv(Val: Boolean);
    function Sanitize(const S: string): string;
    procedure PutLine(const Line: string);
    procedure PutCmd(const Line: string);
    function GetLine: string;
    function GetMultiLine: string;
    function GetResp: string;
    function VoidResp: string;
    function Abort: string; virtual;
    function SendCmd(const Cmd: string): string;
    function VoidCmd(const Cmd: string): string;
    function SendPort(const AHost: string; APort: Integer): string;
    function SendEprt(const AHost: string; APort: Integer): string;
    { the listening socket, for the caller to free }
    function MakePort: TPySocket;
    procedure MakePasv(out AHost: string; out APort: Integer);
    { the data connection, for the caller to free }
    function NTransferCmd(const Cmd, Rest: string; HasRest: Boolean;
      out ASize: Int64; out SizeKnown: Boolean): TPySocket; virtual;
    function TransferCmd(const Cmd: string; const Rest: string = '';
      HasRest: Boolean = False): TPySocket;
    function Login(const User: string = ''; const Passwd: string = '';
      const AcctName: string = ''): string; virtual;
    function RetrBinary(const Cmd: string; Callback: TFTPDataCallback;
      BlockSize: Integer = 8192; const Rest: string = '';
      HasRest: Boolean = False): string;
    { FPC addition: all of the data, without the answer of the server }
    function RetrBinaryAll(const Cmd: string; BlockSize: Integer = 8192;
      const Rest: string = ''; HasRest: Boolean = False): TByteArray;
    { prints the lines when Callback is nil }
    function RetrLines(const Cmd: string; Callback: TFTPLineCallback = nil):
      string;
    { FPC addition }
    function RetrLinesAll(const Cmd: string): TStringArray;
    function StorBinary(const Cmd: string; Fp: TBinaryIOBase;
      BlockSize: Integer = 8192; Callback: TFTPDataCallback = nil;
      const Rest: string = ''; HasRest: Boolean = False): string;
    function StorBinary(const Cmd: string; const Data: TByteArray;
      BlockSize: Integer = 8192; Callback: TFTPDataCallback = nil;
      const Rest: string = ''; HasRest: Boolean = False): string;
    function StorLines(const Cmd: string; Fp: TBinaryIOBase;
      Callback: TFTPDataCallback = nil): string;
    { lines with or without their line ends }
    function StorLines(const Cmd: string; const Lines: TStringArray;
      Callback: TFTPDataCallback = nil): string;
    function Acct(const Password: string): string;
    function Nlst(const Args: array of string): TStringArray;
    function Nlst: TStringArray;
    procedure Dir(const Args: array of string;
      Callback: TFTPLineCallback = nil);
    function Mlsd(const Path: string = ''; const Facts: TStringArray = nil):
      TFTPMlsdArray;
    function Rename(const FromName, ToName: string): string;
    function Delete(const Filename: string): string;
    function Cwd(const Dirname: string): string;
    { False for None }
    function Size(const Filename: string; out ASize: Int64): Boolean;
    function Mkd(const Dirname: string): string;
    function Rmd(const Dirname: string): string;
    function Pwd: string;
    function Quit: string;
    procedure Close;
    property Host: string read FHost write FHost;
    property Port: Integer read FPort write FPort;
    property MaxLine: Integer read FMaxLine write FMaxLine;
    property Timeout: Double read FTimeout write FTimeout;
    { NoAddr for None }
    property SourceAddress: TSockAddress read FSourceAddress
      write FSourceAddress;
    property EncodingName: string read FEncoding write FEncoding;
    property Welcome: string read FWelcome;
    property LastResp: string read FLastResp;
    property Debugging: Integer read FDebugging;
    property PassiveServer: Boolean read FPassive write FPassive;
    { trust_server_pasv_ipv4_address }
    property TrustPasvIPv4: Boolean read FTrustPasv write FTrustPasv;
    { the af attribute }
    property AddressFamily: Integer read FFamily write FFamily;
    { sock.getpeername()[0]; to be set for a client over a TStream }
    property PeerHost: string read GetPeerHost write FPeerHost;
    { nil when not connected }
    property Sock: TPySocket read FSock;
    property OnDebug: TFTPDebugEvent read FOnDebug write FOnDebug;
  end;

  { ftplib.FTP_TLS }
  TFTPTLSClient = class(TFTPClient)
  private
    FContext, FOwnContext: TSSLContext;
    FProtP: Boolean;
  protected
    function PyClass: string; override;
  public
    { AContext nil: one that verifies nothing. A given context stays the
      caller's and must outlive the client. }
    constructor Create(const AHost: string = ''; const User: string = '';
      const Passwd: string = ''; const AcctName: string = '';
      AContext: TSSLContext = nil; const ATimeout: Double = TimeoutDefault;
      const Encoding: string = 'utf-8');
    destructor Destroy; override;
    function Login(const User: string = ''; const Passwd: string = '';
      const AcctName: string = ''): string; override;
    function Login(const User, Passwd, AcctName: string; Secure: Boolean):
      string;
    { secures the control connection }
    function Auth: string;
    { back to clear text on the control connection }
    function Ccc: string;
    { secures the data connections }
    function ProtP: string;
    function ProtC: string;
    function NTransferCmd(const Cmd, Rest: string; HasRest: Boolean;
      out ASize: Int64; out SizeKnown: Boolean): TPySocket; override;
    function Abort: string; override;
    property Context: TSSLContext read FContext;
  end;

{ ftpcp(source, sourcename, target, targetname, type) }
procedure FtpCopy(Source: TFTPClient; const SourceName: string;
  Target: TFTPClient; const TargetName: string = '';
  const TypeCode: string = 'I');

implementation

uses
  Codecs, Re, StringX;

type
  { what the callbacks of the methods with a whole result fill }
  TCollector = class
  public
    Data: TByteArray;
    Lines: TStringArray;
    Count: SizeInt;
    procedure AddData(const Block: TByteArray);
    procedure AddLine(const Line: string);
    function AllData: TByteArray;
    function AllLines: TStringArray;
  end;

procedure TCollector.AddData(const Block: TByteArray);
begin
  { grow to double size, so that many small blocks stay cheap }
  if Count + Length(Block) > Length(Data) then
    SetLength(Data, 2 * Length(Data) + Length(Block));
  Move(Block[0], Data[Count], Length(Block));
  Inc(Count, Length(Block));
end;

procedure TCollector.AddLine(const Line: string);
begin
  if Count = Length(Lines) then
    SetLength(Lines, 2 * Count + 16);
  Lines[Count] := Line;
  Inc(Count);
end;

function TCollector.AllData: TByteArray;
begin
  { cut off what is not used }
  SetLength(Data, Count);
  Result := Data;
end;

function TCollector.AllLines: TStringArray;
begin
  SetLength(Lines, Count);
  Result := Lines;
end;

function EFtpError.PyName: string;
begin
  Result := 'Error';
end;

function EFtpErrorReply.PyName: string;
begin
  Result := 'error_reply';
end;

function EFtpErrorTemp.PyName: string;
begin
  Result := 'error_temp';
end;

function EFtpErrorPerm.PyName: string;
begin
  Result := 'error_perm';
end;

function EFtpErrorProto.PyName: string;
begin
  Result := 'error_proto';
end;

function FtpAllErrors(E: Exception): Boolean;
begin
  { all that ftplib.all_errors holds }
  Result := (E is EFtpError) or (E is EPyOSError) or (E is EPyEOFError);
end;

{ len() of a str }
function CharLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { the later bytes of a character are not counted }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

procedure NoneHasNo(const Attribute: string);
begin
  { what Python says when a value is missing }
  raise EPyAttributeError.Create(
    '''NoneType'' object has no attribute ''' + Attribute + '''');
end;

{ int(S) }
function IntOf(const S: string): Int64;
begin
  if not PythonInt(S, Result) then
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      PythonReprStr(S));
end;

function PortOf(N: Int64): Integer;
begin
  { a port that fits in no Integer, however wrong the text is }
  if (N > High(Integer)) or (N < Low(Integer)) then
    raise EPyOverflowError.Create('int too large for Integer');
  Result := N;
end;

{ ---- the connection ---- }

function TFTPDataConnector.ConnectPassive(const Host: string;
  Port: Integer): TStream;
begin
  { a connector has to replace the methods it needs }
  Result := nil;
  raise EFtpError.Create('the data connector has no passive connections');
end;

function TFTPDataConnector.BeginActive(Client: TFTPClient): TStream;
begin
  Result := nil;
  raise EFtpError.Create('the data connector has no active connections');
end;

function TFTPDataConnector.AcceptActive(ListenStream: TStream): TStream;
begin
  Result := nil;
  raise EFtpError.Create('the data connector has no active connections');
end;

procedure TFTPClient.Init(const AEncoding: string);
begin
  FPort := DefaultPort;
  FMaxLine := FTP_MAXLINE;
  FPassive := True;
  FEncoding := AEncoding;
  { the system chooses the address of this side }
  FSourceAddress := NoAddr;
  { the kind of address is known after the first connection }
  FFamily := -1;
end;

constructor TFTPClient.Create(const AHost, User, Passwd, AcctName: string;
  const ATimeout: Double; const Encoding: string);
begin
  inherited Create;
  Init(Encoding);
  FTimeout := ATimeout;
  { without a host the caller connects later }
  if AHost <> '' then
  begin
    Connect(AHost);
    if User <> '' then
      Login(User, Passwd, AcctName);
  end;
end;

constructor TFTPClient.Create(Stream: TStream; const AHost: string;
  Connector: TFTPDataConnector; const Encoding: string);
begin
  inherited Create;
  Init(Encoding);
  FTimeout := TimeoutDefault;
  FHost := AHost;
  { the caller keeps the connector }
  FConnector := Connector;
  FFamily := AF_INET;
  { a stream that is there takes the place of the socket }
  FSock := TStreamSocket.Create(Stream);
  FFile := FSock.MakeText('r', FEncoding);
end;

destructor TFTPClient.Destroy;
begin
  try
    Close;
  except
    on E: EPyOSError do
      { a destructor does not raise };
  end;
  inherited Destroy;
end;

procedure TFTPClient.CloseWithQuit;
begin
  { there is nothing to close }
  if FSock = nil then
    Exit;
  try
    try
      { say goodbye first; the server may be gone already }
      Quit;
    except
      on E: EPyOSError do
        ;
      on E: EPyEOFError do
        ;
    end;
  finally
    Close;
  end;
end;

function TFTPClient.PyClass: string;
begin
  Result := 'FTP';
end;

function TFTPClient.Connect(const AHost: string; APort: Integer;
  const ATimeout: Double): string;
begin
  Result := Connect(AHost, APort, ATimeout, NoAddr);
end;

function TFTPClient.Connect(const AHost: string; APort: Integer;
  const ATimeout: Double; const ASource: TSockAddress): string;
var
  NewSock: TPySocket;
begin
  { the values of the last connection stay if nothing new is given }
  if AHost <> '' then
    FHost := AHost;
  if APort > 0 then
    FPort := APort;
  if ATimeout <> FtpTimeoutKeep then
    FTimeout := ATimeout;
  if FTimeout = 0 then
    raise EPyValueError.Create(
      'Non-blocking socket (timeout=0) is not supported');
  if ASource.Shape <> asNone then
    FSourceAddress := ASource;
  PyAudit.AuditEvent('ftplib.connect', [Self, FHost, FPort]);
  { connect first, so that a failure leaves the old connection alone }
  NewSock := CreateConnectionFrom(FHost, FPort, FSourceAddress, FTimeout);
  Close;
  FSock := NewSock;
  FFamily := FSock.Family;
  { answers are read as lines of text }
  FFile := FSock.MakeText('r', FEncoding);
  FWelcome := GetResp;
  Result := FWelcome;
end;

function TFTPClient.ConnectWelcome: string;
begin
  FWelcome := GetResp;
  Result := FWelcome;
end;

procedure TFTPClient.Close;
var
  F: TTextIOWrapper;
  S: TPySocket;
begin
  { clear the fields first, so that a second call does nothing }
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
    end;
  finally
    try
      if S <> nil then
        S.Close;
    finally
      S.Free;
    end;
  end;
end;

function TFTPClient.GetPeerHost: string;
begin
  { a stream does not know its other end }
  if (FSock = nil) or (FSock is TStreamSocket) then
    Result := FPeerHost
  else
    Result := FSock.GetPeerName.Host;
end;

procedure TFTPClient.NeedFamily;
begin
  { as in Python, where the attribute comes with the connection }
  if FFamily = -1 then
    raise EPyAttributeError.Create('''' + PyClass +
      ''' object has no attribute ''af''');
end;

{ ---- lines ---- }

procedure TFTPClient.Debug(const Line: string);
begin
  { the caller may take the lines, else they go to the screen }
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    Flush(Output);
  end;
end;

function TFTPClient.GetWelcome: string;
begin
  if FDebugging <> 0 then
    Debug('*welcome* ' + Sanitize(FWelcome));
  Result := FWelcome;
end;

procedure TFTPClient.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

procedure TFTPClient.SetPasv(Val: Boolean);
begin
  FPassive := Val;
end;

{ S as the debug output shows it: without the password }
function TFTPClient.Sanitize(const S: string): string;
var
  Last: Integer;
  Start: string;
begin
  Result := S;
  { the first word tells if a password follows }
  Start := Copy(S, 1, 5);
  if (Start = 'pass ') or (Start = 'PASS ') then
  begin
    Last := Length(S);
    { the end of the line is shown as it is }
    while (Last > 0) and (S[Last] in [#13, #10]) do
      Dec(Last);
    Result := Start + StringOfChar('*', CharLen(Copy(S, 6, Last - 5))) +
      Copy(S, Last + 1, MaxInt);
  end;
  Result := PythonReprStr(Result);
end;

procedure TFTPClient.SendLine(const Line: string);
begin
  if FSock = nil then
    { not connected }
    NoneHasNo('sendall');
  FSock.SendAll(CodecEncodeText(Line, FEncoding));
end;

procedure TFTPClient.PutLine(const Line: string);
begin
  { a line break would smuggle in another command }
  if (Pos(#13, Line) > 0) or (Pos(#10, Line) > 0) then
    raise EPyValueError.Create(
      'an illegal newline character should not be contained');
  PyAudit.AuditEvent('ftplib.sendcmd', [Self, Line]);
  if FDebugging > 1 then
    Debug('*put* ' + Sanitize(Line + #13#10));
  SendLine(Line + #13#10);
end;

procedure TFTPClient.PutCmd(const Line: string);
begin
  if FDebugging <> 0 then
    Debug('*cmd* ' + Sanitize(Line));
  PutLine(Line);
end;

{ a line without its end; the file gives every end as LF }
function TFTPClient.GetLine: string;
begin
  if FFile = nil then
    NoneHasNo('readline');
  { one character more tells if the line was too long }
  Result := FFile.ReadLine(FMaxLine + 1);
  if CharLen(Result) > FMaxLine then
    raise EFtpError.CreateFmt('got more than %d bytes', [FMaxLine]);
  if FDebugging > 1 then
    Debug('*get* ' + Sanitize(Result));
  { even an empty line has its end, so the connection is closed }
  if Result = '' then
    raise EPyEOFError.Create('');
  if Result[Length(Result)] = #10 then
    SetLength(Result, Length(Result) - 1);
end;

function TFTPClient.GetMultiLine: string;
var
  Code, Next: string;
begin
  Result := GetLine;
  { a hyphen after the code tells that more lines follow }
  if Copy(Result, 4, 1) <> '-' then
    Exit;
  Code := Copy(Result, 1, 3);
  repeat
    { the last line has the same code, but no hyphen }
    Next := GetLine;
    Result := Result + #10 + Next;
  until (Copy(Next, 1, 3) = Code) and (Copy(Next, 4, 1) <> '-');
end;

function TFTPClient.GetResp: string;
begin
  Result := GetMultiLine;
  if FDebugging <> 0 then
    Debug('*resp* ' + Sanitize(Result));
  { kept for the caller }
  FLastResp := Copy(Result, 1, 3);
  { the first digit tells how it went }
  case Copy(Result, 1, 1) of
    { it goes on, it is done, or more is needed }
    '1', '2', '3': ;
    { a passing trouble, so another try may work }
    '4': raise EFtpErrorTemp.Create(Result);
    { a lasting trouble }
    '5': raise EFtpErrorPerm.Create(Result);
  else
    raise EFtpErrorProto.Create(Result);
  end;
end;

function TFTPClient.VoidResp: string;
begin
  Result := GetResp;
  { only a finished command will do }
  if Result[1] <> '2' then
    raise EFtpErrorReply.Create(Result);
end;

function TFTPClient.AbortReply: string;
var
  Code: string;
begin
  Result := GetMultiLine;
  Code := Copy(Result, 1, 3);
  { stopped, or there was nothing to stop }
  if (Code <> '426') and (Code <> '225') and (Code <> '226') then
    raise EFtpErrorProto.Create(Result);
end;

{ This does not follow the procedure from the RFC to send Telnet IP and
  Synch; that doesn't seem to work with the servers I've tried. Instead,
  just send the ABOR command as OOB data. }
function TFTPClient.Abort: string;
begin
  if FDebugging > 1 then
    Debug('*put urgent* ' + PythonReprBytes('ABOR'#13#10));
  if FSock = nil then
    NoneHasNo('sendall');
  { as urgent data, which may pass other data }
  FSock.SendAllStr('ABOR'#13#10, MSG_OOB);
  Result := AbortReply;
end;

function TFTPClient.SendCmd(const Cmd: string): string;
begin
  PutCmd(Cmd);
  Result := GetResp;
end;

function TFTPClient.VoidCmd(const Cmd: string): string;
begin
  PutCmd(Cmd);
  Result := VoidResp;
end;

{ ---- data connections ---- }

function TFTPClient.SendPort(const AHost: string; APort: Integer): string;
begin
  { the port goes as two bytes, and commas stand for the dots }
  Result := VoidCmd(Format('PORT %s,%d,%d',
    [StringReplace(AHost, '.', ',', [rfReplaceAll]), APort div 256,
    APort mod 256]));
end;

function TFTPClient.SendEprt(const AHost: string; APort: Integer): string;
var
  Af: Integer;
begin
  NeedFamily;
  { the numbers that the protocol uses for the two kinds }
  Af := 0;
  if FFamily = AF_INET then
    Af := 1;
  if FFamily = AF_INET6 then
    Af := 2;
  if Af = 0 then
    raise EFtpErrorProto.Create('unsupported address family');
  Result := VoidCmd(Format('EPRT |%d|%s|%d|', [Af, AHost, APort]));
end;

procedure TFTPClient.SetSocketTimeout(Sock: TPySocket);
begin
  { keep the usual one if the caller gave none }
  if FTimeout <> TimeoutDefault then
    Sock.SetTimeout(FTimeout);
end;

function TFTPClient.MakePort: TPySocket;
var
  APort: Integer;
  AHost: string;
begin
  { the connector does the listening }
  if FConnector <> nil then
    Exit(TStreamSocket.Create(FConnector.BeginActive(Self)));
  NeedFamily;
  { port 0 lets the system choose a free one }
  if FFamily = AF_INET6 then
    Result := CreateServer(Inet6Addr('', 0), FFamily, 1)
  else
    Result := CreateServer(InetAddr('', 0), FFamily, 1);
  try
    APort := Result.GetSockName.Port;
    if FSock = nil then
      { the address by which the server knows this side }
      NoneHasNo('getsockname');
    AHost := FSock.GetSockName.Host;
    if FFamily = AF_INET then
      SendPort(AHost, APort)
    else
      SendEprt(AHost, APort);
    SetSocketTimeout(Result);
  except
    { nobody else knows the socket yet }
    Result.Free;
    raise;
  end;
end;

procedure TFTPClient.MakePasv(out AHost: string; out APort: Integer);
var
  Untrusted: string;
begin
  NeedFamily;
  if FFamily = AF_INET then
  begin
    { the answer also holds an address }
    FtpParse227(SendCmd('PASV'), Untrusted, APort);
    { a bad server could send this side to another computer }
    if FTrustPasv then
      AHost := Untrusted
    else
      AHost := PeerHost;
  end
  else
  begin
    Untrusted := SendCmd('EPSV');
    FtpParse229(Untrusted, PeerHost, AHost, APort);
  end;
end;

function TFTPClient.NTransferCmd(const Cmd, Rest: string; HasRest: Boolean;
  out ASize: Int64; out SizeKnown: Boolean): TPySocket;

  function Start: string;
  begin
    { begin at this place of the file }
    if HasRest then
      SendCmd('REST ' + Rest);
    Result := SendCmd(Cmd);
    { Some servers apparently send a 200 reply to a LIST or STOR command,
      before the 150 reply (and way before the 226 reply). This seems to
      be in violation of the protocol (which only allows 1xx or error
      messages for LIST), so we just discard this response. }
    if Result[1] = '2' then
      Result := GetResp;
    if Result[1] <> '1' then
      raise EFtpErrorReply.Create(Result);
  end;

var
  Resp, AHost: string;
  APort: Integer;
  Listener: TPySocket;
begin
  ASize := 0;
  SizeKnown := False;
  { passive: this side opens the second connection }
  if FPassive then
  begin
    MakePasv(AHost, APort);
    if FConnector <> nil then
      Result := TStreamSocket.Create(FConnector.ConnectPassive(AHost, APort))
    else
      Result := CreateConnectionFrom(AHost, APort, FSourceAddress, FTimeout);
    try
      Resp := Start;
    except
      { the server refused, so the connection has no use }
      Result.Free;
      raise;
    end;
  end
  else
  { active: the server opens the second connection }
  begin
    Listener := MakePort;
    try
      Resp := Start;
      if FConnector <> nil then
        Result := TStreamSocket.Create(
          FConnector.AcceptActive(TStreamSocket(Listener).Stream))
      else
      begin
        { wait for the server to come }
        Result := Listener.Accept;
        SetSocketTimeout(Result);
      end;
    finally
      { one connection only, so stop listening }
      Listener.Free;
    end;
  end;
  { this is conditional in case we received a 125 }
  if Copy(Resp, 1, 3) = '150' then
    try
      SizeKnown := FtpParse150(Resp, ASize);
    except
      Result.Free;
      raise;
    end;
end;

function TFTPClient.TransferCmd(const Cmd, Rest: string; HasRest: Boolean):
  TPySocket;
var
  ASize: Int64;
  SizeKnown: Boolean;
begin
  Result := NTransferCmd(Cmd, Rest, HasRest, ASize, SizeKnown);
end;

{ shuts the ssl layer down }
procedure EndTls(Conn: TPySocket);
begin
  if Conn is TSSLSocket then
    TSSLSocket(Conn).Unwrap;
end;

{ ---- login and transfers ---- }

function TFTPClient.Login(const User, Passwd, AcctName: string): string;
var
  Name, Word: string;
begin
  Name := User;
  if Name = '' then
    Name := 'anonymous';
  Word := Passwd;
  { If there is no anonymous ftp password specified then we'll just use
    anonymous@. We don't send any other thing because we want to remain
    anonymous, we want to stop spam, and we don't want to let ftp sites
    discriminate by the user, host or country. }
  if (Name = 'anonymous') and ((Word = '') or (Word = '-')) then
    Word := Word + 'anonymous@';
  Result := SendCmd('USER ' + Name);
  { the server wants a password }
  if Result[1] = '3' then
    Result := SendCmd('PASS ' + Word);
  { the server wants an account as well }
  if Result[1] = '3' then
    Result := SendCmd('ACCT ' + AcctName);
  if Result[1] <> '2' then
    raise EFtpErrorReply.Create(Result);
end;

function TFTPClient.RetrBinary(const Cmd: string;
  Callback: TFTPDataCallback; BlockSize: Integer; const Rest: string;
  HasRest: Boolean): string;
var
  Conn: TPySocket;
  Data: TByteArray;
begin
  { the bytes must not be changed on the way }
  VoidCmd('TYPE I');
  Conn := TransferCmd(Cmd, Rest, HasRest);
  try
    Data := Conn.Recv(BlockSize);
    { nothing more means that the server has closed the connection }
    while Data <> nil do
    begin
      Callback(Data);
      Data := Conn.Recv(BlockSize);
    end;
    { end it in the right way, which also shows that nothing is missing }
    EndTls(Conn);
  finally
    Conn.Free;
  end;
  { the answer to the whole transfer }
  Result := VoidResp;
end;

function TFTPClient.RetrBinaryAll(const Cmd: string; BlockSize: Integer;
  const Rest: string; HasRest: Boolean): TByteArray;
var
  All: TCollector;
begin
  All := TCollector.Create;
  try
    RetrBinary(Cmd, @All.AddData, BlockSize, Rest, HasRest);
    Result := All.AllData;
  finally
    All.Free;
  end;
end;

function TFTPClient.RetrLines(const Cmd: string; Callback: TFTPLineCallback):
  string;
var
  Conn: TPySocket;
  Fp: TTextIOWrapper;
  Line: string;
begin
  { as text, with CR and LF at the end of each line }
  SendCmd('TYPE A');
  Fp := nil;
  Conn := TransferCmd(Cmd);
  try
    Fp := Conn.MakeText('r', FEncoding);
    repeat
      Line := Fp.ReadLine(FMaxLine + 1);
      if CharLen(Line) > FMaxLine then
        raise EFtpError.CreateFmt('got more than %d bytes', [FMaxLine]);
      if FDebugging > 2 then
        Debug('*retr* ' + PythonReprStr(Line));
      { the server has closed the connection }
      if Line = '' then
        Break;
      if Line[Length(Line)] = #10 then
        SetLength(Line, Length(Line) - 1);
      if Assigned(Callback) then
        Callback(Line)
      { without a callback the lines go to the screen }
      else
        WriteLn(Line);
    until False;
    EndTls(Conn);
  finally
    Fp.Free;
    Conn.Free;
  end;
  Result := VoidResp;
end;

function TFTPClient.RetrLinesAll(const Cmd: string): TStringArray;
var
  All: TCollector;
begin
  All := TCollector.Create;
  try
    RetrLines(Cmd, @All.AddLine);
    Result := All.AllLines;
  finally
    All.Free;
  end;
end;

function TFTPClient.StorBinary(const Cmd: string; Fp: TBinaryIOBase;
  BlockSize: Integer; Callback: TFTPDataCallback; const Rest: string;
  HasRest: Boolean): string;
var
  Conn: TPySocket;
  Data: TByteArray;
begin
  { the bytes must not be changed on the way }
  VoidCmd('TYPE I');
  Conn := TransferCmd(Cmd, Rest, HasRest);
  try
    Data := Fp.Read(BlockSize);
    { up to the end of the file }
    while Data <> nil do
    begin
      Conn.SendAll(Data);
      if Assigned(Callback) then
        Callback(Data);
      Data := Fp.Read(BlockSize);
    end;
    EndTls(Conn);
  finally
    { closing it tells the server that this was all }
    Conn.Free;
  end;
  Result := VoidResp;
end;

function TFTPClient.StorBinary(const Cmd: string; const Data: TByteArray;
  BlockSize: Integer; Callback: TFTPDataCallback; const Rest: string;
  HasRest: Boolean): string;
var
  Fp: TBytesIO;
begin
  Fp := TBytesIO.Create(Data);
  try
    Result := StorBinary(Cmd, Fp, BlockSize, Callback, Rest, HasRest);
  finally
    Fp.Free;
  end;
end;

procedure TFTPClient.StoreLines(const Cmd: string; Fp: TBinaryIOBase;
  Callback: TFTPDataCallback);
var
  Conn: TPySocket;
  Data: TByteArray;
  Len: Integer;
begin
  Conn := TransferCmd(Cmd);
  try
    repeat
      Data := Fp.ReadLine(FMaxLine + 1);
      Len := Length(Data);
      if Len > FMaxLine then
        raise EFtpError.CreateFmt('got more than %d bytes', [FMaxLine]);
      { the end of the file }
      if Len = 0 then
        Break;
      { the line does not end with CR and LF }
      if (Len < 2) or (Data[Len - 2] <> 13) or (Data[Len - 1] <> 10) then
      begin
        { only one of the two is there, so leave it out }
        if Data[Len - 1] in [13, 10] then
          Dec(Len);
        SetLength(Data, Len + 2);
        Data[Len] := 13;
        Data[Len + 1] := 10;
      end;
      Conn.SendAll(Data);
      if Assigned(Callback) then
        Callback(Data);
    until False;
    EndTls(Conn);
  finally
    Conn.Free;
  end;
end;

function TFTPClient.StorLines(const Cmd: string; Fp: TBinaryIOBase;
  Callback: TFTPDataCallback): string;
begin
  VoidCmd('TYPE A');
  StoreLines(Cmd, Fp, Callback);
  Result := VoidResp;
end;

function TFTPClient.StorLines(const Cmd: string; const Lines: TStringArray;
  Callback: TFTPDataCallback): string;
var
  Fp: TBytesIO;
  Line: string;
begin
  Fp := TBytesIO.Create;
  try
    for Line in Lines do
    begin
      Fp.WriteStr(Line);
      { the lines may come with or without an end }
      if (Line = '') or (Line[Length(Line)] <> #10) then
        Fp.WriteStr(#10);
    end;
    Fp.Seek(0);
    Result := StorLines(Cmd, Fp, Callback);
  finally
    Fp.Free;
  end;
end;

{ ---- the commands ---- }

function TFTPClient.Acct(const Password: string): string;
begin
  Result := VoidCmd('ACCT ' + Password);
end;

function TFTPClient.Nlst(const Args: array of string): TStringArray;
var
  Cmd, Arg: string;
begin
  Cmd := 'NLST';
  for Arg in Args do
    Cmd := Cmd + ' ' + Arg;
  Result := RetrLinesAll(Cmd);
end;

function TFTPClient.Nlst: TStringArray;
begin
  Result := Nlst([]);
end;

procedure TFTPClient.Dir(const Args: array of string;
  Callback: TFTPLineCallback);
var
  Cmd, Arg: string;
begin
  Cmd := 'LIST';
  for Arg in Args do
    { empty ones are left out }
    if Arg <> '' then
      Cmd := Cmd + ' ' + Arg;
  RetrLines(Cmd, Callback);
end;

{ the facts of 'type=file;size=3; name' }
procedure ParseMlsdLine(const Line: string; out Entry: TFTPMlsdEntry);
var
  Last, Space, I, Start, Eq, K: Integer;
  Facts, Fact, Key: string;
begin
  { the entry may hold old values }
  Entry.Name := '';
  Entry.FactKeys := nil;
  Entry.FactValues := nil;
  Last := Length(Line);
  while (Last > 0) and (Line[Last] in [#13, #10]) do
    Dec(Last);
  Facts := Copy(Line, 1, Last);
  Space := Pos(' ', Facts);
  { the name follows the first blank }
  if Space > 0 then
  begin
    Entry.Name := Copy(Facts, Space + 1, MaxInt);
    SetLength(Facts, Space - 1);
  end;
  { without its last character, which should be a semicolon }
  Last := Length(Facts);
  { go back to the first byte of the last character }
  while (Last > 0) and (Ord(Facts[Last]) and $C0 = $80) do
    Dec(Last);
  Facts := Copy(Facts, 1, Last - 1) + ';';
  Start := 1;
  for I := 1 to Length(Facts) do
    if Facts[I] = ';' then
    begin
      Fact := Copy(Facts, Start, I - Start);
      Start := I + 1;
      { a fact without a sign has an empty value }
      Eq := Pos('=', Fact + '=');
      Key := LowerCase(Copy(Fact, 1, Eq - 1));
      K := 0;
      while (K < Length(Entry.FactKeys)) and (Entry.FactKeys[K] <> Key) do
        Inc(K);
      { a new fact; a second one with this name replaces the value }
      if K = Length(Entry.FactKeys) then
      begin
        SetLength(Entry.FactKeys, K + 1);
        SetLength(Entry.FactValues, K + 1);
        Entry.FactKeys[K] := Key;
      end;
      Entry.FactValues[K] := Copy(Fact, Eq + 1, MaxInt);
    end;
end;

function TFTPClient.Mlsd(const Path: string; const Facts: TStringArray):
  TFTPMlsdArray;
var
  Cmd, Fact: string;
  Lines: TStringArray;
  I: Integer;
begin
  if Facts <> nil then
  begin
    { tell the server which facts are wanted }
    Cmd := 'OPTS MLST ';
    for Fact in Facts do
      Cmd := Cmd + Fact + ';';
    SendCmd(Cmd);
  end;
  Cmd := 'MLSD';
  if Path <> '' then
    Cmd := Cmd + ' ' + Path;
  Lines := RetrLinesAll(Cmd);
  Result := nil;
  SetLength(Result, Length(Lines));
  for I := 0 to High(Lines) do
    ParseMlsdLine(Lines[I], Result[I]);
end;

function TFTPClient.Rename(const FromName, ToName: string): string;
begin
  { the first half of the command }
  Result := SendCmd('RNFR ' + FromName);
  { the server has to ask for the second half }
  if Result[1] <> '3' then
    raise EFtpErrorReply.Create(Result);
  Result := VoidCmd('RNTO ' + ToName);
end;

function TFTPClient.Delete(const Filename: string): string;
begin
  Result := SendCmd('DELE ' + Filename);
  if (Copy(Result, 1, 3) <> '250') and (Copy(Result, 1, 3) <> '200') then
    raise EFtpErrorReply.Create(Result);
end;

function TFTPClient.Cwd(const Dirname: string): string;
var
  Name: string;
begin
  Name := Dirname;
  { there is a command for this, but not all servers know it }
  if Name = '..' then
    try
      Exit(VoidCmd('CDUP'));
    except
      on E: EFtpErrorPerm do
        { 500 means an unknown command, so try the usual way }
        if Copy(E.Message, 1, 3) <> '500' then
          raise;
    end
  else if Name = '' then
    Name := '.';  { does nothing, but could return error }
  Result := VoidCmd('CWD ' + Name);
end;

function TFTPClient.Size(const Filename: string; out ASize: Int64): Boolean;
var
  Resp: string;
begin
  { The SIZE command is defined in RFC-3659 }
  Resp := SendCmd('SIZE ' + Filename);
  ASize := 0;
  { other good answers do not tell a size }
  Result := Copy(Resp, 1, 3) = '213';
  if Result then
    ASize := IntOf(Trim(Copy(Resp, 4, MaxInt)));
end;

function TFTPClient.Mkd(const Dirname: string): string;
begin
  Result := VoidCmd('MKD ' + Dirname);
  { fix around non-compliant implementations such as IIS shipped with
    Windows server 2003 }
  if Copy(Result, 1, 3) <> '257' then
    Exit('');
  Result := FtpParse257(Result);
end;

function TFTPClient.Rmd(const Dirname: string): string;
begin
  Result := VoidCmd('RMD ' + Dirname);
end;

function TFTPClient.Pwd: string;
begin
  Result := VoidCmd('PWD');
  { as in Mkd }
  if Copy(Result, 1, 3) <> '257' then
    Exit('');
  Result := FtpParse257(Result);
end;

function TFTPClient.Quit: string;
begin
  Result := VoidCmd('QUIT');
  Close;
end;

{ ---- FTP_TLS ---- }

constructor TFTPTLSClient.Create(const AHost, User, Passwd,
  AcctName: string; AContext: TSSLContext; const ATimeout: Double;
  const Encoding: string);
begin
  { a context of its own, which does not check the certificate }
  if AContext = nil then
  begin
    FOwnContext := CreateUnverifiedContext;
    AContext := FOwnContext;
  end;
  FContext := AContext;
  inherited Create(AHost, User, Passwd, AcctName, ATimeout, Encoding);
end;

destructor TFTPTLSClient.Destroy;
begin
  inherited Destroy;
  { after the connection, which uses it }
  FOwnContext.Free;
end;

function TFTPTLSClient.PyClass: string;
begin
  Result := 'FTP_TLS';
end;

function TFTPTLSClient.Login(const User, Passwd, AcctName: string): string;
begin
  Result := Login(User, Passwd, AcctName, True);
end;

function TFTPTLSClient.Login(const User, Passwd, AcctName: string;
  Secure: Boolean): string;
begin
  { protect the name and the password as well }
  if Secure and not (FSock is TSSLSocket) then
    Auth;
  Result := inherited Login(User, Passwd, AcctName);
end;

function TFTPTLSClient.Auth: string;
var
  Wrapped: TPySocket;
begin
  if FSock is TSSLSocket then
    raise EPyValueError.Create('Already using TLS');
  { the context decides which word to use }
  if FContext.Protocol >= PROTOCOL_TLS then
    Result := VoidCmd('AUTH TLS')
  else
    Result := VoidCmd('AUTH SSL');
  Wrapped := FContext.WrapSocket(FSock, False, FHost);
  { what the old file has buffered was not sent under TLS, and goes }
  FreeAndNil(FFile);
  { the wrapper has taken over the connection }
  FSock.Free;
  FSock := Wrapped;
  FFile := FSock.MakeText('r', FEncoding);
end;

function TFTPTLSClient.Ccc: string;
begin
  if not (FSock is TSSLSocket) then
    raise EPyValueError.Create('not using TLS');
  Result := VoidCmd('CCC');
  { the same object, now without TLS }
  FSock := TSSLSocket(FSock).Unwrap;
end;

{ PROT defines whether or not the data channel is to be protected. Though
  RFC-2228 defines four possible protection levels, RFC-4217 only
  recommends two, Clear and Private. Clear (PROT C) means that no security
  is to be used on the data-channel, Private (PROT P) means that the
  data-channel should be protected by TLS. PBSZ command MUST still be
  issued, but must have a parameter of '0' to indicate that no buffering is
  taking place and the data connection should not be encapsulated. }
function TFTPTLSClient.ProtP: string;
begin
  VoidCmd('PBSZ 0');
  Result := VoidCmd('PROT P');
  FProtP := True;
end;

function TFTPTLSClient.ProtC: string;
begin
  Result := VoidCmd('PROT C');
  FProtP := False;
end;

function TFTPTLSClient.NTransferCmd(const Cmd, Rest: string;
  HasRest: Boolean; out ASize: Int64; out SizeKnown: Boolean): TPySocket;
var
  Plain: TPySocket;
begin
  Result := inherited NTransferCmd(Cmd, Rest, HasRest, ASize, SizeKnown);
  { the data goes without protection }
  if not FProtP then
    Exit;
  Plain := Result;
  try
    { the same context for the second connection }
    Result := FContext.WrapSocket(Plain, False, FHost);
  finally
    Plain.Free;
  end;
end;

{ TLS has no urgent data }
function TFTPTLSClient.Abort: string;
begin
  if FSock = nil then
    NoneHasNo('sendall');
  FSock.SendAllStr('ABOR'#13#10);
  Result := AbortReply;
end;

{ ---- answers ---- }

var
  Re150: TRePattern = nil;
  Re227: TRePattern = nil;

function FtpParse150(const Resp: string; out ASize: Int64): Boolean;
var
  M: TReMatch;
begin
  ASize := 0;
  if Copy(Resp, 1, 3) <> '150' then
    raise EFtpErrorReply.Create(Resp);
  { made once and kept for the next answer }
  if Re150 = nil then
    Re150 := TRePattern.Create('150 .* \((\d+) bytes\)',
      RE_IGNORECASE or RE_ASCII);
  M := Re150.Match(Resp);
  { some servers do not tell the size }
  Result := M <> nil;
  if Result then
    try
      ASize := IntOf(M.Group(1));
    finally
      M.Free;
    end;
end;

procedure FtpParse227(const Resp: string; out Host: string;
  out Port: Integer);
var
  M: TReMatch;
begin
  Host := '';
  Port := 0;
  if Copy(Resp, 1, 3) <> '227' then
    raise EFtpErrorReply.Create(Resp);
  { made once and kept for the next answer }
  if Re227 = nil then
    Re227 := TRePattern.Create('(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)',
      RE_ASCII);
  { the numbers may stand anywhere in the text }
  M := Re227.Search(Resp);
  if M = nil then
    raise EFtpErrorProto.Create(Resp);
  try
    Host := M.Group(1) + '.' + M.Group(2) + '.' + M.Group(3) + '.' +
      M.Group(4);
    { the port comes as two bytes }
    Port := PortOf(Int64(PortOf(IntOf(M.Group(5)))) * 256 +
      PortOf(IntOf(M.Group(6))));
  finally
    M.Free;
  end;
end;

procedure FtpParse229(const Resp, PeerHost: string; out Host: string;
  out Port: Integer);
var
  Left, Right, I, Start, Stop: Integer;
  Inner, Delim, Fourth: string;
begin
  Host := '';
  Port := 0;
  if Copy(Resp, 1, 3) <> '229' then
    raise EFtpErrorReply.Create(Resp);
  Left := Pos('(', Resp);
  if Left = 0 then
    raise EFtpErrorProto.Create(Resp);
  Right := Pos(')', Resp, Left + 1);
  { should contain '(|||port|)' }
  if Right <= Left + 1 then
    raise EFtpErrorProto.Create(Resp);
  Inner := Copy(Resp, Left + 1, Right - Left - 1);
  { the first character, in UTF-8 }
  Delim := Inner[1];
  while (Length(Delim) < Length(Inner)) and
    (Ord(Inner[Length(Delim) + 1]) and $C0 = $80) do
    Delim := Delim + Inner[Length(Delim) + 1];
  { the same character has to stand at the end }
  if Copy(Inner, Length(Inner) - Length(Delim) + 1, MaxInt) <> Delim then
    raise EFtpErrorProto.Create(Resp);
  { the fourth of five parts }
  Start := 1;
  Fourth := '';
  for I := 0 to 4 do
  begin
    { the sign added at the end closes the last part }
    Stop := Pos(Delim, Inner + Delim, Start);
    if Stop = 0 then
      raise EFtpErrorProto.Create(Resp);
    if I = 3 then
      Fourth := Copy(Inner, Start, Stop - Start);
    Start := Stop + Length(Delim);
  end;
  { there are more than five parts }
  if Start <= Length(Inner) + 1 then
    raise EFtpErrorProto.Create(Resp);
  Host := PeerHost;
  Port := PortOf(IntOf(Fourth));
end;

function FtpParse257(const Resp: string): string;
var
  I: Integer;
begin
  Result := '';
  if Copy(Resp, 1, 3) <> '257' then
    raise EFtpErrorReply.Create(Resp);
  if Copy(Resp, 4, 2) <> ' "' then
    Exit;  { Not compliant to RFC 959, but UNIX ftpd does this }
  I := 6;
  while I <= Length(Resp) do
  begin
    if Resp[I] = '"' then
    begin
      Inc(I);
      { two quotes stand for one, a single one ends the name }
      if Copy(Resp, I, 1) <> '"' then
        Break;
    end;
    Result := Result + Resp[I];
    Inc(I);
  end;
end;

procedure FtpCopy(Source: TFTPClient; const SourceName: string;
  Target: TFTPClient; const TargetName, TypeCode: string);

  procedure Start(Client: TFTPClient; const Cmd: string);
  var
    Code: string;
  begin
    Code := Copy(Client.SendCmd(Cmd), 1, 3);
    if (Code <> '125') and (Code <> '150') then
      raise EFtpErrorProto.Create('');  { RFC 959 }
  end;

var
  Name, Untrusted, SourceHost: string;
  SourcePort: Integer;
begin
  Name := TargetName;
  { the same name on the other server }
  if Name = '' then
    Name := SourceName;
  { both have to send the data in the same form }
  Source.VoidCmd('TYPE ' + TypeCode);
  Target.VoidCmd('TYPE ' + TypeCode);
  { Don't trust the IPv4 address the source server advertises in its PASV
    reply: a malicious source could otherwise point the target's data
    connection at an arbitrary host. TrustPasvIPv4 of the source allows
    it, as in MakePasv. }
  { the source waits for a connection }
  FtpParse227(Source.SendCmd('PASV'), Untrusted, SourcePort);
  if Source.TrustPasvIPv4 then
    SourceHost := Untrusted
  else
    SourceHost := Source.PeerHost;
  { and the target makes it }
  Target.SendPort(SourceHost, SourcePort);
  { RFC 959: the user must "listen" [...] BEFORE sending the transfer
    request. So: STOR before RETR, because here the target is a "user". }
  Start(Target, 'STOR ' + Name);
  Start(Source, 'RETR ' + SourceName);
  { both tell when the transfer has ended }
  Source.VoidResp;
  Target.VoidResp;
end;

initialization
  TFTPClient.DefaultPort := FTP_PORT;

finalization
  Re150.Free;
  Re227.Free;
end.
