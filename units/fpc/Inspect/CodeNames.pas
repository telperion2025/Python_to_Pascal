unit CodeNames;

{ CodeNames - the names that the bytecode of a Python function loads.

  inspect.getclosurevars reads them from the function's instructions
  (LOAD_GLOBAL and LOAD_ATTR) and from co_freevars. There is no bytecode
  here, so this unit finds the same names in the Ast of the function, by
  the rules of CPython 3.12.13's compiler:

  - Python/symtable.c: which names are local, free or global, with global
    and nonlocal statements, comprehensions, private names (__x in class
    C is _C__x) and the __class__ that super() needs;
  - Python/ast_opt.c, through the AstOpt unit: constants are folded first;
  - Python/compile.c: what is compiled in the function itself, and what in
    a code object of its own (nested functions, lambdas, classes and
    generator expressions; list, set and dict comprehensions are inlined);
    super().x loads x with LOAD_SUPER_ATTR, annotations of local
    variables are not evaluated;
  - Python/flowgraph.c: code that cannot be reached is left out. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, Ast;

type
  TCodeNames = record
    FreeVars: TStringArray;     { co_freevars, sorted }
    Globals: TStringArray;      { the names of LOAD_GLOBAL, sorted }
    Attributes: TStringArray;   { the names of LOAD_ATTR, sorted }
  end;

{ the names of the function whose def or lambda is Node. Enclosing holds the
  names of the functions around it (with __class__ in a method), ClassName
  is the class whose body it is in, or ''. With FutureAnnotations (from
  __future__ import annotations), annotations are not evaluated. }
function CodeNamesOf(const Node: TJsonValue; const Enclosing: TStringArray;
  const ClassName: string; FutureAnnotations: Boolean = False): TCodeNames;

implementation

uses
  Classes, AstOpt;

type
  { the names of one code object }
  TNameWalker = class
  private
    FClassName: string;
    { a class body: functions inside do not see what it binds }
    FIsClass: Boolean;
    { from __future__ import annotations }
    FFuture: Boolean;
    { the names bound in the functions around this one }
    FEnclosing: TStringList;
    { the names of this function: local, declared global or nonlocal }
    FLocals, FGlobalDecl, FNonlocalDecl: TStringList;
    { the targets of the comprehensions the walk is in }
    FTargets: array of TStringList;
    { above 0 in code that is not reached }
    FDead: Integer;
    { a break out of the innermost loop is reached }
    FBroken: Boolean;
    { whether the function has a positional parameter }
    FHasArgs: Boolean;
    FFree, FGlobals, FAttrs: TStringList;
    function Mangle(const Name: string): string;
    procedure Bind(const Name: string);
    procedure BindArgs(const Args: TJsonValue);
    procedure CollectBindings(const Node: TJsonValue; InComp: Boolean);
    procedure BindTargets(const Node: TJsonValue; List: TStringList);
    function IsBound(const Name: string): Boolean;
    procedure LoadName(const Name: string);
    procedure LoadAttr(const Name: string);
    procedure Nested(Inner: TNameWalker);
    function NewInner: TNameWalker;
    function IsSuperCall(const Node: TJsonValue): Boolean;
    procedure VisitSeq(const Items: TJsonValue);
    procedure Visit(const Node: TJsonValue);
    procedure VisitDead(const Node: TJsonValue);
    procedure VisitFunction(const Node: TJsonValue);
    procedure VisitClass(const Node: TJsonValue);
    procedure VisitAlias(const Node: TJsonValue);
    procedure VisitComprehension(const Node: TJsonValue);
    procedure Condition(const Node: TJsonValue;
      out CanBeTrue, CanBeFalse: Boolean);
    function Statements(const Body: TJsonValue): Boolean;
    function Branch(const Body: TJsonValue; Reached: Boolean): Boolean;
    function Loop(const Node: TJsonValue): Boolean;
    function TryStatement(const Node: TJsonValue): Boolean;
    function MatchStatement(const Node: TJsonValue): Boolean;
    function Statement(const Node: TJsonValue): Boolean;
  public
    constructor Create(const AClassName: string);
    destructor Destroy; override;
    procedure RunFunction(const Node: TJsonValue);
  end;

{ a sorted set of names }
function NewNames: TStringList;
begin
  Result := TStringList.Create;
  { names that differ in case are two names }
  Result.CaseSensitive := True;
  Result.UseLocale := False;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
end;

{ a field that is a text; '' when it is None }
function TextField(const Node: TJsonValue; const Name: string): string;
begin
  Result := Ast.AstGetField(Node, Name).StringValue;
end;

{ whether a pattern matches anything: a name or _ }
function IsIrrefutable(const P: TJsonValue): Boolean;
var
  Alt, Inner: TJsonValue;
begin
  Result := False;
  if Ast.AstNodeType(P) = 'MatchAs' then
  begin
    Inner := Ast.AstGetField(P, 'pattern');
    Result := (Inner.Kind = jkNull) or IsIrrefutable(Inner);
  end
  else if Ast.AstNodeType(P) = 'MatchOr' then
    for Alt in Ast.AstGetField(P, 'patterns').Items do
      Result := Result or IsIrrefutable(Alt);
end;

{ the truth of a constant }
function ConstTruth(const V: TJsonValue): Boolean;
var
  T: string;
begin
  T := AstOpt.AstConstTypeName(V);
  if T = 'NoneType' then
    Exit(False);
  if T = 'bool' then
    Exit(V.BoolValue);
  if T = 'str' then
    Exit(V.StringValue <> '');
  T := AstOpt.AstConstRepr(V);
  { an int, a float, a complex number, bytes or a tuple }
  Result := (T <> '0') and (T <> '0.0') and (T <> '-0.0') and
    (T <> '0j') and (T <> '-0j') and (T <> 'b''''') and (T <> '()') and
    (T <> 'frozenset()');
end;

constructor TNameWalker.Create(const AClassName: string);
begin
  inherited Create;
  FClassName := AClassName;
  FEnclosing := NewNames;
  FLocals := NewNames;
  FGlobalDecl := NewNames;
  FNonlocalDecl := NewNames;
  FFree := NewNames;
  FGlobals := NewNames;
  FAttrs := NewNames;
end;

destructor TNameWalker.Destroy;
begin
  FEnclosing.Free;
  FLocals.Free;
  FGlobalDecl.Free;
  FNonlocalDecl.Free;
  FFree.Free;
  FGlobals.Free;
  FAttrs.Free;
  inherited Destroy;
end;

{ _Py_Mangle }
function TNameWalker.Mangle(const Name: string): string;
var
  I: Integer;
begin
  if (FClassName = '') or (Copy(Name, 1, 2) <> '__') or
    (Copy(Name, Length(Name) - 1, 2) = '__') or (Pos('.', Name) > 0) then
    Exit(Name);
  I := 1;
  while (I <= Length(FClassName)) and (FClassName[I] = '_') do
    Inc(I);
  { a class whose name is only underscores changes nothing }
  if I > Length(FClassName) then
    Exit(Name);
  Result := '_' + Copy(FClassName, I, MaxInt) + Name;
end;

{ ---- the names that a function binds ---- }

procedure TNameWalker.Bind(const Name: string);
begin
  if Name <> '' then
    FLocals.Add(Mangle(Name));
end;

procedure TNameWalker.BindArgs(const Args: TJsonValue);
const
  LISTS: array[0..2] of string = ('posonlyargs', 'args', 'kwonlyargs');
  SINGLE: array[0..1] of string = ('vararg', 'kwarg');
var
  I: Integer;
  A: TJsonValue;
begin
  for I := 0 to High(LISTS) do
    for A in Ast.AstGetField(Args, LISTS[I]).Items do
      Bind(TextField(A, 'arg'));
  for I := 0 to High(SINGLE) do
  begin
    A := Ast.AstGetField(Args, SINGLE[I]);
    if A.Kind <> jkNull then
      Bind(TextField(A, 'arg'));
  end;
  FHasArgs := (Length(Ast.AstGetField(Args, 'posonlyargs').Items) > 0) or
    (Length(Ast.AstGetField(Args, 'args').Items) > 0);
end;

{ the names bound by the statements and expressions of Node, without those
  of other scopes; in a comprehension only := binds }
procedure TNameWalker.CollectBindings(const Node: TJsonValue;
  InComp: Boolean);
var
  T, S: string;
  V, Child: TJsonValue;
  Names: TStringArray;
  Values: TAstNodeArray;
  I: Integer;
begin
  if Node.Kind = jkArray then
  begin
    for V in Node.Items do
      CollectBindings(V, InComp);
    Exit;
  end;
  if not Ast.AstIsNode(Node) then
    Exit;
  T := Ast.AstNodeType(Node);
  if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
  begin
    Bind(TextField(Node, 'name'));
    CollectBindings(Ast.AstGetField(Node, 'decorator_list'), InComp);
    V := Ast.AstGetField(Node, 'args');
    CollectBindings(Ast.AstGetField(V, 'defaults'), InComp);
    CollectBindings(Ast.AstGetField(V, 'kw_defaults'), InComp);
    Exit;
  end;
  if T = 'Lambda' then
  begin
    V := Ast.AstGetField(Node, 'args');
    CollectBindings(Ast.AstGetField(V, 'defaults'), InComp);
    CollectBindings(Ast.AstGetField(V, 'kw_defaults'), InComp);
    Exit;
  end;
  if T = 'ClassDef' then
  begin
    Bind(TextField(Node, 'name'));
    CollectBindings(Ast.AstGetField(Node, 'decorator_list'), InComp);
    if Length(Ast.AstGetField(Node, 'type_params').Items) = 0 then
    begin
      CollectBindings(Ast.AstGetField(Node, 'bases'), InComp);
      CollectBindings(Ast.AstGetField(Node, 'keywords'), InComp);
    end;
    Exit;
  end;
  if T = 'TypeAlias' then
  begin
    Bind(TextField(Ast.AstGetField(Node, 'name'), 'id'));
    Exit;
  end;
  if (T = 'ListComp') or (T = 'SetComp') or (T = 'DictComp') or
    (T = 'GeneratorExp') then
    InComp := True
  else if T = 'NamedExpr' then
  begin
    Bind(TextField(Ast.AstGetField(Node, 'target'), 'id'));
    CollectBindings(Ast.AstGetField(Node, 'value'), InComp);
    Exit;
  end
  else if T = 'Name' then
  begin
    if not InComp and
      (Ast.AstNodeType(Ast.AstGetField(Node, 'ctx')) <> 'Load') then
      Bind(TextField(Node, 'id'));
    Exit;
  end
  else if (T = 'Import') or (T = 'ImportFrom') then
  begin
    for V in Ast.AstGetField(Node, 'names').Items do
    begin
      S := TextField(V, 'asname');
      if S = '' then
      begin
        { import a.b binds a }
        S := TextField(V, 'name');
        I := Pos('.', S);
        if I > 0 then
          S := Copy(S, 1, I - 1);
      end;
      Bind(S);
    end;
    Exit;
  end
  else if (T = 'ExceptHandler') or (T = 'MatchAs') or (T = 'MatchStar') then
    Bind(TextField(Node, 'name'))
  else if T = 'MatchMapping' then
    Bind(TextField(Node, 'rest'))
  else if (T = 'Global') or (T = 'Nonlocal') then
  begin
    for V in Ast.AstGetField(Node, 'names').Items do
      if T = 'Global' then
        FGlobalDecl.Add(Mangle(V.StringValue))
      else
        FNonlocalDecl.Add(Mangle(V.StringValue));
    Exit;
  end;
  Ast.AstIterFields(Node, Names, Values);
  for Child in Values do
    CollectBindings(Child, InComp);
end;

{ the names that the target of a comprehension binds }
procedure TNameWalker.BindTargets(const Node: TJsonValue;
  List: TStringList);
var
  Child: TJsonValue;
begin
  for Child in Ast.AstWalk(Node) do
    if (Ast.AstNodeType(Child) = 'Name') and
      (Ast.AstNodeType(Ast.AstGetField(Child, 'ctx')) = 'Store') then
      List.Add(Mangle(TextField(Child, 'id')));
end;

{ ---- loads ---- }

{ whether the function itself or a comprehension around has the name }
function TNameWalker.IsBound(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := High(FTargets) downto 0 do
    if FTargets[I].IndexOf(Name) >= 0 then
      Exit(True);
  Result := (FLocals.IndexOf(Name) >= 0) and
    (FGlobalDecl.IndexOf(Name) < 0) and (FNonlocalDecl.IndexOf(Name) < 0);
end;

procedure TNameWalker.LoadName(const Name: string);
var
  S: string;
begin
  S := Mangle(Name);
  { symtable.c: super in a function means that __class__ is needed }
  if (S = 'super') and (FEnclosing.IndexOf('__class__') >= 0) and
    not IsBound('__class__') then
    FFree.Add('__class__');
  if IsBound(S) then
    Exit;
  { a free name counts wherever it stands }
  if (FGlobalDecl.IndexOf(S) < 0) and (FEnclosing.IndexOf(S) >= 0) then
  begin
    FFree.Add(S);
    Exit;
  end;
  if FDead = 0 then
    FGlobals.Add(S);
end;

procedure TNameWalker.LoadAttr(const Name: string);
begin
  if FDead = 0 then
    FAttrs.Add(Mangle(Name));
end;

{ a walker for the code of a scope inside this one }
function TNameWalker.NewInner: TNameWalker;
var
  I, J: Integer;
begin
  Result := TNameWalker.Create(FClassName);
  Result.FFuture := FFuture;
  Result.FEnclosing.AddStrings(FEnclosing);
  if not FIsClass then
    for I := 0 to FLocals.Count - 1 do
      if FGlobalDecl.IndexOf(FLocals[I]) < 0 then
        Result.FEnclosing.Add(FLocals[I]);
  for I := 0 to High(FTargets) do
    Result.FEnclosing.AddStrings(FTargets[I]);
  { what is global here is global inside too }
  for I := 0 to FGlobalDecl.Count - 1 do
  begin
    J := Result.FEnclosing.IndexOf(FGlobalDecl[I]);
    if J >= 0 then
      Result.FEnclosing.Delete(J);
  end;
end;

{ takes over what the inner code needs from the functions around this one }
procedure TNameWalker.Nested(Inner: TNameWalker);
var
  I: Integer;
begin
  for I := 0 to Inner.FFree.Count - 1 do
    if (FIsClass or not IsBound(Inner.FFree[I])) and
      (FEnclosing.IndexOf(Inner.FFree[I]) >= 0) then
      FFree.Add(Inner.FFree[I]);
  Inner.Free;
end;

{ ---- expressions ---- }

{ can_optimize_super_call: super().x and super(a, b).x }
function TNameWalker.IsSuperCall(const Node: TJsonValue): Boolean;
var
  F, Args, A, Call: TJsonValue;
begin
  Call := Ast.AstGetField(Node, 'value');
  if (Ast.AstNodeType(Call) <> 'Call') or
    (TextField(Node, 'attr') = '__class__') then
    Exit(False);
  F := Ast.AstGetField(Call, 'func');
  if (Ast.AstNodeType(F) <> 'Name') or (TextField(F, 'id') <> 'super') or
    (Length(Ast.AstGetField(Call, 'keywords').Items) > 0) or
    IsBound('super') or (FEnclosing.IndexOf('super') >= 0) or
    (FGlobalDecl.IndexOf('super') >= 0) then
    Exit(False);
  Args := Ast.AstGetField(Call, 'args');
  { two arguments that are not starred }
  if Length(Args.Items) = 2 then
  begin
    for A in Args.Items do
      if Ast.AstNodeType(A) = 'Starred' then
        Exit(False);
    Exit(True);
  end;
  { none: in a method with a parameter }
  Result := (Length(Args.Items) = 0) and FHasArgs and
    (FEnclosing.IndexOf('__class__') >= 0) and not IsBound('__class__');
end;

procedure TNameWalker.VisitSeq(const Items: TJsonValue);
var
  V: TJsonValue;
begin
  for V in Items.Items do
    Visit(V);
end;

procedure TNameWalker.VisitDead(const Node: TJsonValue);
begin
  Inc(FDead);
  Visit(Node);
  Dec(FDead);
end;

procedure TNameWalker.Visit(const Node: TJsonValue);
var
  T: string;
  Names: TStringArray;
  Values: TAstNodeArray;
  V, Args: TJsonValue;
  Inner: TNameWalker;
  B1, B2: Boolean;
begin
  if Node.Kind = jkArray then
  begin
    VisitSeq(Node);
    Exit;
  end;
  { null, a text or a number }
  if not Ast.AstIsNode(Node) then
    Exit;
  T := Ast.AstNodeType(Node);
  if T = 'Name' then
  begin
    if Ast.AstNodeType(Ast.AstGetField(Node, 'ctx')) = 'Load' then
      LoadName(TextField(Node, 'id'));
  end
  else if T = 'Attribute' then
  begin
    B1 := IsSuperCall(Node);
    Visit(Ast.AstGetField(Node, 'value'));
    if not B1 and
      (Ast.AstNodeType(Ast.AstGetField(Node, 'ctx')) = 'Load') then
      LoadAttr(TextField(Node, 'attr'));
  end
  else if T = 'Lambda' then
  begin
    Args := Ast.AstGetField(Node, 'args');
    VisitSeq(Ast.AstGetField(Args, 'defaults'));
    VisitSeq(Ast.AstGetField(Args, 'kw_defaults'));
    Inner := NewInner;
    Inner.RunFunction(Node);
    Nested(Inner);
  end
  else if (T = 'ListComp') or (T = 'SetComp') or (T = 'DictComp') or
    (T = 'GeneratorExp') then
    VisitComprehension(Node)
  else if T = 'IfExp' then
  begin
    Condition(Ast.AstGetField(Node, 'test'), B1, B2);
    V := Ast.AstGetField(Node, 'body');
    if B1 then
      Visit(V)
    else
      VisitDead(V);
    V := Ast.AstGetField(Node, 'orelse');
    if B2 then
      Visit(V)
    else
      VisitDead(V);
  end
  else if T = 'BoolOp' then
  begin
    { a constant can decide the value: False and x }
    B1 := Ast.AstNodeType(Ast.AstGetField(Node, 'op')) = 'And';
    B2 := False;
    for V in Ast.AstGetField(Node, 'values').Items do
      if B2 then
        VisitDead(V)
      else
      begin
        Visit(V);
        B2 := (Ast.AstNodeType(V) = 'Constant') and
          (ConstTruth(AstOpt.AstConstValue(V)) <> B1);
      end;
  end
  else
  begin
    Ast.AstIterFields(Node, Names, Values);
    for V in Values do
      Visit(V);
  end;
end;

{ compiler_jump_if: which way a test can go }
procedure TNameWalker.Condition(const Node: TJsonValue;
  out CanBeTrue, CanBeFalse: Boolean);
var
  T: string;
  V: TJsonValue;
  IsAnd, T1, F1, T2, F2, Going: Boolean;
begin
  CanBeTrue := True;
  CanBeFalse := True;
  T := Ast.AstNodeType(Node);
  if T = 'Constant' then
  begin
    CanBeTrue := ConstTruth(AstOpt.AstConstValue(Node));
    CanBeFalse := not CanBeTrue;
  end
  else if (T = 'UnaryOp') and
    (Ast.AstNodeType(Ast.AstGetField(Node, 'op')) = 'Not') then
    Condition(Ast.AstGetField(Node, 'operand'), CanBeFalse, CanBeTrue)
  else if T = 'BoolOp' then
  begin
    IsAnd := Ast.AstNodeType(Ast.AstGetField(Node, 'op')) = 'And';
    CanBeTrue := False;
    CanBeFalse := False;
    { whether the next operand is reached }
    Going := True;
    T1 := False;
    F1 := False;
    for V in Ast.AstGetField(Node, 'values').Items do
    begin
      if not Going then
      begin
        VisitDead(V);
        Continue;
      end;
      Condition(V, T1, F1);
      { the operand that ends the row }
      if IsAnd then
        CanBeFalse := CanBeFalse or F1
      else
        CanBeTrue := CanBeTrue or T1;
      if IsAnd then
        Going := T1
      else
        Going := F1;
    end;
    { all of them have been passed }
    if IsAnd then
      CanBeTrue := Going
    else
      CanBeFalse := Going;
  end
  else if T = 'IfExp' then
  begin
    Condition(Ast.AstGetField(Node, 'test'), T1, F1);
    CanBeTrue := False;
    CanBeFalse := False;
    if not T1 then
      Inc(FDead);
    Condition(Ast.AstGetField(Node, 'body'), T2, F2);
    if T1 then
    begin
      CanBeTrue := T2;
      CanBeFalse := F2;
    end
    else
      Dec(FDead);
    if not F1 then
      Inc(FDead);
    Condition(Ast.AstGetField(Node, 'orelse'), T2, F2);
    if F1 then
    begin
      CanBeTrue := CanBeTrue or T2;
      CanBeFalse := CanBeFalse or F2;
    end
    else
      Dec(FDead);
  end
  else
    Visit(Node);
end;

procedure TNameWalker.VisitComprehension(const Node: TJsonValue);
var
  Gens, G, V: TJsonValue;
  Targets: TStringList;
  Inner, W: TNameWalker;
  I, DeadBefore: Integer;
  T1, F1: Boolean;
begin
  Gens := Ast.AstGetField(Node, 'generators');
  { the first iterable is evaluated outside }
  Visit(Ast.AstGetField(Gens.Items[0], 'iter'));
  Targets := NewNames;
  for G in Gens.Items do
    BindTargets(Ast.AstGetField(G, 'target'), Targets);
  Inner := nil;
  W := Self;
  { a generator is a function of its own, the others are inlined, but
    not in a class body }
  if FIsClass or (Ast.AstNodeType(Node) = 'GeneratorExp') then
  begin
    Inner := NewInner;
    W := Inner;
  end;
  SetLength(W.FTargets, Length(W.FTargets) + 1);
  W.FTargets[High(W.FTargets)] := Targets;
  DeadBefore := W.FDead;
  for I := 0 to High(Gens.Items) do
  begin
    G := Gens.Items[I];
    if I > 0 then
      W.Visit(Ast.AstGetField(G, 'iter'));
    { a target can be x[i] or x.y }
    W.Visit(Ast.AstGetField(G, 'target'));
    for V in Ast.AstGetField(G, 'ifs').Items do
    begin
      W.Condition(V, T1, F1);
      if not T1 then
        Inc(W.FDead);
    end;
  end;
  if Ast.AstNodeType(Node) = 'DictComp' then
  begin
    W.Visit(Ast.AstGetField(Node, 'key'));
    W.Visit(Ast.AstGetField(Node, 'value'));
  end
  else
    W.Visit(Ast.AstGetField(Node, 'elt'));
  W.FDead := DeadBefore;
  SetLength(W.FTargets, High(W.FTargets));
  Targets.Free;
  if Inner <> nil then
    Nested(Inner);
end;

{ ---- definitions inside the function ---- }

procedure TNameWalker.VisitFunction(const Node: TJsonValue);
const
  LISTS: array[0..2] of string = ('posonlyargs', 'args', 'kwonlyargs');
  SINGLE: array[0..1] of string = ('vararg', 'kwarg');
var
  Args, A, Params: TJsonValue;
  Inner, Scope: TNameWalker;
  I: Integer;
begin
  VisitSeq(Ast.AstGetField(Node, 'decorator_list'));
  Args := Ast.AstGetField(Node, 'args');
  VisitSeq(Ast.AstGetField(Args, 'defaults'));
  VisitSeq(Ast.AstGetField(Args, 'kw_defaults'));
  Params := Ast.AstGetField(Node, 'type_params');
  Scope := Self;
  { type parameters are a scope around the function }
  if Length(Params.Items) > 0 then
  begin
    Scope := NewInner;
    for A in Params.Items do
      Scope.Bind(TextField(A, 'name'));
    { the bounds }
    Scope.VisitSeq(Params);
  end;
  if not FFuture then
  begin
    for I := 0 to High(LISTS) do
      for A in Ast.AstGetField(Args, LISTS[I]).Items do
        Scope.Visit(Ast.AstGetField(A, 'annotation'));
    for I := 0 to High(SINGLE) do
    begin
      A := Ast.AstGetField(Args, SINGLE[I]);
      if A.Kind <> jkNull then
        Scope.Visit(Ast.AstGetField(A, 'annotation'));
    end;
    Scope.Visit(Ast.AstGetField(Node, 'returns'));
  end;
  Inner := Scope.NewInner;
  Inner.RunFunction(Node);
  Scope.Nested(Inner);
  if Scope <> Self then
    Nested(Scope);
end;

procedure TNameWalker.VisitClass(const Node: TJsonValue);
var
  Params, A: TJsonValue;
  Body, Scope: TNameWalker;
  I: Integer;
begin
  VisitSeq(Ast.AstGetField(Node, 'decorator_list'));
  Params := Ast.AstGetField(Node, 'type_params');
  Scope := Self;
  if Length(Params.Items) > 0 then
  begin
    Scope := NewInner;
    Scope.FClassName := TextField(Node, 'name');
    for A in Params.Items do
      Scope.Bind(TextField(A, 'name'));
    Scope.VisitSeq(Params);
  end;
  Scope.VisitSeq(Ast.AstGetField(Node, 'bases'));
  Scope.VisitSeq(Ast.AstGetField(Node, 'keywords'));
  { a class body is no function: what it binds is not seen inside, but
    __class__ is }
  Body := Scope.NewInner;
  Body.FClassName := TextField(Node, 'name');
  Body.FEnclosing.Add('__class__');
  Body.FIsClass := True;
  Body.CollectBindings(Ast.AstGetField(Node, 'body'), False);
  Body.Statements(Ast.AstGetField(Node, 'body'));
  I := Body.FFree.IndexOf('__class__');
  if I >= 0 then
    Body.FFree.Delete(I);
  Scope.Nested(Body);
  if Scope <> Self then
    Nested(Scope);
end;

{ type X[T] = value: the value and the bounds are functions that run when
  they are asked for }
procedure TNameWalker.VisitAlias(const Node: TJsonValue);
var
  Params, A: TJsonValue;
  Scope: TNameWalker;
begin
  Params := Ast.AstGetField(Node, 'type_params');
  Scope := NewInner;
  for A in Params.Items do
    Scope.Bind(TextField(A, 'name'));
  Scope.VisitSeq(Params);
  Scope.Visit(Ast.AstGetField(Node, 'value'));
  Nested(Scope);
end;

{ ---- statements: each gives whether the next one is reached ---- }

function TNameWalker.Statements(const Body: TJsonValue): Boolean;
var
  S: TJsonValue;
  Skipped: Boolean;
begin
  Result := True;
  Skipped := False;
  for S in Body.Items do
  begin
    if not Result and not Skipped then
    begin
      { from here on nothing is run }
      Skipped := True;
      Inc(FDead);
    end;
    if not Statement(S) then
      Result := False;
  end;
  if Skipped then
    Dec(FDead);
end;

{ a body that is reached only when Reached }
function TNameWalker.Branch(const Body: TJsonValue;
  Reached: Boolean): Boolean;
begin
  if not Reached then
    Inc(FDead);
  Result := Statements(Body) and Reached;
  if not Reached then
    Dec(FDead);
end;

function TNameWalker.Loop(const Node: TJsonValue): Boolean;
var
  Outer, CanEnter, CanLeave: Boolean;
begin
  if Ast.AstNodeType(Node) = 'While' then
    Condition(Ast.AstGetField(Node, 'test'), CanEnter, CanLeave)
  else
  begin
    Visit(Ast.AstGetField(Node, 'iter'));
    Visit(Ast.AstGetField(Node, 'target'));
    CanEnter := True;
    CanLeave := True;
  end;
  Outer := FBroken;
  FBroken := False;
  Branch(Ast.AstGetField(Node, 'body'), CanEnter);
  { a break skips the else part }
  Result := FBroken;
  FBroken := Outer;
  if Branch(Ast.AstGetField(Node, 'orelse'), CanLeave) then
    Result := True;
end;

function TNameWalker.TryStatement(const Node: TJsonValue): Boolean;
var
  H, Final: TJsonValue;
  Broken: Boolean;
begin
  Broken := FBroken;
  Result := Statements(Ast.AstGetField(Node, 'body'));
  Result := Branch(Ast.AstGetField(Node, 'orelse'), Result);
  for H in Ast.AstGetField(Node, 'handlers').Items do
  begin
    Visit(Ast.AstGetField(H, 'type'));
    if Statements(Ast.AstGetField(H, 'body')) then
      Result := True;
  end;
  Final := Ast.AstGetField(Node, 'finalbody');
  if not Statements(Final) then
  begin
    { it leaves by itself, so no break gets through }
    Result := False;
    FBroken := Broken;
  end;
end;

function TNameWalker.MatchStatement(const Node: TJsonValue): Boolean;
var
  C, Guard: TJsonValue;
  Reached, T1, F1: Boolean;
begin
  Visit(Ast.AstGetField(Node, 'subject'));
  Result := False;
  Reached := True;
  for C in Ast.AstGetField(Node, 'cases').Items do
  begin
    { values and classes in the pattern are loaded }
    Visit(Ast.AstGetField(C, 'pattern'));
    Guard := Ast.AstGetField(C, 'guard');
    T1 := True;
    F1 := False;
    if Guard.Kind <> jkNull then
      Condition(Guard, T1, F1);
    if Branch(Ast.AstGetField(C, 'body'), T1) then
      Result := True;
    if IsIrrefutable(Ast.AstGetField(C, 'pattern')) and not F1 then
      Reached := False;
  end;
  { no case fits }
  if Reached then
    Result := True;
end;

function TNameWalker.Statement(const Node: TJsonValue): Boolean;
var
  T, TargetType: string;
  V, Target: TJsonValue;
  T1, F1: Boolean;
begin
  Result := True;
  T := Ast.AstNodeType(Node);
  if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
    VisitFunction(Node)
  else if T = 'ClassDef' then
    VisitClass(Node)
  else if (T = 'Return') or (T = 'Raise') then
  begin
    { value, or exc and cause }
    if T = 'Return' then
      Visit(Ast.AstGetField(Node, 'value'))
    else
    begin
      Visit(Ast.AstGetField(Node, 'exc'));
      Visit(Ast.AstGetField(Node, 'cause'));
    end;
    Result := False;
  end
  else if T = 'Break' then
  begin
    if FDead = 0 then
      FBroken := True;
    Result := False;
  end
  else if T = 'Continue' then
    Result := False
  else if T = 'If' then
  begin
    Condition(Ast.AstGetField(Node, 'test'), T1, F1);
    T1 := Branch(Ast.AstGetField(Node, 'body'), T1);
    F1 := Branch(Ast.AstGetField(Node, 'orelse'), F1);
    Result := T1 or F1;
  end
  else if (T = 'While') or (T = 'For') or (T = 'AsyncFor') then
    Result := Loop(Node)
  else if (T = 'Try') or (T = 'TryStar') then
    Result := TryStatement(Node)
  else if (T = 'With') or (T = 'AsyncWith') then
  begin
    VisitSeq(Ast.AstGetField(Node, 'items'));
    { __exit__ can hold an exception back }
    Statements(Ast.AstGetField(Node, 'body'));
  end
  else if T = 'Match' then
    Result := MatchStatement(Node)
  else if T = 'Assert' then
  begin
    Condition(Ast.AstGetField(Node, 'test'), T1, F1);
    V := Ast.AstGetField(Node, 'msg');
    if F1 then
      Visit(V)
    else
      VisitDead(V);
    Result := T1;
  end
  else if T = 'AugAssign' then
  begin
    { the target is read before it is set }
    Target := Ast.AstGetField(Node, 'target');
    TargetType := Ast.AstNodeType(Target);
    if TargetType = 'Name' then
      LoadName(TextField(Target, 'id'))
    else
      Visit(Target);
    if TargetType = 'Attribute' then
      LoadAttr(TextField(Target, 'attr'));
    Visit(Ast.AstGetField(Node, 'value'));
  end
  else if T = 'AnnAssign' then
  begin
    { the annotation of a local variable is not evaluated, but its names
      are in the symbol table }
    Visit(Ast.AstGetField(Node, 'value'));
    Visit(Ast.AstGetField(Node, 'target'));
    if not FFuture then
      VisitDead(Ast.AstGetField(Node, 'annotation'));
  end
  else if T = 'TypeAlias' then
    VisitAlias(Node)
  else if (T = 'Import') or (T = 'ImportFrom') or (T = 'Global') or
    (T = 'Nonlocal') then
    { nothing is loaded by name }
  else
    { Expr, Assign, Delete, Pass }
    Visit(Node);
end;

procedure TNameWalker.RunFunction(const Node: TJsonValue);
var
  Body: TJsonValue;
  I: Integer;
begin
  BindArgs(Ast.AstGetField(Node, 'args'));
  Body := Ast.AstGetField(Node, 'body');
  CollectBindings(Body, False);
  { a nonlocal statement alone makes a name free }
  for I := 0 to FNonlocalDecl.Count - 1 do
    if FEnclosing.IndexOf(FNonlocalDecl[I]) >= 0 then
      FFree.Add(FNonlocalDecl[I]);
  if Ast.AstNodeType(Node) = 'Lambda' then
    Visit(Body)
  else
    Statements(Body);
end;

{ the names of a list, sorted }
function ArrayOf(List: TStringList): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, List.Count);
  for I := 0 to List.Count - 1 do
    Result[I] := List[I];
end;

function CodeNamesOf(const Node: TJsonValue; const Enclosing: TStringArray;
  const ClassName: string; FutureAnnotations: Boolean): TCodeNames;
var
  W: TNameWalker;
  S: string;
begin
  W := TNameWalker.Create(ClassName);
  try
    for S in Enclosing do
      W.FEnclosing.Add(S);
    W.FFuture := FutureAnnotations;
    W.RunFunction(AstOpt.AstOptimize(Node, FutureAnnotations));
    Result.FreeVars := ArrayOf(W.FFree);
    Result.Globals := ArrayOf(W.FGlobals);
    Result.Attributes := ArrayOf(W.FAttrs);
  finally
    W.Free;
  end;
end;

end.
