unit Code;

{ Code - Pascal port of Python's code and codeop modules.

  Translated from CPython 3.12 Lib/codeop.py and Lib/code.py:
  - codeop: _maybe_compile, _compile, compile_command, Compile and
    CommandCompiler, line by line, over CompileSource, which stands for
    the built-in compile(): the Ast parser with the PyCF_ALLOW_INCOMPLETE_
    INPUT and PyCF_DONT_IMPLY_DEDENT flags (see the Ast unit), then the
    SyntaxErrors of the compiler proper, translated from Python/future.c
    (future_parse, future_check_features), Python/symtable.c (the
    definitions and uses of names, global and nonlocal declarations,
    duplicate parameters, import *, yield in comprehensions, the
    assignment-expression rules of comprehensions, and analyze_name) and
    Python/compile.c (return, yield, await, break and continue outside
    their blocks, async constructs outside async functions, except* and
    the default except clause, starred assignment targets, __debug__,
    repeated keyword arguments, and the pattern checks of match).
  - code: InteractiveInterpreter (runsource, runcode, showsyntaxerror,
    showtraceback, write), InteractiveConsole (push, resetbuffer,
    interact, raw_input) and interact(), with tracebacks formatted by the
    Traceback unit (traceback.format_exception).

  Adaptations:
  - There is no Python bytecode or interpreter in this port. A code
    object (TCodeObject) holds the checked Ast tree, the filename, the
    mode and co_flags' future bits; runcode hands it to OnExec, which
    stands for exec(code, self.locals). New interpreters take OnExec from
    the variable DefaultExec (nil runs nothing), so that interact()'s own
    console can run code. An exception that OnExec raises is shown as a
    traceback: an ECodeException carries its own TExcValue (type,
    message, frames, with the code's filename for a frame without one);
    ECodeRuntimeError is one with a single '<module>' frame at a line;
    any other exception is shown by its type and message with no frames.
    SystemExit (an exception whose Python name is SystemExit, such as
    ECodeSystemExit) passes through.
  - compile_command and CommandCompiler return nil for None; the caller
    frees the code objects. With PyCF_ONLY_AST, CompileSource gives a code
    object whose Tree is the tree compile() would return.
  - Constants are folded as Python/ast_opt.c does it (the unit AstOpt),
    because warnings and errors depend on it. The SyntaxWarnings of the
    tokenizer, the parser and the compiler go through
    Warnings.WarnExplicit; the DeprecationWarning for ~True is not given.
  - str() of a SyntaxError is SyntaxErrorStr.
  - sys.ps1, sys.ps2, sys.stdin, sys.stdout, sys.stderr and
    sys.excepthook are the variables SysPs1/SysPs2 (with SysPs1Set and
    SysPs2Set for hasattr), the Input and Output streams of the console
    (nil for the process's own), ErrOutput and SysStderr (nil for
    standard error) and ExceptHook, which gets the exception as a
    TExcValue; sys.version and sys.platform come from the Platform unit.
    sys.last_exc, with its type, value and traceback, is Traceback.LastExc,
    so that Traceback.PrintLast shows it again. It belongs to this unit
    then, until the next exception is shown.
    The traceback of an exception that the excepthook raises has no
    frames.
  - KeyboardInterrupt, which a read function may raise, is
    ECodeKeyboardInterrupt; the EOFError of input() is EPyEOFError.
  - None for interact()'s banner and exitmsg is the constant NoneStr;
    interact()'s local is a second overload.
  - Without streams of its own a console reads with Readline.PyInput, so
    that its lines can be edited where the library readline is; on macOS,
    where the units Readline and Signal do not exist, it reads plain lines. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Ast, Traceback;

const
  PyCF_DONT_IMPLY_DEDENT = Ast.PyCF_DONT_IMPLY_DEDENT;
  PyCF_ONLY_AST = Ast.PyCF_ONLY_AST;
  PyCF_ALLOW_INCOMPLETE_INPUT = Ast.PyCF_ALLOW_INCOMPLETE_INPUT;
  PyCF_ALLOW_TOP_LEVEL_AWAIT = $2000;

  { the compiler flags of Lib/__future__.py }
  CO_NESTED = $0010;
  CO_GENERATOR_ALLOWED = 0;
  CO_FUTURE_DIVISION = $20000;
  CO_FUTURE_ABSOLUTE_IMPORT = $40000;
  CO_FUTURE_WITH_STATEMENT = $80000;
  CO_FUTURE_PRINT_FUNCTION = $100000;
  CO_FUTURE_UNICODE_LITERALS = $200000;
  CO_FUTURE_BARRY_AS_BDFL = $400000;
  CO_FUTURE_GENERATOR_STOP = $800000;
  CO_FUTURE_ANNOTATIONS = $1000000;
  PyCF_MASK = CO_FUTURE_DIVISION or CO_FUTURE_ABSOLUTE_IMPORT or
    CO_FUTURE_WITH_STATEMENT or CO_FUTURE_PRINT_FUNCTION or
    CO_FUTURE_UNICODE_LITERALS or CO_FUTURE_BARRY_AS_BDFL or
    CO_FUTURE_GENERATOR_STOP or CO_FUTURE_ANNOTATIONS;

  { None for a string argument }
  NoneStr = #0'None'#0;

type
  { a code object: what compile() made }
  TCodeObject = class
  public
    Tree: TJsonValue;
    Filename: string;
    Mode: string;
    { co_flags: the future bits }
    Flags: Integer;
  end;

  { compile(source, filename, mode, flags, dont_inherit=True) }
function CompileSource(const Source, Filename, Mode: string;
  Flags: Integer = 0): TCodeObject;

{ the same with only the checks that _symtable.symtable() makes: the code
  does not have to be right in everything that it does }
function CheckSymbols(const Source, Filename, Mode: string): TCodeObject;

{ str() of a SyntaxError: "msg (file, line N)" }
function SyntaxErrorStr(E: ESyntaxError): string;

type
  TCompileFunc = function(const Source, Filename, Symbol: string;
    IncompleteInput: Boolean): TCodeObject of object;

{ codeop._maybe_compile }
function MaybeCompile(Compiler: TCompileFunc;
  const Source, Filename, Symbol: string): TCodeObject;

{ codeop.compile_command; nil when the command is incomplete }
function CompileCommand(const Source: string;
  const Filename: string = '<input>';
  const Symbol: string = 'single'): TCodeObject;

type
  { codeop.Compile }
  TCompile = class
  public
    Flags: Integer;
    constructor Create;
    function Call(const Source, Filename, Symbol: string;
      IncompleteInput: Boolean = True): TCodeObject;
  end;

  { codeop.CommandCompiler }
  TCommandCompiler = class
  public
    Compiler: TCompile;
    constructor Create;
    destructor Destroy; override;
    function Call(const Source: string; const Filename: string = '<input>';
      const Symbol: string = 'single'): TCodeObject;
  end;

  { an exception of the code that OnExec ran, as Python sees it }
  ECodeException = class(Exception)
  public
    Exc: TExcValue;
    { False when sys.last_exc has taken it over }
    OwnsExc: Boolean;
    constructor Create(AExc: TExcValue);
    destructor Destroy; override;
  end;

  { the exception ATypeName(AMsg), raised at line ALine of the code }
  ECodeRuntimeError = class(ECodeException)
  public
    LineNo: Integer;
    constructor Create(const ATypeName, AMsg: string; ALine: Integer = 1);
  end;

  ECodeSystemExit = class(EPyError)
  public
    function PyName: string; override;
  end;

  { KeyboardInterrupt, which a read function can raise }
  ECodeKeyboardInterrupt = class(EPyError)
  public
    function PyName: string; override;
  end;

  { exec(code, locals) }
  TCodeExecProc = procedure(Code: TCodeObject; var Locals: TJsonValue)
    of object;
  { sys.excepthook }
  TExceptHookProc = procedure(Exc: TExcValue) of object;
  { InteractiveConsole.raw_input, or interact()'s readfunc }
  TReadFunc = function(const Prompt: string): string of object;

  { code.InteractiveInterpreter }
  TInteractiveInterpreter = class
  private
    FExecCode: TCodeObject;
  protected
    procedure DoShowTraceback(Exc: TExcValue);
    function PyClassName: string; virtual;
  public
    Locals: TJsonValue;
    Compile: TCommandCompiler;
    OnExec: TCodeExecProc;
    { sys.stderr for write(); nil is the process's standard error }
    ErrOutput: TStream;
    constructor Create; overload;
    constructor Create(const ALocals: TJsonValue); overload;
    destructor Destroy; override;
    function RunSource(const Source: string;
      const Filename: string = '<input>';
      const Symbol: string = 'single'): Boolean;
    procedure RunCode(Code: TCodeObject); virtual;
    { E is the exception that just occurred }
    procedure ShowSyntaxError(E: Exception;
      const Filename: string = ''); virtual;
    procedure ShowTraceback(E: Exception); virtual;
    procedure Write(const Data: string); virtual;
  end;

  { code.InteractiveConsole }
  TInteractiveConsole = class(TInteractiveInterpreter)
  protected
    function PyClassName: string; override;
  public
    Filename: string;
    Buffer: TStringArray;
    { sys.stdin and sys.stdout for input(); nil is the process's own }
    Input: TStream;
    Output: TStream;
    { replaces raw_input when assigned }
    ReadFunc: TReadFunc;
    constructor Create(const AFilename: string = '<console>'); overload;
    constructor Create(const ALocals: TJsonValue;
      const AFilename: string = '<console>'); overload;
    procedure ResetBuffer;
    procedure Interact(const Banner: string = NoneStr;
      const ExitMsg: string = NoneStr);
    function Push(const Line: string): Boolean;
    function RawInput(const Prompt: string = ''): string; virtual;
  end;

{ code.interact }
procedure Interact(const Banner: string = NoneStr;
  ReadFunc: TReadFunc = nil; const ExitMsg: string = NoneStr); overload;
procedure Interact(const Banner: string; ReadFunc: TReadFunc;
  const Local: TJsonValue; const ExitMsg: string = NoneStr); overload;

var
  { exec() for the interpreters that this unit makes, such as interact()'s
    console: the default of OnExec; nil runs nothing }
  DefaultExec: TCodeExecProc;
  SysPs1, SysPs2: string;
  SysPs1Set, SysPs2Set: Boolean;
  ExceptHook: TExceptHookProc;
  { sys.stderr for the excepthook's own errors; nil is standard error }
  SysStderr: TStream;

implementation

uses
  ContextLib, Platform, {$IFNDEF DARWIN}Readline, Signal,{$ENDIF}
  SourceText, Warnings, AstOpt;

{ ---- the compiler's SyntaxErrors (future.c, symtable.c, compile.c) ---- }

const
  { what is known of a name in a block, as bits; the values are those of
    symtable.c }
  DEF_GLOBAL = 1;
  DEF_LOCAL = 2;
  DEF_PARAM = 4;
  DEF_NONLOCAL = 8;
  USE = 16;
  DEF_IMPORT = 128;
  DEF_ANNOT = 256;
  DEF_COMP_ITER = 512;
  DEF_TYPE_PARAM = 1024;
  { any of these gives the name a value in this block }
  DEF_BOUND = DEF_LOCAL or DEF_PARAM or DEF_IMPORT;

type
  TBlockType = (btModule, btFunction, btClass, btAnnotation,
    btTypeVarBound, btTypeAlias, btTypeParams);

  TSymEntry = class
  public
    BlockType: TBlockType;
    { a block of names: a module, a function, a class or a generic definition,
      with the blocks inside it }
    { ste_comprehension: '' or the kind named in errors }
    Comprehension: string;
    { a name and, at the same index, its flags }
    Names: TStringList;
    Flags: array of Integer;
    { the global and nonlocal statements, for the position of an error }
    DirNames: TStringArray;
    DirNodes: array of TJsonValue;
    Children: TList;
    Parent: TSymEntry;
    { True while the target of a "for" in a comprehension is read }
    CompIterTarget: Boolean;
    { above 0 while the part after "in" of a comprehension is read }
    CompIterExpr: Integer;
    Coroutine, Generator: Boolean;
    { a block of type parameters, a bound or the value of a type alias
      right in a class }
    CanSeeClassScope: Boolean;
    constructor Create(ABlock: TBlockType; AParent: TSymEntry);
    destructor Destroy; override;
    function Lookup(const Name: string): Integer;
  end;

  TUnitKind = (ukModule, ukClass, ukFunction, ukAsyncFunction, ukLambda,
    ukComprehension, ukTypeParams);
  TFBlockKind = (fbLoop, fbExceptStar, fbFinally, fbWith, fbOther);

  { a block that a statement can leave: struct fblockinfo }
  TFBlock = record
    Kind: TFBlockKind;
    { for fbFinally: the statements to run on the way out }
    Final: TJsonValue;
  end;
  TFBlocks = array of TFBlock;

  { a unit of the compiler that waits while one inside it is compiled }
  TSavedUnit = record
    Kind: TUnitKind;
    Ste: TSymEntry;
    Blocks: TFBlocks;
  end;

  { walks the tree twice, as CPython does: the Sym methods collect the names
    and the C methods check what only the compiler refuses }
  TCompileChecker = class
  private
    FFilename: string;
    FCur: TSymEntry;
    FTop: TSymEntry;
    { finds the block again in the second walk }
    FKeys: TStringList; { node key -> TSymEntry }
    { where the last __future__ import stands }
    FFutureFeatures: Integer;
    FFutureLine, FFutureEndCol: Integer;
    FFutureCol: Integer;
    { the compiler's unit }
    FUnitKind: TUnitKind;
    FUnitSte: TSymEntry;
    { the loops and try blocks around the statement, innermost last }
    FBlocks: TFBlocks;
    function EnterUnit(Kind: TUnitKind; Ste: TSymEntry): TSavedUnit;
    procedure LeaveUnit(const U: TSavedUnit);
    { S is where an error is shown; null is nowhere }
    procedure PushBlock(B: TFBlockKind; const S: TJsonValue);
    function UnwindStack(var Loc: TJsonValue; Value,
      ToLoop: Boolean): Boolean;
    { the warnings of the compiler }
    procedure Warn(const Msg: string; const N: TJsonValue);
    procedure CheckCompare(const E: TJsonValue);
    procedure CheckCaller(const E: TJsonValue);
    procedure CheckSubscripter(const E: TJsonValue);
    procedure CheckIndex(const E, S: TJsonValue);
    procedure CTypeParams(const TP: TJsonValue);
    procedure PopBlock;
    function Err(const Msg: string; const N: TJsonValue): ESyntaxError;
    function ErrLoc(const Msg: string; L, C, EL, EC: Integer): ESyntaxError;
    function KeyOf(const N: TJsonValue): string;
    { future.c }
    procedure FutureParse(const Body: TJsonValue);
    { symtable.c }
    procedure EnterBlock(ABlock: TBlockType; const N: TJsonValue);
    procedure ExitBlock;
    procedure AddDefHelper(const Name: string; Flag: Integer;
      Ste: TSymEntry; const Loc: TJsonValue);
    procedure AddDef(const Name: string; Flag: Integer;
      const Loc: TJsonValue);
    procedure RecordDirective(const Name: string; const Loc: TJsonValue);
    procedure SymSeq(const V: TJsonValue);
    procedure SymStmt(const S: TJsonValue);
    procedure SymExpr(const E: TJsonValue);
    procedure SymArgs(const A: TJsonValue);
    procedure SymAnnotation(const E: TJsonValue);
    procedure NotInAnnotation(const What: string; const E: TJsonValue);
    procedure SymAnnotations(const A, Returns: TJsonValue);
    procedure SymTypeParams(const TP: TJsonValue);
    procedure SymPattern(const P: TJsonValue);
    procedure SymComprehension(const E: TJsonValue; const Kind: string;
      const Elt, Value: TJsonValue);
    procedure SymNamedExpr(const E: TJsonValue);
    procedure SymAlias(const A: TJsonValue);
    procedure SymDirective(const S: TJsonValue; Global: Boolean);
    procedure Analyze(Ste: TSymEntry;
      OuterBound, OuterTypeParams: TStringList);
    { compile.c }
    function SteOf(const N: TJsonValue): TSymEntry;
    procedure NameOp(const Name: string; const Ctx: string;
      const Loc: TJsonValue);
    procedure CheckDebugArgs(const A: TJsonValue);
    procedure ValidateKeywords(const Kws: TJsonValue);
    procedure CSeq(const V: TJsonValue);
    procedure CStmt(const S: TJsonValue);
    procedure CExpr(const E: TJsonValue);
    procedure CBody(const Body: TJsonValue);
    procedure CFunction(const S: TJsonValue; IsAsync: Boolean);
    procedure CArgDefaults(const A: TJsonValue);
    procedure CLoopControl(const S: TJsonValue; const What: string);
    procedure CComprehension(const E: TJsonValue; IsGenExp: Boolean);
    procedure CMatch(const S: TJsonValue);
    procedure CPattern(const P: TJsonValue; var Allow: Boolean;
      Stores: TStringList);
    procedure CSubPattern(const P: TJsonValue; var Allow: Boolean;
      Stores: TStringList);
    procedure CStoreName(const Name: TJsonValue; const Loc: TJsonValue;
      Stores: TStringList);
    procedure CTry(const S: TJsonValue; Star: Boolean);
    function IsFunctionLike: Boolean;
    function IsTopLevelAwait: Boolean;
  public
    { PyCF_ALLOW_TOP_LEVEL_AWAIT }
    TopLevelAwait: Boolean;
    { stop after the symbol table }
    SymbolsOnly: Boolean;
    constructor Create(const AFilename: string; InheritedFlags: Integer);
    destructor Destroy; override;
    procedure Check(const Source: TJsonValue);
    property FutureFeatures: Integer read FFutureFeatures;
  end;

function NodeKind(const N: TJsonValue): string;
begin
  Result := '';
  if AstIsNode(N) then
    Result := AstNodeType(N);
end;

function Fld(const N: TJsonValue; const Name: string): TJsonValue;
begin
  Result := AstGetField(N, Name);
end;

function FStr(const N: TJsonValue; const Name: string): string;
var
  V: TJsonValue;
begin
  { '' stands for None as well }
  V := AstGetField(N, Name);
  if V.Kind = jkString then
    Result := V.StringValue
  else
    Result := '';
end;

function IsNull(const V: TJsonValue): Boolean;
begin
  Result := V.Kind = jkNull;
end;

{ a position key of the node, 0 when it has none }
function PosOf(const N: TJsonValue; const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(N.Keys) do
    if N.Keys[I] = Key then
      Exit(N.Values[I].IntValue);
  Result := 0;
end;

function CtxOf(const N: TJsonValue): string;
begin
  Result := NodeKind(Fld(N, 'ctx'));
end;

{ repr() of a name, as %R shows a str }
function NameRepr(const S: string): string;
begin
  { like repr, but only for the quotes, since a name has nothing else to
    escape }
  if Pos('''', S) > 0 then
    Result := '"' + S + '"'
  else
    Result := '''' + S + '''';
end;

constructor TSymEntry.Create(ABlock: TBlockType; AParent: TSymEntry);
begin
  inherited Create;
  BlockType := ABlock;
  Parent := AParent;
  Names := TStringList.Create;
  Names.CaseSensitive := True;
  Children := TList.Create;
end;

destructor TSymEntry.Destroy;
var
  I: Integer;
begin
  { a block owns the blocks inside it }
  for I := 0 to Children.Count - 1 do
    TSymEntry(Children[I]).Free;
  Children.Free;
  Names.Free;
  inherited Destroy;
end;

function TSymEntry.Lookup(const Name: string): Integer;
var
  I: Integer;
begin
  { no flags for a name that this block has not seen }
  I := Names.IndexOf(Name);
  if I < 0 then
    Result := 0
  else
    Result := Flags[I];
end;

{ the '_ckind' mark of a Constant, or '' }
function CKindOf(const N: TJsonValue): string;
var
  I: Integer;
begin
  Result := '';
  if N.Kind <> jkObject then
    Exit;
  for I := 0 to High(N.Keys) do
    if N.Keys[I] = '_ckind' then
      Exit(N.Values[I].StringValue);
end;

constructor TCompileChecker.Create(const AFilename: string;
  InheritedFlags: Integer);
begin
  inherited Create;
  FFilename := AFilename;
  FKeys := TStringList.Create;
  { a console passes on the __future__ features of its earlier lines }
  FFutureFeatures := InheritedFlags;
  { -1 means that there is no __future__ import }
  FFutureLine := -1;
  FFutureCol := -1;
  FFutureEndCol := -1;
end;

destructor TCompileChecker.Destroy;
begin
  { the top block frees all the others }
  FTop.Free;
  FKeys.Free;
  inherited Destroy;
end;

function TCompileChecker.ErrLoc(const Msg: string;
  L, C, EL, EC: Integer): ESyntaxError;
begin
  { compiler_error: the source line is read from the file named by the
    filename (PyErr_ProgramTextObject), so it is None for a string }
  Result := ESyntaxError.Create(Msg);
  Result.Msg := Msg;
  Result.Lineno := L;
  { the tree counts columns from 0 and an error from 1 }
  Result.Offset := C + 1;
  Result.EndLineno := EL;
  Result.EndOffset := EC + 1;
  Result.SourceText := SourceText.LineOfFile(FFilename, L);
  Result.Filename := FFilename;
end;

function TCompileChecker.Err(const Msg: string;
  const N: TJsonValue): ESyntaxError;
begin
  { NO_LOCATION }
  if IsNull(N) then
    Exit(ErrLoc(Msg, -1, -1, -1, -1));
  Result := ErrLoc(Msg, PosOf(N, '_lineno'), PosOf(N, '_col'),
    PosOf(N, '_endlineno'), PosOf(N, '_endcol'));
end;

function TCompileChecker.KeyOf(const N: TJsonValue): string;
begin
  { the kind and the span together are different for each node of a tree }
  Result := Format('%s %d %d %d %d', [NodeKind(N), PosOf(N, '_lineno'),
    PosOf(N, '_col'), PosOf(N, '_endlineno'), PosOf(N, '_endcol')]);
end;

{ ---- future.c ---- }

procedure TCompileChecker.FutureParse(const Body: TJsonValue);
var
  I, J: Integer;
  S, Names, A: TJsonValue;
  Feature: string;
begin
  { a docstring may stand before the imports, so step over it }
  I := 0;
  { _PyAST_GetDocString }
  if (Length(Body.Items) > 0) and (NodeKind(Body.Items[0]) = 'Expr') and
    (NodeKind(Fld(Body.Items[0], 'value')) = 'Constant') and
    (Fld(Fld(Body.Items[0], 'value'), 'value').Kind = jkString) and
    (CKindOf(Fld(Body.Items[0], 'value')) <> 'bytes') then
    Inc(I);
  while I <= High(Body.Items) do
  begin
    S := Body.Items[I];
    { the only things that can precede a future statement are another
      future statement and a doc string }
    if NodeKind(S) <> 'ImportFrom' then
      Exit;
    if FStr(S, 'module') <> '__future__' then
      Exit;
    Names := Fld(S, 'names');
    for J := 0 to High(Names.Items) do
    begin
      A := Names.Items[J];
      Feature := FStr(A, 'name');
      { these are always on by now, so there is nothing to do }
      if (Feature = 'nested_scopes') or (Feature = 'generators') or
        (Feature = 'division') or (Feature = 'absolute_import') or
        (Feature = 'with_statement') or (Feature = 'print_function') or
        (Feature = 'unicode_literals') or (Feature = 'generator_stop') then
        Continue;
      if Feature = 'barry_as_FLUFL' then
        FFutureFeatures := FFutureFeatures or CO_FUTURE_BARRY_AS_BDFL
      else if Feature = 'annotations' then
        FFutureFeatures := FFutureFeatures or CO_FUTURE_ANNOTATIONS
      else if Feature = 'braces' then
        { Python's own joke about braces for blocks }
        raise Err('not a chance', A)
      else
        raise Err(Format('future feature %s is not defined', [Feature]), A);
    end;
    { the last import is remembered, and any later one is an error }
    FFutureLine := PosOf(S, '_lineno');
    FFutureCol := PosOf(S, '_col');
    FFutureEndCol := PosOf(S, '_endcol');
    Inc(I);
  end;
end;

{ ---- symtable.c ---- }

procedure TCompileChecker.EnterBlock(ABlock: TBlockType;
  const N: TJsonValue);
var
  Ste: TSymEntry;
begin
  Ste := TSymEntry.Create(ABlock, FCur);
  { the first block is the module }
  if FCur = nil then
    FTop := Ste
  else
  begin
    FCur.Children.Add(Ste);
    { no assignment expression in the outermost iterator of a
      comprehension, also not inside another block in it }
    Ste.CompIterExpr := FCur.CompIterExpr;
  end;
  if not IsNull(N) then
    FKeys.AddObject(KeyOf(N), Ste);
  FCur := Ste;
end;

procedure TCompileChecker.ExitBlock;
begin
  FCur := FCur.Parent;
end;

procedure TCompileChecker.AddDefHelper(const Name: string; Flag: Integer;
  Ste: TSymEntry; const Loc: TJsonValue);
var
  I, Val: Integer;
begin
  I := Ste.Names.IndexOf(Name);
  if I >= 0 then
  begin
    Val := Ste.Flags[I];
    { the same parameter twice }
    if ((Flag and DEF_PARAM) <> 0) and ((Val and DEF_PARAM) <> 0) then
      raise Err(Format('duplicate argument ''%s'' in function definition',
        [Name]), Loc);
    if ((Flag and DEF_TYPE_PARAM) <> 0) and
      ((Val and DEF_TYPE_PARAM) <> 0) then
      raise Err(Format('duplicate type parameter ''%s''', [Name]), Loc);
    { a name collects flags as it is used in more ways }
    Val := Val or Flag;
  end
  else
    Val := Flag;
  if Ste.CompIterTarget then
  begin
    { an iteration variable of a comprehension: no assignment
      expression may bind it }
    if (Val and (DEF_GLOBAL or DEF_NONLOCAL)) <> 0 then
      raise Err(Format('comprehension inner loop cannot rebind ' +
        'assignment expression target ''%s''', [Name]), Loc);
    Val := Val or DEF_COMP_ITER;
  end;
  if I >= 0 then
    Ste.Flags[I] := Val
  else
  begin
    Ste.Names.Add(Name);
    SetLength(Ste.Flags, Ste.Names.Count);
    Ste.Flags[High(Ste.Flags)] := Val;
  end;
  { the module knows every name that is declared global }
  if ((Flag and DEF_GLOBAL) <> 0) and (Ste <> FTop) then
  begin
    I := FTop.Names.IndexOf(Name);
    if I < 0 then
    begin
      I := FTop.Names.Add(Name);
      SetLength(FTop.Flags, FTop.Names.Count);
      FTop.Flags[I] := 0;
    end;
    FTop.Flags[I] := FTop.Flags[I] or Flag;
  end;
end;

procedure TCompileChecker.AddDef(const Name: string; Flag: Integer;
  const Loc: TJsonValue);
begin
  AddDefHelper(Name, Flag, FCur, Loc);
end;

procedure TCompileChecker.RecordDirective(const Name: string;
  const Loc: TJsonValue);
begin
  SetLength(FCur.DirNames, Length(FCur.DirNames) + 1);
  FCur.DirNames[High(FCur.DirNames)] := Name;
  SetLength(FCur.DirNodes, Length(FCur.DirNodes) + 1);
  FCur.DirNodes[High(FCur.DirNodes)] := Loc;
end;

procedure TCompileChecker.SymSeq(const V: TJsonValue);
var
  I: Integer;
begin
  if V.Kind <> jkArray then
    Exit;
  for I := 0 to High(V.Items) do
    if not IsNull(V.Items[I]) then
    begin
      { a keyword argument is no expression; only its value is }
      if NodeKind(V.Items[I]) = 'keyword' then
        SymExpr(Fld(V.Items[I], 'value'))
      else if AstNodeType(V.Items[I]) <> '' then
      begin
        case NodeKind(V.Items[I]) of
          { statements and expressions go to different methods }
          'FunctionDef', 'AsyncFunctionDef', 'ClassDef', 'Return', 'Delete',
          'Assign', 'TypeAlias', 'AugAssign', 'AnnAssign', 'For',
          'AsyncFor', 'While', 'If', 'With', 'AsyncWith', 'Match', 'Raise',
          'Try', 'TryStar', 'Assert', 'Import', 'ImportFrom', 'Global',
          'Nonlocal', 'Expr', 'Pass', 'Break', 'Continue':
            SymStmt(V.Items[I]);
        else
          SymExpr(V.Items[I]);
        end;
      end;
    end;
end;

procedure TCompileChecker.SymArgs(const A: TJsonValue);

  procedure Params(const L: TJsonValue);
  var
    I: Integer;
  begin
    for I := 0 to High(L.Items) do
      { a parameter is a name of the function's block }
      AddDef(FStr(L.Items[I], 'arg'), DEF_PARAM, L.Items[I]);
  end;

begin
  Params(Fld(A, 'posonlyargs'));
  Params(Fld(A, 'args'));
  Params(Fld(A, 'kwonlyargs'));
  { "*args" and "**kwargs" are single nodes and not lists }
  if not IsNull(Fld(A, 'vararg')) then
    AddDef(FStr(Fld(A, 'vararg'), 'arg'), DEF_PARAM, Fld(A, 'vararg'));
  if not IsNull(Fld(A, 'kwarg')) then
    AddDef(FStr(Fld(A, 'kwarg'), 'arg'), DEF_PARAM, Fld(A, 'kwarg'));
end;

procedure TCompileChecker.SymAnnotation(const E: TJsonValue);
var
  Future: Boolean;
begin
  Future := (FFutureFeatures and CO_FUTURE_ANNOTATIONS) <> 0;
  if Future then
    EnterBlock(btAnnotation, JsonNull);
  SymExpr(E);
  if Future then
    ExitBlock;
end;

procedure TCompileChecker.SymAnnotations(const A, Returns: TJsonValue);
var
  Future: Boolean;

  procedure Ann(const L: TJsonValue);
  var
    I: Integer;
  begin
    for I := 0 to High(L.Items) do
      if not IsNull(Fld(L.Items[I], 'annotation')) then
        SymExpr(Fld(L.Items[I], 'annotation'));
  end;

begin
  { annotations are read in the block around the function; as strings
    they have one that nobody else sees }
  Future := (FFutureFeatures and CO_FUTURE_ANNOTATIONS) <> 0;
  if Future then
    EnterBlock(btAnnotation, JsonNull);
  Ann(Fld(A, 'posonlyargs'));
  Ann(Fld(A, 'args'));
  if (not IsNull(Fld(A, 'vararg'))) and
    not IsNull(Fld(Fld(A, 'vararg'), 'annotation')) then
    SymExpr(Fld(Fld(A, 'vararg'), 'annotation'));
  if (not IsNull(Fld(A, 'kwarg'))) and
    not IsNull(Fld(Fld(A, 'kwarg'), 'annotation')) then
    SymExpr(Fld(Fld(A, 'kwarg'), 'annotation'));
  Ann(Fld(A, 'kwonlyargs'));
  if Future then
    ExitBlock;
  if not IsNull(Returns) then
    SymAnnotation(Returns);
end;

{ enter a block of type parameters and read them }
procedure TCompileChecker.SymTypeParams(const TP: TJsonValue);
var
  I: Integer;
  P: TJsonValue;
  InClass: Boolean;
begin
  InClass := FCur.BlockType = btClass;
  EnterBlock(btTypeParams, JsonNull);
  FCur.CanSeeClassScope := InClass;
  for I := 0 to High(TP.Items) do
  begin
    P := TP.Items[I];
    if FStr(P, 'name') = '__classdict__' then
      raise Err('reserved name ''__classdict__'' cannot be used for ' +
        'type parameter', P);
    AddDef(FStr(P, 'name'), DEF_TYPE_PARAM or DEF_LOCAL, P);
    if (NodeKind(P) = 'TypeVar') and not IsNull(Fld(P, 'bound')) then
    begin
      { a bound is worked out later, so it has a block of its own }
      InClass := FCur.CanSeeClassScope;
      EnterBlock(btTypeVarBound, JsonNull);
      FCur.CanSeeClassScope := InClass;
      SymExpr(Fld(P, 'bound'));
      ExitBlock;
    end;
  end;
end;

procedure TCompileChecker.SymDirective(const S: TJsonValue;
  Global: Boolean);
var
  I, Cur: Integer;
  Name, Msg, Kw: string;
  Names: TJsonValue;
begin
  if Global then
    Kw := 'global'
  else
    Kw := 'nonlocal';
  Names := Fld(S, 'names');
  for I := 0 to High(Names.Items) do
  begin
    Name := Names.Items[I].StringValue;
    { what was done with the name before this statement }
    Cur := FCur.Lookup(Name);
    { the declaration must come before any other use }
    if (Cur and (DEF_PARAM or DEF_LOCAL or USE or DEF_ANNOT)) <> 0 then
    begin
      if (Cur and DEF_PARAM) <> 0 then
        Msg := 'name ''%s'' is parameter and ' + Kw
      else if (Cur and USE) <> 0 then
        Msg := 'name ''%s'' is used prior to ' + Kw + ' declaration'
      else if (Cur and DEF_ANNOT) <> 0 then
        Msg := 'annotated name ''%s'' can''t be ' + Kw
      else
        Msg := 'name ''%s'' is assigned to before ' + Kw + ' declaration';
      raise Err(Format(Msg, [Name]), S);
    end;
    if Global then
      AddDef(Name, DEF_GLOBAL, S)
    else
      AddDef(Name, DEF_NONLOCAL, S);
    RecordDirective(Name, S);
  end;
end;

procedure TCompileChecker.SymAlias(const A: TJsonValue);
var
  Name, StoreName: string;
  Dot: Integer;
begin
  Name := FStr(A, 'name');
  StoreName := FStr(A, 'asname');
  { without "as" only the first part of a dotted name is bound }
  if StoreName = '' then
  begin
    StoreName := Name;
    Dot := Pos('.', Name);
    if Dot > 0 then
      StoreName := Copy(Name, 1, Dot - 1);
  end;
  { "import *" binds names that nobody knows here }
  if Name = '*' then
  begin
    if FCur.BlockType <> btModule then
      raise Err('import * only allowed at module level', A);
    Exit;
  end;
  AddDef(StoreName, DEF_IMPORT, A);
end;


procedure TCompileChecker.SymPattern(const P: TJsonValue);
var
  K: string;
  I: Integer;
  L: TJsonValue;
begin
  K := NodeKind(P);
  { a pattern binds the names in it and reads the values }
  if K = 'MatchValue' then
    SymExpr(Fld(P, 'value'))
  else if (K = 'MatchSequence') or (K = 'MatchOr') then
  begin
    L := Fld(P, 'patterns');
    for I := 0 to High(L.Items) do
      SymPattern(L.Items[I]);
  end
  else if K = 'MatchStar' then
  begin
    if FStr(P, 'name') <> '' then
      AddDef(FStr(P, 'name'), DEF_LOCAL, P);
  end
  else if K = 'MatchMapping' then
  begin
    SymSeq(Fld(P, 'keys'));
    L := Fld(P, 'patterns');
    for I := 0 to High(L.Items) do
      SymPattern(L.Items[I]);
    if FStr(P, 'rest') <> '' then
      AddDef(FStr(P, 'rest'), DEF_LOCAL, P);
  end
  else if K = 'MatchClass' then
  begin
    SymExpr(Fld(P, 'cls'));
    L := Fld(P, 'patterns');
    for I := 0 to High(L.Items) do
      SymPattern(L.Items[I]);
    L := Fld(P, 'kwd_patterns');
    for I := 0 to High(L.Items) do
      SymPattern(L.Items[I]);
  end
  else if K = 'MatchAs' then
  begin
    if not IsNull(Fld(P, 'pattern')) then
      SymPattern(Fld(P, 'pattern'));
    if FStr(P, 'name') <> '' then
      AddDef(FStr(P, 'name'), DEF_LOCAL, P);
  end;
end;

procedure TCompileChecker.SymStmt(const S: TJsonValue);
var
  K: string;
  I: Integer;
  L, T, A: TJsonValue;
  Cur: Integer;
  InClass: Boolean;
begin
  K := NodeKind(S);
  if (K = 'FunctionDef') or (K = 'AsyncFunctionDef') then
  begin
    { the name of the function belongs to the block around it }
    AddDef(FStr(S, 'name'), DEF_LOCAL, S);
    A := Fld(S, 'args');
    { defaults and decorators are worked out there as well }
    SymSeq(Fld(A, 'defaults'));
    SymSeq(Fld(A, 'kw_defaults'));
    SymSeq(Fld(S, 'decorator_list'));
    if Length(Fld(S, 'type_params').Items) > 0 then
      { the type parameters are visible in the annotations and in the
        body }
      SymTypeParams(Fld(S, 'type_params'));
    SymAnnotations(A, Fld(S, 'returns'));
    { the parameters and the body have a block of their own }
    EnterBlock(btFunction, S);
    if K = 'AsyncFunctionDef' then
      FCur.Coroutine := True;
    SymArgs(A);
    SymSeq(Fld(S, 'body'));
    ExitBlock;
    if Length(Fld(S, 'type_params').Items) > 0 then
      { leave the block of the type parameters }
      ExitBlock;
  end
  else if K = 'ClassDef' then
  begin
    AddDef(FStr(S, 'name'), DEF_LOCAL, S);
    SymSeq(Fld(S, 'decorator_list'));
    if Length(Fld(S, 'type_params').Items) > 0 then
      SymTypeParams(Fld(S, 'type_params'));
    { the bases may use the type parameters }
    SymSeq(Fld(S, 'bases'));
    SymSeq(Fld(S, 'keywords'));
    EnterBlock(btClass, S);
    SymSeq(Fld(S, 'body'));
    ExitBlock;
    if Length(Fld(S, 'type_params').Items) > 0 then
      ExitBlock;
  end
  else if K = 'TypeAlias' then
  begin
    SymExpr(Fld(S, 'name'));
    InClass := FCur.BlockType = btClass;
    if Length(Fld(S, 'type_params').Items) > 0 then
      SymTypeParams(Fld(S, 'type_params'));
    { the value is worked out later, so it has a block of its own }
    EnterBlock(btTypeAlias, JsonNull);
    FCur.CanSeeClassScope := InClass;
    SymExpr(Fld(S, 'value'));
    ExitBlock;
    if Length(Fld(S, 'type_params').Items) > 0 then
      ExitBlock;
  end
  else if K = 'Return' then
  begin
    if not IsNull(Fld(S, 'value')) then
      SymExpr(Fld(S, 'value'));
  end
  else if K = 'Delete' then
    SymSeq(Fld(S, 'targets'))
  else if K = 'Assign' then
  begin
    SymSeq(Fld(S, 'targets'));
    SymExpr(Fld(S, 'value'));
  end
  else if K = 'AnnAssign' then
  begin
    T := Fld(S, 'target');
    if NodeKind(T) = 'Name' then
    begin
      { a name declared global or nonlocal cannot be annotated }
      Cur := FCur.Lookup(FStr(T, 'id'));
      if ((Cur and (DEF_GLOBAL or DEF_NONLOCAL)) <> 0) and
        (FCur.BlockType <> btModule) and (Fld(S, 'simple').IntValue <> 0) then
      begin
        if (Cur and DEF_GLOBAL) <> 0 then
          raise Err(Format('annotated name ''%s'' can''t be global',
            [FStr(T, 'id')]), S)
        else
          raise Err(Format('annotated name ''%s'' can''t be nonlocal',
            [FStr(T, 'id')]), S);
      end;
      { a plain name is bound even without a value }
      if Fld(S, 'simple').IntValue <> 0 then
        AddDef(FStr(T, 'id'), DEF_ANNOT or DEF_LOCAL, T)
      { a name in brackets is only bound with a value }
      else if not IsNull(Fld(S, 'value')) then
        AddDef(FStr(T, 'id'), DEF_LOCAL, T);
    end
    else
      SymExpr(T);
    SymAnnotation(Fld(S, 'annotation'));
    if not IsNull(Fld(S, 'value')) then
      SymExpr(Fld(S, 'value'));
  end
  else if K = 'AugAssign' then
  begin
    SymExpr(Fld(S, 'target'));
    SymExpr(Fld(S, 'value'));
  end
  else if (K = 'For') or (K = 'AsyncFor') then
  begin
    SymExpr(Fld(S, 'target'));
    SymExpr(Fld(S, 'iter'));
    SymSeq(Fld(S, 'body'));
    SymSeq(Fld(S, 'orelse'));
  end
  else if (K = 'While') or (K = 'If') then
  begin
    SymExpr(Fld(S, 'test'));
    SymSeq(Fld(S, 'body'));
    SymSeq(Fld(S, 'orelse'));
  end
  else if K = 'Match' then
  begin
    SymExpr(Fld(S, 'subject'));
    L := Fld(S, 'cases');
    for I := 0 to High(L.Items) do
    begin
      SymPattern(Fld(L.Items[I], 'pattern'));
      if not IsNull(Fld(L.Items[I], 'guard')) then
        SymExpr(Fld(L.Items[I], 'guard'));
      SymSeq(Fld(L.Items[I], 'body'));
    end;
  end
  else if K = 'Raise' then
  begin
    if not IsNull(Fld(S, 'exc')) then
      SymExpr(Fld(S, 'exc'));
    if not IsNull(Fld(S, 'cause')) then
      SymExpr(Fld(S, 'cause'));
  end
  else if (K = 'Try') or (K = 'TryStar') then
  begin
    SymSeq(Fld(S, 'body'));
    SymSeq(Fld(S, 'orelse'));
    L := Fld(S, 'handlers');
    for I := 0 to High(L.Items) do
    begin
      if not IsNull(Fld(L.Items[I], 'type')) then
        SymExpr(Fld(L.Items[I], 'type'));
      if FStr(L.Items[I], 'name') <> '' then
        { "except X as name" binds the name }
        AddDef(FStr(L.Items[I], 'name'), DEF_LOCAL, L.Items[I]);
      SymSeq(Fld(L.Items[I], 'body'));
    end;
    SymSeq(Fld(S, 'finalbody'));
  end
  else if K = 'Assert' then
  begin
    SymExpr(Fld(S, 'test'));
    if not IsNull(Fld(S, 'msg')) then
      SymExpr(Fld(S, 'msg'));
  end
  else if (K = 'Import') or (K = 'ImportFrom') then
  begin
    L := Fld(S, 'names');
    for I := 0 to High(L.Items) do
      SymAlias(L.Items[I]);
  end
  else if K = 'Global' then
    SymDirective(S, True)
  else if K = 'Nonlocal' then
    SymDirective(S, False)
  else if K = 'Expr' then
    SymExpr(Fld(S, 'value'))
  else if (K = 'With') or (K = 'AsyncWith') then
  begin
    L := Fld(S, 'items');
    for I := 0 to High(L.Items) do
    begin
      SymExpr(Fld(L.Items[I], 'context_expr'));
      if not IsNull(Fld(L.Items[I], 'optional_vars')) then
        SymExpr(Fld(L.Items[I], 'optional_vars'));
    end;
    SymSeq(Fld(S, 'body'));
  end;
end;

{ symtable_raise_if_annotation_block }
procedure TCompileChecker.NotInAnnotation(const What: string;
  const E: TJsonValue);
const
  PLACES: array[btAnnotation .. btTypeParams] of string = (
    'an annotation', 'a TypeVar bound', 'a type alias',
    'the definition of a generic');
begin
  if FCur.BlockType >= btAnnotation then
    raise Err(What + ' cannot be used within ' +
      PLACES[FCur.BlockType], E);
end;

{ symtable_raise_if_comprehension_block and the rest of the expression
  visitor }
procedure TCompileChecker.SymExpr(const E: TJsonValue);
var
  K: string;
  A: TJsonValue;
  Children: TAstNodeArray;
  I: Integer;
begin
  K := NodeKind(E);
  if K = '' then
    Exit;
  if K = 'NamedExpr' then
  begin
    NotInAnnotation('named expression', E);
    SymNamedExpr(E);
  end
  else if (K = 'Yield') or (K = 'YieldFrom') then
  begin
    NotInAnnotation('yield expression', E);
    if not IsNull(Fld(E, 'value')) then
      SymExpr(Fld(E, 'value'));
    { a yield makes the function a generator }
    FCur.Generator := True;
    if FCur.Comprehension <> '' then
      raise Err('''yield'' inside ' + FCur.Comprehension, E);
  end
  else if K = 'Await' then
  begin
    NotInAnnotation('await expression', E);
    SymExpr(Fld(E, 'value'));
    { noted for the rule about comprehensions with await }
    FCur.Coroutine := True;
  end
  else if K = 'Lambda' then
  begin
    if FCur.CanSeeClassScope then
      raise Err('Cannot use lambda in annotation scope within class ' +
        'scope', E);
    A := Fld(E, 'args');
    SymSeq(Fld(A, 'defaults'));
    SymSeq(Fld(A, 'kw_defaults'));
    { a lambda is a function without a name }
    EnterBlock(btFunction, E);
    SymArgs(A);
    SymExpr(Fld(E, 'body'));
    ExitBlock;
  end
  else if K = 'ListComp' then
    SymComprehension(E, 'list comprehension', Fld(E, 'elt'), JsonNull)
  else if K = 'SetComp' then
    SymComprehension(E, 'set comprehension', Fld(E, 'elt'), JsonNull)
  else if K = 'GeneratorExp' then
    SymComprehension(E, 'generator expression', Fld(E, 'elt'), JsonNull)
  else if K = 'DictComp' then
    SymComprehension(E, 'dict comprehension', Fld(E, 'key'),
      Fld(E, 'value'))
  else if K = 'Name' then
  begin
    { the context of the node tells use from assignment }
    if CtxOf(E) = 'Load' then
      AddDef(FStr(E, 'id'), USE, E)
    else
      AddDef(FStr(E, 'id'), DEF_LOCAL, E);
  end
  else
  begin
    { all other expressions only need their parts to be read }
    Children := AstIterChildNodes(E);
    for I := 0 to High(Children) do
      if NodeKind(Children[I]) = 'keyword' then
        SymExpr(Fld(Children[I], 'value'))
      else
        SymExpr(Children[I]);
  end;
end;

procedure TCompileChecker.SymComprehension(const E: TJsonValue;
  const Kind: string; const Elt, Value: TJsonValue);
var
  Gens, G: TJsonValue;
  I: Integer;
  IsGenerator, IsAsync: Boolean;
begin
  if FCur.CanSeeClassScope then
    raise Err('Cannot use comprehension in annotation scope within ' +
      'class scope', E);
  Gens := Fld(E, 'generators');
  IsGenerator := NodeKind(E) = 'GeneratorExp';
  { the outermost iterator is evaluated in the current scope }
  Inc(FCur.CompIterExpr);
  SymExpr(Fld(Gens.Items[0], 'iter'));
  Dec(FCur.CompIterExpr);
  { a comprehension runs like a function of its own }
  EnterBlock(btFunction, E);
  FCur.Comprehension := Kind;
  if Fld(Gens.Items[0], 'is_async').IntValue <> 0 then
    FCur.Coroutine := True;
  { the outermost iterator is received as an argument }
  AddDef('.0', DEF_PARAM, E);
  FCur.CompIterTarget := True;
  SymExpr(Fld(Gens.Items[0], 'target'));
  FCur.CompIterTarget := False;
  SymSeq(Fld(Gens.Items[0], 'ifs'));
  { the other "for" parts are read inside the new block }
  for I := 1 to High(Gens.Items) do
  begin
    G := Gens.Items[I];
    FCur.CompIterTarget := True;
    SymExpr(Fld(G, 'target'));
    FCur.CompIterTarget := False;
    Inc(FCur.CompIterExpr);
    SymExpr(Fld(G, 'iter'));
    Dec(FCur.CompIterExpr);
    SymSeq(Fld(G, 'ifs'));
    if Fld(G, 'is_async').IntValue <> 0 then
      FCur.Coroutine := True;
  end;
  if not IsNull(Value) then
    SymExpr(Value);
  SymExpr(Elt);
  FCur.Generator := IsGenerator;
  { an await in a list, set or dict comprehension also makes the function
    around it wait }
  IsAsync := FCur.Coroutine and not IsGenerator;
  ExitBlock;
  if IsAsync then
    FCur.Coroutine := True;
end;

procedure TCompileChecker.SymNamedExpr(const E: TJsonValue);
var
  Target: TJsonValue;
  Name: string;
  Ste: TSymEntry;
  InScope: Integer;
begin
  if FCur.CompIterExpr > 0 then
    raise Err('assignment expression cannot be used in a comprehension ' +
      'iterable expression', E);
  Target := Fld(E, 'target');
  if FCur.Comprehension <> '' then
  begin
    { symtable_extend_namedexpr_scope: the nearest enclosing scope that
      is not a comprehension }
    Name := FStr(Target, 'id');
    Ste := FCur;
    while Ste <> nil do
    begin
      if Ste.Comprehension <> '' then
      begin
        InScope := Ste.Lookup(Name);
        { the loop's own variable cannot be the target }
        if ((InScope and DEF_COMP_ITER) <> 0) and
          ((InScope and DEF_LOCAL) <> 0) then
          raise Err(Format('assignment expression cannot rebind ' +
            'comprehension iteration variable ''%s''', [Name]), Target);
        Ste := Ste.Parent;
        Continue;
      end;
      { the name belongs to the function around the comprehension }
      if Ste.BlockType = btFunction then
      begin
        if (Ste.Lookup(Name) and DEF_GLOBAL) <> 0 then
          AddDef(Name, DEF_GLOBAL, Target)
        else
          AddDef(Name, DEF_NONLOCAL, Target);
        RecordDirective(Name, Target);
        AddDefHelper(Name, DEF_LOCAL, Ste, Target);
        Break;
      end;
      { at the top level it becomes a global name }
      if Ste.BlockType = btModule then
      begin
        AddDef(Name, DEF_GLOBAL, Target);
        RecordDirective(Name, Target);
        AddDefHelper(Name, DEF_GLOBAL, Ste, Target);
        Break;
      end;
      { a class body and the scopes of types cannot take it }
      case Ste.BlockType of
        btClass: Name := 'in a class body';
        btTypeVarBound: Name := 'in a TypeVar bound';
        btTypeAlias: Name := 'in a type alias';
        btTypeParams: Name := 'within the definition of a generic';
      else
        { the block of an annotation has no rule of its own }
        Ste := Ste.Parent;
        Continue;
      end;
      raise Err('assignment expression within a comprehension cannot ' +
        'be used ' + Name, Target);
    end;
  end;
  { the value first and then the target, as the program runs them }
  SymExpr(Fld(E, 'value'));
  SymExpr(Target);
end;

{ analyze_block and analyze_name: the global and nonlocal declarations }
procedure TCompileChecker.Analyze(Ste: TSymEntry;
  OuterBound, OuterTypeParams: TStringList);
var
  I, J, Fl: Integer;
  Name: string;
  Local, NewBound, Bound, TypeParams: TStringList;
  Child: TSymEntry;

  procedure Discard(L: TStringList);
  var
    K: Integer;
  begin
    if L <> nil then
      for K := L.Count - 1 downto 0 do
        if L[K] = Name then
          L.Delete(K);
  end;

  function Directive: TJsonValue;
  var
    { the node of the first declaration of the name, for the error }
    D: Integer;
  begin
    for D := 0 to High(Ste.DirNames) do
      if Ste.DirNames[D] = Name then
        Exit(Ste.DirNodes[D]);
    Result := JsonNull;
  end;

begin
  { Bound holds the names that the functions around this block bind; it
    is nil for the module.  TypeParams are the names that belong to type
    parameters.  Both are changed here, so they are copies }
  Bound := nil;
  Local := TStringList.Create;
  NewBound := TStringList.Create;
  TypeParams := TStringList.Create;
  try
    TypeParams.CaseSensitive := True;
    if OuterTypeParams <> nil then
      TypeParams.Assign(OuterTypeParams);
    if OuterBound <> nil then
    begin
      Bound := TStringList.Create;
      Bound.CaseSensitive := True;
      Bound.Assign(OuterBound);
    end;
    Local.CaseSensitive := True;
    NewBound.CaseSensitive := True;
    { the class namespace has no effect on the names that nested
      functions see }
    if (Ste.BlockType = btClass) and (Bound <> nil) then
      NewBound.AddStrings(Bound);
    for I := 0 to Ste.Names.Count - 1 do
    begin
      Name := Ste.Names[I];
      Fl := Ste.Flags[I];
      if (Fl and DEF_GLOBAL) <> 0 then
      begin
        { a name cannot be declared both ways }
        if (Fl and DEF_NONLOCAL) <> 0 then
          raise Err(Format('name ''%s'' is nonlocal and global', [Name]),
            Directive);
        Discard(Bound);
        Continue;
      end;
      if (Fl and DEF_NONLOCAL) <> 0 then
      begin
        { the module has nothing around it }
        if Bound = nil then
          raise Err('nonlocal declaration not allowed at module level',
            Directive);
        { nonlocal needs a function around it that binds the name }
        if Bound.IndexOf(Name) < 0 then
          raise Err(Format('no binding for nonlocal ''%s'' found', [Name]),
            Directive);
        if TypeParams.IndexOf(Name) >= 0 then
          raise Err(Format('nonlocal binding not allowed for type ' +
            'parameter ''%s''', [Name]), Directive);
        Continue;
      end;
      { the name belongs to this block }
      if (Fl and DEF_BOUND) <> 0 then
      begin
        Local.Add(Name);
        Discard(TypeParams);
        if (Fl and DEF_TYPE_PARAM) <> 0 then
          TypeParams.Add(Name);
      end;
    end;
    if Ste.BlockType <> btClass then
    begin
      { functions show their names to the blocks inside, a class does not }
      if Ste.BlockType in [btFunction, btTypeVarBound .. btTypeParams] then
        NewBound.AddStrings(Local);
      if Bound <> nil then
        NewBound.AddStrings(Bound);
    end
    else
    begin
      { inside a class these two names are always there for its methods }
      NewBound.Add('__class__');
      NewBound.Add('__classdict__');
    end;
    for J := 0 to Ste.Children.Count - 1 do
    begin
      Child := TSymEntry(Ste.Children[J]);
      { an annotation that stays a string has no effect on the names }
      if Child.BlockType <> btAnnotation then
        Analyze(Child, NewBound, TypeParams);
    end;
  finally
    Bound.Free;
    TypeParams.Free;
    Local.Free;
    NewBound.Free;
  end;
end;

{ ---- compile.c ---- }

function TCompileChecker.SteOf(const N: TJsonValue): TSymEntry;
var
  I: Integer;
begin
  { nil when the first walk made no block for the node }
  I := FKeys.IndexOf(KeyOf(N));
  if I < 0 then
    Result := nil
  else
    Result := TSymEntry(FKeys.Objects[I]);
end;

{ IS_TOP_LEVEL_AWAIT }
function TCompileChecker.IsTopLevelAwait: Boolean;
begin
  Result := TopLevelAwait and (FUnitKind = ukModule);
end;

function TCompileChecker.IsFunctionLike: Boolean;
begin
  Result := FUnitKind in [ukFunction, ukAsyncFunction, ukLambda,
    ukComprehension, ukTypeParams];
end;

{ forbidden_name }
procedure TCompileChecker.NameOp(const Name: string; const Ctx: string;
  const Loc: TJsonValue);
begin
  { __debug__ is the only name that can be read but not changed }
  if Name <> '__debug__' then
    Exit;
  if Ctx = 'Store' then
    raise Err('cannot assign to __debug__', Loc);
  if Ctx = 'Del' then
    raise Err('cannot delete __debug__', Loc);
end;

procedure TCompileChecker.CheckDebugArgs(const A: TJsonValue);

  procedure Seq(const L: TJsonValue);
  var
    I: Integer;
  begin
    for I := 0 to High(L.Items) do
      NameOp(FStr(L.Items[I], 'arg'), 'Store', L.Items[I]);
  end;

begin
  Seq(Fld(A, 'posonlyargs'));
  Seq(Fld(A, 'args'));
  if not IsNull(Fld(A, 'vararg')) then
    NameOp(FStr(Fld(A, 'vararg'), 'arg'), 'Store', Fld(A, 'vararg'));
  Seq(Fld(A, 'kwonlyargs'));
  if not IsNull(Fld(A, 'kwarg')) then
    NameOp(FStr(Fld(A, 'kwarg'), 'arg'), 'Store', Fld(A, 'kwarg'));
end;

procedure TCompileChecker.ValidateKeywords(const Kws: TJsonValue);
var
  I, J: Integer;
  Arg: string;
begin
  { no keyword may be given twice }
  for I := 0 to High(Kws.Items) do
  begin
    Arg := FStr(Kws.Items[I], 'arg');
    { "**mapping" has no name }
    if Arg = '' then
      Continue;
    NameOp(Arg, 'Store', Kws.Items[I]);
    for J := I + 1 to High(Kws.Items) do
      if FStr(Kws.Items[J], 'arg') = Arg then
        raise Err('keyword argument repeated: ' + Arg, Kws.Items[J]);
  end;
end;

procedure TCompileChecker.CSeq(const V: TJsonValue);
var
  I: Integer;
begin
  if V.Kind <> jkArray then
    Exit;
  for I := 0 to High(V.Items) do
    if not IsNull(V.Items[I]) then
      CExpr(V.Items[I]);
end;

procedure TCompileChecker.CBody(const Body: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Body.Items) do
    CStmt(Body.Items[I]);
end;

procedure TCompileChecker.CArgDefaults(const A: TJsonValue);
begin
  CSeq(Fld(A, 'defaults'));
  CSeq(Fld(A, 'kw_defaults'));
end;

{ compiler_warn: where a filter makes the warning an error, it is a
  SyntaxError, as that has a more accurate place }
procedure TCompileChecker.Warn(const Msg: string; const N: TJsonValue);
begin
  try
    Warnings.WarnExplicit(Msg, ESyntaxWarning, FFilename,
      PosOf(N, '_lineno'), '');
  except
    on ESyntaxWarning do
      raise Err(Msg, N);
  end;
end;

{ infer_type: the name of the type that an expression will have, or '' when
  that is not known }
function InferType(const E: TJsonValue): string;
begin
  case NodeKind(E) of
    'Tuple': Result := 'tuple';
    'List', 'ListComp': Result := 'list';
    'Dict', 'DictComp': Result := 'dict';
    'Set', 'SetComp': Result := 'set';
    'GeneratorExp': Result := 'generator';
    'Lambda': Result := 'function';
    'JoinedStr', 'FormattedValue': Result := 'str';
    'Constant':
      Result := AstOpt.AstConstTypeName(AstOpt.AstConstValue(E));
  else
    Result := '';
  end;
end;

{ check_is_arg: False for a constant other than None, True, False and
  Ellipsis }
function IsArg(const E: TJsonValue): Boolean;
var
  T: string;
begin
  if NodeKind(E) <> 'Constant' then
    Exit(True);
  T := InferType(E);
  Result := (T = 'NoneType') or (T = 'bool') or (T = 'ellipsis');
end;

{ check_compare: "is" with a literal }
procedure TCompileChecker.CheckCompare(const E: TJsonValue);
var
  Ops, Args, Left, Literal: TJsonValue;
  I: Integer;
  Op: string;
begin
  Ops := Fld(E, 'ops');
  Args := Fld(E, 'comparators');
  Left := Fld(E, 'left');
  for I := 0 to High(Ops.Items) do
  begin
    Op := NodeKind(Ops.Items[I]);
    if ((Op = 'Is') or (Op = 'IsNot')) and
      not (IsArg(Left) and IsArg(Args.Items[I])) then
    begin
      if IsArg(Left) then
        Literal := Args.Items[I]
      else
        Literal := Left;
      { one warning for each comparison }
      if Op = 'Is' then
        Warn('"is" with ''' + InferType(Literal) + ''' literal. ' +
          'Did you mean "=="?', E)
      else
        Warn('"is not" with ''' + InferType(Literal) + ''' literal. ' +
          'Did you mean "!="?', E);
      Exit;
    end;
    Left := Args.Items[I];
  end;
end;

{ check_caller: a call of something that is no function }
procedure TCompileChecker.CheckCaller(const E: TJsonValue);
var
  T: string;
begin
  T := InferType(E);
  if (T <> '') and (T <> 'function') then
    Warn('''' + T + ''' object is not callable; perhaps you missed a ' +
      'comma?', E);
end;

procedure TCompileChecker.CheckSubscripter(const E: TJsonValue);
var
  T: string;
begin
  T := InferType(E);
  case T of
    'NoneType', 'ellipsis', 'bool', 'int', 'float', 'complex', 'set',
    'frozenset', 'generator', 'function':
      Warn('''' + T + ''' object is not subscriptable; perhaps you ' +
        'missed a comma?', E);
  end;
end;

procedure TCompileChecker.CheckIndex(const E, S: TJsonValue);
var
  T, Idx: string;
begin
  Idx := InferType(S);
  if (Idx = '') or (Idx = 'int') or (Idx = 'bool') then
    Exit;
  T := InferType(E);
  if (T = 'str') or (T = 'bytes') or (T = 'tuple') or (T = 'list') then
    Warn(T + ' indices must be integers or slices, not ' + Idx + '; ' +
      'perhaps you missed a comma?', E);
end;

{ compiler_type_params }
procedure TCompileChecker.CTypeParams(const TP: TJsonValue);
var
  I: Integer;
  P: TJsonValue;
  U: TSavedUnit;
begin
  if TP.Kind <> jkArray then
    Exit;
  for I := 0 to High(TP.Items) do
  begin
    P := TP.Items[I];
    if (NodeKind(P) = 'TypeVar') and not IsNull(Fld(P, 'bound')) then
    begin
      U := EnterUnit(ukTypeParams, nil);
      CExpr(Fld(P, 'bound'));
      LeaveUnit(U);
    end;
    NameOp(FStr(P, 'name'), 'Store', P);
  end;
end;

{ compiler_enter_scope: a unit starts with no blocks around it }
function TCompileChecker.EnterUnit(Kind: TUnitKind;
  Ste: TSymEntry): TSavedUnit;
begin
  Result.Kind := FUnitKind;
  Result.Ste := FUnitSte;
  Result.Blocks := FBlocks;
  FUnitKind := Kind;
  FUnitSte := Ste;
  FBlocks := nil;
end;

{ compiler_exit_scope }
procedure TCompileChecker.LeaveUnit(const U: TSavedUnit);
begin
  FUnitKind := U.Kind;
  FUnitSte := U.Ste;
  FBlocks := U.Blocks;
end;

procedure TCompileChecker.PushBlock(B: TFBlockKind; const S: TJsonValue);
const
  CO_MAXBLOCKS = 21;
begin
  if Length(FBlocks) >= CO_MAXBLOCKS then
    raise Err('too many statically nested blocks', S);
  SetLength(FBlocks, Length(FBlocks) + 1);
  FBlocks[High(FBlocks)].Kind := B;
  if B = fbFinally then
    FBlocks[High(FBlocks)].Final := Fld(S, 'finalbody')
  else
    FBlocks[High(FBlocks)].Final := JsonNull;
end;

procedure TCompileChecker.PopBlock;
begin
  SetLength(FBlocks, Length(FBlocks) - 1);
end;

{ compiler_unwind_fblock_stack and compiler_unwind_fblock: what return, break
  and continue do on their way out of the blocks. The statements of a
  "finally" are compiled for each of them. Loc is the place of the errors,
  Value tells that a value is kept meanwhile. With ToLoop it stops at the
  first loop and gives True. }
function TCompileChecker.UnwindStack(var Loc: TJsonValue; Value,
  ToLoop: Boolean): Boolean;
var
  Top: TFBlock;
begin
  Result := False;
  if Length(FBlocks) = 0 then
    Exit;
  Top := FBlocks[High(FBlocks)];
  if Top.Kind = fbExceptStar then
    raise Err('''break'', ''continue'' and ''return'' cannot appear in ' +
      'an except* block', Loc);
  if ToLoop and (Top.Kind = fbLoop) then
    Exit(True);
  PopBlock;
  if Top.Kind = fbFinally then
  begin
    if Value then
      PushBlock(fbOther, Loc);
    CBody(Top.Final);
    if Value then
      PopBlock;
  end;
  { what follows has no place of its own }
  if Top.Kind in [fbFinally, fbWith] then
    Loc := JsonNull;
  Result := UnwindStack(Loc, Value, ToLoop);
  SetLength(FBlocks, Length(FBlocks) + 1);
  FBlocks[High(FBlocks)] := Top;
end;

{ compiler_function: the body is compiled in a unit of its own }
procedure TCompileChecker.CFunction(const S: TJsonValue; IsAsync: Boolean);
var
  A, Returns, VarAnn: TJsonValue;
  Outer, U: TSavedUnit;
  Kind: TUnitKind;
  Generic: Boolean;

  procedure Ann(const L: TJsonValue);
  var
    I: Integer;
  begin
    for I := 0 to High(L.Items) do
      if not IsNull(Fld(L.Items[I], 'annotation')) then
        CExpr(Fld(L.Items[I], 'annotation'));
  end;

begin
  { the parts outside the body are compiled in the unit around the function }
  A := Fld(S, 'args');
  CheckDebugArgs(A);
  CSeq(Fld(S, 'decorator_list'));
  CArgDefaults(A);
  Generic := Length(Fld(S, 'type_params').Items) > 0;
  if Generic then
    Outer := EnterUnit(ukTypeParams, nil);
  CTypeParams(Fld(S, 'type_params'));
  { compiler_visit_annotations, unless they are strings
    (from __future__ import annotations) }
  if (FFutureFeatures and CO_FUTURE_ANNOTATIONS) = 0 then
  begin
    Ann(Fld(A, 'args'));
    Ann(Fld(A, 'posonlyargs'));
    if (not IsNull(Fld(A, 'vararg'))) and
      not IsNull(Fld(Fld(A, 'vararg'), 'annotation')) then
    begin
      VarAnn := Fld(Fld(A, 'vararg'), 'annotation');
      { "*args: *Ts" }
      if NodeKind(VarAnn) = 'Starred' then
        CExpr(Fld(VarAnn, 'value'))
      else
        CExpr(VarAnn);
    end;
    Ann(Fld(A, 'kwonlyargs'));
    if (not IsNull(Fld(A, 'kwarg'))) and
      not IsNull(Fld(Fld(A, 'kwarg'), 'annotation')) then
      CExpr(Fld(Fld(A, 'kwarg'), 'annotation'));
    Returns := Fld(S, 'returns');
    if not IsNull(Returns) then
      CExpr(Returns);
  end;
  { the body starts with no loops around it, so keep those of the caller }
  if IsAsync then
    Kind := ukAsyncFunction
  else
    Kind := ukFunction;
  U := EnterUnit(Kind, SteOf(S));
  { a generator or a coroutine has a block for StopIteration }
  if (FUnitSte <> nil) and (FUnitSte.Coroutine or FUnitSte.Generator) then
    PushBlock(fbOther, S);
  CBody(Fld(S, 'body'));
  LeaveUnit(U);
  if Generic then
    LeaveUnit(Outer);
  { the name is bound last }
  NameOp(FStr(S, 'name'), 'Store', S);
end;

{ compiler_break and compiler_continue }
procedure TCompileChecker.CLoopControl(const S: TJsonValue;
  const What: string);
var
  Loc: TJsonValue;
begin
  { look outwards for the loop to which the statement belongs }
  Loc := S;
  if UnwindStack(Loc, False, True) then
    Exit;
  if What = 'break' then
    raise Err('''break'' outside loop', S)
  else
    raise Err('''continue'' not properly in loop', S);
end;

procedure TCompileChecker.CTry(const S: TJsonValue; Star: Boolean);
var
  Handlers, H: TJsonValue;
  I: Integer;
  HasFinally: Boolean;
begin
  { compiler_try_finally around compiler_try_except: the body, the else
    block, the handlers, then the finally block }
  HasFinally := Length(Fld(S, 'finalbody').Items) > 0;
  if HasFinally then
    PushBlock(fbFinally, S);
  { without a handler there is only the "finally" }
  if Length(Fld(S, 'handlers').Items) = 0 then
    CBody(Fld(S, 'body'))
  else
  begin
    PushBlock(fbOther, S);
    CBody(Fld(S, 'body'));
    PopBlock;
    CBody(Fld(S, 'orelse'));
    { the block that holds the exception }
    if Star then
      PushBlock(fbExceptStar, S)
    else
      PushBlock(fbOther, S);
  end;
  { the handlers come after the else block here, because CPython compiles them
    in this order, which decides the error that is reported first }
  Handlers := Fld(S, 'handlers');
  for I := 0 to High(Handlers.Items) do
  begin
    H := Handlers.Items[I];
    { a bare except catches everything, so none may follow it }
    if (not Star) and IsNull(Fld(H, 'type')) and (I < High(Handlers.Items))
      then
      raise Err('default ''except:'' must be last', H);
    if not IsNull(Fld(H, 'type')) then
      CExpr(Fld(H, 'type'));
    if FStr(H, 'name') <> '' then
      NameOp(FStr(H, 'name'), 'Store', H);
    PushBlock(fbOther, H);
    CBody(Fld(H, 'body'));
    PopBlock;
  end;
  if Length(Handlers.Items) > 0 then
    PopBlock;
  if not HasFinally then
    Exit;
  PopBlock;
  { it is compiled once for the normal way, and once for an exception }
  CBody(Fld(S, 'finalbody'));
  PushBlock(fbOther, JsonNull);
  CBody(Fld(S, 'finalbody'));
  PopBlock;
end;

procedure TCompileChecker.CStmt(const S: TJsonValue);
var
  K: string;
  I: Integer;
  L, T, V: TJsonValue;
  Outer, U: TSavedUnit;
  Generic: Boolean;
begin
  K := NodeKind(S);
  if K = 'FunctionDef' then
    CFunction(S, False)
  else if K = 'AsyncFunctionDef' then
    CFunction(S, True)
  else if K = 'ClassDef' then
  begin
    CSeq(Fld(S, 'decorator_list'));
    Generic := Length(Fld(S, 'type_params').Items) > 0;
    if Generic then
      Outer := EnterUnit(ukTypeParams, nil);
    CTypeParams(Fld(S, 'type_params'));
    { the class body has a block of its own and no loops around it }
    U := EnterUnit(ukClass, SteOf(S));
    CBody(Fld(S, 'body'));
    LeaveUnit(U);
    { compiler_call_helper for the bases and keywords }
    ValidateKeywords(Fld(S, 'keywords'));
    L := Fld(S, 'bases');
    for I := 0 to High(L.Items) do
      if NodeKind(L.Items[I]) = 'Starred' then
        CExpr(Fld(L.Items[I], 'value'))
      else
        CExpr(L.Items[I]);
    L := Fld(S, 'keywords');
    for I := 0 to High(L.Items) do
      CExpr(Fld(L.Items[I], 'value'));
    if Generic then
      LeaveUnit(Outer);
    NameOp(FStr(S, 'name'), 'Store', S);
  end
  else if K = 'Return' then
  begin
    { a return is only right in a function }
    if not IsFunctionLike then
      raise Err('''return'' outside function', S);
    V := Fld(S, 'value');
    { a generator that awaits cannot give a value back }
    if (not IsNull(V)) and (FUnitSte <> nil) and FUnitSte.Coroutine and
      FUnitSte.Generator then
      raise Err('''return'' with value in async generator', S);
    if not IsNull(V) then
      CExpr(V);
    { the error of an except* block is shown at a constant, too }
    T := S;
    if NodeKind(V) = 'Constant' then
      T := V;
    if IsNull(V) or (PosOf(V, '_lineno') <> PosOf(S, '_lineno')) then
      T := S;
    UnwindStack(T, (not IsNull(V)) and (NodeKind(V) <> 'Constant'), False);
  end
  else if K = 'Delete' then
    CSeq(Fld(S, 'targets'))
  else if K = 'Assign' then
  begin
    CExpr(Fld(S, 'value'));
    CSeq(Fld(S, 'targets'));
  end
  else if K = 'AugAssign' then
  begin
    T := Fld(S, 'target');
    { the target is read as well as written, so its parts are visited once }
    if NodeKind(T) = 'Name' then
    begin
      CExpr(Fld(S, 'value'));
      NameOp(FStr(T, 'id'), 'Store', T);
    end
    else if NodeKind(T) = 'Attribute' then
    begin
      CExpr(Fld(T, 'value'));
      CExpr(Fld(S, 'value'));
    end
    else
    begin
      CExpr(Fld(T, 'value'));
      CExpr(Fld(T, 'slice'));
      CExpr(Fld(S, 'value'));
    end;
  end
  else if K = 'AnnAssign' then
  begin
    { compiler_annassign }
    T := Fld(S, 'target');
    if not IsNull(Fld(S, 'value')) then
    begin
      CExpr(Fld(S, 'value'));
      CExpr(T);
    end;
    if NodeKind(T) = 'Name' then
    begin
      { an annotated name is checked as if it were assigned, even without a
        value }
      NameOp(FStr(T, 'id'), 'Store', S);
      if (Fld(S, 'simple').IntValue <> 0) and
        (FUnitKind in [ukModule, ukClass]) and
        ((FFutureFeatures and CO_FUTURE_ANNOTATIONS) = 0) then
        CExpr(Fld(S, 'annotation'));
    end
    else if NodeKind(T) = 'Attribute' then
    begin
      NameOp(FStr(T, 'attr'), 'Store', S);
      { without a value the parts of the target were not visited yet }
      if IsNull(Fld(S, 'value')) then
        CExpr(Fld(T, 'value'));
    end
    else if NodeKind(T) = 'Subscript' then
    begin
      if IsNull(Fld(S, 'value')) then
      begin
        CExpr(Fld(T, 'value'));
        CExpr(Fld(T, 'slice'));
      end;
    end;
    { check_annotation: the annotation of a complex target is evaluated
      in a module or a class }
    if (Fld(S, 'simple').IntValue = 0) and
      ((FFutureFeatures and CO_FUTURE_ANNOTATIONS) = 0) and
      (FUnitKind in [ukModule, ukClass]) then
      CExpr(Fld(S, 'annotation'));
  end
  else if (K = 'For') or (K = 'AsyncFor') then
  begin
    if (K = 'AsyncFor') and (FUnitKind <> ukAsyncFunction) and
      not IsTopLevelAwait then
      raise Err('''async for'' outside async function', S);
    if K = 'AsyncFor' then
      CExpr(Fld(S, 'iter'));
    { break and continue are allowed in the body, not in the else block }
    PushBlock(fbLoop, S);
    if K = 'For' then
      CExpr(Fld(S, 'iter'));
    { the target is assigned in each turn, after the source is known }
    CExpr(Fld(S, 'target'));
    CBody(Fld(S, 'body'));
    PopBlock;
    CBody(Fld(S, 'orelse'));
  end
  else if K = 'While' then
  begin
    PushBlock(fbLoop, S);
    CExpr(Fld(S, 'test'));
    CBody(Fld(S, 'body'));
    { the test is compiled again for the end of the loop }
    CExpr(Fld(S, 'test'));
    PopBlock;
    CBody(Fld(S, 'orelse'));
  end
  else if K = 'If' then
  begin
    CExpr(Fld(S, 'test'));
    CBody(Fld(S, 'body'));
    CBody(Fld(S, 'orelse'));
  end
  else if K = 'Match' then
    CMatch(S)
  else if K = 'Raise' then
  begin
    if not IsNull(Fld(S, 'exc')) then
      CExpr(Fld(S, 'exc'));
    if not IsNull(Fld(S, 'cause')) then
      CExpr(Fld(S, 'cause'));
  end
  else if K = 'Try' then
    CTry(S, False)
  else if K = 'TryStar' then
    CTry(S, True)
  else if K = 'Assert' then
  begin
    T := Fld(S, 'test');
    if ((NodeKind(T) = 'Tuple') and (Length(Fld(T, 'elts').Items) > 0)) or
      ((InferType(T) = 'tuple') and (NodeKind(T) = 'Constant') and
      (Length(AstOpt.AstConstValue(T).Items) > 0)) then
      Warn('assertion is always true, perhaps remove parentheses?', S);
    CExpr(T);
    if not IsNull(Fld(S, 'msg')) then
      CExpr(Fld(S, 'msg'));
  end
  else if K = 'Import' then
  begin
    L := Fld(S, 'names');
    for I := 0 to High(L.Items) do
    begin
      V := L.Items[I];
      { the bound name is the one after "as", or the first part of a dotted
        name }
      if FStr(V, 'asname') <> '' then
        NameOp(FStr(V, 'asname'), 'Store', S)
      else if Pos('.', FStr(V, 'name')) > 0 then
        NameOp(Copy(FStr(V, 'name'), 1, Pos('.', FStr(V, 'name')) - 1),
          'Store', S)
      else
        NameOp(FStr(V, 'name'), 'Store', S);
    end;
  end
  else if K = 'ImportFrom' then
  begin
    { location_is_after(LOC(s), c->c_future.ff_location) }
    if (FStr(S, 'module') = '__future__') and
      { a later __future__ import has no effect, so it is an error }
      ((PosOf(S, '_lineno') > FFutureLine) or
      ((PosOf(S, '_lineno') = FFutureLine) and
      (PosOf(S, '_col') > FFutureEndCol))) then
      raise Err('from __future__ imports must occur at the beginning of ' +
        'the file', S);
    L := Fld(S, 'names');
    for I := 0 to High(L.Items) do
    begin
      V := L.Items[I];
      { "import *" has no names to check }
      if (I = 0) and (FStr(V, 'name') = '*') then
        Break;
      if FStr(V, 'asname') <> '' then
        NameOp(FStr(V, 'asname'), 'Store', S)
      else
        NameOp(FStr(V, 'name'), 'Store', S);
    end;
  end
  else if K = 'Expr' then
  begin
    { a constant alone has no effect and CPython drops it }
    if NodeKind(Fld(S, 'value')) <> 'Constant' then
      CExpr(Fld(S, 'value'));
  end
  else if K = 'Break' then
    CLoopControl(S, 'break')
  else if K = 'Continue' then
    CLoopControl(S, 'continue')
  else if (K = 'With') or (K = 'AsyncWith') then
  begin
    if (K = 'AsyncWith') and (FUnitKind <> ukAsyncFunction) and
      not IsTopLevelAwait then
      raise Err('''async with'' outside async function', S);
    L := Fld(S, 'items');
    for I := 0 to High(L.Items) do
    begin
      CExpr(Fld(L.Items[I], 'context_expr'));
      { each of them has a block around what follows }
      PushBlock(fbWith, Fld(L.Items[I], 'context_expr'));
      if not IsNull(Fld(L.Items[I], 'optional_vars')) then
        CExpr(Fld(L.Items[I], 'optional_vars'));
    end;
    CBody(Fld(S, 'body'));
    for I := 0 to High(L.Items) do
      PopBlock;
  end
  else if K = 'TypeAlias' then
  begin
    Outer := EnterUnit(ukTypeParams, nil);
    CTypeParams(Fld(S, 'type_params'));
    U := EnterUnit(ukFunction, nil);
    CExpr(Fld(S, 'value'));
    LeaveUnit(U);
    LeaveUnit(Outer);
    NameOp(FStr(Fld(S, 'name'), 'id'), 'Store', S);
  end;
end;

procedure TCompileChecker.CExpr(const E: TJsonValue);
var
  K: string;
  I, N, Star: Integer;
  L, A, V: TJsonValue;
  U: TSavedUnit;
  Children: TAstNodeArray;
begin
  K := NodeKind(E);
  if K = '' then
    Exit;
  if K = 'NamedExpr' then
  begin
    CExpr(Fld(E, 'value'));
    NameOp(FStr(Fld(E, 'target'), 'id'), 'Store', Fld(E, 'target'));
  end
  else if K = 'Lambda' then
  begin
    A := Fld(E, 'args');
    CheckDebugArgs(A);
    CArgDefaults(A);
    { a lambda is a unit of its own, like a function }
    U := EnterUnit(ukLambda, SteOf(E));
    CExpr(Fld(E, 'body'));
    LeaveUnit(U);
  end
  else if K = 'Dict' then
  begin
    L := Fld(E, 'keys');
    V := Fld(E, 'values');
    for I := 0 to High(L.Items) do
    begin
      { no key stands for "**mapping" }
      if not IsNull(L.Items[I]) then
        CExpr(L.Items[I]);
      CExpr(V.Items[I]);
    end;
  end
  else if (K = 'ListComp') or (K = 'SetComp') or (K = 'DictComp') then
    CComprehension(E, False)
  else if K = 'GeneratorExp' then
    CComprehension(E, True)
  else if K = 'Await' then
  begin
    { "await" needs a function, and the right kind of one }
    if not IsFunctionLike and not IsTopLevelAwait then
      raise Err('''await'' outside function', E);
    if not (FUnitKind in [ukAsyncFunction, ukComprehension]) and
      not IsTopLevelAwait then
      raise Err('''await'' outside async function', E);
    CExpr(Fld(E, 'value'));
  end
  else if K = 'Yield' then
  begin
    if not IsFunctionLike then
      raise Err('''yield'' outside function', E);
    if not IsNull(Fld(E, 'value')) then
      CExpr(Fld(E, 'value'));
  end
  else if K = 'YieldFrom' then
  begin
    if not IsFunctionLike then
      raise Err('''yield from'' outside function', E);
    { an async function cannot be a plain generator that passes on another one
      }
    if FUnitKind = ukAsyncFunction then
      raise Err('''yield from'' inside async function', E);
    CExpr(Fld(E, 'value'));
  end
  else if K = 'Call' then
  begin
    ValidateKeywords(Fld(E, 'keywords'));
    CheckCaller(Fld(E, 'func'));
    CExpr(Fld(E, 'func'));
    L := Fld(E, 'args');
    for I := 0 to High(L.Items) do
      { the star of an argument is fine here, so only its value is visited }
      if NodeKind(L.Items[I]) = 'Starred' then
        CExpr(Fld(L.Items[I], 'value'))
      else
        CExpr(L.Items[I]);
    L := Fld(E, 'keywords');
    for I := 0 to High(L.Items) do
      CExpr(Fld(L.Items[I], 'value'));
  end
  else if K = 'Attribute' then
  begin
    CExpr(Fld(E, 'value'));
    { only the assignment to an attribute can be refused }
    if CtxOf(E) = 'Store' then
      NameOp(FStr(E, 'attr'), 'Store', E);
  end
  else if K = 'Starred' then
  begin
    { the Starred nodes of displays, calls and unpacking are handled
      where they stand }
    if CtxOf(E) = 'Store' then
      raise Err('starred assignment target must be in a list or tuple', E)
    else
      raise Err('can''t use starred expression here', E);
  end
  else if K = 'Name' then
    NameOp(FStr(E, 'id'), CtxOf(E), E)
  else if (K = 'List') or (K = 'Tuple') or (K = 'Set') then
  begin
    L := Fld(E, 'elts');
    { a list or a tuple as a target may have one starred item }
    if (K <> 'Set') and (CtxOf(E) = 'Store') then
    begin
      { unpack_helper }
      N := Length(L.Items);
      Star := -1;
      for I := 0 to N - 1 do
        if NodeKind(L.Items[I]) = 'Starred' then
        begin
          if Star >= 0 then
            raise Err('multiple starred expressions in assignment', E);
          { the count before and after the star must fit the instruction's
            argument }
          if (I >= 256) or (N - I - 1 >= (High(Integer) shr 8)) then
            raise Err('too many expressions in star-unpacking assignment',
              E);
          Star := I;
        end;
    end;
    for I := 0 to High(L.Items) do
      if NodeKind(L.Items[I]) = 'Starred' then
        CExpr(Fld(L.Items[I], 'value'))
      else
        CExpr(L.Items[I]);
  end
  else if K = 'Constant' then
  else
  begin
    if K = 'Compare' then
      CheckCompare(E)
    else if (K = 'Subscript') and (CtxOf(E) = 'Load') then
    begin
      CheckSubscripter(Fld(E, 'value'));
      CheckIndex(Fld(E, 'value'), Fld(E, 'slice'));
    end;
    { all other expressions: visit the parts }
    Children := AstIterChildNodes(E);
    for I := 0 to High(Children) do
      CExpr(Children[I]);
  end;
end;

{ compiler_comprehension }
procedure TCompileChecker.CComprehension(const E: TJsonValue;
  IsGenExp: Boolean);
var
  Gens, G: TJsonValue;
  I: Integer;
  Ste: TSymEntry;
  U: TSavedUnit;
begin
  Gens := Fld(E, 'generators');
  Ste := SteOf(E);
  { the first source is worked out outside the comprehension: before it when
    that is compiled in line, else after it }
  if not IsGenExp then
    CExpr(Fld(Gens.Items[0], 'iter'));
  { a comprehension that awaits needs an async function around it }
  if (Ste <> nil) and Ste.Coroutine and (not IsGenExp) and
    not (FUnitKind in [ukAsyncFunction, ukComprehension]) and
    not IsTopLevelAwait then
    raise Err('asynchronous comprehension outside of an asynchronous ' +
      'function', E);
  U := EnterUnit(ukComprehension, Ste);
  { the others are compiled in line, so the blocks around them count }
  if not IsGenExp then
    FBlocks := U.Blocks;
  for I := 0 to High(Gens.Items) do
  begin
    G := Gens.Items[I];
    { the source of the first "for" was visited above }
    if I > 0 then
      CExpr(Fld(G, 'iter'));
    if Fld(G, 'is_async').IntValue <> 0 then
      PushBlock(fbOther, E);
    CExpr(Fld(G, 'target'));
    CSeq(Fld(G, 'ifs'));
  end;
  if NodeKind(E) = 'DictComp' then
  begin
    CExpr(Fld(E, 'key'));
    CExpr(Fld(E, 'value'));
  end
  else
    CExpr(Fld(E, 'elt'));
  LeaveUnit(U);
  if IsGenExp then
    CExpr(Fld(Gens.Items[0], 'iter'));
end;

procedure TCompileChecker.CStoreName(const Name: TJsonValue;
  const Loc: TJsonValue; Stores: TStringList);
begin
  { None, as for the wildcard "_", binds nothing }
  if Name.Kind <> jkString then
    Exit;
  NameOp(Name.StringValue, 'Store', Loc);
  { a name can be bound once in each pattern }
  if Stores.IndexOf(Name.StringValue) >= 0 then
    raise Err('multiple assignments to name ' + NameRepr(Name.StringValue) +
      ' in pattern', Loc);
  Stores.Add(Name.StringValue);
end;

procedure TCompileChecker.CSubPattern(const P: TJsonValue;
  var Allow: Boolean; Stores: TStringList);
var
  Save: Boolean;
begin
  { inside another pattern a name that matches everything is always fine }
  Save := Allow;
  Allow := True;
  CPattern(P, Allow, Stores);
  Allow := Save;
end;

procedure TCompileChecker.CPattern(const P: TJsonValue; var Allow: Boolean;
  Stores: TStringList);
var
  K: string;
  I, J, Star: Integer;
  L, Attrs, Pats: TJsonValue;
  Key: TJsonValue;
  Seen: array of TJsonValue;
  Control, Alt: TStringList;
  SaveAllow: Boolean;
begin
  { Allow says whether a pattern that always matches may stand here }
  K := NodeKind(P);
  if K = 'MatchValue' then
  begin
    { an f-string is neither }
    if (NodeKind(Fld(P, 'value')) <> 'Constant') and
      (NodeKind(Fld(P, 'value')) <> 'Attribute') then
      raise Err('patterns may only match literals and attribute lookups',
        P);
    CExpr(Fld(P, 'value'));
  end
  else if K = 'MatchSingleton' then
  else if K = 'MatchSequence' then
  begin
    L := Fld(P, 'patterns');
    { one starred name at most }
    Star := -1;
    for I := 0 to High(L.Items) do
      if NodeKind(L.Items[I]) = 'MatchStar' then
      begin
        if Star >= 0 then
          raise Err('multiple starred names in sequence pattern', P);
        Star := I;
      end;
    for I := 0 to High(L.Items) do
      if NodeKind(L.Items[I]) = 'MatchStar' then
        CStoreName(Fld(L.Items[I], 'name'), L.Items[I], Stores)
      else
        CSubPattern(L.Items[I], Allow, Stores);
  end
  else if K = 'MatchMapping' then
  begin
    L := Fld(P, 'keys');
    Seen := nil;
      for I := 0 to High(L.Items) do
      begin
        { the value of an attribute is not known here, so it cannot be
          compared }
        if NodeKind(L.Items[I]) = 'Attribute' then
        begin
          CExpr(L.Items[I]);
          Continue;
        end;
        if NodeKind(L.Items[I]) <> 'Constant' then
          raise Err('mapping pattern keys may only match literals and ' +
            'attribute lookups', P);
        Key := AstOpt.AstConstValue(L.Items[I]);
        for J := 0 to High(Seen) do
          if AstOpt.AstConstEqual(Seen[J], Key) then
            raise Err('mapping pattern checks duplicate key (' +
              AstOpt.AstConstRepr(Key) + ')', P);
        SetLength(Seen, Length(Seen) + 1);
        Seen[High(Seen)] := Key;
      end;
    Pats := Fld(P, 'patterns');
    for I := 0 to High(Pats.Items) do
      CSubPattern(Pats.Items[I], Allow, Stores);
    { the name after "**", if there is one }
    CStoreName(Fld(P, 'rest'), P, Stores);
  end
  else if K = 'MatchClass' then
  begin
    Attrs := Fld(P, 'kwd_attrs');
    Pats := Fld(P, 'kwd_patterns');
    { validate_kwd_attrs }
    for I := 0 to High(Attrs.Items) do
    begin
      NameOp(Attrs.Items[I].StringValue, 'Store', Pats.Items[I]);
      for J := I + 1 to High(Attrs.Items) do
        if Attrs.Items[J].StringValue = Attrs.Items[I].StringValue then
          raise Err('attribute name repeated in class pattern: ' +
            Attrs.Items[I].StringValue, Pats.Items[J]);
    end;
    CExpr(Fld(P, 'cls'));
    L := Fld(P, 'patterns');
    for I := 0 to High(L.Items) do
      CSubPattern(L.Items[I], Allow, Stores);
    for I := 0 to High(Pats.Items) do
      CSubPattern(Pats.Items[I], Allow, Stores);
  end
  else if K = 'MatchAs' then
  begin
    if IsNull(Fld(P, 'pattern')) then
    begin
      { an irrefutable match }
      { a pattern that always matches hides all that follow it }
      if not Allow then
      begin
        if Fld(P, 'name').Kind = jkString then
          raise Err('name capture ' + NameRepr(FStr(P, 'name')) +
            ' makes remaining patterns unreachable', P);
        raise Err('wildcard makes remaining patterns unreachable', P);
      end;
      CStoreName(Fld(P, 'name'), P, Stores);
    end
    else
    begin
      { "pattern as name" }
      CPattern(Fld(P, 'pattern'), Allow, Stores);
      CStoreName(Fld(P, 'name'), P, Stores);
    end;
  end
  else if K = 'MatchOr' then
  begin
    L := Fld(P, 'patterns');
    Control := nil;
    SaveAllow := Allow;
    try
      for I := 0 to High(L.Items) do
      begin
        { each alternative collects its names in a list of its own }
        Alt := TStringList.Create;
        Alt.CaseSensitive := True;
        { only the last alternative may always match }
        Allow := (I = High(L.Items)) and SaveAllow;
        try
          CPattern(L.Items[I], Allow, Alt);
        except
          Alt.Free;
          raise;
        end;
        { the first alternative decides which names all of them must bind }
        if Control = nil then
          Control := Alt
        else
        begin
          try
            if Alt.Count <> Control.Count then
              raise Err('alternative patterns bind different names', P);
            for J := 0 to Alt.Count - 1 do
              if Control.IndexOf(Alt[J]) < 0 then
                raise Err('alternative patterns bind different names', P);
          finally
            Alt.Free;
          end;
        end;
      end;
      Allow := SaveAllow;
      { now the names count for the whole pattern }
      for J := 0 to Control.Count - 1 do
      begin
        { one of them was already bound outside the alternatives }
        if Stores.IndexOf(Control[J]) >= 0 then
          raise Err('multiple assignments to name ' + NameRepr(Control[J]) +
            ' in pattern', P);
        Stores.Add(Control[J]);
      end;
    finally
      Control.Free;
    end;
  end;
end;

{ compiler_match }
procedure TCompileChecker.CMatch(const S: TJsonValue);
var
  Cases, M, P: TJsonValue;
  I, N: Integer;
  HasDefault, Allow: Boolean;
  Stores: TStringList;
begin
  CExpr(Fld(S, 'subject'));
  Cases := Fld(S, 'cases');
  N := Length(Cases.Items);
  { "case _:" at the end is the default, and it is never refused }
  P := Fld(Cases.Items[N - 1], 'pattern');
  HasDefault := (NodeKind(P) = 'MatchAs') and IsNull(Fld(P, 'pattern')) and
    (Fld(P, 'name').Kind <> jkString) and (N > 1);
  for I := 0 to N - 1 - Ord(HasDefault) do
  begin
    M := Cases.Items[I];
    { with a guard, or as the last case, a pattern may always match }
    Allow := (not IsNull(Fld(M, 'guard'))) or (I = N - 1);
    Stores := TStringList.Create;
    try
      Stores.CaseSensitive := True;
      CPattern(Fld(M, 'pattern'), Allow, Stores);
    finally
      Stores.Free;
    end;
    if not IsNull(Fld(M, 'guard')) then
      CExpr(Fld(M, 'guard'));
    CBody(Fld(M, 'body'));
  end;
  if HasDefault then
  begin
    { the default case }
    M := Cases.Items[N - 1];
    if not IsNull(Fld(M, 'guard')) then
      CExpr(Fld(M, 'guard'));
    CBody(Fld(M, 'body'));
  end;
end;

procedure TCompileChecker.Check(const Source: TJsonValue);
var
  K: string;
  Tree: TJsonValue;
begin
  K := NodeKind(Source);
  if (K = 'Module') or (K = 'Interactive') then
    FutureParse(Fld(Source, 'body'));
  { the rest sees the tree with its constants folded }
  if SymbolsOnly then
    Tree := Source
  else
    Tree := AstOpt.AstOptimize(Source,
      (FFutureFeatures and CO_FUTURE_ANNOTATIONS) <> 0);
  { _PySymtable_Build }
  { the first walk, over the names }
  EnterBlock(btModule, JsonNull);
  if K = 'Expression' then
    SymExpr(Fld(Tree, 'body'))
  else
    SymSeq(Fld(Tree, 'body'));
  Analyze(FTop, nil, nil);
  if SymbolsOnly then
    Exit;
  { compiler_codegen }
  { the second walk, over the rules of the compiler }
  FUnitKind := ukModule;
  FUnitSte := FTop;
  FBlocks := nil;
  if K = 'Expression' then
    CExpr(Fld(Tree, 'body'))
  else
    CBody(Fld(Tree, 'body'));
end;

{ ---- compile() ---- }

{ the flags of compile() that this unit knows }
const
  PyCF_TYPE_COMMENTS = $1000;
  PyCF_COMPILE_MASK = PyCF_ONLY_AST or PyCF_ALLOW_TOP_LEVEL_AWAIT or
    PyCF_TYPE_COMMENTS or PyCF_DONT_IMPLY_DEDENT or
    PyCF_ALLOW_INCOMPLETE_INPUT;
  PyCF_MASK_OBSOLETE = CO_NESTED;

function CompileChecked(const Source, Filename, Mode: string;
  Flags: Integer; SymbolsOnly: Boolean): TCodeObject;
var
  Tree: TJsonValue;
  Checker: TCompileChecker;
  E: ESyntaxError;
begin
  { builtin_compile_impl }
  if (Flags and not (PyCF_MASK or PyCF_MASK_OBSOLETE or PyCF_COMPILE_MASK))
    <> 0 then
    raise EValueError.Create('compile(): unrecognised flags');
  if (Mode = 'func_type') and ((Flags and PyCF_ONLY_AST) = 0) then
    raise EValueError.Create('compile() mode ''func_type'' requires flag ' +
      'PyCF_ONLY_AST');
  if not ((Mode = 'exec') or (Mode = 'eval') or (Mode = 'single') or
    (Mode = 'func_type')) then
  begin
    if (Flags and PyCF_ONLY_AST) <> 0 then
      raise EValueError.Create('compile() mode must be ''exec'', ''eval'', ' +
        '''single'' or ''func_type''')
    else
      raise EValueError.Create('compile() mode must be ''exec'', ''eval'' ' +
        'or ''single''');
  end;
  { _Py_SourceAsString }
  if Pos(#0, Source) > 0 then
  begin
    E := ESyntaxError.Create('source code string cannot contain null bytes');
    E.Msg := E.Message;
    raise E;
  end;
  try
    { the parser reports its own errors, without a file name }
    Tree := Ast.AstParse(Source, Mode, Flags, Filename);
  except
    on PE: ESyntaxError do
    begin
      if PE.Filename = '' then
        PE.Filename := Filename;
      raise;
    end;
  end;
  { only the tree is wanted, so the compiler's checks are left out }
  if (Flags and PyCF_ONLY_AST) <> 0 then
  begin
    Result := TCodeObject.Create;
    Result.Tree := Tree;
    Result.Filename := Filename;
    Result.Mode := Mode;
    Result.Flags := Flags and PyCF_MASK;
    Exit;
  end;
  Checker := TCompileChecker.Create(Filename, Flags and PyCF_MASK);
  Checker.SymbolsOnly := SymbolsOnly;
  Checker.TopLevelAwait := (Flags and PyCF_ALLOW_TOP_LEVEL_AWAIT) <> 0;
  try
    Checker.Check(Tree);
    Result := TCodeObject.Create;
    Result.Tree := Tree;
    Result.Filename := Filename;
    Result.Mode := Mode;
    { the __future__ features of the source are handed back to the caller }
    Result.Flags := Checker.FutureFeatures and PyCF_MASK;
  finally
    Checker.Free;
  end;
end;

function CompileSource(const Source, Filename, Mode: string;
  Flags: Integer): TCodeObject;
begin
  Result := CompileChecked(Source, Filename, Mode, Flags, False);
end;

function CheckSymbols(const Source, Filename, Mode: string): TCodeObject;
begin
  if not ((Mode = 'exec') or (Mode = 'eval') or (Mode = 'single')) then
    raise EValueError.Create('symtable() arg 3 must be ''exec'' or ' +
      '''eval'' or ''single''');
  Result := CompileChecked(Source, Filename, Mode, 0, True);
end;

{ SyntaxError_str }
function SyntaxErrorStr(E: ESyntaxError): string;
var
  Base: string;
  I: Integer;
begin
  Base := E.Filename;
  { my_basename }
  for I := Length(Base) downto 1 do
    if Base[I] = PathDelim then
    begin
      Base := Copy(Base, I + 1, MaxInt);
      Break;
    end;
  { an error with a location has a filename here; one without, such as
    the null bytes error, has neither }
  if E.Filename <> '' then
    Result := Format('%s (%s, line %d)', [E.Msg, Base, E.Lineno])
  else if E.Lineno <> 0 then
    Result := Format('%s (line %d)', [E.Msg, E.Lineno])
  else
    Result := E.Msg;
end;

{ ---- codeop ---- }

{ str.strip() of a line: the whitespace of str.isspace, in UTF-8 }
function StripPy(const S: string): string;

  function SpaceAt(I: Integer; out Len: Integer): Boolean;
  var
    C, C2, C3: Byte;
  begin
    Result := False;
    Len := 1;
    { the length of the white space character at I, in bytes }
    C := Ord(S[I]);
    if C in [9..13, 28..32] then
      Exit(True);
    if (C = $C2) and (I < Length(S)) and (Ord(S[I + 1]) in [$85, $A0]) then
    begin
      Len := 2;
      Exit(True);
    end;
    if (C in [$E1, $E2, $E3]) and (I + 2 <= Length(S)) then
    begin
      C2 := Ord(S[I + 1]);
      C3 := Ord(S[I + 2]);
      Len := 3;
      { U+1680, U+2000..U+200A, U+2028, U+2029, U+202F, U+205F, U+3000 }
      if (C = $E1) and (C2 = $9A) and (C3 = $80) then
        Exit(True);
      if (C = $E2) and (C2 = $80) and ((C3 in [$80..$8A]) or
        (C3 in [$A8, $A9, $AF])) then
        Exit(True);
      if (C = $E2) and (C2 = $81) and (C3 = $9F) then
        Exit(True);
      if (C = $E3) and (C2 = $80) and (C3 = $80) then
        Exit(True);
      Len := 1;
    end;
  end;

var
  A, B, L, J: Integer;
begin
  A := 1;
  while (A <= Length(S)) and SpaceAt(A, L) do
    Inc(A, L);
  { from the end backwards, one character at a time }
  B := Length(S);
  while B >= A do
  begin
    { the start of the character that ends at B }
    J := B;
    while (J > A) and ((Ord(S[J]) and $C0) = $80) do
      Dec(J);
    if SpaceAt(J, L) and (J + L - 1 = B) then
      B := J - 1
    else
      Break;
  end;
  Result := Copy(S, A, B - A + 1);
end;

{ the two trial runs of _maybe_compile: True when there is an answer, nil,
  the source is not complete }
function NeedsMore(Compiler: TCompileFunc;
  const Src, Filename, Symbol: string): Boolean;
var
  Quiet: TCatchWarnings;
begin
  Result := False;
  { Disable compiler warnings when checking for incomplete input. }
  Quiet := TCatchWarnings.Create(Warnings.DefaultWarnings);
  try
    Quiet.Enter;
    try
      Warnings.DefaultWarnings.SimpleFilter(waIgnore, EDeprecationWarning);
      Warnings.DefaultWarnings.SimpleFilter(waIgnore, ESyntaxWarning);
      try
        { first try the source as it is }
        Compiler(Src, Filename, Symbol, True).Free;
      except
        on ESyntaxError do
        begin
          try
            { with one more newline it is complete, or the input needs more
              lines }
            Compiler(Src + #10, Filename, Symbol, True).Free;
            { nil asks the user for another line }
            Result := True;
          except
            on E: ESyntaxError do
              { this error also means that more is to come }
              Result := Pos('incomplete input', SyntaxErrorStr(E)) > 0;
          end;
        end;
      end;
    finally
      Quiet.Exit(ContextLib.EmptyExcInfo);
    end;
  finally
    Quiet.Free;
  end;
end;

{ codeop._maybe_compile }
function MaybeCompile(Compiler: TCompileFunc;
  const Source, Filename, Symbol: string): TCodeObject;
var
  Src, Line: string;
  Lines: TStringArray;
  I: Integer;
  AllBlank: Boolean;
begin
  { Check for source consisting of only blank lines and comments. }
  Src := Source;
  Lines := Src.Split([#10]);
  if Src = '' then
    Lines := [''];
  AllBlank := True;
  for I := 0 to High(Lines) do
  begin
    Line := StripPy(Lines[I]);
    if (Line <> '') and (Line[1] <> '#') then
    begin
      AllBlank := False;
      Break;
    end;
  end;
  { a source with nothing in it is compiled as "pass" }
  if AllBlank and (Symbol <> 'eval') then
    Src := 'pass';
  if NeedsMore(Compiler, Src, Filename, Symbol) then
    Exit(nil);
  { now for real, so that a true error is reported }
  Result := Compiler(Src, Filename, Symbol, False);
end;

type
  { codeop._compile }
  TPlainCompile = class
    function Call(const Source, Filename, Symbol: string;
      IncompleteInput: Boolean): TCodeObject;
  end;

function TPlainCompile.Call(const Source, Filename, Symbol: string;
  IncompleteInput: Boolean): TCodeObject;
var
  Flags: Integer;
begin
  Flags := 0;
  if IncompleteInput then
    Flags := Flags or PyCF_ALLOW_INCOMPLETE_INPUT or PyCF_DONT_IMPLY_DEDENT;
  Result := CompileSource(Source, Filename, Symbol, Flags);
end;

function CompileCommand(const Source: string; const Filename: string;
  const Symbol: string): TCodeObject;
var
  C: TPlainCompile;
begin
  C := TPlainCompile.Create;
  try
    Result := MaybeCompile(@C.Call, Source, Filename, Symbol);
  finally
    C.Free;
  end;
end;

constructor TCompile.Create;
begin
  inherited Create;
  Flags := PyCF_DONT_IMPLY_DEDENT or PyCF_ALLOW_INCOMPLETE_INPUT;
end;

function TCompile.Call(const Source, Filename, Symbol: string;
  IncompleteInput: Boolean): TCodeObject;
var
  F: Integer;
begin
  F := Flags;
  { for the last attempt the input must be complete }
  if not IncompleteInput then
  begin
    F := F and not PyCF_DONT_IMPLY_DEDENT;
    F := F and not PyCF_ALLOW_INCOMPLETE_INPUT;
  end;
  Result := CompileSource(Source, Filename, Symbol, F);
  { the features of __future__ }
  { a "from __future__ import" stays in effect for the next commands }
  Flags := Flags or (Result.Flags and PyCF_MASK);
end;

constructor TCommandCompiler.Create;
begin
  inherited Create;
  Compiler := TCompile.Create;
end;

destructor TCommandCompiler.Destroy;
begin
  Compiler.Free;
  inherited Destroy;
end;

function TCommandCompiler.Call(const Source: string; const Filename: string;
  const Symbol: string): TCodeObject;
begin
  Result := MaybeCompile(@Compiler.Call, Source, Filename, Symbol);
end;

{ ---- code ---- }

constructor ECodeException.Create(AExc: TExcValue);
begin
  inherited Create(AExc.Text);
  Exc := AExc;
  OwnsExc := True;
end;

destructor ECodeException.Destroy;
begin
  if OwnsExc then
    Exc.Free;
  inherited Destroy;
end;

constructor ECodeRuntimeError.Create(const ATypeName, AMsg: string;
  ALine: Integer);
var
  E: TExcValue;
begin
  E := TExcValue.Create(ATypeName, AMsg);
  { one frame with the line number, as the traceback shows it }
  SetLength(E.Stack, 1);
  E.Stack[0] := FrameSummary('', ALine, '<module>', False);
  inherited Create(E);
  LineNo := ALine;
end;

function ECodeSystemExit.PyName: string;
begin
  Result := 'SystemExit';
end;

function ECodeKeyboardInterrupt.PyName: string;
begin
  Result := 'KeyboardInterrupt';
end;

{ the Python name of an exception, '' when it has none }
function PyNameOf(E: Exception): string;
begin
  if E is ECodeException then
    Result := ECodeException(E).Exc.TypeName
  else if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := '';
end;

{ writes to sys.stderr }
procedure WriteStderr(const Data: string);
begin
  if Data = '' then
    Exit;
  { the program may have replaced the stream }
  if SysStderr <> nil then
    SysStderr.WriteBuffer(Data[1], Length(Data))
  else
  begin
    System.Write(StdErr, Data);
    Flush(StdErr);
  end;
end;

function JoinLines(const Lines: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Lines) do
    Result := Result + Lines[I];
end;

{ the exception as code shows it: no frames of this program }
function ShownExcValue(E: Exception): TExcValue;
begin
  Result := ExcValueOf(E);
  Result.Stack := nil;
  Result.Context := nil;
  if (E is ESyntaxError) and (ESyntaxError(E).Lineno = 0) then
  begin
    { a SyntaxError without a location }
    Result.FileName := '';
    Result.LineNo := NoLine;
    Result.EndLineNo := NoLine;
    Result.Offset := NoLine;
    Result.EndOffset := NoLine;
  end;
end;

constructor TInteractiveInterpreter.Create;
begin
  Create(JsonObject(['__name__', '__doc__'],
    [JsonString('__console__'), JsonNull]));
end;

constructor TInteractiveInterpreter.Create(const ALocals: TJsonValue);
begin
  inherited Create;
  Locals := ALocals;
  Compile := TCommandCompiler.Create;
  OnExec := DefaultExec;
end;

destructor TInteractiveInterpreter.Destroy;
begin
  Compile.Free;
  inherited Destroy;
end;

function TInteractiveInterpreter.PyClassName: string;
begin
  Result := 'InteractiveInterpreter';
end;

function TInteractiveInterpreter.RunSource(const Source: string;
  const Filename: string; const Symbol: string): Boolean;
var
  Code: TCodeObject;
begin
  try
    Code := Compile.Call(Source, Filename, Symbol);
  except
    on E: Exception do
    begin
      { only these three can come from the source itself }
      if not ((E is ESyntaxError) or (E is EPyValueError) or
        (E is EPyOverflowError)) then
        raise;
      { Case 1 }
      { case 1: the source is wrong }
      ShowSyntaxError(E, Filename);
      Exit(False);
    end;
  end;
  { Case 2 }
  { case 2: the source is not complete }
  if Code = nil then
    Exit(True);
  { Case 3 }
  { case 3: the source is complete, so run it }
  try
    RunCode(Code);
  finally
    Code.Free;
  end;
  Result := False;
end;

procedure TInteractiveInterpreter.RunCode(Code: TCodeObject);
begin
  { ShowTraceback needs the file name of the code that runs }
  FExecCode := Code;
  try
    try
      if Assigned(OnExec) then
        OnExec(Code, Locals);
    except
      on E: Exception do
      begin
        { SystemExit ends the console, everything else is shown }
        if PyNameOf(E) = 'SystemExit' then
          raise;
        ShowTraceback(E);
      end;
    end;
  finally
    FExecCode := nil;
  end;
end;

procedure TInteractiveInterpreter.ShowSyntaxError(E: Exception;
  const Filename: string);
var
  Exc: TExcValue;
begin
  { the args of a SyntaxError that compile() raised are never the
    (msg, (filename, lineno, offset, line)) that would let the filename
    be stuffed in, so the error is shown as it is }
  Exc := ShownExcValue(E);
  DoShowTraceback(Exc);
end;

procedure TInteractiveInterpreter.ShowTraceback(E: Exception);
var
  Exc: TExcValue;
  I: Integer;
begin
  if E is ECodeException then
  begin
    Exc := ECodeException(E).Exc;
    { frames without a file belong to the code that is running }
    if FExecCode <> nil then
      for I := 0 to High(Exc.Stack) do
        if Exc.Stack[I].FileName = '' then
          Exc.Stack[I].FileName := FExecCode.Filename;
    ECodeException(E).OwnsExc := False;
    DoShowTraceback(Exc);
  end
  else
  begin
    Exc := ShownExcValue(E);
    DoShowTraceback(Exc);
  end;
end;

var
  { what sys.last_exc holds, when it comes from here }
  LastOwned: TExcValue = nil;

procedure TInteractiveInterpreter.DoShowTraceback(Exc: TExcValue);
var
  HookExc, Old: TExcValue;
begin
  { it belongs to sys.last_exc from now on }
  Traceback.LastExc := Exc;
  Old := LastOwned;
  LastOwned := Exc;
  if Old <> Exc then
    Old.Free;
  if not Assigned(ExceptHook) then
  begin
    { no hook: write the traceback like Python }
    Write(JoinLines(FormatException(Exc)));
    Exit;
  end;
  { If someone has set sys.excepthook, we let that take precedence over
    self.write }
  try
    ExceptHook(Exc);
  except
    on E: Exception do
    begin
      { the hook may end the program }
      if PyNameOf(E) = 'SystemExit' then
        raise;
      if E is ECodeException then
        HookExc := nil
      else
        HookExc := ShownExcValue(E);
      { the hook failed: show its error and then the first one }
      try
        WriteStderr('Error in sys.excepthook:' + LineEnding);
        if HookExc <> nil then
          WriteStderr(JoinLines(FormatException(HookExc)))
        else
          WriteStderr(JoinLines(FormatException(ECodeException(E).Exc)));
        WriteStderr(#10);
        WriteStderr('Original exception was:' + #10);
        WriteStderr(JoinLines(FormatException(Exc)));
      finally
        HookExc.Free;
      end;
    end;
  end;
end;

procedure TInteractiveInterpreter.Write(const Data: string);
begin
  if Data = '' then
    Exit;
  if ErrOutput <> nil then
    ErrOutput.WriteBuffer(Data[1], Length(Data))
  else
    WriteStderr(Data);
end;

constructor TInteractiveConsole.Create(const AFilename: string);
begin
  inherited Create;
  Filename := AFilename;
  ResetBuffer;
end;

constructor TInteractiveConsole.Create(const ALocals: TJsonValue;
  const AFilename: string);
begin
  inherited Create(ALocals);
  Filename := AFilename;
  ResetBuffer;
end;

function TInteractiveConsole.PyClassName: string;
begin
  Result := 'InteractiveConsole';
end;

procedure TInteractiveConsole.ResetBuffer;
begin
  Buffer := nil;
end;

procedure TInteractiveConsole.Interact(const Banner: string;
  const ExitMsg: string);
const
  Cprt = 'Type "help", "copyright", "credits" or "license" for more ' +
    'information.';
var
  More: Boolean;
  Prompt, Line: string;
begin
  { the prompts are only set when the program did not set them }
  if not SysPs1Set then
  begin
    SysPs1 := '>>> ';
    SysPs1Set := True;
  end;
  if not SysPs2Set then
  begin
    SysPs2 := '... ';
    SysPs2Set := True;
  end;
  { without a banner the usual one is shown }
  if Banner = NoneStr then
    Write(Format('Python %s on %s'#10'%s'#10'(%s)'#10,
      [SysVersion, SysPlatform, Cprt, PyClassName]))
  else if Banner <> '' then
    Write(Banner + #10);
  More := False;
  { one turn for each line that is read }
  while True do
  begin
    try
      if More then
        Prompt := SysPs2
      else
        Prompt := SysPs1;
      try
        if Assigned(ReadFunc) then
          Line := ReadFunc(Prompt)
        else
          Line := RawInput(Prompt);
      except
        on E: EPyEOFError do
        { the end of the input ends the console }
        begin
          Write(#10);
          Break;
        end;
      end;
      More := Push(Line);
    except
      on E: Exception do
      begin
        { an interrupt drops the lines so far and starts again }
        if PyNameOf(E) <> 'KeyboardInterrupt' then
          raise;
        Write(#10'KeyboardInterrupt'#10);
        ResetBuffer;
        More := False;
      end;
    end;
  end;
  if ExitMsg = NoneStr then
    Write(Format('now exiting %s...'#10, [PyClassName]))
  else if ExitMsg <> '' then
    Write(ExitMsg + #10);
end;

function TInteractiveConsole.Push(const Line: string): Boolean;
var
  Source: string;
  I: Integer;
begin
  SetLength(Buffer, Length(Buffer) + 1);
  Buffer[High(Buffer)] := Line;
  { the lines so far as one source }
  Source := Buffer[0];
  for I := 1 to High(Buffer) do
    Source := Source + #10 + Buffer[I];
  Result := RunSource(Source, Filename);
  { the command is complete or wrong, so start with the next one }
  if not Result then
    ResetBuffer;
end;

{ input(prompt) }
function TInteractiveConsole.RawInput(const Prompt: string): string;
var
  C: Char;
  Got: Boolean;
begin
  {$IFNDEF DARWIN}
  { the program's own input, with line editing on a terminal }
  if (Input = nil) and (Output = nil) then
  begin
    Flush(System.Output);
    try
      Exit(Readline.PyInput(Prompt));
    except
      { the unit Signal has a class of its own for it }
      on ESignalKeyboardInterrupt do
        { DOWNPORT: raise -> error code }
        raise ECodeKeyboardInterrupt.Create('');
    end;
  end;
  {$ENDIF}
  if Prompt <> '' then
  begin
    if Output <> nil then
      Output.WriteBuffer(Prompt[1], Length(Prompt))
    else
    begin
      System.Write(System.Output, Prompt);
      Flush(System.Output);
    end;
  end;
  Result := '';
  { no stream was set: read from the program's input }
  if Input = nil then
  begin
    if System.EOF(System.Input) then
      raise EPyEOFError.Create('EOF when reading a line');
    System.ReadLn(System.Input, Result);
    Exit;
  end;
  Got := False;
  while Input.Read(C, 1) = 1 do
  begin
    Got := True;
    if C = #10 then
      Exit;
    if C = #13 then
    begin
      { universal newlines }
      { a carriage return may stand alone or before a newline }
      if Input.Read(C, 1) = 1 then
        if C <> #10 then
          Input.Seek(-1, soCurrent);
      Exit;
    end;
    Result := Result + C;
  end;
  { the end of the input without a line }
  if not Got then
    raise EPyEOFError.Create('EOF when reading a line');
end;

procedure Interact(const Banner: string; ReadFunc: TReadFunc;
  const ExitMsg: string);
var
  Console: TInteractiveConsole;
begin
  Console := TInteractiveConsole.Create;
  try
    Console.ReadFunc := ReadFunc;
    Console.Interact(Banner, ExitMsg);
  finally
    Console.Free;
  end;
end;

procedure Interact(const Banner: string; ReadFunc: TReadFunc;
  const Local: TJsonValue; const ExitMsg: string);
var
  Console: TInteractiveConsole;
begin
  Console := TInteractiveConsole.Create(Local);
  try
    Console.ReadFunc := ReadFunc;
    Console.Interact(Banner, ExitMsg);
  finally
    Console.Free;
  end;
end;

finalization
  if Traceback.LastExc = LastOwned then
    Traceback.LastExc := nil;
  LastOwned.Free;
end.
