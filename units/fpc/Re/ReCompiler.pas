unit ReCompiler;

{ ReCompiler - transliteration of CPython Lib/re/_compiler.py (3.12
  branch, SHA 40533a4) onto an internal bytecode mirroring the sre
  opcode structure. Documented internal-representation deviations
  (semantics preserved, verified differentially):
    - CPython's BIGCHARSET optimization is not reproduced; charsets
      are stored as (negate, ranges, categories, ignorecase) plus a
      128-bit ASCII raw-match bitmap built at compile time (VM fast
      path for codepoints < 128; ranges/categories above that).
    - Simple (single-unit) repeats compile to a REPEAT_ONE fast loop
      with retry frames (O(1) backtrack memory); non-simple repeats
      use explicit counter instructions, and non-simple possessive
      repeats compile as atomic-wrapped greedy repeats.
    - The INFO prefix block is not emitted (matching semantics only).
    - Case-insensitive matching uses the VM's fold equality
      (tolower + _casefix extras) instead of compiler-emitted
      *_UNI_IGNORE opcode variants. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ReParser;

const
  OP_SUCCESS = 1;
  OP_LITERAL = 10;
  OP_NOT_LITERAL = 11;
  OP_ANY = 2;
  OP_ANY_ALL = 3;
  OP_CLASS = 30;
  OP_SPLIT = 31;
  OP_JMP = 32;
  OP_SAVE = 33;
  OP_BACKREF = 34;
  OP_GROUP_EXISTS = 35;
  OP_ASSERT = 36;
  OP_ASSERT_NOT = 37;
  OP_AT = 38;
  OP_COUNTER_INIT = 39;
  OP_REPEAT_LOOP = 40;
  OP_ATOMIC_BEGIN = 41;
  OP_ATOMIC_END = 42;
  OP_REPEAT_ONE = 43;

  { literal ignorecase modes }
  LITMODE_NONE = 0;
  LITMODE_UNI = 1;
  LITMODE_ASCII = 2;
  LITMODE_LOCALE = 3;

type
  TReCharset = record
    Negate: Boolean;
    IgnoreCase: Boolean;
    AsciiOnly: Boolean;
    { the letters are those of the locale, see ReVM }
    Locale: Boolean;
    RangesLo: TIntArray;
    RangesHi: TIntArray;
    Cats: TIntArray;
    AsciiLo: UInt64;  { raw-match bitmap for codepoints 0..63 }
    AsciiHi: UInt64;  { raw-match bitmap for codepoints 64..127 }
  end;

  TReInstr = record
    Op: Integer;
    Ch: Integer;
    X: Integer;
    Y: Integer;
    Z: Integer;
    MinRep: Int64;
    MaxRep: Int64;
    Greedy: Boolean;
    Possessive: Boolean;
    CharsetIdx: Integer;
    UnitIdx: Integer;
  end;

  TReProgram = class
  public
    Code: array of TReInstr;
    Units: array of TReInstr;
    Charsets: array of TReCharset;
    Groups: Integer;
    CounterCount: Integer;
    constructor Create;
  end;

function ReCompileProgram(Sub: TReSubPattern;
  EffectiveFlags: Integer): TReProgram;

implementation

constructor TReProgram.Create;
begin
  inherited Create;
  Code := nil;
  Charsets := nil;
  Groups := 0;
  CounterCount := 0;
end;

{ walks through the parsed pattern and writes the instructions }
type
  TCompiler = class
  private
    Prog: TReProgram;
    function Emit(Op: Integer): Integer;
    function CombineFlags(Flags, AddF, DelF: Integer): Integer;
    procedure CompileSeq(Sub: TReSubPattern; Flags: Integer);
    procedure CompileNode(const Node: TReNode; Flags: Integer);
    function IgnoreMode(Flags: Integer): Integer;
    procedure CompileCharset(const Node: TReNode; Flags: Integer);
    function AddCharset(const Node: TReNode; Flags: Integer): Integer;
    function SimpleUnit(Sub: TReSubPattern; Flags: Integer;
      out UnitNode: TReNode; out UnitFlags: Integer): Boolean;
    function TryRepeatOne(const Node: TReNode; Flags: Integer): Boolean;
  public
    constructor Create;
    function Run(Sub: TReSubPattern; Flags: Integer): TReProgram;
  end;

constructor TCompiler.Create;
begin
  inherited Create;
  Prog := TReProgram.Create;
end;

{ add an instruction and give its number; the caller fills it in }
function TCompiler.Emit(Op: Integer): Integer;
begin
  SetLength(Prog.Code, Length(Prog.Code) + 1);
  Result := High(Prog.Code);
  FillChar(Prog.Code[Result], SizeOf(TReInstr), 0);
  Prog.Code[Result].Op := Op;
  { -1 means none, as 0 is a real number here }
  Prog.Code[Result].CharsetIdx := -1;
  Prog.Code[Result].UnitIdx := -1;
end;

{ the flags inside a group such as (?i-s:...) }
function TCompiler.CombineFlags(Flags, AddF, DelF: Integer): Integer;
begin
  { a, L and u replace each other }
  if (AddF and TYPE_FLAGS) <> 0 then
    Flags := Flags and (not TYPE_FLAGS);
  Result := (Flags or AddF) and (not DelF);
end;

{ how the matcher has to compare a character }
function TCompiler.IgnoreMode(Flags: Integer): Integer;
begin
  if (Flags and RE_FLAG_IGNORECASE) = 0 then
    Result := LITMODE_NONE
  else if (Flags and RE_FLAG_LOCALE) <> 0 then
    Result := LITMODE_LOCALE
  { a bytes pattern has neither of the two flags }
  else if (Flags and RE_FLAG_UNICODE) = 0 then
    Result := LITMODE_ASCII
  else
    Result := LITMODE_UNI;
end;

{ does the character belong to the category? only for codes below 128 }
function AsciiCatMatches(Cat, CP: Integer; AsciiOnly: Boolean): Boolean;
var
  IsDig, IsSpc, IsWrd, IsLB: Boolean;
begin
  IsDig := (CP >= 48) and (CP <= 57);
  if AsciiOnly then
    IsSpc := ((CP >= 9) and (CP <= 13)) or (CP = 32)
  else
    { Unicode space below 128 also includes FS/GS/RS/US (28..31) }
    IsSpc := ((CP >= 9) and (CP <= 13)) or ((CP >= 28) and (CP <= 32));
  { digits, letters and the underscore }
  IsWrd := IsDig or ((CP >= 65) and (CP <= 90)) or
    ((CP >= 97) and (CP <= 122)) or (CP = 95);
  IsLB := (CP >= 10) and (CP <= 13) or (CP = 28) or (CP = 29);
  case Cat of
    0: Result := IsDig;
    1: Result := not IsDig;
    2: Result := IsSpc;
    3: Result := not IsSpc;
    4: Result := IsWrd;
    5: Result := not IsWrd;
    6: Result := IsLB;
    7: Result := not IsLB;
  else
    Result := False;
  end;
end;

{ collect a character class in one record and give its number }
function TCompiler.AddCharset(const Node: TReNode; Flags: Integer): Integer;
var
  CS: TReCharset;
  I, Idx, CP: Integer;
  Raw: Boolean;
  M: TReNode;
begin
  FillChar(CS, SizeOf(CS), 0);
  CS.IgnoreCase := (Flags and RE_FLAG_IGNORECASE) <> 0;
  CS.AsciiOnly := (Flags and RE_FLAG_UNICODE) = 0;
  CS.Locale := (Flags and RE_FLAG_LOCALE) <> 0;
  { the parser puts the mark for [^...] first }
  if (Length(Node.Items) > 0) and (Node.Items[0].Op = ReParser.OP_NEGATE) then
    CS.Negate := True;
  for I := 0 to High(Node.Items) do
  begin
    M := Node.Items[I];
    case M.Op of
      ReParser.OP_NEGATE:
        ;
      { a single character is a range of one }
      ReParser.OP_LITERAL:
        begin
          SetLength(CS.RangesLo, Length(CS.RangesLo) + 1);
          SetLength(CS.RangesHi, Length(CS.RangesHi) + 1);
          CS.RangesLo[High(CS.RangesLo)] := M.Code;
          CS.RangesHi[High(CS.RangesHi)] := M.Code;
        end;
      ReParser.OP_RANGE:
        begin
          SetLength(CS.RangesLo, Length(CS.RangesLo) + 1);
          SetLength(CS.RangesHi, Length(CS.RangesHi) + 1);
          CS.RangesLo[High(CS.RangesLo)] := M.Code;
          CS.RangesHi[High(CS.RangesHi)] := M.Hi;
        end;
      { \d, \w, \s and their opposites }
      ReParser.OP_CATEGORY:
        begin
          SetLength(CS.Cats, Length(CS.Cats) + 1);
          CS.Cats[High(CS.Cats)] := M.Cat;
        end;
    end;
  end;
  { ASCII bitmap (raw match, before Negate/IgnoreCase handling in VM) }
  for CP := 0 to 127 do
  begin
    Raw := False;
    { first the ranges, then the categories }
    for I := 0 to High(CS.RangesLo) do
      if (CP >= CS.RangesLo[I]) and (CP <= CS.RangesHi[I]) then
        Raw := True;
    if not Raw then
      for I := 0 to High(CS.Cats) do
        if AsciiCatMatches(CS.Cats[I], CP, CS.AsciiOnly) then
          Raw := True;
    if Raw then
      { one bit for each code }
      if CP < 64 then
        CS.AsciiLo := CS.AsciiLo or (UInt64(1) shl CP)
      else
        CS.AsciiHi := CS.AsciiHi or (UInt64(1) shl (CP - 64));
  end;
  Idx := Length(Prog.Charsets);
  SetLength(Prog.Charsets, Idx + 1);
  Prog.Charsets[Idx] := CS;
  Result := Idx;
end;

{ one character out of a class }
procedure TCompiler.CompileCharset(const Node: TReNode; Flags: Integer);
begin
  Emit(OP_CLASS);
  Prog.Code[High(Prog.Code)].CharsetIdx := AddCharset(Node, Flags);
end;

{ _simple() transliteration: single unit node, possibly wrapped in
  plain non-capturing SUBPATTERNs. Returns the unit node and the
  effective flags at that node. }
function TCompiler.SimpleUnit(Sub: TReSubPattern; Flags: Integer;
  out UnitNode: TReNode; out UnitFlags: Integer): Boolean;
var
  N: TReNode;
begin
  Result := False;
  if Length(Sub.Data) <> 1 then
    Exit;
  N := Sub.Data[0];
  { look inside a plain group }
  if N.Op = ReParser.OP_SUBPATTERN then
  begin
    { a group that saves its text is not simple }
    if N.Group <> 0 then
      Exit;
    Result := SimpleUnit(N.Child, CombineFlags(Flags, N.AddFlags, N.DelFlags),
      UnitNode, UnitFlags);
    Exit;
  end;
  case N.Op of
    ReParser.OP_LITERAL, ReParser.OP_NOT_LITERAL, ReParser.OP_ANY,
    ReParser.OP_IN, ReParser.OP_CATEGORY:
      begin
        UnitNode := N;
        UnitFlags := Flags;
        Result := True;
      end;
  end;
end;

{ a repeat of one single character runs in a fast loop }
function TCompiler.TryRepeatOne(const Node: TReNode; Flags: Integer): Boolean;
var
  UnitNode, CatNode: TReNode;
  UnitFlags, Idx: Integer;
  U: TReInstr;
begin
  Result := False;
  if not SimpleUnit(Node.Child, Flags, UnitNode, UnitFlags) then
    Exit;
  { the instruction to repeat is kept outside the program }
  FillChar(U, SizeOf(U), 0);
  U.CharsetIdx := -1;
  U.UnitIdx := -1;
  case UnitNode.Op of
    ReParser.OP_LITERAL:
      begin
        U.Op := OP_LITERAL;
        U.Ch := UnitNode.Code;
        U.X := IgnoreMode(UnitFlags);
      end;
    ReParser.OP_NOT_LITERAL:
      begin
        U.Op := OP_NOT_LITERAL;
        U.Ch := UnitNode.Code;
        U.X := IgnoreMode(UnitFlags);
      end;
    ReParser.OP_ANY:
      if (UnitFlags and RE_FLAG_DOTALL) <> 0 then
        U.Op := OP_ANY_ALL
      else
        U.Op := OP_ANY;
    ReParser.OP_IN:
      begin
        U.Op := OP_CLASS;
        U.CharsetIdx := AddCharset(UnitNode, UnitFlags);
      end;
    { a category alone becomes a class with one entry }
    ReParser.OP_CATEGORY:
      begin
        U.Op := OP_CLASS;
        CatNode := UnitNode;
        CatNode.Items := nil;
        SetLength(CatNode.Items, 1);
        CatNode.Items[0] := UnitNode;
        U.CharsetIdx := AddCharset(CatNode, UnitFlags);
      end;
  { anything else needs the general loop }
  else
    Exit;
  end;
  Idx := Length(Prog.Units);
  SetLength(Prog.Units, Idx + 1);
  Prog.Units[Idx] := U;
  { the repeat points to that instruction }
  Emit(OP_REPEAT_ONE);
  Prog.Code[High(Prog.Code)].UnitIdx := Idx;
  Prog.Code[High(Prog.Code)].MinRep := Node.MinRep;
  Prog.Code[High(Prog.Code)].MaxRep := Node.MaxRep;
  Prog.Code[High(Prog.Code)].Greedy := Node.Op <> ReParser.OP_MIN_REPEAT;
  Prog.Code[High(Prog.Code)].Possessive :=
    Node.Op = ReParser.OP_POSSESSIVE_REPEAT;
  Result := True;
end;

{ write the instructions for one node of the pattern }
procedure TCompiler.CompileNode(const Node: TReNode; Flags: Integer);
var
  I, SplitIdx, JmpIdx, AssertIdx, BodyStart, LoopHead, Cid: Integer;
  Jumps: array of Integer;
  SubFlags: Integer;
  Lo, Hi: Int64;
  CatNode: TReNode;
begin
  case Node.Op of
    ReParser.OP_LITERAL:
      begin
        Emit(OP_LITERAL);
        Prog.Code[High(Prog.Code)].Ch := Node.Code;
        Prog.Code[High(Prog.Code)].X := IgnoreMode(Flags);
      end;
    ReParser.OP_NOT_LITERAL:
      begin
        Emit(OP_NOT_LITERAL);
        Prog.Code[High(Prog.Code)].Ch := Node.Code;
        Prog.Code[High(Prog.Code)].X := IgnoreMode(Flags);
      end;
    ReParser.OP_ANY:
      if (Flags and RE_FLAG_DOTALL) <> 0 then
        Emit(OP_ANY_ALL)
      else
        Emit(OP_ANY);
    ReParser.OP_IN:
      CompileCharset(Node, Flags);
    ReParser.OP_CATEGORY:
      begin
        CatNode := Node;
        CatNode.Items := nil;
        SetLength(CatNode.Items, 1);
        CatNode.Items[0] := Node;
        CompileCharset(CatNode, Flags);
      end;
    ReParser.OP_AT:
      begin
        Emit(OP_AT);
        Prog.Code[High(Prog.Code)].X := Node.AtCode;
        { with MULTILINE, ^ and $ also match at line ends }
        if (Node.AtCode = AT_BEGINNING) and
          ((Flags and RE_FLAG_MULTILINE) <> 0) then
          Prog.Code[High(Prog.Code)].X := AT_BEGINNING_LINE
        else if (Node.AtCode = AT_END) and
          ((Flags and RE_FLAG_MULTILINE) <> 0) then
          Prog.Code[High(Prog.Code)].X := AT_END_LINE;
        { Y tells \b which letters count }
        if (Flags and RE_FLAG_LOCALE) <> 0 then
          Prog.Code[High(Prog.Code)].Y := 2
        else if (Flags and RE_FLAG_UNICODE) = 0 then
          Prog.Code[High(Prog.Code)].Y := 1;
      end;
    { a|b|c: each split tries its branch, then the next one }
    ReParser.OP_BRANCH:
      begin
        Jumps := nil;
        for I := 0 to High(Node.Branches) - 1 do
        begin
          SplitIdx := Emit(OP_SPLIT);
          { X is the place to go first, Y the one to try later }
          Prog.Code[SplitIdx].X := Length(Prog.Code);
          CompileSeq(Node.Branches[I], Flags);
          JmpIdx := Emit(OP_JMP);
          SetLength(Jumps, Length(Jumps) + 1);
          Jumps[High(Jumps)] := JmpIdx;
          Prog.Code[SplitIdx].Y := Length(Prog.Code);
        end;
        CompileSeq(Node.Branches[High(Node.Branches)], Flags);
        { every branch that matched jumps behind the last one }
        for I := 0 to High(Jumps) do
          Prog.Code[Jumps[I]].X := Length(Prog.Code);
      end;
    ReParser.OP_SUBPATTERN:
      begin
        SubFlags := CombineFlags(Flags, Node.AddFlags, Node.DelFlags);
        { the start and the end of the group are saved }
        if Node.Group > 0 then
        begin
          Emit(OP_SAVE);
          Prog.Code[High(Prog.Code)].X := Node.Group * 2;
        end;
        CompileSeq(Node.Child, SubFlags);
        if Node.Group > 0 then
        begin
          Emit(OP_SAVE);
          Prog.Code[High(Prog.Code)].X := Node.Group * 2 + 1;
        end;
      end;
    { (?>...): once matched, nothing inside is tried again }
    ReParser.OP_ATOMIC_GROUP:
      begin
        Emit(OP_ATOMIC_BEGIN);
        CompileSeq(Node.Child, Flags);
        Emit(OP_ATOMIC_END);
      end;
    { look ahead and look behind }
    ReParser.OP_ASSERT, ReParser.OP_ASSERT_NOT:
      begin
        if Node.Op = ReParser.OP_ASSERT then
          AssertIdx := Emit(OP_ASSERT)
        else
          AssertIdx := Emit(OP_ASSERT_NOT);
        Prog.Code[AssertIdx].X := Node.Dir;
        { looking back needs to know how far }
        if Node.Dir < 0 then
        begin
          Node.Child.GetWidth(Lo, Hi);
          if Lo > 4294967295 then
            raise EReError.Create('looks too much behind', '', -1);
          if Lo <> Hi then
            raise EReError.Create(
              'look-behind requires fixed-width pattern', '', -1);
          Prog.Code[AssertIdx].Z := Integer(Lo);
        end;
        { the body is run by itself, from Y up to Ch }
        Prog.Code[AssertIdx].Y := Length(Prog.Code);
        CompileSeq(Node.Child, Flags);
        BodyStart := Length(Prog.Code);
        { the normal way jumps over the body }
        JmpIdx := Emit(OP_JMP);
        Prog.Code[AssertIdx].Z := Prog.Code[AssertIdx].Z;
        { store body end in a second field via Ch }
        Prog.Code[AssertIdx].Ch := BodyStart;
        Prog.Code[JmpIdx].X := Length(Prog.Code);
      end;
    { the text of a group once more }
    ReParser.OP_GROUPREF:
      begin
        Emit(OP_BACKREF);
        Prog.Code[High(Prog.Code)].Ch := Node.Group;
        Prog.Code[High(Prog.Code)].X := IgnoreMode(Flags);
      end;
    { (?(1)yes|no) }
    ReParser.OP_GROUPREF_EXISTS:
      begin
        AssertIdx := Emit(OP_GROUP_EXISTS);
        Prog.Code[AssertIdx].Ch := Node.Group;
        CompileSeq(Node.YesSub, Flags);
        if Assigned(Node.NoSub) then
        begin
          JmpIdx := Emit(OP_JMP);
          { the place to go when the group did not match }
          Prog.Code[AssertIdx].Y := Length(Prog.Code);
          CompileSeq(Node.NoSub, Flags);
          Prog.Code[JmpIdx].X := Length(Prog.Code);
        end
        else
          Prog.Code[AssertIdx].Y := Length(Prog.Code);
      end;
    ReParser.OP_MIN_REPEAT, ReParser.OP_MAX_REPEAT, ReParser.OP_POSSESSIVE_REPEAT:
      begin
        { the general loop, for bodies with several parts }
        if not TryRepeatOne(Node, Flags) then
        begin
        { a possessive repeat keeps what it got }
        if Node.Op = ReParser.OP_POSSESSIVE_REPEAT then
          Emit(OP_ATOMIC_BEGIN);
        { every loop has a counter of its own }
        Cid := Prog.CounterCount;
        Inc(Prog.CounterCount);
        Emit(OP_COUNTER_INIT);
        Prog.Code[High(Prog.Code)].X := Cid;
        LoopHead := Emit(OP_REPEAT_LOOP);
        Prog.Code[LoopHead].X := Cid;
        { Y is the body, Z the place behind the loop }
        Prog.Code[LoopHead].Y := Length(Prog.Code);
        Prog.Code[LoopHead].MinRep := Node.MinRep;
        Prog.Code[LoopHead].MaxRep := Node.MaxRep;
        Prog.Code[LoopHead].Greedy := Node.Op <> ReParser.OP_MIN_REPEAT;
        CompileSeq(Node.Child, Flags);
        { back to the head after each round }
        JmpIdx := Emit(OP_JMP);
        Prog.Code[JmpIdx].X := LoopHead;
        Prog.Code[LoopHead].Z := Length(Prog.Code);
        if Node.Op = ReParser.OP_POSSESSIVE_REPEAT then
          Emit(OP_ATOMIC_END);
        end;
      end;
  else
    raise EReError.Create(Format(
      'internal: unsupported operand type %d', [Node.Op]), '', -1);
  end;
end;

{ one node after the other }
procedure TCompiler.CompileSeq(Sub: TReSubPattern; Flags: Integer);
var
  I: Integer;
begin
  for I := 0 to High(Sub.Data) do
    CompileNode(Sub.Data[I], Flags);
end;

{ the whole match is group 0: save its start and end }
function TCompiler.Run(Sub: TReSubPattern; Flags: Integer): TReProgram;
begin
  Prog.Groups := Sub.State.GroupsCount - 1;
  Emit(OP_SAVE);
  Prog.Code[High(Prog.Code)].X := 0;
  CompileSeq(Sub, Flags);
  Emit(OP_SAVE);
  Prog.Code[High(Prog.Code)].X := 1;
  Emit(OP_SUCCESS);
  Result := Prog;
end;

{ the program belongs to the caller }
function ReCompileProgram(Sub: TReSubPattern;
  EffectiveFlags: Integer): TReProgram;
var
  C: TCompiler;
begin
  C := TCompiler.Create;
  try
    Result := C.Run(Sub, EffectiveFlags);
  finally
    C.Free;
  end;
end;

end.
