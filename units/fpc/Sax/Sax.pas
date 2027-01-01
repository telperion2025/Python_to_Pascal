unit Sax;

{ Sax - Free Pascal port of Python's xml.sax.

  Translated from CPython 3.12 Lib/xml/sax: __init__.py (parse,
  parseString, make_parser), _exceptions.py, handler.py, xmlreader.py,
  saxutils.py and expatreader.py, in that order, over the Expat unit
  (pyexpat).

  Adaptations:
  - A handler is an object of the handler class (TContentHandler,
    TDTDHandler, TEntityResolver, TErrorHandler, TLexicalHandler) whose
    virtual methods are overridden. A reader does not own the handlers
    that it is given; it owns the default handlers it makes itself.
  - A string that Python passes as None is a TXmlStr of the Expat unit
    (Has is False for None). A line or column number that can be None
    is a TOptInt.
  - The attributes of startElement are a TAttributesImpl, those of
    startElementNS a TAttributesNSImpl, whose names are TSaxName pairs
    (uri or None, localname). The two are separate classes, since their
    keys have different types; the reader frees the attributes after
    the call (Copy keeps them). A TAttributesNSImpl is made from the
    names, values and qnames in the same order.
  - A feature is a Boolean. getProperty and setProperty take a TObject:
    the lexical handler is a TLexicalHandler, and the interning dict is
    only a marker, since Pascal strings have no identity to intern.
    The xml-string property is a string, so it is read with
    GetPropertyString.
  - An error handler is given the exception and either raises it or
    returns; the reader frees an exception that is not raised.
    SAXException keeps the exception it wraps (for the expat error, a
    copy). SAXParseException takes the public id from the locator when
    it is made, as it takes the system id.
  - ExpatParser is TSaxExpatParser (TExpatParser is pyexpat's parser).
    The ExpatParser is its own locator in Python; here a TExpatLocator
    over it stands for it. The locators that a parser gives out belong
    to the parser.
  - A stream is a PyIO stream: a character stream is a TTextIOBase, a
    byte stream a TBinaryIOBase. An InputSource does not own the
    streams it is given; it owns the file that prepare_input_source
    opens. A reader owns the InputSources that it makes for a system id
    or a stream, and those that an entity resolver returns.
  - XMLFilterBase is a reader that hands its parent four handler
    objects which call its own virtual handler methods.
  - prepare_input_source opens files, and a URL with the function in
    UrlOpenHook, which the unit XmlBuilder sets to urlopen: a program
    that reads no URLs needs no sockets. Without it a URL raises
    NotImplementedError. os.PathLike sources are strings.
  - XMLGenerator without an output writes UTF-8 to the standard output.
  - make_parser knows the one driver, xml.sax.expatreader; another name
    is a module that cannot be imported and is skipped. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, Expat;

const
  { handler.py }
  version = '2.0beta';

  feature_namespaces = 'http://xml.org/sax/features/namespaces';
  feature_namespace_prefixes =
    'http://xml.org/sax/features/namespace-prefixes';
  feature_string_interning =
    'http://xml.org/sax/features/string-interning';
  feature_validation = 'http://xml.org/sax/features/validation';
  feature_external_ges =
    'http://xml.org/sax/features/external-general-entities';
  feature_external_pes =
    'http://xml.org/sax/features/external-parameter-entities';
  all_features: array[0..5] of string = (feature_namespaces,
    feature_namespace_prefixes, feature_string_interning,
    feature_validation, feature_external_ges, feature_external_pes);

  property_lexical_handler = 'http://xml.org/sax/properties/lexical-handler';
  property_declaration_handler =
    'http://xml.org/sax/properties/declaration-handler';
  property_dom_node = 'http://xml.org/sax/properties/dom-node';
  property_xml_string = 'http://xml.org/sax/properties/xml-string';
  property_encoding = 'http://www.python.org/sax/properties/encoding';
  property_interning_dict =
    'http://www.python.org/sax/properties/interning-dict';
  all_properties: array[0..5] of string = (property_lexical_handler,
    property_dom_node, property_declaration_handler, property_xml_string,
    property_encoding, property_interning_dict);

  { expatreader.py }
  expatreader_version = '0.20';

type
  { an int, or None }
  TOptInt = record
    Has: Boolean;
    Value: Int64;
  end;

  { the (uri, localname) pair of a namespace name; Uri is None outside
    any namespace }
  TSaxName = record
    Uri: TXmlStr;
    Local: string;
  end;
  TSaxNameArray = array of TSaxName;

  { ==== _exceptions.py ==== }

  ESAXException = class(EPyError)
  private
    FMsg: string;
    FException: Exception;
  public
    { the SAX exception owns AException }
    constructor Create(const Msg: string; AException: Exception = nil);
    destructor Destroy; override;
    function GetMessage: string;
    function GetException: Exception;
    function PyName: string; override;
  end;

  TLocator = class;

  ESAXParseException = class(ESAXException)
  private
    FSystemId, FPublicId: TXmlStr;
    FColNum, FLineNum: TOptInt;
  public
    constructor Create(const Msg: string; AException: Exception;
      Locator: TLocator);
    function GetColumnNumber: TOptInt;
    function GetLineNumber: TOptInt;
    function GetPublicId: TXmlStr;
    function GetSystemId: TXmlStr;
    function PyName: string; override;
  end;

  ESAXNotRecognizedException = class(ESAXException)
  public
    function PyName: string; override;
  end;

  ESAXNotSupportedException = class(ESAXException)
  public
    function PyName: string; override;
  end;

  ESAXReaderNotAvailable = class(ESAXNotSupportedException)
  public
    function PyName: string; override;
  end;

  { ==== xmlreader.py: Locator, InputSource and the attributes ==== }

  TLocator = class
  public
    function GetColumnNumber: TOptInt; virtual;
    function GetLineNumber: TOptInt; virtual;
    function GetPublicId: TXmlStr; virtual;
    function GetSystemId: TXmlStr; virtual;
  end;

  TInputSource = class
  private
    FSystemId, FPublicId, FEncoding: TXmlStr;
    FByteFile: TBinaryIOBase;
    FCharFile: TTextIOBase;
    FOwnedFile: TBinaryIOBase;
  public
    constructor Create; overload;
    constructor Create(const SystemId: string); overload;
    destructor Destroy; override;
    procedure SetPublicId(const PublicId: TXmlStr); overload;
    procedure SetPublicId(const PublicId: string); overload;
    function GetPublicId: TXmlStr;
    procedure SetSystemId(const SystemId: TXmlStr); overload;
    procedure SetSystemId(const SystemId: string); overload;
    function GetSystemId: TXmlStr;
    procedure SetEncoding(const Encoding: TXmlStr); overload;
    procedure SetEncoding(const Encoding: string); overload;
    function GetEncoding: TXmlStr;
    procedure SetByteStream(ByteFile: TBinaryIOBase);
    function GetByteStream: TBinaryIOBase;
    procedure SetCharacterStream(CharFile: TTextIOBase);
    function GetCharacterStream: TTextIOBase;
  end;

  TAttributesImpl = class
  private
    FNames, FValues: TStringArray;
    function IndexOf(const Name: string): Integer;
  public
    constructor Create(const Names, Values: TStringArray);
    function GetLength: Integer;
    function GetType(const Name: string): string;
    function GetValue(const Name: string): string;
    function GetValueByQName(const Name: string): string;
    function GetNameByQName(const Name: string): string;
    function GetQNameByName(const Name: string): string;
    function GetNames: TStringArray;
    function GetQNames: TStringArray;
    { len() }
    function Count: Integer;
    function Keys: TStringArray;
    function Contains(const Name: string): Boolean;
    function Get(const Name: string; const Alternative: string = ''):
      string;
    function Copy: TAttributesImpl;
    { items(): the names and the values }
    function Values: TStringArray;
    property Items[const Name: string]: string read GetValue; default;
  end;

  TAttributesNSImpl = class
  private
    FNames: TSaxNameArray;
    FValues, FQNames: TStringArray;
    function IndexOf(const Name: TSaxName): Integer;
  public
    constructor Create(const Names: TSaxNameArray;
      const Values, QNames: TStringArray);
    function GetLength: Integer;
    function GetType(const Name: TSaxName): string;
    function GetValue(const Name: TSaxName): string;
    function GetValueByQName(const Name: string): string;
    function GetNameByQName(const Name: string): TSaxName;
    function GetQNameByName(const Name: TSaxName): string;
    function GetNames: TSaxNameArray;
    function GetQNames: TStringArray;
    function Count: Integer;
    function Keys: TSaxNameArray;
    function Contains(const Name: TSaxName): Boolean;
    function Get(const Name: TSaxName; const Alternative: string = ''):
      string;
    function Copy: TAttributesNSImpl;
    function Values: TStringArray;
    property Items[const Name: TSaxName]: string read GetValue; default;
  end;

  { ==== handler.py ==== }

  TErrorHandler = class
  public
    procedure Error(E: ESAXParseException); virtual;
    procedure FatalError(E: ESAXParseException); virtual;
    procedure Warning(E: ESAXParseException); virtual;
  end;

  TContentHandler = class
  protected
    FLocator: TLocator;
  public
    constructor Create; virtual;
    procedure SetDocumentLocator(ALocator: TLocator); virtual;
    procedure StartDocument; virtual;
    procedure EndDocument; virtual;
    procedure StartPrefixMapping(const Prefix, Uri: TXmlStr); virtual;
    procedure EndPrefixMapping(const Prefix: TXmlStr); virtual;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      virtual;
    procedure EndElement(const Name: string); virtual;
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); virtual;
    procedure EndElementNS(const Name: TSaxName; const QName: TXmlStr);
      virtual;
    procedure Characters(const Content: string); virtual;
    procedure IgnorableWhitespace(const Whitespace: string); virtual;
    procedure ProcessingInstruction(const Target, Data: string); virtual;
    procedure SkippedEntity(const Name: string); virtual;
    property Locator: TLocator read FLocator;
  end;

  TDTDHandler = class
  public
    procedure NotationDecl(const Name, PublicId, SystemId: TXmlStr);
      virtual;
    procedure UnparsedEntityDecl(const Name, PublicId, SystemId,
      NData: TXmlStr); virtual;
  end;

  TEntityResolver = class
  public
    { a new InputSource, which the reader takes }
    function ResolveEntity(const PublicId, SystemId: TXmlStr):
      TInputSource; virtual;
  end;

  TLexicalHandler = class
  public
    procedure Comment(const Content: string); virtual;
    procedure StartDTD(const Name, PublicId, SystemId: TXmlStr); virtual;
    procedure EndDTD; virtual;
    procedure StartCDATA; virtual;
    procedure EndCDATA; virtual;
  end;

  { ==== xmlreader.py: XMLReader and IncrementalParser ==== }

  TXMLReader = class
  protected
    FContHandler: TContentHandler;
    FDTDHandler: TDTDHandler;
    FEntHandler: TEntityResolver;
    FErrHandler: TErrorHandler;
    FDefaults: TObjectList;
    FSources: TObjectList;
    function Own(Source: TInputSource): TInputSource;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Parse(Source: TInputSource); virtual; overload;
    { parse(system id) }
    procedure Parse(const SystemId: string); overload;
    { parse(file) }
    procedure Parse(Stream: TIOBase); overload;
    function GetContentHandler: TContentHandler;
    procedure SetContentHandler(Handler: TContentHandler); virtual;
    function GetDTDHandler: TDTDHandler;
    procedure SetDTDHandler(Handler: TDTDHandler); virtual;
    function GetEntityResolver: TEntityResolver;
    procedure SetEntityResolver(Resolver: TEntityResolver); virtual;
    function GetErrorHandler: TErrorHandler;
    procedure SetErrorHandler(Handler: TErrorHandler); virtual;
    procedure SetLocale(const Locale: string); virtual;
    function GetFeature(const Name: string): Boolean; virtual;
    procedure SetFeature(const Name: string; State: Boolean); virtual;
    function GetProperty(const Name: string): TObject; virtual;
    procedure SetProperty(const Name: string; Value: TObject); virtual;
    function GetPropertyString(const Name: string): RawByteString;
      virtual;
  end;

  TIncrementalParser = class(TXMLReader)
  protected
    FBufSize: Integer;
    { IncrementalParser.parse, which a subclass calls by name }
    procedure IncrementalParse(Source: TInputSource);
  public
    constructor Create(BufSize: Integer = 65536);
    procedure Parse(Source: TInputSource); override; overload;
    { feed(str) }
    procedure Feed(const Data: string; IsFinal: Boolean = False);
      virtual;
    { feed(bytes) }
    procedure FeedBytes(const Data: RawByteString;
      IsFinal: Boolean = False); virtual;
    procedure PrepareParser(Source: TInputSource); virtual;
    procedure Close; virtual;
    procedure Reset; virtual;
  end;

  { ==== saxutils.py ==== }

  { a dict of namespace uris (or None) and their prefixes (or None) }
  TNsContext = class
  private
    FUris, FPrefixes: array of TXmlStr;
    function IndexOf(const Uri: TXmlStr): Integer;
  public
    function Copy: TNsContext;
    procedure Put(const Uri, Prefix: TXmlStr);
    { KeyError for an unknown uri }
    function Lookup(const Uri: TXmlStr): TXmlStr;
  end;

  TXMLGenerator = class(TContentHandler)
  private
    FOut: TTextIOBase;
    FWrapper: TTextIOWrapper;
    FStdout: TBinaryIOBase;
    FContexts: TObjectList;
    FNsContexts: TFPList;
    FCurrentContext: TNsContext;
    FUndeclaredPrefixes, FUndeclaredUris: array of TXmlStr;
    FEncoding: string;
    FShortEmptyElements: Boolean;
    FPendingStartElement: Boolean;
    procedure Write(const S: string);
    function QualName(const Name: TSaxName): string;
    procedure FinishPendingStartElement;
  public
    { Out is a TTextIOBase, a TBinaryIOBase (written in Encoding), or
      nil for the standard output }
    constructor Create(AOut: TIOBase; const Encoding: string = 'iso-8859-1';
      ShortEmptyElements: Boolean = False); reintroduce;
    constructor Create; override;
    destructor Destroy; override;
    procedure StartDocument; override;
    procedure EndDocument; override;
    procedure StartPrefixMapping(const Prefix, Uri: TXmlStr); override;
    procedure EndPrefixMapping(const Prefix: TXmlStr); override;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      override;
    procedure EndElement(const Name: string); override;
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); override;
    procedure EndElementNS(const Name: TSaxName; const QName: TXmlStr);
      override;
    procedure Characters(const Content: string); override;
    procedure IgnorableWhitespace(const Content: string); override;
    procedure ProcessingInstruction(const Target, Data: string); override;
  end;

  TXMLFilterBase = class;

  TFilterContent = class(TContentHandler)
  private
    FFilter: TXMLFilterBase;
  public
    procedure SetDocumentLocator(ALocator: TLocator); override;
    procedure StartDocument; override;
    procedure EndDocument; override;
    procedure StartPrefixMapping(const Prefix, Uri: TXmlStr); override;
    procedure EndPrefixMapping(const Prefix: TXmlStr); override;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      override;
    procedure EndElement(const Name: string); override;
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); override;
    procedure EndElementNS(const Name: TSaxName; const QName: TXmlStr);
      override;
    procedure Characters(const Content: string); override;
    procedure IgnorableWhitespace(const Whitespace: string); override;
    procedure ProcessingInstruction(const Target, Data: string); override;
    procedure SkippedEntity(const Name: string); override;
  end;

  TFilterDTD = class(TDTDHandler)
  private
    FFilter: TXMLFilterBase;
  public
    procedure NotationDecl(const Name, PublicId, SystemId: TXmlStr);
      override;
    procedure UnparsedEntityDecl(const Name, PublicId, SystemId,
      NData: TXmlStr); override;
  end;

  TFilterResolver = class(TEntityResolver)
  private
    FFilter: TXMLFilterBase;
  public
    function ResolveEntity(const PublicId, SystemId: TXmlStr):
      TInputSource; override;
  end;

  TFilterError = class(TErrorHandler)
  private
    FFilter: TXMLFilterBase;
  public
    procedure Error(E: ESAXParseException); override;
    procedure FatalError(E: ESAXParseException); override;
    procedure Warning(E: ESAXParseException); override;
  end;

  TXMLFilterBase = class(TXMLReader)
  private
    FParent: TXMLReader;
    FAsContent: TFilterContent;
    FAsDTD: TFilterDTD;
    FAsResolver: TFilterResolver;
    FAsError: TFilterError;
  public
    constructor Create(AParent: TXMLReader = nil);
    destructor Destroy; override;
    { ErrorHandler methods }
    procedure Error(E: ESAXParseException); virtual;
    procedure FatalError(E: ESAXParseException); virtual;
    procedure Warning(E: ESAXParseException); virtual;
    { ContentHandler methods }
    procedure SetDocumentLocator(ALocator: TLocator); virtual;
    procedure StartDocument; virtual;
    procedure EndDocument; virtual;
    procedure StartPrefixMapping(const Prefix, Uri: TXmlStr); virtual;
    procedure EndPrefixMapping(const Prefix: TXmlStr); virtual;
    procedure StartElement(const Name: string; Attrs: TAttributesImpl);
      virtual;
    procedure EndElement(const Name: string); virtual;
    procedure StartElementNS(const Name: TSaxName; const QName: TXmlStr;
      Attrs: TAttributesNSImpl); virtual;
    procedure EndElementNS(const Name: TSaxName; const QName: TXmlStr);
      virtual;
    procedure Characters(const Content: string); virtual;
    procedure IgnorableWhitespace(const Chars: string); virtual;
    procedure ProcessingInstruction(const Target, Data: string); virtual;
    procedure SkippedEntity(const Name: string); virtual;
    { DTDHandler methods }
    procedure NotationDecl(const Name, PublicId, SystemId: TXmlStr);
      virtual;
    procedure UnparsedEntityDecl(const Name, PublicId, SystemId,
      NData: TXmlStr); virtual;
    { EntityResolver methods }
    function ResolveEntity(const PublicId, SystemId: TXmlStr):
      TInputSource; virtual;
    { XMLReader methods }
    procedure Parse(Source: TInputSource); override; overload;
    procedure SetLocale(const Locale: string); override;
    function GetFeature(const Name: string): Boolean; override;
    procedure SetFeature(const Name: string; State: Boolean); override;
    function GetProperty(const Name: string): TObject; override;
    procedure SetProperty(const Name: string; Value: TObject); override;
    function GetPropertyString(const Name: string): RawByteString;
      override;
    { XMLFilter methods }
    function GetParent: TXMLReader;
    procedure SetParent(AParent: TXMLReader);
  end;

  { ==== expatreader.py ==== }

  TSaxExpatParser = class;

  TExpatLocator = class(TLocator)
  private
    FRef: TSaxExpatParser;
  public
    constructor Create(Parser: TSaxExpatParser);
    function GetColumnNumber: TOptInt; override;
    function GetLineNumber: TOptInt; override;
    function GetPublicId: TXmlStr; override;
    function GetSystemId: TXmlStr; override;
  end;

  TParserState = (psNone, psOpen, psClosed);

  TEntityFrame = record
    Parser: TExpatParser;
    Source: TInputSource;
  end;

  { xml.sax.expatreader.ExpatParser }
  TSaxExpatParser = class(TIncrementalParser)
  private
    FSource: TInputSource;
    FParser: TExpatParser;
    { None, a parser, or the _ClosedParser with its error position }
    FParserState: TParserState;
    FClosedColumn, FClosedLine: Int64;
    FNamespaces: Boolean;
    FLexHandlerProp: TLexicalHandler;
    FParsing: Boolean;
    FEntityStack: array of TEntityFrame;
    FExternalGes: Boolean;
    FInterning: TObject;
    FInterningDict: TObject;
    FLocators: TObjectList;
    FSelf: TExpatLocator;
    procedure FeedData(const Data: RawByteString; IsStr, IsFinal: Boolean);
    procedure FatalExpatError(E: EExpatError);
    procedure CloseSource;
    procedure ResetContHandler;
    procedure ResetLexHandlerProp;
    procedure FreeParsers;
    { the handlers of the expat parser }
    procedure StartElementH(const Name: string; const Attrs: TStringArray);
    procedure EndElementH(const Name: string);
    procedure StartElementNSH(const Name: string;
      const Attrs: TStringArray);
    procedure EndElementNSH(const Name: string);
    procedure ProcessingInstructionH(const Target: string;
      const Data: TXmlStr);
    procedure StartNamespaceDeclH(const Prefix, Uri: TXmlStr);
    procedure EndNamespaceDeclH(const Prefix: TXmlStr);
    procedure CommentH(const Data: TXmlStr);
    procedure StartDoctypeDeclH(const Name, SysId, PubId: TXmlStr;
      HasInternalSubset: Integer);
    procedure UnparsedEntityDeclH(const Name, Base, SysId, PubId,
      NotationName: TXmlStr);
    procedure NotationDeclH(const Name, Base, SysId, PubId: TXmlStr);
    function ExternalEntityRefH(const Context, Base, SysId,
      PubId: TXmlStr): Integer;
    procedure SkippedEntityH(const Name: TXmlStr; IsPe: Integer);
  public
    constructor Create(NamespaceHandling: Boolean = False;
      BufSize: Integer = 65536 - 20);
    destructor Destroy; override;
    procedure Parse(Source: TInputSource); override; overload;
    procedure PrepareParser(Source: TInputSource); override;
    procedure SetContentHandler(Handler: TContentHandler); override;
    function GetFeature(const Name: string): Boolean; override;
    procedure SetFeature(const Name: string; State: Boolean); override;
    function GetProperty(const Name: string): TObject; override;
    procedure SetProperty(const Name: string; Value: TObject); override;
    function GetPropertyString(const Name: string): RawByteString;
      override;
    procedure Feed(const Data: string; IsFinal: Boolean = False);
      override;
    procedure FeedBytes(const Data: RawByteString;
      IsFinal: Boolean = False); override;
    procedure Flush;
    procedure Close; override;
    procedure Reset; override;
    { the Locator methods of ExpatParser }
    function GetColumnNumber: TOptInt;
    function GetLineNumber: TOptInt;
    function GetPublicId: TXmlStr;
    function GetSystemId: TXmlStr;
  end;

{ ==== saxutils.py ==== }

{ escape(data, entities): Entities are the pairs key, value in order }
function Escape(const Data: string): string; overload;
function Escape(const Data: string; const Entities: array of string):
  string; overload;
function Unescape(const Data: string): string; overload;
function Unescape(const Data: string; const Entities: array of string):
  string; overload;
function QuoteAttr(const Data: string): string; overload;
function QuoteAttr(const Data: string; const Entities: array of string):
  string; overload;

{ prepare_input_source: a new InputSource for a system id or a stream
  (the caller owns it), or the InputSource itself }
function PrepareInputSource(const SystemId: string;
  const Base: string = ''): TInputSource; overload;
function PrepareInputSource(Stream: TIOBase;
  const Base: string = ''): TInputSource; overload;
function PrepareInputSource(Source: TInputSource;
  const Base: string = ''): TInputSource; overload;

type
  { urllib.request.urlopen; the source frees the stream }
  TSaxUrlOpen = function(const Url: string): TBinaryIOBase;

var
  { set by the unit XmlBuilder }
  UrlOpenHook: TSaxUrlOpen = nil;

{ ==== expatreader.py ==== }

function CreateParser(NamespaceHandling: Boolean = False;
  BufSize: Integer = 65536 - 20): TSaxExpatParser;

{ ==== __init__.py ==== }

{ ErrorHandler nil is a new ErrorHandler() }
procedure Parse(const SystemId: string; Handler: TContentHandler;
  ErrorHandler: TErrorHandler = nil); overload;
procedure Parse(Stream: TIOBase; Handler: TContentHandler;
  ErrorHandler: TErrorHandler = nil); overload;
procedure Parse(Source: TInputSource; Handler: TContentHandler;
  ErrorHandler: TErrorHandler = nil); overload;
{ parseString(str) }
procedure ParseString(const S: string; Handler: TContentHandler;
  ErrorHandler: TErrorHandler = nil);
{ parseString(bytes) }
procedure ParseStringBytes(const B: RawByteString;
  Handler: TContentHandler; ErrorHandler: TErrorHandler = nil);
{ the caller frees the reader }
function MakeParser: TXMLReader; overload;
function MakeParser(const ParserList: array of string): TXMLReader;
  overload;
function DefaultParserList: TStringArray;

function OptInt(V: Int64): TOptInt;
function OptIntNone: TOptInt;
function SaxName(const Local: string): TSaxName; overload;
function SaxName(const Uri, Local: string): TSaxName; overload;
{ repr() of the pair }
function SaxNameRepr(const Name: TSaxName): string;

implementation

uses
  StringX, OsPath, UrlParser;

var
  GDefaultParserList: TStringArray;

{ ==== helpers ==== }

{ a number that may be missing, as Python's int or None }
function OptInt(V: Int64): TOptInt;
begin
  Result.Has := True;
  Result.Value := V;
end;

function OptIntNone: TOptInt;
begin
  Result.Has := False;
  Result.Value := 0;
end;

{ a name without a namespace }
function SaxName(const Local: string): TSaxName;
begin
  Result.Uri := XmlStrNone;
  Result.Local := Local;
end;

function SaxName(const Uri, Local: string): TSaxName;
begin
  Result.Uri := XmlStrOf(Uri);
  Result.Local := Local;
end;

{ the Python text of a string or None }
function XmlRepr(const S: TXmlStr): string;
begin
  if S.Has then
    Result := PythonReprStr(S.S)
  else
    Result := 'None';
end;

function SaxNameRepr(const Name: TSaxName): string;
begin
  Result := '(' + XmlRepr(Name.Uri) + ', ' + PythonReprStr(Name.Local) +
    ')';
end;

{ '%s' % s }
function XmlStrText(const S: TXmlStr): string;
begin
  if S.Has then
    Result := S.S
  else
    Result := 'None';
end;

{ two missing ones are the same }
function SameXmlStr(const A, B: TXmlStr): Boolean;
begin
  Result := (A.Has = B.Has) and (not A.Has or (A.S = B.S));
end;

function SameSaxName(const A, B: TSaxName): Boolean;
begin
  Result := SameXmlStr(A.Uri, B.Uri) and (A.Local = B.Local);
end;

{ str.split(): the words between runs of whitespace }
function SplitWhite(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and (S[I] in [' ', #9, #10, #11, #12, #13,
      #28..#31]) do
      Inc(I);
    if I > Length(S) then
      Break;
    Start := I;
    while (I <= Length(S)) and not (S[I] in [' ', #9, #10, #11, #12, #13,
      #28..#31]) do
      Inc(I);
    SetLength(Result, N + 1);
    Result[N] := System.Copy(S, Start, I - Start);
    Inc(N);
  end;
end;

{ ==== _exceptions.py ==== }

constructor ESAXException.Create(const Msg: string; AException: Exception);
begin
  inherited Create(Msg);
  { the message without the place, for GetMessage }
  FMsg := Msg;
  FException := AException;
end;

destructor ESAXException.Destroy;
begin
  { the inner exception belongs to this one }
  FException.Free;
  inherited Destroy;
end;

function ESAXException.GetMessage: string;
begin
  Result := FMsg;
end;

function ESAXException.GetException: Exception;
begin
  Result := FException;
end;

{ the name of the Python class, for messages }
function ESAXException.PyName: string;
begin
  Result := 'SAXException';
end;

constructor ESAXParseException.Create(const Msg: string;
  AException: Exception; Locator: TLocator);
var
  SysId, LineNum, ColNum: string;
begin
  inherited Create(Msg, AException);
  { ask the locator now, as it moves on }
  FSystemId := Locator.GetSystemId;
  FColNum := Locator.GetColumnNumber;
  FLineNum := Locator.GetLineNumber;
  FPublicId := Locator.GetPublicId;
  { __str__ }
  if FSystemId.Has then
    SysId := FSystemId.S
  else
    SysId := '<unknown>';
  if FLineNum.Has then
    LineNum := IntToStr(FLineNum.Value)
  else
    LineNum := '?';
  if FColNum.Has then
    ColNum := IntToStr(FColNum.Value)
  else
    ColNum := '?';
  Message := Format('%s:%s:%s: %s', [SysId, LineNum, ColNum, Msg]);
end;

function ESAXParseException.GetColumnNumber: TOptInt;
begin
  Result := FColNum;
end;

function ESAXParseException.GetLineNumber: TOptInt;
begin
  Result := FLineNum;
end;

function ESAXParseException.GetPublicId: TXmlStr;
begin
  Result := FPublicId;
end;

function ESAXParseException.GetSystemId: TXmlStr;
begin
  Result := FSystemId;
end;

function ESAXParseException.PyName: string;
begin
  Result := 'SAXParseException';
end;

function ESAXNotRecognizedException.PyName: string;
begin
  Result := 'SAXNotRecognizedException';
end;

function ESAXNotSupportedException.PyName: string;
begin
  Result := 'SAXNotSupportedException';
end;

function ESAXReaderNotAvailable.PyName: string;
begin
  Result := 'SAXReaderNotAvailable';
end;

{ ==== handler.py ==== }

procedure TErrorHandler.Error(E: ESAXParseException);
begin
  { the caller made the exception; raising it hands it over }
  raise E;
end;

procedure TErrorHandler.FatalError(E: ESAXParseException);
begin
  raise E;
end;

procedure TErrorHandler.Warning(E: ESAXParseException);
begin
  { a warning is only printed }
  WriteLn(E.Message);
end;

constructor TContentHandler.Create;
begin
  inherited Create;
  FLocator := nil;
end;

procedure TContentHandler.SetDocumentLocator(ALocator: TLocator);
begin
  FLocator := ALocator;
end;

{ the handlers do nothing; a program overrides what it needs }
procedure TContentHandler.StartDocument;
begin
end;

procedure TContentHandler.EndDocument;
begin
end;

procedure TContentHandler.StartPrefixMapping(const Prefix, Uri: TXmlStr);
begin
end;

procedure TContentHandler.EndPrefixMapping(const Prefix: TXmlStr);
begin
end;

procedure TContentHandler.StartElement(const Name: string;
  Attrs: TAttributesImpl);
begin
end;

procedure TContentHandler.EndElement(const Name: string);
begin
end;

procedure TContentHandler.StartElementNS(const Name: TSaxName;
  const QName: TXmlStr; Attrs: TAttributesNSImpl);
begin
end;

procedure TContentHandler.EndElementNS(const Name: TSaxName;
  const QName: TXmlStr);
begin
end;

procedure TContentHandler.Characters(const Content: string);
begin
end;

procedure TContentHandler.IgnorableWhitespace(const Whitespace: string);
begin
end;

procedure TContentHandler.ProcessingInstruction(const Target,
  Data: string);
begin
end;

procedure TContentHandler.SkippedEntity(const Name: string);
begin
end;

procedure TDTDHandler.NotationDecl(const Name, PublicId,
  SystemId: TXmlStr);
begin
end;

procedure TDTDHandler.UnparsedEntityDecl(const Name, PublicId, SystemId,
  NData: TXmlStr);
begin
end;

function TEntityResolver.ResolveEntity(const PublicId,
  SystemId: TXmlStr): TInputSource;
begin
  { return systemId: prepare_input_source makes it an InputSource }
  Result := TInputSource.Create;
  Result.SetSystemId(SystemId);
end;

procedure TLexicalHandler.Comment(const Content: string);
begin
end;

procedure TLexicalHandler.StartDTD(const Name, PublicId,
  SystemId: TXmlStr);
begin
end;

procedure TLexicalHandler.EndDTD;
begin
end;

procedure TLexicalHandler.StartCDATA;
begin
end;

procedure TLexicalHandler.EndCDATA;
begin
end;

{ ==== xmlreader.py ==== }

constructor TXMLReader.Create;
begin
  inherited Create;
  { the default handlers belong to the reader }
  FDefaults := TObjectList.Create(True);
  { so do the sources that the reader made itself }
  FSources := TObjectList.Create(True);
  FContHandler := TContentHandler.Create;
  FDefaults.Add(FContHandler);
  FDTDHandler := TDTDHandler.Create;
  FDefaults.Add(FDTDHandler);
  FEntHandler := TEntityResolver.Create;
  FDefaults.Add(FEntHandler);
  FErrHandler := TErrorHandler.Create;
  FDefaults.Add(FErrHandler);
end;

destructor TXMLReader.Destroy;
begin
  FDefaults.Free;
  FSources.Free;
  inherited Destroy;
end;

function TXMLReader.Own(Source: TInputSource): TInputSource;
begin
  { free Source together with the reader }
  if (Source <> nil) and (FSources.IndexOf(Source) < 0) then
    FSources.Add(Source);
  Result := Source;
end;

procedure TXMLReader.Parse(Source: TInputSource);
begin
  { only a real parser can do this }
  raise EPyNotImplementedError.Create('This method must be implemented!');
end;

procedure TXMLReader.Parse(const SystemId: string);
begin
  { a file name or an address }
  Parse(Own(PrepareInputSource(SystemId)));
end;

procedure TXMLReader.Parse(Stream: TIOBase);
begin
  Parse(Own(PrepareInputSource(Stream)));
end;

function TXMLReader.GetContentHandler: TContentHandler;
begin
  Result := FContHandler;
end;

procedure TXMLReader.SetContentHandler(Handler: TContentHandler);
begin
  FContHandler := Handler;
end;

function TXMLReader.GetDTDHandler: TDTDHandler;
begin
  Result := FDTDHandler;
end;

procedure TXMLReader.SetDTDHandler(Handler: TDTDHandler);
begin
  FDTDHandler := Handler;
end;

function TXMLReader.GetEntityResolver: TEntityResolver;
begin
  Result := FEntHandler;
end;

procedure TXMLReader.SetEntityResolver(Resolver: TEntityResolver);
begin
  FEntHandler := Resolver;
end;

function TXMLReader.GetErrorHandler: TErrorHandler;
begin
  Result := FErrHandler;
end;

procedure TXMLReader.SetErrorHandler(Handler: TErrorHandler);
begin
  FErrHandler := Handler;
end;

procedure TXMLReader.SetLocale(const Locale: string);
begin
  { Python's reader does not support this either }
  raise ESAXNotSupportedException.Create('Locale support not implemented');
end;

function TXMLReader.GetFeature(const Name: string): Boolean;
begin
  { the basic reader has no features and no properties }
  Result := False;
  raise ESAXNotRecognizedException.Create('Feature ''' + Name +
    ''' not recognized');
end;

procedure TXMLReader.SetFeature(const Name: string; State: Boolean);
begin
  raise ESAXNotRecognizedException.Create('Feature ''' + Name +
    ''' not recognized');
end;

function TXMLReader.GetProperty(const Name: string): TObject;
begin
  Result := nil;
  raise ESAXNotRecognizedException.Create('Property ''' + Name +
    ''' not recognized');
end;

procedure TXMLReader.SetProperty(const Name: string; Value: TObject);
begin
  raise ESAXNotRecognizedException.Create('Property ''' + Name +
    ''' not recognized');
end;

function TXMLReader.GetPropertyString(const Name: string): RawByteString;
begin
  Result := '';
  { raises an error when the name is not known }
  { getProperty for a property whose value is a string }
  GetProperty(Name);
  raise EPyTypeError.Create('Property ''' + Name + ''' is not a string');
end;

constructor TIncrementalParser.Create(BufSize: Integer);
begin
  FBufSize := BufSize;
  inherited Create;
end;

procedure TIncrementalParser.IncrementalParse(Source: TInputSource);
var
  CharFile: TTextIOBase;
  ByteFile: TBinaryIOBase;
  Buffer: string;
  Bytes: TByteArray;
begin
  { make sure that there is something to read from }
  Source := PrepareInputSource(Source);
  PrepareParser(Source);
  CharFile := Source.GetCharacterStream;
  { text comes first, then bytes }
  if CharFile <> nil then
    while True do
    begin
      Buffer := CharFile.Read(FBufSize);
      { the end of the input }
      if Buffer = '' then
        Break;
      Feed(Buffer);
    end
  else
  begin
    ByteFile := Source.GetByteStream;
    while True do
    begin
      Bytes := ByteFile.Read(FBufSize);
      if Length(Bytes) = 0 then
        Break;
      FeedBytes(BytesToRaw(Bytes));
    end;
  end;
  { tells the parser that nothing more will come }
  Close;
end;

procedure TIncrementalParser.Parse(Source: TInputSource);
begin
  IncrementalParse(Source);
end;

procedure TIncrementalParser.Feed(const Data: string; IsFinal: Boolean);
begin
  { the following ones are for the real parser }
  raise EPyNotImplementedError.Create('This method must be implemented!');
end;

procedure TIncrementalParser.FeedBytes(const Data: RawByteString;
  IsFinal: Boolean);
begin
  raise EPyNotImplementedError.Create('This method must be implemented!');
end;

procedure TIncrementalParser.PrepareParser(Source: TInputSource);
begin
  raise EPyNotImplementedError.Create('prepareParser must be overridden!');
end;

procedure TIncrementalParser.Close;
begin
  raise EPyNotImplementedError.Create('This method must be implemented!');
end;

procedure TIncrementalParser.Reset;
begin
  raise EPyNotImplementedError.Create('This method must be implemented!');
end;

function TLocator.GetColumnNumber: TOptInt;
begin
  { -1: the place is not known }
  Result := OptInt(-1);
end;

function TLocator.GetLineNumber: TOptInt;
begin
  Result := OptInt(-1);
end;

function TLocator.GetPublicId: TXmlStr;
begin
  Result := XmlStrNone;
end;

function TLocator.GetSystemId: TXmlStr;
begin
  Result := XmlStrNone;
end;

constructor TInputSource.Create;
begin
  inherited Create;
  { nothing is known at first }
  FSystemId := XmlStrNone;
  FPublicId := XmlStrNone;
  FEncoding := XmlStrNone;
end;

constructor TInputSource.Create(const SystemId: string);
begin
  Create;
  FSystemId := XmlStrOf(SystemId);
end;

destructor TInputSource.Destroy;
begin
  { only a file that was opened for this source }
  FOwnedFile.Free;
  inherited Destroy;
end;

procedure TInputSource.SetPublicId(const PublicId: TXmlStr);
begin
  FPublicId := PublicId;
end;

procedure TInputSource.SetPublicId(const PublicId: string);
begin
  FPublicId := XmlStrOf(PublicId);
end;

function TInputSource.GetPublicId: TXmlStr;
begin
  Result := FPublicId;
end;

procedure TInputSource.SetSystemId(const SystemId: TXmlStr);
begin
  FSystemId := SystemId;
end;

procedure TInputSource.SetSystemId(const SystemId: string);
begin
  FSystemId := XmlStrOf(SystemId);
end;

function TInputSource.GetSystemId: TXmlStr;
begin
  Result := FSystemId;
end;

procedure TInputSource.SetEncoding(const Encoding: TXmlStr);
begin
  FEncoding := Encoding;
end;

procedure TInputSource.SetEncoding(const Encoding: string);
begin
  FEncoding := XmlStrOf(Encoding);
end;

function TInputSource.GetEncoding: TXmlStr;
begin
  Result := FEncoding;
end;

procedure TInputSource.SetByteStream(ByteFile: TBinaryIOBase);
begin
  FByteFile := ByteFile;
end;

function TInputSource.GetByteStream: TBinaryIOBase;
begin
  Result := FByteFile;
end;

procedure TInputSource.SetCharacterStream(CharFile: TTextIOBase);
begin
  FCharFile := CharFile;
end;

function TInputSource.GetCharacterStream: TTextIOBase;
begin
  Result := FCharFile;
end;

{ AttributesImpl }

constructor TAttributesImpl.Create(const Names, Values: TStringArray);
begin
  inherited Create;
  { copies, so that the caller can go on using its arrays }
  FNames := System.Copy(Names);
  FValues := System.Copy(Values);
end;

function TAttributesImpl.IndexOf(const Name: string): Integer;
var
  I: Integer;
begin
  { elements have few attributes, so a simple search is enough }
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
      Exit(I);
  Result := -1;
end;

function TAttributesImpl.GetLength: Integer;
begin
  Result := Length(FNames);
end;

function TAttributesImpl.GetType(const Name: string): string;
begin
  { expat does not check types, so this is always CDATA }
  Result := 'CDATA';
end;

function TAttributesImpl.GetValue(const Name: string): string;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    { as a Python dictionary does }
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := FValues[I];
end;

function TAttributesImpl.GetValueByQName(const Name: string): string;
{ without namespaces both kinds of name are the same }
begin
  Result := GetValue(Name);
end;

function TAttributesImpl.GetNameByQName(const Name: string): string;
begin
  if IndexOf(Name) < 0 then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := Name;
end;

function TAttributesImpl.GetQNameByName(const Name: string): string;
begin
  if IndexOf(Name) < 0 then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := Name;
end;

function TAttributesImpl.GetNames: TStringArray;
begin
  Result := System.Copy(FNames);
end;

function TAttributesImpl.GetQNames: TStringArray;
begin
  Result := System.Copy(FNames);
end;

function TAttributesImpl.Count: Integer;
begin
  Result := Length(FNames);
end;

function TAttributesImpl.Keys: TStringArray;
begin
  Result := System.Copy(FNames);
end;

function TAttributesImpl.Contains(const Name: string): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TAttributesImpl.Get(const Name: string;
  const Alternative: string): string;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    Result := Alternative
  else
    Result := FValues[I];
end;

function TAttributesImpl.Copy: TAttributesImpl;
begin
  Result := TAttributesImpl.Create(FNames, FValues);
end;

function TAttributesImpl.Values: TStringArray;
begin
  Result := System.Copy(FValues);
end;

{ AttributesNSImpl }

constructor TAttributesNSImpl.Create(const Names: TSaxNameArray;
  const Values, QNames: TStringArray);
begin
  inherited Create;
  FNames := System.Copy(Names);
  FValues := System.Copy(Values);
  FQNames := System.Copy(QNames);
end;

function TAttributesNSImpl.IndexOf(const Name: TSaxName): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    { the namespace and the local name must both fit }
    if SameSaxName(FNames[I], Name) then
      Exit(I);
  Result := -1;
end;

function TAttributesNSImpl.GetLength: Integer;
begin
  Result := Length(FNames);
end;

function TAttributesNSImpl.GetType(const Name: TSaxName): string;
begin
  Result := 'CDATA';
end;

function TAttributesNSImpl.GetValue(const Name: TSaxName): string;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    raise EPyKeyError.Create(SaxNameRepr(Name));
  Result := FValues[I];
end;

function TAttributesNSImpl.GetValueByQName(const Name: string): string;
var
  I: Integer;
begin
  { QName is the name as written, with its prefix }
  for I := 0 to High(FQNames) do
    if FQNames[I] = Name then
      Exit(FValues[I]);
  raise EPyKeyError.Create(PythonReprStr(Name));
end;

function TAttributesNSImpl.GetNameByQName(const Name: string): TSaxName;
var
  I: Integer;
begin
  for I := 0 to High(FQNames) do
    if FQNames[I] = Name then
      Exit(FNames[I]);
  raise EPyKeyError.Create(PythonReprStr(Name));
end;

function TAttributesNSImpl.GetQNameByName(const Name: TSaxName): string;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    raise EPyKeyError.Create(SaxNameRepr(Name));
  { the arrays have the same order }
  Result := FQNames[I];
end;

function TAttributesNSImpl.GetNames: TSaxNameArray;
begin
  Result := System.Copy(FNames);
end;

function TAttributesNSImpl.GetQNames: TStringArray;
begin
  Result := System.Copy(FQNames);
end;

function TAttributesNSImpl.Count: Integer;
begin
  Result := Length(FNames);
end;

function TAttributesNSImpl.Keys: TSaxNameArray;
begin
  Result := System.Copy(FNames);
end;

function TAttributesNSImpl.Contains(const Name: TSaxName): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TAttributesNSImpl.Get(const Name: TSaxName;
  const Alternative: string): string;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    Result := Alternative
  else
    Result := FValues[I];
end;

function TAttributesNSImpl.Copy: TAttributesNSImpl;
begin
  Result := TAttributesNSImpl.Create(FNames, FValues, FQNames);
end;

function TAttributesNSImpl.Values: TStringArray;
begin
  Result := System.Copy(FValues);
end;

{ ==== saxutils.py ==== }

{ __dict_replace }
function DictReplace(const S: string; const D: array of string): string;
var
  I: Integer;
begin
  Result := S;
  I := 0;
  { pairs: the text to look for and what replaces it }
  while I + 1 <= High(D) do
  begin
    Result := StringReplace(Result, D[I], D[I + 1], [rfReplaceAll]);
    Inc(I, 2);
  end;
end;

function Escape(const Data: string): string;
begin
  Result := Escape(Data, []);
end;

function Escape(const Data: string; const Entities: array of string):
  string;
begin
  { the & must come first, or it would change the other ones }
  Result := StringReplace(Data, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  if Length(Entities) > 0 then
    Result := DictReplace(Result, Entities);
end;

function Unescape(const Data: string): string;
begin
  Result := Unescape(Data, []);
end;

function Unescape(const Data: string; const Entities: array of string):
  string;
begin
  Result := StringReplace(Data, '&lt;', '<', [rfReplaceAll]);
  Result := StringReplace(Result, '&gt;', '>', [rfReplaceAll]);
  if Length(Entities) > 0 then
    Result := DictReplace(Result, Entities);
  { the & comes last for the same reason }
  Result := StringReplace(Result, '&amp;', '&', [rfReplaceAll]);
end;

function QuoteAttr(const Data: string): string;
begin
  Result := QuoteAttr(Data, []);
end;

function QuoteAttr(const Data: string; const Entities: array of string):
  string;
const
  EXTRA: array[0..5] of string = (#10, '&#10;', #13, '&#13;', #9, '&#9;');
var
  D: array of string;
  I, J, N: Integer;
  Found: Boolean;
begin
  // {**entities, '\n': '&#10;', '\r': '&#13;', '\t': '&#9;'}
  { an entry of the caller is replaced by the one from here }
  N := Length(Entities) div 2;
  SetLength(D, 2 * N);
  for I := 0 to 2 * N - 1 do
    D[I] := Entities[I];
  I := 0;
  while I < Length(EXTRA) do
  begin
    Found := False;
    J := 0;
    while J < Length(D) do
    begin
      if D[J] = EXTRA[I] then
      begin
        D[J + 1] := EXTRA[I + 1];
        Found := True;
        Break;
      end;
      Inc(J, 2);
    end;
    { not there yet: add it }
    if not Found then
    begin
      SetLength(D, Length(D) + 2);
      D[High(D) - 1] := EXTRA[I];
      D[High(D)] := EXTRA[I + 1];
    end;
    Inc(I, 2);
  end;
  Result := Escape(Data, D);
  { choose the quotes that need the least work }
  if Pos('"', Result) > 0 then
  begin
    { both kinds are in the text, so one must be written as an entity }
    if Pos('''', Result) > 0 then
      Result := '"' + StringReplace(Result, '"', '&quot;',
        [rfReplaceAll]) + '"'
    else
      Result := '''' + Result + '''';
  end
  else
    Result := '"' + Result + '"';
end;

{ TNsContext }

function TNsContext.IndexOf(const Uri: TXmlStr): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FUris) do
    { the namespace may be missing }
    if SameXmlStr(FUris[I], Uri) then
      Exit(I);
  Result := -1;
end;

function TNsContext.Copy: TNsContext;
begin
  Result := TNsContext.Create;
  { a new scope starts with what the outer one has }
  Result.FUris := System.Copy(FUris);
  Result.FPrefixes := System.Copy(FPrefixes);
end;

procedure TNsContext.Put(const Uri, Prefix: TXmlStr);
var
  I: Integer;
begin
  { one prefix for each address; the last one wins }
  I := IndexOf(Uri);
  if I < 0 then
  begin
    I := Length(FUris);
    SetLength(FUris, I + 1);
    SetLength(FPrefixes, I + 1);
    FUris[I] := Uri;
  end;
  FPrefixes[I] := Prefix;
end;

function TNsContext.Lookup(const Uri: TXmlStr): TXmlStr;
var
  I: Integer;
begin
  I := IndexOf(Uri);
  if I < 0 then
    { the address was never declared }
    raise EPyKeyError.Create(XmlRepr(Uri));
  Result := FPrefixes[I];
end;

{ XMLGenerator }

constructor TXMLGenerator.Create;
begin
  Create(nil);
end;

constructor TXMLGenerator.Create(AOut: TIOBase; const Encoding: string;
  ShortEmptyElements: Boolean);
var
  Ctx: TNsContext;
begin
  inherited Create;
  { _gettextwriter }
  if AOut = nil then
  begin
    { no stream: write to the standard output }
    FStdout := TFileIO.CreateFd(1, 'w', False);
    FWrapper := TTextIOWrapper.Create(FStdout, 'utf-8', '', #10, False,
      True);
    FOut := FWrapper;
  end
  else if AOut is TTextIOBase then
    { a text stream is used as it is }
    FOut := TTextIOBase(AOut)
  else if AOut is TBinaryIOBase then
  begin
    { bytes: characters that do not fit are written as numbers }
    FWrapper := TTextIOWrapper.Create(TBinaryIOBase(AOut), Encoding,
      'xmlcharrefreplace', #10, False, True);
    FOut := FWrapper;
  end
  else
    raise EPyTypeError.Create('XMLGenerator needs a text or binary stream');
  { all scopes ever made, to free them; the other list is the stack }
  FContexts := TObjectList.Create(True);
  FNsContexts := TFPList.Create;
  Ctx := TNsContext.Create;
  FContexts.Add(Ctx);
  FNsContexts.Add(Ctx);
  FCurrentContext := Ctx;
  FUndeclaredPrefixes := nil;
  FUndeclaredUris := nil;
  FEncoding := Encoding;
  FShortEmptyElements := ShortEmptyElements;
  FPendingStartElement := False;
end;

destructor TXMLGenerator.Destroy;
begin
  if FWrapper <> nil then
  begin
    { the stream of the caller must stay open }
    FWrapper.Detach;
    FWrapper.Free;
  end;
  FStdout.Free;
  FNsContexts.Free;
  FContexts.Free;
  inherited Destroy;
end;

procedure TXMLGenerator.Write(const S: string);
begin
  FOut.Write(S);
end;

function TXMLGenerator.QualName(const Name: TSaxName): string;
var
  Prefix: TXmlStr;
begin
  { Builds a qualified name from a (ns_url, localname) pair }
  if Name.Uri.Has and (Name.Uri.S <> '') then
  begin
    { The name is in a non-empty namespace }
    if 'http://www.w3.org/XML/1998/namespace' = Name.Uri.S then
      { It's a special namespace: the prefix "xml" is bound to it }
      Exit('xml:' + Name.Local);
    Prefix := FCurrentContext.Lookup(Name.Uri);
    if Prefix.Has and (Prefix.S <> '') then
      { If it is not the default namespace, prepend the prefix }
      Exit(Prefix.S + ':' + Name.Local);
  end;
  { Return the unqualified name }
  Result := Name.Local;
end;

procedure TXMLGenerator.FinishPendingStartElement;
begin
  if FPendingStartElement then
  { the ">" was held back, in case the element has no content }
  begin
    Write('>');
    FPendingStartElement := False;
  end;
end;

procedure TXMLGenerator.StartDocument;
begin
  Write('<?xml version="1.0" encoding="' + FEncoding + '"?>'#10);
end;

procedure TXMLGenerator.EndDocument;
begin
  { the caller may read the stream now }
  FOut.Flush;
end;

procedure TXMLGenerator.StartPrefixMapping(const Prefix, Uri: TXmlStr);
var
  Ctx: TNsContext;
  N: Integer;
begin
  { keep the old state on the stack, then change the current one }
  Ctx := FCurrentContext.Copy;
  FContexts.Add(Ctx);
  FNsContexts.Add(Ctx);
  FCurrentContext.Put(Uri, Prefix);
  { the declaration is written with the next start tag }
  N := Length(FUndeclaredPrefixes);
  SetLength(FUndeclaredPrefixes, N + 1);
  SetLength(FUndeclaredUris, N + 1);
  FUndeclaredPrefixes[N] := Prefix;
  FUndeclaredUris[N] := Uri;
end;

procedure TXMLGenerator.EndPrefixMapping(const Prefix: TXmlStr);
begin
  if FNsContexts.Count = 0 then
    raise EPyIndexError.Create('list index out of range');
  { back to the state before the mapping }
  FCurrentContext := TNsContext(FNsContexts[FNsContexts.Count - 1]);
  FNsContexts.Delete(FNsContexts.Count - 1);
end;

procedure TXMLGenerator.StartElement(const Name: string;
  Attrs: TAttributesImpl);
var
  Names, Values: TStringArray;
  I: Integer;
begin
  { the element around this one has content now }
  FinishPendingStartElement;
  Write('<' + Name);
  Names := Attrs.GetNames;
  Values := Attrs.Values;
  for I := 0 to High(Names) do
    Write(' ' + Names[I] + '=' + QuoteAttr(Values[I]));
  { it can still become an empty element }
  if FShortEmptyElements then
    FPendingStartElement := True
  else
    Write('>');
end;

procedure TXMLGenerator.EndElement(const Name: string);
begin
  { no content came: end the start tag with a slash }
  if FPendingStartElement then
  begin
    Write('/>');
    FPendingStartElement := False;
  end
  else
    Write('</' + Name + '>');
end;

procedure TXMLGenerator.StartElementNS(const Name: TSaxName;
  const QName: TXmlStr; Attrs: TAttributesNSImpl);
var
  Names: TSaxNameArray;
  Values: TStringArray;
  I: Integer;
begin
  FinishPendingStartElement;
  Write('<' + QualName(Name));
  { the namespaces declared since the last start tag }
  for I := 0 to High(FUndeclaredPrefixes) do
    if FUndeclaredPrefixes[I].Has and (FUndeclaredPrefixes[I].S <> '') then
      Write(' xmlns:' + FUndeclaredPrefixes[I].S + '="' +
        XmlStrText(FUndeclaredUris[I]) + '"')
    else
      { without a prefix it is the default namespace }
      Write(' xmlns="' + XmlStrText(FUndeclaredUris[I]) + '"');
  FUndeclaredPrefixes := nil;
  FUndeclaredUris := nil;
  Names := Attrs.GetNames;
  Values := Attrs.Values;
  for I := 0 to High(Names) do
    Write(' ' + QualName(Names[I]) + '=' + QuoteAttr(Values[I]));
  if FShortEmptyElements then
    FPendingStartElement := True
  else
    Write('>');
end;

procedure TXMLGenerator.EndElementNS(const Name: TSaxName;
  const QName: TXmlStr);
begin
  if FPendingStartElement then
  begin
    Write('/>');
    FPendingStartElement := False;
  end
  else
    Write('</' + QualName(Name) + '>');
end;

procedure TXMLGenerator.Characters(const Content: string);
begin
  if Content <> '' then
  begin
    FinishPendingStartElement;
    { only text needs entities }
    Write(Escape(Content));
  end;
end;

procedure TXMLGenerator.IgnorableWhitespace(const Content: string);
begin
  if Content <> '' then
  begin
    FinishPendingStartElement;
    { white space is written as it is }
    Write(Content);
  end;
end;

procedure TXMLGenerator.ProcessingInstruction(const Target, Data: string);
begin
  FinishPendingStartElement;
  Write('<?' + Target + ' ' + Data + '?>');
end;

{ XMLFilterBase: the handlers that it gives its parent }

procedure TFilterContent.SetDocumentLocator(ALocator: TLocator);
begin
  { each of these calls is passed on to the filter }
  FFilter.SetDocumentLocator(ALocator);
end;

procedure TFilterContent.StartDocument;
begin
  FFilter.StartDocument;
end;

procedure TFilterContent.EndDocument;
begin
  FFilter.EndDocument;
end;

procedure TFilterContent.StartPrefixMapping(const Prefix, Uri: TXmlStr);
begin
  FFilter.StartPrefixMapping(Prefix, Uri);
end;

procedure TFilterContent.EndPrefixMapping(const Prefix: TXmlStr);
begin
  FFilter.EndPrefixMapping(Prefix);
end;

procedure TFilterContent.StartElement(const Name: string;
  Attrs: TAttributesImpl);
begin
  FFilter.StartElement(Name, Attrs);
end;

procedure TFilterContent.EndElement(const Name: string);
begin
  FFilter.EndElement(Name);
end;

procedure TFilterContent.StartElementNS(const Name: TSaxName;
  const QName: TXmlStr; Attrs: TAttributesNSImpl);
begin
  FFilter.StartElementNS(Name, QName, Attrs);
end;

procedure TFilterContent.EndElementNS(const Name: TSaxName;
  const QName: TXmlStr);
begin
  FFilter.EndElementNS(Name, QName);
end;

procedure TFilterContent.Characters(const Content: string);
begin
  FFilter.Characters(Content);
end;

procedure TFilterContent.IgnorableWhitespace(const Whitespace: string);
begin
  FFilter.IgnorableWhitespace(Whitespace);
end;

procedure TFilterContent.ProcessingInstruction(const Target, Data: string);
begin
  FFilter.ProcessingInstruction(Target, Data);
end;

procedure TFilterContent.SkippedEntity(const Name: string);
begin
  FFilter.SkippedEntity(Name);
end;

procedure TFilterDTD.NotationDecl(const Name, PublicId, SystemId: TXmlStr);
begin
  FFilter.NotationDecl(Name, PublicId, SystemId);
end;

procedure TFilterDTD.UnparsedEntityDecl(const Name, PublicId, SystemId,
  NData: TXmlStr);
begin
  FFilter.UnparsedEntityDecl(Name, PublicId, SystemId, NData);
end;

function TFilterResolver.ResolveEntity(const PublicId,
  SystemId: TXmlStr): TInputSource;
begin
  Result := FFilter.ResolveEntity(PublicId, SystemId);
end;

procedure TFilterError.Error(E: ESAXParseException);
begin
  FFilter.Error(E);
end;

procedure TFilterError.FatalError(E: ESAXParseException);
begin
  FFilter.FatalError(E);
end;

procedure TFilterError.Warning(E: ESAXParseException);
begin
  FFilter.Warning(E);
end;

{ XMLFilterBase }

constructor TXMLFilterBase.Create(AParent: TXMLReader);
begin
  inherited Create;
  FParent := AParent;
  { Pascal has no multiple inheritance, so four small objects stand in }
  FAsContent := TFilterContent.Create;
  FAsContent.FFilter := Self;
  FAsDTD := TFilterDTD.Create;
  FAsDTD.FFilter := Self;
  FAsResolver := TFilterResolver.Create;
  FAsResolver.FFilter := Self;
  FAsError := TFilterError.Create;
  FAsError.FFilter := Self;
end;

destructor TXMLFilterBase.Destroy;
begin
  FAsContent.Free;
  FAsDTD.Free;
  FAsResolver.Free;
  FAsError.Free;
  inherited Destroy;
end;

procedure TXMLFilterBase.Error(E: ESAXParseException);
begin
  { the filter itself hands every event to its own handlers }
  FErrHandler.Error(E);
end;

procedure TXMLFilterBase.FatalError(E: ESAXParseException);
begin
  FErrHandler.FatalError(E);
end;

procedure TXMLFilterBase.Warning(E: ESAXParseException);
begin
  FErrHandler.Warning(E);
end;

procedure TXMLFilterBase.SetDocumentLocator(ALocator: TLocator);
begin
  FContHandler.SetDocumentLocator(ALocator);
end;

procedure TXMLFilterBase.StartDocument;
begin
  FContHandler.StartDocument;
end;

procedure TXMLFilterBase.EndDocument;
begin
  FContHandler.EndDocument;
end;

procedure TXMLFilterBase.StartPrefixMapping(const Prefix, Uri: TXmlStr);
begin
  FContHandler.StartPrefixMapping(Prefix, Uri);
end;

procedure TXMLFilterBase.EndPrefixMapping(const Prefix: TXmlStr);
begin
  FContHandler.EndPrefixMapping(Prefix);
end;

procedure TXMLFilterBase.StartElement(const Name: string;
  Attrs: TAttributesImpl);
begin
  FContHandler.StartElement(Name, Attrs);
end;

procedure TXMLFilterBase.EndElement(const Name: string);
begin
  FContHandler.EndElement(Name);
end;

procedure TXMLFilterBase.StartElementNS(const Name: TSaxName;
  const QName: TXmlStr; Attrs: TAttributesNSImpl);
begin
  FContHandler.StartElementNS(Name, QName, Attrs);
end;

procedure TXMLFilterBase.EndElementNS(const Name: TSaxName;
  const QName: TXmlStr);
begin
  FContHandler.EndElementNS(Name, QName);
end;

procedure TXMLFilterBase.Characters(const Content: string);
begin
  FContHandler.Characters(Content);
end;

procedure TXMLFilterBase.IgnorableWhitespace(const Chars: string);
begin
  FContHandler.IgnorableWhitespace(Chars);
end;

procedure TXMLFilterBase.ProcessingInstruction(const Target, Data: string);
begin
  FContHandler.ProcessingInstruction(Target, Data);
end;

procedure TXMLFilterBase.SkippedEntity(const Name: string);
begin
  FContHandler.SkippedEntity(Name);
end;

procedure TXMLFilterBase.NotationDecl(const Name, PublicId,
  SystemId: TXmlStr);
begin
  FDTDHandler.NotationDecl(Name, PublicId, SystemId);
end;

procedure TXMLFilterBase.UnparsedEntityDecl(const Name, PublicId, SystemId,
  NData: TXmlStr);
begin
  FDTDHandler.UnparsedEntityDecl(Name, PublicId, SystemId, NData);
end;

function TXMLFilterBase.ResolveEntity(const PublicId,
  SystemId: TXmlStr): TInputSource;
begin
  Result := FEntHandler.ResolveEntity(PublicId, SystemId);
end;

procedure TXMLFilterBase.Parse(Source: TInputSource);
begin
  { the filter takes the place of all handlers, then the parent reads }
  FParent.SetContentHandler(FAsContent);
  FParent.SetErrorHandler(FAsError);
  FParent.SetEntityResolver(FAsResolver);
  FParent.SetDTDHandler(FAsDTD);
  FParent.Parse(Source);
end;

procedure TXMLFilterBase.SetLocale(const Locale: string);
begin
  { settings go to the parent }
  FParent.SetLocale(Locale);
end;

function TXMLFilterBase.GetFeature(const Name: string): Boolean;
begin
  Result := FParent.GetFeature(Name);
end;

procedure TXMLFilterBase.SetFeature(const Name: string; State: Boolean);
begin
  FParent.SetFeature(Name, State);
end;

function TXMLFilterBase.GetProperty(const Name: string): TObject;
begin
  Result := FParent.GetProperty(Name);
end;

procedure TXMLFilterBase.SetProperty(const Name: string; Value: TObject);
begin
  FParent.SetProperty(Name, Value);
end;

function TXMLFilterBase.GetPropertyString(const Name: string):
  RawByteString;
begin
  Result := FParent.GetPropertyString(Name);
end;

function TXMLFilterBase.GetParent: TXMLReader;
begin
  Result := FParent;
end;

procedure TXMLFilterBase.SetParent(AParent: TXMLReader);
begin
  FParent := AParent;
end;

{ prepare_input_source }

function OpenSystemId(Source: TInputSource; const Base: string):
  TInputSource;
var
  Lib: TPathLib;
  SysId, BaseHead, SysIdFileName, Url: string;
begin
  {$IFDEF WINDOWS}
  { the path rules of this system }
  Lib := NtPathLib;
  {$ELSE}
  Lib := PosixPathLib;
  {$ENDIF}
  try
    { Python's message when there is no name }
    if not Source.GetSystemId.Has then
      raise EPyTypeError.Create('join() argument must be str, bytes, or ' +
        'os.PathLike object, not ''NoneType''');
    SysId := Source.GetSystemId.S;
    { a relative name is meant from the place of the base }
    BaseHead := Lib.DirName(Lib.NormPath(Base));
    SysIdFileName := Lib.Join([BaseHead, SysId]);
    { a file on this computer }
    if Lib.IsFile(SysIdFileName) then
    begin
      Source.SetSystemId(SysIdFileName);
      { a source used before may still have a file }
      Source.FOwnedFile.Free;
      Source.FOwnedFile := nil;
      Source.FOwnedFile := OpenBinary(SysIdFileName, 'rb');
    end
    else
    begin
      { otherwise it is an address }
      Url := UrlJoin(Base, SysId);
      Source.SetSystemId(Url);
      { urllib.request.urlopen }
      if UrlSplit(Url).Scheme = '' then
        raise EPyValueError.Create('unknown url type: ' + PythonReprStr(Url));
      if UrlOpenHook = nil then
        raise EPyNotImplementedError.Create('a URL needs the unit ' +
          'XmlBuilder: ' + Url);
      Source.FOwnedFile.Free;
      Source.FOwnedFile := nil;
      Source.FOwnedFile := UrlOpenHook(Url);
    end;
    { the source frees the file }
    Source.SetByteStream(Source.FOwnedFile);
    Result := Source;
  finally
    Lib.Free;
  end;
end;

function PrepareInputSource(const SystemId: string;
  const Base: string): TInputSource;
begin
  Result := TInputSource.Create(SystemId);
  try
    PrepareInputSource(Result, Base);
  { nobody else has the source yet }
  except
    Result.Free;
    raise;
  end;
end;

function PrepareInputSource(Stream: TIOBase; const Base: string):
  TInputSource;
begin
  Result := TInputSource.Create;
  try
    { the type of the stream tells what it gives }
    if Stream is TTextIOBase then
      Result.SetCharacterStream(TTextIOBase(Stream))
    else if Stream is TBinaryIOBase then
      Result.SetByteStream(TBinaryIOBase(Stream))
    else
      raise EPyTypeError.Create('a stream with read() is needed');
    { the name of the file, when it is a str }
    if Stream.HasName then
      Result.SetSystemId(Stream.Name);
    PrepareInputSource(Result, Base);
  except
    Result.Free;
    raise;
  end;
end;

function PrepareInputSource(Source: TInputSource; const Base: string):
  TInputSource;
begin
  { it has only a name, so open it }
  if (Source.GetCharacterStream = nil) and (Source.GetByteStream = nil) then
    OpenSystemId(Source, Base);
  Result := Source;
end;

{ ==== expatreader.py ==== }

constructor TExpatLocator.Create(Parser: TSaxExpatParser);
begin
  inherited Create;
  FRef := Parser;
end;

function TExpatLocator.GetColumnNumber: TOptInt;
begin
  { ask the parser, which knows the place }
  Result := FRef.GetColumnNumber;
end;

function TExpatLocator.GetLineNumber: TOptInt;
begin
  Result := FRef.GetLineNumber;
end;

function TExpatLocator.GetPublicId: TXmlStr;
begin
  Result := FRef.FSource.GetPublicId;
end;

function TExpatLocator.GetSystemId: TXmlStr;
begin
  Result := FRef.FSource.GetSystemId;
end;

constructor TSaxExpatParser.Create(NamespaceHandling: Boolean;
  BufSize: Integer);
begin
  inherited Create(BufSize);
  FLocators := TObjectList.Create(True);
  { the locator that is used for errors }
  FSelf := TExpatLocator.Create(Self);
  FLocators.Add(FSelf);
  { an empty source, so that FSource is never nil }
  FSource := Own(TInputSource.Create);
  FParser := nil;
  FParserState := psNone;
  FNamespaces := NamespaceHandling;
  FLexHandlerProp := nil;
  FParsing := False;
  FEntityStack := nil;
  FExternalGes := False;
  FInterning := nil;
end;

destructor TSaxExpatParser.Destroy;
begin
  FreeParsers;
  FInterningDict.Free;
  FLocators.Free;
  inherited Destroy;
end;

procedure TSaxExpatParser.FreeParsers;
var
  I: Integer;
begin
  { a sub-parser goes before its parent }
  FreeAndNil(FParser);
  for I := High(FEntityStack) downto 0 do
    FEntityStack[I].Parser.Free;
  FEntityStack := nil;
  FParserState := psNone;
end;

procedure TSaxExpatParser.Parse(Source: TInputSource);
var
  Loc: TExpatLocator;
begin
  { open the file when only its name is known }
  Source := PrepareInputSource(Source);
  FSource := Source;
  try
    Reset;
    { the program gets a locator of its own, as in Python }
    Loc := TExpatLocator.Create(Self);
    FLocators.Add(Loc);
    FContHandler.SetDocumentLocator(Loc);
    IncrementalParse(Source);
  except
    { also close the input when something fails }
    CloseSource;
    raise;
  end;
end;

procedure TSaxExpatParser.PrepareParser(Source: TInputSource);
begin
  if Source.GetSystemId.Has then
    { names inside the document are meant from here }
    FParser.SetBase(Source.GetSystemId.S);
end;

procedure TSaxExpatParser.SetContentHandler(Handler: TContentHandler);
begin
  inherited SetContentHandler(Handler);
  { the parser is running, so tell it about the new handler }
  if FParsing then
    ResetContHandler;
end;

function TSaxExpatParser.GetFeature(const Name: string): Boolean;
begin
  { the features that expat knows }
  if Name = feature_namespaces then
    Exit(FNamespaces)
  else if Name = feature_string_interning then
    Exit(FInterning <> nil)
  else if (Name = feature_validation) or (Name = feature_external_pes) or
    (Name = feature_namespace_prefixes) then
    Exit(False)
  else if Name = feature_external_ges then
    Exit(FExternalGes);
  raise ESAXNotRecognizedException.Create('Feature ''' + Name +
    ''' not recognized');
end;

procedure TSaxExpatParser.SetFeature(const Name: string; State: Boolean);
begin
  { expat has been set up already }
  if FParsing then
    raise ESAXNotSupportedException.Create(
      'Cannot set features while parsing');
  if Name = feature_namespaces then
    FNamespaces := State
  else if Name = feature_external_ges then
    FExternalGes := State
  else if Name = feature_string_interning then
  begin
    if State then
    begin
      if FInterning = nil then
      begin
        // self._interning = {}
        { only stands for "on"; nothing is looked up in it }
        if FInterningDict = nil then
          FInterningDict := TObject.Create;
        FInterning := FInterningDict;
      end;
    end
    else
      FInterning := nil;
  end
  else if Name = feature_validation then
  begin
    { switching off what is always off is allowed }
    if State then
      raise ESAXNotSupportedException.Create(
        'expat does not support validation');
  end
  else if Name = feature_external_pes then
  begin
    if State then
      raise ESAXNotSupportedException.Create(
        'expat does not read external parameter entities');
  end
  else if Name = feature_namespace_prefixes then
  begin
    if State then
      raise ESAXNotSupportedException.Create(
        'expat does not report namespace prefixes');
  end
  else
    raise ESAXNotRecognizedException.Create('Feature ''' + Name +
      ''' not recognized');
end;

function TSaxExpatParser.GetProperty(const Name: string): TObject;
begin
  if Name = property_lexical_handler then
    Exit(FLexHandlerProp)
  else if Name = property_interning_dict then
    Exit(FInterning)
  else if Name = property_xml_string then
  begin
    GetPropertyString(Name);
    raise EPyTypeError.Create('Property ''' + Name + ''' is a string: ' +
      'read it with GetPropertyString');
  end;
  raise ESAXNotRecognizedException.Create('Property ''' + Name +
    ''' not recognized');
end;

function TSaxExpatParser.GetPropertyString(const Name: string):
  RawByteString;
begin
  if Name = property_xml_string then
  begin
    { the part of the input that is being read }
    if FParserState = psOpen then
    begin
      if not FParser.GetInputContext(Result) then
        Result := '';
      Exit;
    end
    else if FParserState = psClosed then
      { a _ClosedParser has no GetInputContext }
      raise ESAXNotRecognizedException.Create('This version of expat ' +
        'does not support getting the XML string')
    else
      raise ESAXNotSupportedException.Create(
        'XML string cannot be returned when not parsing');
  end;
  Result := '';
  inherited GetPropertyString(Name);
end;

procedure TSaxExpatParser.SetProperty(const Name: string; Value: TObject);
begin
  if Name = property_lexical_handler then
  begin
    { the handler must have the right type }
    if (Value <> nil) and not (Value is TLexicalHandler) then
      raise EPyTypeError.Create('the lexical handler is a TLexicalHandler');
    FLexHandlerProp := TLexicalHandler(Value);
    { change it while the parser is running }
    if FParsing then
      ResetLexHandlerProp;
  end
  else if Name = property_interning_dict then
    FInterning := Value
  else if Name = property_xml_string then
    raise ESAXNotSupportedException.Create('Property ''' + Name +
      ''' cannot be set')
  else
    raise ESAXNotRecognizedException.Create('Property ''' + Name +
      ''' not recognized');
end;

procedure TSaxExpatParser.FatalExpatError(E: EExpatError);
var
  Inner: EExpatError;
  Exc: ESAXParseException;
begin
  { exc = SAXParseException(expat.ErrorString(e.code), e, self) }
  { a copy, as the original is freed at the end of its except block }
  Inner := EExpatError.Create(E.Message);
  Inner.Code := E.Code;
  Inner.Lineno := E.Lineno;
  Inner.Offset := E.Offset;
  Exc := ESAXParseException.Create(ErrorString(E.Code).S, Inner, FSelf);
  try
    FErrHandler.FatalError(Exc);
  except
    on X: TObject do
    begin
      { the handler raised another error }
      if X <> Exc then
        Exc.Free;
      raise;
    end;
  end;
  { the handler raised nothing, so the error is not needed any more }
  Exc.Free;
end;

procedure TSaxExpatParser.FeedData(const Data: RawByteString;
  IsStr, IsFinal: Boolean);
begin
  { the first piece of a document }
  if not FParsing then
  begin
    Reset;
    FParsing := True;
    FContHandler.StartDocument;
  end;
  try
    { The isFinal parameter is internal to the expat reader. If it is
      set to true, expat will check validity of the entire document.
      When feeding chunks, they are not normally final - except when
      invoked from close. }
    if IsStr then
      FParser.Parse(Data, IsFinal)
    else
      FParser.ParseBytes(Data, IsFinal);
  except
    on E: EExpatError do
      FatalExpatError(E);
  end;
end;

procedure TSaxExpatParser.Feed(const Data: string; IsFinal: Boolean);
begin
  FeedData(Data, True, IsFinal);
end;

procedure TSaxExpatParser.FeedBytes(const Data: RawByteString;
  IsFinal: Boolean);
begin
  FeedData(Data, False, IsFinal);
end;

procedure TSaxExpatParser.Flush;
var
  WasEnabled: Boolean;
begin
  { nothing to do before the start and after the end }
  if FParserState <> psOpen then
    Exit;
  { expat waits for more input before it reports an unfinished part }
  WasEnabled := FParser.GetReparseDeferralEnabled;
  try
    try
      FParser.SetReparseDeferralEnabled(False);
      FParser.ParseBytes('', False);
    except
      on E: EExpatError do
        FatalExpatError(E);
    end;
  { the setting of the program comes back in any case }
  finally
    FParser.SetReparseDeferralEnabled(WasEnabled);
  end;
end;

procedure TSaxExpatParser.CloseSource;
var
  F: TIOBase;
begin
  try
    F := FSource.GetCharacterStream;
    if F <> nil then
      { the text stream may be there without a byte stream, and the other way
        }
      F.Close;
  finally
    F := FSource.GetByteStream;
    if F <> nil then
      F.Close;
  end;
end;

procedure TSaxExpatParser.Close;
begin
  if (Length(FEntityStack) > 0) or (FParserState <> psOpen) then
    { If we are completing an external entity, do nothing here }
    Exit;
  try
    { an empty last piece makes expat check the whole document }
    FeedBytes('', True);
    FContHandler.EndDocument;
    FParsing := False;
    { break cycle created by expat handlers pointing to our methods }
    FreeAndNil(FParser);
    FParserState := psNone;
  finally
    FParsing := False;
    { only after an error: keep the place, as the parser goes away }
    if FParserState = psOpen then
    begin
      FClosedColumn := FParser.ErrorColumnNumber;
      FClosedLine := FParser.ErrorLineNumber;
      FreeAndNil(FParser);
      FParserState := psClosed;
    end;
    CloseSource;
  end;
end;

procedure TSaxExpatParser.ResetContHandler;
begin
  { expat calls the handler of the program directly }
  FParser.ProcessingInstructionHandler := @ProcessingInstructionH;
  FParser.CharacterDataHandler := @FContHandler.Characters;
end;

procedure TSaxExpatParser.ResetLexHandlerProp;
var
  Lex: TLexicalHandler;
begin
  Lex := FLexHandlerProp;
  { switch all of them off }
  if Lex = nil then
  begin
    FParser.CommentHandler := nil;
    FParser.StartCdataSectionHandler := nil;
    FParser.EndCdataSectionHandler := nil;
    FParser.StartDoctypeDeclHandler := nil;
    FParser.EndDoctypeDeclHandler := nil;
  end
  else
  begin
    FParser.CommentHandler := @CommentH;
    FParser.StartCdataSectionHandler := @Lex.StartCDATA;
    FParser.EndCdataSectionHandler := @Lex.EndCDATA;
    FParser.StartDoctypeDeclHandler := @StartDoctypeDeclH;
    FParser.EndDoctypeDeclHandler := @Lex.EndDTD;
  end;
end;

procedure TSaxExpatParser.Reset;
var
  Enc: TXmlStr;
begin
  { drop the old parsers and make a new one }
  FreeParsers;
  Enc := FSource.GetEncoding;
  if FNamespaces then
  begin
    { the names come as address, local name and prefix with blanks between }
    FParser := TExpatParser.CreateParser(Enc.S, Enc.Has, ' ', True);
    FParser.NamespacePrefixes := True;
    FParser.StartElementHandler := @StartElementNSH;
    FParser.EndElementHandler := @EndElementNSH;
  end
  else
  begin
    { without namespaces the names come as they are written }
    FParser := TExpatParser.CreateParser(Enc.S, Enc.Has, '', False);
    FParser.StartElementHandler := @StartElementH;
    FParser.EndElementHandler := @EndElementH;
  end;
  { tell the new parser which routines to call }
  FParserState := psOpen;
  ResetContHandler;
  FParser.UnparsedEntityDeclHandler := @UnparsedEntityDeclH;
  FParser.NotationDeclHandler := @NotationDeclH;
  FParser.StartNamespaceDeclHandler := @StartNamespaceDeclH;
  FParser.EndNamespaceDeclHandler := @EndNamespaceDeclH;
  if FLexHandlerProp <> nil then
    ResetLexHandlerProp;
  FParser.ExternalEntityRefHandler := @ExternalEntityRefH;
  FParser.SkippedEntityHandler := @SkippedEntityH;
  { ask for the outer DTD, unless the document is standalone }
  FParser.SetParamEntityParsing(XML_PARAM_ENTITY_PARSING_UNLESS_STANDALONE);
  FParsing := False;
  FEntityStack := nil;
end;

function TSaxExpatParser.GetColumnNumber: TOptInt;
begin
  case FParserState of
    { before the start }
    psNone: Result := OptIntNone;
    { the place kept by Close }
    psClosed: Result := OptInt(FClosedColumn);
  else
    Result := OptInt(FParser.ErrorColumnNumber);
  end;
end;

function TSaxExpatParser.GetLineNumber: TOptInt;
begin
  case FParserState of
    psNone: Result := OptInt(1);
    psClosed: Result := OptInt(FClosedLine);
  else
    Result := OptInt(FParser.ErrorLineNumber);
  end;
end;

function TSaxExpatParser.GetPublicId: TXmlStr;
begin
  Result := FSource.GetPublicId;
end;

function TSaxExpatParser.GetSystemId: TXmlStr;
begin
  Result := FSource.GetSystemId;
end;

procedure TSaxExpatParser.StartElementH(const Name: string;
  const Attrs: TStringArray);
var
  Names, Values: TStringArray;
  I: Integer;
  A: TAttributesImpl;
begin
  { names and values take turns in Attrs }
  SetLength(Names, Length(Attrs) div 2);
  SetLength(Values, Length(Attrs) div 2);
  for I := 0 to High(Names) do
  begin
    Names[I] := Attrs[2 * I];
    Values[I] := Attrs[2 * I + 1];
  end;
  A := TAttributesImpl.Create(Names, Values);
  try
    FContHandler.StartElement(Name, A);
  finally
    { the object is valid only during the call; use Copy to keep it }
    A.Free;
  end;
end;

procedure TSaxExpatParser.EndElementH(const Name: string);
begin
  FContHandler.EndElement(Name);
end;

{ the (uri, localname) of an expat name with its namespace }
function NsPair(const Name: string): TSaxName;
var
  Pair: TStringArray;
begin
  { the parts are separated by blanks }
  Pair := SplitWhite(Name);
  if Length(Pair) = 1 then
    Result := SaxName(Name)
  else
    { 3 parts: the prefix is dropped }
    Result := SaxName(Pair[0], Pair[1]);
end;

procedure TSaxExpatParser.StartElementNSH(const Name: string;
  const Attrs: TStringArray);
var
  Pair: TSaxName;
  NewNames: TSaxNameArray;
  Values, QNames, Parts: TStringArray;
  I, N: Integer;
  AName: string;
  A: TAttributesNSImpl;
begin
  Pair := NsPair(Name);
  N := Length(Attrs) div 2;
  SetLength(NewNames, N);
  SetLength(Values, N);
  SetLength(QNames, N);
  for I := 0 to N - 1 do
  begin
    AName := Attrs[2 * I];
    Parts := SplitWhite(AName);
    { an attribute without a namespace }
    if Length(Parts) = 1 then
    begin
      QNames[I] := AName;
      NewNames[I] := SaxName(AName);
    end
    { address, local name and prefix }
    else if Length(Parts) = 3 then
    begin
      QNames[I] := Parts[2] + ':' + Parts[1];
      NewNames[I] := SaxName(Parts[0], Parts[1]);
    end
    else
    begin
      { default namespace }
      QNames[I] := Parts[1];
      NewNames[I] := SaxName(Parts[0], Parts[1]);
    end;
    Values[I] := Attrs[2 * I + 1];
  end;
  A := TAttributesNSImpl.Create(NewNames, Values, QNames);
  try
    FContHandler.StartElementNS(Pair, XmlStrNone, A);
  finally
    A.Free;
  end;
end;

procedure TSaxExpatParser.EndElementNSH(const Name: string);
begin
  FContHandler.EndElementNS(NsPair(Name), XmlStrNone);
end;

procedure TSaxExpatParser.ProcessingInstructionH(const Target: string;
  const Data: TXmlStr);
begin
  { missing data is the empty string }
  FContHandler.ProcessingInstruction(Target, Data.S);
end;

procedure TSaxExpatParser.StartNamespaceDeclH(const Prefix, Uri: TXmlStr);
begin
  FContHandler.StartPrefixMapping(Prefix, Uri);
end;

procedure TSaxExpatParser.EndNamespaceDeclH(const Prefix: TXmlStr);
begin
  FContHandler.EndPrefixMapping(Prefix);
end;

procedure TSaxExpatParser.CommentH(const Data: TXmlStr);
begin
  FLexHandlerProp.Comment(Data.S);
end;

procedure TSaxExpatParser.StartDoctypeDeclH(const Name, SysId,
  PubId: TXmlStr; HasInternalSubset: Integer);
begin
  { expat gives the two ids in another order }
  FLexHandlerProp.StartDTD(Name, PubId, SysId);
end;

procedure TSaxExpatParser.UnparsedEntityDeclH(const Name, Base, SysId,
  PubId, NotationName: TXmlStr);
begin
  FDTDHandler.UnparsedEntityDecl(Name, PubId, SysId, NotationName);
end;

procedure TSaxExpatParser.NotationDeclH(const Name, Base, SysId,
  PubId: TXmlStr);
begin
  FDTDHandler.NotationDecl(Name, PubId, SysId);
end;

function TSaxExpatParser.ExternalEntityRefH(const Context, Base, SysId,
  PubId: TXmlStr): Integer;
var
  Source: TInputSource;
  Base2: string;
  N: Integer;
  Sub: TExpatParser;
begin
  { the program does not want them: act as if it was read }
  if not FExternalGes then
    Exit(1);
  Source := Own(FEntHandler.ResolveEntity(PubId, SysId));
  { names are meant from the place of the current source }
  if FSource.GetSystemId.Has then
    Base2 := FSource.GetSystemId.S
  else
    Base2 := '';
  Source := PrepareInputSource(Source, Base2);
  { keep the current parser and go on with one for the entity }
  N := Length(FEntityStack);
  SetLength(FEntityStack, N + 1);
  FEntityStack[N].Parser := FParser;
  FEntityStack[N].Source := FSource;
  FParser := FParser.ExternalEntityParserCreate(Context);
  FSource := Source;
  try
    IncrementalParse(Source);
  except
    on Exception do
      { 0 tells expat that it failed }
      Exit(0);  { FIXME: save error info here? }
  end;
  { the entity has been read: back to the outer parser }
  N := High(FEntityStack);
  Sub := FParser;
  FParser := FEntityStack[N].Parser;
  FSource := FEntityStack[N].Source;
  SetLength(FEntityStack, N);
  Sub.Free;
  Result := 1;
end;

procedure TSaxExpatParser.SkippedEntityH(const Name: TXmlStr;
  IsPe: Integer);
var
  S: string;
begin
  S := Name.S;
  { a parameter entity is marked with a percent sign }
  if IsPe <> 0 then
    S := '%' + S;
  FContHandler.SkippedEntity(S);
end;

function CreateParser(NamespaceHandling: Boolean; BufSize: Integer):
  TSaxExpatParser;
begin
  Result := TSaxExpatParser.Create(NamespaceHandling, BufSize);
end;

{ ==== __init__.py ==== }

procedure RunParse(Source: TInputSource; Owned: TObject;
  Handler: TContentHandler; ErrorHandler: TErrorHandler);
var
  Parser: TXMLReader;
  OwnErr: TErrorHandler;
begin
  { the shared part: make a parser, use it and free everything }
  OwnErr := nil;
  Parser := nil;
  try
    if ErrorHandler = nil then
    begin
      { without a handler errors are raised }
      OwnErr := TErrorHandler.Create;
      ErrorHandler := OwnErr;
    end;
    Parser := MakeParser;
    Parser.SetContentHandler(Handler);
    Parser.SetErrorHandler(ErrorHandler);
    Parser.Parse(Source);
  finally
    Parser.Free;
    OwnErr.Free;
    Owned.Free;
  end;
end;

procedure Parse(const SystemId: string; Handler: TContentHandler;
  ErrorHandler: TErrorHandler);
var
  Parser: TXMLReader;
  OwnErr: TErrorHandler;
begin
  OwnErr := nil;
  { as RunParse, but the parser opens the file itself }
  Parser := MakeParser;
  try
    if ErrorHandler = nil then
    begin
      OwnErr := TErrorHandler.Create;
      ErrorHandler := OwnErr;
    end;
    Parser.SetContentHandler(Handler);
    Parser.SetErrorHandler(ErrorHandler);
    Parser.Parse(SystemId);
  finally
    Parser.Free;
    OwnErr.Free;
  end;
end;

procedure Parse(Stream: TIOBase; Handler: TContentHandler;
  ErrorHandler: TErrorHandler);
var
  Parser: TXMLReader;
  OwnErr: TErrorHandler;
begin
  OwnErr := nil;
  { as RunParse, but the parser makes the source itself }
  Parser := MakeParser;
  try
    if ErrorHandler = nil then
    begin
      OwnErr := TErrorHandler.Create;
      ErrorHandler := OwnErr;
    end;
    Parser.SetContentHandler(Handler);
    Parser.SetErrorHandler(ErrorHandler);
    Parser.Parse(Stream);
  finally
    Parser.Free;
    OwnErr.Free;
  end;
end;

procedure Parse(Source: TInputSource; Handler: TContentHandler;
  ErrorHandler: TErrorHandler);
begin
  RunParse(Source, nil, Handler, ErrorHandler);
end;

procedure ParseString(const S: string; Handler: TContentHandler;
  ErrorHandler: TErrorHandler);
var
  InpSrc: TInputSource;
  Stream: TStringIO;
begin
  { the string is read like a text file }
  Stream := TStringIO.Create(S);
  try
    InpSrc := TInputSource.Create;
    InpSrc.SetCharacterStream(Stream);
    RunParse(InpSrc, InpSrc, Handler, ErrorHandler);
  finally
    Stream.Free;
  end;
end;

procedure ParseStringBytes(const B: RawByteString;
  Handler: TContentHandler; ErrorHandler: TErrorHandler);
var
  InpSrc: TInputSource;
  Stream: TBytesIO;
begin
  { the same for bytes, whose encoding the parser finds out }
  Stream := TBytesIO.Create(BytesOf(B));
  try
    InpSrc := TInputSource.Create;
    InpSrc.SetByteStream(Stream);
    RunParse(InpSrc, InpSrc, Handler, ErrorHandler);
  finally
    Stream.Free;
  end;
end;

function DefaultParserList: TStringArray;
begin
  Result := System.Copy(GDefaultParserList);
end;

{ _create_parser }
function CreateNamedParser(const ParserName: string; out Reader: TXMLReader):
  Boolean;
begin
  { __import__(parser_name): the one driver module there is }
  { there is only one }
  Result := ParserName = 'xml.sax.expatreader';
  if Result then
    Reader := CreateParser;
end;

function MakeParser(const ParserList: array of string): TXMLReader;
var
  I: Integer;
begin
  { Creates and returns a SAX parser. Creates the first parser it is able
    to instantiate of the ones given in the iterable created by chaining
    parser_list and default_parser_list. }
  for I := 0 to High(ParserList) do
    if CreateNamedParser(ParserList[I], Result) then
      Exit;
  { then the default ones }
  for I := 0 to High(GDefaultParserList) do
    if CreateNamedParser(GDefaultParserList[I], Result) then
      Exit;
  raise ESAXReaderNotAvailable.Create('No parsers found');
end;

function MakeParser: TXMLReader;
begin
  Result := MakeParser([]);
end;

var
  EnvParsers: string;

initialization
  { the variable replaces the list, as in Python }
  SetLength(GDefaultParserList, 1);
  GDefaultParserList[0] := 'xml.sax.expatreader';
  EnvParsers := GetEnvironmentVariable('PY_SAX_PARSER');
  if EnvParsers <> '' then
    GDefaultParserList := TStringArray(EnvParsers.Split([',']));
end.
