unit Expat;

{ Expat - Free Pascal port of Python's pyexpat (xml.parsers.expat).

  Translated from CPython 3.12 Modules/pyexpat.c over the Expat library,
  which is loaded at run time (libexpat.so.1, libexpat.1.dylib,
  libexpat-1.dll or libexpat.dll) and called the way the C module calls
  it: the xmlparser object with its handlers, the character-data buffer,
  ordered and specified attributes, namespace triplets, Parse and
  ParseFile, the error attributes and ExpatError, external entity
  parsers, and the module's ErrorString, EXPAT_VERSION, version_info,
  features, errors (codes and messages) and model constants.

  Adaptations:
  - A handler is a method pointer of its own type; nil is None. A string
    that the C module turns into None when Expat passes NULL is a
    TXmlStr (Has is False for None). The attributes of StartElement are
    the pairs name, value in document order, which is also the order of
    the dict that CPython builds when ordered_attributes is false.
  - Strings are UTF-8 Pascal strings, so the intern dictionary changes
    nothing that can be seen and is not kept; ParserCreate's Intern
    argument is left out.
  - A Pascal exception that a handler raises is the Python exception
    that the handler raised: Expat is stopped, the handlers are cleared
    (flag_error) and Parse raises the exception again.
  - ParseFile reads a TStream.
  - The unknown-encoding handler decodes the 256 bytes with Codecs (and
    the codecs of Encodings), as PyUnknownEncodingHandler does with
    Python's codecs; its data is the parser, so that the codec's
    exception is the parser's exception in hand. A sub-parser gets the
    handler too (Expat copies it with the parser's own data).
  - The hash salt of Expat is left at its default (CPython passes its
    own hash secret).
  - A parser from ExternalEntityParserCreate must be freed before its
    parent (CPython's sub-parser keeps a reference to the parent).
  - Expat divides floating point numbers and expects infinity for x / 0,
    as C does. The floating point exceptions are therefore masked while
    it works, but not in the handlers.
  - SetAllocTrackerActivationThreshold and
    SetAllocTrackerMaximumAmplification need libexpat 2.7.2 or later.
    With an older library they raise the AttributeError that Python has
    for a module compiled against it. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, Classes, PyTypes, PyErrors;

const
  { errors: the codes of enum XML_Error }
  XML_ERROR_NONE = 0;
  XML_ERROR_NO_MEMORY = 1;
  XML_ERROR_SYNTAX = 2;
  XML_ERROR_NO_ELEMENTS = 3;
  XML_ERROR_INVALID_TOKEN = 4;
  XML_ERROR_UNCLOSED_TOKEN = 5;
  XML_ERROR_PARTIAL_CHAR = 6;
  XML_ERROR_TAG_MISMATCH = 7;
  XML_ERROR_DUPLICATE_ATTRIBUTE = 8;
  XML_ERROR_JUNK_AFTER_DOC_ELEMENT = 9;
  XML_ERROR_PARAM_ENTITY_REF = 10;
  XML_ERROR_UNDEFINED_ENTITY = 11;
  XML_ERROR_RECURSIVE_ENTITY_REF = 12;
  XML_ERROR_ASYNC_ENTITY = 13;
  XML_ERROR_BAD_CHAR_REF = 14;
  XML_ERROR_BINARY_ENTITY_REF = 15;
  XML_ERROR_ATTRIBUTE_EXTERNAL_ENTITY_REF = 16;
  XML_ERROR_MISPLACED_XML_PI = 17;
  XML_ERROR_UNKNOWN_ENCODING = 18;
  XML_ERROR_INCORRECT_ENCODING = 19;
  XML_ERROR_UNCLOSED_CDATA_SECTION = 20;
  XML_ERROR_EXTERNAL_ENTITY_HANDLING = 21;
  XML_ERROR_NOT_STANDALONE = 22;
  XML_ERROR_UNEXPECTED_STATE = 23;
  XML_ERROR_ENTITY_DECLARED_IN_PE = 24;
  XML_ERROR_FEATURE_REQUIRES_XML_DTD = 25;
  XML_ERROR_CANT_CHANGE_FEATURE_ONCE_PARSING = 26;
  XML_ERROR_UNBOUND_PREFIX = 27;
  XML_ERROR_UNDECLARING_PREFIX = 28;
  XML_ERROR_INCOMPLETE_PE = 29;
  XML_ERROR_XML_DECL = 30;
  XML_ERROR_TEXT_DECL = 31;
  XML_ERROR_PUBLICID = 32;
  XML_ERROR_SUSPENDED = 33;
  XML_ERROR_NOT_SUSPENDED = 34;
  XML_ERROR_ABORTED = 35;
  XML_ERROR_FINISHED = 36;
  XML_ERROR_SUSPEND_PE = 37;
  XML_ERROR_RESERVED_PREFIX_XML = 38;
  XML_ERROR_RESERVED_PREFIX_XMLNS = 39;
  XML_ERROR_RESERVED_NAMESPACE_URI = 40;
  XML_ERROR_INVALID_ARGUMENT = 41;
  XML_ERROR_NO_BUFFER = 42;
  XML_ERROR_AMPLIFICATION_LIMIT_BREACH = 43;

  { model }
  XML_CTYPE_EMPTY = 1;
  XML_CTYPE_ANY = 2;
  XML_CTYPE_MIXED = 3;
  XML_CTYPE_NAME = 4;
  XML_CTYPE_CHOICE = 5;
  XML_CTYPE_SEQ = 6;
  XML_CQUANT_NONE = 0;
  XML_CQUANT_OPT = 1;
  XML_CQUANT_REP = 2;
  XML_CQUANT_PLUS = 3;

  XML_PARAM_ENTITY_PARSING_NEVER = 0;
  XML_PARAM_ENTITY_PARSING_UNLESS_STANDALONE = 1;
  XML_PARAM_ENTITY_PARSING_ALWAYS = 2;

  native_encoding = 'UTF-8';

type
  { xml.parsers.expat.ExpatError (error), with code, lineno and offset }
  EExpatError = class(EPyError)
  public
    Code: Integer;
    Lineno, Offset: Int64;
    function PyName: string; override;
  end;

  { a string, or None }
  TXmlStr = record
    Has: Boolean;
    S: string;
  end;

  { the tuple of a content model: (type, quant, name, children) }
  TXmlContent = record
    CType, Quant: Integer;
    Name: TXmlStr;
    Children: array of TXmlContent;
  end;

  TExpatFeature = record
    Name: string;
    Value: Int64;
  end;
  TExpatFeatureArray = array of TExpatFeature;

  TExpatParser = class;

  TStartElementHandler = procedure(const Name: string;
    const Attrs: TStringArray) of object;
  TEndElementHandler = procedure(const Name: string) of object;
  TProcessingInstructionHandler = procedure(const Target: string;
    const Data: TXmlStr) of object;
  TCharacterDataHandler = procedure(const Data: string) of object;
  TUnparsedEntityDeclHandler = procedure(const EntityName, Base, SystemId,
    PublicId, NotationName: TXmlStr) of object;
  TNotationDeclHandler = procedure(const NotationName, Base, SystemId,
    PublicId: TXmlStr) of object;
  TStartNamespaceDeclHandler = procedure(const Prefix, Uri: TXmlStr)
    of object;
  TEndNamespaceDeclHandler = procedure(const Prefix: TXmlStr) of object;
  TCommentHandler = procedure(const Data: TXmlStr) of object;
  TSimpleHandler = procedure of object;
  TDefaultHandler = procedure(const Data: string) of object;
  TNotStandaloneHandler = function: Integer of object;
  TExternalEntityRefHandler = function(const Context, Base, SystemId,
    PublicId: TXmlStr): Integer of object;
  TStartDoctypeDeclHandler = procedure(const DoctypeName, SystemId,
    PublicId: TXmlStr; HasInternalSubset: Integer) of object;
  TEntityDeclHandler = procedure(const EntityName: TXmlStr;
    IsParameterEntity: Integer; const Value, Base, SystemId, PublicId,
    NotationName: TXmlStr) of object;
  TXmlDeclHandler = procedure(const Version, Encoding: TXmlStr;
    Standalone: Integer) of object;
  TElementDeclHandler = procedure(const Name: TXmlStr;
    const Model: TXmlContent) of object;
  TAttlistDeclHandler = procedure(const ElName, AttName: TXmlStr;
    const AttType, Dflt: TXmlStr; IsRequired: Integer) of object;
  TSkippedEntityHandler = procedure(const EntityName: TXmlStr;
    IsParameterEntity: Integer) of object;

  { the handlers, in the order of handler_info }
  THandlerKind = (hkStartElement, hkEndElement, hkProcessingInstruction,
    hkCharacterData, hkUnparsedEntityDecl, hkNotationDecl,
    hkStartNamespaceDecl, hkEndNamespaceDecl, hkComment,
    hkStartCdataSection, hkEndCdataSection, hkDefault,
    hkDefaultHandlerExpand, hkNotStandalone, hkExternalEntityRef,
    hkStartDoctypeDecl, hkEndDoctypeDecl, hkEntityDecl, hkXmlDecl,
    hkElementDecl, hkAttlistDecl, hkSkippedEntity);

  { pyexpat.xmlparser }
  TExpatParser = class
  private
    FItself: Pointer;
    FParent: TExpatParser;
    FOrderedAttributes: Boolean;
    FSpecifiedAttributes: Boolean;
    FInCallback: Boolean;
    { XML_Parse is running, and the mask of its caller }
    FInLibrary: Boolean;
    FMask: TFPUExceptionMask;
    FNsPrefixes: Boolean;
    FBuffer: string;
    FHasBuffer: Boolean;
    FBufferSize: Integer;
    FBufferUsed: Integer;
    FReparseDeferralEnabled: Boolean;
    FHandlers: array[THandlerKind] of TMethod;
    { the exception in hand, as PyErr_Occurred() }
    FError: Exception;
    procedure SetInCallback(V: Boolean);
    { every handler runs between True and False }
    property InCallback: Boolean read FInCallback write SetInCallback;
    procedure SetHandler(Kind: THandlerKind; const M: TMethod);
    function GetHandler(Kind: THandlerKind): TMethod;
    function HaveHandler(Kind: THandlerKind): Boolean;
    procedure ClearHandlers(Initial: Boolean);
    procedure FlagError;
    procedure Caught(E: Exception);
    function RunParser(S: PChar; Len: Integer; IsFinal: Boolean): Integer;
    function CallCharacterHandler(Data: PChar; Len: Integer): Integer;
    function FlushCharacterBuffer: Integer;
    procedure GetParseResult(Rv: Integer);
    function GetBufferText: Boolean;
    procedure SetBufferText(V: Boolean);
    procedure SetBufferSize(V: Int64);
    procedure SetNamespacePrefixes(V: Boolean);
    function GetErrorCode: Integer;
    function GetErrorLineNumber: Int64;
    function GetErrorColumnNumber: Int64;
    function GetErrorByteIndex: Int64;
    function GetCurrentLineNumber: Int64;
    function GetCurrentColumnNumber: Int64;
    function GetCurrentByteIndex: Int64;
    procedure RaiseError(Code: Integer; const ErrMsg: string = '';
      HasMsg: Boolean = False);
    function GetStartElement: TStartElementHandler;
    procedure SetStartElement(V: TStartElementHandler);
    function GetEndElement: TEndElementHandler;
    procedure SetEndElement(V: TEndElementHandler);
    function GetPI: TProcessingInstructionHandler;
    procedure SetPI(V: TProcessingInstructionHandler);
    function GetCharacterData: TCharacterDataHandler;
    procedure SetCharacterData(V: TCharacterDataHandler);
    function GetUnparsedEntityDecl: TUnparsedEntityDeclHandler;
    procedure SetUnparsedEntityDecl(V: TUnparsedEntityDeclHandler);
    function GetNotationDecl: TNotationDeclHandler;
    procedure SetNotationDecl(V: TNotationDeclHandler);
    function GetStartNamespaceDecl: TStartNamespaceDeclHandler;
    procedure SetStartNamespaceDecl(V: TStartNamespaceDeclHandler);
    function GetEndNamespaceDecl: TEndNamespaceDeclHandler;
    procedure SetEndNamespaceDecl(V: TEndNamespaceDeclHandler);
    function GetComment: TCommentHandler;
    procedure SetComment(V: TCommentHandler);
    function GetStartCdata: TSimpleHandler;
    procedure SetStartCdata(V: TSimpleHandler);
    function GetEndCdata: TSimpleHandler;
    procedure SetEndCdata(V: TSimpleHandler);
    function GetDefault: TDefaultHandler;
    procedure SetDefault(V: TDefaultHandler);
    function GetDefaultExpand: TDefaultHandler;
    procedure SetDefaultExpand(V: TDefaultHandler);
    function GetNotStandalone: TNotStandaloneHandler;
    procedure SetNotStandalone(V: TNotStandaloneHandler);
    function GetExternalEntityRef: TExternalEntityRefHandler;
    procedure SetExternalEntityRef(V: TExternalEntityRefHandler);
    function GetStartDoctypeDecl: TStartDoctypeDeclHandler;
    procedure SetStartDoctypeDecl(V: TStartDoctypeDeclHandler);
    function GetEndDoctypeDecl: TSimpleHandler;
    procedure SetEndDoctypeDecl(V: TSimpleHandler);
    function GetEntityDecl: TEntityDeclHandler;
    procedure SetEntityDecl(V: TEntityDeclHandler);
    function GetXmlDecl: TXmlDeclHandler;
    procedure SetXmlDecl(V: TXmlDeclHandler);
    function GetElementDecl: TElementDeclHandler;
    procedure SetElementDecl(V: TElementDeclHandler);
    function GetAttlistDecl: TAttlistDeclHandler;
    procedure SetAttlistDecl(V: TAttlistDeclHandler);
    function GetSkippedEntity: TSkippedEntityHandler;
    procedure SetSkippedEntity(V: TSkippedEntityHandler);
  public
    { use ParserCreate }
    constructor CreateParser(const Encoding: string; HasEncoding: Boolean;
      const NamespaceSeparator: string; HasSeparator: Boolean);
    destructor Destroy; override;
    { Parse(data, isfinal) of a str: Expat is told it is UTF-8 }
    function Parse(const Data: string; IsFinal: Boolean = False): Integer;
    { Parse of bytes }
    function ParseBytes(const Data: RawByteString;
      IsFinal: Boolean = False): Integer;
    function ParseFile(Source: TStream): Integer;
    procedure SetBase(const Base: string);
    function GetBase: TXmlStr;
    { GetInputContext(): False for None }
    function GetInputContext(out Context: RawByteString): Boolean;
    function ExternalEntityParserCreate(const Context: TXmlStr;
      const Encoding: string = ''; HasEncoding: Boolean = False):
      TExpatParser;
    function SetParamEntityParsing(Flag: Integer): Integer;
    procedure UseForeignDTD(Flag: Boolean = True);
    procedure SetReparseDeferralEnabled(Enabled: Boolean);
    function GetReparseDeferralEnabled: Boolean;
    { the protection against texts that make Expat use far more memory than
      they take themselves: from how many bytes on it looks, and how many
      times the size of the text it allows (at least 1.0) }
    procedure SetAllocTrackerActivationThreshold(Threshold: QWord);
    procedure SetAllocTrackerMaximumAmplification(MaxFactor: Single);
    property BufferText: Boolean read GetBufferText write SetBufferText;
    property BufferSize: Integer read FBufferSize;
    procedure SetBufferSizeValue(V: Int64);
    property BufferUsed: Integer read FBufferUsed;
    property NamespacePrefixes: Boolean read FNsPrefixes
      write SetNamespacePrefixes;
    property OrderedAttributes: Boolean read FOrderedAttributes
      write FOrderedAttributes;
    property SpecifiedAttributes: Boolean read FSpecifiedAttributes
      write FSpecifiedAttributes;
    property ErrorCode: Integer read GetErrorCode;
    property ErrorLineNumber: Int64 read GetErrorLineNumber;
    property ErrorColumnNumber: Int64 read GetErrorColumnNumber;
    property ErrorByteIndex: Int64 read GetErrorByteIndex;
    property CurrentLineNumber: Int64 read GetCurrentLineNumber;
    property CurrentColumnNumber: Int64 read GetCurrentColumnNumber;
    property CurrentByteIndex: Int64 read GetCurrentByteIndex;
    property StartElementHandler: TStartElementHandler
      read GetStartElement write SetStartElement;
    property EndElementHandler: TEndElementHandler
      read GetEndElement write SetEndElement;
    property ProcessingInstructionHandler: TProcessingInstructionHandler
      read GetPI write SetPI;
    property CharacterDataHandler: TCharacterDataHandler
      read GetCharacterData write SetCharacterData;
    property UnparsedEntityDeclHandler: TUnparsedEntityDeclHandler
      read GetUnparsedEntityDecl write SetUnparsedEntityDecl;
    property NotationDeclHandler: TNotationDeclHandler
      read GetNotationDecl write SetNotationDecl;
    property StartNamespaceDeclHandler: TStartNamespaceDeclHandler
      read GetStartNamespaceDecl write SetStartNamespaceDecl;
    property EndNamespaceDeclHandler: TEndNamespaceDeclHandler
      read GetEndNamespaceDecl write SetEndNamespaceDecl;
    property CommentHandler: TCommentHandler
      read GetComment write SetComment;
    property StartCdataSectionHandler: TSimpleHandler
      read GetStartCdata write SetStartCdata;
    property EndCdataSectionHandler: TSimpleHandler
      read GetEndCdata write SetEndCdata;
    property DefaultHandler: TDefaultHandler
      read GetDefault write SetDefault;
    property DefaultHandlerExpand: TDefaultHandler
      read GetDefaultExpand write SetDefaultExpand;
    property NotStandaloneHandler: TNotStandaloneHandler
      read GetNotStandalone write SetNotStandalone;
    property ExternalEntityRefHandler: TExternalEntityRefHandler
      read GetExternalEntityRef write SetExternalEntityRef;
    property StartDoctypeDeclHandler: TStartDoctypeDeclHandler
      read GetStartDoctypeDecl write SetStartDoctypeDecl;
    property EndDoctypeDeclHandler: TSimpleHandler
      read GetEndDoctypeDecl write SetEndDoctypeDecl;
    property EntityDeclHandler: TEntityDeclHandler
      read GetEntityDecl write SetEntityDecl;
    property XmlDeclHandler: TXmlDeclHandler
      read GetXmlDecl write SetXmlDecl;
    property ElementDeclHandler: TElementDeclHandler
      read GetElementDecl write SetElementDecl;
    property AttlistDeclHandler: TAttlistDeclHandler
      read GetAttlistDecl write SetAttlistDecl;
    property SkippedEntityHandler: TSkippedEntityHandler
      read GetSkippedEntity write SetSkippedEntity;
  end;

{ ParserCreate(encoding=None, namespace_separator=None) }
function ParserCreate: TExpatParser; overload;
function ParserCreate(const Encoding: string): TExpatParser; overload;
function ParserCreate(const Encoding: string; HasEncoding: Boolean;
  const NamespaceSeparator: string): TExpatParser; overload;
{ ErrorString(code): HasResult False for None }
function ErrorString(Code: Integer): TXmlStr;
function EXPAT_VERSION: string;
procedure VersionInfo(out Major, Minor, Micro: Integer);
function Features: TExpatFeatureArray;
{ errors.codes and errors.messages }
function ErrorCodeOfMessage(const Msg: string): Integer;
function ErrorMessageOfCode(Code: Integer): string;
{ the errors.XML_ERROR_* names, in the order of error_info_of }
function ErrorNames: TStringArray;
function XmlStrNone: TXmlStr;
function XmlStrOf(const S: string): TXmlStr;

implementation

uses
  DynLibs, Codecs, Encodings;

{ ---- libexpat ---- }

{ the records must match those of the C library byte by byte }
type
  { XML_Size and XML_Index: unsigned long and long, which are 32 bits on
    Windows; the low half is right with XML_LARGE_SIZE too }
  {$IFDEF WINDOWS}
  TXmlSize = LongWord;
  TXmlIndex = LongInt;
  TXmlLong = LongInt;
  {$ELSE}
  TXmlSize = PtrUInt;
  TXmlIndex = PtrInt;
  TXmlLong = PtrInt;
  {$ENDIF}

  PXmlCp = ^TXmlCp;
  TXmlCp = record
    CType: LongInt;
    Quant: LongInt;
    Name: PChar;
    NumChildren: LongWord;
    Children: PXmlCp;
  end;

  TXmlExpatVersion = record
    Major, Minor, Micro: LongInt;
  end;

  PXmlFeature = ^TXmlFeature;
  TXmlFeature = record
    Feature: LongInt;
    Name: PChar;
    Value: TXmlLong;
  end;

  TXmlEncoding = record
    Map: array[0..255] of LongInt;
    Data: Pointer;
    Convert: Pointer;
    Release: Pointer;
  end;
  PXmlEncoding = ^TXmlEncoding;

  { all handlers but one are set in the same way }
  TSetter = procedure(P: Pointer; H: Pointer); cdecl;

var
  { the functions are looked up at run time, so no library is needed to link }
  LibHandle: TLibHandle;
  LibLoaded: Boolean;
  XML_ParserCreate_MM: function(Encoding: PChar; MemSuite: Pointer;
    Sep: PChar): Pointer; cdecl;
  XML_ParserFree: procedure(P: Pointer); cdecl;
  XML_SetUserData: procedure(P: Pointer; U: Pointer); cdecl;
  XML_SetEncoding: function(P: Pointer; E: PChar): LongInt; cdecl;
  XML_Parse: function(P: Pointer; S: PChar; Len: LongInt;
    IsFinal: LongInt): LongInt; cdecl;
  XML_GetBuffer: function(P: Pointer; Len: LongInt): Pointer; cdecl;
  XML_ParseBuffer: function(P: Pointer; Len: LongInt;
    IsFinal: LongInt): LongInt; cdecl;
  XML_StopParser: function(P: Pointer; Resumable: Byte): LongInt; cdecl;
  XML_GetErrorCode: function(P: Pointer): LongInt; cdecl;
  XML_ErrorString: function(Code: LongInt): PChar; cdecl;
  XML_GetCurrentLineNumber: function(P: Pointer): TXmlSize; cdecl;
  XML_GetCurrentColumnNumber: function(P: Pointer): TXmlSize; cdecl;
  XML_GetCurrentByteIndex: function(P: Pointer): TXmlIndex; cdecl;
  XML_GetSpecifiedAttributeCount: function(P: Pointer): LongInt; cdecl;
  XML_SetReturnNSTriplet: procedure(P: Pointer; Do_: LongInt); cdecl;
  XML_SetBase: function(P: Pointer; B: PChar): LongInt; cdecl;
  XML_GetBase: function(P: Pointer): PChar; cdecl;
  XML_GetInputContext: function(P: Pointer; Offset, Size: PLongInt): PChar;
    cdecl;
  XML_ExternalEntityParserCreate: function(P: Pointer; Context,
    Encoding: PChar): Pointer; cdecl;
  XML_SetParamEntityParsing: function(P: Pointer; Flag: LongInt): LongInt;
    cdecl;
  XML_UseForeignDTD: function(P: Pointer; Use: Byte): LongInt; cdecl;
  XML_SetReparseDeferralEnabled: function(P: Pointer; E: Byte): Byte;
    cdecl;
  XML_SetAllocTrackerActivationThreshold: function(P: Pointer;
    Threshold: QWord): Byte; cdecl;
  XML_SetAllocTrackerMaximumAmplification: function(P: Pointer;
    MaxFactor: Single): Byte; cdecl;
  XML_FreeContentModel: procedure(P: Pointer; M: PXmlCp); cdecl;
  XML_ExpatVersion: function: PChar; cdecl;
  XML_ExpatVersionInfo: function: TXmlExpatVersion; cdecl;
  XML_GetFeatureList: function: PXmlFeature; cdecl;
  XML_SetExternalEntityRefHandler: TSetter;
  XML_SetCharacterDataHandler: TSetter;
  XML_SetUnknownEncodingHandler: procedure(P: Pointer; H: Pointer;
    Data: Pointer); cdecl;
  Setters: array[THandlerKind] of TSetter;

const
  SETTER_NAMES: array[THandlerKind] of string = (
    'XML_SetStartElementHandler', 'XML_SetEndElementHandler',
    'XML_SetProcessingInstructionHandler', 'XML_SetCharacterDataHandler',
    'XML_SetUnparsedEntityDeclHandler', 'XML_SetNotationDeclHandler',
    'XML_SetStartNamespaceDeclHandler', 'XML_SetEndNamespaceDeclHandler',
    'XML_SetCommentHandler', 'XML_SetStartCdataSectionHandler',
    'XML_SetEndCdataSectionHandler', 'XML_SetDefaultHandler',
    'XML_SetDefaultHandlerExpand', 'XML_SetNotStandaloneHandler',
    'XML_SetExternalEntityRefHandler', 'XML_SetStartDoctypeDeclHandler',
    'XML_SetEndDoctypeDeclHandler', 'XML_SetEntityDeclHandler',
    'XML_SetXmlDeclHandler', 'XML_SetElementDeclHandler',
    'XML_SetAttlistDeclHandler', 'XML_SetSkippedEntityHandler');

  CHARACTER_DATA_BUFFER_SIZE = 8192;
  MAX_CHUNK_SIZE = 1 shl 20;
  BUF_SIZE = 2048;

procedure LoadLib;
const
  NAMES: array[0..4] of string = ('libexpat.so.1', 'libexpat.so',
    'libexpat.1.dylib', 'libexpat-1.dll', 'libexpat.dll');

  function Need(const Sym: string): Pointer;
  { all functions but one have to be there }
  begin
    Result := GetProcAddress(LibHandle, Sym);
    if Result = nil then
      raise EPyImportError.Create('libexpat is missing ' + Sym);
  end;

var
  N: string;
  K: THandlerKind;
begin
  { only once for the whole program }
  if LibLoaded then
    Exit;
  LibHandle := NilHandle;
  { the first name that works }
  for N in NAMES do
  begin
    LibHandle := LoadLibrary(N);
    if LibHandle <> NilHandle then
      Break;
  end;
  if LibHandle = NilHandle then
    raise EPyImportError.Create('libexpat shared library not found');
  Pointer(XML_ParserCreate_MM) := Need('XML_ParserCreate_MM');
  Pointer(XML_ParserFree) := Need('XML_ParserFree');
  Pointer(XML_SetUserData) := Need('XML_SetUserData');
  Pointer(XML_SetEncoding) := Need('XML_SetEncoding');
  Pointer(XML_Parse) := Need('XML_Parse');
  Pointer(XML_GetBuffer) := Need('XML_GetBuffer');
  Pointer(XML_ParseBuffer) := Need('XML_ParseBuffer');
  Pointer(XML_StopParser) := Need('XML_StopParser');
  Pointer(XML_GetErrorCode) := Need('XML_GetErrorCode');
  Pointer(XML_ErrorString) := Need('XML_ErrorString');
  Pointer(XML_GetCurrentLineNumber) := Need('XML_GetCurrentLineNumber');
  Pointer(XML_GetCurrentColumnNumber) := Need('XML_GetCurrentColumnNumber');
  Pointer(XML_GetCurrentByteIndex) := Need('XML_GetCurrentByteIndex');
  Pointer(XML_GetSpecifiedAttributeCount) :=
    Need('XML_GetSpecifiedAttributeCount');
  Pointer(XML_SetReturnNSTriplet) := Need('XML_SetReturnNSTriplet');
  Pointer(XML_SetBase) := Need('XML_SetBase');
  Pointer(XML_GetBase) := Need('XML_GetBase');
  Pointer(XML_GetInputContext) := Need('XML_GetInputContext');
  Pointer(XML_ExternalEntityParserCreate) :=
    Need('XML_ExternalEntityParserCreate');
  Pointer(XML_SetParamEntityParsing) := Need('XML_SetParamEntityParsing');
  Pointer(XML_UseForeignDTD) := Need('XML_UseForeignDTD');
  { only new versions of the library have these }
  Pointer(XML_SetReparseDeferralEnabled) := GetProcAddress(LibHandle,
    'XML_SetReparseDeferralEnabled');
  Pointer(XML_SetAllocTrackerActivationThreshold) := GetProcAddress(LibHandle,
    'XML_SetAllocTrackerActivationThreshold');
  Pointer(XML_SetAllocTrackerMaximumAmplification) := GetProcAddress(
    LibHandle, 'XML_SetAllocTrackerMaximumAmplification');
  Pointer(XML_FreeContentModel) := Need('XML_FreeContentModel');
  Pointer(XML_ExpatVersion) := Need('XML_ExpatVersion');
  Pointer(XML_ExpatVersionInfo) := Need('XML_ExpatVersionInfo');
  Pointer(XML_GetFeatureList) := Need('XML_GetFeatureList');
  Pointer(XML_SetUnknownEncodingHandler) :=
    Need('XML_SetUnknownEncodingHandler');
  { one function for each kind of handler }
  for K := Low(THandlerKind) to High(THandlerKind) do
    Pointer(Setters[K]) := Need(SETTER_NAMES[K]);
  XML_SetExternalEntityRefHandler := Setters[hkExternalEntityRef];
  XML_SetCharacterDataHandler := Setters[hkCharacterData];
  LibLoaded := True;
end;

{ ---- strings ---- }

function XmlStrNone: TXmlStr;
begin
  { Has tells None from an empty text }
  Result.Has := False;
  Result.S := '';
end;

function XmlStrOf(const S: string): TXmlStr;
begin
  Result.Has := True;
  Result.S := S;
end;

{ conv_string_to_unicode, string_intern }
function Conv(P: PChar): TXmlStr;
begin
  { a null pointer stands for None }
  if P = nil then
    Exit(XmlStrNone);
  Result := XmlStrOf(string(P));
end;

function ConvLen(P: PChar; Len: Integer): TXmlStr;
var
  S: string;
begin
  { text of a given length, without a zero at the end }
  if P = nil then
    Exit(XmlStrNone);
  S := '';
  SetLength(S, Len);
  if Len > 0 then
    System.Move(P^, S[1], Len);
  Result := XmlStrOf(S);
end;

{ ---- the error ---- }

function EExpatError.PyName: string;
begin
  Result := 'ExpatError';
end;

{ set_xml_error }
procedure SetXmlError(Code: Integer; Lineno, Column: Int64;
  const ErrMsg: string; HasMsg: Boolean);
var
  E: EExpatError;
  Arg: string;
begin
  { the usual message with the place in the text }
  if not HasMsg then
    Arg := Format('%s: line %d, column %d', [string(XML_ErrorString(Code)),
      Lineno, Column])
  else
    Arg := ErrMsg;
  E := EExpatError.Create(Arg);
  { the caller can ask for these }
  E.Code := Code;
  E.Lineno := Lineno;
  E.Offset := Column;
  raise E;
end;

procedure TExpatParser.RaiseError(Code: Integer; const ErrMsg: string;
  HasMsg: Boolean);
begin
  { the library knows where it stopped }
  SetXmlError(Code, XML_GetCurrentLineNumber(FItself),
    XML_GetCurrentColumnNumber(FItself), ErrMsg, HasMsg);
end;

{ ---- the handlers ---- }

function HandlerOf(UserData: Pointer): TExpatParser; inline;
begin
  { the parser came with the call, as a plain pointer }
  Result := TExpatParser(UserData);
end;

function ErrorExternalEntityRefHandler(Parser: Pointer; Context, Base,
  SystemId, PublicId: PChar): LongInt; cdecl;
begin
  { 0 makes the library stop }
  Result := 0;
end;

procedure NoopCharacterDataHandler(UserData: Pointer; Data: PChar;
  Len: LongInt); cdecl;
begin
  { Do nothing. }
end;

procedure TExpatParser.FlagError;
begin
  { from here on nothing is called any more }
  ClearHandlers(False);
  XML_SetExternalEntityRefHandler(FItself, @ErrorExternalEntityRefHandler);
end;

{ call_with_frame failed: the exception is in hand; Expat stops }
procedure TExpatParser.Caught(E: Exception);
begin
  { only the first error counts, it is raised later }
  if FError = nil then
    FError := E
  else
    E.Free;
  { an exception must not pass through the C code, so stop it this way }
  XML_StopParser(FItself, 0);
end;

{ no floating point exceptions, as C expects; the answer is for UnmaskFloat }
function MaskFloat: TFPUExceptionMask;
begin
  Result := Math.GetExceptionMask;
  Math.SetExceptionMask(Result + [exInvalidOp, exZeroDivide, exOverflow]);
end;

procedure UnmaskFloat(const Mask: TFPUExceptionMask);
begin
  { no old error may show up later }
  Math.ClearExceptions(False);
  Math.SetExceptionMask(Mask);
end;

procedure TExpatParser.SetInCallback(V: Boolean);
begin
  FInCallback := V;
  if V then
    UnmaskFloat(FMask)
  else
    MaskFloat;
end;

function TExpatParser.CallCharacterHandler(Data: PChar;
  Len: Integer): Integer;
var
  S: TXmlStr;
begin
  { -1 tells the caller to do nothing more }
  if not HaveHandler(hkCharacterData) then
    Exit(-1);
  S := ConvLen(Data, Len);
  InCallback := True;
  try
    TCharacterDataHandler(FHandlers[hkCharacterData])(S.S);
  except
    InCallback := False;
    Caught(Exception(AcquireExceptionObject));
    FlagError;
    XML_SetCharacterDataHandler(FItself, @NoopCharacterDataHandler);
    Exit(-1);
  end;
  InCallback := False;
  Result := 0;
end;

function TExpatParser.FlushCharacterBuffer: Integer;
var
  Mask, Caller: TFPUExceptionMask;
begin
  { nothing has been collected }
  if not FHasBuffer or (FBufferUsed = 0) then
    Exit(0);
  { this may be outside of Expat, or in another handler }
  Mask := Math.GetExceptionMask;
  Caller := FMask;
  if not FInLibrary or FInCallback then
    FMask := Mask;
  Result := CallCharacterHandler(PChar(FBuffer), FBufferUsed);
  FMask := Caller;
  UnmaskFloat(Mask);
  { empty now, even after an error }
  FBufferUsed := 0;
end;

procedure MyCharacterDataHandler(UserData: Pointer; Data: PChar;
  Len: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  { an error waits already, so nothing more is called }
  if Self.FError <> nil then
    Exit;
  { without a buffer each piece goes straight to the handler }
  if not Self.FHasBuffer then
    Self.CallCharacterHandler(Data, Len)
  else
  begin
    { it does not fit, so send first what is there }
    if Self.FBufferUsed + Len > Self.FBufferSize then
    begin
      if Self.FlushCharacterBuffer < 0 then
        Exit;
      { handler might have changed; drop the rest on the floor if there
        isn't a handler anymore }
      if not Self.HaveHandler(hkCharacterData) then
        Exit;
    end;
    { longer than the whole buffer }
    if Len > Self.FBufferSize then
    begin
      Self.CallCharacterHandler(Data, Len);
      Self.FBufferUsed := 0;
    end
    else
    { keep it until more text or something else comes }
    begin
      if Len > 0 then
        System.Move(Data^, Self.FBuffer[Self.FBufferUsed + 1], Len);
      Inc(Self.FBufferUsed, Len);
    end;
  end;
end;

type
  PPCharArray = ^TPCharArray;
  TPCharArray = array[0..MaxInt div SizeOf(PChar) - 1] of PChar;

procedure MyStartElementHandler(UserData: Pointer; Name: PChar;
  Atts: PPCharArray); cdecl;
var
  Self: TExpatParser;
  Max, I: Integer;
  Container: TStringArray;
begin
  Self := HandlerOf(UserData);
  if Self.HaveHandler(hkStartElement) then
  begin
    if Self.FError <> nil then
      Exit;
    { the text before the tag comes first }
    if Self.FlushCharacterBuffer < 0 then
      Exit;
    { Set max to the number of slots filled in atts[]; max/2 is the number
      of attributes we need to process. }
    if Self.FSpecifiedAttributes then
      Max := XML_GetSpecifiedAttributeCount(Self.FItself)
    else
    { name and value in turn, up to a null pointer }
    begin
      Max := 0;
      while Atts^[Max] <> nil do
        Inc(Max, 2);
    end;
    Container := nil;
    SetLength(Container, Max);
    { copy the texts, since the library uses its memory again }
    for I := 0 to Max - 1 do
      Container[I] := string(Atts^[I]);
    { some questions are allowed only during a call }
    Self.InCallback := True;
    try
      TStartElementHandler(Self.FHandlers[hkStartElement])(string(Name),
        Container);
    except
      Self.InCallback := False;
      Self.Caught(Exception(AcquireExceptionObject));
      Self.FlagError;
      Exit;
    end;
    Self.InCallback := False;
  end;
end;

{ RC_HANDLER: what every other handler does around its call; True when
  the handler is to be called }
function BeginCall(Self: TExpatParser; Kind: THandlerKind): Boolean;
begin
  Result := False;
  { nobody wants to know }
  if not Self.HaveHandler(Kind) then
    Exit;
  if Self.FError <> nil then
    Exit;
  { collected text comes before everything else }
  if Self.FlushCharacterBuffer < 0 then
    Exit;
  { the caller clears this when the handler is done }
  Self.InCallback := True;
  Result := True;
end;

procedure CallFailed(Self: TExpatParser);
begin
  { always called inside "except", so there is an exception to take }
  Self.InCallback := False;
  Self.Caught(Exception(AcquireExceptionObject));
  Self.FlagError;
end;

procedure MyEndElementHandler(UserData: Pointer; Name: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkEndElement) then
    Exit;
  try
    TEndElementHandler(Self.FHandlers[hkEndElement])(string(Name));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyProcessingInstructionHandler(UserData: Pointer; Target,
  Data: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkProcessingInstruction) then
    Exit;
  try
    TProcessingInstructionHandler(
      Self.FHandlers[hkProcessingInstruction])(string(Target), Conv(Data));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyUnparsedEntityDeclHandler(UserData: Pointer; EntityName, Base,
  SystemId, PublicId, NotationName: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkUnparsedEntityDecl) then
    Exit;
  try
    TUnparsedEntityDeclHandler(Self.FHandlers[hkUnparsedEntityDecl])(
      Conv(EntityName), Conv(Base), Conv(SystemId), Conv(PublicId),
      Conv(NotationName));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyEntityDeclHandler(UserData: Pointer; EntityName: PChar;
  IsParameterEntity: LongInt; Value: PChar; ValueLength: LongInt; Base,
  SystemId, PublicId, NotationName: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkEntityDecl) then
    Exit;
  try
    TEntityDeclHandler(Self.FHandlers[hkEntityDecl])(Conv(EntityName),
      IsParameterEntity, ConvLen(Value, ValueLength), Conv(Base),
      Conv(SystemId), Conv(PublicId), Conv(NotationName));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyXmlDeclHandler(UserData: Pointer; Version, Encoding: PChar;
  Standalone: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkXmlDecl) then
    Exit;
  try
    TXmlDeclHandler(Self.FHandlers[hkXmlDecl])(Conv(Version),
      Conv(Encoding), Standalone);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

{ conv_content_model }
function ConvContentModel(Model: PXmlCp): TXmlContent;
var
  I: Integer;
begin
  { the parts of a declaration form a tree }
  Result.CType := Model^.CType;
  Result.Quant := Model^.Quant;
  Result.Name := Conv(Model^.Name);
  Result.Children := nil;
  SetLength(Result.Children, Model^.NumChildren);
  for I := 0 to Integer(Model^.NumChildren) - 1 do
    Result.Children[I] := ConvContentModel(@Model^.Children[I]);
end;

procedure MyElementDeclHandler(UserData: Pointer; Name: PChar;
  Model: PXmlCp); cdecl;
var
  Self: TExpatParser;
  M: TXmlContent;
begin
  Self := HandlerOf(UserData);
  try
    { the model must be freed in any case, so there is no early exit }
    if Self.HaveHandler(hkElementDecl) then
    begin
      if Self.FError <> nil then
        Exit;
      if Self.FlushCharacterBuffer < 0 then
        Exit;
      M := ConvContentModel(Model);
      Self.InCallback := True;
      try
        TElementDeclHandler(Self.FHandlers[hkElementDecl])(Conv(Name), M);
      except
        CallFailed(Self);
        Exit;
      end;
      Self.InCallback := False;
    end;
  { the library leaves this to the handler }
  finally
    XML_FreeContentModel(Self.FItself, Model);
  end;
end;

procedure MyAttlistDeclHandler(UserData: Pointer; ElName, AttName,
  AttType, Dflt: PChar; IsRequired: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkAttlistDecl) then
    Exit;
  try
    TAttlistDeclHandler(Self.FHandlers[hkAttlistDecl])(Conv(ElName),
      Conv(AttName), Conv(AttType), Conv(Dflt), IsRequired);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MySkippedEntityHandler(UserData: Pointer; EntityName: PChar;
  IsParameterEntity: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkSkippedEntity) then
    Exit;
  try
    TSkippedEntityHandler(Self.FHandlers[hkSkippedEntity])(
      Conv(EntityName), IsParameterEntity);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyNotationDeclHandler(UserData: Pointer; NotationName, Base,
  SystemId, PublicId: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkNotationDecl) then
    Exit;
  try
    TNotationDeclHandler(Self.FHandlers[hkNotationDecl])(
      Conv(NotationName), Conv(Base), Conv(SystemId), Conv(PublicId));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyStartNamespaceDeclHandler(UserData: Pointer; Prefix,
  Uri: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkStartNamespaceDecl) then
    Exit;
  try
    TStartNamespaceDeclHandler(Self.FHandlers[hkStartNamespaceDecl])(
      Conv(Prefix), Conv(Uri));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyEndNamespaceDeclHandler(UserData: Pointer; Prefix: PChar);
  cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkEndNamespaceDecl) then
    Exit;
  try
    TEndNamespaceDeclHandler(Self.FHandlers[hkEndNamespaceDecl])(
      Conv(Prefix));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyCommentHandler(UserData: Pointer; Data: PChar); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkComment) then
    Exit;
  try
    TCommentHandler(Self.FHandlers[hkComment])(Conv(Data));
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyStartCdataSectionHandler(UserData: Pointer); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkStartCdataSection) then
    Exit;
  try
    TSimpleHandler(Self.FHandlers[hkStartCdataSection])();
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyEndCdataSectionHandler(UserData: Pointer); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkEndCdataSection) then
    Exit;
  try
    TSimpleHandler(Self.FHandlers[hkEndCdataSection])();
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyDefaultHandler(UserData: Pointer; S: PChar; Len: LongInt);
  cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkDefault) then
    Exit;
  try
    TDefaultHandler(Self.FHandlers[hkDefault])(ConvLen(S, Len).S);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyDefaultHandlerExpand(UserData: Pointer; S: PChar;
  Len: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkDefaultHandlerExpand) then
    Exit;
  try
    TDefaultHandler(Self.FHandlers[hkDefaultHandlerExpand])(
      ConvLen(S, Len).S);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

function MyNotStandaloneHandler(UserData: Pointer): LongInt; cdecl;
var
  Self: TExpatParser;
begin
  { 0 makes the library stop, so an error has the same effect }
  Result := 0;
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkNotStandalone) then
    Exit;
  try
    Result := TNotStandaloneHandler(Self.FHandlers[hkNotStandalone])();
  except
    CallFailed(Self);
    Exit(0);
  end;
  Self.InCallback := False;
end;

function MyExternalEntityRefHandler(Parser: Pointer; Context, Base,
  SystemId, PublicId: PChar): LongInt; cdecl;
var
  Self: TExpatParser;
begin
  Result := 0;
  { XML_GetUserData is a macro: the user data is the first field of the
    parser struct }
  Self := TExpatParser(PPointer(Parser)^);
  if not BeginCall(Self, hkExternalEntityRef) then
    Exit;
  try
    Result := TExternalEntityRefHandler(
      Self.FHandlers[hkExternalEntityRef])(Conv(Context), Conv(Base),
      Conv(SystemId), Conv(PublicId));
  { the entity counts as not read }
  except
    CallFailed(Self);
    Exit(0);
  end;
  Self.InCallback := False;
end;

procedure MyStartDoctypeDeclHandler(UserData: Pointer; DoctypeName, SysId,
  PubId: PChar; HasInternalSubset: LongInt); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkStartDoctypeDecl) then
    Exit;
  try
    TStartDoctypeDeclHandler(Self.FHandlers[hkStartDoctypeDecl])(
      Conv(DoctypeName), Conv(SysId), Conv(PubId), HasInternalSubset);
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

procedure MyEndDoctypeDeclHandler(UserData: Pointer); cdecl;
var
  Self: TExpatParser;
begin
  Self := HandlerOf(UserData);
  if not BeginCall(Self, hkEndDoctypeDecl) then
    Exit;
  try
    TSimpleHandler(Self.FHandlers[hkEndDoctypeDecl])();
  except
    CallFailed(Self);
    Exit;
  end;
  Self.InCallback := False;
end;

function CHandler(Kind: THandlerKind): Pointer;
begin
  { the C function that belongs to each kind }
  case Kind of
    hkStartElement: Result := @MyStartElementHandler;
    hkEndElement: Result := @MyEndElementHandler;
    hkProcessingInstruction: Result := @MyProcessingInstructionHandler;
    hkCharacterData: Result := @MyCharacterDataHandler;
    hkUnparsedEntityDecl: Result := @MyUnparsedEntityDeclHandler;
    hkNotationDecl: Result := @MyNotationDeclHandler;
    hkStartNamespaceDecl: Result := @MyStartNamespaceDeclHandler;
    hkEndNamespaceDecl: Result := @MyEndNamespaceDeclHandler;
    hkComment: Result := @MyCommentHandler;
    hkStartCdataSection: Result := @MyStartCdataSectionHandler;
    hkEndCdataSection: Result := @MyEndCdataSectionHandler;
    hkDefault: Result := @MyDefaultHandler;
    hkDefaultHandlerExpand: Result := @MyDefaultHandlerExpand;
    hkNotStandalone: Result := @MyNotStandaloneHandler;
    hkExternalEntityRef: Result := @MyExternalEntityRefHandler;
    hkStartDoctypeDecl: Result := @MyStartDoctypeDeclHandler;
    hkEndDoctypeDecl: Result := @MyEndDoctypeDeclHandler;
    hkEntityDecl: Result := @MyEntityDeclHandler;
    hkXmlDecl: Result := @MyXmlDeclHandler;
    hkElementDecl: Result := @MyElementDeclHandler;
    hkAttlistDecl: Result := @MyAttlistDeclHandler;
  else
    Result := @MySkippedEntityHandler;
  end;
end;

{ PyUnknownEncodingHandler; the data is the parser, whose exception in
  hand is the one that the codec raised }
function UnknownEncodingHandler(EncodingHandlerData: Pointer; Name: PChar;
  Info: PXmlEncoding): LongInt; cdecl;
var
  Template: TByteArray;
  U: string;
  I, P, CP, N, Count: Integer;
  B: Byte;
  Map: array[0..255] of LongInt;
begin
  Result := 0;
  { no exception may leave this function }
  try
    { decode each of the 256 bytes to see what it stands for }
    Template := nil;
    SetLength(Template, 256);
    for I := 0 to 255 do
      Template[I] := I;
    U := CodecDecodeBytes(Template, string(Name), 'replace');
    { the code points of the str }
    Count := 0;
    P := 1;
    while P <= Length(U) do
    begin
      B := Ord(U[P]);
      { the first byte tells how many follow }
      if B < $80 then
      begin
        CP := B;
        N := 0;
      end
      else if B < $E0 then
      begin
        CP := B and $1F;
        N := 1;
      end
      else if B < $F0 then
      begin
        CP := B and $0F;
        N := 2;
      end
      else
      begin
        CP := B and $07;
        N := 3;
      end;
      { six more bits from each }
      for I := 1 to N do
        CP := (CP shl 6) or (Ord(U[P + I]) and $3F);
      Inc(P, N + 1);
      { more than 256 would not fit }
      if Count < 256 then
        if CP <> $FFFD then
          { -1 marks a byte that stands for nothing }
          Map[Count] := CP
        else
          Map[Count] := -1;
      Inc(Count);
    end;
    { each byte must be exactly one character }
    if Count <> 256 then
      raise EPyValueError.Create('multi-byte encodings are not supported');
    for I := 0 to 255 do
      Info^.Map[I] := Map[I];
    { no function is needed, the table says it all }
    Info^.Data := nil;
    Info^.Convert := nil;
    Info^.Release := nil;
    Result := 1;
  except
    { the new error takes the place of an older one }
    TExpatParser(EncodingHandlerData).FError.Free;
    TExpatParser(EncodingHandlerData).FError :=
      Exception(AcquireExceptionObject);
    { 0 tells the library that the encoding is unknown }
    Result := 0;
  end;
end;

{ ---- the parser ---- }

constructor TExpatParser.CreateParser(const Encoding: string;
  HasEncoding: Boolean; const NamespaceSeparator: string;
  HasSeparator: Boolean);
var
  Enc, Sep: PChar;
begin
  inherited Create;
  LoadLib;
  { the size for the case that a buffer is asked for }
  FBufferSize := CHARACTER_DATA_BUFFER_SIZE;
  { on, if the library knows about it }
  FReparseDeferralEnabled := Pointer(XML_SetReparseDeferralEnabled) <> nil;
  { without one the text itself tells its encoding }
  if HasEncoding then
    Enc := PChar(Encoding)
  else
    Enc := nil;
  { namespace_separator is either NULL or contains one char + \0 }
  if HasSeparator then
    Sep := PChar(NamespaceSeparator)
  else
    Sep := nil;
  FItself := XML_ParserCreate_MM(Enc, nil, Sep);
  if FItself = nil then
    raise EPyRuntimeError.Create('XML_ParserCreate failed');
  { this comes back with each call of a handler }
  XML_SetUserData(FItself, Self);
  XML_SetUnknownEncodingHandler(FItself, @UnknownEncodingHandler, Self);
  ClearHandlers(True);
end;

destructor TExpatParser.Destroy;
begin
  if FItself <> nil then
    XML_ParserFree(FItself);
  FItself := nil;
  { an error that was never raised }
  FError.Free;
  inherited Destroy;
end;

procedure TExpatParser.ClearHandlers(Initial: Boolean);
var
  K: THandlerKind;
begin
  for K := Low(THandlerKind) to High(THandlerKind) do
  begin
    FHandlers[K].Code := nil;
    FHandlers[K].Data := nil;
    { a new parser has none in the library either }
    if not Initial then
      Setters[K](FItself, nil);
  end;
end;

function TExpatParser.HaveHandler(Kind: THandlerKind): Boolean;
begin
  Result := FHandlers[Kind].Code <> nil;
end;

function TExpatParser.GetHandler(Kind: THandlerKind): TMethod;
begin
  Result := FHandlers[Kind];
end;

{ xmlparse_handler_setter }
procedure TExpatParser.SetHandler(Kind: THandlerKind; const M: TMethod);
var
  C: Pointer;
  E: Exception;
begin
  { the text so far belongs to the old handler }
  if Kind = hkCharacterData then
    { If we're changing the character data handler, flush all cached data
      with the old handler. }
    if FlushCharacterBuffer < 0 then
    begin
      { raise the error of the old handler here }
      E := FError;
      FError := nil;
      raise E;
    end;
  C := nil;
  if M.Code = nil then
  begin
    { inside a call the library must not lose its handler }
    if (Kind = hkCharacterData) and FInCallback then
      C := @NoopCharacterDataHandler;
  end
  else
    C := CHandler(Kind);
  { our own table first, then the library }
  FHandlers[Kind] := M;
  if M.Code = nil then
    FHandlers[Kind].Data := nil;
  Setters[Kind](FItself, C);
end;

{ get_parse_result }
procedure TExpatParser.GetParseResult(Rv: Integer);
var
  E: Exception;
begin
  { an error in a handler goes before one of the library }
  if FError <> nil then
  begin
    E := FError;
    { the one who catches it will free it }
    FError := nil;
    raise E;
  end;
  { the text itself is wrong }
  if Rv = 0 then
    RaiseError(XML_GetErrorCode(FItself));
  { the last text may still be in the buffer }
  if FlushCharacterBuffer < 0 then
  begin
    E := FError;
    FError := nil;
    raise E;
  end;
end;

{ XML_Parse, or XML_ParseBuffer without a text }
function TExpatParser.RunParser(S: PChar; Len: Integer;
  IsFinal: Boolean): Integer;
var
  Mask: TFPUExceptionMask;
  Inside: Boolean;
begin
  { a handler may have called this }
  Mask := FMask;
  Inside := FInLibrary;
  FMask := MaskFloat;
  FInLibrary := True;
  { errors of the handlers do not get out of here }
  if S = nil then
    Result := XML_ParseBuffer(FItself, Len, Ord(IsFinal))
  else
    Result := XML_Parse(FItself, S, Len, Ord(IsFinal));
  FInLibrary := Inside;
  UnmaskFloat(FMask);
  FMask := Mask;
end;

function TExpatParser.ParseBytes(const Data: RawByteString;
  IsFinal: Boolean): Integer;
var
  S: PChar;
  SLen: Int64;
  Rc: Integer;
begin
  S := PChar(Data);
  SLen := Length(Data);
  Rc := 1;
  { large data in pieces, as the length has only 32 bits }
  while SLen > MAX_CHUNK_SIZE do
  begin
    Rc := RunParser(S, MAX_CHUNK_SIZE, False);
    { the error is dealt with below }
    if Rc = 0 then
      Break;
    Inc(S, MAX_CHUNK_SIZE);
    Dec(SLen, MAX_CHUNK_SIZE);
  end;
  if Rc <> 0 then
    Rc := RunParser(S, SLen, IsFinal);
  GetParseResult(Rc);
  Result := Rc;
end;

function TExpatParser.Parse(const Data: string; IsFinal: Boolean): Integer;
var
  Mask: TFPUExceptionMask;
begin
  { Explicitly set UTF-8 encoding. Return code ignored. }
  Mask := MaskFloat;
  XML_SetEncoding(FItself, 'utf-8');
  UnmaskFloat(Mask);
  Result := ParseBytes(Data, IsFinal);
end;

function TExpatParser.ParseFile(Source: TStream): Integer;
var
  Rv, BytesRead: Integer;
  Buf: Pointer;
  Mask: TFPUExceptionMask;
begin
  Rv := 1;
  while True do
  begin
    { read straight into the memory of the library }
    Mask := MaskFloat;
    Buf := XML_GetBuffer(FItself, BUF_SIZE);
    UnmaskFloat(Mask);
    if Buf = nil then
    { no memory, or the parser cannot go on }
    begin
      GetParseResult(0);
      Exit(0);
    end;
    BytesRead := Source.Read(Buf^, BUF_SIZE);
    { nothing read means the end of the file }
    Rv := RunParser(nil, BytesRead, BytesRead = 0);
    { do not read on after an error in a handler }
    if FError <> nil then
      GetParseResult(Rv);
    if (Rv = 0) or (BytesRead = 0) then
      Break;
  end;
  GetParseResult(Rv);
  Result := Rv;
end;

procedure TExpatParser.SetBase(const Base: string);
var
  Mask: TFPUExceptionMask;
  Rc: Integer;
begin
  { it copies the text }
  Mask := MaskFloat;
  Rc := XML_SetBase(FItself, PChar(Base));
  UnmaskFloat(Mask);
  if Rc = 0 then
    raise EPyMemoryError.Create('');
end;

function TExpatParser.GetBase: TXmlStr;
begin
  Result := Conv(XML_GetBase(FItself));
end;

function TExpatParser.GetInputContext(out Context: RawByteString): Boolean;
var
  Offset, Size: LongInt;
  Buffer: PChar;
begin
  Context := '';
  Result := False;
  { the text around the place is known only during a call }
  if FInCallback then
  begin
    Offset := 0;
    Size := 0;
    Buffer := XML_GetInputContext(FItself, @Offset, @Size);
    if Buffer <> nil then
    begin
      { from the current place to the end }
      Context := ConvLen(Buffer + Offset, Size - Offset).S;
      Result := True;
    end;
  end;
end;

function TExpatParser.ExternalEntityParserCreate(const Context: TXmlStr;
  const Encoding: string; HasEncoding: Boolean): TExpatParser;
var
  Ctx, Enc: PChar;
  K: THandlerKind;
  Mask: TFPUExceptionMask;
begin
  { make the object without a constructor, which would open a new parser }
  Result := TExpatParser.NewInstance as TExpatParser;
  Result.FBufferSize := FBufferSize;
  Result.FBufferUsed := 0;
  Result.FHasBuffer := False;
  Result.FOrderedAttributes := FOrderedAttributes;
  Result.FSpecifiedAttributes := FSpecifiedAttributes;
  Result.FInCallback := False;
  Result.FNsPrefixes := FNsPrefixes;
  Result.FReparseDeferralEnabled := FReparseDeferralEnabled;
  { the context tells which names are open }
  if Context.Has then
    Ctx := PChar(Context.S)
  else
    Ctx := nil;
  if HasEncoding then
    Enc := PChar(Encoding)
  else
    Enc := nil;
  { shares the state of this parser }
  Mask := MaskFloat;
  Result.FItself := XML_ExternalEntityParserCreate(FItself, Ctx, Enc);
  UnmaskFloat(Mask);
  { the parent must live longer than this one }
  Result.FParent := Self;
  if FHasBuffer then
  begin
    SetLength(Result.FBuffer, Result.FBufferSize);
    Result.FHasBuffer := True;
  end;
  if Result.FItself = nil then
  begin
    { the destructor copes with a missing parser }
    Result.Free;
    raise EPyMemoryError.Create('');
  end;
  { its handlers must be called with the new object }
  XML_SetUserData(Result.FItself, Result);
  XML_SetUnknownEncodingHandler(Result.FItself, @UnknownEncodingHandler,
    Result);
  Result.ClearHandlers(True);
  { then copy handlers from self }
  for K := Low(THandlerKind) to High(THandlerKind) do
    if FHandlers[K].Code <> nil then
    begin
      { both tables, ours and that of the library }
      Result.FHandlers[K] := FHandlers[K];
      Setters[K](Result.FItself, CHandler(K));
    end;
end;

function TExpatParser.SetParamEntityParsing(Flag: Integer): Integer;
begin
  Result := XML_SetParamEntityParsing(FItself, Flag);
end;

procedure TExpatParser.UseForeignDTD(Flag: Boolean);
var
  Rc: Integer;
begin
  { only allowed before parsing starts }
  Rc := XML_UseForeignDTD(FItself, Ord(Flag));
  if Rc <> XML_ERROR_NONE then
    RaiseError(Rc);
end;

procedure TExpatParser.SetReparseDeferralEnabled(Enabled: Boolean);
begin
  { an old library does not know it, and nothing happens }
  if Pointer(XML_SetReparseDeferralEnabled) <> nil then
  begin
    XML_SetReparseDeferralEnabled(FItself, Ord(Enabled));
    FReparseDeferralEnabled := Enabled;
  end;
end;

function TExpatParser.GetReparseDeferralEnabled: Boolean;
begin
  Result := FReparseDeferralEnabled;
end;

procedure TExpatParser.SetAllocTrackerActivationThreshold(Threshold: QWord);
begin
  if Pointer(XML_SetAllocTrackerActivationThreshold) = nil then
    raise EPyAttributeError.Create('''pyexpat.xmlparser'' object has no ' +
      'attribute ''SetAllocTrackerActivationThreshold''');
  { it fails for a parser of ExternalEntityParserCreate }
  if XML_SetAllocTrackerActivationThreshold(FItself, Threshold) = 0 then
    RaiseError(XML_ERROR_INVALID_ARGUMENT, 'parser must be a root parser',
      True);
end;

procedure TExpatParser.SetAllocTrackerMaximumAmplification(
  MaxFactor: Single);
begin
  if Pointer(XML_SetAllocTrackerMaximumAmplification) = nil then
    raise EPyAttributeError.Create('''pyexpat.xmlparser'' object has no ' +
      'attribute ''SetAllocTrackerMaximumAmplification''');
  if XML_SetAllocTrackerMaximumAmplification(FItself, MaxFactor) <> 0 then
    Exit;
  { Expat does not tell which of its two reasons it was }
  if Math.IsNan(MaxFactor) or (MaxFactor < 1.0) then
    RaiseError(XML_ERROR_INVALID_ARGUMENT,
      '''max_factor'' must be at least 1.0', True);
  RaiseError(XML_ERROR_INVALID_ARGUMENT, 'parser must be a root parser',
    True);
end;

function TExpatParser.GetBufferText: Boolean;
begin
  Result := FHasBuffer;
end;

procedure TExpatParser.SetBufferText(V: Boolean);
var
  E: Exception;
begin
  if V then
  begin
    { on twice does nothing }
    if not FHasBuffer then
    begin
      FBuffer := '';
      SetLength(FBuffer, FBufferSize);
      FHasBuffer := True;
      FBufferUsed := 0;
    end;
  end
  else if FHasBuffer then
  begin
    { the text so far must not get lost }
    if FlushCharacterBuffer < 0 then
    begin
      E := FError;
      FError := nil;
      raise E;
    end;
    FBuffer := '';
    FHasBuffer := False;
  end;
end;

procedure TExpatParser.SetBufferSize(V: Int64);
var
  E: Exception;
begin
  if V <= 0 then
    raise EPyValueError.Create('buffer_size must be greater than zero');
  { trivial case -- no change }
  if V = FBufferSize then
    Exit;
  { check maximum }
  if V > High(LongInt) then
    raise EPyValueError.CreateFmt(
      'buffer_size must not be greater than %d', [High(LongInt)]);
  if FHasBuffer then
  begin
    { there is already a buffer }
    if FBufferUsed <> 0 then
      if FlushCharacterBuffer < 0 then
      begin
        E := FError;
        FError := nil;
        raise E;
      end;
  end;
  { the new buffer; this also turns buffering on }
  FBuffer := '';
  SetLength(FBuffer, V);
  FHasBuffer := True;
  FBufferSize := V;
end;

procedure TExpatParser.SetBufferSizeValue(V: Int64);
begin
  SetBufferSize(V);
end;

procedure TExpatParser.SetNamespacePrefixes(V: Boolean);
begin
  FNsPrefixes := V;
  { names then come with their prefix as a third part }
  XML_SetReturnNSTriplet(FItself, Ord(FNsPrefixes));
end;

function TExpatParser.GetErrorCode: Integer;
begin
  Result := XML_GetErrorCode(FItself);
end;

function TExpatParser.GetErrorLineNumber: Int64;
begin
  Result := XML_GetCurrentLineNumber(FItself);
end;

function TExpatParser.GetErrorColumnNumber: Int64;
begin
  Result := XML_GetCurrentColumnNumber(FItself);
end;

function TExpatParser.GetErrorByteIndex: Int64;
begin
  Result := XML_GetCurrentByteIndex(FItself);
end;

function TExpatParser.GetCurrentLineNumber: Int64;
begin
  Result := XML_GetCurrentLineNumber(FItself);
end;

function TExpatParser.GetCurrentColumnNumber: Int64;
begin
  Result := XML_GetCurrentColumnNumber(FItself);
end;

function TExpatParser.GetCurrentByteIndex: Int64;
begin
  Result := XML_GetCurrentByteIndex(FItself);
end;

{ the typed handler properties }

function TExpatParser.GetStartElement: TStartElementHandler;
begin
  Result := TStartElementHandler(GetHandler(hkStartElement));
end;

procedure TExpatParser.SetStartElement(V: TStartElementHandler);
begin
  SetHandler(hkStartElement, TMethod(V));
end;

function TExpatParser.GetEndElement: TEndElementHandler;
begin
  Result := TEndElementHandler(GetHandler(hkEndElement));
end;

procedure TExpatParser.SetEndElement(V: TEndElementHandler);
begin
  SetHandler(hkEndElement, TMethod(V));
end;

function TExpatParser.GetPI: TProcessingInstructionHandler;
begin
  Result := TProcessingInstructionHandler(
    GetHandler(hkProcessingInstruction));
end;

procedure TExpatParser.SetPI(V: TProcessingInstructionHandler);
begin
  SetHandler(hkProcessingInstruction, TMethod(V));
end;

function TExpatParser.GetCharacterData: TCharacterDataHandler;
begin
  Result := TCharacterDataHandler(GetHandler(hkCharacterData));
end;

procedure TExpatParser.SetCharacterData(V: TCharacterDataHandler);
begin
  SetHandler(hkCharacterData, TMethod(V));
end;

function TExpatParser.GetUnparsedEntityDecl: TUnparsedEntityDeclHandler;
begin
  Result := TUnparsedEntityDeclHandler(GetHandler(hkUnparsedEntityDecl));
end;

procedure TExpatParser.SetUnparsedEntityDecl(
  V: TUnparsedEntityDeclHandler);
begin
  SetHandler(hkUnparsedEntityDecl, TMethod(V));
end;

function TExpatParser.GetNotationDecl: TNotationDeclHandler;
begin
  Result := TNotationDeclHandler(GetHandler(hkNotationDecl));
end;

procedure TExpatParser.SetNotationDecl(V: TNotationDeclHandler);
begin
  SetHandler(hkNotationDecl, TMethod(V));
end;

function TExpatParser.GetStartNamespaceDecl: TStartNamespaceDeclHandler;
begin
  Result := TStartNamespaceDeclHandler(GetHandler(hkStartNamespaceDecl));
end;

procedure TExpatParser.SetStartNamespaceDecl(
  V: TStartNamespaceDeclHandler);
begin
  SetHandler(hkStartNamespaceDecl, TMethod(V));
end;

function TExpatParser.GetEndNamespaceDecl: TEndNamespaceDeclHandler;
begin
  Result := TEndNamespaceDeclHandler(GetHandler(hkEndNamespaceDecl));
end;

procedure TExpatParser.SetEndNamespaceDecl(V: TEndNamespaceDeclHandler);
begin
  SetHandler(hkEndNamespaceDecl, TMethod(V));
end;

function TExpatParser.GetComment: TCommentHandler;
begin
  Result := TCommentHandler(GetHandler(hkComment));
end;

procedure TExpatParser.SetComment(V: TCommentHandler);
begin
  SetHandler(hkComment, TMethod(V));
end;

function TExpatParser.GetStartCdata: TSimpleHandler;
begin
  Result := TSimpleHandler(GetHandler(hkStartCdataSection));
end;

procedure TExpatParser.SetStartCdata(V: TSimpleHandler);
begin
  SetHandler(hkStartCdataSection, TMethod(V));
end;

function TExpatParser.GetEndCdata: TSimpleHandler;
begin
  Result := TSimpleHandler(GetHandler(hkEndCdataSection));
end;

procedure TExpatParser.SetEndCdata(V: TSimpleHandler);
begin
  SetHandler(hkEndCdataSection, TMethod(V));
end;

function TExpatParser.GetDefault: TDefaultHandler;
begin
  Result := TDefaultHandler(GetHandler(hkDefault));
end;

procedure TExpatParser.SetDefault(V: TDefaultHandler);
begin
  SetHandler(hkDefault, TMethod(V));
end;

function TExpatParser.GetDefaultExpand: TDefaultHandler;
begin
  Result := TDefaultHandler(GetHandler(hkDefaultHandlerExpand));
end;

procedure TExpatParser.SetDefaultExpand(V: TDefaultHandler);
begin
  SetHandler(hkDefaultHandlerExpand, TMethod(V));
end;

function TExpatParser.GetNotStandalone: TNotStandaloneHandler;
begin
  Result := TNotStandaloneHandler(GetHandler(hkNotStandalone));
end;

procedure TExpatParser.SetNotStandalone(V: TNotStandaloneHandler);
begin
  SetHandler(hkNotStandalone, TMethod(V));
end;

function TExpatParser.GetExternalEntityRef: TExternalEntityRefHandler;
begin
  Result := TExternalEntityRefHandler(GetHandler(hkExternalEntityRef));
end;

procedure TExpatParser.SetExternalEntityRef(V: TExternalEntityRefHandler);
begin
  SetHandler(hkExternalEntityRef, TMethod(V));
end;

function TExpatParser.GetStartDoctypeDecl: TStartDoctypeDeclHandler;
begin
  Result := TStartDoctypeDeclHandler(GetHandler(hkStartDoctypeDecl));
end;

procedure TExpatParser.SetStartDoctypeDecl(V: TStartDoctypeDeclHandler);
begin
  SetHandler(hkStartDoctypeDecl, TMethod(V));
end;

function TExpatParser.GetEndDoctypeDecl: TSimpleHandler;
begin
  Result := TSimpleHandler(GetHandler(hkEndDoctypeDecl));
end;

procedure TExpatParser.SetEndDoctypeDecl(V: TSimpleHandler);
begin
  SetHandler(hkEndDoctypeDecl, TMethod(V));
end;

function TExpatParser.GetEntityDecl: TEntityDeclHandler;
begin
  Result := TEntityDeclHandler(GetHandler(hkEntityDecl));
end;

procedure TExpatParser.SetEntityDecl(V: TEntityDeclHandler);
begin
  SetHandler(hkEntityDecl, TMethod(V));
end;

function TExpatParser.GetXmlDecl: TXmlDeclHandler;
begin
  Result := TXmlDeclHandler(GetHandler(hkXmlDecl));
end;

procedure TExpatParser.SetXmlDecl(V: TXmlDeclHandler);
begin
  SetHandler(hkXmlDecl, TMethod(V));
end;

function TExpatParser.GetElementDecl: TElementDeclHandler;
begin
  Result := TElementDeclHandler(GetHandler(hkElementDecl));
end;

procedure TExpatParser.SetElementDecl(V: TElementDeclHandler);
begin
  SetHandler(hkElementDecl, TMethod(V));
end;

function TExpatParser.GetAttlistDecl: TAttlistDeclHandler;
begin
  Result := TAttlistDeclHandler(GetHandler(hkAttlistDecl));
end;

procedure TExpatParser.SetAttlistDecl(V: TAttlistDeclHandler);
begin
  SetHandler(hkAttlistDecl, TMethod(V));
end;

function TExpatParser.GetSkippedEntity: TSkippedEntityHandler;
begin
  Result := TSkippedEntityHandler(GetHandler(hkSkippedEntity));
end;

procedure TExpatParser.SetSkippedEntity(V: TSkippedEntityHandler);
begin
  SetHandler(hkSkippedEntity, TMethod(V));
end;

{ ---- the module ---- }

function ParserCreate(const Encoding: string; HasEncoding: Boolean;
  const NamespaceSeparator: string): TExpatParser;
begin
  { NamespaceSeparator '' stands for None }
  Result := TExpatParser.CreateParser(Encoding, HasEncoding,
    NamespaceSeparator, NamespaceSeparator <> '');
end;

function ParserCreate: TExpatParser;
begin
  Result := TExpatParser.CreateParser('', False, '', False);
end;

function ParserCreate(const Encoding: string): TExpatParser;
begin
  Result := TExpatParser.CreateParser(Encoding, True, '', False);
end;

function ErrorString(Code: Integer): TXmlStr;
begin
  { the texts are in the library too }
  LoadLib;
  Result := Conv(XML_ErrorString(Code));
end;

function EXPAT_VERSION: string;
begin
  LoadLib;
  Result := string(XML_ExpatVersion());
end;

procedure VersionInfo(out Major, Minor, Micro: Integer);
var
  V: TXmlExpatVersion;
begin
  { it need not be loaded yet }
  LoadLib;
  V := XML_ExpatVersionInfo();
  Major := V.Major;
  Minor := V.Minor;
  Micro := V.Micro;
end;

function Features: TExpatFeatureArray;
var
  F: PXmlFeature;
begin
  LoadLib;
  Result := nil;
  F := XML_GetFeatureList();
  if F = nil then
    Exit;
  { XML_FEATURE_END is 0 }
  { the list has no length, only an end }
  while F^.Feature <> 0 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Name := string(F^.Name);
    Result[High(Result)].Value := F^.Value;
    Inc(F);
  end;
end;

const
  ERROR_NAMES: array[1..43] of string = ('XML_ERROR_NO_MEMORY',
    'XML_ERROR_SYNTAX', 'XML_ERROR_NO_ELEMENTS', 'XML_ERROR_INVALID_TOKEN',
    'XML_ERROR_UNCLOSED_TOKEN', 'XML_ERROR_PARTIAL_CHAR',
    'XML_ERROR_TAG_MISMATCH', 'XML_ERROR_DUPLICATE_ATTRIBUTE',
    'XML_ERROR_JUNK_AFTER_DOC_ELEMENT', 'XML_ERROR_PARAM_ENTITY_REF',
    'XML_ERROR_UNDEFINED_ENTITY', 'XML_ERROR_RECURSIVE_ENTITY_REF',
    'XML_ERROR_ASYNC_ENTITY', 'XML_ERROR_BAD_CHAR_REF',
    'XML_ERROR_BINARY_ENTITY_REF',
    'XML_ERROR_ATTRIBUTE_EXTERNAL_ENTITY_REF', 'XML_ERROR_MISPLACED_XML_PI',
    'XML_ERROR_UNKNOWN_ENCODING', 'XML_ERROR_INCORRECT_ENCODING',
    'XML_ERROR_UNCLOSED_CDATA_SECTION', 'XML_ERROR_EXTERNAL_ENTITY_HANDLING',
    'XML_ERROR_NOT_STANDALONE', 'XML_ERROR_UNEXPECTED_STATE',
    'XML_ERROR_ENTITY_DECLARED_IN_PE', 'XML_ERROR_FEATURE_REQUIRES_XML_DTD',
    'XML_ERROR_CANT_CHANGE_FEATURE_ONCE_PARSING', 'XML_ERROR_UNBOUND_PREFIX',
    'XML_ERROR_UNDECLARING_PREFIX', 'XML_ERROR_INCOMPLETE_PE',
    'XML_ERROR_XML_DECL', 'XML_ERROR_TEXT_DECL', 'XML_ERROR_PUBLICID',
    'XML_ERROR_SUSPENDED', 'XML_ERROR_NOT_SUSPENDED', 'XML_ERROR_ABORTED',
    'XML_ERROR_FINISHED', 'XML_ERROR_SUSPEND_PE',
    'XML_ERROR_RESERVED_PREFIX_XML', 'XML_ERROR_RESERVED_PREFIX_XMLNS',
    'XML_ERROR_RESERVED_NAMESPACE_URI', 'XML_ERROR_INVALID_ARGUMENT',
    'XML_ERROR_NO_BUFFER', 'XML_ERROR_AMPLIFICATION_LIMIT_BREACH');
  { pyexpat's copy of the messages, for a libexpat that has none }
  ERROR_DESCRIPTIONS: array[1..43] of string = ('out of memory',
    'syntax error', 'no element found', 'not well-formed (invalid token)',
    'unclosed token', 'partial character', 'mismatched tag',
    'duplicate attribute', 'junk after document element',
    'illegal parameter entity reference', 'undefined entity',
    'recursive entity reference', 'asynchronous entity',
    'reference to invalid character number', 'reference to binary entity',
    'reference to external entity in attribute',
    'XML or text declaration not at start of entity', 'unknown encoding',
    'encoding specified in XML declaration is incorrect',
    'unclosed CDATA section', 'error in processing external entity reference',
    'document is not standalone',
    'unexpected parser state - please send a bug report',
    'entity declared in parameter entity',
    'requested feature requires XML_DTD support in Expat',
    'cannot change setting once parsing has begun', 'unbound prefix',
    'must not undeclare prefix', 'incomplete markup in parameter entity',
    'XML declaration not well-formed', 'text declaration not well-formed',
    'illegal character(s) in public id', 'parser suspended',
    'parser not suspended', 'parsing aborted', 'parsing finished',
    'cannot suspend in external parameter entity',
    'reserved prefix (xml) must not be undeclared or bound to another ' +
    'namespace name',
    'reserved prefix (xmlns) must not be declared or undeclared',
    'prefix must not be bound to one of the reserved namespace names',
    'invalid argument',
    'a successful prior call to function XML_GetBuffer is required',
    'limit on input amplification factor (from DTD and entities) breached');

{ add_error: the message of a code }
function ErrorMessageOfCode(Code: Integer): string;
var
  P: PChar;
begin
  LoadLib;
  { there is no error with this number }
  if (Code < Low(ERROR_NAMES)) or (Code > High(ERROR_NAMES)) then
    raise EPyKeyError.Create(IntToStr(Code));
  P := XML_ErrorString(Code);
  if P = nil then
    Result := ERROR_DESCRIPTIONS[Code]
  else
    Result := string(P);
end;

function ErrorCodeOfMessage(const Msg: string): Integer;
var
  I: Integer;
begin
  for I := Low(ERROR_NAMES) to High(ERROR_NAMES) do
    { try each message, as there are only a few }
    if ErrorMessageOfCode(I) = Msg then
      Exit(I);
  raise EPyKeyError.Create('''' + Msg + '''');
end;

function ErrorNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ERROR_NAMES));
  for I := Low(ERROR_NAMES) to High(ERROR_NAMES) do
    Result[I - Low(ERROR_NAMES)] := ERROR_NAMES[I];
end;

end.
