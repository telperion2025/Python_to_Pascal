unit ElemTree;

{ ElemTree - Free Pascal port of Python's xml.etree.ElementTree and
  xml.etree.ElementPath.

  Translated from CPython 3.12 Lib/xml/etree/ElementTree.py and
  ElementPath.py, in source order, over the Expat unit (the translation
  of pyexpat): Element with its list and attribute protocol, SubElement,
  Comment, ProcessingInstruction, QName, ElementTree with parse, find*,
  iter and write, the serializers for xml, html and text with
  _namespaces and register_namespace, tostring, tostringlist, dump,
  indent, parse, iterparse, XMLPullParser, XML/fromstring, XMLID,
  fromstringlist, TreeBuilder, XMLParser, canonicalize and
  C14NWriterTarget; ElementPath's tokenizer,
  selectors and find, findall, iterfind and findtext.

  Adaptations:
  - An element is reference-counted (Pascal has no garbage collector): a
    parent holds a reference to each child, as do a TElementTree, a
    TreeBuilder for what it made and an XMLPullParser for the elements
    of its events. Create gives the caller a reference; Release drops it
    (Free is right only for an element nobody else holds). Copy shares
    the children as __copy__ does. What find, findall, iter and [] give
    is borrowed. XML, parse and TreeBuilder.close give a new reference.
  - The tag of a comment or a processing instruction is the function
    Comment or ProcessingInstruction in Python; here the element's Kind
    says so (ekComment, ekPI), and ekNone is the tag None. A QName is
    its text: a tag or an attribute name given as a QName is the same as
    its str. A QName as the value of an attribute is set with SetQName,
    and reads as its text; one as the text of an element, which Python
    cannot serialize, is not supported.
  - text and tail are strings that can be None: Text reads '' for None,
    HasText says which, and TextValue is the TXmlStr.
  - attrib is an ordered list of name/value pairs with the dict
    operations of Element (get, set, keys, items) and AttribDelete.
  - Selectors are evaluated eagerly into arrays, so iterfind is findall;
    the selector cache is not kept (it changes no result).
  - An XMLParser target is a TXmlTarget, whose Methods say which of the
    methods of a Python target exist. The payload of a start-ns event is
    (prefix, uri) and of an end-ns event None when the target has no
    start_ns or end_ns; a target's start_ns and end_ns return nothing.
  - write takes a file name or a PyIO stream; dump writes to a PyIO text
    stream (stdout without one).
  - copy.deepcopy of an element is DeepCopy.
  - canonicalize takes the options as a TC14NOptions record, and an
    empty list in it is None. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, Expat;

const
  VERSION = '1.3.0';

type
  ESyntaxError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { ParseError(SyntaxError), with code and position }
  EParseError = class(ESyntaxError)
  public
    Code: Integer;
    Line, Column: Int64;
    function PyName: string; override;
  end;

  TElementKind = (ekTag, ekNone, ekComment, ekPI);

  TElement = class;
  TElementArray = array of TElement;

  { xml.etree.ElementTree.Element }
  TElement = class
  private
    FRefCount: Integer;
    FKind: TElementKind;
    FTag: string;
    FText, FTail: TXmlStr;
    FNames, FValues: TStringArray;
    { the values that are QNames }
    FValueIsQName: array of Boolean;
    FChildren: TElementArray;
    FCount: Integer;
    function GetText: string;
    procedure SetText(const V: string);
    function GetTail: string;
    procedure SetTail(const V: string);
    procedure SetHasText(V: Boolean);
    procedure SetHasTail(V: Boolean);
    function GetItem(Index: Integer): TElement;
    procedure SetItem(Index: Integer; Element: TElement);
    function AttrIndex(const Key: string): Integer;
    procedure SliceBounds(Start, Stop: Int64; out Lo, Hi: Integer);
    procedure IterInto(var List: TElementArray; var N: Integer;
      const ATag: string; All: Boolean);
    procedure IterTextInto(var List: TStringArray; var N: Integer);
  public
    { Element(tag, attrib): Attrib is name, value, name, value ... }
    constructor Create(const ATag: string); overload;
    constructor Create(const ATag: string;
      const Attrib: array of string); overload;
    { Element(None) }
    constructor CreateNone;
    constructor CreateKind(AKind: TElementKind);
    destructor Destroy; override;
    procedure AddRef;
    procedure Release;
    function MakeElement(const ATag: string;
      const Attrib: TStringArray): TElement; virtual;
    { copy.copy: the children are shared }
    function Copy: TElement;
    { copy.deepcopy }
    function DeepCopy: TElement;
    function Len: Integer;
    property Items[Index: Integer]: TElement read GetItem
      write SetItem; default;
    function ChildAt(Index: Integer): TElement;
    { elem[start:stop]; MaxInt for an omitted bound, -MaxInt-1 too }
    function GetSlice(Start, Stop: Int64): TElementArray;
    procedure SetSlice(Start, Stop: Int64; const Elements: array of TElement);
    procedure Delete(Index: Integer);
    procedure DeleteSlice(Start, Stop: Int64);
    procedure Append(Subelement: TElement);
    procedure Extend(const Elements: array of TElement);
    procedure Insert(Index: Integer; Subelement: TElement);
    procedure Remove(Subelement: TElement);
    function Find(const Path: string): TElement; overload;
    function Find(const Path: string;
      const Namespaces: array of string): TElement; overload;
    { findtext(path, default=None) }
    function FindTextValue(const Path: string; const Default: TXmlStr;
      const Namespaces: array of string): TXmlStr;
    function FindText(const Path: string;
      const Default: string = ''): string; overload;
    function FindText(const Path: string; const Default: string;
      const Namespaces: array of string): string; overload;
    function FindAll(const Path: string): TElementArray; overload;
    function FindAll(const Path: string;
      const Namespaces: array of string): TElementArray; overload;
    function IterFind(const Path: string;
      const Namespaces: array of string): TElementArray;
    procedure Clear;
    { get(key, default=None) }
    function GetValue(const Key: string): TXmlStr;
    function Get(const Key: string; const Default: string = ''): string;
    function HasAttr(const Key: string): Boolean;
    { set(key, value) }
    procedure SetAttr(const Key, Value: string);
    { set(key, QName(TextOrUri, ATag)) }
    procedure SetQName(const Key, TextOrUri: string;
      const ATag: string = '');
    { whether the value of Key is a QName }
    function IsQName(const Key: string): Boolean;
    { del elem.attrib[key] }
    procedure AttribDelete(const Key: string);
    procedure AttribClear;
    function Keys: TStringArray;
    procedure AttribItems(out Names, Values: TStringArray);
    function AttribCount: Integer;
    { iter(tag=None); '*' is None too }
    function Iter: TElementArray; overload;
    function Iter(const ATag: string): TElementArray; overload;
    function IterText: TStringArray;
    property Kind: TElementKind read FKind write FKind;
    property Tag: string read FTag write FTag;
    property Text: string read GetText write SetText;
    property HasText: Boolean read FText.Has write SetHasText;
    property TextValue: TXmlStr read FText write FText;
    property Tail: string read GetTail write SetTail;
    property HasTail: Boolean read FTail.Has write SetHasTail;
    property TailValue: TXmlStr read FTail write FTail;
    property RefCount: Integer read FRefCount;
  end;

  TXmlDeclaration = (xdDefault, xdNo, xdYes);

  { ElementTree }
  TElementTree = class
  private
    FRoot: TElement;
    procedure SetRoot(Element: TElement);
  public
    constructor Create(Element: TElement = nil);
    destructor Destroy; override;
    function GetRoot: TElement;
    function Parse(const FileName: string): TElement; overload;
    function Parse(Source: TBinaryIOBase): TElement; overload;
    function Iter(const ATag: string = '*'): TElementArray;
    function Find(const Path: string): TElement; overload;
    function Find(const Path: string;
      const Namespaces: array of string): TElement; overload;
    function FindText(const Path: string;
      const Default: string = ''): string;
    function FindTextValue(const Path: string; const Default: TXmlStr;
      const Namespaces: array of string): TXmlStr;
    function FindAll(const Path: string): TElementArray; overload;
    function FindAll(const Path: string;
      const Namespaces: array of string): TElementArray; overload;
    function IterFind(const Path: string;
      const Namespaces: array of string): TElementArray;
    procedure Write(const FileName: string; const Encoding: string = '';
      XmlDeclaration: TXmlDeclaration = xdDefault;
      const DefaultNamespace: string = ''; const Method: string = '';
      ShortEmptyElements: Boolean = True); overload;
    procedure Write(Stream: TIOBase; const Encoding: string = '';
      XmlDeclaration: TXmlDeclaration = xdDefault;
      const DefaultNamespace: string = ''; const Method: string = '';
      ShortEmptyElements: Boolean = True); overload;
    property Root: TElement read FRoot write SetRoot;
  end;

  TTargetMethod = (tmStart, tmEnd, tmData, tmComment, tmPI, tmStartNs,
    tmEndNs, tmDoctype, tmClose);
  TTargetMethods = set of TTargetMethod;

  { the target of an XMLParser }
  TXmlTarget = class
  public
    { the methods that this target has }
    function Methods: TTargetMethods; virtual;
    function Start(const ATag: string;
      const Attrib: TStringArray): TElement; virtual;
    function EndTag(const ATag: string): TElement; virtual;
    procedure Data(const S: string); virtual;
    function Comment(const AText: TXmlStr): TElement; virtual;
    function PI(const Target: string; const AText: TXmlStr): TElement;
      virtual;
    procedure StartNs(const Prefix, Uri: string); virtual;
    procedure EndNs(const Prefix: string); virtual;
    procedure Doctype(const Name: string; const PubId: TXmlStr;
      const System: string); virtual;
    { close(): a new reference, or nil }
    function Close: TElement; virtual;
  end;

  TElementFactory = function(const ATag: string;
    const Attrib: TStringArray): TElement of object;
  TCommentFactory = function(const AText: TXmlStr): TElement of object;
  TPIFactory = function(const Target: string;
    const AText: TXmlStr): TElement of object;

  { TreeBuilder }
  TTreeBuilder = class(TXmlTarget)
  private
    FData: TStringArray;
    FElem: TElementArray;
    FLast: TElement;
    FRoot: TElement;
    FTail: Boolean;
    FMade: TList;
    FCommentFactory: TCommentFactory;
    FPIFactory: TPIFactory;
    FFactory: TElementFactory;
    procedure Flush;
    procedure Made(E: TElement);
    function HandleSingle(E: TElement; Insert: Boolean): TElement;
  public
    InsertComments, InsertPIs: Boolean;
    constructor Create(ElementFactory: TElementFactory = nil;
      CommentFactory: TCommentFactory = nil; PIFactory: TPIFactory = nil;
      AInsertComments: Boolean = False; AInsertPIs: Boolean = False);
    destructor Destroy; override;
    function Methods: TTargetMethods; override;
    function Close: TElement; override;
    procedure Data(const S: string); override;
    function Start(const ATag: string;
      const Attrib: TStringArray): TElement; override;
    function EndTag(const ATag: string): TElement; override;
    function Comment(const AText: TXmlStr): TElement; override;
    function PI(const Target: string; const AText: TXmlStr): TElement;
      override;
  end;

  { an event of XMLPullParser and iterparse: (event, elem), or
    (event, (prefix, uri)) for start-ns, (event, None) for end-ns }
  TEtEvent = record
    Event: string;
    Elem: TElement;
    Prefix, Uri: string;
    { an exception that the queue holds in the place of an event }
    Error: Exception;
  end;

  TEventQueue = class
  private
    FItems: array of TEtEvent;
    FHead, FCount: Integer;
  public
    destructor Destroy; override;
    procedure Append(const Ev: TEtEvent);
    procedure AppendError(E: Exception);
    { False when empty; raises a queued exception }
    function PopLeft(out Ev: TEtEvent): Boolean;
    function Count: Integer;
  end;

  { XMLParser }
  TXMLParser = class
  private
    FParser: TExpatParser;
    FTarget: TXmlTarget;
    FOwnsTarget: Boolean;
    FNames: TObject;
    FDoctype: TStringArray;
    FInDoctype: Boolean;
    FEntityNames, FEntityValues: TStringArray;
    FVersion: string;
    FQueue: TEventQueue;
    FKeep: TList;
    FEvStart, FEvEnd, FEvStartNs, FEvEndNs, FEvComment, FEvPI: string;
    function FixName(const Key: string): string;
    procedure HStart(const Name: string; const Attrs: TStringArray);
    procedure HEnd(const Name: string);
    procedure HStartNs(const Prefix, Uri: TXmlStr);
    procedure HEndNs(const Prefix: TXmlStr);
    procedure HData(const S: string);
    procedure HComment(const AData: TXmlStr);
    procedure HPI(const Target: string; const AData: TXmlStr);
    procedure HDefault(const S: string);
    procedure EvStart(const Name: string; const Attrs: TStringArray);
    procedure EvEnd(const Name: string);
    procedure EvStartNs(const Prefix, Uri: TXmlStr);
    procedure EvEndNs(const Prefix: TXmlStr);
    procedure EvComment(const AData: TXmlStr);
    procedure EvPI(const Target: string; const AData: TXmlStr);
    function DoStart(const Name: string;
      const Attrs: TStringArray): TElement;
    procedure Push(const Event: string; E: TElement;
      const Prefix: string = ''; const Uri: string = '');
    procedure NeedParser;
  public
    { XMLParser(target=None, encoding=None); the parser owns a target
      that it makes, not one it is given }
    constructor Create(Target: TXmlTarget = nil); overload;
    constructor Create(Target: TXmlTarget; const Encoding: string);
      overload;
    destructor Destroy; override;
    procedure SetEvents(Queue: TEventQueue;
      const EventsToReport: array of string);
    procedure Feed(const Data: string);
    procedure FeedBytes(const Data: RawByteString);
    { close(): what target.close() gives }
    function Close: TElement;
    procedure Flush;
    { self.entity[name] = value }
    procedure SetEntity(const Name, Value: string);
    property Parser: TExpatParser read FParser;
    property Target: TXmlTarget read FTarget;
    property Version: string read FVersion;
  end;

  { XMLPullParser }
  TXMLPullParser = class
  private
    FQueue: TEventQueue;
    FParser: TXMLParser;
    FOwnsParser: Boolean;
    FRoot: TElement;
  public
    constructor Create; overload;
    constructor Create(const Events: array of string;
      AParser: TXMLParser = nil); overload;
    destructor Destroy; override;
    procedure Feed(const Data: string);
    procedure FeedBytes(const Data: RawByteString);
    function CloseAndReturnRoot: TElement;
    procedure Close;
    { read_events(): the next event; False when there is none }
    function ReadEvent(out Ev: TEtEvent): Boolean;
    procedure Flush;
    property Root: TElement read FRoot;
  end;

  { the iterator of iterparse }
  TIterParse = class
  private
    FPull: TXMLPullParser;
    FSource: TBinaryIOBase;
    FCloseSource, FDone: Boolean;
    FRoot: TElement;
  public
    constructor Create(const FileName: string;
      const Events: array of string; AParser: TXMLParser = nil); overload;
    constructor Create(Source: TBinaryIOBase;
      const Events: array of string; AParser: TXMLParser = nil); overload;
    destructor Destroy; override;
    function Next(out Ev: TEtEvent): Boolean;
    { it.root: nil until the end }
    property Root: TElement read FRoot;
  end;

  { the options of canonicalize and C14NWriterTarget; an empty list is
    None }
  TC14NOptions = record
    WithComments, StripText, RewritePrefixes: Boolean;
    QNameAwareTags, QNameAwareAttrs, ExcludeAttrs, ExcludeTags: TStringArray;
  end;

  TC14NWrite = procedure(const S: string) of object;

  TNsPair = record
    Uri, Prefix: string;
  end;
  TNsList = array of TNsPair;

  { C14NWriterTarget }
  TC14NWriterTarget = class(TXmlTarget)
  private
    FWrite: TC14NWrite;
    FData: TStringArray;
    FWithComments, FStripText, FRewritePrefixes: Boolean;
    FExcludeAttrs, FExcludeTags, FQNameAwareTags,
      FQNameAwareAttrs: TStringArray;
    FDeclaredNsStack: array of TNsList;
    FNsStack: array of TNsList;
    FPrefixUris, FPrefixNames: TStringArray;
    FPreserveSpace: array of Boolean;
    FPending: Boolean;
    FPendingTag: string;
    FPendingAttrs: TStringArray;
    FPendingNs: Integer;
    FRootSeen, FRootDone: Boolean;
    FIgnoredDepth: Integer;
    function ResolvePrefixName(const PrefixedName: string): string;
    procedure QName(const AQName: string; out Full, ATag, Uri: string);
    procedure Flush;
    procedure DoStart(const ATag: string; const AttrsIn: TStringArray;
      NewNs: Integer; const QNameText: TXmlStr);
  public
    constructor Create(Write: TC14NWrite; const Options: TC14NOptions);
    function Methods: TTargetMethods; override;
    procedure Data(const S: string); override;
    procedure StartNs(const Prefix, Uri: string); override;
    function Start(const ATag: string;
      const Attrib: TStringArray): TElement; override;
    function EndTag(const ATag: string): TElement; override;
    function Comment(const AText: TXmlStr): TElement; override;
    function PI(const Target: string; const AText: TXmlStr): TElement;
      override;
  end;

{ SubElement(parent, tag, attrib): the parent holds the element }
function SubElement(Parent: TElement; const ATag: string): TElement;
  overload;
function SubElement(Parent: TElement; const ATag: string;
  const Attrib: array of string): TElement; overload;
function Comment: TElement; overload;
function Comment(const AText: string): TElement; overload;
function ProcessingInstruction(const Target: string): TElement; overload;
function ProcessingInstruction(const Target, AText: string): TElement;
  overload;
function PI(const Target: string; const AText: string = ''): TElement;
{ QName(text_or_uri, tag=None).text }
function QName(const TextOrUri: string; const ATag: string = ''): string;
function IsElement(E: TObject): Boolean;
procedure RegisterNamespace(const Prefix, Uri: string);
{ tostring(element, encoding=None, method=None, ...): bytes as a
  RawByteString unless the encoding is 'unicode' }
function ToString(Element: TElement; const Encoding: string = '';
  const Method: string = ''; XmlDeclaration: TXmlDeclaration = xdDefault;
  const DefaultNamespace: string = '';
  ShortEmptyElements: Boolean = True): string; overload;
function ToStringList(Element: TElement; const Encoding: string = '';
  const Method: string = ''; XmlDeclaration: TXmlDeclaration = xdDefault;
  const DefaultNamespace: string = '';
  ShortEmptyElements: Boolean = True): TStringArray;
procedure Dump(Elem: TElement; Output: TTextIOBase = nil); overload;
procedure Dump(Tree: TElementTree; Output: TTextIOBase = nil); overload;
procedure Indent(Tree: TElement; const Space: string = '  ';
  Level: Integer = 0); overload;
procedure Indent(Tree: TElementTree; const Space: string = '  ';
  Level: Integer = 0); overload;
function Parse(const FileName: string;
  AParser: TXMLParser = nil): TElementTree; overload;
function Parse(Source: TBinaryIOBase;
  AParser: TXMLParser = nil): TElementTree; overload;
{ XML(text, parser=None): a new reference }
function XML(const Text: string; AParser: TXMLParser = nil): TElement;
function XMLBytes(const Text: RawByteString;
  AParser: TXMLParser = nil): TElement;
function FromString(const Text: string; AParser: TXMLParser = nil): TElement;
{ XMLID: Ids is id, element, id, element ... with the elements borrowed }
function XMLID(const Text: string; out Ids: TStringArray;
  out IdElements: TElementArray; AParser: TXMLParser = nil): TElement;
function FromStringList(const Sequence: array of string;
  AParser: TXMLParser = nil): TElement;
{ register_namespace._namespace_map: uri, prefix, uri, prefix ... }
function NamespaceMap: TStringArray;
function C14NOptions: TC14NOptions;
{ canonicalize(xml_data, out=None, **options): the text, or '' when Output
  is given }
function Canonicalize(const XmlData: string;
  const Options: TC14NOptions): string; overload;
function Canonicalize(const XmlData: string; const Options: TC14NOptions;
  Output: TTextIOBase): string; overload;
{ canonicalize(from_file=...) }
function CanonicalizeFile(const FileName: string;
  const Options: TC14NOptions; Output: TTextIOBase = nil): string;

implementation

uses
  contnrs, Warnings, StringX, PyStr, Re;

{ ---- errors ---- }

function ESyntaxError.PyName: string;
begin
  Result := 'SyntaxError';
end;

function EParseError.PyName: string;
begin
  Result := 'ParseError';
end;

function NoneStr: TXmlStr;
begin
  { None and an empty text are not the same in this module }
  Result.Has := False;
  Result.S := '';
end;

function SomeStr(const S: string): TXmlStr;
begin
  Result.Has := True;
  Result.S := S;
end;

function PairsOf(const A: array of string): TStringArray;
var
  I: Integer;
begin
  { an open array cannot be kept, so copy it }
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

{ ==== ElementPath ==== }

type
  { TType is the text of an operator, Tag that of a name }
  TToken = record
    TType, Tag: string;
  end;
  TTokenArray = array of TToken;

  { how much of a name is left open: all, no namespace, any or one }
  TWildKind = (wkAll, wkNoNs, wkAnyNs, wkNs);
  { one kind for each step that a path can have }
  TSelKind = (skNone, skChild, skChildWild, skStar, skSelf, skDescendant,
    skDescendantWild, skParent, skAttrExists, skAttrEq, skAttrNe,
    skHasChild, skChildText, skChildTextNe, skText, skTextNe, skPosition);
  TSelector = record
    Kind: TSelKind;
    Wild: TWildKind;
    Tag, Suffix, Key, Value: string;
    Index: Integer;
  end;
  TSelectorArray = array of TSelector;

  { a dict of elements: the key is the element's address }
  TParentMap = class
  private
    FTable: TFPDataHashTable;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddOrSetValue(K, V: Pointer);
    procedure Add(K, V: Pointer);
    function TryGetValue(K: Pointer; out V: Pointer): Boolean;
    function ContainsKey(K: Pointer): Boolean;
  end;

  TNameMap = class
  private
    FTable: TFPStringHashTable;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const K, V: string);
    function TryGetValue(const K: string; out V: string): Boolean;
  end;

  TSelectorContext = class
    Root: TElement;
    ParentMap: TParentMap;
    destructor Destroy; override;
  end;

  { xpath_tokenizer, lazily }
  TTokenizer = class
    Raw: TTokenArray;
    Pos: Integer;
    Names: TStringArray;
    HasNamespaces: Boolean;
    DefaultNamespace: string;
    ParsingAttribute: Boolean;
    { False for StopIteration }
    function Next(out T: TToken): Boolean;
  end;

function KeyOf(P: Pointer): string;
begin
  { the address as text, since the table has texts as keys }
  Result := HexStr(P);
end;

constructor TParentMap.Create;
begin
  inherited Create;
  FTable := TFPDataHashTable.Create;
end;

destructor TParentMap.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

procedure TParentMap.AddOrSetValue(K, V: Pointer);
var
  N: THTDataNode;
begin
  { a key may stand in the table only once }
  N := THTDataNode(FTable.Find(KeyOf(K)));
  if N <> nil then
    N.Data := V
  else
    FTable.Add(KeyOf(K), V);
end;

procedure TParentMap.Add(K, V: Pointer);
begin
  FTable.Add(KeyOf(K), V);
end;

function TParentMap.TryGetValue(K: Pointer; out V: Pointer): Boolean;
var
  N: THTDataNode;
begin
  N := THTDataNode(FTable.Find(KeyOf(K)));
  Result := N <> nil;
  { V must have a value in any case }
  if Result then
    V := N.Data
  else
    V := nil;
end;

function TParentMap.ContainsKey(K: Pointer): Boolean;
begin
  Result := FTable.Find(KeyOf(K)) <> nil;
end;

constructor TNameMap.Create;
begin
  inherited Create;
  FTable := TFPStringHashTable.Create;
end;

destructor TNameMap.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

procedure TNameMap.Add(const K, V: string);
begin
  FTable.Add(K, V);
end;

function TNameMap.TryGetValue(const K: string; out V: string): Boolean;
var
  N: THTStringNode;
begin
  N := THTStringNode(FTable.Find(K));
  Result := N <> nil;
  if Result then
    V := N.Data
  else
    V := '';
end;

destructor TSelectorContext.Destroy;
begin
  { may be nil if no step has needed it }
  ParentMap.Free;
  inherited Destroy;
end;

function InSet(C: Char; const S: string): Boolean;
begin
  Result := System.Pos(C, S) > 0;
end;

function IsSpace(C: Char): Boolean;
begin
  { \s of str patterns; the ASCII ones are what XPath paths hold }
  Result := C in [' ', #9, #10, #11, #12, #13, #28..#31];
end;

{ xpath_tokenizer_re.findall(pattern) }
function TokenizeRaw(const Pattern: string): TTokenArray;
const
  SINGLES = '/.*:[]()@=';
  EXCLUDED = '/[]()@!=';
var
  I, J, N, L: Integer;
  T: TToken;
  Matched: Boolean;
begin
  { the parts of the path, also white space as an empty part }
  Result := nil;
  N := 0;
  L := Length(Pattern);
  I := 1;
  while I <= L do
  begin
    T.TType := '';
    T.Tag := '';
    Matched := True;
    J := I;
    { '[^']*' and "[^"]*" }
    { a text in quotes, as in [@name='value'] }
    if (Pattern[I] = '''') or (Pattern[I] = '"') then
    begin
      J := I + 1;
      { up to the same quote again }
      while (J <= L) and (Pattern[J] <> Pattern[I]) do
        Inc(J);
      if J <= L then
      begin
        T.TType := System.Copy(Pattern, I, J - I + 1);
        J := J + 1;
      end
      { never closed, so the quote is no part of its own }
      else
        Matched := False;
    end
    else
      Matched := False;
    { the longer operators come before the shorter ones }
    if not Matched then
    begin
      Matched := True;
      if System.Copy(Pattern, I, 2) = '::' then
      begin
        T.TType := '::';
        J := I + 2;
      end
      else if System.Copy(Pattern, I, 2) = '//' then
      begin
        T.TType := '//';
        J := I + 2;
      end
      else if Pattern[I] = '/' then
      begin
        T.TType := '/';
        J := I + 1;
      end
      else if System.Copy(Pattern, I, 2) = '..' then
      begin
        T.TType := '..';
        J := I + 2;
      end
      else if System.Copy(Pattern, I, 2) = '()' then
      begin
        T.TType := '()';
        J := I + 2;
      end
      else if System.Copy(Pattern, I, 2) = '!=' then
      begin
        T.TType := '!=';
        J := I + 2;
      end
      { one of the signs that stand alone }
      else if InSet(Pattern[I], SINGLES) then
      begin
        T.TType := Pattern[I];
        J := I + 1;
      end
      else
        Matched := False;
    end;
    if not Matched then
    begin
      // ((?:\{[^}]+\})?[^/\[\]\(\)@!=\s]+)
      J := I;
      { the namespace in curly brackets belongs to the name }
      if Pattern[I] = '{' then
      begin
        J := I + 1;
        while (J <= L) and (Pattern[J] <> '}') do
          Inc(J);
        { at least one character between the brackets }
        if (J <= L) and (J > I + 1) then
          J := J + 1
        else
          J := I;
      end;
      N := J;
      { the name goes on up to a sign or a blank }
      while (N <= L) and not InSet(Pattern[N], EXCLUDED) and
        not IsSpace(Pattern[N]) do
        Inc(N);
      if N > J then
      begin
        T.Tag := System.Copy(Pattern, I, N - I);
        J := N;
        Matched := True;
      end
      else if J > I then
      begin
        { the braces alone: back off to the name without them }
        N := I;
        while (N <= L) and not InSet(Pattern[N], EXCLUDED) and
          not IsSpace(Pattern[N]) do
          Inc(N);
        if N > I then
        begin
          T.Tag := System.Copy(Pattern, I, N - I);
          J := N;
          Matched := True;
        end;
      end
      { blanks make a part of their own, which is dropped later }
      else if IsSpace(Pattern[I]) then
      begin
        J := I;
        while (J <= L) and IsSpace(Pattern[J]) do
          Inc(J);
        Matched := True;
      end;
    end;
    if Matched then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := T;
      I := J;
    end
    { nothing fits, so skip this character, as findall() does }
    else
      Inc(I);
  end;
end;

function NsLookup(const Names: TStringArray; const Prefix: string;
  out Uri: string): Boolean;
var
  I: Integer;
begin
  I := 0;
  { the list holds prefix and address in turn }
  while I < High(Names) do
  begin
    if Names[I] = Prefix then
    begin
      Uri := Names[I + 1];
      Exit(True);
    end;
    Inc(I, 2);
  end;
  Result := False;
end;

function TTokenizer.Next(out T: TToken): Boolean;
var
  Prefix, Uri, Rest: string;
  P: Integer;
begin
  if Pos > High(Raw) then
    Exit(False);
  T := Raw[Pos];
  Inc(Pos);
  Result := True;
  { a name without its namespace }
  if (T.Tag <> '') and (T.Tag[1] <> '{') then
  begin
    { with a prefix: it must be known }
    if System.Pos(':', T.Tag) > 0 then
    begin
      P := System.Pos(':', T.Tag);
      Prefix := System.Copy(T.Tag, 1, P - 1);
      Rest := System.Copy(T.Tag, P + 1, MaxInt);
      if not HasNamespaces or not NsLookup(Names, Prefix, Uri) then
        raise ESyntaxError.Create('prefix ' + PythonReprStr(Prefix) +
          ' not found in prefix map');
      T.Tag := '{' + Uri + '}' + Rest;
    end
    { the default namespace is not used for attributes }
    else if (DefaultNamespace <> '') and not ParsingAttribute then
      T.Tag := '{' + DefaultNamespace + '}' + T.Tag;
    ParsingAttribute := False;
  end
  else
    { the next name is that of an attribute }
    ParsingAttribute := T.TType = '@';
end;

procedure AddTo(var List: TElementArray; var N: Integer; E: TElement);
begin
  { grow in larger steps, so that adding stays cheap }
  if N >= Length(List) then
    SetLength(List, N * 2 + 4);
  List[N] := E;
  Inc(N);
end;

function GetParentMap(Context: TSelectorContext): TParentMap;
var
  All: TElementArray;
  P: TElement;
  I: Integer;
begin
  { made only once, when a step asks for a parent }
  if Context.ParentMap = nil then
  begin
    Context.ParentMap := TParentMap.Create;
    { all elements below the root know their children }
    All := Context.Root.Iter;
    for P in All do
      for I := 0 to P.FCount - 1 do
        Context.ParentMap.AddOrSetValue(P.FChildren[I], P);
  end;
  Result := Context.ParentMap;
end;

function IsWildcardTag(const ATag: string): Boolean;
begin
  { any namespace, or any name within one namespace }
  Result := (System.Copy(ATag, 1, 3) = '{*}') or
    ((Length(ATag) >= 2) and (System.Copy(ATag, Length(ATag) - 1, 2) = '}*'));
end;

{ _prepare_tag }
procedure PrepareTag(var S: TSelector; const ATag: string);
begin
  { every element }
  if ATag = '{*}*' then
    S.Wild := wkAll
  { every element without a namespace }
  else if ATag = '{}*' then
    S.Wild := wkNoNs
  else if System.Copy(ATag, 1, 3) = '{*}' then
  { this name in any namespace, or in none }
  begin
    S.Wild := wkAnyNs;
    S.Suffix := System.Copy(ATag, 3, MaxInt);
    S.Tag := System.Copy(ATag, 4, MaxInt);
  end
  else if System.Copy(ATag, Length(ATag) - 1, 2) = '}*' then
  { every name in this namespace }
  begin
    S.Wild := wkNs;
    S.Tag := System.Copy(ATag, 1, Length(ATag) - 1);
  end
  else
    raise EPyRuntimeError.Create('internal parser error, got ' + ATag);
end;

function TagSelects(const S: TSelector; E: TElement): Boolean;
var
  T: string;
begin
  { comments and the like have no name }
  if E.FKind <> ekTag then
    Exit(False);
  T := E.FTag;
  case S.Wild of
    wkAll:
      Result := True;
    wkNoNs:
      Result := (T = '') or (T[1] <> '{');
    wkAnyNs:
      { the suffix begins with the closing bracket }
      Result := (T = S.Tag) or ((Length(T) >= Length(S.Suffix)) and
        (System.Copy(T, Length(T) - Length(S.Suffix) + 1, MaxInt) =
        S.Suffix));
  else
    { the tag is the namespace with its brackets here }
    Result := System.Copy(T, 1, Length(S.Tag)) = S.Tag;
  end;
end;

function TagEquals(E: TElement; const ATag: string): Boolean;
begin
  { comments and the like have no name }
  Result := (E.FKind = ekTag) and (E.FTag = ATag);
end;

function IsPositionText(const S: string): Boolean;
var
  I, Start: Integer;
begin
  { re.match(r"\-?\d+$", ...) }
  Start := 1;
  if (S <> '') and (S[1] = '-') then
    Start := 2;
  if Start > Length(S) then
    Exit(False);
  for I := Start to Length(S) do
    { a digit is needed in each place }
    if not (S[I] in ['0'..'9']) then
    begin
      { $ matches before a final newline }
      if (I = Length(S)) and (S[I] = #10) and (I > Start) then
        Exit(True);
      Exit(False);
    end;
  Result := True;
end;

function PyInt(const S: string; out V: Int64): Boolean;
var
  T: string;
  I: Integer;
begin
  T := Trim(S);
  { the signs and underscores that int() of Python allows }
  if (T <> '') and (T[1] = '+') then
    T := System.Copy(T, 2, MaxInt);
  T := StringReplace(T, '_', '', [rfReplaceAll]);
  for I := 1 to Length(T) do
    if not (T[I] in ['0'..'9']) and not ((I = 1) and (T[I] = '-')) then
      Exit(False);
  Result := TryStrToInt64(T, V);
end;

{ the ops; False when the selector is None }
function PrepareSelector(Tok: TTokenizer; const Token: TToken;
  out S: TSelector): Boolean;
var
  T: TToken;
  ATag: string;
  Signature: string;
  Predicate: TStringArray;
  Index: Int64;
begin
  S.Kind := skNone;
  S.Tag := '';
  S.Suffix := '';
  S.Key := '';
  S.Value := '';
  S.Index := 0;
  S.Wild := wkAll;
  Result := True;
  { a name selects the children with that name }
  if Token.TType = '' then
  begin
    { prepare_child }
    ATag := Token.Tag;
    if IsWildcardTag(ATag) then
    begin
      S.Kind := skChildWild;
      PrepareTag(S, ATag);
    end
    else
    begin
      { empty brackets mean "no namespace" }
      if System.Copy(ATag, 1, 2) = '{}' then
        ATag := System.Copy(ATag, 3, MaxInt);
      S.Kind := skChild;
      S.Tag := ATag;
    end;
  end
  { the operators that stand for a step }
  else if Token.TType = '*' then
    S.Kind := skStar
  else if Token.TType = '.' then
    S.Kind := skSelf
  else if Token.TType = '..' then
    S.Kind := skParent
  else if Token.TType = '//' then
  begin
    { prepare_descendant }
    { nothing follows the slashes }
    if not Tok.Next(T) then
      Exit(False);
    if T.TType = '*' then
      ATag := '*'
    else if T.TType = '' then
      ATag := T.Tag
    else
      raise ESyntaxError.Create('invalid descendant');
    if IsWildcardTag(ATag) then
    begin
      S.Kind := skDescendantWild;
      PrepareTag(S, ATag);
    end
    else
    begin
      if System.Copy(ATag, 1, 2) = '{}' then
        ATag := System.Copy(ATag, 3, MaxInt);
      S.Kind := skDescendant;
      S.Tag := ATag;
    end;
  end
  else if Token.TType = '[' then
  begin
    { prepare_predicate }
    { the shape of the condition: its operators, and - for names }
    Signature := '';
    Predicate := nil;
    while True do
    begin
      { the bracket was never closed }
      if not Tok.Next(T) then
        Exit(False);
      if T.TType = ']' then
        Break;
      { white space }
      if (T.TType = '') and (T.Tag = '') then
        Continue;
      { a text in quotes counts as one quote in the shape }
      if (T.TType <> '') and ((T.TType[1] = '''') or (T.TType[1] = '"'))
      then
      begin
        T.Tag := System.Copy(T.TType, 2, Length(T.TType) - 2);
        T.TType := '''';
      end;
      if T.TType <> '' then
        Signature := Signature + T.TType
      else
        Signature := Signature + '-';
      { one entry for each part, operators have an empty one }
      SetLength(Predicate, Length(Predicate) + 1);
      Predicate[High(Predicate)] := T.Tag;
    end;
    { [@name] }
    if Signature = '@-' then
    begin
      S.Kind := skAttrExists;
      S.Key := Predicate[1];
      Exit;
    end;
    { [@name='value'] and [@name!='value'] }
    if (Signature = '@-=''') or (Signature = '@-!=''') then
    begin
      S.Key := Predicate[1];
      S.Value := Predicate[High(Predicate)];
      if System.Pos('!=', Signature) > 0 then
        S.Kind := skAttrNe
      else
        S.Kind := skAttrEq;
      Exit;
    end;
    { [tag] }
    if (Signature = '-') and not IsPositionText(Predicate[0]) then
    begin
      S.Kind := skHasChild;
      S.Tag := Predicate[0];
      Exit;
    end;
    { [.='text'] and [tag='text'] }
    if (Signature = '.=''') or (Signature = '.!=''') or
      (((Signature = '-=''') or (Signature = '-!=''')) and
      not IsPositionText(Predicate[0])) then
    begin
      S.Tag := Predicate[0];
      S.Value := Predicate[High(Predicate)];
      { with a tag the text is that of a child }
      if S.Tag <> '' then
      begin
        if System.Pos('!=', Signature) > 0 then
          S.Kind := skChildTextNe
        else
          S.Kind := skChildText;
      end
      else if System.Pos('!=', Signature) > 0 then
        S.Kind := skTextNe
      else
        S.Kind := skText;
      Exit;
    end;
    { [3], [last()] and [last()-1] }
    if (Signature = '-') or (Signature = '-()') or (Signature = '-()-') then
    begin
      if Signature = '-' then
      begin
        if not PyInt(Predicate[0], Index) then
          raise EPyValueError.Create('invalid literal for int() with base 10: '
            + PythonReprStr(Predicate[0]));
        { positions count from 1 in a path }
        Index := Index - 1;
        if Index < 0 then
          raise ESyntaxError.Create('XPath position >= 1 expected');
      end
      else
      begin
        if Predicate[0] <> 'last' then
          raise ESyntaxError.Create('unsupported function');
        if Signature = '-()-' then
        begin
          { the part after "last()" holds the minus sign }
          if not PyInt(Predicate[2], Index) then
            raise ESyntaxError.Create('unsupported expression');
          { -1 is the last one, -2 the one before it }
          Index := Index - 1;
          if Index > -2 then
            raise ESyntaxError.Create(
              'XPath offset from last() must be negative');
        end
        else
          Index := -1;
      end;
      S.Kind := skPosition;
      S.Index := Index;
      Exit;
    end;
    raise ESyntaxError.Create('invalid predicate');
  end
  { an operator that cannot begin a step }
  else
    raise EPyKeyError.Create(PythonReprStr(Token.TType));
end;

function CompilePath(const Path: string;
  const Namespaces: array of string; out Selectors: TSelectorArray): Boolean;
var
  Tok: TTokenizer;
  T: TToken;
  S: TSelector;
  P: string;
  I: Integer;
begin
  Selectors := nil;
  P := Path;
  { an element does not know what lies above it }
  if System.Copy(P, 1, 1) = '/' then
    raise ESyntaxError.Create('cannot use absolute path on element');
  Tok := TTokenizer.Create;
  try
    Tok.Raw := TokenizeRaw(P);
    Tok.Names := PairsOf(Namespaces);
    Tok.HasNamespaces := Length(Namespaces) > 0;
    Tok.DefaultNamespace := '';
    { the entry with an empty prefix is the default namespace }
    if Tok.HasNamespaces then
    begin
      I := 0;
      while I < High(Tok.Names) do
      begin
        if Tok.Names[I] = '' then
          Tok.DefaultNamespace := Tok.Names[I + 1];
        Inc(I, 2);
      end;
    end;
    { an empty path has no step }
    if not Tok.Next(T) then
      Exit(False);
    { one selector for each step }
    while True do
    begin
      if not PrepareSelector(Tok, T, S) then
        S.Kind := skNone;
      SetLength(Selectors, Length(Selectors) + 1);
      Selectors[High(Selectors)] := S;
      if not Tok.Next(T) then
        Break;
      { the slash between two steps }
      if T.TType = '/' then
        if not Tok.Next(T) then
        begin
          { the StopIteration of the second next() inside prepare is
            "invalid path"; here it ends the loop }
          Break;
        end;
    end;
  finally
    Tok.Free;
  end;
  Result := True;
end;

function JoinText(E: TElement): string;
var
  Parts: TStringArray;
  P: string;
begin
  Result := '';
  Parts := E.IterText;
  { the text of the element and of all below it }
  for P in Parts do
    Result := Result + P;
end;

function ApplySelector(Context: TSelectorContext; const S: TSelector;
  const Input: TElementArray): TElementArray;
var
  N, I: Integer;
  E, C, Parent: TElement;
  Sub: TElementArray;
  Seen: TParentMap;
  PMap: TParentMap;
  Pp: Pointer;
  Idx: Integer;
begin
  Result := nil;
  N := 0;
  { each step turns the elements so far into new ones }
  case S.Kind of
    skNone:
      raise EPyTypeError.Create('''NoneType'' object is not callable');
    skChild:
      for E in Input do
        for I := 0 to E.FCount - 1 do
          if TagEquals(E.FChildren[I], S.Tag) then
            AddTo(Result, N, E.FChildren[I]);
    skChildWild:
      for E in Input do
        for I := 0 to E.FCount - 1 do
          if TagSelects(S, E.FChildren[I]) then
            AddTo(Result, N, E.FChildren[I]);
    skStar:
      for E in Input do
        for I := 0 to E.FCount - 1 do
          AddTo(Result, N, E.FChildren[I]);
    skSelf:
      for E in Input do
        AddTo(Result, N, E);
    skDescendant:
      for E in Input do
      begin
        Sub := E.Iter(S.Tag);
        for C in Sub do
          { the element itself is no descendant of its own }
          if C <> E then
            AddTo(Result, N, C);
      end;
    skDescendantWild:
      for E in Input do
      begin
        Sub := E.Iter;
        for C in Sub do
          if (C <> E) and TagSelects(S, C) then
            AddTo(Result, N, C);
      end;
    skParent:
      begin
        { needs to know the parents }
        PMap := GetParentMap(Context);
        Seen := TParentMap.Create;
        try
          { each parent only once, even if several children are given }
          for E in Input do
            if PMap.TryGetValue(E, Pp) then
              if not Seen.ContainsKey(Pp) then
              begin
                Seen.Add(Pp, nil);
                AddTo(Result, N, TElement(Pp));
              end;
        finally
          Seen.Free;
        end;
      end;
    skAttrExists:
      { the conditions keep an element or drop it }
      for E in Input do
        if E.HasAttr(S.Key) then
          AddTo(Result, N, E);
    skAttrEq:
      for E in Input do
        if E.HasAttr(S.Key) and (E.Get(S.Key) = S.Value) then
          AddTo(Result, N, E);
    skAttrNe:
      for E in Input do
        if E.HasAttr(S.Key) and (E.Get(S.Key) <> S.Value) then
          AddTo(Result, N, E);
    skHasChild:
      { at least one child with that name }
      for E in Input do
        if E.Find(S.Tag) <> nil then
          AddTo(Result, N, E);
    skChildText:
      for E in Input do
      begin
        Sub := E.FindAll(S.Tag);
        { one child with that text is enough }
        for C in Sub do
          if JoinText(C) = S.Value then
          begin
            AddTo(Result, N, E);
            Break;
          end;
      end;
    skChildTextNe:
      for E in Input do
      begin
        Sub := E.FindAll(S.Tag);
        for C in Sub do
          if JoinText(C) <> S.Value then
          begin
            AddTo(Result, N, E);
            Break;
          end;
      end;
    skText:
      for E in Input do
        if JoinText(E) = S.Value then
          AddTo(Result, N, E);
    skTextNe:
      for E in Input do
        if JoinText(E) <> S.Value then
          AddTo(Result, N, E);
    skPosition:
      begin
        PMap := GetParentMap(Context);
        for E in Input do
        begin
          { the root has no parent, so no position either }
          if not PMap.TryGetValue(E, Pp) then
            Continue;
          Parent := TElement(Pp);
          { only elements with a name can be counted }
          case E.FKind of
            ekNone:
              raise EPyTypeError.Create(
                '''NoneType'' object is not subscriptable');
            ekComment, ekPI:
              raise EPyTypeError.Create(
                '''function'' object is not subscriptable');
          end;
          { the position among the brothers with the same name }
          Sub := Parent.FindAll(E.FTag);
          Idx := S.Index;
          if Idx < 0 then
            Idx := Length(Sub) + Idx;
          if (Idx >= 0) and (Idx < Length(Sub)) and (Sub[Idx] = E) then
            AddTo(Result, N, E);
        end;
      end;
  end;
  SetLength(Result, N);
end;

{ ElementPath.iterfind }
function PathIterFind(Elem: TElement; const Path: string;
  const Namespaces: array of string): TElementArray;
var
  P: string;
  Selectors: TSelectorArray;
  Context: TSelectorContext;
  I: Integer;
begin
  P := Path;
  { a slash at the end means all children }
  if System.Copy(P, Length(P), 1) = '/' then
    P := P + '*';
  if not CompilePath(P, Namespaces, Selectors) then
    Exit(nil);
  Result := nil;
  { the first step begins with the element itself }
  SetLength(Result, 1);
  Result[0] := Elem;
  Context := TSelectorContext.Create;
  try
    Context.Root := Elem;
    for I := 0 to High(Selectors) do
      Result := ApplySelector(Context, Selectors[I], Result);
  finally
    Context.Free;
  end;
end;

{ ==== Element ==== }

constructor TElement.Create(const ATag: string);
begin
  Create(ATag, []);
end;

constructor TElement.Create(const ATag: string;
  const Attrib: array of string);
var
  I: Integer;
begin
  inherited Create;
  { the one who creates an element holds the first reference }
  FRefCount := 1;
  FKind := ekTag;
  FTag := ATag;
  I := 0;
  { name and value in turn }
  while I < High(Attrib) do
  begin
    SetAttr(Attrib[I], Attrib[I + 1]);
    Inc(I, 2);
  end;
end;

constructor TElement.CreateNone;
begin
  CreateKind(ekNone);
end;

constructor TElement.CreateKind(AKind: TElementKind);
begin
  inherited Create;
  FRefCount := 1;
  FKind := AKind;
end;

destructor TElement.Destroy;
var
  I: Integer;
begin
  { give back the references to the children }
  for I := 0 to FCount - 1 do
    FChildren[I].Release;
  FCount := 0;
  inherited Destroy;
end;

procedure TElement.AddRef;
begin
  Inc(FRefCount);
end;

procedure TElement.Release;
begin
  { so the caller need not test for nil }
  if Self = nil then
    Exit;
  Dec(FRefCount);
  { nobody uses it any more }
  if FRefCount <= 0 then
    Destroy;
end;

function TElement.GetText: string;
begin
  { '' for None as well }
  Result := FText.S;
end;

procedure TElement.SetText(const V: string);
begin
  FText := SomeStr(V);
end;

function TElement.GetTail: string;
begin
  Result := FTail.S;
end;

procedure TElement.SetTail(const V: string);
begin
  FTail := SomeStr(V);
end;

procedure TElement.SetHasText(V: Boolean);
begin
  FText.Has := V;
  { without a text there is nothing to keep }
  if not V then
    FText.S := '';
end;

procedure TElement.SetHasTail(V: Boolean);
begin
  FTail.Has := V;
  if not V then
    FTail.S := '';
end;

function TElement.MakeElement(const ATag: string;
  const Attrib: TStringArray): TElement;
begin
  { makes an element of the same class as this one }
  Result := TElement(ClassType.NewInstance);
  Result.Create(ATag, Attrib);
end;

function TElement.Copy: TElement;
var
  I: Integer;
begin
  Result := MakeElement(FTag, nil);
  Result.FKind := FKind;
  Result.FNames := System.Copy(FNames);
  Result.FValues := System.Copy(FValues);
  Result.FValueIsQName := System.Copy(FValueIsQName);
  Result.FText := FText;
  Result.FTail := FTail;
  SetLength(Result.FChildren, FCount);
  for I := 0 to FCount - 1 do
  begin
    { the copy shares the children }
    FChildren[I].AddRef;
    Result.FChildren[I] := FChildren[I];
  end;
  Result.FCount := FCount;
end;

function TElement.DeepCopy: TElement;
var
  I: Integer;
begin
  Result := MakeElement(FTag, nil);
  Result.FKind := FKind;
  Result.FNames := System.Copy(FNames);
  Result.FValues := System.Copy(FValues);
  Result.FValueIsQName := System.Copy(FValueIsQName);
  Result.FText := FText;
  Result.FTail := FTail;
  SetLength(Result.FChildren, FCount);
  for I := 0 to FCount - 1 do
    { each child is copied with all that lies below it }
    Result.FChildren[I] := FChildren[I].DeepCopy;
  Result.FCount := FCount;
end;

function TElement.Len: Integer;
begin
  Result := FCount;
end;

function TElement.GetItem(Index: Integer): TElement;
var
  I: Integer;
begin
  I := Index;
  { a negative index counts from the end }
  if I < 0 then
    I := I + FCount;
  if (I < 0) or (I >= FCount) then
    raise EPyIndexError.Create('list index out of range');
  Result := FChildren[I];
end;

function TElement.ChildAt(Index: Integer): TElement;
begin
  Result := GetItem(Index);
end;

procedure TElement.SetItem(Index: Integer; Element: TElement);
var
  I: Integer;
begin
  I := Index;
  if I < 0 then
    I := I + FCount;
  if (I < 0) or (I >= FCount) then
    raise EPyIndexError.Create('list assignment index out of range');
  { first the new one, in case that both are the same }
  Element.AddRef;
  FChildren[I].Release;
  FChildren[I] := Element;
end;

procedure TElement.SliceBounds(Start, Stop: Int64; out Lo, Hi: Integer);
begin
  { the rules of Python: negative from the end, then into the range }
  if Start < 0 then
  begin
    Start := Start + FCount;
    if Start < 0 then
      Start := 0;
  end
  else if Start > FCount then
    Start := FCount;
  if Stop < 0 then
  begin
    Stop := Stop + FCount;
    if Stop < 0 then
      Stop := 0;
  end
  else if Stop > FCount then
    Stop := FCount;
  Lo := Start;
  Hi := Stop;
  { a range cannot be shorter than empty }
  if Hi < Lo then
    Hi := Lo;
end;

function TElement.GetSlice(Start, Stop: Int64): TElementArray;
var
  Lo, Hi, I: Integer;
begin
  SliceBounds(Start, Stop, Lo, Hi);
  Result := nil;
  SetLength(Result, Hi - Lo);
  for I := Lo to Hi - 1 do
    Result[I - Lo] := FChildren[I];
end;

procedure TElement.SetSlice(Start, Stop: Int64;
  const Elements: array of TElement);
var
  Lo, Hi, I: Integer;
  Old, New_: TElementArray;
begin
  SliceBounds(Start, Stop, Lo, Hi);
  { hold the new ones before the old ones are given back }
  for I := 0 to High(Elements) do
    Elements[I].AddRef;
  Old := System.Copy(FChildren, Lo, Hi - Lo);
  New_ := nil;
  SetLength(New_, FCount - (Hi - Lo) + Length(Elements));
  { what stays in front, the new ones, what stays behind }
  for I := 0 to Lo - 1 do
    New_[I] := FChildren[I];
  for I := 0 to High(Elements) do
    New_[Lo + I] := Elements[I];
  for I := Hi to FCount - 1 do
    New_[Lo + Length(Elements) + I - Hi] := FChildren[I];
  FChildren := New_;
  FCount := Length(New_);
  { last, since this may destroy elements }
  for I := 0 to High(Old) do
    Old[I].Release;
end;

procedure TElement.Delete(Index: Integer);
var
  I: Integer;
  E: TElement;
begin
  I := Index;
  if I < 0 then
    I := I + FCount;
  if (I < 0) or (I >= FCount) then
    raise EPyIndexError.Create('list assignment index out of range');
  E := FChildren[I];
  { close the gap }
  if I < FCount - 1 then
    System.Move(FChildren[I + 1], FChildren[I],
      (FCount - 1 - I) * SizeOf(TElement));
  Dec(FCount);
  FChildren[FCount] := nil;
  E.Release;
end;

procedure TElement.DeleteSlice(Start, Stop: Int64);
begin
  SetSlice(Start, Stop, []);
end;

procedure TElement.Append(Subelement: TElement);
begin
  Subelement.AddRef;
  { grow in larger steps, so that adding stays cheap }
  if FCount >= Length(FChildren) then
    SetLength(FChildren, FCount * 2 + 4);
  FChildren[FCount] := Subelement;
  Inc(FCount);
end;

procedure TElement.Extend(const Elements: array of TElement);
var
  E: TElement;
begin
  for E in Elements do
    Append(E);
end;

procedure TElement.Insert(Index: Integer; Subelement: TElement);
var
  I: Integer;
begin
  { list.insert clamps the index }
  I := Index;
  if I < 0 then
  begin
    I := I + FCount;
    if I < 0 then
      I := 0;
  end
  else if I > FCount then
    I := FCount;
  Subelement.AddRef;
  if FCount >= Length(FChildren) then
    SetLength(FChildren, FCount * 2 + 4);
  { make room at the place }
  if I < FCount then
    System.Move(FChildren[I], FChildren[I + 1],
      (FCount - I) * SizeOf(TElement));
  FChildren[I] := Subelement;
  Inc(FCount);
end;

procedure TElement.Remove(Subelement: TElement);
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    { the same object, not one with the same contents }
    if FChildren[I] = Subelement then
    begin
      Delete(I);
      Exit;
    end;
  raise EPyValueError.Create('list.remove(x): x not in list');
{ finds the first element for a path, or nil }
end;

function TElement.Find(const Path: string): TElement;
begin
  Result := Find(Path, []);
end;

function TElement.Find(const Path: string;
  const Namespaces: array of string): TElement;
var
  R: TElementArray;
begin
  { without the slice, all are looked for }
  R := PathIterFind(Self, Path, Namespaces);
  if Length(R) > 0 then
    Result := R[0]
  else
    Result := nil;
end;

function TElement.FindTextValue(const Path: string; const Default: TXmlStr;
  const Namespaces: array of string): TXmlStr;
var
  R: TElementArray;
begin
  R := PathIterFind(Self, Path, Namespaces);
  { nothing found }
  if Length(R) = 0 then
    Exit(Default);
  { found, but without a text }
  if not R[0].FText.Has then
    Exit(SomeStr(''));
  Result := R[0].FText;
end;

function TElement.FindText(const Path: string;
  const Default: string): string;
begin
  Result := FindTextValue(Path, SomeStr(Default), []).S;
end;

function TElement.FindText(const Path: string; const Default: string;
  const Namespaces: array of string): string;
begin
  Result := FindTextValue(Path, SomeStr(Default), Namespaces).S;
end;

function TElement.FindAll(const Path: string): TElementArray;
begin
  Result := PathIterFind(Self, Path, []);
end;

function TElement.FindAll(const Path: string;
  const Namespaces: array of string): TElementArray;
begin
  Result := PathIterFind(Self, Path, Namespaces);
end;

function TElement.IterFind(const Path: string;
  const Namespaces: array of string): TElementArray;
begin
  Result := PathIterFind(Self, Path, Namespaces);
end;

procedure TElement.Clear;
var
  I: Integer;
  Old: TElementArray;
begin
  FNames := nil;
  FValues := nil;
  FValueIsQName := nil;
  { the children are given back at the end }
  Old := System.Copy(FChildren, 0, FCount);
  FChildren := nil;
  FCount := 0;
  FText := NoneStr;
  FTail := NoneStr;
  for I := 0 to High(Old) do
    Old[I].Release;
end;

function TElement.AttrIndex(const Key: string): Integer;
var
  I: Integer;
begin
  { the attributes are few, so a plain search will do }
  for I := 0 to High(FNames) do
    if FNames[I] = Key then
      Exit(I);
  Result := -1;
end;

function TElement.GetValue(const Key: string): TXmlStr;
{ differs from Get: tells an empty value from none }
var
  I: Integer;
begin
  I := AttrIndex(Key);
  if I < 0 then
    Exit(NoneStr);
  Result := SomeStr(FValues[I]);
end;

function TElement.Get(const Key: string; const Default: string): string;
var
  I: Integer;
begin
  I := AttrIndex(Key);
  if I < 0 then
    Exit(Default);
  Result := FValues[I];
end;

function TElement.HasAttr(const Key: string): Boolean;
begin
  Result := AttrIndex(Key) >= 0;
end;

procedure TElement.SetAttr(const Key, Value: string);
var
  I: Integer;
begin
  I := AttrIndex(Key);
  { a known name keeps its place }
  if I >= 0 then
  begin
    FValues[I] := Value;
    FValueIsQName[I] := False;
  end
  else
  begin
    SetLength(FNames, Length(FNames) + 1);
    SetLength(FValues, Length(FValues) + 1);
    FNames[High(FNames)] := Key;
    FValues[High(FValues)] := Value;
    SetLength(FValueIsQName, Length(FNames));
    FValueIsQName[High(FNames)] := False;
  end;
end;

procedure TElement.SetQName(const Key, TextOrUri: string;
  const ATag: string);
begin
  SetAttr(Key, QName(TextOrUri, ATag));
  FValueIsQName[AttrIndex(Key)] := True;
end;

function TElement.IsQName(const Key: string): Boolean;
var
  I: Integer;
begin
  I := AttrIndex(Key);
  Result := (I >= 0) and FValueIsQName[I];
end;

procedure TElement.AttribDelete(const Key: string);
var
  I: Integer;
begin
  I := AttrIndex(Key);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(Key));
  System.Delete(FNames, I, 1);
  System.Delete(FValues, I, 1);
  System.Delete(FValueIsQName, I, 1);
end;

procedure TElement.AttribClear;
begin
  FNames := nil;
  FValues := nil;
  FValueIsQName := nil;
end;

function TElement.Keys: TStringArray;
begin
  Result := System.Copy(FNames);
end;

procedure TElement.AttribItems(out Names, Values: TStringArray);
begin
  Names := System.Copy(FNames);
  Values := System.Copy(FValues);
end;

function TElement.AttribCount: Integer;
begin
  Result := Length(FNames);
end;

procedure TElement.IterInto(var List: TElementArray; var N: Integer;
  const ATag: string; All: Boolean);
var
  I: Integer;
begin
  { first the element, then all below it, in the order of the text }
  if All or TagEquals(Self, ATag) then
    AddTo(List, N, Self);
  for I := 0 to FCount - 1 do
    FChildren[I].IterInto(List, N, ATag, All);
end;

function TElement.Iter: TElementArray;
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  IterInto(Result, N, '', True);
  SetLength(Result, N);
end;

function TElement.Iter(const ATag: string): TElementArray;
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  { a star stands for all elements }
  IterInto(Result, N, ATag, ATag = '*');
  SetLength(Result, N);
end;

procedure TElement.IterTextInto(var List: TStringArray; var N: Integer);
var
  I: Integer;
  E: TElement;
  procedure Add(const S: string);
  begin
    if N >= Length(List) then
      SetLength(List, N * 2 + 4);
    List[N] := S;
    Inc(N);
  end;
begin
  { comments and instructions do not count as text }
  if (FKind = ekComment) or (FKind = ekPI) then
    Exit;
  if FText.S <> '' then
    Add(FText.S);
  for I := 0 to FCount - 1 do
  begin
    E := FChildren[I];
    E.IterTextInto(List, N);
    { the tail lies behind the child, but within this element }
    if E.FTail.S <> '' then
      Add(E.FTail.S);
  end;
end;

function TElement.IterText: TStringArray;
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  IterTextInto(Result, N);
  SetLength(Result, N);
end;

function SubElement(Parent: TElement; const ATag: string): TElement;
begin
  Result := SubElement(Parent, ATag, []);
end;

function SubElement(Parent: TElement; const ATag: string;
  const Attrib: array of string): TElement;
begin
  { a child has the class of its parent }
  Result := Parent.MakeElement(ATag, PairsOf(Attrib));
  Parent.Append(Result);
  { from here on, only the parent holds it }
  Result.Release;
end;

function Comment: TElement;
begin
  Result := TElement.CreateKind(ekComment);
end;

function Comment(const AText: string): TElement;
begin
  Result := TElement.CreateKind(ekComment);
  Result.Text := AText;
end;

function ProcessingInstruction(const Target: string): TElement;
begin
  Result := TElement.CreateKind(ekPI);
  Result.Text := Target;
end;

function ProcessingInstruction(const Target, AText: string): TElement;
begin
  Result := TElement.CreateKind(ekPI);
  Result.Text := Target;
  { target and text are parted by a blank }
  if AText <> '' then
    Result.Text := Result.Text + ' ' + AText;
end;

function PI(const Target: string; const AText: string): TElement;
begin
  Result := ProcessingInstruction(Target, AText);
end;

function QName(const TextOrUri: string; const ATag: string): string;
begin
  { with one argument it is a complete name already }
  if ATag <> '' then
    Result := '{' + TextOrUri + '}' + ATag
  else
    Result := TextOrUri;
end;

function IsElement(E: TObject): Boolean;
begin
  Result := E is TElement;
end;

{ ==== serialization ==== }

var
  NsUris, NsPrefixes: TStringArray;

procedure InitNamespaceMap;
const
  { the prefixes that Python knows from the start }
  INIT: array[0..13] of string = (
    'http://www.w3.org/XML/1998/namespace', 'xml',
    'http://www.w3.org/1999/xhtml', 'html',
    'http://www.w3.org/1999/02/22-rdf-syntax-ns#', 'rdf',
    'http://schemas.xmlsoap.org/wsdl/', 'wsdl',
    'http://www.w3.org/2001/XMLSchema', 'xs',
    'http://www.w3.org/2001/XMLSchema-instance', 'xsi',
    'http://purl.org/dc/elements/1.1/', 'dc');
var
  I: Integer;
begin
  NsUris := nil;
  NsPrefixes := nil;
  SetLength(NsUris, 7);
  SetLength(NsPrefixes, 7);
  for I := 0 to 6 do
  begin
    NsUris[I] := INIT[2 * I];
    NsPrefixes[I] := INIT[2 * I + 1];
  end;
end;

function NamespaceMapGet(const Uri: string; out Prefix: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(NsUris) do
    if NsUris[I] = Uri then
    begin
      Prefix := NsPrefixes[I];
      Exit(True);
    end;
  Result := False;
end;

function NamespaceMap: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 2 * Length(NsUris));
  for I := 0 to High(NsUris) do
  begin
    Result[2 * I] := NsUris[I];
    Result[2 * I + 1] := NsPrefixes[I];
  end;
end;

procedure RegisterNamespace(const Prefix, Uri: string);
var
  I, J: Integer;
  Digits: Boolean;
begin
  { re.match(r"ns\d+$", prefix) }
  if (System.Copy(Prefix, 1, 2) = 'ns') and (Length(Prefix) > 2) then
  { ns0, ns1 and so on are made up while writing }
  begin
    Digits := True;
    for J := 3 to Length(Prefix) do
      if not (Prefix[J] in ['0'..'9']) then
        if not ((J = Length(Prefix)) and (Prefix[J] = #10) and (J > 3)) then
          Digits := False;
    if Digits then
      raise EPyValueError.Create('Prefix format reserved for internal use');
  end;
  I := 0;
  { each address and each prefix may stand there only once }
  while I <= High(NsUris) do
    if (NsUris[I] = Uri) or (NsPrefixes[I] = Prefix) then
    begin
      System.Delete(NsUris, I, 1);
      System.Delete(NsPrefixes, I, 1);
    end
    else
      Inc(I);
  SetLength(NsUris, Length(NsUris) + 1);
  SetLength(NsPrefixes, Length(NsPrefixes) + 1);
  NsUris[High(NsUris)] := Uri;
  NsPrefixes[High(NsPrefixes)] := Prefix;
end;

function EscapeCdata(const Text: string): string;
begin
  Result := Text;
  { looking first is cheaper, as most texts have none of them }
  if System.Pos('&', Result) > 0 then
    { the & must be the first, or it would hit the others }
    Result := StringReplace(Result, '&', '&amp;', [rfReplaceAll]);
  if System.Pos('<', Result) > 0 then
    Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  if System.Pos('>', Result) > 0 then
    Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
end;

function EscapeAttrib(const Text: string): string;
begin
  { the same as for text, and some more }
  Result := EscapeCdata(Text);
  if System.Pos('"', Result) > 0 then
    Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  if System.Pos(#13, Result) > 0 then
    Result := StringReplace(Result, #13, '&#13;', [rfReplaceAll]);
  if System.Pos(#10, Result) > 0 then
    Result := StringReplace(Result, #10, '&#10;', [rfReplaceAll]);
  if System.Pos(#9, Result) > 0 then
    Result := StringReplace(Result, #9, '&#09;', [rfReplaceAll]);
end;

function EscapeAttribHtml(const Text: string): string;
begin
  { no change for <, since HTML allows it in attributes }
  Result := Text;
  if System.Pos('&', Result) > 0 then
    Result := StringReplace(Result, '&', '&amp;', [rfReplaceAll]);
  if System.Pos('>', Result) > 0 then
    Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  if System.Pos('"', Result) > 0 then
    Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

procedure RaiseSerializationNone;
begin
  raise EPyTypeError.Create('cannot serialize None (type NoneType)');
end;

type
  TWriteProc = procedure(const S: string) of object;

  { qnames and namespaces of _namespaces }
  TSerializer = class
    { the names as in the tree, and as they are written }
    QKeys, QValues: TStringArray;
    NsUris, NsPrefixes: TStringArray;
    Write: TWriteProc;
    ShortEmpty: Boolean;
    function QName(const Key: string): string;
    function HasQName(const Key: string): Boolean;
    procedure AddQName(const AQName, DefaultNamespace: string);
    procedure Namespaces(Elem: TElement; const DefaultNamespace: string);
    procedure SerializeXml(Elem: TElement; WithNs: Boolean);
    procedure SerializeHtml(Elem: TElement; WithNs: Boolean);
    procedure SerializeText(Elem: TElement);
    procedure WriteNamespaces;
  end;

function TSerializer.HasQName(const Key: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(QKeys) do
    if QKeys[I] = Key then
      Exit(True);
  Result := False;
end;

function TSerializer.QName(const Key: string): string;
var
  I: Integer;
begin
  { the prefixed form of a name }
  for I := 0 to High(QKeys) do
    if QKeys[I] = Key then
      Exit(QValues[I]);
  raise EPyKeyError.Create(PythonReprStr(Key));
end;

procedure TSerializer.AddQName(const AQName, DefaultNamespace: string);
var
  Uri, ATag, Prefix: string;
  P, I: Integer;
  Found: Boolean;
begin
  { the entry is taken back if the name is wrong }
  SetLength(QKeys, Length(QKeys) + 1);
  SetLength(QValues, Length(QValues) + 1);
  QKeys[High(QKeys)] := AQName;
  if System.Copy(AQName, 1, 1) = '{' then
  { a name with its namespace }
  begin
    // qname[1:].rsplit('}', 1)
    P := 0;
    for I := Length(AQName) downto 2 do
      if AQName[I] = '}' then
      begin
        P := I;
        Break;
      end;
    if P = 0 then
    begin
      SetLength(QKeys, Length(QKeys) - 1);
      SetLength(QValues, Length(QValues) - 1);
      raise EPyValueError.Create(
        'not enough values to unpack (expected 2, got 1)');
    end;
    Uri := System.Copy(AQName, 2, P - 2);
    ATag := System.Copy(AQName, P + 1, MaxInt);
    Found := False;
    { was this namespace used before }
    for I := 0 to High(NsUris) do
      if NsUris[I] = Uri then
      begin
        Prefix := NsPrefixes[I];
        Found := True;
        Break;
      end;
    if not Found then
    begin
      { a known prefix, or a new one with a number }
      if not NamespaceMapGet(Uri, Prefix) then
        Prefix := 'ns' + IntToStr(Length(NsUris));
      { xml needs no declaration }
      if Prefix <> 'xml' then
      begin
        SetLength(NsUris, Length(NsUris) + 1);
        SetLength(NsPrefixes, Length(NsPrefixes) + 1);
        NsUris[High(NsUris)] := Uri;
        NsPrefixes[High(NsPrefixes)] := Prefix;
      end;
    end;
    { the default namespace has no prefix }
    if Prefix <> '' then
      QValues[High(QValues)] := Prefix + ':' + ATag
    else
      QValues[High(QValues)] := ATag;
  end
  else
  begin
    { such a name would fall into the default namespace }
    if DefaultNamespace <> '' then
    begin
      SetLength(QKeys, Length(QKeys) - 1);
      SetLength(QValues, Length(QValues) - 1);
      raise EPyValueError.Create(
        'cannot use non-qualified names with default_namespace option');
    end;
    QValues[High(QValues)] := AQName;
  end;
end;

procedure TSerializer.Namespaces(Elem: TElement;
  const DefaultNamespace: string);
var
  All: TElementArray;
  E: TElement;
  I: Integer;
begin
  QKeys := nil;
  QValues := nil;
  NsUris := nil;
  NsPrefixes := nil;
  { the default namespace is always declared }
  if DefaultNamespace <> '' then
  begin
    SetLength(NsUris, 1);
    SetLength(NsPrefixes, 1);
    NsUris[0] := DefaultNamespace;
    NsPrefixes[0] := '';
  end;
  { collect all names in the tree }
  All := Elem.Iter;
  for E in All do
  begin
    if E.FKind = ekTag then
      if not HasQName(E.FTag) then
        AddQName(E.FTag, DefaultNamespace);
    for I := 0 to High(E.FNames) do
    begin
      if not HasQName(E.FNames[I]) then
        AddQName(E.FNames[I], DefaultNamespace);
      if E.FValueIsQName[I] and not HasQName(E.FValues[I]) then
        AddQName(E.FValues[I], DefaultNamespace);
    end;
  end;
end;

procedure TSerializer.WriteNamespaces;
var
  Order: array of Integer;
  I, J, T: Integer;
  K: string;
begin
  { sorted(namespaces.items(), key=lambda x: x[1]), stable }
  Order := nil;
  SetLength(Order, Length(NsUris));
  for I := 0 to High(Order) do
    Order[I] := I;
  { a simple sort of the few entries }
  for I := 1 to High(Order) do
  begin
    T := Order[I];
    J := I - 1;
    while (J >= 0) and (NsPrefixes[Order[J]] > NsPrefixes[T]) do
    begin
      Order[J + 1] := Order[J];
      Dec(J);
    end;
    Order[J + 1] := T;
  end;
  for I := 0 to High(Order) do
  begin
    K := NsPrefixes[Order[I]];
    if K <> '' then
      { without a prefix this is the default namespace }
      K := ':' + K;
    Write(' xmlns' + K + '="' + EscapeAttrib(NsUris[Order[I]]) + '"');
  end;
end;

procedure TSerializer.SerializeXml(Elem: TElement; WithNs: Boolean);
var
  ATag: string;
  I: Integer;
  TextStr, Value: string;
begin
  if Elem.FKind = ekComment then
  begin
    { the texts are written as they are, as in Python }
    if Elem.FText.Has then
      TextStr := Elem.FText.S
    else
      TextStr := 'None';
    Write('<!--' + TextStr + '-->');
  end
  else if Elem.FKind = ekPI then
  begin
    if Elem.FText.Has then
      TextStr := Elem.FText.S
    else
      TextStr := 'None';
    Write('<?' + TextStr + '?>');
  end
  { an element without a name: only its contents }
  else if Elem.FKind = ekNone then
  begin
    if Elem.FText.S <> '' then
      Write(EscapeCdata(Elem.FText.S));
    for I := 0 to Elem.FCount - 1 do
      SerializeXml(Elem.FChildren[I], False);
  end
  else
  begin
    ATag := QName(Elem.FTag);
    Write('<' + ATag);
    { the namespaces are declared at the root only }
    if (Length(Elem.FNames) > 0) or (WithNs and (Length(NsUris) > 0)) then
    begin
      if WithNs and (Length(NsUris) > 0) then
        WriteNamespaces;
      for I := 0 to High(Elem.FNames) do
      begin
        { the value of a QName is not escaped, as in Python }
        if Elem.FValueIsQName[I] then
          Value := QName(Elem.FValues[I])
        else
          Value := EscapeAttrib(Elem.FValues[I]);
        Write(' ' + QName(Elem.FNames[I]) + '="' + Value + '"');
      end;
    end;
    { with contents there is a start and an end }
    if (Elem.FText.S <> '') or (Elem.FCount > 0) or not ShortEmpty then
    begin
      Write('>');
      if Elem.FText.S <> '' then
        Write(EscapeCdata(Elem.FText.S));
      for I := 0 to Elem.FCount - 1 do
        SerializeXml(Elem.FChildren[I], False);
      Write('</' + ATag + '>');
    end
    { the short form for an empty element }
    else
      Write(' />');
  end;
  { the text after the element belongs to it }
  if Elem.FTail.S <> '' then
    Write(EscapeCdata(Elem.FTail.S));
end;

function IsHtmlEmpty(const T: string): Boolean;
const
  { these elements never have an end tag }
  HTML_EMPTY: array[0..16] of string = ('area', 'base', 'basefont', 'br',
    'col', 'embed', 'frame', 'hr', 'img', 'input', 'isindex', 'link',
    'meta', 'param', 'source', 'track', 'wbr');
var
  S: string;
begin
  for S in HTML_EMPTY do
    if S = T then
      Exit(True);
  Result := False;
end;

procedure TSerializer.SerializeHtml(Elem: TElement; WithNs: Boolean);
var
  ATag, LTag, Value: string;
  I: Integer;
begin
  if Elem.FKind = ekComment then
  begin
    if not Elem.FText.Has then
      RaiseSerializationNone;
    Write('<!--' + EscapeCdata(Elem.FText.S) + '-->');
  end
  else if Elem.FKind = ekPI then
  begin
    if not Elem.FText.Has then
      RaiseSerializationNone;
    Write('<?' + EscapeCdata(Elem.FText.S) + '?>');
  end
  else if Elem.FKind = ekNone then
  begin
    if Elem.FText.S <> '' then
      Write(EscapeCdata(Elem.FText.S));
    for I := 0 to Elem.FCount - 1 do
      SerializeHtml(Elem.FChildren[I], False);
  end
  else
  begin
    ATag := QName(Elem.FTag);
    Write('<' + ATag);
    if (Length(Elem.FNames) > 0) or (WithNs and (Length(NsUris) > 0)) then
    begin
      if WithNs and (Length(NsUris) > 0) then
        WriteNamespaces;
      for I := 0 to High(Elem.FNames) do
      begin
        { the value of a QName is not escaped, as in Python }
        if Elem.FValueIsQName[I] then
          Value := QName(Elem.FValues[I])
        else
          Value := EscapeAttribHtml(Elem.FValues[I]);
        Write(' ' + QName(Elem.FNames[I]) + '="' + Value + '"');
      end;
    end;
    Write('>');
    LTag := PyStr.Lower(ATag);
    if Elem.FText.S <> '' then
    begin
      { the contents of these two are no HTML }
      if (LTag = 'script') or (LTag = 'style') then
        Write(Elem.FText.S)
      else
        Write(EscapeCdata(Elem.FText.S));
    end;
    for I := 0 to Elem.FCount - 1 do
      SerializeHtml(Elem.FChildren[I], False);
    { no end tag for those that are always empty }
    if not IsHtmlEmpty(LTag) then
      Write('</' + ATag + '>');
  end;
  if Elem.FTail.S <> '' then
    Write(EscapeCdata(Elem.FTail.S));
end;

procedure TSerializer.SerializeText(Elem: TElement);
var
  Parts: TStringArray;
  P: string;
begin
  Parts := Elem.IterText;
  for P in Parts do
    Write(P);
  if Elem.FTail.S <> '' then
    Write(Elem.FTail.S);
end;

type
  { _ListDataStream }
  { takes pieces of data and puts each into a list }
  TListDataStream = class(TBufferedIOBase)
  public
    Lst: TStringList;
    constructor Create(AList: TStringList);
    function Writable: Boolean; override;
    function Seekable: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Tell: Int64; override;
  end;

  { the write of _get_writer }
  { one of the two is in use }
  TWriter = class
    Text: TTextIOBase;
    List: TStringList;
    procedure WriteText(const S: string);
    procedure WriteList(const S: string);
  end;

constructor TListDataStream.Create(AList: TStringList);
begin
  inherited Create;
  Lst := AList;
end;

function TListDataStream.Writable: Boolean;
begin
  Result := True;
end;

function TListDataStream.Seekable: Boolean;
begin
  Result := True;
end;

function TListDataStream.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  S: RawByteString;
begin
  S := '';
  SetLength(S, Count);
  { a list entry holds the bytes as they are }
  if Count > 0 then
    System.Move(Buf^, S[1], Count);
  Lst.Add(S);
  Result := Count;
end;

function TListDataStream.Tell: Int64;
begin
  { the number of pieces, not of bytes }
  Result := Lst.Count;
end;

procedure TWriter.WriteText(const S: string);
begin
  Text.Write(S);
end;

procedure TWriter.WriteList(const S: string);
begin
  List.Add(S);
end;

procedure WriteTree(Root: TElement; Stream: TIOBase; const FileName: string;
  const AEncoding: string; XmlDeclaration: TXmlDeclaration;
  const DefaultNamespace, AMethod: string; ShortEmptyElements: Boolean);
var
  Method, Encoding, Declared: string;
  Writer: TWriter;
  Ser: TSerializer;
  FileText: TTextIOWrapper;
  Wrapper: TTextIOWrapper;
  Buffered: TBufferedWriter;
  Binary: TBinaryIOBase;
  Write: TWriteProc;
begin
  Method := AMethod;
  { the default is xml }
  if Method = '' then
    Method := 'xml'
  else if (Method <> 'xml') and (Method <> 'html') and (Method <> 'text')
  then
    raise EPyValueError.Create('unknown method ' + PythonReprStr(Method));
  Encoding := AEncoding;
  if Encoding = '' then
  begin
    { only plain ASCII, all else as numbers }
    if Method = 'c14n' then
      Encoding := 'utf-8'
    else
      Encoding := 'us-ascii';
  end;
  Writer := TWriter.Create;
  Ser := TSerializer.Create;
  FileText := nil;
  Wrapper := nil;
  Buffered := nil;
  try
    { _get_writer }
    { a file of that name }
    if Stream = nil then
    begin
      if LowerCase(Encoding) = 'unicode' then
        Encoding := 'utf-8';
      FileText := OpenText(FileName, 'w', Encoding, 'xmlcharrefreplace');
      Writer.Text := FileText;
      Write := @Writer.WriteText;
      Declared := Encoding;
    end
    { the caller wants text, not bytes }
    else if LowerCase(Encoding) = 'unicode' then
    begin
      if Stream is TTextIOBase then
      begin
        Writer.Text := TTextIOBase(Stream);
        Write := @Writer.WriteText;
        Declared := TTextIOBase(Stream).Encoding;
      end
      else if Stream is TListDataStream then
      begin
        Writer.List := TListDataStream(Stream).Lst;
        Write := @Writer.WriteList;
        Declared := '';
      end
      else
        raise EPyTypeError.Create(
          'a bytes-like object is required, not ''str''');
      if Declared = '' then
        Declared := 'utf-8';
    end
    else
    { the caller wants bytes, so a text layer is put on top }
    begin
      if Stream is TTextIOBase then
        raise EPyTypeError.Create(
          'string argument expected, got ''bytes''');
      Binary := TBinaryIOBase(Stream);
      { a raw file may write less than asked, so buffer it }
      if Binary is TRawIOBase then
      begin
        Buffered := TBufferedWriter.Create(Binary);
        Binary := Buffered;
      end;
      Wrapper := TTextIOWrapper.Create(Binary, Encoding,
        'xmlcharrefreplace', #10);
      Writer.Text := Wrapper;
      Write := @Writer.WriteText;
      Declared := Encoding;
    end;
    Ser.Write := Write;
    Ser.ShortEmpty := ShortEmptyElements;
    { a declaration only if it is wanted or needed }
    if (Method = 'xml') and ((XmlDeclaration = xdYes) or
      ((XmlDeclaration = xdDefault) and (LowerCase(Encoding) <> 'unicode')
      and (LowerCase(Declared) <> 'utf-8') and
      (LowerCase(Declared) <> 'us-ascii'))) then
      Write('<?xml version=''1.0'' encoding=''' + Declared + '''?>'#10);
    { text only, without any tags }
    if Method = 'text' then
      Ser.SerializeText(Root)
    else
    begin
      { the prefixes must be known before the first tag }
      Ser.Namespaces(Root, DefaultNamespace);
      if Method = 'xml' then
        Ser.SerializeXml(Root, True)
      else
        Ser.SerializeHtml(Root, True);
    end;
  finally
    Ser.Free;
    Writer.Free;
    { take the layers off again, the stream belongs to the caller }
    if Wrapper <> nil then
    begin
      Wrapper.Detach;
      Wrapper.Free;
    end;
    if Buffered <> nil then
    begin
      Buffered.Detach;
      Buffered.Free;
    end;
    if FileText <> nil then
    begin
      FileText.Close;
      FileText.Free;
    end;
  end;
end;

{ ==== ElementTree ==== }

constructor TElementTree.Create(Element: TElement);
begin
  inherited Create;
  SetRoot(Element);
end;

destructor TElementTree.Destroy;
begin
  FRoot.Release;
  inherited Destroy;
end;

procedure TElementTree.SetRoot(Element: TElement);
begin
  { the new one first, in case that both are the same }
  if Element <> nil then
    Element.AddRef;
  FRoot.Release;
  FRoot := Element;
end;

function TElementTree.GetRoot: TElement;
begin
  Result := FRoot;
end;

function TElementTree.Parse(const FileName: string): TElement;
var
  Source: TBinaryIOBase;
begin
  Source := OpenBinary(FileName, 'rb');
  { the file is read in pieces }
  try
    Result := Parse(Source);
  finally
    Source.Close;
    Source.Free;
  end;
end;

function TElementTree.Parse(Source: TBinaryIOBase): TElement;
var
  P: TXMLParser;
  Data: TByteArray;
  S: RawByteString;
  R: TElement;
begin
  P := TXMLParser.Create;
  try
    while True do
    begin
      Data := Source.Read(65536);
      if Length(Data) = 0 then
        Break;
      S := '';
      SetLength(S, Length(Data));
      System.Move(Data[0], S[1], Length(Data));
      P.FeedBytes(S);
    end;
    R := P.Close;
    SetRoot(R);
    { the tree holds the root from here on }
    R.Release;
  finally
    P.Free;
  end;
  Result := FRoot;
end;

function TElementTree.Iter(const ATag: string): TElementArray;
begin
  Result := FRoot.Iter(ATag);
end;

function FixPath(const Path: string): string;
begin
  Result := Path;
  { the path would begin at the root, which Python only warns about }
  if System.Copy(Result, 1, 1) = '/' then
  begin
    Result := '.' + Result;
    Warn('This search is broken in 1.3 and earlier, and will be fixed in ' +
      'a future version.  If you rely on the current behaviour, change ' +
      'it to ' + PythonReprStr(Result), EFutureWarning);
  end;
end;

function TElementTree.Find(const Path: string): TElement;
begin
  Result := FRoot.Find(FixPath(Path));
end;

function TElementTree.Find(const Path: string;
  const Namespaces: array of string): TElement;
begin
  Result := FRoot.Find(FixPath(Path), Namespaces);
end;

function TElementTree.FindText(const Path: string;
  const Default: string): string;
begin
  Result := FRoot.FindText(FixPath(Path), Default);
end;

function TElementTree.FindTextValue(const Path: string;
  const Default: TXmlStr; const Namespaces: array of string): TXmlStr;
begin
  Result := FRoot.FindTextValue(FixPath(Path), Default, Namespaces);
end;

function TElementTree.FindAll(const Path: string): TElementArray;
begin
  Result := FRoot.FindAll(FixPath(Path));
end;

function TElementTree.FindAll(const Path: string;
  const Namespaces: array of string): TElementArray;
begin
  Result := FRoot.FindAll(FixPath(Path), Namespaces);
end;

function TElementTree.IterFind(const Path: string;
  const Namespaces: array of string): TElementArray;
begin
  Result := FRoot.IterFind(FixPath(Path), Namespaces);
end;

procedure TElementTree.Write(const FileName: string; const Encoding: string;
  XmlDeclaration: TXmlDeclaration; const DefaultNamespace: string;
  const Method: string; ShortEmptyElements: Boolean);
begin
  WriteTree(FRoot, nil, FileName, Encoding, XmlDeclaration,
    DefaultNamespace, Method, ShortEmptyElements);
end;

procedure TElementTree.Write(Stream: TIOBase; const Encoding: string;
  XmlDeclaration: TXmlDeclaration; const DefaultNamespace: string;
  const Method: string; ShortEmptyElements: Boolean);
begin
  WriteTree(FRoot, Stream, '', Encoding, XmlDeclaration, DefaultNamespace,
    Method, ShortEmptyElements);
end;

function ToString(Element: TElement; const Encoding: string;
  const Method: string; XmlDeclaration: TXmlDeclaration;
  const DefaultNamespace: string; ShortEmptyElements: Boolean): string;
var
  SIO: TStringIO;
  BIO: TBytesIO;
  Data: TByteArray;
  Tree: TElementTree;
begin
  Result := '';
  Tree := TElementTree.Create(Element);
  try
    { text, as the caller asked for a string }
    if Encoding = 'unicode' then
    begin
      SIO := TStringIO.Create;
      try
        Tree.Write(SIO, Encoding, XmlDeclaration, DefaultNamespace, Method,
          ShortEmptyElements);
        Result := SIO.GetValue;
      finally
        SIO.Free;
      end;
    end
    { bytes, returned in a string }
    else
    begin
      BIO := TBytesIO.Create;
      try
        Tree.Write(BIO, Encoding, XmlDeclaration, DefaultNamespace, Method,
          ShortEmptyElements);
        Data := BIO.GetValue;
        SetLength(Result, Length(Data));
        if Length(Data) > 0 then
          System.Move(Data[0], Result[1], Length(Data));
      finally
        BIO.Free;
      end;
    end;
  finally
    Tree.Free;
  end;
end;

function ToStringList(Element: TElement; const Encoding: string;
  const Method: string; XmlDeclaration: TXmlDeclaration;
  const DefaultNamespace: string; ShortEmptyElements: Boolean):
  TStringArray;
var
  Lst: TStringList;
  Stream: TListDataStream;
  Tree: TElementTree;
  I: Integer;
begin
  Lst := TStringList.Create;
  Stream := TListDataStream.Create(Lst);
  Tree := TElementTree.Create(Element);
  try
    Tree.Write(Stream, Encoding, XmlDeclaration, DefaultNamespace, Method,
      ShortEmptyElements);
    { each piece of the output on its own }
    Result := nil;
    SetLength(Result, Lst.Count);
    for I := 0 to Lst.Count - 1 do
      Result[I] := Lst[I];
  finally
    Tree.Free;
    Stream.Free;
    Lst.Free;
  end;
end;

procedure Dump(Tree: TElementTree; Output: TTextIOBase);
var
  ATail: string;
  StdOut: TTextIOWrapper;
  Out_: TTextIOBase;
begin
  StdOut := nil;
  Out_ := Output;
  { the standard output, which must stay open }
  if Out_ = nil then
  begin
    StdOut := TTextIOWrapper.Create(TFileIO.CreateFd(1, 'w', False),
      'utf-8', 'strict', #10, True);
    Out_ := StdOut;
  end;
  try
    Tree.Write(Out_, 'unicode');
    ATail := Tree.GetRoot.Tail;
    { end with a line feed }
    if (ATail = '') or (ATail[Length(ATail)] <> #10) then
      Out_.Write(#10);
  finally
    if StdOut <> nil then
    begin
      StdOut.Flush;
      StdOut.Free;
    end;
  end;
end;

procedure Dump(Elem: TElement; Output: TTextIOBase);
var
  Tree: TElementTree;
begin
  Tree := TElementTree.Create(Elem);
  try
    Dump(Tree, Output);
  finally
    Tree.Free;
  end;
end;

procedure Indent(Tree: TElementTree; const Space: string; Level: Integer);
begin
  Indent(Tree.GetRoot, Space, Level);
end;

procedure Indent(Tree: TElement; const Space: string; Level: Integer);
var
  Indentations: TStringArray;
  I: Integer;

  procedure IndentChildren(Elem: TElement; ALevel: Integer);
  var
    ChildLevel, K: Integer;
    ChildIndentation: string;
    Child: TElement;
  begin
    { the texts for the levels are made once and used again }
    ChildLevel := ALevel + 1;
    if ChildLevel <= High(Indentations) then
      ChildIndentation := Indentations[ChildLevel]
    else
    begin
      ChildIndentation := Indentations[ALevel] + Space;
      SetLength(Indentations, Length(Indentations) + 1);
      Indentations[High(Indentations)] := ChildIndentation;
    end;
    { only white space may be replaced }
    if (Elem.FText.S = '') or (Trim(Elem.FText.S) = '') then
      Elem.Text := ChildIndentation;
    Child := nil;
    for K := 0 to Elem.FCount - 1 do
    { the children one level deeper }
    begin
      Child := Elem.FChildren[K];
      if Child.FCount > 0 then
        IndentChildren(Child, ChildLevel);
      if (Child.FTail.S = '') or (Trim(Child.FTail.S) = '') then
        Child.Tail := ChildIndentation;
    end;
    { after the last child the level goes back by one }
    if Trim(Child.FTail.S) = '' then
      Child.Tail := Indentations[ALevel];
  end;

begin
  if Level < 0 then
    raise EPyValueError.Create(
      'Initial indentation level must be >= 0, got ' + IntToStr(Level));
  { nothing to indent }
  if Tree.FCount = 0 then
    Exit;
  Indentations := nil;
  SetLength(Indentations, 1);
  Indentations[0] := #10;
  { the first level may lie deeper already }
  for I := 1 to Level do
    Indentations[0] := Indentations[0] + Space;
  IndentChildren(Tree, 0);
end;

function Parse(const FileName: string; AParser: TXMLParser): TElementTree;
var
  Source: TBinaryIOBase;
begin
  Source := OpenBinary(FileName, 'rb');
  try
    Result := Parse(Source, AParser);
  finally
    Source.Close;
    Source.Free;
  end;
end;

function Parse(Source: TBinaryIOBase; AParser: TXMLParser): TElementTree;
var
  Data: TByteArray;
  S: RawByteString;
  R: TElement;
begin
  Result := TElementTree.Create;
  try
    { a parser of its own }
    if AParser = nil then
      Result.Parse(Source)
    { the parser of the caller }
    else
    begin
      while True do
      begin
        Data := Source.Read(65536);
        if Length(Data) = 0 then
          Break;
        S := '';
        SetLength(S, Length(Data));
        System.Move(Data[0], S[1], Length(Data));
        AParser.FeedBytes(S);
      end;
      R := AParser.Close;
      Result.SetRoot(R);
      R.Release;
    end;
  except
    { no half read tree for the caller }
    Result.Free;
    raise;
  end;
end;

{ ==== the parser ==== }

{ the methods of the base class do nothing; Methods tells which count }
function TXmlTarget.Methods: TTargetMethods;
begin
  Result := [];
end;

function TXmlTarget.Start(const ATag: string;
  const Attrib: TStringArray): TElement;
begin
  Result := nil;
end;

function TXmlTarget.EndTag(const ATag: string): TElement;
begin
  Result := nil;
end;

procedure TXmlTarget.Data(const S: string);
begin
end;

function TXmlTarget.Comment(const AText: TXmlStr): TElement;
begin
  Result := nil;
end;

function TXmlTarget.PI(const Target: string;
  const AText: TXmlStr): TElement;
begin
  Result := nil;
end;

procedure TXmlTarget.StartNs(const Prefix, Uri: string);
begin
end;

procedure TXmlTarget.EndNs(const Prefix: string);
begin
end;

procedure TXmlTarget.Doctype(const Name: string; const PubId: TXmlStr;
  const System: string);
begin
end;

function TXmlTarget.Close: TElement;
begin
  Result := nil;
end;

{ TreeBuilder }

constructor TTreeBuilder.Create(ElementFactory: TElementFactory;
  CommentFactory: TCommentFactory; PIFactory: TPIFactory;
  AInsertComments: Boolean; AInsertPIs: Boolean);
begin
  inherited Create;
  { all elements that were made here, to give them back in the end }
  FMade := TList.Create;
  FCommentFactory := CommentFactory;
  InsertComments := AInsertComments;
  FPIFactory := PIFactory;
  InsertPIs := AInsertPIs;
  FFactory := ElementFactory;
end;

destructor TTreeBuilder.Destroy;
var
  I: Integer;
begin
  for I := 0 to FMade.Count - 1 do
    { what is still in use elsewhere stays alive }
    TElement(FMade[I]).Release;
  FMade.Free;
  inherited Destroy;
end;

function TTreeBuilder.Methods: TTargetMethods;
begin
  Result := [tmStart, tmEnd, tmData, tmComment, tmPI, tmClose];
end;

procedure TTreeBuilder.Made(E: TElement);
begin
  { this list holds the first reference }
  FMade.Add(E);
end;

function TTreeBuilder.Close: TElement;
begin
  { some elements are still open }
  if Length(FElem) <> 0 then
    raise EPyAssertionError.Create('missing end tags');
  if FRoot = nil then
    raise EPyAssertionError.Create('missing toplevel element');
  { the caller gets a reference of its own }
  FRoot.AddRef;
  Result := FRoot;
end;

procedure TTreeBuilder.Flush;
var
  AText, P: string;
begin
  { the text in several pieces belongs to one place }
  if Length(FData) > 0 then
  begin
    if FLast <> nil then
    begin
      AText := '';
      for P in FData do
        AText := AText + P;
      { behind the last element, or inside it }
      if FTail then
      begin
        if FLast.FTail.Has then
          raise EPyAssertionError.Create('internal error (tail)');
        FLast.Tail := AText;
      end
      else
      begin
        if FLast.FText.Has then
          raise EPyAssertionError.Create('internal error (text)');
        FLast.Text := AText;
      end;
    end;
    FData := nil;
  end;
end;

{ only collect, as more pieces may follow }
procedure TTreeBuilder.Data(const S: string);
begin
  SetLength(FData, Length(FData) + 1);
  FData[High(FData)] := S;
end;

function TTreeBuilder.Start(const ATag: string;
  const Attrib: TStringArray): TElement;
var
  Elem: TElement;
begin
  { the text before this tag is complete now }
  Flush;
  if Assigned(FFactory) then
    Elem := FFactory(ATag, Attrib)
  else
    Elem := TElement.Create(ATag, Attrib);
  Made(Elem);
  FLast := Elem;
  { a child of the element that is open, or the root }
  if Length(FElem) > 0 then
    FElem[High(FElem)].Append(Elem)
  else if FRoot = nil then
    FRoot := Elem;
  SetLength(FElem, Length(FElem) + 1);
  FElem[High(FElem)] := Elem;
  { text that follows lies inside }
  FTail := False;
  Result := Elem;
end;

function TTreeBuilder.EndTag(const ATag: string): TElement;
begin
  Flush;
  { the element that was opened last }
  FLast := FElem[High(FElem)];
  SetLength(FElem, Length(FElem) - 1);
  if not TagEquals(FLast, ATag) then
    raise EPyAssertionError.Create('end tag mismatch (expected ' +
      FLast.FTag + ', got ' + ATag + ')');
  { text that follows lies behind it }
  FTail := True;
  Result := FLast;
end;

function TTreeBuilder.HandleSingle(E: TElement; Insert: Boolean): TElement;
begin
  Made(E);
  { otherwise it is made, but not put into the tree }
  if Insert then
  begin
    Flush;
    FLast := E;
    if Length(FElem) > 0 then
      FElem[High(FElem)].Append(E);
    FTail := True;
  end;
  Result := E;
end;

function TTreeBuilder.Comment(const AText: TXmlStr): TElement;
var
  E: TElement;
begin
  { the function of the caller, or the usual kind }
  if Assigned(FCommentFactory) then
    E := FCommentFactory(AText)
  else
  begin
    E := TElement.CreateKind(ekComment);
    E.TextValue := AText;
  end;
  Result := HandleSingle(E, InsertComments);
end;

function TTreeBuilder.PI(const Target: string;
  const AText: TXmlStr): TElement;
var
  E: TElement;
begin
  if Assigned(FPIFactory) then
    E := FPIFactory(Target, AText)
  else
    E := ProcessingInstruction(Target, AText.S);
  Result := HandleSingle(E, InsertPIs);
end;

{ the event queue }

destructor TEventQueue.Destroy;
var
  I: Integer;
begin
  { errors that nobody has read }
  for I := FHead to FCount - 1 do
    FItems[I].Error.Free;
  inherited Destroy;
end;

procedure TEventQueue.Append(const Ev: TEtEvent);
begin
  if FCount >= Length(FItems) then
    { grow in larger steps }
    SetLength(FItems, FCount * 2 + 8);
  FItems[FCount] := Ev;
  Inc(FCount);
end;

procedure TEventQueue.AppendError(E: Exception);
var
  Ev: TEtEvent;
begin
  Ev.Event := '';
  { an entry with nothing but the error }
  Ev.Elem := nil;
  Ev.Prefix := '';
  Ev.Uri := '';
  Ev.Error := E;
  Append(Ev);
end;

function TEventQueue.PopLeft(out Ev: TEtEvent): Boolean;
var
  E: Exception;
begin
  { empty, so begin at the front again }
  if FHead >= FCount then
  begin
    FHead := 0;
    FCount := 0;
    Exit(False);
  end;
  Ev := FItems[FHead];
  E := Ev.Error;
  Ev.Error := nil;
  { the error goes to the caller, who frees it by handling it }
  FItems[FHead].Error := nil;
  Inc(FHead);
  { errors come out in their place between the events }
  if E <> nil then
    raise E;
  Result := True;
end;

function TEventQueue.Count: Integer;
begin
  Result := FCount - FHead;
end;

{ XMLParser }

constructor TXMLParser.Create(Target: TXmlTarget);
begin
  { #0 stands for "no encoding given" }
  Create(Target, #0);
end;

constructor TXMLParser.Create(Target: TXmlTarget; const Encoding: string);
var
  M: TTargetMethods;
  Major, Minor, Micro: Integer;
begin
  inherited Create;
  if Encoding = #0 then
    { the bracket sets the namespace apart from the name }
    FParser := TExpatParser.CreateParser('', False, '}', True)
  else
    FParser := TExpatParser.CreateParser(Encoding, True, '}', True);
  if Target = nil then
  begin
    Target := TTreeBuilder.Create;
    FOwnsTarget := True;
  end;
  FTarget := Target;
  FNames := TNameMap.Create;
  FKeep := TList.Create;
  { also gets entities that the parser does not know }
  FParser.DefaultHandlerExpand := @HDefault;
  M := Target.Methods;
  { only what the target can deal with }
  if tmStart in M then
    FParser.StartElementHandler := @HStart;
  if tmEnd in M then
    FParser.EndElementHandler := @HEnd;
  if tmStartNs in M then
    FParser.StartNamespaceDeclHandler := @HStartNs;
  if tmEndNs in M then
    FParser.EndNamespaceDeclHandler := @HEndNs;
  if tmData in M then
    FParser.CharacterDataHandler := @HData;
  if tmComment in M then
    FParser.CommentHandler := @HComment;
  if tmPI in M then
    FParser.ProcessingInstructionHandler := @HPI;
  { text comes in one piece, attributes as a list }
  FParser.BufferText := True;
  FParser.OrderedAttributes := True;
  FInDoctype := False;
  VersionInfo(Major, Minor, Micro);
  FVersion := Format('Expat %d.%d.%d', [Major, Minor, Micro]);
end;

destructor TXMLParser.Destroy;
begin
  FParser.Free;
  if FOwnsTarget then
    FTarget.Free;
  FNames.Free;
  FKeep.Free;
  inherited Destroy;
end;

procedure TXMLParser.NeedParser;
begin
  { closed already }
  if FParser = nil then
    raise EPyAttributeError.Create(
      '''XMLParser'' object has no attribute ''parser''');
end;

procedure TXMLParser.Push(const Event: string; E: TElement;
  const Prefix: string; const Uri: string);
var
  Ev: TEtEvent;
begin
  Ev.Event := Event;
  Ev.Elem := E;
  Ev.Prefix := Prefix;
  Ev.Uri := Uri;
  Ev.Error := nil;
  { an event keeps its element alive }
  if E <> nil then
  begin
    E.AddRef;
    FKeep.Add(E);
  end;
  FQueue.Append(Ev);
end;

procedure TXMLParser.SetEvents(Queue: TEventQueue;
  const EventsToReport: array of string);
var
  Name: string;
begin
  FQueue := Queue;
  for Name in EventsToReport do
    { the parser calls the methods with events from now on }
    if Name = 'start' then
    begin
      FParser.OrderedAttributes := True;
      FEvStart := Name;
      FParser.StartElementHandler := @EvStart;
    end
    else if Name = 'end' then
    begin
      FEvEnd := Name;
      FParser.EndElementHandler := @EvEnd;
    end
    else if Name = 'start-ns' then
    begin
      FEvStartNs := Name;
      FParser.StartNamespaceDeclHandler := @EvStartNs;
    end
    else if Name = 'end-ns' then
    begin
      FEvEndNs := Name;
      FParser.EndNamespaceDeclHandler := @EvEndNs;
    end
    else if Name = 'comment' then
    begin
      FEvComment := Name;
      FParser.CommentHandler := @EvComment;
    end
    else if Name = 'pi' then
    begin
      FEvPI := Name;
      FParser.ProcessingInstructionHandler := @EvPI;
    end
    else
      raise EPyValueError.Create('unknown event ' + PythonReprStr(Name));
end;

function TXMLParser.FixName(const Key: string): string;
begin
  { most names occur more than once, so keep the result }
  if TNameMap(FNames).TryGetValue(Key, Result) then
    Exit;
  Result := Key;
  { the parser leaves out the opening bracket }
  if System.Pos('}', Result) > 0 then
    Result := '{' + Result;
  TNameMap(FNames).Add(Key, Result);
end;

function TXMLParser.DoStart(const Name: string;
  const Attrs: TStringArray): TElement;
var
  Attrib: TStringArray;
  I, J, N: Integer;
  K: string;
  Found: Boolean;
begin
  Attrib := nil;
  N := 0;
  I := 0;
  { name and value in turn }
  while I < High(Attrs) do
  begin
    K := FixName(Attrs[I]);
    Found := False;
    J := 0;
    { a name that came before gets the new value }
    while J < N do
    begin
      if Attrib[J] = K then
      begin
        Attrib[J + 1] := Attrs[I + 1];
        Found := True;
        Break;
      end;
      Inc(J, 2);
    end;
    if not Found then
    begin
      SetLength(Attrib, N + 2);
      Attrib[N] := K;
      Attrib[N + 1] := Attrs[I + 1];
      Inc(N, 2);
    end;
    Inc(I, 2);
  end;
  Result := FTarget.Start(FixName(Name), Attrib);
end;

procedure TXMLParser.HStart(const Name: string; const Attrs: TStringArray);
begin
  DoStart(Name, Attrs);
end;

procedure TXMLParser.HEnd(const Name: string);
begin
  { nothing to do with the result here }
  FTarget.EndTag(FixName(Name));
end;

procedure TXMLParser.HStartNs(const Prefix, Uri: TXmlStr);
begin
  FTarget.StartNs(Prefix.S, Uri.S);
end;

procedure TXMLParser.HEndNs(const Prefix: TXmlStr);
begin
  FTarget.EndNs(Prefix.S);
end;

procedure TXMLParser.HData(const S: string);
begin
  FTarget.Data(S);
end;

procedure TXMLParser.HComment(const AData: TXmlStr);
begin
  FTarget.Comment(AData);
end;

procedure TXMLParser.HPI(const Target: string; const AData: TXmlStr);
begin
  FTarget.PI(Target, AData);
end;

procedure TXMLParser.EvStart(const Name: string; const Attrs: TStringArray);
begin
  { the event is noted after the target has made the element }
  Push(FEvStart, DoStart(Name, Attrs));
end;

procedure TXMLParser.EvEnd(const Name: string);
begin
  Push(FEvEnd, FTarget.EndTag(FixName(Name)));
end;

procedure TXMLParser.EvStartNs(const Prefix, Uri: TXmlStr);
begin
  { the target may not want to know about it }
  if tmStartNs in FTarget.Methods then
    FTarget.StartNs(Prefix.S, Uri.S);
  Push(FEvStartNs, nil, Prefix.S, Uri.S);
end;

procedure TXMLParser.EvEndNs(const Prefix: TXmlStr);
begin
  if tmEndNs in FTarget.Methods then
    FTarget.EndNs(Prefix.S);
  Push(FEvEndNs, nil);
end;

procedure TXMLParser.EvComment(const AData: TXmlStr);
begin
  Push(FEvComment, FTarget.Comment(AData));
end;

procedure TXMLParser.EvPI(const Target: string; const AData: TXmlStr);
begin
  Push(FEvPI, FTarget.PI(Target, AData));
end;

procedure TXMLParser.SetEntity(const Name, Value: string);
var
  I: Integer;
begin
  { replace the value of a known entity }
  for I := 0 to High(FEntityNames) do
    if FEntityNames[I] = Name then
    begin
      FEntityValues[I] := Value;
      Exit;
    end;
  SetLength(FEntityNames, Length(FEntityNames) + 1);
  SetLength(FEntityValues, Length(FEntityValues) + 1);
  FEntityNames[High(FEntityNames)] := Name;
  FEntityValues[High(FEntityValues)] := Value;
end;

procedure TXMLParser.HDefault(const S: string);
var
  Prefix, AText, Name, AType, System_: string;
  PubId: TXmlStr;
  I, N: Integer;
  Err: EExpatError;
begin
  { the first character tells what it is }
  Prefix := System.Copy(S, 1, 1);
  if Prefix = '&' then
  begin
    { nobody would get the text }
    if not (tmData in FTarget.Methods) then
      Exit;
    { the name between & and ; }
    Name := System.Copy(S, 2, Length(S) - 2);
    for I := 0 to High(FEntityNames) do
      if FEntityNames[I] = Name then
      begin
        FTarget.Data(FEntityValues[I]);
        Exit;
      end;
    { not declared in the text and not given by the caller }
    Err := EExpatError.Create(Format('undefined entity %s: line %d, column %d',
      [S, FParser.ErrorLineNumber, FParser.ErrorColumnNumber]));
    Err.Code := 11;
    Err.Lineno := FParser.ErrorLineNumber;
    Err.Offset := FParser.ErrorColumnNumber;
    raise Err;
  end
  else if (Prefix = '<') and (System.Copy(S, 1, 9) = '<!DOCTYPE') then
  begin
    FDoctype := nil;
    FInDoctype := True;
  end
  { the parts of the declaration come one after the other }
  else if FInDoctype then
  begin
    if Prefix = '>' then
    begin
      FDoctype := nil;
      FInDoctype := False;
      Exit;
    end;
    AText := Trim(S);
    if AText = '' then
      Exit;
    SetLength(FDoctype, Length(FDoctype) + 1);
    FDoctype[High(FDoctype)] := AText;
    N := Length(FDoctype);
    if N > 2 then
    begin
      { the word after the name }
      AType := FDoctype[1];
      if (AType = 'PUBLIC') and (N = 4) then
      begin
        Name := FDoctype[0];
        PubId := SomeStr(FDoctype[2]);
        if PubId.S <> '' then
          { without the quotes }
          PubId.S := System.Copy(PubId.S, 2, Length(PubId.S) - 2);
        System_ := FDoctype[3];
      end
      else if (AType = 'SYSTEM') and (N = 3) then
      begin
        Name := FDoctype[0];
        System_ := FDoctype[2];
        PubId := NoneStr;
      end
      { not complete yet }
      else
        Exit;
      if tmDoctype in FTarget.Methods then
        FTarget.Doctype(Name, PubId, System.Copy(System_, 2,
          Length(System_) - 2));
      FDoctype := nil;
      FInDoctype := False;
    end;
  end;
end;

procedure RaiseParseError(V: EExpatError);
var
  Err: EParseError;
begin
  { the same message, as an error of this unit }
  Err := EParseError.Create(V.Message);
  Err.Code := V.Code;
  Err.Line := V.Lineno;
  Err.Column := V.Offset;
  raise Err;
end;

procedure TXMLParser.Feed(const Data: string);
begin
  NeedParser;
  try
    FParser.Parse(Data, False);
  except
    on V: EExpatError do
      RaiseParseError(V);
  end;
end;

procedure TXMLParser.FeedBytes(const Data: RawByteString);
begin
  NeedParser;
  try
    FParser.ParseBytes(Data, False);
  except
    on V: EExpatError do
      RaiseParseError(V);
  end;
end;

function TXMLParser.Close: TElement;
begin
  Result := nil;
  NeedParser;
  try
    try
      { an empty last piece ends the text }
      FParser.ParseBytes('', True);
    except
      on V: EExpatError do
        RaiseParseError(V);
    end;
    if tmClose in FTarget.Methods then
      Result := FTarget.Close;
  finally
    { the parser cannot be used again }
    { del self.parser, self._parser; del self.target, self._target }
    FreeAndNil(FParser);
    if FOwnsTarget then
      FreeAndNil(FTarget)
    else
      FTarget := nil;
  end;
end;

procedure TXMLParser.Flush;
var
  WasEnabled: Boolean;
begin
  NeedParser;
  WasEnabled := FParser.GetReparseDeferralEnabled;
  try
    try
      { parse now what was held back to wait for more }
      FParser.SetReparseDeferralEnabled(False);
      FParser.ParseBytes('', False);
    except
      on V: EExpatError do
        RaiseParseError(V);
    end;
  finally
    FParser.SetReparseDeferralEnabled(WasEnabled);
  end;
end;

{ XMLPullParser }

constructor TXMLPullParser.Create;
begin
  { only the end of elements, when they are complete }
  Create(['end']);
end;

constructor TXMLPullParser.Create(const Events: array of string;
  AParser: TXMLParser);
begin
  inherited Create;
  FQueue := TEventQueue.Create;
  if AParser = nil then
  begin
    { the parser makes elements and owns their builder }
    AParser := TXMLParser.Create(TTreeBuilder.Create);
    AParser.FOwnsTarget := True;
    FOwnsParser := True;
  end;
  FParser := AParser;
  if Length(Events) = 0 then
    FParser.SetEvents(FQueue, ['end'])
  else
    FParser.SetEvents(FQueue, Events);
end;

destructor TXMLPullParser.Destroy;
var
  Keep: TList;
  I: Integer;
begin
  Keep := nil;
  if FParser <> nil then
  { the elements may only be given back after the parser is gone }
  begin
    Keep := FParser.FKeep;
    FParser.FKeep := nil;
    if FOwnsParser then
      FParser.Free;
  end;
  { the root was returned without a reference for the caller }
  FRoot.Release;
  if Keep <> nil then
  begin
    for I := 0 to Keep.Count - 1 do
      TElement(Keep[I]).Release;
    Keep.Free;
  end;
  FQueue.Free;
  inherited Destroy;
end;

procedure TXMLPullParser.Feed(const Data: string);
begin
  { the end was reached }
  if FRoot <> nil then
    raise EPyValueError.Create('feed() called after end of stream');
  if Data <> '' then
    try
      FParser.Feed(Data);
    except
      { an error waits in the queue until its turn comes }
      on E: ESyntaxError do
        FQueue.AppendError(Exception(AcquireExceptionObject));
    end;
end;

procedure TXMLPullParser.FeedBytes(const Data: RawByteString);
begin
  if FRoot <> nil then
    raise EPyValueError.Create('feed() called after end of stream');
  if Data <> '' then
    try
      FParser.FeedBytes(Data);
    except
      on E: ESyntaxError do
        FQueue.AppendError(Exception(AcquireExceptionObject));
    end;
end;

function TXMLPullParser.CloseAndReturnRoot: TElement;
begin
  if FRoot <> nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''close''');
  { the root becomes known only now }
  FRoot := FParser.Close;
  Result := FRoot;
end;

procedure TXMLPullParser.Close;
begin
  CloseAndReturnRoot;
end;

function TXMLPullParser.ReadEvent(out Ev: TEtEvent): Boolean;
begin
  Result := FQueue.PopLeft(Ev);
end;

procedure TXMLPullParser.Flush;
begin
  if FRoot <> nil then
    raise EPyValueError.Create('flush() called after end of stream');
  FParser.Flush;
end;

{ iterparse }

constructor TIterParse.Create(const FileName: string;
  const Events: array of string; AParser: TXMLParser);
begin
  { opening the file can fail, and the parser is freed then }
  FPull := TXMLPullParser.Create(Events, AParser);
  FSource := OpenBinary(FileName, 'rb');
  FCloseSource := True;
end;

constructor TIterParse.Create(Source: TBinaryIOBase;
  const Events: array of string; AParser: TXMLParser);
begin
  FPull := TXMLPullParser.Create(Events, AParser);
  FSource := Source;
  FCloseSource := False;
end;

destructor TIterParse.Destroy;
begin
  { only a file that was opened here }
  if FCloseSource and (FSource <> nil) then
  begin
    FSource.Close;
    FSource.Free;
  end;
  FPull.Free;
  inherited Destroy;
end;

function TIterParse.Next(out Ev: TEtEvent): Boolean;
var
  Data: TByteArray;
  S: RawByteString;
  R: TElement;
begin
  while True do
  begin
    { events that are waiting come first }
    if FPull.ReadEvent(Ev) then
      Exit(True);
    { the text has ended and all events are read }
    if FDone then
    begin
      if FCloseSource and (FSource <> nil) then
      begin
        FSource.Close;
        FreeAndNil(FSource);
      end;
      Exit(False);
    end;
    Data := FSource.Read(16 * 1024);
    { the end of the file; the last events may follow now }
    if Length(Data) = 0 then
    begin
      R := FPull.CloseAndReturnRoot;
      FDone := True;
      FRoot := R;
      Continue;
    end;
    S := '';
    SetLength(S, Length(Data));
    System.Move(Data[0], S[1], Length(Data));
    FPull.FeedBytes(S);
  end;
end;

{ ==== C14N 2.0 ==== }

var
  LooksLikePrefixNameRe: TRePattern;

function LooksLikePrefixName(const S: string): Boolean;
var
  M: TReMatch;
begin
  { made on first use }
  if LooksLikePrefixNameRe = nil then
    LooksLikePrefixNameRe := ReCompile('^\w+:\w+$', RE_UNICODE);
  M := LooksLikePrefixNameRe.Match(S);
  Result := M <> nil;
  { Match gives an object, or nil }
  M.Free;
end;

function EscapeCdataC14N(const Text: string): string;
begin
  Result := EscapeCdata(Text);
  if System.Pos(#13, Result) > 0 then
    Result := StringReplace(Result, #13, '&#xD;', [rfReplaceAll]);
end;

function EscapeAttribC14N(const Text: string): string;
begin
  { the canonical form writes these as numbers in hexadecimal }
  Result := Text;
  if System.Pos('&', Result) > 0 then
    Result := StringReplace(Result, '&', '&amp;', [rfReplaceAll]);
  if System.Pos('<', Result) > 0 then
    Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  if System.Pos('"', Result) > 0 then
    Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  if System.Pos(#9, Result) > 0 then
    Result := StringReplace(Result, #9, '&#x9;', [rfReplaceAll]);
  if System.Pos(#10, Result) > 0 then
    Result := StringReplace(Result, #10, '&#xA;', [rfReplaceAll]);
  if System.Pos(#13, Result) > 0 then
    Result := StringReplace(Result, #13, '&#xD;', [rfReplaceAll]);
end;

function InList(const L: TStringArray; const S: string): Boolean;
var
  X: string;
begin
  for X in L do
    if X = S then
      Exit(True);
  Result := False;
end;

function C14NOptions: TC14NOptions;
begin
  { the defaults of canonicalize() }
  Result.WithComments := False;
  Result.StripText := False;
  Result.RewritePrefixes := False;
  Result.QNameAwareTags := nil;
  Result.QNameAwareAttrs := nil;
  Result.ExcludeAttrs := nil;
  Result.ExcludeTags := nil;
end;

procedure NsAppend(var L: TNsList; const Uri, Prefix: string);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)].Uri := Uri;
  L[High(L)].Prefix := Prefix;
end;

constructor TC14NWriterTarget.Create(Write: TC14NWrite;
  const Options: TC14NOptions);
var
  I: Integer;
begin
  inherited Create;
  FWrite := Write;
  FData := nil;
  FWithComments := Options.WithComments;
  FStripText := Options.StripText;
  FExcludeAttrs := System.Copy(Options.ExcludeAttrs);
  FExcludeTags := System.Copy(Options.ExcludeTags);
  FRewritePrefixes := Options.RewritePrefixes;
  FQNameAwareTags := System.Copy(Options.QNameAwareTags);
  FQNameAwareAttrs := System.Copy(Options.QNameAwareAttrs);
  { the innermost element is at the end of each stack }
  { Stack with globally and newly declared namespaces as (uri, prefix)
    pairs. }
  SetLength(FDeclaredNsStack, 1);
  NsAppend(FDeclaredNsStack[0], 'http://www.w3.org/XML/1998/namespace',
    'xml');
  { Stack with user declared namespace prefixes as (uri, prefix) pairs. }
  FNsStack := nil;
  { with new prefixes the known ones are not needed }
  if not FRewritePrefixes then
  begin
    SetLength(FNsStack, 1);
    for I := 0 to High(NsUris) do
      NsAppend(FNsStack[0], NsUris[I], NsPrefixes[I]);
  end;
  { a place for what is declared at the root }
  SetLength(FNsStack, Length(FNsStack) + 1);
  FPrefixUris := nil;
  FPrefixNames := nil;
  { white space may be stripped at first }
  SetLength(FPreserveSpace, 1);
  FPreserveSpace[0] := False;
  { no element is waiting for its text }
  FPending := False;
  FRootSeen := False;
  FRootDone := False;
  FIgnoredDepth := 0;
end;

function TC14NWriterTarget.Methods: TTargetMethods;
begin
  Result := [tmData, tmStartNs, tmStart, tmEnd, tmComment, tmPI];
end;

function TC14NWriterTarget.ResolvePrefixName(
  const PrefixedName: string): string;
var
  Prefix, Name: string;
  P, I, J: Integer;
begin
  P := System.Pos(':', PrefixedName);
  Prefix := System.Copy(PrefixedName, 1, P - 1);
  Name := System.Copy(PrefixedName, P + 1, MaxInt);
  { the innermost declaration wins }
  for I := High(FNsStack) downto 0 do
    for J := 0 to High(FNsStack[I]) do
      if FNsStack[I][J].Prefix = Prefix then
        Exit('{' + FNsStack[I][J].Uri + '}' + Name);
  raise EPyValueError.Create('Prefix ' + Prefix + ' of QName "' +
    PrefixedName + '" is not declared in scope');
end;

procedure TC14NWriterTarget.QName(const AQName: string;
  out Full, ATag, Uri: string);
var
  Seen: TStringArray;
  I, J, K: Integer;
  Prefix: string;
  Found: Boolean;
begin
  if System.Copy(AQName, 1, 1) = '{' then
  begin
    K := 0;
    { the last bracket ends the namespace }
    for I := Length(AQName) downto 2 do
      if AQName[I] = '}' then
      begin
        K := I;
        Break;
      end;
    if K = 0 then
      raise EPyValueError.Create(
        'not enough values to unpack (expected 2, got 1)');
    Uri := System.Copy(AQName, 2, K - 2);
    ATag := System.Copy(AQName, K + 1, MaxInt);
  end
  else
  begin
    Uri := '';
    ATag := AQName;
  end;
  Seen := nil;
  { a prefix may be declared anew further inside }
  for I := High(FDeclaredNsStack) downto 0 do
    for J := 0 to High(FDeclaredNsStack[I]) do
    begin
      Prefix := FDeclaredNsStack[I][J].Prefix;
      if (FDeclaredNsStack[I][J].Uri = Uri) and not InList(Seen, Prefix) then
      begin
        if Prefix <> '' then
          Full := Prefix + ':' + ATag
        else
          Full := ATag;
        Exit;
      end;
      { this prefix is taken by an inner declaration }
      SetLength(Seen, Length(Seen) + 1);
      Seen[High(Seen)] := Prefix;
    end;
  { Not declared yet => add new declaration. }
  if FRewritePrefixes then
  begin
    Found := False;
    { each namespace gets one new prefix for the whole text }
    for I := 0 to High(FPrefixUris) do
      if FPrefixUris[I] = Uri then
      begin
        Prefix := FPrefixNames[I];
        Found := True;
      end;
    if not Found then
    begin
      Prefix := 'n' + IntToStr(Length(FPrefixUris));
      SetLength(FPrefixUris, Length(FPrefixUris) + 1);
      SetLength(FPrefixNames, Length(FPrefixNames) + 1);
      FPrefixUris[High(FPrefixUris)] := Uri;
      FPrefixNames[High(FPrefixNames)] := Prefix;
    end;
    { noted as declared at the current element }
    NsAppend(FDeclaredNsStack[High(FDeclaredNsStack)], Uri, Prefix);
    Full := Prefix + ':' + ATag;
    Exit;
  end;
  if (Uri = '') and not InList(Seen, '') then
  begin
    { No default namespace declared => no prefix needed. }
    Full := ATag;
    Exit;
  end;
  { the prefix that the text itself uses }
  for I := High(FNsStack) downto 0 do
    for J := 0 to High(FNsStack[I]) do
      if FNsStack[I][J].Uri = Uri then
      begin
        Prefix := FNsStack[I][J].Prefix;
        NsAppend(FDeclaredNsStack[High(FDeclaredNsStack)], Uri, Prefix);
        if Prefix <> '' then
          Full := Prefix + ':' + ATag
        else
          Full := ATag;
        Exit;
      end;
  if Uri = '' then
  begin
    { As soon as a default namespace is defined, anything that has no
      namespace (and thus, no prefix) goes there. }
    Full := ATag;
    Exit;
  end;
  raise EPyValueError.Create('Namespace "' + Uri +
    '" is not declared in scope');
end;

procedure TC14NWriterTarget.Data(const S: string);
begin
  { the contents of excluded elements are dropped }
  if FIgnoredDepth = 0 then
  begin
    SetLength(FData, Length(FData) + 1);
    FData[High(FData)] := S;
  end;
end;

procedure TC14NWriterTarget.Flush;
var
  AData, P: string;
  QNameText: TXmlStr;
begin
  { put the pieces together }
  AData := '';
  for P in FData do
    AData := AData + P;
  FData := nil;
  if FStripText and not FPreserveSpace[High(FPreserveSpace)] then
    AData := Trim(AData);
  { the start tag had to wait for this text }
  if FPending then
  begin
    FPending := False;
    if (AData <> '') and LooksLikePrefixName(AData) then
      QNameText := SomeStr(AData)
    else
      QNameText := NoneStr;
    DoStart(FPendingTag, FPendingAttrs, FPendingNs, QNameText);
    { the text was written together with the tag }
    if QNameText.Has then
      Exit;
  end;
  { no text outside of the root }
  if (AData <> '') and FRootSeen then
    FWrite(EscapeCdataC14N(AData));
end;

procedure TC14NWriterTarget.StartNs(const Prefix, Uri: string);
begin
  if FIgnoredDepth > 0 then
    Exit;
  { we may have to resolve qnames in text content }
  if Length(FData) > 0 then
    Flush;
  NsAppend(FNsStack[High(FNsStack)], Uri, Prefix);
end;

function TC14NWriterTarget.Start(const ATag: string;
  const Attrib: TStringArray): TElement;
begin
  Result := nil;
  { count the depth to find the matching end tag }
  if (FExcludeTags <> nil) and ((FIgnoredDepth > 0) or
    InList(FExcludeTags, ATag)) then
  begin
    Inc(FIgnoredDepth);
    Exit;
  end;
  if Length(FData) > 0 then
    Flush;
  { what this element declares }
  SetLength(FDeclaredNsStack, Length(FDeclaredNsStack) + 1);
  if (FQNameAwareTags <> nil) and InList(FQNameAwareTags, ATag) then
  begin
    { Need to parse text first to see if it requires a prefix
      declaration. }
    FPending := True;
    FPendingTag := ATag;
    FPendingAttrs := System.Copy(Attrib);
    FPendingNs := High(FDeclaredNsStack);
    Exit;
  end;
  DoStart(ATag, Attrib, High(FDeclaredNsStack), NoneStr);
end;

{ names without a namespace are sorted by their name alone }
// sorted(..., key=lambda n: n.split('}', 1))
function SplitKeyLess(const A, B: string): Boolean;
var
  PA, PB: Integer;
  A1, A2, B1, B2: string;
  HasA2, HasB2: Boolean;
begin
  PA := System.Pos('}', A);
  PB := System.Pos('}', B);
  HasA2 := PA > 0;
  HasB2 := PB > 0;
  if HasA2 then
  begin
    A1 := System.Copy(A, 1, PA - 1);
    A2 := System.Copy(A, PA + 1, MaxInt);
  end
  else
    A1 := A;
  if HasB2 then
  begin
    B1 := System.Copy(B, 1, PB - 1);
    B2 := System.Copy(B, PB + 1, MaxInt);
  end
  else
    B1 := B;
  { first the namespace, then the name }
  if A1 <> B1 then
    Exit(A1 < B1);
  if not HasA2 then
    Exit(HasB2);
  if not HasB2 then
    Exit(False);
  Result := A2 < B2;
end;

procedure TC14NWriterTarget.DoStart(const ATag: string;
  const AttrsIn: TStringArray; NewNs: Integer; const QNameText: TXmlStr);
var
  Attrs: TStringArray;
  QNames: TStringArray;
  ResolvedFrom, ResolvedTo: TStringArray;
  Parsed, ParsedTag, ParsedUri: TStringArray;
  QAttrs: TStringArray;
  HasQAttrs: Boolean;
  AttrK, AttrV: TStringArray;
  I, J, N: Integer;
  K, V, T, Q, Full, PTag, PUri, Space: string;
  Line: string;

  procedure AddQName(const S: string);
  begin
    { each name once }
    if not InList(QNames, S) then
    begin
      SetLength(QNames, Length(QNames) + 1);
      QNames[High(QNames)] := S;
    end;
  end;

  function ParsedIndex(const S: string): Integer;
  var
    X: Integer;
  begin
    for X := 0 to High(QNames) do
      if QNames[X] = S then
        Exit(X);
    raise EPyKeyError.Create(PythonReprStr(S));
  end;

  function Resolved(const S: string; out R: string): Boolean;
  var
    X: Integer;
  { text with a prefix, and what it stands for }
  begin
    for X := 0 to High(ResolvedFrom) do
      if ResolvedFrom[X] = S then
      begin
        R := ResolvedTo[X];
        Exit(True);
      end;
    Result := False;
  end;

  procedure AddResolved(const S, R: string);
  var
    Dummy: string;
  begin
    if Resolved(S, Dummy) then
      Exit;
    SetLength(ResolvedFrom, Length(ResolvedFrom) + 1);
    SetLength(ResolvedTo, Length(ResolvedTo) + 1);
    ResolvedFrom[High(ResolvedFrom)] := S;
    ResolvedTo[High(ResolvedTo)] := R;
  end;

begin
  Attrs := nil;
  { leave out the attributes that are not wanted }
  if (FExcludeAttrs <> nil) and (Length(AttrsIn) > 0) then
  begin
    I := 0;
    while I < High(AttrsIn) do
    begin
      if not InList(FExcludeAttrs, AttrsIn[I]) then
      begin
        SetLength(Attrs, Length(Attrs) + 2);
        Attrs[High(Attrs) - 1] := AttrsIn[I];
        Attrs[High(Attrs)] := AttrsIn[I + 1];
      end;
      Inc(I, 2);
    end;
  end
  else
    Attrs := System.Copy(AttrsIn);
  { all names that need a prefix here }
  QNames := nil;
  AddQName(ATag);
  I := 0;
  while I < High(Attrs) do
  begin
    AddQName(Attrs[I]);
    Inc(I, 2);
  end;
  ResolvedFrom := nil;
  ResolvedTo := nil;
  { the text of the element holds a name with a prefix }
  if QNameText.Has then
  begin
    Q := ResolvePrefixName(QNameText.S);
    AddResolved(QNameText.S, Q);
    AddQName(Q);
  end;
  HasQAttrs := False;
  QAttrs := nil;
  { and so may some attributes }
  if (FQNameAwareAttrs <> nil) and (Length(Attrs) > 0) then
  begin
    I := 0;
    while I < High(Attrs) do
    begin
      if InList(FQNameAwareAttrs, Attrs[I]) then
      begin
        SetLength(QAttrs, Length(QAttrs) + 1);
        QAttrs[High(QAttrs)] := Attrs[I];
      end;
      Inc(I, 2);
    end;
    if Length(QAttrs) > 0 then
    begin
      HasQAttrs := True;
      for K in QAttrs do
      begin
        I := 0;
        V := '';
        while I < High(Attrs) do
        begin
          if Attrs[I] = K then
            V := Attrs[I + 1];
          Inc(I, 2);
        end;
        { only what looks like a prefix and a name }
        if LooksLikePrefixName(V) then
        begin
          Q := ResolvePrefixName(V);
          AddResolved(V, Q);
          AddQName(Q);
        end;
      end;
    end;
  end;
  // parsed_qnames = {n: parse_qname(n) for n in sorted(qnames, ...)}
  { a simple sort of the few names }
  for I := 1 to High(QNames) do
  begin
    T := QNames[I];
    J := I - 1;
    while (J >= 0) and SplitKeyLess(T, QNames[J]) do
    begin
      QNames[J + 1] := QNames[J];
      Dec(J);
    end;
    QNames[J + 1] := T;
  end;
  Parsed := nil;
  ParsedTag := nil;
  ParsedUri := nil;
  SetLength(Parsed, Length(QNames));
  SetLength(ParsedTag, Length(QNames));
  SetLength(ParsedUri, Length(QNames));
  { this also notes the namespaces that have to be declared }
  for I := 0 to High(QNames) do
  begin
    QName(QNames[I], Full, PTag, PUri);
    Parsed[I] := Full;
    ParsedTag[I] := PTag;
    ParsedUri[I] := PUri;
  end;
  { new namespace declarations }
  AttrK := nil;
  AttrV := nil;
  N := Length(FDeclaredNsStack[NewNs]);
  if N > 0 then
  begin
    SetLength(AttrK, N);
    SetLength(AttrV, N);
    for I := 0 to N - 1 do
    begin
      if FDeclaredNsStack[NewNs][I].Prefix <> '' then
        AttrK[I] := 'xmlns:' + FDeclaredNsStack[NewNs][I].Prefix
      else
        AttrK[I] := 'xmlns';
      AttrV[I] := FDeclaredNsStack[NewNs][I].Uri;
    end;
    { attr_list.sort() }
    { sorted by name, then by value }
    for I := 1 to N - 1 do
    begin
      K := AttrK[I];
      V := AttrV[I];
      J := I - 1;
      while (J >= 0) and ((AttrK[J] > K) or ((AttrK[J] = K) and
        (AttrV[J] > V))) do
      begin
        AttrK[J + 1] := AttrK[J];
        AttrV[J + 1] := AttrV[J];
        Dec(J);
      end;
      AttrK[J + 1] := K;
      AttrV[J + 1] := V;
    end;
  end;
  if Length(Attrs) > 0 then
  begin
    { sorted(attrs.items()) }
    I := 2;
    while I < High(Attrs) do
    begin
      K := Attrs[I];
      V := Attrs[I + 1];
      J := I - 2;
      while (J >= 0) and (Attrs[J] > K) do
      begin
        Attrs[J + 2] := Attrs[J];
        Attrs[J + 3] := Attrs[J + 1];
        Dec(J, 2);
      end;
      Attrs[J + 2] := K;
      Attrs[J + 3] := V;
      Inc(I, 2);
    end;
    { the attributes follow after the declarations }
    I := 0;
    while I < High(Attrs) do
    begin
      K := Attrs[I];
      V := Attrs[I + 1];
      { the value is a name itself, so write its new prefix }
      if HasQAttrs and InList(QAttrs, K) and Resolved(V, Q) then
        V := Parsed[ParsedIndex(Q)];
      J := ParsedIndex(K);
      SetLength(AttrK, Length(AttrK) + 1);
      SetLength(AttrV, Length(AttrV) + 1);
      { attributes without a namespace never have a prefix }
      if ParsedUri[J] <> '' then
        AttrK[High(AttrK)] := Parsed[J]
      else
        AttrK[High(AttrK)] := ParsedTag[J];
      AttrV[High(AttrV)] := V;
      Inc(I, 2);
    end;
  end;
  { Honour xml:space attributes. }
  Space := '';
  I := 0;
  while I < High(Attrs) do
  begin
    if Attrs[I] = '{http://www.w3.org/XML/1998/namespace}space' then
      Space := Attrs[I + 1];
    Inc(I, 2);
  end;
  SetLength(FPreserveSpace, Length(FPreserveSpace) + 1);
  { counts for this element and all below it }
  if Space <> '' then
    FPreserveSpace[High(FPreserveSpace)] := Space = 'preserve'
  else
    FPreserveSpace[High(FPreserveSpace)] :=
      FPreserveSpace[High(FPreserveSpace) - 1];
  { Write the tag. }
  FWrite('<' + Parsed[ParsedIndex(ATag)]);
  if Length(AttrK) > 0 then
  begin
    Line := '';
    for I := 0 to High(AttrK) do
      Line := Line + ' ' + AttrK[I] + '="' + EscapeAttribC14N(AttrV[I]) +
        '"';
    FWrite(Line);
  end;
  FWrite('>');
  { Write the resolved qname text content. }
  if QNameText.Has then
  begin
    Resolved(QNameText.S, Q);
    FWrite(EscapeCdataC14N(Parsed[ParsedIndex(Q)]));
  end;
  FRootSeen := True;
  { a place for what is declared at the children }
  SetLength(FNsStack, Length(FNsStack) + 1);
end;

function TC14NWriterTarget.EndTag(const ATag: string): TElement;
var
  Full, T, U: string;
begin
  Result := nil;
  { the end of an excluded element or of one inside it }
  if FIgnoredDepth > 0 then
  begin
    Dec(FIgnoredDepth);
    Exit;
  end;
  if Length(FData) > 0 then
    Flush;
  QName(ATag, Full, T, U);
  FWrite('</' + Full + '>');
  { take back all that belongs to this element }
  SetLength(FPreserveSpace, Length(FPreserveSpace) - 1);
  FRootDone := Length(FPreserveSpace) = 1;
  SetLength(FDeclaredNsStack, Length(FDeclaredNsStack) - 1);
  SetLength(FNsStack, Length(FNsStack) - 1);
end;

function TC14NWriterTarget.Comment(const AText: TXmlStr): TElement;
begin
  Result := nil;
  if not FWithComments then
    Exit;
  if FIgnoredDepth > 0 then
    Exit;
  { behind the root each comment has a line of its own }
  if FRootDone then
    FWrite(#10)
  else if FRootSeen and (Length(FData) > 0) then
    Flush;
  FWrite('<!--' + EscapeCdataC14N(AText.S) + '-->');
  { and also in front of it }
  if not FRootSeen then
    FWrite(#10);
end;

function TC14NWriterTarget.PI(const Target: string;
  const AText: TXmlStr): TElement;
begin
  Result := nil;
  if FIgnoredDepth > 0 then
    Exit;
  if FRootDone then
    FWrite(#10)
  else if FRootSeen and (Length(FData) > 0) then
    Flush;
  if AText.S <> '' then
    FWrite('<?' + Target + ' ' + EscapeCdataC14N(AText.S) + '?>')
  else
    FWrite('<?' + Target + '?>');
  if not FRootSeen then
    FWrite(#10);
end;

type
  { writes to a stream, or collects the text }
  TC14NSink = class
    Output: TTextIOBase;
    Text: string;
    procedure Write(const S: string);
  end;

procedure TC14NSink.Write(const S: string);
begin
  if Output <> nil then
    Output.Write(S)
  else
    Text := Text + S;
end;

function Canonicalize(const XmlData: string;
  const Options: TC14NOptions): string;
begin
  Result := Canonicalize(XmlData, Options, nil);
end;

function Canonicalize(const XmlData: string; const Options: TC14NOptions;
  Output: TTextIOBase): string;
var
  Sink: TC14NSink;
  Target: TC14NWriterTarget;
  P: TXMLParser;
begin
  Sink := TC14NSink.Create;
  Sink.Output := Output;
  Target := TC14NWriterTarget.Create(@Sink.Write, Options);
  P := TXMLParser.Create(Target);
  try
    { the target writes while the text is parsed }
    P.Feed(XmlData);
    P.Close;
    Result := Sink.Text;
  finally
    P.Free;
    Target.Free;
    Sink.Free;
  end;
end;

function CanonicalizeFile(const FileName: string;
  const Options: TC14NOptions; Output: TTextIOBase): string;
var
  Sink: TC14NSink;
  Target: TC14NWriterTarget;
  P: TXMLParser;
  Tree: TElementTree;
begin
  Sink := TC14NSink.Create;
  Sink.Output := Output;
  Target := TC14NWriterTarget.Create(@Sink.Write, Options);
  P := TXMLParser.Create(Target);
  try
    { the tree is empty, since the target makes no elements }
    Tree := Parse(FileName, P);
    Tree.Free;
    Result := Sink.Text;
  finally
    P.Free;
    Target.Free;
    Sink.Free;
  end;
end;

{ ==== the functions ==== }

function XML(const Text: string; AParser: TXMLParser): TElement;
var
  P: TXMLParser;
begin
  P := AParser;
  { a parser for this call only }
  if P = nil then
    P := TXMLParser.Create;
  try
    P.Feed(Text);
    Result := P.Close;
  finally
    { the one of the caller stays }
    if AParser = nil then
      P.Free;
  end;
end;

function XMLBytes(const Text: RawByteString; AParser: TXMLParser): TElement;
var
  P: TXMLParser;
begin
  P := AParser;
  if P = nil then
    P := TXMLParser.Create;
  try
    P.FeedBytes(Text);
    Result := P.Close;
  finally
    if AParser = nil then
      P.Free;
  end;
end;

function FromString(const Text: string; AParser: TXMLParser): TElement;
begin
  Result := XML(Text, AParser);
end;

function XMLID(const Text: string; out Ids: TStringArray;
  out IdElements: TElementArray; AParser: TXMLParser): TElement;
var
  All: TElementArray;
  E: TElement;
  Id: string;
  I: Integer;
  Found: Boolean;
begin
  Result := XML(Text, AParser);
  Ids := nil;
  IdElements := nil;
  All := Result.Iter;
  for E in All do
  begin
    Id := E.Get('id');
    if Id <> '' then
    { the last element with an id counts }
    begin
      Found := False;
      for I := 0 to High(Ids) do
        if Ids[I] = Id then
        begin
          IdElements[I] := E;
          Found := True;
        end;
      if not Found then
      begin
        SetLength(Ids, Length(Ids) + 1);
        SetLength(IdElements, Length(IdElements) + 1);
        Ids[High(Ids)] := Id;
        IdElements[High(IdElements)] := E;
      end;
    end;
  end;
end;

function FromStringList(const Sequence: array of string;
  AParser: TXMLParser): TElement;
var
  P: TXMLParser;
  T: string;
begin
  P := AParser;
  if P = nil then
    P := TXMLParser.Create;
  try
    { the text may be cut at any place }
    for T in Sequence do
      P.Feed(T);
    Result := P.Close;
  finally
    if AParser = nil then
      P.Free;
  end;
end;

initialization
  InitNamespaceMap;
finalization
  { may be nil, which is fine }
  LooksLikePrefixNameRe.Free;
end.
