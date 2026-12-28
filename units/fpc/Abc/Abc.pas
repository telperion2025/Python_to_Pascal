unit Abc;

{ Abc - Pascal port of Python's abc module.

  Translated from CPython 3.12 Lib/_py_abc.py (the pure-Python ABCMeta
  that Modules/_abc.c implements in C for Lib/abc.py) and the rest of
  Lib/abc.py, over the shared object model of the PyObjects unit: the
  classes are those of modules PyLoadModule ran, or of the modelled
  modules, and ABCMeta is abc.ABCMeta there.

  - abc.ABCMeta.register, __instancecheck__, __subclasscheck__,
    _abc_registry_clear and _abc_caches_clear, abc.get_cache_token and
    abc.update_abstractmethods are functions of the modelled abc module
    written here in Pascal (PyRegisterNative), so a module the model
    runs can call them: `X.register(Y)` as a statement and `@X.register`
    on a class are run.
  - AbcRegister, AbcInstanceCheck, AbcSubclassCheck, AbcGetCacheToken,
    AbcRegistryClear, AbcCachesClear and AbcUpdateAbstractMethods are
    the same for Pascal; PyIsInstance and PyIsSubclass are the
    built-ins isinstance and issubclass, which call the checks of an
    ABC.
  - ABCMeta.__new__ (the abstract methods of a class, and object()
    refusing to instantiate a class that has some) is in PyObjects;
    abstractmethod, abstractclassmethod, abstractstaticmethod and
    abstractproperty are its decorators. AbcAbstractMethods gives
    __abstractmethods__.

  Documented gaps and adaptations:
  - The registry and the caches are lists of the classes (WeakSets in
    CPython; the model's objects live until PyObjectsReset anyway). The
    state of an ABC is made at its first use, with the counter of then
    as its negative-cache version: the negative cache is empty at that
    point either way.
  - A __subclasshook__ written in Python is not run (the model does not
    run function bodies): issubclass raises EPyObjectsError for it.
    AbcSetSubclassHook gives a class a __subclasshook__ written in
    Pascal; it answers True or False data, or nil for NotImplemented.
  - get_cache_token is a Python function here (a built-in of _abc in
    CPython), and _dump_registry is not ported: it prints the reprs of
    WeakSets, which carry addresses.
  - An instance is of its class: there is no __class__ that differs
    from type(instance).
  - isinstance and issubclass call a metaclass's __instancecheck__ or
    __subclasscheck__ written in Pascal (typing's _ProtocolMeta and
    _TypedDictMeta) as PyObject_IsInstance does; AbcInCheck says an
    ABCMeta subclass check is running (for typing's
    _allow_reckless_class_checks).

  The Pascal API of the earlier port stays as a thin layer over the
  model: a Pascal class stands for a model class of the same name, in
  a module named after its unit, whose base is the class of its
  ClassParent and whose metaclass is ABCMeta, so that any of them can
  register virtual subclasses; TObject is object, nil is None (for a
  class) and an instance of nil is None. AbcBindPascalClass makes a
  Pascal class stand for a given model class instead (the Numbers unit
  binds TReal to numbers.Real). TABC is a marker base, as
  before: a Pascal abstract method already stops instantiation. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, PyObjects;

type
  EABCTypeError = class(EPyTypeError);

  { Marker base mirroring abc.ABC. }
  TABC = class
  end;

  TABCMeta = class
  private
    FBase: TClass;
  public
    constructor Create(Base: TClass);
    function RegisterClass(Sub: TClass): TClass;
    function IsSubclass(Sub: TClass): Boolean;
    function IsInstance(Obj: TObject): Boolean;
    function CacheToken: Int64;
    property BaseClass: TClass read FBase;
  end;

{ ---- abc over the object model ---- }

{ abc.get_cache_token(): changes with every register() on any ABC }
function AbcGetCacheToken: Int64;
{ ABCMeta.register(Cls, Subclass): Subclass }
function AbcRegister(Cls, Subclass: TPyObj): TPyObj;
{ ABCMeta.__instancecheck__ and __subclasscheck__ }
function AbcInstanceCheck(Cls, Instance: TPyObj): Boolean;
function AbcSubclassCheck(Cls, Subclass: TPyObj): Boolean;
{ ABCMeta._abc_registry_clear and _abc_caches_clear }
procedure AbcRegistryClear(Cls: TPyObj);
procedure AbcCachesClear(Cls: TPyObj);
{ abc.update_abstractmethods(Cls): Cls }
function AbcUpdateAbstractMethods(Cls: TPyObj): TPyObj;
{ sorted(Cls.__abstractmethods__); EPyAttributeError for a class that
  has none }
function AbcAbstractMethods(Cls: TPyObj): TStringArray;
{ gives Cls the classmethod __subclasshook__ Hook }
procedure AbcSetSubclassHook(Cls: TPyObj; Hook: TPyNativeFunc);
{ the built-ins isinstance and issubclass; ClassInfo may be a tuple }
function PyIsInstance(Obj, ClassInfo: TPyObj): Boolean;
function PyIsSubclass(Cls, ClassInfo: TPyObj): Boolean;
type
  { isinstance(Obj, Form) or issubclass(Obj, Form) for a Form that is no
    class; False when it does not know the Form }
  TAbcFormCheck = function(Obj, Form: TPyObj; IsInstance: Boolean;
    out Answer: Boolean): Boolean;
var
  { the forms of typing, set by the Typing unit }
  AbcFormCheck: TAbcFormCheck = nil;

{ True while an ABCMeta.__subclasscheck__ runs: it calls issubclass on
  the registry and the subclasses (typing's _allow_reckless_class_checks
  sees the abc module as the caller then) }
function AbcInCheck: Boolean;
{ the model class a Pascal class stands for }
function AbcClassOf(C: TClass): TPyObj;

type
  TAbcClassResolver = function: TPyObj;

{ makes the Pascal class C stand for the model class Resolve gives,
  such as numbers.Real for TReal of the Numbers unit }
procedure AbcBindPascalClass(C: TClass; Resolve: TAbcClassResolver);

{ ---- the Pascal API ---- }

{ Global cache token (abc.get_cache_token). }
function ABCCacheToken: Int64;
{ Base.register(Sub), issubclass(Sub, Base), isinstance(Obj, Base) }
function ABCRegister(Base, Sub: TClass): TClass;
function ABCIsSubclass(Sub, Base: TClass): Boolean;
function ABCIsInstance(Obj: TObject; Base: TClass): Boolean;

implementation

uses
  Json;

var
  { goes up with every registration, so that old negative answers are not
    trusted any more }
  { ABCMeta._abc_invalidation_counter }
  InvalidationCounter: Int64 = 0;
  { how deep the checks call each other; more than 0 while one is running }
  CheckDepth: Integer = 0;

function AbcInCheck: Boolean;
begin
  Result := CheckDepth > 0;
end;

function TypeErr(const Msg: string): EABCTypeError;
begin
  Result := EABCTypeError.Create(Msg);
end;

function IsType(O: TPyObj): Boolean;
begin
  Result := (O <> nil) and (O.Kind = okClass);
end;

{ whether the class was made by ABCMeta or by a metaclass derived from it }
function IsABC(Cls: TPyObj): Boolean;
var
  Mro: TPyObjArray;
  I: Integer;
begin
  Result := False;
  if not IsType(Cls) or (Cls.MetaClass = nil) then
    Exit;
  Mro := ComputeMro(Cls.MetaClass);
  for I := 0 to High(Mro) do
    if (Mro[I].ModuleName = 'abc') and (Mro[I].Name = 'ABCMeta') then
      Exit(True);
end;

function PyBool(B: Boolean): TPyObj;
begin
  Result := PyData(JsonBool(B));
end;

{ _abc_init: the registry and the caches }
procedure AbcInit(Cls: TPyObj);
begin
  { only once for each class }
  if Cls.AbcReady then
    Exit;
  Cls.AbcRegistry := nil;
  Cls.AbcCache := nil;
  Cls.AbcNegativeCache := nil;
  { the negative cache is empty, but it is up to date }
  Cls.AbcNegativeCacheVersion := InvalidationCounter;
  Cls.AbcReady := True;
end;

function AbcGetCacheToken: Int64;
begin
  Result := InvalidationCounter;
end;

function AbcRegister(Cls, Subclass: TPyObj): TPyObj;
begin
  if not IsType(Subclass) then
    raise TypeErr('Can only register classes');
  if PyIsSubclass(Subclass, Cls) then
    Exit(Subclass);  { Already a subclass }
  { Subtle: test for cycles *after* testing for "already a subclass";
    this means we allow X.register(X) and interpret it as a no-op. }
  if PyIsSubclass(Cls, Subclass) then
    { This would create a cycle, which is bad for the algorithm below }
    raise EPyRuntimeError.Create('Refusing to create an inheritance cycle');
  AbcInit(Cls);
  { a class is registered once only }
  if not InObjs(Cls.AbcRegistry, Subclass) then
    AddObj(Cls.AbcRegistry, Subclass);
  Inc(InvalidationCounter);  { Invalidate negative cache }
  Result := Subclass;
end;

{ __instancecheck__ with instance.__class__ = type(instance) = Subclass }
function InstanceCheckOfType(Cls, Subclass: TPyObj): Boolean;
{ the answers of earlier checks come first, because a check can take long }
begin
  AbcInit(Cls);
  { Inline the cache checking }
  if InObjs(Cls.AbcCache, Subclass) then
    Exit(True);
  { a negative answer only counts when nothing was registered since then }
  if (Cls.AbcNegativeCacheVersion = InvalidationCounter) and
    InObjs(Cls.AbcNegativeCache, Subclass) then
    Exit(False);
  { Fall back to the subclass check. }
  Result := AbcSubclassCheck(Cls, Subclass);
end;

function AbcInstanceCheck(Cls, Instance: TPyObj): Boolean;
begin
  Result := InstanceCheckOfType(Cls, PyTypeOf(Instance));
end;

{ cls.__subclasshook__(subclass): True, False, or nil for NotImplemented }
function SubclassHook(Cls, Subclass: TPyObj): TPyObj;
var
  Hook: TPyObj;
begin
  Hook := PyGetAttrDef(Cls, '__subclasshook__', nil);
  { object.__subclasshook__ answers NotImplemented }
  if (Hook = nil) or (Hook.Kind = okBuiltin) then
    Exit(nil);
  { only functions written in Pascal can be called here }
  if not PyIsNative(Hook) then
    raise EPyObjectsError.CreateFmt('the model cannot call %s',
      [PyRepr(Hook)]);
  Result := PyCall(Hook, TPyObjArray.Create(Subclass), Default(TPyNamespace));
  if Result = PyObjects.PyNotImplemented then
    Result := nil;
end;

function SubclassCheck(Cls, Subclass: TPyObj): Boolean; forward;

{ count the check, also when it raises an exception }
function AbcSubclassCheck(Cls, Subclass: TPyObj): Boolean;
begin
  Inc(CheckDepth);
  try
    Result := SubclassCheck(Cls, Subclass);
  finally
    Dec(CheckDepth);
  end;
end;

function SubclassCheck(Cls, Subclass: TPyObj): Boolean;
var
  Ok: TPyObj;
  Items: TPyObjArray;
  I: Integer;
begin
  if not IsType(Subclass) then
    raise TypeErr('issubclass() arg 1 must be a class');
  AbcInit(Cls);
  { Check cache }
  { a positive answer stays true for ever }
  if InObjs(Cls.AbcCache, Subclass) then
    Exit(True);
  { Check negative cache; may have to invalidate }
  if Cls.AbcNegativeCacheVersion < InvalidationCounter then
  begin
    { Invalidate the negative cache }
    Cls.AbcNegativeCache := nil;
    Cls.AbcNegativeCacheVersion := InvalidationCounter;
  end
  else if InObjs(Cls.AbcNegativeCache, Subclass) then
    Exit(False);
  { Check the subclass hook }
  Ok := SubclassHook(Cls, Subclass);
  if Ok <> nil then
  begin
    { the hook answered, but not with True or False }
    if (Ok.Kind <> okData) or (Ok.Value.Kind <> jkBool) then
      raise EPyObjectsError.Create('__subclasshook__ must return a bool ' +
        'or NotImplemented');
    Result := Ok.Value.BoolValue;
    if Result then
      AddObj(Cls.AbcCache, Subclass)
    else
      AddObj(Cls.AbcNegativeCache, Subclass);
    Exit;
  end;
  { Check if it's a direct subclass }
  if InObjs(ComputeMro(Subclass), Cls) then
  begin
    AddObj(Cls.AbcCache, Subclass);
    Exit(True);
  end;
  { Check if it's a subclass of a registered class (recursive) }
  { a copy, because the calls below can change the list }
  Items := Copy(Cls.AbcRegistry);
  for I := 0 to High(Items) do
    if PyIsSubclass(Subclass, Items[I]) then
    begin
      AddObj(Cls.AbcCache, Subclass);
      Exit(True);
    end;
  { Check if it's a subclass of a subclass (recursive) }
  Items := PySubclasses(Cls);
  for I := 0 to High(Items) do
    if PyIsSubclass(Subclass, Items[I]) then
    begin
      AddObj(Cls.AbcCache, Subclass);
      Exit(True);
    end;
  { No dice; update negative cache }
  { remember that too; the next registration makes it invalid }
  AddObj(Cls.AbcNegativeCache, Subclass);
  Result := False;
end;

procedure AbcRegistryClear(Cls: TPyObj);
begin
  AbcInit(Cls);
  Cls.AbcRegistry := nil;
end;

procedure AbcCachesClear(Cls: TPyObj);
begin
  AbcInit(Cls);
  Cls.AbcCache := nil;
  Cls.AbcNegativeCache := nil;
end;

function AbcUpdateAbstractMethods(Cls: TPyObj): TPyObj;
var
  Abstracts: TStringArray;
  Bases: TPyObjArray;
  I, J: Integer;
begin
  if not IsType(Cls) or not Cls.HasAbstractMethods then
    Exit(Cls);
  Abstracts := nil;
  { Check the existing abstract methods of the parents, keep only the
    ones that are not implemented. }
  Bases := Cls.Bases;
  for I := 0 to High(Bases) do
    if Bases[I].HasAbstractMethods then
      for J := 0 to High(Bases[I].AbstractMethods) do
        { the name may be implemented now, or still be abstract }
        if PyIsAbstract(PyGetAttrDef(Cls, Bases[I].AbstractMethods[J],
          nil)) and not InStrs(Abstracts, Bases[I].AbstractMethods[J]) then
          AddStr(Abstracts, Bases[I].AbstractMethods[J]);
  { Also add any other newly added abstract methods. }
  for I := 0 to High(Cls.Dict.Names) do
    if PyIsAbstract(Cls.Dict.Objs[I]) and not
      InStrs(Abstracts, Cls.Dict.Names[I]) then
      AddStr(Abstracts, Cls.Dict.Names[I]);
  Cls.AbstractMethods := Abstracts;
  Result := Cls;
end;

function AbcAbstractMethods(Cls: TPyObj): TStringArray;
var
  I, J: Integer;
  T: string;
{ nothing to do for a class without abstract methods }
begin
  if not IsType(Cls) or not Cls.HasAbstractMethods then
    raise EPyAttributeError.Create('__abstractmethods__');
  Result := Copy(Cls.AbstractMethods);
  { sorted by name, because Python keeps them in a set without an order }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > T) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

procedure AbcSetSubclassHook(Cls: TPyObj; Hook: TPyNativeFunc);
var
  Globals, F, CM: TPyObj;
begin
  Globals := PyModule(Cls.ModuleName);
  { a module that is not known: the builtins do as well }
  if Globals = nil then
    Globals := PyBuiltins;
  F := PyMakeNative('def __subclasshook__(cls, C):' + #10 + '    pass' +
    #10, Globals, Cls.QualName + '.', Hook);
  { a hook is a class method, so it gets the class as its first argument }
  CM := NewObj(okClassMethod);
  CM.Func := F;
  NsSet(Cls.Dict, '__subclasshook__', CM);
end;

{ ---- isinstance and issubclass ---- }

function IsClassInfo(O: TPyObj): Boolean;
begin
  Result := IsType(O) or (O.Kind = okTuple);
end;

{ object_isinstance and recursive_issubclass of Objects/abstract.c }
function TypeIsSubclass(Sub, Cls: TPyObj): Boolean;
begin
  Result := (Sub = Cls) or InObjs(ComputeMro(Sub), Cls);
end;

function IsInstanceOfType(Tp, ClassInfo: TPyObj): Boolean;
var
  I: Integer;
begin
  { Quick test for an exact match }
  if Tp = ClassInfo then
    Exit(True);
  if ClassInfo.Kind = okTuple then
  begin
    for I := 0 to High(ClassInfo.Items) do
      if IsInstanceOfType(Tp, ClassInfo.Items[I]) then
        Exit(True);
    Exit(False);
  end;
  if IsABC(ClassInfo) then
    Exit(InstanceCheckOfType(ClassInfo, Tp));
  if not IsType(ClassInfo) then
    raise TypeErr('isinstance() arg 2 must be a type, a tuple of types, ' +
      'or a union');
  Result := TypeIsSubclass(Tp, ClassInfo);
end;

{ the __instancecheck__ or __subclasscheck__ of the metaclass of Cls
  when one written in Pascal overrides ABCMeta's and type's }
function MetaCheck(Cls: TPyObj; const Name: string; out F: TPyObj): Boolean;
var
  Mro: TPyObjArray;
  I: Integer;
begin
  Result := False;
  if not IsType(Cls) or (Cls.MetaClass = nil) then
    Exit;
  Mro := ComputeMro(Cls.MetaClass);
  for I := 0 to High(Mro) do
    if NsFind(Mro[I].Dict, Name, F) then
      Exit(PyIsNative(F) and not ((Mro[I].ModuleName = 'abc') and
        (Mro[I].Name = 'ABCMeta')));
end;

{ only the boolean True counts here }
function Truth(O: TPyObj): Boolean;
begin
  Result := (O.Kind = okData) and (O.Value.Kind = jkBool) and
    O.Value.BoolValue;
end;

{ PyObject_IsInstance: an exact match, a tuple, the metaclass's
  __instancecheck__ }
function PyIsInstance(Obj, ClassInfo: TPyObj): Boolean;
var
  F: TPyObj;
  I: Integer;
begin
  { the quick answer, before anything is called }
  if PyTypeOf(Obj) = ClassInfo then
    Exit(True);
  if ClassInfo.Kind = okTuple then
  begin
    for I := 0 to High(ClassInfo.Items) do
      if PyIsInstance(Obj, ClassInfo.Items[I]) then
        Exit(True);
    Exit(False);
  end;
  if not IsType(ClassInfo) and Assigned(AbcFormCheck) and
    AbcFormCheck(Obj, ClassInfo, True, Result) then
    Exit;
  { the metaclass has its own check }
  if MetaCheck(ClassInfo, '__instancecheck__', F) then
    Exit(Truth(PyCall(F, TPyObjArray.Create(ClassInfo, Obj),
      Default(TPyNamespace))));
  Result := IsInstanceOfType(PyTypeOf(Obj), ClassInfo);
end;

function PyIsSubclass(Cls, ClassInfo: TPyObj): Boolean;
var
  I: Integer;
  F: TPyObj;
begin
  if ClassInfo.Kind = okTuple then
  begin
    for I := 0 to High(ClassInfo.Items) do
      if PyIsSubclass(Cls, ClassInfo.Items[I]) then
        Exit(True);
    Exit(False);
  end;
  { typing.Any is a class without anything of its own }
  if (Cls.TypingForm = 'special') and (Cls.Name = 'Any') and
    (Cls <> ClassInfo) then
    Cls := PyObjects.PyObjectClass;
  if not IsType(ClassInfo) and Assigned(AbcFormCheck) and
    AbcFormCheck(Cls, ClassInfo, False, Result) then
    Exit;
  if MetaCheck(ClassInfo, '__subclasscheck__', F) then
    Exit(Truth(PyCall(F, TPyObjArray.Create(ClassInfo, Cls),
      Default(TPyNamespace))));
  { an abstract base class asks its registry and its caches }
  if IsABC(ClassInfo) then
    Exit(AbcSubclassCheck(ClassInfo, Cls));
  if not IsType(Cls) then
    raise TypeErr('issubclass() arg 1 must be a class');
  if not IsClassInfo(ClassInfo) then
    raise TypeErr('issubclass() arg 2 must be a class, a tuple of ' +
      'classes, or a union');
  Result := TypeIsSubclass(Cls, ClassInfo);
end;

{ ---- the functions of the modelled abc module ---- }

function ArgCount(const Args: TPyObjArray; N: Integer;
  const Name: string): Boolean;
{ with the words of Python for a wrong number of arguments }
begin
  if Length(Args) <> N then
    raise TypeErr(Format('%s() takes %d positional arguments but %d were ' +
      'given', [Name, N, Length(Args)]));
  Result := True;
end;

function NativeRegister(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 2, 'register');
  Result := AbcRegister(Args[0], Args[1]);
end;

function NativeInstanceCheck(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 2, '__instancecheck__');
  Result := PyBool(AbcInstanceCheck(Args[0], Args[1]));
end;

function NativeSubclassCheck(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 2, '__subclasscheck__');
  Result := PyBool(AbcSubclassCheck(Args[0], Args[1]));
end;

function NativeRegistryClear(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 1, '_abc_registry_clear');
  AbcRegistryClear(Args[0]);
  Result := PyNone;
end;

function NativeCachesClear(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 1, '_abc_caches_clear');
  AbcCachesClear(Args[0]);
  Result := PyNone;
end;

function NativeGetCacheToken(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 0, 'get_cache_token');
  Result := PyData(JsonInt(InvalidationCounter));
end;

function NativeUpdateAbstractMethods(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  ArgCount(Args, 1, 'update_abstractmethods');
  Result := AbcUpdateAbstractMethods(Args[0]);
end;

{ the signature and the docstring are given as Python source, so that inspect
  shows the same as for the real module }
procedure RegisterNatives;
const
  NL = #10;
begin
  PyRegisterNative('abc.ABCMeta',
    'def register(cls, subclass):' + NL +
    '    """Register a virtual subclass of an ABC.' + NL + NL +
    '    Returns the subclass, to allow usage as a class decorator.' + NL +
    '    """' + NL, @NativeRegister);
  PyRegisterNative('abc.ABCMeta',
    'def __instancecheck__(cls, instance):' + NL +
    '    """Override for isinstance(instance, cls)."""' + NL,
    @NativeInstanceCheck);
  PyRegisterNative('abc.ABCMeta',
    'def __subclasscheck__(cls, subclass):' + NL +
    '    """Override for issubclass(subclass, cls)."""' + NL,
    @NativeSubclassCheck);
  PyRegisterNative('abc.ABCMeta',
    'def _abc_registry_clear(cls):' + NL +
    '    """Clear the registry (for debugging or testing)."""' + NL,
    @NativeRegistryClear);
  PyRegisterNative('abc.ABCMeta',
    'def _abc_caches_clear(cls):' + NL +
    '    """Clear the caches (for debugging or testing)."""' + NL,
    @NativeCachesClear);
  PyRegisterNative('abc',
    'def get_cache_token():' + NL +
    '    """Returns the current ABC cache token.' + NL + NL +
    '    The token is an opaque object (supporting equality testing) ' +
    'identifying the' + NL +
    '    current version of the ABC cache for virtual subclasses. The ' +
    'token changes' + NL +
    '    with every call to ``register()`` on any ABC.' + NL +
    '    """' + NL, @NativeGetCacheToken);
  PyRegisterNative('abc',
    'def update_abstractmethods(cls):' + NL +
    '    """Recalculate the set of abstract methods of an abstract ' +
    'class.' + NL + NL +
    '    If a class has had one of its abstract methods implemented ' +
    'after the' + NL +
    '    class was created, the method will not be considered ' +
    'implemented until' + NL +
    '    this function is called. Alternatively, if a new abstract ' +
    'method has been' + NL +
    '    added to the class, it will only be considered an abstract ' +
    'method of the' + NL +
    '    class after this function is called.' + NL + NL +
    '    This function should be called before any use is made of the ' +
    'class,' + NL +
    '    usually in class decorators that add methods to the subject ' +
    'class.' + NL + NL +
    '    Returns cls, to allow usage as a class decorator.' + NL + NL +
    '    If cls is not an instance of ABCMeta, does nothing.' + NL +
    '    """' + NL, @NativeUpdateAbstractMethods);
end;

{ ---- the Pascal classes in the model ---- }

{ a Pascal class and its object in the model }
type
  TClassRow = record
    C: TClass;
    O: TPyObj;
  end;

  { a Pascal class that has a Python class of its own, and the function that
    finds it }
  TBindRow = record
    C: TClass;
    Resolve: TAbcClassResolver;
  end;

var
  { every class gets its object only once, so that the caches work }
  ClassRows: array of TClassRow;
  ClassRowsGeneration: Integer = -1;
  BindRows: array of TBindRow;

procedure AbcBindPascalClass(C: TClass; Resolve: TAbcClassResolver);
begin
  SetLength(BindRows, Length(BindRows) + 1);
  BindRows[High(BindRows)].C := C;
  BindRows[High(BindRows)].Resolve := Resolve;
end;

function AbcClassOf(C: TClass): TPyObj;
var
  I: Integer;
  Base: TPyObj;
begin
  if C = nil then
    Exit(PyNone);
  { makes sure that the model exists }
  PyBuiltins;
  if C = TObject then
    Exit(PyObjectClass);
  { the model was built anew: the old objects do not belong to it }
  if ClassRowsGeneration <> PyObjectsGeneration then
  begin
    ClassRows := nil;
    ClassRowsGeneration := PyObjectsGeneration;
  end;
  for I := 0 to High(ClassRows) do
    if ClassRows[I].C = C then
      Exit(ClassRows[I].O);
  { a class with a counterpart in Python }
  for I := 0 to High(BindRows) do
    if BindRows[I].C = C then
    begin
      Result := BindRows[I].Resolve();
      SetLength(ClassRows, Length(ClassRows) + 1);
      ClassRows[High(ClassRows)].C := C;
      ClassRows[High(ClassRows)].O := Result;
      Exit;
    end;
  { any other class: its parent first, then an object with the same name and
    module }
  Base := AbcClassOf(C.ClassParent);
  Result := NewObj(okClass);
  Result.Name := C.ClassName;
  Result.QualName := C.ClassName;
  Result.ModuleName := C.UnitName;
  Result.Bases := TPyObjArray.Create(Base);
  { all of them are treated as abstract base classes, so that every one can
    register others }
  Result.MetaClass := PyGetAttr(PyModule('abc'), 'ABCMeta');
  Result.HasAbstractMethods := True;
  SetLength(ClassRows, Length(ClassRows) + 1);
  ClassRows[High(ClassRows)].C := C;
  ClassRows[High(ClassRows)].O := Result;
end;

function ABCCacheToken: Int64;
begin
  Result := AbcGetCacheToken;
end;

function ABCRegister(Base, Sub: TClass): TClass;
begin
  AbcRegister(AbcClassOf(Base), AbcClassOf(Sub));
  Result := Sub;
end;

function ABCIsSubclass(Sub, Base: TClass): Boolean;
begin
  Result := PyIsSubclass(AbcClassOf(Sub), AbcClassOf(Base));
end;

function ABCIsInstance(Obj: TObject; Base: TClass): Boolean;
begin
  { nil stands for None }
  if Obj = nil then
    Exit(PyIsInstance(PyNone, AbcClassOf(Base)));
  Result := IsInstanceOfType(AbcClassOf(Obj.ClassType), AbcClassOf(Base));
end;

constructor TABCMeta.Create(Base: TClass);
begin
  inherited Create;
  FBase := Base;
end;

function TABCMeta.CacheToken: Int64;
begin
  Result := ABCCacheToken;
end;

function TABCMeta.RegisterClass(Sub: TClass): TClass;
begin
  Result := ABCRegister(FBase, Sub);
end;

function TABCMeta.IsSubclass(Sub: TClass): Boolean;
begin
  Result := ABCIsSubclass(Sub, FBase);
end;

function TABCMeta.IsInstance(Obj: TObject): Boolean;
begin
  Result := ABCIsInstance(Obj, FBase);
end;

initialization
  RegisterNatives;
end.
