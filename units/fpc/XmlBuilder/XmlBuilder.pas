unit XmlBuilder;

{ XmlBuilder - Free Pascal port of Python's xml.dom.xmlbuilder, the "load"
  part of DOM Level 3.

  Translated from Lib/xml/dom/xmlbuilder.py (CPython 3.12.13) in source
  order over the units Minidom and UrlRequest: DOMBuilder with its features
  and its parse methods, DOMEntityResolver, DOMInputSource and the
  functions of DOMImplementationLS. Options, DOMBuilderFilter and
  DocumentLS are in the unit Minidom.

  A program that uses this unit also lets the readers of xml.sax open URLs:
  it sets Sax.UrlOpenHook to urlopen.

  Adaptations:
  - The functions of DOMImplementationLS, which Python mixes into the
    DOMImplementation of minidom, are functions here.
  - A feature is a Boolean. getFeature('filter') is None in Python, and
    False here. The names of Python's own attributes of every object, such
    as __class__, are no features.
  - A DOMBuilder does not own its filter, resolver and error handler. An
    input source frees the stream that a resolver opened, and no other.
    Who calls Parse or ParseURI owns the document.
  - The opener is made again for each resolver, and freed with it. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, Expat, Minidom, UrlRequest;

const
  ACTION_REPLACE = 1;
  ACTION_APPEND_AS_CHILDREN = 2;
  ACTION_INSERT_AFTER = 3;
  ACTION_INSERT_BEFORE = 4;

  MODE_SYNCHRONOUS = 1;
  MODE_ASYNCHRONOUS = 2;

type
  TDOMInputSource = class
  private
    FOwnsByteStream: Boolean;
  public
    ByteStream: TBinaryIOBase;
    CharacterStream: TTextIOBase;
    StringData, Encoding, PublicId, SystemId, BaseURI: TXmlStr;
    destructor Destroy; override;
  end;

  TDOMEntityResolver = class
  private
    FOpener: TOpenerDirector;
  protected
    function CreateOpener: TOpenerDirector; virtual;
  public
    destructor Destroy; override;
    { the caller owns the source }
    function ResolveEntity(const PublicId: TXmlStr; const SystemId: string):
      TDOMInputSource; virtual;
  end;

  TDOMBuilder = class
  private
    FOptions: TBuilderOptions;
    function OptionOf(const AName: string): PBoolean;
  public
    { nil is None }
    EntityResolver: TDOMEntityResolver;
    ErrorHandler: TObject;
    Filter: TDOMBuilderFilter;
    constructor Create;
    procedure SetFeature(const Name: string; State: Boolean);
    function SupportsFeature(const Name: string): Boolean;
    function CanSetFeature(const Name: string; State: Boolean): Boolean;
    function GetFeature(const Name: string): Boolean;
    function ParseURI(const Uri: string): TDocument;
    function Parse(Input: TDOMInputSource): TDocument;
    { always raises, for Python has not written it }
    procedure ParseWithContext(Input: TDOMInputSource; CNode: TDomNode;
      Action: Integer);
  end;

{ ---- DOMImplementationLS }

{ SchemaType must be None }
function CreateDOMBuilder(Mode: Integer; const SchemaType: TXmlStr):
  TDOMBuilder;
procedure CreateDOMWriter;
function CreateDOMInputSource: TDOMInputSource;

implementation

uses
  StringX, PyStr, Email, OsPath, UrlParser, Sax;

const
  { _settings: a feature and its state, then the options that it sets; 1 is
    True. What is not here cannot be set. }
  Settings: array[0..24] of string = (
    'namespace_declarations=0 namespace_declarations=0',
    'namespace_declarations=1 namespace_declarations=1',
    'validation=0 validation=0',
    'external_general_entities=0 external_general_entities=0',
    'external_general_entities=1 external_general_entities=1',
    'external_parameter_entities=0 external_parameter_entities=0',
    'external_parameter_entities=1 external_parameter_entities=1',
    'validate_if_schema=0 validate_if_schema=0',
    'create_entity_ref_nodes=0 create_entity_ref_nodes=0',
    'create_entity_ref_nodes=1 create_entity_ref_nodes=1',
    'entities=0 create_entity_ref_nodes=0 entities=0',
    'entities=1 entities=1',
    'whitespace_in_element_content=0 whitespace_in_element_content=0',
    'whitespace_in_element_content=1 whitespace_in_element_content=1',
    'cdata_sections=0 cdata_sections=0',
    'cdata_sections=1 cdata_sections=1',
    'comments=0 comments=0',
    'comments=1 comments=1',
    'charset_overrides_xml_encoding=0 charset_overrides_xml_encoding=0',
    'charset_overrides_xml_encoding=1 charset_overrides_xml_encoding=1',
    'infoset=0',
    'infoset=1 namespace_declarations=0 validate_if_schema=0 ' +
      'create_entity_ref_nodes=0 entities=0 cdata_sections=0 ' +
      'datatype_normalization=1 whitespace_in_element_content=1 ' +
      'comments=1 charset_overrides_xml_encoding=1',
    'supported_mediatypes_only=0 supported_mediatypes_only=0',
    'namespaces=0 namespaces=0',
    'namespaces=1 namespaces=1');

function NameXForm(const Name: string): string;
begin
  Result := SysUtils.StringReplace(PyStr.Lower(Name), '-', '_',
    [rfReplaceAll]);
end;

{ the words of the setting; nil for a KeyError }
function FindSetting(const Name: string; State: Boolean): TStringArray;
var
  Key: string;
  I: Integer;
begin
  Key := NameXForm(Name) + '=' + Chr(Ord('0') + Ord(State));
  for I := 0 to High(Settings) do
  begin
    Result := PyStr.Split(Settings[I]);
    if (Length(Result) > 0) and (Result[0] = Key) then
      Exit;
  end;
  Result := nil;
end;

{ ---- DOMBuilder }

constructor TDOMBuilder.Create;
begin
  inherited Create;
  FOptions := Minidom.DefaultBuilderOptions;
end;

{ the option with this name; nil without one }
function TDOMBuilder.OptionOf(const AName: string): PBoolean;
begin
  Result := nil;
  case AName of
    'namespaces': Result := @FOptions.Namespaces;
    'namespace_declarations': Result := @FOptions.NamespaceDeclarations;
    'validation': Result := @FOptions.Validation;
    'external_parameter_entities':
      Result := @FOptions.ExternalParameterEntities;
    'external_general_entities':
      Result := @FOptions.ExternalGeneralEntities;
    'external_dtd_subset': Result := @FOptions.ExternalDtdSubset;
    'validate_if_schema': Result := @FOptions.ValidateIfSchema;
    'validate': Result := @FOptions.Validate;
    'datatype_normalization': Result := @FOptions.DatatypeNormalization;
    'create_entity_ref_nodes': Result := @FOptions.CreateEntityRefNodes;
    'entities': Result := @FOptions.Entities;
    'whitespace_in_element_content':
      Result := @FOptions.WhitespaceInElementContent;
    'cdata_sections': Result := @FOptions.CdataSections;
    'comments': Result := @FOptions.Comments;
    'charset_overrides_xml_encoding':
      Result := @FOptions.CharsetOverridesXmlEncoding;
    'infoset': Result := @FOptions.Infoset;
    'supported_mediatypes_only':
      Result := @FOptions.SupportedMediatypesOnly;
  end;
end;

procedure TDOMBuilder.SetFeature(const Name: string; State: Boolean);
var
  Words: TStringArray;
  I, P: Integer;
begin
  if not SupportsFeature(Name) then
    raise ENotFoundErr.Create('unknown feature: ' +
      StringX.PythonReprStr(Name));
  Words := FindSetting(Name, State);
  if Words = nil then
    raise ENotSupportedErr.Create('unsupported feature: ' +
      StringX.PythonReprStr(Name));
  { 'option=0' or 'option=1' }
  for I := 1 to High(Words) do
  begin
    P := Length(Words[I]) - 1;
    OptionOf(System.Copy(Words[I], 1, P - 1))^ := Words[I][P + 1] = '1';
  end;
end;

function TDOMBuilder.SupportsFeature(const Name: string): Boolean;
var
  Key: string;
begin
  Key := NameXForm(Name);
  { the filter is an attribute of the Options too }
  Result := (OptionOf(Key) <> nil) or (Key = 'filter');
end;

function TDOMBuilder.CanSetFeature(const Name: string; State: Boolean):
  Boolean;
begin
  Result := FindSetting(Name, State) <> nil;
end;

function TDOMBuilder.GetFeature(const Name: string): Boolean;
begin
  if not SupportsFeature(Name) then
    raise ENotFoundErr.Create('feature ' + StringX.PythonReprStr(Name) +
      ' not known');
  { setting infoset does not change the option infoset, as in Python }
  Result := (NameXForm(Name) <> 'filter') and OptionOf(NameXForm(Name))^;
end;

function TDOMBuilder.ParseURI(const Uri: string): TDocument;
var
  Input: TDOMInputSource;
  Resolver: TDOMEntityResolver;
begin
  if EntityResolver <> nil then
    Input := EntityResolver.ResolveEntity(Minidom.XNone, Uri)
  else
  begin
    Resolver := TDOMEntityResolver.Create;
    try
      Input := Resolver.ResolveEntity(Minidom.XNone, Uri);
    finally
      Resolver.Free;
    end;
  end;
  try
    Result := Parse(Input);
  finally
    Input.Free;
  end;
end;

function TDOMBuilder.Parse(Input: TDOMInputSource): TDocument;
var
  Options: TBuilderOptions;
  Fp, Opened: TBinaryIOBase;
  Stream: TIOStream;
  Builder: TExpatBuilder;
begin
  Options := FOptions;
  Options.Filter := Filter;
  if Input = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''byteStream''');
  Fp := Input.ByteStream;
  Opened := nil;
  Stream := nil;
  Builder := nil;
  try
    if (Fp = nil) and (Input.SystemId.S <> '') then
    begin
      Opened := UrlRequest.UrlOpen(Input.SystemId.S);
      Fp := Opened;
    end;
    { _parse_bytestream }
    Builder := TExpatBuilder.Create(Options);
    if Fp = nil then
      raise EPyAttributeError.Create(
        '''NoneType'' object has no attribute ''read''');
    Stream := TIOStream.Create(Fp);
    Result := Builder.ParseFile(Stream);
  finally
    Builder.Free;
    Stream.Free;
    Opened.Free;
  end;
end;

procedure TDOMBuilder.ParseWithContext(Input: TDOMInputSource;
  CNode: TDomNode; Action: Integer);
begin
  if (Action < ACTION_REPLACE) or (Action > ACTION_INSERT_BEFORE) then
    raise EPyValueError.Create('not a legal action');
  raise EPyNotImplementedError.Create('Haven''t written this yet...');
end;

{ ---- DOMEntityResolver }

destructor TDOMEntityResolver.Destroy;
begin
  FOpener.Free;
  inherited Destroy;
end;

function TDOMEntityResolver.CreateOpener: TOpenerDirector;
begin
  Result := UrlRequest.BuildOpener;
end;

{ _guess_media_encoding }
function GuessMediaEncoding(Response: TUrlResponse): TXmlStr;
var
  Info: TMessage;
  Charset: TOptParam;
  ContentType: string;
begin
  Result := Minidom.XNone;
  if not Response.Info.TryGet('Content-Type', ContentType) then
    Exit;
  { get_param of email.message }
  Info := TMessage.Create;
  try
    Info.SetItem('Content-Type', ContentType);
    Charset := Info.GetParam('charset');
  finally
    Info.Free;
  end;
  if not Charset.Has then
    Exit;
  if Charset.V.IsTuple then
    raise EPyAttributeError.Create(
      '''tuple'' object has no attribute ''lower''');
  Result := Minidom.XStr(PyStr.Lower(Charset.V.Value));
end;

function TDOMEntityResolver.ResolveEntity(const PublicId: TXmlStr;
  const SystemId: string): TDOMInputSource;
var
  Parts: TParseResult;
  Response: TUrlResponse;
  Lib: TPathLib;
begin
  Result := TDOMInputSource.Create;
  try
    Result.PublicId := PublicId;
    Result.SystemId := Minidom.XStr(SystemId);
    if FOpener = nil then
      FOpener := CreateOpener;
    Response := FOpener.Open(SystemId);
    Result.ByteStream := Response;
    Result.FOwnsByteStream := True;
    { the encoding, if the transport has it }
    Result.Encoding := GuessMediaEncoding(Response);
    { the place that relative addresses are meant from }
    Parts := UrlParser.UrlParse(SystemId);
    if (Parts.Path <> '') and (Parts.Path[Length(Parts.Path)] <> '/') then
    begin
      Lib := OsPath.PosixPathLib;
      try
        Parts.Path := Lib.DirName(Parts.Path) + '/';
      finally
        Lib.Free;
      end;
      Result.BaseURI := Minidom.XStr(UrlParser.UrlUnparse(Parts));
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ ---- DOMInputSource }

destructor TDOMInputSource.Destroy;
begin
  if FOwnsByteStream then
    ByteStream.Free;
  inherited Destroy;
end;

{ ---- DOMImplementationLS }

function CreateDOMBuilder(Mode: Integer; const SchemaType: TXmlStr):
  TDOMBuilder;
begin
  if SchemaType.Has then
    raise ENotSupportedErr.Create('schemaType not yet supported');
  case Mode of
    MODE_SYNCHRONOUS: Result := TDOMBuilder.Create;
    MODE_ASYNCHRONOUS:
      raise ENotSupportedErr.Create(
        'asynchronous builders are not supported');
  else
    raise EPyValueError.Create('unknown value for mode');
  end;
end;

procedure CreateDOMWriter;
begin
  raise EPyNotImplementedError.Create(
    'the writer interface hasn''t been written yet!');
end;

function CreateDOMInputSource: TDOMInputSource;
begin
  Result := TDOMInputSource.Create;
end;

{ for prepare_input_source of xml.sax.saxutils }
function OpenUrl(const Url: string): TBinaryIOBase;
begin
  Result := UrlRequest.UrlOpen(Url);
end;

initialization
  Sax.UrlOpenHook := @OpenUrl;
end.
