program test_Inspect;

{ Console test runner for Inspect. The steps of inspect_goldens.inc have
  the answers of real CPython 3.12 (src/inspect_goldens.py): three
  modules are imported, then signature, Parameter, Signature, bind,
  getfullargspec, getcallargs, the predicates, getsource and the other
  source functions, getdoc, getfile, getmodule, unwrap, getmro,
  getclasstree, get_annotations, text signatures, cleandoc, indentsize,
  getmodulename and getblock answer on their objects. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, PyErrors, Json, Ast, StringX, TestKit, ServerKit,
  Tokenize, Re, PyObjects, Inspect;

{$I inspect_goldens.inc}

const
  DIR = '/tmp/inspect_goldens';

{ a path of the goldens: a module and attributes, dotted; a part ending
  in '()' is object.__new__ of that class }
function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
  P: string;
  Inst: Boolean;
begin
  Parts := Path.Split(['.']);
  Result := InspectModule(Parts[0]);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Parts[0]));
  for I := 1 to High(Parts) do
  begin
    P := Parts[I];
    Inst := (Length(P) > 2) and (Copy(P, Length(P) - 1, 2) = '()');
    if Inst then
      P := Copy(P, 1, Length(P) - 2);
    Result := PyGetAttr(Result, P);
    if Inst then
      Result := PyNewInstance(Result);
  end;
end;

function JoinStr(const Parts: TStringArray; const Sep: string): string;
begin
  Result := string.Join(Sep, Parts);
end;

procedure Add(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function ReprOrNone(Found: Boolean; const S: string): string;
begin
  if Found then
    Result := PythonReprStr(S)
  else
    Result := 'None';
end;

{ eval() of a list of arguments }
function EvalArgs(const S: string): TPyObjArray;
var
  V: TPyObj;
  I: Integer;
begin
  V := PyEval(S);
  Result := nil;
  if V.Kind = okTuple then
    Exit(V.Items);
  for I := 0 to High(V.Value.Items) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := PyData(V.Value.Items[I]);
  end;
end;

{ eval() of a dict of keyword arguments }
function EvalKwargs(const S: string): TPyNamespace;
var
  V: TJsonValue;
  Keys, Values: TJsonValue;
  I: Integer;
begin
  Result := Default(TPyNamespace);
  V := AstLiteralEval(S);
  Keys := JsonGet(V, 'keys');
  Values := JsonGet(V, 'values');
  for I := 0 to High(Keys.Items) do
    NsSet(Result, Keys.Items[I].StringValue, PyData(Values.Items[I]));
end;

function KindOf(const S: string): TParamKind;
var
  K: TParamKind;
begin
  for K := Low(TParamKind) to High(TParamKind) do
    if ParamKindName(K) = S then
      Exit(K);
  raise EPyAttributeError.CreateFmt(
    'type object ''Parameter'' has no attribute ''%s''', [S]);
end;

function IsInteger(const S: string): Boolean;
var
  I: Integer;
  T: string;
begin
  T := S;
  if Copy(T, 1, 1) = '-' then
    T := Copy(T, 2, MaxInt);
  if T = '' then
    Exit(False);
  for I := 1 to Length(T) do
    if not (T[I] in ['0'..'9']) then
      Exit(False);
  Result := True;
end;

function Preds(O: TPyObj): string;
var
  Names: TStringArray;
begin
  Names := nil;
  if IsModule(O) then Add(Names, 'ismodule');
  if IsClass(O) then Add(Names, 'isclass');
  if IsMethod(O) then Add(Names, 'ismethod');
  if IsMethodDescriptor(O) then Add(Names, 'ismethoddescriptor');
  if IsDataDescriptor(O) then Add(Names, 'isdatadescriptor');
  if IsFunction(O) then Add(Names, 'isfunction');
  if IsGeneratorFunction(O) then Add(Names, 'isgeneratorfunction');
  if IsCoroutineFunction(O) then Add(Names, 'iscoroutinefunction');
  if IsAsyncGenFunction(O) then Add(Names, 'isasyncgenfunction');
  if IsBuiltin(O) then Add(Names, 'isbuiltin');
  if IsRoutine(O) then Add(Names, 'isroutine');
  if IsAbstract(O) then Add(Names, 'isabstract');
  if IsCode(O) then Add(Names, 'iscode');
  if IsGetSetDescriptor(O) then Add(Names, 'isgetsetdescriptor');
  if IsMemberDescriptor(O) then Add(Names, 'ismemberdescriptor');
  if IsMethodWrapper(O) then Add(Names, 'ismethodwrapper');
  Result := JoinStr(Names, ' ');
end;

function Params(const Sig: TSignature): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(Sig.Parameters) do
    Add(Parts, ParameterRepr(Sig.Parameters[I]) + ' ' +
      ParamKindName(Sig.Parameters[I].Kind));
  if Sig.ReturnAnnotation <> nil then
    Add(Parts, '-> ' + FormatAnnotation(Sig.ReturnAnnotation));
  Add(Parts, SignatureRepr(Sig));
  Result := JoinStr(Parts, '; ');
end;

function Bind(const A: TStringArray): string;
var
  Sig: TSignature;
  BA: TBoundArguments;
  Parts: TStringArray;
begin
  Sig := Signature(Resolve(A[0]));
  if KitArg(A, 3, '0') = '1' then
    BA := SignatureBindPartial(Sig, EvalArgs(A[1]), EvalKwargs(A[2]))
  else
    BA := SignatureBind(Sig, EvalArgs(A[1]), EvalKwargs(A[2]));
  Parts := nil;
  Add(Parts, BoundRepr(BA));
  Add(Parts, PyRepr(PyTupleOf(BoundArgs(BA))));
  Add(Parts, PyRepr(PyDictOf(BoundKwargs(BA))));
  BoundApplyDefaults(BA);
  Add(Parts, BoundRepr(BA));
  Result := JoinStr(Parts, '; ');
end;

function Param(const A: TStringArray): string;
var
  Name, Kind: string;
  Def, Ann: TPyObj;
  P: TParameter;
begin
  Name := KitArg(A, 0);
  Kind := KitArg(A, 1);
  Def := nil;
  Ann := nil;
  if KitArg(A, 2) <> '' then
    Def := PyEval(KitArg(A, 2));
  if KitArg(A, 3) <> '' then
    Ann := PyEval(KitArg(A, 3));
  if IsInteger(Kind) then
    P := MakeParameterOfKind(Name, PyData(JsonInt(StrToInt64(Kind))), Def,
      Ann)
  else
    try
      P := MakeParameter(Name, KindOf(Kind), Def, Ann);
    except
      on EPyAttributeError do
        P := MakeParameterOfKind(Name, PyStr(Kind), Def, Ann);
    end;
  Result := ParameterRepr(P) + ' ' + ParamKindName(P.Kind);
end;

function SigNew(const A: TStringArray): string;
var
  Ps: TParameterArray;
  I: Integer;
  Bits: TStringArray;
  Def: TPyObj;
begin
  Ps := nil;
  for I := 0 to High(A) do
  begin
    Bits := A[I].Split([':'], 3);
    Def := nil;
    if Length(Bits) > 2 then
      Def := PyEval(Bits[2]);
    SetLength(Ps, Length(Ps) + 1);
    Ps[High(Ps)] := MakeParameter(Bits[0], KindOf(Bits[1]), Def);
  end;
  Result := SignatureStr(MakeSignature(Ps));
end;

function GetBlockOf(const A: TStringArray): string;
var
  Lines, Parts: TStringArray;
  I: Integer;
begin
  Lines := GetBlock(A);
  Parts := nil;
  for I := 0 to High(Lines) do
    Add(Parts, PythonReprStr(Lines[I]));
  Result := '[' + JoinStr(Parts, ', ') + ']';
end;

function Tree(const A: TStringArray): string;
var
  Paths: TStringArray;
  Classes: TPyObjArray;
  I: Integer;
begin
  Paths := A[0].Split([',']);
  Classes := nil;
  SetLength(Classes, Length(Paths));
  for I := 0 to High(Paths) do
    Classes[I] := Resolve(Paths[I]);
  Result := GetClassTree(Classes, A[1] = '1');
end;

function Mro(const Path: string): string;
var
  M: TPyObjArray;
  Parts: TStringArray;
  I: Integer;
begin
  M := GetMro(Resolve(Path));
  Parts := nil;
  for I := 0 to High(M) do
    Add(Parts, M[I].QualName);
  Result := JoinStr(Parts, ' ');
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Found: Boolean;
  S: string;
  LNum: Integer;
  Lines: TStringArray;
  M: TPyObj;
begin
  Result := '';
  if Verb = 'module' then
    InspectLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1])
  else if Verb = 'sig' then
    Result := SignatureStr(Signature(Resolve(A[0])))
  else if Verb = 'sigx' then
    Result := SignatureStr(Signature(Resolve(A[0]),
      Pos('f', KitArg(A, 1)) > 0, Pos('e', KitArg(A, 1)) > 0))
  else if Verb = 'params' then
    Result := Params(Signature(Resolve(A[0])))
  else if Verb = 'spec' then
    Result := FullArgSpecRepr(GetFullArgSpec(Resolve(A[0])))
  else if Verb = 'bind' then
    Result := Bind(A)
  else if Verb = 'callargs' then
    Result := PyRepr(GetCallArgs(Resolve(A[0]), EvalArgs(A[1]),
      EvalKwargs(A[2])))
  else if Verb = 'preds' then
    Result := Preds(Resolve(A[0]))
  else if Verb = 'source' then
    Result := GetSource(Resolve(A[0]))
  else if Verb = 'lines' then
  begin
    Lines := GetSourceLines(Resolve(A[0]), LNum);
    Result := Format('%d %d', [LNum, Length(Lines)]);
  end
  else if Verb = 'comments' then
  begin
    S := GetComments(Resolve(A[0]), Found);
    Result := ReprOrNone(Found, S);
  end
  else if Verb = 'doc' then
  begin
    S := GetDoc(Resolve(A[0]), Found);
    Result := ReprOrNone(Found, S);
  end
  else if Verb = 'file' then
    Result := StringReplace(GetFile(Resolve(A[0])), DIR, '<dir>',
      [rfReplaceAll])
  else if Verb = 'srcfile' then
  begin
    S := GetSourceFile(Resolve(A[0]));
    Result := ReprOrNone(S <> '', StringReplace(S, DIR, '<dir>',
      [rfReplaceAll]));
  end
  else if Verb = 'getmodule' then
  begin
    M := GetModule(Resolve(A[0]));
    if M = nil then
      Result := 'None'
    else
      Result := PythonReprStr(M.Name);
  end
  else if Verb = 'unwrap' then
    Result := PyGetAttr(Unwrap(Resolve(A[0])), '__qualname__')
      .Value.StringValue
  else if Verb = 'mro' then
    Result := Mro(A[0])
  else if Verb = 'tree' then
    Result := Tree(A)
  else if Verb = 'ann' then
    Result := PyRepr(GetAnnotations(Resolve(A[0]), A[1] = '1'))
  else if Verb = 'textsig' then
    Result := SignatureStr(SignatureFromStr(Resolve(A[0]), KitArg(A, 1)))
  else if Verb = 'param' then
    Result := Param(A)
  else if Verb = 'signew' then
    Result := SigNew(A)
  else if Verb = 'cleandoc' then
    Result := PythonReprStr(CleanDoc(KitArg(A, 0)))
  else if Verb = 'indentsize' then
    Result := IntToStr(IndentSize(KitArg(A, 0)))
  else if Verb = 'modname' then
  begin
    S := GetModuleName(A[0], Found);
    Result := ReprOrNone(Found, S);
  end
  else if Verb = 'getblock' then
    Result := GetBlockOf(A);
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is ETokenError then
    Result := Format('TokenError: (%s, (%d, %d))',
      [PythonReprStr(ETokenError(E).Msg), ETokenError(E).Lineno,
      ETokenError(E).Offset])
  else if E is EIndentationError then
    Result := 'IndentationError: ' + E.Message
  else if E is ESyntaxError then
    Result := 'SyntaxError: ' + E.Message;
end;

{ checks beyond the goldens }
procedure TestApi;
var
  M, F: TPyObj;
  Sig: TSignature;
  Spec: TFullArgSpec;
begin
  M := InspectLoadModule('api', DIR + '/api.py',
    'def f(a, b: int = 3, *c, d, **e) -> None:' + #10 + '    pass' + #10);
  F := PyGetAttr(M, 'f');
  Sig := Signature(F);
  Check(Length(Sig.Parameters) = 5, 'five parameters');
  Check(Sig.Parameters[1].Kind = pkPositionalOrKeyword, 'b kind');
  Check(PyRepr(Sig.Parameters[1].Default) = '3', 'b default');
  Check(SignatureStr(Sig) = '(a, b: int = 3, *c, d, **e) -> None',
    'str of the signature');
  Spec := GetFullArgSpec(F);
  Check(Spec.VarArgs = 'c', 'varargs');
  Check(Spec.VarKw = 'e', 'varkw');
  Check(GetSource(F) = 'def f(a, b: int = 3, *c, d, **e) -> None:' + #10 +
    '    pass' + #10, 'getsource');
  try
    InspectLoadModule('bad', DIR + '/bad.py', 'while True: pass' + #10);
    Check(False, 'a loop is not run by the model');
  except
    on EInspectError do
      Check(True, 'a loop is not run by the model');
  end;
end;

begin
  KitRun(STEPS, @Step, @ErrorText);
  TestApi;
  InspectReset;
  RePurge;
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
