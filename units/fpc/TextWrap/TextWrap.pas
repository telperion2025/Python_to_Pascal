unit TextWrap;

{ TextWrap - Free Pascal port of Python's textwrap module.

  Translated from CPython Lib/textwrap.py (3.12 branch tip, matching
  CPython 3.12.13), per the Python_to_Pascal doctrine: translate the
  source as closely as the language allows; documented behaviour
  fills gaps. See NOTICE.md for attribution and the change summary
  (PSF-2.0; full license text in LICENSE-PSF.txt).

  Public API mirrors CPython: the TextWrapper record (wrap/fill), the
  Wrap/Fill/Shorten convenience functions, and Dedent/Indent. Python
  default arguments are split into explicit routines (WrapDefault,
  Wrap with width, TextWrapperInit + field assignment).

  Text is UTF-8; like Python, the module works on code points: every
  length, width, slice and column is counted in code points, and the
  text is decoded once at entry and encoded again on the way out.

  Documented adaptations:
    - wordsep_re, wordsep_simple_re and sentence_end_re are matched
      by a hand-written matcher that follows the regular expressions
      step by step (alternatives in order, the lazy word quantifier,
      the look-behinds and look-aheads), and re.split's way of
      collecting pieces. Their character classes are re's: \w (word)
      and \d (decimal digit) come from Unicode 15.0.0 range tables
      generated from CPython 3.12.13 (textwrap_ucd.inc,
      src/textwrap_ucd.py); textwrap's own whitespace class is the
      ASCII set '\t\n\x0b\x0c\r ', as in CPython.
    - str.strip/lstrip/rstrip/split()/isspace use Python's Unicode
      whitespace (same tables); str.splitlines in Indent uses
      Python's line boundaries (LF, CR, CRLF, VT, FF, FS, GS, RS,
      NEL, LS, PS); str.expandtabs resets its column at CR/LF and
      tab sizes <= 0 remove tabs.
    - Python object state (`self`) becomes a record; public setup is
      TextWrapperInit then field assignment (or TextWrapperInitFull).
      max_lines None is TextWrapNoMaxLines (-1); a negative max_lines
      other than None behaves like 0 in CPython, so pass 0.
    - break_on_hyphens is tested with `is True` in CPython; a Pascal
      Boolean has no other true values.
    - The Indent predicate is a function pointer (nil = None, which
      prefixes lines that are not all whitespace).
    - ValueErrors become ETextWrapError at the same guard points,
      with CPython's messages. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

const
  TextWrapNoMaxLines = -1;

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
    MaxLines: Integer;          { TextWrapNoMaxLines means Python's None }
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
{ _split_chunks: the chunks wrap() works on (exposed for tests) }
function TextWrapperSplitChunks(const W: TTextWrapper;
  const Text: string): TStringArray;

{ ---- Convenience interface ---- }
function Wrap(const Text: string; Width: Integer): TStringArray;
function WrapDefault(const Text: string): TStringArray;
function Fill(const Text: string; Width: Integer): string;
function FillDefault(const Text: string): string;
function Shorten(const Text: string; Width: Integer): string;
function ShortenPlaceholder(const Text: string; Width: Integer;
  const Placeholder: string): string;
{ shorten(text, width, **kwargs): the wrapper's other settings apply;
  max_lines is forced to 1. }
function ShortenWith(const W: TTextWrapper; const Text: string): string;

{ ---- Loosely related functionality ---- }
function Dedent(const Text: string): string;
function Indent(const Text, Prefix: string): string;
function IndentIf(const Text, Prefix: string;
  Predicate: TLinePredicate): string;

implementation

{$I textwrap_ucd.inc}

type
  TCP = array of LongWord;   { a str: one element per code point }
  TCPList = array of TCP;

{ widths count characters, so the text is an array of code points }
{ ---- code points ------------------------------------------------------ }

{ a byte that is no valid UTF-8 stands for itself }
function Decode(const S: string): TCP;
var
  I, N, K, Len: Integer;
  B: Byte;
  CP: LongWord;
begin
  Result := nil;
  SetLength(Result, Length(S));
  Len := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      N := 1;
      CP := B;
    end
    else if (B and $E0) = $C0 then
    begin
      N := 2;
      CP := B and $1F;
    end
    else if (B and $F0) = $E0 then
    begin
      N := 3;
      CP := B and $0F;
    end
    else if (B and $F8) = $F0 then
    begin
      N := 4;
      CP := B and $07;
    end
    else
    begin
      N := 1;
      CP := B;
    end;
    { a sequence that is cut off }
    if I + N - 1 > Length(S) then
    begin
      N := 1;
      CP := B;
    end
    else
      for K := I + 1 to I + N - 1 do
        CP := (CP shl 6) or (Ord(S[K]) and $3F);
    Result[Len] := CP;
    Inc(Len);
    Inc(I, N);
  end;
  SetLength(Result, Len);
end;

{ the way back to UTF-8 }
function Encode(const C: TCP): string;
var
  I: Integer;
  CP: LongWord;
begin
  Result := '';
  for I := 0 to High(C) do
  begin
    CP := C[I];
    if CP < $80 then
      Result := Result + Chr(CP)
    else if CP < $800 then
      Result := Result + Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
    else if CP < $10000 then
      Result := Result + Chr($E0 or (CP shr 12)) +
        Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F))
    else
      Result := Result + Chr($F0 or (CP shr 18)) +
        Chr($80 or ((CP shr 12) and $3F)) +
        Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
  end;
end;

function MinInt(A, B: Integer): Integer;
begin
  if A < B then Result := A else Result := B;
end;

function MaxInt2(A, B: Integer): Integer;
begin
  if A > B then Result := A else Result := B;
end;

type
  PLongWordArr = ^LongWord;

{ a binary search in a table of first and last code points }
function InRanges(CP: LongWord; R: PLongWordArr; Count: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  { R points at the flattened [Count, 2] table }
  Lo := 0;
  Hi := Count - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < R[2 * Mid] then
      Hi := Mid - 1
    else if CP > R[2 * Mid + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

{ re \w }
function IsWord(CP: LongWord): Boolean;
begin
  Result := InRanges(CP, @UcdWordRanges[0, 0], UcdWordRangeCount);
end;

{ re \d }
function IsDigit(CP: LongWord): Boolean;
begin
  Result := InRanges(CP, @UcdDigitRanges[0, 0], UcdDigitRangeCount);
end;

{ str.isspace() for one character }
function IsSpace(CP: LongWord): Boolean;
begin
  Result := InRanges(CP, @UcdSpaceRanges[0, 0], UcdSpaceRangeCount);
end;

{ textwrap's whitespace class: '\t\n\x0b\x0c\r ' }
function IsWs(CP: LongWord): Boolean;
begin
  Result := (CP = 32) or ((CP >= 9) and (CP <= 13));
end;

{ word_punct = [\w!"\'&.,?] }
function IsWordPunct(CP: LongWord): Boolean;
begin
  Result := IsWord(CP) or (CP = Ord('!')) or (CP = Ord('"')) or
    (CP = Ord('''')) or (CP = Ord('&')) or (CP = Ord('.')) or
    (CP = Ord(',')) or (CP = Ord('?'));
end;

{ letter = [^\d\W] }
function IsLetter(CP: LongWord): Boolean;
begin
  Result := IsWord(CP) and not IsDigit(CP);
end;

{ C[Lo:Hi] of Python; positions outside are allowed }
function Slice(const C: TCP; Lo, Hi: Integer): TCP;
begin
  if Lo < 0 then
    Lo := 0;
  if Hi > Length(C) then
    Hi := Length(C);
  if Hi <= Lo then
    Exit(nil);
  Result := Copy(C, Lo, Hi - Lo);
end;

function Concat2(const A, B: TCP): TCP;
begin
  Result := Concat(A, B);
end;

{ all pieces in one }
function JoinCP(const L: TCPList): TCP;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(L) do
    Result := Concat(Result, L[I]);
end;

{ equal character by character }
function SameCP(const A, B: TCP): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if A[I] <> B[I] then
        Exit(False);
end;

{ str.strip() == '' }
function AllSpace(const C: TCP): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(C) do
    if not IsSpace(C[I]) then
      Exit(False);
  Result := True;
end;

{ strip(), lstrip() or rstrip() }
function StripCP(const C: TCP; Left, Right: Boolean): TCP;
var
  Lo, Hi: Integer;
begin
  Lo := 0;
  Hi := Length(C);
  if Left then
    while (Lo < Hi) and IsSpace(C[Lo]) do
      Inc(Lo);
  if Right then
    while (Hi > Lo) and IsSpace(C[Hi - 1]) do
      Dec(Hi);
  Result := Slice(C, Lo, Hi);
end;

{ ---- TextWrapper ------------------------------------------------------- }

{ the defaults of textwrap.TextWrapper }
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
  W.MaxLines := TextWrapNoMaxLines;
  W.Placeholder := ' [...]';
end;

{ all options in one call }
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

{ str.expandtabs(tabsize) }
{ the column counts from the last line end }
function ExpandTabsCP(const C: TCP; TabSize: Integer): TCP;
var
  I, Col, Incr, N, K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(C));
  N := 0;
  Col := 0;
  for I := 0 to High(C) do
    if C[I] = 9 then
    begin
      { a tab size of 0 removes the tabs }
      if TabSize > 0 then
      begin
        Incr := TabSize - (Col mod TabSize);
        { make room for the blanks and the rest of the text }
        if N + Incr > Length(Result) then
          SetLength(Result, N + Incr + Length(C) - I);
        for K := 1 to Incr do
        begin
          Result[N] := 32;
          Inc(N);
        end;
        Inc(Col, Incr);
      end;
    end
    else
    begin
      if N >= Length(Result) then
        SetLength(Result, N + Length(C) - I);
      Result[N] := C[I];
      Inc(N);
      if (C[I] = 10) or (C[I] = 13) then
        Col := 0
      else
        Inc(Col);
    end;
  SetLength(Result, N);
end;

{ tabs become blanks first, then all other white space does }
{ _munge_whitespace }
function MungeWhitespace(const W: TTextWrapper; const Text: TCP): TCP;
var
  I: Integer;
begin
  Result := Text;
  if W.ExpandTabs then
    Result := ExpandTabsCP(Result, W.TabSize);
  if W.ReplaceWhitespace then
  begin
    { a copy, or the caller's text would change }
    Result := Copy(Result);
    for I := 0 to High(Result) do
      if IsWs(Result[I]) then
        Result[I] := 32;
  end;
end;

{ One wordsep_re match at P (re tries the alternatives in order);
  returns the end of the match, or -1. }
function MatchWordSep(const T: TCP; P: Integer): Integer;
var
  N, Q, R: Integer;

  { so that tests past the ends need no extra check }
  function At(I: Integer): LongWord;
  begin
    if (I >= 0) and (I < N) then
      Result := T[I]
    else
      Result := $FFFFFFFF;  { no character }
  end;

  function Has(I: Integer): Boolean;
  begin
    Result := (I >= 0) and (I < N);
  end;

  function IsLt(I: Integer): Boolean;
  begin
    Result := Has(I) and IsLetter(T[I]);
  end;

  { --+\w at I: the end of the dashes, or -1 }
  function DashesThenWord(I: Integer): Integer;
  var
    J: Integer;
  begin
    J := I;
    while Has(J) and (T[J] = Ord('-')) do
      Inc(J);
    { greedy --+ then \w; backing off leaves a '-' next, never \w }
    if (J - I >= 2) and Has(J) and IsWord(T[J]) then
      Result := J
    else
      Result := -1;
  end;

begin
  N := Length(T);
  { any whitespace: ws+ }
  if IsWs(At(P)) then
  begin
    Q := P;
    while Has(Q) and IsWs(T[Q]) do
      Inc(Q);
    Exit(Q);
  end;
  { em-dash between words: (?<=wp) --+ (?=\w) }
  if Has(P - 1) and IsWordPunct(T[P - 1]) then
  begin
    R := DashesThenWord(P);
    if R >= 0 then
      Exit(R);
  end;
  { word, possibly hyphenated: nws+? followed by one of three }
  Q := P;
  while Has(Q) and not IsWs(T[Q]) do
  begin
    Inc(Q);  { nws+? has taken T[P..Q-1] }
    { hyphenated word:
      -(?: (?<=lt lt-) | (?<=lt-lt-)) (?= lt -? lt) }
    if Has(Q) and (T[Q] = Ord('-')) and
      ((IsLt(Q - 2) and IsLt(Q - 1)) or
       (IsLt(Q - 3) and (At(Q - 2) = Ord('-')) and IsLt(Q - 1))) and
      IsLt(Q + 1) and
      (((At(Q + 2) = Ord('-')) and IsLt(Q + 3)) or IsLt(Q + 2)) then
      Exit(Q + 1);
    { end of word: (?=ws|\Z) }
    if (Q = N) or IsWs(T[Q]) then
      Exit(Q);
    { em-dash: (?<=wp) (?=--+\w) }
    if IsWordPunct(T[Q - 1]) and (DashesThenWord(Q) >= 0) then
      Exit(Q);
  end;
  Result := -1;
end;

{ re.split with one capturing group, then [c for c in chunks if c] }
{ cuts the text into words, hyphenated parts and white space }
function SplitWordSep(const T: TCP; Simple: Boolean): TCPList;
var
  P, Start, E, N: Integer;

  procedure Add(const C: TCP);
  begin
    if Length(C) > 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := C;
    end;
  end;

begin
  Result := nil;
  N := Length(T);
  Start := 0;
  P := 0;
  while P < N do
  begin
    if Simple then
    begin
      { (ws+) }
      if IsWs(T[P]) then
      begin
        E := P;
        while (E < N) and IsWs(T[E]) do
          Inc(E);
      end
      else
        E := -1;
    end
    else
      { a match at P, or go on to the next character }
      E := MatchWordSep(T, P);
    if E > P then
    begin
      { the text before the match, then the match itself }
      Add(Slice(T, Start, P));
      Add(Slice(T, P, E));
      Start := E;
      P := E;
    end
    else
      Inc(P);
  end;
  Add(Slice(T, Start, N));
end;

{ _split }
function SplitCP(const W: TTextWrapper; const Text: TCP): TCPList;
begin
  Result := SplitWordSep(Text, not W.BreakOnHyphens);
end;

{ sentence_end_re.search: [a-z][\.\!\?][\"\']?\Z }
function SentenceEnd(const C: TCP): Boolean;
var
  N: Integer;

  function EndsAt(E: Integer): Boolean;
  begin
    { [a-z][.!?] ending at E (exclusive) }
    Result := (E >= 2) and (C[E - 2] >= Ord('a')) and (C[E - 2] <= Ord('z')) and
      ((C[E - 1] = Ord('.')) or (C[E - 1] = Ord('!')) or (C[E - 1] = Ord('?')));
  end;

begin
  N := Length(C);
  Result := EndsAt(N) or
    ((N >= 1) and ((C[N - 1] = Ord('"')) or (C[N - 1] = Ord(''''))) and
     EndsAt(N - 1));
end;

{ _fix_sentence_endings }
{ two blanks after a sentence, where there is one now }
procedure FixSentenceEndings(var Chunks: TCPList);
var
  I: Integer;
begin
  I := 0;
  while I < Length(Chunks) - 1 do
    if (Length(Chunks[I + 1]) = 1) and (Chunks[I + 1][0] = 32) and
      SentenceEnd(Chunks[I]) then
    begin
      SetLength(Chunks[I + 1], 2);
      Chunks[I + 1][0] := 32;
      Chunks[I + 1][1] := 32;
      Inc(I, 2);
    end
    else
      Inc(I);
end;

{ _handle_long_word; ReversedChunks's last element is chunks[-1] }
{ for a word that is longer than a whole line }
procedure HandleLongWord(const W: TTextWrapper; var ReversedChunks: TCPList;
  var CurLine: TCPList; CurLen, Width: Integer);
var
  SpaceLeft, EndPos, Hyphen, I: Integer;
  Chunk: TCP;
  AnyNonDash: Boolean;
begin
  { Figure out when indent is larger than the specified width, and
    make sure at least one character is stripped off on every pass }
  if Width < 1 then
    SpaceLeft := 1
  else
    SpaceLeft := Width - CurLen;

  { If we're allowed to break long words, then do so: put as much of
    the next chunk onto the current line as will fit. }
  if W.BreakLongWords then
  begin
    EndPos := SpaceLeft;
    Chunk := ReversedChunks[High(ReversedChunks)];
    if W.BreakOnHyphens and (Length(Chunk) > SpaceLeft) then
    begin
      { break after last hyphen, but only if there are non-hyphens
        before it }
      Hyphen := -1;
      for I := MinInt(SpaceLeft, Length(Chunk)) - 1 downto 0 do
        if Chunk[I] = Ord('-') then
        begin
          Hyphen := I;
          Break;
        end;
      if Hyphen > 0 then
      begin
        AnyNonDash := False;
        for I := 0 to Hyphen - 1 do
          if Chunk[I] <> Ord('-') then
            AnyNonDash := True;
        if AnyNonDash then
          EndPos := Hyphen + 1;
      end;
    end;
    { chunk[:end], chunk[end:] with Python slice semantics }
    if EndPos < 0 then
      EndPos := MaxInt2(0, Length(Chunk) + EndPos);
    SetLength(CurLine, Length(CurLine) + 1);
    CurLine[High(CurLine)] := Slice(Chunk, 0, EndPos);
    ReversedChunks[High(ReversedChunks)] := Slice(Chunk, EndPos, Length(Chunk));
  end
  { Otherwise, we have to preserve the long word intact. Only add it
    to the current line if there's nothing already there -- that
    minimizes how much we violate the width constraint. }
  { breaking is not allowed }
  else if Length(CurLine) = 0 then
  begin
    SetLength(CurLine, 1);
    CurLine[0] := ReversedChunks[High(ReversedChunks)];
    SetLength(ReversedChunks, Length(ReversedChunks) - 1);
  end;
  { If we're not allowed to break long words, and there's already
    text on the current line, do nothing. Next time through the main
    loop of _wrap_chunks(), we'll wind up here again, but cur_len
    will be zero, so the next line will be entirely devoted to the
    long word that we can't handle right now. }
end;

{ _wrap_chunks }
{ puts the pieces together into lines }
function WrapChunks(const W: TTextWrapper; const AChunks: TCPList): TCPList;
var
  Chunks, CurLine: TCPList;
  Indent, Placeholder, PrevLine: TCP;
  CurLen, Width, L, I: Integer;
  Done: Boolean;

  { adds a finished line }
  procedure AddLine(const C: TCP);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := C;
  end;

  { takes the last piece off }
  function Pop(var A: TCPList): TCP;
  begin
    Result := A[High(A)];
    SetLength(A, Length(A) - 1);
  end;

  { the length of all pieces together }
  function SumLen(const A: TCPList): Integer;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 0 to High(A) do
      Inc(Result, Length(A[K]));
  end;

begin
  Result := nil;
  if W.Width <= 0 then
    raise ETextWrapError.CreateFmt('invalid width %d (must be > 0)',
      [W.Width]);
  { with a limit on the lines, the placeholder must fit on one }
  Placeholder := Decode(W.Placeholder);
  if W.MaxLines <> TextWrapNoMaxLines then
  begin
    if W.MaxLines > 1 then
      Indent := Decode(W.SubsequentIndent)
    else
      Indent := Decode(W.InitialIndent);
    if Length(Indent) + Length(StripCP(Placeholder, True, False)) > W.Width then
      raise ETextWrapError.Create('placeholder too large for max width');
  end;

  { Arrange in reverse order so items can be efficiently popped from
    a stack of chucks. }
  Chunks := nil;
  SetLength(Chunks, Length(AChunks));
  for I := 0 to High(AChunks) do
    Chunks[High(AChunks) - I] := AChunks[I];

  while Length(Chunks) > 0 do
  begin
    { Start the list of chunks that will make up the current line.
      cur_len is just the length of all the chunks in cur_line. }
    CurLine := nil;
    CurLen := 0;

    { Figure out which static string will prefix this line. }
    if Length(Result) > 0 then
      Indent := Decode(W.SubsequentIndent)
    else
      Indent := Decode(W.InitialIndent);

    { Maximum width for this line. }
    Width := W.Width - Length(Indent);

    { First chunk on line is whitespace -- drop it, unless this is the
      very beginning of the text (ie. no lines started yet). }
    if W.DropWhitespace and AllSpace(Chunks[High(Chunks)]) and
      (Length(Result) > 0) then
      SetLength(Chunks, Length(Chunks) - 1);

    while Length(Chunks) > 0 do
    begin
      L := Length(Chunks[High(Chunks)]);
      { Can at least squeeze this chunk onto the current line. }
      if CurLen + L <= Width then
      begin
        SetLength(CurLine, Length(CurLine) + 1);
        CurLine[High(CurLine)] := Pop(Chunks);
        Inc(CurLen, L);
      end
      { Nope, this line is full. }
      else
        Break;
    end;

    { The current line is full, and the next chunk is too big to fit
      on *any* line (not just this one). }
    if (Length(Chunks) > 0) and (Length(Chunks[High(Chunks)]) > Width) then
    begin
      HandleLongWord(W, Chunks, CurLine, CurLen, Width);
      CurLen := SumLen(CurLine);
    end;

    { If the last chunk on this line is all whitespace, drop it. }
    if W.DropWhitespace and (Length(CurLine) > 0) and
      AllSpace(CurLine[High(CurLine)]) then
    begin
      Dec(CurLen, Length(CurLine[High(CurLine)]));
      SetLength(CurLine, Length(CurLine) - 1);
    end;

    { a line with something on it }
    if Length(CurLine) > 0 then
    begin
      { a line in the middle, or the last one with all text placed }
      if (W.MaxLines = TextWrapNoMaxLines) or
        (Length(Result) + 1 < W.MaxLines) or
        (((Length(Chunks) = 0) or
          (W.DropWhitespace and (Length(Chunks) = 1) and
           AllSpace(Chunks[0]))) and (CurLen <= Width)) then
        { Convert current line back to a string and store it in list
          of all lines (return value). }
        AddLine(Concat2(Indent, JoinCP(CurLine)))
      { the last line that is allowed, but text is left }
      else
      begin
        Done := False;
        { take pieces off until the placeholder fits behind the rest }
        while Length(CurLine) > 0 do
        begin
          if (not AllSpace(CurLine[High(CurLine)])) and
            (CurLen + Length(Placeholder) <= Width) then
          begin
            SetLength(CurLine, Length(CurLine) + 1);
            CurLine[High(CurLine)] := Placeholder;
            AddLine(Concat2(Indent, JoinCP(CurLine)));
            Done := True;
            Break;
          end;
          Dec(CurLen, Length(CurLine[High(CurLine)]));
          SetLength(CurLine, Length(CurLine) - 1);
        end;
        { not even one word fits: try the end of the line before }
        if not Done then
        begin
          if Length(Result) > 0 then
          begin
            PrevLine := StripCP(Result[High(Result)], False, True);
            if Length(PrevLine) + Length(Placeholder) <= W.Width then
            begin
              Result[High(Result)] := Concat2(PrevLine, Placeholder);
              Break;
            end;
          end;
          AddLine(Concat2(Indent, StripCP(Placeholder, True, False)));
        end;
        { nothing may follow after the last line }
        Break;
      end;
    end;
  end;
end;

function ToStrings(const L: TCPList): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := Encode(L[I]);
end;

{ the pieces before any line is made }
{ _split_chunks }
function SplitChunksCP(const W: TTextWrapper; const Text: string): TCPList;
begin
  Result := SplitCP(W, MungeWhitespace(W, Decode(Text)));
end;

function TextWrapperSplitChunks(const W: TTextWrapper;
  const Text: string): TStringArray;
begin
  Result := ToStrings(SplitChunksCP(W, Text));
end;

{ the lines of the text }
function TextWrapperWrap(const W: TTextWrapper;
  const Text: string): TStringArray;
var
  Chunks: TCPList;
begin
  Chunks := SplitChunksCP(W, Text);
  if W.FixSentenceEndings then
    FixSentenceEndings(Chunks);
  Result := ToStrings(WrapChunks(W, Chunks));
end;

{ the same as one text with line feeds }
function TextWrapperFill(const W: TTextWrapper;
  const Text: string): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := TextWrapperWrap(W, Text);
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + Lines[I];
  end;
end;

{ the short forms, with the defaults for all else }
{ ---- Convenience interface --------------------------------------------- }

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

{ white space of every kind becomes a single blank }
{ ' '.join(text.strip().split()) }
function CollapseWhitespace(const Text: string): string;
var
  C, Out: TCP;
  I, N: Integer;
  InWord, First: Boolean;
begin
  C := Decode(Text);
  Out := nil;
  SetLength(Out, Length(C));
  N := 0;
  InWord := False;
  First := True;
  for I := 0 to High(C) do
    if IsSpace(C[I]) then
      InWord := False
    else
    begin
      if not InWord then
      begin
        if not First then
        begin
          Out[N] := 32;
          Inc(N);
        end;
        First := False;
        InWord := True;
      end;
      Out[N] := C[I];
      Inc(N);
    end;
  SetLength(Out, N);
  Result := Encode(Out);
end;

{ one line only, with the placeholder at its end }
function ShortenWith(const W: TTextWrapper; const Text: string): string;
var
  W1: TTextWrapper;
begin
  W1 := W;
  W1.MaxLines := 1;
  Result := TextWrapperFill(W1, CollapseWhitespace(Text));
end;

function ShortenPlaceholder(const Text: string; Width: Integer;
  const Placeholder: string): string;
var
  W: TTextWrapper;
begin
  TextWrapperInit(W);
  W.Width := Width;
  W.Placeholder := Placeholder;
  Result := ShortenWith(W, Text);
end;

function Shorten(const Text: string; Width: Integer): string;
var
  W: TTextWrapper;
begin
  TextWrapperInit(W);
  W.Width := Width;
  Result := ShortenWith(W, Text);
end;

{ ---- Loosely related functionality ------------------------------------- }

{ The text as lines split on '\n' (re.MULTILINE's ^ and $ positions);
  joined back with '\n'. }
function SplitLF(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) do
    if S[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
end;

{ the opposite of SplitLF }
function JoinLF(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + A[I];
  end;
end;

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

{ removes the white space that all lines start with }
function Dedent(const Text: string): string;
var
  Lines, Indents: TStringArray;
  I, J, K: Integer;
  Margin, Ind, T: string;
  HasMargin, AllBlank: Boolean;
begin
  { Look for the longest leading string of spaces and tabs common to
    all lines. }
  Lines := SplitLF(Text);
  { _whitespace_only_re.sub('', text): '^[ \t]+$' per line }
  for I := 0 to High(Lines) do
    if Lines[I] <> '' then
    begin
      AllBlank := True;
      for J := 1 to Length(Lines[I]) do
        if not (Lines[I][J] in [' ', #9]) then
        begin
          AllBlank := False;
          Break;
        end;
      if AllBlank then
        Lines[I] := '';
    end;
  { the leading white space of each line that has text }
  { _leading_whitespace_re.findall(text): '(^[ \t]*)(?:[^ \t\n])' }
  Indents := nil;
  for I := 0 to High(Lines) do
  begin
    J := 1;
    while (J <= Length(Lines[I])) and (Lines[I][J] in [' ', #9]) do
      Inc(J);
    if J <= Length(Lines[I]) then
    begin
      SetLength(Indents, Length(Indents) + 1);
      Indents[High(Indents)] := Copy(Lines[I], 1, J - 1);
    end;
  end;
  HasMargin := False;
  Margin := '';
  for I := 0 to High(Indents) do
  begin
    Ind := Indents[I];
    if not HasMargin then
    begin
      Margin := Ind;
      HasMargin := True;
    end
    { Current line more deeply indented than previous winner: no change
      (previous winner is still on top). }
    else if StartsWith(Ind, Margin) then
    { Current line consistent with and no deeper than previous
      winner: it's the new winner. }
    else if StartsWith(Margin, Ind) then
      Margin := Ind
    { Find the largest common whitespace between current line and
      previous winner. }
    else
      for K := 1 to MinInt(Length(Margin), Length(Ind)) do
        if Margin[K] <> Ind[K] then
        begin
          Margin := Copy(Margin, 1, K - 1);
          Break;
        end;
  end;
  { lines without the margin are empty ones }
  if HasMargin and (Margin <> '') then
    for I := 0 to High(Lines) do
    begin
      T := Lines[I];
      if StartsWith(T, Margin) then
        Lines[I] := Copy(T, Length(Margin) + 1, Length(T));
    end;
  Result := JoinLF(Lines);
end;

{ also splits at the rare line ends that str.splitlines knows }
{ str.splitlines(True) }
function SplitLinesKeepEnds(const C: TCP): TCPList;
var
  I, Start, N: Integer;
  E: Integer;

  procedure Add(Lo, Hi: Integer);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Slice(C, Lo, Hi);
  end;

begin
  Result := nil;
  N := Length(C);
  Start := 0;
  I := 0;
  while I < N do
  begin
    case C[I] of
      10, 11, 12, $1C, $1D, $1E, $85, $2028, $2029:
        E := I + 1;
      13:
        if (I + 1 < N) and (C[I + 1] = 10) then
          E := I + 2
        else
          E := I + 1;
    else
      { no line end here }
      E := -1;
    end;
    if E >= 0 then
    begin
      Add(Start, E);
      Start := E;
      I := E;
    end
    else
      Inc(I);
  end;
  if Start < N then
    Add(Start, N);
end;

{ without a predicate all lines but the blank ones get the prefix }
function IndentIf(const Text, Prefix: string;
  Predicate: TLinePredicate): string;
var
  Lines: TCPList;
  I: Integer;
  Line: string;
  Ok: Boolean;
begin
  Lines := SplitLinesKeepEnds(Decode(Text));
  Result := '';
  for I := 0 to High(Lines) do
  begin
    Line := Encode(Lines[I]);
    if Assigned(Predicate) then
      Ok := Predicate(Line)
    else
      { line.strip() }
      Ok := not AllSpace(Lines[I]);
    if Ok then
      Result := Result + Prefix + Line
    else
      Result := Result + Line;
  end;
end;

function Indent(const Text, Prefix: string): string;
begin
  Result := IndentIf(Text, Prefix, nil);
end;

end.
