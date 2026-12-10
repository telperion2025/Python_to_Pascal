unit mac_textwrap;

{ mac_textwrap - Macintosh Pascal dialect textwrap subset (M11).

  Down-port of units/fpc/TextWrap/TextWrap.pas (itself a port of
  CPython Lib/textwrap.py, 3.12 branch). The wrap/fill algorithm is a
  direct transliteration of the FPC unit: width, initial/subsequent
  indent, expand_tabs, tabsize, replace_whitespace, fix_sentence_endings,
  break_long_words, drop_whitespace, break_on_hyphens, max_lines and
  placeholder, plus Wrap/Fill/Shorten and Dedent/Indent.

  Dialect subset (documented):
    - Text is a short string (<= 255 characters); working buffers hold
      up to 4096 characters, so expandtabs and indents can grow text
      before it is split into chunks.
    - At most 256 chunks and 256 output lines; chunks/words and output
      lines are short strings (255 max), so a single over-long word or
      output line is truncated at 255 characters (Python has no such
      limit).
    - Dynamic arrays become caller records with a Count field.
    - ValueErrors become error codes in mac_LastError and a False
      result: 1 = invalid width, 2 = placeholder too large, 3 = chunk
      capacity exceeded.
    - The Indent predicate is kept as a procedural type (verified
      working in macpas mode), with mac_Indent using CPython's default
      blank-line predicate and mac_IndentAll prefixing every line.
    - ASCII character classes only, as in the FPC unit.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxTextChars = 4096;
  mac_MaxTextChunks = 256;
  mac_MaxTextLines = 256;

  mac_TextErrNone = 0;
  mac_TextErrWidth = 1;
  mac_TextErrPlaceholder = 2;
  mac_TextErrCapacity = 3;

type
  mac_ShortString = string[255];

  mac_TextLines = record
    Data: array[0..mac_MaxTextLines - 1] of mac_ShortString;
    Count: Integer;
  end;

  mac_LinePredicate = function(const Line: mac_ShortString): Boolean;

  mac_TextWrapper = record
    Width: Integer;
    InitialIndent: mac_ShortString;
    SubsequentIndent: mac_ShortString;
    ExpandTabs: Boolean;
    ReplaceWhitespace: Boolean;
    FixSentenceEndings: Boolean;
    BreakLongWords: Boolean;
    DropWhitespace: Boolean;
    BreakOnHyphens: Boolean;
    TabSize: Integer;
    MaxLines: Integer;          { -1 means Python's None }
    Placeholder: mac_ShortString;
  end;

var
  mac_LastError: Integer;

procedure mac_TextClearError;
procedure mac_TextWrapperInit(var W: mac_TextWrapper);
procedure mac_TextWrapperInitFull(var W: mac_TextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: mac_ShortString;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: mac_ShortString);
function mac_TextWrapperWrap(const W: mac_TextWrapper;
  const Text: mac_ShortString; var Lines: mac_TextLines): Boolean;
function mac_TextWrapperFill(const W: mac_TextWrapper;
  const Text: mac_ShortString; var S: mac_ShortString): Boolean;

function mac_Wrap(const Text: mac_ShortString; Width: Integer;
  var Lines: mac_TextLines): Boolean;
function mac_WrapDefault(const Text: mac_ShortString;
  var Lines: mac_TextLines): Boolean;
function mac_Fill(const Text: mac_ShortString; Width: Integer;
  var S: mac_ShortString): Boolean;
function mac_FillDefault(const Text: mac_ShortString;
  var S: mac_ShortString): Boolean;
function mac_Shorten(const Text: mac_ShortString; Width: Integer;
  var S: mac_ShortString): Boolean;
function mac_ShortenPlaceholder(const Text: mac_ShortString; Width: Integer;
  const Placeholder: mac_ShortString; var S: mac_ShortString): Boolean;

procedure mac_Dedent(const Text: mac_ShortString; var S: mac_ShortString);
procedure mac_Indent(const Text, Prefix: mac_ShortString;
  var S: mac_ShortString);
procedure mac_IndentAll(const Text, Prefix: mac_ShortString;
  var S: mac_ShortString);
procedure mac_IndentIf(const Text, Prefix: mac_ShortString;
  Predicate: mac_LinePredicate; var S: mac_ShortString);

implementation

type
  mac_TextBuffer = record
    Data: array[0..mac_MaxTextChars - 1] of Char;
    Len: Integer;
  end;

  mac_ChunkList = record
    Data: array[0..mac_MaxTextChunks - 1] of mac_ShortString;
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

procedure BufInit(var B: mac_TextBuffer);
begin
  B.Len := 0;
end;

function BufAddChar(var B: mac_TextBuffer; C: Char): Boolean;
begin
  if B.Len >= mac_MaxTextChars then
    BufAddChar := False
  else
  begin
    B.Data[B.Len] := C;
    B.Len := B.Len + 1;
    BufAddChar := True;
  end;
end;

function BufAddStr(var B: mac_TextBuffer; const S: mac_ShortString): Boolean;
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

function BufChar(const B: mac_TextBuffer; I: Integer): Char;
begin
  if (I >= 1) and (I <= B.Len) then
    BufChar := B.Data[I - 1]
  else
    BufChar := #0;
end;

function BufSlice(const B: mac_TextBuffer; Start, Count: Integer):
  mac_ShortString;
var
  I, N: Integer;
  S: mac_ShortString;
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

function BufToShort(const B: mac_TextBuffer): mac_ShortString;
begin
  BufToShort := BufSlice(B, 1, B.Len);
end;

function BufMax(const B: mac_TextBuffer): Integer;
begin
  BufMax := B.Len;
end;

{ ---- str helpers (ASCII whitespace semantics) ---- }

function StripText(const S: mac_ShortString): mac_ShortString;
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

function LStripText(const S: mac_ShortString): mac_ShortString;
var
  L: Integer;
begin
  L := 1;
  while (L <= Length(S)) and IsWsChar(S[L]) do
    L := L + 1;
  LStripText := Copy(S, L, Length(S) - L + 1);
end;

function RStripText(const S: mac_ShortString): mac_ShortString;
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
procedure ExpandTabsText(const S: mac_ShortString; TabSize: Integer;
  var B: mac_TextBuffer);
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

procedure MungeWhitespace(const Text: mac_ShortString;
  const W: mac_TextWrapper; var B: mac_TextBuffer);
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

procedure ChunkAppend(var C: mac_ChunkList; const S: mac_ShortString);
begin
  if C.Count >= mac_MaxTextChunks then
    mac_LastError := mac_TextErrCapacity
  else
  begin
    C.Data[C.Count] := S;
    C.Count := C.Count + 1;
  end;
end;

procedure ChunkPush(var C: mac_ChunkList; const S: mac_ShortString);
begin
  ChunkAppend(C, S);
end;

function ChunkTop(const C: mac_ChunkList): mac_ShortString;
begin
  ChunkTop := C.Data[C.Count - 1];
end;

procedure ChunkPop(var C: mac_ChunkList; var S: mac_ShortString);
begin
  S := C.Data[C.Count - 1];
  C.Count := C.Count - 1;
end;

function JoinChunks(const C: mac_ChunkList): mac_ShortString;
var
  I: Integer;
  S: mac_ShortString;
begin
  S := '';
  for I := 0 to C.Count - 1 do
    S := S + C.Data[I];
  JoinChunks := S;
end;

function SumChunkLengths(const C: mac_ChunkList): Integer;
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to C.Count - 1 do
    N := N + Length(C.Data[I]);
  SumChunkLengths := N;
end;

{ ---- _split (wordsep_re transliteration) ---- }

function DashRunLen(const B: mac_TextBuffer; I: Integer): Integer;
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
function HyphenLookahead(const B: mac_TextBuffer; J: Integer): Boolean;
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
procedure SplitHyphens(const B: mac_TextBuffer; var C: mac_ChunkList);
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
procedure SplitSimple(const B: mac_TextBuffer; var C: mac_ChunkList);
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

procedure SplitText(const B: mac_TextBuffer; const W: mac_TextWrapper;
  var C: mac_ChunkList);
begin
  if W.BreakOnHyphens then
    SplitHyphens(B, C)
  else
    SplitSimple(B, C);
end;

{ ---- _fix_sentence_endings ---- }

{ sentence_end_re.search(chunk): [a-z][.!?]["']?\Z }
function EndsSentence(const Chunk: mac_ShortString): Boolean;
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

procedure FixSentenceEndings(var C: mac_ChunkList);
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
function LastHyphenInPrefix(const S: mac_ShortString;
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

procedure HandleLongWord(var C: mac_ChunkList; var CurLine: mac_ChunkList;
  CurLen, Width: Integer; const W: mac_TextWrapper);
var
  SpaceLeft, EndPos, HyphenPos, K: Integer;
  Chunk: mac_ShortString;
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

function WrapChunks(const W: mac_TextWrapper; var C: mac_ChunkList;
  var Lines: mac_TextLines): Boolean;
var
  CurLine: mac_ChunkList;
  CurLen, LineWidth, I: Integer;
  Indent, Chunk, PrevLine: mac_ShortString;
  Found: Boolean;
begin    { error codes at the raise sites }
  Lines.Count := 0;
  mac_LastError := mac_TextErrNone;
  if W.Width <= 0 then
  begin
    mac_LastError := mac_TextErrWidth;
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
      mac_LastError := mac_TextErrPlaceholder;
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
        if Lines.Count >= mac_MaxTextLines then
          mac_LastError := mac_TextErrCapacity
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

  WrapChunks := mac_LastError = mac_TextErrNone;
end;

{ ---- TextWrapper public methods ---- }

procedure mac_TextClearError;
begin
  mac_LastError := mac_TextErrNone;
end;

procedure mac_TextWrapperInit(var W: mac_TextWrapper);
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

procedure mac_TextWrapperInitFull(var W: mac_TextWrapper;
  Width: Integer; const InitialIndent, SubsequentIndent: mac_ShortString;
  ExpandTabs, ReplaceWhitespace, FixSentenceEndings: Boolean;
  BreakLongWords, DropWhitespace, BreakOnHyphens: Boolean;
  TabSize, MaxLines: Integer; const Placeholder: mac_ShortString);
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

function mac_TextWrapperWrap(const W: mac_TextWrapper;
  const Text: mac_ShortString; var Lines: mac_TextLines): Boolean;
var
  B: mac_TextBuffer;
  C: mac_ChunkList;
  Ok: Boolean;
begin
  Lines.Count := 0;
  mac_LastError := mac_TextErrNone;
  if W.Width <= 0 then
  begin
    mac_LastError := mac_TextErrWidth;
    mac_TextWrapperWrap := False;
    Exit;
  end;
  MungeWhitespace(Text, W, B);
  C.Count := 0;
  SplitText(B, W, C);
  if W.FixSentenceEndings then
    FixSentenceEndings(C);
  Ok := WrapChunks(W, C, Lines);
  mac_TextWrapperWrap := Ok and (mac_LastError = mac_TextErrNone);
end;

function mac_TextWrapperFill(const W: mac_TextWrapper;
  const Text: mac_ShortString; var S: mac_ShortString): Boolean;
var
  Lines: mac_TextLines;
  I: Integer;
  Ok: Boolean;
begin
  S := '';
  Ok := mac_TextWrapperWrap(W, Text, Lines);
  for I := 0 to Lines.Count - 1 do
  begin
    if I > 0 then
      S := S + #10;
    S := S + Lines.Data[I];
  end;
  mac_TextWrapperFill := Ok;
end;

{ ---- Convenience interface ---- }

function mac_Wrap(const Text: mac_ShortString; Width: Integer;
  var Lines: mac_TextLines): Boolean;
var
  W: mac_TextWrapper;
begin
  mac_TextWrapperInit(W);
  W.Width := Width;
  mac_Wrap := mac_TextWrapperWrap(W, Text, Lines);
end;

function mac_WrapDefault(const Text: mac_ShortString;
  var Lines: mac_TextLines): Boolean;
begin
  mac_WrapDefault := mac_Wrap(Text, 70, Lines);
end;

function mac_Fill(const Text: mac_ShortString; Width: Integer;
  var S: mac_ShortString): Boolean;
var
  W: mac_TextWrapper;
begin
  mac_TextWrapperInit(W);
  W.Width := Width;
  mac_Fill := mac_TextWrapperFill(W, Text, S);
end;

function mac_FillDefault(const Text: mac_ShortString;
  var S: mac_ShortString): Boolean;
begin
  mac_FillDefault := mac_Fill(Text, 70, S);
end;

{ ' '.join(text.strip().split()) }
function CollapseWhitespace(const Text: mac_ShortString): mac_ShortString;
var
  S, OutS: mac_ShortString;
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

function mac_ShortenPlaceholder(const Text: mac_ShortString; Width: Integer;
  const Placeholder: mac_ShortString; var S: mac_ShortString): Boolean;
var
  W: mac_TextWrapper;
begin
  S := '';
  mac_TextWrapperInit(W);
  W.Width := Width;
  W.MaxLines := 1;
  W.Placeholder := Placeholder;
  mac_ShortenPlaceholder := mac_TextWrapperFill(W,
    CollapseWhitespace(Text), S);
end;

function mac_Shorten(const Text: mac_ShortString; Width: Integer;
  var S: mac_ShortString): Boolean;
begin
  mac_Shorten := mac_ShortenPlaceholder(Text, Width, ' [...]', S);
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
procedure SplitOnLF(const S: mac_ShortString; var Lines: mac_TextLines);
var
  I, P: Integer;
begin
  Lines.Count := 0;
  I := 1;
  while True do
  begin
    if I > Length(S) then
    begin
      if Lines.Count < mac_MaxTextLines then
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
      if Lines.Count < mac_MaxTextLines then
      begin
        Lines.Data[Lines.Count] := Copy(S, I, Length(S) - I + 1);
        Lines.Count := Lines.Count + 1;
      end;
      Break;
    end;
    if Lines.Count < mac_MaxTextLines then
    begin
      Lines.Data[Lines.Count] := Copy(S, I, P - I);
      Lines.Count := Lines.Count + 1;
    end;
    I := P + 1;
  end;
end;

function JoinOnLF(const Lines: mac_TextLines): mac_ShortString;
var
  I: Integer;
  S: mac_ShortString;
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
function IsBlankSpaceLine(const Line: mac_ShortString): Boolean;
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
function LeadingIndent(const Line: mac_ShortString;
  var HasContent: Boolean; var Indent: mac_ShortString): Boolean;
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

function StartsWithText(const S, Prefix: mac_ShortString): Boolean;
begin
  StartsWithText := Copy(S, 1, Length(Prefix)) = Prefix;
end;

procedure mac_Dedent(const Text: mac_ShortString; var S: mac_ShortString);
var
  Lines: mac_TextLines;
  I, K: Integer;
  Margin, ThisIndent: mac_ShortString;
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

function DefaultLinePredicate(const Line: mac_ShortString): Boolean;
begin
  DefaultLinePredicate := StripText(Line) <> '';
end;

{ str.splitlines(True) for the ASCII line boundaries. }
procedure SplitOnKeepEnds(const S: mac_ShortString; var Lines: mac_TextLines);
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
        if Lines.Count < mac_MaxTextLines then
        begin
          Lines.Data[Lines.Count] := Copy(S, Start, I - Start + 2);
          Lines.Count := Lines.Count + 1;
        end;
        I := I + 2;
        Start := I;
      end
      else
      begin
        if Lines.Count < mac_MaxTextLines then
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
      if Lines.Count < mac_MaxTextLines then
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
    if Lines.Count < mac_MaxTextLines then
    begin
      Lines.Data[Lines.Count] := Copy(S, Start, Length(S) - Start + 1);
      Lines.Count := Lines.Count + 1;
    end;
end;

function IndentCore(const Text, Prefix: mac_ShortString;
  AllLines: Boolean; Predicate: mac_LinePredicate): mac_ShortString;
var
  Lines: mac_TextLines;
  B: mac_TextBuffer;
  I: Integer;
  AddPrefix: Boolean;
  S: mac_ShortString;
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

procedure mac_Indent(const Text, Prefix: mac_ShortString;
  var S: mac_ShortString);
begin
  S := IndentCore(Text, Prefix, False, nil);
end;

procedure mac_IndentAll(const Text, Prefix: mac_ShortString;
  var S: mac_ShortString);
begin
  S := IndentCore(Text, Prefix, True, nil);
end;

procedure mac_IndentIf(const Text, Prefix: mac_ShortString;
  Predicate: mac_LinePredicate; var S: mac_ShortString);
begin
  S := IndentCore(Text, Prefix, False, Predicate);
end;

end.
