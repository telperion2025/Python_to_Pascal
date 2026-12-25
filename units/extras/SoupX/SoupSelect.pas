unit SoupSelect;

{ SoupSelect - the CSS selectors of SoupX (after soupsieve; original
  implementation, units/extras). Use Select and SelectOne of SoupX.

  Known are names, *, #id, .class, attributes with all their comparisons
  and the marks i and s, the combinators (space, >, + and ~), lists with
  commas, and the pseudo-classes :is, :where, :matches, :not, :has,
  :nth-child and its relatives ("of" included), :first-child and its
  relatives, :root, :empty, :scope, :-soup-contains (:contains),
  :-soup-contains-own, :link, :any-link, :checked, :disabled, :enabled,
  :required and :optional. Pseudo-classes for what a user does (:hover,
  :focus, :visited...) find nothing. :checked goes by the attributes alone:
  the option that a list shows when none has "selected" is not found.
  "html.parser" knows no name spaces, so ns|name finds nothing, *|name is
  the same as name, and before an attribute they have no effect. As in a
  browser, what is inside of a template tag is not part of the page. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, SoupX;

type
  TSelectorList = class;

  TSelectorAttr = record
    Name: string;
    { '', '=', '~=', '|=', '^=', '$=', '*=' or '!=' }
    Compare: string;
    Value: string;
    IgnoreCase: Boolean;
  end;

  TSelectorNth = record
    { every A-th, starting with number B }
    A, B: Int64;
    OfType, FromEnd: Boolean;
    { counts only what these find; may be nil }
    Among: TSelectorList;
  end;

  TSelectorSubKind = (ssIs, ssNot, ssHas);

  TSelectorSub = record
    Kind: TSelectorSubKind;
    List: TSelectorList;
  end;

  TSelectorContains = record
    Own: Boolean;
    Texts: TStringArray;
  end;

  { what stands between two combinators, and what stands before it }
  TSelectorPart = class
  private
    FName: string;
    FIds, FClasses: TStringArray;
    FAttrs: array of TSelectorAttr;
    FNth: array of TSelectorNth;
    FSubs: array of TSelectorSub;
    FContains: array of TSelectorContains;
    FRoot, FEmpty, FScope, FNever, FAnchor, FUsed: Boolean;
    FBefore: TSelectorPart;
    FCombinator: Char;
    function MatchesAlone(Node, Scope, Anchor: TSoupNode): Boolean;
    function MatchesNth(Node, Scope: TSoupNode; const N: TSelectorNth):
      Boolean;
  public
    destructor Destroy; override;
    function Matches(Node, Scope, Anchor: TSoupNode): Boolean;
  end;

  { selectors with commas between them }
  TSelectorList = class
  private
    FParts: array of TSelectorPart;
    function HasInside(Node, Scope: TSoupNode): Boolean;
  public
    destructor Destroy; override;
    { Scope: the node the search started from }
    function Matches(Node, Scope: TSoupNode): Boolean;
  end;

{ the next tag inside of Start after Node; does not go into templates.
  Start with Node = Start; nil at the end }
function NextTagInside(Start, Node: TSoupNode): TSoupNode;

{ ESoupSelectorError when the selector is wrong }
function CompileSelector(const Selector: string): TSelectorList;

implementation

uses
  SysUtils;

const
  LINK_CSS = ':is(a, area)[href]';
  CHECKED_CSS = 'input[type=checkbox i][checked], ' +
    'input[type=radio i][checked], option[selected]';
  DISABLED_CSS =
    ':is(input, button, select, textarea, fieldset, optgroup, option)' +
    '[disabled], ' +
    'fieldset[disabled] > :is(input, button, select, textarea, fieldset), ' +
    'fieldset[disabled] > :not(legend:nth-of-type(1)) ' +
    ':is(input, button, select, textarea, fieldset), ' +
    'optgroup[disabled] > option';
  ENABLED_CSS =
    ':is(input, button, select, textarea, fieldset, optgroup, option)' +
    ':not(:disabled)';
  NO_REQUIRED = '[type=hidden i], [type=range i], [type=color i], ' +
    '[type=submit i], [type=image i], [type=reset i], [type=button i]';
  REQUIRED_CSS = 'input:not(' + NO_REQUIRED + ')[required], ' +
    ':is(textarea, select)[required]';
  OPTIONAL_CSS = ':is(input, textarea, select):not([required]), ' +
    'input:is(' + NO_REQUIRED + ')';

  { attributes whose values have no upper and lower case in HTML }
  CASELESS: array[0..45] of string = (
    'accept', 'accept-charset', 'align', 'alink', 'axis', 'bgcolor',
    'charset', 'checked', 'clear', 'codetype', 'color', 'compact',
    'declare', 'defer', 'dir', 'direction', 'disabled', 'enctype', 'face',
    'frame', 'hreflang', 'http-equiv', 'lang', 'language', 'link', 'media',
    'method', 'multiple', 'nohref', 'noresize', 'noshade', 'nowrap',
    'readonly', 'rel', 'rev', 'rules', 'scope', 'scrolling', 'selected',
    'shape', 'target', 'text', 'type', 'valign', 'valuetype', 'vlink');

  { how deep brackets may be inside of each other }
  MAX_DEPTH = 200;

function IsCaseless(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(CASELESS) do
    if CASELESS[I] = Name then
      Exit(True);
  Result := False;
end;

{ the element that the page starts with, or the top of a tree that was
  taken out of a page }
function RootOf(Node: TSoupNode): TSoupNode;
var
  I: Integer;
  List: TSoupNodeList;
begin
  Result := Node;
  while Result.Parent <> nil do
    Result := Result.Parent;
  if Result is TBeautifulSoup then
  begin
    List := Result.Contents;
    Result := nil;
    for I := 0 to High(List) do
      if List[I].IsTag then
        Exit(List[I]);
  end;
end;

function IsTemplate(Node: TSoupNode): Boolean;
begin
  Result := Node.IsTag and (LowerCase(Node.Name) = 'template');
end;

function TagParent(Node: TSoupNode): TSoupNode;
begin
  Result := Node.Parent;
  if (Result <> nil) and
    ((Result is TBeautifulSoup) or IsTemplate(Result)) then
    Result := nil;
end;

{ as NextElement, without the insides of templates and with an end }
function NextInside(Start, Node: TSoupNode): TSoupNode;
begin
  if (Node.ContentCount > 0) and not IsTemplate(Node) then
    Exit(Node.NextElement);
  Result := nil;
  while (Node <> Start) and (Result = nil) do
  begin
    Result := Node.NextSibling;
    Node := Node.Parent;
  end;
end;

function NextTagInside(Start, Node: TSoupNode): TSoupNode;
begin
  Result := NextInside(Start, Node);
  while (Result <> nil) and not Result.IsTag do
    Result := NextInside(Start, Result);
end;

function PreviousTag(Node: TSoupNode): TSoupNode;
begin
  Result := Node.PreviousSibling;
  while (Result <> nil) and not Result.IsTag do
    Result := Result.PreviousSibling;
end;

function NextTag(Node: TSoupNode): TSoupNode;
begin
  Result := Node.NextSibling;
  while (Result <> nil) and not Result.IsTag do
    Result := Result.NextSibling;
end;

{ comments and the like are no content }
function IsContent(Node: TSoupNode): Boolean;
begin
  Result := not (Node.Kind in [skTag, skComment, skCData, skInstruction,
    skDeclaration, skDoctype]);
end;

function HasBlack(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if not (S[I] in [' ', #9, #10, #12, #13]) then
      Exit(True);
  Result := False;
end;

function IsRoot(Node: TSoupNode): Boolean;
var
  Other: TSoupNode;

  function Disturbs(N: TSoupNode): Boolean;
  begin
    Result := N.IsTag or (N.Kind = skCData) or
      (IsContent(N) and HasBlack(N.Text));
  end;

begin
  if RootOf(Node) <> Node then
    Exit(False);
  Other := Node.PreviousSibling;
  while Other <> nil do
  begin
    if Disturbs(Other) then
      Exit(False);
    Other := Other.PreviousSibling;
  end;
  Other := Node.NextSibling;
  while Other <> nil do
  begin
    if Disturbs(Other) then
      Exit(False);
    Other := Other.NextSibling;
  end;
  Result := True;
end;

function IsEmpty(Node: TSoupNode): Boolean;
var
  I: Integer;
  List: TSoupNodeList;
begin
  if IsTemplate(Node) then
    Exit(True);
  List := Node.Contents;
  for I := 0 to High(List) do
    if List[I].IsTag or (IsContent(List[I]) and HasBlack(List[I].Text)) then
      Exit(False);
  Result := True;
end;

function AllText(Node: TSoupNode): string;
var
  Next: TSoupNode;
begin
  Result := '';
  Next := NextInside(Node, Node);
  while Next <> nil do
  begin
    if IsContent(Next) then
      Result := Result + Next.Text;
    Next := NextInside(Node, Next);
  end;
end;

function HasOneOf(const Text: string; const Texts: TStringArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Texts) do
    if (Texts[I] = '') or (Pos(Texts[I], Text) > 0) then
      Exit(True);
  Result := False;
end;

{ whether a text of the tag's own, between two tags, has one of these }
function OwnTextHas(Node: TSoupNode; const Texts: TStringArray): Boolean;
var
  I: Integer;
  List: TSoupNodeList;
  Text: string;
  Some: Boolean;
begin
  Result := False;
  Text := '';
  Some := False;
  List := Node.Contents;
  for I := 0 to High(List) do
    if IsContent(List[I]) then
    begin
      Text := Text + List[I].Text;
      Some := True;
    end
    else if List[I].IsTag then
    begin
      if Some and HasOneOf(Text, Texts) then
        Exit(True);
      Text := '';
      Some := False;
    end;
  if Some then
    Result := HasOneOf(Text, Texts);
end;

{ ---- TSelectorPart ---- }

destructor TSelectorPart.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FNth) do
    FNth[I].Among.Free;
  for I := 0 to High(FSubs) do
    FSubs[I].List.Free;
  FBefore.Free;
  inherited Destroy;
end;

function MatchesAttr(Node: TSoupNode; const A: TSelectorAttr): Boolean;
var
  I, From: Integer;
  Value: string;
  Found: Boolean;
begin
  Found := False;
  Value := '';
  for I := 0 to High(Node.Attrs) do
    if LowerCase(Node.Attrs[I].Name) = A.Name then
    begin
      Found := True;
      Value := Node.Attrs[I].Value;
      Break;
    end;
  if not Found then
    Exit(A.Compare = '!=');
  if A.Compare = '' then
    Exit(True);
  if A.IgnoreCase then
    Value := LowerCase(Value);
  case A.Compare[1] of
    '=':
      Result := Value = A.Value;
    '!':
      Result := Value <> A.Value;
    '^':
      Result := (A.Value <> '') and
        (Copy(Value, 1, Length(A.Value)) = A.Value);
    '$':
      Result := (A.Value <> '') and (Length(Value) >= Length(A.Value)) and
        (Copy(Value, Length(Value) - Length(A.Value) + 1, MaxInt) =
        A.Value);
    '*':
      Result := (A.Value <> '') and (Pos(A.Value, Value) > 0);
    '|':
      Result := (Value = A.Value) or
        (Copy(Value, 1, Length(A.Value) + 1) = A.Value + '-');
  else
    { one of the words }
    Result := False;
    if (A.Value = '') or not HasBlack(A.Value) then
      Exit;
    From := 1;
    for I := 1 to Length(Value) + 1 do
      if (I > Length(Value)) or
        (Value[I] in [' ', #9, #10, #12, #13]) then
      begin
        if Copy(Value, From, I - From) = A.Value then
          Exit(True);
        From := I + 1;
      end;
  end;
end;

function TSelectorPart.MatchesNth(Node, Scope: TSoupNode;
  const N: TSelectorNth): Boolean;
var
  Other: TSoupNode;
  Number: Int64;
begin
  if (N.Among <> nil) and not N.Among.Matches(Node, Scope) then
    Exit(False);
  Number := 1;
  Other := Node;
  repeat
    if N.FromEnd then
      Other := NextTag(Other)
    else
      Other := PreviousTag(Other);
    if Other = nil then
      Break;
    if N.OfType and (LowerCase(Other.Name) <> LowerCase(Node.Name)) then
      Continue;
    if (N.Among <> nil) and not N.Among.Matches(Other, Scope) then
      Continue;
    Inc(Number);
  until False;
  if N.A = 0 then
    Result := Number = N.B
  else
    Result := ((Number - N.B) mod N.A = 0) and ((Number - N.B) div N.A >= 0);
end;

function TSelectorPart.MatchesAlone(Node, Scope, Anchor: TSoupNode): Boolean;
var
  I, J: Integer;
  Words: TStringArray;
  Whole: string;
  Found: Boolean;
begin
  if FAnchor then
    Exit(Node = Anchor);
  Result := False;
  if FNever then
    Exit;
  if (FName <> '') and (FName <> '*') and (LowerCase(Node.Name) <> FName) then
    Exit;
  if FScope then
    if Scope is TBeautifulSoup then
    begin
      if RootOf(Scope) <> Node then
        Exit;
    end
    else if Scope <> Node then
      Exit;
  if FRoot and not IsRoot(Node) then
    Exit;
  for I := 0 to High(FIds) do
    if not Node.HasAttr('id') or (Node['id'] <> FIds[I]) then
      Exit;
  if FClasses <> nil then
  begin
    Words := Node.GetAttrList('class');
    if (Length(Words) = 1) and (Pos(' ', Words[0]) > 0) then
    begin
      { a value that a program has set }
      Whole := Words[0];
      Words := Whole.Split([' ', #9, #10, #12, #13]);
    end;
    for I := 0 to High(FClasses) do
    begin
      Found := False;
      for J := 0 to High(Words) do
        if Words[J] = FClasses[I] then
          Found := True;
      if not Found then
        Exit;
    end;
  end;
  for I := 0 to High(FAttrs) do
    if not MatchesAttr(Node, FAttrs[I]) then
      Exit;
  for I := 0 to High(FNth) do
    if not MatchesNth(Node, Scope, FNth[I]) then
      Exit;
  if FEmpty and not IsEmpty(Node) then
    Exit;
  for I := 0 to High(FSubs) do
    case FSubs[I].Kind of
      ssIs:
        if not FSubs[I].List.Matches(Node, Scope) then
          Exit;
      ssNot:
        if FSubs[I].List.Matches(Node, Scope) then
          Exit;
      ssHas:
        if not FSubs[I].List.HasInside(Node, Scope) then
          Exit;
    end;
  for I := 0 to High(FContains) do
    if FContains[I].Own then
    begin
      if not OwnTextHas(Node, FContains[I].Texts) then
        Exit;
    end
    else if not HasOneOf(AllText(Node), FContains[I].Texts) then
      Exit;
  Result := True;
end;

function TSelectorPart.Matches(Node, Scope, Anchor: TSoupNode): Boolean;
var
  Other: TSoupNode;
begin
  Result := MatchesAlone(Node, Scope, Anchor);
  if not Result or (FBefore = nil) then
    Exit;
  Other := Node;
  repeat
    if FCombinator in [' ', '>'] then
      Other := TagParent(Other)
    else
      Other := PreviousTag(Other);
    Result := (Other <> nil) and FBefore.Matches(Other, Scope, Anchor);
  until Result or (Other = nil) or (FCombinator in ['>', '+']);
end;

{ ---- TSelectorList ---- }

destructor TSelectorList.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    FParts[I].Free;
  inherited Destroy;
end;

function TSelectorList.Matches(Node, Scope: TSoupNode): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    if FParts[I].Matches(Node, Scope, nil) then
      Exit(True);
  Result := False;
end;

{ :has: whether something inside of Node, or after it, is found }
function TSelectorList.HasInside(Node, Scope: TSoupNode): Boolean;
var
  I: Integer;
  Part, First: TSelectorPart;
  Top: TSoupNode;

  function Inside(Start: TSoupNode): Boolean;
  var
    Next: TSoupNode;
  begin
    Result := True;
    Next := NextTagInside(Start, Start);
    while Next <> nil do
    begin
      if Part.Matches(Next, Scope, Node) then
        Exit;
      Next := NextTagInside(Start, Next);
    end;
    Result := False;
  end;

begin
  Result := True;
  for I := 0 to High(FParts) do
  begin
    Part := FParts[I];
    First := Part;
    while not First.FBefore.FAnchor do
      First := First.FBefore;
    if First.FCombinator in [' ', '>'] then
    begin
      if Inside(Node) then
        Exit;
    end
    else
    begin
      Top := NextTag(Node);
      while Top <> nil do
      begin
        if Part.Matches(Top, Scope, Node) or Inside(Top) then
          Exit;
        Top := NextTag(Top);
      end;
    end;
  end;
  Result := False;
end;

{ ---- the parser ---- }

type
  TSelectorParser = class
  private
    S: string;
    P: Integer;
    Depth: Integer;
    procedure Fail(const What: string);
    function Peek(Ahead: Integer = 0): Char;
    { skips white space and comments; whether there was some }
    function SkipSpace: Boolean;
    function IdentStarts(At: Integer): Boolean;
    function Escaped: string;
    function Ident: string;
    { an identifier or a text in quotes }
    function Value: string;
    { whether there was one that html.parser does not know }
    function SkipNameSpace: Boolean;
    procedure Attribute(Part: TSelectorPart);
    procedure Pseudo(Part: TSelectorPart; InHas: Boolean);
    procedure Nth(Part: TSelectorPart; const Name: string; InHas: Boolean);
    procedure AddSub(Part: TSelectorPart; Kind: TSelectorSubKind;
      List: TSelectorList);
    function Compound(InHas: Boolean): TSelectorPart;
    function Complex(Relative, InHas: Boolean): TSelectorPart;
    { up to the closing bracket when Closed, else to the end }
    function List(Closed, Relative, Forgive, InHas: Boolean): TSelectorList;
  end;

procedure TSelectorParser.Fail(const What: string);
begin
  raise ESoupSelectorError.CreateFmt('%s at position %d of the selector %s',
    [What, P - 1, S]);
end;

function TSelectorParser.Peek(Ahead: Integer): Char;
begin
  if P + Ahead <= Length(S) then
    Result := S[P + Ahead]
  else
    Result := #0;
end;

function TSelectorParser.SkipSpace: Boolean;
var
  E: Integer;
begin
  Result := False;
  while P <= Length(S) do
    if S[P] in [' ', #9, #10, #12, #13] then
    begin
      Inc(P);
      Result := True;
    end
    else if (S[P] = '/') and (Peek(1) = '*') then
    begin
      E := Pos('*/', S, P + 2);
      if E = 0 then
        Fail('A comment without end');
      P := E + 2;
    end
    else
      Break;
end;

function TSelectorParser.IdentStarts(At: Integer): Boolean;

  function Letter(I: Integer): Boolean;
  begin
    Result := (I <= Length(S)) and
      ((S[I] in ['a'..'z', 'A'..'Z', '_', #$80..#$FF]) or
      ((S[I] = '\') and ((I = Length(S)) or
      not (S[I + 1] in [#10, #12, #13]))));
  end;

begin
  Result := Letter(At);
  if not Result and (At < Length(S)) and (S[At] = '-') then
    Result := Letter(At + 1) or (S[At + 1] = '-');
end;

{ P is at the backslash }
function TSelectorParser.Escaped: string;
var
  Cp, N: Integer;
begin
  Inc(P);
  if P > Length(S) then
    Exit(#$EF#$BF#$BD);
  if not (S[P] in ['0'..'9', 'a'..'f', 'A'..'F']) then
  begin
    Result := S[P];
    Inc(P);
    Exit;
  end;
  Cp := 0;
  N := 0;
  while (N < 6) and (Peek in ['0'..'9', 'a'..'f', 'A'..'F']) do
  begin
    Cp := Cp * 16 + StrToInt('$' + S[P]);
    Inc(P);
    Inc(N);
  end;
  if (Peek = #13) and (Peek(1) = #10) then
    Inc(P, 2)
  else if Peek in [' ', #9, #10, #12, #13] then
    Inc(P);
  if (Cp = 0) or (Cp > $10FFFF) or ((Cp >= $D800) and (Cp <= $DFFF)) then
    Cp := $FFFD;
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

function TSelectorParser.Ident: string;
begin
  if not IdentStarts(P) then
    Fail('A name is missing');
  Result := '';
  while P <= Length(S) do
    if S[P] = '\' then
    begin
      if Peek(1) in [#10, #12, #13] then
        Break;
      Result := Result + Escaped;
    end
    else if S[P] in ['-', '_', '0'..'9', 'a'..'z', 'A'..'Z',
      #$80..#$FF] then
    begin
      Result := Result + S[P];
      Inc(P);
    end
    else
      Break;
end;

function TSelectorParser.Value: string;
var
  Quote: Char;
begin
  if not (Peek in ['"', '''']) then
    Exit(Ident);
  Quote := S[P];
  Inc(P);
  Result := '';
  while Peek <> Quote do
  begin
    if (P > Length(S)) or (S[P] in [#10, #12, #13]) then
      Fail('A text without end');
    if S[P] <> '\' then
    begin
      Result := Result + S[P];
      Inc(P);
    end
    else if (Peek(1) = #13) and (Peek(2) = #10) then
      Inc(P, 3)
    else if Peek(1) in [#10, #12, #13] then
      Inc(P, 2)
    else
      Result := Result + Escaped;
  end;
  Inc(P);
end;

{ ns| or *| or | before a name }
function TSelectorParser.SkipNameSpace: Boolean;
var
  Start: Integer;
begin
  Start := P;
  Result := Peek <> '*';
  if Peek = '*' then
    Inc(P)
  else if IdentStarts(P) then
    Ident;
  if (Peek = '|') and (Peek(1) <> '=') then
    Inc(P)
  else
  begin
    P := Start;
    Result := False;
  end;
end;

procedure TSelectorParser.Attribute(Part: TSelectorPart);
var
  A: TSelectorAttr;
  Spaced: Boolean;
begin
  Inc(P);
  SkipSpace;
  SkipNameSpace;
  A.Name := LowerCase(Ident);
  A.Compare := '';
  A.Value := '';
  A.IgnoreCase := IsCaseless(A.Name);
  SkipSpace;
  if Peek <> ']' then
  begin
    if Peek in ['!', '~', '^', '|', '*', '$'] then
    begin
      A.Compare := S[P];
      Inc(P);
    end;
    if Peek <> '=' then
      Fail('A wrong attribute');
    A.Compare := A.Compare + '=';
    Inc(P);
    SkipSpace;
    A.Value := Value;
    Spaced := SkipSpace;
    if (Peek in ['i', 's', 'I', 'S']) and
      (Spaced or (S[P - 1] in ['"', ''''])) then
    begin
      A.IgnoreCase := Peek in ['i', 'I'];
      Inc(P);
      SkipSpace;
    end;
    if A.IgnoreCase then
      A.Value := LowerCase(A.Value);
  end;
  if Peek <> ']' then
    Fail('A wrong attribute');
  Inc(P);
  SetLength(Part.FAttrs, Length(Part.FAttrs) + 1);
  Part.FAttrs[High(Part.FAttrs)] := A;
end;

procedure TSelectorParser.AddSub(Part: TSelectorPart; Kind: TSelectorSubKind;
  List: TSelectorList);
begin
  SetLength(Part.FSubs, Length(Part.FSubs) + 1);
  Part.FSubs[High(Part.FSubs)].Kind := Kind;
  Part.FSubs[High(Part.FSubs)].List := List;
end;

procedure AddNth(Part: TSelectorPart; A, B: Int64; OfType, FromEnd: Boolean;
  Among: TSelectorList);
var
  N: TSelectorNth;
begin
  N.A := A;
  N.B := B;
  N.OfType := OfType;
  N.FromEnd := FromEnd;
  N.Among := Among;
  SetLength(Part.FNth, Length(Part.FNth) + 1);
  Part.FNth[High(Part.FNth)] := N;
end;

{ :nth-...( up to and with the closing bracket }
procedure TSelectorParser.Nth(Part: TSelectorPart; const Name: string;
  InHas: Boolean);
var
  A, B: Int64;
  Sign: Integer;
  Digits: string;
  Among: TSelectorList;

  function Number: Int64;
  begin
    Digits := '';
    while Peek in ['0'..'9'] do
    begin
      Digits := Digits + S[P];
      Inc(P);
    end;
    { more than there can be }
    if Length(Digits) > 15 then
      Digits := Copy(Digits, 1, 15);
    Result := StrToInt64Def(Digits, 0);
  end;

begin
  A := 0;
  Among := nil;
  if LowerCase(Copy(S, P, 4)) = 'even' then
  begin
    A := 2;
    B := 0;
    Inc(P, 4);
  end
  else if LowerCase(Copy(S, P, 3)) = 'odd' then
  begin
    A := 2;
    B := 1;
    Inc(P, 3);
  end
  else
  begin
    Sign := 1;
    if Peek in ['+', '-'] then
    begin
      if Peek = '-' then
        Sign := -1;
      Inc(P);
    end;
    B := Sign * Number;
    if Peek in ['n', 'N'] then
    begin
      Inc(P);
      A := B;
      if Digits = '' then
        A := Sign;
      B := 0;
      SkipSpace;
      if Peek in ['+', '-'] then
      begin
        Sign := 1;
        if Peek = '-' then
          Sign := -1;
        Inc(P);
        SkipSpace;
        B := Sign * Number;
        if Digits = '' then
          Fail('A number is missing');
      end;
    end
    else if Digits = '' then
      Fail('A number is missing');
  end;
  if SkipSpace and (LowerCase(Copy(S, P, 2)) = 'of') and
    (Pos('-type', Name) = 0) then
  begin
    Inc(P, 2);
    Among := List(True, False, False, InHas);
  end
  else
  begin
    if Peek <> ')' then
      Fail('A bracket is missing');
    Inc(P);
  end;
  AddNth(Part, A, B, Pos('-type', Name) > 0, Pos('-last-', Name) > 0, Among);
end;

procedure TSelectorParser.Pseudo(Part: TSelectorPart; InHas: Boolean);
var
  Name: string;
  Start, N: Integer;
  C: TSelectorContains;
begin
  Start := P;
  Inc(P);
  if Peek = ':' then
    Fail('Pseudo-elements are not known');
  Name := LowerCase(Ident);
  if Peek <> '(' then
  begin
    case Name of
      'first-child': AddNth(Part, 0, 1, False, False, nil);
      'last-child': AddNth(Part, 0, 1, False, True, nil);
      'first-of-type': AddNth(Part, 0, 1, True, False, nil);
      'last-of-type': AddNth(Part, 0, 1, True, True, nil);
      'only-child':
        begin
          AddNth(Part, 0, 1, False, False, nil);
          AddNth(Part, 0, 1, False, True, nil);
        end;
      'only-of-type':
        begin
          AddNth(Part, 0, 1, True, False, nil);
          AddNth(Part, 0, 1, True, True, nil);
        end;
      'root': Part.FRoot := True;
      'empty': Part.FEmpty := True;
      'scope': Part.FScope := True;
      'link', 'any-link':
        AddSub(Part, ssIs, CompileSelector(LINK_CSS));
      'checked':
        AddSub(Part, ssIs, CompileSelector(CHECKED_CSS));
      'disabled':
        AddSub(Part, ssIs, CompileSelector(DISABLED_CSS));
      'enabled':
        AddSub(Part, ssIs, CompileSelector(ENABLED_CSS));
      'required':
        AddSub(Part, ssIs, CompileSelector(REQUIRED_CSS));
      'optional':
        AddSub(Part, ssIs, CompileSelector(OPTIONAL_CSS));
      'active', 'autofill', 'buffering', 'current', 'focus',
      'focus-visible', 'focus-within', 'fullscreen', 'future', 'host',
      'hover', 'local-link', 'past', 'paused', 'picture-in-picture',
      'playing', 'popover-open', 'seeking', 'stalled', 'target',
      'target-within', 'user-invalid', 'visited', 'volume-locked':
        Part.FNever := True;
    else
      P := Start;
      Fail('An unknown pseudo-class :' + Name);
    end;
    Exit;
  end;
  Inc(P);
  Inc(Depth);
  if Depth > MAX_DEPTH then
    Fail('Too many brackets');
  case Name of
    'is', 'where':
      AddSub(Part, ssIs, List(True, False, True, InHas));
    'matches':
      AddSub(Part, ssIs, List(True, False, False, InHas));
    'not':
      AddSub(Part, ssNot, List(True, False, False, InHas));
    'has':
      begin
        if InHas then
          Fail(':has inside of :has');
        AddSub(Part, ssHas, List(True, True, False, True));
      end;
    'nth-child', 'nth-last-child', 'nth-of-type', 'nth-last-of-type':
      begin
        SkipSpace;
        Nth(Part, Name, InHas);
      end;
    'contains', '-soup-contains', '-soup-contains-own':
      begin
        C.Own := Name = '-soup-contains-own';
        C.Texts := nil;
        repeat
          SkipSpace;
          N := Length(C.Texts);
          SetLength(C.Texts, N + 1);
          C.Texts[N] := Value;
          SkipSpace;
          if Peek = ')' then
            Break;
          if Peek <> ',' then
            Fail('A comma is missing');
          Inc(P);
        until False;
        Inc(P);
        SetLength(Part.FContains, Length(Part.FContains) + 1);
        Part.FContains[High(Part.FContains)] := C;
      end;
  else
    P := Start;
    Fail('An unknown pseudo-class :' + Name);
  end;
  Dec(Depth);
end;

{ nil when there is none here }
function TSelectorParser.Compound(InHas: Boolean): TSelectorPart;
var
  N: Integer;
begin
  Result := TSelectorPart.Create;
  try
    if (Peek in ['*', '|']) or IdentStarts(P) then
    begin
      Result.FNever := SkipNameSpace;
      if Peek = '*' then
      begin
        Result.FName := '*';
        Inc(P);
      end
      else
        Result.FName := LowerCase(Ident);
      Result.FUsed := True;
    end;
    while P <= Length(S) do
    begin
      case S[P] of
        '#':
          begin
            Inc(P);
            N := Length(Result.FIds);
            SetLength(Result.FIds, N + 1);
            Result.FIds[N] := Ident;
          end;
        '.':
          begin
            Inc(P);
            N := Length(Result.FClasses);
            SetLength(Result.FClasses, N + 1);
            Result.FClasses[N] := Ident;
          end;
        '[': Attribute(Result);
        ':': Pseudo(Result, InHas);
      else
        Break;
      end;
      Result.FUsed := True;
    end;
    if not Result.FUsed then
      FreeAndNil(Result);
  except
    Result.Free;
    raise;
  end;
end;

{ nil when there is nothing }
function TSelectorParser.Complex(Relative, InHas: Boolean): TSelectorPart;
var
  Next: TSelectorPart;
  Combinator: Char;
  Spaced: Boolean;
begin
  Result := nil;
  Next := nil;
  try
    SkipSpace;
    Combinator := #0;
    if Relative then
    begin
      Result := TSelectorPart.Create;
      Result.FAnchor := True;
      Combinator := ' ';
      if Peek in ['>', '+', '~'] then
      begin
        Combinator := S[P];
        Inc(P);
        SkipSpace;
      end;
    end;
    repeat
      Next := Compound(InHas);
      if Next = nil then
      begin
        if (Result = nil) and (Combinator = #0) then
          Exit;
        Fail('A name is missing');
      end;
      Next.FBefore := Result;
      Next.FCombinator := Combinator;
      Result := Next;
      Next := nil;
      Spaced := SkipSpace;
      if Peek in ['>', '+', '~'] then
      begin
        Combinator := S[P];
        Inc(P);
        SkipSpace;
      end
      else if Spaced and (P <= Length(S)) and not (S[P] in [',', ')']) then
        Combinator := ' '
      else
        Break;
    until False;
  except
    Next.Free;
    Result.Free;
    raise;
  end;
end;

function TSelectorParser.List(Closed, Relative, Forgive, InHas: Boolean):
  TSelectorList;
var
  Part: TSelectorPart;
begin
  Result := TSelectorList.Create;
  try
    repeat
      SkipSpace;
      if Forgive and (Peek in [',', ')']) then
        Part := nil
      else
        Part := Complex(Relative, InHas);
      if Part <> nil then
      begin
        SetLength(Result.FParts, Length(Result.FParts) + 1);
        Result.FParts[High(Result.FParts)] := Part;
      end
      else if not Forgive then
        Fail('A name is missing');
      if Peek <> ',' then
        Break;
      Inc(P);
    until False;
    if Closed then
    begin
      if Peek <> ')' then
        Fail('A bracket is missing');
      Inc(P);
    end
    else if P <= Length(S) then
      Fail('A wrong character');
  except
    Result.Free;
    raise;
  end;
end;

function CompileSelector(const Selector: string): TSelectorList;
var
  Parser: TSelectorParser;
begin
  Parser := TSelectorParser.Create;
  try
    Parser.S := StringReplace(Selector, #0, #$EF#$BF#$BD, [rfReplaceAll]);
    Parser.P := 1;
    Result := Parser.List(False, False, False, False);
  finally
    Parser.Free;
  end;
end;

end.
