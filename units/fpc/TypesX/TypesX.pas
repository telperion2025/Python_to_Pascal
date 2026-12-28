unit TypesX;

{ TypesX - Pascal port of Python's types module.

  Translated from Lib/types.py of CPython 3.12.13. The unit has the
  X because Free Pascal has a unit Types.

  Linking this unit gives the PyObjects model its module types: the
  names of the built-in types (FunctionType, CodeType, MethodType,
  ModuleType, MappingProxyType, SimpleNamespace, CellType, GenericAlias,
  UnionType, NoneType, ...), the functions new_class, resolve_bases,
  prepare_class, get_original_bases and coroutine, and the class
  DynamicClassAttribute. types_source.inc has the docstring, the defs and
  the classes of types.py (written by src/typesx_goldens.py); the bodies
  are the functions below, since the model does not run Python bodies.
  The Types* functions are the same for Pascal.

  The constructors follow Objects/funcobject.c, codeobject.c (replace),
  classobject.c, moduleobject.c, descrobject.c (mappingproxy),
  cellobject.c, genericaliasobject.c and namespaceobject.c, with their
  messages.

  Adaptations and gaps:
  - A metaclass, __prepare__, __mro_entries__, __init_subclass__ or
    exec_body has to be written in Pascal to be called. One written in
    Python raises EPyObjectsError, except that, as in a class statement
    of the model, a Python __init_subclass__ or metaclass __init__ is
    not run. For a Pascal caller, exec_body is a procedure that fills
    the namespace.
  - The namespace a metaclass prepares has to be a dict with str keys.
  - new_class does not look for a layout conflict of two built-in bases,
    and does not call __set_name__.
  - CodeType cannot make a code object (there is no bytecode): with 16
    arguments or more it raises EPyObjectsError. replace takes the
    fields the model has. Two code objects are equal when they come from
    the same one and have equal fields.
  - TracebackType needs a frame, and the model has none; there are no
    generator, coroutine or async generator objects either.
  - coroutine marks a generator function with CO_ITERABLE_COROUTINE. For
    another callable the result is the function `wrapped`, with the
    attributes functools.wraps gives it, but the model cannot call it.
    _GeneratorWrapper forwards to methods written in Pascal.
  - A mappingproxy shows a str-keyed dict or another mappingproxy, or any
    value by its repr only; keys(), values(), items() and | are not
    ported (the model has no dict views).
  - __dict__ of an instance is a copy, and __dict__ of a class made in
    Python lacks __module__, __doc__, __dict__ and __weakref__.
  - cells are compared for equality only.
  - An instance of a class made from a built-in value type, such as
    list, has no value. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Json, PyObjects;

type
  { exec_body: fills the namespace Ns, an okDict, with NsSet }
  TTypesExecBody = procedure(Ns: TPyObj);

{ the module types of the model }
function TypesModule: TPyObj;

{ types.new_class(name, bases, kwds, exec_body). Bases is any sequence
  of the model, Kwds a dict or None }
function TypesNewClass(const Name: string; Bases, Kwds: TPyObj;
  ExecBody: TTypesExecBody = nil): TPyObj;
{ types.resolve_bases(bases): Bases itself when nothing changes }
function TypesResolveBases(Bases: TPyObj): TPyObj;
{ types.prepare_class(name, bases, kwds) }
procedure TypesPrepareClass(const Name: string; Bases, Kwds: TPyObj;
  out Meta, Ns, NewKwds: TPyObj);
{ types.get_original_bases(cls) }
function TypesGetOriginalBases(Cls: TPyObj): TPyObj;
{ types.coroutine(func) }
function TypesCoroutine(Func: TPyObj): TPyObj;

{ types.SimpleNamespace(**Attrs) }
function TypesSimpleNamespace(const Attrs: TPyNamespace): TPyObj;
{ types.MappingProxyType(mapping), proxy[Key] and Key in proxy }
function TypesMappingProxy(Mapping: TPyObj): TPyObj;
function TypesProxyItem(Proxy: TPyObj; const Key: string): TPyObj;
function TypesProxyContains(Proxy: TPyObj; const Key: string): Boolean;
function TypesProxyLen(Proxy: TPyObj): Integer;
{ types.MethodType(Func, Obj) }
function TypesMethod(Func, Obj: TPyObj): TPyObj;
{ types.ModuleType(Name, Doc), Doc nil for None }
function TypesNewModule(const Name: string; Doc: TPyObj = nil): TPyObj;
{ types.CellType(Contents), Contents nil for an empty cell }
function TypesCell(Contents: TPyObj): TPyObj;
{ types.GenericAlias(Origin, Args) }
function TypesGenericAlias(Origin, Args: TPyObj): TPyObj;
{ A == B for the objects of this module, and what Typing compares }
function TypesEq(A, B: TPyObj): Boolean;

implementation

uses
  StringX, Typing;

{$I types_source.inc}

var
  { the module object of the model }
  TypesMod: TPyObj = nil;
  { the model can be reset; then its number changes }
  TypesGeneration: Integer = -1;

{ ---- helpers ---- }

function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function ModelErr(const Msg: string): EPyObjectsError;
begin
  Result := EPyObjectsError.Create(Msg);
end;

{ a Python bool }
function BoolObj(B: Boolean): TPyObj;
begin
  Result := PyData(JsonBool(B));
end;

{ no keyword arguments }
function NoKw: TPyNamespace;
begin
  Result := Default(TPyNamespace);
end;

{ a tuple is either a list of objects or a literal }
function IsTuple(O: TPyObj): Boolean;
begin
  Result := ((O.Kind = okTuple) and not O.IsList and (O.SetType = '')) or
    ((O.Kind = okData) and IsPyTuple(O.Value));
end;

{ the items of a dict with str keys }
function DictItems(O: TPyObj; out Ns: TPyNamespace): Boolean;
var
  Keys, Values: TJsonValue;
  I: Integer;
begin
  Ns := NoKw;
  { a dict of objects }
  if O.Kind = okDict then
  begin
    Ns := O.Dict;
    Exit(True);
  end;
  { a dict that was written as a literal }
  Result := (O.Kind = okData) and (O.TypeName = 'dict');
  if not Result then
    Exit;
  { the dict of Ast.literal_eval }
  Keys := JGet(O.Value, 'keys');
  Values := JGet(O.Value, 'values');
  for I := 0 to High(Keys.Items) do
  begin
    if Keys.Items[I].Kind <> jkString then
      raise ModelErr('the model looks into dicts with str keys only');
    NsSet(Ns, Keys.Items[I].StringValue, PyData(Values.Items[I]));
  end;
end;

{ bool is a kind of int }
function IsIntObj(O: TPyObj; out V: Int64): Boolean;
begin
  Result := (O.Kind = okData) and (((O.Value.Kind = jkNumber) and
    O.Value.IsInt) or (O.Value.Kind = jkBool));
  V := 0;
  if Result then
    if O.Value.Kind = jkBool then
      V := Ord(O.Value.BoolValue)
    else
      V := O.Value.IntValue;
end;

{ the UTF-8 character of S at I }
function CharAt(const S: string; I: Integer): string;
{ further bytes start with the bits 10 }
var
  J: Integer;
begin
  J := I + 1;
  while (J <= Length(S)) and (Ord(S[J]) and $C0 = $80) do
    Inc(J);
  Result := Copy(S, I, J - I);
end;

{ list(O) }
function SeqOf(O: TPyObj): TPyObjArray;
var
  I: Integer;
  Ns: TPyNamespace;
  Ch: string;
begin
  Result := nil;
  { a tuple or a list }
  if O.Kind = okTuple then
    Exit(Copy(O.Items));
  { a dict gives its keys }
  if DictItems(O, Ns) then
  begin
    for I := 0 to High(Ns.Names) do
      AddObj(Result, PyStr(Ns.Names[I]));
    Exit;
  end;
  { a literal }
  if (O.Kind = okData) and (O.Value.Kind = jkArray) then
  begin
    for I := 0 to High(O.Value.Items) do
      AddObj(Result, PyData(O.Value.Items[I]));
    Exit;
  end;
  { a string gives its characters }
  if IsStrObj(O) then
  begin
    I := 1;
    while I <= Length(O.Value.StringValue) do
    begin
      Ch := CharAt(O.Value.StringValue, I);
      AddObj(Result, PyStr(Ch));
      Inc(I, Length(Ch));
    end;
    Exit;
  end;
  { these kinds have no __iter__ }
  if (O.Kind = okData) and (O.Value.Kind in [jkNull, jkBool, jkNumber]) or
    (O.Kind in [okClass, okFunction, okModule, okMethod, okCode]) then
    raise TypeErr(Format('''%s'' object is not iterable', [O.TypeName]));
  raise ModelErr(Format('the model cannot iterate over %s', [PyRepr(O)]));
end;

{ binds the arguments of the def Fn(Names), of which the first Required
  have no default and the first PosOnly are positional-only; an absent one
  is nil }
function Bind(const Fn: string; const Args: TPyObjArray;
  const Kwargs: TPyNamespace; const Names: array of string;
  Required: Integer; PosOnly: Integer = 0): TPyObjArray;
var
  I, J: Integer;
  Missing: array of string;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  { first the positional arguments }
  for I := 0 to High(Names) do
    if I <= High(Args) then
      Result[I] := Args[I]
    else
      Result[I] := nil;
  { then those with a name }
  for I := 0 to High(Kwargs.Names) do
  begin
    J := High(Names);
    while (J >= 0) and (Names[J] <> Kwargs.Names[I]) do
      Dec(J);
    if J < 0 then
      raise TypeErr(Format('%s() got an unexpected keyword argument ''%s''',
        [Fn, Kwargs.Names[I]]));
    if J < PosOnly then
      raise TypeErr(Format('%s() got some positional-only arguments ' +
        'passed as keyword arguments: ''%s''', [Fn, Names[J]]));
    { it was given by position too }
    if Result[J] <> nil then
      raise TypeErr(Format('%s() got multiple values for argument ''%s''',
        [Fn, Names[J]]));
    Result[J] := Kwargs.Objs[I];
  end;
  { the messages for too many and for missing arguments }
  if Length(Args) > Length(Names) then
    PyCheckArgs(Fn, Args, NoKw, Names, Required, False);
  Missing := nil;
  { all that are missing are named in one message }
  for I := 0 to Required - 1 do
    if Result[I] = nil then
    begin
      SetLength(Missing, Length(Missing) + 1);
      Missing[High(Missing)] := Names[I];
    end;
  if Length(Missing) > 0 then
    PyCheckArgs(Fn, nil, NoKw, Missing, Length(Missing), False);
end;

{ PyArg_ParseTupleAndKeywords for the built-in Fn }
{ the messages of the C code differ from those of a def }
function BindBuiltin(const Fn: string; const Args: TPyObjArray;
  const Kwargs: TPyNamespace; const Names: array of string;
  Required: Integer): TPyObjArray;
var
  I, J, N: Integer;
  S: string;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  { counted together, before the names are looked at }
  N := Length(Args) + Length(Kwargs.Names);
  if N > Length(Names) then
  begin
    S := 'arguments';
    if Length(Names) = 1 then
      S := 'argument';
    if Length(Args) = 0 then
      S := 'keyword ' + S;
    raise TypeErr(Format('%s() takes at most %d %s (%d given)', [Fn,
      Length(Names), S, N]));
  end;
  for I := 0 to High(Names) do
  begin
    Result[I] := nil;
    if I <= High(Args) then
      Result[I] := Args[I]
    else if not NsFind(Kwargs, Names[I], Result[I]) and (I < Required) then
      raise TypeErr(Format('%s() missing required argument ''%s'' (pos %d)',
        [Fn, Names[I], I + 1]));
  end;
  for I := 0 to High(Kwargs.Names) do
  begin
    J := High(Names);
    while (J >= 0) and (Names[J] <> Kwargs.Names[I]) do
      Dec(J);
    if J < 0 then
      raise TypeErr(Format('''%s'' is an invalid keyword argument for %s()',
        [Kwargs.Names[I], Fn]));
    { the place is taken by a positional argument }
    if J <= High(Args) then
      raise TypeErr(Format('argument for %s() given by name (''%s'') and ' +
        'position (%d)', [Fn, Names[J], J + 1]));
  end;
end;

{ _PyArg_NoKeywords and _PyArg_CheckPositional }
procedure CheckPositional(const Fn: string; const Args: TPyObjArray;
  const Kwargs: TPyNamespace; Min, Max: Integer);
var
  N, Bound: Integer;
  S, Most: string;
begin
  if Length(Kwargs.Names) > 0 then
    raise TypeErr(Fn + '() takes no keyword arguments');
  N := Length(Args);
  { the number is right }
  if (N >= Min) and (N <= Max) then
    Exit;
  if N < Min then
  begin
    Bound := Min;
    Most := 'at least ';
  end
  else
  begin
    Bound := Max;
    Most := 'at most ';
  end;
  { an exact number has no "at least" }
  if Min = Max then
    Most := '';
  S := 's';
  if Bound = 1 then
    S := '';
  raise TypeErr(Format('%s expected %s%d argument%s, got %d', [Fn, Most,
    Bound, S, N]));
end;

{ ---- dynamic class creation ---- }

function TypesResolveBases(Bases: TPyObj): TPyObj;
var
  Items, NewBases: TPyObjArray;
  Updated: Boolean;
  I: Integer;
  V, R: TPyObj;
begin
  { loads the module if needed }
  TypesModule;
  Items := SeqOf(Bases);
  NewBases := nil;
  Updated := False;
  for I := 0 to High(Items) do
  begin
    V := nil;
    { a class stays as it is }
    if Items[I].Kind = okClass then
      V := nil
    else if Items[I].Kind = okInstance then
      V := PyGetAttrDef(Items[I], '__mro_entries__', nil)
    { the forms of typing know their entries themselves }
    else if (Items[I].Kind in [okTyping, okGenericAlias]) or
      ((Items[I].Kind = okFunction) and
      ((Items[I] = PyGetAttrDef(TypingModule, 'NamedTuple', nil)) or
      (Items[I] = PyGetAttrDef(TypingModule, 'TypedDict', nil)))) then
    begin
      Updated := True;
      NewBases := Concat(NewBases, PyMroEntries(Items[I], Items));
      Continue;
    end;
    { no __mro_entries__: it stays as well }
    if V = nil then
    begin
      AddObj(NewBases, Items[I]);
      Continue;
    end;
    R := PyCall(V, TPyObjArray.Create(Bases), NoKw);
    Updated := True;
    if not IsTuple(R) then
      raise TypeErr('__mro_entries__ must return a tuple');
    NewBases := Concat(NewBases, SeqOf(R));
  end;
  { the same object shows that nothing was replaced }
  if not Updated then
    Exit(Bases);
  Result := PyTupleOf(NewBases);
end;

{ issubclass(A, B) of two classes, along the MRO }
function PlainSubclass(A, B: TPyObj): Boolean;
begin
  { the MRO holds all classes above, and the class itself }
  Result := InObjs(ComputeMro(A), B);
end;

{ the most derived metaclass }
function CalculateMeta(Meta: TPyObj; const Bases: TPyObjArray): TPyObj;
var
  I: Integer;
  BaseMeta: TPyObj;
begin
  Result := Meta;
  for I := 0 to High(Bases) do
  begin
    BaseMeta := PyTypeOf(Bases[I]);
    if PlainSubclass(Result, BaseMeta) then
      { this one is as good or better }
      Continue;
    if PlainSubclass(BaseMeta, Result) then
    begin
      Result := BaseMeta;
      Continue;
    end;
    raise TypeErr('metaclass conflict: the metaclass of a derived class ' +
      'must be a (non-strict) subclass of the metaclasses of all its bases');
  end;
end;

{ finds the metaclass and makes the namespace }
procedure PrepareClass(Name, Bases, Kwds: TPyObj;
  out Meta, Ns, NewKwds: TPyObj);
var
  Kw: TPyNamespace;
  V: TPyObj;
  Items: TPyObjArray;
begin
  TypesModule;
  if IsNone(Kwds) then
    Kw := NoKw
  else if not DictItems(Kwds, Kw) then
  begin
    { dict(kwds) of an empty sequence }
    if Length(SeqOf(Kwds)) > 0 then
      raise ModelErr('the model makes dicts of dicts only');
    Kw := NoKw;
  end;
  { don't alter the provided mapping }
  Kw.Names := Copy(Kw.Names);
  Kw.Objs := Copy(Kw.Objs);
  { the keyword is taken out for the class itself }
  if NsFind(Kw, 'metaclass', Meta) then
  begin
    NsDelete(Kw, 'metaclass');
    Items := nil;
    if Meta.Kind = okClass then
      Items := SeqOf(Bases);
  end
  else
  begin
    { bases[0] of a number other than 0 fails so }
    if (Bases.Kind = okData) and (Bases.Value.Kind = jkNumber) and
      (Bases.Value.NumberValue <> 0) then
      raise TypeErr(Format('''%s'' object is not subscriptable',
        [Bases.TypeName]));
    Items := SeqOf(Bases);
    { the metaclass of the first base, or type }
    if Length(Items) > 0 then
      Meta := PyTypeOf(Items[0])
    else
      Meta := PyTypeClass;
  end;
  { when meta is a type, we first determine the most-derived metaclass
    instead of invoking the initial candidate directly }
  if Meta.Kind = okClass then
    Meta := CalculateMeta(Meta, Items);
  NewKwds := PyDictOf(Kw);
  V := PyGetAttrDef(Meta, '__prepare__', nil);
  if (V = nil) or (V.Kind = okBuiltin) then
    { type.__prepare__ returns an empty dict too }
    Ns := PyDictOf(NoKw)
  else
    { __prepare__ gets the other keywords too }
    Ns := PyCall(V, TPyObjArray.Create(Name, Bases), Kw);
end;

procedure TypesPrepareClass(const Name: string; Bases, Kwds: TPyObj;
  out Meta, Ns, NewKwds: TPyObj);
begin
  PrepareClass(PyStr(Name), Bases, Kwds, Meta, Ns, NewKwds);
end;

{ a class written in abc.ABCMeta's own way: its __new__ is the model's }
function IsABCMetaNew(V, Meta: TPyObj): Boolean;
var
  Own: TPyObj;
begin
  Own := PyGetAttr(PyModule('abc'), 'ABCMeta');
  { no __new__ of another class in between }
  Result := InObjs(ComputeMro(Meta), Own) and
    (not NsFind(Own.Dict, '__new__', Own) or (Own = V));
end;

{ super(C, C).__init_subclass__(**Kwds) }
procedure InitSubclass(C: TPyObj; const Kwds: TPyNamespace);
var
  Mro: TPyObjArray;
  I: Integer;
  V: TPyObj;
begin
  { starts behind the class itself }
  Mro := ComputeMro(C);
  for I := 1 to High(Mro) do
    if NsFind(Mro[I].Dict, '__init_subclass__', V) then
    begin
      { the function in the class method }
      if V.Kind = okClassMethod then
        V := V.Func;
      if PyIsNative(V) then
        PyCall(V, TPyObjArray.Create(C), Kwds)
      { that of a class in C, such as typing.Generic }
      else if (V.Kind = okClassMethodDescriptor) and Assigned(V.Native) then
        PyObjects.PyCall(PyObjects.DescriptorGet(V, nil, C), nil, Kwds)
      { object.__init_subclass__ takes none }
      else if (V.Kind = okClassMethodDescriptor) and
        (Length(Kwds.Names) > 0) then
        raise TypeErr(C.Name +
          '.__init_subclass__() takes no keyword arguments');
      Exit;
    end;
end;

{ type.__new__(Meta, Name, Bases, Ns, **Kwds), called in the module
  Caller }
function TypeNew(Meta, Name, Bases, Ns: TPyObj; const Kwds: TPyNamespace;
  const Caller: string): TPyObj;
var
  Items: TPyObjArray;
  Dict: TPyNamespace;
  Own, S: string;
  V: TPyObj;
  I: Integer;
begin
  { the messages of type.__new__ }
  if not IsStrObj(Name) then
    raise TypeErr(Format('type.__new__() argument 1 must be str, not %s',
      [Name.TypeName]));
  if not IsTuple(Bases) then
    raise TypeErr(Format('type.__new__() argument 2 must be tuple, not %s',
      [Bases.TypeName]));
  if not DictItems(Ns, Dict) then
    raise TypeErr(Format('type.__new__() argument 3 must be dict, not %s',
      [Ns.TypeName]));
  Items := SeqOf(Bases);
  { best_base }
  for I := 0 to High(Items) do
  begin
    if Items[I].Kind <> okClass then
      raise TypeErr('bases must be types');
    { classes such as bool cannot be a base }
    if Items[I].Builtin then
      for S in NO_BASE_TYPES do
        if S = Items[I].Name then
          raise TypeErr(Format('type ''%s'' is not an acceptable base type',
            [PyTpName(Items[I])]));
  end;
  if NsFind(Dict, '__qualname__', V) and not IsStrObj(V) then
    raise TypeErr(Format('type __qualname__ must be a str, not %s',
      [V.TypeName]));
  Own := Caller;
  { nil stands for type }
  if Meta = PyTypeClass then
    Meta := nil;
  Result := PyNewClass(Name.Value.StringValue, Items, Dict, Own, Meta);
  InitSubclass(Result, Kwds);
end;

{ calls any metaclass }
{ Meta(Name, Bases, Ns, **Kwds) }
function CallMeta(Meta, Name, Bases, Ns: TPyObj;
  const Kwds: TPyNamespace): TPyObj;
var
  V: TPyObj;
  Caller: string;
begin
  { a real metaclass }
  if (Meta.Kind = okClass) and PlainSubclass(Meta, PyTypeClass) then
  begin
    Caller := 'types';
    { its own __new__, if it has one }
    if MroLookup(Meta, '__new__', V) then
    begin
      if V.Kind = okStaticMethod then
        V := V.Func;
      if IsABCMetaNew(V, Meta) then
        Caller := 'abc'
      else if PyIsNative(V) then
        Exit(PyCall(V, TPyObjArray.Create(Meta, Name, Bases, Ns), Kwds))
      else if V.Kind = okFunction then
        raise ModelErr(Format('the model cannot call %s', [PyRepr(V)]));
    end
    else if IsABCMetaNew(nil, Meta) then
      Caller := 'abc';
    Result := TypeNew(Meta, Name, Bases, Ns, Kwds, Caller);
    { then its own __init__ }
    if MroLookup(Meta, '__init__', V) and PyIsNative(V) then
      PyCall(V, TPyObjArray.Create(Result, Name, Bases, Ns), Kwds);
    Exit;
  end;
  { any callable can be used as a metaclass }
  if not PyCallable(Meta) then
    raise TypeErr(Format('''%s'' object is not callable', [Meta.TypeName]));
  Result := PyCall(Meta, TPyObjArray.Create(Name, Bases, Ns), Kwds);
end;

{ the common part of types.new_class }
function NewClass(Name, Bases, Kwds, ExecObj: TPyObj;
  ExecBody: TTypesExecBody): TPyObj;
var
  Resolved, Meta, Ns, NewKwds: TPyObj;
begin
  Resolved := TypesResolveBases(Bases);
  PrepareClass(Name, Resolved, Kwds, Meta, Ns, NewKwds);
  { the body fills the namespace: a Pascal function or an object }
  if Assigned(ExecBody) then
    ExecBody(Ns)
  else if (ExecObj <> nil) and not IsNone(ExecObj) then
  begin
    if not PyCallable(ExecObj) then
      raise TypeErr(Format('''%s'' object is not callable',
        [ExecObj.TypeName]));
    PyCall(ExecObj, TPyObjArray.Create(Ns), NoKw);
  end;
  { keep the bases as they were written }
  if Resolved <> Bases then
  begin
    if Ns.Kind <> okDict then
      raise ModelErr('the model prepares dicts only');
    NsSet(Ns.Dict, '__orig_bases__', Bases);
  end;
  Result := CallMeta(Meta, Name, Resolved, Ns, NewKwds.Dict);
end;

function TypesNewClass(const Name: string; Bases, Kwds: TPyObj;
  ExecBody: TTypesExecBody): TPyObj;
begin
  Result := NewClass(PyStr(Name), Bases, Kwds, nil, ExecBody);
end;

function TypesGetOriginalBases(Cls: TPyObj): TPyObj;
begin
  TypesModule;
  { a GenericAlias gives its origin's __dict__ and __bases__ }
  while (Cls.Kind = okGenericAlias) and (Cls.Func <> nil) do
    Cls := Cls.Func;
  if Cls.Kind = okTyping then
    raise ModelErr('the forms of typing have no class in the model');
  if Cls.Kind <> okClass then
    raise TypeErr(Format('Expected an instance of type, not ''%s''',
      [PyTypeOf(Cls).Name]));
  { without __orig_bases__ it is __bases__ }
  if not NsFind(Cls.Dict, '__orig_bases__', Result) then
    Result := PyTupleOf(Cls.Bases);
end;

{ the functions with _ are called by the model with Python arguments }
function NewClass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('new_class', Args, Kwargs, ['name', 'bases', 'kwds',
    'exec_body'], 1);
  { the defaults of the def }
  if A[1] = nil then
    A[1] := PyTupleOf(nil);
  if A[2] = nil then
    A[2] := PyNone;
  Result := NewClass(A[0], A[1], A[2], A[3], nil);
end;

function ResolveBases_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := TypesResolveBases(Bind('resolve_bases', Args, Kwargs,
    ['bases'], 1)[0]);
end;

function PrepareClass_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
  Meta, Ns, NewKwds: TPyObj;
begin
  A := Bind('prepare_class', Args, Kwargs, ['name', 'bases', 'kwds'], 1);
  if A[1] = nil then
    A[1] := PyTupleOf(nil);
  if A[2] = nil then
    A[2] := PyNone;
  PrepareClass(A[0], A[1], A[2], Meta, Ns, NewKwds);
  Result := PyTupleOf(TPyObjArray.Create(Meta, Ns, NewKwds));
end;

function CalculateMeta_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('_calculate_meta', Args, Kwargs, ['meta', 'bases'], 2);
  Result := CalculateMeta(A[0], SeqOf(A[1]));
end;

function GetOriginalBases_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := TypesGetOriginalBases(Bind('get_original_bases', Args, Kwargs,
    { the argument is positional-only }
    ['cls'], 1, 1)[0]);
end;

{ ---- DynamicClassAttribute ---- }

{ an attribute of the instance itself }
function Field(O: TPyObj; const Name: string): TPyObj;
begin
  if not NsFind(O.Dict, Name, Result) then
    raise EPyAttributeError.CreateFmt(
      '''%s'' object has no attribute ''%s''', [O.TypeName, Name]);
end;

{ bool(O) for the values that occur here }
function IsTrue(O: TPyObj): Boolean;
begin
  if O.Kind <> okData then
    Exit(True);
  case O.Value.Kind of
    jkNull: Result := False;
    jkBool: Result := O.Value.BoolValue;
    jkNumber: Result := O.Value.NumberValue <> 0;
    jkString: Result := O.Value.StringValue <> '';
  else
    Result := Length(O.Value.Items) > 0;
  end;
end;

function DcaInit(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
  I: Integer;
  Doc, Self: TPyObj;
begin
  A := Bind('DynamicClassAttribute.__init__', Args, Kwargs, ['self',
    'fget', 'fset', 'fdel', 'doc'], 1);
  { missing arguments are None }
  for I := 1 to 4 do
    if A[I] = nil then
      A[I] := PyNone;
  Self := A[0];
  NsSet(Self.Dict, 'fget', A[1]);
  NsSet(Self.Dict, 'fset', A[2]);
  NsSet(Self.Dict, 'fdel', A[3]);
  { next two lines make DynamicClassAttribute act the same as property }
  Doc := A[4];
  { the text of the getter is the default }
  if not IsTrue(Doc) then
    Doc := PyGetAttr(A[1], '__doc__');
  NsSet(Self.Dict, '__doc__', Doc);
  { remember if the text may be replaced later }
  NsSet(Self.Dict, 'overwrite_doc', BoolObj(IsNone(A[4])));
  { support for abstract methods }
  NsSet(Self.Dict, '__isabstractmethod__', BoolObj(PyIsAbstract(A[1])));
  Result := PyNone;
end;

function DcaGet(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('DynamicClassAttribute.__get__', Args, Kwargs, ['self',
    'instance', 'ownerclass'], 2);
  { on the class itself, not on an instance }
  if IsNone(A[1]) then
  begin
    { so that abc finds abstract attributes }
    if IsTrue(Field(A[0], '__isabstractmethod__')) then
      Exit(A[0]);
    raise EPyAttributeError.Create('');
  end;
  if IsNone(Field(A[0], 'fget')) then
    raise EPyAttributeError.Create('unreadable attribute');
  Result := PyCall(Field(A[0], 'fget'), TPyObjArray.Create(A[1]), NoKw);
end;

function DcaSet(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('DynamicClassAttribute.__set__', Args, Kwargs, ['self',
    'instance', 'value'], 3);
  { no setter was given }
  if IsNone(Field(A[0], 'fset')) then
    raise EPyAttributeError.Create('can''t set attribute');
  PyCall(Field(A[0], 'fset'), TPyObjArray.Create(A[1], A[2]), NoKw);
  Result := PyNone;
end;

function DcaDelete(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('DynamicClassAttribute.__delete__', Args, Kwargs, ['self',
    'instance'], 2);
  if IsNone(Field(A[0], 'fdel')) then
    raise EPyAttributeError.Create('can''t delete attribute');
  PyCall(Field(A[0], 'fdel'), TPyObjArray.Create(A[1]), NoKw);
  Result := PyNone;
end;

{ type(self)(fget, fset, fdel, doc), with self's overwrite_doc }
{ the class may be a descendant }
function DcaCopy(Self, FGet, FSet, FDel, Doc: TPyObj): TPyObj;
begin
  Result := PyCall(PyTypeOf(Self), TPyObjArray.Create(FGet, FSet, FDel,
    Doc), NoKw);
  NsSet(Result.Dict, 'overwrite_doc', Field(Self, 'overwrite_doc'));
end;

function DcaGetter(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
  Doc: TPyObj;
begin
  A := Bind('DynamicClassAttribute.getter', Args, Kwargs, ['self',
    'fget'], 2);
  Doc := PyNone;
  { the new getter brings its own text }
  if IsTrue(Field(A[0], 'overwrite_doc')) then
    Doc := PyGetAttr(A[1], '__doc__');
  if not IsTrue(Doc) then
    Doc := Field(A[0], '__doc__');
  Result := DcaCopy(A[0], A[1], Field(A[0], 'fset'), Field(A[0], 'fdel'),
    Doc);
end;

function DcaSetter(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('DynamicClassAttribute.setter', Args, Kwargs, ['self',
    'fset'], 2);
  Result := DcaCopy(A[0], Field(A[0], 'fget'), A[1], Field(A[0], 'fdel'),
    Field(A[0], '__doc__'));
end;

function DcaDeleter(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('DynamicClassAttribute.deleter', Args, Kwargs, ['self',
    'fdel'], 2);
  Result := DcaCopy(A[0], Field(A[0], 'fget'), Field(A[0], 'fset'), A[1],
    Field(A[0], '__doc__'));
end;

{ ---- coroutine and _GeneratorWrapper ---- }

const
  { private names, as Python changes them in a class }
  WRAPPED = '_GeneratorWrapper__wrapped';
  ISGEN = '_GeneratorWrapper__isgen';

function GwInit(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := Bind('_GeneratorWrapper.__init__', Args, Kwargs, ['self', 'gen'], 2);
  NsSet(A[0].Dict, WRAPPED, A[1]);
  { a real generator can be given out by __iter__ }
  NsSet(A[0].Dict, ISGEN, BoolObj(PyTypeOf(A[1]) =
    PyKindClass('generator')));
  NsSet(A[0].Dict, '__name__', PyGetAttrDef(A[1], '__name__', PyNone));
  NsSet(A[0].Dict, '__qualname__', PyGetAttrDef(A[1], '__qualname__',
    PyNone));
  Result := PyNone;
end;

{ the same method of the wrapped object }
function Forward(const Name: string; const Args: TPyObjArray): TPyObj;
begin
  Result := PyCall(PyGetAttr(Field(Args[0], WRAPPED), Name),
    Copy(Args, 1, MaxInt), NoKw);
end;

function GwSend(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Forward('send', Bind('_GeneratorWrapper.send', Args, Kwargs,
    ['self', 'val'], 2));
end;

function GwThrow(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  { only the least number of arguments is checked here }
  PyCheckArgs('_GeneratorWrapper.throw', Args, Kwargs, ['self', 'tp'], 2,
    True);
  Result := Forward('throw', Args);
end;

function GwClose(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Forward('close', Bind('_GeneratorWrapper.close', Args, Kwargs,
    ['self'], 1));
end;

function GwNext(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Forward('__next__', Bind('_GeneratorWrapper.__next__', Args,
    Kwargs, ['self'], 1));
end;

function GwIter(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Bind('_GeneratorWrapper.__iter__', Args, Kwargs, ['self'],
    1)[0];
  { a wrapped generator iterates itself }
  if IsTrue(Field(Result, ISGEN)) then
    Result := Field(Result, WRAPPED);
end;

{ a code object with the fields of Code }
function CopyCode(Code: TPyObj): TPyObj;
begin
  Result := NewObj(okCode);
  Result.Name := Code.Name;
  Result.QualName := Code.QualName;
  Result.FileName := Code.FileName;
  Result.FirstLineno := Code.FirstLineno;
  Result.ArgCount := Code.ArgCount;
  Result.PosOnlyCount := Code.PosOnlyCount;
  Result.KwOnlyCount := Code.KwOnlyCount;
  Result.Flags := Code.Flags;
  Result.VarNames := Copy(Code.VarNames);
  Result.Doc := Code.Doc;
  { the code object it comes from }
  Result.Func := Code.Func;
  { all copies point to the first one }
  if Result.Func = nil then
    Result.Func := Code;
end;

function TypesCoroutine(Func: TPyObj): TPyObj;
var
  Code: TPyObj;
begin
  TypesModule;
  if not PyCallable(Func) then
    raise TypeErr('types.coroutine() expects a callable');
  if (Func.Kind = okFunction) and (Func.CodeObj <> nil) then
  begin
    { Check if 'func' is a coroutine function }
    if Func.CodeObj.Flags and (CO_COROUTINE or CO_ITERABLE_COROUTINE) <> 0
    then
      Exit(Func);
    { Check if 'func' is a generator function }
    if Func.CodeObj.Flags and CO_GENERATOR <> 0 then
    begin
      { changed in a copy, as others may use the code object }
      Code := CopyCode(Func.CodeObj);
      Code.Flags := Code.Flags or CO_ITERABLE_COROUTINE;
      Func.CodeObj := Code;
      Exit(Func);
    end;
  end;
  { The following code is primarily to support functions that return
    generator-like objects }
  Result := PyExecDef('def wrapped(*args, **kwargs):' + #10 + '    pass' +
    #10, TypesMod, nil, 'coroutine.<locals>.');
  Result.CodeObj.Flags := Result.CodeObj.Flags or CO_NESTED;
  { the name and the text of Func }
  PyUpdateWrapper(Result, Func);
end;

function Coroutine_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := TypesCoroutine(Bind('coroutine', Args, Kwargs, ['func'], 1)[0]);
end;

{ these make functions, methods and other objects by hand }
{ ---- the built-in types ---- }

{ function(code, globals, name=None, argdefs=None, closure=None) }
function FunctionNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
  Globals: TPyNamespace;
  V: TPyObj;
begin
  A := BindBuiltin('function', Args, Kwargs, ['code', 'globals', 'name',
    'argdefs', 'closure'], 2);
  if A[0].Kind <> okCode then
    raise TypeErr(Format('function() argument ''code'' must be code, not %s',
      [A[0].TypeName]));
  if A[1].TypeName <> 'dict' then
    raise TypeErr(Format('function() argument ''globals'' must be dict, ' +
      'not %s', [A[1].TypeName]));
  if (A[2] <> nil) and not IsNone(A[2]) and not IsStrObj(A[2]) then
    raise TypeErr('arg 3 (name) must be None or string');
  if (A[3] <> nil) and not IsNone(A[3]) and not IsTuple(A[3]) then
    raise TypeErr('arg 4 (defaults) must be None or tuple');
  if (A[4] <> nil) and not IsNone(A[4]) then
  begin
    if not IsTuple(A[4]) then
      raise TypeErr('arg 5 (closure) must be None or tuple');
    { the model's code objects have no free variables }
    if Length(SeqOf(A[4])) > 0 then
      raise EPyValueError.CreateFmt(
        '%s requires closure of length 0, not %d', [A[0].Name,
        Length(SeqOf(A[4]))]);
  end;
  Result := NewObj(okFunction);
  Result.CodeObj := A[0];
  Result.Name := A[0].Name;
  Result.QualName := A[0].QualName;
  { what the code object knows }
  Result.Doc := A[0].Doc;
  Result.Annotations := PyDictOf(NoKw);
  { the module's name comes from the globals }
  if DictItems(A[1], Globals) and NsFind(Globals, '__name__', V) and
    IsStrObj(V) then
    Result.ModuleName := V.Value.StringValue;
  { a given name wins over that of the code }
  if (A[2] <> nil) and IsStrObj(A[2]) then
    Result.Name := A[2].Value.StringValue;
  if (A[3] <> nil) and not IsNone(A[3]) then
    Result.Defaults := PyTupleOf(SeqOf(A[3]));
end;

function CodeNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  { the number is checked, as Python does it first }
  CheckPositional('code', Args, Kwargs, 16, 18);
  raise ModelErr('the model cannot make a code object');
  Result := nil;
end;

const
  { the fields of code.replace the model does not have }
  CODE_FIELDS: array[0..9] of string = ('co_nlocals', 'co_stacksize',
    'co_code', 'co_consts', 'co_names', 'co_varnames', 'co_freevars',
    'co_cellvars', 'co_linetable', 'co_exceptiontable');

function CodeReplace(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  I: Integer;
  Name, S: string;
  V: TPyObj;

  { the checks of the C code for int }
  function IntArg: Integer;
  var
    N: Int64;
  begin
    if not IsIntObj(V, N) then
      raise TypeErr(Format('''%s'' object cannot be interpreted as an ' +
        'integer', [V.TypeName]));
    if (N > High(Integer)) or (N < Low(Integer)) then
      raise EPyOverflowError.Create('Python int too large to convert to ' +
        'C int');
    Result := N;
  end;

  { 0 or more, though the message says positive }
  function CountArg: Integer;
  begin
    Result := IntArg;
    if Result < 0 then
      raise EPyValueError.Create(Name + ' must be a positive integer');
  end;

  function StrArg: string;
  begin
    if not IsStrObj(V) then
      raise TypeErr(Format('replace() argument ''%s'' must be str, not %s',
        [Name, V.TypeName]));
    Result := V.Value.StringValue;
  end;

begin
  { the first argument is the code object itself }
  if Length(Args) > 1 then
    raise TypeErr('replace() takes no positional arguments');
  Result := CopyCode(Args[0]);
  for I := 0 to High(Kwargs.Names) do
  begin
    Name := Kwargs.Names[I];
    V := Kwargs.Objs[I];
    case Name of
      'co_argcount': Result.ArgCount := CountArg;
      'co_posonlyargcount': Result.PosOnlyCount := CountArg;
      'co_kwonlyargcount': Result.KwOnlyCount := CountArg;
      'co_flags': Result.Flags := CountArg;
      'co_firstlineno': Result.FirstLineno := CountArg;
      'co_filename': Result.FileName := StrArg;
      'co_name': Result.Name := StrArg;
      'co_qualname': Result.QualName := StrArg;
    else
      { a field that exists in Python, but not here }
      for S in CODE_FIELDS do
        if S = Name then
          raise ModelErr('the model has no ' + Name);
      raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
        'replace()', [Name]));
    end;
  end;
end;

{ binds a function to an object }
function TypesMethod(Func, Obj: TPyObj): TPyObj;
begin
  if not PyCallable(Func) then
    raise TypeErr('first argument must be callable');
  if (Obj = nil) or IsNone(Obj) then
    raise TypeErr('instance must not be None');
  Result := NewObj(okMethod);
  Result.Func := Func;
  Result.SelfObj := Obj;
end;

function MethodNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('method', Args, Kwargs, 2, 2);
  Result := TypesMethod(Args[0], Args[1]);
end;

{ a module without a body }
function TypesNewModule(const Name: string; Doc: TPyObj): TPyObj;
begin
  if Doc = nil then
    Doc := PyNone;
  Result := NewObj(okModule);
  Result.Name := Name;
  Result.Doc := Doc;
  { the attributes that each module has }
  { module_init_dict }
  NsSet(Result.Dict, '__name__', PyStr(Name));
  NsSet(Result.Dict, '__doc__', Doc);
  NsSet(Result.Dict, '__package__', PyNone);
  NsSet(Result.Dict, '__loader__', PyNone);
  NsSet(Result.Dict, '__spec__', PyNone);
end;

function ModuleNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := BindBuiltin('module', Args, Kwargs, ['name', 'doc'], 1);
  if not IsStrObj(A[0]) then
    raise TypeErr(Format('module() argument ''name'' must be str, not %s',
      [A[0].TypeName]));
  Result := TypesNewModule(A[0].Value.StringValue, A[1]);
end;

{ module.__dict__, for a module made by ModuleType }
function ModuleDict(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  V: TPyObj;
begin
  if (Length(Kwargs.Names) > 0) or
    not NsFind(Args[0].Dict, '__name__', V) then
    raise ModelErr('the model has no __dict__ of a loaded module');
  { the dict shares the entries as they are now }
  Result := PyDictOf(Args[0].Dict);
end;

{ nil makes an empty cell }
function TypesCell(Contents: TPyObj): TPyObj;
begin
  Result := NewObj(okInstance);
  Result.Cls := PyKindClass('cell');
  Result.Func := Contents;
end;

function CellNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('cell', Args, Kwargs, 0, 1);
  if Length(Args) = 0 then
    Result := TypesCell(nil)
  else
    Result := TypesCell(Args[0]);
end;

function CellRepr(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__repr__', Args, Kwargs, 1, 1);
  { the address is not known here }
  if Args[0].Func = nil then
    Result := PyStr('<cell at 0x?: empty>')
  else
    Result := PyStr(Format('<cell at 0x?: %s object at 0x?>',
      [Args[0].Func.TypeName]));
end;

function CellContents(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('cell_contents', Args, Kwargs, 1, 1);
  Result := Args[0].Func;
  if Result = nil then
    raise EPyValueError.Create('Cell is empty');
end;

{ ---- SimpleNamespace ---- }

function TypesSimpleNamespace(const Attrs: TPyNamespace): TPyObj;
begin
  Result := NewObj(okInstance);
  { its attributes are the namespace itself }
  Result.Cls := PyKindClass('SimpleNamespace');
  Result.Dict.Names := Copy(Attrs.Names);
  Result.Dict.Objs := Copy(Attrs.Objs);
end;

function IsNamespace(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okInstance) and PlainSubclass(O.Cls,
    PyKindClass('SimpleNamespace'));
end;

function NamespaceInit(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  I: Integer;
begin
  if Length(Args) <> 1 then
    raise TypeErr('no positional arguments expected');
  { each keyword becomes an attribute }
  for I := 0 to High(Kwargs.Names) do
    NsSet(Args[0].Dict, Kwargs.Names[I], Kwargs.Objs[I]);
  Result := PyNone;
end;

var
  { the namespaces whose repr is being made (Py_ReprEnter) }
  ReprActive: TPyObjArray = nil;

function NamespaceRepr(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  S: string;
  Parts: TStringArray;
  I: Integer;
begin
  CheckPositional('__repr__', Args, Kwargs, 1, 1);
  S := Args[0].Cls.Name;
  { this name for the class itself, but not for a subclass }
  if Args[0].Cls = PyKindClass('SimpleNamespace') then
    S := 'namespace';
  { it contains itself }
  if InObjs(ReprActive, Args[0]) then
    Exit(PyStr(S + '(...)'));
  AddObj(ReprActive, Args[0]);
  try
    Parts := nil;
    for I := 0 to High(Args[0].Dict.Names) do
      AddStr(Parts, Args[0].Dict.Names[I] + '=' +
        PyRepr(Args[0].Dict.Objs[I]));
  finally
    SetLength(ReprActive, High(ReprActive));
  end;
  Result := PyStr(S + '(' + JoinStr(Parts, ', ') + ')');
end;

function NamespaceEq(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__eq__', Args, Kwargs, 2, 2);
  { lets Python ask the other operand }
  if not IsNamespace(Args[1]) then
    Exit(PyNotImplemented);
  Result := BoolObj(TypesEq(Args[0], Args[1]));
end;

function NamespaceReduce(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__reduce__', Args, Kwargs, 1, 1);
  { the class, no arguments, and the state }
  Result := PyTupleOf(TPyObjArray.Create(Args[0].Cls, PyTupleOf(nil),
    PyDictOf(Args[0].Dict)));
end;

{ a view of a mapping that cannot be changed through it }
{ ---- mappingproxy ---- }

function IsMapping(O: TPyObj): Boolean;
var
  V: TPyObj;
begin
  case O.Kind of
    okDict, okMappingProxy, okGenericAlias: Result := True;
    { a string has __getitem__ too, so Python accepts it }
    okData: Result := (O.Value.Kind = jkString) or
      ((O.Value.Kind = jkObject) and (O.TypeName <> 'ellipsis') and
      (O.TypeName <> 'complex') and (O.TypeName <> 'set'));
    okInstance: Result := MroLookup(O.Cls, '__getitem__', V);
  else
    Result := False;
  end;
end;

function TypesMappingProxy(Mapping: TPyObj): TPyObj;
begin
  if not IsMapping(Mapping) then
    raise TypeErr(Format('mappingproxy() argument must be a mapping, ' +
      'not %s', [Mapping.TypeName]));
  { only a reference, so later changes can be seen }
  Result := NewObj(okMappingProxy);
  Result.Func := Mapping;
end;

function ProxyNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := TypesMappingProxy(BindBuiltin('mappingproxy', Args, Kwargs,
    ['mapping'], 1)[0]);
end;

{ the items the proxy shows now }
function ProxyDict(Proxy: TPyObj): TPyNamespace;
begin
  { a proxy of a proxy }
  while (Proxy.Kind = okMappingProxy) and (Proxy.Func <> nil) do
    Proxy := Proxy.Func;
  if Proxy.Kind = okMappingProxy then
    Result := Proxy.Dict
  else if not DictItems(Proxy, Result) then
    raise ModelErr(Format('the model cannot look into %s',
      [PyRepr(Proxy)]));
end;

function TypesProxyItem(Proxy: TPyObj; const Key: string): TPyObj;
begin
  if not NsFind(ProxyDict(Proxy), Key, Result) then
    raise EPyKeyError.Create(PyRepr(PyStr(Key)));
end;

function TypesProxyContains(Proxy: TPyObj; const Key: string): Boolean;
begin
  Result := NsIndex(ProxyDict(Proxy), Key) >= 0;
end;

function TypesProxyLen(Proxy: TPyObj): Integer;
begin
  Result := Length(ProxyDict(Proxy).Names);
end;

{ the str Key, or False for a value that is no key of a str-keyed dict }
function StrKey(O: TPyObj; out Key: string): Boolean;
begin
  Result := IsStrObj(O);
  Key := '';
  if Result then
    Key := O.Value.StringValue;
end;

function ProxyGetItem(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Key: string;
begin
  CheckPositional('__getitem__', Args, Kwargs, 2, 2);
  if not StrKey(Args[1], Key) then
    raise EPyKeyError.Create(PyRepr(Args[1]));
  Result := TypesProxyItem(Args[0], Key);
end;

function ProxyContains(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Key: string;
begin
  CheckPositional('__contains__', Args, Kwargs, 2, 2);
  Result := BoolObj(StrKey(Args[1], Key) and
    TypesProxyContains(Args[0], Key));
end;

function ProxyLength(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__len__', Args, Kwargs, 1, 1);
  Result := PyData(JsonInt(TypesProxyLen(Args[0])));
end;

function ProxyGet(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Key: string;
begin
  CheckPositional('get', Copy(Args, 1, MaxInt), Kwargs, 1, 2);
  { the default is optional }
  if StrKey(Args[1], Key) and NsFind(ProxyDict(Args[0]), Key, Result) then
    Exit;
  if Length(Args) > 2 then
    Result := Args[2]
  else
    Result := PyNone;
end;

function ProxyCopy(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Src, Ns: TPyNamespace;
begin
  if Length(Kwargs.Names) > 0 then
    raise TypeErr('mappingproxy.copy() takes no keyword arguments');
  if Length(Args) > 1 then
    raise TypeErr(Format('mappingproxy.copy() takes no arguments ' +
      '(%d given)', [Length(Args) - 1]));
  Src := ProxyDict(Args[0]);
  { a new dict that can be changed }
  Ns.Names := Copy(Src.Names);
  Ns.Objs := Copy(Src.Objs);
  Result := PyDictOf(Ns);
end;

{ ---- GenericAlias and the types that are not made by calling them ---- }

function TypesGenericAlias(Origin, Args: TPyObj): TPyObj;
begin
  Result := TypingGenericAlias(Origin, Args);
end;

function GenericAliasNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('GenericAlias', Args, Kwargs, 2, 2);
  Result := TypesGenericAlias(Args[0], Args[1]);
end;

function GenericAliasUnpacked(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__unpacked__', Args, Kwargs, 1, 1);
  { always False, as the model has no unpacked alias }
  Result := BoolObj(False);
end;

function GenericAliasMroEntries(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  CheckPositional('__mro_entries__', Args, Kwargs, 2, 2);
  Result := PyTupleOf(TPyObjArray.Create(Args[0].Func));
end;

function TracebackNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: TPyObjArray;
begin
  A := BindBuiltin('TracebackType', Args, Kwargs, ['tb_next', 'tb_frame',
    'tb_lasti', 'tb_lineno'], 4);
  { the model has no frames }
  raise TypeErr(Format('TracebackType() argument ''tb_frame'' must be ' +
    'frame, not %s', [A[1].TypeName]));
  Result := nil;
end;

function Singleton(const Name: string; Value: TPyObj;
  const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
begin
  { these types give their only object }
  if (Length(Args) > 0) or (Length(Kwargs.Names) > 0) then
    raise TypeErr(Name + ' takes no arguments');
  Result := Value;
end;

function EllipsisNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Singleton('EllipsisType', PyGetAttr(PyBuiltins, 'Ellipsis'),
    Args, Kwargs);
end;

function NoneNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Singleton('NoneType', PyNone, Args, Kwargs);
end;

function NotImplementedNew(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := Singleton('NotImplementedType', PyNotImplemented, Args,
    Kwargs);
end;

{ ---- equality ---- }

function NsEq(const A, B: TPyNamespace): Boolean;
var
  I: Integer;
  V: TPyObj;
begin
  { the order does not matter }
  if Length(A.Names) <> Length(B.Names) then
    Exit(False);
  for I := 0 to High(A.Names) do
    if not NsFind(B, A.Names[I], V) or not TypesEq(A.Objs[I], V) then
      Exit(False);
  Result := True;
end;

{ the first code object of a row of copies }
function CodeRoot(Code: TPyObj): TPyObj;
begin
  Result := Code.Func;
  if Result = nil then
    Result := Code;
end;

function TypesEq(A, B: TPyObj): Boolean;
var
  X, Y: TPyNamespace;
  I: Integer;
  S, T: TPyObjArray;
begin
  if A = B then
    Exit(True);
  { a mappingproxy compares what it shows }
  if (A.Kind = okMappingProxy) or (B.Kind = okMappingProxy) then
  begin
    { look behind the proxies }
    while (A.Kind = okMappingProxy) and (A.Func <> nil) do
      A := A.Func;
    while (B.Kind = okMappingProxy) and (B.Func <> nil) do
      B := B.Func;
    if A.Kind = okMappingProxy then
      A := PyDictOf(A.Dict);
    if B.Kind = okMappingProxy then
      B := PyDictOf(B.Dict);
    Exit(TypesEq(A, B));
  end;
  if ((A.Kind = okDict) or (B.Kind = okDict)) and DictItems(A, X) and
    DictItems(B, Y) then
    Exit(NsEq(X, Y));
  { sequences of which one is a literal and one has objects }
  if ((A.Kind = okTuple) or (B.Kind = okTuple)) and
    (A.TypeName = B.TypeName) and (A.SetType = '') then
  begin
    S := SeqOf(A);
    T := SeqOf(B);
    if Length(S) <> Length(T) then
      Exit(False);
    for I := 0 to High(S) do
      if not TypesEq(S[I], T[I]) then
        Exit(False);
    Exit(True);
  end;
  if (A.Kind = okMethod) and (B.Kind = okMethod) then
    { the same object is needed, an equal one is not enough }
    Exit((A.SelfObj = B.SelfObj) and TypesEq(A.Func, B.Func));
  if (A.Kind = okCode) and (B.Kind = okCode) then
    { the fields that replace can change, but not the file name }
    Exit((CodeRoot(A) = CodeRoot(B)) and (A.Name = B.Name) and
      (A.ArgCount = B.ArgCount) and (A.PosOnlyCount = B.PosOnlyCount) and
      (A.KwOnlyCount = B.KwOnlyCount) and (A.Flags = B.Flags) and
      (A.FirstLineno = B.FirstLineno));
  if (A.Kind = okInstance) and (B.Kind = okInstance) then
  begin
    if IsNamespace(A) and IsNamespace(B) then
      Exit(NsEq(A.Dict, B.Dict));
    { cells compare their contents; empty ones are equal }
    if (A.Cls = B.Cls) and (A.Cls = PyKindClass('cell')) then
      Exit(((A.Func = nil) and (B.Func = nil)) or ((A.Func <> nil) and
        (B.Func <> nil) and TypesEq(A.Func, B.Func)));
  end;
  { all other kinds }
  Result := TypingEq(A, B);
end;

{ ---- the module ---- }

{ gives the attribute Name of the class Owner its Pascal function }
procedure SetNative(Owner: TPyObj; const Name: string;
  Func: TPyNativeFunc);
var
  F: TPyObj;
begin
  if not NsFind(Owner.Dict, Name, F) then
    raise ModelErr(Format('no %s in %s', [Name, Owner.Name]));
  { the def in the source has the name, here comes the body }
  F.Native := Func;
end;

type
  TKindName = record
    Name, Kind: string;
  end;

const
  { the names of types.py and the types they are }
  KIND_NAMES: array[0..25] of TKindName = (
    (Name: 'FunctionType'; Kind: 'function'),
    (Name: 'LambdaType'; Kind: 'function'),
    (Name: 'CodeType'; Kind: 'code'),
    (Name: 'MappingProxyType'; Kind: 'mappingproxy'),
    (Name: 'SimpleNamespace'; Kind: 'SimpleNamespace'),
    (Name: 'CellType'; Kind: 'cell'),
    (Name: 'GeneratorType'; Kind: 'generator'),
    (Name: 'CoroutineType'; Kind: 'coroutine'),
    (Name: 'AsyncGeneratorType'; Kind: 'async_generator'),
    (Name: 'MethodType'; Kind: 'method'),
    (Name: 'BuiltinFunctionType'; Kind: 'builtin_function_or_method'),
    (Name: 'BuiltinMethodType'; Kind: 'builtin_function_or_method'),
    (Name: 'WrapperDescriptorType'; Kind: 'wrapper_descriptor'),
    (Name: 'MethodWrapperType'; Kind: 'method-wrapper'),
    (Name: 'MethodDescriptorType'; Kind: 'method_descriptor'),
    (Name: 'ClassMethodDescriptorType'; Kind: 'classmethod_descriptor'),
    (Name: 'ModuleType'; Kind: 'module'),
    (Name: 'TracebackType'; Kind: 'traceback'),
    (Name: 'FrameType'; Kind: 'frame'),
    (Name: 'GetSetDescriptorType'; Kind: 'getset_descriptor'),
    (Name: 'MemberDescriptorType'; Kind: 'member_descriptor'),
    (Name: 'GenericAlias'; Kind: 'GenericAlias'),
    (Name: 'UnionType'; Kind: 'UnionType'),
    (Name: 'EllipsisType'; Kind: 'ellipsis'),
    (Name: 'NoneType'; Kind: 'NoneType'),
    (Name: 'NotImplementedType'; Kind: 'NotImplementedType'));

procedure AfterLoad(M: TPyObj);
var
  C: TPyObj;
  I: Integer;
begin
  TypesMod := M;
  TypesGeneration := PyObjectsGeneration;
  ReprActive := nil;
  { names for the types of the interpreter }
  for I := 0 to High(KIND_NAMES) do
    NsSet(M.Dict, KIND_NAMES[I].Name, PyKindClass(KIND_NAMES[I].Kind));
  { the functions of the module }
  SetNative(M, 'new_class', @NewClass_);
  SetNative(M, 'resolve_bases', @ResolveBases_);
  SetNative(M, 'prepare_class', @PrepareClass_);
  SetNative(M, '_calculate_meta', @CalculateMeta_);
  SetNative(M, 'get_original_bases', @GetOriginalBases_);
  SetNative(M, 'coroutine', @Coroutine_);
  { the methods of the two classes }
  C := PyGetAttr(M, 'DynamicClassAttribute');
  SetNative(C, '__init__', @DcaInit);
  SetNative(C, '__get__', @DcaGet);
  SetNative(C, '__set__', @DcaSet);
  SetNative(C, '__delete__', @DcaDelete);
  SetNative(C, 'getter', @DcaGetter);
  SetNative(C, 'setter', @DcaSetter);
  SetNative(C, 'deleter', @DcaDeleter);
  C := PyGetAttr(M, '_GeneratorWrapper');
  SetNative(C, '__init__', @GwInit);
  SetNative(C, 'send', @GwSend);
  SetNative(C, 'throw', @GwThrow);
  SetNative(C, 'close', @GwClose);
  SetNative(C, '__next__', @GwNext);
  SetNative(C, '__iter__', @GwIter);
  { the constructors, methods and getters of the built-in types }
  PyKindClass('function').Native := @FunctionNew;
  C := PyKindClass('code');
  C.Native := @CodeNew;
  SetNative(C, 'replace', @CodeReplace);
  PyKindClass('method').Native := @MethodNew;
  C := PyKindClass('module');
  C.Native := @ModuleNew;
  SetNative(C, '__dict__', @ModuleDict);
  C := PyKindClass('cell');
  C.Native := @CellNew;
  SetNative(C, '__repr__', @CellRepr);
  SetNative(C, 'cell_contents', @CellContents);
  C := PyKindClass('SimpleNamespace');
  SetNative(C, '__init__', @NamespaceInit);
  SetNative(C, '__repr__', @NamespaceRepr);
  SetNative(C, '__eq__', @NamespaceEq);
  SetNative(C, '__reduce__', @NamespaceReduce);
  C := PyKindClass('mappingproxy');
  C.Native := @ProxyNew;
  SetNative(C, '__getitem__', @ProxyGetItem);
  SetNative(C, '__contains__', @ProxyContains);
  SetNative(C, '__len__', @ProxyLength);
  SetNative(C, 'get', @ProxyGet);
  SetNative(C, 'copy', @ProxyCopy);
  C := PyKindClass('GenericAlias');
  C.Native := @GenericAliasNew;
  SetNative(C, '__unpacked__', @GenericAliasUnpacked);
  SetNative(C, '__mro_entries__', @GenericAliasMroEntries);
  PyKindClass('traceback').Native := @TracebackNew;
  PyKindClass('ellipsis').Native := @EllipsisNew;
  PyKindClass('NoneType').Native := @NoneNew;
  PyKindClass('NotImplementedType').Native := @NotImplementedNew;
end;

function TypesModule: TPyObj;
begin
  { first use, or the model was reset }
  if (TypesMod = nil) or (TypesGeneration <> PyObjectsGeneration) then
    PyModule('types');
  Result := TypesMod;
end;

initialization
  { the source is loaded when the module is first needed }
  PyRegisterModuleSource('types', 'types.py', TYPES_SOURCE, @AfterLoad);

end.
