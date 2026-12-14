unit Nntplib;

{ Nntplib - Pascal port of CPython 3.12 Lib/nntplib.py
  (NNTP client) over an injected control TStream: the
  role of CPython's sock.makefile('rwb').

  Deviations:
  - No socket creation (connect to a host) and no
    NNTP_SSL/STARTTLS (TLS backend): construct over a
    connected stream; the constructor performs the
    welcome + CAPABILITIES exchange like CPython's
    __init__/_base_init (without readermode handling
    unless requested via Readermode parameter).
  - The `file` output redirection parameters of the
    long-response commands are not ported; lines are
    always returned (CPython's default file=None path).
  - post/ihave take pre-split data lines; usenetrc
    lookup is not performed (login with explicit user;
    an empty user raises ValueError like CPython's
    usenetrc=False path). NewGroups/NewNews have both
    preformatted-string forms and component forms
    (NewGroupsAt/NewNewsAt, using _unparse_datetime
    semantics keyed on the negotiated version).
  - decode_header is not ported (needs email.header);
    StartTls sends STARTTLS and, on a 382 reply, raises
    NNTPError for the missing TLS backend.
  - Message bodies are byte strings; _longcmdstring
    decoding is byte-preserving (encoding/errors fields
    are stored but decoding is identity on bytes).
  - Text is byte strings (UTF-8 assumed for str).
  - XHDR lines not matching ^[0-9]+ are returned as
    (whole line, '') pairs; CPython returns the bare
    line string in the list. Empty additional overview
    tokens yield '' where CPython yields None.
  - Pascal-ergonomic additions (no logic): CloseWithQuit,
    OverviewValue/OverviewHasField dict-style accessors. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ENNTPError = class(Exception)
  public
    Response: string;
    constructor CreateResp(const Msg: string);
  end;
  ENNTPReplyError = class(ENNTPError);
  ENNTPTemporaryError = class(ENNTPError);
  ENNTPPermanentError = class(ENNTPError);
  ENNTPProtocolError = class(ENNTPError);
  ENNTPDataError = class(ENNTPError);
  ENNTPValueError = class(ENNTPError);
  ENNTPIndexError = class(ENNTPError);
  ENNTPEOFError = class(ENNTPError);

const
  NNTP_PORT = 119;
  NNTP_SSL_PORT = 563;
  NntpMaxLine = 8192;

type
  TGroupInfo = record
    Group: string;
    Last: string;
    First: string;
    Flag: string;
  end;
  TGroupInfoArray = array of TGroupInfo;

  TArticleInfo = record
    Resp: string;
    Number: Integer;
    MessageId: string;
    Lines: TStringArray;
  end;

  TOverviewEntry = record
    Number: Int64;
    Keys: TStringArray;
    Values: TStringArray;
  end;
  TOverviewArray = array of TOverviewEntry;

  TNntpCaps = record
    Keys: TStringArray;
    Values: array of TStringArray;
  end;

  TGroupResult = record
    Resp: string;
    Count: Integer;
    First: Integer;
    Last: Integer;
    Name: string;
  end;

  TStatResultN = record
    Resp: string;
    ArtNum: Integer;
    MessageId: string;
  end;

  TDateTimeParts = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
  end;

  TNntpClient = class
  private
    FStream: TStream;
    FBuf: TByteArray;
    FHead: Integer;
    FEof: Boolean;
    FDebugging: Integer;
    FWelcome: string;
    FEncoding: string;
    FErrors: string;
    FVersion: Integer;
    FImplementation: string;
    FCaps: TNntpCaps;
    FCapsLoaded: Boolean;
    FOverviewFmt: TStringArray;
    FOverviewFmtCached: Boolean;
    FAuthenticated: Boolean;
    FReaderModeAfterAuth: Boolean;
    FGroupName: string;
    FClosed: Boolean;
    function CapsHas(const Name: string): Boolean;
    function FillOnce: Boolean;
    function ReadRawLineBytes(MaxLen: Integer): string;
    procedure WriteAll(const Data: TByteArray);
    procedure PutLineB(const Line: string);
    procedure PutCmdStr(const Line: string);
    function GetLineB(StripCrlf: Boolean): string;
    function GetResp: string;
    function GetLongRespBytes(out Resp: string;
      out Lines: TStringArray): Boolean;
    function ShortCmd(const Line: string): string;
    function LongCmdLines(const Line: string;
      out Resp: string): TStringArray;
    function LongCmdStr(const Line: string;
      out Resp: string): TStringArray;
    function ParseStatResp(const Resp: string): TStatResultN;
    function StatCmd(const Line: string): TStatResultN;
    function ArtCmd(const Line: string): TArticleInfo;
    function GetOverviewFmt: TStringArray;
    procedure SetReaderMode;
    function UnparseDateTime(const Y, Mo, D, H, Mi, S: Integer;
      out DateStr, TimeStr: string): Boolean;
    function PostInternal(const Cmd: string;
      const DataLines: TStringArray): string;
  public
    constructor Create(Stream: TStream;
      const User: string = '';
      const Password: string = '';
      Readermode: Boolean = False;
      const Encoding: string = 'utf-8');
    destructor Destroy; override;
    property Welcome: string read FWelcome;
    property NntpVersion: Integer read FVersion;
    property NntpImplementation: string read FImplementation;
    property Authenticated: Boolean read FAuthenticated;
    property EncodingName: string read FEncoding write FEncoding;
    function GetWelcome: string;
    procedure SetDebuglevel(Level: Integer);
    function GetCapabilities: TNntpCaps;
    function Capabilities(out Resp: string): TNntpCaps;
    function NewGroups(const DateStr, TimeStr: string;
      out Resp: string): TGroupInfoArray;
    function NewGroupsAt(Y, Mo, D, H, Mi, S: Integer;
      out Resp: string): TGroupInfoArray;
    function NewNews(const Group: string;
      const DateStr, TimeStr: string;
      out Resp: string): TStringArray;
    function NewNewsAt(const Group: string;
      Y, Mo, D, H, Mi, S: Integer;
      out Resp: string): TStringArray;
    function ListGroups(
      out Resp: string;
      const GroupPattern: string = ''): TGroupInfoArray;
    function Description(const Group: string): string;
    function Descriptions(const GroupPattern: string;
      out Resp: string;
      out Groups: TStringArray;
      out Descs: TStringArray): Boolean;
    function Group(const Name: string): TGroupResult;
    function Help(out Resp: string): TStringArray;
    function Stat(const MessageSpec: string = ''): TStatResultN;
    function Next: TStatResultN;
    function Last: TStatResultN;
    function Head(const MessageSpec: string = ''): TArticleInfo;
    function Body(const MessageSpec: string = ''): TArticleInfo;
    function Article(const MessageSpec: string = ''): TArticleInfo;
    function Slave: string;
    function Xhdr(const Hdr, Str: string;
      out Resp: string;
      out Nums: TStringArray;
      out Vals: TStringArray): Boolean;
    function Xover(Start, EndNum: Integer;
      out Resp: string): TOverviewArray;
    function OverRange(Start, EndNum: Integer): TOverviewArray;
    function OverId(const MessageSpec: string): TOverviewArray;
    function OverCurrent: TOverviewArray;
    function Date(out Resp: string): TDateTimeParts;
    function Post(const DataLines: TStringArray): string;
    function Ihave(const MessageId: string;
      const DataLines: TStringArray): string;
    function Quit: string;
    procedure Close;
    procedure CloseWithQuit;
    function Login(const User: string = '';
      const Password: string = ''): Boolean;
    function StartTls: string;
  end;

function OverviewValue(const E: TOverviewEntry;
  const Field: string): string;
function OverviewHasField(const E: TOverviewEntry;
  const Field: string): Boolean;

implementation

uses
  StringX, Codecs;

constructor ENNTPError.CreateResp(const Msg: string);
begin
  inherited Create(Msg);
  if Msg = '' then
    Response := 'No response given'
  else
    Response := Msg;
end;

function StrToBytesN(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrN(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function TrimWsN(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := System.Length(S);
  while (A <= B) and (S[A] in [' ', #9]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function LowerAsciiN(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to System.Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function ParseIntNN(const S: string;
  out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
begin
  Result := False;
  V := 0;
  T := TrimWsN(S);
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

procedure RaiseIntError(const S: string);
begin
  raise ENNTPValueError.CreateResp(Format(
    'invalid literal for int() with base 10: %s',
    [PythonReprStr(S)]));
end;

function SplitWsNN(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] in [' ', #9]) then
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

function SplitLinesNN(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] = #10) then
    begin
      if I <= System.Length(S) then
      begin
        SetLength(Result, System.Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else if S[I] <> #13 then
      Cur := Cur + S[I];
  end;
end;

{ ---- client core I/O ---- }

constructor TNntpClient.Create(Stream: TStream;
  const User: string = '';
  const Password: string = '';
  Readermode: Boolean = False;
  const Encoding: string = 'utf-8');
begin
  inherited Create;
  FStream := Stream;
  FBuf := nil;
  FHead := 0;
  FEof := False;
  FDebugging := 0;
  FWelcome := '';
  FEncoding := Encoding;
  FErrors := 'surrogateescape';
  FVersion := 1;
  FImplementation := '';
  FCaps.Keys := nil;
  FCaps.Values := nil;
  FCapsLoaded := False;
  FOverviewFmt := nil;
  FOverviewFmtCached := False;
  FAuthenticated := False;
  FReaderModeAfterAuth := False;
  FGroupName := '';
  FClosed := False;
  FWelcome := GetResp;
  GetCapabilities;
  if Readermode and (not CapsHas('READER')) then
  begin
    SetReaderMode;
    if not FReaderModeAfterAuth then
    begin
      FCapsLoaded := False;
      GetCapabilities;
    end;
  end;
  if User <> '' then
    Login(User, Password);
end;

destructor TNntpClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TNntpClient.FillOnce: Boolean;
var
  Tmp: TByteArray;
  N, AvailNow: Integer;
begin
  Result := False;
  if FEof then
    Exit;
  if FHead > 0 then
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow > 0 then
      Move(FBuf[FHead], FBuf[0], AvailNow);
    SetLength(FBuf, AvailNow);
    FHead := 0;
  end;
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

function TNntpClient.ReadRawLineBytes(MaxLen: Integer): string;
var
  Out: TByteArray;
  AvailNow, Take, I, ScanEnd: Integer;
  Found: Boolean;
begin
  Result := '';
  Out := nil;
  if MaxLen = 0 then
    Exit('');
  while True do
  begin
    AvailNow := System.Length(FBuf) - FHead;
    if AvailNow = 0 then
      if not FillOnce then
        Break;
    AvailNow := System.Length(FBuf) - FHead;
    ScanEnd := System.Length(FBuf);
    if (MaxLen > 0) and
      (FHead + (MaxLen - System.Length(Out)) < ScanEnd) then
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
    if (MaxLen > 0) and
      (System.Length(Out) >= MaxLen) then
      Break;
  end;
  Result := BytesToStrN(Out);
end;

procedure TNntpClient.WriteAll(const Data: TByteArray);
begin
  if System.Length(Data) > 0 then
    FStream.Write(Data[0], System.Length(Data));
end;

procedure TNntpClient.PutLineB(const Line: string);
var
  Data: TByteArray;
begin
  Data := StrToBytesN(Line + #13#10);
  if FDebugging > 1 then
  begin
    WriteLn('*put* ', PythonReprStr(Line + #13#10));
    Flush(Output);
  end;
  WriteAll(Data);
end;

procedure TNntpClient.PutCmdStr(const Line: string);
begin
  if FDebugging <> 0 then
  begin
    WriteLn('*cmd* ', PythonReprStr(Line));
    Flush(Output);
  end;
  PutLineB(Line);
end;

function TNntpClient.GetLineB(StripCrlf: Boolean): string;
var
  Line: string;
begin
  Line := ReadRawLineBytes(NntpMaxLine + 1);
  if System.Length(Line) > NntpMaxLine then
    raise ENNTPDataError.CreateResp('line too long');
  if FDebugging > 1 then
  begin
    WriteLn('*get* ', PythonReprStr(Line));
    Flush(Output);
  end;
  if Line = '' then
    raise ENNTPEOFError.CreateResp('');
  if StripCrlf then
  begin
    if (System.Length(Line) >= 2) and
      (Copy(Line, System.Length(Line) - 1, 2) = #13#10) then
      Result := Copy(Line, 1, System.Length(Line) - 2)
    else if (System.Length(Line) >= 1) and
      (Line[System.Length(Line)] in [#13, #10]) then
      Result := Copy(Line, 1, System.Length(Line) - 1)
    else
      Result := Line;
  end
  else
    Result := Line;
end;

function TNntpClient.GetResp: string;
var
  C: Char;
begin
  Result := GetLineB(True);
  if FDebugging <> 0 then
  begin
    WriteLn('*resp* ', PythonReprStr(Result));
    Flush(Output);
  end;
  if Result = '' then
    raise ENNTPProtocolError.CreateResp(Result);
  C := Result[1];
  if C = '4' then
    raise ENNTPTemporaryError.CreateResp(Result);
  if C = '5' then
    raise ENNTPPermanentError.CreateResp(Result);
  if (C <> '1') and (C <> '2') and (C <> '3') then
    raise ENNTPProtocolError.CreateResp(Result);
end;

function IsLongRespCode(const Code3: string): Boolean;
begin
  Result := (Code3 = '100') or (Code3 = '101') or
    (Code3 = '211') or (Code3 = '215') or
    (Code3 = '220') or (Code3 = '221') or
    (Code3 = '222') or (Code3 = '224') or
    (Code3 = '225') or (Code3 = '230') or
    (Code3 = '231') or (Code3 = '282');
end;

function TNntpClient.GetLongRespBytes(out Resp: string;
  out Lines: TStringArray): Boolean;
var
  Line: string;
begin
  Resp := GetResp;
  Lines := nil;
  if not IsLongRespCode(Copy(Resp, 1, 3)) then
    raise ENNTPReplyError.CreateResp(Resp);
  while True do
  begin
    Line := GetLineB(True);
    if Line = '.' then
      Break;
    if (System.Length(Line) >= 2) and
      (Copy(Line, 1, 2) = '..') then
      Line := Copy(Line, 2, System.Length(Line) - 1);
    SetLength(Lines, System.Length(Lines) + 1);
    Lines[High(Lines)] := Line;
  end;
  Result := True;
end;

function TNntpClient.ShortCmd(const Line: string): string;
begin
  PutCmdStr(Line);
  Result := GetResp;
end;

function TNntpClient.LongCmdLines(const Line: string;
  out Resp: string): TStringArray;
begin
  PutCmdStr(Line);
  GetLongRespBytes(Resp, Result);
end;

function TNntpClient.LongCmdStr(const Line: string;
  out Resp: string): TStringArray;
begin
  Result := LongCmdLines(Line, Resp);
end;

function TNntpClient.GetWelcome: string;
begin
  if FDebugging <> 0 then
  begin
    WriteLn('*welcome* ', PythonReprStr(FWelcome));
    Flush(Output);
  end;
  Result := FWelcome;
end;

procedure TNntpClient.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

function CapsHasKey(Caps: TNntpCaps;
  const Name: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Caps.Keys) do
    if Caps.Keys[I] = Name then
      Exit(True);
end;

function TNntpClient.CapsHas(const Name: string): Boolean;
begin
  Result := CapsHasKey(FCaps, Name);
end;

function JoinWsNN(const A: TStringArray): string; forward;

function TNntpClient.GetCapabilities: TNntpCaps;
var
  Resp: string;
  Lines: TStringArray;
  I, J: Integer;
  Toks: TStringArray;
  VerMax: Integer;
  V: Int64;
begin
  if FCapsLoaded then
  begin
    Result := FCaps;
    Exit;
  end;
  FVersion := 1;
  FImplementation := '';
  FCaps.Keys := nil;
  FCaps.Values := nil;
  try
    Resp := '';
    Lines := LongCmdStr('CAPABILITIES', Resp);
  except
    on E: ENNTPPermanentError do
    begin
      FCapsLoaded := True;
      Result := FCaps;
      Exit;
    end;
    on E: ENNTPTemporaryError do
    begin
      FCapsLoaded := True;
      Result := FCaps;
      Exit;
    end;
  end;
  for I := 0 to High(Lines) do
  begin
    Toks := SplitWsNN(Lines[I]);
    if System.Length(Toks) = 0 then
      Continue;
    SetLength(FCaps.Keys, System.Length(FCaps.Keys) + 1);
    SetLength(FCaps.Values, System.Length(FCaps.Values) + 1);
    FCaps.Keys[High(FCaps.Keys)] := Toks[0];
    if System.Length(Toks) > 1 then
    begin
      SetLength(FCaps.Values[High(FCaps.Values)],
        System.Length(Toks) - 1);
      for J := 1 to System.Length(Toks) - 1 do
        FCaps.Values[High(FCaps.Values)][J - 1] := Toks[J];
    end
    else
      FCaps.Values[High(FCaps.Values)] := nil;
  end;
  FCapsLoaded := True;
  if CapsHasKey(FCaps, 'VERSION') then
  begin
    VerMax := 0;
    I := 0;
    while FCaps.Keys[I] <> 'VERSION' do
      Inc(I);
    for J := 0 to High(FCaps.Values[I]) do
    begin
      if not ParseIntNN(FCaps.Values[I][J], V) then
        RaiseIntError(FCaps.Values[I][J]);
      if V > VerMax then
        VerMax := Integer(V);
    end;
    FVersion := VerMax;
  end;
  if CapsHasKey(FCaps, 'IMPLEMENTATION') then
  begin
    I := 0;
    while FCaps.Keys[I] <> 'IMPLEMENTATION' do
      Inc(I);
    FImplementation := JoinWsNN(FCaps.Values[I]);
  end;
  Result := FCaps;
end;

function JoinWsNN(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + A[I];
  end;
end;

function TNntpClient.Capabilities(out Resp: string): TNntpCaps;
var
  Lines: TStringArray;
  I: Integer;
  Toks: TStringArray;
begin
  Lines := LongCmdStr('CAPABILITIES', Resp);
  Result.Keys := nil;
  Result.Values := nil;
  for I := 0 to High(Lines) do
  begin
    Toks := SplitWsNN(Lines[I]);
    if System.Length(Toks) = 0 then
      Continue;
    SetLength(Result.Keys, System.Length(Result.Keys) + 1);
    SetLength(Result.Values, System.Length(Result.Values) + 1);
    Result.Keys[High(Result.Keys)] := Toks[0];
    if System.Length(Toks) > 1 then
      Result.Values[High(Result.Values)] :=
        Copy(Toks, 1, System.Length(Toks) - 1)
    else
      Result.Values[High(Result.Values)] := nil;
  end;
end;

function Pad2N(V: Integer): string;
begin
  Result := Chr(48 + (V div 10) mod 10) +
    Chr(48 + V mod 10);
end;

function Pad4N(V: Integer): string;
begin
  Result := Chr(48 + (V div 1000) mod 10) +
    Chr(48 + (V div 100) mod 10) +
    Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;

function TNntpClient.UnparseDateTime(const Y, Mo, D, H, Mi, S: Integer;
  out DateStr, TimeStr: string): Boolean;
begin
  TimeStr := Pad2N(H) + Pad2N(Mi) + Pad2N(S);
  if FVersion < 2 then
    DateStr := Pad2N(Y mod 100) + Pad2N(Mo) + Pad2N(D)
  else
    DateStr := Pad4N(Y) + Pad2N(Mo) + Pad2N(D);
  Result := True;
end;

function ParseGroupLine(const Line: string;
  out Info: TGroupInfo): Boolean;
var
  Toks: TStringArray;
begin
  Info.Group := '';
  Info.Last := '';
  Info.First := '';
  Info.Flag := '';
  Toks := SplitWsNN(Line);
  if System.Length(Toks) < 1 then
    Exit(False);
  Info.Group := Toks[0];
  if System.Length(Toks) > 1 then
    Info.Last := Toks[1];
  if System.Length(Toks) > 2 then
    Info.First := Toks[2];
  if System.Length(Toks) > 3 then
    Info.Flag := Toks[3];
  Result := True;
end;

function TNntpClient.NewGroups(const DateStr,
  TimeStr: string;
  out Resp: string): TGroupInfoArray;
var
  Lines: TStringArray;
  I: Integer;
  Info: TGroupInfo;
begin
  Lines := LongCmdStr(Format('NEWGROUPS %s %s',
    [DateStr, TimeStr]), Resp);
  Result := nil;
  for I := 0 to High(Lines) do
    if ParseGroupLine(Lines[I], Info) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
end;

function TNntpClient.NewGroupsAt(Y, Mo, D, H, Mi, S: Integer;
  out Resp: string): TGroupInfoArray;
var
  DateStr, TimeStr: string;
begin
  UnparseDateTime(Y, Mo, D, H, Mi, S, DateStr, TimeStr);
  Result := NewGroups(DateStr, TimeStr, Resp);
end;

function TNntpClient.NewNews(const Group: string;
  const DateStr, TimeStr: string;
  out Resp: string): TStringArray;
begin
  Result := LongCmdStr(Format('NEWNEWS %s %s %s',
    [Group, DateStr, TimeStr]), Resp);
end;

function TNntpClient.NewNewsAt(const Group: string;
  Y, Mo, D, H, Mi, S: Integer;
  out Resp: string): TStringArray;
var
  DateStr, TimeStr: string;
begin
  UnparseDateTime(Y, Mo, D, H, Mi, S, DateStr, TimeStr);
  Result := NewNews(Group, DateStr, TimeStr, Resp);
end;

function TNntpClient.ListGroups(
  out Resp: string;
  const GroupPattern: string = ''): TGroupInfoArray;
var
  Lines: TStringArray;
  Cmd: string;
  I: Integer;
  Info: TGroupInfo;
begin
  if GroupPattern <> '' then
    Cmd := 'LIST ACTIVE ' + GroupPattern
  else
    Cmd := 'LIST';
  Lines := LongCmdStr(Cmd, Resp);
  Result := nil;
  for I := 0 to High(Lines) do
    if ParseGroupLine(Lines[I], Info) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
end;

function TNntpClient.Description(const Group: string): string;
var
  Resp: string;
  Groups, Descs: TStringArray;
begin
  if Descriptions(Group, Resp, Groups, Descs) and
    (System.Length(Descs) > 0) then
    Result := Descs[0]
  else
    Result := '';
end;

function TNntpClient.Descriptions(const GroupPattern: string;
  out Resp: string;
  out Groups: TStringArray;
  out Descs: TStringArray): Boolean;
var
  Lines: TStringArray;
  I, P: Integer;
  Line, GName, Desc: string;
begin
  Result := False;
  Groups := nil;
  Descs := nil;
  Lines := LongCmdStr('LIST NEWSGROUPS ' + GroupPattern, Resp);
  if Copy(Resp, 1, 3) <> '215' then
    Lines := LongCmdStr('XGTITLE ' + GroupPattern, Resp);
  for I := 0 to High(Lines) do
  begin
    Line := TrimWsN(Lines[I]);
    P := 1;
    while (P <= System.Length(Line)) and
      (Line[P] <> ' ') and (Line[P] <> #9) do
      Inc(P);
    if P > System.Length(Line) then
      Continue;
    GName := Copy(Line, 1, P - 1);
    while (P <= System.Length(Line)) and
      (Line[P] in [' ', #9]) do
      Inc(P);
    Desc := Copy(Line, P, System.Length(Line) - P + 1);
    SetLength(Groups, System.Length(Groups) + 1);
    SetLength(Descs, System.Length(Descs) + 1);
    Groups[High(Groups)] := GName;
    Descs[High(Descs)] := Desc;
  end;
  Result := True;
end;

function TNntpClient.Group(const Name: string): TGroupResult;
var
  Resp: string;
  Words: TStringArray;
  CntV, FstV, LstV: Int64;
begin
  Resp := ShortCmd('GROUP ' + Name);
  if Copy(Resp, 1, 3) <> '211' then
    raise ENNTPReplyError.CreateResp(Resp);
  Words := SplitWsNN(Resp);
  CntV := 0;
  FstV := 0;
  LstV := 0;
  Result.Name := Name;
  if System.Length(Words) > 1 then
  begin
    if not ParseIntNN(Words[1], CntV) then
      RaiseIntError(Words[1]);
    if System.Length(Words) > 2 then
    begin
      if not ParseIntNN(Words[2], FstV) then
        RaiseIntError(Words[2]);
      if System.Length(Words) > 3 then
      begin
        if not ParseIntNN(Words[3], LstV) then
          RaiseIntError(Words[3]);
        if System.Length(Words) > 4 then
          Result.Name := LowerAsciiN(Words[4]);
      end;
    end;
  end;
  Result.Resp := Resp;
  Result.Count := Integer(CntV);
  Result.First := Integer(FstV);
  Result.Last := Integer(LstV);
  FGroupName := Result.Name;
end;

function TNntpClient.Help(out Resp: string): TStringArray;
begin
  Result := LongCmdStr('HELP', Resp);
end;

function TNntpClient.ParseStatResp(
  const Resp: string): TStatResultN;
var
  Words: TStringArray;
  V: Int64;
begin
  if Copy(Resp, 1, 2) <> '22' then
    raise ENNTPReplyError.CreateResp(Resp);
  Words := SplitWsNN(Resp);
  if System.Length(Words) < 2 then
    raise ENNTPIndexError.CreateResp(
      'list index out of range');
  if not ParseIntNN(Words[1], V) then
    RaiseIntError(Words[1]);
  if System.Length(Words) < 3 then
    raise ENNTPIndexError.CreateResp(
      'list index out of range');
  Result.Resp := Resp;
  Result.ArtNum := Integer(V);
  Result.MessageId := Words[2];
end;

function TNntpClient.StatCmd(const Line: string): TStatResultN;
begin
  Result := ParseStatResp(ShortCmd(Line));
end;

function TNntpClient.Stat(const MessageSpec: string = ''): TStatResultN;
begin
  if MessageSpec <> '' then
    Result := StatCmd('STAT ' + MessageSpec)
  else
    Result := StatCmd('STAT');
end;

function TNntpClient.Next: TStatResultN;
begin
  Result := StatCmd('NEXT');
end;

function TNntpClient.Last: TStatResultN;
begin
  Result := StatCmd('LAST');
end;

function TNntpClient.ArtCmd(const Line: string): TArticleInfo;
var
  Resp: string;
  Lines: TStringArray;
  SR: TStatResultN;
begin
  Lines := LongCmdLines(Line, Resp);
  SR := ParseStatResp(Resp);
  Result.Resp := Resp;
  Result.Number := SR.ArtNum;
  Result.MessageId := SR.MessageId;
  Result.Lines := Lines;
end;

function TNntpClient.Head(const MessageSpec: string = ''): TArticleInfo;
begin
  if MessageSpec <> '' then
    Result := ArtCmd('HEAD ' + MessageSpec)
  else
    Result := ArtCmd('HEAD');
end;

function TNntpClient.Body(const MessageSpec: string = ''): TArticleInfo;
begin
  if MessageSpec <> '' then
    Result := ArtCmd('BODY ' + MessageSpec)
  else
    Result := ArtCmd('BODY');
end;

function TNntpClient.Article(const MessageSpec: string = ''): TArticleInfo;
begin
  if MessageSpec <> '' then
    Result := ArtCmd('ARTICLE ' + MessageSpec)
  else
    Result := ArtCmd('ARTICLE');
end;

function TNntpClient.Slave: string;
begin
  Result := ShortCmd('SLAVE');
end;

function TNntpClient.Xhdr(const Hdr, Str: string;
  out Resp: string;
  out Nums: TStringArray;
  out Vals: TStringArray): Boolean;
var
  Lines: TStringArray;
  I, J: Integer;
  Line, Num, Val: string;
begin
  Lines := LongCmdStr(Format('XHDR %s %s', [Hdr, Str]), Resp);
  Nums := nil;
  Vals := nil;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    J := 1;
    Num := '';
    while (J <= System.Length(Line)) and
      (Line[J] >= '0') and (Line[J] <= '9') do
    begin
      Num := Num + Line[J];
      Inc(J);
    end;
    if Num = '' then
    begin
      SetLength(Nums, System.Length(Nums) + 1);
      SetLength(Vals, System.Length(Vals) + 1);
      Nums[High(Nums)] := Line;
      Vals[High(Vals)] := '';
      Continue;
    end;
    if (J <= System.Length(Line)) and (Line[J] = ' ') then
      Inc(J);
    Val := Copy(Line, J, System.Length(Line) - J + 1);
    if (System.Length(Val) > 0) and
      (Val[System.Length(Val)] = #10) then
      SetLength(Val, System.Length(Val) - 1);
    SetLength(Nums, System.Length(Nums) + 1);
    SetLength(Vals, System.Length(Vals) + 1);
    Nums[High(Nums)] := Num;
    Vals[High(Vals)] := Val;
  end;
  Result := True;
end;

function DefaultOverviewFmt: TStringArray;
begin
  Result := nil;
  SetLength(Result, 7);
  Result[0] := 'subject';
  Result[1] := 'from';
  Result[2] := 'date';
  Result[3] := 'message-id';
  Result[4] := 'references';
  Result[5] := ':bytes';
  Result[6] := ':lines';
end;

function TNntpClient.GetOverviewFmt: TStringArray;
var
  Resp: string;
  Lines: TStringArray;
  I: Integer;
  Line, Name, Suffix: string;
  P: Integer;
begin
  if FOverviewFmtCached then
  begin
    Result := System.Copy(FOverviewFmt);
    Exit;
  end;
  try
    Lines := LongCmdStr('LIST OVERVIEW.FMT', Resp);
    FOverviewFmt := nil;
    for I := 0 to High(Lines) do
    begin
      Line := Lines[I];
      if (System.Length(Line) > 0) and (Line[1] = ':') then
      begin
        P := Pos(':', Copy(Line, 2, System.Length(Line) - 1));
        if P > 0 then
          Name := ':' + Copy(Line, 2, P - 1)
        else
          Name := Line;
      end
      else
      begin
        P := Pos(':', Line);
        if P > 0 then
          Name := Copy(Line, 1, P - 1)
        else
          Name := Line;
      end;
      Name := LowerAsciiN(Name);
      if Name = 'bytes' then
        Name := ':bytes'
      else if Name = 'lines' then
        Name := ':lines';
      SetLength(FOverviewFmt, System.Length(FOverviewFmt) + 1);
      FOverviewFmt[High(FOverviewFmt)] := Name;
    end;
    if System.Length(FOverviewFmt) <
      System.Length(DefaultOverviewFmt) then
      raise ENNTPDataError.CreateResp(
        'LIST OVERVIEW.FMT response too short');
    for I := 0 to High(DefaultOverviewFmt) do
      if FOverviewFmt[I] <> DefaultOverviewFmt[I] then
        raise ENNTPDataError.CreateResp(
          'LIST OVERVIEW.FMT redefines default fields');
  except
    on E: ENNTPPermanentError do
      FOverviewFmt := DefaultOverviewFmt;
  end;
  FOverviewFmtCached := True;
  Result := System.Copy(FOverviewFmt);
end;

function SplitTabNN(const S: string): TStringArray; forward;

function ParseOverviewLines(const Lines: TStringArray;
  const Fmt: TStringArray): TOverviewArray;
var
  I, J, K: Integer;
  Toks: TStringArray;
  Line, Tok, Hdr: string;
  V64: Int64;
  Entry: TOverviewEntry;
  Defaults: TStringArray;
begin
  Result := nil;
  Defaults := DefaultOverviewFmt;
  SetLength(Result, System.Length(Lines));
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    Toks := SplitTabNN(Line);
    Entry.Number := 0;
    Entry.Keys := nil;
    Entry.Values := nil;
    if System.Length(Toks) > 0 then
    begin
      if not ParseIntNN(Toks[0], V64) then
        RaiseIntError(Toks[0]);
      Entry.Number := V64;
    end;
    for J := 1 to High(Toks) do
    begin
      K := J - 1;
      if K >= System.Length(Fmt) then
        Continue;
      Tok := Toks[J];
      if (K >= System.Length(Defaults)) and
        (System.Length(Fmt[K]) = 0) then
        Continue;
      if (K >= System.Length(Defaults)) and
        (Fmt[K][1] <> ':') then
      begin
        Hdr := Fmt[K] + ': ';
        if (Tok <> '') and
          (LowerAsciiN(Copy(Tok, 1, System.Length(Hdr))) <> Hdr) then
          raise ENNTPDataError.CreateResp(
            'OVER/XOVER response doesn''t include names of additional headers');
        if Tok <> '' then
          Tok := Copy(Tok, System.Length(Hdr) + 1,
            System.Length(Tok) - System.Length(Hdr))
        else
          Tok := '';
      end;
      SetLength(Entry.Keys, System.Length(Entry.Keys) + 1);
      SetLength(Entry.Values, System.Length(Entry.Values) + 1);
      Entry.Keys[High(Entry.Keys)] := Fmt[K];
      Entry.Values[High(Entry.Values)] := Tok;
    end;
    Result[I] := Entry;
  end;
end;

function SplitTabNN(const S: string): TStringArray;
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  for I := 1 to System.Length(S) + 1 do
  begin
    if (I > System.Length(S)) or (S[I] = #9) then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + S[I];
  end;
end;

function TNntpClient.Xover(Start, EndNum: Integer;
  out Resp: string): TOverviewArray;
var
  Lines: TStringArray;
begin
  Lines := LongCmdStr(Format('XOVER %d-%d',
    [Start, EndNum]), Resp);
  Result := ParseOverviewLines(Lines, GetOverviewFmt);
end;

function TNntpClient.OverRange(Start,
  EndNum: Integer): TOverviewArray;
var
  Cmd, Resp: string;
  Lines: TStringArray;
begin
  if EndNum < 0 then
  begin
    if CapsHas('OVER') then
      Cmd := Format('OVER %d-', [Start])
    else
      Cmd := Format('XOVER %d-', [Start]);
  end
  else if CapsHas('OVER') then
    Cmd := Format('OVER %d-%d', [Start, EndNum])
  else
    Cmd := Format('XOVER %d-%d', [Start, EndNum]);
  Lines := LongCmdStr(Cmd, Resp);
  Result := ParseOverviewLines(Lines, GetOverviewFmt);
end;

function TNntpClient.OverId(const MessageSpec: string): TOverviewArray;
var
  Cmd, Resp: string;
  Lines: TStringArray;
begin
  if CapsHas('OVER') then
    Cmd := 'OVER ' + MessageSpec
  else
    Cmd := 'XOVER ' + MessageSpec;
  Lines := LongCmdStr(Cmd, Resp);
  Result := ParseOverviewLines(Lines, GetOverviewFmt);
end;

function TNntpClient.OverCurrent: TOverviewArray;
var
  Cmd, Resp: string;
  Lines: TStringArray;
begin
  if CapsHas('OVER') then
    Cmd := 'OVER'
  else
    Cmd := 'XOVER';
  Lines := LongCmdStr(Cmd, Resp);
  Result := ParseOverviewLines(Lines, GetOverviewFmt);
end;

function ParseDateTime14(const DateStr: string;
  out Parts: TDateTimeParts): Boolean;
var
  DatePart, TimePart: string;
  Y, Mo, D, H, Mi, S: Int64;
begin
  Result := False;
  if System.Length(DateStr) <> 14 then
    Exit;
  DatePart := Copy(DateStr, 1, 8);
  TimePart := Copy(DateStr, 9, 6);
  if not ParseIntNN(TimePart, S) then
    Exit;
  H := 0;
  Mi := 0;
  if not ParseIntNN(Copy(TimePart, 1, 2), H) then
    Exit;
  if not ParseIntNN(Copy(TimePart, 3, 2), Mi) then
    Exit;
  if not ParseIntNN(Copy(TimePart, 5, 2), S) then
    Exit;
  if not ParseIntNN(Copy(DatePart, 1,
    System.Length(DatePart) - 4), Y) then
    Exit;
  if not ParseIntNN(Copy(DatePart,
    System.Length(DatePart) - 3, 2), Mo) then
    Exit;
  if not ParseIntNN(Copy(DatePart,
    System.Length(DatePart) - 1, 2), D) then
    Exit;
  if Y < 70 then
    Y := Y + 2000
  else if Y < 100 then
    Y := Y + 1900;
  Parts.Year := Integer(Y);
  Parts.Month := Integer(Mo);
  Parts.Day := Integer(D);
  Parts.Hour := Integer(H);
  Parts.Minute := Integer(Mi);
  Parts.Second := Integer(S);
  Result := True;
end;

function TNntpClient.Date(out Resp: string): TDateTimeParts;
var
  Elems: TStringArray;
begin
  Resp := ShortCmd('DATE');
  if Copy(Resp, 1, 3) <> '111' then
    raise ENNTPReplyError.CreateResp(Resp);
  Elems := SplitWsNN(Resp);
  if System.Length(Elems) <> 2 then
    raise ENNTPDataError.CreateResp(Resp);
  if System.Length(Elems[1]) <> 14 then
    raise ENNTPDataError.CreateResp(Resp);
  if not ParseDateTime14(Elems[1], Result) then
    RaiseIntError(Elems[1]);
end;

function TNntpClient.PostInternal(const Cmd: string;
  const DataLines: TStringArray): string;
var
  Resp: string;
  I: Integer;
  Line: string;
  Data: TByteArray;
begin
  Resp := ShortCmd(Cmd);
  if (System.Length(Resp) = 0) or (Resp[1] <> '3') then
    raise ENNTPReplyError.CreateResp(Resp);
  for I := 0 to High(DataLines) do
  begin
    Line := DataLines[I];
    if (System.Length(Line) < 2) or
      (Copy(Line, System.Length(Line) - 1, 2) <> #13#10) then
    begin
      while (System.Length(Line) > 0) and
        (Line[System.Length(Line)] in [#13, #10]) do
        SetLength(Line, System.Length(Line) - 1);
      Line := Line + #13#10;
    end;
    if (System.Length(Line) > 0) and (Line[1] = '.') then
      Line := '.' + Line;
    Data := StrToBytesN(Line);
    WriteAll(Data);
  end;
  WriteAll(StrToBytesN('.' + #13#10));
  Result := GetResp;
end;

function TNntpClient.Post(const DataLines: TStringArray): string;
begin
  Result := PostInternal('POST', DataLines);
end;

function TNntpClient.Ihave(const MessageId: string;
  const DataLines: TStringArray): string;
begin
  Result := PostInternal('IHAVE ' + MessageId, DataLines);
end;

function TNntpClient.Quit: string;
begin
  try
    Result := ShortCmd('QUIT');
  finally
    Close;
  end;
end;

procedure TNntpClient.Close;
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

procedure TNntpClient.CloseWithQuit;
begin
  try
    Quit;
  except
    on E: Exception do
      ;
  end;
  Close;
end;

function TNntpClient.Login(const User: string = '';
  const Password: string = ''): Boolean;
var
  Resp: string;
begin
  Result := False;
  if FAuthenticated then
    raise ENNTPValueError.CreateResp('Already logged in.');
  if User = '' then
    raise ENNTPValueError.CreateResp(
      'At least one of `user` and `usenetrc` must be specified');
  Resp := ShortCmd('authinfo user ' + User);
  if Copy(Resp, 1, 3) = '381' then
  begin
    if Password = '' then
      raise ENNTPReplyError.CreateResp(Resp);
    Resp := ShortCmd('authinfo pass ' + Password);
    if Copy(Resp, 1, 3) <> '281' then
      raise ENNTPPermanentError.CreateResp(Resp);
  end;
  FAuthenticated := True;
  FCapsLoaded := False;
  GetCapabilities;
  if FReaderModeAfterAuth and (not CapsHas('READER')) then
  begin
    SetReaderMode;
    FCapsLoaded := False;
    GetCapabilities;
  end;
  Result := True;
end;

procedure TNntpClient.SetReaderMode;
var
  Resp: string;
begin
  try
    Resp := ShortCmd('mode reader');
    FWelcome := Resp;
  except
    on E: ENNTPPermanentError do
      ;
    on E: ENNTPTemporaryError do
    begin
      if Copy(E.Response, 1, 3) = '480' then
        FReaderModeAfterAuth := True
      else
        raise;
    end;
  end;
end;

function TNntpClient.StartTls: string;
var
  Resp: string;
begin
  if FAuthenticated then
    raise ENNTPValueError.CreateResp(
      'TLS cannot be started after authentication.');
  Resp := ShortCmd('STARTTLS');
  if Copy(Resp, 1, 3) <> '382' then
    raise ENNTPError.CreateResp('TLS failed to start.');
  Result := Resp;
  raise ENNTPError.CreateResp(
    'STARTTLS requires TLS backend (not ported)');
end;

function OverviewValue(const E: TOverviewEntry;
  const Field: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(E.Keys) do
    if E.Keys[I] = Field then
      Exit(E.Values[I]);
end;

function OverviewHasField(const E: TOverviewEntry;
  const Field: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(E.Keys) do
    if E.Keys[I] = Field then
      Exit(True);
end;

end.
