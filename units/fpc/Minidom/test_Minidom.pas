program test_Minidom;

{ Console test runner for Minidom. The steps and their answers are those
  of real CPython 3.12 (src/minidom_goldens.py): nodes are made through
  the DOM and named by the steps. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, StringX, TestKit,
  ServerKit, Expat, Minidom;

{$I minidom_goldens.inc}

var
  Names: TStringList;
  Docs: TObjectList;
  Doc: TDocument;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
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
    Result := XNone
  else
    Result := XStr(S);
end;

function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
end;

function ErrorText(E: Exception): string;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
  if E is EDOMException then
    Result := Result + ' [code=' + IntToStr(EDOMException(E).Code) + ']';
end;

function NameOf(N: TObject): string;
var
  I: Integer;
begin
  if N = nil then
    Exit('None');
  for I := 0 to Names.Count - 1 do
    if Names.Objects[I] = N then
      Exit(Names[I]);
  Result := '?' + TDomNode(N).Repr;
end;

function NamesOf(L: TFPList): string;
var
  I: Integer;
begin
  Result := '';
  if L <> nil then
    for I := 0 to L.Count - 1 do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + NameOf(TObject(L[I]));
    end;
  Result := '[' + Result + ']';
end;

function G(const Name: string): TDomNode;
var
  I: Integer;
begin
  if Name = '-' then
    Exit(nil);
  I := Names.IndexOf(Name);
  if I < 0 then
    raise EPyKeyError.Create(R(Name));
  Result := TDomNode(Names.Objects[I]);
end;

procedure Put(const Name: string; N: TObject);
var
  I: Integer;
begin
  I := Names.IndexOf(Name);
  if I >= 0 then
    Names.Objects[I] := N
  else
    Names.AddObject(Name, N);
end;

procedure NewDocument(D: TDocument);
begin
  Docs.Add(D);
  Doc := D;
end;

function DoDoc(const A: TStringArray): string;
begin
  Names.Clear;
  NewDocument(GetDOMImplementation.CreateDocument(Opt(KitArg(A, 1, '-')),
    Opt(KitArg(A, 0, 'root')), nil));
  Put('doc', Doc);
  if Doc.DocumentElement <> nil then
    Put('root', Doc.DocumentElement);
  Result := '';
end;

function DoDoctype(const A: TStringArray): string;
var
  Dt: TDocumentType;
  D: TDocument;
begin
  Dt := GetDOMImplementation.CreateDocumentType(Opt(A[1]),
    Opt(KitArg(A, 2, '-')), Opt(KitArg(A, 3, '-')));
  Names.Clear;
  Put(A[0], Dt);
  try
    D := GetDOMImplementation.CreateDocument(Opt(KitArg(A, 4, '-')),
      Opt(KitArg(A, 5, '-')), Dt);
  except
    { CPython's doctype stays alive; this one is kept to the end }
    Docs.Add(Dt);
    raise;
  end;
  NewDocument(D);
  Put('doc', Doc);
  if Doc.DocumentElement <> nil then
    Put('root', Doc.DocumentElement);
  Result := 'doctype=' + NameOf(Doc.Doctype);
end;

function DoInfo(const Name: string): string;
var
  X: TDomNode;
begin
  X := G(Name);
  Result := 'type=' + IntToStr(X.NodeType) + ' name=' + RX(X.NodeName) +
    ' value=' + RX(X.NodeValue) + ' local=' + RX(X.LocalName) + ' prefix=' +
    RX(X.Prefix) + ' ns=' + RX(X.NamespaceURI) + ' parent=' +
    NameOf(X.ParentNode) + ' first=' + NameOf(X.FirstChild) + ' last=' +
    NameOf(X.LastChild) + ' prev=' + NameOf(X.PreviousSibling) + ' next=' +
    NameOf(X.NextSibling) + ' has=' + KitBool(X.HasChildNodes) +
    ' children=' + NamesOf(X.ChildNodes) + ' owner=' +
    NameOf(X.OwnerDocument);
end;

function DoXml(const A: TStringArray): string;
var
  X: TDomNode;
  Enc, St: string;
  Standalone: Integer;
begin
  X := G(A[0]);
  Enc := KitArg(A, 1, '-');
  St := KitArg(A, 2, '-');
  if St = '-' then
    Standalone := -1
  else
    Standalone := StrToInt(St);
  if Enc = '-' then
    Result := R(X.ToXml('', False, Standalone))
  else
    Result := PythonReprBytes(X.ToXml(Enc, True, Standalone));
end;

function DoPretty(const A: TStringArray): string;
var
  X: TDomNode;
  Enc: string;
begin
  X := G(A[0]);
  Enc := KitArg(A, 3, '-');
  if Enc = '-' then
    Result := R(X.ToPrettyXml(KitArg(A, 1, #9), KitArg(A, 2, #10)))
  else
    Result := PythonReprBytes(X.ToPrettyXml(KitArg(A, 1, #9),
      KitArg(A, 2, #10), Enc, True));
end;

function AttrInfo(const Name: string): string;
var
  At: TAttr;
begin
  At := TAttr(G(Name));
  Result := 'name=' + R(At.Name) + ' value=' + R(At.Value) + ' local=' +
    RX(At.LocalName) + ' prefix=' + RX(At.Prefix) + ' ns=' +
    RX(At.NamespaceURI) + ' owner=' + NameOf(At.OwnerElement) +
    ' specified=' + KitBool(At.Specified) + ' isId=' + KitBool(At.IsId) +
    ' children=' + IntToStr(At.ChildNodes.Count);
end;

function DoMap(const Name: string): string;
var
  M: TNamedNodeMap;
  K: TStringArray;
  I: Integer;
  Items, ItemsNS: string;
  At: TAttr;
  V: TFPList;
begin
  M := TElement(G(Name)).AttributeMap;
  K := M.Keys;
  Items := '';
  ItemsNS := '';
  V := M.Values;
  try
  for I := 0 to V.Count - 1 do
  begin
    At := TAttr(V[I]);
    if I > 0 then
    begin
      Items := Items + ', ';
      ItemsNS := ItemsNS + ', ';
    end;
    Items := Items + '(' + RX(At.NodeName) + ', ' + R(At.Value) + ')';
    ItemsNS := ItemsNS + '((' + RX(At.NamespaceURI) + ', ' +
      RX(At.LocalName) + '), ' + R(At.Value) + ')';
  end;
  finally
    V.Free;
  end;
  Result := 'len=' + IntToStr(M.Length) + ' keys=' + KitStrList(K) +
    ' items=[' + Items + '] itemsNS=[' + ItemsNS + '] item0=' +
    NameOf(M.Item(0)) + ' item9=' + NameOf(M.Item(9));
end;

function IsInt(const S: string): Boolean;
var
  V: Integer;
begin
  Result := TryStrToInt(S, V);
end;

function DoData(const A: TStringArray): string;
var
  X: TCharacterData;
  M: string;
begin
  X := TCharacterData(G(A[0]));
  Result := '';
  if Length(A) = 1 then
    Exit(R(X.Data) + ' len=' + IntToStr(X.Length));
  M := A[1];
  if M = 'substringData' then
    Result := R(X.SubstringData(StrToInt(A[2]), StrToInt(A[3])))
  else if M = 'appendData' then
    X.AppendData(A[2])
  else if M = 'insertData' then
    X.InsertData(StrToInt(A[2]), KitArg(A, 3))
  else if M = 'deleteData' then
    X.DeleteData(StrToInt(A[2]), StrToInt(A[3]))
  else if M = 'replaceData' then
    X.ReplaceData(StrToInt(A[2]), StrToInt(A[3]), A[4])
  else
    raise Exception.Create('unknown data method ' + M);
end;

function DoClone(const A: TStringArray): string;
var
  C: TDomNode;
begin
  C := G(A[1]).CloneNode(KitArg(A, 2, '1') = '1');
  if C is TDocument then
    Docs.Add(C);
  Put(A[0], C);
  if C = nil then
    Result := 'None'
  else
    Result := '';
end;

{ ---- parsing }

function Walk(X: TDomNode): string;
var
  E: TElement;
  M: TNamedNodeMap;
  A: TAttr;
  I: Integer;
begin
  Result := IntToStr(X.NodeType) + ':' + X.NodeName.S;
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

function Parsed(D: TDocument): string;
begin
  Names.Clear;
  NewDocument(D);
  Put('doc', D);
  if D.DocumentElement <> nil then
    Put('root', D.DocumentElement);
  if D.Doctype <> nil then
    Put('dt', D.Doctype);
  Result := Walk(D);
end;

function DoParse(const A: TStringArray; Bytes: Boolean): string;
begin
  if KitArg(A, 1, '1') = '1' then
  begin
    if Bytes then
      Result := Parsed(ParseStringBytes(KitArg(A, 0)))
    else
      Result := Parsed(ParseString(KitArg(A, 0)));
  end
  else if Bytes then
    Result := Parsed(ExpatParseStringBytes(KitArg(A, 0), False))
  else
    Result := Parsed(ExpatParseString(KitArg(A, 0), False));
end;

function DoParseFile(const A: TStringArray): string;
var
  Path, Data: string;
  F: TFileStream;
begin
  Path := GetTempFileName('', 'minidom');
  Data := KitArg(A, 0);
  F := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  try
    F := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
    try
      if KitArg(A, 1, '1') = '1' then
      begin
        Result := Parsed(Parse(Path));
        Result := Walk(Doc) + ' / ' + Parsed(Parse(F));
      end
      else
        Result := Parsed(ExpatParse(F, False));
    finally
      F.Free;
    end;
  finally
    DeleteFile(Path);
  end;
end;

function DoDocInfo: string;
begin
  Result := 'version=' + RX(Doc.Version) + ' encoding=' + RX(Doc.Encoding) +
    ' standalone=';
  case Doc.Standalone of
    0: Result := Result + 'False';
    1: Result := Result + 'True';
  else
    Result := Result + 'None';
  end;
end;

function DoDtInfo: string;
var
  Dt: TDocumentType;
  E: TEntity;
  N: TNotation;
  I: Integer;
begin
  Dt := Doc.Doctype;
  if Dt = nil then
    Exit('None');
  Result := 'name=' + RX(Dt.Name) + ' public=' + RX(Dt.PublicId) +
    ' system=' + RX(Dt.SystemId) + ' subset=' + RX(Dt.InternalSubset);
  for I := 0 to Dt.Entities.Length - 1 do
  begin
    E := TEntity(Dt.Entities.Item(I));
    Result := Result + ' entity(' + E.NodeName.S + ' ' + RX(E.PublicId) + ' ' +
      RX(E.SystemId) + ' ' + RX(E.NotationName) + ' ' + Walk(E) + ')';
  end;
  for I := 0 to Dt.Notations.Length - 1 do
  begin
    N := TNotation(Dt.Notations.Item(I));
    Result := Result + ' notation(' + N.NodeName.S + ' ' + RX(N.PublicId) +
      ' ' + RX(N.SystemId) + ')';
  end;
end;

function DoFind(const A: TStringArray): string;
var
  X: TDomNode;
  P: string;
begin
  X := Doc;
  for P in A[1].Split(['.']) do
    X := X.ChildNodes[StrToInt(P)];
  Put(A[0], X);
  Result := Walk(X);
end;

function DoEltInfo(const A: TStringArray): string;
var
  I: Integer;
  Info: TElementInfo;
  T: TTypeInfo;
begin
  I := Doc.ElemInfo.IndexOf(A[0]);
  if I < 0 then
    Exit('None');
  Info := TElementInfo(Doc.ElemInfo.Objects[I]);
  Result := 'content=' + KitBool(Info.IsElementContent) + ' empty=' +
    KitBool(Info.IsEmpty);
  if KitArg(A, 1, '-') <> '-' then
  begin
    T := Info.GetAttributeType(A[1]);
    Result := Result + ' id=' + KitBool(Info.IsId(A[1])) + ' type=' +
      RX(T.Name);
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  L: TNodeList;
  UD: TObject;
  S: TStringList;
begin
  Result := '';
  if Verb = '' then
  else if Verb = 'doc' then
    Result := DoDoc(A)
  else if Verb = 'doctype' then
    Result := DoDoctype(A)
  else if Verb = 'newdoc' then
    NewDocument(GetDOMImplementation.CreateDocument(Opt(A[0]), Opt(A[1]),
      nil))
  else if Verb = 'el' then
    Put(A[0], Doc.CreateElement(A[1]))
  else if Verb = 'elns' then
    Put(A[0], Doc.CreateElementNS(Opt(A[1]), A[2]))
  else if Verb = 'text' then
    Put(A[0], Doc.CreateTextNode(KitArg(A, 1)))
  else if Verb = 'cdata' then
    Put(A[0], Doc.CreateCDATASection(KitArg(A, 1)))
  else if Verb = 'comment' then
    Put(A[0], Doc.CreateComment(KitArg(A, 1)))
  else if Verb = 'pi' then
    Put(A[0], Doc.CreateProcessingInstruction(A[1], KitArg(A, 2)))
  else if Verb = 'frag' then
    Put(A[0], Doc.CreateDocumentFragment)
  else if Verb = 'attr' then
    Put(A[0], Doc.CreateAttribute(A[1]))
  else if Verb = 'attrns' then
    Put(A[0], Doc.CreateAttributeNS(Opt(A[1]), A[2]))
  else if Verb = 'append' then
    Result := NameOf(G(A[0]).AppendChild(G(A[1])))
  else if Verb = 'insert' then
    Result := NameOf(G(A[0]).InsertBefore(G(A[1]), G(A[2])))
  else if Verb = 'replace' then
    Result := NameOf(G(A[0]).ReplaceChild(G(A[1]), G(A[2])))
  else if Verb = 'remove' then
    Result := NameOf(G(A[0]).RemoveChild(G(A[1])))
  else if Verb = 'info' then
    Result := DoInfo(A[0])
  else if Verb = 'parse' then
    Result := DoParse(A, False)
  else if Verb = 'parsebytes' then
    Result := DoParse(A, True)
  else if Verb = 'parsefile' then
    Result := DoParseFile(A)
  else if Verb = 'walk' then
    Result := Walk(G(A[0]))
  else if Verb = 'docinfo' then
    Result := DoDocInfo
  else if Verb = 'dtinfo' then
    Result := DoDtInfo
  else if Verb = 'find' then
    Result := DoFind(A)
  else if Verb = 'eltinfo' then
    Result := DoEltInfo(A)
  else if Verb = 'xml' then
    Result := DoXml(A)
  else if Verb = 'pretty' then
    Result := DoPretty(A)
  else if Verb = 'repr' then
    Result := G(A[0]).Repr
  else if Verb = 'normalize' then
    G(A[0]).Normalize
  else if Verb = 'clone' then
    Result := DoClone(A)
  else if Verb = 'import' then
    Put(A[0], Doc.ImportNode(G(A[1]), KitArg(A, 2, '1') = '1'))
  else if Verb = 'unlink' then
    G(A[0]).Unlink
  else if (Verb = 'tags') or (Verb = 'tagsns') then
  begin
    if G(A[0]) is TDocument then
    begin
      if Verb = 'tags' then
        L := TDocument(G(A[0])).GetElementsByTagName(A[1])
      else
        L := TDocument(G(A[0])).GetElementsByTagNameNS(A[1], A[2]);
    end
    else if Verb = 'tags' then
      L := TElement(G(A[0])).GetElementsByTagName(A[1])
    else
      L := TElement(G(A[0])).GetElementsByTagNameNS(A[1], A[2]);
    try
      Result := NamesOf(L);
    finally
      L.Free;
    end;
  end
  else if Verb = 'docel' then
    Result := NameOf(Doc.DocumentElement)
  else if Verb = 'feature' then
    Result := KitBool(Doc.Implementation_.HasFeature(A[0],
      Opt(KitArg(A, 1, '-'))))
  else if Verb = 'supported' then
    Result := KitBool(G(A[0]).IsSupported(A[1], Opt(KitArg(A, 2, '-'))))
  else if Verb = 'set' then
    TElement(G(A[0])).SetAttribute(A[1], A[2])
  else if Verb = 'setns' then
    TElement(G(A[0])).SetAttributeNS(Opt(A[1]), A[2], A[3])
  else if Verb = 'get' then
    Result := R(TElement(G(A[0])).GetAttribute(A[1]))
  else if Verb = 'getns' then
    Result := R(TElement(G(A[0])).GetAttributeNS(Opt(A[1]), A[2]))
  else if Verb = 'has' then
    Result := KitBool(TElement(G(A[0])).HasAttribute(A[1]))
  else if Verb = 'hasns' then
    Result := KitBool(TElement(G(A[0])).HasAttributeNS(Opt(A[1]), A[2]))
  else if Verb = 'hasattrs' then
    Result := KitBool(TElement(G(A[0])).HasAttributes)
  else if Verb = 'remattr' then
    TElement(G(A[0])).RemoveAttribute(A[1])
  else if Verb = 'remattrns' then
    TElement(G(A[0])).RemoveAttributeNS(Opt(A[1]), A[2])
  else if Verb = 'node' then
  begin
    Put(A[0], TElement(G(A[1])).GetAttributeNode(A[2]));
    Result := NameOf(G(A[0]));
  end
  else if Verb = 'nodens' then
  begin
    Put(A[0], TElement(G(A[1])).GetAttributeNodeNS(Opt(A[2]), A[3]));
    Result := NameOf(G(A[0]));
  end
  else if Verb = 'setnode' then
    Result := NameOf(TElement(G(A[0])).SetAttributeNode(TAttr(G(A[1]))))
  else if Verb = 'remnode' then
    Result := NameOf(TElement(G(A[0])).RemoveAttributeNode(TAttr(G(A[1]))))
  else if Verb = 'attrinfo' then
    Result := AttrInfo(A[0])
  else if Verb = 'setvalue' then
    TAttr(G(A[0])).Value := A[1]
  else if Verb = 'setprefix' then
    TAttr(G(A[0])).AttrPrefix := Opt(A[1])
  else if Verb = 'map' then
    Result := DoMap(A[0])
  else if Verb = 'mapset' then
    TElement(G(A[0])).AttributeMap.SetItem(A[1], A[2])
  else if Verb = 'mapdel' then
    TElement(G(A[0])).AttributeMap.DelItem(A[1])
  else if Verb = 'mapget' then
    Result := NameOf(TElement(G(A[0])).AttributeMap.GetItem(A[1]))
  else if Verb = 'mapgetns' then
    Result := NameOf(TElement(G(A[0])).AttributeMap.GetItemNS(Opt(A[1]),
      A[2]))
  else if Verb = 'mapremove' then
    Result := NameOf(TElement(G(A[0])).AttributeMap.RemoveNamedItem(A[1]))
  else if Verb = 'mapremovens' then
    Result := NameOf(TElement(G(A[0])).AttributeMap.RemoveNamedItemNS(
      Opt(A[1]), A[2]))
  else if Verb = 'mapsetnode' then
    Result := NameOf(TElement(G(A[0])).AttributeMap.SetNamedItem(G(A[1])))
  else if Verb = 'mapcontains' then
    Result := KitBool(TElement(G(A[0])).AttributeMap.Contains(A[1]))
  else if Verb = 'setid' then
    TElement(G(A[0])).SetIdAttribute(A[1])
  else if Verb = 'setidns' then
    TElement(G(A[0])).SetIdAttributeNS(Opt(A[1]), A[2])
  else if Verb = 'byid' then
    Result := NameOf(Doc.GetElementById(A[0]))
  else if Verb = 'rename' then
    Result := NameOf(Doc.RenameNode(G(A[0]), Opt(A[1]), A[2]))
  else if Verb = 'data' then
    Result := DoData(A)
  else if Verb = 'split' then
  begin
    Put(A[0], TText(G(A[1])).SplitText(StrToInt(A[2])));
    Result := R(TText(G(A[0])).Data);
  end
  else if Verb = 'whole' then
    Result := R(TText(G(A[0])).WholeText)
  else if Verb = 'replacewhole' then
    Result := NameOf(TText(G(A[0])).ReplaceWholeText(KitArg(A, 1)))
  else if Verb = 'setdata' then
    TCharacterData(G(A[0])).Data := A[1]
  else if Verb = 'pidata' then
    with TProcessingInstruction(G(A[0])) do
      Result := R(Target) + ' ' + R(Data) + ' ' + RX(NodeName) + ' ' +
        RX(NodeValue)
  else if Verb = 'userdata' then
  begin
    if KitArg(A, 2, '-') = '-' then
      UD := G(A[0]).GetUserData(A[1])
    else
    begin
      S := TStringList.Create;
      S.Text := A[2];
      Docs.Add(S);
      UD := G(A[0]).SetUserData(A[1], S, nil);
    end;
    if UD = nil then
      Result := 'None'
    else
      Result := R(TrimRight(TStringList(UD).Text));
  end
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

{ elements a and A have rules of their own, and the ids x and X are two }
procedure CheckNamesByCase;
var
  D: TDocument;

  function PlaceOf(const Id: string): Integer;
  var
    Found: TElement;
  begin
    Result := -1;
    Found := D.GetElementById(Id);
    if Found <> nil then
      Result := D.DocumentElement.ChildNodes.IndexOf(Found);
  end;

begin
  D := Minidom.ParseString('<!DOCTYPE r [<!ATTLIST a k ID #IMPLIED>' +
    '<!ATTLIST A k CDATA #IMPLIED>]><r><a k="x"/><a k="X"/><A k="y"/></r>');
  try
    CheckInt(-1, PlaceOf('y'), 'an attribute that is no id');
    CheckInt(0, PlaceOf('x'), 'the id x');
    CheckInt(1, PlaceOf('X'), 'the id X');
  finally
    D.Free;
  end;
end;

begin
  Names := TStringList.Create;
  Docs := TObjectList.Create(True);
  try
    KitRun(STEPS, @Step, @ErrorText);
  finally
    Docs.Free;
    Names.Free;
  end;
  CheckNamesByCase;
  Halt(TestFinish);
end.
