unit HttpServer;

{ HttpServer - Free Pascal port of Python's http.server.

  Translated from CPython 3.12 Lib/http/server.py: HTTPServer,
  ThreadingHTTPServer, BaseHTTPRequestHandler, SimpleHTTPRequestHandler and
  CGIHTTPRequestHandler (deprecated in Python, and gone in 3.13), over the
  servers and handlers of SocketServer and the header parser of HttpClient.
  With them is what they use of email.utils: parsedate_to_datetime
  (_parsedate_tz of email/_parseaddr.py) and formatdate(usegmt=True).

  Adaptations:
  - Text is UTF-8. The request line and the headers are decoded from
    ISO-8859-1 as in Python, so a byte 0xE9 of a path is the character
    U+00E9; what goes out is encoded to ISO-8859-1 again, and a character
    beyond it raises UnicodeEncodeError, as there.
  - do_GET and the other methods of a command are published methods of a
    subclass, found by MethodAddress for getattr(); the name must match
    exactly, so 'get' does not find do_GET, as in Python.
  - The class attributes (server_version, sys_version, protocol_version,
    error_message_format, error_content_type, default_request_version,
    index_pages, extensions_map) are properties, which a subclass sets in
    InitAttributes. sys_version names Free Pascal, not a Python, and the
    MessageClass attribute is not there: the headers are always a
    THTTPMessage.
  - Where Python passes None for the message or the explanation of
    send_error, send_response and send_response_only, the overload without
    it is called; send_error is the virtual SendErrorEx. log_message,
    log_error and log_request take the message already formatted; what
    log_message writes to sys.stderr goes to the virtual WriteError.
  - end_headers without a buffer raises AttributeError naming the class
    without its T.
  - SimpleHTTPRequestHandler takes its directory from the property
    Directory, which a subclass sets in InitAttributes (Python passes it to
    the constructor); '' is os.getcwd().
  - translate_path decodes %-escapes as UTF-8 and, if they are not, with
    replacement characters; Python's surrogatepass also turns the UTF-8 of a
    lone surrogate into that surrogate, which UTF-8 text cannot hold. The
    names of a listing are the bytes the system gives, so a name that is not
    UTF-8 is quoted byte by byte, where Python quotes its surrogateescape
    characters (as UTF-8 of surrogates, with surrogatepass).
  - _parsedate_tz turns an int beyond 64 bits into a failure; Python goes
    on, and then datetime() fails with OverflowError, which send_head
    catches all the same.
  - On Windows send_head stats the file by its name, not by the fd of the
    open file: an fd of PyIO is a Win32 handle there, which the fstat() of
    Os does not take.
  - TCGIHTTPRequestHandler forks where Python does, with everything that the
    script needs made ready before the fork, because another thread may hold
    the lock of the heap. HaveFork, which a subclass clears in
    InitAttributes, is False on Windows, where a script runs through
    Subprocess.
  - The variables for a script are kept apart from the environment of the
    server; Python also changes the one of the process (not os.environ).
  - Without a fork, a script whose name ends in .py runs with
    PythonExecutable, for sys.executable: 'python', to be found on the PATH,
    as this program is not a Python itself.
  - The command line "python -m http.server" is HttpServerMain. Its parts
    are HttpServerOptions, which reads the arguments, and TCommandServer,
    the DualStackServer of the module with test() as its method
    ServeUntilInterrupt. Ctrl-C comes through the Signal unit, looked at
    between two requests and at least twice a second. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, SocketX, SocketServer,
  HttpClient;

const
  HttpServerVersion = '0.6';

  DEFAULT_ERROR_MESSAGE =
    '<!DOCTYPE HTML>'#10 +
    '<html lang="en">'#10 +
    '    <head>'#10 +
    '        <meta charset="utf-8">'#10 +
    '        <title>Error response</title>'#10 +
    '    </head>'#10 +
    '    <body>'#10 +
    '        <h1>Error response</h1>'#10 +
    '        <p>Error code: %(code)d</p>'#10 +
    '        <p>Message: %(message)s.</p>'#10 +
    '        <p>Error code explanation: %(code)s - %(explain)s.</p>'#10 +
    '    </body>'#10 +
    '</html>'#10;

  DEFAULT_ERROR_CONTENT_TYPE = 'text/html;charset=utf-8';

type
  { HTTPServer }
  THTTPServer = class(TTCPServer)
  private
    FServerName: string;
    FServerPort: Integer;
  protected
    procedure InitAttributes; override;
  public
    { Override server_bind to store the server name. }
    procedure ServerBind; override;
    property ServerName: string read FServerName;
    property ServerPort: Integer read FServerPort;
  end;

  { ThreadingHTTPServer }
  TThreadingHTTPServer = class(THTTPServer)
  protected
    procedure InitAttributes; override;
    class function Concurrency: TServerConcurrency; override;
  end;

  {$M+}
  { BaseHTTPRequestHandler }
  TBaseHTTPRequestHandler = class(TStreamRequestHandler)
  private
    FCommand, FPath, FRequestVersion, FRequestLine: string;
    FRawRequestLine: RawByteString;
    FHeaders: THTTPMessage;
    FCloseConnection: Boolean;
    FHeadersBuffer: array of RawByteString;
    FHasHeadersBuffer: Boolean;
    FServerVersion, FSysVersion: string;
    FErrorMessageFormat, FErrorContentType: string;
    FDefaultRequestVersion, FProtocolVersion: string;
    procedure AddHeaderLine(const Line: string);
    procedure DoSendResponseOnly(Code: Integer; HasMessage: Boolean;
      const Message: string);
  protected
    procedure InitAttributes; override;
    { sys.stderr.write(Text), for log_message }
    procedure WriteError(const Text: string); virtual;
  public
    destructor Destroy; override;
    { Parse a request (internal). The request should be stored in
      RawRequestLine; the results are in Command, Path, RequestVersion and
      Headers. Return True for success, False for failure; on failure, any
      relevant error response has already been sent back. }
    function ParseRequest: Boolean; virtual;
    { Decide what to do with an "Expect: 100-continue" header: either
      return True (possibly after sending a 100 Continue response) or send
      an error response and return False. }
    function HandleExpect100: Boolean; virtual;
    { Handle a single HTTP request. }
    procedure HandleOneRequest; virtual;
    { Handle multiple requests if necessary. }
    procedure Handle; override;
    { Send and log an error reply. }
    procedure SendError(Code: Integer); overload;
    procedure SendError(Code: Integer; const Message: string); overload;
    procedure SendError(Code: Integer; const Message, Explain: string);
      overload;
    { send_error(code, message, explain), None where Has... is False }
    procedure SendErrorEx(Code: Integer; HasMessage: Boolean;
      const Message: string; HasExplain: Boolean;
      const Explain: string); virtual;
    { Add the response header to the headers buffer and log the response
      code; also send the Server and Date headers. }
    procedure SendResponse(Code: Integer); overload;
    procedure SendResponse(Code: Integer; const Message: string); overload;
    { Send the response header only. }
    procedure SendResponseOnly(Code: Integer); overload;
    procedure SendResponseOnly(Code: Integer; const Message: string);
      overload;
    { Send a MIME header to the headers buffer. }
    procedure SendHeader(const Keyword, Value: string); overload; virtual;
    procedure SendHeader(const Keyword: string; Value: Int64); overload;
    { Send the blank line ending the MIME headers. }
    procedure EndHeaders; virtual;
    procedure FlushHeaders;
    { Log an accepted request. }
    procedure LogRequest(const Code: string = '-';
      const Size: string = '-'); overload; virtual;
    procedure LogRequest(Code: Integer; const Size: string = '-'); overload;
    procedure LogError(const Message: string); virtual;
    { the client address and the time, then the message with its control
      characters escaped }
    procedure LogMessage(const Message: string); virtual;
    function VersionString: string; virtual;
    { the current date and time formatted for a message header }
    function DateTimeString: string; overload;
    function DateTimeString(Timestamp: Double): string; overload; virtual;
    function LogDateTimeString: string; virtual;
    function AddressString: string; virtual;
    { responses[code]: the phrase and the description of HTTPStatus }
    class function Responses(Code: Integer;
      out ShortMsg, LongMsg: string): Boolean;
    { '' for None }
    property Command: string read FCommand write FCommand;
    property Path: string read FPath write FPath;
    property RequestVersion: string read FRequestVersion
      write FRequestVersion;
    property RequestLine: string read FRequestLine write FRequestLine;
    property RawRequestLine: RawByteString read FRawRequestLine
      write FRawRequestLine;
    { nil until the request has been parsed that far }
    property Headers: THTTPMessage read FHeaders;
    property CloseConnection: Boolean read FCloseConnection
      write FCloseConnection;
    property ServerVersion: string read FServerVersion write FServerVersion;
    property SysVersion: string read FSysVersion write FSysVersion;
    property ErrorMessageFormat: string read FErrorMessageFormat
      write FErrorMessageFormat;
    property ErrorContentType: string read FErrorContentType
      write FErrorContentType;
    property DefaultRequestVersion: string read FDefaultRequestVersion
      write FDefaultRequestVersion;
    property ProtocolVersion: string read FProtocolVersion
      write FProtocolVersion;
  end;
  {$M-}

  { SimpleHTTPRequestHandler: serves files from Directory and its
    subdirectories, with GET and HEAD }
  TSimpleHTTPRequestHandler = class(TBaseHTTPRequestHandler)
  private
    FDirectory: string;
    FIndexPages: TStringArray;
    FExtKeys, FExtValues: TStringArray;
  protected
    procedure InitAttributes; override;
  public
    procedure Setup; override;
    { Common code for GET and HEAD commands: sends the response code and
      MIME headers; the file (which the caller must free), or nil when the
      caller has nothing further to do }
    function SendHead: TBinaryIOBase; virtual;
    { a listing of the directory as a file, with the headers sent; nil
      after an error }
    function ListDirectory(const APath: string): TBinaryIOBase; virtual;
    { Translate a /-separated PATH to the local filename syntax. }
    function TranslatePath(const APath: string): string; virtual;
    { Copy all data between two file objects. }
    procedure CopyFile(Source, OutputFile: TBinaryIOBase); virtual;
    { Guess the type of a file from its extension. }
    function GuessType(const APath: string): string; virtual;
    { extensions_map }
    procedure SetExtension(const Ext, MimeType: string);
    function FindExtension(const Ext: string; out MimeType: string): Boolean;
    property Directory: string read FDirectory write FDirectory;
    property IndexPages: TStringArray read FIndexPages write FIndexPages;
  published
    procedure do_GET;
    procedure do_HEAD;
  end;

  { CGIHTTPRequestHandler: GET, HEAD and POST; GET and HEAD also run CGI
    scripts, and POST is only for them }
  TCGIHTTPRequestHandler = class(TSimpleHTTPRequestHandler)
  private
    FCgiDirectories: TStringArray;
    FCgiDir, FCgiRest: string;
    FHaveFork: Boolean;
    FPythonExecutable: string;
    procedure MakeEnviron(const ScriptName, Rest, Query: string;
      out Names, Values: TStringArray);
    {$IFDEF UNIX}
    procedure RunForked(const ScriptFile, Script, Query: string;
      const Names, Values: TStringArray);
    {$ENDIF}
    procedure RunSubprocess(const ScriptFile, Query: string;
      const Names, Values: TStringArray);
  protected
    procedure InitAttributes; override;
  public
    { Version of SendHead that supports CGI scripts }
    function SendHead: TBinaryIOBase; override;
    { Test whether Path corresponds to a CGI script, and set CgiDir and
      CgiRest (cgi_info) if so. EPyIndexError for a path that leads out of
      the root. }
    function IsCgi: Boolean; virtual;
    { Test whether the argument is an executable file. }
    function IsExecutable(const APath: string): Boolean; virtual;
    { Test whether the argument is a Python script. }
    function IsPython(const APath: string): Boolean; virtual;
    { Execute the CGI script of CgiDir and CgiRest. }
    procedure RunCgi; virtual;
    { where the scripts are: /cgi-bin and /htbin }
    property CgiDirectories: TStringArray read FCgiDirectories
      write FCgiDirectories;
    property CgiDir: string read FCgiDir write FCgiDir;
    property CgiRest: string read FCgiRest write FCgiRest;
    property HaveFork: Boolean read FHaveFork write FHaveFork;
    property PythonExecutable: string read FPythonExecutable
      write FPythonExecutable;
  published
    procedure do_POST;
  end;

  { the command line }
  THTTPServerOptions = record
    { None and '' are the same for --bind }
    Bind, Directory, Protocol: string;
    Port: Integer;
    { SimpleHTTPRequestHandler, or CGIHTTPRequestHandler with --cgi }
    HandlerClass: TRequestHandlerClass;
  end;

  { the server of the command line, for IPv4 and IPv6 }
  TCommandServer = class(TThreadingHTTPServer)
  private
    FFamily: Integer;
    FDirectory, FProtocol: string;
  protected
    procedure InitAttributes; override;
    { print(Text) }
    procedure Print(const Text: string); virtual;
  public
    constructor Create(const Options: THTTPServerOptions);
    procedure ServerBind; override;
    procedure FinishRequest(Request: TServerRequest;
      const ClientAddress: TSockAddress); override;
    procedure ServiceActions; override;
    { test(): says where it is and serves until Ctrl-C or Shutdown }
    procedure ServeUntilInterrupt(const PollInterval: Double = 0.5);
  end;

{ the arguments of python -m http.server; EArgParseHelp for -h and
  EArgumentError for a mistake }
function HttpServerOptions(const Args: array of string): THTTPServerOptions;
{ the whole command, with the parameters of this program }
procedure HttpServerMain;

{ _url_collapse_path: takes the needless slashes and dots out of the path
  of a URL. EPyIndexError if there are too many '..'. }
function UrlCollapsePath(const APath: string): string;
{ the number of the user nobody; -1 where there are no such numbers }
function NobodyUid: Int64;

{ email.utils.formatdate(Timestamp, usegmt=True) }
function FormatDateGmt(Timestamp: Double): string;
{ email.utils.parsedate_to_datetime: False where Python raises ValueError
  or OverflowError. Seconds are of 1970-01-01 in the time of the zone;
  HasTz is False for -0000 and a date without a zone (a naive datetime),
  else TzOffset is in seconds. }
function ParseDateToDateTime(const Data: string; out Seconds: Int64;
  out HasTz: Boolean; out TzOffset: Integer): Boolean;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} Math, DateUtils, StringX, Http, Os, OsPath,
  UrlParser, Html, HtmlParser, Mimetypes, Binascii, Select, Subprocess,
  ArgParse, Signal
  {$IFDEF UNIX}, PwdX {$ENDIF};

type
  { do_GET and the others }
  TDoMethod = procedure of object;

const
  WeekdayName: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MonthName: array[1..12] of string =
    ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct',
     'Nov', 'Dec');
  {$IFDEF WINDOWS}
  { larger steps are quicker there, as in shutil }
  COPY_BUFSIZE = 1024 * 1024;
  {$ELSE}
  COPY_BUFSIZE = 64 * 1024;
  {$ENDIF}
  { how much of the data of a request is read at first }
  MIN_READ_BUF_SIZE = 1 shl 20;

{ ---- helpers ---- }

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

function LowerAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function UpperAscii(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['a'..'z'] then
      Result[I] := Chr(Ord(Result[I]) - 32);
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, Length(Suffix)) = Suffix);
end;

{ str.isspace() of a character of ISO-8859-1 }
function Latin1Space(C: Char): Boolean;
begin
  Result := (C in [#9..#13, #$1C..#$20]) or (C = #$85) or (C = #$A0);
end;

{ str.split() of ISO-8859-1 text, kept as its bytes }
function Latin1Words(const S: RawByteString): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    { spaces between the words, any number of them }
    while (I <= Length(S)) and Latin1Space(S[I]) do
      Inc(I);
    if I > Length(S) then
      Break;
    Start := I;
    while (I <= Length(S)) and not Latin1Space(S[I]) do
      Inc(I);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, I - Start);
  end;
end;

{ str.split(Sep) }
function SplitOn(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    { the end of the text ends the last part too }
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

{ str.rstrip() of UTF-8 text, for the whitespace of ISO-8859-1 }
function RStripSpace(const S: string): string;
var
  N: Integer;
begin
  N := Length(S);
  while N > 0 do
    if S[N] in [#9..#13, #$1C..#$20] then
      Dec(N)
    { the two bytes of a character from the second half of ISO-8859-1 }
    else if (N > 1) and (S[N - 1] = #$C2) and (S[N] in [#$85, #$A0]) then
      Dec(N, 2)
    else
      Break;
  Result := Copy(S, 1, N);
end;

{ the code points that log_message escapes }
function TranslateControl(const S: string): string;
var
  I: Integer;
  B: Byte;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    { a control character could change the terminal that shows the log }
    if (B < $20) or (B = $7F) then
      Result := Result + '\x' + LowerCase(IntToHex(B, 2))
    { so that a real backslash can be told from an escape }
    else if S[I] = '\' then
      Result := Result + '\\'
    { the control characters from U+0080 to U+009F }
    else if (B = $C2) and (I < Length(S)) and (Ord(S[I + 1]) >= $80) and
      (Ord(S[I + 1]) <= $9F) then
    begin
      Result := Result + '\x' + LowerCase(IntToHex(Ord(S[I + 1]), 2));
      Inc(I);
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

{ repr() of an exception of OSError, as %r shows it }
function ExceptionRepr(E: Exception): string;
var
  Name: string;
begin
  Name := E.ClassName;
  { the class name of Python, if it has one }
  if E is EPyError then
    Name := EPyError(E).PyName;
  Result := Name + '(' + PythonReprStr(E.Message) + ')';
end;

{ error_message_format % (a dict of code, message and explain) }
function FormatErrorMessage(const Fmt: string; Code: Integer;
  const Message, Explain: string): string;
var
  I, J: Integer;
  Key, Value: string;
  Conv: Char;
begin
  Result := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    if Fmt[I] <> '%' then
    begin
      Result := Result + Fmt[I];
      Inc(I);
      Continue;
    end;
    { two percent signs stand for one }
    if (I < Length(Fmt)) and (Fmt[I + 1] = '%') then
    begin
      Result := Result + '%';
      Inc(I, 2);
      Continue;
    end;
    { only the form with a name in parentheses works here }
    if (I >= Length(Fmt)) or (Fmt[I + 1] <> '(') then
      raise EPyTypeError.Create('format requires a mapping');
    J := I + 2;
    while (J <= Length(Fmt)) and (Fmt[J] <> ')') do
      Inc(J);
    if J > Length(Fmt) then
      raise EPyValueError.Create('incomplete format key');
    Key := Copy(Fmt, I + 2, J - I - 2);
    if J + 1 > Length(Fmt) then
      raise EPyValueError.Create('incomplete format');
    Conv := Fmt[J + 1];
    { a number, so a text or a number format is good }
    if Key = 'code' then
    begin
      if not (Conv in ['s', 'd', 'r', 'i']) then
        raise EPyValueError.CreateFmt(
          'unsupported format character ''%s'' (0x%s) at index %d',
          [Conv, LowerCase(IntToHex(Ord(Conv), 2)), J]);
      Value := IntToStr(Code);
    end
    else if (Key = 'message') or (Key = 'explain') then
    begin
      if Key = 'message' then
        Value := Message
      else
        Value := Explain;
      case Conv of
        { s: the text as it is }
        's': ;
        'r': Value := PythonReprStr(Value);
        'd', 'i':
          raise EPyTypeError.Create(
            '%' + Conv + ' format: a real number is required, not str');
      else
        raise EPyValueError.CreateFmt(
          'unsupported format character ''%s'' (0x%s) at index %d',
          [Conv, LowerCase(IntToHex(Ord(Conv), 2)), J]);
      end;
    end
    else
      raise EPyKeyError.Create(PythonReprStr(Key));
    Result := Result + Value;
    I := J + 2;
  end;
end;

{ ---- dates ---- }

function DaysFromCivil(Y, M, D: Int64): Int64;
var
  Era, Yoe, Doy, Doe, Mp: Int64;
begin
  { count from March, so that a leap day comes last }
  if M <= 2 then
    Dec(Y);
  if Y >= 0 then
    Era := Y div 400
  else
    Era := (Y - 399) div 400;
  Yoe := Y - Era * 400;
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  Doy := (153 * Mp + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  { 146097 days in 400 years; 719468 days up to 1 January 1970 }
  Result := Era * 146097 + Doe - 719468;
end;

procedure CivilFromDays(Z: Int64; out Y, M, D: Integer);
var
  Era, Doe, Yoe, Doy, Mp: Int64;
begin
  Z := Z + 719468;
  if Z >= 0 then
    Era := Z div 146097
  else
    Era := (Z - 146096) div 146097;
  Doe := Z - Era * 146097;
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Y := Yoe + Era * 400;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  Mp := (5 * Doy + 2) div 153;
  D := Doy - (153 * Mp + 2) div 5 + 1;
  if Mp < 10 then
    M := Mp + 3
  else
    M := Mp - 9;
  { January and February belong to the next year }
  if M <= 2 then
    Inc(Y);
end;

function DaysInMonth(Y, M: Integer): Integer;
const
  Days: array[1..12] of Integer =
    (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
begin
  Result := Days[M];
  { every fourth year, but not the full hundreds, but every fourth of those }
  if (M = 2) and (Y mod 4 = 0) and ((Y mod 100 <> 0) or (Y mod 400 = 0)) then
    Result := 29;
end;

{ datetime.fromtimestamp(Timestamp, timezone.utc), without the
  microseconds, which it rounds half to even }
function UtcSeconds(Timestamp: Double): Int64;
var
  Whole, Us, Rounded: Double;
begin
  if IsNan(Timestamp) then
    raise EPyValueError.Create('Invalid value NaN (not a number)');
  if IsInfinite(Timestamp) or (Abs(Timestamp) > 1e18) then
    raise EPyOverflowError.Create(
      'timestamp out of range for platform time_t');
  { _PyTime_DoubleToDenominator with _PyTime_ROUND_HALF_EVEN }
  Whole := Int(Timestamp);
  Us := (Timestamp - Whole) * 1e6;
  { C round(): half away from zero }
  if Us >= 0 then
    Rounded := Int(Us + 0.5)
  else
    Rounded := -Int(-Us + 0.5);
  { exactly in the middle: take the even one }
  if Abs(Us - Rounded) = 0.5 then
  begin
    Us := Us / 2.0;
    if Us >= 0 then
      Rounded := 2.0 * Int(Us + 0.5)
    else
      Rounded := -2.0 * Int(-Us + 0.5);
  end;
  { the fraction can carry over into the seconds }
  Result := Trunc(Whole);
  if Rounded >= 1e6 then
    Inc(Result)
  else if Rounded < 0 then
    Dec(Result);
end;

function FormatDateGmt(Timestamp: Double): string;
var
  Secs, Days, Rem: Int64;
  Y, M, D: Integer;
begin
  Secs := UtcSeconds(Timestamp);
  { rounded down for times before 1970 too }
  if Secs >= 0 then
    Days := Secs div 86400
  else
    Days := (Secs - 86399) div 86400;
  Rem := Secs - Days * 86400;
  CivilFromDays(Days, Y, M, D);
  if (Y < 1) or (Y > 9999) then
    raise EPyValueError.CreateFmt('year %d is out of range', [Y]);
  Result := Format('%s, %.2d %s %.4d %.2d:%.2d:%.2d GMT',
    { 1 January 1970 was a Thursday, number 3 }
    [WeekdayName[((Days mod 7) + 7 + 3) mod 7], D, MonthName[M], Y,
     Rem div 3600, (Rem div 60) mod 60, Rem mod 60]);
end;

{ time.time() }
function TimeNow: Double;
begin
  Result := (LocalTimeToUniversal(Now) - UnixDateDelta) * 86400;
end;

const
  MonthNames: array[0..23] of string = (
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct',
    'nov', 'dec', 'january', 'february', 'march', 'april', 'may', 'june',
    'july', 'august', 'september', 'october', 'november', 'december');
  DayNames: array[0..6] of string =
    ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun');
  TzNames: array[0..13] of string = ('UT', 'UTC', 'GMT', 'Z', 'AST', 'ADT',
    'EST', 'EDT', 'CST', 'CDT', 'MST', 'MDT', 'PST', 'PDT');
  TzValues: array[0..13] of Integer = (0, 0, 0, 0, -400, -300, -500, -400,
    -600, -500, -700, -600, -800, -700);

function IndexOf(const A: array of string; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(I);
  Result := -1;
end;

{ int(S) of a str of ISO-8859-1; False for ValueError, and for a number
  beyond 64 bits, which sets Overflow }
function PyIntEx(const S: string; out V: Int64; out Overflow: Boolean):
  Boolean;
var
  I, N: Integer;
  Neg, Digit: Boolean;
  Q: QWord;
begin
  Result := False;
  Overflow := False;
  V := 0;
  I := 1;
  N := Length(S);
  while (I <= N) and Latin1Space(S[I]) do
    Inc(I);
  while (N >= I) and Latin1Space(S[N]) do
    Dec(N);
  Neg := False;
  if (I <= N) and (S[I] in ['+', '-']) then
  begin
    Neg := S[I] = '-';
    Inc(I);
  end;
  { a digit must come first; an underscore may not }
  if (I > N) or not (S[I] in ['0'..'9']) then
    Exit;
  Q := 0;
  Digit := False;
  while I <= N do
  begin
    { stop before the number gets too large for 64 bits }
    if S[I] in ['0'..'9'] then
    begin
      if Q > (QWord(High(Int64)) - 9) div 10 then
      begin
        { the rest must still be digits for int() to succeed }
        while (I <= N) and ((S[I] in ['0'..'9']) or ((S[I] = '_') and
          (I < N) and (S[I + 1] in ['0'..'9']) and
          (S[I - 1] in ['0'..'9']))) do
          Inc(I);
        Overflow := I > N;
        Exit;
      end;
      Q := Q * 10 + QWord(Ord(S[I]) - Ord('0'));
      Digit := True;
    end
    else if (S[I] = '_') and Digit and (I < N) and (S[I + 1] in ['0'..'9'])
    then
      { an underscore, which needs a digit after it }
      Digit := False
    else
      Exit;
    Inc(I);
  end;
  if Neg then
    V := -Int64(Q)
  else
    V := Int64(Q);
  Result := True;
end;

function PyInt(const S: string; out V: Int64): Boolean;
var
  Overflow: Boolean;
begin
  Result := PyIntEx(S, V, Overflow);
end;

{ str.isdigit() of a character of ISO-8859-1 }
function Latin1Digit(C: Char): Boolean;
begin
  { the small raised 2, 3 and 1 are digits for Python too }
  Result := (C in ['0'..'9']) or (C = #$B2) or (C = #$B3) or (C = #$B9);
end;

{ _parsedate_tz of email/_parseaddr.py over the ISO-8859-1 bytes of the
  text: False for None; HasTz False for a tzoffset of None }
function ParseDateTz(const Text: RawByteString; out Yy, Mm, Dd, Thh, Tmm,
  Tss: Int64; out HasTz: Boolean; out TzOffset: Int64): Boolean;
var
  Data, Stuff, Tm: TStringArray;
  S, SDd, SMm, SYy, STm, STz, Tmp, SThh, STmm, STss: string;
  I, K, Mi: Integer;
  TzSign: Integer;
  Overflow: Boolean;
begin
  Result := False;
  HasTz := False;
  TzOffset := 0;
  if Text = '' then
    Exit;
  Data := Latin1Words(Text);
  if Data = nil then
    { This happens for whitespace-only input. }
    Exit;
  if EndsWith(Data[0], ',') or (IndexOf(DayNames, LowerAscii(Data[0])) >= 0)
  then
  begin
    { There's a dayname here. Skip it }
    for K := 1 to High(Data) do
      Data[K - 1] := Data[K];
    SetLength(Data, Length(Data) - 1);
  end
  else
  begin
    I := Length(Data[0]);
    { the name of the day may stick to the date, as in Fri,01 }
    while (I >= 1) and (Data[0][I] <> ',') do
      Dec(I);
    if I >= 1 then
      Data[0] := Copy(Data[0], I + 1, MaxInt);
  end;
  if Length(Data) = 3 then
  begin
    { RFC 850 date, deprecated }
    { the parts are joined with a minus, as in 01-Jan-70 }
    Stuff := SplitOn(Data[0], '-');
    if Length(Stuff) = 3 then
      Data := Concat(Stuff, Copy(Data, 1, 2));
  end;
  if Length(Data) = 4 then
  begin
    S := Data[3];
    { the zone may stick to the time }
    I := Pos('+', S) - 1;
    if I = -1 then
      I := Pos('-', S) - 1;
    if I > 0 then
    begin
      Data[3] := Copy(S, 1, I);
      SetLength(Data, 5);
      Data[4] := Copy(S, I + 1, MaxInt);
    end
    else
    begin
      { Dummy tz }
      SetLength(Data, 5);
      Data[4] := '';
    end;
  end;
  { not all parts are there }
  if Length(Data) < 5 then
    Exit;
  SDd := Data[0];
  SMm := Data[1];
  SYy := Data[2];
  STm := Data[3];
  STz := Data[4];
  if (SDd = '') or (SMm = '') or (SYy = '') then
    Exit;
  { month and day may have changed places }
  SMm := LowerAscii(SMm);
  if IndexOf(MonthNames, SMm) < 0 then
  begin
    Tmp := SMm;
    SMm := LowerAscii(SDd);
    SDd := Tmp;
    if IndexOf(MonthNames, SMm) < 0 then
      Exit;
  end;
  Mi := IndexOf(MonthNames, SMm) + 1;
  { the long names come after the 12 short ones }
  if Mi > 12 then
    Dec(Mi, 12);
  if SDd[Length(SDd)] = ',' then
    SDd := Copy(SDd, 1, Length(SDd) - 1);
  { a colon in the year: year and time have changed places }
  I := Pos(':', SYy) - 1;
  if I > 0 then
  begin
    Tmp := SYy;
    SYy := STm;
    STm := Tmp;
  end;
  if SYy[Length(SYy)] = ',' then
  begin
    SYy := Copy(SYy, 1, Length(SYy) - 1);
    if SYy = '' then
      Exit;
  end;
  { the year is no number: year and zone have changed places }
  if not Latin1Digit(SYy[1]) then
  begin
    Tmp := SYy;
    SYy := STz;
    STz := Tmp;
  end;
  if STm[Length(STm)] = ',' then
    STm := Copy(STm, 1, Length(STm) - 1);
  Tm := SplitOn(STm, ':');
  { the seconds may be missing }
  if Length(Tm) = 2 then
  begin
    SThh := Tm[0];
    STmm := Tm[1];
    STss := '0';
  end
  else if Length(Tm) = 3 then
  begin
    SThh := Tm[0];
    STmm := Tm[1];
    STss := Tm[2];
  end
  { some write the time with dots }
  else if (Length(Tm) = 1) and (Pos('.', Tm[0]) > 0) then
  begin
    Tm := SplitOn(Tm[0], '.');
    if Length(Tm) = 2 then
    begin
      SThh := Tm[0];
      STmm := Tm[1];
      STss := '0';
    end
    else if Length(Tm) = 3 then
    begin
      SThh := Tm[0];
      STmm := Tm[1];
      STss := Tm[2];
    end
    else
      Exit;
  end
  else
    Exit;
  { int(yy) and the others; '' is a ValueError, and the empty yy of the
    dummy tz too }
  if SYy = '' then
    Exit;
  if not (PyInt(SYy, Yy) and PyInt(SDd, Dd) and PyInt(SThh, Thh) and
    PyInt(STmm, Tmm) and PyInt(STss, Tss)) then
    Exit;
  Mm := Mi;
  { Check for a yy specified in two-digit format, and assume the more
    recent century. }
  if Yy < 100 then
  begin
    if Yy > 68 then
      Inc(Yy, 1900)
    else
      Inc(Yy, 2000);
  end;
  STz := UpperAscii(STz);
  { a name of a zone, or else a number }
  K := IndexOf(TzNames, STz);
  if K >= 0 then
  begin
    HasTz := True;
    TzOffset := TzValues[K];
  end
  else
  begin
    HasTz := PyIntEx(STz, TzOffset, Overflow);
    { datetime would fail with OverflowError }
    if Overflow then
      Exit;
    { Convert a timezone offset into seconds; -0700 is -25200. Note:
      -0000 is a special case meaning "UTC but no known tz". }
    if HasTz and (TzOffset = 0) and StartsWith(STz, '-') then
      HasTz := False;
  end;
  if HasTz and (TzOffset <> 0) then
  begin
    if TzOffset < 0 then
    begin
      TzSign := -1;
      TzOffset := -TzOffset;
    end
    else
      TzSign := 1;
    { tzoffset // 100 and % 100 of a positive number }
    if TzOffset > High(Int64) div 3600 then
      Exit;
    { hours and minutes, as in +0130 }
    TzOffset := TzSign * ((TzOffset div 100) * 3600 +
      (TzOffset mod 100) * 60);
  end;
  Result := True;
end;

function ParseDateToDateTime(const Data: string; out Seconds: Int64;
  out HasTz: Boolean; out TzOffset: Integer): Boolean;
var
  Yy, Mm, Dd, Thh, Tmm, Tss, Tz: Int64;
begin
  Result := False;
  Seconds := 0;
  TzOffset := 0;
  if not ParseDateTz(EncodeText(Data), Yy, Mm, Dd, Thh, Tmm, Tss, HasTz,
    Tz) then
    Exit;
  { datetime(*dtuple[:6]) checks its fields }
  { a field out of range means no date }
  if (Yy < 1) or (Yy > 9999) or (Dd < 1) or
    (Dd > DaysInMonth(Yy, Mm)) or (Thh < 0) or (Thh > 23) or (Tmm < 0) or
    (Tmm > 59) or (Tss < 0) or (Tss > 59) then
    Exit;
  { timezone(timedelta(seconds=tz)) is strictly within a day }
  if HasTz and ((Tz <= -86400) or (Tz >= 86400)) then
    Exit;
  TzOffset := Tz;
  Seconds := DaysFromCivil(Yy, Mm, Dd) * 86400 + Thh * 3600 + Tmm * 60 +
    Tss;
  Result := True;
end;

{ ---- HTTPServer ---- }

procedure THTTPServer.InitAttributes;
begin
  inherited InitAttributes;
  { Seems to make sense in testing environment }
  AllowReuseAddress := True;
end;

procedure THTTPServer.ServerBind;
begin
  inherited ServerBind;
  { the name goes into the pages of some programs }
  FServerName := GetFqdn(ServerAddress.Host);
  FServerPort := ServerAddress.Port;
end;

procedure TThreadingHTTPServer.InitAttributes;
begin
  inherited InitAttributes;
  { a thread that hangs must not keep the program alive }
  DaemonThreads := True;
end;

class function TThreadingHTTPServer.Concurrency: TServerConcurrency;
begin
  Result := scThreading;
end;

{ ---- BaseHTTPRequestHandler ---- }

procedure TBaseHTTPRequestHandler.InitAttributes;
begin
  inherited InitAttributes;
  { The Python system version, truncated to its first component. }
  FSysVersion := 'FreePascal/' + {$I %FPCVERSION%};
  { The server software version. You may want to override this. The
    format is multiple whitespace-separated strings, where each string is
    of the form name[/version]. }
  FServerVersion := 'BaseHTTP/' + HttpServerVersion;
  FErrorMessageFormat := DEFAULT_ERROR_MESSAGE;
  FErrorContentType := DEFAULT_ERROR_CONTENT_TYPE;
  { The default request version. This only affects responses up until
    the point where the request line is parsed, so it mainly decides what
    the client gets back when sending a malformed request line. Most web
    servers default to HTTP 0.9, i.e. don't send a status line. }
  FDefaultRequestVersion := 'HTTP/0.9';
  { The version of the HTTP protocol we support. Set this to HTTP/1.1 to
    enable automatic keepalive }
  FProtocolVersion := 'HTTP/1.0';
end;

destructor TBaseHTTPRequestHandler.Destroy;
begin
  FHeaders.Free;
  inherited Destroy;
end;

procedure TBaseHTTPRequestHandler.WriteError(const Text: string);
begin
  Write(ErrOutput, Text);
  Flush(ErrOutput);
end;

function TBaseHTTPRequestHandler.ParseRequest: Boolean;
var
  Raw: RawByteString;
  Words, VersionNumber: TStringArray;
  Version, BaseVersionNumber, Conntype, Expect: string;
  Major, Minor: Int64;
  I: Integer;
  Bad: Boolean;
begin
  Result := False;
  { set in case of error on the first line }
  FCommand := '';
  FRequestVersion := FDefaultRequestVersion;
  Version := FDefaultRequestVersion;
  FCloseConnection := True;
  Raw := FRawRequestLine;
  { the line without its end }
  while (Raw <> '') and (Raw[Length(Raw)] in [#13, #10]) do
    SetLength(Raw, Length(Raw) - 1);
  FRequestLine := Latin1Text(Raw);
  Words := Latin1Words(Raw);
  for I := 0 to High(Words) do
    Words[I] := Latin1Text(Words[I]);
  { an empty line is no request, and no error either }
  if Length(Words) = 0 then
    Exit;

  if Length(Words) >= 3 then
  begin
    { Enough to determine protocol version }
    Version := Words[High(Words)];
    { the third word must be the version }
    Bad := not StartsWith(Version, 'HTTP/');
    Major := 0;
    Minor := 0;
    if not Bad then
    begin
      BaseVersionNumber := Copy(Version, 6, MaxInt);
      VersionNumber := SplitOn(BaseVersionNumber, '.');
      { RFC 2145 section 3.1 says there can be only one "." and
          - major and minor numbers MUST be treated as separate integers;
          - HTTP/2.4 is a lower version than HTTP/2.13, which in turn is
            lower than HTTP/12.3;
          - Leading zeros MUST be ignored by recipients. }
      Bad := Length(VersionNumber) <> 2;
      { non digit in http version; the digits of str.isdigit() beyond
        ASCII fail in int() all the same }
      if not Bad then
        for I := 0 to 1 do
          if (VersionNumber[I] = '') or
            (Length(VersionNumber[I]) > 10) or
            { in base 10 and no larger than a few digits }
            not PyInt(VersionNumber[I], Major) or
            (Pos('_', VersionNumber[I]) > 0) or
            (VersionNumber[I][1] in ['+', '-']) then
            Bad := True;
      if not Bad then
      begin
        PyInt(VersionNumber[0], Major);
        PyInt(VersionNumber[1], Minor);
      end;
    end;
    if Bad then
    begin
      SendError(400, 'Bad request version (' + PythonReprStr(Version) + ')');
      Exit;
    end;
    { from 1.1 on the connection stays open if nobody closes it }
    if ((Major > 1) or ((Major = 1) and (Minor >= 1))) and
      (FProtocolVersion >= 'HTTP/1.1') then
      FCloseConnection := False;
    if Major >= 2 then
    begin
      SendError(505, 'Invalid HTTP version (' + BaseVersionNumber + ')');
      Exit;
    end;
    FRequestVersion := Version;
  end;

  { a request has two or three words }
  if not ((Length(Words) >= 2) and (Length(Words) <= 3)) then
  begin
    SendError(400, 'Bad request syntax (' + PythonReprStr(FRequestLine) +
      ')');
    Exit;
  end;
  { without a version only GET is allowed }
  if Length(Words) = 2 then
  begin
    FCloseConnection := True;
    if Words[0] <> 'GET' then
    begin
      SendError(400, 'Bad HTTP/0.9 request type (' +
        PythonReprStr(Words[0]) + ')');
      Exit;
    end;
  end;
  FCommand := Words[0];
  FPath := Words[1];

  { gh-87389: The purpose of replacing '//' with '/' is to protect
    against open redirect attacks possibly triggered if the path starts
    with '//' because http clients treat //path as an absolute URI without
    scheme (similar to http://path) rather than a path. }
  if StartsWith(FPath, '//') then
  begin
    I := 1;
    while (I <= Length(FPath)) and (FPath[I] = '/') do
      Inc(I);
    { Reduce to a single / }
    FPath := '/' + Copy(FPath, I, MaxInt);
  end;

  { Examine the headers and look for a Connection directive. }
  { the headers of the request before }
  FreeAndNil(FHeaders);
  try
    FHeaders := ParseHeaders(RFile);
  except
    on E: EHTTPLineTooLong do
    begin
      SendError(431, 'Line too long', E.Message);
      Exit;
    end;
    on E: EHTTPException do
    begin
      SendError(431, 'Too many headers', E.Message);
      Exit;
    end;
  end;

  { the client can choose }
  Conntype := LowerAscii(FHeaders.Get('Connection', ''));
  if Conntype = 'close' then
    FCloseConnection := True
  else if (Conntype = 'keep-alive') and (FProtocolVersion >= 'HTTP/1.1')
  then
    FCloseConnection := False;
  { Examine the headers and look for an Expect directive }
  Expect := FHeaders.Get('Expect', '');
  { the client waits for a sign before it sends the body }
  if (LowerAscii(Expect) = '100-continue') and
    (FProtocolVersion >= 'HTTP/1.1') and
    (FRequestVersion >= 'HTTP/1.1') then
    if not HandleExpect100 then
      Exit;
  Result := True;
end;

function TBaseHTTPRequestHandler.HandleExpect100: Boolean;
begin
  SendResponseOnly(100);
  EndHeaders;
  Result := True;
end;

procedure TBaseHTTPRequestHandler.HandleOneRequest;
var
  Line: TByteArray;
  Name: string;
  M: TMethod;
begin
  try
    { one byte more than allowed shows that the line is too long }
    Line := RFile.ReadLine(65537);
    FRawRequestLine := StrOf(Line);
    if Length(FRawRequestLine) > 65536 then
    begin
      FRequestLine := '';
      FRequestVersion := '';
      FCommand := '';
      SendError(414);
      Exit;
    end;
    { the client has closed the connection }
    if FRawRequestLine = '' then
    begin
      FCloseConnection := True;
      Exit;
    end;
    if not ParseRequest then
      { An error code has been sent, just exit }
      Exit;
    { a method of the class, found by its name }
    Name := 'do_' + FCommand;
    M.Code := nil;
    if Length(Name) <= 255 then
      M.Code := MethodAddress(Name);
    { getattr() tells the case of a name, MethodAddress does not }
    if (M.Code <> nil) and (MethodName(M.Code) <> Name) then
      M.Code := nil;
    { no such method }
    if M.Code = nil then
    begin
      SendError(501, 'Unsupported method (' + PythonReprStr(FCommand) + ')');
      Exit;
    end;
    M.Data := Self;
    { call it for this object }
    TDoMethod(M)();
    { actually send the response if not already done. }
    WFile.Flush;
  except
    on E: EPyTimeoutError do
    begin
      { a read or a write timed out. Discard this connection }
      LogError('Request timed out: ' + ExceptionRepr(E));
      FCloseConnection := True;
    end;
  end;
end;

procedure TBaseHTTPRequestHandler.Handle;
begin
  { one request, and more only when it says so }
  FCloseConnection := True;
  HandleOneRequest;
  while not FCloseConnection do
    HandleOneRequest;
end;

procedure TBaseHTTPRequestHandler.SendError(Code: Integer);
begin
  SendErrorEx(Code, False, '', False, '');
end;

procedure TBaseHTTPRequestHandler.SendError(Code: Integer;
  const Message: string);
begin
  SendErrorEx(Code, True, Message, False, '');
end;

procedure TBaseHTTPRequestHandler.SendError(Code: Integer;
  const Message, Explain: string);
begin
  SendErrorEx(Code, True, Message, True, Explain);
end;

procedure TBaseHTTPRequestHandler.SendErrorEx(Code: Integer;
  HasMessage: Boolean; const Message: string; HasExplain: Boolean;
  const Explain: string);
var
  ShortMsg, LongMsg, Msg, Expl, Content: string;
  Body: RawByteString;
begin
  { a code that is not known }
  if not Responses(Code, ShortMsg, LongMsg) then
  begin
    ShortMsg := '???';
    LongMsg := '???';
  end;
  if HasMessage then
    Msg := Message
  else
    Msg := ShortMsg;
  if HasExplain then
    Expl := Explain
  else
    Expl := LongMsg;
  LogError(Format('code %d, message %s', [Code, Msg]));
  SendResponse(Code, Msg);
  SendHeader('Connection', 'close');

  { Message body is omitted for cases described in:
     - RFC7230: 3.3. 1xx, 204(No Content), 304(Not Modified)
     - RFC7231: 6.3.6. 205(Reset Content) }
  Body := '';
  if (Code >= 200) and (Code <> 204) and (Code <> 205) and (Code <> 304) then
  begin
    { HTML encode to prevent Cross Site Scripting attacks (see bug
      #1100201) }
    Content := FormatErrorMessage(FErrorMessageFormat, Code,
      HtmlEscape(Msg, False), HtmlEscape(Expl, False));
    Body := Content;
    SendHeader('Content-Type', FErrorContentType);
    SendHeader('Content-Length', IntToStr(Length(Body)));
  end;
  EndHeaders;

  { HEAD wants the headers only }
  if (FCommand <> 'HEAD') and (Body <> '') then
    WFile.Write(BytesOf(Body));
end;

procedure TBaseHTTPRequestHandler.SendResponse(Code: Integer);
begin
  { the log comes first }
  LogRequest(Code);
  DoSendResponseOnly(Code, False, '');
  SendHeader('Server', VersionString);
  SendHeader('Date', DateTimeString);
end;

procedure TBaseHTTPRequestHandler.SendResponse(Code: Integer;
  const Message: string);
begin
  LogRequest(Code);
  DoSendResponseOnly(Code, True, Message);
  SendHeader('Server', VersionString);
  SendHeader('Date', DateTimeString);
end;

procedure TBaseHTTPRequestHandler.SendResponseOnly(Code: Integer);
begin
  DoSendResponseOnly(Code, False, '');
end;

procedure TBaseHTTPRequestHandler.SendResponseOnly(Code: Integer;
  const Message: string);
begin
  DoSendResponseOnly(Code, True, Message);
end;

procedure TBaseHTTPRequestHandler.AddHeaderLine(const Line: string);
begin
  { the first line begins a new buffer }
  if not FHasHeadersBuffer then
  begin
    FHeadersBuffer := nil;
    FHasHeadersBuffer := True;
  end;
  SetLength(FHeadersBuffer, Length(FHeadersBuffer) + 1);
  FHeadersBuffer[High(FHeadersBuffer)] := EncodeText(Line);
end;

procedure TBaseHTTPRequestHandler.DoSendResponseOnly(Code: Integer;
  HasMessage: Boolean; const Message: string);
var
  Msg, LongMsg: string;
begin
  { the old version has no headers at all }
  if FRequestVersion <> 'HTTP/0.9' then
  begin
    Msg := Message;
    { the usual text for this code }
    if not HasMessage then
      if not Responses(Code, Msg, LongMsg) then
        Msg := '';
    AddHeaderLine(Format('%s %d %s'#13#10, [FProtocolVersion, Code, Msg]));
  end;
end;

procedure TBaseHTTPRequestHandler.SendHeader(const Keyword, Value: string);
begin
  if FRequestVersion <> 'HTTP/0.9' then
    AddHeaderLine(Keyword + ': ' + Value + #13#10);

  { this header changes what happens after the request }
  if LowerAscii(Keyword) = 'connection' then
    if LowerAscii(Value) = 'close' then
      FCloseConnection := True
    else if LowerAscii(Value) = 'keep-alive' then
      FCloseConnection := False;
end;

procedure TBaseHTTPRequestHandler.SendHeader(const Keyword: string;
  Value: Int64);
begin
  SendHeader(Keyword, IntToStr(Value));
end;

procedure TBaseHTTPRequestHandler.EndHeaders;
var
  Name: string;
begin
  { an empty line ends the headers }
  if FRequestVersion <> 'HTTP/0.9' then
  begin
    if not FHasHeadersBuffer then
    begin
      Name := ClassName;
      if (Length(Name) > 1) and (Name[1] = 'T') then
        Delete(Name, 1, 1);
      raise EPyAttributeError.CreateFmt(
        '''%s'' object has no attribute ''_headers_buffer''', [Name]);
    end;
    SetLength(FHeadersBuffer, Length(FHeadersBuffer) + 1);
    FHeadersBuffer[High(FHeadersBuffer)] := #13#10;
    FlushHeaders;
  end;
end;

procedure TBaseHTTPRequestHandler.FlushHeaders;
var
  All: RawByteString;
  I: Integer;
begin
  if FHasHeadersBuffer then
  begin
    All := '';
    for I := 0 to High(FHeadersBuffer) do
      All := All + FHeadersBuffer[I];
    { all in one go, so that they are not sent piece by piece }
    WFile.Write(BytesOf(All));
    FHeadersBuffer := nil;
  end;
end;

procedure TBaseHTTPRequestHandler.LogRequest(const Code: string;
  const Size: string);
begin
  LogMessage(Format('"%s" %s %s', [FRequestLine, Code, Size]));
end;

procedure TBaseHTTPRequestHandler.LogRequest(Code: Integer;
  const Size: string);
begin
  LogRequest(IntToStr(Code), Size);
end;

procedure TBaseHTTPRequestHandler.LogError(const Message: string);
begin
  LogMessage(Message);
end;

procedure TBaseHTTPRequestHandler.LogMessage(const Message: string);
begin
  WriteError(Format('%s - - [%s] %s'#10, [AddressString, LogDateTimeString,
    TranslateControl(Message)]));
end;

function TBaseHTTPRequestHandler.VersionString: string;
begin
  Result := FServerVersion + ' ' + FSysVersion;
end;

function TBaseHTTPRequestHandler.DateTimeString: string;
begin
  Result := DateTimeString(TimeNow);
end;

function TBaseHTTPRequestHandler.DateTimeString(Timestamp: Double): string;
begin
  Result := FormatDateGmt(Timestamp);
end;

function TBaseHTTPRequestHandler.LogDateTimeString: string;
var
  Y, M, D, HH, MM, SS, MS: Word;
begin
  DecodeDateTime(Now, Y, M, D, HH, MM, SS, MS);
  { the form that web servers use in their logs }
  Result := Format('%.2d/%3s/%.4d %.2d:%.2d:%.2d',
    [D, MonthName[M], Y, HH, MM, SS]);
end;

function TBaseHTTPRequestHandler.AddressString: string;
begin
  Result := ClientAddress.Host;
end;

{ the short and the long text for a code }
class function TBaseHTTPRequestHandler.Responses(Code: Integer;
  out ShortMsg, LongMsg: string): Boolean;
var
  Entry: THttpStatusEntry;
begin
  Result := HttpStatusByCode(Code, Entry);
  if Result then
  begin
    ShortMsg := Entry.Phrase;
    LongMsg := Entry.Description;
  end
  else
  begin
    ShortMsg := '';
    LongMsg := '';
  end;
end;

{ ---- SimpleHTTPRequestHandler ---- }

function HostPath: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

function PathJoin(const A, B: string): string;
var
  P: TPathLib;
begin
  P := HostPath;
  try
    Result := P.Join([A, B]);
  finally
    P.Free;
  end;
end;

{ os.path.isdir, isfile and islink: False after an OSError }
function StatMode(const APath: string; Follow: Boolean;
  out Mode: Int64): Boolean;
begin
  try
    if Follow then
      { for a link: what it points to }
      Mode := OsStat(APath).st_mode
    else
      { the link itself }
      Mode := OsLstat(APath).st_mode;
    Result := True;
  except
    on E: EPyOSError do
      Result := False;
    on E: EPyValueError do
      Result := False;
  end;
end;

function IsDirPath(const APath: string): Boolean;
var
  Mode: Int64;
begin
  { the bits of the mode that tell the kind of the file }
  Result := StatMode(APath, True, Mode) and ((Mode and $F000) = $4000);
end;

function IsFilePath(const APath: string): Boolean;
var
  Mode: Int64;
begin
  Result := StatMode(APath, True, Mode) and ((Mode and $F000) = $8000);
end;

function IsLinkPath(const APath: string): Boolean;
var
  Mode: Int64;
begin
  Result := StatMode(APath, False, Mode) and ((Mode and $F000) = $A000);
end;

{ urllib.parse.unquote(s, errors='surrogatepass'), and unquote(s) after a
  UnicodeDecodeError }
function UnquotePath(const S: string): string;
begin
  try
    Result := Unquote(S, 'utf-8', 'strict');
  except
    on E: EUrlParseError do
      Result := Unquote(S);
  end;
end;

procedure TSimpleHTTPRequestHandler.InitAttributes;
begin
  inherited InitAttributes;
  ServerVersion := 'SimpleHTTP/' + HttpServerVersion;
  FIndexPages := TStringArray.Create('index.html', 'index.htm');
  { packed files, which must not look like what is in them }
  SetExtension('.gz', 'application/gzip');
  SetExtension('.Z', 'application/octet-stream');
  SetExtension('.bz2', 'application/x-bzip2');
  SetExtension('.xz', 'application/x-xz');
end;

procedure TSimpleHTTPRequestHandler.Setup;
begin
  { the folder of the program when none was given }
  if FDirectory = '' then
    FDirectory := OsGetcwd;
  inherited Setup;
end;

procedure TSimpleHTTPRequestHandler.SetExtension(const Ext,
  MimeType: string);
var
  I: Integer;
begin
  for I := 0 to High(FExtKeys) do
    if FExtKeys[I] = Ext then
    begin
      FExtValues[I] := MimeType;
      Exit;
    end;
  SetLength(FExtKeys, Length(FExtKeys) + 1);
  SetLength(FExtValues, Length(FExtValues) + 1);
  FExtKeys[High(FExtKeys)] := Ext;
  FExtValues[High(FExtValues)] := MimeType;
end;

function TSimpleHTTPRequestHandler.FindExtension(const Ext: string;
  out MimeType: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FExtKeys) do
    if FExtKeys[I] = Ext then
    begin
      MimeType := FExtValues[I];
      Exit(True);
    end;
  MimeType := '';
  Result := False;
end;

procedure TSimpleHTTPRequestHandler.do_GET;
var
  F: TBinaryIOBase;
begin
  { Serve a GET request. }
  { the headers, and the file if there is one }
  F := SendHead;
  if F <> nil then
    try
      CopyFile(F, WFile);
    finally
      F.Close;
      F.Free;
    end;
end;

procedure TSimpleHTTPRequestHandler.do_HEAD;
var
  F: TBinaryIOBase;
begin
  { Serve a HEAD request. }
  F := SendHead;
  if F <> nil then
  begin
    { only the headers were wanted }
    F.Close;
    F.Free;
  end;
end;

function TSimpleHTTPRequestHandler.SendHead: TBinaryIOBase;
var
  APath, Index, CType, Ims: string;
  Parts, NewParts: TSplitResult;
  F: TBinaryIOBase;
  Fs: TOsStatResult;
  I: Integer;
  Found, HasTz: Boolean;
  ImsSecs, LastModif: Int64;
  TzOffset: Integer;
begin
  Result := nil;
  APath := TranslatePath(FPath);
  if IsDirPath(APath) then
  begin
    Parts := UrlSplit(FPath);
    if not EndsWith(Parts.Path, '/') then
    begin
      { redirect browser - doing basically what apache does }
      SendResponse(301);
      NewParts := Parts;
      NewParts.Path := Parts.Path + '/';
      SendHeader('Location', UrlUnsplit(NewParts));
      SendHeader('Content-Length', '0');
      EndHeaders;
      Exit;
    end;
    Found := False;
    { a page that stands for the folder }
    for I := 0 to High(FIndexPages) do
    begin
      Index := PathJoin(APath, FIndexPages[I]);
      { the first one that is there counts }
      if IsFilePath(Index) then
      begin
        APath := Index;
        Found := True;
        Break;
      end;
    end;
    if not Found then
      { no page, so show what is in the folder }
      Exit(ListDirectory(APath));
  end;
  CType := GuessType(APath);
  { check for trailing "/" which should return 404. See Issue17324
    The test for this was added in test_httpserver.py
    However, some OS platforms accept a trailingSlash as a filename
    See discussion on python-dev and Issue34711 regarding
    parsing and rejection of filenames with a trailing slash }
  if EndsWith(APath, '/') then
  begin
    SendError(404, 'File not found');
    Exit;
  end;
  try
    F := OpenBinary(APath, 'rb');
  except
    on E: EPyOSError do
    begin
      SendError(404, 'File not found');
      Exit;
    end;
  end;

  try
    { os.fstat(f.fileno()); on Windows the fd of PyIO is a Win32 handle,
      which the fstat() of Os does not take, so the name is stat()ed }
    {$IFDEF WINDOWS}
    Fs := OsStat(APath);
    {$ELSE}
    Fs := OsFstat(F.Fileno);
    {$ENDIF}
    { Use browser cache if possible }
    if FHeaders.Contains('If-Modified-Since') and
      not FHeaders.Contains('If-None-Match') then
    begin
      { compare If-Modified-Since and time of last file modification }
      Ims := FHeaders.Get('If-Modified-Since');
      if ParseDateToDateTime(Ims, ImsSecs, HasTz, TzOffset) then
        { obsolete format with no timezone, cf.
          https://tools.ietf.org/html/rfc7231#section-7.1.1.1 }
        if not HasTz or (TzOffset = 0) then
        begin
          { compare to UTC datetime of last modification; remove
            microseconds, like in If-Modified-Since }
          LastModif := UtcSeconds(Fs.st_mtime);
          { the client has the newest one already }
          if LastModif <= ImsSecs then
          begin
            SendResponse(304);
            EndHeaders;
            F.Close;
            F.Free;
            Exit;
          end;
        end;
    end;

    SendResponse(200);
    SendHeader('Content-type', CType);
    SendHeader('Content-Length', IntToStr(Fs.st_size));
    SendHeader('Last-Modified', DateTimeString(Fs.st_mtime));
    EndHeaders;
    { the caller sends the body and closes the file }
    Result := F;
  except
    F.Close;
    F.Free;
    raise;
  end;
end;

function TSimpleHTTPRequestHandler.ListDirectory(
  const APath: string): TBinaryIOBase;
var
  List, Keys, R: TStringArray;
  I, J: Integer;
  Tmp, Displaypath, Enc, Title, Name, Fullname, Displayname, Linkname,
    Encoded: string;
  F: TBytesIO;
begin
  Result := nil;
  try
    List := OsListdir(APath);
  except
    on E: EPyOSError do
    begin
      SendError(404, 'No permission to list directory');
      Exit;
    end;
  end;
  { list.sort(key=lambda a: a.lower()), which is stable }
  SetLength(Keys, Length(List));
  for I := 0 to High(List) do
    Keys[I] := PyStrLower(List[I]);
  { put each one into its place, moving the names with the keys }
  for I := 1 to High(List) do
  begin
    J := I;
    while (J > 0) and (Keys[J - 1] > Keys[J]) do
    begin
      Tmp := Keys[J - 1];
      Keys[J - 1] := Keys[J];
      Keys[J] := Tmp;
      Tmp := List[J - 1];
      List[J - 1] := List[J];
      List[J] := Tmp;
      Dec(J);
    end;
  end;
  R := nil;
  Displaypath := UnquotePath(FPath);
  { the name could hold a tag, so make it harmless }
  Displaypath := HtmlEscape(Displaypath, False);
  { sys.getfilesystemencoding() }
  Enc := 'utf-8';
  Title := 'Directory listing for ' + Displaypath;
  R := Concat(R, TStringArray.Create('<!DOCTYPE HTML>', '<html lang="en">',
    '<head>', '<meta charset="' + Enc + '">',
    '<title>' + Title + '</title>'#10'</head>',
    '<body>'#10'<h1>' + Title + '</h1>', '<hr>'#10'<ul>'));
  for I := 0 to High(List) do
  begin
    Name := List[I];
    Fullname := PathJoin(APath, Name);
    Displayname := Name;
    Linkname := Name;
    { Append / for directories or @ for symbolic links }
    if IsDirPath(Fullname) then
    begin
      Displayname := Name + '/';
      Linkname := Name + '/';
    end;
    if IsLinkPath(Fullname) then
      { Note: a link to a directory displays with @ and links with / }
      Displayname := Name + '@';
    SetLength(R, Length(R) + 1);
    R[High(R)] := Format('<li><a href="%s">%s</a></li>',
      { the link and the text need different ways to be made safe }
      [Quote(Linkname), HtmlEscape(Displayname, False)]);
  end;
  SetLength(R, Length(R) + 1);
  R[High(R)] := '</ul>'#10'<hr>'#10'</body>'#10'</html>'#10;
  Encoded := '';
  for I := 0 to High(R) do
  begin
    if I > 0 then
      Encoded := Encoded + #10;
    Encoded := Encoded + R[I];
  end;
  { the page is given back like a file }
  F := TBytesIO.Create;
  F.Write(BytesOf(Encoded));
  F.Seek(0);
  SendResponse(200);
  SendHeader('Content-type', 'text/html; charset=' + Enc);
  SendHeader('Content-Length', IntToStr(Length(Encoded)));
  EndHeaders;
  Result := F;
end;

function TSimpleHTTPRequestHandler.TranslatePath(const APath: string): string;
var
  P, Word: string;
  Words: TStringArray;
  TrailingSlash: Boolean;
  I: Integer;
  Posix, Host: TPathLib;
begin
  { abandon query parameters }
  P := APath;
  I := Pos('?', P);
  if I > 0 then
    P := Copy(P, 1, I - 1);
  I := Pos('#', P);
  if I > 0 then
    P := Copy(P, 1, I - 1);
  { Don't forget explicit trailing slash when normalizing. Issue17324 }
  { checked before the escapes are undone }
  TrailingSlash := EndsWith(RStripSpace(P), '/');
  P := UnquotePath(P);
  Posix := PosixPathLib;
  Host := HostPath;
  try
    { this takes out .. and double slashes }
    P := Posix.NormPath(P);
    Words := SplitOn(P, '/');
    P := FDirectory;
    for I := 0 to High(Words) do
    begin
      Word := Words[I];
      if Word = '' then
        Continue;
      { a drive or another path in one part could lead out of the folder }
      if (Host.DirName(Word) <> '') or (Word = '.') or (Word = '..') then
        { Ignore components that are not a simple file/directory name }
        Continue;
      P := Host.Join([P, Word]);
    end;
  finally
    Posix.Free;
    Host.Free;
  end;
  if TrailingSlash then
    P := P + '/';
  Result := P;
end;

procedure TSimpleHTTPRequestHandler.CopyFile(Source,
  OutputFile: TBinaryIOBase);
var
  Buf: TByteArray;
begin
  { shutil.copyfileobj(source, outputfile) }
  repeat
    Buf := Source.Read(COPY_BUFSIZE);
    { the end of the file }
    if Buf = nil then
      Break;
    OutputFile.Write(Buf);
  until False;
end;

function TSimpleHTTPRequestHandler.GuessType(const APath: string): string;
var
  Posix: TPathLib;
  Ext: string;
  Guess: string;
begin
  Posix := PosixPathLib;
  try
    Ext := Posix.SplitExt(APath).Tail;
  finally
    Posix.Free;
  end;
  { first the list of this class, with the case as it is }
  if FindExtension(Ext, Result) then
    Exit;
  { then in small letters }
  Ext := PyStrLower(Ext);
  if FindExtension(Ext, Result) then
    Exit;
  { then what the system knows }
  Guess := GuessTypeOnly(APath);
  if Guess <> '' then
    Exit(Guess);
  { any bytes }
  Result := 'application/octet-stream';
end;

{ ---- CGIHTTPRequestHandler ---- }

{ s.partition(sep): what is before the first Sep, and what is after it }
procedure Partition(const S: string; Sep: Char; out Head, Tail: string);
var
  I: Integer;
begin
  I := Pos(Sep, S);
  if I = 0 then
    I := Length(S) + 1;
  Head := Copy(S, 1, I - 1);
  Tail := Copy(S, I + 1, MaxInt);
end;

{ s.find('/', start) with the positions of Pascal; 0 if there is none }
function FindSlash(const S: string; Start: Integer): Integer;
begin
  for Result := Start to Length(S) do
    if S[Result] = '/' then
      Exit;
  Result := 0;
end;

function UrlCollapsePath(const APath: string): string;
var
  Plain, Query, Part, Tail: string;
  Parts, Heads: TStringArray;
  I: Integer;

  procedure PopHead;
  begin
    if Heads = nil then
      { DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('pop from empty list');
    SetLength(Heads, Length(Heads) - 1);
  end;

begin
  { Query component should not be involved. }
  Partition(APath, '?', Plain, Query);
  Plain := UrlParser.Unquote(Plain);

  { Similar to os.path.split(os.path.normpath(path)) but specific to URL
    path semantics rather than local operating system semantics. }
  Parts := SplitOn(Plain, '/');
  Heads := nil;
  for I := 0 to High(Parts) - 1 do
  begin
    Part := Parts[I];
    if Part = '..' then
      { one folder up; an error if there is none }
      PopHead
    else if (Part <> '') and (Part <> '.') then
    begin
      SetLength(Heads, Length(Heads) + 1);
      Heads[High(Heads)] := Part;
    end;
  end;
  Tail := Parts[High(Parts)];
  if Tail = '..' then
  begin
    PopHead;
    Tail := '';
  end
  else if Tail = '.' then
    Tail := '';
  if Query <> '' then
    Tail := Tail + '?' + Query;

  Result := '/';
  for I := 0 to High(Heads) do
  begin
    if I > 0 then
      Result := Result + '/';
    Result := Result + Heads[I];
  end;
  { so a path without folders starts with two slashes, as in Python }
  Result := Result + '/' + Tail;
end;

{$IFDEF UNIX}
var
  { 0 until it is known }
  Nobody: Int64 = 0;

function NobodyUid: Int64;
var
  Entry: TStructPasswd;
begin
  if Nobody <> 0 then
    Exit(Nobody);
  try
    Result := PwdX.GetPwNam('nobody').PwUid;
  except
    on E: EPyKeyError do
    begin
      { a number that no user has }
      Result := 0;
      for Entry in PwdX.GetPwAll do
        Result := Math.Max(Result, Entry.PwUid);
      Inc(Result);
    end;
  end;
  Nobody := Result;
end;
{$ELSE}
function NobodyUid: Int64;
begin
  Result := -1;
end;
{$ENDIF}

procedure TCGIHTTPRequestHandler.InitAttributes;
begin
  inherited InitAttributes;
  { Make RFile unbuffered -- we need to read one line and then pass the
    rest to a subprocess, so we can't use buffered input. }
  RBufSize := 0;
  FCgiDirectories := TStringArray.Create('/cgi-bin', '/htbin');
  FHaveFork := {$IFDEF UNIX} True {$ELSE} False {$ENDIF};
  FPythonExecutable := 'python';
end;

procedure TCGIHTTPRequestHandler.do_POST;
begin
  { Serve a POST request. This is only implemented for CGI scripts. }
  if IsCgi then
    RunCgi
  else
    SendError(501, 'Can only POST to CGI scripts');
end;

function TCGIHTTPRequestHandler.SendHead: TBinaryIOBase;
begin
  if not IsCgi then
    Exit(inherited SendHead);
  { the script sends the rest itself }
  RunCgi;
  Result := nil;
end;

function TCGIHTTPRequestHandler.IsCgi: Boolean;
var
  Collapsed: string;
  Sep: Integer;

  { is what is before the slash one of the folders of scripts? }
  function Known: Boolean;
  var
    Dir: string;
  begin
    for Dir in FCgiDirectories do
      if Dir = Copy(Collapsed, 1, Sep - 1) then
        Exit(True);
    Result := False;
  end;

begin
  Collapsed := UrlCollapsePath(FPath);
  { the first slash after the one at the start }
  Sep := FindSlash(Collapsed, 2);
  while (Sep > 0) and not Known do
    Sep := FindSlash(Collapsed, Sep + 1);
  Result := Sep > 0;
  if Result then
  begin
    FCgiDir := Copy(Collapsed, 1, Sep - 1);
    FCgiRest := Copy(Collapsed, Sep + 1, MaxInt);
  end;
end;

function TCGIHTTPRequestHandler.IsExecutable(const APath: string): Boolean;
begin
  Result := Os.OsAccess(APath, Os.X_OK);
end;

function TCGIHTTPRequestHandler.IsPython(const APath: string): Boolean;
var
  Host: TPathLib;
  Tail: string;
begin
  Host := HostPath;
  try
    Tail := HtmlParser.PyStrLower(Host.SplitExt(APath).Tail);
  finally
    Host.Free;
  end;
  Result := (Tail = '.py') or (Tail = '.pyw');
end;

procedure TCGIHTTPRequestHandler.RunCgi;
var
  Dir, Rest, Query, Whole, Script, ScriptName, ScriptFile, Info: string;
  Names, Values: TStringArray;
  I: Integer;
  Mode: Int64;
begin
  Dir := FCgiDir;
  Rest := FCgiRest;
  Whole := Dir + '/' + Rest;
  I := FindSlash(Whole, Length(Dir) + 2);
  { scripts may also be in folders of that folder }
  while (I > 0) and IsDirPath(TranslatePath(Copy(Whole, 1, I - 1))) do
  begin
    Dir := Copy(Whole, 1, I - 1);
    Rest := Copy(Whole, I + 1, MaxInt);
    I := FindSlash(Whole, Length(Dir) + 2);
  end;

  { find an explicit query string, if present. }
  Info := Rest;
  Partition(Info, '?', Rest, Query);

  { dissect the part after the directory name into a script name & a
    possible additional path, to be stored in PATH_INFO. }
  Script := Rest;
  Info := '';
  I := FindSlash(Rest, 1);
  if I > 0 then
  begin
    Script := Copy(Rest, 1, I - 1);
    Info := Copy(Rest, I, MaxInt);
  end;

  ScriptName := Dir + '/' + Script;
  ScriptFile := TranslatePath(ScriptName);
  if not StatMode(ScriptFile, True, Mode) then
  begin
    SendError(404, 'No such CGI script (' +
      StringX.PythonReprStr(ScriptName) + ')');
    Exit;
  end;
  if not IsFilePath(ScriptFile) then
  begin
    SendError(403, 'CGI script is not a plain file (' +
      StringX.PythonReprStr(ScriptName) + ')');
    Exit;
  end;
  { without a fork, Python runs its scripts, so they may be plain files }
  if (FHaveFork or not IsPython(ScriptName)) and
    not IsExecutable(ScriptFile) then
  begin
    SendError(403, 'CGI script is not executable (' +
      StringX.PythonReprStr(ScriptName) + ')');
    Exit;
  end;

  MakeEnviron(ScriptName, Info, Query, Names, Values);

  SendResponse(200, 'Script output follows');
  FlushHeaders;

  {$IFDEF UNIX}
  if FHaveFork then
  begin
    RunForked(ScriptFile, Script,
      StringReplace(Query, '+', ' ', [rfReplaceAll]), Names, Values);
    Exit;
  end;
  {$ENDIF}
  RunSubprocess(ScriptFile, Query, Names, Values);
end;

procedure TCGIHTTPRequestHandler.MakeEnviron(const ScriptName, Rest,
  Query: string; out Names, Values: TStringArray);
var
  Words, User: TStringArray;
  Text, Item, Decoded: string;
  HttpServerOf: THTTPServer;
  HaveUser: Boolean;
  I: Integer;

  function Find(const Name: string): Integer;
  begin
    for Result := 0 to High(Names) do
      if Names[Result] = Name then
        Exit;
    Result := -1;
  end;

  { env[Name] = Value }
  procedure Put(const Name, Value: string);
  var
    K: Integer;
  begin
    if Pos(#0, Value) > 0 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('embedded null byte');
    K := Find(Name);
    if K < 0 then
    begin
      K := Length(Names);
      SetLength(Names, K + 1);
      SetLength(Values, K + 1);
      Names[K] := Name;
    end;
    Values[K] := Value;
  end;

  procedure SetDefault(const Name: string);
  begin
    if Find(Name) < 0 then
      Put(Name, '');
  end;

  { HTTP_... = the header, if there is one that is not empty }
  procedure SetFromHeader(const Name, Header: string);
  var
    Value: string;
  begin
    Value := FHeaders.Get(Header);
    if Value <> '' then
      Put(Name, Value);
  end;

begin
  { Reference: https://www6.uniovi.es/~antonio/ncsa_httpd/cgi/env.html }
  HttpServerOf := Server as THTTPServer;
  Os.OsEnviron.Copy(Names, Values);
  Put('SERVER_SOFTWARE', VersionString);
  Put('SERVER_NAME', HttpServerOf.ServerName);
  Put('GATEWAY_INTERFACE', 'CGI/1.1');
  Put('SERVER_PROTOCOL', FProtocolVersion);
  Put('SERVER_PORT', IntToStr(HttpServerOf.ServerPort));
  Put('REQUEST_METHOD', FCommand);
  Text := UrlParser.Unquote(Rest);
  Put('PATH_INFO', Text);
  Put('PATH_TRANSLATED', TranslatePath(Text));
  Put('SCRIPT_NAME', ScriptName);
  Put('QUERY_STRING', Query);
  Put('REMOTE_ADDR', ClientAddress.Host);
  Words := StringX.PythonSplit(FHeaders.Get('authorization'), True);
  if Length(Words) = 2 then
  begin
    Put('AUTH_TYPE', Words[0]);
    if HtmlParser.PyStrLower(Words[0]) = 'basic' then
    begin
      Decoded := '';
      HaveUser := True;
      try
        Decoded := StrOf(Binascii.A2bBase64(Words[1]));
      except
        on E: EBinasciiError do
          HaveUser := False;
        on E: EBinasciiValueError do
          HaveUser := False;
      end;
      { the name and the password must be ASCII }
      for I := 1 to Length(Decoded) do
        if Decoded[I] > #127 then
          HaveUser := False;
      User := SplitOn(Decoded, ':');
      if HaveUser and (Length(User) = 2) then
        Put('REMOTE_USER', User[0]);
    end;
  end;
  if FHeaders.Contains('content-type') then
    Put('CONTENT_TYPE', FHeaders.Get('content-type'))
  else
    { what a message is that says nothing about it }
    Put('CONTENT_TYPE', 'text/plain');
  SetFromHeader('CONTENT_LENGTH', 'content-length');
  SetFromHeader('HTTP_REFERER', 'referer');
  Text := '';
  for Item in FHeaders.GetAll('accept') do
    Text := Text + ',' + Item;
  { without the first comma }
  Put('HTTP_ACCEPT', Copy(Text, 2, MaxInt));
  SetFromHeader('HTTP_USER_AGENT', 'user-agent');
  Text := '';
  for Item in FHeaders.GetAll('cookie') do
    { an empty one does not count }
    if Item <> '' then
      Text := Text + ', ' + Item;
  if Text <> '' then
    Put('HTTP_COOKIE', Copy(Text, 3, MaxInt));
  { Since we're setting the env in the parent, provide empty values to
    override previously set values }
  for Item in TStringArray.Create('QUERY_STRING', 'REMOTE_HOST',
    'CONTENT_LENGTH', 'HTTP_USER_AGENT', 'HTTP_COOKIE', 'HTTP_REFERER') do
    SetDefault(Item);
end;

{$IFDEF UNIX}
procedure TCGIHTTPRequestHandler.RunForked(const ScriptFile, Script,
  Query: string; const Names, Values: TStringArray);
var
  Args, Env: TStringArray;
  ArgPtrs, EnvPtrs: array of PChar;
  I, Pid, Status, ExitCode: Integer;
  User: Int64;
  Ready, NoRead, NoWrite: TFdArray;

  { the list of C strings that execve wants, with nil at its end }
  procedure ToPointers(const Texts: TStringArray; var P: array of PChar);
  var
    K: Integer;
  begin
    for K := 0 to High(Texts) do
      P[K] := PChar(Texts[K]);
    P[High(P)] := nil;
  end;

  { the child: becomes the script and does not come back }
  procedure RunChild;
  begin
    try
      { as another user the script can do less harm; only root may do it }
      FpSetuid(TUid(User));
      if FpDup2(RFile.Fileno, 0) < 0 then
        raise PyErrors.PyLastOSError;
      if FpDup2(WFile.Fileno, 1) < 0 then
        raise PyErrors.PyLastOSError;
      FpExecve(PChar(ScriptFile), @ArgPtrs[0], @EnvPtrs[0]);
      { only after an error }
      raise PyErrors.PyLastOSError(StringX.PythonReprStr(ScriptFile));
    except
      on E: Exception do
        Server.HandleError(Request, ClientAddress, E);
    end;
  end;

begin
  { Unix -- fork as we should }
  Args := TStringArray.Create(Script);
  { a query without = is an argument of the script, even an empty one }
  if Pos('=', Query) = 0 then
    Args := TStringArray.Create(Script, Query);
  User := NobodyUid;

  Env := nil;
  SetLength(Env, Length(Names));
  for I := 0 to High(Names) do
    Env[I] := Names[I] + '=' + Values[I];
  ArgPtrs := nil;
  EnvPtrs := nil;
  SetLength(ArgPtrs, Length(Args) + 1);
  SetLength(EnvPtrs, Length(Env) + 1);
  ToPointers(Args, ArgPtrs);
  ToPointers(Env, EnvPtrs);

  { Always flush before forking }
  WFile.Flush;
  Pid := Os.OsFork;
  if Pid = 0 then
    try
      RunChild;
    finally
      { at once, without the end of the program that is served }
      FpExit(127);
    end;

  { Parent }
  Os.OsWaitpid(Pid, 0, Status);
  { throw away additional data [see bug #427345] }
  repeat
    Select.SelectFds([RFile.Fileno], [], [], 0, True, Ready, NoRead,
      NoWrite);
    if Ready = nil then
      Break;
    { it is ready at the end of the data too }
    if RFile.Read(1) = nil then
      Break;
  until False;
  ExitCode := Os.OsWaitstatusToExitcode(Status);
  if ExitCode <> 0 then
    LogError('CGI script exit code ' + IntToStr(ExitCode));
end;
{$ENDIF}

procedure TCGIHTTPRequestHandler.RunSubprocess(const ScriptFile,
  Query: string; const Names, Values: TStringArray);
var
  CmdLine: TStringArray;
  Interp: string;
  NBytes, CurSize: Int64;
  Opt: TPopenOptions;
  P: TPopen;
  Data: RawByteString;
  HasData: Boolean;
  Ready, NoRead, NoWrite: TFdArray;
  Res: TCommunicateResult;

  { what is there of the next Count bytes }
  procedure ReadMore(Count: Int64);
  begin
    Data := Data + StrOf(RFile.Read(Count));
  end;

begin
  { Non-Unix -- use subprocess }
  CmdLine := TStringArray.Create(ScriptFile);
  if IsPython(ScriptFile) then
  begin
    Interp := FPythonExecutable;
    if EndsWith(HtmlParser.PyStrLower(Interp), 'w.exe') then
      { On Windows, use python.exe, not pythonw.exe }
      Interp := Copy(Interp, 1, Length(Interp) - 5) +
        Copy(Interp, Length(Interp) - 3, 4);
    CmdLine := TStringArray.Create(Interp, '-u', ScriptFile);
  end;
  if Pos('=', Query) = 0 then
  begin
    SetLength(CmdLine, Length(CmdLine) + 1);
    CmdLine[High(CmdLine)] := Query;
  end;
  LogMessage('command: ' + Subprocess.List2Cmdline(CmdLine));
  if not StringX.PythonInt(FHeaders.Get('content-length'), NBytes) then
    NBytes := 0;
  Opt := Subprocess.PopenOptions;
  Opt.Stdin := Subprocess.StdPipe;
  Opt.Stdout := Subprocess.StdPipe;
  Opt.Stderr := Subprocess.StdPipe;
  Opt.EnvNames := Names;
  Opt.EnvValues := Values;
  Opt.HasEnv := True;
  P := TPopen.Create(CmdLine, Opt);
  try
    Data := '';
    HasData := (HtmlParser.PyStrLower(FCommand) = 'post') and (NBytes > 0);
    if HasData then
    begin
      CurSize := 0;
      ReadMore(Math.Min(NBytes, MIN_READ_BUF_SIZE));
      while (Length(Data) < NBytes) and (Length(Data) <> CurSize) do
      begin
        CurSize := Length(Data);
        { This is a geometric increase in read size (never more than
          doubling out the current length of data per loop iteration). }
        try
          ReadMore(Math.Min(CurSize, NBytes - CurSize));
        except
          on E: EPyTimeoutError do
            Break;
        end;
      end;
    end;
    { throw away additional data [see bug #427345] }
    repeat
      Select.SelectFds([Connection.Fileno], [], [], 0, True, Ready,
        NoRead, NoWrite);
      if Ready = nil then
        Break;
      if Connection.Recv(1) = nil then
        Break;
    until False;
    Res := P.Communicate(Data, HasData, 0, False);
    WFile.Write(BytesOf(Res.Stdout));
    if Res.Stderr <> '' then
      LogError(StringX.PythonReprBytes(Res.Stderr));
    if P.ReturnCode < 0 then
      { a signal ended it }
      LogError('CGI script exit status -0x' +
        LowerCase(IntToHex(-P.ReturnCode, 1)))
    else if P.ReturnCode > 0 then
      LogError('CGI script exit status 0x' +
        LowerCase(IntToHex(P.ReturnCode, 1)))
    else
      LogMessage('CGI script exited OK');
  finally
    P.Free;
  end;
end;

{ ---- the command line ---- }

{ _get_best_family }
function BestFamily(const Bind: string; Port: Integer;
  out Address: TSockAddress): Integer;
var
  Infos: TAddrInfoArray;
begin
  if Bind = '' then
    Infos := SocketX.GetAddrInfoAny(IntToStr(Port), 0, SOCK_STREAM, 0,
      AI_PASSIVE)
  else
    Infos := SocketX.GetAddrInfo(Bind, Port, 0, SOCK_STREAM, 0, AI_PASSIVE);
  { the first one is the one that the system prefers }
  Address := Infos[0].Addr;
  Result := Infos[0].Family;
end;

constructor TCommandServer.Create(const Options: THTTPServerOptions);
var
  Address: TSockAddress;
begin
  { InitAttributes needs it, before the socket is made }
  FFamily := BestFamily(Options.Bind, Options.Port, Address);
  FDirectory := Options.Directory;
  FProtocol := Options.Protocol;
  inherited Create(Address, Options.HandlerClass);
end;

procedure TCommandServer.InitAttributes;
begin
  inherited InitAttributes;
  AddressFamily := FFamily;
end;

procedure TCommandServer.Print(const Text: string);
begin
  WriteLn(Text);
  Flush(Output);
end;

{ ensure dual-stack is not disabled; ref #38907 }
procedure TCommandServer.ServerBind;
begin
  try
    Socket.SetSockOpt(IPPROTO_IPV6, IPV6_V6ONLY, 0);
  except
    { suppress exception when protocol is IPv4 }
    on Exception do
      ;
  end;
  inherited ServerBind;
end;

procedure TCommandServer.FinishRequest(Request: TServerRequest;
  const ClientAddress: TSockAddress);
var
  Handler: TBaseRequestHandler;
begin
  Handler := RequestHandlerClass.Create(Request, ClientAddress, Self);
  try
    if Handler is TBaseHTTPRequestHandler then
      TBaseHTTPRequestHandler(Handler).ProtocolVersion := FProtocol;
    if Handler is TSimpleHTTPRequestHandler then
      TSimpleHTTPRequestHandler(Handler).Directory := FDirectory;
    Handler.Run;
  finally
    Handler.Free;
  end;
end;

procedure TCommandServer.ServiceActions;
begin
  inherited ServiceActions;
  { raises KeyboardInterrupt after Ctrl-C }
  Signal.SignalCheckSignals;
end;

procedure TCommandServer.ServeUntilInterrupt(const PollInterval: Double);
var
  Address: TSockAddress;
  UrlHost: string;
begin
  Address := Socket.GetSockName;
  UrlHost := Address.Host;
  if Pos(':', UrlHost) > 0 then
    UrlHost := '[' + UrlHost + ']';
  Print(Format('Serving HTTP on %s port %d (http://%s:%d/) ...',
    [Address.Host, Address.Port, UrlHost, Address.Port]));
  try
    ServeForever(PollInterval);
  except
    on ESignalKeyboardInterrupt do
      Print(#10'Keyboard interrupt received, exiting.');
  end;
end;

function HttpServerOptions(const Args: array of string): THTTPServerOptions;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  A: TArgument;
  List: TStringArray;
  I: Integer;
begin
  Result := Default(THTTPServerOptions);
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Parser := TArgumentParser.Create('server.py');
  try
    A := Parser.AddArgument('--cgi');
    A.Action := aaStoreTrue;
    A.HelpText := 'run as CGI server';
    A := Parser.AddArgument(['-b', '--bind']);
    A.Metavar := 'ADDRESS';
    A.HelpText := 'bind to this address (default: all interfaces)';
    A := Parser.AddArgument(['-d', '--directory']);
    A.DefaultValue := Os.OsGetcwd;
    A.DefaultSet := True;
    A.HelpText := 'serve this directory (default: current directory)';
    A := Parser.AddArgument(['-p', '--protocol']);
    A.Metavar := 'VERSION';
    A.DefaultValue := 'HTTP/1.0';
    A.DefaultSet := True;
    A.HelpText := 'conform to this HTTP version (default: %(default)s)';
    A := Parser.AddArgument('port');
    A.DefaultValue := '8000';
    A.DefaultSet := True;
    A.ArgType := atInteger;
    A.Nargs := anOptional;
    A.HelpText := 'bind to this port (default: %(default)s)';
    Options := Parser.ParseArgs(List);
    Result.Bind := Options.GetString('bind');
    Result.Directory := Options.GetString('directory');
    Result.Protocol := Options.GetString('protocol');
    Result.Port := Options.GetInteger('port');
    if Options.GetBoolean('cgi') then
      Result.HandlerClass := TCGIHTTPRequestHandler
    else
      Result.HandlerClass := TSimpleHTTPRequestHandler;
  finally
    Options.Free;
    Parser.Free;
  end;
end;

procedure HttpServerMain;
var
  Args: TStringArray;
  Server: TCommandServer;
  I: Integer;
  Name: string;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  try
    { from now on Ctrl-C is noticed by SignalCheckSignals }
    Signal.SignalCheckSignals;
    Server := TCommandServer.Create(HttpServerOptions(Args));
    try
      Server.ServeUntilInterrupt;
      Server.ServerClose;
    finally
      Server.Free;
    end;
  except
    { -h: the help is the output }
    on E: EArgParseHelp do
      Write(StringReplace(E.Message, #10, LineEnding, [rfReplaceAll]));
    { wrong options: code 2, as argparse does it }
    on E: EArgumentError do
    begin
      Write(ErrOutput, StringReplace(E.StderrText, #10, LineEnding,
        [rfReplaceAll]));
      ExitCode := 2;
    end;
    { all others as the last line of a traceback }
    on E: Exception do
    begin
      Name := E.ClassName;
      if E is EPyError then
        Name := EPyError(E).PyName;
      WriteLn(ErrOutput, Name + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end;

end.
