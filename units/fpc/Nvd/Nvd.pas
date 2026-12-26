unit Nvd;

{ Nvd - looks up known vulnerabilities (CVE) in the National Vulnerability
  Database of the United States.

    Nvd1 := TNvdClient.Create;
    try
      Found := Nvd1.Search('openssl');
      for I := 0 to High(Found.Items) do
        WriteLn(Found.Items[I].Id, ' ', Found.Items[I].Best.Score:0:1);
    finally
      Nvd1.Free;
    end;

  Does what cve_search_nvd_database.py in chapter 11 of the book "Python for
  Security and Networking" does. The book reads the web pages of the
  database and of cvedetails.com; this asks the database's own API, CVE API
  2.0, which gives the same as JSON. Written in Pascal from its published
  description; there is no translated code.

  Notes:
  - Without a key the server allows 5 requests in 30 seconds, and with one
    50. This unit does not wait by itself.
  - This product uses the NVD API but is not endorsed or certified by the
    NVD.
  - The unit Cvss computes the scores of a vector.
  - Not here: the lists of products (CPE), and the history of changes. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, WebAuth, ApiClient;

const
  NvdUrl = 'https://services.nvd.nist.gov/rest/json/cves/2.0';

type
  ENvd = class(Exception);

  TNvdScore = record
    { 2.0, 3.0, 3.1 or 4.0; '' for no score }
    Version: string;
    Vector: string;
    Score: Double;
    { as it was given: LOW, MEDIUM, HIGH, CRITICAL }
    Severity: string;
    { who says so }
    Source: string;
    { of the database itself, not of the maker of the product }
    Primary: Boolean;
  end;
  TNvdScores = array of TNvdScore;

  TNvdCve = record
    { CVE-2014-0160 }
    Id: string;
    { such as Analyzed, Modified or Rejected }
    Status: string;
    { ISO times, in UTC }
    PublishedAt, ModifiedAt: string;
    { in English }
    Description: string;
    Scores: TNvdScores;
    { CWE-125 and so on }
    Weaknesses: TStringArray;
    References: TStringArray;
    { of the newest version of CVSS, and of the database if it has one }
    function Best: TNvdScore;
  end;
  TNvdCves = array of TNvdCve;

  TNvdPage = record
    { how many there are, of which Items holds those from Start on }
    Total, Start: Integer;
    Items: TNvdCves;
  end;

  TNvdClient = class
  private
    FApi: TApiClient;
  public
    { BaseUrl: another server with the same API }
    constructor Create(const ApiKey: string = '';
      const BaseUrl: string = NvdUrl);
    destructor Destroy; override;
    { with the parameters of the API, such as cvssV3Severity or
      pubStartDate }
    function Ask(const Query: TFields): TNvdPage;
    { those whose description holds all these words. Exact: in this order }
    function Search(const Words: string; Exact: Boolean = False;
      Count: Integer = 20; Start: Integer = 0): TNvdPage;
    { one, by CVE-year-number; False if there is none }
    function Find(const Id: string; out Cve: TNvdCve): Boolean;
    { for a proxy, a time limit or a certificate }
    property Api: TApiClient read FApi;
  end;

{ CVE-, a year of four digits, - and four digits or more }
function IsCveId(const S: string): Boolean;
{ an answer of the API }
function ReadNvd(const Text: string): TNvdPage;

implementation

{ a member of an object by its name; null for anything that is not there, so
  that lookups can be chained without a check at each step }
function Member(const V: TJsonValue; const Name: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Name then
        Exit(V.Values[I]);
  Result := Json.JsonNull;
end;

{ '' if it is no text }
function TextOf(const V: TJsonValue; const Name: string): string;
var
  M: TJsonValue;
begin
  M := Member(V, Name);
  Result := '';
  if M.Kind = jkString then
    Result := M.StringValue;
end;

{ adds a text to the list if it is neither empty nor in the list already }
procedure AddText(var List: TStringArray; const S: string);
var
  I: Integer;
begin
  if S = '' then
    Exit;
  for I := 0 to High(List) do
    if List[I] = S then
      Exit;
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

{ CVE-, a year of four digits, a hyphen and at least four digits }
function IsCveId(const S: string): Boolean;
var
  I: Integer;
begin
  { the shortest is CVE-1999-0001 with 13 characters }
  Result := (Length(S) >= 13) and SameText(Copy(S, 1, 4), 'CVE-') and
    (S[9] = '-');
  if Result then
    for I := 5 to Length(S) do
      if (I <> 9) and not (S[I] in ['0'..'9']) then
        Exit(False);
end;

{ the score to show when there are several: that of the newest version of
  CVSS, and among equals the one of the NVD itself, which is marked as primary
  }
function TNvdCve.Best: TNvdScore;
var
  I: Integer;
begin
  Result := Default(TNvdScore);
  for I := 0 to High(Scores) do
    { the versions are texts such as 2.0 and 3.1, which compare in the right
      order }
    if (Scores[I].Version > Result.Version) or
      ((Scores[I].Version = Result.Version) and Scores[I].Primary and
       not Result.Primary) then
      Result := Scores[I];
end;

function ReadCve(const V: TJsonValue): TNvdCve;
var
  List, Item, Data: TJsonValue;
  I, J, N: Integer;
begin
  Result := Default(TNvdCve);
  Result.Id := TextOf(V, 'id');
  Result.Status := TextOf(V, 'vulnStatus');
  Result.PublishedAt := TextOf(V, 'published');
  Result.ModifiedAt := TextOf(V, 'lastModified');
  { the description comes in several languages; the first English one is taken
    }
  List := Member(V, 'descriptions');
  for I := 0 to High(List.Items) do
    if TextOf(List.Items[I], 'lang') = 'en' then
    begin
      Result.Description := TextOf(List.Items[I], 'value');
      Break;
    end;
  { cvssMetricV2, cvssMetricV30, cvssMetricV31, cvssMetricV40, each a list }
  List := Member(V, 'metrics');
  for I := 0 to High(List.Values) do
    if Copy(List.Keys[I], 1, 11) = 'cvssMetricV' then
      for J := 0 to High(List.Values[I].Items) do
      begin
        Item := List.Values[I].Items[J];
        Data := Member(Item, 'cvssData');
        N := Length(Result.Scores);
        SetLength(Result.Scores, N + 1);
        Result.Scores[N].Version := TextOf(Data, 'version');
        Result.Scores[N].Vector := TextOf(Data, 'vectorString');
        Result.Scores[N].Score := Member(Data, 'baseScore').NumberValue;
        { version 2 has it one level higher }
        Result.Scores[N].Severity := TextOf(Data, 'baseSeverity');
        if Result.Scores[N].Severity = '' then
          Result.Scores[N].Severity := TextOf(Item, 'baseSeverity');
        Result.Scores[N].Source := TextOf(Item, 'source');
        Result.Scores[N].Primary := TextOf(Item, 'type') = 'Primary';
      end;
  { the kinds of weakness (CWE numbers); several sources often name the same
    one }
  List := Member(V, 'weaknesses');
  for I := 0 to High(List.Items) do
  begin
    Data := Member(List.Items[I], 'description');
    for J := 0 to High(Data.Items) do
      AddText(Result.Weaknesses, TextOf(Data.Items[J], 'value'));
  end;
  { the same address may be listed by more than one source }
  List := Member(V, 'references');
  for I := 0 to High(List.Items) do
    AddText(Result.References, TextOf(List.Items[I], 'url'));
end;

function ReadNvd(const Text: string): TNvdPage;
var
  V, List: TJsonValue;
  I: Integer;
begin
  Result := Default(TNvdPage);
  V := Json.JsonParse(Text);
  List := Member(V, 'vulnerabilities');
  { an error page of a proxy can be valid JSON, too, but has no such list }
  if List.Kind <> jkArray then
    raise ENvd.Create('no answer of the CVE API');
  { the answer comes in pages: how many there are in all, and where this page
    starts }
  Result.Total := Member(V, 'totalResults').IntValue;
  Result.Start := Member(V, 'startIndex').IntValue;
  SetLength(Result.Items, Length(List.Items));
  for I := 0 to High(List.Items) do
    Result.Items[I] := ReadCve(Member(List.Items[I], 'cve'));
end;

{ ---- TNvdClient ---- }

constructor TNvdClient.Create(const ApiKey: string; const BaseUrl: string);
begin
  inherited Create;
  FApi := TApiClient.Create(BaseUrl);
  if ApiKey <> '' then
    { with a key the service allows more requests in the same time }
    FApi.Headers.Add('apiKey', ApiKey);
end;

destructor TNvdClient.Destroy;
begin
  FApi.Free;
  inherited Destroy;
end;

{ the text of a good answer }
function Checked(const Reply: TApiReply): string;
begin
  { why it did not work is in a header of its own }
  { for a request that it refuses, the NVD sends the reason in the header
    called message }
  if not Reply.Ok and Reply.Headers.Has('message') then
    raise ENvd.CreateFmt('%d %s', [Reply.Status,
      Reply.Headers.Get('message')]);
  { any other failure is reported by the API client in its usual way }
  Reply.Check;
  Result := Reply.Text;
end;

function TNvdClient.Ask(const Query: TFields): TNvdPage;
begin
  Result := ReadNvd(Checked(FApi.Get('', Query)));
end;

function TNvdClient.Search(const Words: string; Exact: Boolean;
  Count, Start: Integer): TNvdPage;
var
  Query: TFields;
begin
  Query := ApiClient.Fields(['keywordSearch', Words,
    'resultsPerPage', IntToStr(Count), 'startIndex', IntToStr(Start)]);
  if Exact then
    { a parameter without a value }
    { the API client always writes name=value, but this switch has to stand
      alone, so the address is put together here }
    Result := ReadNvd(Checked(FApi.Get('?' + Query.Encoded +
      '&keywordExactMatch')))
  else
    Result := Ask(Query);
end;

function TNvdClient.Find(const Id: string; out Cve: TNvdCve): Boolean;
var
  Page: TNvdPage;
begin
  Cve := Default(TNvdCve);
  { a wrong number is refused here, before a request is spent on it }
  if not IsCveId(Id) then
    raise ENvd.Create('not the number of a CVE: ' + Id);
  Page := Ask(ApiClient.Fields(['cveId', UpperCase(Id)]));
  { a number that nobody has used gives an empty page, not an error }
  Result := Page.Items <> nil;
  if Result then
    Cve := Page.Items[0];
end;

end.
