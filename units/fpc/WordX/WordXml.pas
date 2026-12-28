unit WordXml;

{ WordXml - the XML trees inside of a Word document.

  A part of WordX; see there. The tree keeps the prefixes of the names and
  the order of the attributes, and is written the way lxml writes it, so
  that a file changes only where the program changes it.

  A node is named by its prefix and name, such as 'w:p', whatever prefix
  the file uses for that namespace. Names of other namespaces are
  '(uri)name' with curly brackets.

  Own code. What it does follows lxml 6.2 (BSD), as far as the package
  python-docx uses it: xmlchemy.py and ns.py of python-docx 1.2.0 (MIT; see
  NOTICE.md and LICENSE-python-docx.txt) and the blank text that libxml2
  leaves out.

  Adaptations:
  - A tree owns all its nodes until it is freed, also those that were taken
    out of it.
  - A document type is an error: files of this kind must not have one.
    UTF-8 and UTF-16 are the encodings that they may have.
  - In names all characters beyond ASCII are letters. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyStr;

type
  { InvalidXmlError, and a text that is not XML }
  EWordXmlError = class(EPyValueError);

  TWordXml = class;
  TWordNode = class;
  TWordNodes = array of TWordNode;

  { an object that stands for a node, such as a paragraph; it lives as long
    as the node }
  TWordProxy = class
  private
    FElement: TWordNode;
  protected
    { from now on for another one }
    procedure StandFor(AElement: TWordNode);
  public
    constructor Create(AElement: TWordNode); virtual;
    property Element: TWordNode read FElement;
  end;
  TWordProxyClass = class of TWordProxy;

  TWordAttribute = record
    { with the usual prefix, and with the one of the file }
    Name: string;
    Uri, Prefix, Local: string;
    Value: string;
  end;

  TWordNamespace = record
    Prefix, Uri: string;
  end;

  TWordNodeKind = (nkElement, nkComment, nkInstruction);

  TWordNode = class
  private
    FTree: TWordXml;
    FKind: TWordNodeKind;
    FTag, FUri, FPrefix, FLocal: string;
    FAttributes: array of TWordAttribute;
    FSpaces: array of TWordNamespace;
    FParent, FFirst, FLast, FNext, FPrevious: TWordNode;
    FText, FTail: string;
    FHasText: Boolean;
    FProxies: array of TWordProxy;
    procedure SetText(const Value: string);
    function IndexOfAttribute(const Name: string): Integer;
    function SpaceAbove(const Uri: string; ForAttribute: Boolean;
      out Prefix: string): Boolean;
    function UriOfPrefix(const Prefix: string; out Uri: string): Boolean;
    function PrefixFor(const Uri: string; ForAttribute: Boolean): string;
    procedure Link(Child, Before: TWordNode);
    procedure Unlink;
    procedure NeedsParent;
    procedure FixSpaces;
    procedure WriteTo(var B: TStringBuilder; WithTail: Boolean);
  public
    destructor Destroy; override;
    { the child elements }
    function Count: Integer;
    { the first child with this name, or nil }
    function Find(const Tag: string): TWordNode;
    function FindAll(const Tag: string): TWordNodes; overload;
    function FindAll(const Tags: array of string): TWordNodes; overload;
    { all below, in the order of the text }
    function Descendants(const Tag: string): TWordNodes;
    function Root: TWordNode;
    { the nearest one above, or nil }
    function Ancestor(const Tag: string): TWordNode;
    { the elements beside this one, of any name for '' }
    function NextElement(const Tag: string = ''): TWordNode;
    function PreviousElement(const Tag: string = ''): TWordNode;
    function FirstElement: TWordNode;

    function Has(const Name: string): Boolean;
    function Get(const Name: string; const Default: string = ''): string;
    procedure Put(const Name, Value: string);
    procedure Drop(const Name: string);
    procedure ClearAttributes;
    function AttributeCount: Integer;
    function Attribute(Index: Integer): TWordAttribute;

    procedure Append(Child: TWordNode);
    procedure InsertFirst(Child: TWordNode);
    { beside this one }
    procedure AddBefore(Other: TWordNode);
    procedure AddAfter(Other: TWordNode);
    procedure Remove(Child: TWordNode);
    procedure RemoveAll(const Tag: string);
    { all children except those with this name }
    procedure ClearExcept(const Tag: string);
    { Child before the first of the elements that come after it in Order,
      which is a list of names with blanks in between }
    procedure InsertInOrder(Child: TWordNode; const Order: string);
    function Add(const Tag: string; const Order: string = ''): TWordNode;
    function GetOrAdd(const Tag: string; const Order: string = ''):
      TWordNode;
    { a copy that stands alone }
    function Clone: TWordNode;

    { the element as a text }
    function Xml: string;
    { the object of this class for the node; always the same one }
    function Proxy(AClass: TWordProxyClass): TWordProxy;

    property Tree: TWordXml read FTree;
    property Kind: TWordNodeKind read FKind;
    property Tag: string read FTag;
    property Uri: string read FUri;
    property Parent: TWordNode read FParent;
    { up to the first child; setting it to '' makes <a></a> of <a/> }
    property Text: string read FText write SetText;
    property HasText: Boolean read FHasText;
    { after the element }
    property Tail: string read FTail;
  end;

  TWordXml = class
  private
    FNodes: TFPList;
    FRoot: TWordNode;
    FOwner: TObject;
    FSpaceCount: Integer;
    { while a text is read }
    FAt, FTop: TWordNode;
    FPending: string;
    FKeep, FMixed: array of Boolean;
    FWritten: Boolean;
    function NewRaw(AKind: TWordNodeKind): TWordNode;
    function NextSpace: string;
    procedure FlushText(ClosesTag: Boolean);
    procedure AddText(const S: string);
    procedure OnStart(const Name: string; const Attrs: TStringArray);
    procedure OnEnd;
    procedure OnData(const Data: string);
    procedure OnCdata(const Data: string);
    procedure OnComment(const Data: string);
    procedure OnInstruction(const Target, Data: string);
    procedure Attach(Node: TWordNode);
  public
    { Owner is for the user of the tree }
    constructor Create(const Data: RawByteString; AOwner: TObject = nil);
    destructor Destroy; override;
    { an element that stands alone; the prefix is one of the known ones }
    function NewNode(const Tag: string): TWordNode;
    { a text with one element on the outside, as a node that stands
      alone }
    function Parse(const Data: RawByteString): TWordNode;
    { the whole file }
    function Serialize: string;
    property Root: TWordNode read FRoot;
    property Owner: TObject read FOwner;
  end;

{ the namespace of a prefix such as 'w'; EPyKeyError if it is unknown }
function NamespaceOf(const Prefix: string): string;
{ xmlns:w="..." for each of the prefixes }
function Declarations(const Prefixes: array of string): string;
{ & < > and " }
function EscapeAttribute(const S: string): string;

implementation

const
  SPACES: array[0..17] of TWordNamespace = (
    (Prefix: 'w'; Uri: 'http://schemas.openxmlformats.org/' +
      'wordprocessingml/2006/main'),
    (Prefix: 'r'; Uri: 'http://schemas.openxmlformats.org/' +
      'officeDocument/2006/relationships'),
    (Prefix: 'a'; Uri: 'http://schemas.openxmlformats.org/' +
      'drawingml/2006/main'),
    (Prefix: 'pic'; Uri: 'http://schemas.openxmlformats.org/' +
      'drawingml/2006/picture'),
    (Prefix: 'wp'; Uri: 'http://schemas.openxmlformats.org/' +
      'drawingml/2006/wordprocessingDrawing'),
    (Prefix: 'w14'; Uri: 'http://schemas.microsoft.com/' +
      'office/word/2010/wordml'),
    (Prefix: 'xml'; Uri: 'http://www.w3.org/XML/1998/namespace'),
    (Prefix: 'm'; Uri: 'http://schemas.openxmlformats.org/' +
      'officeDocument/2006/math'),
    (Prefix: 'c'; Uri: 'http://schemas.openxmlformats.org/' +
      'drawingml/2006/chart'),
    (Prefix: 'cp'; Uri: 'http://schemas.openxmlformats.org/' +
      'package/2006/metadata/core-properties'),
    (Prefix: 'dc'; Uri: 'http://purl.org/dc/elements/1.1/'),
    (Prefix: 'dcmitype'; Uri: 'http://purl.org/dc/dcmitype/'),
    (Prefix: 'dcterms'; Uri: 'http://purl.org/dc/terms/'),
    (Prefix: 'dgm'; Uri: 'http://schemas.openxmlformats.org/' +
      'drawingml/2006/diagram'),
    (Prefix: 'sl'; Uri: 'http://schemas.openxmlformats.org/' +
      'schemaLibrary/2006/main'),
    (Prefix: 'xsi'; Uri: 'http://www.w3.org/2001/XMLSchema-instance'),
    (Prefix: 'ct'; Uri: 'http://schemas.openxmlformats.org/' +
      'package/2006/content-types'),
    (Prefix: 'pr'; Uri: 'http://schemas.openxmlformats.org/' +
      'package/2006/relationships'));

function NamespaceOf(const Prefix: string): string;
var
  I: Integer;
begin
  for I := 0 to High(SPACES) do
    if SPACES[I].Prefix = Prefix then
      Exit(SPACES[I].Uri);
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create('''' + Prefix + '''');
end;

function Declarations(const Prefixes: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Prefixes) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + 'xmlns:' + Prefixes[I] + '="' +
      NamespaceOf(Prefixes[I]) + '"';
  end;
end;

{ the usual name of a name in a namespace }
function UsualName(const Uri, Local: string): string;
var
  I: Integer;
begin
  if Uri = '' then
    Exit(Local);
  for I := 0 to High(SPACES) do
    if SPACES[I].Uri = Uri then
      Exit(SPACES[I].Prefix + ':' + Local);
  Result := '{' + Uri + '}' + Local;
end;

procedure SplitName(const Name: string; out Uri, Local: string);
var
  P: Integer;
begin
  Uri := '';
  Local := Name;
  if (Name <> '') and (Name[1] = '{') then
  begin
    P := System.Pos('}', Name);
    Uri := System.Copy(Name, 2, P - 2);
    Local := System.Copy(Name, P + 1, Length(Name));
    Exit;
  end;
  P := System.Pos(':', Name);
  if P = 0 then
    Exit;
  Uri := NamespaceOf(System.Copy(Name, 1, P - 1));
  Local := System.Copy(Name, P + 1, Length(Name));
end;

procedure WriteEscaped(var B: TStringBuilder; const S: string;
  InAttribute: Boolean);
var
  I, Start: Integer;
  R: string;
begin
  Start := 1;
  for I := 1 to Length(S) do
  begin
    R := '';
    case S[I] of
      '&': R := '&amp;';
      '<': R := '&lt;';
      '>': R := '&gt;';
      #13: R := '&#13;';
      '"':
        if InAttribute then
          R := '&quot;';
      #9:
        if InAttribute then
          R := '&#9;';
      #10:
        if InAttribute then
          R := '&#10;';
    end;
    if R = '' then
      Continue;
    if I > Start then
      PyTypes.SBAppend(B, System.Copy(S, Start, I - Start));
    PyTypes.SBAppend(B, R);
    Start := I + 1;
  end;
  if Start = 1 then
    PyTypes.SBAppend(B, S)
  else if Start <= Length(S) then
    PyTypes.SBAppend(B, System.Copy(S, Start, Length(S)));
end;

function EscapeAttribute(const S: string): string;
var
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  WriteEscaped(B, S, True);
  Result := PyTypes.SBToString(B);
end;

{ ---- TWordProxy ---- }

procedure TWordProxy.StandFor(AElement: TWordNode);
begin
  FElement := AElement;
end;

constructor TWordProxy.Create(AElement: TWordNode);
begin
  inherited Create;
  FElement := AElement;
end;

{ ---- TWordNode ---- }

destructor TWordNode.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FProxies) do
    FProxies[I].Free;
  inherited Destroy;
end;

function TWordNode.Proxy(AClass: TWordProxyClass): TWordProxy;
var
  I: Integer;
begin
  for I := 0 to High(FProxies) do
    if FProxies[I].ClassType = AClass then
      Exit(FProxies[I]);
  Result := AClass.Create(Self);
  SetLength(FProxies, Length(FProxies) + 1);
  FProxies[High(FProxies)] := Result;
end;

{ what lxml says to a text that XML cannot have }
procedure NeedsPlainText(const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if S[I] in [#0..#8, #11, #12, #14..#31] then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('All strings must be XML compatible: ' +
        'Unicode or ASCII, no NULL bytes or control characters');
end;

procedure TWordNode.SetText(const Value: string);
begin
  NeedsPlainText(Value);
  FText := Value;
  FHasText := True;
end;

function TWordNode.FirstElement: TWordNode;
begin
  Result := FFirst;
  while (Result <> nil) and (Result.FKind <> nkElement) do
    Result := Result.FNext;
end;

function TWordNode.NextElement(const Tag: string): TWordNode;
begin
  Result := FNext;
  while (Result <> nil) and ((Result.FKind <> nkElement) or
    ((Tag <> '') and (Result.FTag <> Tag))) do
    Result := Result.FNext;
end;

function TWordNode.PreviousElement(const Tag: string): TWordNode;
begin
  Result := FPrevious;
  while (Result <> nil) and ((Result.FKind <> nkElement) or
    ((Tag <> '') and (Result.FTag <> Tag))) do
    Result := Result.FPrevious;
end;

function TWordNode.Count: Integer;
var
  N: TWordNode;
begin
  Result := 0;
  N := FirstElement;
  while N <> nil do
  begin
    Inc(Result);
    N := N.NextElement;
  end;
end;

function TWordNode.Find(const Tag: string): TWordNode;
begin
  Result := FFirst;
  while (Result <> nil) and (Result.FTag <> Tag) do
    Result := Result.FNext;
end;

function TWordNode.FindAll(const Tag: string): TWordNodes;
begin
  Result := FindAll([Tag]);
end;

function TWordNode.FindAll(const Tags: array of string): TWordNodes;
var
  N: TWordNode;
  I, Found: Integer;
begin
  Result := nil;
  Found := 0;
  N := FFirst;
  while N <> nil do
  begin
    for I := 0 to High(Tags) do
      if N.FTag = Tags[I] then
      begin
        if Found = Length(Result) then
          SetLength(Result, 2 * Found + 4);
        Result[Found] := N;
        Inc(Found);
        Break;
      end;
    N := N.FNext;
  end;
  SetLength(Result, Found);
end;

function TWordNode.Descendants(const Tag: string): TWordNodes;
var
  N: TWordNode;
  Found: Integer;
begin
  Result := nil;
  Found := 0;
  N := FFirst;
  while N <> nil do
  begin
    if (N.FKind = nkElement) and ((Tag = '') or (N.FTag = Tag)) then
    begin
      if Found = Length(Result) then
        SetLength(Result, 2 * Found + 4);
      Result[Found] := N;
      Inc(Found);
    end;
    if N.FFirst <> nil then
      N := N.FFirst
    else
    begin
      while (N <> Self) and (N.FNext = nil) do
        N := N.FParent;
      if N = Self then
        Break;
      N := N.FNext;
    end;
  end;
  SetLength(Result, Found);
end;

function TWordNode.Root: TWordNode;
begin
  Result := Self;
  while Result.FParent <> nil do
    Result := Result.FParent;
end;

function TWordNode.Ancestor(const Tag: string): TWordNode;
begin
  Result := FParent;
  while (Result <> nil) and (Result.FTag <> Tag) do
    Result := Result.FParent;
end;

{ ---- attributes ---- }

function TWordNode.IndexOfAttribute(const Name: string): Integer;
begin
  Result := High(FAttributes);
  while (Result >= 0) and (FAttributes[Result].Name <> Name) do
    Dec(Result);
end;

function TWordNode.Has(const Name: string): Boolean;
begin
  Result := IndexOfAttribute(Name) >= 0;
end;

function TWordNode.Get(const Name, Default: string): string;
var
  I: Integer;
begin
  I := IndexOfAttribute(Name);
  if I < 0 then
    Result := Default
  else
    Result := FAttributes[I].Value;
end;

procedure TWordNode.Put(const Name, Value: string);
var
  I: Integer;
  Space, Local: string;
begin
  NeedsPlainText(Value);
  I := IndexOfAttribute(Name);
  if I < 0 then
  begin
    SplitName(Name, Space, Local);
    I := Length(FAttributes);
    SetLength(FAttributes, I + 1);
    FAttributes[I].Name := Name;
    FAttributes[I].Uri := Space;
    FAttributes[I].Local := Local;
    FAttributes[I].Prefix := '';
    if Space <> '' then
      FAttributes[I].Prefix := PrefixFor(Space, True);
  end;
  FAttributes[I].Value := Value;
end;

procedure TWordNode.Drop(const Name: string);
var
  I, J: Integer;
begin
  I := IndexOfAttribute(Name);
  if I < 0 then
    Exit;
  for J := I to High(FAttributes) - 1 do
    FAttributes[J] := FAttributes[J + 1];
  SetLength(FAttributes, Length(FAttributes) - 1);
end;

procedure TWordNode.ClearAttributes;
begin
  FAttributes := nil;
end;

function TWordNode.AttributeCount: Integer;
begin
  Result := Length(FAttributes);
end;

function TWordNode.Attribute(Index: Integer): TWordAttribute;
begin
  Result := FAttributes[Index];
end;

{ ---- namespaces ---- }

function TWordNode.UriOfPrefix(const Prefix: string;
  out Uri: string): Boolean;
var
  N: TWordNode;
  I: Integer;
begin
  Uri := '';
  if Prefix = 'xml' then
  begin
    Uri := NamespaceOf('xml');
    Exit(True);
  end;
  N := Self;
  while N <> nil do
  begin
    for I := 0 to High(N.FSpaces) do
      if N.FSpaces[I].Prefix = Prefix then
      begin
        Uri := N.FSpaces[I].Uri;
        Exit(True);
      end;
    N := N.FParent;
  end;
  Result := False;
end;

{ xmlSearchNsByHref: the prefix that a namespace has here }
function TWordNode.SpaceAbove(const Uri: string; ForAttribute: Boolean;
  out Prefix: string): Boolean;
var
  N: TWordNode;
  I: Integer;
  Seen: string;
begin
  Prefix := '';
  if Uri = NamespaceOf('xml') then
  begin
    Prefix := 'xml';
    Exit(True);
  end;
  N := Self;
  while N <> nil do
  begin
    for I := 0 to High(N.FSpaces) do
      if (N.FSpaces[I].Uri = Uri) and
        (not ForAttribute or (N.FSpaces[I].Prefix <> '')) then
        { another namespace may have taken the prefix in between }
        if UriOfPrefix(N.FSpaces[I].Prefix, Seen) and (Seen = Uri) then
        begin
          Prefix := N.FSpaces[I].Prefix;
          Exit(True);
        end;
    N := N.FParent;
  end;
  Result := False;
end;

{ _findOrBuildNs }
function TWordNode.PrefixFor(const Uri: string;
  ForAttribute: Boolean): string;
var
  Seen: string;
begin
  if SpaceAbove(Uri, ForAttribute, Result) then
    Exit;
  if Uri = NamespaceOf('xsi') then
    Result := 'xsi'
  else if Uri = NamespaceOf('dc') then
    Result := 'dc'
  else
    Result := FTree.NextSpace;
  while UriOfPrefix(Result, Seen) do
    Result := FTree.NextSpace;
  SetLength(FSpaces, Length(FSpaces) + 1);
  FSpaces[High(FSpaces)].Prefix := Result;
  FSpaces[High(FSpaces)].Uri := Uri;
end;

{ moveNodeToDocument: a declaration that is there above is not needed in
  the node any more }
procedure TWordNode.FixSpaces;
var
  I, J, N: Integer;
  Prefix, Seen: string;
  Child: TWordNode;
begin
  if FParent <> nil then
  begin
    N := 0;
    for I := 0 to High(FSpaces) do
      if not FParent.SpaceAbove(FSpaces[I].Uri, False, Prefix) then
      begin
        FSpaces[N] := FSpaces[I];
        Inc(N);
      end;
    SetLength(FSpaces, N);
  end;
  if FKind = nkElement then
  begin
    if (FUri <> '') and
      not (UriOfPrefix(FPrefix, Seen) and (Seen = FUri)) then
      FPrefix := PrefixFor(FUri, False);
    for J := 0 to High(FAttributes) do
      if (FAttributes[J].Uri <> '') and
        not (UriOfPrefix(FAttributes[J].Prefix, Seen) and
        (Seen = FAttributes[J].Uri)) then
        FAttributes[J].Prefix := PrefixFor(FAttributes[J].Uri, True);
  end;
  Child := FFirst;
  while Child <> nil do
  begin
    Child.FixSpaces;
    Child := Child.FNext;
  end;
end;

{ ---- changes ---- }

procedure TWordNode.Unlink;
begin
  if FParent = nil then
    Exit;
  if FPrevious <> nil then
    FPrevious.FNext := FNext
  else
    FParent.FFirst := FNext;
  if FNext <> nil then
    FNext.FPrevious := FPrevious
  else
    FParent.FLast := FPrevious;
  FParent := nil;
  FNext := nil;
  FPrevious := nil;
end;

{ Child into this element, before Before or at the end }
procedure TWordNode.Link(Child, Before: TWordNode);
begin
  Child.Unlink;
  Child.FParent := Self;
  Child.FNext := Before;
  if Before <> nil then
  begin
    Child.FPrevious := Before.FPrevious;
    Before.FPrevious := Child;
  end
  else
  begin
    Child.FPrevious := FLast;
    FLast := Child;
  end;
  if Child.FPrevious <> nil then
    Child.FPrevious.FNext := Child
  else
    FFirst := Child;
end;

procedure TWordNode.Append(Child: TWordNode);
begin
  Link(Child, nil);
  Child.FixSpaces;
end;

procedure TWordNode.InsertFirst(Child: TWordNode);
begin
  Link(Child, FFirst);
  Child.FixSpaces;
end;

procedure TWordNode.NeedsParent;
begin
  if FParent = nil then
    { DOWNPORT: raise -> error code }
    raise EWordXmlError.Create('nothing can stand beside <' + FTag +
      '>, which is not in a document');
end;

procedure TWordNode.AddBefore(Other: TWordNode);
begin
  NeedsParent;
  FParent.Link(Other, Self);
  Other.FixSpaces;
end;

procedure TWordNode.AddAfter(Other: TWordNode);
begin
  NeedsParent;
  FParent.Link(Other, FNext);
  Other.FixSpaces;
end;

procedure TWordNode.Remove(Child: TWordNode);
var
  Spaces: array of TWordNamespace;
  Prefix, Seen: string;
  I, N: Integer;

  { what the piece needs from above }
  procedure Collect(Node: TWordNode);
  var
    K: Integer;
    C: TWordNode;

    procedure Need(const APrefix, AUri: string);
    var
      M: Integer;
      Seen: string;
    begin
      if (AUri = '') or (APrefix = 'xml') then
        Exit;
      for M := 0 to N - 1 do
        if Spaces[M].Prefix = APrefix then
          Exit;
      if not UriOfPrefix(APrefix, Seen) then
        Exit;
      SetLength(Spaces, N + 1);
      Spaces[N].Prefix := APrefix;
      Spaces[N].Uri := Seen;
      Inc(N);
    end;

  begin
    Need(Node.FPrefix, Node.FUri);
    for K := 0 to High(Node.FAttributes) do
      Need(Node.FAttributes[K].Prefix, Node.FAttributes[K].Uri);
    C := Node.FFirst;
    while C <> nil do
    begin
      Collect(C);
      C := C.FNext;
    end;
  end;

begin
  if Child.FParent <> Self then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Element is not a child of this node.');
  Spaces := nil;
  N := 0;
  Collect(Child);
  Child.Unlink;
  for I := 0 to N - 1 do
  begin
    Prefix := Spaces[I].Prefix;
    if Child.UriOfPrefix(Prefix, Seen) then
      Continue;
    SetLength(Child.FSpaces, Length(Child.FSpaces) + 1);
    Child.FSpaces[High(Child.FSpaces)] := Spaces[I];
  end;
end;

procedure TWordNode.RemoveAll(const Tag: string);
var
  N, Next: TWordNode;
begin
  N := FFirst;
  while N <> nil do
  begin
    Next := N.FNext;
    if N.FTag = Tag then
      Remove(N);
    N := Next;
  end;
end;

procedure TWordNode.ClearExcept(const Tag: string);
var
  N, Next: TWordNode;
begin
  N := FFirst;
  while N <> nil do
  begin
    Next := N.FNext;
    if (N.FKind = nkElement) and (N.FTag <> Tag) then
      Remove(N);
    N := Next;
  end;
end;

procedure TWordNode.InsertInOrder(Child: TWordNode; const Order: string);
var
  P, Q: Integer;
  Next: TWordNode;
begin
  P := 1;
  if Order <> '' then
  begin
    Q := System.Pos(' ' + Child.FTag + ' ', ' ' + Order + ' ');
    { a name that is not in the list comes before all of them }
    if Q > 0 then
      P := Q + Length(Child.FTag) + 1;
  end;
  while P <= Length(Order) do
  begin
    Q := P;
    while (Q <= Length(Order)) and (Order[Q] <> ' ') do
      Inc(Q);
    Next := Find(System.Copy(Order, P, Q - P));
    if Next <> nil then
    begin
      Next.AddBefore(Child);
      Exit;
    end;
    P := Q + 1;
  end;
  Append(Child);
end;

function TWordNode.Add(const Tag, Order: string): TWordNode;
begin
  Result := FTree.NewNode(Tag);
  InsertInOrder(Result, Order);
end;

function TWordNode.GetOrAdd(const Tag, Order: string): TWordNode;
begin
  Result := Find(Tag);
  if Result = nil then
    Result := Add(Tag, Order);
end;

function TWordNode.Clone: TWordNode;

  function Copied(Node: TWordNode): TWordNode;
  var
    C: TWordNode;
  begin
    Result := FTree.NewRaw(Node.FKind);
    Result.FTag := Node.FTag;
    Result.FUri := Node.FUri;
    Result.FPrefix := Node.FPrefix;
    Result.FLocal := Node.FLocal;
    Result.FAttributes := System.Copy(Node.FAttributes);
    Result.FSpaces := System.Copy(Node.FSpaces);
    Result.FText := Node.FText;
    Result.FHasText := Node.FHasText;
    Result.FTail := Node.FTail;
    C := Node.FFirst;
    while C <> nil do
    begin
      Result.Link(Copied(C), nil);
      C := C.FNext;
    end;
  end;

var
  N: TWordNode;
  I, J: Integer;
  Known: Boolean;
begin
  Result := Copied(Self);
  { it stands alone, so it takes along what is declared above }
  N := FParent;
  while N <> nil do
  begin
    for I := 0 to High(N.FSpaces) do
    begin
      Known := False;
      for J := 0 to High(Result.FSpaces) do
        Known := Known or
          (Result.FSpaces[J].Prefix = N.FSpaces[I].Prefix);
      if Known then
        Continue;
      SetLength(Result.FSpaces, Length(Result.FSpaces) + 1);
      Result.FSpaces[High(Result.FSpaces)] := N.FSpaces[I];
    end;
    N := N.FParent;
  end;
end;

{ ---- writing ---- }

procedure TWordNode.WriteTo(var B: TStringBuilder; WithTail: Boolean);
var
  I: Integer;
  Name: string;
  C: TWordNode;
begin
  case FKind of
    nkComment: PyTypes.SBAppend(B, '<!--' + FText + '-->');
    nkInstruction:
      begin
        PyTypes.SBAppend(B, '<?' + FLocal);
        if FText <> '' then
          PyTypes.SBAppend(B, ' ' + FText);
        PyTypes.SBAppend(B, '?>');
      end;
  else
    Name := FLocal;
    if FPrefix <> '' then
      Name := FPrefix + ':' + FLocal;
    PyTypes.SBAppend(B, '<' + Name);
    for I := 0 to High(FSpaces) do
    begin
      if FSpaces[I].Prefix = '' then
        PyTypes.SBAppend(B, ' xmlns="')
      else
        PyTypes.SBAppend(B, ' xmlns:' + FSpaces[I].Prefix + '="');
      WriteEscaped(B, FSpaces[I].Uri, True);
      PyTypes.SBAppendChar(B, '"');
    end;
    for I := 0 to High(FAttributes) do
    begin
      PyTypes.SBAppendChar(B, ' ');
      if FAttributes[I].Prefix <> '' then
        PyTypes.SBAppend(B, FAttributes[I].Prefix + ':');
      PyTypes.SBAppend(B, FAttributes[I].Local + '="');
      WriteEscaped(B, FAttributes[I].Value, True);
      PyTypes.SBAppendChar(B, '"');
    end;
    if (FFirst = nil) and not FHasText then
      PyTypes.SBAppend(B, '/>')
    else
    begin
      PyTypes.SBAppendChar(B, '>');
      WriteEscaped(B, FText, False);
      C := FFirst;
      while C <> nil do
      begin
        C.WriteTo(B, True);
        C := C.FNext;
      end;
      PyTypes.SBAppend(B, '</' + Name + '>');
    end;
  end;
  if WithTail then
    WriteEscaped(B, FTail, False);
end;

function TWordNode.Xml: string;
var
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  WriteTo(B, False);
  Result := PyTypes.SBToString(B);
end;

{ ---- TWordXml ---- }

constructor TWordXml.Create(const Data: RawByteString; AOwner: TObject);
begin
  inherited Create;
  FNodes := TFPList.Create;
  FOwner := AOwner;
  FRoot := Parse(Data);
end;

destructor TWordXml.Destroy;
var
  I: Integer;
begin
  if FNodes <> nil then
    for I := 0 to FNodes.Count - 1 do
      TWordNode(FNodes[I]).Free;
  FNodes.Free;
  inherited Destroy;
end;

function TWordXml.NewRaw(AKind: TWordNodeKind): TWordNode;
begin
  Result := TWordNode.Create;
  Result.FTree := Self;
  Result.FKind := AKind;
  FNodes.Add(Result);
end;

function TWordXml.NextSpace: string;
begin
  Result := 'ns' + IntToStr(FSpaceCount);
  Inc(FSpaceCount);
end;

function TWordXml.NewNode(const Tag: string): TWordNode;
var
  P: Integer;
begin
  Result := NewRaw(nkElement);
  Result.FTag := Tag;
  SplitName(Tag, Result.FUri, Result.FLocal);
  P := System.Pos(':', Tag);
  Result.FPrefix := System.Copy(Tag, 1, P - 1);
  SetLength(Result.FSpaces, 1);
  Result.FSpaces[0].Prefix := Result.FPrefix;
  Result.FSpaces[0].Uri := Result.FUri;
end;

function TWordXml.Serialize: string;
var
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  PyTypes.SBAppend(B,
    '<?xml version=''1.0'' encoding=''UTF-8'' standalone=''yes''?>'#10);
  FRoot.WriteTo(B, False);
  Result := PyTypes.SBToString(B);
end;

{ ---- reading ---- }

function IsBlank(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if not (S[I] in [' ', #9, #10, #13]) then
      Exit(False);
  Result := True;
end;

{ the text since the last tag. Blanks between tags are left out as
  libxml2 does it (areBlanks): not in an element that has text before,
  but text of references alone does not count, unless it comes first. }
procedure TWordXml.FlushText(ClosesTag: Boolean);
var
  S: string;
  Top: Integer;
begin
  S := FPending;
  FPending := '';
  Top := High(FKeep);
  if (S = '') or (FAt = nil) then
    Exit;
  if IsBlank(S) and not FKeep[Top] and not FMixed[Top] and
    not (ClosesTag and (FAt.FFirst = nil)) and not FAt.FHasText then
  begin
    FWritten := False;
    Exit;
  end;
  if FWritten then
    FMixed[Top] := True;
  FWritten := False;
  AddText(S);
end;

procedure TWordXml.AddText(const S: string);
begin
  if FAt.FLast = nil then
    FAt.Text := FAt.FText + S
  else
    FAt.FLast.FTail := FAt.FLast.FTail + S;
end;

procedure TWordXml.Attach(Node: TWordNode);
begin
  if FAt <> nil then
    FAt.Link(Node, nil);
end;

{ may this be the name of a namespace? }
function IsAddress(const S: string): Boolean;
var
  I: Integer;
begin
  Result := System.Pos(':', S) <> 1;
  for I := 1 to Length(S) do
    if S[I] in [#0..' ', '<', '>', '"', '{', '}', '|', '\', '^', '`'] then
      Result := False;
end;

procedure TWordXml.OnStart(const Name: string; const Attrs: TStringArray);
var
  N: TWordNode;
  I, P, Count: Integer;
  Key: string;
  Keep: Boolean;
  Seen: Boolean;
begin
  FlushText(False);
  N := NewRaw(nkElement);
  if FAt = nil then
    FTop := N
  else
    Attach(N);
  Keep := (Length(FKeep) > 0) and FKeep[High(FKeep)];
  Count := 0;
  SetLength(N.FAttributes, Length(Attrs) div 2);
  I := 0;
  while I < High(Attrs) do
  begin
    Key := Attrs[I];
    if (Key = 'xmlns') or PyStr.StartsWith(Key, 'xmlns:') then
    begin
      P := Length(N.FSpaces);
      SetLength(N.FSpaces, P + 1);
      N.FSpaces[P].Prefix := System.Copy(Key, 7, Length(Key));
      N.FSpaces[P].Uri := Attrs[I + 1];
      if (Attrs[I + 1] = '') and (Key <> 'xmlns') or
        not IsAddress(Attrs[I + 1]) then
        { DOWNPORT: raise -> error code }
        raise EWordXmlError.Create(Key + ': ''' + Attrs[I + 1] +
          ''' is not a valid URI');
    end
    else
    begin
      P := System.Pos(':', Key);
      N.FAttributes[Count].Prefix := System.Copy(Key, 1, P - 1);
      N.FAttributes[Count].Local := System.Copy(Key, P + 1, Length(Key));
      N.FAttributes[Count].Value := Attrs[I + 1];
      Inc(Count);
      if Key = 'xml:space' then
        Keep := Attrs[I + 1] = 'preserve';
    end;
    Inc(I, 2);
  end;
  SetLength(N.FAttributes, Count);
  for I := 0 to Count - 1 do
  begin
    if N.FAttributes[I].Prefix <> '' then
    begin
      Seen := N.UriOfPrefix(N.FAttributes[I].Prefix, Key);
      if not Seen then
        { DOWNPORT: raise -> error code }
        raise EWordXmlError.Create('Namespace prefix ' +
          N.FAttributes[I].Prefix + ' is not defined');
      N.FAttributes[I].Uri := Key;
    end;
    N.FAttributes[I].Name := UsualName(N.FAttributes[I].Uri,
      N.FAttributes[I].Local);
  end;
  P := System.Pos(':', Name);
  N.FPrefix := System.Copy(Name, 1, P - 1);
  N.FLocal := System.Copy(Name, P + 1, Length(Name));
  Seen := N.UriOfPrefix(N.FPrefix, Key);
  if not Seen and (N.FPrefix <> '') then
    { DOWNPORT: raise -> error code }
    raise EWordXmlError.Create('Namespace prefix ' + N.FPrefix +
      ' is not defined');
  N.FUri := Key;
  N.FTag := UsualName(N.FUri, N.FLocal);
  FAt := N;
  SetLength(FKeep, Length(FKeep) + 1);
  FKeep[High(FKeep)] := Keep;
  SetLength(FMixed, Length(FKeep));
  FMixed[High(FMixed)] := False;
  FWritten := False;
end;

procedure TWordXml.OnEnd;
begin
  FlushText(True);
  FAt := FAt.FParent;
  SetLength(FKeep, Length(FKeep) - 1);
  SetLength(FMixed, Length(FKeep));
  FWritten := False;
end;

procedure TWordXml.OnData(const Data: string);
begin
  FPending := FPending + Data;
end;

{ which is kept also if it is blank }
procedure TWordXml.OnCdata(const Data: string);
begin
  FlushText(False);
  if Data <> '' then
    AddText(Data);
end;

procedure TWordXml.OnComment(const Data: string);
var
  N: TWordNode;
begin
  if FAt = nil then
    Exit;
  FlushText(False);
  N := NewRaw(nkComment);
  N.Text := Data;
  Attach(N);
end;

procedure TWordXml.OnInstruction(const Target, Data: string);
var
  N: TWordNode;
begin
  if FAt = nil then
    Exit;
  FlushText(False);
  N := NewRaw(nkInstruction);
  N.FLocal := Target;
  N.Text := Data;
  Attach(N);
end;

{ ---- reading ---- }

type
  { a strict reader of XML; what it finds goes to the tree }
  TXmlScan = class
  private
    FTree: TWordXml;
    FText: string;
    { the place in it }
    FPos: Integer;
    FOpen: TStringArray;
    FDepth: Integer;
    procedure Fail(const What: string);
    function At(const S: string): Boolean;
    function UpTo(const Mark: string): string;
    procedure SkipBlanks;
    function ReadName: string;
    function Reference: string;
    procedure CheckText(const S: string);
    procedure ReadStart;
    procedure ReadEnd;
    procedure ReadText;
    procedure ReadInstruction;
  public
    constructor Create(ATree: TWordXml; const AText: string);
    procedure Run;
  end;

{ the text in UTF-8 with #10 at the end of lines; the mark for the encoding
  tells which one it is }
function PlainText(const Data: RawByteString): string;
var
  U: UnicodeString;
  I: Integer;
  Swapped: Boolean;
begin
  Swapped := System.Copy(Data, 1, 2) = #$FE#$FF;
  if Swapped or (System.Copy(Data, 1, 2) = #$FF#$FE) then
  begin
    U := '';
    SetLength(U, Length(Data) div 2 - 1);
    for I := 1 to Length(U) do
      if Swapped then
        U[I] := WideChar(Ord(Data[2 * I + 1]) shl 8 or Ord(Data[2 * I + 2]))
      else
        U[I] := WideChar(Ord(Data[2 * I + 2]) shl 8 or
          Ord(Data[2 * I + 1]));
    Result := UTF8Encode(U);
  end
  else if System.Copy(Data, 1, 3) = #$EF#$BB#$BF then
    Result := System.Copy(Data, 4, Length(Data))
  else
    Result := Data;
  { a string like all others, so that nothing converts it }
  SetCodePage(RawByteString(Result), DefaultSystemCodePage, False);
  if System.Pos(#13, Result) > 0 then
  begin
    Result := PyStr.Replace(Result, #13#10, #10);
    Result := PyStr.Replace(Result, #13, #10);
  end;
end;

constructor TXmlScan.Create(ATree: TWordXml; const AText: string);
begin
  inherited Create;
  FTree := ATree;
  FText := AText;
  FPos := 1;
end;

procedure TXmlScan.Fail(const What: string);
var
  I, Line, Column: Integer;
begin
  Line := 1;
  Column := 0;
  for I := 1 to FPos - 1 do
    if I <= Length(FText) then
      if FText[I] = #10 then
      begin
        Inc(Line);
        Column := 0;
      end
      else
        Inc(Column);
  { DOWNPORT: raise -> error code }
  raise EWordXmlError.Create(What + ': line ' + IntToStr(Line) +
    ', column ' + IntToStr(Column));
end;

function TXmlScan.At(const S: string): Boolean;
var
  I: Integer;
begin
  Result := FPos + Length(S) - 1 <= Length(FText);
  for I := 1 to Length(S) do
    if Result and (FText[FPos + I - 1] <> S[I]) then
      Result := False;
end;

{ the text up to a mark, which is passed over }
function TXmlScan.UpTo(const Mark: string): string;
var
  P: Integer;
begin
  P := System.Pos(Mark, FText, FPos);
  if P = 0 then
    Fail('no ' + Mark);
  Result := System.Copy(FText, FPos, P - FPos);
  FPos := P + Length(Mark);
end;

procedure TXmlScan.SkipBlanks;
begin
  while (FPos <= Length(FText)) and (FText[FPos] in [' ', #9, #10]) do
    Inc(FPos);
end;

function TXmlScan.ReadName: string;
var
  Start, Colon: Integer;
begin
  Start := FPos;
  while (FPos <= Length(FText)) and (FText[FPos] in ['A'..'Z', 'a'..'z',
    '0'..'9', '_', ':', '-', '.', #128..#255]) do
    Inc(FPos);
  Result := System.Copy(FText, Start, FPos - Start);
  { a prefix and a name, or a name }
  Colon := System.Pos(':', Result);
  if (Result = '') or (Colon = 1) or (Result[1] in ['0'..'9', '-', '.']) or
    (Colon > 0) and ((Colon = Length(Result)) or
    (Result[Colon + 1] in ['0'..'9', '-', '.']) or
    (System.Pos(':', Result, Colon + 1) > 0)) then
    Fail('not well-formed (invalid token)');
end;

{ what an & stands for }
function TXmlScan.Reference: string;
var
  Name: string;
  Code: Integer;
  Good: Boolean;
begin
  Inc(FPos);
  Name := UpTo(';');
  Result := '';
  case Name of
    'lt': Result := '<';
    'gt': Result := '>';
    'amp': Result := '&';
    'quot': Result := '"';
    'apos': Result := '''';
  else
    if System.Copy(Name, 1, 1) <> '#' then
      Fail('undefined entity');
    if System.Copy(Name, 2, 1) = 'x' then
      Good := TryStrToInt('$' + System.Copy(Name, 3, Length(Name)), Code)
    else
      Good := (System.Copy(Name, 2, 1) >= '0') and
        (System.Copy(Name, 2, 1) <= '9') and
        TryStrToInt(System.Copy(Name, 2, Length(Name)), Code);
    if not Good or not (Code in [9, 10, 13]) and (Code < 32) or
      (Code >= $D800) and (Code < $E000) or (Code = $FFFE) or
      (Code = $FFFF) or (Code > $10FFFF) then
      Fail('reference to invalid character number');
    Result := PyStr.FromCodePoints([Code]);
  end;
end;

procedure TXmlScan.CheckText(const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if (S[I] < ' ') and not (S[I] in [#9, #10]) then
      Fail('not well-formed (invalid token)');
end;

procedure TXmlScan.ReadStart;
var
  Name, Value: string;
  Attrs: TStringArray;
  Quote: Char;
  I, Start, First: Integer;
begin
  Inc(FPos);
  Name := ReadName;
  Attrs := nil;
  repeat
    Start := FPos;
    SkipBlanks;
    if (FPos > Length(FText)) or (FText[FPos] in ['>', '/']) then
      Break;
    if FPos = Start then
      Fail('not well-formed (invalid token)');
    I := Length(Attrs);
    SetLength(Attrs, I + 2);
    Attrs[I] := ReadName;
    SkipBlanks;
    if not At('=') then
      Fail('not well-formed (invalid token)');
    Inc(FPos);
    SkipBlanks;
    if not (At('"') or At('''')) then
      Fail('not well-formed (invalid token)');
    Quote := FText[FPos];
    Inc(FPos);
    Value := '';
    Start := FPos;
    First := FPos;
    while (FPos <= Length(FText)) and (FText[FPos] <> Quote) do
      case FText[FPos] of
        '<': Fail('not well-formed (invalid token)');
        '&', #9, #10:
          begin
            Value := Value + System.Copy(FText, Start, FPos - Start);
            if FText[FPos] = '&' then
              Value := Value + Reference
            else
            begin
              Value := Value + ' ';
              Inc(FPos);
            end;
            Start := FPos;
          end;
      else
        Inc(FPos);
      end;
    Value := Value + System.Copy(FText, Start, FPos - Start);
    CheckText(System.Copy(FText, First, FPos - First));
    if not At(Quote) then
      Fail('unclosed token');
    Inc(FPos);
    Attrs[I + 1] := Value;
    for Start := 0 to I div 2 - 1 do
      if Attrs[2 * Start] = Attrs[I] then
        Fail('duplicate attribute');
  until False;
  FTree.OnStart(Name, Attrs);
  if At('/>') then
  begin
    Inc(FPos, 2);
    FTree.OnEnd;
    Exit;
  end;
  if not At('>') then
    Fail('unclosed token');
  Inc(FPos);
  if FDepth = Length(FOpen) then
    SetLength(FOpen, 2 * FDepth + 16);
  FOpen[FDepth] := Name;
  Inc(FDepth);
end;

procedure TXmlScan.ReadEnd;
var
  Name: string;
begin
  Inc(FPos, 2);
  Name := ReadName;
  if (FDepth = 0) or (FOpen[FDepth - 1] <> Name) then
    Fail('mismatched tag');
  SkipBlanks;
  if not At('>') then
    Fail('not well-formed (invalid token)');
  Inc(FPos);
  Dec(FDepth);
  FTree.OnEnd;
end;

procedure TXmlScan.ReadText;
var
  Start: Integer;
  S: string;
begin
  if At('&') then
  begin
    FTree.OnData(Reference);
    Exit;
  end;
  Start := FPos;
  while (FPos <= Length(FText)) and not (FText[FPos] in ['<', '&']) do
    Inc(FPos);
  S := System.Copy(FText, Start, FPos - Start);
  CheckText(S);
  if System.Pos(']]>', S) > 0 then
    Fail('not well-formed (invalid token)');
  FTree.FWritten := True;
  FTree.OnData(S);
end;

procedure TXmlScan.ReadInstruction;
var
  Name, S: string;
begin
  Inc(FPos, 2);
  Name := ReadName;
  if not At('?>') and not At(' ') and not At(#10) and not At(#9) then
    Fail('not well-formed (invalid token)');
  SkipBlanks;
  S := UpTo('?>');
  if LowerCase(Name) = 'xml' then
    Fail('XML or text declaration not at start of entity');
  FTree.OnInstruction(Name, S);
end;

procedure TXmlScan.Run;
var
  Top: Boolean;
  S: string;
begin
  Top := False;
  if At('<?xml ') then
  begin
    S := LowerCase(UpTo('?>'));
    if (System.Pos('encoding', S) > 0) and (System.Pos('utf-', S) = 0) and
      (System.Pos('ascii', S) = 0) then
      Fail('unknown encoding');
  end;
  while FPos <= Length(FText) do
    if At('<!--') then
    begin
      Inc(FPos, 4);
      S := UpTo('--');
      if not At('>') then
        Fail('not well-formed (invalid token)');
      Inc(FPos);
      FTree.OnComment(S);
    end
    else if At('<?') then
      ReadInstruction
    else if (FDepth > 0) and At('<![CDATA[') then
    begin
      Inc(FPos, 9);
      S := UpTo(']]>');
      CheckText(S);
      FTree.OnCdata(S);
    end
    else if At('<!') then
      Fail('a document type is not allowed here')
    else if At('</') then
      ReadEnd
    else if At('<') then
    begin
      if Top and (FDepth = 0) then
        Fail('junk after document element');
      Top := True;
      ReadStart;
    end
    else if FDepth > 0 then
      ReadText
    else if FText[FPos] in [' ', #9, #10] then
      SkipBlanks
    else if Top then
      Fail('junk after document element')
    else
      Fail('not well-formed (invalid token)');
  if not Top or (FDepth > 0) then
    Fail('no element found');
end;

function TWordXml.Parse(const Data: RawByteString): TWordNode;
var
  Scan: TXmlScan;
begin
  FAt := nil;
  FTop := nil;
  FPending := '';
  FKeep := nil;
  FMixed := nil;
  FWritten := False;
  Scan := TXmlScan.Create(Self, PlainText(Data));
  try
    Scan.Run;
  finally
    Scan.Free;
  end;
  Result := FTop;
  FTop := nil;
  FAt := nil;
end;

end.
