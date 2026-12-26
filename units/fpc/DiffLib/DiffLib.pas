unit DiffLib;

{ DiffLib - Free Pascal port of Python's difflib module.

  Translated from CPython Lib/difflib.py (3.12 branch tip, matching
  CPython 3.12.13): SequenceMatcher (chain_b with junk and popular
  purging, find_longest_match with junk extension, matching blocks,
  opcodes, grouped opcodes, ratio/quick_ratio/real_quick_ratio),
  get_close_matches, Differ (fancy_replace synch-point search,
  intraline '?' guides with _keep_original_ws), ndiff, restore,
  unified_diff, context_diff, diff_bytes, IS_LINE_JUNK,
  IS_CHARACTER_JUNK, _mdiff and HtmlDiff (make_table, make_file,
  tab expansion, line wrapping, context mode, next/previous anchors).

  FPC adaptations (documented in NOTICE):
    - Sequences are TStringArray of elements. A str in character
      mode (CreateStr, the character comparisons of Differ and
      get_close_matches) is split into UTF-8 code points, as Python
      iterates a str.
    - isjunk is a function pointer `function(const S: string): Boolean`
      (nil = None).
    - Generators (compare, ndiff, restore, unified_diff,
      context_diff) are materialised into arrays; _mdiff builds its
      rows eagerly with the same control flow.
    - find_longest_match's ahi/bhi None are -1.
    - HtmlDiff wrapcolumn None is 0; _default_prefix is the class
      variable THtmlDiff.DefaultPrefix. make_file's charset round
      trip (encode with xmlcharrefreplace, decode) knows utf-8, ascii
      and latin-1; other names raise EDiffLibLookupError.
    - diff_bytes takes the line-diff function and passes bytes
      through unchanged (the ASCII/surrogateescape round trip is the
      identity on Pascal byte strings). _check_types' TypeErrors
      cannot arise with typed arrays.
    - \s in IS_LINE_JUNK and str.isspace()/rstrip() use Python's
      whitespace set.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  EDiffLibError = class(EArgumentException);
  { LookupError (unknown charset in HtmlDiff.make_file) }
  EDiffLibLookupError = class(EArgumentException);

  TJunkFunc = function(const S: string): Boolean;

  TMatchRec = record
    A, B, Size: Integer;
  end;
  TMatchArray = array of TMatchRec;

  TOpCode = record
    Tag: string;
    I1, I2, J1, J2: Integer;
  end;
  TOpCodeArray = array of TOpCode;
  TGroupedOpCodes = array of TOpCodeArray;

  TSequenceMatcher = class
  private
    FA, FB: TStringArray;
    FIsJunk: TJunkFunc;
    FAutojunk: Boolean;
    { b2j: sorted distinct keys with index lists (junk/popular purged) }
    FB2JKeys: TStringArray;
    FB2JIdx: array of TIntArray;
    FBJunk: TStringArray;
    FBPopular: TStringArray;
    FFullKeys: TStringArray;      { sorted distinct of all b }
    FFullCounts: TIntArray;
    FFullReady: Boolean;
    FMatchingBlocks: TMatchArray;
    FMatchingReady: Boolean;
    FOpCodes: TOpCodeArray;
    FOpCodesReady: Boolean;
    procedure ChainB;
    function B2JIndexOf(const Elt: string): Integer;
    function FullIndexOf(const Elt: string): Integer;
    function IsBJunk(const Elt: string): Boolean;
    procedure EnsureFullCounts;
  public
    constructor Create(const A, B: TStringArray;
      IsJunk: TJunkFunc = nil; Autojunk: Boolean = True); reintroduce; overload;
    constructor CreateStr(const A, B: string;
      IsJunk: TJunkFunc = nil; Autojunk: Boolean = True); reintroduce; overload;
    procedure SetSeq1(const A: TStringArray);
    procedure SetSeq2(const B: TStringArray);
    procedure SetSeqs(const A, B: TStringArray);
    { ahi/bhi None is -1 }
    function FindLongestMatch(Alo: Integer = 0; Ahi: Integer = -1;
      Blo: Integer = 0; Bhi: Integer = -1): TMatchRec;
    function GetMatchingBlocks: TMatchArray;
    function GetOpCodes: TOpCodeArray;
    function GetGroupedOpCodes(N: Integer = 3): TGroupedOpCodes;
    function Ratio: Double;
    function QuickRatio: Double;
    function RealQuickRatio: Double;
    property Seq1: TStringArray read FA;
    property Seq2: TStringArray read FB;
    { bjunk / bpopular, in sorted order }
    property BJunk: TStringArray read FBJunk;
    property BPopular: TStringArray read FBPopular;
  end;

function IsCharJunk(const S: string): Boolean;
function GetCloseMatches(const Word: string;
  const Possibilities: array of string; N: Integer = 3;
  Cutoff: Double = 0.6): TStringArray;
function UnifiedDiff(const A, B: array of string;
  const FromFile: string = ''; const ToFile: string = '';
  const FromFileDate: string = ''; const ToFileDate: string = '';
  N: Integer = 3; const Lineterm: string = #10): TStringArray;

{ ---- Differ / ndiff / restore ---------------------------------------- }

type
  TDiffer = class
  private
    FOut: TStringArray;
    procedure Emit(const S: string);
    procedure Dump(const Tag: string; const X: TStringArray; Lo, Hi: Integer);
    procedure PlainReplace(const A: TStringArray; Alo, Ahi: Integer;
      const B: TStringArray; Blo, Bhi: Integer);
    procedure FancyReplace(const A: TStringArray; Alo, Ahi: Integer;
      const B: TStringArray; Blo, Bhi: Integer);
    procedure FancyHelper(const A: TStringArray; Alo, Ahi: Integer;
      const B: TStringArray; Blo, Bhi: Integer);
    procedure QFormat(const ALine, BLine: string; const ATags, BTags: string);
  public
    LineJunk: TJunkFunc;
    CharJunk: TJunkFunc;
    constructor Create(ALineJunk: TJunkFunc = nil; ACharJunk: TJunkFunc = nil);
    function Compare(const A, B: array of string): TStringArray;
  end;

function IsLineJunk(const Line: string): Boolean;
{ ndiff(a, b): linejunk None, charjunk IS_CHARACTER_JUNK. }
function NDiff(const A, B: array of string): TStringArray; overload;
function NDiff(const A, B: array of string;
  LineJunk, CharJunk: TJunkFunc): TStringArray; overload;
function Restore(const Delta: array of string; Which: Integer): TStringArray;

function ContextDiff(const A, B: array of string;
  const FromFile: string = ''; const ToFile: string = '';
  const FromFileDate: string = ''; const ToFileDate: string = '';
  N: Integer = 3; const Lineterm: string = #10): TStringArray;

type
  TLineDiffFunc = function(const A, B: array of string;
    const FromFile, ToFile, FromFileDate, ToFileDate: string;
    N: Integer; const Lineterm: string): TStringArray;

{ diff_bytes: Pascal strings already hold bytes, so the ASCII/
  surrogateescape round trip is the identity. }
function DiffBytes(DFunc: TLineDiffFunc; const A, B: array of string;
  const FromFile: string = ''; const ToFile: string = '';
  const FromFileDate: string = ''; const ToFileDate: string = '';
  N: Integer = 3; const Lineterm: string = #10): TStringArray;

{ ---- HtmlDiff --------------------------------------------------------- }

type
  THtmlDiff = class
  private
    FTabSize: Integer;
    FWrapColumn: Integer;
    FLineJunk: TJunkFunc;
    FCharJunk: TJunkFunc;
    FPrefix: array[0..1] of string;
    procedure MakePrefix;
  public
    { HtmlDiff._default_prefix (shared by every instance) }
    class var DefaultPrefix: Integer;
    { wrapcolumn None is 0. charjunk IS_CHARACTER_JUNK by default. }
    constructor Create(ATabSize: Integer = 8; AWrapColumn: Integer = 0); overload;
    constructor Create(ATabSize, AWrapColumn: Integer;
      ALineJunk, ACharJunk: TJunkFunc); overload;
    function MakeFile(const FromLines, ToLines: array of string;
      const FromDesc: string = ''; const ToDesc: string = '';
      Context: Boolean = False; NumLines: Integer = 5;
      const Charset: string = 'utf-8'): string;
    function MakeTable(const FromLines, ToLines: array of string;
      const FromDesc: string = ''; const ToDesc: string = '';
      Context: Boolean = False; NumLines: Integer = 5): string;
  end;

implementation

function MinInt(A, B: Integer): Integer;
begin
  if A < B then Result := A else Result := B;
end;

function MaxInt(A, B: Integer): Integer;
begin
  if A > B then Result := A else Result := B;
end;

type
  TIntArrayArray = array of TIntArray;

{ needed before its code, which follows further down }
function FilterKeep(const Keys: TStringArray;
  var IdxLists: TIntArrayArray; const Keep: array of Boolean): TStringArray; forward;

{ ch in " \t": a substring test, as in Python ('' is junk too). }
function IsCharJunk(const S: string): Boolean;
begin
  { a space, a tab or both together count as junk }
  Result := Pos(S, ' '#9) > 0;
  if S = '' then
    Result := True;
end;

function StrsToArray(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  { an open array cannot be kept, so copy it }
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

{ A str as a sequence of characters: one element per UTF-8 code
  point, as Python iterates a str. }
function Utf8Len(B: Byte): Integer;
begin
  { the first bits of a character tell its length in bytes }
  if B < $80 then
    Result := 1
  else if (B and $E0) = $C0 then
    Result := 2
  else if (B and $F0) = $E0 then
    Result := 3
  else if (B and $F8) = $F0 then
    Result := 4
  { a stray byte counts as a character of its own }
  else
    Result := 1;
end;

function CharsOf(const S: string): TStringArray;
var
  I, N, K: Integer;
begin
  Result := nil;
  { as many places as there can be at most }
  SetLength(Result, Length(S));
  I := 1;
  K := 0;
  while I <= Length(S) do
  begin
    N := Utf8Len(Ord(S[I]));
    { a character that is cut off at the end of the text }
    if I + N - 1 > Length(S) then
      N := Length(S) - I + 1;
    Result[K] := Copy(S, I, N);
    Inc(K);
    Inc(I, N);
  end;
  { give the unused places back }
  SetLength(Result, K);
end;

function ContainsStr(const A: array of string; const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(A) do
    if A[I] = S then
    begin
      Result := True;
      Exit;
    end;
end;

constructor TSequenceMatcher.Create(const A, B: TStringArray;
  IsJunk: TJunkFunc; Autojunk: Boolean);
begin
  inherited Create;
  FIsJunk := IsJunk;
  FAutojunk := Autojunk;
  FA := nil;
  FB := nil;
  { nothing has been worked out yet }
  FMatchingReady := False;
  FOpCodesReady := False;
  FFullReady := False;
  SetSeq1(A);
  { also builds the table of the elements of B }
  SetSeq2(B);
end;

constructor TSequenceMatcher.CreateStr(const A, B: string;
  IsJunk: TJunkFunc; Autojunk: Boolean);
begin
  inherited Create;
  FIsJunk := IsJunk;
  FAutojunk := Autojunk;
  FA := nil;
  FB := nil;
  FMatchingReady := False;
  FOpCodesReady := False;
  FFullReady := False;
  { a text is compared character by character }
  SetSeq1(CharsOf(A));
  SetSeq2(CharsOf(B));
end;

procedure TSequenceMatcher.SetSeq1(const A: TStringArray);
begin
  { the results for the old text are no longer valid }
  FA := Copy(A);
  { the table of B stays, so one B can be compared with many A }
  FMatchingReady := False;
  FOpCodesReady := False;
end;

procedure TSequenceMatcher.SetSeqs(const A, B: TStringArray);
begin
  SetSeq1(A);
  SetSeq2(B);
end;

procedure TSequenceMatcher.SetSeq2(const B: TStringArray);
begin
  FB := Copy(B);
  FMatchingReady := False;
  FOpCodesReady := False;
  FFullReady := False;
  { the table belongs to B, so build it anew }
  ChainB;
end;

function SortedInsertIndex(const Keys: TStringArray; const Elt: string;
  out Found: Boolean): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  { look by halves for the first key that is not smaller }
  Lo := 0;
  Hi := Length(Keys);
  while Lo < Hi do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Keys[Mid] < Elt then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  { only the exact text counts as found }
  Found := (Lo < Length(Keys)) and (Keys[Lo] = Elt);
  Result := Lo;
end;

procedure TSequenceMatcher.ChainB;
var
  I, Idx: Integer;
  Elt: string;
  Found: Boolean;
  N, NTest: Integer;
  Keys: TStringArray;
  IdxLists: TIntArrayArray;
  Keep: array of Boolean;
  J: Integer;
begin
  { Build b2j ignoring junk first (as CPython), keeping sorted keys. }
  Keys := nil;
  IdxLists := nil;
  for I := 0 to High(FB) do
  begin
    Elt := FB[I];
    Idx := SortedInsertIndex(Keys, Elt, Found);
    if not Found then
    begin
      { insert Elt at Idx in Keys and IdxLists }
      SetLength(Keys, Length(Keys) + 1);
      SetLength(IdxLists, Length(IdxLists) + 1);
      { make room for the new key }
      for J := High(Keys) downto Idx + 1 do
      begin
        Keys[J] := Keys[J - 1];
        IdxLists[J] := IdxLists[J - 1];
      end;
      Keys[Idx] := Elt;
      IdxLists[Idx] := nil;
    end;
    { one more place where this element occurs }
    SetLength(IdxLists[Idx], Length(IdxLists[Idx]) + 1);
    IdxLists[Idx][High(IdxLists[Idx])] := I;
  end;

  { Purge junk }
  FBJunk := nil;
  { without a function nothing is junk }
  if Assigned(FIsJunk) then
  begin
    for I := 0 to High(Keys) do
      { each different element is asked for only once }
      if FIsJunk(Keys[I]) then
      begin
        SetLength(FBJunk, Length(FBJunk) + 1);
        FBJunk[High(FBJunk)] := Keys[I];
      end;
    if Length(FBJunk) > 0 then
    begin
      { junk elements lose their entry in the table }
      SetLength(Keep, Length(Keys));
      for I := 0 to High(Keys) do
        Keep[I] := not ContainsStr(FBJunk, Keys[I]);
      Keys := FilterKeep(Keys, IdxLists, Keep);
    end;
  end;

  { Purge popular (autojunk) }
  FBPopular := nil;
  N := Length(FB);
  { only for long texts, as in Python }
  if FAutojunk and (N >= 200) then
  begin
    { more often than in 1 of 100 places means popular }
    NTest := N div 100 + 1;
    for I := 0 to High(Keys) do
      if Length(IdxLists[I]) > NTest then
      begin
        SetLength(FBPopular, Length(FBPopular) + 1);
        FBPopular[High(FBPopular)] := Keys[I];
      end;
    if Length(FBPopular) > 0 then
    begin
      SetLength(Keep, Length(Keys));
      for I := 0 to High(Keys) do
        Keep[I] := not ContainsStr(FBPopular, Keys[I]);
      Keys := FilterKeep(Keys, IdxLists, Keep);
    end;
  end;

  { the keys and their places belong together by index }
  FB2JKeys := Keys;
  FB2JIdx := IdxLists;
end;

function FilterKeep(const Keys: TStringArray;
  var IdxLists: TIntArrayArray; const Keep: array of Boolean): TStringArray;
var
  I, W: Integer;
  NewIdx: TIntArrayArray;
begin
  Result := nil;
  NewIdx := nil;
  { keep the order, so the keys stay sorted }
  for I := 0 to High(Keys) do
    if Keep[I] then
    begin
      SetLength(Result, Length(Result) + 1);
      SetLength(NewIdx, Length(NewIdx) + 1);
      W := High(Result);
      Result[W] := Keys[I];
      NewIdx[W] := IdxLists[I];
    end;
  IdxLists := NewIdx;
end;

{ -1: the element is not in B, or it is junk or popular }
function TSequenceMatcher.B2JIndexOf(const Elt: string): Integer;
var
  Found: Boolean;
begin
  { the keys are sorted }
  Result := SortedInsertIndex(FB2JKeys, Elt, Found);
  if not Found then
    Result := -1;
end;

function TSequenceMatcher.FullIndexOf(const Elt: string): Integer;
var
  Found: Boolean;
begin
  Result := -1;
  { the table is only made for QuickRatio }
  if not FFullReady then
    Exit;
  Result := SortedInsertIndex(FFullKeys, Elt, Found);
  if not Found then
    Result := -1;
end;

function TSequenceMatcher.IsBJunk(const Elt: string): Boolean;
begin
  Result := ContainsStr(FBJunk, Elt);
end;

procedure TSequenceMatcher.EnsureFullCounts;
var
  I, Idx: Integer;
  Elt: string;
  Found: Boolean;
  J: Integer;
begin
  { once is enough for one B }
  if FFullReady then
    Exit;
  FFullKeys := nil;
  FFullCounts := nil;
  { count all elements of B, also junk and popular ones }
  for I := 0 to High(FB) do
  begin
    Elt := FB[I];
    Idx := SortedInsertIndex(FFullKeys, Elt, Found);
    if not Found then
    begin
      SetLength(FFullKeys, Length(FFullKeys) + 1);
      SetLength(FFullCounts, Length(FFullCounts) + 1);
      { make room for the new key }
      for J := High(FFullKeys) downto Idx + 1 do
      begin
        FFullKeys[J] := FFullKeys[J - 1];
        FFullCounts[J] := FFullCounts[J - 1];
      end;
      FFullKeys[Idx] := Elt;
      FFullCounts[Idx] := 0;
    end;
    Inc(FFullCounts[Idx]);
  end;
  FFullReady := True;
end;

function TSequenceMatcher.FindLongestMatch(Alo, Ahi, Blo, Bhi: Integer): TMatchRec;
var
  BestI, BestJ, BestSize: Integer;
  I, J, K, Idx, PrevIdx, CurrIdx: Integer;
  PrevLen, CurrLen: array[0..1] of TIntArray;
  PrevGen, CurrGen: array[0..1] of TIntArray;
  ZI: Integer;
  Tmp: TIntArray;
  Idxs: TIntArray;
begin
  { -1 stands for "up to the end" }
  if Ahi < 0 then
    Ahi := Length(FA);
  if Bhi < 0 then
    Bhi := Length(FB);
  { without any match the result is the beginning with size 0 }
  BestI := Alo;
  BestJ := Blo;
  BestSize := 0;

  { for each place in B: how long is the match that ends there }
  for ZI := 0 to 1 do
  begin
    PrevLen[ZI] := nil;
    CurrLen[ZI] := nil;
    PrevGen[ZI] := nil;
    CurrGen[ZI] := nil;
  end;
  SetLength(PrevLen[0], Length(FB));
  SetLength(PrevLen[1], Length(FB));
  SetLength(CurrLen[0], Length(FB));
  SetLength(CurrLen[1], Length(FB));
  { and for which line of A that length was noted }
  SetLength(PrevGen[0], Length(FB));
  SetLength(PrevGen[1], Length(FB));
  SetLength(CurrGen[0], Length(FB));
  SetLength(CurrGen[1], Length(FB));
  for J := 0 to High(FB) do
  begin
    { -2 is no line, not even the one before the first }
    PrevGen[0][J] := -2;
    PrevGen[1][J] := -2;
    PrevLen[0][J] := 0;
    PrevLen[1][J] := 0;
  end;
  PrevIdx := 0;
  CurrIdx := 1;

  for I := Alo to Ahi - 1 do
  begin
    { forget the lengths of two lines ago }
    for J := 0 to High(FB) do
      CurrGen[CurrIdx][J] := -2;
    { where does this element occur in B }
    Idx := B2JIndexOf(FA[I]);
    if Idx >= 0 then
    begin
      Idxs := FB2JIdx[Idx];
      for J := 0 to High(Idxs) do
      begin
        K := Idxs[J];
        { the places are in ascending order }
        if K < Blo then
          Continue;
        if K >= Bhi then
          Break;
        { one longer than the match that ended just before }
        if (K > 0) and (PrevGen[PrevIdx][K - 1] = I - 1) then
          CurrLen[CurrIdx][K] := PrevLen[PrevIdx][K - 1] + 1
        else
          CurrLen[CurrIdx][K] := 1;
        CurrGen[CurrIdx][K] := I;
        { only a longer match wins, so the earliest one is kept }
        if CurrLen[CurrIdx][K] > BestSize then
        begin
          BestSize := CurrLen[CurrIdx][K];
          BestI := I - BestSize + 1;
          BestJ := K - BestSize + 1;
        end;
      end;
    end;
    { the lengths of this line are those of the last one from now on }
    Tmp := PrevLen[PrevIdx]; PrevLen[PrevIdx] := CurrLen[CurrIdx]; CurrLen[CurrIdx] := Tmp;
    Tmp := PrevGen[PrevIdx]; PrevGen[PrevIdx] := CurrGen[CurrIdx]; CurrGen[CurrIdx] := Tmp;
  end;

  { Extend by non-junk }
  { to the left, over elements that are popular but no junk }
  while (BestI > Alo) and (BestJ > Blo) and
        not IsBJunk(FB[BestJ - 1]) and (FA[BestI - 1] = FB[BestJ - 1]) do
  begin
    Dec(BestI);
    Dec(BestJ);
    Inc(BestSize);
  end;
  { and to the right }
  while (BestI + BestSize < Ahi) and (BestJ + BestSize < Bhi) and
        not IsBJunk(FB[BestJ + BestSize]) and
        (FA[BestI + BestSize] = FB[BestJ + BestSize]) do
    Inc(BestSize);

  { Extend by junk }
  { then over junk that is equal on both sides }
  while (BestI > Alo) and (BestJ > Blo) and
        IsBJunk(FB[BestJ - 1]) and (FA[BestI - 1] = FB[BestJ - 1]) do
  begin
    Dec(BestI);
    Dec(BestJ);
    Inc(BestSize);
  end;
  while (BestI + BestSize < Ahi) and (BestJ + BestSize < Bhi) and
        IsBJunk(FB[BestJ + BestSize]) and
        (FA[BestI + BestSize] = FB[BestJ + BestSize]) do
    Inc(BestSize);

  Result.A := BestI;
  Result.B := BestJ;
  Result.Size := BestSize;
end;

{ a part of A and a part of B that still have to be compared }
type
  TBlockRect = record
    Alo, Ahi, Blo, Bhi: Integer;
  end;

function MatchLess(const X, Y: TMatchRec): Boolean;
begin
  { the order of a tuple: A, then B, then the size }
  if X.A <> Y.A then
    Result := X.A < Y.A
  else if X.B <> Y.B then
    Result := X.B < Y.B
  else
    Result := X.Size < Y.Size;
end;

procedure SortMatches(var A: TMatchArray);
var
  I, J: Integer;
  Tmp: TMatchRec;
begin
  { a simple sort, for the list of the blocks }
  for I := 0 to High(A) do
    for J := I + 1 to High(A) do
      if MatchLess(A[J], A[I]) then
      begin
        Tmp := A[I];
        A[I] := A[J];
        A[J] := Tmp;
      end;
end;

function TSequenceMatcher.GetMatchingBlocks: TMatchArray;
var
  Queue: array of TBlockRect;
  Blocks: TMatchArray;
  R: TBlockRect;
  M: TMatchRec;
  I1, J1, K1, I2, J2, K2: Integer;
  NonAdjacent: TMatchArray;
  La, Lb: Integer;
begin
  { worked out before }
  if FMatchingReady then
  begin
    Result := FMatchingBlocks;
    Exit;
  end;
  La := Length(FA);
  Lb := Length(FB);
  { a list of work in place of a recursion }
  SetLength(Queue, 1);
  Queue[0].Alo := 0;
  Queue[0].Ahi := La;
  Queue[0].Blo := 0;
  Queue[0].Bhi := Lb;
  Blocks := nil;
  while Length(Queue) > 0 do
  begin
    { take the last part of the list }
    R := Queue[High(Queue)];
    SetLength(Queue, Length(Queue) - 1);
    M := FindLongestMatch(R.Alo, R.Ahi, R.Blo, R.Bhi);
    { no match means nothing to do for this part }
    if M.Size > 0 then
    begin
      SetLength(Blocks, Length(Blocks) + 1);
      Blocks[High(Blocks)] := M;
      { what lies before the match in both texts }
      if (R.Alo < M.A) and (R.Blo < M.B) then
      begin
        SetLength(Queue, Length(Queue) + 1);
        Queue[High(Queue)].Alo := R.Alo;
        Queue[High(Queue)].Ahi := M.A;
        Queue[High(Queue)].Blo := R.Blo;
        Queue[High(Queue)].Bhi := M.B;
      end;
      { what lies after the match in both texts }
      if (M.A + M.Size < R.Ahi) and (M.B + M.Size < R.Bhi) then
      begin
        SetLength(Queue, Length(Queue) + 1);
        Queue[High(Queue)].Alo := M.A + M.Size;
        Queue[High(Queue)].Ahi := R.Ahi;
        Queue[High(Queue)].Blo := M.B + M.Size;
        Queue[High(Queue)].Bhi := R.Bhi;
      end;
    end;
  end;
  SortMatches(Blocks);

  { the block that is being put together }
  I1 := 0;
  J1 := 0;
  K1 := 0;
  NonAdjacent := nil;
  for I2 := 0 to High(Blocks) do
  begin
    K2 := Blocks[I2].Size;
    J2 := Blocks[I2].B;
    { I2 is loop index; use block fields directly below }
    { follows without a gap, so join the two }
    if (I1 + K1 = Blocks[I2].A) and (J1 + K1 = J2) then
      Inc(K1, K2)
    else
    begin
      { the last block is complete }
      if K1 > 0 then
      begin
        SetLength(NonAdjacent, Length(NonAdjacent) + 1);
        NonAdjacent[High(NonAdjacent)].A := I1;
        NonAdjacent[High(NonAdjacent)].B := J1;
        NonAdjacent[High(NonAdjacent)].Size := K1;
      end;
      I1 := Blocks[I2].A;
      J1 := J2;
      K1 := K2;
    end;
  end;
  { the block that was still open }
  if K1 > 0 then
  begin
    SetLength(NonAdjacent, Length(NonAdjacent) + 1);
    NonAdjacent[High(NonAdjacent)].A := I1;
    NonAdjacent[High(NonAdjacent)].B := J1;
    NonAdjacent[High(NonAdjacent)].Size := K1;
  end;
  { an empty block at the very end closes the list }
  SetLength(NonAdjacent, Length(NonAdjacent) + 1);
  NonAdjacent[High(NonAdjacent)].A := La;
  NonAdjacent[High(NonAdjacent)].B := Lb;
  NonAdjacent[High(NonAdjacent)].Size := 0;

  FMatchingBlocks := NonAdjacent;
  FMatchingReady := True;
  Result := FMatchingBlocks;
end;

function TSequenceMatcher.GetOpCodes: TOpCodeArray;
var
  Blocks: TMatchArray;
  I, J, B: Integer;
  Tag: string;
  M: TMatchRec;
begin
  { worked out before }
  if FOpCodesReady then
  begin
    Result := FOpCodes;
    Exit;
  end;
  Blocks := GetMatchingBlocks;
  { how far both texts are dealt with }
  I := 0;
  J := 0;
  FOpCodes := nil;
  for B := 0 to High(Blocks) do
  begin
    M := Blocks[B];
    Tag := '';
    { what lies between the last block and this one }
    if (I < M.A) and (J < M.B) then
      Tag := 'replace'
    else if I < M.A then
      Tag := 'delete'
    else if J < M.B then
      Tag := 'insert';
    if Tag <> '' then
    begin
      SetLength(FOpCodes, Length(FOpCodes) + 1);
      FOpCodes[High(FOpCodes)].Tag := Tag;
      FOpCodes[High(FOpCodes)].I1 := I;
      FOpCodes[High(FOpCodes)].I2 := M.A;
      FOpCodes[High(FOpCodes)].J1 := J;
      FOpCodes[High(FOpCodes)].J2 := M.B;
    end;
    { behind the block in both texts }
    I := M.A + M.Size;
    J := M.B + M.Size;
    { the last block is empty }
    if M.Size > 0 then
    begin
      SetLength(FOpCodes, Length(FOpCodes) + 1);
      FOpCodes[High(FOpCodes)].Tag := 'equal';
      FOpCodes[High(FOpCodes)].I1 := M.A;
      FOpCodes[High(FOpCodes)].I2 := I;
      FOpCodes[High(FOpCodes)].J1 := M.B;
      FOpCodes[High(FOpCodes)].J2 := J;
    end;
  end;
  FOpCodesReady := True;
  Result := FOpCodes;
end;

function TSequenceMatcher.GetGroupedOpCodes(N: Integer): TGroupedOpCodes;
var
  Codes: TOpCodeArray;
  Group: TOpCodeArray;
  I, NN: Integer;
  Tag: string;
  I1, I2, J1, J2: Integer;
begin
  { the same array as in the object, as in Python }
  Codes := GetOpCodes;
  { two empty texts }
  if Length(Codes) = 0 then
  begin
    SetLength(Codes, 1);
    Codes[0].Tag := 'equal';
    Codes[0].I1 := 0;
    Codes[0].I2 := 1;
    Codes[0].J1 := 0;
    Codes[0].J2 := 1;
  end;
  { cut the equal lines at the beginning down to N }
  if Codes[0].Tag = 'equal' then
  begin
    Codes[0].I1 := MaxInt(Codes[0].I1, Codes[0].I2 - N);
    Codes[0].J1 := MaxInt(Codes[0].J1, Codes[0].J2 - N);
  end;
  { and those at the end }
  if Codes[High(Codes)].Tag = 'equal' then
  begin
    Codes[High(Codes)].I2 := MinInt(Codes[High(Codes)].I2, Codes[High(Codes)].I1 + N);
    Codes[High(Codes)].J2 := MinInt(Codes[High(Codes)].J2, Codes[High(Codes)].J1 + N);
  end;
  NN := N + N;
  Group := nil;
  Result := nil;
  for I := 0 to High(Codes) do
  begin
    Tag := Codes[I].Tag;
    I1 := Codes[I].I1;
    I2 := Codes[I].I2;
    J1 := Codes[I].J1;
    J2 := Codes[I].J2;
    { a long equal part ends one group and begins the next }
    if (Tag = 'equal') and (I2 - I1 > NN) then
    begin
      SetLength(Group, Length(Group) + 1);
      Group[High(Group)].Tag := Tag;
      Group[High(Group)].I1 := I1;
      { the first N lines still belong to the old group }
      Group[High(Group)].I2 := MinInt(I2, I1 + N);
      Group[High(Group)].J1 := J1;
      Group[High(Group)].J2 := MinInt(J2, J1 + N);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Group;
      Group := nil;
      { the last N lines belong to the new one }
      I1 := MaxInt(I1, I2 - N);
      J1 := MaxInt(J1, J2 - N);
    end;
    SetLength(Group, Length(Group) + 1);
    Group[High(Group)].Tag := Tag;
    Group[High(Group)].I1 := I1;
    Group[High(Group)].I2 := I2;
    Group[High(Group)].J1 := J1;
    Group[High(Group)].J2 := J2;
  end;
  { a group without any change is not wanted }
  if (Length(Group) > 0) and
     not ((Length(Group) = 1) and (Group[0].Tag = 'equal')) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Group;
  end;
end;

function CalcRatio(Matches, Total: Integer): Double;
begin
  { two empty texts are the same }
  if Total > 0 then
    Result := Double(Matches) * 2.0 / Double(Total)
  else
    Result := 1.0;
end;

function TSequenceMatcher.Ratio: Double;
var
  Blocks: TMatchArray;
  I, Matches: Integer;
begin
  { twice the number of equal elements by the number of all }
  Blocks := GetMatchingBlocks;
  Matches := 0;
  for I := 0 to High(Blocks) do
    Matches := Matches + Blocks[I].Size;
  Result := CalcRatio(Matches, Length(FA) + Length(FB));
end;

function TSequenceMatcher.QuickRatio: Double;
var
  Avail: TIntArray;
  I, Idx, Matches, Numb: Integer;
begin
  EnsureFullCounts;
  { how many of each element are still left in B }
  Avail := Copy(FFullCounts);
  Matches := 0;
  for I := 0 to High(FA) do
  begin
    Idx := FullIndexOf(FA[I]);
    if Idx < 0 then
      Continue;
    { counts equal elements without regard to their order }
    Numb := Avail[Idx];
    Dec(Avail[Idx]);
    if Numb > 0 then
      Inc(Matches);
  end;
  Result := CalcRatio(Matches, Length(FA) + Length(FB));
end;

function TSequenceMatcher.RealQuickRatio: Double;
var
  MinLen: Integer;
begin
  { there cannot be more equal elements than the shorter text has }
  MinLen := Length(FA);
  if Length(FB) < MinLen then
    MinLen := Length(FB);
  Result := CalcRatio(MinLen, Length(FA) + Length(FB));
end;

function GetCloseMatches(const Word: string;
  const Possibilities: array of string; N: Integer; Cutoff: Double): TStringArray;
type
  TScore = record
    Score: Double;
    Word: string;
  end;
var
  Results: array of TScore;
  M: TSequenceMatcher;
  I, J, Take: Integer;
  Score: Double;
  Tmp: TScore;
begin
  { the same checks as in Python }
  if not (N > 0) then
    raise EDiffLibError.CreateFmt('n must be > 0: %d', [N]);
  if not ((Cutoff >= 0.0) and (Cutoff <= 1.0)) then
    raise EDiffLibError.Create('cutoff must be in [0.0, 1.0]: ' +
      PythonFloatRepr(Cutoff));
  Results := nil;
  { the word is B, so its table is built only once }
  M := TSequenceMatcher.CreateStr('', Word);
  try
    for I := 0 to High(Possibilities) do
    begin
      M.SetSeq1(CharsOf(Possibilities[I]));
      { the quick limits first, they save most of the work }
      if (M.RealQuickRatio >= Cutoff) and (M.QuickRatio >= Cutoff) then
      begin
        Score := M.Ratio;
        if Score >= Cutoff then
        begin
          SetLength(Results, Length(Results) + 1);
          Results[High(Results)].Score := Score;
          Results[High(Results)].Word := Possibilities[I];
        end;
      end;
    end;
  finally
    M.Free;
  end;
  { nlargest by (score, word) tuple order: score desc, word desc }
  for I := 0 to High(Results) do
    for J := I + 1 to High(Results) do
      if (Results[J].Score > Results[I].Score) or
         ((Results[J].Score = Results[I].Score) and
          (Results[J].Word > Results[I].Word)) then
      begin
        Tmp := Results[I];
        Results[I] := Results[J];
        Results[J] := Tmp;
      end;
  { only the best N }
  Take := N;
  if Length(Results) < Take then
    Take := Length(Results);
  Result := nil;
  SetLength(Result, Take);
  for I := 0 to Take - 1 do
    Result[I] := Results[I].Word;
end;

function FormatRangeUnified(Start, Stop: Integer): string;
var
  Beginning, Length_: Integer;
begin
  { lines count from 1 }
  Beginning := Start + 1;
  Length_ := Stop - Start;
  { a single line needs no length }
  if Length_ = 1 then
  begin
    Result := IntToStr(Beginning);
    Exit;
  end;
  { an empty range names the line before it }
  if Length_ = 0 then
    Dec(Beginning);
  Result := IntToStr(Beginning) + ',' + IntToStr(Length_);
end;

function UnifiedDiff(const A, B: array of string;
  const FromFile, ToFile, FromFileDate, ToFileDate: string;
  N: Integer; const Lineterm: string): TStringArray;
var
  M: TSequenceMatcher;
  Groups: TGroupedOpCodes;
  GI, OI, I: Integer;
  Started: Boolean;
  FromDatePart, ToDatePart: string;
  First, Last: TOpCode;

  procedure Emit(const S: string);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := S;
  end;

begin
  Result := nil;
  M := TSequenceMatcher.Create(StrsToArray(A), StrsToArray(B));
  try
    Groups := M.GetGroupedOpCodes(N);
    { the names of the files only if there is a difference }
    Started := False;
    for GI := 0 to High(Groups) do
    begin
      if not Started then
      begin
        Started := True;
        FromDatePart := '';
        ToDatePart := '';
        { the date follows after a tab }
        if FromFileDate <> '' then
          FromDatePart := #9 + FromFileDate;
        if ToFileDate <> '' then
          ToDatePart := #9 + ToFileDate;
        Emit('--- ' + FromFile + FromDatePart + Lineterm);
        Emit('+++ ' + ToFile + ToDatePart + Lineterm);
      end;
      { the range goes from the first to the last part of the group }
      First := Groups[GI][0];
      Last := Groups[GI][High(Groups[GI])];
      Emit('@@ -' + FormatRangeUnified(First.I1, Last.I2) + ' +' +
        FormatRangeUnified(First.J1, Last.J2) + ' @@' + Lineterm);
      for OI := 0 to High(Groups[GI]) do
      begin
        { lines that are the same }
        if Groups[GI][OI].Tag = 'equal' then
        begin
          for I := Groups[GI][OI].I1 to Groups[GI][OI].I2 - 1 do
            Emit(' ' + A[I]);
          Continue;
        end;
        { first the old lines, then the new ones }
        if (Groups[GI][OI].Tag = 'replace') or (Groups[GI][OI].Tag = 'delete') then
          for I := Groups[GI][OI].I1 to Groups[GI][OI].I2 - 1 do
            Emit('-' + A[I]);
        if (Groups[GI][OI].Tag = 'replace') or (Groups[GI][OI].Tag = 'insert') then
          for I := Groups[GI][OI].J1 to Groups[GI][OI].J2 - 1 do
            Emit('+' + B[I]);
      end;
    end;
  finally
    M.Free;
  end;
end;


{ ---- helpers for str semantics --------------------------------------- }

function JoinChars(const C: TStringArray; Lo, Hi: Integer): string;
var
  I: Integer;
begin
  Result := '';
  { limits outside of the text are allowed, as in Python }
  if Lo < 0 then
    Lo := 0;
  if Hi > Length(C) then
    Hi := Length(C);
  for I := Lo to Hi - 1 do
    Result := Result + C[I];
end;

function CodePointOf(const Ch: string): LongWord;
var
  N, K: Integer;
begin
  if Ch = '' then
    Exit(0);
  N := Length(Ch);
  { the first byte holds some bits, each other one six more }
  case N of
    1: Exit(Ord(Ch[1]));
    2: Result := Ord(Ch[1]) and $1F;
    3: Result := Ord(Ch[1]) and $0F;
  else
    Result := Ord(Ch[1]) and $07;
  end;
  for K := 2 to N do
    Result := (Result shl 6) or (Ord(Ch[K]) and $3F);
end;

{ str.isspace() for one character }
function IsSpaceChar(const Ch: string): Boolean;
var
  CP: LongWord;
begin
  CP := CodePointOf(Ch);
  case CP of
    { the characters of Unicode that count as white space }
    $09..$0D, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029,
    $202F, $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

{ str.rstrip() }
function PyRStrip(const S: string): string;
var
  C: TStringArray;
  E: Integer;
begin
  C := CharsOf(S);
  E := Length(C);
  { whole characters, since some spaces take several bytes }
  while (E > 0) and IsSpaceChar(C[E - 1]) do
    Dec(E);
  Result := JoinChars(C, 0, E);
end;

function StrsOf(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

procedure AppendStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ ---- IS_LINE_JUNK ----------------------------------------------------- }

{ re.compile(r"\s*(?:#\s*)?$").match(line) is not None }
function IsLineJunk(const Line: string): Boolean;
var
  C: TStringArray;
  I, N: Integer;
begin
  C := CharsOf(Line);
  N := Length(C);
  I := 0;
  { white space, then maybe one # and more white space }
  while (I < N) and IsSpaceChar(C[I]) do
    Inc(I);
  if (I < N) and (C[I] = '#') then
  begin
    Inc(I);
    while (I < N) and IsSpaceChar(C[I]) do
      Inc(I);
  end;
  { $ also matches before a final newline; \s* has taken it. }
  Result := (I = N) or ((I = N - 1) and (C[I] = #10));
end;

{ ---- Differ ----------------------------------------------------------- }

{ _keep_original_ws }
function KeepOriginalWs(const S, TagS: string): string;
var
  SC, TC: TStringArray;
  I: Integer;
begin
  SC := CharsOf(S);
  TC := CharsOf(TagS);
  Result := '';
  { where the marks have a space, keep the tab of the line }
  for I := 0 to MinInt(Length(SC), Length(TC)) - 1 do
    if (TC[I] = ' ') and IsSpaceChar(SC[I]) then
      Result := Result + SC[I]
    else
      Result := Result + TC[I];
end;

constructor TDiffer.Create(ALineJunk, ACharJunk: TJunkFunc);
begin
  inherited Create;
  { nil: nothing is junk }
  LineJunk := ALineJunk;
  CharJunk := ACharJunk;
end;

procedure TDiffer.Emit(const S: string);
begin
  AppendStr(FOut, S);
end;

function TDiffer.Compare(const A, B: array of string): TStringArray;
var
  AA, BB: TStringArray;
  Cruncher: TSequenceMatcher;
  Ops: TOpCodeArray;
  K: Integer;
begin
  FOut := nil;
  AA := StrsOf(A);
  BB := StrsOf(B);
  Cruncher := TSequenceMatcher.Create(AA, BB, LineJunk);
  try
    Ops := Cruncher.GetOpCodes;
  finally
    Cruncher.Free;
  end;
  { each part of the comparison in its own way }
  for K := 0 to High(Ops) do
    with Ops[K] do
      { lines that changed: look for similar pairs }
      if Tag = 'replace' then
        FancyReplace(AA, I1, I2, BB, J1, J2)
      else if Tag = 'delete' then
        Dump('-', AA, I1, I2)
      else if Tag = 'insert' then
        Dump('+', BB, J1, J2)
      else if Tag = 'equal' then
        Dump(' ', AA, I1, I2)
      else
        raise EDiffLibError.CreateFmt('unknown tag %s', [Tag]);
  { give the list away, so that the object holds none }
  Result := FOut;
  FOut := nil;
end;

procedure TDiffer.Dump(const Tag: string; const X: TStringArray; Lo, Hi: Integer);
var
  I: Integer;
begin
  { the tag, a space and the line }
  for I := Lo to Hi - 1 do
    Emit(Tag + ' ' + X[I]);
end;

procedure TDiffer.PlainReplace(const A: TStringArray; Alo, Ahi: Integer;
  const B: TStringArray; Blo, Bhi: Integer);
begin
  Assert((Alo < Ahi) and (Blo < Bhi));
  { dump the shorter block first -- reduces the burden on short-term
    memory if the blocks are of very different sizes }
  if Bhi - Blo < Ahi - Alo then
  begin
    Dump('+', B, Blo, Bhi);
    Dump('-', A, Alo, Ahi);
  end
  else
  begin
    Dump('-', A, Alo, Ahi);
    Dump('+', B, Blo, Bhi);
  end;
end;

procedure TDiffer.FancyReplace(const A: TStringArray; Alo, Ahi: Integer;
  const B: TStringArray; Blo, Bhi: Integer);
var
  BestRatio, Cutoff, R: Double;
  Cruncher: TSequenceMatcher;
  HasEq: Boolean;
  EqI, EqJ, BestI, BestJ, I, J, K, La, Lb: Integer;
  Bj, Ai, AElt, BElt, ATags, BTags: string;
  Ops: TOpCodeArray;
begin
  { don't synch up unless the lines have a similarity score of at
    least cutoff; best_ratio tracks the best score seen so far }
  BestRatio := 0.74;
  Cutoff := 0.75;
  BestI := 0;
  BestJ := 0;
  Cruncher := TSequenceMatcher.Create(nil, nil, CharJunk);
  try
    HasEq := False;  { 1st indices of equal lines (if any) }
    EqI := 0;
    EqJ := 0;

    { search for the pair that matches best without being identical
      (identical lines must be junk lines, & we don't want to synch up
      on junk -- unless we have to) }
    for J := Blo to Bhi - 1 do
    begin
      Bj := B[J];
      Cruncher.SetSeq2(CharsOf(Bj));
      for I := Alo to Ahi - 1 do
      begin
        Ai := A[I];
        if Ai = Bj then
        begin
          if not HasEq then
          begin
            HasEq := True;
            EqI := I;
            EqJ := J;
          end;
          Continue;
        end;
        Cruncher.SetSeq1(CharsOf(Ai));
        { computing similarity is expensive, so use the quick upper
          bounds first -- have seen this speed up messy compares by a
          factor of 3 }
        if (Cruncher.RealQuickRatio > BestRatio) and
          (Cruncher.QuickRatio > BestRatio) then
        begin
          R := Cruncher.Ratio;
          if R > BestRatio then
          begin
            BestRatio := R;
            BestI := I;
            BestJ := J;
          end;
        end;
      end;
    end;
    if BestRatio < Cutoff then
    begin
      { no non-identical "pretty close" pair }
      if not HasEq then
      begin
        { no identical pair either -- treat it as a straight replace }
        PlainReplace(A, Alo, Ahi, B, Blo, Bhi);
        Exit;
      end;
      { no close pair, but an identical pair -- synch up on that }
      BestI := EqI;
      BestJ := EqJ;
      BestRatio := 1.0;
    end
    else
      { there's a close pair, so forget the identical pair (if any) }
      HasEq := False;

    { a[best_i] very similar to b[best_j]; eqi is None iff they're
      not identical }

    { pump out diffs from before the synch point }
    FancyHelper(A, Alo, BestI, B, Blo, BestJ);

    { do intraline marking on the synch pair }
    AElt := A[BestI];
    BElt := B[BestJ];
    if not HasEq then
    begin
      { pump out a '-', '?', '+', '?' quad for the synched lines }
      ATags := '';
      BTags := '';
      Cruncher.SetSeqs(CharsOf(AElt), CharsOf(BElt));
      Ops := Cruncher.GetOpCodes;
      for K := 0 to High(Ops) do
        with Ops[K] do
        begin
          La := I2 - I1;
          Lb := J2 - J1;
          if Tag = 'replace' then
          begin
            ATags := ATags + StringOfChar('^', La);
            BTags := BTags + StringOfChar('^', Lb);
          end
          else if Tag = 'delete' then
            ATags := ATags + StringOfChar('-', La)
          else if Tag = 'insert' then
            BTags := BTags + StringOfChar('+', Lb)
          else if Tag = 'equal' then
          begin
            ATags := ATags + StringOfChar(' ', La);
            BTags := BTags + StringOfChar(' ', Lb);
          end
          else
            raise EDiffLibError.CreateFmt('unknown tag %s', [Tag]);
        end;
      QFormat(AElt, BElt, ATags, BTags);
    end
    else
      { the synch pair is identical }
      Emit('  ' + AElt);

    { pump out diffs from after the synch point }
    FancyHelper(A, BestI + 1, Ahi, B, BestJ + 1, Bhi);
  finally
    Cruncher.Free;
  end;
end;

procedure TDiffer.FancyHelper(const A: TStringArray; Alo, Ahi: Integer;
  const B: TStringArray; Blo, Bhi: Integer);
begin
  { lines on both sides, or only on one }
  if Alo < Ahi then
  begin
    if Blo < Bhi then
      FancyReplace(A, Alo, Ahi, B, Blo, Bhi)
    else
      Dump('-', A, Alo, Ahi);
  end
  else if Blo < Bhi then
    Dump('+', B, Blo, Bhi);
end;

procedure TDiffer.QFormat(const ALine, BLine: string; const ATags, BTags: string);
var
  AT, BT: string;
begin
  AT := PyRStrip(KeepOriginalWs(ALine, ATags));
  { marks without anything visible are left out }
  BT := PyRStrip(KeepOriginalWs(BLine, BTags));
  Emit('- ' + ALine);
  { the lines with marks need a line feed of their own }
  if AT <> '' then
    Emit('? ' + AT + #10);
  Emit('+ ' + BLine);
  if BT <> '' then
    Emit('? ' + BT + #10);
end;

function NDiff(const A, B: array of string): TStringArray;
begin
  { only blanks and tabs are junk, no lines }
  Result := NDiff(A, B, nil, @IsCharJunk);
end;

function NDiff(const A, B: array of string;
  LineJunk, CharJunk: TJunkFunc): TStringArray;
var
  D: TDiffer;
begin
  D := TDiffer.Create(LineJunk, CharJunk);
  try
    Result := D.Compare(A, B);
  finally
    D.Free;
  end;
end;

function Restore(const Delta: array of string; Which: Integer): TStringArray;
var
  Tag, P: string;
  I: Integer;
begin
  case Which of
    { the lines with this tag belong to the wanted text }
    1: Tag := '- ';
    2: Tag := '+ ';
  else
    raise EDiffLibError.CreateFmt(
      'unknown delta choice (must be 1 or 2): %d', [Which]);
  end;
  Result := nil;
  for I := 0 to High(Delta) do
  begin
    P := Copy(Delta[I], 1, 2);
    { lines with two blanks belong to both }
    if (P = '  ') or (P = Tag) then
      { the line without its tag }
      AppendStr(Result, Copy(Delta[I], 3, High(Integer)));
  end;
end;

{ ---- context_diff / diff_bytes --------------------------------------- }

function FormatRangeContext(Start, Stop: Integer): string;
var
  Beginning, Len: Integer;
begin
  Beginning := Start + 1;  { lines start numbering with one }
  Len := Stop - Start;
  if Len = 0 then
    Dec(Beginning);  { empty ranges begin at line just before the range }
  { one line needs no end }
  if Len <= 1 then
    Result := IntToStr(Beginning)
  else
    { differs from the unified format: the last line, not the count }
    Result := IntToStr(Beginning) + ',' + IntToStr(Beginning + Len - 1);
end;

function ContextPrefix(const Tag: string): string;
begin
  if Tag = 'insert' then
    Result := '+ '
  else if Tag = 'delete' then
    Result := '- '
  else if Tag = 'replace' then
    { a changed line is marked on both sides }
    Result := '! '
  else
    Result := '  ';
end;

function ContextDiff(const A, B: array of string;
  const FromFile, ToFile, FromFileDate, ToFileDate: string;
  N: Integer; const Lineterm: string): TStringArray;
var
  M: TSequenceMatcher;
  Groups: TGroupedOpCodes;
  G: TOpCodeArray;
  GI, OI, I: Integer;
  Started, Any: Boolean;
  FromDate, ToDate: string;
begin
  Result := nil;
  M := TSequenceMatcher.Create(StrsOf(A), StrsOf(B));
  try
    Groups := M.GetGroupedOpCodes(N);
  finally
    M.Free;
  end;
  Started := False;
  for GI := 0 to High(Groups) do
  begin
    G := Groups[GI];
    { the names of the files only if there is a difference }
    if not Started then
    begin
      Started := True;
      FromDate := '';
      ToDate := '';
      if FromFileDate <> '' then
        FromDate := #9 + FromFileDate;
      if ToFileDate <> '' then
        ToDate := #9 + ToFileDate;
      AppendStr(Result, '*** ' + FromFile + FromDate + Lineterm);
      AppendStr(Result, '--- ' + ToFile + ToDate + Lineterm);
    end;
    AppendStr(Result, '***************' + Lineterm);
    AppendStr(Result, '*** ' + FormatRangeContext(G[0].I1, G[High(G)].I2) +
      ' ****' + Lineterm);
    Any := False;
    { the old lines are only shown if some of them changed }
    for OI := 0 to High(G) do
      if (G[OI].Tag = 'replace') or (G[OI].Tag = 'delete') then
        Any := True;
    if Any then
      for OI := 0 to High(G) do
        if G[OI].Tag <> 'insert' then
          for I := G[OI].I1 to G[OI].I2 - 1 do
            AppendStr(Result, ContextPrefix(G[OI].Tag) + A[I]);
    AppendStr(Result, '--- ' + FormatRangeContext(G[0].J1, G[High(G)].J2) +
      ' ----' + Lineterm);
    Any := False;
    { the same for the new lines }
    for OI := 0 to High(G) do
      if (G[OI].Tag = 'replace') or (G[OI].Tag = 'insert') then
        Any := True;
    if Any then
      for OI := 0 to High(G) do
        if G[OI].Tag <> 'delete' then
          for I := G[OI].J1 to G[OI].J2 - 1 do
            AppendStr(Result, ContextPrefix(G[OI].Tag) + B[I]);
  end;
end;

function DiffBytes(DFunc: TLineDiffFunc; const A, B: array of string;
  const FromFile, ToFile, FromFileDate, ToFileDate: string;
  N: Integer; const Lineterm: string): TStringArray;
begin
  { a string holds bytes as well, so nothing needs to be changed }
  Result := DFunc(A, B, FromFile, ToFile, FromFileDate, ToFileDate, N,
    Lineterm);
end;

{ ---- _mdiff ----------------------------------------------------------- }

type
  { One side of a row: None, (linenum, text), or (str, text) where the
    str is '' (blank filler) or '>' (wrapped continuation). }
  TMSide = record
    Has: Boolean;
    IsNum: Boolean;
    Num: Integer;
    NumStr: string;
    Text: string;
  end;
  { found_diff: None (context separator), False or True }
  TMFlag = (mfNone, mfFalse, mfTrue);
  TMRow = record
    FromS, ToS: TMSide;
    Flag: TMFlag;
  end;
  TMRows = array of TMRow;

function MNone: TMSide;
begin
  Result.Has := False;
  Result.IsNum := False;
  Result.Num := 0;
  Result.NumStr := '';
  Result.Text := '';
end;

function MNum(N: Integer; const Text: string): TMSide;
begin
  Result := MNone;
  Result.Has := True;
  Result.IsNum := True;
  Result.Num := N;
  Result.Text := Text;
end;

function MStr(const NumStr, Text: string): TMSide;
begin
  Result := MNone;
  Result.Has := True;
  Result.NumStr := NumStr;
  Result.Text := Text;
end;

function MRow(const F, T: TMSide; Flag: TMFlag): TMRow;
begin
  Result.FromS := F;
  Result.ToS := T;
  Result.Flag := Flag;
end;

procedure AddRow(var Rows: TMRows; const R: TMRow);
begin
  SetLength(Rows, Length(Rows) + 1);
  Rows[High(Rows)] := R;
end;

function MDiff(const FromLines, ToLines: array of string; HasContext: Boolean;
  Context: Integer; LineJunk, CharJunk: TJunkFunc): TMRows;
var
  DiffLines: TStringArray;
  DiffPos: Integer;
  NumLines: array[0..1] of Integer;
  Lines: TStringArray;
  LineRows, PairRows: TMRows;

  function NextDiffLine: string;
  begin
    if DiffPos < Length(DiffLines) then
    begin
      Result := DiffLines[DiffPos];
      Inc(DiffPos);
    end
    else
      { X marks the end, no line can begin with it }
      Result := 'X';
  end;

  function PopLine(var L: TStringArray): string;
  begin
    Result := L[0];
    { the first line is the next one }
    Delete(L, 0, 1);
  end;

  { _make_line }
  function MakeLine(var L: TStringArray; const FormatKey: string;
    Side: Integer): TMSide;
  var
    Text, Markers, Key: string;
    TC, MC: TStringArray;
    Keys: array of string;
    Begins, Ends: array of Integer;
    I, J, K: Integer;
  begin
    { count the lines of this side }
    Inc(NumLines[Side]);
    { no marks: cut off the tag of the line }
    if FormatKey = '' then
      Exit(MNum(NumLines[Side], Copy(PopLine(L), 3, High(Integer))));
    if FormatKey = '?' then
    begin
      Text := PopLine(L);
      { the line with the marks follows the text }
      Markers := PopLine(L);
      { find intraline changes (store change type and indices) }
      MC := CharsOf(Markers);
      Keys := nil;
      Begins := nil;
      Ends := nil;
      I := 0;
      while I < Length(MC) do
        { a row of equal marks belongs together }
        if (MC[I] = '+') or (MC[I] = '-') or (MC[I] = '^') then
        begin
          J := I;
          while (J < Length(MC)) and (MC[J] = MC[I]) do
            Inc(J);
          SetLength(Keys, Length(Keys) + 1);
          Keys[High(Keys)] := MC[I];
          SetLength(Begins, Length(Begins) + 1);
          Begins[High(Begins)] := I;
          SetLength(Ends, Length(Ends) + 1);
          Ends[High(Ends)] := J;
          I := J;
        end
        else
          Inc(I);
      { process each tuple inserting our special marks that won't be
        noticed by an xml/html escaper. }
      { from the end, so that the places in front stay right }
      for K := High(Keys) downto 0 do
      begin
        TC := CharsOf(Text);
        Key := Keys[K];
        Text := JoinChars(TC, 0, Begins[K]) + #0 + Key +
          JoinChars(TC, Begins[K], Ends[K]) + #1 +
          JoinChars(TC, Ends[K], Length(TC));
      end;
      { cut off the tag of the line }
      TC := CharsOf(Text);
      Text := JoinChars(TC, 2, Length(TC));
    end
    else
    begin
      { handle the case where the line is all added or all deleted }
      TC := CharsOf(PopLine(L));
      Text := JoinChars(TC, 2, Length(TC));
      { if line of text is just a newline, insert a space so there is
        something for the user to highlight and see. }
      if Text = '' then
        Text := ' ';
      { insert marks that won't be noticed by an xml/html escaper. }
      Text := #0 + FormatKey + Text + #1;
    end;
    Result := MNum(NumLines[Side], Text);
  end;

  { _line_iterator }
  procedure LineIterator;
  var
    S: string;
    I, NumBlanksPending, NumBlanksToYield: Integer;
    FromLine, ToLine: TMSide;
    Copied: TStringArray;

    function StartsWith(const P: string): Boolean;
    begin
      Result := Copy(S, 1, Length(P)) = P;
    end;

  begin
    Lines := nil;
    NumBlanksPending := 0;
    NumBlanksToYield := 0;
    while True do
    begin
      { Load up next 4 lines so we can look ahead, create strings
        which are a concatenation of the first character of each of
        the 4 lines so we can do some very readable comparisons. }
      while Length(Lines) < 4 do
        AppendStr(Lines, NextDiffLine);
      S := '';
      for I := 0 to High(Lines) do
        { only the tags of the lines matter here }
        S := S + Lines[I][1];
      if StartsWith('X') then
        { When no more lines, pump out any remaining blank lines so
          the corresponding add/delete lines get a matching blank line
          so all line pairs get yielded at the next level. }
        NumBlanksToYield := NumBlanksPending
      else if StartsWith('-?+?') then
      begin
        { simple intraline change }
        FromLine := MakeLine(Lines, '?', 0);
        AddRow(LineRows, MRow(FromLine, MakeLine(Lines, '?', 1), mfTrue));
        Continue;
      end
      else if StartsWith('--++') then
      begin
        { in delete block, add block coming: we do NOT want to get
          caught up on blank lines yet, just process the delete line }
        Dec(NumBlanksPending);
        AddRow(LineRows, MRow(MakeLine(Lines, '-', 0), MNone, mfTrue));
        Continue;
      end
      else if StartsWith('--?+') or StartsWith('--+') or StartsWith('- ') then
      begin
        { in delete block and see an intraline change or unchanged
          line coming: yield the delete line and then blanks }
        FromLine := MakeLine(Lines, '-', 0);
        ToLine := MNone;
        NumBlanksToYield := NumBlanksPending - 1;
        NumBlanksPending := 0;
      end
      else if StartsWith('-+?') then
      begin
        { intraline change }
        FromLine := MakeLine(Lines, '', 0);
        AddRow(LineRows, MRow(FromLine, MakeLine(Lines, '?', 1), mfTrue));
        Continue;
      end
      else if StartsWith('-?+') then
      begin
        { intraline change }
        FromLine := MakeLine(Lines, '?', 0);
        AddRow(LineRows, MRow(FromLine, MakeLine(Lines, '', 1), mfTrue));
        Continue;
      end
      else if StartsWith('-') then
      begin
        { delete FROM line }
        Dec(NumBlanksPending);
        AddRow(LineRows, MRow(MakeLine(Lines, '-', 0), MNone, mfTrue));
        Continue;
      end
      else if StartsWith('+--') then
      begin
        { in add block, delete block coming: we do NOT want to get
          caught up on blank lines yet, just process the add line }
        Inc(NumBlanksPending);
        AddRow(LineRows, MRow(MNone, MakeLine(Lines, '+', 1), mfTrue));
        Continue;
      end
      else if StartsWith('+ ') or StartsWith('+-') then
      begin
        { will be leaving an add block: yield blanks then add line }
        FromLine := MNone;
        ToLine := MakeLine(Lines, '+', 1);
        NumBlanksToYield := NumBlanksPending + 1;
        NumBlanksPending := 0;
      end
      else if StartsWith('+') then
      begin
        { inside an add block, yield the add line }
        Inc(NumBlanksPending);
        AddRow(LineRows, MRow(MNone, MakeLine(Lines, '+', 1), mfTrue));
        Continue;
      end
      else if StartsWith(' ') then
      begin
        { unchanged text, yield it to both sides }
        Copied := Copy(Lines);
        FromLine := MakeLine(Copied, '', 0);
        AddRow(LineRows, MRow(FromLine, MakeLine(Lines, '', 1), mfFalse));
        Continue;
      end;
      { Catch up on the blank lines so when we yield the next from/to
        pair, they are lined up. }
      while NumBlanksToYield < 0 do
      begin
        Inc(NumBlanksToYield);
        AddRow(LineRows, MRow(MNone, MStr('', #10), mfTrue));
      end;
      while NumBlanksToYield > 0 do
      begin
        Dec(NumBlanksToYield);
        AddRow(LineRows, MRow(MStr('', #10), MNone, mfTrue));
      end;
      if StartsWith('X') then
        Exit
      else
        { the pair of lines for the first of the blanks }
        AddRow(LineRows, MRow(FromLine, ToLine, mfTrue));
    end;
  end;

  { _line_pair_iterator }
  procedure LinePairIterator;
  var
    Pos, FromN, ToN: Integer;
    FromQ, ToQ: array of TMSide;
    FromD, ToD: array of Boolean;
    R: TMRow;
    FS, TS: TMSide;
    FD, TD: Boolean;
  begin
    Pos := 0;
    FromQ := nil;
    ToQ := nil;
    FromD := nil;
    ToD := nil;
    while True do
    begin
      { Collecting lines of text until we have a from/to pair }
      while (Length(FromQ) = 0) or (Length(ToQ) = 0) do
      begin
        if Pos >= Length(LineRows) then
          { no more lines }
          Exit;
        R := LineRows[Pos];
        Inc(Pos);
        { each side has a queue of its own }
        if R.FromS.Has then
        begin
          FromN := Length(FromQ);
          SetLength(FromQ, FromN + 1);
          SetLength(FromD, FromN + 1);
          FromQ[FromN] := R.FromS;
          FromD[FromN] := R.Flag = mfTrue;
        end;
        if R.ToS.Has then
        begin
          ToN := Length(ToQ);
          SetLength(ToQ, ToN + 1);
          SetLength(ToD, ToN + 1);
          ToQ[ToN] := R.ToS;
          ToD[ToN] := R.Flag = mfTrue;
        end;
      end;
      { Once we have a pair, remove them from the collection and yield
        it }
      FS := FromQ[0];
      FD := FromD[0];
      Delete(FromQ, 0, 1);
      Delete(FromD, 0, 1);
      TS := ToQ[0];
      TD := ToD[0];
      Delete(ToQ, 0, 1);
      Delete(ToD, 0, 1);
      { one changed side marks the whole row }
      if FD or TD then
        AddRow(PairRows, MRow(FS, TS, mfTrue))
      else
        AddRow(PairRows, MRow(FS, TS, mfFalse));
    end;
  end;

var
  Pos, Index, I, LinesToWrite, Ctx: Integer;
  ContextLines: TMRows;
  FoundDiff: Boolean;
  R: TMRow;
begin
  Result := nil;
  DiffLines := NDiff(FromLines, ToLines, LineJunk, CharJunk);
  DiffPos := 0;
  NumLines[0] := 0;
  NumLines[1] := 0;
  LineRows := nil;
  PairRows := nil;
  LineIterator;
  LinePairIterator;
  { all rows are wanted }
  if not HasContext then
    Exit(PairRows);
  { Handle case where user wants context differencing. }
  Ctx := Context + 1;
  Pos := 0;
  while True do
  begin
    { Store lines up until we find a difference, note use of a
      circular queue because we only need to keep around what we need
      for context. }
    Index := 0;
    ContextLines := nil;
    SetLength(ContextLines, Ctx);
    FoundDiff := False;
    while not FoundDiff do
    begin
      if Pos >= Length(PairRows) then
        { no more differences, so the rest is not wanted }
        Exit;
      R := PairRows[Pos];
      Inc(Pos);
      FoundDiff := R.Flag = mfTrue;
      I := Index mod Ctx;
      ContextLines[I] := R;
      Inc(Index);
    end;
    { Yield lines that we have collected so far, but first yield the
      user's separator. }
    { rows were left out, so show a gap }
    if Index > Ctx then
    begin
      AddRow(Result, MRow(MNone, MNone, mfNone));
      LinesToWrite := Ctx;
    end
    else
    { all rows are still in the queue, from its beginning }
    begin
      LinesToWrite := Index;
      Index := 0;
    end;
    while LinesToWrite <> 0 do
    begin
      { the oldest row in the queue comes first }
      I := Index mod Ctx;
      Inc(Index);
      AddRow(Result, ContextLines[I]);
      Dec(LinesToWrite);
    end;
    { Now yield the context lines after the change }
    LinesToWrite := Ctx - 1;
    while LinesToWrite <> 0 do
    begin
      if Pos >= Length(PairRows) then
        Exit;
      R := PairRows[Pos];
      Inc(Pos);
      { If another change within the context, extend the context }
      if R.Flag = mfTrue then
        LinesToWrite := Ctx - 1
      else
        Dec(LinesToWrite);
      AddRow(Result, R);
    end;
  end;
end;

{ ---- HtmlDiff --------------------------------------------------------- }

const
  HtmlFileTemplate =
    #10 +
    '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN"' + #10 +
    '          "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">' + #10 +
    #10 +
    '<html>' + #10 +
    #10 +
    '<head>' + #10 +
    '    <meta http-equiv="Content-Type"' + #10 +
    '          content="text/html; charset=%(charset)s" />' + #10 +
    '    <title></title>' + #10 +
    '    <style type="text/css">%(styles)s' + #10 +
    '    </style>' + #10 +
    '</head>' + #10 +
    #10 +
    '<body>' + #10 +
    '    %(table)s%(legend)s' + #10 +
    '</body>' + #10 +
    #10 +
    '</html>';
  HtmlStyles =
    #10 +
    '        table.diff {font-family: Menlo, Consolas, Monaco, Liberation Mono, Lucida Console, monospace; border:medium}' + #10 +
    '        .diff_header {background-color:#e0e0e0}' + #10 +
    '        td.diff_header {text-align:right}' + #10 +
    '        .diff_next {background-color:#c0c0c0}' + #10 +
    '        .diff_add {background-color:#aaffaa}' + #10 +
    '        .diff_chg {background-color:#ffff77}' + #10 +
    '        .diff_sub {background-color:#ffaaaa}';
  HtmlTableTemplate =
    #10 +
    '    <table class="diff" id="difflib_chg_%(prefix)s_top"' + #10 +
    '           cellspacing="0" cellpadding="0" rules="groups" >' + #10 +
    '        <colgroup></colgroup> <colgroup></colgroup> <colgroup></colgroup>' + #10 +
    '        <colgroup></colgroup> <colgroup></colgroup> <colgroup></colgroup>' + #10 +
    '        %(header_row)s' + #10 +
    '        <tbody>' + #10 +
    '%(data_rows)s        </tbody>' + #10 +
    '    </table>';
  HtmlLegend =
    #10 +
    '    <table class="diff" summary="Legends">' + #10 +
    '        <tr> <th colspan="2"> Legends </th> </tr>' + #10 +
    '        <tr> <td> <table border="" summary="Colors">' + #10 +
    '                      <tr><th> Colors </th> </tr>' + #10 +
    '                      <tr><td class="diff_add">&nbsp;Added&nbsp;</td></tr>' + #10 +
    '                      <tr><td class="diff_chg">Changed</td> </tr>' + #10 +
    '                      <tr><td class="diff_sub">Deleted</td> </tr>' + #10 +
    '                  </table></td>' + #10 +
    '             <td> <table border="" summary="Links">' + #10 +
    '                      <tr><th colspan="2"> Links </th> </tr>' + #10 +
    '                      <tr><td>(f)irst change</td> </tr>' + #10 +
    '                      <tr><td>(n)ext change</td> </tr>' + #10 +
    '                      <tr><td>(t)op</td> </tr>' + #10 +
    '                  </table></td> </tr>' + #10 +
    '    </table>';

{ '%(name)s' substitution over a template that has no other '%'. }
function NamedSubst(const Template: string; const Names, Values: array of string): string;
var
  I, J, K: Integer;
  Name: string;
  Found: Boolean;
begin
  Result := '';
  I := 1;
  { copy the text and put in the values }
  while I <= Length(Template) do
  begin
    if (Template[I] = '%') and (I < Length(Template)) and
      (Template[I + 1] = '(') then
    begin
      J := I + 2;
      while (J <= Length(Template)) and (Template[J] <> ')') do
        Inc(J);
      Name := Copy(Template, I + 2, J - I - 2);
      Found := False;
      { the names are few }
      for K := 0 to High(Names) do
        if Names[K] = Name then
        begin
          Result := Result + Values[K];
          Found := True;
          Break;
        end;
      if not Found then
        raise EDiffLibError.Create('template key ' + Name);
      I := J + 2;  { skip ")s" }
    end
    else
    begin
      Result := Result + Template[I];
      Inc(I);
    end;
  end;
end;

{ s.encode(charset, 'xmlcharrefreplace').decode(charset) for the
  charsets this port knows; S is UTF-8 and so is the result. }
function XmlCharRefRoundTrip(const S, Charset: string): string;
var
  Norm: string;
  Limit: LongWord;
  C: TStringArray;
  I: Integer;
  CP: LongWord;
begin
  { the names of a charset may be written in several ways }
  Norm := LowerCase(StringReplace(Charset, '_', '-', [rfReplaceAll]));
  if (Norm = 'utf-8') or (Norm = 'utf8') or (Norm = 'u8') then
    Exit(S)
  else if (Norm = 'ascii') or (Norm = 'us-ascii') or (Norm = '646') then
    Limit := $7F
  else if (Norm = 'latin-1') or (Norm = 'latin1') or (Norm = 'latin') or
    (Norm = 'iso-8859-1') or (Norm = 'iso8859-1') or (Norm = '8859') or
    (Norm = 'l1') then
    Limit := $FF
  else
    raise EDiffLibLookupError.Create('unknown encoding: ' + Charset);
  C := CharsOf(S);
  Result := '';
  for I := 0 to High(C) do
  begin
    CP := CodePointOf(C[I]);
    { the charset can hold this character }
    if CP <= Limit then
      Result := Result + C[I]
    else
      Result := Result + '&#' + IntToStr(CP) + ';';
  end;
end;

constructor THtmlDiff.Create(ATabSize, AWrapColumn: Integer);
begin
  { the defaults of Python: only blanks and tabs are junk }
  Create(ATabSize, AWrapColumn, nil, @IsCharJunk);
end;

constructor THtmlDiff.Create(ATabSize, AWrapColumn: Integer;
  ALineJunk, ACharJunk: TJunkFunc);
begin
  inherited Create;
  FTabSize := ATabSize;
  FWrapColumn := AWrapColumn;
  FLineJunk := ALineJunk;
  FCharJunk := ACharJunk;
end;

function THtmlDiff.MakeFile(const FromLines, ToLines: array of string;
  const FromDesc, ToDesc: string; Context: Boolean; NumLines: Integer;
  const Charset: string): string;
begin
  Result := XmlCharRefRoundTrip(NamedSubst(HtmlFileTemplate,
    ['styles', 'legend', 'table', 'charset'],
    [HtmlStyles, HtmlLegend,
     { the table is worked out first, then set into the page }
     MakeTable(FromLines, ToLines, FromDesc, ToDesc, Context, NumLines),
     Charset]), Charset);
end;

{ str.expandtabs(tabsize) }
function ExpandTabs(const S: string; TabSize: Integer): string;
var
  C: TStringArray;
  I, Col, Incr: Integer;
begin
  C := CharsOf(S);
  Result := '';
  Col := 0;
  for I := 0 to High(C) do
    { a tab goes to the next multiple of the tab size }
    if C[I] = #9 then
    begin
      { with a size of 0, tabs vanish }
      if TabSize > 0 then
      begin
        Incr := TabSize - (Col mod TabSize);
        Result := Result + StringOfChar(' ', Incr);
        Inc(Col, Incr);
      end;
    end
    else
    begin
      Result := Result + C[I];
      { a new line begins again at column 0 }
      if (C[I] = #10) or (C[I] = #13) then
        Col := 0
      else
        Inc(Col);
    end;
end;

{ _tab_newline_replace's expand_tabs }
function TabNewlineReplace(const Line: string; TabSize: Integer): string;
var
  E: Integer;
begin
  { hide real spaces }
  Result := StringReplace(Line, ' ', #0, [rfReplaceAll]);
  { expand tabs into spaces }
  Result := ExpandTabs(Result, TabSize);
  { replace spaces from expanded tabs back into tab characters (we'll
    replace them with markup after we do differencing) }
  Result := StringReplace(Result, ' ', #9, [rfReplaceAll]);
  Result := StringReplace(Result, #0, ' ', [rfReplaceAll]);
  E := Length(Result);
  { the line feeds at the end }
  while (E > 0) and (Result[E] = #10) do
    Dec(E);
  SetLength(Result, E);
end;

procedure THtmlDiff.MakePrefix;
begin
  { Generate a unique anchor prefix so multiple tables can exist on
    the same HTML page without conflicts. }
  FPrefix[0] := Format('from%d_', [THtmlDiff.DefaultPrefix]);
  FPrefix[1] := Format('to%d_', [THtmlDiff.DefaultPrefix]);
  Inc(THtmlDiff.DefaultPrefix);
end;

{ _split_line }
procedure SplitLine(var List: TMRows; const Side: TMSide; Max: Integer;
  ForTo: Boolean);
var
  C: TStringArray;
  Size, I, N, NulCount: Integer;
  Mark, Line1, Line2: string;
  R: TMRow;

  procedure Add(const S: TMSide);
  begin
    { only the FromS part of the rows is used here }
    R := MRow(MNone, MNone, mfNone);
    R.FromS := S;
    AddRow(List, R);
  end;

begin
  { if blank line or context separator, just add it to the output
    list }
  if (not Side.IsNum) and (Side.NumStr = '') then
  begin
    Add(Side);
    Exit;
  end;
  { if line text doesn't need wrapping, just add it to the output
    list }
  C := CharsOf(Side.Text);
  Size := Length(C);
  NulCount := 0;
  for I := 0 to High(C) do
    { each mark takes three characters that are not shown }
    if C[I] = #0 then
      Inc(NulCount);
  if (Size <= Max) or ((Size - NulCount * 3) <= Max) then
  begin
    Add(Side);
    Exit;
  end;
  { scan text looking for the wrap point, keeping track if the wrap
    point is inside markers }
  I := 0;
  N := 0;
  Mark := '';
  while (N < Max) and (I < Size) do
    if C[I] = #0 then
    begin
      Inc(I);
      { the character after #0 tells the kind of the change }
      Mark := C[I];
      Inc(I);
    end
    else if C[I] = #1 then
    begin
      Inc(I);
      Mark := '';
    end
    else
    begin
      Inc(I);
      Inc(N);
    end;
  { wrap point is inside text, break it up into separate lines }
  Line1 := JoinChars(C, 0, I);
  Line2 := JoinChars(C, I, Size);
  { if wrap point is inside markers, place end marker at end of first
    line and start marker at beginning of second line because each
    line will have its own table tag markup around it. }
  if Mark <> '' then
  begin
    Line1 := Line1 + #1;
    Line2 := #0 + Mark + Line2;
  end;
  { tack on first line onto the output list }
  { the first part keeps the number of the line }
  if Side.IsNum then
    Add(MNum(Side.Num, Line1))
  else
    Add(MStr(Side.NumStr, Line1));
  { use this routine again to wrap the remaining text }
  SplitLine(List, MStr('>', Line2), Max, ForTo);
end;

{ _line_wrapper }
function LineWrapper(const Diffs: TMRows; WrapColumn: Integer): TMRows;
var
  K, FI, TI: Integer;
  FromList, ToList: TMRows;
  F, T: TMSide;
begin
  Result := nil;
  for K := 0 to High(Diffs) do
  begin
    { check for context separators and pass them through }
    if Diffs[K].Flag = mfNone then
    begin
      AddRow(Result, Diffs[K]);
      Continue;
    end;
    { for each from/to line split it at the wrap column to form list
      of text lines. }
    FromList := nil;
    ToList := nil;
    SplitLine(FromList, Diffs[K].FromS, WrapColumn, False);
    SplitLine(ToList, Diffs[K].ToS, WrapColumn, True);
    { yield from/to line in pairs inserting blank lines as necessary
      when one side has more wrapped lines }
    FI := 0;
    TI := 0;
    while (FI < Length(FromList)) or (TI < Length(ToList)) do
    begin
      if FI < Length(FromList) then
      begin
        F := FromList[FI].FromS;
        Inc(FI);
      end
      else
        { a blank row for the side that has fewer lines }
        F := MStr('', ' ');
      if TI < Length(ToList) then
      begin
        T := ToList[TI].FromS;
        Inc(TI);
      end
      else
        T := MStr('', ' ');
      AddRow(Result, MRow(F, T, Diffs[K].Flag));
    end;
  end;
end;

{ _format_line }
function FormatLine(const Prefix: string; const Side: TMSide): string;
var
  Id, LineNum, Text: string;
begin
  if Side.IsNum then
  begin
    { the number is also the target for links }
    LineNum := IntToStr(Side.Num);
    Id := Format(' id="%s%s"', [Prefix, LineNum]);
  end
  else
  begin
    { '%d' % linenum raises TypeError for the '' and '>' markers }
    LineNum := Side.NumStr;
    Id := '';
  end;
  { replace those things that would get confused with HTML symbols }
  Text := StringReplace(Side.Text, '&', '&amp;', [rfReplaceAll]);
  Text := StringReplace(Text, '>', '&gt;', [rfReplaceAll]);
  Text := StringReplace(Text, '<', '&lt;', [rfReplaceAll]);
  { make space non-breakable so they don't get compressed or line
    wrapped }
  Text := PyRStrip(StringReplace(Text, ' ', '&nbsp;', [rfReplaceAll]));
  Result := Format(
    '<td class="diff_header"%s>%s</td><td nowrap="nowrap">%s</td>',
    [Id, LineNum, Text]);
end;

function THtmlDiff.MakeTable(const FromLines, ToLines: array of string;
  const FromDesc, ToDesc: string; Context: Boolean; NumLines: Integer): string;
var
  FL, TL: TStringArray;
  Diffs: TMRows;
  FromList, ToList, NextId, NextHref: TStringArray;
  FlagList: array of TMFlag;
  I, J, NumChg, Last, N: Integer;
  InChange, HasRow: Boolean;
  ToPrefix, HeaderRow, DataRows, Table: string;
  HasFrom: array of Boolean;
begin
  { make unique anchor prefixes so that multiple tables may exist on
    the same page without conflict. }
  MakePrefix;

  { change tabs to spaces before it gets more difficult after we
    insert markup }
  FL := nil;
  SetLength(FL, Length(FromLines));
  { for both texts }
  for I := 0 to High(FromLines) do
    FL[I] := TabNewlineReplace(FromLines[I], FTabSize);
  TL := nil;
  SetLength(TL, Length(ToLines));
  for I := 0 to High(ToLines) do
    TL[I] := TabNewlineReplace(ToLines[I], FTabSize);

  { create diffs iterator which generates side by side from/to data }
  Diffs := MDiff(FL, TL, Context, NumLines, FLineJunk, FCharJunk);

  { set up iterator to wrap lines that exceed desired width }
  if FWrapColumn <> 0 then
    Diffs := LineWrapper(Diffs, FWrapColumn);

  { collect up from/to lines and flags into lists (also format the
    lines) }
  N := Length(Diffs);
  FromList := nil;
  ToList := nil;
  FlagList := nil;
  HasFrom := nil;
  SetLength(FromList, N);
  SetLength(ToList, N);
  SetLength(FlagList, N);
  SetLength(HasFrom, N);
  for I := 0 to N - 1 do
  begin
    { a context separator (None, None, None) formats to None }
    HasFrom[I] := Diffs[I].FromS.Has and Diffs[I].ToS.Has;
    if HasFrom[I] then
    begin
      FromList[I] := FormatLine(FPrefix[0], Diffs[I].FromS);
      ToList[I] := FormatLine(FPrefix[1], Diffs[I].ToS);
    end;
    FlagList[I] := Diffs[I].Flag;
  end;

  { _convert_flags: makes list of "next" links }
  ToPrefix := FPrefix[1];
  NextId := nil;
  NextHref := nil;
  SetLength(NextId, N);
  SetLength(NextHref, N);
  NumChg := 0;
  InChange := False;
  Last := 0;
  for I := 0 to N - 1 do
    if FlagList[I] = mfTrue then
    begin
      { only the first row of a change gets links }
      if not InChange then
      begin
        InChange := True;
        Last := I;
        { at the beginning of a change, drop an anchor a few lines
          (the context lines) before the change for the previous
          link }
        J := MaxInt(0, I - NumLines);
        NextId[J] := Format(' id="difflib_chg_%s_%d"', [ToPrefix, NumChg]);
        { at the beginning of a change, drop a link to the next
          change }
        Inc(NumChg);
        NextHref[Last] := Format('<a href="#difflib_chg_%s_%d">n</a>',
          [ToPrefix, NumChg]);
      end;
    end
    else
      InChange := False;
  { check for cases where there is no content to avoid exceptions }
  if N = 0 then
  begin
    N := 1;
    SetLength(FlagList, 1);
    FlagList[0] := mfFalse;
    SetLength(NextId, 1);
    SetLength(NextHref, 1);
    SetLength(FromList, 1);
    SetLength(ToList, 1);
    SetLength(HasFrom, 1);
    HasFrom[0] := True;
    NextId[0] := '';
    NextHref[0] := '';
    Last := 0;
    { the text depends on what was asked for }
    if Context then
    begin
      FromList[0] := '<td></td><td>&nbsp;No Differences Found&nbsp;</td>';
      ToList[0] := FromList[0];
    end
    else
    begin
      FromList[0] := '<td></td><td>&nbsp;Empty File&nbsp;</td>';
      ToList[0] := FromList[0];
    end;
  end;
  { if not a change on first line, drop a link }
  if FlagList[0] <> mfTrue then
    NextHref[0] := Format('<a href="#difflib_chg_%s_0">f</a>', [ToPrefix]);
  { redo the last link to link to the top }
  NextHref[Last] := Format('<a href="#difflib_chg_%s_top">t</a>', [ToPrefix]);

  DataRows := '';
  for I := 0 to N - 1 do
  begin
    HasRow := FlagList[I] <> mfNone;
    if not HasRow then
    begin
      { mdiff yields None on separator lines skip the bogus ones
        generated for the first line }
      if I > 0 then
        DataRows := DataRows + '        </tbody>        '#10'        <tbody>'#10;
    end
    else
      { the link to the next change stands on both sides }
      DataRows := DataRows + Format(
        '            <tr><td class="diff_next"%s>%s</td>%s' +
        '<td class="diff_next">%s</td>%s</tr>'#10,
        [NextId[I], NextHref[I], FromList[I], NextHref[I], ToList[I]]);
  end;
  { a header only if there is something to show in it }
  if (FromDesc <> '') or (ToDesc <> '') then
    HeaderRow := Format('<thead><tr>%s%s%s%s</tr></thead>', [
      '<th class="diff_next"><br /></th>',
      Format('<th colspan="2" class="diff_header">%s</th>', [FromDesc]),
      '<th class="diff_next"><br /></th>',
      Format('<th colspan="2" class="diff_header">%s</th>', [ToDesc])])
  else
    HeaderRow := '';

  Table := NamedSubst(HtmlTableTemplate, ['data_rows', 'header_row', 'prefix'],
    [DataRows, HeaderRow, FPrefix[1]]);

  { turn the marks into HTML at last }
  Table := StringReplace(Table, #0'+', '<span class="diff_add">', [rfReplaceAll]);
  Table := StringReplace(Table, #0'-', '<span class="diff_sub">', [rfReplaceAll]);
  Table := StringReplace(Table, #0'^', '<span class="diff_chg">', [rfReplaceAll]);
  Table := StringReplace(Table, #1, '</span>', [rfReplaceAll]);
  { tabs that were spaces before }
  Result := StringReplace(Table, #9, '&nbsp;', [rfReplaceAll]);
end;

end.
