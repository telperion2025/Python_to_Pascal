unit MarkdownX;

{ MarkdownX - Markdown-to-HTML renderer in the style of
  CommonMark (original implementation, units/extras).

  Built from the public CommonMark specification behaviour
  and verified against markdown-it 4.2.0 (CommonMark preset)
  probed 2026-12-11. Named character references resolve
  through the Html unit's generated HTML5 entity tables.

  Supported subset: ATX and setext headings; paragraphs with
  soft/hard line breaks; blockquotes (with lazy continuation);
  tight/loose bullet and ordered lists incl. nesting;
  thematic breaks; fenced code (backtick/tilde, language
  class) and indented code; HTML blocks (types 1-7 in
  simplified form); link reference definitions (pre-scanned,
  inside containers after stripping quote markers); inline
  code spans, emphasis/strong via the CommonMark delimiter
  algorithm (flanking + odd-match rules), links/images
  (inline, full/collapsed/shortcut references), autolinks,
  inline HTML, backslash escapes and entity references.

  Documented gaps vs full CommonMark: tab handling inside
  inline text is byte-based (indentation uses 4-column tab
  stops); link titles/destinations accept the common forms
  only; lists whose items change marker indent within the
  list are matched at the first item's indent; reference
  definitions must start a block chunk in the main parse
  (a pre-scan still registers them for link resolution);
  emphasis flanking treats non-ASCII bytes as non-punct
  (letters) rather than Unicode punctuation. Input and
  output are UTF-8 byte strings; lone surrogates in numeric
  references become U+FFFD. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EMarkdownError = class(Exception);

function MarkdownToHtml(const MD: string): string;

implementation

uses
  Html, HtmlTables;

{ ---- small helpers ---- }

{ only spaces and tabs; an empty line counts too }
function IsBlankLine(const L: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(L) do
    if (L[I] <> ' ') and (L[I] <> #9) then
      Exit(False);
end;

{ the width of the leading white space in columns, with tab stops every four }
function IndentWidth(const L: string): Integer;
var
  I, Col: Integer;
begin
  Col := 0;
  I := 1;
  while I <= Length(L) do
  begin
    if L[I] = ' ' then
    begin
      Inc(Col);
      Inc(I);
    end
    else if L[I] = #9 then
    begin
      { a tab reaches to the next multiple of four, it is not always four wide
        }
      Col := Col + (4 - (Col mod 4));
      Inc(I);
    end
    else
      Break;
  end;
  Result := Col;
end;

{ take W columns of white space from the front of a line }
function StripColumns(const L: string; W: Integer): string;
var
  I, Col, Tw: Integer;
begin
  if W <= 0 then
    Exit(L);
  Col := 0;
  I := 1;
  while (I <= Length(L)) and (Col < W) do
  begin
    if L[I] = ' ' then
    begin
      Inc(Col);
      Inc(I);
    end
    else if L[I] = #9 then
    begin
      { the width of this tab from the column where it starts }
      Tw := 4 - (Col mod 4);
      { the whole tab fits into what must go }
      if Col + Tw <= W then
      begin
        Col := Col + Tw;
        Inc(I);
      end
      else
      begin
        { the tab reaches past the limit: its remaining columns become spaces
          }
        Result := StringOfChar(' ', Col + Tw - W) +
          Copy(L, I + 1, Length(L) - I);
        Exit;
      end;
    end
    { the text starts before W columns are gone: only white space is taken }
    else
      Break;
  end;
  if I <= Length(L) then
    Result := Copy(L, I, Length(L) - I + 1)
  else
    Result := '';
end;

function TrimRightSpaces(const S: string): string;
var
  I: Integer;
begin
  I := Length(S);
  while (I >= 1) and ((S[I] = ' ') or (S[I] = #9)) do
    Dec(I);
  Result := Copy(S, 1, I);
end;

function TrimLeftSpaces(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and ((S[I] = ' ') or (S[I] = #9)) do
    Inc(I);
  Result := Copy(S, I, Length(S) - I + 1);
end;

function TrimSpaces(const S: string): string;
begin
  Result := TrimRightSpaces(TrimLeftSpaces(S));
end;

{ the characters that a backslash can escape }
function IsAsciiPunct(C: Char): Boolean;
begin
  Result := C in ['!', '"', '#', '$', '%', '&', '''', '(', ')',
    '*', '+', ',', '-', '.', '/', ':', ';', '<', '=', '>',
    '?', '@', '[', '\', ']', '^', '_', '`', '{', '|', '}',
    '~'];
end;

function IsSpaceByte(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = #9) or (C = #10) or (C = #13);
end;

{ for text between tags: quotes may stay as they are }
function EscapeHtmlText(const S: string): string;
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

{ for a value between double quotes, so the quote must be escaped too }
function EscapeHtmlAttr(const S: string): string;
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
    else
      Result := Result + S[I];
    end;
end;

{ one code point as UTF-8 bytes }
function EncodeUtf8(CP: Integer): string;
begin
  { zero, surrogates and numbers past the last code point become the
    replacement character, as CommonMark asks }
  if (CP <= 0) or ((CP >= $D800) and (CP <= $DFFF)) or
    (CP > $10FFFF) then
    CP := $FFFD;
  { one byte for ASCII }
  if CP < $80 then
    Result := Char(CP)
  { two bytes: 5 and 6 bits }
  else if CP < $800 then
    Result := Char($C0 or (CP shr 6)) +
      Char($80 or (CP and $3F))
  { three bytes: 4, 6 and 6 bits }
  else if CP < $10000 then
    Result := Char($E0 or (CP shr 12)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F))
  { four bytes: 3, 6, 6 and 6 bits }
  else
    Result := Char($F0 or (CP shr 18)) +
      Char($80 or ((CP shr 12) and $3F)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F));
end;

{ look a name such as amp up in the sorted table of the Html unit }
function DecodeNamedEntity(const Name: string;
  out Decoded: string): Boolean;
var
  Key: string;
  Lo, Hi, Mid, I, Cnt: Integer;
begin
  { the names in the table end with a semicolon }
  Key := Name + ';';
  Lo := 0;
  Hi := HTML5_COUNT - 1;
  Decoded := '';
  Result := False;
  { binary search }
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Key < HTML5_NAMES[Mid] then
      Hi := Mid - 1
    else if Key > HTML5_NAMES[Mid] then
      Lo := Mid + 1
    else
    begin
      { a name can stand for more than one code point; the next start marks
        the end }
      Cnt := HTML5_STARTS[Mid + 1] - HTML5_STARTS[Mid];
      for I := 0 to Cnt - 1 do
        Decoded := Decoded +
          EncodeUtf8(HTML5_CPS[HTML5_STARTS[Mid] + I]);
      Exit(True);
    end;
  end;
end;

{ Try to decode an entity at S[P] (S[P] = '&'). On success
  returns decoded text and sets Len = consumed chars. }
function TryDecodeEntityAt(const S: string; P: Integer;
  out Decoded: string; out Len: Integer): Boolean;
var
  I, CP: Integer;
  HexMode: Boolean;
begin
  Result := False;
  Decoded := '';
  Len := 0;
  if P > Length(S) then
    Exit;
  { a single & at the end of the text is no entity }
  if (P + 1 > Length(S)) then
    Exit;
  { a number: &#38; or &#x26; }
  if S[P + 1] = '#' then
  begin
    { the first digit, after &# }
    I := P + 2;
    HexMode := False;
    CP := 0;
    if (I <= Length(S)) and ((S[I] = 'x') or (S[I] = 'X')) then
    begin
      HexMode := True;
      Inc(I);
    end;
    { nothing after &# or &#x }
    if I > Length(S) then
      Exit;
    if HexMode then
    begin
      { at least one hexadecimal digit is needed }
      if not (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
        Exit;
      while (I <= Length(S)) and
        (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) do
      begin
        { the digits come before the capitals and these before the small
          letters in ASCII, so two comparisons are enough }
        if S[I] <= '9' then
          CP := CP * 16 + (Ord(S[I]) - Ord('0'))
        else if S[I] <= 'F' then
          CP := CP * 16 + (Ord(S[I]) - Ord('A') + 10)
        else
          CP := CP * 16 + (Ord(S[I]) - Ord('a') + 10);
        { keep the number small, so that a long row of digits cannot overflow;
          it is past the last code point and becomes the replacement character
          }
        if CP > $110000 then
          CP := $110000;
        Inc(I);
      end;
    end
    else
    begin
      if not (S[I] in ['0'..'9']) then
        Exit;
      while (I <= Length(S)) and (S[I] in ['0'..'9']) do
      begin
        CP := CP * 10 + (Ord(S[I]) - Ord('0'));
        if CP > $110000 then
          CP := $110000;
        Inc(I);
      end;
    end;
    { without the semicolon it is ordinary text }
    if (I <= Length(S)) and (S[I] = ';') then
    begin
      Decoded := EncodeUtf8(CP);
      Len := I - P + 1;
      Exit(True);
    end;
    Exit;
  end;
  { named }
  I := P + 1;
  { a name starts with a letter }
  if (I > Length(S)) or
    not (((S[I] >= 'A') and (S[I] <= 'Z')) or
      ((S[I] >= 'a') and (S[I] <= 'z'))) then
    Exit;
  { letters and digits up to the semicolon }
  while (I <= Length(S)) and
    (((S[I] >= 'A') and (S[I] <= 'Z')) or
     ((S[I] >= 'a') and (S[I] <= 'z')) or
     ((S[I] >= '0') and (S[I] <= '9'))) do
    Inc(I);
  if (I <= Length(S)) and (S[I] = ';') and (I > P + 1) then
  begin
    { an unknown name stays as text }
    if DecodeNamedEntity(Copy(S, P + 1, I - P - 1), Decoded) then
    begin
      Len := I - P + 1;
      Exit(True);
    end;
  end;
end;

{ for link targets, titles and labels, where nothing else has a meaning }
function DecodeEscapesAndEntities(const S: string): string;
var
  I, Len: Integer;
  Decoded: string;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    { a backslash before punctuation gives that character; before anything
      else it is an ordinary backslash }
    if (S[I] = '\') and (I < Length(S)) and
      IsAsciiPunct(S[I + 1]) then
    begin
      Result := Result + S[I + 1];
      Inc(I, 2);
    end
    else if S[I] = '&' then
    begin
      if TryDecodeEntityAt(S, I, Decoded, Len) then
      begin
        Result := Result + Decoded;
        Inc(I, Len);
      end
      { no entity: the & stays }
      else
      begin
        Result := Result + '&';
        Inc(I);
      end;
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

{ labels are compared without case (ASCII only) and with each run of white
  space as one space }
function NormalizeLabel(const S: string): string;
var
  I: Integer;
  LastWasSpace: Boolean;
begin
  Result := '';
  { as if a space came before, so that leading white space is dropped }
  LastWasSpace := True;
  for I := 1 to Length(S) do
  begin
    if IsSpaceByte(S[I]) then
    begin
      if not LastWasSpace then
      begin
        Result := Result + ' ';
        LastWasSpace := True;
      end;
    end
    else
    begin
      if (S[I] >= 'A') and (S[I] <= 'Z') then
        Result := Result + Char(Ord(S[I]) + 32)
      else
        Result := Result + S[I];
      LastWasSpace := False;
    end;
  end;
  { at most one space is left at the end }
  Result := TrimRightSpaces(Result);
end;

{ split at any kind of line end; a line end at the end of the text gives no
  extra line }
function SplitLines(const S: string): TStringArray;
var
  Norm, Cur: string;
  I: Integer;
begin
  Result := nil;
  Norm := '';
  I := 1;
  while I <= Length(S) do
  begin
    { CR and CR LF both become LF }
    if (S[I] = #13) then
    begin
      Norm := Norm + #10;
      { skip the LF that belongs to this CR }
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
      Inc(I);
    end
    else
    begin
      Norm := Norm + S[I];
      Inc(I);
    end;
  end;
  Cur := '';
  I := 1;
  while I <= Length(Norm) do
  begin
    if Norm[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + Norm[I];
    Inc(I);
  end;
  { the last line has no line end }
  if Cur <> '' then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur;
  end;
end;

{ the lines from A to B, both included }
function SliceLines(const Lines: TStringArray;
  A, B: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  if A > B then
    Exit;
  SetLength(Result, B - A + 1);
  for I := A to B do
    Result[I - A] := Lines[I];
end;

function JoinLines(const Lines: TStringArray;
  const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Lines[I];
  end;
end;

{ ---- inline node types ---- }

type
  { text, a run of * or _, a code span, finished HTML, a hard line break, and
    the start and end tags of emphasis }
  TInKind = (ikText, ikDelim, ikCode, ikRaw, ikBreak,
    ikEmOpen, ikStrongOpen, ikEmClose, ikStrongClose);

  TInNode = record
    Kind: TInKind;
    Text: string;
    { for a run of * or _: the character and how many are still unused }
    DelimChar: Char;
    Count: Integer;
    { whether the run may start or end emphasis; it can do both }
    CanOpen: Boolean;
    CanClose: Boolean;
  end;

  TInNodeArray = array of TInNode;

  TLinesArray = array of TStringArray;

  { what is known about a line that starts a list item }
  TListMarker = record
    IsOrdered: Boolean;
    { '-', '*' or '+' for a bullet list }
    BulletChar: Char;
    { '.' or ')' after the number of an ordered list }
    DelimChar: Char;
    StartNum: Integer;
    { the column of the marker, and the column where the text of the item
      starts; further lines of the item need this indent }
    MarkerIndent: Integer;
    ContentIndent: Integer;
    { the marker stands alone on its line }
    BlankAfter: Boolean;
    ContentText: string;
  end;

  TMarkdownParser = class
  private
    { link definitions such as [label]: address "title"; the four lists run in
      parallel }
    FRefLabels: TStringArray;
    FRefDests: TStringArray;
    FRefTitles: TStringArray;
    FRefHasTitle: array of Boolean;
    procedure RegisterRef(const RefLabel, Dest, Title: string;
      HasTitle: Boolean);
    function LookupRef(const RefLabel: string;
      out Dest, Title: string; out HasTitle: Boolean):
      Boolean;
    function TryParseRefDef(const Lines: TStringArray;
      Start: Integer; out Consumed: Integer;
      out RefLabel, Dest, Title: string;
      out HasTitle: Boolean): Boolean;
    function MatchATX(const L: string;
      out Level: Integer; out Content: string): Boolean;
    function IsThematicBreak(const L: string): Boolean;
    function MatchFence(const L: string;
      out FenceChar: Char; out FenceLen: Integer;
      out Info: string; out FenceIndent: Integer): Boolean;
    function MatchBlockquote(const L: string;
      out Content: string): Boolean;
    function MatchListItem(const L: string;
      out M: TListMarker): Boolean;
    function IsSetextUnderline(const L: string;
      out Level: Integer): Boolean;
    function HtmlBlockKind(const L: string;
      out TagName: string): Integer;
    function StartsInterruptingBlock(const L: string;
      ParaCtx: Boolean): Boolean;
    function ParseBlocks(const Lines: TStringArray;
      Tight: Boolean): string;
    function ParseList(const Lines: TStringArray;
      var Idx: Integer): string;
    function ParseInlineText(const S: string;
      InLink: Boolean): string;
    procedure PreScanRefs(const Lines: TStringArray);
  public
    function Render(const MD: string): string;
  end;

{ ---- block matchers ---- }

{ a heading such as ## Title }
function TMarkdownParser.MatchATX(const L: string;
  out Level: Integer; out Content: string): Boolean;
var
  I, Start: Integer;
begin
  Result := False;
  { four or more columns would be a code block }
  if IndentWidth(L) > 3 then
    Exit;
  I := 1;
  while (I <= Length(L)) and (L[I] = ' ') do
    Inc(I);
  Start := I;
  while (I <= Length(L)) and (L[I] = '#') do
    Inc(I);
  { the number of # is the level }
  Level := I - Start;
  if (Level < 1) or (Level > 6) then
    Exit;
  { #word without a space is ordinary text }
  if (I <= Length(L)) and (L[I] <> ' ') and (L[I] <> #9) then
    Exit;
  Content := TrimSpaces(Copy(L, I, Length(L) - I + 1));
  { optional closing sequence }
  if (Length(Content) > 0) and (Content[Length(Content)] = '#') then
  begin
    { step back over the # at the end }
    I := Length(Content);
    while (I >= 1) and (Content[I] = '#') do
      Dec(I);
    { they only count as a closing sequence after a space; C# keeps its # }
    if (I = 0) or (Content[I] = ' ') or (Content[I] = #9) then
      Content := TrimRightSpaces(Copy(Content, 1, I));
  end;
  Result := True;
end;

{ a line of three or more equal -, * or _, spaces allowed between them }
function TMarkdownParser.IsThematicBreak(const L: string): Boolean;
var
  I: Integer;
  Ch: Char;
  Count: Integer;
begin
  Result := False;
  if IndentWidth(L) > 3 then
    Exit;
  Ch := #0;
  Count := 0;
  for I := 1 to Length(L) do
  begin
    if L[I] = ' ' then
      Continue;
    if L[I] = #9 then
      Continue;
    if not (L[I] in ['-', '*', '_']) then
      Exit;
    { the first mark decides which one it is }
    if Ch = #0 then
      Ch := L[I]
    else if L[I] <> Ch then
      Exit;
    Inc(Count);
  end;
  Result := Count >= 3;
end;

{ the first or last line of a fenced code block: three or more backticks or
  tildes }
function TMarkdownParser.MatchFence(const L: string;
  out FenceChar: Char; out FenceLen: Integer;
  out Info: string; out FenceIndent: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  FenceIndent := IndentWidth(L);
  if FenceIndent > 3 then
    Exit;
  I := 1;
  while (I <= Length(L)) and ((L[I] = ' ') or (L[I] = #9)) do
    Inc(I);
  if I > Length(L) then
    Exit;
  FenceChar := L[I];
  if (FenceChar <> '`') and (FenceChar <> '~') then
    Exit;
  FenceLen := 0;
  while (I <= Length(L)) and (L[I] = FenceChar) do
  begin
    Inc(FenceLen);
    Inc(I);
  end;
  if FenceLen < 3 then
    Exit;
  { the text after the fence, mostly the name of a language }
  Info := TrimSpaces(Copy(L, I, Length(L) - I + 1));
  { a backtick later in the line means that this is a code span, not a fence }
  if (FenceChar = '`') and (Pos('`', Info) > 0) then
    Exit;
  Result := True;
end;

function TMarkdownParser.MatchBlockquote(const L: string;
  out Content: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if IndentWidth(L) > 3 then
    Exit;
  I := 1;
  while (I <= Length(L)) and ((L[I] = ' ') or (L[I] = #9)) do
    Inc(I);
  if (I > Length(L)) or (L[I] <> '>') then
    Exit;
  Inc(I);
  { one space after the > belongs to the marker }
  if (I <= Length(L)) and ((L[I] = ' ') or (L[I] = #9)) then
    Inc(I);
  Content := Copy(L, I, Length(L) - I + 1);
  Result := True;
end;

function TMarkdownParser.MatchListItem(const L: string;
  out M: TListMarker): Boolean;
var
  I, Digits, AfterCol, Col, NumVal: Integer;
  MarkerW: Integer;
begin
  Result := False;
  FillChar(M, SizeOf(M), 0);
  { the indent is relative to the item around it, whose columns are already
    gone }
  M.MarkerIndent := IndentWidth(L);
  if M.MarkerIndent > 3 then
    Exit;
  I := 1;
  Col := 0;
  { go to the marker and keep its column, because tabs depend on it }
  while (I <= Length(L)) and ((L[I] = ' ') or (L[I] = #9)) do
  begin
    if L[I] = ' ' then
      Inc(Col)
    else
      Col := Col + (4 - (Col mod 4));
    Inc(I);
  end;
  if I > Length(L) then
    Exit;
  M.IsOrdered := False;
  M.BulletChar := #0;
  M.DelimChar := #0;
  M.StartNum := 0;
  { a bullet }
  if L[I] in ['-', '*', '+'] then
  begin
    { -word is ordinary text; the marker needs a space or the end of the line
      }
    if (I < Length(L)) and (L[I + 1] <> ' ') and
      (L[I + 1] <> #9) then
      Exit;
    M.BulletChar := L[I];
    MarkerW := 1;
    Inc(I);
  end
  else if L[I] in ['0'..'9'] then
  begin
    Digits := 0;
    NumVal := 0;
    while (I <= Length(L)) and (L[I] in ['0'..'9']) do
    begin
      NumVal := NumVal * 10 + (Ord(L[I]) - Ord('0'));
      Inc(Digits);
      Inc(I);
    end;
    { longer numbers could overflow in browsers, so CommonMark allows nine
      digits }
    if Digits > 9 then
      Exit;
    { only 1. and 1) start an item }
    if (I > Length(L)) or (L[I] <> '.') and (L[I] <> ')') then
      Exit;
    M.DelimChar := L[I];
    if (I < Length(L)) and (L[I + 1] <> ' ') and
      (L[I + 1] <> #9) then
      Exit;
    M.IsOrdered := True;
    M.StartNum := NumVal;
    { the digits and the character after them }
    MarkerW := Digits + 1;
    Inc(I);
  end
  else
    Exit;
  AfterCol := Col + MarkerW;
  Col := AfterCol;
  { measure following whitespace in columns }
  while (I <= Length(L)) and ((L[I] = ' ') or (L[I] = #9)) do
  begin
    if L[I] = ' ' then
      Inc(Col)
    else
      Col := Col + (4 - (Col mod 4));
    Inc(I);
  end;
  { only white space after the marker }
  M.BlankAfter := I > Length(L);
  if M.BlankAfter then
    { without text on this line the item needs one column after the marker }
    M.ContentIndent := AfterCol + 1
  { five or more columns: one belongs to the marker and the rest is the indent
    of a code block }
  else if Col - AfterCol >= 5 then
    M.ContentIndent := AfterCol + 1
  else
    { one to four spaces: the text decides the column }
    M.ContentIndent := Col;
  if M.BlankAfter then
    M.ContentText := ''
  else if Col - AfterCol >= 5 then
    { give the code block its indent back, now as plain spaces }
    M.ContentText := StringOfChar(' ', Col - AfterCol - 1) +
      Copy(L, I, Length(L) - I + 1)
  else
    M.ContentText := Copy(L, I, Length(L) - I + 1);
  Result := True;
end;

{ a line of = or - below a paragraph makes the paragraph a heading }
function TMarkdownParser.IsSetextUnderline(const L: string;
  out Level: Integer): Boolean;
var
  T: string;
  I: Integer;
  Ch: Char;
begin
  Result := False;
  Level := 0;
  if IndentWidth(L) > 3 then
    Exit;
  T := TrimSpaces(L);
  if T = '' then
    Exit;
  Ch := T[1];
  if (Ch <> '=') and (Ch <> '-') then
    Exit;
  { a single character on the whole line, however many }
  for I := 1 to Length(T) do
    if T[I] <> Ch then
      Exit;
  if Ch = '=' then
    Level := 1
  else
    Level := 2;
  Result := True;
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Char(Ord(Result[I]) + 32);
end;

{ the names of the tags that start an HTML block }
function IsBlockTag(const Tag: string): Boolean;
begin
  { the spaces around the name keep it from matching a part of a longer one }
  Result := Pos(' ' + LowerAsciiStr(Tag) + ' ',
    ' address article aside base basefont blockquote body ' +
    'caption center col colgroup dd details dialog dir ' +
    'div dl dt fieldset figcaption figure footer form ' +
    'frame frameset h1 h2 h3 h4 h5 h6 head header hr ' +
    'html iframe legend li link main menu menuitem nav ' +
    'noframes ol optgroup option p param search section ' +
    'summary table tbody td tfoot th thead title tr ' +
    'track ul ') > 0;
end;

{ find the > that ends a tag, but not one inside a quoted value }
function ScanTagEnd(const L: string; P: Integer;
  out EndPos: Integer): Boolean;
var
  I: Integer;
  Quote: Char;
begin
  Result := False;
  Quote := #0;
  I := P;
  while I <= Length(L) do
  begin
    { inside quotes only the same quote matters }
    if Quote <> #0 then
    begin
      if L[I] = Quote then
        Quote := #0;
    end
    else if (L[I] = '"') or (L[I] = '''') then
      Quote := L[I]
    else if L[I] = '>' then
    begin
      EndPos := I;
      Exit(True);
    end;
    Inc(I);
  end;
end;

{ Returns 0 = none, 1 = comment, 2 = pi, 3 = cdata, 4 = decl,
  5 = block tag, 6 = standalone tag (type 7), 9 = raw-text
  element (script/pre/style/textarea). }
function TMarkdownParser.HtmlBlockKind(const L: string;
  out TagName: string): Integer;
var
  I, EndPos: Integer;
  T, Name: string;
  J: Integer;
begin
  Result := 0;
  TagName := '';
  if IndentWidth(L) > 3 then
    Exit;
  T := TrimLeftSpaces(L);
  if (Length(T) < 2) or (T[1] <> '<') then
    Exit;
  if Copy(T, 1, 4) = '<!--' then
    Exit(1);
  if Copy(T, 1, 2) = '<?' then
    Exit(2);
  if Copy(T, 1, 9) = '<![CDATA[' then
    Exit(3);
  { <!DOCTYPE and the like }
  if (Length(T) >= 3) and (T[2] = '!') and (T[3] >= 'A') and
    (T[3] <= 'Z') then
    Exit(4);
  I := 2;
  { an end tag counts, too }
  if (I <= Length(T)) and (T[I] = '/') then
    Inc(I);
  if I > Length(T) then
    Exit;
  if not (((T[I] >= 'A') and (T[I] <= 'Z')) or
    ((T[I] >= 'a') and (T[I] <= 'z'))) then
    Exit;
  J := I;
  while (J <= Length(T)) and
    (((T[J] >= 'A') and (T[J] <= 'Z')) or
     ((T[J] >= 'a') and (T[J] <= 'z')) or
     ((T[J] >= '0') and (T[J] <= '9')) or (T[J] = '-')) do
    Inc(J);
  { the name of the tag }
  Name := Copy(T, I, J - I);
  { after the name only a space, / or > may follow, otherwise it is an address
    such as <http://...> }
  if (J <= Length(T)) and (T[J] <> ' ') and (T[J] <> #9) and
    (T[J] <> '/') and (T[J] <> '>') then
    Exit;
  TagName := LowerAsciiStr(Name);
  if (TagName = 'script') or (TagName = 'pre') or
    (TagName = 'style') or (TagName = 'textarea') then
  begin
    { an end tag alone does not start raw text }
    if T[2] <> '/' then
      Exit(9);
  end;
  if IsBlockTag(Name) then
    Exit(5);
  { type 7: whole line is one tag, not a block tag }
  { any other tag starts a block only when it stands alone on its line }
  if ScanTagEnd(T, 2, EndPos) then
    if TrimSpaces(Copy(T, EndPos + 1, Length(T) - EndPos)) = '' then
      Exit(6);
end;

{ whether a line ends the paragraph before it (ParaCtx) or, without a
  paragraph, starts a block }
function TMarkdownParser.StartsInterruptingBlock(
  const L: string; ParaCtx: Boolean): Boolean;
var
  Level: Integer;
  Content: string;
  FC: Char;
  FL, FI: Integer;
  M: TListMarker;
  Kind: Integer;
  TagN: string;
begin
  Result := False;
  if MatchATX(L, Level, Content) then
    Exit(True);
  if MatchFence(L, FC, FL, Content, FI) then
    Exit(True);
  if MatchBlockquote(L, Content) then
    Exit(True);
  if IsThematicBreak(L) then
    Exit(True);
  { lists have extra rules, so that a number at the start of a line of text
    does not become a list }
  if MatchListItem(L, M) then
  begin
    if not ParaCtx then
      Exit(True);
    { an empty item cannot end a paragraph }
    if M.BlankAfter then
      Exit;
    { an ordered list can only do so when it starts with 1 }
    if M.IsOrdered and (M.StartNum <> 1) then
      Exit;
    Exit(True);
  end;
  Kind := HtmlBlockKind(L, TagN);
  { kind 6, a single tag of no block element, does not end a paragraph }
  if Kind in [1, 2, 3, 4, 5, 9] then
    Exit(True);
  Result := False;
end;

{ ---- references ---- }

{ the first definition of a label wins }
procedure TMarkdownParser.RegisterRef(
  const RefLabel, Dest, Title: string; HasTitle: Boolean);
var
  Norm: string;
  I: Integer;
begin
  Norm := NormalizeLabel(RefLabel);
  if Norm = '' then
    Exit;
  for I := 0 to High(FRefLabels) do
    if FRefLabels[I] = Norm then
      Exit;
  SetLength(FRefLabels, Length(FRefLabels) + 1);
  SetLength(FRefDests, Length(FRefDests) + 1);
  SetLength(FRefTitles, Length(FRefTitles) + 1);
  SetLength(FRefHasTitle, Length(FRefHasTitle) + 1);
  FRefLabels[High(FRefLabels)] := Norm;
  FRefDests[High(FRefDests)] := Dest;
  FRefTitles[High(FRefTitles)] := Title;
  FRefHasTitle[High(FRefHasTitle)] := HasTitle;
end;

{ find a definition; False when the label is unknown }
function TMarkdownParser.LookupRef(const RefLabel: string;
  out Dest, Title: string; out HasTitle: Boolean): Boolean;
var
  Norm: string;
  I: Integer;
begin
  Norm := NormalizeLabel(RefLabel);
  Result := False;
  Dest := '';
  Title := '';
  HasTitle := False;
  if Norm = '' then
    Exit;
  for I := 0 to High(FRefLabels) do
    if FRefLabels[I] = Norm then
    begin
      Dest := FRefDests[I];
      Title := FRefTitles[I];
      HasTitle := FRefHasTitle[I];
      Exit(True);
    end;
end;

{ Skip spaces/tabs and at most one newline at buffer pos P. }
procedure SkipWsOneNewline(const Buf: string;
  var P: Integer; var UsedNewline: Boolean);
begin
  UsedNewline := False;
  while P <= Length(Buf) do
  begin
    if (Buf[P] = ' ') or (Buf[P] = #9) then
      Inc(P)
    { a second line end would be a blank line, which ends the definition }
    else if (Buf[P] = #10) and not UsedNewline then
    begin
      UsedNewline := True;
      Inc(P);
    end
    else
      Break;
  end;
end;

{ a definition [label]: address "title" from line Start on; it can take
  several lines }
function TMarkdownParser.TryParseRefDef(
  const Lines: TStringArray; Start: Integer;
  out Consumed: Integer; out RefLabel, Dest, Title: string;
  out HasTitle: Boolean): Boolean;
var
  Buf: string;
  I, P, K, LabStart, LabEnd, DestStart, UsedNL: Integer;
  RawLabel, RawDest, RawTitle: string;
  CloseCh: Char;
  NL: Boolean;
  AfterDestLine: Integer;
begin
  Result := False;
  Consumed := 0;
  RefLabel := '';
  Dest := '';
  Title := '';
  HasTitle := False;
  if Start > High(Lines) then
    Exit;
  if IndentWidth(Lines[Start]) > 3 then
    Exit;
  { longer definitions are not looked for }
  { buffer of up to 4 lines }
  Buf := '';
  for I := Start to Start + 3 do
  begin
    if I > High(Lines) then
      Break;
    if I > Start then
      Buf := Buf + #10;
    Buf := Buf + Lines[I];
  end;
  { up to three spaces, then the label in brackets }
  P := 1;
  while (P <= Length(Buf)) and ((Buf[P] = ' ') or (Buf[P] = #9)) do
    Inc(P);
  if (P > Length(Buf)) or (Buf[P] <> '[') then
    Exit;
  Inc(P);
  LabStart := P;
  LabEnd := -1;
  I := P;
  while I <= Length(Buf) do
  begin
    { an escaped bracket does not end the label }
    if (Buf[I] = '\') and (I < Length(Buf)) and
      IsAsciiPunct(Buf[I + 1]) then
      Inc(I, 2)
    { a label cannot hold an open bracket }
    else if Buf[I] = '[' then
      Exit
    else if Buf[I] = ']' then
    begin
      LabEnd := I;
      Break;
    end
    else
      Inc(I);
  end;
  if LabEnd < 0 then
    Exit;
  RawLabel := Copy(Buf, LabStart, LabEnd - LabStart);
  { a label of white space alone does not count }
  if NormalizeLabel(DecodeEscapesAndEntities(RawLabel)) = '' then
    Exit;
  P := LabEnd + 1;
  { the colon must follow at once }
  if (P > Length(Buf)) or (Buf[P] <> ':') then
    Exit;
  Inc(P);
  { the address may be on the next line }
  SkipWsOneNewline(Buf, P, NL);
  if P > Length(Buf) then
    Exit;
  { destination }
  RawDest := '';
  { an address in angle brackets may hold spaces, but no line end }
  if Buf[P] = '<' then
  begin
    Inc(P);
    DestStart := P;
    K := P;
    while (K <= Length(Buf)) and (Buf[K] <> '>') do
    begin
      if (Buf[K] = '<') or (Buf[K] = #10) then
        Exit;
      if (Buf[K] = '\') and (K < Length(Buf)) and
        IsAsciiPunct(Buf[K + 1]) then
        Inc(K, 2)
      else
        Inc(K);
    end;
    if K > Length(Buf) then
      Exit;
    RawDest := Copy(Buf, DestStart, K - DestStart);
    P := K + 1;
  end
  { a bare address ends at white space }
  else
  begin
    DestStart := P;
    K := P;
    while (K <= Length(Buf)) and not IsSpaceByte(Buf[K]) do
    begin
      if (Buf[K] = '\') and (K < Length(Buf)) and
        IsAsciiPunct(Buf[K + 1]) then
        Inc(K, 2)
      else
        Inc(K);
    end;
    RawDest := Copy(Buf, DestStart, K - DestStart);
    { an address is needed }
    if RawDest = '' then
      Exit;
    P := K;
  end;
  { end of dest line }
  { the end of the address line is needed when there is no title }
  AfterDestLine := P;
  while (AfterDestLine <= Length(Buf)) and
    (Buf[AfterDestLine] <> #10) do
    Inc(AfterDestLine);
  RawTitle := '';
  HasTitle := False;
  UsedNL := 0;
  SkipWsOneNewline(Buf, P, NL);
  if NL then
    Inc(UsedNL);
  { now P at title or at EOL/EOF }
  { a title in quotes or in round brackets }
  if (P <= Length(Buf)) and (Buf[P] in ['"', '''', '(']) then
  begin
    CloseCh := Buf[P];
    { the bracket that ends it is a different character }
    if CloseCh = '(' then
      CloseCh := ')';
    Inc(P);
    { from here on DestStart is the start of the title }
    DestStart := P;
    K := P;
    while (K <= Length(Buf)) and (Buf[K] <> CloseCh) do
    begin
      { a bracket inside must be escaped }
      if (CloseCh = ')') and (Buf[K] = '(') then
        Exit;
      if (Buf[K] = '\') and (K < Length(Buf)) and
        IsAsciiPunct(Buf[K + 1]) then
        Inc(K, 2)
      else
        Inc(K);
    end;
    { the title is not closed }
    if K > Length(Buf) then
      Exit;
    RawTitle := Copy(Buf, DestStart, K - DestStart);
    Inc(K);
    { nothing but white space may follow the title on its line }
    while (K <= Length(Buf)) and
      ((Buf[K] = ' ') or (Buf[K] = #9)) do
      Inc(K);
    if (K <= Length(Buf)) and (Buf[K] <> #10) then
      Exit;
    HasTitle := True;
    P := K;
  end
  else
  begin
    { no title: def ends at dest line; ensure rest of dest
      line after dest is blank }
    if (P <= Length(Buf)) and (Buf[P] <> #10) then
      Exit;
    P := AfterDestLine;
  end;
  { consumed lines = newlines up to P }
  { count the line ends before P, and the one at P }
  K := 0;
  for I := 1 to P - 1 do
    if (I <= Length(Buf)) and (Buf[I] = #10) then
      Inc(K);
  if (P <= Length(Buf)) and (Buf[P] = #10) then
    Inc(K);
  Consumed := K + 1;
  { the definition cannot be longer than the text }
  if Start + Consumed - 1 > High(Lines) then
    Consumed := High(Lines) - Start + 1;
  RefLabel := DecodeEscapesAndEntities(RawLabel);
  Dest := DecodeEscapesAndEntities(RawDest);
  Title := DecodeEscapesAndEntities(RawTitle);
  Result := True;
end;

{ collect all definitions before the text is written, because a link may come
  before its definition }
procedure TMarkdownParser.PreScanRefs(
  const Lines: TStringArray);
var
  Virtual: TStringArray;
  I, Consumed: Integer;
  RefLabel, Dest, Title: string;
  HasTitle: Boolean;
  Content, NextContent: string;
  FC: Char;
  FL, FI: Integer;
  InFence: Boolean;
  FenceCh: Char;
  FenceLen: Integer;
begin
  SetLength(Virtual, Length(Lines));
  for I := 0 to High(Lines) do
  begin
    { definitions in quotes count for the whole text, so take the quote marks
      off }
    Content := Lines[I];
    while MatchBlockquote(Content, NextContent) do
      Content := NextContent;
    Virtual[I] := Content;
  end;
  InFence := False;
  FenceCh := #0;
  FenceLen := 0;
  I := 0;
  while I <= High(Virtual) do
  begin
    { nothing inside a code block is a definition }
    if InFence then
    begin
      { check closing fence roughly }
      { the closing fence must use the same character and be at least as long
        }
      if MatchFence(Virtual[I], FC, FL, Content, FI) and
        (FC = FenceCh) and (FL >= FenceLen) and (Content = '') then
        InFence := False;
      Inc(I);
      Continue;
    end;
    { a code block starts here }
    if MatchFence(Virtual[I], FC, FL, Content, FI) then
    begin
      InFence := True;
      FenceCh := FC;
      FenceLen := FL;
      Inc(I);
      Continue;
    end;
    if TryParseRefDef(Virtual, I, Consumed, RefLabel, Dest,
      Title, HasTitle) then
    begin
      RegisterRef(RefLabel, Dest, Title, HasTitle);
      Inc(I, Consumed);
    end
    else
      Inc(I);
  end;
end;

{ ---- block parsing ---- }

{ all items of one list from line Idx on; Idx ends behind it }
function TMarkdownParser.ParseList(
  const Lines: TStringArray; var Idx: Integer): string;
var
  First: TListMarker;
  Items: TLinesArray;
  Loose, Done: Boolean;
  Cur, I, J, K, BlankFrom: Integer;
  M, MK: TListMarker;
  ItemLines: TStringArray;
  Line: string;
  HasInternalBlank: Boolean;
  ItemHtml, Inner: string;
  ContentIndent: Integer;
  NextItem: Boolean;
  { items belong together when they use the same bullet or the same sign after
    the number; another one starts a new list }
  function SameSig(const X: TListMarker): Boolean;
  begin
    if X.IsOrdered <> First.IsOrdered then
      Exit(False);
    if X.IsOrdered then
      Result := X.DelimChar = First.DelimChar
    else
      Result := X.BulletChar = First.BulletChar;
  end;
begin
  Result := '';
  if not MatchListItem(Lines[Idx], First) then
    Exit;
  Items := nil;
  { a list with blank lines between its items is loose: each text gets a
    paragraph }
  Loose := False;
  Done := False;
  Cur := Idx;
  { one item for each round }
  while not Done do
  begin
    if not MatchListItem(Lines[Cur], M) then
      Break;
    ContentIndent := M.ContentIndent;
    ItemLines := nil;
    SetLength(ItemLines, 1);
    { the text of the marker line without the marker }
    ItemLines[0] := M.ContentText;
    Inc(Cur);
    NextItem := False;
    { collect the lines that belong to this item }
    while (Cur <= High(Lines)) and not NextItem and not Done do
    begin
      Line := Lines[Cur];
      { a blank line: what comes after it decides }
      if IsBlankLine(Line) then
      begin
        { the next line with text }
        K := Cur + 1;
        while (K <= High(Lines)) and IsBlankLine(Lines[K]) do
          Inc(K);
        { only blank lines are left }
        if K > High(Lines) then
        begin
          Cur := K;
          Done := True;
          Break;
        end;
        { the next item of this list, with a blank line in between }
        if MatchListItem(Lines[K], MK) and
          (MK.MarkerIndent = First.MarkerIndent) and SameSig(MK) then
        begin
          Loose := True;
          Cur := K;
          NextItem := True;
          Break;
        end;
        { the next line belongs to this item, so the blank lines do as well }
        if IndentWidth(Lines[K]) >= ContentIndent then
        begin
          { one empty line for each blank one }
          for J := Cur to K - 1 do
          begin
            SetLength(ItemLines, Length(ItemLines) + 1);
            ItemLines[High(ItemLines)] := '';
          end;
          Cur := K;
          Continue;
        end;
        { the text after the blank lines is outside the list }
        Done := True;
        Break;
      end;
      { the next item }
      if MatchListItem(Line, MK) and
        (MK.MarkerIndent = First.MarkerIndent) and SameSig(MK) then
      begin
        NextItem := True;
        Break;
      end;
      { indented to the text of the item: it belongs to it, for example a list
        inside this one }
      if IndentWidth(Line) >= ContentIndent then
      begin
        SetLength(ItemLines, Length(ItemLines) + 1);
        ItemLines[High(ItemLines)] :=
          StripColumns(Line, ContentIndent);
        Inc(Cur);
        Continue;
      end;
      { a different kind of list, or another indent }
      if MatchListItem(Line, MK) then
      begin
        Done := True;
        Break;
      end;
      { a line without indent still continues the paragraph above it }
      { lazy continuation }
      if (Length(ItemLines) > 0) and
        (ItemLines[High(ItemLines)] <> '') and
        not StartsInterruptingBlock(Line, True) then
      begin
        SetLength(ItemLines, Length(ItemLines) + 1);
        { its own indent has no meaning }
        ItemLines[High(ItemLines)] := TrimLeftSpaces(Line);
        Inc(Cur);
        Continue;
      end;
      Done := True;
    end;
    { trim trailing blank lines of item; internal blank = loose }
    HasInternalBlank := False;
    BlankFrom := -1;
    { find the first of the blank lines at the end, and blank lines followed
      by text }
    for I := 0 to High(ItemLines) do
    begin
      if ItemLines[I] = '' then
      begin
        if BlankFrom < 0 then
          BlankFrom := I;
      end
      else
      begin
        { there was text again after the blank line }
        if BlankFrom >= 0 then
          HasInternalBlank := True;
        BlankFrom := -1;
      end;
    end;
    if HasInternalBlank then
      Loose := True;
    { cut the blank lines at the end off }
    if BlankFrom >= 0 then
      SetLength(ItemLines, BlankFrom);
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ItemLines;
    if Cur > High(Lines) then
      Done := True;
  end;
  Idx := Cur;
  { the number of the first item counts, the others are not looked at }
  if First.IsOrdered then
  begin
    if First.StartNum <> 1 then
      Result := Format('<ol start="%d">'#10, [First.StartNum])
    else
      Result := '<ol>'#10;
  end
  else
    Result := '<ul>'#10;
  for I := 0 to High(Items) do
  begin
    { each item is a small text of its own with blocks inside }
    ItemHtml := ParseBlocks(Items[I], not Loose);
    if ItemHtml = '' then
    begin
      Result := Result + '<li></li>'#10;
      Continue;
    end;
    if Loose then
    begin
      Result := Result + '<li>'#10 + ItemHtml + '</li>'#10;
    end
    else
    begin
      { in a tight list the text stands directly between the tags, so take the
        line end off }
      Inner := ItemHtml;
      while (Length(Inner) > 0) and
        (Inner[Length(Inner)] = #10) do
        Inner := Copy(Inner, 1, Length(Inner) - 1);
      { the item starts with a block: that starts on its own line }
      if (Copy(ItemHtml, 1, 12) = '<blockquote>') or
        (Copy(ItemHtml, 1, 4) = '<ul>') or
        (Copy(ItemHtml, 1, 4) = '<ol>') or
        (Copy(ItemHtml, 1, 5) = '<pre>') or
        (Copy(ItemHtml, 1, 3) = '<hr') or
        (Copy(ItemHtml, 1, 2) = '<h') then
        Result := Result + '<li>'#10 + ItemHtml + '</li>'#10
      { text followed by a list, a quote or code: the end tag comes after the
        last line end }
      else if (Copy(Inner, Length(Inner) - 4, 5) = '</ul>') or
        (Copy(Inner, Length(Inner) - 4, 5) = '</ol>') or
        (Copy(Inner, Length(Inner) - 12, 13) = '</blockquote>') or
        (Copy(Inner, Length(Inner) - 5, 6) = '</pre>') then
        Result := Result + '<li>' + ItemHtml + '</li>'#10
      else
        Result := Result + '<li>' + Inner + '</li>'#10;
    end;
  end;
  if First.IsOrdered then
    Result := Result + '</ol>'#10
  else
    Result := Result + '</ul>'#10;
end;

{ turn lines into HTML blocks; Tight leaves out the paragraph tags }
function TMarkdownParser.ParseBlocks(
  const Lines: TStringArray; Tight: Boolean): string;
var
  I, J, Lvl, Consumed, CloseLen, TmpI: Integer;
  L, Content, Info, Inner, ParaText: string;
  FC, CloseCh: Char;
  FL, FIndent: Integer;
  QL, PL, CodeLines: TStringArray;
  SetextLvl: Integer;
  RefLabel, RefDest, RefTitle: string;
  RefHasTitle: Boolean;
  Kind: Integer;
  TagN: string;
  RawLines: TStringArray;
  FoundClose: Boolean;
  M: TListMarker;
begin
  Result := '';
  I := 0;
  { the order of the tests matters: the more special block comes first }
  while I <= High(Lines) do
  begin
    L := Lines[I];
    if IsBlankLine(L) then
    begin
      Inc(I);
      Continue;
    end;
    { definitions were read before and give no output }
    if TryParseRefDef(Lines, I, Consumed, RefLabel, RefDest,
      RefTitle, RefHasTitle) then
    begin
      RegisterRef(RefLabel, RefDest, RefTitle, RefHasTitle);
      Inc(I, Consumed);
      Continue;
    end;
    { a fenced code block }
    if MatchFence(L, FC, FL, Info, FIndent) then
    begin
      CodeLines := nil;
      Inc(I);
      FoundClose := False;
      { up to the closing fence, or to the end when it is missing }
      while I <= High(Lines) do
      begin
        { a closing fence has no text after it }
        if MatchFence(Lines[I], CloseCh, CloseLen, Content, TmpI) and
          (CloseCh = FC) and (CloseLen >= FL) and (Content = '') then
        begin
          FoundClose := True;
          Inc(I);
          Break;
        end;
        SetLength(CodeLines, Length(CodeLines) + 1);
        CodeLines[High(CodeLines)] :=
          { when the fence is indented the same indent is taken from the lines
            }
          StripColumns(Lines[I], FIndent);
        Inc(I);
      end;
      Content := '';
      for J := 0 to High(CodeLines) do
        { nothing is interpreted in code, only escaped }
        Content := Content + EscapeHtmlText(CodeLines[J]) + #10;
      if Info <> '' then
      begin
        { the first word names the language }
        J := 1;
        while (J <= Length(Info)) and (Info[J] <> ' ') and
          (Info[J] <> #9) do
          Inc(J);
        Info := Copy(Info, 1, J - 1);
      end;
      if Info <> '' then
        Result := Result + '<pre><code class="language-' +
          EscapeHtmlAttr(Info) + '">' + Content +
          '</code></pre>'#10
      else
        Result := Result + '<pre><code>' + Content +
          '</code></pre>'#10;
      Continue;
    end;
    { a heading }
    if MatchATX(L, Lvl, Content) then
    begin
      Result := Result + '<h' + IntToStr(Lvl) + '>' +
        ParseInlineText(Content, False) + '</h' +
        IntToStr(Lvl) + '>'#10;
      Inc(I);
      Continue;
    end;
    if IsThematicBreak(L) then
    begin
      Result := Result + '<hr />'#10;
      Inc(I);
      Continue;
    end;
    { a quote: collect its lines without the marks }
    if MatchBlockquote(L, Content) then
    begin
      QL := nil;
      while I <= High(Lines) do
      begin
        if MatchBlockquote(Lines[I], Content) then
        begin
          SetLength(QL, Length(QL) + 1);
          QL[High(QL)] := Content;
          Inc(I);
        end
        else if IsBlankLine(Lines[I]) then
          Break
        { a line without > still continues a paragraph of the quote }
        else if (Length(QL) > 0) and
          (QL[High(QL)] <> '') and
          not StartsInterruptingBlock(Lines[I], True) then
        begin
          SetLength(QL, Length(QL) + 1);
          QL[High(QL)] := TrimLeftSpaces(Lines[I]);
          Inc(I);
        end
        else
          Break;
      end;
      { the inside of a quote is a text of its own }
      Inner := ParseBlocks(QL, False);
      if Inner = '' then
        Result := Result + '<blockquote></blockquote>'#10
      else
        Result := Result + '<blockquote>'#10 + Inner +
          '</blockquote>'#10;
      Continue;
    end;
    { HTML is copied as it is }
    Kind := HtmlBlockKind(L, TagN);
    if Kind > 0 then
    begin
      RawLines := nil;
      FoundClose := False;
      while I <= High(Lines) do
      begin
        SetLength(RawLines, Length(RawLines) + 1);
        RawLines[High(RawLines)] := Lines[I];
        { comments and the like end at their own end mark, even after blank
          lines }
        if Kind = 1 then
          FoundClose := Pos('-->', Lines[I]) > 0
        else if Kind = 2 then
          FoundClose := Pos('?>', Lines[I]) > 0
        else if Kind = 3 then
          FoundClose := Pos(']]>', Lines[I]) > 0
        else if Kind = 4 then
          FoundClose := Pos('>', Lines[I]) > 0
        { raw text such as a script ends at its end tag }
        else if Kind = 9 then
          FoundClose :=
            Pos('</' + TagN, LowerAsciiStr(Lines[I])) > 0;
        Inc(I);
        if FoundClose then
          Break;
        { the other tags end at a blank line }
        if (Kind in [5, 6]) and (I <= High(Lines)) and
          IsBlankLine(Lines[I]) then
          Break;
      end;
      Result := Result + JoinLines(RawLines, #10) + #10;
      Continue;
    end;
    { a list; ParseList moves I on }
    if MatchListItem(L, M) then
    begin
      Result := Result + ParseList(Lines, I);
      Continue;
    end;
    { four columns of indent: a code block }
    if IndentWidth(L) >= 4 then
    begin
      CodeLines := nil;
      while I <= High(Lines) do
      begin
        { a blank line can be inside the code }
        if IsBlankLine(Lines[I]) then
        begin
          SetLength(CodeLines, Length(CodeLines) + 1);
          CodeLines[High(CodeLines)] := '';
          Inc(I);
        end
        else if IndentWidth(Lines[I]) >= 4 then
        begin
          SetLength(CodeLines, Length(CodeLines) + 1);
          CodeLines[High(CodeLines)] :=
            StripColumns(Lines[I], 4);
          Inc(I);
        end
        else
          Break;
      end;
      { but blank lines at the end are not part of it }
      while (Length(CodeLines) > 0) and
        (CodeLines[High(CodeLines)] = '') do
        SetLength(CodeLines, Length(CodeLines) - 1);
      Content := '';
      for J := 0 to High(CodeLines) do
        Content := Content + EscapeHtmlText(CodeLines[J]) + #10;
      Result := Result + '<pre><code>' + Content +
        '</code></pre>'#10;
      Continue;
    end;
    { paragraph / setext heading }
    PL := nil;
    SetextLvl := 0;
    { lines up to a blank line or another block }
    while I <= High(Lines) do
    begin
      if IsBlankLine(Lines[I]) then
        Break;
      { the first line is always text, otherwise the loop would not move on }
      if Length(PL) > 0 then
      begin
        { an underline makes all lines above it a heading }
        if IsSetextUnderline(Lines[I], Lvl) then
        begin
          SetextLvl := Lvl;
          Inc(I);
          Break;
        end;
        if StartsInterruptingBlock(Lines[I], True) then
          Break;
      end;
      SetLength(PL, Length(PL) + 1);
      PL[High(PL)] := TrimLeftSpaces(Lines[I]);
      Inc(I);
    end;
    { the line ends stay, because two spaces before one make a hard break }
    ParaText := JoinLines(PL, #10);
    if SetextLvl > 0 then
      Result := Result + '<h' + IntToStr(SetextLvl) + '>' +
        ParseInlineText(ParaText, False) + '</h' +
        IntToStr(SetextLvl) + '>'#10
    else if Tight then
      Result := Result + ParseInlineText(ParaText, False) + #10
    else
      Result := Result + '<p>' +
        ParseInlineText(ParaText, False) + '</p>'#10;
  end;
end;

{ ---- inline parsing ---- }

{ add at the end }
procedure AppendInNode(var Nodes: TInNodeArray;
  const N: TInNode);
begin
  SetLength(Nodes, Length(Nodes) + 1);
  Nodes[High(Nodes)] := N;
end;

{ insert at AtIdx and move the others up }
procedure InsertInNode(var Nodes: TInNodeArray;
  AtIdx: Integer; const N: TInNode);
var
  I: Integer;
begin
  SetLength(Nodes, Length(Nodes) + 1);
  for I := High(Nodes) downto AtIdx + 1 do
    Nodes[I] := Nodes[I - 1];
  Nodes[AtIdx] := N;
end;

{ how many times Ch stands in a row from P on }
function CountRun(const S: string; P: Integer;
  Ch: Char): Integer;
begin
  Result := 0;
  while (P + Result <= Length(S)) and
    (S[P + Result] = Ch) do
    Inc(Result);
end;

{ FindIndex of a backtick run of exactly N starting at or
  after P; returns start pos or -1. }
function FindCodeSpanClose(const S: string;
  P, N: Integer): Integer;
var
  I, M: Integer;
begin
  I := P;
  while I <= Length(S) do
  begin
    if S[I] = '`' then
    begin
      M := CountRun(S, I, '`');
      { only a run of the same length ends the code; a longer or shorter one
        belongs to it }
      if M = N then
        Exit(I);
      Inc(I, M);
    end
    else
      Inc(I);
  end;
  Result := -1;
end;

{ whether the text between < and > is an address with a scheme, such as
  https:... }
function IsUriAutolink(const Cand: string): Boolean;
var
  I, Colon: Integer;
begin
  Result := False;
  Colon := Pos(':', Cand);
  { a scheme has 2 to 32 characters }
  if (Colon < 3) or (Colon > 33) then
    Exit;
  { it starts with a letter and goes on with letters, digits, +, . and - }
  if not (((Cand[1] >= 'A') and (Cand[1] <= 'Z')) or
    ((Cand[1] >= 'a') and (Cand[1] <= 'z'))) then
    Exit;
  for I := 2 to Colon - 1 do
    if not (((Cand[I] >= 'A') and (Cand[I] <= 'Z')) or
      ((Cand[I] >= 'a') and (Cand[I] <= 'z')) or
      ((Cand[I] >= '0') and (Cand[I] <= '9')) or
      (Cand[I] = '+') or (Cand[I] = '.') or (Cand[I] = '-')) then
      Exit;
  { no spaces, angle brackets or control characters after the colon }
  for I := Colon + 1 to Length(Cand) do
    if (Cand[I] = ' ') or (Cand[I] = '<') or
      (Cand[I] = '>') or (Ord(Cand[I]) < 32) then
      Exit;
  Result := True;
end;

{ whether the text between < and > is a mail address }
function IsEmailAutolink(const Cand: string): Boolean;
var
  I, AtPos, DotCount: Integer;
begin
  Result := False;
  AtPos := Pos('@', Cand);
  { something is needed on both sides of the @ }
  if (AtPos <= 1) or (AtPos >= Length(Cand)) then
    Exit;
  { a second @ is not allowed }
  if Pos('@', Copy(Cand, AtPos + 1, Length(Cand) - AtPos)) > 0 then
    Exit;
  DotCount := 0;
  { the characters of the name before the @ }
  for I := 1 to AtPos - 1 do
  begin
    if not (((Cand[I] >= 'A') and (Cand[I] <= 'Z')) or
      ((Cand[I] >= 'a') and (Cand[I] <= 'z')) or
      ((Cand[I] >= '0') and (Cand[I] <= '9')) or
      (Cand[I] in ['.', '!', '#', '$', '%', '&', '''', '*',
        '+', '/', '=', '?', '^', '_', '`', '{', '|', '}', '~', '-'])) then
      Exit;
  end;
  { the domain: letters, digits, - and dots }
  for I := AtPos + 1 to Length(Cand) do
  begin
    if Cand[I] = '.' then
      Inc(DotCount)
    else if not (((Cand[I] >= 'A') and (Cand[I] <= 'Z')) or
      ((Cand[I] >= 'a') and (Cand[I] <= 'z')) or
      ((Cand[I] >= '0') and (Cand[I] <= '9')) or
      (Cand[I] = '-')) then
      Exit;
  end;
  { at least one dot is asked for here, so that <user@host> stays text }
  Result := DotCount >= 1;
end;

{ Scan for a valid inline HTML tag at S[P] = '<'. Returns
  end pos (of '>') or -1. }
function ScanInlineHtmlTag(const S: string;
  P: Integer): Integer;
var
  I, EndPos: Integer;
  OK: Boolean;
begin
  Result := -1;
  if P >= Length(S) then
    Exit;
  { a comment; the four characters are skipped so that its own dashes do not
    end it }
  if Copy(S, P, 4) = '<!--' then
  begin
    I := Pos('-->', Copy(S, P + 4, Length(S) - P - 3));
    if I > 0 then
      { the position of the > in the whole text }
      Exit(P + 4 + I + 1);
    Exit;
  end;
  if Copy(S, P, 2) = '<?' then
  begin
    I := Pos('?>', Copy(S, P + 2, Length(S) - P - 1));
    if I > 0 then
      Exit(P + 2 + I);
    Exit;
  end;
  { CDATA and similar sections }
  if Copy(S, P, 3) = '<![' then
  begin
    I := Pos(']]>', Copy(S, P + 3, Length(S) - P - 2));
    if I > 0 then
      Exit(P + 3 + I + 1);
    Exit;
  end;
  OK := False;
  I := P + 1;
  { an end tag }
  if (I <= Length(S)) and (S[I] = '/') then
    Inc(I);
  if (I <= Length(S)) and (S[I] = '!') then
  begin
    { declaration <!X ... > }
    if (I + 1 <= Length(S)) and (S[I + 1] >= 'A') and
      (S[I + 1] <= 'Z') then
    begin
      if ScanTagEnd(S, I, EndPos) then
        Exit(EndPos);
    end;
    Exit;
  end;
  if (I <= Length(S)) and
    (((S[I] >= 'A') and (S[I] <= 'Z')) or
     ((S[I] >= 'a') and (S[I] <= 'z'))) then
  begin
    { the name of the tag }
    Inc(I);
    while (I <= Length(S)) and
      (((S[I] >= 'A') and (S[I] <= 'Z')) or
       ((S[I] >= 'a') and (S[I] <= 'z')) or
       ((S[I] >= '0') and (S[I] <= '9')) or (S[I] = '-')) do
      Inc(I);
    { what may follow a name; otherwise it was no tag }
    OK := (I > Length(S)) or (S[I] = ' ') or (S[I] = #9) or
      (S[I] = '/') or (S[I] = '>') or (S[I] = #10);
  end;
  if not OK then
    Exit;
  if ScanTagEnd(S, P, EndPos) then
    Result := EndPos;
end;

{ only spaces are encoded; the rest is taken to be a valid address }
function EncodeHref(const U: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(U) do
    if U[I] = ' ' then
      Result := Result + '%20'
    else
      Result := Result + U[I];
end;

{ the text without the tags, for the alt text of an image }
function StripTagsSimple(const S: string): string;
var
  I: Integer;
  InTag: Boolean;
begin
  Result := '';
  InTag := False;
  for I := 1 to Length(S) do
  begin
    if S[I] = '<' then
      InTag := True
    else if S[I] = '>' then
      InTag := False
    else if not InTag then
      Result := Result + S[I];
  end;
end;

{ turn the text of a paragraph into HTML: first into a list of nodes, then the
  runs of * and _ into tags, then into text; InLink forbids a link inside a
  link }
function TMarkdownParser.ParseInlineText(const S: string;
  InLink: Boolean): string;
var
  Nodes: TInNodeArray;
  Node: TInNode;
  Buf: string;
  I, N, RunLen, J, K, M, StartPos, ClosePos, OpenPos: Integer;
  Content, Dest, Title, LabelRaw: string;
  HasTitle: Boolean;
  Found: Boolean;
  Decoded: string;
  ELen: Integer;
  PrevCh, NextCh: Char;
  PrevSpace, PrevPunct, NextSpace, NextPunct: Boolean;
  LeftFlank, RightFlank: Boolean;
  Depth: Integer;
  Opener, Closer, UseN, SumMod: Integer;
  InnerHtml, AltText: string;
  P2, DestStart, TitleStart, TitleEnd: Integer;
  CloseCh: Char;
  SawWs: Boolean;
begin
  Nodes := nil;
  { plain text that is not yet a node }
  Buf := '';
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    { an escaped character is plain text, whatever it means otherwise }
    if (S[I] = '\') and (I < N) and
      IsAsciiPunct(S[I + 1]) then
    begin
      Buf := Buf + S[I + 1];
      Inc(I, 2);
      Continue;
    end;
    { a backslash at the end of a line is a hard break }
    if (S[I] = '\') and (I < N) and (S[I + 1] = #10) then
    begin
      { the text so far must come before the new node }
      if Buf <> '' then
      begin
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikText;
        Node.Text := Buf;
        AppendInNode(Nodes, Node);
        Buf := '';
      end;
      FillChar(Node, SizeOf(Node), 0);
      Node.Kind := ikBreak;
      AppendInNode(Nodes, Node);
      Inc(I, 2);
      Continue;
    end;
    { a code span }
    if S[I] = '`' then
    begin
      RunLen := CountRun(S, I, '`');
      { the same number of backticks must follow somewhere }
      ClosePos := FindCodeSpanClose(S, I + RunLen, RunLen);
      if ClosePos > 0 then
      begin
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        Content := Copy(S, I + RunLen,
          ClosePos - (I + RunLen));
        { a line end inside code is a space }
        Content := StringReplace(Content, #10, ' ', [rfReplaceAll]);
        { one space on each side is taken off, so that code can start with a
          backtick: `` `a` `` }
        if (Length(Content) >= 2) and (Content[1] = ' ') and
          (Content[Length(Content)] = ' ') and
          (TrimSpaces(Content) <> '') then
          Content := Copy(Content, 2, Length(Content) - 2);
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikCode;
        Node.Text := Content;
        AppendInNode(Nodes, Node);
        I := ClosePos + RunLen;
        Continue;
      end
      else
      begin
        { no end: the backticks are text, all of them at once }
        Buf := Buf + StringOfChar('`', RunLen);
        Inc(I, RunLen);
        Continue;
      end;
    end;
    if S[I] = '<' then
    begin
      { autolink? }
      ClosePos := -1;
      { look for the > of an address; spaces and line ends are not allowed }
      J := I + 1;
      while J <= N do
      begin
        if S[J] = '>' then
        begin
          ClosePos := J;
          Break;
        end;
        if (S[J] = '<') or (S[J] = #10) or (S[J] = ' ') then
          Break;
        Inc(J);
      end;
      Content := '';
      if ClosePos > 0 then
        Content := Copy(S, I + 1, ClosePos - I - 1);
      { <https://...> links to itself }
      if (ClosePos > 0) and IsUriAutolink(Content) then
      begin
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikRaw;
        Node.Text := '<a href="' +
          EscapeHtmlAttr(Content) + '">' +
          EscapeHtmlText(Content) + '</a>';
        AppendInNode(Nodes, Node);
        I := ClosePos + 1;
        Continue;
      end;
      { <name@example.com> gets the mail scheme in front }
      if (ClosePos > 0) and IsEmailAutolink(Content) then
      begin
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikRaw;
        Node.Text := '<a href="mailto:' +
          EscapeHtmlAttr(Content) + '">' +
          EscapeHtmlText(Content) + '</a>';
        AppendInNode(Nodes, Node);
        I := ClosePos + 1;
        Continue;
      end;
      Found := False;
      { a tag is copied as it is }
      ClosePos := ScanInlineHtmlTag(S, I);
      if ClosePos > 0 then
      begin
        { tag cannot contain blank line sequence? keep simple:
          reject if raw contains #10#10 }
        Content := Copy(S, I, ClosePos - I + 1);
        if Pos(#10#10, Content) = 0 then
          Found := True;
      end;
      if Found then
      begin
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikRaw;
        Node.Text := Content;
        AppendInNode(Nodes, Node);
        I := ClosePos + 1;
        Continue;
      end;
      { an ordinary < }
      Buf := Buf + '<';
      Inc(I);
      Continue;
    end;
    if S[I] = '&' then
    begin
      { the decoded character is escaped again at the end when it needs it }
      if TryDecodeEntityAt(S, I, Decoded, ELen) then
      begin
        Buf := Buf + Decoded;
        Inc(I, ELen);
      end
      else
      begin
        Buf := Buf + '&';
        Inc(I);
      end;
      Continue;
    end;
    { a link or an image }
    if ((S[I] = '!') and (I < N) and (S[I + 1] = '[')) or
      (S[I] = '[') then
    begin
      { try link/image }
      K := I;
      if S[K] = '!' then
        Inc(K);
      { K at '[' }
      { find the bracket that closes this one, over brackets inside, escaped
        ones and code }
      OpenPos := K;
      Depth := 0;
      ClosePos := -1;
      J := OpenPos;
      while J <= N do
      begin
        if (S[J] = '\') and (J < N) and
          IsAsciiPunct(S[J + 1]) then
          Inc(J, 2)
        else if S[J] = '`' then
        begin
          RunLen := CountRun(S, J, '`');
          M := FindCodeSpanClose(S, J + RunLen, RunLen);
          { brackets inside code do not count }
          if M > 0 then
            J := M + RunLen
          else
            { no code span: only backticks }
            Inc(J, RunLen);
        end
        else if S[J] = '[' then
        begin
          Inc(Depth);
          Inc(J);
        end
        else if S[J] = ']' then
        begin
          Dec(Depth);
          if Depth = 0 then
          begin
            ClosePos := J;
            Break;
          end;
          Inc(J);
        end
        else
          Inc(J);
      end;
      Found := False;
      Dest := '';
      Title := '';
      HasTitle := False;
      { P2 becomes the position after the whole link }
      P2 := 0;
      if ClosePos > 0 then
      begin
        { the text between the brackets }
        LabelRaw := Copy(S, OpenPos + 1,
          ClosePos - OpenPos - 1);
        if (ClosePos < N) and (S[ClosePos + 1] = '(') then
        begin
          { inline destination/title }
          P2 := ClosePos + 2;
          while (P2 <= N) and IsSpaceByte(S[P2]) do
            Inc(P2);
          { the address in angle brackets }
          if (P2 <= N) and (S[P2] = '<') then
          begin
            DestStart := P2 + 1;
            J := DestStart;
            while (J <= N) and (S[J] <> '>') do
            begin
              { no bracket or backslash in it here, otherwise it is not taken
                as a link }
              if (S[J] = '<') or ((S[J] = '\') and (J < N)) then
                Break;
              Inc(J);
            end;
            if (J <= N) and (S[J] = '>') then
            begin
              Dest := DecodeEscapesAndEntities(
                Copy(S, DestStart, J - DestStart));
              P2 := J + 1;
              Found := True;
            end;
          end
          else
          begin
            { a bare address: up to white space or the bracket that closes the
              link }
            DestStart := P2;
            Depth := 0;
            J := P2;
            while J <= N do
            begin
              if (S[J] = '\') and (J < N) and
                IsAsciiPunct(S[J + 1]) then
                Inc(J, 2)
              else if IsSpaceByte(S[J]) or (Ord(S[J]) < 32) then
                Break
              else if S[J] = '(' then
              begin
                Inc(Depth);
                Inc(J);
              end
              else if S[J] = ')' then
              begin
                { brackets inside the address must come in pairs, as in the
                  addresses of an encyclopedia }
                if Depth = 0 then
                  Break;
                Dec(Depth);
                Inc(J);
              end
              else
                Inc(J);
            end;
            { an empty address is allowed: [text]() }
            Dest := DecodeEscapesAndEntities(
              Copy(S, DestStart, J - DestStart));
            P2 := J;
            Found := True;
          end;
          if Found then
          begin
            { a title needs white space before it }
            SawWs := False;
            while (P2 <= N) and IsSpaceByte(S[P2]) do
            begin
              SawWs := True;
              Inc(P2);
            end;
            if (P2 <= N) and (S[P2] = ')') then
            begin
              { no title }
              Inc(P2);
            end
            else if SawWs and (P2 <= N) and
              (S[P2] in ['"', '''', '(']) then
            begin
              CloseCh := S[P2];
              if CloseCh = '''' then
                CloseCh := '''';
              { the end of the title fits its start }
              if S[P2] = '(' then
                CloseCh := ')'
              else if S[P2] = '"' then
                CloseCh := '"'
              else
                CloseCh := '''';
              Inc(P2);
              TitleStart := P2;
              J := P2;
              while (J <= N) and (S[J] <> CloseCh) do
              begin
                { an open bracket inside must be escaped }
                if (CloseCh = ')') and (S[J] = '(') then
                  Break;
                if (S[J] = '\') and (J < N) and
                  IsAsciiPunct(S[J + 1]) then
                  Inc(J, 2)
                else
                  Inc(J);
              end;
              if (J <= N) and (S[J] = CloseCh) then
              begin
                Title := DecodeEscapesAndEntities(
                  Copy(S, TitleStart, J - TitleStart));
                HasTitle := True;
                TitleEnd := J + 1;
                P2 := TitleEnd;
                while (P2 <= N) and IsSpaceByte(S[P2]) do
                  Inc(P2);
                { the bracket that ends the link }
                if (P2 <= N) and (S[P2] = ')') then
                begin
                  Inc(P2);
                end
                else
                  Found := False;
              end
              else
                { the title is not closed: no link }
                Found := False;
            end
            else
              Found := False;
          end;
        end
        else if (ClosePos < N) and (S[ClosePos + 1] = '[') then
        begin
          { full/collapsed reference }
          { [text][label], or [text][] where the text is the label }
          J := ClosePos + 2;
          while (J <= N) and (S[J] <> ']') do
          begin
            if S[J] = '[' then
              Break;
            if (S[J] = '\') and (J < N) and
              IsAsciiPunct(S[J + 1]) then
              Inc(J, 2)
            else
              Inc(J);
          end;
          if (J <= N) and (S[J] = ']') then
          begin
            Content := Copy(S, ClosePos + 2,
              J - (ClosePos + 2));
            if Content = '' then
              Content := LabelRaw;
            if LookupRef(DecodeEscapesAndEntities(Content),
              Dest, Title, HasTitle) then
            begin
              Found := True;
              P2 := J + 1;
            end;
          end;
        end
        else
        begin
          { shortcut reference }
          { [label] alone }
          if LookupRef(DecodeEscapesAndEntities(LabelRaw),
            Dest, Title, HasTitle) then
          begin
            Found := True;
            P2 := ClosePos + 1;
          end;
        end;
      end;
      { a link inside a link is not allowed, an image is }
      if Found and (S[I] = '[') and InLink then
        Found := False;
      if Found then
      begin
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        { the text can hold emphasis, code and images }
        InnerHtml := ParseInlineText(LabelRaw, True);
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikRaw;
        if S[I] = '!' then
        begin
          { the alt text is the plain text of what stands in the brackets }
          AltText := HtmlUnescape(StripTagsSimple(InnerHtml));
          Node.Text := '<img src="' +
            EscapeHtmlAttr(EncodeHref(Dest)) + '" alt="' +
            EscapeHtmlAttr(AltText) + '"';
          if HasTitle then
            Node.Text := Node.Text + ' title="' +
              EscapeHtmlAttr(Title) + '"';
          Node.Text := Node.Text + ' />';
        end
        else
        begin
          Node.Text := '<a href="' +
            EscapeHtmlAttr(EncodeHref(Dest)) + '"';
          if HasTitle then
            Node.Text := Node.Text + ' title="' +
              EscapeHtmlAttr(Title) + '"';
          Node.Text := Node.Text + '>' + InnerHtml + '</a>';
        end;
        AppendInNode(Nodes, Node);
        { go on after the link }
        I := P2;
        Continue;
      end;
      { no link: the bracket is text }
      Buf := Buf + S[I];
      Inc(I);
      Continue;
    end;
    { emphasis: keep the run and decide later, when its partner is known }
    if (S[I] = '*') or (S[I] = '_') then
    begin
      RunLen := CountRun(S, I, S[I]);
      if Buf <> '' then
      begin
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikText;
        Node.Text := Buf;
        AppendInNode(Nodes, Node);
        Buf := '';
      end;
      { the characters around the run decide what it can do; the start and the
        end of the text count as white space }
      if I > 1 then
        PrevCh := S[I - 1]
      else
        PrevCh := #10;
      if I + RunLen <= N then
        NextCh := S[I + RunLen]
      else
        NextCh := #10;
      PrevSpace := IsSpaceByte(PrevCh);
      PrevPunct := IsAsciiPunct(PrevCh);
      NextSpace := IsSpaceByte(NextCh);
      NextPunct := IsAsciiPunct(NextCh);
      { left flanking: the run stands before a word }
      LeftFlank := (not NextSpace) and
        ((not NextPunct) or PrevSpace or PrevPunct);
      { right flanking: it stands after a word }
      RightFlank := (not PrevSpace) and
        ((not PrevPunct) or NextSpace or NextPunct);
      FillChar(Node, SizeOf(Node), 0);
      Node.Kind := ikDelim;
      Node.DelimChar := S[I];
      Node.Count := RunLen;
      { a * may also stand inside a word }
      if S[I] = '*' then
      begin
        Node.CanOpen := LeftFlank;
        Node.CanClose := RightFlank;
      end
      else
      begin
        { an _ inside a word, as in snake_case, is neither start nor end }
        Node.CanOpen := LeftFlank and
          ((not RightFlank) or PrevPunct);
        Node.CanClose := RightFlank and
          ((not LeftFlank) or NextPunct);
      end;
      AppendInNode(Nodes, Node);
      Inc(I, RunLen);
      Continue;
    end;
    if S[I] = #10 then
    begin
      { hard break if buffer ends with 2+ spaces }
      K := 0;
      { count the spaces at the end of the line }
      while (K < Length(Buf)) and
        (Buf[Length(Buf) - K] = ' ') do
        Inc(K);
      if K >= 2 then
      begin
        { they are not written }
        Buf := Copy(Buf, 1, Length(Buf) - K);
        if Buf <> '' then
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node.Kind := ikText;
          Node.Text := Buf;
          AppendInNode(Nodes, Node);
          Buf := '';
        end;
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikBreak;
        AppendInNode(Nodes, Node);
      end
      else
        { an ordinary line end stays }
        Buf := Buf + #10;
      Inc(I);
      Continue;
    end;
    Buf := Buf + S[I];
    Inc(I);
  end;
  { the rest of the text }
  if Buf <> '' then
  begin
    FillChar(Node, SizeOf(Node), 0);
    Node.Kind := ikText;
    Node.Text := Buf;
    AppendInNode(Nodes, Node);
  end;

  { emphasis processing (delimiter stack, simplified) }
  { take one pair in each round until none is left }
  while True do
  begin
    Closer := -1;
    Opener := -1;
    UseN := 0;
    { the first run that can end emphasis and has an opener before it }
    for J := 0 to High(Nodes) do
    begin
      if (Nodes[J].Kind <> ikDelim) or (not Nodes[J].CanClose) or
        (Nodes[J].Count <= 0) then
        Continue;
      { search backwards for opener }
      { the nearest opener of the same character }
      for K := J - 1 downto 0 do
      begin
        if (Nodes[K].Kind <> ikDelim) or
          (Nodes[K].DelimChar <> Nodes[J].DelimChar) or
          (not Nodes[K].CanOpen) or (Nodes[K].Count <= 0) then
          Continue;
        { the rule of three: when one of the runs can both open and close,
          their lengths must not add up to a multiple of three, unless both
          are such multiples }
        SumMod := (Nodes[K].Count + Nodes[J].Count) mod 3;
        if ((Nodes[K].CanClose) or (Nodes[J].CanOpen)) and
          (SumMod = 0) and
          not ((Nodes[K].Count mod 3 = 0) and
            (Nodes[J].Count mod 3 = 0)) then
          Continue;
        Opener := K;
        Break;
      end;
      if Opener >= 0 then
      begin
        Closer := J;
        Break;
      end;
    end;
    if Closer < 0 then
      Break;
    { two characters on both sides make strong, one makes emphasis }
    if (Nodes[Opener].Count >= 2) and (Nodes[Closer].Count >= 2) then
      UseN := 2
    else
      UseN := 1;
    { deactivate inner delimiters first (original indices) }
    { what is still open between the two cannot be closed any more }
    for K := Opener + 1 to Closer - 1 do
      if Nodes[K].Kind = ikDelim then
      begin
        Nodes[K].CanOpen := False;
        Nodes[K].CanClose := False;
      end;
    FillChar(Node, SizeOf(Node), 0);
    if UseN = 2 then
      Node.Kind := ikStrongClose
    else
      Node.Kind := ikEmClose;
    { the end tag goes before the closing run, then the start tag after the
      opening one; in this order the first position stays right }
    InsertInNode(Nodes, Closer, Node);
    FillChar(Node, SizeOf(Node), 0);
    if UseN = 2 then
      Node.Kind := ikStrongOpen
    else
      Node.Kind := ikEmOpen;
    InsertInNode(Nodes, Opener + 1, Node);
    { take the used characters off; the closing run has moved by two places }
    Nodes[Opener].Count := Nodes[Opener].Count - UseN;
    Nodes[Closer + 2].Count := Nodes[Closer + 2].Count - UseN;
  end;

  Result := '';
  for I := 0 to High(Nodes) do
    case Nodes[I].Kind of
      ikText: Result := Result + EscapeHtmlText(Nodes[I].Text);
      { the characters that found no partner are text }
      ikDelim:
        if Nodes[I].Count > 0 then
          Result := Result +
            StringOfChar(Nodes[I].DelimChar, Nodes[I].Count);
      ikCode:
        Result := Result + '<code>' +
          EscapeHtmlText(Nodes[I].Text) + '</code>';
      ikRaw: Result := Result + Nodes[I].Text;
      ikBreak: Result := Result + '<br />'#10;
      ikEmOpen: Result := Result + '<em>';
      ikStrongOpen: Result := Result + '<strong>';
      ikEmClose: Result := Result + '</em>';
      ikStrongClose: Result := Result + '</strong>';
    end;
end;

function TMarkdownParser.Render(const MD: string): string;
var
  Lines: TStringArray;
begin
  { a parser can be used again, so forget the definitions of the last text }
  FRefLabels := nil;
  FRefDests := nil;
  FRefTitles := nil;
  FRefHasTitle := nil;
  Lines := SplitLines(MD);
  PreScanRefs(Lines);
  Result := ParseBlocks(Lines, False);
end;

function MarkdownToHtml(const MD: string): string;
var
  P: TMarkdownParser;
begin
  P := TMarkdownParser.Create;
  try
    Result := P.Render(MD);
  finally
    P.Free;
  end;
end;

end.
