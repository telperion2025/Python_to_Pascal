unit HtmlParser;

{ HtmlParser - Free Pascal port of Python's html.parser.

  Transliterated from CPython Lib/html/parser.py and the parts of
  Lib/_markupbase.py it uses (reset, getpos, updatepos), 3.12 branch
  as shipped in CPython 3.12.13: goahead, parse_html_declaration,
  parse_comment, parse_bogus_comment, parse_pi, parse_starttag,
  check_for_whole_start_tag, parse_endtag, set_cdata_mode /
  clear_cdata_mode (RAWTEXT: script, style, xmp, iframe, noembed,
  noframes, noscript when scripting, plaintext; RCDATA: textarea,
  title), _set_support_cdata, and the regexes interesting_normal,
  incomplete, entityref, charref, starttagopen, endtagopen,
  commentclose, commentabruptclose, tagfind_tolerant,
  attrfind_tolerant and locatetagend, each as a scanner that
  reproduces the regex's backtracking. Checked against goldens
  recorded from CPython 3.12.13 (src/htmlparser_goldens.py).

  Adaptations:
    - Constructor arguments ConvertCharrefs and Scripting stand for
      the keyword-only convert_charrefs and scripting.
    - attrs is three parallel arrays (names, values, has-value);
      a False has-value is Python's None.
    - get_starttag_text() None is HasStartTagText = False.
    - str.lower() of tag and attribute names uses Unicode simple
      case mapping plus U+0130 and the final-sigma rule; cased and
      case-ignorable characters for that rule are approximated
      (letters with a case mapping; a short list of ignorables).
    - Entity and character reference decoding is the Html unit's
      html.unescape.

  Also provides THtmlTreeBuilder, a naive DOM builder over the event
  stream (no HTML5 optional-end-tag inference; void elements are not
  pushed). It is an addition with no CPython counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  { html.parser.HTMLParser. Positions are byte offsets into the
    UTF-8 buffer; every pattern html.parser uses is built from
    ASCII characters and ASCII-negated classes, so scanning bytes
    finds exactly the matches CPython finds on code points.
    getpos() offsets are counted in code points, as in CPython. }
  THTMLParser = class
  private
    FRaw: string;            { rawdata }
    FLastTag: string;
    FCDataElem: string;      { '' = None }
    FSupportCData: Boolean;
    FEscapable: Boolean;
    FConvertCharrefs: Boolean;
    FScripting: Boolean;
    FStartTagText: string;
    FHasStartTagText: Boolean;
    FLineNo: Integer;
    FOffset: Integer;
    function Ch(I: Integer): Char; inline;
    function StartsAt(const S: string; I: Integer): Boolean;
    function FindAt(const S: string; I: Integer): Integer;
    function InterestingSearch(I: Integer): Integer;
    function UpdatePos(I, J: Integer): Integer;
    procedure Goahead(AtEnd: Boolean);
    function ParseHtmlDeclaration(I: Integer): Integer;
    function ParseComment(I: Integer): Integer;
    function ParseBogusComment(I: Integer): Integer;
    function ParsePi(I: Integer): Integer;
    function ParseStartTag(I: Integer): Integer;
    function CheckForWholeStartTag(I: Integer): Integer;
    function ParseEndTag(I: Integer): Integer;
    function LocateTagEnd(I: Integer): Integer;
    function TagFindTolerant(I: Integer; out Tag: string): Integer;
    function AttrFindTolerant(I: Integer; out Name: string;
      out HasRest: Boolean; out Value: string): Integer;
    function ValueIndicator(I: Integer; out ValStart,
      ValEnd: Integer): Integer;
  public
    constructor Create(ConvertCharrefs: Boolean = True;
      Scripting: Boolean = False);
    procedure Feed(const S: string);
    procedure Close;
    procedure Reset; virtual;
    procedure GetPos(out LineNo, Offset: Integer);
    function GetPosLine: Integer;
    function GetPosCol: Integer;
    { get_starttag_text(); '' with HasStartTagText False for None }
    function GetStartTagText: string;
    function HasStartTagText: Boolean;
    procedure SetConvertCharrefs(V: Boolean);
    function GetConvertCharrefs: Boolean;
    function GetScripting: Boolean;
    procedure SetCDataMode(const Elem: string; Escapable: Boolean = False);
    procedure ClearCDataMode;
    { _set_support_cdata }
    procedure SetSupportCData(Flag: Boolean = True);
    { lasttag ('???' until the first start tag) }
    property LastTag: string read FLastTag;
    { cdata_elem; '' for None }
    property CDataElem: string read FCDataElem;
    { rawdata: input not yet processed }
    property RawData: string read FRaw;
    { handlers to override }
    procedure HandleStartTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); virtual;
    procedure HandleStartEndTag(const Tag: string;
      const AttrNames, AttrValues: TStringArray;
      const AttrHasValues: array of Boolean); virtual;
    procedure HandleEndTag(const Tag: string); virtual;
    procedure HandleData(const Data: string); virtual;
    procedure HandleComment(const Data: string); virtual;
    procedure HandleDecl(const Data: string); virtual;
    procedure HandlePi(const Data: string); virtual;
    procedure HandleEntityRef(const Name: string); virtual;
    procedure HandleCharRef(const Name: string); virtual;
    procedure UnknownDecl(const Data: string); virtual;
  end;

{ str.lower() for tag and attribute names (Unicode simple case
  mapping, U+0130 -> 'i' + U+0307, and the final-sigma rule) }
function PyStrLower(const S: string): string;

type
  THtmlNodeKind = (hnElement, hnText, hnComment, hnDoctype);

  THtmlNode = class;

  THtmlNodeArray = array of THtmlNode;

  THtmlNode = class
  private
    FChildren: array of THtmlNode;
    FAttrNames: TStringArray;
    FAttrValues: TStringArray;
    FAttrHas: array of Boolean;
  public
    Kind: THtmlNodeKind;
    Tag: string;
    Text: string;
    constructor Create(AKind: THtmlNodeKind;
      const ATag: string);
    destructor Destroy; override;
    procedure AddChild(Node: THtmlNode);
    function ChildCount: Integer;
    function ChildAt(Index: Integer): THtmlNode;
    function AttrGet(const Name: string;
      const Default: string = ''): string;
    function AttrHas(const Name: string): Boolean;
    procedure AttribKeys(out Names: TStringArray);
    function FindFirst(const TagName: string): THtmlNode;
    function FindAll(const TagName: string): THtmlNodeArray;
    function TextContent: string;
  end;

  THtmlTreeBuilder = class(THTMLParser)
  private
    FRoot: THtmlNode;
    FStack: array of THtmlNode;
    function TopNode: THtmlNode;
    procedure AppendNode(Node: THtmlNode);
  public
    constructor Create;
    destructor Destroy; override;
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
    property RootNode: THtmlNode read FRoot;
  end;

function ParseHtmlDocument(const S: string): THtmlNode;

implementation

uses
  StrUtils, Html, ReVM;

type
  TIntArrayH = array of Integer;

const
  CommentSuffixes: array[0..2] of string = ('--!', '--', '-');
  { [\t\n\r\f ] - html.parser's whitespace (no \v) }
  HtmlWs = [#9, #10, #12, #13, ' '];
  AsciiLetters = ['a'..'z', 'A'..'Z'];
  AsciiAlnum = ['a'..'z', 'A'..'Z', '0'..'9'];
  HexDigits = ['0'..'9', 'a'..'f', 'A'..'F'];

{ ---- str helpers ---- }

procedure DecodeUtf8(const S: string; out CPs: TIntArrayH);
var
  I, N, B, Need, CP: Integer;
begin
  CPs := nil;
  { there are never more characters than bytes }
  SetLength(CPs, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      CP := B;
      Need := 0;
    end
    { the first byte tells how many follow }
    else if B >= $F0 then
    begin
      CP := B and $07;
      Need := 3;
    end
    else if B >= $E0 then
    begin
      CP := B and $0F;
      Need := 2;
    end
    else
    begin
      CP := B and $1F;
      Need := 1;
    end;
    Inc(I);
    { each following byte brings 6 bits }
    while (Need > 0) and (I <= Length(S)) do
    begin
      CP := (CP shl 6) or (Ord(S[I]) and $3F);
      Inc(I);
      Dec(Need);
    end;
    CPs[N] := CP;
    Inc(N);
  end;
  SetLength(CPs, N);
end;

function EncodeUtf8(CP: Integer): string;
begin
  if CP < $80 then
    Result := Chr(CP)
  else if CP < $800 then
    Result := Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Chr($E0 or (CP shr 12)) + Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F))
  else
    Result := Chr($F0 or (CP shr 18)) + Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

function IsCasedCP(CP: Integer): Boolean;
begin
  { a letter with two forms is one of them now }
  Result := (ReUniLower(CP) <> CP) or (ReUniUpper(CP) <> CP);
end;

function IsCaseIgnorableCP(CP: Integer): Boolean;
begin
  case CP of
    $27, $2E, $3A, $5E, $60, $A8, $AD, $AF, $B4, $B7, $B8,
    $2B0..$36F, $483..$489, $2018, $2019, $2024, $2027:
      Result := True;
  else
    Result := False;
  end;
end;

function PyStrLower(const S: string): string;
var
  CPs: TIntArrayH;
  I, J, K, C: Integer;
  Final: Boolean;
begin
  Result := '';
  { only text beyond ASCII needs the slow way }
  for I := 1 to Length(S) do
    if Ord(S[I]) >= $80 then
    begin
      DecodeUtf8(S, CPs);
      for J := 0 to High(CPs) do
      begin
        C := CPs[J];
        { a capital I with a dot becomes two characters }
        if C = $130 then
          Result := Result + 'i' + EncodeUtf8($307)
        { a capital sigma has another small form at the end of a word }
        else if C = $3A3 then
        begin
          { unicodeobject.c handle_capital_sigma }
          K := J - 1;
          { what may stand inside a word does not count }
          while (K >= 0) and IsCaseIgnorableCP(CPs[K]) do
            Dec(K);
          Final := (K >= 0) and IsCasedCP(CPs[K]);
          { a letter before it, and none after it }
          if Final then
          begin
            K := J + 1;
            while (K <= High(CPs)) and IsCaseIgnorableCP(CPs[K]) do
              Inc(K);
            Final := (K > High(CPs)) or not IsCasedCP(CPs[K]);
          end;
          if Final then
            Result := Result + EncodeUtf8($3C2)
          else
            Result := Result + EncodeUtf8($3C3);
        end
        else
          Result := Result + EncodeUtf8(ReUniLower(C));
      end;
      Exit;
    end;
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

{ str.strip() whitespace (str.isspace) }
function PyStrip(const S: string): string;

  function WsLenAt(I: Integer): Integer;  { 1-based; 0 if not ws }
  var
    B: Integer;
  begin
    Result := 0;
    B := Ord(S[I]);
    if B in [9..13, 28..32] then
      Exit(1);
    { a no-break space or the next-line character }
    if (B = $C2) and (I < Length(S)) and
      (Ord(S[I + 1]) in [$85, $A0]) then
      Exit(2);
    { the Ogham space mark }
    if (B = $E1) and (Copy(S, I, 3) = #$E1#$9A#$80) then
      Exit(3);
    { the spaces from U+2000 on, and the separators of lines }
    if (B = $E2) and (I + 2 <= Length(S)) then
    begin
      if (Ord(S[I + 1]) = $80) and
        (Ord(S[I + 2]) in [$80..$8A, $A8, $A9, $AF]) then
        Exit(3);
      if (Ord(S[I + 1]) = $81) and (Ord(S[I + 2]) = $9F) then
        Exit(3);
    end;
    { the wide space of East Asian text }
    if (B = $E3) and (Copy(S, I, 3) = #$E3#$80#$80) then
      Exit(3);
  end;

var
  A, Z, L, P: Integer;
begin
  { skip the white space in front }
  A := 1;
  while (A <= Length(S)) and (WsLenAt(A) > 0) do
    Inc(A, WsLenAt(A));
  Z := Length(S);
  { scan forward to find the last non-ws char end }
  P := A;
  L := A - 1;
  while P <= Z do
  begin
    if WsLenAt(P) > 0 then
      Inc(P, WsLenAt(P))
    else
    begin
      { a character that is no space: go to its end }
      Inc(P);
      while (P <= Z) and ((Ord(S[P]) and $C0) = $80) do
        Inc(P);
      { the last place that has to stay }
      L := P - 1;
    end;
  end;
  Result := Copy(S, A, L - A + 1);
end;

{ ---- HTMLParser ---- }

constructor THTMLParser.Create(ConvertCharrefs: Boolean = True;
  Scripting: Boolean = False);
begin
  inherited Create;
  FConvertCharrefs := ConvertCharrefs;
  FScripting := Scripting;
  Reset;
end;

procedure THTMLParser.Reset;
begin
  FRaw := '';
  { the value before the first tag in Python }
  FLastTag := '???';
  FCDataElem := '';
  FSupportCData := True;
  FEscapable := True;
  FLineNo := 1;
  FOffset := 0;
  FStartTagText := '';
  FHasStartTagText := False;
end;

procedure THTMLParser.SetConvertCharrefs(V: Boolean);
begin
  FConvertCharrefs := V;
end;

function THTMLParser.GetConvertCharrefs: Boolean;
begin
  Result := FConvertCharrefs;
end;

function THTMLParser.GetScripting: Boolean;
begin
  Result := FScripting;
end;

procedure THTMLParser.Feed(const S: string);
begin
  { text may come in any parts, so keep what is not worked off yet }
  FRaw := FRaw + S;
  Goahead(False);
end;

procedure THTMLParser.Close;
begin
  Goahead(True);
end;

procedure THTMLParser.GetPos(out LineNo, Offset: Integer);
begin
  LineNo := FLineNo;
  Offset := FOffset;
end;

function THTMLParser.GetPosLine: Integer;
begin
  Result := FLineNo;
end;

function THTMLParser.GetPosCol: Integer;
begin
  Result := FOffset;
end;

function THTMLParser.GetStartTagText: string;
begin
  Result := FStartTagText;
end;

function THTMLParser.HasStartTagText: Boolean;
begin
  Result := FHasStartTagText;
end;

procedure THTMLParser.SetCDataMode(const Elem: string;
  Escapable: Boolean = False);
begin
  { up to its end tag, all is text now }
  FCDataElem := PyStrLower(Elem);
  FEscapable := Escapable;
end;

procedure THTMLParser.ClearCDataMode;
begin
  FCDataElem := '';
  FEscapable := True;
end;

procedure THTMLParser.SetSupportCData(Flag: Boolean = True);
begin
  FSupportCData := Flag;
end;

procedure THTMLParser.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
end;

procedure THTMLParser.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
begin
  { by default <br/> is told as a start and an end }
  HandleStartTag(Tag, AttrNames, AttrValues, AttrHasValues);
  HandleEndTag(Tag);
end;

procedure THTMLParser.HandleEndTag(const Tag: string);
begin
end;

procedure THTMLParser.HandleData(const Data: string);
begin
end;

procedure THTMLParser.HandleComment(const Data: string);
begin
end;

procedure THTMLParser.HandleDecl(const Data: string);
begin
end;

procedure THTMLParser.HandlePi(const Data: string);
begin
end;

procedure THTMLParser.HandleEntityRef(const Name: string);
begin
end;

procedure THTMLParser.HandleCharRef(const Name: string);
begin
end;

procedure THTMLParser.UnknownDecl(const Data: string);
begin
end;

{ 0-based access; #0 past the end (callers check bounds where a
  real NUL would matter) }
function THTMLParser.Ch(I: Integer): Char;
begin
  if (I >= 0) and (I < Length(FRaw)) then
    Result := FRaw[I + 1]
  else
    Result := #0;
end;

function THTMLParser.StartsAt(const S: string; I: Integer): Boolean;
begin
  Result := (I >= 0) and (I + Length(S) <= Length(FRaw)) and
    (CompareByte(FRaw[I + 1], S[1], Length(S)) = 0);
end;

{ rawdata.find(S, I); -1 if absent }
function THTMLParser.FindAt(const S: string; I: Integer): Integer;
begin
  if I < 0 then
    I := 0;
  Result := PosEx(S, FRaw, I + 1) - 1;
end;

{ self.interesting.search(rawdata, i).start(), -1 if no match }
function THTMLParser.InterestingSearch(I: Integer): Integer;
var
  N, P, L: Integer;
  Pat: string;

  function EndTagAt(Q: Integer): Boolean;
  var
    K: Integer;
  begin
    { </elem(?=[\t\n\r\f />]) with IGNORECASE|ASCII }
    Result := False;
    { the tag, and one more character after it, must be there }
    if (Q + 2 + L >= N) or (Ch(Q) <> '<') or (Ch(Q + 1) <> '/') then
      Exit;
    for K := 1 to L do
      { the case of the letters does not matter }
      if LowerCase(Ch(Q + 1 + K)) <> Pat[K] then
        Exit;
    Result := Ch(Q + 2 + L) in (HtmlWs + ['/', '>']);
  end;

begin
  N := Length(FRaw);
  if FCDataElem = '' then
  begin
    { interesting_normal = [&<] }
    for P := I to N - 1 do
      { text ends where a tag or a reference may begin }
      if FRaw[P + 1] in ['&', '<'] then
        Exit(P);
    Exit(-1);
  end;
  { nothing ends this one, not even its own end tag }
  if FCDataElem = 'plaintext' then
    Exit(N);  { \Z }
  Pat := FCDataElem;
  L := Length(Pat);
  for P := I to N - 1 do
  begin
    { in a title or textarea, references count }
    if FEscapable and not FConvertCharrefs and (FRaw[P + 1] = '&') then
      Exit(P);
    { in a script or style, only its own end tag counts }
    if EndTagAt(P) then
      Exit(P);
  end;
  Result := -1;
end;

function THTMLParser.UpdatePos(I, J: Integer): Integer;
var
  K, NLines, LastNl, Cps: Integer;
begin
  if I >= J then
    Exit(J);
  NLines := 0;
  LastNl := -1;
  for K := I to J - 1 do
    { count the lines, and remember where the last one ends }
    if FRaw[K + 1] = #10 then
    begin
      Inc(NLines);
      LastNl := K;
    end;
  if NLines > 0 then
  begin
    FLineNo := FLineNo + NLines;
    Cps := 0;
    for K := LastNl + 1 to J - 1 do
      { the bytes that continue a character do not count }
      if (Ord(FRaw[K + 1]) and $C0) <> $80 then
        Inc(Cps);
    FOffset := Cps;
  end
  else
  begin
    Cps := 0;
    for K := I to J - 1 do
      if (Ord(FRaw[K + 1]) and $C0) <> $80 then
        Inc(Cps);
    { still the same line, so the column goes on }
    FOffset := FOffset + Cps;
  end;
  Result := J;
end;

procedure THTMLParser.Goahead(AtEnd: Boolean);
var
  I, J, K, N, AmpPos, Lim, Cnt, P, T: Integer;
  Wait, Found: Boolean;
  Suffix: string;
begin
  I := 0;
  N := Length(FRaw);
  while I < N do
  begin
    { references are turned into text here, so only a tag stops the text }
    if FConvertCharrefs and (FCDataElem = '') then
    begin
      { no tag in the rest: is there a reference that is not all here }
      J := FindAt('<', I);
      if J < 0 then
      begin
        { amppos = rawdata.rfind('&', max(i, n-34)): n-34 counts
          code points }
        Lim := N;
        Cnt := 0;
        while (Lim > 0) and (Cnt < 34) do
        begin
          Dec(Lim);
          while (Lim > 0) and ((Ord(FRaw[Lim + 1]) and $C0) = $80) do
            Dec(Lim);
          Inc(Cnt);
        end;
        if Cnt < 34 then
          Lim := -1;  { n-34 < 0: rfind from 0 }
        if Lim < I then
          Lim := I;
        AmpPos := -1;
        { search backwards for the last ampersand }
        for P := N - 1 downto Lim do
          if FRaw[P + 1] = '&' then
          begin
            AmpPos := P;
            Break;
          end;
        Wait := False;
        { the reference is complete when something has ended it }
        if AmpPos >= 0 then
        begin
          Wait := True;
          for P := AmpPos to N - 1 do
            if FRaw[P + 1] in (HtmlWs + [';']) then
            begin
              Wait := False;
              Break;
            end;
        end;
        if Wait then
          Break;  { wait till we get all the text }
        J := N;
      end;
    end
    else
    begin
      J := InterestingSearch(I);
      { no end tag yet, so wait for more text }
      if J < 0 then
      begin
        if FCDataElem <> '' then
          Break;
        J := N;
      end;
    end;
    { the text in front of the place that was found }
    if I < J then
    begin
      if FConvertCharrefs and FEscapable then
        HandleData(HtmlUnescape(Copy(FRaw, I + 1, J - I)))
      else
        HandleData(Copy(FRaw, I + 1, J - I));
    end;
    I := UpdatePos(I, J);
    if I = N then
      Break;
    if StartsAt('<', I) then
    begin
      { what follows the < tells what it is }
      if Ch(I + 1) in AsciiLetters then
        K := ParseStartTag(I)
      else if StartsAt('</', I) then
        K := ParseEndTag(I)
      else if StartsAt('<!--', I) then
        K := ParseComment(I)
      else if StartsAt('<?', I) then
        K := ParsePi(I)
      else if StartsAt('<!', I) then
        K := ParseHtmlDeclaration(I)
      { only a < that starts nothing is text }
      else if (I + 1 < N) or AtEnd then
      begin
        HandleData('<');
        K := I + 1;
      end
      else
        { a < at the end may be the start of a tag that comes later }
        Break;
      { the construct has no end yet }
      if K < 0 then
      begin
        { more text may still come }
        if not AtEnd then
          Break;
        { at the end of all text, an open tag is dropped }
        if (I + 1 < N) and (Ch(I + 1) in AsciiLetters) then
          { < + letter }
        else if StartsAt('</', I) then
        begin
          if I + 2 = N then
            HandleData('</')
          else if Ch(I + 2) in AsciiLetters then
            { </ + letter }
          else
            HandleComment(Copy(FRaw, I + 3, MaxInt));  { bogus comment }
        end
        else if StartsAt('<!--', I) then
        begin
          { cut off what is there of the end of the comment }
          J := N;
          for Suffix in CommentSuffixes do
            if (N - Length(Suffix) >= I + 4) and
              (Copy(FRaw, N - Length(Suffix) + 1, Length(Suffix)) = Suffix) then
            begin
              J := J - Length(Suffix);
              Break;
            end;
          HandleComment(Copy(FRaw, I + 5, J - (I + 4)));
        end
        else if StartsAt('<![CDATA[', I) and FSupportCData then
          UnknownDecl(Copy(FRaw, I + 4, MaxInt))
        else if LowerCase(Copy(FRaw, I + 1, 9)) = '<!doctype' then
          HandleDecl(Copy(FRaw, I + 3, MaxInt))
        else if StartsAt('<!', I) then
          HandleComment(Copy(FRaw, I + 3, MaxInt))  { bogus comment }
        else if StartsAt('<?', I) then
          HandlePi(Copy(FRaw, I + 3, MaxInt))
        else
          raise EAssertionFailed.Create('we should not get here!');
        { all that is left has been used }
        K := N;
      end;
      I := UpdatePos(I, K);
    end
    else if StartsAt('&#', I) then
    begin
      { charref = &#(?:[0-9]+|[xX][0-9a-fA-F]+)[^0-9a-fA-F] }
      Found := False;
      P := I + 2;
      { a decimal number }
      if Ch(P) in ['0'..'9'] then
      begin
        while (P < N) and (FRaw[P + 1] in ['0'..'9']) do
          Inc(P);
        Found := (P < N) and not (FRaw[P + 1] in HexDigits);
      end
      { a number with the digits 0 to 9 and a to f }
      else if (Ch(P) in ['x', 'X']) and (P + 1 < N) and
        (FRaw[P + 2] in HexDigits) then
      begin
        Inc(P);
        while (P < N) and (FRaw[P + 1] in HexDigits) do
          Inc(P);
        Found := (P < N) and not (FRaw[P + 1] in HexDigits);
      end;
      if Found then
      begin
        { P is the start of the terminating character }
        { the name is what stands between &# and the end }
        HandleCharRef(Copy(FRaw, I + 3, P - (I + 2)));
        { the semicolon belongs to the reference, any other character does not
          }
        if FRaw[P + 1] = ';' then
          K := P + 1
        else
          K := P;
        I := UpdatePos(I, K);
        Continue;
      end
      else
      begin
        if FindAt(';', I) >= 0 then  { bail by consuming &# }
        begin
          HandleData(Copy(FRaw, I + 1, 2));
          I := UpdatePos(I, I + 2);
        end;
        Break;
      end;
    end
    else if StartsAt('&', I) then
    begin
      { entityref = &([a-zA-Z][-.a-zA-Z0-9]*)[^a-zA-Z0-9], with the
        backtracking that lets a '-' or '.' end the name }
      Found := False;
      { a name begins with a letter }
      if Ch(I + 1) in AsciiLetters then
      begin
        P := I + 2;
        while (P < N) and (FRaw[P + 1] in (AsciiAlnum + ['-', '.'])) do
          Inc(P);
        T := P;  { candidate terminator position }
        { go back until a character stands there that can end the name }
        while T > I + 1 do
        begin
          if (T < N) and not (FRaw[T + 1] in AsciiAlnum) then
          begin
            Found := True;
            Break;
          end;
          Dec(T);
        end;
      end;
      if Found then
      begin
        HandleEntityRef(Copy(FRaw, I + 2, T - (I + 1)));
        if FRaw[T + 1] = ';' then
          K := T + 1
        else
          K := T;
        I := UpdatePos(I, K);
        Continue;
      end;
      { it could still become a reference }
      { incomplete = &[a-zA-Z#] }
      if Ch(I + 1) in (AsciiLetters + ['#']) then
      begin
        if AtEnd and (I + 2 = N) then
          I := UpdatePos(I, I + 1);
        Break;  { incomplete }
      end
      else if I + 1 < N then
      begin
        { not the end of the buffer, and can't be confused
          with some other construct }
        HandleData('&');
        I := UpdatePos(I, I + 1);
      end
      else
        { one & at the end, so wait for more }
        Break;
    end
    else
      raise EAssertionFailed.Create('interesting.search() lied');
  end;
  { at the end, what is left is plain text }
  if AtEnd and (I < N) then
  begin
    if FConvertCharrefs and FEscapable then
      HandleData(HtmlUnescape(Copy(FRaw, I + 1, N - I)))
    else
      HandleData(Copy(FRaw, I + 1, N - I));
    I := UpdatePos(I, N);
  end;
  { keep the rest for the next call }
  FRaw := Copy(FRaw, I + 1, MaxInt);
end;

function THTMLParser.ParseHtmlDeclaration(I: Integer): Integer;
var
  J: Integer;
begin
  if StartsAt('<!--', I) then
    { a real comment }
    Exit(ParseComment(I));
  if StartsAt('<![CDATA[', I) and FSupportCData then
  begin
    J := FindAt(']]>', I + 9);
    if J < 0 then
      Exit(-1);
    UnknownDecl(Copy(FRaw, I + 4, J - (I + 3)));
    Exit(J + 3);
  end;
  { the document type, in any case of the letters }
  if LowerCase(Copy(FRaw, I + 1, 9)) = '<!doctype' then
  begin
    J := FindAt('>', I + 9);
    if J = -1 then
      Exit(-1);
    HandleDecl(Copy(FRaw, I + 3, J - (I + 2)));
    Exit(J + 1);
  end;
  { a marked section of old documents }
  if StartsAt('<![', I) then
  begin
    J := FindAt('>', I + 3);
    if J < 0 then
      Exit(-1);
    if Ch(J - 1) = ']' then
      UnknownDecl(Copy(FRaw, I + 4, J - 1 - (I + 3)))
    else
      HandleComment(Copy(FRaw, I + 3, J - (I + 2)));
    Exit(J + 1);
  end;
  { anything else that begins with <! is taken as a comment }
  Result := ParseBogusComment(I);
end;

function THTMLParser.ParseComment(I: Integer): Integer;
var
  P, N, MStart, MEnd: Integer;
begin
  N := Length(FRaw);
  MStart := -1;
  MEnd := -1;
  { commentclose = --!?> searched from i+4 }
  P := I + 4;
  while P + 2 < N + 0 do
  begin
    if (FRaw[P + 1] = '-') and (FRaw[P + 2] = '-') then
    begin
      { the usual end of a comment }
      if FRaw[P + 3] = '>' then
      begin
        MStart := P;
        MEnd := P + 3;
        Break;
      end;
      { browsers take this as an end as well }
      if (FRaw[P + 3] = '!') and (P + 3 < N) and (FRaw[P + 4] = '>') then
      begin
        MStart := P;
        MEnd := P + 4;
        Break;
      end;
    end;
    Inc(P);
  end;
  if MStart < 0 then
  begin
    { <!--> and <!---> are empty comments }
    { commentabruptclose = -?> matched at i+4 }
    if Ch(I + 4) = '>' then
    begin
      MStart := I + 4;
      MEnd := I + 5;
    end
    else if (Ch(I + 4) = '-') and (I + 5 < N) and (Ch(I + 5) = '>') then
    begin
      MStart := I + 4;
      MEnd := I + 6;
    end
    else
      Exit(-1);
  end;
  { the text begins after the four characters <!-- }
  HandleComment(Copy(FRaw, I + 5, MStart - (I + 4)));
  Result := MEnd;
end;

function THTMLParser.ParseBogusComment(I: Integer): Integer;
var
  P: Integer;
begin
  P := FindAt('>', I + 2);
  if P = -1 then
    Exit(-1);
  HandleComment(Copy(FRaw, I + 3, P - (I + 2)));
  Result := P + 1;
end;

function THTMLParser.ParsePi(I: Integer): Integer;
var
  J: Integer;
begin
  J := FindAt('>', I + 2);
  if J < 0 then
    Exit(-1);
  HandlePi(Copy(FRaw, I + 3, J - (I + 2)));
  Result := J + 1;
end;

{ [\t\n\r\f ]*=[\t\n\r\f ]*('[^']*'|"[^"]*"|(?!['"])[^>\t\n\r\f ]*)
  matched at I with the regex's backtracking; returns the end, or -1
  when the optional group does not match }
function THTMLParser.ValueIndicator(I: Integer; out ValStart,
  ValEnd: Integer): Integer;
var
  N, Q, Q3, E: Integer;
begin
  N := Length(FRaw);
  { spaces may stand before the equals sign }
  Q := I;
  while (Q < N) and (FRaw[Q + 1] in HtmlWs) do
    Inc(Q);
  if (Q >= N) or (FRaw[Q + 1] <> '=') then
    Exit(-1);
  Inc(Q);
  Q3 := Q;
  { and after it }
  while (Q3 < N) and (FRaw[Q3 + 1] in HtmlWs) do
    Inc(Q3);
  if (Q3 < N) and (FRaw[Q3 + 1] in ['''', '"']) then
  { the value has quotes, so it goes up to the same quote }
  begin
    E := FindAt(FRaw[Q3 + 1], Q3 + 1);
    if E >= 0 then
    begin
      ValStart := Q3;
      ValEnd := E + 1;
      Exit(E + 1);
    end;
    { unterminated quote: give back one whitespace character so the
      bare-value branch matches empty there }
    if Q3 > Q then
    begin
      ValStart := Q3 - 1;
      ValEnd := Q3 - 1;
      Exit(Q3 - 1);
    end;
    Exit(-1);
  end;
  { a value without quotes ends at a space or > }
  ValStart := Q3;
  E := Q3;
  while (E < N) and not (FRaw[E + 1] in (HtmlWs + ['>'])) do
    Inc(E);
  ValEnd := E;
  Result := E;
end;

{ locatetagend.match(rawdata, i).end() }
function THTMLParser.LocateTagEnd(I: Integer): Integer;
var
  N, P, Q, VS, VE: Integer;
begin
  N := Length(FRaw);
  P := I;
  if not (Ch(P) in AsciiLetters) or (P >= N) then
    Exit(I);  { callers only use it after starttagopen/endtagopen }
  { the name of the tag }
  Inc(P);
  while (P < N) and not (FRaw[P + 1] in (HtmlWs + ['/', '>'])) do
    Inc(P);
  { slashes between the attributes do not matter }
  while (P < N) and (FRaw[P + 1] in (HtmlWs + ['/'])) do
    Inc(P);
  { one round for each attribute }
  while (P < N) and (FRaw[P] in ['''', '"', #9, #10, #12, #13, ' ', '/']) and
    not (FRaw[P + 1] in (HtmlWs + ['/', '>'])) do
  begin
    { the first character may even be an equals sign }
    Inc(P);
    while (P < N) and not (FRaw[P + 1] in (HtmlWs + ['/', '=', '>'])) do
      Inc(P);
    { the value, if it has one }
    Q := ValueIndicator(P, VS, VE);
    if Q >= 0 then
      P := Q;
    while (P < N) and (FRaw[P + 1] in (HtmlWs + ['/'])) do
      Inc(P);
  end;
  if (P < N) and (FRaw[P + 1] = '>') then
    Inc(P);
  Result := P;
end;

{ tagfind_tolerant.match(rawdata, i): returns end, Tag = group(1) }
function THTMLParser.TagFindTolerant(I: Integer; out Tag: string): Integer;
var
  N, P: Integer;
begin
  N := Length(FRaw);
  P := I + 1;
  while (P < N) and not (FRaw[P + 1] in (HtmlWs + ['/', '>'])) do
    Inc(P);
  Tag := Copy(FRaw, I + 1, P - I);
  while P < N do
  begin
    if FRaw[P + 1] in HtmlWs then
      Inc(P)
    { a slash just before the > belongs to the end of the tag }
    else if (FRaw[P + 1] = '/') and not ((P + 1 < N) and (FRaw[P + 2] = '>')) then
      Inc(P)
    else
      Break;
  end;
  Result := P;
end;

{ attrfind_tolerant.match(rawdata, i): returns end or -1 }
function THTMLParser.AttrFindTolerant(I: Integer; out Name: string;
  out HasRest: Boolean; out Value: string): Integer;
var
  N, P, Q, VS, VE: Integer;
begin
  N := Length(FRaw);
  Name := '';
  Value := '';
  HasRest := False;
  { an attribute needs a space, a slash or a quote before it }
  if (I < 1) or (I >= N) or
    not (FRaw[I] in ['''', '"', #9, #10, #12, #13, ' ', '/']) or
    (FRaw[I + 1] in (HtmlWs + ['/', '>'])) then
    Exit(-1);
  P := I + 1;
  while (P < N) and not (FRaw[P + 1] in (HtmlWs + ['/', '=', '>'])) do
    Inc(P);
  Name := Copy(FRaw, I + 1, P - I);
  Q := ValueIndicator(P, VS, VE);
  if Q >= 0 then
  begin
    HasRest := Q > P;  { group 2 is never empty when it matches }
    { there is a value, although it may be empty }
    HasRest := True;
    Value := Copy(FRaw, VS + 1, VE - VS);
    P := Q;
  end;
  while P < N do
  begin
    if FRaw[P + 1] in HtmlWs then
      Inc(P)
    else if (FRaw[P + 1] = '/') and not ((P + 1 < N) and (FRaw[P + 2] = '>')) then
      Inc(P)
    else
      Break;
  end;
  Result := P;
end;

function THTMLParser.CheckForWholeStartTag(I: Integer): Integer;
var
  J: Integer;
begin
  J := LocateTagEnd(I + 1);
  { the end of the text came before the > }
  if Ch(J - 1) <> '>' then
    Exit(-1);
  Result := J;
end;

function THTMLParser.ParseStartTag(I: Integer): Integer;
var
  EndPos, K, M: Integer;
  Tag, AttrName, AttrValue, EndS: string;
  HasRest: Boolean;
  Names, Values: TStringArray;
  Has: array of Boolean;
begin
  FStartTagText := '';
  FHasStartTagText := False;
  EndPos := CheckForWholeStartTag(I);
  if EndPos < 0 then
    Exit(EndPos);
  { GetStartTagText gives this later }
  FStartTagText := Copy(FRaw, I + 1, EndPos - I);
  FHasStartTagText := True;
  Names := nil;
  Values := nil;
  Has := nil;
  K := TagFindTolerant(I + 1, Tag);
  Tag := PyStrLower(Tag);
  FLastTag := Tag;
  { one attribute after the other }
  while K < EndPos do
  begin
    M := AttrFindTolerant(K, AttrName, HasRest, AttrValue);
    if M < 0 then
      Break;
    SetLength(Names, Length(Names) + 1);
    SetLength(Values, Length(Values) + 1);
    SetLength(Has, Length(Has) + 1);
    Names[High(Names)] := PyStrLower(AttrName);
    { a name without a value is not the same as an empty value }
    if not HasRest then
    begin
      Values[High(Values)] := '';
      Has[High(Has)] := False;
    end
    else
    begin
      { take off the quotes }
      if (Length(AttrValue) >= 1) and
        (((AttrValue[1] = '''') and (AttrValue[Length(AttrValue)] = '''')) or
         ((AttrValue[1] = '"') and (AttrValue[Length(AttrValue)] = '"'))) then
        AttrValue := Copy(AttrValue, 2, Length(AttrValue) - 2);
      { references in a value count too }
      if AttrValue <> '' then
        AttrValue := HtmlUnescape(AttrValue);
      Values[High(Values)] := AttrValue;
      Has[High(Has)] := True;
    end;
    K := M;
  end;
  { what is left must be the end of the tag }
  EndS := PyStrip(Copy(FRaw, K + 1, EndPos - K));
  if (EndS <> '>') and (EndS <> '/>') then
  begin
    { it is not, so pass the tag on as text }
    HandleData(Copy(FRaw, I + 1, EndPos - I));
    Exit(EndPos);
  end;
  if Copy(EndS, Length(EndS) - 1, 2) = '/>' then
    HandleStartEndTag(Tag, Names, Values, Has)  { XHTML-style empty tag }
  else
  begin
    HandleStartTag(Tag, Names, Values, Has);
    { what is in these is not HTML, so it is read as text }
    if (Tag = 'script') or (Tag = 'style') or (Tag = 'xmp') or
      (Tag = 'iframe') or (Tag = 'noembed') or (Tag = 'noframes') or
      (FScripting and (Tag = 'noscript')) or (Tag = 'plaintext') then
      SetCDataMode(Tag, False)
    { text as well, but with references }
    else if (Tag = 'textarea') or (Tag = 'title') then
      SetCDataMode(Tag, True);
  end;
  Result := EndPos;
end;

function THTMLParser.ParseEndTag(I: Integer): Integer;
var
  J: Integer;
  Tag: string;
begin
  if FindAt('>', I + 2) < 0 then  { fast check }
    Exit(-1);
  { an end tag must begin with a letter }
  if not (Ch(I + 2) in AsciiLetters) or (I + 2 >= Length(FRaw)) then
  begin
    if Ch(I + 2) = '>' then  { </> is ignored }
      Exit(I + 3);
    Exit(ParseBogusComment(I));
  end;
  J := LocateTagEnd(I + 2);
  if Ch(J - 1) <> '>' then
    Exit(-1);
  TagFindTolerant(I + 2, Tag);
  HandleEndTag(PyStrLower(Tag));
  { back to normal reading, whichever tag it was }
  ClearCDataMode;
  Result := J;
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

{ ---- tree builder ---- }

constructor THtmlNode.Create(AKind: THtmlNodeKind;
  const ATag: string);
begin
  inherited Create;
  Kind := AKind;
  Tag := ATag;
  Text := '';
  FChildren := nil;
  FAttrNames := nil;
  FAttrValues := nil;
  FAttrHas := nil;
end;

destructor THtmlNode.Destroy;
var
  I: Integer;
begin
  { a node owns the nodes below it }
  for I := 0 to High(FChildren) do
    FChildren[I].Free;
  inherited Destroy;
end;

procedure THtmlNode.AddChild(Node: THtmlNode);
begin
  SetLength(FChildren, Length(FChildren) + 1);
  FChildren[High(FChildren)] := Node;
end;

function THtmlNode.ChildCount: Integer;
begin
  Result := Length(FChildren);
end;

function THtmlNode.ChildAt(Index: Integer): THtmlNode;
var
  Idx: Integer;
begin
  Idx := Index;
  { -1 is the last one, as in Python }
  if Idx < 0 then
    Idx := Idx + Length(FChildren);
  if (Idx < 0) or (Idx > High(FChildren)) then
    raise Exception.Create('list index out of range');
  Result := FChildren[Idx];
end;

function THtmlNode.AttrGet(const Name: string;
  const Default: string = ''): string;
var
  I: Integer;
  LowerName: string;
begin
  Result := Default;
  { the names are stored in small letters }
  LowerName := LowerAsciiStr(Name);
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = LowerName then
      Exit(FAttrValues[I]);
end;

function THtmlNode.AttrHas(const Name: string): Boolean;
var
  I: Integer;
  LowerName: string;
begin
  Result := False;
  LowerName := LowerAsciiStr(Name);
  for I := 0 to High(FAttrNames) do
    if FAttrNames[I] = LowerName then
      Exit(True);
end;

procedure THtmlNode.AttribKeys(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FAttrNames));
  for I := 0 to High(FAttrNames) do
    Names[I] := FAttrNames[I];
end;

function THtmlNode.FindFirst(const TagName: string): THtmlNode;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FChildren) do
  begin
    if (FChildren[I].Kind = hnElement) and
      (FChildren[I].Tag = LowerAsciiStr(TagName)) then
      Exit(FChildren[I]);
    { look below this one before going on to the next }
    Result := FChildren[I].FindFirst(TagName);
    if Result <> nil then
      Exit;
  end;
end;

function THtmlNode.FindAll(const TagName: string): THtmlNodeArray;
var
  I: Integer;
  LowerTag: string;
  ChildMatches: THtmlNodeArray;
begin
  Result := nil;
  LowerTag := LowerAsciiStr(TagName);
  for I := 0 to High(FChildren) do
  begin
    if (FChildren[I].Kind = hnElement) and
      (FChildren[I].Tag = LowerTag) then
    begin
      SetLength(Result, Length(Result) + 1);
      { a node comes before those below it, as in the text }
      Result[High(Result)] := FChildren[I];
    end;
    ChildMatches := FChildren[I].FindAll(TagName);
    { add all the ones from below at once }
    SetLength(Result, Length(Result) + Length(ChildMatches));
    if Length(ChildMatches) > 0 then
      Move(ChildMatches[0], Result[Length(Result) - Length(ChildMatches)],
        Length(ChildMatches) * SizeOf(THtmlNode));
  end;
end;

function THtmlNode.TextContent: string;
var
  I: Integer;
begin
  Result := '';
  if Kind = hnText then
    Exit(Text);
  for I := 0 to High(FChildren) do
    Result := Result + FChildren[I].TextContent;
end;

constructor THtmlTreeBuilder.Create;
begin
  inherited Create(True);
  FRoot := THtmlNode.Create(hnElement, '#document');
  FStack := nil;
  SetLength(FStack, 1);
  { the root is always at the bottom of the stack }
  FStack[0] := FRoot;
end;

destructor THtmlTreeBuilder.Destroy;
begin
  { root ownership passes to caller via RootNode after Parse;
    if still owned here it is freed by caller convention:
    ParseHtmlDocument frees the builder without freeing root }
  inherited Destroy;
end;

function THtmlTreeBuilder.TopNode: THtmlNode;
begin
  Result := FStack[High(FStack)];
end;

procedure THtmlTreeBuilder.AppendNode(Node: THtmlNode);
begin
  TopNode.AddChild(Node);
end;

function CopyAttrs(Node: THtmlNode;
  const Names, Values: TStringArray;
  const HasValues: array of Boolean): THtmlNode;
var
  I: Integer;
begin
  Result := Node;
  SetLength(Result.FAttrNames, Length(Names));
  SetLength(Result.FAttrValues, Length(Values));
  SetLength(Result.FAttrHas, Length(HasValues));
  for I := 0 to High(Names) do
  begin
    Result.FAttrNames[I] := Names[I];
    if I <= High(Values) then
      Result.FAttrValues[I] := Values[I]
    else
      Result.FAttrValues[I] := '';
    if I <= High(HasValues) then
      Result.FAttrHas[I] := HasValues[I]
    else
      Result.FAttrHas[I] := False;
  end;
end;

function IsVoidTag(const Tag: string): Boolean;
begin
  Result := (Tag = 'area') or (Tag = 'base') or
    (Tag = 'br') or (Tag = 'col') or (Tag = 'embed') or
    (Tag = 'hr') or (Tag = 'img') or (Tag = 'input') or
    (Tag = 'link') or (Tag = 'meta') or (Tag = 'param') or
    (Tag = 'source') or (Tag = 'track') or (Tag = 'wbr');
end;

procedure THtmlTreeBuilder.HandleStartTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnElement, Tag);
  CopyAttrs(Node, AttrNames, AttrValues, AttrHasValues);
  AppendNode(Node);
  { tags such as <br> have no end tag, so nothing goes into them }
  if not IsVoidTag(Tag) then
  begin
    SetLength(FStack, Length(FStack) + 1);
    FStack[High(FStack)] := Node;
  end;
end;

procedure THtmlTreeBuilder.HandleStartEndTag(const Tag: string;
  const AttrNames, AttrValues: TStringArray;
  const AttrHasValues: array of Boolean);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnElement, Tag);
  CopyAttrs(Node, AttrNames, AttrValues, AttrHasValues);
  { closed at once, so it is not put onto the stack }
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleEndTag(const Tag: string);
var
  I: Integer;
begin
  { the nearest open tag with this name; the ones inside it end too }
  for I := High(FStack) downto 1 do
    if FStack[I].Tag = Tag then
    { an end tag without a start is passed over, as 0 is the root }
    begin
      SetLength(FStack, I);
      Exit;
    end;
end;

procedure THtmlTreeBuilder.HandleData(const Data: string);
var
  Node: THtmlNode;
  Parent: THtmlNode;
begin
  if Data = '' then
    Exit;
  Parent := TopNode;
  { join pieces of text that follow each other }
  if (Parent.ChildCount > 0) and
    (Parent.ChildAt(-1).Kind = hnText) then
  begin
    Parent.ChildAt(-1).Text :=
      Parent.ChildAt(-1).Text + Data;
    Exit;
  end;
  Node := THtmlNode.Create(hnText, '');
  Node.Text := Data;
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleComment(const Data: string);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnComment, '');
  Node.Text := Data;
  AppendNode(Node);
end;

procedure THtmlTreeBuilder.HandleDecl(const Data: string);
var
  Node: THtmlNode;
begin
  Node := THtmlNode.Create(hnDoctype, '');
  Node.Text := Data;
  AppendNode(Node);
end;

function ParseHtmlDocument(const S: string): THtmlNode;
var
  Builder: THtmlTreeBuilder;
begin
  Builder := THtmlTreeBuilder.Create;
  try
    Builder.Feed(S);
    Builder.Close;
    Result := Builder.FRoot;
    { the caller has the tree now }
    Builder.FRoot := nil;
  finally
    Builder.Free;
  end;
end;

end.
