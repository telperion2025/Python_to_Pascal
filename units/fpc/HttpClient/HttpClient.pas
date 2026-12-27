unit HttpClient;

{ HttpClient - Free Pascal port of Python's http.client module.

  Translated from CPython 3.12 Lib/http/client.py: HTTPConnection and
  HTTPSConnection with their request state machine, CONNECT tunnels and
  chunked request bodies; HTTPResponse, a BufferedIOBase over
  sock.makefile('rb') with chunked and length-delimited reading;
  parse_headers and HTTPMessage; the exceptions. The headers are parsed
  as email.parser.Parser does with the compat32 policy (Lib/email/
  feedparser.py), which is what http.client uses.

  Adaptations:
  - Text is UTF-8. What Python decodes as ISO-8859-1 (the status line,
    header names and values) is given as the UTF-8 of those characters,
    and text that Python encodes to Latin-1 or ASCII must hold only
    characters in range, or it raises the UnicodeEncodeError Python
    raises, as ECodecsUnicodeEncodeError of the Codecs unit. Bytes that
    are not UTF-8 count as the surrogates of surrogateescape.
  - None as a port is -1. None as a method or a length is '' and -1.
    Before begin(), the attributes that Python sets to _UNKNOWN are
    Version -1 and Status -1; Reason is 'UNKNOWN' as in Python.
  - A body is a THTTPBody: none, bytes, str, a binary or text file of
    PyIO, or a list of bytes chunks (NoBody, BytesBody, TextBody,
    FileBody, TextFileBody, ChunksBody). A header value is a THTTPValue:
    str, bytes or int (HText, HBytes, HInt). The headers of request()
    and set_tunnel() are an array of name and value; Python's dict
    cannot hold a name twice, the array can, and sends both.
  - getresponse() gives an object that the caller frees. Freeing it
    closes it, as if it had been read to the end. The connection keeps
    no hold on a response after that, and none on one it has closed.
  - RemoteDisconnected is both ConnectionResetError and BadStatusLine in
    Python. ERemoteDisconnected descends from EPyConnectionResetError,
    and IsBadStatusLine tells whether an exception is either of them.
  - A Content-Length or chunk size above 2**63-1, which Python reads as
    a larger int, raises OverflowError.
  - HTTPMessage keeps the headers, the Unix From line and the message's
    other email.message.Message methods are not there: get, get_all,
    keys, values, items, len, in, and getallmatchingheaders are. The
    body that the parser sees after a line that is not a header is
    dropped, and so are the defects it notes.
  - What set_debuglevel() prints goes to OnDebug, one call a print(), or
    to the standard output without one. repr() of a file object holds
    no address.
  - In the audit event http.client.send a list of bytes is its repr(). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl;

const
  HTTP_PORT = 80;
  HTTPS_PORT = 443;
  { _MAXLINE and _MAXHEADERS }
  HttpMaxLine = 65536;
  HttpMaxHeaders = 100;
  { _CS_IDLE, _CS_REQ_STARTED, _CS_REQ_SENT }
  CS_IDLE = 'Idle';
  CS_REQ_STARTED = 'Request-started';
  CS_REQ_SENT = 'Request-sent';

type
  EHTTPException = class(EPyError)
  public
    function PyName: string; override;
  end;
  EHTTPNotConnected = class(EHTTPException)
  public
    function PyName: string; override;
  end;
  EHTTPInvalidURL = class(EHTTPException)
  public
    function PyName: string; override;
  end;
  EHTTPUnknownProtocol = class(EHTTPException)
  public
    Version: string;
    constructor Create(const AVersion: string);
    function PyName: string; override;
  end;
  EHTTPUnknownTransferEncoding = class(EHTTPException)
  public
    function PyName: string; override;
  end;
  EHTTPUnimplementedFileMode = class(EHTTPException)
  public
    function PyName: string; override;
  end;
  { str() is the repr(), as in Python }
  EHTTPIncompleteRead = class(EHTTPException)
  public
    Partial: TByteArray;
    { -1 for None }
    Expected: Int64;
    constructor Create(const APartial: TByteArray; AExpected: Int64 = -1);
    function PyName: string; override;
  end;
  EHTTPImproperConnectionState = class(EHTTPException)
  public
    function PyName: string; override;
  end;
  EHTTPCannotSendRequest = class(EHTTPImproperConnectionState)
  public
    function PyName: string; override;
  end;
  EHTTPCannotSendHeader = class(EHTTPImproperConnectionState)
  public
    function PyName: string; override;
  end;
  EHTTPResponseNotReady = class(EHTTPImproperConnectionState)
  public
    function PyName: string; override;
  end;
  EHTTPBadStatusLine = class(EHTTPException)
  public
    Line: string;
    constructor Create(const ALine: string);
    function PyName: string; override;
  end;
  EHTTPLineTooLong = class(EHTTPException)
  public
    constructor Create(const LineType: string);
    function PyName: string; override;
  end;
  { see the header }
  ERemoteDisconnected = class(EPyConnectionResetError)
  public
    Line: string;
    constructor Create(const Msg: string);
    function PyName: string; override;
  end;

  { HTTPMessage }
  THTTPMessage = class
  private
    FNames, FValues: TStringArray;
    FUnixFrom: string;
    function GetCount: Integer;
  public
    { set_raw }
    procedure SetRaw(const Name, Value: string);
    { get(name): False for None }
    function TryGet(const Name: string; out Value: string): Boolean;
    { get(name, failobj) }
    function Get(const Name: string; const FailObj: string = ''): string;
    { get_all(name); nil for None }
    function GetAll(const Name: string): TStringArray;
    function Contains(const Name: string): Boolean;
    function Keys: TStringArray;
    function Values: TStringArray;
    function NameAt(I: Integer): string;
    function ValueAt(I: Integer): string;
    function GetAllMatchingHeaders(const Name: string): TStringArray;
    property Count: Integer read GetCount;
    { get_unixfrom(); '' for None }
    property UnixFrom: string read FUnixFrom;
  end;

  THTTPDebugEvent = procedure(const Line: string) of object;

  THTTPConnection = class;

  { HTTPResponse }
  THTTPResponse = class(TBufferedIOBase)
  private
    FFp: TBinaryIOBase;
    FDebugLevel: Integer;
    FMethod: string;
    FUrl: string;
    FHasUrl: Boolean;
    FHeaders: THTTPMessage;
    FVersion: Integer;
    FStatus: Integer;
    FReason: string;
    FChunked: Boolean;
    FChunkLeft: Int64;
    FChunkNone: Boolean;
    FLength: Int64;
    FWillClose: Boolean;
    FConn: THTTPConnection;
    FOnDebug: THTTPDebugEvent;
    procedure Debug(const Line: string);
    procedure ReadStatus(out Version: string; out Status: Integer;
      out Reason: string);
    function CheckClose: Boolean;
    procedure CloseConn;
    function ReadNextChunkSize(out Size: Int64): Boolean;
    procedure ReadAndDiscardTrailer;
    function GetChunkLeft(out Left: Int64): Boolean;
    function ReadChunked(Amt: Int64): TByteArray;
    function ReadIntoChunked(Buf: PByte; Count: SizeInt): SizeInt;
    function SafeRead(Amt: Int64): TByteArray;
    function SafeReadInto(Buf: PByte; Count: SizeInt): SizeInt;
    function Read1Chunked(N: Int64): TByteArray;
    function PeekChunked(N: Int64): TByteArray;
    function GetHeaders: THTTPMessage;
    function GetUrl: string;
    procedure SetUrl(const AUrl: string);
  public
    { HTTPResponse(sock, debuglevel, method); '' for no method }
    constructor Create(Sock: TPySocket; ADebugLevel: Integer = 0;
      const AMethod: string = '');
    destructor Destroy; override;
    function PyClass: string; override;
    { begin() }
    procedure BeginResponse;
    procedure Close; override;
    procedure Flush; override;
    function Readable: Boolean; override;
    function IsClosed: Boolean;
    { read(amt); a negative Size is None }
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function Peek(Size: Int64 = -1): TByteArray; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
    function HasPeek: Boolean; override;
    function HasRead1: Boolean; override;
    function Fileno: PtrInt; override;
    { getheader(name, default): False for None }
    function TryGetHeader(const HName: string; out Value: string): Boolean;
    function GetHeader(const HName: string; const Default: string = ''):
      string;
    { getheaders(): the names and the values }
    procedure GetHeaderList(out Names, Values: TStringArray);
    function Info: THTTPMessage;
    function GetCode: Integer;
    { the file under the response; nil once it is closed }
    property Fp: TBinaryIOBase read FFp;
    property DebugLevel: Integer read FDebugLevel;
    property Method: string read FMethod;
    { headers and msg; nil before begin() }
    property Headers: THTTPMessage read GetHeaders;
    property Msg: THTTPMessage read GetHeaders;
    property Version: Integer read FVersion;
    property Status: Integer read FStatus;
    property Code: Integer read FStatus;
    property Reason: string read FReason;
    property Chunked: Boolean read FChunked;
    property ChunkLeft: Int64 read FChunkLeft;
    { chunk_left is None }
    property ChunkLeftNone: Boolean read FChunkNone;
    property Length: Int64 read FLength;
    property WillClose: Boolean read FWillClose;
    { geturl(); without one, AttributeError as in Python }
    property Url: string read GetUrl write SetUrl;
    property OnDebug: THTTPDebugEvent read FOnDebug write FOnDebug;
  end;

  THTTPValueKind = (hvText, hvBytes, hvInt);

  { a header value: str, bytes or int }
  THTTPValue = record
    Kind: THTTPValueKind;
    S: RawByteString;
    I: Int64;
  end;

  THTTPHeader = record
    Name: string;
    Value: THTTPValue;
  end;

  THTTPBodyKind = (bkNone, bkBytes, bkText, bkFile, bkTextFile, bkChunks);

  { a body: see the header. The files stay the caller's. }
  THTTPBody = record
    Kind: THTTPBodyKind;
    Data: RawByteString;
    BinaryFile: TBinaryIOBase;
    TextFile: TTextIOBase;
    Chunks: TStringArray;
  end;

  { HTTPConnection }
  THTTPConnection = class
  private
    FTimeout: Double;
    FSourceAddress: TSockAddress;
    FBlockSize: Integer;
    FSock: TPySocket;
    FBuffer: TStringArray;
    FResponse: THTTPResponse;
    FState: string;
    FMethod: string;
    FTunnelHost: string;
    FTunnelPort: Integer;
    FTunnelHeaders: array of THTTPHeader;
    FRawProxyHeaders: TStringArray;
    FHasProxyHeaders: Boolean;
    FHost: string;
    FPort: Integer;
    FDebugLevel: Integer;
    FAutoOpen: Boolean;
    FHttpVsn: Integer;
    FHttpVsnStr: string;
    FOnDebug: THTTPDebugEvent;
    procedure Debug(const Line: string);
    procedure GetHostPort(const AHost: string; APort: Integer;
      out OutHost: string; out OutPort: Integer);
    procedure Tunnel;
    procedure Output(const S: RawByteString);
    procedure SendOutput(const Body: THTTPBody; EncodeChunked: Boolean);
    procedure SendRequest(const Method, Url: string; const Body: THTTPBody;
      const Headers: array of THTTPHeader; EncodeChunked: Boolean);
    procedure ForgetResponse;
    procedure ValidateMethod(const Method: string);
    procedure ValidatePath(const Url: string);
    procedure ValidateHost(const AHost: string);
  protected
    { default_port }
    function DefaultPort: Integer; virtual;
    { _create_connection((host, port), timeout, source_address) }
    function CreateConnection: TPySocket; virtual;
    { response_class(sock, debuglevel, method) }
    function NewResponse(Sock: TPySocket; ADebugLevel: Integer;
      const AMethod: string): THTTPResponse; virtual;
    { the socket, which Connect sets }
    procedure SetSock(ASock: TPySocket);
  public
    constructor Create(const AHost: string; APort: Integer = -1;
      const ATimeout: Double = TimeoutDefault; ABlockSize: Integer = 8192);
    { closes the socket, but not a response that is still open }
    destructor Destroy; override;
    procedure SetTunnel(const AHost: string; APort: Integer = -1); overload;
    procedure SetTunnel(const AHost: string; APort: Integer;
      const Headers: array of THTTPHeader); overload;
    { get_proxy_response_headers(); nil for None, else the caller's }
    function GetProxyResponseHeaders: THTTPMessage;
    procedure SetDebuglevel(Level: Integer);
    procedure Connect; virtual;
    procedure Close;
    procedure Send(const Data: RawByteString); overload;
    procedure Send(const Body: THTTPBody); overload;
    procedure PutRequest(const Method, Url: string; SkipHost: Boolean = False;
      SkipAcceptEncoding: Boolean = False);
    procedure PutHeader(const Header: THTTPValue;
      const Values: array of THTTPValue); overload;
    procedure PutHeader(const Header: string;
      const Values: array of THTTPValue); overload;
    procedure PutHeader(const Header, Value: string); overload;
    procedure EndHeaders; overload;
    procedure EndHeaders(const Body: THTTPBody;
      EncodeChunked: Boolean = False); overload;
    procedure Request(const Method, Url: string); overload;
    procedure Request(const Method, Url: string; const Body: THTTPBody;
      EncodeChunked: Boolean = False); overload;
    procedure Request(const Method, Url: string; const Body: THTTPBody;
      const Headers: array of THTTPHeader;
      EncodeChunked: Boolean = False); overload;
    function GetResponse: THTTPResponse;
    property Host: string read FHost;
    property Port: Integer read FPort;
    property Timeout: Double read FTimeout write FTimeout;
    property SourceAddress: TSockAddress read FSourceAddress
      write FSourceAddress;
    property BlockSize: Integer read FBlockSize write FBlockSize;
    { nil until connected, and after Close }
    property Sock: TPySocket read FSock;
    property DebugLevel: Integer read FDebugLevel;
    property AutoOpen: Boolean read FAutoOpen write FAutoOpen;
    { _http_vsn and _http_vsn_str }
    property HttpVsn: Integer read FHttpVsn write FHttpVsn;
    property HttpVsnStr: string read FHttpVsnStr write FHttpVsnStr;
    { __state }
    property State: string read FState;
    { '' and -1 without a tunnel }
    property TunnelHost: string read FTunnelHost;
    property TunnelPort: Integer read FTunnelPort;
    property OnDebug: THTTPDebugEvent read FOnDebug write FOnDebug;
  end;

  { HTTPSConnection }
  THTTPSConnection = class(THTTPConnection)
  private
    FContext: TSSLContext;
    FOwnContext: TSSLContext;
  protected
    function DefaultPort: Integer; override;
  public
    { the context stays the caller's and must outlive the connection; nil
      for _create_https_context }
    constructor Create(const AHost: string; APort: Integer = -1;
      const ATimeout: Double = TimeoutDefault; AContext: TSSLContext = nil;
      ABlockSize: Integer = 8192);
    destructor Destroy; override;
    procedure Connect; override;
    property Context: TSSLContext read FContext;
  end;

function HText(const S: string): THTTPValue;
function HBytes(const S: RawByteString): THTTPValue;
function HInt(I: Int64): THTTPValue;
function Header(const Name: string; const Value: THTTPValue): THTTPHeader;
  overload;
function Header(const Name, Value: string): THTTPHeader; overload;

function NoBody: THTTPBody;
function BytesBody(const Data: RawByteString): THTTPBody;
function TextBody(const Text: string): THTTPBody;
function FileBody(F: TBinaryIOBase): THTTPBody;
function TextFileBody(F: TTextIOBase): THTTPBody;
function ChunksBody(const Chunks: array of RawByteString): THTTPBody;

{ _read_headers(fp): the lines as they came, bytes }
function ReadHeaders(Fp: TBinaryIOBase): TStringArray;
{ _parse_header_lines(lines) }
function ParseHeaderLines(const Lines: TStringArray): THTTPMessage;
{ parse_headers(fp) }
function ParseHeaders(Fp: TBinaryIOBase): THTTPMessage;
{ True for BadStatusLine and RemoteDisconnected }
function IsBadStatusLine(E: Exception): Boolean;
{ _create_https_context(http_version) }
function CreateHttpsContext(HttpVersion: Integer): TSSLContext;

{ str(b, 'iso-8859-1'), as UTF-8 text; http.server uses it too }
function Latin1Text(const S: RawByteString): string;
{ the code points of UTF-8 text; a byte that is not part of a character
  is the surrogate of surrogateescape }
function CodePoints(const S: string): TIntArray;
{ s.encode('latin-1') or s.encode('ascii'), strict }
function EncodeText(const S: string; Ascii: Boolean = False): RawByteString;
{ repr() of a body, for the debug output and the audit events }
function BodyRepr(const Body: THTTPBody): string;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} StringX, Codecs, Encodings, UrlParser;

const
  MIN_READ_BUF_SIZE = 1 shl 20;
  {$IFDEF WINDOWS}
  { the number that Windows has for it }
  ENOPROTOOPT = 109;
  {$ELSE}
  ENOPROTOOPT = ESysENOPROTOOPT;
  {$ENDIF}

{ ---- bytes and text ---- }

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  { empty text has no first character }
  SetLength(Result, System.Length(S));
  if S <> '' then
    Move(S[1], Result[0], System.Length(S));
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, System.Length(B));
  { the same for nil }
  if B <> nil then
    Move(B[0], Result[1], System.Length(B));
end;

procedure AddBytes(var A: TByteArray; const B: TByteArray);
var
  N: SizeInt;
begin
  if B = nil then
    Exit;
  { the old length is where the new part begins }
  N := System.Length(A);
  SetLength(A, N + System.Length(B));
  Move(B[0], A[N], System.Length(B));
end;

function Utf8Of(Cp: Integer): string;
begin
  { the number of bytes depends on the size of the code }
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ the characters that Python decodes from ISO-8859-1, as UTF-8 }
function Latin1Text(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to System.Length(S) do
    if Ord(S[I]) < $80 then
      Result := Result + S[I]
    else
      Result := Result + Utf8Of(Ord(S[I]));
end;

{ the code points of UTF-8 text; a byte that is not part of a character
  is the surrogate of surrogateescape }
function CodePoints(const S: string): TIntArray;
var
  I, N, Need, Cp, J: Integer;
  B: Byte;
  Ok: Boolean;
begin
  Result := nil;
  { there are never more characters than bytes }
  SetLength(Result, System.Length(S));
  N := 0;
  I := 1;
  while I <= System.Length(S) do
  begin
    B := Ord(S[I]);
    Need := 0;
    Cp := B;
    { the first byte tells how many follow }
    if B >= $F0 then
    begin
      Need := 3;
      Cp := B and 7;
    end
    else if B >= $E0 then
    begin
      Need := 2;
      Cp := B and 15;
    end
    { $C0 and $C1 would only begin forms that are too long }
    else if B >= $C2 then
    begin
      Need := 1;
      Cp := B and 31;
    end;
    Ok := (B < $80) or ((Need > 0) and (B <= $F4) and
      (I + Need <= System.Length(S)));
    if Ok and (Need > 0) then
    begin
      for J := 1 to Need do
        { every byte after the first has the bits 10 in front }
        if (Ord(S[I + J]) and $C0) <> $80 then
          Ok := False
        else
          Cp := (Cp shl 6) or (Ord(S[I + J]) and $3F);
      if Ok then
        { not allowed: a form that is too long, a surrogate, or a number too
          large }
        Ok := not (((Need = 2) and (Cp < $800)) or
          ((Need = 3) and ((Cp < $10000) or (Cp > $10FFFF))) or
          ((Cp >= $D800) and (Cp <= $DFFF)));
    end;
    if not Ok then
    begin
      { Python keeps the byte this way }
      Result[N] := $DC00 + B;
      Inc(I);
    end
    else
    begin
      Result[N] := Cp;
      Inc(I, Need + 1);
    end;
    Inc(N);
  end;
  SetLength(Result, N);
end;

function CharEscape(Cp: Integer): string;
begin
  if Cp < $100 then
    Result := '\x' + LowerCase(IntToHex(Cp, 2))
  else if Cp < $10000 then
    Result := '\u' + LowerCase(IntToHex(Cp, 4))
  else
    Result := '\U' + LowerCase(IntToHex(Cp, 8));
end;

function TextOfCps(const Cps: TIntArray; Start, Stop: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := Start to Stop - 1 do
    { back to the byte that it was }
    if (Cps[I] >= $DC80) and (Cps[I] <= $DCFF) then
      Result := Result + Chr(Cps[I] - $DC00)
    else
      Result := Result + Utf8Of(Cps[I]);
end;

procedure RaiseEncode(const Codec: string; Start, Stop: Integer;
  const Cps: TIntArray; const Reason: string);
begin
  if Stop = Start + 1 then
    raise ECodecsUnicodeEncodeError.Create(Format(
      '''%s'' codec can''t encode character ''%s'' in position %d: %s',
      [Codec, CharEscape(Cps[Start]), Start, Reason]))
  else
    raise ECodecsUnicodeEncodeError.Create(Format(
      '''%s'' codec can''t encode characters in position %d-%d: %s',
      [Codec, Start, Stop - 1, Reason]));
end;

{ the first run of characters at or above Limit, as the strict encoders
  of CPython find it; False if there is none }
function BadRun(const Cps: TIntArray; Limit: Integer;
  out Start, Stop: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Start := 0;
  Stop := 0;
  for I := 0 to High(Cps) do
    if Cps[I] >= Limit then
    begin
      Start := I;
      Stop := I + 1;
      { the run goes on while the characters are bad }
      while (Stop <= High(Cps)) and (Cps[Stop] >= Limit) do
        Inc(Stop);
      Exit(True);
    end;
end;

function Narrow(const Cps: TIntArray): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, System.Length(Cps));
  for I := 0 to High(Cps) do
    { all are below 256 here }
    Result[I + 1] := Chr(Cps[I]);
end;

{ s.encode('latin-1') or s.encode('ascii') }
function EncodeText(const S: string; Ascii: Boolean = False): RawByteString;
var
  Cps: TIntArray;
  Start, Stop: Integer;
begin
  Cps := CodePoints(S);
  if Ascii then
  begin
    if BadRun(Cps, 128, Start, Stop) then
      RaiseEncode('ascii', Start, Stop, Cps, 'ordinal not in range(128)');
  end
  else if BadRun(Cps, 256, Start, Stop) then
    RaiseEncode('latin-1', Start, Stop, Cps, 'ordinal not in range(256)');
  Result := Narrow(Cps);
end;

{ repr() of a str, cut to N characters as %.Nr does }
function ReprCut(const S: string; N: Integer): string;
var
  Cps: TIntArray;
begin
  Cps := CodePoints(PythonReprStr(S));
  { cut by characters, not by bytes }
  if System.Length(Cps) > N then
    SetLength(Cps, N);
  Result := TextOfCps(Cps, 0, System.Length(Cps));
end;

{ _encode(data, name) }
function EncodeNamed(const Data, Name: string): RawByteString;
var
  Cps: TIntArray;
  Start, Stop: Integer;
  Title: string;
begin
  Cps := CodePoints(Data);
  if BadRun(Cps, 256, Start, Stop) then
  begin
    { the first letter large, as str.title() makes it }
    Title := UpperCase(Copy(Name, 1, 1)) + LowerCase(Copy(Name, 2, MaxInt));
    RaiseEncode('latin-1', Start, Stop, Cps, Format(
      '%s (%s) is not valid Latin-1. Use %s.encode(''utf-8'') if you ' +
      'want to send it encoded in UTF-8.',
      [Title, ReprCut(TextOfCps(Cps, Start, Stop), 20), Name]));
  end;
  Result := Narrow(Cps);
end;

function ReprList(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprBytes(A[I]);
  end;
  Result := Result + ']';
end;

function LowerAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function UpperAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if Result[I] in ['a'..'z'] then
      Result[I] := Chr(Ord(Result[I]) - 32);
end;

{ str.isspace() of a character decoded from ISO-8859-1 }
function Latin1Space(C: Char): Boolean;
begin
  Result := C in [#9..#13, #28..#32, #$85, #$A0];
end;

function Latin1Strip(const S: RawByteString): RawByteString;
var
  I, J: Integer;
begin
  I := 1;
  J := System.Length(S);
  while (I <= J) and Latin1Space(S[I]) do
    Inc(I);
  while (J >= I) and Latin1Space(S[J]) do
    Dec(J);
  Result := Copy(S, I, J - I + 1);
end;

{ str.split(None, MaxSplit) of ISO-8859-1 text }
function Latin1Split(const S: RawByteString; MaxSplit: Integer):
  TStringArray;
var
  I, J, N: Integer;
begin
  Result := nil;
  N := System.Length(S);
  I := 1;
  { one word for each split }
  while MaxSplit > 0 do
  begin
    Dec(MaxSplit);
    while (I <= N) and Latin1Space(S[I]) do
      Inc(I);
    if I > N then
      Exit;
    J := I;
    while (I <= N) and not Latin1Space(S[I]) do
      Inc(I);
    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := Copy(S, J, I - J);
  end;
  { the rest is one word, with the spaces inside it }
  if I <= N then
  begin
    while (I <= N) and Latin1Space(S[I]) do
      Inc(I);
    if I <= N then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Copy(S, I, MaxInt);
    end;
  end;
end;

{ int(S, Base) for Base 10 or 16; S is bytes, or with IsStr a str decoded
  from ISO-8859-1. False for ValueError; past Int64, OverflowError. }
function PyIntOf(const S: RawByteString; Base: Integer; IsStr: Boolean;
  out V: Int64): Boolean;
var
  I, J, D: Integer;
  Neg, Digit, Under: Boolean;
  U: QWord;
  C: Char;

  function Space(Ch: Char): Boolean;
  begin
    Result := (Ch in [#9..#13, ' ']) or (IsStr and (Ch in [#$85, #$A0]));
  end;

begin
  Result := False;
  V := 0;
  I := 1;
  J := System.Length(S);
  while (I <= J) and Space(S[I]) do
    Inc(I);
  while (J >= I) and Space(S[J]) do
    Dec(J);
  if I > J then
    Exit;
  Neg := S[I] = '-';
  if S[I] in ['+', '-'] then
    Inc(I);
  { after the prefix of base 16, an underscore may come first }
  Under := False;
  if (Base = 16) and (I + 1 <= J) and (S[I] = '0') and
    (S[I + 1] in ['x', 'X']) then
  begin
    { skip 0x }
    Inc(I, 2);
    Under := True;
  end;
  if I > J then
    Exit;
  U := 0;
  Digit := False;
  while I <= J do
  begin
    C := S[I];
    if C = '_' then
    begin
      { one underscore may stand between two digits only }
      if not (Digit or Under) or (I = J) then
        Exit;
      Digit := False;
      Under := False;
      Inc(I);
      Continue;
    end;
    case C of
      '0'..'9': D := Ord(C) - 48;
      'a'..'f': D := Ord(C) - 87;
      'A'..'F': D := Ord(C) - 55;
    else
      { no digit at all }
      D := 99;
    end;
    if D >= Base then
      Exit;
    { the largest number is one more below zero than above }
    if U > (QWord(High(Int64)) + 1 - QWord(D)) div QWord(Base) then
      raise EPyOverflowError.Create('Python int too large to convert to ' +
        'C ssize_t');
    U := U * QWord(Base) + QWord(D);
    Digit := True;
    Under := False;
    Inc(I);
  end;
  if not Digit then
    Exit;
  if Neg then
  begin
    { this one has no positive form }
    if U = QWord(High(Int64)) + 1 then
      V := Low(Int64)
    else
      V := -Int64(U);
  end
  else
  begin
    if U > QWord(High(Int64)) then
      raise EPyOverflowError.Create('Python int too large to convert to ' +
        'C ssize_t');
    V := Int64(U);
  end;
  Result := True;
end;

{ the characters of [\x00-\x20\x7f] or [\x00-\x1f] in text; '' if none }
function FindControl(const S: string; Space: Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to System.Length(S) do
    if (S[I] < #32) or (Space and ((S[I] = ' ') or (S[I] = #127))) then
      Exit(S[I]);
end;

{ ---- values and bodies ---- }

function HText(const S: string): THTTPValue;
begin
  Result.Kind := hvText;
  Result.S := S;
  Result.I := 0;
end;

function HBytes(const S: RawByteString): THTTPValue;
begin
  Result.Kind := hvBytes;
  Result.S := S;
  Result.I := 0;
end;

function HInt(I: Int64): THTTPValue;
begin
  Result.Kind := hvInt;
  Result.S := '';
  { the text is used for the other kinds only }
  Result.I := I;
end;

function Header(const Name: string; const Value: THTTPValue): THTTPHeader;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

function Header(const Name, Value: string): THTTPHeader;
begin
  Result := Header(Name, HText(Value));
end;

function NoBody: THTTPBody;
begin
  Result.Kind := bkNone;
  Result.Data := '';
  Result.BinaryFile := nil;
  Result.TextFile := nil;
  Result.Chunks := nil;
end;

function BytesBody(const Data: RawByteString): THTTPBody;
begin
  { start from the empty one, so that all fields are set }
  Result := NoBody;
  Result.Kind := bkBytes;
  Result.Data := Data;
end;

function TextBody(const Text: string): THTTPBody;
begin
  Result := NoBody;
  Result.Kind := bkText;
  Result.Data := Text;
end;

function FileBody(F: TBinaryIOBase): THTTPBody;
begin
  Result := NoBody;
  Result.Kind := bkFile;
  Result.BinaryFile := F;
end;

function TextFileBody(F: TTextIOBase): THTTPBody;
begin
  Result := NoBody;
  Result.Kind := bkTextFile;
  Result.TextFile := F;
end;

function ChunksBody(const Chunks: array of RawByteString): THTTPBody;
var
  I: Integer;
begin
  Result := NoBody;
  Result.Kind := bkChunks;
  SetLength(Result.Chunks, System.Length(Chunks));
  for I := 0 to High(Chunks) do
    { a copy, as an open array ends with the call }
    Result.Chunks[I] := Chunks[I];
end;

{ repr() of a body }
function BodyRepr(const Body: THTTPBody): string;
begin
  case Body.Kind of
    bkNone: Result := 'None';
    bkBytes: Result := PythonReprBytes(Body.Data);
    bkText: Result := PythonReprStr(Body.Data);
    bkFile: Result := '<' + Body.BinaryFile.PyClass + ' object>';
    bkTextFile: Result := '<' + Body.TextFile.PyClass + ' object>';
  else
    Result := ReprList(Body.Chunks);
  end;
end;

{ ---- exceptions ---- }

function EHTTPException.PyName: string;
begin
  Result := 'HTTPException';
end;

function EHTTPNotConnected.PyName: string;
begin
  Result := 'NotConnected';
end;

function EHTTPInvalidURL.PyName: string;
begin
  Result := 'InvalidURL';
end;

constructor EHTTPUnknownProtocol.Create(const AVersion: string);
begin
  inherited Create(AVersion);
  Version := AVersion;
end;

function EHTTPUnknownProtocol.PyName: string;
begin
  Result := 'UnknownProtocol';
end;

function EHTTPUnknownTransferEncoding.PyName: string;
begin
  Result := 'UnknownTransferEncoding';
end;

function EHTTPUnimplementedFileMode.PyName: string;
begin
  Result := 'UnimplementedFileMode';
end;

constructor EHTTPIncompleteRead.Create(const APartial: TByteArray;
  AExpected: Int64);
var
  E: string;
begin
  Partial := System.Copy(APartial);
  Expected := AExpected;
  { -1 tells that nobody knows how many bytes were missing }
  if Expected >= 0 then
    E := Format(', %d more expected', [Expected])
  else
    E := '';
  inherited Create(Format('IncompleteRead(%d bytes read%s)',
    [System.Length(Partial), E]));
end;

function EHTTPIncompleteRead.PyName: string;
begin
  Result := 'IncompleteRead';
end;

function EHTTPImproperConnectionState.PyName: string;
begin
  Result := 'ImproperConnectionState';
end;

function EHTTPCannotSendRequest.PyName: string;
begin
  Result := 'CannotSendRequest';
end;

function EHTTPCannotSendHeader.PyName: string;
begin
  Result := 'CannotSendHeader';
end;

function EHTTPResponseNotReady.PyName: string;
begin
  Result := 'ResponseNotReady';
end;

constructor EHTTPBadStatusLine.Create(const ALine: string);
begin
  if ALine = '' then
    { an empty line shows as two quotes }
    Line := ''''''
  else
    Line := ALine;
  inherited Create(Line);
end;

function EHTTPBadStatusLine.PyName: string;
begin
  Result := 'BadStatusLine';
end;

constructor EHTTPLineTooLong.Create(const LineType: string);
begin
  inherited Create(Format('got more than %d bytes when reading %s',
    [HttpMaxLine, LineType]));
end;

function EHTTPLineTooLong.PyName: string;
begin
  Result := 'LineTooLong';
end;

constructor ERemoteDisconnected.Create(const Msg: string);
begin
  inherited Create(Msg);
  Line := '''''';
end;

function ERemoteDisconnected.PyName: string;
begin
  Result := 'RemoteDisconnected';
end;

function IsBadStatusLine(E: Exception): Boolean;
begin
  { in Python the second is a class below the first }
  Result := (E is EHTTPBadStatusLine) or (E is ERemoteDisconnected);
end;

{ ---- HTTPMessage ---- }

function THTTPMessage.GetCount: Integer;
begin
  Result := System.Length(FNames);
end;

procedure THTTPMessage.SetRaw(const Name, Value: string);
var
  N: Integer;
begin
  N := System.Length(FNames);
  SetLength(FNames, N + 1);
  SetLength(FValues, N + 1);
  FNames[N] := Name;
  FValues[N] := Value;
end;

function THTTPMessage.TryGet(const Name: string; out Value: string): Boolean;
var
  I: Integer;
  L: string;
begin
  { the case of a name does not matter }
  L := LowerAscii(Name);
  { the first one with this name counts }
  for I := 0 to High(FNames) do
    if LowerAscii(FNames[I]) = L then
    begin
      Value := FValues[I];
      Exit(True);
    end;
  Value := '';
  Result := False;
end;

function THTTPMessage.Get(const Name: string; const FailObj: string): string;
begin
  if not TryGet(Name, Result) then
    Result := FailObj;
end;

function THTTPMessage.GetAll(const Name: string): TStringArray;
var
  I: Integer;
  L: string;
begin
  Result := nil;
  L := LowerAscii(Name);
  for I := 0 to High(FNames) do
    if LowerAscii(FNames[I]) = L then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := FValues[I];
    end;
end;

function THTTPMessage.Contains(const Name: string): Boolean;
var
  V: string;
begin
  Result := TryGet(Name, V);
end;

function THTTPMessage.Keys: TStringArray;
begin
  Result := System.Copy(FNames);
end;

function THTTPMessage.Values: TStringArray;
begin
  Result := System.Copy(FValues);
end;

function THTTPMessage.NameAt(I: Integer): string;
begin
  Result := FNames[I];
end;

function THTTPMessage.ValueAt(I: Integer): string;
begin
  Result := FValues[I];
end;

function THTTPMessage.GetAllMatchingHeaders(const Name: string):
  TStringArray;
var
  L, Line: string;
  N, I, K: Integer;
  Hit: Boolean;
begin
  Result := nil;
  { Python compares with the colon, so nothing is found; kept as it is }
  L := LowerAscii(Name) + ':';
  N := System.Length(CodePoints(L));
  Hit := False;
  for I := 0 to High(FNames) do
  begin
    Line := FNames[I];
    K := System.Length(CodePoints(Line));
    if K > N then
      K := N;
    if LowerAscii(TextOfCps(CodePoints(Line), 0, K)) = L then
      Hit := True
    { a line that begins with a space belongs to the one before }
    else if not ((Line <> '') and (Line[1] in [#9..#13, #28..#32])) then
      Hit := False;
    if Hit then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Line;
    end;
  end;
end;

{ ---- parse_headers ---- }

function ReadHeaders(Fp: TBinaryIOBase): TStringArray;
var
  Line: RawByteString;
begin
  Result := nil;
  while True do
  begin
    { one byte more than allowed shows that the line is too long }
    Line := StrOf(Fp.ReadLine(HttpMaxLine + 1));
    if System.Length(Line) > HttpMaxLine then
      raise EHTTPLineTooLong.Create('header line');
    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := Line;
    if System.Length(Result) > HttpMaxHeaders then
      raise EHTTPException.CreateFmt('got more than %d headers',
        [HttpMaxHeaders]);
    { an empty line ends the headers; so does the end of the data }
    if (Line = #13#10) or (Line = #10) or (Line = '') then
      Break;
  end;
end;

{ headerRE of feedparser: ^(From |[\041-\071\073-\176]*:|[\t ]) }
function IsHeaderLine(const Line: RawByteString): Boolean;
var
  I: Integer;
begin
  if Copy(Line, 1, 5) = 'From ' then
    Exit(True);
  if (Line <> '') and (Line[1] in [#9, ' ']) then
    Exit(True);
  for I := 1 to System.Length(Line) do
    { a name, then a colon }
    if Line[I] = ':' then
      Exit(True)
    else if not (Line[I] in [#33..#57, #59..#126]) then
      Exit(False);
  Result := False;
end;

{ the string cracked into lines at \r\n, \r and \n, which stay }
function CrackLines(const S: RawByteString): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := System.Length(S);
  Start := 1;
  I := 1;
  while I <= N do
  begin
    if (S[I] = #13) or (S[I] = #10) then
    begin
      { both together are one line end }
      if (S[I] = #13) and (I < N) and (S[I + 1] = #10) then
        Inc(I);
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start + 1);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if Start <= N then
  begin
    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, MaxInt);
  end;
end;

function StripEol(const S: RawByteString): RawByteString;
var
  N: Integer;
begin
  N := System.Length(S);
  while (N > 0) and (S[N] in [#13, #10]) do
    Dec(N);
  Result := Copy(S, 1, N);
end;

{ the compat32 header_source_parse }
procedure SourceParse(Msg: THTTPMessage; const Lines: TStringArray);
var
  First, Value: RawByteString;
  I: Integer;
begin
  First := Lines[0];
  { the name ends at the first colon }
  I := Pos(':', First);
  Value := Copy(First, I + 1, MaxInt);
  { spaces before the value do not count }
  while (Value <> '') and (Value[1] in [' ', #9]) do
    Delete(Value, 1, 1);
  for I := 1 to High(Lines) do
    { the lines of a long value stay as they are }
    Value := Value + Lines[I];
  Msg.SetRaw(Latin1Text(Copy(First, 1, Pos(':', First) - 1)),
    Latin1Text(StripEol(Value)));
end;

function ParseHeaderLines(const Lines: TStringArray): THTTPMessage;
var
  All: RawByteString;
  Cracked, Heads, LastValue: TStringArray;
  I, N: Integer;
  Line: RawByteString;
  LastHeader: Boolean;
begin
  All := '';
  for I := 0 to High(Lines) do
    All := All + Lines[I];
  { a lone CR inside a header ends a line too }
  Cracked := CrackLines(All);
  { the headers run up to the first line that is not one }
  N := 0;
  while (N <= High(Cracked)) and IsHeaderLine(Cracked[N]) do
    Inc(N);
  Heads := System.Copy(Cracked, 0, N);
  Result := THTTPMessage.Create;
  try
    LastHeader := False;
    LastValue := nil;
    for I := 0 to High(Heads) do
    begin
      Line := Heads[I];
      if Line[1] in [' ', #9] then
      begin
        { a continuation; one on the first line is a defect }
        if LastHeader then
        begin
          SetLength(LastValue, System.Length(LastValue) + 1);
          LastValue[High(LastValue)] := Line;
        end;
        Continue;
      end;
      { a new header begins, so the one before is complete }
      if LastHeader then
      begin
        SourceParse(Result, LastValue);
        LastHeader := False;
        LastValue := nil;
      end;
      if Copy(Line, 1, 5) = 'From ' then
      begin
        if I = 0 then
          Result.FUnixFrom := Latin1Text(StripEol(Line))
        else if I = High(Heads) then
          { the first line of the body }
          Exit;
        { else a misplaced envelope header, a defect }
        Continue;
      end;
      { a colon first is a defect: no header name }
      if Line[1] = ':' then
        Continue;
      LastHeader := True;
      LastValue := nil;
      SetLength(LastValue, 1);
      LastValue[0] := Line;
    end;
    { the last one }
    if LastHeader then
      SourceParse(Result, LastValue);
  except
    Result.Free;
    raise;
  end;
end;

function ParseHeaders(Fp: TBinaryIOBase): THTTPMessage;
begin
  Result := ParseHeaderLines(ReadHeaders(Fp));
end;

{ ---- HTTPResponse ---- }

constructor THTTPResponse.Create(Sock: TPySocket; ADebugLevel: Integer;
  const AMethod: string);
begin
  inherited Create;
  if Sock = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''makefile''');
  { the response reads through a file of its own }
  FFp := Sock.MakeBinary('rb');
  FDebugLevel := ADebugLevel;
  FMethod := AMethod;
  FHeaders := nil;
  { not known until the headers are read }
  FVersion := -1;
  FStatus := -1;
  FReason := 'UNKNOWN';
  FChunked := False;
  FChunkLeft := 0;
  FChunkNone := True;
  FLength := -1;
  FWillClose := False;
end;

destructor THTTPResponse.Destroy;
begin
  inherited Destroy;
  { the connection must not use this response any more }
  if FConn <> nil then
    FConn.ForgetResponse;
  if FFp <> nil then
    try
      CloseConn;
    except
      on E: Exception do
        { a destructor does not raise };
    end;
  FHeaders.Free;
end;

function THTTPResponse.PyClass: string;
begin
  Result := 'http.client.HTTPResponse';
end;

procedure THTTPResponse.Debug(const Line: string);
begin
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    System.Flush(Output);
  end;
end;

procedure THTTPResponse.ReadStatus(out Version: string; out Status: Integer;
  out Reason: string);
var
  Line: RawByteString;
  Parts: TStringArray;
  V: Int64;
begin
  { the status line, such as HTTP/1.1 200 OK }
  Line := StrOf(FFp.ReadLine(HttpMaxLine + 1));
  if System.Length(Line) > HttpMaxLine then
    raise EHTTPLineTooLong.Create('status line');
  if FDebugLevel > 0 then
    Debug('reply: ' + PythonReprStr(Latin1Text(Line)));
  if Line = '' then
    { Presumably, the server closed the connection before sending a valid
      response. }
    raise ERemoteDisconnected.Create('Remote end closed connection ' +
      'without response');
  { the reason may have spaces, so split twice only }
  Parts := Latin1Split(Line, 2);
  Reason := '';
  Status := 0;
  if System.Length(Parts) = 3 then
  begin
    Version := Parts[0];
    Reason := Parts[2];
  end
  else
  begin
    { no reason, which is allowed }
    Parts := Latin1Split(Line, 1);
    if System.Length(Parts) = 2 then
      Version := Parts[0]
    else
      Version := '';
  end;
  if Copy(Version, 1, 5) <> 'HTTP/' then
  begin
    CloseConn;
    raise EHTTPBadStatusLine.Create(Latin1Text(Line));
  end;
  { The status code is a three-digit number }
  try
    if not PyIntOf(Parts[1], 10, True, V) then
      raise EHTTPBadStatusLine.Create(Latin1Text(Line));
  except
    on E: EPyOverflowError do
      raise EHTTPBadStatusLine.Create(Latin1Text(Line));
  end;
  if (V < 100) or (V > 999) then
    raise EHTTPBadStatusLine.Create(Latin1Text(Line));
  Status := V;
end;

procedure THTTPResponse.BeginResponse;
var
  AVersion, AReason, TrEnc, LengthText: string;
  AStatus, I: Integer;
  Skipped: TStringArray;
  N: Int64;
begin
  if FHeaders <> nil then
    { we've already started reading the response }
    Exit;
  { read until we get a non-100 response }
  while True do
  begin
    ReadStatus(AVersion, AStatus, AReason);
    if AStatus <> 100 then
      Break;
    { skip the header from the 100 response }
    Skipped := ReadHeaders(FFp);
    if FDebugLevel > 0 then
      Debug('headers: ' + ReprList(Skipped));
  end;
  FStatus := AStatus;
  FReason := Latin1Text(Latin1Strip(AReason));
  if (AVersion = 'HTTP/1.0') or (AVersion = 'HTTP/0.9') then
    { Some servers might still return "0.9", treat it as 1.0 anyway }
    FVersion := 10
  else if Copy(AVersion, 1, 7) = 'HTTP/1.' then
    { use HTTP/1.1 code for HTTP/1.x where x>=1 }
    FVersion := 11
  else
    raise EHTTPUnknownProtocol.Create(Latin1Text(AVersion));
  FHeaders := ParseHeaders(FFp);
  if FDebugLevel > 0 then
    for I := 0 to FHeaders.Count - 1 do
      Debug('header: ' + FHeaders.NameAt(I) + ': ' + FHeaders.ValueAt(I));
  { are we using the chunked-style of transfer encoding? }
  if FHeaders.TryGet('transfer-encoding', TrEnc) and
    { only this one word means chunks }
    (LowerAscii(TrEnc) = 'chunked') then
  begin
    FChunked := True;
    FChunkNone := True;
  end
  else
    FChunked := False;
  { will the connection close at the end of the response? }
  FWillClose := CheckClose;
  { do we have a Content-Length? NOTE: RFC 2616, S4.4, #3 says we ignore
    this if tr_enc is "chunked" }
  FLength := -1;
  LengthText := FHeaders.Get('content-length');
  if (LengthText <> '') and not FChunked then
  begin
    if not PyIntOf(EncodeText(LengthText), 10, True, N) then
      FLength := -1
    else if N < 0 then
      { ignore nonsensical negative lengths }
      FLength := -1
    else
      FLength := N;
  end
  else
    FLength := -1;
  { does the body have a fixed length? (of zero) }
  if (AStatus = 204) or (AStatus = 304) or ((AStatus >= 100) and
    (AStatus < 200)) or (FMethod = 'HEAD') then
    FLength := 0;
  { if the connection remains open, and we aren't using chunked, and a
    content-length was not provided, then assume that the connection WILL
    close. }
  if not FWillClose and not FChunked and (FLength < 0) then
    FWillClose := True;
end;

function THTTPResponse.CheckClose: Boolean;
var
  Conn, V: string;
  HasConn: Boolean;
begin
  { a header without a value counts as none }
  HasConn := FHeaders.TryGet('connection', Conn) and (Conn <> '');
  if FVersion = 11 then
  begin
    { An HTTP/1.1 proxy is assumed to stay open unless explicitly closed. }
    Exit(HasConn and (Pos('close', LowerAscii(Conn)) > 0));
  end;
  { Some HTTP/1.0 implementations have support for persistent connections,
    using rules different than HTTP/1.1. }
  { For older HTTP, Keep-Alive indicates persistent connection. }
  if FHeaders.TryGet('keep-alive', V) and (V <> '') then
    Exit(False);
  { At least Akamai returns a "Connection: Keep-Alive" header, which was
    supposed to be sent by the client. }
  if HasConn and (Pos('keep-alive', LowerAscii(Conn)) > 0) then
    Exit(False);
  { Proxy-Connection is a netscape hack. }
  if FHeaders.TryGet('proxy-connection', V) and
    (Pos('keep-alive', LowerAscii(V)) > 0) then
    Exit(False);
  { otherwise, assume it will close }
  Result := True;
end;

procedure THTTPResponse.CloseConn;
var
  F: TBinaryIOBase;
begin
  { forget the file first, so that a second call does nothing }
  F := FFp;
  FFp := nil;
  try
    F.Close;
  finally
    F.Free;
  end;
end;

procedure THTTPResponse.Close;
begin
  try
    inherited Close; { set "closed" flag }
  finally
    if FFp <> nil then
      CloseConn;
  end;
end;

procedure THTTPResponse.Flush;
begin
  inherited Flush;
  if FFp <> nil then
    FFp.Flush;
end;

function THTTPResponse.Readable: Boolean;
begin
  Result := True;
end;

function THTTPResponse.IsClosed: Boolean;
begin
  { NOTE: it is possible that we will not ever call self.close(). This
    case occurs when will_close is TRUE, length is None, and we read up to
    the last byte, but NOT past it. }
  Result := FFp = nil;
end;

function THTTPResponse.HasPeek: Boolean;
begin
  Result := True;
end;

function THTTPResponse.HasRead1: Boolean;
begin
  Result := True;
end;

function THTTPResponse.TryRead(Size: Int64; out Data: TByteArray): Boolean;
var
  Amt: Int64;
begin
  Result := True;
  Data := nil;
  if FFp = nil then
    Exit;
  { there is no body after HEAD, whatever the headers say }
  if FMethod = 'HEAD' then
  begin
    CloseConn;
    Exit;
  end;
  if FChunked then
  begin
    Data := ReadChunked(Size);
    Exit;
  end;
  if Size >= 0 then
  begin
    Amt := Size;
    if (FLength >= 0) and (Amt > FLength) then
      { clip the read to the "end of response" }
      Amt := FLength;
    Data := FFp.Read(Amt);
    if (Data = nil) and (Amt <> 0) then
      { Ideally, we would raise IncompleteRead if the content-length
        wasn't satisfied, but it might break compatibility. }
      CloseConn
    else if FLength >= 0 then
    begin
      Dec(FLength, System.Length(Data));
      if FLength = 0 then
        CloseConn;
    end;
  end
  else
  begin
    { Amount is not given (unbounded read) so we must check self.length }
    if FLength < 0 then
      Data := FFp.Read(-1)
    else
    begin
      try
        Data := SafeRead(FLength);
      except
        on E: EHTTPIncompleteRead do
        begin
          CloseConn;
          raise;
        end;
      end;
      FLength := 0;
    end;
    { a later read gives nothing, as at the end of a file }
    CloseConn; { we read everything }
  end;
end;

function THTTPResponse.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  N: SizeInt;
begin
  if FFp = nil then
    Exit(0);
  if FMethod = 'HEAD' then
  begin
    CloseConn;
    Exit(0);
  end;
  if FChunked then
    Exit(ReadIntoChunked(Buf, Count));
  if (FLength >= 0) and (Count > FLength) then
    { clip the read to the "end of response" }
    Count := FLength;
  { we do not use _safe_read() here because this may be a .will_close
    connection, and the user is reading more bytes than will be provided
    (for example, reading in 1k chunks) }
  N := FFp.ReadInto(Buf, Count);
  if (N = 0) and (Count > 0) then
    { Ideally, we would raise IncompleteRead if the content-length wasn't
      satisfied, but it might break compatibility. }
    CloseConn
  else if FLength >= 0 then
  begin
    Dec(FLength, N);
    if FLength = 0 then
      CloseConn;
  end;
  Result := N;
{ what was read, which may be less than asked for }
end;

function THTTPResponse.ReadNextChunkSize(out Size: Int64): Boolean;
var
  Line: RawByteString;
  I: Integer;
begin
  { Read the next chunk size from the file; False for the ValueError of
    int() }
  Line := StrOf(FFp.ReadLine(HttpMaxLine + 1));
  if System.Length(Line) > HttpMaxLine then
    raise EHTTPLineTooLong.Create('chunk size');
  I := Pos(';', Line);
  if I > 0 then
    Line := Copy(Line, 1, I - 1); { strip chunk-extensions }
  Result := PyIntOf(Line, 16, False, Size);
  if not Result then
    { close the connection as protocol synchronisation is probably lost }
    CloseConn;
end;

procedure THTTPResponse.ReadAndDiscardTrailer;
var
  Line: RawByteString;
begin
  { read and discard trailer up to the CRLF terminator; note: we shouldn't
    have any trailers! }
  while True do
  begin
    Line := StrOf(FFp.ReadLine(HttpMaxLine + 1));
    if System.Length(Line) > HttpMaxLine then
      raise EHTTPLineTooLong.Create('trailer line');
    if Line = '' then
      { a vanishingly small number of sites EOF without sending the
        trailer }
      Break;
    if (Line = #13#10) or (Line = #10) then
      Break;
  end;
end;

function THTTPResponse.GetChunkLeft(out Left: Int64): Boolean;
begin
  { return self.chunk_left, reading a new chunk if necessary. chunk_left ==
    0: at the end of the current chunk, need to close it; chunk_left ==
    None: No current chunk, should read next. This function returns
    non-zero or None (False here) if the last chunk has been read. }
  { what is left of the chunk that is being read }
  Left := FChunkLeft;
  if FChunkNone or (Left = 0) then { Can be 0 or None }
  begin
    if not FChunkNone then
      SafeRead(2); { toss the CRLF at the end of the chunk }
    if not ReadNextChunkSize(Left) then
      raise EHTTPIncompleteRead.Create(nil);
    if Left = 0 then
    begin
      ReadAndDiscardTrailer;
      { we read everything; close the "file" }
      CloseConn;
      FChunkNone := True;
      Exit(False);
    end;
    FChunkLeft := Left;
    FChunkNone := False;
  end;
  Result := True;
end;

function THTTPResponse.ReadChunked(Amt: Int64): TByteArray;
var
  Left: Int64;
begin
  Result := nil;
  try
    while GetChunkLeft(Left) do
    begin
      { the last part that was asked for }
      if (Amt >= 0) and (Amt <= Left) then
      begin
        AddBytes(Result, SafeRead(Amt));
        FChunkLeft := Left - Amt;
        Break;
      end;
      AddBytes(Result, SafeRead(Left));
      if Amt >= 0 then
        Dec(Amt, Left);
      FChunkLeft := 0;
    end;
  except
    on E: EHTTPIncompleteRead do
      { give what was read before the data broke off }
      raise EHTTPIncompleteRead.Create(Result);
  end;
end;

{ len(b[:N]) of a buffer of Count bytes }
function SliceLen(Count, N: Int64): Int64;
begin
  { a negative end counts from the back, as in Python }
  if N < 0 then
    N := Count + N;
  if N < 0 then
    N := 0;
  if N > Count then
    N := Count;
  Result := N;
end;

function THTTPResponse.ReadIntoChunked(Buf: PByte; Count: SizeInt): SizeInt;
var
  Total, N: SizeInt;
  Left: Int64;
  P: PByte;
  Partial: TByteArray;
begin
  Total := 0;
  P := Buf;
  try
    while True do
    begin
      if not GetChunkLeft(Left) then
        Exit(Total);
      if Count <= Left then
      begin
        N := SafeReadInto(P, Count);
        FChunkLeft := Left - N;
        Exit(Total + N);
      end;
      N := SafeReadInto(P, SliceLen(Count, Left));
      { go on behind what was read }
      Inc(P, N);
      Dec(Count, N);
      Inc(Total, N);
      FChunkLeft := 0;
    end;
  except
    on E: EHTTPIncompleteRead do
    begin
      Partial := nil;
      SetLength(Partial, Total);
      if Total > 0 then
        Move(Buf^, Partial[0], Total);
      raise EHTTPIncompleteRead.Create(Partial);
    end;
  end;
end;

function THTTPResponse.SafeRead(Amt: Int64): TByteArray;
var
  CurSize, Delta: Int64;
begin
  { Read the number of bytes requested. This function should be used when
    <amt> bytes "should" be present for reading. If the bytes are truly not
    available (due to EOF), then the IncompleteRead exception can be used
    to detect the problem. }
  { a huge size may be a lie, so get the memory step by step }
  CurSize := Amt;
  if CurSize > MIN_READ_BUF_SIZE then
    CurSize := MIN_READ_BUF_SIZE;
  Result := FFp.Read(CurSize);
  if System.Length(Result) >= Amt then
    Exit;
  if System.Length(Result) < CurSize then
    { the data has ended too early }
    raise EHTTPIncompleteRead.Create(Result, Amt - System.Length(Result));
  while True do
  begin
    { double the size each time, up to what is left }
    Delta := Amt - CurSize;
    if CurSize < Delta then
      Delta := CurSize;
    AddBytes(Result, FFp.Read(Delta));
    if System.Length(Result) >= Amt then
      Exit;
    Inc(CurSize, Delta);
    if System.Length(Result) < CurSize then
      raise EHTTPIncompleteRead.Create(Result, Amt - System.Length(Result));
  end;
end;

function THTTPResponse.SafeReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  Partial: TByteArray;
begin
  { Same as _safe_read, but for reading into a buffer. }
  Result := FFp.ReadInto(Buf, Count);
  if Result < Count then
  begin
    Partial := nil;
    SetLength(Partial, Result);
    if Result > 0 then
      Move(Buf^, Partial[0], Result);
    raise EHTTPIncompleteRead.Create(Partial, Count - Result);
  end;
end;

function THTTPResponse.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
var
  N: Int64;
begin
  { Read with at most one underlying system call. If at least one byte is
    buffered, return that instead. }
  Result := True;
  Data := nil;
  { nothing more to read }
  if (FFp = nil) or (FMethod = 'HEAD') then
    Exit;
  if FChunked then
  begin
    Data := Read1Chunked(Size);
    Exit;
  end;
  { never read into the next response }
  N := Size;
  if (FLength >= 0) and ((N < 0) or (N > FLength)) then
    N := FLength;
  Data := FFp.Read1(N);
  if (Data = nil) and (N <> 0) then
    CloseConn
  else if FLength >= 0 then
  begin
    Dec(FLength, System.Length(Data));
    if FLength = 0 then
      CloseConn;
  end;
end;

function THTTPResponse.Peek(Size: Int64): TByteArray;
begin
  { Having this enables IOBase.readline() to read more than one byte at a
    time }
  if (FFp = nil) or (FMethod = 'HEAD') then
    Exit(nil);
  if FChunked then
    Exit(PeekChunked(Size));
  Result := FFp.Peek(Size);
end;

function THTTPResponse.ReadLine(Limit: Int64): TByteArray;
begin
  if (FFp = nil) or (FMethod = 'HEAD') then
    Exit(nil);
  if FChunked then
    { Fallback to IOBase readline which uses peek() and read() }
    Exit(inherited ReadLine(Limit));
  if (FLength >= 0) and ((Limit < 0) or (Limit > FLength)) then
    Limit := FLength;
  Result := FFp.ReadLine(Limit);
  if (Result = nil) and (Limit <> 0) then
    CloseConn
  else if FLength >= 0 then
  begin
    Dec(FLength, System.Length(Result));
    if FLength = 0 then
      CloseConn;
  end;
end;

function THTTPResponse.ReadLines(Hint: Int64): TBytesList;
var
  Line: TByteArray;
  N: SizeInt;
  Total: Int64;
begin
  { IOBase.readlines() over __iter__, which is the response itself and
    does not check that it is open }
  Result := nil;
  N := 0;
  Total := 0;
  while NextLine(Line) do
  begin
    if N = System.Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := Line;
    Inc(N);
    if (Hint > 0) and (System.Length(Line) > Hint - Total) then
      Break;
    Inc(Total, System.Length(Line));
  end;
  SetLength(Result, N);
end;

function THTTPResponse.Read1Chunked(N: Int64): TByteArray;
var
  Left: Int64;
begin
  { Strictly speaking, _get_chunk_left() may cause more than one read, but
    that is ok, since that is to satisfy the chunked protocol. }
  if not GetChunkLeft(Left) or (N = 0) then
    { the end, or nothing asked for }
    Exit(nil);
  if not ((0 <= N) and (N <= Left)) then
    N := Left; { if n is negative or larger than chunk_left }
  Result := FFp.Read1(N);
  Dec(FChunkLeft, System.Length(Result));
  if Result = nil then
    raise EHTTPIncompleteRead.Create(nil);
end;

function THTTPResponse.PeekChunked(N: Int64): TByteArray;
var
  Left: Int64;
  Got: Boolean;
begin
  { Strictly speaking, _get_chunk_left() may cause more than one read, but
    that is ok, since that is to satisfy the chunked protocol. }
  try
    Got := GetChunkLeft(Left);
  except
    on E: EHTTPIncompleteRead do
      Exit(nil); { peek doesn't worry about protocol }
  end;
  if not Got then
    Exit(nil); { eof }
  { peek is allowed to return more than requested. Just request the entire
    chunk, and truncate what we get. }
  Result := FFp.Peek(Left);
  SetLength(Result, SliceLen(System.Length(Result), Left));
end;

function THTTPResponse.Fileno: PtrInt;
begin
  if FFp = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''fileno''');
  Result := FFp.Fileno;
end;

function THTTPResponse.TryGetHeader(const HName: string; out Value: string):
  Boolean;
var
  All: TStringArray;
  I: Integer;
begin
  { Returns the value of the header matching *name*. If there are multiple
    matching headers, the values are combined into a single string
    separated by commas and spaces. }
  if FHeaders = nil then
    raise EHTTPResponseNotReady.Create('');
  All := FHeaders.GetAll(HName);
  Value := '';
  Result := All <> nil;
  { several headers of one name become one text }
  for I := 0 to High(All) do
  begin
    if I > 0 then
      Value := Value + ', ';
    Value := Value + All[I];
  end;
end;

function THTTPResponse.GetHeader(const HName: string; const Default: string):
  string;
begin
  if not TryGetHeader(HName, Result) then
    Result := Default;
end;

procedure THTTPResponse.GetHeaderList(out Names, Values: TStringArray);
begin
  { Return list of (header, value) tuples. }
  if FHeaders = nil then
    raise EHTTPResponseNotReady.Create('');
  Names := FHeaders.Keys;
  Values := FHeaders.Values;
end;

function THTTPResponse.Info: THTTPMessage;
begin
  Result := FHeaders;
end;

function THTTPResponse.GetHeaders: THTTPMessage;
begin
  Result := FHeaders;
end;

function THTTPResponse.GetCode: Integer;
begin
  Result := FStatus;
end;

function THTTPResponse.GetUrl: string;
begin
  if not FHasUrl then
    raise EPyAttributeError.Create(
      '''HTTPResponse'' object has no attribute ''url''');
  Result := FUrl;
end;

procedure THTTPResponse.SetUrl(const AUrl: string);
begin
  FUrl := AUrl;
  FHasUrl := True;
end;

{ ---- HTTPConnection ---- }

function CreateHttpsContext(HttpVersion: Integer): TSSLContext;
begin
  { Function also used by urllib.request to be able to set the
    check_hostname attribute on a context object. }
  Result := CreateDefaultContext;
  try
    { send ALPN extension to indicate HTTP/1.1 protocol }
    if HttpVersion = 11 then
      Result.SetAlpnProtocols(['http/1.1']);
    { enable PHA for TLS 1.3 connections if available }
    Result.PostHandshakeAuth := True;
  except
    Result.Free;
    raise;
  end;
end;

constructor THTTPConnection.Create(const AHost: string; APort: Integer;
  const ATimeout: Double; ABlockSize: Integer);
begin
  inherited Create;
  FTimeout := ATimeout;
  FSourceAddress := NoAddr;
  FBlockSize := ABlockSize;
  FSock := nil;
  FBuffer := nil;
  FResponse := nil;
  FState := CS_IDLE;
  FMethod := '';
  FTunnelHost := '';
  FTunnelPort := -1;
  FTunnelHeaders := nil;
  FHasProxyHeaders := False;
  FAutoOpen := True;
  FHttpVsn := 11;
  FHttpVsnStr := 'HTTP/1.1';
  FDebugLevel := 0;
  { the port may be part of the host }
  GetHostPort(AHost, APort, FHost, FPort);
  ValidateHost(FHost);
end;

destructor THTTPConnection.Destroy;
begin
  { the response lives on without the connection }
  if FResponse <> nil then
    FResponse.FConn := nil;
  FResponse := nil;
  if FSock <> nil then
    FSock.Release;
  FSock := nil;
  inherited Destroy;
end;

function THTTPConnection.DefaultPort: Integer;
begin
  Result := HTTP_PORT;
end;

procedure THTTPConnection.Debug(const Line: string);
begin
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    System.Flush(System.Output);
  end;
end;

procedure THTTPConnection.ForgetResponse;
begin
  if FResponse <> nil then
    FResponse.FConn := nil;
  FResponse := nil;
end;

procedure THTTPConnection.SetSock(ASock: TPySocket);
begin
  FSock := ASock;
end;

procedure THTTPConnection.SetTunnel(const AHost: string; APort: Integer);
begin
  SetTunnel(AHost, APort, []);
end;

procedure THTTPConnection.SetTunnel(const AHost: string; APort: Integer;
  const Headers: array of THTTPHeader);
var
  I: Integer;
  Found: Boolean;
  Enc: string;
begin
  if FSock <> nil then
    raise EPyRuntimeError.Create('Can''t set up tunnel for established ' +
      'connection');
  GetHostPort(AHost, APort, FTunnelHost, FTunnelPort);
  SetLength(FTunnelHeaders, System.Length(Headers));
  for I := 0 to High(Headers) do
    FTunnelHeaders[I] := Headers[I];
  { the caller may have given a Host header }
  Found := False;
  for I := 0 to High(FTunnelHeaders) do
    if LowerAscii(FTunnelHeaders[I].Name) = 'host' then
      Found := True;
  if not Found then
  begin
    { names beyond ASCII go out in their ASCII form }
    Enc := StrOf(CodecEncodeText(FTunnelHost, 'idna'));
    SetLength(FTunnelHeaders, System.Length(FTunnelHeaders) + 1);
    FTunnelHeaders[High(FTunnelHeaders)] := Header('Host',
      Format('%s:%d', [Enc, FTunnelPort]));
  end;
end;

procedure THTTPConnection.GetHostPort(const AHost: string; APort: Integer;
  out OutHost: string; out OutPort: Integer);
var
  I, J: Integer;
  H, Tail: string;
  V: Int64;
begin
  H := AHost;
  if APort < 0 then
  begin
    { the last colon, unless it is part of an address in brackets }
    I := LastDelimiter(':', H);
    J := LastDelimiter(']', H); { ipv6 addresses have [...] }
    if I > J then
    begin
      Tail := Copy(H, I + 1, MaxInt);
      if PyIntOf(EncodeText(Tail), 10, True, V) then
        APort := V
      else if Tail = '' then { http://foo.com:/ == http://foo.com/ }
        APort := DefaultPort
      else
        raise EHTTPInvalidURL.Create('nonnumeric port: ''' + Tail + '''');
      H := Copy(H, 1, I - 1);
    end
    else
      APort := DefaultPort;
  end;
  { the brackets are for the text only }
  if (H <> '') and (H[1] = '[') and (H[System.Length(H)] = ']') then
    H := Copy(H, 2, System.Length(H) - 2);
  OutHost := H;
  OutPort := APort;
end;

procedure THTTPConnection.SetDebuglevel(Level: Integer);
begin
  FDebugLevel := Level;
end;

function WrapIPv6(const Ip: RawByteString): RawByteString;
begin
  { a colon can only come from an IPv6 address }
  if (Pos(':', Ip) > 0) and (Ip[1] <> '[') then
    Result := '[' + Ip + ']'
  else
    Result := Ip;
end;

{ _strip_ipv6_iface }
function StripIPv6Iface(const EncName: RawByteString): RawByteString;
var
  I: Integer;
begin
  I := Pos('%', EncName);
  if I = 0 then
    Exit(EncName);
  Result := Copy(EncName, 1, I - 1);
  { the part after the percent sign goes, with its bracket }
  if Copy(Result, 1, 1) <> '[' then
    raise EPyAssertionError.Create(PythonReprBytes(Result));
  Result := Result + ']';
end;

procedure THTTPConnection.Tunnel;
var
  ConnectLine, All: RawByteString;
  I, Code: Integer;
  Response: THTTPResponse;
  Version, Message: string;
  Line: string;
begin
  { ask the proxy to open a line to the host }
  ConnectLine := 'CONNECT ' +
    WrapIPv6(StrOf(CodecEncodeText(FTunnelHost, 'idna'))) + ':' +
    IntToStr(FTunnelPort) + ' ' + EncodeText(FHttpVsnStr, True) + #13#10;
  All := ConnectLine;
  for I := 0 to High(FTunnelHeaders) do
    All := All + EncodeText(FTunnelHeaders[I].Name + ': ' +
      FTunnelHeaders[I].Value.S + #13#10);
  All := All + #13#10;
  Send(All);
  { only the status and the headers are read from this one }
  Response := NewResponse(FSock, 0, FMethod);
  try
    try
      Response.ReadStatus(Version, Code, Message);
      FRawProxyHeaders := ReadHeaders(Response.FFp);
      FHasProxyHeaders := True;
      if FDebugLevel > 0 then
        for I := 0 to High(FRawProxyHeaders) do
        begin
          Line := CodecDecodeBytes(BytesOf(FRawProxyHeaders[I]), 'utf-8');
          Debug('header: ' + Line);
        end;
      { the proxy did not agree }
      if Code <> 200 then
      begin
        Close;
        raise EPyOSError.Create(Format('Tunnel connection failed: %d %s',
          [Code, Latin1Text(Latin1Strip(Message))]));
      end;
    finally
      Response.Close;
    end;
  finally
    Response.Free;
  end;
end;

function THTTPConnection.GetProxyResponseHeaders: THTTPMessage;
begin
  { Returns a dictionary with the headers of the response received from the
    proxy server to the CONNECT request sent to set the tunnel. If the
    CONNECT request was not sent, the method returns None. }
  if FHasProxyHeaders then
    Result := ParseHeaderLines(FRawProxyHeaders)
  else
    Result := nil;
end;

function THTTPConnection.CreateConnection: TPySocket;
begin
  Result := CreateConnectionFrom(FHost, FPort, FSourceAddress, FTimeout);
end;

function THTTPConnection.NewResponse(Sock: TPySocket; ADebugLevel: Integer;
  const AMethod: string): THTTPResponse;
begin
  Result := THTTPResponse.Create(Sock, ADebugLevel, AMethod);
  Result.OnDebug := FOnDebug;
end;

procedure THTTPConnection.Connect;
begin
  { Connect to the host and port specified in __init__. }
  PyAudit.AuditEvent('http.client.connect', [Self, FHost, FPort]);
  FSock := CreateConnection;
  { Might fail in OSs that don't implement TCP_NODELAY }
  try
    FSock.SetSockOpt(IPPROTO_TCP, TCP_NODELAY, 1);
  except
    on E: EPyOSError do
      { any other error counts }
      if not E.HasErrno or (E.Errno <> ENOPROTOOPT) then
        raise;
  end;
  { through a proxy, the first request opens the tunnel }
  if FTunnelHost <> '' then
    Tunnel;
end;

procedure THTTPConnection.Close;
var
  S: TPySocket;
  R: THTTPResponse;
begin
  { Close the connection to the HTTP server. }
  FState := CS_IDLE;
  try
    S := FSock;
    if S <> nil then
    begin
      { forgotten first, so an error leaves no closed socket behind }
      FSock := nil;
      try
        S.Close; { close it manually... there may be other refs }
      finally
        S.Release;
      end;
    end;
  finally
    R := FResponse;
    if R <> nil then
    begin
      { the response is closed too, but the caller frees it }
      ForgetResponse;
      R.Close;
    end;
  end;
end;

procedure THTTPConnection.Send(const Data: RawByteString);
begin
  Send(BytesBody(Data));
end;

procedure THTTPConnection.Send(const Body: THTTPBody);
var
  Block: RawByteString;
  Encode: Boolean;
  I: Integer;
begin
  { Send `data' to the server. ``data`` can be a string object, a bytes
    object, an array object, a file-like object that supports a .read()
    method, or an iterable object. }
  { the first request opens the connection }
  if FSock = nil then
  begin
    if FAutoOpen then
      Connect
    else
      raise EHTTPNotConnected.Create('');
  end;
  if FDebugLevel > 0 then
    Debug('send: ' + BodyRepr(Body));
  case Body.Kind of
    bkFile, bkTextFile:
      begin
        if FDebugLevel > 0 then
          Debug('sending a readable');
        Encode := Body.Kind = bkTextFile;
        if Encode and (FDebugLevel > 0) then
          Debug('encoding file using iso-8859-1');
        while True do
        begin
          if Encode then
            Block := EncodeText(Body.TextFile.Read(FBlockSize))
          else
            Block := StrOf(Body.BinaryFile.Read(FBlockSize));
          if Block = '' then
            Break;
          PyAudit.AuditEvent('http.client.send', [Self, Block]);
          FSock.SendAllStr(Block);
        end;
      end;
    bkBytes:
      begin
        PyAudit.AuditEvent('http.client.send', [Self, Body.Data]);
        FSock.SendAllStr(Body.Data);
      end;
    bkChunks:
      begin
        { one event for the whole list }
        if PyAudit.Auditing then
          PyAudit.AuditEvent('http.client.send', [Self, BodyRepr(Body)]);
        { sendall() refuses a list, which is iterable }
        for I := 0 to High(Body.Chunks) do
          FSock.SendAllStr(Body.Chunks[I]);
      end;
    bkText:
      { sendall() refuses a str, and then each of its characters }
      if Body.Data <> '' then
        raise EPyTypeError.Create('a bytes-like object is required, not ' +
          '''str''');
  else
    raise EPyTypeError.Create('data should be a bytes-like object or an ' +
      'iterable, got <class ''NoneType''>');
  end;
end;

procedure THTTPConnection.Output(const S: RawByteString);
begin
  { Add a line of output to the current request buffer. Assumes that the
    line does *not* end with \r\n. }
  SetLength(FBuffer, System.Length(FBuffer) + 1);
  FBuffer[High(FBuffer)] := S;
end;

procedure THTTPConnection.SendOutput(const Body: THTTPBody;
  EncodeChunked: Boolean);
var
  Msg, Chunk: RawByteString;
  I: Integer;
  Encode, Started: Boolean;
  Cps: TIntArray;

  procedure SendChunk(const C: RawByteString);
  begin
    { a chunk of length 0 would mean the end }
    if C = '' then
    begin
      if FDebugLevel > 0 then
        Debug('Zero length chunk ignored');
      Exit;
    end;
    if EncodeChunked and (FHttpVsn = 11) then
      { the length in base 16, the data, and a line end }
      Send(IntToHex(System.Length(C), 1) + #13#10 + C + #13#10)
    else
      Send(C);
  end;

begin
  { Send the currently buffered request and clear the buffer. Appends an
    extra \r\n to the buffer. A message_body may be specified, to be
    appended to the request. }
  { two empty lines: the end of the last header and the empty line }
  Output('');
  Output('');
  Msg := '';
  for I := 0 to High(FBuffer) do
  begin
    if I > 0 then
      Msg := Msg + #13#10;
    Msg := Msg + FBuffer[I];
  end;
  FBuffer := nil;
  Send(Msg);
  { a request without a body }
  if Body.Kind = bkNone then
    Exit;
  case Body.Kind of
    bkFile, bkTextFile:
      begin
        { _read_readable, a generator that starts with the first chunk }
        Started := False;
        Encode := Body.Kind = bkTextFile;
        while True do
        begin
          if not Started then
          begin
            Started := True;
            if FDebugLevel > 0 then
              Debug('reading a readable');
            if Encode and (FDebugLevel > 0) then
              Debug('encoding file using iso-8859-1');
          end;
          if Encode then
            Chunk := EncodeText(Body.TextFile.Read(FBlockSize))
          else
            Chunk := StrOf(Body.BinaryFile.Read(FBlockSize));
          if Chunk = '' then
            Break;
          SendChunk(Chunk);
        end;
      end;
    bkBytes:
      { one chunk with all of it }
      SendChunk(Body.Data);
    bkChunks:
      for I := 0 to High(Body.Chunks) do
        SendChunk(Body.Chunks[I]);
    bkText:
      { not bytes-like, so its characters are the chunks }
      begin
        Cps := CodePoints(Body.Data);
        if Cps <> nil then
        begin
          if EncodeChunked and (FHttpVsn = 11) then
            raise EPyTypeError.Create('can''t concat str to bytes');
          if FDebugLevel > 0 then
            Debug('send: ' + PythonReprStr(TextOfCps(Cps, 0, 1)));
          if FSock = nil then
          begin
            if FAutoOpen then
              Connect
            else
              raise EHTTPNotConnected.Create('');
          end;
          raise EPyTypeError.Create('a bytes-like object is required, ' +
            'not ''str''');
        end;
      end;
  end;
  if EncodeChunked and (FHttpVsn = 11) then
    { end chunked request }
    Send(RawByteString('0'#13#10#13#10));
end;

procedure THTTPConnection.ValidateMethod(const Method: string);
var
  Found: string;
begin
  { Validate a method name for putrequest. }
  { prevent http header injection }
  Found := FindControl(Method, False);
  if Found <> '' then
    raise EPyValueError.Create(Format('method can''t contain control ' +
      'characters. %s (found at least %s)',
      [PythonReprStr(Method), PythonReprStr(Found)]));
end;

procedure THTTPConnection.ValidatePath(const Url: string);
var
  Found: string;
begin
  { Validate a url for putrequest. }
  { Prevent CVE-2019-9740. }
  Found := FindControl(Url, True);
  if Found <> '' then
    raise EHTTPInvalidURL.Create(Format('URL can''t contain control ' +
      'characters. %s (found at least %s)',
      [PythonReprStr(Url), PythonReprStr(Found)]));
end;

procedure THTTPConnection.ValidateHost(const AHost: string);
var
  Found: string;
begin
  { Validate a host so it doesn't contain control characters. }
  { Prevent CVE-2019-18348. }
  Found := FindControl(AHost, True);
  if Found <> '' then
    raise EHTTPInvalidURL.Create(Format('URL can''t contain control ' +
      'characters. %s (found at least %s)',
      [PythonReprStr(AHost), PythonReprStr(Found)]));
end;

{ the bytes of host.encode("ascii"), or of "idna" when that fails }
function HostBytes(const H: string): RawByteString;
var
  Cps: TIntArray;
  Start, Stop: Integer;
begin
  Cps := CodePoints(H);
  if BadRun(Cps, 128, Start, Stop) then
    Result := StrOf(CodecEncodeText(H, 'idna'))
  else
    Result := H;
end;

procedure THTTPConnection.PutRequest(const Method, Url: string;
  SkipHost: Boolean; SkipAcceptEncoding: Boolean);
var
  U, Netloc, H: string;
  HostEnc: RawByteString;
  P: Integer;
begin
  { Send a request to the server. }
  { if a prior response has been completed, then forget about it. }
  if (FResponse <> nil) and FResponse.IsClosed then
    ForgetResponse;
  { in certain cases, we cannot issue another request on this connection.
    this occurs when: 1) we are in the process of sending a request.
    (_CS_REQ_STARTED) 2) a response to a previous request has signalled
    that it is going to close the connection upon completion. 3) the
    headers for the previous response have not been read, thus we cannot
    determine whether point (2) is true. (_CS_REQ_SENT) }
  { the state goes on even when one of the checks fails, as in Python }
  if FState = CS_IDLE then
    FState := CS_REQ_STARTED
  else
    raise EHTTPCannotSendRequest.Create(FState);
  ValidateMethod(Method);
  { Save the method for use later in the response phase }
  FMethod := Method;
  U := Url;
  if U = '' then
    { an empty path is the root }
    U := '/';
  ValidatePath(U);
  Output(EncodeText(Format('%s %s %s', [Method, U, FHttpVsnStr]), True));
  if FHttpVsn = 11 then
  begin
    { Issue some standard headers for better HTTP/1.1 compliance }
    if not SkipHost then
    begin
      { this header is issued *only* for HTTP/1.1 connections. more
        specifically, this means it is only issued when the client uses
        the new HTTPConnection() class. backwards-compat clients will be
        using HTTP/1.0 and those clients may be issuing this header
        themselves. we should NOT issue it twice; some web servers (such
        as Apache) barf when they see two Host: headers }
      { If we need a non-standard port,include it in the header. If the
        request is going through a proxy, but the host of the actual URL,
        not the host of the proxy. }
      Netloc := '';
      if Copy(U, 1, 4) = 'http' then
        Netloc := UrlSplit(U).Netloc;
      { the whole address was given, so the host stands in it }
      if Netloc <> '' then
        PutHeader(HText('Host'), [HBytes(StripIPv6Iface(HostBytes(Netloc)))])
      else
      begin
        if FTunnelHost <> '' then
        begin
          H := FTunnelHost;
          P := FTunnelPort;
        end
        else
        begin
          H := FHost;
          P := FPort;
        end;
        HostEnc := WrapIPv6(HostBytes(H));
        if Pos(':', H) > 0 then
          HostEnc := StripIPv6Iface(HostEnc);
        { the usual port is left out }
        if P = DefaultPort then
          PutHeader(HText('Host'), [HBytes(HostEnc)])
        else
          PutHeader(HText('Host'), [HText(Format('%s:%d', [HostEnc, P]))]);
      end;
      { note: we are assuming that clients will not attempt to set these
        headers since *this* library must deal with the consequences. this
        also means that when the supporting libraries are updated to
        recognize other forms, then this code should be changed (removed
        or updated). }
    end;
    { we only want a Content-Encoding of "identity" since we don't support
      encodings such as x-gzip or x-deflate. }
    if not SkipAcceptEncoding then
      PutHeader('Accept-Encoding', 'identity');
    { we can accept "chunked" Transfer-Encodings, but no others NOTE: no
      TE header implies *only* "chunked" }
  end;
  { else: For HTTP/1.0, the server will assume "not chunked" }
end;

{ _is_legal_header_name: [^:\s][^:\r\n]* in full }
function LegalHeaderName(const H: RawByteString): Boolean;
var
  I: Integer;
begin
  { it must begin with something that is no space }
  if (H = '') or (H[1] in [':', ' ', #9..#13]) then
    Exit(False);
  { a line end would begin another header }
  for I := 2 to System.Length(H) do
    if H[I] in [':', #13, #10] then
      Exit(False);
  Result := True;
end;

{ _is_illegal_header_value: \n(?![ \t])|\r(?![ \t\n]) }
function IllegalHeaderValue(const V: RawByteString): Boolean;
var
  I: Integer;
  Next: Char;
begin
  for I := 1 to System.Length(V) do
  begin
    if I < System.Length(V) then
      Next := V[I + 1]
    else
      Next := #0;
    { a line end is only good when a space follows, as the header goes on }
    if (V[I] = #10) and not (Next in [' ', #9]) then
      Exit(True);
    if (V[I] = #13) and not (Next in [' ', #9, #10]) then
      Exit(True);
  end;
  Result := False;
end;

procedure THTTPConnection.PutHeader(const Header: THTTPValue;
  const Values: array of THTTPValue);
var
  H, V, Value: RawByteString;
  I: Integer;
begin
  { Send a request header line to the server. For example:
    h.putheader('Accept', 'text/html') }
  if FState <> CS_REQ_STARTED then
    raise EHTTPCannotSendHeader.Create('');
  case Header.Kind of
    hvText: H := EncodeText(Header.S, True);
    hvBytes: H := Header.S;
  else
    raise EPyTypeError.Create('expected string or bytes-like object, got ' +
      '''int''');
  end;
  if not LegalHeaderName(H) then
    raise EPyValueError.Create('Invalid header name ' + PythonReprBytes(H));
  Value := '';
  for I := 0 to High(Values) do
  begin
    case Values[I].Kind of
      hvText: V := EncodeText(Values[I].S);
      hvBytes: V := Values[I].S;
    else
      V := IntToStr(Values[I].I);
    end;
    if IllegalHeaderValue(V) then
      raise EPyValueError.Create('Invalid header value ' +
        PythonReprBytes(V));
    { several values become one header over several lines }
    if I > 0 then
      Value := Value + #13#10#9;
    Value := Value + V;
  end;
  Output(H + ': ' + Value);
end;

procedure THTTPConnection.PutHeader(const Header: string;
  const Values: array of THTTPValue);
begin
  PutHeader(HText(Header), Values);
end;

procedure THTTPConnection.PutHeader(const Header, Value: string);
begin
  PutHeader(HText(Header), [HText(Value)]);
end;

procedure THTTPConnection.EndHeaders;
begin
  EndHeaders(NoBody, False);
end;

procedure THTTPConnection.EndHeaders(const Body: THTTPBody;
  EncodeChunked: Boolean);
begin
  { Indicate that the last header line has been sent to the server. This
    method sends the request to the server. The optional message_body
    argument can be used to pass a message body associated with the
    request. }
  if FState = CS_REQ_STARTED then
    FState := CS_REQ_SENT
  else
    raise EHTTPCannotSendHeader.Create('');
  SendOutput(Body, EncodeChunked);
end;

procedure THTTPConnection.Request(const Method, Url: string);
begin
  SendRequest(Method, Url, NoBody, [], False);
end;

procedure THTTPConnection.Request(const Method, Url: string;
  const Body: THTTPBody; EncodeChunked: Boolean);
begin
  SendRequest(Method, Url, Body, [], EncodeChunked);
end;

procedure THTTPConnection.Request(const Method, Url: string;
  const Body: THTTPBody; const Headers: array of THTTPHeader;
  EncodeChunked: Boolean);
begin
  { Send a complete request to the server. }
  SendRequest(Method, Url, Body, Headers, EncodeChunked);
end;

{ _get_content_length(body, method); -1 for None }
function ContentLength(const Body: THTTPBody; const Method: string): Int64;
var
  M: string;
begin
  { Get the content-length based on the body. If the body is None, we set
    Content-Length: 0 for methods that expect a body (RFC 7230, Section
    3.3.2). We also set the Content-Length for any method if the body is a
    str or bytes-like object and not a file. }
  case Body.Kind of
    bkNone:
      begin
        M := UpperAscii(Method);
        { do an explicit check for not None here to distinguish between
          unset and set but empty }
        if (M = 'PATCH') or (M = 'POST') or (M = 'PUT') then
          Result := 0
        else
          Result := -1;
      end;
    { the length is known }
    bkBytes: Result := System.Length(Body.Data);
    bkText: Result := System.Length(CodePoints(Body.Data));
  else
    { file-like objects and iterables }
    Result := -1;
  end;
end;

procedure THTTPConnection.SendRequest(const Method, Url: string;
  const Body: THTTPBody; const Headers: array of THTTPHeader;
  EncodeChunked: Boolean);
var
  Names: TStringArray;
  I: Integer;
  SkipHost, SkipAE: Boolean;
  Len: Int64;
  Sent: THTTPBody;

  function Has(const Name: string): Boolean;
  var
    J: Integer;
  begin
    for J := 0 to High(Names) do
      if Names[J] = Name then
        Exit(True);
    Result := False;
  end;

begin
  { Honor explicitly requested Host: and Accept-Encoding: headers. }
  SetLength(Names, System.Length(Headers));
  for I := 0 to High(Headers) do
    Names[I] := LowerAscii(Headers[I].Name);
  SkipHost := Has('host');
  SkipAE := Has('accept-encoding');
  PutRequest(Method, Url, SkipHost, SkipAE);
  { chunked encoding will happen if HTTP/1.1 is used and either the caller
    passes encode_chunked=True or the following conditions hold: 1.
    content-length has not been explicitly set 2. the body is a file or
    iterable, but not a str or bytes-like 3. Transfer-Encoding has NOT
    been explicitly set by the caller }
  if not Has('content-length') then
  begin
    { only chunk body if not explicitly set for backwards compatibility,
      assuming the client code is already handling the chunking }
    if not Has('transfer-encoding') then
    begin
      { if content-length cannot be automatically determined, fall back to
        chunked encoding }
      EncodeChunked := False;
      Len := ContentLength(Body, Method);
      if Len < 0 then
      begin
        if Body.Kind <> bkNone then
        begin
          if FDebugLevel > 0 then
            Debug('Unable to determine size of ' + BodyRepr(Body));
          EncodeChunked := True;
          PutHeader('Transfer-Encoding', 'chunked');
        end;
      end
      else
        PutHeader('Content-Length', IntToStr(Len));
    end;
  end
  else
    EncodeChunked := False;
  for I := 0 to High(Headers) do
    { the headers of the caller come last }
    PutHeader(HText(Headers[I].Name), [Headers[I].Value]);
  Sent := Body;
  if Body.Kind = bkText then
    { RFC 2616 Section 3.7.1 says that text default has a default charset
      of iso-8859-1. }
    Sent := BytesBody(EncodeNamed(Body.Data, 'body'));
  EndHeaders(Sent, EncodeChunked);
end;

function THTTPConnection.GetResponse: THTTPResponse;
var
  Response: THTTPResponse;
begin
  { Get the response from the server. If the HTTPConnection is in the
    correct state, returns an instance of HTTPResponse or of whatever
    object is returned by the response_class variable. If a request has
    not been sent or if a previous response has not be handled,
    ResponseNotReady is raised. If the HTTP response indicates that the
    connection should be closed, then it will be closed before the
    response is returned. When the connection is closed, the underlying
    socket is closed. }
  { if a prior response has been completed, then forget about it. }
  if (FResponse <> nil) and FResponse.IsClosed then
    ForgetResponse;
  { if a prior response exists, then it must be completed (otherwise, we
    cannot read this response's header to determine the connection-close
    behavior) note: if a prior response existed, but was connection-close,
    then the socket and response were made independent of this
    HTTPConnection object since a new request requires that we open a
    whole new connection this means the prior response had one of two
    states: 1) will_close: this connection was reset and the prior socket
    and response operate independently 2) persistent: the response was
    retained and we await its isclosed() status to become true. }
  if (FState <> CS_REQ_SENT) or (FResponse <> nil) then
    raise EHTTPResponseNotReady.Create(FState);
  if FDebugLevel > 0 then
    Response := NewResponse(FSock, FDebugLevel, FMethod)
  else
    Response := NewResponse(FSock, 0, FMethod);
  try
    try
      Response.BeginResponse;
    except
      on E: EPyConnectionError do
      begin
        Close;
        raise;
      end;
    end;
    FState := CS_IDLE;
    if Response.WillClose then
      { this effectively passes the connection to the response }
      Close
    else
    begin
      { remember this, so we can tell when it is complete }
      FResponse := Response;
      Response.FConn := Self;
    end;
    Result := Response;
  except
    try
      Response.Close;
    finally
      { nobody else has it yet }
      Response.Free;
    end;
    raise;
  end;
end;

{ ---- HTTPSConnection ---- }

constructor THTTPSConnection.Create(const AHost: string; APort: Integer;
  const ATimeout: Double; AContext: TSSLContext; ABlockSize: Integer);
begin
  inherited Create(AHost, APort, ATimeout, ABlockSize);
  if AContext = nil then
  begin
    { without a context make one that checks the certificates }
    FOwnContext := CreateHttpsContext(HttpVsn);
    AContext := FOwnContext;
  end;
  FContext := AContext;
end;

destructor THTTPSConnection.Destroy;
begin
  inherited Destroy;
  { after the connection, which may still need it }
  FOwnContext.Free;
end;

function THTTPSConnection.DefaultPort: Integer;
begin
  Result := HTTPS_PORT;
end;

procedure THTTPSConnection.Connect;
var
  ServerHostname: string;
  Plain: TPySocket;
begin
  { Connect to a host on a given (SSL) port. }
  inherited Connect;
  { the certificate must belong to the host behind the proxy }
  if TunnelHost <> '' then
    ServerHostname := TunnelHost
  else
    ServerHostname := Host;
  { a failed wrap leaves the socket it detached }
  Plain := Sock;
  SetSock(FContext.WrapSocket(Plain, False, ServerHostname));
  Plain.Free;
end;

end.
