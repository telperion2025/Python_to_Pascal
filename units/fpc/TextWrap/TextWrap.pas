unit TextWrap;

{ TextWrap - Free Pascal port of Python's textwrap module (M11).

  Translated from CPython Lib/textwrap.py (3.12 branch), per the
  Python_to_Pascal doctrine: translate the source as closely as the
  language allows; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Public API mirrors CPython: the TextWrapper record (wrap/fill), the
  Wrap/Fill/Shorten convenience functions, and Dedent/Indent.  Python
  default arguments are split into explicit routines (WrapDefault,
  Wrap with width, TextWrapperInit + field assignment) so the portable
  core needs no default parameters for down-porting.

  v0.1 scope / documented adaptations:
    - The word-splitting regexes (_split's wordsep_re / wordsep_simple_re)
      are transliterated to hand-written ASCII scanners that reproduce
      the same chunks for ASCII input: whitespace runs, em-dashes
      between word characters, hyphenated-word breaks, and the
      sentence-ending pattern.  Unicode \w classes, non-breaking and
      other Unicode spaces are out of scope (ASCII only).  This is the
      single place where a direct regex translation does not map, so it
      is documented here and in NOTICE.md.
    - str.expandtabs column tracking resets at CR/LF as CPython does;
      tab sizes <= 0 remove tabs.
    - str.splitlines(True) in Indent supports the ASCII line boundaries
      CR, LF, CRLF, VT, FF and 0x1C..0x1E; Unicode separators are out of
      scope.
    - Python object state (`self`) becomes a record passed by value for
      the read-only wrap path; public setup is TextWrapperInit then field
      assignment (or TextWrapperInitFull).
    - ValueErrors become ETextWrapError at the same guard points.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - dynamic arrays (TStringArray) -> caller buffers + count
    - procedural-type Indent predicate -> explicit routine or error code }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ETextWrapError = class(EArgumentException);

  TStringArray = PyTypes.TStringArray;

  TTextWrapper = record
    Width: Integer;
    InitialIndent: string;
    SubsequentIndent: string;
    ExpandTabs: Boolean;
    ReplaceWhitespace: Boolean;
    FixSentenceEndings: Boolean;
    BreakLongWords: Boolean;
    DropWhitespace: Boolean;
    BreakOnHyphens: Boolean;
    TabSize: Integer;
    MaxLines: Integer;          { -1 means Python's None }
    Placeholder: string;
  end;

  TLinePredicate = function(const Line: string): Boolean;

{ ---- TextWrapper object ---- }
procedure TextWrapperInit(var W: TTextWrapper);
procedure TextWrapperInitFull(var W: TTextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: string;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: string);
function TextWrapperWrap(const W: TTextWrapper;
  const Text: string): TStringArray;
function TextWrapperFill(const W: TTextWrapper;
  const Text: string): string;

{ ---- Convenience interface ---- }
function Wrap(const Text: string; Width: Integer): TStringArray;
function WrapDefault(const Text: string): TStringArray;
function Fill(const Text: string; Width: Integer): string;
function FillDefault(const Text: string): string;
function Shorten(const Text: string; Width: Integer): string;
function ShortenPlaceholder(const Text: string; Width: Integer;
  const Placeholder: string): string;

{ ---- Loosely related functionality ---- }
function Dedent(const Text: string): string;
function Indent(const Text, Prefix: string): string;
function IndentIf(const Text, Prefix: string;
  Predicate: TLinePredicate): string;

implementation

{ ---- ASCII character classes used by the CPython regexes ---- }

function IsWsChar(C: Char): Boolean; inline;
begin
  Result := (C = ' ') or (C = #9) or (C = #10) or (C = #11) or
    (C = #12) or (C = #13);
end;

function IsDigitChar(C: Char): Boolean; inline;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsWordChar(C: Char): Boolean; inline;
begin
  Result := ((C >= 'a') and (C <= 'z')) or ((C >= 'A') and (C <= 'Z')) or
    ((C >= '0') and (C <= '9')) or (C = '_');
end;

{ [^\d\W] in CPython: a word character that is not a digit. }
function IsLetterChar(C: Char): Boolean; inline;
begin
  Result := IsWordChar(C) and not IsDigitChar(C);
end;

{ [\w!"'&.,?] in CPython. }
function IsWordPunctChar(C: Char): Boolean; inline;
begin
  Result := IsWordChar(C) or (C = '!') or (C = '"') or (C = #39) or
    (C = '&') or (C = '.') or (C = ',') or (C = '?');
end;

function ChAt(const S: string; I: Integer): Char; inline;
begin
  if (I >= 1) and (I <= Length(S)) then
    Result := S[I]
  else
    Result := #0;
end;

{ ---- Small dynamic-array helpers (Python list operations) ---- }

procedure AddChunk(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function PopChunk(var A: TStringArray): string;
begin
  Result := A[High(A)];
  SetLength(A, Length(A) - 1);
end;

function JoinStrings(const A: TStringArray; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function SumLengths(const A: TStringArray): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(A) do
    Inc(Result, Length(A[I]));
end;

{ ---- str helpers (ASCII whitespace semantics) ---- }

function StripText(const S: string): string;
var
  L, R: Integer;
begin
  L := 1;
  R := Length(S);
  while (L <= R) and IsWsChar(S[L]) do
    Inc(L);
  while (R >= L) and IsWsChar(S[R]) do
    Dec(R);
  Result := Copy(S, L, R - L + 1);
end;

function LStripText(const S: string): string;
var
  L: Integer;
begin
  L := 1;
  while (L <= Length(S)) and IsWsChar(S[L]) do
    Inc(L);
  Result := Copy(S, L, Length(S) - L + 1);
end;

function RStripText(const S: string): string;
var
  R: Integer;
begin
  R := Length(S);
  while (R >= 1) and IsWsChar(S[R]) do
    Dec(R);
  Result := Copy(S, 1, R);
end;

{ str.expandtabs: tab stops every TabSize columns; CR/LF reset the
  column; TabSize <= 0 removes tabs. }
function ExpandTabsText(const S: string; TabSize: Integer): string;
var
  I, Col, N: Integer;
  C: Char;
begin
  Result := '';
  Col := 0;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C = #10) or (C = #13) then
    begin
      Result := Result + C;
      Col := 0;
    end
    else if C = #9 then
    begin
      if TabSize > 0 then
        N := TabSize - (Col mod TabSize)
      else
        N := 0;
      while N > 0 do
      begin
        Result := Result + ' ';
        Inc(Col);
        Dec(N);
      end;
    end
    else
    begin
      Result := Result + C;
      Inc(Col);
    end;
  end;
end;

{ str.splitlines(True) for the ASCII line boundaries. }
function SplitLinesKeepEnds(const S: string): TStringArray;
var
  I, Start: Integer;
  C: Char;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    C := S[I];
    if C = #13 then
    begin
      if (I < Length(S)) and (S[I + 1] = #10) then
      begin
        AddChunk(Result, Copy(S, Start, I - Start + 2));
        I := I + 2;
        Start := I;
      end
      else
      begin
        AddChunk(Result, Copy(S, Start, I - Start + 1));
        I := I + 1;
        Start := I;
      end;
    end
    else if (C = #10) or (C = #11) or (C = #12) or
      (C = #28) or (C = #29) or (C = #30) then
    begin
      AddChunk(Result, Copy(S, Start, I - Start + 1));
      I := I + 1;
      Start := I;
    end
    else
      Inc(I);
  end;
  if Start <= Length(S) then
    AddChunk(Result, Copy(S, Start, Length(S) - Start + 1));
end;

{ ---- _munge_whitespace ---- }

function MungeWhitespace(const Text: string; const W: TTextWrapper): string;
var
  I: Integer;
begin
  Result := Text;
  if W.ExpandTabs then
    Result := ExpandTabsText(Result, W.TabSize);
  if W.ReplaceWhitespace then
    for I := 1 to Length(Result) do
      if IsWsChar(Result[I]) then
        Result[I] := ' ';
end;

{ ---- _split (wordsep_re transliteration) ---- }

function DashRunLen(const S: string; I: Integer): Integer;
var
  K: Integer;
begin
  K := I;
  while (K <= Length(S)) and (S[K] = '-') do
    Inc(K);
  Result := K - I;
end;

{ Tail lookahead of the hyphenated-word alternative:
    (?= [letter] -? [letter] ) starting at position J. }
function HyphenLookahead(const S: string; J: Integer): Boolean;
begin
  Result := False;
  if not IsLetterChar(ChAt(S, J)) then
    Exit;
  if IsLetterChar(ChAt(S, J + 1)) then
    Result := True
  else if (ChAt(S, J + 1) = '-') and IsLetterChar(ChAt(S, J + 2)) then
    Result := True;
end;

{ wordsep_re: whitespace | em-dash between words | word, possibly
  hyphenated.  Produces the same capture chunks as CPython for ASCII. }
function SplitHyphens(const S: string): TStringArray;
var
  I, J, N, Run: Integer;
  Matched: Boolean;
begin
  Result := nil;
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    if IsWsChar(S[I]) then
    begin
      J := I;
      while (J <= N) and IsWsChar(S[J]) do
        Inc(J);
      AddChunk(Result, Copy(S, I, J - I));
      I := J;
      Continue;
    end;

    { em-dash alternative: (?<=[\w!"'&.,?]) 2+ hyphens (?=\w) }
    if (S[I] = '-') and (I > 1) and IsWordPunctChar(S[I - 1]) then
    begin
      Run := DashRunLen(S, I);
      if (Run >= 2) and IsWordChar(ChAt(S, I + Run)) then
      begin
        AddChunk(Result, Copy(S, I, Run));
        I := I + Run;
        Continue;
      end;
    end;

    { word alternative: non-greedy word then one of three tails }
    J := I + 1;
    Matched := False;
    while J <= N + 1 do
    begin
      { tail A: hyphenated word break }
      if (J <= N) and (S[J] = '-') then
      begin
        { lookbehind: two letters then a hyphen }
        if (J >= 3) and IsLetterChar(S[J - 2]) and
          IsLetterChar(S[J - 1]) and HyphenLookahead(S, J + 1) then
          Matched := True
        { (?<=[letter]-[letter]-) }
        else if (J >= 4) and IsLetterChar(S[J - 3]) and
          (S[J - 2] = '-') and IsLetterChar(S[J - 1]) and
          HyphenLookahead(S, J + 1) then
          Matched := True;
        if Matched then
        begin
          AddChunk(Result, Copy(S, I, J - I + 1));
          I := J + 1;
          Break;
        end;
      end;

      { tail B: end of word (?=[ws]|\Z) }
      if (J > N) or IsWsChar(S[J]) then
      begin
        AddChunk(Result, Copy(S, I, J - I));
        I := J;
        Break;
      end;

      { tail C: em-dash follows (?<=[word_punct])(?=2+ hyphens \w) }
      if (J > I) and IsWordPunctChar(S[J - 1]) then
      begin
        Run := DashRunLen(S, J);
        if (Run >= 2) and IsWordChar(ChAt(S, J + Run)) then
        begin
          AddChunk(Result, Copy(S, I, J - I));
          I := J;
          Break;
        end;
      end;

      Inc(J);
    end;
  end;
end;

{ wordsep_simple_re: split on runs of recognized whitespace. }
function SplitSimple(const S: string): TStringArray;
var
  I, J, N: Integer;
begin
  Result := nil;
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    J := I;
    if IsWsChar(S[I]) then
    begin
      while (J <= N) and IsWsChar(S[J]) do
        Inc(J);
    end
    else
    begin
      while (J <= N) and not IsWsChar(S[J]) do
        Inc(J);
    end;
    AddChunk(Result, Copy(S, I, J - I));
    I := J;
  end;
end;

function SplitText(const S: string; const W: TTextWrapper): TStringArray;
begin
  if W.BreakOnHyphens then
    Result := SplitHyphens(S)
  else
    Result := SplitSimple(S);
end;

{ ---- _fix_sentence_endings ---- }

{ sentence_end_re.search(chunk): [a-z][.!?]["']?\Z }
function EndsSentence(const Chunk: string): Boolean;
var
  L: Integer;
begin
  Result := False;
  L := Length(Chunk);
  if L < 2 then
    Exit;
  if (Chunk[L] = '"') or (Chunk[L] = #39) then
    Dec(L);
  if L < 2 then
    Exit;
  if (Chunk[L] = '.') or (Chunk[L] = '!') or (Chunk[L] = '?') then
    Result := (Chunk[L - 1] >= 'a') and (Chunk[L - 1] <= 'z');
end;

procedure FixSentenceEndings(var Chunks: TStringArray);
var
  I: Integer;
begin
  I := 0;
  while I < Length(Chunks) - 1 do
  begin
    if (Chunks[I + 1] = ' ') and EndsSentence(Chunks[I]) then
    begin
      Chunks[I + 1] := '  ';
      I := I + 2;
    end
    else
      Inc(I);
  end;
end;

{ ---- _handle_long_word ---- }

{ Index of the last '-' in S[1..Stop], or 0.  Mirrors rfind('-',0,Stop). }
function LastHyphenInPrefix(const S: string; Stop: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  if Stop > Length(S) then
    Stop := Length(S);
  for I := Stop downto 1 do
    if S[I] = '-' then
      Exit(I);
end;

procedure HandleLongWord(var Chunks: TStringArray; var CurLine: TStringArray;
  CurLen, Width: Integer; const W: TTextWrapper);
var
  SpaceLeft, EndPos, HyphenPos, K: Integer;
  Chunk: string;
  HasNonHyphen: Boolean;
begin
  if Width < 1 then
    SpaceLeft := 1
  else
    SpaceLeft := Width - CurLen;

  if W.BreakLongWords then
  begin
    EndPos := SpaceLeft;
    Chunk := Chunks[High(Chunks)];
    if W.BreakOnHyphens and (Length(Chunk) > SpaceLeft) then
    begin
      HyphenPos := LastHyphenInPrefix(Chunk, SpaceLeft);
      if HyphenPos > 1 then
      begin
        HasNonHyphen := False;
        for K := 1 to HyphenPos - 1 do
          if Chunk[K] <> '-' then
          begin
            HasNonHyphen := True;
            Break;
          end;
        if HasNonHyphen then
          EndPos := HyphenPos;
      end;
    end;
    AddChunk(CurLine, Copy(Chunk, 1, EndPos));
    Chunks[High(Chunks)] := Copy(Chunk, EndPos + 1,
      Length(Chunk) - EndPos);
  end
  else if Length(CurLine) = 0 then
    AddChunk(CurLine, PopChunk(Chunks));
end;

{ ---- _wrap_chunks ---- }

function WrapChunks(const W: TTextWrapper;
  var Chunks: TStringArray): TStringArray;
var
  Lines, CurLine: TStringArray;
  CurLen, LineWidth, I: Integer;
  Indent, Chunk, PrevLine: string;
  Found: Boolean;
begin    { raise sites marked }
  Result := nil;
  Lines := nil;
  if W.Width <= 0 then
    raise ETextWrapError.Create('invalid width (must be > 0)');
  if W.MaxLines >= 0 then
  begin
    if W.MaxLines > 1 then
      Indent := W.SubsequentIndent
    else
      Indent := W.InitialIndent;
    if Length(Indent) + Length(LStripText(W.Placeholder)) > W.Width then
      raise ETextWrapError.Create('placeholder too large for max width');
  end;

  { Arrange in reverse order so items can be popped from the end. }
  for I := 0 to (Length(Chunks) div 2) - 1 do
  begin
    Chunk := Chunks[I];
    Chunks[I] := Chunks[High(Chunks) - I];
    Chunks[High(Chunks) - I] := Chunk;
  end;

  while Length(Chunks) > 0 do
  begin
    CurLine := nil;
    CurLen := 0;

    if Length(Lines) > 0 then
      Indent := W.SubsequentIndent
    else
      Indent := W.InitialIndent;

    LineWidth := W.Width - Length(Indent);

    { First chunk on line is whitespace: drop it unless this is the
      very beginning of the text. }
    if W.DropWhitespace and (StripText(Chunks[High(Chunks)]) = '') and
      (Length(Lines) > 0) then
      SetLength(Chunks, Length(Chunks) - 1);

    while Length(Chunks) > 0 do
    begin
      Chunk := Chunks[High(Chunks)];
      if CurLen + Length(Chunk) <= LineWidth then
      begin
        AddChunk(CurLine, PopChunk(Chunks));
        Inc(CurLen, Length(Chunk));
      end
      else
        Break;
    end;

    { The line is full and the next chunk is too big for any line. }
    if (Length(Chunks) > 0) and (Length(Chunks[High(Chunks)]) > LineWidth) then
    begin
      HandleLongWord(Chunks, CurLine, CurLen, LineWidth, W);
      CurLen := SumLengths(CurLine);
    end;

    { Drop a trailing whitespace chunk. }
    if W.DropWhitespace and (Length(CurLine) > 0) and
      (StripText(CurLine[High(CurLine)]) = '') then
    begin
      Dec(CurLen, Length(CurLine[High(CurLine)]));
      SetLength(CurLine, Length(CurLine) - 1);
    end;

    if Length(CurLine) > 0 then
    begin
      if (W.MaxLines < 0) or
        (Length(Lines) + 1 < W.MaxLines) or
        (((Length(Chunks) = 0) or
          (W.DropWhitespace and (Length(Chunks) = 1) and
           (StripText(Chunks[0]) = ''))) and (CurLen <= LineWidth)) then
        AddChunk(Lines, Indent + JoinStrings(CurLine, ''))
      else
      begin
        Found := False;
        while Length(CurLine) > 0 do
        begin
          if (StripText(CurLine[High(CurLine)]) <> '') and
            (CurLen + Length(W.Placeholder) <= LineWidth) then
          begin
            AddChunk(CurLine, W.Placeholder);
            AddChunk(Lines, Indent + JoinStrings(CurLine, ''));
            Found := True;
            Break;
          end;
          Dec(CurLen, Length(CurLine[High(CurLine)]));
          SetLength(CurLine, Length(CurLine) - 1);
        end;
        if not Found then
        begin
          if Length(Lines) > 0 then
          begin
            PrevLine := RStripText(Lines[High(Lines)]);
            if Length(PrevLine) + Length(W.Placeholder) <= W.Width then
            begin
              Lines[High(Lines)] := PrevLine + W.Placeholder;
              Found := True;
            end;
          end;
          if not Found then
            AddChunk(Lines, Indent + LStripText(W.Placeholder));
        end;
        Break;
      end;
    end;
  end;

  Result := Lines;
end;

{ ---- TextWrapper public methods ---- }

procedure TextWrapperInit(var W: TTextWrapper);
begin
  W.Width := 70;
  W.InitialIndent := '';
  W.SubsequentIndent := '';
  W.ExpandTabs := True;
  W.ReplaceWhitespace := True;
  W.FixSentenceEndings := False;
  W.BreakLongWords := True;
  W.DropWhitespace := True;
  W.BreakOnHyphens := True;
  W.TabSize := 8;
  W.MaxLines := -1;
  W.Placeholder := ' [...]';
end;

procedure TextWrapperInitFull(var W: TTextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: string;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: string);
begin
  W.Width := Width;
  W.InitialIndent := InitialIndent;
  W.SubsequentIndent := SubsequentIndent;
  W.ExpandTabs := ExpandTabs;
  W.ReplaceWhitespace := ReplaceWhitespace;
  W.FixSentenceEndings := FixSentenceEndings;
  W.BreakLongWords := BreakLongWords;
  W.DropWhitespace := DropWhitespace;
  W.BreakOnHyphens := BreakOnHyphens;
  W.TabSize := TabSize;
  W.MaxLines := MaxLines;
  W.Placeholder := Placeholder;
end;

function TextWrapperWrap(const W: TTextWrapper;
  const Text: string): TStringArray;
var
  Chunks: TStringArray;
begin
  Chunks := SplitText(MungeWhitespace(Text, W), W);
  if W.FixSentenceEndings then
    FixSentenceEndings(Chunks);
  Result := WrapChunks(W, Chunks);
end;

function TextWrapperFill(const W: TTextWrapper;
  const Text: string): string;
begin
  Result := JoinStrings(TextWrapperWrap(W, Text), #10);
end;

{ ---- Convenience interface ---- }

function Wrap(const Text: string; Width: Integer): TStringArray;
var
  W: TTextWrapper;
begin
  TextWrapperInit(W);
  W.Width := Width;
  Result := TextWrapperWrap(W, Text);
end;

function WrapDefault(const Text: string): TStringArray;
begin
  Result := Wrap(Text, 70);
end;

function Fill(const Text: string; Width: Integer): string;
var
  W: TTextWrapper;
begin
  TextWrapperInit(W);
  W.Width := Width;
  Result := TextWrapperFill(W, Text);
end;

function FillDefault(const Text: string): string;
begin
  Result := Fill(Text, 70);
end;

{ ' '.join(text.strip().split()) }
function CollapseWhitespace(const Text: string): string;
var
  S: string;
  I, J: Integer;
  First: Boolean;
begin
  S := StripText(Text);
  Result := '';
  First := True;
  I := 1;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and IsWsChar(S[I]) do
      Inc(I);
    if I > Length(S) then
      Break;
    J := I;
    while (J <= Length(S)) and not IsWsChar(S[J]) do
      Inc(J);
    if not First then
      Result := Result + ' ';
    Result := Result + Copy(S, I, J - I);
    First := False;
    I := J;
  end;
end;

function ShortenPlaceholder(const Text: string; Width: Integer;
  const Placeholder: string): string;
var
  W: TTextWrapper;
begin
  TextWrapperInit(W);
  W.Width := Width;
  W.MaxLines := 1;
  W.Placeholder := Placeholder;
  Result := TextWrapperFill(W, CollapseWhitespace(Text));
end;

function Shorten(const Text: string; Width: Integer): string;
begin
  Result := ShortenPlaceholder(Text, Width, ' [...]');
end;

{ ---- dedent ---- }

function MinInt(A, B: Integer): Integer; inline;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

{ Split on LF only: dedent's multiline regexes treat only \n as a line
  boundary (as CPython does). }
function SplitOnLF(const S: string): TStringArray;
var
  I, P: Integer;
begin
  Result := nil;
  I := 1;
  while True do
  begin
    if I > Length(S) then
    begin
      AddChunk(Result, '');
      Break;
    end;
    P := Pos(#10, S, I);
    if P = 0 then
    begin
      AddChunk(Result, Copy(S, I, Length(S) - I + 1));
      Break;
    end;
    AddChunk(Result, Copy(S, I, P - I));
    I := P + 1;
  end;
end;

function JoinOnLF(const A: TStringArray): string;
begin
  Result := JoinStrings(A, #10);
end;

{ Is a line entirely spaces/tabs? (^[ \t]+$ with MULTILINE.) }
function IsBlankSpaceLine(const Line: string): Boolean;
var
  I: Integer;
begin
  Result := Length(Line) > 0;
  if not Result then
    Exit;
  for I := 1 to Length(Line) do
    if (Line[I] <> ' ') and (Line[I] <> #9) then
    begin
      Result := False;
      Exit;
    end;
end;

{ Leading [ \t]* of a line whose first non-space/tab char exists. }
function LeadingIndent(const Line: string; out HasContent: Boolean;
  out Indent: string): Boolean;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Line)) and ((Line[I] = ' ') or (Line[I] = #9)) do
    Inc(I);
  HasContent := I <= Length(Line);
  Indent := Copy(Line, 1, I - 1);
  Result := HasContent;
end;

function StartsWithText(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function Dedent(const Text: string): string;
var
  Lines: TStringArray;
  I, K: Integer;
  Margin, ThisIndent: string;
  HasContent, HasMargin: Boolean;
begin
  { Step 1: _whitespace_only_re.sub('', text) normalizes blank lines. }
  Lines := SplitOnLF(Text);
  for I := 0 to High(Lines) do
    if IsBlankSpaceLine(Lines[I]) then
      Lines[I] := '';

  { Step 2: collect leading indents of non-blank lines. }
  Margin := '';
  HasMargin := False;
  for I := 0 to High(Lines) do
  begin
    LeadingIndent(Lines[I], HasContent, ThisIndent);
    if not HasContent then
      Continue;
    if not HasMargin then
    begin
      Margin := ThisIndent;
      HasMargin := True;
    end
    else if StartsWithText(ThisIndent, Margin) then
      { current line deeper: previous margin stays }
    else if StartsWithText(Margin, ThisIndent) then
      Margin := ThisIndent
    else
    begin
      for K := 1 to MinInt(Length(Margin), Length(ThisIndent)) do
        if Margin[K] <> ThisIndent[K] then
        begin
          Margin := Copy(Margin, 1, K - 1);
          Break;
        end;
    end;
  end;

  { Step 3: re.sub(r'(?m)^' + margin, '', text) }
  if Margin <> '' then
    for I := 0 to High(Lines) do
      if StartsWithText(Lines[I], Margin) then
        Lines[I] := Copy(Lines[I], Length(Margin) + 1,
          Length(Lines[I]) - Length(Margin));

  Result := JoinOnLF(Lines);
end;

{ ---- indent ---- }

function DefaultLinePredicate(const Line: string): Boolean;
begin
  Result := StripText(Line) <> '';
end;

function IndentIf(const Text, Prefix: string;
  Predicate: TLinePredicate): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Result := '';
  Lines := SplitLinesKeepEnds(Text);
  for I := 0 to High(Lines) do
    if Predicate(Lines[I]) then
      Result := Result + Prefix + Lines[I]
    else
      Result := Result + Lines[I];
end;

function Indent(const Text, Prefix: string): string;
begin
  Result := IndentIf(Text, Prefix, @DefaultLinePredicate);
end;

end.
