unit Http;

{ Http - Pascal port of CPython 3.12 http package subsets:
  http/__init__.py (HTTPStatus, HTTPMethod), http/cookies.py
  (CookieError, Morsel, BaseCookie, SimpleCookie), and the
  response-parsing core of http/client.py (HTTPException
  hierarchy, HTTPMessage header storage, HTTPResponse).

  HTTPResponse reads from an FPC TStream (the role of
  CPython's sock.makefile('rb') file object); the socket
  transport itself (HTTPConnection/HTTPSConnection) is not
  ported - see gaps below. Header values are byte strings
  (latin-1 decoded like CPython's iso-8859-1 handling);
  cookie text values are UTF-8 byte strings.

  Documented gaps:
  - No HTTPConnection/HTTPSConnection, http.server,
    http.cookiejar, or ssl transport (backend); the
    stream seam is the TStream constructor argument.
  - HTTPResponse.fileno() is only available for
    TFileStream-backed responses; geturl() raises
    EHTTPException when no url was given (CPython raises
    AttributeError because the attribute is unset).
  - Pre-begin() sentinel state (CPython _UNKNOWN) is
    exposed as Version=-1, Status=0, LengthKnown=False.
  - Cookie attribute values set from ints (expires,
    max-age) format like CPython; other attribute values
    are strings. Flag attributes parsed as True read back
    as '1' via GetAttr.
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, StringX, Re;

type
  EHTTPException = class(Exception);
  EHTTPNotConnected = class(EHTTPException);
  EHTTPInvalidURL = class(EHTTPException);
  EHTTPUnknownProtocol = class(EHTTPException)
  public
    Version: string;
    constructor Create(const AVersion: string);
  end;
  EHTTPUnknownTransferEncoding = class(EHTTPException);
  EHTTPUnimplementedFileMode = class(EHTTPException);
  EHTTPIncompleteRead = class(EHTTPException)
  public
    Partial: TByteArray;
    Expected: Integer; { -1 when None }
    constructor Create(const APartial: TByteArray;
      AExpected: Integer = -1);
    function ReprStr: string;
  end;
  EHTTPImproperConnectionState = class(EHTTPException);
  EHTTPCannotSendRequest = class(EHTTPImproperConnectionState);
  EHTTPCannotSendHeader = class(EHTTPImproperConnectionState);
  EHTTPResponseNotReady = class(EHTTPImproperConnectionState);
  EHTTPBadStatusLine = class(EHTTPException)
  public
    Line: string;
    constructor Create(const ALine: string);
  end;
  EHTTPLineTooLong = class(EHTTPException)
  public
    LineType: string;
    constructor Create(const ALineType: string);
  end;
  EHTTPRemoteDisconnected = class(EHTTPBadStatusLine)
  public
    constructor Create(const Msg: string);
  end;
  ECookieError = class(Exception);

const
  HTTP_PORT = 80;
  HTTPS_PORT = 443;
  HttpMaxLine = 65536;
  HttpMaxHeaders = 100;
  HttpMaxInterimResponses = 100;
  HttpMinReadBufSize = 1 shl 20;

type
  THttpStatusEntry = record
    Code: Integer;
    Name: string;
    Phrase: string;
    Description: string;
  end;

function HttpStatusCount: Integer;
function HttpStatusEntry(I: Integer): THttpStatusEntry;
function HttpStatusByCode(Code: Integer;
  out Entry: THttpStatusEntry): Boolean;
function HttpStatusPhrase(Code: Integer): string;
function HttpStatusDescription(Code: Integer): string;
function HttpStatusName(Code: Integer): string;
function HttpStatusByName(const Name: string;
  out Entry: THttpStatusEntry): Boolean;
function HttpStatusIsInformational(Code: Integer): Boolean;
function HttpStatusIsSuccess(Code: Integer): Boolean;
function HttpStatusIsRedirection(Code: Integer): Boolean;
function HttpStatusIsClientError(Code: Integer): Boolean;
function HttpStatusIsServerError(Code: Integer): Boolean;

type
  THttpMethodEntry = record
    Name: string;
    Description: string;
  end;

function HttpMethodCount: Integer;
function HttpMethodDescription(const Name: string): string;
function HttpMethodKnown(const Name: string): Boolean;

{ ---- cookies ---- }

function CookieQuote(const S: string): string;
function CookieUnquote(const S: string): string;
function CookieHasControl(const S: string): Boolean;
function CookieGetDate(Future: Int64 = 0): string;

type
  TMorsel = class
  private
    FKey, FValue, FCodedValue: string;
    FAttrKeys: TStringArray;
    FAttrVals: TStringArray;
    FAttrInts: array of Int64;
    FAttrIsInt: array of Boolean;
    function AttrIndex(const K: string): Integer;
  public
    constructor Create;
    property Key: string read FKey;
    property Value: string read FValue;
    property CodedValue: string read FCodedValue;
    procedure SetMorsel(const AKey, AVal, ACoded: string);
    function IsReservedKey(const K: string): Boolean;
    procedure SetAttr(const K, V: string);
    procedure SetAttrInt(const K: string; V: Int64);
    procedure SetAttrBoolTrue(const K: string);
    function GetAttr(const K: string): string;
    function AttrIsInt(const K: string): Boolean;
    function AttrIntValue(const K: string;
      out V: Int64): Boolean;
    function OutputString: string;
    function OutputStringAttrs(const Attrs: TStringArray): string;
    function Output: string;
    function JsOutput: string;
    function ReprStr: string;
  end;

  TMorselArray = array of TMorsel;

  TBaseCookie = class
  private
    FMorsels: TMorselArray;
    FKeys: TStringArray;
    function FindMorsel(const Key: string): TMorsel;
    procedure SetInternal(const Key: string;
      const RealVal, CodedVal: string);
    procedure ParseString(const S: string);
  public
    constructor Create;
    constructor CreateFrom(const Input: string);
    destructor Destroy; override;
    function Count: Integer;
    function Keys: TStringArray;
    function Has(const Key: string): Boolean;
    function GetMorsel(const Key: string): TMorsel;
    procedure SetItem(const Key, Value: string);
    procedure SetMorselItem(const Key: string; M: TMorsel);
    procedure Load(const Raw: string);
    procedure LoadPairs(const AKeys, AValues: TStringArray);
    procedure ValueDecode(const Val: string;
      out RealVal, CodedVal: string); virtual;
    procedure ValueEncode(const Val: string;
      out RealVal, CodedVal: string); virtual;
    function Output: string;
    function OutputEx(const Attrs: TStringArray;
      HasAttrs: Boolean;
      const Header: string; const Sep: string): string;
    function JsOutput: string;
    function ReprStr: string;
  end;

  TSimpleCookie = class(TBaseCookie)
  public
    procedure ValueDecode(const Val: string;
      out RealVal, CodedVal: string); override;
    procedure ValueEncode(const Val: string;
      out RealVal, CodedVal: string); override;
  end;

function MorselEqual(A, B: TMorsel): Boolean;
function MorselCopy(M: TMorsel): TMorsel;

{ ---- http.client response parsing ---- }

type
  THttpHeader = record
    Name: string;
    Value: string;
  end;
  THttpHeaderArray = array of THttpHeader;

  THttpResponse = class
  private
    FReader: TObject;
    FMethod, FUrl: string;
    FUrlSet: Boolean;
    FDebugLevel: Integer;
    FVersion: Integer;
    FStatus: Integer;
    FReason: string;
    FHeaders: THttpHeaderArray;
    FHeadersSet: Boolean;
    FChunked: Boolean;
    FChunkLeft: Int64; { -1 = None, 0 = end of chunk, >0 left }
    FLength: Int64;
    FLengthKnown: Boolean;
    FWillClose: Boolean;
    FClosed: Boolean;
    function Fp: TObject;
    procedure CloseConn;
    procedure ReadStatus(out Ver: string; out ACode: Integer;
      out Reason: string);
    procedure ReadHeaderLines(out Lines: TStringArray);
    procedure ParseHeaderLines(const Lines: TStringArray);
    function CheckClose: Boolean;
    function SafeRead(AMt: Int64): TByteArray;
    function SafeReadInto(var Buf: TByteArray): Integer;
    function ReadNextChunkSize: Int64;
    procedure ReadAndDiscardTrailer;
    function GetChunkLeft: Int64;
    function ReadChunkedData(AMt: Int64;
      HasAmt: Boolean): TByteArray;
    function ReadIntoChunked(var Buf: TByteArray): Integer;
    function Read1Chunked(N: Int64): TByteArray;
  public
    constructor Create(Stream: TStream;
      DebugLevel: Integer = 0;
      const Method: string = '';
      const Url: string = '';
      UrlGiven: Boolean = False);
    destructor Destroy; override;
    property Version: Integer read FVersion;
    property Status: Integer read FStatus;
    property Code: Integer read FStatus;
    property Reason: string read FReason;
    property Method: string read FMethod;
    property Chunked: Boolean read FChunked;
    property ChunkLeft: Int64 read FChunkLeft;
    property Length: Int64 read FLength;
    property LengthKnown: Boolean read FLengthKnown;
    property WillClose: Boolean read FWillClose;
    property DebugLevel: Integer read FDebugLevel;
    procedure BeginResponse;
    function ReadAmt(AMt: Int64 = -1): TByteArray;
    function ReadAll: TByteArray;
    function ReadInto(var Buf: TByteArray): Integer;
    function Read1(N: Int64 = -1): TByteArray;
    function ReadLine(Limit: Int64 = -1): TByteArray;
    function GetHeader(const Name: string): string;
    function GetHeaderDefault(const Name,
      Default: string): string;
    function HeaderValue(const Name: string;
      out Value: string): Boolean;
    function GetHeaders: THttpHeaderArray;
    function GetHeaderAll(const Name: string): TStringArray;
    function InfoHeaders: THttpHeaderArray;
    function GetUrl: string;
    function GetCode: Integer;
    function IsClosed: Boolean;
    procedure Close;
    procedure Flush;
    function Fileno: Integer;
  end;

implementation

const
  HttpMethodTable: array[0..8] of THttpMethodEntry = (
    (Name: 'CONNECT'; Description: 'Establish a connection to the server.'),
    (Name: 'DELETE'; Description: 'Remove the target.'),
    (Name: 'GET'; Description: 'Retrieve the target.'),
    (Name: 'HEAD'; Description: 'Same as GET, but only retrieve the status line and header section.'),
    (Name: 'OPTIONS'; Description: 'Describe the communication options for the target.'),
    (Name: 'PATCH'; Description: 'Apply partial modifications to a target.'),
    (Name: 'POST'; Description: 'Perform target-specific processing with the request payload.'),
    (Name: 'PUT'; Description: 'Replace the target with the request payload.'),
    (Name: 'TRACE'; Description: 'Perform a message loop-back test along the path to the target.')
  );

const
{$I httpstatus.inc}

constructor EHTTPUnknownProtocol.Create(const AVersion: string);
begin
  inherited Create(AVersion);
  Version := AVersion;
end;

constructor EHTTPIncompleteRead.Create(const APartial: TByteArray;
  AExpected: Integer);
begin
  inherited Create('');
  Partial := System.Copy(APartial);
  Expected := AExpected;
  Message := ReprStr;
end;

function EHTTPIncompleteRead.ReprStr: string;
var
  E: string;
begin
  if Expected >= 0 then
    E := Format(', %d more expected', [Expected])
  else
    E := '';
  Result := Format('IncompleteRead(%d bytes read%s)',
    [System.Length(Partial), E]);
end;

constructor EHTTPBadStatusLine.Create(const ALine: string);
begin
  if ALine = '' then
    Line := Chr(39) + Chr(39)
  else
    Line := ALine;
  inherited Create(Line);
end;

constructor EHTTPLineTooLong.Create(const ALineType: string);
begin
  inherited Create(Format(
    'got more than %d bytes when reading %s',
    [HttpMaxLine, ALineType]));
  LineType := ALineType;
end;

constructor EHTTPRemoteDisconnected.Create(const Msg: string);
begin
  inherited Create('');
  Line := Chr(39) + Chr(39);
  Message := Msg;
end;

function HttpStatusCount: Integer;
begin
  Result := System.Length(HttpStatusTable);
end;

function HttpStatusEntry(I: Integer): THttpStatusEntry;
begin
  Result := HttpStatusTable[I];
end;

function HttpStatusByCode(Code: Integer;
  out Entry: THttpStatusEntry): Boolean;
var
  I: Integer;
begin
  Result := False;
  Entry := Default(THttpStatusEntry);
  for I := 0 to High(HttpStatusTable) do
    if HttpStatusTable[I].Code = Code then
    begin
      Entry := HttpStatusTable[I];
      Exit(True);
    end;
end;

function HttpStatusPhrase(Code: Integer): string;
var
  E: THttpStatusEntry;
begin
  if HttpStatusByCode(Code, E) then
    Result := E.Phrase
  else
    Result := '';
end;

function HttpStatusDescription(Code: Integer): string;
var
  E: THttpStatusEntry;
begin
  if HttpStatusByCode(Code, E) then
    Result := E.Description
  else
    Result := '';
end;

function HttpStatusName(Code: Integer): string;
var
  E: THttpStatusEntry;
begin
  if HttpStatusByCode(Code, E) then
    Result := E.Name
  else
    Result := '';
end;

function HttpStatusByName(const Name: string;
  out Entry: THttpStatusEntry): Boolean;
var
  I: Integer;
begin
  Result := False;
  Entry := Default(THttpStatusEntry);
  for I := 0 to High(HttpStatusTable) do
    if HttpStatusTable[I].Name = Name then
    begin
      Entry := HttpStatusTable[I];
      Exit(True);
    end;
end;

function HttpStatusIsInformational(Code: Integer): Boolean;
begin
  Result := (Code >= 100) and (Code <= 199);
end;

function HttpStatusIsSuccess(Code: Integer): Boolean;
begin
  Result := (Code >= 200) and (Code <= 299);
end;

function HttpStatusIsRedirection(Code: Integer): Boolean;
begin
  Result := (Code >= 300) and (Code <= 399);
end;

function HttpStatusIsClientError(Code: Integer): Boolean;
begin
  Result := (Code >= 400) and (Code <= 499);
end;

function HttpStatusIsServerError(Code: Integer): Boolean;
begin
  Result := (Code >= 500) and (Code <= 599);
end;

function HttpMethodCount: Integer;
begin
  Result := System.Length(HttpMethodTable);
end;

function HttpMethodDescription(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(HttpMethodTable) do
    if HttpMethodTable[I].Name = Name then
      Exit(HttpMethodTable[I].Description);
end;

function HttpMethodKnown(const Name: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(HttpMethodTable) do
    if HttpMethodTable[I].Name = Name then
      Exit(True);
end;

{ ---- UTF-8 codepoint helpers (cookie quoting) ---- }

function Utf8DecodeCps(const S: string;
  out Cps: TIntArray): Boolean;
var
  I, Cp, Rem, J: Integer;
begin
  Result := True;
  Cps := nil;
  I := 1;
  while I <= System.Length(S) do
  begin
    Cp := Byte(S[I]);
    if Cp < 128 then
    begin
      SetLength(Cps, System.Length(Cps) + 1);
      Cps[High(Cps)] := Cp;
      Inc(I);
      Continue;
    end;
    if Cp >= 194 then
      Rem := 1
    else if Cp >= 224 then
      Rem := 2
    else if Cp >= 240 then
      Rem := 3
    else
      Rem := 0;
    if (Cp >= 224) and (Cp < 240) then
      Rem := 2;
    if (Cp >= 240) then
      Rem := 3;
    if Rem = 0 then
    begin
      Result := False;
      Exit;
    end;
    case Rem of
      1: Cp := Cp and 31;
      2: Cp := Cp and 15;
    else
      Cp := Cp and 7;
    end;
    for J := 1 to Rem do
    begin
      if (I + J > System.Length(S)) or
        ((Byte(S[I + J]) and 192) <> 128) then
      begin
        Result := False;
        Exit;
      end;
      Cp := (Cp shl 6) or (Byte(S[I + J]) and 63);
    end;
    SetLength(Cps, System.Length(Cps) + 1);
    Cps[High(Cps)] := Cp;
    Inc(I, Rem + 1);
  end;
end;

function Utf8EncodeCp(Cp: Integer): string;
begin
  if Cp < 128 then
    Result := Chr(Cp)
  else if Cp < 2048 then
    Result := Chr(192 + (Cp shr 6)) + Chr(128 + (Cp and 63))
  else if Cp < 65536 then
    Result := Chr(224 + (Cp shr 12)) +
      Chr(128 + ((Cp shr 6) and 63)) + Chr(128 + (Cp and 63))
  else
    Result := Chr(240 + (Cp shr 18)) +
      Chr(128 + ((Cp shr 12) and 63)) +
      Chr(128 + ((Cp shr 6) and 63)) + Chr(128 + (Cp and 63));
end;

function IsLegalCookieChar(Cp: Integer): Boolean;
begin
  Result :=
    ((Cp >= 65) and (Cp <= 90)) or
    ((Cp >= 97) and (Cp <= 122)) or
    ((Cp >= 48) and (Cp <= 57)) or
    (Pos(Chr(Cp), '!#$%&''*+-.^_`|~:') > 0);
end;

function IsUnescapedCookieChar(Cp: Integer): Boolean;
begin
  Result := IsLegalCookieChar(Cp) or
    (Pos(Chr(Cp), ' ()/<=>?@[]{}') > 0);
end;

function Oct3(V: Integer): string;
begin
  Result := Chr(48 + ((V shr 6) and 7)) +
    Chr(48 + ((V shr 3) and 7)) + Chr(48 + (V and 7));
end;

function CookieQuote(const S: string): string;
var
  Cps: TIntArray;
  I, Cp: Integer;
  Legal: Boolean;
begin
  if not Utf8DecodeCps(S, Cps) then
  begin
    { byte-wise fallback }
    Legal := System.Length(S) > 0;
    for I := 1 to System.Length(S) do
      if not IsLegalCookieChar(Byte(S[I])) then
        Legal := False;
    if Legal then
      Exit(S);
    Result := '"';
    for I := 1 to System.Length(S) do
    begin
      Cp := Byte(S[I]);
      if Cp = 34 then
        Result := Result + '\' + '"'
      else if Cp = 92 then
        Result := Result + '\\'
      else if IsUnescapedCookieChar(Cp) then
        Result := Result + S[I]
      else
        Result := Result + '\' + Oct3(Cp);
    end;
    Result := Result + '"';
    Exit;
  end;
  Legal := System.Length(Cps) > 0;
  for I := 0 to High(Cps) do
    if not IsLegalCookieChar(Cps[I]) then
      Legal := False;
  if Legal then
    Exit(S);
  Result := '"';
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if Cp = 34 then
      Result := Result + '\' + '"'
    else if Cp = 92 then
      Result := Result + '\\'
    else if IsUnescapedCookieChar(Cp) then
      Result := Result + Utf8EncodeCp(Cp)
    else
      Result := Result + '\' + Oct3(Cp);
  end;
  Result := Result + '"';
end;

function CookieUnquote(const S: string): string;
var
  Cps: TIntArray;
  I, V: Integer;
  Body: string;
begin
  Result := S;
  if System.Length(S) < 2 then
    Exit;
  if (S[1] <> '"') or (S[System.Length(S)] <> '"') then
    Exit;
  Body := Copy(S, 2, System.Length(S) - 2);
  if not Utf8DecodeCps(Body, Cps) then
    Exit(Body);
  Result := '';
  I := 0;
  while I <= High(Cps) do
  begin
    if Cps[I] = 92 then
    begin
      if I + 3 <= High(Cps) then
      begin
        { octal escape: \ooo with first digit 0-3 }
        if (Cps[I + 1] >= 48) and (Cps[I + 1] <= 51) and
          (Cps[I + 2] >= 48) and (Cps[I + 2] <= 55) and
          (Cps[I + 3] >= 48) and (Cps[I + 3] <= 55) then
        begin
          V := (Cps[I + 1] - 48) * 64 +
            (Cps[I + 2] - 48) * 8 + (Cps[I + 3] - 48);
          Result := Result + Utf8EncodeCp(V);
          Inc(I, 4);
          Continue;
        end;
      end;
      if I + 1 <= High(Cps) then
      begin
        if Cps[I + 1] = 10 then
        begin
          { regex '.' does not match newline: keep both }
          Result := Result + '\' + Utf8EncodeCp(10);
        end
        else
          Result := Result + Utf8EncodeCp(Cps[I + 1]);
        Inc(I, 2);
        Continue;
      end;
      Result := Result + '\';
      Inc(I);
      Continue;
    end;
    Result := Result + Utf8EncodeCp(Cps[I]);
    Inc(I);
  end;
end;

function CookieHasControl(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to System.Length(S) do
    if (Byte(S[I]) < 32) or (Byte(S[I]) = 127) then
      Exit(True);
end;

{ ---- _getdate ---- }

type
  TTimespecH = record
    Sec: Int64;
    Nsec: Int64;
  end;

function libc_clock_gettime_h(Clk: Integer;
  TS: Pointer): Integer; cdecl;
  external 'c' name 'clock_gettime';

function HttpNowUnix: Int64;
var
  TS: TTimespecH;
begin
{$ifdef darwin}
  if libc_clock_gettime_h(6, @TS) <> 0 then
{$else}
  if libc_clock_gettime_h(1, @TS) <> 0 then
{$endif}
    Result := 0
  else
    Result := TS.Sec;
end;

procedure CivilFromDays(Days: Int64;
  out Y, M, D: Integer);
var
  Z, Era, DOE, YOE, Y2, DOY, MP: Int64;
begin
  Z := Days + 719468;
  Era := Z div 146097;
  if (Z mod 146097) <> 0 then
  begin
    { floor division for negative Z }
    if Z < 0 then
      Dec(Era);
  end;
  DOE := Z - Era * 146097;
  YOE := (DOE - DOE div 1460 + DOE div 36524 -
    DOE div 146096) div 365;
  Y2 := YOE + Era * 400;
  DOY := DOE - (365 * YOE + YOE div 4 - YOE div 100);
  MP := (5 * DOY + 2) div 153;
  D := Integer(DOY - (153 * MP + 2) div 5 + 1);
  if MP < 10 then
    M := Integer(MP + 3)
  else
    M := Integer(MP - 9);
  if M <= 2 then
    Inc(Y2);
  Y := Integer(Y2);
end;

function CookieGetDate(Future: Int64): string;
const
  WDays: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  Months: array[1..12] of string =
    ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
var
  TSec, Days, Rem2, Wd: Int64;
  Y, Mo, D, HH, MM, SS: Integer;
begin
  TSec := HttpNowUnix + Future;
  Days := TSec div 86400;
  Rem2 := TSec mod 86400;
  if Rem2 < 0 then
  begin
    Dec(Days);
    Rem2 := Rem2 + 86400;
  end;
  CivilFromDays(Days, Y, Mo, D);
  Wd := (Days + 3) mod 7;
  if Wd < 0 then
    Wd := Wd + 7;
  HH := Integer(Rem2 div 3600);
  MM := Integer((Rem2 mod 3600) div 60);
  SS := Integer(Rem2 mod 60);
  Result := Format('%s, %02d %s %04d %02d:%02d:%02d GMT',
    [WDays[Wd], D, Months[Mo], Y, HH, MM, SS]);
end;

{ ---- Morsel ---- }

const
  MorselReservedKeys: array[0..8] of string = (
    'expires', 'path', 'comment', 'domain', 'max-age',
    'secure', 'httponly', 'version', 'samesite');
  MorselDisplayKeys: array[0..8] of string = (
    'expires', 'Path', 'Comment', 'Domain', 'Max-Age',
    'Secure', 'HttpOnly', 'Version', 'SameSite');

function LowerAsciiH(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function MorselReservedIndex(const K: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(MorselReservedKeys) do
    if MorselReservedKeys[I] = LowerAsciiH(K) then
      Exit(I);
end;

constructor TMorsel.Create;
var
  I: Integer;
begin
  inherited Create;
  FKey := '';
  FValue := '';
  FCodedValue := '';
  FAttrKeys := MorselReservedKeys;
  SetLength(FAttrVals, System.Length(FAttrKeys));
  SetLength(FAttrInts, System.Length(FAttrKeys));
  SetLength(FAttrIsInt, System.Length(FAttrKeys));
  for I := 0 to High(FAttrKeys) do
  begin
    FAttrVals[I] := '';
    FAttrInts[I] := 0;
    FAttrIsInt[I] := False;
  end;
end;

function TMorsel.AttrIndex(const K: string): Integer;
var
  I: Integer;
  LK: string;
begin
  Result := -1;
  LK := LowerAsciiH(K);
  for I := 0 to High(FAttrKeys) do
    if FAttrKeys[I] = LK then
      Exit(I);
end;

function TMorsel.IsReservedKey(const K: string): Boolean;
begin
  Result := MorselReservedIndex(K) >= 0;
end;

procedure TMorsel.SetMorsel(const AKey, AVal, ACoded: string);
begin
  if IsReservedKey(AKey) then
    raise ECookieError.Create(Format(
      'Attempt to set a reserved key %s',
      [PythonReprStr(AKey)]));
  if (System.Length(AKey) = 0) or
    (CookieQuote(AKey) <> AKey) then
    raise ECookieError.Create(Format(
      'Illegal key %s', [PythonReprStr(AKey)]));
  if CookieHasControl(AKey) or CookieHasControl(AVal) or
    CookieHasControl(ACoded) then
    raise ECookieError.Create(Format(
      'Control characters are not allowed in cookies %s %s %s',
      [PythonReprStr(AKey), PythonReprStr(AVal),
      PythonReprStr(ACoded)]));
  FKey := AKey;
  FValue := AVal;
  FCodedValue := ACoded;
end;

procedure TMorsel.SetAttr(const K, V: string);
var
  LK: string;
  Idx: Integer;
begin
  LK := LowerAsciiH(K);
  if not IsReservedKey(LK) then
    raise ECookieError.Create(Format(
      'Invalid attribute %s', [PythonReprStr(LK)]));
  if CookieHasControl(LK) or CookieHasControl(V) then
    raise ECookieError.Create(Format(
      'Control characters are not allowed in cookies %s %s',
      [PythonReprStr(LK), PythonReprStr(V)]));
  Idx := AttrIndex(LK);
  FAttrVals[Idx] := V;
  FAttrIsInt[Idx] := False;
end;

procedure TMorsel.SetAttrInt(const K: string; V: Int64);
var
  LK: string;
  Idx: Integer;
begin
  LK := LowerAsciiH(K);
  if not IsReservedKey(LK) then
    raise ECookieError.Create(Format(
      'Invalid attribute %s', [PythonReprStr(LK)]));
  Idx := AttrIndex(LK);
  FAttrInts[Idx] := V;
  FAttrIsInt[Idx] := True;
  FAttrVals[Idx] := '';
end;

procedure TMorsel.SetAttrBoolTrue(const K: string);
var
  Idx: Integer;
begin
  Idx := AttrIndex(K);
  if Idx >= 0 then
  begin
    FAttrVals[Idx] := '1';
    FAttrIsInt[Idx] := False;
  end;
end;

function TMorsel.GetAttr(const K: string): string;
var
  Idx: Integer;
begin
  Idx := AttrIndex(K);
  if Idx < 0 then
    Exit('');
  if FAttrIsInt[Idx] then
    Result := IntToStr(FAttrInts[Idx])
  else
    Result := FAttrVals[Idx];
end;

function TMorsel.AttrIsInt(const K: string): Boolean;
var
  Idx: Integer;
begin
  Idx := AttrIndex(K);
  Result := (Idx >= 0) and FAttrIsInt[Idx];
end;

function TMorsel.AttrIntValue(const K: string;
  out V: Int64): Boolean;
var
  Idx: Integer;
begin
  Idx := AttrIndex(K);
  Result := (Idx >= 0) and FAttrIsInt[Idx];
  if Result then
    V := FAttrInts[Idx]
  else
    V := 0;
end;

function AttrsContains(const Attrs: TStringArray;
  const K: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Attrs) do
    if Attrs[I] = K then
      Exit(True);
end;

function TMorsel.OutputStringAttrs(
  const Attrs: TStringArray): string;
var
  Order: TStringArray;
  I, J, Idx: Integer;
  K, V, Disp: string;
  TmpK: string;
  TmpI: Boolean;
begin
  Result := FKey + '=' + FCodedValue;
  Order := System.Copy(FAttrKeys);
  { sort attr keys (CPython sorted(dict.items())) }
  for I := 1 to High(Order) do
  begin
    TmpK := Order[I];
    J := I - 1;
    while (J >= 0) and (Order[J] > TmpK) do
    begin
      Order[J + 1] := Order[J];
      Dec(J);
    end;
    Order[J + 1] := TmpK;
  end;
  for I := 0 to High(Order) do
  begin
    K := Order[I];
    Idx := AttrIndex(K);
    Disp := MorselDisplayKeys[MorselReservedIndex(K)];
    if FAttrIsInt[Idx] then
    begin
      if not AttrsContains(Attrs, K) then
        Continue;
      if (K = 'secure') or (K = 'httponly') then
      begin
        if FAttrInts[Idx] <> 0 then
          Result := Result + '; ' + Disp;
        Continue;
      end;
      if K = 'expires' then
        V := CookieGetDate(FAttrInts[Idx])
      else
        V := IntToStr(FAttrInts[Idx]);
      Result := Result + '; ' + Disp + '=' + V;
      Continue;
    end;
    V := FAttrVals[Idx];
    if V = '' then
      Continue;
    if not AttrsContains(Attrs, K) then
      Continue;
    TmpI := (K = 'secure') or (K = 'httponly');
    if (K = 'comment') then
      V := CookieQuote(V)
    else if TmpI then
    begin
      Result := Result + '; ' + Disp;
      Continue;
    end;
    Result := Result + '; ' + Disp + '=' + V;
  end;
end;

function TMorsel.OutputString: string;
begin
  Result := OutputStringAttrs(MorselReservedKeys);
end;

function TMorsel.Output: string;
begin
  Result := 'Set-Cookie: ' + OutputString;
end;

function TMorsel.ReprStr: string;
begin
  Result := '<Morsel: ' + OutputString + '>';
end;

function TMorsel.JsOutput: string;
var
  OS: string;
  I: Integer;
  Escaped: string;
begin
  OS := OutputString;
  if CookieHasControl(OS) then
    raise ECookieError.Create(
      'Control characters are not allowed in cookies');
  Escaped := '';
  for I := 1 to System.Length(OS) do
    if OS[I] = '"' then
      Escaped := Escaped + '\' + '"'
    else
      Escaped := Escaped + OS[I];
  Result := #10 +
    '        <script type="text/javascript">' + #10 +
    '        <!-- begin hiding' + #10 +
    '        document.cookie = "' + Escaped + '";' + #10 +
    '        // end hiding -->' + #10 +
    '        </script>' + #10 +
    '        ';
end;

function MorselEqual(A, B: TMorsel): Boolean;
var
  I: Integer;
begin
  if A = B then
    Exit(True);
  if (A = nil) or (B = nil) then
    Exit(False);
  if (A.FKey <> B.FKey) or (A.FValue <> B.FValue) or
    (A.FCodedValue <> B.FCodedValue) then
    Exit(False);
  for I := 0 to High(A.FAttrKeys) do
  begin
    if A.FAttrIsInt[I] <> B.FAttrIsInt[I] then
      Exit(False);
    if A.FAttrIsInt[I] then
    begin
      if A.FAttrInts[I] <> B.FAttrInts[I] then
        Exit(False);
    end
    else if A.FAttrVals[I] <> B.FAttrVals[I] then
      Exit(False);
  end;
  Result := True;
end;

function MorselCopy(M: TMorsel): TMorsel;
var
  I: Integer;
begin
  Result := TMorsel.Create;
  Result.FKey := M.FKey;
  Result.FValue := M.FValue;
  Result.FCodedValue := M.FCodedValue;
  for I := 0 to High(M.FAttrKeys) do
  begin
    Result.FAttrVals[I] := M.FAttrVals[I];
    Result.FAttrInts[I] := M.FAttrInts[I];
    Result.FAttrIsInt[I] := M.FAttrIsInt[I];
  end;
end;

{ ---- BaseCookie / SimpleCookie ---- }

constructor TBaseCookie.Create;
begin
  inherited Create;
  FMorsels := nil;
  FKeys := nil;
end;

constructor TBaseCookie.CreateFrom(const Input: string);
begin
  Create;
  if Input <> '' then
    Load(Input);
end;

destructor TBaseCookie.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FMorsels) do
    FMorsels[I].Free;
  inherited Destroy;
end;

function TBaseCookie.Count: Integer;
begin
  Result := System.Length(FMorsels);
end;

function TBaseCookie.Keys: TStringArray;
begin
  Result := System.Copy(FKeys);
end;

function TBaseCookie.FindMorsel(const Key: string): TMorsel;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FKeys) do
    if FKeys[I] = Key then
      Exit(FMorsels[I]);
end;

function TBaseCookie.Has(const Key: string): Boolean;
begin
  Result := FindMorsel(Key) <> nil;
end;

function TBaseCookie.GetMorsel(const Key: string): TMorsel;
begin
  Result := FindMorsel(Key);
end;

procedure TBaseCookie.SetInternal(const Key: string;
  const RealVal, CodedVal: string);
var
  M: TMorsel;
  I: Integer;
begin
  M := FindMorsel(Key);
  if M = nil then
  begin
    M := TMorsel.Create;
    try
      M.SetMorsel(Key, RealVal, CodedVal);
    except
      M.Free;
      raise;
    end;
    SetLength(FMorsels, System.Length(FMorsels) + 1);
    SetLength(FKeys, System.Length(FKeys) + 1);
    I := High(FMorsels);
    FMorsels[I] := M;
    FKeys[I] := Key;
  end
  else
    M.SetMorsel(Key, RealVal, CodedVal);
end;

procedure TBaseCookie.SetItem(const Key, Value: string);
var
  RVal, CVal: string;
begin
  ValueEncode(Value, RVal, CVal);
  SetInternal(Key, RVal, CVal);
end;

procedure TBaseCookie.SetMorselItem(const Key: string;
  M: TMorsel);
var
  I: Integer;
begin
  for I := 0 to High(FKeys) do
    if FKeys[I] = Key then
    begin
      FMorsels[I].Free;
      FMorsels[I] := M;
      Exit;
    end;
  SetLength(FMorsels, System.Length(FMorsels) + 1);
  SetLength(FKeys, System.Length(FKeys) + 1);
  I := High(FMorsels);
  FMorsels[I] := M;
  FKeys[I] := Key;
end;

procedure TBaseCookie.ValueDecode(const Val: string;
  out RealVal, CodedVal: string);
begin
  RealVal := Val;
  CodedVal := Val;
end;

procedure TBaseCookie.ValueEncode(const Val: string;
  out RealVal, CodedVal: string);
begin
  RealVal := Val;
  CodedVal := Val;
end;

procedure TSimpleCookie.ValueDecode(const Val: string;
  out RealVal, CodedVal: string);
begin
  RealVal := CookieUnquote(Val);
  CodedVal := Val;
end;

procedure TSimpleCookie.ValueEncode(const Val: string;
  out RealVal, CodedVal: string);
begin
  RealVal := Val;
  CodedVal := CookieQuote(Val);
end;

procedure TBaseCookie.LoadPairs(const AKeys,
  AValues: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(AKeys) do
    SetItem(AKeys[I], AValues[I]);
end;

procedure TBaseCookie.Load(const Raw: string);
begin
  ParseString(Raw);
end;

function SortedCookieKeys(Jar: TBaseCookie): TStringArray;
var
  I, J: Integer;
  Tmp: string;
begin
  Result := Jar.Keys;
  for I := 1 to High(Result) do
  begin
    Tmp := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > Tmp) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Tmp;
  end;
end;

function TBaseCookie.OutputEx(const Attrs: TStringArray;
  HasAttrs: Boolean;
  const Header: string; const Sep: string): string;
var
  SK: TStringArray;
  I: Integer;
  M: TMorsel;
  One: string;
begin
  Result := '';
  SK := SortedCookieKeys(Self);
  for I := 0 to High(SK) do
  begin
    M := GetMorsel(SK[I]);
    if HasAttrs then
      One := Header + ' ' + M.OutputStringAttrs(Attrs)
    else
      One := Header + ' ' + M.OutputString;
    if CookieHasControl(One) then
      raise ECookieError.Create(
        'Control characters are not allowed in cookies');
    if I > 0 then
      Result := Result + Sep;
    Result := Result + One;
  end;
end;

function TBaseCookie.Output: string;
begin
  Result := OutputEx(nil, False, 'Set-Cookie:', #13#10);
end;

function TBaseCookie.JsOutput: string;
var
  SK: TStringArray;
  I: Integer;
begin
  Result := '';
  SK := SortedCookieKeys(Self);
  for I := 0 to High(SK) do
    Result := Result + GetMorsel(SK[I]).JsOutput;
end;

function TBaseCookie.ReprStr: string;
var
  SK: TStringArray;
  I: Integer;
  Joined, CName: string;
begin
  SK := SortedCookieKeys(Self);
  Joined := '';
  for I := 0 to High(SK) do
  begin
    if I > 0 then
      Joined := Joined + ' ';
    Joined := Joined + SK[I] + '=' +
      PythonReprStr(GetMorsel(SK[I]).Value);
  end;
  CName := ClassName;
  if (System.Length(CName) > 1) and (CName[1] = 'T') then
    Delete(CName, 1, 1);
  Result := '<' + CName + ': ' + Joined + '>';
end;

var
  GCookPattern: TRePattern = nil;

function GetCookiePattern: TRePattern;
const
  LegalKeyChars =
    '\w\d!#%&''~_`><@,:/\$\*\+\-\.\^\|\)\(\?\}\{\=';
  LegalValueChars =
    '\w\d!#%&''~_`><@,:/\$\*\+\-\.\^\|\)\(\?\}\{\=\[\]';
begin
  if GCookPattern <> nil then
    Exit(GCookPattern);
  GCookPattern := ReCompile(
    '\s*(?P<key>[' + LegalKeyChars + ']+?)' +
    '(\s*=\s*(?P<val>"(?:[^\\"]|\\.)*"|' +
    '(\w{3,6}day|\w{3}),\s[\w\d\s-]{9,11}\s[\d:]{8}\sGMT|' +
    '[' + LegalValueChars + ']*))?' +
    '\s*(\s+|;|$)',
    RE_ASCII);
  Result := GCookPattern;
end;

procedure TBaseCookie.ParseString(const S: string);
type
  TItem = record
    Typ: Integer; { 1 attribute, 2 keyvalue }
    Key: string;
    Val: string;
    RVal: string;
    CVal: string;
    FlagTrue: Boolean;
  end;
  TItemArray = array of TItem;
const
  TYPE_ATTRIBUTE = 1;
  TYPE_KEYVALUE = 2;
var
  Pat: TRePattern;
  M: TReMatch;
  Items: TItemArray;
  I, CPPos, CPCount: Integer;
  Key, Val, RVal, CVal, LK: string;
  ValPresent, MorselSeen: Boolean;
  Cur: TMorsel;
  It: TItem;
  AllCps: TIntArray;

  procedure AppendItem(Typ: Integer;
    const AKey, AVal, ARVal, ACVal: string;
    AFlag: Boolean);
  begin
    SetLength(Items, System.Length(Items) + 1);
    Items[High(Items)].Typ := Typ;
    Items[High(Items)].Key := AKey;
    Items[High(Items)].Val := AVal;
    Items[High(Items)].RVal := ARVal;
    Items[High(Items)].CVal := ACVal;
    Items[High(Items)].FlagTrue := AFlag;
  end;

begin
  Pat := GetCookiePattern;
  Items := nil;
  MorselSeen := False;
  { codepoint count via decode }
  Utf8DecodeCps(S, AllCps);
  CPCount := System.Length(AllCps);
  CPPos := 0;
  while (CPPos >= 0) and (CPPos < CPCount) do
  begin
    M := Pat.Match(S, CPPos);
    if M = nil then
      Break;
    Key := M.Group(1);
    ValPresent := M.Start(2) >= 0;
    if ValPresent then
      Val := M.Group('val')
    else
      Val := '';
    CPPos := M.EndOf(0);
    if System.Length(Key) = 0 then
    begin
      M.Free;
      Break;
    end;
    if Key[1] = '$' then
    begin
      if not MorselSeen then
      begin
        M.Free;
        Continue;
      end;
      AppendItem(TYPE_ATTRIBUTE, Copy(Key, 2, System.Length(Key) - 1),
        Val, '', '', False);
    end
    else if MorselReservedIndex(Key) >= 0 then
    begin
      if not MorselSeen then
      begin
        M.Free;
        Exit;
      end;
      LK := LowerAsciiH(Key);
      if not ValPresent then
      begin
        if (LK = 'secure') or (LK = 'httponly') then
          AppendItem(TYPE_ATTRIBUTE, Key, '', '', '', True)
        else
        begin
          M.Free;
          Exit;
        end;
      end
      else
        AppendItem(TYPE_ATTRIBUTE, Key,
          CookieUnquote(Val), '', '', False);
    end
    else if ValPresent then
    begin
      ValueDecode(Val, RVal, CVal);
      AppendItem(TYPE_KEYVALUE, Key, '', RVal, CVal, False);
      MorselSeen := True;
    end
    else
    begin
      M.Free;
      Exit;
    end;
    M.Free;
  end;
  Cur := nil;
  for I := 0 to High(Items) do
  begin
    It := Items[I];
    if It.Typ = TYPE_ATTRIBUTE then
    begin
      if Cur <> nil then
      begin
        if It.FlagTrue then
          Cur.SetAttrBoolTrue(It.Key)
        else
          Cur.SetAttr(It.Key, It.Val);
      end;
    end
    else
    begin
      SetInternal(It.Key, It.RVal, It.CVal);
      Cur := GetMorsel(It.Key);
    end;
  end;
end;

{ ---- buffered stream reader (CPython makefile('rb') role) ---- }

type
  THttpStreamReader = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FEof: Boolean;
    function Avail: Integer;
    procedure Compact;
    function FillOnce: Boolean;
    function TakeBytes(N: Int64): TByteArray;
    function AppendBytes(const A, B: TByteArray): TByteArray;
  public
    constructor Create(AStream: TStream);
    destructor Destroy; override;
    property Stream: TStream read FStream;
    function ReadUpTo(N: Int64): TByteArray;
    function ReadExactUpTo(N: Int64): TByteArray;
    function ReadAllRemaining: TByteArray;
    function ReadLine(MaxLen: Int64): TByteArray;
    function ReadOne(N: Int64): TByteArray;
  end;

constructor THttpStreamReader.Create(AStream: TStream);
begin
  inherited Create;
  FStream := AStream;
  FBuf := nil;
  FHead := 0;
  FEof := False;
end;

destructor THttpStreamReader.Destroy;
begin
  FStream.Free;
  inherited Destroy;
end;

function THttpStreamReader.Avail: Integer;
begin
  Result := System.Length(FBuf) - FHead;
end;

procedure THttpStreamReader.Compact;
var
  N: Integer;
begin
  if FHead = 0 then
    Exit;
  N := Avail;
  if N > 0 then
    Move(FBuf[FHead], FBuf[0], N);
  SetLength(FBuf, N);
  FHead := 0;
end;

function THttpStreamReader.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N: Integer;
begin
  Result := False;
  if FEof then
    Exit;
  Compact;
  SetLength(Tmp, 8192);
  N := FStream.Read(Tmp[0], 8192);
  if N <= 0 then
  begin
    FEof := True;
    Exit;
  end;
  SetLength(FBuf, System.Length(FBuf) + N);
  Move(Tmp[0], FBuf[System.Length(FBuf) - N], N);
  Result := True;
end;

function THttpStreamReader.TakeBytes(N: Int64): TByteArray;
var
  T: Int64;
begin
  Result := nil;
  T := N;
  if T > Avail then
    T := Avail;
  if T <= 0 then
    Exit;
  SetLength(Result, T);
  Move(FBuf[FHead], Result[0], T);
  Inc(FHead, T);
end;

function THttpStreamReader.AppendBytes(const A,
  B: TByteArray): TByteArray;
begin
  Result := System.Copy(A);
  SetLength(Result, System.Length(Result) + System.Length(B));
  if System.Length(B) > 0 then
    Move(B[0], Result[System.Length(A)], System.Length(B));
end;

function THttpStreamReader.ReadUpTo(N: Int64): TByteArray;
begin
  Result := nil;
  if N <= 0 then
    Exit;
  if Avail = 0 then
    FillOnce;
  Result := TakeBytes(N);
end;

function THttpStreamReader.ReadExactUpTo(N: Int64): TByteArray;
begin
  Result := nil;
  while System.Length(Result) < N do
  begin
    if Avail = 0 then
      if not FillOnce then
        Break;
    Result := AppendBytes(Result, TakeBytes(N - System.Length(Result)));
  end;
end;

function THttpStreamReader.ReadAllRemaining: TByteArray;
begin
  Result := nil;
  while True do
  begin
    if Avail > 0 then
    begin
      Result := AppendBytes(Result, TakeBytes(Avail));
      Continue;
    end;
    if not FillOnce then
      Break;
  end;
end;

function THttpStreamReader.ReadLine(MaxLen: Int64): TByteArray;
var
  I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := nil;
  if MaxLen = 0 then
    Exit;
  while True do
  begin
    if Avail = 0 then
      if not FillOnce then
        Break;
    ScanEnd := System.Length(FBuf);
    if MaxLen > 0 then
    begin
      if (FHead + MaxLen - System.Length(Result)) < ScanEnd then
        ScanEnd := FHead + Integer(
          MaxLen - System.Length(Result));
    end;
    Found := False;
    I := FHead;
    while I < ScanEnd do
    begin
      if FBuf[I] = 10 then
      begin
        Inc(I);
        Found := True;
        Break;
      end;
      Inc(I);
    end;
    Result := AppendBytes(Result, TakeBytes(I - FHead));
    if Found then
      Break;
    if (MaxLen > 0) and (System.Length(Result) >= MaxLen) then
      Break;
  end;
end;

function THttpStreamReader.ReadOne(N: Int64): TByteArray;
begin
  Result := nil;
  if Avail = 0 then
    FillOnce;
  if N < 0 then
    Result := TakeBytes(Avail)
  else
    Result := TakeBytes(N);
end;

{ ---- small Python-semantics helpers ---- }

function IsPyWs(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = #9) or (C = #10) or
    (C = #13) or (C = #11) or (C = #12);
end;

function TrimPyWs(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and IsPyWs(S[A]) do
    Inc(A);
  while (B >= A) and IsPyWs(S[B]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function SplitNoneMax(const S: string;
  MaxParts: Integer): TStringArray;
var
  I, N: Integer;
  Cur: string;
begin
  Result := nil;
  I := 1;
  N := System.Length(S);
  while I <= N do
  begin
    while (I <= N) and IsPyWs(S[I]) do
      Inc(I);
    if I > N then
      Break;
    if (MaxParts > 0) and
      (System.Length(Result) >= MaxParts - 1) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Copy(S, I, N - I + 1);
      Break;
    end;
    Cur := '';
    while (I <= N) and (not IsPyWs(S[I])) do
    begin
      Cur := Cur + S[I];
      Inc(I);
    end;
    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := Cur;
  end;
end;

function PythonIntMini(const S: string;
  out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  DigitCount: Integer;
  PrevUnderscore: Boolean;
  C: Char;
  Acc: UInt64;
  Overflow: Boolean;
begin
  Result := False;
  V := 0;
  T := TrimPyWs(S);
  if T = '' then
    Exit;
  I := 1;
  Neg := False;
  if (T[1] = '+') or (T[1] = '-') then
  begin
    Neg := T[1] = '-';
    Inc(I);
    if I > System.Length(T) then
      Exit;
  end;
  Acc := 0;
  Overflow := False;
  DigitCount := 0;
  PrevUnderscore := False;
  while I <= System.Length(T) do
  begin
    C := T[I];
    if C = '_' then
    begin
      if (DigitCount = 0) or PrevUnderscore then
        Exit;
      PrevUnderscore := True;
      Inc(I);
      Continue;
    end;
    if (C < '0') or (C > '9') then
      Exit;
    if not Overflow then
    begin
      if Acc > (High(UInt64) - 9) div 10 then
        Overflow := True
      else
        Acc := Acc * 10 + UInt64(Ord(C) - 48);
    end;
    Inc(DigitCount);
    PrevUnderscore := False;
    Inc(I);
  end;
  if (DigitCount = 0) or PrevUnderscore then
    Exit;
  if Overflow or (Acc > UInt64(High(Int64))) then
  begin
    if Neg then
      V := Low(Int64)
    else
      V := High(Int64);
  end
  else if Neg then
    V := -Int64(Acc)
  else
    V := Int64(Acc);
  Result := True;
end;

function PythonHexIntMini(const S: string;
  out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  DigitCount: Integer;
  Acc: UInt64;
  C: Char;
  D: Integer;
  Overflow: Boolean;
begin
  Result := False;
  V := 0;
  T := TrimPyWs(S);
  if T = '' then
    Exit;
  I := 1;
  Neg := False;
  if (T[1] = '+') or (T[1] = '-') then
  begin
    Neg := T[1] = '-';
    Inc(I);
    if I > System.Length(T) then
      Exit;
  end;
  if (I + 1 <= System.Length(T)) and (T[I] = '0') and
    ((T[I + 1] = 'x') or (T[I + 1] = 'X')) then
  begin
    Inc(I, 2);
    if (I <= System.Length(T)) and (T[I] = '_') then
      Inc(I);
  end;
  Acc := 0;
  Overflow := False;
  DigitCount := 0;
  while I <= System.Length(T) do
  begin
    C := T[I];
    if C = '_' then
    begin
      if DigitCount = 0 then
        Exit;
      if (I + 1 > System.Length(T)) then
        Exit;
      Inc(I);
      Continue;
    end;
    if (C >= '0') and (C <= '9') then
      D := Ord(C) - 48
    else if (C >= 'a') and (C <= 'f') then
      D := Ord(C) - 87
    else if (C >= 'A') and (C <= 'F') then
      D := Ord(C) - 55
    else
      Exit;
    if not Overflow then
    begin
      if Acc > (High(UInt64) - 15) div 16 then
        Overflow := True
      else
        Acc := Acc * 16 + UInt64(D);
    end;
    Inc(DigitCount);
    Inc(I);
  end;
  if DigitCount = 0 then
    Exit;
  if Overflow or (Acc > UInt64(High(Int64))) then
  begin
    if Neg then
      V := Low(Int64)
    else
      V := High(Int64);
  end
  else if Neg then
    V := -Int64(Acc)
  else
    V := Int64(Acc);
  Result := True;
end;

function BytesToLatin1Str(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function BytesConcatH(const A, B: TByteArray): TByteArray;
begin
  Result := System.Copy(A);
  SetLength(Result, System.Length(Result) + System.Length(B));
  if System.Length(B) > 0 then
    Move(B[0], Result[System.Length(A)], System.Length(B));
end;

{ ---- HTTPResponse ---- }

function DebugLinesRepr(const Lines: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(Lines[I]);
  end;
  Result := Result + ']';
end;

constructor THttpResponse.Create(Stream: TStream;
  DebugLevel: Integer;
  const Method: string;
  const Url: string;
  UrlGiven: Boolean);
begin
  inherited Create;
  FReader := THttpStreamReader.Create(Stream);
  FDebugLevel := DebugLevel;
  FMethod := Method;
  FUrl := Url;
  FUrlSet := UrlGiven or (Url <> '');
  FVersion := -1;
  FStatus := 0;
  FReason := '';
  FHeaders := nil;
  FHeadersSet := False;
  FChunked := False;
  FChunkLeft := -1;
  FLength := 0;
  FLengthKnown := False;
  FWillClose := False;
  FClosed := False;
end;

destructor THttpResponse.Destroy;
begin
  if FReader <> nil then
    TObject(FReader).Free;
  inherited Destroy;
end;

function THttpResponse.Fp: TObject;
begin
  Result := FReader;
end;

procedure THttpResponse.CloseConn;
begin
  if FReader <> nil then
  begin
    TObject(FReader).Free;
    FReader := nil;
  end;
end;

procedure THttpResponse.Close;
begin
  FClosed := True;
  CloseConn;
end;

procedure THttpResponse.Flush;
begin
  if FClosed or (FReader = nil) then
    raise EHTTPException.Create(
      'I/O operation on closed file.');
end;

function THttpResponse.IsClosed: Boolean;
begin
  Result := FReader = nil;
end;

function THttpResponse.Fileno: Integer;
var
  St: TStream;
begin
  if FReader = nil then
    raise EHTTPException.Create(
      'I/O operation on closed file.');
  St := THttpStreamReader(FReader).Stream;
  if St is TFileStream then
    Result := TFileStream(St).Handle
  else
    raise EHTTPException.Create(
      'fileno not available for this stream');
end;

procedure THttpResponse.ReadStatus(out Ver: string;
  out ACode: Integer; out Reason: string);
var
  Raw: TByteArray;
  Line: string;
  Parts: TStringArray;
  Code64: Int64;
begin
  Ver := '';
  ACode := 0;
  Reason := '';
  Raw := THttpStreamReader(FReader).ReadLine(HttpMaxLine + 1);
  if System.Length(Raw) > HttpMaxLine then
    raise EHTTPLineTooLong.Create('status line');
  Line := BytesToLatin1Str(Raw);
  if FDebugLevel > 0 then
    WriteLn('reply: ' + PythonReprStr(Line));
  if Line = '' then
    raise EHTTPRemoteDisconnected.Create(
      'Remote end closed connection without response');
  Parts := SplitNoneMax(Line, 3);
  if System.Length(Parts) = 3 then
  begin
    Ver := Parts[0];
    if Copy(Ver, 1, 5) <> 'HTTP/' then
    begin
      CloseConn;
      raise EHTTPBadStatusLine.Create(Line);
    end;
    Code64 := 0;
    if not PythonIntMini(Parts[1], Code64) then
    begin
      raise EHTTPBadStatusLine.Create(Line);
    end;
    if (Code64 < 100) or (Code64 > 999) then
      raise EHTTPBadStatusLine.Create(Line);
    ACode := Integer(Code64);
    Reason := Parts[2];
    Exit;
  end;
  if System.Length(Parts) = 2 then
  begin
    Ver := Parts[0];
    if Copy(Ver, 1, 5) <> 'HTTP/' then
    begin
      CloseConn;
      raise EHTTPBadStatusLine.Create(Line);
    end;
    if not PythonIntMini(Parts[1], Code64) then
      raise EHTTPBadStatusLine.Create(Line);
    if (Code64 < 100) or (Code64 > 999) then
      raise EHTTPBadStatusLine.Create(Line);
    ACode := Integer(Code64);
    Reason := '';
    Exit;
  end;
  if System.Length(Parts) = 1 then
    Ver := Parts[0]
  else
    Ver := '';
  if Copy(Ver, 1, 5) <> 'HTTP/' then
  begin
    CloseConn;
    raise EHTTPBadStatusLine.Create(Line);
  end;
  raise EHTTPBadStatusLine.Create(Line);
end;

procedure THttpResponse.ReadHeaderLines(out Lines: TStringArray);
var
  Raw: TByteArray;
  Line: string;
begin
  Lines := nil;
  while True do
  begin
    Raw := THttpStreamReader(FReader).ReadLine(
      HttpMaxLine + 1);
    if System.Length(Raw) > HttpMaxLine then
      raise EHTTPLineTooLong.Create('header line');
    Line := BytesToLatin1Str(Raw);
    SetLength(Lines, System.Length(Lines) + 1);
    Lines[High(Lines)] := Line;
    if System.Length(Lines) > HttpMaxHeaders then
      raise EHTTPException.Create(Format(
        'got more than %d headers', [HttpMaxHeaders]));
    if (Line = #13#10) or (Line = #10) or (Line = '') then
      Break;
  end;
end;

procedure THttpResponse.ParseHeaderLines(
  const Lines: TStringArray);
var
  I, Colon: Integer;
  Line, Content, Name, After, Suffix: string;
  CurName, CurValRaw: string;
  HaveCur, StopAll: Boolean;

  procedure FlushCur;
  begin
    if not HaveCur then
      Exit;
    if (System.Length(CurValRaw) >= 2) and
      (Copy(CurValRaw, System.Length(CurValRaw) - 1, 2) = #13#10) then
      SetLength(CurValRaw, System.Length(CurValRaw) - 2)
    else if (System.Length(CurValRaw) >= 1) and
      (CurValRaw[System.Length(CurValRaw)] = #10) then
      SetLength(CurValRaw, System.Length(CurValRaw) - 1);
    SetLength(FHeaders, System.Length(FHeaders) + 1);
    FHeaders[High(FHeaders)].Name := CurName;
    FHeaders[High(FHeaders)].Value := CurValRaw;
    HaveCur := False;
    CurName := '';
    CurValRaw := '';
  end;

begin
  FHeaders := nil;
  CurName := '';
  CurValRaw := '';
  HaveCur := False;
  StopAll := False;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    Content := Line;
    Suffix := '';
    if (System.Length(Content) >= 2) and
      (Copy(Content, System.Length(Content) - 1, 2) = #13#10) then
    begin
      Suffix := #13#10;
      SetLength(Content, System.Length(Content) - 2);
    end
    else if (System.Length(Content) >= 1) and
      (Content[System.Length(Content)] = #10) then
    begin
      Suffix := #10;
      SetLength(Content, System.Length(Content) - 1);
    end;
    if Content = '' then
      Break;
    if (Content[1] = ' ') or (Content[1] = #9) then
    begin
      if HaveCur then
        CurValRaw := CurValRaw + Content + Suffix;
      Continue;
    end;
    Colon := Pos(':', Content);
    if Colon = 0 then
    begin
      StopAll := True;
      Break;
    end;
    if Colon = 1 then
      Continue;
    Name := Copy(Content, 1, Colon - 1);
    if (Pos(' ', Name) > 0) or (Pos(#9, Name) > 0) then
    begin
      StopAll := True;
      Break;
    end;
    FlushCur;
    CurName := Name;
    After := Copy(Content, Colon + 1, System.Length(Content) - Colon);
    while (System.Length(After) > 0) and
      ((After[1] = ' ') or (After[1] = #9)) do
      Delete(After, 1, 1);
    CurValRaw := After + Suffix;
    HaveCur := True;
  end;
  FlushCur;
end;

function THttpResponse.HeaderValue(const Name: string;
  out Value: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := '';
  for I := 0 to High(FHeaders) do
    if LowerAsciiH(FHeaders[I].Name) = LowerAsciiH(Name) then
    begin
      Value := FHeaders[I].Value;
      Exit(True);
    end;
end;

function THttpResponse.CheckClose: Boolean;
var
  Conn, KA, PC: string;
begin
  Result := False;
  Conn := '';
  HeaderValue('connection', Conn);
  if FVersion = 11 then
  begin
    if (Conn <> '') and
      (Pos('close', LowerAsciiH(Conn)) > 0) then
      Exit(True);
    Exit(False);
  end;
  if HeaderValue('keep-alive', KA) and (KA <> '') then
    Exit(False);
  if (Conn <> '') and
    (Pos('keep-alive', LowerAsciiH(Conn)) > 0) then
    Exit(False);
  if HeaderValue('proxy-connection', PC) and
    (Pos('keep-alive', LowerAsciiH(PC)) > 0) then
    Exit(False);
  Result := True;
end;

procedure THttpResponse.BeginResponse;
var
  Ver, ReasonStr: string;
  CodeVal, I: Integer;
  Lines: TStringArray;
  GotFinal: Boolean;
  TE, CL: string;
  CLVal: Int64;
begin
  if FHeadersSet then
    Exit;
  GotFinal := False;
  for I := 1 to HttpMaxInterimResponses do
  begin
    ReadStatus(Ver, CodeVal, ReasonStr);
    if CodeVal <> 100 then
    begin
      GotFinal := True;
      Break;
    end;
    ReadHeaderLines(Lines);
    if FDebugLevel > 0 then
      WriteLn('headers: ', DebugLinesRepr(Lines));
  end;
  if not GotFinal then
    raise EHTTPException.Create(Format(
      'got more than %d interim responses',
      [HttpMaxInterimResponses]));
  FStatus := CodeVal;
  FReason := TrimPyWs(ReasonStr);
  if (Ver = 'HTTP/1.0') or (Ver = 'HTTP/0.9') then
    FVersion := 10
  else if Copy(Ver, 1, 7) = 'HTTP/1.' then
    FVersion := 11
  else
    raise EHTTPUnknownProtocol.Create(Ver);
  ReadHeaderLines(Lines);
  ParseHeaderLines(Lines);
  FHeadersSet := True;
  if FDebugLevel > 0 then
    for I := 0 to High(FHeaders) do
      WriteLn('header: ', FHeaders[I].Name, ': ',
        FHeaders[I].Value);
  FChunked := False;
  FChunkLeft := -1;
  if HeaderValue('transfer-encoding', TE) and
    (LowerAsciiH(TE) = 'chunked') then
    FChunked := True;
  FWillClose := CheckClose;
  FLengthKnown := False;
  FLength := 0;
  if HeaderValue('content-length', CL) and
    (CL <> '') and (not FChunked) then
  begin
    if PythonIntMini(CL, CLVal) and (CLVal >= 0) then
    begin
      FLengthKnown := True;
      FLength := CLVal;
    end;
  end;
  if (CodeVal = 204) or (CodeVal = 304) or
    ((CodeVal >= 100) and (CodeVal < 200)) or
    (FMethod = 'HEAD') then
  begin
    FLengthKnown := True;
    FLength := 0;
  end;
  if (not FWillClose) and (not FChunked) and
    (not FLengthKnown) then
    FWillClose := True;
end;

function THttpResponse.SafeRead(AMt: Int64): TByteArray;
begin
  Result := THttpStreamReader(FReader).ReadExactUpTo(AMt);
  if System.Length(Result) < AMt then
    raise EHTTPIncompleteRead.Create(Result,
      Integer(AMt - System.Length(Result)));
end;

function THttpResponse.SafeReadInto(var Buf: TByteArray): Integer;
var
  Data: TByteArray;
begin
  Data := THttpStreamReader(FReader).ReadExactUpTo(System.Length(Buf));
  if System.Length(Data) > 0 then
    Move(Data[0], Buf[0], System.Length(Data));
  if System.Length(Data) < System.Length(Buf) then
    raise EHTTPIncompleteRead.Create(Data,
      System.Length(Buf) - System.Length(Data));
  Result := System.Length(Data);
end;

function THttpResponse.ReadNextChunkSize: Int64;
var
  Raw: TByteArray;
  Line: string;
  Semi: Integer;
  V: Int64;
begin
  Raw := THttpStreamReader(FReader).ReadLine(HttpMaxLine + 1);
  if System.Length(Raw) > HttpMaxLine then
    raise EHTTPLineTooLong.Create('chunk size');
  Line := BytesToLatin1Str(Raw);
  Semi := Pos(';', Line);
  if Semi > 0 then
    Line := Copy(Line, 1, Semi - 1);
  if not PythonHexIntMini(Line, V) then
  begin
    CloseConn;
    raise EHTTPIncompleteRead.Create(nil);
  end;
  Result := V;
end;

procedure THttpResponse.ReadAndDiscardTrailer;
var
  Raw: TByteArray;
  Count: Integer;
  Line: string;
begin
  Count := 0;
  while True do
  begin
    Raw := THttpStreamReader(FReader).ReadLine(
      HttpMaxLine + 1);
    if System.Length(Raw) > HttpMaxLine then
      raise EHTTPLineTooLong.Create('trailer line');
    if System.Length(Raw) = 0 then
      Break;
    Line := BytesToLatin1Str(Raw);
    if (Line = #13#10) or (Line = #10) or (Line = '') then
      Break;
    Inc(Count);
    if Count > HttpMaxHeaders then
      raise EHTTPException.Create(Format(
        'got more than %d trailers', [HttpMaxHeaders]));
  end;
end;

function THttpResponse.GetChunkLeft: Int64;
var
  CL: Int64;
begin
  CL := FChunkLeft;
  if CL <= 0 then
  begin
    if CL = 0 then
      SafeRead(2);
    CL := ReadNextChunkSize;
    if CL = 0 then
    begin
      ReadAndDiscardTrailer;
      CloseConn;
      CL := -1;
    end;
    FChunkLeft := CL;
  end;
  Result := CL;
end;

function THttpResponse.ReadChunkedData(AMt: Int64;
  HasAmt: Boolean): TByteArray;
var
  CL: Int64;
  Part: TByteArray;
begin
  Result := nil;
  if HasAmt and (AMt < 0) then
    HasAmt := False;
  try
    while True do
    begin
      CL := GetChunkLeft;
      if CL < 0 then
        Break;
      if HasAmt and (AMt <= CL) then
      begin
        Part := SafeRead(AMt);
        FChunkLeft := CL - AMt;
        Result := BytesConcatH(Result, Part);
        Break;
      end;
      Part := SafeRead(CL);
      Result := BytesConcatH(Result, Part);
      if HasAmt then
        AMt := AMt - CL;
      FChunkLeft := 0;
    end;
  except
    on E: EHTTPIncompleteRead do
    begin
      { CPython discards the failing _safe_read partial }
      raise EHTTPIncompleteRead.Create(Result);
    end;
  end;
end;

function THttpResponse.ReadIntoChunked(
  var Buf: TByteArray): Integer;
var
  CL, Total, Pos0, Want, Got: Int64;
  Part: TByteArray;
  Sub: TByteArray;
begin
  Total := 0;
  Pos0 := 0;
  try
    while True do
    begin
      CL := GetChunkLeft;
      if CL < 0 then
        Exit(Integer(Total));
      if (System.Length(Buf) - Pos0) <= CL then
      begin
        Want := System.Length(Buf) - Pos0;
        Part := THttpStreamReader(FReader).ReadExactUpTo(Want);
        if System.Length(Part) > 0 then
          Move(Part[0], Buf[Pos0], System.Length(Part));
        if System.Length(Part) < Want then
          raise EHTTPIncompleteRead.Create(Part,
            Integer(Want - System.Length(Part)));
        FChunkLeft := CL - Want;
        Exit(Integer(Total + Want));
      end;
      Want := CL;
      Part := THttpStreamReader(FReader).ReadExactUpTo(Want);
      if System.Length(Part) > 0 then
        Move(Part[0], Buf[Pos0], System.Length(Part));
      if System.Length(Part) < Want then
        raise EHTTPIncompleteRead.Create(Part,
          Integer(Want - System.Length(Part)));
      Inc(Pos0, Want);
      Inc(Total, Want);
      FChunkLeft := 0;
    end;
  except
    on E: EHTTPIncompleteRead do
    begin
      SetLength(Sub, Total);
      if Total > 0 then
        Move(Buf[0], Sub[0], Total);
      raise EHTTPIncompleteRead.Create(Sub);
    end;
  end;
end;

function THttpResponse.ReadAmt(AMt: Int64): TByteArray;
var
  N: Int64;
  S: TByteArray;
begin
  Result := nil;
  if FReader = nil then
    Exit;
  if FMethod = 'HEAD' then
  begin
    CloseConn;
    Exit;
  end;
  if FChunked then
  begin
    Result := ReadChunkedData(AMt, True);
    Exit;
  end;
  if AMt >= 0 then
  begin
    N := AMt;
    if FLengthKnown and (N > FLength) then
      N := FLength;
    S := THttpStreamReader(FReader).ReadExactUpTo(N);
    if (System.Length(S) = 0) and (N > 0) then
      CloseConn
    else if FLengthKnown then
    begin
      Dec(FLength, System.Length(S));
      if FLength = 0 then
        CloseConn;
    end;
    Result := S;
    Exit;
  end;
  if not FLengthKnown then
    S := THttpStreamReader(FReader).ReadAllRemaining
  else
  begin
    try
      S := SafeRead(FLength);
    except
      CloseConn;
      raise;
    end;
    FLength := 0;
  end;
  CloseConn;
  Result := S;
end;

function THttpResponse.ReadAll: TByteArray;
begin
  Result := ReadAmt(-1);
end;

function THttpResponse.ReadInto(var Buf: TByteArray): Integer;
var
  EffLen, N: Int64;
  Data: TByteArray;
begin
  Result := 0;
  if FReader = nil then
    Exit;
  if FMethod = 'HEAD' then
  begin
    CloseConn;
    Exit(0);
  end;
  if FChunked then
  begin
    Result := ReadIntoChunked(Buf);
    Exit;
  end;
  EffLen := System.Length(Buf);
  if FLengthKnown and (EffLen > FLength) then
    EffLen := FLength;
  Data := THttpStreamReader(FReader).ReadUpTo(EffLen);
  N := System.Length(Data);
  if N > 0 then
    Move(Data[0], Buf[0], N);
  if (N = 0) and (EffLen > 0) then
    CloseConn
  else if FLengthKnown then
  begin
    Dec(FLength, N);
    if FLength = 0 then
      CloseConn;
  end;
  Result := Integer(N);
end;

function THttpResponse.Read1Chunked(N: Int64): TByteArray;
var
  CL: Int64;
begin
  CL := GetChunkLeft;
  if (CL < 0) or (N = 0) then
    Exit(nil);
  if (N < 0) or (N > CL) then
    N := CL;
  Result := THttpStreamReader(FReader).ReadOne(N);
  Dec(FChunkLeft, System.Length(Result));
  if System.Length(Result) = 0 then
    raise EHTTPIncompleteRead.Create(nil);
end;

function THttpResponse.Read1(N: Int64): TByteArray;
var
  NN: Int64;
begin
  Result := nil;
  if (FReader = nil) or (FMethod = 'HEAD') then
    Exit;
  if FChunked then
  begin
    Result := Read1Chunked(N);
    Exit;
  end;
  NN := N;
  if FLengthKnown and ((NN < 0) or (NN > FLength)) then
    NN := FLength;
  Result := THttpStreamReader(FReader).ReadOne(NN);
  if (System.Length(Result) = 0) and (NN > 0) then
    CloseConn
  else if FLengthKnown then
  begin
    Dec(FLength, System.Length(Result));
    if FLength = 0 then
      CloseConn;
  end;
end;

function THttpResponse.ReadLine(Limit: Int64): TByteArray;
var
  EffLimit: Int64;
  One: TByteArray;
begin
  Result := nil;
  if (FReader = nil) or (FMethod = 'HEAD') then
    Exit;
  if FChunked then
  begin
    while True do
    begin
      if (Limit >= 0) and (System.Length(Result) >= Limit) then
        Break;
      One := ReadAmt(1);
      if System.Length(One) = 0 then
        Break;
      Result := BytesConcatH(Result, One);
      if One[0] = 10 then
        Break;
    end;
    Exit;
  end;
  EffLimit := Limit;
  if FLengthKnown and ((EffLimit < 0) or
    (EffLimit > FLength)) then
    EffLimit := FLength;
  Result := THttpStreamReader(FReader).ReadLine(EffLimit);
  if (System.Length(Result) = 0) and (Limit <> 0) then
    CloseConn
  else if FLengthKnown then
  begin
    Dec(FLength, System.Length(Result));
    if FLength = 0 then
      CloseConn;
  end;
end;

function THttpResponse.GetHeaderAll(
  const Name: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FHeaders) do
    if LowerAsciiH(FHeaders[I].Name) =
      LowerAsciiH(Name) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := FHeaders[I].Value;
    end;
end;

function THttpResponse.GetHeader(
  const Name: string): string;
begin
  Result := GetHeaderDefault(Name, '');
end;

function THttpResponse.GetHeaderDefault(const Name,
  Default: string): string;
var
  All: TStringArray;
  I: Integer;
begin
  if not FHeadersSet then
    raise EHTTPResponseNotReady.Create('');
  All := GetHeaderAll(Name);
  if System.Length(All) = 0 then
    Exit(Default);
  Result := '';
  for I := 0 to High(All) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + All[I];
  end;
end;

function THttpResponse.GetHeaders: THttpHeaderArray;
begin
  Result := System.Copy(FHeaders);
end;

function THttpResponse.InfoHeaders: THttpHeaderArray;
begin
  Result := System.Copy(FHeaders);
end;

function THttpResponse.GetUrl: string;
begin
  if not FUrlSet then
    raise EHTTPException.Create(
      '''HTTPResponse'' object has no attribute ''url''');
  Result := FUrl;
end;

function THttpResponse.GetCode: Integer;
begin
  Result := FStatus;
end;

end.
