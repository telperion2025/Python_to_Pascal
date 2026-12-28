program test_InspectMembers;

{ Console test runner for Inspect: the members of objects, the names that
  functions load, type parameters. The steps of
  inspectmembers_goldens.inc have the answers of real CPython 3.12
  (src/inspectmembers_goldens.py): dir, getmembers, getmembers_static,
  classify_class_attrs, getattr_static, getclosurevars, getargs,
  formatargvalues, __type_params__ and get_annotations. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, PyErrors, Json, Ast, StringX, TestKit, ServerKit, Re,
  PyObjects, Typing, Inspect, CodeNames;

{$I inspectmembers_goldens.inc}

const
  DIR = '/tmp/inspect_goldens';

{ a path of the goldens: see test_Inspect }
function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
  P: string;
  Inst: Boolean;
begin
  Parts := Path.Split(['.']);
  Result := PyObjects.PyModule(Parts[0]);
  for I := 1 to High(Parts) do
  begin
    P := Parts[I];
    Inst := P.EndsWith('()');
    if Inst then
      P := Copy(P, 1, Length(P) - 2);
    Result := PyObjects.PyGetAttr(Result, P);
    if Inst then
      Result := PyObjects.PyNewInstance(Result);
  end;
end;

{ NOT_MODELLED of the generator, as far as the model has the name }
function IsLeftOut(const Name: string): Boolean;
begin
  Result := (Name = '__builtins__') or (Name = '__closure__') or
    (Name = '__globals__');
end;

function ShowDir(O: TPyObj): string;
var
  Names: TStringArray;
  S: string;
begin
  Names := nil;
  for S in PyObjects.PyDir(O) do
    if not IsLeftOut(S) then
      PyObjects.AddStr(Names, S);
  Result := string.Join(' ', Names);
end;

{ show() of the generator }
function Show(V: TPyObj): string;
var
  Names: TStringArray;
  O: TPyObj;
begin
  if V.Kind = okMappingProxy then
  begin
    Names := Copy(V.Dict.Names);
    PyObjects.SortStrs(Names);
    Exit('mappingproxy(' + string.Join(' ', Names) + ')');
  end;
  if V.Kind = okModule then
    Exit('module ' + V.Name);
  if V.SetType = 'frozenset' then
  begin
    Names := nil;
    for O in V.Items do
      PyObjects.AddStr(Names, O.Value.StringValue);
    PyObjects.SortStrs(Names);
    Exit('frozenset(' + string.Join(' ', Names) + ')');
  end;
  if (V.Kind = okFunction) and ((V.ModuleName = 'typing') or
    (V.ModuleName = 'abc')) then
    Exit('function ' + V.Name);
  Result := PyObjects.PyRepr(V);
end;

{ the parts of ClosureVars, sorted by name }
function ShowNames(const NS: TPyNamespace): string;
var
  Names, Parts: TStringArray;
  S: string;
  V: TPyObj;
begin
  Names := Copy(NS.Names);
  PyObjects.SortStrs(Names);
  Parts := nil;
  for S in Names do
  begin
    PyObjects.NsFind(NS, S, V);
    PyObjects.AddStr(Parts, S + '=' + Show(V));
  end;
  Result := string.Join(' ', Parts);
end;

function IsData(O: TPyObj): Boolean;
begin
  Result := not Inspect.IsRoutine(O);
end;

function PredicateOf(const Name: string): TPredicate;
begin
  case Name of
    '': Result := nil;
    'isdata': Result := @IsData;
    'isfunction': Result := @Inspect.IsFunction;
    'isclass': Result := @Inspect.IsClass;
    'ismethod': Result := @Inspect.IsMethod;
    'isdatadescriptor': Result := @Inspect.IsDataDescriptor;
    'ismethoddescriptor': Result := @Inspect.IsMethodDescriptor;
    'ismemberdescriptor': Result := @Inspect.IsMemberDescriptor;
    'isroutine': Result := @Inspect.IsRoutine;
    'isbuiltin': Result := @Inspect.IsBuiltin;
  else
    raise EPyValueError.Create('no predicate ' + Name);
  end;
end;

function ShowMembers(const NS: TPyNamespace): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(NS.Names) do
    if not IsLeftOut(NS.Names[I]) then
      PyObjects.AddStr(Parts, NS.Names[I] + '=' + Show(NS.Objs[I]));
  Result := string.Join('; ', Parts);
end;

function ShowAttributes(const Attrs: TClassAttributeArray): string;
var
  Parts: TStringArray;
  A: TClassAttribute;
begin
  Parts := nil;
  for A in Attrs do
    PyObjects.AddStr(Parts, Format('%s: %s of %s, %s', [A.Name, A.Kind,
      A.DefiningClass.Name, Show(A.Obj)]));
  Result := string.Join('; ', Parts);
end;

function ShowClosure(const C: TClosureVars): string;
begin
  Result := Format('nonlocals: %s; globals: %s; builtins: %s; unbound: %s',
    [ShowNames(C.Nonlocals), ShowNames(C.Globals), ShowNames(C.Builtins),
    string.Join(' ', C.Unbound)]);
end;

{ repr() of a name or None }
function NameOrNone(const S: string): string;
begin
  Result := 'None';
  if S <> '' then
    Result := StringX.PythonReprStr(S);
end;

function ShowArguments(const A: TArguments): string;
var
  Parts: TStringArray;
  S: string;
begin
  Parts := nil;
  for S in A.Args do
    PyObjects.AddStr(Parts, StringX.PythonReprStr(S));
  Result := Format('Arguments(args=[%s], varargs=%s, varkw=%s)',
    [string.Join(', ', Parts), NameOrNone(A.VarArgs),
    NameOrNone(A.VarKw)]);
end;

{ the formatting functions of the steps }
function OwnArg(const Name: string): string;
begin
  Result := '<' + Name + '>';
end;

function OwnVarArgs(const Name: string): string;
begin
  Result := '<*' + Name + '>';
end;

function OwnVarKw(const Name: string): string;
begin
  Result := '<**' + Name + '>';
end;

function OwnValue(V: TPyObj): string;
begin
  Result := ':' + PyObjects.PyRepr(V);
end;

{ the values of formatargvalues }
function ValuesOf(const S: string): TPyNamespace;
var
  V, Keys, Vals: TJsonValue;
  I: Integer;
begin
  Result := Default(TPyNamespace);
  V := Ast.AstLiteralEval(S);
  Keys := Json.JsonGet(V, 'keys');
  Vals := Json.JsonGet(V, 'values');
  for I := 0 to High(Keys.Items) do
    PyObjects.NsSet(Result, Keys.Items[I].StringValue,
      PyObjects.PyData(Vals.Items[I]));
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  O: TPyObj;
  Args: TArguments;
begin
  Result := '';
  if Verb = '' then
    Exit;
  if Verb = 'module' then
  begin
    PyObjects.PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1]);
    Exit;
  end;
  O := Resolve(A[0]);
  case Verb of
    'dir': Result := ShowDir(O);
    'base': Result := PyObjects.PyRepr(PyObjects.PyGetAttr(O, '__base__'));
    'members':
      Result := ShowMembers(Inspect.GetMembers(O, PredicateOf(KitArg(A, 1))));
    'smembers':
      Result := ShowMembers(Inspect.GetMembersStatic(O,
        PredicateOf(KitArg(A, 1))));
    'classify': Result := ShowAttributes(Inspect.ClassifyClassAttrs(O));
    'static':
      if Length(A) > 2 then
        Result := Show(Inspect.GetAttrStatic(O, A[1], PyObjects.PyStr(A[2])))
      else
        Result := Show(Inspect.GetAttrStatic(O, A[1]));
    'closure': Result := ShowClosure(Inspect.GetClosureVars(O));
    'getargs': Result := ShowArguments(Inspect.GetArgs(O));
    'argvalues':
      begin
        Args := Inspect.GetArgs(O);
        if Length(A) > 2 then
          Result := Inspect.FormatArgValues(Args.Args, Args.VarArgs,
            Args.VarKw, ValuesOf(A[1]), @OwnArg, @OwnVarArgs, @OwnVarKw,
            @OwnValue)
        else
          Result := Inspect.FormatArgValues(Args.Args, Args.VarArgs,
            Args.VarKw, ValuesOf(A[1]));
      end;
    'typeparams':
      Result := PyObjects.PyRepr(PyObjects.PyGetAttr(O,
        '__type_params__')) + '; ' +
        Inspect.SignatureStr(Inspect.Signature(O)) + '; ' +
        PyObjects.PyRepr(Inspect.GetAnnotations(O)) + '; ' +
        PyObjects.PyRepr(Inspect.GetAnnotations(O, True));
    'ann': Result := PyObjects.PyRepr(Inspect.GetAnnotations(O, A[1] = '1'));
    'sig': Result := Inspect.SignatureStr(Inspect.Signature(O));
    'sigx': Result := Inspect.SignatureStr(Inspect.Signature(O,
      Pos('f', A[1]) > 0, Pos('e', A[1]) > 0));
  end;
end;

function ErrorText(E: Exception): string;
begin
  { an unknown name in an annotation }
  Result := '';
  if (E is EPyObjectsError) and (Pos('is not defined', E.Message) > 0) then
    Result := 'NameError: ' + E.Message;
  if E is Ast.ESyntaxError then
    Result := 'SyntaxError: ' + E.Message;
end;

{ checks beyond the goldens }
procedure TestApi;
var
  M: TPyObj;
  N: TCodeNames;
  Tree: TJsonValue;
begin
  M := PyObjects.PyLoadModule('own', DIR + '/own.py',
    'class C:' + #10 + '    def __dir__(self): return []' + #10);
  try
    PyObjects.PyDir(PyObjects.PyNewInstance(PyObjects.PyGetAttr(M, 'C')));
    TestKit.Check(False, 'a __dir__ in Python source is not run');
  except
    on EInspectError do
      TestKit.Check(True, 'a __dir__ in Python source is not run');
  end;
  Tree := Ast.AstParse('def f(x):' + #10 + '    return x.a, y, z');
  N := CodeNames.CodeNamesOf(Ast.AstGetField(Tree, 'body').Items[0],
    TStringArray.Create('y'), '');
  TestKit.CheckStr('y', string.Join(' ', N.FreeVars), 'the free names');
  TestKit.CheckStr('z', string.Join(' ', N.Globals), 'the global names');
  TestKit.CheckStr('a', string.Join(' ', N.Attributes), 'the attributes');
  TestKit.Check(BUFFER_FULL = 285, 'BufferFlags.FULL');
  TestKit.Check(BUFFER_RECORDS = 29, 'BufferFlags.RECORDS');
end;

begin
  KitRun(STEPS, @Step, @ErrorText);
  TestApi;
  PyObjectsReset;
  Re.RePurge;
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
