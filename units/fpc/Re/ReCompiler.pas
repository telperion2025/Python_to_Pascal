unit ReCompiler;

{ ReCompiler - transliteration of CPython Lib/re/_compiler.py (3.12
  branch, SHA 40533a4) onto an internal bytecode mirroring the sre
  opcode structure. Documented internal-representation deviations
  (semantics preserved, verified differentially):
    - Charset optimization to bitmaps/BIGCHARSET is not reproduced;
      charsets are stored as (negate, ranges, categories, ignorecase)
      and evaluated directly by the VM.
    - Repeat compilation uses explicit counter instructions instead
      of sre REPEAT_ONE fast loops and MAX_UNTIL/MIN_UNTIL stacks;
      possessive repeats compile as atomic-wrapped greedy repeats.
    - The INFO prefix block is not emitted (matching semantics only).
    - Case-insensitive matching uses the VM's fold equality
      (tolower + _casefix extras) instead of compiler-emitted
      *_UNI_IGNORE opcode variants. }

{$mode objfpc}{$H+}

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

  { literal ignorecase modes }
  LITMODE_NONE = 0;
  LITMODE_UNI = 1;
  LITMODE_ASCII = 2;

type
  TReCharset = record
    Negate: Boolean;
    IgnoreCase: Boolean;
    AsciiOnly: Boolean;
    RangesLo: TIntArray;
    RangesHi: TIntArray;
    Cats: TIntArray;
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
    CharsetIdx: Integer;
  end;

  TReProgram = class
  public
    Code: array of TReInstr;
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
  public
    constructor Create;
    function Run(Sub: TReSubPattern; Flags: Integer): TReProgram;
  end;

constructor TCompiler.Create;
begin
  inherited Create;
  Prog := TReProgram.Create;
end;

function TCompiler.Emit(Op: Integer): Integer;
begin
  SetLength(Prog.Code, Length(Prog.Code) + 1);
  Result := High(Prog.Code);
  FillChar(Prog.Code[Result], SizeOf(TReInstr), 0);
  Prog.Code[Result].Op := Op;
  Prog.Code[Result].CharsetIdx := -1;
end;

function TCompiler.CombineFlags(Flags, AddF, DelF: Integer): Integer;
begin
  if (AddF and TYPE_FLAGS) <> 0 then
    Flags := Flags and (not TYPE_FLAGS);
  Result := (Flags or AddF) and (not DelF);
end;

function TCompiler.IgnoreMode(Flags: Integer): Integer;
begin
  if (Flags and RE_FLAG_IGNORECASE) = 0 then
    Result := LITMODE_NONE
  else if (Flags and RE_FLAG_ASCII) <> 0 then
    Result := LITMODE_ASCII
  else
    Result := LITMODE_UNI;
end;

procedure TCompiler.CompileCharset(const Node: TReNode; Flags: Integer);
var
  CS: TReCharset;
  I, Idx: Integer;
  M: TReNode;
begin
  FillChar(CS, SizeOf(CS), 0);
  CS.IgnoreCase := (Flags and RE_FLAG_IGNORECASE) <> 0;
  CS.AsciiOnly := (Flags and RE_FLAG_ASCII) <> 0;
  if (Length(Node.Items) > 0) and (Node.Items[0].Op = ReParser.OP_NEGATE) then
    CS.Negate := True;
  for I := 0 to High(Node.Items) do
  begin
    M := Node.Items[I];
    case M.Op of
      ReParser.OP_NEGATE:
        ;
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
      ReParser.OP_CATEGORY:
        begin
          SetLength(CS.Cats, Length(CS.Cats) + 1);
          CS.Cats[High(CS.Cats)] := M.Cat;
        end;
    end;
  end;
  Idx := Length(Prog.Charsets);
  SetLength(Prog.Charsets, Idx + 1);
  Prog.Charsets[Idx] := CS;
  Emit(OP_CLASS);
  Prog.Code[High(Prog.Code)].CharsetIdx := Idx;
end;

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
        if (Node.AtCode = AT_BEGINNING) and
          ((Flags and RE_FLAG_MULTILINE) <> 0) then
          Prog.Code[High(Prog.Code)].X := AT_BEGINNING_LINE
        else if (Node.AtCode = AT_END) and
          ((Flags and RE_FLAG_MULTILINE) <> 0) then
          Prog.Code[High(Prog.Code)].X := AT_END_LINE;
        if (Flags and RE_FLAG_ASCII) <> 0 then
          Prog.Code[High(Prog.Code)].Y := 1;
      end;
    ReParser.OP_BRANCH:
      begin
        Jumps := nil;
        for I := 0 to High(Node.Branches) - 1 do
        begin
          SplitIdx := Emit(OP_SPLIT);
          Prog.Code[SplitIdx].X := Length(Prog.Code);
          CompileSeq(Node.Branches[I], Flags);
          JmpIdx := Emit(OP_JMP);
          SetLength(Jumps, Length(Jumps) + 1);
          Jumps[High(Jumps)] := JmpIdx;
          Prog.Code[SplitIdx].Y := Length(Prog.Code);
        end;
        CompileSeq(Node.Branches[High(Node.Branches)], Flags);
        for I := 0 to High(Jumps) do
          Prog.Code[Jumps[I]].X := Length(Prog.Code);
      end;
    ReParser.OP_SUBPATTERN:
      begin
        SubFlags := CombineFlags(Flags, Node.AddFlags, Node.DelFlags);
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
    ReParser.OP_ATOMIC_GROUP:
      begin
        Emit(OP_ATOMIC_BEGIN);
        CompileSeq(Node.Child, Flags);
        Emit(OP_ATOMIC_END);
      end;
    ReParser.OP_ASSERT, ReParser.OP_ASSERT_NOT:
      begin
        if Node.Op = ReParser.OP_ASSERT then
          AssertIdx := Emit(OP_ASSERT)
        else
          AssertIdx := Emit(OP_ASSERT_NOT);
        Prog.Code[AssertIdx].X := Node.Dir;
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
        Prog.Code[AssertIdx].Y := Length(Prog.Code);
        CompileSeq(Node.Child, Flags);
        BodyStart := Length(Prog.Code);
        JmpIdx := Emit(OP_JMP);
        Prog.Code[AssertIdx].Z := Prog.Code[AssertIdx].Z;
        { store body end in a second field via Ch }
        Prog.Code[AssertIdx].Ch := BodyStart;
        Prog.Code[JmpIdx].X := Length(Prog.Code);
      end;
    ReParser.OP_GROUPREF:
      begin
        Emit(OP_BACKREF);
        Prog.Code[High(Prog.Code)].Ch := Node.Group;
        Prog.Code[High(Prog.Code)].X := IgnoreMode(Flags);
      end;
    ReParser.OP_GROUPREF_EXISTS:
      begin
        AssertIdx := Emit(OP_GROUP_EXISTS);
        Prog.Code[AssertIdx].Ch := Node.Group;
        CompileSeq(Node.YesSub, Flags);
        if Assigned(Node.NoSub) then
        begin
          JmpIdx := Emit(OP_JMP);
          Prog.Code[AssertIdx].Y := Length(Prog.Code);
          CompileSeq(Node.NoSub, Flags);
          Prog.Code[JmpIdx].X := Length(Prog.Code);
        end
        else
          Prog.Code[AssertIdx].Y := Length(Prog.Code);
      end;
    ReParser.OP_MIN_REPEAT, ReParser.OP_MAX_REPEAT, ReParser.OP_POSSESSIVE_REPEAT:
      begin
        if Node.Op = ReParser.OP_POSSESSIVE_REPEAT then
          Emit(OP_ATOMIC_BEGIN);
        Cid := Prog.CounterCount;
        Inc(Prog.CounterCount);
        Emit(OP_COUNTER_INIT);
        Prog.Code[High(Prog.Code)].X := Cid;
        LoopHead := Emit(OP_REPEAT_LOOP);
        Prog.Code[LoopHead].X := Cid;
        Prog.Code[LoopHead].Y := Length(Prog.Code);
        Prog.Code[LoopHead].MinRep := Node.MinRep;
        Prog.Code[LoopHead].MaxRep := Node.MaxRep;
        Prog.Code[LoopHead].Greedy := Node.Op <> ReParser.OP_MIN_REPEAT;
        CompileSeq(Node.Child, Flags);
        JmpIdx := Emit(OP_JMP);
        Prog.Code[JmpIdx].X := LoopHead;
        Prog.Code[LoopHead].Z := Length(Prog.Code);
        if Node.Op = ReParser.OP_POSSESSIVE_REPEAT then
          Emit(OP_ATOMIC_END);
      end;
  else
    raise EReError.Create(Format(
      'internal: unsupported operand type %d', [Node.Op]), '', -1);
  end;
end;

procedure TCompiler.CompileSeq(Sub: TReSubPattern; Flags: Integer);
var
  I: Integer;
begin
  for I := 0 to High(Sub.Data) do
    CompileNode(Sub.Data[I], Flags);
end;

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
