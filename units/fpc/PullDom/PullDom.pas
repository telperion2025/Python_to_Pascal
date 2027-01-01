unit PullDom;

{ PullDom - Free Pascal port of Python's xml.dom.pulldom.

  Translated in source order from Lib/xml/dom/pulldom.py (CPython
  v3.12.13) over the Sax and Minidom units: the event names, PullDOM (the
  content handler that makes minidom nodes and links the events), the
  ErrorHandler, DOMEventStream (getEvent, expandNode, iteration, reset,
  clear, the slurping fallback for a reader that cannot feed), SAX2DOM,
  parse and parseString. Here are also parse and parseString of minidom
  with a parser or a buffer size (_do_pulldom_parse).

  Adaptations:
  - An event is a TPullEvent record: Token and Node. A pending comment or
    processing instruction, before the document exists, keeps its strings
    in the cell until buildDocument makes its node. getEvent returns False
    for None, and Next is __next__.
  - The cells of the event list belong to the PullDOM. The document of a
    PullDOM belongs to it, with every node the document made, and is freed
    with it; clear only drops the reference. DOMEventStream owns its
    PullDOM (reset keeps the old one alive until the stream is freed), the
    parser made by make_parser and the stream that parse or parseString
    opened; a parser or stream that the caller gives stays the caller's.
  - attrs._attrs of the AttributesNSImpl is not changed in place: the
    xmlns attributes are added to a copy of its names and values.
  - The event names are EVT_START_ELEMENT and so on: COMMENT and
    CHARACTERS would be the names of PullDOM's methods. Their values are
    Python's strings.
  - The uri -> prefix dicts are lists of pairs in insertion order. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, Expat, Sax, Minidom;

const
  EVT_START_ELEMENT = 'START_ELEMENT';
  EVT_END_ELEMENT = 'END_ELEMENT';
  EVT_COMMENT = 'COMMENT';
  EVT_START_DOCUMENT = 'START_DOCUMENT';
  EVT_END_DOCUMENT = 'END_DOCUMENT';
  EVT_PROCESSING_INSTRUCTION = 'PROCESSING_INSTRUCTION';
  EVT_IGNORABLE_WHITESPACE = 'IGNORABLE_WHITESPACE';
  EVT_CHARACTERS = 'CHARACTERS';

  default_bufsize = 16384 - 20;

type
  TPullEvent = record
    Token: string;
    Node: TDomNode;
  end;

  { [(token, node), next] }
  TPullCell = class
  public
    HasEvent: Boolean;
    Event: TPullEvent;
    { a pending (EVT_PROCESSING_INSTRUCTION, target, data) or (EVT_COMMENT, s) }
    Target, Data: string;
    Next: TPullCell;
  end;

  { a uri -> prefix dict }
  TNsDict = class
  public
    Keys, Values: array of TXmlStr;
    function IndexOf(const Key: TXmlStr): Integer;
    procedure Put(const Key, Value: TXmlStr);
    function Get(const Key: TXmlStr): TXmlStr;
    function Copy: TNsDict;
  end;

  TPullDOM = class(TContentHandler)
  protected
    FCells: TObjectList;
    FNsContexts: TObjectList;
    FCurrentContext: TNsDict;
    FXmlnsAttrs: array of record
      Name: string;
      Value: TXmlStr;
    end;
    FHasXmlnsAttrs: Boolean;
    FPendingEvents: TFPList;
    FPendingNone: Boolean;
    FOwnedDocument: TDocument;
    function NewCell(const Token: string; Node: TDomNode): TPullCell;
    procedure Append(Cell: TPullCell);
    procedure Push(Node: TDomNode);
    function Pop: TDomNode;
    function BuildDocument(const Uri: TXmlStr; const TagName: string):
      TDomNode;
  public
    DocumentFactory: TDOMImplementation;
    Document: TDocument;
    FirstEvent, LastEvent: TPullCell;
    ElementStack: TFPList;
    constructor Create; override;
    constructor CreateFactory(ADocumentFactory: TDOMImplementation);
    destructor Destroy; override;
    procedure StartPrefixMapping(const Prefix, Uri: TXmlStr); override;
    procedure EndPrefixMapping(const Prefix: TXmlStr); override;
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); override;
    procedure EndElementNS(const Name: TSaxName; const QName: TXmlStr);
      override;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      override;
    procedure EndElement(const Name: string); override;
    procedure Comment(const S: string); virtual;
    procedure ProcessingInstruction(const Target, Data: string); override;
    procedure IgnorableWhitespace(const Chars: string); override;
    procedure Characters(const Chars: string); override;
    procedure StartDocument; override;
    procedure EndDocument; override;
    procedure Clear;
    { the document is the caller's from now on }
    function TakeDocument: TDocument;
  end;

  TPullErrorHandler = class(TErrorHandler)
  public
    procedure Warning(E: ESAXParseException); override;
    procedure Error(E: ESAXParseException); override;
    procedure FatalError(E: ESAXParseException); override;
  end;

  TDOMEventStream = class
  protected
    FOldPullDoms: TObjectList;
    FOwnsParser, FOwnsStream: Boolean;
    FSlurp, FEmit: Boolean;
    function Slurp(out Event: TPullEvent): Boolean;
    function Emit(out Event: TPullEvent): Boolean;
  public
    Stream: TIOBase;
    Parser: TXMLReader;
    BufSize: Integer;
    PullDom: TPullDOM;
    constructor Create(AStream: TIOBase; AParser: TXMLReader;
      ABufSize: Integer; OwnsStream, OwnsParser: Boolean);
    destructor Destroy; override;
    procedure Reset;
    { __next__: False for StopIteration }
    function Next(out Event: TPullEvent): Boolean;
    procedure ExpandNode(Node: TDomNode);
    { False for None }
    function GetEvent(out Event: TPullEvent): Boolean;
    procedure Clear;
  end;

  TSAX2DOM = class(TPullDOM)
  public
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); override;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      override;
    procedure ProcessingInstruction(const Target, Data: string); override;
    procedure IgnorableWhitespace(const Chars: string); override;
    procedure Characters(const Chars: string); override;
  end;

{ the stream is the caller's; Parser nil makes one with make_parser;
  BufSize 0 is default_bufsize }
function Parse(Stream: TIOBase; Parser: TXMLReader = nil;
  BufSize: Integer = 0): TDOMEventStream; overload;
function Parse(const FileName: string; Parser: TXMLReader = nil;
  BufSize: Integer = 0): TDOMEventStream; overload;
function ParseString(const S: string; Parser: TXMLReader = nil):
  TDOMEventStream;

{ minidom.parse(file, parser, bufsize) and parseString(string, parser); the
  caller owns the document. Without a parser and a size they are those of
  the unit Minidom. }
function ParseDocument(Stream: TIOBase; Parser: TXMLReader = nil;
  BufSize: Integer = 0): TDocument; overload;
function ParseDocument(const FileName: string; Parser: TXMLReader = nil;
  BufSize: Integer = 0): TDocument; overload;
function ParseDocumentString(const S: string; Parser: TXMLReader = nil):
  TDocument;

implementation

uses
  StringX;

function CpLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { not the bytes: following bytes do not count }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function Truthy(const S: TXmlStr): Boolean;
begin
  { there, and not empty }
  Result := S.Has and (S.S <> '');
end;

function SameKey(const A, B: TXmlStr): Boolean;
begin
  Result := (A.Has = B.Has) and (not A.Has or (A.S = B.S));
end;

{ TNsDict }

function TNsDict.IndexOf(const Key: TXmlStr): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if SameKey(Keys[I], Key) then
      Exit(I);
  Result := -1;
end;

procedure TNsDict.Put(const Key, Value: TXmlStr);
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
  begin
    I := Length(Keys);
    SetLength(Keys, I + 1);
    SetLength(Values, I + 1);
    Keys[I] := Key;
  end;
  Values[I] := Value;
end;

function TNsDict.Get(const Key: TXmlStr): TXmlStr;
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
  begin
    { the key can be None }
    if Key.Has then
      raise EPyKeyError.Create(PythonReprStr(Key.S))
    else
      raise EPyKeyError.Create('None');
  end;
  Result := Values[I];
end;

function TNsDict.Copy: TNsDict;
begin
  Result := TNsDict.Create;
  { dynamic arrays are shared, so copy them }
  Result.Keys := System.Copy(Keys);
  Result.Values := System.Copy(Values);
end;

{ TPullDOM }

constructor TPullDOM.Create;
begin
  CreateFactory(nil);
end;

constructor TPullDOM.CreateFactory(ADocumentFactory: TDOMImplementation);
begin
  inherited Create;
  FCells := TObjectList.Create(True);
  DocumentFactory := ADocumentFactory;
  { an empty cell, whose Next is the first event }
  FirstEvent := TPullCell.Create;
  FCells.Add(FirstEvent);
  LastEvent := FirstEvent;
  { the elements that are open }
  ElementStack := TFPList.Create;
  FNsContexts := TObjectList.Create(True);
  FCurrentContext := TNsDict.Create;
  { this prefix is always known }
  FCurrentContext.Put(XStr(XML_NAMESPACE), XStr('xml'));
  FNsContexts.Add(FCurrentContext);
  FPendingEvents := TFPList.Create;
  FPendingNone := False;
end;

destructor TPullDOM.Destroy;
begin
  FPendingEvents.Free;
  FNsContexts.Free;
  ElementStack.Free;
  FCells.Free;
  FOwnedDocument.Free;
  inherited Destroy;
end;

function TPullDOM.NewCell(const Token: string; Node: TDomNode): TPullCell;
begin
  Result := TPullCell.Create;
  FCells.Add(Result);
  { the first cell has none }
  Result.HasEvent := True;
  Result.Event.Token := Token;
  Result.Event.Node := Node;
end;

procedure TPullDOM.Append(Cell: TPullCell);
begin
  { at the end of the chain }
  LastEvent.Next := Cell;
  LastEvent := Cell;
end;

procedure TPullDOM.Push(Node: TDomNode);
begin
  ElementStack.Add(Node);
end;

function TPullDOM.Pop: TDomNode;
begin
  if ElementStack.Count = 0 then
    raise EPyIndexError.Create('pop from empty list');
  Result := TDomNode(ElementStack[ElementStack.Count - 1]);
  ElementStack.Delete(ElementStack.Count - 1);
end;

procedure TPullDOM.StartPrefixMapping(const Prefix, Uri: TXmlStr);
var
  N: Integer;
  P: TXmlStr;
begin
  FHasXmlnsAttrs := True;
  N := Length(FXmlnsAttrs);
  SetLength(FXmlnsAttrs, N + 1);
  if Truthy(Prefix) then
    FXmlnsAttrs[N].Name := Prefix.S
  else
    FXmlnsAttrs[N].Name := 'xmlns';
  FXmlnsAttrs[N].Value := Uri;
  { self._ns_contexts.append(self._current_context.copy()): the copy is
    what endPrefixMapping restores, and the current dict changes }
  { the current one always stays the last in the list }
  FNsContexts.Add(FCurrentContext.Copy);
  FNsContexts.Exchange(FNsContexts.Count - 1, FNsContexts.Count - 2);
  if Truthy(Prefix) then
    { an empty prefix is the same as none }
    P := Prefix
  else
    P := XNone;
  FCurrentContext.Put(Uri, P);
end;

procedure TPullDOM.EndPrefixMapping(const Prefix: TXmlStr);
var
  Popped: TNsDict;
begin
  { self._current_context = self._ns_contexts.pop() }
  if FNsContexts.Count < 2 then
    raise EPyIndexError.Create('pop from empty list');
  Popped := TNsDict(FNsContexts[FNsContexts.Count - 2]);
  { the list owns it, so it is freed here }
  FNsContexts.Delete(FNsContexts.Count - 1);
  FCurrentContext := Popped;
end;

procedure TPullDOM.StartElementNS(const Name: TSaxName; const QName: TXmlStr;
  Attrs: TAttributesNSImpl);
const
  xmlns_uri = 'http://www.w3.org/2000/xmlns/';
var
  Names: TSaxNameArray;
  Vals: array of TXmlStr;
  I, J, N: Integer;
  Key: TSaxName;
  TagName, AQName: string;
  Prefix: TXmlStr;
  Node: TElement;
  Attr: TAttr;
  Found: Boolean;
begin
  Names := Attrs.Keys;
  SetLength(Vals, Length(Names));
  { a copy, as more can be added }
  for I := 0 to High(Names) do
    Vals[I] := XStr(Attrs.GetValue(Names[I]));
  { the namespaces of this element become attributes too }
  if FHasXmlnsAttrs then
  begin
    for I := 0 to High(FXmlnsAttrs) do
    begin
      Key.Uri := XStr(xmlns_uri);
      Key.Local := FXmlnsAttrs[I].Name;
      Found := False;
      for J := 0 to High(Names) do
        { the same name again gets the new value }
        if SameKey(Names[J].Uri, Key.Uri) and (Names[J].Local = Key.Local)
        then
        begin
          Vals[J] := FXmlnsAttrs[I].Value;
          Found := True;
        end;
      if not Found then
      begin
        N := Length(Names);
        SetLength(Names, N + 1);
        SetLength(Vals, N + 1);
        Names[N] := Key;
        Vals[N] := FXmlnsAttrs[I].Value;
      end;
    end;
    { they only belong to this element }
    FXmlnsAttrs := nil;
  end;
  if Truthy(Name.Uri) then
  begin
    { build the name from the prefix that is in use }
    if not QName.Has then
    begin
      Prefix := FCurrentContext.Get(Name.Uri);
      if Truthy(Prefix) then
        TagName := Prefix.S + ':' + Name.Local
      else
        TagName := Name.Local;
    end
    else
      TagName := QName.S;
    { the first element makes the document }
    if Document <> nil then
      Node := Document.CreateElementNS(Name.Uri, TagName)
    else
      Node := TElement(BuildDocument(Name.Uri, TagName));
  end
  else if Document <> nil then
    Node := Document.CreateElement(Name.Local)
  else
    Node := TElement(BuildDocument(XNone, Name.Local));

  for I := 0 to High(Names) do
  begin
    if SameKey(Names[I].Uri, XStr(xmlns_uri)) then
    begin
      { without a prefix }
      if Names[I].Local = 'xmlns' then
        AQName := Names[I].Local
      else
        AQName := 'xmlns:' + Names[I].Local;
      Attr := Document.CreateAttributeNS(Names[I].Uri, AQName);
      Node.SetAttributeNodeNS(Attr);
    end
    else if Truthy(Names[I].Uri) then
    begin
      Prefix := FCurrentContext.Get(Names[I].Uri);
      if Truthy(Prefix) then
        AQName := Prefix.S + ':' + Names[I].Local
      else
        AQName := Names[I].Local;
      Attr := Document.CreateAttributeNS(Names[I].Uri, AQName);
      Node.SetAttributeNodeNS(Attr);
    end
    else
    begin
      Attr := Document.CreateAttribute(Names[I].Local);
      Node.SetAttributeNode(Attr);
    end;
    { the value comes last, for all three kinds }
    Attr.NodeValue := Vals[I];
  end;

  Append(NewCell(EVT_START_ELEMENT, Node));
  { open until its end comes }
  Push(Node);
end;

procedure TPullDOM.EndElementNS(const Name: TSaxName; const QName: TXmlStr);
begin
  { the same node as at its start }
  Append(NewCell(EVT_END_ELEMENT, Pop));
end;

procedure TPullDOM.StartElement(const Name: string; Attrs: TAttributesImpl);
var
  Node: TElement;
  Attr: TAttr;
  Keys: TStringArray;
  I: Integer;
begin
  if Document <> nil then
    Node := Document.CreateElement(Name)
  else
    Node := TElement(BuildDocument(XNone, Name));
  Keys := Attrs.Keys;
  for I := 0 to High(Keys) do
  begin
    Attr := Document.CreateAttribute(Keys[I]);
    Attr.Value := Attrs.GetValue(Keys[I]);
    Node.SetAttributeNode(Attr);
  end;
  Append(NewCell(EVT_START_ELEMENT, Node));
  Push(Node);
end;

procedure TPullDOM.EndElement(const Name: string);
begin
  Append(NewCell(EVT_END_ELEMENT, Pop));
end;

procedure TPullDOM.Comment(const S: string);
var
  Cell: TPullCell;
begin
  if Document <> nil then
    Append(NewCell(EVT_COMMENT, Document.CreateComment(S)))
  { no document yet, so keep it until there is one }
  else
  begin
    Cell := NewCell(EVT_COMMENT, nil);
    Cell.Data := S;
    FPendingEvents.Add(Cell);
  end;
end;

procedure TPullDOM.ProcessingInstruction(const Target, Data: string);
var
  Cell: TPullCell;
begin
  if Document <> nil then
    Append(NewCell(EVT_PROCESSING_INSTRUCTION,
      Document.CreateProcessingInstruction(Target, Data)))
  else
  begin
    if FPendingNone then
      raise EPyAttributeError.Create(
        '''NoneType'' object has no attribute ''append''');
    Cell := NewCell(EVT_PROCESSING_INSTRUCTION, nil);
    Cell.Target := Target;
    Cell.Data := Data;
    FPendingEvents.Add(Cell);
  end;
end;

procedure TPullDOM.IgnorableWhitespace(const Chars: string);
begin
  Append(NewCell(EVT_IGNORABLE_WHITESPACE, Document.CreateTextNode(Chars)));
end;

procedure TPullDOM.Characters(const Chars: string);
begin
  Append(NewCell(EVT_CHARACTERS, Document.CreateTextNode(Chars)));
end;

procedure TPullDOM.StartDocument;
begin
  if DocumentFactory = nil then
    DocumentFactory := GetDOMImplementation;
end;

function TPullDOM.BuildDocument(const Uri: TXmlStr; const TagName: string):
  TDomNode;
var
  Node: TDocument;
  I: Integer;
  E: TPullCell;
begin
  { also makes the first element }
  Node := DocumentFactory.CreateDocument(Uri, XStr(TagName), nil);
  FOwnedDocument.Free;
  FOwnedDocument := Node;
  Document := Node;
  { this event must come first }
  Append(NewCell(EVT_START_DOCUMENT, Node));
  Push(Node);
  { what came before the first element }
  for I := 0 to FPendingEvents.Count - 1 do
  begin
    E := TPullCell(FPendingEvents[I]);
    if E.Event.Token = EVT_PROCESSING_INSTRUCTION then
      E.Event.Node := Document.CreateProcessingInstruction(E.Target, E.Data)
    else if E.Event.Token = EVT_COMMENT then
      E.Event.Node := Document.CreateComment(E.Data)
    else
      raise EPyAssertionError.Create('(''Unknown pending event '', ' +
        PythonReprStr(E.Event.Token) + ')');
    LastEvent.Next := E;
    LastEvent := E;
  end;
  FPendingEvents.Clear;
  { from now on nothing is kept any more }
  FPendingNone := True;
  Result := Node.FirstChild;
end;

procedure TPullDOM.EndDocument;
begin
  { LastEvent stays where it is, as in Python }
  LastEvent.Next := NewCell(EVT_END_DOCUMENT, Document);
  Pop;
end;

procedure TPullDOM.Clear;
begin
  Document := nil;
end;

function TPullDOM.TakeDocument: TDocument;
begin
  Result := FOwnedDocument;
  FOwnedDocument := nil;
end;

{ TPullErrorHandler }

procedure TPullErrorHandler.Warning(E: ESAXParseException);
begin
  WriteLn(E.Message);
end;

procedure TPullErrorHandler.Error(E: ESAXParseException);
begin
  raise E;
end;

procedure TPullErrorHandler.FatalError(E: ESAXParseException);
begin
  raise E;
end;

{ TDOMEventStream }

constructor TDOMEventStream.Create(AStream: TIOBase; AParser: TXMLReader;
  ABufSize: Integer; OwnsStream, OwnsParser: Boolean);
begin
  inherited Create;
  FOldPullDoms := TObjectList.Create(True);
  Stream := AStream;
  Parser := AParser;
  BufSize := ABufSize;
  FOwnsStream := OwnsStream;
  FOwnsParser := OwnsParser;
  { if not hasattr(self.parser, 'feed'): self.getEvent = self._slurp }
  FSlurp := not (Parser is TIncrementalParser);
  Reset;
end;

destructor TDOMEventStream.Destroy;
begin
  if FOwnsParser then
    Parser.Free;
  if FOwnsStream then
    Stream.Free;
  PullDom.Free;
  FOldPullDoms.Free;
  inherited Destroy;
end;

procedure TDOMEventStream.Reset;
begin
  if PullDom <> nil then
    { its nodes may still be in use }
    FOldPullDoms.Add(PullDom);
  PullDom := TPullDOM.Create;
  Parser.SetFeature(feature_namespaces, True);
  Parser.SetContentHandler(PullDom);
end;

function TDOMEventStream.Next(out Event: TPullEvent): Boolean;
begin
  Result := GetEvent(Event);
end;

procedure TDOMEventStream.ExpandNode(Node: TDomNode);
var
  Event: TPullEvent;
  Got: Boolean;
  Parents: TFPList;
begin
  { the first event behind the start of Node }
  Got := GetEvent(Event);
  Parents := TFPList.Create;
  try
    Parents.Add(Node);
    while Got do
    begin
      { the end of Node itself }
      if Event.Node = Node then
        Exit;
      { the end of an element is no new node }
      if Event.Token <> EVT_END_ELEMENT then
        TDomNode(Parents[Parents.Count - 1]).AppendChild(Event.Node);
      { what follows lies in it }
      if Event.Token = EVT_START_ELEMENT then
        Parents.Add(Event.Node)
      else if Event.Token = EVT_END_ELEMENT then
        Parents.Delete(Parents.Count - 1);
      Got := GetEvent(Event);
    end;
  finally
    Parents.Free;
  end;
end;

function TDOMEventStream.GetEvent(out Event: TPullEvent): Boolean;
var
  Text: string;
  Bytes: PyTypes.TByteArray;
begin
  Event.Token := '';
  Event.Node := nil;
  { all was read before, so only hand it out }
  if FEmit then
    Exit(Emit(Event));
  if FSlurp then
    Exit(Slurp(Event));
  { the chain was used up, so start a new one }
  if PullDom.FirstEvent.Next = nil then
    PullDom.LastEvent := PullDom.FirstEvent;
  { read on until there is an event }
  while PullDom.FirstEvent.Next = nil do
  begin
    if Stream is TTextIOBase then
    begin
      Text := TTextIOBase(Stream).Read(BufSize);
      { the end of the stream }
      if Text = '' then
      begin
        TIncrementalParser(Parser).Close;
        Exit(False);
      end;
      TIncrementalParser(Parser).Feed(Text);
    end
    else
    begin
      Bytes := TBinaryIOBase(Stream).Read(BufSize);
      if Length(Bytes) = 0 then
      begin
        TIncrementalParser(Parser).Close;
        Exit(False);
      end;
      TIncrementalParser(Parser).FeedBytes(BytesToRaw(Bytes));
    end;
  end;
  { take the first one out of the chain }
  Event := PullDom.FirstEvent.Next.Event;
  PullDom.FirstEvent.Next := PullDom.FirstEvent.Next.Next;
  Result := True;
end;

function TDOMEventStream.Slurp(out Event: TPullEvent): Boolean;
begin
  { all at once, as this parser cannot stop }
  Parser.Parse(Stream);
  FEmit := True;
  Result := Emit(Event);
end;

function TDOMEventStream.Emit(out Event: TPullEvent): Boolean;
begin
  if PullDom.FirstEvent.Next = nil then
    raise EPyTypeError.Create('''NoneType'' object is not subscriptable');
  Event := PullDom.FirstEvent.Next.Event;
  PullDom.FirstEvent.Next := PullDom.FirstEvent.Next.Next;
  Result := True;
end;

procedure TDOMEventStream.Clear;
begin
  PullDom.Clear;
  if FOwnsParser then
    { only what this object made or was given to keep }
    Parser.Free;
  Parser := nil;
  if FOwnsStream then
    Stream.Free;
  Stream := nil;
  FOwnsParser := False;
  FOwnsStream := False;
end;

{ TSAX2DOM }

procedure TSAX2DOM.StartElementNS(const Name: TSaxName; const QName: TXmlStr;
  Attrs: TAttributesNSImpl);
var
  CurNode, ParentNode: TDomNode;
begin
  inherited StartElementNS(Name, QName, Attrs);
  CurNode := TDomNode(ElementStack[ElementStack.Count - 1]);
  { the one below is its parent }
  ParentNode := TDomNode(ElementStack[ElementStack.Count - 2]);
  ParentNode.AppendChild(CurNode);
end;

procedure TSAX2DOM.StartElement(const Name: string; Attrs: TAttributesImpl);
var
  CurNode, ParentNode: TDomNode;
begin
  inherited StartElement(Name, Attrs);
  CurNode := TDomNode(ElementStack[ElementStack.Count - 1]);
  ParentNode := TDomNode(ElementStack[ElementStack.Count - 2]);
  ParentNode.AppendChild(CurNode);
end;

function LastNode(P: TPullDOM): TDomNode;
begin
  { node = self.lastEvent[0][1] }
  if not P.LastEvent.HasEvent then
    raise EPyTypeError.Create('''NoneType'' object is not subscriptable');
  Result := P.LastEvent.Event.Node;
{ the node that the call above has just made }
end;

procedure TSAX2DOM.ProcessingInstruction(const Target, Data: string);
begin
  inherited ProcessingInstruction(Target, Data);
  TDomNode(ElementStack[ElementStack.Count - 1]).AppendChild(LastNode(Self));
end;

procedure TSAX2DOM.IgnorableWhitespace(const Chars: string);
begin
  inherited IgnorableWhitespace(Chars);
  TDomNode(ElementStack[ElementStack.Count - 1]).AppendChild(LastNode(Self));
end;

procedure TSAX2DOM.Characters(const Chars: string);
begin
  inherited Characters(Chars);
  TDomNode(ElementStack[ElementStack.Count - 1]).AppendChild(LastNode(Self));
end;

{ parse and parseString }

function Parse(Stream: TIOBase; Parser: TXMLReader; BufSize: Integer):
  TDOMEventStream;
var
  Owns: Boolean;
begin
  { 0 stands for the usual size }
  if BufSize = 0 then
    BufSize := default_bufsize;
  Owns := Parser = nil;
  if Owns then
    Parser := MakeParser;
  Result := TDOMEventStream.Create(Stream, Parser, BufSize, False, Owns);
end;

function Parse(const FileName: string; Parser: TXMLReader;
  BufSize: Integer): TDOMEventStream;
var
  Stream: TIOBase;
  Owns: Boolean;
begin
  if BufSize = 0 then
    BufSize := default_bufsize;
  Stream := OpenBinary(FileName, 'rb');
  Owns := Parser = nil;
  try
    if Owns then
      Parser := MakeParser;
  except
    { nobody else would free it }
    Stream.Free;
    raise;
  end;
  Result := TDOMEventStream.Create(Stream, Parser, BufSize, True, Owns);
end;

function ParseString(const S: string; Parser: TXMLReader): TDOMEventStream;
var
  Buf: TStringIO;
  Owns: Boolean;
begin
  { bufsize = len(string), in code points }
  Buf := TStringIO.Create(S);
  Owns := Parser = nil;
  try
    if Owns then
      Parser := MakeParser;
  except
    Buf.Free;
    raise;
  end;
  Result := TDOMEventStream.Create(Buf, Parser, CpLen(S), True,
    Owns);
end;

{ _do_pulldom_parse; frees the events }
function WholeDocument(Events: TDOMEventStream): TDocument;
var
  Root: TPullEvent;
begin
  try
    if not Events.GetEvent(Root) then
      raise EPyTypeError.Create('cannot unpack non-iterable NoneType object');
    Events.ExpandNode(Root.Node);
    Result := Events.PullDom.TakeDocument;
    Events.Clear;
  finally
    Events.Free;
  end;
end;

function ParseDocument(Stream: TIOBase; Parser: TXMLReader;
  BufSize: Integer): TDocument;
var
  Source: TIOStream;
begin
  if (Parser <> nil) or (BufSize <> 0) then
    Exit(WholeDocument(Parse(Stream, Parser, BufSize)));
  if Stream is TTextIOBase then
    Exit(Minidom.ParseString(TTextIOBase(Stream).Read));
  Source := TIOStream.Create(Stream as TBinaryIOBase);
  try
    Result := Minidom.Parse(Source);
  finally
    Source.Free;
  end;
end;

function ParseDocument(const FileName: string; Parser: TXMLReader;
  BufSize: Integer): TDocument;
begin
  if (Parser <> nil) or (BufSize <> 0) then
    Result := WholeDocument(Parse(FileName, Parser, BufSize))
  else
    Result := Minidom.Parse(FileName);
end;

function ParseDocumentString(const S: string; Parser: TXMLReader): TDocument;
begin
  if Parser <> nil then
    Result := WholeDocument(ParseString(S, Parser))
  else
    Result := Minidom.ParseString(S);
end;

end.
