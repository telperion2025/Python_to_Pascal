{ ---- the object model: a translation of Lib/typing.py over PyObjects ----

  Included by Typing.pas. The forms are TPyObj of the kind okTyping:
  TypingForm is the class of typing.py they are, Name their _name, Func
  their __origin__, Items their __args__, Params their __parameters__,
  Metadata an Annotated's __metadata__, ArgCount a _SpecialGenericAlias's
  _nparams, Text their repr. types.GenericAlias is okGenericAlias and
  types.UnionType okUnion, with the same fields. }

{$I typing_source.inc}

const
  TF_SPECIAL = 'special';              { _SpecialForm }
  TF_SPECIAL_GENERIC = 'specialgeneric'; { _SpecialGenericAlias }
  TF_GENERIC = 'generic';              { _GenericAlias }
  TF_UNION = 'union';                  { _UnionGenericAlias }
  TF_CALLABLE = 'callable';            { _CallableGenericAlias }
  TF_LITERAL = 'literal';              { _LiteralGenericAlias }
  TF_ANNOTATED = 'annotated';          { _AnnotatedAlias }
  TF_CONCATENATE = 'concatenate';      { _ConcatenateGenericAlias }
  TF_UNPACK = 'unpack';                { _UnpackGenericAlias }
  TF_GA = 'ga';                        { types.GenericAlias }
  TF_UNIONTYPE = 'uniontype';          { types.UnionType }
  TF_TYPEALIAS = 'typealias';          { TypeAliasType }

{ the module object, and the generation of the model it belongs to }
var
  TyMod: TPyObj = nil;
  TyGeneration: Integer = -1;
  { the objects that the functions below compare with }
  NoInitFunc, GenericCls, ProtocolCls, TypeVarCls, ForwardRefCls, AnnotatedCls,
    NewTypeCls, TypeAliasTypeCls, TupleCls: TPyObj;
  AnyForm, UnionForm, OptionalForm, ClassVarForm, FinalForm, LiteralForm,
    NoReturnForm, NeverForm, SelfForm, LiteralStringForm, TypeAliasForm,
    TypeGuardForm, ConcatenateForm, RequiredForm, NotRequiredForm,
    UnpackForm: TPyObj;
  TypeVarTupleCls: TPyObj;
  ParamSpecCls, ParamSpecArgsCls, ParamSpecKwargsCls: TPyObj;
  { _ProtocolMeta, _TypedDictMeta and _TypedDict, NamedTupleMeta and
    _NamedTuple, the functions TypedDict and NamedTuple }
  ProtocolMetaCls, TypedDictMetaCls, TypedDictBase, NamedTupleMetaCls,
    NamedTupleBase, TypedDictFn, NamedTupleFn: TPyObj;
  { the registry of overload by module, qualname and firstlineno, and
    _overload_dummy }
  OverloadRegistry, OverloadDummy: TPyObj;
  CallableAbc: TPyObj;
  UnionTypeCls: TPyObj;

function TyTypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function TyModelErr(const Msg: string): EPyObjectsError;
begin
  Result := EPyObjectsError.Create(Msg);
end;

{ makes the module, if that has not been done since the last reset }
procedure TyEnsure;
begin
  if (TyMod = nil) or (TyGeneration <> PyObjectsGeneration) then
    PyModule('typing');
end;

function TypingModule: TPyObj;
begin
  TyEnsure;
  Result := TyMod;
end;

function NoneTypeCls: TPyObj;
begin
  Result := PyTypeOf(PyNone);
end;

{ the literal of the parser }
function IsEllipsis(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okData) and (O.Value.Kind = jkObject) and
    (JGet(O.Value, '_lit').StringValue = 'ellipsis');
end;

function EllipsisObj: TPyObj;
begin
  { made by the parser, as it has no kind of its own }
  Result := PyEval('...');
end;

function IsTypeVar(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and (O.Cls = TypeVarCls);
end;

function IsParamSpec(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and (O.Cls = ParamSpecCls);
end;

function IsTypeVarTuple(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and (O.Cls = TypeVarTupleCls);
end;

{ what has __typing_subst__ }
function HasTypingSubst(O: TPyObj): Boolean;
begin
  Result := IsTypeVar(O) or IsParamSpec(O) or IsTypeVarTuple(O);
end;

{ _is_unpacked_typevartuple: Unpack[Ts], which is also what *Ts gives }
function IsUnpackedTypeVarTuple(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okTyping) and (O.TypingForm = TF_UNPACK) and
    IsTypeVarTuple(O.Items[0]);
end;

{ _is_typevar_like }
function IsTypeVarLike(O: TPyObj): Boolean;
begin
  Result := IsTypeVar(O) or IsParamSpec(O) or IsUnpackedTypeVarTuple(O);
end;

function IsParamSpecArgs(O: TPyObj): Boolean;
begin
  { P.args and P.kwargs }
  Result := (O.Kind = okInstance) and ((O.Cls = ParamSpecArgsCls) or
    (O.Cls = ParamSpecKwargsCls));
end;

function IsForwardRef(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and (O.Cls = ForwardRefCls);
end;

{ an alias made by TypeAliasType or by the statement type X = ... }
function IsTypeAlias(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and (O.Cls = TypeAliasTypeCls);
end;

{ isinstance(O, _GenericAlias) (and its subclasses) }
function IsGenericAliasT(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okTyping) and ((O.TypingForm = TF_GENERIC) or
    (O.TypingForm = TF_UNION) or (O.TypingForm = TF_CALLABLE) or
    (O.TypingForm = TF_LITERAL) or (O.TypingForm = TF_ANNOTATED) or
    (O.TypingForm = TF_CONCATENATE) or (O.TypingForm = TF_UNPACK));
end;

{ isinstance(O, _BaseGenericAlias) }
function IsBaseGenericAlias(O: TPyObj): Boolean;
begin
  Result := IsGenericAliasT(O) or ((O.Kind = okTyping) and
    (O.TypingForm = TF_SPECIAL_GENERIC));
end;

{ list[int] and the like }
function IsGA(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okGenericAlias) and (O.TypingForm = TF_GA);
end;

function IsUnionType(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okUnion) and (O.TypingForm = TF_UNIONTYPE);
end;

function IsSpecialForm(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okTyping) and (O.TypingForm = TF_SPECIAL);
end;

{ a literal has values, so wrap each one }
function DataItems(O: TPyObj): TPyObjArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(O.Value.Items) do
    AddObj(Result, PyData(O.Value.Items[I]));
end;

{ a tuple (of the model or of the value model) }
function IsTupleObj(O: TPyObj): Boolean;
begin
  Result := ((O.Kind = okTuple) and not O.IsList and (O.SetType = '')) or
    ((O.Kind = okData) and IsPyTuple(O.Value));
end;

function IsListObj(O: TPyObj): Boolean;
begin
  Result := ((O.Kind = okTuple) and O.IsList) or
    ((O.Kind = okData) and (O.Value.Kind = jkArray) and
    not IsPyTuple(O.Value));
end;

{ a copy; the caller may change it }
function SeqItems(O: TPyObj): TPyObjArray;
begin
  if O.Kind = okTuple then
    Result := Copy(O.Items)
  else
    Result := DataItems(O);
end;

{ _is_param_expr }
function IsParamExpr(O: TPyObj): Boolean;
begin
  Result := IsEllipsis(O) or IsTupleObj(O) or IsListObj(O) or
    IsParamSpec(O) or ((O.Kind = okTyping) and
    (O.TypingForm = TF_CONCATENATE));
end;

{ a set (Frozen: a frozenset) of the objects Items }
{ a set is a tuple with a mark }
function PySetOf(const Items: TPyObjArray; Frozen: Boolean): TPyObj;
begin
  Result := PyTupleOf(Items);
  if Frozen then
    Result.SetType := 'frozenset'
  else
    Result.SetType := 'set';
end;

function StrSetOf(const Items: TStringArray; Frozen: Boolean): TPyObj;
var
  Objs: TPyObjArray;
  I: Integer;
begin
  Objs := nil;
  for I := 0 to High(Items) do
    AddObj(Objs, PyStr(Items[I]));
  Result := PySetOf(Objs, Frozen);
end;

{ the strings of a set or other sequence of str }
function StrItems(O: TPyObj): TStringArray;
var
  X: TPyObj;
begin
  Result := nil;
  for X in SeqItems(O) do
    AddStr(Result, X.Value.StringValue);
end;

{ str(O) }
function StrOf(O: TPyObj): string;
begin
  Result := PyRepr(O);
  if IsStrObj(O) then
    Result := O.Value.StringValue;
end;

{ ---- equality ---- }

function TyEq(A, B: TPyObj): Boolean; forward;

function SeqEq(const A, B: TPyObjArray): Boolean;
var
  I: Integer;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  for I := 0 to High(A) do
    if not TyEq(A[I], B[I]) then
      Exit(False);
  Result := True;
end;

{ A contains an object equal to O }
function InEq(const A: TPyObjArray; O: TPyObj): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if TyEq(A[I], O) then
      Exit(True);
  Result := False;
end;

{ set(A) == set(B) }
function SetEq(const A, B: TPyObjArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if not InEq(B, A[I]) then
      Exit(False);
  for I := 0 to High(B) do
    if not InEq(A, B[I]) then
      Exit(False);
  Result := True;
end;

{ numbers and bools can be compared with each other }
function DataNumber(const V: TJsonValue; out N: Double): Boolean;
begin
  Result := True;
  if V.Kind = jkNumber then
    N := V.NumberValue
  else if V.Kind = jkBool then
    N := Ord(V.BoolValue)
  else
    Result := False;
end;

function DataEq(const A, B: TJsonValue): Boolean;
var
  X, Y: Double;
  I: Integer;
begin
  { also 1 == True }
  if DataNumber(A, X) and DataNumber(B, Y) then
    Exit(X = Y);
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    jkNull: Exit(True);
    jkString: Exit(A.StringValue = B.StringValue);
    jkArray:
      begin
        { a tuple is not equal to a list }
        if (IsPyTuple(A) <> IsPyTuple(B)) or
          (Length(A.Items) <> Length(B.Items)) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not DataEq(A.Items[I], B.Items[I]) then
            Exit(False);
        Exit(True);
      end;
  end;
  { numbers are done, so the texts can decide }
  Result := JsonDump(A) = JsonDump(B);
end;

{ the (value, type) pairs of Literal's arguments }
function ValueTypeEq(A, B: TPyObj): Boolean;
begin
  Result := (PyTypeOf(A) = PyTypeOf(B)) and TyEq(A, B);
end;

{ each pair must be in the other one, in any order }
function LiteralSetEq(const A, B: TPyObjArray): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  for I := 0 to High(A) do
  begin
    Found := False;
    for J := 0 to High(B) do
      if ValueTypeEq(A[I], B[J]) then
        Found := True;
    if not Found then
      Exit(False);
  end;
  for J := 0 to High(B) do
  begin
    Found := False;
    for I := 0 to High(A) do
      if ValueTypeEq(A[I], B[J]) then
        Found := True;
    if not Found then
      Exit(False);
  end;
  Result := True;
end;

{ A.__eq__(B): 1 true, 0 false, -1 NotImplemented }
function EqMethod(A, B: TPyObj): Integer;
begin
  Result := -1;
  if A.Kind = okData then
  begin
    if B.Kind = okData then
      Result := Ord(DataEq(A.Value, B.Value));
    Exit;
  end;
  { the order of a set does not matter only for the forms below }
  if A.Kind = okTuple then
  begin
    if (B.Kind = okTuple) and (A.IsList = B.IsList) then
      Result := Ord(SeqEq(A.Items, B.Items));
    Exit;
  end;
  if A.Kind = okTyping then
  begin
    { the order of a union does not matter }
    if A.TypingForm = TF_UNION then
    begin
      { also equal to X | Y with the same members }
      if ((B.Kind = okTyping) and (B.TypingForm = TF_UNION)) or
        IsUnionType(B) then
        Result := Ord(SetEq(A.Items, B.Items));
    end
    else if A.TypingForm = TF_LITERAL then
    begin
      if (B.Kind = okTyping) and (B.TypingForm = TF_LITERAL) then
        Result := Ord(LiteralSetEq(A.Items, B.Items));
    end
    else if A.TypingForm = TF_ANNOTATED then
    begin
      if (B.Kind = okTyping) and (B.TypingForm = TF_ANNOTATED) then
        { the type and all the data }
        Result := Ord(TyEq(A.Func, B.Func) and SeqEq(A.Metadata, B.Metadata));
    end
    else if IsGenericAliasT(A) then
    begin
      if IsGenericAliasT(B) then
        Result := Ord(TyEq(A.Func, B.Func) and SeqEq(A.Items, B.Items));
    end
    else if A.TypingForm = TF_SPECIAL_GENERIC then
    { the same class under the same name }
    begin
      if (B.Kind = okTyping) and (B.TypingForm = TF_SPECIAL_GENERIC) then
        Result := Ord((A.Func = B.Func) and (A.Name = B.Name));
    end;
    Exit;
  end;
  if IsGA(A) then
  begin
    if IsGA(B) then
      Result := Ord((A.Starred = B.Starred) and TyEq(A.Func, B.Func) and
        SeqEq(A.Items, B.Items));
    Exit;
  end;
  if IsUnionType(A) then
  begin
    if IsUnionType(B) then
      Result := Ord(SetEq(A.Items, B.Items));
    Exit;
  end;
  { both belong to the same ParamSpec }
  if IsParamSpecArgs(A) then
  begin
    if IsParamSpecArgs(B) then
      Result := Ord((A.Cls = B.Cls) and (PyGetAttr(A, '__origin__') =
        PyGetAttr(B, '__origin__')));
    Exit;
  end;
  { the text and the module }
  if IsForwardRef(A) and IsForwardRef(B) then
    Result := Ord(TyEq(PyGetAttr(A, '__forward_arg__'),
      PyGetAttr(B, '__forward_arg__')) and
      TyEq(PyGetAttr(A, '__forward_module__'),
      PyGetAttr(B, '__forward_module__')));
end;

{ A == B }
function TyEq(A, B: TPyObj): Boolean;
var
  R: Integer;
begin
  { the same object }
  if A = B then
    Exit(True);
  { as Python: ask the left one, then the right one }
  R := EqMethod(A, B);
  if R < 0 then
    R := EqMethod(B, A);
  if R < 0 then
    { nobody knows, so they are different }
    Result := False
  else
    Result := R = 1;
end;

{ ---- repr ---- }

function TyTypeRepr(O: TPyObj): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  { _type_repr }
  if O.Kind = okClass then
  { no module for the built-in classes }
  begin
    if O.ModuleName = 'builtins' then
      Exit(O.QualName);
    Exit(O.ModuleName + '.' + O.QualName);
  end;
  if IsEllipsis(O) then
    Exit('...');
  if O.Kind = okFunction then
    Exit(O.Name);
  { the parameters of a Callable }
  if IsTupleObj(O) then
  begin
    Parts := nil;
    for I := 0 to High(SeqItems(O)) do
      AddStr(Parts, TyTypeRepr(SeqItems(O)[I]));
    Exit('[' + JoinStr(Parts, ', ') + ']');
  end;
  Result := PyRepr(O);
end;

{ () stands for no arguments }
function ArgsRepr(const Args: TPyObjArray): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  if Length(Args) = 0 then
    Exit('()');
  Parts := nil;
  for I := 0 to High(Args) do
    AddStr(Parts, TyTypeRepr(Args[I]));
  Result := JoinStr(Parts, ', ');
end;

{ _GenericAlias.__repr__ and those of its subclasses }
function AliasRepr(O: TPyObj): string;
var
  Name: string;
  Parts: TStringArray;
  I: Integer;
begin
  { X or None is Optional }
  if O.TypingForm = TF_UNION then
    if Length(O.Items) = 2 then
    begin
      if O.Items[0] = NoneTypeCls then
        Exit('typing.Optional[' + TyTypeRepr(O.Items[1]) + ']')
      else if O.Items[1] = NoneTypeCls then
        Exit('typing.Optional[' + TyTypeRepr(O.Items[0]) + ']');
    end;
  { the type, then the repr of the data }
  if O.TypingForm = TF_ANNOTATED then
  begin
    Parts := nil;
    for I := 0 to High(O.Metadata) do
      AddStr(Parts, PyRepr(O.Metadata[I]));
    Exit('typing.Annotated[' + TyTypeRepr(O.Func) + ', ' +
      JoinStr(Parts, ', ') + ']');
  end;
  { all but the last are the parameters }
  if (O.TypingForm = TF_CALLABLE) and not ((Length(O.Items) = 2) and
    (IsParamExpr(O.Items[0]))) then
  begin
    Parts := nil;
    for I := 0 to High(O.Items) - 1 do
      AddStr(Parts, TyTypeRepr(O.Items[I]));
    Exit('typing.Callable[[' + JoinStr(Parts, ', ') + '], ' +
      TyTypeRepr(O.Items[High(O.Items)]) + ']');
  end;
  { Unpack takes one argument }
  if O.TypingForm = TF_UNPACK then
    Exit('typing.Unpack[' + TyTypeRepr(O.Items[0]) + ']');
  { with its name in typing, or the class it stands for }
  if O.Name <> '' then
    Name := 'typing.' + O.Name
  else
    Name := TyTypeRepr(O.Func);
  Result := Name + '[' + ArgsRepr(O.Items) + ']';
end;

{ ga_repr of Objects/genericaliasobject.c }
function GaItemRepr(O: TPyObj): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  if IsEllipsis(O) then
    Exit('...');
  { another alias }
  if (O.TypingForm <> '') and (O.Func <> nil) then
    Exit(PyRepr(O));
  if O.Kind = okClass then
  begin
    if O.ModuleName = 'builtins' then
      Exit(O.QualName);
    Exit(O.ModuleName + '.' + O.QualName);
  end;
  if O.Kind in [okFunction, okBuiltin] then
  begin
    if (O.ModuleName = '') or (O.ModuleName = 'builtins') then
      Exit(O.QualName);
    Exit(O.ModuleName + '.' + O.QualName);
  end;
  { a list, as in Callable from collections.abc }
  { ga_repr_items_list }
  if (O.Kind = okTuple) and O.IsList then
  begin
    Parts := nil;
    for I := 0 to High(O.Items) do
      AddStr(Parts, GaItemRepr(O.Items[I]));
    Exit('[' + JoinStr(Parts, ', ') + ']');
  end;
  Result := PyRepr(O);
end;

function GaRepr(O: TPyObj): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(O.Items) do
    AddStr(Parts, GaItemRepr(O.Items[I]));
  { _CallableGenericAlias of collections.abc }
  if (O.Func = CallableAbc) and not ((Length(O.Items) = 2) and
    IsParamExpr(O.Items[0])) then
    Exit(Format('collections.abc.Callable[[%s], %s]', [
      PyObjects.JoinStr(Copy(Parts, 0, High(Parts)), ', '),
      Parts[High(Parts)]]));
  { as in tuple[()] }
  if Length(O.Items) = 0 then
    Result := GaItemRepr(O.Func) + '[()]'
  else
    Result := GaItemRepr(O.Func) + '[' + JoinStr(Parts, ', ') + ']';
  { as in list[*tuple[int, ...]] }
  if O.Starred then
    Result := '*' + Result;
end;

{ union_repr of Objects/unionobject.c }
function UnionTypeRepr(O: TPyObj): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(O.Items) do
    { None is shown, not NoneType }
    if O.Items[I] = NoneTypeCls then
      AddStr(Parts, 'None')
    else
      AddStr(Parts, GaItemRepr(O.Items[I]));
  Result := JoinStr(Parts, ' | ');
end;

{ ---- parameters ---- }

{ _collect_parameters }
function CollectParameters(const Args: TPyObjArray): TPyObjArray;
var
  T, X, C: TPyObj;
begin
  Result := nil;
  for T in Args do
  begin
    { also those in lists within the arguments }
    if T.Kind = okClass then
      { We don't want __parameters__ descriptor of a bare Python class. }
      Continue;
    if IsTupleObj(T) or IsListObj(T) then
    begin
      for X in SeqItems(T) do
        for C in CollectParameters(TPyObjArray.Create(X)) do
          if not InObjs(Result, C) then
            AddObj(Result, C);
    end
    { each variable once, in the order of appearance }
    else if HasTypingSubst(T) then
    begin
      if not InObjs(Result, T) then
        AddObj(Result, T);
    end
    { an alias has collected its own }
    else if T.TypingForm <> '' then
      for X in T.Params do
        if not InObjs(Result, X) then
          AddObj(Result, X);
  end;
end;

{ ---- making the forms ---- }

function NewForm(const Form, Name: string; Origin: TPyObj;
  const Args: TPyObjArray): TPyObj;
begin
  { an object with all its fields, and its text made at once }
  Result := NewObj(okTyping);
  Result.TypingForm := Form;
  Result.Name := Name;
  Result.ModuleName := 'typing';
  Result.Func := Origin;
  Result.Items := Copy(Args);
  Result.Params := CollectParameters(Args);
  { if not name: self.__module__ = origin.__module__ }
  if (Name = '') and (Origin <> nil) and (Origin.Kind = okClass) then
    Result.ModuleName := Origin.ModuleName;
  Result.Text := AliasRepr(Result);
end;

{ _GenericAlias(origin, args, name=...) }
function GenericAliasNew(Origin: TPyObj; const Args: TPyObjArray;
  const Name: string; const Form: string = TF_GENERIC): TPyObj;
begin
  Result := NewForm(Form, Name, Origin, Args);
end;

function AnnotatedNew(Origin: TPyObj; const Metadata: TPyObjArray): TPyObj;
var
  M: TPyObjArray;
begin
  M := Copy(Metadata);
  { Annotated of Annotated: one form with all the data }
  if (Origin.Kind = okTyping) and (Origin.TypingForm = TF_ANNOTATED) then
  begin
    M := Concat(Origin.Metadata, M);
    Origin := Origin.Func;
  end;
  Result := NewObj(okTyping);
  Result.TypingForm := TF_ANNOTATED;
  Result.Name := 'Annotated';
  Result.ModuleName := 'typing';
  Result.Func := Origin;
  Result.Items := TPyObjArray.Create(Origin);
  Result.Params := CollectParameters(Result.Items);
  Result.Metadata := M;
  Result.Text := AliasRepr(Result);
end;

{ types.GenericAlias }
function GANew(Origin: TPyObj; const Args: TPyObjArray;
  Starred: Boolean = False): TPyObj;
begin
  Result := NewObj(okGenericAlias);
  Result.TypingForm := TF_GA;
  Result.ModuleName := 'types';
  Result.Func := Origin;
  Result.Items := Copy(Args);
  Result.Params := CollectParameters(Args);
  Result.Starred := Starred;
  Result.Text := GaRepr(Result);
end;

{ types.GenericAlias(Origin, Item): X[a, b] has two arguments }
function GenericAliasOf(Origin, Item: TPyObj): TPyObj;
begin
  if IsTupleObj(Item) then
    Result := GANew(Origin, SeqItems(Item))
  else
    Result := GANew(Origin, TPyObjArray.Create(Item));
end;

{ types.UnionType }
function UnionTypeNew(const Args: TPyObjArray): TPyObj;
begin
  Result := NewObj(okUnion);
  Result.TypingForm := TF_UNIONTYPE;
  Result.ModuleName := 'types';
  Result.Items := Copy(Args);
  Result.Params := CollectParameters(Args);
  Result.Text := UnionTypeRepr(Result);
end;

{ ---- _type_convert and _type_check ---- }

function ForwardRefNew(const Arg: string; IsArgument: Boolean;
  Module: TPyObj; IsClass: Boolean): TPyObj; forward;

function TypeConvert(Arg: TPyObj; IsClassForm: Boolean = False;
  Module: TPyObj = nil): TPyObj;
begin
  if Module = nil then
    Module := PyNone;
  { None means its type }
  if IsNone(Arg) then
    Exit(NoneTypeCls);
  { a text is a reference to a type that comes later }
  if IsStrObj(Arg) then
    Exit(ForwardRefNew(Arg.Value.StringValue, True, Module, IsClassForm));
  Result := Arg;
end;

function TypeCheck(Arg: TPyObj; const Msg: string; IsArgument: Boolean = True;
  AllowSpecialForms: Boolean = False; Module: TPyObj = nil): TPyObj;
var
  Invalid: TPyObjArray;
begin
  { these make no sense as an argument }
  Invalid := TPyObjArray.Create(GenericCls, ProtocolCls);
  if not AllowSpecialForms then
  begin
    AddObj(Invalid, ClassVarForm);
    if IsArgument then
      AddObj(Invalid, FinalForm);
  end;
  { now None and texts are types }
  Arg := TypeConvert(Arg, AllowSpecialForms, Module);
  if IsGenericAliasT(Arg) and InObjs(Invalid, Arg.Func) then
    raise TyTypeErr(Format('%s is not valid as type argument',
      [PyRepr(Arg)]));
  { forms that stand alone }
  if InObjs(TPyObjArray.Create(AnyForm, LiteralStringForm, NoReturnForm,
    NeverForm, SelfForm, TypeAliasForm), Arg) then
    Exit(Arg);
  { allowed directly in a class }
  if AllowSpecialForms and InObjs(TPyObjArray.Create(ClassVarForm,
    FinalForm), Arg) then
    Exit(Arg);
  { forms that need brackets }
  if IsSpecialForm(Arg) or (Arg = GenericCls) or (Arg = ProtocolCls) then
    raise TyTypeErr(Format('Plain %s is not valid as type argument',
      [PyRepr(Arg)]));
  { a likely mistake: brackets forgotten or too many }
  if IsTupleObj(Arg) then
    raise TyTypeErr(Format('%s Got %s.', [Msg, Copy(PyRepr(Arg), 1, 100)]));
  Result := Arg;
end;

{ the parameters of X[...]: a tuple's items, or X itself }
function ParamsOf(Item: TPyObj): TPyObjArray;
begin
  { X[a, b] and X[(a, b)] are the same }
  if IsTupleObj(Item) then
    Result := SeqItems(Item)
  else
    Result := TPyObjArray.Create(Item);
end;

{ ---- Union ---- }

function RemoveDupsFlatten(const Parameters: TPyObjArray): TPyObjArray;
var
  P, X: TPyObj;
  Params: TPyObjArray;
begin
  { Flatten out Union[Union[...], ...]. }
  Params := nil;
  for P in Parameters do
    if ((P.Kind = okTyping) and (P.TypingForm = TF_UNION)) or
      IsUnionType(P) then
      for X in P.Items do
        AddObj(Params, X)
    else
      AddObj(Params, P);
  { dict.fromkeys: the first of equal ones }
  Result := nil;
  for P in Params do
    if not InEq(Result, P) then
      AddObj(Result, P);
end;

function UnionGetItem(Item: TPyObj): TPyObj;
const
  MSG = 'Union[arg, ...]: each arg must be a type.';
var
  Params: TPyObjArray;
  I: Integer;
begin
  { Union[()] }
  if IsTupleObj(Item) and (Length(SeqItems(Item)) = 0) then
    raise TyTypeErr('Cannot take a Union of no types.');
  Params := ParamsOf(Item);
  for I := 0 to High(Params) do
    Params[I] := TypeCheck(Params[I], MSG);
  Params := RemoveDupsFlatten(Params);
  { a union of one type is that type }
  if Length(Params) = 1 then
    Exit(Params[0]);
  { only the name is different }
  if (Length(Params) = 2) and InObjs(Params, NoneTypeCls) then
    Exit(GenericAliasNew(UnionForm, Params, 'Optional', TF_UNION));
  Result := GenericAliasNew(UnionForm, Params, '', TF_UNION);
end;

function UnionOf(const Params: TPyObjArray): TPyObj;
begin
  Result := UnionGetItem(PyTupleOf(Params));
end;

{ ---- the special forms' __getitem__ ---- }

function LiteralGetItem(Item: TPyObj): TPyObj;
var
  Params, Flat, Dedup: TPyObjArray;
  P, X: TPyObj;
  I: Integer;
  Dup: Boolean;
begin
  { also the values of a Literal within it }
  Params := ParamsOf(Item);
  { _flatten_literal_params }
  Flat := nil;
  for P in Params do
    if (P.Kind = okTyping) and (P.TypingForm = TF_LITERAL) then
      for X in P.Items do
        AddObj(Flat, X)
    else
      AddObj(Flat, P);
  { 1 and True are both kept, as their types differ }
  { _deduplicate(list(_value_and_type_iter(parameters))) }
  Dedup := nil;
  for P in Flat do
  begin
    Dup := False;
    for I := 0 to High(Dedup) do
      if ValueTypeEq(Dedup[I], P) then
        Dup := True;
    if not Dup then
      AddObj(Dedup, P);
  end;
  Result := GenericAliasNew(LiteralForm, Dedup, '', TF_LITERAL);
end;

{ Concatenate.__getitem__ }
function ConcatenateGetItem(Form, Item: TPyObj): TPyObj;
const
  MSG = 'Concatenate[arg, ...]: each arg must be a type.';
var
  Params: TPyObjArray;
  I: Integer;
begin
  { Concatenate[()] }
  if IsTupleObj(Item) and (Length(SeqItems(Item)) = 0) then
    raise TyTypeErr('Cannot take a Concatenate of no types.');
  Params := ParamsOf(Item);
  if not (IsEllipsis(Params[High(Params)]) or
    IsParamSpec(Params[High(Params)])) then
    raise TyTypeErr('The last parameter to Concatenate should be a ' +
      'ParamSpec variable or ellipsis.');
  { the last one was checked above }
  for I := 0 to High(Params) - 1 do
    Params[I] := TypeCheck(Params[I], MSG);
  Result := GenericAliasNew(Form, Params, '', TF_CONCATENATE);
end;

{ Unpack[Item] }
function UnpackOf(Item: TPyObj): TPyObj;
begin
  Item := TypeCheck(Item, Format('%s accepts only single type.',
    [PyObjects.PyRepr(UnpackForm)]));
  Result := GenericAliasNew(UnpackForm, TPyObjArray.Create(Item), '',
    TF_UNPACK);
end;

{ getattr(O, '__typing_unpacked_tuple_args__', None): False for None }
function UnpackedTupleArgs(O: TPyObj; out Args: TPyObjArray): Boolean;
var
  Arg: TPyObj;
begin
  Args := nil;
  Result := False;
  { *tuple[int, str] }
  if IsGA(O) and O.Starred and (O.Func = TupleCls) then
  begin
    Args := O.Items;
    Exit(True);
  end;
  if (O.Kind <> okTyping) or (O.TypingForm <> TF_UNPACK) then
    Exit;
  { Unpack[tuple[int, str]] }
  Arg := O.Items[0];
  if IsGenericAliasT(Arg) or IsGA(Arg) then
  begin
    if Arg.Func <> TupleCls then
      raise TyTypeErr('Unpack[...] must be used with a tuple type');
    Args := Arg.Items;
    Result := True;
  end;
end;

{ _unpack_args: *tuple[int, str] stands for int, str }
function UnpackArgs(const Args: TPyObjArray): TPyObjArray;
var
  Arg: TPyObj;
  SubArgs: TPyObjArray;
begin
  Result := nil;
  for Arg in Args do
    if UnpackedTupleArgs(Arg, SubArgs) and not ((Length(SubArgs) > 0) and
      IsEllipsis(SubArgs[High(SubArgs)])) then
      Result := Concat(Result, SubArgs)
    else
      PyObjects.AddObj(Result, Arg);
end;

function SpecialFormGetItem(Form, Item: TPyObj): TPyObj;
var
  Arg: TPyObj;
begin
  { each form has its own rules }
  if Form = UnionForm then
    Exit(UnionGetItem(Item));
  if Form = OptionalForm then
  begin
    Arg := TypeCheck(Item, Format('%s requires a single type.',
      [PyRepr(Form)]));
    Exit(UnionOf(TPyObjArray.Create(Arg, NoneTypeCls)));
  end;
  if (Form = ClassVarForm) or (Form = FinalForm) or (Form = TypeGuardForm)
  then
  begin
    Arg := TypeCheck(Item, Format('%s accepts only single type.',
      [PyRepr(Form)]));
    Exit(GenericAliasNew(Form, TPyObjArray.Create(Arg), ''));
  end;
  if Form = LiteralForm then
    Exit(LiteralGetItem(Item));
  if Form = UnpackForm then
    Exit(UnpackOf(Item));
  { the text of these two has no typing in front }
  if (Form = RequiredForm) or (Form = NotRequiredForm) then
  begin
    Arg := TypeCheck(Item, Format('%s accepts only a single type.',
      [Form.Name]));
    Exit(GenericAliasNew(Form, TPyObjArray.Create(Arg), ''));
  end;
  if Form = ConcatenateForm then
    Exit(ConcatenateGetItem(Form, Item));
  { Any is a class in 3.12 }
  if Form = AnyForm then
    raise TyTypeErr('type ''Any'' is not subscriptable');
  raise TyTypeErr(Format('%s is not subscriptable', [PyRepr(Form)]));
end;

{ _check_generic }
{ the right number of arguments for a class }
procedure CheckGeneric(Cls: TPyObj; const Parameters: TPyObjArray;
  ELen: Integer);
var
  ALen: Integer;
  Which: string;
begin
  if ELen = 0 then
    raise TyTypeErr(Format('%s is not a generic class', [StrOf(Cls)]));
  ALen := Length(Parameters);
  if ALen <> ELen then
  begin
    if ALen > ELen then
      Which := 'many'
    else
      Which := 'few';
    raise TyTypeErr(Format('Too %s arguments for %s; actual %d, expected %d',
      [Which, StrOf(Cls), ALen, ELen]));
  end;
end;

{ the parameters and the result in one row of arguments }
function CallableGetItemInner(Form: TPyObj; ArgsObj, ResultObj: TPyObj;
  ArgsAsTuple: Boolean): TPyObj;
const
  MSG = 'Callable[args, result]: result must be a type.';
var
  Args: TPyObjArray;
  I: Integer;
begin
  ResultObj := TypeCheck(ResultObj, MSG);
  { any parameters: Callable[..., X] }
  if IsEllipsis(ArgsObj) then
    Exit(GenericAliasNew(Form.Func, TPyObjArray.Create(ArgsObj, ResultObj),
      Form.Name, TF_CALLABLE));
  if ArgsAsTuple then
    Args := SeqItems(ArgsObj)
  else
    Args := TPyObjArray.Create(ArgsObj);
  { the parameters are only converted, not checked }
  for I := 0 to High(Args) do
    Args[I] := TypeConvert(Args[I]);
  AddObj(Args, ResultObj);
  Result := GenericAliasNew(Form.Func, Args, Form.Name, TF_CALLABLE);
end;

function SpecialGenericGetItem(Form, Item: TPyObj): TPyObj;
const
  MSG = 'Parameters to generic types must be types.';
var
  Params: TPyObjArray;
  I: Integer;
begin
  { Tuple and Callable have rules of their own }
  if Form.Name = 'Tuple' then
  begin
    { _TupleType.__getitem__ }
    Params := ParamsOf(Item);
    { the points stay as they are }
    if (Length(Params) >= 2) and IsEllipsis(Params[High(Params)]) then
    begin
      for I := 0 to High(Params) - 1 do
        Params[I] := TypeCheck(Params[I], 'Tuple[t, ...]: t must be a type.');
      Exit(GenericAliasNew(Form.Func, Params, Form.Name));
    end;
    for I := 0 to High(Params) do
      Params[I] := TypeCheck(Params[I],
        'Tuple[t0, t1, ...]: each t must be a type.');
    Exit(GenericAliasNew(Form.Func, Params, Form.Name));
  end;
  if Form.Name = 'Callable' then
  begin
    { _CallableType.__getitem__ }
    { exactly two: the parameters and the result }
    if not IsTupleObj(Item) or (Length(SeqItems(Item)) <> 2) then
      raise TyTypeErr('Callable must be used as ' +
        'Callable[[arg, ...], result].');
    Params := SeqItems(Item);
    Exit(CallableGetItemInner(Form, Params[0], Params[1],
      IsListObj(Params[0]) or IsTupleObj(Params[0])));
  end;
  Params := ParamsOf(Item);
  for I := 0 to High(Params) do
    Params[I] := TypeCheck(Params[I], MSG);
  { the number is fixed for all others }
  CheckGeneric(Form, Params, Form.ArgCount);
  Result := GenericAliasNew(Form.Func, Params, Form.Name);
end;

{ ---- substitution ---- }

function TypeVarSubst(TV, Arg: TPyObj): TPyObj;
var
  Items: TPyObjArray;
  I: Integer;
begin
  if IsParamSpec(TV) then
  begin
    { a ParamSpec stands for a list of parameters }
    { _paramspec_subst }
    if IsTupleObj(Arg) or IsListObj(Arg) then
    begin
      Items := SeqItems(Arg);
      for I := 0 to High(Items) do
        Items[I] := TypeCheck(Items[I], 'Expected a type.');
      Exit(PyTupleOf(Items));
    end;
    { points, another ParamSpec or Concatenate may stand there too }
    if not IsParamExpr(Arg) then
      raise TyTypeErr(Format('Expected a list of types, an ellipsis, ' +
        'ParamSpec, or Concatenate. Got %s', [StrOf(Arg)]));
    Exit(Arg);
  end;
  if IsTypeVarTuple(TV) then
    raise TyTypeErr('Substitution of bare TypeVarTuple is not supported');
  { _typevar_subst }
  Result := TypeCheck(Arg, 'Parameters to generic types must be types.');
  if ((Result.Kind = okTyping) and (Result.TypingForm = TF_UNPACK)) or
    (IsGA(Result) and Result.Starred) then
    raise TyTypeErr(Format('%s is not valid as type argument',
      [PyObjects.PyRepr(Result)]));
end;

{ _paramspec_prepare_subst: the arguments of Alias[...] (an alias or a
  class) for its ParamSpec TV }
function ParamSpecPrepareSubst(TV, Alias: TPyObj; const Params: TPyObjArray;
  const Args: TPyObjArray): TPyObjArray;
var
  I: Integer;
  L: TPyObj;
begin
  { the place of TV among the parameters }
  I := 0;
  while Params[I] <> TV do
    Inc(I);
  if I >= Length(Args) then
    raise TyTypeErr(Format('Too few arguments for %s', [StrOf(Alias)]));
  Result := Copy(Args);
  { Special case where Z[[int, str, bool]] == Z[int, str, bool] in
    PEP 612. }
  if (Length(Params) = 1) and not IsParamExpr(Args[0]) then
    Result := TPyObjArray.Create(PyTupleOf(Args))
  { Convert lists to tuples to help other libraries cache the results. }
  else if IsListObj(Args[I]) then
  begin
    L := PyTupleOf(SeqItems(Args[I]));
    Result[I] := L;
  end;
end;

{ _typevartuple_prepare_subst: the arguments that TV stands for become one
  tuple among Args }
function TypeVarTuplePrepareSubst(TV, Alias: TPyObj;
  const Params: TPyObjArray; const Args: TPyObjArray): TPyObjArray;
var
  Index, ALen, PLen, Left, Right, VarTupleIndex, I: Integer;
  FillArg: TPyObj;
  SubArgs: TPyObjArray;
begin
  { the place of TV among the parameters }
  Index := 0;
  while Params[Index] <> TV do
    Inc(Index);
  for I := Index + 1 to High(Params) do
    if IsTypeVarTuple(Params[I]) then
      raise TyTypeErr(Format('More than one TypeVarTuple parameter in %s',
        [StrOf(Alias)]));
  ALen := Length(Args);
  PLen := Length(Params);
  Left := Index;
  Right := PLen - Index - 1;
  VarTupleIndex := -1;
  FillArg := nil;
  { *tuple[X, ...] can stand for any number of X }
  for I := 0 to High(Args) do
    if UnpackedTupleArgs(Args[I], SubArgs) and (Length(SubArgs) = 2) and
      IsEllipsis(SubArgs[1]) then
    begin
      if VarTupleIndex >= 0 then
        raise TyTypeErr('More than one unpacked arbitrary-length tuple ' +
          'argument');
      VarTupleIndex := I;
      FillArg := SubArgs[0];
    end;
  if VarTupleIndex >= 0 then
  begin
    if VarTupleIndex < Left then
      Left := VarTupleIndex;
    if ALen - VarTupleIndex - 1 < Right then
      Right := ALen - VarTupleIndex - 1;
  end
  else if Left + Right > ALen then
    raise TyTypeErr(Format('Too few arguments for %s; actual %d, expected ' +
      'at least %d', [StrOf(Alias), ALen, PLen - 1]));
  Result := Copy(Args, 0, Left);
  for I := 1 to Index - Left do
    PyObjects.AddObj(Result, FillArg);
  PyObjects.AddObj(Result, PyObjects.PyTupleOf(Copy(Args, Left,
    ALen - Right - Left)));
  for I := 1 to PLen - Right - Left - Index - 1 do
    PyObjects.AddObj(Result, FillArg);
  Result := Concat(Result, Copy(Args, ALen - Right, Right));
end;

{ __typing_prepare_subst__ of each of the parameters }
function PrepareSubst(Alias: TPyObj; const Params: TPyObjArray;
  const Args: TPyObjArray): TPyObjArray;
var
  P: TPyObj;
begin
  { a TypeVar does not change the arguments }
  Result := Args;
  for P in Params do
    if IsParamSpec(P) then
      Result := ParamSpecPrepareSubst(P, Alias, Params, Result)
    else if IsTypeVarTuple(P) then
      Result := TypeVarTuplePrepareSubst(P, Alias, Params, Result);
end;

function AliasGetItem(Alias, Item: TPyObj): TPyObj; forward;

{ X[...] of an alias made by TypeAliasType (typealias_subscript of
  Objects/typevarobject.c) }
function TypeAliasGetItem(Alias, Item: TPyObj): TPyObj;
begin
  if Length(Alias.Items) = 0 then
    raise TyTypeErr('Only generic type aliases are subscriptable');
  if IsTupleObj(Item) then
    Result := GANew(Alias, SeqItems(Item))
  else
    Result := GANew(Alias, TPyObjArray.Create(Item));
end;

{ puts the new arguments in the place of the variables }
function MakeSubstitution(Alias: TPyObj; const Args: TPyObjArray;
  const Params, NewArgs: TPyObjArray): TPyObjArray;
var
  OldArg, NewArg: TPyObj;
  SubArgs: TPyObjArray;
  I, J: Integer;
begin
  Result := nil;
  for OldArg in Args do
  begin
    { a class has nothing to replace }
    if OldArg.Kind = okClass then
    begin
      AddObj(Result, OldArg);
      Continue;
    end;
    { a variable: take the argument at the same place }
    if HasTypingSubst(OldArg) then
    begin
      NewArg := OldArg;
      for I := 0 to High(Params) do
        if Params[I] = OldArg then
          NewArg := TypeVarSubst(OldArg, NewArgs[I]);
    end
    { a list of parameters: replace within it }
    else if IsTupleObj(OldArg) then
    begin
      AddObj(Result, PyTupleOf(MakeSubstitution(Alias, SeqItems(OldArg),
        Params, NewArgs)));
      Continue;
    end
    { an alias without variables }
    else if Length(OldArg.Params) = 0 then
      NewArg := OldArg
    else
    begin
      { an alias with variables: subscript it with what it needs }
      SubArgs := nil;
      for J := 0 to High(OldArg.Params) do
        for I := 0 to High(Params) do
          if Params[I] = OldArg.Params[J] then
            { a TypeVarTuple has a tuple of arguments }
            if IsTypeVarTuple(Params[I]) then
              SubArgs := Concat(SubArgs, SeqItems(NewArgs[I]))
            else
              PyObjects.AddObj(SubArgs, NewArgs[I]);
      if IsTypeAlias(OldArg) then
        NewArg := TypeAliasGetItem(OldArg, PyObjects.PyTupleOf(SubArgs))
      else
        NewArg := AliasGetItem(OldArg, PyObjects.PyTupleOf(SubArgs));
    end;
    { a list of parameters becomes part of the row, and so does what
      stands for *Ts }
    if ((Alias.Func = CallableAbc) and IsTupleObj(NewArg)) or
      IsUnpackedTypeVarTuple(OldArg) then
      Result := Concat(Result, ParamsOf(NewArg))
    else
      AddObj(Result, NewArg);
  end;
end;

{ the same form with other arguments }
function CopyWith(Alias: TPyObj; const Params: TPyObjArray): TPyObj;
var
  Last: TPyObj;
  P: TPyObjArray;
begin
  if Alias.TypingForm = TF_CONCATENATE then
  begin
    { _ConcatenateGenericAlias.copy_with }
    Last := Params[High(Params)];
    { the parameters of the last one are joined to the others }
    if IsTupleObj(Last) or IsListObj(Last) then
      Exit(PyTupleOf(Concat(Copy(Params, 0, High(Params)), SeqItems(Last))));
    P := Copy(Params);
    if (Last.Kind = okTyping) and (Last.TypingForm = TF_CONCATENATE) then
      P := Concat(Copy(Params, 0, High(Params)), Last.Items);
    Exit(GenericAliasNew(Alias.Func, P, Alias.Name, TF_CONCATENATE));
  end;
  if IsGA(Alias) then
    Exit(GANew(Alias.Func, Params, Alias.Starred));
  { members can have become equal }
  if IsUnionType(Alias) then
    Exit(UnionTypeNew(RemoveDupsFlatten(Params)));
  if Alias.TypingForm = TF_UNION then
    Exit(UnionOf(Params));
  if Alias.TypingForm = TF_ANNOTATED then
    Exit(AnnotatedNew(Params[0], Alias.Metadata));
  Result := GenericAliasNew(Alias.Func, Params, Alias.Name,
    Alias.TypingForm);
end;

{ _GenericAlias.__getitem__ (and that of types.GenericAlias) }
function AliasGetItem(Alias, Item: TPyObj): TPyObj;
var
  Args, NewArgs: TPyObjArray;
  I: Integer;
  Which: string;
begin
  { _UnpackGenericAlias.__getitem__ }
  if IsUnpackedTypeVarTuple(Alias) then
    Exit(Item);
  { Generic[T][int] }
  if (Alias.Func = GenericCls) or (Alias.Func = ProtocolCls) then
    raise TyTypeErr(Format('Cannot subscript already-subscripted %s',
      [PyRepr(Alias)]));
  { all variables have been replaced already }
  if Length(Alias.Params) = 0 then
    raise TyTypeErr(Format('%s is not a generic class', [PyRepr(Alias)]));
  Args := ParamsOf(Item);
  { types.GenericAlias and types.UnionType do not convert them }
  if IsGenericAliasT(Alias) then
    for I := 0 to High(Args) do
      Args[I] := TypeConvert(Args[I]);
  Args := UnpackArgs(Args);
  { _determine_new_args }
  Args := PrepareSubst(Alias, Alias.Params, Args);
  if Length(Args) <> Length(Alias.Params) then
  begin
    if Length(Args) > Length(Alias.Params) then
      Which := 'many'
    else
      Which := 'few';
    raise TyTypeErr(Format('Too %s arguments for %s; actual %d, expected %d',
      [Which, PyRepr(Alias), Length(Args), Length(Alias.Params)]));
  end;
  NewArgs := MakeSubstitution(Alias, Alias.Items, Alias.Params, Args);
  Result := CopyWith(Alias, NewArgs);
end;

{ ---- Generic ---- }

function IsGenericSubclass(C: TPyObj): Boolean;
begin
  Result := (C.Kind = okClass) and InObjs(ComputeMro(C), GenericCls);
end;

{ _generic_class_getitem }
{ Cls[...] for a class that is generic }
function GenericClassGetItem(Cls, Item: TPyObj): TPyObj;
var
  Params, ClsParams, NewArgs: TPyObjArray;
  I, J: Integer;
  V: TPyObj;
begin
  Params := ParamsOf(Item);
  for I := 0 to High(Params) do
    Params[I] := TypeConvert(Params[I]);
  { the declaration of the variables }
  if (Cls = GenericCls) or (Cls = ProtocolCls) then
  begin
    if Length(Params) = 0 then
      raise TyTypeErr(Format('Parameter list to %s[...] cannot be empty',
        [Cls.QualName]));
    { only variables, and each one once }
    for I := 0 to High(Params) do
      if not IsTypeVarLike(Params[I]) then
        raise TyTypeErr(Format('Parameters to %s[...] must all be type ' +
          'variables or parameter specification variables.', [Cls.Name]));
    for I := 0 to High(Params) do
      for J := 0 to I - 1 do
        if TyEq(Params[I], Params[J]) then
          raise TyTypeErr(Format('Parameters to %s[...] must all be unique',
            [Cls.Name]));
  end
  else
  begin
    { Subscripting a regular Generic subclass. }
    { the variables of the class or of the one above it }
    ClsParams := nil;
    if NsFind(Cls.Dict, '__parameters__', V) or
      MroLookup(Cls, '__parameters__', V) then
      ClsParams := SeqItems(V);
    Params := PrepareSubst(Cls, ClsParams, Params);
    CheckGeneric(Cls, Params, Length(ClsParams));
    NewArgs := nil;
    for I := 0 to High(Params) do
      { what stands for a TypeVarTuple joins the row }
      if IsTypeVarTuple(ClsParams[I]) then
        NewArgs := Concat(NewArgs, SeqItems(Params[I]))
      else
        PyObjects.AddObj(NewArgs, Params[I]);
    Params := NewArgs;
  end;
  Result := GenericAliasNew(Cls, Params, '');
end;

{ _generic_init_subclass }
procedure GenericInitSubclass(Cls: TPyObj);
var
  OrigBases, TVars, GVars: TPyObjArray;
  HasOrig, Error, HaveG: Boolean;
  V, Base: TPyObj;
  SVars, SArgs: TStringArray;
  I: Integer;
begin
  { finds the variables of a new class from its bases }
  TVars := nil;
  HasOrig := NsFind(Cls.Dict, '__orig_bases__', V);
  if HasOrig then
  begin
    { the bases as they were written, with their brackets }
    OrigBases := SeqItems(V);
    { Generic needs brackets here }
    Error := InObjs(OrigBases, GenericCls);
  end
  else
    Error := InObjs(Cls.Bases, GenericCls) and (Cls.Name <> 'Protocol');
  if Error then
    raise TyTypeErr('Cannot inherit from plain Generic');
  if HasOrig then
  begin
    { all variables in the bases }
    TVars := CollectParameters(OrigBases);
    { Look for Generic[T1, ..., Tn]. If found, tvars must be a subset of
      it. If not found, tvars is it. Also check for and reject plain
      Generic, and reject multiple Generic[...]. }
    HaveG := False;
    GVars := nil;
    for Base in OrigBases do
      if IsGenericAliasT(Base) and (Base.Func = GenericCls) then
      begin
        if HaveG then
          raise TyTypeErr('Cannot inherit from Generic[...] multiple times.');
        HaveG := True;
        GVars := Base.Params;
      end;
    if HaveG then
    begin
      SVars := nil;
      { variables that Generic[...] has left out }
      for I := 0 to High(TVars) do
        if not InObjs(GVars, TVars[I]) then
          AddStr(SVars, StrOf(TVars[I]));
      if Length(SVars) > 0 then
      begin
        SArgs := nil;
        for I := 0 to High(GVars) do
          AddStr(SArgs, StrOf(GVars[I]));
        raise TyTypeErr(Format('Some type variables (%s) are not listed in ' +
          'Generic[%s]', [JoinStr(SVars, ', '), JoinStr(SArgs, ', ')]));
      end;
      { the order of Generic counts }
      TVars := GVars;
    end;
  end;
  NsSet(Cls.Dict, '__parameters__', PyTupleOf(TVars));
end;

{ __mro_entries__ of _BaseGenericAlias and _GenericAlias }
{ the classes that stand for Base among the bases of a class }
function TypingMroEntries(Base: TPyObj;
  const Bases: TPyObjArray): TPyObjArray;
var
  I, J: Integer;
begin
  Result := nil;
  { TypedDict.__mro_entries__ and _namedtuple_mro_entries }
  if Base = TypedDictFn then
    Exit(TPyObjArray.Create(TypedDictBase));
  if Base = NamedTupleFn then
    Exit(TPyObjArray.Create(NamedTupleBase));
  { list[int] stands for list }
  if IsGA(Base) then
    Exit(TPyObjArray.Create(Base.Func));
  if Base.Kind <> okTyping then
    raise TyModelErr(Format('the model cannot subclass %s', [PyRepr(Base)]));
  if Base.TypingForm = TF_ANNOTATED then
    Exit(TPyObjArray.Create(Base.Func));
  if IsGenericAliasT(Base) then
  begin
    { such as Optional[int] }
    if IsSpecialForm(Base.Func) then
      raise TyTypeErr(Format('Cannot subclass %s', [PyRepr(Base)]));
    if Base.Name = '' then
    begin
      { Generic is added only by the last alias }
      if Base.Func = GenericCls then
      begin
        if InObjs(Bases, ProtocolCls) then
          Exit(nil);
        I := 0;
        while Bases[I] <> Base do
          Inc(I);
        for J := I + 1 to High(Bases) do
          if IsBaseGenericAlias(Bases[J]) and (Bases[J] <> Base) then
            Exit(nil);
      end;
      Exit(TPyObjArray.Create(Base.Func));
    end;
  end;
  { an alias from typing, such as List[int] }
  if IsBaseGenericAlias(Base) then
  begin
    { _BaseGenericAlias.__mro_entries__ }
    { the class only if it is not there itself }
    if not InObjs(Bases, Base.Func) then
      AddObj(Result, Base.Func);
    I := 0;
    while Bases[I] <> Base do
      Inc(I);
    { a later base will bring Generic }
    for J := I + 1 to High(Bases) do
      if IsBaseGenericAlias(Bases[J]) or IsGenericSubclass(Bases[J]) then
        Exit;
    AddObj(Result, GenericCls);
    Exit;
  end;
  raise TyTypeErr(Format('Cannot subclass %s', [PyRepr(Base)]));
end;

{ ---- the hooks of PyObjects ---- }

{ X[...] }
function TypingSubscript(Base, Item: TPyObj): TPyObj;
var
  D: TPyObj;
begin
  { may be the first use of the module }
  TyEnsure;
  if Base.Kind = okClass then
  begin
    { a __class_getitem__ in C is types.GenericAlias(cls, item); type
      has it without a method }
    if (Base = PyObjects.PyTypeClass) or
      PyObjects.MroLookup(Base, '__class_getitem__', D) and
      (D.Kind = okClassMethodDescriptor) then
      Exit(GenericAliasOf(Base, Item));
    raise TyTypeErr(Format('type ''%s'' is not subscriptable', [Base.Name]));
  end;
  if IsSpecialForm(Base) then
    Exit(SpecialFormGetItem(Base, Item));
  if IsTypeAlias(Base) then
    Exit(TypeAliasGetItem(Base, Item));
  if (Base.Kind = okTyping) and (Base.TypingForm = TF_SPECIAL_GENERIC) then
    Exit(SpecialGenericGetItem(Base, Item));
  { an alias with variables, or an error }
  Result := AliasGetItem(Base, Item);
end;

{ the types X | Y makes a types.UnionType of }
function Unionable(O: TPyObj): Boolean;
begin
  Result := PyObjects.IsNone(O) or (O.Kind = okClass) or IsGA(O) or
    IsUnionType(O) or IsTypeAlias(O);
end;

{ L | R }
function TypingOr(L, R: TPyObj): TPyObj;
var
  Args: TPyObjArray;
  I: Integer;
begin
  TyEnsure;
  { a form of typing, a TypeVar or a ForwardRef: Union[L, R] }
  { one side is a form of typing }
  if ((L.Kind = okTyping) or IsTypeVar(L) or IsForwardRef(L)) and
    (Unionable(R) or (R.Kind = okTyping) or IsTypeVar(R) or
    IsForwardRef(R) or IsStrObj(R)) then
    Exit(UnionOf(TPyObjArray.Create(L, R)));
  if ((R.Kind = okTyping) or IsTypeVar(R) or IsForwardRef(R)) and
    (Unionable(L) or IsStrObj(L)) then
    Exit(UnionOf(TPyObjArray.Create(L, R)));
  { classes and aliases of the interpreter }
  if Unionable(L) and Unionable(R) then
  begin
    Args := RemoveDupsFlatten(TPyObjArray.Create(L, R));
    for I := 0 to High(Args) do
      if IsNone(Args[I]) then
        Args[I] := NoneTypeCls;
    Args := RemoveDupsFlatten(Args);
    { X | X is X }
    if Length(Args) = 1 then
      Exit(Args[0]);
    Exit(UnionTypeNew(Args));
  end;
  { the model does not calculate with numbers here }
  if (L.Kind = okData) and (R.Kind = okData) then
    raise TyModelErr('the model cannot evaluate | of values');
  raise TyTypeErr(Format('unsupported operand type(s) for |: ''%s'' and ' +
    '''%s''', [PyObjects.PyTpName(PyObjects.PyTypeOf(L)),
    PyObjects.PyTpName(PyObjects.PyTypeOf(R))]));
end;

{ what iterating O gives, as in *O; nil when O is not one of the forms }
function TypingIter(O: TPyObj): TPyObj;
var
  Cls: string;
begin
  TyEnsure;
  Result := nil;
  { ga_iter }
  if IsGA(O) then
    Exit(GANew(O.Func, O.Items, True));
  if IsTypeVarTuple(O) then
    Exit(UnpackOf(O));
  if O.Kind <> okTyping then
    Exit;
  { the classes with _NotIterable }
  Cls := '';
  if O.TypingForm = TF_SPECIAL then
    Cls := '_SpecialForm'
  else if O.TypingForm = TF_UNION then
    Cls := '_UnionGenericAlias'
  else if O.TypingForm = TF_CALLABLE then
    Cls := '_CallableGenericAlias'
  else if O.TypingForm = TF_SPECIAL_GENERIC then
  begin
    Cls := '_SpecialGenericAlias';
    if O.Name = 'Tuple' then
      Cls := '_TupleType'
    else if O.Name = 'ByteString' then
      Cls := '_DeprecatedGenericAlias'
    else if O.Name = 'Callable' then
      Cls := '_CallableType';
  end;
  if Cls <> '' then
    raise TyTypeErr(Format('''%s'' object is not iterable', [Cls]));
  { _GenericAlias.__iter__ }
  Result := UnpackOf(O);
end;

{ ---- get_origin, get_args ---- }

{ what stands before the brackets }
function TyGetOrigin(Tp: TPyObj): TPyObj;
begin
  TyEnsure;
  if (Tp.Kind = okTyping) and (Tp.TypingForm = TF_ANNOTATED) then
    Exit(AnnotatedCls);
  if IsBaseGenericAlias(Tp) or IsGA(Tp) then
    Exit(Tp.Func);
  if IsParamSpecArgs(Tp) then
    Exit(PyGetAttr(Tp, '__origin__'));
  if Tp = GenericCls then
    Exit(GenericCls);
  if IsUnionType(Tp) then
    Exit(UnionTypeCls);
  Result := PyNone;
end;

{ what stands within the brackets }
function TyGetArgs(Tp: TPyObj): TPyObj;
var
  Res, Params: TPyObjArray;
  L: TPyObj;
begin
  TyEnsure;
  if (Tp.Kind = okTyping) and (Tp.TypingForm = TF_ANNOTATED) then
    { the type and the data }
    Exit(PyTupleOf(Concat(TPyObjArray.Create(Tp.Func), Tp.Metadata)));
  if IsGenericAliasT(Tp) or IsGA(Tp) then
  begin
    { a Callable gets its parameters as a list again }
    Res := Tp.Items;
    { _should_unflatten_callable_args }
    if (Tp.Func = CallableAbc) and not ((Length(Res) = 2) and
      IsParamExpr(Res[0])) then
    begin
      Params := Copy(Res, 0, High(Res));
      L := PyTupleOf(Params);
      L.IsList := True;
      Exit(PyTupleOf(TPyObjArray.Create(L, Res[High(Res)])));
    end;
    Exit(PyTupleOf(Res));
  end;
  if IsUnionType(Tp) then
    Exit(PyTupleOf(Tp.Items));
  Result := PyTupleOf(nil);
end;

{ ---- ForwardRef and get_type_hints ---- }

{ the module only if there is one }
function ForwardRefRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  M: TPyObj;
  ModuleRepr: string;
begin
  ModuleRepr := '';
  M := PyGetAttr(Args[0], '__forward_module__');
  if not IsNone(M) then
    ModuleRepr := ', module=' + PyRepr(M);
  Result := PyStr('ForwardRef(' + PyRepr(PyGetAttr(Args[0],
    '__forward_arg__')) + ModuleRepr + ')');
end;

function ForwardRefNew(const Arg: string; IsArgument: Boolean;
  Module: TPyObj; IsClass: Boolean): TPyObj;
begin
  { only the syntax is checked now }
  try
    { *Ts is no expression of its own, but (*Ts,) is }
    if Copy(Arg, 1, 1) = '*' then
      Ast.AstParse('(' + Arg + ',)', 'eval')
    else
      Ast.AstParse(Arg, 'eval');
  except
    on E: Exception do
      raise ESyntaxError.Create('Forward reference must be an ' +
        'expression -- got ' + PythonReprStr(Arg));
  end;
  Result := PyNewInstance(ForwardRefCls);
  NsSet(Result.Dict, '__forward_arg__', PyStr(Arg));
  NsSet(Result.Dict, '__forward_evaluated__', PyData(JsonBool(False)));
  NsSet(Result.Dict, '__forward_value__', PyNone);
  NsSet(Result.Dict, '__forward_is_argument__', PyData(JsonBool(IsArgument)));
  NsSet(Result.Dict, '__forward_is_class__', PyData(JsonBool(IsClass)));
  NsSet(Result.Dict, '__forward_module__', Module);
end;

type
  { type_params of _eval_type; ClassNs is the namespace of the class whose
    annotations they are, nil for a function }
  TEvalParams = record
    Params: TPyObjArray;
    ClassNs: TPyObj;
  end;

function EvalType(T, GlobalNs, LocalNs: TPyObj;
  const TP: TEvalParams): TPyObj; forward;

{ ForwardRef._evaluate }
{ the type that the text stands for }
function ForwardRefEvaluate(F, GlobalNs, LocalNs: TPyObj;
  const TP: TEvalParams): TPyObj;
var
  Arg, Name: string;
  V, P, Ns: TPyObj;
  I: Integer;
  IsClass: Boolean;
begin
  Arg := PyGetAttr(F, '__forward_arg__').Value.StringValue;
  { a module given with the reference wins }
  V := PyGetAttr(F, '__forward_module__');
  if IsStrObj(V) and (PyModule(V.Value.StringValue) <> nil) then
    GlobalNs := PyModule(V.Value.StringValue);
  IsClass := PyObjects.PyGetAttr(F, '__forward_is_class__').Value.BoolValue;
  { type parameters hide the names of the module, and are hidden by those
    of the class }
  if Length(TP.Params) > 0 then
  begin
    Ns := PyObjects.NewObj(okDict);
    if LocalNs <> nil then
      for I := 0 to High(LocalNs.Dict.Names) do
        PyObjects.NsSet(Ns.Dict, LocalNs.Dict.Names[I],
          LocalNs.Dict.Objs[I]);
    for P in TP.Params do
    begin
      Name := StrOf(PyObjects.PyGetAttr(P, '__name__'));
      if not IsClass or (TP.ClassNs = nil) or
        (PyObjects.NsIndex(TP.ClassNs.Dict, Name) < 0) then
        PyObjects.NsSet(Ns.Dict, Name, P);
    end;
    LocalNs := Ns;
  end;
  if Copy(Arg, 1, 1) = '*' then
    V := SeqItems(PyObjects.PyEvalIn('(' + Arg + ',)', GlobalNs, LocalNs))[0]
  else
    V := PyObjects.PyEvalIn(Arg, GlobalNs, LocalNs);
  V := TypeCheck(V, 'Forward references must evaluate to types.',
    PyObjects.PyGetAttr(F, '__forward_is_argument__').Value.BoolValue, IsClass);
  { the result can contain further references }
  Result := EvalType(V, GlobalNs, LocalNs, TP);
  { remembered, as in Python }
  NsSet(F.Dict, '__forward_value__', Result);
  NsSet(F.Dict, '__forward_evaluated__', PyData(JsonBool(True)));
end;

{ replaces all references within a type }
{ _eval_type }
function EvalType(T, GlobalNs, LocalNs: TPyObj;
  const TP: TEvalParams): TPyObj;
var
  Ev: TPyObjArray;
  I: Integer;
begin
  if IsForwardRef(T) then
    Exit(ForwardRefEvaluate(T, GlobalNs, LocalNs, TP));
  if IsGenericAliasT(T) or IsGA(T) or IsUnionType(T) then
  begin
    { list['X'] keeps its text until now }
    if IsGA(T) then
    begin
      Ev := Copy(T.Items);
      for I := 0 to High(Ev) do
        if IsStrObj(Ev[I]) then
          Ev[I] := ForwardRefNew(Ev[I].Value.StringValue, True, PyNone,
            False);
      { *tuple['X'] becomes Unpack[tuple[X]] }
      if T.Starred then
        T := UnpackOf(GANew(T.Func, Ev))
      else
        T := GANew(T.Func, Ev);
    end;
    Ev := nil;
    for I := 0 to High(T.Items) do
      PyObjects.AddObj(Ev, EvalType(T.Items[I], GlobalNs, LocalNs, TP));
    { nothing has changed: keep the object }
    if SeqEq(Ev, T.Items) then
      Exit(T);
    if IsGA(T) then
      Exit(GANew(T.Func, Ev));
    if IsUnionType(T) then
    begin
      { join them again, as members may be equal now }
      Result := Ev[0];
      for I := 1 to High(Ev) do
        Result := TypingOr(Result, Ev[I]);
      Exit;
    end;
    Exit(CopyWith(T, Ev));
  end;
  Result := T;
end;

{ _strip_annotations }
{ the type without Annotated, Required and NotRequired }
function StripAnnotations(T: TPyObj): TPyObj;
var
  Stripped: TPyObjArray;
  I: Integer;
begin
  if (T.Kind = okTyping) and (T.TypingForm = TF_ANNOTATED) then
    Exit(StripAnnotations(T.Func));
  if IsGenericAliasT(T) and ((T.Func = RequiredForm) or
    (T.Func = NotRequiredForm)) then
    Exit(StripAnnotations(T.Items[0]));
  if IsGenericAliasT(T) or IsGA(T) or IsUnionType(T) then
  begin
    Stripped := nil;
    for I := 0 to High(T.Items) do
      AddObj(Stripped, StripAnnotations(T.Items[I]));
    if SeqEq(Stripped, T.Items) then
      Exit(T);
    if IsGA(T) then
      Exit(GANew(T.Func, Stripped));
    if IsUnionType(T) then
    begin
      Result := Stripped[0];
      for I := 1 to High(Stripped) do
        Result := TypingOr(Result, Stripped[I]);
      Exit;
    end;
    Exit(CopyWith(T, Stripped));
  end;
  Result := T;
end;

{ a namespace of names of Prefer first, then of Other }
{ Prefer is written last, so its names win }
function MergedNs(const Prefer, Other: TPyNamespace): TPyObj;
var
  I: Integer;
begin
  Result := NewObj(okDict);
  for I := 0 to High(Other.Names) do
    NsSet(Result.Dict, Other.Names[I], Other.Objs[I]);
  for I := 0 to High(Prefer.Names) do
    NsSet(Result.Dict, Prefer.Names[I], Prefer.Objs[I]);
end;

{ the types of the annotations, with texts replaced by types }
function TyGetTypeHints(Obj: TPyObj; IncludeExtras: Boolean): TPyObj;
var
  Hints: TPyNamespace;
  Mro: TPyObjArray;
  I, J: Integer;
  Base, Ann, BaseGlobals, Locals, Value, M: TPyObj;
  TP: TEvalParams;
begin
  TyEnsure;
  Hints := Default(TPyNamespace);
  TP := Default(TEvalParams);
  { marked by no_type_check; a class can inherit the mark }
  if ((Obj.Kind = okClass) and
    PyObjects.MroLookup(Obj, '__no_type_check__', Ann)) or
    ((Obj.Kind = okFunction) and
    PyObjects.NsFind(Obj.Dict, '__no_type_check__', Ann)) or
    ((Obj.Kind = okMethod) and
    PyObjects.NsFind(Obj.Func.Dict, '__no_type_check__', Ann)) then
    Exit(PyObjects.PyDictOf(Hints));
  if Obj.Kind = okClass then
  begin
    Mro := ComputeMro(Obj);
    { from the oldest class on, so that later ones win }
    for I := High(Mro) downto 0 do
    begin
      Base := Mro[I];
      BaseGlobals := PyModule(Base.ModuleName);
      if not NsFind(Base.Dict, '__annotations__', Ann) or
        (Ann.Kind <> okDict) then
        Continue;
      { eval() looks into the module's globals first, then into the
        class's namespace }
      if BaseGlobals = nil then
        Locals := MergedNs(Default(TPyNamespace), Base.Dict)
      else
        Locals := MergedNs(BaseGlobals.Dict, Base.Dict);
      TP.Params := PyObjects.PyGetAttr(Base, '__type_params__').Items;
      TP.ClassNs := Base;
      for J := 0 to High(Ann.Dict.Names) do
      begin
        Value := Ann.Dict.Objs[J];
        { None means its type }
        if IsNone(Value) then
          Value := NoneTypeCls;
        if IsStrObj(Value) then
          Value := ForwardRefNew(Value.Value.StringValue, False, PyNone, True);
        PyObjects.NsSet(Hints, Ann.Dict.Names[J], EvalType(Value, BaseGlobals,
          Locals, TP));
      end;
    end;
  end
  { a function: names are looked up in its module }
  else if Obj.Kind in [okFunction, okMethod] then
  begin
    if Obj.Kind = okMethod then
      Obj := Obj.Func;
    M := PyModule(Obj.ModuleName);
    TP.Params := Obj.Params;
    Ann := Obj.Annotations;
    if Ann <> nil then
      for J := 0 to High(Ann.Dict.Names) do
      begin
        Value := Ann.Dict.Objs[J];
        if IsNone(Value) then
          Value := NoneTypeCls;
        if IsStrObj(Value) then
          Value := ForwardRefNew(Value.Value.StringValue, True, PyNone,
            False);
        PyObjects.NsSet(Hints, Ann.Dict.Names[J], EvalType(Value, M, nil, TP));
      end;
  end
  { the variables of a module }
  else if Obj.Kind = okModule then
  begin
    if NsFind(Obj.Dict, '__annotations__', Ann) and (Ann.Kind = okDict) then
      for J := 0 to High(Ann.Dict.Names) do
      begin
        Value := Ann.Dict.Objs[J];
        if IsNone(Value) then
          Value := NoneTypeCls;
        if IsStrObj(Value) then
          Value := ForwardRefNew(Value.Value.StringValue, False, PyNone,
            False);
        PyObjects.NsSet(Hints, Ann.Dict.Names[J],
          EvalType(Value, Obj, nil, TP));
      end;
  end
  else if Obj.Kind in [okBuiltin, okWrapperDescriptor, okMethodWrapper,
    okMethodDescriptor] then
    { Return empty annotations for something that _could_ have them. }
  else
    raise TyTypeErr(Format('%s is not a module, class, method, or function.',
      [PyRepr(Obj)]));
  { the data are left out by default }
  if not IncludeExtras then
    for J := 0 to High(Hints.Names) do
      Hints.Objs[J] := StripAnnotations(Hints.Objs[J]);
  Result := PyDictOf(Hints);
end;

{ ---- TypeVar ---- }

{ a keyword argument that is True; False if missing }
function KwBool(const Kwargs: TPyNamespace; const Name: string): Boolean;
var
  V: TPyObj;
begin
  Result := NsFind(Kwargs, Name, V) and (V.Kind = okData) and
    (V.Value.Kind = jkBool) and V.Value.BoolValue;
end;

{ the first argument is the class }
function TypeVarNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Bound, M: TPyObj;
  Constraints: TPyObjArray;
  Co, Contra, Infer: Boolean;
  I: Integer;
begin
  { the checks in the order of the C code }
  if Length(Args) < 2 then
    raise TyTypeErr('TypeVar() missing required argument ''name'' (pos 1)');
  if not IsStrObj(Args[1]) then
    raise TyTypeErr(Format('typevar() argument ''name'' must be str, not %s',
      [Args[1].TypeName]));
  for I := 0 to High(Kwargs.Names) do
    if not InStrs(['bound', 'covariant', 'contravariant', 'infer_variance'],
      Kwargs.Names[I]) then
      raise TyTypeErr(Format('TypeVar() got an unexpected keyword argument ' +
        '''%s''', [Kwargs.Names[I]]));
  Co := KwBool(Kwargs, 'covariant');
  Contra := KwBool(Kwargs, 'contravariant');
  Infer := KwBool(Kwargs, 'infer_variance');
  if Co and Contra then
    raise EPyValueError.Create('Bivariant types are not supported.');
  if Infer and (Co or Contra) then
    raise EPyValueError.Create('Variance cannot be specified with ' +
      'infer_variance.');
  if not NsFind(Kwargs, 'bound', Bound) then
    Bound := PyNone;
  if not IsNone(Bound) then
    Bound := TypeCheck(Bound, 'Bound must be a type.');
  { the types after the name }
  Constraints := Copy(Args, 2, MaxInt);
  if Length(Constraints) = 1 then
    raise TyTypeErr('A single constraint is not allowed');
  if (Length(Constraints) > 0) and not IsNone(Bound) then
    raise TyTypeErr('Constraints cannot be combined with bound=...');
  for I := 0 to High(Constraints) do
    Constraints[I] := TypeCheck(Constraints[I],
      'TypeVar(name, constraint, ...): constraints must be types.');
  Result := PyNewInstance(TypeVarCls);
  NsSet(Result.Dict, '__name__', Args[1]);
  NsSet(Result.Dict, '__bound__', Bound);
  NsSet(Result.Dict, '__constraints__', PyTupleOf(Constraints));
  NsSet(Result.Dict, '__covariant__', PyData(JsonBool(Co)));
  NsSet(Result.Dict, '__contravariant__', PyData(JsonBool(Contra)));
  NsSet(Result.Dict, '__infer_variance__', PyData(JsonBool(Infer)));
  { the module that makes the variable }
  M := PyCurrentModule;
  if M <> nil then
    NsSet(Result.Dict, '__module__', PyStr(M.Name))
  else
    NsSet(Result.Dict, '__module__', PyStr('typing'));
end;

function TypeVarRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  T: TPyObj;
  Prefix: string;
begin
  T := Args[0];
  { a sign for the variance }
  if PyGetAttr(T, '__infer_variance__').Value.BoolValue then
    Prefix := ''
  else if PyGetAttr(T, '__covariant__').Value.BoolValue then
    Prefix := '+'
  else if PyGetAttr(T, '__contravariant__').Value.BoolValue then
    Prefix := '-'
  else
    Prefix := '~';
  Result := PyStr(Prefix + PyGetAttr(T, '__name__').Value.StringValue);
end;

{ ---- NewType ---- }

{ a type of its own for the type checker only }
function NewTypeNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Name: string;
  M: TPyObj;
begin
  PyCheckArgs('NewType', Copy(Args, 1, MaxInt), Kwargs, ['name', 'tp'], 2,
    False);
  Name := StrOf(Args[1]);
  { a dotted name: only the last part }
  if Pos('.', Name) > 0 then
    Name := Copy(Name, LastDelimiter('.', Name) + 1, MaxInt);
  Result := PyNewInstance(Args[0]);
  NsSet(Result.Dict, '__qualname__', PyStr(Name));
  NsSet(Result.Dict, '__name__', PyStr(Name));
  NsSet(Result.Dict, '__supertype__', Args[2]);
  M := PyCurrentModule;
  if M <> nil then
    NsSet(Result.Dict, '__module__', PyStr(M.Name));
end;

function NewTypeRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyStr(StrOf(PyGetAttr(Args[0], '__module__')) + '.' +
    StrOf(PyGetAttr(Args[0], '__qualname__')));
end;

{ gives its argument back }
function NewTypeCall_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('__call__', Copy(Args, 1, MaxInt), Kwargs, ['x'], 1, False);
  Result := Args[1];
end;

{ ---- TypeAliasType ---- }

const
  { typealias_doc of Objects/typevarobject.c }
  TYPEALIAS_DOC =
    'Type alias.'#10#10 +
    'Type aliases are created through the type statement::'#10#10 +
    '    type Alias = int'#10#10 +
    'In this example, Alias and int will be treated equivalently by static'#10 +
    'type checkers.'#10#10 +
    'At runtime, Alias is an instance of TypeAliasType. The __name__'#10 +
    'attribute holds the name of the type alias. The value of the type ' +
    'alias'#10 +
    'is stored in the __value__ attribute. It is evaluated lazily, so the'#10 +
    'value is computed only if the attribute is accessed.'#10#10 +
    'Type aliases can also be generic::'#10#10 +
    '    type ListOrSet[T] = list[T] | set[T]'#10#10 +
    'In this case, the type parameters of the alias are stored in the'#10 +
    '__type_params__ attribute.'#10#10 +
    'See PEP 695 for more information.'#10;

{ An alias keeps its type parameters in Items, its __parameters__ in
  Params and its value in Func. For one of the statement type X = ...,
  Func is nil until the value is asked for: Node is the expression,
  CodeObj the module, SelfObj the class or the locals around it and
  Keywords the type parameters of the generic definitions around it. The
  type parameters of a def or class statement have an owner of the same
  shape. }

{ the evaluation of an expression of the statement, in the scope of the
  type parameters }
function EvalLazily(const Node: TJsonValue; Owner: TPyObj;
  const TypeParams: TPyObjArray): TPyObj;
var
  Scope, P: TPyObj;
  I: Integer;
begin
  Scope := PyObjects.NewObj(okDict);
  for I := 0 to High(Owner.Keywords.Names) do
    PyObjects.NsSet(Scope.Dict, Owner.Keywords.Names[I],
      Owner.Keywords.Objs[I]);
  for P in TypeParams do
    PyObjects.NsSet(Scope.Dict, StrOf(PyObjects.PyGetAttr(P, '__name__')),
      P);
  { the names of the class around the statement, as they are now, hide
    the type parameters (CPython looks there first) }
  if Owner.SelfObj <> nil then
    for I := 0 to High(Owner.SelfObj.Dict.Names) do
      PyObjects.NsSet(Scope.Dict, Owner.SelfObj.Dict.Names[I],
        Owner.SelfObj.Dict.Objs[I]);
  Result := PyObjects.PyEvalNodeIn(Node, Owner.CodeObj, Scope);
end;

function TypeAliasValue_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObj;
begin
  A := Args[0];
  { evaluated once; after an error, again at the next access }
  if A.Func = nil then
    A.Func := EvalLazily(A.Node, A, A.Items);
  Result := A.Func;
end;

function TypeAliasName_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyObjects.PyStr(Args[0].Name);
end;

function TypeAliasTypeParams_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyObjects.PyTupleOf(Args[0].Items);
end;

function TypeAliasParameters_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyObjects.PyTupleOf(Args[0].Params);
end;

{ the type parameters of an alias; in its __parameters__, a TypeVarTuple
  is unpacked (unpack_typevartuples) }
procedure SetTypeParams(Alias: TPyObj; const TypeParams: TPyObjArray);
var
  P: TPyObj;
begin
  Alias.Items := Copy(TypeParams);
  Alias.Params := nil;
  for P in TypeParams do
    if IsTypeVarTuple(P) then
      PyObjects.AddObj(Alias.Params, SpecialFormGetItem(UnpackForm, P))
    else
      PyObjects.AddObj(Alias.Params, P);
end;

{ make_typealias: the alias without its value }
function TypeAliasMake(const Name: string; const TypeParams: TPyObjArray;
  Module: TPyObj): TPyObj;
begin
  Result := PyObjects.PyNewInstance(TypeAliasTypeCls);
  { X[...] and what looks for __parameters__ then find it }
  Result.TypingForm := TF_TYPEALIAS;
  Result.Name := Name;
  SetTypeParams(Result, TypeParams);
  if Module <> nil then
    PyObjects.NsSet(Result.Dict, '__module__',
      PyObjects.PyStr(Module.Name));
end;

{ TypeAliasType(name, value, *, type_params=()): the checks that
  Argument Clinic makes, in its order }
function TypeAliasNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
const
  NAMES: array[0..1] of string = ('name', 'value');
var
  Vals: array[0..1] of TPyObj;
  Params: TPyObj;
  TypeParams: TPyObjArray;
  N, I: Integer;
  S: string;
begin
  { Args[0] is the class }
  N := Length(Args) - 1;
  if N + Length(Kwargs.Names) > 3 then
  begin
    S := '';
    if N = 0 then
      S := 'keyword ';
    raise TyTypeErr(Format('typealias() takes at most 3 %sarguments ' +
      '(%d given)', [S, N + Length(Kwargs.Names)]));
  end;
  if N > 2 then
    raise TyTypeErr(Format('typealias() takes exactly 2 positional ' +
      'arguments (%d given)', [N]));
  for I := 0 to 1 do
    if I < N then
      Vals[I] := Args[I + 1]
    else if not PyObjects.NsFind(Kwargs, NAMES[I], Vals[I]) then
      raise TyTypeErr(Format('typealias() missing required argument ' +
        '''%s'' (pos %d)', [NAMES[I], I + 1]));
  { a keyword for what was given by position, or one it does not know }
  for I := 0 to N - 1 do
    if PyObjects.NsIndex(Kwargs, NAMES[I]) >= 0 then
      raise TyTypeErr(Format('argument for typealias() given by name ' +
        '(''%s'') and position (%d)', [NAMES[I], I + 1]));
  for S in Kwargs.Names do
    if not PyObjects.InStrs(['name', 'value', 'type_params'], S) then
      raise TyTypeErr(Format('''%s'' is an invalid keyword argument for ' +
        'typealias()', [S]));
  if not PyObjects.IsStrObj(Vals[0]) then
    raise TyTypeErr(Format('typealias() argument ''name'' must be str, ' +
      'not %s', [PyObjects.PyTpName(PyObjects.PyTypeOf(Vals[0]))]));
  TypeParams := nil;
  if PyObjects.NsFind(Kwargs, 'type_params', Params) then
  begin
    if not IsTupleObj(Params) then
      raise TyTypeErr('type_params must be a tuple');
    TypeParams := SeqItems(Params);
  end;
  Result := TypeAliasMake(StrOf(Vals[0]), TypeParams,
    PyObjects.PyCurrentModule);
  Result.Func := Vals[1];
end;

function ParamSpecNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj; forward;
function TypeVarTupleNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj; forward;

{ the variable of a type parameter list, such as T: int }
function TypeParamNew(const Node: TJsonValue; Alias: TPyObj): TPyObj;
var
  Kind, Name: string;
  Kw: TPyNamespace;
begin
  Kind := Ast.AstNodeType(Node);
  Name := Ast.AstGetField(Node, 'name').StringValue;
  Kw := Default(TPyNamespace);
  { the others find their variance out for themselves }
  if Kind <> 'TypeVarTuple' then
    PyObjects.NsSet(Kw, 'infer_variance', PyObjects.PyData(
      Json.JsonBool(True)));
  if Kind = 'TypeVarTuple' then
    Result := TypeVarTupleNew_(TPyObjArray.Create(TypeVarTupleCls,
      PyObjects.PyStr(Name)), Kw)
  else if Kind = 'ParamSpec' then
    Result := ParamSpecNew_(TPyObjArray.Create(ParamSpecCls,
      PyObjects.PyStr(Name)), Kw)
  else
  begin
    Result := TypeVarNew_(TPyObjArray.Create(TypeVarCls,
      PyObjects.PyStr(Name)), Kw);
    { a bound is evaluated when it is asked for }
    if Ast.AstGetField(Node, 'bound').Kind <> jkNull then
    begin
      PyObjects.NsDelete(Result.Dict, '__bound__');
      PyObjects.NsDelete(Result.Dict, '__constraints__');
      Result.Node := Ast.AstGetField(Node, 'bound');
      Result.CodeObj := Alias;
    end;
  end;
  PyObjects.NsSet(Result.Dict, '__module__', PyObjects.PyStr('typing'));
end;

{ __bound__ and __constraints__ of such a variable: (int, str) after the
  colon stands for constraints, anything else is the bound }
procedure EvalBound(T: TPyObj);
var
  V, Bound, Constraints: TPyObj;
begin
  V := EvalLazily(T.Node, T.CodeObj, T.CodeObj.Items);
  Bound := PyObjects.PyNone;
  Constraints := PyObjects.PyTupleOf(nil);
  if Ast.AstNodeType(T.Node) = 'Tuple' then
    Constraints := V
  else
    Bound := V;
  PyObjects.NsSet(T.Dict, '__bound__', Bound);
  PyObjects.NsSet(T.Dict, '__constraints__', Constraints);
end;

function TypeVarBound_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  EvalBound(Args[0]);
  PyObjects.NsFind(Args[0].Dict, '__bound__', Result);
end;

function TypeVarConstraints_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  EvalBound(Args[0]);
  PyObjects.NsFind(Args[0].Dict, '__constraints__', Result);
end;

{ the statement type X[T] = ... }
function TypingTypeAlias(const Node: TJsonValue;
  Globals, Local: TPyObj; const Outer: TPyNamespace): TPyObj;
var
  Params: TJsonValue;
  Vars: TPyObjArray;
  I: Integer;
  Name: string;
begin
  TyEnsure;
  Name := Ast.AstGetField(Ast.AstGetField(Node, 'name'), 'id').StringValue;
  { the variables need the alias, for the scope of their bounds }
  Result := TypeAliasMake(Name, nil, Globals);
  Params := Ast.AstGetField(Node, 'type_params');
  Vars := nil;
  for I := 0 to High(Params.Items) do
    PyObjects.AddObj(Vars, TypeParamNew(Params.Items[I], Result));
  SetTypeParams(Result, Vars);
  Result.Node := Ast.AstGetField(Node, 'value');
  Result.CodeObj := Globals;
  Result.SelfObj := Local;
  Result.Keywords := Outer;
end;

{ the type parameters of def f[T] and class C[T] }
function TypingTypeParams(const Params: TJsonValue;
  Globals, Local: TPyObj; const Outer: TPyNamespace): TPyObjArray;
var
  Owner: TPyObj;
  I: Integer;
begin
  TyEnsure;
  Result := nil;
  { only the bounds ask for it }
  Owner := PyObjects.NewObj(okDict);
  Owner.CodeObj := Globals;
  Owner.SelfObj := Local;
  Owner.Keywords := Outer;
  for I := 0 to High(Params.Items) do
    PyObjects.AddObj(Result, TypeParamNew(Params.Items[I], Owner));
  Owner.Items := Result;
end;

{ the base Generic[T] of class C[T] (_Py_subscript_generic) }
function TypingGenericBase(const Params: TPyObjArray): TPyObj;
var
  Unpacked: TPyObjArray;
  P: TPyObj;
begin
  Unpacked := nil;
  for P in Params do
    if IsTypeVarTuple(P) then
      PyObjects.AddObj(Unpacked, SpecialFormGetItem(UnpackForm, P))
    else
      PyObjects.AddObj(Unpacked, P);
  Result := GenericAliasNew(GenericCls, Unpacked, '');
end;

{ an attribute of a C class whose getter is Func }
procedure SetGetter(Cls: TPyObj; const Name: string; Func: TPyNativeFunc);
var
  D: TPyObj;
begin
  D := PyObjects.NewObj(okGetSetDescriptor);
  D.Name := Name;
  D.QualName := Cls.Name + '.' + Name;
  D.ModuleName := 'typing';
  D.Cls := Cls;
  D.Native := Func;
  PyObjects.NsSet(Cls.Dict, Name, D);
end;

{ ---- the natives of the module ---- }

function GenericClassGetItem_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := GenericClassGetItem(Args[0], Args[1]);
end;

function GenericInitSubclass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  GenericInitSubclass(Args[0]);
  Result := PyNone;
end;

{ at least the type and one more argument }
function AnnotatedClassGetItem_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Params: TPyObjArray;
  Origin: TPyObj;
begin
  { Annotated.__class_getitem__ }
  if not IsTupleObj(Args[1]) or (Length(SeqItems(Args[1])) < 2) then
    raise TyTypeErr('Annotated[...] should be used with at least two ' +
      'arguments (a type and an annotation).');
  Params := SeqItems(Args[1]);
  Origin := TypeCheck(Params[0], 'Annotated[t, ...]: t must be a type.',
    True, True);
  Result := AnnotatedNew(Origin, Copy(Params, 1, MaxInt));
end;

{ the functions with _ are called by the model with Python arguments }
function GetOrigin_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('get_origin', Args, Kwargs, ['tp'], 1, False);
  Result := TyGetOrigin(Args[0]);
end;

function GetArgs_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('get_args', Args, Kwargs, ['tp'], 1, False);
  Result := TyGetArgs(Args[0]);
end;

function GetTypeHints_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Extras: Boolean;
  Kw: TPyNamespace;
  I: Integer;
begin
  { taken out, as only this keyword is known here }
  Extras := KwBool(Kwargs, 'include_extras');
  Kw := Default(TPyNamespace);
  for I := 0 to High(Kwargs.Names) do
    if Kwargs.Names[I] <> 'include_extras' then
      NsSet(Kw, Kwargs.Names[I], Kwargs.Objs[I]);
  PyCheckArgs('get_type_hints', Args, Kw, ['obj', 'globalns', 'localns',
    'include_extras'], 1, False);
  if (Length(Args) > 1) and not IsNone(Args[1]) or
    (Length(Args) > 2) and not IsNone(Args[2]) then
    raise TyModelErr('the model takes no globalns or localns');
  if Length(Args) > 3 then
    Extras := (Args[3].Kind = okData) and (Args[3].Value.Kind = jkBool) and
      Args[3].Value.BoolValue;
  Result := TyGetTypeHints(Args[0], Extras);
end;

{ no check, as in Python }
function Cast_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('cast', Args, Kwargs, ['typ', 'val'], 2, False);
  Result := Args[1];
end;

function AssertType_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('assert_type', Args, Kwargs, ['val', 'typ'], 2, False);
  Result := Args[0];
end;

{ the mark is for tools only }
function Final_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('final', Args, Kwargs, ['f'], 1, False);
  if Args[0].Kind in [okClass, okFunction] then
    NsSet(Args[0].Dict, '__final__', PyData(JsonBool(True)));
  Result := Args[0];
end;

{ also a mark only }
function Override_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.PyCheckArgs('override', Args, Kwargs, ['method'], 1, False);
  { not for the built-in classes and functions }
  if (Args[0].Kind in [okClass, okFunction]) and not Args[0].Builtin then
    PyObjects.NsSet(Args[0].Dict, '__override__',
      PyObjects.PyData(Json.JsonBool(True)));
  Result := Args[0];
end;

{ the functions and classes that were defined in Cls itself, and Cls }
procedure NoTypeCheckClass(Cls: TPyObj);
var
  K, Obj, F: TPyObj;
  I: Integer;
begin
  for K in PyObjects.ComputeMro(Cls) do
    for I := 0 to High(K.Dict.Names) do
    begin
      { hidden by a class earlier in the row }
      if not PyObjects.MroLookup(Cls, K.Dict.Names[I], Obj) or
        (Obj <> K.Dict.Objs[I]) then
        Continue;
      F := Obj;
      if Obj.Kind in [okStaticMethod, okClassMethod] then
        F := Obj.Func;
      if not (F.Kind in [okClass, okFunction]) or
        (F.QualName <> Cls.QualName + '.' + F.Name) or
        (F.ModuleName <> Cls.ModuleName) then
        Continue;
      if F.Kind = okFunction then
        PyObjects.NsSet(F.Dict, '__no_type_check__',
          PyObjects.PyData(Json.JsonBool(True)))
      else
        NoTypeCheckClass(F);
    end;
  if not Cls.Builtin then
    PyObjects.NsSet(Cls.Dict, '__no_type_check__',
      PyObjects.PyData(Json.JsonBool(True)));
end;

{ get_type_hints then finds no hints in Args[0] }
function NoTypeCheck_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.PyCheckArgs('no_type_check', Args, Kwargs, ['arg'], 1, False);
  Result := Args[0];
  if Result.Kind = okClass then
    NoTypeCheckClass(Result)
  else if Result.Kind = okFunction then
    PyObjects.NsSet(Result.Dict, '__no_type_check__',
      PyObjects.PyData(Json.JsonBool(True)))
  else
    raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
      '''__no_type_check__''', [Result.TypeName]);
end;

{ the function that no_type_check_decorator makes: Args[0] is the
  decorator it wraps }
function WrappedDecorator_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := NoTypeCheck_(TPyObjArray.Create(PyObjects.PyCall(Args[0],
    Copy(Args, 1, MaxInt), Kwargs)), Default(TPyNamespace));
end;

{ a decorator that does what Args[0] does and then no_type_check }
function NoTypeCheckDecorator_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.PyCheckArgs('no_type_check_decorator', Args, Kwargs,
    ['decorator'], 1, False);
  Result := PyObjects.PyMakeNative(
    'def wrapped_decorator(*args, **kwds):' + #10 + '    pass' + #10, TyMod,
    'no_type_check_decorator.<locals>.', @WrappedDecorator_);
  { functools.wraps }
  PyObjects.PyUpdateWrapper(Result, Args[0]);
  Result.SelfObj := Args[0];
end;

{ the function that dataclass_transform makes: Args[0] is the dict it
  leaves on the class or function }
function DataclassDecorator_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.PyCheckArgs('dataclass_transform.<locals>.decorator',
    Copy(Args, 1, MaxInt), Kwargs, ['cls_or_fn'], 1, False);
  Result := Args[1];
  if (Result.Kind = okClass) and Result.Builtin then
    raise TyTypeErr(Format('cannot set ''__dataclass_transform__'' ' +
      'attribute of immutable type ''%s''', [PyObjects.PyTpName(Result)]));
  if not (Result.Kind in [okClass, okFunction]) then
    raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
      '''__dataclass_transform__''', [Result.TypeName]);
  { a dict of its own for each use of the decorator }
  PyObjects.NsSet(Result.Dict, '__dataclass_transform__',
    PyObjects.PyDictOf(Args[0].Dict));
end;

{ marks what gives classes the behaviour of a dataclass }
function DataclassTransform_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
const
  NAMES: array[0..4] of string = ('eq_default', 'order_default',
    'kw_only_default', 'frozen_default', 'field_specifiers');
var
  D, Rest: TPyNamespace;
  V: TPyObj;
  I: Integer;
  S: string;
begin
  { every parameter is for keywords only }
  if Length(Args) > 0 then
  begin
    S := 'was';
    if Length(Args) > 1 then
      S := 'were';
    raise TyTypeErr(Format('dataclass_transform() takes 0 positional ' +
      'arguments but %d %s given', [Length(Args), S]));
  end;
  D := Default(TPyNamespace);
  for I := 0 to High(NAMES) do
  begin
    { the defaults: True, False three times and an empty tuple }
    if not PyObjects.NsFind(Kwargs, NAMES[I], V) then
      if I = High(NAMES) then
        V := PyObjects.PyTupleOf(nil)
      else
        V := PyObjects.PyData(Json.JsonBool(I = 0));
    PyObjects.NsSet(D, NAMES[I], V);
  end;
  { what it does not know is kept too }
  Rest := Default(TPyNamespace);
  for I := 0 to High(Kwargs.Names) do
    if PyObjects.NsIndex(D, Kwargs.Names[I]) < 0 then
      PyObjects.NsSet(Rest, Kwargs.Names[I], Kwargs.Objs[I]);
  PyObjects.NsSet(D, 'kwargs', PyObjects.PyDictOf(Rest));
  Result := PyObjects.PyMakeNative(
    'def decorator(cls_or_fn):' + #10 + '    pass' + #10, TyMod,
    'dataclass_transform.<locals>.', @DataclassDecorator_);
  Result.SelfObj := PyObjects.PyDictOf(D);
end;

{ always an error, as the call should never be reached }
function AssertNever_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
const
  { _ASSERT_NEVER_REPR_MAX_LENGTH }
  MAX_LENGTH = 100;
var
  Value: string;
  I, Count: Integer;
begin
  PyObjects.PyCheckArgs('assert_never', Args, Kwargs, ['arg'], 1, False);
  Result := nil;
  Value := PyObjects.PyRepr(Args[0]);
  { count the code points: every byte that does not continue one }
  Count := 0;
  for I := 1 to Length(Value) do
    if (Ord(Value[I]) and $C0) <> $80 then
    begin
      Inc(Count);
      if Count > MAX_LENGTH then
      begin
        Value := Copy(Value, 1, I - 1) + '...';
        Break;
      end;
    end;
  raise EPyAssertionError.Create('Expected code to be unreachable, but ' +
    'got: ' + Value);
end;

{ says on standard error what the type is }
function RevealType_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyObjects.PyCheckArgs('reveal_type', Args, Kwargs, ['obj'], 1, False);
  WriteLn(StdErr, 'Runtime type is ' +
    StringX.PythonReprStr(PyObjects.PyTypeOf(Args[0]).Name));
  Result := Args[0];
end;

{ ---- the module ---- }

{ puts a Pascal function in the place of a def of the source }
{ the annotations and type parameters of the function Name of typing, from
  the head of its def }
procedure Annotate(M: TPyObj; const Name, Head: string);
var
  F, G: TPyObj;
begin
  PyObjects.NsFind(M.Dict, Name, F);
  G := PyObjects.PyExecDef('def ' + Name + Head + ': pass', M, nil, '');
  F.Annotations := G.Annotations;
  F.Params := G.Params;
end;

procedure TySetNative(Owner: TPyObj; const Name: string;
  Func: TPyNativeFunc);
var
  F: TPyObj;
begin
  if not NsFind(Owner.Dict, Name, F) then
    raise TyModelErr(Format('no %s in %s', [Name, Owner.Name]));
  F.Native := Func;
end;

{ a form of typing with its name in the module }
function NewSpecialForm(M: TPyObj; const Name: string): TPyObj;
begin
  Result := NewObj(okTyping);
  Result.TypingForm := TF_SPECIAL;
  Result.Name := Name;
  Result.ModuleName := 'typing';
  Result.Text := 'typing.' + Name;
  NsSet(M.Dict, Name, Result);
end;

{ the number of arguments: -1 any, -2 as for Callable }
procedure NewSpecialGeneric(M: TPyObj; const Name: string; Origin: TPyObj;
  NParams: Integer);
var
  O: TPyObj;
begin
  O := NewObj(okTyping);
  O.TypingForm := TF_SPECIAL_GENERIC;
  O.Name := Name;
  O.ModuleName := 'typing';
  O.Func := Origin;
  O.ArgCount := NParams;
  O.Text := 'typing.' + Name;
  NsSet(M.Dict, Name, O);
end;

{ Def gives the name and the parameters }
function MethodNative(Cls: TPyObj; const Def: string;
  Func: TPyNativeFunc): TPyObj;
begin
  Result := PyMakeNative(Def, TyMod, Cls.QualName + '.', Func);
end;

procedure SetClassMethod(Cls: TPyObj; const Name, Def: string;
  Func: TPyNativeFunc);
var
  CM: TPyObj;
begin
  CM := NewObj(okClassMethod);
  CM.Func := MethodNative(Cls, Def, Func);
  NsSet(Cls.Dict, Name, CM);
end;

{ the same for a class that is C code: its class methods are descriptors
  without a signature }
procedure SetBuiltinClassMethod(Cls: TPyObj; const Name, Def: string;
  Func: TPyNativeFunc);
var
  D: TPyObj;
begin
  D := PyObjects.NewObj(okClassMethodDescriptor);
  D.Name := Name;
  D.QualName := Cls.Name + '.' + Name;
  D.Cls := Cls;
  D.Native := MethodNative(Cls, Def, Func).Native;
  PyObjects.NsSet(Cls.Dict, Name, D);
end;

procedure SetStaticMethod(Cls: TPyObj; const Name, Def: string;
  Func: TPyNativeFunc);
var
  SM: TPyObj;
begin
  SM := NewObj(okStaticMethod);
  SM.Func := MethodNative(Cls, Def, Func);
  NsSet(Cls.Dict, Name, SM);
end;

{ an empty class; the methods are added later }
function NewTypingClass(const Name: string; const Bases: TPyObjArray)
  : TPyObj;
begin
  Result := PyNewClass(Name, Bases, Default(TPyNamespace), 'typing', nil);
  NsSet(TyMod.Dict, Name, Result);
end;

{ a variable that the module itself has }
procedure NewTypeVar(M: TPyObj; const Name: string;
  const Constraints: TPyObjArray; Co, Contra: Boolean; Bound: TPyObj);
var
  T: TPyObj;
begin
  T := PyNewInstance(TypeVarCls);
  NsSet(T.Dict, '__name__', PyStr(Name));
  if Bound = nil then
    Bound := PyNone;
  NsSet(T.Dict, '__bound__', Bound);
  NsSet(T.Dict, '__constraints__', PyTupleOf(Constraints));
  NsSet(T.Dict, '__covariant__', PyData(JsonBool(Co)));
  NsSet(T.Dict, '__contravariant__', PyData(JsonBool(Contra)));
  NsSet(T.Dict, '__infer_variance__', PyData(JsonBool(False)));
  NsSet(T.Dict, '__module__', PyStr('typing'));
  NsSet(M.Dict, Name, T);
end;

{$I typing_classes.inc}

{ isinstance(Obj, Form) and issubclass(Obj, Form) for the forms that are
  no classes; False when Form is another object }
function TypingFormCheck(Obj, Form: TPyObj; IsInstance: Boolean;
  out Answer: Boolean): Boolean;
const
  FUNCS: array[Boolean] of string = ('issubclass()', 'isinstance()');
var
  Arg, Cls: TPyObj;
begin
  Answer := False;
  Result := True;
  if Form.TypingForm = TF_SPECIAL then
  begin
    { Any is a class: only its metaclass's __instancecheck__ raises }
    if (Form.Name = 'Any') and not IsInstance then
    begin
      if (Obj <> Form) and (Obj.Kind <> okClass) then
        raise TyTypeErr('issubclass() arg 1 must be a class');
      Answer := Obj = Form;
    end
    else
      raise TyTypeErr(Format('%s cannot be used with %s',
        [PyObjects.PyRepr(Form), FUNCS[IsInstance]]));
    Exit;
  end;
  if IsGA(Form) then
    raise TyTypeErr(FUNCS[IsInstance] + ' argument 2 cannot be a ' +
      'parameterized generic');
  Cls := Obj;
  if IsInstance then
    Cls := PyObjects.PyTypeOf(Obj);
  if (Form.Kind = okTyping) and (Form.TypingForm = TF_SPECIAL_GENERIC) then
  begin
    { List against Sequence: their origins }
    if (Cls.Kind = okTyping) and (Cls.TypingForm = TF_SPECIAL_GENERIC) then
      Cls := Cls.Func;
    if not IsGenericAliasT(Cls) then
    begin
      Answer := Abc.PyIsSubclass(Cls, Form.Func);
      Exit;
    end;
  end
  else if (Form.Kind = okTyping) and (Form.TypingForm = TF_UNION) or
    IsUnionType(Form) then
  begin
    for Arg in Form.Items do
      if IsUnionType(Form) and IsInstance and Abc.PyIsInstance(Obj, Arg) or
        not (IsUnionType(Form) and IsInstance) and
        Abc.PyIsSubclass(Cls, Arg) then
      begin
        Answer := True;
        Exit;
      end;
    Exit;
  end
  else if not IsGenericAliasT(Form) then
    Exit(False);
  raise TyTypeErr('Subscripted generics cannot be used with class and ' +
    'instance checks');
end;

{ the __subclasshook__ of a class of collections.abc: whether C has the
  methods (_check_methods); only for the class itself, not its subclasses }
function AbcHook_(const Args: TPyObjArray; const Kwargs: TPyNamespace)
  : TPyObj;
const
  METHODS: array[0..14, 0..1] of string = (
    ('Hashable', '__hash__'), ('Awaitable', '__await__'),
    ('Coroutine', '__await__ send throw close'),
    ('AsyncIterable', '__aiter__'),
    ('AsyncIterator', '__anext__ __aiter__'),
    ('AsyncGenerator', '__aiter__ __anext__ asend athrow aclose'),
    ('Iterable', '__iter__'), ('Iterator', '__iter__ __next__'),
    ('Reversible', '__reversed__ __iter__'),
    ('Generator', '__iter__ __next__ send throw close'),
    ('Sized', '__len__'), ('Container', '__contains__'),
    ('Collection', '__len__ __iter__ __contains__'),
    ('Buffer', '__buffer__'), ('Callable', '__call__'));
var
  I: Integer;
  Name: string;
  V: TPyObj;
begin
  Result := PyObjects.PyNotImplemented;
  if Args[0].ModuleName <> 'collections.abc' then
    Exit;
  for I := 0 to High(METHODS) do
    if METHODS[I, 0] = Args[0].Name then
    begin
      for Name in METHODS[I, 1].Split([' ']) do
        if not PyObjects.MroLookup(Args[1], Name, V) or
          PyObjects.IsNone(V) then
          Exit;
      Exit(PyObjects.PyData(Json.JsonBool(True)));
    end;
end;

{ classmethod(GenericAlias), the __class_getitem__ of a class }
function GaClassGetItem_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  TyEnsure;
  Result := GenericAliasOf(Args[0], Args[1]);
end;

{ the same for collections.abc.Callable: _CallableGenericAlias }
function CallableClassGetItem_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Items: TPyObjArray;
begin
  TyEnsure;
  if not IsTupleObj(Args[1]) or (Length(SeqItems(Args[1])) <> 2) then
    raise TyTypeErr('Callable must be used as Callable[[arg, ...], ' +
      'result].');
  Items := SeqItems(Args[1]);
  { its arguments and the result in one row }
  if IsTupleObj(Items[0]) or IsListObj(Items[0]) then
    Items := Concat(SeqItems(Items[0]), TPyObjArray.Create(Items[1]))
  else if not IsParamExpr(Items[0]) then
    raise TyTypeErr('Expected a list of types, an ellipsis, ParamSpec, ' +
      'or Concatenate. Got ' + PyObjects.PyRepr(Items[0]));
  Result := GANew(Args[0], Items);
end;

{ gives the class Name of the module M such a __class_getitem__; Func is
  nil for GenericAlias itself }
procedure SetGenericAlias(M: TPyObj; const Name: string;
  Func: TPyNativeFunc);
var
  CM, Cls: TPyObj;
begin
  Cls := PyObjects.PyGetAttr(M, Name);
  CM := PyObjects.NewObj(okClassMethod);
  CM.Func := PyObjects.PyKindClass('GenericAlias');
  if Func <> nil then
    CM.Func := PyObjects.PyMakeNative(
      'def _CallableGenericAlias(origin, args):'#10'    pass'#10, M, '',
      Func)
  { the TypesX unit gives it a constructor too }
  else if not Assigned(CM.Func.Native) then
    CM.Func.Native := @GaClassGetItem_;
  PyObjects.NsSet(Cls.Dict, '__class_getitem__', CM);
end;

{ called when the source of collections.abc has been run }
procedure AbcAfterLoad(M: TPyObj);
const
  { the types that have no name in the builtins }
  KINDS: array[0..3, 0..1] of string = (('Coroutine', 'coroutine'),
    ('AsyncGenerator', 'async_generator'), ('Generator', 'generator'),
    ('Mapping', 'mappingproxy'));
  GENERICS: array[0..4] of string = ('Awaitable', 'AsyncIterable',
    'Iterable', 'Container', 'MappingView');
var
  I: Integer;
  Hook: TPyObj;
begin
  for I := 0 to High(M.Dict.Objs) do
    if (M.Dict.Objs[I].Kind = okClass) and
      PyObjects.NsFind(M.Dict.Objs[I].Dict, '__subclasshook__', Hook) then
      Hook.Func.Native := @AbcHook_;
  for I := 0 to High(GENERICS) do
    SetGenericAlias(M, GENERICS[I], nil);
  SetGenericAlias(M, 'Callable', @CallableClassGetItem_);
  { these call the hooks }
  PyObjects.PyExecIn(COLLECTIONS_ABC_REGISTER, M);
  for I := 0 to High(KINDS) do
    Abc.AbcRegister(PyObjects.PyGetAttr(M, KINDS[I, 0]),
      PyObjects.PyKindClass(KINDS[I, 1]));
end;

{ the classes in C that the module M has }
procedure AddCClasses(M: TPyObj);
var
  Row: TCClassRow;
  Cls: TPyObj;
  P: Integer;
begin
  Cls := nil;
  for Row in C_CLASS_ROWS do
    if Row.Kind = 'class' then
    begin
      Cls := nil;
      if Row.Module = M.Name then
        Cls := PyObjects.PyAddCClass(M, Row.Path, Row.TextSig,
          PyObjects.PyGetAttr(PyObjects.PyBuiltins, Row.Base));
    end
    else if Cls <> nil then
    begin
      P := Pos('.', Row.Path);
      if Copy(Row.Path, P + 1, MaxInt) = '__doc__' then
        PyObjects.PySetClassDoc(Cls, PyObjects.PyStr(Row.TextSig))
      else
        PyObjects.PyAddCMember(Cls, Copy(Row.Path, P + 1, MaxInt), Row.Kind,
          Row.TextSig);
    end;
end;

procedure CollectionsAfterLoad(M: TPyObj);
begin
  AddCClasses(M);
  PyObjects.PyExecIn('MutableSequence.register(deque)', M);
end;

{ __subclasshook__ of the two classes of contextlib }
function ContextHook_(const Args: TPyObjArray; const Kwargs: TPyNamespace)
  : TPyObj;
var
  Names: array[0..1] of string;
  Name: string;
  V: TPyObj;
begin
  Result := PyObjects.PyNotImplemented;
  if Args[0].ModuleName <> 'contextlib' then
    Exit;
  Names[0] := '__enter__';
  Names[1] := '__exit__';
  if Args[0].Name = 'AbstractAsyncContextManager' then
  begin
    Names[0] := '__aenter__';
    Names[1] := '__aexit__';
  end;
  for Name in Names do
    if not PyObjects.MroLookup(Args[1], Name, V) or
      PyObjects.IsNone(V) then
      Exit;
  Result := PyObjects.PyData(Json.JsonBool(True));
end;

procedure ContextlibAfterLoad(M: TPyObj);
var
  I: Integer;
  Hook: TPyObj;
begin
  for I := 0 to High(M.Dict.Objs) do
    if (M.Dict.Objs[I].Kind = okClass) and
      PyObjects.NsFind(M.Dict.Objs[I].Dict, '__subclasshook__', Hook) then
      Hook.Func.Native := @ContextHook_;
  SetGenericAlias(M, 'AbstractContextManager', nil);
  SetGenericAlias(M, 'AbstractAsyncContextManager', nil);
end;

{ called when the source of the module has been run }
procedure TypingAfterLoad(M: TPyObj);
var
  Abc, B, Other: TPyObj;
  ABCMeta, Check: TPyObj;
  Ns: TPyNamespace;
begin
  TyMod := M;
  TyGeneration := PyObjectsGeneration;
  B := PyBuiltins;
  Abc := PyModule('collections.abc');
  CallableAbc := PyGetAttr(Abc, 'Callable');
  TupleCls := PyObjects.PyGetAttr(B, 'tuple');
  { the special forms }
  AnyForm := NewSpecialForm(M, 'Any');
  UnionForm := NewSpecialForm(M, 'Union');
  OptionalForm := NewSpecialForm(M, 'Optional');
  ClassVarForm := NewSpecialForm(M, 'ClassVar');
  FinalForm := NewSpecialForm(M, 'Final');
  LiteralForm := NewSpecialForm(M, 'Literal');
  NoReturnForm := NewSpecialForm(M, 'NoReturn');
  NeverForm := NewSpecialForm(M, 'Never');
  SelfForm := NewSpecialForm(M, 'Self');
  LiteralStringForm := NewSpecialForm(M, 'LiteralString');
  TypeAliasForm := NewSpecialForm(M, 'TypeAlias');
  TypeGuardForm := NewSpecialForm(M, 'TypeGuard');
  ConcatenateForm := NewSpecialForm(M, 'Concatenate');
  RequiredForm := NewSpecialForm(M, 'Required');
  NotRequiredForm := NewSpecialForm(M, 'NotRequired');
  UnpackForm := NewSpecialForm(M, 'Unpack');
  { the aliases of the built-in and collections.abc classes }
  NewSpecialGeneric(M, 'List', PyGetAttr(B, 'list'), 1);
  NewSpecialGeneric(M, 'Dict', PyGetAttr(B, 'dict'), 2);
  NewSpecialGeneric(M, 'Set', PyGetAttr(B, 'set'), 1);
  NewSpecialGeneric(M, 'FrozenSet', PyGetAttr(B, 'frozenset'), 1);
  NewSpecialGeneric(M, 'Type', PyGetAttr(B, 'type'), 1);
  NewSpecialGeneric(M, 'Tuple', PyGetAttr(B, 'tuple'), -1);
  NewSpecialGeneric(M, 'Callable', CallableAbc, -2);
  NewSpecialGeneric(M, 'Hashable', PyGetAttr(Abc, 'Hashable'), 0);
  NewSpecialGeneric(M, 'Sized', PyGetAttr(Abc, 'Sized'), 0);
  NewSpecialGeneric(M, 'Awaitable', PyGetAttr(Abc, 'Awaitable'), 1);
  NewSpecialGeneric(M, 'Coroutine', PyGetAttr(Abc, 'Coroutine'), 3);
  NewSpecialGeneric(M, 'AsyncIterable', PyGetAttr(Abc, 'AsyncIterable'), 1);
  NewSpecialGeneric(M, 'AsyncIterator', PyGetAttr(Abc, 'AsyncIterator'), 1);
  NewSpecialGeneric(M, 'Iterable', PyGetAttr(Abc, 'Iterable'), 1);
  NewSpecialGeneric(M, 'Iterator', PyGetAttr(Abc, 'Iterator'), 1);
  NewSpecialGeneric(M, 'Reversible', PyGetAttr(Abc, 'Reversible'), 1);
  NewSpecialGeneric(M, 'Container', PyGetAttr(Abc, 'Container'), 1);
  NewSpecialGeneric(M, 'Collection', PyGetAttr(Abc, 'Collection'), 1);
  NewSpecialGeneric(M, 'AbstractSet', PyGetAttr(Abc, 'Set'), 1);
  NewSpecialGeneric(M, 'MutableSet', PyGetAttr(Abc, 'MutableSet'), 1);
  NewSpecialGeneric(M, 'Mapping', PyGetAttr(Abc, 'Mapping'), 2);
  NewSpecialGeneric(M, 'MutableMapping', PyGetAttr(Abc, 'MutableMapping'), 2);
  NewSpecialGeneric(M, 'Sequence', PyGetAttr(Abc, 'Sequence'), 1);
  NewSpecialGeneric(M, 'MutableSequence', PyGetAttr(Abc, 'MutableSequence'),
    1);
  NewSpecialGeneric(M, 'MappingView', PyGetAttr(Abc, 'MappingView'), 1);
  NewSpecialGeneric(M, 'KeysView', PyGetAttr(Abc, 'KeysView'), 1);
  NewSpecialGeneric(M, 'ItemsView', PyGetAttr(Abc, 'ItemsView'), 2);
  NewSpecialGeneric(M, 'ValuesView', PyGetAttr(Abc, 'ValuesView'), 1);
  NewSpecialGeneric(M, 'Generator', PyGetAttr(Abc, 'Generator'), 3);
  NewSpecialGeneric(M, 'AsyncGenerator', PyGetAttr(Abc, 'AsyncGenerator'),
    2);
  NewSpecialGeneric(M, 'ByteString', PyObjects.PyGetAttr(Abc,
    'ByteString'), 0);
  { those of other modules }
  Other := PyObjects.PyModule('collections');
  NewSpecialGeneric(M, 'Deque', PyObjects.PyGetAttr(Other, 'deque'), 1);
  NewSpecialGeneric(M, 'DefaultDict', PyObjects.PyGetAttr(Other,
    'defaultdict'), 2);
  NewSpecialGeneric(M, 'OrderedDict', PyObjects.PyGetAttr(Other,
    'OrderedDict'), 2);
  NewSpecialGeneric(M, 'Counter', PyObjects.PyGetAttr(Other, 'Counter'),
    1);
  NewSpecialGeneric(M, 'ChainMap', PyObjects.PyGetAttr(Other, 'ChainMap'),
    2);
  Other := PyObjects.PyModule('contextlib');
  NewSpecialGeneric(M, 'ContextManager', PyObjects.PyGetAttr(Other,
    'AbstractContextManager'), 1);
  NewSpecialGeneric(M, 'AsyncContextManager', PyObjects.PyGetAttr(Other,
    'AbstractAsyncContextManager'), 1);
  Other := PyObjects.PyModule('re');
  NewSpecialGeneric(M, 'Pattern', PyObjects.PyGetAttr(Other, 'Pattern'),
    1);
  NewSpecialGeneric(M, 'Match', PyObjects.PyGetAttr(Other, 'Match'), 1);
  { the classes }
  GenericCls := NewTypingClass('Generic', nil);
  SetBuiltinClassMethod(GenericCls, '__class_getitem__',
    'def __class_getitem__(cls, params):' + #10 + '    pass' + #10,
    @GenericClassGetItem_);
  SetBuiltinClassMethod(GenericCls, '__init_subclass__',
    'def __init_subclass__(cls, *args, **kwargs):' + #10 + '    pass' + #10,
    @GenericInitSubclass_);
  { class _ProtocolMeta(ABCMeta) and class Protocol(Generic,
    metaclass=_ProtocolMeta) }
  ABCMeta := PyGetAttr(PyModule('abc'), 'ABCMeta');
  ProtocolMetaCls := NewTypingClass('_ProtocolMeta',
    TPyObjArray.Create(ABCMeta));
  NsSet(ProtocolMetaCls.Dict, '__instancecheck__', MethodNative(
    ProtocolMetaCls, 'def __instancecheck__(cls, instance):' + #10 +
    '    pass' + #10, @ProtocolMetaInstanceCheck_));
  NsSet(ProtocolMetaCls.Dict, '__subclasscheck__', MethodNative(
    ProtocolMetaCls, 'def __subclasscheck__(cls, other):' + #10 +
    '    pass' + #10, @ProtocolMetaSubclassCheck_));
  NoInitFunc := PyObjects.PyMakeNative('def _no_init_or_replace_init(' +
    'self, *args, **kwargs): pass', M, '', @NoInitOrReplaceInit_);
  PyObjects.NsSet(M.Dict, NoInitFunc.Name, NoInitFunc);
  Ns := Default(TPyNamespace);
  PyObjects.NsSet(Ns, '__slots__', PyObjects.PyTupleOf(nil));
  ProtocolCls := PyObjects.PyNewClass('Protocol',
    TPyObjArray.Create(GenericCls), Ns, 'typing', ProtocolMetaCls);
  NsSet(M.Dict, 'Protocol', ProtocolCls);
  NsSet(ProtocolCls.Dict, '_is_protocol', PyData(JsonBool(True)));
  NsSet(ProtocolCls.Dict, '_is_runtime_protocol', PyData(JsonBool(False)));
  SetClassMethod(ProtocolCls, '__init_subclass__',
    'def __init_subclass__(cls, *args, **kwargs):' + #10 + '    pass' + #10,
    @ProtocolInitSubclass_);
  { ParamSpec, ParamSpecArgs and ParamSpecKwargs }
  ParamSpecCls := NewTypingClass('ParamSpec', nil);
  SetStaticMethod(ParamSpecCls, '__new__',
    'def __new__(cls, name, *, bound=None, covariant=False, ' +
    'contravariant=False, infer_variance=False):' + #10 + '    pass' + #10,
    @ParamSpecNew_);
  NsSet(ParamSpecCls.Dict, '__repr__', MethodNative(ParamSpecCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @TypeVarRepr_));
  { C types of _typing: their tp_name is typing.ParamSpec }
  ParamSpecCls.Builtin := True;
  ParamSpecArgsCls := NewTypingClass('ParamSpecArgs', nil);
  ParamSpecArgsCls.Builtin := True;
  NsSet(ParamSpecArgsCls.Dict, '__repr__', MethodNative(ParamSpecArgsCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @ParamSpecArgsRepr_));
  ParamSpecKwargsCls := NewTypingClass('ParamSpecKwargs', nil);
  ParamSpecKwargsCls.Builtin := True;
  NsSet(ParamSpecKwargsCls.Dict, '__repr__', MethodNative(ParamSpecKwargsCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @ParamSpecArgsRepr_));
  { TypeVarTuple, a C type too }
  TypeVarTupleCls := NewTypingClass('TypeVarTuple', nil);
  TypeVarTupleCls.Builtin := True;
  SetStaticMethod(TypeVarTupleCls, '__new__',
    'def __new__(cls, name):' + #10 + '    pass' + #10, @TypeVarTupleNew_);
  PyObjects.NsSet(TypeVarTupleCls.Dict, '__repr__', MethodNative(
    TypeVarTupleCls, 'def __repr__(self):' + #10 + '    pass' + #10,
    @TypeVarTupleRepr_));
  { _TypedDictMeta, and _TypedDict = type.__new__(_TypedDictMeta,
    'TypedDict', (), the empty dict) }
  TypedDictMetaCls := PyNewClass('_TypedDictMeta', TPyObjArray.Create(
    PyTypeClass), Default(TPyNamespace), 'typing', nil);
  NsSet(M.Dict, '_TypedDictMeta', TypedDictMetaCls);
  SetStaticMethod(TypedDictMetaCls, '__new__',
    'def __new__(cls, name, bases, ns, total=True):' + #10 + '    pass' + #10,
    @TypedDictMetaNew_);
  SetStaticMethod(TypedDictMetaCls, '__call__',
    'def dict(*args, **kwargs):' + #10 + '    pass' + #10,
    @TypedDictMetaCall_);
  Check := MethodNative(TypedDictMetaCls,
    'def __subclasscheck__(cls, other):' + #10 + '    pass' + #10,
    @TypedDictMetaCheck_);
  NsSet(TypedDictMetaCls.Dict, '__subclasscheck__', Check);
  NsSet(TypedDictMetaCls.Dict, '__instancecheck__', Check);
  TypedDictBase := PyNewClass('TypedDict', nil, Default(TPyNamespace),
    'typing', TypedDictMetaCls);
  NsFind(M.Dict, 'TypedDict', TypedDictFn);
  { NamedTupleMeta, and _NamedTuple = type.__new__(NamedTupleMeta,
    'NamedTuple', (), the empty dict) }
  NamedTupleMetaCls := PyNewClass('NamedTupleMeta', TPyObjArray.Create(
    PyTypeClass), Default(TPyNamespace), 'typing', nil);
  NsSet(M.Dict, 'NamedTupleMeta', NamedTupleMetaCls);
  SetStaticMethod(NamedTupleMetaCls, '__new__',
    'def __new__(cls, typename, bases, ns):' + #10 + '    pass' + #10,
    @NamedTupleMetaNew_);
  NamedTupleBase := PyNewClass('NamedTuple', nil, Default(TPyNamespace),
    'typing', NamedTupleMetaCls);
  NsFind(M.Dict, 'NamedTuple', NamedTupleFn);
  { overload's registry }
  OverloadRegistry := PyDictOf(Default(TPyNamespace));
  NsFind(M.Dict, '_overload_dummy', OverloadDummy);
  TypeVarCls := NewTypingClass('TypeVar', nil);
  TypeVarCls.Builtin := True;
  SetStaticMethod(TypeVarCls, '__new__',
    'def __new__(cls, name, *constraints, bound=None, covariant=False, ' +
    'contravariant=False, infer_variance=False):' + #10 + '    pass' + #10,
    @TypeVarNew_);
  NsSet(TypeVarCls.Dict, '__repr__', MethodNative(TypeVarCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @TypeVarRepr_));
  ForwardRefCls := NewTypingClass('ForwardRef', nil);
  NsSet(ForwardRefCls.Dict, '__repr__', MethodNative(ForwardRefCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @ForwardRefRepr_));
  AnnotatedCls := NewTypingClass('Annotated', nil);
  SetClassMethod(AnnotatedCls, '__class_getitem__',
    'def __class_getitem__(cls, params):' + #10 + '    pass' + #10,
    @AnnotatedClassGetItem_);
  NewTypeCls := NewTypingClass('NewType', nil);
  SetStaticMethod(NewTypeCls, '__new__',
    'def __new__(cls, name, tp):' + #10 + '    pass' + #10, @NewTypeNew_);
  NsSet(NewTypeCls.Dict, '__repr__', MethodNative(NewTypeCls,
    'def __repr__(self):' + #10 + '    pass' + #10, @NewTypeRepr_));
  NsSet(NewTypeCls.Dict, '__call__', MethodNative(NewTypeCls,
    'def __call__(self, x):' + #10 + '    pass' + #10, @NewTypeCall_));
  { TypeAliasType, a C type }
  TypeAliasTypeCls := NewTypingClass('TypeAliasType', nil);
  TypeAliasTypeCls.Builtin := True;
  TypeAliasTypeCls.Doc := PyObjects.PyStr(TYPEALIAS_DOC);
  SetStaticMethod(TypeAliasTypeCls, '__new__',
    'def __new__(cls, name, value, *, type_params=()):' + #10 +
    '    pass' + #10, @TypeAliasNew_);
  PyObjects.NsSet(TypeAliasTypeCls.Dict, '__repr__', MethodNative(
    TypeAliasTypeCls, 'def __repr__(self):' + #10 + '    pass' + #10,
    @TypeAliasName_));
  SetGetter(TypeAliasTypeCls, '__name__', @TypeAliasName_);
  SetGetter(TypeAliasTypeCls, '__value__', @TypeAliasValue_);
  SetGetter(TypeAliasTypeCls, '__type_params__', @TypeAliasTypeParams_);
  SetGetter(TypeAliasTypeCls, '__parameters__', @TypeAliasParameters_);
  { for a variable of a type parameter list }
  SetGetter(TypeVarCls, '__bound__', @TypeVarBound_);
  SetGetter(TypeVarCls, '__constraints__', @TypeVarConstraints_);
  { types.UnionType }
  UnionTypeCls := PyKindClass('UnionType');
  NsSet(M.Dict, 'TYPE_CHECKING', PyData(JsonBool(False)));
  { Some unconstrained type variables, and AnyStr }
  NewTypeVar(M, 'T', nil, False, False, nil);
  NewTypeVar(M, 'KT', nil, False, False, nil);
  NewTypeVar(M, 'VT', nil, False, False, nil);
  NewTypeVar(M, 'T_co', nil, True, False, nil);
  NewTypeVar(M, 'V_co', nil, True, False, nil);
  NewTypeVar(M, 'VT_co', nil, True, False, nil);
  NewTypeVar(M, 'T_contra', nil, False, True, nil);
  NewTypeVar(M, 'CT_co', nil, True, False, PyGetAttr(B, 'type'));
  NewTypeVar(M, 'AnyStr', TPyObjArray.Create(PyGetAttr(B, 'bytes'),
    PyGetAttr(B, 'str')), False, False, nil);
  { the functions of typing.py written here }
  TySetNative(M, 'get_origin', @GetOrigin_);
  TySetNative(M, 'get_args', @GetArgs_);
  TySetNative(M, 'get_type_hints', @GetTypeHints_);
  TySetNative(M, 'cast', @Cast_);
  TySetNative(M, 'assert_type', @AssertType_);
  TySetNative(M, 'final', @Final_);
  TySetNative(M, 'override', @Override_);
  TySetNative(M, 'no_type_check', @NoTypeCheck_);
  TySetNative(M, 'no_type_check_decorator', @NoTypeCheckDecorator_);
  TySetNative(M, 'dataclass_transform', @DataclassTransform_);
  TySetNative(M, 'assert_never', @AssertNever_);
  TySetNative(M, 'reveal_type', @RevealType_);
  TySetNative(M, 'overload', @Overload_);
  TySetNative(M, 'get_overloads', @GetOverloads_);
  TySetNative(M, 'clear_overloads', @ClearOverloads_);
  TySetNative(M, '_overload_dummy', @OverloadDummy_);
  TySetNative(M, 'runtime_checkable', @RuntimeCheckable_);
  TySetNative(M, 'is_typeddict', @IsTypedDict_);
  TySetNative(M, 'NamedTuple', @NamedTuple_);
  TySetNative(M, 'TypedDict', @TypedDict_);
  { the types in the heads of the defs, now that the forms are there }
  PyObjects.PyExecIn(
    'class _IdentityCallable(Protocol):'#10 +
    '    def __call__[T](self, arg: T, /) -> T: ...'#10 +
    'type _Func = Callable[..., Any]'#10, M);
  Annotate(M, 'assert_never', '(arg: Never, /) -> Never');
  Annotate(M, 'reveal_type', '[T](obj: T, /) -> T');
  Annotate(M, 'override', '[F: _Func](method: F, /) -> F');
  Annotate(M, 'dataclass_transform', '(*, eq_default: bool = True, ' +
    'order_default: bool = False, kw_only_default: bool = False, ' +
    'frozen_default: bool = False, field_specifiers: ' +
    'tuple[type[Any] | Callable[..., Any], ...] = (), **kwargs: Any) -> ' +
    '_IdentityCallable');
  { the protocols and the classes of files }
  PyObjects.PyExecIn(TYPING_CLASSES_SOURCE, M);
end;

{ the Pascal API of the model half }

{ the functions that Pascal programs call }
function TypingGetOrigin(Tp: TPyObj): TPyObj;
begin
  Result := TyGetOrigin(Tp);
end;

function TypingGetArgs(Tp: TPyObj): TPyObj;
begin
  Result := TyGetArgs(Tp);
end;

function TypingGetTypeHints(Obj: TPyObj; IncludeExtras: Boolean): TPyObj;
begin
  Result := TyGetTypeHints(Obj, IncludeExtras);
end;

function TypingGenericAlias(Origin, Args: TPyObj): TPyObj;
begin
  TyEnsure;
  Result := GenericAliasOf(Origin, Args);
end;

function TypingEq(A, B: TPyObj): Boolean;
begin
  TyEnsure;
  Result := TyEq(A, B);
end;
