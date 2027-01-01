unit PyCompiler;

{ PyCompiler - Python's compiler: from a source text to the code objects that
  CPython 3.12 runs.

  A translation of Python/compile.c (CPython v3.12.13), in the order of that
  file. The work is done in steps, as there:

  - Code.CompileSource parses the source and makes all the checks of the
    compiler: every SyntaxError and SyntaxWarning comes from there, so this
    unit has none of its own.
  - AstOpt.AstOptimize folds the constants (Python/ast_opt.c).
  - PyNodes turns the tree into nodes, and SymTables finds out what the
    names are (Python/symtable.c).
  - This unit writes the instructions of each block.
  - SourceText finds the encoding of the bytes of a source file.
  - FlowGraph makes them better and assembles the code object
    (Python/flowgraph.c and Python/assemble.c).

  Adaptations:
  - The code object is a TPyCode of the unit PyCodes. The caller frees the
    outermost one, which frees those inside of it.
  - Two equal constants of different code objects are not one object here. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, PyCodes;

{ compile(source, filename, mode, flags, dont_inherit=True, optimize).
  Optimize is 0, 1 (no assert statements, __debug__ is False) or 2 (no
  docstrings either); -1 is 0 }
function CompileCode(const Source, Filename, Mode: string;
  Flags: Integer = 0; Optimize: Integer = -1): TPyCode;
{ the same from the bytes of a source file, in the encoding that the file
  names }
function CompileBytes(const Source: RawByteString; const Filename: string;
  const Mode: string = 'exec'; Flags: Integer = 0; Optimize: Integer = -1):
  TPyCode;
{ the same from a tree that Code.CompileSource has checked: Flags are those
  of the future features }
function CompileTree(const Tree: TJsonValue; const Filename: string;
  Flags: Integer = 0; Optimize: Integer = -1): TPyCode;

implementation

uses
  Opcode, PyNodes, SymTables, FlowGraph, Code, AstOpt, SourceText;

const
  { more items than this are not all put on the stack }
  STACK_USE_GUIDELINE = 30;

  { the flags of MAKE_FUNCTION }
  MAKE_FUNCTION_DEFAULTS = 1;
  MAKE_FUNCTION_KWDEFAULTS = 2;
  MAKE_FUNCTION_ANNOTATIONS = 4;
  MAKE_FUNCTION_CLOSURE = 8;

  { the argument of FORMAT_VALUE }
  FVC_NONE = 0;
  FVC_STR = 1;
  FVC_REPR = 2;
  FVC_ASCII = 3;
  FVS_HAVE_SPEC = 4;

type
  { enum fblocktype }
  TFrameBlockType = (fbWhileLoop, fbForLoop, fbTryExcept, fbFinallyTry,
    fbFinallyEnd, fbWith, fbAsyncWith, fbHandlerCleanup, fbPopValue,
    fbExceptionHandler, fbExceptionGroupHandler,
    fbAsyncComprehensionGenerator, fbStopIteration);

  TScopeType = (stModule, stClass, stFunction, stAsyncFunction, stLambda,
    stComprehension, stTypeParams);

  { a block that "return", "break" and "continue" have to leave in order }
  TFrameBlock = record
    Kind: TFrameBlockType;
    Block: Integer;
    Loc: TSourceLocation;
    Exit_: Integer;
    { the "finally" part of a try statement }
    Stmts: TSyntaxNodes;
    { the name of an "except ... as name" }
    HasName: Boolean;
    Name: string;
  end;

  { struct compiler_unit: what is known while a block is compiled }
  TCompilerUnit = class
  public
    Ste: TSymbolBlock;
    ScopeType: TScopeType;
    { the class whose private names are mangled }
    Private_: string;
    Seq: TInstrSequence;
    Blocks: array of TFrameBlock;
    { depth of the inlined comprehensions }
    InInlinedComp: Integer;
    Meta: TUnitMeta;
    constructor Create;
    destructor Destroy; override;
  end;

  { inlined_comprehension_state }
  TInlinedState = record
    { the locals of the block around that are saved on the stack }
    PushedLocals: TStringArray;
    { symbols that mean something else in the block around }
    TempNames: TStringArray;
    TempValues: array of Integer;
    FastHidden: TStringArray;
    Cleanup, End_: Integer;
  end;

  { pattern_context }
  TPatternContext = record
    { the names that are bound when the pattern matches }
    Stores: TStringArray;
    { a pattern that always matches is allowed }
    AllowIrrefutable: Boolean;
    { labels that take 0, 1, 2.. values off the stack }
    FailPop: array of Integer;
    { how many values are above the names }
    OnTop: Integer;
  end;

  TComprehensionKind = (ckGenExp, ckListComp, ckSetComp, ckDictComp);

  { struct compiler }
  TCompiler = class
  private
    FTree: TSyntaxTree;
    FSymbols: TSymbolTable;
    { the constant texts with a period }
    FDotted: TNameDict;
    FFilename: string;
    FFlags, FOptimize: Integer;
    FInteractive: Boolean;
    { the units around the present one }
    FStack: array of TCompilerUnit;
    U: TCompilerUnit;

    { the writing of instructions }
    function NewLabel: Integer;
    procedure UseLabel(Lbl: Integer);
    procedure Op(const Loc: TSourceLocation; Code: Integer;
      Arg: Integer = 0);
    procedure NoteDotted(const C: TPyConst);
    function AddConst(const C: TPyConst): Integer;
    procedure LoadConst(const Loc: TSourceLocation; const C: TPyConst);
    procedure LoadNone(const Loc: TSourceLocation);
    procedure OpName(const Loc: TSourceLocation; Code: Integer;
      Names: TNameDict; const Name: string);
    procedure AddCompare(const Loc: TSourceLocation; Cmp: TNodeOp);
    procedure AddBinary(const Loc: TSourceLocation; BinOp: TNodeOp;
      InPlace: Boolean);
    procedure AddYield(const Loc: TSourceLocation);
    procedure AddYieldFrom(const Loc: TSourceLocation; Await: Boolean);
    procedure PopExceptAndReraise(const Loc: TSourceLocation);

    { the scopes }
    function IsTopLevelAwait: Boolean;
    procedure SetQualName;
    procedure EnterScope(const Name: string; ScopeType: TScopeType;
      Ste: TObject; LineNo: Integer);
    procedure ExitScope;
    function CodeFlags: Integer;
    function Assemble(AddNone: Boolean): TPyCode;

    { the blocks }
    procedure PushBlock(const Loc: TSourceLocation; Kind: TFrameBlockType;
      Block, Exit_: Integer);
    procedure PushFinally(const Loc: TSourceLocation; Block, Exit_: Integer;
      const Stmts: TSyntaxNodes);
    procedure PushHandler(const Loc: TSourceLocation; Block: Integer;
      Handler: TSyntaxNode);
    procedure PopBlock;
    procedure CallExitWithNones(const Loc: TSourceLocation);
    procedure Unwind(var Loc: TSourceLocation; const B: TFrameBlock;
      PreserveTos: Boolean);
    function UnwindStack(var Loc: TSourceLocation; PreserveTos,
      ToLoop: Boolean; out Loop: TFrameBlock): Boolean;

    { the functions }
    procedure Body(Loc: TSourceLocation; const Stmts: TSyntaxNodes);
    function RefType(const Name: string): Integer;
    procedure MakeClosure(const Loc: TSourceLocation; Co: TPyCode;
      MakeFlags: Integer);
    procedure ApplyDecorators(const Decos: TSyntaxNodes);
    function VisitKwOnlyDefaults(const Loc: TSourceLocation;
      Args: TSyntaxNode): Boolean;
    procedure VisitArgAnnotation(const Name: string; Ann: TSyntaxNode;
      var Count: Integer; const Loc: TSourceLocation);
    procedure VisitArgAnnotations(const Args: TSyntaxNodes;
      var Count: Integer; const Loc: TSourceLocation);
    function VisitAnnotations(const Loc: TSourceLocation; Args,
      Returns: TSyntaxNode): Boolean;
    function DefaultArguments(const Loc: TSourceLocation;
      Args: TSyntaxNode): Integer;
    procedure WrapInStopIterationHandler;
    procedure VisitTypeParams(const Params: TSyntaxNodes);
    procedure SetArgCounts(Args: TSyntaxNode);
    procedure FunctionBody(S: TSyntaxNode; IsAsync: Boolean; FuncFlags,
      FirstLineNo: Integer);
    procedure FunctionDef(S: TSyntaxNode; IsAsync: Boolean);
    procedure ClassBody(S: TSyntaxNode; FirstLineNo: Integer);
    procedure ClassDef(S: TSyntaxNode);
    procedure TypeAliasBody(S: TSyntaxNode);
    procedure TypeAlias(S: TSyntaxNode);
    procedure Lambda(E: TSyntaxNode);

    { the statements }
    procedure JumpIf(const Loc: TSourceLocation; E: TSyntaxNode;
      Next: Integer; Cond: Boolean);
    procedure IfStmt(S: TSyntaxNode);
    procedure ForStmt(S: TSyntaxNode);
    procedure AsyncForStmt(S: TSyntaxNode);
    procedure WhileStmt(S: TSyntaxNode);
    procedure ReturnStmt(S: TSyntaxNode);
    procedure BreakStmt(Loc: TSourceLocation);
    procedure ContinueStmt(Loc: TSourceLocation);
    procedure TryFinally(S: TSyntaxNode; Star: Boolean);
    procedure StoreNone(const Name: string);
    procedure TryExcept(S: TSyntaxNode);
    procedure TryStarExcept(S: TSyntaxNode);
    procedure ImportStmt(S: TSyntaxNode);
    procedure ImportAs(const Loc: TSourceLocation; const Name,
      AsName: string);
    procedure ImportFrom(S: TSyntaxNode);
    procedure AssertStmt(S: TSyntaxNode);
    procedure ExprStmt(const Loc: TSourceLocation; Value: TSyntaxNode);
    procedure VisitStmts(const A: TSyntaxNodes);
    procedure VisitStmt(S: TSyntaxNode);
    procedure WithExceptFinish(Cleanup: Integer);
    procedure AsyncWith(S: TSyntaxNode; Place: Integer);
    procedure WithStmt(S: TSyntaxNode; Place: Integer);
    procedure AugAssign(S: TSyntaxNode);
    procedure CheckAnnExpr(E: TSyntaxNode);
    procedure CheckAnnSubscr(E: TSyntaxNode);
    procedure AnnAssign(S: TSyntaxNode);

    { the expressions }
    procedure NameOp(const Loc: TSourceLocation; const Name: string;
      Ctx: TExprContext);
    procedure IfExp(E: TSyntaxNode);
    procedure BoolOp(E: TSyntaxNode);
    procedure StarUnpack(const Loc: TSourceLocation;
      const Elts: TSyntaxNodes; Pushed, Build, Add, Extend: Integer;
      Tuple: Boolean);
    procedure UnpackTargets(const Loc: TSourceLocation;
      const Elts: TSyntaxNodes; StarKind: TNodeKind);
    procedure ListOrTuple(E: TSyntaxNode);
    procedure SubDict(E: TSyntaxNode; First, Last: Integer);
    procedure Dict(E: TSyntaxNode);
    procedure Compare(E: TSyntaxNode);
    function IsImportOriginated(E: TSyntaxNode): Boolean;
    function CanOptimizeSuperCall(Attr: TSyntaxNode): Boolean;
    procedure LoadArgsForSuper(E: TSyntaxNode);
    function OptimizeMethodCall(E: TSyntaxNode): Boolean;
    procedure Call(E: TSyntaxNode);
    procedure JoinedStr(E: TSyntaxNode);
    procedure FormattedValue(E: TSyntaxNode);
    procedure SubKwArgs(const Loc: TSourceLocation;
      const Keywords: TSyntaxNodes; First, Last: Integer);
    procedure SimpleKwNames(const Loc: TSourceLocation;
      const Keywords: TSyntaxNodes);
    procedure CallHelper(const Loc: TSourceLocation; N: Integer;
      const Args, Keywords: TSyntaxNodes);
    procedure CompGenerator(const Loc: TSourceLocation; E: TSyntaxNode;
      Index, Depth: Integer; Kind: TComprehensionKind;
      IterOnStack: Boolean);
    function CompElement(E: TSyntaxNode; Depth: Integer;
      Kind: TComprehensionKind): TSourceLocation;
    procedure SyncCompGenerator(const Loc: TSourceLocation; E: TSyntaxNode;
      Index, Depth: Integer; Kind: TComprehensionKind;
      IterOnStack: Boolean);
    procedure AsyncCompGenerator(const Loc: TSourceLocation;
      E: TSyntaxNode; Index, Depth: Integer; Kind: TComprehensionKind;
      IterOnStack: Boolean);
    procedure PushInlined(const Loc: TSourceLocation; Entry: TSymbolBlock;
      out State: TInlinedState);
    procedure RestoreLocals(const Loc: TSourceLocation;
      const State: TInlinedState);
    procedure PopInlined(const Loc: TSourceLocation;
      const State: TInlinedState);
    procedure CompIter(Comp: TSyntaxNode);
    procedure Comprehension(E: TSyntaxNode; Kind: TComprehensionKind;
      const Name: string);
    procedure Attribute(E: TSyntaxNode);
    procedure Subscript(E: TSyntaxNode);
    function SliceParts(S: TSyntaxNode): Integer;
    procedure VisitExprs(const A: TSyntaxNodes);
    procedure VisitExpr(E: TSyntaxNode);

    { the patterns }
    procedure EnsureFailPop(var PC: TPatternContext; N: Integer);
    procedure JumpToFailPop(const Loc: TSourceLocation;
      var PC: TPatternContext; Code: Integer);
    procedure ResetFailPop(const Loc: TSourceLocation;
      var PC: TPatternContext);
    procedure Rotate(const Loc: TSourceLocation; Count: Integer);
    procedure StoreName(P: TSyntaxNode; var PC: TPatternContext);
    procedure SequenceUnpack(P: TSyntaxNode; var PC: TPatternContext);
    procedure SequenceSubscr(P: TSyntaxNode; Star: Integer;
      var PC: TPatternContext);
    procedure SubPattern(P: TSyntaxNode; var PC: TPatternContext);
    procedure PatternAs(P: TSyntaxNode; var PC: TPatternContext);
    procedure PatternClass(P: TSyntaxNode; var PC: TPatternContext);
    procedure PatternMapping(P: TSyntaxNode; var PC: TPatternContext);
    procedure PatternOr(P: TSyntaxNode; var PC: TPatternContext);
    procedure PatternSequence(P: TSyntaxNode; var PC: TPatternContext);
    procedure Pattern(P: TSyntaxNode; var PC: TPatternContext);
    procedure MatchStmt(S: TSyntaxNode);
  public
    constructor Create(const Tree: TJsonValue; const Filename: string;
      Flags, Optimize: Integer);
    destructor Destroy; override;
    { compiler_mod }
    function Module: TPyCode;
  end;

{ LOC(x) }
function LocOf(N: TSyntaxNode): TSourceLocation;
begin
  Result := FlowGraph.Location(N.LineNo, N.EndLineNo, N.ColOffset,
    N.EndColOffset);
end;

{ ---- TCompilerUnit ---- }

constructor TCompilerUnit.Create;
begin
  inherited Create;
  Seq := TInstrSequence.Create;
  Meta := TUnitMeta.Create;
end;

destructor TCompilerUnit.Destroy;
begin
  Seq.Free;
  Meta.Free;
  inherited Destroy;
end;

{ ---- TCompiler ---- }

constructor TCompiler.Create(const Tree: TJsonValue; const Filename: string;
  Flags, Optimize: Integer);
begin
  inherited Create;
  FFilename := Filename;
  FFlags := Flags;
  FOptimize := Optimize;
  FTree := TSyntaxTree.Create(Tree);
  FDotted := TNameDict.Create;
  FSymbols := TSymbolTable.Create(FTree,
    (Flags and Code.CO_FUTURE_ANNOTATIONS) <> 0);
end;

destructor TCompiler.Destroy;
var
  I: Integer;
begin
  { units are left only after an exception }
  U.Free;
  for I := 0 to High(FStack) do
    FStack[I].Free;
  FDotted.Free;
  FSymbols.Free;
  FTree.Free;
  inherited Destroy;
end;

{ ---- the writing of instructions ---- }

function TCompiler.NewLabel: Integer;
begin
  Result := U.Seq.NewLabel;
end;

procedure TCompiler.UseLabel(Lbl: Integer);
begin
  U.Seq.UseLabel(Lbl);
end;

procedure TCompiler.Op(const Loc: TSourceLocation; Code: Integer;
  Arg: Integer);
begin
  U.Seq.AddOp(Code, Arg, Loc);
end;

{ keeps the texts with a period, of all the units }
procedure TCompiler.NoteDotted(const C: TPyConst);
var
  I: Integer;
begin
  if (C.Kind = pcStr) and (Pos('.', C.Text) > 0) then
    FDotted.Include(C.Text);
  for I := 0 to High(C.Items) do
    NoteDotted(C.Items[I]);
end;

{ compiler_add_const: the number of a constant }
function TCompiler.AddConst(const C: TPyConst): Integer;
var
  Key: string;
begin
  NoteDotted(C);
  Key := PyCodes.ConstKey(C);
  Result := U.Meta.ConstKeys.Get(Key, -1);
  if Result < 0 then
  begin
    Result := U.Meta.ConstKeys.AddNumbered(Key);
    SetLength(U.Meta.Consts, Result + 1);
    U.Meta.Consts[Result] := C;
  end
  else if C.Kind = pcCode then
    { the same code is there already }
    C.Code.Free;
end;

procedure TCompiler.LoadConst(const Loc: TSourceLocation;
  const C: TPyConst);
begin
  Op(Loc, opLOAD_CONST, AddConst(C));
end;

procedure TCompiler.LoadNone(const Loc: TSourceLocation);
begin
  LoadConst(Loc, PyCodes.ConstNone);
end;

{ compiler_addop_name }
procedure TCompiler.OpName(const Loc: TSourceLocation; Code: Integer;
  Names: TNameDict; const Name: string);
var
  Arg: Integer;
begin
  Arg := Names.AddNumbered(SymTables.MaybeMangle(U.Private_, U.Ste, Name));
  case Code of
    opLOAD_ATTR:
      Arg := Arg shl 1;
    opLOAD_METHOD:
      begin
        Code := opLOAD_ATTR;
        Arg := (Arg shl 1) or 1;
      end;
    opLOAD_SUPER_ATTR:
      Arg := (Arg shl 2) or 2;
    opLOAD_SUPER_METHOD:
      begin
        Code := opLOAD_SUPER_ATTR;
        Arg := (Arg shl 2) or 3;
      end;
    opLOAD_ZERO_SUPER_ATTR:
      begin
        Code := opLOAD_SUPER_ATTR;
        Arg := Arg shl 2;
      end;
    opLOAD_ZERO_SUPER_METHOD:
      begin
        Code := opLOAD_SUPER_ATTR;
        Arg := (Arg shl 2) or 1;
      end;
  end;
  Op(Loc, Code, Arg);
end;

{ compiler_addcompare }
procedure TCompiler.AddCompare(const Loc: TSourceLocation; Cmp: TNodeOp);
const
  { the number of each comparison and the bits of its result: less 2,
    greater 4, equal 8 }
  LESS = 2;
  GREATER = 4;
  EQUAL = 8;
begin
  case Cmp of
    noLt:
      Op(Loc, opCOMPARE_OP, (0 shl 4) or LESS);
    noLtE:
      Op(Loc, opCOMPARE_OP, (1 shl 4) or LESS or EQUAL);
    noEq:
      Op(Loc, opCOMPARE_OP, (2 shl 4) or EQUAL);
    noNotEq:
      { also for what cannot be ordered: 1 }
      Op(Loc, opCOMPARE_OP, (3 shl 4) or 1 or LESS or GREATER);
    noGt:
      Op(Loc, opCOMPARE_OP, (4 shl 4) or GREATER);
    noGtE:
      Op(Loc, opCOMPARE_OP, (5 shl 4) or GREATER or EQUAL);
    noIs:
      Op(Loc, opIS_OP, 0);
    noIsNot:
      Op(Loc, opIS_OP, 1);
    noIn:
      Op(Loc, opCONTAINS_OP, 0);
    noNotIn:
      Op(Loc, opCONTAINS_OP, 1);
  end;
end;

procedure TCompiler.AddBinary(const Loc: TSourceLocation; BinOp: TNodeOp;
  InPlace: Boolean);
const
  NUMBERS: array[noAdd..noFloorDiv] of Integer = (NB_ADD, NB_SUBTRACT,
    NB_MULTIPLY, NB_MATRIX_MULTIPLY, NB_TRUE_DIVIDE, NB_REMAINDER, NB_POWER,
    NB_LSHIFT, NB_RSHIFT, NB_OR, NB_XOR, NB_AND, NB_FLOOR_DIVIDE);
var
  Arg: Integer;
begin
  Arg := NUMBERS[BinOp];
  if InPlace then
    { in the same order }
    Inc(Arg, NB_INPLACE_ADD);
  Op(Loc, opBINARY_OP, Arg);
end;

procedure TCompiler.AddYield(const Loc: TSourceLocation);
begin
  if U.Ste.Generator and U.Ste.Coroutine then
    Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_ASYNC_GEN_WRAP);
  Op(Loc, opYIELD_VALUE, 0);
  Op(Loc, opRESUME, 1);
end;

procedure TCompiler.AddYieldFrom(const Loc: TSourceLocation;
  Await: Boolean);
var
  Send, Fail, Exit_: Integer;
begin
  Send := NewLabel;
  Fail := NewLabel;
  Exit_ := NewLabel;
  UseLabel(Send);
  Op(Loc, opSEND, Exit_);
  { a virtual try block catches what throw() brings }
  Op(Loc, opSETUP_FINALLY, Fail);
  Op(Loc, opYIELD_VALUE, 0);
  Op(NO_LOCATION, opPOP_BLOCK);
  Op(Loc, opRESUME, 2 + Ord(Await));
  Op(Loc, opJUMP_NO_INTERRUPT, Send);
  UseLabel(Fail);
  Op(Loc, opCLEANUP_THROW);
  UseLabel(Exit_);
  Op(Loc, opEND_SEND);
end;

procedure TCompiler.PopExceptAndReraise(const Loc: TSourceLocation);
begin
  { stack: [exc_info, lasti, exc, exc] }
  Op(Loc, opCOPY, 3);
  Op(Loc, opPOP_EXCEPT);
  Op(Loc, opRERAISE, 1);
end;

{ ---- the scopes ---- }

function TCompiler.IsTopLevelAwait: Boolean;
begin
  Result := ((FFlags and Code.PyCF_ALLOW_TOP_LEVEL_AWAIT) <> 0) and
    (U.Ste.BlockType = btModule);
end;

{ dictbytype: the sorted names of a scope, numbered from Offset }
procedure FillByType(Dest, Symbols: TNameDict; Scope, Flag,
  Offset: Integer);
var
  Names: TStringArray;
  I, J, V: Integer;
  S: string;
begin
  Names := nil;
  for I := 0 to Symbols.Used - 1 do
  begin
    if Symbols.Gone(I) then
      Continue;
    V := Symbols.Values[I];
    if (((V shr SCOPE_OFFSET) and SCOPE_MASK) = Scope) or
      ((V and Flag) <> 0) then
    begin
      { bytes of UTF-8 have the order of the characters }
      S := Symbols.Names[I];
      SetLength(Names, Length(Names) + 1);
      J := High(Names);
      while (J > 0) and (CompareStr(Names[J - 1], S) > 0) do
      begin
        Names[J] := Names[J - 1];
        Dec(J);
      end;
      Names[J] := S;
    end;
  end;
  for I := 0 to High(Names) do
    Dest.Put(Names[I], Offset + I);
end;

{ compiler_set_qualname }
procedure TCompiler.SetQualName;
var
  Parent: TCompilerUnit;
  Scope: Integer;
  ForceGlobal: Boolean;
  Base: string;
begin
  Base := '';
  if Length(FStack) > 1 then
  begin
    Parent := FStack[High(FStack)];
    if Parent.ScopeType = stTypeParams then
    begin
      { the scope of the type parameters does not count }
      if Length(FStack) = 2 then
      begin
        U.Meta.QualName := U.Meta.Name;
        Exit;
      end;
      Parent := FStack[High(FStack) - 1];
    end;
    ForceGlobal := False;
    if U.ScopeType in [stFunction, stAsyncFunction, stClass] then
    begin
      Scope := Parent.Ste.GetScope(SymTables.Mangle(Parent.Private_,
        U.Meta.Name));
      ForceGlobal := Scope = SCOPE_GLOBAL_EXPLICIT;
    end;
    if not ForceGlobal then
    begin
      Base := Parent.Meta.QualName;
      if Parent.ScopeType in [stFunction, stAsyncFunction, stLambda] then
        Base := Base + '.<locals>';
      Base := Base + '.';
    end;
  end;
  U.Meta.QualName := Base + U.Meta.Name;
end;

procedure TCompiler.EnterScope(const Name: string; ScopeType: TScopeType;
  Ste: TObject; LineNo: Integer);
var
  New: TCompilerUnit;
  I: Integer;
begin
  New := TCompilerUnit.Create;
  New.ScopeType := ScopeType;
  New.Ste := Ste as TSymbolBlock;
  New.Meta.Name := Name;
  for I := 0 to High(New.Ste.VarNames) do
    New.Meta.VarNames.AddNumbered(New.Ste.VarNames[I]);
  FillByType(New.Meta.CellVars, New.Ste.Symbols, SCOPE_CELL, DEF_COMP_CELL,
    0);
  if New.Ste.NeedsClassClosure then
    New.Meta.CellVars.AddNumbered('__class__');
  if New.Ste.NeedsClassDict then
    New.Meta.CellVars.AddNumbered('__classdict__');
  FillByType(New.Meta.FreeVars, New.Ste.Symbols, SCOPE_FREE, DEF_FREE_CLASS,
    New.Meta.CellVars.Count);
  New.Meta.FirstLineNo := LineNo;
  if U <> nil then
  begin
    { the unit around waits on the stack }
    SetLength(FStack, Length(FStack) + 1);
    FStack[High(FStack)] := U;
    New.Private_ := U.Private_;
  end;
  U := New;
  if ScopeType = stModule then
    { a module starts at line 0 }
    LineNo := 0
  else
    SetQualName;
  Op(FlowGraph.Location(LineNo, U.Meta.FirstLineNo, 0, 0), opRESUME, 0);
end;

procedure TCompiler.ExitScope;
begin
  FreeAndNil(U);
  if Length(FStack) > 0 then
  begin
    U := FStack[High(FStack)];
    SetLength(FStack, Length(FStack) - 1);
  end;
end;

{ compute_code_flags }
function TCompiler.CodeFlags: Integer;
var
  Ste: TSymbolBlock;
begin
  Ste := U.Ste;
  Result := 0;
  if Ste.IsFunctionLike then
  begin
    Result := PyCodes.CO_NEWLOCALS or PyCodes.CO_OPTIMIZED;
    if Ste.Nested then
      Result := Result or PyCodes.CO_NESTED;
    if Ste.Generator and Ste.Coroutine then
      Result := Result or PyCodes.CO_ASYNC_GENERATOR
    else if Ste.Generator then
      Result := Result or PyCodes.CO_GENERATOR
    else if Ste.Coroutine then
      Result := Result or PyCodes.CO_COROUTINE;
    if Ste.VarArgs then
      Result := Result or PyCodes.CO_VARARGS;
    if Ste.VarKeywords then
      Result := Result or PyCodes.CO_VARKEYWORDS;
  end;
  { the future features go on into the code }
  Result := Result or (FFlags and Code.PyCF_MASK);
  if IsTopLevelAwait and Ste.Coroutine and (not Ste.Generator) then
    Result := Result or PyCodes.CO_COROUTINE;
end;

{ optimize_and_assemble, and the end of the scope }
function TCompiler.Assemble(AddNone: Boolean): TPyCode;
var
  Flags: Integer;
begin
  Flags := CodeFlags;
  { add_return_at_end }
  if AddNone then
    LoadNone(NO_LOCATION);
  Op(NO_LOCATION, opRETURN_VALUE);
  Result := FlowGraph.AssembleUnit(U.Seq, U.Meta, Flags,
    Length(U.Ste.VarNames), FFilename);
  ExitScope;
end;

{ ---- the blocks ---- }

procedure TCompiler.PushBlock(const Loc: TSourceLocation;
  Kind: TFrameBlockType; Block, Exit_: Integer);
var
  N: Integer;
begin
  N := Length(U.Blocks);
  SetLength(U.Blocks, N + 1);
  U.Blocks[N].Kind := Kind;
  U.Blocks[N].Loc := Loc;
  U.Blocks[N].Block := Block;
  U.Blocks[N].Exit_ := Exit_;
  U.Blocks[N].HasName := False;
  U.Blocks[N].Name := '';
  U.Blocks[N].Stmts := nil;
end;

procedure TCompiler.PushFinally(const Loc: TSourceLocation; Block,
  Exit_: Integer; const Stmts: TSyntaxNodes);
begin
  PushBlock(Loc, fbFinallyTry, Block, Exit_);
  U.Blocks[High(U.Blocks)].Stmts := Stmts;
end;

procedure TCompiler.PushHandler(const Loc: TSourceLocation; Block: Integer;
  Handler: TSyntaxNode);
begin
  PushBlock(Loc, fbHandlerCleanup, Block, NO_LABEL);
  U.Blocks[High(U.Blocks)].HasName := Handler.HasIdent;
  U.Blocks[High(U.Blocks)].Name := Handler.Ident;
end;

procedure TCompiler.PopBlock;
begin
  SetLength(U.Blocks, Length(U.Blocks) - 1);
end;

{ __exit__(None, None, None) }
procedure TCompiler.CallExitWithNones(const Loc: TSourceLocation);
begin
  LoadNone(Loc);
  LoadNone(Loc);
  LoadNone(Loc);
  Op(Loc, opCALL, 2);
end;

{ compiler_unwind_fblock: the instructions that leave a block. With
  PreserveTos the value on top of the stack is kept }
procedure TCompiler.Unwind(var Loc: TSourceLocation; const B: TFrameBlock;
  PreserveTos: Boolean);

  procedure Swap;
  begin
    if PreserveTos then
      Op(Loc, opSWAP, 2);
  end;

begin
  case B.Kind of
    fbForLoop:
      begin
        { the iterator goes }
        Swap;
        Op(Loc, opPOP_TOP);
      end;
    fbTryExcept:
      Op(Loc, opPOP_BLOCK);
    fbFinallyTry:
      begin
        Op(Loc, opPOP_BLOCK);
        if PreserveTos then
          PushBlock(Loc, fbPopValue, NO_LABEL, NO_LABEL);
        { the "finally" part is compiled once more here }
        VisitStmts(B.Stmts);
        if PreserveTos then
          PopBlock;
        { what follows comes from no line of its own }
        Loc := NO_LOCATION;
      end;
    fbFinallyEnd:
      begin
        Swap;
        Op(Loc, opPOP_TOP);
        Swap;
        Op(Loc, opPOP_BLOCK);
        Op(Loc, opPOP_EXCEPT);
      end;
    fbWith, fbAsyncWith:
      begin
        Loc := B.Loc;
        Op(Loc, opPOP_BLOCK);
        Swap;
        CallExitWithNones(Loc);
        if B.Kind = fbAsyncWith then
        begin
          Op(Loc, opGET_AWAITABLE, 2);
          LoadNone(Loc);
          AddYieldFrom(Loc, True);
        end;
        Op(Loc, opPOP_TOP);
        Loc := NO_LOCATION;
      end;
    fbHandlerCleanup:
      begin
        if B.HasName then
          Op(Loc, opPOP_BLOCK);
        Swap;
        Op(Loc, opPOP_BLOCK);
        Op(Loc, opPOP_EXCEPT);
        if B.HasName then
        begin
          { name = None; del name }
          LoadNone(Loc);
          NameOp(Loc, B.Name, ecStore);
          NameOp(Loc, B.Name, ecDel);
        end;
      end;
    fbPopValue:
      begin
        Swap;
        Op(Loc, opPOP_TOP);
      end;
  end;
end;

{ compiler_unwind_fblock_stack: leave all blocks, or with ToLoop those
  inside of the innermost loop, which is then given in Loop }
function TCompiler.UnwindStack(var Loc: TSourceLocation; PreserveTos,
  ToLoop: Boolean; out Loop: TFrameBlock): Boolean;
var
  Top: TFrameBlock;
begin
  Result := False;
  Loop := Default(TFrameBlock);
  if Length(U.Blocks) = 0 then
    Exit;
  Top := U.Blocks[High(U.Blocks)];
  if ToLoop and (Top.Kind in [fbWhileLoop, fbForLoop]) then
  begin
    Loop := Top;
    Exit(True);
  end;
  { the code that leaves a block is not inside of it }
  PopBlock;
  Unwind(Loc, Top, PreserveTos);
  Result := UnwindStack(Loc, PreserveTos, ToLoop, Loop);
  SetLength(U.Blocks, Length(U.Blocks) + 1);
  U.Blocks[High(U.Blocks)] := Top;
end;

{ ---- modules ---- }

{ find_ann: whether there are annotations of variables }
function FindAnn(const Stmts: TSyntaxNodes): Boolean;
var
  I, J: Integer;
  S: TSyntaxNode;
begin
  Result := False;
  for I := 0 to High(Stmts) do
  begin
    S := Stmts[I];
    case S.Kind of
      nkAnnAssign:
        Result := True;
      nkFor, nkAsyncFor, nkWhile, nkIf:
        Result := FindAnn(S.Body) or FindAnn(S.OrElse);
      nkWith, nkAsyncWith:
        Result := FindAnn(S.Body);
      nkTry, nkTryStar:
        begin
          for J := 0 to High(S.Handlers) do
            if FindAnn(S.Handlers[J].Body) then
              Exit(True);
          Result := FindAnn(S.Body) or FindAnn(S.FinalBody) or
            FindAnn(S.OrElse);
        end;
      nkMatch:
        for J := 0 to High(S.Cases) do
          if FindAnn(S.Cases[J].Body) then
            Exit(True);
    end;
    if Result then
      Exit;
  end;
end;

{ compiler_body: the statements of a module or a class }
procedure TCompiler.Body(Loc: TSourceLocation; const Stmts: TSyntaxNodes);
var
  I, First: Integer;
  Doc: string;
begin
  if (U.ScopeType = stModule) and (Length(Stmts) > 0) then
    Loc := LocOf(Stmts[0]);
  if FindAnn(Stmts) then
    Op(Loc, opSETUP_ANNOTATIONS);
  if Length(Stmts) = 0 then
    Exit;
  First := 0;
  if (FOptimize < 2) and PyNodes.HasDocString(Stmts, Doc) then
  begin
    First := 1;
    VisitExpr(Stmts[0].Value);
    NameOp(NO_LOCATION, '__doc__', ecStore);
  end;
  for I := First to High(Stmts) do
    VisitStmt(Stmts[I]);
end;

{ compiler_codegen and compiler_mod }
function TCompiler.Module: TPyCode;
var
  Root: TSyntaxNode;
  Loc: TSourceLocation;
begin
  Root := FTree.Root;
  EnterScope('<module>', stModule, Root.Block, 1);
  Loc := FlowGraph.Location(1, 1, 0, 0);
  case Root.Kind of
    nkInteractive:
      begin
        if FindAnn(Root.Body) then
          Op(Loc, opSETUP_ANNOTATIONS);
        FInteractive := True;
        VisitStmts(Root.Body);
      end;
    nkExpression:
      VisitExpr(Root.BodyExpr);
  else
    Body(Loc, Root.Body);
  end;
  Result := Assemble(Root.Kind <> nkExpression);
end;

{ ---- functions ---- }

{ get_ref_type }
function TCompiler.RefType(const Name: string): Integer;
begin
  if (U.ScopeType = stClass) and ((Name = '__class__') or
    (Name = '__classdict__')) then
    Exit(SCOPE_CELL);
  Result := U.Ste.GetScope(Name);
end;

{ compiler_make_closure }
procedure TCompiler.MakeClosure(const Loc: TSourceLocation; Co: TPyCode;
  MakeFlags: Integer);
var
  Names: TStringArray;
  I, Arg: Integer;
begin
  Names := Co.FreeVars;
  for I := 0 to High(Names) do
  begin
    if RefType(Names[I]) = SCOPE_CELL then
      Arg := U.Meta.CellVars.Get(Names[I], -1)
    else
      Arg := U.Meta.FreeVars.Get(Names[I], -1);
    Op(Loc, opLOAD_CLOSURE, Arg);
  end;
  if Length(Names) > 0 then
  begin
    MakeFlags := MakeFlags or MAKE_FUNCTION_CLOSURE;
    Op(Loc, opBUILD_TUPLE, Length(Names));
  end;
  LoadConst(Loc, PyCodes.ConstCode(Co));
  Op(Loc, opMAKE_FUNCTION, MakeFlags);
end;

procedure TCompiler.ApplyDecorators(const Decos: TSyntaxNodes);
var
  I: Integer;
begin
  for I := High(Decos) downto 0 do
    Op(LocOf(Decos[I]), opCALL, 0);
end;

{ compiler_visit_kwonlydefaults: a dict of the defaults, if there are any }
function TCompiler.VisitKwOnlyDefaults(const Loc: TSourceLocation;
  Args: TSyntaxNode): Boolean;
var
  Keys: TStringArray;
  I: Integer;
begin
  Keys := nil;
  for I := 0 to High(Args.KwOnlyArgs) do
    if Args.KwDefaults[I] <> nil then
    begin
      SetLength(Keys, Length(Keys) + 1);
      Keys[High(Keys)] := SymTables.MaybeMangle(U.Private_, U.Ste,
        Args.KwOnlyArgs[I].Ident);
      VisitExpr(Args.KwDefaults[I]);
    end;
  Result := Keys <> nil;
  if Result then
  begin
    LoadConst(Loc, PyCodes.ConstStrTuple(Keys));
    Op(Loc, opBUILD_CONST_KEY_MAP, Length(Keys));
  end;
end;

{ compiler_visit_argannotation }
procedure TCompiler.VisitArgAnnotation(const Name: string;
  Ann: TSyntaxNode; var Count: Integer; const Loc: TSourceLocation);
begin
  if Ann = nil then
    Exit;
  LoadConst(Loc, PyCodes.ConstStr(SymTables.MaybeMangle(U.Private_, U.Ste,
    Name)));
  if (FFlags and Code.CO_FUTURE_ANNOTATIONS) <> 0 then
    { compiler_visit_annexpr: the text of it }
    LoadConst(LocOf(Ann), PyCodes.ConstStr(PyNodes.ExprAsText(Ann)))
  else if Ann.Kind = nkStarred then
  begin
    { *args: *Ts }
    VisitExpr(Ann.Value);
    Op(Loc, opUNPACK_SEQUENCE, 1);
  end
  else
    VisitExpr(Ann);
  Inc(Count, 2);
end;

procedure TCompiler.VisitArgAnnotations(const Args: TSyntaxNodes;
  var Count: Integer; const Loc: TSourceLocation);
var
  I: Integer;
begin
  for I := 0 to High(Args) do
    VisitArgAnnotation(Args[I].Ident, Args[I].Annotation, Count, Loc);
end;

function TCompiler.VisitAnnotations(const Loc: TSourceLocation; Args,
  Returns: TSyntaxNode): Boolean;
var
  Count: Integer;
begin
  Count := 0;
  VisitArgAnnotations(Args.ArgList, Count, Loc);
  VisitArgAnnotations(Args.PosOnlyArgs, Count, Loc);
  if Args.VarArg <> nil then
    VisitArgAnnotation(Args.VarArg.Ident, Args.VarArg.Annotation, Count,
      Loc);
  VisitArgAnnotations(Args.KwOnlyArgs, Count, Loc);
  if Args.KwArg <> nil then
    VisitArgAnnotation(Args.KwArg.Ident, Args.KwArg.Annotation, Count, Loc);
  VisitArgAnnotation('return', Returns, Count, Loc);
  Result := Count > 0;
  if Result then
    Op(Loc, opBUILD_TUPLE, Count);
end;

{ compiler_default_arguments }
function TCompiler.DefaultArguments(const Loc: TSourceLocation;
  Args: TSyntaxNode): Integer;
begin
  Result := 0;
  if Length(Args.Defaults) > 0 then
  begin
    VisitExprs(Args.Defaults);
    Op(Loc, opBUILD_TUPLE, Length(Args.Defaults));
    Result := MAKE_FUNCTION_DEFAULTS;
  end;
  if VisitKwOnlyDefaults(Loc, Args) then
    Result := Result or MAKE_FUNCTION_KWDEFAULTS;
end;

{ a StopIteration that leaves a generator becomes a RuntimeError }
procedure TCompiler.WrapInStopIterationHandler;
var
  Handler: Integer;
begin
  Handler := NewLabel;
  { at the very start }
  U.Seq.Insert(0, opSETUP_CLEANUP, Handler, NO_LOCATION);
  LoadNone(NO_LOCATION);
  Op(NO_LOCATION, opRETURN_VALUE);
  UseLabel(Handler);
  Op(NO_LOCATION, opCALL_INTRINSIC_1, INTRINSIC_STOPITERATION_ERROR);
  Op(NO_LOCATION, opRERAISE, 1);
end;

{ compiler_type_params }
procedure TCompiler.VisitTypeParams(const Params: TSyntaxNodes);
var
  I, Intrinsic: Integer;
  P: TSyntaxNode;
  Loc: TSourceLocation;
  Co: TPyCode;
begin
  for I := 0 to High(Params) do
  begin
    P := Params[I];
    Loc := LocOf(P);
    LoadConst(Loc, PyCodes.ConstStr(P.Ident));
    case P.Kind of
      nkTypeVar:
        if P.Bound <> nil then
        begin
          { the bound is worked out only when it is asked for }
          EnterScope(P.Ident, stTypeParams, P.Block, P.Bound.LineNo);
          VisitExpr(P.Bound);
          Op(Loc, opRETURN_VALUE);
          Co := Assemble(True);
          MakeClosure(Loc, Co, 0);
          Intrinsic := INTRINSIC_TYPEVAR_WITH_BOUND;
          if P.Bound.Kind = nkTuple then
            Intrinsic := INTRINSIC_TYPEVAR_WITH_CONSTRAINTS;
          Op(Loc, opCALL_INTRINSIC_2, Intrinsic);
        end
        else
          Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_TYPEVAR);
      nkTypeVarTuple:
        Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_TYPEVARTUPLE);
      nkParamSpec:
        Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_PARAMSPEC);
    end;
    Op(Loc, opCOPY, 1);
    NameOp(Loc, P.Ident, ecStore);
  end;
  Op(LocOf(Params[0]), opBUILD_TUPLE, Length(Params));
end;

procedure TCompiler.SetArgCounts(Args: TSyntaxNode);
begin
  U.Meta.ArgCount := Length(Args.ArgList);
  U.Meta.PosOnlyArgCount := Length(Args.PosOnlyArgs);
  U.Meta.KwOnlyArgCount := Length(Args.KwOnlyArgs);
end;

procedure TCompiler.FunctionBody(S: TSyntaxNode; IsAsync: Boolean;
  FuncFlags, FirstLineNo: Integer);
var
  ScopeType: TScopeType;
  Doc: string;
  HasDoc, Handler: Boolean;
  Start, I: Integer;
  Co: TPyCode;
begin
  ScopeType := stFunction;
  if IsAsync then
    ScopeType := stAsyncFunction;
  EnterScope(S.Ident, ScopeType, S.Block, FirstLineNo);
  { the first constant is the docstring or None }
  Doc := '';
  HasDoc := (FOptimize < 2) and PyNodes.HasDocString(S.Body, Doc);
  if HasDoc then
    AddConst(PyCodes.ConstStr(Doc))
  else
    AddConst(PyCodes.ConstNone);
  SetArgCounts(S.Args);
  Start := NewLabel;
  UseLabel(Start);
  Handler := U.Ste.Coroutine or U.Ste.Generator;
  if Handler then
    PushBlock(NO_LOCATION, fbStopIteration, Start, NO_LABEL);
  for I := Ord(HasDoc) to High(S.Body) do
    VisitStmt(S.Body[I]);
  if Handler then
  begin
    WrapInStopIterationHandler;
    PopBlock;
  end;
  Co := Assemble(True);
  MakeClosure(LocOf(S), Co, FuncFlags);
end;

procedure TCompiler.FunctionDef(S: TSyntaxNode; IsAsync: Boolean);
var
  Loc: TSourceLocation;
  FirstLineNo, FuncFlags, TypeArgs: Integer;
  Generic: Boolean;
  Co: TPyCode;
begin
  VisitExprs(S.DecoratorList);
  FirstLineNo := S.LineNo;
  if Length(S.DecoratorList) > 0 then
    FirstLineNo := S.DecoratorList[0].LineNo;
  Loc := LocOf(S);
  Generic := Length(S.TypeParams) > 0;
  if Generic then
    Op(Loc, opPUSH_NULL);
  FuncFlags := DefaultArguments(Loc, S.Args);
  TypeArgs := 0;
  if Generic then
  begin
    { a function around makes the type parameters. The defaults, which are
      worked out before, are its arguments }
    TypeArgs := Ord((FuncFlags and MAKE_FUNCTION_DEFAULTS) <> 0) +
      Ord((FuncFlags and MAKE_FUNCTION_KWDEFAULTS) <> 0);
    if TypeArgs = 2 then
      Op(Loc, opSWAP, 2);
    EnterScope('<generic parameters of ' + S.Ident + '>', stTypeParams,
      S.TypeParamsBlock, FirstLineNo);
    VisitTypeParams(S.TypeParams);
    if TypeArgs > 0 then
      Op(Loc, opLOAD_FAST, 0);
    if TypeArgs = 2 then
      Op(Loc, opLOAD_FAST, 1);
  end;
  if VisitAnnotations(Loc, S.Args, S.Returns) then
    FuncFlags := FuncFlags or MAKE_FUNCTION_ANNOTATIONS;
  FunctionBody(S, IsAsync, FuncFlags, FirstLineNo);
  if Generic then
  begin
    Op(Loc, opSWAP, 2);
    Op(Loc, opCALL_INTRINSIC_2, INTRINSIC_SET_FUNCTION_TYPE_PARAMS);
    U.Meta.ArgCount := TypeArgs;
    Co := Assemble(False);
    MakeClosure(Loc, Co, 0);
    if TypeArgs > 0 then
      Op(Loc, opSWAP, TypeArgs + 1);
    Op(Loc, opCALL, TypeArgs);
  end;
  ApplyDecorators(S.DecoratorList);
  NameOp(Loc, S.Ident, ecStore);
end;

{ ---- classes ---- }

procedure TCompiler.ClassBody(S: TSyntaxNode; FirstLineNo: Integer);
var
  Loc: TSourceLocation;
  Co: TPyCode;
begin
  EnterScope(S.Ident, stClass, S.Block, FirstLineNo);
  Loc := FlowGraph.Location(FirstLineNo, FirstLineNo, 0, 0);
  { the name is used for private names }
  U.Private_ := S.Ident;
  { __module__ = __name__ }
  NameOp(Loc, '__name__', ecLoad);
  NameOp(Loc, '__module__', ecStore);
  { the name itself becomes a constant, unless there is an equal one }
  U.Meta.QualNameShared := not FDotted.Has(U.Meta.QualName);
  LoadConst(Loc, PyCodes.ConstStr(U.Meta.QualName));
  NameOp(Loc, '__qualname__', ecStore);
  if Length(S.TypeParams) > 0 then
  begin
    { compiler_set_type_params_in_class }
    NameOp(Loc, '.type_params', ecLoad);
    NameOp(Loc, '__type_params__', ecStore);
  end;
  if U.Ste.NeedsClassDict then
  begin
    Op(Loc, opLOAD_LOCALS);
    Op(Loc, opSTORE_DEREF, U.Meta.CellVars.AddNumbered('__classdict__'));
  end;
  Body(Loc, S.Body);
  if U.Ste.NeedsClassDict then
  begin
    Op(NO_LOCATION, opLOAD_CLOSURE,
      U.Meta.CellVars.Get('__classdict__', -1));
    NameOp(NO_LOCATION, '__classdictcell__', ecStore);
  end;
  if U.Ste.NeedsClassClosure then
  begin
    { the cell of __class__ is given back }
    Op(NO_LOCATION, opLOAD_CLOSURE, U.Meta.CellVars.Get('__class__', -1));
    Op(NO_LOCATION, opCOPY, 1);
    NameOp(NO_LOCATION, '__classcell__', ecStore);
  end
  else
    LoadNone(NO_LOCATION);
  Op(NO_LOCATION, opRETURN_VALUE);
  Co := Assemble(True);
  { __build_class__(func, name, ...) }
  Loc := LocOf(S);
  Op(Loc, opPUSH_NULL);
  Op(Loc, opLOAD_BUILD_CLASS);
  MakeClosure(Loc, Co, 0);
  LoadConst(Loc, PyCodes.ConstStr(S.Ident));
end;

procedure TCompiler.ClassDef(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  FirstLineNo: Integer;
  Generic: Boolean;
  Bases: TSyntaxNodes;
  Base: TSyntaxNode;
  Co: TPyCode;
begin
  VisitExprs(S.DecoratorList);
  FirstLineNo := S.LineNo;
  if Length(S.DecoratorList) > 0 then
    FirstLineNo := S.DecoratorList[0].LineNo;
  Loc := LocOf(S);
  Generic := Length(S.TypeParams) > 0;
  if Generic then
  begin
    Op(Loc, opPUSH_NULL);
    EnterScope('<generic parameters of ' + S.Ident + '>', stTypeParams,
      S.TypeParamsBlock, FirstLineNo);
    U.Private_ := S.Ident;
    VisitTypeParams(S.TypeParams);
    NameOp(Loc, '.type_params', ecStore);
  end;
  ClassBody(S, FirstLineNo);
  if Generic then
  begin
    { Generic[...] is one more base }
    NameOp(Loc, '.type_params', ecLoad);
    Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_SUBSCRIPT_GENERIC);
    NameOp(Loc, '.generic_base', ecStore);
    Base := FTree.NewNode(nkName);
    Base.Ident := '.generic_base';
    Base.HasIdent := True;
    Base.Ctx := ecLoad;
    Base.LineNo := S.LineNo;
    Base.ColOffset := S.ColOffset;
    Base.EndLineNo := S.EndLineNo;
    Base.EndColOffset := S.EndColOffset;
    Bases := Copy(S.Bases);
    SetLength(Bases, Length(Bases) + 1);
    Bases[High(Bases)] := Base;
    CallHelper(Loc, 2, Bases, S.Keywords);
    Co := Assemble(False);
    MakeClosure(Loc, Co, 0);
    Op(Loc, opCALL, 0);
  end
  else
    CallHelper(Loc, 2, S.Bases, S.Keywords);
  ApplyDecorators(S.DecoratorList);
  NameOp(Loc, S.Ident, ecStore);
end;

{ ---- "type X = ..." ---- }

procedure TCompiler.TypeAliasBody(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Co: TPyCode;
begin
  Loc := LocOf(S);
  EnterScope(S.Target.Ident, stFunction, S.Block, S.LineNo);
  { no docstring }
  AddConst(PyCodes.ConstNone);
  VisitExpr(S.Value);
  Op(Loc, opRETURN_VALUE);
  Co := Assemble(False);
  MakeClosure(Loc, Co, 0);
  Op(Loc, opBUILD_TUPLE, 3);
  Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_TYPEALIAS);
end;

procedure TCompiler.TypeAlias(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Name: string;
  Generic: Boolean;
  Co: TPyCode;
begin
  Loc := LocOf(S);
  Generic := Length(S.TypeParams) > 0;
  Name := S.Target.Ident;
  if Generic then
  begin
    Op(Loc, opPUSH_NULL);
    EnterScope('<generic parameters of ' + Name + '>', stTypeParams,
      S.TypeParamsBlock, S.LineNo);
    LoadConst(Loc, PyCodes.ConstStr(Name));
    VisitTypeParams(S.TypeParams);
  end
  else
  begin
    LoadConst(Loc, PyCodes.ConstStr(Name));
    LoadNone(Loc);
  end;
  TypeAliasBody(S);
  if Generic then
  begin
    Co := Assemble(False);
    MakeClosure(Loc, Co, 0);
    Op(Loc, opCALL, 0);
  end;
  NameOp(Loc, Name, ecStore);
end;

{ ---- conditions ---- }

{ compiler_jump_if: a jump to Next if E is as Cond says }
procedure TCompiler.JumpIf(const Loc: TSourceLocation; E: TSyntaxNode;
  Next: Integer; Cond: Boolean);
const
  JUMPS: array[Boolean] of Integer = (opPOP_JUMP_IF_FALSE,
    opPOP_JUMP_IF_TRUE);
var
  I, N, Next2, End_, Cleanup: Integer;
  Cond2: Boolean;
begin
  case E.Kind of
    nkUnaryOp:
      if E.Op = noNot then
      begin
        JumpIf(Loc, E.Operand, Next, not Cond);
        Exit;
      end;
    nkBoolOp:
      begin
        N := High(E.Values);
        Cond2 := E.Op = noOr;
        Next2 := Next;
        if Cond2 <> Cond then
          Next2 := NewLabel;
        for I := 0 to N - 1 do
          JumpIf(Loc, E.Values[I], Next2, Cond2);
        JumpIf(Loc, E.Values[N], Next, Cond);
        if Next2 <> Next then
          UseLabel(Next2);
        Exit;
      end;
    nkIfExp:
      begin
        End_ := NewLabel;
        Next2 := NewLabel;
        JumpIf(Loc, E.Test, Next2, False);
        JumpIf(Loc, E.BodyExpr, Next, Cond);
        Op(NO_LOCATION, opJUMP, End_);
        UseLabel(Next2);
        JumpIf(Loc, E.OrElseExpr, Next, Cond);
        UseLabel(End_);
        Exit;
      end;
    nkCompare:
      begin
        N := High(E.Ops);
        if N > 0 then
        begin
          { a < b < c: b is used twice }
          Cleanup := NewLabel;
          VisitExpr(E.Left);
          for I := 0 to N - 1 do
          begin
            VisitExpr(E.Comparators[I]);
            Op(LocOf(E), opSWAP, 2);
            Op(LocOf(E), opCOPY, 2);
            AddCompare(LocOf(E), E.Ops[I]);
            Op(LocOf(E), opPOP_JUMP_IF_FALSE, Cleanup);
          end;
          VisitExpr(E.Comparators[N]);
          AddCompare(LocOf(E), E.Ops[N]);
          Op(LocOf(E), JUMPS[Cond], Next);
          End_ := NewLabel;
          Op(NO_LOCATION, opJUMP, End_);
          UseLabel(Cleanup);
          Op(LocOf(E), opPOP_TOP);
          if not Cond then
            Op(NO_LOCATION, opJUMP, Next);
          UseLabel(End_);
          Exit;
        end;
      end;
  end;
  { the general case }
  VisitExpr(E);
  Op(LocOf(E), JUMPS[Cond], Next);
end;

procedure TCompiler.IfExp(E: TSyntaxNode);
var
  End_, Next: Integer;
begin
  End_ := NewLabel;
  Next := NewLabel;
  JumpIf(LocOf(E), E.Test, Next, False);
  VisitExpr(E.BodyExpr);
  Op(NO_LOCATION, opJUMP, End_);
  UseLabel(Next);
  VisitExpr(E.OrElseExpr);
  UseLabel(End_);
end;

procedure TCompiler.Lambda(E: TSyntaxNode);
var
  Loc: TSourceLocation;
  FuncFlags: Integer;
  Co: TPyCode;
begin
  Loc := LocOf(E);
  FuncFlags := DefaultArguments(Loc, E.Args);
  EnterScope('<lambda>', stLambda, E.Block, E.LineNo);
  { no docstring }
  AddConst(PyCodes.ConstNone);
  SetArgCounts(E.Args);
  VisitExpr(E.BodyExpr);
  if U.Ste.Generator then
    Co := Assemble(False)
  else
  begin
    Op(LocOf(E.BodyExpr), opRETURN_VALUE);
    Co := Assemble(True);
  end;
  MakeClosure(Loc, Co, FuncFlags);
end;

{ ---- loops ---- }

procedure TCompiler.IfStmt(S: TSyntaxNode);
var
  Next, End_: Integer;
begin
  End_ := NewLabel;
  Next := End_;
  if Length(S.OrElse) > 0 then
    Next := NewLabel;
  JumpIf(LocOf(S), S.Test, Next, False);
  VisitStmts(S.Body);
  if Length(S.OrElse) > 0 then
  begin
    Op(NO_LOCATION, opJUMP, End_);
    UseLabel(Next);
    VisitStmts(S.OrElse);
  end;
  UseLabel(End_);
end;

procedure TCompiler.ForStmt(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Start, Cleanup, End_: Integer;
begin
  Start := NewLabel;
  Cleanup := NewLabel;
  End_ := NewLabel;
  PushBlock(LocOf(S), fbForLoop, Start, End_);
  VisitExpr(S.Iter);
  Loc := LocOf(S.Iter);
  Op(Loc, opGET_ITER);
  UseLabel(Start);
  Op(Loc, opFOR_ITER, Cleanup);
  { a line for each turn of the loop }
  Op(LocOf(S.Target), opNOP);
  VisitExpr(S.Target);
  VisitStmts(S.Body);
  Op(NO_LOCATION, opJUMP, Start);
  UseLabel(Cleanup);
  Op(NO_LOCATION, opEND_FOR);
  PopBlock;
  VisitStmts(S.OrElse);
  UseLabel(End_);
end;

procedure TCompiler.AsyncForStmt(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Start, Except_, End_: Integer;
begin
  Loc := LocOf(S);
  if IsTopLevelAwait then
    U.Ste.Coroutine := True;
  Start := NewLabel;
  Except_ := NewLabel;
  End_ := NewLabel;
  VisitExpr(S.Iter);
  Op(LocOf(S.Iter), opGET_AITER);
  UseLabel(Start);
  PushBlock(Loc, fbForLoop, Start, End_);
  { StopAsyncIteration ends the loop }
  Op(Loc, opSETUP_FINALLY, Except_);
  Op(Loc, opGET_ANEXT);
  LoadNone(Loc);
  AddYieldFrom(Loc, True);
  Op(Loc, opPOP_BLOCK);
  VisitExpr(S.Target);
  VisitStmts(S.Body);
  Op(NO_LOCATION, opJUMP, Start);
  PopBlock;
  UseLabel(Except_);
  Op(LocOf(S.Iter), opEND_ASYNC_FOR);
  VisitStmts(S.OrElse);
  UseLabel(End_);
end;

procedure TCompiler.WhileStmt(S: TSyntaxNode);
var
  Loop, Body_, End_, Anchor: Integer;
begin
  Loop := NewLabel;
  Body_ := NewLabel;
  End_ := NewLabel;
  Anchor := NewLabel;
  UseLabel(Loop);
  PushBlock(LocOf(S), fbWhileLoop, Loop, End_);
  JumpIf(LocOf(S), S.Test, Anchor, False);
  UseLabel(Body_);
  VisitStmts(S.Body);
  { the condition is there twice }
  JumpIf(LocOf(S), S.Test, Body_, True);
  PopBlock;
  UseLabel(Anchor);
  VisitStmts(S.OrElse);
  UseLabel(End_);
end;

procedure TCompiler.ReturnStmt(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  PreserveTos: Boolean;
  Loop: TFrameBlock;
begin
  Loc := LocOf(S);
  PreserveTos := (S.Value <> nil) and (S.Value.Kind <> nkConstant);
  if PreserveTos then
    VisitExpr(S.Value)
  else if S.Value <> nil then
  begin
    { a line for the constant }
    Loc := LocOf(S.Value);
    Op(Loc, opNOP);
  end;
  if (S.Value = nil) or (S.Value.LineNo <> S.LineNo) then
  begin
    Loc := LocOf(S);
    Op(Loc, opNOP);
  end;
  UnwindStack(Loc, PreserveTos, False, Loop);
  if S.Value = nil then
    LoadNone(Loc)
  else if not PreserveTos then
    LoadConst(Loc, S.Value.Const_);
  Op(Loc, opRETURN_VALUE);
end;

procedure TCompiler.BreakStmt(Loc: TSourceLocation);
var
  Loop: TFrameBlock;
begin
  Op(Loc, opNOP);
  UnwindStack(Loc, False, True, Loop);
  Unwind(Loc, Loop, False);
  Op(Loc, opJUMP, Loop.Exit_);
end;

procedure TCompiler.ContinueStmt(Loc: TSourceLocation);
var
  Loop: TFrameBlock;
begin
  Op(Loc, opNOP);
  UnwindStack(Loc, False, True, Loop);
  Op(Loc, opJUMP, Loop.Block);
end;

{ ---- try ---- }

{ compiler_try_finally and compiler_try_star_finally }
procedure TCompiler.TryFinally(S: TSyntaxNode; Star: Boolean);
var
  Loc: TSourceLocation;
  Body_, End_, Exit_, Cleanup: Integer;
begin
  Loc := LocOf(S);
  Body_ := NewLabel;
  End_ := NewLabel;
  Exit_ := NewLabel;
  Cleanup := NewLabel;
  { the "try" part }
  Op(Loc, opSETUP_FINALLY, End_);
  UseLabel(Body_);
  PushFinally(Loc, Body_, End_, S.FinalBody);
  if Length(S.Handlers) = 0 then
    VisitStmts(S.Body)
  else if Star then
    TryStarExcept(S)
  else
    TryExcept(S);
  Op(NO_LOCATION, opPOP_BLOCK);
  PopBlock;
  VisitStmts(S.FinalBody);
  Op(NO_LOCATION, opJUMP, Exit_);
  { the "finally" part after an exception }
  UseLabel(End_);
  Op(NO_LOCATION, opSETUP_CLEANUP, Cleanup);
  Op(NO_LOCATION, opPUSH_EXC_INFO);
  PushBlock(NO_LOCATION, fbFinallyEnd, End_, NO_LABEL);
  VisitStmts(S.FinalBody);
  PopBlock;
  Op(NO_LOCATION, opRERAISE, 0);
  UseLabel(Cleanup);
  PopExceptAndReraise(NO_LOCATION);
  UseLabel(Exit_);
end;

{ name = None; del name: the end of "except ... as name" }
procedure TCompiler.StoreNone(const Name: string);
begin
  LoadNone(NO_LOCATION);
  NameOp(NO_LOCATION, Name, ecStore);
  NameOp(NO_LOCATION, Name, ecDel);
end;

procedure TCompiler.TryExcept(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Body_, Except_, End_, Cleanup, I, CleanupEnd, CleanupBody: Integer;
  H: TSyntaxNode;
begin
  Loc := LocOf(S);
  Body_ := NewLabel;
  Except_ := NewLabel;
  End_ := NewLabel;
  Cleanup := NewLabel;
  Op(Loc, opSETUP_FINALLY, Except_);
  UseLabel(Body_);
  PushBlock(Loc, fbTryExcept, Body_, NO_LABEL);
  VisitStmts(S.Body);
  PopBlock;
  Op(NO_LOCATION, opPOP_BLOCK);
  VisitStmts(S.OrElse);
  Op(NO_LOCATION, opJUMP, End_);
  UseLabel(Except_);
  Op(NO_LOCATION, opSETUP_CLEANUP, Cleanup);
  Op(NO_LOCATION, opPUSH_EXC_INFO);
  { "return" in a handler has to restore the exception before }
  PushBlock(Loc, fbExceptionHandler, NO_LABEL, NO_LABEL);
  for I := 0 to High(S.Handlers) do
  begin
    H := S.Handlers[I];
    Loc := LocOf(H);
    Except_ := NewLabel;
    if H.TypeExpr <> nil then
    begin
      VisitExpr(H.TypeExpr);
      Op(Loc, opCHECK_EXC_MATCH);
      Op(Loc, opPOP_JUMP_IF_FALSE, Except_);
    end;
    if H.HasIdent then
    begin
      CleanupEnd := NewLabel;
      CleanupBody := NewLabel;
      NameOp(Loc, H.Ident, ecStore);
      { the name is deleted whatever happens, as with try: body finally:
        name = None; del name }
      Op(Loc, opSETUP_CLEANUP, CleanupEnd);
      UseLabel(CleanupBody);
      PushHandler(Loc, CleanupBody, H);
      VisitStmts(H.Body);
      PopBlock;
      Op(NO_LOCATION, opPOP_BLOCK);
      Op(NO_LOCATION, opPOP_BLOCK);
      Op(NO_LOCATION, opPOP_EXCEPT);
      StoreNone(H.Ident);
      Op(NO_LOCATION, opJUMP, End_);
      UseLabel(CleanupEnd);
      StoreNone(H.Ident);
      Op(NO_LOCATION, opRERAISE, 1);
    end
    else
    begin
      CleanupBody := NewLabel;
      Op(Loc, opPOP_TOP);
      UseLabel(CleanupBody);
      PushHandler(Loc, CleanupBody, H);
      VisitStmts(H.Body);
      PopBlock;
      Op(NO_LOCATION, opPOP_BLOCK);
      Op(NO_LOCATION, opPOP_EXCEPT);
      Op(NO_LOCATION, opJUMP, End_);
    end;
    UseLabel(Except_);
  end;
  PopBlock;
  { no handler for it }
  Op(NO_LOCATION, opRERAISE, 0);
  UseLabel(Cleanup);
  PopExceptAndReraise(NO_LOCATION);
  UseLabel(End_);
end;

{ compiler_try_star_except: the handlers of "except*". The stack has the
  exception group, a list of what the handlers raised and what is left of
  the group }
procedure TCompiler.TryStarExcept(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Body_, Except_, OrElse_, End_, Cleanup, ReraiseStar, Reraise, I,
    WithError, NoMatch, CleanupEnd, CleanupBody: Integer;
  H: TSyntaxNode;
begin
  Loc := LocOf(S);
  Body_ := NewLabel;
  Except_ := NewLabel;
  OrElse_ := NewLabel;
  End_ := NewLabel;
  Cleanup := NewLabel;
  ReraiseStar := NewLabel;
  Op(Loc, opSETUP_FINALLY, Except_);
  UseLabel(Body_);
  PushBlock(Loc, fbTryExcept, Body_, NO_LABEL);
  VisitStmts(S.Body);
  PopBlock;
  Op(NO_LOCATION, opPOP_BLOCK);
  Op(NO_LOCATION, opJUMP, OrElse_);
  UseLabel(Except_);
  Op(NO_LOCATION, opSETUP_CLEANUP, Cleanup);
  Op(NO_LOCATION, opPUSH_EXC_INFO);
  PushBlock(Loc, fbExceptionGroupHandler, NO_LABEL, NO_LABEL);
  for I := 0 to High(S.Handlers) do
  begin
    H := S.Handlers[I];
    Loc := LocOf(H);
    Except_ := NewLabel;
    WithError := NewLabel;
    NoMatch := NewLabel;
    if I = 0 then
    begin
      { the list of the exceptions of the handlers }
      Op(Loc, opBUILD_LIST, 0);
      Op(Loc, opCOPY, 2);
    end;
    if H.TypeExpr <> nil then
    begin
      VisitExpr(H.TypeExpr);
      Op(Loc, opCHECK_EG_MATCH);
      Op(Loc, opCOPY, 1);
      Op(Loc, opPOP_JUMP_IF_NONE, NoMatch);
    end;
    CleanupEnd := NewLabel;
    CleanupBody := NewLabel;
    if H.HasIdent then
      NameOp(Loc, H.Ident, ecStore)
    else
      Op(Loc, opPOP_TOP);
    Op(Loc, opSETUP_CLEANUP, CleanupEnd);
    UseLabel(CleanupBody);
    PushHandler(Loc, CleanupBody, H);
    VisitStmts(H.Body);
    PopBlock;
    Op(NO_LOCATION, opPOP_BLOCK);
    if H.HasIdent then
      StoreNone(H.Ident);
    Op(NO_LOCATION, opJUMP, Except_);
    UseLabel(CleanupEnd);
    if H.HasIdent then
      StoreNone(H.Ident);
    { the new exception goes into the list }
    Op(NO_LOCATION, opLIST_APPEND, 3);
    Op(NO_LOCATION, opPOP_TOP);
    Op(NO_LOCATION, opJUMP, WithError);
    UseLabel(Except_);
    { it holds the line that comes from before }
    Op(NO_LOCATION, opNOP);
    Op(NO_LOCATION, opJUMP, WithError);
    UseLabel(NoMatch);
    Op(Loc, opPOP_TOP);
    UseLabel(WithError);
    if I = High(S.Handlers) then
    begin
      { and what no handler took }
      Op(NO_LOCATION, opLIST_APPEND, 1);
      Op(NO_LOCATION, opJUMP, ReraiseStar);
    end;
  end;
  PopBlock;
  Reraise := NewLabel;
  UseLabel(ReraiseStar);
  Op(NO_LOCATION, opCALL_INTRINSIC_2, INTRINSIC_PREP_RERAISE_STAR);
  Op(NO_LOCATION, opCOPY, 1);
  Op(NO_LOCATION, opPOP_JUMP_IF_NOT_NONE, Reraise);
  { nothing to raise }
  Op(NO_LOCATION, opPOP_TOP);
  Op(NO_LOCATION, opPOP_BLOCK);
  Op(NO_LOCATION, opPOP_EXCEPT);
  Op(NO_LOCATION, opJUMP, End_);
  UseLabel(Reraise);
  Op(NO_LOCATION, opPOP_BLOCK);
  Op(NO_LOCATION, opSWAP, 2);
  Op(NO_LOCATION, opPOP_EXCEPT);
  Op(NO_LOCATION, opRERAISE, 0);
  UseLabel(Cleanup);
  PopExceptAndReraise(NO_LOCATION);
  UseLabel(OrElse_);
  VisitStmts(S.OrElse);
  UseLabel(End_);
end;

{ ---- import ---- }

{ import a.b.c as d: IMPORT_NAME gives a, and the parts are taken from it }
procedure TCompiler.ImportAs(const Loc: TSourceLocation; const Name,
  AsName: string);
var
  Dot, Next: Integer;
  Attr: string;
begin
  Dot := Pos('.', Name);
  if Dot = 0 then
  begin
    NameOp(Loc, AsName, ecStore);
    Exit;
  end;
  while True do
  begin
    Next := Pos('.', Name, Dot + 1);
    if Next = 0 then
      Attr := Copy(Name, Dot + 1, MaxInt)
    else
      Attr := Copy(Name, Dot + 1, Next - Dot - 1);
    { these names are not mangled }
    Op(Loc, opIMPORT_FROM, U.Meta.Names.AddNumbered(Attr));
    if Next = 0 then
      Break;
    Op(Loc, opSWAP, 2);
    Op(Loc, opPOP_TOP);
    Dot := Next;
  end;
  NameOp(Loc, AsName, ecStore);
  Op(Loc, opPOP_TOP);
end;

procedure TCompiler.ImportStmt(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  I, Dot: Integer;
  A: TSyntaxNode;
begin
  Loc := LocOf(S);
  for I := 0 to High(S.Aliases) do
  begin
    A := S.Aliases[I];
    LoadConst(Loc, PyCodes.ConstInt(0));
    LoadNone(Loc);
    OpName(Loc, opIMPORT_NAME, U.Meta.Names, A.Ident);
    if A.HasAsName then
      ImportAs(Loc, A.Ident, A.AsName)
    else
    begin
      { import a.b.c stores a }
      Dot := Pos('.', A.Ident);
      if Dot > 0 then
        NameOp(Loc, Copy(A.Ident, 1, Dot - 1), ecStore)
      else
        NameOp(Loc, A.Ident, ecStore);
    end;
  end;
end;

procedure TCompiler.ImportFrom(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Names: TStringArray;
  I: Integer;
  A: TSyntaxNode;
begin
  Loc := LocOf(S);
  LoadConst(Loc, PyCodes.ConstInt(S.Number));
  Names := nil;
  SetLength(Names, Length(S.Aliases));
  for I := 0 to High(Names) do
    Names[I] := S.Aliases[I].Ident;
  LoadConst(Loc, PyCodes.ConstStrTuple(Names));
  OpName(Loc, opIMPORT_NAME, U.Meta.Names, S.Ident);
  for I := 0 to High(S.Aliases) do
  begin
    A := S.Aliases[I];
    if (I = 0) and (Copy(A.Ident, 1, 1) = '*') then
    begin
      Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_IMPORT_STAR);
      Op(NO_LOCATION, opPOP_TOP);
      Exit;
    end;
    OpName(Loc, opIMPORT_FROM, U.Meta.Names, A.Ident);
    if A.HasAsName then
      NameOp(Loc, A.AsName, ecStore)
    else
      NameOp(Loc, A.Ident, ecStore);
  end;
  { the module }
  Op(Loc, opPOP_TOP);
end;

{ ---- the other statements ---- }

procedure TCompiler.AssertStmt(S: TSyntaxNode);
var
  End_: Integer;
begin
  if FOptimize > 0 then
    Exit;
  End_ := NewLabel;
  JumpIf(LocOf(S), S.Test, End_, True);
  Op(LocOf(S), opLOAD_ASSERTION_ERROR);
  if S.Msg <> nil then
  begin
    VisitExpr(S.Msg);
    Op(LocOf(S), opCALL, 0);
  end;
  Op(LocOf(S.Test), opRAISE_VARARGS, 1);
  UseLabel(End_);
end;

procedure TCompiler.ExprStmt(const Loc: TSourceLocation;
  Value: TSyntaxNode);
begin
  if FInteractive and (Length(FStack) = 0) then
  begin
    VisitExpr(Value);
    Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_PRINT);
    Op(NO_LOCATION, opPOP_TOP);
    Exit;
  end;
  if Value.Kind = nkConstant then
  begin
    { a constant does nothing, but its line stays }
    Op(Loc, opNOP);
    Exit;
  end;
  VisitExpr(Value);
  Op(NO_LOCATION, opPOP_TOP);
end;

procedure TCompiler.VisitStmts(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    VisitStmt(A[I]);
end;

procedure TCompiler.VisitStmt(S: TSyntaxNode);
var
  I, N: Integer;
begin
  case S.Kind of
    nkFunctionDef:
      FunctionDef(S, False);
    nkAsyncFunctionDef:
      FunctionDef(S, True);
    nkClassDef:
      ClassDef(S);
    nkTypeAlias:
      TypeAlias(S);
    nkReturn:
      ReturnStmt(S);
    nkDelete:
      VisitExprs(S.Targets);
    nkAssign:
      begin
        VisitExpr(S.Value);
        for I := 0 to High(S.Targets) do
        begin
          if I < High(S.Targets) then
            Op(LocOf(S), opCOPY, 1);
          VisitExpr(S.Targets[I]);
        end;
      end;
    nkAugAssign:
      AugAssign(S);
    nkAnnAssign:
      AnnAssign(S);
    nkFor:
      ForStmt(S);
    nkAsyncFor:
      AsyncForStmt(S);
    nkWhile:
      WhileStmt(S);
    nkIf:
      IfStmt(S);
    nkMatch:
      MatchStmt(S);
    nkRaise:
      begin
        N := 0;
        if S.Exc <> nil then
        begin
          VisitExpr(S.Exc);
          Inc(N);
          if S.Cause <> nil then
          begin
            VisitExpr(S.Cause);
            Inc(N);
          end;
        end;
        Op(LocOf(S), opRAISE_VARARGS, N);
      end;
    nkTry, nkTryStar:
      if Length(S.FinalBody) > 0 then
        TryFinally(S, S.Kind = nkTryStar)
      else if S.Kind = nkTry then
        TryExcept(S)
      else
        TryStarExcept(S);
    nkAssert:
      AssertStmt(S);
    nkImport:
      ImportStmt(S);
    nkImportFrom:
      ImportFrom(S);
    nkExpr:
      ExprStmt(LocOf(S), S.Value);
    nkPass:
      Op(LocOf(S), opNOP);
    nkBreak:
      BreakStmt(LocOf(S));
    nkContinue:
      ContinueStmt(LocOf(S));
    nkWith:
      WithStmt(S, 0);
    nkAsyncWith:
      AsyncWith(S, 0);
  end;
end;

{ ---- names ---- }

procedure TCompiler.NameOp(const Loc: TSourceLocation; const Name: string;
  Ctx: TExprContext);
type
  TNameKind = (nmFast, nmGlobal, nmDeref, nmName);
const
  CODES: array[TNameKind, TExprContext] of Integer = (
    (opLOAD_FAST, opSTORE_FAST, opDELETE_FAST),
    (opLOAD_GLOBAL, opSTORE_GLOBAL, opDELETE_GLOBAL),
    (opLOAD_DEREF, opSTORE_DEREF, opDELETE_DEREF),
    (opLOAD_NAME, opSTORE_NAME, opDELETE_NAME));
var
  Mangled: string;
  Names: TNameDict;
  NameKind: TNameKind;
  Scope, OpCode, Arg: Integer;
begin
  Mangled := SymTables.MaybeMangle(U.Private_, U.Ste, Name);
  Names := U.Meta.Names;
  NameKind := nmName;
  Scope := U.Ste.GetScope(Mangled);
  case Scope of
    SCOPE_FREE:
      begin
        Names := U.Meta.FreeVars;
        NameKind := nmDeref;
      end;
    SCOPE_CELL:
      begin
        Names := U.Meta.CellVars;
        NameKind := nmDeref;
      end;
    SCOPE_LOCAL:
      if U.Ste.IsFunctionLike or
        (U.Meta.FastHidden.Get(Mangled) = 1) then
      begin
        Names := U.Meta.VarNames;
        NameKind := nmFast;
      end;
    SCOPE_GLOBAL_IMPLICIT:
      if U.Ste.IsFunctionLike then
        NameKind := nmGlobal;
    SCOPE_GLOBAL_EXPLICIT:
      NameKind := nmGlobal;
  end;
  OpCode := CODES[NameKind, Ctx];
  if Ctx = ecLoad then
    case NameKind of
      nmDeref:
        { in a class the name may be in its dict }
        if (U.Ste.BlockType = btClass) and (U.InInlinedComp = 0) then
        begin
          OpCode := opLOAD_FROM_DICT_OR_DEREF;
          Op(Loc, opLOAD_LOCALS);
        end
        else if U.Ste.CanSeeClassScope then
        begin
          OpCode := opLOAD_FROM_DICT_OR_DEREF;
          Op(Loc, opLOAD_DEREF,
            U.Meta.FreeVars.AddNumbered('__classdict__'));
        end;
      nmGlobal:
        if U.Ste.CanSeeClassScope and (Scope = SCOPE_GLOBAL_IMPLICIT) then
        begin
          OpCode := opLOAD_FROM_DICT_OR_GLOBALS;
          Op(Loc, opLOAD_DEREF,
            U.Meta.FreeVars.AddNumbered('__classdict__'));
        end;
      nmName:
        if (U.Ste.BlockType = btClass) and (U.InInlinedComp > 0) then
          OpCode := opLOAD_GLOBAL;
    end;
  Arg := Names.AddNumbered(Mangled);
  if OpCode = opLOAD_GLOBAL then
    Arg := Arg shl 1;
  Op(Loc, OpCode, Arg);
end;

{ ---- expressions ---- }

procedure TCompiler.BoolOp(E: TSyntaxNode);
var
  Loc: TSourceLocation;
  Jump, End_, I: Integer;
begin
  Loc := LocOf(E);
  Jump := opPOP_JUMP_IF_TRUE;
  if E.Op = noAnd then
    Jump := opPOP_JUMP_IF_FALSE;
  End_ := NewLabel;
  for I := 0 to High(E.Values) - 1 do
  begin
    VisitExpr(E.Values[I]);
    Op(Loc, opCOPY, 1);
    Op(Loc, Jump, End_);
    Op(Loc, opPOP_TOP);
  end;
  VisitExpr(E.Values[High(E.Values)]);
  UseLabel(End_);
end;

{ are_all_items_const, for the items First to Last - 1 }
function AllConst(const A: TSyntaxNodes; First, Last: Integer): Boolean;
var
  I: Integer;
begin
  for I := First to Last - 1 do
    if (A[I] = nil) or (A[I].Kind <> nkConstant) then
      Exit(False);
  Result := True;
end;

{ starunpack_helper: a list, a tuple or a set. Pushed items are on the stack
  already }
procedure TCompiler.StarUnpack(const Loc: TSourceLocation;
  const Elts: TSyntaxNodes; Pushed, Build, Add, Extend: Integer;
  Tuple: Boolean);
var
  N, I: Integer;
  Items: TPyConstArray;
  Big, SeenStar, Built: Boolean;
begin
  N := Length(Elts);
  if (N > 2) and AllConst(Elts, 0, N) then
  begin
    Items := nil;
    SetLength(Items, N);
    for I := 0 to N - 1 do
      Items[I] := Elts[I].Const_;
    if Tuple and (Pushed = 0) then
      LoadConst(Loc, PyCodes.ConstTuple(Items))
    else
    begin
      Op(Loc, Build, Pushed);
      if Add = opSET_ADD then
        LoadConst(Loc, PyCodes.ConstFrozenSet(Items))
      else
        LoadConst(Loc, PyCodes.ConstTuple(Items));
      Op(Loc, Extend, 1);
      if Tuple then
        Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_LIST_TO_TUPLE);
    end;
    Exit;
  end;
  Big := N + Pushed > STACK_USE_GUIDELINE;
  SeenStar := False;
  for I := 0 to N - 1 do
    if Elts[I].Kind = nkStarred then
      SeenStar := True;
  if not (SeenStar or Big) then
  begin
    VisitExprs(Elts);
    if Tuple then
      Op(Loc, opBUILD_TUPLE, N + Pushed)
    else
      Op(Loc, Build, N + Pushed);
    Exit;
  end;
  Built := Big;
  if Big then
    Op(Loc, Build, Pushed);
  for I := 0 to N - 1 do
    if Elts[I].Kind = nkStarred then
    begin
      if not Built then
      begin
        Op(Loc, Build, I + Pushed);
        Built := True;
      end;
      VisitExpr(Elts[I].Value);
      Op(Loc, Extend, 1);
    end
    else
    begin
      VisitExpr(Elts[I]);
      if Built then
        Op(Loc, Add, 1);
    end;
  if Tuple then
    Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_LIST_TO_TUPLE);
end;

{ unpack_helper and pattern_unpack_helper }
procedure TCompiler.UnpackTargets(const Loc: TSourceLocation;
  const Elts: TSyntaxNodes; StarKind: TNodeKind);
var
  I: Integer;
begin
  for I := 0 to High(Elts) do
    if Elts[I].Kind = StarKind then
    begin
      { how many before the star and after it }
      Op(Loc, opUNPACK_EX, I + ((High(Elts) - I) shl 8));
      Exit;
    end;
  Op(Loc, opUNPACK_SEQUENCE, Length(Elts));
end;

{ compiler_list and compiler_tuple }
procedure TCompiler.ListOrTuple(E: TSyntaxNode);
var
  I: Integer;
begin
  case E.Ctx of
    ecStore:
      begin
        UnpackTargets(LocOf(E), E.Elts, nkStarred);
        for I := 0 to High(E.Elts) do
          if E.Elts[I].Kind = nkStarred then
            VisitExpr(E.Elts[I].Value)
          else
            VisitExpr(E.Elts[I]);
      end;
    ecLoad:
      StarUnpack(LocOf(E), E.Elts, 0, opBUILD_LIST, opLIST_APPEND,
        opLIST_EXTEND, E.Kind = nkTuple);
  else
    VisitExprs(E.Elts);
  end;
end;

{ the items First to Last - 1 of a dict }
procedure TCompiler.SubDict(E: TSyntaxNode; First, Last: Integer);
var
  Loc: TSourceLocation;
  N, I: Integer;
  Big: Boolean;
  Keys: TPyConstArray;
begin
  Loc := LocOf(E);
  N := Last - First;
  Big := N * 2 > STACK_USE_GUIDELINE;
  if (N > 1) and (not Big) and AllConst(E.Keys, First, Last) then
  begin
    for I := First to Last - 1 do
      VisitExpr(E.Values[I]);
    Keys := nil;
    SetLength(Keys, N);
    for I := 0 to N - 1 do
      Keys[I] := E.Keys[First + I].Const_;
    LoadConst(Loc, PyCodes.ConstTuple(Keys));
    Op(Loc, opBUILD_CONST_KEY_MAP, N);
    Exit;
  end;
  if Big then
    Op(Loc, opBUILD_MAP, 0);
  for I := First to Last - 1 do
  begin
    VisitExpr(E.Keys[I]);
    VisitExpr(E.Values[I]);
    if Big then
      Op(Loc, opMAP_ADD, 1);
  end;
  if not Big then
    Op(Loc, opBUILD_MAP, N);
end;

procedure TCompiler.Dict(E: TSyntaxNode);
var
  Loc: TSourceLocation;
  I, N, Elements: Integer;
  HaveDict: Boolean;

  { the items before Last that were not written yet }
  procedure Flush(Last: Integer);
  begin
    SubDict(E, Last - Elements, Last);
    if HaveDict then
      Op(Loc, opDICT_UPDATE, 1);
    HaveDict := True;
    Elements := 0;
  end;

begin
  Loc := LocOf(E);
  N := Length(E.Values);
  HaveDict := False;
  Elements := 0;
  for I := 0 to N - 1 do
    if E.Keys[I] = nil then
    begin
      { **other }
      if Elements > 0 then
        Flush(I);
      if not HaveDict then
      begin
        Op(Loc, opBUILD_MAP, 0);
        HaveDict := True;
      end;
      VisitExpr(E.Values[I]);
      Op(Loc, opDICT_UPDATE, 1);
    end
    else if Elements * 2 > STACK_USE_GUIDELINE then
    begin
      Inc(Elements);
      Flush(I + 1);
    end
    else
      Inc(Elements);
  if Elements > 0 then
    Flush(N);
  if not HaveDict then
    Op(Loc, opBUILD_MAP, 0);
end;

procedure TCompiler.Compare(E: TSyntaxNode);
var
  Loc: TSourceLocation;
  I, N, Cleanup, End_: Integer;
begin
  Loc := LocOf(E);
  VisitExpr(E.Left);
  N := High(E.Ops);
  if N = 0 then
  begin
    VisitExpr(E.Comparators[0]);
    AddCompare(Loc, E.Ops[0]);
    Exit;
  end;
  Cleanup := NewLabel;
  for I := 0 to N - 1 do
  begin
    VisitExpr(E.Comparators[I]);
    Op(Loc, opSWAP, 2);
    Op(Loc, opCOPY, 2);
    AddCompare(Loc, E.Ops[I]);
    Op(Loc, opCOPY, 1);
    Op(Loc, opPOP_JUMP_IF_FALSE, Cleanup);
    Op(Loc, opPOP_TOP);
  end;
  VisitExpr(E.Comparators[N]);
  AddCompare(Loc, E.Ops[N]);
  End_ := NewLabel;
  Op(NO_LOCATION, opJUMP, End_);
  UseLabel(Cleanup);
  Op(Loc, opSWAP, 2);
  Op(Loc, opPOP_TOP);
  UseLabel(End_);
end;

{ ---- calls ---- }

{ a name that an import of the module binds: most often a module, where a
  method call would bring nothing }
function TCompiler.IsImportOriginated(E: TSyntaxNode): Boolean;
begin
  Result := (E.Kind = nkName) and
    ((FSymbols.Top.GetSymbol(E.Ident) and DEF_IMPORT) <> 0);
end;

{ can_optimize_super_call: super().name or super(a, b).name }
function TCompiler.CanOptimizeSuperCall(Attr: TSyntaxNode): Boolean;
var
  E: TSyntaxNode;
  I: Integer;
begin
  Result := False;
  E := Attr.Value;
  if (E.Kind <> nkCall) or (E.Func.Kind <> nkName) or
    (E.Func.Ident <> 'super') or (Attr.Ident = '__class__') or
    (Length(E.Keywords) > 0) then
    Exit;
  { "super" must be the builtin }
  if (U.Ste.GetScope('super') <> SCOPE_GLOBAL_IMPLICIT) or
    (FSymbols.Top.GetScope('super') <> 0) then
    Exit;
  if Length(E.CallArgs) = 2 then
  begin
    for I := 0 to 1 do
      if E.CallArgs[I].Kind = nkStarred then
        Exit;
    Exit(True);
  end;
  if Length(E.CallArgs) <> 0 then
    Exit;
  { super() needs a first argument and a class around }
  if (U.Meta.ArgCount = 0) and (U.Meta.PosOnlyArgCount = 0) then
    Exit;
  Result := RefType('__class__') = SCOPE_FREE;
end;

procedure TCompiler.LoadArgsForSuper(E: TSyntaxNode);
begin
  NameOp(LocOf(E.Func), 'super', ecLoad);
  if Length(E.CallArgs) = 2 then
  begin
    VisitExprs(E.CallArgs);
    Exit;
  end;
  { __class__ and the first argument }
  NameOp(LocOf(E), '__class__', ecLoad);
  NameOp(LocOf(E), U.Meta.VarNames.Names[0], ecLoad);
end;

{ how many characters a text has }
function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function MaxOf(A, B: Integer): Integer;
begin
  Result := A;
  if B > A then
    Result := B;
end;

{ update_start_location_to_match_attr: a chain of calls over several lines
  has the line of each name }
function AttrLocation(const Loc: TSourceLocation;
  Attr: TSyntaxNode): TSourceLocation;
var
  Len: Integer;
begin
  Result := Loc;
  if Loc.LineNo = Attr.EndLineNo then
    Exit;
  Result.LineNo := Attr.EndLineNo;
  Len := CharCount(Attr.Ident);
  if Len <= Attr.EndColOffset then
    Result.ColOffset := Attr.EndColOffset - Len
  else
  begin
    Result.ColOffset := -1;
    Result.EndColOffset := -1;
  end;
  Result.EndLineNo := MaxOf(Result.LineNo, Result.EndLineNo);
  if Result.LineNo = Result.EndLineNo then
    Result.EndColOffset := MaxOf(Result.ColOffset, Result.EndColOffset);
end;

{ maybe_optimize_method_call: obj.name(...) without a bound method }
function TCompiler.OptimizeMethodCall(E: TSyntaxNode): Boolean;
var
  Meth: TSyntaxNode;
  I, NArgs, NKw, OpCode: Integer;
  Loc: TSourceLocation;
begin
  Result := False;
  Meth := E.Func;
  if (Meth.Kind <> nkAttribute) or (Meth.Ctx <> ecLoad) or
    IsImportOriginated(Meth.Value) then
    Exit;
  NArgs := Length(E.CallArgs);
  NKw := Length(E.Keywords);
  if NArgs + NKw + Ord(NKw > 0) >= STACK_USE_GUIDELINE then
    Exit;
  { no *args and no **kwargs }
  for I := 0 to NArgs - 1 do
    if E.CallArgs[I].Kind = nkStarred then
      Exit;
  for I := 0 to NKw - 1 do
    if not E.Keywords[I].HasIdent then
      Exit;
  Result := True;
  Loc := LocOf(Meth);
  if CanOptimizeSuperCall(Meth) then
  begin
    LoadArgsForSuper(Meth.Value);
    OpCode := opLOAD_ZERO_SUPER_METHOD;
    if Length(Meth.Value.CallArgs) > 0 then
      OpCode := opLOAD_SUPER_METHOD;
    OpName(Loc, OpCode, U.Meta.Names, Meth.Ident);
    Loc := AttrLocation(Loc, Meth);
    Op(Loc, opNOP);
  end
  else
  begin
    VisitExpr(Meth.Value);
    Loc := AttrLocation(Loc, Meth);
    OpName(Loc, opLOAD_METHOD, U.Meta.Names, Meth.Ident);
  end;
  VisitExprs(E.CallArgs);
  if NKw > 0 then
  begin
    for I := 0 to NKw - 1 do
      VisitExpr(E.Keywords[I].Value);
    SimpleKwNames(Loc, E.Keywords);
  end;
  Op(AttrLocation(LocOf(E), Meth), opCALL, NArgs + NKw);
end;

procedure TCompiler.Call(E: TSyntaxNode);
begin
  if OptimizeMethodCall(E) then
    Exit;
  Op(LocOf(E.Func), opPUSH_NULL);
  VisitExpr(E.Func);
  CallHelper(LocOf(E), 0, E.CallArgs, E.Keywords);
end;

{ f"..." }
procedure TCompiler.JoinedStr(E: TSyntaxNode);
var
  Loc: TSourceLocation;
  I, N: Integer;
begin
  Loc := LocOf(E);
  N := Length(E.Values);
  if N > STACK_USE_GUIDELINE then
  begin
    { "".join([...]) }
    LoadConst(Loc, PyCodes.ConstStr(''));
    OpName(Loc, opLOAD_METHOD, U.Meta.Names, 'join');
    Op(Loc, opBUILD_LIST, 0);
    for I := 0 to N - 1 do
    begin
      VisitExpr(E.Values[I]);
      Op(Loc, opLIST_APPEND, 1);
    end;
    Op(Loc, opCALL, 1);
    Exit;
  end;
  VisitExprs(E.Values);
  if N <> 1 then
    Op(Loc, opBUILD_STRING, N);
end;

procedure TCompiler.FormattedValue(E: TSyntaxNode);
var
  Arg: Integer;
begin
  VisitExpr(E.Value);
  case E.Number of
    Ord('s'):
      Arg := FVC_STR;
    Ord('r'):
      Arg := FVC_REPR;
    Ord('a'):
      Arg := FVC_ASCII;
  else
    Arg := FVC_NONE;
  end;
  if E.FormatSpec <> nil then
  begin
    VisitExpr(E.FormatSpec);
    Arg := Arg or FVS_HAVE_SPEC;
  end;
  Op(LocOf(E), opFORMAT_VALUE, Arg);
end;

{ compiler_subkwargs: a dict of the keyword arguments First to Last - 1 }
procedure TCompiler.SubKwArgs(const Loc: TSourceLocation;
  const Keywords: TSyntaxNodes; First, Last: Integer);
var
  N, I: Integer;
  Big: Boolean;
  Keys: TStringArray;
begin
  N := Last - First;
  Big := N * 2 > STACK_USE_GUIDELINE;
  if (N > 1) and (not Big) then
  begin
    Keys := nil;
    SetLength(Keys, N);
    for I := 0 to N - 1 do
    begin
      VisitExpr(Keywords[First + I].Value);
      Keys[I] := Keywords[First + I].Ident;
    end;
    LoadConst(Loc, PyCodes.ConstStrTuple(Keys));
    Op(Loc, opBUILD_CONST_KEY_MAP, N);
    Exit;
  end;
  if Big then
    Op(NO_LOCATION, opBUILD_MAP, 0);
  for I := First to Last - 1 do
  begin
    LoadConst(Loc, PyCodes.ConstStr(Keywords[I].Ident));
    VisitExpr(Keywords[I].Value);
    if Big then
      Op(NO_LOCATION, opMAP_ADD, 1);
  end;
  if not Big then
    Op(Loc, opBUILD_MAP, N);
end;

{ compiler_call_simple_kw_helper }
procedure TCompiler.SimpleKwNames(const Loc: TSourceLocation;
  const Keywords: TSyntaxNodes);
var
  Names: TStringArray;
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(Keywords));
  for I := 0 to High(Names) do
    Names[I] := Keywords[I].Ident;
  Op(Loc, opKW_NAMES, AddConst(PyCodes.ConstStrTuple(Names)));
end;

{ compiler_call_helper: a call with N arguments on the stack already }
procedure TCompiler.CallHelper(const Loc: TSourceLocation; N: Integer;
  const Args, Keywords: TSyntaxNodes);
var
  I, Seen: Integer;
  Simple, HaveDict: Boolean;

  procedure Flush(Last: Integer);
  begin
    SubKwArgs(Loc, Keywords, Last - Seen, Last);
    if HaveDict then
      Op(Loc, opDICT_MERGE, 1);
    HaveDict := True;
    Seen := 0;
  end;

begin
  Simple := Length(Args) + 2 * Length(Keywords) <= STACK_USE_GUIDELINE;
  for I := 0 to High(Args) do
    if Args[I].Kind = nkStarred then
      Simple := False;
  for I := 0 to High(Keywords) do
    if not Keywords[I].HasIdent then
      Simple := False;
  if Simple then
  begin
    VisitExprs(Args);
    if Length(Keywords) > 0 then
    begin
      for I := 0 to High(Keywords) do
        VisitExpr(Keywords[I].Value);
      SimpleKwNames(Loc, Keywords);
    end;
    Op(Loc, opCALL, N + Length(Args) + Length(Keywords));
    Exit;
  end;
  { a tuple of the arguments and a dict of those with names }
  if (N = 0) and (Length(Args) = 1) and (Args[0].Kind = nkStarred) then
    VisitExpr(Args[0].Value)
  else
    StarUnpack(Loc, Args, N, opBUILD_LIST, opLIST_APPEND, opLIST_EXTEND,
      True);
  if Length(Keywords) > 0 then
  begin
    HaveDict := False;
    Seen := 0;
    for I := 0 to High(Keywords) do
      if not Keywords[I].HasIdent then
      begin
        { **kwargs }
        if Seen > 0 then
          Flush(I);
        if not HaveDict then
        begin
          Op(Loc, opBUILD_MAP, 0);
          HaveDict := True;
        end;
        VisitExpr(Keywords[I].Value);
        Op(Loc, opDICT_MERGE, 1);
      end
      else
        Inc(Seen);
    if Seen > 0 then
      Flush(Length(Keywords));
  end;
  Op(Loc, opCALL_FUNCTION_EX, Ord(Length(Keywords) > 0));
end;

{ ---- comprehensions ---- }

procedure TCompiler.CompGenerator(const Loc: TSourceLocation;
  E: TSyntaxNode; Index, Depth: Integer; Kind: TComprehensionKind;
  IterOnStack: Boolean);
begin
  if E.Generators[Index].Number <> 0 then
    AsyncCompGenerator(Loc, E, Index, Depth, Kind, IterOnStack)
  else
    SyncCompGenerator(Loc, E, Index, Depth, Kind, IterOnStack);
end;

{ the innermost part: what is done with the element }
function TCompiler.CompElement(E: TSyntaxNode; Depth: Integer;
  Kind: TComprehensionKind): TSourceLocation;
begin
  Result := LocOf(E.Elt);
  VisitExpr(E.Elt);
  case Kind of
    ckGenExp:
      begin
        AddYield(Result);
        Op(Result, opPOP_TOP);
      end;
    ckListComp:
      Op(Result, opLIST_APPEND, Depth + 1);
    ckSetComp:
      Op(Result, opSET_ADD, Depth + 1);
    ckDictComp:
      begin
        VisitExpr(E.Value);
        Result := FlowGraph.Location(E.Key.LineNo, E.Value.EndLineNo,
          E.Key.ColOffset, E.Value.EndColOffset);
        Op(Result, opMAP_ADD, Depth + 1);
      end;
  end;
end;

procedure TCompiler.SyncCompGenerator(const Loc: TSourceLocation;
  E: TSyntaxNode; Index, Depth: Integer; Kind: TComprehensionKind;
  IterOnStack: Boolean);
var
  Gen, Iter: TSyntaxNode;
  Start, IfCleanup, Anchor, I: Integer;
  EltLoc: TSourceLocation;
begin
  Start := NewLabel;
  IfCleanup := NewLabel;
  Anchor := NewLabel;
  Gen := E.Generators[Index];
  Iter := Gen.Iter;
  if not IterOnStack then
    if Index = 0 then
    begin
      { the iterator of the first loop is an argument }
      U.Meta.ArgCount := 1;
      Op(Loc, opLOAD_FAST, 0);
    end
    else
    begin
      { "for y in [f(x)]" is an assignment }
      if (Iter.Kind in [nkList, nkTuple]) and (Length(Iter.Elts) = 1) and
        (Iter.Elts[0].Kind <> nkStarred) then
      begin
        VisitExpr(Iter.Elts[0]);
        Start := NO_LABEL;
      end;
      if Start <> NO_LABEL then
      begin
        VisitExpr(Iter);
        Op(LocOf(Iter), opGET_ITER);
      end;
    end;
  if Start <> NO_LABEL then
  begin
    Inc(Depth);
    UseLabel(Start);
    Op(LocOf(Iter), opFOR_ITER, Anchor);
  end;
  VisitExpr(Gen.Target);
  for I := 0 to High(Gen.Ifs) do
    JumpIf(Loc, Gen.Ifs[I], IfCleanup, False);
  if Index < High(E.Generators) then
  begin
    CompGenerator(Loc, E, Index + 1, Depth, Kind, False);
    EltLoc := LocOf(E.Elt);
  end
  else
    EltLoc := CompElement(E, Depth, Kind);
  UseLabel(IfCleanup);
  if Start <> NO_LABEL then
  begin
    Op(EltLoc, opJUMP, Start);
    UseLabel(Anchor);
    Op(NO_LOCATION, opEND_FOR);
  end;
end;

procedure TCompiler.AsyncCompGenerator(const Loc: TSourceLocation;
  E: TSyntaxNode; Index, Depth: Integer; Kind: TComprehensionKind;
  IterOnStack: Boolean);
var
  Gen: TSyntaxNode;
  Start, Except_, IfCleanup, I: Integer;
  EltLoc: TSourceLocation;
begin
  Start := NewLabel;
  Except_ := NewLabel;
  IfCleanup := NewLabel;
  Gen := E.Generators[Index];
  if not IterOnStack then
    if Index = 0 then
    begin
      U.Meta.ArgCount := 1;
      Op(Loc, opLOAD_FAST, 0);
    end
    else
    begin
      VisitExpr(Gen.Iter);
      Op(LocOf(Gen.Iter), opGET_AITER);
    end;
  UseLabel(Start);
  PushBlock(Loc, fbAsyncComprehensionGenerator, Start, NO_LABEL);
  Op(Loc, opSETUP_FINALLY, Except_);
  Op(Loc, opGET_ANEXT);
  LoadNone(Loc);
  AddYieldFrom(Loc, True);
  Op(Loc, opPOP_BLOCK);
  VisitExpr(Gen.Target);
  for I := 0 to High(Gen.Ifs) do
    JumpIf(Loc, Gen.Ifs[I], IfCleanup, False);
  Inc(Depth);
  if Index < High(E.Generators) then
  begin
    CompGenerator(Loc, E, Index + 1, Depth, Kind, False);
    EltLoc := LocOf(E.Elt);
  end
  else
    EltLoc := CompElement(E, Depth, Kind);
  UseLabel(IfCleanup);
  Op(EltLoc, opJUMP, Start);
  PopBlock;
  UseLabel(Except_);
  Op(Loc, opEND_ASYNC_FOR);
end;

procedure AddTo(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ push_inlined_comprehension_state: the names of the comprehension take the
  place of those around it }
procedure TCompiler.PushInlined(const Loc: TSourceLocation;
  Entry: TSymbolBlock; out State: TInlinedState);
var
  InClass: Boolean;
  I, Symbol, Scope, OutValue, OutScope: Integer;
  Name: string;
begin
  State := Default(TInlinedState);
  State.Cleanup := NO_LABEL;
  State.End_ := NO_LABEL;
  InClass := (U.Ste.BlockType = btClass) and (U.InInlinedComp = 0);
  Inc(U.InInlinedComp);
  for I := 0 to Entry.Symbols.Used - 1 do
  begin
    if Entry.Symbols.Gone(I) then
      Continue;
    Name := Entry.Symbols.Names[I];
    Symbol := Entry.Symbols.Values[I];
    Scope := (Symbol shr SCOPE_OFFSET) and SCOPE_MASK;
    OutValue := U.Ste.Symbols.Get(Name);
    OutScope := (OutValue shr SCOPE_OFFSET) and SCOPE_MASK;
    if ((Scope <> OutScope) and (Scope <> SCOPE_FREE) and
      not ((Scope = SCOPE_CELL) and (OutScope = SCOPE_FREE))) or
      InClass then
    begin
      { the name means something else outside }
      U.Ste.Symbols.Put(Name, Symbol);
      AddTo(State.TempNames, Name);
      SetLength(State.TempValues, Length(State.TempNames));
      State.TempValues[High(State.TempValues)] := OutValue;
    end;
    if (((Symbol and DEF_LOCAL) <> 0) and
      ((Symbol and DEF_NONLOCAL) = 0)) or InClass then
    begin
      if not U.Ste.IsFunctionLike then
        if U.Meta.FastHidden.Get(Name) <> 1 then
        begin
          U.Meta.FastHidden.Put(Name, 1);
          AddTo(State.FastHidden, Name);
        end;
      { the value of the name outside is kept on the stack }
      OpName(Loc, opLOAD_FAST_AND_CLEAR, U.Meta.VarNames, Name);
      if Scope = SCOPE_CELL then
        if OutScope = SCOPE_FREE then
          OpName(Loc, opMAKE_CELL, U.Meta.FreeVars, Name)
        else
          OpName(Loc, opMAKE_CELL, U.Meta.CellVars, Name);
      AddTo(State.PushedLocals, Name);
    end;
  end;
  if State.PushedLocals <> nil then
  begin
    { the iterator has to be on top }
    Op(Loc, opSWAP, Length(State.PushedLocals) + 1);
    State.Cleanup := NewLabel;
    State.End_ := NewLabel;
    Op(Loc, opSETUP_FINALLY, State.Cleanup);
  end;
end;

procedure TCompiler.RestoreLocals(const Loc: TSourceLocation;
  const State: TInlinedState);
var
  I: Integer;
begin
  Op(Loc, opSWAP, Length(State.PushedLocals) + 1);
  for I := High(State.PushedLocals) downto 0 do
    OpName(Loc, opSTORE_FAST_MAYBE_NULL, U.Meta.VarNames,
      State.PushedLocals[I]);
end;

procedure TCompiler.PopInlined(const Loc: TSourceLocation;
  const State: TInlinedState);
var
  I: Integer;
begin
  Dec(U.InInlinedComp);
  for I := 0 to High(State.TempNames) do
    U.Ste.Symbols.Put(State.TempNames[I], State.TempValues[I]);
  if State.PushedLocals <> nil then
  begin
    Op(NO_LOCATION, opPOP_BLOCK);
    Op(NO_LOCATION, opJUMP, State.End_);
    { after an exception: the unfinished result goes, the locals come back }
    UseLabel(State.Cleanup);
    Op(NO_LOCATION, opSWAP, 2);
    Op(NO_LOCATION, opPOP_TOP);
    RestoreLocals(Loc, State);
    Op(NO_LOCATION, opRERAISE, 0);
    UseLabel(State.End_);
    RestoreLocals(Loc, State);
  end;
  for I := 0 to High(State.FastHidden) do
    U.Meta.FastHidden.Put(State.FastHidden[I], 0);
end;

procedure TCompiler.CompIter(Comp: TSyntaxNode);
begin
  VisitExpr(Comp.Iter);
  if Comp.Number <> 0 then
    Op(LocOf(Comp.Iter), opGET_AITER)
  else
    Op(LocOf(Comp.Iter), opGET_ITER);
end;

procedure TCompiler.Comprehension(E: TSyntaxNode; Kind: TComprehensionKind;
  const Name: string);
const
  BUILDS: array[TComprehensionKind] of Integer = (0, opBUILD_LIST,
    opBUILD_SET, opBUILD_MAP);
var
  Entry: TSymbolBlock;
  State: TInlinedState;
  Loc: TSourceLocation;
  TopAwait, IsAsync: Boolean;
  Co: TPyCode;
begin
  TopAwait := IsTopLevelAwait;
  Entry := E.Block as TSymbolBlock;
  IsAsync := Entry.Coroutine;
  Loc := LocOf(E);
  if Entry.CompInlined then
  begin
    CompIter(E.Generators[0]);
    PushInlined(Loc, Entry, State);
  end
  else
    EnterScope(Name, stComprehension, Entry, E.LineNo);
  if Kind <> ckGenExp then
  begin
    Op(Loc, BUILDS[Kind], 0);
    if Entry.CompInlined then
      Op(Loc, opSWAP, 2);
  end;
  CompGenerator(Loc, E, 0, 0, Kind, Entry.CompInlined);
  if Entry.CompInlined then
  begin
    PopInlined(Loc, State);
    Exit;
  end;
  if Kind <> ckGenExp then
    Op(Loc, opRETURN_VALUE)
  else
    WrapInStopIterationHandler;
  Co := Assemble(True);
  if TopAwait and IsAsync then
    U.Ste.Coroutine := True;
  MakeClosure(Loc, Co, 0);
  CompIter(E.Generators[0]);
  Op(Loc, opCALL, 0);
  if IsAsync and (Kind <> ckGenExp) then
  begin
    Op(Loc, opGET_AWAITABLE, 0);
    LoadNone(Loc);
    AddYieldFrom(Loc, True);
  end;
end;

{ ---- with ---- }

{ compiler_with_except_finish: what __exit__ gave is on top of the stack }
procedure TCompiler.WithExceptFinish(Cleanup: Integer);
var
  Suppress, Exit_: Integer;
begin
  Suppress := NewLabel;
  Op(NO_LOCATION, opPOP_JUMP_IF_TRUE, Suppress);
  Op(NO_LOCATION, opRERAISE, 2);
  UseLabel(Suppress);
  Op(NO_LOCATION, opPOP_TOP);
  Op(NO_LOCATION, opPOP_BLOCK);
  Op(NO_LOCATION, opPOP_EXCEPT);
  Op(NO_LOCATION, opPOP_TOP);
  Op(NO_LOCATION, opPOP_TOP);
  Exit_ := NewLabel;
  Op(NO_LOCATION, opJUMP, Exit_);
  UseLabel(Cleanup);
  PopExceptAndReraise(NO_LOCATION);
  UseLabel(Exit_);
end;

procedure TCompiler.AsyncWith(S: TSyntaxNode; Place: Integer);
var
  Item: TSyntaxNode;
  Loc: TSourceLocation;
  Block, Final, Exit_, Cleanup: Integer;
begin
  Item := S.Items[Place];
  if IsTopLevelAwait then
    U.Ste.Coroutine := True;
  Block := NewLabel;
  Final := NewLabel;
  Exit_ := NewLabel;
  Cleanup := NewLabel;
  VisitExpr(Item.ContextExpr);
  Loc := LocOf(Item.ContextExpr);
  Op(Loc, opBEFORE_ASYNC_WITH);
  Op(Loc, opGET_AWAITABLE, 1);
  LoadNone(Loc);
  AddYieldFrom(Loc, True);
  Op(Loc, opSETUP_WITH, Final);
  UseLabel(Block);
  PushBlock(Loc, fbAsyncWith, Block, Final);
  if Item.OptionalVars <> nil then
    VisitExpr(Item.OptionalVars)
  else
    Op(Loc, opPOP_TOP);
  if Place = High(S.Items) then
    VisitStmts(S.Body)
  else
    AsyncWith(S, Place + 1);
  PopBlock;
  { the end without an exception }
  Op(Loc, opPOP_BLOCK);
  CallExitWithNones(Loc);
  Op(Loc, opGET_AWAITABLE, 2);
  LoadNone(Loc);
  AddYieldFrom(Loc, True);
  Op(Loc, opPOP_TOP);
  Op(Loc, opJUMP, Exit_);
  { and with one }
  UseLabel(Final);
  Op(Loc, opSETUP_CLEANUP, Cleanup);
  Op(Loc, opPUSH_EXC_INFO);
  Op(Loc, opWITH_EXCEPT_START);
  Op(Loc, opGET_AWAITABLE, 2);
  LoadNone(Loc);
  AddYieldFrom(Loc, True);
  WithExceptFinish(Cleanup);
  UseLabel(Exit_);
end;

procedure TCompiler.WithStmt(S: TSyntaxNode; Place: Integer);
var
  Item: TSyntaxNode;
  Loc: TSourceLocation;
  Block, Final, Exit_, Cleanup: Integer;
begin
  Item := S.Items[Place];
  Block := NewLabel;
  Final := NewLabel;
  Exit_ := NewLabel;
  Cleanup := NewLabel;
  VisitExpr(Item.ContextExpr);
  Loc := LocOf(Item.ContextExpr);
  Op(Loc, opBEFORE_WITH);
  Op(Loc, opSETUP_WITH, Final);
  UseLabel(Block);
  PushBlock(Loc, fbWith, Block, Final);
  if Item.OptionalVars <> nil then
    VisitExpr(Item.OptionalVars)
  else
    Op(Loc, opPOP_TOP);
  if Place = High(S.Items) then
    VisitStmts(S.Body)
  else
    WithStmt(S, Place + 1);
  Op(NO_LOCATION, opPOP_BLOCK);
  PopBlock;
  { the end without an exception }
  CallExitWithNones(Loc);
  Op(Loc, opPOP_TOP);
  Op(Loc, opJUMP, Exit_);
  { and with one }
  UseLabel(Final);
  Op(Loc, opSETUP_CLEANUP, Cleanup);
  Op(Loc, opPUSH_EXC_INFO);
  Op(Loc, opWITH_EXCEPT_START);
  WithExceptFinish(Cleanup);
  UseLabel(Exit_);
end;

{ ---- expressions, in general ---- }

procedure TCompiler.Attribute(E: TSyntaxNode);
const
  CODES: array[TExprContext] of Integer = (opLOAD_ATTR, opSTORE_ATTR,
    opDELETE_ATTR);
var
  Loc: TSourceLocation;
  OpCode: Integer;
begin
  Loc := LocOf(E);
  if (E.Ctx = ecLoad) and CanOptimizeSuperCall(E) then
  begin
    LoadArgsForSuper(E.Value);
    OpCode := opLOAD_ZERO_SUPER_ATTR;
    if Length(E.Value.CallArgs) > 0 then
      OpCode := opLOAD_SUPER_ATTR;
    OpName(Loc, OpCode, U.Meta.Names, E.Ident);
    Op(AttrLocation(Loc, E), opNOP);
    Exit;
  end;
  VisitExpr(E.Value);
  OpName(AttrLocation(Loc, E), CODES[E.Ctx], U.Meta.Names, E.Ident);
end;

procedure TCompiler.VisitExprs(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    VisitExpr(A[I]);
end;

procedure TCompiler.VisitExpr(E: TSyntaxNode);
var
  Loc: TSourceLocation;
begin
  Loc := LocOf(E);
  case E.Kind of
    nkNamedExpr:
      begin
        VisitExpr(E.Value);
        Op(Loc, opCOPY, 1);
        VisitExpr(E.Target);
      end;
    nkBoolOp:
      BoolOp(E);
    nkBinOp:
      begin
        VisitExpr(E.Left);
        VisitExpr(E.Right);
        AddBinary(Loc, E.Op, False);
      end;
    nkUnaryOp:
      begin
        VisitExpr(E.Operand);
        case E.Op of
          noUAdd:
            Op(Loc, opCALL_INTRINSIC_1, INTRINSIC_UNARY_POSITIVE);
          noInvert:
            Op(Loc, opUNARY_INVERT);
          noNot:
            Op(Loc, opUNARY_NOT);
          noUSub:
            Op(Loc, opUNARY_NEGATIVE);
        end;
      end;
    nkLambda:
      Lambda(E);
    nkIfExp:
      IfExp(E);
    nkDict:
      Dict(E);
    nkSet:
      StarUnpack(Loc, E.Elts, 0, opBUILD_SET, opSET_ADD, opSET_UPDATE,
        False);
    nkGeneratorExp:
      Comprehension(E, ckGenExp, '<genexpr>');
    nkListComp:
      Comprehension(E, ckListComp, '<listcomp>');
    nkSetComp:
      Comprehension(E, ckSetComp, '<setcomp>');
    nkDictComp:
      Comprehension(E, ckDictComp, '<dictcomp>');
    nkYield:
      begin
        if E.Value <> nil then
          VisitExpr(E.Value)
        else
          LoadNone(Loc);
        AddYield(Loc);
      end;
    nkYieldFrom:
      begin
        VisitExpr(E.Value);
        Op(Loc, opGET_YIELD_FROM_ITER);
        LoadNone(Loc);
        AddYieldFrom(Loc, False);
      end;
    nkAwait:
      begin
        VisitExpr(E.Value);
        Op(Loc, opGET_AWAITABLE, 0);
        LoadNone(Loc);
        AddYieldFrom(Loc, True);
      end;
    nkCompare:
      Compare(E);
    nkCall:
      Call(E);
    nkConstant:
      LoadConst(Loc, E.Const_);
    nkJoinedStr:
      JoinedStr(E);
    nkFormattedValue:
      FormattedValue(E);
    nkAttribute:
      Attribute(E);
    nkSubscript:
      Subscript(E);
    nkSlice:
      Op(Loc, opBUILD_SLICE, SliceParts(E));
    nkName:
      NameOp(Loc, E.Ident, E.Ctx);
    nkList, nkTuple:
      ListOrTuple(E);
  end;
end;

{ ---- assignments ---- }

{ is_two_element_slice: a[b:c] has instructions of its own }
function IsTwoElementSlice(S: TSyntaxNode): Boolean;
begin
  Result := (S.Kind = nkSlice) and (S.Step = nil);
end;

procedure TCompiler.AugAssign(S: TSyntaxNode);
var
  E: TSyntaxNode;
  Loc: TSourceLocation;
begin
  E := S.Target;
  Loc := LocOf(E);
  { the value is read, and what stands before it is kept for the store }
  case E.Kind of
    nkAttribute:
      begin
        VisitExpr(E.Value);
        Op(Loc, opCOPY, 1);
        Loc := AttrLocation(Loc, E);
        OpName(Loc, opLOAD_ATTR, U.Meta.Names, E.Ident);
      end;
    nkSubscript:
      begin
        VisitExpr(E.Value);
        if IsTwoElementSlice(E.Slice) then
        begin
          SliceParts(E.Slice);
          Op(Loc, opCOPY, 3);
          Op(Loc, opCOPY, 3);
          Op(Loc, opCOPY, 3);
          Op(Loc, opBINARY_SLICE);
        end
        else
        begin
          VisitExpr(E.Slice);
          Op(Loc, opCOPY, 2);
          Op(Loc, opCOPY, 2);
          Op(Loc, opBINARY_SUBSCR);
        end;
      end;
    nkName:
      NameOp(Loc, E.Ident, ecLoad);
  end;
  VisitExpr(S.Value);
  AddBinary(LocOf(S), S.Op, True);
  Loc := LocOf(E);
  case E.Kind of
    nkAttribute:
      begin
        Loc := AttrLocation(Loc, E);
        Op(Loc, opSWAP, 2);
        OpName(Loc, opSTORE_ATTR, U.Meta.Names, E.Ident);
      end;
    nkSubscript:
      if IsTwoElementSlice(E.Slice) then
      begin
        Op(Loc, opSWAP, 4);
        Op(Loc, opSWAP, 3);
        Op(Loc, opSWAP, 2);
        Op(Loc, opSTORE_SLICE);
      end
      else
      begin
        Op(Loc, opSWAP, 3);
        Op(Loc, opSWAP, 2);
        Op(Loc, opSTORE_SUBSCR);
      end;
    nkName:
      NameOp(Loc, E.Ident, ecStore);
  end;
end;

{ check_ann_expr: worked out, but not used }
procedure TCompiler.CheckAnnExpr(E: TSyntaxNode);
begin
  VisitExpr(E);
  Op(LocOf(E), opPOP_TOP);
end;

procedure TCompiler.CheckAnnSubscr(E: TSyntaxNode);
var
  I: Integer;
begin
  { a slice without values }
  case E.Kind of
    nkSlice:
      begin
        if E.Lower <> nil then
          CheckAnnExpr(E.Lower);
        if E.Upper <> nil then
          CheckAnnExpr(E.Upper);
        if E.Step <> nil then
          CheckAnnExpr(E.Step);
      end;
    nkTuple:
      for I := 0 to High(E.Elts) do
        CheckAnnSubscr(E.Elts[I]);
  else
    CheckAnnExpr(E);
  end;
end;

procedure TCompiler.AnnAssign(S: TSyntaxNode);
var
  Loc: TSourceLocation;
  Target: TSyntaxNode;
  Future: Boolean;
begin
  Loc := LocOf(S);
  Target := S.Target;
  Future := (FFlags and Code.CO_FUTURE_ANNOTATIONS) <> 0;
  { the assignment first }
  if S.Value <> nil then
  begin
    VisitExpr(S.Value);
    VisitExpr(Target);
  end;
  case Target.Kind of
    nkName:
      if (S.Number <> 0) and (U.ScopeType in [stModule, stClass]) then
      begin
        { __annotations__[name] = annotation }
        if Future then
          LoadConst(LocOf(S.Annotation),
            PyCodes.ConstStr(PyNodes.ExprAsText(S.Annotation)))
        else
          VisitExpr(S.Annotation);
        OpName(Loc, opLOAD_NAME, U.Meta.Names, '__annotations__');
        LoadConst(Loc, PyCodes.ConstStr(SymTables.MaybeMangle(U.Private_,
          U.Ste, Target.Ident)));
        Op(Loc, opSTORE_SUBSCR);
      end;
    nkAttribute:
      if S.Value = nil then
        CheckAnnExpr(Target.Value);
    nkSubscript:
      if S.Value = nil then
      begin
        CheckAnnExpr(Target.Value);
        CheckAnnSubscr(Target.Slice);
      end;
  end;
  { check_annotation: an annotation that is not stored is worked out too }
  if (S.Number = 0) and (not Future) and
    (U.ScopeType in [stModule, stClass]) then
    CheckAnnExpr(S.Annotation);
end;

{ ---- subscripts ---- }

procedure TCompiler.Subscript(E: TSyntaxNode);
const
  CODES: array[TExprContext] of Integer = (opBINARY_SUBSCR, opSTORE_SUBSCR,
    opDELETE_SUBSCR);
var
  Loc: TSourceLocation;
begin
  Loc := LocOf(E);
  VisitExpr(E.Value);
  if IsTwoElementSlice(E.Slice) and (E.Ctx <> ecDel) then
  begin
    SliceParts(E.Slice);
    if E.Ctx = ecLoad then
      Op(Loc, opBINARY_SLICE)
    else
      Op(Loc, opSTORE_SLICE);
  end
  else
  begin
    VisitExpr(E.Slice);
    Op(Loc, CODES[E.Ctx]);
  end;
end;

{ compiler_slice: the parts on the stack, and how many there are }
function TCompiler.SliceParts(S: TSyntaxNode): Integer;
begin
  Result := 2;
  if S.Lower <> nil then
    VisitExpr(S.Lower)
  else
    LoadNone(LocOf(S));
  if S.Upper <> nil then
    VisitExpr(S.Upper)
  else
    LoadNone(LocOf(S));
  if S.Step <> nil then
  begin
    Inc(Result);
    VisitExpr(S.Step);
  end;
end;

{ ---- match ---- }

{ WILDCARD_CHECK and WILDCARD_STAR_CHECK: "_" and "*_" }
function IsWildcard(P: TSyntaxNode): Boolean;
begin
  Result := (P.Kind = nkMatchAs) and (not P.HasIdent);
end;

function IsWildcardStar(P: TSyntaxNode): Boolean;
begin
  Result := (P.Kind = nkMatchStar) and (not P.HasIdent);
end;

{ labels for failures with up to N values on the stack }
procedure TCompiler.EnsureFailPop(var PC: TPatternContext; N: Integer);
var
  Old, I: Integer;
begin
  Old := Length(PC.FailPop);
  if N < Old then
    Exit;
  SetLength(PC.FailPop, N + 1);
  for I := Old to N do
    PC.FailPop[I] := NewLabel;
end;

procedure TCompiler.JumpToFailPop(const Loc: TSourceLocation;
  var PC: TPatternContext; Code: Integer);
var
  Pops: Integer;
begin
  { what is above the subject has to go }
  Pops := PC.OnTop + Length(PC.Stores);
  EnsureFailPop(PC, Pops);
  Op(Loc, Code, PC.FailPop[Pops]);
end;

{ emit_and_reset_fail_pop: the place where the failures arrive }
procedure TCompiler.ResetFailPop(const Loc: TSourceLocation;
  var PC: TPatternContext);
var
  I: Integer;
begin
  if PC.FailPop = nil then
    Exit;
  for I := High(PC.FailPop) downto 1 do
  begin
    UseLabel(PC.FailPop[I]);
    Op(Loc, opPOP_TOP);
  end;
  UseLabel(PC.FailPop[0]);
  PC.FailPop := nil;
end;

{ the top of the stack goes below Count - 1 other values }
procedure TCompiler.Rotate(const Loc: TSourceLocation; Count: Integer);
var
  I: Integer;
begin
  for I := Count downto 2 do
    Op(Loc, opSWAP, I);
end;

{ pattern_helper_store_name: names are bound only when the whole pattern
  has matched, so the value waits below the others }
procedure TCompiler.StoreName(P: TSyntaxNode; var PC: TPatternContext);
begin
  if not P.HasIdent then
  begin
    Op(LocOf(P), opPOP_TOP);
    Exit;
  end;
  Rotate(LocOf(P), PC.OnTop + Length(PC.Stores) + 1);
  AddTo(PC.Stores, P.Ident);
end;

{ pattern_helper_sequence_unpack }
procedure TCompiler.SequenceUnpack(P: TSyntaxNode;
  var PC: TPatternContext);
var
  I: Integer;
begin
  UnpackTargets(LocOf(P), P.Patterns, nkMatchStar);
  Inc(PC.OnTop, Length(P.Patterns));
  for I := 0 to High(P.Patterns) do
  begin
    Dec(PC.OnTop);
    SubPattern(P.Patterns[I], PC);
  end;
end;

{ pattern_helper_sequence_subscr: with "*_" only the items that count are
  looked at }
procedure TCompiler.SequenceSubscr(P: TSyntaxNode; Star: Integer;
  var PC: TPatternContext);
var
  Loc: TSourceLocation;
  I: Integer;
begin
  Loc := LocOf(P);
  Inc(PC.OnTop);
  for I := 0 to High(P.Patterns) do
  begin
    if IsWildcard(P.Patterns[I]) or (I = Star) then
      Continue;
    Op(Loc, opCOPY, 1);
    if I < Star then
      LoadConst(Loc, PyCodes.ConstInt(I))
    else
    begin
      { from the end }
      Op(Loc, opGET_LEN);
      LoadConst(Loc, PyCodes.ConstInt(Length(P.Patterns) - I));
      AddBinary(Loc, noSub, False);
    end;
    Op(Loc, opBINARY_SUBSCR);
    SubPattern(P.Patterns[I], PC);
  end;
  Dec(PC.OnTop);
  Op(Loc, opPOP_TOP);
end;

procedure TCompiler.SubPattern(P: TSyntaxNode; var PC: TPatternContext);
var
  Old: Boolean;
begin
  Old := PC.AllowIrrefutable;
  PC.AllowIrrefutable := True;
  Pattern(P, PC);
  PC.AllowIrrefutable := Old;
end;

procedure TCompiler.PatternAs(P: TSyntaxNode; var PC: TPatternContext);
begin
  if P.Pattern = nil then
  begin
    StoreName(P, PC);
    Exit;
  end;
  { a copy for the name is needed after the pattern }
  Inc(PC.OnTop);
  Op(LocOf(P), opCOPY, 1);
  Pattern(P.Pattern, PC);
  Dec(PC.OnTop);
  StoreName(P, PC);
end;

procedure TCompiler.PatternClass(P: TSyntaxNode; var PC: TPatternContext);
var
  Loc: TSourceLocation;
  NArgs, NAttrs, I: Integer;
  Sub: TSyntaxNode;
begin
  Loc := LocOf(P);
  NArgs := Length(P.Patterns);
  NAttrs := Length(P.KwdPatterns);
  VisitExpr(P.Cls);
  LoadConst(Loc, PyCodes.ConstStrTuple(P.Idents));
  Op(Loc, opMATCH_CLASS, NArgs);
  Op(Loc, opCOPY, 1);
  LoadNone(Loc);
  Op(Loc, opIS_OP, 1);
  { the tuple of the attributes is on top now }
  Inc(PC.OnTop);
  JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  Op(Loc, opUNPACK_SEQUENCE, NArgs + NAttrs);
  Inc(PC.OnTop, NArgs + NAttrs - 1);
  for I := 0 to NArgs + NAttrs - 1 do
  begin
    Dec(PC.OnTop);
    if I < NArgs then
      Sub := P.Patterns[I]
    else
      Sub := P.KwdPatterns[I - NArgs];
    if IsWildcard(Sub) then
      Op(Loc, opPOP_TOP)
    else
      SubPattern(Sub, PC);
  end;
end;

procedure TCompiler.PatternMapping(P: TSyntaxNode;
  var PC: TPatternContext);
var
  Loc: TSourceLocation;
  Size, I: Integer;
begin
  Loc := LocOf(P);
  Size := Length(P.Keys);
  { the subject stays on top }
  Inc(PC.OnTop);
  Op(Loc, opMATCH_MAPPING);
  JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  if (Size = 0) and (not P.HasIdent) then
  begin
    { a mapping is all that is asked for }
    Dec(PC.OnTop);
    Op(Loc, opPOP_TOP);
    Exit;
  end;
  if Size > 0 then
  begin
    Op(Loc, opGET_LEN);
    LoadConst(Loc, PyCodes.ConstInt(Size));
    AddCompare(Loc, noGtE);
    JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  end;
  VisitExprs(P.Keys);
  { a tuple of the keys, and then one of the values }
  Op(Loc, opBUILD_TUPLE, Size);
  Op(Loc, opMATCH_KEYS);
  Inc(PC.OnTop, 2);
  Op(Loc, opCOPY, 1);
  LoadNone(Loc);
  Op(Loc, opIS_OP, 1);
  JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  Op(Loc, opUNPACK_SEQUENCE, Size);
  Inc(PC.OnTop, Size - 1);
  for I := 0 to Size - 1 do
  begin
    Dec(PC.OnTop);
    SubPattern(P.Patterns[I], PC);
  end;
  Dec(PC.OnTop, 2);
  if P.HasIdent then
  begin
    { **rest is a copy of the subject without the keys }
    Op(Loc, opBUILD_MAP, 0);
    Op(Loc, opSWAP, 3);
    Op(Loc, opDICT_UPDATE, 2);
    Op(Loc, opUNPACK_SEQUENCE, Size);
    for I := Size downto 1 do
    begin
      Op(Loc, opCOPY, 1 + I);
      Op(Loc, opSWAP, 2);
      Op(Loc, opDELETE_SUBSCR);
    end;
    StoreName(P, PC);
  end
  else
  begin
    { the keys and the subject }
    Op(Loc, opPOP_TOP);
    Op(Loc, opPOP_TOP);
  end;
end;

procedure TCompiler.PatternOr(P: TSyntaxNode; var PC: TPatternContext);
var
  End_, I, J, IControl, IStores, Rotations, NStores, NRots: Integer;
  Old: TPatternContext;
  Control, Rotated: TStringArray;
  Alt: TSyntaxNode;
begin
  End_ := NewLabel;
  Old := PC;
  Control := nil;
  for I := 0 to High(P.Patterns) do
  begin
    Alt := P.Patterns[I];
    { each alternative starts anew }
    PC.Stores := nil;
    PC.AllowIrrefutable := (I = High(P.Patterns)) and Old.AllowIrrefutable;
    PC.FailPop := nil;
    PC.OnTop := 0;
    Op(LocOf(Alt), opCOPY, 1);
    Pattern(Alt, PC);
    NStores := Length(PC.Stores);
    if I = 0 then
      { the others must bind the same names }
      Control := Copy(PC.Stores)
    else
      for IControl := NStores - 1 downto 0 do
      begin
        { and they must be on the stack in the same order }
        IStores := 0;
        while PC.Stores[IStores] <> Control[IControl] do
          Inc(IStores);
        if IControl = IStores then
          Continue;
        Rotations := IStores + 1;
        Rotated := Copy(PC.Stores, 0, Rotations);
        Delete(PC.Stores, 0, Rotations);
        Insert(Rotated, PC.Stores, IControl - IStores);
        for J := 1 to Rotations do
          Rotate(LocOf(Alt), IControl + 1);
      end;
    Op(LocOf(Alt), opJUMP, End_);
    ResetFailPop(LocOf(Alt), PC);
  end;
  PC := Old;
  { none of them has matched }
  Op(LocOf(P), opPOP_TOP);
  JumpToFailPop(LocOf(P), PC, opJUMP);
  UseLabel(End_);
  { the new names go below what is on top, above those bound before }
  NStores := Length(Control);
  NRots := NStores + 1 + PC.OnTop + Length(PC.Stores);
  for I := 0 to NStores - 1 do
  begin
    Rotate(LocOf(P), NRots);
    AddTo(PC.Stores, Control[I]);
  end;
  { the copy of the subject }
  Op(LocOf(P), opPOP_TOP);
end;

procedure TCompiler.PatternSequence(P: TSyntaxNode;
  var PC: TPatternContext);
var
  Loc: TSourceLocation;
  Size, Star, I: Integer;
  OnlyWildcard, StarWildcard: Boolean;
begin
  Loc := LocOf(P);
  Size := Length(P.Patterns);
  Star := -1;
  OnlyWildcard := True;
  StarWildcard := False;
  for I := 0 to Size - 1 do
    if P.Patterns[I].Kind = nkMatchStar then
    begin
      StarWildcard := IsWildcardStar(P.Patterns[I]);
      OnlyWildcard := OnlyWildcard and StarWildcard;
      Star := I;
    end
    else
      OnlyWildcard := OnlyWildcard and IsWildcard(P.Patterns[I]);
  { the subject stays on top }
  Inc(PC.OnTop);
  Op(Loc, opMATCH_SEQUENCE);
  JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  if Star < 0 then
  begin
    { len(subject) == size }
    Op(Loc, opGET_LEN);
    LoadConst(Loc, PyCodes.ConstInt(Size));
    AddCompare(Loc, noEq);
    JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  end
  else if Size > 1 then
  begin
    { the star can be empty }
    Op(Loc, opGET_LEN);
    LoadConst(Loc, PyCodes.ConstInt(Size - 1));
    AddCompare(Loc, noGtE);
    JumpToFailPop(Loc, PC, opPOP_JUMP_IF_FALSE);
  end;
  Dec(PC.OnTop);
  if OnlyWildcard then
    { [_, _] and the like: the length is all that matters }
    Op(Loc, opPOP_TOP)
  else if StarWildcard then
    SequenceSubscr(P, Star, PC)
  else
    SequenceUnpack(P, PC);
end;

procedure TCompiler.Pattern(P: TSyntaxNode; var PC: TPatternContext);
begin
  case P.Kind of
    nkMatchValue:
      begin
        VisitExpr(P.Value);
        AddCompare(LocOf(P), noEq);
        JumpToFailPop(LocOf(P), PC, opPOP_JUMP_IF_FALSE);
      end;
    nkMatchSingleton:
      begin
        LoadConst(LocOf(P), P.Const_);
        AddCompare(LocOf(P), noIs);
        JumpToFailPop(LocOf(P), PC, opPOP_JUMP_IF_FALSE);
      end;
    nkMatchSequence:
      PatternSequence(P, PC);
    nkMatchMapping:
      PatternMapping(P, PC);
    nkMatchClass:
      PatternClass(P, PC);
    nkMatchStar:
      StoreName(P, PC);
    nkMatchAs:
      PatternAs(P, PC);
    nkMatchOr:
      PatternOr(P, PC);
  end;
end;

procedure TCompiler.MatchStmt(S: TSyntaxNode);
var
  End_, I, N, Last: Integer;
  M: TSyntaxNode;
  Loc: TSourceLocation;
  HasDefault: Boolean;
  PC: TPatternContext;
begin
  VisitExpr(S.Subject);
  End_ := NewLabel;
  M := S.Cases[High(S.Cases)];
  HasDefault := IsWildcard(M.Pattern) and (Length(S.Cases) > 1);
  Last := High(S.Cases) - Ord(HasDefault);
  for I := 0 to Last do
  begin
    M := S.Cases[I];
    Loc := LocOf(M.Pattern);
    { only the last case can use the subject itself }
    if I <> Last then
      Op(Loc, opCOPY, 1);
    PC := Default(TPatternContext);
    PC.AllowIrrefutable := (M.Guard <> nil) or (I = High(S.Cases));
    Pattern(M.Pattern, PC);
    { it has matched: bind the names }
    for N := 0 to High(PC.Stores) do
      NameOp(Loc, PC.Stores[N], ecStore);
    if M.Guard <> nil then
    begin
      EnsureFailPop(PC, 0);
      JumpIf(Loc, M.Guard, PC.FailPop[0], False);
    end;
    { no more need for the subject }
    if I <> Last then
      Op(Loc, opPOP_TOP);
    VisitStmts(M.Body);
    Op(NO_LOCATION, opJUMP, End_);
    { the names were taken off the stack }
    PC.Stores := nil;
    ResetFailPop(Loc, PC);
  end;
  if HasDefault then
  begin
    { "case _" at the end }
    M := S.Cases[High(S.Cases)];
    Loc := LocOf(M.Pattern);
    Op(Loc, opNOP);
    if M.Guard <> nil then
      JumpIf(Loc, M.Guard, End_, False);
    VisitStmts(M.Body);
  end;
  UseLabel(End_);
end;

{ ---- compile() ---- }

function CompileTree(const Tree: TJsonValue; const Filename: string;
  Flags: Integer; Optimize: Integer): TPyCode;
var
  C: TCompiler;
begin
  if Optimize < 0 then
    Optimize := 0;
  C := TCompiler.Create(AstOpt.AstOptimize(Tree,
    (Flags and Code.CO_FUTURE_ANNOTATIONS) <> 0, Optimize), Filename, Flags,
    Optimize);
  try
    Result := C.Module;
  finally
    C.Free;
  end;
end;

function CompileCode(const Source, Filename, Mode: string; Flags: Integer;
  Optimize: Integer): TPyCode;
var
  Checked: TCodeObject;
begin
  Checked := Code.CompileSource(Source, Filename, Mode, Flags);
  try
    Result := CompileTree(Checked.Tree, Filename, Checked.Flags or
      (Flags and Code.PyCF_ALLOW_TOP_LEVEL_AWAIT), Optimize);
  finally
    Checked.Free;
  end;
end;

function CompileBytes(const Source: RawByteString; const Filename: string;
  const Mode: string; Flags: Integer; Optimize: Integer): TPyCode;
begin
  Result := CompileCode(SourceText.ReadSource(Source, Filename, Mode, Flags),
    Filename, Mode, Flags, Optimize);
end;

end.
