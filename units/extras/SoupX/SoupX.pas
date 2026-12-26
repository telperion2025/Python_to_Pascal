unit SoupX;

{ SoupX - finds and changes things in HTML pages after the Python package
  Beautiful Soup 4 with its "html.parser" builder (original implementation,
  units/extras).

  SoupX.Parse(Markup) gives the page as a tree of TSoupNode. Tags are found
  with Tag('table') (soup.table in Python), Find, FindAll and their
  relatives for parents, siblings and what comes next or before, or with
  CSS selectors (Select, SelectOne). GetText gives the text, Node['href']
  an attribute, Decode and Prettify the markup.

  A page owns all of its nodes, also those taken out of the tree and those
  made with NewTag and NewString: free the page, never a node.

  A name or attribute to look for is a TSoupFilter. A string becomes one by
  itself; AnyValue (True in Python), Missing (None), OneOf (a list) and
  Matching (a compiled pattern) make the others.

  Differences: the page is UTF-8 text, without guessing of encodings; the
  "xml" and "lxml" builders are not there; of the CSS pseudo-classes, those
  about the state of forms and the language are not known, except :checked,
  :disabled, :enabled and :link. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, Re;

type
  { skText is NavigableString; the ones after it are its subclasses }
  TSoupNodeKind = (skTag, skText, skComment, skCData, skInstruction,
    skDeclaration, skDoctype, skStylesheet, skScript, skTemplate,
    skRubyText, skRubyParenthesis);
  TSoupNodeKinds = set of TSoupNodeKind;

  { sfMinimal escapes &, < and >; sfHtml writes named entities; sfHtml5
    the same with <br> for <br/>; sfNone changes nothing }
  TSoupFormatter = (sfMinimal, sfHtml, sfHtml5, sfNone);

  { a wrong CSS selector (SelectorSyntaxError) }
  ESoupSelectorError = class(Exception);

  TSoupNode = class;
  TSoupNodeList = array of TSoupNode;
  TSoupMatchFunc = function(Node: TSoupNode): Boolean;

  TSoupFilterKind = (fkAll, fkAny, fkMissing, fkText, fkOneOf, fkPattern);

  TSoupFilter = record
    Kind: TSoupFilterKind;
    Text: string;
    List: TStringArray;
    Flags: Integer;
  end;

  { an attribute and what it must be }
  TSoupAttrFilter = record
    Name: string;
    Value: TSoupFilter;
  end;
  TSoupAttrFilters = array of TSoupAttrFilter;

  TSoupAttribute = record
    Name: string;
    { the value; the parts of a list with one space between them }
    Value: string;
    { class, rel and some others are lists of words }
    IsList: Boolean;
    Items: TStringArray;
    { 1: the charset of a meta tag, 2: its content; written as utf-8 }
    Charset: Byte;
  end;
  TSoupAttributes = array of TSoupAttribute;

  TBeautifulSoup = class;
  TSoupQuery = class;

  TSoupNode = class
  private
    FOwner: TBeautifulSoup;
    { the list of all nodes of the page }
    FPrevOwned, FNextOwned: TSoupNode;
    FParent: TSoupNode;
    { place in the parent }
    FIndex: Integer;
    FContents: TSoupNodeList;
    FCount: Integer;
    FKind: TSoupNodeKind;
    FName: string;
    FText: string;
    FAttrs: TSoupAttributes;
    FLine, FColumn: Integer;
    FDecomposed: Boolean;
    function FindAttr(const AName: string): Integer;
    function GetItem(const AName: string): string;
    procedure SetItem(const AName, AValue: string);
    function GetContents: TSoupNodeList;
    procedure AddLast(Node: TSoupNode);
    procedure TakeOut(Node: TSoupNode);
    procedure MoveTo(NewOwner: TBeautifulSoup);
    function LastInside: TSoupNode;
    procedure CollectText(var List: TStringArray; var N: Integer;
      Kinds: TSoupNodeKinds; Strip: Boolean);
    function FormatTag(Opening: Boolean; Formatter: TSoupFormatter): string;
    function OutputReady(Formatter: TSoupFormatter): string;
    function MainKinds: TSoupNodeKinds;
  public
    constructor CreateNode(AOwner: TBeautifulSoup; AKind: TSoupNodeKind;
      const ANameOrText: string);

    { ---- what it is ---- }
    property Kind: TSoupNodeKind read FKind;
    function IsTag: Boolean;
    { the name of a tag; can be changed. '' for a text }
    property Name: string read FName write FName;
    { the content of a text or comment; '' for a tag }
    property Text: string read FText;
    { attribute; ValueError when there is none (KeyError in Python) }
    property Items[const AName: string]: string read GetItem write SetItem;
      default;
    function GetAttr(const AName: string; const Default: string = ''): string;
    function HasAttr(const AName: string): Boolean;
    { get_attribute_list: the words of a class, or the one value }
    function GetAttrList(const AName: string): TStringArray;
    procedure SetAttrList(const AName: string; const Values: TStringArray);
    procedure DeleteAttr(const AName: string);
    property Attrs: TSoupAttributes read FAttrs;
    { place of the tag in the markup: line from 1, column from 0;
      0 when it was not read from markup }
    property SourceLine: Integer read FLine;
    property SourcePos: Integer read FColumn;
    property Decomposed: Boolean read FDecomposed;

    { ---- going around ---- }
    property Parent: TSoupNode read FParent;
    property Contents: TSoupNodeList read GetContents;
    property ContentCount: Integer read FCount;
    function NextSibling: TSoupNode;
    function PreviousSibling: TSoupNode;
    { the next and the previous node in the order of the page }
    function NextElement: TSoupNode;
    function PreviousElement: TSoupNode;
    function Descendants: TSoupNodeList;
    function Parents: TSoupNodeList;
    { place of Child in Contents; ValueError when it is not there }
    function IndexOf(Child: TSoupNode): Integer;

    { ---- searching; nil when there is nothing ---- }
    { soup.table: the first tag with this name inside }
    function Tag(const AName: string): TSoupNode;
    function Find(const AName: TSoupFilter): TSoupNode; overload;
    function Find(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Recursive: Boolean = True):
      TSoupNode; overload;
    { a tag that has only this text }
    function Find(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
      Recursive: Boolean = True): TSoupNode; overload;
    function Find(Func: TSoupMatchFunc): TSoupNode; overload;
    { Limit 0: all }
    function FindAll(const AName: TSoupFilter): TSoupNodeList; overload;
    function FindAll(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0;
      Recursive: Boolean = True): TSoupNodeList; overload;
    function FindAll(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
      Limit: Integer = 0; Recursive: Boolean = True): TSoupNodeList;
      overload;
    function FindAll(Func: TSoupMatchFunc; Limit: Integer = 0):
      TSoupNodeList; overload;
    { find(string=...): texts and comments }
    function FindText(const AText: TSoupFilter): TSoupNode;
    function FindAllText(const AText: TSoupFilter; Limit: Integer = 0):
      TSoupNodeList;
    function FindParent(const AName: TSoupFilter): TSoupNode; overload;
    function FindParent(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter): TSoupNode; overload;
    function FindParents(const AName: TSoupFilter): TSoupNodeList; overload;
    function FindParents(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0):
      TSoupNodeList; overload;
    function FindNextSibling(const AName: TSoupFilter): TSoupNode; overload;
    function FindNextSibling(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter): TSoupNode; overload;
    function FindNextSiblings(const AName: TSoupFilter): TSoupNodeList;
      overload;
    function FindNextSiblings(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0):
      TSoupNodeList; overload;
    function FindPreviousSibling(const AName: TSoupFilter): TSoupNode;
      overload;
    function FindPreviousSibling(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter): TSoupNode; overload;
    function FindPreviousSiblings(const AName: TSoupFilter): TSoupNodeList;
      overload;
    function FindPreviousSiblings(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0):
      TSoupNodeList; overload;
    function FindNext(const AName: TSoupFilter): TSoupNode; overload;
    function FindNext(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter): TSoupNode; overload;
    function FindAllNext(const AName: TSoupFilter): TSoupNodeList; overload;
    function FindAllNext(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0):
      TSoupNodeList; overload;
    function FindPrevious(const AName: TSoupFilter): TSoupNode; overload;
    function FindPrevious(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter): TSoupNode; overload;
    function FindAllPrevious(const AName: TSoupFilter): TSoupNodeList;
      overload;
    function FindAllPrevious(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; Limit: Integer = 0):
      TSoupNodeList; overload;
    { CSS selectors }
    function Select(const Selector: string; Limit: Integer = 0):
      TSoupNodeList;
    function SelectOne(const Selector: string): TSoupNode;
    { whether this tag is one that the selector finds }
    function Matches(const Selector: string): Boolean;
    { the nearest tag, from this one upwards, that the selector finds }
    function Closest(const Selector: string): TSoupNode;

    { ---- text ---- }
    function GetText(const Separator: string = ''; Strip: Boolean = False):
      string;
    { .strings and .stripped_strings }
    function Strings: TStringArray;
    function StrippedStrings: TStringArray;
    { .string: the only text inside, nil when there are more or none }
    function OnlyText: TSoupNode;
    { the same as text, '' when there is none }
    function OnlyString: string;
    { .string = Value }
    procedure SetString(const Value: string);

    { ---- markup ---- }
    { IndentLevel -1: as it is, else one line for each tag and text }
    function Decode(Formatter: TSoupFormatter = sfMinimal;
      IndentLevel: Integer = -1): string;
    function DecodeContents(Formatter: TSoupFormatter = sfMinimal;
      IndentLevel: Integer = -1): string;
    function Prettify(Formatter: TSoupFormatter = sfMinimal): string;

    { ---- changing ---- }
    { add at the end; the node leaves its old place }
    function Append(Node: TSoupNode): TSoupNode; overload;
    function Append(const AText: string): TSoupNode; overload;
    procedure Extend(const Nodes: TSoupNodeList);
    procedure Insert(Position: Integer; Node: TSoupNode); overload;
    procedure Insert(Position: Integer; const AText: string); overload;
    procedure InsertBefore(Node: TSoupNode);
    procedure InsertAfter(Node: TSoupNode);
    { take out of the tree }
    function Extract: TSoupNode;
    procedure Decompose;
    procedure Clear;
    function ReplaceWith(Node: TSoupNode): TSoupNode; overload;
    function ReplaceWith(const AText: string): TSoupNode; overload;
    { put this node into Outside, which takes its place }
    function Wrap(Outside: TSoupNode): TSoupNode;
    { put the contents in the place of this tag }
    function Unwrap: TSoupNode;
    { join texts that are next to each other }
    procedure Smooth;
    { a copy with everything inside, not in the tree }
    function Clone: TSoupNode;
  end;

  TBeautifulSoup = class(TSoupNode)
  private
    FFirstOwned: TSoupNode;
    procedure Take(Node: TSoupNode);
    procedure Release(Node: TSoupNode);
  public
    constructor Create(const Markup: string = '');
    destructor Destroy; override;
    function NewTag(const AName: string): TSoupNode; overload;
    { AttrPairs: name, value, name, value... }
    function NewTag(const AName: string; const AttrPairs: array of string;
      const AText: string = ''): TSoupNode; overload;
    function NewString(const AText: string; AKind: TSoupNodeKind = skText):
      TSoupNode;
  end;

  { what a search looks for }
  TSoupQuery = class
  private
    FName, FText: TSoupFilter;
    FAttrs: TSoupAttrFilters;
    FNamePattern, FTextPattern: TRePattern;
    FAttrPatterns: array of TRePattern;
    FFunc: TSoupMatchFunc;
    FResult: TSoupNodeList;
    FFound, FLimit: Integer;
    class function MakePattern(const F: TSoupFilter): TRePattern;
    class function Fits(const F: TSoupFilter; Pattern: TRePattern;
      const S: string; Exists: Boolean): Boolean;
    { adds the node when it fits; False when there are enough }
    function Offer(Node: TSoupNode): Boolean;
    function Take: TSoupNodeList;
    function TakeFirst: TSoupNode;
  public
    constructor Create(const AName: TSoupFilter;
      const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
      ALimit: Integer; AFunc: TSoupMatchFunc = nil);
    function Matches(Node: TSoupNode): Boolean;
  end;

operator := (const S: string): TSoupFilter;

{ BeautifulSoup(Markup, 'html.parser') }
function Parse(const Markup: string): TBeautifulSoup;

{ filters }
{ every tag (None) }
function Everything: TSoupFilter;
{ True: there is a value }
function AnyValue: TSoupFilter;
{ None: there is no value }
function Missing: TSoupFilter;
{ a list: one of these }
function OneOf(const Values: array of string): TSoupFilter;
{ re.compile(Pattern): found anywhere in it; Flags as in Re }
function Matching(const Pattern: string; Flags: Integer = 0): TSoupFilter;

{ attributes }
function Attr(const Name: string; const Value: TSoupFilter): TSoupAttrFilter;
{ class_=Value: one of the words, or all of them as they are written }
function CssClass(const Value: TSoupFilter): TSoupAttrFilter;
function Id(const Value: TSoupFilter): TSoupAttrFilter;

{ soupsieve.escape: a text as a CSS identifier }
function CssEscape(const Ident: string): string;

implementation

uses
  PyErrors, HtmlParser, HtmlTables, SoupSelect;

{$I soupx_entities.inc}

const
  { the ones that count as the text of a page }
  CONTENT_KINDS = [skText, skCData];

  { tags that never have an end tag }
  VOID_TAGS: array[0..23] of string = (
    'area', 'base', 'basefont', 'bgsound', 'br', 'col', 'command', 'embed',
    'frame', 'hr', 'image', 'img', 'input', 'isindex', 'keygen', 'link',
    'menuitem', 'meta', 'nextid', 'param', 'source', 'spacer', 'track',
    'wbr');

{ ---- characters ---- }

{ one code point as UTF-8 bytes }
function EncodeCp(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ length in bytes of the character at I }
function CharLen(const S: string; I: Integer): Integer;
begin
  { the first byte tells the length; anything else counts as one byte }
  case S[I] of
    #$C2..#$DF: Result := 2;
    #$E0..#$EF: Result := 3;
    #$F0..#$F4: Result := 4;
  else
    Result := 1;
  end;
  { cut off at the end of the text }
  if I + Result - 1 > Length(S) then
    Result := 1;
end;

{ length in bytes of the white space character at I, 0 when it is none
  (str.isspace) }
function SpaceLen(const S: string; I: Integer): Integer;
var
  B: Byte;
begin
  Result := 0;
  { besides ASCII: the next line sign and the space that does not break, the
    Ogham space, the spaces from U+2000 on, and the wide space of Asian
    scripts }
  case S[I] of
    #9..#13, #28..#32: Result := 1;
    #$C2:
      if (I < Length(S)) and (S[I + 1] in [#$85, #$A0]) then
        Result := 2;
    #$E1:
      if (I + 1 < Length(S)) and (S[I + 1] = #$9A) and (S[I + 2] = #$80) then
        Result := 3;
    #$E2:
      if I + 1 < Length(S) then
      begin
        B := Ord(S[I + 2]);
        if (S[I + 1] = #$80) and
          (B in [$80..$8A, $A8, $A9, $AF]) then
          Result := 3
        else if (S[I + 1] = #$81) and (B = $9F) then
          Result := 3;
      end;
    #$E3:
      if (I + 1 < Length(S)) and (S[I + 1] = #$80) and (S[I + 2] = #$80) then
        Result := 3;
  end;
end;

{ like str.split() without an argument }
function SplitWords(const S: string): TStringArray;
var
  I, L, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    L := SpaceLen(S, I);
    if L > 0 then
    begin
      Inc(I, L);
      Continue;
    end;
    Start := I;
    while (I <= Length(S)) and (SpaceLen(S, I) = 0) do
      Inc(I, CharLen(S, I));
    SetLength(Result, N + 1);
    Result[N] := Copy(S, Start, I - Start);
    Inc(N);
  end;
end;

{ like str.strip() }
function StripText(const S: string): string;
var
  First, Last, I, L: Integer;
begin
  { go over the white space at the front }
  First := 1;
  while First <= Length(S) do
  begin
    L := SpaceLen(S, First);
    if L = 0 then
      Break;
    Inc(First, L);
  end;
  { Last: the byte after the last character that is not white space }
  Last := First;
  I := First;
  while I <= Length(S) do
  begin
    L := SpaceLen(S, I);
    if L > 0 then
      Inc(I, L)
    else
    begin
      Inc(I, CharLen(S, I));
      Last := I;
    end;
  end;
  Result := Copy(S, First, Last - First);
end;

{ like Separator.join(Parts); the length is counted first, so that memory is
  taken only once }
function JoinText(const Parts: TStringArray; const Separator: string): string;
var
  I, N, P: Integer;
begin
  N := 0;
  for I := 0 to High(Parts) do
    Inc(N, Length(Parts[I]));
  if Length(Parts) > 1 then
    Inc(N, (Length(Parts) - 1) * Length(Separator));
  Result := '';
  SetLength(Result, N);
  P := 1;
  for I := 0 to High(Parts) do
  begin
    if (I > 0) and (Separator <> '') then
    begin
      Move(Separator[1], Result[P], Length(Separator));
      Inc(P, Length(Separator));
    end;
    if Parts[I] <> '' then
    begin
      Move(Parts[I][1], Result[P], Length(Parts[I]));
      Inc(P, Length(Parts[I]));
    end;
  end;
end;

{ ---- entities ---- }

{ place of a name in HTML5_NAMES, or -1 }
function FindEntityName(const S: string): Integer;
var
  Lo, Hi, Mid, C: Integer;
begin
  { binary search in the sorted names }
  Lo := 0;
  Hi := HTML5_COUNT - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    C := CompareStr(HTML5_NAMES[Mid], S);
    if C = 0 then
      Exit(Mid);
    if C < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := -1;
end;

function EntityText(Index: Integer): string;
var
  I: Integer;
begin
  Result := '';
  { a name can stand for more than one code point }
  for I := HTML5_STARTS[Index] to HTML5_STARTS[Index + 1] - 1 do
    Result := Result + EncodeCp(HTML5_CPS[I]);
end;

function Html5FromEntity(const Name: string; out Text: string): Boolean;
var
  I: Integer;
begin
  { most names end with a semicolon, a few old ones also exist without }
  I := FindEntityName(Name + ';');
  if I < 0 then
    I := FindEntityName(Name);
  Result := I >= 0;
  if Result then
    Text := EntityText(I)
  else
    Text := '';
end;

type
  { a character, or two that have one name together, and the name }
  TNamedChar = record
    First, Second: Integer;
    Name: string;
  end;

var
  { sorted by First and Second; made when it is first needed }
  NamedChars: array of TNamedChar;
  NamedCharsLock: TRTLCriticalSection;

{ the first character counts more than the second }
function CompareNamed(A1, A2, B1, B2: Integer): Integer;
begin
  Result := A1 - B1;
  if Result = 0 then
    Result := A2 - B2;
end;

{ place of the first entry that is not before (C1, C2) }
function LowerNamed(C1, C2, Count: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := Count;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CompareNamed(NamedChars[Mid].First, NamedChars[Mid].Second,
      C1, C2) < 0 then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := Lo;
end;

procedure MakeNamedChars;
var
  { how many places are in use }
  Count: Integer;

  procedure Put(C1, C2: Integer; const Name: string);
  var
    At, I: Integer;
  begin
    { the list stays sorted while it grows }
    At := LowerNamed(C1, C2, Count);
    if (At < Count) and (NamedChars[At].First = C1) and
      (NamedChars[At].Second = C2) then
    begin
      { a later name replaces the earlier one }
      NamedChars[At].Name := Name;
      Exit;
    end;
    { make room at the right place }
    for I := Count downto At + 1 do
      NamedChars[I] := NamedChars[I - 1];
    NamedChars[At].First := C1;
    NamedChars[At].Second := C2;
    NamedChars[At].Name := Name;
    Inc(Count);
  end;

var
  I, C1, C2: Integer;
  Name: string;
begin
  Count := 0;
  SetLength(NamedChars, HTML5_COUNT + Length(HTML4_NAMES));
  for I := 0 to HTML5_COUNT - 1 do
  begin
    { the characters of the entity; C2 stays 0 when there is only one }
    C1 := HTML5_CPS[HTML5_STARTS[I]];
    C2 := 0;
    if HTML5_STARTS[I + 1] - HTML5_STARTS[I] > 1 then
      C2 := HTML5_CPS[HTML5_STARTS[I] + 1];
    { names of plain characters are not used, except for < > and & }
    if (C1 < 128) and (C2 < 128) and
      not ((C2 = 0) and (C1 in [Ord('<'), Ord('>'), Ord('&')])) then
      Continue;
    Name := HTML5_NAMES[I];
    if Name[Length(Name)] = ';' then
      SetLength(Name, Length(Name) - 1);
    Put(C1, C2, Name);
  end;
  { the names of HTML 4 come before the others }
  for I := 0 to High(HTML4_NAMES) do
    { a double quote is left as it is in text }
    if HTML4_CPS[I] <> Ord('"') then
      Put(HTML4_CPS[I], 0, HTML4_NAMES[I]);
  SetLength(NamedChars, Count);
end;

function DecodeCp(const S: string; I, L: Integer): Integer;
begin
  case L of
    { take the bits of the code point from the bytes }
    2: Result := ((Ord(S[I]) and $1F) shl 6) or (Ord(S[I + 1]) and $3F);
    3: Result := ((Ord(S[I]) and $0F) shl 12) or
      ((Ord(S[I + 1]) and $3F) shl 6) or (Ord(S[I + 2]) and $3F);
    4: Result := ((Ord(S[I]) and $07) shl 18) or
      ((Ord(S[I + 1]) and $3F) shl 12) or
      ((Ord(S[I + 2]) and $3F) shl 6) or (Ord(S[I + 3]) and $3F);
  else
    Result := Ord(S[I]);
  end;
end;

{ named entities for the characters that have one; & only when Ampersand }
function SubstituteNames(const S: string; Ampersand: Boolean): string;
var
  I, L, L2, C1, C2, At: Integer;
begin
  { two threads must not make the table at the same time }
  EnterCriticalSection(NamedCharsLock);
  try
    if NamedChars = nil then
      MakeNamedChars;
  finally
    LeaveCriticalSection(NamedCharsLock);
  end;
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    L := CharLen(S, I);
    C1 := DecodeCp(S, I, L);
    if (C1 = Ord('&')) and not Ampersand then
    begin
      Result := Result + '&';
      Inc(I);
      Continue;
    end;
    { two characters with one name come before a single one }
    if I + L <= Length(S) then
    begin
      L2 := CharLen(S, I + L);
      C2 := DecodeCp(S, I + L, L2);
      At := LowerNamed(C1, C2, Length(NamedChars));
      if (C2 > 0) and (At < Length(NamedChars)) and
        (NamedChars[At].First = C1) and (NamedChars[At].Second = C2) then
      begin
        Result := Result + '&' + NamedChars[At].Name + ';';
        Inc(I, L + L2);
        Continue;
      end;
    end;
    { then the character alone }
    At := LowerNamed(C1, 0, Length(NamedChars));
    if (At < Length(NamedChars)) and (NamedChars[At].First = C1) and
      (NamedChars[At].Second = 0) then
      Result := Result + '&' + NamedChars[At].Name + ';'
    else
      Result := Result + Copy(S, I, L);
    Inc(I, L);
  end;
end;

{ &name; and &#12; get their & escaped, so that they stay what they are }
function EscapeAmbiguous(const S: string): string;
var
  I, J: Integer;
  Good: Boolean;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] <> '&' then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    { J goes over what could be an entity }
    J := I + 1;
    { hexadecimal, such as &#x26; }
    if (J < Length(S)) and (S[J] = '#') and (S[J + 1] in ['x', 'X']) then
    begin
      Inc(J, 2);
      while (J <= Length(S)) and
        (S[J] in ['0'..'9', 'a'..'f', 'A'..'F']) do
        Inc(J);
      { at least one digit }
      Good := J > I + 3;
    end
    else if (J <= Length(S)) and (S[J] = '#') then
    begin
      Inc(J);
      while (J <= Length(S)) and (S[J] in ['0'..'9']) do
        Inc(J);
      Good := J > I + 2;
    end
    else
    begin
      { a name: letters and digits, also those outside ASCII }
      while (J <= Length(S)) and
        (S[J] in ['0'..'9', 'a'..'z', 'A'..'Z', '_', #$80..#$FF]) do
        Inc(J);
      Good := J > I + 1;
    end;
    Result := Result + '&';
    { only with a semicolon would it be read as an entity }
    if Good and (J <= Length(S)) and (S[J] = ';') then
      Result := Result + 'amp;';
    Inc(I);
  end;
end;

{ replace what has a meaning in HTML }
function Substitute(const S: string; Formatter: TSoupFormatter): string;
begin
  case Formatter of
    sfMinimal:
      begin
        Result := S;
        { the & comes first, otherwise it would hit the new entities }
        if Pos('&', Result) > 0 then
          Result := StringReplace(Result, '&', '&amp;', [rfReplaceAll]);
        if Pos('<', Result) > 0 then
          Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
        if Pos('>', Result) > 0 then
          Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
      end;
    sfHtml:
      Result := SubstituteNames(S, True);
    sfHtml5:
      Result := SubstituteNames(EscapeAmbiguous(S), False);
  else
    Result := S;
  end;
end;

{ double quotes when possible, single ones when the value holds double ones,
  and otherwise an entity }
function QuoteAttribute(const S: string): string;
begin
  if Pos('"', S) = 0 then
    Result := '"' + S + '"'
  else if Pos('''', S) = 0 then
    Result := '''' + S + ''''
  else
    Result := '"' + StringReplace(S, '"', '&quot;', [rfReplaceAll]) + '"';
end;

{ ---- the parser ---- }

function IsVoidTag(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(VOID_TAGS) do
    if VOID_TAGS[I] = Name then
      Exit(True);
  Result := False;
end;

{ white space inside these tags is kept }
function KeepsSpace(const Name: string): Boolean;
begin
  Result := (Name = 'pre') or (Name = 'textarea');
end;

{ texts inside these tags are of their own kind }
function StringKind(const Name: string; out Kind: TSoupNodeKind): Boolean;
begin
  Result := True;
  Kind := skText;
  case Name of
    'rt': Kind := skRubyText;
    'rp': Kind := skRubyParenthesis;
    'style': Kind := skStylesheet;
    'script': Kind := skScript;
    'template': Kind := skTemplate;
  else
    Result := False;
  end;
end;

{ attributes whose value is a list of words }
function IsListAttribute(const Tag, Name: string): Boolean;
begin
  case Name of
    'class', 'accesskey', 'dropzone': Result := True;
    'rel': Result := (Tag = 'a') or (Tag = 'link') or (Tag = 'area');
    'rev': Result := (Tag = 'a') or (Tag = 'link');
    'headers': Result := (Tag = 'td') or (Tag = 'th');
    'accept-charset': Result := Tag = 'form';
    'archive': Result := Tag = 'object';
    'sizes': Result := Tag = 'icon';
    'sandbox': Result := Tag = 'iframe';
    'for': Result := Tag = 'output';
  else
    Result := False;
  end;
end;

{ turns the events of the HTML parser into the tree }
type
  TSoupParser = class(THTMLParser)
  private
    FSoup: TBeautifulSoup;
    { the open tags; the document itself is at the bottom }
    FStack: TSoupNodeList;
    FDepth: Integer;
    { text that was read but is not yet a node, because it can come in parts }
    FData: string;
    { also an empty text counts, as in <!----> }
    FHasData: Boolean;
    { tags without an end tag that were closed at once; an end tag for one of
      them is ignored later }
    FClosedVoid: TStringArray;
    procedure StartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean; CloseVoid: Boolean);
    procedure CloseTag(const Tag: string);
    procedure EndData(Kind: TSoupNodeKind);
    procedure AddData(const S: string);
  public
    constructor Create(ASoup: TBeautifulSoup);
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); override;
    procedure HandleEndTag(const Tag: string); override;
    procedure HandleData(const Data: string); override;
    procedure HandleComment(const Data: string); override;
    procedure HandleDecl(const Data: string); override;
    procedure HandlePi(const Data: string); override;
    procedure HandleEntityRef(const Name: string); override;
    procedure HandleCharRef(const Name: string); override;
    procedure UnknownDecl(const Data: string); override;
  end;

constructor TSoupParser.Create(ASoup: TBeautifulSoup);
begin
  inherited Create(False);
  FSoup := ASoup;
  SetLength(FStack, 16);
  FStack[0] := ASoup;
  FDepth := 1;
end;

{ text, entities and character numbers are collected into one text }
procedure TSoupParser.AddData(const S: string);
begin
  FData := FData + S;
  FHasData := True;
end;

{ make a node from the collected text }
procedure TSoupParser.EndData(Kind: TSoupNodeKind);
var
  I: Integer;
  Blank, HasNewline: Boolean;
  Data: string;
  Special: TSoupNodeKind;
begin
  if not FHasData then
    Exit;
  Data := FData;
  FData := '';
  FHasData := False;
  Blank := True;
  { inside pre and the like nothing is changed }
  for I := FDepth - 1 downto 1 do
    if KeepsSpace(FStack[I].FName) then
    begin
      Blank := False;
      Break;
    end;
  { text that is only white space becomes one line end or one space }
  if Blank then
  begin
    HasNewline := False;
    for I := 1 to Length(Data) do
      if not (Data[I] in [' ', #9, #10, #12, #13]) then
      begin
        Blank := False;
        Break;
      end
      else if Data[I] = #10 then
        HasNewline := True;
    if Blank then
      { the shorter form keeps a line end when there was one }
      if HasNewline then
        Data := #10
      else
        Data := ' ';
  end;
  { text inside a script and the like has its own kind; the innermost tag
    decides }
  if Kind = skText then
    for I := FDepth - 1 downto 1 do
      if StringKind(FStack[I].FName, Special) then
      begin
        Kind := Special;
        Break;
      end;
  FStack[FDepth - 1].AddLast(TSoupNode.CreateNode(FSoup, Kind, Data));
end;

{ a new tag under the last open one }
procedure TSoupParser.StartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean; CloseVoid: Boolean);
var
  Node: TSoupNode;
  I, J, N: Integer;
  Value: string;
  HasCharset, IsType: Boolean;
begin
  { the text before it is complete }
  EndData(skText);
  Node := TSoupNode.CreateNode(FSoup, skTag, Tag);
  { the place in the source }
  GetPos(Node.FLine, Node.FColumn);
  N := 0;
  SetLength(Node.FAttrs, Length(AttrNames));
  for I := 0 to High(AttrNames) do
  { an attribute without a value has an empty one }
  begin
    Value := '';
    if AttrHasValues[I] then
      Value := AttrValues[I];
    { the last one counts, in the place of the first }
    J := 0;
    while (J < N) and (Node.FAttrs[J].Name <> AttrNames[I]) do
      Inc(J);
    if J = N then
      Inc(N);
    Node.FAttrs[J].Name := AttrNames[I];
    Node.FAttrs[J].Value := Value;
  end;
  SetLength(Node.FAttrs, N);
  HasCharset := False;
  IsType := False;
  for I := 0 to N - 1 do
  begin
    if IsListAttribute(Tag, Node.FAttrs[I].Name) then
    begin
      Node.FAttrs[I].IsList := True;
      Node.FAttrs[I].Items := SplitWords(Node.FAttrs[I].Value);
      { the words with one space between them }
      Node.FAttrs[I].Value := JoinText(Node.FAttrs[I].Items, ' ');
    end;
    if Node.FAttrs[I].Name = 'charset' then
      HasCharset := True
    else if Node.FAttrs[I].Name = 'http-equiv' then
      IsType := LowerCase(Node.FAttrs[I].Value) = 'content-type';
  end;
  { a meta tag that names the encoding: this place says utf-8 when it is
    written }
  if Tag = 'meta' then
    for I := 0 to N - 1 do
      if HasCharset then
      begin
        if Node.FAttrs[I].Name = 'charset' then
          Node.FAttrs[I].Charset := 1;
      end
      { the second form is <meta http-equiv="Content-Type" content="text/html;
        charset=..."> }
      else if IsType and (Node.FAttrs[I].Name = 'content') then
        Node.FAttrs[I].Charset := 2;
  { put it into the tree and open it }
  FStack[FDepth - 1].AddLast(Node);
  if FDepth = Length(FStack) then
    SetLength(FStack, FDepth * 2);
  FStack[FDepth] := Node;
  Inc(FDepth);
  { these have no content, so they are closed at once }
  if CloseVoid and IsVoidTag(Tag) then
  begin
    CloseTag(Tag);
    SetLength(FClosedVoid, Length(FClosedVoid) + 1);
    FClosedVoid[High(FClosedVoid)] := Tag;
  end;
end;

{ close the innermost open tag of that name and all tags inside it; without
  one nothing happens }
procedure TSoupParser.CloseTag(const Tag: string);
var
  I: Integer;
begin
  EndData(skText);
  for I := FDepth - 1 downto 1 do
    if FStack[I].FName = Tag then
    begin
      FDepth := I;
      Exit;
    end;
end;

procedure TSoupParser.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  StartTag(Tag, AttrNames, AttrValues, AttrHasValues, True);
end;

procedure TSoupParser.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  { <br/>: open and close }
  StartTag(Tag, AttrNames, AttrValues, AttrHasValues, False);
  CloseTag(Tag);
end;

procedure TSoupParser.HandleEndTag(const Tag: string);
var
  I, J: Integer;
begin
  { the end tag of a tag that is already closed }
  for I := 0 to High(FClosedVoid) do
    if FClosedVoid[I] = Tag then
    begin
      for J := I to High(FClosedVoid) - 1 do
        FClosedVoid[J] := FClosedVoid[J + 1];
      SetLength(FClosedVoid, High(FClosedVoid));
      Exit;
    end;
  CloseTag(Tag);
end;

procedure TSoupParser.HandleData(const Data: string);
begin
  AddData(Data);
end;

procedure TSoupParser.HandleComment(const Data: string);
begin
  { the text before the comment is a node of its own }
  EndData(skText);
  AddData(Data);
  EndData(skComment);
end;

procedure TSoupParser.HandleDecl(const Data: string);
begin
  EndData(skText);
  { without the word DOCTYPE, which is written again later }
  AddData(Copy(Data, Length('DOCTYPE ') + 1, MaxInt));
  EndData(skDoctype);
end;

procedure TSoupParser.HandlePi(const Data: string);
begin
  EndData(skText);
  AddData(Data);
  EndData(skInstruction);
end;

procedure TSoupParser.UnknownDecl(const Data: string);
begin
  EndData(skText);
  { other sections of this form are declarations }
  if UpperCase(Copy(Data, 1, 6)) = 'CDATA[' then
  begin
    AddData(Copy(Data, 7, MaxInt));
    EndData(skCData);
  end
  else
  begin
    AddData(Data);
    EndData(skDeclaration);
  end;
end;

procedure TSoupParser.HandleEntityRef(const Name: string);
var
  Text: string;
begin
  { a known name becomes its character }
  if Html5FromEntity(Name, Text) then
    AddData(Text)
  else
    { an unknown one stays as text }
    AddData('&' + Name);
end;

{ the number of a character, decimal or hexadecimal }
procedure TSoupParser.HandleCharRef(const Name: string);
const
  { what the numbers 128 to 159 mean in Windows-1252; 0: nothing }
  CP1252: array[$80..$9F] of Word = (
    $20AC, 0, $201A, $0192, $201E, $2026, $2020, $2021,
    $02C6, $2030, $0160, $2039, $0152, 0, $017D, 0,
    0, $2018, $2019, $201C, $201D, $2022, $2013, $2014,
    $02DC, $2122, $0161, $203A, $0153, 0, $017E, $0178);
var
  I, Base, Start, Digit: Integer;
  Value: Int64;
begin
  Base := 10;
  I := 1;
  if (Name <> '') and (Name[1] in ['x', 'X']) then
  begin
    Base := 16;
    I := 2;
  end;
  { the first digit }
  Start := I;
  Value := 0;
  while I <= Length(Name) do
  begin
    case Name[I] of
      '0'..'9': Digit := Ord(Name[I]) - Ord('0');
      'a'..'f': Digit := Ord(Name[I]) - Ord('a') + 10;
      'A'..'F': Digit := Ord(Name[I]) - Ord('A') + 10;
    else
      Digit := 99;
    end;
    if Digit >= Base then
      Break;
    { stop counting when the number is too large, so that it cannot overflow }
    if Value <= $10FFFF then
      Value := Value * Base + Digit;
    Inc(I);
  end;
  { no digit at all: only text }
  if I = Start then
  begin
    AddData(Copy(Name, Start, MaxInt));
    Exit;
  end;
  { numbers that are no characters become the replacement character }
  if (Value = 0) or (Value > $10FFFF) or
    ((Value >= $D800) and (Value <= $DFFF)) then
    Value := $FFFD
  else if (Value >= $80) and (Value <= $9F) and (CP1252[Value] <> 0) then
    Value := CP1252[Value];
  AddData(EncodeCp(Value));
  { what follows the digits is text }
  AddData(Copy(Name, I, MaxInt));
end;

{ ---- filters ---- }

{ a string can be given where a filter is expected }
operator := (const S: string): TSoupFilter;
begin
  Result := Everything;
  Result.Kind := fkText;
  Result.Text := S;
end;

{ fits always, also when nothing is there }
function Everything: TSoupFilter;
begin
  Result.Kind := fkAll;
  Result.Text := '';
  Result.List := nil;
  Result.Flags := 0;
end;

{ fits when there is a value, whatever it is }
function AnyValue: TSoupFilter;
begin
  Result := Everything;
  Result.Kind := fkAny;
end;

{ fits when there is no value }
function Missing: TSoupFilter;
begin
  Result := Everything;
  Result.Kind := fkMissing;
end;

function OneOf(const Values: array of string): TSoupFilter;
var
  I: Integer;
begin
  Result := Everything;
  Result.Kind := fkOneOf;
  SetLength(Result.List, Length(Values));
  for I := 0 to High(Values) do
    Result.List[I] := Values[I];
end;

function Matching(const Pattern: string; Flags: Integer): TSoupFilter;
begin
  Result := Everything;
  Result.Kind := fkPattern;
  Result.Text := Pattern;
  Result.Flags := Flags;
end;

function Attr(const Name: string; const Value: TSoupFilter): TSoupAttrFilter;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

function CssClass(const Value: TSoupFilter): TSoupAttrFilter;
begin
  Result := Attr('class', Value);
end;

function Id(const Value: TSoupFilter): TSoupAttrFilter;
begin
  Result := Attr('id', Value);
end;

{ keep the conditions and compile the patterns once for the whole search }
constructor TSoupQuery.Create(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
  ALimit: Integer; AFunc: TSoupMatchFunc);
var
  I: Integer;
begin
  inherited Create;
  FName := AName;
  FText := AText;
  FLimit := ALimit;
  FFunc := AFunc;
  SetLength(FAttrs, Length(Attr));
  SetLength(FAttrPatterns, Length(Attr));
  FNamePattern := MakePattern(FName);
  FTextPattern := MakePattern(FText);
  for I := 0 to High(Attr) do
  begin
    FAttrs[I] := Attr[I];
    FAttrPatterns[I] := MakePattern(Attr[I].Value);
  end;
end;

class function TSoupQuery.MakePattern(const F: TSoupFilter): TRePattern;
begin
  Result := nil;
  if F.Kind = fkPattern then
    { belongs to the cache of Re, which never frees it }
    Result := Re.ReCompile(F.Text, F.Flags);
end;

{ whether a value fits a filter; Exists is False for an attribute that is
  missing }
class function TSoupQuery.Fits(const F: TSoupFilter; Pattern: TRePattern;
  const S: string; Exists: Boolean): Boolean;
var
  I: Integer;
  M: TReMatch;
begin
  Result := False;
  case F.Kind of
    fkAll:
      Result := True;
    fkAny:
      Result := Exists;
    fkMissing:
      Result := not Exists;
    fkText:
      Result := Exists and (F.Text = S);
    fkOneOf:
      if Exists then
        for I := 0 to High(F.List) do
          if F.List[I] = S then
            Exit(True);
    fkPattern:
      if Exists then
      begin
        { anywhere in the text, like re.search }
        M := Pattern.Search(S);
        Result := M <> nil;
        M.Free;
      end;
  end;
end;

function TSoupQuery.Matches(Node: TSoupNode): Boolean;
var
  I, J, At: Integer;
  Ok: Boolean;
  Only: TSoupNode;
begin
  { a function of the caller decides alone }
  if FFunc <> nil then
    Exit(Node.IsTag and FFunc(Node));
  if not Node.IsTag then
    { only a search for a text finds texts }
    Exit((FText.Kind <> fkAll) and (FName.Kind = fkAll) and
      (FAttrs = nil) and Fits(FText, FTextPattern, Node.FText, True));
  { a search for a text alone does not find tags }
  if (FText.Kind <> fkAll) and (FName.Kind = fkAll) and (FAttrs = nil) then
    Exit(False);
  if not Fits(FName, FNamePattern, Node.FName, True) then
    Exit(False);
  { all attributes must fit }
  for I := 0 to High(FAttrs) do
  begin
    At := Node.FindAttr(FAttrs[I].Name);
    if At < 0 then
      Ok := Fits(FAttrs[I].Value, FAttrPatterns[I], '', False)
    else if not Node.FAttrs[At].IsList then
      Ok := Fits(FAttrs[I].Value, FAttrPatterns[I], Node.FAttrs[At].Value,
        True)
    { for a list such as class one fitting word is enough }
    else
    begin
      Ok := False;
      for J := 0 to High(Node.FAttrs[At].Items) do
        if Fits(FAttrs[I].Value, FAttrPatterns[I],
          Node.FAttrs[At].Items[J], True) then
        begin
          Ok := True;
          Break;
        end;
      { otherwise the whole value is tried }
      if not Ok then
        Ok := Fits(FAttrs[I].Value, FAttrPatterns[I],
          Node.FAttrs[At].Value, True);
    end;
    if not Ok then
      Exit(False);
  end;
  { a condition for the text looks at the only text inside the tag }
  if FText.Kind <> fkAll then
  begin
    Only := Node.OnlyText;
    if (Only = nil) or not Fits(FText, FTextPattern, Only.FText, True) then
      Exit(False);
  end;
  Result := True;
end;

{ keep the node when it fits; False when there are enough }
function TSoupQuery.Offer(Node: TSoupNode): Boolean;
begin
  if Matches(Node) then
  begin
    if FFound = Length(FResult) then
      { room for more than one, so that it does not grow each time }
      SetLength(FResult, FFound * 2 + 4);
    FResult[FFound] := Node;
    Inc(FFound);
  end;
  Result := (FLimit <= 0) or (FFound < FLimit);
end;

{ cut the unused places off }
function TSoupQuery.Take: TSoupNodeList;
begin
  SetLength(FResult, FFound);
  Result := FResult;
end;

function TSoupQuery.TakeFirst: TSoupNode;
begin
  if FFound = 0 then
    Result := nil
  else
    Result := FResult[0];
end;

{ ---- TSoupNode: what it is ---- }

constructor TSoupNode.CreateNode(AOwner: TBeautifulSoup; AKind: TSoupNodeKind;
  const ANameOrText: string);
begin
  inherited Create;
  FKind := AKind;
  if AKind = skTag then
    FName := ANameOrText
  else
    FText := ANameOrText;
  { the document frees all nodes at its end }
  if AOwner <> nil then
    AOwner.Take(Self);
end;

function TSoupNode.IsTag: Boolean;
begin
  Result := FKind = skTag;
end;

{ the place of the attribute, or -1 }
function TSoupNode.FindAttr(const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FAttrs) do
    if FAttrs[I].Name = AName then
      Exit(I);
  Result := -1;
end;

{ like tag['name']: an error when it is missing }
function TSoupNode.GetItem(const AName: string): string;
var
  I: Integer;
begin
  I := FindAttr(AName);
  if I < 0 then
    raise EPyKeyError.Create('''' + AName + '''');
  Result := FAttrs[I].Value;
end;

procedure TSoupNode.SetItem(const AName, AValue: string);
var
  I: Integer;
begin
  I := FindAttr(AName);
  { a new attribute comes last }
  if I < 0 then
  begin
    I := Length(FAttrs);
    SetLength(FAttrs, I + 1);
    FAttrs[I].Name := AName;
  end;
  { a value that is set is plain text, no list and no encoding }
  FAttrs[I].Value := AValue;
  FAttrs[I].IsList := False;
  FAttrs[I].Items := nil;
  FAttrs[I].Charset := 0;
end;

function TSoupNode.GetAttr(const AName, Default: string): string;
var
  I: Integer;
begin
  I := FindAttr(AName);
  if I < 0 then
    Result := Default
  else
    Result := FAttrs[I].Value;
end;

function TSoupNode.HasAttr(const AName: string): Boolean;
begin
  Result := FindAttr(AName) >= 0;
end;

{ the words of an attribute such as class; any other one is a list with one
  entry }
function TSoupNode.GetAttrList(const AName: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  I := FindAttr(AName);
  if I < 0 then
    Exit;
  if FAttrs[I].IsList then
    Result := Copy(FAttrs[I].Items)
  else
  begin
    SetLength(Result, 1);
    Result[0] := FAttrs[I].Value;
  end;
end;

procedure TSoupNode.SetAttrList(const AName: string;
  const Values: TStringArray);
var
  I: Integer;
begin
  { set the text form first, then mark it as a list }
  SetItem(AName, JoinText(Values, ' '));
  I := FindAttr(AName);
  FAttrs[I].IsList := True;
  FAttrs[I].Items := Copy(Values);
end;

procedure TSoupNode.DeleteAttr(const AName: string);
var
  I, J: Integer;
begin
  I := FindAttr(AName);
  { no error when it is missing }
  if I < 0 then
    Exit;
  for J := I to High(FAttrs) - 1 do
    FAttrs[J] := FAttrs[J + 1];
  SetLength(FAttrs, High(FAttrs));
end;

{ ---- TSoupNode: the tree ---- }

function TSoupNode.GetContents: TSoupNodeList;
begin
  { only the places in use }
  Result := Copy(FContents, 0, FCount);
end;

{ for new nodes, which have no parent yet }
procedure TSoupNode.AddLast(Node: TSoupNode);
begin
  if FCount = Length(FContents) then
    SetLength(FContents, FCount * 2 + 2);
  FContents[FCount] := Node;
  Node.FIndex := FCount;
  Node.FParent := Self;
  Inc(FCount);
end;

procedure TSoupNode.TakeOut(Node: TSoupNode);
var
  I: Integer;
begin
  { the following nodes move up and learn their new places }
  for I := Node.FIndex to FCount - 2 do
  begin
    FContents[I] := FContents[I + 1];
    FContents[I].FIndex := I;
  end;
  Dec(FCount);
  { the node itself still exists; the document owns it }
  FContents[FCount] := nil;
  Node.FParent := nil;
  Node.FIndex := 0;
end;

{ a node from another document changes its owner with everything inside it }
procedure TSoupNode.MoveTo(NewOwner: TBeautifulSoup);
var
  I: Integer;
begin
  if FOwner = NewOwner then
    Exit;
  if FOwner <> nil then
    FOwner.Release(Self);
  NewOwner.Take(Self);
  for I := 0 to FCount - 1 do
    FContents[I].MoveTo(NewOwner);
end;

{ the last node below this one, in the order of the source, or itself }
function TSoupNode.LastInside: TSoupNode;
begin
  Result := Self;
  while Result.FCount > 0 do
    Result := Result.FContents[Result.FCount - 1];
end;

function TSoupNode.NextSibling: TSoupNode;
begin
  if (FParent <> nil) and (FIndex + 1 < FParent.FCount) then
    Result := FParent.FContents[FIndex + 1]
  else
    Result := nil;
end;

function TSoupNode.PreviousSibling: TSoupNode;
begin
  if (FParent <> nil) and (FIndex > 0) then
    Result := FParent.FContents[FIndex - 1]
  else
    Result := nil;
end;

{ the next one in the order of the source: first down, then to the right, then
  up and to the right }
function TSoupNode.NextElement: TSoupNode;
var
  Node: TSoupNode;
begin
  if FCount > 0 then
    Exit(FContents[0]);
  Node := Self;
  Result := nil;
  { up until a node has something to its right }
  while (Node <> nil) and (Result = nil) do
  begin
    Result := Node.NextSibling;
    Node := Node.FParent;
  end;
end;

{ the node before it is the last one inside the sibling, or the parent }
function TSoupNode.PreviousElement: TSoupNode;
begin
  Result := PreviousSibling;
  if Result <> nil then
    Result := Result.LastInside
  else
    Result := FParent;
end;

function TSoupNode.Descendants: TSoupNodeList;
var
  Node, Stop: TSoupNode;
  N: Integer;
begin
  Result := nil;
  N := 0;
  { the walk ends at the last node inside }
  Stop := LastInside;
  Node := Self;
  while Node <> Stop do
  begin
    Node := Node.NextElement;
    if N = Length(Result) then
      SetLength(Result, N * 2 + 8);
    Result[N] := Node;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ from the parent up to the document }
function TSoupNode.Parents: TSoupNodeList;
var
  Node: TSoupNode;
begin
  Result := nil;
  Node := FParent;
  while Node <> nil do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Node;
    Node := Node.FParent;
  end;
end;

{ the place among the children }
function TSoupNode.IndexOf(Child: TSoupNode): Integer;
begin
  if (Child = nil) or (Child.FParent <> Self) then
    raise EPyValueError.Create('Tag.index: element not in tag');
  Result := Child.FIndex;
end;

{ ---- TSoupNode: searching ---- }

function TSoupNode.Tag(const AName: string): TSoupNode;
begin
  Result := Find(AName);
end;

procedure SearchInside(Start: TSoupNode; Query: TSoupQuery;
  Recursive: Boolean);
var
  Node, Stop: TSoupNode;
  I: Integer;
begin
  { only the children }
  if not Recursive then
  begin
    for I := 0 to Start.FCount - 1 do
      if not Query.Offer(Start.FContents[I]) then
        Exit;
    Exit;
  end;
  Stop := Start.LastInside;
  Node := Start;
  while Node <> Stop do
  begin
    Node := Node.NextElement;
    if not Query.Offer(Node) then
      Exit;
  end;
end;

type
  TSoupDirection = (sdInside, sdChildren, sdParents, sdNextSiblings,
    sdPreviousSiblings, sdNext, sdPrevious);

{ all searches go through here; they differ in the direction only }
function Search(Start: TSoupNode; Direction: TSoupDirection;
  const Name: TSoupFilter; const Attr: array of TSoupAttrFilter;
  const Text: TSoupFilter; Limit: Integer; Func: TSoupMatchFunc = nil):
  TSoupNodeList;
var
  Query: TSoupQuery;
  Node: TSoupNode;
begin
  Query := TSoupQuery.Create(Name, Attr, Text, Limit, Func);
  try
    if Direction in [sdInside, sdChildren] then
      SearchInside(Start, Query, Direction = sdInside)
    else
    begin
      { step on until the end or until there are enough }
      Node := Start;
      repeat
        case Direction of
          sdParents: Node := Node.FParent;
          sdNextSiblings: Node := Node.NextSibling;
          sdPreviousSiblings: Node := Node.PreviousSibling;
          sdNext: Node := Node.NextElement;
        else
          Node := Node.PreviousElement;
        end;
      until (Node = nil) or not Query.Offer(Node);
    end;
    Result := Query.Take;
  finally
    Query.Free;
  end;
end;

{ nil for an empty list }
function FirstOf(const List: TSoupNodeList): TSoupNode;
begin
  if List = nil then
    Result := nil
  else
    Result := List[0];
end;

function Inside(Recursive: Boolean): TSoupDirection;
begin
  if Recursive then
    Result := sdInside
  else
    Result := sdChildren;
end;

function TSoupNode.Find(const AName: TSoupFilter): TSoupNode;
begin
  Result := FirstOf(Search(Self, sdInside, AName, [], Everything, 1));
end;

function TSoupNode.Find(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Recursive: Boolean): TSoupNode;
begin
  { the limit 1 ends the search at the first hit }
  Result := FirstOf(Search(Self, Inside(Recursive), AName, Attr, Everything,
    1));
end;

function TSoupNode.Find(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
  Recursive: Boolean): TSoupNode;
begin
  Result := FirstOf(Search(Self, Inside(Recursive), AName, Attr, AText, 1));
end;

function TSoupNode.Find(Func: TSoupMatchFunc): TSoupNode;
begin
  Result := FirstOf(Search(Self, sdInside, Everything, [], Everything, 1,
    Func));
end;

function TSoupNode.FindAll(const AName: TSoupFilter): TSoupNodeList;
begin
  Result := Search(Self, sdInside, AName, [], Everything, 0);
{ the limit 0 means all }
end;

function TSoupNode.FindAll(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer; Recursive: Boolean):
  TSoupNodeList;
begin
  Result := Search(Self, Inside(Recursive), AName, Attr, Everything, Limit);
end;

function TSoupNode.FindAll(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; const AText: TSoupFilter;
  Limit: Integer; Recursive: Boolean): TSoupNodeList;
begin
  Result := Search(Self, Inside(Recursive), AName, Attr, AText, Limit);
end;

function TSoupNode.FindAll(Func: TSoupMatchFunc; Limit: Integer):
  TSoupNodeList;
begin
  Result := Search(Self, sdInside, Everything, [], Everything, Limit, Func);
end;

function TSoupNode.FindText(const AText: TSoupFilter): TSoupNode;
begin
  Result := FirstOf(Search(Self, sdInside, Everything, [], AText, 1));
end;

{ only texts are found when neither a name nor attributes are given }
function TSoupNode.FindAllText(const AText: TSoupFilter; Limit: Integer):
  TSoupNodeList;
begin
  Result := Search(Self, sdInside, Everything, [], AText, Limit);
end;

function TSoupNode.FindParent(const AName: TSoupFilter): TSoupNode;
begin
  Result := FindParent(AName, []);
end;

function TSoupNode.FindParent(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter): TSoupNode;
begin
  Result := FirstOf(FindParents(AName, Attr, 1));
end;

function TSoupNode.FindParents(const AName: TSoupFilter): TSoupNodeList;
begin
  Result := FindParents(AName, []);
end;

function TSoupNode.FindParents(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer): TSoupNodeList;
begin
  Result := Search(Self, sdParents, AName, Attr, Everything, Limit);
end;

function TSoupNode.FindNextSibling(const AName: TSoupFilter): TSoupNode;
begin
  Result := FindNextSibling(AName, []);
end;

function TSoupNode.FindNextSibling(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter): TSoupNode;
begin
  Result := FirstOf(FindNextSiblings(AName, Attr, 1));
end;

function TSoupNode.FindNextSiblings(const AName: TSoupFilter): TSoupNodeList;
begin
  Result := FindNextSiblings(AName, []);
end;

function TSoupNode.FindNextSiblings(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer): TSoupNodeList;
begin
  Result := Search(Self, sdNextSiblings, AName, Attr, Everything, Limit);
end;

function TSoupNode.FindPreviousSibling(const AName: TSoupFilter): TSoupNode;
begin
  Result := FindPreviousSibling(AName, []);
end;

function TSoupNode.FindPreviousSibling(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter): TSoupNode;
begin
  Result := FirstOf(FindPreviousSiblings(AName, Attr, 1));
end;

function TSoupNode.FindPreviousSiblings(const AName: TSoupFilter):
  TSoupNodeList;
begin
  Result := FindPreviousSiblings(AName, []);
end;

function TSoupNode.FindPreviousSiblings(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer): TSoupNodeList;
begin
  Result := Search(Self, sdPreviousSiblings, AName, Attr, Everything, Limit);
end;

function TSoupNode.FindNext(const AName: TSoupFilter): TSoupNode;
begin
  Result := FindNext(AName, []);
end;

function TSoupNode.FindNext(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter): TSoupNode;
begin
  Result := FirstOf(FindAllNext(AName, Attr, 1));
end;

function TSoupNode.FindAllNext(const AName: TSoupFilter): TSoupNodeList;
begin
  Result := FindAllNext(AName, []);
end;

function TSoupNode.FindAllNext(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer): TSoupNodeList;
begin
  Result := Search(Self, sdNext, AName, Attr, Everything, Limit);
end;

function TSoupNode.FindPrevious(const AName: TSoupFilter): TSoupNode;
begin
  Result := FindPrevious(AName, []);
end;

function TSoupNode.FindPrevious(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter): TSoupNode;
begin
  Result := FirstOf(FindAllPrevious(AName, Attr, 1));
end;

function TSoupNode.FindAllPrevious(const AName: TSoupFilter): TSoupNodeList;
begin
  Result := FindAllPrevious(AName, []);
end;

function TSoupNode.FindAllPrevious(const AName: TSoupFilter;
  const Attr: array of TSoupAttrFilter; Limit: Integer): TSoupNodeList;
begin
  Result := Search(Self, sdPrevious, AName, Attr, Everything, Limit);
end;

function TSoupNode.Select(const Selector: string; Limit: Integer):
  TSoupNodeList;
var
  Compiled: TSelectorList;
  Node: TSoupNode;
  N: Integer;
begin
  Result := nil;
  N := 0;
  { the selector is read once and then tried on each tag }
  Compiled := SoupSelect.CompileSelector(Selector);
  try
    Node := SoupSelect.NextTagInside(Self, Self);
    while Node <> nil do
    begin
      if Compiled.Matches(Node, Self) then
      begin
        if N = Length(Result) then
          SetLength(Result, N * 2 + 4);
        Result[N] := Node;
        Inc(N);
        { a limit of 0 or less is never reached }
        if N = Limit then
          Break;
      end;
      Node := SoupSelect.NextTagInside(Self, Node);
    end;
  finally
    Compiled.Free;
  end;
  SetLength(Result, N);
end;

function TSoupNode.SelectOne(const Selector: string): TSoupNode;
begin
  Result := FirstOf(Select(Selector, 1));
end;

function TSoupNode.Matches(const Selector: string): Boolean;
var
  Compiled: TSelectorList;
begin
  Compiled := SoupSelect.CompileSelector(Selector);
  try
    Result := IsTag and not (Self is TBeautifulSoup) and
      Compiled.Matches(Self, Self);
  finally
    Compiled.Free;
  end;
end;

{ this tag or the nearest one above it that fits }
function TSoupNode.Closest(const Selector: string): TSoupNode;
var
  Compiled: TSelectorList;
begin
  Compiled := SoupSelect.CompileSelector(Selector);
  try
    Result := Self;
    while (Result <> nil) and ((Result is TBeautifulSoup) or
      not Result.IsTag or not Compiled.Matches(Result, Self)) do
      Result := Result.FParent;
  finally
    Compiled.Free;
  end;
end;

{ ---- TSoupNode: text ---- }

{ what counts as text: inside a script, the script }
function TSoupNode.MainKinds: TSoupNodeKinds;
var
  Special: TSoupNodeKind;
begin
  if IsTag and StringKind(FName, Special) then
    Result := [Special]
  else
    Result := CONTENT_KINDS;
end;

{ all texts below this node in their order }
procedure TSoupNode.CollectText(var List: TStringArray; var N: Integer;
  Kinds: TSoupNodeKinds; Strip: Boolean);
var
  I: Integer;
  S: string;
begin
  if IsTag then
  begin
    for I := 0 to FCount - 1 do
      FContents[I].CollectText(List, N, Kinds, Strip);
    Exit;
  end;
  if not (FKind in Kinds) then
    Exit;
  S := FText;
  { texts of white space alone are left out }
  if Strip then
  begin
    S := StripText(S);
    if S = '' then
      Exit;
  end;
  if N = Length(List) then
    SetLength(List, N * 2 + 8);
  List[N] := S;
  Inc(N);
end;

function TSoupNode.Strings: TStringArray;
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  CollectText(Result, N, MainKinds, False);
  SetLength(Result, N);
end;

function TSoupNode.StrippedStrings: TStringArray;
var
  N: Integer;
begin
  Result := nil;
  N := 0;
  CollectText(Result, N, MainKinds, True);
  SetLength(Result, N);
end;

function TSoupNode.GetText(const Separator: string; Strip: Boolean): string;
begin
  if Strip then
    Result := JoinText(StrippedStrings, Separator)
  else
    Result := JoinText(Strings, Separator);
end;

{ go down as long as there is exactly one child; nil when there is more or
  nothing }
function TSoupNode.OnlyText: TSoupNode;
begin
  Result := Self;
  while (Result <> nil) and Result.IsTag do
    if Result.FCount = 1 then
      Result := Result.FContents[0]
    else
      Result := nil;
end;

function TSoupNode.OnlyString: string;
var
  Node: TSoupNode;
begin
  Node := OnlyText;
  if Node = nil then
    Result := ''
  else
    Result := Node.FText;
end;

{ the text replaces everything inside }
procedure TSoupNode.SetString(const Value: string);
begin
  Clear;
  Append(Value);
end;

{ ---- TSoupNode: markup ---- }

{ replace the encoding in a text such as text/html; charset=... }
function Utf8Content(const S: string): string;
var
  M: TReMatchList;
  I, From: Integer;
begin
  Result := '';
  From := 1;
  M := Re.ReFindIter('((^|;)\s*charset=)([^;]*)', S, Re.RE_MULTILINE);
  for I := 0 to High(M) do
  begin
    { the part before the hit and the word charset= stay }
    Result := Result + Copy(S, From, M[I].ByteStart + 1 - From) +
      M[I].Group(1) + 'utf-8';
    From := M[I].ByteEnd + 1;
    M[I].Free;
  end;
  Result := Result + Copy(S, From, MaxInt);
end;

{ the start or the end tag as text }
function TSoupNode.FormatTag(Opening: Boolean; Formatter: TSoupFormatter):
  string;
var
  Order: array of Integer;
  I, J, K: Integer;
  Value: string;
begin
  if not Opening then
    Exit('</' + FName + '>');
  Result := '<' + FName;
  { in the order of their names }
  { sort the places and not the attributes, so that the tag keeps its order }
  Order := nil;
  SetLength(Order, Length(FAttrs));
  for I := 0 to High(FAttrs) do
  begin
    J := I;
    { insertion sort; there are only a few }
    while (J > 0) and
      (CompareStr(FAttrs[Order[J - 1]].Name, FAttrs[I].Name) > 0) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
  end;
  for K := 0 to High(Order) do
  begin
    I := Order[K];
    Result := Result + ' ' + FAttrs[I].Name;
    { in this format an empty attribute has only its name }
    if (Formatter = sfHtml5) and (FAttrs[I].Value = '') and
      not FAttrs[I].IsList then
      Continue;
    { the text is written as UTF-8, whatever the page said before }
    case FAttrs[I].Charset of
      1: Value := 'utf-8';
      2: Value := Utf8Content(FAttrs[I].Value);
    else
      Value := FAttrs[I].Value;
    end;
    Result := Result + '=' + QuoteAttribute(Substitute(Value, Formatter));
  end;
  { <br/>, but <br> in HTML 5 }
  if (Formatter <> sfHtml5) and (FCount = 0) and IsVoidTag(FName) then
    Result := Result + '/';
  Result := Result + '>';
end;

{ the markup of a node that is no tag }
function TSoupNode.OutputReady(Formatter: TSoupFormatter): string;
begin
  case FKind of
    skComment: Result := '<!--' + FText + '-->';
    skCData: Result := '<![CDATA[' + FText + ']]>';
    skInstruction: Result := '<?' + FText + '>';
    skDeclaration: Result := '<?' + FText + '?>';
    skDoctype: Result := '<!DOCTYPE ' + FText + '>' + #10;
  else
    { text inside these two is not escaped }
    if (FParent <> nil) and ((FParent.FName = 'script') or
      (FParent.FName = 'style')) then
      Result := FText
    else
      Result := Substitute(FText, Formatter);
  end;
end;

type
  { puts the markup together }
  TSoupWriter = class
    Text: string;
    Used: Integer;
    Formatter: TSoupFormatter;
    { -1: no lines }
    Level: Integer;
    { inside a pre: as it is }
    Literal: Boolean;
    procedure Put(const S: string);
    procedure Piece(const S: string; Before, After: Boolean);
    procedure Node(N: TSoupNode);
    procedure Contents(N: TSoupNode);
    function Finish: string;
  end;

{ append to a buffer that grows in large steps }
procedure TSoupWriter.Put(const S: string);
begin
  if S = '' then
    Exit;
  if Used + Length(S) > Length(Text) then
    SetLength(Text, (Used + Length(S)) * 2 + 64);
  Move(S[1], Text[Used + 1], Length(S));
  Inc(Used, Length(S));
end;

{ one piece with indent before it and a line end after it, when lines are
  wanted }
procedure TSoupWriter.Piece(const S: string; Before, After: Boolean);
begin
  if S = '' then
    Exit;
  if (Level >= 0) and Before then
    Put(StringOfChar(' ', Level));
  Put(S);
  if (Level >= 0) and After then
    Put(#10);
end;

procedure TSoupWriter.Contents(N: TSoupNode);
var
  I: Integer;
begin
  for I := 0 to N.FCount - 1 do
    Node(N.FContents[I]);
end;

procedure TSoupWriter.Node(N: TSoupNode);
var
  S: string;
  Opens: Boolean;
begin
  if not N.IsTag then
  begin
    S := N.OutputReady(Formatter);
    { white space at the ends belongs to the lines of the source }
    if (Level >= 0) and not Literal then
      S := StripText(S);
    Piece(S, not Literal, not Literal);
    Exit;
  end;
  S := N.FormatTag(True, Formatter);
  { without content and end tag }
  if (N.FCount = 0) and IsVoidTag(N.FName) then
  begin
    Piece(S, not Literal, not Literal);
    Exit;
  end;
  { the first tag whose white space must stay }
  Opens := not Literal and KeepsSpace(N.FName);
  Piece(S, not Literal, not Literal and not Opens);
  { no indent and no line ends until its end tag }
  if Opens then
    Literal := True;
  { one column more for what is inside }
  if Level >= 0 then
    Inc(Level);
  Contents(N);
  if Level >= 0 then
    Dec(Level);
  if Opens then
    Literal := False;
  { the end tag stands right after the content, but a line end follows it }
  Piece(N.FormatTag(False, Formatter), not Literal and not Opens,
    not Literal);
end;

function TSoupWriter.Finish: string;
begin
  Result := Copy(Text, 1, Used);
end;

{ IndentLevel -1 writes everything as it is; from 0 on each tag is on its own
  line }
function TSoupNode.Decode(Formatter: TSoupFormatter; IndentLevel: Integer):
  string;
var
  Writer: TSoupWriter;
begin
  Writer := TSoupWriter.Create;
  try
    Writer.Formatter := Formatter;
    Writer.Level := IndentLevel;
    { the document itself has no tag }
    if Self is TBeautifulSoup then
      Writer.Contents(Self)
    else
      Writer.Node(Self);
    Result := Writer.Finish;
  finally
    Writer.Free;
  end;
end;

function TSoupNode.DecodeContents(Formatter: TSoupFormatter;
  IndentLevel: Integer): string;
var
  Writer: TSoupWriter;
begin
  Writer := TSoupWriter.Create;
  try
    Writer.Formatter := Formatter;
    Writer.Level := IndentLevel;
    Writer.Contents(Self);
    Result := Writer.Finish;
  finally
    Writer.Free;
  end;
end;

function TSoupNode.Prettify(Formatter: TSoupFormatter): string;
begin
  Result := Decode(Formatter, 0);
end;

{ ---- TSoupNode: changing ---- }

{ all ways of putting a node into the tree end here }
procedure TSoupNode.Insert(Position: Integer; Node: TSoupNode);
var
  I: Integer;
  Up: TSoupNode;
  List: TSoupNodeList;
begin
  if Node = nil then
    raise EPyValueError.Create('Cannot insert None into a tag.');
  { a whole document gives its parts }
  if Node is TBeautifulSoup then
  begin
    List := Node.Contents;
    for I := 0 to High(List) do
      Insert(Position + I, List[I]);
    Exit;
  end;
  { also not deeper inside of itself, where Python makes a loop }
  Up := Self;
  while Up <> nil do
  begin
    if Up = Node then
      raise EPyValueError.Create('Cannot insert a tag into itself.');
    Up := Up.FParent;
  end;
  { a place outside the list means its start or its end }
  if Position < 0 then
    Position := 0;
  if Position > FCount then
    Position := FCount;
  { moving inside the same tag }
  if Node.FParent = Self then
  begin
    if Node.FIndex = Position then
      Exit;
    { taking it out moves the later places down by one }
    if Node.FIndex < Position then
      Dec(Position);
  end;
  if Node.FParent <> nil then
    Node.FParent.TakeOut(Node);
  Node.MoveTo(FOwner);
  { put it at the end and then move the others up }
  AddLast(Node);
  for I := FCount - 1 downto Position + 1 do
  begin
    FContents[I] := FContents[I - 1];
    FContents[I].FIndex := I;
  end;
  FContents[Position] := Node;
  Node.FIndex := Position;
end;

{ a string becomes a text node }
procedure TSoupNode.Insert(Position: Integer; const AText: string);
begin
  Insert(Position, FOwner.NewString(AText));
end;

function TSoupNode.Append(Node: TSoupNode): TSoupNode;
begin
  Insert(FCount, Node);
  Result := Node;
end;

function TSoupNode.Append(const AText: string): TSoupNode;
begin
  Result := Append(FOwner.NewString(AText));
end;

procedure TSoupNode.Extend(const Nodes: TSoupNodeList);
var
  I: Integer;
begin
  { each one leaves its old place }
  for I := 0 to High(Nodes) do
    Append(Nodes[I]);
end;

procedure TSoupNode.InsertBefore(Node: TSoupNode);
begin
  if FParent = nil then
    raise EPyValueError.Create(
      'Element has no parent, so ''before'' has no meaning.');
  if Node = Self then
    raise EPyValueError.Create(
      'Can''t insert an element before itself.');
  { a place is all that is needed; the parent does the work }
  FParent.Insert(FIndex, Node);
end;

procedure TSoupNode.InsertAfter(Node: TSoupNode);
begin
  if FParent = nil then
    raise EPyValueError.Create(
      'Element has no parent, so ''after'' has no meaning.');
  if Node = Self then
    raise EPyValueError.Create(
      'Can''t insert an element after itself.');
  FParent.Insert(FIndex + 1, Node);
end;

{ out of the tree, but still usable }
function TSoupNode.Extract: TSoupNode;
begin
  if FParent <> nil then
    FParent.TakeOut(Self);
  Result := Self;
end;

{ out of the tree and empty; the object lives until the document is freed }
procedure TSoupNode.Decompose;
var
  I: Integer;
begin
  Extract;
  FDecomposed := True;
  { from the end, because each one leaves the list }
  for I := FCount - 1 downto 0 do
    FContents[I].Decompose;
  FContents := nil;
  FAttrs := nil;
  FName := '';
  FText := '';
end;

{ the nodes inside are only taken out }
procedure TSoupNode.Clear;
begin
  while FCount > 0 do
    TakeOut(FContents[FCount - 1]);
end;

{ returns the old node }
function TSoupNode.ReplaceWith(Node: TSoupNode): TSoupNode;
var
  Place: TSoupNode;
  At: Integer;
begin
  Result := Self;
  if FParent = nil then
    raise EPyValueError.Create('Cannot replace one element with another ' +
      'when the element to be replaced is not part of a tree.');
  { nothing to do }
  if Node = Self then
    Exit;
  if Node = FParent then
    raise EPyValueError.Create('Cannot replace a Tag with its parent.');
  { remember the place before leaving it }
  Place := FParent;
  At := FIndex;
  Place.TakeOut(Self);
  Place.Insert(At, Node);
end;

function TSoupNode.ReplaceWith(const AText: string): TSoupNode;
begin
  Result := ReplaceWith(FOwner.NewString(AText));
end;

{ put Outside in this place and this node into it }
function TSoupNode.Wrap(Outside: TSoupNode): TSoupNode;
begin
  ReplaceWith(Outside);
  Outside.Append(Self);
  Result := Outside;
end;

{ the content takes the place of the tag }
function TSoupNode.Unwrap: TSoupNode;
var
  Place: TSoupNode;
  At, I: Integer;
  List: TSoupNodeList;
begin
  if FParent = nil then
    raise EPyValueError.Create('Cannot replace an element with its ' +
      'contents when that element is not part of a tree.');
  Place := FParent;
  At := FIndex;
  Place.TakeOut(Self);
  List := Contents;
  { from the last to the first, always at the same place, gives the right
    order }
  for I := High(List) downto 0 do
    Place.Insert(At, List[I]);
  Result := Self;
end;

{ join texts that stand next to each other }
procedure TSoupNode.Smooth;
var
  I: Integer;
  A, B, Joined: TSoupNode;

  function Plain(N: TSoupNode): Boolean;
  begin
    { comments and the like stay apart }
    Result := N.FKind in [skText, skStylesheet, skScript, skTemplate,
      skRubyText, skRubyParenthesis];
  end;

begin
  for I := 0 to FCount - 1 do
    if FContents[I].IsTag then
      FContents[I].Smooth;
  { from the end, so that several in a row end up in one }
  for I := FCount - 2 downto 0 do
  begin
    A := FContents[I];
    B := FContents[I + 1];
    if Plain(A) and Plain(B) then
    begin
      Joined := FOwner.NewString(A.FText + B.FText);
      TakeOut(B);
      A.ReplaceWith(Joined);
    end;
  end;
end;

{ a deep copy with the same owner, outside the tree }
function TSoupNode.Clone: TSoupNode;
var
  I: Integer;
begin
  if IsTag then
    Result := TSoupNode.CreateNode(FOwner, FKind, FName)
  else
    Result := TSoupNode.CreateNode(FOwner, FKind, FText);
  { the array is copied, but the lists inside it are still shared until the
    next loop }
  Result.FAttrs := Copy(FAttrs);
  Result.FLine := FLine;
  Result.FColumn := FColumn;
  for I := 0 to High(FAttrs) do
    Result.FAttrs[I].Items := Copy(FAttrs[I].Items);
  for I := 0 to FCount - 1 do
    Result.AddLast(FContents[I].Clone);
end;

{ ---- TBeautifulSoup ---- }

constructor TBeautifulSoup.Create(const Markup: string);
var
  Parser: TSoupParser;
begin
  { the document is a tag, too, with a name that no page can have }
  inherited CreateNode(nil, skTag, '[document]');
  FOwner := Self;
  Parser := TSoupParser.Create(Self);
  try
    Parser.Feed(Markup);
    Parser.Close;
    { text after the last tag }
    Parser.EndData(skText);
  finally
    Parser.Free;
  end;
end;

{ free all nodes, also those that were taken out of the tree }
destructor TBeautifulSoup.Destroy;
var
  Node, Next: TSoupNode;
begin
  Node := FFirstOwned;
  while Node <> nil do
  begin
    { the link is gone once the node is freed }
    Next := Node.FNextOwned;
    Node.Free;
    Node := Next;
  end;
  inherited Destroy;
end;

{ put the node in front of the list of all nodes }
procedure TBeautifulSoup.Take(Node: TSoupNode);
begin
  Node.FOwner := Self;
  Node.FPrevOwned := nil;
  Node.FNextOwned := FFirstOwned;
  if FFirstOwned <> nil then
    FFirstOwned.FPrevOwned := Node;
  FFirstOwned := Node;
end;

{ take it out of that list }
procedure TBeautifulSoup.Release(Node: TSoupNode);
begin
  if Node.FPrevOwned <> nil then
    Node.FPrevOwned.FNextOwned := Node.FNextOwned
  else
    FFirstOwned := Node.FNextOwned;
  if Node.FNextOwned <> nil then
    Node.FNextOwned.FPrevOwned := Node.FPrevOwned;
  Node.FOwner := nil;
end;

function TBeautifulSoup.NewTag(const AName: string): TSoupNode;
begin
  Result := TSoupNode.CreateNode(Self, skTag, AName);
end;

function TBeautifulSoup.NewTag(const AName: string;
  const AttrPairs: array of string; const AText: string): TSoupNode;
var
  I: Integer;
begin
  { names and values take turns }
  if Odd(Length(AttrPairs)) then
    raise EPyValueError.Create('NewTag needs a value for each name');
  Result := NewTag(AName);
  for I := 0 to Length(AttrPairs) div 2 - 1 do
    Result.SetItem(AttrPairs[2 * I], AttrPairs[2 * I + 1]);
  if AText <> '' then
    Result.Append(AText);
end;

function TBeautifulSoup.NewString(const AText: string; AKind: TSoupNodeKind):
  TSoupNode;
begin
  if AKind = skTag then
    raise EPyValueError.Create('NewString makes texts, NewTag makes tags');
  Result := TSoupNode.CreateNode(Self, AKind, AText);
end;

{ ---- the rest ---- }

function Parse(const Markup: string): TBeautifulSoup;
begin
  Result := TBeautifulSoup.Create(Markup);
end;

{ write a name so that it can stand in a selector }
function CssEscape(const Ident: string): string;
var
  I: Integer;
  C: Char;
begin
  { a minus sign alone }
  if Ident = '-' then
    Exit('\-');
  Result := '';
  for I := 1 to Length(Ident) do
  begin
    C := Ident[I];
    { the character 0 becomes the replacement character }
    if C = #0 then
      Result := Result + #$EF#$BF#$BD
    { control characters, and a digit at the start, are written as their
      number, with a space that ends it }
    else if (C in [#1..#31, #127]) or ((C in ['0'..'9']) and
      ((I = 1) or ((I = 2) and (Ident[1] = '-')))) then
      Result := Result + '\' + LowerCase(HexStr(Ord(C),
        { one digit up to 15, two above }
        1 + Ord(Ord(C) > 15))) + ' '
    else if C in ['-', '_', '0'..'9', 'a'..'z', 'A'..'Z', #$80..#$FF] then
      Result := Result + C
    { any other sign gets a backslash }
    else
      Result := Result + '\' + C;
  end;
end;

initialization
  InitCriticalSection(NamedCharsLock);

finalization
  DoneCriticalSection(NamedCharsLock);

end.
