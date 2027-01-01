unit PyNodes;

{ PyNodes - the syntax tree as the compiler reads it.

  The tree of the Ast unit is a TJsonValue, in which a field is found by its
  name. The compiler visits each node several times, so TSyntaxTree makes
  objects of it first, with the fields of Python's ast as properties. Its
  node stands for the structs expr_ty, stmt_ty, arguments_ty and the others
  of Include/internal/pycore_ast.h; a field that a node does not have is nil
  or empty.

  ExprAsText is Python/ast_unparse.c (CPython v3.12.13): the text of an
  annotation under "from __future__ import annotations". It is not
  ast.unparse, which writes some expressions in another way. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, PyCodes;

type
  TNodeKind = (nkUnknown,
    { mod }
    nkModule, nkInteractive, nkExpression,
    { stmt }
    nkFunctionDef, nkAsyncFunctionDef, nkClassDef, nkReturn, nkDelete,
    nkAssign, nkTypeAlias, nkAugAssign, nkAnnAssign, nkFor, nkAsyncFor,
    nkWhile, nkIf, nkWith, nkAsyncWith, nkMatch, nkRaise, nkTry, nkTryStar,
    nkAssert, nkImport, nkImportFrom, nkGlobal, nkNonlocal, nkExpr, nkPass,
    nkBreak, nkContinue,
    { expr }
    nkBoolOp, nkNamedExpr, nkBinOp, nkUnaryOp, nkLambda, nkIfExp, nkDict,
    nkSet, nkListComp, nkSetComp, nkDictComp, nkGeneratorExp, nkAwait,
    nkYield, nkYieldFrom, nkCompare, nkCall, nkFormattedValue, nkJoinedStr,
    nkConstant, nkAttribute, nkSubscript, nkStarred, nkName, nkList,
    nkTuple, nkSlice,
    { the rest }
    nkComprehension, nkExceptHandler, nkArguments, nkArg, nkKeyword,
    nkAlias, nkWithItem, nkMatchCase, nkMatchValue, nkMatchSingleton,
    nkMatchSequence, nkMatchMapping, nkMatchClass, nkMatchStar, nkMatchAs,
    nkMatchOr, nkTypeVar, nkParamSpec, nkTypeVarTuple);

  TExprContext = (ecLoad, ecStore, ecDel);

  TNodeOp = (noNone,
    { boolop }
    noAnd, noOr,
    { operator }
    noAdd, noSub, noMult, noMatMult, noDiv, noMod, noPow, noLShift,
    noRShift, noBitOr, noBitXor, noBitAnd, noFloorDiv,
    { unaryop }
    noInvert, noNot, noUAdd, noUSub,
    { cmpop }
    noEq, noNotEq, noLt, noLtE, noGt, noGtE, noIs, noIsNot, noIn, noNotIn);
  TNodeOps = array of TNodeOp;

  TSyntaxNode = class;
  TSyntaxNodes = array of TSyntaxNode;

  TSyntaxNode = class
  private
    { the fields, each used for several fields of Python }
    FNodes: array[0..2] of TSyntaxNode;
    FLists: array[0..4] of TSyntaxNodes;
  public
    Kind: TNodeKind;
    LineNo, ColOffset, EndLineNo, EndColOffset: Integer;
    { name, id, attr, arg, module and rest; HasIdent is False for None }
    Ident: string;
    HasIdent: Boolean;
    { of an alias }
    AsName: string;
    HasAsName: Boolean;
    { names of Global and Nonlocal, kwd_attrs of MatchClass }
    Idents: TStringArray;
    Ctx: TExprContext;
    Op: TNodeOp;
    { of Compare }
    Ops: TNodeOps;
    { level of ImportFrom, conversion of FormattedValue, simple of AnnAssign,
      is_async of a comprehension }
    Number: Integer;
    { the value of a Constant and of MatchSingleton }
    Const_: TPyConst;
    { Constant.kind is 'u' }
    IsUText: Boolean;
    { the blocks of names that the symbol table found for the node, and for
      its type parameters }
    Block, TypeParamsBlock: TObject;

    property Value: TSyntaxNode read FNodes[0];
    property Iter: TSyntaxNode read FNodes[0];
    property Test: TSyntaxNode read FNodes[0];
    property Left: TSyntaxNode read FNodes[0];
    property Operand: TSyntaxNode read FNodes[0];
    property Func: TSyntaxNode read FNodes[0];
    property Lower: TSyntaxNode read FNodes[0];
    property Exc: TSyntaxNode read FNodes[0];
    property Subject: TSyntaxNode read FNodes[0];
    property Pattern: TSyntaxNode read FNodes[0];
    property Cls: TSyntaxNode read FNodes[0];
    property ContextExpr: TSyntaxNode read FNodes[0];
    property Bound: TSyntaxNode read FNodes[0];
    property TypeExpr: TSyntaxNode read FNodes[0];
    property VarArg: TSyntaxNode read FNodes[0];
    { of a function and of a lambda }
    property Args: TSyntaxNode read FNodes[0];

    { also the name of a TypeAlias }
    property Target: TSyntaxNode read FNodes[1];
    property Msg: TSyntaxNode read FNodes[1];
    { body, where it is one expression }
    property BodyExpr: TSyntaxNode read FNodes[1];
    property Returns: TSyntaxNode read FNodes[1];
    property Right: TSyntaxNode read FNodes[1];
    property Key: TSyntaxNode read FNodes[1];
    property Elt: TSyntaxNode read FNodes[1];
    property Slice: TSyntaxNode read FNodes[1];
    property Upper: TSyntaxNode read FNodes[1];
    property Cause: TSyntaxNode read FNodes[1];
    property Guard: TSyntaxNode read FNodes[1];
    property OptionalVars: TSyntaxNode read FNodes[1];
    property FormatSpec: TSyntaxNode read FNodes[1];
    property KwArg: TSyntaxNode read FNodes[1];

    property Annotation: TSyntaxNode read FNodes[2];
    { orelse, where it is one expression }
    property OrElseExpr: TSyntaxNode read FNodes[2];
    property Step: TSyntaxNode read FNodes[2];

    property Body: TSyntaxNodes read FLists[0];
    property Cases: TSyntaxNodes read FLists[0];
    property Targets: TSyntaxNodes read FLists[0];
    { of Import and ImportFrom }
    property Aliases: TSyntaxNodes read FLists[0];
    property Values: TSyntaxNodes read FLists[0];
    property Elts: TSyntaxNodes read FLists[0];
    property Generators: TSyntaxNodes read FLists[0];
    property Ifs: TSyntaxNodes read FLists[0];
    property Comparators: TSyntaxNodes read FLists[0];
    property CallArgs: TSyntaxNodes read FLists[0];
    property PosOnlyArgs: TSyntaxNodes read FLists[0];
    property Patterns: TSyntaxNodes read FLists[0];

    property OrElse: TSyntaxNodes read FLists[1];
    property Items: TSyntaxNodes read FLists[1];
    property DecoratorList: TSyntaxNodes read FLists[1];
    { of Dict, where nil stands for "**", and of MatchMapping }
    property Keys: TSyntaxNodes read FLists[1];
    property KwdPatterns: TSyntaxNodes read FLists[1];
    { args of arguments }
    property ArgList: TSyntaxNodes read FLists[1];

    property Handlers: TSyntaxNodes read FLists[2];
    property TypeParams: TSyntaxNodes read FLists[2];
    property KwOnlyArgs: TSyntaxNodes read FLists[2];

    property FinalBody: TSyntaxNodes read FLists[3];
    property Bases: TSyntaxNodes read FLists[3];
    { nil where a keyword argument has no default }
    property KwDefaults: TSyntaxNodes read FLists[3];

    property Keywords: TSyntaxNodes read FLists[4];
    property Defaults: TSyntaxNodes read FLists[4];
  end;

  { a tree of such nodes, which it owns }
  TSyntaxTree = class
  private
    FNodes: TFPList;
    FRoot: TSyntaxNode;
    function Convert(const V: TJsonValue): TSyntaxNode;
    function ConvertList(const V: TJsonValue): TSyntaxNodes;
    procedure SetField(N: TSyntaxNode; const Name: string;
      const V: TJsonValue);
  public
    { Tree is a mod of the Ast unit }
    constructor Create(const Tree: TJsonValue);
    destructor Destroy; override;
    { a node in no place of the tree }
    function NewNode(Kind: TNodeKind): TSyntaxNode;
    property Root: TSyntaxNode read FRoot;
  end;

{ a constant of the Ast and AstOpt units as a constant of a code object }
function ConstOfJson(const V: TJsonValue): TPyConst;

{ _PyAST_GetDocString: whether the first statement is a text }
function HasDocString(const Body: TSyntaxNodes; out Text: string): Boolean;

{ _PyAST_ExprAsUnicode }
function ExprAsText(E: TSyntaxNode): string;

implementation

uses
  Math, PyErrors, Ast, AstOpt, StringX;

const
  { the names of the Ast unit, in the order of TNodeKind }
  KIND_NAMES: array[TNodeKind] of string = ('',
    'Module', 'Interactive', 'Expression',
    'FunctionDef', 'AsyncFunctionDef', 'ClassDef', 'Return', 'Delete',
    'Assign', 'TypeAlias', 'AugAssign', 'AnnAssign', 'For', 'AsyncFor',
    'While', 'If', 'With', 'AsyncWith', 'Match', 'Raise', 'Try', 'TryStar',
    'Assert', 'Import', 'ImportFrom', 'Global', 'Nonlocal', 'Expr', 'Pass',
    'Break', 'Continue',
    'BoolOp', 'NamedExpr', 'BinOp', 'UnaryOp', 'Lambda', 'IfExp', 'Dict',
    'Set', 'ListComp', 'SetComp', 'DictComp', 'GeneratorExp', 'Await',
    'Yield', 'YieldFrom', 'Compare', 'Call', 'FormattedValue', 'JoinedStr',
    'Constant', 'Attribute', 'Subscript', 'Starred', 'Name', 'List',
    'Tuple', 'Slice',
    'comprehension', 'ExceptHandler', 'arguments', 'arg', 'keyword',
    'alias', 'withitem', 'match_case', 'MatchValue', 'MatchSingleton',
    'MatchSequence', 'MatchMapping', 'MatchClass', 'MatchStar', 'MatchAs',
    'MatchOr', 'TypeVar', 'ParamSpec', 'TypeVarTuple');

  OP_NAMES: array[TNodeOp] of string = ('', 'And', 'Or', 'Add', 'Sub',
    'Mult', 'MatMult', 'Div', 'Mod', 'Pow', 'LShift', 'RShift', 'BitOr',
    'BitXor', 'BitAnd', 'FloorDiv', 'Invert', 'Not', 'UAdd', 'USub', 'Eq',
    'NotEq', 'Lt', 'LtE', 'Gt', 'GtE', 'Is', 'IsNot', 'In', 'NotIn');

var
  { the names of the kinds, sorted, with the kind as the object }
  KindIndex: TStringList;
  { how many constants that are not numbers were made }
  NanCount: LongInt = 0;

function KindOfName(const S: string): TNodeKind;
var
  I: Integer;
begin
  Result := nkUnknown;
  if KindIndex.Find(S, I) then
    Result := TNodeKind(PtrUInt(Pointer(KindIndex.Objects[I])));
end;

function OpOfName(const S: string): TNodeOp;
var
  O: TNodeOp;
begin
  for O := Low(TNodeOp) to High(TNodeOp) do
    if OP_NAMES[O] = S then
      Exit(O);
  raise EPyTypeError.Create('expected some sort of operator, but got ' + S);
end;

{ ---- constants ---- }

{ a constant that is not a number gets a text of its own }
function Marked(const C: TPyConst): TPyConst;
begin
  Result := C;
  if Math.IsNan(C.Num) or Math.IsNan(C.Imag) then
    Result.Text := '#' + IntToStr(InterlockedIncrement(NanCount));
end;

function ConstOfJson(const V: TJsonValue): TPyConst;
var
  Tag: string;
  I: Integer;
  List: TPyConstArray;

  procedure ReadItems(const A: TJsonValue);
  var
    J: Integer;
  begin
    SetLength(List, Length(A.Items));
    for J := 0 to High(List) do
      List[J] := ConstOfJson(A.Items[J]);
  end;

begin
  List := nil;
  case V.Kind of
    jkNull:
      Exit(PyCodes.ConstNone);
    jkBool:
      Exit(PyCodes.ConstBool(V.BoolValue));
    jkString:
      Exit(PyCodes.ConstStr(V.StringValue));
    jkNumber:
      begin
        if V.IsInt then
          Exit(PyCodes.ConstInt(V.IntValue));
        if V.IntText = '' then
          Exit(Marked(PyCodes.ConstFloat(V.NumberValue)));
        Result := PyCodes.ConstInt(0);
        Result.Text := V.IntText;
        Exit;
      end;
    jkArray:
      begin
        ReadItems(V);
        Exit(PyCodes.ConstTuple(List));
      end;
  end;
  { the kinds of values that JSON does not have: an object with a tag }
  Tag := V.Values[0].StringValue;
  if Tag = 'bytes' then
    Exit(PyCodes.ConstBytes(V.Values[1].StringValue));
  if Tag = 'ellipsis' then
    Exit(PyCodes.ConstEllipsis);
  if Tag = 'int' then
  begin
    Result := PyCodes.ConstInt(0);
    Result.Text := V.Values[1].StringValue;
    Exit;
  end;
  if Tag = 'complex' then
    Exit(Marked(PyCodes.ConstComplex(V.Values[1].NumberValue,
      V.Values[2].NumberValue)));
  if Tag = 'frozenset' then
  begin
    ReadItems(V.Values[1]);
    Exit(PyCodes.ConstFrozenSet(List));
  end;
  { a tuple has its items in the last field }
  I := High(V.Values);
  ReadItems(V.Values[I]);
  Result := PyCodes.ConstTuple(List);
end;

{ ---- the tree ---- }

constructor TSyntaxTree.Create(const Tree: TJsonValue);
begin
  inherited Create;
  FNodes := TFPList.Create;
  FRoot := Convert(Tree);
end;

destructor TSyntaxTree.Destroy;
var
  I: Integer;
begin
  for I := 0 to FNodes.Count - 1 do
    TSyntaxNode(FNodes[I]).Free;
  FNodes.Free;
  inherited Destroy;
end;

function TSyntaxTree.NewNode(Kind: TNodeKind): TSyntaxNode;
begin
  Result := TSyntaxNode.Create;
  FNodes.Add(Result);
  Result.Kind := Kind;
  Result.LineNo := -1;
  Result.ColOffset := -1;
  Result.EndLineNo := -1;
  Result.EndColOffset := -1;
end;

{ the slots of a field that holds a node or a list of nodes; the same slot
  serves fields that no node has together }
procedure TSyntaxTree.SetField(N: TSyntaxNode; const Name: string;
  const V: TJsonValue);
var
  I: Integer;
begin
  if V.Kind = jkArray then
  begin
    case Name of
      'body', 'cases', 'targets', 'values', 'elts', 'generators', 'ifs',
      'comparators', 'posonlyargs', 'patterns':
        N.FLists[0] := ConvertList(V);
      'args':
        { those of a call are the first list; those of a function come after
          the positional-only ones }
        if N.Kind = nkArguments then
          N.FLists[1] := ConvertList(V)
        else
          N.FLists[0] := ConvertList(V);
      'names':
        if N.Kind in [nkGlobal, nkNonlocal] then
        begin
          SetLength(N.Idents, Length(V.Items));
          for I := 0 to High(V.Items) do
            N.Idents[I] := V.Items[I].StringValue;
        end
        else
          N.FLists[0] := ConvertList(V);
      'kwd_attrs':
        begin
          SetLength(N.Idents, Length(V.Items));
          for I := 0 to High(V.Items) do
            N.Idents[I] := V.Items[I].StringValue;
        end;
      'orelse', 'items', 'decorator_list', 'keys', 'kwd_patterns':
        N.FLists[1] := ConvertList(V);
      'handlers', 'type_params', 'kwonlyargs':
        N.FLists[2] := ConvertList(V);
      'finalbody', 'bases', 'kw_defaults':
        N.FLists[3] := ConvertList(V);
      'keywords', 'defaults':
        N.FLists[4] := ConvertList(V);
      'ops':
        begin
          SetLength(N.Ops, Length(V.Items));
          for I := 0 to High(V.Items) do
            N.Ops[I] := OpOfName(Ast.AstNodeType(V.Items[I]));
        end;
    end;
    Exit;
  end;
  if V.Kind = jkObject then
  begin
    case Name of
      'value', 'iter', 'test', 'left', 'operand', 'func', 'lower', 'exc',
      'subject', 'pattern', 'cls', 'context_expr', 'bound', 'type',
      'vararg', 'args':
        N.FNodes[0] := Convert(V);
      { a name that is a node is that of a type alias }
      'target', 'name', 'msg', 'body', 'returns', 'right', 'key', 'elt',
      'slice', 'upper', 'cause', 'guard', 'optional_vars', 'format_spec',
      'kwarg':
        N.FNodes[1] := Convert(V);
      'annotation', 'orelse', 'step':
        N.FNodes[2] := Convert(V);
      'op':
        N.Op := OpOfName(Ast.AstNodeType(V));
      'ctx':
        case Ast.AstNodeType(V) of
          'Store':
            N.Ctx := ecStore;
          'Del':
            N.Ctx := ecDel;
        else
          N.Ctx := ecLoad;
        end;
    end;
    Exit;
  end;
  if V.Kind = jkString then
  begin
    case Name of
      'name', 'id', 'attr', 'arg', 'module', 'rest':
        begin
          N.Ident := V.StringValue;
          N.HasIdent := True;
        end;
      'asname':
        begin
          N.AsName := V.StringValue;
          N.HasAsName := True;
        end;
    end;
    Exit;
  end;
  case Name of
    'level', 'conversion', 'simple', 'is_async':
      if V.Kind = jkBool then
        N.Number := Ord(V.BoolValue)
      else if V.Kind = jkNumber then
        N.Number := V.IntValue;
  end;
end;

function TSyntaxTree.Convert(const V: TJsonValue): TSyntaxNode;
var
  I: Integer;
  K: TNodeKind;
  U: TJsonValue;
begin
  K := KindOfName(Ast.AstNodeType(V));
  if K = nkUnknown then
    raise EPyTypeError.Create('expected some sort of node, but got ' +
      Ast.AstNodeType(V));
  Result := NewNode(K);
  for I := 0 to High(V.Keys) do
    case V.Keys[I] of
      '_node', '_ckind':
        { read already, or by AstConstValue };
      '_lineno':
        Result.LineNo := V.Values[I].IntValue;
      '_col':
        Result.ColOffset := V.Values[I].IntValue;
      '_endlineno':
        Result.EndLineNo := V.Values[I].IntValue;
      '_endcol':
        Result.EndColOffset := V.Values[I].IntValue;
    else
      if K = nkMatchSingleton then
        Result.Const_ := ConstOfJson(V.Values[I])
      else if K <> nkConstant then
        SetField(Result, V.Keys[I], V.Values[I]);
    end;
  if K = nkConstant then
  begin
    Result.Const_ := ConstOfJson(AstOpt.AstConstValue(V));
    U := Ast.AstGetField(V, 'kind');
    Result.IsUText := (U.Kind = jkString) and (U.StringValue = 'u');
  end;
end;

function TSyntaxTree.ConvertList(const V: TJsonValue): TSyntaxNodes;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    { None in the keys of a dict or in kw_defaults }
    if V.Items[I].Kind = jkNull then
      Result[I] := nil
    else
      Result[I] := Convert(V.Items[I]);
end;

function HasDocString(const Body: TSyntaxNodes; out Text: string): Boolean;
begin
  Result := (Length(Body) > 0) and (Body[0].Kind = nkExpr) and
    (Body[0].Value.Kind = nkConstant) and
    (Body[0].Value.Const_.Kind = pcStr);
  Text := '';
  if Result then
    Text := Body[0].Value.Const_.Text;
end;

{ ---- Python/ast_unparse.c ---- }

const
  { the strength of the operators }
  PR_TUPLE = 0;
  PR_TEST = 1; { 'if'-'else', 'lambda' }
  PR_OR = 2;
  PR_AND = 3;
  PR_NOT = 4;
  PR_CMP = 5; { '<', '>', '==', 'in', 'is' and so on }
  PR_EXPR = 6;
  PR_BOR = PR_EXPR;
  PR_BXOR = 7;
  PR_BAND = 8;
  PR_SHIFT = 9;
  PR_ARITH = 10;
  PR_TERM = 11;
  PR_FACTOR = 12; { unary '+', '-', '~' }
  PR_POWER = 13;
  PR_AWAIT = 14;
  PR_ATOM = 15;

function ExprText(E: TSyntaxNode; Level: Integer): string; forward;

function Paren(const S: string; Need: Boolean): string;
begin
  Result := S;
  if Need then
    Result := '(' + S + ')';
end;

{ append_repr: an infinite float is written as a number that is too big }
function ReprText(const C: TPyConst): string;
begin
  Result := PyCodes.ConstRepr(C);
  if C.Kind in [pcFloat, pcComplex] then
    Result := StringReplace(Result, 'inf', '1e309', [rfReplaceAll]);
end;

{ append_ast_constant }
function ConstantText(const C: TPyConst): string;
var
  I: Integer;
begin
  if C.Kind <> pcTuple then
    Exit(ReprText(C));
  Result := '(';
  for I := 0 to High(C.Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ConstantText(C.Items[I]);
  end;
  if Length(C.Items) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function ArgText(A: TSyntaxNode): string;
begin
  Result := A.Ident;
  if A.Annotation <> nil then
    Result := Result + ': ' + ExprText(A.Annotation, PR_TEST);
end;

{ append_ast_args }
function ArgsText(A: TSyntaxNode): string;
var
  I, D, PosOnly, Count: Integer;

  procedure Comma;
  begin
    if Result <> '' then
      Result := Result + ', ';
  end;

begin
  Result := '';
  { positional arguments, with their defaults at the end }
  PosOnly := Length(A.PosOnlyArgs);
  Count := PosOnly + Length(A.ArgList);
  for I := 0 to Count - 1 do
  begin
    Comma;
    if I < PosOnly then
      Result := Result + ArgText(A.PosOnlyArgs[I])
    else
      Result := Result + ArgText(A.ArgList[I - PosOnly]);
    D := I - Count + Length(A.Defaults);
    if D >= 0 then
      Result := Result + '=' + ExprText(A.Defaults[D], PR_TEST);
    if (PosOnly > 0) and (I + 1 = PosOnly) then
      Result := Result + ', /';
  end;
  { *args, or a star alone before the keyword-only arguments }
  if (A.VarArg <> nil) or (Length(A.KwOnlyArgs) > 0) then
  begin
    Comma;
    Result := Result + '*';
    if A.VarArg <> nil then
      Result := Result + ArgText(A.VarArg);
  end;
  for I := 0 to High(A.KwOnlyArgs) do
  begin
    Comma;
    Result := Result + ArgText(A.KwOnlyArgs[I]);
    D := I - Length(A.KwOnlyArgs) + Length(A.KwDefaults);
    if (D >= 0) and (A.KwDefaults[D] <> nil) then
      Result := Result + '=' + ExprText(A.KwDefaults[D], PR_TEST);
  end;
  if A.KwArg <> nil then
  begin
    Comma;
    Result := Result + '**' + ArgText(A.KwArg);
  end;
end;

{ expressions with a comma between them }
function ListText(const A: TSyntaxNodes): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ExprText(A[I], PR_TEST);
  end;
end;

function GeneratorsText(const A: TSyntaxNodes): string;
const
  WORDS: array[Boolean] of string = (' for ', ' async for ');
var
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    Result := Result + WORDS[A[I].Number <> 0];
    Result := Result + ExprText(A[I].Target, PR_TUPLE) + ' in ';
    Result := Result + ExprText(A[I].Iter, PR_TEST + 1);
    for J := 0 to High(A[I].Ifs) do
      Result := Result + ' if ' + ExprText(A[I].Ifs[J], PR_TEST + 1);
  end;
end;

function JoinedText(E: TSyntaxNode; IsFormatSpec: Boolean): string; forward;

{ append_formattedvalue }
function FormattedText(E: TSyntaxNode): string; forward;

{ append_fstring_element }
function ElementText(E: TSyntaxNode; IsFormatSpec: Boolean): string;
begin
  case E.Kind of
    nkConstant:
      Result := StringReplace(StringReplace(E.Const_.Text, '{', '{{',
        [rfReplaceAll]), '}', '}}', [rfReplaceAll]);
    nkJoinedStr:
      Result := JoinedText(E, IsFormatSpec);
    nkFormattedValue:
      Result := FormattedText(E);
  else
    raise EPyRuntimeError.Create('unknown expression kind inside f-string');
  end;
end;

function JoinedText(E: TSyntaxNode; IsFormatSpec: Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(E.Values) do
    Result := Result + ElementText(E.Values[I], IsFormatSpec);
  if not IsFormatSpec then
    Result := 'f' + StringX.PythonReprStr(Result);
end;

function FormattedText(E: TSyntaxNode): string;
var
  S: string;
begin
  S := ExprText(E.Value, PR_TEST + 1);
  Result := '{';
  { a brace at the start would make the two a literal brace }
  if (S <> '') and (S[1] = '{') then
    Result := '{ ';
  Result := Result + S;
  if E.Number > 0 then
    Result := Result + '!' + Chr(E.Number);
  if E.FormatSpec <> nil then
    Result := Result + ':' + ElementText(E.FormatSpec, True);
  Result := Result + '}';
end;

function BoolOpText(E: TSyntaxNode; Level: Integer): string;
var
  I, Pr: Integer;
  Word: string;
begin
  Pr := PR_OR;
  Word := ' or ';
  if E.Op = noAnd then
  begin
    Pr := PR_AND;
    Word := ' and ';
  end;
  Result := '';
  for I := 0 to High(E.Values) do
  begin
    if I > 0 then
      Result := Result + Word;
    Result := Result + ExprText(E.Values[I], Pr + 1);
  end;
  Result := Paren(Result, Level > Pr);
end;

function BinOpText(E: TSyntaxNode; Level: Integer): string;
const
  SIGNS: array[noAdd..noFloorDiv] of string = ('+', '-', '*', '@', '/',
    '%', '**', '<<', '>>', '|', '^', '&', '//');
  PRS: array[noAdd..noFloorDiv] of Integer = (PR_ARITH, PR_ARITH, PR_TERM,
    PR_TERM, PR_TERM, PR_TERM, PR_POWER, PR_SHIFT, PR_SHIFT, PR_BOR,
    PR_BXOR, PR_BAND, PR_TERM);
var
  Pr, R: Integer;
begin
  Pr := PRS[E.Op];
  { a power groups from the right }
  R := Ord(E.Op = noPow);
  Result := ExprText(E.Left, Pr + R) + ' ' + SIGNS[E.Op] + ' ';
  Result := Result + ExprText(E.Right, Pr + 1 - R);
  Result := Paren(Result, Level > Pr);
end;

function CompareText(E: TSyntaxNode; Level: Integer): string;
const
  SIGNS: array[noEq..noNotIn] of string = ('==', '!=', '<', '<=', '>',
    '>=', 'is', 'is not', 'in', 'not in');
var
  I: Integer;
begin
  Result := ExprText(E.Left, PR_CMP + 1);
  for I := 0 to High(E.Comparators) do
    Result := Result + ' ' + SIGNS[E.Ops[I]] + ' ' +
      ExprText(E.Comparators[I], PR_CMP + 1);
  Result := Paren(Result, Level > PR_CMP);
end;

function CallText(E: TSyntaxNode): string;
var
  I: Integer;
  S: string;
begin
  Result := ExprText(E.Func, PR_ATOM);
  { a generator that is the only argument brings its parentheses }
  if (Length(E.CallArgs) = 1) and (Length(E.Keywords) = 0) and
    (E.CallArgs[0].Kind = nkGeneratorExp) then
    Exit(Result + ExprText(E.CallArgs[0], PR_TEST));
  S := ListText(E.CallArgs);
  for I := 0 to High(E.Keywords) do
  begin
    if S <> '' then
      S := S + ', ';
    if E.Keywords[I].HasIdent then
      S := S + E.Keywords[I].Ident + '='
    else
      S := S + '**';
    S := S + ExprText(E.Keywords[I].Value, PR_TEST);
  end;
  Result := Result + '(' + S + ')';
end;

function DictText(E: TSyntaxNode): string;
var
  I: Integer;
begin
  Result := '{';
  for I := 0 to High(E.Values) do
  begin
    if I > 0 then
      Result := Result + ', ';
    if E.Keys[I] = nil then
      Result := Result + '**' + ExprText(E.Values[I], PR_EXPR)
    else
    begin
      Result := Result + ExprText(E.Keys[I], PR_TEST) + ': ';
      Result := Result + ExprText(E.Values[I], PR_TEST);
    end;
  end;
  Result := Result + '}';
end;

function SliceText(E: TSyntaxNode): string;
begin
  Result := '';
  if E.Lower <> nil then
    Result := ExprText(E.Lower, PR_TEST);
  Result := Result + ':';
  if E.Upper <> nil then
    Result := Result + ExprText(E.Upper, PR_TEST);
  if E.Step <> nil then
    Result := Result + ':' + ExprText(E.Step, PR_TEST);
end;

{ append_ast_expr }
function ExprText(E: TSyntaxNode; Level: Integer): string;
begin
  case E.Kind of
    nkBoolOp:
      Result := BoolOpText(E, Level);
    nkBinOp:
      Result := BinOpText(E, Level);
    nkUnaryOp:
      case E.Op of
        noNot:
          Result := Paren('not ' + ExprText(E.Operand, PR_NOT),
            Level > PR_NOT);
        noInvert:
          Result := Paren('~' + ExprText(E.Operand, PR_FACTOR),
            Level > PR_FACTOR);
        noUAdd:
          Result := Paren('+' + ExprText(E.Operand, PR_FACTOR),
            Level > PR_FACTOR);
      else
        Result := Paren('-' + ExprText(E.Operand, PR_FACTOR),
          Level > PR_FACTOR);
      end;
    nkLambda:
      begin
        Result := 'lambda';
        if Length(E.Args.ArgList) + Length(E.Args.PosOnlyArgs) > 0 then
          Result := Result + ' ';
        Result := Result + ArgsText(E.Args) + ': ';
        Result := Result + ExprText(E.BodyExpr, PR_TEST);
        Result := Paren(Result, Level > PR_TEST);
      end;
    nkIfExp:
      begin
        Result := ExprText(E.BodyExpr, PR_TEST + 1) + ' if ';
        Result := Result + ExprText(E.Test, PR_TEST + 1) + ' else ';
        Result := Result + ExprText(E.OrElseExpr, PR_TEST);
        Result := Paren(Result, Level > PR_TEST);
      end;
    nkDict:
      Result := DictText(E);
    nkSet:
      Result := '{' + ListText(E.Elts) + '}';
    nkGeneratorExp:
      Result := '(' + ExprText(E.Elt, PR_TEST) +
        GeneratorsText(E.Generators) + ')';
    nkListComp:
      Result := '[' + ExprText(E.Elt, PR_TEST) +
        GeneratorsText(E.Generators) + ']';
    nkSetComp:
      Result := '{' + ExprText(E.Elt, PR_TEST) +
        GeneratorsText(E.Generators) + '}';
    nkDictComp:
      Result := '{' + ExprText(E.Key, PR_TEST) + ': ' +
        ExprText(E.Value, PR_TEST) + GeneratorsText(E.Generators) + '}';
    nkYield:
      if E.Value = nil then
        Result := '(yield)'
      else
        Result := '(yield ' + ExprText(E.Value, PR_TEST) + ')';
    nkYieldFrom:
      Result := '(yield from ' + ExprText(E.Value, PR_TEST) + ')';
    nkAwait:
      Result := Paren('await ' + ExprText(E.Value, PR_ATOM),
        Level > PR_AWAIT);
    nkCompare:
      Result := CompareText(E, Level);
    nkCall:
      Result := CallText(E);
    nkConstant:
      begin
        if E.Const_.Kind = pcEllipsis then
          Exit('...');
        Result := ConstantText(E.Const_);
        if E.IsUText then
          Result := 'u' + Result;
      end;
    nkJoinedStr:
      Result := JoinedText(E, False);
    nkFormattedValue:
      Result := FormattedText(E);
    nkAttribute:
      begin
        Result := ExprText(E.Value, PR_ATOM);
        { the point after an int would belong to the number }
        if (E.Value.Kind = nkConstant) and
          (E.Value.Const_.Kind = pcInt) then
          Result := Result + ' ';
        Result := Result + '.' + E.Ident;
      end;
    nkSubscript:
      Result := ExprText(E.Value, PR_ATOM) + '[' +
        ExprText(E.Slice, PR_TUPLE) + ']';
    nkStarred:
      Result := '*' + ExprText(E.Value, PR_EXPR);
    nkSlice:
      Result := SliceText(E);
    nkName:
      Result := E.Ident;
    nkList:
      Result := '[' + ListText(E.Elts) + ']';
    nkTuple:
      begin
        if Length(E.Elts) = 0 then
          Exit('()');
        Result := ListText(E.Elts);
        if Length(E.Elts) = 1 then
          Result := Result + ',';
        Result := Paren(Result, Level > PR_TUPLE);
      end;
    nkNamedExpr:
      begin
        Result := ExprText(E.Target, PR_ATOM) + ' := ';
        Result := Result + ExprText(E.Value, PR_ATOM);
        Result := Paren(Result, Level > PR_TUPLE);
      end;
  else
    raise EPyRuntimeError.Create('unknown expression kind');
  end;
end;

function ExprAsText(E: TSyntaxNode): string;
begin
  Result := ExprText(E, PR_TEST);
end;

procedure FillIndex;
var
  K: TNodeKind;
begin
  KindIndex := TStringList.Create;
  KindIndex.CaseSensitive := True;
  KindIndex.UseLocale := False;
  for K := Succ(Low(TNodeKind)) to High(TNodeKind) do
    KindIndex.AddObject(KIND_NAMES[K], TObject(Pointer(PtrUInt(Ord(K)))));
  KindIndex.Sorted := True;
end;

initialization
  FillIndex;

finalization
  KindIndex.Free;
end.
