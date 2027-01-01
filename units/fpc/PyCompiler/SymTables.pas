unit SymTables;

{ SymTables - the symbol table of Python's compiler.

  A translation of Python/symtable.c (CPython v3.12.13), in source order:
  the first walk over the tree collects the names of each block, and the
  analysis then decides for each name whether it is local, global, free or
  a cell, and which comprehensions run inside of the block around them.

  Adaptations:
  - The SyntaxErrors of symtable.c are not here: PyCompiler lets the Code
    unit check the tree first, which raises them. So is the limit of the
    depth of the recursion.
  - A block is found from its node, TSyntaxNode.Block and TypeParamsBlock,
    where CPython has a dict with the address of the node as the key.
  - A set of names keeps the order in which the names came, so the names
    that a block only hands on come in that order in its symbols, and not
    in the order of their hashes. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyNodes;

const
  { the flags of a symbol: Include/internal/pycore_symtable.h }
  DEF_GLOBAL = 1;          { global stmt }
  DEF_LOCAL = 2;           { assignment in code block }
  DEF_PARAM = 4;           { formal parameter }
  DEF_NONLOCAL = 8;        { nonlocal stmt }
  DEF_USE = 16;            { name is used: USE in CPython }
  DEF_FREE = 32;           { name used but not defined in nested block }
  DEF_FREE_CLASS = 64;     { free variable from class's method }
  DEF_IMPORT = 128;        { assignment occurred via import }
  DEF_ANNOT = 256;         { this name is annotated }
  DEF_COMP_ITER = 512;     { the iteration variable of a comprehension }
  DEF_TYPE_PARAM = 1024;   { this name is a type parameter }
  DEF_COMP_CELL = 2048;    { a cell in an inlined comprehension }
  DEF_BOUND = DEF_LOCAL or DEF_PARAM or DEF_IMPORT;

  { the scope of a symbol is above its flags }
  SCOPE_OFFSET = 12;
  SCOPE_MASK = DEF_GLOBAL or DEF_LOCAL or DEF_PARAM or DEF_NONLOCAL;
  SCOPE_LOCAL = 1;
  SCOPE_GLOBAL_EXPLICIT = 2;
  SCOPE_GLOBAL_IMPLICIT = 3;
  SCOPE_FREE = 4;
  SCOPE_CELL = 5;

type
  { names with a number for each, in the order in which they came: a dict or
    a set of Python }
  TNameDict = class
  private
    FNames: TStringArray;
    FValues: array of Integer;
    { the names that were taken out }
    FGone: array of Boolean;
    FUsed, FCount: Integer;
    { the place of a name in FNames plus 1, or 0 }
    FTable: array of Integer;
    function SlotOf(const Name: string): Integer;
    procedure Grow;
    function GetName(I: Integer): string;
    function GetValue(I: Integer): Integer;
    procedure SetValue(I: Integer; V: Integer);
  public
    { the place of a name, or -1 }
    function IndexOf(const Name: string): Integer;
    function Has(const Name: string): Boolean;
    { the number of a name, or Default }
    function Get(const Name: string; Default: Integer = 0): Integer;
    procedure Put(const Name: string; Value: Integer);
    { a set: Discard tells whether the name was there }
    procedure Include(const Name: string);
    function Discard(const Name: string): Boolean;
    procedure IncludeAll(Other: TNameDict);
    { compile.c's dict_add_o: the number of a name, which is a new one if the
      name is not there }
    function AddNumbered(const Name: string): Integer;
    { the names in their order }
    function ToArray: TStringArray;
    { how many names there are }
    property Count: Integer read FCount;
    { the places go to Used - 1; those of names taken out are skipped with
      Gone }
    property Used: Integer read FUsed;
    function Gone(I: Integer): Boolean;
    property Names[I: Integer]: string read GetName;
    property Values[I: Integer]: Integer read GetValue write SetValue;
  end;

  TBlockType = (btFunction, btClass, btModule, btAnnotation,
    btTypeVarBound, btTypeAlias, btTypeParam);
  TComprehensionType = (ctNone, ctList, ctDict, ctSet, ctGenerator);

  TSymbolTable = class;
  TSymbolBlock = class;
  TSymbolBlocks = array of TSymbolBlock;

  { PySTEntryObject }
  TSymbolBlock = class
  public
    Name: string;
    { the names and their flags }
    Symbols: TNameDict;
    { the parameters }
    VarNames: TStringArray;
    { the blocks inside of this one }
    Children: TSymbolBlocks;
    { the type parameters of a class, which are mangled; nil if it does not
      matter whether a name is one }
    MangledNames: TNameDict;
    BlockType: TBlockType;
    Nested: Boolean;
    { there are free variables, here or in a block inside }
    Free_, ChildFree: Boolean;
    Generator, Coroutine: Boolean;
    Comprehension: TComprehensionType;
    VarArgs, VarKeywords: Boolean;
    ReturnsValue: Boolean;
    { a class that needs the cells __class__ and __classdict__ }
    NeedsClassClosure, NeedsClassDict: Boolean;
    { a comprehension that runs inside of the block around it }
    CompInlined: Boolean;
    CompIterTarget: Boolean;
    CanSeeClassScope: Boolean;
    CompIterExpr: Integer;
    LineNo, ColOffset, EndLineNo, EndColOffset: Integer;
    constructor Create;
    destructor Destroy; override;
    { _PyST_GetSymbol and _PyST_GetScope }
    function GetSymbol(const AName: string): Integer;
    function GetScope(const AName: string): Integer;
    { _PyST_IsFunctionLike }
    function IsFunctionLike: Boolean;
  end;

  { struct symtable }
  TSymbolTable = class
  private
    FBlocks: TFPList; { all of them }
    FSets: TFPList;
    FStack: TSymbolBlocks;
    FCur, FTop: TSymbolBlock;
    FPrivate: string;
    FFutureAnnotations: Boolean;
    function NewBlock(const Name: string; BlockType: TBlockType;
      Loc: TSyntaxNode): TSymbolBlock;
    procedure EnterBlock(const Name: string; BlockType: TBlockType;
      Loc: TSyntaxNode);
    procedure ExitBlock;
    procedure AddDefHelper(const Name: string; Flag: Integer;
      Ste: TSymbolBlock);
    procedure AddDef(const Name: string; Flag: Integer);
    procedure EnterTypeParamBlock(S: TSyntaxNode; HasDefaults,
      HasKwDefaults: Boolean);
    procedure VisitStmts(const A: TSyntaxNodes);
    procedure VisitExprs(const A: TSyntaxNodes);
    procedure VisitFunction(S: TSyntaxNode);
    procedure VisitClass(S: TSyntaxNode);
    procedure VisitTypeAlias(S: TSyntaxNode);
    procedure VisitStmt(S: TSyntaxNode);
    procedure ExtendNamedExprScope(E: TSyntaxNode);
    procedure VisitExpr(E: TSyntaxNode);
    procedure VisitTypeParams(const A: TSyntaxNodes);
    procedure VisitPattern(P: TSyntaxNode);
    procedure VisitPatterns(const A: TSyntaxNodes);
    procedure VisitParams(const A: TSyntaxNodes);
    procedure VisitAnnotation(E: TSyntaxNode);
    procedure VisitArgAnnotations(const A: TSyntaxNodes);
    procedure VisitAnnotations(S: TSyntaxNode);
    procedure VisitArguments(A: TSyntaxNode);
    procedure VisitHandlers(const A: TSyntaxNodes);
    procedure VisitAliases(const A: TSyntaxNodes);
    procedure VisitComprehension(E: TSyntaxNode; Kind: TComprehensionType;
      const ScopeName: string);
    { the analysis }
    procedure AnalyzeName(Ste: TSymbolBlock; Scopes: TNameDict;
      const Name: string; Flags: Integer; Bound, Local, FreeNames, Global,
      TypeParams: TNameDict; ClassEntry: TSymbolBlock);
    procedure InlineComprehension(Ste, Comp: TSymbolBlock; Scopes, CompFree,
      InlinedCells: TNameDict);
    procedure AnalyzeBlock(Ste: TSymbolBlock; Bound, FreeNames, Global,
      TypeParams: TNameDict; ClassEntry: TSymbolBlock);
  public
    { _PySymtable_Build }
    constructor Create(Tree: TSyntaxTree; FutureAnnotations: Boolean);
    destructor Destroy; override;
    property Top: TSymbolBlock read FTop;
  end;

{ _Py_Mangle: __name in a class is _Class__name; Private_ is '' outside of
  a class }
function Mangle(const Private_, Ident: string): string;
{ _Py_MaybeMangle }
function MaybeMangle(const Private_: string; Ste: TSymbolBlock;
  const Name: string): string;

implementation

{ ---- TNameDict ---- }

{$PUSH}{$Q-}{$R-}
function HashOf(const S: string): LongWord;
var
  I: Integer;
begin
  { FNV-1a }
  Result := 2166136261;
  for I := 1 to Length(S) do
    Result := (Result xor Ord(S[I])) * 16777619;
end;
{$POP}

{ the slot in FTable of a name, or the empty slot where it would go }
function TNameDict.SlotOf(const Name: string): Integer;
var
  Mask: Integer;
begin
  Mask := High(FTable);
  Result := Integer(HashOf(Name) and LongWord(Mask));
  while (FTable[Result] <> 0) and (FNames[FTable[Result] - 1] <> Name) do
    Result := (Result + 1) and Mask;
end;

procedure TNameDict.Grow;
var
  I, N: Integer;
begin
  N := 2 * Length(FNames);
  if N = 0 then
    N := 8;
  SetLength(FNames, N);
  SetLength(FValues, N);
  SetLength(FGone, N);
  { half of the table stays empty; a name keeps its slot when it goes }
  FTable := nil;
  SetLength(FTable, 2 * N);
  for I := 0 to FUsed - 1 do
    FTable[SlotOf(FNames[I])] := I + 1;
end;

function TNameDict.IndexOf(const Name: string): Integer;
begin
  Result := -1;
  if FCount = 0 then
    Exit;
  Result := FTable[SlotOf(Name)] - 1;
  if (Result >= 0) and FGone[Result] then
    Result := -1;
end;

function TNameDict.Has(const Name: string): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TNameDict.Get(const Name: string; Default: Integer): Integer;
var
  I: Integer;
begin
  Result := Default;
  I := IndexOf(Name);
  if I >= 0 then
    Result := FValues[I];
end;

procedure TNameDict.Put(const Name: string; Value: Integer);
var
  S, I: Integer;
begin
  if FUsed = Length(FNames) then
    Grow;
  S := SlotOf(Name);
  I := FTable[S] - 1;
  if I < 0 then
  begin
    I := FUsed;
    Inc(FUsed);
    FTable[S] := FUsed;
    FNames[I] := Name;
    Inc(FCount);
  end
  else if FGone[I] then
  begin
    FGone[I] := False;
    Inc(FCount);
  end;
  FValues[I] := Value;
end;

procedure TNameDict.Include(const Name: string);
begin
  Put(Name, 0);
end;

function TNameDict.Discard(const Name: string): Boolean;
var
  I: Integer;
begin
  I := IndexOf(Name);
  Result := I >= 0;
  if Result then
  begin
    FGone[I] := True;
    Dec(FCount);
  end;
end;

procedure TNameDict.IncludeAll(Other: TNameDict);
var
  I: Integer;
begin
  for I := 0 to Other.FUsed - 1 do
    if not Other.FGone[I] then
      Put(Other.FNames[I], 0);
end;

function TNameDict.AddNumbered(const Name: string): Integer;
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I >= 0 then
    Exit(FValues[I]);
  Result := FCount;
  Put(Name, Result);
end;

function TNameDict.ToArray: TStringArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, FCount);
  N := 0;
  for I := 0 to FUsed - 1 do
    if not FGone[I] then
    begin
      Result[N] := FNames[I];
      Inc(N);
    end;
end;

function TNameDict.Gone(I: Integer): Boolean;
begin
  Result := FGone[I];
end;

function TNameDict.GetName(I: Integer): string;
begin
  Result := FNames[I];
end;

function TNameDict.GetValue(I: Integer): Integer;
begin
  Result := FValues[I];
end;

procedure TNameDict.SetValue(I: Integer; V: Integer);
begin
  FValues[I] := V;
end;

{ ---- TSymbolBlock ---- }

constructor TSymbolBlock.Create;
begin
  inherited Create;
  Symbols := TNameDict.Create;
end;

destructor TSymbolBlock.Destroy;
begin
  Symbols.Free;
  inherited Destroy;
end;

function TSymbolBlock.GetSymbol(const AName: string): Integer;
begin
  Result := Symbols.Get(AName);
end;

function TSymbolBlock.GetScope(const AName: string): Integer;
begin
  Result := (GetSymbol(AName) shr SCOPE_OFFSET) and SCOPE_MASK;
end;

function TSymbolBlock.IsFunctionLike: Boolean;
begin
  Result := BlockType in [btFunction, btTypeVarBound, btTypeAlias,
    btTypeParam];
end;

{ ---- the analysis ---- }

{ analyze_name: the scope of a name in the block Ste. Bound are the names
  bound in the blocks around it, nil at the level of the module }
procedure TSymbolTable.AnalyzeName(Ste: TSymbolBlock; Scopes: TNameDict;
  const Name: string; Flags: Integer; Bound, Local, FreeNames, Global,
  TypeParams: TNameDict; ClassEntry: TSymbolBlock);
var
  ClassFlags: Integer;
begin
  { global x }
  if (Flags and DEF_GLOBAL) <> 0 then
  begin
    Scopes.Put(Name, SCOPE_GLOBAL_EXPLICIT);
    Global.Include(Name);
    if Bound <> nil then
      Bound.Discard(Name);
    Exit;
  end;
  { nonlocal x }
  if (Flags and DEF_NONLOCAL) <> 0 then
  begin
    Scopes.Put(Name, SCOPE_FREE);
    Ste.Free_ := True;
    FreeNames.Include(Name);
    Exit;
  end;
  { bound in this block }
  if (Flags and DEF_BOUND) <> 0 then
  begin
    Scopes.Put(Name, SCOPE_LOCAL);
    Local.Include(Name);
    Global.Discard(Name);
    if (Flags and DEF_TYPE_PARAM) <> 0 then
      TypeParams.Include(Name)
    else
      TypeParams.Discard(Name);
    Exit;
  end;
  { an annotation scope in a class looks into the class first }
  if ClassEntry <> nil then
  begin
    ClassFlags := ClassEntry.GetSymbol(Name);
    if (ClassFlags and DEF_GLOBAL) <> 0 then
    begin
      Scopes.Put(Name, SCOPE_GLOBAL_EXPLICIT);
      Exit;
    end;
    if ((ClassFlags and DEF_BOUND) <> 0) and
      ((ClassFlags and DEF_NONLOCAL) = 0) then
    begin
      Scopes.Put(Name, SCOPE_GLOBAL_IMPLICIT);
      Exit;
    end;
  end;
  { bound in a block around this one }
  if (Bound <> nil) and Bound.Has(Name) then
  begin
    Scopes.Put(Name, SCOPE_FREE);
    Ste.Free_ := True;
    FreeNames.Include(Name);
    Exit;
  end;
  { a global statement in a block around, or nothing at all }
  if (Global = nil) or (not Global.Has(Name)) then
    if Ste.Nested then
      Ste.Free_ := True;
  Scopes.Put(Name, SCOPE_GLOBAL_IMPLICIT);
end;

function IsFreeInAnyChild(Entry: TSymbolBlock; const Key: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Entry.Children) do
    if Entry.Children[I].GetScope(Key) = SCOPE_FREE then
      Exit(True);
  Result := False;
end;

{ inline_comprehension: the names of a comprehension join those of the
  block that it runs in }
procedure TSymbolTable.InlineComprehension(Ste, Comp: TSymbolBlock;
  Scopes, CompFree, InlinedCells: TNameDict);
var
  I, CompFlags, Scope, OnlyFlags: Integer;
  K: string;
begin
  for I := 0 to Comp.Symbols.Used - 1 do
  begin
    K := Comp.Symbols.Names[I];
    { the parameter of a comprehension, its first iterable, goes }
    CompFlags := Comp.Symbols.Values[I];
    if (CompFlags and DEF_PARAM) <> 0 then
      Continue;
    Scope := (CompFlags shr SCOPE_OFFSET) and SCOPE_MASK;
    OnlyFlags := CompFlags and ((1 shl SCOPE_OFFSET) - 1);
    if (Scope = SCOPE_CELL) or ((OnlyFlags and DEF_COMP_CELL) <> 0) then
      InlinedCells.Include(K);
    { __class__ is no free variable right in a class }
    if (Scope = SCOPE_FREE) and (Ste.BlockType = btClass) and
      (K = '__class__') then
    begin
      Scope := SCOPE_GLOBAL_IMPLICIT;
      CompFree.Discard(K);
    end;
    if not Ste.Symbols.Has(K) then
    begin
      { a name that the block does not have gets its scope from here }
      Ste.Symbols.Put(K, OnlyFlags);
      Scopes.Put(K, Scope);
    end
    else if ((Ste.Symbols.Get(K) and DEF_BOUND) <> 0) and
      (not IsFreeInAnyChild(Comp, K)) and (Ste.BlockType <> btClass) then
      { a free variable of the comprehension that is a local of the block:
        no cell is needed for it }
      CompFree.Discard(K);
  end;
  Comp.Free_ := CompFree.Count > 0;
end;

{ analyze_cells: a local that is free in a block inside is a cell }
procedure AnalyzeCells(Scopes, FreeNames, InlinedCells: TNameDict);
var
  I: Integer;
  Name: string;
begin
  for I := 0 to Scopes.Used - 1 do
  begin
    if Scopes.Values[I] <> SCOPE_LOCAL then
      Continue;
    Name := Scopes.Names[I];
    if (not FreeNames.Has(Name)) and (not InlinedCells.Has(Name)) then
      Continue;
    Scopes.Values[I] := SCOPE_CELL;
    FreeNames.Discard(Name);
  end;
end;

{ drop_class_free }
procedure DropClassFree(Ste: TSymbolBlock; Free: TNameDict);
begin
  if Free.Discard('__class__') then
    Ste.NeedsClassClosure := True;
  if Free.Discard('__classdict__') then
    Ste.NeedsClassDict := True;
end;

{ update_symbols: write the scopes into the flags of the names, and add the
  free variables of the blocks inside }
procedure UpdateSymbols(Symbols, Scopes, Bound, Free,
  InlinedCells: TNameDict; ClassFlag: Boolean);
var
  I, Flags: Integer;
  Name: string;
begin
  for I := 0 to Symbols.Used - 1 do
  begin
    Name := Symbols.Names[I];
    Flags := Symbols.Values[I];
    if InlinedCells.Has(Name) then
      Flags := Flags or DEF_COMP_CELL;
    Symbols.Values[I] := Flags or (Scopes.Get(Name) shl SCOPE_OFFSET);
  end;
  for I := 0 to Free.Used - 1 do
  begin
    if Free.Gone(I) then
      Continue;
    Name := Free.Names[I];
    if Symbols.Has(Name) then
    begin
      { a name of a class that is also free in a method }
      if ClassFlag then
        Symbols.Put(Name, Symbols.Get(Name) or DEF_FREE_CLASS);
      Continue;
    end;
    { a name that is bound nowhere around is a global }
    if (Bound <> nil) and (not Bound.Has(Name)) then
      Continue;
    Symbols.Put(Name, SCOPE_FREE shl SCOPE_OFFSET);
  end;
end;

{ analyze_block: the scopes of all names of a block and of the blocks
  inside. Bound and Global come from the blocks around; the free variables
  found go into Free }
procedure TSymbolTable.AnalyzeBlock(Ste: TSymbolBlock; Bound, FreeNames, Global,
  TypeParams: TNameDict; ClassEntry: TSymbolBlock);
var
  Local, Scopes, NewBound, NewGlobal, NewFree, InlinedCells: TNameDict;
  ChildBound, ChildFree, ChildGlobal, ChildTypeParams: TNameDict;
  I, J, N: Integer;
  Entry, NewClassEntry: TSymbolBlock;
  InlineComp: Boolean;
  All: TSymbolBlocks;
begin
  Local := TNameDict.Create;
  Scopes := TNameDict.Create;
  NewBound := TNameDict.Create;
  NewGlobal := TNameDict.Create;
  NewFree := TNameDict.Create;
  InlinedCells := TNameDict.Create;
  try
    { the names of a class are not seen by the blocks inside of it }
    if Ste.BlockType = btClass then
    begin
      NewGlobal.IncludeAll(Global);
      if Bound <> nil then
        NewBound.IncludeAll(Bound);
    end;
    for I := 0 to Ste.Symbols.Used - 1 do
      AnalyzeName(Ste, Scopes, Ste.Symbols.Names[I], Ste.Symbols.Values[I],
        Bound, Local, FreeNames, Global, TypeParams, ClassEntry);
    if Ste.BlockType <> btClass then
    begin
      if Ste.IsFunctionLike then
        NewBound.IncludeAll(Local);
      if Bound <> nil then
        NewBound.IncludeAll(Bound);
      NewGlobal.IncludeAll(Global);
    end
    else
    begin
      NewBound.Include('__class__');
      NewBound.Include('__classdict__');
    end;
    { the blocks inside }
    for I := 0 to High(Ste.Children) do
    begin
      Entry := Ste.Children[I];
      NewClassEntry := nil;
      if Entry.CanSeeClassScope then
        if Ste.BlockType = btClass then
          NewClassEntry := Ste
        else
          NewClassEntry := ClassEntry;
      { a generator expression is the only comprehension that keeps its own
        frame }
      InlineComp := (Entry.Comprehension <> ctNone) and
        (not Entry.Generator);
      { analyze_child_block: each block inside gets copies of the sets, so
        that the next one is not disturbed }
      ChildBound := TNameDict.Create;
      ChildFree := TNameDict.Create;
      ChildGlobal := TNameDict.Create;
      ChildTypeParams := TNameDict.Create;
      try
        ChildBound.IncludeAll(NewBound);
        ChildFree.IncludeAll(NewFree);
        ChildGlobal.IncludeAll(NewGlobal);
        ChildTypeParams.IncludeAll(TypeParams);
        AnalyzeBlock(Entry, ChildBound, ChildFree, ChildGlobal,
          ChildTypeParams, NewClassEntry);
        if InlineComp then
        begin
          InlineComprehension(Ste, Entry, Scopes, ChildFree, InlinedCells);
          Entry.CompInlined := True;
        end;
        NewFree.IncludeAll(ChildFree);
      finally
        ChildBound.Free;
        ChildFree.Free;
        ChildGlobal.Free;
        ChildTypeParams.Free;
      end;
      if Entry.Free_ or Entry.ChildFree then
        Ste.ChildFree := True;
    end;
    { the blocks inside of an inlined comprehension take its place }
    All := nil;
    for I := 0 to High(Ste.Children) do
    begin
      Entry := Ste.Children[I];
      N := Length(All);
      if Entry.CompInlined then
      begin
        SetLength(All, N + Length(Entry.Children));
        for J := 0 to High(Entry.Children) do
          All[N + J] := Entry.Children[J];
      end
      else
      begin
        SetLength(All, N + 1);
        All[N] := Entry;
      end;
    end;
    Ste.Children := All;
    if Ste.IsFunctionLike then
      AnalyzeCells(Scopes, NewFree, InlinedCells)
    else if Ste.BlockType = btClass then
      DropClassFree(Ste, NewFree);
    UpdateSymbols(Ste.Symbols, Scopes, Bound, NewFree, InlinedCells,
      (Ste.BlockType = btClass) or Ste.CanSeeClassScope);
    FreeNames.IncludeAll(NewFree);
  finally
    Local.Free;
    Scopes.Free;
    NewBound.Free;
    NewGlobal.Free;
    NewFree.Free;
    InlinedCells.Free;
  end;
end;

{ ---- the blocks ---- }

{ ste_new }
function TSymbolTable.NewBlock(const Name: string; BlockType: TBlockType;
  Loc: TSyntaxNode): TSymbolBlock;
begin
  Result := TSymbolBlock.Create;
  FBlocks.Add(Result);
  Result.Name := Name;
  Result.BlockType := BlockType;
  if BlockType <> btModule then
  begin
    Result.LineNo := Loc.LineNo;
    Result.ColOffset := Loc.ColOffset;
    Result.EndLineNo := Loc.EndLineNo;
    Result.EndColOffset := Loc.EndColOffset;
  end;
  Result.Nested := (FCur <> nil) and (FCur.Nested or FCur.IsFunctionLike);
end;

procedure TSymbolTable.EnterBlock(const Name: string;
  BlockType: TBlockType; Loc: TSyntaxNode);
var
  Ste, Prev: TSymbolBlock;
  N: Integer;
begin
  Ste := NewBlock(Name, BlockType, Loc);
  N := Length(FStack);
  SetLength(FStack, N + 1);
  FStack[N] := Ste;
  Prev := FCur;
  if Prev <> nil then
  begin
    Ste.CompIterExpr := Prev.CompIterExpr;
    { in a class with type parameters only those are mangled }
    if BlockType <> btClass then
      Ste.MangledNames := Prev.MangledNames;
  end;
  FCur := Ste;
  { an annotation of the future is thrown away }
  if BlockType = btAnnotation then
    Exit;
  if Prev <> nil then
  begin
    N := Length(Prev.Children);
    SetLength(Prev.Children, N + 1);
    Prev.Children[N] := Ste;
  end;
end;

procedure TSymbolTable.ExitBlock;
var
  N: Integer;
begin
  N := Length(FStack) - 1;
  SetLength(FStack, N);
  FCur := nil;
  if N > 0 then
    FCur := FStack[N - 1];
end;

procedure TSymbolTable.AddDefHelper(const Name: string; Flag: Integer;
  Ste: TSymbolBlock);
var
  Mangled: string;
  Val, N: Integer;
begin
  Mangled := MaybeMangle(FPrivate, FCur, Name);
  Val := Ste.Symbols.Get(Mangled) or Flag;
  if Ste.CompIterTarget then
    Val := Val or DEF_COMP_ITER;
  Ste.Symbols.Put(Mangled, Val);
  if (Flag and DEF_PARAM) <> 0 then
  begin
    N := Length(Ste.VarNames);
    SetLength(Ste.VarNames, N + 1);
    Ste.VarNames[N] := Mangled;
  end
  else if (Flag and DEF_GLOBAL) <> 0 then
    { a global statement is known to the module too }
    FTop.Symbols.Put(Mangled, Flag or FTop.Symbols.Get(Mangled));
end;

procedure TSymbolTable.AddDef(const Name: string; Flag: Integer);
begin
  if ((Flag and DEF_TYPE_PARAM) <> 0) and (FCur.MangledNames <> nil) then
    FCur.MangledNames.Include(Name);
  AddDefHelper(Name, Flag, FCur);
end;

{ symtable_enter_type_param_block: the block between a generic function,
  class or alias and the block around it }
procedure TSymbolTable.EnterTypeParamBlock(S: TSyntaxNode; HasDefaults,
  HasKwDefaults: Boolean);
var
  Current: TBlockType;
  Name: string;
begin
  Current := FCur.BlockType;
  if S.Kind = nkTypeAlias then
    Name := S.Target.Ident
  else
    Name := S.Ident;
  EnterBlock(Name, btTypeParam, S);
  S.TypeParamsBlock := FCur;
  if Current = btClass then
  begin
    FCur.CanSeeClassScope := True;
    AddDef('__classdict__', DEF_USE);
  end;
  if S.Kind = nkClassDef then
  begin
    { the type parameters are put into the class }
    AddDef('.type_params', DEF_LOCAL);
    AddDef('.type_params', DEF_USE);
    { the base Generic[...] }
    AddDef('.generic_base', DEF_LOCAL);
    AddDef('.generic_base', DEF_USE);
  end;
  if HasDefaults then
    AddDef('.defaults', DEF_PARAM);
  if HasKwDefaults then
    AddDef('.kwdefaults', DEF_PARAM);
end;

{ ---- the walk ---- }

procedure TSymbolTable.VisitStmts(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    VisitStmt(A[I]);
end;

{ the items that are None are skipped }
procedure TSymbolTable.VisitExprs(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] <> nil then
      VisitExpr(A[I]);
end;

{ has_kwonlydefaults }
function HasKwOnlyDefaults(A: TSyntaxNode): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A.KwDefaults) do
    if A.KwDefaults[I] <> nil then
      Exit(True);
  Result := False;
end;

{ FunctionDef and AsyncFunctionDef }
procedure TSymbolTable.VisitFunction(S: TSyntaxNode);
begin
  AddDef(S.Ident, DEF_LOCAL);
  VisitExprs(S.Args.Defaults);
  VisitExprs(S.Args.KwDefaults);
  VisitExprs(S.DecoratorList);
  if Length(S.TypeParams) > 0 then
  begin
    { the list of defaults is never NULL in CPython, so ".defaults" is a
      name even without defaults }
    EnterTypeParamBlock(S, True,
      HasKwOnlyDefaults(S.Args));
    VisitTypeParams(S.TypeParams);
  end;
  VisitAnnotations(S);
  EnterBlock(S.Ident, btFunction, S);
  S.Block := FCur;
  if S.Kind = nkAsyncFunctionDef then
    FCur.Coroutine := True;
  VisitArguments(S.Args);
  VisitStmts(S.Body);
  ExitBlock;
  if Length(S.TypeParams) > 0 then
    ExitBlock;
end;

procedure TSymbolTable.VisitClass(S: TSyntaxNode);
var
  OldPrivate: string;
  I: Integer;
begin
  AddDef(S.Ident, DEF_LOCAL);
  VisitExprs(S.DecoratorList);
  OldPrivate := FPrivate;
  if Length(S.TypeParams) > 0 then
  begin
    EnterTypeParamBlock(S, False, False);
    FPrivate := S.Ident;
    FCur.MangledNames := TNameDict.Create;
    FSets.Add(FCur.MangledNames);
    VisitTypeParams(S.TypeParams);
  end;
  VisitExprs(S.Bases);
  for I := 0 to High(S.Keywords) do
    VisitExpr(S.Keywords[I].Value);
  EnterBlock(S.Ident, btClass, S);
  S.Block := FCur;
  FPrivate := S.Ident;
  if Length(S.TypeParams) > 0 then
  begin
    AddDef('__type_params__', DEF_LOCAL);
    AddDef('.type_params', DEF_USE);
  end;
  VisitStmts(S.Body);
  ExitBlock;
  if Length(S.TypeParams) > 0 then
    ExitBlock;
  FPrivate := OldPrivate;
end;

procedure TSymbolTable.VisitTypeAlias(S: TSyntaxNode);
var
  InClass, IsGeneric: Boolean;
begin
  VisitExpr(S.Target);
  InClass := FCur.BlockType = btClass;
  IsGeneric := Length(S.TypeParams) > 0;
  if IsGeneric then
  begin
    EnterTypeParamBlock(S, False, False);
    VisitTypeParams(S.TypeParams);
  end;
  EnterBlock(S.Target.Ident, btTypeAlias, S);
  S.Block := FCur;
  FCur.CanSeeClassScope := InClass;
  if InClass then
    AddDef('__classdict__', DEF_USE);
  VisitExpr(S.Value);
  ExitBlock;
  if IsGeneric then
    ExitBlock;
end;

procedure TSymbolTable.VisitStmt(S: TSyntaxNode);
var
  I: Integer;
begin
  case S.Kind of
    nkFunctionDef, nkAsyncFunctionDef:
      VisitFunction(S);
    nkClassDef:
      VisitClass(S);
    nkTypeAlias:
      VisitTypeAlias(S);
    nkReturn:
      if S.Value <> nil then
      begin
        VisitExpr(S.Value);
        FCur.ReturnsValue := True;
      end;
    nkDelete:
      VisitExprs(S.Targets);
    nkAssign:
      begin
        VisitExprs(S.Targets);
        VisitExpr(S.Value);
      end;
    nkAnnAssign:
      begin
        if S.Target.Kind = nkName then
        begin
          if S.Number <> 0 then
            AddDef(S.Target.Ident, DEF_ANNOT or DEF_LOCAL)
          else if S.Value <> nil then
            AddDef(S.Target.Ident, DEF_LOCAL);
        end
        else
          VisitExpr(S.Target);
        VisitAnnotation(S.Annotation);
        if S.Value <> nil then
          VisitExpr(S.Value);
      end;
    nkAugAssign:
      begin
        VisitExpr(S.Target);
        VisitExpr(S.Value);
      end;
    nkFor, nkAsyncFor:
      begin
        VisitExpr(S.Target);
        VisitExpr(S.Iter);
        VisitStmts(S.Body);
        VisitStmts(S.OrElse);
      end;
    nkWhile, nkIf:
      begin
        VisitExpr(S.Test);
        VisitStmts(S.Body);
        VisitStmts(S.OrElse);
      end;
    nkMatch:
      begin
        VisitExpr(S.Subject);
        for I := 0 to High(S.Cases) do
        begin
          VisitPattern(S.Cases[I].Pattern);
          if S.Cases[I].Guard <> nil then
            VisitExpr(S.Cases[I].Guard);
          VisitStmts(S.Cases[I].Body);
        end;
      end;
    nkRaise:
      if S.Exc <> nil then
      begin
        VisitExpr(S.Exc);
        if S.Cause <> nil then
          VisitExpr(S.Cause);
      end;
    nkTry, nkTryStar:
      begin
        VisitStmts(S.Body);
        VisitStmts(S.OrElse);
        VisitHandlers(S.Handlers);
        VisitStmts(S.FinalBody);
      end;
    nkAssert:
      begin
        VisitExpr(S.Test);
        if S.Msg <> nil then
          VisitExpr(S.Msg);
      end;
    nkImport, nkImportFrom:
      VisitAliases(S.Aliases);
    nkGlobal:
      for I := 0 to High(S.Idents) do
        AddDef(S.Idents[I], DEF_GLOBAL);
    nkNonlocal:
      for I := 0 to High(S.Idents) do
        AddDef(S.Idents[I], DEF_NONLOCAL);
    nkExpr:
      VisitExpr(S.Value);
    nkWith, nkAsyncWith:
      begin
        for I := 0 to High(S.Items) do
        begin
          VisitExpr(S.Items[I].ContextExpr);
          if S.Items[I].OptionalVars <> nil then
            VisitExpr(S.Items[I].OptionalVars);
        end;
        VisitStmts(S.Body);
      end;
  end;
end;

{ symtable_extend_namedexpr_scope: x in "(x := 1)" inside of a
  comprehension belongs to the function or the module around it }
procedure TSymbolTable.ExtendNamedExprScope(E: TSyntaxNode);
var
  I: Integer;
  Ste: TSymbolBlock;
begin
  for I := High(FStack) downto 0 do
  begin
    Ste := FStack[I];
    if Ste.Comprehension <> ctNone then
      Continue;
    if Ste.BlockType = btFunction then
    begin
      if (Ste.GetSymbol(MaybeMangle(FPrivate, Ste, E.Ident)) and
        DEF_GLOBAL) <> 0 then
        AddDef(E.Ident, DEF_GLOBAL)
      else
        AddDef(E.Ident, DEF_NONLOCAL);
      AddDefHelper(E.Ident, DEF_LOCAL, Ste);
      Exit;
    end;
    if Ste.BlockType = btModule then
    begin
      AddDef(E.Ident, DEF_GLOBAL);
      AddDefHelper(E.Ident, DEF_GLOBAL, Ste);
      Exit;
    end;
  end;
end;

procedure TSymbolTable.VisitExpr(E: TSyntaxNode);
var
  I: Integer;
begin
  case E.Kind of
    nkNamedExpr:
      begin
        { symtable_handle_namedexpr }
        if FCur.Comprehension <> ctNone then
          ExtendNamedExprScope(E.Target);
        VisitExpr(E.Value);
        VisitExpr(E.Target);
      end;
    nkBoolOp, nkJoinedStr:
      VisitExprs(E.Values);
    nkBinOp:
      begin
        VisitExpr(E.Left);
        VisitExpr(E.Right);
      end;
    nkUnaryOp:
      VisitExpr(E.Operand);
    nkLambda:
      begin
        VisitExprs(E.Args.Defaults);
        VisitExprs(E.Args.KwDefaults);
        EnterBlock('lambda', btFunction, E);
        E.Block := FCur;
        VisitArguments(E.Args);
        VisitExpr(E.BodyExpr);
        ExitBlock;
      end;
    nkIfExp:
      begin
        VisitExpr(E.Test);
        VisitExpr(E.BodyExpr);
        VisitExpr(E.OrElseExpr);
      end;
    nkDict:
      begin
        VisitExprs(E.Keys);
        VisitExprs(E.Values);
      end;
    nkSet, nkList, nkTuple:
      VisitExprs(E.Elts);
    nkGeneratorExp:
      VisitComprehension(E, ctGenerator, 'genexpr');
    nkListComp:
      VisitComprehension(E, ctList, 'listcomp');
    nkSetComp:
      VisitComprehension(E, ctSet, 'setcomp');
    nkDictComp:
      VisitComprehension(E, ctDict, 'dictcomp');
    nkYield:
      begin
        if E.Value <> nil then
          VisitExpr(E.Value);
        FCur.Generator := True;
      end;
    nkYieldFrom:
      begin
        VisitExpr(E.Value);
        FCur.Generator := True;
      end;
    nkAwait:
      begin
        VisitExpr(E.Value);
        FCur.Coroutine := True;
      end;
    nkCompare:
      begin
        VisitExpr(E.Left);
        VisitExprs(E.Comparators);
      end;
    nkCall:
      begin
        VisitExpr(E.Func);
        VisitExprs(E.CallArgs);
        for I := 0 to High(E.Keywords) do
          VisitExpr(E.Keywords[I].Value);
      end;
    nkFormattedValue:
      begin
        VisitExpr(E.Value);
        if E.FormatSpec <> nil then
          VisitExpr(E.FormatSpec);
      end;
    nkAttribute, nkStarred:
      VisitExpr(E.Value);
    nkSubscript:
      begin
        VisitExpr(E.Value);
        VisitExpr(E.Slice);
      end;
    nkSlice:
      begin
        if E.Lower <> nil then
          VisitExpr(E.Lower);
        if E.Upper <> nil then
          VisitExpr(E.Upper);
        if E.Step <> nil then
          VisitExpr(E.Step);
      end;
    nkName:
      if E.Ctx = ecLoad then
      begin
        AddDef(E.Ident, DEF_USE);
        { super() without arguments reads __class__ }
        if FCur.IsFunctionLike and (E.Ident = 'super') then
          AddDef('__class__', DEF_USE);
      end
      else
        AddDef(E.Ident, DEF_LOCAL);
  end;
end;

procedure TSymbolTable.VisitTypeParams(const A: TSyntaxNodes);
var
  I: Integer;
  T: TSyntaxNode;
  InClass: Boolean;
begin
  for I := 0 to High(A) do
  begin
    T := A[I];
    AddDef(T.Ident, DEF_TYPE_PARAM or DEF_LOCAL);
    if (T.Kind <> nkTypeVar) or (T.Bound = nil) then
      Continue;
    InClass := FCur.CanSeeClassScope;
    EnterBlock(T.Ident, btTypeVarBound, T);
    T.Block := FCur;
    FCur.CanSeeClassScope := InClass;
    if InClass then
      AddDef('__classdict__', DEF_USE);
    VisitExpr(T.Bound);
    ExitBlock;
  end;
end;

procedure TSymbolTable.VisitPatterns(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    VisitPattern(A[I]);
end;

procedure TSymbolTable.VisitPattern(P: TSyntaxNode);
begin
  case P.Kind of
    nkMatchValue:
      VisitExpr(P.Value);
    nkMatchSequence, nkMatchOr:
      VisitPatterns(P.Patterns);
    nkMatchMapping:
      begin
        VisitExprs(P.Keys);
        VisitPatterns(P.Patterns);
      end;
    nkMatchClass:
      begin
        VisitExpr(P.Cls);
        VisitPatterns(P.Patterns);
        VisitPatterns(P.KwdPatterns);
      end;
    nkMatchAs:
      if P.Pattern <> nil then
        VisitPattern(P.Pattern);
  end;
  { the name of a star pattern, of "as" and of "**rest" }
  if (P.Kind in [nkMatchStar, nkMatchMapping, nkMatchAs]) and
    P.HasIdent then
    AddDef(P.Ident, DEF_LOCAL);
end;

procedure TSymbolTable.VisitParams(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    AddDef(A[I].Ident, DEF_PARAM);
end;

procedure TSymbolTable.VisitAnnotation(E: TSyntaxNode);
begin
  if FFutureAnnotations then
    EnterBlock('_annotation', btAnnotation, E);
  VisitExpr(E);
  if FFutureAnnotations then
    ExitBlock;
end;

procedure TSymbolTable.VisitArgAnnotations(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I].Annotation <> nil then
      VisitExpr(A[I].Annotation);
end;

procedure TSymbolTable.VisitAnnotations(S: TSyntaxNode);
var
  A: TSyntaxNode;
begin
  A := S.Args;
  if FFutureAnnotations then
    EnterBlock('_annotation', btAnnotation, S);
  VisitArgAnnotations(A.PosOnlyArgs);
  VisitArgAnnotations(A.ArgList);
  if (A.VarArg <> nil) and (A.VarArg.Annotation <> nil) then
    VisitExpr(A.VarArg.Annotation);
  if (A.KwArg <> nil) and (A.KwArg.Annotation <> nil) then
    VisitExpr(A.KwArg.Annotation);
  VisitArgAnnotations(A.KwOnlyArgs);
  if FFutureAnnotations then
    ExitBlock;
  if S.Returns <> nil then
    VisitAnnotation(S.Returns);
end;

{ the parameters, in the order of co_varnames }
procedure TSymbolTable.VisitArguments(A: TSyntaxNode);
begin
  VisitParams(A.PosOnlyArgs);
  VisitParams(A.ArgList);
  VisitParams(A.KwOnlyArgs);
  if A.VarArg <> nil then
  begin
    AddDef(A.VarArg.Ident, DEF_PARAM);
    FCur.VarArgs := True;
  end;
  if A.KwArg <> nil then
  begin
    AddDef(A.KwArg.Ident, DEF_PARAM);
    FCur.VarKeywords := True;
  end;
end;

procedure TSymbolTable.VisitHandlers(const A: TSyntaxNodes);
var
  I: Integer;
begin
  for I := 0 to High(A) do
  begin
    if A[I].TypeExpr <> nil then
      VisitExpr(A[I].TypeExpr);
    if A[I].HasIdent then
      AddDef(A[I].Ident, DEF_LOCAL);
    VisitStmts(A[I].Body);
  end;
end;

procedure TSymbolTable.VisitAliases(const A: TSyntaxNodes);
var
  I, Dot: Integer;
  Name: string;
begin
  for I := 0 to High(A) do
  begin
    Name := A[I].Ident;
    if A[I].HasAsName then
      Name := A[I].AsName;
    { import a.b binds a }
    Dot := Pos('.', Name);
    if Dot > 0 then
      Name := Copy(Name, 1, Dot - 1);
    if Name <> '*' then
      AddDef(Name, DEF_IMPORT);
  end;
end;

{ symtable_handle_comprehension and symtable_visit_comprehension }
procedure TSymbolTable.VisitComprehension(E: TSyntaxNode;
  Kind: TComprehensionType; const ScopeName: string);
var
  First, G: TSyntaxNode;
  I: Integer;
  IsAsync: Boolean;
begin
  { the first iterable is read in the block around }
  First := E.Generators[0];
  Inc(FCur.CompIterExpr);
  VisitExpr(First.Iter);
  Dec(FCur.CompIterExpr);
  EnterBlock(ScopeName, btFunction, E);
  E.Block := FCur;
  FCur.Comprehension := Kind;
  if First.Number <> 0 then
    FCur.Coroutine := True;
  { that iterable is the only parameter }
  AddDef('.0', DEF_PARAM);
  FCur.CompIterTarget := True;
  VisitExpr(First.Target);
  FCur.CompIterTarget := False;
  VisitExprs(First.Ifs);
  for I := 1 to High(E.Generators) do
  begin
    G := E.Generators[I];
    FCur.CompIterTarget := True;
    VisitExpr(G.Target);
    FCur.CompIterTarget := False;
    Inc(FCur.CompIterExpr);
    VisitExpr(G.Iter);
    Dec(FCur.CompIterExpr);
    VisitExprs(G.Ifs);
    if G.Number <> 0 then
      FCur.Coroutine := True;
  end;
  { the value of a dict comprehension comes before its key }
  if Kind = ctDict then
    VisitExpr(E.Value);
  VisitExpr(E.Elt);
  FCur.Generator := Kind = ctGenerator;
  IsAsync := FCur.Coroutine and (Kind <> ctGenerator);
  ExitBlock;
  if IsAsync then
    FCur.Coroutine := True;
end;

constructor TSymbolTable.Create(Tree: TSyntaxTree;
  FutureAnnotations: Boolean);
var
  Root: TSyntaxNode;
  Free_, Global, TypeParams: TNameDict;
begin
  inherited Create;
  FBlocks := TFPList.Create;
  FSets := TFPList.Create;
  FFutureAnnotations := FutureAnnotations;
  Root := Tree.Root;
  { make the block of the module first }
  EnterBlock('top', btModule, Root);
  FTop := FCur;
  Root.Block := FTop;
  if Root.Kind = nkExpression then
    VisitExpr(Root.BodyExpr)
  else
    VisitStmts(Root.Body);
  ExitBlock;
  { symtable_analyze }
  Free_ := TNameDict.Create;
  Global := TNameDict.Create;
  TypeParams := TNameDict.Create;
  try
    AnalyzeBlock(FTop, nil, Free_, Global, TypeParams, nil);
  finally
    Free_.Free;
    Global.Free;
    TypeParams.Free;
  end;
end;

destructor TSymbolTable.Destroy;
var
  I: Integer;
begin
  for I := 0 to FBlocks.Count - 1 do
    TSymbolBlock(FBlocks[I]).Free;
  for I := 0 to FSets.Count - 1 do
    TNameDict(FSets[I]).Free;
  FBlocks.Free;
  FSets.Free;
  inherited Destroy;
end;

{ ---- names of classes ---- }

function Mangle(const Private_, Ident: string): string;
var
  P: Integer;
begin
  Result := Ident;
  if (Private_ = '') or (Length(Ident) < 2) or (Ident[1] <> '_') or
    (Ident[2] <> '_') then
    Exit;
  { __name__ stays, and so does a name with a point in an import }
  if ((Ident[Length(Ident)] = '_') and
    (Ident[Length(Ident) - 1] = '_')) or (Pos('.', Ident) > 0) then
    Exit;
  { the underscores at the front of the class's name go }
  P := 1;
  while (P <= Length(Private_)) and (Private_[P] = '_') do
    Inc(P);
  if P > Length(Private_) then
    Exit;
  Result := '_' + Copy(Private_, P, MaxInt) + Ident;
end;

function MaybeMangle(const Private_: string; Ste: TSymbolBlock;
  const Name: string): string;
begin
  { in the type parameters of a class only their own names are mangled }
  if (Ste.MangledNames <> nil) and (not Ste.MangledNames.Has(Name)) then
    Exit(Name);
  Result := Mangle(Private_, Name);
end;

end.
