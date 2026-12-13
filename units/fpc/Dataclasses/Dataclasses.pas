
unit Dataclasses;

{ Dataclasses - Pascal port of Python's dataclasses
  module (subset).

  Behaviour port of CPython 3.12 Lib/dataclasses.py
  documented semantics: field definitions with
  defaults/default factories, generated __init__
  binding (positional/keyword/kw_only), __post_init__
  hook with InitVar passing, __repr__ (repr fields),
  __eq__/__order__ over compare fields, frozen-set
  protection, hashability rules, fields()/is_dataclass/
  asdict/astuple/replace, and inheritance field
  ordering. Instances are TJsonValue objects tagged
  with their definition name under '_dc'.

  Pascal has no class-annotation harvesting, so
  dataclass types are defined explicitly through
  DefineDataclass with field-info records built by
  the Fld* constructors (documented adaptation, in
  the spirit of the Abc/Enum units). ClassVar values
  live on the definition; InitVar values are passed
  to __post_init__ and not stored (like CPython).

  Documented gaps: no __init__ signature introspection
  objects exposed (binding errors use CPython message
  shapes for the common cases); slots only affects
  unknown-attribute assignment; Field metadata is a
  plain JsonObject (mappingproxy in CPython); the
  _MISSING sentinel repr omits the CPython object
  address; hash values are deterministic within this
  unit but do not match CPython's hash() numbers. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json;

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

implementation

uses
  StringX;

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

initialization
  GDefs := nil;

finalization
  while Length(GDefs) > 0 do
  begin
    GDefs[High(GDefs)].Free;
    SetLength(GDefs, Length(GDefs) - 1);
  end;

end.
