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
  - The audit events and the program test() are not there. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, SocketX, Ssl;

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
  Result := (E is EFtpError) or (E is EPyOSError) or (E is EPyEOFError);
end;

{ len() of a str }
function CharLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

procedure NoneHasNo(const Attribute: string);
begin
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
  if (N > High(Integer)) or (N < Low(Integer)) then
    raise EPyOverflowError.Create('int too large for Integer');
  Result := N;
end;

{ ---- the connection ---- }

function TFTPDataConnector.ConnectPassive(const Host: string;
  Port: Integer): TStream;
begin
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
  FSourceAddress := NoAddr;
  FFamily := -1;
end;

constructor TFTPClient.Create(const AHost, User, Passwd, AcctName: string;
  const ATimeout: Double; const Encoding: string);
begin
  inherited Create;
  Init(Encoding);
  FTimeout := ATimeout;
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
  FConnector := Connector;
  FFamily := AF_INET;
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
  if FSock = nil then
    Exit;
  try
    try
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
  NewSock := CreateConnectionFrom(FHost, FPort, FSourceAddress, FTimeout);
  Close;
  FSock := NewSock;
  FFamily := FSock.Family;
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
  if (FSock = nil) or (FSock is TStreamSocket) then
    Result := FPeerHost
  else
    Result := FSock.GetPeerName.Host;
end;

procedure TFTPClient.NeedFamily;
begin
  if FFamily = -1 then
    raise EPyAttributeError.Create('''' + PyClass +
      ''' object has no attribute ''af''');
end;

{ ---- lines ---- }

procedure TFTPClient.Debug(const Line: string);
begin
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
  Start := Copy(S, 1, 5);
  if (Start = 'pass ') or (Start = 'PASS ') then
  begin
    Last := Length(S);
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
    NoneHasNo('sendall');
  FSock.SendAll(CodecEncodeText(Line, FEncoding));
end;

procedure TFTPClient.PutLine(const Line: string);
begin
  if (Pos(#13, Line) > 0) or (Pos(#10, Line) > 0) then
    raise EPyValueError.Create(
      'an illegal newline character should not be contained');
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
  Result := FFile.ReadLine(FMaxLine + 1);
  if CharLen(Result) > FMaxLine then
    raise EFtpError.CreateFmt('got more than %d bytes', [FMaxLine]);
  if FDebugging > 1 then
    Debug('*get* ' + Sanitize(Result));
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
  if Copy(Result, 4, 1) <> '-' then
    Exit;
  Code := Copy(Result, 1, 3);
  repeat
    Next := GetLine;
    Result := Result + #10 + Next;
  until (Copy(Next, 1, 3) = Code) and (Copy(Next, 4, 1) <> '-');
end;

function TFTPClient.GetResp: string;
begin
  Result := GetMultiLine;
  if FDebugging <> 0 then
    Debug('*resp* ' + Sanitize(Result));
  FLastResp := Copy(Result, 1, 3);
  case Copy(Result, 1, 1) of
    '1', '2', '3': ;
    '4': raise EFtpErrorTemp.Create(Result);
    '5': raise EFtpErrorPerm.Create(Result);
  else
    raise EFtpErrorProto.Create(Result);
  end;
end;

function TFTPClient.VoidResp: string;
begin
  Result := GetResp;
  if Result[1] <> '2' then
    raise EFtpErrorReply.Create(Result);
end;

function TFTPClient.AbortReply: string;
var
  Code: string;
begin
  Result := GetMultiLine;
  Code := Copy(Result, 1, 3);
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
  Result := VoidCmd(Format('PORT %s,%d,%d',
    [StringReplace(AHost, '.', ',', [rfReplaceAll]), APort div 256,
    APort mod 256]));
end;

function TFTPClient.SendEprt(const AHost: string; APort: Integer): string;
var
  Af: Integer;
begin
  NeedFamily;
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
  if FTimeout <> TimeoutDefault then
    Sock.SetTimeout(FTimeout);
end;

function TFTPClient.MakePort: TPySocket;
var
  APort: Integer;
  AHost: string;
begin
  if FConnector <> nil then
    Exit(TStreamSocket.Create(FConnector.BeginActive(Self)));
  NeedFamily;
  if FFamily = AF_INET6 then
    Result := CreateServer(Inet6Addr('', 0), FFamily, 1)
  else
    Result := CreateServer(InetAddr('', 0), FFamily, 1);
  try
    APort := Result.GetSockName.Port;
    if FSock = nil then
      NoneHasNo('getsockname');
    AHost := FSock.GetSockName.Host;
    if FFamily = AF_INET then
      SendPort(AHost, APort)
    else
      SendEprt(AHost, APort);
    SetSocketTimeout(Result);
  except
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
    FtpParse227(SendCmd('PASV'), Untrusted, APort);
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
      Result.Free;
      raise;
    end;
  end
  else
  begin
    Listener := MakePort;
    try
      Resp := Start;
      if FConnector <> nil then
        Result := TStreamSocket.Create(
          FConnector.AcceptActive(TStreamSocket(Listener).Stream))
      else
      begin
        Result := Listener.Accept;
        SetSocketTimeout(Result);
      end;
    finally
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
  if Result[1] = '3' then
    Result := SendCmd('PASS ' + Word);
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
  VoidCmd('TYPE I');
  Conn := TransferCmd(Cmd, Rest, HasRest);
  try
    Data := Conn.Recv(BlockSize);
    while Data <> nil do
    begin
      Callback(Data);
      Data := Conn.Recv(BlockSize);
    end;
    EndTls(Conn);
  finally
    Conn.Free;
  end;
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
      if Line = '' then
        Break;
      if Line[Length(Line)] = #10 then
        SetLength(Line, Length(Line) - 1);
      if Assigned(Callback) then
        Callback(Line)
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
  VoidCmd('TYPE I');
  Conn := TransferCmd(Cmd, Rest, HasRest);
  try
    Data := Fp.Read(BlockSize);
    while Data <> nil do
    begin
      Conn.SendAll(Data);
      if Assigned(Callback) then
        Callback(Data);
      Data := Fp.Read(BlockSize);
    end;
    EndTls(Conn);
  finally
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
      if Len = 0 then
        Break;
      if (Len < 2) or (Data[Len - 2] <> 13) or (Data[Len - 1] <> 10) then
      begin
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
  Entry.Name := '';
  Entry.FactKeys := nil;
  Entry.FactValues := nil;
  Last := Length(Line);
  while (Last > 0) and (Line[Last] in [#13, #10]) do
    Dec(Last);
  Facts := Copy(Line, 1, Last);
  Space := Pos(' ', Facts);
  if Space > 0 then
  begin
    Entry.Name := Copy(Facts, Space + 1, MaxInt);
    SetLength(Facts, Space - 1);
  end;
  { without its last character, which should be a semicolon }
  Last := Length(Facts);
  while (Last > 0) and (Ord(Facts[Last]) and $C0 = $80) do
    Dec(Last);
  Facts := Copy(Facts, 1, Last - 1) + ';';
  Start := 1;
  for I := 1 to Length(Facts) do
    if Facts[I] = ';' then
    begin
      Fact := Copy(Facts, Start, I - Start);
      Start := I + 1;
      Eq := Pos('=', Fact + '=');
      Key := LowerCase(Copy(Fact, 1, Eq - 1));
      K := 0;
      while (K < Length(Entry.FactKeys)) and (Entry.FactKeys[K] <> Key) do
        Inc(K);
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
  Result := SendCmd('RNFR ' + FromName);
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
  if Name = '..' then
    try
      Exit(VoidCmd('CDUP'));
    except
      on E: EFtpErrorPerm do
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
  if FContext.Protocol >= PROTOCOL_TLS then
    Result := VoidCmd('AUTH TLS')
  else
    Result := VoidCmd('AUTH SSL');
  Wrapped := FContext.WrapSocket(FSock, False, FHost);
  { what the old file has buffered was not sent under TLS, and goes }
  FreeAndNil(FFile);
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
  if not FProtP then
    Exit;
  Plain := Result;
  try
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
  if Re150 = nil then
    Re150 := TRePattern.Create('150 .* \((\d+) bytes\)',
      RE_IGNORECASE or RE_ASCII);
  M := Re150.Match(Resp);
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
  if Re227 = nil then
    Re227 := TRePattern.Create('(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)',
      RE_ASCII);
  M := Re227.Search(Resp);
  if M = nil then
    raise EFtpErrorProto.Create(Resp);
  try
    Host := M.Group(1) + '.' + M.Group(2) + '.' + M.Group(3) + '.' +
      M.Group(4);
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
  if Copy(Inner, Length(Inner) - Length(Delim) + 1, MaxInt) <> Delim then
    raise EFtpErrorProto.Create(Resp);
  { the fourth of five parts }
  Start := 1;
  Fourth := '';
  for I := 0 to 4 do
  begin
    Stop := Pos(Delim, Inner + Delim, Start);
    if Stop = 0 then
      raise EFtpErrorProto.Create(Resp);
    if I = 3 then
      Fourth := Copy(Inner, Start, Stop - Start);
    Start := Stop + Length(Delim);
  end;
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
  if Name = '' then
    Name := SourceName;
  Source.VoidCmd('TYPE ' + TypeCode);
  Target.VoidCmd('TYPE ' + TypeCode);
  { Don't trust the IPv4 address the source server advertises in its PASV
    reply: a malicious source could otherwise point the target's data
    connection at an arbitrary host. TrustPasvIPv4 of the source allows
    it, as in MakePasv. }
  FtpParse227(Source.SendCmd('PASV'), Untrusted, SourcePort);
  if Source.TrustPasvIPv4 then
    SourceHost := Untrusted
  else
    SourceHost := Source.PeerHost;
  Target.SendPort(SourceHost, SourcePort);
  { RFC 959: the user must "listen" [...] BEFORE sending the transfer
    request. So: STOR before RETR, because here the target is a "user". }
  Start(Target, 'STOR ' + Name);
  Start(Source, 'RETR ' + SourceName);
  Source.VoidResp;
  Target.VoidResp;
end;

initialization
  TFTPClient.DefaultPort := FTP_PORT;

finalization
  Re150.Free;
  Re227.Free;
end.
