unit ReVM;

{ ReVM - backtracking VM for ReCompiler bytecode. Semantics follow
  CPython Modules/_sre/sre_lib.h (state machine with explicit
  backtrack stack, MARK saves, ASSERT subprogram execution, REPEAT
  counters) adapted to the internal bytecode documented in
  ReCompiler. Subjects are codepoint arrays; Limit is the endpos
  bound. BEGINNING checks SP=0 of the full subject; every anchor for
  the end, END_STRING (\Z) too, checks SP=Limit, as endpos ends the
  text in CPython as well.
  Performance: ReVMMatchRangeWS runs on a caller-owned workspace
  (backtrack stack states and per-depth saves/counters buffers,
  reused across start positions; assert subprograms nest at depth
  < 8 sharing the stack above a base offset). On success the
  caller's Saves aliases the depth-0 slot buffer - callers that
  retain a match must copy it (Re.pas does). Instructions are read
  in place (Prog.Code[PC]) rather than copied per step, and
  CharsetMatch tests the ASCII bitmap inline. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ReCompiler, ReTables;

type
  TVMState = record
    PC: Integer;
    SP: Integer;
    Saves: TIntArray;
    Counters: TIntArray;
    IterStarts: TIntArray;
    AtomStack: TIntArray;
    LastGroup: Integer;
    Kind: Integer;      { 0 normal, 1 repeat-one retry }
    RepNext: Int64;
    RepStep: Integer;
    RepBound: Int64;
    RepStart: Integer;
    RepExit: Integer;
  end;

TReVMWorkspace = record
  Stack: array of TVMState;
  SlotSaves: array[0..7] of TIntArray;
  SlotCounters: array[0..7] of TIntArray;
  SlotIterStarts: array[0..7] of TIntArray;
end;
PReVMWorkspace = ^TReVMWorkspace;

function ReVMMatchRange(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer): Boolean;

function ReVMMatchRangeWS(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer; var WS: TReVMWorkspace): Boolean;

type
  TReByteTable = array[Byte] of Byte;

var
  { isalnum, tolower and toupper of the C locale, for patterns with the flag
    LOCALE. They begin with ASCII; the unit Locale sets them when a program
    calls its SetLocale }
  ReLocaleAlnum: set of Byte = [48..57, 65..90, 97..122];
  ReLocaleLower: TReByteTable;
  ReLocaleUpper: TReByteTable;

{ the tables of the locale C }
procedure ReResetLocale;
function ReUniLower(CP: Integer): Integer;
function ReUniUpper(CP: Integer): Integer;
function ReCharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
function ReFoldEq(PatCP, SubjCP, Mode: Integer): Boolean;

implementation

procedure ReResetLocale;
var
  I: Integer;
begin
  ReLocaleAlnum := [48..57, 65..90, 97..122];
  for I := 0 to 255 do
  begin
    ReLocaleLower[I] := I;
    ReLocaleUpper[I] := I;
  end;
  for I := Ord('A') to Ord('Z') do
  begin
    ReLocaleLower[I] := I + 32;
    ReLocaleUpper[I + 32] := I;
  end;
end;

{ the small letter of a character }
function ReUniLower(CP: Integer): Integer;
{ RE_LOWER_MAP is stored as flattened (from,to) pairs sorted by from;
  use a direct binary search over pair starts. }
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(RE_LOWER_MAP) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < RE_LOWER_MAP[Mid * 2] then
      Hi := Mid - 1
    else if CP > RE_LOWER_MAP[Mid * 2] then
      Lo := Mid + 1
    else
      Exit(RE_LOWER_MAP[Mid * 2 + 1]);
  end;
  { not in the table: it has no other form }
  Result := CP;
end;

{ the capital letter, from a table built in the same way }
function ReUniUpper(CP: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(RE_UPPER_MAP) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < RE_UPPER_MAP[Mid * 2] then
      Hi := Mid - 1
    else if CP > RE_UPPER_MAP[Mid * 2] then
      Lo := Mid + 1
    else
      Exit(RE_UPPER_MAP[Mid * 2 + 1]);
  end;
  Result := CP;
end;

{ only A to Z change }
function AsciiLower(CP: Integer): Integer;
begin
  if (CP >= 65) and (CP <= 90) then
    Result := CP + 32
  else
    Result := CP;
end;

{ is CP in one of the sorted ranges? pairs of first and last }
function InRanges(const Flat: array of Integer; CP: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(Flat) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < Flat[Mid * 2] then
      Hi := Mid - 1
    else if CP > Flat[Mid * 2 + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

{ what \w matches }
function IsWordCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if CP < 128 then
    { Unicode and ASCII word definitions coincide below 128 }
    Result := ((CP >= 48) and (CP <= 57)) or ((CP >= 65) and (CP <= 90)) or
      ((CP >= 97) and (CP <= 122)) or (CP = 95)
  else if AsciiOnly then
    Result := False
  else
    Result := InRanges(RE_WORD_RANGES, CP);
end;

{ what \w matches with the flag LOCALE; its subjects are bytes }
function IsLocaleWord(CP: Integer): Boolean;
begin
  Result := (CP = Ord('_')) or ((CP < 256) and (Byte(CP) in ReLocaleAlnum));
end;

{ the letters that \b looks for; Kind is 0 for Unicode, 1 for ASCII and 2 for
  the locale }
function IsBoundaryWord(CP, Kind: Integer): Boolean;
begin
  if Kind = 2 then
    Result := IsLocaleWord(CP)
  else
    Result := IsWordCP(CP, Kind <> 0);
end;

{ what \d matches }
function IsDigitCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if CP < 128 then
    Result := (CP >= 48) and (CP <= 57)
  else if AsciiOnly then
    Result := False
  else
    Result := InRanges(RE_DIGIT_RANGES, CP);
end;

{ what \s matches }
function IsSpaceCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if AsciiOnly then
    Result := ((CP >= 9) and (CP <= 13)) or (CP = 32)
  else if CP < 128 then
    { Unicode space below 128 also includes FS/GS/RS/US (28..31) }
    Result := ((CP >= 9) and (CP <= 13)) or (CP >= 28) and (CP <= 32)
  else
    Result := InRanges(RE_SPACE_RANGES, CP);
end;

{ the characters that end a line }
function IsLineBreakCP(CP: Integer): Boolean;
begin
  Result := (CP = 10) or (CP = 11) or (CP = 12) or (CP = 13) or
    (CP = 28) or (CP = 29) or (CP = 133) or (CP = 8232) or (CP = 8233);
end;

{ a category and its opposite have neighbouring numbers }
function CatMatches(Cat: Integer; CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  case Cat of
    0: Result := IsDigitCP(CP, AsciiOnly);
    1: Result := not IsDigitCP(CP, AsciiOnly);
    2: Result := IsSpaceCP(CP, AsciiOnly);
    3: Result := not IsSpaceCP(CP, AsciiOnly);
    4: Result := IsWordCP(CP, AsciiOnly);
    5: Result := not IsWordCP(CP, AsciiOnly);
    6: Result := IsLineBreakCP(CP);
    7: Result := not IsLineBreakCP(CP);
  else
    Result := False;
  end;
end;

{ the place of a small letter in the pairs of _casefix, or -1 }
function CasefixIndex(LoKey: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := High(RE_CASEFIX_KEYS);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if LoKey < RE_CASEFIX_KEYS[Mid] then
      Hi := Mid - 1
    else if LoKey > RE_CASEFIX_KEYS[Mid] then
      Lo := Mid + 1
    else
      Exit(Mid);
  end;
  Result := -1;
end;

{ is CP one of those that count as equal to the small letter LoKey? }
function CasefixContains(LoKey, CP: Integer): Boolean;
var
  Index, I: Integer;
begin
  Index := CasefixIndex(LoKey);
  if Index >= 0 then
    { the values of one key stand side by side }
    for I := RE_CASEFIX_STARTS[Index] to RE_CASEFIX_STARTS[Index + 1] - 1 do
      if RE_CASEFIX_VALS[I] = CP then
        Exit(True);
  Result := False;
end;

{ are the two the same character? Mode says how to treat case }
function FoldEq(PatCP, SubjCP, Mode: Integer): Boolean;
var
  LoPat, LoSubj: Integer;
begin
  if Mode = 0 then
    Exit(PatCP = SubjCP);
  { char_loc_ignore: the character of the pattern as it is }
  if Mode = LITMODE_LOCALE then
    Exit((SubjCP = PatCP) or (ReLocaleLower[SubjCP and 255] = PatCP) or
      (ReLocaleUpper[SubjCP and 255] = PatCP));
  { A to Z only }
  if Mode = 2 then
    Exit(AsciiLower(PatCP) = AsciiLower(SubjCP));
  { Unicode ignorecase (CPython LITERAL_UNI_IGNORE): tolower equality
    plus _casefix extras for the lowercased pattern char. }
  LoPat := ReUniLower(PatCP);
  LoSubj := ReUniLower(SubjCP);
  if LoSubj = LoPat then
    Exit(True);
  Result := CasefixContains(LoPat, LoSubj);
end;

{ the same for a character of a group that has to come again: CPython only
  compares the small letters there, without the extra pairs }
function BackrefEq(GroupCP, SubjCP, Mode: Integer): Boolean;
begin
  if Mode = 1 then
    Exit(ReUniLower(GroupCP) = ReUniLower(SubjCP));
  if Mode = LITMODE_LOCALE then
    Exit(ReLocaleLower[GroupCP and 255] = ReLocaleLower[SubjCP and 255]);
  Result := FoldEq(GroupCP, SubjCP, Mode);
end;

{ without looking at case or at [^...] }
function CharsetRawMatch(const CS: TReCharset; CP: Integer): Boolean;
var
  I: Integer;
begin
  { the bits for the first 128 codes answer at once }
  if CP < 128 then
  begin
    if CP < 64 then
      Exit(((CS.AsciiLo shr UInt32(CP)) and UInt64(1)) <> 0)
    else
      Exit(((CS.AsciiHi shr UInt32(CP - 64)) and UInt64(1)) <> 0);
  end;
  { then the ranges, then the categories }
  for I := 0 to High(CS.RangesLo) do
    if (CP >= CS.RangesLo[I]) and (CP <= CS.RangesHi[I]) then
      Exit(True);
  for I := 0 to High(CS.Cats) do
    if CatMatches(CS.Cats[I], CP, CS.AsciiOnly) then
      Exit(True);
  Result := False;
end;

{ is CP one of the characters or ranges of the set? Categories do not count:
  \w asks for the character itself, not for one that is equal to it }
function CharsetHasLetter(const CS: TReCharset; CP: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(CS.RangesLo) do
    if (CP >= CS.RangesLo[I]) and (CP <= CS.RangesHi[I]) then
      Exit(True);
  Result := False;
end;

{ does the set have Low or a character whose small letter is Low? }
function AnyWithLower(const CS: TReCharset; Low: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  if CharsetHasLetter(CS, Low) then
    Exit(True);
  { the first pair of Low }
  Lo := 0;
  Hi := Length(RE_LOWER_BACK) div 2;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if RE_LOWER_BACK[Mid * 2] < Low then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  while (Lo < Length(RE_LOWER_BACK) div 2) and
    (RE_LOWER_BACK[Lo * 2] = Low) do
  begin
    if CharsetHasLetter(CS, RE_LOWER_BACK[Lo * 2 + 1]) then
      Exit(True);
    Inc(Lo);
  end;
  Result := False;
end;

{ SRE(charset) for the flag LOCALE, with [^...] but without case }
function LocaleCharset(const CS: TReCharset; CP: Integer): Boolean;
var
  I: Integer;
  Found: Boolean;
begin
  Found := CharsetHasLetter(CS, CP);
  if not Found then
    for I := 0 to High(CS.Cats) do
    begin
      { 4 is \w and 5 is \W }
      if CS.Cats[I] = 4 then
        Found := IsLocaleWord(CP)
      else if CS.Cats[I] = 5 then
        Found := not IsLocaleWord(CP)
      else
        Found := CatMatches(CS.Cats[I], CP, True);
      if Found then
        Break;
    end;
  Result := Found <> CS.Negate;
end;

{ SRE(charset_loc_ignore): the small or the capital letter is in the set }
function LocaleCharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
var
  Lo, Up: Integer;
begin
  if not CS.IgnoreCase then
    Exit(LocaleCharset(CS, CP));
  Lo := ReLocaleLower[CP and 255];
  if LocaleCharset(CS, Lo) then
    Exit(True);
  Up := ReLocaleUpper[CP and 255];
  Result := (Up <> Lo) and LocaleCharset(CS, Up);
end;

{ the full answer for one character }
function CharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
var
  J, Key, Low: Integer;
  Found: Boolean;
begin
  if CS.Locale then
    Exit(LocaleCharsetMatch(CS, CP));
  if CP < 128 then
  begin
    { Inline bitmap test (same bits CharsetRawMatch checks): the
      common path needs no further work unless ignorecase must
      look for case variants of a non-matching char. }
    if CP < 64 then
      Found := ((CS.AsciiLo shr UInt32(CP)) and UInt64(1)) <> 0
    else
      Found := ((CS.AsciiHi shr UInt32(CP - 64)) and UInt64(1)) <> 0;
    if Found or (not CS.IgnoreCase) then
    begin
      if CS.Negate then
        Result := not Found
      else
        Result := Found;
      Exit;
    end;
  end
  else
    Found := CharsetRawMatch(CS, CP);
  { not found: try the other forms of the letter }
  if (not Found) and CS.IgnoreCase and CS.AsciiOnly then
    { with the flag ASCII only A to Z have two forms }
    Found := CharsetRawMatch(CS, AsciiLower(CP)) or
      ((CP >= Ord('a')) and (CP <= Ord('z')) and
      CharsetRawMatch(CS, CP - 32))
  else if (not Found) and CS.IgnoreCase then
  begin
    { every character with the same small letter, and those of the small
      letters that count as equal to it }
    Low := ReUniLower(CP);
    Found := AnyWithLower(CS, Low);
    if not Found then
    begin
      Key := CasefixIndex(Low);
      if Key >= 0 then
        for J := RE_CASEFIX_STARTS[Key] to RE_CASEFIX_STARTS[Key + 1] - 1 do
          if AnyWithLower(CS, RE_CASEFIX_VALS[J]) then
          begin
            Found := True;
            Break;
          end;
    end;
  end;
  { [^...] turns the answer round }
  if CS.Negate then
    Result := not Found
  else
    Result := Found;
end;

{ a copy of its own }
function CloneInts(const A: TIntArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

{ reuses the memory of the target when it is big enough }
procedure CopyIntsInto(var Dst: TIntArray; const Src: TIntArray);
begin
  if Length(Dst) < Length(Src) then
    SetLength(Dst, Length(Src));
  if Length(Src) > 0 then
    Move(Src[0], Dst[0], Length(Src) * SizeOf(Integer));
  SetLength(Dst, Length(Src));
end;

{ copy a state into a used one, keeping its arrays }
procedure CloneIntoState(var Dst: TVMState; const Src: TVMState);
begin
  Dst.PC := Src.PC;
  Dst.SP := Src.SP;
  Dst.LastGroup := Src.LastGroup;
  Dst.Kind := Src.Kind;
  Dst.RepNext := Src.RepNext;
  Dst.RepStep := Src.RepStep;
  Dst.RepBound := Src.RepBound;
  Dst.RepStart := Src.RepStart;
  Dst.RepExit := Src.RepExit;
  CopyIntsInto(Dst.Saves, Src.Saves);
  CopyIntsInto(Dst.Counters, Src.Counters);
  CopyIntsInto(Dst.IterStarts, Src.IterStarts);
  CopyIntsInto(Dst.AtomStack, Src.AtomStack);
end;

{ copy a state into a new one }
function CloneState(const S: TVMState): TVMState;
begin
  Result.PC := S.PC;
  Result.SP := S.SP;
  Result.LastGroup := S.LastGroup;
  Result.Kind := S.Kind;
  Result.RepNext := S.RepNext;
  Result.RepStep := S.RepStep;
  Result.RepBound := S.RepBound;
  Result.RepStart := S.RepStart;
  Result.RepExit := S.RepExit;
  Result.Saves := CloneInts(S.Saves);
  Result.Counters := CloneInts(S.Counters);
  Result.IterStarts := CloneInts(S.IterStarts);
  Result.AtomStack := CloneInts(S.AtomStack);
end;

{ one step of a repeat of a single character }
function UnitMatches(Prog: TReProgram; const U: TReInstr;
  CP: Integer): Boolean;
begin
  case U.Op of
    OP_LITERAL: Result := FoldEq(U.Ch, CP, U.X);
    OP_NOT_LITERAL: Result := not FoldEq(U.Ch, CP, U.X);
    OP_ANY: Result := CP <> 10;
    OP_ANY_ALL: Result := True;
    OP_CLASS: Result := CharsetMatch(Prog.Charsets[U.CharsetIdx], CP);
  else
    Result := False;
  end;
end;

{ for the unit Re, which tests the first character itself }
function ReCharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
begin
  Result := CharsetMatch(CS, CP);
end;

function ReFoldEq(PatCP, SubjCP, Mode: Integer): Boolean;
begin
  Result := FoldEq(PatCP, SubjCP, Mode);
end;

{ run a part of the program; the stack holds the choices still open }
function RunCore(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer;
  WS: PReVMWorkspace; Depth: Integer; Base: Integer): Boolean;
var
  Stack: array of TVMState;
  StackLen: Integer;
  Cur: TVMState;
  Failed: Boolean;
  I: Integer;
  AttemptSaves: TIntArray;
  AttemptEnd, AttemptLastGroup: Integer;
  UnitInstr: TReInstr;
  UseWS: Boolean;
  NextWS: PReVMWorkspace;
  TmpSP, OrigSP: Integer;
  N64, Cand, NextN: Int64;
  Ok: Boolean;
  G, S0, E0, K: Integer;
  Cnt: Int64;

  { remember this state, to come back to it when the way ahead fails }
  procedure PushState(const S: TVMState);
  begin
    { the shared stack: the old arrays of this place are used again }
    if UseWS then
    begin
      if StackLen >= Length(WS^.Stack) then
      begin
        SetLength(WS^.Stack, (Length(WS^.Stack) * 2) + 16);
        Stack := WS^.Stack;
      end;
      CloneIntoState(Stack[StackLen], S);
    end
    else
    begin
      if StackLen >= Length(Stack) then
        SetLength(Stack, (Length(Stack) * 2) + 16);
      Stack[StackLen] := CloneState(S);
    end;
    Inc(StackLen);
  end;

begin
  Result := False;
  EndPos := StartPos;
  { the workspace has eight levels; deeper ones use their own memory }
  UseWS := (WS <> nil) and (Depth < 8);
  FillChar(Cur, SizeOf(Cur), 0);
  Cur.PC := RangeStart;
  Cur.SP := StartPos;
  if UseWS then
  begin
    Stack := WS^.Stack;
    { this run may not go below Base, the part of its caller }
    StackLen := Base;
    if Length(WS^.SlotSaves[Depth]) < Length(Saves) then
      SetLength(WS^.SlotSaves[Depth], Length(Saves));
    SetLength(WS^.SlotSaves[Depth], Length(Saves));
    if Length(Saves) > 0 then
      Move(Saves[0], WS^.SlotSaves[Depth][0], Length(Saves) * SizeOf(Integer));
    Cur.Saves := WS^.SlotSaves[Depth];
    if Length(WS^.SlotCounters[Depth]) <> Prog.CounterCount then
      SetLength(WS^.SlotCounters[Depth], Prog.CounterCount);
    Cur.Counters := WS^.SlotCounters[Depth];
    if Length(WS^.SlotIterStarts[Depth]) <> Prog.CounterCount then
      SetLength(WS^.SlotIterStarts[Depth], Prog.CounterCount);
    Cur.IterStarts := WS^.SlotIterStarts[Depth];
    { -1: no round of the loop has begun }
    for I := 0 to Prog.CounterCount - 1 do
    begin
      Cur.Counters[I] := 0;
      Cur.IterStarts[I] := -1;
    end;
  end
  else
  begin
    Stack := nil;
    SetLength(Stack, 16);
    { the stack is its own, so there is no part of the caller in it }
    StackLen := 0;
    Base := 0;
    Cur.Saves := CloneInts(Saves);
    SetLength(Cur.Counters, Prog.CounterCount);
    SetLength(Cur.IterStarts, Prog.CounterCount);
    for I := 0 to High(Cur.Counters) do
    begin
      Cur.Counters[I] := 0;
      Cur.IterStarts[I] := -1;
    end;
  end;
  Cur.AtomStack := nil;
  Cur.LastGroup := 0;
  { one way after the other }
  while True do
  begin
    Failed := False;
    { follow this way until it matches or fails }
    while True do
    begin
      { the end of the part: a match, if it is long enough }
      if Cur.PC >= RangeEnd then
      begin
        if (RequireEnd and (Cur.SP <> Limit)) or
          (MustAdvance and (Cur.SP = StartPos)) then
        begin
          Failed := True;
          Break;
        end;
        Saves := Cur.Saves;
        EndPos := Cur.SP;
        LastGroup := Cur.LastGroup;
        if UseWS then
          WS^.Stack := Stack;
        Exit(True);
      end;
      case Prog.Code[Cur.PC].Op of
        OP_SUCCESS:
          begin
            if (RequireEnd and (Cur.SP <> Limit)) or
              (MustAdvance and (Cur.SP = StartPos)) then
            begin
              Failed := True;
              Break;
            end;
            Saves := Cur.Saves;
            EndPos := Cur.SP;
            LastGroup := Cur.LastGroup;
            if UseWS then
              WS^.Stack := Stack;
            Exit(True);
          end;
        { a character: compare, then go on in text and program }
        OP_LITERAL:
          if (Cur.SP < Limit) and
            FoldEq(Prog.Code[Cur.PC].Ch, Subject[Cur.SP], Prog.Code[Cur.PC].X) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_NOT_LITERAL:
          if (Cur.SP < Limit) and
            (not FoldEq(Prog.Code[Cur.PC].Ch, Subject[Cur.SP], Prog.Code[Cur.PC].X)) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_ANY:
          if (Cur.SP < Limit) and (Subject[Cur.SP] <> 10) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_ANY_ALL:
          if Cur.SP < Limit then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_CLASS:
          if (Cur.SP < Limit) and
            CharsetMatch(Prog.Charsets[Prog.Code[Cur.PC].CharsetIdx], Subject[Cur.SP]) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        { the start or the end of a group }
        OP_SAVE:
          begin
            Cur.Saves[Prog.Code[Cur.PC].X] := Cur.SP;
            { the end of a group makes it the last one }
            if Odd(Prog.Code[Cur.PC].X) and (Prog.Code[Cur.PC].X > 1) then
              Cur.LastGroup := Prog.Code[Cur.PC].X div 2;
            Inc(Cur.PC);
          end;
        { try X now and keep Y for later }
        OP_SPLIT:
          begin
            PushState(Cur);
            Stack[StackLen - 1].PC := Prog.Code[Cur.PC].Y;
            Cur.PC := Prog.Code[Cur.PC].X;
          end;
        OP_JMP:
          Cur.PC := Prog.Code[Cur.PC].X;
        { the group's text must come again }
        OP_BACKREF:
          begin
            G := Prog.Code[Cur.PC].Ch;
            S0 := Cur.Saves[G * 2];
            E0 := Cur.Saves[G * 2 + 1];
            { a group that has not matched cannot come again }
            if (S0 < 0) or (E0 < 0) then
              Failed := True
            else
            begin
              K := E0 - S0;
              { it must fit into what is left }
              Ok := Cur.SP + K <= Limit;
              if Ok then
                for I := 0 to K - 1 do
                  if not BackrefEq(Subject[S0 + I], Subject[Cur.SP + I],
                    Prog.Code[Cur.PC].X) then
                begin
                  Ok := False;
                  Break;
                end;
              if Ok then
              begin
                Inc(Cur.SP, K);
                Inc(Cur.PC);
              end
              else
                Failed := True;
            end;
          end;
        { go on, or jump to the "no" part }
        OP_GROUP_EXISTS:
          if Cur.Saves[Prog.Code[Cur.PC].Ch * 2] >= 0 then
            Inc(Cur.PC)
          else
            Cur.PC := Prog.Code[Cur.PC].Y;
        { a condition on the place; nothing is read }
        OP_AT:
          begin
            Ok := False;
            case Prog.Code[Cur.PC].X of
              { the start of the text }
              0, 2: Ok := Cur.SP = 0;
              { the start of a line }
              1: Ok := (Cur.SP = 0) or
                ((Cur.SP > 0) and (Subject[Cur.SP - 1] = 10));
              { the end, or before a line break at the end }
              5: Ok := (Cur.SP = Limit) or
                ((Cur.SP = Limit - 1) and (Cur.SP >= 0) and
                  (Subject[Cur.SP] = 10));
              { the end of a line }
              6: Ok := (Cur.SP = Limit) or
                ((Cur.SP < Limit) and (Subject[Cur.SP] = 10));
              { the very end }
              7: Ok := Cur.SP = Limit;
              { a word boundary: one side is a letter, the other is not }
              3, 4:
                begin
                  { in an empty text neither \b nor \B matches }
                  if Limit = 0 then
                  begin
                    Ok := False;
                    Failed := True;
                    Break;
                  end;
                  Ok := False;
                  { turned round for each side that has a letter }
                  if (Cur.SP > 0) and IsBoundaryWord(Subject[Cur.SP - 1],
                    Prog.Code[Cur.PC].Y) then
                    Ok := not Ok;
                  if (Cur.SP < Limit) and IsBoundaryWord(Subject[Cur.SP],
                    Prog.Code[Cur.PC].Y) then
                    Ok := not Ok;
                  { \B is the opposite }
                  if Prog.Code[Cur.PC].X = 4 then
                    Ok := not Ok;
                end;
            else
              Ok := False;
            end;
            if Ok then
              Inc(Cur.PC)
            else
              Failed := True;
          end;
        { take as many as possible in one go }
        OP_REPEAT_ONE:
          begin
            UnitInstr := Prog.Units[Prog.Code[Cur.PC].UnitIdx];
            N64 := 0;
            TmpSP := Cur.SP;
            OrigSP := Cur.SP;
            while (N64 < Prog.Code[Cur.PC].MaxRep) and (TmpSP < Limit) and
              UnitMatches(Prog, UnitInstr, Subject[TmpSP]) do
            begin
              Inc(N64);
              Inc(TmpSP);
            end;
            { too few; an end before the start has no room for a repeat,
              not even for one of nothing }
            if (N64 < Prog.Code[Cur.PC].MinRep) or (OrigSP > Limit) then
              Failed := True
            { nothing to come back to }
            else if Prog.Code[Cur.PC].Possessive then
            begin
              Cur.SP := TmpSP;
              Inc(Cur.PC);
            end
            { as many as possible; one less for each time we come back }
            else if Prog.Code[Cur.PC].Greedy then
            begin
              if N64 > Prog.Code[Cur.PC].MinRep then
              { one entry on the stack stands for all shorter lengths }
              begin
                PushState(Cur);
                Stack[StackLen - 1].Kind := 1;
                Stack[StackLen - 1].RepNext := N64 - 1;
                Stack[StackLen - 1].RepStep := -1;
                Stack[StackLen - 1].RepBound := Prog.Code[Cur.PC].MinRep;
                Stack[StackLen - 1].RepStart := OrigSP;
                Stack[StackLen - 1].RepExit := Cur.PC + 1;
              end;
              Cur.SP := TmpSP;
              Inc(Cur.PC);
            end
            { as few as possible; one more each time }
            else
            begin
              if N64 > Prog.Code[Cur.PC].MinRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].Kind := 1;
                Stack[StackLen - 1].RepNext := Prog.Code[Cur.PC].MinRep + 1;
                Stack[StackLen - 1].RepStep := 1;
                Stack[StackLen - 1].RepBound := N64;
                Stack[StackLen - 1].RepStart := OrigSP;
                Stack[StackLen - 1].RepExit := Cur.PC + 1;
              end;
              Cur.SP := OrigSP + Integer(Prog.Code[Cur.PC].MinRep);
              Inc(Cur.PC);
            end;
          end;
        { before the first round }
        OP_COUNTER_INIT:
          begin
            Cur.Counters[Prog.Code[Cur.PC].X] := 0;
            Cur.IterStarts[Prog.Code[Cur.PC].X] := -1;
            Inc(Cur.PC);
          end;
        { the head of a loop: decide about another round }
        OP_REPEAT_LOOP:
          begin
            Cnt := Cur.Counters[Prog.Code[Cur.PC].X];
            { not enough rounds yet }
            if Cnt < Prog.Code[Cur.PC].MinRep then
            begin
              Cur.Counters[Prog.Code[Cur.PC].X] := Integer(Cnt + 1);
              Cur.IterStarts[Prog.Code[Cur.PC].X] := Cur.SP;
              Cur.PC := Prog.Code[Cur.PC].Y;
            end
            { the last round matched nothing: another one would do the same }
            else if (Cur.IterStarts[Prog.Code[Cur.PC].X] >= 0) and
              (Cur.SP = Cur.IterStarts[Prog.Code[Cur.PC].X]) then
              Cur.PC := Prog.Code[Cur.PC].Z
            else if Prog.Code[Cur.PC].Greedy then
            begin
              { try a round; leaving the loop is kept for later }
              if Cnt < Prog.Code[Cur.PC].MaxRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].PC := Prog.Code[Cur.PC].Z;
                Cur.Counters[Prog.Code[Cur.PC].X] := Integer(Cnt + 1);
                Cur.IterStarts[Prog.Code[Cur.PC].X] := Cur.SP;
                Cur.PC := Prog.Code[Cur.PC].Y;
              end
              else
                Cur.PC := Prog.Code[Cur.PC].Z;
            end
            { leave the loop now; another round is kept for later }
            else
            begin
              if Cnt < Prog.Code[Cur.PC].MaxRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].Counters[Prog.Code[Cur.PC].X] := Integer(Cnt + 1);
                Stack[StackLen - 1].IterStarts[Prog.Code[Cur.PC].X] := Cur.SP;
                Stack[StackLen - 1].PC := Prog.Code[Cur.PC].Y;
              end;
              Cur.PC := Prog.Code[Cur.PC].Z;
            end;
          end;
        { remember how many choices were open }
        OP_ATOMIC_BEGIN:
          begin
            SetLength(Cur.AtomStack, Length(Cur.AtomStack) + 1);
            Cur.AtomStack[High(Cur.AtomStack)] := StackLen;
            Inc(Cur.PC);
          end;
        { forget all choices made since then }
        OP_ATOMIC_END:
          begin
            if Length(Cur.AtomStack) > 0 then
            begin
              StackLen := Cur.AtomStack[High(Cur.AtomStack)];
              SetLength(Cur.AtomStack, Length(Cur.AtomStack) - 1);
            end;
            Inc(Cur.PC);
          end;
        { run the body by itself; the place in the text does not change }
        OP_ASSERT, OP_ASSERT_NOT:
          begin
            { the next level can share the workspace while there is one }
            if (WS <> nil) and (Depth + 1 < 8) then
              NextWS := WS
            else
              NextWS := nil;
            { it may have grown here, and may grow again below }
            if UseWS then
              WS^.Stack := Stack;
            AttemptSaves := CloneInts(Cur.Saves);
            AttemptLastGroup := Cur.LastGroup;
            { look ahead from here }
            if Prog.Code[Cur.PC].X >= 0 then
            begin
              Ok := RunCore(Prog, Subject, Prog.Code[Cur.PC].Y, Prog.Code[Cur.PC].Ch,
                Cur.SP, Limit, False, False, AttemptSaves, AttemptEnd,
                AttemptLastGroup, NextWS, Depth + 1, StackLen);
              if UseWS then
                Stack := WS^.Stack;
            end
            { look behind: start as many characters back }
            else
            begin
              if Cur.SP - Prog.Code[Cur.PC].Z < 0 then
                Ok := False
              else
              begin
                Ok := RunCore(Prog, Subject, Prog.Code[Cur.PC].Y, Prog.Code[Cur.PC].Ch,
                  Cur.SP - Prog.Code[Cur.PC].Z, Limit, False, False, AttemptSaves,
                  AttemptEnd, AttemptLastGroup, NextWS, Depth + 1,
                  { the body must end exactly here }
                  StackLen) and (AttemptEnd = Cur.SP);
                if UseWS then
                  Stack := WS^.Stack;
              end;
            end;
            if Prog.Code[Cur.PC].Op = OP_ASSERT then
            begin
              { what the body saved stays valid }
              if Ok then
              begin
                if UseWS then
                  CopyIntsInto(Cur.Saves, AttemptSaves)
                else
                  Cur.Saves := AttemptSaves;
                { go on behind the body and its jump }
                Cur.LastGroup := AttemptLastGroup;
                Cur.PC := Prog.Code[Cur.PC].Ch + 1;
              end
              else
                Failed := True;
            end
            else
            begin
              if not Ok then
                Cur.PC := Prog.Code[Cur.PC].Ch + 1
              else
                Failed := True;
            end;
          end;
      else
        Failed := True;
      end;
      { this way is a dead end }
      if Failed then
        Break;
    end;
    { no choice left: no match }
    if StackLen <= Base then
    begin
      if UseWS then
        WS^.Stack := Stack;
      Exit(False);
    end;
    { take back the last choice }
    Dec(StackLen);
    if UseWS then
      CloneIntoState(Cur, Stack[StackLen])
    else
      Cur := Stack[StackLen];
    { the entry of a repeat of single characters }
    if Cur.Kind = 1 then
    begin
      Cand := Cur.RepNext;
      NextN := Cand + Cur.RepStep;
      { there are more lengths to try after this one: keep the entry }
      if ((Cur.RepStep > 0) and (NextN <= Cur.RepBound)) or
        ((Cur.RepStep < 0) and (NextN >= Cur.RepBound)) then
      begin
        PushState(Cur);
        Stack[StackLen - 1].RepNext := NextN;
      end;
      Cur.Kind := 0;
      { continue behind the repeat with this length }
      Cur.SP := Cur.RepStart + Integer(Cand);
      Cur.PC := Cur.RepExit;
    end;
  end;
end;


{ without a workspace }
function ReVMMatchRange(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer): Boolean;
begin
  Result := RunCore(Prog, Subject, RangeStart, RangeEnd, StartPos, Limit,
    RequireEnd, MustAdvance, Saves, EndPos, LastGroup,
    nil, 0, 0);
end;

{ with the workspace of the caller }
function ReVMMatchRangeWS(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer; var WS: TReVMWorkspace): Boolean;
begin
  Result := RunCore(Prog, Subject, RangeStart, RangeEnd, StartPos, Limit,
    RequireEnd, MustAdvance, Saves, EndPos, LastGroup,
    @WS, 0, 0);
end;


initialization
  ReResetLocale;
end.
