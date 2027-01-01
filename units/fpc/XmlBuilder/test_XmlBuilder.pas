program test_XmlBuilder;

{ Console test runner for XmlBuilder, and for what the units Minidom,
  PullDom, Sax and ElemTree have of the rest of the package xml: filters,
  fragments, domreg, documents made with a parser, URLs, QName values. The
  steps and their answers are those of real CPython 3.12
  (src/xmlbuilder_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, PyErrors, PyIO, StringX, TestKit, ServerKit, Expat,
  ElemTree, Minidom, PullDom, Sax, XmlBuilder;

{$I xmlbuilder_goldens.inc}

type
  { answers by rules: s:tag=2 at the start and a:tag=3 at the end }
  TRuleFilter = class(TDOMBuilderFilter)
  private
    FRules: TStringArray;
    FLog: string;
    function Answer(const Kind: string; Node: TDomNode): Integer;
  public
    function AcceptNode(Element: TDomNode): Integer; override;
    function StartContainer(Element: TDomNode): Integer; override;
  end;

  { a DOM with one feature }
  TLimited = class(TDOMImplementation)
  public
    function HasFeature(const Feature: string; const AVersion: TXmlStr):
      Boolean; override;
  end;

var
  B: TDOMBuilder;
  Doc: TDocument;
  Limited: TLimited;

function TRuleFilter.Answer(const Kind: string; Node: TDomNode): Integer;
var
  Key: string;
  I: Integer;
begin
  Key := Kind + Node.NodeName.S;
  FLog := FLog + Key + ' ';
  Result := FILTER_ACCEPT;
  for I := 0 to High(FRules) do
    if Copy(FRules[I], 1, Length(Key) + 1) = Key + '=' then
      Result := StrToInt(Copy(FRules[I], Length(Key) + 2, MaxInt));
end;

function TRuleFilter.AcceptNode(Element: TDomNode): Integer;
begin
  Result := Answer('a:', Element);
end;

function TRuleFilter.StartContainer(Element: TDomNode): Integer;
begin
  Result := Answer('s:', Element);
end;

function TLimited.HasFeature(const Feature: string;
  const AVersion: TXmlStr): Boolean;
begin
  Result := (Feature = 'special') and AVersion.Has and (AVersion.S = '7');
end;

function MakeLimited: TDOMImplementation;
begin
  Result := Limited;
end;

function R(const S: string): string;
begin
  Result := StringX.PythonReprStr(S);
end;

function RX(const S: TXmlStr): string;
begin
  if S.Has then
    Result := R(S.S)
  else
    Result := 'None';
end;

function Opt(const S: string): TXmlStr;
begin
  if S = '-' then
    Result := Minidom.XNone
  else
    Result := Minidom.XStr(S);
end;

{ repr of bytes, without the b }
function RB(const A: TByteArray): string;
var
  S: RawByteString;
begin
  SetLength(S, Length(A));
  if Length(A) > 0 then
    Move(A[0], S[1], Length(A));
  Result := 'b' + R(S);
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
  Result := Result + ': ' + E.Message;
  if E is EDOMException then
    Result := Result + ' [code=' + IntToStr(EDOMException(E).Code) + ']';
end;

function Walk(X: TDomNode): string;
var
  E: TElement;
  M: TNamedNodeMap;
  A: TAttr;
  I: Integer;
  Names: string;
begin
  Result := IntToStr(X.NodeType) + ':' + X.NodeName.S;
  if X is TDocumentType then
  begin
    Names := '';
    for I := 0 to TDocumentType(X).Entities.Seq.Count - 1 do
      Names := Names + ' ' +
        TDomNode(TDocumentType(X).Entities.Seq[I]).NodeName.S;
    for I := 0 to TDocumentType(X).Notations.Seq.Count - 1 do
      Names := Names + ' ' +
        TDomNode(TDocumentType(X).Notations.Seq[I]).NodeName.S;
    Result := Result + '{' + Copy(Names, 2, MaxInt) + '}';
  end;
  if X.NodeValue.Has then
    Result := Result + '=' + R(X.NodeValue.S);
  if X.NodeType = ELEMENT_NODE then
  begin
    E := TElement(X);
    if E.NamespaceURI.Has or E.Prefix.Has then
      Result := Result + '{' + RX(E.NamespaceURI) + ' ' + RX(E.Prefix) +
        ' ' + RX(E.LocalName) + '}';
    M := E.AttributeMap;
    if M.Length > 0 then
    begin
      Result := Result + '[';
      for I := 0 to M.Length - 1 do
      begin
        A := M.Item(I);
        if I > 0 then
          Result := Result + ' ';
        Result := Result + A.Name + '(' + RX(A.NamespaceURI) + ' ' +
          RX(A.Prefix) + ' ' + RX(A.LocalName) + ')=' + RX(A.NodeValue);
      end;
      Result := Result + ']';
    end;
  end;
  if (X.ChildNodes <> nil) and (X.ChildNodes.Count > 0) then
  begin
    Result := Result + '(';
    for I := 0 to X.ChildNodes.Count - 1 do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Walk(X.ChildNodes[I]);
    end;
    Result := Result + ')';
  end;
end;

{ the document of the steps that follow }
procedure Keep(D: TDocument);
begin
  Doc.Free;
  Doc := D;
end;

procedure Reset;
begin
  B.Free;
  B := TDOMBuilder.Create;
  Keep(nil);
end;

function DoFeature(const Name: string): string;
begin
  Result := KitBool(B.SupportsFeature(Name)) + ' ' +
    KitBool(B.CanSetFeature(Name, False)) + ' ' +
    KitBool(B.CanSetFeature(Name, True));
  Result := Result + ' ' + KitBool(B.GetFeature(Name));
end;

procedure DoParse(const Text: string);
var
  Input: TDOMInputSource;
  Stream: TBytesIO;
begin
  Input := XmlBuilder.CreateDOMInputSource;
  Stream := TBytesIO.Create(PyIO.BytesOf(Text));
  try
    Input.ByteStream := Stream;
    Keep(B.Parse(Input));
  finally
    Input.Free;
    Stream.Free;
  end;
end;

function DoFilter(const A: TStringArray): string;
var
  F: TRuleFilter;
  Answer: string;
begin
  F := TRuleFilter.Create;
  try
    if A[0] <> '' then
      F.FRules := A[0].Split([',']);
    F.WhatToShow := LongWord(StrToInt64(A[1]));
    B.Filter := F;
    try
      DoParse(A[2]);
      Answer := Walk(Doc);
    except
      on E: Exception do
        Answer := ErrorText(E);
    end;
    if F.FLog = '' then
      F.FLog := ' ';
    Result := F.FLog + '/ ' + Answer;
  finally
    B.Filter := nil;
    F.Free;
  end;
end;

function DoSysId(const Uri: string): string;
var
  Input: TDOMInputSource;
  D: TDocument;
begin
  Input := TDOMInputSource.Create;
  try
    Input.SystemId := Minidom.XStr(Uri);
    D := B.Parse(Input);
    Result := Walk(D);
    D.Free;
  finally
    Input.Free;
  end;
end;

function DoResolve(const Pub, Uri: string): string;
var
  Resolver: TDOMEntityResolver;
  S: TDOMInputSource;
begin
  Resolver := TDOMEntityResolver.Create;
  S := nil;
  try
    S := Resolver.ResolveEntity(Opt(Pub), Uri);
    Result := RX(S.PublicId) + ' ' + RX(S.SystemId) + ' ' +
      RX(S.Encoding) + ' ' + RX(S.BaseURI) + ' ' + RB(S.ByteStream.Read);
  finally
    S.Free;
    Resolver.Free;
  end;
end;

function DoLs(const What, Arg: string): string;
var
  Other: TDocument;
begin
  Result := 'None';
  case What of
    'async':
      begin
        if Arg <> '-' then
          Doc.SetAsync(Arg = '1');
        Result := KitBool(Doc.GetAsync);
      end;
    'abort': Doc.Abort;
    'load': Doc.Load(Arg);
    'loadXML': Doc.LoadXML(Arg);
    'save': Result := R(Doc.SaveXML(nil));
    'saveroot': Result := R(Doc.SaveXML(Doc.DocumentElement));
    'saveself': Result := R(Doc.SaveXML(Doc));
  else
    Other := Minidom.ParseString('<o/>');
    try
      Result := R(Doc.SaveXML(Other.DocumentElement));
    finally
      Other.Free;
    end;
  end;
end;

function DoFrag(const A: TStringArray): string;
var
  Context: TDomNode;
  F: TDocumentFragment;
  Stream: TIOStream;
  Parts: TStringArray;
  Ns, Same: Boolean;
  Kind: string;
  I: Integer;
begin
  Context := Doc;
  if A[0] <> '' then
  begin
    Parts := A[0].Split(['.']);
    for I := 0 to High(Parts) do
      Context := Context.ChildNodes[StrToInt(Parts[I])];
  end;
  Ns := KitArg(A, 2, '1') = '1';
  Kind := KitArg(A, 3, 'str');
  if Kind = 'file' then
  begin
    Stream := TIOStream.Create(TBytesIO.Create(PyIO.BytesOf(A[1])), True);
    try
      F := Minidom.ParseFragment(Stream, Context, Ns);
    finally
      Stream.Free;
    end;
  end
  else if Kind = 'bytes' then
    F := Minidom.ParseFragmentBytes(A[1], Context, Ns)
  else
    F := Minidom.ParseFragmentString(A[1], Context, Ns);
  if F = nil then
    Exit('None');
  Same := True;
  for I := 0 to F.ChildNodes.Count - 1 do
    Same := Same and (F.ChildNodes[I].OwnerDocument = Doc);
  Result := KitBool(Same) + ' ' + Walk(F);
  if A[0] <> '' then
  begin
    Context.AppendChild(F);
    Result := Result + ' / ' + Doc.ToXml;
  end;
end;

function DoFeatures(const S: string): string;
var
  F: TDomFeatures;
  I: Integer;
begin
  F := Minidom.ParseFeatureString(S);
  Result := '';
  for I := 0 to High(F) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(F[I].Name) + ', ' + RX(F[I].Version) + ')';
  end;
  Result := '[' + Result + ']';
end;

function ImplName(D: TDOMImplementation): string;
begin
  if D = nil then
    Result := 'None'
  else if D is TLimited then
    Result := 'Limited'
  else
    Result := 'DOMImplementation';
end;

function DoFind(const A: TStringArray): string;
begin
  if A[0] = '-' then
    Result := ImplName(Minidom.FindDOMImplementation('', KitArg(A, 1)))
  else
    Result := ImplName(Minidom.FindDOMImplementation(A[0], KitArg(A, 1)));
end;

function DoEvents(const A: TStringArray): string;
var
  Parser: TXMLReader;
  Stream: TBytesIO;
begin
  Parser := nil;
  Stream := nil;
  try
    if Pos('p', A[1]) > 0 then
      Parser := Sax.MakeParser;
    if Pos('s', A[1]) > 0 then
      Keep(PullDom.ParseDocumentString(A[0], Parser))
    else
    begin
      Stream := TBytesIO.Create(PyIO.BytesOf(A[0]));
      Keep(PullDom.ParseDocument(Stream, Parser,
        StrToIntDef(KitArg(A, 2), 0)));
    end;
  finally
    Stream.Free;
    Parser.Free;
  end;
  Result := Walk(Doc);
end;

function DoSax(const Url: string): string;
var
  Output: TStringIO;
  Handler: TXMLGenerator;
begin
  Output := TStringIO.Create;
  Handler := TXMLGenerator.Create(Output, 'iso-8859-1', True);
  try
    Sax.Parse(Url, Handler);
    Result := R(Output.GetValue);
  finally
    Handler.Free;
    Output.Free;
  end;
end;

function DoPrepare(const SysId, Base: string): string;
var
  S: TInputSource;
begin
  S := Sax.PrepareInputSource(SysId, Base);
  try
    Result := RX(S.GetSystemId) + ' ' + RB(S.GetByteStream.Read);
  finally
    S.Free;
  end;
end;

function DoQName(const A: TStringArray): string;
var
  E, C: ElemTree.TElement;
  Default_, Tag, Key, Value, Kinds: string;
  Keys, Parts: TStringArray;
  I, P: Integer;
begin
  Default_ := '';
  Tag := A[1];
  if Copy(Tag, 1, 1) = '!' then
  begin
    Parts := Tag.Split(['!']);
    Default_ := Parts[1];
    Tag := Parts[2];
  end;
  E := ElemTree.TElement.Create(Tag);
  try
    for I := 2 to High(A) do
    begin
      P := Pos('=', A[I]);
      { the = in the braces of a name is none here }
      Key := Copy(A[I], 1, P - 1);
      Value := Copy(A[I], P + 1, MaxInt);
      if Copy(Value, 1, 1) = '=' then
        E.SetQName(Key, Copy(Value, 2, MaxInt))
      else
        E.SetAttr(Key, Value);
    end;
    if Default_ = '' then
      C := ElemTree.SubElement(E, 'c')
    else
      C := ElemTree.SubElement(E, Tag);
    Keys := E.Keys;
    for I := 0 to High(Keys) do
      if E.IsQName(Keys[I]) then
        C.SetQName(Keys[I], E.Get(Keys[I]))
      else
        C.SetAttr(Keys[I], E.Get(Keys[I]));
    if High(A) >= 2 then
      C.SetAttr(Copy(A[2], 1, Pos('=', A[2]) - 1), 'plain');
    Result := R(ElemTree.ToString(E, 'unicode', A[0], xdDefault, Default_));
    Kinds := '';
    for I := 0 to High(Keys) do
      Kinds := Kinds + ', ' + KitBool(E.IsQName(Keys[I]));
    for I := 0 to High(Keys) do
      Kinds := Kinds + ', ' + KitBool(C.IsQName(Keys[I]));
    Result := Result + ' [' + Copy(Kinds, 3, MaxInt) + ']';
  finally
    E.Release;
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  I, P: Integer;
  F: TNodeFilter;
  Input: TDOMInputSource;
begin
  Result := '';
  case Verb of
    'new': Reset;
    'create':
      begin
        { a failure keeps the one before }
        I := StrToInt(A[0]);
        FreeAndNil(B);
        try
          B := XmlBuilder.CreateDOMBuilder(I, Opt(KitArg(A, 1, '-')));
        except
          B := TDOMBuilder.Create;
          raise;
        end;
      end;
    'writer': XmlBuilder.CreateDOMWriter;
    'set':
      for I := 0 to High(A) do
      begin
        P := Pos('=', A[I]);
        B.SetFeature(Copy(A[I], 1, P - 1), Copy(A[I], P + 1, 9) = '1');
      end;
    'feature': Result := DoFeature(KitArg(A, 0));
    'parse':
      begin
        DoParse(A[0]);
        Result := Walk(Doc);
      end;
    'filter': Result := DoFilter(A);
    'nofilter':
      begin
        F := TNodeFilter.Create;
        try
          Result := IntToStr(F.AcceptNode(nil));
        finally
          F.Free;
        end;
      end;
    'empty':
      begin
        Input := TDOMInputSource.Create;
        try
          B.Parse(Input).Free;
        finally
          Input.Free;
        end;
      end;
    'context': B.ParseWithContext(nil, nil, StrToInt(A[0]));
    'uri':
      begin
        Keep(B.ParseURI(KitArg(A, 0)));
        Result := Walk(Doc);
      end;
    'sysid': Result := DoSysId(KitArg(A, 0));
    'resolve': Result := DoResolve(A[0], A[1]);
    'ls': Result := DoLs(A[0], KitArg(A, 1, '-'));
    'doc':
      begin
        Keep(Minidom.ExpatParseString(A[0], KitArg(A, 1, '1') = '1'));
        Result := Walk(Doc);
      end;
    'frag': Result := DoFrag(A);
    'features': Result := DoFeatures(KitArg(A, 0));
    'register': Minidom.RegisterDOMImplementation(A[0], @MakeLimited);
    'find': Result := DoFind(A);
    'minidom': Result := ImplName(Minidom.GetDOMImplementation(KitArg(A, 0)));
    'events': Result := DoEvents(A);
    'sax': Result := DoSax(A[0]);
    'prepare': Result := DoPrepare(A[0], KitArg(A, 1));
    'qname': Result := DoQName(A);
  else
    raise Exception.Create('no step ' + Verb);
  end;
end;

begin
  Limited := TLimited.Create;
  Reset;
  KitRun(STEPS, @Step, @ErrorText);
  Keep(nil);
  B.Free;
  Limited.Free;
  Halt(TestFinish);
end.
