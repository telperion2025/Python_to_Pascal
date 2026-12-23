program test_Abc;

{ Console test runner for Abc. The steps of abc_goldens.inc have the
  answers of real CPython 3.12 (src/abc_goldens.py): register, the
  cache token, issubclass and isinstance with ABCs, virtual and real
  subclasses, the caches, abstract methods, object() of an abstract
  class, update_abstractmethods and __subclasshook__, over modules the
  object model of PyObjects runs. The checks of the Pascal API (Pascal
  classes as ABCs) are from CPython 3.12 abc probed 2026-12-12. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyErrors, Json, StringX, TestKit, ServerKit, PyObjects, Abc;

{$I abc_goldens.inc}

const
  DIR = '/tmp/abc_goldens';

type
  TShape = class(TABC)
    function Area: Double; virtual; abstract;
  end;
  TCircle = class(TShape)
    function Area: Double; override;
  end;
  TSquare = class(TShape)
  end;
  TDrawable = class(TABC)
  end;
  TFake = class
  end;
  TSubFake = class(TFake)
  end;
  TA = class(TABC)
  end;
  TB = class(TA)
  end;
  TC = class
  end;
  TUnrelated = class
  end;

function TCircle.Area: Double;
begin
  Result := 3.14;
end;

var
  Caught: Boolean;
  EMsg, EClass: string;
  MetaDrawable, MetaA, MetaB: TABCMeta;
  Token1: Int64;
  C: TCircle;
  F: TFake;
  O: TObject;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(TestKit.PassCount)
  else
  begin
    Inc(TestKit.FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

{ ---- the steps ---- }

function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
begin
  if Path = 'None' then
    Exit(PyNone);
  Parts := Path.Split(['.']);
  if Parts[0] = 'builtins' then
    Result := PyBuiltins
  else
    Result := PyModule(Parts[0]);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Parts[0]));
  for I := 1 to High(Parts) do
    Result := PyGetAttr(Result, Parts[I]);
end;

function Info(const Spec: string): TPyObj;
var
  Parts: TStringArray;
  Items: TPyObjArray;
  I: Integer;
begin
  if Pos(',', Spec) = 0 then
    Exit(Resolve(Spec));
  Parts := Spec.Split([',']);
  Items := nil;
  for I := 0 to High(Parts) do
    AddObj(Items, Resolve(Parts[I]));
  Result := PyTupleOf(Items);
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function StrRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

function QualName(O: TPyObj): string;
begin
  Result := PyGetAttr(O, '__qualname__').Value.StringValue;
end;

{ any('quack' in B.__dict__ for B in C.__mro__) and True, or
  NotImplemented }
function QuackHook(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Mro: TPyObjArray;
  I: Integer;
  V: TPyObj;
begin
  Mro := ComputeMro(Args[1]);
  for I := 0 to High(Mro) do
    if NsFind(Mro[I].Dict, 'quack', V) then
      Exit(PyData(JsonBool(True)));
  Result := nil;
end;

var
  Mark: Int64 = 0;

{ calls a function of the modelled abc module, as a module would }
function CallAbc(const Owner, Name: string; const Args: TPyObjArray): TPyObj;
begin
  Result := PyCall(PyGetAttr(Resolve(Owner), Name), Args,
    Default(TPyNamespace));
end;

function Step(const Verb: string; const A: TStringArray): string;
begin
  Result := '';
  if Verb = 'module' then
    PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1])
  else if Verb = 'issub' then
    Result := BoolRepr(PyIsSubclass(Resolve(A[0]), Info(A[1])))
  else if Verb = 'isinst' then
    Result := BoolRepr(PyIsInstance(Resolve(A[0]), Info(A[1])))
  else if Verb = 'register' then
    { through the attribute, as Base.register(C) is }
    Result := QualName(PyCall(PyGetAttr(Resolve(A[0]), 'register'),
      TPyObjArray.Create(Resolve(A[1])), Default(TPyNamespace)))
  else if Verb = 'mark' then
    Mark := AbcGetCacheToken
  else if Verb = 'token' then
    Result := IntToStr(CallAbc('abc', 'get_cache_token', nil).Value.IntValue
      - Mark)
  else if Verb = 'new' then
    PyNewInstance(Resolve(A[0]))
  else if Verb = 'abstracts' then
    Result := StrRepr(AbcAbstractMethods(Resolve(A[0])))
  else if Verb = 'update' then
    Result := QualName(CallAbc('abc', 'update_abstractmethods',
      TPyObjArray.Create(Resolve(A[0]))))
  else if Verb = 'regclear' then
    AbcRegistryClear(Resolve(A[0]))
  else if Verb = 'cacheclear' then
    CallAbc(A[0], '_abc_caches_clear', nil)
  else if Verb = 'hook' then
    AbcSetSubclassHook(Resolve(A[0]), @QuackHook)
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

procedure TestPascalApi;
begin
  { normal hierarchy }
  MetaA := TABCMeta.Create(TA);
  Check(MetaA.IsSubclass(TB), 'normal subclass golden');
  Check(MetaA.IsSubclass(TA), 'self subclass golden');
  Check(not MetaA.IsSubclass(TUnrelated), 'unrelated golden');
  Check(ABCIsSubclass(TCircle, TShape), 'global subclass golden');

  { register returns the class }
  MetaDrawable := TABCMeta.Create(TDrawable);
  Check(MetaDrawable.RegisterClass(TFake) = TFake,
    'register returns golden');
  Check(MetaDrawable.IsSubclass(TFake), 'virtual subclass golden');
  Check(MetaDrawable.IsSubclass(TSubFake),
    'subclass of registered golden');
  F := TFake.Create;
  Check(MetaDrawable.IsInstance(F), 'virtual instance golden');
  F.Free;
  O := TObject.Create;
  Check(not MetaDrawable.IsInstance(O), 'unrelated instance golden');
  O.Free;

  { register errors }
  ResetCatch;
  try MetaDrawable.RegisterClass(nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'register nil raises golden');
  CheckStr('EABCTypeError', EClass, 'register nil class golden');
  CheckStr('Can only register classes', EMsg, 'register nil msg golden');

  { issubclass(nil) error }
  ResetCatch;
  try MetaDrawable.IsSubclass(nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('issubclass() arg 1 must be a class', EMsg,
    'issubclass nil msg golden');

  { transitive virtual registration }
  MetaB := TABCMeta.Create(TB);
  MetaA.RegisterClass(TB);
  MetaB.RegisterClass(TC);
  Check(MetaA.IsSubclass(TC), 'transitive virtual golden');
  Check(MetaA.IsSubclass(TB), 'direct virtual golden');
  Check(MetaB.IsSubclass(TC), 'direct virtual B golden');
  Check(not MetaB.IsSubclass(TA), 'reverse virtual golden');

  { cache token }
  Token1 := ABCCacheToken;
  Check(ABCCacheToken = Token1, 'token stable golden');
  ABCRegister(TDrawable, TUnrelated);
  Check(ABCCacheToken <> Token1, 'token changes golden');
  Check(MetaDrawable.IsSubclass(TUnrelated),
    'global register visible golden');
  Check(MetaDrawable.CacheToken = ABCCacheToken, 'meta token golden');

  { sibling registrations are independent }
  Check(not MetaA.IsSubclass(TFake), 'sibling isolation golden');

  { isinstance() with nil }
  Check(MetaDrawable.IsInstance(nil) = False, 'none instance golden');
  Check(ABCIsInstance(nil, TObject), 'none object golden');

  { ABC marker + abstract enforcement is compile-time;
    a concrete subclass works }
  C := TCircle.Create;
  Check(Abs(C.Area - 3.14) < 0.001, 'circle area golden');
  C.Free;

  MetaDrawable.Free;
  MetaA.Free;
  MetaB.Free;
end;

begin
  KitRun(STEPS, @Step);
  TestPascalApi;
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
