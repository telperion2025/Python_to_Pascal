program test_Dataclasses;

{ Console test runner for Dataclasses. The steps of
  dataclasses_goldens.inc have the answers of real CPython 3.12
  (src/dataclasses_goldens.py): the fields, signatures, namespaces,
  docstrings, parameters, generated methods and errors of dataclasses
  that modules the object model runs define. The checks of the instance
  API are from CPython 3.12 dataclasses probed 2026-12-13. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, StringX, PyErrors, TestKit, ServerKit,
  PyObjects, Abc, Inspect, Dataclasses;

{$I dataclasses_goldens.inc}

type
  THooks = class
    SeenIv: Integer;
    procedure PostInst(Inst: TJsonValue;
      const IV: array of TJsonValue);
    function MakeList: TJsonValue;
  end;

var
  Caught: Boolean;
  EMsg, EClass: string;
  EmptyArr: array of TJsonValue;
  Hooks: THooks;
  Opts: TDCOptions;
  PointDef, FDef, WCDef, ODef, BaseDef, ChildDef,
  KODef, NoHashDef: TDataclassDef;
  P, P2, W, FInst: TJsonValue;
  LabelF, BField: TDataclassFieldInfo;
  FieldsArr: TDataclassFieldArray;
  KwObj: TJsonValue;

procedure THooks.PostInst(Inst: TJsonValue;
  const IV: array of TJsonValue);
begin
  SeenIv := 0;
  if Length(IV) > 0 then
    SeenIv := IV[0].IntValue;
  SetField(Inst, 'a',
    JsonInt(GetField(Inst, 'a').IntValue + SeenIv));
end;

function THooks.MakeList: TJsonValue;
begin
  Result := JsonArray(EmptyArr);
end;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EClass := '';
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
end;

procedure CheckErr(const ExpMsg, ExpClass,
  What: string);
begin
  Check(Caught and (EMsg = ExpMsg) and
    (EClass = ExpClass),
    What + Format(
      ' (expected [%s] [%s], got [%s] [%s])',
      [ExpClass, ExpMsg, EClass, EMsg]));
end;


{ ---- the steps of dataclasses_goldens.inc, over the object model ---- }

const
  DIR = '/tmp/dataclasses_goldens';

function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
begin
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

procedure SortStrs(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > T) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function StrList(const A: TStringArray): string;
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

function Step(const Verb: string; const A: TStringArray): string;
var
  C: TPyObj;
  Names: TStringArray;
  Mro: TPyObjArray;
  I: Integer;
begin
  Result := '';
  if Verb = 'module' then
    PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1])
  else if Verb = 'fields' then
    Result := PyRepr(PyTupleOf(DcFields(Resolve(A[0]))))
  else if Verb = 'sig' then
    Result := SignatureStr(Signature(Resolve(A[0])))
  else if Verb = 'attrs' then
  begin
    C := Resolve(A[0]);
    Names := nil;
    for I := 0 to High(C.Dict.Names) do
      if not InStrs(['__module__', '__doc__', '__dict__', '__weakref__'],
        C.Dict.Names[I]) and (C.Dict.Objs[I].Kind <> okMemberDescriptor) then
        AddStr(Names, C.Dict.Names[I]);
    SortStrs(Names);
    Result := string.Join(' ', Names);
  end
  else if Verb = 'doc' then
    Result := PyRepr(PyGetAttr(Resolve(A[0]), '__doc__'))
  else if Verb = 'qual' then
    Result := PyGetAttr(Resolve(A[0]), '__qualname__').Value.StringValue
  else if Verb = 'repr' then
    Result := PyRepr(Resolve(A[0]))
  else if Verb = 'isdc' then
    Result := BoolRepr(DcIsDataclass(Resolve(A[0])))
  else if Verb = 'abstracts' then
    Result := StrList(AbcAbstractMethods(Resolve(A[0])))
  else if Verb = 'mro' then
  begin
    Mro := ComputeMro(Resolve(A[0]));
    Names := nil;
    for I := 0 to High(Mro) do
      AddStr(Names, Mro[I].QualName);
    Result := string.Join(' ', Names);
  end
  else if Verb = 'new' then
    PyNewInstance(Resolve(A[0]))
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

begin
  KitRun(STEPS, @Step);
  EmptyArr := nil;
  Hooks := THooks.Create;
  Opts := DCOptionsDefault;

  LabelF := FldDef('label', 'str', JsonString('p'));
  LabelF.Repr := False;
  PointDef := DefineDataclass('Point',
    [FldReq('x', 'int'),
     FldDef('y', 'int', JsonInt(0)), LabelF], Opts);

  P := MakeInstance(PointDef, [JsonInt(1)], JsonNull);
  CheckStr('Point(x=1, y=0)', DataclassRepr(P), 'repr');
  CheckStr('{"x": 1, "y": 0, "label": "p"}',
    JsonDump(AsDict(P)), 'asdict');
  CheckStr('[1, 0, "p"]', JsonDump(AsTuple(P)), 'astuple');
  P2 := MakeInstance(PointDef,
    [JsonInt(1), JsonInt(2)], JsonNull);
  Check(DataclassEq(P2,
    MakeInstance(PointDef, [JsonInt(1), JsonInt(2)],
      JsonNull)), 'eq true');
  Check(not DataclassEq(P2,
    MakeInstance(PointDef, [JsonInt(2), JsonInt(2)],
      JsonNull)), 'eq false');
  ResetCatch;
  try
    DataclassCompare(P2,
      MakeInstance(PointDef, [JsonInt(1), JsonInt(2)],
        JsonNull));
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''<'' not supported between instances of ' +
    '''Point'' and ''Point''',
    'EDcTypeError', 'compare without order raises');
  FieldsArr := DataclassFields(PointDef);
  Check(Length(FieldsArr) = 3, 'fields count');
  CheckStr(
    'Field(name=''x'',type=<class ''int''>,' +
    'default=<dataclasses._MISSING_TYPE object>,' +
    'default_factory=<dataclasses._MISSING_TYPE object>,' +
    'init=True,repr=True,hash=None,compare=True,' +
    'metadata=mappingproxy({}),kw_only=False,' +
    '_field_type=_FIELD)',
    FieldRepr(FieldsArr[0]), 'field repr x');
  CheckStr(
    'Field(name=''label'',type=<class ''str''>,default=''p'',' +
    'default_factory=<dataclasses._MISSING_TYPE object>,' +
    'init=True,repr=False,hash=None,compare=True,' +
    'metadata=mappingproxy({}),kw_only=False,' +
    '_field_type=_FIELD)',
    FieldRepr(FieldsArr[2]), 'field repr label');
  CheckStr('Point(x=9, y=0)',
    DataclassRepr(ReplaceInstance(P,
      JsonObject(['x'], [JsonInt(9)]))), 'replace');

  ResetCatch;
  try
    DefineDataclass('Bad',
      [FldDef('a', 'int', JsonInt(1)),
       FldReq('b', 'int')], Opts);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('non-default argument ''b'' follows default argument',
    'EDcTypeError', 'non-default after default');

  ResetCatch;
  try
    DefineDataclass('Mut',
      [FldDef('xs', 'list', JsonArray(EmptyArr))], Opts);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('mutable default <class ''list''> for field xs ' +
    'is not allowed: use default_factory',
    'EDcValueError', 'mutable default');

  Opts.Frozen := True;
  FDef := DefineDataclass('F', [FldReq('v', 'int')], Opts);
  FInst := MakeInstance(FDef, [JsonInt(1)], JsonNull);
  ResetCatch;
  try
    SetField(FInst, 'v', JsonInt(2));
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('cannot assign to field ''v''',
    'EDcFrozenError', 'frozen set');
  Check(DataclassHash(FInst) =
    DataclassHash(MakeInstance(FDef, [JsonInt(1)],
      JsonNull)), 'frozen hash equal');
  Opts := DCOptionsDefault;

  NoHashDef := DefineDataclass('NH', [FldReq('v', 'int')], Opts);
  ResetCatch;
  try
    DataclassHash(MakeInstance(NoHashDef, [JsonInt(1)],
      JsonNull));
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unhashable type: ''NH''',
    'EDcTypeError', 'unhashable');

  WCDef := DefineDataclass('WithClass',
    [FldReq('a', 'int'),
     FldClassVar('cv', 'int', JsonInt(5)),
     FldInitVar('iv', 'int', JsonInt(0))], Opts);
  WCDef.PostInit := @Hooks.PostInst;
  W := MakeInstance(WCDef, [JsonInt(1), JsonInt(10)],
    JsonNull);
  Check(GetField(W, 'a').IntValue = 11, 'post_init applied');
  Check(Hooks.SeenIv = 10, 'initvar passed');
  Check(Length(DataclassFields(WCDef)) = 1,
    'fields excludes classvar/initvar');
  Check(GetClassVar(WCDef, 'cv').IntValue = 5,
    'classvar value');
  ResetCatch;
  try
    GetField(W, 'iv');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''WithClass'' object has no attribute ''iv''',
    'EDcAttributeError', 'initvar not stored');
  ResetCatch;
  try
    GetField(W, 'zzz');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''WithClass'' object has no attribute ''zzz''',
    'EDcAttributeError', 'missing attr');

  Opts.Order := True;
  BField := FldDef('b', 'int', JsonInt(0));
  BField.Compare := False;
  ODef := DefineDataclass('O',
    [FldReq('a', 'int'), BField], Opts);
  Check(DataclassCompare(
    MakeInstance(ODef, [JsonInt(1), JsonInt(5)], JsonNull),
    MakeInstance(ODef, [JsonInt(2), JsonInt(0)],
      JsonNull)) < 0, 'order lt');
  Check(DataclassEq(
    MakeInstance(ODef, [JsonInt(1), JsonInt(5)], JsonNull),
    MakeInstance(ODef, [JsonInt(1), JsonInt(9)],
      JsonNull)), 'order eq ignores compare=False');
  Opts := DCOptionsDefault;

  BaseDef := DefineDataclass('Base', [FldReq('a', 'int')],
    Opts);
  ChildDef := DefineChildDataclass(BaseDef, 'Child',
    [FldDef('b', 'int', JsonInt(2))], Opts);
  FieldsArr := DataclassFields(ChildDef);
  Check((Length(FieldsArr) = 2) and
    (FieldsArr[0].Name = 'a') and
    (FieldsArr[1].Name = 'b'), 'child field order');
  CheckStr('Child(a=1, b=2)',
    DataclassRepr(MakeInstance(ChildDef,
      [JsonInt(1)], JsonNull)), 'child repr');

  BField := FldReq('b', 'int');
  BField.KwOnly := True;
  KODef := DefineDataclass('KO',
    [FldReq('a', 'int'), BField], Opts);
  KwObj := JsonObject(['b'], [JsonInt(2)]);
  CheckStr('KO(a=1, b=2)',
    DataclassRepr(MakeInstance(KODef, [JsonInt(1)],
      KwObj)), 'kwonly repr');
  ResetCatch;
  try
    MakeInstance(KODef, [JsonInt(1), JsonInt(2)],
      JsonNull);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('KO.__init__() takes 2 positional arguments ' +
    'but 3 were given',
    'EDcTypeError', 'kwonly positional');

  RegisterDefaultFactory('list', @Hooks.MakeList);
  PointDef.PostInit := nil;
  Check(IsDataclass(P), 'is_dataclass instance');
  Check(not IsDataclass(JsonInt(42)), 'is_dataclass int');
  ResetCatch;
  try
    AsDict(JsonInt(42));
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('asdict() should be called on dataclass instances',
    'EDcTypeError', 'asdict non-dataclass');

  ResetCatch;
  try
    MakeInstance(PointDef, [JsonInt(1), JsonInt(2),
      JsonString('x'), JsonInt(4)], JsonNull);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Point.__init__() takes 4 positional arguments ' +
    'but 5 were given',
    'EDcTypeError', 'too many positional');

  ResetCatch;
  try
    MakeInstance(PointDef, EmptyArr, JsonNull);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Point.__init__() missing 1 required positional ' +
    'argument: ''x''',
    'EDcTypeError', 'missing required');

  KwObj := JsonObject(['z'], [JsonInt(1)]);
  ResetCatch;
  try
    MakeInstance(PointDef, [JsonInt(1)], KwObj);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('Point.__init__() got an unexpected keyword ' +
    'argument ''z''',
    'EDcTypeError', 'unexpected keyword');

  Hooks.Free;
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
