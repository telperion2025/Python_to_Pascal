unit lisa_textwrap;

{ lisa_textwrap - Lisa Pascal (Clascal-era) dialect textwrap subset (M11).

  Down-port of units/fpc/TextWrap/TextWrap.pas (itself a port of
  CPython Lib/textwrap.py, 3.12 branch) via mac_textwrap. The wrap/fill
  algorithm is a direct transliteration of the FPC unit: width,
  initial/subsequent indent, expand_tabs, tabsize, replace_whitespace,
  fix_sentence_endings, break_long_words, drop_whitespace,
  break_on_hyphens, max_lines and placeholder, plus Wrap/Fill/Shorten
  and Dedent/Indent.

  Dialect subset (documented):
    - Text is a short string (<= 255 characters); working buffers hold
      up to 4096 characters, so expandtabs and indents can grow text
      before it is split into chunks.
    - At most 256 chunks and 256 output lines; chunks/words and output
      lines are short strings (255 max), so a single over-long word or
      output line is truncated at 255 characters (Python has no such
      limit).
    - Dynamic arrays become caller records with a Count field.
    - ValueErrors become error codes in lisa_LastError and a False
      result: 1 = invalid width, 2 = placeholder too large, 3 = chunk
      capacity exceeded.
    - The Indent predicate is kept as a procedural type, with
      lisa_Indent using CPython's default blank-line predicate and
      lisa_IndentAll prefixing every line.
    - ASCII character classes only, as in the FPC unit.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_textwrap (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC objfpc
  syntax/logic check and the Lisa subset lint are the interim gate.
  See NOTICE.md. }



interface

const
  lisa_MaxTextChars = 4096;
  lisa_MaxTextChunks = 256;
  lisa_MaxTextLines = 256;

  lisa_TextErrNone = 0;
  lisa_TextErrWidth = 1;
  lisa_TextErrPlaceholder = 2;
  lisa_TextErrCapacity = 3;

type
  lisa_ShortString = string[255];

  lisa_TextLines = record
    Data: array[0..lisa_MaxTextLines - 1] of lisa_ShortString;
    Count: Integer;
  end;

  lisa_LinePredicate = function(const Line: lisa_ShortString): Boolean;

  lisa_TextWrapper = record
    Width: Integer;
    InitialIndent: lisa_ShortString;
    SubsequentIndent: lisa_ShortString;
    ExpandTabs: Boolean;
    ReplaceWhitespace: Boolean;
    FixSentenceEndings: Boolean;
    BreakLongWords: Boolean;
    DropWhitespace: Boolean;
    BreakOnHyphens: Boolean;
    TabSize: Integer;
    MaxLines: Integer;          { -1 means Python's None }
    Placeholder: lisa_ShortString;
  end;

var
  lisa_LastError: Integer;

procedure lisa_TextClearError;
procedure lisa_TextWrapperInit(var W: lisa_TextWrapper);
procedure lisa_TextWrapperInitFull(var W: lisa_TextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: lisa_ShortString;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: lisa_ShortString);
function lisa_TextWrapperWrap(const W: lisa_TextWrapper;
  const Text: lisa_ShortString; var Lines: lisa_TextLines): Boolean;
function lisa_TextWrapperFill(const W: lisa_TextWrapper;
  const Text: lisa_ShortString; var S: lisa_ShortString): Boolean;

function lisa_Wrap(const Text: lisa_ShortString; Width: Integer;
  var Lines: lisa_TextLines): Boolean;
function lisa_WrapDefault(const Text: lisa_ShortString;
  var Lines: lisa_TextLines): Boolean;
function lisa_Fill(const Text: lisa_ShortString; Width: Integer;
  var S: lisa_ShortString): Boolean;
function lisa_FillDefault(const Text: lisa_ShortString;
  var S: lisa_ShortString): Boolean;
function lisa_Shorten(const Text: lisa_ShortString; Width: Integer;
  var S: lisa_ShortString): Boolean;
function lisa_ShortenPlaceholder(const Text: lisa_ShortString; Width: Integer;
  const Placeholder: lisa_ShortString; var S: lisa_ShortString): Boolean;

procedure lisa_Dedent(const Text: lisa_ShortString; var S: lisa_ShortString);
procedure lisa_Indent(const Text, Prefix: lisa_ShortString;
  var S: lisa_ShortString);
procedure lisa_IndentAll(const Text, Prefix: lisa_ShortString;
  var S: lisa_ShortString);
procedure lisa_IndentIf(const Text, Prefix: lisa_ShortString;
  Predicate: lisa_LinePredicate; var S: lisa_ShortString);

implementation

type
  lisa_TextBuffer = record
    Data: array[0..lisa_MaxTextChars - 1] of Char;
    Len: Integer;
  end;

  lisa_ChunkList = record
    Data: array[0..lisa_MaxTextChunks - 1] of lisa_ShortString;
    Count: Integer;
  end;

{ ---- ASCII character classes used by the CPython regexes ---- }

function IsWsChar(C: Char): Boolean;
begin
  IsWsChar := (C = ' ') or (C = #9) or (C = #10) or (C = #11) or
    (C = #12) or (C = #13);
end;

function IsDigitChar(C: Char): Boolean;
begin
  IsDigitChar := (C >= '0') and (C <= '9');
end;

function IsWordChar(C: Char): Boolean;
begin
  IsWordChar := ((C >= 'a') and (C <= 'z')) or
    ((C >= 'A') and (C <= 'Z')) or ((C >= '0') and (C <= '9')) or
    (C = '_');
end;

{ [^\d\W] in CPython: a word character that is not a digit. }
function IsLetterChar(C: Char): Boolean;
begin
  IsLetterChar := IsWordChar(C) and not IsDigitChar(C);
end;

{ [\w!"'&.,?] in CPython. }
function IsWordPunctChar(C: Char): Boolean;
begin
  IsWordPunctChar := IsWordChar(C) or (C = '!') or (C = '"') or
    (C = #39) or (C = '&') or (C = '.') or (C = ',') or (C = '?');
end;

{ ---- fixed-capacity text buffer (growable text before chunking) ---- }

procedure BufInit(var B: lisa_TextBuffer);
begin
  B.Len := 0;
end;

function BufAddChar(var B: lisa_TextBuffer; C: Char): Boolean;
begin
  if B.Len >= lisa_MaxTextChars then
    BufAddChar := False
  else
  begin
    B.Data[B.Len] := C;
    B.Len := B.Len + 1;
    BufAddChar := True;
  end;
end;

function BufAddStr(var B: lisa_TextBuffer; const S: lisa_ShortString): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := 1 to Length(S) do
    if not BufAddChar(B, S[I]) then
      Ok := False;
  BufAddStr := Ok;
end;

function BufChar(const B: lisa_TextBuffer; I: Integer): Char;
begin
  if (I >= 1) and (I <= B.Len) then
    BufChar := B.Data[I - 1]
  else
    BufChar := #0;
end;

function BufSlice(const B: lisa_TextBuffer; Start, Count: Integer):
  lisa_ShortString;
var
  I, N: Integer;
  S: lisa_ShortString;
begin
  S := '';
  N := 0;
  for I := Start to Start + Count - 1 do
    if (I >= 1) and (I <= B.Len) and (N < 255) then
    begin
      N := N + 1;
      S := S + B.Data[I - 1];
    end;
  BufSlice := S;
end;

function BufToShort(const B: lisa_TextBuffer): lisa_ShortString;
begin
  BufToShort := BufSlice(B, 1, B.Len);
end;

function BufMax(const B: lisa_TextBuffer): Integer;
begin
  BufMax := B.Len;
end;

{ ---- str helpers (ASCII whitespace semantics) ---- }

function StripText(const S: lisa_ShortString): lisa_ShortString;
var
  L, R: Integer;
begin
  L := 1;
  R := Length(S);
  while (L <= R) and IsWsChar(S[L]) do
    L := L + 1;
  while (R >= L) and IsWsChar(S[R]) do
    R := R - 1;
  StripText := Copy(S, L, R - L + 1);
end;

function LStripText(const S: lisa_ShortString): lisa_ShortString;
var
  L: Integer;
begin
  L := 1;
  while (L <= Length(S)) and IsWsChar(S[L]) do
    L := L + 1;
  LStripText := Copy(S, L, Length(S) - L + 1);
end;

function RStripText(const S: lisa_ShortString): lisa_ShortString;
var
  R: Integer;
begin
  R := Length(S);
  while (R >= 1) and IsWsChar(S[R]) do
    R := R - 1;
  RStripText := Copy(S, 1, R);
end;

{ str.expandtabs: tab stops every TabSize columns; CR/LF reset the
  column; TabSize <= 0 removes tabs. }
procedure ExpandTabsText(const S: lisa_ShortString; TabSize: Integer;
  var B: lisa_TextBuffer);
var
  I, Col, N: Integer;
  C: Char;
begin
  BufInit(B);
  Col := 0;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C = #10) or (C = #13) then
    begin
      BufAddChar(B, C);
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
        BufAddChar(B, ' ');
        Col := Col + 1;
        N := N - 1;
      end;
    end
    else
    begin
      BufAddChar(B, C);
      Col := Col + 1;
    end;
  end;
end;

{ ---- _munge_whitespace ---- }

procedure MungeWhitespace(const Text: lisa_ShortString;
  const W: lisa_TextWrapper; var B: lisa_TextBuffer);
var
  I: Integer;
  C: Char;
begin
  if W.ExpandTabs then
    ExpandTabsText(Text, W.TabSize, B)
  else
  begin
    BufInit(B);
    BufAddStr(B, Text);
  end;
  if W.ReplaceWhitespace then
    for I := 0 to B.Len - 1 do
    begin
      C := B.Data[I];
      if IsWsChar(C) then
        B.Data[I] := ' ';
    end;
end;

{ ---- chunk list (fixed capacity) ---- }

procedure ChunkAppend(var C: lisa_ChunkList; const S: lisa_ShortString);
begin
  if C.Count >= lisa_MaxTextChunks then
    lisa_LastError := lisa_TextErrCapacity
  else
  begin
    C.Data[C.Count] := S;
    C.Count := C.Count + 1;
  end;
end;

procedure ChunkPush(var C: lisa_ChunkList; const S: lisa_ShortString);
begin
  ChunkAppend(C, S);
end;

function ChunkTop(const C: lisa_ChunkList): lisa_ShortString;
begin
  ChunkTop := C.Data[C.Count - 1];
end;

procedure ChunkPop(var C: lisa_ChunkList; var S: lisa_ShortString);
begin
  S := C.Data[C.Count - 1];
  C.Count := C.Count - 1;
end;

function JoinChunks(const C: lisa_ChunkList): lisa_ShortString;
var
  I: Integer;
  S: lisa_ShortString;
begin
  S := '';
  for I := 0 to C.Count - 1 do
    S := S + C.Data[I];
  JoinChunks := S;
end;

function SumChunkLengths(const C: lisa_ChunkList): Integer;
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to C.Count - 1 do
    N := N + Length(C.Data[I]);
  SumChunkLengths := N;
end;

{ ---- _split (wordsep_re transliteration) ---- }

function DashRunLen(const B: lisa_TextBuffer; I: Integer): Integer;
var
  K: Integer;
begin
  K := I;
  while (K <= B.Len) and (B.Data[K - 1] = '-') do
    K := K + 1;
  DashRunLen := K - I;
end;

{ Tail lookahead of the hyphenated-word alternative:
    (?= [letter] -? [letter] ) starting at position J. }
function HyphenLookahead(const B: lisa_TextBuffer; J: Integer): Boolean;
begin
  HyphenLookahead := False;
  if not IsLetterChar(BufChar(B, J)) then
    Exit;
  if IsLetterChar(BufChar(B, J + 1)) then
    HyphenLookahead := True
  else if (BufChar(B, J + 1) = '-') and
    IsLetterChar(BufChar(B, J + 2)) then
    HyphenLookahead := True;
end;

{ wordsep_re: whitespace | em-dash between words | word, possibly
  hyphenated.  Produces the same capture chunks as CPython for ASCII. }
procedure SplitHyphens(const B: lisa_TextBuffer; var C: lisa_ChunkList);
var
  I, J, N, Run: Integer;
  Matched: Boolean;
begin
  C.Count := 0;
  N := B.Len;
  I := 1;
  while I <= N do
  begin
    if IsWsChar(BufChar(B, I)) then
    begin
      J := I;
      while (J <= N) and IsWsChar(BufChar(B, J)) do
        J := J + 1;
      ChunkAppend(C, BufSlice(B, I, J - I));
      I := J;
    end
    else
    begin
      { em-dash alternative: (?<=[\w!"'&.,?]) 2+ hyphens (?=\w) }
      Matched := False;
      if (BufChar(B, I) = '-') and (I > 1) and
        IsWordPunctChar(BufChar(B, I - 1)) then
      begin
        Run := DashRunLen(B, I);
        if (Run >= 2) and IsWordChar(BufChar(B, I + Run)) then
        begin
          ChunkAppend(C, BufSlice(B, I, Run));
          I := I + Run;
          Matched := True;
        end;
      end;

      if not Matched then
      begin
        { word alternative: non-greedy word then one of three tails }
        J := I + 1;
        Matched := False;
        while J <= N + 1 do
        begin
          { tail A: hyphenated word break }
          if (J <= N) and (BufChar(B, J) = '-') then
          begin
            { lookbehind: two letters then a hyphen }
            if (J >= 3) and IsLetterChar(BufChar(B, J - 2)) and
              IsLetterChar(BufChar(B, J - 1)) and
              HyphenLookahead(B, J + 1) then
              Matched := True
            { (?<=[letter]-[letter]-) }
            else if (J >= 4) and IsLetterChar(BufChar(B, J - 3)) and
              (BufChar(B, J - 2) = '-') and
              IsLetterChar(BufChar(B, J - 1)) and
              HyphenLookahead(B, J + 1) then
              Matched := True;
            if Matched then
            begin
              ChunkAppend(C, BufSlice(B, I, J - I + 1));
              I := J + 1;
              Break;
            end;
          end;

          { tail B: end of word (?=[ws]|\Z) }
          if (J > N) or IsWsChar(BufChar(B, J)) then
          begin
            ChunkAppend(C, BufSlice(B, I, J - I));
            I := J;
            Break;
          end;

          { tail C: em-dash follows (?<=[word_punct])(?=2+ hyphens \w) }
          if (J > I) and IsWordPunctChar(BufChar(B, J - 1)) then
          begin
            Run := DashRunLen(B, J);
            if (Run >= 2) and IsWordChar(BufChar(B, J + Run)) then
            begin
              ChunkAppend(C, BufSlice(B, I, J - I));
              I := J;
              Break;
            end;
          end;

          J := J + 1;
        end;
      end;
    end;
  end;
end;

{ wordsep_simple_re: split on runs of recognized whitespace. }
procedure SplitSimple(const B: lisa_TextBuffer; var C: lisa_ChunkList);
var
  I, J, N: Integer;
begin
  C.Count := 0;
  N := B.Len;
  I := 1;
  while I <= N do
  begin
    J := I;
    if IsWsChar(BufChar(B, I)) then
    begin
      while (J <= N) and IsWsChar(BufChar(B, J)) do
        J := J + 1;
    end
    else
    begin
      while (J <= N) and not IsWsChar(BufChar(B, J)) do
        J := J + 1;
    end;
    ChunkAppend(C, BufSlice(B, I, J - I));
    I := J;
  end;
end;

procedure SplitText(const B: lisa_TextBuffer; const W: lisa_TextWrapper;
  var C: lisa_ChunkList);
begin
  if W.BreakOnHyphens then
    SplitHyphens(B, C)
  else
    SplitSimple(B, C);
end;

{ ---- _fix_sentence_endings ---- }

{ sentence_end_re.search(chunk): [a-z][.!?]["']?\Z }
function EndsSentence(const Chunk: lisa_ShortString): Boolean;
var
  L: Integer;
begin
  EndsSentence := False;
  L := Length(Chunk);
  if L < 2 then
    Exit;
  if (Chunk[L] = '"') or (Chunk[L] = #39) then
    L := L - 1;
  if L < 2 then
    Exit;
  if (Chunk[L] = '.') or (Chunk[L] = '!') or (Chunk[L] = '?') then
    EndsSentence := (Chunk[L - 1] >= 'a') and (Chunk[L - 1] <= 'z');
end;

procedure FixSentenceEndings(var C: lisa_ChunkList);
var
  I: Integer;
begin
  I := 0;
  while I < C.Count - 1 do
  begin
    if (C.Data[I + 1] = ' ') and EndsSentence(C.Data[I]) then
    begin
      C.Data[I + 1] := '  ';
      I := I + 2;
    end
    else
      I := I + 1;
  end;
end;

{ ---- _handle_long_word ---- }

{ Index of the last '-' in S[1..Stop], or 0.  Mirrors rfind('-',0,Stop). }
function LastHyphenInPrefix(const S: lisa_ShortString;
  Stop: Integer): Integer;
var
  I: Integer;
begin
  LastHyphenInPrefix := 0;
  if Stop > Length(S) then
    Stop := Length(S);
  for I := Stop downto 1 do
    if S[I] = '-' then
    begin
      LastHyphenInPrefix := I;
      Exit;
    end;
end;

procedure HandleLongWord(var C: lisa_ChunkList; var CurLine: lisa_ChunkList;
  CurLen, Width: Integer; const W: lisa_TextWrapper);
var
  SpaceLeft, EndPos, HyphenPos, K: Integer;
  Chunk: lisa_ShortString;
  HasNonHyphen: Boolean;
begin
  if Width < 1 then
    SpaceLeft := 1
  else
    SpaceLeft := Width - CurLen;

  if W.BreakLongWords then
  begin
    EndPos := SpaceLeft;
    Chunk := ChunkTop(C);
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
    ChunkAppend(CurLine, Copy(Chunk, 1, EndPos));
    C.Data[C.Count - 1] := Copy(Chunk, EndPos + 1,
      Length(Chunk) - EndPos);
  end
  else if CurLine.Count = 0 then
  begin
    ChunkPop(C, Chunk);
    ChunkAppend(CurLine, Chunk);
  end;
end;

{ ---- _wrap_chunks ---- }

function WrapChunks(const W: lisa_TextWrapper; var C: lisa_ChunkList;
  var Lines: lisa_TextLines): Boolean;
var
  CurLine: lisa_ChunkList;
  CurLen, LineWidth, I: Integer;
  Indent, Chunk, PrevLine: lisa_ShortString;
  Found: Boolean;
begin    { error codes at the guard points }
  Lines.Count := 0;
  lisa_LastError := lisa_TextErrNone;
  if W.Width <= 0 then
  begin
    lisa_LastError := lisa_TextErrWidth;
    WrapChunks := False;
    Exit;
  end;
  if W.MaxLines >= 0 then
  begin
    if W.MaxLines > 1 then
      Indent := W.SubsequentIndent
    else
      Indent := W.InitialIndent;
    if Length(Indent) + Length(LStripText(W.Placeholder)) > W.Width then
    begin
      lisa_LastError := lisa_TextErrPlaceholder;
      WrapChunks := False;
      Exit;
    end;
  end;

  { Arrange in reverse order so items can be popped from the end. }
  for I := 0 to (C.Count div 2) - 1 do
  begin
    Chunk := C.Data[I];
    C.Data[I] := C.Data[C.Count - 1 - I];
    C.Data[C.Count - 1 - I] := Chunk;
  end;

  while C.Count > 0 do
  begin
    CurLine.Count := 0;
    CurLen := 0;

    if Lines.Count > 0 then
      Indent := W.SubsequentIndent
    else
      Indent := W.InitialIndent;

    LineWidth := W.Width - Length(Indent);

    { First chunk on line is whitespace: drop it unless this is the
      very beginning of the text. }
    if W.DropWhitespace and (StripText(ChunkTop(C)) = '') and
      (Lines.Count > 0) then
      C.Count := C.Count - 1;

    while C.Count > 0 do
    begin
      Chunk := ChunkTop(C);
      if CurLen + Length(Chunk) <= LineWidth then
      begin
        ChunkPop(C, Chunk);
        ChunkAppend(CurLine, Chunk);
        CurLen := CurLen + Length(Chunk);
      end
      else
        Break;
    end;

    { The line is full and the next chunk is too big for any line. }
    if (C.Count > 0) and (Length(ChunkTop(C)) > LineWidth) then
    begin
      HandleLongWord(C, CurLine, CurLen, LineWidth, W);
      CurLen := SumChunkLengths(CurLine);
    end;

    { Drop a trailing whitespace chunk. }
    if W.DropWhitespace and (CurLine.Count > 0) and
      (StripText(CurLine.Data[CurLine.Count - 1]) = '') then
    begin
      CurLen := CurLen - Length(CurLine.Data[CurLine.Count - 1]);
      CurLine.Count := CurLine.Count - 1;
    end;

    if CurLine.Count > 0 then
    begin
      if (W.MaxLines < 0) or
        (Lines.Count + 1 < W.MaxLines) or
        (((C.Count = 0) or
          (W.DropWhitespace and (C.Count = 1) and
           (StripText(C.Data[0]) = ''))) and (CurLen <= LineWidth)) then
      begin
        if Lines.Count >= lisa_MaxTextLines then
          lisa_LastError := lisa_TextErrCapacity
        else
        begin
          Lines.Data[Lines.Count] := Indent + JoinChunks(CurLine);
          Lines.Count := Lines.Count + 1;
        end;
      end
      else
      begin
        Found := False;
        while CurLine.Count > 0 do
        begin
          if (StripText(CurLine.Data[CurLine.Count - 1]) <> '') and
            (CurLen + Length(W.Placeholder) <= LineWidth) then
          begin
            ChunkAppend(CurLine, W.Placeholder);
            Lines.Data[Lines.Count] := Indent + JoinChunks(CurLine);
            Lines.Count := Lines.Count + 1;
            Found := True;
            Break;
          end;
          CurLen := CurLen - Length(CurLine.Data[CurLine.Count - 1]);
          CurLine.Count := CurLine.Count - 1;
        end;
        if not Found then
        begin
          if Lines.Count > 0 then
          begin
            PrevLine := RStripText(Lines.Data[Lines.Count - 1]);
            if Length(PrevLine) + Length(W.Placeholder) <= W.Width then
            begin
              Lines.Data[Lines.Count - 1] := PrevLine + W.Placeholder;
              Found := True;
            end;
          end;
          if not Found then
          begin
            Lines.Data[Lines.Count] := Indent + LStripText(W.Placeholder);
            Lines.Count := Lines.Count + 1;
          end;
        end;
        Break;
      end;
    end;
  end;

  WrapChunks := lisa_LastError = lisa_TextErrNone;
end;

{ ---- TextWrapper public methods ---- }

procedure lisa_TextClearError;
begin
  lisa_LastError := lisa_TextErrNone;
end;

procedure lisa_TextWrapperInit(var W: lisa_TextWrapper);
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

procedure lisa_TextWrapperInitFull(var W: lisa_TextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: lisa_ShortString;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: lisa_ShortString);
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

function lisa_TextWrapperWrap(const W: lisa_TextWrapper;
  const Text: lisa_ShortString; var Lines: lisa_TextLines): Boolean;
var
  B: lisa_TextBuffer;
  C: lisa_ChunkList;
  Ok: Boolean;
begin
  Lines.Count := 0;
  lisa_LastError := lisa_TextErrNone;
  if W.Width <= 0 then
  begin
    lisa_LastError := lisa_TextErrWidth;
    lisa_TextWrapperWrap := False;
    Exit;
  end;
  MungeWhitespace(Text, W, B);
  C.Count := 0;
  SplitText(B, W, C);
  if W.FixSentenceEndings then
    FixSentenceEndings(C);
  Ok := WrapChunks(W, C, Lines);
  lisa_TextWrapperWrap := Ok and (lisa_LastError = lisa_TextErrNone);
end;

function lisa_TextWrapperFill(const W: lisa_TextWrapper;
  const Text: lisa_ShortString; var S: lisa_ShortString): Boolean;
var
  Lines: lisa_TextLines;
  I: Integer;
  Ok: Boolean;
begin
  S := '';
  Ok := lisa_TextWrapperWrap(W, Text, Lines);
  for I := 0 to Lines.Count - 1 do
  begin
    if I > 0 then
      S := S + #10;
    S := S + Lines.Data[I];
  end;
  lisa_TextWrapperFill := Ok;
end;

{ ---- Convenience interface ---- }

function lisa_Wrap(const Text: lisa_ShortString; Width: Integer;
  var Lines: lisa_TextLines): Boolean;
var
  W: lisa_TextWrapper;
begin
  lisa_TextWrapperInit(W);
  W.Width := Width;
  lisa_Wrap := lisa_TextWrapperWrap(W, Text, Lines);
end;

function lisa_WrapDefault(const Text: lisa_ShortString;
  var Lines: lisa_TextLines): Boolean;
begin
  lisa_WrapDefault := lisa_Wrap(Text, 70, Lines);
end;

function lisa_Fill(const Text: lisa_ShortString; Width: Integer;
  var S: lisa_ShortString): Boolean;
var
  W: lisa_TextWrapper;
begin
  lisa_TextWrapperInit(W);
  W.Width := Width;
  lisa_Fill := lisa_TextWrapperFill(W, Text, S);
end;

function lisa_FillDefault(const Text: lisa_ShortString;
  var S: lisa_ShortString): Boolean;
begin
  lisa_FillDefault := lisa_Fill(Text, 70, S);
end;

{ ' '.join(text.strip().split()) }
function CollapseWhitespace(const Text: lisa_ShortString): lisa_ShortString;
var
  S, OutS: lisa_ShortString;
  I, J: Integer;
  First: Boolean;
begin
  S := StripText(Text);
  OutS := '';
  First := True;
  I := 1;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and IsWsChar(S[I]) do
      I := I + 1;
    if I > Length(S) then
      Break;
    J := I;
    while (J <= Length(S)) and not IsWsChar(S[J]) do
      J := J + 1;
    if not First then
      OutS := OutS + ' ';
    OutS := OutS + Copy(S, I, J - I);
    First := False;
    I := J;
  end;
  CollapseWhitespace := OutS;
end;

function lisa_ShortenPlaceholder(const Text: lisa_ShortString; Width: Integer;
  const Placeholder: lisa_ShortString; var S: lisa_ShortString): Boolean;
var
  W: lisa_TextWrapper;
begin
  S := '';
  lisa_TextWrapperInit(W);
  W.Width := Width;
  W.MaxLines := 1;
  W.Placeholder := Placeholder;
  lisa_ShortenPlaceholder := lisa_TextWrapperFill(W,
    CollapseWhitespace(Text), S);
end;

function lisa_Shorten(const Text: lisa_ShortString; Width: Integer;
  var S: lisa_ShortString): Boolean;
begin
  lisa_Shorten := lisa_ShortenPlaceholder(Text, Width, ' [...]', S);
end;

{ ---- dedent ---- }

function MinInt(A, B: Integer): Integer;
begin
  if A < B then
    MinInt := A
  else
    MinInt := B;
end;

{ Split on LF only: dedent's multiline regexes treat only \n as a line
  boundary (as CPython does). }
procedure SplitOnLF(const S: lisa_ShortString; var Lines: lisa_TextLines);
var
  I, P: Integer;
begin
  Lines.Count := 0;
  I := 1;
  while True do
  begin
    if I > Length(S) then
    begin
      if Lines.Count < lisa_MaxTextLines then
      begin
        Lines.Data[Lines.Count] := '';
        Lines.Count := Lines.Count + 1;
      end;
      Break;
    end;
    P := I;
    while (P <= Length(S)) and (S[P] <> #10) do
      P := P + 1;
    if P > Length(S) then
    begin
      if Lines.Count < lisa_MaxTextLines then
      begin
        Lines.Data[Lines.Count] := Copy(S, I, Length(S) - I + 1);
        Lines.Count := Lines.Count + 1;
      end;
      Break;
    end;
    if Lines.Count < lisa_MaxTextLines then
    begin
      Lines.Data[Lines.Count] := Copy(S, I, P - I);
      Lines.Count := Lines.Count + 1;
    end;
    I := P + 1;
  end;
end;

function JoinOnLF(const Lines: lisa_TextLines): lisa_ShortString;
var
  I: Integer;
  S: lisa_ShortString;
begin
  S := '';
  for I := 0 to Lines.Count - 1 do
  begin
    if I > 0 then
      S := S + #10;
    S := S + Lines.Data[I];
  end;
  JoinOnLF := S;
end;

{ Is a line entirely spaces/tabs? (^[ \t]+$ with MULTILINE.) }
function IsBlankSpaceLine(const Line: lisa_ShortString): Boolean;
var
  I: Integer;
begin
  IsBlankSpaceLine := Length(Line) > 0;
  if Length(Line) = 0 then
    Exit;
  for I := 1 to Length(Line) do
    if (Line[I] <> ' ') and (Line[I] <> #9) then
    begin
      IsBlankSpaceLine := False;
      Exit;
    end;
end;

{ Leading [ \t]* of a line whose first non-space/tab char exists. }
function LeadingIndent(const Line: lisa_ShortString;
  var HasContent: Boolean; var Indent: lisa_ShortString): Boolean;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Line)) and ((Line[I] = ' ') or (Line[I] = #9)) do
    I := I + 1;
  HasContent := I <= Length(Line);
  Indent := Copy(Line, 1, I - 1);
  LeadingIndent := HasContent;
end;

function StartsWithText(const S, Prefix: lisa_ShortString): Boolean;
begin
  StartsWithText := Copy(S, 1, Length(Prefix)) = Prefix;
end;

procedure lisa_Dedent(const Text: lisa_ShortString; var S: lisa_ShortString);
var
  Lines: lisa_TextLines;
  I, K: Integer;
  Margin, ThisIndent: lisa_ShortString;
  HasContent, HasMargin: Boolean;
begin
  { Step 1: _whitespace_only_re.sub('', text) normalizes blank lines. }
  SplitOnLF(Text, Lines);
  for I := 0 to Lines.Count - 1 do
    if IsBlankSpaceLine(Lines.Data[I]) then
      Lines.Data[I] := '';

  { Step 2: collect leading indents of non-blank lines. }
  Margin := '';
  HasMargin := False;
  for I := 0 to Lines.Count - 1 do
  begin
    LeadingIndent(Lines.Data[I], HasContent, ThisIndent);
    if HasContent then
    begin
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
  end;

  { Step 3: re.sub(r'(?m)^' + margin, '', text) }
  if Margin <> '' then
    for I := 0 to Lines.Count - 1 do
      if StartsWithText(Lines.Data[I], Margin) then
        Lines.Data[I] := Copy(Lines.Data[I], Length(Margin) + 1,
          Length(Lines.Data[I]) - Length(Margin));

  S := JoinOnLF(Lines);
end;

{ ---- indent ---- }

function DefaultLinePredicate(const Line: lisa_ShortString): Boolean;
begin
  DefaultLinePredicate := StripText(Line) <> '';
end;

{ str.splitlines(True) for the ASCII line boundaries. }
procedure SplitOnKeepEnds(const S: lisa_ShortString; var Lines: lisa_TextLines);
var
  I, Start: Integer;
  C: Char;
begin
  Lines.Count := 0;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    C := S[I];
    if C = #13 then
    begin
      if (I < Length(S)) and (S[I + 1] = #10) then
      begin
        if Lines.Count < lisa_MaxTextLines then
        begin
          Lines.Data[Lines.Count] := Copy(S, Start, I - Start + 2);
          Lines.Count := Lines.Count + 1;
        end;
        I := I + 2;
        Start := I;
      end
      else
      begin
        if Lines.Count < lisa_MaxTextLines then
        begin
          Lines.Data[Lines.Count] := Copy(S, Start, I - Start + 1);
          Lines.Count := Lines.Count + 1;
        end;
        I := I + 1;
        Start := I;
      end;
    end
    else if (C = #10) or (C = #11) or (C = #12) or
      (C = #28) or (C = #29) or (C = #30) then
    begin
      if Lines.Count < lisa_MaxTextLines then
      begin
        Lines.Data[Lines.Count] := Copy(S, Start, I - Start + 1);
        Lines.Count := Lines.Count + 1;
      end;
      I := I + 1;
      Start := I;
    end
    else
      I := I + 1;
  end;
  if Start <= Length(S) then
    if Lines.Count < lisa_MaxTextLines then
    begin
      Lines.Data[Lines.Count] := Copy(S, Start, Length(S) - Start + 1);
      Lines.Count := Lines.Count + 1;
    end;
end;

function IndentCore(const Text, Prefix: lisa_ShortString;
  AllLines: Boolean; Predicate: lisa_LinePredicate): lisa_ShortString;
var
  Lines: lisa_TextLines;
  B: lisa_TextBuffer;
  I: Integer;
  AddPrefix: Boolean;
  S: lisa_ShortString;
begin
  SplitOnKeepEnds(Text, Lines);
  BufInit(B);
  for I := 0 to Lines.Count - 1 do
  begin
    if AllLines then
      AddPrefix := True
    else if Predicate <> nil then
      AddPrefix := Predicate(Lines.Data[I])
    else
      AddPrefix := DefaultLinePredicate(Lines.Data[I]);
    if AddPrefix then
      BufAddStr(B, Prefix);
    BufAddStr(B, Lines.Data[I]);
  end;
  S := BufToShort(B);
  IndentCore := S;
end;

procedure lisa_Indent(const Text, Prefix: lisa_ShortString;
  var S: lisa_ShortString);
begin
  S := IndentCore(Text, Prefix, False, nil);
end;

procedure lisa_IndentAll(const Text, Prefix: lisa_ShortString;
  var S: lisa_ShortString);
begin
  S := IndentCore(Text, Prefix, True, nil);
end;

procedure lisa_IndentIf(const Text, Prefix: lisa_ShortString;
  Predicate: lisa_LinePredicate; var S: lisa_ShortString);
begin
  S := IndentCore(Text, Prefix, False, Predicate);
end;

end.
