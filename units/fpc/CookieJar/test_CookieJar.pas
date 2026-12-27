program test_CookieJar;

{ Console test runner for CookieJar. The scripts of cookiejar_goldens.inc and
  what they give come from CPython 3.12.13 (src/cookiejar_goldens.py). Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  SysUtils, Classes, Math, PyTypes, PyErrors, PyIO, HttpClient, UrlRequest,
  StringX, Warnings, TestKit, Binascii, CookieJar;

{$I cookiejar_goldens.inc}

type
  { answers each request itself, and keeps what it was asked }
  TFakeHandler = class(TBaseHandler)
  protected
    procedure Declare; override;
    function FakeOpen(Req: TUrlRequest): TUrlResponse;
  end;

var
  Folder: string;
  LastCookie: string;
  DebugText: string;

function FixedTime: Double;
begin
  Result := 1700000000.5;
end;

procedure KeepDebug(const Line: string);
var
  C: Char;
begin
  { Python shows a header that is not ASCII as an encoded word }
  if Line.StartsWith('extract_cookies') then
    for C in Line do
      if C > #127 then
      begin
        DebugText := DebugText + 'extract_cookies'#10;
        Exit;
      end;
  DebugText := DebugText + Line + #10;
end;

function Unescape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '\' then
    begin
      Inc(I);
      case S[I] of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r': Result := Result + #13;
      else
        Result := Result + S[I];
      end;
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

function Escape(const S: string): string;
begin
  Result := StringReplace(S, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '\t', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '\r', [rfReplaceAll]);
end;

function SplitAt(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ListsText(const Lists: TCookieAttrLists): string;
var
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(Lists) do
  begin
    if I > 0 then
      Result := Result + ' / ';
    for J := 0 to High(Lists[I]) do
    begin
      if J > 0 then
        Result := Result + '; ';
      Result := Result + Lists[I][J].Name + '=' + Lists[I][J].Repr;
    end;
  end;
end;

function FloatOf(const S: string): Double;
var
  F: TFormatSettings;
begin
  F := PyTypes.InvariantFloatSettings;
  Result := StrToFloat(S, F);
end;

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function MaybeNumber(Found: Boolean; V: Int64): string;
begin
  if Found then
    Result := IntToStr(V)
  else
    Result := 'None';
end;

{$IFDEF WINDOWS}
{ the jars write in the encoding of the locale, as in Python, and that is not
  UTF-8 on Windows }
procedure WriteFile(const Path, Data: string);
var
  F: TTextIOWrapper;
begin
  F := PyIO.OpenText(Path, 'w');
  try
    F.Write(Data);
  finally
    F.Free;
  end;
end;

function ReadFile(const Path: string): string;
var
  F: TTextIOWrapper;
begin
  F := PyIO.OpenText(Path);
  try
    Result := F.Read;
  finally
    F.Free;
  end;
end;
{$ELSE}
procedure WriteFile(const Path, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

function ReadFile(const Path: string): string;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(Path, fmOpenRead);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;
{$ENDIF}

type
  TRunner = class
    Policy: TDefaultCookiePolicy;
    Jar: TCookieJar;
    constructor Create;
    destructor Destroy; override;
    procedure SetFlag(const Name: string; Value: Boolean);
    function Request(const A: TStringArray): TUrlRequest;
    function Load(const A: TStringArray): string;
    { False for a line without a result }
    function Step(Op: Char; const A: TStringArray; out Res: string): Boolean;
    function Run(const Script: string): string;
  end;

constructor TRunner.Create;
begin
  inherited Create;
  Policy := TDefaultCookiePolicy.Create;
  Jar := TCookieJar.Create(Policy);
end;

destructor TRunner.Destroy;
begin
  Jar.Free;
  Policy.Free;
  inherited Destroy;
end;

procedure TRunner.SetFlag(const Name: string; Value: Boolean);
begin
  case Name of
    'netscape': Policy.Netscape := Value;
    'rfc2965': Policy.Rfc2965 := Value;
    'hide_cookie2': Policy.HideCookie2 := Value;
    'strict_domain': Policy.StrictDomain := Value;
    'strict_rfc2965_unverifiable': Policy.StrictRfc2965Unverifiable := Value;
    'strict_ns_unverifiable': Policy.StrictNsUnverifiable := Value;
    'strict_ns_set_initial_dollar':
      Policy.StrictNsSetInitialDollar := Value;
    'strict_ns_set_path': Policy.StrictNsSetPath := Value;
  end;
end;

function TRunner.Request(const A: TStringArray): TUrlRequest;
var
  None: TUrlDict;
begin
  None := Default(TUrlDict);
  Result := TUrlRequest.Create(A[0], HttpClient.NoBody, None, A[1],
    A[2] = '1', '');
end;

function TRunner.Load(const A: TStringArray): string;
var
  Path: string;
  FJar: TFileCookieJar;
begin
  Path := Folder + 'jar.txt';
  WriteFile(Path, A[3]);
  FJar := Jar as TFileCookieJar;
  try
    if A[0] = '1' then
      FJar.Revert(Path, A[1] = '1', A[2] = '1')
    else
      FJar.Load(Path, A[1] = '1', A[2] = '1');
    Result := 'ok';
  except
    on E: EPyError do
      Result := E.PyName + ': ' + StringReplace(E.Message,
        StringX.PythonReprStr(Path), 'FILE', []);
  end;
end;

function TRunner.Step(Op: Char; const A: TStringArray; out Res: string):
  Boolean;
var
  T: Int64;
  Offset, I: Integer;
  Req: TUrlRequest;
  Headers: THTTPMessage;
  Sent: TUrlDict;
  Path: string;
begin
  Result := True;
  Res := '';
  case Op of
    'd': Res := BoolText(CookieJar.IsHDN(A[0]));
    'e': Res := CookieJar.EscapePath(A[0]);
    'r': Res := CookieJar.Reach(A[0]);
    'o': Res := MaybeNumber(CookieJar.OffsetFromTzString(A[0], Offset),
        Offset);
    'h': Res := MaybeNumber(CookieJar.Http2Time(A[0], T), T);
    'i': Res := MaybeNumber(CookieJar.Iso2Time(A[0], T), T);
    'z': Res := CookieJar.Time2IsoZ(FloatOf(A[0]));
    'n': Res := CookieJar.Time2Netscape(FloatOf(A[0]));
    'm': Res := BoolText(CookieJar.DomainMatch(A[0], A[1]));
    'u': Res := BoolText(CookieJar.UserDomainMatch(A[0], A[1]));
    's': Res := ListsText(CookieJar.SplitHeaderWords(A));
    'j': Res := CookieJar.JoinHeaderWords(CookieJar.SplitHeaderWords(A));
    'p': Res := ListsText(CookieJar.ParseNsHeaders(A));
    'S':
      begin
        Headers := THTTPMessage.Create;
        Req := Request(A);
        try
          I := 3;
          while I < High(A) do
          begin
            Headers.SetRaw(A[I], A[I + 1]);
            Inc(I, 2);
          end;
          Jar.ExtractCookies(Headers, Req);
          Res := Jar.AsString;
        finally
          Req.Free;
          Headers.Free;
        end;
      end;
    'G':
      begin
        Req := Request(A);
        try
          Jar.AddCookieHeader(Req);
          Sent := Req.UnredirectedHdrs;
          for I := 0 to Sent.Count - 1 do
          begin
            if I > 0 then
              Res := Res + ' # ';
            Res := Res + Sent.KeyAt(I) + ': ' + Sent.ValueAt(I);
          end;
        finally
          Req.Free;
        end;
      end;
    'R': Res := Jar.Repr;
    'C':
      begin
        if A[0] = '-' then
          Jar.Clear
        else if Length(A) = 1 then
          Jar.Clear(A[0])
        else if Length(A) = 2 then
          Jar.Clear(A[0], A[1])
        else
          Jar.Clear(A[0], A[1], A[2]);
        Res := IntToStr(Jar.Count);
      end;
    'X':
      begin
        Jar.ClearSessionCookies;
        Res := IntToStr(Jar.Count);
      end;
    'L': Res := Load(A);
    'W':
      begin
        Path := Folder + 'jar.txt';
        (Jar as TFileCookieJar).Save(Path, A[0] = '1', A[1] = '1');
        Res := ReadFile(Path);
      end;
  else
    Result := False;
    case Op of
      'J':
        begin
          FreeAndNil(Jar);
          if A[0] = 'LWPCookieJar' then
            Jar := TLWPCookieJar.Create('', False, Policy)
          else
            Jar := TMozillaCookieJar.Create('', False, Policy);
        end;
      'P': SetFlag(A[0], A[1] = '1');
      'D': Policy.StrictNsDomain := StrToInt(A[0]);
      'N': Policy.Rfc2109AsNetscape := TCookieAuto(StrToInt(A[0]));
      'B': Policy.SetBlockedDomains(A);
      'A': Policy.SetAllowedDomains(A);
    end;
  end;
end;

function TRunner.Run(const Script: string): string;
var
  Lines, A: TStringArray;
  Line, Res: string;
  I: Integer;
  First, Shown: Boolean;
begin
  Result := '';
  First := True;
  Lines := SplitAt(Script, #10);
  for Line in Lines do
  begin
    A := SplitAt(Copy(Line, 2, MaxInt), '|');
    for I := 0 to High(A) do
      A[I] := Unescape(A[I]);
    try
      Shown := Step(Line[1], A, Res);
    except
      on E: EPyError do
      begin
        Shown := True;
        Res := E.PyName + ': ' + E.Message;
      end;
    end;
    if not Shown then
      Continue;
    if not First then
      Result := Result + #10;
    First := False;
    Result := Result + Escape(Res);
  end;
end;

procedure TestGoldens;
var
  I, J: Integer;
  Runner: TRunner;
  Want, Got, Steps: TStringArray;
  Text: string;
begin
  for I := 0 to High(JAR_GOLDENS) do
  begin
    Runner := TRunner.Create;
    try
      DebugText := '';
      Text := Runner.Run(JAR_GOLDENS[I, 0]);
    finally
      Runner.Free;
    end;
    { what CookieDebugHook got, without the last line end }
    SetLength(DebugText, Max(Length(DebugText) - 1, 0));
    if Binascii.Crc32(SysUtils.BytesOf(DebugText)) = JAR_DEBUG[I] then
      Inc(PassCount)
    else
      Check(False, Format('debug output of golden %d:'#10'%s', [I,
        DebugText]));
    if Text = JAR_GOLDENS[I, 1] then
    begin
      Inc(PassCount);
      Continue;
    end;
    Steps := SplitAt(JAR_GOLDENS[I, 0], #10);
    Want := SplitAt(JAR_GOLDENS[I, 1], #10);
    Got := SplitAt(Text, #10);
    J := 0;
    while (J < High(Want)) and (J < High(Got)) and (Want[J] = Got[J]) do
      Inc(J);
    { the lines that only set something have no result }
    CheckStr(Want[J], Got[J], Format('golden %d, result %d of %d lines', [I,
      J, Length(Steps)]));
  end;
end;

procedure TFakeHandler.Declare;
begin
  inherited Declare;
  AddOpen('http', @FakeOpen);
end;

function TFakeHandler.FakeOpen(Req: TUrlRequest): TUrlResponse;
var
  Headers: THTTPMessage;
begin
  LastCookie := Req.UnredirectedHdrs.Get('Cookie', '-');
  Headers := THTTPMessage.Create;
  Headers.SetRaw('Set-Cookie', 'sid=42; path=/');
  Result := TUrlResponse.Create(TBytesIO.Create(nil), Headers,
    Req.GetFullUrl, 200);
end;

{ a jar in an opener, as a program has it }
procedure TestOpener;
var
  Jar: TCookieJar;
  Opener: TOpenerDirector;
  I: Integer;
begin
  Jar := TCookieJar.Create;
  Opener := TOpenerDirector.Create;
  try
    Opener.AddHandler(TFakeHandler.Create);
    Opener.AddHandler(THTTPCookieProcessor.Create(Jar));
    for I := 1 to 2 do
    begin
      Opener.Open('http://www.acme.com/login').Free;
      if I = 1 then
        CheckStr('-', LastCookie, 'no cookie at first');
    end;
    CheckStr('sid=42', LastCookie, 'the cookie goes back');
    CheckStr('<CookieJar[<Cookie sid=42 for www.acme.com/>]>', Jar.AsString,
      'the jar');
  finally
    Opener.Free;
    Jar.Free;
  end;
end;

procedure TestCookie;
var
  Cookie: TCookie;
  Value: TCookieText;
  Raised: string;
begin
  Cookie := TCookie.Create('a', 'b', '.Example.com');
  try
    CheckStr('<Cookie a=b for .example.com/>', Cookie.AsString, 'str()');
    Check(not Cookie.HasNonstandardAttr('X'), 'no attribute');
    Check(not Cookie.TryGetNonstandardAttr('X', Value), 'get: None');
    Cookie.SetNonstandardAttr('X', 'y');
    Cookie.SetNonstandardAttr('X', NoText);
    Check(Cookie.TryGetNonstandardAttr('X', Value) and not Value.IsSet,
      'an attribute without a value');
    Check(not Cookie.IsExpired, 'a session cookie does not expire');
    Cookie.Expires := 1700000000;
    Check(Cookie.IsExpired, 'expired');
    Check(not Cookie.IsExpired(1699999999.5), 'expires later');
  finally
    Cookie.Free;
  end;
  Raised := '';
  try
    TCookie.Create(0, 'a', 'b', NoText, True, 'x', False, False, '/', False,
      False, NoNumber, True, NoText, NoText, nil).Free;
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('if port is None, port_specified must be false', Raised,
    'a specified port of None');
end;

procedure TestFiles;
const
  NOT_NUMBERS: array[0..3] of string = ('nan', 'inf', '-inf', '1e400');
var
  Jar: TFileCookieJar;
  Raised, Path, Number: string;
  F: TTextIOWrapper;
  {$IFDEF UNIX}
  Info: stat;
  {$ENDIF}
begin
  Raised := '';
  Jar := TMozillaCookieJar.Create;
  try
    try
      Jar.Load;
    except
      on E: EPyValueError do
        Raised := E.Message;
    end;
    CheckStr(MissingFilenameText, Raised, 'load without a name');
    Path := Folder + 'cookies.txt';
    Jar.FileName := Path;
    Jar.SetCookie(TCookie.Create('a', 'b', 'x.org'));
    Jar.Save('', True);
    {$IFDEF UNIX}
    Check((FpStat(Path, Info) = 0) and (Info.st_mode and &777 = &600),
      'only the owner can read the file');
    {$ENDIF}
    Jar.Clear;
    Jar.Load('', True);
    CheckInt(1, Jar.Count, 'loaded by the name of the jar');
    { a file that is missing leaves the jar as it was }
    Raised := '';
    try
      Jar.Revert(Folder + 'missing.txt');
    except
      on E: EPyOSError do
        Raised := E.PyName;
    end;
    CheckStr('FileNotFoundError', Raised, 'revert to a missing file');
    CheckInt(1, Jar.Count, 'the jar is unchanged');
    { int(float('nan')) and int(float('inf')) are errors everywhere }
    for Number in NOT_NUMBERS do
    begin
      F := PyIO.OpenText(Path, 'w');
      F.Write('# Netscape HTTP Cookie File'#10'x.org'#9'FALSE'#9'/'#9'FALSE' +
        #9 + Number + #9'a'#9'b'#10);
      F.Free;
      Raised := '';
      try
        Jar.Load;
      except
        on E: ELoadError do
          Raised := 'LoadError';
      end;
      CheckStr('LoadError', Raised, 'expires ' + Number);
    end;
  finally
    Jar.Free;
  end;
  DeleteFile(Path);
end;

var
  Quiet: TCatchWarnings;
begin
  CookieTimeHook := @FixedTime;
  CookieDebugHook := @KeepDebug;
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_cookiejar_' +
    IntToStr(GetProcessID) + PathDelim;
  ForceDirectories(Folder);
  Quiet := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  try
    Quiet.Enter;
    TestGoldens;
    TestOpener;
    TestCookie;
    TestFiles;
  finally
    Quiet.Free;
    DeleteFile(Folder + 'jar.txt');
    RemoveDir(Folder);
  end;
  if TestFinish <> 0 then
    Halt(1);
end.
