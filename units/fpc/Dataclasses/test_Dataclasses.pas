program test_Dataclasses;

{ Console test runner for Dataclasses. Expected values
  from real CPython 3.12 dataclasses probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Dataclasses;

type
  THooks = class
    SeenIv: Integer;
    procedure PostInst(Inst: TJsonValue;
      const IV: array of TJsonValue);
    function MakeList: TJsonValue;
  end;

var
  PassCount, FailCount: Integer;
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
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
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

begin
  PassCount := 0;
  FailCount := 0;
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
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
