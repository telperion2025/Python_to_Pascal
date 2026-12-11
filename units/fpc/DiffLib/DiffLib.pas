unit DiffLib;

{ DiffLib - Free Pascal port of Python's difflib module (core subset).

  Translated from CPython Lib/difflib.py (3.12 branch, SHA 40533a4):
  SequenceMatcher (find_longest_match with junk extension, matching
  blocks, opcodes, grouped opcodes, ratio/quick_ratio/
  real_quick_ratio), get_close_matches, unified_diff, and the
  IS_CHARACTER_JUNK helper.

  FPC adaptations (documented in NOTICE):
    - Sequences are TStringArray of elements. Char mode converts a
      string to 1-byte elements (bytes semantics; multibyte UTF-8
      sequences compare byte-wise).
    - isjunk is a function pointer `function(const S: string): Boolean`
      (nil = no junk). Autojunk heuristic ported (>=200 elements).
    - Differ/ndiff/context_diff/diff_bytes/HtmlDiff are NOT ported
      (documented gaps). unified_diff materialises lines into an array.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EDiffLibError = class(EArgumentException);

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
    function FindLongestMatch(Alo, Ahi, Blo, Bhi: Integer): TMatchRec;
    function GetMatchingBlocks: TMatchArray;
    function GetOpCodes: TOpCodeArray;
    function GetGroupedOpCodes(N: Integer = 3): TGroupedOpCodes;
    function Ratio: Double;
    function QuickRatio: Double;
    function RealQuickRatio: Double;
    property Seq1: TStringArray read FA;
    property Seq2: TStringArray read FB;
  end;

function IsCharJunk(const S: string): Boolean;
function GetCloseMatches(const Word: string;
  const Possibilities: array of string; N: Integer = 3;
  Cutoff: Double = 0.6): TStringArray;
function UnifiedDiff(const A, B: array of string;
  const FromFile: string = ''; const ToFile: string = '';
  const FromFileDate: string = ''; const ToFileDate: string = '';
  N: Integer = 3; const Lineterm: string = #10): TStringArray;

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

function FilterKeep(const Keys: TStringArray;
  var IdxLists: TIntArrayArray; const Keep: array of Boolean): TStringArray; forward;

function IsCharJunk(const S: string): Boolean;
begin
  Result := (Length(S) = 1) and ((S[1] = ' ') or (S[1] = #9));
end;

function StrsToArray(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

function CharsOf(const S: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := S[I];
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
  FMatchingReady := False;
  FOpCodesReady := False;
  FFullReady := False;
  SetSeq1(A);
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
  SetSeq1(CharsOf(A));
  SetSeq2(CharsOf(B));
end;

procedure TSequenceMatcher.SetSeq1(const A: TStringArray);
begin
  FA := Copy(A);
  FMatchingReady := False;
  FOpCodesReady := False;
end;

procedure TSequenceMatcher.SetSeq2(const B: TStringArray);
begin
  FB := Copy(B);
  FMatchingReady := False;
  FOpCodesReady := False;
  FFullReady := False;
  ChainB;
end;

function SortedInsertIndex(const Keys: TStringArray; const Elt: string;
  out Found: Boolean): Integer;
var
  Lo, Hi, Mid: Integer;
begin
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
      for J := High(Keys) downto Idx + 1 do
      begin
        Keys[J] := Keys[J - 1];
        IdxLists[J] := IdxLists[J - 1];
      end;
      Keys[Idx] := Elt;
      IdxLists[Idx] := nil;
    end;
    SetLength(IdxLists[Idx], Length(IdxLists[Idx]) + 1);
    IdxLists[Idx][High(IdxLists[Idx])] := I;
  end;

  { Purge junk }
  FBJunk := nil;
  if Assigned(FIsJunk) then
  begin
    for I := 0 to High(Keys) do
      if FIsJunk(Keys[I]) then
      begin
        SetLength(FBJunk, Length(FBJunk) + 1);
        FBJunk[High(FBJunk)] := Keys[I];
      end;
    if Length(FBJunk) > 0 then
    begin
      SetLength(Keep, Length(Keys));
      for I := 0 to High(Keys) do
        Keep[I] := not ContainsStr(FBJunk, Keys[I]);
      Keys := FilterKeep(Keys, IdxLists, Keep);
    end;
  end;

  { Purge popular (autojunk) }
  FBPopular := nil;
  N := Length(FB);
  if FAutojunk and (N >= 200) then
  begin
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

function TSequenceMatcher.B2JIndexOf(const Elt: string): Integer;
var
  Found: Boolean;
begin
  Result := SortedInsertIndex(FB2JKeys, Elt, Found);
  if not Found then
    Result := -1;
end;

function TSequenceMatcher.FullIndexOf(const Elt: string): Integer;
var
  Found: Boolean;
begin
  Result := -1;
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
  if FFullReady then
    Exit;
  FFullKeys := nil;
  FFullCounts := nil;
  for I := 0 to High(FB) do
  begin
    Elt := FB[I];
    Idx := SortedInsertIndex(FFullKeys, Elt, Found);
    if not Found then
    begin
      SetLength(FFullKeys, Length(FFullKeys) + 1);
      SetLength(FFullCounts, Length(FFullCounts) + 1);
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
  if Ahi < 0 then
    Ahi := Length(FA);
  if Bhi < 0 then
    Bhi := Length(FB);
  BestI := Alo;
  BestJ := Blo;
  BestSize := 0;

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
  SetLength(PrevGen[0], Length(FB));
  SetLength(PrevGen[1], Length(FB));
  SetLength(CurrGen[0], Length(FB));
  SetLength(CurrGen[1], Length(FB));
  for J := 0 to High(FB) do
  begin
    PrevGen[0][J] := -2;
    PrevGen[1][J] := -2;
    PrevLen[0][J] := 0;
    PrevLen[1][J] := 0;
  end;
  PrevIdx := 0;
  CurrIdx := 1;

  for I := Alo to Ahi - 1 do
  begin
    for J := 0 to High(FB) do
      CurrGen[CurrIdx][J] := -2;
    Idx := B2JIndexOf(FA[I]);
    if Idx >= 0 then
    begin
      Idxs := FB2JIdx[Idx];
      for J := 0 to High(Idxs) do
      begin
        K := Idxs[J];
        if K < Blo then
          Continue;
        if K >= Bhi then
          Break;
        if (K > 0) and (PrevGen[PrevIdx][K - 1] = I - 1) then
          CurrLen[CurrIdx][K] := PrevLen[PrevIdx][K - 1] + 1
        else
          CurrLen[CurrIdx][K] := 1;
        CurrGen[CurrIdx][K] := I;
        if CurrLen[CurrIdx][K] > BestSize then
        begin
          BestSize := CurrLen[CurrIdx][K];
          BestI := I - BestSize + 1;
          BestJ := K - BestSize + 1;
        end;
      end;
    end;
    Tmp := PrevLen[PrevIdx]; PrevLen[PrevIdx] := CurrLen[CurrIdx]; CurrLen[CurrIdx] := Tmp;
    Tmp := PrevGen[PrevIdx]; PrevGen[PrevIdx] := CurrGen[CurrIdx]; CurrGen[CurrIdx] := Tmp;
  end;

  { Extend by non-junk }
  while (BestI > Alo) and (BestJ > Blo) and
        not IsBJunk(FB[BestJ - 1]) and (FA[BestI - 1] = FB[BestJ - 1]) do
  begin
    Dec(BestI);
    Dec(BestJ);
    Inc(BestSize);
  end;
  while (BestI + BestSize < Ahi) and (BestJ + BestSize < Bhi) and
        not IsBJunk(FB[BestJ + BestSize]) and
        (FA[BestI + BestSize] = FB[BestJ + BestSize]) do
    Inc(BestSize);

  { Extend by junk }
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

type
  TBlockRect = record
    Alo, Ahi, Blo, Bhi: Integer;
  end;

function MatchLess(const X, Y: TMatchRec): Boolean;
begin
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
  if FMatchingReady then
  begin
    Result := FMatchingBlocks;
    Exit;
  end;
  La := Length(FA);
  Lb := Length(FB);
  SetLength(Queue, 1);
  Queue[0].Alo := 0;
  Queue[0].Ahi := La;
  Queue[0].Blo := 0;
  Queue[0].Bhi := Lb;
  Blocks := nil;
  while Length(Queue) > 0 do
  begin
    R := Queue[High(Queue)];
    SetLength(Queue, Length(Queue) - 1);
    M := FindLongestMatch(R.Alo, R.Ahi, R.Blo, R.Bhi);
    if M.Size > 0 then
    begin
      SetLength(Blocks, Length(Blocks) + 1);
      Blocks[High(Blocks)] := M;
      if (R.Alo < M.A) and (R.Blo < M.B) then
      begin
        SetLength(Queue, Length(Queue) + 1);
        Queue[High(Queue)].Alo := R.Alo;
        Queue[High(Queue)].Ahi := M.A;
        Queue[High(Queue)].Blo := R.Blo;
        Queue[High(Queue)].Bhi := M.B;
      end;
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

  I1 := 0;
  J1 := 0;
  K1 := 0;
  NonAdjacent := nil;
  for I2 := 0 to High(Blocks) do
  begin
    K2 := Blocks[I2].Size;
    J2 := Blocks[I2].B;
    { I2 is loop index; use block fields directly below }
    if (I1 + K1 = Blocks[I2].A) and (J1 + K1 = J2) then
      Inc(K1, K2)
    else
    begin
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
  if K1 > 0 then
  begin
    SetLength(NonAdjacent, Length(NonAdjacent) + 1);
    NonAdjacent[High(NonAdjacent)].A := I1;
    NonAdjacent[High(NonAdjacent)].B := J1;
    NonAdjacent[High(NonAdjacent)].Size := K1;
  end;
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
  if FOpCodesReady then
  begin
    Result := FOpCodes;
    Exit;
  end;
  Blocks := GetMatchingBlocks;
  I := 0;
  J := 0;
  FOpCodes := nil;
  for B := 0 to High(Blocks) do
  begin
    M := Blocks[B];
    Tag := '';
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
    I := M.A + M.Size;
    J := M.B + M.Size;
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
  Codes := GetOpCodes;
  if Length(Codes) = 0 then
  begin
    SetLength(Codes, 1);
    Codes[0].Tag := 'equal';
    Codes[0].I1 := 0;
    Codes[0].I2 := 1;
    Codes[0].J1 := 0;
    Codes[0].J2 := 1;
  end;
  if Codes[0].Tag = 'equal' then
  begin
    Codes[0].I1 := MaxInt(Codes[0].I1, Codes[0].I2 - N);
    Codes[0].J1 := MaxInt(Codes[0].J1, Codes[0].J2 - N);
  end;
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
    if (Tag = 'equal') and (I2 - I1 > NN) then
    begin
      SetLength(Group, Length(Group) + 1);
      Group[High(Group)].Tag := Tag;
      Group[High(Group)].I1 := I1;
      Group[High(Group)].I2 := MinInt(I2, I1 + N);
      Group[High(Group)].J1 := J1;
      Group[High(Group)].J2 := MinInt(J2, J1 + N);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Group;
      Group := nil;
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
  if (Length(Group) > 0) and
     not ((Length(Group) = 1) and (Group[0].Tag = 'equal')) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Group;
  end;
end;

function CalcRatio(Matches, Total: Integer): Double;
begin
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
  Avail := Copy(FFullCounts);
  Matches := 0;
  for I := 0 to High(FA) do
  begin
    Idx := FullIndexOf(FA[I]);
    if Idx < 0 then
      Continue;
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
  if not (N > 0) then
    raise EDiffLibError.CreateFmt('n must be > 0: %d', [N]);
  if not ((Cutoff >= 0.0) and (Cutoff <= 1.0)) then
    raise EDiffLibError.Create('cutoff must be in [0.0, 1.0]: ' + FloatToStr(Cutoff));
  Results := nil;
  M := TSequenceMatcher.CreateStr('', Word);
  try
    for I := 0 to High(Possibilities) do
    begin
      M.SetSeq1(CharsOf(Possibilities[I]));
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
  Beginning := Start + 1;
  Length_ := Stop - Start;
  if Length_ = 1 then
  begin
    Result := IntToStr(Beginning);
    Exit;
  end;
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
    Started := False;
    for GI := 0 to High(Groups) do
    begin
      if not Started then
      begin
        Started := True;
        FromDatePart := '';
        ToDatePart := '';
        if FromFileDate <> '' then
          FromDatePart := #9 + FromFileDate;
        if ToFileDate <> '' then
          ToDatePart := #9 + ToFileDate;
        Emit('--- ' + FromFile + FromDatePart + Lineterm);
        Emit('+++ ' + ToFile + ToDatePart + Lineterm);
      end;
      First := Groups[GI][0];
      Last := Groups[GI][High(Groups[GI])];
      Emit('@@ -' + FormatRangeUnified(First.I1, Last.I2) + ' +' +
        FormatRangeUnified(First.J1, Last.J2) + ' @@' + Lineterm);
      for OI := 0 to High(Groups[GI]) do
      begin
        if Groups[GI][OI].Tag = 'equal' then
        begin
          for I := Groups[GI][OI].I1 to Groups[GI][OI].I2 - 1 do
            Emit(' ' + A[I]);
          Continue;
        end;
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

end.
