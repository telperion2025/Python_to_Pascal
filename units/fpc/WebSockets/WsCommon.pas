unit WsCommon;

{ WsCommon - what the client and the server side of a WebSocket share:
  errors, frames, HTTP headers and messages, addresses.

  A part of WebSockets; see there.

  Translated from the package websockets 17.4 (BSD-3-Clause; see NOTICE.md
  and LICENSE-websockets.txt): datastructures.py, exceptions.py,
  extensions/base.py, frames.py, headers.py, http11.py, proxy.py,
  streams.py, uri.py and utils.py.

  Adaptations:
  - Bytes are RawByteString. The value of a header is text (UTF-8) of
    characters up to U+00FF, which go over the wire as ISO-8859-1.
  - Python's parsers are generators that wait inside for more data. Here a
    parser is an object with a step: it takes from the reader what is there
    and tells whether it is done.
  - Requests, responses, headers and frames are records.
  - A limit of -1 stands for None.
  - What Python hangs on an exception as its __cause__ is there as two
    texts, CauseName and CauseText. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  { opcodes of a frame }
  OP_CONT = $00;
  OP_TEXT = $01;
  OP_BINARY = $02;
  OP_CLOSE = $08;
  OP_PING = $09;
  OP_PONG = $0A;

  { close codes }
  CLOSE_NORMAL_CLOSURE = 1000;
  CLOSE_GOING_AWAY = 1001;
  CLOSE_PROTOCOL_ERROR = 1002;
  CLOSE_UNSUPPORTED_DATA = 1003;
  CLOSE_NO_STATUS_RCVD = 1005;
  CLOSE_ABNORMAL_CLOSURE = 1006;
  CLOSE_INVALID_DATA = 1007;
  CLOSE_POLICY_VIOLATION = 1008;
  CLOSE_MESSAGE_TOO_BIG = 1009;
  CLOSE_MANDATORY_EXTENSION = 1010;
  CLOSE_INTERNAL_ERROR = 1011;
  CLOSE_SERVICE_RESTART = 1012;
  CLOSE_TRY_AGAIN_LATER = 1013;
  CLOSE_BAD_GATEWAY = 1014;
  CLOSE_TLS_HANDSHAKE = 1015;

  { no limit }
  WS_NO_LIMIT = -1;

type
  { ---- headers ---- }

  TWsHeader = record
    Name, Value: string;
  end;
  TWsHeaderArray = array of TWsHeader;

  { Headers: names without regard to case, and more than one value for a
    name. A plain value: a copy is independent. }
  TWsHeaders = record
  private
    FItems: TWsHeaderArray;
    function Find(const Name: string; out At: Integer): Integer;
  public
    { the number of different names }
    function Count: Integer;
    function Contains(const Name: string): Boolean;
    { raises EPyKeyError without the header, and EWsMultipleValuesError if
      it is there more than once }
    function Get(const Name: string): string;
    { False without the header }
    function TryGet(const Name: string; out Value: string): Boolean;
    function GetAll(const Name: string): TStringArray;
    { adds a value; the ones that are there stay }
    procedure Add(const Name, Value: string);
    procedure SetInsecure(const Name, Value: string);
    procedure SetDefault(const Name, Value: string);
    procedure Update(const Other: TWsHeaders);
    procedure Delete(const Name: string);
    procedure Clear;
    { the names in lower case }
    function Keys: TStringArray;
    { raw_items(): every header, as it was given }
    function RawItems: TWsHeaderArray;
    function Text: string;
    function Serialize: RawByteString;
    function Repr: string;
    function SameAs(const Other: TWsHeaders): Boolean;
  end;

  TWsRequest = record
    Path: string;
    Headers: TWsHeaders;
    Method: string;
    Protocol: string;
    function Serialize: RawByteString;
  end;

  TWsResponse = record
    StatusCode: Integer;
    ReasonPhrase: string;
    Headers: TWsHeaders;
    Body: RawByteString;
    function Serialize: RawByteString;
  end;

  { ---- frames ---- }

  TWsFrame = record
    Opcode: Integer;
    Data: RawByteString;
    Fin, Rsv1, Rsv2, Rsv3: Boolean;
    { str(): for logs }
    function Text: string;
    procedure Check;
  end;

  TWsClose = record
    Code: Integer;
    Reason: string;
    function Text: string;
    function Serialize: RawByteString;
    procedure Check;
  end;

  { ---- errors ---- }

  EWebSocketError = class(EPyError)
  protected
    procedure Assign(E: EWebSocketError); virtual;
  public
    { the name and the text of the error behind this one; '' without one }
    CauseName, CauseText: string;
    constructor Create(const Msg: string); virtual;
    procedure SetCause(E: Exception);
    { a second object with the same content, to raise }
    function Clone: EWebSocketError;
    function PyName: string; override;
  end;
  EWebSocketErrorClass = class of EWebSocketError;

  { any other error, kept as one of these }
  EWsForeignError = class(EWebSocketError)
  private
    FName: string;
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    constructor CreateFrom(E: Exception);
    function PyName: string; override;
  end;

  TWsCloseOrder = (coNone, coSentThenRcvd, coRcvdThenSent);

  EWsConnectionClosed = class(EWebSocketError)
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    HasRcvd, HasSent: Boolean;
    Rcvd, Sent: TWsClose;
    Order: TWsCloseOrder;
    constructor CreateClosed(AHasRcvd: Boolean; const ARcvd: TWsClose;
      AHasSent: Boolean; const ASent: TWsClose; AOrder: TWsCloseOrder);
    function PyName: string; override;
  end;
  EWsConnectionClosedClass = class of EWsConnectionClosed;
  EWsConnectionClosedOK = class(EWsConnectionClosed)
    function PyName: string; override;
  end;
  EWsConnectionClosedError = class(EWsConnectionClosed)
    function PyName: string; override;
  end;

  EWsInvalidURI = class(EWebSocketError)
  public
    constructor CreateUri(const Uri, Msg: string);
    function PyName: string; override;
  end;
  EWsInvalidProxy = class(EWebSocketError)
  public
    constructor CreateProxy(const Proxy, Msg: string);
    function PyName: string; override;
  end;

  EWsInvalidHandshake = class(EWebSocketError)
    function PyName: string; override;
  end;
  EWsSecurityError = class(EWsInvalidHandshake)
    function PyName: string; override;
  end;
  EWsRequestLineTooLong = class(EWsSecurityError)
    function PyName: string; override;
  end;
  EWsStatusLineTooLong = class(EWsSecurityError)
    function PyName: string; override;
  end;
  EWsHeaderLineTooLong = class(EWsSecurityError)
    function PyName: string; override;
  end;
  EWsTooManyHeaders = class(EWsSecurityError)
    function PyName: string; override;
  end;
  EWsInvalidMessage = class(EWsInvalidHandshake)
    function PyName: string; override;
  end;
  EWsInvalidMethod = class(EWsInvalidHandshake)
  public
    constructor CreateMethod(const Method: string);
    function PyName: string; override;
  end;
  EWsInvalidProtocol = class(EWsInvalidHandshake)
  public
    constructor CreateProtocol(const Protocol: string);
    function PyName: string; override;
  end;
  EWsInvalidStatus = class(EWsInvalidHandshake)
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    Response: TWsResponse;
    constructor CreateResponse(const AResponse: TWsResponse);
    function PyName: string; override;
  end;

  EWsProxyError = class(EWsInvalidHandshake)
    function PyName: string; override;
  end;
  EWsInvalidProxyMessage = class(EWsProxyError)
    function PyName: string; override;
  end;
  EWsInvalidProxyStatus = class(EWsProxyError)
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    Response: TWsResponse;
    constructor CreateResponse(const AResponse: TWsResponse);
    function PyName: string; override;
  end;

  EWsInvalidHeader = class(EWsInvalidHandshake)
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    Name: string;
    HasValue: Boolean;
    Value: string;
    { without the header }
    constructor CreateMissing(const AName: string);
    constructor CreateHeader(const AName, AValue: string);
    { with InvalidHeaderFormat: at a place in the header }
    constructor CreateFormat(const AName, Error, Header: string;
      At: Integer);
    function PyName: string; override;
  end;
  EWsInvalidHeaderFormat = class(EWsInvalidHeader)
    function PyName: string; override;
  end;
  EWsInvalidHeaderValue = class(EWsInvalidHeader)
    function PyName: string; override;
  end;
  EWsInvalidOrigin = class(EWsInvalidHeader)
    function PyName: string; override;
  end;
  EWsInvalidUpgrade = class(EWsInvalidHeader)
    function PyName: string; override;
  end;

  EWsNegotiationError = class(EWsInvalidHandshake)
    function PyName: string; override;
  end;
  EWsDuplicateParameter = class(EWsNegotiationError)
  public
    constructor CreateParameter(const Name: string);
    function PyName: string; override;
  end;
  EWsInvalidParameterName = class(EWsNegotiationError)
  public
    constructor CreateParameter(const Name: string);
    function PyName: string; override;
  end;
  EWsInvalidParameterValue = class(EWsNegotiationError)
  public
    constructor CreateParameter(const Name: string; HasValue: Boolean;
      const Value: string);
    function PyName: string; override;
  end;

  EWsProtocolError = class(EWebSocketError)
    function PyName: string; override;
  end;
  EWsPayloadTooBig = class(EWebSocketError)
  private
    procedure Describe;
  protected
    procedure Assign(E: EWebSocketError); override;
  public
    HasSize: Boolean;
    Size: QWord;
    MaxSize: Int64;
    { -1 for None }
    CurrentSize: Int64;
    constructor CreateSize(ASize: QWord; AMaxSize: Int64);
    constructor CreateUnknown(AMaxSize: Int64);
    procedure SetCurrentSize(ASize: Int64);
    function PyName: string; override;
  end;
  EWsTooManyFragments = class(EWebSocketError)
  public
    constructor CreateLimit(MaxFragments: Integer);
    function PyName: string; override;
  end;
  { also an AssertionError in Python }
  EWsInvalidState = class(EWebSocketError)
    function PyName: string; override;
  end;
  { also a RuntimeError in Python }
  EWsConcurrencyError = class(EWebSocketError)
    function PyName: string; override;
  end;

  EWsMultipleValuesError = class(EPyLookupError)
    function PyName: string; override;
  end;

  { UnicodeDecodeError, with what the protocol tells the other side }
  EWsUnicodeDecodeError = class(EPyUnicodeError)
  public
    Reason: string;
    StartPos: Integer;
    function PyName: string; override;
  end;

  { ---- extensions ---- }

  TWsExtensionParameter = record
    Name: string;
    HasValue: Boolean;
    Value: string;
  end;
  TWsExtensionParameters = array of TWsExtensionParameter;
  TWsExtensionHeader = record
    Name: string;
    Parameters: TWsExtensionParameters;
  end;
  TWsExtensionHeaders = array of TWsExtensionHeader;

  { An extension of one connection: it may change every frame. }
  TWsExtension = class
  public
    function Name: string; virtual; abstract;
    { a frame that came; MaxSize is a limit for its data, or -1 }
    procedure Decode(var Frame: TWsFrame; MaxSize: Int64); virtual; abstract;
    { a frame to send }
    procedure Encode(var Frame: TWsFrame); virtual; abstract;
  end;
  TWsExtensionArray = array of TWsExtension;

  { What a client offers. The new extension belongs to the caller. }
  TWsClientExtensionFactory = class
  public
    function Name: string; virtual; abstract;
    function GetRequestParams: TWsExtensionParameters; virtual; abstract;
    { raises EWsNegotiationError if the answer cannot be taken }
    function ProcessResponseParams(const Params: TWsExtensionParameters;
      const Accepted: TWsExtensionArray): TWsExtension; virtual; abstract;
  end;
  TWsClientExtensionArray = array of TWsClientExtensionFactory;

  { What a server accepts }
  TWsServerExtensionFactory = class
  public
    function Name: string; virtual; abstract;
    { raises EWsNegotiationError if the offer cannot be taken }
    function ProcessRequestParams(const Params: TWsExtensionParameters;
      const Accepted: TWsExtensionArray;
      out ResponseParams: TWsExtensionParameters): TWsExtension;
      virtual; abstract;
  end;
  TWsServerExtensionArray = array of TWsServerExtensionFactory;

  { ---- reading ---- }

  { StreamReader: a buffer that takes data as it comes. The functions are
    False when they need more data. }
  TWsStreamReader = class
  private
    FBuffer: RawByteString;
    { the first byte and the one behind the last }
    FStart, FStop: SizeInt;
    { up to where ReadLine looked, from FStart }
    FScanned: SizeInt;
    FEof: Boolean;
    function Take(N: SizeInt): RawByteString;
  public
    function Size: SizeInt;
    { with a line feed at the end; TooLong is the class of the error for
      more than Max bytes }
    function ReadLine(Max: SizeInt; TooLong: EWebSocketErrorClass;
      out Line: RawByteString): Boolean;
    function ReadExact(N: SizeInt; out Data: RawByteString): Boolean;
    function ReadToEof(Max: SizeInt; TooLong: EWebSocketErrorClass;
      out Data: RawByteString): Boolean;
    { AtEnd is the answer }
    function AtEof(out AtEnd: Boolean): Boolean;
    procedure FeedData(const Data: RawByteString);
    procedure FeedEof;
    procedure Discard;
    property Eof: Boolean read FEof;
  end;

  { Frame.parse }
  TWsFrameParser = class
  private
    FState: Integer;
    FHead1, FHead2: Byte;
    FLength: QWord;
    FMask: RawByteString;
  public
    { Masked: whether the frame must be masked. The data is not decoded by
      the extensions yet. }
    function Step(Reader: TWsStreamReader; Masked: Boolean; MaxSize: Int64;
      out Frame: TWsFrame): Boolean;
    { whether no frame has been started }
    function Idle: Boolean;
  end;

  TWsHttpKind = (hkRequest, hkResponse, hkProxyResponse);

  { Request.parse and Response.parse }
  TWsHttpParser = class
  private
    FKind: TWsHttpKind;
    FState: Integer;
    FHeaders, FTrailers: TWsHeaders;
    FHeaderCount: Integer;
    FBody: RawByteString;
    FChunk: Int64;
    function ReadCrlfLine(Reader: TWsStreamReader;
      TooLong: EWebSocketErrorClass; const Doing: string;
      out Line: RawByteString): Boolean;
    procedure TakeRequestLine(const Line: RawByteString);
    procedure TakeStatusLine(const Line: RawByteString);
    function StepHeaders(Reader: TWsStreamReader; var Headers: TWsHeaders):
      Boolean;
    procedure TakeChunkSize(const Line: RawByteString);
    { what follows the headers }
    procedure ChooseBody;
  public
    { the result }
    Request: TWsRequest;
    Response: TWsResponse;
    constructor Create(AKind: TWsHttpKind);
    function Step(Reader: TWsStreamReader): Boolean;
  end;

  { ---- addresses ---- }

  TWsURI = record
    Secure: Boolean;
    Host: string;
    Port: Integer;
    Path, Query: string;
    HasUser: Boolean;
    Username, Password: string;
    { the path and the query of the request }
    function ResourceName: string;
  end;

  TWsProxy = record
    Scheme, Host: string;
    Port: Integer;
    HasUser: Boolean;
    Username, Password: string;
  end;

  TWsRandomBytes = function(Count: Integer): RawByteString;

var
  { the longest text of a frame in a log: WEBSOCKETS_MAX_LOG_SIZE }
  MaxLogSize: Integer = 75;
  { WEBSOCKETS_MAX_NUM_HEADERS, _MAX_LINE_LENGTH and _MAX_BODY_SIZE }
  MaxNumHeaders: Integer = 128;
  MaxLineLength: Integer = 8192;
  MaxBodySize: Int64 = 1048576;
  { what a client and a server call themselves, unless they are told }
  UserAgent: string = 'FreePascal/' + {$I %FPCVERSION%} + ' websockets/17.4';
  ServerName: string = 'FreePascal/' + {$I %FPCVERSION%} +
    ' websockets/17.4';
  { the source of masks and keys; for tests }
  RandomBytes: TWsRandomBytes;

{ ---- frames ---- }

function MakeFrame(Opcode: Integer; const Data: RawByteString;
  Fin: Boolean = True): TWsFrame;
{ Frame.serialize: Extensions may be nil }
function SerializeFrame(const Frame: TWsFrame; Mask: Boolean;
  const Extensions: TWsExtensionArray): RawByteString;
function MakeClose(Code: Integer; const Reason: string): TWsClose;
{ Close.parse }
function ParseClose(const Data: RawByteString): TWsClose;
{ OK_CLOSE_CODES }
function IsOkCloseCode(Code: Integer): Boolean;
function OpcodeName(Opcode: Integer): string;
{ is_utf8_fragment }
function IsUtf8Fragment(const Data: RawByteString; MustStartClean: Boolean =
  False; MustEndClean: Boolean = False): Boolean;
{ bytes.decode(): raises EWsUnicodeDecodeError }
procedure CheckUtf8(const Data: RawByteString);
{ As CheckUtf8 for a part of a text, for which the end of a character may
  still come: Rest is the start of such a character. }
procedure CheckUtf8Part(const Data: RawByteString; out Rest: RawByteString);

{ ---- headers ---- }

function MakeHeader(const Name, Value: string): TWsHeader;
function MakeHeaders(const Items: array of TWsHeader): TWsHeaders;
function BuildHost(const Host: string; Port: Integer; Secure: Boolean;
  AlwaysIncludePort: Boolean = False): string;
function ParseConnection(const Header: string): TStringArray;
function ParseUpgrade(const Header: string): TStringArray;
function ParseExtension(const Header: string): TWsExtensionHeaders;
function BuildExtension(const Extensions: TWsExtensionHeaders): string;
function ParseSubprotocol(const Header: string): TStringArray;
function BuildSubprotocol(const Subprotocols: array of string): string;
procedure ValidateSubprotocols(const Subprotocols: array of string);
function BuildWwwAuthenticateBasic(const Realm: string): string;
procedure ParseAuthorizationBasic(const Header: string;
  out Username, Password: string);
function BuildAuthorizationBasic(const Username, Password: string): string;
function ExtensionParameter(const Name: string): TWsExtensionParameter;
  overload;
function ExtensionParameter(const Name, Value: string):
  TWsExtensionParameter; overload;
{ repr() of the list }
function ParametersRepr(const Params: TWsExtensionParameters): string;

{ ---- addresses ---- }

function ParseUri(const Uri: string): TWsURI;
function ParseProxy(const Proxy: string): TWsProxy;
{ prepare_connect_request: AUserAgent '' for none }
function PrepareConnectRequest(const Proxy: TWsProxy; const Uri: TWsURI;
  const AUserAgent: string): RawByteString;

{ ---- other ---- }

function MakeRequest(const Path: string; const Headers: TWsHeaders):
  TWsRequest;
function MakeResponse(StatusCode: Integer; const ReasonPhrase: string;
  const Headers: TWsHeaders; const Body: RawByteString = ''): TWsResponse;
function GenerateKey: string;
function AcceptKey(const Key: string): string;
{ XORs the data with the four bytes of the mask, from byte First on }
procedure ApplyMask(var Data: RawByteString; const Mask: RawByteString;
  First: SizeInt = 1);
{ the name of the class of an error in Python }
function ErrorName(E: Exception): string;

implementation

uses
  StringX, PyStr, PyIO, Base64X, HashLib, Secrets, IpAddress, UrlParser,
  Codecs, Encodings;

const
  Guid = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
  { what a path or a query keeps: ":/?#[]@!$&'()*+,;=" }
  UriDelims = ':/?#[]@!$&''()*+,;=';
  TokenChars = ['-', '!', '#', '$', '%', '&', '''', '*', '+', '.', '^', '_',
    '`', '|', '~', '0'..'9', 'a'..'z', 'A'..'Z'];

{ ---- text ---- }

{ Text to the bytes of ISO-8859-1. Without Strict another character becomes
  a zero byte, which no header may have. }
function ToLatin1(const S: string; Strict: Boolean): RawByteString;
var
  Cps: TIntArray;
  I: Integer;
begin
  if PyStr.IsAscii(S) then
    Exit(S);
  Cps := PyStr.CodePoints(S);
  Result := '';
  SetLength(Result, Length(Cps));
  for I := 0 to High(Cps) do
    if Cps[I] <= $FF then
      Result[I + 1] := Chr(Cps[I])
    else if Strict then
      { DOWNPORT: raise -> error code }
      raise EPyUnicodeError.CreateFmt('''latin-1'' codec can''t encode ' +
        'character in position %d: ordinal not in range(256)', [I])
    else
      Result[I + 1] := #0;
end;

function FromLatin1(const Data: RawByteString): string;
var
  I, N: Integer;
begin
  N := 0;
  for I := 1 to Length(Data) do
    if Data[I] >= #$80 then
      Inc(N);
  if N = 0 then
    Exit(Data);
  Result := '';
  SetLength(Result, Length(Data) + N);
  N := 0;
  for I := 1 to Length(Data) do
  begin
    Inc(N);
    if Data[I] < #$80 then
      Result[N] := Data[I]
    else
    begin
      Result[N] := Chr($C0 or (Ord(Data[I]) shr 6));
      Inc(N);
      Result[N] := Chr($80 or (Ord(Data[I]) and $3F));
    end;
  end;
end;

{ d(): bytes for a message, whatever they are }
function Shown(const Data: RawByteString): string;
begin
  if PyStr.IsAscii(Data) then
    Result := Data
  else
    Result := Codecs.CodecDecodeBytes(PyIO.BytesOf(Data), 'utf-8',
      'backslashreplace');
end;

procedure NeedAscii(const Data: RawByteString);
var
  I: Integer;
  E: EWsUnicodeDecodeError;
begin
  for I := 1 to Length(Data) do
    if Data[I] >= #$80 then
    begin
      E := EWsUnicodeDecodeError.CreateFmt('''ascii'' codec can''t decode ' +
        'byte 0x%s in position %d: ordinal not in range(128)',
        [LowerCase(HexStr(Ord(Data[I]), 2)), I - 1]);
      E.Reason := 'ordinal not in range(128)';
      E.StartPos := I - 1;
      { DOWNPORT: raise -> error code }
      raise E;
    end;
end;

{ The first place in Data that is not UTF-8, or -1. Stop is behind the
  bytes that are wrong. }
function FindBadUtf8(const Data: RawByteString; out Stop: SizeInt;
  out Reason: string): SizeInt;
var
  P: PByte;
  I, N, Need, K: SizeInt;
  Low, High: Byte;
begin
  P := PByte(PChar(Data));
  N := Length(Data);
  Stop := -1;
  Reason := '';
  I := 0;
  while I < N do
  begin
    { eight ASCII characters at once }
    while (I + 8 <= N) and
      (unaligned(PQWord(P + I)^) and QWord($8080808080808080) = 0) do
      Inc(I, 8);
    if I >= N then
      Break;
    if P[I] < $80 then
    begin
      Inc(I);
      Continue;
    end;
    Low := $80;
    High := $BF;
    case P[I] of
      $C2..$DF: Need := 1;
      $E0..$EF:
        begin
          Need := 2;
          if P[I] = $E0 then
            Low := $A0
          else if P[I] = $ED then
            High := $9F;
        end;
      $F0..$F4:
        begin
          Need := 3;
          if P[I] = $F0 then
            Low := $90
          else if P[I] = $F4 then
            High := $8F;
        end;
    else
      Stop := I + 1;
      Reason := 'invalid start byte';
      Exit(I);
    end;
    for K := 1 to Need do
    begin
      if I + K >= N then
      begin
        Stop := N;
        Reason := 'unexpected end of data';
        Exit(I);
      end;
      if (P[I + K] < Low) or (P[I + K] > High) then
      begin
        Stop := I + K;
        Reason := 'invalid continuation byte';
        Exit(I);
      end;
      Low := $80;
      High := $BF;
    end;
    Inc(I, Need + 1);
  end;
  Result := -1;
end;

procedure RaiseBadUtf8(const Data: RawByteString; At, Stop: SizeInt;
  const Reason: string);
var
  E: EWsUnicodeDecodeError;
begin
  if Stop - At <= 1 then
    E := EWsUnicodeDecodeError.CreateFmt('''utf-8'' codec can''t decode ' +
      'byte 0x%s in position %d: %s',
      [LowerCase(HexStr(Ord(Data[At + 1]), 2)), At, Reason])
  else
    E := EWsUnicodeDecodeError.CreateFmt('''utf-8'' codec can''t decode ' +
      'bytes in position %d-%d: %s', [At, Stop - 1, Reason]);
  E.Reason := Reason;
  E.StartPos := At;
  { DOWNPORT: raise -> error code }
  raise E;
end;

procedure CheckUtf8(const Data: RawByteString);
var
  At, Stop: SizeInt;
  Reason: string;
begin
  At := FindBadUtf8(Data, Stop, Reason);
  if At >= 0 then
    RaiseBadUtf8(Data, At, Stop, Reason);
end;

procedure CheckUtf8Part(const Data: RawByteString; out Rest: RawByteString);
var
  At, Stop: SizeInt;
  Reason: string;
begin
  Rest := '';
  At := FindBadUtf8(Data, Stop, Reason);
  if At < 0 then
    Exit;
  if Reason <> 'unexpected end of data' then
    RaiseBadUtf8(Data, At, Stop, Reason);
  Rest := Copy(Data, At + 1, Length(Data));
end;

{ ---- errors ---- }

function ErrorName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if E is ECodecsUnicodeDecodeError then
    Result := 'UnicodeDecodeError'
  else if E is ECodecsUnicodeError then
    Result := 'UnicodeError'
  else if E is EBase64Error then
    Result := 'Error'
  else if E is EArgumentException then
    Result := 'ValueError'
  else
    Result := E.ClassName;
end;

constructor EWebSocketError.Create(const Msg: string);
begin
  inherited Create(Msg);
end;

procedure EWebSocketError.Assign(E: EWebSocketError);
begin
  Message := E.Message;
  CauseName := E.CauseName;
  CauseText := E.CauseText;
end;

procedure EWebSocketError.SetCause(E: Exception);
begin
  CauseName := ErrorName(E);
  CauseText := E.Message;
end;

function EWebSocketError.Clone: EWebSocketError;
begin
  Result := EWebSocketErrorClass(ClassType).Create('');
  Result.Assign(Self);
end;

function EWebSocketError.PyName: string;
begin
  Result := 'WebSocketException';
end;

constructor EWsForeignError.CreateFrom(E: Exception);
begin
  Create(E.Message);
  FName := ErrorName(E);
end;

procedure EWsForeignError.Assign(E: EWebSocketError);
begin
  inherited Assign(E);
  FName := EWsForeignError(E).FName;
end;

function EWsForeignError.PyName: string;
begin
  Result := FName;
end;

constructor EWsConnectionClosed.CreateClosed(AHasRcvd: Boolean;
  const ARcvd: TWsClose; AHasSent: Boolean; const ASent: TWsClose;
  AOrder: TWsCloseOrder);
var
  Msg: string;
begin
  if not AHasRcvd then
  begin
    if not AHasSent then
      Msg := 'no close frame received or sent'
    else
      Msg := 'sent ' + ASent.Text + '; no close frame received';
  end
  else if not AHasSent then
    Msg := 'received ' + ARcvd.Text + '; no close frame sent'
  else if AOrder = coRcvdThenSent then
  begin
    Msg := 'received ' + ARcvd.Text;
    Msg := Msg + '; then sent ' + ASent.Text;
  end
  else
  begin
    Msg := 'sent ' + ASent.Text;
    Msg := Msg + '; then received ' + ARcvd.Text;
  end;
  Create(Msg);
  HasRcvd := AHasRcvd;
  Rcvd := ARcvd;
  HasSent := AHasSent;
  Sent := ASent;
  Order := AOrder;
end;

procedure EWsConnectionClosed.Assign(E: EWebSocketError);
var
  Other: EWsConnectionClosed;
begin
  inherited Assign(E);
  Other := EWsConnectionClosed(E);
  HasRcvd := Other.HasRcvd;
  Rcvd := Other.Rcvd;
  HasSent := Other.HasSent;
  Sent := Other.Sent;
  Order := Other.Order;
end;

function EWsConnectionClosed.PyName: string;
begin
  Result := 'ConnectionClosed';
end;

function EWsConnectionClosedOK.PyName: string;
begin
  Result := 'ConnectionClosedOK';
end;

function EWsConnectionClosedError.PyName: string;
begin
  Result := 'ConnectionClosedError';
end;

constructor EWsInvalidURI.CreateUri(const Uri, Msg: string);
begin
  Create(Uri + ' isn''t a valid URI: ' + Msg);
end;

function EWsInvalidURI.PyName: string;
begin
  Result := 'InvalidURI';
end;

constructor EWsInvalidProxy.CreateProxy(const Proxy, Msg: string);
begin
  Create(Proxy + ' isn''t a valid proxy: ' + Msg);
end;

function EWsInvalidProxy.PyName: string;
begin
  Result := 'InvalidProxy';
end;

function EWsInvalidHandshake.PyName: string;
begin
  Result := 'InvalidHandshake';
end;

function EWsSecurityError.PyName: string;
begin
  Result := 'SecurityError';
end;

function EWsRequestLineTooLong.PyName: string;
begin
  Result := 'RequestLineTooLong';
end;

function EWsStatusLineTooLong.PyName: string;
begin
  Result := 'StatusLineTooLong';
end;

function EWsHeaderLineTooLong.PyName: string;
begin
  Result := 'HeaderLineTooLong';
end;

function EWsTooManyHeaders.PyName: string;
begin
  Result := 'TooManyHeaders';
end;

function EWsInvalidMessage.PyName: string;
begin
  Result := 'InvalidMessage';
end;

constructor EWsInvalidMethod.CreateMethod(const Method: string);
begin
  Create('unsupported HTTP method: ' + Method);
end;

function EWsInvalidMethod.PyName: string;
begin
  Result := 'InvalidMethod';
end;

constructor EWsInvalidProtocol.CreateProtocol(const Protocol: string);
begin
  Create('unsupported HTTP version: ' + Protocol);
end;

function EWsInvalidProtocol.PyName: string;
begin
  Result := 'InvalidProtocol';
end;

constructor EWsInvalidStatus.CreateResponse(const AResponse: TWsResponse);
begin
  Create('server rejected WebSocket connection: HTTP ' +
    IntToStr(AResponse.StatusCode));
  Response := AResponse;
end;

procedure EWsInvalidStatus.Assign(E: EWebSocketError);
begin
  inherited Assign(E);
  Response := EWsInvalidStatus(E).Response;
end;

function EWsInvalidStatus.PyName: string;
begin
  Result := 'InvalidStatus';
end;

function EWsProxyError.PyName: string;
begin
  Result := 'ProxyError';
end;

function EWsInvalidProxyMessage.PyName: string;
begin
  Result := 'InvalidProxyMessage';
end;

constructor EWsInvalidProxyStatus.CreateResponse(
  const AResponse: TWsResponse);
begin
  Create('proxy rejected connection: HTTP ' +
    IntToStr(AResponse.StatusCode));
  Response := AResponse;
end;

procedure EWsInvalidProxyStatus.Assign(E: EWebSocketError);
begin
  inherited Assign(E);
  Response := EWsInvalidProxyStatus(E).Response;
end;

function EWsInvalidProxyStatus.PyName: string;
begin
  Result := 'InvalidProxyStatus';
end;

constructor EWsInvalidHeader.CreateMissing(const AName: string);
begin
  Create('missing ' + AName + ' header');
  Name := AName;
end;

constructor EWsInvalidHeader.CreateHeader(const AName, AValue: string);
begin
  if AValue = '' then
    Create('empty ' + AName + ' header')
  else
    Create('invalid ' + AName + ' header: ' + AValue);
  Name := AName;
  HasValue := True;
  Value := AValue;
end;

constructor EWsInvalidHeader.CreateFormat(const AName, Error,
  Header: string; At: Integer);
begin
  CreateHeader(AName, Error + ' at ' + IntToStr(At) + ' in ' + Header);
end;

procedure EWsInvalidHeader.Assign(E: EWebSocketError);
var
  Other: EWsInvalidHeader;
begin
  inherited Assign(E);
  Other := EWsInvalidHeader(E);
  Name := Other.Name;
  HasValue := Other.HasValue;
  Value := Other.Value;
end;

function EWsInvalidHeader.PyName: string;
begin
  Result := 'InvalidHeader';
end;

function EWsInvalidHeaderFormat.PyName: string;
begin
  Result := 'InvalidHeaderFormat';
end;

function EWsInvalidHeaderValue.PyName: string;
begin
  Result := 'InvalidHeaderValue';
end;

function EWsInvalidOrigin.PyName: string;
begin
  Result := 'InvalidOrigin';
end;

function EWsInvalidUpgrade.PyName: string;
begin
  Result := 'InvalidUpgrade';
end;

function EWsNegotiationError.PyName: string;
begin
  Result := 'NegotiationError';
end;

constructor EWsDuplicateParameter.CreateParameter(const Name: string);
begin
  Create('duplicate parameter: ' + Name);
end;

function EWsDuplicateParameter.PyName: string;
begin
  Result := 'DuplicateParameter';
end;

constructor EWsInvalidParameterName.CreateParameter(const Name: string);
begin
  Create('invalid parameter name: ' + Name);
end;

function EWsInvalidParameterName.PyName: string;
begin
  Result := 'InvalidParameterName';
end;

constructor EWsInvalidParameterValue.CreateParameter(const Name: string;
  HasValue: Boolean; const Value: string);
begin
  if not HasValue then
    Create('missing value for parameter ' + Name)
  else if Value = '' then
    Create('empty value for parameter ' + Name)
  else
    Create('invalid value for parameter ' + Name + ': ' + Value);
end;

function EWsInvalidParameterValue.PyName: string;
begin
  Result := 'InvalidParameterValue';
end;

function EWsProtocolError.PyName: string;
begin
  Result := 'ProtocolError';
end;

constructor EWsPayloadTooBig.CreateSize(ASize: QWord; AMaxSize: Int64);
begin
  Create('');
  HasSize := True;
  Size := ASize;
  MaxSize := AMaxSize;
  CurrentSize := -1;
  Describe;
end;

constructor EWsPayloadTooBig.CreateUnknown(AMaxSize: Int64);
begin
  Create('');
  MaxSize := AMaxSize;
  CurrentSize := -1;
  Describe;
end;

procedure EWsPayloadTooBig.Describe;
var
  Msg: string;
begin
  Msg := 'frame ';
  if HasSize then
    Msg := Msg + 'with ' + UIntToStr(Size) + ' bytes ';
  if CurrentSize >= 0 then
    Msg := Msg + 'after reading ' + IntToStr(CurrentSize) + ' bytes ';
  Message := Msg + 'exceeds limit of ' + IntToStr(MaxSize) + ' bytes';
end;

procedure EWsPayloadTooBig.SetCurrentSize(ASize: Int64);
begin
  if ASize < 0 then
    Exit;
  Inc(MaxSize, ASize);
  CurrentSize := ASize;
  Describe;
end;

procedure EWsPayloadTooBig.Assign(E: EWebSocketError);
var
  Other: EWsPayloadTooBig;
begin
  inherited Assign(E);
  Other := EWsPayloadTooBig(E);
  HasSize := Other.HasSize;
  Size := Other.Size;
  MaxSize := Other.MaxSize;
  CurrentSize := Other.CurrentSize;
end;

function EWsPayloadTooBig.PyName: string;
begin
  Result := 'PayloadTooBig';
end;

constructor EWsTooManyFragments.CreateLimit(MaxFragments: Integer);
begin
  Create('fragmented message exceeds limit of ' + IntToStr(MaxFragments) +
    ' frames');
end;

function EWsTooManyFragments.PyName: string;
begin
  Result := 'TooManyFragments';
end;

function EWsInvalidState.PyName: string;
begin
  Result := 'InvalidState';
end;

function EWsConcurrencyError.PyName: string;
begin
  Result := 'ConcurrencyError';
end;

function EWsMultipleValuesError.PyName: string;
begin
  Result := 'MultipleValuesError';
end;

function EWsUnicodeDecodeError.PyName: string;
begin
  Result := 'UnicodeDecodeError';
end;

{ ---- Headers ---- }

{ [\x09\x20-\x7e\x80-\xff]* }
function IsHeaderValue(const Data: RawByteString): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(Data) do
    if not (Data[I] in [#9, #$20..#$7E, #$80..#$FF]) then
      Exit(False);
  Result := True;
end;

{ How often the header is there; At is the first one }
function TWsHeaders.Find(const Name: string; out At: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  At := -1;
  for I := 0 to High(FItems) do
    if SameText(FItems[I].Name, Name) then
    begin
      if Result = 0 then
        At := I;
      Inc(Result);
    end;
end;

function TWsHeaders.Count: Integer;
begin
  Result := Length(Keys);
end;

function TWsHeaders.Contains(const Name: string): Boolean;
var
  At: Integer;
begin
  Result := Find(Name, At) > 0;
end;

function TWsHeaders.TryGet(const Name: string; out Value: string): Boolean;
var
  At: Integer;
begin
  Value := '';
  case Find(Name, At) of
    0: Exit(False);
    1: Value := FItems[At].Value;
  else
    { DOWNPORT: raise -> error code }
    raise EWsMultipleValuesError.Create(StringX.PythonReprStr(Name));
  end;
  Result := True;
end;

function TWsHeaders.Get(const Name: string): string;
begin
  if not TryGet(Name, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(StringX.PythonReprStr(LowerCase(Name)));
end;

function TWsHeaders.GetAll(const Name: string): TStringArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  N := 0;
  for I := 0 to High(FItems) do
    if SameText(FItems[I].Name, Name) then
    begin
      Result[N] := FItems[I].Value;
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure TWsHeaders.SetInsecure(const Name, Value: string);
var
  N: Integer;
begin
  N := Length(FItems);
  SetLength(FItems, N + 1);
  FItems[N].Name := Name;
  FItems[N].Value := Value;
end;

procedure TWsHeaders.Add(const Name, Value: string);
begin
  if not IsHeaderValue(ToLatin1(Value, False)) then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader(Name, Value);
  SetInsecure(Name, Value);
end;

procedure TWsHeaders.SetDefault(const Name, Value: string);
var
  Old: string;
begin
  if not TryGet(Name, Old) then
    Add(Name, Value);
end;

procedure TWsHeaders.Update(const Other: TWsHeaders);
var
  I: Integer;
begin
  for I := 0 to High(Other.FItems) do
    Add(Other.FItems[I].Name, Other.FItems[I].Value);
end;

procedure TWsHeaders.Delete(const Name: string);
var
  Left: TWsHeaderArray;
  I, N, At: Integer;
begin
  if Find(Name, At) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create(StringX.PythonReprStr(LowerCase(Name)));
  Left := nil;
  SetLength(Left, Length(FItems));
  N := 0;
  for I := 0 to High(FItems) do
    if not SameText(FItems[I].Name, Name) then
    begin
      Left[N] := FItems[I];
      Inc(N);
    end;
  SetLength(Left, N);
  FItems := Left;
end;

procedure TWsHeaders.Clear;
begin
  FItems := nil;
end;

function TWsHeaders.Keys: TStringArray;
var
  I, N, At: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  N := 0;
  for I := 0 to High(FItems) do
  begin
    Find(FItems[I].Name, At);
    if At = I then
    begin
      Result[N] := LowerCase(FItems[I].Name);
      Inc(N);
    end;
  end;
  SetLength(Result, N);
end;

function TWsHeaders.RawItems: TWsHeaderArray;
begin
  Result := Copy(FItems);
end;

function TWsHeaders.Text: string;
var
  B: TStringBuilder;
  I: Integer;
begin
  B := PyTypes.SBCreate;
  for I := 0 to High(FItems) do
  begin
    PyTypes.SBAppend(B, FItems[I].Name);
    PyTypes.SBAppend(B, ': ');
    PyTypes.SBAppend(B, FItems[I].Value);
    PyTypes.SBAppend(B, #13#10);
  end;
  PyTypes.SBAppend(B, #13#10);
  Result := PyTypes.SBToString(B);
end;

function TWsHeaders.Serialize: RawByteString;
begin
  Result := ToLatin1(Text, True);
end;

function TWsHeaders.Repr: string;
var
  I: Integer;
begin
  Result := 'Headers([';
  for I := 0 to High(FItems) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + StringX.PythonReprStr(FItems[I].Name);
    Result := Result + ', ' + StringX.PythonReprStr(FItems[I].Value) + ')';
  end;
  Result := Result + '])';
end;

function TWsHeaders.SameAs(const Other: TWsHeaders): Boolean;
var
  Names, A, B: TStringArray;
  I, J: Integer;
begin
  Names := Keys;
  if Length(Names) <> Other.Count then
    Exit(False);
  for I := 0 to High(Names) do
  begin
    A := GetAll(Names[I]);
    B := Other.GetAll(Names[I]);
    if Length(A) <> Length(B) then
      Exit(False);
    for J := 0 to High(A) do
      if A[J] <> B[J] then
        Exit(False);
  end;
  Result := True;
end;

function MakeHeader(const Name, Value: string): TWsHeader;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

function MakeHeaders(const Items: array of TWsHeader): TWsHeaders;
var
  I: Integer;
begin
  Result := Default(TWsHeaders);
  for I := 0 to High(Items) do
    Result.Add(Items[I].Name, Items[I].Value);
end;

{ ---- requests and responses ---- }

function MakeRequest(const Path: string; const Headers: TWsHeaders):
  TWsRequest;
begin
  Result.Path := Path;
  Result.Headers := Headers;
  Result.Method := 'GET';
  Result.Protocol := 'HTTP/1.1';
end;

function MakeResponse(StatusCode: Integer; const ReasonPhrase: string;
  const Headers: TWsHeaders; const Body: RawByteString): TWsResponse;
begin
  Result.StatusCode := StatusCode;
  Result.ReasonPhrase := ReasonPhrase;
  Result.Headers := Headers;
  Result.Body := Body;
end;

function TWsRequest.Serialize: RawByteString;
begin
  { a path is ASCII: ParseUri has quoted the rest }
  Result := Method + ' ' + Path + ' ' + Protocol + #13#10;
  Result := Result + Headers.Serialize;
end;

function TWsResponse.Serialize: RawByteString;
begin
  Result := ToLatin1('HTTP/1.1 ' + IntToStr(StatusCode) + ' ' +
    ReasonPhrase + #13#10, True);
  Result := Result + Headers.Serialize;
  Result := Result + Body;
end;

{ ---- frames ---- }

function OpcodeName(Opcode: Integer): string;
begin
  case Opcode of
    OP_CONT: Result := 'CONT';
    OP_TEXT: Result := 'TEXT';
    OP_BINARY: Result := 'BINARY';
    OP_CLOSE: Result := 'CLOSE';
    OP_PING: Result := 'PING';
    OP_PONG: Result := 'PONG';
  else
    Result := '';
  end;
end;

function MakeFrame(Opcode: Integer; const Data: RawByteString;
  Fin: Boolean): TWsFrame;
begin
  Result.Opcode := Opcode;
  Result.Data := Data;
  Result.Fin := Fin;
  Result.Rsv1 := False;
  Result.Rsv2 := False;
  Result.Rsv3 := False;
end;

procedure TWsFrame.Check;
begin
  if Rsv1 or Rsv2 or Rsv3 then
    { DOWNPORT: raise -> error code }
    raise EWsProtocolError.Create('reserved bits must be 0');
  if Opcode >= OP_CLOSE then
  begin
    if Length(Data) > 125 then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('control frame too long');
    if not Fin then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('fragmented control frame');
  end;
end;

{ '0a ff ...' }
function HexDump(const Data: RawByteString): string;
const
  Digits: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  if Data = '' then
    Exit;
  SetLength(Result, Length(Data) * 3 - 1);
  for I := 1 to Length(Data) do
  begin
    Result[I * 3 - 2] := Digits[Ord(Data[I]) shr 4];
    Result[I * 3 - 1] := Digits[Ord(Data[I]) and 15];
    if I < Length(Data) then
      Result[I * 3] := ' ';
  end;
end;

{ data.decode(errors='replace') }
function DecodeReplace(const Data: RawByteString): string;
begin
  if PyStr.IsAscii(Data) then
    Result := Data
  else
    Result := Codecs.CodecDecodeBytes(PyIO.BytesOf(Data), 'utf-8',
      'replace');
end;

function IsUtf8Fragment(const Data: RawByteString; MustStartClean: Boolean;
  MustEndClean: Boolean): Boolean;
var
  First, Last, MinLast, SeqLen, Total: Integer;
  B: Byte;
  Stop: SizeInt;
  Reason: string;
  Part: RawByteString;
begin
  { positions from 0; Last is behind the last byte that counts }
  Total := Length(Data);
  First := 0;
  Last := Total;
  if not MustStartClean then
    while (First < 3) and (First < Total) and
      (Ord(Data[First + 1]) and $C0 = $80) do
      Inc(First);
  if not MustEndClean then
  begin
    Dec(Last);
    MinLast := Total - 4;
    if MinLast < First then
      MinLast := First;
    while Last >= MinLast do
    begin
      B := Ord(Data[Last + 1]);
      if B and $C0 = $80 then
      begin
        Dec(Last);
        Continue;
      end;
      if B and $80 = 0 then
        SeqLen := 1
      else if B and $E0 = $C0 then
        SeqLen := 2
      else if B and $F0 = $E0 then
        SeqLen := 3
      else if B and $F8 = $F0 then
        SeqLen := 4
      else
        SeqLen := 0;
      { the last character is whole }
      if SeqLen <= Total - Last then
        Last := Total;
      Break;
    end;
    { data[start:-1] }
    if Last < 0 then
      Last := Total + Last;
  end;
  Part := Copy(Data, First + 1, Last - First);
  if FindBadUtf8(Part, Stop, Reason) >= 0 then
    Exit(False);
  Result := Pos('\x', StringX.PythonReprStr(Part)) = 0;
end;

{ [\x09-\x0D\x20-\x7E]* }
function IsPlainAscii(const Data: RawByteString): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(Data) do
    if not (Data[I] in [#9..#13, #$20..#$7E]) then
      Exit(False);
  Result := True;
end;

type
  TIsText = (itUnknown, itText, itBinary);

function DefaultIsText(Opcode: Integer): TIsText;
begin
  case Opcode of
    OP_TEXT, OP_CLOSE: Result := itText;
    OP_BINARY: Result := itBinary;
  else
    Result := itUnknown;
  end;
end;

function DescribeData(const Frame: TWsFrame; out IsText: TIsText): string;
var
  Binary, Head, Tail: RawByteString;
  C: TWsClose;
  Cut, Count, TailSize: Integer;
begin
  Result := '';
  if Frame.Data = '' then
  begin
    IsText := DefaultIsText(Frame.Opcode);
    Exit('''''');
  end;
  if Frame.Opcode = OP_CLOSE then
  begin
    try
      C := ParseClose(Frame.Data);
      Result := C.Text;
      IsText := itText;
    except
      on EPyError do
      begin
        Result := HexDump(Frame.Data);
        IsText := itBinary;
      end;
    end;
  end
  else if Frame.Opcode > OP_CLOSE then
  begin
    if IsPlainAscii(Frame.Data) then
    begin
      Result := StringX.PythonReprStr(Frame.Data);
      IsText := itText;
    end
    else
    begin
      Result := HexDump(Frame.Data);
      IsText := itBinary;
    end;
  end
  else
  begin
    IsText := itBinary;
    if Length(Frame.Data) > 4 * MaxLogSize then
    begin
      { only the ends matter }
      Head := Copy(Frame.Data, 1, 8 * MaxLogSize div 3);
      TailSize := (4 * MaxLogSize + 2) div 3;
      Tail := Copy(Frame.Data, Length(Frame.Data) - TailSize + 1, TailSize);
      if IsUtf8Fragment(Head, Frame.Opcode <> OP_CONT) and
        IsUtf8Fragment(Tail, False, Frame.Fin) then
      begin
        IsText := itText;
        Result := StringX.PythonReprStr(DecodeReplace(Head + Tail));
      end;
    end
    else if IsUtf8Fragment(Frame.Data, Frame.Opcode <> OP_CONT,
      Frame.Fin) then
    begin
      IsText := itText;
      Result := StringX.PythonReprStr(DecodeReplace(Frame.Data));
    end;
    if IsText = itBinary then
    begin
      Binary := Frame.Data;
      if Length(Binary) > MaxLogSize div 3 then
      begin
        Cut := (MaxLogSize div 3 - 1) div 3;
        { the zeros will be dots, for they are cut out below }
        Binary := Copy(Binary, 1, 2 * Cut) + #0#0 +
          Copy(Binary, Length(Binary) - Cut + 1, Cut);
      end;
      Result := HexDump(Binary);
    end;
  end;
  Count := PyStr.Len(Result);
  if Count > MaxLogSize then
  begin
    Cut := MaxLogSize div 3 - 1;
    Result := PyStr.Slice(Result, 0, 2 * Cut) + '...' +
      PyStr.Slice(Result, Count - Cut, Count);
  end;
end;

function TWsFrame.Text: string;
var
  IsText: TIsText;
  Parts: string;
begin
  Result := OpcodeName(Opcode) + ' ' + DescribeData(Self, IsText) + ' [';
  Parts := '';
  if IsText <> DefaultIsText(Opcode) then
    if IsText = itText then
      Parts := 'text, '
    else
      Parts := 'binary, ';
  Parts := Parts + IntToStr(Length(Data)) + ' byte';
  if Length(Data) <> 1 then
    Parts := Parts + 's';
  if not Fin then
    Parts := Parts + ', continued';
  Result := Result + Parts + ']';
end;

function SerializeFrame(const Frame: TWsFrame; Mask: Boolean;
  const Extensions: TWsExtensionArray): RawByteString;
var
  F: TWsFrame;
  Head, Key: RawByteString;
  Head1, Head2, I: Integer;
  Count: SizeInt;
begin
  F := Frame;
  F.Check;
  for I := 0 to High(Extensions) do
    Extensions[I].Encode(F);
  Head1 := F.Opcode;
  if F.Fin then
    Head1 := Head1 or $80;
  if F.Rsv1 then
    Head1 := Head1 or $40;
  if F.Rsv2 then
    Head1 := Head1 or $20;
  if F.Rsv3 then
    Head1 := Head1 or $10;
  Head2 := 0;
  if Mask then
    Head2 := $80;
  Count := Length(F.Data);
  Head := Chr(Head1);
  if Count < 126 then
    Head := Head + Chr(Head2 or Count)
  else if Count < 65536 then
    Head := Head + Chr(Head2 or 126) + Chr(Count shr 8) +
      Chr(Count and $FF)
  else
  begin
    Head := Head + Chr(Head2 or 127);
    for I := 7 downto 0 do
      Head := Head + Chr((Int64(Count) shr (I * 8)) and $FF);
  end;
  if Mask then
  begin
    Key := RandomBytes(4);
    Head := Head + Key;
  end;
  Result := '';
  SetLength(Result, Length(Head) + Count);
  Move(Head[1], Result[1], Length(Head));
  if Count > 0 then
    Move(F.Data[1], Result[Length(Head) + 1], Count);
  if Mask then
    ApplyMask(Result, Key, Length(Head) + 1);
end;

function IsOkCloseCode(Code: Integer): Boolean;
begin
  Result := (Code = CLOSE_NORMAL_CLOSURE) or (Code = CLOSE_GOING_AWAY) or
    (Code = CLOSE_NO_STATUS_RCVD);
end;

function MakeClose(Code: Integer; const Reason: string): TWsClose;
begin
  Result.Code := Code;
  Result.Reason := Reason;
end;

procedure TWsClose.Check;
begin
  case Code of
    CLOSE_NORMAL_CLOSURE..CLOSE_UNSUPPORTED_DATA,
    CLOSE_INVALID_DATA..CLOSE_BAD_GATEWAY, 3000..4999: ;
  else
    { DOWNPORT: raise -> error code }
    raise EWsProtocolError.Create('invalid status code');
  end;
end;

function TWsClose.Text: string;
begin
  case Code of
    3000..3999: Result := 'registered';
    4000..4999: Result := 'private use';
    CLOSE_NORMAL_CLOSURE: Result := 'OK';
    CLOSE_GOING_AWAY: Result := 'going away';
    CLOSE_PROTOCOL_ERROR: Result := 'protocol error';
    CLOSE_UNSUPPORTED_DATA: Result := 'unsupported data';
    CLOSE_NO_STATUS_RCVD: Result := 'no status received [internal]';
    CLOSE_ABNORMAL_CLOSURE: Result := 'abnormal closure [internal]';
    CLOSE_INVALID_DATA: Result := 'invalid frame payload data';
    CLOSE_POLICY_VIOLATION: Result := 'policy violation';
    CLOSE_MESSAGE_TOO_BIG: Result := 'message too big';
    CLOSE_MANDATORY_EXTENSION: Result := 'mandatory extension';
    CLOSE_INTERNAL_ERROR: Result := 'internal error';
    CLOSE_SERVICE_RESTART: Result := 'service restart';
    CLOSE_TRY_AGAIN_LATER: Result := 'try again later';
    CLOSE_BAD_GATEWAY: Result := 'bad gateway';
    CLOSE_TLS_HANDSHAKE: Result := 'TLS handshake failure [internal]';
  else
    Result := 'unknown';
  end;
  Result := IntToStr(Code) + ' (' + Result + ')';
  if Reason <> '' then
    Result := Result + ' ' + Reason;
end;

function TWsClose.Serialize: RawByteString;
begin
  Check;
  Result := Chr(Code shr 8) + Chr(Code and $FF) + Reason;
end;

function ParseClose(const Data: RawByteString): TWsClose;
begin
  if Length(Data) = 0 then
    Exit(MakeClose(CLOSE_NO_STATUS_RCVD, ''));
  if Length(Data) < 2 then
    { DOWNPORT: raise -> error code }
    raise EWsProtocolError.Create('close frame too short');
  Result.Code := Ord(Data[1]) shl 8 or Ord(Data[2]);
  Result.Reason := Copy(Data, 3, Length(Data));
  CheckUtf8(Result.Reason);
  Result.Check;
end;

procedure ApplyMask(var Data: RawByteString; const Mask: RawByteString;
  First: SizeInt);
var
  P: PByte;
  Left: SizeInt;
  Wide: QWord;
  Key: array[0..7] of Byte;
  I: Integer;
begin
  if Length(Mask) <> 4 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('mask must contain 4 bytes');
  Left := Length(Data) - First + 1;
  if Left <= 0 then
    Exit;
  UniqueString(Data);
  for I := 0 to 7 do
    Key[I] := Ord(Mask[I and 3 + 1]);
  Wide := PQWord(@Key[0])^;
  P := PByte(@Data[First]);
  while Left >= 8 do
  begin
    unaligned(PQWord(P)^) := unaligned(PQWord(P)^) xor Wide;
    Inc(P, 8);
    Dec(Left, 8);
  end;
  for I := 0 to Left - 1 do
    P[I] := P[I] xor Key[I];
end;

{ ---- StreamReader ---- }

function TWsStreamReader.Size: SizeInt;
begin
  Result := FStop - FStart;
end;

{ The first N bytes, which are there }
function TWsStreamReader.Take(N: SizeInt): RawByteString;
begin
  Result := Copy(FBuffer, FStart + 1, N);
  Inc(FStart, N);
  FScanned := 0;
  if FStart = FStop then
  begin
    FStart := 0;
    FStop := 0;
    { a big buffer is not kept }
    if Length(FBuffer) > 1 shl 20 then
      FBuffer := '';
  end;
end;

procedure TWsStreamReader.FeedData(const Data: RawByteString);
var
  Need, Room: SizeInt;
  Fresh: RawByteString;
begin
  if FEof then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('stream ended');
  if Data = '' then
    Exit;
  Need := Size + Length(Data);
  if FStop + Length(Data) > Length(FBuffer) then
  begin
    { a new buffer with room for more }
    Room := Length(FBuffer);
    if Need > Room div 2 then
      Room := Need * 2;
    Fresh := '';
    SetLength(Fresh, Room);
    if Size > 0 then
      Move(FBuffer[FStart + 1], Fresh[1], Size);
    FStop := Size;
    FStart := 0;
    FBuffer := Fresh;
  end;
  Move(Data[1], FBuffer[FStop + 1], Length(Data));
  Inc(FStop, Length(Data));
end;

procedure TWsStreamReader.FeedEof;
begin
  if FEof then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('stream ended');
  FEof := True;
end;

procedure TWsStreamReader.Discard;
begin
  FBuffer := '';
  FStart := 0;
  FStop := 0;
  FScanned := 0;
end;

function TWsStreamReader.ReadLine(Max: SizeInt;
  TooLong: EWebSocketErrorClass; out Line: RawByteString): Boolean;
var
  N: SizeInt;
begin
  Line := '';
  N := 0;
  if Size > FScanned then
    N := IndexByte(FBuffer[FStart + FScanned + 1], Size - FScanned, 10) + 1;
  if N = 0 then
  begin
    { no line feed yet }
    N := Size;
    if N > Max then
      { DOWNPORT: raise -> error code }
      raise TooLong.Create(Format(
        'read %d bytes, expected no more than %d bytes', [N, Max]));
    if FEof then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.CreateFmt('stream ends after %d bytes, before end ' +
        'of line', [N]);
    FScanned := N;
    Exit(False);
  end;
  Inc(N, FScanned);
  if N > Max then
    { DOWNPORT: raise -> error code }
    raise TooLong.Create(Format(
      'read %d bytes, expected no more than %d bytes', [N, Max]));
  Line := Take(N);
  Result := True;
end;

function TWsStreamReader.ReadExact(N: SizeInt; out Data: RawByteString):
  Boolean;
begin
  Data := '';
  if Size < N then
  begin
    if FEof then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.CreateFmt('stream ends after %d bytes, expected ' +
        '%d bytes', [Size, N]);
    Exit(False);
  end;
  Data := Take(N);
  Result := True;
end;

function TWsStreamReader.ReadToEof(Max: SizeInt;
  TooLong: EWebSocketErrorClass; out Data: RawByteString): Boolean;
begin
  Data := '';
  if not FEof then
  begin
    if Size > Max then
      { DOWNPORT: raise -> error code }
      raise TooLong.Create(Format(
        'read %d bytes, expected no more than %d bytes', [Size, Max]));
    Exit(False);
  end;
  Data := Take(Size);
  Result := True;
end;

function TWsStreamReader.AtEof(out AtEnd: Boolean): Boolean;
begin
  AtEnd := False;
  if Size > 0 then
    Exit(True);
  AtEnd := FEof;
  Result := FEof;
end;

{ ---- Frame.parse ---- }

function TWsFrameParser.Step(Reader: TWsStreamReader; Masked: Boolean;
  MaxSize: Int64; out Frame: TWsFrame): Boolean;
var
  Data: RawByteString;
  I, N: Integer;
begin
  Frame := Default(TWsFrame);
  Result := False;
  if FState = 0 then
  begin
    { the two bytes that every frame has }
    if not Reader.ReadExact(2, Data) then
      Exit;
    FHead1 := Ord(Data[1]);
    FHead2 := Ord(Data[2]);
    if OpcodeName(FHead1 and $0F) = '' then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('invalid opcode');
    if (FHead2 and $80 <> 0) <> Masked then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('incorrect masking');
    FLength := FHead2 and $7F;
    FMask := '';
    FState := 1;
  end;
  if FState = 1 then
  begin
    { the length, if it does not fit there }
    if FLength >= 126 then
    begin
      N := 2;
      if FLength = 127 then
        N := 8;
      if not Reader.ReadExact(N, Data) then
        Exit;
      FLength := 0;
      for I := 1 to N do
        FLength := FLength shl 8 or Ord(Data[I]);
    end;
    if (MaxSize >= 0) and (FLength > QWord(MaxSize)) then
      { DOWNPORT: raise -> error code }
      raise EWsPayloadTooBig.CreateSize(FLength, MaxSize);
    { more than any stream has }
    if FLength > QWord(High(SizeInt)) then
      FLength := QWord(High(SizeInt));
    FState := 2;
  end;
  if FState = 2 then
  begin
    if Masked then
      if not Reader.ReadExact(4, FMask) then
        Exit;
    FState := 3;
  end;
  if not Reader.ReadExact(SizeInt(FLength), Data) then
    Exit;
  FState := 0;
  if Masked then
    ApplyMask(Data, FMask);
  Frame := MakeFrame(FHead1 and $0F, Data, FHead1 and $80 <> 0);
  Frame.Rsv1 := FHead1 and $40 <> 0;
  Frame.Rsv2 := FHead1 and $20 <> 0;
  Frame.Rsv3 := FHead1 and $10 <> 0;
  Result := True;
end;

function TWsFrameParser.Idle: Boolean;
begin
  Result := FState = 0;
end;

{ ---- Request.parse and Response.parse ---- }

const
  hsFirstLine = 0;
  hsHeaders = 1;
  hsChunkSize = 2;
  hsChunk = 3;
  hsChunkEnd = 4;
  hsTrailers = 5;
  hsLengthBody = 6;
  hsEofBody = 7;
  hsDone = 8;

constructor TWsHttpParser.Create(AKind: TWsHttpKind);
begin
  inherited Create;
  FKind := AKind;
end;

{ parse_line. Doing completes the message for the end of the stream; ''
  leaves that error as it is. }
function TWsHttpParser.ReadCrlfLine(Reader: TWsStreamReader;
  TooLong: EWebSocketErrorClass; const Doing: string;
  out Line: RawByteString): Boolean;
begin
  try
    Result := Reader.ReadLine(MaxLineLength, TooLong, Line);
    if not Result then
      Exit;
    if (Length(Line) < 2) or (Line[Length(Line) - 1] <> #13) then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create('line without CRLF');
  except
    on EPyEOFError do
    begin
      if Doing = '' then
        raise;
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create('connection closed while reading HTTP ' +
        Doing);
    end;
  end;
  SetLength(Line, Length(Line) - 2);
end;

{ line.split(b' ', 2) into three parts; False if there are fewer }
function SplitThree(const Line: RawByteString; out A, B, C: RawByteString):
  Boolean;
var
  P, Q: SizeInt;
begin
  A := '';
  B := '';
  C := '';
  P := Pos(' ', Line);
  if P = 0 then
    Exit(False);
  Q := Pos(' ', Line, P + 1);
  if Q = 0 then
    Exit(False);
  A := Copy(Line, 1, P - 1);
  B := Copy(Line, P + 1, Q - P - 1);
  C := Copy(Line, Q + 1, Length(Line));
  Result := True;
end;

procedure TWsHttpParser.TakeRequestLine(const Line: RawByteString);
var
  Method, Path, Protocol: RawByteString;
begin
  if not SplitThree(Line, Method, Path, Protocol) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid HTTP request line: ' + Shown(Line));
  if (Protocol <> 'HTTP/1.1') and (Protocol <> 'HTTP/1.0') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unsupported protocol; expected HTTP/1.1 ' +
      'or HTTP/1.0: ' + Shown(Line));
  NeedAscii(Method);
  NeedAscii(Path);
  Request.Method := Method;
  Request.Path := Path;
  Request.Protocol := Protocol;
end;

{ [0-9]+ up to Max characters }
function IsDigits(const S: RawByteString; Max: Integer): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
      Exit(False);
  Result := (S <> '') and (Length(S) <= Max);
end;

procedure TWsHttpParser.TakeStatusLine(const Line: RawByteString);
var
  Protocol, Code, Reason: RawByteString;
  Status: Int64;
begin
  if not SplitThree(Line, Protocol, Code, Reason) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid HTTP status line: ' + Shown(Line));
  if FKind = hkProxyResponse then
  begin
    if (Protocol <> 'HTTP/1.1') and (Protocol <> 'HTTP/1.0') then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('unsupported protocol; expected HTTP/1.1 ' +
        'or HTTP/1.0: ' + Shown(Line));
  end
  else if Protocol <> 'HTTP/1.1' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unsupported protocol; expected HTTP/1.1: ' +
      Shown(Line));
  if not IsDigits(Code, 18) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid status code; expected integer; ' +
      'got ' + Shown(Code));
  Status := StrToInt64(Code);
  if (Status < 100) or (Status >= 600) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid status code; expected 100' +
      #$E2#$80#$93 + '599; got ' + Code);
  if not IsHeaderValue(Reason) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid HTTP reason phrase: ' +
      Shown(Reason));
  Response.StatusCode := Status;
  Response.ReasonPhrase := FromLatin1(Reason);
end;

{ parse_headers }
function TWsHttpParser.StepHeaders(Reader: TWsStreamReader;
  var Headers: TWsHeaders): Boolean;
var
  Line, Name, Value: RawByteString;
  P, I: SizeInt;
begin
  while True do
  begin
    if FHeaderCount > MaxNumHeaders then
      { DOWNPORT: raise -> error code }
      raise EWsTooManyHeaders.Create(Format(
        'expected no more than %d headers', [MaxNumHeaders]));
    if not ReadCrlfLine(Reader, EWsHeaderLineTooLong, 'headers', Line) then
      Exit(False);
    if Line = '' then
      Exit(True);
    P := Pos(':', Line);
    if P = 0 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('invalid HTTP header line: ' +
        Shown(Line));
    Name := Copy(Line, 1, P - 1);
    for I := 1 to Length(Name) do
      if not (Name[I] in TokenChars) then
        P := 0;
    if (P = 0) or (Name = '') then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('invalid HTTP header name: ' +
        Shown(Name));
    { without the blanks around }
    I := Length(Line);
    while (I > P) and (Line[I] in [' ', #9]) do
      Dec(I);
    Inc(P);
    while (P <= I) and (Line[P] in [' ', #9]) do
      Inc(P);
    Value := Copy(Line, P, I - P + 1);
    if not IsHeaderValue(Value) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('invalid HTTP header value: ' +
        Shown(Value));
    Headers.SetInsecure(Name, FromLatin1(Value));
    Inc(FHeaderCount);
  end;
end;

procedure TWsHttpParser.TakeChunkSize(const Line: RawByteString);
var
  Digits: RawByteString;
  I: Integer;
  Good: Boolean;
begin
  I := Pos(';', Line);
  if I > 0 then
    Digits := Copy(Line, 1, I - 1)
  else
    Digits := Line;
  Good := (Digits <> '') and (Length(Digits) <= 15);
  for I := 1 to Length(Digits) do
    if not (Digits[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
      Good := False;
  if not Good then
    { DOWNPORT: raise -> error code }
    raise EWsSecurityError.Create('invalid chunk size: ' + Shown(Digits));
  FChunk := StrToInt64('$' + Digits);
  if (FChunk > 0) and (Length(FBody) + FChunk > MaxBodySize) then
    { DOWNPORT: raise -> error code }
    raise EWsSecurityError.CreateFmt(
      'chunk too large: %d bytes after %d bytes', [FChunk, Length(FBody)]);
end;

{ the start of read_body, and the checks of a request }
procedure TWsHttpParser.ChooseBody;
var
  Value: string;
  Lengths: TStringArray;
  I: Integer;
begin
  FState := hsDone;
  if FKind = hkRequest then
  begin
    if FHeaders.Contains('Transfer-Encoding') then
      { DOWNPORT: raise -> error code }
      raise EPyNotImplementedError.Create(
        'transfer codings aren''t supported');
    Lengths := FHeaders.GetAll('Content-Length');
    for I := 0 to High(Lengths) do
      if Lengths[I] <> '0' then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('unsupported request body');
    Exit;
  end;
  if FKind = hkProxyResponse then
    Exit;
  if (Response.StatusCode < 200) or (Response.StatusCode = 204) or
    (Response.StatusCode = 304) then
    Exit;
  if FHeaders.TryGet('Transfer-Encoding', Value) then
  begin
    if Value <> 'chunked' then
      { DOWNPORT: raise -> error code }
      raise EPyNotImplementedError.Create('transfer coding ' + Value +
        ' isn''t supported');
    FState := hsChunkSize;
  end
  else if FHeaders.TryGet('Content-Length', Value) then
  begin
    if not IsDigits(Value, 18) then
      { DOWNPORT: raise -> error code }
      raise EWsSecurityError.Create('invalid content length: ' + Value);
    FChunk := StrToInt64(Value);
    if FChunk > MaxBodySize then
      { DOWNPORT: raise -> error code }
      raise EWsSecurityError.CreateFmt('body too large: %d bytes',
        [FChunk]);
    FState := hsLengthBody;
  end
  else
    FState := hsEofBody;
end;

function TWsHttpParser.Step(Reader: TWsStreamReader): Boolean;
var
  Data: RawByteString;
begin
  Result := False;
  while FState <> hsDone do
    case FState of
      hsFirstLine:
        begin
          if FKind = hkRequest then
          begin
            if not ReadCrlfLine(Reader, EWsRequestLineTooLong,
              'request line', Data) then
              Exit;
            TakeRequestLine(Data);
          end
          else
          begin
            if not ReadCrlfLine(Reader, EWsStatusLineTooLong, 'status line',
              Data) then
              Exit;
            TakeStatusLine(Data);
          end;
          FState := hsHeaders;
        end;
      hsHeaders:
        begin
          if not StepHeaders(Reader, FHeaders) then
            Exit;
          ChooseBody;
        end;
      hsChunkSize:
        begin
          if not ReadCrlfLine(Reader, EWsSecurityError, '', Data) then
            Exit;
          TakeChunkSize(Data);
          if FChunk = 0 then
          begin
            FHeaderCount := 0;
            FState := hsTrailers;
          end
          else
            FState := hsChunk;
        end;
      hsChunk:
        begin
          if not Reader.ReadExact(FChunk, Data) then
            Exit;
          FBody := FBody + Data;
          FState := hsChunkEnd;
        end;
      hsChunkEnd:
        begin
          if not Reader.ReadExact(2, Data) then
            Exit;
          if Data <> #13#10 then
            { DOWNPORT: raise -> error code }
            raise EPyValueError.Create('chunk without CRLF');
          FState := hsChunkSize;
        end;
      hsTrailers:
        begin
          { they are not used }
          if not StepHeaders(Reader, FTrailers) then
            Exit;
          FState := hsDone;
        end;
      hsLengthBody:
        begin
          if not Reader.ReadExact(FChunk, FBody) then
            Exit;
          FState := hsDone;
        end;
      hsEofBody:
        begin
          if not Reader.ReadToEof(MaxBodySize, EWsSecurityError, FBody) then
            Exit;
          FState := hsDone;
        end;
    end;
  if FKind = hkRequest then
    Request.Headers := FHeaders
  else
  begin
    Response.Headers := FHeaders;
    Response.Body := FBody;
  end;
  Result := True;
end;

{ ---- the syntax of headers ---- }

type
  { a header while it is parsed: At counts from 0 }
  THeaderText = record
    Name, Original: string;
    Data: RawByteString;
    At: Integer;
  end;

procedure RaiseFormat(const H: THeaderText; const Error: string;
  At: Integer);
begin
  { DOWNPORT: raise -> error code }
  raise EWsInvalidHeaderFormat.CreateFormat(H.Name, Error, H.Original, At);
end;

function OpenHeader(const Name, Header: string): THeaderText;
begin
  Result.Name := Name;
  Result.Original := Header;
  Result.Data := ToLatin1(Header, False);
  Result.At := 0;
end;

{ peek_ahead: whether the next character is C }
function NextIs(const H: THeaderText; C: Char): Boolean;
begin
  Result := (H.At < Length(H.Data)) and (H.Data[H.At + 1] = C);
end;

procedure SkipBlanks(var H: THeaderText);
begin
  while NextIs(H, ' ') or NextIs(H, #9) do
    Inc(H.At);
end;

{ the characters of a token from here; '' without one }
function TokenAt(var H: THeaderText): string;
var
  First: Integer;
begin
  First := H.At;
  while (H.At < Length(H.Data)) and (H.Data[H.At + 1] in TokenChars) do
    Inc(H.At);
  Result := Copy(H.Data, First + 1, H.At - First);
end;

function TakeToken(var H: THeaderText): string;
begin
  Result := TokenAt(H);
  if Result = '' then
    RaiseFormat(H, 'expected token', H.At);
end;

{ parse_quoted_string: the content, as bytes }
function TakeQuotedString(var H: THeaderText): RawByteString;
var
  P: Integer;
  C: Char;
begin
  Result := '';
  { behind the quote; without a match nothing is taken }
  P := H.At + 2;
  while P <= Length(H.Data) do
  begin
    C := H.Data[P];
    if C = '"' then
    begin
      H.At := P;
      Exit;
    end;
    if C = '\' then
    begin
      Inc(P);
      if P > Length(H.Data) then
        Break;
      C := H.Data[P];
      if not (C in [#9, #$20..#$7E, #$80..#$FF]) then
        Break;
    end
    else if not (C in [#9, #$20..#$7E]) then
      Break;
    Result := Result + C;
    Inc(P);
  end;
  RaiseFormat(H, 'expected quoted string', H.At);
end;

{ The commas and blanks before the first item }
procedure StartList(var H: THeaderText);
begin
  while NextIs(H, ',') do
  begin
    Inc(H.At);
    SkipBlanks(H);
  end;
end;

{ What follows an item of a list: False at the end }
function NextItem(var H: THeaderText): Boolean;
begin
  SkipBlanks(H);
  if H.At = Length(H.Data) then
    Exit(False);
  if not NextIs(H, ',') then
    RaiseFormat(H, 'expected comma', H.At);
  while NextIs(H, ',') do
  begin
    Inc(H.At);
    SkipBlanks(H);
  end;
  Result := H.At < Length(H.Data);
end;

procedure Append(var List: TStringArray; const S: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

function ParseTokens(const Name, Header: string): TStringArray;
var
  H: THeaderText;
begin
  Result := nil;
  H := OpenHeader(Name, Header);
  StartList(H);
  repeat
    Append(Result, TakeToken(H));
  until not NextItem(H);
end;

function ParseConnection(const Header: string): TStringArray;
begin
  Result := ParseTokens('Connection', Header);
end;

function ParseSubprotocol(const Header: string): TStringArray;
begin
  Result := ParseTokens('Sec-WebSocket-Protocol', Header);
end;

function ParseUpgrade(const Header: string): TStringArray;
var
  H: THeaderText;
  Item, Version: string;
  Before: Integer;
begin
  Result := nil;
  H := OpenHeader('Upgrade', Header);
  StartList(H);
  repeat
    Item := TokenAt(H);
    if Item = '' then
      RaiseFormat(H, 'expected protocol', H.At);
    { name/version }
    if NextIs(H, '/') then
    begin
      Before := H.At;
      Inc(H.At);
      Version := TokenAt(H);
      if Version <> '' then
        Item := Item + '/' + Version
      else
        H.At := Before;
    end;
    Append(Result, Item);
  until not NextItem(H);
end;

function ExtensionParameter(const Name: string): TWsExtensionParameter;
begin
  Result.Name := Name;
  Result.HasValue := False;
  Result.Value := '';
end;

function ExtensionParameter(const Name, Value: string):
  TWsExtensionParameter;
begin
  Result.Name := Name;
  Result.HasValue := True;
  Result.Value := Value;
end;

function TakeParameter(var H: THeaderText): TWsExtensionParameter;
var
  Before, I: Integer;
  Quoted: RawByteString;
begin
  Result := ExtensionParameter(TakeToken(H));
  SkipBlanks(H);
  if not NextIs(H, '=') then
    Exit;
  Inc(H.At);
  SkipBlanks(H);
  Result.HasValue := True;
  if NextIs(H, '"') then
  begin
    Before := H.At;
    Quoted := TakeQuotedString(H);
    for I := 1 to Length(Quoted) do
      if not (Quoted[I] in TokenChars) then
        RaiseFormat(H, 'invalid quoted header content', Before);
    if Quoted = '' then
      RaiseFormat(H, 'invalid quoted header content', Before);
    Result.Value := Quoted;
  end
  else
    Result.Value := TakeToken(H);
  SkipBlanks(H);
end;

function ParseExtension(const Header: string): TWsExtensionHeaders;
var
  H: THeaderText;
  N, K: Integer;
begin
  Result := nil;
  H := OpenHeader('Sec-WebSocket-Extensions', Header);
  StartList(H);
  repeat
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N].Name := TakeToken(H);
    SkipBlanks(H);
    while NextIs(H, ';') do
    begin
      Inc(H.At);
      SkipBlanks(H);
      K := Length(Result[N].Parameters);
      SetLength(Result[N].Parameters, K + 1);
      Result[N].Parameters[K] := TakeParameter(H);
    end;
  until not NextItem(H);
end;

function BuildExtension(const Extensions: TWsExtensionHeaders): string;
var
  I, J: Integer;
  P: TWsExtensionParameter;
begin
  Result := '';
  for I := 0 to High(Extensions) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Extensions[I].Name;
    for J := 0 to High(Extensions[I].Parameters) do
    begin
      P := Extensions[I].Parameters[J];
      Result := Result + '; ' + P.Name;
      if P.HasValue then
        Result := Result + '=' + P.Value;
    end;
  end;
end;

function ParametersRepr(const Params: TWsExtensionParameters): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Params) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + StringX.PythonReprStr(Params[I].Name) + ', ';
    if Params[I].HasValue then
      Result := Result + StringX.PythonReprStr(Params[I].Value)
    else
      Result := Result + 'None';
    Result := Result + ')';
  end;
  Result := Result + ']';
end;

function BuildSubprotocol(const Subprotocols: array of string): string;
begin
  Result := PyStr.Join(', ', Subprotocols);
end;

procedure ValidateSubprotocols(const Subprotocols: array of string);
var
  I, J: Integer;
  Good: Boolean;
begin
  for I := 0 to High(Subprotocols) do
  begin
    Good := Subprotocols[I] <> '';
    for J := 1 to Length(Subprotocols[I]) do
      if not (Subprotocols[I][J] in TokenChars) then
        Good := False;
    if not Good then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('invalid subprotocol: ' + Subprotocols[I]);
  end;
end;

{ build_quoted_string }
function QuotedString(const Value: string): string;
begin
  if not IsHeaderValue(ToLatin1(Value, False)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'invalid characters for quoted-string encoding');
  Result := PyStr.Replace(Value, '\', '\\');
  Result := '"' + PyStr.Replace(Result, '"', '\"') + '"';
end;

function BuildWwwAuthenticateBasic(const Realm: string): string;
begin
  Result := 'Basic realm=' + QuotedString(Realm) + ', charset="UTF-8"';
end;

procedure ParseAuthorizationBasic(const Header: string;
  out Username, Password: string);
var
  H: THeaderText;
  Scheme, Credentials, Both: string;
  First, P: Integer;
begin
  Username := '';
  Password := '';
  H := OpenHeader('Authorization', Header);
  Scheme := TakeToken(H);
  if LowerCase(Scheme) <> 'basic' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader('Authorization',
      'unsupported scheme: ' + Scheme);
  if not NextIs(H, ' ') then
    RaiseFormat(H, 'expected space after scheme', H.At);
  Inc(H.At);
  First := H.At;
  while (H.At < Length(H.Data)) and (H.Data[H.At + 1] in ['A'..'Z',
    'a'..'z', '0'..'9', '-', '.', '_', '~', '+', '/']) do
    Inc(H.At);
  if H.At = First then
    RaiseFormat(H, 'expected token68', H.At);
  while NextIs(H, '=') do
    Inc(H.At);
  if H.At < Length(H.Data) then
    RaiseFormat(H, 'trailing data', H.At);
  Credentials := Copy(H.Data, First + 1, H.At - First);
  try
    Both := PyIO.BytesToRaw(Base64X.B64Decode(Credentials));
  except
    on EBase64Error do
      { DOWNPORT: raise -> error code }
      raise EWsInvalidHeaderValue.CreateHeader('Authorization',
        'expected base64-encoded credentials');
  end;
  P := Pos(':', Both);
  if P = 0 then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader('Authorization',
      'expected username:password credentials');
  Username := Copy(Both, 1, P - 1);
  Password := Copy(Both, P + 1, Length(Both));
end;

function BuildAuthorizationBasic(const Username, Password: string): string;
begin
  if Pos(':', Username) > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  Result := 'Basic ' + Base64X.B64Encode(PyIO.BytesOf(Username + ':' +
    Password));
end;

{ ---- addresses ---- }

function BuildHost(const Host: string; Port: Integer; Secure: Boolean;
  AlwaysIncludePort: Boolean): string;
var
  Usual: Integer;
begin
  Result := Host;
  { an IPv6 address needs brackets }
  if Pos(':', Host) > 0 then
    try
      if IpAddress.ParseIpAddressStr(Host).Version = 6 then
        Result := '[' + Host + ']';
    except
      on EIpError do
        ;
    end;
  Usual := 80;
  if Secure then
    Usual := 443;
  if AlwaysIncludePort or (Port <> Usual) then
    Result := Result + ':' + IntToStr(Port);
end;

function IdnaHost(const Host: string): string;
begin
  Encodings.RegisterEncodings;
  Result := PyIO.BytesToRaw(Codecs.CodecEncodeText(Host, 'idna'));
end;

function ParseUri(const Uri: string): TWsURI;
var
  Parsed: TParseResult;
begin
  Parsed := UrlParser.UrlParse(Uri);
  if (Parsed.Scheme <> 'ws') and (Parsed.Scheme <> 'wss') then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidURI.CreateUri(Uri, 'scheme isn''t ws or wss');
  Result.Host := UrlParser.NetlocHostname(Parsed.Netloc);
  if Result.Host = '' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidURI.CreateUri(Uri, 'hostname isn''t provided');
  if Parsed.Fragment <> '' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidURI.CreateUri(Uri,
      'fragment identifier is meaningless');
  Result.Secure := Parsed.Scheme = 'wss';
  Result.Port := UrlParser.NetlocPort(Parsed.Netloc);
  if Result.Port <= 0 then
  begin
    Result.Port := 80;
    if Result.Secure then
      Result.Port := 443;
  end;
  Result.Path := Parsed.Path;
  Result.Query := Parsed.Query;
  Result.HasUser := UrlParser.NetlocHasUsername(Parsed.Netloc);
  Result.Username := '';
  Result.Password := '';
  if Result.HasUser then
  begin
    if not UrlParser.NetlocHasPassword(Parsed.Netloc) then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidURI.CreateUri(Uri,
        'username provided without password');
    Result.Username := UrlParser.Unquote(
      UrlParser.NetlocUsername(Parsed.Netloc), 'utf-8', 'strict');
    Result.Password := UrlParser.Unquote(
      UrlParser.NetlocPassword(Parsed.Netloc), 'utf-8', 'strict');
  end;
  if not PyStr.IsAscii(Uri) then
  begin
    Result.Host := IdnaHost(Result.Host);
    Result.Path := UrlParser.Quote(Result.Path, UriDelims);
    Result.Query := UrlParser.Quote(Result.Query, UriDelims);
  end;
end;

function TWsURI.ResourceName: string;
begin
  Result := Path;
  if Result = '' then
    Result := '/';
  if Query <> '' then
    Result := Result + '?' + Query;
end;

function ParseProxy(const Proxy: string): TWsProxy;
var
  Parsed: TParseResult;
begin
  Parsed := UrlParser.UrlParse(Proxy);
  case Parsed.Scheme of
    'socks5h', 'socks5', 'socks4a', 'socks4', 'https', 'http': ;
  else
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProxy.CreateProxy(Proxy, 'scheme ' + Parsed.Scheme +
      ' isn''t supported');
  end;
  Result.Host := UrlParser.NetlocHostname(Parsed.Netloc);
  if Result.Host = '' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProxy.CreateProxy(Proxy, 'hostname isn''t provided');
  if (Parsed.Path <> '') and (Parsed.Path <> '/') then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProxy.CreateProxy(Proxy, 'path is meaningless');
  if Parsed.Query <> '' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProxy.CreateProxy(Proxy, 'query is meaningless');
  if Parsed.Fragment <> '' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProxy.CreateProxy(Proxy, 'fragment is meaningless');
  Result.Scheme := Parsed.Scheme;
  Result.Port := UrlParser.NetlocPort(Parsed.Netloc);
  if Result.Port <= 0 then
  begin
    Result.Port := 80;
    if Parsed.Scheme = 'https' then
      Result.Port := 443;
  end;
  Result.HasUser := UrlParser.NetlocHasUsername(Parsed.Netloc);
  Result.Username := '';
  Result.Password := '';
  if Result.HasUser then
  begin
    if not UrlParser.NetlocHasPassword(Parsed.Netloc) then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidProxy.CreateProxy(Proxy,
        'username provided without password');
    Result.Username := UrlParser.Unquote(
      UrlParser.NetlocUsername(Parsed.Netloc), 'utf-8', 'strict');
    Result.Password := UrlParser.Unquote(
      UrlParser.NetlocPassword(Parsed.Netloc), 'utf-8', 'strict');
  end;
  if not PyStr.IsAscii(Proxy) then
    Result.Host := IdnaHost(Result.Host);
end;

function PrepareConnectRequest(const Proxy: TWsProxy; const Uri: TWsURI;
  const AUserAgent: string): RawByteString;
var
  Headers: TWsHeaders;
begin
  Headers := Default(TWsHeaders);
  Headers.Add('Host', BuildHost(Uri.Host, Uri.Port, Uri.Secure));
  if AUserAgent <> '' then
    Headers.Add('User-Agent', AUserAgent);
  if Proxy.HasUser then
    Headers.Add('Proxy-Authorization',
      BuildAuthorizationBasic(Proxy.Username, Proxy.Password));
  Result := 'CONNECT ' + BuildHost(Uri.Host, Uri.Port, Uri.Secure, True) +
    ' HTTP/1.1'#13#10;
  Result := Result + Headers.Serialize;
end;

{ ---- keys ---- }

function SecretBytes(Count: Integer): RawByteString;
begin
  Result := PyIO.BytesToRaw(Secrets.TokenBytes(Count));
end;

function GenerateKey: string;
begin
  Result := Base64X.B64Encode(PyIO.BytesOf(RandomBytes(16)));
end;

function AcceptKey(const Key: string): string;
var
  H: THashState;
begin
  H := HashLib.Sha1(PyIO.BytesOf(Key + Guid));
  try
    Result := Base64X.B64Encode(H.Digest);
  finally
    H.Free;
  end;
end;

initialization
  RandomBytes := @SecretBytes;
end.
