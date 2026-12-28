{ ---- typing's classes over the object model: ParamSpec, TypedDict,
  NamedTuple, the runtime checks of Protocol and overload ----

  Included by typing_model.inc, before the module is made. }

{ ---- helpers ---- }

function TyBool(B: Boolean): TPyObj;
begin
  Result := PyData(JsonBool(B));
end;

{ bool(O) of a value; objects are true }
function TyTruth(O: TPyObj): Boolean;
begin
  if O = nil then
    Exit(False);
  if O.Kind <> okData then
    Exit(True);
  case O.Value.Kind of
    jkNull: Result := False;
    jkBool: Result := O.Value.BoolValue;
    jkNumber: Result := O.Value.NumberValue <> 0;
    jkString: Result := O.Value.StringValue <> '';
    jkArray: Result := Length(O.Value.Items) > 0;
  else
    Result := True;
  end;
end;

{ a keyword argument or its default }
function KwGet(const Kwargs: TPyNamespace; const Name: string;
  Default: TPyObj): TPyObj;
begin
  if not NsFind(Kwargs, Name, Result) then
    Result := Default;
end;

{ _caller(): the name of the module that calls, or None }
function CallerModule: TPyObj;
var
  M: TPyObj;
begin
  M := PyCurrentModule;
  if M = nil then
    Result := PyNone
  else
    Result := PyStr(M.Name);
end;

procedure AddUnique(var A: TStringArray; const S: string);
begin
  if not InStrs(A, S) then
    AddStr(A, S);
end;

{ closes the gap; nothing happens if S is missing }
procedure RemoveStr(var A: TStringArray; const S: string);
var
  I, J: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
    begin
      for J := I to High(A) - 1 do
        A[J] := A[J + 1];
      SetLength(A, Length(A) - 1);
      Exit;
    end;
end;

{ setattr(Cls, Name, V) of a class }
{ these three are fields of the object, not in its dict }
procedure TySetAttr(Cls: TPyObj; const Name: string; V: TPyObj);
begin
  if Name = '__doc__' then
  begin
    if IsNone(V) then
      Cls.Doc := nil
    else
      PyObjects.PySetClassDoc(Cls, V);
  end
  else if Name = '__qualname__' then
    Cls.QualName := V.Value.StringValue
  else if Name = '__module__' then
    Cls.ModuleName := V.Value.StringValue
  else
    NsSet(Cls.Dict, Name, V);
end;

{ always a dict, also when the name is missing }
function DictOrEmpty(const NS: TPyNamespace; const Name: string): TPyObj;
begin
  if not NsFind(NS, Name, Result) or (Result.Kind <> okDict) then
    Result := PyDictOf(Default(TPyNamespace));
end;

{ the items of a dict of str keys: an okDict, or a dict of values }
function DictItemsOf(O: TPyObj): TPyNamespace;
var
  Keys, Values: TJsonValue;
  I: Integer;
begin
  if O.Kind = okDict then
    Exit(O.Dict);
  { a dict that was written as a literal }
  if (O.Kind <> okData) or (JGet(O.Value, '_lit').StringValue <> 'dict') then
    raise TyModelErr('the model needs a dict of str keys here');
  Keys := JGet(O.Value, 'keys');
  Values := JGet(O.Value, 'values');
  Result := Default(TPyNamespace);
  for I := 0 to High(Keys.Items) do
  begin
    if Keys.Items[I].Kind <> jkString then
      raise TyModelErr('the model needs a dict of str keys here');
    NsSet(Result, Keys.Items[I].StringValue, PyData(Values.Items[I]));
  end;
end;

{ a list is a tuple with a mark }
function PyListOf(const Items: TPyObjArray): TPyObj;
begin
  Result := PyTupleOf(Items);
  Result.IsList := True;
end;

{ ---- ParamSpec ---- }

function ParamSpecNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Bound, M, A: TPyObj;
  Co, Contra, Infer: Boolean;
  I: Integer;
begin
  { the messages of the C code }
  if Length(Args) < 2 then
    raise TyTypeErr('paramspec() missing required argument ''name'' (pos 1)');
  if Length(Args) > 2 then
    raise TyTypeErr(Format('paramspec() takes exactly 1 positional ' +
      'argument (%d given)', [Length(Args) - 1]));
  if not IsStrObj(Args[1]) then
    raise TyTypeErr(Format('paramspec() argument ''name'' must be str, ' +
      'not %s', [Args[1].TypeName]));
  for I := 0 to High(Kwargs.Names) do
    if not InStrs(['bound', 'covariant', 'contravariant', 'infer_variance'],
      Kwargs.Names[I]) then
      raise TyTypeErr(Format('''%s'' is an invalid keyword argument for ' +
        'paramspec()', [Kwargs.Names[I]]));
  Co := KwBool(Kwargs, 'covariant');
  Contra := KwBool(Kwargs, 'contravariant');
  Infer := KwBool(Kwargs, 'infer_variance');
  if Co and Contra then
    raise EPyValueError.Create('Bivariant types are not supported.');
  if Infer and (Co or Contra) then
    raise EPyValueError.Create('Variance cannot be specified with ' +
      'infer_variance.');
  { bound defaults to None, which type_check makes NoneType }
  Bound := TypeCheck(KwGet(Kwargs, 'bound', PyNone), 'Bound must be a type.');
  { the object with its attributes }
  Result := PyNewInstance(ParamSpecCls);
  NsSet(Result.Dict, '__name__', Args[1]);
  NsSet(Result.Dict, '__bound__', Bound);
  NsSet(Result.Dict, '__covariant__', TyBool(Co));
  NsSet(Result.Dict, '__contravariant__', TyBool(Contra));
  NsSet(Result.Dict, '__infer_variance__', TyBool(Infer));
  M := PyCurrentModule;
  if M <> nil then
    NsSet(Result.Dict, '__module__', PyStr(M.Name))
  else
    NsSet(Result.Dict, '__module__', PyStr('typing'));
  { P.args and P.kwargs know where they come from }
  A := PyNewInstance(ParamSpecArgsCls);
  NsSet(A.Dict, '__origin__', Result);
  NsSet(Result.Dict, 'args', A);
  A := PyNewInstance(ParamSpecKwargsCls);
  NsSet(A.Dict, '__origin__', Result);
  NsSet(Result.Dict, 'kwargs', A);
end;

function ParamSpecArgsRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Origin: TPyObj;
begin
  Origin := PyGetAttr(Args[0], '__origin__');
  if Args[0].Cls = ParamSpecArgsCls then
    Result := PyStr(PyGetAttr(Origin, '__name__').Value.StringValue + '.args')
  else
    Result := PyStr(PyGetAttr(Origin, '__name__').Value.StringValue +
      '.kwargs');
end;

{ ---- TypeVarTuple ---- }

{ the first argument is the class }
function TypeVarTupleNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  M: TPyObj;
  N: Integer;
  Name: TPyObj;
begin
  { the messages of the C code, which counts the keywords too }
  N := Length(Args) - 1 + Length(Kwargs.Names);
  if N > 1 then
    raise TyTypeErr(Format('typevartuple() takes at most 1 argument (%d ' +
      'given)', [N]));
  if Length(Args) > 1 then
    Name := Args[1]
  else
    Name := KwGet(Kwargs, 'name', nil);
  if Name = nil then
    raise TyTypeErr('typevartuple() missing required argument ''name'' ' +
      '(pos 1)');
  if not PyObjects.IsStrObj(Name) then
    raise TyTypeErr(Format('typevartuple() argument ''name'' must be str, ' +
      'not %s', [Name.TypeName]));
  Result := PyObjects.PyNewInstance(TypeVarTupleCls);
  PyObjects.NsSet(Result.Dict, '__name__', Name);
  M := PyCurrentModule;
  if M <> nil then
    PyObjects.NsSet(Result.Dict, '__module__', PyObjects.PyStr(M.Name))
  else
    PyObjects.NsSet(Result.Dict, '__module__', PyObjects.PyStr('typing'));
end;

{ only the name, as it has no variance }
function TypeVarTupleRepr_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := PyObjects.PyGetAttr(Args[0], '__name__');
end;

{ ---- TypedDict ---- }

{ isinstance(O, _TypedDictMeta) }
function IsTypedDictType(O: TPyObj): Boolean;
begin
  Result := InObjs(ComputeMro(PyTypeOf(O)), TypedDictMetaCls);
end;

{ _TypedDictMeta.__new__(cls, name, bases, ns, total=True) }
function TypedDictMetaNew(const Name: string; const Bases: TPyObjArray;
  const NS: TPyNamespace; Total: Boolean): TPyObj;
const
  MSG = 'TypedDict(''Name'', {f0: t0, f1: t1, ...}); each t must be a type';
var
  Base, V, Own, Tp, Origin, Module: TPyObj;
  NewBases, A: TPyObjArray;
  GenericBase, IsRequired: Boolean;
  Annotations, OwnChecked: TPyNamespace;
  RequiredKeys, OptionalKeys, Keys: TStringArray;
  ModName, K: string;
  I: Integer;
begin
  { all bases must be TypedDict classes, or Generic }
  for Base in Bases do
    if (PyTypeOf(Base) <> TypedDictMetaCls) and (Base <> GenericCls) then
      raise TyTypeErr('cannot inherit from both a TypedDict type ' +
        'and a non-TypedDict base class');
  GenericBase := False;
  for Base in Bases do
    if IsGenericSubclass(Base) then
      GenericBase := True;
  if GenericBase then
    { the class itself is only a dict }
    NewBases := TPyObjArray.Create(GenericCls, PyGetAttr(PyBuiltins, 'dict'))
  else
    NewBases := TPyObjArray.Create(PyGetAttr(PyBuiltins, 'dict'));
  { the module from the class body, else the one that runs now }
  if NsFind(NS, '__module__', V) and IsStrObj(V) then
    ModName := V.Value.StringValue
  else if PyCurrentModule <> nil then
    ModName := PyCurrentModule.Name
  else
    ModName := 'typing';
  Result := PyNewClass(Name, NewBases, NS, ModName, TypedDictMetaCls);
  { type.__new__ calls Generic.__init_subclass__ }
  if GenericBase then
    GenericInitSubclass(Result);
  if not PyHasAttr(Result, '__orig_bases__') then
    NsSet(Result.Dict, '__orig_bases__', PyTupleOf(Bases));
  Annotations := Default(TPyNamespace);
  Own := DictOrEmpty(NS, '__annotations__');
  Module := PyStr(Result.ModuleName);
  OwnChecked := Default(TPyNamespace);
  { the types of this class alone }
  for I := 0 to High(Own.Dict.Names) do
    NsSet(OwnChecked, Own.Dict.Names[I], TypeCheck(Own.Dict.Objs[I], MSG,
      True, False, Module));
  { which keys must be there, and which may be missing }
  RequiredKeys := nil;
  OptionalKeys := nil;
  for Base in Bases do
  begin
    { the keys of the bases first }
    V := DictOrEmpty(Base.Dict, '__annotations__');
    for I := 0 to High(V.Dict.Names) do
      NsSet(Annotations, V.Dict.Names[I], V.Dict.Objs[I]);
    if NsFind(Base.Dict, '__required_keys__', V) then
      for K in StrItems(V) do
      { a later base can change what an earlier one says }
      begin
        AddUnique(RequiredKeys, K);
        RemoveStr(OptionalKeys, K);
      end;
    if NsFind(Base.Dict, '__optional_keys__', V) then
      for K in StrItems(V) do
      begin
        RemoveStr(RequiredKeys, K);
        AddUnique(OptionalKeys, K);
      end;
  end;
  { the own keys come after those of the bases }
  for I := 0 to High(OwnChecked.Names) do
    NsSet(Annotations, OwnChecked.Names[I], OwnChecked.Objs[I]);
  for I := 0 to High(OwnChecked.Names) do
  begin
    Tp := OwnChecked.Objs[I];
    Origin := TyGetOrigin(Tp);
    { look behind Annotated }
    if Origin = AnnotatedCls then
    begin
      A := SeqItems(TyGetArgs(Tp));
      if Length(A) > 0 then
      begin
        Tp := A[0];
        Origin := TyGetOrigin(Tp);
      end;
    end;
    { marked for this key, or as the class says }
    if Origin = RequiredForm then
      IsRequired := True
    else if Origin = NotRequiredForm then
      IsRequired := False
    else
      IsRequired := Total;
    K := OwnChecked.Names[I];
    if IsRequired then
    begin
      AddUnique(RequiredKeys, K);
      RemoveStr(OptionalKeys, K);
    end
    else
    begin
      AddUnique(OptionalKeys, K);
      RemoveStr(RequiredKeys, K);
    end;
  end;
  NsSet(Result.Dict, '__annotations__', PyDictOf(Annotations));
  Keys := RequiredKeys;
  { as frozensets }
  NsSet(Result.Dict, '__required_keys__', StrSetOf(Keys, True));
  Keys := OptionalKeys;
  NsSet(Result.Dict, '__optional_keys__', StrSetOf(Keys, True));
  { a base can have set it }
  if not PyHasAttr(Result, '__total__') then
    NsSet(Result.Dict, '__total__', TyBool(Total));
end;

function TypedDictMetaNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  I: Integer;
begin
  { the only keyword it knows }
  for I := 0 to High(Kwargs.Names) do
    if Kwargs.Names[I] <> 'total' then
      raise TyTypeErr(Format('_TypedDictMeta.__new__() got an unexpected ' +
        'keyword argument ''%s''', [Kwargs.Names[I]]));
  Result := TypedDictMetaNew(Args[1].Value.StringValue, SeqItems(Args[2]),
    Args[3].Dict, TyTruth(KwGet(Kwargs, 'total', TyBool(True))));
end;

{ __call__ = dict: a TypedDict makes a dict }
function TypedDictMetaCall_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  I: Integer;
begin
  if Length(Args) > 1 then
    raise TyTypeErr(Format('dict expected at most 1 argument, got %d',
      [Length(Args)]));
  Result := PyDictOf(Default(TPyNamespace));
  if Length(Args) = 1 then
  begin
    { a copy of the dict, or the keyword arguments alone }
    Result := PyDictOf(DictItemsOf(Args[0]));
  end;
  for I := 0 to High(Kwargs.Names) do
    NsSet(Result.Dict, Kwargs.Names[I], Kwargs.Objs[I]);
end;

function TypedDictMetaCheck_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  { Typed dicts are only for static structural subtyping. }
  raise TyTypeErr('TypedDict does not support instance and class checks');
  Result := nil;
end;

{ the functional form: TypedDict('Name', dict) }
function TypedDict_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Fields, Module: TPyObj;
  Kw, NS: TPyNamespace;
  I: Integer;
begin
  if Length(Args) < 1 then
    raise TyTypeErr('TypedDict() missing 1 required positional argument: ' +
      '''typename''');
  if Length(Args) > 2 then
    raise TyTypeErr(Format('TypedDict() takes from 1 to 2 positional ' +
      'arguments but %d were given', [Length(Args)]));
  { the old form with keyword arguments }
  Kw := Default(TPyNamespace);
  for I := 0 to High(Kwargs.Names) do
    if Kwargs.Names[I] <> 'total' then
      NsSet(Kw, Kwargs.Names[I], Kwargs.Objs[I]);
  if (Length(Args) < 2) or IsNone(Args[1]) then
    Fields := PyDictOf(Kw)
  else
  begin
    Fields := Args[1];
    if Length(Kw.Names) > 0 then
      raise TyTypeErr('TypedDict takes either a dict or keyword arguments,' +
        ' but not both');
  end;
  NS := Default(TPyNamespace);
  { the annotations are all that the class needs }
  NsSet(NS, '__annotations__', PyDictOf(DictItemsOf(Fields)));
  Module := CallerModule;
  if not IsNone(Module) then
    { Setting correct module is necessary to make typed dict classes
      pickleable. }
    NsSet(NS, '__module__', Module);
  Result := TypedDictMetaNew(Args[0].Value.StringValue, nil, NS,
    TyTruth(KwGet(Kwargs, 'total', TyBool(True))));
  { shows how the class was made }
  NsSet(Result.Dict, '__orig_bases__', PyTupleOf(TPyObjArray.Create(
    TypedDictFn)));
end;

function IsTypedDict_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('is_typeddict', Args, Kwargs, ['tp'], 1, False);
  Result := TyBool(IsTypedDictType(Args[0]));
end;

{ ---- NamedTuple ---- }

{ the class's _fields }
function NtFields(Cls: TPyObj): TStringArray;
begin
  Result := StrItems(PyGetAttr(Cls, '_fields'));
end;

{ a namedtuple instance of Cls with the field values Values }
function NtMake(Cls: TPyObj; const Values: TPyObjArray): TPyObj;
var
  Fields: TStringArray;
  I: Integer;
begin
  Fields := NtFields(Cls);
  Result := NewObj(okInstance);
  Result.Cls := Cls;
  { the values as a tuple, and also as attributes }
  Result.Items := Copy(Values);
  for I := 0 to High(Fields) do
    NsSet(Result.Dict, Fields[I], Values[I]);
end;

function Plural(N: Integer; const S: string): string;
begin
  if N = 1 then
    Result := Format('%d %s', [N, S])
  else
    Result := Format('%d %ss', [N, S]);
end;

{ 'a', 'b' and 'c' as CPython's missing-argument messages list them }
function QuotedList(const Names: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      if Length(Names) = 2 then
        Result := Result + ' and '
      else if I = High(Names) then
        Result := Result + ', and '
      else
        Result := Result + ', ';
    Result := Result + '''' + Names[I] + '''';
  end;
end;

{ __new__(_cls, f0, f1, ...): the arguments bound as a function's are }
function NtNew_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
var
  Cls, NewFn, Defaults, V: TPyObj;
  Fields, Missing: TStringArray;
  Values: TPyObjArray;
  Have: array of Boolean;
  Qual: string;
  N, NDef, I, J: Integer;
begin
  Cls := Args[0];
  Fields := NtFields(Cls);
  Defaults := PyGetAttr(Cls, '_field_defaults');
  Qual := '__new__';
  if MroLookup(Cls, '__new__', NewFn) and (NewFn.Kind = okStaticMethod) then
    Qual := NewFn.Func.QualName;
  N := Length(Args) - 1;
  NDef := Length(Defaults.Dict.Names);
  { too many; the defaults change the message }
  if N > Length(Fields) then
  begin
    if NDef = 0 then
      raise TyTypeErr(Format('%s() takes %s but %d were given', [Qual,
        Plural(Length(Fields) + 1, 'positional argument'), N + 1]));
    raise TyTypeErr(Format('%s() takes from %d to %d positional arguments ' +
      'but %d were given', [Qual, Length(Fields) + 1 - NDef,
      Length(Fields) + 1, N + 1]));
  end;
  SetLength(Values, Length(Fields));
  SetLength(Have, Length(Fields));
  { first the positional arguments }
  for I := 0 to High(Fields) do
    Have[I] := I < N;
  for I := 0 to N - 1 do
    Values[I] := Args[I + 1];
  { then those with a name }
  for I := 0 to High(Kwargs.Names) do
  begin
    J := 0;
    while (J <= High(Fields)) and (Fields[J] <> Kwargs.Names[I]) do
      Inc(J);
    if J > High(Fields) then
      raise TyTypeErr(Format('%s() got an unexpected keyword argument ''%s''',
        [Qual, Kwargs.Names[I]]));
    { it was given by position too }
    if Have[J] then
      raise TyTypeErr(Format('%s() got multiple values for argument ''%s''',
        [Qual, Kwargs.Names[I]]));
    Values[J] := Kwargs.Objs[I];
    Have[J] := True;
  end;
  Missing := nil;
  for I := 0 to High(Fields) do
    if not Have[I] then
    begin
      { take the default, or note that it is missing }
      if NsFind(Defaults.Dict, Fields[I], V) then
        Values[I] := V
      else
        AddStr(Missing, Fields[I]);
    end;
  if Length(Missing) > 0 then
    raise TyTypeErr(Format('%s() missing %s: %s', [Qual,
      Plural(Length(Missing), 'required positional argument'),
      QuotedList(Missing)]));
  Result := NtMake(Cls, Values);
end;

{ Name(x=1, y=2) }
function NtRepr_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
var
  Fields, Parts: TStringArray;
  I: Integer;
begin
  Fields := NtFields(Args[0].Cls);
  Parts := nil;
  for I := 0 to High(Fields) do
    AddStr(Parts, Fields[I] + '=' + PyRepr(Args[0].Items[I]));
  Result := PyStr(Args[0].Cls.Name + '(' + JoinStr(Parts, ', ') + ')');
end;

function NtAsDict_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Fields: TStringArray;
  I: Integer;
begin
  Fields := NtFields(Args[0].Cls);
  Result := PyDictOf(Default(TPyNamespace));
  for I := 0 to High(Fields) do
    NsSet(Result.Dict, Fields[I], Args[0].Items[I]);
end;

{ _make(cls, iterable) }
function NtMake_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
var
  Items: TPyObjArray;
  N: Integer;
begin
  Items := SeqItems(Args[1]);
  N := Length(NtFields(Args[0]));
  { exactly one value for each field }
  if Length(Items) <> N then
    raise TyTypeErr(Format('Expected %d arguments, got %d', [N,
      Length(Items)]));
  Result := NtMake(Args[0], Items);
end;

{ _replace(self, /, **kwds) }
function NtReplace_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Fields, Left: TStringArray;
  Values: TPyObjArray;
  Kw: TPyNamespace;
  V: TPyObj;
  I: Integer;
begin
  Fields := NtFields(Args[0].Cls);
  Kw := Kwargs;
  { copies, as found names are taken out }
  Kw.Names := Copy(Kw.Names);
  Kw.Objs := Copy(Kw.Objs);
  Values := Copy(Args[0].Items);
  for I := 0 to High(Fields) do
    if NsFind(Kw, Fields[I], V) then
    begin
      Values[I] := V;
      NsDelete(Kw, Fields[I]);
    end;
  { what is left is no field }
  if Length(Kw.Names) > 0 then
  begin
    Left := Kw.Names;
    raise EPyValueError.Create('Got unexpected field names: ' +
      PyRepr(PyListOf(StrSetOf(Left, False).Items)));
  end;
  Result := NtMake(Args[0].Cls, Values);
end;

{ collections.namedtuple(name, fields, defaults=Defaults, module=Module)
  with the methods the model can call: __new__, __repr__, _make,
  _replace and _asdict }
function NamedTupleClass(const Name: string; const Fields: TStringArray;
  const Defaults: TPyObjArray; const Module: string): TPyObj;
var
  NS, FieldDefaults: TPyNamespace;
  FieldObjs: TPyObjArray;
  Seen: TStringArray;
  ArgList, F: string;
  NewFn, Globals, SM, CM: TPyObj;
  I: Integer;
begin
  { Validate the field names. }
  for F in TStringArray(Concat(TStringArray.Create(Name), Fields)) do
  begin
    { the name of the class is checked in the same way }
    if not PyIsIdentifier(F) then
      raise EPyValueError.Create('Type names and field names must be valid ' +
        'identifiers: ' + PythonReprStr(F));
    if PyIsKeyword(F) then
      raise EPyValueError.Create('Type names and field names cannot be a ' +
        'keyword: ' + PythonReprStr(F));
  end;
  { only the fields }
  Seen := nil;
  for F in Fields do
  begin
    if (F <> '') and (F[1] = '_') then
      raise EPyValueError.Create('Field names cannot start with an ' +
        'underscore: ' + PythonReprStr(F));
    if InStrs(Seen, F) then
      raise EPyValueError.Create('Encountered duplicate field name: ' +
        PythonReprStr(F));
    AddStr(Seen, F);
  end;
  { the names as Python strings }
  FieldObjs := nil;
  for F in Fields do
    AddObj(FieldObjs, PyStr(F));
  FieldDefaults := Default(TPyNamespace);
  { the defaults belong to the last fields }
  for I := 0 to High(Defaults) do
    NsSet(FieldDefaults, Fields[Length(Fields) - Length(Defaults) + I],
      Defaults[I]);
  ArgList := JoinStr(Fields, ', ');
  { a tuple with one element needs the comma }
  if Length(Fields) = 1 then
    ArgList := ArgList + ',';
  Globals := PyModule(Module);
  if Globals = nil then
    Globals := TyMod;
  { the namespace of the class }
  NS := Default(TPyNamespace);
  NsSet(NS, '__doc__', PyStr(Name + '(' + ArgList + ')'));
  NsSet(NS, '__slots__', PyTupleOf(nil));
  NsSet(NS, '_fields', PyTupleOf(FieldObjs));
  NsSet(NS, '_field_defaults', PyDictOf(FieldDefaults));
  { the texts of the functions are those of Python }
  NewFn := PyMakeNative('def __new__(_cls' + Copy(', ', 1,
    2 * Ord(Length(Fields) > 0)) + JoinStr(Fields, ', ') + '):' + #10 +
    '    ' + PythonReprStr('Create new instance of ' + Name + '(' +
    JoinStr(Fields, ', ') + ')') + #10, Globals, Name + '.', @NtNew_);
  if Length(Defaults) > 0 then
    NewFn.Defaults := PyTupleOf(Defaults);
  SM := NewObj(okStaticMethod);
  SM.Func := NewFn;
  NsSet(NS, '__new__', SM);
  CM := NewObj(okClassMethod);
  CM.Func := PyMakeNative('def _make(cls, iterable):' + #10 +
    '    ''Make a new ' + Name + ' object from a sequence or iterable''' + #10,
    Globals, Name + '.', @NtMake_);
  NsSet(NS, '_make', CM);
  NsSet(NS, '_replace', PyMakeNative('def _replace(self, /, **kwds):' + #10 +
    '    ''Return a new ' + Name + ' object replacing specified fields ' +
    'with new values''' + #10, Globals, Name + '.', @NtReplace_));
  NsSet(NS, '__repr__', PyMakeNative('def __repr__(self):' + #10 +
    '    ''Return a nicely formatted representation string''' + #10, Globals,
    Name + '.', @NtRepr_));
  NsSet(NS, '_asdict', PyMakeNative('def _asdict(self):' + #10 +
    '    ''Return a new dict which maps field names to their values.''' +
    #10, Globals, Name + '.', @NtAsDict_));
  NsSet(NS, '__match_args__', PyTupleOf(FieldObjs));
  Result := PyNewClass(Name, TPyObjArray.Create(PyGetAttr(PyBuiltins,
    'tuple')), NS, Module, nil);
  Result.ModuleName := Module;
end;

{ checks the types, then makes the class }
{ _make_nmtuple(name, types, module, defaults) }
function MakeNmTuple(const Name: string; const Types: TPyNamespace;
  const Module: string; const Defaults: TPyObjArray): TPyObj;
var
  Checked: TPyNamespace;
  I: Integer;
begin
  Checked := Default(TPyNamespace);
  for I := 0 to High(Types.Names) do
    NsSet(Checked, Types.Names[I], TypeCheck(Types.Objs[I],
      Format('field %s annotation must be a type', [Types.Names[I]])));
  Result := NamedTupleClass(Name, Types.Names, Defaults, Module);
  NsSet(Result.Dict, '__annotations__', PyDictOf(Checked));
end;

{ NamedTupleMeta.__new__(cls, typename, bases, ns) }
function NamedTupleMetaNew_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
const
  { names that a class body may not set }
  PROHIBITED: array[0..9] of string = ('__new__', '__init__', '__slots__',
    '__getnewargs__', '_fields', '_field_defaults', '_make', '_replace',
    '_asdict', '_source');
  { names that are handled elsewhere }
  SPECIAL: array[0..2] of string = ('__module__', '__name__',
    '__annotations__');
var
  Bases, NewBases, Defaults: TPyObjArray;
  NS: TPyNamespace;
  Base, Types, V: TPyObj;
  DefaultNames, Fields: TStringArray;
  HasGeneric: Boolean;
  Module, S: string;
  I: Integer;
begin
  Bases := SeqItems(Args[2]);
  NS := Args[3].Dict;
  HasGeneric := False;
  NewBases := nil;
  { only NamedTuple and Generic can be bases }
  for Base in Bases do
  begin
    if (Base <> NamedTupleBase) and (Base <> GenericCls) then
      raise TyTypeErr('can only inherit from a NamedTuple type and Generic');
    if Base = GenericCls then
      HasGeneric := True;
    if Base = NamedTupleBase then
      AddObj(NewBases, PyGetAttr(PyBuiltins, 'tuple'))
    else
      AddObj(NewBases, Base);
  end;
  Types := DictOrEmpty(NS, '__annotations__');
  { a field has a default if the body sets it }
  DefaultNames := nil;
  for I := 0 to High(Types.Dict.Names) do
    if NsIndex(NS, Types.Dict.Names[I]) >= 0 then
      AddStr(DefaultNames, Types.Dict.Names[I])
    else if Length(DefaultNames) > 0 then
    { the fields with defaults must come last }
    begin
      if Length(DefaultNames) > 1 then
        S := 's'
      else
        S := '';
      raise TyTypeErr(Format('Non-default namedtuple field %s cannot follow ' +
        'default field%s %s', [Types.Dict.Names[I], S,
        JoinStr(DefaultNames, ', ')]));
    end;
  Defaults := nil;
  for S in DefaultNames do
  begin
    NsFind(NS, S, V);
    AddObj(Defaults, V);
  end;
  Module := 'typing';
  if NsFind(NS, '__module__', V) and IsStrObj(V) then
    Module := V.Value.StringValue;
  Result := MakeNmTuple(Args[1].Value.StringValue, Types.Dict, Module,
    Defaults);
  { the bases of the class are tuple and perhaps Generic }
  Result.Bases := NewBases;
  if HasGeneric then
    SetClassMethod(Result, '__class_getitem__',
      'def _generic_class_getitem(cls, params):' + #10 + '    pass' + #10,
      @GenericClassGetItem_);
  { update from user namespace without overriding special namedtuple
    attributes }
  { methods and other attributes of the body }
  Fields := NtFields(Result);
  for I := 0 to High(NS.Names) do
  begin
    S := NS.Names[I];
    if InStrs(PROHIBITED, S) then
      raise EPyAttributeError.Create('Cannot overwrite NamedTuple ' +
        'attribute ' + S)
    else if not InStrs(SPECIAL, S) and not InStrs(Fields, S) then
      TySetAttr(Result, S, NS.Objs[I]);
  end;
  if HasGeneric then
    GenericInitSubclass(Result);
end;

{ the functional form: NamedTuple('Name', pairs) }
function NamedTuple_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Types: TPyNamespace;
  Pair: TPyObjArray;
  F, Module: TPyObj;
begin
  if Length(Args) < 1 then
    raise TyTypeErr('NamedTuple() missing 1 required positional argument: ' +
      '''typename''');
  if Length(Args) > 2 then
    raise TyTypeErr(Format('NamedTuple() takes from 1 to 2 positional ' +
      'arguments but %d were given', [Length(Args)]));
  { without a list, the keywords are the fields }
  if (Length(Args) < 2) or IsNone(Args[1]) then
    Types := Kwargs
  else
  begin
    if Length(Kwargs.Names) > 0 then
      raise TyTypeErr('Either list of fields or keywords can be provided ' +
        'to NamedTuple, not both');
    Types := Default(TPyNamespace);
    for F in SeqItems(Args[1]) do
    begin
      Pair := SeqItems(F);
      { a list of pairs: a repeated name stays, for namedtuple's check }
      AddStr(Types.Names, Pair[0].Value.StringValue);
      AddObj(Types.Objs, Pair[1]);
    end;
  end;
  Module := CallerModule;
  if IsNone(Module) then
    Module := PyStr('typing');
  Result := MakeNmTuple(Args[0].Value.StringValue, Types,
    Module.Value.StringValue, nil);
  NsSet(Result.Dict, '__orig_bases__', PyTupleOf(TPyObjArray.Create(
    NamedTupleFn)));
end;

{ ---- Protocol ---- }

const
  { _TYPING_INTERNALS, _SPECIAL_NAMES and '_MutableMapping__marker' }
  EXCLUDED_ATTRIBUTES: array[0..19] of string = ('__parameters__',
    '__orig_bases__', '__orig_class__', '_is_protocol',
    '_is_runtime_protocol', '__protocol_attrs__',
    '__non_callable_proto_members__', '__type_params__',
    '__abstractmethods__', '__annotations__', '__dict__', '__doc__',
    '__init__', '__module__', '__new__', '__slots__', '__subclasshook__',
    '__weakref__', '__class_getitem__', '_MutableMapping__marker');
  PROTO_ALLOWLIST_ABC: array[0..11] of string = ('Callable', 'Awaitable',
    'Iterable', 'Iterator', 'AsyncIterable', 'AsyncIterator', 'Hashable',
    'Sized', 'Container', 'Collection', 'Reversible', 'Buffer');
  PROTO_ALLOWLIST_CONTEXTLIB: array[0..1] of string =
    ('AbstractContextManager', 'AbstractAsyncContextManager');

{ the class itself says that it is a protocol }
function IsProtocolClass(C: TPyObj): Boolean;
begin
  Result := TyTruth(PyGetAttrDef(C, '_is_protocol', TyBool(False)));
end;

{ _get_protocol_attrs }
{ the names that a class must have to match the protocol }
function GetProtocolAttrs(Cls: TPyObj): TStringArray;
var
  Mro: TPyObjArray;
  Base, Ann: TPyObj;
  Names: TStringArray;
  Attr: string;
  I: Integer;
begin
  Result := nil;
  Mro := ComputeMro(Cls);
  for I := 0 to High(Mro) - 1 do  { without object }
  begin
    Base := Mro[I];
    { these two are not part of the protocol }
    if (Base.Name = 'Protocol') or (Base.Name = 'Generic') then
      Continue;
    Names := Copy(Base.Dict.Names);
    if NsFind(Base.Dict, '__annotations__', Ann) and (Ann.Kind = okDict) then
      Names := Concat(Names, Ann.Dict.Names);
    for Attr in Names do
      { without the internal names }
      if (Copy(Attr, 1, 5) <> '_abc_') and
        not InStrs(EXCLUDED_ATTRIBUTES, Attr) then
        AddUnique(Result, Attr);
  end;
end;

function ProtoHook_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj; forward;

{ cls.__dict__.get("__subclasshook__") is _proto_hook }
function HasProtoHook(Cls: TPyObj): Boolean;
var
  V: TPyObj;
begin
  Result := NsFind(Cls.Dict, '__subclasshook__', V) and
    (V.Kind = okClassMethod) and (V.Func.Native = @ProtoHook_);
end;

{ 1 if Other has all the attributes, else NotImplemented (nil) }
function ProtoHook_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Cls, Other, V, Ann: TPyObj;
  Attr: string;
  Found: Boolean;
  Base: TPyObj;
begin
  Cls := Args[0];
  Other := Args[1];
  { only for the protocol itself, not for classes made from it }
  if not (NsFind(Cls.Dict, '_is_protocol', V) and TyTruth(V)) then
    Exit(nil);
  for Attr in StrItems(PyGetAttr(Cls, '__protocol_attrs__')) do
  begin
    Found := False;
    for Base in ComputeMro(Other) do
    begin
      { Check if the members appears in the class dictionary... }
      if NsFind(Base.Dict, Attr, V) then
      begin
        { set to None: the class says that it does not have it }
        if IsNone(V) then
          Exit(nil);
        Found := True;
        Break;
      end;
      { ...or in annotations, if it is a sub-protocol. }
      if NsFind(Base.Dict, '__annotations__', Ann) and (Ann.Kind = okDict) and
        (NsIndex(Ann.Dict, Attr) >= 0) and IsGenericSubclass(Other) and
        IsProtocolClass(Other) then
      begin
        Found := True;
        Break;
      end;
    end;
    if not Found then
      Exit(nil);
  end;
  Result := TyBool(True);
end;

{ inspect.getattr_static, for the attributes of a runtime protocol }
{ without calling properties or __getattr__ }
function GetAttrStatic(Obj: TPyObj; const Name: string; out V: TPyObj)
  : Boolean;
begin
  if (Obj.Kind = okInstance) and NsFind(Obj.Dict, Name, V) then
    Exit(True);
  if (Obj.Kind = okClass) and MroLookup(Obj, Name, V) then
    Exit(True);
  Result := MroLookup(PyTypeOf(Obj), Name, V);
end;

{ the message for a protocol that was not marked }
const
  NOT_RUNTIME = 'Instance and class checks can only be used with ' +
    '@runtime_checkable protocols';

{ isinstance() with a protocol }
function ProtocolMetaInstanceCheck_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Cls, Instance, V: TPyObj;
  NonCallable: TStringArray;
  Attr: string;
begin
  Cls := Args[0];
  Instance := Args[1];
  { Protocol itself: a normal check }
  if Cls = ProtocolCls then
    Exit(TyBool(InObjs(ComputeMro(PyTypeOf(Instance)), Cls)));
  if not IsProtocolClass(Cls) then
    { i.e., it's a concrete subclass of a protocol }
    Exit(TyBool(AbcInstanceCheck(Cls, Instance)));
  if not TyTruth(PyGetAttrDef(Cls, '_is_runtime_protocol', TyBool(False))) and
    not AbcInCheck then
    raise TyTypeErr(NOT_RUNTIME);
  { a subclass, or registered }
  if AbcInstanceCheck(Cls, Instance) then
    Exit(TyBool(True));
  NonCallable := nil;
  { else look at the attributes of the instance }
  for Attr in StrItems(PyGetAttr(Cls, '__protocol_attrs__')) do
  begin
    if not GetAttrStatic(Instance, Attr, V) then
      Exit(TyBool(False));
    { this attribute is set by @runtime_checkable: }
    { a method that is None does not count }
    if IsNone(V) then
    begin
      if NonCallable = nil then
        NonCallable := StrItems(PyGetAttr(Cls,
          '__non_callable_proto_members__'));
      if not InStrs(NonCallable, Attr) then
        Exit(TyBool(False));
    end;
  end;
  Result := TyBool(True);
end;

{ issubclass() with a protocol }
function ProtocolMetaSubclassCheck_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Cls, Other: TPyObj;
begin
  Cls := Args[0];
  Other := Args[1];
  if Cls = ProtocolCls then
  begin
    { type.__subclasscheck__ }
    if Other.Kind <> okClass then
      raise TyTypeErr('issubclass() arg 1 must be a class');
    Exit(TyBool(InObjs(ComputeMro(Other), Cls)));
  end;
  if IsProtocolClass(Cls) and not AbcInCheck then
  begin
    if Other.Kind <> okClass then
      { Same error message as for issubclass(1, int). }
      raise TyTypeErr('issubclass() arg 1 must be a class');
    if not TyTruth(PyGetAttrDef(Cls, '_is_runtime_protocol',
      TyBool(False))) then
      raise TyTypeErr(NOT_RUNTIME);
    { this attribute is set by @runtime_checkable: }
    { an attribute can be set in __init__, so the class cannot show it }
    if (Length(SeqItems(PyGetAttr(Cls, '__non_callable_proto_members__')))
      > 0) and HasProtoHook(Cls) then
      raise TyTypeErr('Protocols with non-method members don''t support ' +
        'issubclass()');
  end;
  Result := TyBool(AbcSubclassCheck(Cls, Other));
end;

{ _no_init_or_replace_init: the __init__ of a protocol }
function NoInitOrReplaceInit_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Cls, Base, Init, V: TPyObj;
begin
  Result := PyObjects.PyNone;
  Cls := PyObjects.PyTypeOf(Args[0]);
  if IsProtocolClass(Cls) then
    raise TyTypeErr('Protocols cannot be instantiated');
  { Already using a custom `__init__`. No need to calculate correct
    `__init__` to call. This can lead to RecursionError. See bpo-45121. }
  if not PyObjects.MroLookup(Cls, '__init__', V) or (V <> NoInitFunc) then
    Exit;
  { Initially, `__init__` of a protocol subclass is set to
    `_no_init_or_replace_init`. The first instantiation of the subclass
    will call `_no_init_or_replace_init` which searches for a proper new
    `__init__` in the MRO. The new `__init__` replaces the subclass' old
    `__init__`. }
  Init := nil;
  for Base in PyObjects.ComputeMro(Cls) do
    if PyObjects.NsFind(Base.Dict, '__init__', V) and (V <> NoInitFunc) then
    begin
      Init := V;
      Break;
    end;
  PyObjects.NsSet(Cls.Dict, '__init__', Init);
  if PyObjects.PyIsNative(Init) then
    PyObjects.PyCall(Init, Args, Kwargs)
  else if Init.Kind = okFunction then
    raise TyModelErr('the model cannot call ' + PyObjects.PyRepr(Init))
  else if (Length(Args) > 1) or (Length(Kwargs.Names) > 0) then
    { object.__init__ }
    raise TyTypeErr(Cls.Name + '() takes no arguments');
end;

{ _ProtocolMeta.__new__'s check, Protocol.__init_subclass__ and
  _ProtocolMeta.__init__ }
procedure ProtocolInitSubclass(Cls: TPyObj);
var
  Base, V, Hook: TPyObj;
  Allowed: Boolean;
begin
  { a new protocol: look at its bases }
  if InObjs(Cls.Bases, ProtocolCls) then
    for Base in Cls.Bases do
    begin
      Allowed := (Base = PyObjectClass) or (Base = GenericCls) or
        ((Base.ModuleName = 'collections.abc') and
        InStrs(PROTO_ALLOWLIST_ABC, Base.Name)) or
        ((Base.ModuleName = 'contextlib') and
        InStrs(PROTO_ALLOWLIST_CONTEXTLIB, Base.Name)) or
        (IsGenericSubclass(Base) and IsProtocolClass(Base));
      if not Allowed then
        raise TyTypeErr('Protocols can only inherit from other protocols, ' +
          'got ' + PyRepr(Base));
    end;
  GenericInitSubclass(Cls);
  { Determine if this is a protocol or a concrete subclass. }
  if not (NsFind(Cls.Dict, '_is_protocol', V) and TyTruth(V)) then
    NsSet(Cls.Dict, '_is_protocol', TyBool(InObjs(Cls.Bases, ProtocolCls)));
  { Set (or override) the protocol subclass hook. }
  if NsIndex(Cls.Dict, '__subclasshook__') < 0 then
    begin
      Hook := PyObjects.NewObj(okClassMethod);
      Hook.Func := PyObjects.PyMakeNative(
        'def _proto_hook(cls, other):'#10'    pass'#10, TyMod, '',
        @ProtoHook_);
      PyObjects.NsSet(Cls.Dict, '__subclasshook__', Hook);
    end;
  { Prohibit instantiation for protocol classes }
  if IsProtocolClass(Cls) and PyObjects.MroLookup(Cls, '__init__', V) and
    (V.Kind <> okFunction) then
    PyObjects.NsSet(Cls.Dict, '__init__', NoInitFunc);
  if IsProtocolClass(Cls) then
    NsSet(Cls.Dict, '__protocol_attrs__', StrSetOf(GetProtocolAttrs(Cls),
      False));
end;

function ProtocolInitSubclass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ProtocolInitSubclass(Args[0]);
  Result := PyNone;
end;

function RuntimeCheckable_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Cls: TPyObj;
  NonCallable: TStringArray;
  Attr: string;
begin
  PyCheckArgs('runtime_checkable', Args, Kwargs, ['cls'], 1, False);
  Cls := Args[0];
  { only a protocol can be marked }
  if not PyIsSubclass(Cls, GenericCls) or not IsProtocolClass(Cls) then
    raise TyTypeErr('@runtime_checkable can be only applied to protocol ' +
      'classes, got ' + PyRepr(Cls));
  NsSet(Cls.Dict, '_is_runtime_protocol', TyBool(True));
  { PEP 544 prohibits using issubclass() with protocols that have
    non-method members. }
  NonCallable := nil;
  { the members that are no methods }
  for Attr in StrItems(PyGetAttr(Cls, '__protocol_attrs__')) do
    if not PyCallable(PyGetAttrDef(Cls, Attr, PyNone)) then
      AddStr(NonCallable, Attr);
  NsSet(Cls.Dict, '__non_callable_proto_members__', StrSetOf(NonCallable,
    False));
  Result := Cls;
end;

{ ---- overload ---- }

{ the function in the wrapper }
function UnwrapFunc(F: TPyObj): TPyObj;
begin
  { classmethod and staticmethod }
  if F.Kind in [okClassMethod, okStaticMethod, okMethod] then
    Result := F.Func
  else
    Result := F;
end;

{ a dict in a dict; it is made at the first use }
function SubDict(D: TPyObj; const Key: string): TPyObj;
begin
  if not NsFind(D.Dict, Key, Result) then
  begin
    Result := PyDictOf(Default(TPyNamespace));
    NsSet(D.Dict, Key, Result);
  end;
end;

{ remembers the function by its place, and gives a dummy }
function Overload_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  F: TPyObj;
begin
  PyCheckArgs('overload', Args, Kwargs, ['func'], 1, False);
  F := UnwrapFunc(Args[0]);
  { Not a normal function; ignore. }
  if (F.Kind = okFunction) and (F.CodeObj <> nil) then
    NsSet(SubDict(SubDict(OverloadRegistry, F.ModuleName), F.QualName).Dict,
      IntToStr(F.CodeObj.FirstLineno), Args[0]);
  Result := OverloadDummy;
end;

function GetOverloads_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  F, ModDict, Q: TPyObj;
begin
  PyCheckArgs('get_overloads', Args, Kwargs, ['func'], 1, False);
  F := UnwrapFunc(Args[0]);
  { nothing was registered for the module or the name }
  if not NsFind(OverloadRegistry.Dict, StrOf(PyGetAttr(F, '__module__')),
    ModDict) then
    Exit(PyListOf(nil));
  if not NsFind(ModDict.Dict, StrOf(PyGetAttr(F, '__qualname__')), Q) then
    Exit(PyListOf(nil));
  Result := PyListOf(Q.Dict.Objs);
end;

function ClearOverloads_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('clear_overloads', Args, Kwargs, [], 0, False);
  { a new, empty registry }
  OverloadRegistry := PyDictOf(Default(TPyNamespace));
  Result := PyNone;
end;

function OverloadDummy_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  { the implementation is missing }
  raise EPyNotImplementedError.Create('You should not call an overloaded ' +
    'function. A series of @overload-decorated functions outside a stub ' +
    'module should always be followed by an implementation that is not ' +
    '@overload-ed.');
  Result := nil;
end;
