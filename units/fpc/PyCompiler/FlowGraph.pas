unit FlowGraph;

{ FlowGraph - the second half of Python's compiler: from instructions to a
  code object.

  A translation of Python/flowgraph.c and Python/assemble.c (CPython
  v3.12.13) with the parts of Python/compile.c that work on the graph. The
  instructions of a unit are cut into basic blocks; jumps are threaded,
  constants folded, unreachable blocks and instructions without an effect
  dropped and the blocks of exception handlers moved to the end; then come
  the depth of the stack, the sizes of the jumps and the three tables of a
  code object: the code, the lines and the exceptions.

  Adaptation: "malformed control flow graph" and the other SystemErrors for
  faults of the compiler itself are not checked for. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Opcode, PyCodes, SymTables;

type
  { _PyCompilerSrcLocation }
  TSourceLocation = record
    LineNo, EndLineNo, ColOffset, EndColOffset: Integer;
  end;

const
  NO_LOCATION: TSourceLocation = (LineNo: -1; EndLineNo: -1;
    ColOffset: -1; EndColOffset: -1);
  NO_LABEL = -1;

function Location(LineNo, EndLineNo, ColOffset,
  EndColOffset: Integer): TSourceLocation;

type
  TInstruction = record
    Op, Arg: Integer;
    Loc: TSourceLocation;
  end;

  { _PyCompile_InstructionSequence: what the compiler writes. The argument
    of a jump is a label }
  TInstrSequence = class
  private
    FInstrs: array of TInstruction;
    FUsed: Integer;
    { where a label stands, or -1 }
    FLabelMap: array of Integer;
    FLabels: Integer;
  public
    function NewLabel: Integer;
    procedure UseLabel(Lbl: Integer);
    procedure AddOp(Op, Arg: Integer; const Loc: TSourceLocation);
    procedure Insert(Place, Op, Arg: Integer; const Loc: TSourceLocation);
  end;

  { _PyCompile_CodeUnitMetadata: what is known of a code object besides its
    instructions }
  TUnitMeta = class
  public
    Name, QualName: string;
    Consts: TPyConstArray;
    { the key of each constant, with its place }
    ConstKeys: TNameDict;
    QualNameShared: Boolean;
    Names, VarNames, CellVars, FreeVars: TNameDict;
    { names that are fast locals only within an inlined comprehension; 1
      while it is compiled }
    FastHidden: TNameDict;
    ArgCount, PosOnlyArgCount, KwOnlyArgCount: Integer;
    FirstLineNo: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

{ optimize_and_assemble_code_unit }
function AssembleUnit(Seq: TInstrSequence; Meta: TUnitMeta; Flags,
  ParamCount: Integer; const Filename: string): TPyCode;

implementation

function Location(LineNo, EndLineNo, ColOffset,
  EndColOffset: Integer): TSourceLocation;
begin
  Result.LineNo := LineNo;
  Result.EndLineNo := EndLineNo;
  Result.ColOffset := ColOffset;
  Result.EndColOffset := EndColOffset;
end;

{ ---- TUnitMeta ---- }

constructor TUnitMeta.Create;
begin
  inherited Create;
  ConstKeys := TNameDict.Create;
  Names := TNameDict.Create;
  VarNames := TNameDict.Create;
  CellVars := TNameDict.Create;
  FreeVars := TNameDict.Create;
  FastHidden := TNameDict.Create;
end;

destructor TUnitMeta.Destroy;
begin
  ConstKeys.Free;
  Names.Free;
  VarNames.Free;
  CellVars.Free;
  FreeVars.Free;
  FastHidden.Free;
  inherited Destroy;
end;

{ ---- TInstrSequence ---- }

function TInstrSequence.NewLabel: Integer;
begin
  Result := FLabels;
  Inc(FLabels);
  if FLabels > Length(FLabelMap) then
    SetLength(FLabelMap, 2 * FLabels + 8);
  FLabelMap[Result] := -1;
end;

procedure TInstrSequence.UseLabel(Lbl: Integer);
begin
  FLabelMap[Lbl] := FUsed;
end;

procedure TInstrSequence.AddOp(Op, Arg: Integer;
  const Loc: TSourceLocation);
begin
  if FUsed = Length(FInstrs) then
    SetLength(FInstrs, 2 * FUsed + 32);
  FInstrs[FUsed].Op := Op;
  FInstrs[FUsed].Arg := Arg;
  FInstrs[FUsed].Loc := Loc;
  Inc(FUsed);
end;

procedure TInstrSequence.Insert(Place, Op, Arg: Integer;
  const Loc: TSourceLocation);
var
  I: Integer;
begin
  AddOp(Op, Arg, Loc);
  for I := FUsed - 1 downto Place + 1 do
    FInstrs[I] := FInstrs[I - 1];
  FInstrs[Place].Op := Op;
  FInstrs[Place].Arg := Arg;
  FInstrs[Place].Loc := Loc;
  { the labels move with their instructions }
  for I := 0 to FLabels - 1 do
    if FLabelMap[I] >= Place then
      Inc(FLabelMap[I]);
end;

{ ---- the kinds of instructions: pycore_opcode_utils.h ---- }

function IsJump(Op: Integer): Boolean;
begin
  Result := OpFlags[Op] * [ofJRel, ofJAbs] <> [];
end;

function IsBlockPush(Op: Integer): Boolean;
begin
  Result := (Op = opSETUP_FINALLY) or (Op = opSETUP_WITH) or
    (Op = opSETUP_CLEANUP);
end;

function HasTarget(Op: Integer): Boolean;
begin
  Result := IsJump(Op) or IsBlockPush(Op);
end;

function IsUnconditionalJump(Op: Integer): Boolean;
begin
  Result := (Op = opJUMP) or (Op = opJUMP_NO_INTERRUPT) or
    (Op = opJUMP_FORWARD) or (Op = opJUMP_BACKWARD) or
    (Op = opJUMP_BACKWARD_NO_INTERRUPT);
end;

function IsScopeExit(Op: Integer): Boolean;
begin
  Result := (Op = opRETURN_VALUE) or (Op = opRETURN_CONST) or
    (Op = opRAISE_VARARGS) or (Op = opRERAISE);
end;

{ the last instruction that a basic block can have }
function IsTerminator(Op: Integer): Boolean;
begin
  Result := IsJump(Op) or IsScopeExit(Op);
end;

{ _PyCompile_InstrSize, in units of two bytes: the instruction, an
  EXTENDED_ARG for each further byte of its argument and its caches }
function InstrSize(Op, Arg: Integer): Integer;
begin
  Result := 1 + Ord(Arg > $FFFFFF) + Ord(Arg > $FFFF) + Ord(Arg > $FF) +
    OpCaches[Op];
end;

{ ---- the graph ---- }

type
  TBasicBlock = class;

  TCfgInstr = record
    Op, Arg: Integer;
    Loc: TSourceLocation;
    { the block that a jump goes to }
    Target: TBasicBlock;
    { the handler of an exception raised here }
    Except_: TBasicBlock;
  end;
  PCfgInstr = ^TCfgInstr;

  TBlockStack = array of TBasicBlock;

  TBasicBlock = class
  public
    Lbl: Integer;
    Instrs: array of TCfgInstr;
    Used: Integer;
    { the handlers around the block at its start; the first is nil }
    ExceptStack: TBlockStack;
    { the next block in the order of the code }
    Next: TBasicBlock;
    UnsafeLocals: QWord;
    Predecessors: Integer;
    StartDepth, Offset: Integer;
    PreserveLasti, Visited, IsExceptHandler, Cold, Warm: Boolean;
    procedure AddOp(Op, Arg: Integer; const Loc: TSourceLocation);
    procedure Append(Source: TBasicBlock);
    procedure Insert(Place, Op, Arg: Integer; const Loc: TSourceLocation);
    { the operation of the last instruction, or NOP }
    function LastOp: Integer;
    { the code goes on with the next block }
    function HasFallthrough: Boolean;
    { all of it can be copied to where a jump leads to it }
    function ExitsScope: Boolean;
    function ExitsWithoutLineNo: Boolean;
    function Size: Integer;
  end;

  { the blocks that are still to be looked at }
  TWorkList = class
  private
    FItems: TBlockStack;
    FCount: Integer;
  public
    procedure Push(B: TBasicBlock);
    function Pop: TBasicBlock;
    property Count: Integer read FCount;
  end;

  { struct _PyCfgBuilder, and what flowgraph.c does with it }
  TFlowGraph = class
  private
    FBlocks: TFPList; { all of them }
    FEntry, FCur: TBasicBlock;
    FCurLabel: Integer;
    FMeta: TUnitMeta;
    { the key of each constant, by its place }
    FConstKeys: TStringArray;
    function NewBlock: TBasicBlock;
    { the building }
    function CurrentBlockIsTerminated: Boolean;
    procedure MaybeStartNewBlock;
    procedure AddOp(Op, Arg: Integer; const Loc: TSourceLocation);
    function MaxLabel: Integer;
    procedure TranslateLabels;
    procedure ClearVisited;
    { the exceptions }
    procedure MarkExceptHandlers;
    procedure LabelExceptionTargets;
    { the optimizer }
    procedure MarkReachable;
    procedure EliminateEmptyBlocks;
    procedure RemoveRedundantNopsAndPairs;
    procedure RemoveRedundantJumps;
    procedure FoldTupleOnConstants(B: TBasicBlock; First, N: Integer);
    procedure OptimizeBasicBlock(B: TBasicBlock);
    procedure OptimizeCfg;
    procedure RemoveUnusedConsts;
    { the local variables }
    procedure FastScanManyLocals(NLocals: Integer);
    procedure AddChecksForUninitialized(NLocals, NParams: Integer);
    { the handlers }
    procedure MarkWarm;
    procedure MarkCold;
    procedure PushColdBlocksToEnd;
    { the lines }
    procedure DuplicateExitsWithoutLineNo;
    procedure PropagateLineNumbers;
    procedure GuaranteeLineNoForExits;
    procedure ConvertPseudoOps;
    { the jumps }
    procedure NormalizeJumpsInBlock(B: TBasicBlock);
    procedure ResolveJumps;
  public
    constructor Create(Seq: TInstrSequence; Meta: TUnitMeta);
    destructor Destroy; override;
    procedure Optimize(NLocals, NParams: Integer);
    { prepare_localsplus; gives the number of names }
    function PrepareLocalsPlus(Flags: Integer): Integer;
    function StackDepth(Flags: Integer): Integer;
    property Entry: TBasicBlock read FEntry;
  end;

{ ---- TBasicBlock ---- }

procedure SetOp(var I: TCfgInstr; Op, Arg: Integer);
begin
  I.Op := Op;
  I.Arg := Arg;
end;

procedure TBasicBlock.AddOp(Op, Arg: Integer; const Loc: TSourceLocation);
begin
  if Used = Length(Instrs) then
    SetLength(Instrs, 2 * Used + 8);
  Instrs[Used].Op := Op;
  Instrs[Used].Arg := Arg;
  Instrs[Used].Loc := Loc;
  Instrs[Used].Target := nil;
  Instrs[Used].Except_ := nil;
  Inc(Used);
end;

{ basicblock_append_instructions }
procedure TBasicBlock.Append(Source: TBasicBlock);
var
  I: Integer;
begin
  for I := 0 to Source.Used - 1 do
  begin
    AddOp(0, 0, NO_LOCATION);
    Instrs[Used - 1] := Source.Instrs[I];
  end;
end;

procedure TBasicBlock.Insert(Place, Op, Arg: Integer;
  const Loc: TSourceLocation);
var
  I: Integer;
  New: TCfgInstr;
begin
  AddOp(Op, Arg, Loc);
  New := Instrs[Used - 1];
  for I := Used - 1 downto Place + 1 do
    Instrs[I] := Instrs[I - 1];
  Instrs[Place] := New;
end;

function TBasicBlock.LastOp: Integer;
begin
  Result := opNOP;
  if Used > 0 then
    Result := Instrs[Used - 1].Op;
end;

function TBasicBlock.HasFallthrough: Boolean;
begin
  Result := not (IsScopeExit(LastOp) or IsUnconditionalJump(LastOp));
end;

function TBasicBlock.ExitsScope: Boolean;
begin
  Result := IsScopeExit(LastOp);
end;

function TBasicBlock.ExitsWithoutLineNo: Boolean;
var
  I: Integer;
begin
  if not ExitsScope then
    Exit(False);
  for I := 0 to Used - 1 do
    if Instrs[I].Loc.LineNo >= 0 then
      Exit(False);
  Result := True;
end;

function TBasicBlock.Size: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Used - 1 do
    Inc(Result, InstrSize(Instrs[I].Op, Instrs[I].Arg));
end;

{ ---- TWorkList ---- }

procedure TWorkList.Push(B: TBasicBlock);
begin
  if FCount = Length(FItems) then
    SetLength(FItems, 2 * FCount + 16);
  FItems[FCount] := B;
  Inc(FCount);
end;

function TWorkList.Pop: TBasicBlock;
begin
  Dec(FCount);
  Result := FItems[FCount];
end;

{ ---- building the graph ---- }

{ instr_sequence_to_cfg }
constructor TFlowGraph.Create(Seq: TInstrSequence; Meta: TUnitMeta);
var
  LabelAt: array of Integer;
  I, Arg: Integer;
begin
  inherited Create;
  FBlocks := TFPList.Create;
  FMeta := Meta;
  FEntry := NewBlock;
  FCur := FEntry;
  FCurLabel := NO_LABEL;
  { labels of the same place become one }
  LabelAt := nil;
  SetLength(LabelAt, Seq.FUsed + 1);
  for I := 0 to High(LabelAt) do
    LabelAt[I] := NO_LABEL;
  for I := 0 to Seq.FLabels - 1 do
    if Seq.FLabelMap[I] >= 0 then
      LabelAt[Seq.FLabelMap[I]] := I;
  for I := 0 to Seq.FUsed - 1 do
  begin
    if LabelAt[I] >= 0 then
    begin
      FCurLabel := LabelAt[I];
      MaybeStartNewBlock;
    end;
    Arg := Seq.FInstrs[I].Arg;
    if HasTarget(Seq.FInstrs[I].Op) then
      Arg := LabelAt[Seq.FLabelMap[Arg]];
    AddOp(Seq.FInstrs[I].Op, Arg, Seq.FInstrs[I].Loc);
  end;
  FConstKeys := Meta.ConstKeys.ToArray;
end;

destructor TFlowGraph.Destroy;
var
  I: Integer;
begin
  for I := 0 to FBlocks.Count - 1 do
    TBasicBlock(FBlocks[I]).Free;
  FBlocks.Free;
  inherited Destroy;
end;

function TFlowGraph.NewBlock: TBasicBlock;
begin
  Result := TBasicBlock.Create;
  Result.Lbl := NO_LABEL;
  FBlocks.Add(Result);
end;

{ cfg_builder_current_block_is_terminated }
function TFlowGraph.CurrentBlockIsTerminated: Boolean;
begin
  if (FCur.Used > 0) and IsTerminator(FCur.LastOp) then
    Exit(True);
  Result := False;
  if FCurLabel <> NO_LABEL then
  begin
    if (FCur.Used > 0) or (FCur.Lbl <> NO_LABEL) then
      Exit(True);
    { an empty block takes the label }
    FCur.Lbl := FCurLabel;
    FCurLabel := NO_LABEL;
  end;
end;

procedure TFlowGraph.MaybeStartNewBlock;
var
  B: TBasicBlock;
begin
  if CurrentBlockIsTerminated then
  begin
    B := NewBlock;
    B.Lbl := FCurLabel;
    FCurLabel := NO_LABEL;
    FCur.Next := B;
    FCur := B;
  end;
end;

procedure TFlowGraph.AddOp(Op, Arg: Integer; const Loc: TSourceLocation);
begin
  MaybeStartNewBlock;
  FCur.AddOp(Op, Arg, Loc);
end;

function TFlowGraph.MaxLabel: Integer;
var
  B: TBasicBlock;
begin
  Result := -1;
  B := FEntry;
  while B <> nil do
  begin
    if B.Lbl > Result then
      Result := B.Lbl;
    B := B.Next;
  end;
end;

{ translate_jump_labels_to_targets }
procedure TFlowGraph.TranslateLabels;
var
  ByLabel: TBlockStack;
  B: TBasicBlock;
  I: Integer;
begin
  ByLabel := nil;
  SetLength(ByLabel, MaxLabel + 1);
  B := FEntry;
  while B <> nil do
  begin
    if B.Lbl >= 0 then
      ByLabel[B.Lbl] := B;
    B := B.Next;
  end;
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      if HasTarget(B.Instrs[I].Op) then
        B.Instrs[I].Target := ByLabel[B.Instrs[I].Arg];
    B := B.Next;
  end;
end;

{ the start of a walk over the graph: make_cfg_traversal_stack }
procedure TFlowGraph.ClearVisited;
var
  B: TBasicBlock;
begin
  B := FEntry;
  while B <> nil do
  begin
    B.Visited := False;
    B := B.Next;
  end;
end;

{ ---- exceptions ---- }

procedure TFlowGraph.MarkExceptHandlers;
var
  B: TBasicBlock;
  I: Integer;
begin
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      if IsBlockPush(B.Instrs[I].Op) then
        B.Instrs[I].Target.IsExceptHandler := True;
    B := B.Next;
  end;
end;

{ label_exception_targets: the handler of each instruction }
procedure TFlowGraph.LabelExceptionTargets;
var
  Todo: TWorkList;
  Stack: TBlockStack;
  B, Handler: TBasicBlock;
  I: Integer;
  P: PCfgInstr;

  procedure Visit(T: TBasicBlock);
  begin
    { each block gets a stack of its own }
    T.ExceptStack := Copy(Stack);
    T.Visited := True;
    Todo.Push(T);
  end;

begin
  ClearVisited;
  Todo := TWorkList.Create;
  try
    Stack := nil;
    SetLength(Stack, 1);
    Stack[0] := nil;
    Visit(FEntry);
    while Todo.Count > 0 do
    begin
      B := Todo.Pop;
      Stack := B.ExceptStack;
      B.ExceptStack := nil;
      Handler := Stack[High(Stack)];
      for I := 0 to B.Used - 1 do
      begin
        P := @B.Instrs[I];
        if IsBlockPush(P^.Op) then
        begin
          if not P^.Target.Visited then
            Visit(P^.Target);
          { push_except_block }
          Handler := P^.Target;
          if (P^.Op = opSETUP_WITH) or (P^.Op = opSETUP_CLEANUP) then
            Handler.PreserveLasti := True;
          SetLength(Stack, Length(Stack) + 1);
          Stack[High(Stack)] := Handler;
        end
        else if P^.Op = opPOP_BLOCK then
        begin
          SetLength(Stack, Length(Stack) - 1);
          Handler := Stack[High(Stack)];
        end
        else if IsJump(P^.Op) then
        begin
          P^.Except_ := Handler;
          if not P^.Target.Visited then
            Visit(P^.Target);
        end
        else
        begin
          if P^.Op = opYIELD_VALUE then
            P^.Arg := High(Stack);
          P^.Except_ := Handler;
        end;
      end;
      if B.HasFallthrough and (B.Next <> nil) and
        (not B.Next.Visited) then
        Visit(B.Next);
    end;
  finally
    Todo.Free;
  end;
end;

{ ---- the optimizer ---- }

{ mark_reachable: count the ways into each block }
procedure TFlowGraph.MarkReachable;
var
  Work: TWorkList;
  B, T: TBasicBlock;
  I: Integer;
begin
  ClearVisited;
  Work := TWorkList.Create;
  try
    FEntry.Predecessors := 1;
    Work.Push(FEntry);
    while Work.Count > 0 do
    begin
      B := Work.Pop;
      { a block that was put there twice is done once }
      B.Visited := True;
      if (B.Next <> nil) and B.HasFallthrough then
      begin
        if not B.Next.Visited then
          Work.Push(B.Next);
        Inc(B.Next.Predecessors);
      end;
      for I := 0 to B.Used - 1 do
        if HasTarget(B.Instrs[I].Op) then
        begin
          T := B.Instrs[I].Target;
          if not T.Visited then
            Work.Push(T);
          Inc(T.Predecessors);
        end;
    end;
  finally
    Work.Free;
  end;
end;

procedure TFlowGraph.EliminateEmptyBlocks;
var
  B, N, T: TBasicBlock;
  I, NextLabel: Integer;
begin
  { take the empty blocks out of the chain }
  B := FEntry;
  while B <> nil do
  begin
    N := B.Next;
    while (N <> nil) and (N.Used = 0) do
      N := N.Next;
    B.Next := N;
    B := N;
  end;
  while (FEntry <> nil) and (FEntry.Used = 0) do
    FEntry := FEntry.Next;
  NextLabel := MaxLabel + 1;
  { a jump to an empty block goes to the next one that is not empty }
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
    begin
      if not HasTarget(B.Instrs[I].Op) then
        Continue;
      T := B.Instrs[I].Target;
      while T.Used = 0 do
        T := T.Next;
      if T = B.Instrs[I].Target then
        Continue;
      if T.Lbl = NO_LABEL then
      begin
        T.Lbl := NextLabel;
        Inc(NextLabel);
      end;
      B.Instrs[I].Target := T;
      B.Instrs[I].Arg := T.Lbl;
    end;
    B := B.Next;
  end;
end;

{ the line of the first instruction after B that has one or does
  something }
function NextLineNo(B: TBasicBlock): Integer;
var
  N: TBasicBlock;
  I: Integer;
begin
  Result := -1;
  N := B.Next;
  while (N <> nil) and (N.Used = 0) do
    N := N.Next;
  if N = nil then
    { no line of an instruction is equal to this }
    Exit(-2);
  for I := 0 to N.Used - 1 do
    if (N.Instrs[I].Op <> opNOP) or (N.Instrs[I].Loc.LineNo <> -1) then
      Exit(N.Instrs[I].Loc.LineNo);
end;

{ remove_redundant_nops: a NOP stays only if no other instruction has its
  line }
procedure RemoveRedundantNops(B: TBasicBlock);
var
  Src, Dest, PrevLine, Line, NextLine: Integer;
  Drop: Boolean;
begin
  Dest := 0;
  PrevLine := -1;
  for Src := 0 to B.Used - 1 do
  begin
    Line := B.Instrs[Src].Loc.LineNo;
    Drop := False;
    if B.Instrs[Src].Op = opNOP then
    begin
      if (Line < 0) or (PrevLine = Line) then
        Drop := True
      else if Src < B.Used - 1 then
      begin
        NextLine := B.Instrs[Src + 1].Loc.LineNo;
        if NextLine = Line then
          Drop := True
        else if NextLine < 0 then
        begin
          { the next one takes the line over }
          B.Instrs[Src + 1].Loc := B.Instrs[Src].Loc;
          Drop := True;
        end;
      end
      else
        Drop := NextLineNo(B) = Line;
    end;
    if Drop then
      Continue;
    if Dest <> Src then
      B.Instrs[Dest] := B.Instrs[Src];
    Inc(Dest);
    PrevLine := Line;
  end;
  B.Used := Dest;
end;

{ a value that is put on the stack and dropped at once }
procedure TFlowGraph.RemoveRedundantNopsAndPairs;
var
  B: TBasicBlock;
  Prev, Cur: PCfgInstr;
  I, PrevOp, PrevArg: Integer;
  Done: Boolean;
begin
  repeat
    Done := True;
    Cur := nil;
    B := FEntry;
    while B <> nil do
    begin
      RemoveRedundantNops(B);
      { a jump may lead to here }
      if B.Lbl <> NO_LABEL then
        Cur := nil;
      for I := 0 to B.Used - 1 do
      begin
        Prev := Cur;
        Cur := @B.Instrs[I];
        PrevOp := 0;
        PrevArg := 0;
        if Prev <> nil then
        begin
          PrevOp := Prev^.Op;
          PrevArg := Prev^.Arg;
        end;
        if (Cur^.Op = opPOP_TOP) and ((PrevOp = opLOAD_CONST) or
          ((PrevOp = opCOPY) and (PrevArg = 1))) then
        begin
          SetOp(Prev^, opNOP, 0);
          SetOp(Cur^, opNOP, 0);
          Done := False;
        end;
      end;
      if ((Cur <> nil) and IsJump(Cur^.Op)) or (not B.HasFallthrough) then
        Cur := nil;
      B := B.Next;
    end;
  until Done;
end;

{ a jump to the next instruction }
procedure TFlowGraph.RemoveRedundantJumps;
var
  B: TBasicBlock;
begin
  B := FEntry;
  while B <> nil do
  begin
    if IsUnconditionalJump(B.LastOp) and
      (B.Instrs[B.Used - 1].Target = B.Next) then
      SetOp(B.Instrs[B.Used - 1], opNOP, 0);
    B := B.Next;
  end;
end;

{ inline_small_exit_blocks: a short block that ends the function is copied
  to where a jump leads to it }
procedure InlineSmallExitBlocks(B: TBasicBlock);
const
  MAX_COPY_SIZE = 4;
var
  Target: TBasicBlock;
begin
  if not IsUnconditionalJump(B.LastOp) then
    Exit;
  Target := B.Instrs[B.Used - 1].Target;
  if Target.ExitsScope and (Target.Used <= MAX_COPY_SIZE) then
  begin
    SetOp(B.Instrs[B.Used - 1], opNOP, 0);
    B.Append(Target);
  end;
end;

{ jump_thread: a jump to a jump goes to the place of the second one }
function JumpThread(var Inst: TCfgInstr; const Target: TCfgInstr;
  Op: Integer): Boolean;
begin
  { the line of the second jump must not get lost }
  Result := ((Inst.Loc.LineNo = Target.Loc.LineNo) or
    (Target.Loc.LineNo = -1)) and (Inst.Target <> Target.Target);
  if Result then
  begin
    Inst.Target := Target.Target;
    Inst.Op := Op;
  end;
end;

{ fold_tuple_on_constants: N constants and a BUILD_TUPLE are one constant }
procedure TFlowGraph.FoldTupleOnConstants(B: TBasicBlock; First,
  N: Integer);
var
  I, Place: Integer;
  Items: TPyConstArray;
  C: TPyConst;
  Key: string;
begin
  for I := 0 to N - 1 do
    if not (ofConst in OpFlags[B.Instrs[First + I].Op]) then
      Exit;
  Items := nil;
  SetLength(Items, N);
  for I := 0 to N - 1 do
    Items[I] := FMeta.Consts[B.Instrs[First + I].Arg];
  C := PyCodes.ConstTuple(Items);
  Key := PyCodes.ConstKey(C);
  Place := 0;
  while (Place < Length(FConstKeys)) and (FConstKeys[Place] <> Key) do
    Inc(Place);
  if Place = Length(FConstKeys) then
  begin
    SetLength(FConstKeys, Place + 1);
    FConstKeys[Place] := Key;
    SetLength(FMeta.Consts, Place + 1);
    FMeta.Consts[Place] := C;
  end;
  for I := 0 to N - 1 do
    SetOp(B.Instrs[First + I], opNOP, 0);
  SetOp(B.Instrs[First + N], opLOAD_CONST, Place);
end;

{ swaptimize: a run of SWAPs in the smallest number of them. Place moves to
  the last one }
procedure Swaptimize(B: TBasicBlock; var Place: Integer);
const
  VISITED = -1;
var
  Depth, Len, Limit, I, J, NextJ, Top, Cur, Op, Arg: Integer;
  More: Boolean;
  Stack: array of Integer;
begin
  { find the length of the run and how deep it reaches }
  Depth := B.Instrs[Place].Arg;
  Len := 1;
  More := False;
  Limit := B.Used - Place;
  while Len < Limit do
  begin
    Op := B.Instrs[Place + Len].Op;
    if Op = opSWAP then
    begin
      if B.Instrs[Place + Len].Arg > Depth then
        Depth := B.Instrs[Place + Len].Arg;
      More := True;
    end
    else if Op <> opNOP then
      Break;
    Inc(Len);
  end;
  if not More then
    Exit;
  { do the swaps on a stack of numbers }
  Stack := nil;
  SetLength(Stack, Depth);
  for I := 0 to Depth - 1 do
    Stack[I] := I;
  for I := 0 to Len - 1 do
    if B.Instrs[Place + I].Op = opSWAP then
    begin
      Arg := B.Instrs[Place + I].Arg;
      Top := Stack[0];
      Stack[0] := Stack[Arg - 1];
      Stack[Arg - 1] := Top;
    end;
  { then write the cycles of the result, from the end }
  Cur := Len - 1;
  for I := 0 to Depth - 1 do
  begin
    if (Stack[I] = VISITED) or (Stack[I] = I) then
      Continue;
    J := I;
    while True do
    begin
      if J <> 0 then
      begin
        SetOp(B.Instrs[Place + Cur], opSWAP, J + 1);
        Dec(Cur);
      end;
      if Stack[J] = VISITED then
        Break;
      NextJ := Stack[J];
      Stack[J] := VISITED;
      J := NextJ;
    end;
  end;
  while Cur >= 0 do
  begin
    SetOp(B.Instrs[Place + Cur], opNOP, 0);
    Dec(Cur);
  end;
  Inc(Place, Len - 1);
end;

function Swappable(Op: Integer): Boolean;
begin
  Result := (Op = opSTORE_FAST) or (Op = opSTORE_FAST_MAYBE_NULL) or
    (Op = opPOP_TOP);
end;

{ the local variable that an instruction stores to, or -1 }
function StoresTo(const I: TCfgInstr): Integer;
begin
  Result := -1;
  if (I.Op = opSTORE_FAST) or (I.Op = opSTORE_FAST_MAYBE_NULL) then
    Result := I.Arg;
end;

{ the next instruction that a SWAP can be done with at once; all must be on
  the line LineNo, if that is not negative }
function NextSwappable(B: TBasicBlock; I, LineNo: Integer): Integer;
begin
  Inc(I);
  while I < B.Used do
  begin
    if (LineNo >= 0) and (B.Instrs[I].Loc.LineNo <> LineNo) then
      Exit(-1);
    if B.Instrs[I].Op <> opNOP then
    begin
      if Swappable(B.Instrs[I].Op) then
        Exit(I);
      Exit(-1);
    end;
    Inc(I);
  end;
  Result := -1;
end;

{ apply_static_swaps: instead of SWAP, change the order of what follows }
procedure ApplyStaticSwaps(B: TBasicBlock; I: Integer);
var
  J, K, N, LineNo, StoreJ, StoreK, StoreN, Count: Integer;
  T: TCfgInstr;
begin
  while I >= 0 do
  begin
    if B.Instrs[I].Op <> opSWAP then
    begin
      if (B.Instrs[I].Op = opNOP) or Swappable(B.Instrs[I].Op) then
      begin
        { nothing to do here, but before it there may be a SWAP }
        Dec(I);
        Continue;
      end;
      Exit;
    end;
    J := NextSwappable(B, I, -1);
    if J < 0 then
      Exit;
    K := J;
    LineNo := B.Instrs[J].Loc.LineNo;
    for Count := B.Instrs[I].Arg - 1 downto 1 do
    begin
      K := NextSwappable(B, K, LineNo);
      if K < 0 then
        Exit;
    end;
    { stores to the same variable must keep their order }
    StoreJ := StoresTo(B.Instrs[J]);
    StoreK := StoresTo(B.Instrs[K]);
    if (StoreJ >= 0) or (StoreK >= 0) then
    begin
      if StoreJ = StoreK then
        Exit;
      for N := J + 1 to K - 1 do
      begin
        StoreN := StoresTo(B.Instrs[N]);
        if (StoreN >= 0) and ((StoreN = StoreJ) or (StoreN = StoreK)) then
          Exit;
      end;
    end;
    SetOp(B.Instrs[I], opNOP, 0);
    T := B.Instrs[J];
    B.Instrs[J] := B.Instrs[K];
    B.Instrs[K] := T;
    Dec(I);
  end;
end;

procedure TFlowGraph.OptimizeBasicBlock(B: TBasicBlock);
var
  I, Op, Arg, NextOp, JumpOp: Integer;
  Target: TBasicBlock;
  C: TPyConst;

  { what stands at the place of the jump I; a jump to a JUMP is changed
    and looked at again }
  procedure Thread(NewOp: Integer);
  begin
    if (Target.Instrs[0].Op = opJUMP) and
      JumpThread(B.Instrs[I], Target.Instrs[0], NewOp) then
      Dec(I);
  end;

  procedure LoadConst;
  begin
    case NextOp of
      opPOP_JUMP_IF_FALSE, opPOP_JUMP_IF_TRUE:
        begin
          { the way is known }
          C := FMeta.Consts[Arg];
          SetOp(B.Instrs[I], opNOP, 0);
          if PyCodes.ConstTruth(C) = (NextOp = opPOP_JUMP_IF_TRUE) then
            B.Instrs[I + 1].Op := opJUMP
          else
            SetOp(B.Instrs[I + 1], opNOP, 0);
        end;
      opIS_OP:
        begin
          C := FMeta.Consts[Arg];
          JumpOp := 0;
          if I + 2 < B.Used then
            JumpOp := B.Instrs[I + 2].Op;
          if (C.Kind = pcNone) and ((JumpOp = opPOP_JUMP_IF_FALSE) or
            (JumpOp = opPOP_JUMP_IF_TRUE)) then
          begin
            { "x is None" with a jump is one instruction }
            if (B.Instrs[I + 1].Arg <> 0) <>
              (JumpOp = opPOP_JUMP_IF_FALSE) then
              B.Instrs[I + 2].Op := opPOP_JUMP_IF_NOT_NONE
            else
              B.Instrs[I + 2].Op := opPOP_JUMP_IF_NONE;
            SetOp(B.Instrs[I], opNOP, 0);
            SetOp(B.Instrs[I + 1], opNOP, 0);
          end;
        end;
      opRETURN_VALUE:
        begin
          SetOp(B.Instrs[I], opNOP, 0);
          Inc(I);
          SetOp(B.Instrs[I], opRETURN_CONST, Arg);
        end;
    end;
  end;

  procedure BuildTuple;
  begin
    if (NextOp = opUNPACK_SEQUENCE) and (Arg = B.Instrs[I + 1].Arg) then
      case Arg of
        1:
          begin
            SetOp(B.Instrs[I], opNOP, 0);
            SetOp(B.Instrs[I + 1], opNOP, 0);
            Exit;
          end;
        2, 3:
          begin
            { a, b = b, a }
            SetOp(B.Instrs[I], opNOP, 0);
            B.Instrs[I + 1].Op := opSWAP;
            Exit;
          end;
      end;
    if I >= Arg then
      FoldTupleOnConstants(B, I - Arg, Arg);
  end;

begin
  Target := nil;
  Op := 0;
  Arg := 0;
  I := 0;
  while I < B.Used do
  begin
    { a copy of a constant is treated as that constant }
    if not ((Op = opLOAD_CONST) and (B.Instrs[I].Op = opCOPY) and
      (B.Instrs[I].Arg = 1)) then
    begin
      Op := B.Instrs[I].Op;
      Arg := B.Instrs[I].Arg;
      Target := nil;
      if HasTarget(Op) then
        Target := B.Instrs[I].Target;
    end;
    NextOp := 0;
    if I + 1 < B.Used then
      NextOp := B.Instrs[I + 1].Op;
    case Op of
      opLOAD_CONST:
        LoadConst;
      opBUILD_TUPLE:
        BuildTuple;
      opPOP_JUMP_IF_NOT_NONE, opPOP_JUMP_IF_NONE, opPOP_JUMP_IF_FALSE,
      opPOP_JUMP_IF_TRUE, opJUMP:
        Thread(Op);
      opSWAP:
        if Arg = 1 then
          SetOp(B.Instrs[I], opNOP, 0)
        else
        begin
          Swaptimize(B, I);
          ApplyStaticSwaps(B, I);
        end;
      opPUSH_NULL:
        if (NextOp = opLOAD_GLOBAL) and
          ((B.Instrs[I + 1].Arg and 1) = 0) then
        begin
          { LOAD_GLOBAL can push the NULL itself }
          SetOp(B.Instrs[I], opNOP, 0);
          B.Instrs[I + 1].Arg := B.Instrs[I + 1].Arg or 1;
        end;
    end;
    Inc(I);
  end;
end;

procedure TFlowGraph.OptimizeCfg;
var
  B: TBasicBlock;
begin
  EliminateEmptyBlocks;
  B := FEntry;
  while B <> nil do
  begin
    InlineSmallExitBlocks(B);
    B := B.Next;
  end;
  B := FEntry;
  while B <> nil do
  begin
    OptimizeBasicBlock(B);
    B := B.Next;
  end;
  RemoveRedundantNopsAndPairs;
  B := FEntry;
  while B <> nil do
  begin
    InlineSmallExitBlocks(B);
    B := B.Next;
  end;
  MarkReachable;
  { the unreachable instructions go }
  B := FEntry;
  while B <> nil do
  begin
    if B.Predecessors = 0 then
      B.Used := 0;
    B := B.Next;
  end;
  B := FEntry;
  while B <> nil do
  begin
    RemoveRedundantNops(B);
    B := B.Next;
  end;
  EliminateEmptyBlocks;
  RemoveRedundantJumps;
end;

procedure TFlowGraph.RemoveUnusedConsts;
var
  B: TBasicBlock;
  NewPlace: array of Integer;
  I, N: Integer;
begin
  if Length(FMeta.Consts) = 0 then
    Exit;
  NewPlace := nil;
  SetLength(NewPlace, Length(FMeta.Consts));
  for I := 0 to High(NewPlace) do
    NewPlace[I] := -1;
  { the first one may be the docstring }
  NewPlace[0] := 0;
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      if ofConst in OpFlags[B.Instrs[I].Op] then
        NewPlace[B.Instrs[I].Arg] := 0;
    B := B.Next;
  end;
  N := 0;
  for I := 0 to High(NewPlace) do
    if NewPlace[I] >= 0 then
    begin
      NewPlace[I] := N;
      if N <> I then
        FMeta.Consts[N] := FMeta.Consts[I];
      Inc(N);
    end
    else if FMeta.Consts[I].Kind = pcCode then
      { nothing else holds the code of a function that is not reached }
      FMeta.Consts[I].Code.Free;
  if N = Length(NewPlace) then
    Exit;
  SetLength(FMeta.Consts, N);
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      if ofConst in OpFlags[B.Instrs[I].Op] then
        B.Instrs[I].Arg := NewPlace[B.Instrs[I].Arg];
    B := B.Next;
  end;
end;

{ ---- local variables that may have no value ---- }

{ maybe_push: a block is looked at again when more variables turn out to be
  unsafe at its start }
procedure MaybePush(B: TBasicBlock; Mask: QWord; Work: TWorkList);
var
  Both: QWord;
begin
  Both := B.UnsafeLocals or Mask;
  if B.UnsafeLocals <> Both then
  begin
    B.UnsafeLocals := Both;
    if not B.Visited then
    begin
      Work.Push(B);
      B.Visited := True;
    end;
  end;
end;

procedure ScanBlockForLocals(B: TBasicBlock; Work: TWorkList);
var
  Unsafe, Bit: QWord;
  I: Integer;
begin
  { a bit that is set stands for a variable that may have no value }
  Unsafe := B.UnsafeLocals;
  for I := 0 to B.Used - 1 do
  begin
    if B.Instrs[I].Except_ <> nil then
      MaybePush(B.Instrs[I].Except_, Unsafe, Work);
    if B.Instrs[I].Arg >= 64 then
      Continue;
    Bit := QWord(1) shl B.Instrs[I].Arg;
    case B.Instrs[I].Op of
      opDELETE_FAST, opLOAD_FAST_AND_CLEAR, opSTORE_FAST_MAYBE_NULL:
        Unsafe := Unsafe or Bit;
      opSTORE_FAST, opLOAD_FAST_CHECK:
        Unsafe := Unsafe and not Bit;
      opLOAD_FAST:
        begin
          if (Unsafe and Bit) <> 0 then
            B.Instrs[I].Op := opLOAD_FAST_CHECK;
          Unsafe := Unsafe and not Bit;
        end;
    end;
  end;
  if (B.Next <> nil) and B.HasFallthrough then
    MaybePush(B.Next, Unsafe, Work);
  if (B.Used > 0) and IsJump(B.LastOp) then
    MaybePush(B.Instrs[B.Used - 1].Target, Unsafe, Work);
end;

{ the variables from the 65th on are checked within each block only }
procedure TFlowGraph.FastScanManyLocals(NLocals: Integer);
var
  States: array of Integer;
  B: TBasicBlock;
  BlockNum, I, Arg: Integer;
begin
  { the number of the last block that gave the variable a value }
  States := nil;
  SetLength(States, NLocals - 64);
  BlockNum := 0;
  B := FEntry;
  while B <> nil do
  begin
    Inc(BlockNum);
    for I := 0 to B.Used - 1 do
    begin
      Arg := B.Instrs[I].Arg;
      if Arg < 64 then
        Continue;
      case B.Instrs[I].Op of
        opDELETE_FAST, opLOAD_FAST_AND_CLEAR, opSTORE_FAST_MAYBE_NULL:
          States[Arg - 64] := BlockNum - 1;
        opSTORE_FAST:
          States[Arg - 64] := BlockNum;
        opLOAD_FAST:
          begin
            if States[Arg - 64] <> BlockNum then
              B.Instrs[I].Op := opLOAD_FAST_CHECK;
            States[Arg - 64] := BlockNum;
          end;
      end;
    end;
    B := B.Next;
  end;
end;

procedure TFlowGraph.AddChecksForUninitialized(NLocals, NParams: Integer);
var
  Work: TWorkList;
  B: TBasicBlock;
  StartMask: QWord;
  I: Integer;
begin
  if NLocals = 0 then
    Exit;
  if NLocals > 64 then
  begin
    FastScanManyLocals(NLocals);
    NLocals := 64;
  end;
  ClearVisited;
  Work := TWorkList.Create;
  try
    { the parameters have values at the start }
    StartMask := 0;
    for I := NParams to NLocals - 1 do
      StartMask := StartMask or (QWord(1) shl I);
    MaybePush(FEntry, StartMask, Work);
    { each block once }
    B := FEntry;
    while B <> nil do
    begin
      ScanBlockForLocals(B, Work);
      B := B.Next;
    end;
    { and again where something changed }
    while Work.Count > 0 do
    begin
      B := Work.Pop;
      B.Visited := False;
      ScanBlockForLocals(B, Work);
    end;
  finally
    Work.Free;
  end;
end;

{ ---- the blocks that run only after an exception ---- }

procedure TFlowGraph.MarkWarm;
var
  Work: TWorkList;
  B: TBasicBlock;
  I: Integer;
begin
  ClearVisited;
  Work := TWorkList.Create;
  try
    Work.Push(FEntry);
    FEntry.Visited := True;
    while Work.Count > 0 do
    begin
      B := Work.Pop;
      B.Warm := True;
      if (B.Next <> nil) and B.HasFallthrough and
        (not B.Next.Visited) then
      begin
        Work.Push(B.Next);
        B.Next.Visited := True;
      end;
      for I := 0 to B.Used - 1 do
        if IsJump(B.Instrs[I].Op) and
          (not B.Instrs[I].Target.Visited) then
        begin
          Work.Push(B.Instrs[I].Target);
          B.Instrs[I].Target.Visited := True;
        end;
    end;
  finally
    Work.Free;
  end;
end;

procedure TFlowGraph.MarkCold;
var
  Work: TWorkList;
  B: TBasicBlock;
  I: Integer;

  procedure Visit(T: TBasicBlock);
  begin
    if (not T.Warm) and (not T.Visited) then
    begin
      Work.Push(T);
      T.Visited := True;
    end;
  end;

begin
  MarkWarm;
  ClearVisited;
  Work := TWorkList.Create;
  try
    B := FEntry;
    while B <> nil do
    begin
      if B.IsExceptHandler then
      begin
        Work.Push(B);
        B.Visited := True;
      end;
      B := B.Next;
    end;
    while Work.Count > 0 do
    begin
      B := Work.Pop;
      B.Cold := True;
      if (B.Next <> nil) and B.HasFallthrough then
        Visit(B.Next);
      for I := 0 to B.Used - 1 do
        if IsJump(B.Instrs[I].Op) then
          Visit(B.Instrs[I].Target);
    end;
  finally
    Work.Free;
  end;
end;

procedure TFlowGraph.PushColdBlocksToEnd;
var
  B, J, BEnd, ColdBlocks, ColdTail: TBasicBlock;
  NextLabel: Integer;
begin
  if FEntry.Next = nil then
    { a single block }
    Exit;
  MarkCold;
  NextLabel := MaxLabel + 1;
  { a cold block that goes on with a warm one needs a jump }
  B := FEntry;
  while B <> nil do
  begin
    if B.Cold and B.HasFallthrough and (B.Next <> nil) and B.Next.Warm then
    begin
      J := NewBlock;
      if B.Next.Lbl = NO_LABEL then
      begin
        B.Next.Lbl := NextLabel;
        Inc(NextLabel);
      end;
      J.AddOp(opJUMP, B.Next.Lbl, NO_LOCATION);
      J.Cold := True;
      J.Next := B.Next;
      J.Instrs[0].Target := J.Next;
      B.Next := J;
    end;
    B := B.Next;
  end;
  { take each run of cold blocks out and put it at the end }
  ColdBlocks := nil;
  ColdTail := nil;
  B := FEntry;
  while B.Next <> nil do
  begin
    while (B.Next <> nil) and (not B.Next.Cold) do
      B := B.Next;
    if B.Next = nil then
      Break;
    { B is the last warm block before a cold one }
    BEnd := B.Next;
    while (BEnd.Next <> nil) and BEnd.Next.Cold do
      BEnd := BEnd.Next;
    if ColdBlocks = nil then
      ColdBlocks := B.Next
    else
      ColdTail.Next := B.Next;
    ColdTail := BEnd;
    B.Next := BEnd.Next;
    BEnd.Next := nil;
  end;
  B.Next := ColdBlocks;
  if ColdBlocks <> nil then
    RemoveRedundantJumps;
end;

{ ---- the numbers of the lines ---- }

{ a block at the end of a function that has no line of its own takes that
  of the jump to it, so each jump gets its own copy }
procedure TFlowGraph.DuplicateExitsWithoutLineNo;
var
  B, Target, New: TBasicBlock;
  Last: PCfgInstr;
  NextLabel: Integer;
begin
  NextLabel := MaxLabel + 1;
  B := FEntry;
  while B <> nil do
  begin
    Last := @B.Instrs[B.Used - 1];
    if IsJump(Last^.Op) then
    begin
      Target := Last^.Target;
      if Target.ExitsWithoutLineNo and (Target.Predecessors > 1) then
      begin
        New := NewBlock;
        New.Append(Target);
        New.Instrs[0].Loc := Last^.Loc;
        Last^.Target := New;
        Dec(Target.Predecessors);
        New.Predecessors := 1;
        New.Next := Target.Next;
        New.Lbl := NextLabel;
        Inc(NextLabel);
        Target.Next := New;
      end;
    end;
    B := B.Next;
  end;
  B := FEntry;
  while B <> nil do
  begin
    if B.HasFallthrough and (B.Next <> nil) and (B.Used > 0) and
      B.Next.ExitsWithoutLineNo then
      B.Next.Instrs[0].Loc := B.Instrs[B.Used - 1].Loc;
    B := B.Next;
  end;
end;

procedure TFlowGraph.PropagateLineNumbers;
var
  B, Target: TBasicBlock;
  Prev: TSourceLocation;
  I: Integer;
begin
  B := FEntry;
  while B <> nil do
  begin
    if B.Used > 0 then
    begin
      Prev := NO_LOCATION;
      for I := 0 to B.Used - 1 do
        if B.Instrs[I].Loc.LineNo < 0 then
          B.Instrs[I].Loc := Prev
        else
          Prev := B.Instrs[I].Loc;
      { into the block after it and the one that it jumps to, if this is
        the only way there }
      if B.HasFallthrough and (B.Next.Predecessors = 1) and
        (B.Next.Instrs[0].Loc.LineNo < 0) then
        B.Next.Instrs[0].Loc := Prev;
      if IsJump(B.LastOp) then
      begin
        Target := B.Instrs[B.Used - 1].Target;
        if (Target.Predecessors = 1) and
          (Target.Instrs[0].Loc.LineNo < 0) then
          Target.Instrs[0].Loc := Prev;
      end;
    end;
    B := B.Next;
  end;
end;

procedure TFlowGraph.GuaranteeLineNoForExits;
var
  B: TBasicBlock;
  LineNo, I: Integer;
begin
  LineNo := FMeta.FirstLineNo;
  B := FEntry;
  while B <> nil do
  begin
    if B.Used > 0 then
      if B.Instrs[B.Used - 1].Loc.LineNo < 0 then
      begin
        if B.LastOp = opRETURN_VALUE then
          for I := 0 to B.Used - 1 do
            B.Instrs[I].Loc.LineNo := LineNo;
      end
      else
        LineNo := B.Instrs[B.Used - 1].Loc.LineNo;
    B := B.Next;
  end;
end;

{ _PyCfg_OptimizeCodeUnit }
procedure TFlowGraph.Optimize(NLocals, NParams: Integer);
begin
  TranslateLabels;
  MarkExceptHandlers;
  LabelExceptionTargets;
  OptimizeCfg;
  RemoveUnusedConsts;
  AddChecksForUninitialized(NLocals, NParams);
  PushColdBlocksToEnd;
  { resolve_line_numbers }
  DuplicateExitsWithoutLineNo;
  PropagateLineNumbers;
  GuaranteeLineNoForExits;
end;

{ ---- the names of the locals: compile.c ---- }

function TFlowGraph.PrepareLocalsPlus(Flags: Integer): Integer;
var
  NLocals, NCells, NFree, I, J, Used, Old, Dropped: Integer;
  { the place of each cell and free variable among all names }
  Fixed, Sorted: array of Integer;
  B: TBasicBlock;
begin
  NLocals := FMeta.VarNames.Count;
  NCells := FMeta.CellVars.Count;
  NFree := FMeta.FreeVars.Count;
  { build_cellfixedoffsets: an argument that is a cell has one place only }
  Fixed := nil;
  SetLength(Fixed, NCells + NFree);
  for I := 0 to High(Fixed) do
    Fixed[I] := NLocals + I;
  for I := 0 to FMeta.CellVars.Used - 1 do
  begin
    J := FMeta.VarNames.Get(FMeta.CellVars.Names[I], -1);
    if J >= 0 then
      Fixed[FMeta.CellVars.Values[I]] := J;
  end;
  { insert_prefix_instructions }
  if (Flags and (CO_GENERATOR or CO_COROUTINE or
    CO_ASYNC_GENERATOR)) <> 0 then
  begin
    FEntry.Insert(0, opRETURN_GENERATOR, 0,
      Location(FMeta.FirstLineNo, FMeta.FirstLineNo, -1, -1));
    FEntry.Insert(1, opPOP_TOP, 0, NO_LOCATION);
  end;
  if NCells > 0 then
  begin
    { the cells of arguments come first, in the order of the arguments }
    Sorted := nil;
    SetLength(Sorted, NCells + NLocals);
    for I := 0 to NCells - 1 do
      Sorted[Fixed[I]] := I + 1;
    Used := 0;
    I := 0;
    while Used < NCells do
    begin
      Old := Sorted[I] - 1;
      Inc(I);
      if Old = -1 then
        Continue;
      FEntry.Insert(Used, opMAKE_CELL, Old, NO_LOCATION);
      Inc(Used);
    end;
  end;
  if NFree > 0 then
    FEntry.Insert(0, opCOPY_FREE_VARS, NFree, NO_LOCATION);
  { fix_cell_offsets }
  Dropped := 0;
  for I := 0 to High(Fixed) do
    if Fixed[I] = I + NLocals then
      Dec(Fixed[I], Dropped)
    else
      Inc(Dropped);
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      case B.Instrs[I].Op of
        opMAKE_CELL, opLOAD_CLOSURE, opLOAD_DEREF, opSTORE_DEREF,
        opDELETE_DEREF, opLOAD_FROM_DICT_OR_DEREF:
          B.Instrs[I].Arg := Fixed[B.Instrs[I].Arg];
      end;
    B := B.Next;
  end;
  Result := NLocals + NCells + NFree - Dropped;
end;

{ ---- the depth of the stack ---- }

{ _PyCfg_Stackdepth }
function TFlowGraph.StackDepth(Flags: Integer): Integer;
var
  Work: TWorkList;
  B, Next: TBasicBlock;
  Depth, TargetDepth, I, Op, Arg: Integer;

  procedure Push(T: TBasicBlock; D: Integer);
  begin
    if (T.StartDepth < D) and (T.StartDepth < 100) then
    begin
      T.StartDepth := D;
      Work.Push(T);
    end;
  end;

begin
  B := FEntry;
  while B <> nil do
  begin
    B.StartDepth := Low(Integer);
    B := B.Next;
  end;
  Result := 0;
  Work := TWorkList.Create;
  try
    { the generator itself is on the stack at the start }
    Push(FEntry, Ord((Flags and (CO_GENERATOR or CO_COROUTINE or
      CO_ASYNC_GENERATOR)) <> 0));
    while Work.Count > 0 do
    begin
      B := Work.Pop;
      Depth := B.StartDepth;
      Next := B.Next;
      for I := 0 to B.Used - 1 do
      begin
        Op := B.Instrs[I].Op;
        Arg := B.Instrs[I].Arg;
        if HasTarget(Op) then
        begin
          TargetDepth := Depth + Opcode.OpStackEffect(Op, Arg, 1);
          if TargetDepth > Result then
            Result := TargetDepth;
          Push(B.Instrs[I].Target, TargetDepth);
        end;
        Inc(Depth, Opcode.OpStackEffect(Op, Arg, 0));
        if Depth > Result then
          Result := Depth;
        if IsUnconditionalJump(Op) or IsScopeExit(Op) then
        begin
          { what follows is not reached from here }
          Next := nil;
          Break;
        end;
      end;
      if Next <> nil then
        Push(Next, Depth);
    end;
  finally
    Work.Free;
  end;
end;

{ ---- the jumps ---- }

{ _PyCfg_ConvertPseudoOps }
procedure TFlowGraph.ConvertPseudoOps;
var
  B: TBasicBlock;
  I: Integer;
begin
  B := FEntry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
      if IsBlockPush(B.Instrs[I].Op) or (B.Instrs[I].Op = opPOP_BLOCK) then
        SetOp(B.Instrs[I], opNOP, 0)
      else if B.Instrs[I].Op = opSTORE_FAST_MAYBE_NULL then
        B.Instrs[I].Op := opSTORE_FAST;
    B := B.Next;
  end;
  B := FEntry;
  while B <> nil do
  begin
    RemoveRedundantNops(B);
    B := B.Next;
  end;
end;

{ only JUMP_BACKWARD can go back, so that an interrupt is seen in each
  loop }
procedure TFlowGraph.NormalizeJumpsInBlock(B: TBasicBlock);
var
  Last: PCfgInstr;
  Forward_: Boolean;
  Reversed: Integer;
  Back, Target: TBasicBlock;
begin
  if (B.Used = 0) or (not IsJump(B.LastOp)) then
    Exit;
  Last := @B.Instrs[B.Used - 1];
  Forward_ := not Last^.Target.Visited;
  case Last^.Op of
    opJUMP:
      begin
        Last^.Op := opJUMP_BACKWARD;
        if Forward_ then
          Last^.Op := opJUMP_FORWARD;
        Exit;
      end;
    opJUMP_NO_INTERRUPT:
      begin
        Last^.Op := opJUMP_BACKWARD_NO_INTERRUPT;
        if Forward_ then
          Last^.Op := opJUMP_FORWARD;
        Exit;
      end;
  end;
  if Forward_ then
    Exit;
  Reversed := 0;
  case Last^.Op of
    opPOP_JUMP_IF_NOT_NONE:
      Reversed := opPOP_JUMP_IF_NONE;
    opPOP_JUMP_IF_NONE:
      Reversed := opPOP_JUMP_IF_NOT_NONE;
    opPOP_JUMP_IF_FALSE:
      Reversed := opPOP_JUMP_IF_TRUE;
    opPOP_JUMP_IF_TRUE:
      Reversed := opPOP_JUMP_IF_FALSE;
  end;
  { "if it holds, go back" becomes "if it does not hold, step over the
    jump back" }
  Target := Last^.Target;
  Back := NewBlock;
  Back.AddOp(opJUMP, Target.Lbl, Last^.Loc);
  Back.Instrs[0].Target := Target;
  Last^.Op := Reversed;
  Last^.Target := B.Next;
  Back.Cold := B.Cold;
  Back.Next := B.Next;
  B.Next := Back;
end;

{ _PyCfg_ResolveJumps }
procedure TFlowGraph.ResolveJumps;
var
  B: TBasicBlock;
  Total, Here, Size, I: Integer;
  Again: Boolean;
  P: PCfgInstr;
begin
  ClearVisited;
  B := FEntry;
  while B <> nil do
  begin
    B.Visited := True;
    NormalizeJumpsInBlock(B);
    B := B.Next;
  end;
  { resolve_jump_offsets: a far jump needs more room, and that can move the
    others }
  repeat
    Total := 0;
    B := FEntry;
    while B <> nil do
    begin
      Size := B.Size;
      B.Offset := Total;
      Inc(Total, Size);
      B := B.Next;
    end;
    Again := False;
    B := FEntry;
    while B <> nil do
    begin
      Here := B.Offset;
      for I := 0 to B.Used - 1 do
      begin
        P := @B.Instrs[I];
        Size := InstrSize(P^.Op, P^.Arg);
        { a jump is relative to the instruction after it }
        Inc(Here, Size);
        if not IsJump(P^.Op) then
          Continue;
        P^.Arg := Abs(P^.Target.Offset - Here);
        if InstrSize(P^.Op, P^.Arg) <> Size then
          Again := True;
      end;
      B := B.Next;
    end;
  until not Again;
end;

{ ---- Python/assemble.c ---- }

type
  { bytes with room for more }
  TByteWriter = record
    Data: RawByteString;
    Used: Integer;
  end;

procedure PutByte(var W: TByteWriter; B: Integer);
begin
  if W.Used = Length(W.Data) then
    SetLength(W.Data, 2 * W.Used + 64);
  Inc(W.Used);
  W.Data[W.Used] := AnsiChar(B and 255);
end;

function BytesOf(const W: TByteWriter): RawByteString;
begin
  Result := Copy(W.Data, 1, W.Used);
end;

{ assemble_emit_exception_table_item: six bits in a byte, the highest
  first; First marks the start of an entry }
procedure PutExceptItem(var W: TByteWriter; Value: Integer; First: Boolean);
var
  Msb, Shift: Integer;
begin
  Msb := 0;
  if First then
    Msb := 128;
  for Shift := 4 downto 1 do
    if Value >= 1 shl (6 * Shift) then
    begin
      PutByte(W, ((Value shr (6 * Shift)) and $3F) or 64 or Msb);
      Msb := 0;
    end;
  PutByte(W, (Value and $3F) or Msb);
end;

{ assemble_exception_table }
function ExceptionTableOf(Entry: TBasicBlock): RawByteString;
var
  W: TByteWriter;
  B, Handler, H: TBasicBlock;
  Start, Here, I, Depth: Integer;

  procedure Finish;
  begin
    if Handler = nil then
      Exit;
    Depth := Handler.StartDepth - 1;
    if Handler.PreserveLasti then
      Dec(Depth);
    PutExceptItem(W, Start, True);
    PutExceptItem(W, Here - Start, False);
    PutExceptItem(W, Handler.Offset, False);
    PutExceptItem(W, (Depth shl 1) or Ord(Handler.PreserveLasti), False);
  end;

begin
  W.Data := '';
  W.Used := 0;
  Handler := nil;
  Start := -1;
  Here := 0;
  B := Entry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
    begin
      H := B.Instrs[I].Except_;
      if H <> Handler then
      begin
        Finish;
        Start := Here;
        Handler := H;
      end;
      Inc(Here, InstrSize(B.Instrs[I].Op, B.Instrs[I].Arg));
    end;
    B := B.Next;
  end;
  Finish;
  Result := BytesOf(W);
end;

procedure PutVarint(var W: TByteWriter; Value: LongWord);
begin
  while Value >= 64 do
  begin
    PutByte(W, 64 or Integer(Value and 63));
    Value := Value shr 6;
  end;
  PutByte(W, Integer(Value));
end;

procedure PutSignedVarint(var W: TByteWriter; Value: Integer);
begin
  if Value < 0 then
    PutVarint(W, (LongWord(-Value) shl 1) or 1)
  else
    PutVarint(W, LongWord(Value) shl 1);
end;

function SameLocation(const A, B: TSourceLocation): Boolean;
begin
  Result := (A.LineNo = B.LineNo) and (A.EndLineNo = B.EndLineNo) and
    (A.ColOffset = B.ColOffset) and (A.EndColOffset = B.EndColOffset);
end;

{ assemble_location_info }
function LineTableOf(Entry: TBasicBlock;
  FirstLineNo: Integer): RawByteString;
var
  W: TByteWriter;
  B: TBasicBlock;
  Loc: TSourceLocation;
  LineNo, Size, I: Integer;

  procedure First(Code, Length_: Integer);
  begin
    PutByte(W, 128 or (Code shl 3) or (Length_ - 1));
  end;

  { write_location_info_entry }
  procedure Entry_(Length_: Integer);
  var
    Delta, Col, EndCol: Integer;
  begin
    if Loc.LineNo = -1 then
    begin
      First(15, Length_);
      Exit;
    end;
    Delta := Loc.LineNo - LineNo;
    Col := Loc.ColOffset;
    EndCol := Loc.EndColOffset;
    if (Col < 0) or (EndCol < 0) then
    begin
      if (Loc.EndLineNo = Loc.LineNo) or (Loc.EndLineNo < 0) then
      begin
        { no columns }
        First(13, Length_);
        PutSignedVarint(W, Delta);
        LineNo := Loc.LineNo;
        Exit;
      end;
    end
    else if Loc.EndLineNo = Loc.LineNo then
    begin
      if (Delta = 0) and (Col < 80) and (EndCol - Col < 16) and
        (EndCol >= Col) then
      begin
        { the short form }
        First(Col shr 3, Length_);
        PutByte(W, ((Col and 7) shl 4) or (EndCol - Col));
        Exit;
      end;
      if (Delta >= 0) and (Delta < 3) and (Col < 128) and
        (EndCol < 128) then
      begin
        First(10 + Delta, Length_);
        PutByte(W, Col);
        PutByte(W, EndCol);
        LineNo := Loc.LineNo;
        Exit;
      end;
    end;
    { the long form }
    First(14, Length_);
    PutSignedVarint(W, Delta);
    PutVarint(W, LongWord(Loc.EndLineNo - Loc.LineNo));
    PutVarint(W, LongWord(Loc.ColOffset + 1));
    PutVarint(W, LongWord(Loc.EndColOffset + 1));
    LineNo := Loc.LineNo;
  end;

  { an entry is for at most eight units of code }
  procedure Emit;
  begin
    while Size > 8 do
    begin
      Entry_(8);
      Dec(Size, 8);
    end;
    if Size > 0 then
      Entry_(Size);
    Size := 0;
  end;

begin
  W.Data := '';
  W.Used := 0;
  LineNo := FirstLineNo;
  Loc := NO_LOCATION;
  Size := 0;
  B := Entry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
    begin
      if not SameLocation(Loc, B.Instrs[I].Loc) then
      begin
        Emit;
        Loc := B.Instrs[I].Loc;
      end;
      Inc(Size, InstrSize(B.Instrs[I].Op, B.Instrs[I].Arg));
    end;
    B := B.Next;
  end;
  Emit;
  Result := BytesOf(W);
end;

{ assemble_emit_instr }
function CodeOf(Entry: TBasicBlock): RawByteString;
var
  W: TByteWriter;
  B: TBasicBlock;
  I, J, Arg, Op: Integer;
begin
  W.Data := '';
  W.Used := 0;
  B := Entry;
  while B <> nil do
  begin
    for I := 0 to B.Used - 1 do
    begin
      Op := B.Instrs[I].Op;
      Arg := B.Instrs[I].Arg;
      for J := 3 downto 1 do
        if Arg >= 1 shl (8 * J) then
        begin
          PutByte(W, opEXTENDED_ARG);
          PutByte(W, Arg shr (8 * J));
        end;
      PutByte(W, Op);
      PutByte(W, Arg);
      for J := 1 to 2 * OpCaches[Op] do
        PutByte(W, 0);
    end;
    B := B.Next;
  end;
  Result := BytesOf(W);
end;

{ compute_localsplus_info }
procedure SetLocalsPlus(Code: TPyCode; Meta: TUnitMeta; Count: Integer);
var
  I, K, Offset, NLocals, Dropped: Integer;
  Name: string;
begin
  SetLength(Code.LocalsPlusNames, Count);
  SetLength(Code.LocalsPlusKinds, Count);
  for I := 0 to Meta.VarNames.Used - 1 do
  begin
    Name := Meta.VarNames.Names[I];
    K := CO_FAST_LOCAL;
    if Meta.FastHidden.Has(Name) then
      K := K or CO_FAST_HIDDEN;
    if Meta.CellVars.Has(Name) then
      K := K or CO_FAST_CELL;
    Code.LocalsPlusNames[Meta.VarNames.Values[I]] := Name;
    Code.LocalsPlusKinds[Meta.VarNames.Values[I]] := K;
  end;
  NLocals := Meta.VarNames.Count;
  Dropped := 0;
  for I := 0 to Meta.CellVars.Used - 1 do
  begin
    Name := Meta.CellVars.Names[I];
    if Meta.VarNames.Has(Name) then
    begin
      { it is there as an argument }
      Inc(Dropped);
      Continue;
    end;
    Offset := Meta.CellVars.Values[I] + NLocals - Dropped;
    Code.LocalsPlusNames[Offset] := Name;
    Code.LocalsPlusKinds[Offset] := CO_FAST_CELL;
  end;
  for I := 0 to Meta.FreeVars.Used - 1 do
  begin
    Offset := Meta.FreeVars.Values[I] + NLocals - Dropped;
    Code.LocalsPlusNames[Offset] := Meta.FreeVars.Names[I];
    Code.LocalsPlusKinds[Offset] := CO_FAST_FREE;
  end;
end;

function AssembleUnit(Seq: TInstrSequence; Meta: TUnitMeta; Flags,
  ParamCount: Integer; const Filename: string): TPyCode;
var
  G: TFlowGraph;
  Count: Integer;
begin
  G := TFlowGraph.Create(Seq, Meta);
  try
    G.Optimize(Meta.VarNames.Count, ParamCount);
    Count := G.PrepareLocalsPlus(Flags);
    Result := TPyCode.Create;
    Result.StackSize := G.StackDepth(Flags);
    G.ConvertPseudoOps;
    { the offsets of the blocks }
    G.ResolveJumps;
    Result.Code := CodeOf(G.Entry);
    Result.LineTable := LineTableOf(G.Entry, Meta.FirstLineNo);
    Result.ExceptionTable := ExceptionTableOf(G.Entry);
  finally
    G.Free;
  end;
  { makecode }
  Result.Name := Meta.Name;
  Result.QualName := Meta.QualName;
  Result.QualNameShared := Meta.QualNameShared;
  if Result.QualName = '' then
    Result.QualName := Meta.Name;
  Result.Filename := Filename;
  Result.Flags := Flags;
  Result.ArgCount := Meta.PosOnlyArgCount + Meta.ArgCount;
  Result.PosOnlyArgCount := Meta.PosOnlyArgCount;
  Result.KwOnlyArgCount := Meta.KwOnlyArgCount;
  Result.FirstLineNo := Meta.FirstLineNo;
  Result.Consts := Meta.Consts;
  { the code object owns them now }
  Meta.Consts := nil;
  Result.Names := Meta.Names.ToArray;
  SetLocalsPlus(Result, Meta, Count);
end;

end.
