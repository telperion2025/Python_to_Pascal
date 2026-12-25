program test_RobotParser;

{ Console test runner for RobotParser. The files and answers of
  robotparser_goldens.inc come from CPython 3.12.13
  (src/robotparser_goldens.py); Read talks to the server of ServerKit. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, StringX, TestKit, ServerKit, RobotParser;

{$I robotparser_goldens.inc}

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

{ repr() of a list or None }
function ListText(const A: TStringArray): string;
var
  I: Integer;
begin
  if A = nil then
    Exit('None');
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

function Answers(Rules: TRobotFileParser; const Questions: string): string;
var
  Question: string;
  Asked: TStringArray;
  P: Integer;
  Agent, Url: string;
  Delay: Int64;
  Rate: TRequestRate;
begin
  Result := Rules.AsString + #10 + ListText(Rules.SiteMaps);
  Asked := SplitAt(Questions, #10);
  for Question in Asked do
  begin
    P := Pos('|', Question);
    Agent := Copy(Question, 1, P - 1);
    Url := Copy(Question, P + 1, MaxInt);
    if Rules.CanFetch(Agent, Url) then
      Result := Result + #10'True '
    else
      Result := Result + #10'False ';
    if Rules.CrawlDelay(Agent, Delay) then
      Result := Result + IntToStr(Delay) + ' '
    else
      Result := Result + 'None ';
    if Rules.RequestRate(Agent, Rate) then
      Result := Result + IntToStr(Rate.Requests) + '/' +
        IntToStr(Rate.Seconds)
    else
      Result := Result + 'None';
  end;
end;

procedure TestGoldens;
var
  I: Integer;
  Rules: TRobotFileParser;
begin
  for I := 0 to High(ROBOT_GOLDENS) do
  begin
    Rules := TRobotFileParser.Create;
    try
      Rules.Parse(SplitAt(ROBOT_GOLDENS[I, 0], #10));
      CheckStr(ROBOT_GOLDENS[I, 2], Answers(Rules, ROBOT_GOLDENS[I, 1]),
        'golden ' + IntToStr(I));
    finally
      Rules.Free;
    end;
  end;
end;

var
  Rules: TRobotFileParser;

function Handle(const Verb: string; const A: TStringArray): string;
begin
  Result := '';
  if Verb = 'read' then
  begin
    FreeAndNil(Rules);
    Rules := TRobotFileParser.Create('http://127.0.0.1:' +
      IntToStr(KitPort) + '/robots.txt');
    Check(not Rules.CanFetch('bot', '/a'), 'nothing before it is read');
    Rules.Read;
    Result := KitBool(Rules.CanFetch('bot', '/a')) + ' ' +
      KitBool(Rules.CanFetch('bot', '/b')) + ' ' +
      KitBool(Rules.MTime > 0);
  end;
end;

{ a server that sends Status and Body; what Python answers is known from the
  source: 401 and 403 forbid everything, another 4xx allows everything }
procedure TestRead(const Status, Body, Want: string);
begin
  ServerKit.KitRunStep('server|head'#10'send HTTP/1.0 ' + Status +
    '\r\n\r\n' + Body, @Handle);
  CheckStr(Want, ServerKit.KitRunStep('read', @Handle), 'read ' + Status);
  ServerKit.KitRunStep('end', @Handle);
end;

begin
  TestGoldens;
  TestRead('200 OK', 'User-agent: *\r\nDisallow: /a\r\n',
    'False True True');
  TestRead('403 Forbidden', '', 'False False False');
  TestRead('404 Not Found', '', 'True True False');
  TestRead('500 Broken', '', 'False False False');
  CheckStr('/robots.txt', Rules.Path, 'path');
  Rules.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
