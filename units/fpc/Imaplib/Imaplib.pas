unit Imaplib;

{ Imaplib - Pascal port of CPython 3.12 Lib/imaplib.py
  (IMAP4rev1 client) over an injected TStream pair: the
  role of CPython's sock.makefile('rb') + sock.sendall.

  Deviations:
  - No socket creation (connect to a host): construct
    over a connected stream; the constructor performs
    the welcome + CAPABILITY exchange like CPython's
    __init__/_connect. IMAP4_stream (subprocess pipe)
    and IMAP4_SSL are not ported.
  - StartTls raises EIMAP4Error('SSL support missing')
    immediately, mirroring a CPython build without ssl
    (no STARTTLS name is sent; no TLS backend).
  - Debug tracing (_mesg/_log output) is not reproduced;
    debug levels are accepted and stored only.
  - Tag prefix is random like CPython (Int2AP of a
    uniform 4096..65535 draw) unless an explicit
    TagPrefix is supplied (used by tests/differential).
  - append/Append date_time accepts only the CPython
    already-quoted-string form (plus empty = None);
    epoch/tuple/datetime forms are available through
    Time2InternaldateParts for callers to preformat.
    Internaldate2Tuple uses the C runtime's localtime
    (libc; msvcrt on Windows) for the final conversion (known month abbreviations only;
    an unknown abbreviation yields no result where
    CPython raises KeyError).
  - authenticate takes an objfpc method-pointer
    callback (TImapAuthMethod) in place of a Python
    callable; the callback returns Abort=True to send
    the '*' abort response.
  - Variadic CPython commands (search/sort/thread/uid/
    setannotation/xatom) take TStringArray argument
    lists. close() is named CloseCmd (Close is reserved
    for turning the underlying stream off via Shutdown).
  - Response pattern matching uses the Re unit on byte
    strings assumed UTF-8/ASCII; unmatched regex groups
    read as '' (CPython bytes patterns there yield None
    in a few spots, normalised away except where the
    distinction is observable in returned data, which
    is preserved with IsNone data items).
  - Pascal-ergonomic additions (no protocol logic):
    Time2InternaldateParts, ImapDataStr/ImapDataTuple/
    ImapDataNone/ImapDataList constructors. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  { CPython IMAP4.error / abort / readonly hierarchy. }
  EIMAP4Error = class(Exception);
  EIMAP4Abort = class(EIMAP4Error);
  EIMAP4ReadOnly = class(EIMAP4Abort);
  { Builtin ValueError raised by a few helpers. }
  EIMAP4ValueError = class(Exception);

const
  IMAP4_PORT = 143;
  IMAP4_SSL_PORT = 993;
  ImapCRLF = #13#10;
  ImapMaxLine = 1000000;

type
  TImapData = record
    IsNone: Boolean;
    IsTuple: Boolean;
    IsList: Boolean;
    Text: string;              { plain data, or tuple header }
    Literal: string;           { tuple literal payload }
    SubList: array of TImapData;
  end;
  TImapDataArray = array of TImapData;

  TImapResult = record
    Typ: string;
    Data: TImapDataArray;
  end;

  TImapDateParts = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
    WeekDay: Integer;          { Python struct_time: Mon=0 }
    YearDay: Integer;          { 1-based }
    IsDst: Integer;
  end;

  { Authenticate callback: receives the decoded challenge
    ('' when the server sent none), returns the response
    payload or Abort=True to send '*'. }
  TImapAuthMethod = procedure(const Challenge: string;
    out Response: string; out Abort: Boolean) of object;

  TIMAP4Client = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FDebug: Integer;
    FState: string;
    FWelcome: string;
    FTagPre: string;
    FTagNum: Integer;
    FProtocoVersion: string;
    FCapabilities: TStringArray;
    FUtf8Enabled: Boolean;
    FIsReadonly: Boolean;
    FContinuation: string;
    FContinuationIsNone: Boolean;
    FClosed: Boolean;
    FUser: string;
    FPassword: string;
    { tagged commands awaiting/awaited response }
    FTagKeys: TStringArray;
    FTagTyps: TStringArray;
    FTagDatas: array of TImapDataArray;
    FTagDone: array of Boolean;
    { untagged responses: typ -> accumulated data items }
    FUrKeys: TStringArray;
    FUrData: array of TImapDataArray;
    { literal machinery for _command }
    FLiteralKind: Integer;     { 0 none, 1 bytes, 2 authenticator }
    FLiteralBytes: string;
    FAuthCallback: TImapAuthMethod;
    FAuthPending: Boolean;
    { dynamic XATOM commands added to the Commands table }
    FXKeys: TStringArray;
    FXStates: array of TStringArray;
    function FillOnce: Boolean;
    function ReadRawBytes(MaxLen: Integer): string;
    function ReadExact(Size: Integer): string;
    function ReadLineRaw: string;
    procedure WriteAllStr(const S: string);
    function GetLine: string;
    function MatchContinuation(const S: string;
      out Data: string; out HasData: Boolean): Boolean;
    function MatchLiteral(const S: string; out Size: Int64): Boolean;
    function MatchResponseCode(const S: string;
      out Typ: string; out Data: string; out HasData: Boolean): Boolean;
    function MatchUntaggedResponse(const S: string;
      out Typ: string; out Data: string; out HasData: Boolean): Boolean;
    function MatchUntaggedStatus(const S: string;
      out Num: string; out Typ: string;
      out Data2: string; out HasData2: Boolean): Boolean;
    function MatchTagged(const S: string;
      out Tag: string; out Typ: string; out Data: string): Boolean;
    function TagIndex(const Tag: string): Integer;
    function UrIndex(const Typ: string): Integer;
    procedure UrAppend(const Typ: string; const Item: TImapData);
    procedure UrAppendStr(const Typ: string; const S: string);
    procedure UrDelete(const Typ: string);
    function UrContains(const Typ: string): Boolean;
    function UrPop(const Typ: string;
      out Data: TImapDataArray): Boolean;
    function UrGet(const Typ: string;
      out Data: TImapDataArray): Boolean;
    procedure CheckBye;
    function NewTag: string;
    function GetResponse(out IsContinuation: Boolean): string;
    function GetTaggedResponse(const Tag: string;
      ExpectBye: Boolean; out Typ: string;
      out Data: TImapDataArray): Boolean;
    function CommandStates(const Name: string;
      out States: TStringArray): Boolean;
    function StateAllowed(const Name: string): Boolean;
    function IllegalStateMessage(const Name: string): string;
    function TaggedDone(const Tag: string): Boolean;
    function DoCommand(const Name: string;
      const Args: TStringArray;
      const SkipMask: array of Boolean): string;
    function CommandComplete(const Name: string;
      const Tag: string): TImapResult;
    function SimpleCommand(const Name: string;
      const Args: TStringArray): TImapResult;
    function SimpleCommandSkip(const Name: string;
      const Args: TStringArray;
      const SkipMask: array of Boolean): TImapResult;
    function UntaggedResponse(const Typ: string;
      const Dat: TImapDataArray;
      const Name: string): TImapResult;
    function Quote(const Arg: string): string;
    procedure ModeUtf8;
    procedure CramMd5Auth(const Challenge: string;
      out Response: string; out Abort: Boolean);
    function AuthenticatorEncode(const S: string): string;
    function AuthenticatorDecode(const S: string): string;
    procedure AuthenticatorProcess(const Data: string;
      out Result: string);
  public
    constructor Create(Stream: TStream;
      const TagPrefix: string = '');
    destructor Destroy; override;
    property Welcome: string read FWelcome;
    property StateName: string read FState;
    property ProtocolVersion: string read FProtocoVersion;
    property CapabilitiesList: TStringArray read FCapabilities;
    property Utf8Enabled: Boolean read FUtf8Enabled;
    property IsReadonly: Boolean read FIsReadonly;
    function GetCapabilities: TStringArray;
    procedure SetDebuglevel(Level: Integer);
    procedure Shutdown;
    function Recent: TImapResult;
    function Response(const Code: string): TImapResult;
    function Append(const MailboxBar, Flags, DateTimeStr,
      Message: string): TImapResult;
    function Authenticate(const Mechanism: string;
      Callback: TImapAuthMethod): TImapResult;
    function Capability: TImapResult;
    function Check: TImapResult;
    function CloseCmd: TImapResult;
    function CopyCmd(const MessageSet, NewMailbox: string): TImapResult;
    function CreateMailbox(const MailboxBar: string): TImapResult;
    function DeleteMailbox(const MailboxBar: string): TImapResult;
    function DeleteAcl(const MailboxBar, Who: string): TImapResult;
    function Enable(const CapabilityName: string): TImapResult;
    function Expunge: TImapResult;
    function Fetch(const MessageSet, MessageParts: string): TImapResult;
    function GetAcl(const MailboxBar: string): TImapResult;
    function GetAnnotation(const MailboxBar, Entry,
      Attribute: string): TImapResult;
    function GetQuota(const Root: string): TImapResult;
    function GetQuotaRoot(const MailboxBar: string): TImapResult;
    function ListCmd(const Directory, Pattern: string): TImapResult;
    function Login(const User, Password: string): TImapResult;
    function LoginCramMd5(const User, Password: string): TImapResult;
    function Logout: TImapResult;
    function Lsub(const Directory, Pattern: string): TImapResult;
    function MyRights(const MailboxBar: string): TImapResult;
    function NamespaceCmd: TImapResult;
    function Noop: TImapResult;
    function Partial(const MessageNum, MessagePart,
      StartLen, Length: string): TImapResult;
    function ProxyAuth(const User: string): TImapResult;
    function Rename(const OldMailbox, NewMailbox: string): TImapResult;
    function Search(const Charset: string;
      const Criteria: TStringArray): TImapResult;
    function Select(const MailboxBar: string = 'INBOX';
      Readonly: Boolean = False): TImapResult;
    function SetAcl(const MailboxBar, Who, What: string): TImapResult;
    function SetAnnotation(const Args: TStringArray): TImapResult;
    function SetQuota(const Root, Limits: string): TImapResult;
    function Sort(const SortCriteria, Charset: string;
      const SearchCriteria: TStringArray): TImapResult;
    function StartTls: TImapResult;
    function Status(const MailboxBar, Names: string): TImapResult;
    function Store(const MessageSet, Command,
      Flags: string): TImapResult;
    function Subscribe(const MailboxBar: string): TImapResult;
    function ThreadCmd(const Algorithm, Charset: string;
      const Criteria: TStringArray): TImapResult;
    function Uid(const Command: string;
      const Args: TStringArray): TImapResult;
    function Unsubscribe(const MailboxBar: string): TImapResult;
    function Unselect: TImapResult;
    function Xatom(const Name: string;
      const Args: TStringArray): TImapResult;
  end;

function ImapDataStr(const S: string): TImapData;
function ImapDataTuple(const Header, Literal: string): TImapData;
function ImapDataNone: TImapData;
function ImapDataList(const Items: TImapDataArray): TImapData;
function Int2AP(Num: Int64): string;
function ParseFlags(const Resp: string): TStringArray;
function Time2Internaldate(const DateTimeStr: string): string;
function Time2InternaldateParts(Y, Mo, D, H, Mi, S: Integer;
  OffsetSeconds: Integer): string;
function Internaldate2Tuple(const Resp: string;
  out Parts: TImapDateParts): Boolean;

implementation

uses
  StringX, Codecs, HashLib, Re;

function ImapDataStr(const S: string): TImapData;
begin
  Result.IsNone := False;
  Result.IsTuple := False;
  Result.IsList := False;
  Result.Text := S;
  Result.Literal := '';
  Result.SubList := nil;
end;

function ImapDataTuple(const Header, Literal: string): TImapData;
begin
  Result := ImapDataStr(Header);
  Result.IsTuple := True;
  Result.Literal := Literal;
end;

function ImapDataNone: TImapData;
begin
  Result := ImapDataStr('');
  Result.IsNone := True;
end;

function ImapDataList(const Items: TImapDataArray): TImapData;
begin
  Result := ImapDataStr('');
  Result.IsList := True;
  Result.SubList := Items;
end;

function StrToBytesI(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrI(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function ImapBytesRepr(const B: string): string;
var
  J, V: Integer;
  Q: Char;
  HasSq, HasDq: Boolean;
begin
  HasSq := False;
  HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then
      HasSq := True;
    if B[J] = '"' then
      HasDq := True;
  end;
  if HasSq and (not HasDq) then
    Q := '"'
  else
    Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then
      Result := Result + '\' + Q
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + Format('\x%02x', [V]);
  end;
  Result := Result + Q;
end;

function LowerAsciiI(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function UpperAsciiI(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'a') and (Result[I] <= 'z') then
      Result[I] := Chr(Ord(Result[I]) - 32);
end;

function TrimWsI(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9, #10, #13, #11, #12]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #10, #13, #11, #12]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function SplitWsI(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or
      (S[I] in [' ', #9, #10, #11, #12, #13]) then
    begin
      if Cur <> '' then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else
      Cur := Cur + S[I];
  end;
end;

function ParseIntI(const S: string; out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
begin
  Result := False;
  V := 0;
  T := TrimWsI(S);
  if T = '' then
    Exit;
  I := 1;
  Neg := False;
  if (T[1] = '+') or (T[1] = '-') then
  begin
    Neg := T[1] = '-';
    Inc(I);
  end;
  if I > System.Length(T) then
    Exit;
  Acc := 0;
  while I <= System.Length(T) do
  begin
    if T[I] = '_' then
    begin
      if (I = 1) or (I = System.Length(T)) then
        Exit;
      Inc(I);
      Continue;
    end;
    if (T[I] < '0') or (T[I] > '9') then
      Exit;
    Acc := Acc * 10 + UInt64(Ord(T[I]) - 48);
    Inc(I);
  end;
  if Neg then
    V := -Int64(Acc)
  else
    V := Int64(Acc);
  Result := True;
end;

procedure RaiseIntErrorI(const S: string);
begin
  raise EIMAP4ValueError.Create(Format(
    'invalid literal for int() with base 10: %s',
    [PythonReprStr(S)]));
end;

function Int2AP(Num: Int64): string;
var
  AP: string;
  N, M: Int64;
begin
  AP := 'ABCDEFGHIJKLMNOP';
  if Num < 0 then
    N := -Num
  else
    N := Num;
  Result := '';
  while N <> 0 do
  begin
    M := N mod 16;
    N := N div 16;
    Result := AP[M + 1] + Result;
  end;
end;

function ParseFlags(const Resp: string): TStringArray;
var
  Pat: TRePattern;
  Mo: TReMatch;
begin
  Result := nil;
  Pat := ReCompile('.*FLAGS \((?P<flags>[^\)]*)\)');
  Mo := Pat.Match(Resp);
  if Mo = nil then
    Exit;
  try
    Result := SplitWsI(Mo.Group('flags'));
  finally
    Mo.Free;
  end;
end;

function MonthNameI(Mon: Integer): string;
begin
  case Mon of
    1: Result := 'Jan';
    2: Result := 'Feb';
    3: Result := 'Mar';
    4: Result := 'Apr';
    5: Result := 'May';
    6: Result := 'Jun';
    7: Result := 'Jul';
    8: Result := 'Aug';
    9: Result := 'Sep';
    10: Result := 'Oct';
    11: Result := 'Nov';
    12: Result := 'Dec';
  else
    Result := '';
  end;
end;

function MonthNumberI(const Abbrev: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to 12 do
    if MonthNameI(I) = Abbrev then
      Exit(I);
end;

function Pad2I(V: Integer): string;
begin
  Result := Chr(48 + (V div 10) mod 10) +
    Chr(48 + V mod 10);
end;

function Pad4I(V: Integer): string;
begin
  Result := Chr(48 + (V div 1000) mod 10) +
    Chr(48 + (V div 100) mod 10) +
    Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;

function Time2Internaldate(const DateTimeStr: string): string;
begin
  if (System.Length(DateTimeStr) >= 2) and
    (DateTimeStr[1] = '"') and
    (DateTimeStr[System.Length(DateTimeStr)] = '"') then
    Result := DateTimeStr
  else
    raise EIMAP4ValueError.Create(
      'date_time not of a known type');
end;

function Time2InternaldateParts(Y, Mo, D, H, Mi, S: Integer;
  OffsetSeconds: Integer): string;
var
  Sign: string;
  A, HH, MM: Integer;
begin
  if OffsetSeconds < 0 then
  begin
    Sign := '-';
    A := -OffsetSeconds;
  end
  else
  begin
    Sign := '+';
    A := OffsetSeconds;
  end;
  HH := A div 3600;
  MM := (A mod 3600) div 60;
  Result := '"' + Pad2I(D) + '-' + MonthNameI(Mo) + '-' +
    Pad4I(Y) + ' ' + Pad2I(H) + ':' + Pad2I(Mi) + ':' +
    Pad2I(S) + ' ' + Sign + Pad2I(HH) + Pad2I(MM) + '"';
end;

function FloorDivI(A, B: Int64): Int64;
begin
  Result := A div B;
  if ((A mod B) <> 0) and
    ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

{ days_from_civil (Hinnant), epoch 1970-01-01. }
function DaysFromCivilI(Y, M, D: Integer): Int64;
var
  Yy, Era, Yoe, Mp, Doy, Doe: Int64;
begin
  Yy := Y;
  if M <= 2 then
    Dec(Yy);
  Era := FloorDivI(Yy, 400);
  Yoe := Yy - Era * 400;
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  Doy := (153 * Mp + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

type
  TTmRec = record
    Sec_: Longint;
    Min_: Longint;
    Hour_: Longint;
    Mday_: Longint;
    Mon_: Longint;
    Year_: Longint;
    Wday_: Longint;
    Yday_: Longint;
    Isdst_: Longint;
  end;
  PTmRec = ^TTmRec;

{ The C runtime's localtime, as CPython's time.localtime uses: libc on
  Unix, the MSVC runtime's 64-bit form on Windows (same struct tm). }
{$IFDEF WINDOWS}
function c_localtimeI(timer: PInt64): PTmRec;
  cdecl; external 'msvcrt.dll' name '_localtime64';
{$ELSE}
function c_localtimeI(timer: PInt64): PTmRec;
  cdecl; external 'c' name 'localtime';
{$ENDIF}

function Internaldate2Tuple(const Resp: string;
  out Parts: TImapDateParts): Boolean;
var
  Pat: TRePattern;
  Mo: TReMatch;
  Mon, Zone, ZoneH, ZoneM, Day, Year, Hour, MinN, Sec: Int64;
  Utc: Int64;
  Tm: PTmRec;
begin
  Result := False;
  FillChar(Parts, System.SizeOf(Parts), 0);
  Pat := ReCompile('.*INTERNALDATE "' +
    '(?P<day>[ 0123][0-9])-(?P<mon>[A-Z][a-z][a-z])-' +
    '(?P<year>[0-9][0-9][0-9][0-9])' +
    ' (?P<hour>[0-9][0-9]):(?P<min>[0-9][0-9]):' +
    '(?P<sec>[0-9][0-9])' +
    ' (?P<zonen>[-+])(?P<zoneh>[0-9][0-9])' +
    '(?P<zonem>[0-9][0-9])"');
  Mo := Pat.Match(Resp);
  if Mo = nil then
    Exit(False);
    try
      Mon := MonthNumberI(Mo.Group('mon'));
      if Mon = 0 then
        Exit(False);
      if not ParseIntI(Mo.Group('day'), Day) then
        Exit(False);
      if not ParseIntI(Mo.Group('year'), Year) then
        Exit(False);
      if not ParseIntI(Mo.Group('hour'), Hour) then
        Exit(False);
      if not ParseIntI(Mo.Group('min'), MinN) then
        Exit(False);
      if not ParseIntI(Mo.Group('sec'), Sec) then
        Exit(False);
      if not ParseIntI(Mo.Group('zoneh'), ZoneH) then
        Exit(False);
      if not ParseIntI(Mo.Group('zonem'), ZoneM) then
        Exit(False);
      Zone := (ZoneH * 60 + ZoneM) * 60;
      if Mo.Group('zonen') = '-' then
        Zone := -Zone;
      Utc := ((DaysFromCivilI(Integer(Year), Integer(Mon),
        Integer(Day)) * 24 + Hour) * 60 + MinN) * 60 + Sec -
        Zone;
      Tm := c_localtimeI(@Utc);
      if Tm = nil then
        Exit(False);
      Parts.Year := Integer(Tm^.Year_ + 1900);
      Parts.Month := Integer(Tm^.Mon_ + 1);
      Parts.Day := Integer(Tm^.Mday_);
      Parts.Hour := Integer(Tm^.Hour_);
      Parts.Minute := Integer(Tm^.Min_);
      Parts.Second := Integer(Tm^.Sec_);
      Parts.WeekDay := (Integer(Tm^.Wday_) + 6) mod 7;
      Parts.YearDay := Integer(Tm^.Yday_ + 1);
      Parts.IsDst := Integer(Tm^.Isdst_);
      Result := True;
    finally
      Mo.Free;
    end;
end;

function MapCRLFI(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= System.Length(S) do
  begin
    if S[I] = #13 then
    begin
      if (I < System.Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      Result := Result + #13#10;
    end
    else if S[I] = #10 then
      Result := Result + #13#10
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

{ ---- data repr helpers (Python str() of returned data) ---- }

function ImapDataItemRepr(const Item: TImapData): string;
var
  I: Integer;
begin
  if Item.IsNone then
    Exit('None');
  if Item.IsList then
  begin
    Result := '[';
    for I := 0 to High(Item.SubList) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + ImapDataItemRepr(Item.SubList[I]);
    end;
    Result := Result + ']';
    Exit;
  end;
  if Item.IsTuple then
    Result := '(' + ImapBytesRepr(Item.Text) + ', ' +
      ImapBytesRepr(Item.Literal) + ')'
  else
    Result := ImapBytesRepr(Item.Text);
end;

function ImapDataListRepr(const Data: TImapDataArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Data) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ImapDataItemRepr(Data[I]);
  end;
  Result := Result + ']';
end;

function ImapEncodeB64(const S: string): string;
var
  Enc: TByteArray;
  I: Integer;
begin
  Enc := CodecEncodeBytes(StrToBytesI(S), 'base64');
  Result := '';
  for I := 0 to High(Enc) do
    if Enc[I] <> 10 then
      Result := Result + Chr(Enc[I]);
end;

function ImapDecodeB64(const S: string): string;
var
  Clean: string;
  I: Integer;
  C: Char;
  Dec: TByteArray;
begin
  Result := '';
  if S = '' then
    Exit;
  Clean := '';
  for I := 1 to System.Length(S) do
  begin
    C := S[I];
    if ((C >= 'A') and (C <= 'Z')) or
      ((C >= 'a') and (C <= 'z')) or
      ((C >= '0') and (C <= '9')) or
      (C = '+') or (C = '/') or (C = '=') then
      Clean := Clean + C;
  end;
  try
    Dec := CodecDecodeToBytes(StrToBytesI(Clean),
      'base64', 'strict');
    Result := BytesToStrI(Dec);
  except
    Result := '';
  end;
end;

{ ---- construction / shutdown ---- }

function ContainsI(const A: TStringArray; const S: string): Boolean;
  forward;

constructor TIMAP4Client.Create(Stream: TStream;
  const TagPrefix: string = '');
var
  Res: TImapResult;
  LastCap: string;
  Ver: TStringArray;
  I: Integer;
  Found: Boolean;
  Cont: Boolean;
begin
  inherited Create;
  FStream := Stream;
  FBuf := nil;
  FHead := 0;
  FDebug := 0;
  FState := 'LOGOUT';
  FWelcome := '';
  if TagPrefix <> '' then
    FTagPre := TagPrefix
  else
  begin
    Randomize;
    FTagPre := Int2AP(4096 + Random(61440));
  end;
  FTagNum := 0;
  FProtocoVersion := '';
  FCapabilities := nil;
  FUtf8Enabled := False;
  FIsReadonly := False;
  FContinuation := '';
  FContinuationIsNone := True;
  FClosed := False;
  FUser := '';
  FPassword := '';
  FTagKeys := nil;
  FTagTyps := nil;
  FTagDatas := nil;
  FTagDone := nil;
  FUrKeys := nil;
  FUrData := nil;
  FLiteralKind := 0;
  FLiteralBytes := '';
  FAuthPending := False;
  FXKeys := nil;
  FXStates := nil;
  FWelcome := GetResponse(Cont);
  if UrContains('PREAUTH') then
    FState := 'AUTH'
  else if UrContains('OK') then
    FState := 'NONAUTH'
  else
    raise EIMAP4Error.Create(ImapBytesRepr(FWelcome));
  Res := Capability;
  if (System.Length(Res.Data) = 1) and Res.Data[0].IsNone then
    raise EIMAP4Error.Create(
      'no CAPABILITY response from server');
  LastCap := Res.Data[High(Res.Data)].Text;
  FCapabilities := SplitWsI(UpperAsciiI(LastCap));
  Ver := nil;
  SetLength(Ver, 2);
  Ver[0] := 'IMAP4REV1';
  Ver[1] := 'IMAP4';
  Found := False;
  for I := 0 to High(Ver) do
  begin
    if ContainsI(FCapabilities, Ver[I]) then
    begin
      FProtocoVersion := Ver[I];
      Found := True;
      Break;
    end;
  end;
  if not Found then
    raise EIMAP4Error.Create('server not IMAP4 compliant');
end;

function ContainsI(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
end;

destructor TIMAP4Client.Destroy;
begin
  Shutdown;
  inherited Destroy;
end;

procedure TIMAP4Client.Shutdown;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FStream <> nil then
  begin
    FStream.Free;
    FStream := nil;
  end;
  FBuf := nil;
  FHead := 0;
end;

procedure TIMAP4Client.SetDebuglevel(Level: Integer);
begin
  FDebug := Level;
end;

function TIMAP4Client.GetCapabilities: TStringArray;
begin
  Result := System.Copy(FCapabilities);
end;

{ ---- buffered stream I/O ---- }

function TIMAP4Client.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N, AvailNow: Integer;
begin
  Result := False;
  AvailNow := System.Length(FBuf) - FHead;
  if FHead > 0 then
  begin
    if AvailNow > 0 then
      Move(FBuf[FHead], FBuf[0], AvailNow);
    SetLength(FBuf, AvailNow);
    FHead := 0;
  end;
  SetLength(Tmp, 8192);
  try
    N := FStream.Read(Tmp[0], 8192);
  except
    N := 0;
  end;
  if N <= 0 then
    Exit;
  SetLength(FBuf, System.Length(FBuf) + N);
  Move(Tmp[0], FBuf[System.Length(FBuf) - N], N);
  Result := True;
end;

function TIMAP4Client.ReadRawBytes(MaxLen: Integer): string;
var
  Out: TByteArray;
  AvailNow, Take, I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := '';
  Out := nil;
  if MaxLen <= 0 then
    Exit('');
  while True do
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow = 0 then
      if not FillOnce then
        Break;
    AvailNow := System.Length(FBuf) - FHead;
    ScanEnd := System.Length(FBuf);
    if FHead + (MaxLen - System.Length(Out)) < ScanEnd then
      ScanEnd := FHead + (MaxLen - System.Length(Out));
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
    Take := I - FHead;
    if Take > 0 then
    begin
      SetLength(Out, System.Length(Out) + Take);
      Move(FBuf[FHead], Out[System.Length(Out) - Take], Take);
      Inc(FHead, Take);
    end;
    if Found then
      Break;
    if System.Length(Out) >= MaxLen then
      Break;
  end;
  Result := BytesToStrI(Out);
end;

function TIMAP4Client.ReadExact(Size: Integer): string;
var
  Out: TByteArray;
  Need, AvailNow, Take: Integer;
begin
  Result := '';
  Out := nil;
  if Size <= 0 then
    Exit('');
  while System.Length(Out) < Size do
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow = 0 then
      if not FillOnce then
        Break;
    AvailNow := System.Length(FBuf) - FHead;
    Need := Size - System.Length(Out);
    if AvailNow < Need then
      Take := AvailNow
    else
      Take := Need;
    if Take <= 0 then
      Break;
    SetLength(Out, System.Length(Out) + Take);
    Move(FBuf[FHead], Out[System.Length(Out) - Take], Take);
    Inc(FHead, Take);
  end;
  Result := BytesToStrI(Out);
end;

function TIMAP4Client.ReadLineRaw: string;
begin
  Result := ReadRawBytes(ImapMaxLine + 1);
  if System.Length(Result) > ImapMaxLine then
    raise EIMAP4Error.Create(Format(
      'got more than %d bytes', [ImapMaxLine]));
end;

procedure TIMAP4Client.WriteAllStr(const S: string);
var
  Data: TByteArray;
begin
  Data := StrToBytesI(S);
  if System.Length(Data) = 0 then
    Exit;
  try
    FStream.Write(Data[0], System.Length(Data));
  except
    on E: Exception do
      raise EIMAP4Abort.Create('socket error: ' + E.Message);
  end;
end;

function TIMAP4Client.GetLine: string;
var
  Line: string;
begin
  Line := ReadLineRaw;
  if Line = '' then
    raise EIMAP4Abort.Create('socket error: EOF');
  if (System.Length(Line) < 2) or
    (Copy(Line, System.Length(Line) - 1, 2) <> #13#10) then
    raise EIMAP4Abort.Create(
      'socket error: unterminated line: ' +
      ImapBytesRepr(Line));
  Result := Copy(Line, 1, System.Length(Line) - 2);
end;

{ ---- response pattern matching (Re unit) ---- }

function GroupHas(Mo: TReMatch; Idx: Integer): Boolean;
begin
  Result := (Mo <> nil) and (Mo.Start(Idx) >= 0);
end;

function TIMAP4Client.MatchContinuation(const S: string;
  out Data: string; out HasData: Boolean): Boolean;
var
  Mo: TReMatch;
begin
  Data := '';
  HasData := False;
  Mo := ReMatch('\+( (?P<data>.*))?', S);
  if Mo = nil then
    Exit(False);
  try
    HasData := GroupHas(Mo, 2);
    if HasData then
      Data := Mo.Group('data');
    Result := True;
  finally
    Mo.Free;
  end;
end;

function TIMAP4Client.MatchLiteral(const S: string;
  out Size: Int64): Boolean;
var
  Mo: TReMatch;
  Flags: Integer;
begin
  Size := 0;
  if FUtf8Enabled then
    Flags := RE_NOFLAG
  else
    Flags := RE_ASCII;
  Mo := ReMatch('.*{(?P<size>\d+)}$', S, Flags);
  if Mo = nil then
    Exit(False);
  try
    if not ParseIntI(Mo.Group('size'), Size) then
      RaiseIntErrorI(Mo.Group('size'));
    Result := True;
  finally
    Mo.Free;
  end;
end;

function TIMAP4Client.MatchResponseCode(const S: string;
  out Typ: string; out Data: string; out HasData: Boolean): Boolean;
var
  Mo: TReMatch;
begin
  Typ := '';
  Data := '';
  HasData := False;
  Mo := ReMatch('\[(?P<type>[A-Z-]+)( (?P<data>.*))?\]', S);
  if Mo = nil then
    Exit(False);
  try
    Typ := Mo.Group('type');
    HasData := GroupHas(Mo, 3);
    if HasData then
      Data := Mo.Group('data');
    Result := True;
  finally
    Mo.Free;
  end;
end;

function TIMAP4Client.MatchUntaggedResponse(const S: string;
  out Typ: string; out Data: string; out HasData: Boolean): Boolean;
var
  Mo: TReMatch;
begin
  Typ := '';
  Data := '';
  HasData := False;
  Mo := ReMatch('\* (?P<type>[A-Z-]+)( (?P<data>.*))?', S);
  if Mo = nil then
    Exit(False);
  try
    Typ := Mo.Group('type');
    HasData := GroupHas(Mo, 3);
    if HasData then
      Data := Mo.Group('data');
    Result := True;
  finally
    Mo.Free;
  end;
end;

function TIMAP4Client.MatchUntaggedStatus(const S: string;
  out Num: string; out Typ: string;
  out Data2: string; out HasData2: Boolean): Boolean;
var
  Mo: TReMatch;
  Flags: Integer;
begin
  Num := '';
  Typ := '';
  Data2 := '';
  HasData2 := False;
  if FUtf8Enabled then
    Flags := RE_NOFLAG
  else
    Flags := RE_ASCII;
  Mo := ReMatch('\* (?P<data>\d+) (?P<type>[A-Z-]+)' +
    '( (?P<data2>.*))?', S, Flags);
  if Mo = nil then
    Exit(False);
  try
    Num := Mo.Group('data');
    Typ := Mo.Group('type');
    HasData2 := GroupHas(Mo, 4);
    if HasData2 then
      Data2 := Mo.Group('data2');
    Result := True;
  finally
    Mo.Free;
  end;
end;

function TIMAP4Client.MatchTagged(const S: string;
  out Tag: string; out Typ: string; out Data: string): Boolean;
var
  Mo: TReMatch;
  Pat: string;
begin
  Tag := '';
  Typ := '';
  Data := '';
  Pat := '(?P<tag>' + FTagPre + '\d+) (?P<type>[A-Z]+) (?P<data>.*)';
  Mo := ReMatch(Pat, S, RE_ASCII);
  if Mo = nil then
    Exit(False);
  try
    Tag := Mo.Group('tag');
    Typ := Mo.Group('type');
    Data := Mo.Group('data');
    Result := True;
  finally
    Mo.Free;
  end;
end;

{ ---- tagged/untagged stores ---- }

function TIMAP4Client.TagIndex(const Tag: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FTagKeys) do
    if FTagKeys[I] = Tag then
      Exit(I);
end;

procedure TagDeleteAt(Cli: TIMAP4Client; Idx: Integer);
var
  I, N: Integer;
begin
  N := System.Length(Cli.FTagKeys);
  for I := Idx to N - 2 do
  begin
    Cli.FTagKeys[I] := Cli.FTagKeys[I + 1];
    Cli.FTagTyps[I] := Cli.FTagTyps[I + 1];
    Cli.FTagDatas[I] := Cli.FTagDatas[I + 1];
    Cli.FTagDone[I] := Cli.FTagDone[I + 1];
  end;
  SetLength(Cli.FTagKeys, N - 1);
  SetLength(Cli.FTagTyps, N - 1);
  SetLength(Cli.FTagDatas, N - 1);
  SetLength(Cli.FTagDone, N - 1);
end;

function TIMAP4Client.UrIndex(const Typ: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FUrKeys) do
    if FUrKeys[I] = Typ then
      Exit(I);
end;

procedure TIMAP4Client.UrAppend(const Typ: string;
  const Item: TImapData);
var
  Idx: Integer;
begin
  Idx := UrIndex(Typ);
  if Idx < 0 then
  begin
    Idx := System.Length(FUrKeys);
    SetLength(FUrKeys, Idx + 1);
    SetLength(FUrData, Idx + 1);
    FUrKeys[Idx] := Typ;
    FUrData[Idx] := nil;
  end;
  SetLength(FUrData[Idx], System.Length(FUrData[Idx]) + 1);
  FUrData[Idx][High(FUrData[Idx])] := Item;
end;

procedure TIMAP4Client.UrAppendStr(const Typ: string;
  const S: string);
begin
  UrAppend(Typ, ImapDataStr(S));
end;

procedure TIMAP4Client.UrDelete(const Typ: string);
var
  Idx, I, N: Integer;
begin
  Idx := UrIndex(Typ);
  if Idx < 0 then
    Exit;
  N := System.Length(FUrKeys);
  for I := Idx to N - 2 do
  begin
    FUrKeys[I] := FUrKeys[I + 1];
    FUrData[I] := FUrData[I + 1];
  end;
  SetLength(FUrKeys, N - 1);
  SetLength(FUrData, N - 1);
end;

function TIMAP4Client.UrContains(const Typ: string): Boolean;
begin
  Result := UrIndex(Typ) >= 0;
end;

function TIMAP4Client.UrPop(const Typ: string;
  out Data: TImapDataArray): Boolean;
var
  Idx: Integer;
begin
  Data := nil;
  Idx := UrIndex(Typ);
  if Idx < 0 then
    Exit(False);
  Data := FUrData[Idx];
  UrDelete(Typ);
  Result := True;
end;

function TIMAP4Client.UrGet(const Typ: string;
  out Data: TImapDataArray): Boolean;
var
  Idx: Integer;
begin
  Data := nil;
  Idx := UrIndex(Typ);
  if Idx < 0 then
    Exit(False);
  Data := FUrData[Idx];
  Result := True;
end;

procedure TIMAP4Client.CheckBye;
var
  Data: TImapDataArray;
  Last: TImapData;
begin
  if UrGet('BYE', Data) and (System.Length(Data) > 0) then
  begin
    Last := Data[High(Data)];
    raise EIMAP4Abort.Create(Last.Text);
  end;
end;

function TIMAP4Client.NewTag: string;
var
  Idx: Integer;
begin
  Result := FTagPre + IntToStr(FTagNum);
  Inc(FTagNum);
  Idx := System.Length(FTagKeys);
  SetLength(FTagKeys, Idx + 1);
  SetLength(FTagTyps, Idx + 1);
  SetLength(FTagDatas, Idx + 1);
  SetLength(FTagDone, Idx + 1);
  FTagKeys[Idx] := Result;
  FTagTyps[Idx] := '';
  FTagDatas[Idx] := nil;
  FTagDone[Idx] := False;
end;

{ ---- response processing ---- }

function TIMAP4Client.GetResponse(
  out IsContinuation: Boolean): string;
var
  Resp, Tag, Typ, Dat, Dat2, CodeTyp, CodeData, LitData,
    NumStr: string;
  Size: Int64;
  Idx: Integer;
  HasData, HasData2, HasCodeData, Matched: Boolean;
  Lit: TImapData;
begin
  IsContinuation := False;
  Resp := GetLine;
  Result := Resp;
  Dat2 := '';
  HasData2 := False;
  Matched := False;
  NumStr := '';
  if MatchTagged(Resp, Tag, Typ, Dat) then
  begin
    Idx := TagIndex(Tag);
    if Idx < 0 then
      raise EIMAP4Abort.Create(
        'unexpected tagged response: ' + ImapBytesRepr(Resp));
    FTagTyps[Idx] := Typ;
    FTagDatas[Idx] := nil;
    SetLength(FTagDatas[Idx], 1);
    FTagDatas[Idx][0] := ImapDataStr(Dat);
    FTagDone[Idx] := True;
  end
  else
  begin
    Dat := '';
    HasData := False;
    if MatchUntaggedResponse(Resp, Typ, Dat, HasData) then
      Matched := True
    else if MatchUntaggedStatus(Resp, NumStr, Typ,
      Dat2, HasData2) then
    begin
      Matched := True;
      Dat := NumStr;
      HasData := True;
    end;
    if not Matched then
    begin
      if MatchContinuation(Resp, Dat, HasData) then
      begin
        FContinuation := Dat;
        FContinuationIsNone := not HasData;
        IsContinuation := True;
        Exit('');
      end;
      raise EIMAP4Abort.Create(
        'unexpected response: ' + ImapBytesRepr(Resp));
    end;
    if not HasData then
      Dat := '';
    if Dat2 <> '' then
      Dat := Dat + ' ' + Dat2;
    while MatchLiteral(Dat, Size) do
    begin
      LitData := ReadExact(Integer(Size));
      Lit := ImapDataTuple(Dat, LitData);
      UrAppend(Typ, Lit);
      Dat := GetLine;
      HasData := True;
    end;
    UrAppendStr(Typ, Dat);
  end;
  if (Typ = 'OK') or (Typ = 'NO') or (Typ = 'BAD') then
  begin
    if MatchResponseCode(Dat, CodeTyp, CodeData, HasCodeData) then
    begin
      UrAppendStr(CodeTyp, CodeData);
      Typ := CodeTyp;
    end;
  end;
end;

function TIMAP4Client.GetTaggedResponse(const Tag: string;
  ExpectBye: Boolean; out Typ: string;
  out Data: TImapDataArray): Boolean;
var
  Idx: Integer;
  Cont: Boolean;
  ByeData: TImapDataArray;
begin
  Result := False;
  while True do
  begin
    Idx := TagIndex(Tag);
    if (Idx >= 0) and FTagDone[Idx] then
    begin
      Typ := FTagTyps[Idx];
      Data := FTagDatas[Idx];
      TagDeleteAt(Self, Idx);
      Exit(True);
    end;
    if ExpectBye then
    begin
      if UrPop('BYE', ByeData) then
      begin
        Typ := 'BYE';
        Data := ByeData;
        Exit(True);
      end;
    end;
    CheckBye;
    GetResponse(Cont);
  end;
end;

{ ---- command machinery ---- }

function TIMAP4Client.CommandStates(const Name: string;
  out States: TStringArray): Boolean;
var
  I: Integer;
begin
  States := nil;
  Result := True;
  case Name of
    'APPEND': States := SplitWsI('AUTH SELECTED');
    'AUTHENTICATE': States := SplitWsI('NONAUTH');
    'CAPABILITY': States := SplitWsI('NONAUTH AUTH SELECTED LOGOUT');
    'CHECK': States := SplitWsI('SELECTED');
    'CLOSE': States := SplitWsI('SELECTED');
    'COPY': States := SplitWsI('SELECTED');
    'CREATE': States := SplitWsI('AUTH SELECTED');
    'DELETE': States := SplitWsI('AUTH SELECTED');
    'DELETEACL': States := SplitWsI('AUTH SELECTED');
    'ENABLE': States := SplitWsI('AUTH');
    'EXAMINE': States := SplitWsI('AUTH SELECTED');
    'EXPUNGE': States := SplitWsI('SELECTED');
    'FETCH': States := SplitWsI('SELECTED');
    'GETACL': States := SplitWsI('AUTH SELECTED');
    'GETANNOTATION': States := SplitWsI('AUTH SELECTED');
    'GETQUOTA': States := SplitWsI('AUTH SELECTED');
    'GETQUOTAROOT': States := SplitWsI('AUTH SELECTED');
    'MYRIGHTS': States := SplitWsI('AUTH SELECTED');
    'LIST': States := SplitWsI('AUTH SELECTED');
    'LOGIN': States := SplitWsI('NONAUTH');
    'LOGOUT': States := SplitWsI('NONAUTH AUTH SELECTED LOGOUT');
    'LSUB': States := SplitWsI('AUTH SELECTED');
    'MOVE': States := SplitWsI('SELECTED');
    'NAMESPACE': States := SplitWsI('AUTH SELECTED');
    'NOOP': States := SplitWsI('NONAUTH AUTH SELECTED LOGOUT');
    'PARTIAL': States := SplitWsI('SELECTED');
    'PROXYAUTH': States := SplitWsI('AUTH');
    'RENAME': States := SplitWsI('AUTH SELECTED');
    'SEARCH': States := SplitWsI('SELECTED');
    'SELECT': States := SplitWsI('AUTH SELECTED');
    'SETACL': States := SplitWsI('AUTH SELECTED');
    'SETANNOTATION': States := SplitWsI('AUTH SELECTED');
    'SETQUOTA': States := SplitWsI('AUTH SELECTED');
    'SORT': States := SplitWsI('SELECTED');
    'STARTTLS': States := SplitWsI('NONAUTH');
    'STATUS': States := SplitWsI('AUTH SELECTED');
    'STORE': States := SplitWsI('SELECTED');
    'SUBSCRIBE': States := SplitWsI('AUTH SELECTED');
    'THREAD': States := SplitWsI('SELECTED');
    'UID': States := SplitWsI('SELECTED');
    'UNSUBSCRIBE': States := SplitWsI('AUTH SELECTED');
    'UNSELECT': States := SplitWsI('SELECTED');
  else
    Result := False;
  end;
  if Result then
    Exit;
  for I := 0 to High(FXKeys) do
    if FXKeys[I] = Name then
    begin
      States := FXStates[I];
      Exit(True);
    end;
end;

function TIMAP4Client.StateAllowed(const Name: string): Boolean;
var
  States: TStringArray;
  I: Integer;
begin
  Result := False;
  if not CommandStates(Name, States) then
    Exit;
  for I := 0 to High(States) do
    if States[I] = FState then
      Exit(True);
end;

function TIMAP4Client.IllegalStateMessage(
  const Name: string): string;
var
  States: TStringArray;
  I: Integer;
  Joined: string;
begin
  Joined := '';
  if CommandStates(Name, States) then
    for I := 0 to High(States) do
    begin
      if I > 0 then
        Joined := Joined + ', ';
      Joined := Joined + States[I];
    end;
  Result := Format(
    'command %s illegal in state %s, only allowed in states %s',
    [Name, FState, Joined]);
end;

function TIMAP4Client.Quote(const Arg: string): string;
var
  I: Integer;
begin
  Result := '"';
  for I := 1 to System.Length(Arg) do
  begin
    if Arg[I] = '\' then
      Result := Result + '\\'
    else if Arg[I] = '"' then
      Result := Result + '\"'
    else
      Result := Result + Arg[I];
  end;
  Result := Result + '"';
end;

procedure TIMAP4Client.ModeUtf8;
begin
  FUtf8Enabled := True;
end;

function TIMAP4Client.TaggedDone(const Tag: string): Boolean;
var
  Idx: Integer;
begin
  Idx := TagIndex(Tag);
  Result := (Idx >= 0) and FTagDone[Idx];
end;

function TIMAP4Client.DoCommand(const Name: string;
  const Args: TStringArray;
  const SkipMask: array of Boolean): string;
var
  Tag, Data, LitOut: string;
  I, Idx: Integer;
  LitKind: Integer;
  LitBytes: string;
  Cont: Boolean;
begin
  Result := '';
  if not StateAllowed(Name) then
  begin
    FLiteralKind := 0;
    FAuthPending := False;
    raise EIMAP4Error.Create(IllegalStateMessage(Name));
  end;
  UrDelete('OK');
  UrDelete('NO');
  UrDelete('BAD');
  if UrContains('READ-ONLY') and (not FIsReadonly) then
    raise EIMAP4ReadOnly.Create(
      'mailbox status changed to READ-ONLY');
  Tag := NewTag;
  Data := Tag + ' ' + Name;
  for I := 0 to High(Args) do
  begin
    if (I <= High(SkipMask)) and SkipMask[I] then
      Continue;
    Data := Data + ' ' + Args[I];
  end;
  LitKind := FLiteralKind;
  LitBytes := FLiteralBytes;
  FLiteralKind := 0;
  FAuthPending := False;
  if LitKind = 1 then
    Data := Data + Format(' {%d}', [System.Length(LitBytes)]);
  WriteAllStr(Data + ImapCRLF);
  Result := Tag;
  if LitKind = 0 then
    Exit;
  while True do
  begin
    repeat
      GetResponse(Cont);
    until Cont or Self.TaggedDone(Tag);
    if Self.TaggedDone(Tag) then
      Exit;
    if LitKind = 2 then
      AuthenticatorProcess(FContinuation, LitOut)
    else
      LitOut := LitBytes;
    WriteAllStr(LitOut);
    WriteAllStr(ImapCRLF);
    if LitKind <> 2 then
      Break;
  end;
end;

function TIMAP4Client.CommandComplete(const Name: string;
  const Tag: string): TImapResult;
var
  IsLogout: Boolean;
  Typ: string;
  Data: TImapDataArray;
begin
  IsLogout := Name = 'LOGOUT';
  if not IsLogout then
    CheckBye;
  try
    GetTaggedResponse(Tag, IsLogout, Typ, Data);
  except
    on E: EIMAP4Abort do
      raise EIMAP4Abort.Create(Format(
        'command: %s => %s', [Name, E.Message]));
    on E: EIMAP4Error do
      raise EIMAP4Error.Create(Format(
        'command: %s => %s', [Name, E.Message]));
  end;
  if not IsLogout then
    CheckBye;
  if Typ = 'BAD' then
    raise EIMAP4Error.Create(Format(
      '%s command error: %s %s',
      [Name, Typ, ImapDataListRepr(Data)]));
  Result.Typ := Typ;
  Result.Data := Data;
end;

function TIMAP4Client.SimpleCommand(const Name: string;
  const Args: TStringArray): TImapResult;
var
  Mask: array of Boolean;
begin
  Mask := nil;
  Result := SimpleCommandSkip(Name, Args, Mask);
end;

function TIMAP4Client.SimpleCommandSkip(const Name: string;
  const Args: TStringArray;
  const SkipMask: array of Boolean): TImapResult;
var
  Tag: string;
begin
  Tag := DoCommand(Name, Args, SkipMask);
  Result := CommandComplete(Name, Tag);
end;

function TIMAP4Client.UntaggedResponse(const Typ: string;
  const Dat: TImapDataArray;
  const Name: string): TImapResult;
var
  Popped: TImapDataArray;
begin
  Result.Typ := Typ;
  if Typ = 'NO' then
  begin
    Result.Data := Dat;
    Exit;
  end;
  if not UrPop(Name, Popped) then
  begin
    Result.Data := nil;
    SetLength(Result.Data, 1);
    Result.Data[0] := ImapDataNone;
    Exit;
  end;
  Result.Data := Popped;
end;

{ ---- authenticator ---- }

function TIMAP4Client.AuthenticatorEncode(
  const S: string): string;
begin
  Result := ImapEncodeB64(S);
end;

function TIMAP4Client.AuthenticatorDecode(
  const S: string): string;
begin
  Result := ImapDecodeB64(S);
end;

procedure TIMAP4Client.AuthenticatorProcess(const Data: string;
  out Result: string);
var
  Decoded, Resp: string;
  Abort: Boolean;
begin
  Decoded := AuthenticatorDecode(Data);
  Resp := '';
  Abort := True;
  if TMethod(FAuthCallback).Code <> nil then
    FAuthCallback(Decoded, Resp, Abort);
  if Abort then
    Result := '*'
  else
    Result := AuthenticatorEncode(Resp);
end;

procedure TIMAP4Client.CramMd5Auth(const Challenge: string;
  out Response: string; out Abort: Boolean);
var
  Digest: TByteArray;
  Hex: string;
  I: Integer;
  H: string;
begin
  Digest := HmacDigest(StrToBytesI(FPassword),
    StrToBytesI(Challenge), haMD5);
  H := '0123456789abcdef';
  Hex := '';
  for I := 0 to High(Digest) do
    Hex := Hex + H[(Digest[I] shr 4) + 1] + H[(Digest[I] and 15) + 1];
  Response := FUser + ' ' + Hex;
  Abort := False;
end;

{ ---- public commands ---- }

function A1(const a: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := a;
end;

function A2(const a, b: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := a;
  Result[1] := b;
end;

function A3(const a, b, c: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := a;
  Result[1] := b;
  Result[2] := c;
end;

function A4(const a, b, c, d: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := a;
  Result[1] := b;
  Result[2] := c;
  Result[3] := d;
end;

function CatArgs(const Head: TStringArray;
  const Tail: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(Head) + System.Length(Tail));
  for I := 0 to High(Head) do
    Result[I] := Head[I];
  for I := 0 to High(Tail) do
    Result[System.Length(Head) + I] := Tail[I];
end;

function WrapParensI(const S: string): string;
begin
  if (System.Length(S) > 0) and (S[1] = '(') and
    (S[System.Length(S)] = ')') then
    Result := S
  else
    Result := '(' + S + ')';
end;

function LastText(const Data: TImapDataArray): string;
begin
  if System.Length(Data) = 0 then
    Result := ''
  else
    Result := Data[High(Data)].Text;
end;

function ItemTruthy(const Item: TImapData): Boolean;
begin
  if Item.IsNone then
    Exit(False);
  if Item.IsTuple or Item.IsList then
    Exit(True);
  Result := Item.Text <> '';
end;

function TIMAP4Client.Recent: TImapResult;
var
  NoneData: TImapDataArray;
  R, N: TImapResult;
begin
  NoneData := nil;
  SetLength(NoneData, 1);
  NoneData[0] := ImapDataNone;
  R := UntaggedResponse('OK', NoneData, 'RECENT');
  if (System.Length(R.Data) > 0) and
    ItemTruthy(R.Data[High(R.Data)]) then
    Exit(R);
  N := Noop;
  Result := UntaggedResponse(N.Typ, N.Data, 'RECENT');
end;

function TIMAP4Client.Response(const Code: string): TImapResult;
var
  NoneData: TImapDataArray;
begin
  NoneData := nil;
  SetLength(NoneData, 1);
  NoneData[0] := ImapDataNone;
  Result := UntaggedResponse(Code, NoneData,
    UpperAsciiI(Code));
end;

function TIMAP4Client.Append(const MailboxBar, Flags,
  DateTimeStr, Message: string): TImapResult;
var
  MB, FlagsPart, DatePart, Literal: string;
  Args: TStringArray;
  N: Integer;
begin
  if MailboxBar = '' then
    MB := 'INBOX'
  else
    MB := MailboxBar;
  if Flags <> '' then
    FlagsPart := WrapParensI(Flags)
  else
    FlagsPart := '';
  if DateTimeStr <> '' then
    DatePart := Time2Internaldate(DateTimeStr)
  else
    DatePart := '';
  Literal := MapCRLFI(Message);
  if FUtf8Enabled then
    Literal := 'UTF8 (' + Literal + ')';
  FLiteralKind := 1;
  FLiteralBytes := Literal;
  Args := nil;
  N := 0;
  SetLength(Args, 3);
  Args[N] := MB;
  Inc(N);
  if FlagsPart <> '' then
  begin
    Args[N] := FlagsPart;
    Inc(N);
  end;
  if DatePart <> '' then
  begin
    Args[N] := DatePart;
    Inc(N);
  end;
  SetLength(Args, N);
  Result := SimpleCommand('APPEND', Args);
end;

function TIMAP4Client.Authenticate(const Mechanism: string;
  Callback: TImapAuthMethod): TImapResult;
var
  Mech: string;
  Res: TImapResult;
begin
  Mech := UpperAsciiI(Mechanism);
  FAuthCallback := Callback;
  FLiteralKind := 2;
  FAuthPending := True;
  Res := SimpleCommand('AUTHENTICATE', A1(Mech));
  if Res.Typ <> 'OK' then
    raise EIMAP4Error.Create(LastText(Res.Data));
  FState := 'AUTH';
  Result := Res;
end;

function TIMAP4Client.Capability: TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('CAPABILITY', nil);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'CAPABILITY');
end;

function TIMAP4Client.Check: TImapResult;
begin
  Result := SimpleCommand('CHECK', nil);
end;

function TIMAP4Client.CloseCmd: TImapResult;
begin
  try
    Result := SimpleCommand('CLOSE', nil);
  finally
    FState := 'AUTH';
  end;
end;

function TIMAP4Client.CopyCmd(const MessageSet,
  NewMailbox: string): TImapResult;
begin
  Result := SimpleCommand('COPY',
    A2(MessageSet, NewMailbox));
end;

function TIMAP4Client.CreateMailbox(
  const MailboxBar: string): TImapResult;
begin
  Result := SimpleCommand('CREATE', A1(MailboxBar));
end;

function TIMAP4Client.DeleteMailbox(
  const MailboxBar: string): TImapResult;
begin
  Result := SimpleCommand('DELETE', A1(MailboxBar));
end;

function TIMAP4Client.DeleteAcl(const MailboxBar,
  Who: string): TImapResult;
begin
  Result := SimpleCommand('DELETEACL',
    A2(MailboxBar, Who));
end;

function TIMAP4Client.Enable(
  const CapabilityName: string): TImapResult;
var
  Res: TImapResult;
begin
  if not ContainsI(FCapabilities, 'ENABLE') then
    raise EIMAP4Error.Create('Server does not support ENABLE');
  Res := SimpleCommand('ENABLE', A1(CapabilityName));
  if (Res.Typ = 'OK') and
    (Pos('UTF8=ACCEPT', UpperAsciiI(CapabilityName)) > 0) then
    ModeUtf8;
  Result := Res;
end;

function TIMAP4Client.Expunge: TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('EXPUNGE', nil);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'EXPUNGE');
end;

function TIMAP4Client.Fetch(const MessageSet,
  MessageParts: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('FETCH',
    A2(MessageSet, MessageParts));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'FETCH');
end;

function TIMAP4Client.GetAcl(
  const MailboxBar: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('GETACL', A1(MailboxBar));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'ACL');
end;

function TIMAP4Client.GetAnnotation(const MailboxBar, Entry,
  Attribute: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('GETANNOTATION',
    A3(MailboxBar, Entry, Attribute));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'ANNOTATION');
end;

function TIMAP4Client.GetQuota(const Root: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('GETQUOTA', A1(Root));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'QUOTA');
end;

function TIMAP4Client.GetQuotaRoot(
  const MailboxBar: string): TImapResult;
var
  Res, Quota, RootRes, Out: TImapResult;
  Outer: TImapDataArray;
begin
  Res := SimpleCommand('GETQUOTAROOT', A1(MailboxBar));
  Quota := UntaggedResponse(Res.Typ, Res.Data, 'QUOTA');
  RootRes := UntaggedResponse(Quota.Typ, Res.Data, 'QUOTAROOT');
  Out.Typ := RootRes.Typ;
  Outer := nil;
  SetLength(Outer, 2);
  Outer[0] := ImapDataList(RootRes.Data);
  Outer[1] := ImapDataList(Quota.Data);
  Out.Data := Outer;
  Result := Out;
end;

function TIMAP4Client.ListCmd(const Directory,
  Pattern: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('LIST', A2(Directory, Pattern));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'LIST');
end;

function TIMAP4Client.Login(const User,
  Password: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('LOGIN',
    A2(User, Quote(Password)));
  if Res.Typ <> 'OK' then
    raise EIMAP4Error.Create(
      ImapDataItemRepr(Res.Data[High(Res.Data)]));
  FState := 'AUTH';
  Result := Res;
end;

function TIMAP4Client.LoginCramMd5(const User,
  Password: string): TImapResult;
begin
  FUser := User;
  FPassword := Password;
  Result := Authenticate('CRAM-MD5', @Self.CramMd5Auth);
end;

function TIMAP4Client.Logout: TImapResult;
var
  Res: TImapResult;
begin
  FState := 'LOGOUT';
  Res := SimpleCommand('LOGOUT', nil);
  Shutdown;
  Result := Res;
end;

function TIMAP4Client.Lsub(const Directory,
  Pattern: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('LSUB', A2(Directory, Pattern));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'LSUB');
end;

function TIMAP4Client.MyRights(
  const MailboxBar: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('MYRIGHTS', A1(MailboxBar));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'MYRIGHTS');
end;

function TIMAP4Client.NamespaceCmd: TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('NAMESPACE', nil);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'NAMESPACE');
end;

function TIMAP4Client.Noop: TImapResult;
begin
  Result := SimpleCommand('NOOP', nil);
end;

function TIMAP4Client.Partial(const MessageNum, MessagePart,
  StartLen, Length: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('PARTIAL',
    A4(MessageNum, MessagePart, StartLen, Length));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'FETCH');
end;

function TIMAP4Client.ProxyAuth(const User: string): TImapResult;
begin
  Result := SimpleCommand('PROXYAUTH', A1(User));
end;

function TIMAP4Client.Rename(const OldMailbox,
  NewMailbox: string): TImapResult;
begin
  Result := SimpleCommand('RENAME',
    A2(OldMailbox, NewMailbox));
end;

function TIMAP4Client.Search(const Charset: string;
  const Criteria: TStringArray): TImapResult;
var
  Args: TStringArray;
  Res: TImapResult;
begin
  if Charset <> '' then
  begin
    if FUtf8Enabled then
      raise EIMAP4Error.Create(
        'Non-None charset not valid in UTF8 mode');
    Args := CatArgs(A2('CHARSET', Charset), Criteria);
  end
  else
    Args := Criteria;
  Res := SimpleCommand('SEARCH', Args);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'SEARCH');
end;

function TIMAP4Client.Select(const MailboxBar: string = 'INBOX';
  Readonly: Boolean = False): TImapResult;
var
  Name: string;
  Res: TImapResult;
  ExistsData: TImapDataArray;
begin
  FUrKeys := nil;
  FUrData := nil;
  FIsReadonly := Readonly;
  if Readonly then
    Name := 'EXAMINE'
  else
    Name := 'SELECT';
  Res := SimpleCommand(Name, A1(MailboxBar));
  if Res.Typ <> 'OK' then
  begin
    FState := 'AUTH';
    Exit(Res);
  end;
  FState := 'SELECTED';
  if UrContains('READ-ONLY') and (not Readonly) then
    raise EIMAP4ReadOnly.Create(
      MailboxBar + ' is not writable');
  Result.Typ := Res.Typ;
  if UrGet('EXISTS', ExistsData) then
    Result.Data := ExistsData
  else
  begin
    Result.Data := nil;
    SetLength(Result.Data, 1);
    Result.Data[0] := ImapDataNone;
  end;
end;

function TIMAP4Client.SetAcl(const MailboxBar, Who,
  What: string): TImapResult;
begin
  Result := SimpleCommand('SETACL',
    A3(MailboxBar, Who, What));
end;

function TIMAP4Client.SetAnnotation(
  const Args: TStringArray): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('SETANNOTATION', Args);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'ANNOTATION');
end;

function TIMAP4Client.SetQuota(const Root,
  Limits: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('SETQUOTA', A2(Root, Limits));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'QUOTA');
end;

function TIMAP4Client.Sort(const SortCriteria, Charset: string;
  const SearchCriteria: TStringArray): TImapResult;
var
  Wrapped: string;
  Args: TStringArray;
  Res: TImapResult;
begin
  if System.Length(SortCriteria) > 0 then
    Wrapped := WrapParensI(SortCriteria)
  else
    Wrapped := SortCriteria;
  Args := CatArgs(A2(Wrapped, Charset), SearchCriteria);
  Res := SimpleCommand('SORT', Args);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'SORT');
end;

function TIMAP4Client.StartTls: TImapResult;
begin
  Result.Typ := '';
  Result.Data := nil;
  raise EIMAP4Error.Create('SSL support missing');
end;

function TIMAP4Client.Status(const MailboxBar,
  Names: string): TImapResult;
var
  Res: TImapResult;
begin
  Res := SimpleCommand('STATUS',
    A2(MailboxBar, Names));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'STATUS');
end;

function TIMAP4Client.Store(const MessageSet, Command,
  Flags: string): TImapResult;
var
  Wrapped: string;
  Res: TImapResult;
begin
  if System.Length(Flags) > 0 then
    Wrapped := WrapParensI(Flags)
  else
    Wrapped := Flags;
  Res := SimpleCommand('STORE',
    A3(MessageSet, Command, Wrapped));
  Result := UntaggedResponse(Res.Typ, Res.Data, 'FETCH');
end;

function TIMAP4Client.Subscribe(
  const MailboxBar: string): TImapResult;
begin
  Result := SimpleCommand('SUBSCRIBE', A1(MailboxBar));
end;

function TIMAP4Client.ThreadCmd(const Algorithm,
  Charset: string;
  const Criteria: TStringArray): TImapResult;
var
  Args: TStringArray;
  Res: TImapResult;
begin
  Args := CatArgs(A2(Algorithm, Charset), Criteria);
  Res := SimpleCommand('THREAD', Args);
  Result := UntaggedResponse(Res.Typ, Res.Data, 'THREAD');
end;

function TIMAP4Client.Uid(const Command: string;
  const Args: TStringArray): TImapResult;
var
  Cmd, Name: string;
  States: TStringArray;
  AllArgs: TStringArray;
  Res: TImapResult;
begin
  Cmd := UpperAsciiI(Command);
  if not CommandStates(Cmd, States) then
    raise EIMAP4Error.Create(
      'Unknown IMAP4 UID command: ' + Cmd);
  if not ContainsI(States, FState) then
    raise EIMAP4Error.Create(IllegalStateMessage(Cmd));
  AllArgs := CatArgs(A1(Cmd), Args);
  Res := SimpleCommand('UID', AllArgs);
  Name := 'FETCH';
  if (Cmd = 'SEARCH') or (Cmd = 'SORT') or
    (Cmd = 'THREAD') then
    Name := Cmd;
  Result := UntaggedResponse(Res.Typ, Res.Data, Name);
end;

function TIMAP4Client.Unsubscribe(
  const MailboxBar: string): TImapResult;
begin
  Result := SimpleCommand('UNSUBSCRIBE', A1(MailboxBar));
end;

function TIMAP4Client.Unselect: TImapResult;
begin
  try
    Result := SimpleCommand('UNSELECT', nil);
  finally
    FState := 'AUTH';
  end;
end;

function TIMAP4Client.Xatom(const Name: string;
  const Args: TStringArray): TImapResult;
var
  N: string;
  States: TStringArray;
  Idx: Integer;
begin
  N := UpperAsciiI(Name);
  if not CommandStates(N, States) then
  begin
    Idx := System.Length(FXKeys);
    SetLength(FXKeys, Idx + 1);
    SetLength(FXStates, Idx + 1);
    FXKeys[Idx] := N;
    FXStates[Idx] := nil;
    SetLength(FXStates[Idx], 1);
    FXStates[Idx][0] := FState;
  end;
  Result := SimpleCommand(N, Args);
end;

end.
