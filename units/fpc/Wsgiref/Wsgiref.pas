unit Wsgiref;

{ Wsgiref - Free Pascal port of Python's wsgiref package.

  Translated from CPython 3.12 Lib/wsgiref: util.py, headers.py,
  handlers.py, simple_server.py (over HttpServer) and validate.py, in
  that order. wsgiref.types holds only typing protocols and is not
  ported.

  Adaptations:
  - A WSGI application is a TWsgiApp: a method (or class method) that
    takes the environ and start_response and returns a TWsgiIterable,
    which the handler then owns and frees. TWsgiList is the list of
    bytes; FileWrapper and the validator's wrapper are iterables too. Its
    len() is TryLen and its close() is HasClose/Close.
  - The environ is TWsgiEnviron, a dict of str keys that keeps their
    order; a value is a str, an int, a bool, a tuple of ints, an object
    (the wsgi.input and wsgi.errors streams of PyIO) or a class
    (wsgi.file_wrapper). Its None (environ.get of a missing key) is a
    False result of TryGet or the default of GetStr.
  - Bytes and str are both strings: what an application writes is bytes,
    headers and the environ are text. So the "must be of type str/bytes"
    assertions cannot fail and are not there.
  - exc_info is the Exception being handled, nil for None. When the
    headers were sent, start_response re-raises the exception in hand, as
    the bare raise of CPython does.
  - Headers(list) copies the list: Pascal arrays are values, so the list
    the caller passed does not change with the Headers.
  - log_exception is traceback.print_exception of Traceback, with the
    frames that Traceback finds; an error of Codecs has its Python name.
  - str.lower() and str.upper() of the header names are the simple case
    mapping of the code points (ReUniLower/ReUniUpper of Re); len() of a
    status counts code points.
  - WSGIRequestHandler.get_environ's unquote(path, 'iso-8859-1') is
    UnquoteLatin1 here: Unquote of UrlParser takes UTF-8 only.
  - simple_server's sys_version is 'FreePascal/' + the compiler version,
    as SysVersion of HttpServer; WSGIRequestHandler.get_stderr is a text
    stream over the standard error of the process, as are sys.stdin,
    sys.stdout and sys.stderr of CGIHandler.
  - validate: lint_app's checks of its arguments' count and keywords
    cannot fail in Pascal; InputWrapper.read() cannot be told from
    read(-1); IteratorWrapper's __del__ check writes its message when the
    wrapper is freed unclosed, without raising. The validator is an
    object whose LintApp is the application. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, SocketX, SocketServer,
  HttpClient, HttpServer, Warnings;

type
  { one header: (name, value) }
  TWsgiHeader = record
    Name, Value: string;
  end;
  TWsgiHeaderList = array of TWsgiHeader;

  TWsgiKind = (wkStr, wkInt, wkBool, wkTuple, wkObject, wkClass);

  { a value of the environ }
  TWsgiValue = record
    Kind: TWsgiKind;
    S: string;
    I: Int64;
    Tuple: TInt64Array;
    Obj: TObject;
    Cls: TClass;
  end;

  { a WSGI environ: a dict with str keys }
  TWsgiEnviron = class
  private
    FKeys: TStringArray;
    FValues: array of TWsgiValue;
    function IndexOf(const Key: string): Integer;
    function GetCount: Integer;
  public
    function Contains(const Key: string): Boolean;
    { environ[key]: KeyError when missing }
    function Item(const Key: string): TWsgiValue;
    { environ.get(key): False for None }
    function TryGet(const Key: string; out V: TWsgiValue): Boolean;
    { environ[key] of a str, KeyError when missing }
    function Str(const Key: string): string;
    { environ.get(key, default) of a str (a value of another kind is its
      repr) }
    function GetStr(const Key: string; const Default: string = ''): string;
    procedure SetValue(const Key: string; const V: TWsgiValue);
    procedure SetStr(const Key, V: string);
    procedure SetInt(const Key: string; V: Int64);
    procedure SetBool(const Key: string; V: Boolean);
    procedure SetTuple(const Key: string; const V: array of Int64);
    procedure SetObject(const Key: string; V: TObject);
    procedure SetClass(const Key: string; V: TClass);
    { setdefault() }
    procedure SetDefault(const Key: string; const V: TWsgiValue);
    procedure SetDefaultStr(const Key, V: string);
    { del environ[key]: KeyError when missing }
    procedure Delete(const Key: string);
    { clear() }
    procedure Clear;
    { copy() }
    function Copy: TWsgiEnviron;
    { update(other) }
    procedure Update(Other: TWsgiEnviron);
    function KeyAt(I: Integer): string;
    function ValueAt(I: Integer): TWsgiValue;
    { the keys in sorted order }
    function SortedKeys: TStringArray;
    property Count: Integer read GetCount;
  end;

  { an iterable result of an application }
  TWsgiIterable = class
  public
    { next(): False at StopIteration }
    function Next(out Data: RawByteString): Boolean; virtual; abstract;
    { len(): False where it raises TypeError }
    function TryLen(out N: Integer): Boolean; virtual;
    { hasattr(result, 'close') }
    function HasClose: Boolean; virtual;
    procedure Close; virtual;
  end;
  TWsgiIterableClass = class of TWsgiIterable;

  { a list of bytes }
  TWsgiList = class(TWsgiIterable)
  private
    FItems: array of RawByteString;
    FPos: Integer;
  public
    constructor Create(const Items: array of RawByteString);
    function Next(out Data: RawByteString): Boolean; override;
    function TryLen(out N: Integer): Boolean; override;
  end;

  { the write() that start_response returns }
  TWsgiWrite = procedure(const Data: RawByteString) of object;
  TWsgiStartResponse = function(const Status: string;
    const Headers: TWsgiHeaderList; ExcInfo: Exception = nil): TWsgiWrite
    of object;
  TWsgiApp = function(Environ: TWsgiEnviron;
    StartResponse: TWsgiStartResponse): TWsgiIterable of object;

{ ---- util.py ---- }

type
  { Wrapper to convert file-like objects to iterables }
  TFileWrapper = class(TWsgiIterable)
  private
    FFilelike: TBinaryIOBase;
    FBlksize: Integer;
  public
    constructor Create(Filelike: TBinaryIOBase; Blksize: Integer = 8192);
    function Next(out Data: RawByteString): Boolean; override;
    function HasClose: Boolean; override;
    procedure Close; override;
    property Filelike: TBinaryIOBase read FFilelike;
    property Blksize: Integer read FBlksize;
  end;

{ Return a guess for whether 'wsgi.url_scheme' should be 'http' or
  'https' }
function GuessScheme(Environ: TWsgiEnviron): string;
{ Return the application's base URI (no PATH_INFO or QUERY_STRING) }
function ApplicationUri(Environ: TWsgiEnviron): string;
{ Return the full request URI, optionally including the query string }
function RequestUri(Environ: TWsgiEnviron;
  IncludeQuery: Boolean = True): string;
{ Shift a name from PATH_INFO to SCRIPT_NAME, returning it; False for
  None }
function ShiftPathInfo(Environ: TWsgiEnviron; out Name: string): Boolean;
{ Update 'environ' with trivial defaults for testing purposes }
procedure SetupTestingDefaults(Environ: TWsgiEnviron);
{ Return true if 'header_name' is an HTTP/1.1 "Hop-by-Hop" header }
function IsHopByHop(const HeaderName: string): Boolean;

{ ---- headers.py ---- }

type
  { Manage a collection of HTTP response headers }
  THeaders = class
  private
    FHeaders: TWsgiHeaderList;
    function ConvertStringType(const Value: string; IsName: Boolean): string;
    function GetCount: Integer;
  public
    constructor Create; overload;
    constructor Create(const Headers: TWsgiHeaderList); overload; virtual;
    { headers[name] = val }
    procedure SetItem(const Name, Val: string);
    { del headers[name] }
    procedure DelItem(const Name: string);
    { headers[name], get(name): False for None }
    function TryGet(const Name: string; out Value: string): Boolean;
    function Get(const Name: string; const Default: string = ''): string;
    function Contains(const Name: string): Boolean;
    function GetAll(const Name: string): TStringArray;
    function Keys: TStringArray;
    function Values: TStringArray;
    function Items: TWsgiHeaderList;
    function Repr: string;
    { str() }
    function AsString: string;
    { bytes() }
    function AsBytes: RawByteString;
    function SetDefault(const Name, Value: string): string;
    { add_header(_name, _value, **_params): HasValue False for a None
      value, ParamHas[i] False for a parameter that is None }
    procedure AddHeader(const Name: string; HasValue: Boolean;
      const Value: string; const ParamNames, ParamValues: array of string;
      const ParamHas: array of Boolean); overload;
    procedure AddHeader(const Name, Value: string); overload;
    { len() }
    property Count: Integer read GetCount;
  end;
  THeadersClass = class of THeaders;

function WsgiHeader(const Name, Value: string): TWsgiHeader;

{ ---- handlers.py ---- }

function FormatDateTime(Timestamp: Double): string;
{ Read environment, fixing HTTP variables }
function ReadEnviron: TWsgiEnviron;
{ BaseHandler.os_environ: read_environ() of the program's start, which
  the handlers share }
function BaseOsEnviron: TWsgiEnviron;

type
  { Manage the invocation of a WSGI application }
  TBaseHandler = class
  private
    FStartResponse: TWsgiStartResponse;
  protected
    FEnviron: TWsgiEnviron;
    FResult: TWsgiIterable;
    FHeaders: THeaders;
    FStatus: string;
    FHeadersSent: Boolean;
    FBytesSent: Int64;
    { the class attributes }
    procedure InitAttributes; virtual;
  public
    WsgiVersion: TInt64Array;
    WsgiMultithread, WsgiMultiprocess, WsgiRunOnce: Boolean;
    OriginServer: Boolean;
    HttpVersion: string;
    { '' for None }
    ServerSoftware: string;
    { the environ of the process; not owned }
    OsEnviron: TWsgiEnviron;
    { nil for None }
    WsgiFileWrapper: TWsgiIterableClass;
    HeadersClass: THeadersClass;
    { -1 for None }
    TracebackLimit: Integer;
    ErrorStatus: string;
    ErrorHeaders: TWsgiHeaderList;
    ErrorBody: RawByteString;
    constructor Create;
    destructor Destroy; override;
    { Invoke the application }
    procedure Run(Application: TWsgiApp); virtual;
    { Set up the environment for one request }
    procedure SetupEnviron; virtual;
    { Send any iterable data, then close self and the iterable }
    procedure FinishResponse; virtual;
    { Return the URL scheme being used }
    function GetScheme: string; virtual;
    { Compute Content-Length or switch to chunked encoding if possible }
    procedure SetContentLength; virtual;
    { Make any necessary header changes or defaults }
    procedure CleanupHeaders; virtual;
    { 'start_response()' callable as specified by PEP 3333 }
    function StartResponse(const Status: string;
      const Headers: TWsgiHeaderList; ExcInfo: Exception = nil): TWsgiWrite;
      virtual;
    procedure ValidateStatus(const Status: string);
    { Transmit version/status/date/server, via self._write() }
    procedure SendPreamble; virtual;
    { 'write()' callable as specified by PEP 3333 }
    procedure Write(const Data: RawByteString); virtual;
    { Platform-specific file transmission }
    function Sendfile: Boolean; virtual;
    { Ensure headers and content have both been sent }
    procedure FinishContent; virtual;
    { Close the iterable (if needed) and reset all instance vars }
    procedure Close; virtual;
    { Transmit headers to the client, via self._write() }
    procedure SendHeaders; virtual;
    { True if 'self.result' is an instance of 'self.wsgi_file_wrapper' }
    function ResultIsFile: Boolean; virtual;
    { True if client can accept status and headers }
    function ClientIsModern: Boolean; virtual;
    { Log the 'exc_info' tuple in the server log }
    procedure LogException(E: Exception); virtual;
    { Log current error, and send error output to client if possible }
    procedure HandleError; virtual;
    { WSGI mini-app to create error output }
    function ErrorOutput(AEnviron: TWsgiEnviron;
      AStartResponse: TWsgiStartResponse): TWsgiIterable; virtual;
    { _write(): override in subclass to buffer data for send to client }
    procedure DoWrite(const Data: RawByteString); virtual;
    { _flush() }
    procedure DoFlush; virtual;
    function GetStdin: TBinaryIOBase; virtual;
    function GetStderr: TTextIOBase; virtual;
    { Override in subclass to insert CGI variables in 'self.environ' }
    procedure AddCgiVars; virtual;
    { None for nil }
    property Environ: TWsgiEnviron read FEnviron;
    property Result: TWsgiIterable read FResult;
    property Headers: THeaders read FHeaders;
    property Status: string read FStatus;
    property HeadersSent: Boolean read FHeadersSent;
    property BytesSent: Int64 read FBytesSent;
  end;

  { Handler that's just initialized with streams, environment, etc. }
  TSimpleHandler = class(TBaseHandler)
  protected
    FStdin: TBinaryIOBase;
    FStdout: TBinaryIOBase;
    FStderr: TTextIOBase;
    FBaseEnv: TWsgiEnviron;
  public
    { the streams and the environ stay the caller's }
    constructor Create(AStdin, AStdout: TBinaryIOBase; AStderr: TTextIOBase;
      AEnviron: TWsgiEnviron; Multithread: Boolean = True;
      Multiprocess: Boolean = False); virtual;
    function GetStdin: TBinaryIOBase; override;
    function GetStderr: TTextIOBase; override;
    procedure AddCgiVars; override;
    procedure DoWrite(const Data: RawByteString); override;
    procedure DoFlush; override;
    property Stdin: TBinaryIOBase read FStdin;
    property Stdout: TBinaryIOBase read FStdout;
    property Stderr: TTextIOBase read FStderr;
    property BaseEnv: TWsgiEnviron read FBaseEnv;
  end;

  { CGI-like systems using input/output/error streams and environ
    mapping }
  TBaseCGIHandler = class(TSimpleHandler)
  protected
    procedure InitAttributes; override;
  end;

  { CGI-based invocation via sys.stdin/stdout/stderr and os.environ }
  TCGIHandler = class(TBaseCGIHandler)
  private
    FOwnEnv, FEmptyEnv: TWsgiEnviron;
  protected
    procedure InitAttributes; override;
  public
    constructor Create; reintroduce; virtual;
    destructor Destroy; override;
  end;

  { CGI-based invocation with workaround for IIS path bug }
  TIISCGIHandler = class(TBaseCGIHandler)
  private
    FOwnEnv, FEmptyEnv: TWsgiEnviron;
  protected
    procedure InitAttributes; override;
  public
    constructor Create; reintroduce; virtual;
    destructor Destroy; override;
  end;

{ sys.stdin.buffer, sys.stdout.buffer and sys.stderr of the process }
function SysStdinBuffer: TBinaryIOBase;
function SysStdoutBuffer: TBinaryIOBase;
function SysStderr: TTextIOBase;

{ ---- simple_server.py ---- }

const
  WsgirefVersion = '0.2';
  SERVER_VERSION = 'WSGIServer/' + WsgirefVersion;

function SysVersion: string;
function SoftwareVersion: string;

type
  TWSGIRequestHandler = class;

  TServerHandler = class(TSimpleHandler)
  protected
    procedure InitAttributes; override;
  public
    RequestHandler: TBaseHTTPRequestHandler;
    procedure Close; override;
  end;

  { BaseHTTPServer that implements the Python WSGI protocol }
  TWSGIServer = class(THTTPServer)
  private
    FApplication: TWsgiApp;
    FBaseEnviron: TWsgiEnviron;
  public
    destructor Destroy; override;
    { Override server_bind to store the server name. }
    procedure ServerBind; override;
    procedure SetupEnviron; virtual;
    function GetApp: TWsgiApp;
    procedure SetApp(Application: TWsgiApp);
    property Application: TWsgiApp read FApplication write FApplication;
    property BaseEnviron: TWsgiEnviron read FBaseEnviron;
  end;
  TWSGIServerClass = class of TWSGIServer;

  TWSGIRequestHandler = class(TBaseHTTPRequestHandler)
  protected
    procedure InitAttributes; override;
  public
    { the caller frees it }
    function GetEnviron: TWsgiEnviron; virtual;
    function GetStderr: TTextIOBase; virtual;
    { Handle a single HTTP request }
    procedure Handle; override;
  end;

  TWsgiDemo = class
  public
    class function DemoApp(Environ: TWsgiEnviron;
      StartResponse: TWsgiStartResponse): TWsgiIterable;
  end;

{ Create a new WSGI server listening on `host` and `port` for `app` }
function MakeServer(const Host: string; Port: Integer; App: TWsgiApp;
  ServerClass: TWSGIServerClass = nil;
  HandlerClass: TRequestHandlerClass = nil): TWSGIServer;

{ repr() of a value of the environ }
function WsgiValueRepr(const V: TWsgiValue): string;
function WsgiStr(const S: string): TWsgiValue;

{ ---- validate.py ---- }

type
  EWSGIWarning = class(EWarning);

  { InputWrapper }
  TInputWrapper = class(TBinaryIOBase)
  private
    FInput: TBinaryIOBase;
  public
    constructor Create(WsgiInput: TBinaryIOBase);
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
    procedure Close; override;
    property Input: TBinaryIOBase read FInput;
  end;

  { ErrorWrapper }
  TErrorWrapper = class(TTextIOBase)
  private
    FErrors: TTextIOBase;
  public
    constructor Create(WsgiErrors: TTextIOBase);
    function Write(const S: string): Int64; override;
    procedure Flush; override;
    procedure Close; override;
    property Errors: TTextIOBase read FErrors;
  end;

  { WriteWrapper }
  TWriteWrapper = class
  private
    FWriter: TWsgiWrite;
  public
    constructor Create(WsgiWriter: TWsgiWrite);
    procedure Call(const S: RawByteString);
  end;

  { IteratorWrapper: owns the iterator }
  TIteratorWrapper = class(TWsgiIterable)
  private
    FOriginal: TWsgiIterable;
    FClosed: Boolean;
    FCheckStartResponse: PBoolean;
    FChecking: Boolean;
  public
    constructor Create(WsgiIterator: TWsgiIterable;
      CheckStartResponse: PBoolean);
    destructor Destroy; override;
    function Next(out Data: RawByteString): Boolean; override;
    function HasClose: Boolean; override;
    procedure Close; override;
    property Closed: Boolean read FClosed;
  end;

  { validator(application): LintApp is the application it returns }
  TWsgiValidator = class
  private
    FApplication: TWsgiApp;
    FStartResponse: TWsgiStartResponse;
    FStarted: Boolean;
    FKeep: TList;
    function StartResponseWrapper(const Status: string;
      const Headers: TWsgiHeaderList; ExcInfo: Exception = nil): TWsgiWrite;
  public
    constructor Create(Application: TWsgiApp);
    destructor Destroy; override;
    function LintApp(Environ: TWsgiEnviron;
      StartResponse: TWsgiStartResponse): TWsgiIterable;
  end;

{ When applied between a WSGI server and a WSGI application, this
  middleware will check for WSGI compliance on a number of levels. }
function Validator(Application: TWsgiApp): TWsgiValidator;
procedure CheckEnviron(Environ: TWsgiEnviron);
procedure CheckStatus(const Status: string);
procedure CheckHeaders(const Headers: TWsgiHeaderList);
procedure CheckContentType(const Status: string;
  const Headers: TWsgiHeaderList);

implementation

uses
  Math, StringX, Codecs, Os, OsPath, UrlParser, Traceback, ReVM;

{ ---- helpers ---- }

{ bytes and byte strings with the same content }
function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

{ the code points of a UTF-8 string }
function CodePoints(const S: string): TInt64Array;
var
  I, N, Need: Integer;
  B, CP: Int64;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells how many follow }
    B := Ord(S[I]);
    if B < $80 then
    begin
      CP := B;
      Need := 0;
    end
    else if B >= $F0 then
    begin
      CP := B and $07;
      Need := 3;
    end
    else if B >= $E0 then
    begin
      CP := B and $0F;
      Need := 2;
    end
    else
    begin
      CP := B and $1F;
      Need := 1;
    end;
    Inc(I);
    { six bits from each byte that follows; the text may be cut off }
    while (Need > 0) and (I <= Length(S)) do
    begin
      CP := (CP shl 6) or (Ord(S[I]) and $3F);
      Inc(I);
      Dec(Need);
    end;
    Result[N] := CP;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ the UTF-8 bytes of one code point }
function Utf8Of(CP: Int64): string;
begin
  if CP < $80 then
    Result := Chr(CP)
  else if CP < $800 then
    Result := Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Chr($E0 or (CP shr 12)) + Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F))
  else
    Result := Chr($F0 or (CP shr 18)) + Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

{ urllib.parse.unquote(S, 'iso-8859-1'), which Unquote of UrlParser
  does not take: the runs of ASCII are unquoted to bytes and decoded as
  latin-1, the rest stays }
function UnquoteLatin1(const S: string): string;
var
  I, RunStart: Integer;
  B: Byte;
begin
  Result := '';
  I := 1;
  { characters that are not ASCII pass through }
  while I <= Length(S) do
    if Ord(S[I]) >= 128 then
    begin
      Result := Result + S[I];
      Inc(I);
    end
    else
    { a run of ASCII: %XX gives a byte, and each byte is one character }
    begin
      RunStart := I;
      while (I <= Length(S)) and (Ord(S[I]) < 128) do
        Inc(I);
      for B in UnquoteToBytes(System.Copy(S, RunStart, I - RunStart)) do
        Result := Result + Utf8Of(B);
    end;
end;

{ len() of a str }
function StrLen(const S: string): Integer;
begin
  Result := Length(CodePoints(S));
end;

{ str.lower() and str.upper() by the simple case mapping of Re }
function CaseS(const S: string; Upper: Boolean): string;
var
  I: Integer;
  CP: Int64;
begin
  { letters outside ASCII need the tables; most texts have none }
  for I := 1 to Length(S) do
    if Ord(S[I]) >= $80 then
    begin
      Result := '';
      for CP in CodePoints(S) do
        if Upper then
          Result := Result + Utf8Of(ReUniUpper(CP))
        else
          Result := Result + Utf8Of(ReUniLower(CP));
      Exit;
    end;
  if Upper then
    Result := UpperCase(S)
  else
    Result := LowerCase(S);
end;

function LowerS(const S: string): string;
begin
  Result := CaseS(S, False);
end;

function UpperS(const S: string): string;
begin
  Result := CaseS(S, True);
end;

{ whether S begins, or below ends, with the other text }
function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := System.Copy(S, 1, Length(Prefix)) = Prefix;
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (System.Copy(S, Length(S) - Length(Suffix) + 1, MaxInt) = Suffix);
end;

{ str.split with a separator: empty parts are kept }
function SplitStr(const S, Sep: string): TStringArray;
var
  Rest: string;
  P: Integer;
begin
  Result := nil;
  Rest := S;
  repeat
    P := Pos(Sep, Rest);
    if P = 0 then
    begin
      Result := System.Concat(Result, [Rest]);
      Break;
    end;
    Result := System.Concat(Result, [System.Copy(Rest, 1, P - 1)]);
    Rest := System.Copy(Rest, P + Length(Sep), MaxInt);
  until False;
end;

function JoinStr(const Sep: string; const Parts: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

{ posixpath.normpath, on all systems, for this is about URLs }
function PosixNormPath(const P: string): string;
var
  L: TPathLib;
begin
  L := PosixPathLib;
  try
    Result := L.NormPath(P);
  finally
    L.Free;
  end;
end;

{ quote(s, safe, encoding='latin1') }
function QuoteLatin1(const S, Safe: string): string;
begin
  Result := QuoteFromBytes(CodecEncodeText(S, 'latin-1', 'strict'), Safe);
end;

{ one header, made in an expression }
function WsgiHeader(const Name, Value: string): TWsgiHeader;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

{ a value of the environment that is a text }
function WsgiStr(const S: string): TWsgiValue;
begin
  Result := Default(TWsgiValue);
  Result.Kind := wkStr;
  Result.S := S;
end;

{ repr of a value, as the demo application and the errors show it }
function WsgiValueRepr(const V: TWsgiValue): string;
var
  I: Integer;
begin
  case V.Kind of
    wkStr: Result := PythonReprStr(V.S);
    wkInt: Result := IntToStr(V.I);
    wkBool:
      if V.I <> 0 then
        Result := 'True'
      else
        Result := 'False';
    wkTuple:
      begin
        Result := '(';
        for I := 0 to High(V.Tuple) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + IntToStr(V.Tuple[I]);
        end;
        { Python writes a tuple of one item with a comma }
        if Length(V.Tuple) = 1 then
          Result := Result + ',';
        Result := Result + ')';
      end;
    wkObject:
      if V.Obj = nil then
        Result := 'None'
      else if V.Obj is TIOBase then
        Result := TIOBase(V.Obj).Repr
      else
        Result := '<' + V.Obj.ClassName + ' object>';
    wkClass:
      if V.Cls = nil then
        Result := 'None'
      else if V.Cls = TFileWrapper then
        Result := '<class ''wsgiref.util.FileWrapper''>'
      else
        Result := '<class ''' + V.Cls.ClassName + '''>';
  end;
end;

{ ---- TWsgiEnviron ---- }

{ a plain search: an environment has few keys and keeps their order }
function TWsgiEnviron.IndexOf(const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FKeys) do
    if FKeys[I] = Key then
      Exit(I);
  Result := -1;
end;

function TWsgiEnviron.GetCount: Integer;
begin
  Result := Length(FKeys);
end;

function TWsgiEnviron.Contains(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

{ environ[key]: KeyError when it is missing }
function TWsgiEnviron.Item(const Key: string): TWsgiValue;
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(Key));
  Result := FValues[I];
end;

function TWsgiEnviron.TryGet(const Key: string; out V: TWsgiValue): Boolean;
var
  I: Integer;
begin
  I := IndexOf(Key);
  Result := I >= 0;
  if Result then
    V := FValues[I]
  else
    V := Default(TWsgiValue);
end;

{ the value as text; other kinds give their repr }
function TWsgiEnviron.Str(const Key: string): string;
var
  V: TWsgiValue;
begin
  V := Item(Key);
  if V.Kind = wkStr then
    Result := V.S
  else
    Result := WsgiValueRepr(V);
end;

function TWsgiEnviron.GetStr(const Key: string; const Default: string):
  string;
var
  V: TWsgiValue;
begin
  if not TryGet(Key, V) then
    Result := Default
  else if V.Kind = wkStr then
    Result := V.S
  else
    Result := WsgiValueRepr(V);
end;

{ a new key goes to the end, as in a dict }
procedure TWsgiEnviron.SetValue(const Key: string; const V: TWsgiValue);
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
  begin
    I := Length(FKeys);
    SetLength(FKeys, I + 1);
    SetLength(FValues, I + 1);
    FKeys[I] := Key;
  end;
  FValues[I] := V;
end;

{ one setter for each kind of value }
procedure TWsgiEnviron.SetStr(const Key, V: string);
begin
  SetValue(Key, WsgiStr(V));
end;

procedure TWsgiEnviron.SetInt(const Key: string; V: Int64);
var
  W: TWsgiValue;
begin
  W := Default(TWsgiValue);
  W.Kind := wkInt;
  W.I := V;
  SetValue(Key, W);
end;

procedure TWsgiEnviron.SetBool(const Key: string; V: Boolean);
var
  W: TWsgiValue;
begin
  W := Default(TWsgiValue);
  W.Kind := wkBool;
  W.I := Ord(V);
  SetValue(Key, W);
end;

procedure TWsgiEnviron.SetTuple(const Key: string; const V: array of Int64);
var
  W: TWsgiValue;
  I: Integer;
begin
  W := Default(TWsgiValue);
  W.Kind := wkTuple;
  SetLength(W.Tuple, Length(V));
  for I := 0 to High(V) do
    W.Tuple[I] := V[I];
  SetValue(Key, W);
end;

procedure TWsgiEnviron.SetObject(const Key: string; V: TObject);
var
  W: TWsgiValue;
begin
  W := Default(TWsgiValue);
  W.Kind := wkObject;
  W.Obj := V;
  SetValue(Key, W);
end;

procedure TWsgiEnviron.SetClass(const Key: string; V: TClass);
var
  W: TWsgiValue;
begin
  W := Default(TWsgiValue);
  W.Kind := wkClass;
  W.Cls := V;
  SetValue(Key, W);
end;

{ only when the key is not there yet }
procedure TWsgiEnviron.SetDefault(const Key: string; const V: TWsgiValue);
begin
  if not Contains(Key) then
    SetValue(Key, V);
end;

procedure TWsgiEnviron.SetDefaultStr(const Key, V: string);
begin
  SetDefault(Key, WsgiStr(V));
end;

procedure TWsgiEnviron.Delete(const Key: string);
var
  I, J: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(Key));
  { close the gap, so that the order of the others stays }
  for J := I to High(FKeys) - 1 do
  begin
    FKeys[J] := FKeys[J + 1];
    FValues[J] := FValues[J + 1];
  end;
  SetLength(FKeys, Length(FKeys) - 1);
  SetLength(FValues, Length(FValues) - 1);
end;

procedure TWsgiEnviron.Clear;
begin
  FKeys := nil;
  FValues := nil;
end;

{ a copy has values of its own, but the same objects }
function TWsgiEnviron.Copy: TWsgiEnviron;
begin
  Result := TWsgiEnviron.Create;
  Result.Update(Self);
end;

procedure TWsgiEnviron.Update(Other: TWsgiEnviron);
var
  I: Integer;
begin
  if Other = nil then
    Exit;
  for I := 0 to Other.Count - 1 do
    SetValue(Other.FKeys[I], Other.FValues[I]);
end;

function TWsgiEnviron.KeyAt(I: Integer): string;
begin
  Result := FKeys[I];
end;

function TWsgiEnviron.ValueAt(I: Integer): TWsgiValue;
begin
  Result := FValues[I];
end;

function TWsgiEnviron.SortedKeys: TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := System.Copy(FKeys);
  { sorted() compares str by code point, which is the order of the
    UTF-8 bytes }
  { insertion sort is enough for a few dozen keys }
  for I := 1 to High(Result) do
  begin
    J := I;
    while (J > 0) and (CompareStr(Result[J - 1], Result[J]) > 0) do
    begin
      T := Result[J - 1];
      Result[J - 1] := Result[J];
      Result[J] := T;
      Dec(J);
    end;
  end;
end;

{ ---- iterables ---- }

{ what an application returns need not know its length }
function TWsgiIterable.TryLen(out N: Integer): Boolean;
begin
  N := 0;
  Result := False;
end;

function TWsgiIterable.HasClose: Boolean;
begin
  Result := False;
end;

{ nothing to close unless a descendant says so }
procedure TWsgiIterable.Close;
begin
end;

constructor TWsgiList.Create(const Items: array of RawByteString);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FItems, Length(Items));
  for I := 0 to High(Items) do
    FItems[I] := Items[I];
end;

{ the parts in turn, then False }
function TWsgiList.Next(out Data: RawByteString): Boolean;
begin
  Result := FPos < Length(FItems);
  if Result then
  begin
    Data := FItems[FPos];
    Inc(FPos);
  end
  else
    Data := '';
end;

{ a list knows its length, which gives the Content-Length }
function TWsgiList.TryLen(out N: Integer): Boolean;
begin
  N := Length(FItems);
  Result := True;
end;

{ ---- util.py ---- }

constructor TFileWrapper.Create(Filelike: TBinaryIOBase; Blksize: Integer);
begin
  inherited Create;
  FFilelike := Filelike;
  FBlksize := Blksize;
end;

{ one block after the other; an empty one is the end of the file }
function TFileWrapper.Next(out Data: RawByteString): Boolean;
begin
  Data := StrOf(FFilelike.Read(FBlksize));
  Result := Data <> '';
end;

function TFileWrapper.HasClose: Boolean;
begin
  { if hasattr(filelike, 'close'): self.close = filelike.close }
  Result := FFilelike <> nil;
end;

procedure TFileWrapper.Close;
begin
  if FFilelike <> nil then
    FFilelike.Close;
end;

{ guess_scheme: the web server sets HTTPS for a secure connection }
function GuessScheme(Environ: TWsgiEnviron): string;
var
  V: TWsgiValue;
begin
  if Environ.TryGet('HTTPS', V) and (V.Kind = wkStr) and
    ((V.S = 'yes') or (V.S = 'on') or (V.S = '1')) then
    Result := 'https'
  else
    Result := 'http';
end;

{ application_uri: the address up to the application, without PATH_INFO }
function ApplicationUri(Environ: TWsgiEnviron): string;
var
  Url: string;
begin
  Url := Environ.Str('wsgi.url_scheme') + '://';
  { the Host header has the port with it }
  if Environ.GetStr('HTTP_HOST') <> '' then
    Url := Url + Environ.Str('HTTP_HOST')
  else
  begin
    { without the header: name and port, unless the port is the usual one }
    Url := Url + Environ.Str('SERVER_NAME');
    if Environ.Str('wsgi.url_scheme') = 'https' then
    begin
      if Environ.Str('SERVER_PORT') <> '443' then
        Url := Url + ':' + Environ.Str('SERVER_PORT');
    end
    else if Environ.Str('SERVER_PORT') <> '80' then
      Url := Url + ':' + Environ.Str('SERVER_PORT');
  end;
  if Environ.GetStr('SCRIPT_NAME') <> '' then
    Url := Url + QuoteLatin1(Environ.GetStr('SCRIPT_NAME'), '/')
  else
    Url := Url + QuoteLatin1('/', '/');
  Result := Url;
end;

{ request_uri: the full address of the request }
function RequestUri(Environ: TWsgiEnviron; IncludeQuery: Boolean): string;
var
  Url, PathInfo: string;
begin
  Url := ApplicationUri(Environ);
  PathInfo := QuoteLatin1(Environ.GetStr('PATH_INFO', ''), '/;=,');
  { the application part ended with a slash already }
  if Environ.GetStr('SCRIPT_NAME') = '' then
    Url := Url + System.Copy(PathInfo, 2, MaxInt)
  else
    Url := Url + PathInfo;
  if IncludeQuery and (Environ.GetStr('QUERY_STRING') <> '') then
    Url := Url + '?' + Environ.Str('QUERY_STRING');
  Result := Url;
end;

{ shift_path_info: moves one name from PATH_INFO to SCRIPT_NAME }
function ShiftPathInfo(Environ: TWsgiEnviron; out Name: string): Boolean;
var
  PathInfo, ScriptName: string;
  PathParts, Kept: TStringArray;
  I: Integer;
begin
  Name := '';
  PathInfo := Environ.GetStr('PATH_INFO', '');
  if PathInfo = '' then
    Exit(False);

  PathParts := SplitStr(PathInfo, '/');
  { path_parts[1:-1] = [p for p in path_parts[1:-1] if p and p != '.'] }
  Kept := System.Copy(PathParts, 0, 1);
  for I := 1 to High(PathParts) - 1 do
    if (PathParts[I] <> '') and (PathParts[I] <> '.') then
      Kept := System.Concat(Kept, [PathParts[I]]);
  if Length(PathParts) > 1 then
    Kept := System.Concat(Kept, [PathParts[High(PathParts)]]);
  PathParts := Kept;

  { path_parts[1] raises IndexError for a PATH_INFO without a slash }
  if Length(PathParts) < 2 then
    raise EPyIndexError.Create('list index out of range');
  Name := PathParts[1];
  { PATH_INFO keeps the parts that are left }
  System.Delete(PathParts, 1, 1);
  ScriptName := Environ.GetStr('SCRIPT_NAME', '');
  ScriptName := PosixNormPath(ScriptName + '/' + Name);
  if EndsWith(ScriptName, '/') then
    ScriptName := System.Copy(ScriptName, 1, Length(ScriptName) - 1);
  { a path that ended with a slash still does }
  if (Name = '') and not EndsWith(ScriptName, '/') then
    ScriptName := ScriptName + '/';

  Environ.SetStr('SCRIPT_NAME', ScriptName);
  Environ.SetStr('PATH_INFO', JoinStr('/', PathParts));

  { Special case: '.' - handle as if null character; don't do this
    earlier, so that '/x/.' is handled as '/x/' }
  Result := Name <> '.';
  if not Result then
    Name := '';
end;

var
  { the objects that setup_testing_defaults makes: BytesIO() and
    StringIO(), freed at the end }
  TestingStreams: TList;

{ values for tests: only what is missing is filled in }
procedure SetupTestingDefaults(Environ: TWsgiEnviron);
var
  V: TWsgiValue;
  B: TBytesIO;
  S: TStringIO;
begin
  Environ.SetDefaultStr('SERVER_NAME', '127.0.0.1');
  Environ.SetDefaultStr('SERVER_PROTOCOL', 'HTTP/1.0');

  Environ.SetDefaultStr('HTTP_HOST', Environ.Str('SERVER_NAME'));
  Environ.SetDefaultStr('REQUEST_METHOD', 'GET');

  { only both together, since one follows from the other }
  if not Environ.Contains('SCRIPT_NAME') and
    not Environ.Contains('PATH_INFO') then
  begin
    Environ.SetDefaultStr('SCRIPT_NAME', '');
    Environ.SetDefaultStr('PATH_INFO', '/');
  end;

  if not Environ.Contains('wsgi.version') then
    Environ.SetTuple('wsgi.version', [1, 0]);
  if not Environ.Contains('wsgi.run_once') then
    Environ.SetInt('wsgi.run_once', 0);
  if not Environ.Contains('wsgi.multithread') then
    Environ.SetInt('wsgi.multithread', 0);
  if not Environ.Contains('wsgi.multiprocess') then
    Environ.SetInt('wsgi.multiprocess', 0);

  { empty streams, which live until the end of the program }
  if not Environ.Contains('wsgi.input') then
  begin
    B := TBytesIO.Create;
    TestingStreams.Add(B);
    Environ.SetObject('wsgi.input', B);
  end;
  if not Environ.Contains('wsgi.errors') then
  begin
    S := TStringIO.Create;
    TestingStreams.Add(S);
    Environ.SetObject('wsgi.errors', S);
  end;
  V := WsgiStr(GuessScheme(Environ));
  Environ.SetDefault('wsgi.url_scheme', V);

  if Environ.Str('wsgi.url_scheme') = 'http' then
    Environ.SetDefaultStr('SERVER_PORT', '80')
  else if Environ.Str('wsgi.url_scheme') = 'https' then
    Environ.SetDefaultStr('SERVER_PORT', '443');
end;

{ is_hop_by_hop: headers between two neighbours only, which the server }
function IsHopByHop(const HeaderName: string): Boolean;
{ and not the application must set }
var
  L: string;
begin
  L := LowerS(HeaderName);
  Result := (L = 'connection') or (L = 'keep-alive') or
    (L = 'proxy-authenticate') or (L = 'proxy-authorization') or
    (L = 'te') or (L = 'trailers') or (L = 'transfer-encoding') or
    (L = 'upgrade');
end;

{ ---- headers.py ---- }

{ tspecials = re.compile(r'[ \(\)<>@,;:\\"/\[\]\?=]') }
{ whether the value of a parameter needs quotes }
function HasTSpecials(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Pos(S[I], ' ()<>@,;:\"/[]?=') > 0 then
      Exit(True);
  Result := False;
end;

{ Convenience function to format and return a key=value pair. This will
  quote the value if needed or if quote is true. }
function FormatParam(const Param: string; HasValue: Boolean;
  const Value: string; Quote: Boolean = True): string;
var
  V: string;
begin
  if HasValue and (Length(Value) > 0) then
  begin
    if Quote or HasTSpecials(Value) then
    begin
      { a backslash first, for the quotes get backslashes too }
      V := StringReplace(Value, '\', '\\', [rfReplaceAll]);
      V := StringReplace(V, '"', '\"', [rfReplaceAll]);
      Result := Format('%s="%s"', [Param, V]);
    end
    else
      Result := Format('%s=%s', [Param, Value]);
  end
  else
    Result := Param;
end;

constructor THeaders.Create;
begin
  Create(nil);
end;

{ works on a copy of the list; bad headers are refused here }
constructor THeaders.Create(const Headers: TWsgiHeaderList);
var
  I: Integer;
begin
  inherited Create;
  FHeaders := System.Copy(Headers);
  for I := 0 to High(FHeaders) do
  begin
    ConvertStringType(FHeaders[I].Name, True);
    ConvertStringType(FHeaders[I].Value, False);
  end;
end;

{ control characters could split a header; a tab is allowed in values }
function THeaders.ConvertStringType(const Value: string; IsName: Boolean):
  string;
var
  I: Integer;
  C: Char;
begin
  { _name_disallowed_re = [\x00-\x1F\x7F], _value_disallowed_re =
    [\x00-\x08\x0A-\x1F\x7F] }
  for I := 1 to Length(Value) do
  begin
    C := Value[I];
    if (C = #$7F) or ((C < #$20) and (IsName or (C <> #9))) then
      raise EPyValueError.Create('Control characters not allowed in headers');
  end;
  Result := Value;
end;

function THeaders.GetCount: Integer;
begin
  Result := Length(FHeaders);
end;

{ a header that is set replaces all of the same name }
procedure THeaders.SetItem(const Name, Val: string);
var
  I: Integer;
  H: TWsgiHeader;
begin
  DelItem(Name);
  H.Name := ConvertStringType(Name, True);
  H.Value := ConvertStringType(Val, False);
  I := Length(FHeaders);
  SetLength(FHeaders, I + 1);
  FHeaders[I] := H;
end;

{ takes out all headers of the name; none is no error }
procedure THeaders.DelItem(const Name: string);
var
  N: string;
  Kept: TWsgiHeaderList;
  I: Integer;
begin
  N := ConvertStringType(LowerS(Name), True);
  Kept := nil;
  for I := 0 to High(FHeaders) do
    if LowerS(FHeaders[I].Name) <> N then
      Kept := System.Concat(Kept, [FHeaders[I]]);
  FHeaders := Kept;
end;

{ the first header of the name, in any case of the letters }
function THeaders.TryGet(const Name: string; out Value: string): Boolean;
var
  N: string;
  I: Integer;
begin
  N := ConvertStringType(LowerS(Name), True);
  for I := 0 to High(FHeaders) do
    if LowerS(FHeaders[I].Name) = N then
    begin
      Value := FHeaders[I].Value;
      Exit(True);
    end;
  Value := '';
  Result := False;
end;

function THeaders.Get(const Name: string; const Default: string): string;
begin
  if not TryGet(Name, Result) then
    Result := Default;
end;

function THeaders.Contains(const Name: string): Boolean;
var
  V: string;
begin
  Result := TryGet(Name, V);
end;

{ get_all: the values of all headers of the name }
function THeaders.GetAll(const Name: string): TStringArray;
var
  N: string;
  I: Integer;
begin
  N := ConvertStringType(LowerS(Name), True);
  Result := nil;
  for I := 0 to High(FHeaders) do
    if LowerS(FHeaders[I].Name) = N then
      Result := System.Concat(Result, [FHeaders[I].Value]);
end;

function THeaders.Keys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    Result[I] := FHeaders[I].Name;
end;

function THeaders.Values: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FHeaders));
  for I := 0 to High(FHeaders) do
    Result[I] := FHeaders[I].Value;
end;

{ a copy, which the caller may change }
function THeaders.Items: TWsgiHeaderList;
begin
  Result := System.Copy(FHeaders);
end;

{ repr of a list of pairs }
function HeaderListRepr(const L: TWsgiHeaderList): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(L[I].Name) + ', ' +
      PythonReprStr(L[I].Value) + ')';
  end;
  Result := Result + ']';
end;

function THeaders.Repr: string;
begin
  { the name of the class without the T in front }
  Result := Format('%s(%s)', [System.Copy(ClassName, 2, MaxInt),
    HeaderListRepr(FHeaders)]);
end;

{ the headers as they are sent, with the empty line at the end }
function THeaders.AsString: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FHeaders) do
    Result := Result + Format('%s: %s', [FHeaders[I].Name,
      FHeaders[I].Value]) + #13#10;
  Result := Result + #13#10;
end;

{ the wire has one byte per character }
function THeaders.AsBytes: RawByteString;
begin
  Result := StrOf(CodecEncodeText(AsString, 'iso-8859-1', 'strict'));
end;

{ adds the header only when the name is missing }
function THeaders.SetDefault(const Name, Value: string): string;
var
  I: Integer;
begin
  if TryGet(Name, Result) then
    Exit;
  I := Length(FHeaders);
  SetLength(FHeaders, I + 1);
  FHeaders[I].Name := ConvertStringType(Name, True);
  FHeaders[I].Value := ConvertStringType(Value, False);
  Result := Value;
end;

{ add_header: a value and parameters, joined with semicolons }
procedure THeaders.AddHeader(const Name: string; HasValue: Boolean;
  const Value: string; const ParamNames, ParamValues: array of string;
  const ParamHas: array of Boolean);
var
  Parts: TStringArray;
  K, V: string;
  I: Integer;
begin
  Parts := nil;
  if HasValue then
  begin
    V := ConvertStringType(Value, False);
    Parts := System.Concat(Parts, [V]);
  end;
  { a name in Python can't have a dash, so an underscore stands for it }
  for I := 0 to High(ParamNames) do
  begin
    K := ConvertStringType(ParamNames[I], True);
    { a parameter without a value is only its name }
    if not ParamHas[I] then
      Parts := System.Concat(Parts, [StringReplace(K, '_', '-',
        [rfReplaceAll])])
    else
    begin
      V := ConvertStringType(ParamValues[I], False);
      Parts := System.Concat(Parts, [FormatParam(StringReplace(K, '_', '-',
        [rfReplaceAll]), True, V)]);
    end;
  end;
  K := ConvertStringType(Name, True);
  I := Length(FHeaders);
  SetLength(FHeaders, I + 1);
  FHeaders[I].Name := K;
  FHeaders[I].Value := JoinStr('; ', Parts);
end;

procedure THeaders.AddHeader(const Name, Value: string);
begin
  AddHeader(Name, True, Value, [], [], []);
end;

{ ---- handlers.py ---- }

{ the names are English in every locale }
const
  WeekdayName: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MonthName: array[1..12] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');

{ format_date_time: the date for the Date header }
function FormatDateTime(Timestamp: Double): string;
var
  T, Days, Secs, Z, Era, Doe, Yoe, Doy, Mp, Y, M, D, Wd: Int64;
begin
  { time.gmtime(timestamp): the seconds rounded toward minus infinity }
  T := Trunc(Timestamp);
  if T > Timestamp then
    Dec(T);
  Days := T div 86400;
  Secs := T mod 86400;
  if Secs < 0 then
  begin
    Inc(Secs, 86400);
    Dec(Days);
  end;
  { the civil date of a day count }
  { count from 1 March of the year 0, so that a leap day is the last one }
  Z := Days + 719468;
  { an era is 400 years, always of 146097 days }
  if Z >= 0 then
    Era := Z div 146097
  else
    Era := (Z - 146096) div 146097;
  Doe := Z - Era * 146097;
  { the year of the era and the day of the year from the day of the era }
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Y := Yoe + Era * 400;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  { months of 30 and 31 days in a pattern that repeats after 5 months }
  Mp := (5 * Doy + 2) div 153;
  D := Doy - (153 * Mp + 2) div 5 + 1;
  { March is 0 here; January and February belong to the next year }
  if Mp < 10 then
    M := Mp + 3
  else
    M := Mp - 9;
  if M <= 2 then
    Inc(Y);
  { 1970-01-01 was a Thursday, 3 with Monday 0 }
  Wd := (Days + 3) mod 7;
  if Wd < 0 then
    Inc(Wd, 7);
  Result := Format('%s, %.2d %3s %4d %.2d:%.2d:%.2d GMT', [WeekdayName[Wd],
    D, MonthName[M], Y, Secs div 3600, Secs div 60 mod 60, Secs mod 60]);
end;

{ is_request and the prefixes below: the variables with parts of the }
function IsRequest(const K: string): Boolean;
{ request in them, which hold bytes rather than text }
begin
  Result := (K = 'SCRIPT_NAME') or (K = 'PATH_INFO') or
    (K = 'QUERY_STRING') or (K = 'REQUEST_METHOD') or (K = 'AUTH_TYPE') or
    (K = 'CONTENT_TYPE') or (K = 'CONTENT_LENGTH') or (K = 'HTTPS') or
    (K = 'REMOTE_USER') or (K = 'REMOTE_IDENT');
end;

function NeedsTranscode(const K: string): Boolean;
begin
  Result := IsRequest(K) or StartsWith(K, 'HTTP_') or
    { a server that redirects puts REDIRECT_ before the old names }
    StartsWith(K, 'SSL_') or (StartsWith(K, 'REDIRECT_') and
    NeedsTranscode(System.Copy(K, 10, MaxInt)));
end;

{ read_environ: the environment with those variables as latin-1 text }
function ReadEnviron: TWsgiEnviron;
var
  Keys, Values: TStringArray;
  I: Integer;
  K, V: string;
  {$IFDEF WINDOWS}
  Software: string;
  {$ENDIF}
begin
  { sys.getfilesystemencoding() is UTF-8, and the strings of Os hold its
    bytes: v.encode(enc, esc).decode('iso-8859-1') is their latin-1
    text }
  Result := TWsgiEnviron.Create;
  OsEnviron.Copy(Keys, Values);
  for I := 0 to High(Keys) do
  begin
    K := Keys[I];
    V := Values[I];
    if NeedsTranscode(K) then
    begin
      {$IFDEF WINDOWS}
      { On win32, the os.environ is natively Unicode. Different servers
        decode the request bytes using different encodings. }
      Software := LowerS(OsEnviron.Get('SERVER_SOFTWARE', ''));
      { On IIS, the HTTP request will be decoded as UTF-8 as long as the
        input is a valid UTF-8 sequence. Otherwise it is decoded using
        the system code page (mbcs), with no way to detect this has
        happened. Because UTF-8 is the more likely encoding, and mbcs is
        inherently unreliable (an mbcs string that happens to be valid
        UTF-8 will not be decoded as mbcs) always recreate the original
        bytes as UTF-8. }
      if StartsWith(Software, 'microsoft-iis/') then
        V := Latin1Text(V)
      { Apache mod_cgi writes bytes-as-unicode (as if ISO-8859-1)
        direct to the Unicode environ. No modification needed. }
      else if StartsWith(Software, 'apache/') then
      { Python 3's http.server.CGIHTTPRequestHandler decodes using the
        urllib.unquote default of UTF-8, amongst other issues. }
      else if StartsWith(Software, 'simplehttp/') and
        (Pos('python/3', Software) > 0) then
        V := Latin1Text(V)
      { For other servers, guess that they have written bytes to the
        environ using stdio byte-oriented interfaces, ending up with the
        system code page. }
      else
        V := Latin1Text(V);
      {$ELSE}
      { Recover bytes from unicode environ, using surrogate escapes where
        available (Python 3.1+). }
      V := Latin1Text(V);
      {$ENDIF}
    end;
    Result.SetStr(K, V);
  end;
end;

var
  { BaseHandler.os_environ = read_environ(), of the unit's start }
  ProcessEnviron: TWsgiEnviron;
  StdStreams: array[0..2] of TIOBase;
  StdLock: TRTLCriticalSection;

{ the environment as it was when the program began }
function BaseOsEnviron: TWsgiEnviron;
begin
  Result := ProcessEnviron;
end;

{ sys.stdin.buffer and the others: made at the first use, then shared }
function SysStdinBuffer: TBinaryIOBase;
begin
  EnterCriticalSection(StdLock);
  try
    { without closing the descriptor, for it belongs to the program }
    if StdStreams[0] = nil then
      StdStreams[0] := IoOpenFd(StdInputHandle, 'rb', -1, '', '',
        NewlineNone, False);
    Result := TBinaryIOBase(StdStreams[0]);
  finally
    LeaveCriticalSection(StdLock);
  end;
end;

function SysStdoutBuffer: TBinaryIOBase;
begin
  EnterCriticalSection(StdLock);
  try
    if StdStreams[1] = nil then
      StdStreams[1] := IoOpenFd(StdOutputHandle, 'wb', -1, '', '',
        NewlineNone, False);
    Result := TBinaryIOBase(StdStreams[1]);
  finally
    LeaveCriticalSection(StdLock);
  end;
end;

function SysStderr: TTextIOBase;
begin
  EnterCriticalSection(StdLock);
  try
    if StdStreams[2] = nil then
      { not buffered, and a character that can't be written is escaped }
      StdStreams[2] := TTextIOWrapper.Create(TBinaryIOBase(IoOpenFd(
        StdErrorHandle, 'wb', 0, '', '', NewlineNone, False)), 'utf-8',
        'backslashreplace', NewlineNone, True);
    Result := TTextIOBase(StdStreams[2]);
  finally
    LeaveCriticalSection(StdLock);
  end;
end;

{ the application gets the same method for each request }
constructor TBaseHandler.Create;
begin
  inherited Create;
  InitAttributes;
  FStartResponse := @StartResponse;
end;

destructor TBaseHandler.Destroy;
begin
  FreeAndNil(FResult);
  FreeAndNil(FHeaders);
  FreeAndNil(FEnviron);
  inherited Destroy;
end;

procedure TBaseHandler.InitAttributes;
begin
  { Configuration parameters; can override per-subclass or per-instance }
  SetLength(WsgiVersion, 2);
  WsgiVersion[0] := 1;
  WsgiVersion[1] := 0;
  WsgiMultithread := True;
  WsgiMultiprocess := True;
  WsgiRunOnce := False;

  OriginServer := True;   { We are transmitting direct to client }
  HttpVersion := '1.0';   { Version that should be used for response }
  ServerSoftware := '';   { String name of server software, if any }

  { os_environ is used to supply configuration from the OS environment:
    by default it's a copy of 'os.environ' as of import time, but you can
    override this in e.g. your __init__ method. }
  OsEnviron := ProcessEnviron;

  { Collaborator classes }
  WsgiFileWrapper := TFileWrapper;   { set to None to disable }
  HeadersClass := THeaders;          { must be a Headers-like class }

  { Error handling (also per-subclass or per-instance) }
  TracebackLimit := -1;  { Print entire traceback to self.get_stderr() }
  ErrorStatus := '500 Internal Server Error';
  SetLength(ErrorHeaders, 1);
  ErrorHeaders[0] := WsgiHeader('Content-Type', 'text/plain');
  ErrorBody := 'A server error occurred.  Please contact the administrator.';
end;

procedure TBaseHandler.Run(Application: TWsgiApp);
begin
  try
    SetupEnviron;
    FreeAndNil(FResult);
    FResult := Application(FEnviron, FStartResponse);
    FinishResponse;
  { a client that went away is no error to report }
  except
    on E: EPyConnectionAbortedError do
      { We expect the client to close the connection abruptly from time
        to time. }
      Exit;
    on E: EPyBrokenPipeError do
      Exit;
    on E: EPyConnectionResetError do
      Exit;
    on E: Exception do
      try
        HandleError;
      except
        { If we get an error handling an error, just give up already! }
        Close;
        raise;  { ...and let the actual server figure it out. }
      end;
  end;
end;

{ the environment of one request: the system's, the request's and WSGI's }
procedure TBaseHandler.SetupEnviron;
var
  Env: TWsgiEnviron;
  V: TWsgiValue;
begin
  FreeAndNil(FEnviron);
  if OsEnviron <> nil then
    Env := OsEnviron.Copy
  else
    Env := TWsgiEnviron.Create;
  FEnviron := Env;
  { the descendant adds the variables of the request }
  AddCgiVars;

  Env.SetObject('wsgi.input', GetStdin);
  Env.SetObject('wsgi.errors', GetStderr);
  Env.SetTuple('wsgi.version', WsgiVersion);
  Env.SetBool('wsgi.run_once', WsgiRunOnce);
  Env.SetStr('wsgi.url_scheme', GetScheme);
  Env.SetBool('wsgi.multithread', WsgiMultithread);
  Env.SetBool('wsgi.multiprocess', WsgiMultiprocess);

  if WsgiFileWrapper <> nil then
    Env.SetClass('wsgi.file_wrapper', WsgiFileWrapper);

  { the name of the server, unless the request has one }
  if OriginServer and (ServerSoftware <> '') then
  begin
    V := WsgiStr(ServerSoftware);
    Env.SetDefault('SERVER_SOFTWARE', V);
  end;
end;

{ sends all that the application returned }
procedure TBaseHandler.FinishResponse;
var
  Data: RawByteString;
begin
  try
    { a file may go out by a faster way, if the descendant has one }
    if not ResultIsFile or not Sendfile then
    begin
      while FResult.Next(Data) do
        Write(Data);
      FinishContent;
    end;
  except
    { Call close() on the iterable returned by the WSGI application in
      case of an exception. }
    if (FResult <> nil) and FResult.HasClose then
      FResult.Close;
    raise;
  end;
  { We only call close() when no exception is raised, because it will
    set status, result, headers, and environ fields to None. See
    bpo-29183 for more details. }
  Close;
end;

function TBaseHandler.GetScheme: string;
begin
  Result := GuessScheme(FEnviron);
end;

{ the length is known in advance only for a single block of data }
procedure TBaseHandler.SetContentLength;
var
  Blocks: Integer;
begin
  { len(None) is a TypeError: write() before the result }
  if (FResult <> nil) and FResult.TryLen(Blocks) then
    if Blocks = 1 then
    begin
      { the first block is the whole body then }
      FHeaders.SetItem('Content-Length', IntToStr(FBytesSent));
      Exit;
    end;
  { XXX Try for chunked encoding if origin server and client is 1.1 }
end;

procedure TBaseHandler.CleanupHeaders;
begin
  if not FHeaders.Contains('Content-Length') then
    SetContentLength;
end;

{ start_response, which the application calls before its first data }
function TBaseHandler.StartResponse(const Status: string;
  const Headers: TWsgiHeaderList; ExcInfo: Exception): TWsgiWrite;
var
  I: Integer;
begin
  { with an exception the headers may be replaced, if not yet sent }
  if ExcInfo <> nil then
  begin
    if FHeadersSent then
    begin
      { raise: the exception being handled }
      if ExceptObject <> nil then
        raise Exception(AcquireExceptionObject);
      raise EPyRuntimeError.Create('No active exception to reraise');
    end;
  end
  { without one a second call is a mistake of the application }
  else if FHeaders <> nil then
    raise EPyAssertionError.Create('Headers already set!');

  FStatus := Status;
  FreeAndNil(FHeaders);
  FHeaders := HeadersClass.Create(Headers);
  { checked after the assignment, as in Python }
  ValidateStatus(Status);

  for I := 0 to High(Headers) do
    if IsHopByHop(Headers[I].Name) then
      raise EPyAssertionError.Create(Format(
        'Hop-by-hop header, ''%s: %s'', not allowed', [Headers[I].Name,
        Headers[I].Value]));

  { the old way to send data, which some applications use }
  Result := @Write;
end;

{ three digits, a blank and the reason }
procedure TBaseHandler.ValidateStatus(const Status: string);
begin
  if StrLen(Status) < 4 then
    raise EPyAssertionError.Create('Status must be at least 4 characters');
  if not ((Status[1] in ['0'..'9']) and (Status[2] in ['0'..'9']) and
    (Status[3] in ['0'..'9'])) then
    raise EPyAssertionError.Create(
      'Status message must begin w/3-digit code');
  if Status[4] <> ' ' then
    raise EPyAssertionError.Create(
      'Status message must have a space after code');
end;

{ text to bytes with one byte per character }
function Latin1Bytes(const S: string): RawByteString;
begin
  Result := StrOf(CodecEncodeText(S, 'iso-8859-1', 'strict'));
end;

{ the lines before the headers }
procedure TBaseHandler.SendPreamble;
var
  Now: Double;
begin
  { a server that talks to the client itself sends the status line }
  if OriginServer then
  { HTTP/0.9 had neither status nor headers }
  begin
    if ClientIsModern then
    begin
      DoWrite(Latin1Bytes(Format('HTTP/%s %s'#13#10, [HttpVersion,
        FStatus])));
      if not FHeaders.Contains('Date') then
      begin
        { days since 1970 in seconds, taken from local time to UTC }
        Now := (SysUtils.Now - EncodeDate(1970, 1, 1)) * 86400 -
          GetLocalTimeOffset * 60;
        DoWrite(Latin1Bytes(Format('Date: %s'#13#10,
          [FormatDateTime(Now)])));
      end;
      if (ServerSoftware <> '') and not FHeaders.Contains('Server') then
        DoWrite(Latin1Bytes(Format('Server: %s'#13#10, [ServerSoftware])));
    end;
  end
  { behind another server the status goes as a header, as CGI wants it }
  else
    DoWrite(Latin1Bytes(Format('Status: %s'#13#10, [FStatus])));
end;

{ the write callable; also used for each block of the result }
procedure TBaseHandler.Write(const Data: RawByteString);
begin
  if FStatus = '' then
    raise EPyAssertionError.Create('write() before start_response()')
  else if not FHeadersSent then
  begin
    { Before the first output, send the stored headers }
    FBytesSent := Length(Data);  { make sure we know content-length }
    SendHeaders;
  end
  else
    Inc(FBytesSent, Length(Data));

  { XXX check Content-Length and truncate if too many bytes written? }
  DoWrite(Data);
  DoFlush;
end;

{ no faster way here; a descendant can do it and return True }
function TBaseHandler.Sendfile: Boolean;
begin
  Result := False;
end;

{ the end of the body: send the headers if there was no body at all }
procedure TBaseHandler.FinishContent;
begin
  if not FHeadersSent then
  begin
    { Only zero Content-Length if not set by the application (so that
      HEAD requests can be satisfied properly, see #3839) }
    FHeaders.SetDefault('Content-Length', '0');
    SendHeaders;
  end;
  { else: XXX check if content-length was too short? }
end;

{ closes the result and makes the handler fit for the next request }
procedure TBaseHandler.Close;
begin
  try
    if (FResult <> nil) and FResult.HasClose then
      FResult.Close;
  finally
    FreeAndNil(FResult);
    FreeAndNil(FHeaders);
    FStatus := '';
    FreeAndNil(FEnviron);
    FBytesSent := 0;
    FHeadersSent := False;
  end;
end;

{ the headers go out once, before the first data }
procedure TBaseHandler.SendHeaders;
begin
  CleanupHeaders;
  FHeadersSent := True;
  if not OriginServer or ClientIsModern then
  begin
    SendPreamble;
    DoWrite(FHeaders.AsBytes);
  end;
end;

{ whether the application returned the file wrapper }
function TBaseHandler.ResultIsFile: Boolean;
begin
  Result := (WsgiFileWrapper <> nil) and (FResult <> nil) and
    FResult.InheritsFrom(WsgiFileWrapper);
end;

{ anything newer than HTTP/0.9 }
function TBaseHandler.ClientIsModern: Boolean;
begin
  Result := UpperS(FEnviron.Str('SERVER_PROTOCOL')) <> 'HTTP/0.9';
end;

{ writes the traceback to the error stream }
procedure TBaseHandler.LogException(E: Exception);
var
  Stderr: TTextIOBase;
  Limit: Integer;
  Exc: TExcValue;
begin
  Stderr := GetStderr;
  Limit := TracebackLimit;
  { -1 stands for None, which is no limit }
  if Limit = -1 then
    Limit := NoLimit;
  Exc := ExcValueOf(E);
  try
    { the errors of Codecs: ECodecsUnicodeEncodeError is
      UnicodeEncodeError }
    if StartsWith(Exc.TypeName, 'ECodecs') then
      Exc.TypeName := System.Copy(Exc.TypeName, 8, MaxInt);
    PrintException(Exc, Limit, Stderr);
  finally
    Exc.Free;
  end;
  Stderr.Flush;
end;

{ logs the error, and shows an error page while that is still possible }
procedure TBaseHandler.HandleError;
begin
  LogException(Exception(ExceptObject));
  if not FHeadersSent then
  begin
    FreeAndNil(FResult);
    FResult := ErrorOutput(FEnviron, FStartResponse);
    FinishResponse;
  end;
  { XXX else: attempt advanced recovery techniques for HTML or text? }
end;

{ the page: a general text, so that no details get out }
function TBaseHandler.ErrorOutput(AEnviron: TWsgiEnviron;
  AStartResponse: TWsgiStartResponse): TWsgiIterable;
begin
  AStartResponse(ErrorStatus, System.Copy(ErrorHeaders),
    Exception(ExceptObject));
  Result := TWsgiList.Create([ErrorBody]);
end;

{ the abstract methods; a descendant must have them }
procedure TBaseHandler.DoWrite(const Data: RawByteString);
begin
  raise EPyNotImplementedError.Create('');
end;

procedure TBaseHandler.DoFlush;
begin
  raise EPyNotImplementedError.Create('');
end;

function TBaseHandler.GetStdin: TBinaryIOBase;
begin
  Result := nil;
  raise EPyNotImplementedError.Create('');
end;

function TBaseHandler.GetStderr: TTextIOBase;
begin
  Result := nil;
  raise EPyNotImplementedError.Create('');
end;

procedure TBaseHandler.AddCgiVars;
begin
  raise EPyNotImplementedError.Create('');
end;

{ a handler with fixed streams and a fixed environment }
constructor TSimpleHandler.Create(AStdin, AStdout: TBinaryIOBase;
  AStderr: TTextIOBase; AEnviron: TWsgiEnviron; Multithread,
  Multiprocess: Boolean);
begin
  inherited Create;
  FStdin := AStdin;
  FStdout := AStdout;
  FStderr := AStderr;
  FBaseEnv := AEnviron;
  WsgiMultithread := Multithread;
  WsgiMultiprocess := Multiprocess;
end;

function TSimpleHandler.GetStdin: TBinaryIOBase;
begin
  Result := FStdin;
end;

function TSimpleHandler.GetStderr: TTextIOBase;
begin
  Result := FStderr;
end;

{ the variables of the request come from the caller }
procedure TSimpleHandler.AddCgiVars;
begin
  FEnviron.Update(FBaseEnv);
end;

{ all of the data must go out, in several steps if need be }
procedure TSimpleHandler.DoWrite(const Data: RawByteString);
var
  N: SizeInt;
  Rest: RawByteString;
begin
  { less than 0 means that the stream does not tell }
  N := FStdout.WriteStr(Data);
  if (N < 0) or (N = Length(Data)) then
    Exit;
  Warnings.Warn('SimpleHandler.stdout.write() should not do partial writes',
    EDeprecationWarning);
  Rest := System.Copy(Data, N + 1, MaxInt);
  while Rest <> '' do
  begin
    N := FStdout.WriteStr(Rest);
    Rest := System.Copy(Rest, N + 1, MaxInt);
  end;
end;

procedure TSimpleHandler.DoFlush;
begin
  FStdout.Flush;
end;

{ for CGI another server sends the status line }
procedure TBaseCGIHandler.InitAttributes;
begin
  inherited InitAttributes;
  OriginServer := False;
end;

procedure TCGIHandler.InitAttributes;
begin
  inherited InitAttributes;
  WsgiRunOnce := True;
  { Do not allow os.environ to leak between requests in Google App
    Engine and other multi-run CGI use cases. This is not easily testable.
    See http://bugs.python.org/issue7250 }
  FEmptyEnv := TWsgiEnviron.Create;
  OsEnviron := FEmptyEnv;
end;

{ a CGI program: the request is in the environment and standard input }
constructor TCGIHandler.Create;
begin
  { before the inherited constructor, which stores the reference }
  FOwnEnv := ReadEnviron;
  inherited Create(SysStdinBuffer, SysStdoutBuffer, SysStderr, FOwnEnv,
    False, True);
end;

destructor TCGIHandler.Destroy;
begin
  { the handler first, for it refers to both }
  inherited Destroy;
  FOwnEnv.Free;
  FEmptyEnv.Free;
end;

procedure TIISCGIHandler.InitAttributes;
begin
  inherited InitAttributes;
  WsgiRunOnce := True;
  FEmptyEnv := TWsgiEnviron.Create;
  OsEnviron := FEmptyEnv;
end;

{ IIS repeats the script's name in PATH_INFO: take it out }
constructor TIISCGIHandler.Create;
var
  Path, Script: string;
begin
  FOwnEnv := ReadEnviron;
  Path := FOwnEnv.GetStr('PATH_INFO', '');
  Script := FOwnEnv.GetStr('SCRIPT_NAME', '');
  { the slashes make sure that whole names are compared }
  if StartsWith(Path + '/', Script + '/') then
    FOwnEnv.SetStr('PATH_INFO', System.Copy(Path, Length(Script) + 1,
      MaxInt));
  inherited Create(SysStdinBuffer, SysStdoutBuffer, SysStderr, FOwnEnv,
    False, True);
end;

destructor TIISCGIHandler.Destroy;
begin
  inherited Destroy;
  FOwnEnv.Free;
  FEmptyEnv.Free;
end;

{ ---- simple_server.py ---- }

{ here the compiler stands in the place of Python }
function SysVersion: string;
begin
  Result := 'FreePascal/' + {$I %FPCVERSION%};
end;

function SoftwareVersion: string;
begin
  Result := SERVER_VERSION + ' ' + SysVersion;
end;

procedure TServerHandler.InitAttributes;
begin
  inherited InitAttributes;
  ServerSoftware := SoftwareVersion;
end;

{ logs the request before the state is cleared }
procedure TServerHandler.Close;
var
  Code: string;
  P: Integer;
begin
  try
    { the code is the first word of the status }
    Code := FStatus;
    P := Pos(' ', Code);
    if P > 0 then
      Code := System.Copy(Code, 1, P - 1);
    RequestHandler.LogRequest(Code, IntToStr(FBytesSent));
  finally
    inherited Close;
  end;
end;

{ the server may use the environment until it has stopped }
destructor TWSGIServer.Destroy;
begin
  inherited Destroy;
  FBaseEnviron.Free;
end;

{ name and port are known only after the binding }
procedure TWSGIServer.ServerBind;
begin
  inherited ServerBind;
  SetupEnviron;
end;

{ what is the same in all requests to this server }
procedure TWSGIServer.SetupEnviron;
var
  Env: TWsgiEnviron;
begin
  { Set up base environment }
  FreeAndNil(FBaseEnviron);
  Env := TWsgiEnviron.Create;
  FBaseEnviron := Env;
  Env.SetStr('SERVER_NAME', ServerName);
  Env.SetStr('GATEWAY_INTERFACE', 'CGI/1.1');
  Env.SetStr('SERVER_PORT', IntToStr(ServerPort));
  Env.SetStr('REMOTE_HOST', '');
  Env.SetStr('CONTENT_LENGTH', '');
  Env.SetStr('SCRIPT_NAME', '');
end;

function TWSGIServer.GetApp: TWsgiApp;
begin
  Result := FApplication;
end;

procedure TWSGIServer.SetApp(Application: TWsgiApp);
begin
  FApplication := Application;
end;

{ the name for the Server header }
procedure TWSGIRequestHandler.InitAttributes;
begin
  inherited InitAttributes;
  ServerVersion := SERVER_VERSION;
end;

{ get_environ: the variables of this request }
function TWSGIRequestHandler.GetEnviron: TWsgiEnviron;
var
  Env: TWsgiEnviron;
  APath, Query, Host, K, V, Length_: string;
  P, I: Integer;
begin
  Env := TWSGIServer(Server).BaseEnviron.Copy;
  try
    Env.SetStr('SERVER_PROTOCOL', RequestVersion);
    Env.SetStr('SERVER_SOFTWARE', ServerVersion);
    Env.SetStr('REQUEST_METHOD', Command);
    { the query is what follows the first question mark }
    P := Pos('?', Path);
    if P > 0 then
    begin
      APath := System.Copy(Path, 1, P - 1);
      Query := System.Copy(Path, P + 1, MaxInt);
    end
    else
    begin
      APath := Path;
      Query := '';
    end;

    Env.SetStr('PATH_INFO', UnquoteLatin1(APath));
    Env.SetStr('QUERY_STRING', Query);

    { a name only when it was looked up and differs from the address }
    Host := AddressString;
    if Host <> ClientAddress.Host then
      Env.SetStr('REMOTE_HOST', Host);
    Env.SetStr('REMOTE_ADDR', ClientAddress.Host);

    if not Headers.TryGet('content-type', V) then
      { get_content_type() of a message without Content-Type }
      Env.SetStr('CONTENT_TYPE', 'text/plain')
    else
      Env.SetStr('CONTENT_TYPE', V);

    if Headers.TryGet('content-length', Length_) and (Length_ <> '') then
      Env.SetStr('CONTENT_LENGTH', Length_);

    { all other headers get HTTP_ in front, as in CGI }
    for I := 0 to Headers.Count - 1 do
    begin
      K := UpperS(StringReplace(Headers.NameAt(I), '-', '_',
        [rfReplaceAll]));
      V := Trim(Headers.ValueAt(I));
      if Env.Contains(K) then
        Continue;                    { skip content length, type,etc. }
      if Env.Contains('HTTP_' + K) then
        Env.SetStr('HTTP_' + K, Env.Str('HTTP_' + K) + ',' + V)
        { comma-separate multiple headers }
      else
        Env.SetStr('HTTP_' + K, V);
    end;
  except
    Env.Free;
    raise;
  { the caller frees the environment, except after an error }
  end;
  Result := Env;
end;

function TWSGIRequestHandler.GetStderr: TTextIOBase;
begin
  Result := SysStderr;
end;

{ one request per connection }
procedure TWSGIRequestHandler.Handle;
var
  Handler: TServerHandler;
  Env: TWsgiEnviron;
begin
  { Handle a single HTTP request }
  { one byte more than allowed, to notice a line that is too long }
  RawRequestLine := StrOf(RFile.ReadLine(65537));
  if Length(RawRequestLine) > 65536 then
  begin
    RequestLine := '';
    RequestVersion := '';
    Command := '';
    { "URI too long" }
    SendError(414);
    Exit;
  end;

  if not ParseRequest then  { An error code has been sent, just exit }
    Exit;

  Env := GetEnviron;
  Handler := TServerHandler.Create(RFile, WFile, GetStderr, Env, False);
  try
    Handler.RequestHandler := Self;  { backpointer for logging }
    Handler.Run(TWSGIServer(Server).GetApp);
  finally
    Handler.Free;
    Env.Free;
  end;
end;

{ demo_app: a greeting and the environment }
class function TWsgiDemo.DemoApp(Environ: TWsgiEnviron;
  StartResponse: TWsgiStartResponse): TWsgiIterable;
var
  Stdout: string;
  H: TStringArray;
  I: Integer;
begin
  Stdout := 'Hello world!'#10;
  Stdout := Stdout + #10;
  H := Environ.SortedKeys;
  for I := 0 to High(H) do
    Stdout := Stdout + H[I] + ' = ' + WsgiValueRepr(Environ.Item(H[I])) +
      #10;
  StartResponse('200 OK', [WsgiHeader('Content-Type',
    'text/plain; charset=utf-8')]);
  Result := TWsgiList.Create([Stdout]);
end;

{ make_server: a server on Host and Port that runs the application }
function MakeServer(const Host: string; Port: Integer; App: TWsgiApp;
  ServerClass: TWSGIServerClass;
  HandlerClass: TRequestHandlerClass): TWSGIServer;
begin
  if ServerClass = nil then
    ServerClass := TWSGIServer;
  if HandlerClass = nil then
    HandlerClass := TWSGIRequestHandler;
  Result := ServerClass.Create(Host, Port, HandlerClass);
  Result.SetApp(App);
end;

{ ---- validate.py ---- }

{ assert, but never switched off, as assert_ in Python }
procedure Assert_(Cond: Boolean; const Msg: string = '');
begin
  if not Cond then
    raise EPyAssertionError.Create(Msg);
end;

{ the wrappers pass everything on, but refuse what an application must }
constructor TInputWrapper.Create(WsgiInput: TBinaryIOBase);
{ not do }
begin
  inherited Create;
  FInput := WsgiInput;
end;

function TInputWrapper.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := FInput.Read(Size);
  Result := True;
end;

function TInputWrapper.ReadLine(Limit: Int64): TByteArray;
begin
  Result := FInput.ReadLine(Limit);
end;

function TInputWrapper.ReadLines(Hint: Int64): TBytesList;
begin
  Result := FInput.ReadLines(Hint);
end;

{ only the server may close the streams }
procedure TInputWrapper.Close;
begin
  Assert_(False, 'input.close() must not be called');
end;

constructor TErrorWrapper.Create(WsgiErrors: TTextIOBase);
begin
  inherited Create;
  FErrors := WsgiErrors;
end;

function TErrorWrapper.Write(const S: string): Int64;
begin
  Result := FErrors.Write(S);
end;

procedure TErrorWrapper.Flush;
begin
  FErrors.Flush;
end;

procedure TErrorWrapper.Close;
begin
  Assert_(False, 'errors.close() must not be called');
end;

constructor TWriteWrapper.Create(WsgiWriter: TWsgiWrite);
begin
  inherited Create;
  FWriter := WsgiWriter;
end;

{ a byte string is all that can be passed here }
procedure TWriteWrapper.Call(const S: RawByteString);
begin
  FWriter(S);
end;

{ CheckStartResponse points to the flag of the validator }
constructor TIteratorWrapper.Create(WsgiIterator: TWsgiIterable;
  CheckStartResponse: PBoolean);
begin
  inherited Create;
  FOriginal := WsgiIterator;
  FCheckStartResponse := CheckStartResponse;
  FChecking := CheckStartResponse <> nil;
end;

destructor TIteratorWrapper.Destroy;
begin
  { the application's result must be closed by the server }
  if not FClosed then
    SysStderr.Write('Iterator garbage collected without being closed');
  FOriginal.Free;
  inherited Destroy;
end;

function TIteratorWrapper.Next(out Data: RawByteString): Boolean;
begin
  Assert_(not FClosed, 'Iterator read after closed');
  Result := FOriginal.Next(Data);
  if not Result then
    Exit;
  { only once: start_response must be called before the first data }
  if FChecking then
  begin
    Assert_(FCheckStartResponse^, 'The application returns and we ' +
      'started iterating over its body, but start_response has not yet ' +
      'been called');
    FChecking := False;
  end;
end;

function TIteratorWrapper.HasClose: Boolean;
begin
  Result := True;
end;

procedure TIteratorWrapper.Close;
begin
  FClosed := True;
  if FOriginal.HasClose then
    FOriginal.Close;
end;

{ FKeep holds the wrappers until the validator goes }
constructor TWsgiValidator.Create(Application: TWsgiApp);
begin
  inherited Create;
  FApplication := Application;
  FKeep := TList.Create;
end;

destructor TWsgiValidator.Destroy;
var
  I: Integer;
begin
  for I := 0 to FKeep.Count - 1 do
    TObject(FKeep[I]).Free;
  FKeep.Free;
  inherited Destroy;
end;

{ checks the arguments, then calls the real start_response }
function TWsgiValidator.StartResponseWrapper(const Status: string;
  const Headers: TWsgiHeaderList; ExcInfo: Exception): TWsgiWrite;
var
  W: TWriteWrapper;
begin
  CheckStatus(Status);
  CheckHeaders(Headers);
  CheckContentType(Status, Headers);
  { check_exc_info(exc_info): an Exception or None }

  FStarted := True;
  W := TWriteWrapper.Create(FStartResponse(Status, Headers, ExcInfo));
  FKeep.Add(W);
  Result := @W.Call;
end;

{ checks what goes in, runs the application, checks what comes out }
function TWsgiValidator.LintApp(Environ: TWsgiEnviron;
  StartResponse: TWsgiStartResponse): TWsgiIterable;
var
  Iterator: TWsgiIterable;
  V: TWsgiValue;
  W: TObject;
begin
  CheckEnviron(Environ);

  { for the check in the iterator }
  FStarted := False;
  FStartResponse := StartResponse;

  { streams in the environment are replaced by the watching wrappers }
  V := Environ.Item('wsgi.input');
  W := TInputWrapper.Create(TBinaryIOBase(V.Obj));
  FKeep.Add(W);
  Environ.SetObject('wsgi.input', W);
  V := Environ.Item('wsgi.errors');
  W := TErrorWrapper.Create(TTextIOBase(V.Obj));
  FKeep.Add(W);
  Environ.SetObject('wsgi.errors', W);

  Iterator := FApplication(Environ, @StartResponseWrapper);
  Assert_(Iterator <> nil,
    'The application must return an iterator, if only an empty list');

  { check_iterator(iterator): a TWsgiIterable is never a str }

  Result := TIteratorWrapper.Create(Iterator, @FStarted);
end;

function Validator(Application: TWsgiApp): TWsgiValidator;
begin
  Result := TWsgiValidator.Create(Application);
end;

{ the text of type(value) for the messages }
function ValueTypeName(const V: TWsgiValue): string;
begin
  case V.Kind of
    wkStr: Result := '<class ''str''>';
    wkInt: Result := '<class ''int''>';
    wkBool: Result := '<class ''bool''>';
    wkTuple: Result := '<class ''tuple''>';
    wkClass: Result := '<class ''type''>';
  else
    if V.Obj = nil then
      Result := '<class ''NoneType''>'
    else if V.Obj is TIOBase then
      Result := '<class ''' + TIOBase(V.Obj).PyClass + '''>'
    else
      Result := '<class ''' + V.Obj.ClassName + '''>';
  end;
end;

{ check_environ: the variables that WSGI wants, and their types }
procedure CheckEnviron(Environ: TWsgiEnviron);
const
  Required: array[0..8] of string = ('REQUEST_METHOD', 'SERVER_NAME',
    'SERVER_PORT', 'wsgi.version', 'wsgi.input', 'wsgi.errors',
    'wsgi.multithread', 'wsgi.multiprocess', 'wsgi.run_once');
  Methods: array[0..7] of string = ('GET', 'HEAD', 'POST', 'OPTIONS',
    'PATCH', 'PUT', 'DELETE', 'TRACE');
var
  Key: string;
  I: Integer;
  V: TWsgiValue;
  Found: Boolean;
  N: Int64;
begin
  { these must be there }
  for Key in Required do
    Assert_(Environ.Contains(Key),
      Format('Environment missing required key: %s', [PythonReprStr(Key)]));

  { these two have no HTTP_ in front }
  for Key in ['HTTP_CONTENT_TYPE', 'HTTP_CONTENT_LENGTH'] do
    Assert_(not Environ.Contains(Key), Format(
      'Environment should not have the key: %s (use %s instead)',
      [Key, System.Copy(Key, 6, MaxInt)]));

  if not Environ.Contains('QUERY_STRING') then
    Warnings.Warn('QUERY_STRING is not in the WSGI environment; the cgi ' +
      'module will use sys.argv when this variable is missing, so ' +
      'application errors are more likely', EWSGIWarning);

  { all names without a dot are CGI variables, which must be texts }
  for I := 0 to Environ.Count - 1 do
  begin
    Key := Environ.KeyAt(I);
    if Pos('.', Key) > 0 then
      { Extension, we don't care about its type }
      Continue;
    V := Environ.ValueAt(I);
    Assert_(V.Kind = wkStr, Format(
      'Environmental variable %s is not a string: %s (value: %s)',
      [Key, ValueTypeName(V), WsgiValueRepr(V)]));
  end;

  V := Environ.Item('wsgi.version');
  Assert_(V.Kind = wkTuple, Format('wsgi.version should be a tuple (%s)',
    [WsgiValueRepr(V)]));
  V := Environ.Item('wsgi.url_scheme');
  Assert_((V.Kind = wkStr) and ((V.S = 'http') or (V.S = 'https')),
    Format('wsgi.url_scheme unknown: %s', [WsgiValueRepr(V)]));

  { check_input(environ['wsgi.input']), check_errors(environ['wsgi.errors']) }
  V := Environ.Item('wsgi.input');
  Assert_((V.Kind = wkObject) and (V.Obj is TBinaryIOBase), Format(
    'wsgi.input (%s) doesn''t have the attribute read', [WsgiValueRepr(V)]));
  V := Environ.Item('wsgi.errors');
  Assert_((V.Kind = wkObject) and (V.Obj is TTextIOBase), Format(
    'wsgi.errors (%s) doesn''t have the attribute flush',
    [WsgiValueRepr(V)]));

  { XXX should check environ['wsgi.multithread'], ...?
    environ['wsgi.multiprocess'], environ['wsgi.run_once'] }

  { an unknown method is allowed, but unusual }
  Key := Environ.Str('REQUEST_METHOD');
  Found := False;
  for I := 0 to High(Methods) do
    if Methods[I] = Key then
      Found := True;
  if not Found then
    Warnings.Warn(Format('Unknown REQUEST_METHOD: %s',
      [PythonReprStr(Key)]), EWSGIWarning);

  Assert_((Environ.GetStr('SCRIPT_NAME') = '') or
    StartsWith(Environ.Str('SCRIPT_NAME'), '/'), Format(
    'SCRIPT_NAME doesn''t start with /: %s',
    [PythonReprStr(Environ.GetStr('SCRIPT_NAME'))]));
  Assert_((Environ.GetStr('PATH_INFO') = '') or
    StartsWith(Environ.Str('PATH_INFO'), '/'), Format(
    'PATH_INFO doesn''t start with /: %s',
    [PythonReprStr(Environ.GetStr('PATH_INFO'))]));
  { int() of the text: blanks around it are allowed }
  if Environ.GetStr('CONTENT_LENGTH') <> '' then
  begin
    if not TryStrToInt64(Trim(Environ.Str('CONTENT_LENGTH')), N) then
      raise EPyValueError.Create(Format(
        'invalid literal for int() with base 10: %s',
        [PythonReprStr(Environ.Str('CONTENT_LENGTH'))]));
    Assert_(N >= 0, Format('Invalid CONTENT_LENGTH: %s',
      [PythonReprStr(Environ.Str('CONTENT_LENGTH'))]));
  end;

  { an empty SCRIPT_NAME needs a PATH_INFO }
  if Environ.GetStr('SCRIPT_NAME') = '' then
    Assert_(Environ.Contains('PATH_INFO'), 'One of SCRIPT_NAME or ' +
      'PATH_INFO are required (PATH_INFO should at least be ''/'' if ' +
      'SCRIPT_NAME is empty)');
  Assert_(not Environ.Contains('SCRIPT_NAME') or
    (Environ.Str('SCRIPT_NAME') <> '/'), 'SCRIPT_NAME cannot be ''/''; ' +
    'it should instead be '''', and PATH_INFO should be ''/''');
end;

{ the first word must be a number of three digits, 100 or more }
procedure CheckStatus(const Status: string);
var
  StatusCode: string;
  StatusInt, P: Integer;
  S: string;
begin
  { status.split(None, 1)[0] }
  S := TrimLeft(Status);
  P := 1;
  while (P <= Length(S)) and not (S[P] in [' ', #9, #10, #13, #11, #12]) do
    Inc(P);
  StatusCode := System.Copy(S, 1, P - 1);
  { checked here, as split gives an empty list }
  if S = '' then
    raise EPyIndexError.Create('list index out of range');
  Assert_(StrLen(StatusCode) = 3, Format(
    'Status codes must be three characters: %s',
    [PythonReprStr(StatusCode)]));
  { Pascal would read a dollar sign as the mark of a hex number }
  if not TryStrToInt(StatusCode, StatusInt) or (StatusCode[1] = '$') then
    raise EPyValueError.Create(Format(
      'invalid literal for int() with base 10: %s',
      [PythonReprStr(StatusCode)]));
  Assert_(StatusInt >= 100, Format('Status code is invalid: %d',
    [StatusInt]));
  { the rest is only a warning }
  if (StrLen(Status) < 4) or (Status[4] <> ' ') then
    Warnings.Warn(Format('The status string (%s) should be a three-digit ' +
      'integer followed by a single space and a status explanation',
      [PythonReprStr(Status)]), EWSGIWarning);
end;

{ letters, digits, dash and underscore, with a letter first }
function HeaderName(const Name: string): Boolean;
var
  I: Integer;
begin
  { header_re = re.compile(r'^[a-zA-Z][a-zA-Z0-9\-_]*$') }
  Result := (Name <> '') and (Name[1] in ['a'..'z', 'A'..'Z']);
  for I := 2 to Length(Name) do
    if not (Name[I] in ['a'..'z', 'A'..'Z', '0'..'9', '-', '_']) then
      Result := False;
end;

{ check_headers: names and values that no server should send }
procedure CheckHeaders(const Headers: TWsgiHeaderList);
var
  I, J: Integer;
  Name, Value: string;
begin
  for I := 0 to High(Headers) do
  begin
    Name := Headers[I].Name;
    Value := Headers[I].Value;
    Assert_(LowerS(Name) <> 'status', Format('The Status header cannot be ' +
      'used; it conflicts with CGI script, and HTTP status is not given ' +
      'through headers (value: %s).', [PythonReprStr(Value)]));
    Assert_((Pos(#10, Name) = 0) and (Pos(':', Name) = 0), Format(
      'Header names may not contain '':'' or ''\n'': %s',
      [PythonReprStr(Name)]));
    Assert_(HeaderName(Name), Format('Bad header name: %s',
      [PythonReprStr(Name)]));
    Assert_(not EndsWith(Name, '-') and not EndsWith(Name, '_'), Format(
      'Names may not end in ''-'' or ''_'': %s', [PythonReprStr(Name)]));
    { bad_header_value_re = re.compile(r'[\000-\037]') }
    for J := 1 to Length(Value) do
      if Value[J] < #32 then
        Assert_(False, Format('Bad header value: %s (bad char: %s)',
          [PythonReprStr(Value), PythonReprStr(Value[J])]));
  end;
end;

{ a type must be given, except where there is no body }
procedure CheckContentType(const Status: string;
  const Headers: TWsgiHeaderList);
var
  Code, I, P: Integer;
  S: string;
begin
  { the code again; CheckStatus has made sure that it is a number }
  S := TrimLeft(Status);
  P := 1;
  while (P <= Length(S)) and not (S[P] in [' ', #9, #10, #13, #11, #12]) do
    Inc(P);
  Code := StrToInt(System.Copy(S, 1, P - 1));
  { NO_MESSAGE_BODY = (204, 304) }
  for I := 0 to High(Headers) do
    if LowerS(Headers[I].Name) = 'content-type' then
    begin
      if (Code <> 204) and (Code <> 304) then
        Exit;
      Assert_(False, Format('Content-Type header found in a %d response, ' +
        'which must not return content.', [Code]));
    end;
  { no Content-Type was found }
  if (Code <> 204) and (Code <> 304) then
    Assert_(False, Format('No Content-Type header found in headers (%s)',
      [HeaderListRepr(Headers)]));
end;

var
  K: Integer;

initialization
  InitCriticalSection(StdLock);
  TestingStreams := TList.Create;
  ProcessEnviron := ReadEnviron;
finalization
  for K := 0 to TestingStreams.Count - 1 do
    TObject(TestingStreams[K]).Free;
  TestingStreams.Free;
  ProcessEnviron.Free;
  for K := 0 to 2 do
    StdStreams[K].Free;
  DoneCriticalSection(StdLock);
end.
