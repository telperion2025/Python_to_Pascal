unit RequestsX;

{ RequestsX - Free Pascal HTTP client in the style of Python's
  `requests` library. ORIGINAL design from the public requests
  API documentation and observed behaviour; no requests source
  code is ported or translated. This unit lives in units/extras
  (outside the faithful CPython-stdlib claim) with licence note
  in NOTICE.md. Concepts mirrored from requests' documented API:
  Session/requests.get/post entry points, Response objects
  (status_code/headers/text/content/json/ok/raise_for_status/
  history/url/elapsed), CaseInsensitiveDict headers, redirect
  handling with TooManyRedirects, params/data/json arguments,
  session cookies, and the exception hierarchy
  (RequestException and subclasses).

  Backends (documented adaptations):
    - http:// is served by an HTTP/1.1 core in this unit over
      BaseUnix sockets (IPv4; gethostbyname resolution; chunked
      and Content-Length framing; overall-deadline timeouts).
    - https:// is served by an adapter over FPC's fphttpclient
      (+ opensslsockets, included here so linked programs get
      TLS automatically), driven through HTTPMethod with
      redirects disabled (handled by the session layer). Note
      fphttpclient's Get convenience raises on non-2xx before
      reading the body; HTTPMethod does not - verified live
      (https 404 body delivered intact). If a future fphttpclient
      changes this, the adapter's exception path still preserves
      status and headers.
    - Plain backend on Windows is unavailable (raises
      EConnectionError); https via fphttpclient works there.
    - IPv6 literals are not supported by the plain backend.
    - Text decoding is byte-preserving (charset parameter is
      parsed but bytes are returned as-is in the AnsiString).
    - Gzip content-encoding is not decoded (we send
      Accept-Encoding: identity).
    - Session cookies are sent to every host in the session
      (requests scopes them per-domain).
    - No proxy support, no streaming API, no adapters API. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, UrlParser, Json;

type
  ERequestException = class(Exception);
  EConnectionError = class(ERequestException);
  ERequestTimeout = class(ERequestException);
  EHTTPError = class(ERequestException);
  ETooManyRedirects = class(ERequestException);
  EMissingSchema = class(ERequestException);
  EInvalidURL = class(ERequestException);
  EInvalidSchema = class(ERequestException);

  { ---- CaseInsensitiveDict ---- }

  THeaderEntry = record
    Name: string;
    Value: string;
  end;
  THeaderEntries = array of THeaderEntry;

  TCaseInsensitiveDict = record
    Entries: THeaderEntries;
  end;

function CIDNew: TCaseInsensitiveDict;
procedure CIDSet(var D: TCaseInsensitiveDict;
  const Name, Value: string);
procedure CIDAppend(var D: TCaseInsensitiveDict;
  const Name, Value: string);
function CIDTryGet(const D: TCaseInsensitiveDict;
  const Name: string; out Value: string): Boolean;
function CIDGet(const D: TCaseInsensitiveDict;
  const Name: string; const Default: string = ''): string;
function CIDContains(const D: TCaseInsensitiveDict;
  const Name: string): Boolean;
procedure CIDDel(var D: TCaseInsensitiveDict; const Name: string);
procedure CIDAllValues(const D: TCaseInsensitiveDict;
  const Name: string; out Values: TStringArray);
procedure CIDKeys(const D: TCaseInsensitiveDict;
  out Keys: TStringArray);
procedure CIDItems(const D: TCaseInsensitiveDict;
  out Keys: TStringArray; out Values: TStringArray);
function CIDLen(const D: TCaseInsensitiveDict): Integer;
function CIDRepr(const D: TCaseInsensitiveDict): string;

  { ---- Options / Response ---- }

type
  TRequestOptions = record
    ParamNames: TStringArray;
    ParamValues: TStringArray;
    FormNames: TStringArray;
    FormValues: TStringArray;
    BodyText: string;
    HasBody: Boolean;
    JsonText: string;
    HasJson: Boolean;
    ExtraHeaders: TCaseInsensitiveDict;
    TimeoutSec: Double; { -1 = inherit session }
    AllowRedirectsSet: Boolean;
    AllowRedirects: Boolean;
  end;

function NewRequestOptions: TRequestOptions;

type
  TResponse = class;

  TResponseArray = array of TResponse;

  TResponse = class
  private
    FText: string;
    function GetOk: Boolean;
    function GetText: string;
  public
    StatusCode: Integer;
    Reason: string;
    Headers: TCaseInsensitiveDict;
    Content: TByteArray;
    Url: string;
    History: TResponseArray;
    ElapsedMs: Int64;
    CookieNames: TStringArray;
    CookieValues: TStringArray;
    property Ok: Boolean read GetOk;
    property Text: string read GetText;
    function Json: TJsonValue;
    procedure RaiseForStatus;
  end;

  { ---- Session ---- }

type
  TRequestSession = class
  private
    FCookieNames: TStringArray;
    FCookieValues: TStringArray;
    procedure StoreCookiesFrom(const Resp: TResponse);
    function CookieHeader: string;
  public
    Headers: TCaseInsensitiveDict;
    TimeoutSec: Double; { -1 = none }
    MaxRedirects: Integer;
    AllowRedirects: Boolean;
    constructor Create;
    function Request(const Method, Url: string;
      const Opts: TRequestOptions): TResponse;
    function Get(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Get(const Url: string): TResponse; overload;
    function Post(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Post(const Url: string): TResponse; overload;
    function Put(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Put(const Url: string): TResponse; overload;
    function Patch(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Patch(const Url: string): TResponse; overload;
    function Delete(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Delete(const Url: string): TResponse; overload;
    function Head(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Head(const Url: string): TResponse; overload;
    function Options(const Url: string;
      const Opts: TRequestOptions): TResponse;
    function Options(const Url: string): TResponse; overload;
  end;

{ ---- Module-level convenience (requests.get style) ---- }

function HttpRequest(const Method, Url: string;
  const Opts: TRequestOptions): TResponse;
function HttpGet(const Url: string;
  const Opts: TRequestOptions): TResponse; overload;
function HttpGet(const Url: string): TResponse; overload;
function HttpPost(const Url: string;
  const Opts: TRequestOptions): TResponse; overload;
function HttpPost(const Url: string): TResponse; overload;

implementation

uses
  fphttpclient, opensslsockets
  {$IFDEF UNIX}, BaseUnix, Sockets{$ENDIF};

const
  DefaultUserAgent = 'RequestsX/1.0';
  DefaultConnectTimeoutSec: Double = 30.0;

{ ---- small helpers ---- }

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    { only A to Z, for names of headers are ASCII }
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function TrimSpaceStr(const S: string): string;
var
  Lo, Hi: Integer;
begin
  Lo := 1;
  Hi := Length(S);
  { every character up to the blank counts as white space, so CR, LF and tabs
    go too }
  while (Lo <= Hi) and (S[Lo] <= ' ') do
    Inc(Lo);
  while (Hi >= Lo) and (S[Hi] <= ' ') do
    Dec(Hi);
  if Hi < Lo then
    Result := ''
  else
    Result := Copy(S, Lo, Hi - Lo + 1);
end;

function StrToBytesA(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesToStrA(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function BytesConcat(const A, B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(A) do
    Result[I] := A[I];
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
end;

function FormatTimeoutVal(V: Double): string;
begin
  { fifteen digits without zeros at the end, so 5 is shown as 5 and not as 5.0
    }
  Result := Format('%.15g', [V]);
end;

{ ---- CaseInsensitiveDict ---- }

function CIDNew: TCaseInsensitiveDict;
begin
  Result.Entries := nil;
end;

procedure CIDSet(var D: TCaseInsensitiveDict;
  const Name, Value: string);
var
  I: Integer;
  LowerName: string;
begin
  LowerName := LowerAsciiStr(Name);
  { the same name in another spelling is the same entry; the new spelling is
    kept }
  for I := 0 to High(D.Entries) do
    if LowerAsciiStr(D.Entries[I].Name) = LowerName then
    begin
      D.Entries[I].Name := Name;
      D.Entries[I].Value := Value;
      Exit;
    end;
  { a new name goes to the end, so the order of the first setting stays }
  SetLength(D.Entries, Length(D.Entries) + 1);
  D.Entries[High(D.Entries)].Name := Name;
  D.Entries[High(D.Entries)].Value := Value;
end;

procedure CIDAppend(var D: TCaseInsensitiveDict;
  const Name, Value: string);
begin
  { no search: the same header can come several times, such as Set-Cookie }
  SetLength(D.Entries, Length(D.Entries) + 1);
  D.Entries[High(D.Entries)].Name := Name;
  D.Entries[High(D.Entries)].Value := Value;
end;

function CIDTryGet(const D: TCaseInsensitiveDict;
  const Name: string; out Value: string): Boolean;
var
  I: Integer;
  LowerName: string;
begin
  Result := False;
  Value := '';
  LowerName := LowerAsciiStr(Name);
  { from the end, so that the last value of a repeated header counts }
  for I := High(D.Entries) downto 0 do
    if LowerAsciiStr(D.Entries[I].Name) = LowerName then
    begin
      Value := D.Entries[I].Value;
      Exit(True);
    end;
end;

function CIDGet(const D: TCaseInsensitiveDict;
  const Name: string; const Default: string = ''): string;
begin
  if not CIDTryGet(D, Name, Result) then
    Result := Default;
end;

function CIDContains(const D: TCaseInsensitiveDict;
  const Name: string): Boolean;
var
  Dummy: string;
begin
  Result := CIDTryGet(D, Name, Dummy);
end;

procedure CIDDel(var D: TCaseInsensitiveDict; const Name: string);
var
  I, W: Integer;
  LowerName: string;
begin
  { the entries that stay move forward over those that go }
  LowerName := LowerAsciiStr(Name);
  W := 0;
  for I := 0 to High(D.Entries) do
    if LowerAsciiStr(D.Entries[I].Name) <> LowerName then
    begin
      if W <> I then
        D.Entries[W] := D.Entries[I];
      Inc(W);
    end;
  SetLength(D.Entries, W);
end;

procedure CIDAllValues(const D: TCaseInsensitiveDict;
  const Name: string; out Values: TStringArray);
var
  I: Integer;
  LowerName: string;
begin
  Values := nil;
  LowerName := LowerAsciiStr(Name);
  for I := 0 to High(D.Entries) do
    if LowerAsciiStr(D.Entries[I].Name) = LowerName then
    begin
      SetLength(Values, Length(Values) + 1);
      Values[High(Values)] := D.Entries[I].Value;
    end;
end;

procedure CIDKeys(const D: TCaseInsensitiveDict;
  out Keys: TStringArray);
var
  I, J: Integer;
  LowerName: string;
  Found: Boolean;
  LastName: string;
begin
  Keys := nil;
  { each name once, in the order of the first one, with the spelling of the
    last one }
  for I := 0 to High(D.Entries) do
  begin
    LowerName := LowerAsciiStr(D.Entries[I].Name);
    Found := False;
    LastName := D.Entries[I].Name;
    for J := 0 to High(Keys) do
      if LowerAsciiStr(Keys[J]) = LowerName then
      begin
        Found := True;
        Keys[J] := LastName;
      end;
    if not Found then
    begin
      SetLength(Keys, Length(Keys) + 1);
      Keys[High(Keys)] := D.Entries[I].Name;
    end;
  end;
end;

procedure CIDItems(const D: TCaseInsensitiveDict;
  out Keys: TStringArray; out Values: TStringArray);
var
  I: Integer;
  V: string;
begin
  CIDKeys(D, Keys);
  Values := nil;
  SetLength(Values, Length(Keys));
  for I := 0 to High(Keys) do
  begin
    CIDTryGet(D, Keys[I], V);
    Values[I] := V;
  end;
end;

function CIDLen(const D: TCaseInsensitiveDict): Integer;
var
  Keys: TStringArray;
begin
  CIDKeys(D, Keys);
  Result := Length(Keys);
end;

function PyReprStr(const S: string): string;
var
  I, B: Integer;
  Q: Char;
begin
  Q := Chr(39);
  { double quotes only if there are single ones and no double ones, as Python
    does }
  if (Pos(Chr(39), S) > 0) and (Pos(Chr(34), S) = 0) then
    Q := Chr(34);
  Result := Q;
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    { the quote that is used and the backslash are written with a backslash }
    if S[I] = Q then
      Result := Result + Chr(92) + Q
    else if B = 92 then
      Result := Result + Chr(92) + Chr(92)
    else if B = 10 then
      Result := Result + Chr(92) + 'n'
    else if B = 13 then
      Result := Result + Chr(92) + 'r'
    else if B = 9 then
      Result := Result + Chr(92) + 't'
    { other control characters as two hex digits }
    else if (B < 32) or (B = 127) then
      Result := Result + Format('\x%.2x', [B])
    else
      Result := Result + S[I];
  end;
  Result := Result + Q;
end;

function CIDRepr(const D: TCaseInsensitiveDict): string;
var
  Keys, Values: TStringArray;
  I: Integer;
begin
  CIDItems(D, Keys, Values);
  Result := '{';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyReprStr(Keys[I]) + ': ' +
      PyReprStr(Values[I]);
  end;
  Result := Result + '}';
end;


{ ---- Options / Response ---- }

function NewRequestOptions: TRequestOptions;
begin
  Result.ParamNames := nil;
  Result.ParamValues := nil;
  Result.FormNames := nil;
  Result.FormValues := nil;
  Result.BodyText := '';
  Result.HasBody := False;
  Result.JsonText := '';
  Result.HasJson := False;
  Result.ExtraHeaders := CIDNew;
  { -1: the limit of the session counts }
  Result.TimeoutSec := -1;
  Result.AllowRedirectsSet := False;
  { used only when AllowRedirectsSet is True }
  Result.AllowRedirects := True;
end;

function TResponse.GetOk: Boolean;
begin
  { redirects are fine, too, as in requests }
  Result := (StatusCode >= 200) and (StatusCode < 400);
end;

function TResponse.GetText: string;
begin
  { the text is made once, at the first question }
  if FText = '' then
    FText := BytesToStrA(Content);
  Result := FText;
end;

function TResponse.Json: TJsonValue;
begin
  try
    { the text may come from anywhere, so a fault in it becomes an error of
      this unit }
    Result := JsonParse(GetText);
  except
    on E: Exception do
      raise ERequestException.Create(
        Format('JSON decode error: %s', [E.Message]));
  end;
end;

function ReasonDefault(Code: Integer): string;
begin
  case Code of
    400: Result := 'Bad Request';
    401: Result := 'Unauthorized';
    403: Result := 'Forbidden';
    404: Result := 'Not Found';
    405: Result := 'Method Not Allowed';
    408: Result := 'Request Timeout';
    429: Result := 'Too Many Requests';
    500: Result := 'Internal Server Error';
    502: Result := 'Bad Gateway';
    503: Result := 'Service Unavailable';
    504: Result := 'Gateway Timeout';
  else
    Result := '';
  end;
end;

procedure TResponse.RaiseForStatus;
var
  R: string;
begin
  { 4xx: the request was wrong }
  if (StatusCode >= 400) and (StatusCode < 500) then
  begin
    R := Reason;
    { the server may leave the text out }
    if R = '' then
      R := ReasonDefault(StatusCode);
    raise EHTTPError.Create(Format(
      '%d Client Error: %s for url: %s', [StatusCode, R, Url]));
  end;
  { 5xx: the server has failed; all other codes raise nothing }
  if (StatusCode >= 500) and (StatusCode < 600) then
  begin
    R := Reason;
    if R = '' then
      R := ReasonDefault(StatusCode);
    raise EHTTPError.Create(Format(
      '%d Server Error: %s for url: %s', [StatusCode, R, Url]));
  end;
end;

{ ---- raw exchange record ---- }

type
  TRawResponse = record
    StatusCode: Integer;
    Reason: string;
    Headers: TCaseInsensitiveDict;
    Body: TByteArray;
  end;

{ ---- URL validation / building ---- }

function ValidateUrl(const Url: string;
  out Scheme: string): string;
{ Returns lowercased scheme; raises requests-style errors.
  Result is the URL unchanged (fragment retained for now). }
var
  Parts: TSplitResult;
  LowerScheme: string;
  HostPart: string;
begin
  try
    { a port or a bracket that is wrong is noticed here }
    Parts := UrlSplit(Url);
    HostPart := NetlocHostname(Parts.Netloc);
  except
    on E: EUrlParseError do
      raise EInvalidURL.Create(Format(
        'Invalid URL ''%s'': %s', [Url, E.Message]));
  end;
  LowerScheme := LowerAsciiStr(Parts.Scheme);
  { the checks come in the order of requests, for each has its own error }
  if LowerScheme = '' then
    raise EMissingSchema.Create(Format(
      'Invalid URL ''%s'': No scheme supplied. Perhaps you meant https://%s?',
      [Url, Url]));
  if (LowerScheme <> 'http') and (LowerScheme <> 'https') then
    raise EInvalidSchema.Create(Format(
      'No connection adapters were found for ''%s''', [Url]));
  if HostPart = '' then
    raise EInvalidURL.Create(Format(
      'Invalid URL ''%s'': No host supplied', [Url]));
  Scheme := LowerScheme;
  Result := Url;
end;

function AppendParams(const Url: string;
  const Names, Values: TStringArray): string;
var
  Parts: TSplitResult;
  Pairs: TNameValueArray;
  I: Integer;
  Encoded: string;
begin
  if Length(Names) = 0 then
    Exit(Url);
  Pairs := nil;
  SetLength(Pairs, Length(Names));
  for I := 0 to High(Names) do
  begin
    Pairs[I].Name := Names[I];
    { a name without a value gets an empty one }
    if I <= High(Values) then
      Pairs[I].Value := Values[I]
    else
      Pairs[I].Value := '';
  end;
  Encoded := UrlEncode(Pairs);
  Parts := UrlSplit(Url);
  { what the address has already stays in front }
  if Parts.Query <> '' then
    Parts.Query := Parts.Query + '&' + Encoded
  else
    Parts.Query := Encoded;
  { the fragment is for the browser and is not sent }
  Parts.Fragment := '';
  Result := UrlUnsplit(Parts);
end;

function StripUserinfo(const Url: string;
  out Userinfo: string; out HasUserinfo: Boolean): string;
var
  Parts: TSplitResult;
  AtPos: Integer;
  I: Integer;
begin
  Parts := UrlSplit(Url);
  Userinfo := '';
  HasUserinfo := False;
  AtPos := 0;
  { last '@' }
  { the last one, for a password may hold an @ itself }
  for I := 1 to Length(Parts.Netloc) do
    if Parts.Netloc[I] = '@' then
      AtPos := I;
  if AtPos > 0 then
  begin
    Userinfo := Copy(Parts.Netloc, 1, AtPos - 1);
    { the address goes on without the name and the password }
    Parts.Netloc := Copy(Parts.Netloc, AtPos + 1,
      Length(Parts.Netloc) - AtPos);
    HasUserinfo := True;
  end;
  Parts.Fragment := '';
  Result := UrlUnsplit(Parts);
end;

function BasicAuthValue(const Userinfo: string): string;
const
  B64: string =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
var
  Decoded: string;
  Bytes: TByteArray;
  I, A, B, C, N: Integer;
begin
  { %40 and the like are the characters they stand for }
  Decoded := Unquote(Userinfo);
  Bytes := StrToBytesA(Decoded);
  Result := '';
  I := 0;
  { three bytes become four characters of six bits each }
  while I < Length(Bytes) do
  begin
    A := Bytes[I];
    B := 0;
    C := 0;
    { N counts the bytes that are there in this group }
    N := 1;
    if I + 1 < Length(Bytes) then
    begin
      B := Bytes[I + 1];
      Inc(N);
    end;
    if I + 2 < Length(Bytes) then
    begin
      C := Bytes[I + 2];
      Inc(N);
    end;
    Result := Result + B64[(A shr 2) + 1] +
      B64[(((A and 3) shl 4) or (B shr 4)) + 1];
    if N >= 2 then
      Result := Result + B64[(((B and 15) shl 2) or (C shr 6)) + 1]
    { the last group is filled up with = signs }
    else
      Result := Result + '=';
    if N >= 3 then
      Result := Result + B64[(C and 63) + 1]
    else
      Result := Result + '=';
    I := I + 3;
  end;
end;

{ ---- plain HTTP backend (BaseUnix sockets, Unix) ---- }

{$IFDEF UNIX}
type
  PHostEntRec = ^THostEntRec;
  THostEntRec = record
    h_name: PChar;
    h_aliases: ^PChar;
    h_addrtype: cint;
    h_length: cint;
    h_addr_list: ^PChar;
  end;

function ref_gethostbyname(Name: PChar): PHostEntRec; cdecl;
  external 'c' name 'gethostbyname';

function PlainResolveIPv4(const Host: string;
  out AddrBytes: array of Byte): Boolean;
var
  HE: PHostEntRec;
  Written: in_addr;
  Raw: LongWord;
begin
  { StrToHostAddr would give 0.0.0.0 for a name, which is this computer }
  if TryStrToHostAddr(Host, Written) then
  begin
    { s_addr is host byte order here: emit network-order octets }
    Raw := Written.s_addr;
    AddrBytes[0] := Byte((Raw shr 24) and $FF);
    AddrBytes[1] := Byte((Raw shr 16) and $FF);
    AddrBytes[2] := Byte((Raw shr 8) and $FF);
    AddrBytes[3] := Byte(Raw and $FF);
    Exit(True);
  end;
  HE := ref_gethostbyname(PChar(Host));
  if (HE = nil) or (HE^.h_addr_list = nil) or
    (HE^.h_addr_list^ = nil) then
    Exit(False);
  { the address comes in network order }
  Move(HE^.h_addr_list^^, AddrBytes[0], 4);
  Result := True;
end;

procedure PlainSetNonBlocking(Fd: cint);
begin
  fpFcntl(Fd, F_SetFl, fpFcntl(Fd, F_GetFl, 0) or O_NONBLOCK);
end;

function PlainWaitFd(Fd: cint; WantWrite: Boolean;
  TimeoutMs: Integer): Boolean;
var
  Fds: TFDSet;
  TV: TTimeVal;
  R: cint;
begin
  fpFD_ZERO(Fds);
  { both cases put the descriptor into the set; which way is chosen below }
  if WantWrite then
    fpFD_SET(Fd, Fds)
  else
    fpFD_SET(Fd, Fds);
  TV.tv_sec := TimeoutMs div 1000;
  TV.tv_usec := (TimeoutMs mod 1000) * 1000;
  { select tells whether one can write, or whether there is something to read
    }
  if WantWrite then
    R := fpSelect(Fd + 1, nil, @Fds, nil, @TV)
  else
    R := fpSelect(Fd + 1, @Fds, nil, nil, @TV);
  Result := R > 0;
end;

procedure PlainCheckDeadline(HasDeadline: Boolean;
  Deadline: QWord; TimeoutSec: Double;
  const What: string);
begin
  { the limit is for the whole exchange, not for each step }
  if HasDeadline and (GetTickCount64 >= Deadline) then
    raise ERequestTimeout.Create(Format(
      '%s timed out. (timeout=%.15g)', [What, TimeoutSec]));
end;

procedure PlainSendAll(Fd: cint; const Data: TByteArray;
  HasDeadline: Boolean; Deadline: QWord; TimeoutSec: Double);
var
  Off, Sent: SizeInt;
  Rem: QWord;
  WaitMs: Integer;
begin
  Off := 0;
  Rem := 0;
  while Off < Length(Data) do
  begin
    { the system may take only a part of the data }
    Sent := fpSend(Fd, @Data[Off], Length(Data) - Off, 0);
    if Sent > 0 then
    begin
      Inc(Off, Sent);
      Continue;
    end;
    { a signal came in between: try again }
    if (Sent < 0) and (fpGetErrno = ESysEINTR) then
      Continue;
    { the buffer of the system is full: wait until it has room }
    if (Sent < 0) and (fpGetErrno = ESysEAGAIN) then
    begin
      PlainCheckDeadline(HasDeadline, Deadline, TimeoutSec,
        'Write operation');
      { at most 50 ms, so that the deadline is checked often }
      WaitMs := 50;
      if HasDeadline then
      begin
        Rem := Deadline - GetTickCount64;
        if Rem < UInt64(WaitMs) then
          WaitMs := Integer(Rem);
      end;
      PlainWaitFd(Fd, True, WaitMs);
      Continue;
    end;
    raise EConnectionError.Create(Format(
      'send failed: %s', [SysErrorMessage(fpGetErrno)]));
  end;
end;

type
  TPlainReader = record
    Fd: cint;
    Buf: TByteArray;
    HasDeadline: Boolean;
    Deadline: QWord;
    TimeoutSec: Double;
  end;

function PlainFill(var R: TPlainReader): Boolean;
{ Append one recv chunk; True if bytes arrived, False on EOF. }
var
  Chunk: array[0..16383] of Byte;
  N: SizeInt;
  WaitMs: Integer;
  Rem: QWord;
begin
  while True do
  begin
    { also when the server sends a little now and then }
    PlainCheckDeadline(R.HasDeadline, R.Deadline,
      R.TimeoutSec, 'Read operation');
    WaitMs := 50;
    if R.HasDeadline then
    begin
      if GetTickCount64 >= R.Deadline then
        PlainCheckDeadline(True, R.Deadline, R.TimeoutSec,
          'Read operation');
      Rem := R.Deadline - GetTickCount64;
      if Rem < UInt64(WaitMs) then
        WaitMs := Integer(Rem);
    end;
    { nothing yet: look at the deadline again }
    if not PlainWaitFd(R.Fd, False, WaitMs) then
      Continue;
    N := fpRecv(R.Fd, @Chunk[0], SizeOf(Chunk), 0);
    if N > 0 then
    begin
      SetLength(R.Buf, Length(R.Buf) + N);
      Move(Chunk[0], R.Buf[Length(R.Buf) - N], N);
      Exit(True);
    end;
    { the server has closed the connection }
    if N = 0 then
      Exit(False);
    { a signal, or a wake-up without data: try again }
    if fpGetErrno = ESysEINTR then
      Continue;
    if fpGetErrno = ESysEAGAIN then
      Continue;
    raise EConnectionError.Create(Format(
      'recv failed: %s', [SysErrorMessage(fpGetErrno)]));
  end;
end;

function PlainFindLF(const Buf: TByteArray): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(Buf) do
    if Buf[I] = 10 then
      Exit(I);
end;

function PlainReadLine(var R: TPlainReader;
  out Line: string): Boolean;
{ One line without CRLF/LF; False on EOF before any byte. }
var
  Idx, Take: Integer;
begin
  Line := '';
  while True do
  begin
    { look first at what is there already }
    Idx := PlainFindLF(R.Buf);
    if Idx >= 0 then
    begin
      Take := Idx;
      { the CR before the LF does not belong to the line }
      if (Take > 0) and (R.Buf[Take - 1] = 13) then
        Dec(Take);
      SetLength(Line, Take);
      if Take > 0 then
        Move(R.Buf[0], Line[1], Take);
      { the rest stays for the next reading }
      Delete(R.Buf, 0, Idx + 1);
      Exit(True);
    end;
    if not PlainFill(R) then
    begin
      { the end of the data; a last line without an end still counts }
      if Length(R.Buf) = 0 then
        Exit(False);
      SetLength(Line, Length(R.Buf));
      Move(R.Buf[0], Line[1], Length(R.Buf));
      R.Buf := nil;
      Exit(True);
    end;
  end;
end;

function PlainReadExact(var R: TPlainReader; Count: Integer): TByteArray;
var
  Take: Integer;
begin
  Result := nil;
  while Length(Result) < Count do
  begin
    if Length(R.Buf) = 0 then
    begin
      { less than was announced is an error }
      if not PlainFill(R) then
        raise EConnectionError.Create(
          'Connection closed while reading response body');
    end;
    Take := Length(R.Buf);
    { what is too much belongs to the next part }
    if Take > Count - Length(Result) then
      Take := Count - Length(Result);
    SetLength(Result, Length(Result) + Take);
    Move(R.Buf[0], Result[Length(Result) - Take], Take);
    Delete(R.Buf, 0, Take);
  end;
end;

function PlainReadToEOF(var R: TPlainReader): TByteArray;
begin
  { without a length the body goes on until the server closes }
  Result := R.Buf;
  R.Buf := nil;
  while PlainFill(R) do
  begin
    SetLength(Result, Length(Result) + Length(R.Buf));
    Move(R.Buf[0], Result[Length(Result) - Length(R.Buf)],
      Length(R.Buf));
    R.Buf := nil;
  end;
end;

function PlainParseStatusLine(const Line: string;
  out Code: Integer; out Reason: string): Boolean;
var
  CodeStr: string;
  P1, P2: Integer;
begin
  Result := False;
  Code := 0;
  Reason := '';
  { the version, the code and the reason, with blanks between them }
  P1 := Pos(' ', Line);
  if P1 = 0 then
    Exit;
  P2 := Pos(' ', Copy(Line, P1 + 1, Length(Line) - P1));
  { a line without a reason and without its blank is refused }
  if P2 = 0 then
    Exit;
  CodeStr := Copy(Line, P1 + 1, P2 - 1);
  if not TryStrToInt(CodeStr, Code) then
    Exit;
  { the reason may hold blanks itself }
  Reason := Copy(Line, P1 + 1 + P2, Length(Line));
  Result := True;
end;

function PlainExchange(const Method, Url: string;
  const Headers: TCaseInsensitiveDict;
  const Body: TByteArray; TimeoutSec: Double): TRawResponse;
var
  Parts: TSplitResult;
  Host: string;
  Port, I: Integer;
  AddrBytes: array[0..3] of Byte;
  SA: TInetSockAddr;
  Fd: cint;
  R: cint;
  ErrVal: cint;
  LenV: cint;
  HasDeadline: Boolean;
  Deadline, StartTick: QWord;
  ConnectTimeoutSec: Double;
  WaitMs: Integer;
  Rem: QWord;
  HeadStr: string;
  Target: string;
  HostHeaderVal: string;
  Reader: TPlainReader;
  StatusLine, Line: string;
  BodyOut: TByteArray;
  ContentLength: Integer;
  ChunkSizeLine: string;
  HexStr: string;
  ChunkLeft: Integer;
  CodeTmp: Integer;
  Colon, Semi: Integer;
begin
  Result.StatusCode := 0;
  Result.Reason := '';
  Result.Headers := CIDNew;
  Result.Body := nil;
  Parts := UrlSplit(Url);
  Host := NetlocHostname(Parts.Netloc);
  { the socket below is an IPv4 one }
  if Pos(':', Host) > 0 then
    raise EConnectionError.Create(
      'IPv6 literals are not supported by the plain HTTP backend');
  try
    Port := NetlocPort(Parts.Netloc);
  except
    on E: Exception do
      raise EInvalidURL.Create(Format(
        'Invalid URL ''%s'': %s', [Url, E.Message]));
  end;
  { no port in the address: the usual one for http }
  if Port <= 0 then
    Port := 80;
  if not PlainResolveIPv4(Host, AddrBytes) then
    raise EConnectionError.Create(Format(
      'Failed to resolve host ''%s''', [Host]));

  StartTick := GetTickCount64;
  { a negative limit means none }
  HasDeadline := TimeoutSec >= 0;
  if HasDeadline then
    Deadline := StartTick + QWord(Trunc(TimeoutSec * 1000))
  else
    Deadline := 0;
  { even without a limit the connecting does not wait for ever }
  if HasDeadline then
    ConnectTimeoutSec := TimeoutSec
  else
    ConnectTimeoutSec := DefaultConnectTimeoutSec;

  FillChar(SA, SizeOf(SA), 0);
  SA.sin_family := AF_INET;
  SA.sin_port := htons(Word(Port));
  { the bytes are in the order of the network already }
  Move(AddrBytes[0], SA.sin_addr.s_addr, 4);
  Fd := fpSocket(AF_INET, SOCK_STREAM, 0);
  if Fd < 0 then
    raise EConnectionError.Create(Format(
      'socket: %s', [SysErrorMessage(fpGetErrno)]));
  try
    { so that the waiting can be ended by the deadline }
    PlainSetNonBlocking(Fd);
    R := fpConnect(Fd, PSockAddr(@SA), SizeOf(SA));
    { in progress is the usual answer of a socket that does not block }
    if (R <> 0) and (fpGetErrno <> ESysEINPROGRESS) then
      raise EConnectionError.Create(Format(
        'Connection to %s:%d failed: %s',
        [Host, Port, SysErrorMessage(fpGetErrno)]));
    if R <> 0 then
    begin
      WaitMs := Integer(Trunc(ConnectTimeoutSec * 1000));
      if HasDeadline then
      begin
        Rem := Deadline - GetTickCount64;
        if Rem < UInt64(WaitMs) then
          WaitMs := Integer(Rem);
      end;
      { ready for writing means connected or failed }
      if (WaitMs <= 0) or not PlainWaitFd(Fd, True, WaitMs) then
        raise ERequestTimeout.Create(Format(
          'Connect timed out. (connect timeout=%.15g)',
          [ConnectTimeoutSec]));
      ErrVal := 0;
      LenV := SizeOf(ErrVal);
      { this tells which of the two it was }
      fpGetSockOpt(Fd, SOL_SOCKET, SO_ERROR, @ErrVal, @LenV);
      if ErrVal <> 0 then
        raise EConnectionError.Create(Format(
          'Connection to %s:%d failed: %s',
          [Host, Port, SysErrorMessage(ErrVal)]));
    end;

    { request head }
    { only the path and the query go into the first line }
    Target := Parts.Path;
    if Target = '' then
      Target := '/';
    if Parts.Query <> '' then
      Target := Target + '?' + Parts.Query;
    HostHeaderVal := Host;
    { the usual port is not named }
    if Port <> 80 then
      HostHeaderVal := HostHeaderVal + ':' + IntToStr(Port);
    HeadStr := Method + ' ' + Target + ' HTTP/1.1' + #13#10;
    { a Host of the caller goes first }
    if not CIDContains(Headers, 'Host') then
      HeadStr := HeadStr + 'Host: ' + HostHeaderVal + #13#10;
    for I := 0 to High(Headers.Entries) do
      HeadStr := HeadStr + Headers.Entries[I].Name + ': ' +
        Headers.Entries[I].Value + #13#10;
    if Length(Body) > 0 then
    begin
      { the server has to know where the body ends }
      if not CIDContains(Headers, 'Content-Length') then
        HeadStr := HeadStr + 'Content-Length: ' +
          IntToStr(Length(Body)) + #13#10;
    end;
    { one exchange for each connection }
    HeadStr := HeadStr + 'Connection: close' + #13#10 + #13#10;
    PlainSendAll(Fd, StrToBytesA(HeadStr), HasDeadline, Deadline,
      TimeoutSec);
    { the body in a second step }
    if Length(Body) > 0 then
      PlainSendAll(Fd, Body, HasDeadline, Deadline, TimeoutSec);

    Reader.Fd := Fd;
    Reader.Buf := nil;
    Reader.HasDeadline := HasDeadline;
    Reader.Deadline := Deadline;
    Reader.TimeoutSec := TimeoutSec;

    if not PlainReadLine(Reader, StatusLine) then
      raise EConnectionError.Create(
        'Connection closed without response');
    if not PlainParseStatusLine(StatusLine, CodeTmp, Result.Reason) then
      raise ERequestException.Create(Format(
        'Invalid response status line: %s', [StatusLine]));
    Result.StatusCode := CodeTmp;
    Result.Headers := CIDNew;
    { the headers go on until an empty line }
    while PlainReadLine(Reader, Line) do
    begin
      if Line = '' then
        Break;
      Colon := Pos(':', Line);
      if Colon > 0 then
        CIDAppend(Result.Headers,
          TrimSpaceStr(Copy(Line, 1, Colon - 1)),
          TrimSpaceStr(Copy(Line, Colon + 1, Length(Line) - Colon)))
      { a line that starts with a blank goes on with the header before it, an
        old custom }
      else if (Length(Line) >= 1) and (Line[1] = ' ') and
        (Length(Result.Headers.Entries) > 0) then
        Result.Headers.Entries[High(Result.Headers.Entries)].Value :=
          Result.Headers.Entries[High(Result.Headers.Entries)].Value +
          ' ' + TrimSpaceStr(Line);
    end;

    BodyOut := nil;
    { -1: not announced }
    ContentLength := -1;
    if CIDTryGet(Result.Headers, 'Content-Length', Line) then
      ContentLength := StrToIntDef(TrimSpaceStr(Line), -1);
    { these answers never have a body, whatever their headers say }
    if (UpperCase(Method) = 'HEAD') or
      ((Result.StatusCode >= 100) and (Result.StatusCode < 200)) or
      (Result.StatusCode = 204) or (Result.StatusCode = 304) then
    begin
      BodyOut := nil;
    end
    { the body comes in pieces, each with its size in front }
    else if Pos('chunked',
      LowerAsciiStr(CIDGet(Result.Headers, 'Transfer-Encoding'))) > 0 then
    begin
      while True do
      begin
        if not PlainReadLine(Reader, ChunkSizeLine) then
          raise EConnectionError.Create(
            'Connection closed while reading chunked body');
        HexStr := ChunkSizeLine;
        { after a semicolon come extensions, which are not used }
        Semi := Pos(';', HexStr);
        if Semi > 0 then
          HexStr := Copy(HexStr, 1, Semi - 1);
        { the size is a hex number }
        ChunkLeft := StrToIntDef('$' + TrimSpaceStr(HexStr), -1);
        if ChunkLeft < 0 then
          raise ERequestException.Create(Format(
            'Invalid chunk size: %s', [ChunkSizeLine]));
        { the last piece has the size 0 }
        if ChunkLeft = 0 then
        begin
          { trailers until blank line }
          while PlainReadLine(Reader, Line) do
            if Line = '' then
              Break;
          Break;
        end;
        BodyOut := BytesConcat(BodyOut,
          PlainReadExact(Reader, ChunkLeft));
        { consume trailing CRLF }
        if not PlainReadLine(Reader, Line) then
          Break;
      end;
    end
    else if ContentLength >= 0 then
      BodyOut := PlainReadExact(Reader, ContentLength)
    { neither pieces nor a length: up to the end of the connection }
    else
      BodyOut := PlainReadToEOF(Reader);
    Result.Body := BodyOut;
  finally
    { also after an error }
    fpClose(Fd);
  end;
end;
{$ENDIF}

{ ---- HTTPS exchange via fphttpclient ---- }

function HttpsExchange(const Method, Url: string;
  const Headers: TCaseInsensitiveDict;
  const Body: TByteArray; TimeoutSec: Double): TRawResponse;
var
  C: TFPHTTPClient;
  RespStream: TMemoryStream;
  BodyStream: TMemoryStream;
  I: Integer;
  Entry: THeaderEntry;
  Colon, Colon2: Integer;
begin
  Result.StatusCode := 0;
  Result.Reason := '';
  Result.Headers := CIDNew;
  Result.Body := nil;
  C := TFPHTTPClient.Create(nil);
  RespStream := TMemoryStream.Create;
  BodyStream := TMemoryStream.Create;
  try
    { the session follows redirects itself }
    C.AllowRedirect := False;
    if TimeoutSec >= 0 then
    begin
      { here the limit is for each step, not for all of them together }
      C.ConnectTimeout := Cardinal(Trunc(TimeoutSec * 1000));
      C.IOTimeout := Cardinal(Trunc(TimeoutSec * 1000));
    end;
    for I := 0 to High(Headers.Entries) do
    begin
      Entry := Headers.Entries[I];
      { the client makes Host itself, and gives the body as it comes }
      if (LowerAsciiStr(Entry.Name) = 'host') or
        (LowerAsciiStr(Entry.Name) = 'accept-encoding') then
        Continue;
      C.RequestHeaders.Add(Entry.Name + ': ' + Entry.Value);
    end;
    if Length(Body) > 0 then
      BodyStream.WriteBuffer(Body[0], Length(Body));
    BodyStream.Position := 0;
    { no body at all is not the same as an empty one }
    if Length(Body) > 0 then
      C.RequestBody := BodyStream
    else
      C.RequestBody := nil;
    try
      { an empty list of allowed codes: all of them are fine }
      C.HTTPMethod(Method, Url, RespStream, []);
      Result.StatusCode := C.ResponseStatusCode;
      Result.Reason := C.ResponseStatusText;
      Result.Headers := CIDNew;
      for I := 0 to C.ResponseHeaders.Count - 1 do
      begin
        Colon := Pos(':', C.ResponseHeaders[I]);
        if Colon > 0 then
          CIDAppend(Result.Headers,
            TrimSpaceStr(Copy(C.ResponseHeaders[I], 1, Colon - 1)),
            TrimSpaceStr(Copy(C.ResponseHeaders[I], Colon + 1,
              Length(C.ResponseHeaders[I]) - Colon)));
      end;
      RespStream.Position := 0;
      SetLength(Result.Body, RespStream.Size);
      if RespStream.Size > 0 then
        RespStream.ReadBuffer(Result.Body[0], RespStream.Size);
    except
      on E: Exception do
      begin
        if (E is EHTTPClient) and (C.ResponseStatusCode > 0) then
        begin
          { Non-2xx: fphttpclient raises before reading the body;
            status/headers remain available (documented gap). }
          Result.StatusCode := C.ResponseStatusCode;
          Result.Reason := C.ResponseStatusText;
          Result.Headers := CIDNew;
          for I := 0 to C.ResponseHeaders.Count - 1 do
          begin
            Colon2 := Pos(':', C.ResponseHeaders[I]);
            if Colon2 > 0 then
              CIDAppend(Result.Headers,
                TrimSpaceStr(Copy(C.ResponseHeaders[I], 1, Colon2 - 1)),
                TrimSpaceStr(Copy(C.ResponseHeaders[I], Colon2 + 1,
                  Length(C.ResponseHeaders[I]) - Colon2)));
          end;
          Result.Body := nil;
          Exit;
        end;
        { the client has no class of its own for a timeout, only its text
          tells }
        if (TimeoutSec >= 0) and
          ((Pos('reading data', E.Message) > 0) or
           (Pos('timed out', LowerAsciiStr(E.Message)) > 0) or
           (Pos('timeout', LowerAsciiStr(E.Message)) > 0)) then
          raise ERequestTimeout.Create(Format(
            'Read timed out. (read timeout=%.15g)', [TimeoutSec]));
        raise EConnectionError.Create(Format(
          'HTTPS connection failed: %s (%s)',
          [E.Message, E.ClassName]));
      end;
    end;
  finally
    { the client must not free a stream that is freed here }
    C.RequestBody := nil;
    C.Free;
    RespStream.Free;
    BodyStream.Free;
  end;
end;

{ ---- session ---- }

constructor TRequestSession.Create;
begin
  inherited Create;
  Headers := CIDNew;
  CIDSet(Headers, 'User-Agent', DefaultUserAgent);
  CIDSet(Headers, 'Accept', '*/*');
  { the bodies are not unpacked here, so ask for plain ones }
  CIDSet(Headers, 'Accept-Encoding', 'identity');
  FCookieNames := nil;
  FCookieValues := nil;
  TimeoutSec := -1;
  MaxRedirects := 30;
  AllowRedirects := True;
end;

procedure TRequestSession.StoreCookiesFrom(const Resp: TResponse);
var
  Values: TStringArray;
  I, EqPos, J: Integer;
  Pair, Name, Val: string;
begin
  CIDAllValues(Resp.Headers, 'Set-Cookie', Values);
  for I := 0 to High(Values) do
  begin
    { only name and value; path, domain and lifetime are not looked at }
    Pair := TrimSpaceStr(Copy(Values[I], 1,
      Pos(';', Values[I] + ';') - 1));
    EqPos := Pos('=', Pair);
    { a cookie needs a name }
    if EqPos <= 0 then
      Continue;
    Name := TrimSpaceStr(Copy(Pair, 1, EqPos - 1));
    Val := TrimSpaceStr(Copy(Pair, EqPos + 1, Length(Pair)));
    { replace by name }
    J := 0;
    while J < Length(FCookieNames) do
    begin
      { a new value replaces the old one }
      if FCookieNames[J] = Name then
      begin
        FCookieValues[J] := Val;
        Break;
      end;
      Inc(J);
    end;
    { not found: a new cookie }
    if J >= Length(FCookieNames) then
    begin
      SetLength(FCookieNames, Length(FCookieNames) + 1);
      SetLength(FCookieValues, Length(FCookieValues) + 1);
      FCookieNames[High(FCookieNames)] := Name;
      FCookieValues[High(FCookieValues)] := Val;
    end;
  end;
end;

function TRequestSession.CookieHeader: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FCookieNames) do
  begin
    { all in one header, separated by a semicolon and a blank }
    if I > 0 then
      Result := Result + '; ';
    Result := Result + FCookieNames[I] + '=' + FCookieValues[I];
  end;
end;

function IsRedirectStatus(Code: Integer): Boolean;
begin
  { 300 and 304 have no place to go to }
  Result := (Code = 301) or (Code = 302) or (Code = 303) or
    (Code = 307) or (Code = 308);
end;

{ Whether an Authorization header may go along to the address of a
  redirect: only to the same scheme, host and port, or from http to https
  on the usual ports (requests' should_strip_auth). }
function KeepsAuthorization(const OldUrl, NewUrl: string): Boolean;

  function PortOf(const Parts: TSplitResult): Integer;
  begin
    Result := UrlParser.NetlocPort(Parts.Netloc);
    if Result < 0 then
      if LowerCase(Parts.Scheme) = 'https' then
        Result := 443
      else
        Result := 80;
  end;

var
  OldParts, NewParts: TSplitResult;
  OldPort, NewPort: Integer;
begin
  try
    OldParts := UrlParser.UrlSplit(OldUrl);
    NewParts := UrlParser.UrlSplit(NewUrl);
    OldPort := PortOf(OldParts);
    NewPort := PortOf(NewParts);
  except
    on EUrlParseError do
      Exit(False);
  end;
  if LowerCase(UrlParser.NetlocHostname(OldParts.Netloc)) <>
    LowerCase(UrlParser.NetlocHostname(NewParts.Netloc)) then
    Exit(False);
  if LowerCase(OldParts.Scheme) = LowerCase(NewParts.Scheme) then
    Result := OldPort = NewPort
  else
    Result := (LowerCase(NewParts.Scheme) = 'https') and (OldPort = 80) and
      (NewPort = 443);
end;

function TRequestSession.Request(const Method, Url: string;
  const Opts: TRequestOptions): TResponse;
var
  PrevUrl: string;
  DropAuth: Boolean;
  CurMethod, CurUrl, Scheme, CurCT: string;
  Body: TByteArray;
  EffectiveTimeout: Double;
  AllowRedir: Boolean;
  StartTick, HopTick: QWord;
  FinalHeaders: TCaseInsensitiveDict;
  I: Integer;
  EffUrl, Userinfo: string;
  HasUserinfo: Boolean;
  Raw: TRawResponse;
  Resp: TResponse;
  Location: string;
  Hist: TResponseArray;
  Pairs: UrlParser.TNameValueArray;
  SCValues: TStringArray;
  SCI, SCEq: Integer;
  SCPair, SCName, SCVal: string;
begin
  StartTick := GetTickCount64;
  Scheme := '';
  { first of all, so that a wrong address raises before anything is sent }
  ValidateUrl(Url, Scheme);
  CurUrl := AppendParams(Url, Opts.ParamNames, Opts.ParamValues);
  CurMethod := UpperCase(Method);
  Body := nil;
  CurCT := '';
  { JSON first, then a plain body, then a form; only one of them is sent }
  if Opts.HasJson then
  begin
    Body := StrToBytesA(Opts.JsonText);
    CurCT := 'application/json';
  end
  else if Opts.HasBody then
    Body := StrToBytesA(Opts.BodyText)
  else if Length(Opts.FormNames) > 0 then
  begin
    SetLength(Pairs, Length(Opts.FormNames));
    for I := 0 to High(Opts.FormNames) do
    begin
      Pairs[I].Name := Opts.FormNames[I];
      if I <= High(Opts.FormValues) then
        Pairs[I].Value := Opts.FormValues[I];
    end;
    Body := StrToBytesA(UrlEncode(Pairs));
    CurCT := 'application/x-www-form-urlencoded';
  end;
  { the option of this request goes before that of the session }
  if Opts.TimeoutSec >= 0 then
    EffectiveTimeout := Opts.TimeoutSec
  else
    EffectiveTimeout := TimeoutSec;
  if Opts.AllowRedirectsSet then
    AllowRedir := Opts.AllowRedirects
  else
    AllowRedir := AllowRedirects;

  Hist := nil;
  Result := nil;
  PrevUrl := '';
  DropAuth := False;
  { one round for each address, the first and those of the redirects }
  while True do
  begin
    HopTick := GetTickCount64;
    ValidateUrl(CurUrl, Scheme);
    { a password for one computer must not go to another one }
    if (PrevUrl <> '') and not KeepsAuthorization(PrevUrl, CurUrl) then
      DropAuth := True;
    PrevUrl := CurUrl;
    { name and password become a header and leave the address }
    EffUrl := StripUserinfo(CurUrl, Userinfo, HasUserinfo);

    { the headers of the session, then those of the request, which win }
    FinalHeaders := CIDNew;
    for I := 0 to High(Headers.Entries) do
      CIDSet(FinalHeaders, Headers.Entries[I].Name,
        Headers.Entries[I].Value);
    for I := 0 to High(Opts.ExtraHeaders.Entries) do
      CIDSet(FinalHeaders, Opts.ExtraHeaders.Entries[I].Name,
        Opts.ExtraHeaders.Entries[I].Value);
    if DropAuth then
      CIDDel(FinalHeaders, 'Authorization');
    { a type that the caller has set stays }
    if (CurCT <> '') and not CIDContains(FinalHeaders, 'Content-Type') then
      CIDSet(FinalHeaders, 'Content-Type', CurCT);
    if HasUserinfo and
      not CIDContains(FinalHeaders, 'Authorization') then
      CIDSet(FinalHeaders, 'Authorization',
        'Basic ' + BasicAuthValue(Userinfo));
    { a Cookie header of the caller stays, too }
    if (Length(FCookieNames) > 0) and
      not CIDContains(FinalHeaders, 'Cookie') then
      CIDSet(FinalHeaders, 'Cookie', CookieHeader);

    if Scheme = 'http' then
    begin
      {$IFDEF UNIX}
      Raw := PlainExchange(CurMethod, EffUrl, FinalHeaders, Body,
        EffectiveTimeout);
      {$ELSE}
      raise EConnectionError.Create(
        'Plain HTTP backend is unavailable on Windows; use https');
      {$ENDIF}
    end
    else
      Raw := HttpsExchange(CurMethod, EffUrl, FinalHeaders, Body,
        EffectiveTimeout);

    Resp := TResponse.Create;
    Resp.StatusCode := Raw.StatusCode;
    Resp.Reason := Raw.Reason;
    Resp.Headers := Raw.Headers;
    Resp.Content := Raw.Body;
    { the address with the name and the password, as it was asked for }
    Resp.Url := CurUrl;
    Resp.ElapsedMs := Int64(GetTickCount64 - HopTick);
    Resp.History := nil;
    Resp.CookieNames := nil;
    Resp.CookieValues := nil;
    CIDAllValues(Resp.Headers, 'Set-Cookie', SCValues);
    { the cookies of this answer alone; those of the session are kept in
      StoreCookiesFrom }
    for SCI := 0 to High(SCValues) do
    begin
      SCPair := TrimSpaceStr(Copy(SCValues[SCI], 1,
        Pos(';', SCValues[SCI] + ';') - 1));
      SCEq := Pos('=', SCPair);
      if SCEq <= 0 then
        Continue;
      SCName := TrimSpaceStr(Copy(SCPair, 1, SCEq - 1));
      SCVal := TrimSpaceStr(Copy(SCPair, SCEq + 1, Length(SCPair)));
      SetLength(Resp.CookieNames, Length(Resp.CookieNames) + 1);
      SetLength(Resp.CookieValues, Length(Resp.CookieValues) + 1);
      Resp.CookieNames[High(Resp.CookieNames)] := SCName;
      Resp.CookieValues[High(Resp.CookieValues)] := SCVal;
    end;
    StoreCookiesFrom(Resp);

    if AllowRedir and IsRedirectStatus(Resp.StatusCode) then
    begin
      Location := CIDGet(Resp.Headers, 'Location');
      { a redirect without a place is an answer like any other }
      if Location <> '' then
      begin
        if Length(Hist) >= MaxRedirects then
        begin
          Resp.Free;
          raise ETooManyRedirects.Create(Format(
            'Exceeded %d redirects.', [MaxRedirects]));
        end;
        { the answer with the redirect goes into the history }
        SetLength(Hist, Length(Hist) + 1);
        Hist[High(Hist)] := Resp;
        { 303 always becomes GET; after 301 and 302 only a POST does, as
          browsers do it }
        if (Resp.StatusCode = 303) or
          (((Resp.StatusCode = 301) or (Resp.StatusCode = 302)) and
           (CurMethod = 'POST')) then
        begin
          { a HEAD stays one }
          if CurMethod <> 'HEAD' then
            CurMethod := 'GET';
          { 307 and 308 keep the method and the body }
          Body := nil;
          CurCT := '';
        end;
        { the place can be relative to the present address }
        CurUrl := UrlJoin(CurUrl, Location);
        Continue;
      end;
    end;
    Resp.History := Hist;
    { the time for all rounds together }
    Resp.ElapsedMs := Int64(GetTickCount64 - StartTick);
    Result := Resp;
    Break;
  end;
end;

function TRequestSession.Get(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('GET', Url, Opts);
end;

function TRequestSession.Get(const Url: string): TResponse;
begin
  Result := Request('GET', Url, NewRequestOptions);
end;

function TRequestSession.Post(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('POST', Url, Opts);
end;

function TRequestSession.Post(const Url: string): TResponse;
begin
  Result := Request('POST', Url, NewRequestOptions);
end;

function TRequestSession.Put(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('PUT', Url, Opts);
end;

function TRequestSession.Put(const Url: string): TResponse;
begin
  Result := Request('PUT', Url, NewRequestOptions);
end;

function TRequestSession.Patch(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('PATCH', Url, Opts);
end;

function TRequestSession.Patch(const Url: string): TResponse;
begin
  Result := Request('PATCH', Url, NewRequestOptions);
end;

function TRequestSession.Delete(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('DELETE', Url, Opts);
end;

function TRequestSession.Delete(const Url: string): TResponse;
begin
  Result := Request('DELETE', Url, NewRequestOptions);
end;

function TRequestSession.Head(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('HEAD', Url, Opts);
end;

function TRequestSession.Head(const Url: string): TResponse;
begin
  Result := Request('HEAD', Url, NewRequestOptions);
end;

function TRequestSession.Options(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := Request('OPTIONS', Url, Opts);
end;

function TRequestSession.Options(const Url: string): TResponse;
begin
  Result := Request('OPTIONS', Url, NewRequestOptions);
end;

{ ---- module-level convenience ---- }

function HttpRequest(const Method, Url: string;
  const Opts: TRequestOptions): TResponse;
var
  Sess: TRequestSession;
begin
  { a session for one request, so no cookies stay }
  Sess := TRequestSession.Create;
  try
    Result := Sess.Request(Method, Url, Opts);
  finally
    Sess.Free;
  end;
end;

function HttpGet(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := HttpRequest('GET', Url, Opts);
end;

function HttpGet(const Url: string): TResponse;
begin
  Result := HttpRequest('GET', Url, NewRequestOptions);
end;

function HttpPost(const Url: string;
  const Opts: TRequestOptions): TResponse;
begin
  Result := HttpRequest('POST', Url, Opts);
end;

function HttpPost(const Url: string): TResponse;
begin
  Result := HttpRequest('POST', Url, NewRequestOptions);
end;

end.
