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

function IsBlankLine(const L: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(L) do
    if (L[I] <> ' ') and (L[I] <> #9) then
      Exit(False);
end;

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
      Col := Col + (4 - (Col mod 4));
      Inc(I);
    end
    else
      Break;
  end;
  Result := Col;
end;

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
      Tw := 4 - (Col mod 4);
      if Col + Tw <= W then
      begin
        Col := Col + Tw;
        Inc(I);
      end
      else
      begin
        Result := StringOfChar(' ', Col + Tw - W) +
          Copy(L, I + 1, Length(L) - I);
        Exit;
      end;
    end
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

function EncodeUtf8(CP: Integer): string;
begin
  if (CP <= 0) or ((CP >= $D800) and (CP <= $DFFF)) or
    (CP > $10FFFF) then
    CP := $FFFD;
  if CP < $80 then
    Result := Char(CP)
  else if CP < $800 then
    Result := Char($C0 or (CP shr 6)) +
      Char($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Char($E0 or (CP shr 12)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F))
  else
    Result := Char($F0 or (CP shr 18)) +
      Char($80 or ((CP shr 12) and $3F)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F));
end;

function DecodeNamedEntity(const Name: string;
  out Decoded: string): Boolean;
var
  Key: string;
  Lo, Hi, Mid, I, Cnt: Integer;
begin
  Key := Name + ';';
  Lo := 0;
  Hi := HTML5_COUNT - 1;
  Decoded := '';
  Result := False;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Key < HTML5_NAMES[Mid] then
      Hi := Mid - 1
    else if Key > HTML5_NAMES[Mid] then
      Lo := Mid + 1
    else
    begin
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
  if (P + 1 > Length(S)) then
    Exit;
  if S[P + 1] = '#' then
  begin
    I := P + 2;
    HexMode := False;
    CP := 0;
    if (I <= Length(S)) and ((S[I] = 'x') or (S[I] = 'X')) then
    begin
      HexMode := True;
      Inc(I);
    end;
    if I > Length(S) then
      Exit;
    if HexMode then
    begin
      if not (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
        Exit;
      while (I <= Length(S)) and
        (S[I] in ['0'..'9', 'a'..'f', 'A'..'F']) do
      begin
        if S[I] <= '9' then
          CP := CP * 16 + (Ord(S[I]) - Ord('0'))
        else if S[I] <= 'F' then
          CP := CP * 16 + (Ord(S[I]) - Ord('A') + 10)
        else
          CP := CP * 16 + (Ord(S[I]) - Ord('a') + 10);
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
  if (I > Length(S)) or
    not (((S[I] >= 'A') and (S[I] <= 'Z')) or
      ((S[I] >= 'a') and (S[I] <= 'z'))) then
    Exit;
  while (I <= Length(S)) and
    (((S[I] >= 'A') and (S[I] <= 'Z')) or
     ((S[I] >= 'a') and (S[I] <= 'z')) or
     ((S[I] >= '0') and (S[I] <= '9'))) do
    Inc(I);
  if (I <= Length(S)) and (S[I] = ';') and (I > P + 1) then
  begin
    if DecodeNamedEntity(Copy(S, P + 1, I - P - 1), Decoded) then
    begin
      Len := I - P + 1;
      Exit(True);
    end;
  end;
end;

function DecodeEscapesAndEntities(const S: string): string;
var
  I, Len: Integer;
  Decoded: string;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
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

function NormalizeLabel(const S: string): string;
var
  I: Integer;
  LastWasSpace: Boolean;
begin
  Result := '';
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
  Result := TrimRightSpaces(Result);
end;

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
    if (S[I] = #13) then
    begin
      Norm := Norm + #10;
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
  if Cur <> '' then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur;
  end;
end;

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
  TInKind = (ikText, ikDelim, ikCode, ikRaw, ikBreak,
    ikEmOpen, ikStrongOpen, ikEmClose, ikStrongClose);

  TInNode = record
    Kind: TInKind;
    Text: string;
    DelimChar: Char;
    Count: Integer;
    CanOpen: Boolean;
    CanClose: Boolean;
  end;

  TInNodeArray = array of TInNode;

  TLinesArray = array of TStringArray;

  TListMarker = record
    IsOrdered: Boolean;
    BulletChar: Char;
    DelimChar: Char;
    StartNum: Integer;
    MarkerIndent: Integer;
    ContentIndent: Integer;
    BlankAfter: Boolean;
    ContentText: string;
  end;

  TMarkdownParser = class
  private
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

function TMarkdownParser.MatchATX(const L: string;
  out Level: Integer; out Content: string): Boolean;
var
  I, Start: Integer;
begin
  Result := False;
  if IndentWidth(L) > 3 then
    Exit;
  I := 1;
  while (I <= Length(L)) and (L[I] = ' ') do
    Inc(I);
  Start := I;
  while (I <= Length(L)) and (L[I] = '#') do
    Inc(I);
  Level := I - Start;
  if (Level < 1) or (Level > 6) then
    Exit;
  if (I <= Length(L)) and (L[I] <> ' ') and (L[I] <> #9) then
    Exit;
  Content := TrimSpaces(Copy(L, I, Length(L) - I + 1));
  { optional closing sequence }
  if (Length(Content) > 0) and (Content[Length(Content)] = '#') then
  begin
    I := Length(Content);
    while (I >= 1) and (Content[I] = '#') do
      Dec(I);
    if (I = 0) or (Content[I] = ' ') or (Content[I] = #9) then
      Content := TrimRightSpaces(Copy(Content, 1, I));
  end;
  Result := True;
end;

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
    if Ch = #0 then
      Ch := L[I]
    else if L[I] <> Ch then
      Exit;
    Inc(Count);
  end;
  Result := Count >= 3;
end;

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
  Info := TrimSpaces(Copy(L, I, Length(L) - I + 1));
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
  M.MarkerIndent := IndentWidth(L);
  if M.MarkerIndent > 3 then
    Exit;
  I := 1;
  Col := 0;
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
  if L[I] in ['-', '*', '+'] then
  begin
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
    if Digits > 9 then
      Exit;
    if (I > Length(L)) or (L[I] <> '.') and (L[I] <> ')') then
      Exit;
    M.DelimChar := L[I];
    if (I < Length(L)) and (L[I + 1] <> ' ') and
      (L[I + 1] <> #9) then
      Exit;
    M.IsOrdered := True;
    M.StartNum := NumVal;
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
  M.BlankAfter := I > Length(L);
  if M.BlankAfter then
    M.ContentIndent := AfterCol + 1
  else if Col - AfterCol >= 5 then
    M.ContentIndent := AfterCol + 1
  else
    M.ContentIndent := Col;
  if M.BlankAfter then
    M.ContentText := ''
  else if Col - AfterCol >= 5 then
    M.ContentText := StringOfChar(' ', Col - AfterCol - 1) +
      Copy(L, I, Length(L) - I + 1)
  else
    M.ContentText := Copy(L, I, Length(L) - I + 1);
  Result := True;
end;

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

function IsBlockTag(const Tag: string): Boolean;
begin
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
  if (Length(T) >= 3) and (T[2] = '!') and (T[3] >= 'A') and
    (T[3] <= 'Z') then
    Exit(4);
  I := 2;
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
  Name := Copy(T, I, J - I);
  if (J <= Length(T)) and (T[J] <> ' ') and (T[J] <> #9) and
    (T[J] <> '/') and (T[J] <> '>') then
    Exit;
  TagName := LowerAsciiStr(Name);
  if (TagName = 'script') or (TagName = 'pre') or
    (TagName = 'style') or (TagName = 'textarea') then
  begin
    if T[2] <> '/' then
      Exit(9);
  end;
  if IsBlockTag(Name) then
    Exit(5);
  { type 7: whole line is one tag, not a block tag }
  if ScanTagEnd(T, 2, EndPos) then
    if TrimSpaces(Copy(T, EndPos + 1, Length(T) - EndPos)) = '' then
      Exit(6);
end;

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
  if MatchListItem(L, M) then
  begin
    if not ParaCtx then
      Exit(True);
    if M.BlankAfter then
      Exit;
    if M.IsOrdered and (M.StartNum <> 1) then
      Exit;
    Exit(True);
  end;
  Kind := HtmlBlockKind(L, TagN);
  if Kind in [1, 2, 3, 4, 5, 9] then
    Exit(True);
  Result := False;
end;

{ ---- references ---- }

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
    else if (Buf[P] = #10) and not UsedNewline then
    begin
      UsedNewline := True;
      Inc(P);
    end
    else
      Break;
  end;
end;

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
    if (Buf[I] = '\') and (I < Length(Buf)) and
      IsAsciiPunct(Buf[I + 1]) then
      Inc(I, 2)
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
  if NormalizeLabel(DecodeEscapesAndEntities(RawLabel)) = '' then
    Exit;
  P := LabEnd + 1;
  if (P > Length(Buf)) or (Buf[P] <> ':') then
    Exit;
  Inc(P);
  SkipWsOneNewline(Buf, P, NL);
  if P > Length(Buf) then
    Exit;
  { destination }
  RawDest := '';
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
    if RawDest = '' then
      Exit;
    P := K;
  end;
  { end of dest line }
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
  if (P <= Length(Buf)) and (Buf[P] in ['"', '''', '(']) then
  begin
    CloseCh := Buf[P];
    if CloseCh = '(' then
      CloseCh := ')';
    Inc(P);
    DestStart := P;
    K := P;
    while (K <= Length(Buf)) and (Buf[K] <> CloseCh) do
    begin
      if (CloseCh = ')') and (Buf[K] = '(') then
        Exit;
      if (Buf[K] = '\') and (K < Length(Buf)) and
        IsAsciiPunct(Buf[K + 1]) then
        Inc(K, 2)
      else
        Inc(K);
    end;
    if K > Length(Buf) then
      Exit;
    RawTitle := Copy(Buf, DestStart, K - DestStart);
    Inc(K);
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
  K := 0;
  for I := 1 to P - 1 do
    if (I <= Length(Buf)) and (Buf[I] = #10) then
      Inc(K);
  if (P <= Length(Buf)) and (Buf[P] = #10) then
    Inc(K);
  Consumed := K + 1;
  if Start + Consumed - 1 > High(Lines) then
    Consumed := High(Lines) - Start + 1;
  RefLabel := DecodeEscapesAndEntities(RawLabel);
  Dest := DecodeEscapesAndEntities(RawDest);
  Title := DecodeEscapesAndEntities(RawTitle);
  Result := True;
end;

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
    if InFence then
    begin
      { check closing fence roughly }
      if MatchFence(Virtual[I], FC, FL, Content, FI) and
        (FC = FenceCh) and (FL >= FenceLen) and (Content = '') then
        InFence := False;
      Inc(I);
      Continue;
    end;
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
  Loose := False;
  Done := False;
  Cur := Idx;
  while not Done do
  begin
    if not MatchListItem(Lines[Cur], M) then
      Break;
    ContentIndent := M.ContentIndent;
    ItemLines := nil;
    SetLength(ItemLines, 1);
    ItemLines[0] := M.ContentText;
    Inc(Cur);
    NextItem := False;
    while (Cur <= High(Lines)) and not NextItem and not Done do
    begin
      Line := Lines[Cur];
      if IsBlankLine(Line) then
      begin
        K := Cur + 1;
        while (K <= High(Lines)) and IsBlankLine(Lines[K]) do
          Inc(K);
        if K > High(Lines) then
        begin
          Cur := K;
          Done := True;
          Break;
        end;
        if MatchListItem(Lines[K], MK) and
          (MK.MarkerIndent = First.MarkerIndent) and SameSig(MK) then
        begin
          Loose := True;
          Cur := K;
          NextItem := True;
          Break;
        end;
        if IndentWidth(Lines[K]) >= ContentIndent then
        begin
          for J := Cur to K - 1 do
          begin
            SetLength(ItemLines, Length(ItemLines) + 1);
            ItemLines[High(ItemLines)] := '';
          end;
          Cur := K;
          Continue;
        end;
        Done := True;
        Break;
      end;
      if MatchListItem(Line, MK) and
        (MK.MarkerIndent = First.MarkerIndent) and SameSig(MK) then
      begin
        NextItem := True;
        Break;
      end;
      if IndentWidth(Line) >= ContentIndent then
      begin
        SetLength(ItemLines, Length(ItemLines) + 1);
        ItemLines[High(ItemLines)] :=
          StripColumns(Line, ContentIndent);
        Inc(Cur);
        Continue;
      end;
      if MatchListItem(Line, MK) then
      begin
        Done := True;
        Break;
      end;
      { lazy continuation }
      if (Length(ItemLines) > 0) and
        (ItemLines[High(ItemLines)] <> '') and
        not StartsInterruptingBlock(Line, True) then
      begin
        SetLength(ItemLines, Length(ItemLines) + 1);
        ItemLines[High(ItemLines)] := TrimLeftSpaces(Line);
        Inc(Cur);
        Continue;
      end;
      Done := True;
    end;
    { trim trailing blank lines of item; internal blank = loose }
    HasInternalBlank := False;
    BlankFrom := -1;
    for I := 0 to High(ItemLines) do
    begin
      if ItemLines[I] = '' then
      begin
        if BlankFrom < 0 then
          BlankFrom := I;
      end
      else
      begin
        if BlankFrom >= 0 then
          HasInternalBlank := True;
        BlankFrom := -1;
      end;
    end;
    if HasInternalBlank then
      Loose := True;
    if BlankFrom >= 0 then
      SetLength(ItemLines, BlankFrom);
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)] := ItemLines;
    if Cur > High(Lines) then
      Done := True;
  end;
  Idx := Cur;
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
      Inner := ItemHtml;
      while (Length(Inner) > 0) and
        (Inner[Length(Inner)] = #10) do
        Inner := Copy(Inner, 1, Length(Inner) - 1);
      if (Copy(ItemHtml, 1, 12) = '<blockquote>') or
        (Copy(ItemHtml, 1, 4) = '<ul>') or
        (Copy(ItemHtml, 1, 4) = '<ol>') or
        (Copy(ItemHtml, 1, 5) = '<pre>') or
        (Copy(ItemHtml, 1, 3) = '<hr') or
        (Copy(ItemHtml, 1, 2) = '<h') then
        Result := Result + '<li>'#10 + ItemHtml + '</li>'#10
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
  while I <= High(Lines) do
  begin
    L := Lines[I];
    if IsBlankLine(L) then
    begin
      Inc(I);
      Continue;
    end;
    if TryParseRefDef(Lines, I, Consumed, RefLabel, RefDest,
      RefTitle, RefHasTitle) then
    begin
      RegisterRef(RefLabel, RefDest, RefTitle, RefHasTitle);
      Inc(I, Consumed);
      Continue;
    end;
    if MatchFence(L, FC, FL, Info, FIndent) then
    begin
      CodeLines := nil;
      Inc(I);
      FoundClose := False;
      while I <= High(Lines) do
      begin
        if MatchFence(Lines[I], CloseCh, CloseLen, Content, TmpI) and
          (CloseCh = FC) and (CloseLen >= FL) and (Content = '') then
        begin
          FoundClose := True;
          Inc(I);
          Break;
        end;
        SetLength(CodeLines, Length(CodeLines) + 1);
        CodeLines[High(CodeLines)] :=
          StripColumns(Lines[I], FIndent);
        Inc(I);
      end;
      Content := '';
      for J := 0 to High(CodeLines) do
        Content := Content + EscapeHtmlText(CodeLines[J]) + #10;
      if Info <> '' then
      begin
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
      Inner := ParseBlocks(QL, False);
      if Inner = '' then
        Result := Result + '<blockquote></blockquote>'#10
      else
        Result := Result + '<blockquote>'#10 + Inner +
          '</blockquote>'#10;
      Continue;
    end;
    Kind := HtmlBlockKind(L, TagN);
    if Kind > 0 then
    begin
      RawLines := nil;
      FoundClose := False;
      while I <= High(Lines) do
      begin
        SetLength(RawLines, Length(RawLines) + 1);
        RawLines[High(RawLines)] := Lines[I];
        if Kind = 1 then
          FoundClose := Pos('-->', Lines[I]) > 0
        else if Kind = 2 then
          FoundClose := Pos('?>', Lines[I]) > 0
        else if Kind = 3 then
          FoundClose := Pos(']]>', Lines[I]) > 0
        else if Kind = 4 then
          FoundClose := Pos('>', Lines[I]) > 0
        else if Kind = 9 then
          FoundClose :=
            Pos('</' + TagN, LowerAsciiStr(Lines[I])) > 0;
        Inc(I);
        if FoundClose then
          Break;
        if (Kind in [5, 6]) and (I <= High(Lines)) and
          IsBlankLine(Lines[I]) then
          Break;
      end;
      Result := Result + JoinLines(RawLines, #10) + #10;
      Continue;
    end;
    if MatchListItem(L, M) then
    begin
      Result := Result + ParseList(Lines, I);
      Continue;
    end;
    if IndentWidth(L) >= 4 then
    begin
      CodeLines := nil;
      while I <= High(Lines) do
      begin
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
    while I <= High(Lines) do
    begin
      if IsBlankLine(Lines[I]) then
        Break;
      if Length(PL) > 0 then
      begin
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

procedure AppendInNode(var Nodes: TInNodeArray;
  const N: TInNode);
begin
  SetLength(Nodes, Length(Nodes) + 1);
  Nodes[High(Nodes)] := N;
end;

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
      if M = N then
        Exit(I);
      Inc(I, M);
    end
    else
      Inc(I);
  end;
  Result := -1;
end;

function IsUriAutolink(const Cand: string): Boolean;
var
  I, Colon: Integer;
begin
  Result := False;
  Colon := Pos(':', Cand);
  if (Colon < 3) or (Colon > 33) then
    Exit;
  if not (((Cand[1] >= 'A') and (Cand[1] <= 'Z')) or
    ((Cand[1] >= 'a') and (Cand[1] <= 'z'))) then
    Exit;
  for I := 2 to Colon - 1 do
    if not (((Cand[I] >= 'A') and (Cand[I] <= 'Z')) or
      ((Cand[I] >= 'a') and (Cand[I] <= 'z')) or
      ((Cand[I] >= '0') and (Cand[I] <= '9')) or
      (Cand[I] = '+') or (Cand[I] = '.') or (Cand[I] = '-')) then
      Exit;
  for I := Colon + 1 to Length(Cand) do
    if (Cand[I] = ' ') or (Cand[I] = '<') or
      (Cand[I] = '>') or (Ord(Cand[I]) < 32) then
      Exit;
  Result := True;
end;

function IsEmailAutolink(const Cand: string): Boolean;
var
  I, AtPos, DotCount: Integer;
begin
  Result := False;
  AtPos := Pos('@', Cand);
  if (AtPos <= 1) or (AtPos >= Length(Cand)) then
    Exit;
  if Pos('@', Copy(Cand, AtPos + 1, Length(Cand) - AtPos)) > 0 then
    Exit;
  DotCount := 0;
  for I := 1 to AtPos - 1 do
  begin
    if not (((Cand[I] >= 'A') and (Cand[I] <= 'Z')) or
      ((Cand[I] >= 'a') and (Cand[I] <= 'z')) or
      ((Cand[I] >= '0') and (Cand[I] <= '9')) or
      (Cand[I] in ['.', '!', '#', '$', '%', '&', '''', '*',
        '+', '/', '=', '?', '^', '_', '`', '{', '|', '}', '~', '-'])) then
      Exit;
  end;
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
  if Copy(S, P, 4) = '<!--' then
  begin
    I := Pos('-->', Copy(S, P + 4, Length(S) - P - 3));
    if I > 0 then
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
  if Copy(S, P, 3) = '<![' then
  begin
    I := Pos(']]>', Copy(S, P + 3, Length(S) - P - 2));
    if I > 0 then
      Exit(P + 3 + I + 1);
    Exit;
  end;
  OK := False;
  I := P + 1;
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
    Inc(I);
    while (I <= Length(S)) and
      (((S[I] >= 'A') and (S[I] <= 'Z')) or
       ((S[I] >= 'a') and (S[I] <= 'z')) or
       ((S[I] >= '0') and (S[I] <= '9')) or (S[I] = '-')) do
      Inc(I);
    OK := (I > Length(S)) or (S[I] = ' ') or (S[I] = #9) or
      (S[I] = '/') or (S[I] = '>') or (S[I] = #10);
  end;
  if not OK then
    Exit;
  if ScanTagEnd(S, P, EndPos) then
    Result := EndPos;
end;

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
  Buf := '';
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    if (S[I] = '\') and (I < N) and
      IsAsciiPunct(S[I + 1]) then
    begin
      Buf := Buf + S[I + 1];
      Inc(I, 2);
      Continue;
    end;
    if (S[I] = '\') and (I < N) and (S[I + 1] = #10) then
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
      Node.Kind := ikBreak;
      AppendInNode(Nodes, Node);
      Inc(I, 2);
      Continue;
    end;
    if S[I] = '`' then
    begin
      RunLen := CountRun(S, I, '`');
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
        Content := StringReplace(Content, #10, ' ', [rfReplaceAll]);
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
        Buf := Buf + StringOfChar('`', RunLen);
        Inc(I, RunLen);
        Continue;
      end;
    end;
    if S[I] = '<' then
    begin
      { autolink? }
      ClosePos := -1;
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
      Buf := Buf + '<';
      Inc(I);
      Continue;
    end;
    if S[I] = '&' then
    begin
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
    if ((S[I] = '!') and (I < N) and (S[I + 1] = '[')) or
      (S[I] = '[') then
    begin
      { try link/image }
      K := I;
      if S[K] = '!' then
        Inc(K);
      { K at '[' }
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
          if M > 0 then
            J := M + RunLen
          else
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
      P2 := 0;
      if ClosePos > 0 then
      begin
        LabelRaw := Copy(S, OpenPos + 1,
          ClosePos - OpenPos - 1);
        if (ClosePos < N) and (S[ClosePos + 1] = '(') then
        begin
          { inline destination/title }
          P2 := ClosePos + 2;
          while (P2 <= N) and IsSpaceByte(S[P2]) do
            Inc(P2);
          if (P2 <= N) and (S[P2] = '<') then
          begin
            DestStart := P2 + 1;
            J := DestStart;
            while (J <= N) and (S[J] <> '>') do
            begin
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
                if Depth = 0 then
                  Break;
                Dec(Depth);
                Inc(J);
              end
              else
                Inc(J);
            end;
            Dest := DecodeEscapesAndEntities(
              Copy(S, DestStart, J - DestStart));
            P2 := J;
            Found := True;
          end;
          if Found then
          begin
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
                if (P2 <= N) and (S[P2] = ')') then
                begin
                  Inc(P2);
                end
                else
                  Found := False;
              end
              else
                Found := False;
            end
            else
              Found := False;
          end;
        end
        else if (ClosePos < N) and (S[ClosePos + 1] = '[') then
        begin
          { full/collapsed reference }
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
          if LookupRef(DecodeEscapesAndEntities(LabelRaw),
            Dest, Title, HasTitle) then
          begin
            Found := True;
            P2 := ClosePos + 1;
          end;
        end;
      end;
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
        InnerHtml := ParseInlineText(LabelRaw, True);
        FillChar(Node, SizeOf(Node), 0);
        Node.Kind := ikRaw;
        if S[I] = '!' then
        begin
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
        I := P2;
        Continue;
      end;
      Buf := Buf + S[I];
      Inc(I);
      Continue;
    end;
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
      LeftFlank := (not NextSpace) and
        ((not NextPunct) or PrevSpace or PrevPunct);
      RightFlank := (not PrevSpace) and
        ((not PrevPunct) or NextSpace or NextPunct);
      FillChar(Node, SizeOf(Node), 0);
      Node.Kind := ikDelim;
      Node.DelimChar := S[I];
      Node.Count := RunLen;
      if S[I] = '*' then
      begin
        Node.CanOpen := LeftFlank;
        Node.CanClose := RightFlank;
      end
      else
      begin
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
      while (K < Length(Buf)) and
        (Buf[Length(Buf) - K] = ' ') do
        Inc(K);
      if K >= 2 then
      begin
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
        Buf := Buf + #10;
      Inc(I);
      Continue;
    end;
    Buf := Buf + S[I];
    Inc(I);
  end;
  if Buf <> '' then
  begin
    FillChar(Node, SizeOf(Node), 0);
    Node.Kind := ikText;
    Node.Text := Buf;
    AppendInNode(Nodes, Node);
  end;

  { emphasis processing (delimiter stack, simplified) }
  while True do
  begin
    Closer := -1;
    Opener := -1;
    UseN := 0;
    for J := 0 to High(Nodes) do
    begin
      if (Nodes[J].Kind <> ikDelim) or (not Nodes[J].CanClose) or
        (Nodes[J].Count <= 0) then
        Continue;
      { search backwards for opener }
      for K := J - 1 downto 0 do
      begin
        if (Nodes[K].Kind <> ikDelim) or
          (Nodes[K].DelimChar <> Nodes[J].DelimChar) or
          (not Nodes[K].CanOpen) or (Nodes[K].Count <= 0) then
          Continue;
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
    if (Nodes[Opener].Count >= 2) and (Nodes[Closer].Count >= 2) then
      UseN := 2
    else
      UseN := 1;
    { deactivate inner delimiters first (original indices) }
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
    InsertInNode(Nodes, Closer, Node);
    FillChar(Node, SizeOf(Node), 0);
    if UseN = 2 then
      Node.Kind := ikStrongOpen
    else
      Node.Kind := ikEmOpen;
    InsertInNode(Nodes, Opener + 1, Node);
    Nodes[Opener].Count := Nodes[Opener].Count - UseN;
    Nodes[Closer + 2].Count := Nodes[Closer + 2].Count - UseN;
  end;

  Result := '';
  for I := 0 to High(Nodes) do
    case Nodes[I].Kind of
      ikText: Result := Result + EscapeHtmlText(Nodes[I].Text);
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
