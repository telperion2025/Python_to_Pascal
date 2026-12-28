unit XmlRpc;

{ XmlRpc - Pascal port of CPython 3.12 Lib/xmlrpc/client.py: marshalling and
  unmarshalling (dumps, loads), the wrappers DateTime and Binary, Fault,
  ProtocolError and ResponseError, Transport and SafeTransport over the
  HttpClient unit, ServerProxy and MultiCall. The server side,
  Lib/xmlrpc/server.py, is the unit XmlRpcServer.

    Proxy := TXmlRpcServerProxy.Create('http://localhost:8000');
    Sum := Proxy['add'].Call([XrMkInt(1), XrMkInt(2)]);
    Names := Proxy['system']['listMethods'].Call([]);

  Python values are TXmlRpcValue records: None, bool, int (any size, as
  decimal digits), float, str (UTF-8), bytes, list, tuple, dict, Decimal,
  datetime.datetime (without microseconds and time zone, which are never
  sent), the wrappers of this module, and objects.

  An object is sent as a struct of its attributes, as in CPython. Those are
  its published properties, or what its method GetAttributes returns when it
  has the interface IXmlRpcAttributes. One with IXmlRpcWrapper writes itself
  (WRAPPERS). The interfaces are of the CORBA style, without reference
  counts; an object stays the caller's.

  Marshaller.dispatch and Unmarshaller.dispatch, to which programs add
  types, are virtual methods: DumpInt and its kin, Dispatches and
  HandleEnd. The class to use goes into XmlRpcMarshallerClass or
  XmlRpcUnmarshallerClass, which also stand for FastMarshaller and
  FastUnmarshaller, as XmlRpcParserClass does for FastParser.

  Differences from CPython:
  - Attribute access is spelled as an index: Proxy['a']['b'] or Proxy['a.b']
    for proxy.a.b. ServerProxy("close") and ("transport") are the method
    Close and the property Transport.
  - The keys of a struct are in StructKeys. A malformed document can have
    others than strings; then KeyValues holds all the keys. XrStructKey
    gives the key in both cases.
  - A list or struct holds itself when it is assigned to one of its own
    elements, whose dynamic array it shares. Such a cycle is not freed
    until an element is cleared.
  - loads takes a str (XmlRpcLoads: the text is UTF-8 whatever it says of
    its encoding) or bytes (XmlRpcLoadsBytes).
  - What is printed with Verbose goes to OnVerbose when that is set.
  - The attributes of the tags are not passed to Unmarshaller.start, which
    ignores them. The unit Expat has the whole parser.
  - The example under __main__ is not ported.

  Exceptions: Python's own as in the unit PyErrors, EXpatError of the unit
  XmlEvents for a document that is not well-formed, and those below. The
  message of an EXmlRpcError is its repr(), as in CPython. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$interfaces corba}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, HttpClient, Ssl, XmlEvents;

type
  { how the values of Python are held }
  TXmlRpcValueKind = (xrNone, xrBool, xrInt, xrFloat, xrStr,
    xrBytes, xrList, xrStruct, xrDateTime, xrDateTimeObj,
    xrBinary, xrDecimal, xrTuple, xrObject);

  TXmlRpcValue = record
    Kind: TXmlRpcValueKind;
    BoolValue: Boolean;
    IntValue: string;          { normalized decimal }
    FloatValue: Double;
    StrValue: string;
    BytesValue: TByteArray;    { xrBytes, xrBinary }
    Items: array of TXmlRpcValue;    { xrList, xrTuple }
    StructKeys: TStringArray;
    StructValues: array of TXmlRpcValue;
    { the keys when one of them is no str, otherwise nil }
    KeyValues: array of TXmlRpcValue;
    DateTimeValue: string;     { xrDateTime: DateTime.value }
    DecimalValue: string;      { xrDecimal: str() of it }
    { xrDateTimeObj, a datetime.datetime }
    DTYear, DTMonth, DTDay, DTHour, DTMinute, DTSecond: Integer;
    Obj: TObject;              { xrObject }
    function AsInt: Int64;
    function AsStr: string;
    function AsBool: Boolean;
    function AsFloat: Double;
    function Count: Integer;
  end;

  TXmlRpcValueArray = array of TXmlRpcValue;

  { Base class for client errors }
  EXmlRpcError = class(EPyError)
  public
    constructor CreateError(const Msg: string = '');
    function PyName: string; override;
  end;

  TXmlRpcHeader = record
    Name, Value: string;
  end;
  TXmlRpcHeaders = array of TXmlRpcHeader;

  { Indicates an HTTP protocol error. }
  EXmlRpcProtocolError = class(EXmlRpcError)
  public
    Url: string;
    ErrCode: Integer;
    ErrMsg: string;
    Headers: TXmlRpcHeaders;
    constructor Create(const AUrl: string; AErrCode: Integer;
      const AErrMsg: string; const AHeaders: TXmlRpcHeaders);
    function PyName: string; override;
  end;

  { Indicates a broken response package. }
  EXmlRpcResponseError = class(EXmlRpcError)
  public
    function PyName: string; override;
  end;

  { Indicates an XML-RPC fault package. }
  EXmlRpcFault = class(EXmlRpcError)
  public
    FaultCode, FaultString: TXmlRpcValue;
    constructor Create(ACode: Int64; const AText: string); overload;
    constructor Create(const ACode, AText: TXmlRpcValue); overload;
    function PyName: string; override;
  end;

  { UnicodeEncodeError, binascii.Error, gzip.BadGzipFile, zlib.error and
    decimal.InvalidOperation }
  EXmlRpcEncodeError = class(EPyUnicodeError)
  public
    function PyName: string; override;
  end;
  EXmlRpcBinasciiError = class(EPyValueError)
  public
    function PyName: string; override;
  end;
  EXmlRpcBadGzipFile = class(EPyOSError)
  public
    function PyName: string; override;
  end;
  EXmlRpcZlibError = class(EPyError)
  public
    function PyName: string; override;
  end;
  { decimal.InvalidOperation }
  EXmlRpcInvalidOperation = class(EPyError)
  public
    function PyName: string; override;
  end;

const
  XmlRpcVersion = '3.12';

  XmlRpcMaxInt = 2147483647;
  XmlRpcMinInt = -2147483648;

  { error constants (from Dan Libby's specification at
    http://xmlrpc-epi.sourceforge.net/specs/rfc.fault_codes.php) }
  { Ranges of errors }
  XmlRpcParseError = -32700;
  XmlRpcServerError = -32600;
  XmlRpcApplicationError = -32500;
  XmlRpcSystemError = -32400;
  XmlRpcTransportError = -32300;
  { Specific errors }
  XmlRpcNotWellformedError = -32700;
  XmlRpcUnsupportedEncoding = -32701;
  XmlRpcInvalidEncodingChar = -32702;
  XmlRpcInvalidXmlRpc = -32600;
  XmlRpcMethodNotFound = -32601;
  XmlRpcInvalidMethodParams = -32602;
  XmlRpcInternalError = -32603;

  { the default of gzip_decode's max_decode }
  XmlRpcMaxDecode = 20971520;

function XrMkNone: TXmlRpcValue;
function XrMkBool(V: Boolean): TXmlRpcValue;
function XrMkInt(V: Int64): TXmlRpcValue;
function XrIntStr(const V: string): TXmlRpcValue;
function XrMkFloat(V: Double): TXmlRpcValue;
function XrMkStr(const V: string): TXmlRpcValue;
function XrMkBytes(const V: TByteArray): TXmlRpcValue;
function XrBytesStr(const V: RawByteString): TXmlRpcValue;
function XrMkList: TXmlRpcValue; overload;
function XrMkList(const Items: array of TXmlRpcValue): TXmlRpcValue;
  overload;
function XrMkTuple(const Items: array of TXmlRpcValue): TXmlRpcValue;
{ None for nil }
function XrMkObject(Obj: TObject): TXmlRpcValue;
function XrMkStruct: TXmlRpcValue; overload;
function XrMkStruct(const Keys: array of string;
  const Values: array of TXmlRpcValue): TXmlRpcValue; overload;
{ DateTime(value): a str, or seconds since the epoch in local time, 0 for
  now }
function XrDateTimeStr(const V: string): TXmlRpcValue;
function XrMkDateTime(Seconds: Double = 0): TXmlRpcValue; overload;
{ DateTime(value) of a str, a datetime, a time tuple or a number }
function XrMkDateTime(const V: TXmlRpcValue): TXmlRpcValue; overload;
function XrMkDateTimeObj(Y, Mo, D, H, Mi, S: Integer): TXmlRpcValue;
{ Binary(data) }
function XrMkBinary(const V: TByteArray): TXmlRpcValue;
function XrDecimalStr(const V: string): TXmlRpcValue;
procedure XrListAppend(var V: TXmlRpcValue; const Item: TXmlRpcValue);
procedure XrStructSet(var V: TXmlRpcValue; const Key: string;
  const Val: TXmlRpcValue); overload;
{ a key of any type; TypeError when it is unhashable }
procedure XrStructSet(var V: TXmlRpcValue; const Key, Val: TXmlRpcValue);
  overload;
{ TypeError for a value that cannot be a key }
procedure XrCheckHashable(const V: TXmlRpcValue);
{ the key at place I }
function XrStructKey(const V: TXmlRpcValue; I: Integer): TXmlRpcValue;
function XrStructGet(const V: TXmlRpcValue; const Key: string;
  out Val: TXmlRpcValue): Boolean; overload;
function XrStructGet(const V, Key: TXmlRpcValue; out Val: TXmlRpcValue):
  Boolean; overload;
{ value[key], with KeyError or TypeError }
function XrStructItem(const V: TXmlRpcValue; const Key: string):
  TXmlRpcValue;
{ the elements of a list, as parameters }
function XrItems(const V: TXmlRpcValue): TXmlRpcValueArray;
{ a = b }
function XrEqual(const A, B: TXmlRpcValue): Boolean;
{ a comparison of DateTime with DateTime, datetime or str: below 0, 0 or
  above 0; TypeError for another value, which names Op }
function XrDateTimeCompare(const A, B: TXmlRpcValue; const Op: string = '<'):
  Integer;
{ DateTime.timetuple as a datetime; ValueError when it has another form }
function XrDateTimeTuple(const V: TXmlRpcValue): TXmlRpcValue;
{ str(type(v)) }
function XrTypeName(const V: TXmlRpcValue): string;
{ type(v).__name__ }
function XrClassName(const V: TXmlRpcValue): string;
{ repr(v), without the address of a wrapper }
function XrRepr(const V: TXmlRpcValue): string;
{ str(v) }
function XrToStr(const V: TXmlRpcValue): string;
function XrHeader(const Name, Value: string): TXmlRpcHeader;

function XmlRpcEscape(const S: string): string;

{ Convert a list of parameters or a fault to an XML-RPC packet. A nonempty
  MethodName makes it a request, MethodResponse a response to one. With
  AllowNone, None becomes <nil/>; otherwise it is an error. }
function XmlRpcDumps(const Params: array of TXmlRpcValue;
  const MethodName: string = ''; MethodResponse: Boolean = False;
  const Encoding: string = ''; AllowNone: Boolean = False): string; overload;
function XmlRpcDumps(Fault: EXmlRpcFault; const MethodName: string = '';
  const Encoding: string = ''; AllowNone: Boolean = False): string; overload;

type
  { an object that says what its attributes are, as a struct }
  IXmlRpcAttributes = interface
    ['XmlRpcAttributes']
    function GetAttributes: TXmlRpcValue;
  end;

  { Generate an XML-RPC params chunk from values. A descendant can write a
    type in another way. }
  TXmlRpcMarshaller = class
  private
    FEncoding: string;
    FAllowNone: Boolean;
    FText: string;
    FUsed: Integer;
    FMemo: array of Pointer;    { the containers that are being written }
    FMemoCount: Integer;
    procedure Enter(Container: Pointer; const What: string);
  protected
    { adds to the text of the packet }
    procedure Write(const S: string);
    { one value with all that it contains }
    procedure Dump(const V: TXmlRpcValue);
    procedure DumpNil(const V: TXmlRpcValue); virtual;
    procedure DumpBool(const V: TXmlRpcValue); virtual;
    procedure DumpInt(const V: TXmlRpcValue); virtual;
    procedure DumpDouble(const V: TXmlRpcValue); virtual;
    procedure DumpStr(const V: TXmlRpcValue); virtual;
    procedure DumpBytes(const V: TXmlRpcValue); virtual;
    procedure DumpArray(const V: TXmlRpcValue); virtual;
    procedure DumpStruct(const V: TXmlRpcValue); virtual;
    procedure DumpDateTime(const V: TXmlRpcValue); virtual;
    procedure DumpDecimal(const V: TXmlRpcValue); virtual;
    procedure DumpInstance(const V: TXmlRpcValue); virtual;
  public
    constructor Create(const AEncoding: string = '';
      AAllowNone: Boolean = False); virtual;
    function Dumps(const Values: array of TXmlRpcValue): string; overload;
    function Dumps(Fault: EXmlRpcFault): string; overload;
    property Encoding: string read FEncoding;
    property AllowNone: Boolean read FAllowNone;
  end;
  TXmlRpcMarshallerClass = class of TXmlRpcMarshaller;

  { an object that writes itself, with what it gets as Put }
  TXmlRpcWrite = procedure(const S: string) of object;
  IXmlRpcWrapper = interface
    ['XmlRpcWrapper']
    procedure Encode(Put: TXmlRpcWrite);
  end;

  { unpacks the events of an XML-RPC packet }
  TXmlRpcUnmarshaller = class
  private
    FType: string;
    FStack: TXmlRpcValueArray;
    FCount: Integer;
    FMarks: array of Integer;
    FMarkCount: Integer;
    FData: string;
    FDataLength: Integer;
    FValue: Boolean;
    FMethodName: string;
    FHasMethodName: Boolean;
    FUseDateTime: Boolean;
    FUseBytes: Boolean;
    function PopMark: Integer;
    procedure EndArray;
    procedure EndStruct;
    procedure EndBase64(const Data: string);
    procedure EndDateTime(const Data: string);
  protected
    { puts a value on the stack }
    procedure Append(const V: TXmlRpcValue);
    { whether there is an end handler for this element }
    function Dispatches(const Tag: string): Boolean; virtual;
    { the end handler: Text is what the element contains }
    procedure HandleEnd(const Tag, Text: string); virtual;
    { whether a value element is open that had no element in it }
    property InValue: Boolean read FValue write FValue;
  public
    constructor Create(UseDateTime: Boolean = False;
      UseBuiltinTypes: Boolean = False); virtual;
    { event handlers }
    procedure Start(const Tag: string); virtual;
    procedure Data(const Text: string); virtual;
    procedure EndTag(const Tag: string); virtual;
    { the values; raises the fault of a fault packet }
    function Close: TXmlRpcValueArray;
    property MethodName: string read FMethodName;
    property HasMethodName: Boolean read FHasMethodName;
  end;
  TXmlRpcUnmarshallerClass = class of TXmlRpcUnmarshaller;

  { ExpatParser: feeds a target. IsText: what is fed is a str }
  TXmlRpcParser = class(TXmlEventParser)
  public
    constructor Create(Target: TXmlRpcUnmarshaller; IsText: Boolean = False);
      virtual;
  end;
  TXmlRpcParserClass = class of TXmlRpcParser;

var
  { the classes that dumps, loads and the transports use }
  XmlRpcMarshallerClass: TXmlRpcMarshallerClass = TXmlRpcMarshaller;
  XmlRpcUnmarshallerClass: TXmlRpcUnmarshallerClass = TXmlRpcUnmarshaller;
  XmlRpcParserClass: TXmlRpcParserClass = TXmlRpcParser;

{ Convert an XML-RPC packet to unmarshalled data plus a method name (None if
  not present). If the XML-RPC packet represents a fault condition, this
  raises EXmlRpcFault. }
function XmlRpcLoads(const Data: string; out MethodName: string;
  out HasMethodName: Boolean; UseDateTime: Boolean = False;
  UseBuiltinTypes: Boolean = False): TXmlRpcValueArray; overload;
function XmlRpcLoads(const Data: string; UseDateTime: Boolean = False;
  UseBuiltinTypes: Boolean = False): TXmlRpcValueArray; overload;
function XmlRpcLoadsBytes(const Data: RawByteString; out MethodName: string;
  out HasMethodName: Boolean; UseDateTime: Boolean = False;
  UseBuiltinTypes: Boolean = False): TXmlRpcValueArray;

{ Encode data using the gzip content encoding as described in RFC 1952 }
function XmlRpcGzipEncode(const Data: RawByteString): RawByteString;
{ ValueError if data is not correctly coded or if it decodes to more than
  MaxDecode bytes; -1 for no limit }
function XmlRpcGzipDecode(const Data: RawByteString;
  MaxDecode: Int64 = XmlRpcMaxDecode): RawByteString;

{ text.encode(encoding, "xmlcharrefreplace") }
function XmlRpcEncode(const Text, Encoding: string): RawByteString;

type
  { Handles an HTTP transaction to an XML-RPC server. }
  TXmlRpcTransport = class
  private
    FUserAgent: string;
    FAcceptGzip: Boolean;
    FEncodeThreshold: Integer;
    FUseDateTime, FUseBuiltinTypes: Boolean;
    FHost: string;
    FConnection: THTTPConnection;
    FHeaders, FExtraHeaders: TXmlRpcHeaders;
    FVerbose: Boolean;
    FOnVerbose: THTTPDebugEvent;
  protected
    { the connection to a host without authentication }
    function NewConnection(const Host: string): THTTPConnection; virtual;
    procedure Print(const Line: string);
  public
    constructor Create(UseDateTime: Boolean = False;
      UseBuiltinTypes: Boolean = False;
      const Headers: TXmlRpcHeaders = nil);
    destructor Destroy; override;
    { Send a complete request, and parse the response. Retry request if a
      cached connection has disconnected. }
    function Request(const Host, Handler: string; const Body: RawByteString;
      Verbose: Boolean = False): TXmlRpcValueArray; virtual;
    function SingleRequest(const Host, Handler: string;
      const Body: RawByteString; Verbose: Boolean = False):
      TXmlRpcValueArray; virtual;
    { get parser and unmarshaller; the caller frees both }
    procedure GetParser(out Parser: TXmlRpcParser;
      out Target: TXmlRpcUnmarshaller); virtual;
    { Get authorization info from host parameter }
    procedure GetHostInfo(const Host: string; out RealHost: string;
      out ExtraHeaders: TXmlRpcHeaders); virtual;
    { return an existing connection if possible. This allows HTTP/1.1
      keep-alive. }
    function MakeConnection(const Host: string): THTTPConnection; virtual;
    { Clear any cached connection object. Used in the event of socket
      errors. }
    procedure Close; virtual;
    function SendRequest(const Host, Handler: string;
      const Body: RawByteString; Debug: Boolean): THTTPConnection; virtual;
    procedure SendHeaders(Connection: THTTPConnection;
      const Headers: TXmlRpcHeaders); virtual;
    procedure SendContent(Connection: THTTPConnection;
      const Body: RawByteString); virtual;
    function ParseResponse(Response: THTTPResponse): TXmlRpcValueArray;
      virtual;
    { client identifier (may be overridden) }
    property UserAgent: string read FUserAgent write FUserAgent;
    { if true, we'll request gzip encoding }
    property AcceptGzipEncoding: Boolean read FAcceptGzip write FAcceptGzip;
    { if at least 0, encode request using gzip if it exceeds this threshold;
      note that many servers will get confused, so only use it if you know
      that they can decode such a request }
    property EncodeThreshold: Integer read FEncodeThreshold
      write FEncodeThreshold;
    property OnVerbose: THTTPDebugEvent read FOnVerbose write FOnVerbose;
  end;

  { Handles an HTTPS transaction to an XML-RPC server. The context stays the
    caller's; nil for the default. }
  TXmlRpcSafeTransport = class(TXmlRpcTransport)
  private
    FContext: TSSLContext;
  protected
    function NewConnection(const Host: string): THTTPConnection; override;
  public
    constructor Create(UseDateTime: Boolean = False;
      UseBuiltinTypes: Boolean = False; const Headers: TXmlRpcHeaders = nil;
      Context: TSSLContext = nil);
  end;

  TXmlRpcServerProxy = class;

  { some magic to bind an XML-RPC method to an RPC server; supports "nested"
    methods (e.g. examples.getStateName) }
  TXmlRpcMethod = record
  private
    FProxy: TXmlRpcServerProxy;
    FName: string;
    function GetMethod(const AName: string): TXmlRpcMethod;
  public
    function Call(const Args: array of TXmlRpcValue): TXmlRpcValue;
    property Name: string read FName;
    property Methods[const AName: string]: TXmlRpcMethod read GetMethod;
      default;
  end;

  { A virtual connection to an XML-RPC server. The standard ServerProxy
    uses TXmlRpcTransport for http and TXmlRpcSafeTransport for https; a
    transport that is passed in stays the caller's. }
  TXmlRpcServerProxy = class
  private
    FTransport: TXmlRpcTransport;
    FOwnsTransport: Boolean;
    FHost, FHandler, FEncoding: string;
    FVerbose, FAllowNone: Boolean;
    function GetMethod(const Name: string): TXmlRpcMethod;
  public
    constructor Create(const Uri: string; ATransport: TXmlRpcTransport = nil;
      const Encoding: string = ''; Verbose: Boolean = False;
      AllowNone: Boolean = False; UseDateTime: Boolean = False;
      UseBuiltinTypes: Boolean = False; const Headers: TXmlRpcHeaders = nil;
      Context: TSSLContext = nil);
    destructor Destroy; override;
    { call a method on the remote server }
    function Request(const Name: string;
      const Params: array of TXmlRpcValue): TXmlRpcValue; virtual;
    procedure Close;
    function Repr: string;
    property Methods[const Name: string]: TXmlRpcMethod read GetMethod;
      default;
    property Host: string read FHost;
    property Handler: string read FHandler;
    property Transport: TXmlRpcTransport read FTransport;
  end;

  { Iterates over the results of a multicall. Exceptions are raised in
    response to xmlrpc faults. }
  TXmlRpcMultiCallResult = record
  private
    FResults: TXmlRpcValue;
    function GetItem(I: Integer): TXmlRpcValue;
  public
    function Count: Integer;
    property Items[I: Integer]: TXmlRpcValue read GetItem; default;
  end;

  { boxcars calls: Multi.Add for each, then Execute sends them all as one
    system.multicall }
  TXmlRpcMultiCall = class
  private
    FProxy: TXmlRpcServerProxy;
    FCalls: TXmlRpcValueArray;
  public
    constructor Create(Proxy: TXmlRpcServerProxy);
    procedure Add(const Name: string; const Args: array of TXmlRpcValue);
    function Execute: TXmlRpcMultiCallResult;
  end;

implementation

uses
  Math, StrUtils, TypInfo, ZlibCore, Codecs, Binascii, StringX, Json, Csv,
  DateTimeX, DecimalX, GzipX, SocketX, UrlParser;

{ ---- small texts ---- }

{ bytes and byte strings with the same content }
function RawToBytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function BytesToRaw(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ the length of the white space character of str.strip() at S[I], or 0.
  Those from FS to US are none to int(). }
function SpaceLength(const S: string; I: Integer): Integer;
var
  Cp: Integer;
begin
  Result := 0;
  { blanks beyond ASCII have two or three bytes in UTF-8 }
  case S[I] of
    #9..#13, #28..#32: Result := 1;
    #$C2:
      if (I < Length(S)) and (S[I + 1] in [#$85, #$A0]) then
        Result := 2;
    #$E1..#$E3:
      if I + 2 <= Length(S) then
      begin
        Cp := (Ord(S[I]) and $F) shl 12 or (Ord(S[I + 1]) and $3F) shl 6 or
          (Ord(S[I + 2]) and $3F);
        case Cp of
          $1680, $2000..$200A, $2028, $2029, $202F, $205F, $3000:
            Result := 3;
        end;
      end;
  end;
end;

{ str.strip, or for int(), which takes four characters less for blanks }
function Strip(const S: string; ForInt: Boolean = False): string;

  function LengthAt(I: Integer): Integer;
  begin
    if ForInt and (S[I] in [#28..#31]) then
      Result := 0
    else
      Result := SpaceLength(S, I);
  end;

var
  I, J, K: Integer;
begin
  I := 1;
  while (I <= Length(S)) and (LengthAt(I) > 0) do
    Inc(I, LengthAt(I));
  J := Length(S);
  while J >= I do
  { from the end: go back to the first byte of the last character }
  begin
    K := J;
    while (K > I) and (Ord(S[K]) and $C0 = $80) do
      Dec(K);
    { stop unless this is a blank that ends right here }
    if (LengthAt(K) = 0) or (K + LengthAt(K) - 1 <> J) then
      Break;
    J := K - 1;
  end;
  Result := Copy(S, I, J - I + 1);
end;

{ ---- exceptions ---- }

{ Python shows an Error by its repr: the class name and its argument }
constructor EXmlRpcError.CreateError(const Msg: string);
var
  Name: string;
begin
  Name := PyName;
  { without the name of the module }
  Name := Copy(Name, RPos('.', Name) + 1, MaxInt);
  if Msg = '' then
    inherited Create(Name + '()')
  else
    inherited Create(Name + '(' + PythonReprStr(Msg) + ')');
end;

function EXmlRpcError.PyName: string;
begin
  Result := 'xmlrpc.client.Error';
end;

constructor EXmlRpcProtocolError.Create(const AUrl: string;
  AErrCode: Integer; const AErrMsg: string; const AHeaders: TXmlRpcHeaders);
begin
  inherited Create('<ProtocolError for ' + AUrl + ': ' + IntToStr(AErrCode) +
    ' ' + AErrMsg + '>');
  Url := AUrl;
  ErrCode := AErrCode;
  ErrMsg := AErrMsg;
  Headers := AHeaders;
end;

function EXmlRpcProtocolError.PyName: string;
begin
  Result := 'xmlrpc.client.ProtocolError';
end;

function EXmlRpcResponseError.PyName: string;
begin
  Result := 'xmlrpc.client.ResponseError';
end;

{ a fault from an integer and a text }
constructor EXmlRpcFault.Create(ACode: Int64; const AText: string);
var
  C, T: TXmlRpcValue;
begin
  C := XrMkInt(ACode);
  T := XrMkStr(AText);
  Create(C, T);
end;

constructor EXmlRpcFault.Create(const ACode, AText: TXmlRpcValue);
begin
  inherited Create('<Fault ' + XrToStr(ACode) + ': ' + XrRepr(AText) + '>');
  FaultCode := ACode;
  FaultString := AText;
end;

function EXmlRpcFault.PyName: string;
begin
  Result := 'xmlrpc.client.Fault';
end;

{ the names by which Python knows the errors of other modules }
function EXmlRpcEncodeError.PyName: string;
begin
  Result := 'UnicodeEncodeError';
end;

function EXmlRpcBinasciiError.PyName: string;
begin
  Result := 'binascii.Error';
end;

function EXmlRpcBadGzipFile.PyName: string;
begin
  Result := 'gzip.BadGzipFile';
end;

function EXmlRpcZlibError.PyName: string;
begin
  Result := 'zlib.error';
end;

function EXmlRpcInvalidOperation.PyName: string;
begin
  Result := 'decimal.InvalidOperation';
end;

{ ---- values ---- }

{ a value of the given kind with everything else empty }
function Blank(Kind: TXmlRpcValueKind): TXmlRpcValue;
begin
  Result := Default(TXmlRpcValue);
  Result.Kind := Kind;
end;

{ int(v): big integers are kept as text }
function TXmlRpcValue.AsInt: Int64;
begin
  case Kind of
    xrInt:
      if not TryStrToInt64(IntValue, Result) then
        raise EPyOverflowError.Create('int too big to convert');
    xrBool: Result := Ord(BoolValue);
  else
    raise EPyTypeError.Create('''' + XrClassName(Self) +
      ''' object cannot be interpreted as an integer');
  end;
end;

function TXmlRpcValue.AsStr: string;
begin
  if Kind <> xrStr then
    raise EPyTypeError.Create('expected str, not ' + XrClassName(Self));
  Result := StrValue;
end;

{ bool(v) }
function TXmlRpcValue.AsBool: Boolean;
begin
  case Kind of
    xrNone: Result := False;
    xrBool: Result := BoolValue;
    xrInt: Result := IntValue <> '0';
    xrFloat: Result := IsNan(FloatValue) or (FloatValue <> 0);
    xrStr: Result := StrValue <> '';
    xrBytes: Result := BytesValue <> nil;
    xrList, xrTuple: Result := Items <> nil;
    xrStruct: Result := StructKeys <> nil;
    xrDecimal: Result := Decimal(DecimalValue).IsTrue;
  else
    Result := True;
  end;
end;

{ float(v); one of the two texts is empty }
function TXmlRpcValue.AsFloat: Double;
begin
  case Kind of
    xrFloat: Result := FloatValue;
    xrBool: Result := Ord(BoolValue);
    xrInt, xrDecimal: Result := PyFloatFromStr(IntValue + DecimalValue);
  else
    raise EPyTypeError.Create('must be real number, not ' +
      XrClassName(Self));
  end;
end;

{ len(v) }
function TXmlRpcValue.Count: Integer;
var
  C: Char;
begin
  case Kind of
    xrList, xrTuple: Result := Length(Items);
    xrStruct: Result := Length(StructKeys);
    xrBytes: Result := Length(BytesValue);
    xrStr:
      { characters, not bytes }
      begin
        Result := 0;
        for C in StrValue do
          if Ord(C) and $C0 <> $80 then
            Inc(Result);
      end;
  else
    raise EPyTypeError.Create('object of type ''' + XrClassName(Self) +
      ''' has no len()');
  end;
end;

function XrMkNone: TXmlRpcValue;
begin
  Result := Blank(xrNone);
end;

function XrMkBool(V: Boolean): TXmlRpcValue;
begin
  Result := Blank(xrBool);
  Result.BoolValue := V;
end;

function XrMkInt(V: Int64): TXmlRpcValue;
begin
  Result := Blank(xrInt);
  Result.IntValue := IntToStr(V);
end;

{ int(text) }
{ the rules of int(): sign, digits of any script, single underscores
  between digits }
function XrIntStr(const V: string): TXmlRpcValue;
const
  MaxDigits = 4300;
var
  S, Digits: string;
  I, First: Integer;
  Negative, WasDigit: Boolean;

  procedure Fail;
  begin
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      PythonReprStr(V));
  end;

begin
  { blanks beyond ASCII are spaces after this, those from FS to US stay }
  S := Strip(StringX.PythonAsciiDecimal(V), True);
  First := 1;
  Negative := False;
  if (S <> '') and (S[1] in ['+', '-']) then
  begin
    Negative := S[1] = '-';
    First := 2;
  end;
  Digits := '';
  WasDigit := False;
  for I := First to Length(S) do
    if S[I] in ['0'..'9'] then
    begin
      Digits := Digits + S[I];
      WasDigit := True;
    end
    { an underscore must stand between two digits }
    else if (S[I] = '_') and WasDigit then
      WasDigit := False
    else
      Fail;
  if not WasDigit then
    Fail;
  { Python's limit against texts that take too long to convert }
  if Length(Digits) > MaxDigits then
    raise EPyValueError.CreateFmt('Exceeds the limit (%d digits) for ' +
      'integer string conversion: value has %d digits; use ' +
      'sys.set_int_max_str_digits() to increase the limit',
      [MaxDigits, Length(Digits)]);
  { no leading zeros, but keep one digit }
  I := 1;
  while (I < Length(Digits)) and (Digits[I] = '0') do
    Inc(I);
  Digits := Copy(Digits, I, MaxInt);
  { there is no minus zero }
  if Negative and (Digits <> '0') then
    Digits := '-' + Digits;
  Result := Blank(xrInt);
  Result.IntValue := Digits;
end;

function XrMkFloat(V: Double): TXmlRpcValue;
begin
  Result := Blank(xrFloat);
  Result.FloatValue := V;
end;

function XrMkStr(const V: string): TXmlRpcValue;
begin
  Result := Blank(xrStr);
  Result.StrValue := V;
end;

function XrMkBytes(const V: TByteArray): TXmlRpcValue;
begin
  Result := Blank(xrBytes);
  Result.BytesValue := Copy(V);
end;

function XrBytesStr(const V: RawByteString): TXmlRpcValue;
begin
  Result := Blank(xrBytes);
  Result.BytesValue := RawToBytes(V);
end;

function XrMkList: TXmlRpcValue;
begin
  Result := Blank(xrList);
end;

function XrMkList(const Items: array of TXmlRpcValue): TXmlRpcValue;
var
  I: Integer;
begin
  Result := Blank(xrList);
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function XrMkTuple(const Items: array of TXmlRpcValue): TXmlRpcValue;
begin
  Result := XrMkList(Items);
  Result.Kind := xrTuple;
end;

function XrMkObject(Obj: TObject): TXmlRpcValue;
begin
  if Obj = nil then
    Exit(XrMkNone);
  Result := Blank(xrObject);
  Result.Obj := Obj;
end;

function XrMkStruct: TXmlRpcValue;
begin
  Result := Blank(xrStruct);
end;

{ a struct from keys and values of the same number }
function XrMkStruct(const Keys: array of string;
  const Values: array of TXmlRpcValue): TXmlRpcValue;
var
  I: Integer;
begin
  Result := Blank(xrStruct);
  for I := 0 to High(Keys) do
    XrStructSet(Result, Keys[I], Values[I]);
end;

{ the text of a date is not checked, just as in Python }
function XrDateTimeStr(const V: string): TXmlRpcValue;
begin
  Result := Blank(xrDateTime);
  Result.DateTimeValue := V;
end;

function DateTimeText(const D: TXmlRpcValue): string;
begin
  Result := Format('%.4d%.2d%.2dT%.2d:%.2d:%.2d', [D.DTYear, D.DTMonth,
    D.DTDay, D.DTHour, D.DTMinute, D.DTSecond]);
end;

{ without the microseconds }
function FromDateTimeRec(const D: TDateTimeRec): TXmlRpcValue;
begin
  Result := XrMkDateTimeObj(D.Date.Year, D.Date.Month, D.Date.Day,
    D.Time.Hour, D.Time.Minute, D.Time.Second);
end;

type
  { struct tm }
  TTmRec = record
    Sec, Min, Hour, MDay, Mon, Year, WDay, YDay, IsDst: LongInt;
  end;
  PTmRec = ^TTmRec;

{ The C runtime's localtime, as CPython's time.localtime uses: libc on
  Unix, the MSVC runtime's 64-bit form on Windows (same struct tm). }
{$IFDEF WINDOWS}
function c_localtime(Timer: PInt64): PTmRec;
  cdecl; external 'msvcrt.dll' name '_localtime64';
{$ELSE}
function c_localtime(Timer: PInt64): PTmRec;
  cdecl; external 'c' name 'localtime';
{$ENDIF}

{ the local time; 0 stands for now, as in Python }
function XrMkDateTime(Seconds: Double): TXmlRpcValue;
var
  T: TDateTimeRec;
  Whole: Int64;
  Tm: PTmRec;
begin
  if Seconds = 0 then
  begin
    T := DateTimeNow;
    Result := FromDateTimeRec(T);
  end
  else
  begin
    { rounded down, for times before 1970 }
    Whole := Floor64(Seconds);
    Tm := c_localtime(@Whole);
    if Tm = nil then
      raise EPyOverflowError.Create('localtime argument out of range');
    { the C library counts years from 1900 and months from 0 }
    Result := XrMkDateTimeObj(Tm^.Year + 1900, Tm^.Mon + 1, Tm^.MDay,
      Tm^.Hour, Tm^.Min, Tm^.Sec);
  end;
  Result := XrDateTimeStr(DateTimeText(Result));
end;

{ "%0*d": the sign counts for the width }
function ZeroPadded(Value: Int64; Width: Integer): string;
begin
  Result := IntToStr(Abs(Value));
  if Value < 0 then
    Dec(Width);
  while Length(Result) < Width do
    Result := '0' + Result;
  if Value < 0 then
    Result := '-' + Result;
end;

{ _strftime(value) }
function XrMkDateTime(const V: TXmlRpcValue): TXmlRpcValue;
var
  Fields: array[0..5] of Int64;
  I: Integer;
begin
  case V.Kind of
    xrStr: Result := XrDateTimeStr(V.StrValue);
    xrDateTimeObj: Result := XrDateTimeStr(DateTimeText(V));
    xrTuple:
      { "%04d%02d%02dT%02d:%02d:%02d" % value[:6] }
      begin
        for I := 0 to High(Fields) do
        begin
          if I > High(V.Items) then
            raise EPyTypeError.Create('not enough arguments for format ' +
              'string');
          case V.Items[I].Kind of
            xrBool, xrInt: Fields[I] := V.Items[I].AsInt;
            xrFloat, xrDecimal: Fields[I] := System.Trunc(
              V.Items[I].AsFloat);
          else
            raise EPyTypeError.Create('%d format: a real number is ' +
              'required, not ' + XrClassName(V.Items[I]));
          end;
        end;
        Result := XrDateTimeStr(ZeroPadded(Fields[0], 4) +
          ZeroPadded(Fields[1], 2) + ZeroPadded(Fields[2], 2) + 'T' +
          ZeroPadded(Fields[3], 2) + ':' + ZeroPadded(Fields[4], 2) + ':' +
          ZeroPadded(Fields[5], 2));
      end;
    { time.localtime(None) is now }
    xrNone: Result := XrMkDateTime(0);
    xrBool, xrInt, xrFloat, xrDecimal: Result := XrMkDateTime(V.AsFloat);
  else
    raise EPyTypeError.Create('''' + XrClassName(V) + ''' object cannot ' +
      'be interpreted as an integer');
  end;
end;

{ a datetime.datetime rather than a DateTime of xmlrpc }
function XrMkDateTimeObj(Y, Mo, D, H, Mi, S: Integer): TXmlRpcValue;
begin
  Result := Blank(xrDateTimeObj);
  Result.DTYear := Y;
  Result.DTMonth := Mo;
  Result.DTDay := D;
  Result.DTHour := H;
  Result.DTMinute := Mi;
  Result.DTSecond := S;
end;

function XrMkBinary(const V: TByteArray): TXmlRpcValue;
begin
  Result := Blank(xrBinary);
  Result.BytesValue := Copy(V);
end;

{ the text as Decimal shows it }
function XrDecimalStr(const V: string): TXmlRpcValue;
begin
  Result := Blank(xrDecimal);
  try
    Result.DecimalValue := Decimal(V).ToString;
  except
    on EDecimalSignal do
      raise EXmlRpcInvalidOperation.Create(
        '[<class ''decimal.ConversionSyntax''>]');
  end;
end;

{ list.append }
procedure XrListAppend(var V: TXmlRpcValue; const Item: TXmlRpcValue);
begin
  SetLength(V.Items, Length(V.Items) + 1);
  V.Items[High(V.Items)] := Item;
end;

{ the place of a str among the keys, or -1 }
function KeyIndex(const V: TXmlRpcValue; const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(V.StructKeys) do
    if (V.StructKeys[I] = Key) and ((V.KeyValues = nil) or
      (V.KeyValues[I].Kind = xrStr)) then
      Exit(I);
  Result := -1;
end;

procedure XrCheckHashable(const V: TXmlRpcValue);
var
  I: Integer;
begin
  case V.Kind of
    { the wrappers define __eq__ and so lose their hash }
    xrList, xrStruct, xrDateTime, xrBinary:
      raise EPyTypeError.Create('unhashable type: ''' + XrClassName(V) +
        '''');
    xrTuple:
      for I := 0 to High(V.Items) do
        XrCheckHashable(V.Items[I]);
  end;
end;

{ the same for a key of any type: 1, 1.0 and True are one key }
function KeyIndex(const V, Key: TXmlRpcValue): Integer;
var
  I: Integer;
begin
  XrCheckHashable(Key);
  if Key.Kind = xrStr then
    Exit(KeyIndex(V, Key.StrValue));
  for I := 0 to High(V.KeyValues) do
    if XrEqual(V.KeyValues[I], Key) then
      Exit(I);
  Result := -1;
end;

{ makes room for one more item with this key }
procedure AddItem(var V: TXmlRpcValue; const Key: string;
  const Val: TXmlRpcValue);
var
  N: Integer;
begin
  N := Length(V.StructKeys);
  SetLength(V.StructKeys, N + 1);
  SetLength(V.StructValues, N + 1);
  V.StructKeys[N] := Key;
  V.StructValues[N] := Val;
end;

{ dict[key] = value: a known key keeps its place }
procedure XrStructSet(var V: TXmlRpcValue; const Key: string;
  const Val: TXmlRpcValue);
var
  I: Integer;
begin
  I := KeyIndex(V, Key);
  if I >= 0 then
    V.StructValues[I] := Val
  else
  begin
    AddItem(V, Key, Val);
    if V.KeyValues <> nil then
    begin
      SetLength(V.KeyValues, Length(V.StructKeys));
      V.KeyValues[High(V.KeyValues)] := XrMkStr(Key);
    end;
  end;
end;

procedure XrStructSet(var V: TXmlRpcValue; const Key, Val: TXmlRpcValue);
var
  I, N: Integer;
begin
  if Key.Kind = xrStr then
  begin
    XrStructSet(V, Key.StrValue, Val);
    Exit;
  end;
  I := KeyIndex(V, Key);
  if I >= 0 then
  begin
    V.StructValues[I] := Val;
    Exit;
  end;
  AddItem(V, '', Val);
  { with the first such key all keys are kept as values }
  N := Length(V.KeyValues);
  SetLength(V.KeyValues, Length(V.StructKeys));
  for I := N to High(V.KeyValues) - 1 do
    V.KeyValues[I] := XrMkStr(V.StructKeys[I]);
  V.KeyValues[High(V.KeyValues)] := Key;
end;

function XrStructKey(const V: TXmlRpcValue; I: Integer): TXmlRpcValue;
begin
  if V.KeyValues <> nil then
    Result := V.KeyValues[I]
  else
    Result := XrMkStr(V.StructKeys[I]);
end;

{ False when there is no such key }
function XrStructGet(const V: TXmlRpcValue; const Key: string;
  out Val: TXmlRpcValue): Boolean;
var
  I: Integer;
begin
  I := KeyIndex(V, Key);
  Result := I >= 0;
  if Result then
    Val := V.StructValues[I]
  else
    Val := XrMkNone;
end;

function XrStructGet(const V, Key: TXmlRpcValue; out Val: TXmlRpcValue):
  Boolean;
var
  I: Integer;
begin
  I := KeyIndex(V, Key);
  Result := I >= 0;
  if Result then
    Val := V.StructValues[I]
  else
    Val := XrMkNone;
end;

{ v['key'] with the error that each kind of value gives }
function XrStructItem(const V: TXmlRpcValue; const Key: string):
  TXmlRpcValue;
begin
  case V.Kind of
    xrStruct:
      if not XrStructGet(V, Key, Result) then
        raise EPyKeyError.Create(PythonReprStr(Key));
    xrList, xrTuple: raise EPyTypeError.Create(XrClassName(V) + ' indices ' +
      'must be integers or slices, not str');
    xrStr: raise EPyTypeError.Create('string indices must be integers, ' +
      'not ''str''');
    xrBytes: raise EPyTypeError.Create('byte indices must be integers or ' +
      'slices, not str');
  else
    raise EPyTypeError.Create('''' + XrClassName(V) +
      ''' object is not subscriptable');
  end;
end;

function XrItems(const V: TXmlRpcValue): TXmlRpcValueArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := V.Items[I];
end;

{ type(v).__name__ }
function XrClassName(const V: TXmlRpcValue): string;
const
  Names: array[TXmlRpcValueKind] of string = ('NoneType', 'bool', 'int',
    'float', 'str', 'bytes', 'list', 'dict', 'DateTime',
    'datetime.datetime', 'Binary', 'decimal.Decimal', 'tuple', 'object');
begin
  if V.Kind = xrObject then
    Result := V.Obj.ClassName
  else
    Result := Names[V.Kind];
end;

{ str(type(v)), as the message of the marshaller shows it }
function XrTypeName(const V: TXmlRpcValue): string;
begin
  Result := XrClassName(V);
  { these two are classes of xmlrpc.client itself }
  if V.Kind in [xrDateTime, xrBinary] then
    Result := 'xmlrpc.client.' + Result;
  Result := '<class ''' + Result + '''>';
end;

{ whether A and B are the same dynamic array, which is not empty }
function SameArray(A, B: Pointer): Boolean;
begin
  Result := (A <> nil) and (A = B);
end;

type
  { the containers around a value }
  PContainer = ^TContainer;
  TContainer = record
    Address: Pointer;
    Outer: PContainer;
  end;

{ whether the container is one of those }
function IsInside(Address: Pointer; Outer: PContainer): Boolean;
begin
  while Outer <> nil do
  begin
    if SameArray(Address, Outer^.Address) then
      Exit(True);
    Outer := Outer^.Outer;
  end;
  Result := False;
end;

{ repr(v), with lists and structs inside each other; one inside itself is
  shown as dots }
function ReprInside(const V: TXmlRpcValue; Outer: PContainer): string;
var
  I: Integer;
  Here: TContainer;
begin
  Here.Outer := Outer;
  case V.Kind of
    xrNone: Result := 'None';
    xrBool: Result := BoolToStr(V.BoolValue, 'True', 'False');
    xrInt: Result := V.IntValue;
    xrFloat: Result := PythonFloatRepr(V.FloatValue);
    xrStr: Result := PythonReprStr(V.StrValue);
    xrBytes: Result := PythonReprBytes(BytesToRaw(V.BytesValue));
    xrDateTime:
      Result := '<DateTime ' + PythonReprStr(V.DateTimeValue) + '>';
    xrBinary: Result := '<xmlrpc.client.Binary object>';
    xrDecimal: Result := 'Decimal(''' + V.DecimalValue + ''')';
    xrObject: Result := '<' + XrClassName(V) + ' object>';
    xrDateTimeObj:
      begin
        Result := Format('datetime.datetime(%d, %d, %d, %d, %d', [V.DTYear,
          V.DTMonth, V.DTDay, V.DTHour, V.DTMinute]);
        { Python leaves out seconds that are 0 }
        if V.DTSecond <> 0 then
          Result := Result + ', ' + IntToStr(V.DTSecond);
        Result := Result + ')';
      end;
    xrList, xrTuple:
      begin
        Here.Address := Pointer(V.Items);
        Result := '';
        if IsInside(Here.Address, Outer) then
          Result := '...'
        else
          for I := 0 to High(V.Items) do
          begin
            if I > 0 then
              Result := Result + ', ';
            Result := Result + ReprInside(V.Items[I], @Here);
          end;
        if V.Kind = xrList then
          Result := '[' + Result + ']'
        else if (Length(V.Items) = 1) and (Result <> '...') then
          Result := '(' + Result + ',)'
        else
          Result := '(' + Result + ')';
      end;
  else
    Here.Address := Pointer(V.StructValues);
    if IsInside(Here.Address, Outer) then
      Exit('{...}');
    Result := '{';
    for I := 0 to High(V.StructKeys) do
    begin
      if I > 0 then
        Result := Result + ', ';
      if V.KeyValues <> nil then
        Result := Result + ReprInside(V.KeyValues[I], @Here)
      else
        Result := Result + StringX.PythonReprStr(V.StructKeys[I]);
      Result := Result + ': ' + ReprInside(V.StructValues[I], @Here);
    end;
    Result := Result + '}';
  end;
end;

function XrRepr(const V: TXmlRpcValue): string;
begin
  Result := ReprInside(V, nil);
end;

{ str(v): most kinds look the same as with repr }
function XrToStr(const V: TXmlRpcValue): string;
var
  I: Integer;
begin
  case V.Kind of
    xrStr: Result := V.StrValue;
    xrDateTime: Result := V.DateTimeValue;
    xrDecimal: Result := V.DecimalValue;
    { str(data, "latin-1"): each byte is one character }
    xrBinary:
      begin
        Result := '';
        for I := 0 to High(V.BytesValue) do
          if V.BytesValue[I] < $80 then
            Result := Result + Chr(V.BytesValue[I])
          else
            Result := Result + Chr($C0 or (V.BytesValue[I] shr 6)) +
              Chr($80 or (V.BytesValue[I] and $3F));
      end;
    xrDateTimeObj:
      Result := Format('%.4d-%.2d-%.2d %.2d:%.2d:%.2d', [V.DTYear,
        V.DTMonth, V.DTDay, V.DTHour, V.DTMinute, V.DTSecond]);
  else
    Result := XrRepr(V);
  end;
end;

function XrHeader(const Name, Value: string): TXmlRpcHeader;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

const
  NumberKinds = [xrBool, xrInt, xrFloat, xrDecimal];

{ numbers of all kinds compare by their exact value, as in Python }
function SameNumber(const A, B: TXmlRpcValue): Boolean;

  { a decimal can hold every integer and every float }
  function Exact(const V: TXmlRpcValue): TDecimal;
  begin
    case V.Kind of
      xrBool: Result := Decimal(Int64(Ord(V.BoolValue)));
      xrFloat: Result := DecimalFromFloat(V.FloatValue);
    else
      Result := Decimal(V.IntValue + V.DecimalValue);
    end;
  end;

var
  X, Y: TDecimal;
begin
  { integers have one form only }
  if (A.Kind = xrInt) and (B.Kind = xrInt) then
    Exit(A.IntValue = B.IntValue);
  X := Exact(A);
  Y := Exact(B);
  { NaN is equal to nothing }
  Result := (X.IsNaNCode = 0) and (Y.IsNaNCode = 0) and (X.Cmp(Y) = 0);
end;

function SameBytes(const A, B: TByteArray): Boolean;
begin
  Result := (Length(A) = Length(B)) and
    ((A = nil) or (CompareByte(A[0], B[0], Length(A)) = 0));
end;

{ a == b, also between different kinds }
function XrEqual(const A, B: TXmlRpcValue): Boolean;
var
  I: Integer;
  V: TXmlRpcValue;
begin
  if (A.Kind in NumberKinds) and (B.Kind in NumberKinds) then
    Exit(SameNumber(A, B));
  { the wrappers compare with what they wrap }
  if (A.Kind in [xrBytes, xrBinary]) and (B.Kind in [xrBytes, xrBinary]) then
    Exit(SameBytes(A.BytesValue, B.BytesValue));
  if (A.Kind = xrDateTime) and (B.Kind in [xrStr, xrDateTimeObj]) or
    (B.Kind = xrDateTime) and (A.Kind in [xrStr, xrDateTimeObj]) then
    Exit(XrDateTimeCompare(A, B) = 0);
  { all others are equal only within their kind }
  Result := A.Kind = B.Kind;
  if not Result then
    Exit;
  case A.Kind of
    xrStr: Result := A.StrValue = B.StrValue;
    xrDateTime: Result := A.DateTimeValue = B.DateTimeValue;
    xrDateTimeObj: Result := DateTimeText(A) = DateTimeText(B);
    xrObject: Result := A.Obj = B.Obj;
    xrList, xrTuple:
      begin
        { a value is the same as itself, even if it is inside itself }
        if SameArray(Pointer(A.Items), Pointer(B.Items)) then
          Exit(True);
        { lists need the same items in the same order }
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not XrEqual(A.Items[I], B.Items[I]) then
            Exit(False);
      end;
    xrStruct:
      begin
        if SameArray(Pointer(A.StructValues), Pointer(B.StructValues)) then
          Exit(True);
        { structs need the same keys, in any order }
        if Length(A.StructKeys) <> Length(B.StructKeys) then
          Exit(False);
        for I := 0 to High(A.StructKeys) do
          if not XrStructGet(B, XrStructKey(A, I), V) or
            not XrEqual(A.StructValues[I], V) then
            Exit(False);
      end;
  end;
end;

{ dates compare as texts, which for this format is the order of time }
function XrDateTimeCompare(const A, B: TXmlRpcValue; const Op: string):
  Integer;

  function TextOf(const V: TXmlRpcValue): string;
  begin
    case V.Kind of
      xrDateTime: Result := V.DateTimeValue;
      xrDateTimeObj: Result := DateTimeText(V);
      xrStr: Result := V.StrValue;
    else
      raise EPyTypeError.Create('''' + Op + ''' not supported between ' +
        'instances of ''' + XrClassName(A) + ''' and ''' + XrClassName(B) +
        '''');
    end;
  end;

var
  S, T: string;
begin
  S := TextOf(A);
  T := TextOf(B);
  Result := CompareStr(S, T);
end;

{ datetime.strptime(text, "%Y%m%dT%H:%M:%S") }
function ParseDateTime(const Text: string): TXmlRpcValue;
begin
  try
    Result := FromDateTimeRec(DateTimeParse(Text, '%Y%m%dT%H:%M:%S'));
  except
    on E: DateTimeX.EDateTimeError do
      raise EPyValueError.Create(E.Message);
  end;
end;

{ DateTime to datetime }
function XrDateTimeTuple(const V: TXmlRpcValue): TXmlRpcValue;
begin
  Result := ParseDateTime(V.DateTimeValue);
end;

{ escape(): only the three characters that matter in text }
function XmlRpcEscape(const S: string): string;
var
  I, N: Integer;
  R: PChar;

  { copies a text to the place of R }
  procedure Put(const Text: string);
  begin
    Move(Text[1], R^, Length(Text));
    Inc(R, Length(Text));
  end;

begin
  { how much longer does it get? Most texts have nothing to escape }
  N := 0;
  for I := 1 to Length(S) do
    case S[I] of
      '&': Inc(N, 4);
      '<', '>': Inc(N, 3);
    end;
  if N = 0 then
    Exit(S);
  Result := '';
  SetLength(Result, Length(S) + N);
  R := PChar(Result);
  for I := 1 to Length(S) do
    case S[I] of
      '&': Put('&amp;');
      '<': Put('&lt;');
      '>': Put('&gt;');
    else
      R^ := S[I];
      Inc(R);
    end;
end;

{ ---- Marshaller ---- }

constructor TXmlRpcMarshaller.Create(const AEncoding: string;
  AAllowNone: Boolean);
begin
  inherited Create;
  FEncoding := AEncoding;
  FAllowNone := AAllowNone;
end;

{ the buffer grows by doubling, so that long packets stay fast }
procedure TXmlRpcMarshaller.Write(const S: string);
begin
  if S = '' then
    Exit;
  if FUsed + Length(S) > Length(FText) then
    SetLength(FText, (FUsed + Length(S)) * 2 + 256);
  Move(S[1], FText[FUsed + 1], Length(S));
  Inc(FUsed, Length(S));
end;

{ remembers a container until its end is written; an empty one has no
  address and cannot be inside itself }
procedure TXmlRpcMarshaller.Enter(Container: Pointer; const What: string);
var
  I: Integer;
begin
  if Container <> nil then
    for I := 0 to FMemoCount - 1 do
      if FMemo[I] = Container then
        raise EPyTypeError.Create('cannot marshal recursive ' + What);
  if FMemoCount = Length(FMemo) then
    SetLength(FMemo, FMemoCount * 2 + 8);
  FMemo[FMemoCount] := Container;
  Inc(FMemoCount);
end;

{ parameter block }
function TXmlRpcMarshaller.Dumps(const Values: array of TXmlRpcValue):
  string;
var
  I: Integer;
begin
  FUsed := 0;
  FMemoCount := 0;
  Write('<params>'#10);
  for I := 0 to High(Values) do
  begin
    Write('<param>'#10);
    Dump(Values[I]);
    Write('</param>'#10);
  end;
  Write('</params>'#10);
  Result := Copy(FText, 1, FUsed);
end;

{ fault instance: a struct with these two members }
function TXmlRpcMarshaller.Dumps(Fault: EXmlRpcFault): string;
var
  V: TXmlRpcValue;
begin
  FUsed := 0;
  FMemoCount := 0;
  V := XrMkStruct;
  XrStructSet(V, 'faultCode', Fault.FaultCode);
  XrStructSet(V, 'faultString', Fault.FaultString);
  Write('<fault>'#10);
  Dump(V);
  Write('</fault>'#10);
  Result := Copy(FText, 1, FUsed);
end;

{ base64.encodebytes }
function EncodeBase64(const Data: TByteArray): string;
{ 57 bytes give the usual line of 76 characters }
const
  BinSize = 57;
var
  I: Integer;
begin
  Result := '';
  I := 0;
  while I < Length(Data) do
  begin
    Result := Result + BytesToRaw(B2aBase64(Copy(Data, I, BinSize)));
    Inc(I, BinSize);
  end;
end;

procedure TXmlRpcMarshaller.Dump(const V: TXmlRpcValue);
begin
  case V.Kind of
    xrNone: DumpNil(V);
    xrBool: DumpBool(V);
    xrInt: DumpInt(V);
    xrFloat: DumpDouble(V);
    xrStr: DumpStr(V);
    xrBytes, xrBinary: DumpBytes(V);
    xrList, xrTuple: DumpArray(V);
    xrStruct: DumpStruct(V);
    xrDateTime, xrDateTimeObj: DumpDateTime(V);
    xrDecimal: DumpDecimal(V);
    xrObject: DumpInstance(V);
  end;
end;

{ None is an extension that both sides must know }
procedure TXmlRpcMarshaller.DumpNil(const V: TXmlRpcValue);
begin
  if not FAllowNone then
    raise EPyTypeError.Create('cannot marshal None unless allow_none is ' +
      'enabled');
  Write('<value><nil/></value>');
end;

procedure TXmlRpcMarshaller.DumpBool(const V: TXmlRpcValue);
begin
  if V.BoolValue then
    Write('<value><boolean>1</boolean></value>'#10)
  else
    Write('<value><boolean>0</boolean></value>'#10);
end;

{ the format has only integers of 32 bits }
procedure TXmlRpcMarshaller.DumpInt(const V: TXmlRpcValue);
begin
  { a long text can't be in range, and AsInt might refuse it }
  if (Length(V.IntValue) > 11) or (V.AsInt > XmlRpcMaxInt) or
    (V.AsInt < XmlRpcMinInt) then
    raise EPyOverflowError.Create('int exceeds XML-RPC limits');
  Write('<value><int>' + V.IntValue + '</int></value>'#10);
end;

procedure TXmlRpcMarshaller.DumpDouble(const V: TXmlRpcValue);
begin
  Write('<value><double>' + Json.PythonFloatRepr(V.FloatValue) +
    '</double></value>'#10);
end;

{ written in pieces, to save a copy of long texts }
procedure TXmlRpcMarshaller.DumpStr(const V: TXmlRpcValue);
begin
  Write('<value><string>');
  Write(XmlRpcEscape(V.StrValue));
  Write('</string></value>'#10);
end;

procedure TXmlRpcMarshaller.DumpBytes(const V: TXmlRpcValue);
begin
  Write('<value><base64>'#10);
  Write(EncodeBase64(V.BytesValue));
  Write('</base64></value>'#10);
end;

procedure TXmlRpcMarshaller.DumpArray(const V: TXmlRpcValue);
var
  I: Integer;
begin
  Enter(Pointer(V.Items), 'sequences');
  Write('<value><array><data>'#10);
  for I := 0 to High(V.Items) do
    Dump(V.Items[I]);
  Write('</data></array></value>'#10);
  Dec(FMemoCount);
end;

procedure TXmlRpcMarshaller.DumpStruct(const V: TXmlRpcValue);
var
  I: Integer;
begin
  Enter(Pointer(V.StructValues), 'dictionaries');
  Write('<value><struct>'#10);
  for I := 0 to High(V.StructKeys) do
  begin
    if (V.KeyValues <> nil) and (V.KeyValues[I].Kind <> xrStr) then
      raise EPyTypeError.Create('dictionary key must be string');
    Write('<member>'#10'<name>' + XmlRpcEscape(V.StructKeys[I]) +
      '</name>'#10);
    Dump(V.StructValues[I]);
    Write('</member>'#10);
  end;
  Write('</struct></value>'#10);
  Dec(FMemoCount);
end;

procedure TXmlRpcMarshaller.DumpDateTime(const V: TXmlRpcValue);
begin
  Write('<value><dateTime.iso8601>');
  if V.Kind = xrDateTime then
    Write(V.DateTimeValue)
  else
    Write(DateTimeText(V));
  Write('</dateTime.iso8601></value>'#10);
end;

{ a descendant can write bigdecimal, which loads understands }
procedure TXmlRpcMarshaller.DumpDecimal(const V: TXmlRpcValue);
begin
  raise EPyTypeError.Create('cannot marshal ' + XrTypeName(V) +
    ' objects');
end;

{ a TDateTime, rounded down to seconds }
function FromTDateTime(Value: TDateTime): TXmlRpcValue;
var
  Y, Mo, D, H, Mi, S, Ms: Word;
begin
  SysUtils.DecodeDate(Value, Y, Mo, D);
  SysUtils.DecodeTime(Value, H, Mi, S, Ms);
  Result := XrMkDateTimeObj(Y, Mo, D, H, Mi, S);
end;

{ the value of a published property }
function PropertyValue(Obj: TObject; Info: PPropInfo): TXmlRpcValue;
var
  F: Extended;
begin
  case Info^.PropType^.Kind of
    tkInteger: Result := XrMkInt(TypInfo.GetOrdProp(Obj, Info));
    tkInt64: Result := XrMkInt(TypInfo.GetInt64Prop(Obj, Info));
    tkQWord: Result := XrIntStr(UIntToStr(QWord(
      TypInfo.GetInt64Prop(Obj, Info))));
    tkBool: Result := XrMkBool(TypInfo.GetOrdProp(Obj, Info) <> 0);
    tkEnumeration: Result := XrMkStr(TypInfo.GetEnumProp(Obj, Info));
    tkSet: Result := XrMkStr(TypInfo.GetSetProp(Obj, Info, True));
    tkChar: Result := XrMkStr(Chr(TypInfo.GetOrdProp(Obj, Info)));
    tkWChar: Result := XrMkStr(UTF8Encode(UnicodeString(
      WideChar(TypInfo.GetOrdProp(Obj, Info)))));
    tkSString, tkLString, tkAString:
      Result := XrMkStr(TypInfo.GetStrProp(Obj, Info));
    tkWString, tkUString:
      Result := XrMkStr(UTF8Encode(TypInfo.GetUnicodeStrProp(Obj, Info)));
    tkFloat:
      begin
        F := TypInfo.GetFloatProp(Obj, Info);
        if Info^.PropType = TypeInfo(TDateTime) then
          Result := FromTDateTime(F)
        else
          Result := XrMkFloat(F);
      end;
    tkClass: Result := XrMkObject(TypInfo.GetObjectProp(Obj, Info));
  else
    raise EPyTypeError.Create('cannot marshal <class ''' +
      string(Info^.PropType^.Name) + '''> objects');
  end;
end;

{ the published properties in the order of their declaration }
function PublishedProperties(Obj: TObject): TXmlRpcValue;
var
  List: PPropList;
  I, Count: Integer;
begin
  Result := XrMkStruct;
  if Obj.ClassInfo = nil then
    Exit;
  Count := TypInfo.GetPropList(PTypeInfo(Obj.ClassInfo), List);
  if Count = 0 then
    Exit;
  try
    for I := 0 to Count - 1 do
      if List^[I]^.GetProc <> nil then
        XrStructSet(Result, string(List^[I]^.Name),
          PropertyValue(Obj, List^[I]));
  finally
    FreeMem(List);
  end;
end;

{ store instance attributes as a struct (really?) }
procedure TXmlRpcMarshaller.DumpInstance(const V: TXmlRpcValue);
var
  Wrapper: IXmlRpcWrapper;
  Attributes: IXmlRpcAttributes;
begin
  { check for special wrappers }
  if V.Obj.GetInterface('XmlRpcWrapper', Wrapper) then
  begin
    Wrapper.Encode(@Write);
    Exit;
  end;
  { the attributes are made anew each time, so it is the object that tells
    whether it is inside itself }
  Enter(Pointer(V.Obj), 'dictionaries');
  if V.Obj.GetInterface('XmlRpcAttributes', Attributes) then
    DumpStruct(Attributes.GetAttributes)
  else
    DumpStruct(PublishedProperties(V.Obj));
  Dec(FMemoCount);
end;

{ the packet around the parameters or the fault }
function Wrap(const Data, MethodName: string; MethodResponse: Boolean;
  const Encoding: string): string;
begin
  if (Encoding <> '') and (Encoding <> 'utf-8') then
    Result := '<?xml version=''1.0'' encoding=''' + Encoding + '''?>'#10
  else
    Result := '<?xml version=''1.0''?>'#10; { utf-8 is default }
  { standard XML-RPC wrappings }
  if MethodName <> '' then
    Result := Result + '<methodCall>'#10'<methodName>' + MethodName +
      '</methodName>'#10 + Data + '</methodCall>'#10
  else if MethodResponse then
    { a method response, or a fault structure }
    Result := Result + '<methodResponse>'#10 + Data +
      '</methodResponse>'#10
  else
    Result := Data;
end;

{ the parameters of a call, or the one result of a response }
function XmlRpcDumps(const Params: array of TXmlRpcValue;
  const MethodName: string; MethodResponse: Boolean; const Encoding: string;
  AllowNone: Boolean): string;
var
  M: TXmlRpcMarshaller;
begin
  { a response has exactly one value }
  if MethodResponse and (Length(Params) <> 1) then
    raise EPyAssertionError.Create('response tuple must be a singleton');
  M := XmlRpcMarshallerClass.Create(Encoding, AllowNone);
  try
    Result := Wrap(M.Dumps(Params), MethodName, MethodResponse, Encoding);
  finally
    M.Free;
  end;
end;

function XmlRpcDumps(Fault: EXmlRpcFault; const MethodName: string;
  const Encoding: string; AllowNone: Boolean): string;
var
  M: TXmlRpcMarshaller;
begin
  M := XmlRpcMarshallerClass.Create(Encoding, AllowNone);
  try
    Result := Wrap(M.Dumps(Fault), MethodName, True, Encoding);
  finally
    M.Free;
  end;
end;

{ ---- Unmarshaller ---- }

{ builtin types include datetime }
constructor TXmlRpcUnmarshaller.Create(UseDateTime: Boolean;
  UseBuiltinTypes: Boolean);
begin
  inherited Create;
  FUseDateTime := UseBuiltinTypes or UseDateTime;
  FUseBytes := UseBuiltinTypes;
end;

{ values wait here until their list or struct ends }
procedure TXmlRpcUnmarshaller.Append(const V: TXmlRpcValue);
begin
  if FCount = Length(FStack) then
    SetLength(FStack, FCount * 2 + 8);
  FStack[FCount] := V;
  Inc(FCount);
end;

{ return response tuple and target method }
function TXmlRpcUnmarshaller.Close: TXmlRpcValueArray;
var
  Code, Text: TXmlRpcValue;
  HasCode, HasText: Boolean;
  I: Integer;
begin
  Result := nil;
  { no method, parameters or fault, or a list that never ended }
  if (FType = '') or (FMarkCount > 0) then
    raise EXmlRpcResponseError.CreateError;
  { a fault is raised rather than returned }
  if FType = 'fault' then
  begin
    { Fault( **self._stack[0]) }
    if FCount = 0 then
      raise EPyIndexError.Create('list index out of range');
    if FStack[0].Kind <> xrStruct then
      raise EPyTypeError.Create('xmlrpc.client.Fault() argument after ** ' +
        'must be a mapping, not ' + XrClassName(FStack[0]));
    for I := 0 to High(FStack[0].KeyValues) do
      if FStack[0].KeyValues[I].Kind <> xrStr then
        raise EPyTypeError.Create('keywords must be strings');
    HasCode := XrStructGet(FStack[0], 'faultCode', Code);
    HasText := XrStructGet(FStack[0], 'faultString', Text);
    { Python calls Fault with the members as arguments; so do its errors }
    if not HasCode and not HasText then
      raise EPyTypeError.Create('Fault.__init__() missing 2 required ' +
        'positional arguments: ''faultCode'' and ''faultString''');
    if not HasCode then
      raise EPyTypeError.Create('Fault.__init__() missing 1 required ' +
        'positional argument: ''faultCode''');
    if not HasText then
      raise EPyTypeError.Create('Fault.__init__() missing 1 required ' +
        'positional argument: ''faultString''');
    raise EXmlRpcFault.Create(Code, Text);
  end;
  { what is left on the stack are the parameters }
  SetLength(Result, FCount);
  for I := 0 to FCount - 1 do
    Result[I] := FStack[I];
end;

function TXmlRpcUnmarshaller.Dispatches(const Tag: string): Boolean;
begin
  case Tag of
    'nil', 'boolean', 'i1', 'i2', 'i4', 'i8', 'int', 'biginteger', 'double',
    'float', 'bigdecimal', 'string', 'name', 'array', 'struct', 'base64',
    'dateTime.iso8601', 'value', 'params', 'fault', 'methodName':
      Result := True;
  else
    Result := False;
  end;
end;

{ prepare to handle this element }
procedure TXmlRpcUnmarshaller.Start(const Tag: string);
var
  Name: string;
begin
  { Apache's extensions have a prefix, as in ex:nil }
  Name := Copy(Tag, RPos(':', Tag) + 1, MaxInt);
  { the items of this list begin at this place of the stack }
  if (Name = 'array') or (Name = 'struct') then
  begin
    if FMarkCount = Length(FMarks) then
      SetLength(FMarks, FMarkCount * 2 + 8);
    FMarks[FMarkCount] := FCount;
    Inc(FMarkCount);
  end;
  { only the text since the last start tag counts }
  FDataLength := 0;
  { a value must contain a type that is known }
  if FValue and not Dispatches(Name) then
    raise EXmlRpcResponseError.CreateError('unknown tag ' +
      PythonReprStr(Name));
  FValue := Name = 'value';
end;

{ the text of an element can come in several pieces }
procedure TXmlRpcUnmarshaller.Data(const Text: string);
begin
  if Text = '' then
    Exit;
  if FDataLength + Length(Text) > Length(FData) then
    SetLength(FData, (FDataLength + Length(Text)) * 2);
  Move(Text[1], FData[FDataLength + 1], Length(Text));
  Inc(FDataLength, Length(Text));
end;

{ the place where the innermost list or struct began }
function TXmlRpcUnmarshaller.PopMark: Integer;
begin
  if FMarkCount = 0 then
    raise EPyIndexError.Create('pop from empty list');
  Dec(FMarkCount);
  Result := FMarks[FMarkCount];
end;

{ map arrays to Python lists }
procedure TXmlRpcUnmarshaller.EndArray;
var
  Mark, I: Integer;
  V: TXmlRpcValue;
begin
  { everything since the mark belongs to the list }
  Mark := PopMark;
  V := XrMkList;
  SetLength(V.Items, FCount - Mark);
  for I := Mark to FCount - 1 do
  begin
    V.Items[I - Mark] := FStack[I];
    FStack[I] := Default(TXmlRpcValue);
  end;
  FCount := Mark;
  Append(V);
end;

{ map structs to Python dictionaries }
procedure TXmlRpcUnmarshaller.EndStruct;
var
  Mark, I: Integer;
  V: TXmlRpcValue;
begin
  Mark := PopMark;
  V := XrMkStruct;
  { names and values take turns }
  I := Mark;
  while I < FCount do
  begin
    if I + 1 >= FCount then
      raise EPyIndexError.Create('list index out of range');
    { any value can stand where the name should be }
    XrStructSet(V, FStack[I], FStack[I + 1]);
    Inc(I, 2);
  end;
  for I := Mark to FCount - 1 do
    FStack[I] := Default(TXmlRpcValue);
  FCount := Mark;
  Append(V);
end;

{ the text may only have ASCII, then base64 decides }
procedure TXmlRpcUnmarshaller.EndBase64(const Data: string);
var
  Bytes: TByteArray;
begin
  try
    Bytes := CodecEncodeText(Data, 'ascii');
  except
    on E: ECodecsUnicodeEncodeError do
      raise EXmlRpcEncodeError.Create(E.Message);
  end;
  try
    Bytes := A2bBase64(Bytes);
  except
    on E: EBinasciiError do
      raise EXmlRpcBinasciiError.Create(E.Message);
  end;
  { bytes, or the class Binary that Python 2 needed }
  if FUseBytes then
    Append(XrMkBytes(Bytes))
  else
    Append(XrMkBinary(Bytes));
end;

procedure TXmlRpcUnmarshaller.EndDateTime(const Data: string);
begin
  if FUseDateTime then
    Append(ParseDateTime(Data))
  else
    Append(XrDateTimeStr(Strip(Data)));
end;

{ call the appropriate end tag handler }
procedure TXmlRpcUnmarshaller.EndTag(const Tag: string);
var
  Name: string;
begin
  { names are tried as they are first, then without the prefix }
  Name := Tag;
  if not Dispatches(Name) then
    Name := Copy(Tag, RPos(':', Tag) + 1, MaxInt);
  if not Dispatches(Name) then
    Exit; { unknown tag ? }
  HandleEnd(Name, Copy(FData, 1, FDataLength));
end;

procedure TXmlRpcUnmarshaller.HandleEnd(const Tag, Text: string);
var
  F: Double;
begin
  case Tag of
    'nil': Append(XrMkNone);
    { only these two digits }
    'boolean':
      if (Text = '0') or (Text = '1') then
        Append(XrMkBool(Text = '1'))
      else
        raise EPyTypeError.Create('bad boolean value');
    'i1', 'i2', 'i4', 'i8', 'int', 'biginteger': Append(XrIntStr(Text));
    'double', 'float':
      begin
        try
          F := PyFloatFromStr(Text);
        except
          on E: ECsvValueError do
            raise EPyValueError.Create(E.Message);
        end;
        Append(XrMkFloat(F));
      end;
    'bigdecimal': Append(XrDecimalStr(Text));
    'string', 'name': Append(XrMkStr(Text));
    'array': EndArray;
    'struct': EndStruct;
    'base64': EndBase64(Text);
    'dateTime.iso8601':
      begin
        { these leave FValue alone and return at once }
        EndDateTime(Text);
        Exit;
      end;
    'value':
      begin
        { if we stumble upon a value element with no internal elements,
          treat it as a string element }
        if not FValue then
          Exit;
        Append(XrMkStr(Text));
      end;
    'params', 'fault':
      begin
        FType := Tag;
        Exit;
      end;
    'methodName':
      begin
        FMethodName := Text;
        FHasMethodName := True;
        FType := Tag; { no params }
        Exit;
      end;
  end;
  FValue := False;
end;

{ connects the events of the parser with the unmarshaller }
constructor TXmlRpcParser.Create(Target: TXmlRpcUnmarshaller;
  IsText: Boolean);
begin
  inherited Create(IsText);
  OnStart := @Target.Start;
  OnEnd := @Target.EndTag;
  OnData := @Target.Data;
end;

{ the whole packet at once }
function DoLoads(const Data: RawByteString; IsText: Boolean;
  out MethodName: string; out HasMethodName: Boolean; UseDateTime,
  UseBuiltinTypes: Boolean): TXmlRpcValueArray;
var
  Target: TXmlRpcUnmarshaller;
  Parser: TXmlRpcParser;
begin
  Target := XmlRpcUnmarshallerClass.Create(UseDateTime, UseBuiltinTypes);
  Parser := XmlRpcParserClass.Create(Target, IsText);
  try
    Parser.Feed(Data);
    Parser.Close;
    Result := Target.Close;
    MethodName := Target.MethodName;
    HasMethodName := Target.HasMethodName;
  finally
    Parser.Free;
    Target.Free;
  end;
end;

{ str or bytes: a str has no encoding of its own any more }
function XmlRpcLoads(const Data: string; out MethodName: string;
  out HasMethodName: Boolean; UseDateTime: Boolean;
  UseBuiltinTypes: Boolean): TXmlRpcValueArray;
begin
  Result := DoLoads(Data, True, MethodName, HasMethodName, UseDateTime,
    UseBuiltinTypes);
end;

function XmlRpcLoads(const Data: string; UseDateTime: Boolean;
  UseBuiltinTypes: Boolean): TXmlRpcValueArray;
var
  Name: string;
  HasName: Boolean;
begin
  Result := DoLoads(Data, True, Name, HasName, UseDateTime,
    UseBuiltinTypes);
end;

function XmlRpcLoadsBytes(const Data: RawByteString; out MethodName: string;
  out HasMethodName: Boolean; UseDateTime: Boolean;
  UseBuiltinTypes: Boolean): TXmlRpcValueArray;
begin
  Result := DoLoads(Data, False, MethodName, HasMethodName, UseDateTime,
    UseBuiltinTypes);
end;

{ ---- gzip ---- }

{ level 1: fast, for these are short messages }
function XmlRpcGzipEncode(const Data: RawByteString): RawByteString;
begin
  Result := BytesToRaw(GzipCompressBytes(RawToBytes(Data), 1));
end;

{ GzipFile(fileobj=BytesIO(data)).read(Limit), Limit -1 for everything: the
  _GzipReader of Lib/gzip.py }
function GunzipSome(const Data: RawByteString; Limit: Int64): RawByteString;
const
  FHCRC = 2;
  FEXTRA = 4;
  FNAME = 8;
  FCOMMENT = 16;
var
  Position, Used, Start: Integer;
  Output: RawByteString;

  procedure Truncated;
  begin
    raise EPyEOFError.Create('Compressed file ended before the ' +
      'end-of-stream marker was reached');
  end;

  { _read_exact, as the position of the bytes }
  function Exactly(Count: Integer): Integer;
  begin
    if Position + Count - 1 > Length(Data) then
      Truncated;
    Result := Position;
    Inc(Position, Count);
  end;

  { a number of four bytes with the low byte first }
  function LongAt(P: Integer): LongWord;
  begin
    Result := Ord(Data[P]) or (LongWord(Ord(Data[P + 1])) shl 8) or
      (LongWord(Ord(Data[P + 2])) shl 16) or
      (LongWord(Ord(Data[P + 3])) shl 24);
  end;

  { a text in the header ends with a zero byte }
  procedure SkipText;
  begin
    while Position <= Length(Data) do
    begin
      Inc(Position);
      if Data[Position - 1] = #0 then
        Break;
    end;
  end;

  { False at the end of the file }
  function ReadHeader: Boolean;
  var
    P, Flags: Integer;
  begin
    Result := Position <= Length(Data);
    if not Result then
      Exit;
    if Copy(Data, Position, 2) <> #$1F#$8B then
      raise EXmlRpcBadGzipFile.Create('Not a gzipped file (' +
        PythonReprBytes(Copy(Data, Position, 2)) + ')');
    { method, flags, time, extra flags and system }
    Inc(Position, 2);
    P := Exactly(8);
    if Data[P] <> #8 then
      raise EXmlRpcBadGzipFile.Create('Unknown compression method');
    Flags := Ord(Data[P + 1]);
    { the optional parts come in this order }
    if Flags and FEXTRA <> 0 then
    begin
      P := Exactly(2);
      Exactly(Ord(Data[P]) or (Ord(Data[P + 1]) shl 8));
    end;
    if Flags and FNAME <> 0 then
      SkipText;
    if Flags and FCOMMENT <> 0 then
      SkipText;
    if Flags and FHCRC <> 0 then
      Exactly(2);
  end;

  { one deflate stream; False when the limit was reached }
  function Inflate: Boolean;
  var
    Strm: ZlibCore.TZStream;
    Ret, Room: Integer;
    Text: string;
  begin
    FillChar(Strm, SizeOf(Strm), 0);
    { minus 15: raw data, without the header of zlib }
    ZlibCore.InflateInit2(Strm, -15);
    try
      Strm.next_in := Pointer(PChar(Data) + Position - 1);
      Strm.avail_in := Length(Data) - Position + 1;
      { make room, but never for more than the limit }
      repeat
        if Used = Length(Output) then
          SetLength(Output, Used * 2 + 16384);
        Room := Length(Output) - Used;
        if (Limit >= 0) and (Room > Limit - Used) then
          Room := Limit - Used;
        if Room = 0 then
          Exit(False);
        Strm.next_out := Pointer(PChar(Output) + Used);
        Strm.avail_out := Room;
        Ret := ZlibCore.Inflate(Strm, Z_SYNC_FLUSH);
        Inc(Used, Room - Integer(Strm.avail_out));
        if (Ret <> Z_OK) and (Ret <> Z_STREAM_END) and (Ret <> Z_BUF_ERROR)
        then
        begin
          Text := '';
          if Strm.msg <> nil then
            Text := ': ' + StrPas(PChar(Strm.msg));
          raise EXmlRpcZlibError.CreateFmt('Error %d while decompressing ' +
            'data%s', [Ret, Text]);
        end;
        { no input left, room for output, and still no end }
        if (Ret <> Z_STREAM_END) and (Strm.avail_in = 0) and
          (Strm.avail_out > 0) then
          Truncated;
      until Ret = Z_STREAM_END;
      { zlib tells how much it did not use }
      Position := Length(Data) - Integer(Strm.avail_in) + 1;
      Result := True;
    finally
      ZlibCore.InflateEnd(Strm);
    end;
  end;

  procedure ReadEof;
  var
    P: Integer;
    Crc, Actual: LongWord;
  begin
    { We check that the computed CRC and size of the uncompressed data
      matches the stored values. }
    { the check sum and the length of this member }
    P := Exactly(8);
    Crc := LongAt(P);
    Actual := ZlibCore.Crc32(0, nil, 0);
    if Used > Start then
      Actual := ZlibCore.Crc32(Actual, Pointer(PChar(Output) + Start),
        Used - Start);
    if Crc <> Actual then
      raise EXmlRpcBadGzipFile.CreateFmt('CRC check failed 0x%s != 0x%s',
        [LowerCase(IntToHex(Crc, 1)), LowerCase(IntToHex(Actual, 1))]);
    if LongAt(P + 4) <> LongWord(Used - Start) then
      raise EXmlRpcBadGzipFile.Create('Incorrect length of data produced');
    { Gzip files can be padded with zeroes and still have archives. }
    while (Position <= Length(Data)) and (Data[Position] = #0) do
      Inc(Position);
  end;

begin
  Output := '';
  Position := 1;
  Used := 0;
  Start := 0;
  { a file may have several members, one after the other }
  while ((Limit < 0) or (Used < Limit)) and ReadHeader do
  begin
    Start := Used;
    if not Inflate then
      Break;
    { with the limit reached the rest is not checked }
    if (Limit < 0) or (Used < Limit) then
      ReadEof;
  end;
  Result := Copy(Output, 1, Used);
end;

function XmlRpcGzipDecode(const Data: RawByteString; MaxDecode: Int64):
  RawByteString;
begin
  try
    if MaxDecode < 0 then { no limit }
      Result := GunzipSome(Data, -1)
    else
      { one byte more shows that the limit was passed }
      Result := GunzipSome(Data, MaxDecode + 1);
  except
    on E: EXmlRpcBadGzipFile do
      raise EPyValueError.Create('invalid data');
  end;
  if (MaxDecode >= 0) and (Length(Result) > MaxDecode) then
    raise EPyValueError.Create('max gzipped payload length exceeded');
end;

{ characters that the encoding lacks become numeric references }
function XmlRpcEncode(const Text, Encoding: string): RawByteString;
begin
  { UTF-8 is what a string has already }
  if (Encoding = '') or (Encoding = 'utf-8') then
    Exit(Text);
  try
    Result := BytesToRaw(CodecEncodeText(Text, Encoding,
      'xmlcharrefreplace'));
  except
    on E: ECodecsLookupError do
      raise EPyLookupError.Create(E.Message);
    on E: ECodecsUnicodeEncodeError do
      raise EXmlRpcEncodeError.Create(E.Message);
  end;
end;

{ ---- Transport ---- }

constructor TXmlRpcTransport.Create(UseDateTime: Boolean;
  UseBuiltinTypes: Boolean; const Headers: TXmlRpcHeaders);
begin
  inherited Create;
  FUserAgent := 'Python-xmlrpc/' + XmlRpcVersion;
  FAcceptGzip := True;
  { minus 1: requests are never compressed }
  FEncodeThreshold := -1;
  FUseDateTime := UseDateTime;
  FUseBuiltinTypes := UseBuiltinTypes;
  FHeaders := Headers;
end;

{ closes a connection that is still open }
destructor TXmlRpcTransport.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TXmlRpcTransport.Print(const Line: string);
begin
  if Assigned(FOnVerbose) then
    FOnVerbose(Line)
  else
    WriteLn(Line);
end;

function TXmlRpcTransport.Request(const Host, Handler: string;
  const Body: RawByteString; Verbose: Boolean): TXmlRpcValueArray;
begin
  { retry request once if cached connection has gone cold }
  try
    Exit(SingleRequest(Host, Handler, Body, Verbose));
  except
    on E: EPyOSError do
      { only when the server has closed the connection is a second try useful
        }
      if not (E is ERemoteDisconnected) and not (E.HasErrno and
        ((E.Errno = PY_ECONNRESET) or (E.Errno = PY_ECONNABORTED) or
        (E.Errno = PY_EPIPE))) then
        raise;
  end;
  Result := SingleRequest(Host, Handler, Body, Verbose);
end;

{ dict(response.getheaders()) }
function HeadersOf(Response: THTTPResponse): TXmlRpcHeaders;
var
  Names, Values: TStringArray;
  I, J, N: Integer;
begin
  { a dict: a repeated name keeps its place and gets the last value }
  Response.GetHeaderList(Names, Values);
  Result := nil;
  SetLength(Result, Length(Names));
  N := 0;
  for I := 0 to High(Names) do
  begin
    J := 0;
    while (J < N) and (Result[J].Name <> Names[I]) do
      Inc(J);
    if J = N then
      Inc(N);
    Result[J] := XrHeader(Names[I], Values[I]);
  end;
  SetLength(Result, N);
end;

function TXmlRpcTransport.SingleRequest(const Host, Handler: string;
  const Body: RawByteString; Verbose: Boolean): TXmlRpcValueArray;
var
  Response: THTTPResponse;
begin
  Result := nil;
  Response := nil;
  { the response is freed in every case }
  try
    { issue XML-RPC request }
    try
      Response := SendRequest(Host, Handler, Body, Verbose).GetResponse;
      if Response.Status = 200 then
      begin
        FVerbose := Verbose;
        Exit(ParseResponse(Response));
      end;
    except
      { a fault is a proper answer, so the connection can stay }
      on EXmlRpcFault do
        raise;
      on Exception do
      begin
        { All unexpected errors leave connection in a strange state, so we
          clear it. }
        Close;
        raise;
      end;
    end;
    { We got an error response. Log it and raise an exception }
    { read the body, so that the connection is free for the next request }
    if Response.GetHeader('content-length') <> '' then
      Response.Read;
    raise EXmlRpcProtocolError.Create(Host + Handler, Response.Status,
      Response.Reason, HeadersOf(Response));
  finally
    Response.Free;
  end;
end;

procedure TXmlRpcTransport.GetParser(out Parser: TXmlRpcParser;
  out Target: TXmlRpcUnmarshaller);
begin
  Target := XmlRpcUnmarshallerClass.Create(FUseDateTime, FUseBuiltinTypes);
  Parser := XmlRpcParserClass.Create(Target);
end;

{ splits "user:password@host" and makes the header for it }
procedure TXmlRpcTransport.GetHostInfo(const Host: string;
  out RealHost: string; out ExtraHeaders: TXmlRpcHeaders);
var
  At: Integer;
  Auth: string;
begin
  RealHost := Host;
  ExtraHeaders := nil;
  At := RPos('@', Host);
  { nothing in front of the host }
  if At = 0 then
    Exit;
  RealHost := Copy(Host, At + 1, MaxInt);
  if At = 1 then
    Exit;
  Auth := EncodeBase64(UnquoteToBytes(Copy(Host, 1, At - 1)));
  SetLength(ExtraHeaders, 1);
  { get rid of whitespace }
  ExtraHeaders[0] := XrHeader('Authorization', 'Basic ' +
    StringReplace(Auth, #10, '', [rfReplaceAll]));
end;

function TXmlRpcTransport.NewConnection(const Host: string):
  THTTPConnection;
begin
  Result := THTTPConnection.Create(Host);
end;

{ the connection to the same host is used again }
function TXmlRpcTransport.MakeConnection(const Host: string):
  THTTPConnection;
var
  RealHost: string;
begin
  if (FConnection = nil) or (Host <> FHost) then
  begin
    { create a HTTP connection object from a host descriptor }
    GetHostInfo(Host, RealHost, FExtraHeaders);
    FreeAndNil(FConnection);
    FConnection := NewConnection(RealHost);
    FConnection.OnDebug := FOnVerbose;
    FHost := Host;
  end;
  Result := FConnection;
end;

procedure TXmlRpcTransport.Close;
begin
  FHost := '';
  if FConnection <> nil then
    FConnection.Close;
  FreeAndNil(FConnection);
end;

{ sends the request; the answer is read by the caller }
function TXmlRpcTransport.SendRequest(const Host, Handler: string;
  const Body: RawByteString; Debug: Boolean): THTTPConnection;
var
  Headers: TXmlRpcHeaders;

  procedure Add(const Name, Value: string);
  begin
    SetLength(Headers, Length(Headers) + 1);
    Headers[High(Headers)] := XrHeader(Name, Value);
  end;

begin
  Result := MakeConnection(Host);
  Headers := Concat(FHeaders, FExtraHeaders);
  if Debug then
    Result.SetDebuglevel(1);
  if FAcceptGzip then
  { the third parameter leaves out the Accept-Encoding of the connection }
  begin
    Result.PutRequest('POST', Handler, False, True);
    Add('Accept-Encoding', 'gzip');
  end
  else
    Result.PutRequest('POST', Handler);
  Add('Content-Type', 'text/xml');
  Add('User-Agent', FUserAgent);
  { headers of the caller first, then the fixed ones }
  SendHeaders(Result, Headers);
  SendContent(Result, Body);
end;

procedure TXmlRpcTransport.SendHeaders(Connection: THTTPConnection;
  const Headers: TXmlRpcHeaders);
var
  I: Integer;
begin
  for I := 0 to High(Headers) do
    Connection.PutHeader(Headers[I].Name, Headers[I].Value);
end;

procedure TXmlRpcTransport.SendContent(Connection: THTTPConnection;
  const Body: RawByteString);
var
  Data: RawByteString;
begin
  Data := Body;
  { optionally encode the request }
  if (FEncodeThreshold >= 0) and (FEncodeThreshold < Length(Body)) then
  begin
    Connection.PutHeader('Content-Encoding', 'gzip');
    Data := XmlRpcGzipEncode(Body);
  end;
  Connection.PutHeader('Content-Length', IntToStr(Length(Data)));
  Connection.EndHeaders(BytesBody(Data));
end;

{ feeds the answer to the parser in small pieces }
function TXmlRpcTransport.ParseResponse(Response: THTTPResponse):
  TXmlRpcValueArray;
var
  Parser: TXmlRpcParser;
  Target: TXmlRpcUnmarshaller;
  Gzipped: Boolean;
  All, Data: RawByteString;
  Position: Integer;
begin
  { read response data from httpresponse, and parse it. Check for new http
    response object, otherwise it is a file object. }
  Gzipped := Response.GetHeader('Content-Encoding') = 'gzip';
  All := '';
  Position := 1;
  { all at once; the pieces are taken from the result }
  if Gzipped then
    All := GunzipSome(BytesToRaw(Response.Read), -1);
  GetParser(Parser, Target);
  try
    repeat
      if Gzipped then
      begin
        Data := Copy(All, Position, 1024);
        Inc(Position, 1024);
      end
      else
        Data := BytesToRaw(Response.Read(1024));
      if Data = '' then
        Break;
      if FVerbose then
        Print('body: ' + PythonReprBytes(Data));
      Parser.Feed(Data);
    until False;
    Parser.Close;
    Result := Target.Close;
  finally
    Parser.Free;
    Target.Free;
  end;
end;

constructor TXmlRpcSafeTransport.Create(UseDateTime: Boolean;
  UseBuiltinTypes: Boolean; const Headers: TXmlRpcHeaders;
  Context: TSSLContext);
begin
  inherited Create(UseDateTime, UseBuiltinTypes, Headers);
  FContext := Context;
end;

function TXmlRpcSafeTransport.NewConnection(const Host: string):
  THTTPConnection;
begin
  Result := THTTPSConnection.Create(Host, -1, TimeoutDefault, FContext);
end;

{ ---- ServerProxy ---- }

{ names are chained, as in server.system.listMethods }
function TXmlRpcMethod.GetMethod(const AName: string): TXmlRpcMethod;
begin
  Result.FProxy := FProxy;
  Result.FName := FName + '.' + AName;
end;

function TXmlRpcMethod.Call(const Args: array of TXmlRpcValue):
  TXmlRpcValue;
begin
  Result := FProxy.Request(FName, Args);
end;

constructor TXmlRpcServerProxy.Create(const Uri: string;
  ATransport: TXmlRpcTransport; const Encoding: string; Verbose: Boolean;
  AllowNone: Boolean; UseDateTime: Boolean; UseBuiltinTypes: Boolean;
  const Headers: TXmlRpcHeaders; Context: TSSLContext);
var
  P: TSplitResult;
begin
  inherited Create;
  { establish a "logical" server connection }
  P := UrlSplit(Uri);
  { only these two kinds of address }
  if (P.Scheme <> 'http') and (P.Scheme <> 'https') then
    raise EPyOSError.Create('unsupported XML-RPC protocol');
  FHost := P.Netloc;
  FTransport := ATransport;
  FOwnsTransport := ATransport = nil;
  if FOwnsTransport then
    if P.Scheme = 'https' then
      FTransport := TXmlRpcSafeTransport.Create(UseDateTime,
        UseBuiltinTypes, Headers, Context)
    else
      FTransport := TXmlRpcTransport.Create(UseDateTime, UseBuiltinTypes,
        Headers);
  { path and query are what is left of the address }
  P.Scheme := '';
  P.Netloc := '';
  FHandler := UrlUnsplit(P);
  { the usual path of XML-RPC servers }
  if FHandler = '' then
    FHandler := '/RPC2';
  FEncoding := Encoding;
  if FEncoding = '' then
    FEncoding := 'utf-8';
  FVerbose := Verbose;
  FAllowNone := AllowNone;
end;

destructor TXmlRpcServerProxy.Destroy;
begin
  if FOwnsTransport then
    FTransport.Free;
  inherited Destroy;
end;

procedure TXmlRpcServerProxy.Close;
begin
  FTransport.Close;
end;

{ one call: packet, transport, result }
function TXmlRpcServerProxy.Request(const Name: string;
  const Params: array of TXmlRpcValue): TXmlRpcValue;
var
  Response: TXmlRpcValueArray;
  Body: RawByteString;
begin
  Body := XmlRpcEncode(XmlRpcDumps(Params, Name, False, FEncoding,
    FAllowNone), FEncoding);
  Response := FTransport.Request(FHost, FHandler, Body, FVerbose);
  { a single result stands for itself }
  if Length(Response) = 1 then
    Result := Response[0]
  else
    Result := XrMkList(Response);
end;

function TXmlRpcServerProxy.Repr: string;
begin
  Result := '<ServerProxy for ' + FHost + FHandler + '>';
end;

{ the name is only stored; Call sends it }
function TXmlRpcServerProxy.GetMethod(const Name: string): TXmlRpcMethod;
begin
  { magic method dispatcher }
  Result.FProxy := Self;
  Result.FName := Name;
end;

{ ---- MultiCall ---- }

function TXmlRpcMultiCallResult.Count: Integer;
begin
  Result := FResults.Count;
end;

{ the item; a fault in its place is raised only now }
function TXmlRpcMultiCallResult.GetItem(I: Integer): TXmlRpcValue;
var
  Item, Code, Text: TXmlRpcValue;
  Name: string;
begin
  { the errors are those that Python gives when it indexes these types }
  case FResults.Kind of
    xrStruct: raise EPyKeyError.Create(IntToStr(I));
    xrList: Name := 'list ';
    xrStr: Name := 'string ';
    xrBytes: Name := '';
  else
    raise EPyTypeError.Create('''' + XrClassName(FResults) +
      ''' object is not subscriptable');
  end;
  { a negative index counts from the end }
  if I < 0 then
    Inc(I, Count);
  if (I < 0) or (I >= Count) then
    raise EPyIndexError.Create(Name + 'index out of range');
  if FResults.Kind <> xrList then
    raise EPyValueError.Create('unexpected type in multicall result');
  Item := FResults.Items[I];
  { a result is wrapped in a list, a fault is a struct }
  case Item.Kind of
    xrStruct:
      begin
        Code := XrStructItem(Item, 'faultCode');
        Text := XrStructItem(Item, 'faultString');
        raise EXmlRpcFault.Create(Code, Text);
      end;
    xrList:
      begin
        if Item.Items = nil then
          raise EPyIndexError.Create('list index out of range');
        Result := Item.Items[0];
      end;
  else
    raise EPyValueError.Create('unexpected type in multicall result');
  end;
end;

constructor TXmlRpcMultiCall.Create(Proxy: TXmlRpcServerProxy);
begin
  inherited Create;
  FProxy := Proxy;
end;

{ a call is only noted here }
procedure TXmlRpcMultiCall.Add(const Name: string;
  const Args: array of TXmlRpcValue);
var
  Params: TXmlRpcValue;
begin
  Params := XrMkList(Args);
  SetLength(FCalls, Length(FCalls) + 1);
  FCalls[High(FCalls)] := XrMkStruct(['methodName', 'params'],
    [XrMkStr(Name), Params]);
end;

{ all calls go to the server as one }
function TXmlRpcMultiCall.Execute: TXmlRpcMultiCallResult;
var
  Calls: TXmlRpcValue;
begin
  Calls := XrMkList(FCalls);
  Result.FResults := FProxy.Request('system.multicall', [Calls]);
end;

end.
