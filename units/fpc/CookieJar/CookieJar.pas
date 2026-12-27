unit CookieJar;

{ CookieJar - Free Pascal port of Python's http.cookiejar.

  Translated from CPython Lib/http/cookiejar.py (v3.12.13), per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

    Jar := TCookieJar.Create;
    Opener := UrlRequest.BuildOpener([THTTPCookieProcessor.Create(Jar)]);
    Resp := Opener.Open('https://example.com/login');

  All of the module is here: the dates, the parsers of the Netscape and the
  RFC 2965 headers, Cookie, CookiePolicy, DefaultCookiePolicy, CookieJar,
  FileCookieJar, LWPCookieJar and MozillaCookieJar. The jars descend from
  TCookieJarBase of UrlRequest, so THTTPCookieProcessor takes them.

  Adaptations:
  - A text that can be None is a TCookieText: a string assigns to it, and
    NoText is None. A version or an expiry time of None is NoNumber.
  - The value of a cookie-attribute is a TCookieAttr: None, a text or the
    number of parse_ns_headers' expires.
  - A jar owns its cookies: SetCookie and SetCookieIfOk take the cookie
    over, and what Cookies returns is valid until the jar changes. The
    cookies of MakeCookies are the caller's.
  - A policy given to a jar stays the caller's. Without one the jar makes a
    TDefaultCookiePolicy of its own. The keyword arguments of
    DefaultCookiePolicy are properties and fields, with the same defaults.
  - Secure and Discard are Booleans. Python keeps the text of 'secure=x',
    which is true as well.
  - A cookie without a path in a Set-Cookie3 file gets '' instead of None.
  - Whole numbers that Int64 cannot hold (a version, Max-Age) become the
    nearest Int64.
  - The functions of the module that may return None are Boolean, with the
    result in an out parameter.
  - The debug variable, which logs each decision, is CookieDebugHook. Give
    it a procedure that hands the lines to a logger, or prints them.
    The headers are shown as they are, where Python makes encoded words of
    those that are not ASCII.
  - The warning for an unexpected error ('http.cookiejar bug!') has the name
    and text of the error where Python has a traceback.
  - time.time() is CookieTimeHook, if that is set. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, HttpClient, UrlRequest;

const
  { None as a version or as an expiry time }
  NoNumber = Low(Int64);

  HttpOnlyAttr = 'HTTPOnly';
  HttpOnlyPrefix = '#HttpOnly_';
  DefaultHttpPort = '80';
  MissingFilenameText = 'a filename was not supplied (nor was the CookieJar ' +
    'instance initialised with one)';

  { for StrictNsDomain }
  DomainStrictNoDots = 1;
  DomainStrictNonDomain = 2;
  DomainRFC2965Match = 4;
  DomainLiberal = 0;
  DomainStrict = DomainStrictNoDots or DomainStrictNonDomain;

type
  { a text or None }
  TCookieText = record
    IsSet: Boolean;
    Text: string;
    class operator := (const S: string): TCookieText;
    { 'None' for None, as str() has it }
    function ToStr: string;
    function Repr: string;
  end;

  TCookieAttrKind = (caNone, caText, caNumber);

  { the name and the value of a cookie-attribute }
  TCookieAttr = record
    Name: string;
    Kind: TCookieAttrKind;
    Text: string;
    Number: Int64;
    { 'None' for None, as str() has it }
    function ToStr: string;
    function Repr: string;
  end;
  TCookieAttrs = array of TCookieAttr;
  TCookieAttrLists = array of TCookieAttrs;

  { the attributes that the standards name; saNone is any other }
  TCookieStandard = (saNone, saVersion, saExpires, saMaxAge, saDomain, saPath,
    saPort, saComment, saCommentUrl, saDiscard, saSecure);

  { what _normalized_cookie_tuples makes of the attributes of a cookie }
  TCookieTuple = record
    { the name and the value of the cookie }
    Pair: TCookieAttr;
    Standard: array[TCookieStandard] of TCookieAttr;
    Present: array[TCookieStandard] of Boolean;
    Rest: TCookieAttrs;
  end;

  { Cookie }
  TCookie = class
  private
    FRest: TCookieAttrs;
    function IndexOf(const AName: string): Integer;
  public
    { NoNumber for None }
    Version: Int64;
    Name: string;
    Value: TCookieText;
    Port: TCookieText;
    PortSpecified: Boolean;
    Domain: string;
    DomainSpecified: Boolean;
    DomainInitialDot: Boolean;
    Path: string;
    PathSpecified: Boolean;
    Secure: Boolean;
    { seconds since 1970; NoNumber for None }
    Expires: Int64;
    Discard: Boolean;
    Comment: TCookieText;
    CommentUrl: TCookieText;
    Rfc2109: Boolean;
    constructor Create(AVersion: Int64; const AName: string;
      const AValue, APort: TCookieText; APortSpecified: Boolean;
      const ADomain: string; ADomainSpecified, ADomainInitialDot: Boolean;
      const APath: string; APathSpecified: Boolean; ASecure: Boolean;
      const AExpires: Int64; ADiscard: Boolean;
      const AComment, ACommentUrl: TCookieText; const ARest: TCookieAttrs;
      ARfc2109: Boolean = False);
    { a session cookie with the values that a plain Netscape cookie has }
    constructor Create(const AName: string; const AValue: TCookieText;
      const ADomain: string; const APath: string = '/');
    function HasNonstandardAttr(const AName: string): Boolean;
    { False if there is none by this name }
    function TryGetNonstandardAttr(const AName: string;
      out AValue: TCookieText): Boolean;
    procedure SetNonstandardAttr(const AName: string;
      const AValue: TCookieText);
    function IsExpired: Boolean;
    function IsExpired(const Now: Double): Boolean;
    { str() }
    function AsString: string;
    function Repr: string;
    property Rest: TCookieAttrs read FRest;
  end;

  TCookieArray = array of TCookie;

  { rfc2109_as_netscape: cuAuto is None, which stands for not Rfc2965 }
  TCookieAuto = (cuAuto, cuNo, cuYes);

  { CookiePolicy }
  TCookiePolicy = class
  protected
    { the time of the request in hand, set by the jar }
    FNow: Int64;
  public
    Netscape: Boolean;
    Rfc2965: Boolean;
    HideCookie2: Boolean;
    Rfc2109AsNetscape: TCookieAuto;
    constructor Create;
    { may the server set the cookie? }
    function SetOk(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual; abstract;
    { may the cookie be sent to the server? }
    function ReturnOk(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual; abstract;
    function DomainReturnOk(const Domain: string; Req: TUrlRequest): Boolean;
      virtual;
    function PathReturnOk(const Path: string; Req: TUrlRequest): Boolean;
      virtual;
  end;

  { DefaultCookiePolicy }
  TDefaultCookiePolicy = class(TCookiePolicy)
  private
    FBlocked, FAllowed: TStringArray;
    FHasAllowed: Boolean;
  public
    StrictDomain: Boolean;
    StrictRfc2965Unverifiable: Boolean;
    StrictNsUnverifiable: Boolean;
    StrictNsDomain: Integer;
    StrictNsSetInitialDollar: Boolean;
    StrictNsSetPath: Boolean;
    SecureProtocols: TStringArray;
    constructor Create;
    function BlockedDomains: TStringArray;
    procedure SetBlockedDomains(const Domains: array of string);
    function IsBlocked(const Domain: string): Boolean;
    { False for None: every domain is allowed }
    function AllowedDomains(out Domains: TStringArray): Boolean;
    procedure SetAllowedDomains(const Domains: array of string);
    { set_allowed_domains(None) }
    procedure AllowAllDomains;
    function IsNotAllowed(const Domain: string): Boolean;
    function IsRefused(const Domain: string): Boolean;

    function SetOk(Cookie: TCookie; Req: TUrlRequest): Boolean; override;
    function SetOkVersion(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function SetOkVerifiability(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function SetOkName(Cookie: TCookie; Req: TUrlRequest): Boolean; virtual;
    function SetOkPath(Cookie: TCookie; Req: TUrlRequest): Boolean; virtual;
    function SetOkDomain(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function SetOkPort(Cookie: TCookie; Req: TUrlRequest): Boolean; virtual;

    function ReturnOk(Cookie: TCookie; Req: TUrlRequest): Boolean; override;
    function ReturnOkVersion(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function ReturnOkVerifiability(Cookie: TCookie; Req: TUrlRequest):
      Boolean; virtual;
    function ReturnOkSecure(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function ReturnOkExpires(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function ReturnOkPort(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function ReturnOkDomain(Cookie: TCookie; Req: TUrlRequest): Boolean;
      virtual;
    function DomainReturnOk(const Domain: string; Req: TUrlRequest): Boolean;
      override;
    function PathReturnOk(const Path: string; Req: TUrlRequest): Boolean;
      override;
  end;

  TCookiePathNode = record
    Path: string;
    Items: TCookieArray;
  end;

  TCookieDomainNode = record
    Domain: string;
    Paths: array of TCookiePathNode;
  end;

  TCookieDomainNodes = array of TCookieDomainNode;

  { CookieJar }
  TCookieJar = class(TCookieJarBase)
  private
    FPolicy, FOwnPolicy: TCookiePolicy;
    FNodes: TCookieDomainNodes;
    FNow: Int64;
    FLock: TRTLCriticalSection;
    procedure StartRequest;
    function IndexOfDomain(const Domain: string): Integer;
    function IndexOfPath(D: Integer; const Path: string): Integer;
    function NormalizedTuple(const Attrs: TCookieAttrs;
      out T: TCookieTuple): Boolean;
    function CookieFromTuple(const T: TCookieTuple; Req: TUrlRequest):
      TCookie;
    function CookiesFromAttrLists(const Lists: TCookieAttrLists;
      Req: TUrlRequest): TCookieArray;
    function CookiesForRequest(Req: TUrlRequest): TCookieArray;
    function CookieAttrs(var List: TCookieArray): TStringArray;
    procedure ProcessRfc2109(const List: TCookieArray);
    function GetCount: Integer;
  protected
    { the name of the class for str() and repr() }
    function PyClass: string; virtual;
  public
    { nil for a TDefaultCookiePolicy, which the jar owns }
    constructor Create(APolicy: TCookiePolicy = nil);
    destructor Destroy; override;
    procedure SetPolicy(APolicy: TCookiePolicy);
    { sets the Cookie header of the request }
    procedure AddCookieHeader(Req: TUrlRequest); override;
    { stores the cookies of the response that the policy accepts }
    procedure ExtractCookies(Resp: TUrlResponse; Req: TUrlRequest);
      override;
    procedure ExtractCookies(Headers: THTTPMessage; Req: TUrlRequest);
    { the cookies of the response; the caller frees them }
    function MakeCookies(Resp: TUrlResponse; Req: TUrlRequest):
      TCookieArray;
    function MakeCookies(Headers: THTTPMessage; Req: TUrlRequest):
      TCookieArray;
    { these two take the cookie over; one that the policy refuses is freed }
    procedure SetCookieIfOk(Cookie: TCookie; Req: TUrlRequest);
    procedure SetCookie(Cookie: TCookie);
    { KeyError if there is none to clear }
    procedure Clear;
    procedure Clear(const Domain: string);
    procedure Clear(const Domain, Path: string);
    procedure Clear(const Domain, Path, Name: string);
    procedure ClearSessionCookies;
    procedure ClearExpiredCookies;
    { all of them, in the order of iter() }
    function Cookies: TCookieArray;
    { the cookie, or nil (a Pascal addition) }
    function Find(const Domain, Path, Name: string): TCookie;
    { str() }
    function AsString: string;
    function Repr: string;
    property Policy: TCookiePolicy read FPolicy write SetPolicy;
    { len() }
    property Count: Integer read GetCount;
  end;

  ELoadError = class(EPyOSError)
  public
    function PyName: string; override;
  end;

  { FileCookieJar. A file name of '' is None. }
  TFileCookieJar = class(TCookieJar)
  protected
    function PyClass: string; override;
    procedure ReallyLoad(F: TTextIOWrapper; const AFileName: string;
      IgnoreDiscard, IgnoreExpires: Boolean); virtual;
    { the whole file as a text }
    function Dump(IgnoreDiscard, IgnoreExpires: Boolean): string; virtual;
    function NeedName(const AFileName: string): string;
  public
    FileName: string;
    DelayLoad: Boolean;
    constructor Create(const AFileName: string = '';
      ADelayLoad: Boolean = False; APolicy: TCookiePolicy = nil);
    procedure Save(const AFileName: string = '';
      IgnoreDiscard: Boolean = False; IgnoreExpires: Boolean = False);
    procedure Load(const AFileName: string = '';
      IgnoreDiscard: Boolean = False; IgnoreExpires: Boolean = False);
    { clears the jar and loads the file; on an OSError the jar stays as it
      was }
    procedure Revert(const AFileName: string = '';
      IgnoreDiscard: Boolean = False; IgnoreExpires: Boolean = False);
  end;

  { LWPCookieJar: lines of 'Set-Cookie3: ...' }
  TLWPCookieJar = class(TFileCookieJar)
  protected
    function PyClass: string; override;
    procedure ReallyLoad(F: TTextIOWrapper; const AFileName: string;
      IgnoreDiscard, IgnoreExpires: Boolean); override;
    function Dump(IgnoreDiscard, IgnoreExpires: Boolean): string; override;
  public
    function AsLwpStr(IgnoreDiscard: Boolean = True;
      IgnoreExpires: Boolean = True): string;
  end;

  { MozillaCookieJar: cookies.txt, as curl and wget use it }
  TMozillaCookieJar = class(TFileCookieJar)
  protected
    function PyClass: string; override;
    procedure ReallyLoad(F: TTextIOWrapper; const AFileName: string;
      IgnoreDiscard, IgnoreExpires: Boolean); override;
    function Dump(IgnoreDiscard, IgnoreExpires: Boolean): string; override;
  end;

  TCookieDebugProc = procedure(const Line: string);
  TCookieTimeFunc = function: Double;

var
  { if set, the time instead of time.time() }
  CookieTimeHook: TCookieTimeFunc = nil;
  { http.cookiejar.debug: gets a line for each decision, if it is set }
  CookieDebugHook: TCookieDebugProc = nil;

{ None as a text }
function NoText: TCookieText;

{ '1994-11-24 08:49:37Z' }
function Time2IsoZ: string;
function Time2IsoZ(const T: Double): string;
{ 'Thu, 24-Nov-1994 08:49:37 GMT' }
function Time2Netscape: string;
function Time2Netscape(const T: Double): string;
{ the offset of 'GMT', '-0800' and such in seconds }
function OffsetFromTzString(const Tz: string; out Offset: Integer): Boolean;
{ seconds since 1970 of an HTTP date and of an ISO 8601 date }
function Http2Time(const Text: string; out T: Int64): Boolean;
function Iso2Time(const Text: string; out T: Int64): Boolean;

{ ('foo="bar"; port="80,81"; discard, bar=baz') gives a list for foo and one
  for bar }
function SplitHeaderWords(const HeaderValues: TStringArray):
  TCookieAttrLists;
function JoinHeaderWords(const Lists: TCookieAttrLists): string;
function ParseNsHeaders(const NsHeaders: TStringArray): TCookieAttrLists;

{ is the text a host domain name? }
function IsHDN(const Text: string): Boolean;
function DomainMatch(const HostA, HostB: string): Boolean;
function UserDomainMatch(const HostA, HostB: string): Boolean;
function RequestHost(Req: TUrlRequest): string;
procedure EffRequestHost(Req: TUrlRequest; out ReqHost, Erhn: string);
function RequestPath(Req: TUrlRequest): string;
{ False for a port that is not a number }
function RequestPort(Req: TUrlRequest; out Port: string): Boolean;
function EscapePath(const Path: string): string;
{ '.acme.com' for 'www.acme.com' }
function Reach(const Host: string): string;
function IsThirdParty(Req: TUrlRequest): Boolean;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF}
  Math, StrUtils, Re, StringX, HtmlParser, Csv, TimeX, UrlParser, Warnings;

const
  NetscapeHeaderText = '# Netscape HTTP Cookie File'#10 +
    '# http://curl.haxx.se/rfc/cookie_spec.html'#10 +
    '# This is a generated file!  Do not edit.'#10#10;
  WeekDays: array[0..6] of string[3] = ('Mon', 'Tue', 'Wed', 'Thu', 'Fri',
    'Sat', 'Sun');
  Months: array[1..12] of string[3] = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
  HttpPathSafe = '%/;:@&=+$,!~*''()';

{ ---- small helpers ---- }

function StartsWith(const Sub, S: string): Boolean;
begin
  { the part to look for comes first here, unlike in ConfigParserX }
  Result := Copy(S, 1, Length(Sub)) = Sub;
end;

function EndsWith(const Sub, S: string): Boolean;
begin
  Result := (Length(Sub) <= Length(S)) and
    (Copy(S, Length(S) - Length(Sub) + 1, Length(Sub)) = Sub);
end;

{ S.split(Sep): one part more than there are separators }
function SplitAt(const S: string; Sep: Char): TStringArray;
var
  I, N, Start: Integer;
begin
  Result := nil;
  SetLength(Result, 1);
  N := 0;
  Start := 1;
  for I := 1 to Length(S) do
    if S[I] = Sep then
    begin
      { each separator ends one part }
      Result[N] := Copy(S, Start, I - Start);
      Start := I + 1;
      Inc(N);
      SetLength(Result, N + 1);
    end;
  Result[N] := Copy(S, Start, MaxInt);
end;

function CookieTime: Double;
begin
  { a hook lets tests set the clock }
  if CookieTimeHook <> nil then
    Result := CookieTimeHook()
  else
    Result := TimeX.PyTime;
end;

procedure Append(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure Append(var A: TCookieArray; Cookie: TCookie);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Cookie;
end;

procedure Append(var A: TCookieAttrs; const Attr: TCookieAttr);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Attr;
end;

procedure FreeCookies(var A: TCookieArray);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    A[I].Free;
  A := nil;
end;

{ the length of the white space at byte I of S, 0 if there is none }
function SpaceLen(const S: string; I: Integer): Integer;
var
  Cp: Integer;
begin
  { the length comes back in Result }
  if not StringX.FmtUtf8Decode(S, I, Cp, Result) then
    Exit(0);
  case Cp of
    9..13, 28..32, $85, $A0, $1680, $2000..$200A, $2028, $2029, $202F,
      $205F, $3000: ;
  else
    { not white space }
    Result := 0;
  end;
end;

function LStrip(const S: string): string;
var
  I, N: Integer;
begin
  I := 1;
  while I <= Length(S) do
  begin
    N := SpaceLen(S, I);
    if N = 0 then
      Break;
    Inc(I, N);
  end;
  Result := Copy(S, I, MaxInt);
end;

function RStrip(const S: string): string;
var
  I, Last: Integer;
begin
  Last := Length(S);
  while Last > 0 do
  begin
    { go back to the first byte of the last character }
    I := Last;
    while (I > 1) and (Ord(S[I]) and $C0 = $80) do
      Dec(I);
    if SpaceLen(S, I) <> Last - I + 1 then
      Break;
    Last := I - 1;
  end;
  Result := Copy(S, 1, Last);
end;

function Strip(const S: string): string;
begin
  Result := RStrip(LStrip(S));
end;

function Lower(const S: string): string;
begin
  Result := HtmlParser.PyStrLower(S);
end;

{ int(S); a number too large for Int64 becomes the nearest one. NoNumber
  itself is not reached. }
function TryInt(const S: string; out V: Int64): Boolean;
var
  T: string;
begin
  T := Strip(S);
  try
    Result := StringX.PythonInt(T, V);
  except
    on EPyOverflowError do
    begin
      Result := True;
      if T[1] = '-' then
        { Low(Int64) itself stands for None }
        V := Low(Int64) + 1
      else
        V := High(Int64);
    end;
  end;
end;

{ the sum of two numbers, held within Int64 }
function AddHeld(A, B: Int64): Int64;
begin
  { checked before adding, as the sum would wrap round }
  if (B > 0) and (A > High(Int64) - B) then
    Result := High(Int64)
  else if (B < 0) and (A < Low(Int64) + 1 - B) then
    Result := Low(Int64) + 1
  else
    Result := A + B;
end;

{ int(V); beyond Int64 it is the nearest one }
function HeldTrunc(const V: Double): Int64;
begin
  { before any comparison, for processors differ in what a NaN does there }
  { DOWNPORT: raise -> error code }
  if Math.IsNan(V) then
    raise EPyValueError.Create('cannot convert float NaN to integer');
  if Math.IsInfinite(V) then
    raise EPyOverflowError.Create('cannot convert float infinity to integer');
  if V >= 9223372036854775807.0 then
    Result := High(Int64)
  else if V <= -9223372036854775807.0 then
    Result := Low(Int64) + 1
  else
    Result := Trunc(V);
end;

function Search(const Pattern, S: string; Flags: Integer = 0): Boolean;
var
  M: TReMatch;
begin
  M := Re.ReSearch(Pattern, S, Flags);
  Result := M <> nil;
  { only the answer matters, not the match }
  M.Free;
end;

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function NumberText(V: Int64): string;
begin
  if V = NoNumber then
    Result := 'None'
  else
    Result := IntToStr(V);
end;

function NoText: TCookieText;
begin
  Result.IsSet := False;
  Result.Text := '';
end;

class operator TCookieText.:= (const S: string): TCookieText;
begin
  Result.IsSet := True;
  Result.Text := S;
end;

function TCookieText.ToStr: string;
begin
  if IsSet then
    Result := Text
  else
    Result := 'None';
end;

function TCookieText.Repr: string;
begin
  if IsSet then
    Result := StringX.PythonReprStr(Text)
  else
    Result := 'None';
end;

function TCookieAttr.ToStr: string;
begin
  case Kind of
    caText: Result := Text;
    caNumber: Result := IntToStr(Number);
  else
    Result := 'None';
  end;
end;

function TCookieAttr.Repr: string;
begin
  if Kind = caText then
    Result := StringX.PythonReprStr(Text)
  else
    Result := ToStr;
end;

function TextAttr(const Name, Value: string): TCookieAttr;
begin
  Result.Name := Name;
  Result.Kind := caText;
  Result.Text := Value;
  Result.Number := 0;
end;

function NoneAttr(const Name: string): TCookieAttr;
begin
  { no text and no number }
  Result.Name := Name;
  Result.Kind := caNone;
  Result.Text := '';
  Result.Number := 0;
end;

function MakeAttr(const Name: string; const Value: TCookieText):
  TCookieAttr;
begin
  if Value.IsSet then
    Result := TextAttr(Name, Value.Text)
  else
    Result := NoneAttr(Name);
end;

function AttrText(const A: TCookieAttr): TCookieText;
begin
  if A.Kind = caNone then
    Result := NoText
  else
    { a number as its digits }
    Result := A.ToStr;
end;

{ _warn_unhandled_exception }
procedure WarnUnhandled(E: Exception);
var
  PyName: string;
begin
  if E is EPyError then
    PyName := EPyError(E).PyName
  else
    PyName := E.ClassName;
  Warnings.Warn('http.cookiejar bug!'#10 + PyName + ': ' + E.Message,
    EUserWarning);
end;

{ ---- dates ---- }

{ days since 1970 }
function DaysFromCivil(Y: Int64; M, D: Integer): Int64;
var
  Era, Yoe, Doy: Int64;
begin
  if M <= 2 then
    { the year begins in March here, so that a leap day is its last }
    Dec(Y);
  Era := Y div 400;
  Yoe := Y - Era * 400;
  { days since the first of March; 153 days are five months }
  Doy := (153 * ((M + 9) mod 12) + 2) div 5 + D - 1;
  { 146097 days are 400 years, 719468 the days from the year 0 to 1970 }
  Result := Era * 146097 + Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy -
    719468;
end;

type
  TCivil = record
    Year: Int64;
    Month, Day, Hour, Minute, Second, WeekDay: Integer;
  end;

{ datetime.fromtimestamp(T, UTC) }
function CivilOf(const T: Double): TCivil;
var
  Secs, Days, Z, Era, Doe, Yoe, Doy, Mp: Int64;
  Frac: Double;
begin
  { the years 1 to 9999, as with datetime }
  if (T >= 253402300800.0) or (T < -62135596800.0) then
  begin
    { DOWNPORT: raise -> error code }
    if Abs(T) >= 9.2e18 then
      raise EPyOverflowError.Create('timestamp out of range for platform ' +
        'time_t');
    Secs := Trunc(T);
    { about the year, for the message only }
    Z := Trunc(T / 31556952) + 1970;
    if (T < 0) and (Z > 0) then
      Z := 0
    else if (T > 0) and (Z < 10000) then
      Z := 10000;
    if Secs = 0 then
      Z := 0;
    raise EPyValueError.CreateFmt('year %d is out of range', [Z]);
  end;
  Secs := Trunc(T);
  Frac := T - Secs;
  { for times before 1970 round down, not towards zero }
  if Frac < 0 then
  begin
    Dec(Secs);
    Frac := Frac + 1;
  end;
  { datetime rounds to microseconds }
  if Round(Frac * 1000000) >= 1000000 then
    Inc(Secs);
  Days := Secs div 86400;
  Secs := Secs mod 86400;
  { the same for the days }
  if Secs < 0 then
  begin
    Dec(Days);
    Inc(Secs, 86400);
  end;
  Result.Hour := Secs div 3600;
  Result.Minute := Secs mod 3600 div 60;
  Result.Second := Secs mod 60;
  { 1970-01-01 was a Thursday }
  Result.WeekDay := ((Days + 3) mod 7 + 7) mod 7;
  { the way back: days since the first of March of the year 0 }
  Z := Days + 719468;
  Era := Z div 146097;
  Doe := Z - Era * 146097;
  { the year within 400 years, corrected for leap years }
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  { the month counted from March }
  Mp := (5 * Doy + 2) div 153;
  Result.Day := Doy - (153 * Mp + 2) div 5 + 1;
  Result.Month := (Mp + 2) mod 12 + 1;
  Result.Year := Yoe + Era * 400;
  { January and February belong to the next year }
  if Result.Month <= 2 then
    Inc(Result.Year);
end;

function Time2IsoZ: string;
begin
  Result := Time2IsoZ(CookieTime);
end;

function Time2IsoZ(const T: Double): string;
var
  C: TCivil;
begin
  C := CivilOf(T);
  Result := Format('%.4d-%.2d-%.2d %.2d:%.2d:%.2dZ', [C.Year, C.Month,
    C.Day, C.Hour, C.Minute, C.Second]);
end;

function Time2Netscape: string;
begin
  Result := Time2Netscape(CookieTime);
end;

function Time2Netscape(const T: Double): string;
var
  C: TCivil;
begin
  C := CivilOf(T);
  Result := Format('%s, %.2d-%s-%.4d %.2d:%.2d:%.2d GMT', [
    WeekDays[C.WeekDay], C.Day, Months[C.Month], C.Year, C.Hour, C.Minute,
    C.Second]);
end;

{ _timegm. A day above the length of the month counts on, as timegm has
  it. }
function TryTimeGm(Year: Int64; Mon, Day, Hour, Min, Sec: Integer;
  out T: Int64): Boolean;
begin
  { 24 hours and 61 seconds are let through, as in Python }
  Result := (Year >= 1970) and (Mon >= 1) and (Mon <= 12) and (Day >= 1) and
    (Day <= 31) and (Hour >= 0) and (Hour <= 24) and (Min >= 0) and
    (Min <= 59) and (Sec >= 0) and (Sec <= 61);
  T := 0;
  if Result then
    T := (DaysFromCivil(Year, Mon, 1) + Day - 1) * 86400 + Hour * 3600 +
      Min * 60 + Sec;
end;

function OffsetFromTzString(const Tz: string; out Offset: Integer): Boolean;
var
  M: TReMatch;
begin
  Offset := 0;
  { names for the zone without an offset }
  if (Tz = 'GMT') or (Tz = 'UTC') or (Tz = 'UT') or (Tz = 'Z') then
    Exit(True);
  { hours, with or without minutes and a sign }
  M := Re.ReSearch('^([-+])?(\d\d?):?(\d\d)?$', Tz, RE_ASCII);
  Result := M <> nil;
  if Result then
    try
      Offset := 3600 * StrToInt(M.Group(2));
      if M.Start(3) >= 0 then
        Inc(Offset, 60 * StrToInt(M.Group(3)));
      { the sign counts for hours and minutes together }
      if (M.Start(1) >= 0) and (M.Group(1) = '-') then
        Offset := -Offset;
    finally
      M.Free;
    end;
end;

{ the group as an int, 0 for None. A fraction is an error of int(), which
  http2time and iso2time let out. }
function GroupInt(M: TReMatch; Idx: Integer): Int64;
begin
  Result := 0;
  if M.Start(Idx) < 0 then
    Exit;
  if not TryInt(M.Group(Idx), Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      StringX.PythonReprStr(M.Group(Idx)));
end;

{ _str2time. The groups of M are numbered in the arguments. }
function TimeOfGroups(M: TReMatch; GDay, GMon, GYear: Integer;
  out T: Int64): Boolean;
var
  Year, Mon, V, Cur, Tail, Back: Int64;
  I, Offset: Integer;
  Name: string;
begin
  Result := False;
  T := 0;
  Year := GroupInt(M, GYear);
  if Year > 9999 then
    Exit;

  { translate the name of the month to a number, unless it is one already }
  Mon := 0;
  Name := Lower(M.Group(GMon));
  for I := 1 to 12 do
    if SysUtils.LowerCase(Months[I]) = Name then
      Mon := I;
  if Mon = 0 then
  begin
    if not TryInt(Name, V) or (V < 1) or (V > 12) then
      Exit;
    Mon := V;
  end;

  if Year < 1000 then
  begin
    { find the "obvious" year }
    Cur := TimeX.LocalTime(CookieTime).TmYear;
    Tail := Cur mod 100;
    Back := Tail - Year;
    Year := Year + Cur - Tail;
    { more than 50 years away: take the century before or after }
    if Abs(Back) > 50 then
      if Back > 0 then
        Inc(Year, 100)
      else
        Dec(Year, 100);
  end;

  if not TryTimeGm(Year, Mon, GroupInt(M, GDay), GroupInt(M, 4),
    GroupInt(M, 5), GroupInt(M, 6), T) then
    Exit;

  { adjust the time with the time zone }
  { group 7 is the zone, and without it the time is UTC }
  if M.Start(7) >= 0 then
  begin
    if not OffsetFromTzString(UpperCase(M.Group(7)), Offset) then
    begin
      { an unknown zone makes the whole date invalid }
      T := 0;
      Exit;
    end;
    Dec(T, Offset);
  end;
  Result := True;
end;

function Http2Time(const Text: string; out T: Int64): Boolean;
const
  Strict = '^[SMTWF][a-z][a-z], (\d\d) ([JFMASOND][a-z][a-z]) ' +
    '(\d\d\d\d) (\d\d):(\d\d):(\d\d) GMT$';
  WeekDay = '^(?:Sun|Mon|Tue|Wed|Thu|Fri|Sat)[a-z]*,?\s*';
  Loose = '^(\d\d?)(?:\s+|[-\/])(\w+)(?:\s+|[-\/])(\d+)' +
    '(?:(?:\s+|:)(\d\d?):(\d\d)(?::(\d\d))?)?\s*' +
    '(?:([-+]?\d{2,4}|(?![APap][Mm]\b)[A-Za-z]+)\s*)?' +
    '(?:\(\w+\)\s*)?$';
var
  M: TReMatch;
  Mon, I: Integer;
  Clean: string;
begin
  { 0 also when the text is no date }
  T := 0;
  { the fast way for a text of the strict form }
  M := Re.ReSearch(Strict, Text, RE_ASCII);
  if M <> nil then
    try
      Mon := 0;
      { the name must be one of the twelve, the case does not matter }
      for I := 1 to 12 do
        if SysUtils.LowerCase(Months[I]) = SysUtils.LowerCase(M.Group(2))
        then
          Mon := I;
      if Mon = 0 then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create(StringX.PythonReprStr(
          SysUtils.LowerCase(M.Group(2))) + ' is not in list');
      Exit(TryTimeGm(GroupInt(M, 3), Mon, GroupInt(M, 1), GroupInt(M, 4),
        GroupInt(M, 5), GroupInt(M, 6), T));
    finally
      M.Free;
    end;

  { clean up; the weekday is of no use }
  Clean := Re.ReSub(WeekDay, '', LStrip(Text), 1, RE_IGNORECASE or RE_ASCII);
  M := Re.ReSearch(Loose, Clean, RE_ASCII);
  Result := M <> nil;
  if Result then
    try
      Result := TimeOfGroups(M, 1, 2, 3, T);
    finally
      M.Free;
    end;
end;

function Iso2Time(const Text: string; out T: Int64): Boolean;
const
  Pattern = '^(\d{4})[-\/]?(\d\d?)[-\/]?(\d\d?)' +
    '(?:(?:\s+|[-:Tt])(\d\d?):?(\d\d)(?::?(\d\d(?:\.\d*)?))?)?\s*' +
    '(?:([-+]?\d\d?:?(:?\d\d)?|Z|z)\s*)?$';
var
  M: TReMatch;
begin
  T := 0;
  M := Re.ReSearch(Pattern, LStrip(Text), RE_ASCII);
  Result := M <> nil;
  if Result then
    try
      Result := TimeOfGroups(M, 3, 2, 1, T);
    finally
      M.Free;
    end;
end;

{ ---- headers ---- }

{ matches Pattern at the start of Text; if so, takes the match away and gives
  its first group }
function TakeMatch(const Pattern: string; var Text: string;
  out Group: string): Boolean;
var
  M: TReMatch;
begin
  Group := '';
  M := Re.ReSearch(Pattern, Text);
  Result := M <> nil;
  if Result then
    try
      Group := M.Group(1);
      { ByteStart counts from 0 }
      Text := Copy(Text, 1, M.ByteStart) + Copy(Text, M.ByteEnd + 1, MaxInt);
    finally
      M.Free;
    end;
end;

function SplitHeaderWords(const HeaderValues: TStringArray):
  TCookieAttrLists;
const
  Token = '^\s*([^=\s;,]+)';
  QuotedValue = '^\s*=\s*\"([^\"\\]*(?:\\.[^\"\\]*)*)\"';
  PlainValue = '^\s*=\s*([^\s;,]*)';
var
  I: Integer;
  Text, Name, Value: string;
  Pairs: TCookieAttrs;

  procedure Flush;
  { the pairs collected so far become one list }
  begin
    if Pairs = nil then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Pairs;
    Pairs := nil;
  end;

begin
  Result := nil;
  for I := 0 to High(HeaderValues) do
  begin
    Text := HeaderValues[I];
    { a new header value starts a new list }
    Pairs := nil;
    while Text <> '' do
      { each round takes something away from the front }
      if TakeMatch(Token, Text, Name) then
      begin
        if TakeMatch(QuotedValue, Text, Value) then
          { the backslashes of a quoted value go away }
          Append(Pairs, TextAttr(Name, Re.ReSub('\\(.)', '\1', Value)))
        else if TakeMatch(PlainValue, Text, Value) then
          Append(Pairs, TextAttr(Name, RStrip(Value)))
        else
          { no value, a lone token }
          Append(Pairs, NoneAttr(Name));
      end
      else if StartsWith(',', LStrip(Text)) then
      begin
        { concatenated headers, as per RFC 2616 section 4.2 }
        Text := Copy(LStrip(Text), 2, MaxInt);
        Flush;
      end
      else
        { skip junk }
        Text := Re.ReSub('^[=\s;]*', '', Text);
    Flush;
  end;
end;

function JoinHeaderWords(const Lists: TCookieAttrLists): string;
var
  I, J: Integer;
  Attr, Part, V: string;
begin
  Result := '';
  for I := 0 to High(Lists) do
  begin
    Attr := '';
    for J := 0 to High(Lists[I]) do
    begin
      Part := Lists[I][J].Name;
      { a name without a value stands alone }
      if Lists[I][J].Kind <> caNone then
      begin
        V := Lists[I][J].ToStr;
        { quote whatever is more than letters, digits and underscores }
        if not Search('^\w+$', V) then
          V := '"' + Re.ReSub('([\"\\])', '\\\1', V) + '"';
        Part := Part + '=' + V;
      end;
      if J > 0 then
        Attr := Attr + '; ';
      Attr := Attr + Part;
    end;
    { an empty list leaves no trace }
    if Lists[I] = nil then
      Continue;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Attr;
  end;
end;

function StripQuotes(const S: string): string;
begin
  Result := S;
  { one at each end, whether they are a pair or not }
  if StartsWith('"', Result) then
    Delete(Result, 1, 1);
  if EndsWith('"', Result) then
    SetLength(Result, Length(Result) - 1);
end;

function ParseNsHeaders(const NsHeaders: TStringArray): TCookieAttrLists;
const
  KnownAttrs: array[0..6] of string = ('expires', 'domain', 'path', 'secure',
    { RFC 2109 attrs, which may turn up in Netscape cookies too }
    'version', 'port', 'max-age');
var
  I, J, P: Integer;
  VersionSet: Boolean;
  Params: TStringArray;
  Param, Key, Known: string;
  Attr: TCookieAttr;
  Pairs: TCookieAttrs;
begin
  Result := nil;
  for I := 0 to High(NsHeaders) do
  begin
    Pairs := nil;
    VersionSet := False;
    { an empty header has one empty parameter, which ends it }
    Params := SplitAt(NsHeaders[I], ';');
    for J := 0 to High(Params) do
    begin
      Param := Strip(Params[J]);
      P := Pos('=', Param);
      if P = 0 then
        Key := Param
      else
        Key := Strip(Copy(Param, 1, P - 1));
      if Key = '' then
        { without a name in front the whole header is ignored }
        if J = 0 then
          Break
        else
          Continue;
      if P = 0 then
        Attr := NoneAttr(Key)
      else
        Attr := TextAttr(Key, Strip(Copy(Param, P + 1, MaxInt)));
      { the first pair is the cookie itself, never an attribute }
      if J > 0 then
      begin
        for Known in KnownAttrs do
          { known attributes are written in lower case }
          if Lower(Key) = Known then
            Attr.Name := Known;
        if Attr.Name = 'version' then
        begin
          { this is an RFC 2109 cookie }
          Attr.Text := StripQuotes(Attr.Text);
          VersionSet := True;
        end
        else if (Attr.Name = 'expires') and (Attr.Kind = caText) then
        begin
          { seconds since 1970, None if invalid }
          { the number replaces the text }
          if Http2Time(StripQuotes(Attr.Text), Attr.Number) then
            Attr.Kind := caNumber
          else
            Attr.Kind := caNone;
          Attr.Text := '';
        end;
      end;
      Append(Pairs, Attr);
    end;
    if Pairs = nil then
      Continue;
    { 0 marks a Netscape cookie }
    if not VersionSet then
      Append(Pairs, TextAttr('version', '0'));
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Pairs;
  end;
end;

{ ---- hosts, paths and ports ---- }

function EndsInNumber(const Text: string): Boolean;
begin
  { IPV4_RE }
  Result := Search('\.\d+$', Text, RE_ASCII);
end;

function IsHDN(const Text: string): Boolean;
begin
  { a host name: no IP address, and no dot at either end }
  Result := not EndsInNumber(Text) and (Text <> '') and (Text[1] <> '.') and
    (Text[Length(Text)] <> '.');
end;

function DomainMatch(const HostA, HostB: string): Boolean;
var
  A, B: string;
begin
  A := Lower(HostA);
  B := Lower(HostB);
  if A = B then
    Exit(True);
  { A must be a name of the form NB with a name N that is not empty. Only the
    last B in A counts, wherever it is. }
  Result := IsHDN(A) and (B <> '') and (RPos(B, A) > 1) and
    (B[1] = '.') and IsHDN(Copy(B, 2, MaxInt));
end;

function UserDomainMatch(const HostA, HostB: string): Boolean;
var
  A, B: string;
begin
  A := Lower(HostA);
  B := Lower(HostB);
  Result := A = B;
  { numbers have no domains above them }
  if EndsInNumber(A) or EndsInNumber(B) then
    { equal IP addresses }
    Exit;
  { only a domain with a dot in front covers hosts below it }
  if StartsWith('.', B) then
    Result := EndsWith(B, A);
end;

function RequestHost(Req: TUrlRequest): string;
begin
  Result := UrlParser.UrlParse(Req.GetFullUrl).Netloc;
  { a request without a host in its URL }
  if Result = '' then
    Result := Req.GetHeader('Host', '');
  { remove the port, if present }
  Result := Lower(Re.ReSub(':\d+$', '', Result, 1, RE_ASCII));
end;

procedure EffRequestHost(Req: TUrlRequest; out ReqHost, Erhn: string);
begin
  ReqHost := RequestHost(Req);
  Erhn := ReqHost;
  { RFC 2965 adds .local to names without a dot }
  if Pos('.', ReqHost) = 0 then
    Erhn := ReqHost + '.local';
end;

function RequestPath(Req: TUrlRequest): string;
begin
  Result := EscapePath(UrlParser.UrlSplit(Req.GetFullUrl).Path);
  if not StartsWith('/', Result) then
    { fix bad RFC 2396 absoluteURI }
    Result := '/' + Result;
end;

{ _debug: one decision, for the program that wants to know }
procedure Debug(const Text: string; const Args: array of const);
begin
  if CookieDebugHook <> nil then
    CookieDebugHook(SysUtils.Format(Text, Args));
end;

function RequestPort(Req: TUrlRequest; out Port: string): Boolean;
var
  I: Integer;
  V: Int64;
begin
  I := Pos(':', Req.Host);
  Port := DefaultHttpPort;
  { no port given }
  if I = 0 then
    Exit(True);
  Port := Copy(Req.Host, I + 1, MaxInt);
  Result := TryInt(Port, V);
  { a port that is no number counts as missing }
  if not Result then
  begin
    Debug('nonnumeric port: ''%s''', [Port]);
    Port := '';
  end;
end;

function EscapePath(const Path: string): string;
var
  I: Integer;
begin
  Result := UrlParser.Quote(Path, HttpPathSafe);
  { the escapes in capital letters }
  I := 1;
  { two more characters must follow the percent sign }
  while I <= Length(Result) - 2 do
    if (Result[I] = '%') and
      (Result[I + 1] in ['0'..'9', 'a'..'f', 'A'..'F']) and
      (Result[I + 2] in ['0'..'9', 'a'..'f', 'A'..'F']) then
    begin
      Result[I + 1] := UpCase(Result[I + 1]);
      Result[I + 2] := UpCase(Result[I + 2]);
      Inc(I, 3);
    end
    else
      Inc(I);
end;

function Reach(const Host: string): string;
var
  I: Integer;
  B: string;
begin
  Result := Host;
  I := Pos('.', Host);
  if I = 0 then
    Exit;
  B := Copy(Host, I + 1, MaxInt);
  { at least two parts must remain, or "local" }
  if IsHDN(Host) and ((Pos('.', B) > 0) or (B = 'local')) then
    Result := '.' + B;
end;

function IsThirdParty(Req: TUrlRequest): Boolean;
begin
  Result := not DomainMatch(RequestHost(Req), Reach(Req.OriginReqHost));
end;

{ ---- TCookie ---- }

constructor TCookie.Create(AVersion: Int64; const AName: string;
  const AValue, APort: TCookieText; APortSpecified: Boolean;
  const ADomain: string; ADomainSpecified, ADomainInitialDot: Boolean;
  const APath: string; APathSpecified: Boolean; ASecure: Boolean;
  const AExpires: Int64; ADiscard: Boolean;
  const AComment, ACommentUrl: TCookieText; const ARest: TCookieAttrs;
  ARfc2109: Boolean);
begin
  inherited Create;
  { a cookie that is said to have a port must have one }
  if not APort.IsSet and APortSpecified then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('if port is None, port_specified must be ' +
      'false');
  Version := AVersion;
  Name := AName;
  Value := AValue;
  Port := APort;
  PortSpecified := APortSpecified;
  { normalise case, as per RFC 2965 section 3.3.3 }
  Domain := Lower(ADomain);
  DomainSpecified := ADomainSpecified;
  { Whether the domain in the attribute had a dot at its start is needed for
    the $Domain that goes back (RFC 2965, draft errata). }
  DomainInitialDot := ADomainInitialDot;
  Path := APath;
  PathSpecified := APathSpecified;
  Secure := ASecure;
  Expires := AExpires;
  Discard := ADiscard;
  Comment := AComment;
  CommentUrl := ACommentUrl;
  Rfc2109 := ARfc2109;
  { a copy, so that the list of the caller stays separate }
  FRest := Copy(ARest);
end;

constructor TCookie.Create(const AName: string; const AValue: TCookieText;
  const ADomain: string; const APath: string);
begin
  { a Netscape cookie that lasts for one session }
  Create(0, AName, AValue, NoText, False, ADomain,
    StartsWith('.', ADomain), StartsWith('.', ADomain), APath, False,
    False, NoNumber, True, NoText, NoText, nil);
end;

function TCookie.IndexOf(const AName: string): Integer;
begin
  { from the back; -1 when there is no such attribute }
  Result := High(FRest);
  while (Result >= 0) and (FRest[Result].Name <> AName) do
    Dec(Result);
end;

function TCookie.HasNonstandardAttr(const AName: string): Boolean;
begin
  Result := IndexOf(AName) >= 0;
end;

function TCookie.TryGetNonstandardAttr(const AName: string;
  out AValue: TCookieText): Boolean;
var
  I: Integer;
begin
  AValue := NoText;
  I := IndexOf(AName);
  Result := I >= 0;
  if Result then
    AValue := AttrText(FRest[I]);
end;

procedure TCookie.SetNonstandardAttr(const AName: string;
  const AValue: TCookieText);
var
  I: Integer;
begin
  I := IndexOf(AName);
  { a new attribute goes to the end }
  if I < 0 then
    Append(FRest, MakeAttr(AName, AValue))
  else
    FRest[I] := MakeAttr(AName, AValue);
end;

function TCookie.IsExpired: Boolean;
begin
  Result := IsExpired(CookieTime);
end;

function TCookie.IsExpired(const Now: Double): Boolean;
begin
  { without an end the cookie lasts as long as the session }
  Result := (Expires <> NoNumber) and (Expires <= Now);
end;

function TCookie.AsString: string;
begin
  Result := '<Cookie ' + Name;
  if Value.IsSet then
    Result := Result + '=' + Value.Text;
  Result := Result + ' for ' + Domain;
  if Port.IsSet then
    Result := Result + ':' + Port.Text;
  Result := Result + Path + '>';
end;

function TCookie.Repr: string;
var
  I: Integer;
begin
  Result := 'Cookie(version=' + NumberText(Version) +
    ', name=' + StringX.PythonReprStr(Name) +
    ', value=' + Value.Repr +
    ', port=' + Port.Repr +
    ', port_specified=' + BoolText(PortSpecified) +
    ', domain=' + StringX.PythonReprStr(Domain) +
    ', domain_specified=' + BoolText(DomainSpecified) +
    ', domain_initial_dot=' + BoolText(DomainInitialDot) +
    ', path=' + StringX.PythonReprStr(Path) +
    ', path_specified=' + BoolText(PathSpecified) +
    ', secure=' + BoolText(Secure) +
    ', expires=' + NumberText(Expires) +
    ', discard=' + BoolText(Discard) +
    ', comment=' + Comment.Repr +
    ', comment_url=' + CommentUrl.Repr +
    ', rest={';
  for I := 0 to High(FRest) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(FRest[I].Name) + ': ' +
      FRest[I].Repr;
  end;
  Result := Result + '}, rfc2109=' + BoolText(Rfc2109) + ')';
end;

{ ---- TCookiePolicy ---- }

constructor TCookiePolicy.Create;
begin
  inherited Create;
  { RFC 2965 stays off unless it is asked for }
  Netscape := True;
end;

function TCookiePolicy.DomainReturnOk(const Domain: string;
  Req: TUrlRequest): Boolean;
begin
  Result := True;
end;

function TCookiePolicy.PathReturnOk(const Path: string; Req: TUrlRequest):
  Boolean;
begin
  Result := True;
end;

{ ---- TDefaultCookiePolicy ---- }

constructor TDefaultCookiePolicy.Create;
begin
  inherited Create;
  { the defaults of Python }
  StrictRfc2965Unverifiable := True;
  StrictNsDomain := DomainLiberal;
  { only these may carry cookies marked as secure }
  SetLength(SecureProtocols, 2);
  SecureProtocols[0] := 'https';
  SecureProtocols[1] := 'wss';
end;

function TDefaultCookiePolicy.BlockedDomains: TStringArray;
begin
  { a copy, so that the caller can not change the list }
  Result := Copy(FBlocked);
end;

procedure TDefaultCookiePolicy.SetBlockedDomains(
  const Domains: array of string);
var
  I: Integer;
begin
  FBlocked := nil;
  for I := 0 to High(Domains) do
    Append(FBlocked, Domains[I]);
end;

function TDefaultCookiePolicy.IsBlocked(const Domain: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FBlocked) do
    if UserDomainMatch(Domain, FBlocked[I]) then
      Exit(True);
  Result := False;
end;

function TDefaultCookiePolicy.AllowedDomains(out Domains: TStringArray):
  Boolean;
begin
  { False means that all domains are allowed }
  Result := FHasAllowed;
  Domains := Copy(FAllowed);
end;

procedure TDefaultCookiePolicy.SetAllowedDomains(
  const Domains: array of string);
var
  I: Integer;
begin
  { from now on only these, and with an empty list none at all }
  FHasAllowed := True;
  FAllowed := nil;
  for I := 0 to High(Domains) do
    Append(FAllowed, Domains[I]);
end;

procedure TDefaultCookiePolicy.AllowAllDomains;
begin
  FHasAllowed := False;
  FAllowed := nil;
end;

function TDefaultCookiePolicy.IsNotAllowed(const Domain: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  { without a list everything is allowed }
  if not FHasAllowed then
    Exit;
  for I := 0 to High(FAllowed) do
    if UserDomainMatch(Domain, FAllowed[I]) then
      Exit;
  Result := True;
end;

function TDefaultCookiePolicy.SetOk(Cookie: TCookie; Req: TUrlRequest):
  Boolean;
begin
  Debug(' - checking cookie %s=%s', [Cookie.Name, Cookie.Value.ToStr]);
  { stops at the first check that fails }
  Result := SetOkVersion(Cookie, Req) and SetOkVerifiability(Cookie, Req) and
    SetOkName(Cookie, Req) and SetOkPath(Cookie, Req) and
    SetOkDomain(Cookie, Req) and SetOkPort(Cookie, Req);
end;

{ is Domain on the wrong side of a list of the user? }
function TDefaultCookiePolicy.IsRefused(const Domain: string): Boolean;
begin
  Result := IsBlocked(Domain);
  if Result then
    Debug('   domain %s is in user block-list', [Domain])
  else
  begin
    Result := IsNotAllowed(Domain);
    if Result then
      Debug('   domain %s is not in user allow-list', [Domain]);
  end;
end;

function TDefaultCookiePolicy.SetOkVersion(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
begin
  { The parser gives a Netscape cookie a version of 0. One without a version
    is an invalid RFC 2965 cookie. }
  Result := Cookie.Version <> NoNumber;
  if Result then
    Result := ReturnOkVersion(Cookie, Req)
  else
    Debug('   Set-Cookie2 without version attribute (%s=%s)', [Cookie.Name,
      Cookie.Value.ToStr]);
end;

function TDefaultCookiePolicy.SetOkVerifiability(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
begin
  { the same rule for both ways }
  Result := ReturnOkVerifiability(Cookie, Req);
end;

function TDefaultCookiePolicy.SetOkName(Cookie: TCookie; Req: TUrlRequest):
  Boolean;
begin
  { stops servers that set V0 cookies to hack other servers that know both V0
    and V1 }
  Result := (Cookie.Version <> 0) or not StrictNsSetInitialDollar or
    not StartsWith('$', Cookie.Name);
  if not Result then
    Debug('   illegal name (starts with ''$''): ''%s''', [Cookie.Name]);
end;

function TDefaultCookiePolicy.SetOkPath(Cookie: TCookie; Req: TUrlRequest):
  Boolean;
begin
  { Netscape cookies may set any path, unless the strict rule is on }
  Result := not Cookie.PathSpecified or
    not ((Cookie.Version > 0) or
      ((Cookie.Version = 0) and StrictNsSetPath)) or
    PathReturnOk(Cookie.Path, Req);
  if not Result then
    Debug('   path attribute %s is not a prefix of request path %s',
      [Cookie.Path, RequestPath(Req)]);
end;

{ may Domain not be set because it is one like .co.uk? }
function IsCountrySecondLevel(const Domain: string): Boolean;
const
  Seconds: array[0..20] of string = ('co', 'ac', 'com', 'edu', 'org', 'net',
    'gov', 'mil', 'int', 'aero', 'biz', 'cat', 'coop', 'info', 'jobs',
    'mobi', 'museum', 'name', 'pro', 'travel', 'eu');
var
  I, J: Integer;
begin
  Result := False;
  I := RPos('.', Domain);
  { the last dot, then the one before it }
  if I = 0 then
    Exit;
  J := RPos('.', Copy(Domain, 1, I - 1));
  { a domain like .foo.bar }
  { a country has two letters }
  if (J = 1) and (Length(Domain) - I = 2) then
    Result := AnsiIndexStr(LowerCase(Copy(Domain, 2, I - 2)), Seconds) >= 0;
end;

function TDefaultCookiePolicy.SetOkDomain(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
var
  ReqHost, Erhn, Domain, Undotted, Prefix: string;
begin
  Domain := Cookie.Domain;
  { the lists of the user come before all else }
  if IsRefused(Domain) then
    Exit(False);
  { the domain is then the host itself, which is always fine }
  if not Cookie.DomainSpecified then
    Exit(True);
  Result := False;
  EffRequestHost(Req, ReqHost, Erhn);
  if StrictDomain and IsCountrySecondLevel(Domain) then
  begin
    Debug('   country-code second level domain %s', [Domain]);
    Exit;
  end;
  Undotted := Domain;
  { without the dot in front }
  if StartsWith('.', Domain) then
    Delete(Undotted, 1, 1);
  if (Pos('.', Undotted) = 0) and not EndsWith('.local', Erhn) then
  { a domain that is not local without a dot in it }
  begin
    Debug('   non-local domain %s contains no embedded dot', [Domain]);
    Exit;
  end;
  { the host must lie in the domain }
  if (Cookie.Version = 0) and
    not (EndsWith(Domain, Erhn) or
      EndsWith(Undotted + '.local', Erhn)) and
    not StartsWith('.', Erhn) and not EndsWith(Domain, '.' + Erhn) then
  begin
    Debug('   effective request-host %s (even with added initial dot) ' +
      'does not end with %s', [Erhn, Domain]);
    Exit;
  end;
  { RFC 2965 has the stricter rule }
  if ((Cookie.Version > 0) or
    (StrictNsDomain and DomainRFC2965Match <> 0)) and
    not DomainMatch(Erhn, Domain) then
  begin
    Debug('   effective request-host %s does not domain-match %s', [Erhn,
      Domain]);
    Exit;
  end;
  { a.b.example.com may not set a cookie for .example.com }
  if (Cookie.Version > 0) or (StrictNsDomain and DomainStrictNoDots <> 0)
  then
  begin
    Prefix := Copy(ReqHost, 1, Length(ReqHost) - Length(Domain));
    if Domain = '' then
      { [:-0] is empty }
      Prefix := '';
    { an IP address has dots of its own }
    if (Pos('.', Prefix) > 0) and not EndsInNumber(ReqHost) then
    { the part of the host before the domain has a dot }
    begin
      Debug('   host prefix %s for domain %s contains a dot', [Prefix,
        Domain]);
      Exit;
    end;
  end;
  Result := True;
end;

function TDefaultCookiePolicy.SetOkPort(Cookie: TCookie; Req: TUrlRequest):
  Boolean;
var
  ReqPort, P: string;
  V: Int64;
  Ports: TStringArray;
begin
  if not Cookie.PortSpecified then
    Exit(True);
  { the port of the request is no number }
  if not RequestPort(Req, ReqPort) then
    ReqPort := '80';
  Result := False;
  Ports := SplitAt(Cookie.Port.Text, ',');
  for P in Ports do
  begin
    { a list with something else than numbers is refused }
    if not TryInt(P, V) then
    begin
      Debug('   bad port %s (not numeric)', [P]);
      Exit;
    end;
    { compared as text, as in Python }
    if P = ReqPort then
      Exit(True);
  end;
  Debug('   request port (%s) not found in %s', [ReqPort, Cookie.Port.Text]);
end;

function TDefaultCookiePolicy.ReturnOk(Cookie: TCookie; Req: TUrlRequest):
  Boolean;
begin
  Debug(' - checking cookie %s=%s', [Cookie.Name, Cookie.Value.ToStr]);
  { PathReturnOk has checked the path, and DomainReturnOk the domains that
    are blocked }
  Result := ReturnOkVersion(Cookie, Req) and
    ReturnOkVerifiability(Cookie, Req) and ReturnOkSecure(Cookie, Req) and
    ReturnOkExpires(Cookie, Req) and ReturnOkPort(Cookie, Req) and
    ReturnOkDomain(Cookie, Req);
end;

function TDefaultCookiePolicy.ReturnOkVersion(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
begin
  { each protocol can be switched off }
  if Cookie.Version > 0 then
    Result := Rfc2965
  else
    Result := (Cookie.Version <> 0) or Netscape;
  if Result then
    Exit;
  if Cookie.Version > 0 then
    Debug('   RFC 2965 cookies are switched off', [])
  else
    Debug('   Netscape cookies are switched off', []);
end;

function TDefaultCookiePolicy.ReturnOkVerifiability(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
begin
  Result := True;
  { an image from another site, for example }
  if Req.Unverifiable and IsThirdParty(Req) then
    if (Cookie.Version > 0) and StrictRfc2965Unverifiable then
    begin
      Debug('   third-party RFC 2965 cookie during unverifiable ' +
        'transaction', []);
      Result := False;
    end
    else if (Cookie.Version = 0) and StrictNsUnverifiable then
    begin
      Debug('   third-party Netscape cookie during unverifiable ' +
        'transaction', []);
      Result := False;
    end;
end;

function TDefaultCookiePolicy.ReturnOkSecure(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
var
  I: Integer;
begin
  { a cookie that is not secure may go anywhere }
  Result := not Cookie.Secure;
  for I := 0 to High(SecureProtocols) do
    Result := Result or (SecureProtocols[I] = Req.Kind);
  if not Result then
    Debug('   secure cookie with non-secure request', []);
end;

function TDefaultCookiePolicy.ReturnOkExpires(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
begin
  { the same time for all cookies of one request }
  Result := not Cookie.IsExpired(FNow);
  if not Result then
    Debug('   cookie expired', []);
end;

function TDefaultCookiePolicy.ReturnOkPort(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
var
  ReqPort, P: string;
  Ports: TStringArray;
begin
  { without a port attribute any port will do }
  if Cookie.Port.Text = '' then
    Exit(True);
  { the port of the request is no number }
  if not RequestPort(Req, ReqPort) then
    ReqPort := '80';
  Ports := SplitAt(Cookie.Port.Text, ',');
  for P in Ports do
    if P = ReqPort then
      Exit(True);
  Debug('   request port %s does not match cookie port %s', [ReqPort,
    Cookie.Port.Text]);
  Result := False;
end;

function TDefaultCookiePolicy.ReturnOkDomain(Cookie: TCookie;
  Req: TUrlRequest): Boolean;
var
  ReqHost, Erhn, DotDomain: string;
begin
  EffRequestHost(Req, ReqHost, Erhn);
  DotDomain := Cookie.Domain;
  { compare whole parts of a name: a.b must not match xa.b }
  if (DotDomain <> '') and (DotDomain[1] <> '.') then
    DotDomain := '.' + DotDomain;
  { a strict check of cookies without a domain: Mozilla does this, MSIE5 does
    not }
  { Netscape cookies with the strictest setting: only the same host }
  if (Cookie.Version = 0) and
    (StrictNsDomain and DomainStrictNonDomain <> 0) and
    not Cookie.DomainSpecified and (Cookie.Domain <> Erhn) then
  begin
    Debug('   cookie with unspecified domain does not string-compare ' +
      'equal to request domain', []);
    Exit(False);
  end;
  if (Cookie.Version > 0) and not DomainMatch(Erhn, Cookie.Domain) then
  begin
    Debug('   effective request-host name %s does not domain-match ' +
      'RFC 2965 cookie domain %s', [Erhn, Cookie.Domain]);
    Exit(False);
  end;
  { the host must lie in the domain }
  Result := (Cookie.Version <> 0) or EndsWith(DotDomain, '.' + Erhn);
  if not Result then
    Debug('   request-host %s does not match Netscape cookie domain %s',
      [ReqHost, Cookie.Domain]);
end;

function TDefaultCookiePolicy.DomainReturnOk(const Domain: string;
  Req: TUrlRequest): Boolean;
var
  ReqHost, Erhn, DotDomain: string;
begin
  EffRequestHost(Req, ReqHost, Erhn);
  { with dots in front, whole parts of the names are compared }
  if not StartsWith('.', ReqHost) then
    ReqHost := '.' + ReqHost;
  if not StartsWith('.', Erhn) then
    Erhn := '.' + Erhn;
  DotDomain := Domain;
  if (Domain <> '') and (Domain[1] <> '.') then
    DotDomain := '.' + Domain;
  { a quick check for a whole domain, before any cookie is looked at }
  Result := (EndsWith(DotDomain, ReqHost) or
    EndsWith(DotDomain, Erhn)) and not IsRefused(Domain);
end;

function TDefaultCookiePolicy.PathReturnOk(const Path: string;
  Req: TUrlRequest): Boolean;
var
  ReqPath: string;
begin
  Debug('- checking cookie path=%s', [Path]);
  ReqPath := RequestPath(Req);
  { /a covers /a and /a/b but not /ab }
  Result := (ReqPath = Path) or ((Copy(ReqPath, 1, Length(Path)) = Path) and
    (EndsWith('/', Path) or (Copy(ReqPath, Length(Path) + 1, 1) = '/')));
  if not Result then
    Debug('  %s does not path-match %s', [ReqPath, Path]);
end;

{ ---- TCookieJar ---- }

constructor TCookieJar.Create(APolicy: TCookiePolicy);
begin
  inherited Create;
  InitCriticalSection(FLock);
  { a policy that was not given belongs to the jar }
  if APolicy = nil then
  begin
    FOwnPolicy := TDefaultCookiePolicy.Create;
    APolicy := FOwnPolicy;
  end;
  FPolicy := APolicy;
end;

destructor TCookieJar.Destroy;
begin
  Clear;
  FOwnPolicy.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

function TCookieJar.PyClass: string;
begin
  Result := 'CookieJar';
end;

procedure TCookieJar.SetPolicy(APolicy: TCookiePolicy);
begin
  FPolicy := APolicy;
end;

{ sets _now of the jar and of its policy }
procedure TCookieJar.StartRequest;
begin
  FNow := Trunc(CookieTime);
  FPolicy.FNow := FNow;
end;

function TCookieJar.IndexOfDomain(const Domain: string): Integer;
begin
  { from the back; -1 when there is none }
  Result := High(FNodes);
  while (Result >= 0) and (FNodes[Result].Domain <> Domain) do
    Dec(Result);
end;

function TCookieJar.IndexOfPath(D: Integer; const Path: string): Integer;
begin
  Result := High(FNodes[D].Paths);
  while (Result >= 0) and (FNodes[D].Paths[Result].Path <> Path) do
    Dec(Result);
end;

function IndexOfName(const Items: TCookieArray; const Name: string): Integer;
begin
  Result := High(Items);
  while (Result >= 0) and (Items[Result].Name <> Name) do
    Dec(Result);
end;

function TCookieJar.CookiesForRequest(Req: TUrlRequest): TCookieArray;
var
  D, P, I: Integer;
begin
  Result := nil;
  { domains, then paths, then cookies: refused branches are not searched }
  for D := 0 to High(FNodes) do
  begin
    if not FPolicy.DomainReturnOk(FNodes[D].Domain, Req) then
      Continue;
    Debug('Checking %s for cookies to return', [FNodes[D].Domain]);
    for P := 0 to High(FNodes[D].Paths) do
      if FPolicy.PathReturnOk(FNodes[D].Paths[P].Path, Req) then
        for I := 0 to High(FNodes[D].Paths[P].Items) do
        begin
          if not FPolicy.ReturnOk(FNodes[D].Paths[P].Items[I], Req) then
          begin
            Debug('   not returning cookie', []);
            Continue;
          end;
          Debug('   it''s a match', []);
          Append(Result, FNodes[D].Paths[P].Items[I]);
        end;
  end;
end;

function TCookieJar.CookieAttrs(var List: TCookieArray): TStringArray;

  function LenOf(Cookie: TCookie): Integer;
  begin
    { the length in characters, not in bytes }
    Result := Length(HttpClient.CodePoints(Cookie.Path));
  end;

var
  I, J: Integer;
  Cookie: TCookie;
  Text, Part: string;
begin
  Result := nil;
  { the most specific (that is, longest) path first; the others keep their
    order }
  for I := 1 to High(List) do
  begin
    Cookie := List[I];
    J := I - 1;
    { insertion sort; "<" keeps the order of equal lengths }
    while (J >= 0) and (LenOf(List[J]) < LenOf(Cookie)) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := Cookie;
  end;

  { What the version should be if the cookies have different ones was never
    settled. The first one decides. }
  if (List <> nil) and (List[0].Version > 0) then
    Append(Result, '$Version=' + IntToStr(List[0].Version));
  for Cookie in List do
  begin
    { quote the value if necessary, not for the Netscape protocol, in which it
      still has its quotes }
    Text := Cookie.Value.Text;
    if (Cookie.Version > 0) and Search('\W', Text) then
      Text := Re.ReSub('([\"\\])', '\\\1', Text);
    if Cookie.Value.IsSet then
      Append(Result, Cookie.Name + '=' + Text)
    else
      Append(Result, Cookie.Name);
    { the rest is only for RFC 2965 }
    if Cookie.Version <= 0 then
      Continue;
    if Cookie.PathSpecified then
      Append(Result, '$Path="' + Cookie.Path + '"');
    if StartsWith('.', Cookie.Domain) then
      if Cookie.DomainInitialDot then
        Append(Result, '$Domain="' + Cookie.Domain + '"')
      { the dot was added by this unit, so it does not go back }
      else
        Append(Result, '$Domain="' + Copy(Cookie.Domain, 2, MaxInt) + '"');
    if Cookie.Port.IsSet then
    begin
      Part := '$Port';
      if Cookie.PortSpecified then
        Part := Part + '="' + Cookie.Port.Text + '"';
      Append(Result, Part);
    end;
  end;
end;

procedure TCookieJar.AddCookieHeader(Req: TUrlRequest);
var
  List: TCookieArray;
  Attrs: TStringArray;
  Cookie: TCookie;
begin
  Debug('add_cookie_header', []);
  { the lock can be taken again by the same thread }
  EnterCriticalSection(FLock);
  try
    StartRequest;
    List := CookiesForRequest(Req);
    Attrs := CookieAttrs(List);
    { a header set by the caller is left alone }
    if (Attrs <> nil) and not Req.HasHeader('Cookie') then
      Req.AddUnredirectedHeader('Cookie', string.Join('; ', Attrs));
    { if necessary, advertise that we know RFC 2965 }
    if FPolicy.Rfc2965 and not FPolicy.HideCookie2 and
      not Req.HasHeader('Cookie2') then
      for Cookie in List do
        if Cookie.Version <> 1 then
        begin
          Req.AddUnredirectedHeader('Cookie2', '$Version="1"');
          Break;
        end;
  finally
    LeaveCriticalSection(FLock);
  end;
  { as in Python, only after the header is made }
  ClearExpiredCookies;
end;

{ _normalized_cookie_tuples and _cookie_from_cookie_tuple: nil if the cookie
  is not valid or has ended }
{ False: the cookie is ignored }
function TCookieJar.NormalizedTuple(const Attrs: TCookieAttrs;
  out T: TCookieTuple): Boolean;
const
  Names: array[TCookieStandard] of string = ('', 'version', 'expires',
    'max-age', 'domain', 'path', 'port', 'comment', 'commenturl', 'discard',
    'secure');
var
  A: TCookieAttr;
  Kind, K: TCookieStandard;
  MaxAgeSet: Boolean;
  I, P: Integer;
  V: Int64;
begin
  Result := False;
  T := Default(TCookieTuple);
  T.Pair := Attrs[0];
  MaxAgeSet := False;
  for K := Low(TCookieStandard) to High(TCookieStandard) do
    { nothing seen yet }
    T.Standard[K] := NoneAttr(Names[K]);
  { the first pair is the cookie itself }
  for I := 1 to High(Attrs) do
  begin
    A := Attrs[I];
    Kind := saNone;
    for K := saVersion to High(TCookieStandard) do
      { attributes of the standards are found in any case }
      if Lower(A.Name) = Names[K] then
        Kind := K;
    if (Kind in [saDiscard, saSecure]) and (A.Kind = caNone) then
      { present without a value }
      A := TextAttr(A.Name, 'True');
    { saNone is never marked as present, so other attributes pass }
    if T.Present[Kind] then
      { only the first value counts }
      Continue;
    case Kind of
      saDomain:
        begin
          if A.Kind = caNone then
          begin
            Debug('   missing value for domain attribute', []);
            Exit;
          end;
          { RFC 2965 section 3.3.3 }
          A.Text := Lower(A.Text);
        end;
      saExpires:
        { Max-Age wins, whichever comes first, as in Mozilla. A bad value
          makes a session cookie. }
        if MaxAgeSet then
          Continue
        else if A.Kind = caNone then
        begin
          Debug('   missing or invalid value for expires attribute: ' +
            'treating as session cookie', []);
          Continue;
        end;
      saMaxAge:
        begin
          MaxAgeSet := True;
          if A.Kind = caNone then
            { int(None) is a TypeError, which nothing here catches }
            { DOWNPORT: raise -> error code }
            raise EPyTypeError.Create('int() argument must be a string, a ' +
              'bytes-like object or a real number, not ''NoneType''');
          if not TryInt(A.Text, V) then
          { no number: the cookie is ignored }
          begin
            Debug('   missing or invalid (non-numeric) value for ' +
              'max-age attribute', []);
            Exit;
          end;
          { seconds since 1970. A Max-Age of 0 asks to drop the cookie. }
          Kind := saExpires;
          A.Kind := caNumber;
          A.Number := AddHeld(FNow, V);
        end;
    end;
    if Kind = saNone then
    begin
      { the last value of an attribute that is not in the standards counts }
      for P := 0 to High(T.Rest) do
        if T.Rest[P].Name = A.Name then
        begin
          T.Rest[P] := A;
          { an empty name marks it as done }
          A.Name := '';
          Break;
        end;
      if A.Name <> '' then
        Append(T.Rest, A);
      Continue;
    end;
    { only these may stand without a value }
    if (A.Kind = caNone) and not (Kind in [saPort, saComment, saCommentUrl])
    then
    begin
      Debug('   missing value for %s attribute', [Names[Kind]]);
      Exit;
    end;
    T.Present[Kind] := True;
    T.Standard[Kind] := A;
  end;
  Result := True;
end;

function TCookieJar.CookieFromTuple(const T: TCookieTuple;
  Req: TUrlRequest): TCookie;
var
  Discard, Secure: Boolean;
  PathSpecified, DomainSpecified, InitialDot, PortSpecified: Boolean;
  P: Integer;
  Version, Expires: Int64;
  Path, Domain, ReqHost, PortText: string;
  Port: TCookieText;
begin
  Result := nil;
  Version := NoNumber;
  if T.Present[saVersion] and
    not TryInt(T.Standard[saVersion].Text, Version) then
    { invalid version, ignore cookie }
    Exit;
  { any text at all counts as yes, even "False" }
  Secure := T.Standard[saSecure].Text <> '';
  Discard := T.Standard[saDiscard].Text <> '';

  { set the default path }
  Path := T.Standard[saPath].Text;
  PathSpecified := Path <> '';
  if PathSpecified then
    Path := EscapePath(Path)
  else
  begin
    Path := RequestPath(Req);
    P := RPos('/', Path);
    { up to the last slash }
    if P > 0 then
      if Version = 0 then
        { the Netscape spec parts company from reality here }
        Path := Copy(Path, 1, P - 1)
      else
        Path := Copy(Path, 1, P);
    { the root itself }
    if Path = '' then
      Path := '/';
  end;

  { set the default domain }
  DomainSpecified := T.Present[saDomain];
  Domain := T.Standard[saDomain].Text;
  InitialDot := DomainSpecified and StartsWith('.', Domain);
  if not DomainSpecified then
    EffRequestHost(Req, ReqHost, Domain)
  { a domain given without a dot still means all hosts below it }
  else if not InitialDot then
    Domain := '.' + Domain;

  { set the default port }
  PortSpecified := False;
  { without a port attribute, the cookie can go back on any port }
  Port := NoText;
  if T.Present[saPort] then
    if T.Standard[saPort].Kind = caNone then
    begin
      { a port attribute without a value: only the port of the request }
      { with an invalid port of the request there is none }
      if RequestPort(Req, PortText) then
        Port := PortText;
    end
    else
    begin
      PortSpecified := True;
      Port := Re.ReSub('\s+', '', T.Standard[saPort].Text);
    end;

  { set the default expires and discard }
  Expires := NoNumber;
  if not T.Present[saExpires] then
    Discard := True
  else
  begin
    { a header of RFC 2965 may hold a text here }
    if T.Standard[saExpires].Kind <> caNumber then
      { DOWNPORT: raise -> error code }
      raise EPyTypeError.Create('''<='' not supported between instances of ' +
        '''str'' and ''int''');
    Expires := T.Standard[saExpires].Number;
    if Expires <= FNow then
    begin
      { a time in the past asks to delete the cookie }
      if Find(Domain, Path, T.Pair.Name) <> nil then
        Clear(Domain, Path, T.Pair.Name);
      Debug('Expiring cookie, domain=''%s'', path=''%s'', name=''%s''',
        [Domain, Path, T.Pair.Name]);
      Exit;
    end;
  end;

  { the lists of attributes are copied by the cookie }
  Result := TCookie.Create(Version, T.Pair.Name, AttrText(T.Pair), Port,
    PortSpecified, Domain, DomainSpecified, InitialDot, Path, PathSpecified,
    Secure, Expires, Discard, AttrText(T.Standard[saComment]),
    AttrText(T.Standard[saCommentUrl]), T.Rest);
end;

function TCookieJar.CookiesFromAttrLists(const Lists: TCookieAttrLists;
  Req: TUrlRequest): TCookieArray;
var
  I, Good: Integer;
  Cookie: TCookie;
  Tuples: array of TCookieTuple;
begin
  Result := nil;
  { one bad cookie drops them all, with a warning, as in Python }
  try
    { all headers are looked through before the first cookie is made }
    Tuples := nil;
    SetLength(Tuples, Length(Lists));
    Good := 0;
    for I := 0 to High(Lists) do
      if NormalizedTuple(Lists[I], Tuples[Good]) then
        Inc(Good);
    for I := 0 to Good - 1 do
    begin
      Cookie := CookieFromTuple(Tuples[I], Req);
      if Cookie <> nil then
        Append(Result, Cookie);
    end;
  except
    on E: Exception do
    begin
      FreeCookies(Result);
      WarnUnhandled(E);
    end;
  end;
end;

procedure TCookieJar.ProcessRfc2109(const List: TCookieArray);
var
  Cookie: TCookie;
begin
  for Cookie in List do
    { version 1 in a Set-Cookie header is RFC 2109 }
    if Cookie.Version = 1 then
    begin
      Cookie.Rfc2109 := True;
      if (FPolicy.Rfc2109AsNetscape = cuYes) or
        ((FPolicy.Rfc2109AsNetscape = cuAuto) and not FPolicy.Rfc2965) then
        { treat it as a Netscape cookie, not as an RFC 2965 one }
        Cookie.Version := 0;
    end;
end;

function TCookieJar.MakeCookies(Resp: TUrlResponse; Req: TUrlRequest):
  TCookieArray;
begin
  Result := MakeCookies(Resp.Info, Req);
end;

function TCookieJar.MakeCookies(Headers: THTTPMessage; Req: TUrlRequest):
  TCookieArray;
var
  Rfc2965Hdrs, NsHdrs: TStringArray;
  NsCookies: TCookieArray;
  Rfc2965Count, I, J: Integer;
begin
  Result := nil;
  Rfc2965Hdrs := Headers.GetAll('Set-Cookie2');
  NsHdrs := Headers.GetAll('Set-Cookie');
  { sets the time that the checks use }
  StartRequest;
  if ((Rfc2965Hdrs = nil) and (NsHdrs = nil)) or
    ((NsHdrs = nil) and not FPolicy.Rfc2965) or
    ((Rfc2965Hdrs = nil) and not FPolicy.Netscape) or
    (not FPolicy.Netscape and not FPolicy.Rfc2965) then
    { no relevant headers }
    Exit;

  { Set-Cookie2 first }
  Result := CookiesFromAttrLists(SplitHeaderWords(Rfc2965Hdrs), Req);
  if (NsHdrs = nil) or not FPolicy.Netscape then
    Exit;
  { RFC 2109 and Netscape cookies }
  NsCookies := CookiesFromAttrLists(ParseNsHeaders(NsHdrs), Req);
  ProcessRfc2109(NsCookies);
  { Of a cookie in both headers, the RFC 2965 one counts (RFC 2965 section
    9.1). }
  Rfc2965Count := Length(Result);
  for I := 0 to High(NsCookies) do
  begin
    if FPolicy.Rfc2965 then
      { only compare with those of the other header }
      for J := 0 to Rfc2965Count - 1 do
        if (Result[J].Domain = NsCookies[I].Domain) and
          (Result[J].Path = NsCookies[I].Path) and
          (Result[J].Name = NsCookies[I].Name) then
        begin
          FreeAndNil(NsCookies[I]);
          Break;
        end;
    if NsCookies[I] <> nil then
      Append(Result, NsCookies[I]);
  end;
end;

procedure TCookieJar.SetCookieIfOk(Cookie: TCookie; Req: TUrlRequest);
begin
  EnterCriticalSection(FLock);
  try
    StartRequest;
    if FPolicy.SetOk(Cookie, Req) then
      SetCookie(Cookie)
    { the jar takes the cookie or frees it }
    else
      Cookie.Free;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TCookieJar.SetCookie(Cookie: TCookie);
var
  D, P, I: Integer;
begin
  EnterCriticalSection(FLock);
  try
    D := IndexOfDomain(Cookie.Domain);
    { the first cookie of this domain }
    if D < 0 then
    begin
      D := Length(FNodes);
      SetLength(FNodes, D + 1);
      FNodes[D].Domain := Cookie.Domain;
    end;
    P := IndexOfPath(D, Cookie.Path);
    { the first cookie of this path }
    if P < 0 then
    begin
      P := Length(FNodes[D].Paths);
      SetLength(FNodes[D].Paths, P + 1);
      FNodes[D].Paths[P].Path := Cookie.Path;
    end;
    I := IndexOfName(FNodes[D].Paths[P].Items, Cookie.Name);
    { new, or in the place of the old one with the same name }
    if I < 0 then
      Append(FNodes[D].Paths[P].Items, Cookie)
    { the same object may be set again }
    else if FNodes[D].Paths[P].Items[I] <> Cookie then
    begin
      FNodes[D].Paths[P].Items[I].Free;
      FNodes[D].Paths[P].Items[I] := Cookie;
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TCookieJar.ExtractCookies(Resp: TUrlResponse; Req: TUrlRequest);
begin
  ExtractCookies(Resp.Info, Req);
end;

procedure TCookieJar.ExtractCookies(Headers: THTTPMessage;
  Req: TUrlRequest);
var
  Cookie: TCookie;
  I: Integer;
  Text: string;
begin
  if CookieDebugHook <> nil then
  begin
    { str() of the headers }
    Text := '';
    for I := 0 to Headers.Count - 1 do
      Text := Text + Headers.NameAt(I) + ': ' + Headers.ValueAt(I) + #10;
    Debug('extract_cookies: %s', [Text + #10]);
  end;
  EnterCriticalSection(FLock);
  try
    { a cookie that is refused is freed }
    for Cookie in MakeCookies(Headers, Req) do
      if FPolicy.SetOk(Cookie, Req) then
      begin
        Debug(' setting cookie: %s', [Cookie.AsString]);
        SetCookie(Cookie);
      end
      else
        { the jar takes the others }
        Cookie.Free;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure RaiseKeyError(const Key: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(StringX.PythonReprStr(Key));
end;

procedure ClearNodes(var Nodes: TCookieDomainNodes);
var
  D, P: Integer;
begin
  for D := 0 to High(Nodes) do
    { the cookies belong to the jar }
    for P := 0 to High(Nodes[D].Paths) do
      FreeCookies(Nodes[D].Paths[P].Items);
  Nodes := nil;
end;

procedure TCookieJar.Clear;
begin
  ClearNodes(FNodes);
end;

procedure TCookieJar.Clear(const Domain: string);
var
  D, P: Integer;
begin
  D := IndexOfDomain(Domain);
  if D < 0 then
    RaiseKeyError(Domain);
  { free the cookies before their place goes away }
  for P := 0 to High(FNodes[D].Paths) do
    FreeCookies(FNodes[D].Paths[P].Items);
  Delete(FNodes, D, 1);
end;

procedure TCookieJar.Clear(const Domain, Path: string);
var
  D, P: Integer;
begin
  D := IndexOfDomain(Domain);
  if D < 0 then
    RaiseKeyError(Domain);
  P := IndexOfPath(D, Path);
  if P < 0 then
    RaiseKeyError(Path);
  FreeCookies(FNodes[D].Paths[P].Items);
  Delete(FNodes[D].Paths, P, 1);
end;

procedure TCookieJar.Clear(const Domain, Path, Name: string);
var
  D, P, I: Integer;
begin
  D := IndexOfDomain(Domain);
  if D < 0 then
    RaiseKeyError(Domain);
  P := IndexOfPath(D, Path);
  if P < 0 then
    RaiseKeyError(Path);
  I := IndexOfName(FNodes[D].Paths[P].Items, Name);
  if I < 0 then
    RaiseKeyError(Name);
  FNodes[D].Paths[P].Items[I].Free;
  { the path stays, empty or not, and keeps its place }
  Delete(FNodes[D].Paths[P].Items, I, 1);
end;

function TCookieJar.Find(const Domain, Path, Name: string): TCookie;
var
  D, P, I: Integer;
begin
  Result := nil;
  D := IndexOfDomain(Domain);
  if D < 0 then
    Exit;
  P := IndexOfPath(D, Path);
  if P < 0 then
    Exit;
  I := IndexOfName(FNodes[D].Paths[P].Items, Name);
  if I >= 0 then
    Result := FNodes[D].Paths[P].Items[I];
end;

procedure TCookieJar.ClearSessionCookies;
var
  Cookie: TCookie;
begin
  EnterCriticalSection(FLock);
  try
    { Cookies is a list of its own, so deleting is safe }
    for Cookie in Cookies do
      if Cookie.Discard then
        Clear(Cookie.Domain, Cookie.Path, Cookie.Name);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TCookieJar.ClearExpiredCookies;
var
  Cookie: TCookie;
  Now: Double;
begin
  EnterCriticalSection(FLock);
  try
    Now := CookieTime;
    { Cookies is a list of its own, so deleting is safe }
    for Cookie in Cookies do
      if Cookie.IsExpired(Now) then
        Clear(Cookie.Domain, Cookie.Path, Cookie.Name);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TCookieJar.Cookies: TCookieArray;
var
  D, P, I: Integer;
begin
  Result := nil;
  { in the order in which they were added }
  for D := 0 to High(FNodes) do
    for P := 0 to High(FNodes[D].Paths) do
      for I := 0 to High(FNodes[D].Paths[P].Items) do
        Append(Result, FNodes[D].Paths[P].Items[I]);
end;

function TCookieJar.GetCount: Integer;
var
  D, P: Integer;
begin
  Result := 0;
  for D := 0 to High(FNodes) do
    for P := 0 to High(FNodes[D].Paths) do
      Inc(Result, Length(FNodes[D].Paths[P].Items));
end;

function TCookieJar.AsString: string;
var
  Cookie: TCookie;
  Parts: TStringArray;
begin
  Parts := nil;
  for Cookie in Cookies do
    Append(Parts, Cookie.AsString);
  Result := '<' + PyClass + '[' + string.Join(', ', Parts) + ']>';
end;

function TCookieJar.Repr: string;
var
  Cookie: TCookie;
  Parts: TStringArray;
begin
  Parts := nil;
  for Cookie in Cookies do
    Append(Parts, Cookie.Repr);
  Result := '<' + PyClass + '[' + string.Join(', ', Parts) + ']>';
end;

{ ---- TFileCookieJar ---- }

function ELoadError.PyName: string;
begin
  Result := 'LoadError';
end;

constructor TFileCookieJar.Create(const AFileName: string;
  ADelayLoad: Boolean; APolicy: TCookiePolicy);
begin
  inherited Create(APolicy);
  FileName := AFileName;
  DelayLoad := ADelayLoad;
end;

function TFileCookieJar.PyClass: string;
begin
  Result := 'FileCookieJar';
end;

procedure TFileCookieJar.ReallyLoad(F: TTextIOWrapper;
  const AFileName: string; IgnoreDiscard, IgnoreExpires: Boolean);
begin
  { DOWNPORT: raise -> error code }
  raise EPyAttributeError.Create('''' + PyClass + ''' object has no ' +
    'attribute ''_really_load''');
{ only the descendants know a file format }
end;

function TFileCookieJar.Dump(IgnoreDiscard, IgnoreExpires: Boolean): string;
begin
  { DOWNPORT: raise -> error code }
  raise EPyNotImplementedError.Create('');
  Result := '';
end;

function TFileCookieJar.NeedName(const AFileName: string): string;
begin
  Result := AFileName;
  { the name given to the constructor is the default }
  if Result = '' then
    Result := FileName;
  if Result = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(MissingFilenameText);
end;

{ opens a new file that only its owner can read }
function OpenPrivate(const Path: string): TTextIOWrapper;
{$IFDEF UNIX}
var
  Fd: cint;
begin
  { rights 600: read and write for the owner only }
  Fd := FpOpen(Path, O_CREAT or O_WRONLY or O_TRUNC, &600);
  if Fd >= 0 then
    Exit(TTextIOWrapper(PyIO.IoOpenFd(Fd, 'w')));
  { DOWNPORT: raise -> error code }
  raise PyErrors.PyOSError(fpgeterrno, StringX.PythonReprStr(Path));
end;
{$ELSE}
begin
  Result := PyIO.OpenText(Path, 'w');
end;
{$ENDIF}

procedure TFileCookieJar.Save(const AFileName: string; IgnoreDiscard,
  IgnoreExpires: Boolean);
var
  F: TTextIOWrapper;
  Path, Text: string;
begin
  Path := NeedName(AFileName);
  { made before the file is opened, so an error leaves the old file alone }
  Text := Dump(IgnoreDiscard, IgnoreExpires);
  F := OpenPrivate(Path);
  try
    F.Write(Text);
    F.Close;
  finally
    F.Free;
  end;
end;

procedure TFileCookieJar.Load(const AFileName: string; IgnoreDiscard,
  IgnoreExpires: Boolean);
var
  F: TTextIOWrapper;
  Path: string;
begin
  Path := NeedName(AFileName);
  F := PyIO.OpenText(Path);
  try
    ReallyLoad(F, Path, IgnoreDiscard, IgnoreExpires);
  finally
    F.Free;
  end;
end;

procedure TFileCookieJar.Revert(const AFileName: string; IgnoreDiscard,
  IgnoreExpires: Boolean);
var
  Path: string;
  Old: TCookieDomainNodes;
begin
  Path := NeedName(AFileName);
  EnterCriticalSection(FLock);
  try
    { keep the cookies until the new ones are loaded }
    Old := FNodes;
    FNodes := nil;
    try
      Load(Path, IgnoreDiscard, IgnoreExpires);
    except
      on EPyOSError do
      { the file can not be read: put the old ones back }
      begin
        ClearNodes(FNodes);
        FNodes := Old;
        Old := nil;
        raise;
      end;
    end;
  finally
    { nil after a failure, so nothing is lost }
    ClearNodes(Old);
    LeaveCriticalSection(FLock);
  end;
end;

{ ---- TLWPCookieJar ---- }

function TLWPCookieJar.PyClass: string;
begin
  Result := 'LWPCookieJar';
end;

{ the cookie in the format of an LWP cookie file }
function LwpCookieStr(Cookie: TCookie): string;
var
  H: TCookieAttrs;
  Lists: TCookieAttrLists = nil;
  Rest: TCookieAttrs;
  Swap: TCookieAttr;
  I, J: Integer;
begin
  H := nil;
  { the cookie itself has to come first }
  Append(H, MakeAttr(Cookie.Name, Cookie.Value));
  Append(H, TextAttr('path', Cookie.Path));
  Append(H, TextAttr('domain', Cookie.Domain));
  if Cookie.Port.IsSet then
    Append(H, TextAttr('port', Cookie.Port.Text));
  if Cookie.PathSpecified then
    { a flag is a name without a value }
    Append(H, NoneAttr('path_spec'));
  if Cookie.PortSpecified then
    Append(H, NoneAttr('port_spec'));
  if Cookie.DomainInitialDot then
    Append(H, NoneAttr('domain_dot'));
  if Cookie.Secure then
    Append(H, NoneAttr('secure'));
  { as in Python, an end of 0 is not written }
  if (Cookie.Expires <> NoNumber) and (Cookie.Expires <> 0) then
    Append(H, TextAttr('expires', Time2IsoZ(Cookie.Expires)));
  if Cookie.Discard then
    Append(H, NoneAttr('discard'));
  if Cookie.Comment.Text <> '' then
    Append(H, TextAttr('comment', Cookie.Comment.Text));
  if Cookie.CommentUrl.Text <> '' then
    Append(H, TextAttr('commenturl', Cookie.CommentUrl.Text));

  Rest := Copy(Cookie.Rest);
  { the other attributes in the order of their names }
  for I := 1 to High(Rest) do
    for J := I downto 1 do
      if CompareStr(Rest[J - 1].Name, Rest[J].Name) > 0 then
      begin
        Swap := Rest[J];
        Rest[J] := Rest[J - 1];
        Rest[J - 1] := Swap;
      end;
  for I := 0 to High(Rest) do
    Append(H, TextAttr(Rest[I].Name, Rest[I].ToStr));
  { the version ends the line }
  Append(H, TextAttr('version', NumberText(Cookie.Version)));
  SetLength(Lists, 1);
  Lists[0] := H;
  Result := JoinHeaderWords(Lists);
end;

function TLWPCookieJar.AsLwpStr(IgnoreDiscard, IgnoreExpires: Boolean):
  string;
var
  Cookie: TCookie;
  Now: Double;
begin
  Now := CookieTime;
  Result := '';
  { session cookies and old ones only if asked for }
  for Cookie in Cookies do
    if (IgnoreDiscard or not Cookie.Discard) and
      (IgnoreExpires or not Cookie.IsExpired(Now)) then
      Result := Result + 'Set-Cookie3: ' + LwpCookieStr(Cookie) + #10;
end;

function TLWPCookieJar.Dump(IgnoreDiscard, IgnoreExpires: Boolean): string;
begin
  { There is no LWP Cookies 2.0 format, but this says that there is more in
    here (domain_dot and port_spec). }
  Result := '#LWP-Cookies-2.0'#10 + AsLwpStr(IgnoreDiscard, IgnoreExpires);
end;

{ a cookie of a line of a Set-Cookie3 file }
function LwpCookieOf(const Attrs: TCookieAttrs): TCookie;
type
  TField = (fNone, fPortSpec, fPathSpec, fDomainDot, fSecure, fDiscard,
    fVersion, fPort, fPath, fDomain, fExpires, fComment, fCommentUrl);
const
  Names: array[TField] of string = ('', 'port_spec', 'path_spec',
    'domain_dot', 'secure', 'discard', 'version', 'port', 'path', 'domain',
    'expires', 'comment', 'commenturl');
var
  H: array[TField] of TCookieText;
  Rest: TCookieAttrs;
  I, P: Integer;
  F, Field: TField;
  Version, Expires: Int64;
  Discard: Boolean;
begin
  Rest := nil;
  for F := Low(TField) to High(TField) do
    { nothing seen yet }
    H[F] := NoText;
  for I := 1 to High(Attrs) do
  begin
    Field := fNone;
    { the case of the names does not matter }
    for F := fPortSpec to High(TField) do
      if Lower(Attrs[I].Name) = Names[F] then
        Field := F;
    { any other attribute; the last value counts }
    if Field = fNone then
    begin
      P := High(Rest);
      while (P >= 0) and (Rest[P].Name <> Attrs[I].Name) do
        Dec(P);
      if P >= 0 then
        Rest[P] := Attrs[I]
      else
        Append(Rest, Attrs[I]);
    end
    else
    begin
      H[Field] := AttrText(Attrs[I]);
      { the flags come first in TField; one without a value is set }
      if (Field <= fDiscard) and not H[Field].IsSet then
        H[Field] := 'True';
    end;
  end;
  Discard := H[fDiscard].Text <> '';
  Expires := NoNumber;
  { without a valid end it is a session cookie }
  if not H[fExpires].IsSet or not Iso2Time(H[fExpires].Text, Expires) then
  begin
    Expires := NoNumber;
    Discard := True;
  end;
  { the message that Python gives here }
  if not H[fDomain].IsSet then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''startswith''');
  Version := NoNumber;
  if H[fVersion].IsSet and not TryInt(H[fVersion].Text, Version) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      H[fVersion].Repr);
  Result := TCookie.Create(Version, Attrs[0].Name, AttrText(Attrs[0]),
    { a flag counts as set when it has any text }
    H[fPort], H[fPortSpec].Text <> '', H[fDomain].Text,
    StartsWith('.', H[fDomain].Text), H[fDomainDot].Text <> '',
    H[fPath].Text, H[fPathSpec].Text <> '', H[fSecure].Text <> '', Expires,
    Discard, H[fComment], H[fCommentUrl], Rest);
end;

procedure TLWPCookieJar.ReallyLoad(F: TTextIOWrapper;
  const AFileName: string; IgnoreDiscard, IgnoreExpires: Boolean);
const
  Header = 'Set-Cookie3:';
var
  Now: Double;
  Line: string;
  Attrs: TCookieAttrs;
  Cookie: TCookie;
begin
  if not Search('^\#LWP-Cookies-(\d+\.\d+)', F.ReadLine, RE_ASCII) then
    { DOWNPORT: raise -> error code }
    raise ELoadError.Create(StringX.PythonReprStr(AFileName) +
      ' does not look like a Set-Cookie3 (LWP) format file');
  Now := CookieTime;
  Line := '';
  try
    repeat
      Line := F.ReadLine;
      { the end of the file; an empty line would hold a line feed }
      if Line = '' then
        Break;
      { comments and other lines }
      if not StartsWith(Header, Line) then
        Continue;
      Line := Strip(Copy(Line, Length(Header) + 1, MaxInt));
      for Attrs in SplitHeaderWords([Line]) do
      begin
        Cookie := LwpCookieOf(Attrs);
        { as in Python, skipped unless asked for }
        if (not IgnoreDiscard and Cookie.Discard) or
          (not IgnoreExpires and Cookie.IsExpired(Now)) then
          Cookie.Free
        else
          SetCookie(Cookie);
      end;
    until False;
  except
    { a failure of the disk keeps its own class }
    on EPyOSError do
      raise;
    { all else becomes one error with the line }
    on E: Exception do
    begin
      WarnUnhandled(E);
      { DOWNPORT: raise -> error code }
      raise ELoadError.Create('invalid Set-Cookie3 format file ' +
        StringX.PythonReprStr(AFileName) + ': ' +
        StringX.PythonReprStr(Line));
    end;
  end;
end;

{ ---- TMozillaCookieJar ---- }

function TMozillaCookieJar.PyClass: string;
begin
  Result := 'MozillaCookieJar';
end;

function TMozillaCookieJar.Dump(IgnoreDiscard, IgnoreExpires: Boolean):
  string;
var
  Cookie: TCookie;
  Now: Double;
  Domain, Expires, Name, Value: string;
begin
  Result := NetscapeHeaderText;
  Now := CookieTime;
  for Cookie in Cookies do
  begin
    { session cookies and old ones only if asked for }
    if (not IgnoreDiscard and Cookie.Discard) or
      (not IgnoreExpires and Cookie.IsExpired(Now)) then
      Continue;
    Expires := '';
    { a session cookie has an empty field }
    if Cookie.Expires <> NoNumber then
      Expires := IntToStr(Cookie.Expires);
    Name := Cookie.Name;
    Value := Cookie.Value.Text;
    if not Cookie.Value.IsSet then
    begin
      { cookies.txt takes 'Set-Cookie: foo' for a cookie with no name,
        http.cookiejar for one with no value }
      Value := Name;
      Name := '';
    end;
    Domain := Cookie.Domain;
    if Cookie.HasNonstandardAttr(HttpOnlyAttr) then
      Domain := HttpOnlyPrefix + Domain;
    { seven fields with tabs between them }
    Result := Result + Domain + #9 +
      UpperCase(BoolText(StartsWith('.', Cookie.Domain))) + #9 +
      Cookie.Path + #9 + UpperCase(BoolText(Cookie.Secure)) + #9 + Expires +
      #9 + Name + #9 + Value + #10;
  end;
end;

{ a cookie of a line of a cookies.txt file }
function MozillaCookieOf(const Line: string; const Rest: TCookieAttrs):
  TCookie;
var
  Parts: TStringArray;
  Dot, Discard: Boolean;
  Expires: Int64;
  Name: string;
  Value: TCookieText;
begin
  Parts := SplitAt(Line, #9);
  { exactly seven fields, or the message of Python's unpacking }
  if Length(Parts) <> 7 then
    { DOWNPORT: raise -> error code }
    if Length(Parts) < 7 then
      raise EPyValueError.CreateFmt('not enough values to unpack (expected ' +
        '7, got %d)', [Length(Parts)])
    else
      raise EPyValueError.Create('too many values to unpack (expected 7)');
  Name := Parts[5];
  Value := Parts[6];
  { the other way round from Dump: a name without a value }
  if Name = '' then
  begin
    Name := Parts[6];
    Value := NoText;
  end;
  Dot := StartsWith('.', Parts[0]);
  { the second field repeats whether the domain begins with a dot }
  if (Parts[1] = 'TRUE') <> Dot then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  Discard := Parts[4] = '';
  Expires := NoNumber;
  { the file may hold a fraction }
  if not Discard then
    Expires := HeldTrunc(Csv.PyFloatFromStr(Parts[4]));
  Result := TCookie.Create(0, Name, Value, NoText, False, Parts[0], Dot, Dot,
    Parts[2], False, Parts[3] = 'TRUE', Expires, Discard, NoText, NoText,
    Rest);
end;

procedure TMozillaCookieJar.ReallyLoad(F: TTextIOWrapper;
  const AFileName: string; IgnoreDiscard, IgnoreExpires: Boolean);
var
  Now: Double;
  Line, Bare: string;
  Rest: TCookieAttrs;
  Cookie: TCookie;
  M: TReMatch;
begin
  Now := CookieTime;
  M := Re.ReMatch('#( Netscape)? HTTP Cookie File', F.ReadLine);
  if M = nil then
    { DOWNPORT: raise -> error code }
    raise ELoadError.Create(StringX.PythonReprStr(AFileName) +
      ' does not look like a Netscape format cookies file');
  M.Free;
  Line := '';
  try
    repeat
      Line := F.ReadLine;
      { the end of the file; an empty line would hold a line feed }
      if Line = '' then
        Break;
      Rest := nil;
      { a cookie with the flag httponly has this before it }
      if StartsWith(HttpOnlyPrefix, Line) then
      begin
        Append(Rest, TextAttr(HttpOnlyAttr, ''));
        Delete(Line, 1, Length(HttpOnlyPrefix));
      end;
      { the last field may be absent, so keep any tab at the end }
      if EndsWith(#10, Line) then
        SetLength(Line, Length(Line) - 1);
      { skip comments and blank lines }
      Bare := Strip(Line);
      if (Bare = '') or (Bare[1] in ['#', '$']) then
        Continue;
      Cookie := MozillaCookieOf(Line, Rest);
      { as in Python, skipped unless asked for }
      if (not IgnoreDiscard and Cookie.Discard) or
        (not IgnoreExpires and Cookie.IsExpired(Now)) then
        Cookie.Free
      else
        SetCookie(Cookie);
    until False;
  except
    { a failure of the disk keeps its own class }
    on EPyOSError do
      raise;
    { all else becomes one error with the line }
    on E: Exception do
    begin
      WarnUnhandled(E);
      { DOWNPORT: raise -> error code }
      raise ELoadError.Create('invalid Netscape format cookies file ' +
        StringX.PythonReprStr(AFileName) + ': ' +
        StringX.PythonReprStr(Line));
    end;
  end;
end;

end.
