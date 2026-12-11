unit ElemTree;

{ ElemTree - Free Pascal port of the core of Python's
  xml.etree.ElementTree (subset).

  Translated from the documented ElementTree behaviour
  (CPython 3.12; messages and semantics probed from real
  CPython 3.12 on 2026-12-11) with an original lightweight
  parser in this unit: elements with ordered attributes,
  text/tail model, namespace expansion (uri-expanded tags,
  xmlns scoping), comments/PIs skipped, CDATA as text, and
  an ElementPath subset for find/findall (child and
  descendant axes, wildcards, @attr / @attr="value" /
  [child] / [position] predicates).

  Adaptations: empty text reads as '' (CPython uses None);
  DTD internal entities are not expanded (undefined-entity
  errors like expat for unknown names); encoding declarations
  are ignored (input is treated as UTF-8 bytes); expat error
  messages are approximated at the same positions. text()
  predicates raise 'invalid predicate' as in CPython 3.12. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ETreeError = class(Exception);
  EParseError = class(ETreeError);

  TElement = class;

  TElementArray = array of TElement;

  TElement = class
  private
    FAttrNames: TStringArray;
    FAttrValues: TStringArray;
    FChildren: array of TElement;
    function FindAttr(const Name: string): Integer;
  public
    Tag: string;
    Text: string;
    Tail: string;
    constructor Create(const ATag: string);
    destructor Destroy; override;
    function Len: Integer;
    function ChildAt(Index: Integer): TElement;
    procedure AppendChild(Child: TElement);
    procedure ExtendChildren(const Children: array of TElement);
    procedure InsertChild(Index: Integer; Child: TElement);
    function RemoveChild(Child: TElement): Boolean;
    procedure AttribSet(const Name, Value: string);
    function AttribGet(const Name: string;
      const Default: string = ''): string;
    function AttribHas(const Name: string): Boolean;
    function AttribRemove(const Name: string): Boolean;
    procedure AttribKeys(out Names: TStringArray);
    procedure AttribItems(out Names, Values: TStringArray);
    function FindPath(const Path: string): TElement;
    function FindPathNs(const Path: string;
      const NsNames, NsValues: TStringArray): TElement;
    function FindAllPath(const Path: string): TElementArray;
    function FindAllPathNs(const Path: string;
      const NsNames, NsValues: TStringArray): TElementArray;
    function FindText(const Path: string;
      const Default: string = ''): string;
    function IterAll(const TagFilter: string = '*'): TElementArray;
  end;

function NewElement(const Tag: string): TElement;
function NewElementAttribs(const Tag: string;
  const AttrNames, AttrValues: TStringArray): TElement;
function NewSubElement(Parent: TElement;
  const Tag: string): TElement;
function NewSubElementAttribs(Parent: TElement;
  const Tag: string;
  const AttrNames, AttrValues: TStringArray): TElement;
function ParseXmlString(const S: string): TElement;
function ParseXmlFile(const Filename: string): TElement;
function ElementToString(Elem: TElement;
  const Encoding: string = 'unicode';
  ShortEmpty: Boolean = True;
  XmlDeclaration: Boolean = False): string;
procedure RegisterNamespace(const Prefix, Uri: string);
procedure ResetNamespaces;

implementation

{ ---- small helpers ---- }

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

procedure AppendUtf8(var Dest: string; CP: Integer);
begin
  if CP < $80 then
    Dest := Dest + Chr(CP)
  else if CP < $800 then
    Dest := Dest + Chr($C0 or (CP shr 6)) +
      Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Dest := Dest + Chr($E0 or (CP shr 12)) +
      Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F))
  else
    Dest := Dest + Chr($F0 or (CP shr 18)) +
      Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F));
end;

function IsSpaceCh(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = Chr(9)) or (C = Chr(10)) or
    (C = Chr(13));
end;

function IsNameStartByte(B: Byte): Boolean;
begin
  Result := ((B >= 65) and (B <= 90)) or
    ((B >= 97) and (B <= 122)) or (B = 95) or (B >= 128);
end;

function IsNameByte(B: Byte): Boolean;
begin
  Result := IsNameStartByte(B) or
    ((B >= 48) and (B <= 57)) or (B = 45) or (B = 46) or
    (B = 58);
end;

{ ---- Element ---- }

constructor TElement.Create(const ATag: string);
begin
  inherited Create;
  Tag := ATag;
  Text := '';
  Tail := '';
  FAttrNames := nil;
  FAttrValues := nil;
  FChildren := nil;
end;

destructor TElement.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FChildren) do
    FChildren[I].Free;
  inherited Destroy;
end;

function TElement.Len: Integer;
begin
  Result := Length(FChildren);
end;

function TElement.ChildAt(Index: Integer): TElement;
var
  Idx: Integer;
begin
  Idx := Index;
  if Idx < 0 then
    Idx := Idx + Length(FChildren);
  if (Idx < 0) or (Idx > High(FChildren)) then
    raise ETreeError.Create('list index out of range');
  Result := FChildren[Idx];
end;

procedure TElement.AppendChild(Child: TElement);
begin
  SetLength(FChildren, Length(FChildren) + 1);
  FChildren[High(FChildren)] := Child;
end;

procedure TElement.ExtendChildren(
  const Children: array of TElement);
var
  I: Integer;
begin
  for I := 0 to High(Children) do
    AppendChild(Children[I]);
end;

procedure TElement.InsertChild(Index: Integer; Child: TElement);
var
  Idx, I: Integer;
begin
  Idx := Index;
  if Idx < 0 then
    Idx := Idx + Length(FChildren);
  if Idx < 0 then
    Idx := 0;
  if Idx > Length(FChildren) then
    Idx := Length(FChildren);
  SetLength(FChildren, Length(FChildren) + 1);
  for I := High(FChildren) downto Idx + 1 do
    FChildren[I] := FChildren[I - 1];
  FChildren[Idx] := Child;
end;

function TElement.RemoveChild(Child: TElement): Boolean;
var
  Idx, I: Integer;
begin
  Result := False;
  Idx := -1;
  for I := 0 to High(FChildren) do
    if FChildren[I] = Child then
      Idx := I;
  if Idx < 0 then
    raise ETreeError.Create('list.remove(x): x not in list');
  for I := Idx to Length(FChildren) - 2 do
    FChildren[I] := FChildren[I + 1];
  SetLength(FChildren, Length(FChildren) - 1);
  Result := True;
end;

function TElement.FindAttr(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = Name then
      Exit(I);
end;

procedure TElement.AttribSet(const Name, Value: string);
var
  Idx: Integer;
begin
  Idx := FindAttr(Name);
  if Idx >= 0 then
  begin
    FAttrValues[Idx] := Value;
    Exit;
  end;
  SetLength(FAttrNames, Length(FAttrNames) + 1);
  SetLength(FAttrValues, Length(FAttrValues) + 1);
  FAttrNames[High(FAttrNames)] := Name;
  FAttrValues[High(FAttrValues)] := Value;
end;

function TElement.AttribGet(const Name: string;
  const Default: string = ''): string;
var
  Idx: Integer;
begin
  Idx := FindAttr(Name);
  if Idx < 0 then
    Result := Default
  else
    Result := FAttrValues[Idx];
end;

function TElement.AttribHas(const Name: string): Boolean;
begin
  Result := FindAttr(Name) >= 0;
end;

function TElement.AttribRemove(const Name: string): Boolean;
var
  Idx, I: Integer;
begin
  Result := False;
  Idx := FindAttr(Name);
  if Idx < 0 then
    Exit;
  for I := Idx to Length(FAttrNames) - 2 do
  begin
    FAttrNames[I] := FAttrNames[I + 1];
    FAttrValues[I] := FAttrValues[I + 1];
  end;
  SetLength(FAttrNames, Length(FAttrNames) - 1);
  SetLength(FAttrValues, Length(FAttrValues) - 1);
  Result := True;
end;

procedure TElement.AttribKeys(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FAttrNames));
  for I := 0 to High(FAttrNames) do
    Names[I] := FAttrNames[I];
end;

procedure TElement.AttribItems(out Names, Values: TStringArray);
var
  I: Integer;
begin
  SetLength(Names, Length(FAttrNames));
  SetLength(Values, Length(FAttrValues));
  for I := 0 to High(FAttrNames) do
  begin
    Names[I] := FAttrNames[I];
    Values[I] := FAttrValues[I];
  end;
end;

function NewElement(const Tag: string): TElement;
begin
  Result := TElement.Create(Tag);
end;

function NewElementAttribs(const Tag: string;
  const AttrNames, AttrValues: TStringArray): TElement;
var
  I: Integer;
begin
  Result := TElement.Create(Tag);
  for I := 0 to High(AttrNames) do
  begin
    if I <= High(AttrValues) then
      Result.AttribSet(AttrNames[I], AttrValues[I])
    else
      Result.AttribSet(AttrNames[I], '');
  end;
end;

function NewSubElement(Parent: TElement;
  const Tag: string): TElement;
begin
  Result := TElement.Create(Tag);
  Parent.AppendChild(Result);
end;

function NewSubElementAttribs(Parent: TElement;
  const Tag: string;
  const AttrNames, AttrValues: TStringArray): TElement;
begin
  Result := NewElementAttribs(Tag, AttrNames, AttrValues);
  Parent.AppendChild(Result);
end;

{ ---- namespace registry ---- }

var
  RegUris: TStringArray;
  RegPrefixes: TStringArray;

procedure RegisterNamespace(const Prefix, Uri: string);
var
  I, J: Integer;
  IsNsN: Boolean;
begin
  IsNsN := (Length(Prefix) >= 3) and
    (LowerAsciiStr(Copy(Prefix, 1, 2)) = 'ns');
  if IsNsN then
  begin
    J := 3;
    while J <= Length(Prefix) do
    begin
      if (Prefix[J] < '0') or (Prefix[J] > '9') then
        IsNsN := False;
      Inc(J);
    end;
  end;
  if IsNsN then
    raise ETreeError.Create(
      'Prefix format reserved for internal use');
  for I := 0 to High(RegUris) do
    if RegUris[I] = Uri then
    begin
      RegPrefixes[I] := Prefix;
      Exit;
    end;
  SetLength(RegUris, Length(RegUris) + 1);
  SetLength(RegPrefixes, Length(RegPrefixes) + 1);
  RegUris[High(RegUris)] := Uri;
  RegPrefixes[High(RegPrefixes)] := Prefix;
end;

procedure ResetNamespaces;
begin
  RegUris := nil;
  RegPrefixes := nil;
end;

function RegisteredPrefixFor(const Uri: string;
  out Prefix: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Prefix := '';
  for I := High(RegUris) downto 0 do
    if RegUris[I] = Uri then
    begin
      Prefix := RegPrefixes[I];
      Exit(True);
    end;
end;

{ ---- parser ---- }

type
  TXmlParser = class
  private
    Src: string;
    Len: Integer;
    P: Integer;
    Root: TElement;
    RootAssigned: Boolean;
    ScopePrefixes: TStringArray;
    ScopeUris: TStringArray;
    FrameBase: array of Integer;
    function LineCol(Offset0: Integer;
      out LineNo, ColNo: Integer): string;
    procedure FailAt(const Msg: string; Offset0: Integer);
    procedure FailHere(const Msg: string);
    function Eof: Boolean;
    function PeekCh: Char;
    procedure SkipWs;
    procedure SkipPast(const S: string);
    function ReadName(out NameStart0: Integer): string;
    procedure DecodeEntitiesInto(var Dest: string;
      SegStart1, SegEnd1: Integer;
      ForAttr: Boolean = False);
    function DecodeEntityAt(var TI: Integer): string;
    procedure AppendTextNorm(var Dest: string;
      SegStart1, SegEnd1: Integer);
    function LookupNs(const Prefix: string;
      out Uri: string): Boolean;
    procedure PushScope(const Prefixes, Uris: TStringArray);
    procedure PopScope;
    procedure ParseMisc;
    procedure ParseDoctype;
    procedure ParseElementInto(Parent: TElement);
  public
    constructor Create(const S: string);
    function Parse: TElement;
  end;

constructor TXmlParser.Create(const S: string);
begin
  inherited Create;
  Src := S;
  Len := Length(S);
  P := 1;
  Root := nil;
  RootAssigned := False;
  ScopePrefixes := nil;
  ScopeUris := nil;
  FrameBase := nil;
end;

function TXmlParser.LineCol(Offset0: Integer;
  out LineNo, ColNo: Integer): string;
var
  I, LastNL: Integer;
begin
  LineNo := 1;
  LastNL := -1;
  for I := 0 to Offset0 - 1 do
    if (I >= 0) and (I < Len) and (Src[I + 1] = #10) then
    begin
      Inc(LineNo);
      LastNL := I;
    end;
  ColNo := Offset0 - LastNL - 1;
  Result := '';
end;

procedure TXmlParser.FailAt(const Msg: string; Offset0: Integer);
var
  LineNo, ColNo: Integer;
begin
  LineCol(Offset0, LineNo, ColNo);
  raise EParseError.Create(SysUtils.Format(
    '%s: line %d, column %d', [Msg, LineNo, ColNo]));
end;

procedure TXmlParser.FailHere(const Msg: string);
begin
  FailAt(Msg, P - 1);
end;

function TXmlParser.Eof: Boolean;
begin
  Result := P > Len;
end;

function TXmlParser.PeekCh: Char;
begin
  if Eof then
    Result := #0
  else
    Result := Src[P];
end;

procedure TXmlParser.SkipWs;
begin
  while not Eof and IsSpaceCh(Src[P]) do
    Inc(P);
end;

procedure TXmlParser.SkipPast(const S: string);
var
  Found: Integer;
begin
  Found := Pos(S, Copy(Src, P, Length(Src) - P + 1));
  if Found = 0 then
  begin
    P := Len + 1;
    FailAt('no element found', Len);
  end;
  P := P + Found - 1 + Length(S);
end;

function TXmlParser.ReadName(
  out NameStart0: Integer): string;
var
  StartPos: Integer;
begin
  NameStart0 := P - 1;
  StartPos := P;
  Result := '';
  if Eof or not IsNameStartByte(Byte(Ord(Src[P]))) then
    Exit;
  while not Eof and IsNameByte(Byte(Ord(Src[P]))) do
    Inc(P);
  Result := Copy(Src, StartPos, P - StartPos);
end;

procedure TXmlParser.AppendTextNorm(var Dest: string;
  SegStart1, SegEnd1: Integer);
var
  I: Integer;
begin
  I := SegStart1;
  while I <= SegEnd1 do
  begin
    if Src[I] = #13 then
    begin
      Dest := Dest + #10;
      if (I < SegEnd1) and (Src[I + 1] = #10) then
        Inc(I);
    end
    else
      Dest := Dest + Src[I];
    Inc(I);
  end;
end;

function TXmlParser.DecodeEntityAt(var TI: Integer): string;
var
  AmpPos, Semi, I, Code, D: Integer;
  Name: string;
  IsHex: Boolean;
begin
  Result := '';
  AmpPos := TI;
  Semi := TI + 1;
  while (Semi <= Len) and (Src[Semi] <> ';') and
    (Semi - TI < 34) do
  begin
    if not (IsNameByte(Byte(Ord(Src[Semi])))) and
      (Src[Semi] <> '#') then
      FailAt('not well-formed (invalid token)', Semi - 1);
    Inc(Semi);
  end;
  if (Semi > Len) or (Src[Semi] <> ';') then
    FailAt('not well-formed (invalid token)', AmpPos - 1);
  Name := Copy(Src, TI + 1, Semi - TI - 1);
  TI := Semi + 1;
  if Name = 'amp' then
    Exit('&');
  if Name = 'lt' then
    Exit('<');
  if Name = 'gt' then
    Exit('>');
  if Name = 'quot' then
    Exit('"');
  if Name = 'apos' then
    Exit('''');
  if (Length(Name) >= 2) and (Name[1] = '#') then
  begin
    Code := 0;
    IsHex := (Length(Name) >= 3) and
      ((Name[2] = 'x') or (Name[2] = 'X'));
    I := 2;
    if IsHex then
      I := 3;
    if I > Length(Name) then
      FailAt('reference to invalid character number', AmpPos - 1);
    while I <= Length(Name) do
    begin
      if IsHex then
      begin
        if (Name[I] >= '0') and (Name[I] <= '9') then
          D := Ord(Name[I]) - Ord('0')
        else if (Name[I] >= 'a') and (Name[I] <= 'f') then
          D := Ord(Name[I]) - Ord('a') + 10
        else if (Name[I] >= 'A') and (Name[I] <= 'F') then
          D := Ord(Name[I]) - Ord('A') + 10
        else
          FailAt('reference to invalid character number',
            AmpPos - 1);
        Code := Code * 16 + D;
      end
      else
      begin
        if (Name[I] < '0') or (Name[I] > '9') then
          FailAt('reference to invalid character number',
            AmpPos - 1);
        Code := Code * 10 + (Ord(Name[I]) - Ord('0'));
      end;
      if Code > $10FFFF then
        FailAt('reference to invalid character number', AmpPos - 1);
      Inc(I);
    end;
    if Code = 0 then
      FailAt('reference to invalid character number', AmpPos - 1);
    AppendUtf8(Result, Code);
    Exit;
  end;
  for I := 1 to Length(Name) do
    if not IsNameByte(Byte(Ord(Name[I]))) then
      FailAt('not well-formed (invalid token)', AmpPos - 1);
  FailAt('undefined entity', AmpPos - 1);
end;

procedure TXmlParser.DecodeEntitiesInto(var Dest: string;
  SegStart1, SegEnd1: Integer;
  ForAttr: Boolean = False);

  procedure AppendLiteral(SegStart1_, SegEnd1_: Integer);
  var
    J: Integer;
  begin
    if not ForAttr then
    begin
      AppendTextNorm(Dest, SegStart1_, SegEnd1_);
      Exit;
    end;
    { attribute-value normalization: literal tab/LF/CR become
      spaces (character references are unaffected) }
    J := SegStart1_;
    while J <= SegEnd1_ do
    begin
      if Src[J] = #13 then
      begin
        Dest := Dest + ' ';
        if (J < SegEnd1_) and (Src[J + 1] = #10) then
          Inc(J);
      end
      else if (Src[J] = #9) or (Src[J] = #10) then
        Dest := Dest + ' '
      else
        Dest := Dest + Src[J];
      Inc(J);
    end;
  end;

var
  I, SegStart: Integer;
begin
  I := SegStart1;
  SegStart := SegStart1;
  while I <= SegEnd1 do
  begin
    if Src[I] = '&' then
    begin
      AppendLiteral(SegStart, I - 1);
      Dest := Dest + DecodeEntityAt(I);
      SegStart := I;
    end
    else
      Inc(I);
  end;
  AppendLiteral(SegStart, SegEnd1);
end;

function TXmlParser.LookupNs(const Prefix: string;
  out Uri: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Uri := '';
  for I := High(ScopePrefixes) downto 0 do
    if ScopePrefixes[I] = Prefix then
    begin
      Uri := ScopeUris[I];
      Exit(True);
    end;
end;

procedure TXmlParser.PushScope(const Prefixes,
  Uris: TStringArray);
var
  I: Integer;
begin
  SetLength(FrameBase, Length(FrameBase) + 1);
  FrameBase[High(FrameBase)] := Length(ScopePrefixes);
  for I := 0 to High(Prefixes) do
  begin
    SetLength(ScopePrefixes, Length(ScopePrefixes) + 1);
    SetLength(ScopeUris, Length(ScopeUris) + 1);
    ScopePrefixes[High(ScopePrefixes)] := Prefixes[I];
    ScopeUris[High(ScopeUris)] := Uris[I];
  end;
end;

procedure TXmlParser.PopScope;
var
  Base: Integer;
begin
  if Length(FrameBase) = 0 then
    Exit;
  Base := FrameBase[High(FrameBase)];
  SetLength(FrameBase, Length(FrameBase) - 1);
  SetLength(ScopePrefixes, Base);
  SetLength(ScopeUris, Base);
end;

procedure TXmlParser.ParseDoctype;
var
  Depth: Integer;
  Ch: Char;
begin
  Depth := 0;
  while not Eof do
  begin
    Ch := Src[P];
    Inc(P);
    if Ch = '[' then
      Inc(Depth)
    else if Ch = ']' then
      Dec(Depth)
    else if (Ch = '>') and (Depth <= 0) then
      Exit;
  end;
  FailAt('no element found', Len);
end;

procedure TXmlParser.ParseMisc;
begin
  while True do
  begin
    SkipWs;
    if Eof then
      Exit;
    if (P + 3 <= Len) and (Copy(Src, P, 4) = '<!--') then
    begin
      Inc(P, 4);
      SkipPast('-->');
      Continue;
    end;
    if (P + 1 <= Len) and (Copy(Src, P, 2) = '<?') then
    begin
      Inc(P, 2);
      SkipPast('?>');
      Continue;
    end;
    if (P + 8 <= Len) and (Copy(Src, P, 9) = '<!DOCTYPE') then
    begin
      ParseDoctype;
      Continue;
    end;
    Exit;
  end;
end;

procedure TXmlParser.ParseElementInto(Parent: TElement);
type
  TAttrRec = record
    QName: string;
    Value: string;
    NamePos0: Integer;
  end;
var
  ElemStart0, NameStart0, AttrStart0, I, J: Integer;
  QName: string;
  Elem: TElement;
  Attrs: array of TAttrRec;
  DeclPrefixes, DeclUris: TStringArray;
  ColonPos: Integer;
  IsEmpty: Boolean;
  TextBuf: string;
  SegStart: Integer;
  Expanded, Prefix, Local, UriStr: string;
  AttrExpanded: string;
  AttrName, CloseName: string;
  QuoteCh: Char;
  ValStart, ValEnd, CDPos, CloseNamePos: Integer;
begin
  ElemStart0 := P - 1;
  Inc(P);
  QName := ReadName(NameStart0);
  if QName = '' then
    FailAt('not well-formed (invalid token)', NameStart0);
  DeclPrefixes := nil;
  DeclUris := nil;
  Attrs := nil;
  IsEmpty := False;
  while True do
  begin
    SkipWs;
    if Eof then
      FailAt('no element found', Len);
    if (P + 1 <= Len) and (Copy(Src, P, 2) = '/>') then
    begin
      Inc(P, 2);
      IsEmpty := True;
      Break;
    end;
    if PeekCh = '>' then
    begin
      Inc(P);
      Break;
    end;
    AttrStart0 := P - 1;
    AttrName := ReadName(I);
    if AttrName = '' then
      FailAt('not well-formed (invalid token)', AttrStart0);
    for J := 0 to High(Attrs) do
      if Attrs[J].QName = AttrName then
        FailAt('duplicate attribute', AttrStart0);
    SkipWs;
    if Eof or (PeekCh <> '=') then
      FailHere('not well-formed (invalid token)');
    Inc(P);
    SkipWs;
    if Eof or ((PeekCh <> '"') and (PeekCh <> '''')) then
      FailHere('not well-formed (invalid token)');
    QuoteCh := PeekCh;
    Inc(P);
    ValStart := P;
    while True do
    begin
      if Eof then
        FailAt('no element found', Len);
      if Src[P] = QuoteCh then
        Break;
      if Src[P] = '<' then
        FailAt('not well-formed (invalid token)', P - 1);
      Inc(P);
    end;
    ValEnd := P - 1;
    Inc(P);
    SetLength(Attrs, Length(Attrs) + 1);
    Attrs[High(Attrs)].QName := AttrName;
    Attrs[High(Attrs)].NamePos0 := AttrStart0;
    Attrs[High(Attrs)].Value := '';
    DecodeEntitiesInto(Attrs[High(Attrs)].Value, ValStart, ValEnd, True);
  end;

  for I := 0 to High(Attrs) do
  begin
    if Attrs[I].QName = 'xmlns' then
    begin
      SetLength(DeclPrefixes, Length(DeclPrefixes) + 1);
      SetLength(DeclUris, Length(DeclUris) + 1);
      DeclPrefixes[High(DeclPrefixes)] := '';
      DeclUris[High(DeclUris)] := Attrs[I].Value;
    end
    else if Copy(Attrs[I].QName, 1, 6) = 'xmlns:' then
    begin
      SetLength(DeclPrefixes, Length(DeclPrefixes) + 1);
      SetLength(DeclUris, Length(DeclUris) + 1);
      DeclPrefixes[High(DeclPrefixes)] :=
        Copy(Attrs[I].QName, 7, Length(Attrs[I].QName) - 6);
      DeclUris[High(DeclUris)] := Attrs[I].Value;
    end;
  end;
  PushScope(DeclPrefixes, DeclUris);

  ColonPos := Pos(':', QName);
  if ColonPos > 0 then
  begin
    Prefix := Copy(QName, 1, ColonPos - 1);
    Local := Copy(QName, ColonPos + 1, Length(QName) - ColonPos);
    if not LookupNs(Prefix, UriStr) then
      FailAt('unbound prefix', NameStart0);
    Expanded := '{' + UriStr + '}' + Local;
  end
  else
  begin
    if LookupNs('', UriStr) and (UriStr <> '') then
      Expanded := '{' + UriStr + '}' + QName
    else
      Expanded := QName;
  end;

  Elem := TElement.Create(Expanded);
  for I := 0 to High(Attrs) do
  begin
    if (Attrs[I].QName = 'xmlns') or
      (Copy(Attrs[I].QName, 1, 6) = 'xmlns:') then
      Continue;
    ColonPos := Pos(':', Attrs[I].QName);
    if ColonPos > 0 then
    begin
      Prefix := Copy(Attrs[I].QName, 1, ColonPos - 1);
      Local := Copy(Attrs[I].QName, ColonPos + 1,
        Length(Attrs[I].QName) - ColonPos);
      if not LookupNs(Prefix, UriStr) then
        FailAt('unbound prefix', Attrs[I].NamePos0);
      AttrExpanded := '{' + UriStr + '}' + Local;
    end
    else
      AttrExpanded := Attrs[I].QName;
    Elem.AttribSet(AttrExpanded, Attrs[I].Value);
  end;

  if Parent = nil then
  begin
    if RootAssigned then
    begin
      Elem.Free;
      PopScope;
      FailAt('junk after document element', ElemStart0);
    end;
    Root := Elem;
    RootAssigned := True;
  end
  else
    Parent.AppendChild(Elem);

  if IsEmpty then
  begin
    PopScope;
    Exit;
  end;

  TextBuf := '';
  while True do
  begin
    if Eof then
    begin
      Elem.Free;
      PopScope;
      FailAt('no element found', Len);
    end;
    if PeekCh = '<' then
    begin
      if (P + 1 <= Len) and (Src[P + 1] = '/') then
      begin
        Inc(P, 2);
        CloseName := ReadName(CloseNamePos);
        if CloseName = '' then
          FailHere('not well-formed (invalid token)');
        SkipWs;
        if Eof or (PeekCh <> '>') then
          FailHere('not well-formed (invalid token)');
        Inc(P);
        if CloseName <> QName then
        begin
          Elem.Free;
          PopScope;
          FailAt('mismatched tag', CloseNamePos);
        end;
        if Elem.Len = 0 then
          Elem.Text := Elem.Text + TextBuf
        else
          Elem.ChildAt(-1).Tail :=
            Elem.ChildAt(-1).Tail + TextBuf;
        PopScope;
        Exit;
      end
      else if (P + 3 <= Len) and (Copy(Src, P, 4) = '<!--') then
      begin
        Inc(P, 4);
        SkipPast('-->');
      end
      else if (P + 8 <= Len) and
        (Copy(Src, P, 9) = '<![CDATA[') then
      begin
        Inc(P, 9);
        SegStart := P;
        CDPos := Pos(']]>', Copy(Src, P, Length(Src) - P + 1));
        if CDPos = 0 then
          FailAt('no element found', Len);
        AppendTextNorm(TextBuf, SegStart, SegStart + CDPos - 2);
        P := SegStart + CDPos + 2;
      end
      else if (P + 1 <= Len) and (Src[P + 1] = '?') then
      begin
        Inc(P, 2);
        SkipPast('?>');
      end
      else
      begin
        if Elem.Len = 0 then
          Elem.Text := Elem.Text + TextBuf
        else
          Elem.ChildAt(-1).Tail :=
            Elem.ChildAt(-1).Tail + TextBuf;
        TextBuf := '';
        ParseElementInto(Elem);
      end;
    end
    else
    begin
      SegStart := P;
      while not Eof and (PeekCh <> '<') do
      begin
        if PeekCh = '&' then
        begin
          DecodeEntitiesInto(TextBuf, SegStart, P - 1);
          TextBuf := TextBuf + DecodeEntityAt(P);
          SegStart := P;
        end
        else
          Inc(P);
      end;
      DecodeEntitiesInto(TextBuf, SegStart, P - 1);
    end;
  end;
end;

function TXmlParser.Parse: TElement;
begin
  if (Len >= 3) and (Byte(Ord(Src[1])) = $EF) and
    (Byte(Ord(Src[2])) = $BB) and (Byte(Ord(Src[3])) = $BF) then
    P := 4;
  ParseMisc;
  if Eof then
    FailAt('no element found', Len);
  if PeekCh <> '<' then
    FailHere('syntax error');
  if (P + 1 <= Len) and
    ((Src[P + 1] = '/') or (Src[P + 1] = '!') or
     (Src[P + 1] = '?')) then
    FailHere('syntax error');
  ParseElementInto(nil);
  ParseMisc;
  if not Eof then
    FailHere('junk after document element');
  Result := Root;
end;

function ParseXmlString(const S: string): TElement;
var
  Parser: TXmlParser;
begin
  Parser := TXmlParser.Create(S);
  try
    Result := Parser.Parse;
  except
    Parser.Free;
    raise;
  end;
  Parser.Free;
end;

function ParseXmlFile(const Filename: string): TElement;
var
  FS: TFileStream;
  Bytes: TByteArray;
  Content: string;
  N: Integer;
begin
  FS := TFileStream.Create(Filename, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Bytes, FS.Size);
    if FS.Size > 0 then
    begin
      N := FS.Read(Bytes[0], FS.Size);
      SetLength(Bytes, N);
    end;
  finally
    FS.Free;
  end;
  SetLength(Content, Length(Bytes));
  if Length(Bytes) > 0 then
    Move(Bytes[0], Content[1], Length(Bytes));
  Result := ParseXmlString(Content);
end;

{ ---- serialization ---- }

function EscapeText(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    case S[I] of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
    else
      Result := Result + S[I];
    end;
end;

function EscapeAttr(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    case S[I] of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      '"': Result := Result + '&quot;';
      #10: Result := Result + '&#10;';
      #13: Result := Result + '&#13;';
      #9: Result := Result + '&#9;';
    else
      Result := Result + S[I];
    end;
end;

function ToAsciiEscaped(const S: string): string;
var
  I, CP, Extra, J: Integer;
  B: Byte;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    B := Byte(Ord(S[I]));
    if B < 128 then
    begin
      Result := Result + S[I];
      Inc(I);
    end
    else
    begin
      CP := B;
      Extra := 0;
      if (B and $E0) = $C0 then
      begin
        CP := B and $1F;
        Extra := 1;
      end
      else if (B and $F0) = $E0 then
      begin
        CP := B and $0F;
        Extra := 2;
      end
      else if (B and $F8) = $F0 then
      begin
        CP := B and $07;
        Extra := 3;
      end;
      for J := 1 to Extra do
        if I + J <= Length(S) then
          CP := (CP shl 6) or
            (Byte(Ord(S[I + J])) and $3F);
      Result := Result + '&#' + IntToStr(CP) + ';';
      Inc(I, Extra + 1);
    end;
  end;
end;

type
  TUriAssign = record
    Uri: string;
    ElemPrefix: string;
    AttrPrefix: string;
  end;

function SplitExpanded(const Expanded: string;
  out Uri, Local: string): Boolean;
var
  Cb: Integer;
begin
  Result := False;
  Uri := '';
  Local := Expanded;
  if (Length(Expanded) >= 2) and (Expanded[1] = '{') then
  begin
    Cb := Pos('}', Expanded);
    if Cb > 1 then
    begin
      Uri := Copy(Expanded, 2, Cb - 2);
      Local := Copy(Expanded, Cb + 1, Length(Expanded) - Cb);
      Result := True;
    end;
  end;
end;

procedure CollectUris(Elem: TElement; var Uris: TStringArray);

  procedure Consider(const Expanded: string);
  var
    Cb, K: Integer;
    Uri: string;
    Found: Boolean;
  begin
    if (Length(Expanded) >= 2) and (Expanded[1] = '{') then
    begin
      Cb := Pos('}', Expanded);
      if Cb > 1 then
      begin
        Uri := Copy(Expanded, 2, Cb - 2);
        Found := False;
        for K := 0 to High(Uris) do
          if Uris[K] = Uri then
            Found := True;
        if not Found then
        begin
          SetLength(Uris, Length(Uris) + 1);
          Uris[High(Uris)] := Uri;
        end;
      end;
    end;
  end;

var
  Names: TStringArray;
  I, J: Integer;
begin
  Consider(Elem.Tag);
  Elem.AttribKeys(Names);
  for J := 0 to High(Names) do
    Consider(Names[J]);
  for I := 0 to Elem.Len - 1 do
    CollectUris(Elem.ChildAt(I), Uris);
end;

function ElementToString(Elem: TElement;
  const Encoding: string = 'unicode';
  ShortEmpty: Boolean = True;
  XmlDeclaration: Boolean = False): string;
var
  Uris: TStringArray;
  Assigns: array of TUriAssign;
  Counter: Integer;

  function FreshPrefix: string;
  var
    Cand: string;
    K: Integer;
    Taken: Boolean;
  begin
    repeat
      Cand := 'ns' + IntToStr(Counter);
      Inc(Counter);
      Taken := False;
      for K := 0 to High(Assigns) - 1 do
        if (Assigns[K].ElemPrefix = Cand) or
          (Assigns[K].AttrPrefix = Cand) then
          Taken := True;
    until not Taken;
    Result := Cand;
  end;

  function PrefixFor(const AUri: string;
    ForAttr: Boolean): string;
  var
    I: Integer;
    RegP: string;
  begin
    for I := 0 to High(Assigns) do
      if Assigns[I].Uri = AUri then
      begin
        if ForAttr then
          Exit(Assigns[I].AttrPrefix);
        Exit(Assigns[I].ElemPrefix);
      end;
    SetLength(Assigns, Length(Assigns) + 1);
    Assigns[High(Assigns)].Uri := AUri;
    if RegisteredPrefixFor(AUri, RegP) then
    begin
      Assigns[High(Assigns)].ElemPrefix := RegP;
      if RegP = '' then
        Assigns[High(Assigns)].AttrPrefix := FreshPrefix
      else
        Assigns[High(Assigns)].AttrPrefix := RegP;
    end
    else
    begin
      Assigns[High(Assigns)].ElemPrefix := FreshPrefix;
      Assigns[High(Assigns)].AttrPrefix :=
        Assigns[High(Assigns)].ElemPrefix;
    end;
    if ForAttr then
      Result := Assigns[High(Assigns)].AttrPrefix
    else
      Result := Assigns[High(Assigns)].ElemPrefix;
  end;

  function Qualified(const Expanded: string;
    ForAttr: Boolean): string;
  var
    Uri, Local, Pfx: string;
  begin
    if SplitExpanded(Expanded, Uri, Local) then
    begin
      Pfx := PrefixFor(Uri, ForAttr);
      if Pfx = '' then
        Result := Local
      else
        Result := Pfx + ':' + Local;
    end
    else
      Result := Expanded;
  end;

  procedure WriteElem(E: TElement; IsRoot: Boolean);
  var
    AttrNames, AttrValues: TStringArray;
    I: Integer;
  begin
    Result := Result + '<' + Qualified(E.Tag, False);
    if IsRoot then
    begin
      for I := 0 to High(Assigns) do
      begin
        if Assigns[I].ElemPrefix = '' then
          Result := Result + ' xmlns="' +
            EscapeAttr(Assigns[I].Uri) + '"'
        else
          Result := Result + ' xmlns:' +
            Assigns[I].ElemPrefix + '="' +
            EscapeAttr(Assigns[I].Uri) + '"';
        if Assigns[I].AttrPrefix <>
          Assigns[I].ElemPrefix then
          Result := Result + ' xmlns:' +
            Assigns[I].AttrPrefix + '="' +
            EscapeAttr(Assigns[I].Uri) + '"';
      end;
    end;
    E.AttribItems(AttrNames, AttrValues);
    for I := 0 to High(AttrNames) do
      Result := Result + ' ' + Qualified(AttrNames[I], True) +
        '="' + EscapeAttr(AttrValues[I]) + '"';
    if (E.Len = 0) and (E.Text = '') then
    begin
      if ShortEmpty then
        Result := Result + ' />'
      else
        Result := Result + '></' + Qualified(E.Tag, False) + '>';
      Exit;
    end;
    Result := Result + '>';
    Result := Result + EscapeText(E.Text);
    for I := 0 to E.Len - 1 do
    begin
      WriteElem(E.ChildAt(I), False);
      Result := Result + EscapeText(E.ChildAt(I).Tail);
    end;
    Result := Result + '</' + Qualified(E.Tag, False) + '>';
  end;

var
  I: Integer;
  EncLower: string;
begin
  Uris := nil;
  CollectUris(Elem, Uris);
  Assigns := nil;
  Counter := 0;
  for I := 0 to High(Uris) do
    PrefixFor(Uris[I], False);
  Result := '';
  if XmlDeclaration and
    (LowerAsciiStr(Encoding) <> 'unicode') then
    Result := Result + '<?xml version=' + Chr(39) + '1.0' +
      Chr(39) + ' encoding=' + Chr(39) + Encoding + Chr(39) +
      '?>' + #10;
  WriteElem(Elem, True);
  EncLower := LowerAsciiStr(Encoding);
  if EncLower = 'us-ascii' then
    Result := ToAsciiEscaped(Result);
end;

{ ---- ElementPath ---- }

type
  TPredKind = (pkNone, pkAttrExists, pkAttrEq, pkChildExists,
    pkPosition);
  TPredicate = record
    Kind: TPredKind;
    AttrName: string;
    AttrValue: string;
    ChildTag: string;
    Position: Integer;
  end;
  TPredicateArray = array of TPredicate;

  TPathStep = record
    Descendant: Boolean;
    IsSelf: Boolean;
    IsEmptyStep: Boolean;
    Tag: string;
    Preds: TPredicateArray;
  end;
  TPathSteps = array of TPathStep;

function ParsePredicateText(const Inner: string;
  out Pred: TPredicate): Boolean;
var
  EqPos, I: Integer;
  ValPart: string;
  AllDigits: Boolean;
  Q: Char;
begin
  Result := False;
  Pred.Kind := pkNone;
  Pred.AttrName := '';
  Pred.AttrValue := '';
  Pred.ChildTag := '';
  Pred.Position := 0;
  if Inner = '' then
    Exit;
  AllDigits := True;
  for I := 1 to Length(Inner) do
    if (Inner[I] < '0') or (Inner[I] > '9') then
      AllDigits := False;
  if AllDigits then
  begin
    Pred.Kind := pkPosition;
    Pred.Position := StrToIntDef(Inner, 0);
    Exit(True);
  end;
  if Inner[1] = '@' then
  begin
    EqPos := Pos('=', Inner);
    if EqPos = 0 then
    begin
      Pred.Kind := pkAttrExists;
      Pred.AttrName := Copy(Inner, 2, Length(Inner) - 1);
      if Pred.AttrName = '' then
        Exit(False);
      Exit(True);
    end;
    Pred.Kind := pkAttrEq;
    Pred.AttrName := Copy(Inner, 2, EqPos - 2);
    ValPart := Copy(Inner, EqPos + 1, Length(Inner) - EqPos);
    if (Length(ValPart) >= 2) and
      ((ValPart[1] = Chr(39)) or (ValPart[1] = '"')) then
    begin
      Q := ValPart[1];
      if ValPart[Length(ValPart)] <> Q then
        Exit(False);
      Pred.AttrValue := Copy(ValPart, 2, Length(ValPart) - 2);
      Exit(True);
    end;
    Exit(False);
  end;
  for I := 1 to Length(Inner) do
    if not IsNameByte(Byte(Ord(Inner[I]))) then
      Exit(False);
  Pred.Kind := pkChildExists;
  Pred.ChildTag := Inner;
  Result := True;
end;

procedure ParsePathSteps(const Path: string;
  out Steps: TPathSteps);
var
  I, SegStart, BracketDepth, BraceDepth: Integer;
  QuoteCh: Char;
  Segs: TStringArray;
  DescNext: Boolean;

  procedure PushStep(const SegText: string;
    Descendant: Boolean);
  var
    St: TPathStep;
    BPos: Integer;
    Cur, DEnd: Integer;
    Inner: string;
    P: TPredicate;
    Q2: Char;
  begin
    St.Descendant := Descendant;
    St.IsSelf := SegText = '.';
    St.IsEmptyStep := (SegText = '') and not Descendant;
    St.Tag := SegText;
    St.Preds := nil;
    if not St.IsSelf then
    begin
      BPos := Pos('[', SegText);
      if BPos > 0 then
      begin
        St.Tag := Copy(SegText, 1, BPos - 1);
        Cur := BPos;
        while Cur <= Length(SegText) do
        begin
          if SegText[Cur] <> '[' then
            raise ETreeError.Create('invalid predicate');
          Q2 := #0;
          DEnd := Cur + 1;
          while DEnd <= Length(SegText) do
          begin
            if Q2 <> #0 then
            begin
              if SegText[DEnd] = Q2 then
                Q2 := #0;
            end
            else if (SegText[DEnd] = Chr(39)) or
              (SegText[DEnd] = '"') then
              Q2 := SegText[DEnd]
            else if SegText[DEnd] = ']' then
              Break;
            Inc(DEnd);
          end;
          if DEnd > Length(SegText) then
            raise ETreeError.Create('invalid predicate');
          Inner := Copy(SegText, Cur + 1, DEnd - Cur - 1);
          if not ParsePredicateText(Inner, P) then
            raise ETreeError.Create('invalid predicate');
          SetLength(St.Preds, Length(St.Preds) + 1);
          St.Preds[High(St.Preds)] := P;
          Cur := DEnd + 1;
        end;
      end;
    end;
    SetLength(Steps, Length(Steps) + 1);
    Steps[High(Steps)] := St;
  end;

begin
  Steps := nil;
  if (Length(Path) >= 1) and (Path[1] = '/') then
    raise ETreeError.Create(
      'cannot use absolute path on element');
  Segs := nil;
  SegStart := 1;
  BracketDepth := 0;
  BraceDepth := 0;
  QuoteCh := #0;
  I := 1;
  while I <= Length(Path) + 1 do
  begin
    if (I > Length(Path)) or
      ((Path[I] = '/') and (BracketDepth = 0) and
       (BraceDepth = 0) and (QuoteCh = #0)) then
    begin
      SetLength(Segs, Length(Segs) + 1);
      Segs[High(Segs)] := Copy(Path, SegStart, I - SegStart);
      SegStart := I + 1;
    end
    else if QuoteCh <> #0 then
    begin
      if Path[I] = QuoteCh then
        QuoteCh := #0;
    end
    else if (Path[I] = Chr(39)) or (Path[I] = '"') then
      QuoteCh := Path[I]
    else if Path[I] = '[' then
      Inc(BracketDepth)
    else if Path[I] = ']' then
      Dec(BracketDepth)
    else if Path[I] = '{' then
      Inc(BraceDepth)
    else if Path[I] = '}' then
      Dec(BraceDepth);
    Inc(I);
  end;
  DescNext := False;
  for I := 0 to High(Segs) do
  begin
    if Segs[I] = '' then
    begin
      if I = High(Segs) then
        PushStep('', False)
      else
        DescNext := True;
      Continue;
    end;
    PushStep(Segs[I], DescNext);
    DescNext := False;
  end;
  if Length(Steps) = 0 then
    PushStep('', False);
end;

function StepTagMatches(Elem: TElement;
  const StepTag: string;
  const NsNames, NsValues: TStringArray): Boolean;
var
  Uri, Local, Prefix, ExpandedTag: string;
  Cb, ColonPos, I: Integer;
begin
  Result := False;
  if StepTag = '' then
    Exit;
  if StepTag = '*' then
    Exit(True);
  if (Length(StepTag) >= 2) and (StepTag[1] = '{') then
  begin
    Cb := Pos('}', StepTag);
    if Cb = 0 then
      Exit;
    Uri := Copy(StepTag, 2, Cb - 2);
    Local := Copy(StepTag, Cb + 1, Length(StepTag) - Cb);
    if Local = '*' then
    begin
      Result := (Length(Elem.Tag) >= 2) and
        (Elem.Tag[1] = '{') and (Pos('}', Elem.Tag) = Cb) and
        (Copy(Elem.Tag, 2, Cb - 2) = Uri);
      Exit;
    end;
    Result := Elem.Tag = StepTag;
    Exit;
  end;
  ColonPos := Pos(':', StepTag);
  if ColonPos > 0 then
  begin
    Prefix := Copy(StepTag, 1, ColonPos - 1);
    Local := Copy(StepTag, ColonPos + 1,
      Length(StepTag) - ColonPos);
    Uri := '';
    for I := 0 to High(NsNames) do
      if NsNames[I] = Prefix then
        Uri := NsValues[I];
    if Uri = '' then
      Exit(False);
    if Local = '*' then
    begin
      Result := (Length(Elem.Tag) >= Length(Uri) + 2) and
        (Copy(Elem.Tag, 1, Length(Uri) + 2) =
         '{' + Uri + '}');
      Exit;
    end;
    ExpandedTag := '{' + Uri + '}' + Local;
    Result := Elem.Tag = ExpandedTag;
    Exit;
  end;
  Result := Elem.Tag = StepTag;
end;

procedure CollectDescendants(Elem: TElement;
  var OutList: TElementArray;
  const StepTag: string;
  const NsNames, NsValues: TStringArray;
  IncludeSelf: Boolean);
var
  I: Integer;
begin
  if IncludeSelf and StepTagMatches(Elem, StepTag,
    NsNames, NsValues) then
  begin
    SetLength(OutList, Length(OutList) + 1);
    OutList[High(OutList)] := Elem;
  end;
  for I := 0 to Elem.Len - 1 do
    CollectDescendants(Elem.ChildAt(I), OutList, StepTag,
      NsNames, NsValues, True);
end;

function ApplyPredicates(Candidates: TElementArray;
  const Step: TPathStep;
  const NsNames, NsValues: TStringArray): TElementArray;
var
  I, J, P: Integer;
  Pred: TPredicate;
  ChildFound: Boolean;
  Filtered: TElementArray;
begin
  Result := Candidates;
  for P := 0 to High(Step.Preds) do
  begin
    Pred := Step.Preds[P];
    if Pred.Kind = pkPosition then
    begin
      if (Pred.Position >= 1) and
        (Pred.Position <= Length(Result)) then
      begin
        Filtered := nil;
        SetLength(Filtered, 1);
        Filtered[0] := Result[Pred.Position - 1];
        Result := Filtered;
      end
      else
        Result := nil;
      Continue;
    end;
    Filtered := nil;
    for I := 0 to High(Result) do
    begin
      ChildFound := False;
      case Pred.Kind of
        pkAttrExists:
          ChildFound := Result[I].AttribHas(Pred.AttrName);
        pkAttrEq:
          ChildFound :=
            Result[I].AttribGet(Pred.AttrName) =
            Pred.AttrValue;
        pkChildExists:
          begin
            ChildFound := False;
            for J := 0 to Result[I].Len - 1 do
              if StepTagMatches(Result[I].ChildAt(J),
                Pred.ChildTag, NsNames, NsValues) then
                ChildFound := True;
          end;
      else
        ChildFound := True;
      end;
      if ChildFound then
      begin
        SetLength(Filtered, Length(Filtered) + 1);
        Filtered[High(Filtered)] := Result[I];
      end;
    end;
    Result := Filtered;
  end;
end;

function TElement.FindAllPathNs(const Path: string;
  const NsNames, NsValues: TStringArray): TElementArray;
var
  Steps: TPathSteps;
  Current, Next, Cands, Group: TElementArray;
  C, I, K: Integer;
  Step: TPathStep;
begin
  ParsePathSteps(Path, Steps);
  Current := nil;
  SetLength(Current, 1);
  Current[0] := Self;
  for I := 0 to High(Steps) do
  begin
    Step := Steps[I];
    Next := nil;
    if Step.IsEmptyStep then
    begin
      Current := nil;
      Break;
    end;
    for C := 0 to High(Current) do
    begin
      Cands := nil;
      if Step.IsSelf then
      begin
        SetLength(Cands, 1);
        Cands[0] := Current[C];
      end
      else if Step.Descendant then
        CollectDescendants(Current[C], Cands, Step.Tag,
          NsNames, NsValues, False)
      else
      begin
        for K := 0 to Current[C].Len - 1 do
          if StepTagMatches(Current[C].ChildAt(K), Step.Tag,
            NsNames, NsValues) then
          begin
            SetLength(Cands, Length(Cands) + 1);
            Cands[High(Cands)] := Current[C].ChildAt(K);
          end;
      end;
      Group := ApplyPredicates(Cands, Step, NsNames, NsValues);
      if Length(Group) > 0 then
      begin
        SetLength(Next, Length(Next) + Length(Group));
        Move(Group[0], Next[Length(Next) - Length(Group)],
          Length(Group) * SizeOf(TElement));
      end;
    end;
    Current := Next;
  end;
  Result := Current;
end;

function TElement.FindAllPath(const Path: string): TElementArray;
var
  Empty: TStringArray;
begin
  Empty := nil;
  Result := FindAllPathNs(Path, Empty, Empty);
end;

function TElement.FindPathNs(const Path: string;
  const NsNames, NsValues: TStringArray): TElement;
var
  All: TElementArray;
begin
  All := FindAllPathNs(Path, NsNames, NsValues);
  if Length(All) = 0 then
    Result := nil
  else
    Result := All[0];
end;

function TElement.FindPath(const Path: string): TElement;
var
  Empty: TStringArray;
begin
  Empty := nil;
  Result := FindPathNs(Path, Empty, Empty);
end;

function TElement.FindText(const Path: string;
  const Default: string = ''): string;
var
  Found: TElement;
begin
  Found := FindPath(Path);
  if Found = nil then
    Result := Default
  else
    Result := Found.Text;
end;

function TElement.IterAll(const TagFilter: string = '*'): TElementArray;
var
  Empty: TStringArray;
begin
  Empty := nil;
  Result := nil;
  CollectDescendants(Self, Result, TagFilter, Empty, Empty, True);
end;

end.
