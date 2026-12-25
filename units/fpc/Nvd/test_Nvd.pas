program test_Nvd;

{ Console test runner for Nvd. A server on this computer gives an answer of the
  shape of the CVE API 2.0, with shortened texts.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyIO, TestKit, Json, Threading, HttpServer,
  ApiClient, Nvd;

type
  {$M+}
  TSite = class(TBaseHTTPRequestHandler)
  private
    procedure Answer(Code: Integer; const Text, Name, Value: string);
    function BodyOf: string;
  protected
    procedure WriteError(const Text: string); override;
  published
    procedure do_GET;
  end;
  {$M-}

  TServing = class(TThrThread)
  protected
    procedure Run; override;
  end;

var
  Server: THTTPServer;
  Serving: TServing;
  Host: string;

procedure TServing.Run;
begin
  Server.ServeForever(0.02);
end;

procedure TSite.WriteError(const Text: string);
begin
  if Text = '' then
    Exit;
end;

function TSite.BodyOf: string;
var
  Data: TByteArray;
begin
  Data := RFile.Read(StrToIntDef(Headers.Get('Content-Length'), 0));
  Result := '';
  SetLength(Result, Length(Data));
  if Data <> nil then
    Move(Data[0], Result[1], Length(Data));
end;

procedure TSite.Answer(Code: Integer; const Text, Name, Value: string);
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, Length(Text));
  if Text <> '' then
    Move(Text[1], Data[0], Length(Text));
  SendResponse(Code);
  if Name <> '' then
    SendHeader(Name, Value);
  SendHeader('Content-Length', Length(Data));
  EndHeaders;
  if Data <> nil then
    WFile.Write(Data);
end;

const
  { in parts, because a constant of a text may not be longer than 255 }
  HEAD_PART = '{"resultsPerPage": 2, "startIndex": 0, "totalResults": 41, ' +
    '"format": "NVD_CVE", "version": "2.0", "vulnerabilities": [';
  HEARTBLEED: AnsiString = '{"cve": {"id": "CVE-2014-0160", ' +
    '"sourceIdentifier": "x@example.com", "published": ' +
    '"2014-04-07T22:55:03.893", "lastModified": "2025-10-22T01:15:53.233", ' +
    '"vulnStatus": "Deferred", "descriptions": [{"lang": "es", "value": ' +
    '"no"}, {"lang": "en", "value": "Heartbeat Extension packets"}], ' +
    '"metrics": {"cvssMetricV31": [{"source": "cisa", "type": ' +
    '"Secondary", "cvssData": {"version": "3.1", "vectorString": ' +
    '"CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:N/A:L", "baseScore": 8.2, ' +
    '"baseSeverity": "HIGH"}}, {"source": "nvd@nist.gov", "type": ' +
    '"Primary", "cvssData": {"version": "3.1", "vectorString": ' +
    '"CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:N/A:N", "baseScore": 7.5, ' +
    '"baseSeverity": "HIGH"}}], "cvssMetricV2": [{"source": ' +
    '"nvd@nist.gov", "type": "Primary", "cvssData": {"version": "2.0", ' +
    '"vectorString": "AV:N/AC:L/Au:N/C:P/I:N/A:N", "baseScore": 5.0}, ' +
    '"baseSeverity": "MEDIUM"}]}, "weaknesses": [{"source": "a", "type": ' +
    '"Primary", "description": [{"lang": "en", "value": "CWE-125"}]}, ' +
    '{"source": "b", "type": "Secondary", "description": [{"lang": "en", ' +
    '"value": "CWE-125"}]}], "references": [{"url": ' +
    '"http://heartbleed.com/", "source": "a", "tags": ["Third Party"]}, ' +
    '{"url": "http://heartbleed.com/", "source": "b"}]}}';
  NEW_ONE = '{"cve": {"id": "CVE-2099-12345", "vulnStatus": "Received", ' +
    '"descriptions": [], "metrics": {}, "references": []}}';
  EMPTY = '{"resultsPerPage": 0, "startIndex": 0, "totalResults": 0, ' +
    '"vulnerabilities": []}';

var
  Asked, Key: string;

procedure TSite.do_GET;
begin
  if BodyOf <> '' then
    Exit;
  Asked := Path;
  Key := Headers.Get('apiKey');
  if Pos('wrong', Path) > 0 then
    Answer(404, '', 'message', 'Invalid apiKey.')
  else if Pos('cveId=CVE-2014-0160', Path) > 0 then
    Answer(200, HEAD_PART + HEARTBLEED + ']}', '', '')
  else if Pos('cveId', Path) > 0 then
    Answer(200, EMPTY, '', '')
  else
    Answer(200, HEAD_PART + HEARTBLEED + ', ' + NEW_ONE + ']}', '', '');
end;

procedure TestNames;
begin
  TestKit.Check(Nvd.IsCveId('CVE-2014-0160'), 'four digits');
  TestKit.Check(Nvd.IsCveId('cve-2021-1234567'), 'more digits');
  TestKit.Check(not Nvd.IsCveId('CVE-2014-160'), 'too short');
  TestKit.Check(not Nvd.IsCveId('CVE-2014-01x0'), 'a letter');
  TestKit.Check(not Nvd.IsCveId('CVE-20140-160'), 'dash elsewhere');
end;

procedure TestClient;
var
  Client: TNvdClient;
  Page: TNvdPage;
  Cve: TNvdCve;
  Got: string;
begin
  Client := TNvdClient.Create('a-key', Host + '/rest');
  try
    Page := Client.Search('openssl heartbeat');
    TestKit.CheckStr('/rest?keywordSearch=openssl+heartbeat&' +
      'resultsPerPage=20&startIndex=0', Asked, 'question');
    TestKit.CheckStr('a-key', Key, 'key');
    TestKit.CheckInt(41, Page.Total, 'how many');
    TestKit.CheckInt(2, Length(Page.Items), 'on this page');
    TestKit.CheckStr('CVE-2099-12345', Page.Items[1].Id, 'second');
    TestKit.CheckStr('', Page.Items[1].Best.Version, 'no score yet');
    Client.Search('a b', True, 5, 10);
    TestKit.CheckStr('/rest?keywordSearch=a+b&resultsPerPage=5&' +
      'startIndex=10&keywordExactMatch', Asked, 'exact');

    TestKit.Check(Client.Find('cve-2014-0160', Cve), 'found');
    TestKit.CheckStr('/rest?cveId=CVE-2014-0160', Asked, 'one');
    TestKit.CheckStr('Heartbeat Extension packets', Cve.Description,
      'description');
    TestKit.CheckStr('2014-04-07T22:55:03.893', Cve.PublishedAt,
      'published');
    TestKit.CheckStr('Deferred', Cve.Status, 'status');
    TestKit.CheckInt(3, Length(Cve.Scores), 'scores');
    TestKit.CheckStr('3.1 HIGH nvd@nist.gov', Cve.Best.Version + ' ' +
      Cve.Best.Severity + ' ' + Cve.Best.Source, 'best');
    TestKit.Check(Cve.Best.Score = 7.5, 'its score');
    TestKit.CheckStr('2.0 MEDIUM', Cve.Scores[2].Version + ' ' +
      Cve.Scores[2].Severity, 'version 2');
    TestKit.CheckInt(1, Length(Cve.Weaknesses), 'weaknesses');
    TestKit.CheckStr('CWE-125', Cve.Weaknesses[0], 'weakness');
    TestKit.CheckInt(1, Length(Cve.References), 'references');
    TestKit.Check(not Client.Find('CVE-2000-9999', Cve), 'not there');
    TestKit.CheckStr('', Cve.Id, 'empty');

    Got := '';
    try
      Client.Search('wrong');
    except
      on E: ENvd do
        Got := E.Message;
    end;
    TestKit.CheckStr('404 Invalid apiKey.', Got, 'refused');
    Got := '';
    try
      Client.Find('heartbleed', Cve);
    except
      on E: ENvd do
        Got := 'no number';
    end;
    TestKit.CheckStr('no number', Got, 'no number');
    Got := '';
    try
      Nvd.ReadNvd('{}');
    except
      on E: ENvd do
        Got := E.Message;
    end;
    TestKit.CheckStr('no answer of the CVE API', Got, 'something else');
  finally
    Client.Free;
  end;
end;

begin
  Server := THTTPServer.Create('127.0.0.1', 0, TSite);
  Host := 'http://127.0.0.1:' + IntToStr(Server.ServerPort);
  Serving := TServing.Create;
  Serving.Start;
  try
    TestNames;
    TestClient;
  finally
    Server.Shutdown;
    Serving.Join;
    Serving.Free;
    Server.ServerClose;
    Server.Free;
  end;
  Halt(TestKit.TestFinish);
end.
