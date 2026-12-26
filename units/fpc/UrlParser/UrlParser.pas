unit UrlParser;

{ UrlParser - Free Pascal port of Python's urllib.parse module (subset).

  Translated from CPython Lib/urllib/parse.py (3.12 branch,
  SHA 40533a4): urlparse/urlsplit (with the WHATWG C0-control
  stripping and unsafe-byte removal, bracketed-host validation,
  and NFKC netloc check), urlunparse/urlunsplit, urljoin,
  urldefrag, quote/quote_plus/quote_from_bytes,
  unquote/unquote_plus/unquote_to_bytes, urlencode, parse_qs/
  parse_qsl, and the legacy splittype/splithost-family helpers.

  Checked against 3415 cases of CPython (urlparse_goldens.inc,
  written by src/urlparse_goldens.py).

  Documented adaptations:
    - Strings are UTF-8 byte strings; operations are byte-based
      (equivalent for the ASCII syntax of URLs).
    - A URL given as bytes: UrlSplit and the others take it as it is,
      as a Pascal string holds bytes anyway, and Python's result only
      differs in its type. CheckAsciiUrl raises the error that Python
      raises for bytes outside of ASCII. ParseQslBytes and
      ParseQsBytes give the bytes of a query, which are not decoded.
    - Encodings are those of the unit Codecs, and all the others too
      once the program has called Encodings.RegisterEncodings. A codec
      that is not known and text that a codec cannot handle raise
      EUrlParseError, with Python's message.
    - Quote with 'utf-8' and 'strict' quotes the bytes of the text as
      they are, also if they are no valid UTF-8.
    - UrlEncodeQuery takes the dict or the list of pairs as a
      TJsonValue; UrlEncode and UrlEncodeDoseq take strings.
    - SplitNPort gives the largest Integer for a longer number.
    - Deprecation warnings for the legacy split* helpers and
      to_bytes() are not reproduced. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  EUrlParseError = class(EArgumentException);

  TSplitResult = record
    Scheme: string;
    Netloc: string;
    Path: string;
    Query: string;
    Fragment: string;
  end;

  TParseResult = record
    Scheme: string;
    Netloc: string;
    Path: string;
    Params: string;
    Query: string;
    Fragment: string;
  end;

  TUrlDefragResult = record
    Url: string;
    Fragment: string;
  end;

  TNameValuePair = record
    Name: string;
    Value: string;
  end;
  TNameValueArray = array of TNameValuePair;

  TQueryGroup = record
    Name: string;
    Values: TStringArray;
  end;
  TQueryGroups = array of TQueryGroup;

  { the quote_via of urlencode: Quote, QuotePlus or one of the program }
  TQuoteVia = function(const S, Safe, Encoding, Errors: string): string;

const
  UsesRelative: array[0..19] of string = ('', 'ftp', 'http', 'gopher',
    'nntp', 'imap', 'wais', 'file', 'https', 'shttp', 'mms', 'prospero',
    'rtsp', 'rtsps', 'rtspu', 'sftp', 'svn', 'svn+ssh', 'ws', 'wss');
  UsesNetloc: array[0..26] of string = ('', 'ftp', 'http', 'gopher',
    'nntp', 'telnet', 'imap', 'wais', 'file', 'mms', 'https', 'shttp',
    'snews', 'prospero', 'rtsp', 'rtsps', 'rtspu', 'rsync', 'svn',
    'svn+ssh', 'sftp', 'nfs', 'git', 'git+ssh', 'ws', 'wss', 'itms-services');
  UsesParams: array[0..15] of string = ('', 'ftp', 'hdl', 'prospero',
    'http', 'imap', 'https', 'shttp', 'rtsp', 'rtsps', 'rtspu', 'sip',
    'sips', 'mms', 'sftp', 'tel');
  UsesQuery: array[0..12] of string = ('', 'http', 'wais', 'imap',
    'https', 'shttp', 'mms', 'gopher', 'rtsp', 'rtsps', 'rtspu', 'sip', 'sips');
  UsesFragment: array[0..12] of string = ('', 'ftp', 'hdl', 'http',
    'gopher', 'news', 'nntp', 'wais', 'https', 'shttp', 'snews', 'file',
    'prospero');
  SchemeChars: string = 'abcdefghijklmnopqrstuvwxyz' +
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-.';

function UrlSplit(const Url: string; const Scheme: string = '';
  AllowFragments: Boolean = True): TSplitResult;
function UrlParse(const Url: string; const Scheme: string = '';
  AllowFragments: Boolean = True): TParseResult;
function UrlUnsplit(const S: TSplitResult): string;
function UrlUnparse(const P: TParseResult): string;
function UrlJoin(const Base, Url: string;
  AllowFragments: Boolean = True): string;
function UrlDefrag(const Url: string): TUrlDefragResult;
function ParseResultGetUrl(const P: TParseResult): string;
function SplitResultGetUrl(const S: TSplitResult): string;
function DefragResultGetUrl(const D: TUrlDefragResult): string;

function NetlocUsername(const Netloc: string): string;
{ False where Python has None for the username }
function NetlocHasUsername(const Netloc: string): Boolean;
function NetlocPassword(const Netloc: string): string;
function NetlocHasPassword(const Netloc: string): Boolean;
function NetlocHostname(const Netloc: string): string;
function NetlocPort(const Netloc: string): Integer;

function QuoteFromBytes(const B: TByteArray;
  const Safe: string = '/'): string;
function Quote(const S: string; const Safe: string = '/';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'): string;
function QuotePlus(const S: string; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'): string;
function UnquoteToBytes(const S: string): TByteArray;
function Unquote(const S: string;
  const Encoding: string = 'utf-8'; const Errors: string = 'replace'): string;
function UnquotePlus(const S: string;
  const Encoding: string = 'utf-8'; const Errors: string = 'replace'): string;

function ParseQsl(const Qs: string; KeepBlankValues: Boolean = False;
  StrictParsing: Boolean = False; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'; MaxNumFields: Integer = -1;
  const Separator: string = '&'): TNameValueArray;
function ParseQs(const Qs: string; KeepBlankValues: Boolean = False;
  StrictParsing: Boolean = False; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'; MaxNumFields: Integer = -1;
  const Separator: string = '&'): TQueryGroups;
{ parse_qsl and parse_qs of bytes: the bytes of the names and values }
function ParseQslBytes(const Qs: RawByteString;
  KeepBlankValues: Boolean = False; StrictParsing: Boolean = False;
  MaxNumFields: Integer = -1; const Separator: string = '&'): TNameValueArray;
function ParseQsBytes(const Qs: RawByteString;
  KeepBlankValues: Boolean = False; StrictParsing: Boolean = False;
  MaxNumFields: Integer = -1; const Separator: string = '&'): TQueryGroups;
{ a QuoteVia of nil stands for QuotePlus }
function UrlEncode(const Pairs: TNameValueArray; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict';
  QuoteVia: TQuoteVia = nil): string;
function UrlEncodeDoseq(const Names: TStringArray;
  const ValueLists: array of TStringArray; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict';
  QuoteVia: TQuoteVia = nil): string;
{ urlencode of an object, or of an array of arrays with a name and a
  value; every value is written as str() does }
function UrlEncodeQuery(const Query: TJsonValue; Doseq: Boolean = False;
  const Safe: string = ''; const Encoding: string = 'utf-8';
  const Errors: string = 'strict'; QuoteVia: TQuoteVia = nil): string;

{ to_bytes: the URL, if it is ASCII }
function ToBytes(const Url: string): string;
{ what Python does first with a URL that is bytes: the same text, or an
  error if it is not ASCII }
function CheckAsciiUrl(const Url: RawByteString): string;

function Unwrap(const Url: string): string;
procedure SplitType(const Url: string; out Scheme, Data: string;
  out Found: Boolean);
procedure SplitHost(const Url: string; out HostPort, Path: string;
  out Found: Boolean);
procedure SplitUser(const Host: string; out User, Rest: string;
  out Found: Boolean);
procedure SplitPasswd(const User: string; out Name, Passwd: string;
  out Found: Boolean);
procedure SplitPort(const Host: string; out HostPart, Port: string;
  out Found: Boolean);
procedure SplitNPort(const Host: string; Defport: Integer;
  out HostPart: string; out Port: Integer; out PortIsNone: Boolean);
procedure SplitQuery(const Url: string; out Path, Query: string;
  out Found: Boolean);
procedure SplitTag(const Url: string; out Path, Tag: string;
  out Found: Boolean);
procedure SplitAttr(const Url: string; out First: string;
  out Rest: TStringArray);
procedure SplitValue(const Attr: string; out Name, Value: string;
  out Found: Boolean);

implementation

uses
  IpAddress, StringX, HtmlParser, Codecs;

{ ---- generic string helpers (byte-based) ---- }

function LowerAscii(const S: string): string;
var
  I: Integer;
  B: Byte;
begin
  Result := S;
  for I := 1 to Length(Result) do
  begin
    B := Byte(Ord(Result[I]));
    { only A to Z, whatever the locale }
    if (B >= Ord('A')) and (B <= Ord('Z')) then
      Result[I] := Chr(B + 32);
  end;
end;

function IsAsciiAlphaByte(B: Byte): Boolean;
begin
  Result := ((B >= Ord('a')) and (B <= Ord('z'))) or
    ((B >= Ord('A')) and (B <= Ord('Z')));
end;

function IsSchemeCharByte(B: Byte): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(SchemeChars) do
    if B = Byte(Ord(SchemeChars[I])) then
      Exit(True);
  Result := False;
end;

function IsDigitCh(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsHexCh(C: Char): Boolean;
begin
  Result := IsDigitCh(C) or ((C >= 'a') and (C <= 'f')) or
    ((C >= 'A') and (C <= 'F'));
end;

function HexValCh(C: Char): Integer;
begin
  if IsDigitCh(C) then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - Ord('a') + 10
  else
    Result := Ord(C) - Ord('A') + 10;
end;

function StripC0Left(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  { control characters and the space }
  while (I <= Length(S)) and (Byte(Ord(S[I])) <= 32) do
    Inc(I);
  Result := Copy(S, I, Length(S) - I + 1);
end;

function StripC0Both(const S: string): string;
var
  Lo, Hi: Integer;
begin
  Lo := 1;
  Hi := Length(S);
  while (Lo <= Hi) and (Byte(Ord(S[Lo])) <= 32) do
    Inc(Lo);
  while (Hi >= Lo) and (Byte(Ord(S[Hi])) <= 32) do
    Dec(Hi);
  { nothing is left }
  if Hi < Lo then
    Result := ''
  else
    Result := Copy(S, Lo, Hi - Lo + 1);
end;

function RemoveByteEverywhere(const S: string; B: Byte): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if Byte(Ord(S[I])) <> B then
      Result := Result + S[I];
end;

function RemoveUnsafe(const S: string): string;
begin
  { tab, line feed and carriage return may not be in a URL }
  Result := RemoveByteEverywhere(S, 9);
  Result := RemoveByteEverywhere(Result, 13);
  Result := RemoveByteEverywhere(Result, 10);
end;

procedure PartitionFirst(const S: string; Sep: Char;
  out Before, After: string; out Found: Boolean);
var
  I: Integer;
begin
  I := Pos(Sep, S);
  { split at the first separator }
  if I > 0 then
  begin
    Before := Copy(S, 1, I - 1);
    After := Copy(S, I + 1, Length(S) - I);
    Found := True;
  end
  else
  begin
    Before := S;
    After := '';
    Found := False;
  end;
end;

procedure RPartitionLast(const S: string; Sep: Char;
  out Before, After: string; out Found: Boolean);
var
  I: Integer;
begin
  { without a separator, all of it is in Before }
  Found := False;
  Before := S;
  After := '';
  for I := Length(S) downto 1 do
    if S[I] = Sep then
    begin
      Before := Copy(S, 1, I - 1);
      After := Copy(S, I + 1, Length(S) - I);
      Found := True;
      Exit;
    end;
end;

function StartsWithStr(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function ContainsStr(const S, Sub: string): Boolean;
begin
  Result := Pos(Sub, S) > 0;
end;

{ ---- netloc checks ---- }

function IsHexChLower(C: Char): Boolean;
begin
  Result := ((C >= '0') and (C <= '9')) or ((C >= 'a') and (C <= 'f')) or
    ((C >= 'A') and (C <= 'F'));
end;

procedure CheckBracketedHost(const Hostname: string);
var
  I, DotPos: Integer;
  IPvFutureOk: Boolean;
  A: TIpAddress;
begin
  { the form v1.something, for addresses of the future }
  if (Length(Hostname) > 0) and (Hostname[1] = 'v') then
  begin
    IPvFutureOk := False;
    I := 2;
    while (I <= Length(Hostname)) and IsHexChLower(Hostname[I]) do
      Inc(I);
    { at least one digit, then a point, then at least one character }
    if (I > 2) and (I <= Length(Hostname)) and (Hostname[I] = '.') and
      (I < Length(Hostname)) then
    begin
      IPvFutureOk := True;
      for DotPos := I + 1 to Length(Hostname) do
        if Hostname[DotPos] = Chr(10) then
          IPvFutureOk := False;
    end;
    if not IPvFutureOk then
      raise EUrlParseError.Create('IPvFuture address is invalid');
  end
  else
  begin
    { anything else must be an IPv6 address }
    try
      A := ParseIpAddressStr(Hostname);
    except
      on E: Exception do
        raise EUrlParseError.Create(E.Message);
    end;
    if A.Version = 4 then
      raise EUrlParseError.Create('An IPv4 address cannot be in brackets');
  end;
end;

procedure CheckBracketedNetloc(const Netloc: string);
var
  HostnameAndPort, BeforeBracket, Bracketed, Hostname, PortRest: string;
  HaveOpen: Boolean;
  AfterBracket: string;
begin
  { the part before the last @ is the user }
  RPartitionLast(Netloc, '@', HostnameAndPort, AfterBracket, HaveOpen);
  if not HaveOpen then
    HostnameAndPort := Netloc
  else
    HostnameAndPort := AfterBracket;
  PartitionFirst(HostnameAndPort, '[', BeforeBracket, Bracketed, HaveOpen);
  { the bracket must be the first character of the host }
  if HaveOpen then
  begin
    if BeforeBracket <> '' then
      raise EUrlParseError.Create('Invalid IPv6 URL');
    PartitionFirst(Bracketed, ']', Hostname, PortRest, HaveOpen);
    { only a port may follow the closing bracket }
    if PortRest <> '' then
      if not StartsWithStr(PortRest, ':') then
        raise EUrlParseError.Create('Invalid IPv6 URL');
  end
  else
    PartitionFirst(HostnameAndPort, ':', Hostname, PortRest, HaveOpen);
  CheckBracketedHost(Hostname);
end;

{ True for the characters whose NFKC form holds one of / ? # @ and :,
  such as the sign for account of }
function HidesDelimiter(Cp: Integer): Boolean;
begin
  case Cp of
    $2047..$2049, $2100, $2101, $2105, $2106, $2A74, $FE13, $FE16, $FE55,
      $FE56, $FE5F, $FE6B, $FF03, $FF0F, $FF1A, $FF1F, $FF20:
      Result := True;
  else
    Result := False;
  end;
end;

procedure CheckNetloc(const Netloc: string);
var
  I, Cp, Len: Integer;
begin
  { such a character could hide the real end of the host. The normal form
    of a longer text has these signs only where a single character has
    them, so there is no need to normalize it. }
  I := 1;
  while I <= Length(Netloc) do
  begin
    if not StringX.FmtUtf8Decode(Netloc, I, Cp, Len) then
      Len := 1
    else if HidesDelimiter(Cp) then
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create(
        'netloc ''' + Netloc +
        ''' contains invalid characters under NFKC normalization');
    Inc(I, Len);
  end;
end;

{ ---- urlsplit / urlparse ---- }

function LastSlashPos(const S: string): Integer; forward;
function InUsesNetloc(const Scheme: string): Boolean; forward;
function MakeParseResult(const Scheme, Netloc, Path, Params, Query,
  Fragment: string): TParseResult; forward;
procedure AppendStr(var Arr: TStringArray; const S: string); forward;
function SplitCharStr(const S: string; Sep: Char): TStringArray; forward;
procedure AppendByte(var Arr: TByteArray; B: Byte); forward;

procedure SplitNetloc(const Url: string; StartPos: Integer;
  out Netloc, Rest: string);
var
  Delim, I, P: Integer;
  C: Char;
const
  Delims: array[0..2] of Char = ('/', '?', '#');
begin
  { to the end if there is none of them }
  Delim := Length(Url) + 1;
  for I := 0 to 2 do
  begin
    C := Delims[I];
    { the first of the three ends the host }
    P := Pos(C, Copy(Url, StartPos, Length(Url) - StartPos + 1));
    if P > 0 then
      if StartPos + P - 1 < Delim then
        Delim := StartPos + P - 1;
  end;
  Netloc := Copy(Url, StartPos, Delim - StartPos);
  Rest := Copy(Url, Delim, Length(Url) - Delim + 1);
end;

function UrlSplit(const Url: string; const Scheme: string = '';
  AllowFragments: Boolean = True): TSplitResult;
var
  U, Sch, RestTmp: string;
  I, ColonPos: Integer;
  Netloc, Fragment, Query: string;
  AllSchemeChars: Boolean;
  HasBracket, HasClose: Boolean;
begin
  { at the start only, as spaces at the end belong to the path }
  U := StripC0Left(Url);
  Sch := StripC0Both(Scheme);
  U := RemoveUnsafe(U);
  Sch := RemoveUnsafe(Sch);
  Netloc := '';
  Query := '';
  Fragment := '';
  { the scheme ends at the first colon }
  ColonPos := Pos(':', U);
  if (ColonPos > 1) and IsAsciiAlphaByte(Byte(Ord(U[1]))) then
  begin
    AllSchemeChars := True;
    for I := 1 to ColonPos - 1 do
      if not IsSchemeCharByte(Byte(Ord(U[I]))) then
        AllSchemeChars := False;
    { else the colon belongs to the path }
    if AllSchemeChars then
    begin
      Sch := LowerAscii(Copy(U, 1, ColonPos - 1));
      U := Copy(U, ColonPos + 1, Length(U) - ColonPos);
    end;
  end;
  { two slashes start the host }
  if StartsWithStr(U, '//') then
  begin
    SplitNetloc(U, 3, Netloc, RestTmp);
    U := RestTmp;
    HasBracket := Pos('[', Netloc) > 0;
    HasClose := Pos(']', Netloc) > 0;
    { brackets come in pairs }
    if (HasBracket and not HasClose) or (HasClose and not HasBracket) then
      raise EUrlParseError.Create('Invalid IPv6 URL');
    if HasBracket and HasClose then
      CheckBracketedNetloc(Netloc);
  end;
  if AllowFragments and (Pos('#', U) > 0) then
  begin
    { the fragment goes first, as it may contain a question mark }
    I := Pos('#', U);
    Fragment := Copy(U, I + 1, Length(U) - I);
    U := Copy(U, 1, I - 1);
  end;
  if Pos('?', U) > 0 then
  begin
    I := Pos('?', U);
    Query := Copy(U, I + 1, Length(U) - I);
    U := Copy(U, 1, I - 1);
  end;
  CheckNetloc(Netloc);
  Result.Scheme := Sch;
  Result.Netloc := Netloc;
  Result.Path := U;
  Result.Query := Query;
  Result.Fragment := Fragment;
end;

procedure SplitParams(const Url: string; out Path, Params: string);
var
  I: Integer;
begin
  { only the last part of the path can have parameters }
  if Pos('/', Url) > 0 then
  begin
    I := Pos(';', Copy(Url, LastSlashPos(Url), Length(Url)));
    if I = 0 then
    begin
      Path := Url;
      Params := '';
      Exit;
    end;
    { the place in the whole path }
    I := LastSlashPos(Url) + I - 1;
  end
  else
    I := Pos(';', Url);
  { no semicolon }
  if I = 0 then
  begin
    Path := Url;
    Params := '';
  end
  else
  begin
    Path := Copy(Url, 1, I - 1);
    Params := Copy(Url, I + 1, Length(Url) - I);
  end;
end;

function LastSlashPos(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := Length(S) downto 1 do
    if S[I] = '/' then
      Exit(I);
end;

function InUsesParams(const Scheme: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(UsesParams) do
    if UsesParams[I] = Scheme then
      Exit(True);
  Result := False;
end;

function UrlParse(const Url: string; const Scheme: string = '';
  AllowFragments: Boolean = True): TParseResult;
var
  SR: TSplitResult;
begin
  SR := UrlSplit(Url, Scheme, AllowFragments);
  Result.Scheme := SR.Scheme;
  Result.Netloc := SR.Netloc;
  Result.Path := SR.Path;
  Result.Query := SR.Query;
  Result.Fragment := SR.Fragment;
  { only some schemes have parameters }
  if InUsesParams(SR.Scheme) and (Pos(';', SR.Path) > 0) then
    SplitParams(SR.Path, Result.Path, Result.Params)
  else
    Result.Params := '';
end;

function UrlUnsplit(const S: TSplitResult): string;
var
  U: string;
begin
  U := S.Path;
  if S.Netloc <> '' then
  begin
    { without this, the path would run into the host }
    if (U <> '') and (U[1] <> '/') then
      U := '/' + U;
    U := '//' + S.Netloc + U;
  end
  { a path with two slashes would be taken for a host }
  else if StartsWithStr(U, '//') then
    U := '//' + U
  { an empty host, such as in file:///name }
  else if (S.Scheme <> '') and InUsesNetloc(S.Scheme) and
    ((U = '') or (U[1] = '/')) then
    U := '//' + U;
  if S.Scheme <> '' then
    U := S.Scheme + ':' + U;
  if S.Query <> '' then
    U := U + '?' + S.Query;
  if S.Fragment <> '' then
    U := U + '#' + S.Fragment;
  Result := U;
end;

function InUsesNetloc(const Scheme: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(UsesNetloc) do
    if UsesNetloc[I] = Scheme then
      Exit(True);
  Result := False;
end;

function InUsesRelative(const Scheme: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(UsesRelative) do
    if UsesRelative[I] = Scheme then
      Exit(True);
  Result := False;
end;

function UrlUnparse(const P: TParseResult): string;
var
  SR: TSplitResult;
  U: string;
begin
  U := P.Path;
  if P.Params <> '' then
    { the parameters are a part of the path here }
    U := U + ';' + P.Params;
  SR.Scheme := P.Scheme;
  SR.Netloc := P.Netloc;
  SR.Path := U;
  SR.Query := P.Query;
  SR.Fragment := P.Fragment;
  Result := UrlUnsplit(SR);
end;

function ParseResultGetUrl(const P: TParseResult): string;
begin
  Result := UrlUnparse(P);
end;

function SplitResultGetUrl(const S: TSplitResult): string;
begin
  Result := UrlUnsplit(S);
end;

function DefragResultGetUrl(const D: TUrlDefragResult): string;
begin
  if D.Fragment <> '' then
    Result := D.Url + '#' + D.Fragment
  else
    Result := D.Url;
end;

function UrlDefrag(const Url: string): TUrlDefragResult;
var
  P: TParseResult;
begin
  { without a fragment the text stays as it is }
  if Pos('#', Url) > 0 then
  begin
    P := UrlParse(Url);
    Result.Url := UrlUnparse(
      MakeParseResult(P.Scheme, P.Netloc, P.Path, P.Params, P.Query, ''));
    Result.Fragment := P.Fragment;
  end
  else
  begin
    Result.Url := Url;
    Result.Fragment := '';
  end;
end;

function MakeParseResult(const Scheme, Netloc, Path, Params, Query,
  Fragment: string): TParseResult;
begin
  Result.Scheme := Scheme;
  Result.Netloc := Netloc;
  Result.Path := Path;
  Result.Params := Params;
  Result.Query := Query;
  Result.Fragment := Fragment;
end;

function UrlJoin(const Base, Url: string;
  AllowFragments: Boolean = True): string;
var
  B, R: TParseResult;
  BaseParts, Segments, Resolved: TStringArray;
  Seg: string;
  I, J: Integer;
  NewPath: string;
begin
  if Base = '' then
    Exit(Url);
  if Url = '' then
    Exit(Base);
  B := UrlParse(Base, '', AllowFragments);
  { a relative address takes the scheme of the base }
  R := UrlParse(Url, B.Scheme, AllowFragments);
  { nothing to join }
  if (R.Scheme <> B.Scheme) or not InUsesRelative(R.Scheme) then
    Exit(Url);
  if InUsesNetloc(R.Scheme) then
  begin
    { it has a host of its own, so it is complete }
    if R.Netloc <> '' then
      Exit(UrlUnparse(R));
    R.Netloc := B.Netloc;
  end;
  { only a query or a fragment: the same document }
  if (R.Path = '') and (R.Params = '') then
  begin
    R.Path := B.Path;
    R.Params := B.Params;
    if R.Query = '' then
      R.Query := B.Query;
    Exit(UrlUnparse(R));
  end;
  BaseParts := SplitCharStr(B.Path, '/');
  { the name of the document is replaced }
  if BaseParts[High(BaseParts)] <> '' then
    SetLength(BaseParts, Length(BaseParts) - 1);
  { a path from the root }
  if (Length(R.Path) > 0) and (R.Path[1] = '/') then
    Segments := SplitCharStr(R.Path, '/')
  else
  begin
    Segments := nil;
    { the folders of the base, then the new parts }
    for J := 0 to High(BaseParts) do
      AppendStr(Segments, BaseParts[J]);
    for J := 0 to High(SplitCharStr(R.Path, '/')) do
      AppendStr(Segments, SplitCharStr(R.Path, '/')[J]);
    if Length(Segments) > 2 then
    begin
      { segments[1:-1] = filter(None, segments[1:-1]) }
      Resolved := nil;
      AppendStr(Resolved, Segments[0]);
      { drop empty parts, but not the first and the last one }
      for J := 1 to Length(Segments) - 2 do
        if Segments[J] <> '' then
          AppendStr(Resolved, Segments[J]);
      AppendStr(Resolved, Segments[High(Segments)]);
      Segments := Resolved;
    end;
  end;
  Resolved := nil;
  for I := 0 to High(Segments) do
  begin
    Seg := Segments[I];
    if Seg = '..' then
    { go up, but never above the root }
    begin
      if Length(Resolved) > 0 then
        SetLength(Resolved, Length(Resolved) - 1);
    end
    else if Seg <> '.' then
      AppendStr(Resolved, Seg);
  end;
  { the result is a folder, so it ends with a slash }
  if (Length(Segments) > 0) and
    ((Segments[High(Segments)] = '.') or (Segments[High(Segments)] = '..')) then
    AppendStr(Resolved, '');
  NewPath := '';
  for I := 0 to High(Resolved) do
  begin
    if I > 0 then
      NewPath := NewPath + '/';
    NewPath := NewPath + Resolved[I];
  end;
  { a host always has a path }
  if NewPath = '' then
    NewPath := '/';
  R.Path := NewPath;
  Result := UrlUnparse(R);
end;

procedure AppendStr(var Arr: TStringArray; const S: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := S;
end;

function SplitCharStr(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    { a last part without a separator, even if it is empty }
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

{ ---- netloc properties ---- }

procedure NetlocUserinfo(const Netloc: string;
  out Username, Password: string; out HasInfo, HasPassword: Boolean);
var
  Userinfo, Hostinfo: string;
begin
  { the last @, as the password may contain one }
  RPartitionLast(Netloc, '@', Userinfo, Hostinfo, HasInfo);
  if HasInfo then
  begin
    { the first colon, as the password may contain others }
    PartitionFirst(Userinfo, ':', Username, Password, HasPassword);
    if not HasPassword then
      Password := '';
  end
  else
  begin
    Username := '';
    Password := '';
    HasPassword := False;
  end;
end;

procedure NetlocHostinfo(const Netloc: string;
  out Hostname, PortStr: string; out HasPort: Boolean);
var
  Hostinfo, Rest, Bracketed, Before: string;
  Dummy: string;
  Found: Boolean;
begin
  RPartitionLast(Netloc, '@', Dummy, Hostinfo, Found);
  if not Found then
    Hostinfo := Netloc;
  { an IPv6 address has colons of its own }
  PartitionFirst(Hostinfo, '[', Before, Bracketed, Found);
  if Found then
  begin
    PartitionFirst(Bracketed, ']', Hostname, Rest, Found);
    { the port comes after the bracket }
    PartitionFirst(Rest, ':', Dummy, PortStr, HasPort);
    if not HasPort then
      PortStr := '';
  end
  else
    PartitionFirst(Hostinfo, ':', Hostname, PortStr, HasPort);
  { a colon without a number is no port }
  if PortStr = '' then
    HasPort := False;
end;

function NetlocUsername(const Netloc: string): string;
var
  U, P: string;
  HI, HP: Boolean;
begin
  NetlocUserinfo(Netloc, U, P, HI, HP);
  Result := U;
end;

function NetlocHasUsername(const Netloc: string): Boolean;
begin
  Result := Pos('@', Netloc) > 0;
end;

function NetlocPassword(const Netloc: string): string;
var
  U, P: string;
  HI, HP: Boolean;
begin
  NetlocUserinfo(Netloc, U, P, HI, HP);
  Result := P;
end;

function NetlocHasPassword(const Netloc: string): Boolean;
var
  U, P: string;
  HI, HP: Boolean;
begin
  NetlocUserinfo(Netloc, U, P, HI, HP);
  Result := HP;
end;

function NetlocHostname(const Netloc: string): string;
var
  Hostname, PortStr, BeforePct, Zone: string;
  HasPort, Found: Boolean;
  PctPos: Integer;
begin
  NetlocHostinfo(Netloc, Hostname, PortStr, HasPort);
  if Hostname = '' then
    Exit('');
  PctPos := Pos('%', Hostname);
  if PctPos > 0 then
  begin
    { the zone of an IPv6 address keeps its case }
    BeforePct := Copy(Hostname, 1, PctPos - 1);
    Zone := Copy(Hostname, PctPos, Length(Hostname));
    Result := HtmlParser.PyStrLower(BeforePct) + Zone;
  end
  else
    Result := HtmlParser.PyStrLower(Hostname);
end;

function NetlocPort(const Netloc: string): Integer;
var
  Hostname, PortStr: string;
  HasPort: Boolean;
  I, V: Integer;
  Big: Boolean;
begin
  NetlocHostinfo(Netloc, Hostname, PortStr, HasPort);
  if not HasPort then
    Exit(-1);
  { also no sign, as int() would allow }
  for I := 1 to Length(PortStr) do
    if not IsDigitCh(PortStr[I]) then
      raise EUrlParseError.Create(Format(
        'Port could not be cast to integer value as %s',
        [StringX.PythonReprStr(PortStr)]));
  V := 0;
  Big := False;
  for I := 1 to Length(PortStr) do
  begin
    { stop here, so that the number cannot overflow }
    if V <= 65535 then
      V := V * 10 + (Ord(PortStr[I]) - Ord('0'))
    else
      Big := True;
  end;
  if Big or (V > 65535) then
    raise EUrlParseError.Create('Port out of range 0-65535');
  Result := V;
end;

{ ---- quote / unquote ---- }

function IsAlwaysSafeByte(B: Byte): Boolean;
begin
  { these characters are never quoted }
  Result := ((B >= Ord('A')) and (B <= Ord('Z'))) or
    ((B >= Ord('a')) and (B <= Ord('z'))) or
    ((B >= Ord('0')) and (B <= Ord('9'))) or
    (B = Ord('_')) or (B = Ord('.')) or (B = Ord('-')) or (B = Ord('~'));
end;

function ByteInString(B: Byte; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Byte(Ord(S[I])) = B then
      Exit(True);
  Result := False;
end;

function HexUpper2(B: Byte): string;
const
  HD: string = '0123456789ABCDEF';
begin
  Result := HD[(B shr 4) + 1] + HD[(B and 15) + 1];
end;

function QuoteFromBytes(const B: TByteArray;
  const Safe: string = '/'): string;
var
  SafeBytes: string;
  I: Integer;
  ByteVal: Byte;
begin
  SafeBytes := '';
  for I := 1 to Length(Safe) do
    { bytes of longer characters are always quoted }
    if Byte(Ord(Safe[I])) < 128 then
      SafeBytes := SafeBytes + Safe[I];
  Result := '';
  for I := 0 to High(B) do
  begin
    ByteVal := B[I];
    if IsAlwaysSafeByte(ByteVal) or ByteInString(ByteVal, SafeBytes) then
      Result := Result + Chr(ByteVal)
    else
      Result := Result + '%' + HexUpper2(ByteVal);
  end;
end;

function StrToByteArray(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

{ Python also takes no name for the usual encoding }
function IsUtf8Name(const Encoding: string): Boolean;
begin
  Result := (Encoding = '') or (LowerAscii(Encoding) = 'utf-8') or
    (LowerAscii(Encoding) = 'utf8');
end;

function EncodeText(const S, Encoding, Errors: string): TByteArray;
begin
  { these bytes are there already }
  if IsUtf8Name(Encoding) then
    Exit(StrToByteArray(S));
  try
    Result := Codecs.CodecEncodeText(S, Encoding, Errors);
  except
    on E: ECodecsError do
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create(E.Message);
  end;
end;

function DecodeText(const B: TByteArray;
  const Encoding, Errors: string): string;
begin
  try
    if Encoding = '' then
      Result := Codecs.CodecDecodeBytes(B, 'utf-8', Errors)
    else
      Result := Codecs.CodecDecodeBytes(B, Encoding, Errors);
  except
    on E: ECodecsError do
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create(E.Message);
  end;
end;

function Quote(const S: string; const Safe: string = '/';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'): string;
begin
  { an empty text needs no codec }
  if S = '' then
    Exit('');
  Result := QuoteFromBytes(EncodeText(S, Encoding, Errors), Safe);
end;

function ReplaceCharAll(const S: string; Old, New: Char): string;
var
  I: Integer;
begin
  { the length stays the same }
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] = Old then
      Result[I] := New;
end;

function QuotePlus(const S: string; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'): string;
begin
  if Pos(' ', S) = 0 then
    Exit(Quote(S, Safe, Encoding, Errors));
  { the space must survive Quote to become a plus sign }
  Result := ReplaceCharAll(Quote(S, Safe + ' ', Encoding, Errors), ' ', '+');
end;

function UnquoteToBytes(const S: string): TByteArray;
var
  I: Integer;
  B: Byte;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    { a sign without two digits stays as it is }
    if (S[I] = '%') and (I + 2 <= Length(S)) and
      IsHexCh(S[I + 1]) and IsHexCh(S[I + 2]) then
    begin
      B := Byte((HexValCh(S[I + 1]) shl 4) or HexValCh(S[I + 2]));
      AppendByte(Result, B);
      I := I + 3;
    end
    else
    begin
      AppendByte(Result, Byte(Ord(S[I])));
      Inc(I);
    end;
  end;
end;

procedure AppendByte(var Arr: TByteArray; B: Byte);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := B;
end;

function Unquote(const S: string; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'): string;
var
  I, RunStart: Integer;
begin
  { without a quoted byte there is nothing to decode }
  if Pos('%', S) = 0 then
    Exit(S);
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    { characters that are not quoted are taken as they are }
    if Byte(Ord(S[I])) >= 128 then
    begin
      RunStart := I;
      while (I <= Length(S)) and (Byte(Ord(S[I])) >= 128) do
        Inc(I);
      Result := Result + Copy(S, RunStart, I - RunStart);
    end
    { unquote a run of ASCII, as its bytes may form characters together }
    else
    begin
      RunStart := I;
      while (I <= Length(S)) and (Byte(Ord(S[I])) < 128) do
        Inc(I);
      Result := Result + DecodeText(
        UnquoteToBytes(Copy(S, RunStart, I - RunStart)), Encoding, Errors);
    end;
  end;
end;

function UnquotePlus(const S: string; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'): string;
begin
  { before unquoting, as %2B must stay a plus sign }
  Result := Unquote(ReplaceCharAll(S, '+', ' '), Encoding, Errors);
end;

{ ---- parse_qs / parse_qsl / urlencode ---- }

function CountSubstrOccurrences(const S, Sub: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) - Length(Sub) + 1 do
  begin
    { they do not overlap }
    if Copy(S, I, Length(Sub)) = Sub then
    begin
      Inc(Result);
      I := I + Length(Sub);
    end
    else
      Inc(I);
  end;
end;

function SplitBySeparator(const S, Sep: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) - Length(Sep) + 1 do
  begin
    if Copy(S, I, Length(Sep)) = Sep then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      I := I + Length(Sep);
      Start := I;
    end
    else
      Inc(I);
  end;
  { what follows the last separator }
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
end;

{ parse_qsl for text and for bytes, which are not decoded }
function ParseFields(const Qs: string; KeepBlankValues,
  StrictParsing: Boolean; MaxNumFields: Integer; const Separator: string;
  IsBytes: Boolean; const Encoding, Errors: string): TNameValueArray;

  function Decoded(const S: string): string;
  var
    B: TByteArray;
  begin
    if not IsBytes then
      Exit(UnquotePlus(S, Encoding, Errors));
    B := UnquoteToBytes(ReplaceCharAll(S, '+', ' '));
    Result := '';
    SetLength(Result, Length(B));
    if B <> nil then
      Move(B[0], Result[1], Length(B));
  end;

var
  Fields: TStringArray;
  I, Count: Integer;
  Field, Name, Value: string;
  HasEq: Boolean;
begin
  Result := nil;
  if Separator = '' then
    { DOWNPORT: raise -> error code }
    raise EUrlParseError.Create('Separator must be of type string or bytes.');
  if Qs = '' then
    Exit;
  if MaxNumFields >= 0 then
  begin
    { before splitting, to save time with hostile input }
    if MaxNumFields < 1 + CountSubstrOccurrences(Qs, Separator) then
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create('Max number of fields exceeded');
  end;
  Fields := SplitBySeparator(Qs, Separator);
  Count := 0;
  SetLength(Result, Length(Fields));
  for I := 0 to High(Fields) do
  begin
    Field := Fields[I];
    { an empty field is an error only if asked for }
    if (Field = '') and not StrictParsing then
      Continue;
    { the value may contain more equals signs }
    PartitionFirst(Field, '=', Name, Value, HasEq);
    if (not HasEq) and StrictParsing then
    begin
      if IsBytes then
        Field := StringX.PythonReprBytes(Field)
      else
        Field := StringX.PythonReprStr(Field);
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create('bad query field: ' + Field);
    end;
    { by default, empty values are left out }
    if (Value <> '') or KeepBlankValues then
    begin
      Result[Count].Name := Decoded(Name);
      Result[Count].Value := Decoded(Value);
      Inc(Count);
    end;
  end;
  SetLength(Result, Count);
end;

function ParseQsl(const Qs: string; KeepBlankValues: Boolean = False;
  StrictParsing: Boolean = False; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'; MaxNumFields: Integer = -1;
  const Separator: string = '&'): TNameValueArray;
begin
  Result := ParseFields(Qs, KeepBlankValues, StrictParsing, MaxNumFields,
    Separator, False, Encoding, Errors);
end;

function ParseQslBytes(const Qs: RawByteString;
  KeepBlankValues: Boolean = False; StrictParsing: Boolean = False;
  MaxNumFields: Integer = -1; const Separator: string = '&'): TNameValueArray;
var
  S: string;
begin
  { the bytes themselves, whatever code page they claim to have }
  S := '';
  SetString(S, PAnsiChar(Qs), Length(Qs));
  Result := ParseFields(S, KeepBlankValues, StrictParsing, MaxNumFields,
    Separator, True, '', '');
end;

{ the values of each name, in the order in which the names came first }
function GroupPairs(const Pairs: TNameValueArray): TQueryGroups;
var
  I, J: Integer;
  Existing: Integer;
begin
  Result := nil;
  for I := 0 to High(Pairs) do
  begin
    Existing := -1;
    { has this name been seen already }
    for J := 0 to High(Result) do
      if Result[J].Name = Pairs[I].Name then
        Existing := J;
    if Existing < 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Existing := High(Result);
      Result[Existing].Name := Pairs[I].Name;
      Result[Existing].Values := nil;
    end;
    { its values stay in their order }
    SetLength(Result[Existing].Values, Length(Result[Existing].Values) + 1);
    Result[Existing].Values[High(Result[Existing].Values)] := Pairs[I].Value;
  end;
end;

function ParseQs(const Qs: string; KeepBlankValues: Boolean = False;
  StrictParsing: Boolean = False; const Encoding: string = 'utf-8';
  const Errors: string = 'replace'; MaxNumFields: Integer = -1;
  const Separator: string = '&'): TQueryGroups;
begin
  Result := GroupPairs(ParseQsl(Qs, KeepBlankValues, StrictParsing,
    Encoding, Errors, MaxNumFields, Separator));
end;

function ParseQsBytes(const Qs: RawByteString;
  KeepBlankValues: Boolean = False; StrictParsing: Boolean = False;
  MaxNumFields: Integer = -1; const Separator: string = '&'): TQueryGroups;
begin
  Result := GroupPairs(ParseQslBytes(Qs, KeepBlankValues, StrictParsing,
    MaxNumFields, Separator));
end;

{ a text through the quote_via of urlencode }
function QuoteWith(QuoteVia: TQuoteVia;
  const S, Safe, Encoding, Errors: string): string;
begin
  if QuoteVia = nil then
    Result := QuotePlus(S, Safe, Encoding, Errors)
  else
    Result := QuoteVia(S, Safe, Encoding, Errors);
end;

function UrlEncode(const Pairs: TNameValueArray; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict';
  QuoteVia: TQuoteVia = nil): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Pairs) do
  begin
    if I > 0 then
      Result := Result + '&';
    Result := Result +
      QuoteWith(QuoteVia, Pairs[I].Name, Safe, Encoding, Errors) + '=' +
      QuoteWith(QuoteVia, Pairs[I].Value, Safe, Encoding, Errors);
  end;
end;

function UrlEncodeDoseq(const Names: TStringArray;
  const ValueLists: array of TStringArray; const Safe: string = '';
  const Encoding: string = 'utf-8'; const Errors: string = 'strict';
  QuoteVia: TQuoteVia = nil): string;
var
  I, J: Integer;
  K: string;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    K := QuoteWith(QuoteVia, Names[I], Safe, Encoding, Errors);
    { one pair for each value, all with the same name }
    for J := 0 to High(ValueLists[I]) do
    begin
      if Result <> '' then
        Result := Result + '&';
      Result := Result + K + '=' +
        QuoteWith(QuoteVia, ValueLists[I][J], Safe, Encoding, Errors);
    end;
  end;
end;

function UrlEncodeQuery(const Query: TJsonValue; Doseq: Boolean = False;
  const Safe: string = ''; const Encoding: string = 'utf-8';
  const Errors: string = 'strict'; QuoteVia: TQuoteVia = nil): string;

  function Quoted(const S: string): string;
  begin
    Result := QuoteWith(QuoteVia, S, Safe, Encoding, Errors);
  end;

  { adds one pair; both parts are quoted already }
  procedure Add(const Name, Value: string);
  begin
    if Result <> '' then
      Result := Result + '&';
    Result := Result + Name + '=' + Value;
  end;

  procedure AddValue(const Name: string; const Value: TJsonValue);
  var
    I: Integer;
  begin
    if Doseq and (Value.Kind = jkArray) then
      for I := 0 to High(Value.Items) do
        Add(Name, Quoted(StringX.PythonStrOf(Value.Items[I])))
    { going through a dict gives its names }
    else if Doseq and (Value.Kind = jkObject) then
      for I := 0 to High(Value.Keys) do
        Add(Name, Quoted(Value.Keys[I]))
    else
      Add(Name, Quoted(StringX.PythonStrOf(Value)));
  end;

  { an item that is not a pair }
  procedure CheckPair(const Item: TJsonValue);
  begin
    { DOWNPORT: raise -> error code }
    if Length(Item.Items) < 2 then
      raise EUrlParseError.CreateFmt('not enough values to unpack ' +
        '(expected 2, got %d)', [Length(Item.Items)]);
    if Length(Item.Items) > 2 then
      raise EUrlParseError.Create('too many values to unpack (expected 2)');
  end;

var
  I: Integer;
begin
  Result := '';
  if Query.Kind = jkObject then
  begin
    for I := 0 to High(Query.Keys) do
      AddValue(Quoted(Query.Keys[I]), Query.Values[I]);
    Exit;
  end;
  { an empty text has nothing wrong in it }
  if (Query.Kind = jkString) and (Query.StringValue = '') then
    Exit;
  { Python looks at the first item only }
  if (Query.Kind <> jkArray) or ((Length(Query.Items) > 0) and
    (Query.Items[0].Kind <> jkArray)) then
    { DOWNPORT: raise -> error code }
    raise EUrlParseError.Create(
      'not a valid non-string sequence or mapping object');
  for I := 0 to High(Query.Items) do
  begin
    CheckPair(Query.Items[I]);
    AddValue(Quoted(StringX.PythonStrOf(Query.Items[I].Items[0])),
      Query.Items[I].Items[1]);
  end;
end;

{ ---- legacy split helpers ---- }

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

{ str.strip }
function Strip(const S: string): string;
var
  First, Last, I, N: Integer;
begin
  First := 1;
  while First <= Length(S) do
  begin
    N := SpaceLen(S, First);
    if N = 0 then
      Break;
    Inc(First, N);
  end;
  Last := Length(S);
  while Last >= First do
  begin
    { go back to the first byte of the last character }
    I := Last;
    while (I > First) and (Ord(S[I]) and $C0 = $80) do
      Dec(I);
    if SpaceLen(S, I) <> Last - I + 1 then
      Break;
    Last := I - 1;
  end;
  Result := Copy(S, First, Last - First + 1);
end;

function Unwrap(const Url: string): string;
begin
  Result := Strip(Url);
  { the old way to write a URL in a text }
  if (Length(Result) >= 1) and (Result[1] = '<') and
    (Result[Length(Result)] = '>') then
    Result := Strip(Copy(Result, 2, Length(Result) - 2));
  if StartsWithStr(Result, 'URL:') then
    Result := Strip(Copy(Result, 5, Length(Result) - 4));
end;

function ToBytes(const Url: string): string;
var
  I: Integer;
begin
  for I := 1 to Length(Url) do
    if Ord(Url[I]) >= 128 then
      { DOWNPORT: raise -> error code }
      raise EUrlParseError.Create('URL ' + StringX.PythonReprStr(Url) +
        ' contains non-ASCII characters');
  Result := Url;
end;

function CheckAsciiUrl(const Url: RawByteString): string;
begin
  { the bytes themselves, whatever code page they claim to have }
  Result := '';
  SetString(Result, PAnsiChar(Url), Length(Url));
  { the message of the codec has the place of the wrong byte }
  Result := DecodeText(StrToByteArray(Result), 'ascii', 'strict');
end;

procedure SplitType(const Url: string; out Scheme, Data: string;
  out Found: Boolean);
var
  I: Integer;
begin
  Found := False;
  Scheme := '';
  Data := Url;
  for I := 1 to Length(Url) do
  begin
    if Url[I] = ':' then
    begin
      { a colon at the start is no scheme }
      if I > 1 then
      begin
        Scheme := HtmlParser.PyStrLower(Copy(Url, 1, I - 1));
        Data := Copy(Url, I + 1, Length(Url) - I);
        Found := True;
      end;
      Exit;
    end;
    { a slash before the colon: there is no scheme }
    if Url[I] = '/' then
      Exit;
  end;
end;

procedure SplitHost(const Url: string; out HostPort, Path: string;
  out Found: Boolean);
var
  I: Integer;
begin
  Found := False;
  HostPort := '';
  Path := Url;
  if not StartsWithStr(Url, '//') then
    Exit;
  Found := True;
  I := 3;
  { the host ends at one of these }
  while (I <= Length(Url)) and not (Url[I] in ['/', '#', '?']) do
    Inc(I);
  HostPort := Copy(Url, 3, I - 3);
  Path := Copy(Url, I, Length(Url) - I + 1);
  { a query or fragment without a path }
  if (Path <> '') and (Path[1] <> '/') then
    Path := '/' + Path;
end;

procedure SplitUser(const Host: string; out User, Rest: string;
  out Found: Boolean);
begin
  RPartitionLast(Host, '@', User, Rest, Found);
  if not Found then
  begin
    User := '';
    Rest := Host;
  end;
end;

procedure SplitPasswd(const User: string; out Name, Passwd: string;
  out Found: Boolean);
begin
  PartitionFirst(User, ':', Name, Passwd, Found);
  if not Found then
    Passwd := '';
end;

procedure SplitPort(const Host: string; out HostPart, Port: string;
  out Found: Boolean);
var
  Before, After: string;
  I: Integer;
  AllDigits: Boolean;
begin
  Found := False;
  HostPart := Host;
  Port := '';
  RPartitionLast(Host, ':', Before, After, Found);
  if not Found then
    Exit;
  AllDigits := True;
  for I := 1 to Length(After) do
    if not IsDigitCh(After[I]) then
      AllDigits := False;
  { a colon with other text belongs to the host }
  if AllDigits and (After <> '') then
  begin
    HostPart := Before;
    Port := After;
  end
  else
  begin
    { a colon with nothing behind it goes away }
    if After = '' then
      HostPart := Before
    else
      HostPart := Host;
    { no port after all }
    Found := False;
  end;
end;

procedure SplitNPort(const Host: string; Defport: Integer;
  out HostPart: string; out Port: Integer; out PortIsNone: Boolean);
var
  Before, After: string;
  Found: Boolean;
  I, V: Integer;
  AllDigits: Boolean;
begin
  PortIsNone := False;
  RPartitionLast(Host, ':', Before, After, Found);
  if not Found then
  begin
    HostPart := Host;
    Port := Defport;
    Exit;
  end;
  { there is something behind the colon }
  if After <> '' then
  begin
    HostPart := Before;
    AllDigits := True;
    for I := 1 to Length(After) do
      if not IsDigitCh(After[I]) then
        AllDigits := False;
    if AllDigits and (Length(After) > 0) and
      (Byte(Ord(After[1])) < 128) then
    begin
      V := 0;
      for I := 1 to Length(After) do
        { a longer number stays at the largest one }
        if V > (MaxInt - 9) div 10 then
          V := MaxInt
        else
          V := V * 10 + (Ord(After[I]) - Ord('0'));
      Port := V;
    end
    else
    begin
      Port := 0;
      { it is no number }
      PortIsNone := True;
    end;
    Exit;
  end;
  { a colon with nothing behind it }
  HostPart := Before;
  Port := Defport;
end;

procedure SplitQuery(const Url: string; out Path, Query: string;
  out Found: Boolean);
begin
  RPartitionLast(Url, '?', Path, Query, Found);
  if not Found then
  begin
    Path := Url;
    Query := '';
  end;
end;

procedure SplitTag(const Url: string; out Path, Tag: string;
  out Found: Boolean);
begin
  RPartitionLast(Url, '#', Path, Tag, Found);
  if not Found then
  begin
    Path := Url;
    Tag := '';
  end;
end;

procedure SplitAttr(const Url: string; out First: string;
  out Rest: TStringArray);
var
  Words: TStringArray;
  I: Integer;
begin
  Words := SplitCharStr(Url, ';');
  { there is always a first part }
  First := Words[0];
  Rest := nil;
  for I := 1 to High(Words) do
  begin
    SetLength(Rest, Length(Rest) + 1);
    Rest[High(Rest)] := Words[I];
  end;
end;

procedure SplitValue(const Attr: string; out Name, Value: string;
  out Found: Boolean);
begin
  PartitionFirst(Attr, '=', Name, Value, Found);
  if not Found then
    Value := '';
end;

end.
