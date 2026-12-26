unit RobotParser;

{ RobotParser - Free Pascal port of Python's urllib.robotparser.

  Translated from CPython Lib/urllib/robotparser.py (v3.12.13), per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the change
  summary (Bastian Kleineidam, also under the PSF license; full license text
  in LICENSE-PSF.txt).

    Rules := TRobotFileParser.Create('https://www.example.com/robots.txt');
    try
      Rules.Read;
      if Rules.CanFetch('mybot/1.0', 'https://www.example.com/a.html') then
        ...

  Adaptations:
  - The results that can be None are Boolean functions with an out
    parameter: CrawlDelay and RequestRate. SiteMaps gives nil for None.
  - Numbers in robots.txt count if they are of ASCII digits, and one that
    Int64 cannot hold becomes the largest one.
  - The classes Entry and RuleLine are TRobotEntry and TRobotRule. The parser
    owns its entries.
  - HTTPError at Read is caught as in Python; other errors come out. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { a named tuple: so many requests in so many seconds }
  TRequestRate = record
    Requests, Seconds: Int64;
  end;

  { RuleLine: one Allow or Disallow with its path }
  TRobotRule = record
    Path: string;
    Allowance: Boolean;
    function AppliesTo(const FileName: string): Boolean;
    { str() }
    function AsString: string;
  end;

  { Entry: one or more user agents and their rules }
  TRobotEntry = class
  public
    UserAgents: TStringArray;
    RuleLines: array of TRobotRule;
    HasDelay: Boolean;
    Delay: Int64;
    HasReqRate: Boolean;
    ReqRate: TRequestRate;
    procedure AddRule(const Path: string; Allowance: Boolean);
    { does this entry apply to the agent? }
    function AppliesTo(const UserAgent: string): Boolean;
    { may an agent of this entry fetch the path? }
    function Allowance(const FileName: string): Boolean;
    { str() }
    function AsString: string;
  end;

  { RobotFileParser }
  TRobotFileParser = class
  private
    FEntries: array of TRobotEntry;
    FDefaultEntry: TRobotEntry;
    FSiteMaps: TStringArray;
    FUrl, FHost, FPath: string;
    FLastChecked: Double;
    procedure AddEntry(var Entry: TRobotEntry);
    procedure Reset;
    { the entry for the agent, nil without one }
    function EntryFor(const UserAgent: string): TRobotEntry;
  public
    DisallowAll, AllowAll: Boolean;
    constructor Create(const AUrl: string = '');
    destructor Destroy; override;
    { the time of the last Read or Parse, 0 before it }
    function MTime: Double;
    { sets that time to now }
    procedure Modified;
    procedure SetUrl(const AUrl: string);
    { fetches the URL and parses it }
    procedure Read;
    procedure Parse(const Lines: TStringArray);
    function CanFetch(const UserAgent, AUrl: string): Boolean;
    function CrawlDelay(const UserAgent: string; out Seconds: Int64):
      Boolean;
    function RequestRate(const UserAgent: string; out Rate: TRequestRate):
      Boolean;
    function SiteMaps: TStringArray;
    { str() }
    function AsString: string;
    property Url: string read FUrl write SetUrl;
    property Host: string read FHost;
    property Path: string read FPath;
  end;

implementation

uses
  PyErrors, Re, StringX, HtmlParser, Codecs, TimeX, UrlParser, UrlRequest;

procedure Append(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function Strip(const S: string): string;
begin
  { white space at both ends, as Python sees it }
  Result := Re.ReSub('\A\s+|\s+\Z', '', S);
end;

{ lower case for all letters, not only ASCII }
function Lower(const S: string): string;
begin
  Result := HtmlParser.PyStrLower(S);
end;

{ S.strip().isdigit() and int(S), for ASCII digits }
function TryNumber(const S: string; out V: Int64): Boolean;
var
  T: string;
  C: Char;
begin
  V := 0;
  T := Strip(S);
  Result := T <> '';
  { signs and dots are not accepted }
  for C in T do
    Result := Result and (C in ['0'..'9']);
  if Result then
    try
      StringX.PythonInt(T, V);
    except
      { too big for Int64: use the largest number }
      on EPyOverflowError do
        V := High(Int64);
    end;
end;

{ ---- TRobotRule ---- }

function MakeRule(const Path: string; Allowance: Boolean): TRobotRule;
begin
  { an empty value means allow all }
  Result.Allowance := Allowance or (Path = '');
  { the path in the form that CanFetch compares with }
  Result.Path := UrlParser.Quote(UrlParser.UrlUnparse(UrlParser.UrlParse(
    Path)));
end;

function TRobotRule.AppliesTo(const FileName: string): Boolean;
begin
  { the path of a rule is the beginning of the paths it is for }
  Result := (Path = '*') or (Copy(FileName, 1, Length(Path)) = Path);
end;

function TRobotRule.AsString: string;
begin
  if Allowance then
    Result := 'Allow: ' + Path
  else
    Result := 'Disallow: ' + Path;
end;

{ ---- TRobotEntry ---- }

procedure TRobotEntry.AddRule(const Path: string; Allowance: Boolean);
begin
  { the rules stay in the order of the file }
  SetLength(RuleLines, Length(RuleLines) + 1);
  RuleLines[High(RuleLines)] := MakeRule(Path, Allowance);
end;

function TRobotEntry.AppliesTo(const UserAgent: string): Boolean;
var
  I, Slash: Integer;
  Name: string;
begin
  { the name without the version, in lower case }
  Name := UserAgent;
  Slash := Pos('/', Name);
  if Slash > 0 then
    SetLength(Name, Slash - 1);
  Name := Lower(Name);
  for I := 0 to High(UserAgents) do
    { '' is in every name }
    if (UserAgents[I] = '*') or (UserAgents[I] = '') or
      (Pos(Lower(UserAgents[I]), Name) > 0) then
      Exit(True);
  Result := False;
end;

function TRobotEntry.Allowance(const FileName: string): Boolean;
var
  I: Integer;
begin
  { the first rule that fits decides }
  for I := 0 to High(RuleLines) do
    if RuleLines[I].AppliesTo(FileName) then
      Exit(RuleLines[I].Allowance);
  { no rule fits: allowed }
  Result := True;
end;

function TRobotEntry.AsString: string;
var
  Lines: TStringArray;
  I: Integer;
begin
  { the lines the entry would have in a file }
  Lines := nil;
  for I := 0 to High(UserAgents) do
    Append(Lines, 'User-agent: ' + UserAgents[I]);
  if HasDelay then
    Append(Lines, 'Crawl-delay: ' + IntToStr(Delay));
  if HasReqRate then
    Append(Lines, 'Request-rate: ' + IntToStr(ReqRate.Requests) + '/' +
      IntToStr(ReqRate.Seconds));
  for I := 0 to High(RuleLines) do
    Append(Lines, RuleLines[I].AsString);
  Result := string.Join(#10, Lines);
end;

{ ---- TRobotFileParser ---- }

constructor TRobotFileParser.Create(const AUrl: string);
begin
  inherited Create;
  SetUrl(AUrl);
end;

destructor TRobotFileParser.Destroy;
begin
  { the entries belong to the parser }
  Reset;
  inherited Destroy;
end;

procedure TRobotFileParser.Reset;
var
  I: Integer;
begin
  for I := 0 to High(FEntries) do
    FEntries[I].Free;
  FEntries := nil;
  FreeAndNil(FDefaultEntry);
end;

function TRobotFileParser.MTime: Double;
begin
  Result := FLastChecked;
end;

procedure TRobotFileParser.Modified;
begin
  { the time of the last check; 0 means never }
  FLastChecked := TimeX.PyTime;
end;

procedure TRobotFileParser.SetUrl(const AUrl: string);
var
  Parts: TParseResult;
begin
  FUrl := AUrl;
  { the host and the path are kept for programs that want them }
  Parts := UrlParser.UrlParse(AUrl);
  FHost := Parts.Netloc;
  FPath := Parts.Path;
end;

procedure TRobotFileParser.Read;
var
  Resp: TUrlResponse;
  Text: string;
begin
  Resp := nil;
  try
    Resp := UrlRequest.UrlOpen(FUrl);
  except
    { the answer to a missing or closed file says what is allowed }
    on E: EHTTPError do
      { no access to the file: no access to anything }
      if (E.Code = 401) or (E.Code = 403) then
        DisallowAll := True
      { no such file: everything is allowed }
      else if (E.Code >= 400) and (E.Code < 500) then
        AllowAll := True;
  end;
  { an error leaves nothing to read }
  if Resp = nil then
    Exit;
  try
    Text := Codecs.CodecDecodeBytes(Resp.Read, 'utf-8');
  finally
    Resp.Free;
  end;
  { str.splitlines(); an empty line at the end changes nothing }
  Parse(Re.ReSplit('\r\n|[\n\r\x0b\x0c\x1c-\x1e\x85\u2028\u2029]', Text));
end;

{ takes the entry over }
procedure TRobotFileParser.AddEntry(var Entry: TRobotEntry);
var
  I: Integer;
  IsDefault: Boolean;
begin
  IsDefault := False;
  for I := 0 to High(Entry.UserAgents) do
    IsDefault := IsDefault or (Entry.UserAgents[I] = '*');
  if not IsDefault then
  begin
    SetLength(FEntries, Length(FEntries) + 1);
    FEntries[High(FEntries)] := Entry;
  end
  else if FDefaultEntry = nil then
    { this entry is considered last, and the first one of its kind wins }
    FDefaultEntry := Entry
  else
    Entry.Free;
  Entry := nil;
end;

procedure TRobotFileParser.Parse(const Lines: TStringArray);
type
  { nothing seen, a line with a user agent, a line with a rule }
  TState = (rsStart, rsAgent, rsRule);
var
  State: TState;
  Entry: TRobotEntry;
  I, P: Integer;
  Line, Name, Value: string;
  First, Second: Int64;
begin
  State := rsStart;
  Entry := TRobotEntry.Create;
  try
    Modified;
    for I := 0 to High(Lines) do
    begin
      Line := Lines[I];
      if (Line = '') and (State <> rsStart) then
      begin
        { an empty line ends an entry; one without rules is dropped }
        if State = rsRule then
          AddEntry(Entry)
        else
          Entry.Free;
        Entry := TRobotEntry.Create;
        State := rsStart;
      end;
      { remove a comment and white space }
      P := Pos('#', Line);
      if P > 0 then
        SetLength(Line, P - 1);
      Line := Strip(Line);
      P := Pos(':', Line);
      if P = 0 then
        { a line without a colon has no meaning }
        Continue;
      { the name does not depend on case }
      Name := Lower(Strip(Copy(Line, 1, P - 1)));
      Value := UrlParser.Unquote(Strip(Copy(Line, P + 1, MaxInt)));
      if Name = 'user-agent' then
      begin
        { it need not come after an empty line }
        if State = rsRule then
        begin
          AddEntry(Entry);
          Entry := TRobotEntry.Create;
        end;
        Append(Entry.UserAgents, Value);
        State := rsAgent;
      end
      else if Name = 'sitemap' then
        { this does not belong to a user agent, wherever it is
          (www.sitemaps.org) }
        Append(FSiteMaps, Value)
      { rules before any user agent belong to nobody }
      else if State = rsStart then
        Continue
      else if (Name = 'disallow') or (Name = 'allow') then
      begin
        Entry.AddRule(Value, Name = 'allow');
        State := rsRule;
      end
      else if Name = 'crawl-delay' then
      begin
        { a delay that is not a number is ignored }
        if TryNumber(Value, First) then
        begin
          Entry.HasDelay := True;
          Entry.Delay := First;
        end;
        State := rsRule;
      end
      else if Name = 'request-rate' then
      begin
        P := Pos('/', Value);
        { a second slash makes the second number invalid }
        if (P > 0) and TryNumber(Copy(Value, 1, P - 1), First) and
          TryNumber(Copy(Value, P + 1, MaxInt), Second) then
        begin
          Entry.HasReqRate := True;
          Entry.ReqRate.Requests := First;
          Entry.ReqRate.Seconds := Second;
        end;
        State := rsRule;
      end;
    end;
    { the end of the file ends the last entry }
    if State = rsRule then
      AddEntry(Entry);
  finally
    { AddEntry has set Entry to nil, or it was not used }
    Entry.Free;
  end;
end;

function TRobotFileParser.EntryFor(const UserAgent: string): TRobotEntry;
var
  I: Integer;
begin
  { the entries with names come before the one for all }
  for I := 0 to High(FEntries) do
    if FEntries[I].AppliesTo(UserAgent) then
      Exit(FEntries[I]);
  Result := FDefaultEntry;
end;

function TRobotFileParser.CanFetch(const UserAgent, AUrl: string): Boolean;
var
  Parts: TParseResult;
  Target: string;
  Entry: TRobotEntry;
begin
  { what Read found out about the file itself }
  if DisallowAll then
    Exit(False);
  if AllowAll then
    Exit(True);
  { Until robots.txt has been read or found not to exist, no URL is allowed.
    That stops a program that calls this before Read. }
  if FLastChecked = 0 then
    Exit(False);
  { only the path and what follows it count }
  Parts := UrlParser.UrlParse(UrlParser.Unquote(AUrl));
  Parts.Scheme := '';
  Parts.Netloc := '';
  Target := UrlParser.Quote(UrlParser.UrlUnparse(Parts));
  { no path means the root }
  if Target = '' then
    Target := '/';
  Entry := EntryFor(UserAgent);
  { an agent that is not found has access }
  Result := (Entry = nil) or Entry.Allowance(Target);
end;

function TRobotFileParser.CrawlDelay(const UserAgent: string;
  out Seconds: Int64): Boolean;
var
  Entry: TRobotEntry;
begin
  Seconds := 0;
  Entry := nil;
  { nothing has been read yet }
  if FLastChecked <> 0 then
    Entry := EntryFor(UserAgent);
  Result := (Entry <> nil) and Entry.HasDelay;
  if Result then
    Seconds := Entry.Delay;
end;

function TRobotFileParser.RequestRate(const UserAgent: string;
  out Rate: TRequestRate): Boolean;
var
  Entry: TRobotEntry;
begin
  Rate.Requests := 0;
  Rate.Seconds := 0;
  Entry := nil;
  if FLastChecked <> 0 then
    Entry := EntryFor(UserAgent);
  Result := (Entry <> nil) and Entry.HasReqRate;
  if Result then
    Rate := Entry.ReqRate;
end;

function TRobotFileParser.SiteMaps: TStringArray;
begin
  Result := Copy(FSiteMaps);
end;

function TRobotFileParser.AsString: string;
var
  Parts: TStringArray;
  I: Integer;
begin
  { the default entry comes last }
  Parts := nil;
  for I := 0 to High(FEntries) do
    Append(Parts, FEntries[I].AsString);
  if FDefaultEntry <> nil then
    Append(Parts, FDefaultEntry.AsString);
  Result := string.Join(#10#10, Parts);
end;

end.
