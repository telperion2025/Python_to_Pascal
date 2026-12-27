unit Imaplib;

{ Imaplib - Free Pascal port of Python's imaplib module.

  Translated from CPython 3.12 Lib/imaplib.py: the IMAP4rev1 client over
  a socket, IMAP4_SSL and STARTTLS over the Ssl unit.

  Adaptations:
  - IMAP4(host, port, timeout) is TIMAP4Client.Create with the same
    arguments in the same order. As in Python it connects, reads the
    greeting and asks for the capabilities. IMAP4_SSL is TIMAP4SSLClient.
    A further argument sets the prefix of the tags, which is random
    otherwise.
  - Create(Stream) talks over any TStream instead, which the client then
    owns. IMAP4_stream(command) is TIMAP4StreamClient. Open, Read,
    ReadLine, Send and Shutdown can be overridden as in Python.
  - A result (typ, data) is a TImapResult. An item of data is bytes, a
    tuple of an envelope and a literal, None, or for GetQuotaRoot a list;
    bytes are strings as they came.
  - An empty string stands for None as mailbox, flags and date of Append,
    and as charset. Arguments are text, never bytes.
  - close, copy, create, delete, list, namespace and thread are CloseCmd,
    CopyCmd, CreateMailbox, DeleteMailbox, ListCmd, NamespaceCmd and
    ThreadCmd. The attribute literal is set with SetLiteral.
  - The authobject of Authenticate is a method pointer. It sets Abort to
    answer None.
  - Xatom adds its command to this client, not to the table of all.
  - The date of Append is text; Time2Internaldate makes it from seconds
    since the epoch, and Time2InternaldateParts from the parts of a time
    and its offset, in the place of a tuple or an aware datetime.
  - __exit__ is CloseWithLogout. The module variable Debug is
    ImapDefaultDebug.
  - What the debug levels print goes to OnDebug, or to the standard error
    stream without one.
  - Text and bytes are the same in the audit events. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl, Subprocess;

type
  { IMAP4.error: logical errors - debug required }
  EIMAP4Error = class(EPyError)
  public
    function PyName: string; override;
  end;
  { IMAP4.abort: service errors - close and retry }
  EIMAP4Abort = class(EIMAP4Error)
  public
    function PyName: string; override;
  end;
  { IMAP4.readonly: mailbox status changed to READ-ONLY }
  EIMAP4ReadOnly = class(EIMAP4Abort)
  public
    function PyName: string; override;
  end;

const
  IMAP4_PORT = 143;
  IMAP4_SSL_PORT = 993;
  { _MAXLINE }
  ImapMaxLine = 1000000;

type
  TImapData = record
    IsNone: Boolean;
    IsTuple: Boolean;
    IsList: Boolean;
    Text: string;              { the bytes, or the first part of a tuple }
    Literal: string;           { the second part }
    SubList: array of TImapData;
  end;
  TImapDataArray = array of TImapData;

  TImapResult = record
    Typ: string;
    Data: TImapDataArray;
  end;

  { time.struct_time }
  TImapDateParts = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
    WeekDay: Integer;          { Monday is 0 }
    YearDay: Integer;          { from 1 }
    IsDst: Integer;
  end;

  { gets the decoded challenge and gives the response; Abort = True sends
    '*' instead }
  TImapAuthMethod = procedure(const Challenge: string;
    out Response: string; out Abort: Boolean) of object;

  TImapDebugEvent = procedure(const Line: string) of object;

  { imaplib.IMAP4 }
  TIMAP4Client = class
  private type
    TTagged = record
      Tag: string;
      Done: Boolean;
      Answer: TImapResult;
    end;
    TUntagged = record
      Typ: string;
      Data: TImapDataArray;
    end;
    TExtension = record
      Name, State: string;
    end;
    TLogged = record
      Used: Boolean;
      Line: string;
      Time: TDateTime;
    end;
    TLiteralKind = (lkNone, lkBytes, lkAuthenticator);
    { groups of a match: a text, or None }
    TGroup = record
      Found: Boolean;
      Text: string;
    end;
  private
    FHost: string;
    FPort: Integer;
    FSock: TPySocket;
    FFile: TBinaryIOBase;
    FOwnContext: TSSLContext;
    FDebug: Integer;
    FOnDebug: TImapDebugEvent;
    FState, FWelcome: string;
    FTagPre: string;
    FTagNum: Integer;
    FProtocolVersion: string;
    FCapabilities: TStringArray;
    FUtf8Enabled, FIsReadonly, FTlsEstablished: Boolean;
    FEncoding: string;
    FContinuation: string;
    FUser, FPassword: string;
    FTagged: array of TTagged;
    FUntagged: array of TUntagged;
    FExtensions: array of TExtension;
    FLiteralKind: TLiteralKind;
    FLiteral: string;
    FAuthObject: TImapAuthMethod;
    FLogged: array[0..9] of TLogged;
    FLogIndex: Integer;
    procedure Init(const TagPrefix: string);
    procedure InitConnection;
    procedure Mesg(const S: string; const Time: TDateTime);
    procedure Mesg(const S: string);
    procedure Log(const S: string);
    procedure DumpUntagged;
    procedure LogMatch(const Pattern: string;
      const Groups: array of TGroup);
    function MatchTagged(const S: string; out Tag, Typ, Data: string):
      Boolean;
    function MatchUntagged(const S: string; Status: Boolean;
      out Number, Typ: string; out Data: TGroup): Boolean;
    function MatchContinuation(const S: string): Boolean;
    function MatchLiteral(const S: string; out Size: Int64): Boolean;
    function MatchResponseCode(const S: string; out Typ, Data: string):
      Boolean;
    function UntaggedIndex(const Typ: string): Integer;
    procedure DropUntagged(Index: Integer);
    procedure AppendUntagged(const Typ: string; const Item: TImapData);
    function TaggedIndex(const Tag: string): Integer;
    procedure CheckBye;
    function StatesOf(const Name: string): string;
    procedure CheckState(const Name: string);
    function Encoded(const S: string): string;
    function Authenticated(const Challenge: string): string;
    function NewTag: string;
    procedure SendOrAbort(const Data: string);
    { False for a continuation response }
    function GetResponse(out Line: string): Boolean;
    function GetLine: string;
    function GetTaggedResponse(const Tag: string; ExpectBye: Boolean):
      TImapResult;
    procedure ReadCapabilities;
    function Command(const Name: string; const Args: array of string):
      string;
    function CommandComplete(const Name, Tag: string): TImapResult;
    function SimpleCommand(const Name: string;
      const Args: array of string): TImapResult;
    function UntaggedResponse(const Typ: string;
      const Dat: TImapDataArray; const Name: string): TImapResult;
    { SimpleCommand and UntaggedResponse for it }
    function UntaggedCommand(const Name: string;
      const Args: array of string; const Answer: string): TImapResult;
    procedure CramMd5Auth(const Challenge: string; out Response: string;
      out Abort: Boolean);
  protected
    { _create_socket }
    function CreateSocket(const Timeout: Double): TPySocket; virtual;
    procedure Open(const AHost: string; APort: Integer;
      const Timeout: Double); virtual;
    function Read(Size: Int64): string; virtual;
    function ReadLine: string; virtual;
    procedure Send(const Data: string); virtual;
  public
    { the empty host is localhost }
    constructor Create(const AHost: string = '';
      APort: Integer = IMAP4_PORT; const Timeout: Double = TimeoutDefault;
      const TagPrefix: string = '');
    { FPC addition; see the header }
    constructor Create(Stream: TStream; const TagPrefix: string = '');
    { closes the connection, without LOGOUT }
    destructor Destroy; override;
    procedure Shutdown; virtual;
    { __exit__ }
    procedure CloseWithLogout;
    function GetCapabilities: TStringArray;
    procedure SetDebuglevel(Level: Integer);
    { prints the last ten interactions }
    procedure PrintLog;
    { a literal argument for the next command }
    procedure SetLiteral(const Data: string);
    function Recent: TImapResult;
    function Response(const Code: string): TImapResult;
    function Append(const Mailbox, Flags, DateTimeStr, Message: string):
      TImapResult;
    function Authenticate(const Mechanism: string;
      AuthObject: TImapAuthMethod): TImapResult;
    function Capability: TImapResult;
    function Check: TImapResult;
    function CloseCmd: TImapResult;
    function CopyCmd(const MessageSet, NewMailbox: string): TImapResult;
    function CreateMailbox(const Mailbox: string): TImapResult;
    function DeleteMailbox(const Mailbox: string): TImapResult;
    function DeleteAcl(const Mailbox, Who: string): TImapResult;
    function Enable(const CapabilityName: string): TImapResult;
    function Expunge: TImapResult;
    function Fetch(const MessageSet, MessageParts: string): TImapResult;
    function GetAcl(const Mailbox: string): TImapResult;
    function GetAnnotation(const Mailbox, Entry, Attribute: string):
      TImapResult;
    function GetQuota(const Root: string): TImapResult;
    function GetQuotaRoot(const Mailbox: string): TImapResult;
    function ListCmd(const Directory: string = '""';
      const Pattern: string = '*'): TImapResult;
    function Login(const User, Password: string): TImapResult;
    function LoginCramMd5(const User, Password: string): TImapResult;
    function Logout: TImapResult;
    function Lsub(const Directory: string = '""';
      const Pattern: string = '*'): TImapResult;
    function MyRights(const Mailbox: string): TImapResult;
    function NamespaceCmd: TImapResult;
    function Noop: TImapResult;
    function Partial(const MessageNum, MessagePart, Start, Count: string):
      TImapResult;
    function ProxyAuth(const User: string): TImapResult;
    function Rename(const OldMailbox, NewMailbox: string): TImapResult;
    function Search(const Charset: string; const Criteria: array of string):
      TImapResult;
    function Select(const Mailbox: string = 'INBOX';
      Readonly: Boolean = False): TImapResult;
    function SetAcl(const Mailbox, Who, What: string): TImapResult;
    function SetAnnotation(const Args: array of string): TImapResult;
    function SetQuota(const Root, Limits: string): TImapResult;
    function Sort(const SortCriteria, Charset: string;
      const SearchCriteria: array of string): TImapResult;
    { Context nil: one that verifies nothing. A given context stays the
      caller's and must outlive the client. }
    function StartTls(Context: TSSLContext = nil): TImapResult;
    function Status(const Mailbox, Names: string): TImapResult;
    function Store(const MessageSet, CommandName, Flags: string):
      TImapResult;
    function Subscribe(const Mailbox: string): TImapResult;
    function ThreadCmd(const Algorithm, Charset: string;
      const Criteria: array of string): TImapResult;
    function Uid(const CommandName: string; const Args: array of string):
      TImapResult;
    function Unsubscribe(const Mailbox: string): TImapResult;
    function Unselect: TImapResult;
    function Xatom(const Name: string; const Args: array of string):
      TImapResult;
    property Host: string read FHost;
    property Port: Integer read FPort;
    property Sock: TPySocket read FSock;
    property Welcome: string read FWelcome;
    { the state attribute }
    property StateName: string read FState;
    property ProtocolVersion: string read FProtocolVersion;
    property CapabilitiesList: TStringArray read FCapabilities;
    property Utf8Enabled: Boolean read FUtf8Enabled;
    property IsReadonly: Boolean read FIsReadonly;
    property OnDebug: TImapDebugEvent read FOnDebug write FOnDebug;
  end;

  { imaplib.IMAP4_SSL }
  TIMAP4SSLClient = class(TIMAP4Client)
  private
    FContext: TSSLContext;
  protected
    function CreateSocket(const Timeout: Double): TPySocket; override;
  public
    { AContext as for StartTls }
    constructor Create(const AHost: string = '';
      APort: Integer = IMAP4_SSL_PORT; AContext: TSSLContext = nil;
      const Timeout: Double = TimeoutDefault; const TagPrefix: string = '');
    property Context: TSSLContext read FContext;
  end;

  { imaplib.IMAP4_stream: talks to a command, which the shell runs }
  TIMAP4StreamClient = class(TIMAP4Client)
  private
    FCommand: string;
    FProcess: TPopen;
  protected
    procedure Open(const AHost: string; APort: Integer;
      const Timeout: Double); override;
    function Read(Size: Int64): string; override;
    function ReadLine: string; override;
    procedure Send(const Data: string); override;
  public
    constructor Create(const ACommand: string; const TagPrefix: string = '');
    destructor Destroy; override;
    { closes the pipes and waits for the command }
    procedure Shutdown; override;
    property Process: TPopen read FProcess;
  end;

var
  { the debug level of new clients }
  ImapDefaultDebug: Integer = 0;
  { the OnDebug of new clients, for what their constructor prints }
  ImapDefaultOnDebug: TImapDebugEvent = nil;

function ImapDataStr(const S: string): TImapData;
function ImapDataTuple(const Header, Literal: string): TImapData;
function ImapDataNone: TImapData;
function ImapDataList(const Items: TImapDataArray): TImapData;
{ repr() of the list Data }
function ImapDataRepr(const Data: TImapDataArray): string;
function Int2AP(Num: Int64): string;
function ParseFlags(const Resp: string): TStringArray;
{ text in double quotes is assumed to be in the correct format already }
function Time2Internaldate(const DateTimeStr: string): string; overload;
{ seconds since the epoch }
function Time2Internaldate(const Seconds: Double): string; overload;
function Time2InternaldateParts(Y, Mo, D, H, Mi, S: Integer;
  OffsetSeconds: Integer): string;
{ False for None }
function Internaldate2Tuple(const Resp: string;
  out Parts: TImapDateParts): Boolean;

implementation

uses
  Math, Codecs, HashLib, Binascii, StringX;

const
  CRLF = #13#10;
  { an argument that is None }
  { a character that no real argument has }
  NoneArg = #0'None';
  AllowedVersions: array[0..1] of string = ('IMAP4REV1', 'IMAP4');
  Months: array[1..12] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
  Digits = ['0'..'9'];
  UpperOrDash = ['A'..'Z', '-'];
  Whitespace = [' ', #9, #10, #11, #12, #13];
  { the patterns, for the debug output }
  ContinuationPattern = '\+( (?P<data>.*))?';
  LiteralPattern = '.*{(?P<size>\d+)}$';
  ResponseCodePattern = '\[(?P<type>[A-Z-]+)( (?P<data>.*))?\]';
  UntaggedPattern = '\* (?P<type>[A-Z-]+)( (?P<data>.*))?';
  StatusPattern =
    '\* (?P<data>\d+) (?P<type>[A-Z-]+)( (?P<data2>.*))?';

function EIMAP4Error.PyName: string;
begin
  Result := 'error';
end;

function EIMAP4Abort.PyName: string;
begin
  Result := 'abort';
end;

function EIMAP4ReadOnly.PyName: string;
begin
  Result := 'readonly';
end;

{ ---- data ---- }

function ImapDataStr(const S: string): TImapData;
begin
  Result.IsNone := False;
  Result.IsTuple := False;
  Result.IsList := False;
  { a new text clears all other fields }
  Result.Text := S;
  Result.Literal := '';
  Result.SubList := nil;
end;

function ImapDataTuple(const Header, Literal: string): TImapData;
begin
  Result := ImapDataStr(Header);
  Result.IsTuple := True;
  Result.Literal := Literal;
end;

function ImapDataNone: TImapData;
begin
  Result := ImapDataStr('');
  Result.IsNone := True;
end;

function ImapDataList(const Items: TImapDataArray): TImapData;
begin
  Result := ImapDataStr('');
  Result.IsList := True;
  Result.SubList := Items;
end;

function ItemRepr(const Item: TImapData): string;
begin
  if Item.IsNone then
    Result := 'None'
  else if Item.IsList then
    Result := ImapDataRepr(Item.SubList)
  else if Item.IsTuple then
    Result := '(' + PythonReprBytes(Item.Text) + ', ' +
      PythonReprBytes(Item.Literal) + ')'
  else
    Result := PythonReprBytes(Item.Text);
end;

function ImapDataRepr(const Data: TImapDataArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Data) do
  begin
    { as Python shows the list }
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ItemRepr(Data[I]);
  end;
  Result := Result + ']';
end;

function OneItem(const Item: TImapData): TImapDataArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Item;
end;

{ [None] }
function NoData: TImapDataArray;
begin
  Result := OneItem(ImapDataNone);
end;

{ bool(data[-1]) }
function LastIsTrue(const Data: TImapDataArray): Boolean;
begin
  { only the last item counts }
  with Data[High(Data)] do
    Result := IsTuple or IsList or (not IsNone and (Text <> ''));
end;

function StrOf(const Data: TByteArray): string;
begin
  Result := '';
  SetString(Result, PAnsiChar(Data), Length(Data));
end;

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Contains(const A: TStringArray; const S: string): Boolean;
var
  Item: string;
begin
  for Item in A do
    if Item = S then
      Exit(True);
  Result := False;
end;

{ S in parentheses, if it has none }
function Parenthesized(const S: string): string;
begin
  { Python looks at the first character, so an empty text fails }
  if S = '' then
    raise EPyIndexError.Create('string index out of range');
  if (S[1] = '(') and (S[Length(S)] = ')') then
    Result := S
  else
    Result := '(' + S + ')';
end;

function Quote(const S: string): string;
begin
  { the backslash first, or the new ones would be doubled }
  Result := StringReplace(S, '\', '\\', [rfReplaceAll]);
  Result := '"' + StringReplace(Result, '"', '\"', [rfReplaceAll]) + '"';
end;

{ every line end of S as CRLF }
function MapCRLF(const S: string): string;
begin
  Result := AdjustLineBreaks(S, tlbsCRLF);
end;

{ ---- the connection ---- }

procedure TIMAP4Client.Init(const TagPrefix: string);
begin
  FDebug := ImapDefaultDebug;
  FOnDebug := ImapDefaultOnDebug;
  { the state before the login, too }
  FState := 'LOGOUT';
  FEncoding := 'ascii';
  FTagPre := TagPrefix;
end;

constructor TIMAP4Client.Create(const AHost: string; APort: Integer;
  const Timeout: Double; const TagPrefix: string);
begin
  inherited Create;
  Init(TagPrefix);
  { open the line, then read the welcome }
  Open(AHost, APort, Timeout);
  InitConnection;
end;

constructor TIMAP4Client.Create(Stream: TStream; const TagPrefix: string);
begin
  inherited Create;
  Init(TagPrefix);
  { any stream can stand for the network, as in the tests }
  FSock := TStreamSocket.Create(Stream);
  FFile := FSock.MakeBinary('rb');
  InitConnection;
end;

destructor TIMAP4Client.Destroy;
begin
  { it may not have been closed yet }
  if (FSock <> nil) and not FSock.Closed then
    try
      Shutdown;
    except
      on E: EPyOSError do
        { a destructor does not raise };
    end;
  { the file reads from the socket, so it goes first }
  FFile.Free;
  FSock.Free;
  FOwnContext.Free;
  inherited Destroy;
end;

{ _connect }
procedure TIMAP4Client.InitConnection;
var
  Version: string;
  I: Integer;
begin
  { a unique tag for this session }
  if FTagPre = '' then
  begin
    { a number from 4096 on always has four letters }
    Randomize;
    FTagPre := Int2AP(4096 + Random(65536 - 4096));
  end;
  if FDebug >= 1 then
  begin
    Mesg('imaplib version 2.58');
    Mesg('new IMAP4 connection, tag=' + PythonReprBytes(FTagPre));
  end;
  { the welcome message, then the CAPABILITY response }
  if GetResponse(FWelcome) then
    Version := PythonReprBytes(FWelcome)
  else
    Version := 'None';
  { the server knows the user already }
  if UntaggedIndex('PREAUTH') >= 0 then
    FState := 'AUTH'
  else if UntaggedIndex('OK') >= 0 then
    FState := 'NONAUTH'
  else
    raise EIMAP4Error.Create(Version);
  ReadCapabilities;
  if FDebug >= 3 then
  begin
    Version := '';
    for I := 0 to High(FCapabilities) do
    begin
      if I > 0 then
        Version := Version + ', ';
      Version := Version + PythonReprStr(FCapabilities[I]);
    end;
    { Python shows a tuple of one with a comma }
    if Length(FCapabilities) = 1 then
      Version := Version + ',';
    Mesg('CAPABILITIES: (' + Version + ')');
  end;
  for Version in AllowedVersions do
    { the newest version that both know }
    if Contains(FCapabilities, Version) then
    begin
      FProtocolVersion := Version;
      Exit;
    end;
  raise EIMAP4Error.Create('server not IMAP4 compliant');
end;

procedure TIMAP4Client.CloseWithLogout;
begin
  { nothing to do }
  if FState = 'LOGOUT' then
    Exit;
  try
    Logout;
  except
    on E: EPyOSError do
      { closed anyway };
  end;
end;

function TIMAP4Client.CreateSocket(const Timeout: Double): TPySocket;
var
  Name: string;
begin
  { 0 would mean not to wait at all }
  if Timeout = 0 then
    raise EPyValueError.Create(
      'Non-blocking socket (timeout=0) is not supported');
  PyAudit.AuditEvent('imaplib.open', [Self, FHost, FPort]);
  { Python gives getaddrinfo() None for an empty host, the loopback
    addresses }
  Name := FHost;
  if Name = '' then
    Name := 'localhost';
  if Timeout = TimeoutNone then
    Result := CreateConnection(Name, FPort)
  else
    Result := CreateConnection(Name, FPort, Timeout);
end;

procedure TIMAP4Client.Open(const AHost: string; APort: Integer;
  const Timeout: Double);
begin
  FHost := AHost;
  FPort := APort;
  FSock := CreateSocket(Timeout);
  FFile := FSock.MakeBinary('rb');
end;

function TIMAP4Client.Read(Size: Int64): string;
const
  { data larger than this is read in chunks, to prevent extreme
    overallocation }
  SafeBufSize = 1 shl 20;
var
  Data: TByteArray;
  Count: Int64;
begin
  Result := '';
  Count := 0;
  { one read may give less than asked for }
  repeat
    Data := FFile.Read(Min(Size - Count, SafeBufSize));
    if Data = nil then
      Break;
    SetLength(Result, Count + Length(Data));
    Move(Data[0], Result[Count + 1], Length(Data));
    Inc(Count, Length(Data));
  until Count >= Size;
end;

function TIMAP4Client.ReadLine: string;
begin
  { one byte more than allowed shows that the line is too long }
  Result := StrOf(FFile.ReadLine(ImapMaxLine + 1));
  if Length(Result) > ImapMaxLine then
    raise EIMAP4Error.CreateFmt('got more than %d bytes', [ImapMaxLine]);
end;

procedure TIMAP4Client.Send(const Data: string);
begin
  PyAudit.AuditEvent('imaplib.send', [Self, Data]);
  FSock.SendAllStr(Data);
end;

procedure TIMAP4Client.Shutdown;
begin
  if FSock = nil then
    Exit;
  FFile.Close;
  try
    try
      { tell the server that nothing more comes }
      FSock.Shutdown(SHUT_RDWR);
    except
      { The server might already have closed the connection. On Windows,
        this may result in WSAEINVAL (error 10022): An invalid operation
        was attempted. }
      on E: EPyOSError do
        if (E.Errno <> PY_ENOTCONN) and (E.WinError <> 10022) then
          raise;
    end;
  finally
    FSock.Close;
  end;
end;

{ ---- debug output ---- }

procedure TIMAP4Client.Mesg(const S: string; const Time: TDateTime);
var
  Hour, Minute, Second, Milli: Word;
  Line: string;
begin
  DecodeTime(Time, Hour, Minute, Second, Milli);
  Line := Format('  %.2d:%.2d.%.2d %s', [Minute, Second, Milli div 10, S]);
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(ErrOutput, Line);
    Flush(ErrOutput);
  end;
end;

procedure TIMAP4Client.Mesg(const S: string);
begin
  Mesg(S, Now);
end;

procedure TIMAP4Client.Log(const S: string);
begin
  { the oldest line is written over }
  FLogged[FLogIndex].Used := True;
  FLogged[FLogIndex].Line := S;
  FLogged[FLogIndex].Time := Now;
  FLogIndex := (FLogIndex + 1) mod Length(FLogged);
end;

procedure TIMAP4Client.PrintLog;
var
  I, Count: Integer;
begin
  Count := 0;
  for I := 0 to High(FLogged) do
    Inc(Count, Ord(FLogged[I].Used));
  Mesg(Format('last %d IMAP4 interactions:', [Count]));
  for I := 0 to High(FLogged) do
    { start with the oldest one }
    with FLogged[(FLogIndex + I) mod Length(FLogged)] do
      if Used then
        Mesg(Line, Time);
end;

procedure TIMAP4Client.DumpUntagged;
var
  I: Integer;
  S: string;
begin
  if FUntagged = nil then
    Exit;
  S := 'untagged responses dump:';
  for I := 0 to High(FUntagged) do
  begin
    if I > 0 then
      S := S + #10#9#9;
    S := S + FUntagged[I].Typ + ': ' + ImapDataRepr(FUntagged[I].Data);
  end;
  Mesg(S);
end;

procedure TIMAP4Client.LogMatch(const Pattern: string;
  const Groups: array of TGroup);
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(Groups) do
  begin
    if I > 0 then
      S := S + ', ';
    if Groups[I].Found then
      S := S + PythonReprBytes(Groups[I].Text)
    else
      S := S + 'None';
  end;
  if Length(Groups) = 1 then
    S := S + ',';
  Mesg(#9'matched ' + PythonReprBytes(Pattern) + ' => (' + S + ')');
end;

procedure TIMAP4Client.SetDebuglevel(Level: Integer);
begin
  FDebug := Level;
end;

{ ---- patterns ---- }

type
  TCharSet = set of Char;

{ the longest run of Chars from P, which goes behind it }
function Take(const S: string; var P: Integer; const Chars: TCharSet):
  string;
var
  Start: Integer;
begin
  Start := P;
  while (P <= Length(S)) and (S[P] in Chars) do
    Inc(P);
  Result := Copy(S, Start, P - Start);
end;

{ '(?P<tag>PREFIX\d+) (?P<type>[A-Z]+) (?P<data>.*)' }
function TIMAP4Client.MatchTagged(const S: string;
  out Tag, Typ, Data: string): Boolean;
var
  P: Integer;
  Number: string;
  Groups: array[0..2] of TGroup;
begin
  Result := False;
  Tag := '';
  Typ := '';
  Data := '';
  { only our own tags count }
  if Copy(S, 1, Length(FTagPre)) <> FTagPre then
    Exit;
  P := Length(FTagPre) + 1;
  Number := Take(S, P, Digits);
  Tag := FTagPre + Number;
  if (Number = '') or (Copy(S, P, 1) <> ' ') then
    Exit;
  Inc(P);
  Typ := Take(S, P, ['A'..'Z']);
  if (Typ = '') or (Copy(S, P, 1) <> ' ') then
    Exit;
  { all the rest, spaces too }
  Data := Copy(S, P + 1, MaxInt);
  Result := True;
  { the groups are for the debug output only }
  if FDebug < 5 then
    Exit;
  for P := 0 to 2 do
    Groups[P].Found := True;
  Groups[0].Text := Tag;
  Groups[1].Text := Typ;
  Groups[2].Text := Data;
  LogMatch('(?P<tag>' + FTagPre +
    '\d+) (?P<type>[A-Z]+) (?P<data>.*)', Groups);
end;

{ Untagged_response, or with Status Untagged_status, which has a number
  before the type }
function TIMAP4Client.MatchUntagged(const S: string; Status: Boolean;
  out Number, Typ: string; out Data: TGroup): Boolean;
var
  P: Integer;
  Groups: array[0..3] of TGroup;
begin
  Result := False;
  Number := '';
  Typ := '';
  Data.Found := False;
  Data.Text := '';
  { a response without a tag begins with a star }
  if Copy(S, 1, 2) <> '* ' then
    Exit;
  P := 3;
  if Status then
  begin
    Number := Take(S, P, Digits);
    if (Number = '') or (Copy(S, P, 1) <> ' ') then
      Exit;
    Inc(P);
  end;
  Typ := Take(S, P, UpperOrDash);
  if Typ = '' then
    Exit;
  { the data may be missing }
  Data.Found := Copy(S, P, 1) = ' ';
  if Data.Found then
    Data.Text := Copy(S, P + 1, MaxInt);
  Result := True;
  if FDebug < 5 then
    Exit;
  Groups[0].Found := True;
  Groups[0].Text := Number;
  Groups[1].Found := True;
  Groups[1].Text := Typ;
  Groups[2].Found := Data.Found;
  Groups[2].Text := ' ' + Data.Text;
  Groups[3] := Data;
  if Status then
    LogMatch(StatusPattern, Groups)
  else
    LogMatch(UntaggedPattern, [Groups[1], Groups[2], Groups[3]]);
end;

function TIMAP4Client.MatchContinuation(const S: string): Boolean;
var
  Groups: array[0..1] of TGroup;
begin
  Result := Copy(S, 1, 1) = '+';
  if not Result then
    Exit;
  { None and b'' are the same to all who read it }
  FContinuation := '';
  { the text after the plus sign }
  if Copy(S, 2, 1) = ' ' then
    FContinuation := Copy(S, 3, MaxInt);
  if FDebug < 5 then
    Exit;
  Groups[0].Found := Copy(S, 2, 1) = ' ';
  Groups[0].Text := ' ' + FContinuation;
  Groups[1].Found := Groups[0].Found;
  Groups[1].Text := FContinuation;
  LogMatch(ContinuationPattern, Groups);
end;

function TIMAP4Client.MatchLiteral(const S: string; out Size: Int64):
  Boolean;
var
  P, Start: Integer;
  Number: string;
  Groups: array[0..0] of TGroup;
begin
  Result := False;
  Size := 0;
  { the line must end with the size in braces }
  if (S = '') or (S[Length(S)] <> '}') then
    Exit;
  P := Length(S) - 1;
  { go back over the digits }
  while (P > 0) and (S[P] in Digits) do
    Dec(P);
  if (P = 0) or (S[P] <> '{') then
    Exit;
  Start := P + 1;
  P := Start;
  Number := Take(S, P, Digits);
  if Number = '' then
    Exit;
  Result := True;
  if FDebug >= 5 then
  begin
    Groups[0].Found := True;
    Groups[0].Text := Number;
    LogMatch(LiteralPattern, Groups);
  end;
  PythonInt(Number, Size);
end;

function TIMAP4Client.MatchResponseCode(const S: string;
  out Typ, Data: string): Boolean;
var
  P, Last: Integer;
  Groups: array[0..2] of TGroup;
begin
  Result := False;
  Typ := '';
  Data := '';
  { a code in brackets, such as [READ-ONLY] }
  if Copy(S, 1, 1) <> '[' then
    Exit;
  P := 2;
  Typ := Take(S, P, UpperOrDash);
  if (Typ = '') or (P > Length(S)) then
    Exit;
  Groups[1].Found := S[P] = ' ';
  if Groups[1].Found then
  begin
    { up to the last bracket }
    Last := Length(S);
    { from the end, as the data can have brackets too }
    while S[Last] <> ']' do
    begin
      Dec(Last);
      if Last = P then
        Exit;
    end;
    Data := Copy(S, P + 1, Last - P - 1);
  end
  else if S[P] <> ']' then
    Exit;
  Result := True;
  if FDebug < 5 then
    Exit;
  Groups[0].Found := True;
  Groups[0].Text := Typ;
  Groups[1].Text := ' ' + Data;
  Groups[2].Found := Groups[1].Found;
  Groups[2].Text := Data;
  LogMatch(ResponseCodePattern, Groups);
end;

{ ---- responses ---- }

function TIMAP4Client.UntaggedIndex(const Typ: string): Integer;
begin
  { the newest are at the end, but each type is there only once }
  Result := High(FUntagged);
  while (Result >= 0) and (FUntagged[Result].Typ <> Typ) do
    Dec(Result);
end;

procedure TIMAP4Client.DropUntagged(Index: Integer);
begin
  if Index >= 0 then
    System.Delete(FUntagged, Index, 1);
end;

procedure TIMAP4Client.AppendUntagged(const Typ: string;
  const Item: TImapData);
var
  I, Count: Integer;
begin
  I := UntaggedIndex(Typ);
  if FDebug >= 5 then
  begin
    Count := 0;
    if I >= 0 then
      Count := Length(FUntagged[I].Data);
    Mesg(Format('untagged_responses[%s] %d += ["%s"]', [Typ, Count,
      ItemRepr(Item)]));
  end;
  { the first response of this type }
  if I < 0 then
  begin
    I := Length(FUntagged);
    SetLength(FUntagged, I + 1);
    FUntagged[I].Typ := Typ;
  end;
  { more responses of one type are kept in order }
  Count := Length(FUntagged[I].Data);
  SetLength(FUntagged[I].Data, Count + 1);
  FUntagged[I].Data[Count] := Item;
end;

function TIMAP4Client.TaggedIndex(const Tag: string): Integer;
begin
  Result := High(FTagged);
  while (Result >= 0) and (FTagged[Result].Tag <> Tag) do
    Dec(Result);
end;

procedure TIMAP4Client.CheckBye;
var
  I: Integer;
begin
  I := UntaggedIndex('BYE');
  if I >= 0 then
    with FUntagged[I] do
      raise EIMAP4Abort.Create(CodecDecodeBytes(
        BytesOf(Data[High(Data)].Text), FEncoding, 'replace'));
end;

function TIMAP4Client.GetLine: string;
begin
  Result := ReadLine;
  if Result = '' then
    raise EIMAP4Abort.Create('socket error: EOF');
  { without it the line was cut off }
  { Protocol mandates all lines terminated by CRLF }
  if Copy(Result, Length(Result) - 1, 2) <> CRLF then
    raise EIMAP4Abort.Create('socket error: unterminated line: ' +
      PythonReprBytes(Result));
  SetLength(Result, Length(Result) - 2);
  { without debugging it is kept for later }
  if FDebug >= 4 then
    Mesg('< ' + PythonReprBytes(Result))
  else
    Log('< ' + PythonReprBytes(Result));
end;

{ reads a response and stores it }
function TIMAP4Client.GetResponse(out Line: string): Boolean;
var
  Tag, Typ, Dat, Code: string;
  Data: TGroup;
  I: Integer;
  Size: Int64;
  Item: TImapData;
begin
  Line := GetLine;
  Result := True;
  { Command completion response? }
  if MatchTagged(Line, Tag, Typ, Dat) then
  begin
    { a tag that nobody waits for }
    I := TaggedIndex(Tag);
    if I < 0 then
      raise EIMAP4Abort.Create('unexpected tagged response: ' +
        PythonReprBytes(Line));
    FTagged[I].Done := True;
    FTagged[I].Answer.Typ := Typ;
    Item := ImapDataStr(Dat);
    FTagged[I].Answer.Data := OneItem(Item);
  end
  else
  begin
    { '*' (untagged) responses? }
    if MatchUntagged(Line, False, Tag, Typ, Data) then
      Dat := Data.Text
    { a number before the type, as in 3 EXISTS }
    else if MatchUntagged(Line, True, Dat, Typ, Data) then
    begin
      if Data.Text <> '' then
        Dat := Dat + ' ' + Data.Text;
    end
    { Only other possibility is '+' (continuation) response... }
    else if MatchContinuation(Line) then
      Exit(False)
    else
      raise EIMAP4Abort.Create('unexpected response: ' +
        PythonReprBytes(Line));
    { Is there a literal to come? }
    while MatchLiteral(Dat, Size) do
    begin
      if FDebug >= 4 then
        Mesg('read literal size ' + IntToStr(Size));
      { read it direct from the connection, and store the response with
        the literal as a tuple }
      Tag := Read(Size);
      Item := ImapDataTuple(Dat, Tag);
      AppendUntagged(Typ, Item);
      { the trailer - possibly containing another literal }
      Dat := GetLine;
    end;
    Item := ImapDataStr(Dat);
    AppendUntagged(Typ, Item);
  end;
  { Bracketed response information? }
  { the code is stored like a response of its own }
  if ((Typ = 'OK') or (Typ = 'NO') or (Typ = 'BAD')) and
    MatchResponseCode(Dat, Code, Tag) then
  begin
    Typ := Code;
    Item := ImapDataStr(Tag);
    AppendUntagged(Typ, Item);
  end;
  if (FDebug >= 1) and ((Typ = 'NO') or (Typ = 'BAD') or (Typ = 'BYE')) then
    Mesg(Typ + ' response: ' + PythonReprBytes(Dat));
end;

function TIMAP4Client.GetTaggedResponse(const Tag: string;
  ExpectBye: Boolean): TImapResult;
var
  I: Integer;
  Line: string;
begin
  repeat
    { read until the answer to this tag is there }
    I := TaggedIndex(Tag);
    if FTagged[I].Done then
    begin
      { give it to the caller and forget it }
      Result := FTagged[I].Answer;
      System.Delete(FTagged, I, 1);
      Exit;
    end;
    if ExpectBye then
    begin
      I := UntaggedIndex('BYE');
      if I >= 0 then
      begin
        { Server replies to the "LOGOUT" command with "BYE" }
        Result.Typ := 'BYE';
        Result.Data := FUntagged[I].Data;
        DropUntagged(I);
        Exit;
      end;
    end;
    { If we've seen a BYE at this point, the socket will be closed, so
      report the BYE now. }
    { the server has closed the line }
    CheckBye;
    { Some have reported "unexpected response" exceptions. Note that
      ignoring them here causes loops. }
    try
      GetResponse(Line);
    except
      on E: EIMAP4Abort do
      begin
        if FDebug >= 1 then
          PrintLog;
        raise;
      end;
    end;
  until False;
end;

procedure TIMAP4Client.ReadCapabilities;
var
  R: TImapResult;
  Text: string;
begin
  R := Capability;
  if (Length(R.Data) = 1) and R.Data[0].IsNone then
    raise EIMAP4Error.Create('no CAPABILITY response from server');
  Text := CodecDecodeBytes(BytesOf(R.Data[High(R.Data)].Text), FEncoding);
  { split at spaces }
  FCapabilities := PythonSplit(UpperCase(Text), True);
end;

{ ---- commands ---- }

function TIMAP4Client.NewTag: string;
var
  I: Integer;
begin
  Result := FTagPre + IntToStr(FTagNum);
  Inc(FTagNum);
  I := Length(FTagged);
  { the tag waits for its answer from now on }
  SetLength(FTagged, I + 1);
  FTagged[I].Tag := Result;
  FTagged[I].Done := False;
end;

{ Commands[name], joined; '' for a KeyError }
function TIMAP4Client.StatesOf(const Name: string): string;
var
  I: Integer;
begin
  case Name of
    'CAPABILITY', 'LOGOUT', 'NOOP':
      Result := 'NONAUTH, AUTH, SELECTED, LOGOUT';
    'AUTHENTICATE', 'LOGIN', 'STARTTLS':
      Result := 'NONAUTH';
    'ENABLE', 'PROXYAUTH':
      Result := 'AUTH';
    'APPEND', 'CREATE', 'DELETE', 'DELETEACL', 'EXAMINE', 'GETACL',
    'GETANNOTATION', 'GETQUOTA', 'GETQUOTAROOT', 'MYRIGHTS', 'LIST',
    'LSUB', 'NAMESPACE', 'RENAME', 'SELECT', 'SETACL', 'SETANNOTATION',
    'SETQUOTA', 'STATUS', 'SUBSCRIBE', 'UNSUBSCRIBE':
      Result := 'AUTH, SELECTED';
    'CHECK', 'CLOSE', 'COPY', 'EXPUNGE', 'FETCH', 'MOVE', 'PARTIAL',
    'SEARCH', 'SORT', 'STORE', 'THREAD', 'UID', 'UNSELECT':
      Result := 'SELECTED';
  else
    Result := '';
    { commands that Xatom has added }
    for I := 0 to High(FExtensions) do
      if FExtensions[I].Name = Name then
        Result := FExtensions[I].State;
  end;
end;

procedure TIMAP4Client.CheckState(const Name: string);
var
  States: string;
begin
  States := StatesOf(Name);
  { with commas on both sides, so that AUTH does not match NONAUTH }
  if Pos(', ' + FState + ',', ', ' + States + ',') = 0 then
    raise EIMAP4Error.CreateFmt('command %s illegal in state %s, ' +
      'only allowed in states %s', [Name, FState, States]);
end;

function TIMAP4Client.Encoded(const S: string): string;
begin
  Result := StrOf(CodecEncodeText(S, FEncoding));
end;

procedure TIMAP4Client.SendOrAbort(const Data: string);
begin
  try
    Send(Data);
  except
    on E: EPyOSError do
      raise EIMAP4Abort.Create('socket error: ' + E.Message);
  end;
end;

{ _Authenticator.process }
function TIMAP4Client.Authenticated(const Challenge: string): string;
var
  Text, Answer: string;
  Abort: Boolean;
begin
  Text := '';
  if Challenge <> '' then
    { the challenge comes in base 64 }
    Text := StrOf(A2bBase64(BytesOf(Challenge)));
  Answer := '';
  Abort := False;
  FAuthObject(Text, Answer, Abort);
  if Abort then
    Exit('*');  { Abort conversation }
  { all on one line }
  Result := '';
  if Answer <> '' then
    Result := StrOf(B2aBase64(BytesOf(Answer), False));
end;

{ sends the command and gives its tag }
function TIMAP4Client.Command(const Name: string;
  const Args: array of string): string;
var
  Data, Arg, Literal, Line: string;
  Kind: TLiteralKind;
begin
  try
    CheckState(Name);
  except
    { the literal of this command must not go with the next one }
    FLiteralKind := lkNone;
    raise;
  end;
  { old results must not be taken for the new one }
  DropUntagged(UntaggedIndex('OK'));
  DropUntagged(UntaggedIndex('NO'));
  DropUntagged(UntaggedIndex('BAD'));
  { the server has taken away the right to write }
  if (UntaggedIndex('READ-ONLY') >= 0) and not FIsReadonly then
    raise EIMAP4ReadOnly.Create('mailbox status changed to READ-ONLY');
  Result := NewTag;
  Data := Result + ' ' + Encoded(Name);
  for Arg in Args do
    { an argument that is None is left out }
    if Arg <> NoneArg then
      Data := Data + ' ' + Encoded(Arg);
  Kind := FLiteralKind;
  Literal := FLiteral;
  { used up now }
  FLiteralKind := lkNone;
  if Kind = lkBytes then
    { the server learns the size before the bytes }
    Data := Data + ' {' + IntToStr(Length(Literal)) + '}';
  if FDebug >= 4 then
    Mesg('> ' + PythonReprBytes(Data))
  else
    Log('> ' + PythonReprBytes(Data));
  SendOrAbort(Data + CRLF);
  if Kind = lkNone then
    Exit;
  repeat
    { Wait for continuation response }
    while GetResponse(Line) do
      if FTagged[TaggedIndex(Result)].Done then  { BAD/NO? }
        Exit;
    { Send literal }
    if Kind = lkAuthenticator then
      Literal := Authenticated(FContinuation);
    if FDebug >= 4 then
      Mesg('write literal size ' + IntToStr(Length(Literal)));
    SendOrAbort(Literal);
    SendOrAbort(CRLF);
  { a login may take several rounds, a literal only one }
  until Kind = lkBytes;
end;

function TIMAP4Client.CommandComplete(const Name, Tag: string):
  TImapResult;
var
  IsLogout: Boolean;
begin
  IsLogout := Name = 'LOGOUT';
  { BYE is expected after LOGOUT }
  { for any other command it means that the line is closed }
  if not IsLogout then
    CheckBye;
  try
    Result := GetTaggedResponse(Tag, IsLogout);
  except
    { the message tells which command it was }
    on E: EIMAP4Abort do
      raise EIMAP4Abort.Create('command: ' + Name + ' => ' + E.Message);
    on E: EIMAP4Error do
      raise EIMAP4Error.Create('command: ' + Name + ' => ' + E.Message);
  end;
  if not IsLogout then
    CheckBye;
  { the server has not understood the command }
  if Result.Typ = 'BAD' then
    raise EIMAP4Error.CreateFmt('%s command error: %s %s', [Name,
      Result.Typ, ImapDataRepr(Result.Data)]);
end;

function TIMAP4Client.SimpleCommand(const Name: string;
  const Args: array of string): TImapResult;
begin
  Result := CommandComplete(Name, Command(Name, Args));
end;

function TIMAP4Client.UntaggedResponse(const Typ: string;
  const Dat: TImapDataArray; const Name: string): TImapResult;
var
  I: Integer;
begin
  Result.Typ := Typ;
  Result.Data := Dat;
  { refused, so there is no data }
  if Typ = 'NO' then
    Exit;
  I := UntaggedIndex(Name);
  { it worked, but there was no such response }
  if I < 0 then
  begin
    Result.Data := NoData;
    Exit;
  end;
  { each response is given out once }
  Result.Data := FUntagged[I].Data;
  DropUntagged(I);
  if FDebug >= 5 then
    Mesg('untagged_responses[' + Name + '] => ' +
      ImapDataRepr(Result.Data));
end;

function TIMAP4Client.UntaggedCommand(const Name: string;
  const Args: array of string; const Answer: string): TImapResult;
var
  R: TImapResult;
begin
  R := SimpleCommand(Name, Args);
  Result := UntaggedResponse(R.Typ, R.Data, Answer);
end;

function TIMAP4Client.GetCapabilities: TStringArray;
begin
  Result := Copy(FCapabilities);
end;

procedure TIMAP4Client.SetLiteral(const Data: string);
begin
  FLiteralKind := lkBytes;
  FLiteral := Data;
end;

function TIMAP4Client.Recent: TImapResult;
var
  R: TImapResult;
begin
  Result := UntaggedResponse('OK', NoData, 'RECENT');
  { the server has told it already }
  if LastIsTrue(Result.Data) then
    Exit;
  R := Noop;  { Prod server for response }
  Result := UntaggedResponse(R.Typ, R.Data, 'RECENT');
end;

function TIMAP4Client.Response(const Code: string): TImapResult;
begin
  Result := UntaggedResponse(Code, NoData, UpperCase(Code));
end;

function TIMAP4Client.Append(const Mailbox, Flags, DateTimeStr,
  Message: string): TImapResult;
var
  Name, FlagArg, DateArg, Data: string;
begin
  Name := Mailbox;
  { the mailbox that always exists }
  if Name = '' then
    Name := 'INBOX';
  FlagArg := NoneArg;
  { the flags must stand in parentheses }
  if Flags <> '' then
    FlagArg := Parenthesized(Flags);
  DateArg := NoneArg;
  if DateTimeStr <> '' then
    DateArg := Time2Internaldate(DateTimeStr);
  { mail always has CRLF at the end of its lines }
  Data := MapCRLF(Message);
  if FUtf8Enabled then
    Data := 'UTF8 (' + Data + ')';
  SetLiteral(Data);
  Result := SimpleCommand('APPEND', [Name, FlagArg, DateArg]);
end;

function TIMAP4Client.Authenticate(const Mechanism: string;
  AuthObject: TImapAuthMethod): TImapResult;
begin
  FLiteralKind := lkAuthenticator;
  { the method gives an answer to each question of the server }
  FAuthObject := AuthObject;
  Result := SimpleCommand('AUTHENTICATE', [UpperCase(Mechanism)]);
  if Result.Typ <> 'OK' then
    raise EIMAP4Error.Create(CodecDecodeBytes(
      BytesOf(Result.Data[High(Result.Data)].Text), 'utf-8', 'replace'));
  FState := 'AUTH';
end;

function TIMAP4Client.Capability: TImapResult;
begin
  Result := UntaggedCommand('CAPABILITY', [], 'CAPABILITY');
end;

function TIMAP4Client.Check: TImapResult;
begin
  Result := SimpleCommand('CHECK', []);
end;

function TIMAP4Client.CloseCmd: TImapResult;
begin
  try
    Result := SimpleCommand('CLOSE', []);
  finally
    FState := 'AUTH';
  end;
end;

function TIMAP4Client.CopyCmd(const MessageSet, NewMailbox: string):
  TImapResult;
begin
  Result := SimpleCommand('COPY', [MessageSet, NewMailbox]);
end;

function TIMAP4Client.CreateMailbox(const Mailbox: string): TImapResult;
begin
  Result := SimpleCommand('CREATE', [Mailbox]);
end;

function TIMAP4Client.DeleteMailbox(const Mailbox: string): TImapResult;
begin
  Result := SimpleCommand('DELETE', [Mailbox]);
end;

function TIMAP4Client.DeleteAcl(const Mailbox, Who: string): TImapResult;
begin
  Result := SimpleCommand('DELETEACL', [Mailbox, Who]);
end;

function TIMAP4Client.Enable(const CapabilityName: string): TImapResult;
begin
  if not Contains(FCapabilities, 'ENABLE') then
    raise EIMAP4Error.Create('Server does not support ENABLE');
  Result := SimpleCommand('ENABLE', [CapabilityName]);
  if (Result.Typ = 'OK') and
    { from now on all texts go out as UTF-8 }
    (Pos('UTF8=ACCEPT', UpperCase(CapabilityName)) > 0) then
  begin
    FUtf8Enabled := True;
    FEncoding := 'utf-8';
  end;
end;

function TIMAP4Client.Expunge: TImapResult;
begin
  Result := UntaggedCommand('EXPUNGE', [], 'EXPUNGE');
end;

function TIMAP4Client.Fetch(const MessageSet, MessageParts: string):
  TImapResult;
begin
  Result := UntaggedCommand('FETCH', [MessageSet, MessageParts], 'FETCH');
end;

function TIMAP4Client.GetAcl(const Mailbox: string): TImapResult;
begin
  Result := UntaggedCommand('GETACL', [Mailbox], 'ACL');
end;

function TIMAP4Client.GetAnnotation(const Mailbox, Entry,
  Attribute: string): TImapResult;
begin
  Result := UntaggedCommand('GETANNOTATION', [Mailbox, Entry, Attribute],
    'ANNOTATION');
end;

function TIMAP4Client.GetQuota(const Root: string): TImapResult;
begin
  Result := UntaggedCommand('GETQUOTA', [Root], 'QUOTA');
end;

function TIMAP4Client.GetQuotaRoot(const Mailbox: string): TImapResult;
var
  R, Quota, Roots: TImapResult;
begin
  R := SimpleCommand('GETQUOTAROOT', [Mailbox]);
  { two kinds of response belong to this command }
  Quota := UntaggedResponse(R.Typ, R.Data, 'QUOTA');
  Roots := UntaggedResponse(Quota.Typ, R.Data, 'QUOTAROOT');
  Result.Typ := Roots.Typ;
  Result.Data := nil;
  SetLength(Result.Data, 2);
  Result.Data[0] := ImapDataList(Roots.Data);
  Result.Data[1] := ImapDataList(Quota.Data);
end;

function TIMAP4Client.ListCmd(const Directory, Pattern: string):
  TImapResult;
begin
  Result := UntaggedCommand('LIST', [Directory, Pattern], 'LIST');
end;

function TIMAP4Client.Login(const User, Password: string): TImapResult;
begin
  { only the password gets quotes, as in Python }
  Result := SimpleCommand('LOGIN', [User, Quote(Password)]);
  if Result.Typ <> 'OK' then
    raise EIMAP4Error.Create(ItemRepr(Result.Data[High(Result.Data)]));
  FState := 'AUTH';
end;

function TIMAP4Client.LoginCramMd5(const User, Password: string):
  TImapResult;
begin
  FUser := User;
  FPassword := Password;
  Result := Authenticate('CRAM-MD5', @CramMd5Auth);
end;

procedure TIMAP4Client.CramMd5Auth(const Challenge: string;
  out Response: string; out Abort: Boolean);
var
  H: THmac;
begin
  Abort := False;
  { the password itself never goes over the network }
  H := THmac.Create(BytesOf(FPassword), haMd5);
  try
    H.Update(BytesOf(Challenge));
    Response := FUser + ' ' + H.HexDigest;
  finally
    H.Free;
  end;
end;

function TIMAP4Client.Logout: TImapResult;
begin
  { the state changes even when the server does not answer }
  FState := 'LOGOUT';
  Result := SimpleCommand('LOGOUT', []);
  Shutdown;
end;

function TIMAP4Client.Lsub(const Directory, Pattern: string): TImapResult;
begin
  Result := UntaggedCommand('LSUB', [Directory, Pattern], 'LSUB');
end;

function TIMAP4Client.MyRights(const Mailbox: string): TImapResult;
begin
  Result := UntaggedCommand('MYRIGHTS', [Mailbox], 'MYRIGHTS');
end;

function TIMAP4Client.NamespaceCmd: TImapResult;
begin
  Result := UntaggedCommand('NAMESPACE', [], 'NAMESPACE');
end;

function TIMAP4Client.Noop: TImapResult;
begin
  if FDebug >= 3 then
    DumpUntagged;
  Result := SimpleCommand('NOOP', []);
end;

function TIMAP4Client.Partial(const MessageNum, MessagePart, Start,
  Count: string): TImapResult;
begin
  Result := UntaggedCommand('PARTIAL', [MessageNum, MessagePart, Start,
    Count], 'FETCH');
end;

function TIMAP4Client.ProxyAuth(const User: string): TImapResult;
begin
  Result := SimpleCommand('PROXYAUTH', [User]);
end;

function TIMAP4Client.Rename(const OldMailbox, NewMailbox: string):
  TImapResult;
begin
  Result := SimpleCommand('RENAME', [OldMailbox, NewMailbox]);
end;

{ First, Second and then Rest; an empty Second is None }
function Joined(const First, Second: string; const Rest: array of string):
  TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Rest) + 2);
  Result[0] := First;
  Result[1] := Second;
  if Second = '' then
    Result[1] := NoneArg;
  for I := 0 to High(Rest) do
    Result[I + 2] := Rest[I];
end;

function TIMAP4Client.Search(const Charset: string;
  const Criteria: array of string): TImapResult;
begin
  if Charset = '' then
    Exit(UntaggedCommand('SEARCH', Criteria, 'SEARCH'));
  { all text is UTF-8 then }
  if FUtf8Enabled then
    raise EIMAP4Error.Create('Non-None charset not valid in UTF8 mode');
  Result := UntaggedCommand('SEARCH', Joined('CHARSET', Charset, Criteria),
    'SEARCH');
end;

function TIMAP4Client.Select(const Mailbox: string; Readonly: Boolean):
  TImapResult;
var
  Name: string;
  I: Integer;
begin
  FUntagged := nil;  { Flush old responses. }
  FIsReadonly := Readonly;
  Name := 'SELECT';
  if Readonly then
    { this opens it without the right to change }
    Name := 'EXAMINE';
  Result := SimpleCommand(Name, [Mailbox]);
  if Result.Typ <> 'OK' then
  begin
    FState := 'AUTH';  { Might have been 'SELECTED' }
    Exit;
  end;
  FState := 'SELECTED';
  if (UntaggedIndex('READ-ONLY') >= 0) and not Readonly then
  begin
    if FDebug >= 1 then
      DumpUntagged;
    raise EIMAP4ReadOnly.Create(Mailbox + ' is not writable');
  end;
  { how many messages there are }
  I := UntaggedIndex('EXISTS');
  if I >= 0 then
    Result.Data := Copy(FUntagged[I].Data)
  else
    Result.Data := NoData;
end;

function TIMAP4Client.SetAcl(const Mailbox, Who, What: string):
  TImapResult;
begin
  Result := SimpleCommand('SETACL', [Mailbox, Who, What]);
end;

function TIMAP4Client.SetAnnotation(const Args: array of string):
  TImapResult;
begin
  Result := UntaggedCommand('SETANNOTATION', Args, 'ANNOTATION');
end;

function TIMAP4Client.SetQuota(const Root, Limits: string): TImapResult;
begin
  Result := UntaggedCommand('SETQUOTA', [Root, Limits], 'QUOTA');
end;

function TIMAP4Client.Sort(const SortCriteria, Charset: string;
  const SearchCriteria: array of string): TImapResult;
begin
  Result := UntaggedCommand('SORT', Joined(Parenthesized(SortCriteria),
    Charset, SearchCriteria), 'SORT');
end;

function TIMAP4Client.StartTls(Context: TSSLContext): TImapResult;
var
  Wrapped: TPySocket;
  R: TImapResult;
begin
  if not SslAvailable then
    raise EIMAP4Error.Create('SSL support missing');
  if FTlsEstablished then
    raise EIMAP4Abort.Create('TLS session already established');
  if not Contains(FCapabilities, 'STARTTLS') then
    raise EIMAP4Abort.Create('TLS not supported by server');
  if Context = nil then
  begin
    if FOwnContext = nil then
      { as in Python, the certificate is not checked }
      FOwnContext := CreateUnverifiedContext;
    Context := FOwnContext;
  end;
  R := SimpleCommand('STARTTLS', []);
  if R.Typ <> 'OK' then
    raise EIMAP4Error.Create('Couldn''t establish TLS session');
  { Discard received state before TLS was established since data could
    have been injected by a MITM. The old file goes too. }
  FUntagged := nil;
  if FSock = nil then
    { the pipes of a command cannot be encrypted }
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''getsockopt''');
  { the same line, from now on encrypted }
  Wrapped := Context.WrapSocket(FSock, False, FHost);
  FreeAndNil(FFile);
  FSock.Free;
  FSock := Wrapped;
  FFile := FSock.MakeBinary('rb');
  FTlsEstablished := True;
  { the server may offer more after this }
  ReadCapabilities;
  Result := UntaggedResponse(R.Typ, R.Data, 'STARTTLS');
end;

function TIMAP4Client.Status(const Mailbox, Names: string): TImapResult;
begin
  Result := UntaggedCommand('STATUS', [Mailbox, Names], 'STATUS');
end;

function TIMAP4Client.Store(const MessageSet, CommandName, Flags: string):
  TImapResult;
begin
  { Avoid quoting the flags }
  Result := UntaggedCommand('STORE', [MessageSet, CommandName,
    Parenthesized(Flags)], 'FETCH');
end;

function TIMAP4Client.Subscribe(const Mailbox: string): TImapResult;
begin
  Result := SimpleCommand('SUBSCRIBE', [Mailbox]);
end;

function TIMAP4Client.ThreadCmd(const Algorithm, Charset: string;
  const Criteria: array of string): TImapResult;
begin
  Result := UntaggedCommand('THREAD', Joined(Algorithm, Charset, Criteria),
    'THREAD');
end;

function TIMAP4Client.Uid(const CommandName: string;
  const Args: array of string): TImapResult;
var
  Name, Answer: string;
  All: TStringArray;
  I: Integer;
begin
  Name := UpperCase(CommandName);
  if StatesOf(Name) = '' then
    raise EIMAP4Error.Create('Unknown IMAP4 UID command: ' + Name);
  CheckState(Name);
  All := nil;
  SetLength(All, Length(Args) + 1);
  All[0] := Name;
  for I := 0 to High(Args) do
    All[I + 1] := Args[I];
  { the answer comes under the name FETCH, except for these three }
  Answer := 'FETCH';
  if (Name = 'SEARCH') or (Name = 'SORT') or (Name = 'THREAD') then
    Answer := Name;
  Result := UntaggedCommand('UID', All, Answer);
end;

function TIMAP4Client.Unsubscribe(const Mailbox: string): TImapResult;
begin
  Result := SimpleCommand('UNSUBSCRIBE', [Mailbox]);
end;

function TIMAP4Client.Unselect: TImapResult;
begin
  try
    Result := SimpleCommand('UNSELECT', []);
  finally
    FState := 'AUTH';
  end;
end;

function TIMAP4Client.Xatom(const Name: string;
  const Args: array of string): TImapResult;
var
  Upper: string;
  I: Integer;
begin
  Upper := UpperCase(Name);
  { a name that is not known is allowed in the state of now }
  if StatesOf(Upper) = '' then
  begin
    I := Length(FExtensions);
    SetLength(FExtensions, I + 1);
    FExtensions[I].Name := Upper;
    FExtensions[I].State := FState;
  end;
  Result := SimpleCommand(Upper, Args);
end;

{ ---- IMAP4_SSL ---- }

constructor TIMAP4SSLClient.Create(const AHost: string; APort: Integer;
  AContext: TSSLContext; const Timeout: Double; const TagPrefix: string);
begin
  if AContext = nil then
  begin
    FOwnContext := CreateUnverifiedContext;
    AContext := FOwnContext;
  end;
  FContext := AContext;
  inherited Create(AHost, APort, Timeout, TagPrefix);
end;

function TIMAP4SSLClient.CreateSocket(const Timeout: Double): TPySocket;
var
  Plain: TPySocket;
begin
  Plain := inherited CreateSocket(Timeout);
  try
    { the encryption starts at once, before the welcome }
    Result := FContext.WrapSocket(Plain, False, FHost);
  finally
    Plain.Free;
  end;
end;

{ ---- IMAP4_stream ---- }

constructor TIMAP4StreamClient.Create(const ACommand: string;
  const TagPrefix: string);
begin
  { Open needs it }
  FCommand := ACommand;
  inherited Create('', IMAP4_PORT, TimeoutDefault, TagPrefix);
end;

destructor TIMAP4StreamClient.Destroy;
begin
  if FProcess <> nil then
    try
      Shutdown;
    except
      on E: EPyOSError do
        { a destructor does not raise };
    end;
  FProcess.Free;
  inherited Destroy;
end;

procedure TIMAP4StreamClient.Open(const AHost: string; APort: Integer;
  const Timeout: Double);
var
  Opt: TPopenOptions;
begin
  Opt := Subprocess.PopenOptions;
  Opt.BufSize := DEFAULT_BUFFER_SIZE;
  Opt.Stdin := Subprocess.StdPipe;
  Opt.Stdout := Subprocess.StdPipe;
  Opt.Shell := True;
  Opt.CloseFds := True;
  FProcess := TPopen.Create(Subprocess.ArgsOf(FCommand), Opt);
end;

function TIMAP4StreamClient.Read(Size: Int64): string;
begin
  Result := StrOf((FProcess.Stdout as TBinaryIOBase).Read(Size));
end;

function TIMAP4StreamClient.ReadLine: string;
begin
  Result := StrOf((FProcess.Stdout as TBinaryIOBase).ReadLine);
end;

procedure TIMAP4StreamClient.Send(const Data: string);
begin
  (FProcess.Stdin as TBinaryIOBase).WriteStr(Data);
  FProcess.Stdin.Flush;
end;

procedure TIMAP4StreamClient.Shutdown;
begin
  if FProcess.Stdout.Closed then
    Exit;
  FProcess.Stdout.Close;
  FProcess.Stdin.Close;
  FProcess.Wait;
end;

{ ---- functions ---- }

{ integer to A-P string representation }
function Int2AP(Num: Int64): string;
var
  N: QWord;
begin
  N := QWord(Num);
  if Num < 0 then
    { the lowest number has no positive form, so go by its bits }
    N := QWord(not Num) + 1;
  Result := '';
  while N <> 0 do
  begin
    { one letter for each 4 bits, the highest first }
    Result := Chr(Ord('A') + Integer(N and 15)) + Result;
    N := N shr 4;
  end;
end;

{ the start of the last Key in the first line of S for which Fits holds;
  '.*KEY' of a regular expression that begins at the start of S }
type
  TFits = function(const S: string; P: Integer): Boolean;

function LastInLine(const S, Key: string; Fits: TFits): Integer;
var
  Limit: Integer;
begin
  Limit := Pos(#10, S);
  if Limit = 0 then
    Limit := Length(S) + 1;
  { from the end, as .* takes as much as it can }
  for Result := Limit downto 1 do
    if (Copy(S, Result, Length(Key)) = Key) and
      Fits(S, Result + Length(Key)) then
      Exit;
  Result := 0;
end;

function HasParenthesis(const S: string; P: Integer): Boolean;
begin
  Result := Pos(')', S, P) > 0;
end;

function ParseFlags(const Resp: string): TStringArray;
const
  Key = 'FLAGS (';
var
  P: Integer;
begin
  Result := nil;
  P := LastInLine(Resp, Key, @HasParenthesis);
  if P = 0 then
    Exit;
  Inc(P, Length(Key));
  { between the parentheses }
  Result := PythonSplit(Copy(Resp, P, Pos(')', Resp, P) - P));
end;

function Time2Internaldate(const DateTimeStr: string): string;
begin
  if DateTimeStr = '' then
    raise EPyIndexError.Create('string index out of range');
  { only a text in quotes is taken as a date }
  if (DateTimeStr[1] <> '"') or
    (DateTimeStr[Length(DateTimeStr)] <> '"') then
    raise EPyValueError.Create('date_time not of a known type');
  Result := DateTimeStr;
end;

function Time2InternaldateParts(Y, Mo, D, H, Mi, S: Integer;
  OffsetSeconds: Integer): string;
var
  A: Integer;
begin
  A := Abs(OffsetSeconds);
  Result := Format('"%.2d-%s-%.4d %.2d:%.2d:%.2d %s%.2d%.2d', [D,
    Months[Mo], Y, H, Mi, S, BoolToStr(OffsetSeconds < 0, '-', '+'),
    A div 3600, A div 60 mod 60]);
  { seconds appear only when the zone has some }
  if A mod 60 <> 0 then
    Result := Result + Format('%.2d', [A mod 60]);
  Result := Result + '"';
end;

function FloorDivI(A, B: Int64): Int64;
begin
  Result := A div B;
  { round down, not towards zero }
  if ((A mod B) <> 0) and
    ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

{ days_from_civil (Hinnant), epoch 1970-01-01. }
function DaysFromCivilI(Y, M, D: Integer): Int64;
var
  Yy, Era, Yoe, Mp, Doy, Doe: Int64;
begin
  Yy := Y;
  { count from March, so that a leap day comes last }
  if M <= 2 then
    Dec(Yy);
  Era := FloorDivI(Yy, 400);
  Yoe := Yy - Era * 400;
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  Doy := (153 * Mp + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

type
  TTmRec = record
    Sec_: Longint;
    Min_: Longint;
    Hour_: Longint;
    Mday_: Longint;
    Mon_: Longint;
    Year_: Longint;
    Wday_: Longint;
    Yday_: Longint;
    Isdst_: Longint;
  end;
  PTmRec = ^TTmRec;

{ The C runtime's localtime, as CPython's time.localtime uses: libc on
  Unix, the MSVC runtime's 64-bit form on Windows (same struct tm). }
{$IFDEF WINDOWS}
function c_localtimeI(timer: PInt64): PTmRec;
  cdecl; external 'msvcrt.dll' name '_localtime64';
{$ELSE}
function c_localtimeI(timer: PInt64): PTmRec;
  cdecl; external 'c' name 'localtime';
{$ENDIF}

function LocalParts(const Seconds: Int64): TImapDateParts;
var
  Tm: PTmRec;
begin
  Tm := c_localtimeI(@Seconds);
  if Tm = nil then
    raise EPyOverflowError.Create('localtime argument out of range');
  Result.Year := Tm^.Year_ + 1900;
  Result.Month := Tm^.Mon_ + 1;
  Result.Day := Tm^.Mday_;
  Result.Hour := Tm^.Hour_;
  Result.Minute := Tm^.Min_;
  Result.Second := Tm^.Sec_;
  { Sunday is 0 in C and 6 in Python }
  Result.WeekDay := (Tm^.Wday_ + 6) mod 7;
  Result.YearDay := Tm^.Yday_ + 1;
  Result.IsDst := Tm^.Isdst_;
end;

{ calendar.timegm }
function TimeGm(Y, Mo, D, H, Mi, S: Integer): Int64;
begin
  if Y < 1 then
    raise EPyValueError.CreateFmt('year %d is out of range', [Y]);
  Result := ((DaysFromCivilI(Y, Mo, D) * 24 + H) * 60 + Mi) * 60 + S;
end;

function Time2Internaldate(const Seconds: Double): string;
var
  Whole: Int64;
  P: TImapDateParts;
begin
  { datetime rounds to microseconds, strftime() leaves them out }
  Whole := Floor(Seconds);
  if Round((Seconds - Whole) * 1000000) = 1000000 then
    Inc(Whole);
  P := LocalParts(Whole);
  Result := Time2InternaldateParts(P.Year, P.Month, P.Day, P.Hour,
    { the zone: the local time read as UT, less the real time }
    P.Minute, P.Second, TimeGm(P.Year, P.Month, P.Day, P.Hour, P.Minute,
    P.Second) - Whole);
end;

const
  DateKey = 'INTERNALDATE "';
  { 0 is a digit, D one of ' 0123', M and m a letter, and S a sign }
  DateShape = 'D0-Mmm-0000 00:00:00 S0000"';

function IsInternaldate(const S: string; P: Integer): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := False;
  { too short }
  if Length(S) < P + Length(DateShape) - 1 then
    Exit;
  for I := 1 to Length(DateShape) do
  begin
    { each character must fit its place in the shape }
    C := S[P + I - 1];
    case DateShape[I] of
      '0': Result := C in ['0'..'9'];
      'D': Result := C in [' ', '0'..'3'];
      'M': Result := C in ['A'..'Z'];
      'm': Result := C in ['a'..'z'];
      'S': Result := C in ['-', '+'];
    else
      Result := C = DateShape[I];
    end;
    if not Result then
      Exit;
  end;
end;

function Internaldate2Tuple(const Resp: string;
  out Parts: TImapDateParts): Boolean;
var
  P, Mon: Integer;
  Text: string;
  Zone: Integer;

  function Number(Start, Count: Integer): Integer;
  begin
    Result := StrToInt(Trim(Copy(Text, Start, Count)));
  end;

begin
  FillChar(Parts, SizeOf(Parts), 0);
  P := LastInLine(Resp, DateKey, @IsInternaldate);
  Result := P > 0;
  if not Result then
    Exit;
  Text := Copy(Resp, P + Length(DateKey), Length(DateShape));
  { the number of the month }
  Mon := 12;
  while (Mon > 0) and (Months[Mon] <> Copy(Text, 4, 3)) do
    Dec(Mon);
  if Mon = 0 then
    raise EPyKeyError.Create(PythonReprBytes(Copy(Text, 4, 3)));
  { the server gives hours and minutes }
  { INTERNALDATE timezone must be subtracted to get UT }
  Zone := (Number(23, 2) * 60 + Number(25, 2)) * 60;
  if Text[22] = '-' then
    Zone := -Zone;
  Parts := LocalParts(TimeGm(Number(8, 4), Mon, Number(1, 2),
    Number(13, 2), Number(16, 2), Number(19, 2)) - Zone);
end;

end.
