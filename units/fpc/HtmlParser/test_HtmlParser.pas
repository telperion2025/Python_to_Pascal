program test_HtmlParser;

{ Console test runner for HtmlParser. Expected event sequences
  from real CPython 3.12 html.parser: the hand-written checks were
  probed 2026-12-11, and htmlparser_goldens.inc is recorded from
  CPython 3.12.13 by src/htmlparser_goldens.py.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Json, HtmlParser;

{$I htmlparser_goldens.inc}

type
  TRecorder = class(THTMLParser)
  public
    Log: TStringArray;
    procedure Add(const S: string);
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleEndTag(const Tag: string); override;
    procedure HandleData(const Data: string); override;
    procedure HandleComment(const Data: string); override;
    procedure HandleDecl(const Data: string); override;
    procedure HandlePi(const Data: string); override;
    procedure HandleEntityRef(const Name: string); override;
    procedure HandleCharRef(const Name: string); override;
    procedure UnknownDecl(const Data: string); override;
  end;

procedure TRecorder.Add(const S: string);
begin
  SetLength(Log, Length(Log) + 1);
  Log[High(Log)] := S;
end;

function AttrsStr(const Names, Values: TStringArray;
  const HasValues: array of Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Names[I] + '=';
    if (I <= High(HasValues)) and HasValues[I] then
      Result := Result + Values[I]
    else
      Result := Result + 'NULL';
  end;
end;

function PosStr(P: THTMLParser): string;
begin
  Result := '(' + IntToStr(P.GetPosLine) + ',' +
    IntToStr(P.GetPosCol) + ')';
end;

procedure TRecorder.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  Add('start:' + Tag + '[' + AttrsStr(AttrNames, AttrValues,
    AttrHasValues) + ']' + PosStr(Self) + '<' +
    GetStartTagText() + '>');
end;

procedure TRecorder.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  Add('startend:' + Tag + '[' + AttrsStr(AttrNames, AttrValues,
    AttrHasValues) + ']' + PosStr(Self));
end;

procedure TRecorder.HandleEndTag(const Tag: string);
begin
  Add('end:' + Tag + PosStr(Self));
end;

procedure TRecorder.HandleData(const Data: string);
begin
  Add('data:' + Data + PosStr(Self));
end;

procedure TRecorder.HandleComment(const Data: string);
begin
  Add('comment:' + Data + PosStr(Self));
end;

procedure TRecorder.HandleDecl(const Data: string);
begin
  Add('decl:' + Data + PosStr(Self));
end;

procedure TRecorder.HandlePi(const Data: string);
begin
  Add('pi:' + Data + PosStr(Self));
end;

procedure TRecorder.HandleEntityRef(const Name: string);
begin
  Add('ent:' + Name + PosStr(Self));
end;

procedure TRecorder.HandleCharRef(const Name: string);
begin
  Add('char:' + Name + PosStr(Self));
end;

procedure TRecorder.UnknownDecl(const Data: string);
begin
  Add('unkdecl:' + Data + PosStr(Self));
end;

{ ---- CPython 3.12.13 goldens ---- }

type
  TGoldenRec = class(THTMLParser)
  public
    Ev: array of TJsonValue;
    procedure Push(V: TJsonValue);
    procedure P(const Kind, Text: string);
    function AttrsJ(const Names, Values: TStringArray;
      const Has: array of Boolean): TJsonValue;
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleEndTag(const Tag: string); override;
    procedure HandleData(const Data: string); override;
    procedure HandleComment(const Data: string); override;
    procedure HandleDecl(const Data: string); override;
    procedure HandlePi(const Data: string); override;
    procedure HandleEntityRef(const Name: string); override;
    procedure HandleCharRef(const Name: string); override;
    procedure UnknownDecl(const Data: string); override;
  end;

procedure TGoldenRec.Push(V: TJsonValue);
begin
  SetLength(Ev, Length(Ev) + 1);
  Ev[High(Ev)] := V;
end;

procedure TGoldenRec.P(const Kind, Text: string);
begin
  Push(JsonArray([JsonString(Kind), JsonString(Text),
    JsonInt(GetPosLine), JsonInt(GetPosCol)]));
end;

function TGoldenRec.AttrsJ(const Names, Values: TStringArray;
  const Has: array of Boolean): TJsonValue;
var
  I: Integer;
  V: TJsonValue;
begin
  Result := JsonArray([]);
  SetLength(Result.Items, Length(Names));
  for I := 0 to High(Names) do
  begin
    if Has[I] then
      V := JsonString(Values[I])
    else
      V := JsonNull;
    Result.Items[I] := JsonArray([JsonString(Names[I]), V]);
  end;
end;


procedure TGoldenRec.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  T: TJsonValue;
begin
  if HasStartTagText then
    T := JsonString(GetStartTagText)
  else
    T := JsonNull;
  Push(JsonArray([JsonString('start'), JsonString(Tag),
    AttrsJ(AttrNames, AttrValues, AttrHasValues),
    JsonInt(GetPosLine), JsonInt(GetPosCol), T]));
end;

procedure TGoldenRec.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  T: TJsonValue;
begin
  if HasStartTagText then
    T := JsonString(GetStartTagText)
  else
    T := JsonNull;
  Push(JsonArray([JsonString('startend'), JsonString(Tag),
    AttrsJ(AttrNames, AttrValues, AttrHasValues),
    JsonInt(GetPosLine), JsonInt(GetPosCol), T]));
end;

procedure TGoldenRec.HandleEndTag(const Tag: string);
begin
  P('end', Tag);
end;

procedure TGoldenRec.HandleData(const Data: string);
begin
  P('data', Data);
end;

procedure TGoldenRec.HandleComment(const Data: string);
begin
  P('comment', Data);
end;

procedure TGoldenRec.HandleDecl(const Data: string);
begin
  P('decl', Data);
end;

procedure TGoldenRec.HandlePi(const Data: string);
begin
  P('pi', Data);
end;

procedure TGoldenRec.HandleEntityRef(const Name: string);
begin
  P('entityref', Name);
end;

procedure TGoldenRec.HandleCharRef(const Name: string);
begin
  P('charref', Name);
end;

procedure TGoldenRec.UnknownDecl(const Data: string);
begin
  P('unknown', Data);
end;

function CpLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function RunHtmlCase(const C: string): string;
var
  J, Chunks: TJsonValue;
  R: TGoldenRec;
  I: Integer;
  Elem, Rest: TJsonValue;
  RawLeft: string;
begin
  J := JsonParse(C);
  R := TGoldenRec.Create(JsonGet(J, 'c').BoolValue,
    JsonGet(J, 's').BoolValue);
  try
    if JsonGet(J, 'n').BoolValue then
      R.SetSupportCData(False);
    try
      Chunks := JsonGet(J, 'f');
      for I := 0 to High(Chunks.Items) do
      begin
        R.Feed(Chunks.Items[I].StringValue);
        R.Push(JsonArray([JsonString('fed'), JsonInt(R.GetPosLine),
          JsonInt(R.GetPosCol)]));
      end;
      if JsonGet(J, 'e').BoolValue then
      begin
        R.Close;
        R.Push(JsonArray([JsonString('fed'), JsonInt(R.GetPosLine),
          JsonInt(R.GetPosCol)]));
      end;
    except
      on E: Exception do
        R.Push(JsonArray([JsonString('E'), JsonString(E.ClassName),
          JsonString(E.Message)]));
    end;
    if R.CDataElem = '' then
      Elem := JsonNull
    else
      Elem := JsonString(R.CDataElem);
    RawLeft := R.RawData;
    Rest := JsonArray([JsonString('last'), JsonString(R.LastTag), Elem,
      JsonInt(CpLen(RawLeft))]);
    R.Push(Rest);
    Result := JsonDump(JsonArray(R.Ev), -1, True, False);
  finally
    R.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to HtmlCaseCount - 1 do
  begin
    Got := RunHtmlCase(HtmlCases[I]);
    if Got <> HtmlExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 20 then
        WriteLn('golden ', I, ': ', Copy(HtmlCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 600), LineEnding,
          '  expected ', Copy(HtmlExpected[I], 1, 600));
    end;
    Check(Got = HtmlExpected[I], 'html.parser golden ' + IntToStr(I));
  end;
end;

var
  Rec: TRecorder;
  Doc: THtmlNode;
  Found: THtmlNodeArray;

procedure RunFeed(const S: string; Convert: Boolean = True);
begin
  Rec := TRecorder.Create(Convert);
  Rec.Log := nil;
  Rec.Feed(S);
  Rec.Close;
end;

procedure CheckLog(const Expected: array of string;
  const What: string);


var
  I: Integer;
  GotJoined, ExpJoined: string;
begin
  GotJoined := '';
  for I := 0 to High(Rec.Log) do
  begin
    if I > 0 then
      GotJoined := GotJoined + Chr(10);
    GotJoined := GotJoined + Rec.Log[I];
  end;
  ExpJoined := '';
  for I := 0 to High(Expected) do
  begin
    if I > 0 then
      ExpJoined := ExpJoined + Chr(10);
    ExpJoined := ExpJoined + Expected[I];
  end;
  CheckStr(ExpJoined, GotJoined, What);
  Rec.Free;
end;

begin
  RunFeed('<DIV Class="A" ID=main disabled>text<br/>tail</DIV>');
  CheckLog([
    'start:div[class=A,id=main,disabled=NULL](1,0)<<DIV Class="A" ID=main disabled>>',
    'data:text(1,32)',
    'startend:br[](1,36)',
    'data:tail(1,41)',
    'end:div(1,45)'], 'basic events golden');

  RunFeed('<p>a &amp; b &#65; &#x42; &copy;</p>');
  CheckLog([
    'start:p[](1,0)<<p>>',
    'data:a & b A B ©(1,3)',
    'end:p(1,32)'], 'entities convert golden');

  RunFeed('<p>a &amp; b &#65;</p>', False);
  CheckLog([
    'start:p[](1,0)<<p>>',
    'data:a (1,3)',
    'ent:amp(1,5)',
    'data: b (1,10)',
    'char:65(1,13)',
    'end:p(1,18)'], 'entities raw golden');

  RunFeed('<!-- hi --><a/><!--x-->');
  CheckLog([
    'comment: hi (1,0)',
    'startend:a[](1,11)',
    'comment:x(1,15)'], 'comment golden');

  RunFeed('<!DOCTYPE html><html></html>');
  CheckLog([
    'decl:DOCTYPE html(1,0)',
    'start:html[](1,15)<<html>>',
    'end:html(1,21)'], 'doctype golden');

  RunFeed('<?php echo 1 ?><a/>');
  CheckLog([
    'pi:php echo 1 ?(1,0)',
    'startend:a[](1,15)'], 'pi golden');

  RunFeed('<script>if (a<b) { x &amp; }</script>');
  CheckLog([
    'start:script[](1,0)<<script>>',
    'data:if (a<b) { x &amp; }(1,8)',
    'end:script(1,28)'], 'script cdata golden');

  RunFeed('<div><span');
  CheckLog([
    'start:div[](1,0)<<div>>'], 'incomplete eof golden');

  RunFeed('a < b and < notatag');
  CheckLog([
    'data:a (1,0)',
    'data:<(1,2)',
    'data: b and (1,3)',
    'data:<(1,10)',
    'data: notatag(1,11)'], 'text lt golden');

  RunFeed('<a href="?a=1&amp;b=2" title=''q &quot;x&quot;''>');
  CheckLog([
    'start:a[href=?a=1&b=2,title=q "x"](1,0)<<a href="?a=1&amp;b=2" title=''q &quot;x&quot;''>>'],
    'attr entities golden');

  RunFeed('<a href=/x/y>link</a>');
  CheckLog([
    'start:a[href=/x/y](1,0)<<a href=/x/y>>',
    'data:link(1,13)',
    'end:a(1,17)'], 'unquoted attr golden');

  RunFeed('<a><![CDATA[raw <>]]></a>');
  CheckLog([
    'start:a[](1,0)<<a>>',
    'unkdecl:CDATA[raw <>(1,3)',
    'end:a(1,21)'], 'cdata section golden');

  RunFeed('line1' + #10 + 'line2 <b>bold</b>' + #10 + 'line3');
  CheckLog([
    'data:line1' + #10 + 'line2 (1,0)',
    'start:b[](2,6)<<b>>',
    'data:bold(2,9)',
    'end:b(2,13)',
    'data:' + #10 + 'line3(2,17)'], 'getpos multiline golden');

  { incremental feed }
  Rec := TRecorder.Create(True);
  Rec.Log := nil;
  Rec.Feed('<di');
  CheckInt(0, Length(Rec.Log), 'feed incomplete no events golden');
  Rec.Feed('v>hi</div>');
  Rec.Close;
  CheckLog([
    'start:div[](1,0)<<div>>',
    'data:hi(1,5)',
    'end:div(1,7)'], 'feed split golden');

  { tree builder }
  Doc := ParseHtmlDocument(
    '<div class="x">hi<br>there<p>one<p>two</div>');
  CheckStr('#document', Doc.Tag, 'tree root tag golden');
  Found := Doc.FindAll('p');
  CheckInt(2, Length(Found), 'tree findall p golden');
  Check(Found[0].ChildCount = 2, 'tree naive nesting golden');
  CheckStr('x', Doc.FindFirst('div').AttrGet('class'),
    'tree attr golden');
  CheckStr('hithereonetwo', Doc.FindFirst('div').TextContent,
    'tree textcontent golden');
  CheckInt(0, Doc.FindFirst('br').ChildCount, 'tree void br golden');
  Doc.Free;

  Doc := ParseHtmlDocument('<!DOCTYPE html><html><body>hi</body></html>');
  Check(Doc.ChildAt(0).Kind = hnDoctype, 'tree doctype node golden');
  CheckStr('hi', Doc.FindFirst('body').TextContent,
    'tree body text golden');
  Doc.Free;

  TestGoldens;

  if TestFinish <> 0 then
    Halt(1);
end.
