unit Http;

{ Http - Pascal port of CPython 3.12 http package subsets:
  http/__init__.py (HTTPStatus, HTTPMethod) and http/cookies.py
  (CookieError, Morsel, BaseCookie, SimpleCookie). http.client is the
  HttpClient unit, http.server the HttpServer unit.

  Documented gaps:
  - http.cookiejar is the unit CookieJar.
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
  ECookieError = class(Exception);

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
  { the entry is empty when the code is not in the table }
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
  { the first byte tells how many follow }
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
    { the tests after this one put the count right for longer characters }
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
    { a byte that cannot begin a character }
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
      { each byte that follows must be there and must look like one }
      if (I + J > System.Length(S)) or
        ((Byte(S[I + J]) and 192) <> 128) then
      begin
        Result := False;
        Exit;
      end;
      { 6 more bits }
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
  { letters, digits and the marks that need no quotes }
  Result :=
    ((Cp >= 65) and (Cp <= 90)) or
    ((Cp >= 97) and (Cp <= 122)) or
    ((Cp >= 48) and (Cp <= 57)) or
    (Pos(Chr(Cp), '!#$%&''*+-.^_`|~:') > 0);
end;

function IsUnescapedCookieChar(Cp: Integer): Boolean;
begin
  { with these marks the value needs quotes, but the mark itself stays }
  Result := IsLegalCookieChar(Cp) or
    (Pos(Chr(Cp), ' ()/<=>?@[]{}') > 0);
end;

function Oct3(V: Integer): string;
begin
  { a digit in base 8 stands for three bits }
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
    { no UTF-8, so go by bytes; the empty text needs quotes }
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
  { a value of legal characters needs no quotes }
  Legal := System.Length(Cps) > 0;
  for I := 0 to High(Cps) do
    if (Cps[I] > 255) or not IsLegalCookieChar(Cps[I]) then
      Legal := False;
  if Legal then
    Exit(S);
  Result := '"';
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if Cp = 34 then
      { a quote inside gets a backslash }
      Result := Result + '\' + '"'
    else if Cp = 92 then
      Result := Result + '\\'
    { Python has a number for the characters up to 255 only }
    else if (Cp > 255) or IsUnescapedCookieChar(Cp) then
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
  { without quotes there is nothing to undo }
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
      { any other character after the backslash stands for itself }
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
      { a backslash at the very end stays }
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

function HttpNowUnix: Int64;
begin
  { Wall-clock Unix time, as CPython's time.time() in http.cookies._getdate. }
  { GetLocalTimeOffset is UTC minus local time, in minutes (FPC 3.2.2). }
  Result := Trunc((Now + GetLocalTimeOffset / MinsPerDay - UnixDateDelta)
    * SecsPerDay);
end;

procedure CivilFromDays(Days: Int64;
  out Y, M, D: Integer);
var
  Z, Era, DOE, YOE, Y2, DOY, MP: Int64;
begin
  { count from 1 March of the year 0, so that a leap day comes last }
  Z := Days + 719468;
  { a period of 400 years has 146097 days and always looks the same }
  Era := Z div 146097;
  if (Z mod 146097) <> 0 then
  begin
    { floor division for negative Z }
    if Z < 0 then
      Dec(Era);
  end;
  DOE := Z - Era * 146097;
  { the year within the period }
  YOE := (DOE - DOE div 1460 + DOE div 36524 -
    DOE div 146096) div 365;
  Y2 := YOE + Era * 400;
  DOY := DOE - (365 * YOE + YOE div 4 - YOE div 100);
  { the month, where 0 is March }
  MP := (5 * DOY + 2) div 153;
  D := Integer(DOY - (153 * MP + 2) div 5 + 1);
  if MP < 10 then
    M := Integer(MP + 3)
  else
    M := Integer(MP - 9);
  { January and February belong to the next year }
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
  { a time before 1970 }
  if Rem2 < 0 then
  begin
    Dec(Days);
    Rem2 := Rem2 + 86400;
  end;
  CivilFromDays(Days, Y, Mo, D);
  { 1 January 1970 was a Thursday, number 3 }
  Wd := (Days + 3) mod 7;
  if Wd < 0 then
    Wd := Wd + 7;
  HH := Integer(Rem2 div 3600);
  MM := Integer((Rem2 mod 3600) div 60);
  SS := Integer(Rem2 mod 60);
  Result := Format('%s, %.2d %s %.4d %.2d:%.2d:%.2d GMT',
    [WDays[Wd], D, Months[Mo], Y, HH, MM, SS]);
end;

{ ---- Morsel ---- }

const
  { the names in small letters, as the attributes are stored }
  MorselReservedKeys: array[0..8] of string = (
    'expires', 'path', 'comment', 'domain', 'max-age',
    'secure', 'httponly', 'version', 'samesite');
  { as they are written in a header }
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
  { every attribute is there from the start, with no value }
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
  { the name of a cookie must not look like an attribute }
  if IsReservedKey(AKey) then
    raise ECookieError.Create(Format(
      'Attempt to set a reserved key %s',
      [PythonReprStr(AKey)]));
  { a name that would need quotes is not allowed }
  if (System.Length(AKey) = 0) or
    (CookieQuote(AKey) <> AKey) then
    raise ECookieError.Create(Format(
      'Illegal key %s', [PythonReprStr(AKey)]));
  { a line end in here could smuggle in another header }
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
  { a text takes the place of a number }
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
  { the number counts now, not an old text }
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
    { the name as it is written, such as Max-Age }
    Disp := MorselDisplayKeys[MorselReservedIndex(K)];
    if FAttrIsInt[Idx] then
    begin
      { the caller may ask for some attributes only }
      if not AttrsContains(Attrs, K) then
        Continue;
      { these two stand alone, without a value }
      if (K = 'secure') or (K = 'httponly') then
      begin
        if FAttrInts[Idx] <> 0 then
          Result := Result + '; ' + Disp;
        Continue;
      end;
      { a number of seconds from now }
      if K = 'expires' then
        V := CookieGetDate(FAttrInts[Idx])
      else
        V := IntToStr(FAttrInts[Idx]);
      Result := Result + '; ' + Disp + '=' + V;
      Continue;
    end;
    V := FAttrVals[Idx];
    { an attribute without a value is not shown }
    if V = '' then
      Continue;
    if not AttrsContains(Attrs, K) then
      Continue;
    TmpI := (K = 'secure') or (K = 'httponly');
    if (K = 'comment') then
      V := CookieQuote(V)
    else if TmpI then
    { a flag as well when it was set by a text }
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
  { the quote must not end the text of the script }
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
  { the attributes too, with the same kind of value }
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
    { the new one has the same attributes in the same order }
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
    { the jar owns its cookies }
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
  { a cookie that exists keeps its attributes }
  M := FindMorsel(Key);
  if M = nil then
  begin
    M := TMorsel.Create;
    try
      M.SetMorsel(Key, RealVal, CodedVal);
    except
      { a bad name must not leave a new cookie behind }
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
      { the jar takes over the new cookie and frees the old one }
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
  { plain cookies keep the value as it is }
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
  { what the program sees, without the quotes }
  RealVal := CookieUnquote(Val);
  CodedVal := Val;
end;

procedure TSimpleCookie.ValueEncode(const Val: string;
  out RealVal, CodedVal: string);
begin
  RealVal := Val;
  { what goes over the network }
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
  { a simple sort is enough for a few cookies }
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
      { only the attributes that the caller wants }
      One := Header + ' ' + M.OutputStringAttrs(Attrs)
    else
      One := Header + ' ' + M.OutputString;
    if CookieHasControl(One) then
      raise ECookieError.Create(
        'Control characters are not allowed in cookies');
    if I > 0 then
      { the separator stands between the cookies only }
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
  { the class without the T of Pascal }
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
  { compiled at the first use only }
  if GCookPattern <> nil then
    Exit(GCookPattern);
  GCookPattern := ReCompile(
    { the name, as short as possible }
    '\s*(?P<key>[' + LegalKeyChars + ']+?)' +
    { a value in quotes }
    '(\s*=\s*(?P<val>"(?:[^\\"]|\\.)*"|' +
    { or a date, which has a comma and spaces in it }
    '(\w{3,6}day|\w{3}),\s[\w\d\s-]{9,11}\s[\d:]{8}\sGMT|' +
    { or a value without quotes }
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
  { the whole text is read first, so that bad text changes nothing }
  Pat := GetCookiePattern;
  Items := nil;
  MorselSeen := False;
  { codepoint count via decode }
  Utf8DecodeCps(S, AllCps);
  CPCount := System.Length(AllCps);
  { positions of the pattern count characters }
  CPPos := 0;
  while (CPPos >= 0) and (CPPos < CPCount) do
  begin
    M := Pat.Match(S, CPPos);
    if M = nil then
      Break;
    Key := M.Group(1);
    { a name without an equals sign has no value }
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
    { an old form of an attribute, such as $Path }
    if Key[1] = '$' then
    begin
      { before the first cookie it is passed over }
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
      { an attribute without a cookie: give up on all of it }
      if not MorselSeen then
      begin
        M.Free;
        Exit;
      end;
      LK := LowerAsciiH(Key);
      if not ValPresent then
      begin
        { only the flags may stand without a value }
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
    { any other name without a value is bad too }
    else
    begin
      M.Free;
      Exit;
    end;
    M.Free;
  end;
  { now all is known to be good, so fill the jar }
  Cur := nil;
  for I := 0 to High(Items) do
  begin
    It := Items[I];
    if It.Typ = TYPE_ATTRIBUTE then
    begin
      { an attribute belongs to the cookie before it }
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

end.
