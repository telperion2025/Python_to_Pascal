program test_Sax;

{ Console test runner for Sax. The steps and their answers are those of
  real CPython 3.12 (src/sax_goldens.py): the handlers of a reader record
  their calls as Python would print them. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, StringX, TestKit,
  ServerKit, Expat, Sax;

{$I sax_goldens.inc}

type
  TLog = class
  public
    Lines: TStringList;
    LastChars: string;
    LastIsChars: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Add(const Line: string);
    procedure Chars(const Mark, Content: string);
    function Take: string;
  end;

  TContent = class(TContentHandler)
  public
    Mark: string;
    procedure Rec(const S: string);
    procedure Special(const Name: string);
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

  TDTD = class(TDTDHandler)
  public
    procedure NotationDecl(const Name, PublicId, SystemId: TXmlStr);
      override;
    procedure UnparsedEntityDecl(const Name, PublicId, SystemId,
      NData: TXmlStr); override;
  end;

  TResolver = class(TEntityResolver)
  public
    function ResolveEntity(const PublicId, SystemId: TXmlStr):
      TInputSource; override;
  end;

  TErrors = class(TErrorHandler)
  public
    Keep: Boolean;
    procedure FatalError(E: ESAXParseException); override;
    procedure Error(E: ESAXParseException); override;
  end;

  TLexical = class(TLexicalHandler)
  public
    procedure Comment(const Content: string); override;
    procedure StartDTD(const Name, PublicId, SystemId: TXmlStr); override;
    procedure EndDTD; override;
    procedure StartCDATA; override;
    procedure EndCDATA; override;
  end;

  TLoc = class(TLocator)
  public
    SysId, PubId: TXmlStr;
    Line, Col: TOptInt;
    function GetColumnNumber: TOptInt; override;
    function GetLineNumber: TOptInt; override;
    function GetPublicId: TXmlStr; override;
    function GetSystemId: TXmlStr; override;
  end;

var
  Log: TLog;
  { what a step leaves behind: handlers, streams and sources }
  Garbage: TObjectList;
  Texts: TStringList;
  P: TSaxExpatParser;
  Content: TContent;
  Errors: TErrors;
  Lexical: TLexical;
  Gen: TXMLGenerator;
  GenOut: TIOBase;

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

function RI(const V: TOptInt): string;
begin
  if V.Has then
    Result := IntToStr(V.Value)
  else
    Result := 'None';
end;

function Opt(const S: string): TXmlStr;
begin
  if S = '-' then
    Result := XmlStrNone
  else
    Result := XmlStrOf(S);
end;

function Keep(O: TObject): TObject;
begin
  Garbage.Add(O);
  Result := O;
end;

function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := Copy(E.ClassName, 8, MaxInt)
  else
    Result := E.ClassName;
end;

function ErrorText(E: Exception): string;
var
  X: Exception;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
  if (E is ESAXException) and (ESAXException(E).GetException <> nil) then
  begin
    X := ESAXException(E).GetException;
    Result := Result + ' [' + PyNameOf(X);
    if X is EExpatError then
      Result := Result + ' code=' + IntToStr(EExpatError(X).Code);
    Result := Result + ']';
  end;
end;

function NameRepr(const N: TSaxName): string;
begin
  Result := SaxNameRepr(N);
end;

function ItemsRepr(A: TAttributesImpl): string;
var
  Names, Values: TStringArray;
  I: Integer;
begin
  Names := A.GetNames;
  Values := A.Values;
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(Names[I]) + ', ' + R(Values[I]) + ')';
  end;
  Result := '[' + Result + ']';
end;

function ItemsNSRepr(A: TAttributesNSImpl): string;
var
  Names: TSaxNameArray;
  Values: TStringArray;
  I: Integer;
begin
  Names := A.GetNames;
  Values := A.Values;
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + NameRepr(Names[I]) + ', ' + R(Values[I]) + ')';
  end;
  Result := '[' + Result + ']';
end;

function NamesRepr(const Names: TSaxNameArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + NameRepr(Names[I]);
  end;
  Result := '[' + Result + ']';
end;

{ TLog }

constructor TLog.Create;
begin
  inherited Create;
  Lines := TStringList.Create;
end;

destructor TLog.Destroy;
begin
  Lines.Free;
  inherited Destroy;
end;

procedure TLog.Add(const Line: string);
begin
  Lines.Add(Line);
  LastIsChars := False;
end;

procedure TLog.Chars(const Mark, Content: string);
begin
  { consecutive characters() calls are one; Python joins only the lines
    that begin with characters( }
  if (Mark = '') and LastIsChars and (Lines.Count > 0) then
  begin
    LastChars := LastChars + Content;
    Lines[Lines.Count - 1] := 'characters(' + R(LastChars) + ')';
    Exit;
  end;
  Lines.Add(Mark + 'characters(' + R(Content) + ')');
  LastIsChars := Mark = '';
  LastChars := Content;
end;

function TLog.Take: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Lines.Count - 1 do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
  Lines.Clear;
  LastIsChars := False;
end;

{ TContent }

procedure TContent.Rec(const S: string);
begin
  Log.Add(Mark + S);
end;

procedure TContent.Special(const Name: string);
var
  C: TContent;
  V: RawByteString;
begin
  if Name = 'boom' then
    raise EPyValueError.Create('boom');
  if (Name = 'swap') and (P <> nil) then
  begin
    C := TContent(Keep(TContent.Create));
    C.Mark := '2:';
    P.SetContentHandler(C);
  end;
  if Name = 'where' then
    Rec('locator line=' + RI(FLocator.GetLineNumber) + ' col=' +
      RI(FLocator.GetColumnNumber));
  if (Name = 'xmlstring') and (P <> nil) then
    try
      V := P.GetPropertyString(property_xml_string);
      if V = #0 then ;
      Rec('xml-string bytes');
    except
      on E: Exception do
        Rec(ErrorText(E));
    end;
  if (Name = 'setfeature') and (P <> nil) then
    try
      P.SetFeature(feature_namespaces, True);
    except
      on E: Exception do
        Rec(ErrorText(E));
    end;
  if (Name = 'lexoff') and (P <> nil) then
    P.SetProperty(property_lexical_handler, nil);
end;

procedure TContent.SetDocumentLocator(ALocator: TLocator);
begin
  inherited SetDocumentLocator(ALocator);
  Rec('setDocumentLocator');
end;

procedure TContent.StartDocument;
begin
  Rec('startDocument');
end;

procedure TContent.EndDocument;
begin
  Rec('endDocument');
end;

procedure TContent.StartPrefixMapping(const Prefix, Uri: TXmlStr);
begin
  Rec('startPrefixMapping(' + RX(Prefix) + ', ' + RX(Uri) + ')');
end;

procedure TContent.EndPrefixMapping(const Prefix: TXmlStr);
begin
  Rec('endPrefixMapping(' + RX(Prefix) + ')');
end;

procedure TContent.StartElement(const Name: string; Attrs: TAttributesImpl);
begin
  Rec('startElement(' + R(Name) + ', ' + ItemsRepr(Attrs) + ')');
  Special(Name);
end;

procedure TContent.EndElement(const Name: string);
begin
  Rec('endElement(' + R(Name) + ')');
end;

procedure TContent.StartElementNS(const Name: TSaxName;
  const QName: TXmlStr; Attrs: TAttributesNSImpl);
begin
  Rec('startElementNS(' + NameRepr(Name) + ', ' + RX(QName) + ', ' +
    ItemsNSRepr(Attrs) + ', ' + KitStrList(Attrs.GetQNames) + ')');
  Special(Name.Local);
end;

procedure TContent.EndElementNS(const Name: TSaxName; const QName: TXmlStr);
begin
  Rec('endElementNS(' + NameRepr(Name) + ', ' + RX(QName) + ')');
end;

procedure TContent.Characters(const Content: string);
begin
  Log.Chars(Mark, Content);
end;

procedure TContent.IgnorableWhitespace(const Whitespace: string);
begin
  Rec('ignorableWhitespace(' + R(Whitespace) + ')');
end;

procedure TContent.ProcessingInstruction(const Target, Data: string);
begin
  Rec('processingInstruction(' + R(Target) + ', ' + R(Data) + ')');
end;

procedure TContent.SkippedEntity(const Name: string);
begin
  Rec('skippedEntity(' + R(Name) + ')');
end;

{ the other handlers }

procedure TDTD.NotationDecl(const Name, PublicId, SystemId: TXmlStr);
begin
  Log.Add('notationDecl(' + RX(Name) + ', ' + RX(PublicId) + ', ' +
    RX(SystemId) + ')');
end;

procedure TDTD.UnparsedEntityDecl(const Name, PublicId, SystemId,
  NData: TXmlStr);
begin
  Log.Add('unparsedEntityDecl(' + RX(Name) + ', ' + RX(PublicId) + ', ' +
    RX(SystemId) + ', ' + RX(NData) + ')');
end;

function TResolver.ResolveEntity(const PublicId, SystemId: TXmlStr):
  TInputSource;
var
  Text: string;
  I: Integer;
begin
  Log.Add('resolveEntity(' + RX(PublicId) + ', ' + RX(SystemId) + ')');
  Result := TInputSource.Create;
  Result.SetSystemId(SystemId);
  Text := '';
  I := Texts.IndexOfName(SystemId.S);
  if I >= 0 then
    Text := Texts.ValueFromIndex[I];
  Result.SetCharacterStream(TStringIO(Keep(TStringIO.Create(Text))));
end;

procedure TErrors.FatalError(E: ESAXParseException);
begin
  Log.Add('fatalError(' + ErrorText(E) + ')');
  if not Keep then
    raise E;
end;

procedure TErrors.Error(E: ESAXParseException);
begin
  Log.Add('error(' + E.Message + ')');
  raise E;
end;

procedure TLexical.Comment(const Content: string);
begin
  Log.Add('comment(' + R(Content) + ')');
end;

procedure TLexical.StartDTD(const Name, PublicId, SystemId: TXmlStr);
begin
  Log.Add('startDTD(' + RX(Name) + ', ' + RX(PublicId) + ', ' +
    RX(SystemId) + ')');
end;

procedure TLexical.EndDTD;
begin
  Log.Add('endDTD');
end;

procedure TLexical.StartCDATA;
begin
  Log.Add('startCDATA');
end;

procedure TLexical.EndCDATA;
begin
  Log.Add('endCDATA');
end;

function TLoc.GetColumnNumber: TOptInt;
begin
  Result := Col;
end;

function TLoc.GetLineNumber: TOptInt;
begin
  Result := Line;
end;

function TLoc.GetPublicId: TXmlStr;
begin
  Result := PubId;
end;

function TLoc.GetSystemId: TXmlStr;
begin
  Result := SysId;
end;

function MakeLoc(const ASysId, APubId: TXmlStr; ALine, ACol: TOptInt):
  TLoc;
begin
  Result := TLoc.Create;
  Result.SysId := ASysId;
  Result.PubId := APubId;
  Result.Line := ALine;
  Result.Col := ACol;
end;

function Num(const S: string): TOptInt;
begin
  if S = '-' then
    Result := OptIntNone
  else
    Result := OptInt(StrToInt(S));
end;

{ ==== steps ==== }

procedure Drop;
begin
  FreeAndNil(Gen);
  FreeAndNil(GenOut);
  FreeAndNil(P);
  Garbage.Clear;
  Content := nil;
  Errors := nil;
  Lexical := nil;
end;

procedure InstallHandlers(Reader: TXMLReader);
begin
  Content := TContent(Keep(TContent.Create));
  Errors := TErrors(Keep(TErrors.Create));
  Lexical := TLexical(Keep(TLexical.Create));
  Reader.SetContentHandler(Content);
  Reader.SetDTDHandler(TDTD(Keep(TDTD.Create)));
  Reader.SetErrorHandler(Errors);
end;

type
  TAction = procedure;

var
  ActionSource: TInputSource;
  ActionName: string;
  ActionStream: TIOBase;

function Done(const Res: string): string;
begin
  Result := Log.Take;
  if Result <> '' then
    Result := Result + #10;
  Result := Result + Res;
end;

function FeatureName(const S: string): string;
begin
  if S = 'namespaces' then
    Result := feature_namespaces
  else if S = 'namespace_prefixes' then
    Result := feature_namespace_prefixes
  else if S = 'string_interning' then
    Result := feature_string_interning
  else if S = 'validation' then
    Result := feature_validation
  else if S = 'external_ges' then
    Result := feature_external_ges
  else if S = 'external_pes' then
    Result := feature_external_pes
  else
    Result := S;
end;

function PropertyName(const S: string): string;
begin
  if S = 'lexical_handler' then
    Result := property_lexical_handler
  else if S = 'declaration_handler' then
    Result := property_declaration_handler
  else if S = 'dom_node' then
    Result := property_dom_node
  else if S = 'xml_string' then
    Result := property_xml_string
  else if S = 'encoding' then
    Result := property_encoding
  else if S = 'interning_dict' then
    Result := property_interning_dict
  else
    Result := S;
end;

function MakeSource(const A: TStringArray; Binary: Boolean): TInputSource;
var
  Stream: TIOBase;
begin
  Result := TInputSource(Keep(TInputSource.Create));
  Result.SetSystemId(Opt(KitArg(A, 1, '-')));
  if Binary then
  begin
    Stream := TBytesIO(Keep(TBytesIO.Create(BytesOf(KitArg(A, 0)))));
    Result.SetByteStream(TBytesIO(Stream));
  end
  else
  begin
    Stream := TStringIO(Keep(TStringIO.Create(KitArg(A, 0))));
    Result.SetCharacterStream(TStringIO(Stream));
  end;
  Result.SetPublicId(Opt(KitArg(A, 2, '-')));
  if KitArg(A, 3, '-') <> '-' then
    Result.SetEncoding(KitArg(A, 3));
end;

function ParseSource(Source: TInputSource): string;
begin
  try
    P.Parse(Source);
    Result := Done('ok');
  except
    on E: Exception do
      Result := Done(ErrorText(E));
  end;
end;

function DoNew(const A: TStringArray): string;
var
  BufSize: string;
begin
  Drop;
  BufSize := KitArg(A, 1, '-');
  if BufSize = '-' then
    P := CreateParser(KitArg(A, 0, '0') = '1')
  else
    P := CreateParser(KitArg(A, 0, '0') = '1', StrToInt(BufSize));
  InstallHandlers(P);
  Log.Take;
  Result := '';
end;

function DoFeature(const A: TStringArray): string;
begin
  Result := '';
  if Length(A) < 2 then
    Result := KitBool(P.GetFeature(FeatureName(A[0])))
  else
    P.SetFeature(FeatureName(A[0]), A[1] = '1');
end;

function DoProp(const A: TStringArray): string;
var
  V: TObject;
begin
  Result := '';
  if Length(A) < 2 then
  begin
    V := P.GetProperty(PropertyName(A[0]));
    if V = nil then
      Result := 'None'
    else if V = TObject(Lexical) then
      Result := 'lexical'
    else
      Result := 'dict';
  end
  else
  begin
    if A[1] = 'lexical' then
      V := Lexical
    else if A[1] = 'dict' then
      V := Keep(TObject.Create)
    else
      V := nil;
    P.SetProperty(PropertyName(A[0]), V);
  end;
end;

function LocText(const Line, Col: TOptInt; const SysId, PubId: TXmlStr):
  string;
begin
  Result := 'line=' + RI(Line) + ' col=' + RI(Col) + ' sysid=' + RX(SysId) +
    ' pubid=' + RX(PubId);
end;

procedure WriteFileBytes(const Name, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

function DoParseString(const A: TStringArray): string;
var
  H: TContent;
  E: TErrors;
begin
  H := TContent(Keep(TContent.Create));
  E := TErrors(Keep(TErrors.Create));
  E.Keep := KitArg(A, 1, '0') = '1';
  try
    ParseString(KitArg(A, 0), H, E);
    Result := Done('ok');
  except
    on X: Exception do
      Result := Done(ErrorText(X));
  end;
end;

function DoParseStringBytes(const A: TStringArray): string;
var
  H: TContent;
begin
  H := TContent(Keep(TContent.Create));
  try
    ParseStringBytes(KitArg(A, 0), H);
    Result := Done('ok');
  except
    on X: Exception do
      Result := Done(ErrorText(X));
  end;
end;

function DoSaxParse(const A: TStringArray): string;
var
  H: TContent;
begin
  H := TContent(Keep(TContent.Create));
  try
    Sax.Parse(A[0], H);
    Result := Done('ok');
  except
    on X: Exception do
      Result := Done(ErrorText(X));
  end;
end;

function DoMake(const A: TStringArray): string;
var
  Reader: TXMLReader;
begin
  Reader := MakeParser(A);
  try
    Result := Reader.ClassName;
    if Result = 'TSaxExpatParser' then
      Result := 'ExpatParser';
  finally
    Reader.Free;
  end;
end;

function DoFilter(const A: TStringArray): string;
var
  Parent: TXMLReader;
  F: TXMLFilterBase;
  H: TContent;
  Src: TInputSource;
begin
  Parent := MakeParser;
  F := TXMLFilterBase.Create(Parent);
  try
    Parent.SetFeature(feature_namespaces, KitArg(A, 1, '0') = '1');
    H := TContent(Keep(TContent.Create));
    H.Mark := 'f:';
    F.SetContentHandler(H);
    F.SetErrorHandler(TErrors(Keep(TErrors.Create)));
    F.SetDTDHandler(TDTD(Keep(TDTD.Create)));
    Src := TInputSource(Keep(TInputSource.Create));
    Src.SetCharacterStream(TStringIO(Keep(TStringIO.Create(A[0]))));
    try
      F.Parse(Src);
      Result := Done('ok');
    except
      on X: Exception do
        Result := Done(ErrorText(X));
    end;
    Result := Result + ' parent=' + KitBool(F.GetParent = Parent) + ' ns=' +
      KitBool(F.GetFeature(feature_namespaces));
  finally
    F.Free;
    Parent.Free;
  end;
end;

function DoReader(const A: TStringArray): string;
var
  Reader: TXMLReader;
  Method: string;
begin
  if A[0] = 'XMLReader' then
    Reader := TXMLReader.Create
  else
    Reader := TIncrementalParser.Create;
  try
    Method := A[1];
    Result := 'None';
    if Method = 'setLocale' then
      Reader.SetLocale(A[2])
    else if Method = 'getFeature' then
      Result := KitBool(Reader.GetFeature(A[2]))
    else if Method = 'setFeature' then
      Reader.SetFeature(A[2], A[3] = '1')
    else if Method = 'getProperty' then
      Reader.GetProperty(A[2])
    else if Method = 'setProperty' then
      Reader.SetProperty(A[2], nil)
    else if Method = 'parse' then
      Reader.Parse(MakeSource([A[2]], False))
    else if Method = 'feed' then
      TIncrementalParser(Reader).Feed(A[2])
    else if Method = 'close' then
      TIncrementalParser(Reader).Close
    else if Method = 'reset' then
      TIncrementalParser(Reader).Reset
    else if Method = 'getContentHandler' then
      Result := Copy(Reader.GetContentHandler.ClassName, 2, MaxInt);
  finally
    Reader.Free;
  end;
end;

function DoHandlers: string;
var
  C: TContentHandler;
  E: TErrorHandler;
  Ent: TEntityResolver;
  Src: TInputSource;
  Loc: TLoc;
  Exc: ESAXParseException;
  M: Integer;
begin
  C := TContentHandler.Create;
  E := TErrorHandler.Create;
  Ent := TEntityResolver.Create;
  Loc := MakeLoc(XmlStrOf('s'), XmlStrNone, OptInt(1), OptInt(2));
  try
    if C.Locator = nil then
      Result := 'locator=None'
    else
      Result := 'locator=?';
    for M := 0 to 1 do
    begin
      Exc := ESAXParseException.Create('m', nil, Loc);
      try
        if M = 0 then
          E.Error(Exc)
        else
          E.FatalError(Exc);
        Exc.Free;
      except
        on X: ESAXParseException do
          if M = 0 then
            Result := Result + #10'error raises ' + X.Message
          else
            Result := Result + #10'fatalError raises ' + X.Message;
      end;
    end;
    Src := Ent.ResolveEntity(XmlStrOf('p'), XmlStrOf('s'));
    Result := Result + #10'resolveEntity=' + RX(Src.GetSystemId);
    Src.Free;
    Result := Result + #10'version=' + R(Sax.version);
    Result := Result + #10'features=' + KitStrList(all_features);
    Result := Result + #10'properties=' + KitStrList(all_properties);
    Result := Result + #10'expatreader=' + R(expatreader_version);
  finally
    Loc.Free;
    Ent.Free;
    E.Free;
    C.Free;
  end;
end;

function DoExc(const A: TStringArray): string;
var
  E: ESAXException;
  Base: string;
begin
  E := ESAXException.Create(KitArg(A, 0));
  try
    if E is EPyError then
      Base := 'Exception'
    else
      Base := '?';
    Result := R(E.GetMessage) + ' ';
    if E.GetException = nil then
      Result := Result + 'None'
    else
      Result := Result + '?';
    Result := Result + ' ' + E.Message + ' ' + Base;
  finally
    E.Free;
  end;
end;

function DoExcOf(const A: TStringArray): string;
var
  E: ESAXException;
begin
  if A[0] = 'SAXNotRecognizedException' then
    E := ESAXNotRecognizedException.Create(A[1])
  else if A[0] = 'SAXNotSupportedException' then
    E := ESAXNotSupportedException.Create(A[1])
  else if A[0] = 'SAXReaderNotAvailable' then
    E := ESAXReaderNotAvailable.Create(A[1])
  else
    E := ESAXException.Create(A[1]);
  try
    Result := E.PyName + ' ' + E.Message + ' isSAX=' +
      KitBool(E is ESAXException) + ' notsup=' +
      KitBool(E is ESAXNotSupportedException);
  finally
    E.Free;
  end;
end;

function DoPExc(const A: TStringArray): string;
var
  Loc: TLoc;
  E: ESAXParseException;
begin
  Loc := MakeLoc(Opt(A[1]), Opt(A[2]), Num(A[3]), Num(A[4]));
  try
    E := ESAXParseException.Create(A[0], nil, Loc);
    try
      Result := E.Message + ' | ' + R(E.GetMessage) + ' ' +
        RX(E.GetSystemId) + ' ' + RX(E.GetPublicId) + ' ' +
        RI(E.GetLineNumber) + ' ' + RI(E.GetColumnNumber);
    finally
      E.Free;
    end;
  finally
    Loc.Free;
  end;
end;

function DoLocator: string;
var
  Loc: TLocator;
begin
  Loc := TLocator.Create;
  try
    Result := RI(Loc.GetColumnNumber) + ' ' + RI(Loc.GetLineNumber) + ' ' +
      RX(Loc.GetPublicId) + ' ' + RX(Loc.GetSystemId);
  finally
    Loc.Free;
  end;
end;

function StreamRepr(O: TObject): string;
begin
  if O = nil then
    Result := 'None'
  else
    Result := '?';
end;

function DoInputSource(const A: TStringArray): string;
var
  S: TInputSource;
begin
  S := TInputSource.Create;
  try
    S.SetSystemId(Opt(KitArg(A, 0, '-')));
    Result := RX(S.GetSystemId) + ' ' + RX(S.GetPublicId) + ' ' +
      RX(S.GetEncoding);
    S.SetPublicId('pub');
    S.SetSystemId('sys');
    S.SetEncoding('utf-8');
    Result := Result + ' | ' + RX(S.GetSystemId) + ' ' + RX(S.GetPublicId) +
      ' ' + RX(S.GetEncoding) + ' ' + StreamRepr(S.GetByteStream) + ' ' +
      StreamRepr(S.GetCharacterStream);
  finally
    S.Free;
  end;
end;

function DoPrepare(const A: TStringArray): string;
var
  S: TInputSource;
begin
  if A[0] = 'str' then
    S := PrepareInputSource(KitArg(A, 1, '-'), KitArg(A, 2))
  else
  begin
    S := TInputSource.Create;
    try
      S.SetSystemId(Opt(KitArg(A, 1, '-')));
      PrepareInputSource(S, KitArg(A, 2));
    except
      S.Free;
      raise;
    end;
  end;
  try
    Result := 'sysid=' + RX(S.GetSystemId) + ' bytes=' +
      KitBool(S.GetByteStream <> nil) + ' chars=' +
      KitBool(S.GetCharacterStream <> nil);
    if S.GetByteStream <> nil then
    begin
      Result := Result + ' data=' +
        PythonReprBytes(BytesToRaw(S.GetByteStream.Read));
      S.GetByteStream.Close;
    end;
  finally
    S.Free;
  end;
end;

function Line(const Lbl, V: string): string;
begin
  Result := Lbl + '=' + V;
end;

function DoAttrs(const A: TStringArray): string;
var
  Names, Values: TStringArray;
  I, N: Integer;
  Attrs, Cp: TAttributesImpl;
  Key: string;
  Out_: TStringList;

  procedure T(const Lbl: string; Idx: Integer);
  var
    V: string;
  begin
    try
      case Idx of
        0: V := IntToStr(Attrs.Count);
        1: V := IntToStr(Attrs.GetLength);
        2: V := KitStrList(Attrs.GetNames);
        3: V := KitStrList(Attrs.GetQNames);
        4: V := R(Attrs.GetType(Key));
        5: V := R(Attrs.GetValue(Key));
        6: V := R(Attrs.GetValue('zz'));
        7: V := R(Attrs[Key]);
        8: V := R(Attrs.GetValueByQName(Key));
        9: V := R(Attrs.GetValueByQName('zz'));
        10: V := R(Attrs.GetNameByQName(Key));
        11: V := R(Attrs.GetNameByQName('zz'));
        12: V := R(Attrs.GetQNameByName(Key));
        13: V := R(Attrs.GetQNameByName('zz'));
        14: V := KitStrList(Attrs.Keys);
        15: V := KitBool(Attrs.Contains(Key));
        16: V := KitBool(Attrs.Contains('zz'));
        17: V := R(Attrs.Get(Key, 'alt'));
        18: V := R(Attrs.Get('zz', 'alt'));
        19: V := ItemsRepr(Attrs);
        20: V := KitStrList(Attrs.Values);
        21:
          begin
            Cp := Attrs.Copy;
            try
              V := ItemsRepr(Cp);
            finally
              Cp.Free;
            end;
          end;
      end;
    except
      on E: Exception do
        V := ErrorText(E);
    end;
    Out_.Add(Line(Lbl, V));
  end;

begin
  N := Length(A) div 2;
  SetLength(Names, N);
  SetLength(Values, N);
  for I := 0 to N - 1 do
  begin
    Names[I] := A[2 * I];
    Values[I] := A[2 * I + 1];
  end;
  Key := KitArg(A, 0, 'a');
  Attrs := TAttributesImpl.Create(Names, Values);
  Out_ := TStringList.Create;
  try
    T('len', 0); T('getLength', 1); T('getNames', 2); T('getQNames', 3);
    T('getType', 4); T('getValue', 5); T('missing', 6); T('item', 7);
    T('byQName', 8); T('byQNameMissing', 9); T('nameByQName', 10);
    T('nameByQNameMissing', 11); T('qnameByName', 12);
    T('qnameByNameMissing', 13); T('keys', 14); T('contains', 15);
    T('containsMissing', 16); T('get', 17); T('getMissing', 18);
    T('items', 19); T('values', 20); T('copy', 21);
    Out_.LineBreak := #10;
    Result := TrimRight(Out_.Text);
  finally
    Out_.Free;
    Attrs.Free;
  end;
end;

function DoAttrsNS(const A: TStringArray): string;
var
  Names: TSaxNameArray;
  Values, QNames: TStringArray;
  I, N: Integer;
  Attrs, Cp: TAttributesNSImpl;
  Key, Missing: TSaxName;
  QKey: string;
  Out_: TStringList;

  procedure T(const Lbl: string; Idx: Integer);
  var
    V: string;
  begin
    try
      case Idx of
        0: V := IntToStr(Attrs.Count);
        1: V := IntToStr(Attrs.GetLength);
        2: V := NamesRepr(Attrs.GetNames);
        3: V := KitStrList(Attrs.GetQNames);
        4: V := R(Attrs.GetType(Key));
        5: V := R(Attrs.GetValue(Key));
        6: V := R(Attrs.GetValue(Missing));
        7: V := R(Attrs[Key]);
        8: V := R(Attrs.GetValueByQName(QKey));
        9: V := R(Attrs.GetValueByQName('zz'));
        10: V := NameRepr(Attrs.GetNameByQName(QKey));
        11: V := NameRepr(Attrs.GetNameByQName('zz'));
        12: V := R(Attrs.GetQNameByName(Key));
        13: V := R(Attrs.GetQNameByName(Missing));
        14: V := NamesRepr(Attrs.Keys);
        15: V := KitBool(Attrs.Contains(Key));
        16: V := KitBool(Attrs.Contains(Missing));
        17: V := R(Attrs.Get(Key, 'alt'));
        18: V := R(Attrs.Get(Missing, 'alt'));
        19: V := ItemsNSRepr(Attrs);
        20: V := KitStrList(Attrs.Values);
        21:
          begin
            Cp := Attrs.Copy;
            try
              V := ItemsNSRepr(Cp);
            finally
              Cp.Free;
            end;
          end;
      end;
    except
      on E: Exception do
        V := ErrorText(E);
    end;
    Out_.Add(Line(Lbl, V));
  end;

begin
  N := Length(A) div 4;
  SetLength(Names, N);
  SetLength(Values, N);
  SetLength(QNames, N);
  for I := 0 to N - 1 do
  begin
    Names[I].Uri := Opt(A[4 * I]);
    Names[I].Local := A[4 * I + 1];
    QNames[I] := A[4 * I + 2];
    Values[I] := A[4 * I + 3];
  end;
  if N > 0 then
  begin
    Key := Names[0];
    QKey := QNames[0];
  end
  else
  begin
    Key := SaxName('a');
    QKey := 'a';
  end;
  Missing := SaxName('zz');
  Attrs := TAttributesNSImpl.Create(Names, Values, QNames);
  Out_ := TStringList.Create;
  try
    T('len', 0); T('getLength', 1); T('getNames', 2); T('getQNames', 3);
    T('getType', 4); T('getValue', 5); T('missing', 6); T('item', 7);
    T('byQName', 8); T('byQNameMissing', 9); T('nameByQName', 10);
    T('nameByQNameMissing', 11); T('qnameByName', 12);
    T('qnameByNameMissing', 13); T('keys', 14); T('contains', 15);
    T('containsMissing', 16); T('get', 17); T('getMissing', 18);
    T('items', 19); T('values', 20); T('copy', 21);
    Out_.LineBreak := #10;
    Result := TrimRight(Out_.Text);
  finally
    Out_.Free;
    Attrs.Free;
  end;
end;

function Ents(const A: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ((Length(A) - 1) div 2) * 2);
  for I := 0 to High(Result) do
    Result[I] := A[I + 1];
end;

function OutValue(O: TIOBase): string;
begin
  if O is TStringIO then
    Result := R(TStringIO(O).GetValue)
  else
    Result := PythonReprBytes(BytesToRaw(TBytesIO(O).GetValue));
end;

function DoXmlGen(const A: TStringArray): string;
var
  O: TIOBase;
  G: TXMLGenerator;
  Reader: TXMLReader;
begin
  if KitArg(A, 4, 'str') = 'str' then
    O := TStringIO.Create
  else
    O := TBytesIO.Create;
  G := nil;
  Reader := nil;
  try
    G := TXMLGenerator.Create(O, KitArg(A, 2, 'iso-8859-1'),
      KitArg(A, 3, '0') = '1');
    Reader := MakeParser;
    Reader.SetFeature(feature_namespaces, KitArg(A, 1, '0') = '1');
    Reader.SetContentHandler(G);
    try
      Reader.Parse(TStringIO(Keep(TStringIO.Create(A[0]))));
      Result := OutValue(O);
    except
      on E: Exception do
        Result := OutValue(O) + ' ' + ErrorText(E);
    end;
  finally
    Reader.Free;
    G.Free;
    O.Free;
  end;
end;

function DoGen(const A: TStringArray): string;
begin
  FreeAndNil(Gen);
  FreeAndNil(GenOut);
  if A[0] = 'str' then
    GenOut := TStringIO.Create
  else
    GenOut := TBytesIO.Create;
  Gen := TXMLGenerator.Create(GenOut, KitArg(A, 1, 'iso-8859-1'),
    KitArg(A, 2, '0') = '1');
  Result := '';
end;

function DoG(const A: TStringArray): string;
var
  Method: string;
  Names: TStringArray;
  Values: TStringArray;
  QNames: TStringArray;
  NsNames: TSaxNameArray;
  I, N: Integer;
  Attrs: TAttributesImpl;
  NsAttrs: TAttributesNSImpl;
  Name: TSaxName;
begin
  Result := '';
  Method := A[0];
  if Method = 'startElement' then
  begin
    N := (Length(A) - 2) div 2;
    SetLength(Names, N);
    SetLength(Values, N);
    for I := 0 to N - 1 do
    begin
      Names[I] := A[2 + 2 * I];
      Values[I] := A[3 + 2 * I];
    end;
    Attrs := TAttributesImpl.Create(Names, Values);
    try
      Gen.StartElement(A[1], Attrs);
    finally
      Attrs.Free;
    end;
  end
  else if Method = 'startElementNS' then
  begin
    N := (Length(A) - 3) div 4;
    SetLength(NsNames, N);
    SetLength(Values, N);
    SetLength(QNames, N);
    for I := 0 to N - 1 do
    begin
      NsNames[I].Uri := Opt(A[3 + 4 * I]);
      NsNames[I].Local := A[4 + 4 * I];
      QNames[I] := A[5 + 4 * I];
      Values[I] := A[6 + 4 * I];
    end;
    Name.Uri := Opt(A[1]);
    Name.Local := KitArg(A, 2);
    NsAttrs := TAttributesNSImpl.Create(NsNames, Values, QNames);
    try
      Gen.StartElementNS(Name, XmlStrNone, NsAttrs);
    finally
      NsAttrs.Free;
    end;
  end
  else if Method = 'endElementNS' then
  begin
    Name.Uri := Opt(A[1]);
    Name.Local := A[2];
    Gen.EndElementNS(Name, XmlStrNone);
  end
  else if Method = 'startDocument' then
    Gen.StartDocument
  else if Method = 'endDocument' then
    Gen.EndDocument
  else if Method = 'endElement' then
    Gen.EndElement(A[1])
  else if Method = 'characters' then
    Gen.Characters(KitArg(A, 1))
  else if Method = 'ignorableWhitespace' then
    Gen.IgnorableWhitespace(KitArg(A, 1))
  else if Method = 'processingInstruction' then
    Gen.ProcessingInstruction(A[1], A[2])
  else if Method = 'startPrefixMapping' then
    Gen.StartPrefixMapping(Opt(A[1]), Opt(A[2]))
  else if Method = 'endPrefixMapping' then
    Gen.EndPrefixMapping(Opt(A[1]))
  else
    raise Exception.Create('unknown generator method ' + Method);
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  F: TBinaryIOBase;
  Closed: string;
begin
  Result := '';
  if Verb = '' then
    Drop
  else if Verb = 'new' then
    Result := DoNew(A)
  else if Verb = 'keep' then
    Errors.Keep := True
  else if Verb = 'resolver' then
    P.SetEntityResolver(TResolver(Keep(TResolver.Create)))
  else if Verb = 'text' then
    Texts.Values[A[0]] := A[1]
  else if Verb = 'lex' then
    P.SetProperty(property_lexical_handler, Lexical)
  else if Verb = 'feature' then
    Result := DoFeature(A)
  else if Verb = 'prop' then
    Result := DoProp(A)
  else if Verb = 'locale' then
    P.SetLocale(A[0])
  else if Verb = 'feed' then
    P.Feed(KitArg(A, 0), KitArg(A, 1, '0') = '1')
  else if Verb = 'feedb' then
    P.FeedBytes(KitArg(A, 0), KitArg(A, 1, '0') = '1')
  else if Verb = 'flush' then
    P.Flush
  else if Verb = 'close' then
  begin
    try
      P.Close;
      Result := Done('ok');
    except
      on E: Exception do
        Result := Done(ErrorText(E));
    end;
  end
  else if Verb = 'reset' then
    P.Reset
  else if Verb = 'log' then
    Result := Log.Take
  else if Verb = 'parse' then
    Result := ParseSource(MakeSource(A, False))
  else if Verb = 'parseb' then
    Result := ParseSource(MakeSource(A, True))
  else if Verb = 'parsefile' then
  begin
    try
      P.Parse(A[0]);
      Result := Done('ok');
    except
      on E: Exception do
        Result := Done(ErrorText(E));
    end;
  end
  else if Verb = 'parsestream' then
  begin
    F := TBinaryIOBase(Keep(OpenBinary(A[0], 'rb')));
    try
      P.Parse(F);
      Result := Done('ok');
    except
      on E: Exception do
        Result := Done(ErrorText(E));
    end;
    Closed := KitBool(F.Closed);
    Result := Result + ' closed=' + Closed;
  end
  else if Verb = 'loc' then
    Result := LocText(P.GetLineNumber, P.GetColumnNumber, P.GetSystemId,
      P.GetPublicId)
  else if Verb = 'docloc' then
    Result := LocText(Content.Locator.GetLineNumber,
      Content.Locator.GetColumnNumber, Content.Locator.GetSystemId,
      Content.Locator.GetPublicId)
  else if Verb = 'writefile' then
    WriteFileBytes(A[0], KitArg(A, 1))
  else if Verb = 'rmfile' then
    DeleteFile(A[0])
  else if Verb = 'parsestring' then
    Result := DoParseString(A)
  else if Verb = 'parsestringb' then
    Result := DoParseStringBytes(A)
  else if Verb = 'saxparse' then
    Result := DoSaxParse(A)
  else if Verb = 'make' then
    Result := DoMake(A)
  else if Verb = 'filter' then
    Result := DoFilter(A)
  else if Verb = 'reader' then
    Result := DoReader(A)
  else if Verb = 'handlers' then
    Result := DoHandlers
  else if Verb = 'exc' then
    Result := DoExc(A)
  else if Verb = 'excof' then
    Result := DoExcOf(A)
  else if Verb = 'pexc' then
    Result := DoPExc(A)
  else if Verb = 'locator' then
    Result := DoLocator
  else if Verb = 'inputsource' then
    Result := DoInputSource(A)
  else if Verb = 'prepare' then
    Result := DoPrepare(A)
  else if Verb = 'attrs' then
    Result := DoAttrs(A)
  else if Verb = 'attrsns' then
    Result := DoAttrsNS(A)
  else if Verb = 'escape' then
    Result := R(Escape(KitArg(A, 0), Ents(A)))
  else if Verb = 'unescape' then
    Result := R(Unescape(KitArg(A, 0), Ents(A)))
  else if Verb = 'quoteattr' then
    Result := R(QuoteAttr(KitArg(A, 0), Ents(A)))
  else if Verb = 'xmlgen' then
    Result := DoXmlGen(A)
  else if Verb = 'gen' then
    Result := DoGen(A)
  else if Verb = 'g' then
    Result := DoG(A)
  else if Verb = 'gout' then
    Result := OutValue(GenOut)
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

begin
  Log := TLog.Create;
  Garbage := TObjectList.Create(True);
  Texts := TStringList.Create;
  try
    KitRun(STEPS, @Step, @ErrorText);
  finally
    Drop;
    Texts.Free;
    Garbage.Free;
    Log.Free;
  end;
  Halt(TestFinish);
end.
