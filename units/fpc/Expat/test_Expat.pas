program test_Expat;

{ Console test runner for Expat. The steps and their answers are those of
  real CPython 3.12 (src/pyexpat_goldens.py); every handler of a parser
  records its call as Python would print it. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, PyTypes, PyErrors, StringX, TestKit, ServerKit, Expat;

{$I expat_goldens.inc}

const
  HANDLER_NAMES: array[THandlerKind] of string = (
    'StartElementHandler', 'EndElementHandler',
    'ProcessingInstructionHandler', 'CharacterDataHandler',
    'UnparsedEntityDeclHandler', 'NotationDeclHandler',
    'StartNamespaceDeclHandler', 'EndNamespaceDeclHandler',
    'CommentHandler', 'StartCdataSectionHandler', 'EndCdataSectionHandler',
    'DefaultHandler', 'DefaultHandlerExpand', 'NotStandaloneHandler',
    'ExternalEntityRefHandler', 'StartDoctypeDeclHandler',
    'EndDoctypeDeclHandler', 'EntityDeclHandler', 'XmlDeclHandler',
    'ElementDeclHandler', 'AttlistDeclHandler', 'SkippedEntityHandler');

type
  { the handlers of a parser, which record their calls }
  TRecorder = class
  public
    P: TExpatParser;
    procedure Call(Kind: THandlerKind; const Args: array of string);
    procedure StartElement(const Name: string; const Attrs: TStringArray);
    procedure EndElement(const Name: string);
    procedure PI(const Target: string; const Data: TXmlStr);
    procedure CharacterData(const Data: string);
    procedure UnparsedEntityDecl(const EntityName, Base, SystemId,
      PublicId, NotationName: TXmlStr);
    procedure NotationDecl(const NotationName, Base, SystemId,
      PublicId: TXmlStr);
    procedure StartNamespaceDecl(const Prefix, Uri: TXmlStr);
    procedure EndNamespaceDecl(const Prefix: TXmlStr);
    procedure Comment(const Data: TXmlStr);
    procedure Divide(const Data: TXmlStr);
    procedure StartCdata;
    procedure EndCdata;
    procedure Default(const Data: string);
    procedure DefaultExpand(const Data: string);
    function NotStandalone: Integer;
    function ExternalEntityRef(const Context, Base, SystemId,
      PublicId: TXmlStr): Integer;
    procedure StartDoctypeDecl(const DoctypeName, SystemId,
      PublicId: TXmlStr; HasInternalSubset: Integer);
    procedure EndDoctypeDecl;
    procedure EntityDecl(const EntityName: TXmlStr;
      IsParameterEntity: Integer; const Value, Base, SystemId, PublicId,
      NotationName: TXmlStr);
    procedure XmlDecl(const Version, Encoding: TXmlStr;
      Standalone: Integer);
    procedure ElementDecl(const Name: TXmlStr; const Model: TXmlContent);
    procedure AttlistDecl(const ElName, AttName: TXmlStr;
      const AttType, Dflt: TXmlStr; IsRequired: Integer);
    procedure SkippedEntity(const EntityName: TXmlStr;
      IsParameterEntity: Integer);
    procedure Install(Parser: TExpatParser; const Skip: TStringArray);
  end;

var
  Parser: TExpatParser;
  Rec: TRecorder;
  Log: TStringList;
  Raising: TStringList;
  RetNotStandalone, RetExternal: Integer;
  SubText: string;
  HasSub, Ctx: Boolean;

function R(const S: string): string;
begin
  Result := PythonReprStr(S);
end;

function RX(const S: TXmlStr): string;
begin
  if S.Has then
    Result := PythonReprStr(S.S)
  else
    Result := 'None';
end;

function Tuple(const Items: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Items[I];
  end;
  if Length(Items) = 1 then
    Result := Result + ',';
  Result := '(' + Result + ')';
end;

function ModelRepr(const M: TXmlContent): string;
var
  Children: array of string;
  I: Integer;
begin
  Children := nil;
  SetLength(Children, Length(M.Children));
  for I := 0 to High(M.Children) do
    Children[I] := ModelRepr(M.Children[I]);
  Result := Tuple([IntToStr(M.CType), IntToStr(M.Quant), RX(M.Name),
    Tuple(Children)]);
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

var
  Zero: Double = 0;
  { the mask that a handler saw }
  InHandler: TFPUExceptionMask;

function ErrorText(E: Exception): string;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
  if E is EExpatError then
    Result := Result + Format(' (code=%d lineno=%d offset=%d)',
      [EExpatError(E).Code, EExpatError(E).Lineno, EExpatError(E).Offset]);
end;

procedure TRecorder.Call(Kind: THandlerKind; const Args: array of string);
var
  Context: RawByteString;
begin
  if (Kind = hkCharacterData) and Ctx then
    if P.GetInputContext(Context) then
      Log.Add('context ' + PythonReprBytes(Context))
    else
      Log.Add('context None');
  Log.Add(HANDLER_NAMES[Kind] + Tuple(Args));
  if Raising.IndexOf(HANDLER_NAMES[Kind]) >= 0 then
    raise EPyValueError.Create(HANDLER_NAMES[Kind]);
end;

procedure TRecorder.StartElement(const Name: string;
  const Attrs: TStringArray);
var
  S: string;
  I: Integer;
begin
  S := '';
  if P.OrderedAttributes then
    S := KitStrList(Attrs)
  else
  begin
    I := 0;
    while I < High(Attrs) do
    begin
      if S <> '' then
        S := S + ', ';
      S := S + R(Attrs[I]) + ': ' + R(Attrs[I + 1]);
      Inc(I, 2);
    end;
    S := '{' + S + '}';
  end;
  Call(hkStartElement, [R(Name), S]);
end;

procedure TRecorder.EndElement(const Name: string);
begin
  Call(hkEndElement, [R(Name)]);
end;

procedure TRecorder.PI(const Target: string; const Data: TXmlStr);
begin
  Call(hkProcessingInstruction, [R(Target), RX(Data)]);
end;

procedure TRecorder.CharacterData(const Data: string);
begin
  Call(hkCharacterData, [R(Data)]);
end;

procedure TRecorder.UnparsedEntityDecl(const EntityName, Base, SystemId,
  PublicId, NotationName: TXmlStr);
begin
  Call(hkUnparsedEntityDecl, [RX(EntityName), RX(Base), RX(SystemId),
    RX(PublicId), RX(NotationName)]);
end;

procedure TRecorder.NotationDecl(const NotationName, Base, SystemId,
  PublicId: TXmlStr);
begin
  Call(hkNotationDecl, [RX(NotationName), RX(Base), RX(SystemId),
    RX(PublicId)]);
end;

procedure TRecorder.StartNamespaceDecl(const Prefix, Uri: TXmlStr);
begin
  Call(hkStartNamespaceDecl, [RX(Prefix), RX(Uri)]);
end;

procedure TRecorder.EndNamespaceDecl(const Prefix: TXmlStr);
begin
  Call(hkEndNamespaceDecl, [RX(Prefix)]);
end;

procedure TRecorder.Comment(const Data: TXmlStr);
begin
  Call(hkComment, [RX(Data)]);
end;

procedure TRecorder.Divide(const Data: TXmlStr);
begin
  InHandler := Math.GetExceptionMask;
  Log.Add(FloatToStr(Length(Data.S) / Zero));
end;

procedure TRecorder.StartCdata;
begin
  Call(hkStartCdataSection, []);
end;

procedure TRecorder.EndCdata;
begin
  Call(hkEndCdataSection, []);
end;

procedure TRecorder.Default(const Data: string);
begin
  Call(hkDefault, [R(Data)]);
end;

procedure TRecorder.DefaultExpand(const Data: string);
begin
  Call(hkDefaultHandlerExpand, [R(Data)]);
end;

function TRecorder.NotStandalone: Integer;
begin
  Call(hkNotStandalone, []);
  Result := RetNotStandalone;
end;

function ParseWith(Q: TExpatParser; const Data: string; Final,
  AsBytes: Boolean): string; forward;

function TRecorder.ExternalEntityRef(const Context, Base, SystemId,
  PublicId: TXmlStr): Integer;
var
  Sub: TExpatParser;
  SubRec: TRecorder;
begin
  Call(hkExternalEntityRef, [RX(Context), RX(Base), RX(SystemId),
    RX(PublicId)]);
  if HasSub then
  begin
    Sub := P.ExternalEntityParserCreate(Context);
    SubRec := TRecorder.Create;
    try
      SubRec.P := Sub;
      Log.Add('sub ' + ParseWith(Sub, SubText, True, False));
    finally
      Sub.Free;
      SubRec.Free;
    end;
    Exit(1);
  end;
  Result := RetExternal;
end;

procedure TRecorder.StartDoctypeDecl(const DoctypeName, SystemId,
  PublicId: TXmlStr; HasInternalSubset: Integer);
begin
  Call(hkStartDoctypeDecl, [RX(DoctypeName), RX(SystemId), RX(PublicId),
    IntToStr(HasInternalSubset)]);
end;

procedure TRecorder.EndDoctypeDecl;
begin
  Call(hkEndDoctypeDecl, []);
end;

procedure TRecorder.EntityDecl(const EntityName: TXmlStr;
  IsParameterEntity: Integer; const Value, Base, SystemId, PublicId,
  NotationName: TXmlStr);
begin
  Call(hkEntityDecl, [RX(EntityName), IntToStr(IsParameterEntity),
    RX(Value), RX(Base), RX(SystemId), RX(PublicId), RX(NotationName)]);
end;

procedure TRecorder.XmlDecl(const Version, Encoding: TXmlStr;
  Standalone: Integer);
begin
  Call(hkXmlDecl, [RX(Version), RX(Encoding), IntToStr(Standalone)]);
end;

procedure TRecorder.ElementDecl(const Name: TXmlStr;
  const Model: TXmlContent);
begin
  Call(hkElementDecl, [RX(Name), ModelRepr(Model)]);
end;

procedure TRecorder.AttlistDecl(const ElName, AttName: TXmlStr;
  const AttType, Dflt: TXmlStr; IsRequired: Integer);
begin
  Call(hkAttlistDecl, [RX(ElName), RX(AttName), RX(AttType), RX(Dflt),
    IntToStr(IsRequired)]);
end;

procedure TRecorder.SkippedEntity(const EntityName: TXmlStr;
  IsParameterEntity: Integer);
begin
  Call(hkSkippedEntity, [RX(EntityName), IntToStr(IsParameterEntity)]);
end;

procedure TRecorder.Install(Parser: TExpatParser; const Skip: TStringArray);

  function Want(Kind: THandlerKind): Boolean;
  var
    S: string;
  begin
    for S in Skip do
      if S = HANDLER_NAMES[Kind] then
        Exit(False);
    Result := True;
  end;

begin
  P := Parser;
  if Want(hkStartElement) then
    Parser.StartElementHandler := @StartElement;
  if Want(hkEndElement) then
    Parser.EndElementHandler := @EndElement;
  if Want(hkProcessingInstruction) then
    Parser.ProcessingInstructionHandler := @PI;
  if Want(hkCharacterData) then
    Parser.CharacterDataHandler := @CharacterData;
  if Want(hkUnparsedEntityDecl) then
    Parser.UnparsedEntityDeclHandler := @UnparsedEntityDecl;
  if Want(hkNotationDecl) then
    Parser.NotationDeclHandler := @NotationDecl;
  if Want(hkStartNamespaceDecl) then
    Parser.StartNamespaceDeclHandler := @StartNamespaceDecl;
  if Want(hkEndNamespaceDecl) then
    Parser.EndNamespaceDeclHandler := @EndNamespaceDecl;
  if Want(hkComment) then
    Parser.CommentHandler := @Comment;
  if Want(hkStartCdataSection) then
    Parser.StartCdataSectionHandler := @StartCdata;
  if Want(hkEndCdataSection) then
    Parser.EndCdataSectionHandler := @EndCdata;
  if Want(hkDefault) then
    Parser.DefaultHandler := @Default;
  if Want(hkDefaultHandlerExpand) then
    Parser.DefaultHandlerExpand := @DefaultExpand;
  if Want(hkNotStandalone) then
    Parser.NotStandaloneHandler := @NotStandalone;
  if Want(hkExternalEntityRef) then
    Parser.ExternalEntityRefHandler := @ExternalEntityRef;
  if Want(hkStartDoctypeDecl) then
    Parser.StartDoctypeDeclHandler := @StartDoctypeDecl;
  if Want(hkEndDoctypeDecl) then
    Parser.EndDoctypeDeclHandler := @EndDoctypeDecl;
  if Want(hkEntityDecl) then
    Parser.EntityDeclHandler := @EntityDecl;
  if Want(hkXmlDecl) then
    Parser.XmlDeclHandler := @XmlDecl;
  if Want(hkElementDecl) then
    Parser.ElementDeclHandler := @ElementDecl;
  if Want(hkAttlistDecl) then
    Parser.AttlistDeclHandler := @AttlistDecl;
  if Want(hkSkippedEntity) then
    Parser.SkippedEntityHandler := @SkippedEntity;
end;

function ParseWith(Q: TExpatParser; const Data: string; Final,
  AsBytes: Boolean): string;
var
  Mark, I: Integer;
  Res: string;
begin
  if Q = Parser then
    Log.Clear;
  Mark := Log.Count;
  try
    if AsBytes then
      Res := IntToStr(Q.ParseBytes(Data, Final))
    else
      Res := IntToStr(Q.Parse(Data, Final));
  except
    on E: Exception do
      Res := ErrorText(E);
  end;
  Result := '';
  for I := Mark to Log.Count - 1 do
    Result := Result + Log[I] + #10;
  Result := Result + Res;
  if Q <> Parser then
    while Log.Count > Mark do
      Log.Delete(Log.Count - 1);
end;

procedure Drop;
begin
  FreeAndNil(Parser);
end;

function DoCreate(const A: TStringArray): string;
var
  I: Integer;
  Key, Value, Enc, Sep: string;
  HasEnc, HasSep: Boolean;
  Skip: TStringArray;
begin
  Drop;
  HasEnc := False;
  HasSep := False;
  Enc := '';
  Sep := '';
  Skip := nil;
  for I := 0 to High(A) do
  begin
    Key := Copy(A[I], 1, Pos('=', A[I]) - 1);
    Value := Copy(A[I], Pos('=', A[I]) + 1, MaxInt);
    if Key = 'enc' then
    begin
      Enc := Value;
      HasEnc := True;
    end
    else if Key = 'sep' then
    begin
      Sep := Value;
      HasSep := True;
    end
    else if Key = 'none' then
      Skip := Value.Split([',']);
  end;
  Parser := TExpatParser.CreateParser(Enc, HasEnc, Sep, HasSep);
  Rec.Install(Parser, Skip);
  Raising.Clear;
  RetNotStandalone := 1;
  RetExternal := 1;
  HasSub := False;
  Ctx := False;
  Result := '';
end;

function PyBool(const S: string): Boolean;
begin
  if S = 'True' then
    Result := True
  else if S = 'False' then
    Result := False
  else
    raise Exception.Create('not a bool ' + S);
end;

procedure DoSet(const Attr, Value: string);
begin
  if Attr = 'buffer_text' then
    Parser.BufferText := PyBool(Value)
  else if Attr = 'buffer_size' then
    Parser.SetBufferSizeValue(StrToInt64(Value))
  else if Attr = 'ordered_attributes' then
    Parser.OrderedAttributes := PyBool(Value)
  else if Attr = 'specified_attributes' then
    Parser.SpecifiedAttributes := PyBool(Value)
  else if Attr = 'namespace_prefixes' then
    Parser.NamespacePrefixes := PyBool(Value)
  else
    raise Exception.Create('unknown attribute ' + Attr);
end;

function DoGet(const Attr: string): string;
begin
  if Attr = 'buffer_text' then
    Result := KitBool(Parser.BufferText)
  else if Attr = 'buffer_size' then
    Result := IntToStr(Parser.BufferSize)
  else if Attr = 'buffer_used' then
    Result := IntToStr(Parser.BufferUsed)
  else if Attr = 'ordered_attributes' then
    Result := KitBool(Parser.OrderedAttributes)
  else if Attr = 'specified_attributes' then
    Result := KitBool(Parser.SpecifiedAttributes)
  else if Attr = 'namespace_prefixes' then
    Result := KitBool(Parser.NamespacePrefixes)
  else if Attr = 'ErrorCode' then
    Result := IntToStr(Parser.ErrorCode)
  else if Attr = 'ErrorLineNumber' then
    Result := IntToStr(Parser.ErrorLineNumber)
  else if Attr = 'ErrorColumnNumber' then
    Result := IntToStr(Parser.ErrorColumnNumber)
  else if Attr = 'ErrorByteIndex' then
    Result := IntToStr(Parser.ErrorByteIndex)
  else if Attr = 'CurrentLineNumber' then
    Result := IntToStr(Parser.CurrentLineNumber)
  else if Attr = 'CurrentColumnNumber' then
    Result := IntToStr(Parser.CurrentColumnNumber)
  else if Attr = 'CurrentByteIndex' then
    Result := IntToStr(Parser.CurrentByteIndex)
  else
    raise Exception.Create('unknown attribute ' + Attr);
end;

function DoInfo: string;
const
  ATTRS: array[0..12] of string = ('buffer_text', 'buffer_size',
    'buffer_used', 'ordered_attributes', 'specified_attributes',
    'namespace_prefixes', 'ErrorCode', 'ErrorLineNumber',
    'ErrorColumnNumber', 'ErrorByteIndex', 'CurrentLineNumber',
    'CurrentColumnNumber', 'CurrentByteIndex');
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(ATTRS) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + ATTRS[I] + '=' + DoGet(ATTRS[I]);
  end;
end;

procedure DoUnset(const Name: string);
begin
  if Name = 'StartElementHandler' then
    Parser.StartElementHandler := nil
  else if Name = 'CharacterDataHandler' then
    Parser.CharacterDataHandler := nil
  else if Name = 'EndElementHandler' then
    Parser.EndElementHandler := nil
  else
    raise Exception.Create('unknown handler ' + Name);
end;

function DoHandler(const Name: string): string;
var
  K: THandlerKind;
  Set_: Boolean;
begin
  Set_ := False;
  for K := Low(THandlerKind) to High(THandlerKind) do
    if HANDLER_NAMES[K] = Name then
      case K of
        hkStartElement: Set_ := Assigned(Parser.StartElementHandler);
        hkEndElement: Set_ := Assigned(Parser.EndElementHandler);
        hkCharacterData: Set_ := Assigned(Parser.CharacterDataHandler);
      else
        raise Exception.Create('unknown handler ' + Name);
      end;
  if Set_ then
    Result := 'set'
  else
    Result := 'None';
end;

function DoParseFile(const Data: string): string;
var
  Stream: TStringStream;
  Res: string;
  I: Integer;
begin
  Log.Clear;
  Stream := TStringStream.Create(Data);
  try
    try
      Res := IntToStr(Parser.ParseFile(Stream));
    except
      on E: Exception do
        Res := ErrorText(E);
    end;
  finally
    Stream.Free;
  end;
  Result := '';
  for I := 0 to Log.Count - 1 do
    Result := Result + Log[I] + #10;
  Result := Result + Res;
end;

function DoCode(const Name: string): string;
var
  Names: TStringArray;
  I, Code: Integer;
  Msg: string;
begin
  Names := ErrorNames;
  Code := -1;
  for I := 0 to High(Names) do
    if Names[I] = Name then
      Code := I + 1;
  if Code < 0 then
    raise Exception.Create('unknown error ' + Name);
  Msg := ErrorMessageOfCode(Code);
  Result := Msg + ' ' + IntToStr(ErrorCodeOfMessage(Msg)) + ' ' +
    R(ErrorMessageOfCode(ErrorCodeOfMessage(Msg)));
end;

function DoConst(const Name: string): string;
begin
  if Name = 'XML_CTYPE_EMPTY' then
    Result := IntToStr(XML_CTYPE_EMPTY)
  else if Name = 'XML_CTYPE_SEQ' then
    Result := IntToStr(XML_CTYPE_SEQ)
  else if Name = 'XML_CQUANT_PLUS' then
    Result := IntToStr(XML_CQUANT_PLUS)
  else if Name = 'XML_PARAM_ENTITY_PARSING_NEVER' then
    Result := IntToStr(XML_PARAM_ENTITY_PARSING_NEVER)
  else if Name = 'XML_PARAM_ENTITY_PARSING_UNLESS_STANDALONE' then
    Result := IntToStr(XML_PARAM_ENTITY_PARSING_UNLESS_STANDALONE)
  else if Name = 'XML_PARAM_ENTITY_PARSING_ALWAYS' then
    Result := IntToStr(XML_PARAM_ENTITY_PARSING_ALWAYS)
  else
    raise Exception.Create('unknown constant ' + Name);
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  S: TXmlStr;
  Context: RawByteString;
  Major, Minor, Micro: Integer;
begin
  Result := '';
  if Verb = '' then
    Drop
  else if Verb = 'create' then
    Result := DoCreate(A)
  else if Verb = 'set' then
    DoSet(A[0], A[1])
  else if Verb = 'get' then
    Result := DoGet(A[0])
  else if Verb = 'info' then
    Result := DoInfo
  else if Verb = 'unset' then
    DoUnset(A[0])
  else if Verb = 'handler' then
    Result := DoHandler(A[0])
  else if Verb = 'raise' then
    Raising.Add(A[0])
  else if Verb = 'ret' then
  begin
    if A[0] = 'NotStandaloneHandler' then
      RetNotStandalone := StrToInt(A[1])
    else
      RetExternal := StrToInt(A[1]);
  end
  else if Verb = 'ctx' then
    Ctx := True
  else if Verb = 'sub' then
  begin
    SubText := A[0];
    HasSub := True;
  end
  else if Verb = 'parse' then
    Result := ParseWith(Parser, KitArg(A, 0), KitArg(A, 1, '1') = '1',
      False)
  else if Verb = 'parseb' then
    Result := ParseWith(Parser, KitArg(A, 0), KitArg(A, 1, '1') = '1',
      True)
  else if Verb = 'parsefile' then
    Result := DoParseFile(A[0])
  else if Verb = 'base' then
  begin
    if Length(A) > 0 then
      Parser.SetBase(A[0])
    else
    begin
      S := Parser.GetBase;
      if S.Has then
        Result := S.S
      else
        Result := 'None';
    end;
  end
  else if Verb = 'context' then
  begin
    if Parser.GetInputContext(Context) then
      Result := PythonReprBytes(Context)
    else
      Result := 'None';
  end
  else if Verb = 'paramentity' then
    Result := IntToStr(Parser.SetParamEntityParsing(StrToInt(A[0])))
  else if Verb = 'foreign' then
    Parser.UseForeignDTD(KitArg(A, 0, '1') = '1')
  else if Verb = 'deferral' then
  begin
    if Length(A) > 0 then
      Parser.SetReparseDeferralEnabled(A[0] = '1')
    else
      Result := KitBool(Parser.GetReparseDeferralEnabled);
  end
  else if Verb = 'errorstring' then
  begin
    S := ErrorString(StrToInt(A[0]));
    if S.Has then
      Result := S.S
    else
      Result := 'None';
  end
  else if Verb = 'version' then
  begin
    VersionInfo(Major, Minor, Micro);
    Result := Tuple([KitBool(Copy(EXPAT_VERSION, 1, 6) = 'expat_'), '3',
      R(native_encoding)]);
  end
  else if Verb = 'code' then
    Result := DoCode(A[0])
  else if (Verb = 'const') or (Verb = 'paramconst') then
    Result := DoConst(A[0])
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

{ The answers are those of Python 3.12.13 with libexpat 2.8.1, and with 2.6.1
  for a library without the two functions. }
procedure CheckAllocTracker;
const
  NO_ATTRIBUTE = 'AttributeError ''pyexpat.xmlparser'' object has no ' +
    'attribute ''SetAllocTracker';
  AT_LEAST = 'ExpatError ''max_factor'' must be at least 1.0';
  NO_ROOT = 'ExpatError parser must be a root parser';
var
  P, Sub: TExpatParser;

  function Answer(Who: TExpatParser; Factor: Double;
    Threshold: Int64): string;
  begin
    Result := 'None';
    try
      if Threshold >= 0 then
        Who.SetAllocTrackerActivationThreshold(Threshold)
      else
        Who.SetAllocTrackerMaximumAmplification(Factor);
    except
      on E: Exception do
        Result := PyNameOf(E) + ' ' + E.Message;
    end;
  end;

begin
  P := Expat.ParserCreate;
  try
    if Copy(Answer(P, 0, 0), 1, 14) = 'AttributeError' then
    begin
      CheckStr(NO_ATTRIBUTE + 'ActivationThreshold''', Answer(P, 0, 0),
        'no threshold');
      CheckStr(NO_ATTRIBUTE + 'MaximumAmplification''', Answer(P, 1, -1),
        'no amplification');
      Exit;
    end;
    CheckStr(AT_LEAST, Answer(P, 0.5, -1), 'amplification 0.5');
    CheckStr(AT_LEAST, Answer(P, NaN, -1), 'amplification nan');
    CheckStr('None', Answer(P, 1.0, -1), 'amplification 1.0');
    CheckStr('None', Answer(P, 0, 0), 'threshold 0');
    try
      P.Parse('<a><b x="1"/><b x="1"/>', True);
      Check(False, 'more memory than allowed');
    except
      on E: EExpatError do
        CheckStr('out of memory: line 1, column 0', E.Message,
          'more memory than allowed');
    end;
  finally
    P.Free;
  end;
  { floating point exceptions work in a handler and afterwards }
  P := Expat.ParserCreate;
  P.CommentHandler := @Rec.Divide;
  try
    P.Parse('<a><!--b--></a>', True);
    { ARM processors go on with infinity }
    {$IF DEFINED(CPUX86_64) OR DEFINED(CPUI386)}
    Check(False, 'a handler divides by 0');
    {$ELSE}
    Check(True, 'a handler divides by 0');
    {$ENDIF}
  except
    on EZeroDivide do
      Check(True, 'a handler divides by 0');
  end;
  Check(not (exZeroDivide in InHandler), 'the mask in a handler');
  Check(not (exZeroDivide in Math.GetExceptionMask), 'the mask');
  P.Free;
  P := Expat.ParserCreate;
  Sub := P.ExternalEntityParserCreate(Expat.XmlStrNone);
  CheckStr(NO_ROOT, Answer(Sub, 2.0, -1), 'amplification of a subparser');
  CheckStr(NO_ROOT, Answer(Sub, 0, 2), 'threshold of a subparser');
  Sub.Free;
  P.Free;
end;

begin
  Log := TStringList.Create;
  Raising := TStringList.Create;
  Rec := TRecorder.Create;
  try
    KitRun(STEPS, @Step, @ErrorText);
    CheckAllocTracker;
  finally
    Drop;
    Rec.Free;
    Raising.Free;
    Log.Free;
  end;
  Halt(TestFinish);
end.
