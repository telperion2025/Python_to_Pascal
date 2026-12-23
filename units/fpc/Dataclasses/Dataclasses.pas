
unit Dataclasses;

{ Dataclasses - Pascal port of Python's dataclasses module.

  Two halves.

  Over the object model of the PyObjects unit (since 2026-12-23): the
  module dataclasses of the model is the definitions of CPython 3.12
  Lib/dataclasses.py itself (dataclasses_source.inc, written by
  src/dataclasses_goldens.py: Field, InitVar, _DataclassParams, the
  sentinels and the public functions), and dataclass, field, fields,
  is_dataclass, make_dataclass and the reprs of Field, InitVar,
  _DataclassParams and the sentinels are translated here into Pascal in
  the order and with the names of dataclasses.py: _process_class with
  _get_field (ClassVar, InitVar and KW_ONLY, also as string annotations
  through _MODULE_IDENTIFIER_RE), the frozen and kw_only rules, the
  hash action table, _init_fn, _repr_fn (with _recursive_repr's
  wrapper), _cmp_fn, _hash_fn and _frozen_get_del_attr, which build the
  text of each method as _create_fn does and have the model make the
  function from it (so inspect.signature gives CPython's), the class
  docstring, __match_args__, _add_slots and
  abc.update_abstractmethods, with CPython's error messages. A module
  the model runs can use @dataclass, @dataclass(...), field(...),
  InitVar[...], KW_ONLY and make_dataclass(...).
  Adaptations: the model does not run function bodies, so instances of
  these classes are not made by their __init__ (asdict, astuple and
  replace are there but cannot be called); __set_name__ of a default is
  not called; Field.__class_getitem__ is left out; a class of Python
  code counts as having __dict__ and __weakref__ slots and a built-in
  one neither (the model has no offsets); slots make no member
  descriptors.

  The instance API, a behaviour port from 2026-12-13: dataclass types
  defined explicitly through DefineDataclass with field-info records
  built by the Fld* constructors, and instances as TJsonValue objects
  tagged with their definition name under '_dc': generated __init__
  binding (positional/keyword/kw_only), __post_init__ with InitVar
  passing, __repr__, __eq__ and order over compare fields,
  frozen-set protection, hashability rules, fields()/is_dataclass/
  asdict/astuple/replace, and inheritance field ordering. ClassVar
  values live on the definition; InitVar values are passed to
  __post_init__ and not stored (like CPython). Its gaps: slots only
  affects unknown-attribute assignment; Field metadata is a plain
  JsonObject; the _MISSING sentinel repr omits the CPython object
  address; hash values are deterministic within this unit but do not
  match CPython's hash() numbers. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, PyObjects;

type
  EDataclassError = class(Exception);
  EDcTypeError = class(EDataclassError);
  EDcValueError = class(EDataclassError);
  EDcAttributeError = class(EDataclassError);
  EDcFrozenError = class(EDataclassError);

  TFieldType = (ftField, ftClassVar, ftInitVar);

  TDataclassFieldInfo = record
    Name: string;
    TypeName: string;
    HasDefault: Boolean;
    Default: TJsonValue;
    HasFactory: Boolean;
    FactoryId: string;
    Init: Boolean;
    Repr: Boolean;
    Compare: Boolean;
    HashFlag: Integer; { -1 = None(default), 0 = False, 1 = True }
    KwOnly: Boolean;
    Metadata: TJsonValue;
    FieldType: TFieldType;
  end;

  TDataclassFieldArray = array of TDataclassFieldInfo;

  TDCOptions = record
    Frozen: Boolean;
    Eq: Boolean;
    Order: Boolean;
    UnsafeHash: Boolean;
    Slots: Boolean;
  end;

  TPostInitProc = procedure(
    Instance: TJsonValue;
    const InitVarValues: array of TJsonValue) of object;

  TDefaultFactoryFunc = function: TJsonValue of object;

  TDataclassDef = class
  private
    FName: string;
    FFields: TDataclassFieldArray;
    FOptions: TDCOptions;
    FPostInit: TPostInitProc;
  public
    constructor Create(const AName: string;
      const AFields: TDataclassFieldArray;
      const AOptions: TDCOptions);
    property Name: string read FName;
    property Fields: TDataclassFieldArray read FFields;
    property Options: TDCOptions read FOptions;
    property PostInit: TPostInitProc
      read FPostInit write FPostInit;
    function FieldByName(const AName: string;
      out Info: TDataclassFieldInfo): Boolean;
    function IsHashable: Boolean;
  end;

function DCOptionsDefault: TDCOptions;
function FldReq(const AName, AType: string): TDataclassFieldInfo;
function FldDef(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
function FldFactory(const AName, AType,
  AFactoryId: string): TDataclassFieldInfo;
function FldClassVar(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
function FldInitVar(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
function FldInitVarReq(const AName, AType: string): TDataclassFieldInfo;

function DefineDataclass(const AName: string;
  const AFields: TDataclassFieldArray;
  const AOptions: TDCOptions): TDataclassDef;
function DefineChildDataclass(Parent: TDataclassDef;
  const AName: string;
  const AFields: TDataclassFieldArray;
  const AOptions: TDCOptions): TDataclassDef;

procedure RegisterDefaultFactory(const Id: string;
  Func: TDefaultFactoryFunc);

function MakeInstance(Def: TDataclassDef;
  const PArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TJsonValue;
function IsDataclass(const V: TJsonValue): Boolean;
function DataclassDefOf(const V: TJsonValue): TDataclassDef;
function GetField(const Inst: TJsonValue;
  const AName: string): TJsonValue;
procedure SetField(Inst: TJsonValue;
  const AName: string; const V: TJsonValue);
function GetClassVar(Def: TDataclassDef;
  const AName: string): TJsonValue;
function DataclassFields(Def: TDataclassDef): TDataclassFieldArray;
function FieldRepr(const Info: TDataclassFieldInfo): string;
function DataclassRepr(const Inst: TJsonValue): string;
function DataclassEq(const A, B: TJsonValue): Boolean;
function DataclassCompare(const A, B: TJsonValue): Integer;
function DataclassHash(const Inst: TJsonValue): Int64;
function AsDict(const Inst: TJsonValue): TJsonValue;
function AsTuple(const Inst: TJsonValue): TJsonValue;
function ReplaceInstance(const Inst: TJsonValue;
  const Changes: TJsonValue): TJsonValue;
function JsonPyRepr(const V: TJsonValue): string;

{ ---- dataclasses over the object model of PyObjects ---- }

type
  { init, repr, eq, order, unsafe_hash, frozen, match_args, kw_only,
    slots, weakref_slot }
  TDcModelOptions = array[0..9] of Boolean;

{ the module dataclasses of the model }
function DataclassesModule: TPyObj;
function DcModelOptionsDefault: TDcModelOptions;
{ dataclass(Cls, ...) }
function DcDataclass(Cls: TPyObj; const Options: TDcModelOptions): TPyObj;
{ fields(ClassOrInstance) }
function DcFields(ClassOrInstance: TPyObj): TPyObjArray;
{ is_dataclass(Obj) }
function DcIsDataclass(Obj: TPyObj): Boolean;
{ make_dataclass(ClsName, FieldItems, bases=Bases, namespace=Namespace,
  module=ModuleName ('' for __main__), ...) }
function DcMakeDataclass(const ClsName: string; const FieldItems: TPyObjArray;
  const Bases: TPyObjArray; Namespace: TPyObj; const ModuleName: string;
  const Options: TDcModelOptions): TPyObj;

implementation

uses
  StringX, PyErrors, Abc, Inspect;

{$I dataclasses_source.inc}

function BoolWord(B: Boolean): string; forward;
function MinInt(A, B: Integer): Integer; forward;
function IfThenStr(C: Boolean;
  const A, B: string): string; forward;
function JoinStrings(const Parts: TStringArray;
  const Sep: string): string; forward;

var
  EmptyValArr: array of TJsonValue;
  GDefs: array of TDataclassDef;
  GFactoryIds: TStringArray;
  GFactoryFuncs: array of TDefaultFactoryFunc;

function DCOptionsDefault: TDCOptions;
begin
  Result.Frozen := False;
  Result.Eq := True;
  Result.Order := False;
  Result.UnsafeHash := False;
  Result.Slots := False;
end;

function BaseField(const AName, AType: string): TDataclassFieldInfo;
begin
  Result := Default(TDataclassFieldInfo);
  Result.Default := JsonNull;
  Result.Name := AName;
  Result.TypeName := AType;
  Result.Init := True;
  Result.Repr := True;
  Result.Compare := True;
  Result.HashFlag := -1;
  Result.Metadata := JsonObject(nil, EmptyValArr);
  Result.FieldType := ftField;
end;

function FldReq(const AName, AType: string): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
end;

function FldDef(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
  Result.HasDefault := True;
  Result.Default := ADefault;
end;

function FldFactory(const AName, AType,
  AFactoryId: string): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
  Result.HasFactory := True;
  Result.FactoryId := AFactoryId;
end;

function FldClassVar(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
  Result.FieldType := ftClassVar;
  Result.HasDefault := True;
  Result.Default := ADefault;
end;

function FldInitVar(const AName, AType: string;
  const ADefault: TJsonValue): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
  Result.FieldType := ftInitVar;
  Result.HasDefault := True;
  Result.Default := ADefault;
end;

function FldInitVarReq(const AName,
  AType: string): TDataclassFieldInfo;
begin
  Result := BaseField(AName, AType);
  Result.FieldType := ftInitVar;
end;

constructor TDataclassDef.Create(const AName: string;
  const AFields: TDataclassFieldArray;
  const AOptions: TDCOptions);
begin
  inherited Create;
  FName := AName;
  FFields := System.Copy(AFields);
  FOptions := AOptions;
  FPostInit := nil;
end;

function TDataclassDef.FieldByName(const AName: string;
  out Info: TDataclassFieldInfo): Boolean;
var
  I: Integer;
begin
  Result := False;
  Info := Default(TDataclassFieldInfo);
  for I := 0 to High(FFields) do
    if FFields[I].Name = AName then
    begin
      Info := FFields[I];
      Exit(True);
    end;
end;

function TDataclassDef.IsHashable: Boolean;
begin
  if FOptions.UnsafeHash then
    Exit(True);
  if not FOptions.Eq then
    Exit(True); { identity hash }
  Result := FOptions.Frozen;
end;

procedure RegisterDefaultFactory(const Id: string;
  Func: TDefaultFactoryFunc);
var
  I: Integer;
begin
  for I := 0 to High(GFactoryIds) do
    if GFactoryIds[I] = Id then
    begin
      GFactoryFuncs[I] := Func;
      Exit;
    end;
  SetLength(GFactoryIds, Length(GFactoryIds) + 1);
  SetLength(GFactoryFuncs, Length(GFactoryFuncs) + 1);
  GFactoryIds[High(GFactoryIds)] := Id;
  GFactoryFuncs[High(GFactoryFuncs)] := Func;
end;

function LookupFactory(const Id: string;
  out Func: TDefaultFactoryFunc): Boolean;
var
  I: Integer;
begin
  Result := False;
  Func := nil;
  for I := 0 to High(GFactoryIds) do
    if GFactoryIds[I] = Id then
    begin
      Func := GFactoryFuncs[I];
      Exit(True);
    end;
end;

function MutableDefaultClassName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkArray: Result := '<class ''list''>';
    jkObject: Result := '<class ''dict''>';
  else
    Result := '';
  end;
end;

procedure ValidateFields(const AFields: TDataclassFieldArray);
var
  I: Integer;
  SeenDefault: Boolean;
  F: TDataclassFieldInfo;
begin
  SeenDefault := False;
  for I := 0 to High(AFields) do
  begin
    F := AFields[I];
    if F.HasDefault and (not F.HasFactory) and
      (F.FieldType = ftField) then
    begin
      if MutableDefaultClassName(F.Default) <> '' then
        raise EDcValueError.Create(Format(
          'mutable default %s for field %s is not allowed: use default_factory',
          [MutableDefaultClassName(F.Default), F.Name]));
    end;
    if F.FieldType <> ftField then
      Continue;
    if (not F.Init) then
      Continue;
    if F.KwOnly then
      Continue;
    if F.HasDefault or F.HasFactory then
      SeenDefault := True
    else if SeenDefault then
      raise EDcTypeError.Create(Format(
        'non-default argument ''%s'' follows default argument',
        [F.Name]));
  end;
end;

function DefineDataclass(const AName: string;
  const AFields: TDataclassFieldArray;
  const AOptions: TDCOptions): TDataclassDef;
begin
  ValidateFields(AFields);
  Result := TDataclassDef.Create(AName, AFields, AOptions);
  SetLength(GDefs, Length(GDefs) + 1);
  GDefs[High(GDefs)] := Result;
end;

function DefineChildDataclass(Parent: TDataclassDef;
  const AName: string;
  const AFields: TDataclassFieldArray;
  const AOptions: TDCOptions): TDataclassDef;
var
  Combined: TDataclassFieldArray;
  I, J: Integer;
  OverrideIdx: Integer;
begin
  Combined := nil;
  for I := 0 to High(Parent.Fields) do
  begin
    OverrideIdx := -1;
    for J := 0 to High(AFields) do
      if AFields[J].Name = Parent.Fields[I].Name then
        OverrideIdx := J;
    SetLength(Combined, Length(Combined) + 1);
    if OverrideIdx >= 0 then
      Combined[High(Combined)] := AFields[OverrideIdx]
    else
      Combined[High(Combined)] := Parent.Fields[I];
  end;
  for J := 0 to High(AFields) do
  begin
    OverrideIdx := -1;
    for I := 0 to High(Parent.Fields) do
      if Parent.Fields[I].Name = AFields[J].Name then
        OverrideIdx := I;
    if OverrideIdx < 0 then
    begin
      SetLength(Combined, Length(Combined) + 1);
      Combined[High(Combined)] := AFields[J];
    end;
  end;
  ValidateFields(Combined);
  Result := TDataclassDef.Create(AName, Combined, AOptions);
  SetLength(GDefs, Length(GDefs) + 1);
  GDefs[High(GDefs)] := Result;
end;

function FindDef(const AName: string): TDataclassDef;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(GDefs) do
    if GDefs[I].Name = AName then
      Exit(GDefs[I]);
end;

function KwHas(const KwArgs: TJsonValue;
  const AName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if KwArgs.Kind <> jkObject then
    Exit;
  for I := 0 to High(KwArgs.Keys) do
    if KwArgs.Keys[I] = AName then
      Exit(True);
end;

function KwGet(const KwArgs: TJsonValue;
  const AName: string): TJsonValue;
begin
  Result := JsonGet(KwArgs, AName);
end;

procedure ObjSetField(var Obj: TJsonValue;
  const AName: string; const V: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = AName then
    begin
      Obj.Values[I] := V;
      Exit;
    end;
  SetLength(Obj.Keys, Length(Obj.Keys) + 1);
  SetLength(Obj.Values, Length(Obj.Values) + 1);
  Obj.Keys[High(Obj.Keys)] := AName;
  Obj.Values[High(Obj.Values)] := V;
end;

function ObjHasField(const Obj: TJsonValue;
  const AName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Obj.Kind <> jkObject then
    Exit;
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = AName then
      Exit(True);
end;

function FactoryValue(const Id: string): TJsonValue;
var
  Func: TDefaultFactoryFunc;
begin
  if LookupFactory(Id, Func) then
    Exit(Func());
  raise EDataclassError.Create(
    'unknown default factory: ' + Id);
end;

function MakeInstance(Def: TDataclassDef;
  const PArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TJsonValue;
var
  Inst: TJsonValue;
  I, PosIdx, UsedPos: Integer;
  F: TDataclassFieldInfo;
  InitVarVals: TJsonValueArray;
  F2: TDataclassFieldInfo;
  InitCount: Integer;
  Supplied: TJsonValueArray;
  HasSupplied: array of Boolean;
  Missing: string;

  function FieldValue(
    const AF: TDataclassFieldInfo): TJsonValue;
  begin
    if AF.HasFactory then
      Exit(FactoryValue(AF.FactoryId));
    if AF.HasDefault then
      Exit(AF.Default);
    raise EDataclassError.Create(
      'internal: no value for field ' + AF.Name);
  end;

begin
  Inst := JsonObject(nil, EmptyValArr);
  ObjSetField(Inst, '_dc', JsonString(Def.Name));
  SetLength(Supplied, Length(Def.Fields));
  SetLength(HasSupplied, Length(Def.Fields));
  for I := 0 to High(Def.Fields) do
  begin
    Supplied[I] := JsonNull;
    HasSupplied[I] := False;
  end;
  { positional binding: init fields in order, kw_only skipped }
  PosIdx := 0;
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if (F.FieldType = ftClassVar) or (not F.Init) then
      Continue;
    if F.KwOnly then
      Continue;
    if PosIdx <= High(PArgs) then
    begin
      Supplied[I] := PArgs[PosIdx];
      HasSupplied[I] := True;
      Inc(PosIdx);
    end;
  end;
  UsedPos := PosIdx;
  { keyword binding }
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if (F.FieldType = ftClassVar) or (not F.Init) then
      Continue;
    if KwHas(KwArgs, F.Name) then
    begin
      if HasSupplied[I] then
        raise EDcTypeError.Create(Format(
          '%s.__init__() got multiple values for argument ''%s''',
          [Def.Name, F.Name]));
      Supplied[I] := KwGet(KwArgs, F.Name);
      HasSupplied[I] := True;
    end;
  end;
  { unknown keywords }
  if KwArgs.Kind = jkObject then
    for I := 0 to High(KwArgs.Keys) do
    begin
      if (not Def.FieldByName(KwArgs.Keys[I], F2)) or
        (not F2.Init) or (F2.FieldType = ftClassVar) then
        raise EDcTypeError.Create(Format(
          '%s.__init__() got an unexpected keyword argument ''%s''',
          [Def.Name, KwArgs.Keys[I]]));
    end;
  { too many positional }
  if UsedPos < Length(PArgs) then
  begin
    InitCount := 0;
    for I := 0 to High(Def.Fields) do
      if (Def.Fields[I].FieldType <> ftClassVar) and
        Def.Fields[I].Init and
        (not Def.Fields[I].KwOnly) then
        Inc(InitCount);
    raise EDcTypeError.Create(Format(
      '%s.__init__() takes %d positional arguments but %d were given',
      [Def.Name, InitCount + 1, Length(PArgs) + 1]));
  end;
  { fill values }
  InitVarVals := nil;
  Missing := '';
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if F.FieldType = ftInitVar then
    begin
      if HasSupplied[I] then
        SetLength(InitVarVals, Length(InitVarVals) + 1);
      if HasSupplied[I] then
        InitVarVals[High(InitVarVals)] := Supplied[I]
      else if F.HasDefault or F.HasFactory then
      begin
        SetLength(InitVarVals, Length(InitVarVals) + 1);
        InitVarVals[High(InitVarVals)] := FieldValue(F);
      end
      else
      begin
        if Missing = '' then
          Missing := F.Name;
        SetLength(InitVarVals, Length(InitVarVals) + 1);
        InitVarVals[High(InitVarVals)] := JsonNull;
      end;
      Continue;
    end;
    if F.FieldType = ftClassVar then
      Continue;
    if HasSupplied[I] then
      ObjSetField(Inst, F.Name, Supplied[I])
    else if F.Init then
    begin
      if F.HasDefault or F.HasFactory then
        ObjSetField(Inst, F.Name, FieldValue(F))
      else if Missing = '' then
        Missing := F.Name;
    end
    else
    begin
      if F.HasDefault or F.HasFactory then
        ObjSetField(Inst, F.Name, FieldValue(F));
    end;
  end;
  if Missing <> '' then
    raise EDcTypeError.Create(Format(
      '%s.__init__() missing 1 required positional argument: ''%s''',
      [Def.Name, Missing]));
  if TMethod(Def.PostInit).Code <> nil then
    Def.PostInit(Inst, InitVarVals);
  Result := Inst;
end;

function IsDataclass(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkObject) and
    ObjHasField(V, '_dc');
end;

function DataclassDefOf(const V: TJsonValue): TDataclassDef;
begin
  Result := nil;
  if IsDataclass(V) then
    Result := FindDef(JsonGet(V, '_dc').StringValue);
end;

function GetField(const Inst: TJsonValue;
  const AName: string): TJsonValue;
var
  Def: TDataclassDef;
  F: TDataclassFieldInfo;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'getattr on non-dataclass instance');
  Def := DataclassDefOf(Inst);
  if ObjHasField(Inst, AName) then
    Exit(JsonGet(Inst, AName));
  if Def.FieldByName(AName, F) and
    (F.FieldType = ftInitVar) then
    raise EDcAttributeError.Create(Format(
      '''%s'' object has no attribute ''%s''',
      [Def.Name, AName]));
  raise EDcAttributeError.Create(Format(
    '''%s'' object has no attribute ''%s''',
    [Def.Name, AName]));
end;

procedure SetField(Inst: TJsonValue;
  const AName: string; const V: TJsonValue);
var
  Def: TDataclassDef;
  F: TDataclassFieldInfo;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'setattr on non-dataclass instance');
  Def := DataclassDefOf(Inst);
  if Def.Options.Frozen then
    raise EDcFrozenError.Create(Format(
      'cannot assign to field ''%s''', [AName]));
  if Def.Options.Slots and
    (not Def.FieldByName(AName, F)) and
    (not ObjHasField(Inst, AName)) then
    raise EDcAttributeError.Create(Format(
      '''%s'' object has no attribute ''%s''',
      [Def.Name, AName]));
  ObjSetField(Inst, AName, V);
end;

function GetClassVar(Def: TDataclassDef;
  const AName: string): TJsonValue;
var
  F: TDataclassFieldInfo;
begin
  if Def.FieldByName(AName, F) and
    (F.FieldType = ftClassVar) then
    Exit(F.Default);
  raise EDcAttributeError.Create(Format(
    'type object ''%s'' has no attribute ''%s''',
    [Def.Name, AName]));
end;

function DataclassFields(Def: TDataclassDef): TDataclassFieldArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Def.Fields) do
    if Def.Fields[I].FieldType = ftField then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Def.Fields[I];
    end;
end;

function TypeReprOf(const TypeName: string): string;
begin
  case TypeName of
    'int': Result := '<class ''int''>';
    'str': Result := '<class ''str''>';
    'float': Result := '<class ''float''>';
    'bool': Result := '<class ''bool''>';
    'list': Result := '<class ''list''>';
    'dict': Result := '<class ''dict''>';
    '': Result := 'None';
  else
    Result := TypeName;
  end;
end;

function MissingRepr: string;
begin
  Result := '<dataclasses._MISSING_TYPE object>';
end;

function FieldRepr(const Info: TDataclassFieldInfo): string;
var
  FT: string;
begin
  case Info.FieldType of
    ftField: FT := '_FIELD';
    ftClassVar: FT := '_CLASSVAR';
  else
    FT := '_INITVAR';
  end;
  Result := Format(
    'Field(name=%s,type=%s,default=%s,default_factory=%s,' +
    'init=%s,repr=%s,hash=%s,compare=%s,metadata=mappingproxy({}),' +
    'kw_only=%s,_field_type=%s)',
    [JsonPyRepr(JsonString(Info.Name)),
    TypeReprOf(Info.TypeName),
    IfThenStr(Info.HasDefault,
      JsonPyRepr(Info.Default), MissingRepr),
    IfThenStr(Info.HasFactory,
      '<factory '' + Info.FactoryId + ''>', MissingRepr),
    BoolWord(Info.Init), BoolWord(Info.Repr),
    IfThenStr(Info.HashFlag = 0, 'False',
      IfThenStr(Info.HashFlag > 0, 'True', 'None')),
    BoolWord(Info.Compare),
    BoolWord(Info.KwOnly), FT]);
end;

function BoolWord(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function IfThenStr(C: Boolean;
  const A, B: string): string;
begin
  if C then
    Result := A
  else
    Result := B;
end;

function JsonPyRepr(const V: TJsonValue): string;
var
  I: Integer;
  Parts: TStringArray;
begin
  case V.Kind of
    jkNull: Result := 'None';
    jkBool: Result := BoolWord(V.BoolValue);
    jkNumber:
      if V.IsInt then
        Result := IntToStr(V.IntValue)
      else
        Result := PythonFloatRepr(V.NumberValue);
    jkString: Result := PythonReprStr(V.StringValue);
    jkArray:
    begin
      Parts := nil;
      for I := 0 to High(V.Items) do
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := JsonPyRepr(V.Items[I]);
      end;
      Result := '[' + JoinStrings(Parts, ', ') + ']';
    end;
    jkObject:
    begin
      Parts := nil;
      for I := 0 to High(V.Keys) do
        if V.Keys[I] <> '_dc' then
        begin
          SetLength(Parts, Length(Parts) + 1);
          Parts[High(Parts)] :=
            PythonReprStr(V.Keys[I]) + ': ' +
            JsonPyRepr(V.Values[I]);
        end;
      Result := '{' + JoinStrings(Parts, ', ') + '}';
    end;
  end;
end;

function JoinStrings(const Parts: TStringArray;
  const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

function DataclassRepr(const Inst: TJsonValue): string;
var
  Def: TDataclassDef;
  I: Integer;
  F: TDataclassFieldInfo;
  Parts: TStringArray;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'repr requires a dataclass instance');
  Def := DataclassDefOf(Inst);
  Parts := nil;
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if (F.FieldType <> ftField) or (not F.Repr) then
      Continue;
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := F.Name + '=' +
      JsonPyRepr(GetField(Inst, F.Name));
  end;
  Result := Def.Name + '(' + JoinStrings(Parts, ', ') + ')';
end;

function JsonValuesEqual(const A, B: TJsonValue): Boolean;
var
  I: Integer;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    jkNull: Exit(True);
    jkBool: Exit(A.BoolValue = B.BoolValue);
    jkNumber:
      if A.IsInt and B.IsInt then
        Exit(A.IntValue = B.IntValue)
      else
        Exit(A.NumberValue = B.NumberValue);
    jkString: Exit(A.StringValue = B.StringValue);
    jkArray:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit(False);
      for I := 0 to High(A.Items) do
        if not JsonValuesEqual(A.Items[I], B.Items[I]) then
          Exit(False);
      Exit(True);
    end;
    jkObject:
    begin
      if not DataclassEq(A, B) and IsDataclass(A) then
        Exit(False);
      if Length(A.Keys) <> Length(B.Keys) then
        Exit(False);
      for I := 0 to High(A.Keys) do
      begin
        if A.Keys[I] <> B.Keys[I] then
          Exit(False);
        if not JsonValuesEqual(A.Values[I], B.Values[I]) then
          Exit(False);
      end;
      Exit(True);
    end;
  end;
  Result := False;
end;

function DataclassEq(const A, B: TJsonValue): Boolean;
var
  DefA, DefB: TDataclassDef;
  I: Integer;
  F: TDataclassFieldInfo;
begin
  if (not IsDataclass(A)) or (not IsDataclass(B)) then
    Exit(False);
  DefA := DataclassDefOf(A);
  DefB := DataclassDefOf(B);
  if DefA <> DefB then
    Exit(False);
  if not DefA.Options.Eq then
    Exit(Pointer(A.Keys) = Pointer(B.Keys));
  for I := 0 to High(DefA.Fields) do
  begin
    F := DefA.Fields[I];
    if (F.FieldType <> ftField) or (not F.Compare) then
      Continue;
    if not JsonValuesEqual(GetField(A, F.Name),
      GetField(B, F.Name)) then
      Exit(False);
  end;
  Result := True;
end;

function JsonCompare(const A, B: TJsonValue): Integer;
var
  I: Integer;
begin
  if A.Kind <> B.Kind then
  begin
    if Ord(A.Kind) < Ord(B.Kind) then
      Exit(-1);
    Exit(1);
  end;
  case A.Kind of
    jkNull: Result := 0;
    jkBool:
      if A.BoolValue = B.BoolValue then
        Result := 0
      else if B.BoolValue then
        Result := -1
      else
        Result := 1;
    jkNumber:
      if A.NumberValue < B.NumberValue then
        Result := -1
      else if A.NumberValue > B.NumberValue then
        Result := 1
      else
        Result := 0;
    jkString:
      if A.StringValue < B.StringValue then
        Result := -1
      else if A.StringValue > B.StringValue then
        Result := 1
      else
        Result := 0;
    jkArray:
    begin
      for I := 0 to MinInt(Length(A.Items), Length(B.Items)) - 1 do
      begin
        Result := JsonCompare(A.Items[I], B.Items[I]);
        if Result <> 0 then
          Exit;
      end;
      if Length(A.Items) < Length(B.Items) then
        Result := -1
      else if Length(A.Items) > Length(B.Items) then
        Result := 1
      else
        Result := 0;
    end;
  else
    Result := 0;
  end;
end;

function MinInt(A, B: Integer): Integer;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

function DataclassCompare(const A, B: TJsonValue): Integer;
var
  DefA, DefB: TDataclassDef;
  I: Integer;
  F: TDataclassFieldInfo;
  C: Integer;
begin
  if (not IsDataclass(A)) or (not IsDataclass(B)) then
    raise EDcTypeError.Create(
      'compare requires dataclass instances');
  DefA := DataclassDefOf(A);
  DefB := DataclassDefOf(B);
  if DefA <> DefB then
    raise EDcTypeError.Create(Format(
      '''<'' not supported between instances of ''%s'' and ''%s''',
      [DefA.Name, DefB.Name]));
  if not DefA.Options.Order then
    raise EDcTypeError.Create(Format(
      '''<'' not supported between instances of ''%s'' and ''%s''',
      [DefA.Name, DefB.Name]));
  for I := 0 to High(DefA.Fields) do
  begin
    F := DefA.Fields[I];
    if (F.FieldType <> ftField) or (not F.Compare) then
      Continue;
    C := JsonCompare(GetField(A, F.Name),
      GetField(B, F.Name));
    if C <> 0 then
      Exit(C);
  end;
  Result := 0;
end;

function DataclassHash(const Inst: TJsonValue): Int64;
var
  Def: TDataclassDef;
  I: Integer;
  F: TDataclassFieldInfo;
  S: string;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create('unhashable type');
  Def := DataclassDefOf(Inst);
  if not Def.IsHashable then
    raise EDcTypeError.Create(Format(
      'unhashable type: ''%s''', [Def.Name]));
  if not Def.Options.Eq then
  begin
    { identity hash: stable per storage }
    Result := Int64(PtrUInt(Pointer(Inst.Keys))) and $7FFFFFFF;
    if Result = 0 then
      Result := 1;
    Exit;
  end;
  S := '';
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if (F.FieldType <> ftField) or (not F.Compare) then
      Continue;
    S := S + JsonPyRepr(GetField(Inst, F.Name)) + #1;
  end;
  { FNV-1a style deterministic hash (32-bit, masked so
    overflow checks under -Co never trip) }
  Result := 2166136261;
  for I := 1 to Length(S) do
  begin
    Result := ((Result xor Int64(Byte(S[I]))) *
      16777619) and $FFFFFFFF;
  end;
end;

function DeepAsDict(const V: TJsonValue): TJsonValue;
var
  Def: TDataclassDef;
  I: Integer;
  OutObj: TJsonValue;
  Items: array of TJsonValue;
begin
  if IsDataclass(V) then
  begin
    OutObj := JsonObject(nil, EmptyValArr);
    Def := DataclassDefOf(V);
    for I := 0 to High(Def.Fields) do
      if Def.Fields[I].FieldType = ftField then
        ObjSetField(OutObj, Def.Fields[I].Name,
          DeepAsDict(GetField(V, Def.Fields[I].Name)));
    Exit(OutObj);
  end;
  if V.Kind = jkArray then
  begin
    Items := nil;
    SetLength(Items, Length(V.Items));
    for I := 0 to High(V.Items) do
      Items[I] := DeepAsDict(V.Items[I]);
    Exit(JsonArray(Items));
  end;
  if V.Kind = jkObject then
  begin
    OutObj := JsonObject(nil, EmptyValArr);
    for I := 0 to High(V.Keys) do
      if V.Keys[I] <> '_dc' then
        ObjSetField(OutObj, V.Keys[I],
          DeepAsDict(V.Values[I]));
    Exit(OutObj);
  end;
  Result := V;
end;

function AsDict(const Inst: TJsonValue): TJsonValue;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'asdict() should be called on dataclass instances');
  Result := DeepAsDict(Inst);
end;

function AsTuple(const Inst: TJsonValue): TJsonValue;
var
  Def: TDataclassDef;
  I: Integer;
  Items: array of TJsonValue;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'astuple() should be called on dataclass instances');
  Def := DataclassDefOf(Inst);
  Items := nil;
  for I := 0 to High(Def.Fields) do
    if Def.Fields[I].FieldType = ftField then
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := DeepAsDict(
        GetField(Inst, Def.Fields[I].Name));
    end;
  Result := JsonArray(Items);
end;

function ReplaceInstance(const Inst: TJsonValue;
  const Changes: TJsonValue): TJsonValue;
var
  Def: TDataclassDef;
  I: Integer;
  F: TDataclassFieldInfo;
  PArgs: array of TJsonValue;
  KwObj: TJsonValue;
  PosCount: Integer;
  CF: TDataclassFieldInfo;
begin
  if not IsDataclass(Inst) then
    raise EDcTypeError.Create(
      'replace() should be called on dataclass instances');
  Def := DataclassDefOf(Inst);
  KwObj := JsonObject(nil, EmptyValArr);
  PArgs := nil;
  PosCount := 0;
  for I := 0 to High(Def.Fields) do
  begin
    F := Def.Fields[I];
    if (F.FieldType = ftClassVar) or (not F.Init) then
      Continue;
    if KwHas(Changes, F.Name) then
    begin
      if F.KwOnly then
        ObjSetField(KwObj, F.Name, KwGet(Changes, F.Name))
      else
      begin
        SetLength(PArgs, PosCount + 1);
        PArgs[PosCount] := KwGet(Changes, F.Name);
        Inc(PosCount);
      end;
    end
    else if F.FieldType = ftField then
    begin
      if F.KwOnly then
        ObjSetField(KwObj, F.Name, GetField(Inst, F.Name))
      else
      begin
        SetLength(PArgs, PosCount + 1);
        PArgs[PosCount] := GetField(Inst, F.Name);
        Inc(PosCount);
      end;
    end;
  end;
  { unknown change keys }
  if Changes.Kind = jkObject then
    for I := 0 to High(Changes.Keys) do
    begin
      if (not Def.FieldByName(Changes.Keys[I], CF)) or
        (not CF.Init) or (CF.FieldType = ftClassVar) then
        raise EDcTypeError.Create(Format(
          'got an unexpected keyword argument ''%s''',
          [Changes.Keys[I]]));
    end;
  Result := MakeInstance(Def, PArgs, KwObj);
end;

{ ==== dataclasses over the object model ==== }

{ The module of the model is the definitions of Lib/dataclasses.py
  (dataclasses_source.inc); what follows are the functions of it the
  model calls, translated into Pascal in the order and with the names of
  dataclasses.py. }

var
  DcMod: TPyObj = nil;
  DcGeneration: Integer = -1;
  { the objects of the module }
  MISSING, KW_ONLY, HAS_DEFAULT_FACTORY, EMPTY_METADATA: TPyObj;
  FIELD_PLAIN, FIELD_CLASSVAR, FIELD_INITVAR: TPyObj;
  FieldCls, InitVarCls, ParamsCls, FrozenInstanceErrorCls: TPyObj;

const
  FIELDS_ = '__dataclass_fields__';
  PARAMS_ = '__dataclass_params__';
  POST_INIT_NAME = '__post_init__';
  NL = #10;

function DataclassesModule: TPyObj;
begin
  Result := PyModule('dataclasses');
end;

procedure EnsureModule;
begin
  if (DcMod = nil) or (DcGeneration <> PyObjectsGeneration) then
    DataclassesModule;
end;

function DcTypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function DcBool(B: Boolean): TPyObj;
begin
  Result := PyData(JsonBool(B));
end;

{ bool(O) for the objects the model has }
function DcTruth(O: TPyObj): Boolean;
begin
  if (O = nil) or IsNone(O) then
    Exit(False);
  if O.Kind = okData then
    case O.Value.Kind of
      jkBool: Exit(O.Value.BoolValue);
      jkNull: Exit(False);
      jkNumber: Exit(O.Value.NumberValue <> 0);
      jkString: Exit(O.Value.StringValue <> '');
      jkArray: Exit(Length(O.Value.Items) > 0);
      jkObject: Exit(Length(O.Value.Keys) > 0);
    end;
  if O.Kind = okTuple then
    Exit(Length(O.Items) > 0);
  if O.Kind in [okDict, okMappingProxy] then
    Exit(Length(O.Dict.Names) > 0);
  Result := True;
end;

function DcStr(O: TPyObj): string;
begin
  Result := O.Value.StringValue;
end;

{ the elements of a tuple or list: of the model, or of the value model }
function DcItems(O: TPyObj): TPyObjArray;
var
  I: Integer;
begin
  Result := nil;
  if O.Kind = okTuple then
    Exit(Copy(O.Items));
  if (O.Kind = okData) and (O.Value.Kind = jkArray) then
  begin
    for I := 0 to High(O.Value.Items) do
      AddObj(Result, PyData(O.Value.Items[I]));
    Exit;
  end;
  raise DcTypeErr(Format('''%s'' object is not iterable', [O.TypeName]));
end;

function IsInstanceOf(O, Cls: TPyObj): Boolean;
begin
  Result := (O <> nil) and InObjs(ComputeMro(PyTypeOf(O)), Cls);
end;

function GetA(O: TPyObj; const Name: string): TPyObj;
begin
  Result := PyGetAttr(O, Name);
end;

procedure SetA(O: TPyObj; const Name: string; V: TPyObj);
begin
  NsSet(O.Dict, Name, V);
end;

{ a function written in Pascal in place of the Python one of Owner }
procedure SetNative(Owner: TPyObj; const Name: string; Func: TPyNativeFunc;
  AsClassMethod: Boolean = False);
var
  F, CM: TPyObj;
begin
  if not NsFind(Owner.Dict, Name, F) then
    raise EPyObjectsError.CreateFmt('no %s in %s', [Name, Owner.Name]);
  if F.Kind in [okClassMethod, okStaticMethod] then
    F := F.Func;
  F.Native := Func;
  if AsClassMethod then
  begin
    CM := NewObj(okClassMethod);
    CM.Func := F;
    NsSet(Owner.Dict, Name, CM);
  end;
end;

function Kw(const Kwargs: TPyNamespace; const Name: string;
  Default: TPyObj): TPyObj;
begin
  if not NsFind(Kwargs, Name, Result) then
    Result := Default;
end;

function InOpen(const A: array of string; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

procedure CheckKwargs(const Fn: string; const Kwargs: TPyNamespace;
  const Allowed: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Kwargs.Names) do
    if not InOpen(Allowed, Kwargs.Names[I]) then
      raise DcTypeErr(Format('%s() got an unexpected keyword argument %s',
        [Fn, PythonReprStr(Kwargs.Names[I])]));
end;

{ the str-keyed items of a dict of the model, or of a dict of the value
  model }
function DictItemsOf(O: TPyObj): TPyNamespace;
var
  Keys, Values: TJsonValue;
  I: Integer;
begin
  Result := Default(TPyNamespace);
  if O.Kind in [okDict, okMappingProxy] then
    Exit(O.Dict);
  if (O.Kind = okData) and (O.Value.Kind = jkObject) and
    (JGet(O.Value, '_lit').Kind = jkString) and
    (JGet(O.Value, '_lit').StringValue = 'dict') then
  begin
    Keys := JGet(O.Value, 'keys');
    Values := JGet(O.Value, 'values');
    for I := 0 to High(Keys.Items) do
    begin
      if Keys.Items[I].Kind <> jkString then
        raise EPyObjectsError.Create('the model has str keys only');
      NsSet(Result, Keys.Items[I].StringValue, PyData(Values.Items[I]));
    end;
    Exit;
  end;
  raise DcTypeErr(Format('''%s'' object is not a mapping', [O.TypeName]));
end;

procedure CheckPositional(const Fn: string; const Args: TPyObjArray;
  N: Integer);
begin
  if Length(Args) > N then
    raise DcTypeErr(Format('%s() takes %d positional argument%s but %d %s ' +
      'given', [Fn, N, IfThenStr(N = 1, '', 's'), Length(Args),
      IfThenStr(Length(Args) = 1, 'was', 'were')]));
end;

{ functools.wraps(user_function) of _recursive_repr: the wrapper }
function RecursiveRepr(UserFunction: TPyObj): TPyObj;
begin
  Result := PyExecDef('def wrapper(self):' + NL + '    pass' + NL, DcMod,
    nil, '_recursive_repr.<locals>.');
  PyUpdateWrapper(Result, UserFunction);
  Result.Native := UserFunction.Native;
end;

{ ---- the reprs ---- }

function FieldRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  S: TPyObj;

  function R(const Name: string): string;
  begin
    Result := PyRepr(GetA(S, Name));
  end;

  function FieldTypeStr: string;
  var
    T: TPyObj;
  begin
    T := GetA(S, '_field_type');
    if IsNone(T) then
      Result := 'None'
    else
      Result := PyRepr(T);
  end;

begin
  S := Args[0];
  Result := PyStr('Field(' + 'name=' + R('name') + ',' + 'type=' + R('type') +
    ',' + 'default=' + R('default') + ',' + 'default_factory=' +
    R('default_factory') + ',' + 'init=' + R('init') + ',' + 'repr=' +
    R('repr') + ',' + 'hash=' + R('hash') + ',' + 'compare=' + R('compare') +
    ',' + 'metadata=' + R('metadata') + ',' + 'kw_only=' + R('kw_only') +
    ',' + '_field_type=' + FieldTypeStr + ')');
end;

function ParamsRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  S: TPyObj;

  function R(const Name: string): string;
  begin
    Result := PyRepr(GetA(S, Name));
  end;

begin
  S := Args[0];
  Result := PyStr('_DataclassParams(' + 'init=' + R('init') + ',' + 'repr=' +
    R('repr') + ',' + 'eq=' + R('eq') + ',' + 'order=' + R('order') + ',' +
    'unsafe_hash=' + R('unsafe_hash') + ',' + 'frozen=' + R('frozen') + ',' +
    'match_args=' + R('match_args') + ',' + 'kw_only=' + R('kw_only') + ',' +
    'slots=' + R('slots') + ',' + 'weakref_slot=' + R('weakref_slot') + ')');
end;

function InitVarRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  T: TPyObj;
  TypeName: string;
begin
  T := GetA(Args[0], 'type');
  if T.Kind = okClass then
    TypeName := T.Name
  else
    { typing objects, e.g. List[int] }
    TypeName := PyRepr(T);
  Result := PyStr('dataclasses.InitVar[' + TypeName + ']');
end;

function InitVarClassGetItem_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  { InitVar(type) }
  Result := PyNewInstance(InitVarCls);
  SetA(Result, 'type', Args[1]);
end;

function FieldBaseRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := GetA(Args[0], 'name');
end;

function FactoryRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyStr('<factory>');
end;

{ ---- field() ---- }

function MakeField(Default, DefaultFactory, Init, Repr, Hash, Compare,
  Metadata, KwOnly: TPyObj): TPyObj;
var
  M: TPyObj;
  I: Integer;
begin
  Result := PyNewInstance(FieldCls);
  SetA(Result, 'name', PyNone);
  SetA(Result, 'type', PyNone);
  SetA(Result, 'default', Default);
  SetA(Result, 'default_factory', DefaultFactory);
  SetA(Result, 'init', Init);
  SetA(Result, 'repr', Repr);
  SetA(Result, 'hash', Hash);
  SetA(Result, 'compare', Compare);
  if IsNone(Metadata) then
    SetA(Result, 'metadata', EMPTY_METADATA)
  else
  begin
    { types.MappingProxyType(metadata) }
    M := NewObj(okMappingProxy);
    M.Dict := DictItemsOf(Metadata);
    SetA(Result, 'metadata', M);
  end;
  SetA(Result, 'kw_only', KwOnly);
  SetA(Result, '_field_type', PyNone);
end;

function NativeField(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
var
  Default, DefaultFactory: TPyObj;
begin
  CheckPositional('field', Args, 0);
  CheckKwargs('field', Kwargs, ['default', 'default_factory', 'init', 'repr',
    'hash', 'compare', 'metadata', 'kw_only']);
  Default := Kw(Kwargs, 'default', MISSING);
  DefaultFactory := Kw(Kwargs, 'default_factory', MISSING);
  if (Default <> MISSING) and (DefaultFactory <> MISSING) then
    raise EPyValueError.Create('cannot specify both default and ' +
      'default_factory');
  Result := MakeField(Default, DefaultFactory, Kw(Kwargs, 'init',
    DcBool(True)), Kw(Kwargs, 'repr', DcBool(True)), Kw(Kwargs, 'hash',
    PyNone), Kw(Kwargs, 'compare', DcBool(True)), Kw(Kwargs, 'metadata',
    PyNone), Kw(Kwargs, 'kw_only', MISSING));
end;

function F_(F: TPyObj; const Name: string): TPyObj;
begin
  Result := GetA(F, Name);
end;

function FName(F: TPyObj): string;
begin
  Result := DcStr(GetA(F, 'name'));
end;

function FBool(F: TPyObj; const Name: string): Boolean;
begin
  Result := DcTruth(GetA(F, Name));
end;

{ ---- the text of the generated functions ---- }

type
  TFieldList = TPyObjArray;

procedure FieldsInInitOrder(const Fields: TFieldList;
  out Std, KwOnly: TFieldList);
var
  I: Integer;
begin
  Std := nil;
  KwOnly := nil;
  for I := 0 to High(Fields) do
    if FBool(Fields[I], 'init') then
      if FBool(Fields[I], 'kw_only') then
        AddObj(KwOnly, Fields[I])
      else
        AddObj(Std, Fields[I]);
end;

function TupleStr(const ObjName: string; const Fields: TFieldList): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  { Special case for the 0-tuple. }
  if Length(Fields) = 0 then
    Exit('()');
  Parts := nil;
  for I := 0 to High(Fields) do
    AddStr(Parts, ObjName + '.' + FName(Fields[I]));
  { Note the trailing comma, needed if this turns out to be a 1-tuple. }
  Result := '(' + JoinStr(Parts, ',') + ',)';
end;

{ exec of the text of _create_fn: the function, with __qualname__
  __create_fn__.<locals>.NAME, in the module Globals; the names of
  Locals are those __create_fn__ closes over }
function CreateFn(const Name: string; const Args, Body: array of string;
  Globals: TPyObj; Locals: TPyObj; ReturnType: TPyObj = nil): TPyObj;
var
  ReturnAnnotation, Txt: string;
  I: Integer;
begin
  if Locals = nil then
    Locals := NewObj(okDict);
  ReturnAnnotation := '';
  if ReturnType <> nil then
  begin
    NsSet(Locals.Dict, '__dataclass_return_type__', ReturnType);
    ReturnAnnotation := '->__dataclass_return_type__';
  end;
  Txt := 'def ' + Name + '(';
  for I := 0 to High(Args) do
  begin
    if I > 0 then
      Txt := Txt + ',';
    Txt := Txt + Args[I];
  end;
  Txt := Txt + ')' + ReturnAnnotation + ':';
  for I := 0 to High(Body) do
    Txt := Txt + NL + '  ' + Body[I];
  Result := PyExecDef(Txt + NL, Globals, Locals, '__create_fn__.<locals>.');
  Result.CodeObj.FileName := '<string>';
  Result.CodeObj.FirstLineno := 2;
end;

function FieldAssign(Frozen: Boolean; const Name, Value,
  SelfName: string): string;
begin
  if Frozen then
    Exit('__dataclass_builtins_object__.__setattr__(' + SelfName + ',' +
      PythonReprStr(Name) + ',' + Value + ')');
  Result := SelfName + '.' + Name + '=' + Value;
end;

function FieldInit(F: TPyObj; Frozen: Boolean; Globals: TPyObj;
  const SelfName: string; Slots: Boolean): string;
var
  DefaultName, Value, N: string;
begin
  N := FName(F);
  DefaultName := '__dataclass_dflt_' + N + '__';
  if F_(F, 'default_factory') <> MISSING then
  begin
    NsSet(Globals.Dict, DefaultName, F_(F, 'default_factory'));
    if FBool(F, 'init') then
      Value := DefaultName + '() if ' + N +
        ' is __dataclass_HAS_DEFAULT_FACTORY__ else ' + N
    else
      Value := DefaultName + '()';
  end
  else if FBool(F, 'init') then
  begin
    if F_(F, 'default') <> MISSING then
      NsSet(Globals.Dict, DefaultName, F_(F, 'default'));
    Value := N;
  end
  else if Slots and (F_(F, 'default') <> MISSING) then
  begin
    NsSet(Globals.Dict, DefaultName, F_(F, 'default'));
    Value := DefaultName;
  end
  else
    Exit('');
  if F_(F, '_field_type') = FIELD_INITVAR then
    Exit('');
  Result := FieldAssign(Frozen, N, Value, SelfName);
end;

function InitParam(F: TPyObj): string;
var
  Default: string;
begin
  if (F_(F, 'default') = MISSING) and (F_(F, 'default_factory') = MISSING)
  then
    Default := ''
  else if F_(F, 'default') <> MISSING then
    Default := '=__dataclass_dflt_' + FName(F) + '__'
  else
    Default := '=__dataclass_HAS_DEFAULT_FACTORY__';
  Result := FName(F) + ':__dataclass_type_' + FName(F) + '__' + Default;
end;

function InitFn(const Fields, StdFields, KwOnlyFields: TFieldList;
  Frozen, HasPostInit: Boolean; const SelfName: string; Globals: TPyObj;
  Slots: Boolean): TPyObj;
var
  SeenDefault: Boolean;
  I: Integer;
  F, Locals: TPyObj;
  BodyLines, Params, InitVars: TStringArray;
  Line: string;
begin
  SeenDefault := False;
  for I := 0 to High(StdFields) do
  begin
    F := StdFields[I];
    if FBool(F, 'init') then
      if not ((F_(F, 'default') = MISSING) and
        (F_(F, 'default_factory') = MISSING)) then
        SeenDefault := True
      else if SeenDefault then
        raise DcTypeErr(Format('non-default argument %s follows default ' +
          'argument', [PythonReprStr(FName(F))]));
  end;
  Locals := NewObj(okDict);
  for I := 0 to High(Fields) do
    NsSet(Locals.Dict, '__dataclass_type_' + FName(Fields[I]) + '__',
      F_(Fields[I], 'type'));
  NsSet(Locals.Dict, '__dataclass_HAS_DEFAULT_FACTORY__',
    HAS_DEFAULT_FACTORY);
  NsSet(Locals.Dict, '__dataclass_builtins_object__', PyObjectClass);
  BodyLines := nil;
  for I := 0 to High(Fields) do
  begin
    Line := FieldInit(Fields[I], Frozen, Locals, SelfName, Slots);
    if Line <> '' then
      AddStr(BodyLines, Line);
  end;
  if HasPostInit then
  begin
    InitVars := nil;
    for I := 0 to High(Fields) do
      if F_(Fields[I], '_field_type') = FIELD_INITVAR then
        AddStr(InitVars, FName(Fields[I]));
    AddStr(BodyLines, SelfName + '.' + POST_INIT_NAME + '(' +
      JoinStr(InitVars, ',') + ')');
  end;
  if Length(BodyLines) = 0 then
    BodyLines := ['pass'];
  Params := [SelfName];
  for I := 0 to High(StdFields) do
    AddStr(Params, InitParam(StdFields[I]));
  if Length(KwOnlyFields) > 0 then
  begin
    AddStr(Params, '*');
    for I := 0 to High(KwOnlyFields) do
      AddStr(Params, InitParam(KwOnlyFields[I]));
  end;
  Result := CreateFn('__init__', Params, BodyLines, Globals, Locals, PyNone);
end;

function ReprFn(const Fields: TFieldList; Globals: TPyObj): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(Fields) do
    AddStr(Parts, FName(Fields[I]) + '={self.' + FName(Fields[I]) + '!r}');
  Result := CreateFn('__repr__', ['self'],
    ['return self.__class__.__qualname__ + f"(' + JoinStr(Parts, ', ') +
    ')"'], Globals, nil);
  Result := RecursiveRepr(Result);
end;

procedure FrozenGetDelAttr(Cls: TPyObj; const Fields: TFieldList;
  Globals: TPyObj; out SetFn, DelFn: TPyObj);
var
  Locals: TPyObj;
  Condition: string;
  Names: TStringArray;
  I: Integer;
begin
  Locals := NewObj(okDict);
  NsSet(Locals.Dict, 'cls', Cls);
  NsSet(Locals.Dict, 'FrozenInstanceError', FrozenInstanceErrorCls);
  Condition := 'type(self) is cls';
  if Length(Fields) > 0 then
  begin
    Names := nil;
    for I := 0 to High(Fields) do
      AddStr(Names, PythonReprStr(FName(Fields[I])));
    Condition := Condition + ' or name in {' + JoinStr(Names, ', ') + '}';
  end;
  SetFn := CreateFn('__setattr__', ['self', 'name', 'value'],
    ['if ' + Condition + ':',
    ' raise FrozenInstanceError(f"cannot assign to field {name!r}")',
    'super(cls, self).__setattr__(name, value)'], Globals, Locals);
  DelFn := CreateFn('__delattr__', ['self', 'name'],
    ['if ' + Condition + ':',
    ' raise FrozenInstanceError(f"cannot delete field {name!r}")',
    'super(cls, self).__delattr__(name)'], Globals, Locals);
end;

function CmpFn(const Name, Op, SelfTuple, OtherTuple: string;
  Globals: TPyObj): TPyObj;
begin
  Result := CreateFn(Name, ['self', 'other'],
    ['if other.__class__ is self.__class__:',
    ' return ' + SelfTuple + Op + OtherTuple, 'return NotImplemented'],
    Globals, nil);
end;

function HashFn(const Fields: TFieldList; Globals: TPyObj): TPyObj;
begin
  Result := CreateFn('__hash__', ['self'],
    ['return hash(' + TupleStr('self', Fields) + ')'], Globals, nil);
end;

{ ---- the kinds of annotations ---- }

function IsClassVar(AType: TPyObj; Typing: TPyObj): Boolean;
var
  CV: TPyObj;
begin
  CV := GetA(Typing, 'ClassVar');
  { type(a_type) is typing._GenericAlias: of the Typing unit's forms, or
    of the model's own typing }
  Result := (AType = CV) or ((AType.Kind = okTyping) and
    ((AType.TypingForm = 'generic') or (AType.Name = '_GenericAlias')) and
    (AType.Func = CV));
end;

function IsInitVar(AType: TPyObj; Dataclasses: TPyObj): Boolean;
begin
  Result := (AType = InitVarCls) or ((AType.Kind = okInstance) and
    (AType.Cls = InitVarCls));
end;

function IsKwOnly(AType: TPyObj; Dataclasses: TPyObj): Boolean;
begin
  Result := AType = KW_ONLY;
end;

type
  TIsTypePredicate = function(AType: TPyObj; AModule: TPyObj): Boolean;

{ \w of the re module over str: letters, digits and _; any non-ASCII
  character counts as a letter }
function IsWordChar(C: Char): Boolean;
begin
  Result := (C in ['a'..'z', 'A'..'Z', '0'..'9', '_']) or (Ord(C) >= 128);
end;

function IsSpaceChar(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13];
end;

{ _MODULE_IDENTIFIER_RE.match(annotation):
  ^(?:\s*(\w+)\s*\.)?\s*(\w+) }
function MatchModuleIdentifier(const S: string;
  out Group1, Group2: string): Boolean;
var
  P, Q, St: Integer;

  function Word(var I: Integer): string;
  var
    B: Integer;
  begin
    B := I;
    while (I <= Length(S)) and IsWordChar(S[I]) do
      Inc(I);
    Result := Copy(S, B, I - B);
  end;

  procedure Spaces(var I: Integer);
  begin
    while (I <= Length(S)) and IsSpaceChar(S[I]) do
      Inc(I);
  end;

begin
  Group1 := '';
  Group2 := '';
  { the optional group, tried first }
  P := 1;
  Spaces(P);
  St := P;
  Group1 := Word(P);
  Q := P;
  Spaces(Q);
  if (Group1 <> '') and (Q <= Length(S)) and (S[Q] = '.') then
  begin
    { the (\w+) after it, with backtracking of \w+ not needed: a dot
      cannot be a word character }
    P := Q + 1;
    Spaces(P);
    Group2 := Word(P);
    if Group2 <> '' then
      Exit(True);
  end;
  { without the optional group }
  Group1 := '';
  P := St;
  Group2 := Word(P);
  Result := Group2 <> '';
end;

function DcIsType(const Annotation: string; Cls, AModule, AType: TPyObj;
  Pred: TIsTypePredicate): Boolean;
var
  ModuleName, Name: string;
  Ns, Module, V: TPyObj;
begin
  Result := False;
  if not MatchModuleIdentifier(Annotation, ModuleName, Name) then
    Exit;
  Ns := nil;
  if ModuleName = '' then
    { No module name, assume the class's module did
      "from dataclasses import InitVar". }
    Ns := PyModule(Cls.ModuleName)
  else
  begin
    { Look up module_name in the class's module. }
    Module := PyModule(Cls.ModuleName);
    if (Module <> nil) and NsFind(Module.Dict, ModuleName, V) and
      (V = AModule) then
      Ns := PyModule(PyGetAttr(AType, '__module__').Value.StringValue);
  end;
  if (Ns <> nil) and NsFind(Ns.Dict, Name, V) and Pred(V, AModule) then
    Result := True;
end;

function GetField_(Cls: TPyObj; const AName: string; AType: TPyObj;
  DefaultKwOnly: Boolean): TPyObj;
var
  Default, Typing, Hash: TPyObj;
  FT: TPyObj;
begin
  { If the default value isn't derived from Field, then it's only a
    normal default value.  Convert it to a Field(). }
  Default := PyGetAttrDef(Cls, AName, MISSING);
  if IsInstanceOf(Default, FieldCls) then
    Result := Default
  else
  begin
    if Default.Kind = okMemberDescriptor then
      { This is a field in __slots__, so it has no default value. }
      Default := MISSING;
    Result := MakeField(Default, MISSING, DcBool(True), DcBool(True), PyNone,
      DcBool(True), PyNone, MISSING);
  end;
  { Only at this point do we know the name and the type.  Set them. }
  SetA(Result, 'name', PyStr(AName));
  SetA(Result, 'type', AType);
  { Assume it's a normal field until proven otherwise. }
  FT := FIELD_PLAIN;
  Typing := PyModule('typing');
  if Typing <> nil then
    if IsClassVar(AType, Typing) or (IsStrObj(AType) and DcIsType(DcStr(AType),
      Cls, Typing, GetA(Typing, 'ClassVar'), @IsClassVar)) then
      FT := FIELD_CLASSVAR;
  { If the type is InitVar, or if it's a matching string annotation,
    then it's an InitVar. }
  if FT = FIELD_PLAIN then
    if IsInitVar(AType, DcMod) or (IsStrObj(AType) and DcIsType(DcStr(AType),
      Cls, DcMod, InitVarCls, @IsInitVar)) then
      FT := FIELD_INITVAR;
  SetA(Result, '_field_type', FT);
  { Special restrictions for ClassVar and InitVar. }
  if (FT = FIELD_CLASSVAR) or (FT = FIELD_INITVAR) then
    if F_(Result, 'default_factory') <> MISSING then
      raise DcTypeErr(Format('field %s cannot have a default factory',
        [AName]));
  { kw_only validation and assignment. }
  if (FT = FIELD_PLAIN) or (FT = FIELD_INITVAR) then
  begin
    if F_(Result, 'kw_only') = MISSING then
      SetA(Result, 'kw_only', DcBool(DefaultKwOnly));
  end
  else if F_(Result, 'kw_only') <> MISSING then
    raise DcTypeErr(Format('field %s is a ClassVar but specifies kw_only',
      [AName]));
  { For real fields, disallow mutable defaults.  Use unhashable as a
    proxy indicator for mutability. }
  if (FT = FIELD_PLAIN) and MroLookup(PyTypeOf(F_(Result, 'default')),
    '__hash__', Hash) and IsNone(Hash) then
    raise EPyValueError.CreateFmt('mutable default %s for field %s is not ' +
      'allowed: use default_factory', [PyRepr(PyTypeOf(F_(Result,
      'default'))), AName]);
end;

function SetQualName(Cls, Value: TPyObj): TPyObj;
begin
  if Value.Kind = okFunction then
    Value.QualName := Cls.QualName + '.' + Value.Name;
  Result := Value;
end;

{ Never overwrites an existing attribute.  Returns True if the attribute
  already exists. }
function SetNewAttribute(Cls: TPyObj; const Name: string;
  Value: TPyObj): Boolean;
var
  V: TPyObj;
begin
  if NsFind(Cls.Dict, Name, V) then
    Exit(True);
  SetQualName(Cls, Value);
  SetA(Cls, Name, Value);
  Result := False;
end;

{ _hash_action: 0 None, 1 _hash_set_none, 2 _hash_add, 3 _hash_exception,
  by (unsafe_hash, eq, frozen, has-explicit-hash) }
const
  HASH_ACTION: array[Boolean, Boolean, Boolean, Boolean] of Integer =
    (((( 0, 0), (0, 0)), ((1, 0), (2, 0))),
     (((2, 3), (2, 3)), ((2, 3), (2, 3))));

function RealFields(const Fields: TPyNamespace): TFieldList;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Fields.Objs) do
    if F_(Fields.Objs[I], '_field_type') = FIELD_PLAIN then
      AddObj(Result, Fields.Objs[I]);
end;

function CompareFields(const Fields: TFieldList): TFieldList;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Fields) do
    if FBool(Fields[I], 'compare') then
      AddObj(Result, Fields[I]);
end;

{ _get_slots(cls) }
function GetSlots(Cls: TPyObj): TStringArray;
var
  V: TPyObj;
  Items: TPyObjArray;
  I: Integer;
begin
  Result := nil;
  if not NsFind(Cls.Dict, '__slots__', V) or IsNone(V) then
  begin
    { a class of Python code has a dict and weakref slot; a built-in
      class (the model has no offsets) has neither }
    if not Cls.Builtin then
    begin
      AddStr(Result, '__weakref__');
      AddStr(Result, '__dict__');
    end;
    Exit;
  end;
  if IsStrObj(V) then
    Exit(TStringArray.Create(DcStr(V)));
  Items := DcItems(V);
  for I := 0 to High(Items) do
    AddStr(Result, DcStr(Items[I]));
end;

function AddSlots(Cls: TPyObj; IsFrozen, WeakrefSlot: Boolean): TPyObj;
var
  ClsDict: TPyNamespace;
  FieldNames, InheritedSlots: TStringArray;
  Mro, Slots: TPyObjArray;
  Fields: TFieldList;
  I, J: Integer;
  S: TStringArray;
  V, Meta: TPyObj;
  QualName: string;
begin
  { Make sure __slots__ isn't already set. }
  if NsFind(Cls.Dict, '__slots__', V) then
    raise DcTypeErr(Cls.Name + ' already specifies __slots__');
  { Create a new dict for our new class. }
  ClsDict.Names := Copy(Cls.Dict.Names);
  ClsDict.Objs := Copy(Cls.Dict.Objs);
  Fields := RealFields(GetA(Cls, FIELDS_).Dict);
  FieldNames := nil;
  for I := 0 to High(Fields) do
    AddStr(FieldNames, FName(Fields[I]));
  { Make sure slots don't overlap with those in base classes. }
  Mro := ComputeMro(Cls);
  InheritedSlots := nil;
  for I := 1 to High(Mro) - 1 do
  begin
    S := GetSlots(Mro[I]);
    for J := 0 to High(S) do
      if not InStrs(InheritedSlots, S[J]) then
        AddStr(InheritedSlots, S[J]);
  end;
  Slots := nil;
  for I := 0 to High(FieldNames) do
    if not InStrs(InheritedSlots, FieldNames[I]) then
      AddObj(Slots, PyStr(FieldNames[I]));
  if WeakrefSlot and not InStrs(InheritedSlots, '__weakref__') then
    AddObj(Slots, PyStr('__weakref__'));
  NsSet(ClsDict, '__slots__', PyTupleOf(Slots));
  for I := 0 to High(FieldNames) do
    { Remove our attributes, if present. }
    NsDelete(ClsDict, FieldNames[I]);
  { Remove __dict__ itself. }
  NsDelete(ClsDict, '__dict__');
  { Clear existing `__weakref__` descriptor, it belongs to a previous
    type }
  NsDelete(ClsDict, '__weakref__');
  { And finally create the class. }
  QualName := Cls.QualName;
  Meta := Cls.MetaClass;
  V := PyNewClass(Cls.Name, Cls.Bases, ClsDict, Cls.ModuleName, Meta);
  V.Doc := Cls.Doc;
  V.QualName := QualName;
  if IsFrozen then
  begin
    { Need this for pickling frozen classes with slots. }
    if not NsFind(ClsDict, '__getstate__', Meta) then
      SetA(V, '__getstate__', GetA(DcMod, '_dataclass_getstate'));
    if not NsFind(ClsDict, '__setstate__', Meta) then
      SetA(V, '__setstate__', GetA(DcMod, '_dataclass_setstate'));
  end;
  Result := V;
end;

function DcProcessClass(Cls: TPyObj; Init, Repr, Eq, Order, UnsafeHash,
  Frozen, MatchArgs, KwOnly, Slots, WeakrefSlot: Boolean): TPyObj;
var
  Fields: TPyNamespace;
  Globals, Params, B, BaseFields, ClsAnnotations, AType, F, V, ClassHash,
    SetFn, DelFn: TPyObj;
  Mro: TPyObjArray;
  AnyFrozenBase, HasDataclassBases, KwOnlySeen, HasExplicitHash,
    HasPostInit: Boolean;
  ClsFields, AllInitFields, StdInitFields, KwOnlyInitFields, FieldList,
    Flds: TFieldList;
  I, J, Action: Integer;
  Name, SelfTuple, OtherTuple, SelfName, TextSig: string;
  MatchNames: TPyObjArray;
  Sig: TSignature;
const
  OPS: array[0..3, 0..1] of string = (('__lt__', '<'), ('__le__', '<='),
    ('__gt__', '>'), ('__ge__', '>='));
begin
  Fields := Default(TPyNamespace);
  Globals := PyModule(Cls.ModuleName);
  if Globals = nil then
  begin
    Globals := NewObj(okModule);
    Globals.Name := Cls.ModuleName;
  end;
  Params := PyNewInstance(ParamsCls);
  SetA(Params, 'init', DcBool(Init));
  SetA(Params, 'repr', DcBool(Repr));
  SetA(Params, 'eq', DcBool(Eq));
  SetA(Params, 'order', DcBool(Order));
  SetA(Params, 'unsafe_hash', DcBool(UnsafeHash));
  SetA(Params, 'frozen', DcBool(Frozen));
  SetA(Params, 'match_args', DcBool(MatchArgs));
  SetA(Params, 'kw_only', DcBool(KwOnly));
  SetA(Params, 'slots', DcBool(Slots));
  SetA(Params, 'weakref_slot', DcBool(WeakrefSlot));
  SetA(Cls, PARAMS_, Params);
  { Find our base classes in reverse MRO order, and exclude ourselves. }
  AnyFrozenBase := False;
  HasDataclassBases := False;
  Mro := ComputeMro(Cls);
  for I := High(Mro) downto 1 do
  begin
    B := Mro[I];
    BaseFields := PyGetAttrDef(B, FIELDS_, nil);
    if (BaseFields <> nil) and not IsNone(BaseFields) then
    begin
      HasDataclassBases := True;
      for J := 0 to High(BaseFields.Dict.Objs) do
        NsSet(Fields, FName(BaseFields.Dict.Objs[J]), BaseFields.Dict.Objs[J]);
      if DcTruth(GetA(GetA(B, PARAMS_), 'frozen')) then
        AnyFrozenBase := True;
    end;
  end;
  { Annotations defined specifically in this class (not in base
    classes): inspect.get_annotations(cls) }
  if not NsFind(Cls.Dict, '__annotations__', ClsAnnotations) then
    ClsAnnotations := NewObj(okDict);
  ClsFields := nil;
  KwOnlySeen := False;
  for I := 0 to High(ClsAnnotations.Dict.Names) do
  begin
    Name := ClsAnnotations.Dict.Names[I];
    AType := ClsAnnotations.Dict.Objs[I];
    { See if this is a marker to change the value of kw_only. }
    if IsKwOnly(AType, DcMod) or (IsStrObj(AType) and
      DcIsType(DcStr(AType), Cls, DcMod, KW_ONLY, @IsKwOnly)) then
    begin
      if KwOnlySeen then
        raise DcTypeErr(Format('%s is KW_ONLY, but KW_ONLY has already ' +
          'been specified', [PythonReprStr(Name)]));
      KwOnlySeen := True;
      KwOnly := True;
    end
    else
      AddObj(ClsFields, GetField_(Cls, Name, AType, KwOnly));
  end;
  for I := 0 to High(ClsFields) do
  begin
    F := ClsFields[I];
    NsSet(Fields, FName(F), F);
    { If the class attribute (which is the default value for this field)
      exists and is of type 'Field', replace it with the real default. }
    if IsInstanceOf(PyGetAttrDef(Cls, FName(F), nil), FieldCls) then
      if F_(F, 'default') = MISSING then
        NsDelete(Cls.Dict, FName(F))
      else
        SetA(Cls, FName(F), F_(F, 'default'));
  end;
  { Do we have any Field members that don't also have annotations? }
  for I := 0 to High(Cls.Dict.Names) do
    if IsInstanceOf(Cls.Dict.Objs[I], FieldCls) and not
      NsFind(ClsAnnotations.Dict, Cls.Dict.Names[I], V) then
      raise DcTypeErr(Format('%s is a field but has no type annotation',
        [PythonReprStr(Cls.Dict.Names[I])]));
  { Check rules that apply if we are derived from any dataclasses. }
  if HasDataclassBases then
  begin
    if AnyFrozenBase and not Frozen then
      raise DcTypeErr('cannot inherit non-frozen dataclass from a frozen ' +
        'one');
    if not AnyFrozenBase and Frozen then
      raise DcTypeErr('cannot inherit frozen dataclass from a non-frozen ' +
        'one');
  end;
  { Remember all of the fields on our class (including bases). }
  V := NewObj(okDict);
  V.Dict := Fields;
  SetA(Cls, FIELDS_, V);
  { Was this class defined with an explicit __hash__? }
  if not NsFind(Cls.Dict, '__hash__', ClassHash) then
    ClassHash := MISSING;
  HasExplicitHash := not ((ClassHash = MISSING) or (IsNone(ClassHash) and
    NsFind(Cls.Dict, '__eq__', V)));
  { If we're generating ordering methods, we must be generating the eq
    methods. }
  if Order and not Eq then
    raise EPyValueError.Create('eq must be true if order is true');
  AllInitFields := nil;
  for I := 0 to High(Fields.Objs) do
    if (F_(Fields.Objs[I], '_field_type') = FIELD_PLAIN) or
      (F_(Fields.Objs[I], '_field_type') = FIELD_INITVAR) then
      AddObj(AllInitFields, Fields.Objs[I]);
  FieldsInInitOrder(AllInitFields, StdInitFields, KwOnlyInitFields);
  if Init then
  begin
    { Does this class have a post-init function? }
    HasPostInit := PyHasAttr(Cls, POST_INIT_NAME);
    if NsFind(Fields, 'self', V) then
      SelfName := '__dataclass_self__'
    else
      SelfName := 'self';
    SetNewAttribute(Cls, '__init__', InitFn(AllInitFields, StdInitFields,
      KwOnlyInitFields, Frozen, HasPostInit, SelfName, Globals, Slots));
  end;
  { Get the fields as a list, and include only real fields. }
  FieldList := RealFields(Fields);
  if Repr then
  begin
    Flds := nil;
    for I := 0 to High(FieldList) do
      if FBool(FieldList[I], 'repr') then
        AddObj(Flds, FieldList[I]);
    SetNewAttribute(Cls, '__repr__', ReprFn(Flds, Globals));
  end;
  if Eq then
  begin
    Flds := CompareFields(FieldList);
    SelfTuple := TupleStr('self', Flds);
    OtherTuple := TupleStr('other', Flds);
    SetNewAttribute(Cls, '__eq__', CmpFn('__eq__', '==', SelfTuple,
      OtherTuple, Globals));
  end;
  if Order then
  begin
    Flds := CompareFields(FieldList);
    SelfTuple := TupleStr('self', Flds);
    OtherTuple := TupleStr('other', Flds);
    for I := 0 to 3 do
      if SetNewAttribute(Cls, OPS[I, 0], CmpFn(OPS[I, 0], OPS[I, 1],
        SelfTuple, OtherTuple, Globals)) then
        raise DcTypeErr(Format('Cannot overwrite attribute %s in class %s. ' +
          'Consider using functools.total_ordering', [OPS[I, 0], Cls.Name]));
  end;
  if Frozen then
  begin
    FrozenGetDelAttr(Cls, FieldList, Globals, SetFn, DelFn);
    if SetNewAttribute(Cls, SetFn.Name, SetFn) then
      raise DcTypeErr(Format('Cannot overwrite attribute %s in class %s',
        [SetFn.Name, Cls.Name]));
    if SetNewAttribute(Cls, DelFn.Name, DelFn) then
      raise DcTypeErr(Format('Cannot overwrite attribute %s in class %s',
        [DelFn.Name, Cls.Name]));
  end;
  { Decide if/how we're going to create a hash function. }
  Action := HASH_ACTION[UnsafeHash, Eq, Frozen, HasExplicitHash];
  case Action of
    1: SetA(Cls, '__hash__', PyNone);
    2:
      begin
        Flds := nil;
        for I := 0 to High(FieldList) do
          if (IsNone(F_(FieldList[I], 'hash')) and
            FBool(FieldList[I], 'compare')) or
            (not IsNone(F_(FieldList[I], 'hash')) and
            FBool(FieldList[I], 'hash')) then
            AddObj(Flds, FieldList[I]);
        SetA(Cls, '__hash__', SetQualName(Cls, HashFn(Flds, Globals)));
      end;
    3: raise DcTypeErr('Cannot overwrite attribute __hash__ in class ' +
      Cls.Name);
  end;
  if not DcTruth(PyGetAttr(Cls, '__doc__')) then
  begin
    { Create a class doc-string. }
    try
      Sig := Signature(Cls);
      TextSig := StringReplace(SignatureStr(Sig), ' -> None', '',
        [rfReplaceAll]);
    except
      on EPyTypeError do
        TextSig := '';
      on EPyValueError do
        TextSig := '';
    end;
    Cls.Doc := PyStr(Cls.Name + TextSig);
  end;
  if MatchArgs then
  begin
    MatchNames := nil;
    for I := 0 to High(StdInitFields) do
      AddObj(MatchNames, PyStr(FName(StdInitFields[I])));
    SetNewAttribute(Cls, '__match_args__', PyTupleOf(MatchNames));
  end;
  { It's an error to specify weakref_slot if slots is False. }
  if WeakrefSlot and not Slots then
    raise DcTypeErr('weakref_slot is True but slots is False');
  if Slots then
    Cls := AddSlots(Cls, Frozen, WeakrefSlot);
  AbcUpdateAbstractMethods(Cls);
  Result := Cls;
end;

{ ---- the functions of the module ---- }

const
  DATACLASS_OPTIONS: array[0..9] of string = ('init', 'repr', 'eq', 'order',
    'unsafe_hash', 'frozen', 'match_args', 'kw_only', 'slots',
    'weakref_slot');
  DATACLASS_DEFAULTS: array[0..9] of Boolean = (True, True, True, False,
    False, False, True, False, False, False);

function OptionsOf(const Kwargs: TPyNamespace): TDcModelOptions;
var
  I: Integer;
begin
  for I := 0 to 9 do
    Result[I] := DcTruth(Kw(Kwargs, DATACLASS_OPTIONS[I],
      DcBool(DATACLASS_DEFAULTS[I])));
end;

function Dataclass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  O: TDcModelOptions;
begin
  CheckPositional('dataclass', Args, 1);
  CheckKwargs('dataclass', Kwargs, DATACLASS_OPTIONS);
  { See if we're being called as @dataclass or @dataclass(). }
  if (Length(Args) = 0) or IsNone(Args[0]) then
  begin
    { We're called with parens: wrap, as a partial of dataclass }
    Result := NewObj(okPartial);
    Result.Func := GetA(DcMod, 'dataclass');
    Result.Keywords.Names := Copy(Kwargs.Names);
    Result.Keywords.Objs := Copy(Kwargs.Objs);
    Exit;
  end;
  O := OptionsOf(Kwargs);
  Result := DcProcessClass(Args[0], O[0], O[1], O[2], O[3], O[4], O[5], O[6],
    O[7], O[8], O[9]);
end;

function DcFields(ClassOrInstance: TPyObj): TPyObjArray;
var
  F: TPyObj;
begin
  EnsureModule;
  F := PyGetAttrDef(ClassOrInstance, FIELDS_, nil);
  if F = nil then
    raise DcTypeErr('must be called with a dataclass type or instance');
  { Exclude pseudo-fields. }
  Result := RealFields(F.Dict);
end;

function NativeFields(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckKwargs('fields', Kwargs, []);
  if Length(Args) <> 1 then
    raise DcTypeErr(Format('fields() takes 1 positional argument but %d ' +
      'were given', [Length(Args)]));
  Result := PyTupleOf(DcFields(Args[0]));
end;

function DcIsDataclass(Obj: TPyObj): Boolean;
var
  Cls: TPyObj;
begin
  if Obj.Kind = okClass then
    Cls := Obj
  else
    Cls := PyTypeOf(Obj);
  Result := PyHasAttr(Cls, FIELDS_);
end;

function IsDataclass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckKwargs('is_dataclass', Kwargs, []);
  if Length(Args) <> 1 then
    raise DcTypeErr(Format('is_dataclass() takes 1 positional argument ' +
      'but %d were given', [Length(Args)]));
  Result := DcBool(DcIsDataclass(Args[0]));
end;

function DcMakeDataclass(const ClsName: string; const FieldItems: TPyObjArray;
  const Bases: TPyObjArray; Namespace: TPyObj; const ModuleName: string;
  const Options: TDcModelOptions): TPyObj;
var
  Seen: TStringArray;
  Annotations, Item, Tp, V: TPyObj;
  Defaults, Defaults2, Ns: TPyNamespace;
  Parts: TPyObjArray;
  Name, Module: string;
  I: Integer;
begin
  EnsureModule;
  { While we're looking through the field names, validate that they are
    identifiers, are not keywords, and not duplicates. }
  Seen := nil;
  Annotations := NewObj(okDict);
  Defaults := Default(TPyNamespace);
  for I := 0 to High(FieldItems) do
  begin
    Item := FieldItems[I];
    if IsStrObj(Item) then
    begin
      V := Item;
      Tp := PyStr('typing.Any');
    end
    else
    begin
      if (Item.Kind = okTuple) or ((Item.Kind = okData) and
        (Item.Value.Kind = jkArray)) then
        Parts := DcItems(Item)
      else
        raise DcTypeErr(Format('object of type ''%s'' has no len()',
          [Item.TypeName]));
      if Length(Parts) = 2 then
      begin
        V := Parts[0];
        Tp := Parts[1];
      end
      else if Length(Parts) = 3 then
      begin
        V := Parts[0];
        Tp := Parts[1];
        if IsStrObj(V) then
          NsSet(Defaults, DcStr(V), Parts[2]);
      end
      else
        raise DcTypeErr('Invalid field: ' + PyRepr(Item));
    end;
    if not IsStrObj(V) or not PyIsIdentifier(DcStr(V)) then
      raise DcTypeErr('Field names must be valid identifiers: ' + PyRepr(V));
    Name := DcStr(V);
    if PyIsKeyword(Name) then
      raise DcTypeErr('Field names must not be keywords: ' + PyRepr(V));
    if InStrs(Seen, Name) then
      raise DcTypeErr('Field name duplicated: ' + PyRepr(V));
    AddStr(Seen, Name);
    NsSet(Annotations.Dict, Name, Tp);
  end;
  { exec_body_callback }
  Ns := Default(TPyNamespace);
  if (Namespace <> nil) and not IsNone(Namespace) then
  begin
    Defaults2 := DictItemsOf(Namespace);
    for I := 0 to High(Defaults2.Names) do
      NsSet(Ns, Defaults2.Names[I], Defaults2.Objs[I]);
  end;
  for I := 0 to High(Defaults.Names) do
    NsSet(Ns, Defaults.Names[I], Defaults.Objs[I]);
  NsSet(Ns, '__annotations__', Annotations);
  { types.new_class: the class is made in the module types }
  Module := ModuleName;
  if Module = '' then
    Module := '__main__';
  Result := PyNewClass(ClsName, Bases, Ns, Module, nil);
  Result.ModuleName := Module;
  Result := DcProcessClass(Result, Options[0], Options[1], Options[2],
    Options[3], Options[4], Options[5], Options[6], Options[7], Options[8],
    Options[9]);
end;

function MakeDataclass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Bases: TPyObjArray;
  Module: string;
  M: TPyObj;
begin
  CheckPositional('make_dataclass', Args, 2);
  CheckKwargs('make_dataclass', Kwargs, ['bases', 'namespace', 'init',
    'repr', 'eq', 'order', 'unsafe_hash', 'frozen', 'match_args', 'kw_only',
    'slots', 'weakref_slot', 'module']);
  if Length(Args) < 2 then
    raise DcTypeErr('make_dataclass() missing required positional ' +
      'arguments');
  Bases := DcItems(Kw(Kwargs, 'bases', PyTupleOf(nil)));
  { For pickling to work, the __module__ variable needs to be set to the
    frame where the dataclass is created. }
  M := Kw(Kwargs, 'module', PyNone);
  if IsNone(M) then
  begin
    if PyCurrentModule <> nil then
      Module := PyCurrentModule.Name
    else
      Module := '__main__';
  end
  else
    Module := DcStr(M);
  Result := DcMakeDataclass(DcStr(Args[0]), DcItems(Args[1]), Bases,
    Kw(Kwargs, 'namespace', PyNone), Module, OptionsOf(Kwargs));
end;

{ ---- the module ---- }

procedure AfterLoad(M: TPyObj);
var
  Fb: TPyObj;
begin
  DcMod := M;
  DcGeneration := PyObjectsGeneration;
  MISSING := GetA(M, 'MISSING');
  KW_ONLY := GetA(M, 'KW_ONLY');
  HAS_DEFAULT_FACTORY := GetA(M, '_HAS_DEFAULT_FACTORY');
  FieldCls := GetA(M, 'Field');
  InitVarCls := GetA(M, 'InitVar');
  ParamsCls := GetA(M, '_DataclassParams');
  FrozenInstanceErrorCls := GetA(M, 'FrozenInstanceError');
  { _EMPTY_METADATA = types.MappingProxyType(an empty dict) }
  EMPTY_METADATA := NewObj(okMappingProxy);
  SetA(M, '_EMPTY_METADATA', EMPTY_METADATA);
  { _FIELD = _FIELD_BASE('_FIELD') and the others }
  Fb := GetA(M, '_FIELD_BASE');
  FIELD_PLAIN := PyNewInstance(Fb);
  SetA(FIELD_PLAIN, 'name', PyStr('_FIELD'));
  FIELD_CLASSVAR := PyNewInstance(Fb);
  SetA(FIELD_CLASSVAR, 'name', PyStr('_FIELD_CLASSVAR'));
  FIELD_INITVAR := PyNewInstance(Fb);
  SetA(FIELD_INITVAR, 'name', PyStr('_FIELD_INITVAR'));
  SetA(M, '_FIELD', FIELD_PLAIN);
  SetA(M, '_FIELD_CLASSVAR', FIELD_CLASSVAR);
  SetA(M, '_FIELD_INITVAR', FIELD_INITVAR);
  { the functions written here }
  SetNative(Fb, '__repr__', @FieldBaseRepr_);
  SetNative(GetA(M, '_HAS_DEFAULT_FACTORY_CLASS'), '__repr__',
    @FactoryRepr_);
  SetNative(InitVarCls, '__repr__', @InitVarRepr_);
  SetNative(InitVarCls, '__class_getitem__', @InitVarClassGetItem_, True);
  SetNative(FieldCls, '__repr__', @FieldRepr_);
  { @_recursive_repr }
  SetA(FieldCls, '__repr__', RecursiveRepr(GetA(FieldCls, '__repr__')));
  SetNative(ParamsCls, '__repr__', @ParamsRepr_);
  SetNative(M, 'field', @NativeField);
  SetNative(M, 'fields', @NativeFields);
  SetNative(M, 'is_dataclass', @IsDataclass_);
  SetNative(M, 'dataclass', @Dataclass_);
  SetNative(M, 'make_dataclass', @MakeDataclass_);
end;

function DcDataclass(Cls: TPyObj; const Options: TDcModelOptions): TPyObj;
begin
  EnsureModule;
  Result := DcProcessClass(Cls, Options[0], Options[1], Options[2],
    Options[3], Options[4], Options[5], Options[6], Options[7], Options[8],
    Options[9]);
end;

function DcModelOptionsDefault: TDcModelOptions;
var
  I: Integer;
begin
  for I := 0 to 9 do
    Result[I] := DATACLASS_DEFAULTS[I];
end;

initialization
  PyRegisterModuleSource('dataclasses', 'dataclasses.py', DATACLASSES_SOURCE,
    @AfterLoad);
  GDefs := nil;

finalization
  while Length(GDefs) > 0 do
  begin
    GDefs[High(GDefs)].Free;
    SetLength(GDefs, Length(GDefs) - 1);
  end;

end.
