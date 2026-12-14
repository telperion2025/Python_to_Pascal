unit Wsgiref;

{ Wsgiref - Pascal port of CPython 3.12 Lib/wsgiref
  (headers.py, util.py, handlers.py, simple_server.py)
  scoped subset over injected TStream objects.

  Deviations:
  - Environ dicts become TWsgiEnviron (ordered key/value
    entries with typed string/int/tuple/stream values);
    environ['wsgi.file_wrapper'] is stored as the int
    marker 1 when enabled (CPython stores the class).
  - wsgiref.validate is ported as TWsgiValidator over
    the same environ/result model (iterator close
    checking and lazy per-item iteration checks are
    eager adaptations; environ type checks collapse
    to kind checks). WSGIServer/make_server (socket
    listening)
    and CGIHandler/IISCGIHandler (process stdio) are not
    ported; ServerHandler is modelled by TWsgiHandler
    with LogRequest callback, OriginServer and a
    settable ServerSoftware string (the CPython
    'WSGIServer/0.2 CPython/<version>' default is not
    synthesised).
  - start_response exc_info carries only a boolean:
    exception identity/traceback objects are not
    preserved (exc_info with headers already sent
    raises RuntimeError like CPython's bare raise).
    log_exception writes a one-line summary instead of
    a full traceback.
  - Header control-character validation always runs
    (CPython only under __debug__); Python -O behaviour
    differs invisibly here.
  - Date header uses TWsgiHandler.ClockNow when set to a
    nonzero epoch (tests pin it; CPython uses time.time()).
  - Pascal-ergonomic additions (no protocol logic):
    environ accessors, header pair constructors. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EWsgiError = class(Exception);
  EWsgiValueError = class(Exception);
  EWsgiAssertError = class(Exception);
  EWsgiKeyError = class(Exception);
  EWsgiRuntimeError = class(Exception);
  EWsgiTypeError = class(Exception);

const
  WsgirefServerVersion = 'WSGIServer/0.2';

type
  TWsgiHeaderPair = record
    Name: string;
    Value: string;
  end;
  TWsgiHeaderPairs = array of TWsgiHeaderPair;

  TWsgiEnvKind = (ewStr, ewInt, ewTuple2, ewStream, ewBool);

  TWsgiEnvEntry = record
    Key: string;
    Kind: TWsgiEnvKind;
    S: string;
    I: Int64;
    I2: Int64;
    Stream: TStream;
    OwnStream: Boolean;
  end;

  TWsgiEnviron = class
  private
    FEntries: array of TWsgiEnvEntry;
    function IndexOf(const Key: string): Integer;
    function EnsureEntry(const Key: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Count: Integer;
    function KeyAt(Idx: Integer): string;
    function KindAt(Idx: Integer): TWsgiEnvKind;
    function StrAt(Idx: Integer): string;
    function Contains(const Key: string): Boolean;
    function GetStr(const Key: string; out V: string): Boolean;
    function GetStrDef(const Key, Def: string): string;
    function GetRequiredStr(const Key: string): string;
    function GetInt(const Key: string; out V: Int64): Boolean;
    function GetStream(const Key: string): TStream;
    procedure SetStr(const Key, V: string);
    procedure SetInt(const Key: string; V: Int64);
    procedure SetBool(const Key: string; V: Boolean);
    procedure SetTuple2(const Key: string; A, B: Int64);
    procedure SetStream(const Key: string; Stream: TStream;
      Own: Boolean);
    procedure SetDefaultStr(const Key, V: string);
    procedure DeleteKey(const Key: string);
    function CopyEnviron: TWsgiEnviron;
    procedure UpdateFrom(const Other: TWsgiEnviron);
    function EntryRepr(const Key: string): string;
  end;

  THeaders = class
  private
    FNames: TStringArray;
    FValues: TStringArray;
    procedure AppendConverted(const Name, Value: string);
    procedure CheckName(const S: string);
    procedure CheckValue(const S: string);
  public
    constructor Create;
    constructor CreateFromPairs(const Pairs: TWsgiHeaderPairs);
    function Count: Integer;
    function NameAt(Idx: Integer): string;
    function ValueAt(Idx: Integer): string;
    function Contains(const Name: string): Boolean;
    function GetFirst(const Name: string;
      out V: string): Boolean;
    function GetOrDefault(const Name,
      Def: string): string;
    function GetAll(const Name: string): TStringArray;
    function Keys: TStringArray;
    function Values: TStringArray;
    procedure SetItem(const Name, Value: string);
    procedure DelItem(const Name: string);
    function SetDefault(const Name, Value: string): string;
    procedure AddHeader(const Name, Value: string;
      HasValue: Boolean;
      const ParamNames, ParamValues: TStringArray;
      const ParamHasValues: array of Boolean);
    function Repr: string;
    function AsString: string;
    function ToPairs: TWsgiHeaderPairs;
  end;

  TFileWrapper = class
  private
    FStream: TStream;
    FBlksize: Integer;
  public
    constructor Create(Stream: TStream; Blksize: Integer = 8192);
    function NextChunk(out Data: string): Boolean;
    procedure Close;
  end;

function WsgiHeaderPair(const Name, Value: string): TWsgiHeaderPair;
function FormatDateTimeWsgi(Timestamp: Int64): string;
function IsHopByHop(const HeaderName: string): Boolean;
function GuessScheme(Env: TWsgiEnviron): string;
function ApplicationUri(Env: TWsgiEnviron): string;
function RequestUri(Env: TWsgiEnviron;
  IncludeQuery: Boolean = True): string;
function ShiftPathInfo(Env: TWsgiEnviron;
  out Name: string): Boolean;

procedure SetupTestingDefaults(Env: TWsgiEnviron);
function ReadEnviron: TWsgiEnviron;
function PosixNormPath(const Path: string): string;
function QuoteLatin1(const S: string;
  const Safe: string): string;
function UnquoteLatin1(const S: string): string;

type
  TWsgiWriteMethod = procedure(const Data: string) of object;
  TWsgiStartResponseMethod = function(const Status: string;
    const Headers: TWsgiHeaderPairs;
    HasExcInfo: Boolean): TWsgiWriteMethod of object;

  TWsgiResult = record
    KindFile: Boolean;
    Lines: TStringArray;
    FileWrap: TFileWrapper;
    NoContentLength: Boolean;
  end;

  TWsgiAppMethod = procedure(Env: TWsgiEnviron;
    StartResponse: TWsgiStartResponseMethod;
    out Result: TWsgiResult) of object;

  TWsgiLogRequestMethod = procedure(const Code: string;
    BytesSent: Int64) of object;

  TWsgiHandler = class
  private
    FStdin: TStream;
    FStdout: TStream;
    FStderr: TStream;
    FBaseEnv: TWsgiEnviron;
    FOsEnv: TWsgiEnviron;
    FEnviron: TWsgiEnviron;
    FMultithread: Boolean;
    FMultiprocess: Boolean;
    FRunOnce: Boolean;
    FOriginServer: Boolean;
    FHttpVersion: string;
    FServerSoftware: string;
    FFileWrapperEnabled: Boolean;
    FStatus: string;
    FHeaders: THeaders;
    FHeadersSent: Boolean;
    FBytesSent: Int64;
    FResult: TWsgiResult;
    FResultSet: Boolean;
    FErrorStatus: string;
    FErrorBody: string;
    FErrorHeaders: TWsgiHeaderPairs;
    FClockNow: Int64;
    FTracebackLimit: Int64;
    FLogRequest: TWsgiLogRequestMethod;
    procedure SetOsEnviron(V: TWsgiEnviron);
    function ResultIsFile: Boolean;
    function SendFile: Boolean;
    procedure SetContentLength;
    procedure CleanupHeaders;
    procedure SendPreamble;
    procedure SendHeaders;
    procedure FinishContent;
    function ClientIsModern: Boolean;
    function GetScheme: string;
    procedure AddCgiVars;
    procedure RawWrite(const Data: string);
    function ErrorOutput: TWsgiResult;
    procedure LogException(E: Exception);
    procedure HandleError(E: Exception);
    procedure ValidateStatus(const Status: string);
  public
    constructor Create(Stdin, StdoutStream, Stderr: TStream;
      BaseEnv: TWsgiEnviron;
      Multithread: Boolean = True;
      Multiprocess: Boolean = False;
      OriginServer: Boolean = True);
    destructor Destroy; override;
    property OriginServer: Boolean
      read FOriginServer write FOriginServer;
    property HttpVersion: string
      read FHttpVersion write FHttpVersion;
    property ServerSoftware: string
      read FServerSoftware write FServerSoftware;
    property WsgiMultithread: Boolean
      read FMultithread write FMultithread;
    property WsgiMultiprocess: Boolean
      read FMultiprocess write FMultiprocess;
    property WsgiRunOnce: Boolean
      read FRunOnce write FRunOnce;
    property FileWrapperEnabled: Boolean
      read FFileWrapperEnabled write FFileWrapperEnabled;
    property ErrorStatus: string
      read FErrorStatus write FErrorStatus;
    property ErrorBody: string
      read FErrorBody write FErrorBody;
    property ErrorHeaders: TWsgiHeaderPairs
      read FErrorHeaders write FErrorHeaders;
    property ClockNow: Int64 read FClockNow write FClockNow;
    property TracebackLimit: Int64
      read FTracebackLimit write FTracebackLimit;
    property LogRequest: TWsgiLogRequestMethod
      read FLogRequest write FLogRequest;
    property OsEnviron: TWsgiEnviron
      read FOsEnv write SetOsEnviron;
    property StatusText: string read FStatus;
    property HeadersSent: Boolean read FHeadersSent;
    property BytesSent: Int64 read FBytesSent;
    property CurrentEnviron: TWsgiEnviron read FEnviron;
    procedure Run(App: TWsgiAppMethod);
    procedure SetupEnviron;
    function StartResponse(const Status: string;
      const Headers: TWsgiHeaderPairs;
      HasExcInfo: Boolean): TWsgiWriteMethod;
    procedure WriteData(const Data: string);
    procedure FinishResponse;
    procedure Close;
  end;

procedure DemoApp(Env: TWsgiEnviron;
  StartResponse: TWsgiStartResponseMethod;
  out Result: TWsgiResult);
function GetEnvironForRequest(BaseEnv: TWsgiEnviron;
  const ServerVersion, Protocol, Method, RawPath,
  ClientAddr, RemoteHost: string;
  const HeaderPairs: TWsgiHeaderPairs): TWsgiEnviron;
function WsgiServerSoftwareDefault: string;

{ ---- wsgiref.validate subset (spliced into Wsgiref) ---- }

type
  TInputWrapper = class(TStream)
  private
    FInner: TStream;
  public
    constructor CreateInner(Inner: TStream);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function Readline(MaxSize: Integer = -1): string;
    function Readlines(MaxSize: Integer = -1): TStringArray;
    procedure CloseIt;
  end;

  TErrorWrapper = class(TStream)
  private
    FInner: TStream;
  public
    constructor CreateInner(Inner: TStream);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    procedure WriteString(const S: string);
    procedure FlushIt;
    procedure CloseIt;
  end;

  TWsgiValidator = class
  private
    FInnerApp: TWsgiAppMethod;
    FWarnings: TStringArray;
    FRealSR: TWsgiStartResponseMethod;
    FRealWrite: TWsgiWriteMethod;
    FSRStarted: Boolean;
    procedure AddWarning(const Msg: string);
    function StartResponseWrapper(const Status: string;
      const Headers: TWsgiHeaderPairs;
      HasExcInfo: Boolean): TWsgiWriteMethod;
    procedure WriteChecked(const Data: string);
  public
    constructor CreateValidator(App: TWsgiAppMethod);
    property WarningsList: TStringArray read FWarnings;
    procedure LintApp(Env: TWsgiEnviron;
      StartResponse: TWsgiStartResponseMethod;
      out Result: TWsgiResult);
  end;

function WsgiCheckStringType(const Value,
  Title: string): string;
procedure WsgiCheckEnviron(Env: TWsgiEnviron;
  var Warnings: TStringArray);
procedure WsgiCheckStatus(const Status: string;
  var Warnings: TStringArray);
procedure WsgiCheckHeaders(const Headers: TWsgiHeaderPairs);
procedure WsgiCheckContentType(const Status: string;
  const Headers: TWsgiHeaderPairs);

implementation

uses
  StringX, DateUtils;

{ ---- small helpers ---- }

function LowerAsciiW(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function UpperAsciiW(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'a') and (Result[I] <= 'z') then
      Result[I] := Chr(Ord(Result[I]) - 32);
end;

function StrToBytesW(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrW(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function WsgiBytesRepr(const B: string): string;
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

function TrimWsW(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9, #10, #11, #12, #13]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #10, #11, #12, #13]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function SplitCharW(const S: string; Sep: Char): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + S[I];
  end;
end;

function JoinCharW(const A: TStringArray; Sep: Char): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function Pad2W(V: Int64): string;
begin
  Result := Chr(48 + (V div 10) mod 10) +
    Chr(48 + V mod 10);
end;

function Pad4W(V: Int64): string;
begin
  Result := Chr(48 + (V div 1000) mod 10) +
    Chr(48 + (V div 100) mod 10) +
    Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;

function FloorDivW(A, B: Int64): Int64;
begin
  Result := A div B;
  if ((A mod B) <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

procedure CivilFromDaysW(Z: Int64;
  out Y, M, D: Integer);
var
  Era, Doe, Yoe, Yy, Doy, Mp: Int64;
begin
  Z := Z + 719468;
  Era := FloorDivW(Z, 146097);
  Doe := Z - Era * 146097;
  Yoe := (Doe - Doe div 1460 + Doe div 36524 -
    Doe div 146096) div 365;
  Yy := Yoe + Era * 400;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  Mp := (5 * Doy + 2) div 153;
  D := Integer(Doy - (153 * Mp + 2) div 5 + 1);
  if Mp < 10 then
    M := Integer(Mp + 3)
  else
    M := Integer(Mp - 9);
  if M <= 2 then
    Inc(Yy);
  Y := Integer(Yy);
end;

function FormatDateTimeWsgi(Timestamp: Int64): string;
const
  WdNames: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MoNames: array[1..12] of string =
    ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
     'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
var
  Days, Rem, Y, Mo, D, HH, MM, SS, Wd: Int64;
  Yi, Moi, Di: Integer;
begin
  Days := FloorDivW(Timestamp, 86400);
  Rem := Timestamp - Days * 86400;
  HH := Rem div 3600;
  MM := (Rem mod 3600) div 60;
  SS := Rem mod 60;
  Wd := ((Days + 3) mod 7 + 7) mod 7;
  CivilFromDaysW(Days, Yi, Moi, Di);
  Y := Yi;
  Mo := Moi;
  D := Di;
  Result := WdNames[Wd] + ', ' + Pad2W(D) + ' ' +
    MoNames[Mo] + ' ' + Pad4W(Y) + ' ' + Pad2W(HH) + ':' +
    Pad2W(MM) + ':' + Pad2W(SS) + ' GMT';
end;

function QuoteLatin1(const S: string;
  const Safe: string): string;
const
  HexD: string = '0123456789ABCDEF';
var
  I, V: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to System.Length(S) do
  begin
    C := S[I];
    V := Byte(C);
    if ((C >= 'A') and (C <= 'Z')) or
      ((C >= 'a') and (C <= 'z')) or
      ((C >= '0') and (C <= '9')) or
      (C = '_') or (C = '.') or (C = '-') or (C = '~') or
      (Pos(C, Safe) > 0) then
      Result := Result + C
    else
      Result := Result + '%' + HexD[(V shr 4) + 1] +
        HexD[(V and 15) + 1];
  end;
end;

function HexValW(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - 48
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - 55
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - 87
  else
    Result := -1;
end;

function UnquoteLatin1(const S: string): string;
var
  I, Hi, Lo: Integer;
begin
  Result := '';
  I := 1;
  while I <= System.Length(S) do
  begin
    if (S[I] = '%') and (I + 2 <= System.Length(S)) then
    begin
      Hi := HexValW(S[I + 1]);
      Lo := HexValW(S[I + 2]);
      if (Hi >= 0) and (Lo >= 0) then
      begin
        Result := Result + Chr(Hi * 16 + Lo);
        Inc(I, 3);
        Continue;
      end;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

function PosixNormPath(const Path: string): string;
var
  InitialSlashes: Boolean;
  Prefix: string;
  Comps, NewComps: TStringArray;
  I, J, N: Integer;
  Comp: string;
  HasNew: Boolean;
begin
  if Path = '' then
    Exit('.');
  InitialSlashes := Path[1] = '/';
  if InitialSlashes and
    (System.Length(Path) >= 2) and (Path[2] = '/') and
    not ((System.Length(Path) >= 3) and (Path[3] = '/')) then
    Prefix := '//'
  else if InitialSlashes then
    Prefix := '/'
  else
    Prefix := '';
  Comps := SplitCharW(Path, '/');
  NewComps := nil;
  for I := 0 to High(Comps) do
  begin
    Comp := Comps[I];
    if (Comp = '') or (Comp = '.') then
      Continue;
    if (Comp <> '..') or
      ((not InitialSlashes) and (System.Length(NewComps) = 0)) or
      ((System.Length(NewComps) > 0) and
        (NewComps[High(NewComps)] = '..')) then
    begin
      SetLength(NewComps, System.Length(NewComps) + 1);
      NewComps[High(NewComps)] := Comp;
    end
    else if System.Length(NewComps) > 0 then
    begin
      N := System.Length(NewComps);
      SetLength(NewComps, N - 1);
      for J := 0 to N - 2 do
        NewComps[J] := NewComps[J];
    end;
    HasNew := System.Length(NewComps) > 0;
    if HasNew then
      Continue;
  end;
  Result := Prefix + JoinCharW(NewComps, '/');
  if Result = '' then
  begin
    if InitialSlashes then
      Result := '/'
    else
      Result := '.';
  end;
end;

{ ---- TWsgiEnviron ---- }

constructor TWsgiEnviron.Create;
begin
  inherited Create;
  FEntries := nil;
end;

destructor TWsgiEnviron.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FEntries) do
    if FEntries[I].OwnStream and (FEntries[I].Stream <> nil) then
      FEntries[I].Stream.Free;
  inherited Destroy;
end;

function TWsgiEnviron.IndexOf(const Key: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FEntries) do
    if FEntries[I].Key = Key then
      Exit(I);
end;

function TWsgiEnviron.EnsureEntry(const Key: string): Integer;
begin
  Result := IndexOf(Key);
  if Result >= 0 then
    Exit;
  Result := System.Length(FEntries);
  SetLength(FEntries, Result + 1);
  FEntries[Result].Key := Key;
  FEntries[Result].Kind := ewStr;
  FEntries[Result].S := '';
  FEntries[Result].I := 0;
  FEntries[Result].I2 := 0;
  FEntries[Result].Stream := nil;
  FEntries[Result].OwnStream := False;
end;

function TWsgiEnviron.Count: Integer;
begin
  Result := System.Length(FEntries);
end;

function TWsgiEnviron.KeyAt(Idx: Integer): string;
begin
  Result := FEntries[Idx].Key;
end;

function TWsgiEnviron.KindAt(Idx: Integer): TWsgiEnvKind;
begin
  Result := FEntries[Idx].Kind;
end;

function TWsgiEnviron.StrAt(Idx: Integer): string;
begin
  if FEntries[Idx].Kind = ewStr then
    Result := FEntries[Idx].S
  else
    Result := '';
end;

function TWsgiEnviron.Contains(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

function TWsgiEnviron.GetStr(const Key: string;
  out V: string): Boolean;
var
  Idx: Integer;
begin
  V := '';
  Idx := IndexOf(Key);
  if (Idx < 0) or (FEntries[Idx].Kind <> ewStr) then
    Exit(False);
  V := FEntries[Idx].S;
  Result := True;
end;

function TWsgiEnviron.GetStrDef(const Key,
  Def: string): string;
begin
  if not GetStr(Key, Result) then
    Result := Def;
end;

function TWsgiEnviron.GetRequiredStr(const Key: string): string;
var
  Idx: Integer;
begin
  Idx := IndexOf(Key);
  if Idx < 0 then
    raise EWsgiKeyError.Create(PythonReprStr(Key));
  if FEntries[Idx].Kind <> ewStr then
    Exit('');
  Result := FEntries[Idx].S;
end;

function TWsgiEnviron.GetInt(const Key: string;
  out V: Int64): Boolean;
var
  Idx: Integer;
begin
  V := 0;
  Idx := IndexOf(Key);
  if (Idx < 0) or (FEntries[Idx].Kind <> ewInt) then
    Exit(False);
  V := FEntries[Idx].I;
  Result := True;
end;

function TWsgiEnviron.GetStream(const Key: string): TStream;
var
  Idx: Integer;
begin
  Result := nil;
  Idx := IndexOf(Key);
  if (Idx >= 0) and (FEntries[Idx].Kind = ewStream) then
    Result := FEntries[Idx].Stream;
end;

procedure TWsgiEnviron.SetStr(const Key, V: string);
var
  Idx: Integer;
begin
  Idx := EnsureEntry(Key);
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) then
    FEntries[Idx].Stream.Free;
  FEntries[Idx].Kind := ewStr;
  FEntries[Idx].S := V;
  FEntries[Idx].Stream := nil;
  FEntries[Idx].OwnStream := False;
end;

procedure TWsgiEnviron.SetInt(const Key: string; V: Int64);
var
  Idx: Integer;
begin
  Idx := EnsureEntry(Key);
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) then
    FEntries[Idx].Stream.Free;
  FEntries[Idx].Kind := ewInt;
  FEntries[Idx].I := V;
  FEntries[Idx].Stream := nil;
  FEntries[Idx].OwnStream := False;
end;

procedure TWsgiEnviron.SetBool(const Key: string; V: Boolean);
var
  Idx: Integer;
begin
  Idx := EnsureEntry(Key);
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) then
    FEntries[Idx].Stream.Free;
  FEntries[Idx].Kind := ewBool;
  FEntries[Idx].I := Ord(V);
  FEntries[Idx].Stream := nil;
  FEntries[Idx].OwnStream := False;
end;

procedure TWsgiEnviron.SetTuple2(const Key: string; A, B: Int64);
var
  Idx: Integer;
begin
  Idx := EnsureEntry(Key);
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) then
    FEntries[Idx].Stream.Free;
  FEntries[Idx].Kind := ewTuple2;
  FEntries[Idx].I := A;
  FEntries[Idx].I2 := B;
  FEntries[Idx].Stream := nil;
  FEntries[Idx].OwnStream := False;
end;

procedure TWsgiEnviron.SetStream(const Key: string;
  Stream: TStream; Own: Boolean);
var
  Idx: Integer;
begin
  Idx := EnsureEntry(Key);
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) and
    (FEntries[Idx].Stream <> Stream) then
    FEntries[Idx].Stream.Free;
  FEntries[Idx].Kind := ewStream;
  FEntries[Idx].Stream := Stream;
  FEntries[Idx].OwnStream := Own;
end;

procedure TWsgiEnviron.SetDefaultStr(const Key, V: string);
begin
  if not Contains(Key) then
    SetStr(Key, V);
end;

procedure TWsgiEnviron.DeleteKey(const Key: string);
var
  Idx, I, N: Integer;
begin
  Idx := IndexOf(Key);
  if Idx < 0 then
    Exit;
  if FEntries[Idx].OwnStream and (FEntries[Idx].Stream <> nil) then
    FEntries[Idx].Stream.Free;
  N := System.Length(FEntries);
  for I := Idx to N - 2 do
    FEntries[I] := FEntries[I + 1];
  SetLength(FEntries, N - 1);
end;

function TWsgiEnviron.CopyEnviron: TWsgiEnviron;
var
  I: Integer;
begin
  Result := TWsgiEnviron.Create;
  SetLength(Result.FEntries, System.Length(FEntries));
  for I := 0 to High(FEntries) do
  begin
    Result.FEntries[I] := FEntries[I];
    Result.FEntries[I].OwnStream := False;
  end;
end;

procedure TWsgiEnviron.UpdateFrom(const Other: TWsgiEnviron);
var
  I: Integer;
begin
  if Other = nil then
    Exit;
  for I := 0 to High(Other.FEntries) do
  begin
    case Other.FEntries[I].Kind of
      ewStr:
        SetStr(Other.FEntries[I].Key, Other.FEntries[I].S);
      ewInt:
        SetInt(Other.FEntries[I].Key, Other.FEntries[I].I);
      ewBool:
        SetBool(Other.FEntries[I].Key, Other.FEntries[I].I <> 0);
      ewTuple2:
        SetTuple2(Other.FEntries[I].Key,
          Other.FEntries[I].I, Other.FEntries[I].I2);
      ewStream:
        SetStream(Other.FEntries[I].Key,
          Other.FEntries[I].Stream, False);
    end;
  end;
end;

function TWsgiEnviron.EntryRepr(const Key: string): string;
var
  Idx: Integer;
begin
  Result := 'None';
  Idx := IndexOf(Key);
  if Idx < 0 then
    Exit;
  case FEntries[Idx].Kind of
    ewStr:
      Result := PythonReprStr(FEntries[Idx].S);
    ewInt:
      Result := IntToStr(FEntries[Idx].I);
    ewBool:
      if FEntries[Idx].I <> 0 then
        Result := 'True'
      else
        Result := 'False';
    ewTuple2:
      Result := '(' + IntToStr(FEntries[Idx].I) + ', ' +
        IntToStr(FEntries[Idx].I2) + ')';
    ewStream:
      Result := '<stream>';
  end;
end;

{ ---- THeaders ---- }

function WsgiHeaderPair(const Name, Value: string): TWsgiHeaderPair;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

constructor THeaders.Create;
begin
  inherited Create;
  FNames := nil;
  FValues := nil;
end;

procedure THeaders.CheckName(const S: string);
var
  I: Integer;
begin
  for I := 1 to System.Length(S) do
    if (Byte(S[I]) < 32) or (Byte(S[I]) = 127) then
      raise EWsgiValueError.Create(
        'Control characters not allowed in headers');
end;

procedure THeaders.CheckValue(const S: string);
var
  I: Integer;
begin
  for I := 1 to System.Length(S) do
    if ((Byte(S[I]) <= 8) or
      ((Byte(S[I]) >= 10) and (Byte(S[I]) <= 31)) or
      (Byte(S[I]) = 127)) then
      raise EWsgiValueError.Create(
        'Control characters not allowed in headers');
end;

procedure THeaders.AppendConverted(const Name,
  Value: string);
begin
  CheckName(Name);
  CheckValue(Value);
  SetLength(FNames, System.Length(FNames) + 1);
  SetLength(FValues, System.Length(FValues) + 1);
  FNames[High(FNames)] := Name;
  FValues[High(FValues)] := Value;
end;

constructor THeaders.CreateFromPairs(
  const Pairs: TWsgiHeaderPairs);
var
  I: Integer;
begin
  Create;
  for I := 0 to High(Pairs) do
    AppendConverted(Pairs[I].Name, Pairs[I].Value);
end;

function THeaders.Count: Integer;
begin
  Result := System.Length(FNames);
end;

function THeaders.NameAt(Idx: Integer): string;
begin
  Result := FNames[Idx];
end;

function THeaders.ValueAt(Idx: Integer): string;
begin
  Result := FValues[Idx];
end;

function THeaders.Contains(const Name: string): Boolean;
var
  V: string;
begin
  Result := GetFirst(Name, V);
end;

function THeaders.GetFirst(const Name: string;
  out V: string): Boolean;
var
  I: Integer;
  LowName: string;
begin
  V := '';
  LowName := LowerAsciiW(Name);
  CheckName(LowName);
  for I := 0 to High(FNames) do
    if LowerAsciiW(FNames[I]) = LowName then
    begin
      V := FValues[I];
      Exit(True);
    end;
  Result := False;
end;

function THeaders.GetOrDefault(const Name,
  Def: string): string;
var
  V: string;
begin
  if GetFirst(Name, V) then
    Result := V
  else
    Result := Def;
end;

function THeaders.GetAll(const Name: string): TStringArray;
var
  I: Integer;
  LowName: string;
begin
  Result := nil;
  LowName := LowerAsciiW(Name);
  CheckName(LowName);
  for I := 0 to High(FNames) do
    if LowerAsciiW(FNames[I]) = LowName then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := FValues[I];
    end;
end;

function THeaders.Keys: TStringArray;
begin
  Result := System.Copy(FNames);
end;

function THeaders.Values: TStringArray;
begin
  Result := System.Copy(FValues);
end;

procedure THeaders.DelItem(const Name: string);
var
  LowName: string;
  I, N: Integer;
  KeepN, KeepV: TStringArray;
begin
  LowName := LowerAsciiW(Name);
  CheckName(LowName);
  KeepN := nil;
  KeepV := nil;
  for I := 0 to High(FNames) do
    if LowerAsciiW(FNames[I]) <> LowName then
    begin
      SetLength(KeepN, System.Length(KeepN) + 1);
      SetLength(KeepV, System.Length(KeepV) + 1);
      KeepN[High(KeepN)] := FNames[I];
      KeepV[High(KeepV)] := FValues[I];
    end;
  FNames := KeepN;
  FValues := KeepV;
  N := System.Length(FNames);
  if N = 0 then
    Exit;
end;

procedure THeaders.SetItem(const Name, Value: string);
begin
  DelItem(Name);
  AppendConverted(Name, Value);
end;

function THeaders.SetDefault(const Name,
  Value: string): string;
var
  V: string;
begin
  if GetFirst(Name, V) then
    Exit(V);
  AppendConverted(Name, Value);
  Result := Value;
end;

function FormatParamW(const Param, Value: string;
  HasValue: Boolean): string;
var
  I: Integer;
  Esc: string;
begin
  if HasValue and (System.Length(Value) > 0) then
  begin
    Esc := '';
    for I := 1 to System.Length(Value) do
    begin
      if Value[I] = '\' then
        Esc := Esc + '\\'
      else if Value[I] = '"' then
        Esc := Esc + '\"'
      else
        Esc := Esc + Value[I];
    end;
    Result := Param + '="' + Esc + '"';
  end
  else
    Result := Param;
end;

function HasTspecialW(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to System.Length(S) do
    if S[I] in [' ', '(', ')', '<', '>', '@', ',', ';', ':',
      '\', '/', '[', ']', '?', '=', '"'] then
      Exit(True);
end;

procedure THeaders.AddHeader(const Name, Value: string;
  HasValue: Boolean;
  const ParamNames, ParamValues: TStringArray;
  const ParamHasValues: array of Boolean);
var
  I: Integer;
  Parts: TStringArray;
  PName, PVal, Joined: string;
  HasP: Boolean;
begin
  Parts := nil;
  if HasValue then
  begin
    CheckValue(Value);
    SetLength(Parts, 1);
    Parts[0] := Value;
  end;
  for I := 0 to High(ParamNames) do
  begin
    PName := ParamNames[I];
    CheckName(PName);
    PName := StringReplace(PName, '_', '-', [rfReplaceAll]);
    HasP := (I <= High(ParamHasValues)) and ParamHasValues[I];
    if HasP then
    begin
      PVal := ParamValues[I];
      CheckValue(PVal);
      if HasTspecialW(PVal) then
        PVal := FormatParamW(PName, PVal, True)
      else
        PVal := FormatParamW(PName, PVal, True);
    end
    else
      PVal := PName;
    SetLength(Parts, System.Length(Parts) + 1);
    Parts[High(Parts)] := PVal;
  end;
  Joined := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Joined := Joined + '; ';
    Joined := Joined + Parts[I];
  end;
  AppendConverted(Name, Joined);
end;

function THeaders.Repr: string;
var
  I: Integer;
begin
  Result := 'Headers([';
  for I := 0 to High(FNames) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(FNames[I]) + ', ' +
      PythonReprStr(FValues[I]) + ')';
  end;
  Result := Result + '])';
end;

function THeaders.AsString: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FNames) do
  begin
    if I > 0 then
      Result := Result + #13#10;
    Result := Result + FNames[I] + ': ' + FValues[I];
  end;
  if Count > 0 then
    Result := Result + #13#10 + #13#10
  else
    Result := #13#10;
end;

function THeaders.ToPairs: TWsgiHeaderPairs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(FNames));
  for I := 0 to High(FNames) do
    Result[I] := WsgiHeaderPair(FNames[I], FValues[I]);
end;

{ ---- util functions ---- }

function IsHopByHop(const HeaderName: string): Boolean;
var
  N: string;
begin
  N := LowerAsciiW(HeaderName);
  Result := (N = 'connection') or (N = 'keep-alive') or
    (N = 'proxy-authenticate') or
    (N = 'proxy-authorization') or (N = 'te') or
    (N = 'trailers') or (N = 'transfer-encoding') or
    (N = 'upgrade');
end;

function GuessScheme(Env: TWsgiEnviron): string;
var
  V: string;
begin
  if Env.GetStr('HTTPS', V) and
    ((V = 'yes') or (V = 'on') or (V = '1')) then
    Result := 'https'
  else
    Result := 'http';
end;

function ApplicationUri(Env: TWsgiEnviron): string;
var
  Url, Scheme, Host, Port, ScriptName: string;
begin
  Scheme := Env.GetRequiredStr('wsgi.url_scheme');
  Url := Scheme + '://';
  if Env.GetStr('HTTP_HOST', Host) and (Host <> '') then
    Url := Url + Host
  else
  begin
    Url := Url + Env.GetRequiredStr('SERVER_NAME');
    Port := Env.GetRequiredStr('SERVER_PORT');
    if Scheme = 'https' then
    begin
      if Port <> '443' then
        Url := Url + ':' + Port;
    end
    else
    begin
      if Port <> '80' then
        Url := Url + ':' + Port;
    end;
  end;
  if not Env.GetStr('SCRIPT_NAME', ScriptName) or
    (ScriptName = '') then
    ScriptName := '/';
  Url := Url + QuoteLatin1(ScriptName, '/');
  Result := Url;
end;

function RequestUri(Env: TWsgiEnviron;
  IncludeQuery: Boolean = True): string;
var
  Url, PathInfo, ScriptName, QS: string;
begin
  Url := ApplicationUri(Env);
  PathInfo := QuoteLatin1(Env.GetStrDef('PATH_INFO', ''),
    '/;=,');
  if not Env.GetStr('SCRIPT_NAME', ScriptName) or
    (ScriptName = '') then
  begin
    if System.Length(PathInfo) > 0 then
      Url := Url + Copy(PathInfo, 2, System.Length(PathInfo) - 1)
    else
      Url := Url + PathInfo;
  end
  else
    Url := Url + PathInfo;
  if IncludeQuery and Env.GetStr('QUERY_STRING', QS) and
    (QS <> '') then
    Url := Url + '?' + QS;
  Result := Url;
end;

function ShiftPathInfo(Env: TWsgiEnviron;
  out Name: string): Boolean;
var
  PathInfo, ScriptName, Nm: string;
  Parts, NewParts: TStringArray;
  I, N: Integer;
begin
  Name := '';
  Result := False;
  PathInfo := Env.GetStrDef('PATH_INFO', '');
  if PathInfo = '' then
    Exit(False);
  Parts := SplitCharW(PathInfo, '/');
  N := System.Length(Parts);
  { parts[1:-1] = [p for p in parts[1:-1] if p and p != '.'] }
  NewParts := nil;
  SetLength(NewParts, 1);
  NewParts[0] := Parts[0];
  for I := 1 to N - 2 do
    if (Parts[I] <> '') and (Parts[I] <> '.') then
    begin
      SetLength(NewParts, System.Length(NewParts) + 1);
      NewParts[High(NewParts)] := Parts[I];
    end;
  if N >= 2 then
  begin
    SetLength(NewParts, System.Length(NewParts) + 1);
    NewParts[High(NewParts)] := Parts[N - 1];
  end;
  if System.Length(NewParts) < 2 then
    Exit(False);
  Nm := NewParts[1];
  for I := 1 to System.Length(NewParts) - 2 do
    NewParts[I] := NewParts[I + 1];
  SetLength(NewParts, System.Length(NewParts) - 1);
  ScriptName := Env.GetStrDef('SCRIPT_NAME', '');
  ScriptName := PosixNormPath(ScriptName + '/' + Nm);
  if (System.Length(ScriptName) > 0) and
    (ScriptName[System.Length(ScriptName)] = '/') then
    SetLength(ScriptName, System.Length(ScriptName) - 1);
  if (Nm = '') and (not ((System.Length(ScriptName) > 0) and
    (ScriptName[System.Length(ScriptName)] = '/'))) then
    ScriptName := ScriptName + '/';
  Env.SetStr('SCRIPT_NAME', ScriptName);
  Env.SetStr('PATH_INFO', JoinCharW(NewParts, '/'));
  if Nm = '.' then
    Exit(False);
  Name := Nm;
  Result := True;
end;

procedure SetupTestingDefaults(Env: TWsgiEnviron);
var
  V: string;
begin
  Env.SetDefaultStr('SERVER_NAME', '127.0.0.1');
  Env.SetDefaultStr('SERVER_PROTOCOL', 'HTTP/1.0');
  if not Env.Contains('HTTP_HOST') then
    Env.SetStr('HTTP_HOST', Env.GetRequiredStr('SERVER_NAME'));
  Env.SetDefaultStr('REQUEST_METHOD', 'GET');
  if (not Env.Contains('SCRIPT_NAME')) and
    (not Env.Contains('PATH_INFO')) then
  begin
    Env.SetDefaultStr('SCRIPT_NAME', '');
    Env.SetDefaultStr('PATH_INFO', '/');
  end;
  if not Env.Contains('wsgi.version') then
    Env.SetTuple2('wsgi.version', 1, 0);
  if not Env.Contains('wsgi.run_once') then
    Env.SetInt('wsgi.run_once', 0);
  if not Env.Contains('wsgi.multithread') then
    Env.SetInt('wsgi.multithread', 0);
  if not Env.Contains('wsgi.multiprocess') then
    Env.SetInt('wsgi.multiprocess', 0);
  if not Env.Contains('wsgi.input') then
    Env.SetStream('wsgi.input', TStringStream.Create(''), True);
  if not Env.Contains('wsgi.errors') then
    Env.SetStream('wsgi.errors', TStringStream.Create(''), True);
  if not Env.Contains('wsgi.url_scheme') then
    Env.SetStr('wsgi.url_scheme', GuessScheme(Env));
  V := Env.GetStrDef('wsgi.url_scheme', '');
  if V = 'http' then
    Env.SetDefaultStr('SERVER_PORT', '80')
  else if V = 'https' then
    Env.SetDefaultStr('SERVER_PORT', '443');
end;

type
  PPCW = ^PChar;

{$IFDEF UNIX}
var
  libc_environ_varW: PPChar; external 'c' name 'environ';
{$ENDIF}

function ReadEnviron: TWsgiEnviron;
var
{$IFDEF UNIX}
  PP: PPChar;
{$ELSE}
  I: Integer;
{$ENDIF}
  S: string;
  Eq: Integer;
begin
  Result := TWsgiEnviron.Create;
{$IFNDEF UNIX}
  for I := 1 to GetEnvironmentVariableCount do
  begin
    S := GetEnvironmentString(I);
    Eq := Pos('=', S);
    if Eq > 1 then
      Result.SetStr(Copy(S, 1, Eq - 1), Copy(S, Eq + 1,
        System.Length(S) - Eq));
  end;
{$ELSE}
  PP := libc_environ_varW;
  while (PP <> nil) and (PP^ <> nil) do
  begin
    S := PP^;
    Eq := Pos('=', S);
    if Eq > 1 then
      Result.SetStr(Copy(S, 1, Eq - 1), Copy(S, Eq + 1,
        System.Length(S) - Eq));
    Inc(PP);
  end;
{$ENDIF}
end;

{ ---- TFileWrapper ---- }

constructor TFileWrapper.Create(Stream: TStream;
  Blksize: Integer = 8192);
begin
  inherited Create;
  FStream := Stream;
  FBlksize := Blksize;
end;

function TFileWrapper.NextChunk(out Data: string): Boolean;
var
  Buf: TByteArray;
  N: Integer;
begin
  Data := '';
  Result := False;
  if FStream = nil then
    Exit;
  SetLength(Buf, FBlksize);
  N := FStream.Read(Buf[0], FBlksize);
  if N <= 0 then
    Exit;
  SetLength(Buf, N);
  Data := BytesToStrW(Buf);
  Result := True;
end;

procedure TFileWrapper.Close;
begin
end;

function WsgiExcNameOf(E: Exception): string;
begin
  if E is EWsgiAssertError then
    Result := 'AssertionError'
  else if E is EWsgiValueError then
    Result := 'ValueError'
  else if E is EWsgiKeyError then
    Result := 'KeyError'
  else if E is EWsgiRuntimeError then
    Result := 'RuntimeError'
  else if E is EWsgiTypeError then
    Result := 'TypeError'
  else if E is EStreamError then
    Result := 'OSError'
  else
    Result := E.ClassName;
end;

function WsgiServerSoftwareDefault: string;
begin
  Result := 'WSGIServer/0.2';
end;

procedure TWsgiHandler.SetOsEnviron(V: TWsgiEnviron);
begin
  if V = FOsEnv then
    Exit;
  FreeAndNil(FOsEnv);
  FOsEnv := V;
end;

constructor TWsgiHandler.Create(Stdin, StdoutStream,
  Stderr: TStream; BaseEnv: TWsgiEnviron;
  Multithread: Boolean = True;
  Multiprocess: Boolean = False;
  OriginServer: Boolean = True);
begin
  inherited Create;
  FStdin := Stdin;
  FStdout := StdoutStream;
  FStderr := Stderr;
  FBaseEnv := BaseEnv;
  FOsEnv := ReadEnviron;
  FEnviron := nil;
  FMultithread := Multithread;
  FMultiprocess := Multiprocess;
  FRunOnce := False;
  FOriginServer := OriginServer;
  FHttpVersion := '1.0';
  FServerSoftware := '';
  FFileWrapperEnabled := True;
  FStatus := '';
  FHeaders := nil;
  FHeadersSent := False;
  FBytesSent := 0;
  FResult.KindFile := False;
  FResult.Lines := nil;
  FResult.FileWrap := nil;
  FResultSet := False;
  FErrorStatus := '500 Internal Server Error';
  FErrorBody :=
    'A server error occurred.  Please contact the administrator.';
  FErrorHeaders := nil;
  SetLength(FErrorHeaders, 1);
  FErrorHeaders[0] := WsgiHeaderPair('Content-Type', 'text/plain');
  FClockNow := 0;
  FTracebackLimit := -1;
  FLogRequest := nil;
end;

destructor TWsgiHandler.Destroy;
begin
  FOsEnv.Free;
  FEnviron.Free;
  FHeaders.Free;
  inherited Destroy;
end;

function TWsgiHandler.ResultIsFile: Boolean;
begin
  Result := FFileWrapperEnabled and FResult.KindFile and
    (FResult.FileWrap <> nil);
end;

function TWsgiHandler.SendFile: Boolean;
begin
  Result := False;
end;

procedure TWsgiHandler.SetContentLength;
begin
  if not FResultSet then
    Exit;
  if FResult.NoContentLength then
    Exit;
  if FResult.KindFile then
    Exit;
  if System.Length(FResult.Lines) = 1 then
    FHeaders.SetItem('Content-Length',
      IntToStr(FBytesSent));
end;

procedure TWsgiHandler.CleanupHeaders;
begin
  if not FHeaders.Contains('Content-Length') then
    SetContentLength;
end;

function TWsgiHandler.ClientIsModern: Boolean;
begin
  Result := UpperAsciiW(
    FEnviron.GetRequiredStr('SERVER_PROTOCOL')) <> 'HTTP/0.9';
end;

function TWsgiHandler.GetScheme: string;
begin
  Result := GuessScheme(FEnviron);
end;

procedure TWsgiHandler.AddCgiVars;
begin
  if FBaseEnv <> nil then
    FEnviron.UpdateFrom(FBaseEnv);
end;

procedure TWsgiHandler.SetupEnviron;
begin
  FreeAndNil(FEnviron);
  FEnviron := FOsEnv.CopyEnviron;
  AddCgiVars;
  FEnviron.SetStream('wsgi.input', FStdin, False);
  FEnviron.SetStream('wsgi.errors', FStderr, False);
  FEnviron.SetTuple2('wsgi.version', 1, 0);
  FEnviron.SetBool('wsgi.run_once', FRunOnce);
  FEnviron.SetStr('wsgi.url_scheme', GetScheme);
  FEnviron.SetBool('wsgi.multithread', FMultithread);
  FEnviron.SetBool('wsgi.multiprocess', FMultiprocess);
  if FFileWrapperEnabled then
    FEnviron.SetInt('wsgi.file_wrapper', 1);
  if FOriginServer and (FServerSoftware <> '') and
    (not FEnviron.Contains('SERVER_SOFTWARE')) then
    FEnviron.SetStr('SERVER_SOFTWARE', FServerSoftware);
end;

procedure TWsgiHandler.ValidateStatus(const Status: string);
var
  I: Integer;
begin
  for I := 1 to System.Length(Status) do
    if (Byte(Status[I]) < 32) or (Byte(Status[I]) = 127) then
      raise EWsgiValueError.Create(
        'Control characters are not allowed in status');
  if System.Length(Status) < 4 then
    raise EWsgiAssertError.Create(
      'Status must be at least 4 characters');
  for I := 1 to 3 do
    if (Status[I] < '0') or (Status[I] > '9') then
      raise EWsgiAssertError.Create(
        'Status message must begin w/3-digit code');
  if Status[4] <> ' ' then
    raise EWsgiAssertError.Create(
      'Status message must have a space after code');
end;

function TWsgiHandler.StartResponse(const Status: string;
  const Headers: TWsgiHeaderPairs;
  HasExcInfo: Boolean): TWsgiWriteMethod;
var
  I: Integer;
begin
  if HasExcInfo then
  begin
    if FHeadersSent then
      raise EWsgiRuntimeError.Create(
        'No active exception to reraise');
  end
  else if FHeaders <> nil then
    raise EWsgiAssertError.Create('Headers already set!');
  FreeAndNil(FHeaders);
  FStatus := Status;
  FHeaders := THeaders.CreateFromPairs(Headers);
  ValidateStatus(Status);
  for I := 0 to High(Headers) do
    if IsHopByHop(Headers[I].Name) then
      raise EWsgiAssertError.Create(Format(
        'Hop-by-hop header, ''%s: %s'', not allowed',
        [Headers[I].Name, Headers[I].Value]));
  Result := @Self.WriteData;
end;

procedure TWsgiHandler.RawWrite(const Data: string);
var
  B: TByteArray;
  Off, N: Integer;
begin
  B := StrToBytesW(Data);
  Off := 0;
  while Off < System.Length(B) do
  begin
    N := FStdout.Write(B[Off], System.Length(B) - Off);
    if N <= 0 then
      Break;
    Inc(Off, N);
  end;
end;

procedure TWsgiHandler.WriteData(const Data: string);
begin
  if FStatus = '' then
    raise EWsgiAssertError.Create(
      'write() before start_response()')
  else if not FHeadersSent then
  begin
    FBytesSent := System.Length(Data);
    SendHeaders;
  end
  else
    Inc(FBytesSent, System.Length(Data));
  RawWrite(Data);
end;

procedure TWsgiHandler.SendPreamble;
var
  Ts: Int64;
begin
  if FOriginServer then
  begin
    if ClientIsModern then
    begin
      RawWrite('HTTP/' + FHttpVersion + ' ' + FStatus +
        #13#10);
      if not FHeaders.Contains('Date') then
      begin
        if FClockNow <> 0 then
          Ts := FClockNow
        else
          Ts := DateTimeToUnix(Now);
        RawWrite('Date: ' + FormatDateTimeWsgi(Ts) + #13#10);
      end;
      if (FServerSoftware <> '') and
        (not FHeaders.Contains('Server')) then
        RawWrite('Server: ' + FServerSoftware + #13#10);
    end;
  end
  else
    RawWrite('Status: ' + FStatus + #13#10);
end;

procedure TWsgiHandler.SendHeaders;
begin
  CleanupHeaders;
  FHeadersSent := True;
  if (not FOriginServer) or ClientIsModern then
  begin
    SendPreamble;
    RawWrite(FHeaders.AsString);
  end;
end;

procedure TWsgiHandler.FinishContent;
begin
  if not FHeadersSent then
  begin
    FHeaders.SetDefault('Content-Length', '0');
    SendHeaders;
  end;
end;

procedure TWsgiHandler.FinishResponse;
var
  I: Integer;
  Chunk: string;
begin
  try
    if (not ResultIsFile) or (not SendFile) then
    begin
      if FResult.KindFile and (FResult.FileWrap <> nil) then
      begin
        while FResult.FileWrap.NextChunk(Chunk) do
          WriteData(Chunk);
      end
      else
        for I := 0 to High(FResult.Lines) do
          WriteData(FResult.Lines[I]);
      FinishContent;
    end;
  except
    if FResult.KindFile and (FResult.FileWrap <> nil) then
      FResult.FileWrap.Close;
    raise;
  end;
  Close;
end;

procedure TWsgiHandler.Close;
var
  Code: string;
  P: Integer;
begin
  try
    if TMethod(FLogRequest).Code <> nil then
    begin
      Code := FStatus;
      P := Pos(' ', Code);
      if P > 0 then
        Code := Copy(Code, 1, P - 1);
      FLogRequest(Code, FBytesSent);
    end;
  finally
    if FResult.KindFile and (FResult.FileWrap <> nil) then
      FResult.FileWrap.Close;
    FResult.KindFile := False;
    FResult.Lines := nil;
    FResult.FileWrap := nil;
    FResultSet := False;
    FreeAndNil(FHeaders);
    FStatus := '';
    FBytesSent := 0;
    FHeadersSent := False;
    FreeAndNil(FEnviron);
  end;
end;

procedure TWsgiHandler.LogException(E: Exception);
var
  Line: string;
  B: TByteArray;
begin
  if FStderr = nil then
    Exit;
  Line := WsgiExcNameOf(E) + ': ' + E.Message + #10;
  B := StrToBytesW(Line);
  if System.Length(B) > 0 then
    FStderr.Write(B[0], System.Length(B));
end;

function TWsgiHandler.ErrorOutput: TWsgiResult;
begin
  StartResponse(FErrorStatus, FErrorHeaders, True);
  Result.KindFile := False;
  Result.NoContentLength := False;
  Result.FileWrap := nil;
  Result.Lines := nil;
  SetLength(Result.Lines, 1);
  Result.Lines[0] := FErrorBody;
end;

procedure TWsgiHandler.HandleError(E: Exception);
begin
  LogException(E);
  if not FHeadersSent then
  begin
    FResult := ErrorOutput;
    FResultSet := True;
    FinishResponse;
  end;
end;

procedure TWsgiHandler.Run(App: TWsgiAppMethod);
begin
  FResult.KindFile := False;
  FResult.Lines := nil;
  FResult.FileWrap := nil;
  FResult.NoContentLength := False;
  FResultSet := False;
  try
    SetupEnviron;
    App(FEnviron, @Self.StartResponse, FResult);
    FResultSet := True;
    FinishResponse;
  except
    on E: EStreamError do
      ;
    on E: Exception do
    begin
      try
        HandleError(E);
      except
        on E2: Exception do
        begin
          Close;
          raise;
        end;
      end;
    end;
  end;
end;

procedure DemoApp(Env: TWsgiEnviron;
  StartResponse: TWsgiStartResponseMethod;
  out Result: TWsgiResult);
var
  Keys: TStringArray;
  I, J: Integer;
  K, Tmp, Body: string;
  Pairs: TWsgiHeaderPairs;
begin
  Body := 'Hello world!' + #10 + #10;
  Keys := nil;
  SetLength(Keys, Env.Count);
  for I := 0 to Env.Count - 1 do
    Keys[I] := Env.KeyAt(I);
  for I := 1 to High(Keys) do
  begin
    Tmp := Keys[I];
    J := I - 1;
    while (J >= 0) and (Keys[J] > Tmp) do
    begin
      Keys[J + 1] := Keys[J];
      Dec(J);
    end;
    Keys[J + 1] := Tmp;
  end;
  for I := 0 to High(Keys) do
  begin
    K := Keys[I];
    Body := Body + K + ' = ' + Env.EntryRepr(K) + #10;
  end;
  Pairs := nil;
  SetLength(Pairs, 1);
  Pairs[0] := WsgiHeaderPair('Content-Type',
    'text/plain; charset=utf-8');
  StartResponse('200 OK', Pairs, False);
  Result.KindFile := False;
  Result.NoContentLength := False;
  Result.FileWrap := nil;
  Result.Lines := nil;
  SetLength(Result.Lines, 1);
  Result.Lines[0] := Body;
end;

function GetEnvironForRequest(BaseEnv: TWsgiEnviron;
  const ServerVersion, Protocol, Method, RawPath,
  ClientAddr, RemoteHost: string;
  const HeaderPairs: TWsgiHeaderPairs): TWsgiEnviron;
var
  Path, Query, K, V, LowK: string;
  I, P: Integer;
  CT, CL: string;
  HasCT, HasCL: Boolean;
begin
  Result := BaseEnv.CopyEnviron;
  Result.SetStr('SERVER_PROTOCOL', Protocol);
  Result.SetStr('SERVER_SOFTWARE', ServerVersion);
  Result.SetStr('REQUEST_METHOD', Method);
  P := Pos('?', RawPath);
  if P > 0 then
  begin
    Path := Copy(RawPath, 1, P - 1);
    Query := Copy(RawPath, P + 1,
      System.Length(RawPath) - P);
  end
  else
  begin
    Path := RawPath;
    Query := '';
  end;
  Result.SetStr('PATH_INFO', UnquoteLatin1(Path));
  Result.SetStr('QUERY_STRING', Query);
  if (RemoteHost <> '') and (RemoteHost <> ClientAddr) then
    Result.SetStr('REMOTE_HOST', RemoteHost);
  Result.SetStr('REMOTE_ADDR', ClientAddr);
  CT := '';
  CL := '';
  HasCT := False;
  HasCL := False;
  for I := 0 to High(HeaderPairs) do
  begin
    LowK := LowerAsciiW(HeaderPairs[I].Name);
    if (LowK = 'content-type') and (not HasCT) then
    begin
      CT := HeaderPairs[I].Value;
      HasCT := True;
    end;
    if (LowK = 'content-length') and (not HasCL) then
    begin
      CL := HeaderPairs[I].Value;
      HasCL := True;
    end;
  end;
  if HasCT then
    Result.SetStr('CONTENT_TYPE', CT)
  else
    Result.SetStr('CONTENT_TYPE', 'text/plain');
  if HasCL and (CL <> '') then
    Result.SetStr('CONTENT_LENGTH', CL);
  for I := 0 to High(HeaderPairs) do
  begin
    K := UpperAsciiW(StringReplace(HeaderPairs[I].Name,
      '-', '_', [rfReplaceAll]));
    V := TrimWsW(HeaderPairs[I].Value);
    if Result.Contains(K) then
      Continue;
    if Result.Contains('HTTP_' + K) then
      Result.SetStr('HTTP_' + K,
        Result.GetStrDef('HTTP_' + K, '') + ',' + V)
    else
      Result.SetStr('HTTP_' + K, V);
  end;
end;

function WsgiAssertW(Cond: Boolean;
  const Msg: string): Boolean;
begin
  if not Cond then
    raise EWsgiAssertError.Create(Msg);
  Result := True;
end;

function WsgiCheckStringType(const Value,
  Title: string): string;
begin
  Result := Value;
end;

function EnvIndexOf(Env: TWsgiEnviron;
  const Key: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to Env.Count - 1 do
    if Env.KeyAt(I) = Key then
      Exit(I);
end;

function WsgiParseIntStrict(const S: string;
  out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
begin
  Result := False;
  V := 0;
  T := S;
  I := 1;
  while (I <= System.Length(T)) and (T[I] = ' ') do
    Inc(I);
  Neg := False;
  if (I <= System.Length(T)) and
    ((T[I] = '-') or (T[I] = '+')) then
  begin
    Neg := T[I] = '-';
    Inc(I);
  end;
  if I > System.Length(T) then
    Exit;
  Acc := 0;
  while I <= System.Length(T) do
  begin
    if T[I] = '_' then
    begin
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

procedure WsgiRaiseIntError(const S: string);
begin
  raise EWsgiValueError.Create(Format(
    'invalid literal for int() with base 10: %s',
    [PythonReprStr(S)]));
end;

function WsgiEnvKindName(Kind: TWsgiEnvKind): string;
begin
  case Kind of
    ewStr: Result := '<class ''str''>';
    ewInt: Result := '<class ''int''>';
    ewTuple2: Result := '<class ''tuple''>';
    ewStream: Result := '<class ''stream''>';
    ewBool: Result := '<class ''bool''>';
  else
    Result := '<class ''str''>';
  end;
end;

procedure WsgiCheckEnviron(Env: TWsgiEnviron;
  var Warnings: TStringArray);
const
  RequiredKeys: array[0..8] of string = (
    'REQUEST_METHOD', 'SERVER_NAME', 'SERVER_PORT',
    'wsgi.version', 'wsgi.input', 'wsgi.errors',
    'wsgi.multithread', 'wsgi.multiprocess',
    'wsgi.run_once');
var
  I: Integer;
  Key, V: string;
  IV: Int64;
  Stream: TStream;
begin
  for I := 0 to High(RequiredKeys) do
  begin
    Key := RequiredKeys[I];
    WsgiAssertW(Env.Contains(Key), Format(
      'Environment missing required key: %s',
      [PythonReprStr(Key)]));
  end;
  WsgiAssertW(not Env.Contains('HTTP_CONTENT_TYPE'),
    'Environment should not have the key: HTTP_CONTENT_TYPE '
    + '(use CONTENT_TYPE instead)');
  WsgiAssertW(not Env.Contains('HTTP_CONTENT_LENGTH'),
    'Environment should not have the key: HTTP_CONTENT_LENGTH '
    + '(use CONTENT_LENGTH instead)');
  if not Env.Contains('QUERY_STRING') then
  begin
    SetLength(Warnings, System.Length(Warnings) + 1);
    Warnings[High(Warnings)] :=
      'QUERY_STRING is not in the WSGI environment; the cgi ' +
      'module will use sys.argv when this variable is missing, ' +
      'so application errors are more likely';
  end;
  for I := 0 to Env.Count - 1 do
  begin
    Key := Env.KeyAt(I);
    if Pos('.', Key) > 0 then
      Continue;
    WsgiAssertW(Env.KindAt(I) = ewStr, Format(
      'Environmental variable %s is not a string: %s (value: %s)',
      [Key, WsgiEnvKindName(Env.KindAt(I)),
        Env.EntryRepr(Key)]));
  end;
  WsgiAssertW(Env.KindAt(EnvIndexOf(Env, 'wsgi.version')) =
      ewTuple2, Format(
      'wsgi.version should be a tuple (%s)',
      [Env.EntryRepr('wsgi.version')]));
  V := Env.GetRequiredStr('wsgi.url_scheme');
  WsgiAssertW((V = 'http') or (V = 'https'), Format(
    'wsgi.url_scheme unknown: %s', [PythonReprStr(V)]));
  Stream := Env.GetStream('wsgi.input');
  WsgiAssertW(Stream <> nil,
    'wsgi.input (None) doesn''t have the attribute read');
  Stream := Env.GetStream('wsgi.errors');
  WsgiAssertW(Stream <> nil,
    'wsgi.errors (None) doesn''t have the attribute flush');
  V := Env.GetStrDef('REQUEST_METHOD', '');
  if (V <> 'GET') and (V <> 'HEAD') and (V <> 'POST') and
    (V <> 'OPTIONS') and (V <> 'PATCH') and
    (V <> 'PUT') and (V <> 'DELETE') and
    (V <> 'TRACE') then
  begin
    SetLength(Warnings, System.Length(Warnings) + 1);
    Warnings[High(Warnings)] := Format(
      'Unknown REQUEST_METHOD: %s', [PythonReprStr(V)]);
  end;
  if Env.GetStr('SCRIPT_NAME', V) and (V <> '') then
    WsgiAssertW(V[1] = '/', Format(
      'SCRIPT_NAME doesn''t start with /: %s',
      [PythonReprStr(V)]));
  if Env.GetStr('PATH_INFO', V) and (V <> '') then
    WsgiAssertW(V[1] = '/', Format(
      'PATH_INFO doesn''t start with /: %s',
      [PythonReprStr(V)]));
  if Env.GetStr('CONTENT_LENGTH', V) and (V <> '') then
  begin
    if not WsgiParseIntStrict(V, IV) then
      WsgiRaiseIntError(V);
    WsgiAssertW(IV >= 0, Format(
      'Invalid CONTENT_LENGTH: %s', [PythonReprStr(V)]));
  end;
  if not Env.GetStr('SCRIPT_NAME', V) or (V = '') then
    WsgiAssertW(Env.Contains('PATH_INFO'),
      'One of SCRIPT_NAME or PATH_INFO are required (PATH_INFO ' +
      'should at least be ''/'' if SCRIPT_NAME is empty)');
  if Env.GetStr('SCRIPT_NAME', V) then
    WsgiAssertW(V <> '/', 'SCRIPT_NAME cannot be ''/''; it ' +
      'should instead be '''', and PATH_INFO should be ''/''');
end;

function WsgiSplitFirstWord(const Status: string): string;
var
  Pos2: Integer;
begin
  Pos2 := 1;
  while (Pos2 <= System.Length(Status)) and
    (Status[Pos2] > ' ') do
    Inc(Pos2);
  if Pos2 > System.Length(Status) then
    Result := Status
  else
    Result := Copy(Status, 1, Pos2 - 1);
end;

procedure WsgiCheckStatus(const Status: string;
  var Warnings: TStringArray);
var
  CodeStr: string;
  CodeInt: Integer;
  CI64: Int64;
begin
  CodeStr := WsgiSplitFirstWord(Status);
  WsgiAssertW(System.Length(CodeStr) = 3, Format(
    'Status codes must be three characters: %s',
    [PythonReprStr(CodeStr)]));
  if not WsgiParseIntStrict(CodeStr, CI64) then
    WsgiRaiseIntError(CodeStr);
  CodeInt := Integer(CI64);
  WsgiAssertW(CodeInt >= 100, Format(
    'Status code is invalid: %d', [CodeInt]));
  if (System.Length(Status) < 4) or (Status[4] <> ' ') then
  begin
    SetLength(Warnings, System.Length(Warnings) + 1);
    Warnings[High(Warnings)] := Format(
      'The status string (%s) should be a three-digit integer ' +
      'followed by a single space and a status explanation',
      [PythonReprStr(Status)]);
  end;
end;

function WsgiHeaderNameOk(const Name: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Name = '' then
    Exit;
  if not (((Name[1] >= 'A') and (Name[1] <= 'Z')) or
    ((Name[1] >= 'a') and (Name[1] <= 'z'))) then
    Exit;
  for I := 2 to System.Length(Name) do
    if not (((Name[I] >= 'A') and (Name[I] <= 'Z')) or
      ((Name[I] >= 'a') and (Name[I] <= 'z')) or
      ((Name[I] >= '0') and (Name[I] <= '9')) or
      (Name[I] = '-') or (Name[I] = '_')) then
      Exit;
  Result := True;
end;

function WsgiHeadersRepr(const Headers: TWsgiHeaderPairs): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Headers) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Headers[I].Name) +
      ', ' + PythonReprStr(Headers[I].Value) + ')';
  end;
  Result := Result + ']';
end;

procedure WsgiCheckHeaders(const Headers: TWsgiHeaderPairs);
var
  I, J: Integer;
  Name, Value, BadChar: string;
begin
  for I := 0 to High(Headers) do
  begin
    Name := Headers[I].Name;
    Value := Headers[I].Value;
    WsgiAssertW(LowerAsciiW(Name) <> 'status', Format(
      'The Status header cannot be used; it conflicts with CGI ' +
      'script, and HTTP status is not given through headers ' +
      '(value: %s).', [PythonReprStr(Value)]));
    WsgiAssertW((Pos(#10, Name) = 0) and (Pos(':', Name) = 0),
      Format('Header names may not contain '':'' or ''\n'': %s',
        [PythonReprStr(Name)]));
    WsgiAssertW(WsgiHeaderNameOk(Name), Format(
      'Bad header name: %s', [PythonReprStr(Name)]));
    WsgiAssertW(not ((System.Length(Name) > 0) and
      ((Name[System.Length(Name)] = '-') or
        (Name[System.Length(Name)] = '_'))), Format(
      'Names may not end in ''-'' or ''_'': %s',
      [PythonReprStr(Name)]));
    BadChar := '';
    for J := 1 to System.Length(Value) do
      if (Byte(Value[J]) < 32) and (Byte(Value[J]) <> 9) then
      begin
        BadChar := Value[J];
        Break;
      end;
    if BadChar <> '' then
      WsgiAssertW(False, Format(
        'Bad header value: %s (bad char: %s)',
        [PythonReprStr(Value), PythonReprStr(BadChar)]));
  end;
end;

procedure WsgiCheckContentType(const Status: string;
  const Headers: TWsgiHeaderPairs);
var
  CodeStr: string;
  CodeInt, I: Integer;
  CI: Int64;
begin
  CodeStr := WsgiSplitFirstWord(Status);
  if not WsgiParseIntStrict(CodeStr, CI) then
    WsgiRaiseIntError(CodeStr);
  CodeInt := Integer(CI);
  for I := 0 to High(Headers) do
    if LowerAsciiW(Headers[I].Name) = 'content-type' then
    begin
      if (CodeInt <> 204) and (CodeInt <> 304) then
        Exit;
      WsgiAssertW(False, Format(
        'Content-Type header found in a %d response, which ' +
        'must not return content.', [CodeInt]));
    end;
  if (CodeInt <> 204) and (CodeInt <> 304) then
    WsgiAssertW(False, Format(
      'No Content-Type header found in headers (%s)',
      [WsgiHeadersRepr(Headers)]));
end;

{ ---- stream wrappers ---- }

constructor TInputWrapper.CreateInner(Inner: TStream);
begin
  inherited Create;
  FInner := Inner;
end;

function TInputWrapper.Read(var Buffer;
  Count: Longint): Longint;
begin
  Result := FInner.Read(Buffer, Count);
end;

function TInputWrapper.Write(const Buffer;
  Count: Longint): Longint;
begin
  Result := 0;
  raise EWsgiAssertError.Create(
    'input is not writable');
end;

function TInputWrapper.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  Result := 0;
  raise EWsgiAssertError.Create(
    'input does not support seek');
end;

function TInputWrapper.Readline(MaxSize: Integer = -1): string;
var
  Ch: array[0..0] of Byte;
  N: Integer;
begin
  Result := '';
  while True do
  begin
    if (MaxSize >= 0) and
      (System.Length(Result) >= MaxSize) then
      Break;
    N := Integer(FInner.Read(Ch[0], 1));
    if N <= 0 then
      Break;
    Result := Result + Chr(Ch[0]);
    if Ch[0] = 10 then
      Break;
  end;
end;

function TInputWrapper.Readlines(
  MaxSize: Integer = -1): TStringArray;
var
  Line: string;
  Total: Integer;
begin
  Result := nil;
  Total := 0;
  while True do
  begin
    Line := Readline(MaxSize);
    if Line = '' then
      Break;
    SetLength(Result, System.Length(Result) + 1);
    Result[High(Result)] := Line;
    Inc(Total, System.Length(Line));
    if (MaxSize >= 0) and (Total >= MaxSize) then
      Break;
  end;
end;

procedure TInputWrapper.CloseIt;
begin
  raise EWsgiAssertError.Create(
    'input.close() must not be called');
end;

constructor TErrorWrapper.CreateInner(Inner: TStream);
begin
  inherited Create;
  FInner := Inner;
end;

function TErrorWrapper.Read(var Buffer;
  Count: Longint): Longint;
begin
  Result := 0;
  raise EWsgiAssertError.Create(
    'errors is not readable');
end;

function TErrorWrapper.Write(const Buffer;
  Count: Longint): Longint;
begin
  Result := FInner.Write(Buffer, Count);
end;

function TErrorWrapper.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  Result := 0;
  raise EWsgiAssertError.Create(
    'errors does not support seek');
end;

procedure TErrorWrapper.WriteString(const S: string);
var
  B: TByteArray;
  I: Integer;
begin
  SetLength(B, System.Length(S));
  for I := 1 to System.Length(S) do
    B[I - 1] := Byte(S[I]);
  if System.Length(B) > 0 then
    FInner.Write(B[0], System.Length(B));
end;

procedure TErrorWrapper.FlushIt;
begin
end;

procedure TErrorWrapper.CloseIt;
begin
  raise EWsgiAssertError.Create(
    'errors.close() must not be called');
end;

{ ---- validator ---- }

constructor TWsgiValidator.CreateValidator(
  App: TWsgiAppMethod);
begin
  inherited Create;
  FInnerApp := App;
  FWarnings := nil;
  FSRStarted := False;
end;

procedure TWsgiValidator.AddWarning(const Msg: string);
begin
  SetLength(FWarnings, System.Length(FWarnings) + 1);
  FWarnings[High(FWarnings)] := Msg;
end;

procedure TWsgiValidator.WriteChecked(const Data: string);
begin
  FRealWrite(Data);
end;

function TWsgiValidator.StartResponseWrapper(
  const Status: string;
  const Headers: TWsgiHeaderPairs;
  HasExcInfo: Boolean): TWsgiWriteMethod;
begin
  WsgiCheckStatus(Status, FWarnings);
  WsgiCheckHeaders(Headers);
  WsgiCheckContentType(Status, Headers);
  FSRStarted := True;
  FRealWrite := FRealSR(Status, Headers, HasExcInfo);
  Result := @Self.WriteChecked;
end;

procedure TWsgiValidator.LintApp(Env: TWsgiEnviron;
  StartResponse: TWsgiStartResponseMethod;
  out Result: TWsgiResult);
var
  InStream, ErrStream: TStream;
begin
  WsgiCheckEnviron(Env, FWarnings);
  InStream := Env.GetStream('wsgi.input');
  ErrStream := Env.GetStream('wsgi.errors');
  Env.SetStream('wsgi.input',
    TInputWrapper.CreateInner(InStream), True);
  Env.SetStream('wsgi.errors',
    TErrorWrapper.CreateInner(ErrStream), True);
  FSRStarted := False;
  FRealSR := StartResponse;
  FInnerApp(Env, @Self.StartResponseWrapper, Result);
  Result.NoContentLength := True;
  if (not Result.KindFile) and
    (System.Length(Result.Lines) > 0) and
    (not FSRStarted) then
    raise EWsgiAssertError.Create(
      'The application returns and we started iterating over ' +
      'its body, but start_response has not yet been called');
end;

end.
