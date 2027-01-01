unit Minidom;

{ Minidom - Free Pascal port of Python's xml.dom and xml.dom.minidom.

  Translated in source order (CPython v3.12.13): Lib/xml/dom/__init__.py
  (the node type and error constants, DOMException and its subclasses,
  UserDataHandler, the namespaces), minicompat.py (NodeList), minidom.py
  (Node, DocumentFragment, Attr, NamedNodeMap, TypeInfo, Element,
  Childless, ProcessingInstruction, CharacterData, Text, Comment,
  CDATASection, ReadOnlySequentialNamedNodeMap, DocumentType, Entity,
  Notation, DOMImplementation, ElementInfo, Document, _clone_node,
  _nssplit, parse, parseString, getDOMImplementation) and expatbuilder.py
  (ElementInfo, ExpatBuilder and ExpatBuilderNS with the namespaces
  mixin, InternalSubsetExtractor, parse, parseString) with the defaults of
  xmlbuilder.Options, the filters of a builder, FragmentBuilder and
  parseFragment; of xmlbuilder.py Options, DOMBuilderFilter and
  DocumentLS; NodeFilter.py and domreg.py. DOMBuilder and the rest of
  xmlbuilder.py are in the unit XmlBuilder, pulldom is in PullDom.

  Adaptations:
  - Python's dynamic attributes are fields of TDomNode; a string that can
    be None is a TXmlStr of the Expat unit.
  - A node made by a Document's create* method, or by a clone or import
    into it, belongs to the Document and is freed with it; unlink only
    cuts the links, as in Python. A node made with its constructor
    belongs to the caller.
  - The _attrs and _attrsNS dicts are ordered maps of their own; a
    namespace key (uri, localName) is one string.
  - repr() of a node has no address: '<DOM Element: a>'.
  - parse and parseString take a file name, a TStream, a string or a
    byte string (ParseStringBytes); the parser argument is not taken.
    The caller owns the document. The unit PullDom has the two with a
    parser of xml.sax. The Options of the builder are a record.
  - A fragment of parseFragment belongs to the document of its context.
  - getDOMImplementation of xml.dom is FindDOMImplementation;
    GetDOMImplementation is that of minidom. A factory is a function.
  - An attribute whose value is None (xmlns="" from the namespace
    builder) has ValueNone: its nodeValue is None, and its value,
    getAttribute and its Text child read ''.
  - ElementInfo.isIdNS raises the TypeError of its two missing
    arguments, as minidom's calls to it do. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, Expat;

const
  { xml.dom.Node }
  ELEMENT_NODE = 1;
  ATTRIBUTE_NODE = 2;
  TEXT_NODE = 3;
  CDATA_SECTION_NODE = 4;
  ENTITY_REFERENCE_NODE = 5;
  ENTITY_NODE = 6;
  PROCESSING_INSTRUCTION_NODE = 7;
  COMMENT_NODE = 8;
  DOCUMENT_NODE = 9;
  DOCUMENT_TYPE_NODE = 10;
  DOCUMENT_FRAGMENT_NODE = 11;
  NOTATION_NODE = 12;

  INDEX_SIZE_ERR = 1;
  DOMSTRING_SIZE_ERR = 2;
  HIERARCHY_REQUEST_ERR = 3;
  WRONG_DOCUMENT_ERR = 4;
  INVALID_CHARACTER_ERR = 5;
  NO_DATA_ALLOWED_ERR = 6;
  NO_MODIFICATION_ALLOWED_ERR = 7;
  NOT_FOUND_ERR = 8;
  NOT_SUPPORTED_ERR = 9;
  INUSE_ATTRIBUTE_ERR = 10;
  INVALID_STATE_ERR = 11;
  SYNTAX_ERR = 12;
  INVALID_MODIFICATION_ERR = 13;
  NAMESPACE_ERR = 14;
  INVALID_ACCESS_ERR = 15;
  VALIDATION_ERR = 16;

  { NodeFilter; the bit of a node type N is 1 shl (N - 1) }
  FILTER_ACCEPT = 1;
  FILTER_REJECT = 2;
  FILTER_SKIP = 3;
  FILTER_INTERRUPT = 4;
  SHOW_ALL = LongWord($FFFFFFFF);
  SHOW_ELEMENT = $00000001;
  SHOW_ATTRIBUTE = $00000002;
  SHOW_TEXT = $00000004;
  SHOW_CDATA_SECTION = $00000008;
  SHOW_ENTITY_REFERENCE = $00000010;
  SHOW_ENTITY = $00000020;
  SHOW_PROCESSING_INSTRUCTION = $00000040;
  SHOW_COMMENT = $00000080;
  SHOW_DOCUMENT = $00000100;
  SHOW_DOCUMENT_TYPE = $00000200;
  SHOW_DOCUMENT_FRAGMENT = $00000400;
  SHOW_NOTATION = $00000800;

  { UserDataHandler }
  NODE_CLONED = 1;
  NODE_IMPORTED = 2;
  NODE_DELETED = 3;
  NODE_RENAMED = 4;

  XML_NAMESPACE = 'http://www.w3.org/XML/1998/namespace';
  XMLNS_NAMESPACE = 'http://www.w3.org/2000/xmlns/';
  XHTML_NAMESPACE = 'http://www.w3.org/1999/xhtml';

type
  { ==== xml.dom exceptions ==== }
  EDOMException = class(EPyError)
  public
    function Code: Integer; virtual; abstract;
  end;
  EIndexSizeErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EDomstringSizeErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EHierarchyRequestErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EWrongDocumentErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EInvalidCharacterErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ENoDataAllowedErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ENoModificationAllowedErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ENotFoundErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ENotSupportedErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EInuseAttributeErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EInvalidStateErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ESyntaxErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EInvalidModificationErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  ENamespaceErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EInvalidAccessErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;
  EValidationErr = class(EDOMException)
    function Code: Integer; override;
    function PyName: string; override;
  end;

  TDomNode = class;
  TDocument = class;
  TElement = class;
  TAttr = class;

  TUserDataHandler = class
  public
    procedure Handle(Operation: Integer; const Key: string; Data: TObject;
      Src, Dst: TDomNode); virtual;
  end;

  { minicompat.NodeList; nil for the EmptyNodeList of a childless node }
  TNodeList = class(TFPList)
  private
    function GetNode(I: Integer): TDomNode;
  public
    function Item(Index: Integer): TDomNode;
    function Length: Integer;
    function IndexOfNode(N: TDomNode): Integer;
    property Nodes[I: Integer]: TDomNode read GetNode; default;
  end;

  { an ordered dict of attributes by a string key }
  TAttrMap = class
  private
    FKeys: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Count: Integer;
    function Find(const Key: string): TAttr;
    procedure Put(const Key: string; A: TAttr);
    procedure Delete(const Key: string);
    function KeyAt(I: Integer): string;
    function ValueAt(I: Integer): TAttr;
  end;

  TUserData = record
    Key: string;
    Data: TObject;
    Handler: TUserDataHandler;
  end;

  { xml.dom.minidom.Node }
  TDomNode = class
  protected
    FNodeName: TXmlStr;
    FUserData: array of TUserData;
    function ChildNodeTypes: TIntArray; virtual;
    function GetNodeName: TXmlStr; virtual;
    procedure SetNodeName(const V: TXmlStr); virtual;
    function GetNodeValue: TXmlStr; virtual;
    procedure SetNodeValue(const V: TXmlStr); virtual;
    function GetLocalName: TXmlStr; virtual;
  public
    NodeType: Integer;
    NamespaceURI: TXmlStr;
    ParentNode: TDomNode;
    OwnerDocument: TDocument;
    NextSibling: TDomNode;
    PreviousSibling: TDomNode;
    Prefix: TXmlStr;
    ChildNodes: TNodeList;
    constructor Create; virtual;
    destructor Destroy; override;
    { repr() }
    function Repr: string; virtual;
    function ToXml(const Encoding: string = ''; HasEncoding: Boolean = False;
      Standalone: Integer = -1): RawByteString;
    function ToPrettyXml(const Indent: string = #9; const Newl: string = #10;
      const Encoding: string = ''; HasEncoding: Boolean = False;
      Standalone: Integer = -1): RawByteString;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); virtual;
    function HasChildNodes: Boolean; virtual;
    function FirstChild: TDomNode; virtual;
    function LastChild: TDomNode; virtual;
    function InsertBefore(NewChild, RefChild: TDomNode): TDomNode; virtual;
    function AppendChild(Node: TDomNode): TDomNode; virtual;
    function ReplaceChild(NewChild, OldChild: TDomNode): TDomNode; virtual;
    function RemoveChild(OldChild: TDomNode): TDomNode; virtual;
    procedure Normalize; virtual;
    function CloneNode(Deep: Boolean): TDomNode; virtual;
    function IsSupported(const Feature: string; const AVersion: TXmlStr):
      Boolean; virtual;
    function IsSameNode(Other: TDomNode): Boolean;
    function GetInterface(const Feature: string): TDomNode;
    function GetUserData(const Key: string): TObject;
    function SetUserData(const Key: string; Data: TObject;
      Handler: TUserDataHandler): TObject;
    procedure CallUserDataHandler(Operation: Integer; Src, Dst: TDomNode);
    procedure Unlink; virtual;
    function Attributes: TObject; virtual;
    property NodeName: TXmlStr read GetNodeName write SetNodeName;
    property NodeValue: TXmlStr read GetNodeValue write SetNodeValue;
    property LocalName: TXmlStr read GetLocalName;
  end;

  TDocumentFragment = class(TDomNode)
  protected
    function ChildNodeTypes: TIntArray; override;
  public
    constructor Create; override;
  end;

  TTypeInfo = class
  public
    Namespace, Name: TXmlStr;
    constructor Create(const ANamespace, AName: TXmlStr);
    function Repr: string;
  end;

  TElementInfo = class
  public
    TagName: string;
    constructor Create(const AName: string);
    function GetAttributeType(const AName: string): TTypeInfo; virtual;
    function GetAttributeTypeNS(const ANamespaceURI,
      ALocalName: TXmlStr): TTypeInfo; virtual;
    function IsElementContent: Boolean; virtual;
    function IsEmpty: Boolean; virtual;
    function IsId(const AName: string): Boolean; virtual;
    function IsIdNS(const ANamespaceURI, ALocalName: TXmlStr): Boolean;
      virtual;
  end;

  TText = class;

  TAttr = class(TDomNode)
  protected
    FValue: string;
    FHasLocalName: Boolean;
    FLocalName: TXmlStr;
    function ChildNodeTypes: TIntArray; override;
    function GetNodeName: TXmlStr; override;
    procedure SetNodeName(const V: TXmlStr); override;
    function GetNodeValue: TXmlStr; override;
    procedure SetNodeValue(const V: TXmlStr); override;
    function GetLocalName: TXmlStr; override;
    procedure SetValue(const V: string);
    procedure SetPrefix(const V: TXmlStr);
    function GetName: string;
    procedure SetName(const V: string);
  public
    { the Text child that the attribute makes, which belongs to it }
    FOwnText: TText;
    { the value is None (a namespace undeclaration, xmlns="", from the
      builder); Value then reads '' }
    ValueNone: Boolean;
    OwnerElement: TElement;
    Specified: Boolean;
    IsIdFlag: Boolean;
    constructor CreateAttr(const QName: string; const ANamespaceURI: TXmlStr;
      const ALocalName: TXmlStr; const APrefix: TXmlStr);
    constructor Create; override;
    destructor Destroy; override;
    procedure Unlink; override;
    function IsId: Boolean;
    function SchemaType: TTypeInfo;
    property Value: string read FValue write SetValue;
    property Name: string read GetName write SetName;
    property AttrPrefix: TXmlStr read Prefix write SetPrefix;
  end;

  TNamedNodeMap = class
  private
    FAttrs, FAttrsNS: TAttrMap;
    FOwnerElement: TElement;
  public
    constructor Create(AAttrs, AAttrsNS: TAttrMap; AOwnerElement: TElement);
    function Length: Integer;
    function Item(Index: Integer): TAttr;
    { items(): the names and the values }
    function Keys: TStringArray;
    function Values: TFPList;
    function Contains(const Name: string): Boolean;
    function ContainsNS(const NamespaceURI: TXmlStr;
      const ALocalName: string): Boolean;
    function Get(const Name: string): TAttr;
    { __getitem__ }
    function GetItem(const Name: string): TAttr;
    function GetItemNS(const NamespaceURI: TXmlStr;
      const ALocalName: string): TAttr;
    { __setitem__ with a str }
    procedure SetItem(const Name, Value: string);
    function GetNamedItem(const Name: string): TAttr;
    function GetNamedItemNS(const NamespaceURI: TXmlStr;
      const ALocalName: string): TAttr;
    function RemoveNamedItem(const Name: string): TAttr;
    function RemoveNamedItemNS(const NamespaceURI: TXmlStr;
      const ALocalName: string): TAttr;
    function SetNamedItem(Node: TDomNode): TAttr;
    function SetNamedItemNS(Node: TDomNode): TAttr;
    { __delitem__ }
    procedure DelItem(const Name: string);
  end;

  TElement = class(TDomNode)
  protected
    FHasLocalName: Boolean;
    FLocalName: TXmlStr;
    function ChildNodeTypes: TIntArray; override;
    function GetLocalName: TXmlStr; override;
    procedure EnsureAttributes;
  public
    TagName: string;
    FAttrs, FAttrsNS: TAttrMap;
    MagicIdNodes: Integer;
    FMap: TNamedNodeMap;
    constructor CreateElement(const ATagName: string;
      const ANamespaceURI: TXmlStr; const APrefix: TXmlStr;
      const ALocalName: TXmlStr);
    constructor Create; override;
    destructor Destroy; override;
    procedure Unlink; override;
    function GetAttribute(const AttName: string): string;
    function GetAttributeNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string): string;
    procedure SetAttribute(const AttName, Value: string);
    procedure SetAttributeNS(const ANamespaceURI: TXmlStr;
      const QualifiedName, Value: string);
    function GetAttributeNode(const AttrName: string): TAttr;
    function GetAttributeNodeNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string): TAttr;
    function SetAttributeNode(Attr: TAttr): TAttr;
    function SetAttributeNodeNS(Attr: TAttr): TAttr;
    procedure RemoveAttribute(const Name: string);
    procedure RemoveAttributeNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string);
    function RemoveAttributeNode(Node: TAttr): TAttr;
    function HasAttribute(const Name: string): Boolean;
    function HasAttributeNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string): Boolean;
    { the caller frees the list, not the nodes }
    function GetElementsByTagName(const Name: string): TNodeList;
    function GetElementsByTagNameNS(const ANamespaceURI, ALocalName: string):
      TNodeList;
    function Repr: string; override;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
    { the NamedNodeMap of the element, which belongs to it }
    function Attributes: TObject; override;
    function AttributeMap: TNamedNodeMap;
    function HasAttributes: Boolean;
    procedure SetIdAttribute(const Name: string);
    procedure SetIdAttributeNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string);
    procedure SetIdAttributeNode(IdAttr: TAttr);
  end;

  { Childless }
  TChildless = class(TDomNode)
  public
    constructor Create; override;
    function FirstChild: TDomNode; override;
    function LastChild: TDomNode; override;
    function AppendChild(Node: TDomNode): TDomNode; override;
    function HasChildNodes: Boolean; override;
    function InsertBefore(NewChild, RefChild: TDomNode): TDomNode; override;
    function RemoveChild(OldChild: TDomNode): TDomNode; override;
    procedure Normalize; override;
    function ReplaceChild(NewChild, OldChild: TDomNode): TDomNode; override;
  end;

  TProcessingInstruction = class(TChildless)
  protected
    function GetNodeValue: TXmlStr; override;
    procedure SetNodeValue(const V: TXmlStr); override;
    function GetNodeName: TXmlStr; override;
    procedure SetNodeName(const V: TXmlStr); override;
  public
    Target, Data: string;
    constructor CreatePI(const ATarget, AData: string);
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
  end;

  TCharacterData = class(TChildless)
  protected
    FData: string;
    function GetNodeValue: TXmlStr; override;
    procedure SetNodeValue(const V: TXmlStr); override;
    function PyClassName: string; virtual;
  public
    function Length: Integer;
    function Repr: string; override;
    function SubstringData(Offset, Count: Integer): string;
    procedure AppendData(const Arg: string);
    procedure InsertData(Offset: Integer; const Arg: string);
    procedure DeleteData(Offset, Count: Integer);
    procedure ReplaceData(Offset, Count: Integer; const Arg: string);
    property Data: string read FData write FData;
  end;

  TText = class(TCharacterData)
  protected
    function PyClassName: string; override;
  public
    constructor Create; override;
    function SplitText(Offset: Integer): TText;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
    function WholeText: string;
    function ReplaceWholeText(const Content: string): TText;
    function IsWhitespaceInElementContent: Boolean;
  end;

  TComment = class(TCharacterData)
  protected
    function PyClassName: string; override;
  public
    constructor CreateComment(const AData: string);
    constructor Create; override;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
  end;

  TCDATASection = class(TText)
  protected
    function PyClassName: string; override;
  public
    constructor Create; override;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
  end;

  TReadOnlySequentialNamedNodeMap = class
  public
    Seq: TNodeList;
    constructor Create;
    destructor Destroy; override;
    function Length: Integer;
    function GetNamedItem(const Name: string): TDomNode;
    function GetNamedItemNS(const ANamespaceURI: TXmlStr;
      const ALocalName: string): TDomNode;
    function GetItem(const Name: string): TDomNode;
    function Item(Index: Integer): TDomNode;
    procedure RemoveNamedItem(const Name: string);
    procedure SetNamedItem(Node: TDomNode);
  end;

  TDocumentType = class(TChildless)
  public
    Name, PublicId, SystemId, InternalSubset: TXmlStr;
    Entities, Notations: TReadOnlySequentialNamedNodeMap;
    constructor CreateDocType(const QualifiedName: TXmlStr);
    destructor Destroy; override;
    function CloneNode(Deep: Boolean): TDomNode; override;
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
  end;

  TEntity = class(TDomNode)
  public
    NotationName, PublicId, SystemId: TXmlStr;
    ActualEncoding, Encoding, Version: TXmlStr;
    constructor CreateEntity(const AName: string; const APublicId,
      ASystemId, ANotation: TXmlStr);
    function AppendChild(NewChild: TDomNode): TDomNode; override;
    function InsertBefore(NewChild, RefChild: TDomNode): TDomNode; override;
    function RemoveChild(OldChild: TDomNode): TDomNode; override;
    function ReplaceChild(NewChild, OldChild: TDomNode): TDomNode; override;
  end;

  TNotation = class(TChildless)
  public
    PublicId, SystemId: TXmlStr;
    constructor CreateNotation(const AName: string; const APublicId,
      ASystemId: TXmlStr);
  end;

  TDOMImplementation = class
  public
    function HasFeature(const Feature: string; const AVersion: TXmlStr):
      Boolean; virtual;
    { the caller owns the document }
    function CreateDocument(const ANamespaceURI, QualifiedName: TXmlStr;
      Doctype: TDocumentType): TDocument;
    { the caller owns the doctype until a document takes it }
    function CreateDocumentType(const QualifiedName: TXmlStr;
      const APublicId, ASystemId: TXmlStr): TDocumentType;
    function GetInterface(const Feature: string): TDOMImplementation;
  end;

  TDocument = class(TDomNode)
  protected
    FOwned: TObjectList;
    FIdCache: TStringList;
    FIdSearchStack: TFPList;
    FHasSearchStack: Boolean;
    function ChildNodeTypes: TIntArray; override;
    procedure ClearIdCache;
    function Own(N: TDomNode): TDomNode;
  public
    Doctype: TDocumentType;
    ElemInfo: TStringList;
    Implementation_: TDOMImplementation;
    ActualEncoding, Encoding, Version, DocumentURI: TXmlStr;
    Standalone: Integer;
    StrictErrorChecking: Boolean;
    MagicIdCount: Integer;
    constructor Create; override;
    destructor Destroy; override;
    function Repr: string; override;
    function GetElemInfo(Element: TElement): TElementInfo;
    function AppendChild(Node: TDomNode): TDomNode; override;
    function RemoveChild(OldChild: TDomNode): TDomNode; override;
    function DocumentElement: TElement;
    procedure Unlink; override;
    function CloneNode(Deep: Boolean): TDomNode; override;
    function CreateDocumentFragment: TDocumentFragment;
    function CreateElement(const ATagName: string): TElement;
    function CreateTextNode(const AData: string): TText;
    function CreateCDATASection(const AData: string): TCDATASection;
    function CreateComment(const AData: string): TComment;
    function CreateProcessingInstruction(const ATarget, AData: string):
      TProcessingInstruction;
    function CreateAttribute(const QName: string): TAttr;
    function CreateElementNS(const ANamespaceURI: TXmlStr;
      const QualifiedName: string): TElement;
    function CreateAttributeNS(const ANamespaceURI: TXmlStr;
      const QualifiedName: string): TAttr;
    function CreateEntity(const AName: string; const APublicId, ASystemId,
      ANotationName: TXmlStr): TEntity;
    function CreateNotation(const AName: string; const APublicId,
      ASystemId: TXmlStr): TNotation;
    { the document owns a node it is given to keep }
    procedure Adopt(N: TDomNode);
    function GetElementById(const Id: string): TElement;
    function GetElementsByTagName(const Name: string): TNodeList;
    function GetElementsByTagNameNS(const ANamespaceURI, ALocalName: string):
      TNodeList;
    function IsSupported(const Feature: string; const AVersion: TXmlStr):
      Boolean; override;
    function ImportNode(Node: TDomNode; Deep: Boolean): TDomNode;
    procedure WriteXmlDoc(Writer: TTextIOBase; const Indent, AddIndent,
      Newl: string; const AEncoding: string; HasEncoding: Boolean;
      AStandalone: Integer);
    procedure WriteXml(Writer: TTextIOBase; const Indent: string = '';
      const AddIndent: string = ''; const Newl: string = ''); override;
    function RenameNode(N: TDomNode; const ANamespaceURI: TXmlStr;
      const Name: string): TDomNode;
    { DocumentLS of xmlbuilder.py: async_ is always False, and abort(),
      load() and loadXML() raise the NotImplementedError }
    function GetAsync: Boolean;
    procedure SetAsync(Flag: Boolean);
    procedure Abort;
    procedure Load(const Uri: string);
    procedure LoadXML(const Source: string);
    { the text of a node of this document; nil is the document }
    function SaveXML(Snode: TDomNode): string;
  end;

function XStr(const S: string): TXmlStr;
function XNone: TXmlStr;
function NsSplit(const QualifiedName: string; out APrefix: TXmlStr): string;
function GetDOMImplementation: TDOMImplementation; overload;

type
  { a feature and its version, which can be None }
  TDomFeature = record
    Name: string;
    Version: TXmlStr;
  end;
  TDomFeatures = array of TDomFeature;
  TDOMFactory = function: TDOMImplementation;

{ nil when one of the features is not there }
function GetDOMImplementation(const Features: TDomFeatures):
  TDOMImplementation; overload;
function GetDOMImplementation(const Features: string): TDOMImplementation;
  overload;

{ ==== domreg.py ==== }

{ 'XML 1.0 Traversal' as the features XML with 1.0, and Traversal }
function ParseFeatureString(const S: string): TDomFeatures;
procedure RegisterDOMImplementation(const Name: string;
  Factory: TDOMFactory);
{ xml.dom.getDOMImplementation(name, features); '' is None }
function FindDOMImplementation(const Name: string;
  const Features: TDomFeatures): TDOMImplementation; overload;
function FindDOMImplementation(const Name: string = '';
  const Features: string = ''): TDOMImplementation; overload;

function CloneNodeTo(Node: TDomNode; Deep: Boolean;
  NewOwnerDocument: TDocument): TDomNode;

{ ==== expatbuilder.py ==== }

type
  { NodeFilter.NodeFilter }
  TNodeFilter = class
  public
    { raises the NotImplementedError }
    function AcceptNode(Node: TDomNode): Integer; virtual;
  end;

  { xmlbuilder.DOMBuilderFilter: both give one of the FILTER_ constants }
  TDOMBuilderFilter = class
  public
    WhatToShow: LongWord;
    constructor Create;
    { an element is complete }
    function AcceptNode(Element: TDomNode): Integer; virtual;
    { an element begins; asked only without namespaces, as in Python }
    function StartContainer(Element: TDomNode): Integer; virtual;
  end;

  { xmlbuilder.Options, with its defaults. Only those of the first group
    change what the builder does, as in Python. }
  TBuilderOptions = record
    Namespaces: Boolean;
    NamespaceDeclarations: Boolean;
    Entities: Boolean;
    WhitespaceInElementContent: Boolean;
    CdataSections: Boolean;
    Comments: Boolean;
    { nil is None; the caller owns it }
    Filter: TDOMBuilderFilter;

    Validation: Boolean;
    ExternalParameterEntities: Boolean;
    ExternalGeneralEntities: Boolean;
    ExternalDtdSubset: Boolean;
    ValidateIfSchema: Boolean;
    Validate: Boolean;
    DatatypeNormalization: Boolean;
    CreateEntityRefNodes: Boolean;
    CharsetOverridesXmlEncoding: Boolean;
    Infoset: Boolean;
    SupportedMediatypesOnly: Boolean;
  end;

  { expatbuilder.ElementInfo }
  TAttrInfo = record
    Name, AType: TXmlStr;
    Default: TXmlStr;
    Required: Integer;
  end;

  TBuilderElementInfo = class(TElementInfo)
  public
    AttrInfo: array of TAttrInfo;
    HasModel: Boolean;
    Model: TXmlContent;
    constructor CreateInfo(const AName: string; AHasModel: Boolean;
      const AModel: TXmlContent);
    function GetAttributeType(const AName: string): TTypeInfo; override;
    function GetAttributeTypeNS(const ANamespaceURI,
      ALocalName: TXmlStr): TTypeInfo; override;
    function IsElementContent: Boolean; override;
    function IsEmpty: Boolean; override;
    function IsId(const AName: string): Boolean; override;
    function IsIdNS(const ANamespaceURI, ALocalName: TXmlStr): Boolean;
      override;
  end;

  EParseEscape = class(Exception);

  { ExpatBuilder, and ExpatBuilderNS when Options.Namespaces }
  TExpatBuilder = class
  protected
    FOptions: TBuilderOptions;
    FParser: TExpatParser;
    FCdata, FCdataContinue: Boolean;
    { _elem_info: of the document that the builder made }
    FElemInfo: TStringList;
    { _finish_end_element = id: nothing is to be done at the end }
    FNoFinishEnd: Boolean;
    FCrutches: TObjectList;
    FNsOrderedPrefixes: array of record
      Prefix, Uri: TXmlStr;
    end;
    { FilterVisibilityController }
    function FilterResult(Value: Integer; const What: string): Integer;
    function FilterStartContainer(Node: TDomNode): Integer;
    function FilterAcceptNode(Node: TDomNode): Integer;
    procedure FinishStartElement(Node: TDomNode);
    function CreateParser: TExpatParser; virtual;
    procedure Install(Parser: TExpatParser); virtual;
    procedure SetupSubset(const Buffer: RawByteString; IsStr: Boolean);
    procedure FinishEndElement(Node: TDomNode);
    procedure HandleWhiteTextNodes(Node: TDomNode; Info: TElementInfo);
    { the handlers }
    procedure StartDoctypeDeclHandler(const DoctypeName, SystemId,
      PublicId: TXmlStr; HasInternalSubset: Integer); virtual;
    procedure EndDoctypeDeclHandler; virtual;
    procedure PIHandler(const Target: string; const Data: TXmlStr);
    procedure CharacterDataHandlerCdata(const Data: string);
    procedure CharacterDataHandler(const Data: string);
    procedure EntityDeclHandler(const EntityName: TXmlStr;
      IsParameterEntity: Integer; const Value, Base, SystemId, PublicId,
      NotationName: TXmlStr);
    procedure NotationDeclHandler(const NotationName, Base, SystemId,
      PublicId: TXmlStr);
    procedure CommentHandler(const Data: TXmlStr);
    procedure StartCdataSectionHandler;
    procedure EndCdataSectionHandler;
    function ExternalEntityRefHandler(const Context, Base, SystemId,
      PublicId: TXmlStr): Integer; virtual;
    procedure FirstElementHandler(const Name: string;
      const Attributes: TStringArray);
    procedure StartElementHandler(const Name: string;
      const Attributes: TStringArray); virtual;
    procedure EndElementHandler(const Name: string); virtual;
    procedure ElementDeclHandler(const Name: TXmlStr;
      const Model: TXmlContent);
    procedure AttlistDeclHandler(const Elem, Name: TXmlStr;
      const AType, ADefault: TXmlStr; Required: Integer);
    procedure XmlDeclHandler(const Version, Encoding: TXmlStr;
      Standalone: Integer);
    procedure StartNamespaceDeclHandler(const Prefix, Uri: TXmlStr);
  public
    Document: TDocument;
    CurNode: TDomNode;
    constructor Create; overload;
    constructor Create(const Options: TBuilderOptions); overload;
    destructor Destroy; override;
    function GetParser: TExpatParser;
    procedure Reset; virtual;
    { the caller owns the document }
    function ParseFile(F: TStream): TDocument; virtual;
    function ParseString(const S: string): TDocument; virtual;
    function ParseStringBytes(const S: RawByteString): TDocument; virtual;
  end;

  TInternalSubsetExtractor = class(TExpatBuilder)
  protected
    FSubset: TStringList;
    FHasSubset: Boolean;
    FSubsetText: string;
    procedure Install(Parser: TExpatParser); override;
    procedure StartDoctypeDeclHandler(const DoctypeName, SystemId,
      PublicId: TXmlStr; HasInternalSubset: Integer); override;
    procedure EndDoctypeDeclHandler; override;
    procedure StartElementHandler(const Name: string;
      const Attributes: TStringArray); override;
    procedure SubsetDefaultHandler(const Data: string);
  public
    destructor Destroy; override;
    function GetSubset: TXmlStr;
    function ParseString(const S: string): TDocument; override;
    function ParseStringBytes(const S: RawByteString): TDocument; override;
  end;

  { FragmentBuilder, and FragmentBuilderNS when Options.Namespaces }
  TFragmentBuilder = class(TExpatBuilder)
  private
    FSource: RawByteString;
    FSourceIsStr: Boolean;
    function GetDeclarations: string;
    function DoParse(const S: RawByteString; IsStr: Boolean):
      TDocumentFragment;
  protected
    function ExternalEntityRefHandler(const AContext, Base, SystemId,
      PublicId: TXmlStr): Integer; override;
  public
    OriginalDocument: TDocument;
    Context: TDomNode;
    { borrowed from OriginalDocument }
    Fragment: TDocumentFragment;
    constructor CreateFragment(AContext: TDomNode); overload;
    constructor CreateFragment(AContext: TDomNode;
      const Options: TBuilderOptions); overload;
    procedure Reset; override;
    { the fragment belongs to the document of the context }
    function ParseFragmentFile(F: TStream): TDocumentFragment;
    function ParseFragmentString(const S: string): TDocumentFragment;
    function ParseFragmentBytes(const S: RawByteString): TDocumentFragment;
  end;

function DefaultBuilderOptions: TBuilderOptions;
{ expatbuilder.parseFragment and parseFragmentString }
function ParseFragment(const FileName: string; Context: TDomNode;
  Namespaces: Boolean = True): TDocumentFragment; overload;
function ParseFragment(F: TStream; Context: TDomNode;
  Namespaces: Boolean = True): TDocumentFragment; overload;
function ParseFragmentString(const S: string; Context: TDomNode;
  Namespaces: Boolean = True): TDocumentFragment;
function ParseFragmentBytes(const S: RawByteString; Context: TDomNode;
  Namespaces: Boolean = True): TDocumentFragment;
{ expatbuilder.parse and parseString; the caller owns the document }
function ExpatParse(const FileName: string; Namespaces: Boolean = True):
  TDocument; overload;
function ExpatParse(F: TStream; Namespaces: Boolean = True): TDocument;
  overload;
function ExpatParseString(const S: string; Namespaces: Boolean = True):
  TDocument;
function ExpatParseStringBytes(const S: RawByteString;
  Namespaces: Boolean = True): TDocument;

{ minidom.parse and parseString (parser=None) }
function Parse(const FileName: string): TDocument; overload;
function Parse(F: TStream): TDocument; overload;
function ParseString(const S: string): TDocument;
function ParseStringBytes(const S: RawByteString): TDocument;

implementation

uses
  StringX, PyStr;

var
  GImplementation: TDOMImplementation;
  GNoType: TTypeInfo;

function XStr(const S: string): TXmlStr;
begin
  Result.Has := True;
  Result.S := S;
end;

function XNone: TXmlStr;
begin
  Result.Has := False;
  Result.S := '';
end;

function SameX(const A, B: TXmlStr): Boolean;
begin
  { two missing values are equal as well }
  Result := (A.Has = B.Has) and (not A.Has or (A.S = B.S));
end;

{ a non-empty string: truth of a str or None }
function Truthy(const A: TXmlStr): Boolean;
begin
  Result := A.Has and (A.S <> '');
end;

function NsKey(const Uri: TXmlStr; const Local: TXmlStr): string;
begin
  { the first digit tells a missing value from an empty one }
  if Uri.Has then
    Result := '1' + Uri.S
  else
    Result := '0';
  if Local.Has then
    { #1 cannot be in an XML name, so the parts stay apart }
    Result := Result + #1'1' + Local.S
  else
    Result := Result + #1'0';
end;

function InTypes(T: Integer; const Types: TIntArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Types) do
    if Types[I] = T then
      Exit(True);
  Result := False;
end;

function WithChildren(T: Integer): Boolean;
begin
  { _nodeTypes_with_children }
  Result := (T = ELEMENT_NODE) or (T = ENTITY_REFERENCE_NODE);
end;

procedure ClearIdCacheOf(Node: TDomNode); forward;

{ ==== exceptions ==== }

function EIndexSizeErr.Code: Integer; begin Result := INDEX_SIZE_ERR; end;
function EIndexSizeErr.PyName: string; begin Result := 'IndexSizeErr'; end;
function EDomstringSizeErr.Code: Integer;
begin Result := DOMSTRING_SIZE_ERR; end;
function EDomstringSizeErr.PyName: string;
begin Result := 'DomstringSizeErr'; end;
function EHierarchyRequestErr.Code: Integer;
begin Result := HIERARCHY_REQUEST_ERR; end;
function EHierarchyRequestErr.PyName: string;
begin Result := 'HierarchyRequestErr'; end;
function EWrongDocumentErr.Code: Integer;
begin Result := WRONG_DOCUMENT_ERR; end;
function EWrongDocumentErr.PyName: string;
begin Result := 'WrongDocumentErr'; end;
function EInvalidCharacterErr.Code: Integer;
begin Result := INVALID_CHARACTER_ERR; end;
function EInvalidCharacterErr.PyName: string;
begin Result := 'InvalidCharacterErr'; end;
function ENoDataAllowedErr.Code: Integer;
begin Result := NO_DATA_ALLOWED_ERR; end;
function ENoDataAllowedErr.PyName: string;
begin Result := 'NoDataAllowedErr'; end;
function ENoModificationAllowedErr.Code: Integer;
begin Result := NO_MODIFICATION_ALLOWED_ERR; end;
function ENoModificationAllowedErr.PyName: string;
begin Result := 'NoModificationAllowedErr'; end;
function ENotFoundErr.Code: Integer; begin Result := NOT_FOUND_ERR; end;
function ENotFoundErr.PyName: string; begin Result := 'NotFoundErr'; end;
function ENotSupportedErr.Code: Integer;
begin Result := NOT_SUPPORTED_ERR; end;
function ENotSupportedErr.PyName: string;
begin Result := 'NotSupportedErr'; end;
function EInuseAttributeErr.Code: Integer;
begin Result := INUSE_ATTRIBUTE_ERR; end;
function EInuseAttributeErr.PyName: string;
begin Result := 'InuseAttributeErr'; end;
function EInvalidStateErr.Code: Integer;
begin Result := INVALID_STATE_ERR; end;
function EInvalidStateErr.PyName: string;
begin Result := 'InvalidStateErr'; end;
function ESyntaxErr.Code: Integer; begin Result := SYNTAX_ERR; end;
function ESyntaxErr.PyName: string; begin Result := 'SyntaxErr'; end;
function EInvalidModificationErr.Code: Integer;
begin Result := INVALID_MODIFICATION_ERR; end;
function EInvalidModificationErr.PyName: string;
begin Result := 'InvalidModificationErr'; end;
function ENamespaceErr.Code: Integer; begin Result := NAMESPACE_ERR; end;
function ENamespaceErr.PyName: string; begin Result := 'NamespaceErr'; end;
function EInvalidAccessErr.Code: Integer;
begin Result := INVALID_ACCESS_ERR; end;
function EInvalidAccessErr.PyName: string;
begin Result := 'InvalidAccessErr'; end;
function EValidationErr.Code: Integer; begin Result := VALIDATION_ERR; end;
function EValidationErr.PyName: string; begin Result := 'ValidationErr'; end;

procedure TUserDataHandler.Handle(Operation: Integer; const Key: string;
  Data: TObject; Src, Dst: TDomNode);
begin
{ a class below does the work }
end;

{ ==== NodeList ==== }

function TNodeList.GetNode(I: Integer): TDomNode;
begin
  Result := TDomNode(Items[I]);
end;

function TNodeList.Item(Index: Integer): TDomNode;
begin
  if (Index >= 0) and (Index < Count) then
    Result := TDomNode(Items[Index])
  else
    Result := nil;
end;

function TNodeList.Length: Integer;
begin
  Result := Count;
end;

function TNodeList.IndexOfNode(N: TDomNode): Integer;
begin
  Result := IndexOf(N);
end;

{ ==== TAttrMap ==== }

constructor TAttrMap.Create;
begin
  inherited Create;
  FKeys := TStringList.Create;
end;

destructor TAttrMap.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

function TAttrMap.Count: Integer;
begin
  Result := FKeys.Count;
end;

function TAttrMap.Find(const Key: string): TAttr;
var
  I: Integer;
begin
  { elements have few attributes, so a simple search is enough }
  for I := 0 to FKeys.Count - 1 do
    if FKeys[I] = Key then
      Exit(TAttr(FKeys.Objects[I]));
  Result := nil;
end;

procedure TAttrMap.Put(const Key: string; A: TAttr);
var
  I: Integer;
begin
  for I := 0 to FKeys.Count - 1 do
    if FKeys[I] = Key then
    begin
      { the name keeps its place, only the attribute is new }
      FKeys.Objects[I] := A;
      Exit;
    end;
  FKeys.AddObject(Key, A);
end;

procedure TAttrMap.Delete(const Key: string);
var
  I: Integer;
begin
  for I := 0 to FKeys.Count - 1 do
    if FKeys[I] = Key then
    begin
      FKeys.Delete(I);
      Exit;
    end;
  raise EPyKeyError.Create(PythonReprStr(Key));
end;

function TAttrMap.KeyAt(I: Integer): string;
begin
  Result := FKeys[I];
end;

function TAttrMap.ValueAt(I: Integer): TAttr;
begin
  Result := TAttr(FKeys.Objects[I]);
end;

{ ==== Node ==== }

constructor TDomNode.Create;
begin
  inherited Create;
  { no value at the start, which differs from an empty text }
  NamespaceURI := XNone;
  Prefix := XNone;
  FNodeName := XNone;
end;

destructor TDomNode.Destroy;
begin
  { only the list goes here; the nodes belong to the document }
  ChildNodes.Free;
  inherited Destroy;
end;

function TDomNode.ChildNodeTypes: TIntArray;
begin
  Result := nil;
end;

function TDomNode.GetNodeName: TXmlStr;
begin
  Result := FNodeName;
end;

procedure TDomNode.SetNodeName(const V: TXmlStr);
begin
  { some kinds of nodes keep their name in another field }
  FNodeName := V;
end;

function TDomNode.GetNodeValue: TXmlStr;
begin
  { most nodes have no value }
  Result := XNone;
end;

procedure TDomNode.SetNodeValue(const V: TXmlStr);
begin
end;

function TDomNode.GetLocalName: TXmlStr;
begin
  Result := XNone;
end;

function TDomNode.Repr: string;
begin
  { object.__repr__ without the address }
  { without the T in front, which Python does not have }
  Result := '<xml.dom.minidom.' + System.Copy(ClassName, 2, MaxInt) +
    ' object>';
end;

function TDomNode.Attributes: TObject;
begin
  Result := nil;
end;

function TDomNode.ToXml(const Encoding: string; HasEncoding: Boolean;
  Standalone: Integer): RawByteString;
begin
  { without indent and line ends it is the short form }
  Result := ToPrettyXml('', '', Encoding, HasEncoding, Standalone);
end;

function TDomNode.ToPrettyXml(const Indent, Newl, Encoding: string;
  HasEncoding: Boolean; Standalone: Integer): RawByteString;
var
  Writer: TTextIOBase;
  Bytes: TBytesIO;
begin
  Bytes := nil;
  { no encoding means text, otherwise bytes }
  if not HasEncoding then
    Writer := TStringIO.Create
  else
  begin
    Bytes := TBytesIO.Create;
    { letters that the encoding lacks are written as numbers }
    Writer := TTextIOWrapper.Create(Bytes, Encoding, 'xmlcharrefreplace',
      #10);
  end;
  try
    { only a document has the line with version and encoding }
    if NodeType = DOCUMENT_NODE then
      TDocument(Self).WriteXmlDoc(Writer, '', Indent, Newl, Encoding,
        HasEncoding, Standalone)
    else
      WriteXml(Writer, '', Indent, Newl);
    if not HasEncoding then
      Result := TStringIO(Writer).GetValue
    else
    begin
      Writer.Flush;
      { take the bytes out before the wrapper closes them }
      TTextIOWrapper(Writer).Detach;
      Result := BytesToRaw(Bytes.GetValue);
    end;
  finally
    Writer.Free;
    Bytes.Free;
  end;
end;

procedure TDomNode.WriteXml(Writer: TTextIOBase; const Indent, AddIndent,
  Newl: string);
begin
  raise EPyAttributeError.Create('''' + ClassName +
    ''' object has no attribute ''writexml''');
end;

function TDomNode.HasChildNodes: Boolean;
begin
  Result := (ChildNodes <> nil) and (ChildNodes.Count > 0);
end;

function TDomNode.FirstChild: TDomNode;
begin
  if (ChildNodes <> nil) and (ChildNodes.Count > 0) then
    Result := ChildNodes[0]
  else
    Result := nil;
end;

function TDomNode.LastChild: TDomNode;
begin
  if (ChildNodes <> nil) and (ChildNodes.Count > 0) then
    Result := ChildNodes[ChildNodes.Count - 1]
  else
    Result := nil;
end;

function CannotBeChild(Child, Parent: TDomNode): EHierarchyRequestErr;
begin
  Result := EHierarchyRequestErr.Create(Child.Repr + ' cannot be child of ' +
    Parent.Repr);
end;

procedure AppendChildRaw(Self_, Node: TDomNode);
var
  Last: TDomNode;
begin
  { _append_child }
  { link the new last node with the one before }
  if Self_.ChildNodes.Count > 0 then
  begin
    Last := Self_.ChildNodes[Self_.ChildNodes.Count - 1];
    Node.PreviousSibling := Last;
    Last.NextSibling := Node;
  end;
  Self_.ChildNodes.Add(Node);
  Node.ParentNode := Self_;
end;

function TDomNode.InsertBefore(NewChild, RefChild: TDomNode): TDomNode;
var
  C: TFPList;
  I, Index: Integer;
  Node: TDomNode;
begin
  { a fragment is only a bag: insert its children in its place }
  if NewChild.NodeType = DOCUMENT_FRAGMENT_NODE then
  begin
    { a copy, as the list gets shorter with each step }
    C := TFPList.Create;
    try
      C.Assign(NewChild.ChildNodes);
      for I := 0 to C.Count - 1 do
        InsertBefore(TDomNode(C[I]), RefChild);
    finally
      C.Free;
    end;
    Exit(NewChild);
  end;
  if not InTypes(NewChild.NodeType, ChildNodeTypes) then
    raise CannotBeChild(NewChild, Self);
  { a node has only one place, so take it out of the old one }
  if NewChild.ParentNode <> nil then
    NewChild.ParentNode.RemoveChild(NewChild);
  { without a place it goes to the end }
  if RefChild = nil then
    AppendChild(NewChild)
  else
  begin
    Index := ChildNodes.IndexOf(RefChild);
    { this node is no child of ours }
    if Index < 0 then
      raise ENotFoundErr.Create('');
    { the table of ids may be wrong now }
    if WithChildren(NewChild.NodeType) then
      ClearIdCacheOf(Self);
    ChildNodes.Insert(Index, NewChild);
    { link both neighbours with the new node }
    NewChild.NextSibling := RefChild;
    RefChild.PreviousSibling := NewChild;
    if Index > 0 then
    begin
      Node := ChildNodes[Index - 1];
      Node.NextSibling := NewChild;
      NewChild.PreviousSibling := Node;
    end
    else
      NewChild.PreviousSibling := nil;
    NewChild.ParentNode := Self;
  end;
  Result := NewChild;
end;

function TDomNode.AppendChild(Node: TDomNode): TDomNode;
var
  C: TFPList;
  I: Integer;
begin
  { a fragment is only a bag: append its children }
  if Node.NodeType = DOCUMENT_FRAGMENT_NODE then
  begin
    { a copy, as the list gets shorter with each step }
    C := TFPList.Create;
    try
      C.Assign(Node.ChildNodes);
      for I := 0 to C.Count - 1 do
        AppendChild(TDomNode(C[I]));
    finally
      C.Free;
    end;
    Exit(Node);
  end;
  if not InTypes(Node.NodeType, ChildNodeTypes) then
    raise CannotBeChild(Node, Self)
  else if WithChildren(Node.NodeType) then
    ClearIdCacheOf(Self);
  { a node has only one place, so take it out of the old one }
  if Node.ParentNode <> nil then
    Node.ParentNode.RemoveChild(Node);
  AppendChildRaw(Self, Node);
  Node.NextSibling := nil;
  Result := Node;
end;

function TDomNode.ReplaceChild(NewChild, OldChild: TDomNode): TDomNode;
var
  RefChild: TDomNode;
  Index: Integer;
begin
  { a fragment puts all its children in the place of the old one }
  if NewChild.NodeType = DOCUMENT_FRAGMENT_NODE then
  begin
    RefChild := OldChild.NextSibling;
    RemoveChild(OldChild);
    Exit(InsertBefore(NewChild, RefChild));
  end;
  if not InTypes(NewChild.NodeType, ChildNodeTypes) then
    raise CannotBeChild(NewChild, Self);
  { nothing to do }
  if NewChild = OldChild then
    Exit(nil);
  if NewChild.ParentNode <> nil then
    NewChild.ParentNode.RemoveChild(NewChild);
  Index := ChildNodes.IndexOf(OldChild);
  if Index < 0 then
    raise ENotFoundErr.Create('');
  ChildNodes.Items[Index] := NewChild;
  NewChild.ParentNode := Self;
  OldChild.ParentNode := nil;
  if WithChildren(NewChild.NodeType) or WithChildren(OldChild.NodeType) then
    ClearIdCacheOf(Self);
  { the new node takes over the neighbours of the old one }
  NewChild.NextSibling := OldChild.NextSibling;
  NewChild.PreviousSibling := OldChild.PreviousSibling;
  OldChild.NextSibling := nil;
  OldChild.PreviousSibling := nil;
  if NewChild.PreviousSibling <> nil then
    NewChild.PreviousSibling.NextSibling := NewChild;
  if NewChild.NextSibling <> nil then
    NewChild.NextSibling.PreviousSibling := NewChild;
  Result := OldChild;
end;

function TDomNode.RemoveChild(OldChild: TDomNode): TDomNode;
begin
  { Remove also says whether it was there }
  if (ChildNodes = nil) or (ChildNodes.Remove(OldChild) < 0) then
    raise ENotFoundErr.Create('');
  { close the gap between the neighbours }
  if OldChild.NextSibling <> nil then
    OldChild.NextSibling.PreviousSibling := OldChild.PreviousSibling;
  if OldChild.PreviousSibling <> nil then
    OldChild.PreviousSibling.NextSibling := OldChild.NextSibling;
  OldChild.NextSibling := nil;
  OldChild.PreviousSibling := nil;
  if WithChildren(OldChild.NodeType) then
    ClearIdCacheOf(Self);
  OldChild.ParentNode := nil;
  Result := OldChild;
end;

procedure TDomNode.Normalize;
var
  L: TFPList;
  I: Integer;
  Child, Node: TDomNode;
begin
  L := TFPList.Create;
  try
    { collect the nodes that stay }
    for I := 0 to ChildNodes.Count - 1 do
    begin
      Child := ChildNodes[I];
      if Child.NodeType = TEXT_NODE then
      begin
        { an empty text goes away }
        if TText(Child).Data = '' then
        begin
          if L.Count > 0 then
            TDomNode(L[L.Count - 1]).NextSibling := Child.NextSibling;
          if Child.NextSibling <> nil then
            Child.NextSibling.PreviousSibling := Child.PreviousSibling;
          Child.Unlink;
        end
        { two texts in a row become one }
        else if (L.Count > 0) and
          (TDomNode(L[L.Count - 1]).NodeType = Child.NodeType) then
        begin
          Node := TDomNode(L[L.Count - 1]);
          TText(Node).Data := TText(Node).Data + TText(Child).Data;
          Node.NextSibling := Child.NextSibling;
          if Child.NextSibling <> nil then
            Child.NextSibling.PreviousSibling := Node;
          Child.Unlink;
        end
        else
          L.Add(Child);
      end
      else
      begin
        L.Add(Child);
        { the same for all levels below }
        if Child.NodeType = ELEMENT_NODE then
          Child.Normalize;
      end;
    end;
    ChildNodes.Assign(L);
  finally
    L.Free;
  end;
end;

function TDomNode.CloneNode(Deep: Boolean): TDomNode;
var
  Doc: TDocument;
begin
  { a document has no owner but itself }
  if OwnerDocument <> nil then
    Doc := OwnerDocument
  else
    Doc := TDocument(Self);
  Result := CloneNodeTo(Self, Deep, Doc);
end;

function TDomNode.IsSupported(const Feature: string;
  const AVersion: TXmlStr): Boolean;
begin
  Result := OwnerDocument.Implementation_.HasFeature(Feature, AVersion);
end;

function TDomNode.IsSameNode(Other: TDomNode): Boolean;
begin
  Result := Self = Other;
end;

function TDomNode.GetInterface(const Feature: string): TDomNode;
begin
  if IsSupported(Feature, XNone) then
    Result := Self
  else
    Result := nil;
end;

function TDomNode.GetUserData(const Key: string): TObject;
var
  I: Integer;
begin
  for I := 0 to High(FUserData) do
    if FUserData[I].Key = Key then
      Exit(FUserData[I].Data);
  Result := nil;
end;

function TDomNode.SetUserData(const Key: string; Data: TObject;
  Handler: TUserDataHandler): TObject;
var
  I, J: Integer;
begin
  { the result is the old value }
  Result := nil;
  J := -1;
  for I := 0 to High(FUserData) do
    if FUserData[I].Key = Key then
    begin
      J := I;
      Result := FUserData[I].Data;
    end;
  { without a value the entry goes away }
  if Data = nil then
  begin
    if (J >= 0) and (Result <> nil) then
    begin
      for I := J to High(FUserData) - 1 do
        FUserData[I] := FUserData[I + 1];
      SetLength(FUserData, Length(FUserData) - 1);
    end;
  end
  else
  begin
    { a new key goes to the end }
    if J < 0 then
    begin
      J := Length(FUserData);
      SetLength(FUserData, J + 1);
      FUserData[J].Key := Key;
    end;
    FUserData[J].Data := Data;
    FUserData[J].Handler := Handler;
  end;
end;

procedure TDomNode.CallUserDataHandler(Operation: Integer; Src,
  Dst: TDomNode);
var
  Copy_: array of TUserData;
  I: Integer;
begin
  { a copy, as a handler may change the list }
  Copy_ := System.Copy(FUserData);
  for I := 0 to High(Copy_) do
    if Copy_[I].Handler <> nil then
      Copy_[I].Handler.Handle(Operation, Copy_[I].Key, Copy_[I].Data, Src,
        Dst);
end;

procedure TDomNode.Unlink;
var
  I: Integer;
begin
  ParentNode := nil;
  OwnerDocument := nil;
  if (ChildNodes <> nil) and (ChildNodes.Count > 0) then
  begin
    { the same for all levels below }
    for I := 0 to ChildNodes.Count - 1 do
      ChildNodes[I].Unlink;
    ChildNodes.Clear;
  end;
  PreviousSibling := nil;
  NextSibling := nil;
end;

{ ==== DocumentFragment ==== }

constructor TDocumentFragment.Create;
begin
  inherited Create;
  NodeType := DOCUMENT_FRAGMENT_NODE;
  FNodeName := XStr('#document-fragment');
  ChildNodes := TNodeList.Create;
end;

function TDocumentFragment.ChildNodeTypes: TIntArray;
begin
  Result := TIntArray.Create(ELEMENT_NODE, TEXT_NODE, CDATA_SECTION_NODE,
    ENTITY_REFERENCE_NODE, PROCESSING_INSTRUCTION_NODE, COMMENT_NODE,
    NOTATION_NODE);
end;

{ ==== Attr ==== }

constructor TAttr.Create;
begin
  CreateAttr('', XNone, XNone, XNone);
end;

constructor TAttr.CreateAttr(const QName: string;
  const ANamespaceURI: TXmlStr; const ALocalName: TXmlStr;
  const APrefix: TXmlStr);
begin
  inherited Create;
  NodeType := ATTRIBUTE_NODE;
  OwnerElement := nil;
  OwnerDocument := nil;
  FNodeName := XStr(QName);
  NamespaceURI := ANamespaceURI;
  Prefix := APrefix;
  if ALocalName.Has then
  begin
    FHasLocalName := True;
    FLocalName := ALocalName;
  end;
  ChildNodes := TNodeList.Create;
  { the Text child belongs to the attribute }
  FOwnText := TText.Create;
  ChildNodes.Add(FOwnText);
end;

destructor TAttr.Destroy;
begin
  FOwnText.Free;
  inherited Destroy;
end;

function TAttr.ChildNodeTypes: TIntArray;
begin
  Result := TIntArray.Create(TEXT_NODE, ENTITY_REFERENCE_NODE);
end;

function TAttr.GetLocalName: TXmlStr;
var
  P: Integer;
begin
  { it was given, or else it is the part after the colon }
  if FHasLocalName then
    Exit(FLocalName);
  P := Pos(':', FNodeName.S);
  Result := XStr(System.Copy(FNodeName.S, P + 1, MaxInt));
end;

function TAttr.GetName: string;
begin
  Result := FNodeName.S;
end;

procedure TAttr.SetName(const V: string);
begin
  FNodeName := XStr(V);
  { the attribute may be an id }
  if OwnerElement <> nil then
    ClearIdCacheOf(OwnerElement);
end;

function TAttr.GetNodeName: TXmlStr;
begin
  Result := FNodeName;
end;

procedure TAttr.SetNodeName(const V: TXmlStr);
begin
  SetName(V.S);
end;

function TAttr.GetNodeValue: TXmlStr;
begin
  { no value differs from an empty value }
  if ValueNone then
    Result := XNone
  else
    Result := XStr(FValue);
end;

procedure TAttr.SetNodeValue(const V: TXmlStr);
begin
  SetValue(V.S);
  ValueNone := not V.Has;
end;

procedure TAttr.SetValue(const V: string);
begin
  FValue := V;
  ValueNone := False;
  { the text was taken out by the program }
  if ChildNodes.Count = 0 then
    raise EPyIndexError.Create('list index out of range');
  TText(ChildNodes[0]).Data := V;
  if OwnerElement <> nil then
    ClearIdCacheOf(OwnerElement);
  TText(ChildNodes[0]).Data := V;
end;

procedure TAttr.SetPrefix(const V: TXmlStr);
var
  NsUri: TXmlStr;
  NewName: string;
begin
  NsUri := NamespaceURI;
  { this prefix belongs to one namespace only }
  if V.Has and (V.S = 'xmlns') then
    if Truthy(NsUri) and (NsUri.S <> XMLNS_NAMESPACE) then
      raise ENamespaceErr.Create(
        'illegal use of ''xmlns'' prefix for the wrong namespace');
  Prefix := V;
  { without a prefix only the local name is left }
  if not V.Has then
    NewName := LocalName.S
  else
    NewName := V.S + ':' + LocalName.S;
  if OwnerElement <> nil then
    ClearIdCacheOf(OwnerElement);
  Name := NewName;
end;

procedure TAttr.Unlink;
var
  Elem: TElement;
  I: Integer;
begin
  Elem := OwnerElement;
  if Elem <> nil then
  begin
    { take it out of both tables of its element }
    Elem.FAttrs.Delete(FNodeName.S);
    Elem.FAttrsNS.Delete(NsKey(NamespaceURI, LocalName));
    { it was marked as an id, so correct the counts }
    if IsIdFlag then
    begin
      IsIdFlag := False;
      Dec(Elem.MagicIdNodes);
      Dec(OwnerDocument.MagicIdCount);
    end;
  end;
  for I := 0 to ChildNodes.Count - 1 do
    ChildNodes[I].Unlink;
  { del self.childNodes[:]; the Text child is the attribute's own }
  ChildNodes.Clear;
  FreeAndNil(FOwnText);
end;

function TAttr.IsId: Boolean;
var
  Doc: TDocument;
  Elem: TElement;
  Info: TElementInfo;
begin
  { marked by the program }
  if IsIdFlag then
    Exit(True);
  Doc := OwnerDocument;
  Elem := OwnerElement;
  if (Doc = nil) or (Elem = nil) then
    Exit(False);
  { or by the description of the document }
  Info := Doc.GetElemInfo(Elem);
  if Info = nil then
    Exit(False);
  if Truthy(NamespaceURI) then
    Result := Info.IsIdNS(NamespaceURI, LocalName)
  else
    Result := Info.IsId(FNodeName.S);
end;

function TAttr.SchemaType: TTypeInfo;
var
  Doc: TDocument;
  Elem: TElement;
  Info: TElementInfo;
begin
  Doc := OwnerDocument;
  Elem := OwnerElement;
  { without an element nothing is known of the type }
  if (Doc = nil) or (Elem = nil) then
    Exit(GNoType);
  Info := Doc.GetElemInfo(Elem);
  if Info = nil then
    Exit(GNoType);
  if Truthy(NamespaceURI) then
    Result := Info.GetAttributeTypeNS(NamespaceURI, LocalName)
  else
    Result := Info.GetAttributeType(FNodeName.S);
end;

{ ==== NamedNodeMap ==== }

constructor TNamedNodeMap.Create(AAttrs, AAttrsNS: TAttrMap;
  AOwnerElement: TElement);
begin
  inherited Create;
  FAttrs := AAttrs;
  FAttrsNS := AAttrsNS;
  FOwnerElement := AOwnerElement;
end;

function TNamedNodeMap.Length: Integer;
begin
  Result := FAttrs.Count;
end;

function TNamedNodeMap.Item(Index: Integer): TAttr;
begin
  { as in Python, negative numbers count from the end }
  if (Index < 0) then
    Index := Index + FAttrs.Count;
  if (Index < 0) or (Index >= FAttrs.Count) then
    Exit(nil);
  Result := GetItem(FAttrs.KeyAt(Index));
end;

function TNamedNodeMap.Keys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FAttrs.Count);
  for I := 0 to FAttrs.Count - 1 do
    Result[I] := FAttrs.KeyAt(I);
end;

function TNamedNodeMap.Values: TFPList;
var
  I: Integer;
begin
  Result := TFPList.Create;
  for I := 0 to FAttrs.Count - 1 do
    Result.Add(FAttrs.ValueAt(I));
end;

function TNamedNodeMap.Contains(const Name: string): Boolean;
begin
  Result := FAttrs.Find(Name) <> nil;
end;

function TNamedNodeMap.ContainsNS(const NamespaceURI: TXmlStr;
  const ALocalName: string): Boolean;
begin
  Result := FAttrsNS.Find(NsKey(NamespaceURI, XStr(ALocalName))) <> nil;
end;

function TNamedNodeMap.Get(const Name: string): TAttr;
begin
  Result := FAttrs.Find(Name);
end;

function TNamedNodeMap.GetItem(const Name: string): TAttr;
begin
  Result := FAttrs.Find(Name);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Name));
end;

function TNamedNodeMap.GetItemNS(const NamespaceURI: TXmlStr;
  const ALocalName: string): TAttr;
begin
  Result := FAttrsNS.Find(NsKey(NamespaceURI, XStr(ALocalName)));
  if Result = nil then
    raise EPyKeyError.Create('(' + PythonReprStr(NamespaceURI.S) + ', ' +
      PythonReprStr(ALocalName) + ')');
end;

procedure TNamedNodeMap.SetItem(const Name, Value: string);
var
  Node: TAttr;
begin
  Node := FAttrs.Find(Name);
  if Node = nil then
  begin
    { a new attribute, which the document will free }
    Node := TAttr.CreateAttr(Name, XNone, XNone, XNone);
    Node.OwnerDocument := FOwnerElement.OwnerDocument;
    if Node.OwnerDocument <> nil then
      Node.OwnerDocument.Adopt(Node);
    SetNamedItem(Node);
  end;
  Node.Value := Value;
end;

function TNamedNodeMap.GetNamedItem(const Name: string): TAttr;
begin
  Result := FAttrs.Find(Name);
end;

function TNamedNodeMap.GetNamedItemNS(const NamespaceURI: TXmlStr;
  const ALocalName: string): TAttr;
begin
  Result := FAttrsNS.Find(NsKey(NamespaceURI, XStr(ALocalName)));
end;

function TNamedNodeMap.RemoveNamedItem(const Name: string): TAttr;
var
  N: TAttr;
begin
  N := GetNamedItem(Name);
  if N = nil then
    raise ENotFoundErr.Create('');
  ClearIdCacheOf(FOwnerElement);
  FAttrs.Delete(N.NodeName.S);
  FAttrsNS.Delete(NsKey(N.NamespaceURI, N.LocalName));
  N.OwnerElement := nil;
  Result := N;
end;

function TNamedNodeMap.RemoveNamedItemNS(const NamespaceURI: TXmlStr;
  const ALocalName: string): TAttr;
var
  N: TAttr;
begin
  N := GetNamedItemNS(NamespaceURI, ALocalName);
  if N = nil then
    raise ENotFoundErr.Create('');
  ClearIdCacheOf(FOwnerElement);
  FAttrsNS.Delete(NsKey(N.NamespaceURI, N.LocalName));
  FAttrs.Delete(N.NodeName.S);
  N.OwnerElement := nil;
  Result := N;
end;

function TNamedNodeMap.SetNamedItem(Node: TDomNode): TAttr;
var
  Old: TAttr;
begin
  { only attributes can be in here }
  if not (Node is TAttr) then
    raise EHierarchyRequestErr.Create(Node.Repr +
      ' cannot be child of <xml.dom.minidom.NamedNodeMap>');
  Old := FAttrs.Find(TAttr(Node).Name);
  { the old one with this name goes away }
  if Old <> nil then
    Old.Unlink;
  { both tables hold the same attributes }
  FAttrs.Put(TAttr(Node).Name, TAttr(Node));
  FAttrsNS.Put(NsKey(Node.NamespaceURI, Node.LocalName), TAttr(Node));
  TAttr(Node).OwnerElement := FOwnerElement;
  ClearIdCacheOf(TAttr(Node).OwnerElement);
  Result := Old;
end;

function TNamedNodeMap.SetNamedItemNS(Node: TDomNode): TAttr;
begin
  Result := SetNamedItem(Node);
end;

procedure TNamedNodeMap.DelItem(const Name: string);
var
  Node: TAttr;
begin
  Node := GetItem(Name);
  ClearIdCacheOf(Node.OwnerElement);
  Node.Unlink;
end;

{ ==== TypeInfo and ElementInfo ==== }

constructor TTypeInfo.Create(const ANamespace, AName: TXmlStr);
begin
  inherited Create;
  Namespace := ANamespace;
  Name := AName;
end;

function XRepr(const S: TXmlStr): string;
begin
  { as Python shows None and a text }
  if S.Has then
    Result := PythonReprStr(S.S)
  else
    Result := 'None';
end;

function TTypeInfo.Repr: string;
begin
  if Truthy(Namespace) then
    Result := '<TypeInfo ' + XRepr(Name) + ' (from ' + XRepr(Namespace) +
      ')>'
  else
    Result := '<TypeInfo ' + XRepr(Name) + '>';
end;

constructor TElementInfo.Create(const AName: string);
begin
  inherited Create;
  TagName := AName;
end;

function TElementInfo.GetAttributeType(const AName: string): TTypeInfo;
begin
  { this class knows nothing; the one for expat knows more }
  Result := GNoType;
end;

function TElementInfo.GetAttributeTypeNS(const ANamespaceURI,
  ALocalName: TXmlStr): TTypeInfo;
begin
  Result := GNoType;
end;

function TElementInfo.IsElementContent: Boolean;
begin
  Result := False;
end;

function TElementInfo.IsEmpty: Boolean;
begin
  Result := False;
end;

function TElementInfo.IsId(const AName: string): Boolean;
begin
  Result := False;
end;

function TElementInfo.IsIdNS(const ANamespaceURI,
  ALocalName: TXmlStr): Boolean;
begin
  Result := False;
end;

{ ==== Element ==== }

constructor TElement.Create;
begin
  CreateElement('', XNone, XNone, XNone);
end;

constructor TElement.CreateElement(const ATagName: string;
  const ANamespaceURI: TXmlStr; const APrefix: TXmlStr;
  const ALocalName: TXmlStr);
begin
  inherited Create;
  NodeType := ELEMENT_NODE;
  OwnerDocument := nil;
  ParentNode := nil;
  TagName := ATagName;
  FNodeName := XStr(ATagName);
  Prefix := APrefix;
  NamespaceURI := ANamespaceURI;
  ChildNodes := TNodeList.Create;
  NextSibling := nil;
  PreviousSibling := nil;
  FAttrs := nil;
  FAttrsNS := nil;
end;

destructor TElement.Destroy;
begin
  { only the tables go here; the attributes belong to the document }
  FMap.Free;
  FAttrs.Free;
  FAttrsNS.Free;
  inherited Destroy;
end;

function TElement.ChildNodeTypes: TIntArray;
begin
  Result := TIntArray.Create(ELEMENT_NODE, PROCESSING_INSTRUCTION_NODE,
    COMMENT_NODE, TEXT_NODE, CDATA_SECTION_NODE, ENTITY_REFERENCE_NODE);
end;

procedure TElement.EnsureAttributes;
begin
  { most elements have none, so make the tables only when needed }
  if FAttrs = nil then
  begin
    FAttrs := TAttrMap.Create;
    FAttrsNS := TAttrMap.Create;
  end;
end;

function TElement.GetLocalName: TXmlStr;
var
  P: Integer;
begin
  { it was given, or else it is the part after the colon }
  if FHasLocalName then
    Exit(FLocalName);
  P := Pos(':', TagName);
  Result := XStr(System.Copy(TagName, P + 1, MaxInt));
end;

procedure TElement.Unlink;
var
  L: array of TAttr;
  I: Integer;
begin
  if FAttrs <> nil then
  begin
    { a copy, as Unlink takes them out of the table }
    SetLength(L, FAttrs.Count);
    for I := 0 to FAttrs.Count - 1 do
      L[I] := FAttrs.ValueAt(I);
    for I := 0 to High(L) do
      L[I].Unlink;
  end;
  FreeAndNil(FMap);
  FreeAndNil(FAttrs);
  FreeAndNil(FAttrsNS);
  inherited Unlink;
end;

function TElement.GetAttribute(const AttName: string): string;
var
  A: TAttr;
begin
  if FAttrs = nil then
    { a missing attribute reads as an empty text }
    Exit('');
  A := FAttrs.Find(AttName);
  if A = nil then
    Exit('');
  Result := A.Value;
end;

function TElement.GetAttributeNS(const ANamespaceURI: TXmlStr;
  const ALocalName: string): string;
var
  A: TAttr;
begin
  if FAttrsNS = nil then
    Exit('');
  A := FAttrsNS.Find(NsKey(ANamespaceURI, XStr(ALocalName)));
  if A = nil then
    Exit('');
  Result := A.Value;
end;

procedure TElement.SetAttribute(const AttName, Value: string);
var
  Attr: TAttr;
begin
  Attr := GetAttributeNode(AttName);
  if Attr = nil then
  begin
    Attr := TAttr.CreateAttr(AttName, XNone, XNone, XNone);
    Attr.Value := Value;
    Attr.OwnerDocument := OwnerDocument;
    if OwnerDocument <> nil then
      OwnerDocument.Adopt(Attr);
    SetAttributeNode(Attr);
  end
  { only when it really changes }
  else if Value <> Attr.Value then
  begin
    Attr.Value := Value;
    { the table of ids may be wrong now }
    if Attr.IsId then
      ClearIdCacheOf(Self);
  end;
end;

procedure TElement.SetAttributeNS(const ANamespaceURI: TXmlStr;
  const QualifiedName, Value: string);
var
  APrefix: TXmlStr;
  ALocalName: string;
  Attr: TAttr;
begin
  ALocalName := NsSplit(QualifiedName, APrefix);
  Attr := GetAttributeNodeNS(ANamespaceURI, ALocalName);
  if Attr = nil then
  begin
    Attr := TAttr.CreateAttr(QualifiedName, ANamespaceURI, XStr(ALocalName),
      APrefix);
    Attr.Value := Value;
    Attr.OwnerDocument := OwnerDocument;
    if OwnerDocument <> nil then
      OwnerDocument.Adopt(Attr);
    SetAttributeNode(Attr);
  end
  else
  begin
    if Value <> Attr.Value then
    begin
      Attr.Value := Value;
      if Attr.IsId then
        ClearIdCacheOf(Self);
    end;
    { the same name with another prefix }
    if not SameX(Attr.Prefix, APrefix) then
    begin
      Attr.AttrPrefix := APrefix;
      Attr.NodeName := XStr(QualifiedName);
    end;
  end;
end;

function TElement.GetAttributeNode(const AttrName: string): TAttr;
begin
  if FAttrs = nil then
    Exit(nil);
  Result := FAttrs.Find(AttrName);
end;

function TElement.GetAttributeNodeNS(const ANamespaceURI: TXmlStr;
  const ALocalName: string): TAttr;
begin
  if FAttrsNS = nil then
    Exit(nil);
  Result := FAttrsNS.Find(NsKey(ANamespaceURI, XStr(ALocalName)));
end;

procedure SetAttributeNodeRaw(Element: TElement; Attr: TAttr);
begin
  { _set_attribute_node }
  ClearIdCacheOf(Element);
  Element.EnsureAttributes;
  Element.FAttrs.Put(Attr.Name, Attr);
  Element.FAttrsNS.Put(NsKey(Attr.NamespaceURI, Attr.LocalName), Attr);
  Attr.OwnerElement := Element;
end;

function TElement.SetAttributeNode(Attr: TAttr): TAttr;
var
  Old1, Old2: TAttr;
begin
  { one attribute cannot belong to two elements }
  if (Attr.OwnerElement <> nil) and (Attr.OwnerElement <> Self) then
    raise EInuseAttributeErr.Create('attribute node already owned');
  EnsureAttributes;
  Old1 := FAttrs.Find(Attr.Name);
  { the old one with the same name goes away }
  if Old1 <> nil then
    RemoveAttributeNode(Old1);
  { it can have another prefix, so look by namespace too }
  Old2 := FAttrsNS.Find(NsKey(Attr.NamespaceURI, Attr.LocalName));
  if (Old2 <> nil) and (Old2 <> Old1) then
    RemoveAttributeNode(Old2);
  SetAttributeNodeRaw(Self, Attr);
  { give back what was replaced }
  if Old1 <> Attr then
    Exit(Old1);
  if Old2 <> Attr then
    Exit(Old2);
  Result := nil;
end;

function TElement.SetAttributeNodeNS(Attr: TAttr): TAttr;
begin
  Result := SetAttributeNode(Attr);
end;

procedure TElement.RemoveAttribute(const Name: string);
var
  Attr: TAttr;
begin
  { no attributes at all }
  if FAttrsNS = nil then
    raise ENotFoundErr.Create('');
  Attr := FAttrs.Find(Name);
  if Attr = nil then
    raise ENotFoundErr.Create('');
  RemoveAttributeNode(Attr);
end;

procedure TElement.RemoveAttributeNS(const ANamespaceURI: TXmlStr;
  const ALocalName: string);
var
  Attr: TAttr;
begin
  if FAttrsNS = nil then
    raise ENotFoundErr.Create('');
  Attr := FAttrsNS.Find(NsKey(ANamespaceURI, XStr(ALocalName)));
  if Attr = nil then
    raise ENotFoundErr.Create('');
  RemoveAttributeNode(Attr);
end;

function TElement.RemoveAttributeNode(Node: TAttr): TAttr;
var
  Doc: TDocument;
begin
  if Node = nil then
    raise ENotFoundErr.Create('');
  if (FAttrs = nil) or (FAttrs.Find(Node.Name) = nil) then
    raise ENotFoundErr.Create('');
  ClearIdCacheOf(Self);
  Doc := OwnerDocument;
  Node.Unlink;
  { it still belongs to the document, so it can be used again }
  Node.OwnerDocument := Doc;
  Result := Node;
end;

function TElement.HasAttribute(const Name: string): Boolean;
begin
  if FAttrs = nil then
    Exit(False);
  Result := FAttrs.Find(Name) <> nil;
end;

function TElement.HasAttributeNS(const ANamespaceURI: TXmlStr;
  const ALocalName: string): Boolean;
begin
  if FAttrsNS = nil then
    Exit(False);
  Result := FAttrsNS.Find(NsKey(ANamespaceURI, XStr(ALocalName))) <> nil;
end;

function ElementsByTagNameHelper(Parent: TDomNode; const Name: string;
  Rc: TNodeList): TNodeList;
var
  I: Integer;
  Node: TDomNode;
begin
  { go through the tree from top to bottom }
  if Parent.ChildNodes <> nil then
    for I := 0 to Parent.ChildNodes.Count - 1 do
    begin
      Node := Parent.ChildNodes[I];
      { a star means all names }
      if (Node.NodeType = ELEMENT_NODE) and
        ((Name = '*') or (TElement(Node).TagName = Name)) then
        Rc.Add(Node);
      ElementsByTagNameHelper(Node, Name, Rc);
    end;
  Result := Rc;
end;

function ElementsByTagNameNSHelper(Parent: TDomNode; const NsUri,
  ALocalName: string; Rc: TNodeList): TNodeList;
var
  I: Integer;
  Node: TDomNode;
begin
  if Parent.ChildNodes <> nil then
    for I := 0 to Parent.ChildNodes.Count - 1 do
    begin
      Node := Parent.ChildNodes[I];
      if Node.NodeType = ELEMENT_NODE then
      begin
        if ((ALocalName = '*') or (Node.LocalName.S = ALocalName)) and
          { a star means all namespaces }
          ((NsUri = '*') or (Node.NamespaceURI.Has and
          (Node.NamespaceURI.S = NsUri))) then
          Rc.Add(Node);
        ElementsByTagNameNSHelper(Node, NsUri, ALocalName, Rc);
      end;
    end;
  Result := Rc;
end;

function TElement.GetElementsByTagName(const Name: string): TNodeList;
begin
  Result := ElementsByTagNameHelper(Self, Name, TNodeList.Create);
end;

function TElement.GetElementsByTagNameNS(const ANamespaceURI,
  ALocalName: string): TNodeList;
begin
  Result := ElementsByTagNameNSHelper(Self, ANamespaceURI, ALocalName,
    TNodeList.Create);
end;

function TElement.Repr: string;
begin
  Result := '<DOM Element: ' + TagName + '>';
end;

{ _write_data }
procedure WriteData(Writer: TTextIOBase; const Data: string);
var
  S: string;
begin
  if Data <> '' then
  begin
    { the & first, or the others would be changed twice }
    S := StringReplace(Data, '&', '&amp;', [rfReplaceAll]);
    S := StringReplace(S, '<', '&lt;', [rfReplaceAll]);
    S := StringReplace(S, '"', '&quot;', [rfReplaceAll]);
    S := StringReplace(S, '>', '&gt;', [rfReplaceAll]);
    Writer.Write(S);
  end;
end;

procedure TElement.WriteXml(Writer: TTextIOBase; const Indent, AddIndent,
  Newl: string);
var
  I: Integer;
begin
  Writer.Write(Indent + '<' + TagName);
  { so that the loop also works without attributes }
  EnsureAttributes;
  for I := 0 to FAttrs.Count - 1 do
  begin
    Writer.Write(' ' + FAttrs.KeyAt(I) + '="');
    WriteData(Writer, FAttrs.ValueAt(I).Value);
    Writer.Write('"');
  end;
  if ChildNodes.Count > 0 then
  begin
    Writer.Write('>');
    { one text alone stays in the same line, or it would change }
    if (ChildNodes.Count = 1) and ((ChildNodes[0].NodeType = TEXT_NODE) or
      (ChildNodes[0].NodeType = CDATA_SECTION_NODE)) then
      ChildNodes[0].WriteXml(Writer, '', '', '')
    else
    begin
      Writer.Write(Newl);
      for I := 0 to ChildNodes.Count - 1 do
        ChildNodes[I].WriteXml(Writer, Indent + AddIndent, AddIndent, Newl);
      Writer.Write(Indent);
    end;
    Writer.Write('</' + TagName + '>' + Newl);
  end
  else
    { no children, so the short form }
    Writer.Write('/>' + Newl);
end;

function TElement.AttributeMap: TNamedNodeMap;
begin
  EnsureAttributes;
  if FMap = nil then
    FMap := TNamedNodeMap.Create(FAttrs, FAttrsNS, Self);
  Result := FMap;
end;

function TElement.Attributes: TObject;
begin
  Result := AttributeMap;
end;

function TElement.HasAttributes: Boolean;
begin
  Result := (FAttrs <> nil) and (FAttrs.Count > 0);
end;

procedure TElement.SetIdAttribute(const Name: string);
begin
  SetIdAttributeNode(GetAttributeNode(Name));
end;

procedure TElement.SetIdAttributeNS(const ANamespaceURI: TXmlStr;
  const ALocalName: string);
begin
  SetIdAttributeNode(GetAttributeNodeNS(ANamespaceURI, ALocalName));
end;

function GetContainingEntref(Node: TDomNode): TDomNode;
var
  C: TDomNode;
begin
  C := Node.ParentNode;
  while C <> nil do
  begin
    if C.NodeType = ENTITY_REFERENCE_NODE then
      { the content of an entity cannot be changed }
      Exit(C);
    C := C.ParentNode;
  end;
  Result := nil;
end;

function GetContainingElement(Node: TDomNode): TDomNode;
var
  C: TDomNode;
begin
  C := Node.ParentNode;
  while C <> nil do
  begin
    if C.NodeType = ELEMENT_NODE then
      Exit(C);
    C := C.ParentNode;
  end;
  Result := nil;
end;

procedure TElement.SetIdAttributeNode(IdAttr: TAttr);
begin
  { the attribute must belong to this element }
  if (IdAttr = nil) or not IsSameNode(IdAttr.OwnerElement) then
    raise ENotFoundErr.Create('');
  if GetContainingEntref(Self) <> nil then
    raise ENoModificationAllowedErr.Create('');
  { count it only once }
  if not IdAttr.IsIdFlag then
  begin
    { the counts tell later where a search is worth it }
    IdAttr.IsIdFlag := True;
    Inc(MagicIdNodes);
    Inc(OwnerDocument.MagicIdCount);
    ClearIdCacheOf(Self);
  end;
end;

{ ==== Childless ==== }

constructor TChildless.Create;
begin
  inherited Create;
  { no list at all, as these nodes never have children }
  ChildNodes := nil;
end;

function TChildless.FirstChild: TDomNode;
begin
  Result := nil;
end;

function TChildless.LastChild: TDomNode;
begin
  Result := nil;
end;

function TChildless.AppendChild(Node: TDomNode): TDomNode;
begin
  Result := nil;
  { as in Python, each call that needs children is an error }
  raise EHierarchyRequestErr.Create(NodeName.S +
    ' nodes cannot have children');
end;

function TChildless.HasChildNodes: Boolean;
begin
  Result := False;
end;

function TChildless.InsertBefore(NewChild, RefChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(NodeName.S +
    ' nodes do not have children');
end;

function TChildless.RemoveChild(OldChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise ENotFoundErr.Create(NodeName.S + ' nodes do not have children');
end;

procedure TChildless.Normalize;
begin
end;

function TChildless.ReplaceChild(NewChild, OldChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(NodeName.S +
    ' nodes do not have children');
end;

{ ==== ProcessingInstruction ==== }

constructor TProcessingInstruction.CreatePI(const ATarget, AData: string);
begin
  inherited Create;
  NodeType := PROCESSING_INSTRUCTION_NODE;
  Target := ATarget;
  Data := AData;
end;

function TProcessingInstruction.GetNodeValue: TXmlStr;
begin
  Result := XStr(Data);
end;

procedure TProcessingInstruction.SetNodeValue(const V: TXmlStr);
begin
  Data := V.S;
end;

function TProcessingInstruction.GetNodeName: TXmlStr;
begin
  Result := XStr(Target);
end;

procedure TProcessingInstruction.SetNodeName(const V: TXmlStr);
begin
  Target := V.S;
end;

procedure TProcessingInstruction.WriteXml(Writer: TTextIOBase; const Indent,
  AddIndent, Newl: string);
begin
  Writer.Write(Indent + '<?' + Target + ' ' + Data + '?>' + Newl);
end;

{ ==== CharacterData ==== }

function TCharacterData.GetNodeValue: TXmlStr;
begin
  Result := XStr(FData);
end;

procedure TCharacterData.SetNodeValue(const V: TXmlStr);
begin
  FData := V.S;
end;

function TCharacterData.PyClassName: string;
begin
  Result := 'CharacterData';
end;

{ len() of a str: the code points of the UTF-8 string }
function CpLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to System.Length(S) do
    { count each byte but the followers }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ the byte index of code point Cp (0-based), for slicing }
function CpByte(const S: string; Cp: Integer): Integer;
var
  I, N: Integer;
begin
  N := 0;
  for I := 1 to System.Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
    begin
      if N = Cp then
        Exit(I);
      Inc(N);
    end;
  { behind the end }
  Result := System.Length(S) + 1;
end;

{ s[a:b] on code points, with a, b >= 0 }
function Slice(const S: string; A, B: Integer): string;
var
  BA, BB: Integer;
begin
  if B < A then
    Exit('');
  { from characters to bytes }
  BA := CpByte(S, A);
  BB := CpByte(S, B);
  Result := System.Copy(S, BA, BB - BA);
end;

function TCharacterData.Length: Integer;
begin
  Result := CpLen(FData);
end;

function TCharacterData.Repr: string;
var
  Dots: string;
begin
  { show only the first ten characters }
  if CpLen(FData) > 10 then
    Dots := '...'
  else
    Dots := '';
  Result := '<DOM ' + PyClassName + ' node "' +
    PythonReprStr(Slice(FData, 0, 10)) + Dots + '">';
end;

procedure CheckOffset(Offset: Integer; const Data: string);
begin
  { the place counts characters, not bytes }
  if Offset < 0 then
    raise EIndexSizeErr.Create('offset cannot be negative');
  if Offset >= CpLen(Data) then
    raise EIndexSizeErr.Create('offset cannot be beyond end of data');
end;

function TCharacterData.SubstringData(Offset, Count: Integer): string;
begin
  CheckOffset(Offset, FData);
  if Count < 0 then
    raise EIndexSizeErr.Create('count cannot be negative');
  Result := Slice(FData, Offset, Offset + Count);
end;

procedure TCharacterData.AppendData(const Arg: string);
begin
  FData := FData + Arg;
end;

procedure TCharacterData.InsertData(Offset: Integer; const Arg: string);
begin
  CheckOffset(Offset, FData);
  if Arg <> '' then
    FData := Slice(FData, 0, Offset) + Arg + Slice(FData, Offset, MaxInt);
end;

procedure TCharacterData.DeleteData(Offset, Count: Integer);
begin
  CheckOffset(Offset, FData);
  if Count < 0 then
    raise EIndexSizeErr.Create('count cannot be negative');
  if Count <> 0 then
    { what stands before, and what stands after }
    FData := Slice(FData, 0, Offset) + Slice(FData, Offset + Count, MaxInt);
end;

procedure TCharacterData.ReplaceData(Offset, Count: Integer;
  const Arg: string);
begin
  CheckOffset(Offset, FData);
  if Count < 0 then
    raise EIndexSizeErr.Create('count cannot be negative');
  { as in Python, a count of 0 does nothing at all }
  if Count <> 0 then
    FData := Slice(FData, 0, Offset) + Arg +
      Slice(FData, Offset + Count, MaxInt);
end;

{ ==== Text ==== }

constructor TText.Create;
begin
  inherited Create;
  NodeType := TEXT_NODE;
  FNodeName := XStr('#text');
  FData := '';
end;

function TText.PyClassName: string;
begin
  Result := 'Text';
end;

function TText.SplitText(Offset: Integer): TText;
var
  NewText: TText;
  Next: TDomNode;
begin
  { the end itself is allowed here }
  if (Offset < 0) or (Offset > CpLen(FData)) then
    raise EIndexSizeErr.Create('illegal offset value');
  { the new node has the same class as this one }
  NewText := TText(TComponentClass(ClassType).NewInstance);
  NewText.Create;
  NewText.Data := Slice(FData, Offset, MaxInt);
  NewText.OwnerDocument := OwnerDocument;
  if OwnerDocument <> nil then
    OwnerDocument.Adopt(NewText);
  Next := NextSibling;
  { only when this node is in a tree }
  if (ParentNode <> nil) and (ParentNode.ChildNodes.IndexOf(Self) >= 0) then
  begin
    if Next = nil then
      ParentNode.AppendChild(NewText)
    else
      ParentNode.InsertBefore(NewText, Next);
  end;
  FData := Slice(FData, 0, Offset);
  Result := NewText;
end;

procedure TText.WriteXml(Writer: TTextIOBase; const Indent, AddIndent,
  Newl: string);
begin
  WriteData(Writer, Indent + FData + Newl);
end;

function TText.WholeText: string;
var
  N: TDomNode;
begin
  Result := FData;
  { go left as long as there is text, then right }
  N := PreviousSibling;
  while N <> nil do
    if (N.NodeType = TEXT_NODE) or (N.NodeType = CDATA_SECTION_NODE) then
    begin
      Result := TText(N).Data + Result;
      N := N.PreviousSibling;
    end
    else
      Break;
  N := NextSibling;
  while N <> nil do
    if (N.NodeType = TEXT_NODE) or (N.NodeType = CDATA_SECTION_NODE) then
    begin
      Result := Result + TText(N).Data;
      N := N.NextSibling;
    end
    else
      Break;
end;

function TText.ReplaceWholeText(const Content: string): TText;
var
  Parent, N, Next: TDomNode;
begin
  Parent := ParentNode;
  N := PreviousSibling;
  while N <> nil do
    if (N.NodeType = TEXT_NODE) or (N.NodeType = CDATA_SECTION_NODE) then
    begin
      { remember the next one, as this one goes away }
      Next := N.PreviousSibling;
      Parent.RemoveChild(N);
      N := Next;
    end
    else
      Break;
  N := NextSibling;
  { no text left, so this node goes too }
  if Content = '' then
    Parent.RemoveChild(Self);
  while N <> nil do
    if (N.NodeType = TEXT_NODE) or (N.NodeType = CDATA_SECTION_NODE) then
    begin
      Next := N.NextSibling;
      Parent.RemoveChild(N);
      N := Next;
    end
    else
      Break;
  if Content <> '' then
  begin
    FData := Content;
    Result := Self;
  end
  else
    Result := nil;
end;

function TText.IsWhitespaceInElementContent: Boolean;
var
  Elem: TDomNode;
  Info: TElementInfo;
begin
  { not only white space }
  if Trim(FData) <> '' then
    Exit(False);
  { only the description of the document can tell }
  Elem := GetContainingElement(Self);
  if Elem = nil then
    Exit(False);
  Info := OwnerDocument.GetElemInfo(TElement(Elem));
  if Info = nil then
    Result := False
  else
    Result := Info.IsElementContent;
end;

{ ==== Comment ==== }

constructor TComment.Create;
begin
  CreateComment('');
end;

constructor TComment.CreateComment(const AData: string);
begin
  inherited Create;
  NodeType := COMMENT_NODE;
  FNodeName := XStr('#comment');
  FData := AData;
end;

function TComment.PyClassName: string;
begin
  Result := 'Comment';
end;

procedure TComment.WriteXml(Writer: TTextIOBase; const Indent, AddIndent,
  Newl: string);
begin
  { two dashes would end the comment }
  if Pos('--', FData) > 0 then
    raise EPyValueError.Create('''--'' is not allowed in a comment node');
  Writer.Write(Indent + '<!--' + FData + '-->' + Newl);
end;

{ ==== CDATASection ==== }

constructor TCDATASection.Create;
begin
  inherited Create;
  NodeType := CDATA_SECTION_NODE;
  FNodeName := XStr('#cdata-section');
end;

function TCDATASection.PyClassName: string;
begin
  Result := 'CDATASection';
end;

procedure TCDATASection.WriteXml(Writer: TTextIOBase; const Indent,
  AddIndent, Newl: string);
begin
  { this would end the section }
  if Pos(']]>', FData) > 0 then
    raise EPyValueError.Create(''']]>'' not allowed in a CDATA section');
  { no indent, as it would become part of the text }
  Writer.Write('<![CDATA[' + FData + ']]>');
end;

{ ==== ReadOnlySequentialNamedNodeMap ==== }

constructor TReadOnlySequentialNamedNodeMap.Create;
begin
  inherited Create;
  Seq := TNodeList.Create;
end;

destructor TReadOnlySequentialNamedNodeMap.Destroy;
begin
  Seq.Free;
  inherited Destroy;
end;

function TReadOnlySequentialNamedNodeMap.Length: Integer;
begin
  Result := Seq.Count;
end;

function TReadOnlySequentialNamedNodeMap.GetNamedItem(const Name: string):
  TDomNode;
var
  I: Integer;
begin
  for I := 0 to Seq.Count - 1 do
    if Seq[I].NodeName.S = Name then
      Exit(Seq[I]);
  Result := nil;
end;

function TReadOnlySequentialNamedNodeMap.GetNamedItemNS(
  const ANamespaceURI: TXmlStr; const ALocalName: string): TDomNode;
var
  I: Integer;
begin
  for I := 0 to Seq.Count - 1 do
    { a missing namespace only fits a missing one }
    if SameX(Seq[I].NamespaceURI, ANamespaceURI) and
      SameX(Seq[I].LocalName, XStr(ALocalName)) then
      Exit(Seq[I]);
  Result := nil;
end;

function TReadOnlySequentialNamedNodeMap.GetItem(const Name: string):
  TDomNode;
begin
  Result := GetNamedItem(Name);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Name));
end;

function TReadOnlySequentialNamedNodeMap.Item(Index: Integer): TDomNode;
begin
  if Index < 0 then
    Exit(nil);
  Result := Seq.Item(Index);
end;

procedure TReadOnlySequentialNamedNodeMap.RemoveNamedItem(
  const Name: string);
begin
  { the list belongs to the document type and cannot be changed }
  raise ENoModificationAllowedErr.Create(
    'NamedNodeMap instance is read-only');
end;

procedure TReadOnlySequentialNamedNodeMap.SetNamedItem(Node: TDomNode);
begin
  raise ENoModificationAllowedErr.Create(
    'NamedNodeMap instance is read-only');
end;

{ ==== DocumentType, Entity, Notation ==== }

constructor TDocumentType.CreateDocType(const QualifiedName: TXmlStr);
var
  P: TXmlStr;
begin
  inherited Create;
  NodeType := DOCUMENT_TYPE_NODE;
  Name := XNone;
  PublicId := XNone;
  SystemId := XNone;
  InternalSubset := XNone;
  Entities := TReadOnlySequentialNamedNodeMap.Create;
  Notations := TReadOnlySequentialNamedNodeMap.Create;
  { only the part after the colon counts }
  if Truthy(QualifiedName) then
    Name := XStr(NsSplit(QualifiedName.S, P));
  FNodeName := Name;
end;

destructor TDocumentType.Destroy;
begin
  Entities.Free;
  Notations.Free;
  inherited Destroy;
end;

function TDocumentType.CloneNode(Deep: Boolean): TDomNode;
var
  Clone: TDocumentType;
begin
  { a type that is in use is not copied }
  if OwnerDocument = nil then
  begin
    Clone := TDocumentType.CreateDocType(XNone);
    Clone.Name := Name;
    Clone.FNodeName := Name;
    { deep: the notations and entities are copied (none are made here) }
    CallUserDataHandler(NODE_CLONED, Self, Clone);
    Result := Clone;
  end
  else
    Result := nil;
end;

procedure TDocumentType.WriteXml(Writer: TTextIOBase; const Indent,
  AddIndent, Newl: string);
begin
  Writer.Write('<!DOCTYPE ');
  Writer.Write(Name.S);
  { with a public name the system name must follow }
  if Truthy(PublicId) then
    Writer.Write(Newl + '  PUBLIC ''' + PublicId.S + '''' + Newl + '  ''' +
      SystemId.S + '''')
  else if Truthy(SystemId) then
    Writer.Write(Newl + '  SYSTEM ''' + SystemId.S + '''');
  { the rules inside of the brackets, as they were read }
  if InternalSubset.Has then
  begin
    Writer.Write(' [');
    Writer.Write(InternalSubset.S);
    Writer.Write(']');
  end;
  Writer.Write('>' + Newl);
end;

constructor TEntity.CreateEntity(const AName: string; const APublicId,
  ASystemId, ANotation: TXmlStr);
begin
  inherited Create;
  NodeType := ENTITY_NODE;
  FNodeName := XStr(AName);
  { the name of the notation is for data that is not XML }
  NotationName := ANotation;
  ChildNodes := TNodeList.Create;
  PublicId := APublicId;
  SystemId := ASystemId;
  ActualEncoding := XNone;
  Encoding := XNone;
  Version := XNone;
end;

function TEntity.AppendChild(NewChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(
    'cannot append children to an entity node');
end;

function TEntity.InsertBefore(NewChild, RefChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(
    'cannot insert children below an entity node');
end;

function TEntity.RemoveChild(OldChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(
    'cannot remove children from an entity node');
end;

function TEntity.ReplaceChild(NewChild, OldChild: TDomNode): TDomNode;
begin
  Result := nil;
  raise EHierarchyRequestErr.Create(
    'cannot replace children of an entity node');
end;

constructor TNotation.CreateNotation(const AName: string; const APublicId,
  ASystemId: TXmlStr);
begin
  inherited Create;
  NodeType := NOTATION_NODE;
  FNodeName := XStr(AName);
  PublicId := APublicId;
  SystemId := ASystemId;
end;

{ ==== DOMImplementation ==== }

function TDOMImplementation.HasFeature(const Feature: string;
  const AVersion: TXmlStr): Boolean;
var
  F: string;
  V: TXmlStr;
begin
  V := AVersion;
  { an empty version counts as none }
  if V.Has and (V.S = '') then
    V := XNone;
  F := LowerCase(Feature);
  if (F = 'core') or (F = 'xml') then
    Result := not V.Has or (V.S = '1.0') or (V.S = '2.0')
  else if F = 'ls-load' then
    Result := not V.Has or (V.S = '3.0')
  else
    Result := False;
end;

function TDOMImplementation.CreateDocument(const ANamespaceURI,
  QualifiedName: TXmlStr; Doctype: TDocumentType): TDocument;
var
  Doc: TDocument;
  AddRootElement: Boolean;
  APrefix: TXmlStr;
  Element: TElement;
begin
  { a document type can only be used once }
  if (Doctype <> nil) and (Doctype.ParentNode <> nil) then
    raise EWrongDocumentErr.Create('doctype object owned by another DOM tree');
  Doc := TDocument.Create;
  try
    { all three missing makes an empty document }
    AddRootElement := not ((not ANamespaceURI.Has) and
      (not QualifiedName.Has) and (Doctype = nil));
    if (not Truthy(QualifiedName)) and AddRootElement then
      raise EInvalidCharacterErr.Create('Element with no name');
    if AddRootElement then
    begin
      { the name must be fine before the element is made }
      NsSplit(QualifiedName.S, APrefix);
      if APrefix.Has and (APrefix.S = 'xml') and
        not (ANamespaceURI.Has and (ANamespaceURI.S = XML_NAMESPACE)) then
        raise ENamespaceErr.Create('illegal use of ''xml'' prefix');
      if Truthy(APrefix) and not Truthy(ANamespaceURI) then
        raise ENamespaceErr.Create(
          'illegal use of prefix without namespaces');
      Element := Doc.CreateElementNS(ANamespaceURI, QualifiedName.S);
      { the type stands before the element }
      if Doctype <> nil then
      begin
        Doc.Adopt(Doctype);
        Doc.AppendChild(Doctype);
      end;
      Doc.AppendChild(Element);
    end;
    { set the links also when there is no element }
    if Doctype <> nil then
    begin
      if Doc.FOwned.IndexOf(Doctype) < 0 then
        Doc.Adopt(Doctype);
      Doctype.ParentNode := Doc;
      Doctype.OwnerDocument := Doc;
    end;
    Doc.Doctype := Doctype;
    Doc.Implementation_ := Self;
  { the document frees all that it owns }
  except
    Doc.Free;
    raise;
  end;
  Result := Doc;
end;

function TDOMImplementation.CreateDocumentType(const QualifiedName: TXmlStr;
  const APublicId, ASystemId: TXmlStr): TDocumentType;
begin
  Result := TDocumentType.CreateDocType(QualifiedName);
  Result.PublicId := APublicId;
  Result.SystemId := ASystemId;
end;

function TDOMImplementation.GetInterface(const Feature: string):
  TDOMImplementation;
begin
  if HasFeature(Feature, XNone) then
    Result := Self
  else
    Result := nil;
end;

{ ==== Document ==== }

procedure ClearIdCacheOf(Node: TDomNode);
begin
  { _clear_id_cache }
  { the table belongs to the document }
  if Node.NodeType = DOCUMENT_NODE then
    TDocument(Node).ClearIdCache
  else if Node.OwnerDocument <> nil then
    Node.OwnerDocument.ClearIdCache;
end;

constructor TDocument.Create;
begin
  inherited Create;
  NodeType := DOCUMENT_NODE;
  FNodeName := XStr('#document');
  Doctype := nil;
  ChildNodes := TNodeList.Create;
  { this list frees all nodes at the end }
  FOwned := TObjectList.Create(True);
  { names and ids in capital and in small letters are different }
  ElemInfo := TStringList.Create;
  ElemInfo.CaseSensitive := True;
  ElemInfo.OwnsObjects := True;
  FIdCache := TStringList.Create;
  FIdCache.CaseSensitive := True;
  FIdSearchStack := TFPList.Create;
  FHasSearchStack := False;
  Implementation_ := GImplementation;
  ActualEncoding := XNone;
  Encoding := XNone;
  Version := XNone;
  DocumentURI := XNone;
  { not given }
  Standalone := -1;
end;

destructor TDocument.Destroy;
begin
  FOwned.Free;
  ElemInfo.Free;
  FIdCache.Free;
  FIdSearchStack.Free;
  inherited Destroy;
end;

function TDocument.Repr: string;
begin
  Result := '<xml.dom.minidom.Document object>';
end;

function TDocument.Own(N: TDomNode): TDomNode;
begin
  FOwned.Add(N);
  Result := N;
end;

procedure TDocument.Adopt(N: TDomNode);
begin
  { never twice, or it would be freed twice }
  if FOwned.IndexOf(N) < 0 then
    FOwned.Add(N);
end;

function TDocument.ChildNodeTypes: TIntArray;
begin
  Result := TIntArray.Create(ELEMENT_NODE, PROCESSING_INSTRUCTION_NODE,
    COMMENT_NODE, DOCUMENT_TYPE_NODE);
end;

procedure TDocument.ClearIdCache;
begin
  { forget all; the next search fills it again }
  FIdCache.Clear;
  FIdSearchStack.Clear;
  FHasSearchStack := False;
end;

function TDocument.GetElemInfo(Element: TElement): TElementInfo;
var
  Key: string;
  I: Integer;
begin
  { with a namespace the key has two parts }
  if Truthy(Element.NamespaceURI) then
    Key := NsKey(Element.NamespaceURI, Element.LocalName)
  else
    Key := Element.TagName;
  I := ElemInfo.IndexOf(Key);
  if I < 0 then
    Result := nil
  else
    Result := TElementInfo(ElemInfo.Objects[I]);
end;

function TDocument.AppendChild(Node: TDomNode): TDomNode;
begin
  if not InTypes(Node.NodeType, ChildNodeTypes) then
    raise CannotBeChild(Node, Self);
  if Node.ParentNode <> nil then
    Node.ParentNode.RemoveChild(Node);
  { there can be only one element at the top }
  if (Node.NodeType = ELEMENT_NODE) and (DocumentElement <> nil) then
    raise EHierarchyRequestErr.Create('two document elements disallowed');
  Result := inherited AppendChild(Node);
end;

function TDocument.RemoveChild(OldChild: TDomNode): TDomNode;
begin
  { there is no table of ids to clear for the top level }
  if ChildNodes.Remove(OldChild) < 0 then
    raise ENotFoundErr.Create('');
  OldChild.NextSibling := nil;
  OldChild.PreviousSibling := nil;
  OldChild.ParentNode := nil;
  Result := OldChild;
end;

function TDocument.DocumentElement: TElement;
var
  I: Integer;
begin
  for I := 0 to ChildNodes.Count - 1 do
    if ChildNodes[I].NodeType = ELEMENT_NODE then
      Exit(TElement(ChildNodes[I]));
  Result := nil;
end;

procedure TDocument.Unlink;
begin
  if Doctype <> nil then
  begin
    Doctype.Unlink;
    Doctype := nil;
  end;
  inherited Unlink;
end;

function TDocument.GetAsync: Boolean;
begin
  Result := False;
end;

procedure TDocument.SetAsync(Flag: Boolean);
begin
  if Flag then
    raise ENotSupportedErr.Create(
      'asynchronous document loading is not supported');
end;

procedure TDocument.Abort;
begin
  raise EPyNotImplementedError.Create(
    'haven''t figured out what this means yet');
end;

procedure TDocument.Load(const Uri: string);
begin
  raise EPyNotImplementedError.Create('haven''t written this yet');
end;

procedure TDocument.LoadXML(const Source: string);
begin
  raise EPyNotImplementedError.Create('haven''t written this yet');
end;

function TDocument.SaveXML(Snode: TDomNode): string;
begin
  if Snode = nil then
    Snode := Self
  { the document itself has no ownerDocument either }
  else if Snode.OwnerDocument <> Self then
    raise EWrongDocumentErr.Create('');
  Result := Snode.ToXml;
end;

function TDocument.CloneNode(Deep: Boolean): TDomNode;
var
  Clone: TDocument;
  I: Integer;
  ChildClone: TDomNode;
begin
  { a document can only be copied as a whole }
  if not Deep then
    Exit(nil);
  Clone := Implementation_.CreateDocument(XNone, XNone, nil);
  Clone.Encoding := Encoding;
  Clone.Standalone := Standalone;
  Clone.Version := Version;
  for I := 0 to ChildNodes.Count - 1 do
  begin
    { the copies belong to the new document }
    ChildClone := CloneNodeTo(ChildNodes[I], Deep, Clone);
    Clone.ChildNodes.Add(ChildClone);
    if ChildClone.NodeType = DOCUMENT_TYPE_NODE then
      Clone.Doctype := TDocumentType(ChildClone);
    { linked by hand, as there are no checks to make }
    ChildClone.ParentNode := Clone;
  end;
  CallUserDataHandler(NODE_CLONED, Self, Clone);
  Result := Clone;
end;

function TDocument.CreateDocumentFragment: TDocumentFragment;
{ each node belongs to the document, which frees it }
begin
  Result := TDocumentFragment(Own(TDocumentFragment.Create));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateElement(const ATagName: string): TElement;
begin
  Result := TElement(Own(TElement.CreateElement(ATagName, XNone, XNone,
    XNone)));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateTextNode(const AData: string): TText;
begin
  Result := TText(Own(TText.Create));
  Result.Data := AData;
  Result.OwnerDocument := Self;
end;

function TDocument.CreateCDATASection(const AData: string): TCDATASection;
begin
  Result := TCDATASection(Own(TCDATASection.Create));
  Result.Data := AData;
  Result.OwnerDocument := Self;
end;

function TDocument.CreateComment(const AData: string): TComment;
begin
  Result := TComment(Own(TComment.CreateComment(AData)));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateProcessingInstruction(const ATarget,
  AData: string): TProcessingInstruction;
begin
  Result := TProcessingInstruction(Own(TProcessingInstruction.CreatePI(
    ATarget, AData)));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateAttribute(const QName: string): TAttr;
begin
  Result := TAttr(Own(TAttr.CreateAttr(QName, XNone, XNone, XNone)));
  Result.OwnerDocument := Self;
  Result.Value := '';
end;

function TDocument.CreateElementNS(const ANamespaceURI: TXmlStr;
  const QualifiedName: string): TElement;
var
  APrefix: TXmlStr;
begin
  NsSplit(QualifiedName, APrefix);
  Result := TElement(Own(TElement.CreateElement(QualifiedName, ANamespaceURI,
    APrefix, XNone)));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateAttributeNS(const ANamespaceURI: TXmlStr;
  const QualifiedName: string): TAttr;
var
  APrefix: TXmlStr;
  ALocalName: string;
begin
  ALocalName := NsSplit(QualifiedName, APrefix);
  Result := TAttr(Own(TAttr.CreateAttr(QualifiedName, ANamespaceURI,
    XStr(ALocalName), APrefix)));
  Result.OwnerDocument := Self;
  Result.Value := '';
end;

function TDocument.CreateEntity(const AName: string; const APublicId,
  ASystemId, ANotationName: TXmlStr): TEntity;
begin
  Result := TEntity(Own(TEntity.CreateEntity(AName, APublicId, ASystemId,
    ANotationName)));
  Result.OwnerDocument := Self;
end;

function TDocument.CreateNotation(const AName: string; const APublicId,
  ASystemId: TXmlStr): TNotation;
begin
  Result := TNotation(Own(TNotation.CreateNotation(AName, APublicId,
    ASystemId)));
  Result.OwnerDocument := Self;
end;

function TDocument.GetElementById(const Id: string): TElement;
var
  I, K: Integer;
  Node: TElement;
  Info: TElementInfo;
  Map: TNamedNodeMap;
  Attr: TAttr;
  Result_: TElement;
  Found: Boolean;
begin
  { it was found before }
  I := FIdCache.IndexOf(Id);
  if I >= 0 then
    Exit(TElement(FIdCache.Objects[I]));
  { nothing in this document can be an id }
  if not ((ElemInfo.Count > 0) or (MagicIdCount <> 0)) then
    Exit(nil);
  { the first search starts at the top }
  if not FHasSearchStack then
  begin
    FIdSearchStack.Clear;
    FIdSearchStack.Add(DocumentElement);
    FHasSearchStack := True;
  end
  { the whole tree has been searched already }
  else if FIdSearchStack.Count = 0 then
    Exit(nil);
  Result_ := nil;
  { go on where the last search has stopped }
  while FIdSearchStack.Count > 0 do
  begin
    Node := TElement(FIdSearchStack[FIdSearchStack.Count - 1]);
    FIdSearchStack.Delete(FIdSearchStack.Count - 1);
    { look at the children later }
    for K := 0 to Node.ChildNodes.Count - 1 do
      if WithChildren(Node.ChildNodes[K].NodeType) then
        FIdSearchStack.Add(Node.ChildNodes[K]);
    Info := GetElemInfo(Node);
    Map := Node.AttributeMap;
    { the document has rules for this element }
    if Info <> nil then
    begin
      for K := 0 to Map.Length - 1 do
      begin
        Attr := Map.FAttrs.ValueAt(K);
        Found := False;
        { with a namespace, or else by the name alone }
        if Truthy(Attr.NamespaceURI) then
        begin
          if Info.IsIdNS(Attr.NamespaceURI, Attr.LocalName) then
          begin
            { keep all ids on the way, for later questions }
            FIdCache.AddObject(Attr.Value, Node);
            if Attr.Value = Id then
              Result_ := Node
            { an element has one id, so the others need no look }
            else if Node.MagicIdNodes = 0 then
              Found := True;
          end;
        end
        else if Info.IsId(Attr.Name) then
        begin
          FIdCache.AddObject(Attr.Value, Node);
          if Attr.Value = Id then
            Result_ := Node
          else if Node.MagicIdNodes = 0 then
            Found := True;
        end
        { marked by the program, not by the rules }
        else if Attr.IsIdFlag then
        begin
          FIdCache.AddObject(Attr.Value, Node);
          if Attr.Value = Id then
            Result_ := Node
          else if Node.MagicIdNodes = 1 then
            Found := True;
        end;
        if Found then
          Break;
      end;
    end
    { only marks of the program count here }
    else if Node.MagicIdNodes <> 0 then
    begin
      for K := 0 to Map.Length - 1 do
      begin
        Attr := Map.FAttrs.ValueAt(K);
        if Attr.IsIdFlag then
        begin
          FIdCache.AddObject(Attr.Value, Node);
          if Attr.Value = Id then
            Result_ := Node;
        end;
      end;
    end;
    { stop here; the next search goes on from this place }
    if Result_ <> nil then
      Break;
  end;
  Result := Result_;
end;

function TDocument.GetElementsByTagName(const Name: string): TNodeList;
begin
  Result := ElementsByTagNameHelper(Self, Name, TNodeList.Create);
end;

function TDocument.GetElementsByTagNameNS(const ANamespaceURI,
  ALocalName: string): TNodeList;
begin
  Result := ElementsByTagNameNSHelper(Self, ANamespaceURI, ALocalName,
    TNodeList.Create);
end;

function TDocument.IsSupported(const Feature: string;
  const AVersion: TXmlStr): Boolean;
begin
  Result := Implementation_.HasFeature(Feature, AVersion);
end;

function TDocument.ImportNode(Node: TDomNode; Deep: Boolean): TDomNode;
begin
  { only parts of a document can be copied into another one }
  if Node.NodeType = DOCUMENT_NODE then
    raise ENotSupportedErr.Create('cannot import document nodes')
  else if Node.NodeType = DOCUMENT_TYPE_NODE then
    raise ENotSupportedErr.Create('cannot import document type nodes');
  Result := CloneNodeTo(Node, Deep, Self);
end;

procedure TDocument.WriteXmlDoc(Writer: TTextIOBase; const Indent,
  AddIndent, Newl: string; const AEncoding: string; HasEncoding: Boolean;
  AStandalone: Integer);
var
  Declarations: string;
  I: Integer;
begin
  Declarations := '';
  { the encoding stands in the first line of the file }
  if HasEncoding and (AEncoding <> '') then
    Declarations := 'encoding="' + AEncoding + '"';
  { -1 means not given }
  if AStandalone >= 0 then
  begin
    if Declarations <> '' then
      Declarations := Declarations + ' ';
    if AStandalone <> 0 then
      Declarations := Declarations + 'standalone="yes"'
    else
      Declarations := Declarations + 'standalone="no"';
  end;
  Writer.Write('<?xml version="1.0" ' + Declarations + '?>' + Newl);
  for I := 0 to ChildNodes.Count - 1 do
    ChildNodes[I].WriteXml(Writer, Indent, AddIndent, Newl);
end;

procedure TDocument.WriteXml(Writer: TTextIOBase; const Indent, AddIndent,
  Newl: string);
begin
  WriteXmlDoc(Writer, Indent, AddIndent, Newl, '', False, -1);
end;

function TDocument.RenameNode(N: TDomNode; const ANamespaceURI: TXmlStr;
  const Name: string): TDomNode;
var
  APrefix, ALocalName: TXmlStr;
  P: Integer;
  Element: TElement;
  IsId_: Boolean;
begin
  if N.OwnerDocument <> Self then
    { the node must belong to this document }
    raise EWrongDocumentErr.Create('cannot rename nodes from other ' +
      'documents;'#10'expected ' + Repr + ','#10'found ' +
      'the document of the node');
  if (N.NodeType <> ELEMENT_NODE) and (N.NodeType <> ATTRIBUTE_NODE) then
    raise ENotSupportedErr.Create(
      'renameNode() only applies to element and attribute nodes');
  IsId_ := False;
  if ANamespaceURI.Has then
  begin
    P := Pos(':', Name);
    { cut the name at the colon }
    if P > 0 then
    begin
      APrefix := XStr(System.Copy(Name, 1, P - 1));
      ALocalName := XStr(System.Copy(Name, P + 1, MaxInt));
      { this prefix belongs to one namespace only }
      if (APrefix.S = 'xmlns') and (ANamespaceURI.S <> XMLNS_NAMESPACE) then
        raise ENamespaceErr.Create('illegal use of ''xmlns'' prefix');
    end
    else
    begin
      if (Name = 'xmlns') and (ANamespaceURI.S <> XMLNS_NAMESPACE) and
        (N.NodeType = ATTRIBUTE_NODE) then
        raise ENamespaceErr.Create('illegal use of the ''xmlns'' attribute');
      APrefix := XNone;
      ALocalName := XStr(Name);
    end;
  end
  else
  begin
    APrefix := XNone;
    ALocalName := XNone;
  end;
  if N.NodeType = ATTRIBUTE_NODE then
  begin
    Element := TAttr(N).OwnerElement;
    { take it out, as the tables use the old name }
    if Element <> nil then
    begin
      IsId_ := TAttr(N).IsIdFlag;
      Element.RemoveAttributeNode(TAttr(N));
    end;
  end
  else
    Element := nil;
  N.Prefix := APrefix;
  if N is TAttr then
  begin
    { the local name was given now }
    TAttr(N).FHasLocalName := True;
    TAttr(N).FLocalName := ALocalName;
  end
  else
  begin
    TElement(N).FHasLocalName := True;
    TElement(N).FLocalName := ALocalName;
  end;
  N.NamespaceURI := ANamespaceURI;
  N.NodeName := XStr(Name);
  if N.NodeType = ELEMENT_NODE then
    TElement(N).TagName := Name
  else
  begin
    TAttr(N).Name := Name;
    { and back into the element with its new name }
    if Element <> nil then
    begin
      Element.SetAttributeNode(TAttr(N));
      { it was an id before }
      if IsId_ then
        Element.SetIdAttributeNode(TAttr(N));
    end;
  end;
  Result := N;
end;

{ ==== _clone_node ==== }

function CloneNodeTo(Node: TDomNode; Deep: Boolean;
  NewOwnerDocument: TDocument): TDomNode;
var
  Operation, I: Integer;
  Clone: TDomNode;
  E: TElement;
  Attr, A: TAttr;
  C: TDomNode;
  Src, Dt: TDocumentType;
  Notation: TNotation;
  Entity, Ent: TEntity;
begin
  { the same document, or a copy from another one }
  if (Node.OwnerDocument <> nil) and
    Node.OwnerDocument.IsSameNode(NewOwnerDocument) then
    Operation := NODE_CLONED
  else
    Operation := NODE_IMPORTED;
  case Node.NodeType of
    ELEMENT_NODE:
      begin
        E := TElement(Node);
        Clone := NewOwnerDocument.CreateElementNS(E.NamespaceURI,
          E.NodeName.S);
        E.EnsureAttributes;
        for I := 0 to E.FAttrs.Count - 1 do
        { the attributes are always copied }
        begin
          Attr := E.FAttrs.ValueAt(I);
          TElement(Clone).SetAttributeNS(Attr.NamespaceURI, Attr.Name,
            Attr.Value);
          A := TElement(Clone).GetAttributeNodeNS(Attr.NamespaceURI,
            Attr.LocalName.S);
          { so a default value stays a default value }
          A.Specified := Attr.Specified;
        end;
        { the children only when they are wanted }
        if Deep then
          for I := 0 to E.ChildNodes.Count - 1 do
          begin
            C := CloneNodeTo(E.ChildNodes[I], Deep, NewOwnerDocument);
            Clone.AppendChild(C);
          end;
      end;
    DOCUMENT_FRAGMENT_NODE:
      begin
        Clone := NewOwnerDocument.CreateDocumentFragment;
        if Deep then
          for I := 0 to Node.ChildNodes.Count - 1 do
          begin
            C := CloneNodeTo(Node.ChildNodes[I], Deep, NewOwnerDocument);
            Clone.AppendChild(C);
          end;
      end;
    TEXT_NODE:
      Clone := NewOwnerDocument.CreateTextNode(TText(Node).Data);
    CDATA_SECTION_NODE:
      Clone := NewOwnerDocument.CreateCDATASection(TText(Node).Data);
    PROCESSING_INSTRUCTION_NODE:
      Clone := NewOwnerDocument.CreateProcessingInstruction(
        TProcessingInstruction(Node).Target,
        TProcessingInstruction(Node).Data);
    COMMENT_NODE:
      Clone := NewOwnerDocument.CreateComment(TComment(Node).Data);
    ATTRIBUTE_NODE:
      begin
        Clone := NewOwnerDocument.CreateAttributeNS(Node.NamespaceURI,
          Node.NodeName.S);
        TAttr(Clone).Specified := True;
        TAttr(Clone).Value := TAttr(Node).Value;
      end;
    DOCUMENT_TYPE_NODE:
      begin
        Src := TDocumentType(Node);
        { a document type always counts as imported }
        Operation := NODE_IMPORTED;
        Dt := NewOwnerDocument.Implementation_.CreateDocumentType(Src.Name,
          Src.PublicId, Src.SystemId);
        NewOwnerDocument.Adopt(Dt);
        Dt.OwnerDocument := NewOwnerDocument;
        if Deep then
        begin
          { first the notations, then the entities }
          for I := 0 to Src.Notations.Seq.Count - 1 do
          begin
            Notation := NewOwnerDocument.CreateNotation(
              Src.Notations.Seq[I].NodeName.S,
              TNotation(Src.Notations.Seq[I]).PublicId,
              TNotation(Src.Notations.Seq[I]).SystemId);
            Dt.Notations.Seq.Add(Notation);
            Src.Notations.Seq[I].CallUserDataHandler(Operation,
              Src.Notations.Seq[I], Notation);
          end;
          for I := 0 to Src.Entities.Seq.Count - 1 do
          begin
            Ent := TEntity(Src.Entities.Seq[I]);
            Entity := NewOwnerDocument.CreateEntity(Ent.NodeName.S,
              Ent.PublicId, Ent.SystemId, Ent.NotationName);
            Entity.ActualEncoding := Ent.ActualEncoding;
            Entity.Encoding := Ent.Encoding;
            Entity.Version := Ent.Version;
            Dt.Entities.Seq.Add(Entity);
            Ent.CallUserDataHandler(Operation, Ent, Entity);
          end;
        end;
        Clone := Dt;
      end;
  else
    raise ENotSupportedErr.Create('Cannot clone node ' + Node.Repr);
  end;
  { tell the program about the copy }
  Node.CallUserDataHandler(Operation, Node, Clone);
  Result := Clone;
end;

{ _good_enough }
function HasFeatures(Dom: TDOMImplementation;
  const Features: TDomFeatures): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Features) do
    if not Dom.HasFeature(Features[I].Name, Features[I].Version) then
      Exit(False);
  Result := True;
end;

function NsSplit(const QualifiedName: string; out APrefix: TXmlStr): string;
var
  P: Integer;
begin
  { cut at the first colon }
  P := Pos(':', QualifiedName);
  if P > 0 then
  begin
    APrefix := XStr(System.Copy(QualifiedName, 1, P - 1));
    Result := System.Copy(QualifiedName, P + 1, MaxInt);
  end
  else
  begin
    APrefix := XNone;
    Result := QualifiedName;
  end;
end;

function GetDOMImplementation: TDOMImplementation;
begin
  Result := GImplementation;
end;

function GetDOMImplementation(const Features: TDomFeatures):
  TDOMImplementation;
begin
  if HasFeatures(GImplementation, Features) then
    Result := GImplementation
  else
    Result := nil;
end;

function GetDOMImplementation(const Features: string): TDOMImplementation;
begin
  Result := GetDOMImplementation(ParseFeatureString(Features));
end;

{ ==== domreg.py ==== }

type
  TRegisteredFactory = record
    Name: string;
    Factory: TDOMFactory;
  end;

var
  Registered: array of TRegisteredFactory;

function ParseFeatureString(const S: string): TDomFeatures;
var
  Parts: TStringArray;
  I, N: Integer;
begin
  Result := nil;
  Parts := PyStr.Split(S);
  I := 0;
  while I < Length(Parts) do
  begin
    if Parts[I][1] in ['0'..'9'] then
      raise EPyValueError.Create('bad feature name: ' +
        StringX.PythonReprStr(Parts[I]));
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N].Name := Parts[I];
    Result[N].Version := XNone;
    Inc(I);
    { a word that begins with a digit is the version }
    if (I < Length(Parts)) and (Parts[I][1] in ['0'..'9']) then
    begin
      Result[N].Version := XStr(Parts[I]);
      Inc(I);
    end;
  end;
end;

procedure RegisterDOMImplementation(const Name: string;
  Factory: TDOMFactory);
var
  I: Integer;
begin
  { the same name again replaces the factory, and keeps its place }
  for I := 0 to High(Registered) do
    if Registered[I].Name = Name then
    begin
      Registered[I].Factory := Factory;
      Exit;
    end;
  SetLength(Registered, Length(Registered) + 1);
  Registered[High(Registered)].Name := Name;
  Registered[High(Registered)].Factory := Factory;
end;

function FindDOMImplementation(const Name: string;
  const Features: TDomFeatures): TDOMImplementation;
var
  I: Integer;
begin
  { the two names that are well known }
  if Name = 'minidom' then
    Exit(GImplementation);
  if Name = '4DOM' then
    raise EPyModuleNotFoundError.Create(
      'No module named ''xml.dom.DOMImplementation''');
  if Name <> '' then
  begin
    for I := 0 to High(Registered) do
      if Registered[I].Name = Name then
        Exit(Registered[I].Factory());
    raise EPyKeyError.Create(StringX.PythonReprStr(Name));
  end;
  if SysUtils.GetEnvironmentVariable('PYTHON_DOM') <> '' then
    Exit(FindDOMImplementation(
      SysUtils.GetEnvironmentVariable('PYTHON_DOM'), nil));
  { the first one that has all the features }
  for I := 0 to High(Registered) do
  begin
    Result := Registered[I].Factory();
    if HasFeatures(Result, Features) then
      Exit;
  end;
  if HasFeatures(GImplementation, Features) then
    Exit(GImplementation);
  raise EPyImportError.Create('no suitable DOM implementation found');
end;

function FindDOMImplementation(const Name: string;
  const Features: string): TDOMImplementation;
begin
  { with a name the features are not even read }
  if (Name <> '') or
    (SysUtils.GetEnvironmentVariable('PYTHON_DOM') <> '') then
    Result := FindDOMImplementation(Name, TDomFeatures(nil))
  else
    Result := FindDOMImplementation(Name, ParseFeatureString(Features));
end;

{ ==== expatbuilder.py ==== }

var
  GTypeInfoMap: TStringList;

function TypeInfoOf(const Name: string): TTypeInfo;
var
  I: Integer;
begin
  I := GTypeInfoMap.IndexOf(Name);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := TTypeInfo(GTypeInfoMap.Objects[I]);
end;

function DefaultBuilderOptions: TBuilderOptions;
begin
  Result := Default(TBuilderOptions);
  { the others are False and None }
  Result.Namespaces := True;
  Result.NamespaceDeclarations := True;
  Result.Entities := True;
  Result.WhitespaceInElementContent := True;
  Result.CdataSections := True;
  Result.Comments := True;
  Result.ExternalParameterEntities := True;
  Result.ExternalGeneralEntities := True;
  Result.ExternalDtdSubset := True;
  Result.CreateEntityRefNodes := True;
  Result.CharsetOverridesXmlEncoding := True;
end;

function TNodeFilter.AcceptNode(Node: TDomNode): Integer;
begin
  raise EPyNotImplementedError.Create('');
  Result := 0;
end;

constructor TDOMBuilderFilter.Create;
begin
  inherited Create;
  WhatToShow := SHOW_ALL;
end;

function TDOMBuilderFilter.AcceptNode(Element: TDomNode): Integer;
begin
  Result := FILTER_ACCEPT;
end;

function TDOMBuilderFilter.StartContainer(Element: TDomNode): Integer;
begin
  Result := FILTER_ACCEPT;
end;

constructor TBuilderElementInfo.CreateInfo(const AName: string;
  AHasModel: Boolean; const AModel: TXmlContent);
begin
  inherited Create(AName);
  AttrInfo := nil;
  HasModel := AHasModel;
  Model := AModel;
end;

function TBuilderElementInfo.GetAttributeType(const AName: string):
  TTypeInfo;
var
  I: Integer;
  T: string;
begin
  for I := 0 to High(AttrInfo) do
    if AttrInfo[I].Name.S = AName then
    begin
      { a list of values stands in parentheses }
      T := AttrInfo[I].AType.S;
      if (T <> '') and (T[1] = '(') then
        Exit(TypeInfoOf('ENUM'))
      else
        Exit(TypeInfoOf(T));
    end;
  Result := GNoType;
end;

function TBuilderElementInfo.GetAttributeTypeNS(const ANamespaceURI,
  ALocalName: TXmlStr): TTypeInfo;
begin
  Result := GNoType;
end;

function TBuilderElementInfo.IsElementContent: Boolean;
begin
  if HasModel then
    { these two may have text inside }
    Result := (Model.CType <> XML_CTYPE_ANY) and
      (Model.CType <> XML_CTYPE_MIXED)
  else
    Result := False;
end;

function TBuilderElementInfo.IsEmpty: Boolean;
begin
  if HasModel then
    Result := Model.CType = XML_CTYPE_EMPTY
  else
    Result := False;
end;

function TBuilderElementInfo.IsId(const AName: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(AttrInfo) do
    if AttrInfo[I].Name.S = AName then
      Exit(AttrInfo[I].AType.S = 'ID');
  Result := False;
end;

function TBuilderElementInfo.IsIdNS(const ANamespaceURI,
  ALocalName: TXmlStr): Boolean;
begin
  { def isIdNS(self, euri, ename, auri, aname): minidom calls it with two
    arguments }
  Result := False;
  raise EPyTypeError.Create('ElementInfo.isIdNS() missing 2 required ' +
    'positional arguments: ''auri'' and ''aname''');
end;

{ _parse_ns_name }
procedure ParseNsName(const Name: string; out Uri, ALocalName,
  APrefix: TXmlStr; out QName: string);
var
  Parts: TStringArray;
begin
  { expat puts namespace, local name and prefix with spaces between }
  Parts := Name.Split([' ']);
  if Length(Parts) = 3 then
  begin
    Uri := XStr(Parts[0]);
    ALocalName := XStr(Parts[1]);
    APrefix := XStr(Parts[2]);
    QName := Parts[2] + ':' + Parts[1];
  end
  { without a prefix }
  else if Length(Parts) = 2 then
  begin
    Uri := XStr(Parts[0]);
    ALocalName := XStr(Parts[1]);
    APrefix := XNone;
    QName := Parts[1];
  end
  else
    raise EPyValueError.Create('Unsupported syntax: spaces in URIs not ' +
      'supported: ' + PythonReprStr(Name));
end;

constructor TExpatBuilder.Create;
begin
  Create(DefaultBuilderOptions);
end;

constructor TExpatBuilder.Create(const Options: TBuilderOptions);
begin
  inherited Create;
  FOptions := Options;
  FParser := nil;
  FCrutches := TObjectList.Create(True);
  Reset;
end;

destructor TExpatBuilder.Destroy;
begin
  FParser.Free;
  FCrutches.Free;
  Document.Free;
  inherited Destroy;
end;

function TExpatBuilder.CreateParser: TExpatParser;
begin
  if FOptions.Namespaces then
  begin
    { the space parts the namespace from the name }
    Result := ParserCreate('', False, ' ');
    Result.NamespacePrefixes := True;
  end
  else
    Result := ParserCreate;
end;

function TExpatBuilder.GetParser: TExpatParser;
begin
  { made at the first use }
  if FParser = nil then
  begin
    FParser := CreateParser;
    FParser.BufferText := True;
    { the attributes come as one list, in the order of the file }
    FParser.OrderedAttributes := True;
    FParser.SpecifiedAttributes := True;
    Install(FParser);
  end;
  Result := FParser;
end;

procedure TExpatBuilder.Reset;
begin
  { an unfinished document is thrown away }
  Document.Free;
  Document := GImplementation.CreateDocument(XNone, XNone, nil);
  CurNode := Document;
  FElemInfo := Document.ElemInfo;
  FCdata := False;
  FNsOrderedPrefixes := nil;
end;

procedure TExpatBuilder.Install(Parser: TExpatParser);
begin
  { only the parts that are wanted get a handler }
  Parser.StartDoctypeDeclHandler := @StartDoctypeDeclHandler;
  Parser.StartElementHandler := @FirstElementHandler;
  Parser.EndElementHandler := @EndElementHandler;
  Parser.ProcessingInstructionHandler := @PIHandler;
  if FOptions.Entities then
    Parser.EntityDeclHandler := @EntityDeclHandler;
  Parser.NotationDeclHandler := @NotationDeclHandler;
  if FOptions.Comments then
    Parser.CommentHandler := @CommentHandler;
  { with sections, each text must know where it comes from }
  if FOptions.CdataSections then
  begin
    Parser.StartCdataSectionHandler := @StartCdataSectionHandler;
    Parser.EndCdataSectionHandler := @EndCdataSectionHandler;
    Parser.CharacterDataHandler := @CharacterDataHandlerCdata;
  end
  else
    Parser.CharacterDataHandler := @CharacterDataHandler;
  Parser.ExternalEntityRefHandler := @ExternalEntityRefHandler;
  Parser.XmlDeclHandler := @XmlDeclHandler;
  Parser.ElementDeclHandler := @ElementDeclHandler;
  Parser.AttlistDeclHandler := @AttlistDeclHandler;
  { Namespaces.install }
  { needed for the attributes that name a namespace }
  if FOptions.Namespaces and FOptions.NamespaceDeclarations then
    Parser.StartNamespaceDeclHandler := @StartNamespaceDeclHandler;
end;

function TExpatBuilder.ParseFile(F: TStream): TDocument;
var
  Parser: TExpatParser;
  FirstBuffer: Boolean;
  Buffer: RawByteString;
  N: Integer;
begin
  Parser := GetParser;
  FirstBuffer := True;
  try
    while True do
    begin
      { read in blocks, so a big file does not fill the memory }
      SetLength(Buffer, 16 * 1024);
      N := F.Read(Buffer[1], Length(Buffer));
      if N <= 0 then
        Break;
      SetLength(Buffer, N);
      Parser.ParseBytes(Buffer, False);
      { the first block holds the rules of the document }
      if FirstBuffer and (Document.DocumentElement <> nil) then
        SetupSubset(Buffer, False);
      FirstBuffer := False;
    end;
    { tell the parser that this was all }
    Parser.ParseBytes('', True);
  except
    { raised on purpose, to stop early }
    on EParseEscape do ;
  end;
  { the caller gets the document, so forget it here }
  Result := Document;
  Document := nil;
  Reset;
  FreeAndNil(FParser);
end;

function TExpatBuilder.ParseString(const S: string): TDocument;
var
  Parser: TExpatParser;
begin
  Parser := GetParser;
  try
    Parser.Parse(S, True);
    SetupSubset(S, True);
  except
    on EParseEscape do ;
  end;
  Result := Document;
  Document := nil;
  Reset;
  FreeAndNil(FParser);
end;

function TExpatBuilder.ParseStringBytes(const S: RawByteString): TDocument;
var
  Parser: TExpatParser;
begin
  Parser := GetParser;
  try
    Parser.ParseBytes(S, True);
    SetupSubset(S, False);
  except
    on EParseEscape do ;
  end;
  Result := Document;
  Document := nil;
  Reset;
  FreeAndNil(FParser);
end;

procedure TExpatBuilder.SetupSubset(const Buffer: RawByteString;
  IsStr: Boolean);
var
  Extractor: TInternalSubsetExtractor;
begin
  if Document.Doctype <> nil then
  begin
    Extractor := TInternalSubsetExtractor.Create;
    try
      { a text has its encoding settled, bytes have not }
      if IsStr then
        Extractor.ParseString(Buffer)
      else
        Extractor.ParseStringBytes(Buffer);
      Document.Doctype.InternalSubset := Extractor.GetSubset;
    finally
      Extractor.Free;
    end;
  end;
end;

procedure TExpatBuilder.StartDoctypeDeclHandler(const DoctypeName,
  SystemId, PublicId: TXmlStr; HasInternalSubset: Integer);
var
  Doctype: TDocumentType;
begin
  Doctype := Document.Implementation_.CreateDocumentType(DoctypeName,
    PublicId, SystemId);
  Document.Adopt(Doctype);
  Doctype.OwnerDocument := Document;
  AppendChildRaw(Document, Doctype);
  Document.Doctype := Doctype;
  if (FOptions.Filter <> nil) and
    (FilterAcceptNode(Doctype) = FILTER_REJECT) then
  begin
    Document.Doctype := nil;
    Document.ChildNodes.Delete(Document.ChildNodes.Count - 1);
    Doctype := nil;
    FParser.EntityDeclHandler := nil;
    FParser.NotationDeclHandler := nil;
  end;
  { no comments and instructions while the rules are read }
  if HasInternalSubset <> 0 then
  begin
    if Doctype <> nil then
    begin
      Doctype.Entities.Seq.Clear;
      Doctype.Notations.Seq.Clear;
    end;
    FParser.CommentHandler := nil;
    FParser.ProcessingInstructionHandler := nil;
    FParser.EndDoctypeDeclHandler := @EndDoctypeDeclHandler;
  end;
end;

procedure TExpatBuilder.EndDoctypeDeclHandler;
begin
  if FOptions.Comments then
    FParser.CommentHandler := @CommentHandler;
  FParser.ProcessingInstructionHandler := @PIHandler;
end;

procedure TExpatBuilder.PIHandler(const Target: string; const Data: TXmlStr);
var
  Node: TDomNode;
begin
  Node := Document.CreateProcessingInstruction(Target, Data.S);
  AppendChildRaw(CurNode, Node);
  if (FOptions.Filter <> nil) and
    (FilterAcceptNode(Node) = FILTER_REJECT) then
    CurNode.RemoveChild(Node);
end;

procedure TExpatBuilder.CharacterDataHandlerCdata(const Data: string);
var
  ChildNodes: TNodeList;
  Node: TDomNode;
begin
  ChildNodes := CurNode.ChildNodes;
  if FCdata then
  begin
    { the section goes on, so add to it }
    if FCdataContinue and
      (ChildNodes[ChildNodes.Count - 1].NodeType = CDATA_SECTION_NODE) then
    begin
      TCDATASection(ChildNodes[ChildNodes.Count - 1]).AppendData(Data);
      Exit;
    end;
    Node := Document.CreateCDATASection(Data);
    FCdataContinue := True;
  end
  { the text goes on, so add to the last node }
  else if (ChildNodes.Count > 0) and
    (ChildNodes[ChildNodes.Count - 1].NodeType = TEXT_NODE) then
  begin
    Node := ChildNodes[ChildNodes.Count - 1];
    TText(Node).Data := TText(Node).Data + Data;
    Exit;
  end
  else
  begin
    { a new text begins }
    Node := TText.Create;
    Document.Adopt(Node);
    TText(Node).Data := Data;
    Node.OwnerDocument := Document;
  end;
  AppendChildRaw(CurNode, Node);
end;

procedure TExpatBuilder.CharacterDataHandler(const Data: string);
var
  ChildNodes: TNodeList;
  Node: TDomNode;
begin
  ChildNodes := CurNode.ChildNodes;
  if (ChildNodes.Count > 0) and
    (ChildNodes[ChildNodes.Count - 1].NodeType = TEXT_NODE) then
  begin
    Node := ChildNodes[ChildNodes.Count - 1];
    TText(Node).Data := TText(Node).Data + Data;
    Exit;
  end;
  Node := TText.Create;
  Document.Adopt(Node);
  TText(Node).Data := TText(Node).Data + Data;
  Node.OwnerDocument := Document;
  AppendChildRaw(CurNode, Node);
end;

procedure TExpatBuilder.EntityDeclHandler(const EntityName: TXmlStr;
  IsParameterEntity: Integer; const Value, Base, SystemId, PublicId,
  NotationName: TXmlStr);
var
  Node: TEntity;
  Child: TText;
begin
  { these are only used inside of the rules }
  if IsParameterEntity <> 0 then
    Exit;
  if not FOptions.Entities then
    Exit;
  Node := Document.CreateEntity(EntityName.S, PublicId, SystemId,
    NotationName);
  { a short text, not a file }
  if Value.Has then
  begin
    Child := Document.CreateTextNode(Value.S);
    Node.ChildNodes.Add(Child);
  end;
  Document.Doctype.Entities.Seq.Add(Node);
  if (FOptions.Filter <> nil) and
    (FilterAcceptNode(Node) = FILTER_REJECT) then
    Document.Doctype.Entities.Seq.Delete(
      Document.Doctype.Entities.Seq.Count - 1);
end;

procedure TExpatBuilder.NotationDeclHandler(const NotationName, Base,
  SystemId, PublicId: TXmlStr);
var
  Node: TNotation;
begin
  Node := Document.CreateNotation(NotationName.S, PublicId, SystemId);
  Document.Doctype.Notations.Seq.Add(Node);
  { FILTER_ACCEPT takes the notation away: so it stands in Python }
  if (FOptions.Filter <> nil) and
    (FilterAcceptNode(Node) = FILTER_ACCEPT) then
    Document.Doctype.Notations.Seq.Delete(
      Document.Doctype.Notations.Seq.Count - 1);
end;

procedure TExpatBuilder.CommentHandler(const Data: TXmlStr);
var
  Node: TDomNode;
begin
  Node := Document.CreateComment(Data.S);
  AppendChildRaw(CurNode, Node);
  if (FOptions.Filter <> nil) and
    (FilterAcceptNode(Node) = FILTER_REJECT) then
    CurNode.RemoveChild(Node);
end;

procedure TExpatBuilder.StartCdataSectionHandler;
begin
  { the texts that follow belong to a section }
  FCdata := True;
  FCdataContinue := False;
end;

procedure TExpatBuilder.EndCdataSectionHandler;
begin
  FCdata := False;
  FCdataContinue := False;
end;

function TExpatBuilder.ExternalEntityRefHandler(const Context, Base,
  SystemId, PublicId: TXmlStr): Integer;
begin
  { go on without the other file }
  Result := 1;
end;

procedure TExpatBuilder.FirstElementHandler(const Name: string;
  const Attributes: TStringArray);
begin
  { without rules for elements there is nothing to do at their ends }
  if (FOptions.Filter = nil) and (FElemInfo.Count = 0) then
    FNoFinishEnd := True;
  { only the first element is special }
  GetParser.StartElementHandler := @StartElementHandler;
  StartElementHandler(Name, Attributes);
end;

procedure TExpatBuilder.StartElementHandler(const Name: string;
  const Attributes: TStringArray);
var
  Node: TElement;
  A: TAttr;
  I: Integer;
  Uri, ALocalName, APrefix: TXmlStr;
  QName: string;
begin
  if not FOptions.Namespaces then
  begin
    Node := Document.CreateElement(Name);
    AppendChildRaw(CurNode, Node);
    CurNode := Node;
    { name and value follow each other }
    I := 0;
    while I < Length(Attributes) do
    begin
      A := TAttr.CreateAttr(Attributes[I], XNone, XNone, XNone);
      Document.Adopt(A);
      A.Value := Attributes[I + 1];
      A.OwnerDocument := Document;
      SetAttributeNodeRaw(Node, A);
      Inc(I, 2);
    end;
    { _finish_start_element, which Python's namespace builder leaves out }
    if Node <> Document.DocumentElement then
      FinishStartElement(Node);
    Exit;
  end;
  { Namespaces.start_element_handler }
  { a space tells that there is a namespace }
  if Pos(' ', Name) > 0 then
    ParseNsName(Name, Uri, ALocalName, APrefix, QName)
  else
  begin
    Uri := XNone;
    QName := Name;
    ALocalName := XNone;
    APrefix := XNone;
  end;
  Node := TElement.CreateElement(QName, Uri, APrefix, ALocalName);
  Document.Adopt(Node);
  Node.OwnerDocument := Document;
  AppendChildRaw(CurNode, Node);
  { what follows is inside of this element }
  CurNode := Node;
  { the namespaces that were declared here become attributes }
  if Length(FNsOrderedPrefixes) > 0 then
  begin
    for I := 0 to High(FNsOrderedPrefixes) do
    begin
      { xmlns:name, or only xmlns }
      if Truthy(FNsOrderedPrefixes[I].Prefix) then
        A := TAttr.CreateAttr('xmlns:' + FNsOrderedPrefixes[I].Prefix.S,
          XStr(XMLNS_NAMESPACE), FNsOrderedPrefixes[I].Prefix,
          XStr('xmlns'))
      else
        A := TAttr.CreateAttr('xmlns', XStr(XMLNS_NAMESPACE), XStr('xmlns'),
          XNone);
      Document.Adopt(A);
      A.NodeValue := FNsOrderedPrefixes[I].Uri;
      A.OwnerDocument := Document;
      SetAttributeNodeRaw(Node, A);
    end;
    { they are used up }
    FNsOrderedPrefixes := nil;
  end;
  if Length(Attributes) > 0 then
  begin
    Node.EnsureAttributes;
    I := 0;
    while I < Length(Attributes) do
    begin
      { the same split as for the element }
      if Pos(' ', Attributes[I]) > 0 then
      begin
        ParseNsName(Attributes[I], Uri, ALocalName, APrefix, QName);
        A := TAttr.CreateAttr(QName, Uri, ALocalName, APrefix);
        Node.FAttrs.Put(QName, A);
        Node.FAttrsNS.Put(NsKey(Uri, ALocalName), A);
      end
      else
      begin
        A := TAttr.CreateAttr(Attributes[I], XNone, XStr(Attributes[I]),
          XNone);
        Node.FAttrs.Put(Attributes[I], A);
        Node.FAttrsNS.Put(NsKey(XNone, XStr(Attributes[I])), A);
      end;
      Document.Adopt(A);
      A.OwnerDocument := Document;
      A.Value := Attributes[I + 1];
      A.OwnerElement := Node;
      Inc(I, 2);
    end;
  end;
end;

procedure TExpatBuilder.EndElementHandler(const Name: string);
var
  Cur: TDomNode;
begin
  Cur := CurNode;
  { back to the element above }
  CurNode := Cur.ParentNode;
  if not FNoFinishEnd then
    FinishEndElement(Cur);
end;

procedure TExpatBuilder.FinishEndElement(Node: TDomNode);
var
  I: Integer;
begin
  { only elements with rules can have white space to remove }
  I := FElemInfo.IndexOf(TElement(Node).TagName);
  if I >= 0 then
    HandleWhiteTextNodes(Node, TElementInfo(FElemInfo.Objects[I]));
  if FOptions.Filter = nil then
    Exit;
  { the root always stays }
  if Node = Document.DocumentElement then
    Exit;
  if FilterAcceptNode(Node) = FILTER_REJECT then
  begin
    CurNode.RemoveChild(Node);
    Node.Unlink;
  end;
end;

{ ---- the filters }

function TExpatBuilder.FilterResult(Value: Integer; const What: string):
  Integer;
begin
  { the rest of the file is not read }
  if Value = FILTER_INTERRUPT then
    raise EParseEscape.Create('');
  if (Value < FILTER_ACCEPT) or (Value > FILTER_SKIP) then
    raise EPyValueError.Create(What + '() returned illegal value: ' +
      IntToStr(Value));
  Result := Value;
end;

function TExpatBuilder.FilterStartContainer(Node: TDomNode): Integer;
begin
  { only the kinds of nodes that the filter wants to see }
  if FOptions.Filter.WhatToShow and
    (LongWord(1) shl (Node.NodeType - 1)) = 0 then
    Exit(FILTER_ACCEPT);
  Result := FilterResult(FOptions.Filter.StartContainer(Node),
    'startContainer');
end;

function TExpatBuilder.FilterAcceptNode(Node: TDomNode): Integer;
var
  Children: TFPList;
  Parent: TDomNode;
  I: Integer;
begin
  if FOptions.Filter.WhatToShow and
    (LongWord(1) shl (Node.NodeType - 1)) = 0 then
    Exit(FILTER_ACCEPT);
  Result := FilterResult(FOptions.Filter.AcceptNode(Node), 'acceptNode');
  if Result <> FILTER_SKIP then
    Exit;
  { the children go to the parent, and the node itself away }
  Result := FILTER_REJECT;
  { a comment or a notation has no list of children }
  if Node.ChildNodes = nil then
    Exit;
  Parent := Node.ParentNode;
  if (Parent = nil) and (Node.ChildNodes.Count > 0) then
    { the text of an entity }
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''appendChild''');
  Children := TFPList.Create;
  try
    for I := 0 to Node.ChildNodes.Count - 1 do
      Children.Add(Node.ChildNodes[I]);
    for I := 0 to Children.Count - 1 do
      Parent.AppendChild(TDomNode(Children[I]));
  finally
    Children.Free;
  end;
end;

type
  { FilterCrutch: takes over the two handlers of elements }
  TFilterCrutch = class
  protected
    FBuilder: TExpatBuilder;
    FLevel: Integer;
    FOldStart: TStartElementHandler;
    FOldEnd: TEndElementHandler;
    procedure StartElement(const Name: string;
      const Attributes: TStringArray); virtual; abstract;
    procedure EndElement(const Name: string); virtual; abstract;
  public
    constructor Create(ABuilder: TExpatBuilder);
  end;

  { leaves out all up to the end of the element }
  TRejecter = class(TFilterCrutch)
  protected
    procedure StartElement(const Name: string;
      const Attributes: TStringArray); override;
    procedure EndElement(const Name: string); override;
  public
    constructor Create(ABuilder: TExpatBuilder);
  end;

  { waits for the end of an element that is not there }
  TSkipper = class(TFilterCrutch)
  protected
    procedure StartElement(const Name: string;
      const Attributes: TStringArray); override;
    procedure EndElement(const Name: string); override;
  end;

constructor TFilterCrutch.Create(ABuilder: TExpatBuilder);
begin
  inherited Create;
  FBuilder := ABuilder;
  FBuilder.FCrutches.Add(Self);
  FOldStart := FBuilder.FParser.StartElementHandler;
  FOldEnd := FBuilder.FParser.EndElementHandler;
  FBuilder.FParser.StartElementHandler := @StartElement;
  FBuilder.FParser.EndElementHandler := @EndElement;
end;

constructor TRejecter.Create(ABuilder: TExpatBuilder);
var
  Parser: TExpatParser;
begin
  inherited Create(ABuilder);
  Parser := ABuilder.FParser;
  Parser.ProcessingInstructionHandler := nil;
  Parser.CommentHandler := nil;
  Parser.CharacterDataHandler := nil;
  Parser.StartCdataSectionHandler := nil;
  Parser.EndCdataSectionHandler := nil;
  Parser.ExternalEntityRefHandler := nil;
end;

procedure TRejecter.StartElement(const Name: string;
  const Attributes: TStringArray);
begin
  Inc(FLevel);
end;

procedure TRejecter.EndElement(const Name: string);
var
  Parser: TExpatParser;
begin
  if FLevel <> 0 then
  begin
    Dec(FLevel);
    Exit;
  end;
  { all handlers as they were }
  Parser := FBuilder.FParser;
  FBuilder.Install(Parser);
  Parser.StartElementHandler := FOldStart;
  Parser.EndElementHandler := FOldEnd;
end;

procedure TSkipper.StartElement(const Name: string;
  const Attributes: TStringArray);
var
  Node: TDomNode;
begin
  Node := FBuilder.CurNode;
  FOldStart(Name, Attributes);
  if FBuilder.CurNode <> Node then
    Inc(FLevel);
end;

procedure TSkipper.EndElement(const Name: string);
begin
  if FLevel = 0 then
  begin
    { the end of the element that was skipped }
    FBuilder.FParser.StartElementHandler := FOldStart;
    FBuilder.FParser.EndElementHandler := FOldEnd;
  end
  else
  begin
    Dec(FLevel);
    FOldEnd(Name);
  end;
end;

procedure TExpatBuilder.FinishStartElement(Node: TDomNode);
begin
  if FOptions.Filter = nil then
    Exit;
  case FilterStartContainer(Node) of
    FILTER_REJECT: TRejecter.Create(Self);
    FILTER_SKIP: TSkipper.Create(Self);
  else
    Exit;
  end;
  CurNode := Node.ParentNode;
  Node.ParentNode.RemoveChild(Node);
  Node.Unlink;
end;

procedure TExpatBuilder.HandleWhiteTextNodes(Node: TDomNode;
  Info: TElementInfo);
var
  L: TFPList;
  I: Integer;
  Child: TDomNode;
begin
  if FOptions.WhitespaceInElementContent or not Info.IsElementContent then
    Exit;
  L := TFPList.Create;
  try
    for I := 0 to Node.ChildNodes.Count - 1 do
    begin
      Child := Node.ChildNodes[I];
      { collect first, as removing changes the list }
      if (Child.NodeType = TEXT_NODE) and (Trim(TText(Child).Data) = '') then
        L.Add(Child);
    end;
    for I := 0 to L.Count - 1 do
      Node.RemoveChild(TDomNode(L[I]));
  finally
    L.Free;
  end;
end;

procedure TExpatBuilder.ElementDeclHandler(const Name: TXmlStr;
  const Model: TXmlContent);
var
  I: Integer;
  Info: TBuilderElementInfo;
begin
  { the rule for the attributes may have come first }
  I := FElemInfo.IndexOf(Name.S);
  if I < 0 then
    FElemInfo.AddObject(Name.S, TBuilderElementInfo.CreateInfo(
      Name.S, True, Model))
  else
  begin
    Info := TBuilderElementInfo(FElemInfo.Objects[I]);
    Info.HasModel := True;
    Info.Model := Model;
  end;
end;

procedure TExpatBuilder.AttlistDeclHandler(const Elem, Name: TXmlStr;
  const AType, ADefault: TXmlStr; Required: Integer);
var
  I, N: Integer;
  Info: TBuilderElementInfo;
  Empty: TXmlContent;
begin
  I := FElemInfo.IndexOf(Elem.S);
  { the rule for the element may come later }
  if I < 0 then
  begin
    Empty := Default(TXmlContent);
    Info := TBuilderElementInfo.CreateInfo(Elem.S, False, Empty);
    FElemInfo.AddObject(Elem.S, Info);
  end
  else
    Info := TBuilderElementInfo(FElemInfo.Objects[I]);
  N := Length(Info.AttrInfo);
  SetLength(Info.AttrInfo, N + 1);
  Info.AttrInfo[N].Name := Name;
  Info.AttrInfo[N].AType := AType;
  Info.AttrInfo[N].Default := ADefault;
  Info.AttrInfo[N].Required := Required;
end;

procedure TExpatBuilder.XmlDeclHandler(const Version, Encoding: TXmlStr;
  Standalone: Integer);
begin
  Document.Version := Version;
  Document.Encoding := Encoding;
  { -1 means not given }
  if Standalone >= 0 then
  begin
    if Standalone <> 0 then
      Document.Standalone := 1
    else
      Document.Standalone := 0;
  end;
end;

procedure TExpatBuilder.StartNamespaceDeclHandler(const Prefix,
  Uri: TXmlStr);
var
  N: Integer;
begin
  { keep them until the element comes }
  N := Length(FNsOrderedPrefixes);
  SetLength(FNsOrderedPrefixes, N + 1);
  FNsOrderedPrefixes[N].Prefix := Prefix;
  FNsOrderedPrefixes[N].Uri := Uri;
end;

{ ---- FragmentBuilder }

const
  FRAGMENT_SYSTEM_ID =
    'http://xml.python.org/entities/fragment-builder/internal';

constructor TFragmentBuilder.CreateFragment(AContext: TDomNode);
begin
  CreateFragment(AContext, DefaultBuilderOptions);
end;

constructor TFragmentBuilder.CreateFragment(AContext: TDomNode;
  const Options: TBuilderOptions);
begin
  if AContext = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''nodeType''');
  if AContext.NodeType = DOCUMENT_NODE then
    OriginalDocument := TDocument(AContext)
  else
    OriginalDocument := AContext.OwnerDocument;
  Context := AContext;
  inherited Create(Options);
end;

procedure TFragmentBuilder.Reset;
begin
  inherited Reset;
  Fragment := nil;
end;

function TFragmentBuilder.ParseFragmentFile(F: TStream): TDocumentFragment;
var
  Buffer, Data: RawByteString;
  N: Integer;
begin
  Data := '';
  Buffer := '';
  repeat
    SetLength(Buffer, 16 * 1024);
    N := F.Read(Buffer[1], Length(Buffer));
    if N > 0 then
      Data := Data + System.Copy(Buffer, 1, N);
  until N <= 0;
  Result := DoParse(Data, False);
end;

function TFragmentBuilder.ParseFragmentString(const S: string):
  TDocumentFragment;
begin
  Result := DoParse(S, True);
end;

function TFragmentBuilder.ParseFragmentBytes(const S: RawByteString):
  TDocumentFragment;
begin
  Result := DoParse(S, False);
end;

function NoneText(const V: TXmlStr): string;
begin
  if V.Has then
    Result := V.S
  else
    Result := 'None';
end;

function TFragmentBuilder.DoParse(const S: RawByteString; IsStr: Boolean):
  TDocumentFragment;
var
  Parser: TExpatParser;
  Doctype: TDocumentType;
  Ident, Subset: string;
begin
  FSource := S;
  FSourceIsStr := IsStr;
  Parser := GetParser;
  Doctype := OriginalDocument.Doctype;
  Ident := '';
  Subset := '';
  { the rules of the document hold for the fragment too }
  if Doctype <> nil then
  begin
    if Truthy(Doctype.InternalSubset) then
      Subset := Doctype.InternalSubset.S
    else
      Subset := GetDeclarations;
    if Truthy(Doctype.PublicId) then
      Ident := 'PUBLIC "' + Doctype.PublicId.S + '" "' +
        NoneText(Doctype.SystemId) + '"'
    else if Truthy(Doctype.SystemId) then
      Ident := 'SYSTEM "' + Doctype.SystemId.S + '"';
  end;
  { _getNSattrs finds nothing, for no node of minidom has the attribute
    that it looks for }
  try
    Parser.Parse('<!DOCTYPE wrapper'#10'  ' + Ident + ' ['#10 +
      '  <!ENTITY fragment-builder-internal'#10 +
      '    SYSTEM "' + FRAGMENT_SYSTEM_ID + '">'#10 + Subset + #10 +
      ']>'#10'<wrapper '#10'>&fragment-builder-internal;</wrapper>', True);
  except
    Reset;
    raise;
  end;
  Result := Fragment;
  Reset;
end;

{ _getDeclarations: the rules, written anew from the DocumentType }
function TFragmentBuilder.GetDeclarations: string;
var
  Doctype: TDocumentType;
  Owner: TDocument;
  Notation: TNotation;
  Entity: TEntity;
  I: Integer;
begin
  Result := '';
  { a document has no ownerDocument }
  Owner := Context.OwnerDocument;
  if Owner = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''doctype''');
  Doctype := Owner.Doctype;
  if Doctype = nil then
    Exit;
  for I := 0 to Doctype.Notations.Length - 1 do
  begin
    Notation := TNotation(Doctype.Notations.Item(I));
    if Result <> '' then
      Result := Result + #10'  ';
    Result := Result + '<!NOTATION ' + Notation.NodeName.S;
    if Truthy(Notation.PublicId) then
      Result := Result + ' PUBLIC "' + Notation.PublicId.S +
        '"'#10'             "' + NoneText(Notation.SystemId) + '">'
    else
      Result := Result + ' SYSTEM "' + NoneText(Notation.SystemId) + '">';
  end;
  for I := 0 to Doctype.Entities.Length - 1 do
  begin
    Entity := TEntity(Doctype.Entities.Item(I));
    if Result <> '' then
      Result := Result + #10'  ';
    Result := Result + '<!ENTITY ' + Entity.NodeName.S;
    if Truthy(Entity.PublicId) then
      Result := Result + ' PUBLIC "' + Entity.PublicId.S +
        '"'#10'             "' + NoneText(Entity.SystemId) + '"'
    else if Truthy(Entity.SystemId) then
      Result := Result + ' SYSTEM "' + Entity.SystemId.S + '"'
    else
    begin
      if Entity.FirstChild = nil then
        raise EPyAttributeError.Create(
          '''NoneType'' object has no attribute ''data''');
      Result := Result + ' "' + TText(Entity.FirstChild).Data + '"';
    end;
    if Truthy(Entity.NotationName) then
      Result := Result + ' NOTATION ' + Entity.NotationName.S;
    Result := Result + '>';
  end;
end;

function TFragmentBuilder.ExternalEntityRefHandler(const AContext, Base,
  SystemId, PublicId: TXmlStr): Integer;
var
  OldDocument: TDocument;
  OldCurNode: TDomNode;
  Parser: TExpatParser;
begin
  if SystemId.S <> FRAGMENT_SYSTEM_ID then
    Exit(inherited ExternalEntityRefHandler(AContext, Base, SystemId,
      PublicId));
  { the text of the fragment stands here, and goes into a fragment of the
    real document }
  OldDocument := Document;
  OldCurNode := CurNode;
  Parser := FParser.ExternalEntityParserCreate(AContext);
  try
    Document := OriginalDocument;
    Fragment := Document.CreateDocumentFragment;
    CurNode := Fragment;
    try
      if FSourceIsStr then
        Parser.Parse(FSource, True)
      else
        Parser.ParseBytes(FSource, True);
    finally
      CurNode := OldCurNode;
      Document := OldDocument;
      FSource := '';
    end;
  finally
    Parser.Free;
  end;
  Result := -1;
end;

{ InternalSubsetExtractor }

destructor TInternalSubsetExtractor.Destroy;
begin
  FSubset.Free;
  inherited Destroy;
end;

function TInternalSubsetExtractor.GetSubset: TXmlStr;
begin
  if FHasSubset then
    Result := XStr(FSubsetText)
  else
    Result := XNone;
end;

function TInternalSubsetExtractor.ParseString(const S: string): TDocument;
begin
  Result := nil;
  try
    { only the rules are wanted, so free the document at once }
    inherited ParseString(S).Free;
  except
    on EParseEscape do ;
  end;
end;

function TInternalSubsetExtractor.ParseStringBytes(const S: RawByteString):
  TDocument;
begin
  Result := nil;
  try
    inherited ParseStringBytes(S).Free;
  except
    on EParseEscape do ;
  end;
end;

procedure TInternalSubsetExtractor.Install(Parser: TExpatParser);
begin
  { all other parts are of no interest here }
  Parser.StartDoctypeDeclHandler := @StartDoctypeDeclHandler;
  Parser.StartElementHandler := @StartElementHandler;
end;

procedure TInternalSubsetExtractor.StartDoctypeDeclHandler(
  const DoctypeName, SystemId, PublicId: TXmlStr;
  HasInternalSubset: Integer);
var
  Parser: TExpatParser;
begin
  if HasInternalSubset <> 0 then
  begin
    Parser := GetParser;
    FreeAndNil(FSubset);
    FSubset := TStringList.Create;
    { this handler gets everything as it was written }
    Parser.DefaultHandler := @SubsetDefaultHandler;
    Parser.EndDoctypeDeclHandler := @EndDoctypeDeclHandler;
  end
  { no rules at all, so stop here }
  else
    raise EParseEscape.Create('');
end;

procedure TInternalSubsetExtractor.SubsetDefaultHandler(const Data: string);
begin
  FSubset.Add(Data);
end;

procedure TInternalSubsetExtractor.EndDoctypeDeclHandler;
var
  S: string;
  I: Integer;
begin
  S := '';
  { put the pieces together }
  for I := 0 to FSubset.Count - 1 do
    S := S + FSubset[I];
  { one kind of line end }
  S := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  S := StringReplace(S, #13, #10, [rfReplaceAll]);
  FSubsetText := S;
  FHasSubset := True;
  { the rest of the file is not needed }
  raise EParseEscape.Create('');
end;

procedure TInternalSubsetExtractor.StartElementHandler(const Name: string;
  const Attributes: TStringArray);
begin
  { the first element: there are no more rules }
  raise EParseEscape.Create('');
end;

function NewBuilder(Namespaces: Boolean): TExpatBuilder;
var
  O: TBuilderOptions;
begin
  O := DefaultBuilderOptions;
  O.Namespaces := Namespaces;
  Result := TExpatBuilder.Create(O);
end;

function ExpatParse(const FileName: string; Namespaces: Boolean): TDocument;
var
  F: TFileStream;
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := ExpatParse(F, Namespaces);
  finally
    F.Free;
  end;
end;

function ExpatParse(F: TStream; Namespaces: Boolean): TDocument;
var
  B: TExpatBuilder;
begin
  B := NewBuilder(Namespaces);
  try
    Result := B.ParseFile(F);
  finally
    B.Free;
  end;
end;

function ExpatParseString(const S: string; Namespaces: Boolean): TDocument;
var
  B: TExpatBuilder;
begin
  B := NewBuilder(Namespaces);
  try
    Result := B.ParseString(S);
  finally
    B.Free;
  end;
end;

function ExpatParseStringBytes(const S: RawByteString;
  Namespaces: Boolean): TDocument;
var
  B: TExpatBuilder;
begin
  B := NewBuilder(Namespaces);
  try
    Result := B.ParseStringBytes(S);
  finally
    B.Free;
  end;
end;

function Parse(const FileName: string): TDocument;
begin
  Result := ExpatParse(FileName);
end;

function Parse(F: TStream): TDocument;
begin
  Result := ExpatParse(F);
end;

function ParseString(const S: string): TDocument;
begin
  Result := ExpatParseString(S);
end;

function ParseStringBytes(const S: RawByteString): TDocument;
begin
  Result := ExpatParseStringBytes(S);
end;

function NewFragmentBuilder(Context: TDomNode; Namespaces: Boolean):
  TFragmentBuilder;
var
  O: TBuilderOptions;
begin
  O := DefaultBuilderOptions;
  O.Namespaces := Namespaces;
  Result := TFragmentBuilder.CreateFragment(Context, O);
end;

function ParseFragment(const FileName: string; Context: TDomNode;
  Namespaces: Boolean): TDocumentFragment;
var
  F: TFileStream;
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := ParseFragment(F, Context, Namespaces);
  finally
    F.Free;
  end;
end;

function ParseFragment(F: TStream; Context: TDomNode;
  Namespaces: Boolean): TDocumentFragment;
var
  B: TFragmentBuilder;
begin
  B := NewFragmentBuilder(Context, Namespaces);
  try
    Result := B.ParseFragmentFile(F);
  finally
    B.Free;
  end;
end;

function ParseFragmentString(const S: string; Context: TDomNode;
  Namespaces: Boolean): TDocumentFragment;
var
  B: TFragmentBuilder;
begin
  B := NewFragmentBuilder(Context, Namespaces);
  try
    Result := B.ParseFragmentString(S);
  finally
    B.Free;
  end;
end;

function ParseFragmentBytes(const S: RawByteString; Context: TDomNode;
  Namespaces: Boolean): TDocumentFragment;
var
  B: TFragmentBuilder;
begin
  B := NewFragmentBuilder(Context, Namespaces);
  try
    Result := B.ParseFragmentBytes(S);
  finally
    B.Free;
  end;
end;

procedure InitTypeInfoMap;
const
  K: array[0..8] of string = ('CDATA', 'ENUM', 'ENTITY', 'ENTITIES', 'ID',
    'IDREF', 'IDREFS', 'NMTOKEN', 'NMTOKENS');
  V: array[0..8] of string = ('cdata', 'enumeration', 'entity', 'entities',
    'id', 'idref', 'idrefs', 'nmtoken', 'nmtokens');
var
  I: Integer;
begin
  GTypeInfoMap := TStringList.Create;
  GTypeInfoMap.OwnsObjects := True;
  for I := 0 to High(K) do
    { the names of the rules, and those that Python shows }
    GTypeInfoMap.AddObject(K[I], TTypeInfo.Create(XNone, XStr(V[I])));
end;

initialization
  GImplementation := TDOMImplementation.Create;
  GNoType := TTypeInfo.Create(XNone, XNone);
  InitTypeInfoMap;

finalization
  GTypeInfoMap.Free;
  GImplementation.Free;
  GNoType.Free;
end.
