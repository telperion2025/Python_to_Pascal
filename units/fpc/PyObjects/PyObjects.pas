unit PyObjects;

{ PyObjects - a model of Python objects for the ports that work on them.

  Taken out of the Inspect unit, where it was written for the
  translation of Lib/inspect.py, so that abc, copy and the other ports
  of modules about Python objects can share it.

  TPyObj is a Python object of one of the kinds those modules tell
  apart: module, class, instance, function, code, bound method,
  built-in function or method, method / classmethod / slot-wrapper
  descriptor, method-wrapper, getset and member descriptor,
  functools.partial, property, staticmethod, classmethod, typing forms,
  generic aliases, union types, tuples and dicts of objects, and plain
  values (the TJsonValue model of Ast.literal_eval).

  PyLoadModule builds a module from Python source, as importing it
  would: it runs the module's definitions through the Ast unit - def,
  async def, lambda, class (bases, metaclass, MRO by C3, abc abstract
  methods), assignments, annotated assignments, imports of the
  modelled modules (functools, abc, typing, os, sys) and if statements
  with a constant test. Default values and annotations are evaluated:
  literals, names, attributes, typing subscriptions, generic aliases,
  X | Y unions, functools.partial calls and lambdas. Decorators:
  staticmethod, classmethod, property, abc.abstractmethod,
  functools.wraps(f), and module functions whose body defines an inner
  function (optionally decorated with functools.wraps of the parameter)
  and returns it, abc's abstractclassmethod, abstractstaticmethod and
  abstractproperty, and functions written in Pascal. Other code is not
  run, and a construct the model cannot evaluate raises EPyObjectsError
  when the module is loaded.

  Functions written in Pascal (PyRegisterNative, PyMakeNative) are the
  functions of modelled modules that a port gives the model, such as
  abc.ABCMeta.register of the Abc unit: PyCall calls them, and a module
  the model runs calls them in an expression statement (X.register(Y)),
  as a decorator of a function or a class, and in default values.
  object.__new__ (PyNewInstance) refuses a class with abstract methods,
  with CPython's message; PySubclasses is type.__subclasses__; a class
  that defines __eq__ and not __hash__ gets __hash__ = None.

  PyRegisterModuleSource gives the model the Python source of a module
  of the standard library, which PyModule (and an import) runs the
  first time: the Numbers unit gives it Lib/numbers.py.

  For CopyReg: type(None) is the class NoneType, which is not a name of
  the builtins. For Copy: PyCheckArgs checks the arguments of a Pascal
  function with CPython's messages. For Typing: the hooks
  PyTypingSubscript, PyTypingOr, PyTypingIter (*X in a display, an index
  or a call) and PyMroEntries (with __orig_bases__),
  a native __init_subclass__ of a base called when a class is made,
  calls of a class with a native __new__ and of an instance with a native
  __call__, lists of objects (IsList), and the model's own typing module
  only when no Typing unit gives one; a metaclass whose __new__ is written
  in Pascal makes the classes of a class statement (with the namespace
  and the class keywords), a metaclass's native __call__ is what calling
  its classes calls, and sets and frozensets of objects (SetType).

  For Dataclasses: a class whose __init__ and __new__ are object's can
  be called with no arguments; a __repr__ or __class_getitem__ written
  in Pascal is used; PyExecDef makes a function from the text of a def,
  PyNewClass is type(name, bases, dict); typing subscriptions keep
  their __origin__; PyCurrentModule is the module being run (or the
  module PyEval evaluates in).

  For TypesX: PyTypeOf gives every kind of object its class (function,
  code, method, module, the descriptors, mappingproxy, GenericAlias,
  UnionType, ...), and PyKindClass the classes that are no names of the
  builtins; a class whose __init__ is written in Pascal can be called and
  used as a decorator, as can a built-in class that has a constructor
  (Native), and so can a built-in method that has one; an instance whose
  class has a __get__ written in Pascal is a descriptor; a mappingproxy
  made of a dict (Func) shows what the dict has now; code objects have
  co_flags and the counts of their arguments.
  The attributes of those classes are recorded too (pyobjects_kinds.inc,
  written by src/typesx_goldens.py), and an object of one of them finds
  them there; a getset descriptor the model has no value for is no
  attribute of an object.

  For the members of objects (Inspect): PyDir is dir(), PyClassDict and
  PyModuleDict are the __dict__ of a class and a module, with the member
  descriptors of __slots__, the __dict__ and __weakref__ descriptors
  that type_new makes, __abstractmethods__ and _abc_impl. BestBase is
  type.__base__; bases that do not fit together, and slots that a class
  cannot have, raise CPython's TypeError. Private names in a class are
  mangled, attributes can be assigned (x.y = v), from __future__ import
  annotations keeps the annotations as texts, and def f[T] and
  class C[T] have __type_params__ (the hooks PyTypingTypeParams and
  PyTypingGenericBase of the Typing unit). Functions have __globals__
  and __dict__, but no __closure__.

  The built-in module, classes, functions and methods come from a table
  recorded from CPython 3.12 (pyobjects_builtins.inc, written by
  src/inspect_goldens.py) with their __text_signature__; built-in
  objects have no docstrings (functools.partial's and abc.ABC's are
  given). Reprs of objects that CPython prints with an address print
  0x?. getattr follows the descriptor protocol of the model's kinds;
  properties are not called. All objects live until PyObjectsReset. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Ast, StringX;

type
  EPyObjectsError = class(Exception);

  TPyKind = (okData, okTuple, okDict, okModule, okClass, okInstance,
    okFunction, okCode, okMethod, okBuiltin, okMethodDescriptor,
    okClassMethodDescriptor, okWrapperDescriptor, okMethodWrapper,
    okGetSetDescriptor, okMemberDescriptor, okPartial, okProperty,
    okStaticMethod, okClassMethod, okTyping, okGenericAlias, okUnion,
    okMappingProxy, okWraps);

  TPyObj = class;
  TPyObjArray = array of TPyObj;

  { an ordered str-keyed namespace }
  TPyNamespace = record
    Names: TStringArray;
    Objs: TPyObjArray;
  end;

  { a function of a modelled module written in Pascal: the positional
    arguments (a bound method's self first) and the keyword arguments }
  TPyNativeFunc = function(const Args: TPyObjArray;
    const Kwargs: TPyNamespace): TPyObj;

  TPyObj = class
  public
    Kind: TPyKind;
    Value: TJsonValue;          { okData }
    Items: TPyObjArray;         { okTuple; okPartial's args }
    Dict: TPyNamespace;         { __dict__; okDict's items }
    Keywords: TPyNamespace;     { okPartial's keywords }
    Name, QualName, ModuleName: string;
    FileName: string;           { module __file__; code co_filename }
    Doc: TPyObj;                { __doc__, nil for None }
    Bases: TPyObjArray;
    MetaClass: TPyObj;          { a class's type, nil for type }
    Func: TPyObj;               { method, partial, staticmethod, ... }
    SelfObj: TPyObj;            { __self__; what a function written in
                                  Pascal keeps of the one around it }
    Cls: TPyObj;                { an instance's class; __objclass__ }
    CodeObj: TPyObj;            { a function's __code__ }
    { code object fields }
    ArgCount, PosOnlyCount, KwOnlyCount, Flags, FirstLineno: Integer;
    VarNames: TStringArray;
    { function fields: nil for None }
    Defaults: TPyObj;           { okTuple }
    KwDefaults: TPyObj;         { okDict }
    Annotations: TPyObj;        { okDict }
    TextSig: string;            { __text_signature__, '' for None }
    IsAbstractMethod: Boolean;
    AbstractMethods: TStringArray;
    HasAbstractMethods: Boolean;
    Lines: TStringArray;        { a module's source lines (linecache) }
    Text: string;               { the repr of a typing object }
    Builtin: Boolean;
    StaticSelf: Boolean;        { a static built-in method: __self__ is
                                  None, its repr names the class }
    Callable: Boolean;          { an instance whose class has __call__ }
    Node: TJsonValue;           { the Ast of a def or lambda }
    Native: TPyNativeFunc;      { a function written in Pascal, or nil;
                                  a built-in class's constructor }
    { the state of an ABC (_abc_registry, _abc_cache,
      _abc_negative_cache, _abc_negative_cache_version), made at its
      first use; see the Abc unit }
    AbcReady: Boolean;
    AbcRegistry, AbcCache, AbcNegativeCache: TPyObjArray;
    AbcNegativeCacheVersion: Int64;
    { typing forms made by the Typing unit: the class of typing.py the
      form is ('special', 'generic', 'union', ...), its __parameters__
      and an Annotated's __metadata__ }
    TypingForm: string;
    Params, Metadata: TPyObjArray;
    { a function: Params is its __type_params__, Outer the type parameters
      its body can see, Closure the class or the okDict of the local names
      of the function around its def, nil in a module }
    Outer: TPyNamespace;
    Closure: TPyObj;
    Globals: TPyObj;            { the module a function was made in }
    Starred: Boolean;           { *list[int]: __unpacked__ }
    { a tuple of objects that is a list (Callable's arguments) }
    IsList: Boolean;
    { a tuple of objects that is a set or a frozenset ('set',
      'frozenset'): typing's __required_keys__ and __protocol_attrs__ }
    SetType: string;
    function Repr: string;
    function TypeName: string;
  end;

const
  CO_OPTIMIZED = $1;
  CO_NEWLOCALS = $2;
  CO_VARARGS = $4;
  CO_VARKEYWORDS = $8;
  CO_NESTED = $10;
  CO_GENERATOR = $20;
  CO_NOFREE = $40;
  CO_COROUTINE = $80;
  CO_ITERABLE_COROUTINE = $100;
  CO_ASYNC_GENERATOR = $200;
  CO_FUTURE_ANNOTATIONS = $1000000;
  TPFLAGS_IS_ABSTRACT = 1 shl 20;

{ the object model }
function PyData(const V: TJsonValue): TPyObj;
function PyNone: TPyObj;
function PyStr(const S: string): TPyObj;
function PyTupleOf(const Items: TPyObjArray): TPyObj;
function PyDictOf(const NS: TPyNamespace): TPyObj;
function NewObj(K: TPyKind): TPyObj;
function IsNone(O: TPyObj): Boolean;
function IsStrObj(O: TPyObj): Boolean;
procedure NsSet(var NS: TPyNamespace; const Name: string; O: TPyObj);
function NsFind(const NS: TPyNamespace; const Name: string;
  out O: TPyObj): Boolean;
function NsIndex(const NS: TPyNamespace; const Name: string): Integer;
procedure NsDelete(var NS: TPyNamespace; const Name: string);
{ sys.modules[Name], nil when not loaded }
function PyModule(const Name: string): TPyObj;
{ the loaded modules, in the order they were loaded }
function PyModules: TPyNamespace;
function PyBuiltins: TPyObj;
function PyObjectClass: TPyObj;
function PyTypeClass: TPyObj;
{ import a module from Python source (see the header) }
function PyLoadModule(const Name, FileName, Source: string): TPyObj;
{ getattr(Obj, Name); raises EPyAttributeError }
function PyGetAttr(Obj: TPyObj; const Name: string): TPyObj;
function PyGetAttrDef(Obj: TPyObj; const Name: string;
  Default: TPyObj): TPyObj;
function PyHasAttr(Obj: TPyObj; const Name: string): Boolean;
{ object.__new__(Cls) }
function PyNewInstance(Cls: TPyObj): TPyObj;
function PyTypeOf(Obj: TPyObj): TPyObj;
{ type(...) of an object the builtins have no name for, by its __name__:
  'function', 'method', 'generator', 'UnionType', ... }
function PyKindClass(const Name: string): TPyObj;
{ tp_name of a class: what messages call it }
function PyTpName(Cls: TPyObj): string;
{ the builtin NotImplemented }
function PyNotImplemented: TPyObj;
function PyCallable(Obj: TPyObj): Boolean;
function PyRepr(Obj: TPyObj): string;
{ type.mro(Cls), by C3 linearization }
function ComputeMro(Cls: TPyObj): TPyObjArray;
{ type.__subclasses__(Cls): the classes with Cls among their bases, in
  the order they were made }
function PySubclasses(Cls: TPyObj): TPyObjArray;
{ registers a function written in Pascal: DefSource is its def (the
  signature and docstring), Owner the dotted path of the class or
  module of a modelled module it belongs to, such as 'abc.ABCMeta'.
  It is made each time the built-ins are. }
procedure PyRegisterNative(const Owner, DefSource: string;
  Func: TPyNativeFunc);
{ calls F: a function written in Pascal, a method bound to one, a partial
  of one, or a class with a constructor or an __init__ written in Pascal }
function PyCall(F: TPyObj; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
function PyIsNative(F: TPyObj): Boolean;
{ a function written in Pascal with the signature and docstring of the
  def DefSource, made in the module Globals with the qualified-name
  prefix QualPrefix (such as 'C.') }
function PyMakeNative(const DefSource: string; Globals: TPyObj;
  const QualPrefix: string; Func: TPyNativeFunc): TPyObj;
{ checks the arguments of a function written in Pascal against its
  positional parameters Names, the first Required of them without a
  default, and *args when VarArgs, with CPython's messages (missing,
  too many, unexpected keyword) }
procedure PyCheckArgs(const Fn: string; const Args: TPyObjArray;
  const Kwargs: TPyNamespace; const Names: array of string;
  Required: Integer; VarArgs: Boolean);
{ getattr(V, '__isabstractmethod__', False) for a value of a class
  namespace or one got from a class }
function PyIsAbstract(V: TPyObj): Boolean;
{ changes at each PyObjectsReset, so that what holds objects can tell
  they are gone }
function PyObjectsGeneration: Integer;
{ functools.update_wrapper(Wrapper, Wrapped) }
procedure PyUpdateWrapper(Wrapper, Wrapped: TPyObj);
{ the Python source of a module of the standard library that a port
  gives the model: PyModule(Name), and so an import of it, runs it with
  PyLoadModule the first time }
procedure PyRegisterModuleSource(const Name, FileName, Source: string);
  overload;
type
  TPyModuleHook = procedure(M: TPyObj);
{ the same, with AfterLoad run on the module once its source has run }
procedure PyRegisterModuleSource(const Name, FileName, Source: string;
  AfterLoad: TPyModuleHook); overload;
{ The typing forms of the Typing unit: when it is linked, it sets these
  and gives the model its module typing (without it, the model has a
  typing module of its own, whose forms are only reprs). }
type
  { Base[Item] of a typing form, and L | R with one }
  TPyTypingSubscript = function(Base, Item: TPyObj): TPyObj;
  TPyTypingOr = function(L, R: TPyObj): TPyObj;
  { the one item that iterating a form gives; nil when it is no form }
  TPyTypingIter = function(O: TPyObj): TPyObj;
  { Base.__mro_entries__(Bases) of a base that is not a class }
  TPyMroEntries = function(Base: TPyObj;
    const Bases: TPyObjArray): TPyObjArray;
  { the object of the statement "type X[T] = ...", run with these globals
    and locals (a class, an okDict or nil), and the type parameters of
    the generic definitions around it }
  TPyTypingTypeAlias = function(const Node: TJsonValue;
    Globals, Local: TPyObj; const Outer: TPyNamespace): TPyObj;
  { the type parameters [T, *Ts, **P] of a def or class statement }
  TPyTypingTypeParams = function(const Params: TJsonValue;
    Globals, Local: TPyObj; const Outer: TPyNamespace): TPyObjArray;
  { the base Generic[T, ...] that class C[T, ...] gets }
  TPyTypingGenericBase = function(const Params: TPyObjArray): TPyObj;
var
  PyTypingSubscript: TPyTypingSubscript = nil;
  PyTypingOr: TPyTypingOr = nil;
  PyTypingIter: TPyTypingIter = nil;
  PyMroEntries: TPyMroEntries = nil;
  PyTypingTypeAlias: TPyTypingTypeAlias = nil;
  PyTypingTypeParams: TPyTypingTypeParams = nil;
  PyTypingGenericBase: TPyTypingGenericBase = nil;

{ the module whose source PyLoadModule is running, or nil }
function PyCurrentModule: TPyObj;
{ the function the def of Source makes, as exec(Source, Globals, Locals)
  would, with QualPrefix before its name; Locals is an okDict or nil }
function PyExecDef(const Source: string; Globals, Locals: TPyObj;
  const QualPrefix: string): TPyObj;
{ exec(Source, vars(M)) for the statements the model runs }
procedure PyExecIn(const Source: string; M: TPyObj);
{ type(Name, Bases, Dict) with the metaclass Meta (nil: that of the
  bases), in the module ModuleName: the MRO, __hash__ = None for a class
  that defines __eq__ only, and abc's abstract methods }
function PyNewClass(const Name: string; const Bases: TPyObjArray;
  const Dict: TPyNamespace; const ModuleName: string;
  Meta: TPyObj): TPyObj;
{ the class attribute Name along the MRO of Cls, unbound }
function MroLookup(Cls: TPyObj; const Name: string; out O: TPyObj): Boolean;
{ the namespace of a class as vars(Cls) shows it: with __module__,
  __doc__ and the __dict__ and __weakref__ descriptors, which the model
  does not keep in Dict }
function PyClassDict(Cls: TPyObj): TPyNamespace;
{ vars(M) of a module, without __builtins__, __cached__, __loader__ and
  __spec__, which the model does not have }
function PyModuleDict(M: TPyObj): TPyNamespace;
{ a class that is C code in CPython, such as collections.deque, put into
  its module M, and its attribute Name, an object of the class Kind }
function PyAddCClass(M: TPyObj; const Name, TextSig: string;
  Base: TPyObj): TPyObj;
procedure PyAddCMember(Cls: TPyObj; const Name, Kind, TextSig: string);
{ Cls.__doc__ = V }
procedure PySetClassDoc(Cls, V: TPyObj);
{ whether the instances of Cls have a __dict__ }
function PyHasInstanceDict(Cls: TPyObj): Boolean;
{ dir(Obj), sorted. A __dir__ in Python source is not run: it raises
  EPyObjectsError, as do the forms of typing. }
function PyDir(Obj: TPyObj): TStringArray;
{ V.__get__(Instance, Owner); Instance nil for a class access }
function DescriptorGet(V, Instance, Owner: TPyObj): TPyObj;
{ hasattr(type(O), '__get__') and hasattr(type(O), '__set__') }
function TypeHasGet(O: TPyObj): Boolean;
function TypeHasSet(O: TPyObj): Boolean;
{ eval(Source) in the namespace of Module (nil: the builtins), for the
  expressions the model evaluates (see the header) }
function PyEval(const Source: string; Module: TPyObj = nil): TPyObj;
{ eval(Source, Globals, Local): Local is a class or an okDict, or nil }
function PyEvalIn(const Source: string; Globals, Local: TPyObj): TPyObj;
{ the same for the Ast of an expression }
function PyEvalNodeIn(const Node: TJsonValue; Globals, Local: TPyObj): TPyObj;
{ frees every object of the model and forgets the loaded modules }
procedure PyObjectsReset;
{ keyword.iskeyword and str.isidentifier }
function PyIsKeyword(const S: string): Boolean;
function PyIsIdentifier(const S: string): Boolean;
{ helpers the ports share }
function JGet(const V: TJsonValue; const Key: string): TJsonValue;
function JoinStr(const Parts: TStringArray; const Sep: string): string;
procedure AddStr(var A: TStringArray; const S: string);
procedure AddObj(var A: TPyObjArray; O: TPyObj);
{ sorts by the bytes, which is the order of the code points }
procedure SortStrs(var A: TStringArray);
function InStrs(const A: TStringArray; const S: string): Boolean;
function InObjs(const A: TPyObjArray; O: TPyObj): Boolean;

implementation

uses
  StrUtils, Re, Tokenize;

{ true for a class of the model }
function IsClass(O: TPyObj): Boolean;
begin
  Result := O.Kind = okClass;
end;

{ true for a function written in Python (or registered from Pascal) }
function IsFunction(O: TPyObj): Boolean;
begin
  Result := O.Kind = okFunction;
end;

{ hasattr(type(object), "__get__") and hasattr(tp, "__set__") }
function TypeHasGet(O: TPyObj): Boolean;
var
  V: TPyObj;
begin
  Result := O.Kind in [okFunction, okMethodDescriptor,
    okClassMethodDescriptor, okWrapperDescriptor, okStaticMethod,
    okClassMethod, okProperty, okGetSetDescriptor, okMemberDescriptor,
    okMethod];
  { an instance is a descriptor when its class says so }
  if O.Kind = okInstance then
    Result := MroLookup(O.Cls, '__get__', V);
end;

function TypeHasSet(O: TPyObj): Boolean;
var
  V: TPyObj;
begin
  Result := O.Kind in [okProperty, okGetSetDescriptor, okMemberDescriptor];
  { functions and methods are not in the set: they have __get__ only }
  if O.Kind = okInstance then
    Result := MroLookup(O.Cls, '__set__', V);
end;

type
  { a line of the recorded tables; Bases holds names split by blanks }
  TBuiltinRow = record
    Path, Kind, TextSig, Bases: string;
  end;

{$I pyobjects_builtins.inc}
{$I pyobjects_kinds.inc}

{ the docstring, which the tables do not have }
const
  PARTIAL_DOC = 'partial(func, *args, **keywords) - new function with ' +
    'partial application' + #10 + 'of the given arguments and keywords.';

var
  { every object ever made, so that a reset can free them all }
  AllObjs: TList = nil;
  { sys.modules }
  Modules: TPyNamespace;
  { nil until something first asks for the built-ins }
  BuiltinsMod: TPyObj = nil;
  { object and type }
  ObjectCls, TypeCls: TPyObj;
  { type(None), which is not a name of the builtins }
  NoneTypeCls: TPyObj;
  { the other classes that are not }
  KindClasses: TPyNamespace;
  { the one NotImplemented object }
  NotImplementedObj: TPyObj;

{ V[Key], None when V is not an object or has no such key }
function JGet(const V: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Key then
        Exit(V.Values[I]);
  Result := JsonNull;
end;

{ ---- errors ---- }

{ these two only make the exception; the caller raises it }
function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function ValueErr(const Msg: string): EPyValueError;
begin
  Result := EPyValueError.Create(Msg);
end;

{ ---- namespaces ---- }

{ the position of Name in the namespace, -1 when it is not there }
function NsIndex(const NS: TPyNamespace; const Name: string): Integer;
var
  I: Integer;
begin
  { a plain search: the namespaces are small and must keep their order }
  for I := 0 to High(NS.Names) do
    if NS.Names[I] = Name then
      Exit(I);
  Result := -1;
end;

function NsFind(const NS: TPyNamespace; const Name: string;
  out O: TPyObj): Boolean;
var
  I: Integer;
begin
  I := NsIndex(NS, Name);
  Result := I >= 0;
  if Result then
    O := NS.Objs[I]
  else
    O := nil;
end;

procedure NsSet(var NS: TPyNamespace; const Name: string; O: TPyObj);
var
  I: Integer;
begin
  { a name that is there keeps its place, as in a dict }
  I := NsIndex(NS, Name);
  if I < 0 then
  begin
    I := Length(NS.Names);
    SetLength(NS.Names, I + 1);
    SetLength(NS.Objs, I + 1);
    NS.Names[I] := Name;
  end;
  NS.Objs[I] := O;
end;

procedure NsDelete(var NS: TPyNamespace; const Name: string);
var
  I, J: Integer;
begin
  I := NsIndex(NS, Name);
  if I < 0 then
    Exit;
  { close the gap, so that the order stays }
  for J := I to High(NS.Names) - 1 do
  begin
    NS.Names[J] := NS.Names[J + 1];
    NS.Objs[J] := NS.Objs[J + 1];
  end;
  SetLength(NS.Names, Length(NS.Names) - 1);
  SetLength(NS.Objs, Length(NS.Objs) - 1);
end;

{ ---- objects ---- }

{ every object goes through here: it is noted for the reset }
function NewObj(K: TPyKind): TPyObj;
begin
  if AllObjs = nil then
    AllObjs := TList.Create;
  Result := TPyObj.Create;
  { TJsonValue fields start as None }
  Result.Kind := K;
  Result.Value := JsonNull;
  Result.Node := JsonNull;
  AllObjs.Add(Result);
end;

{ a plain value as an object of the model }
function PyData(const V: TJsonValue): TPyObj;
begin
  Result := NewObj(okData);
  Result.Value := V;
end;

{ a new object each time: test with IsNone, not by comparing }
function PyNone: TPyObj;
begin
  Result := PyData(JsonNull);
end;

function PyStr(const S: string): TPyObj;
begin
  Result := PyData(JsonString(S));
end;

{ a tuple of objects; the array is copied, not shared }
function PyTupleOf(const Items: TPyObjArray): TPyObj;
begin
  Result := NewObj(okTuple);
  Result.Items := Copy(Items);
end;

{ a dict of objects, with copies of the arrays }
function PyDictOf(const NS: TPyNamespace): TPyObj;
begin
  Result := NewObj(okDict);
  Result.Dict.Names := Copy(NS.Names);
  Result.Dict.Objs := Copy(NS.Objs);
end;

{ nil counts as None too }
function IsNone(O: TPyObj): Boolean;
begin
  Result := (O = nil) or ((O.Kind = okData) and (O.Value.Kind = jkNull));
end;

function IsStrObj(O: TPyObj): Boolean;
begin
  Result := (O <> nil) and (O.Kind = okData) and (O.Value.Kind = jkString);
end;

{ str.join }
function JoinStr(const Parts: TStringArray; const Sep: string): string;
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

{ these add one item at the end of an array }
procedure AddStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure AddObj(var A: TPyObjArray; O: TPyObj);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := O;
end;

{ these are Python's "in" }
function InStrs(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

function InObjs(const A: TPyObjArray; O: TPyObj): Boolean;
var
  I: Integer;
begin
  { the same object, as with "is" }
  for I := 0 to High(A) do
    if A[I] = O then
      Exit(True);
  Result := False;
end;

{ the class that a plain value is an instance of }
function DataClassName(const V: TJsonValue): string;
var
  T: string;
begin
  { a value JSON has no form for is an object marked with _lit }
  if V.Kind = jkObject then
  begin
    T := JGet(V, '_lit').StringValue;
    if T = 'ellipsis' then
      Exit('ellipsis');
    if T <> '' then
      Exit(T);
    { no mark: a real dict }
    Exit('dict');
  end;
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray:
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
  else
    Result := 'object';
  end;
end;

{ the name with its module in front, except for the built-ins }
function ModuleQual(O: TPyObj): string;
begin
  if O.ModuleName = 'builtins' then
    Result := O.QualName
  else
    Result := O.ModuleName + '.' + O.QualName;
end;

{ the name a class has in messages }
{ a class made by C code or by the model itself }
function IsStaticClass(C: TPyObj): Boolean;
begin
  Result := C.Builtin or ((C.Name = 'partial') and
    (C.ModuleName = 'functools')) or ((C.Name = 'Generic') and
    (C.ModuleName = 'typing'));
end;

function PyTpName(Cls: TPyObj): string;
begin
  { a built-in class of another module: its tp_name has the module }
  if IsStaticClass(Cls) and (Cls.ModuleName <> 'builtins') then
    Result := Cls.ModuleName + '.' + Cls.Name
  else
    Result := Cls.Name;
end;

{ type(self).__name__, by the kind }
function TPyObj.TypeName: string;
begin
  case Kind of
    okData: Result := DataClassName(Value);
    { a tuple object can also stand for a list or a set }
    okTuple:
      if IsList then
        Result := 'list'
      else if SetType <> '' then
        Result := SetType
      else
        Result := 'tuple';
    okDict: Result := 'dict';
    okModule: Result := 'module';
    okClass:
      { no metaclass noted means type }
      if MetaClass = nil then
        Result := 'type'
      else
        Result := MetaClass.Name;
    okInstance: Result := PyTpName(Cls);
    okFunction: Result := 'function';
    okCode: Result := 'code';
    okMethod: Result := 'method';
    okBuiltin: Result := 'builtin_function_or_method';
    okMethodDescriptor: Result := 'method_descriptor';
    okClassMethodDescriptor: Result := 'classmethod_descriptor';
    okWrapperDescriptor: Result := 'wrapper_descriptor';
    okMethodWrapper: Result := 'method-wrapper';
    okGetSetDescriptor: Result := 'getset_descriptor';
    { partial and wraps behave alike to the caller }
    okMemberDescriptor: Result := 'member_descriptor';
    okPartial: Result := 'partial';
    okProperty: Result := 'property';
    okStaticMethod: Result := 'staticmethod';
    okClassMethod: Result := 'classmethod';
    okTyping: Result := Name;
    okGenericAlias: Result := 'types.GenericAlias';
    okUnion: Result := 'types.UnionType';
    okMappingProxy: Result := 'mappingproxy';
    okWraps: Result := 'partial';
  end;
end;

{ the repr of a dict from its names and objects }
function DictRepr(const NS: TPyNamespace): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(NS.Names) do
    AddStr(Parts, PythonReprStr(NS.Names[I]) + ': ' + PyRepr(NS.Objs[I]));
  Result := '{' + JoinStr(Parts, ', ') + '}';
end;

{ the name repr shows for a method: __qualname__, then __name__ }
{ method_repr of Objects/classobject.c }
function MethodFuncName(Func: TPyObj): string;
var
  N: TPyObj;
begin
  N := PyGetAttrDef(Func, '__qualname__', nil);
  if N = nil then
    N := PyGetAttrDef(Func, '__name__', nil);
  if (N <> nil) and IsStrObj(N) then
    Result := N.Value.StringValue
  else
    { what CPython shows when neither is a str }
    Result := '?';
end;

{ repr(self); an address is always written 0x? }
function TPyObj.Repr: string;
var
  Parts: TStringArray;
  I: Integer;
begin
  case Kind of
    okData: Result := AstLiteralRepr(Value);
    okTuple:
      begin
        { the parts first, then the brackets of the real type }
        Parts := nil;
        for I := 0 to High(Items) do
          AddStr(Parts, PyRepr(Items[I]));
        if IsList then
          Result := '[' + JoinStr(Parts, ', ') + ']'
        { an empty set has no literal: set() }
        else if (SetType <> '') and (Length(Parts) = 0) then
          Result := SetType + '()'
        else if SetType = 'set' then
          Result := '{' + JoinStr(Parts, ', ') + '}'
        else if SetType <> '' then
          Result := SetType + '({' + JoinStr(Parts, ', ') + '})'
        { a tuple of one item needs its comma }
        else if Length(Parts) = 1 then
          Result := '(' + Parts[0] + ',)'
        else
          Result := '(' + JoinStr(Parts, ', ') + ')';
      end;
    okDict: Result := DictRepr(Dict);
    { built-in, without a file, or loaded from one }
    okModule:
      if Builtin then
        Result := Format('<module %s (built-in)>', [PythonReprStr(Name)])
      else if FileName = '' then
        Result := Format('<module %s>', [PythonReprStr(Name)])
      else
        Result := Format('<module %s from %s>', [PythonReprStr(Name),
          PythonReprStr(FileName)]);
    okClass: Result := Format('<class ''%s''>', [ModuleQual(Self)]);
    okInstance:
      { a single object with a name of its own }
      if Self = NotImplementedObj then
        Result := 'NotImplemented'
      { one whose repr() the model knows }
      else if Text <> '' then
        Result := Text
      else
        Result := Format('<%s object at 0x?>', [ModuleQual(Cls)]);
    okFunction: Result := Format('<function %s at 0x?>', [QualName]);
    okCode: Result := Format('<code object %s at 0x?, file "%s", line %d>',
      [Name, FileName, FirstLineno]);
    okMethod: Result := Format('<bound method %s of %s>',
      [MethodFuncName(Func), PyRepr(SelfObj)]);
    okBuiltin:
      { a function of a module, or a method bound to an object }
      if (SelfObj = nil) or (SelfObj.Kind = okModule) then
        Result := Format('<built-in function %s>', [Name])
      else
        Result := Format('<built-in method %s of %s object at 0x?>',
          [Name, SelfObj.TypeName]);
    okMethodDescriptor, okClassMethodDescriptor:
      Result := Format('<method ''%s'' of ''%s'' objects>',
        [Name, PyTpName(Cls)]);
    okWrapperDescriptor:
      Result := Format('<slot wrapper ''%s'' of ''%s'' objects>',
        [Name, PyTpName(Cls)]);
    okMethodWrapper:
      Result := Format('<method-wrapper ''%s'' of %s object at 0x?>',
        [Name, SelfObj.TypeName]);
    okGetSetDescriptor:
      Result := Format('<attribute ''%s'' of ''%s'' objects>',
        [Name, PyTpName(Cls)]);
    okMemberDescriptor:
      Result := Format('<member ''%s'' of ''%s'' objects>',
        [Name, PyTpName(Cls)]);
    okPartial, okWraps:
      begin
        { the function, then its arguments, then name=value }
        Parts := nil;
        AddStr(Parts, PyRepr(Func));
        for I := 0 to High(Items) do
          AddStr(Parts, PyRepr(Items[I]));
        for I := 0 to High(Keywords.Names) do
          AddStr(Parts, Keywords.Names[I] + '=' + PyRepr(Keywords.Objs[I]));
        Result := 'functools.partial(' + JoinStr(Parts, ', ') + ')';
      end;
    okProperty: Result := '<property object at 0x?>';
    okStaticMethod: Result := '<staticmethod(' + PyRepr(Func) + ')>';
    okClassMethod: Result := '<classmethod(' + PyRepr(Func) + ')>';
    okTyping, okGenericAlias, okUnion: Result := Text;
    okMappingProxy:
      { made from a dict object: show that dict as it is now }
      if Func <> nil then
        Result := 'mappingproxy(' + PyRepr(Func) + ')'
      else
        Result := 'mappingproxy(' + DictRepr(Dict) + ')';
  end;
end;

function PyRepr(Obj: TPyObj): string;
var
  { the native __repr__ and what it gives back }
  V, R: TPyObj;
begin
  if Obj = nil then
    Exit('None');
  { a __repr__ written in Pascal }
  if (Obj.Kind = okInstance) and MroLookup(Obj.Cls, '__repr__', V) and
    PyIsNative(V) then
  begin
    R := V.Native(TPyObjArray.Create(Obj), Default(TPyNamespace));
    Exit(R.Value.StringValue);
  end;
  Result := Obj.Repr;
end;

var
  { counts the resets }
  Generation: Integer = 0;
  { set while a module's source is running }
  CurrentModule: TPyObj = nil;

{ free all objects and forget everything that pointed to them }
procedure PyObjectsReset;
var
  I: Integer;
begin
  if AllObjs <> nil then
  begin
    for I := 0 to AllObjs.Count - 1 do
      TPyObj(AllObjs[I]).Free;
    FreeAndNil(AllObjs);
  end;
  { the next call that needs the built-ins makes them again }
  Modules.Names := nil;
  Modules.Objs := nil;
  BuiltinsMod := nil;
  ObjectCls := nil;
  TypeCls := nil;
  KindClasses := Default(TPyNamespace);
  NotImplementedObj := nil;
  CurrentModule := nil;
  { others that hold objects can see that these are gone }
  Inc(Generation);
end;

function PyObjectsGeneration: Integer;
begin
  Result := Generation;
end;

{ ---- the built-in objects ---- }

{ an empty class; the caller sets the bases and attributes }
function NewClass(const Name, QualName, ModuleName: string): TPyObj;
begin
  Result := NewObj(okClass);
  Result.Name := Name;
  Result.QualName := QualName;
  Result.ModuleName := ModuleName;
end;

{ a new module, entered into sys.modules at once }
function NewModule(const Name: string; IsBuiltin: Boolean): TPyObj;
begin
  Result := NewObj(okModule);
  Result.Name := Name;
  Result.Builtin := IsBuiltin;
  NsSet(Modules, Name, Result);
end;

const
  { the deprecated abc.abstractclassmethod, abstractstaticmethod and
    abstractproperty }
  ABSTRACT_DECORATORS: array[0..2] of string = ('abstractclassmethod',
    'abstractstaticmethod', 'abstractproperty');

{ a function written in Pascal, waiting to be put into its owner }
type
  TNativeRow = record
    Owner, DefSource: string;
    Func: TPyNativeFunc;
  end;

{ kept over a reset, because the units register only once }
var
  NativeRows: array of TNativeRow;

{ these need the evaluator, which comes later in the unit }
procedure MakeNative(const Row: TNativeRow); forward;

procedure PyRegisterNative(const Owner, DefSource: string;
  Func: TPyNativeFunc);
begin
  SetLength(NativeRows, Length(NativeRows) + 1);
  NativeRows[High(NativeRows)].Owner := Owner;
  NativeRows[High(NativeRows)].DefSource := DefSource;
  NativeRows[High(NativeRows)].Func := Func;
  { built-ins made already get it now }
  if BuiltinsMod <> nil then
    MakeNative(NativeRows[High(NativeRows)]);
end;

procedure MakeNatives; forward;

function SourceRegistered(const Name: string): Boolean; forward;

{ puts the descriptor Name of a built-in class into its __dict__; Kind is
  the __name__ of the descriptor's type }
procedure AddMember(Owner: TPyObj; const Name, Kind, TextSig: string);
var
  O: TPyObj;
begin
  if Kind = 'NoneType' then
  begin
    { an attribute that is None, such as list.__hash__ }
    NsSet(Owner.Dict, Name, PyNone);
    Exit;
  end;
  if Kind = 'str' then
  begin
    { the __module__ of a class such as ExceptionGroup }
    NsSet(Owner.Dict, Name, PyStr(TextSig));
    Exit;
  end;
  { the recorded kind says which sort of object to make }
  if Kind = 'method_descriptor' then
    O := NewObj(okMethodDescriptor)
  else if Kind = 'classmethod_descriptor' then
    O := NewObj(okClassMethodDescriptor)
  else if Kind = 'wrapper_descriptor' then
    O := NewObj(okWrapperDescriptor)
  { a method such as __new__, already bound to the class }
  else if Kind = 'builtin_function_or_method' then
  begin
    O := NewObj(okBuiltin);
    O.SelfObj := Owner;
  end
  else if Kind = 'staticmethod' then
  begin
    { a staticmethod of a built-in function, as getattr gives it }
    O := NewObj(okBuiltin);
    O.SelfObj := Owner;
    O.StaticSelf := True;
  end
  else if Kind = 'getset_descriptor' then
    O := NewObj(okGetSetDescriptor)
  else
    { only member_descriptor is left }
    O := NewObj(okMemberDescriptor);
  { what all kinds have in common }
  O.Name := Name;
  O.QualName := Owner.Name + '.' + Name;
  O.ModuleName := 'builtins';
  O.Cls := Owner;
  O.TextSig := TextSig;
  NsSet(Owner.Dict, Name, O);
end;

function PyAddCClass(M: TPyObj; const Name, TextSig: string;
  Base: TPyObj): TPyObj;
begin
  Result := NewClass(Name, Name, M.Name);
  Result.Builtin := True;
  Result.TextSig := TextSig;
  Result.Bases := TPyObjArray.Create(Base);
  NsSet(M.Dict, Name, Result);
end;

procedure PyAddCMember(Cls: TPyObj; const Name, Kind, TextSig: string);
begin
  AddMember(Cls, Name, Kind, TextSig);
end;

{ the classes that are no names of the builtins }
procedure MakeKindClasses;
var
  I, P: Integer;
  Row: TBuiltinRow;
  C: TPyObj;
begin
  { NoneType was made before, its attributes come from the rows below }
  NsSet(KindClasses, 'NoneType', NoneTypeCls);
  for I := 0 to High(KIND_ROWS) do
  begin
    Row := KIND_ROWS[I];
    { a class row always comes before the rows of its attributes }
    if Row.Kind = 'class' then
    begin
      { NoneType is there already }
      if NsFind(KindClasses, Row.Path, C) then
        Continue;
      { Bases is the module of the class }
      C := NewClass(Row.Path, Row.Path, Row.Bases);
      C.Builtin := True;
      C.TextSig := Row.TextSig;
      { all of them derive from object directly }
      C.Bases := TPyObjArray.Create(ObjectCls);
      NsSet(KindClasses, Row.Path, C);
    end
    else
    begin
      { the path is Class.attribute }
      P := Pos('.', Row.Path);
      NsFind(KindClasses, Copy(Row.Path, 1, P - 1), C);
      AddMember(C, Copy(Row.Path, P + 1, MaxInt), Row.Kind, Row.TextSig);
    end;
  end;
  { the two names of the builtins that are single objects }
  NotImplementedObj := NewObj(okInstance);
  NsFind(KindClasses, 'NotImplementedType', NotImplementedObj.Cls);
  NsSet(BuiltinsMod.Dict, 'NotImplemented', NotImplementedObj);
  NsSet(BuiltinsMod.Dict, 'Ellipsis', PyData(AstLiteralEval('...')));
end;

{ Lib/__future__.py: a _Feature for each name, which only prints itself }
procedure MakeFuture;
const
  FEATURES: array[0..9, 0..1] of string = (
    ('nested_scopes', '(2, 1, 0, ''beta'', 1), (2, 2, 0, ''alpha'', 0), 16'),
    ('generators', '(2, 2, 0, ''alpha'', 1), (2, 3, 0, ''final'', 0), 0'),
    ('division', '(2, 2, 0, ''alpha'', 2), (3, 0, 0, ''alpha'', 0), 131072'),
    ('absolute_import', '(2, 5, 0, ''alpha'', 1), (3, 0, 0, ''alpha'', 0), ' +
      '262144'),
    ('with_statement', '(2, 5, 0, ''alpha'', 1), (2, 6, 0, ''alpha'', 0), ' +
      '524288'),
    ('print_function', '(2, 6, 0, ''alpha'', 2), (3, 0, 0, ''alpha'', 0), ' +
      '1048576'),
    ('unicode_literals', '(2, 6, 0, ''alpha'', 2), (3, 0, 0, ''alpha'', 0), ' +
      '2097152'),
    ('barry_as_FLUFL', '(3, 1, 0, ''alpha'', 2), (4, 0, 0, ''alpha'', 0), ' +
      '4194304'),
    ('generator_stop', '(3, 5, 0, ''beta'', 1), (3, 7, 0, ''alpha'', 0), ' +
      '8388608'),
    ('annotations', '(3, 7, 0, ''beta'', 1), None, 16777216'));
var
  M, C, O: TPyObj;
  I: Integer;
begin
  M := NewModule('__future__', False);
  M.FileName := '__future__.py';
  C := NewClass('_Feature', '_Feature', '__future__');
  C.Bases := TPyObjArray.Create(ObjectCls);
  NsSet(M.Dict, '_Feature', C);
  for I := 0 to High(FEATURES) do
  begin
    O := NewObj(okInstance);
    O.Cls := C;
    { what repr() gives }
    O.Text := '_Feature(' + FEATURES[I, 1] + ')';
    NsSet(M.Dict, FEATURES[I, 0], O);
  end;
end;

const
  { vars(functools.partial): the name, the kind and the text signature }
  PARTIAL_MEMBERS: array[0..13, 0..2] of string = (
    ('__new__', 'builtin_function_or_method', '($type, *args, **kwargs)'),
    ('__repr__', 'wrapper_descriptor', '($self, /)'),
    ('__call__', 'wrapper_descriptor', '($self, /, *args, **kwargs)'),
    ('__getattribute__', 'wrapper_descriptor', '($self, name, /)'),
    ('__setattr__', 'wrapper_descriptor', '($self, name, value, /)'),
    ('__delattr__', 'wrapper_descriptor', '($self, name, /)'),
    ('__reduce__', 'method_descriptor', ''),
    ('__setstate__', 'method_descriptor', ''),
    ('__class_getitem__', 'classmethod_descriptor', ''),
    ('func', 'member_descriptor', ''), ('args', 'member_descriptor', ''),
    ('keywords', 'member_descriptor', ''),
    ('__vectorcalloffset__', 'member_descriptor', ''),
    ('__dict__', 'getset_descriptor', ''));

{ type(X); the form with three arguments is PyNewClass }
function TypeCall(const Args: TPyObjArray; const Kwargs: TPyNamespace)
  : TPyObj;
begin
  if (Length(Args) = 1) and (Length(Kwargs.Names) = 0) then
    Exit(PyTypeOf(Args[0]));
  if (Length(Args) <> 3) then
    raise EPyTypeError.Create('type() takes 1 or 3 arguments');
  raise EPyObjectsError.Create('the model does not call type() with three ' +
    'arguments');
end;

{ build the builtins module and the small models of other modules }
procedure MakeBuiltins;
var
  I, P, J: Integer;
  Row: TBuiltinRow;
  C, O, Owner: TPyObj;
  BaseNames: TStringArray;
  Fn: TPyObj;
  MD, ABCMeta, ABC: TPyObj;
  Names: array of string;
begin
  BuiltinsMod := NewModule('builtins', True);
  { classes first, so the methods find their owners }
  { the bases come in the second pass, when all classes exist }
  for I := 0 to High(BUILTIN_ROWS) do
  begin
    Row := BUILTIN_ROWS[I];
    if Row.Kind = 'class' then
    begin
      C := NewClass(Row.Path, Row.Path, 'builtins');
      C.Builtin := True;
      C.TextSig := Row.TextSig;
      NsSet(BuiltinsMod.Dict, Row.Path, C);
    end
    { a function is bound to the module, as in CPython }
    else if Row.Kind = 'function' then
    begin
      Fn := NewObj(okBuiltin);
      Fn.Name := Row.Path;
      Fn.QualName := Row.Path;
      Fn.ModuleName := 'builtins';
      Fn.TextSig := Row.TextSig;
      Fn.SelfObj := BuiltinsMod;
      NsSet(BuiltinsMod.Dict, Row.Path, Fn);
    end
    { a second name of a class, such as IOError; it comes after it }
    else if Row.Kind = 'alias' then
    begin
      NsFind(BuiltinsMod.Dict, Row.Bases, O);
      NsSet(BuiltinsMod.Dict, Row.Path, O);
    end;
  end;
  { keep the two classes that are used all the time }
  NsFind(BuiltinsMod.Dict, 'object', ObjectCls);
  NsFind(BuiltinsMod.Dict, 'type', TypeCls);
  TypeCls.Native := @TypeCall;
  { type(None) has no name in the builtins module }
  NoneTypeCls := NewClass('NoneType', 'NoneType', 'builtins');
  NoneTypeCls.Builtin := True;
  NoneTypeCls.Bases := TPyObjArray.Create(ObjectCls);
  MakeKindClasses;
  { second pass: bases, and the attributes of the classes }
  for I := 0 to High(BUILTIN_ROWS) do
  begin
    Row := BUILTIN_ROWS[I];
    if Row.Kind = 'class' then
    { a base that is not in the table is left out }
    begin
      NsFind(BuiltinsMod.Dict, Row.Path, C);
      BaseNames := Row.Bases.Split([' '], TStringSplitOptions.ExcludeEmpty);
      for J := 0 to High(BaseNames) do
        if NsFind(BuiltinsMod.Dict, BaseNames[J], O) then
          AddObj(C.Bases, O);
    end
    else if (Row.Kind <> 'function') and (Row.Kind <> 'alias') then
    begin
      P := Pos('.', Row.Path);
      NsFind(BuiltinsMod.Dict, Copy(Row.Path, 1, P - 1), Owner);
      AddMember(Owner, Copy(Row.Path, P + 1, MaxInt), Row.Kind,
        Row.TextSig);
    end;
  end;
  { functools: only partial and wraps }
  { the modelled standard modules }
  MD := NewModule('functools', False);
  MD.FileName := 'functools.py';
  C := NewClass('partial', 'partial', 'functools');
  C.Bases := TPyObjArray.Create(ObjectCls);
  C.Doc := PyStr(PARTIAL_DOC);
  for I := 0 to High(PARTIAL_MEMBERS) do
    AddMember(C, PARTIAL_MEMBERS[I, 0], PARTIAL_MEMBERS[I, 1],
      PARTIAL_MEMBERS[I, 2]);
  NsSet(MD.Dict, 'partial', C);
  { wraps is a decorator that the model handles itself }
  O := NewObj(okWraps);
  O.Name := 'wraps';
  NsSet(MD.Dict, 'wraps', O);
  { abc: ABCMeta is a metaclass, ABC an empty class that uses it }
  MD := NewModule('abc', False);
  ABCMeta := NewClass('ABCMeta', 'ABCMeta', 'abc');
  ABCMeta.Bases := TPyObjArray.Create(TypeCls);
  NsSet(MD.Dict, 'ABCMeta', ABCMeta);
  ABC := NewClass('ABC', 'ABC', 'abc');
  ABC.Bases := TPyObjArray.Create(ObjectCls);
  ABC.MetaClass := ABCMeta;
  ABC.Doc := PyStr('Helper class that provides a standard way to create ' +
    'an ABC using' + #10 + '    inheritance.' + #10 + '    ');
  NsSet(ABC.Dict, '__slots__', PyTupleOf(nil));
  ABC.HasAbstractMethods := True;
  NsSet(MD.Dict, 'ABC', ABC);
  { the decorators are marks; ApplyDecorator knows them by name }
  O := NewObj(okWraps);
  O.Name := 'abstractmethod';
  NsSet(MD.Dict, 'abstractmethod', O);
  for J := 0 to 2 do
  begin
    O := NewObj(okWraps);
    O.Name := ABSTRACT_DECORATORS[J];
    NsSet(MD.Dict, O.Name, O);
  end;
  MakeFuture;
  { a simple typing module, when the Typing unit gives none }
  if not SourceRegistered('typing') then
  begin
  MD := NewModule('typing', False);
  Names := ['Any', 'List', 'Dict', 'Set', 'FrozenSet', 'Tuple', 'Type',
    'Optional', 'Union', 'Callable', 'Iterable', 'Iterator', 'Sequence',
    'Mapping', 'MutableMapping', 'MutableSequence', 'Generator',
    'ClassVar', 'Final', 'Literal'];
  { each form only knows how to print itself }
  for J := 0 to High(Names) do
  begin
    O := NewObj(okTyping);
    O.Name := Names[J];
    O.ModuleName := 'typing';
    O.Text := 'typing.' + Names[J];
    NsSet(MD.Dict, Names[J], O);
  end;
  end;
  { sys and os, with the few names that default values use }
  MD := NewModule('sys', True);
  NsSet(MD.Dict, 'maxsize', PyData(JsonInt(High(Int64))));
  MD := NewModule('os', False);
  NsSet(MD.Dict, 'sep', PyStr(PathDelim));
  { last, as the functions need the modules made above }
  MakeNatives;
end;

{ the builtins module, made at the first call }
function PyBuiltins: TPyObj;
begin
  if BuiltinsMod = nil then
    MakeBuiltins;
  Result := BuiltinsMod;
end;

{ Python source given for a module of the standard library }
type
  TModuleSource = record
    Name, FileName, Source: string;
    AfterLoad: TPyModuleHook;
  end;

{ kept over a reset too }
var
  ModuleSources: array of TModuleSource;

procedure PyRegisterModuleSource(const Name, FileName, Source: string;
  AfterLoad: TPyModuleHook);
begin
  SetLength(ModuleSources, Length(ModuleSources) + 1);
  ModuleSources[High(ModuleSources)].Name := Name;
  ModuleSources[High(ModuleSources)].FileName := FileName;
  ModuleSources[High(ModuleSources)].Source := Source;
  ModuleSources[High(ModuleSources)].AfterLoad := AfterLoad;
end;

{ true when a unit has given the source of module Name }
function SourceRegistered(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ModuleSources) do
    if ModuleSources[I].Name = Name then
      Exit(True);
  Result := False;
end;

{ the form without a hook }
procedure PyRegisterModuleSource(const Name, FileName, Source: string);
begin
  PyRegisterModuleSource(Name, FileName, Source, nil);
end;

function PyModule(const Name: string): TPyObj;
var
  I, J, P: Integer;
  Package: TPyObj;
begin
  { makes sure the modelled modules are there }
  PyBuiltins;
  if NsFind(Modules, Name, Result) then
    Exit;
  Result := nil;
  { not loaded yet: is its source known? }
  for I := 0 to High(ModuleSources) do
    if ModuleSources[I].Name = Name then
    begin
      Result := PyLoadModule(Name, ModuleSources[I].FileName,
        ModuleSources[I].Source);
      { let the unit that gave the source add its own objects }
      if Assigned(ModuleSources[I].AfterLoad) then
        ModuleSources[I].AfterLoad(Result);
      { a module is an attribute of its package }
      for J := 0 to High(Modules.Names) do
      begin
        P := StrUtils.RPos('.', Modules.Names[J]);
        if (P > 0) and NsFind(Modules, Copy(Modules.Names[J], 1, P - 1),
          Package) then
          NsSet(Package.Dict, Copy(Modules.Names[J], P + 1, MaxInt),
            Modules.Objs[J]);
      end;
      Exit;
    end;
end;

{ a built-in class by name; object when the name is unknown }
function BuiltinClass(const Name: string): TPyObj;
begin
  if Name = 'NoneType' then
  begin
    PyBuiltins;
    Exit(NoneTypeCls);
  end;
  if not NsFind(PyBuiltins.Dict, Name, Result) and
    not NsFind(KindClasses, Name, Result) then
    Result := ObjectCls;
end;

function PyKindClass(const Name: string): TPyObj;
begin
  Result := BuiltinClass(Name);
end;

{ the one object NotImplemented }
function PyNotImplemented: TPyObj;
begin
  PyBuiltins;
  Result := NotImplementedObj;
end;

{ ---- C3 linearization (type.mro) ---- }

function ComputeMro(Cls: TPyObj): TPyObjArray;
var
  Seqs: array of TPyObjArray;
  I, J, K: Integer;
  Cand: TPyObj;
  Left: TPyObjArray;
  Msg: string;
  Found, InTail: Boolean;
begin
  Result := nil;
  { a class always comes first in its own order }
  AddObj(Result, Cls);
  { mro_check_duplicates }
  for I := 1 to High(Cls.Bases) do
    for J := 0 to I - 1 do
      if Cls.Bases[I] = Cls.Bases[J] then
        raise TypeErr('duplicate base class ' + Cls.Bases[I].Name);
  { the lists to merge: the order of each base, then the bases }
  Seqs := nil;
  for I := 0 to High(Cls.Bases) do
  begin
    SetLength(Seqs, Length(Seqs) + 1);
    Seqs[High(Seqs)] := ComputeMro(Cls.Bases[I]);
  end;
  SetLength(Seqs, Length(Seqs) + 1);
  Seqs[High(Seqs)] := Copy(Cls.Bases);
  { take the next class until all lists are used up }
  while True do
  begin
    Found := False;
    for I := 0 to High(Seqs) do
      if Length(Seqs[I]) > 0 then
        Found := True;
    if not Found then
      Break;
    Cand := nil;
    { the first class that no list has further back }
    for I := 0 to High(Seqs) do
    begin
      if Length(Seqs[I]) = 0 then
        Continue;
      { try the head of this list }
      Cand := Seqs[I][0];
      { it must wait while another list has it after its head }
      InTail := False;
      for J := 0 to High(Seqs) do
        for K := 1 to High(Seqs[J]) do
          if Seqs[J][K] = Cand then
            InTail := True;
      if not InTail then
        Break;
      { not this one; try the next list }
      Cand := nil;
    end;
    { nobody can go first: the bases contradict each other }
    if Cand = nil then
    begin
      { set_mro_error: the first class of each list that is left }
      Left := nil;
      Msg := '';
      for I := 0 to High(Seqs) do
        if (Length(Seqs[I]) > 0) and not InObjs(Left, Seqs[I][0]) then
        begin
          AddObj(Left, Seqs[I][0]);
          if Msg <> '' then
            Msg := Msg + ',';
          Msg := Msg + ' ' + Seqs[I][0].Name;
        end;
      raise TypeErr('Cannot create a consistent method resolution' + #10 +
        'order (MRO) for bases' + Msg);
    end;
    { it is next: take it off the front of every list }
    AddObj(Result, Cand);
    for I := 0 to High(Seqs) do
      if (Length(Seqs[I]) > 0) and (Seqs[I][0] = Cand) then
        Seqs[I] := Copy(Seqs[I], 1, MaxInt);
  end;
end;

{ ---- attributes ---- }

{ type(Obj), as an object of the model }
function PyTypeOf(Obj: TPyObj): TPyObj;
begin
  case Obj.Kind of
    okData: Result := BuiltinClass(DataClassName(Obj.Value));
    { the same split as in TypeName }
    okTuple:
      if Obj.IsList then
        Result := BuiltinClass('list')
      else if Obj.SetType <> '' then
        Result := BuiltinClass(Obj.SetType)
      else
        Result := BuiltinClass('tuple');
    okDict: Result := BuiltinClass('dict');
    okInstance: Result := Obj.Cls;
    okClass:
      if Obj.MetaClass = nil then
        Result := TypeCls
      else
        Result := Obj.MetaClass;
    okProperty: Result := BuiltinClass('property');
    okStaticMethod: Result := BuiltinClass('staticmethod');
    okClassMethod: Result := BuiltinClass('classmethod');
    { partial is a class of functools, not of the builtins }
    okPartial:
      Result := PyGetAttr(PyModule('functools'), 'partial');
    okGenericAlias: Result := BuiltinClass('GenericAlias');
    okUnion: Result := BuiltinClass('UnionType');
  else
    { the forms of typing have no class of their own in the model }
    { ObjectCls for the forms of typing }
    if Obj.Kind in [okTyping, okWraps] then
      Result := ObjectCls
    else
      Result := BuiltinClass(Obj.TypeName);
  end;
end;

{ the class attribute Name found along the MRO, unbound }
function MroLookup(Cls: TPyObj; const Name: string; out O: TPyObj): Boolean;
var
  Mro: TPyObjArray;
  I: Integer;
begin
  { worked out each time: bases can change after the class is made }
  Mro := ComputeMro(Cls);
  for I := 0 to High(Mro) do
    if NsFind(Mro[I].Dict, Name, O) then
      Exit(True);
  O := nil;
  Result := False;
end;

{ ---- the namespaces of classes and modules, and dir() ---- }

{ a built-in class whose objects have a __dict__ (tp_dictoffset) }
function BuiltinHasDict(C: TPyObj): Boolean;
begin
  Result := InStrs(['type', 'BaseException', 'function', 'module',
    'staticmethod', 'classmethod', 'partial', 'SimpleNamespace',
    'OrderedDict'],
    C.Name);
end;

{ one whose objects can be weakly referenced (tp_weaklistoffset) }
function BuiltinHasWeakRef(C: TPyObj): Boolean;
begin
  Result := InStrs(['type', 'function', 'module', 'method', 'set',
    'frozenset', 'memoryview', 'partial', 'code', 'generator',
    'coroutine', 'async_generator', 'GenericAlias', 'ExceptionGroup',
    'builtin_function_or_method', 'deque', 'OrderedDict', 'Pattern'], C.Name);
end;

{ one whose objects differ in size (tp_itemsize) }
function BuiltinIsVarSized(C: TPyObj): Boolean;
begin
  Result := InStrs(['int', 'tuple', 'bytes', 'type'], C.Name);
end;

{ what iterating over a value of __slots__ gives; a str counts as one }
function SlotItems(V: TPyObj): TPyObjArray;
var
  J: TJsonValue;
  S: string;
begin
  Result := nil;
  if IsStrObj(V) then
    Result := TPyObjArray.Create(V)
  else if V.Kind = okTuple then
    Result := V.Items
  else if (V.Kind = okData) and (V.Value.Kind = jkArray) then
    for J in V.Value.Items do
      AddObj(Result, PyData(J))
  { a dict of plain values, see AstLiteralEval, and one of objects }
  else if (V.Kind = okData) and (JGet(V.Value, '_lit').StringValue =
    'dict') then
    for J in JGet(V.Value, 'keys').Items do
      AddObj(Result, PyData(J))
  else if V.Kind = okDict then
    for S in V.Dict.Names do
      AddObj(Result, PyStr(S));
end;

{ whether Name ('__dict__' or '__weakref__') is a slot of the class }
function SlotNamed(C: TPyObj; const Name: string): Boolean;
var
  V, It: TPyObj;
begin
  { without __slots__ a class has both }
  if not NsFind(C.Dict, '__slots__', V) then
    Exit(True);
  for It in SlotItems(V) do
    if IsStrObj(It) and (It.Value.StringValue = Name) then
      Exit(True);
  Result := False;
end;

procedure PySetClassDoc(Cls, V: TPyObj);
var
  Old: TPyObj;
begin
  Cls.Doc := V;
  { the body of the class assigned one }
  if NsFind(Cls.Dict, '__doc__', Old) then
    NsSet(Cls.Dict, '__doc__', V);
end;

{ best_base(): the base class whose objects a class of these bases
  extends (tp_base); nil for object }
function BestBase(C: TPyObj): TPyObj; forward;

{ solid_base(): the class nearest to C, or C, whose objects differ in size
  from those of its base }
function SolidBase(C: TPyObj): TPyObj;
var
  Base, O: TPyObj;
  Own: Boolean;
begin
  Base := BestBase(C);
  if Base = nil then
    Exit(C);
  if C.Builtin then
    { an exception has the fields of its base, but for these }
    Own := (Base = ObjectCls) or InStrs(['BaseExceptionGroup', 'SystemExit',
      'NameError', 'AttributeError', 'ImportError', 'OSError',
      'StopIteration', 'SyntaxError', 'UnicodeEncodeError',
      'UnicodeDecodeError', 'UnicodeTranslateError', 'defaultdict',
      'OrderedDict'], C.Name)
  else if IsStaticClass(C) then
    Own := C.Name = 'partial'
  else
  begin
    { a member descriptor for each slot }
    Own := False;
    for O in C.Dict.Objs do
      Own := Own or ((O.Kind = okMemberDescriptor) and (O.Cls = C));
  end;
  if Own then
    Exit(C);
  Result := SolidBase(Base);
end;

function BestBase(C: TPyObj): TPyObj;
var
  B, Winner, Candidate: TPyObj;
begin
  if C = ObjectCls then
    Exit(nil);
  if Length(C.Bases) = 0 then
    Exit(ObjectCls);
  Result := C.Bases[0];
  if Length(C.Bases) = 1 then
    Exit;
  Winner := SolidBase(Result);
  for B in C.Bases do
  begin
    Candidate := SolidBase(B);
    if InObjs(ComputeMro(Winner), Candidate) then
      Continue;
    if not InObjs(ComputeMro(Candidate), Winner) then
      raise EPyTypeError.Create('multiple bases have instance lay-out ' +
        'conflict');
    Winner := Candidate;
    Result := B;
  end;
end;

{ raises the errors that best_base() has for the bases of a new class }
procedure CheckBases(C: TPyObj);
var
  B: TPyObj;
begin
  for B in C.Bases do
    if B.Builtin and InStrs(['bool', 'range', 'slice', 'memoryview',
      'NoneType', 'ellipsis', 'NotImplementedType', 'function', 'method',
      'builtin_function_or_method', 'code', 'frame', 'traceback', 'cell',
      'generator', 'coroutine', 'async_generator', 'mappingproxy',
      'Pattern', 'Match'],
      B.Name) then
      raise EPyTypeError.CreateFmt('type ''%s'' is not an acceptable ' +
        'base type', [B.Name]);
  BestBase(C);
end;

{ tp_itemsize <> 0 }
function TypeIsVarSized(C: TPyObj): Boolean;
begin
  repeat
    if C.Builtin and BuiltinIsVarSized(C) then
      Exit(True);
    C := BestBase(C);
  until C = nil;
  Result := False;
end;

{ tp_dictoffset <> 0 }
function PyHasInstanceDict(Cls: TPyObj): Boolean;
var
  Base, B: TPyObj;
begin
  Base := BestBase(Cls);
  if (Base <> nil) and PyHasInstanceDict(Base) then
    Exit(True);
  if IsStaticClass(Cls) then
    Exit(BuiltinHasDict(Cls));
  if SlotNamed(Cls, '__dict__') then
    Exit(True);
  { type_new_slots_bases(): one that is not the best base may have one }
  for B in Cls.Bases do
    if (B <> Base) and PyHasInstanceDict(B) then
      Exit(True);
  Result := False;
end;

{ tp_weaklistoffset <> 0 }
function ClassHasWeakRef(Cls: TPyObj): Boolean;
var
  Base, B: TPyObj;
begin
  Base := BestBase(Cls);
  if (Base <> nil) and ClassHasWeakRef(Base) then
    Exit(True);
  if IsStaticClass(Cls) then
    Exit(BuiltinHasWeakRef(Cls));
  { there is no place for it after items }
  if (Base <> nil) and TypeIsVarSized(Base) then
    Exit(False);
  if SlotNamed(Cls, '__weakref__') then
    Exit(True);
  for B in Cls.Bases do
    if (B <> Base) and ClassHasWeakRef(B) then
      Exit(True);
  Result := False;
end;

{ whether type_new gives C a __weakref__ that its best base has not }
function AddsWeakRef(C: TPyObj): Boolean;
begin
  Result := not IsStaticClass(C) and ClassHasWeakRef(C) and not
    ClassHasWeakRef(BestBase(C));
end;

{ the same for __dict__ }
function AddsDict(C: TPyObj): Boolean;
begin
  Result := not IsStaticClass(C) and PyHasInstanceDict(C) and not
    PyHasInstanceDict(BestBase(C));
end;

{ the __dict__ or __weakref__ descriptor of a class }
function ClassGetSet(Cls: TPyObj; const Name: string): TPyObj;
begin
  { made once, so that it is always the same object }
  if NsFind(Cls.Keywords, Name, Result) then
    Exit;
  Result := NewObj(okGetSetDescriptor);
  Result.Name := Name;
  Result.QualName := Cls.Name + '.' + Name;
  Result.ModuleName := Cls.ModuleName;
  Result.Cls := Cls;
  NsSet(Cls.Keywords, Name, Result);
end;

{ __abstractmethods__ of a class made by ABCMeta }
function AbstractMethodsObj(Cls: TPyObj): TPyObj;
var
  S: string;
begin
  Result := PyTupleOf(nil);
  Result.SetType := 'frozenset';
  for S in Cls.AbstractMethods do
    AddObj(Result.Items, PyStr(S));
end;

{ the staticmethod object around a built-in method, always the same one }
function StaticMethodOf(M: TPyObj): TPyObj;
begin
  if M.Closure = nil then
  begin
    M.Closure := NewObj(okStaticMethod);
    M.Closure.Func := M;
  end;
  Result := M.Closure;
end;

function PyClassDict(Cls: TPyObj): TPyNamespace;
var
  I: Integer;
  V: TPyObj;
begin
  Result := Default(TPyNamespace);
  if not Cls.Builtin then
    NsSet(Result, '__module__', PyStr(Cls.ModuleName));
  for I := 0 to High(Cls.Dict.Names) do
  begin
    V := Cls.Dict.Objs[I];
    { str.maketrans and the like are staticmethods there }
    if (V.Kind = okBuiltin) and V.StaticSelf then
      V := StaticMethodOf(V);
    NsSet(Result, Cls.Dict.Names[I], V);
  end;
  if AddsDict(Cls) and (NsIndex(Result, '__dict__') < 0) then
    NsSet(Result, '__dict__', ClassGetSet(Cls, '__dict__'));
  if AddsWeakRef(Cls) then
    NsSet(Result, '__weakref__', ClassGetSet(Cls, '__weakref__'));
  { type and function have a descriptor of that name }
  if not NsFind(Result, '__doc__', V) then
    if Cls.Doc <> nil then
      NsSet(Result, '__doc__', Cls.Doc)
    else
      NsSet(Result, '__doc__', PyNone);
  if Cls.HasAbstractMethods then
  begin
    NsSet(Result, '__abstractmethods__', AbstractMethodsObj(Cls));
    { the state that the C module _abc keeps }
    if not NsFind(Cls.Keywords, '_abc_impl', V) then
    begin
      V := NewObj(okInstance);
      if not NsFind(KindClasses, '_abc_data', V.Cls) then
      begin
        V.Cls := NewClass('_abc_data', '_abc_data', '_abc');
        V.Cls.Builtin := True;
        V.Cls.Bases := TPyObjArray.Create(ObjectCls);
        NsSet(KindClasses, '_abc_data', V.Cls);
      end;
      NsSet(Cls.Keywords, '_abc_impl', V);
    end;
    NsSet(Result, '_abc_impl', V);
  end;
end;

const
  { what every module has besides the names it defines }
  MODULE_NAMES: array[0..3] of string = ('__name__', '__doc__',
    '__package__', '__file__');

function PyModuleDict(M: TPyObj): TPyNamespace;
var
  I: Integer;
  V: TPyObj;
begin
  Result := Default(TPyNamespace);
  for I := 0 to High(MODULE_NAMES) do
  begin
    V := PyGetAttrDef(M, MODULE_NAMES[I], nil);
    { a built-in module has no __file__ }
    if V <> nil then
      NsSet(Result, MODULE_NAMES[I], V);
  end;
  for I := 0 to High(M.Dict.Names) do
    NsSet(Result, M.Dict.Names[I], M.Dict.Objs[I]);
end;

procedure SortNames(var A: TStringArray; L, R: Integer);
var
  I, J: Integer;
  P, T: string;
begin
  { quicksort, by the bytes: the order of the code points in UTF-8 }
  I := L;
  J := R;
  P := A[(L + R) div 2];
  repeat
    while CompareStr(A[I], P) < 0 do
      Inc(I);
    while CompareStr(A[J], P) > 0 do
      Dec(J);
    if I <= J then
    begin
      T := A[I];
      A[I] := A[J];
      A[J] := T;
      Inc(I);
      Dec(J);
    end;
  until I > J;
  if L < J then
    SortNames(A, L, J);
  if I < R then
    SortNames(A, I, R);
end;

procedure SortStrs(var A: TStringArray);
begin
  if Length(A) > 1 then
    SortNames(A, 0, High(A));
end;

function PyDir(Obj: TPyObj): TStringArray;
const
  { attr_exceptions of Objects/genericaliasobject.c }
  GA_NAMES: array[0..10] of string = ('__class__', '__origin__',
    '__args__', '__unpacked__', '__parameters__',
    '__typing_unpacked_tuple_args__', '__mro_entries__', '__reduce_ex__',
    '__reduce__', '__copy__', '__deepcopy__');
var
  Names: TStringArray;
  Count: Integer;

  { merge_class_dict: the names of the class and of its bases }
  procedure AddNames(const NS: TPyNamespace);
  var
    I: Integer;
  begin
    if Count + Length(NS.Names) > Length(Names) then
      SetLength(Names, 2 * Count + Length(NS.Names));
    for I := 0 to High(NS.Names) do
    begin
      Names[Count] := NS.Names[I];
      Inc(Count);
    end;
  end;

  procedure AddClassNames(C: TPyObj);
  var
    B: TPyObj;
  begin
    for B in ComputeMro(C) do
      AddNames(PyClassDict(B));
  end;

  { the list with each name once, in order }
  function Sorted: TStringArray;
  var
    I, N: Integer;
  begin
    SetLength(Names, Count);
    if Count > 1 then
      SortNames(Names, 0, Count - 1);
    N := 0;
    for I := 0 to Count - 1 do
      if (I = 0) or (Names[I] <> Names[N - 1]) then
      begin
        Names[N] := Names[I];
        Inc(N);
      end;
    SetLength(Names, N);
    Result := Names;
  end;

var
  D, R, V: TPyObj;
  I: Integer;
begin
  Names := nil;
  Count := 0;
  D := nil;
  { type(Obj).__dir__, or a module's own function }
  if Obj.Kind = okModule then
    NsFind(Obj.Dict, '__dir__', D)
  else if not (Obj.Kind in [okTyping, okWraps]) and
    MroLookup(PyTypeOf(Obj), '__dir__', D) and
    (D.Kind = okMethodDescriptor) then
    D := nil;
  if (Obj.Kind in [okTyping, okWraps]) or
    ((D <> nil) and not PyIsNative(D)) then
    raise EPyObjectsError.CreateFmt('the model does not know dir(%s)',
      [PyRepr(Obj)]);
  if D <> nil then
  begin
    if Obj.Kind = okModule then
      R := PyCall(D, nil, Default(TPyNamespace))
    else
      R := PyCall(D, TPyObjArray.Create(Obj), Default(TPyNamespace));
    { a list of str of either kind }
    SetLength(Names, Length(R.Items) + Length(R.Value.Items));
    for V in R.Items do
    begin
      Names[Count] := V.Value.StringValue;
      Inc(Count);
    end;
    for I := 0 to High(R.Value.Items) do
    begin
      Names[Count] := R.Value.Items[I].StringValue;
      Inc(Count);
    end;
    { sorted, but a name that comes twice stays twice }
    if Count > 1 then
      SortNames(Names, 0, Count - 1);
    Exit(Names);
  end;
  case Obj.Kind of
    okModule:
      AddNames(PyModuleDict(Obj));
    okClass:
      AddClassNames(Obj);
    okGenericAlias:
      if Obj.Func <> nil then
      begin
        { ga_dir: those of the origin and its own }
        Names := PyDir(Obj.Func);
        Count := Length(Names);
        SetLength(Names, Count + Length(GA_NAMES));
        for I := 0 to High(GA_NAMES) do
          Names[Count + I] := GA_NAMES[I];
        Inc(Count, Length(GA_NAMES));
      end;
  else
    { object.__dir__: the instance's __dict__, then its class }
    if Obj.Kind = okMethod then
      { a method has the __dict__ of its function }
      AddNames(Obj.Func.Dict)
    else if (Obj.Kind in [okFunction, okPartial]) or
      ((Obj.Kind = okInstance) and PyHasInstanceDict(Obj.Cls)) then
      AddNames(Obj.Dict);
    AddClassNames(PyTypeOf(Obj));
  end;
  Result := Sorted;
end;

{ a function bound to SelfObj }
function NewMethod(Func, SelfObj: TPyObj): TPyObj;
begin
  Result := NewObj(okMethod);
  Result.Func := Func;
  Result.SelfObj := SelfObj;
end;

{ a built-in method bound to an object or class }
function NewBoundBuiltin(Desc, SelfObj: TPyObj): TPyObj;
begin
  Result := NewObj(okBuiltin);
  Result.Name := Desc.Name;
  Result.QualName := Desc.QualName;
  Result.ModuleName := '';
  { no module: such an object has __module__ None }
  Result.SelfObj := SelfObj;
  Result.TextSig := Desc.TextSig;
  Result.Cls := Desc.Cls;
  Result.Native := Desc.Native;
end;

{ descriptor.__get__(instance, owner); Instance nil for a class access }
function DescriptorGet(V, Instance, Owner: TPyObj): TPyObj;
var
  W, Inst: TPyObj;
begin
  Result := V;
  { anything that is no descriptor is returned as it is }
  case V.Kind of
    okFunction:
      if Instance <> nil then
        Result := NewMethod(V, Instance);
    { found on an instance: bind it; on a class: the function itself }
    okClassMethod:
      Result := NewMethod(V.Func, Owner);
    okStaticMethod:
      { bound to the class, however it was reached }
      Result := V.Func;
    okProperty:
      if Instance <> nil then
      begin
        { only a getter written in Pascal can be called }
        if not PyIsNative(V.Func) then
          raise EPyAttributeError.Create(
            'the model does not call properties');
        Result := PyCall(V.Func, TPyObjArray.Create(Instance),
          Default(TPyNamespace));
      end;
    okMethodDescriptor:
      { through the class one gets the property object }
      if Instance <> nil then
        Result := NewBoundBuiltin(V, Instance);
    okClassMethodDescriptor:
      Result := NewBoundBuiltin(V, Owner);
    okWrapperDescriptor:
      if Instance <> nil then
      { __len__ and the like, bound: a method-wrapper }
      begin
        W := NewObj(okMethodWrapper);
        W.Name := V.Name;
        W.SelfObj := Instance;
        W.Cls := V.Cls;
        W.TextSig := V.TextSig;
        W.Native := V.Native;
        Result := W;
      end;
    okGetSetDescriptor, okMemberDescriptor:
      { one whose getter is written in Pascal }
      if (Instance <> nil) and Assigned(V.Native) then
        Result := V.Native(TPyObjArray.Create(Instance),
          Default(TPyNamespace));
    okInstance:
      { a descriptor whose __get__ is written in Pascal }
      if MroLookup(V.Cls, '__get__', W) and PyIsNative(W) then
      begin
        { __get__ takes None when there is no instance }
        Inst := Instance;
        if Inst = nil then
          Inst := PyNone;
        Result := PyCall(W, TPyObjArray.Create(V, Inst, Owner),
          Default(TPyNamespace));
      end;
  end;
end;

{ the class that has the __weakref__ descriptor of Cls }
function WeakRefOwner(Cls: TPyObj; out Owner: TPyObj): Boolean;
var
  V: TPyObj;
begin
  for Owner in ComputeMro(Cls) do
  begin
    if AddsWeakRef(Owner) then
      Exit(True);
    { ExceptionGroup has it in its namespace }
    if NsFind(Owner.Dict, '__weakref__', V) then
      Break;
  end;
  Owner := nil;
  Result := False;
end;

{ typing._is_dunder }
function IsDunder(const Name: string): Boolean;
begin
  Result := (Length(Name) > 4) and (Copy(Name, 1, 2) = '__') and
    (Copy(Name, Length(Name) - 1, 2) = '__');
end;

{ the error for a missing attribute, in the words of CPython }
function AttrError(Obj: TPyObj; const Name: string): EPyAttributeError;
begin
  { these raise it with the name alone }
  if (Obj.Kind = okClass) and (Name = '__abstractmethods__') or
    (Obj.Kind = okTyping) and (Obj.TypingForm <> '') and
    ((Obj.Name <> 'Any') or (Name = '__abstractmethods__')) then
    Result := EPyAttributeError.Create(Name)
  { a class and a module are named, other objects give their type }
  else if Obj.Kind = okClass then
    Result := EPyAttributeError.CreateFmt(
      'type object ''%s'' has no attribute ''%s''', [PyTpName(Obj), Name])
  { typing.Any is a class }
  else if (Obj.Kind = okTyping) and (Obj.TypingForm <> '') then
    Result := EPyAttributeError.CreateFmt(
      'type object ''%s'' has no attribute ''%s''', [Obj.Name, Name])
  else if Obj.Kind = okModule then
    Result := EPyAttributeError.CreateFmt(
      'module ''%s'' has no attribute ''%s''', [Obj.Name, Name])
  else
    Result := EPyAttributeError.CreateFmt(
      '''%s'' object has no attribute ''%s''', [Obj.TypeName, Name]);
end;

{ getattr without an error: False when there is no such attribute }
function TryGetAttr(Obj: TPyObj; const Name: string; out R: TPyObj): Boolean;
const
  { attr_exceptions of Objects/genericaliasobject.c }
  GA_ATTR_EXCEPTIONS: array of string = ('__class__', '__origin__',
    '__args__', '__unpacked__', '__parameters__',
    '__typing_unpacked_tuple_args__', '__mro_entries__', '__reduce_ex__',
    '__reduce__', '__copy__', '__deepcopy__');
var
  V, C: TPyObj;
begin
  R := nil;
  Result := True;
  { __class__ works on every object with a class in the model }
  if (Name = '__class__') and not (Obj.Kind in [okTyping, okWraps]) then
  begin
    R := PyTypeOf(Obj);
    Exit;
  end;
  { first what the kinds keep in fields of their own }
  case Obj.Kind of
    okModule:
      begin
        { the name wins over anything the module may define }
        if Name = '__name__' then
        begin
          R := PyStr(Obj.Name);
          Exit;
        end
        { then its globals }
        else if NsFind(Obj.Dict, Name, R) then
          Exit(True);
        { a module that does not set __doc__ has the docstring or None }
        if Name = '__doc__' then
        begin
          R := Obj.Doc;
          if R = nil then
            R := PyNone;
          Exit;
        end;
        { built-in modules have no file }
        if Name = '__package__' then
        begin
          { the package a module is in; the model has no packages }
          R := PyStr(Copy(Obj.Name, 1, Obj.Name.LastIndexOf('.')));
          Exit;
        end;
        if (Name = '__file__') and not Obj.Builtin and (Obj.FileName <> '')
        then
        begin
          R := PyStr(Obj.FileName);
          Exit;
        end;
      end;
    okClass:
      begin
        { the attributes of type itself }
        if Name = '__name__' then
          R := PyStr(Obj.Name)
        else if Name = '__qualname__' then
          R := PyStr(Obj.QualName)
        else if Name = '__module__' then
          R := PyStr(Obj.ModuleName)
        else if Name = '__doc__' then
        begin
          { one that the body assigned, then the docstring }
          if NsFind(Obj.Dict, Name, V) and not Obj.Builtin then
            R := DescriptorGet(V, nil, Obj)
          else
            R := Obj.Doc;
          if R = nil then
            R := PyNone;
        end
        else if Name = '__base__' then
        begin
          R := BestBase(Obj);
          if R = nil then
            R := PyNone;
        end
        else if Name = '__dict__' then
        begin
          { a view of the namespace; the arrays are copied when changed }
          R := NewObj(okMappingProxy);
          R.Dict := PyClassDict(Obj);
        end
        else if (Name = '__abstractmethods__') and Obj.HasAbstractMethods
        then
          R := AbstractMethodsObj(Obj)
        else if Name = '__text_signature__' then
        begin
          { an empty text stands for None }
          if Obj.TextSig = '' then
            R := PyNone
          else
            R := PyStr(Obj.TextSig);
        end
        else if (Name = '__annotations__') and (not Obj.Builtin or
          (Obj.Name = 'ExceptionGroup')) then
        begin
          { ExceptionGroup is the one built-in class that type() made }
          { its own ones only; type_get_annotations makes the dict of a
            class that has none }
          if not NsFind(Obj.Dict, Name, R) then
          begin
            R := NewObj(okDict);
            NsSet(Obj.Dict, Name, R);
          end;
        end
        else if Name = '__type_params__' then
        begin
          { its own ones only, not those of a base }
          if not NsFind(Obj.Dict, Name, R) then
            R := PyTupleOf(nil);
        end
        else if Name = '__mro__' then
          R := PyTupleOf(ComputeMro(Obj))
        else if Name = '__bases__' then
          R := PyTupleOf(Obj.Bases)
        else if (Name = '__weakref__') and WeakRefOwner(Obj, V) then
          R := ClassGetSet(V, Name)
        { the class and its bases, then the metaclass }
        else if MroLookup(Obj, Name, V) then
          R := DescriptorGet(V, nil, Obj)
        else if MroLookup(PyTypeOf(Obj), Name, V) then
        begin
          R := DescriptorGet(V, Obj, PyTypeOf(Obj));
          { an attribute of type that the model has no value for }
          if (R = V) and (R.Kind in [okGetSetDescriptor,
            okMemberDescriptor]) then
            R := nil;
        end;
        if R <> nil then
          Exit;
      end;
    okInstance, okData, okTuple, okDict, okPartial:
      begin
        { an attribute of an instance }
        C := PyTypeOf(Obj);
        { the parts of a partial }
        if Obj.Kind = okPartial then
        begin
          case Name of
            'func': R := Obj.Func;
            'args': R := PyTupleOf(Obj.Items);
            'keywords': R := PyDictOf(Obj.Keywords);
            '__dict__': R := PyDictOf(Obj.Dict);
          end;
          if R <> nil then
            Exit;
        end;
        { its own __dict__ goes before the class }
        if (Obj.Kind = okInstance) and NsFind(Obj.Dict, Name, R) then
          Exit;
        if (Obj.Kind = okInstance) and (Name = '__dict__') and
          PyHasInstanceDict(C) then
        begin
          R := PyDictOf(Obj.Dict);
          Exit;
        end;
        { nothing refers to it weakly }
        if (Name = '__weakref__') and ClassHasWeakRef(C) then
        begin
          R := PyNone;
          Exit;
        end;
        { these two are asked of the class }
        if (Name = '__doc__') or (Name = '__module__') then
          Exit(TryGetAttr(C, Name, R));
        { found in the class: bind it to the object }
        if MroLookup(C, Name, V) then
        begin
          R := DescriptorGet(V, Obj, C);
          { a slot without a value, or a C attribute the model has none
            for, is no attribute }
          Result := not ((R = V) and (R.Kind in [okGetSetDescriptor,
            okMemberDescriptor]));
          if not Result then
            R := nil;
          Exit;
        end;
      end;
    okFunction:
      begin
        if Name = '__name__' then
          R := PyStr(Obj.Name)
        else if Name = '__qualname__' then
          R := PyStr(Obj.QualName)
        else if Name = '__module__' then
        begin
          { an empty name stands for None, as do the nil fields below }
          if Obj.ModuleName = '' then
            R := PyNone
          else
            R := PyStr(Obj.ModuleName);
        end
        else if Name = '__doc__' then
        begin
          R := Obj.Doc;
          if R = nil then
            R := PyNone;
        end
        else if Name = '__code__' then
          R := Obj.CodeObj
        else if Name = '__defaults__' then
        begin
          R := Obj.Defaults;
          if R = nil then
            R := PyNone;
        end
        else if Name = '__kwdefaults__' then
        begin
          R := Obj.KwDefaults;
          if R = nil then
            R := PyNone;
        end
        else if Name = '__annotations__' then
          R := Obj.Annotations
        else if Name = '__type_params__' then
          R := PyTupleOf(Obj.Params)
        else if (Name = '__globals__') and (Obj.Globals <> nil) then
          R := PyDictOf(PyModuleDict(Obj.Globals))
        else if Name = '__dict__' then
          R := PyDictOf(Obj.Dict)
        { attributes that were set on the function }
        else if NsFind(Obj.Dict, Name, R) then
          Exit;
        if R <> nil then
          Exit;
      end;
    okMethod:
      begin
        if Name = '__func__' then
          R := Obj.Func
        else if Name = '__self__' then
          R := Obj.SelfObj
        { a method passes on what it does not know to its function }
        else if (Name <> '__class__') then
          Exit(TryGetAttr(Obj.Func, Name, R));
        if R <> nil then
          Exit;
      end;
    okBuiltin, okMethodDescriptor, okClassMethodDescriptor,
    okWrapperDescriptor, okMethodWrapper:
      begin
        if Name = '__name__' then
          R := PyStr(Obj.Name)
        else if Name = '__qualname__' then
          R := PyStr(Obj.QualName)
        { built-ins have a text signature instead of a code object }
        else if Name = '__text_signature__' then
        begin
          if Obj.TextSig = '' then
            R := PyNone
          else
            R := PyStr(Obj.TextSig);
        end
        { only bound objects have a __self__ }
        else if (Name = '__self__') and (Obj.Kind in [okBuiltin,
          okMethodWrapper]) then
        begin
          R := Obj.SelfObj;
          if (R = nil) or Obj.StaticSelf then
            R := PyNone;
        end
        else if (Name = '__module__') and (Obj.Kind = okBuiltin) then
        begin
          if Obj.ModuleName = '' then
            R := PyNone
          else
            R := PyStr(Obj.ModuleName);
        end
        { the tables have no docstrings }
        else if Name = '__doc__' then
          R := PyNone;
        if R <> nil then
          Exit;
      end;
    okStaticMethod, okClassMethod:
      begin
        { both names give the wrapped function }
        if Name = '__func__' then
          R := Obj.Func
        else if Name = '__wrapped__' then
          R := Obj.Func
        { the flag of the function inside }
        else if (Name = '__isabstractmethod__') then
          R := PyData(JsonBool(Obj.Func.IsAbstractMethod));
        if R <> nil then
          Exit;
      end;
    okProperty:
      begin
        if Name = 'fget' then
          R := Obj.Func
        { a property takes its docstring from the getter }
        else if Name = '__doc__' then
          Exit(TryGetAttr(Obj.Func, '__doc__', R));
        if R <> nil then
          Exit;
      end;
    okCode:
      begin
        { the counts that inspect reads from a code object }
        if Name = 'co_firstlineno' then
          R := PyData(JsonInt(Obj.FirstLineno))
        else if Name = 'co_filename' then
          R := PyStr(Obj.FileName)
        else if Name = 'co_name' then
          R := PyStr(Obj.Name)
        else if Name = 'co_qualname' then
          R := PyStr(Obj.QualName)
        else if Name = 'co_flags' then
          R := PyData(JsonInt(Obj.Flags))
        else if Name = 'co_argcount' then
          R := PyData(JsonInt(Obj.ArgCount))
        else if Name = 'co_posonlyargcount' then
          R := PyData(JsonInt(Obj.PosOnlyCount))
        else if Name = 'co_kwonlyargcount' then
          R := PyData(JsonInt(Obj.KwOnlyCount));
        if R <> nil then
          Exit;
      end;
    okTyping, okGenericAlias, okUnion:
      begin
        { a generic alias with an origin has the origin's module }
        if (Name = '__module__') and ((Obj.Kind <> okGenericAlias) or
          (Obj.Func = nil)) then
          R := PyStr(Obj.ModuleName)
        else if (Name = '__origin__') and (Obj.Func <> nil) then
          R := Obj.Func
        { only forms of the Typing unit have the parts below }
        else if (Obj.TypingForm <> '') and (Name = '__args__') and
          (Obj.TypingForm <> 'special') and
          (Obj.TypingForm <> 'specialgeneric') then
          R := PyTupleOf(Obj.Items)
        else if (Obj.TypingForm <> '') and (Name = '__parameters__') and
          (Obj.TypingForm <> 'special') and
          (Obj.TypingForm <> 'specialgeneric') then
          R := PyTupleOf(Obj.Params)
        { _BaseGenericAlias.__getattr__ and _SpecialForm.__getattr__ }
        else if (Obj.Kind = okTyping) and (Obj.TypingForm <> '') and
          ((Name = '__name__') or (Name = '__qualname__')) then
        begin
          R := PyStr(Obj.Name);
          if (Obj.Name = '') and (Obj.Func <> nil) then
            R := PyGetAttr(Obj.Func, '__name__');
        end
        else if (Obj.Kind = okTyping) and (Obj.TypingForm <> '') and
          (Obj.Func <> nil) and not IsDunder(Name) then
        begin
          R := PyGetAttr(Obj.Func, Name);
          Exit;
        end
        else if (Obj.TypingForm = 'annotated') and (Name = '__metadata__') then
          R := PyTupleOf(Obj.Metadata)
        else if (Obj.TypingForm = 'ga') and (Name = '__unpacked__') then
          R := PyData(Json.JsonBool(Obj.Starred))
        { ga_getattro: the other attributes are the origin's }
        else if (Obj.Kind = okGenericAlias) and (Obj.Func <> nil) and
          not InStrs(GA_ATTR_EXCEPTIONS, Name) then
        begin
          R := PyGetAttr(Obj.Func, Name);
          Exit;
        end;
        if R <> nil then
          Exit;
      end;
  end;
  { the attributes of the object's class }
  if not (Obj.Kind in [okClass, okTyping, okWraps]) then
  begin
    C := PyTypeOf(Obj);
    { nothing special: look in the class of the object }
    if MroLookup(C, Name, V) then
    begin
      R := DescriptorGet(V, Obj, C);
      { a descriptor without a value here counts as no attribute }
      Result := not (R.Kind in [okGetSetDescriptor, okMemberDescriptor]);
      if not Result then
        R := nil;
      Exit;
    end;
  end;
  Result := False;
end;

{ getattr with an error }
function PyGetAttr(Obj: TPyObj; const Name: string): TPyObj;
begin
  if not TryGetAttr(Obj, Name, Result) then
    raise AttrError(Obj, Name);
end;

{ getattr(Obj, Name, Default) }
function PyGetAttrDef(Obj: TPyObj; const Name: string;
  Default: TPyObj): TPyObj;
begin
  { a descriptor can raise the error too }
  try
    if not TryGetAttr(Obj, Name, Result) then
      Result := Default;
  except
    on EPyAttributeError do
      Result := Default;
  end;
end;

{ hasattr }
function PyHasAttr(Obj: TPyObj; const Name: string): Boolean;
var
  R: TPyObj;
begin
  try
    Result := TryGetAttr(Obj, Name, R);
  except
    on EPyAttributeError do
      Result := False;
  end;
end;

{ the message of object_new for an abstract class: the names sorted }
function AbstractInstantiationMessage(Cls: TPyObj): string;
var
  Names: TStringArray;
  I, J: Integer;
  T, Joined: string;
begin
  { an insertion sort; the lists are short }
  Names := Copy(Cls.AbstractMethods);
  for I := 1 to High(Names) do
  begin
    T := Names[I];
    J := I - 1;
    while (J >= 0) and (Names[J] > T) do
    begin
      Names[J + 1] := Names[J];
      Dec(J);
    end;
    Names[J + 1] := T;
  end;
  { 'a', 'b', 'c' }
  Joined := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Joined := Joined + ', ';
    Joined := Joined + PythonReprStr(Names[I]);
  end;
  { the message has a plural s unless there is exactly one }
  if Length(Names) = 1 then
    T := ''
  else
    T := 's';
  Result := Format('Can''t instantiate abstract class %s without an ' +
    'implementation for abstract method%s %s', [Cls.Name, T, Joined]);
end;

function PyNewInstance(Cls: TPyObj): TPyObj;
var
  V: TPyObj;
begin
  { the common built-in types give an empty value }
  if Cls.Builtin then
  begin
    if Cls.Name = 'list' then
      Exit(PyData(JsonArray([])));
    if Cls.Name = 'tuple' then
      Exit(PyData(PyTuple([])));
    if Cls.Name = 'dict' then
      Exit(PyDictOf(Default(TPyNamespace)));
    if Cls.Name = 'str' then
      Exit(PyStr(''));
    if Cls.Name = 'int' then
      Exit(PyData(JsonInt(0)));
  end;
  { object_new: a class with abstract methods cannot be instantiated }
  if Cls.HasAbstractMethods and (Length(Cls.AbstractMethods) > 0) then
    raise EPyTypeError.Create(AbstractInstantiationMessage(Cls));
  Result := NewObj(okInstance);
  Result.Cls := Cls;
  { whether the instance can be called is noted at once }
  Result.Callable := MroLookup(Cls, '__call__', V) and
    (V.Kind = okFunction);
end;

{ callable(Obj) }
function PyCallable(Obj: TPyObj): Boolean;
begin
  case Obj.Kind of
    okClass, okFunction, okMethod, okBuiltin, okMethodDescriptor,
    okClassMethodDescriptor, okWrapperDescriptor, okMethodWrapper,
    okPartial, okStaticMethod, okWraps:
      Result := True;
    okInstance: Result := Obj.Callable;
  else
    Result := False;
  end;
end;

{ ---- keyword and isidentifier ---- }

const
  KEYWORDS: array[0..34] of string = ('False', 'None', 'True', 'and', 'as',
    'assert', 'async', 'await', 'break', 'class', 'continue', 'def', 'del',
    'elif', 'else', 'except', 'finally', 'for', 'from', 'global', 'if',
    'import', 'in', 'is', 'lambda', 'nonlocal', 'not', 'or', 'pass',
    'raise', 'return', 'try', 'while', 'with', 'yield');

{ the words of keyword.kwlist; soft keywords such as match are not in it }
function PyIsKeyword(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(KEYWORDS) do
    if KEYWORDS[I] = S then
      Exit(True);
  Result := False;
end;

{ true for a name Python would accept, keywords included }
function PyIsIdentifier(const S: string): Boolean;
begin
  Result := StringX.PythonIsIdentifier(S);
end;

{ ---- the evaluator of the model (module loading, eval of annotations) ---- }

{ where a piece of code looks for names }
type
  TScope = record
    Local: TPyObj;   { a class, or an okDict of a function's locals; nil }
    Globals: TPyObj; { the module }
    { the type parameters of the def or class whose annotations or bases
      are evaluated, and those of the generic definitions around it }
    Own, Outer: TPyNamespace;
  end;

{ the type parameters that code inside Scope can see }
function SeenTypeParams(const Scope: TScope): TPyNamespace;
var
  I: Integer;
begin
  { a copy: the inner ones hide those with the same name }
  Result.Names := Copy(Scope.Outer.Names);
  Result.Objs := Copy(Scope.Outer.Objs);
  for I := 0 to High(Scope.Own.Names) do
    NsSet(Result, Scope.Own.Names[I], Scope.Own.Objs[I]);
end;

{ the scope of the type parameters of a def or class statement: Scope
  itself when it has none. Vars are the parameters. }
function TypeParamScope(const Node: TJsonValue; const Scope: TScope;
  out Vars: TPyObjArray): TScope;
var
  Params: TJsonValue;
  Seen: TPyNamespace;
  I: Integer;
begin
  Result := Scope;
  Vars := nil;
  { a lambda has no such field }
  Params := JGet(Node, 'type_params');
  if (Params.Kind <> jkArray) or (Length(Params.Items) = 0) then
    Exit;
  if not Assigned(PyTypingTypeParams) then
    raise EPyObjectsError.Create('type parameters need the Typing unit');
  Seen := SeenTypeParams(Scope);
  Vars := PyTypingTypeParams(Params, Scope.Globals, Scope.Local, Seen);
  Result.Outer := Seen;
  Result.Own := Default(TPyNamespace);
  for I := 0 to High(Vars) do
    NsSet(Result.Own, Ast.AstGetField(Params.Items[I], 'name').StringValue,
      Vars[I]);
end;

function EvalNode(const Node: TJsonValue; const Scope: TScope): TPyObj;
  forward;

{ _Py_Mangle: __x in class C is _C__x }
function MangleName(const ClassName, Name: string): string;
var
  I: Integer;
begin
  if (Copy(Name, 1, 2) <> '__') or (Copy(Name, Length(Name) - 1, 2) = '__')
    or (Pos('.', Name) > 0) then
    Exit(Name);
  I := 1;
  while (I <= Length(ClassName)) and (ClassName[I] = '_') do
    Inc(I);
  { a class named only with underscores changes nothing }
  if I > Length(ClassName) then
    Exit(Name);
  Result := '_' + Copy(ClassName, I, MaxInt) + Name;
end;

{ a name as code in Scope means it: private names of a class body }
function ScopeName(const Name: string; Local: TPyObj): string;
begin
  if (Local <> nil) and (Local.Kind = okClass) then
    Result := MangleName(Local.Name, Name)
  else
    Result := Name;
end;

{ local, type parameters, global, built-in: the order Python uses }
function LookupName(const AName: string; const Scope: TScope): TPyObj;
var
  Name: string;
begin
  Name := ScopeName(AName, Scope.Local);
  if NsFind(Scope.Own, Name, Result) then
    Exit;
  if (Scope.Local <> nil) and NsFind(Scope.Local.Dict, Name, Result) then
    Exit;
  if NsFind(Scope.Outer, Name, Result) then
    Exit;
  if (Scope.Globals <> nil) and NsFind(Scope.Globals.Dict, Name, Result) then
    Exit;
  if NsFind(PyBuiltins.Dict, Name, Result) then
    Exit;
  if Name = 'None' then
    Exit(PyNone);
  raise EPyObjectsError.CreateFmt('name ''%s'' is not defined', [Name]);
end;

{ typing._type_repr }
function TypeRepr(O: TPyObj): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  if IsClass(O) then
  begin
    if O.ModuleName = 'builtins' then
      Exit(O.QualName);
    Exit(O.ModuleName + '.' + O.QualName);
  end;
  { the literal ... is written as it is }
  if (O.Kind = okData) and (JGet(O.Value, '_lit').StringValue =
    'ellipsis') and (O.Value.Kind = jkObject) then
    Exit('...');
  if IsNone(O) then
    Exit('None');
  if O.Kind = okTuple then
  begin
    { a list of arguments (Callable[[int], str]) }
    Parts := nil;
    for I := 0 to High(O.Items) do
      AddStr(Parts, TypeRepr(O.Items[I]));
    Exit('[' + JoinStr(Parts, ', ') + ']');
  end;
  { a value or a typing form: its repr }
  Result := PyRepr(O);
end;

{ an alias of the simple typing module, which only has a text }
function NewTyping(const Text: string): TPyObj;
begin
  Result := NewObj(okTyping);
  Result.Name := '_GenericAlias';
  Result.ModuleName := 'typing';
  Result.Text := Text;
end;

{ Base[Args] for the simple typing module and built-in classes }
function Subscript(Base: TPyObj; const Args: TPyObjArray): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
  Nones: Integer;
  M: TPyObj;
  NonNone: TPyObjArray;
begin
  Parts := nil;
  if Base.Kind = okTyping then
  begin
    { Optional[X] keeps its name }
    if Base.Name = 'Optional' then
      Exit(NewTyping('typing.Optional[' + TypeRepr(Args[0]) + ']'));
    { Union of X and None prints as Optional[X] }
    if Base.Name = 'Union' then
    begin
      Nones := 0;
      NonNone := nil;
      for I := 0 to High(Args) do
        if IsNone(Args[I]) then
          Inc(Nones)
        else
          AddObj(NonNone, Args[I]);
      if (Nones = 1) and (Length(NonNone) = 1) then
        Exit(NewTyping('typing.Optional[' + TypeRepr(NonNone[0]) + ']'));
      { inside a longer Union, None shows as NoneType }
      for I := 0 to High(Args) do
        if IsNone(Args[I]) then
          AddStr(Parts, 'NoneType')
        else
          AddStr(Parts, TypeRepr(Args[I]));
      Exit(NewTyping('typing.Union[' + JoinStr(Parts, ', ') + ']'));
    end;
    if (Base.Name = 'Tuple') and (Length(Args) = 0) then
      Exit(NewTyping('typing.Tuple[()]'));
    for I := 0 to High(Args) do
      AddStr(Parts, TypeRepr(Args[I]));
    Result := NewTyping(Base.Text + '[' + JoinStr(Parts, ', ') + ']');
    Result.Func := Base;  { __origin__ }
    Exit;
  end;
  { list[int]: a generic alias of a built-in class }
  if IsClass(Base) and Base.Builtin then
  begin
    for I := 0 to High(Args) do
      AddStr(Parts, TypeRepr(Args[I]));
    Result := NewObj(okGenericAlias);
    Result.ModuleName := 'builtins';
    Result.Text := Base.Name + '[' + JoinStr(Parts, ', ') + ']';
    Exit;
  end;
  { neither the class nor its metaclass has a method for it }
  if IsClass(Base) and not MroLookup(Base, '__class_getitem__', M) and not
    MroLookup(PyTypeOf(Base), '__getitem__', M) then
    raise EPyTypeError.CreateFmt('type ''%s'' is not subscriptable',
      [PyTpName(Base)]);
  raise EPyObjectsError.CreateFmt('the model cannot subscript %s',
    [PyRepr(Base)]);
end;

{ evaluate the nodes of a list, from left to right }
{ the items of O in *O }
function StarItems(O: TPyObj): TPyObjArray;
var
  V: TJsonValue;
  Item: TPyObj;
begin
  Result := nil;
  if O.Kind = okTuple then
    Exit(Copy(O.Items));
  { a tuple or list of plain values }
  if (O.Kind = okData) and (O.Value.Kind = jkArray) then
  begin
    for V in O.Value.Items do
      AddObj(Result, PyData(V));
    Exit;
  end;
  { *Ts and *tuple[int, str] }
  Item := nil;
  if Assigned(PyTypingIter) then
    Item := PyTypingIter(O);
  if Item = nil then
    raise TypeErr(Format('Value after * must be an iterable, not %s',
      [PyTpName(PyTypeOf(O))]));
  Result := TPyObjArray.Create(Item);
end;

function EvalList(const Items: TJsonValue; const Scope: TScope):
  TPyObjArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Items.Items) do
    if Ast.AstNodeType(Items.Items[I]) = 'Starred' then
      Result := Concat(Result, StarItems(EvalNode(
        Ast.AstGetField(Items.Items[I], 'value'), Scope)))
    else
      AddObj(Result, EvalNode(Items.Items[I], Scope));
end;

function MakeFunctionObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string; Nested: Boolean): TPyObj; forward;

{ a function written in Python, or a descriptor of one }
function IsPythonCallable(V: TPyObj): Boolean;
begin
  Result := V.Kind in [okFunction, okStaticMethod, okClassMethod,
    okPartial, okProperty];
end;

{ the class C has object's __new__ and __init__ }
function HasObjectNew(C: TPyObj): Boolean;
var
  V: TPyObj;
begin
  Result := MroLookup(C, '__new__', V) and (V.SelfObj = ObjectCls) and
    MroLookup(C, '__init__', V) and (V.Cls = ObjectCls);
end;

{ a built-in class whose tp_new is NULL, such as generator }
function HasNoNew(C: TPyObj): Boolean;
var
  V: TPyObj;
begin
  Result := C.Builtin and InObjs(KindClasses.Objs, C) and
    not NsFind(C.Dict, '__new__', V);
end;

{ calling the class C runs a constructor or an __init__ written in Pascal }
function HasNativeInit(C: TPyObj): Boolean;
var
  V: TPyObj;
begin
  { a constructor, or a native __init__ and no __new__ of its own }
  Result := Assigned(C.Native) or (MroLookup(C, '__init__', V) and
    PyIsNative(V) and MroLookup(C, '__new__', V) and
    not IsPythonCallable(V));
end;

{ a call in a default value, an annotation or a decorator }
function EvalCall(const Node: TJsonValue; const Scope: TScope): TPyObj;
var
  KwNs: TPyNamespace;
  F, V: TPyObj;
  Args: TPyObjArray;
  Kws: TJsonValue;
  I: Integer;
begin
  { the function first, then the arguments, as Python does }
  F := EvalNode(AstGetField(Node, 'func'), Scope);
  Args := EvalList(AstGetField(Node, 'args'), Scope);
  Kws := AstGetField(Node, 'keywords');
  { partial(f, ...) makes a partial object }
  if IsClass(F) and (F.ModuleName = 'functools') and (F.Name = 'partial') then
  begin
    if Length(Args) = 0 then
      raise TypeErr('type ''partial'' takes at least one argument');
    Result := NewObj(okPartial);
    Result.Func := Args[0];
    Result.Items := Copy(Args, 1, MaxInt);
    { partial(partial(f, ...), ...) flattens }
    if Result.Func.Kind = okPartial then
    begin
      Result.Items := Concat(Result.Func.Items, Result.Items);
      { copies, so that the inner partial does not change }
      Result.Keywords := Result.Func.Keywords;
      Result.Keywords.Names := Copy(Result.Keywords.Names);
      Result.Keywords.Objs := Copy(Result.Keywords.Objs);
      Result.Func := Result.Func.Func;
    end;
    { new keywords replace the ones of the inner partial }
    for I := 0 to High(Kws.Items) do
      NsSet(Result.Keywords, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    Exit;
  end;
  { wraps(f) gives a decorator that remembers f }
  if (F.Kind = okWraps) and (F.Name = 'wraps') then
  begin
    Result := NewObj(okWraps);
    Result.Name := 'wraps()';
    Result.Func := Args[0];
    Exit;
  end;
  if IsClass(F) and HasNoNew(F) then
    raise TypeErr(Format('cannot create ''%s'' instances', [PyTpName(F)]));
  { a built-in class with a constructor, or one whose __init__ is written
    in Pascal }
  if IsClass(F) and HasNativeInit(F) then
  begin
    { the keywords, evaluated }
    KwNs := Default(TPyNamespace);
    for I := 0 to High(Kws.Items) do
      NsSet(KwNs, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    Exit(PyCall(F, Args, KwNs));
  end;
  { an instance whose class has a __call__ written in Pascal }
  if (F.Kind = okInstance) and MroLookup(F.Cls, '__call__', V) and
    PyIsNative(V) then
  begin
    KwNs := Default(TPyNamespace);
    for I := 0 to High(Kws.Items) do
      NsSet(KwNs, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    { __call__ gets the instance as its first argument }
    Exit(PyCall(V, Concat(TPyObjArray.Create(F), Args), KwNs));
  end;
  { a class whose metaclass has a __call__ written in Pascal (a function
    or a staticmethod) }
  if IsClass(F) and (F.MetaClass <> nil) and
    MroLookup(F.MetaClass, '__call__', V) and (PyIsNative(V) or
    ((V.Kind = okStaticMethod) and PyIsNative(V.Func))) then
  begin
    KwNs := Default(TPyNamespace);
    for I := 0 to High(Kws.Items) do
      NsSet(KwNs, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    { a staticmethod gets no class in front }
    if V.Kind = okStaticMethod then
      Exit(PyCall(V.Func, Args, KwNs));
    Exit(PyCall(V, Concat(TPyObjArray.Create(F), Args), KwNs));
  end;
  { a class whose __new__ is written in Pascal }
  if IsClass(F) and MroLookup(F, '__new__', V) and
    (V.Kind = okStaticMethod) and PyIsNative(V.Func) then
  begin
    KwNs := Default(TPyNamespace);
    for I := 0 to High(Kws.Items) do
      NsSet(KwNs, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    { __new__ gets the class as its first argument }
    Exit(PyCall(V.Func, Concat(TPyObjArray.Create(F), Args), KwNs));
  end;
  { object(): a class whose __new__ and __init__ are object's, called
    with no arguments }
  if IsClass(F) and (Length(Args) = 0) and (Length(Kws.Items) = 0) and
    MroLookup(F, '__init__', V) and not IsPythonCallable(V) and
    MroLookup(F, '__new__', V) and not IsPythonCallable(V) then
    Exit(PyNewInstance(F));
  if IsClass(F) and HasObjectNew(F) then
    raise TypeErr(F.Name + '() takes no arguments');
  { an ordinary function written in Pascal }
  if PyIsNative(F) then
  begin
    KwNs := Default(TPyNamespace);
    for I := 0 to High(Kws.Items) do
      NsSet(KwNs, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    Exit(PyCall(F, Args, KwNs));
  end;
  { a class without __call__ }
  if (F.Kind = okInstance) and not MroLookup(F.Cls, '__call__', V) then
    raise TypeErr(Format('''%s'' object is not callable', [PyTpName(F.Cls)]));
  { a function written in Python: its body cannot be run }
  raise EPyObjectsError.CreateFmt('the model cannot call %s', [PyRepr(F)]);
end;

{ a dict display of str constant keys: an okDict }
function EvalDictDisplay(const Node: TJsonValue; const Scope: TScope): TPyObj;
var
  Keys, Values: TJsonValue;
  K: TJsonValue;
  I: Integer;
begin
  Keys := AstGetField(Node, 'keys');
  Values := AstGetField(Node, 'values');
  Result := NewObj(okDict);
  { build the dict pair by pair, in the order of the text }
  for I := 0 to High(Keys.Items) do
  begin
    K := Keys.Items[I];
    { None as a key stands for **other }
    if (K.Kind = jkNull) or (AstNodeType(K) <> 'Constant') or
      (AstGetField(K, 'value').Kind <> jkString) then
      raise EPyObjectsError.CreateFmt('the model cannot evaluate %s',
        [AstUnparse(Node)]);
    NsSet(Result.Dict, AstGetField(K, 'value').StringValue,
      EvalNode(Values.Items[I], Scope));
  end;
end;

{ the value of an expression, for the forms the header lists }
function EvalNode(const Node: TJsonValue; const Scope: TScope): TPyObj;
var
  T: string;
  V: TJsonValue;
  L, R, Sl: TPyObj;
  Items: TPyObjArray;
  Parts: TStringArray;
begin
  T := AstNodeType(Node);
  if T = 'Name' then
    Exit(LookupName(AstGetField(Node, 'id').StringValue, Scope));
  if T = 'Attribute' then
    { the object first, then its attribute }
    Exit(PyGetAttr(EvalNode(AstGetField(Node, 'value'), Scope),
      ScopeName(Ast.AstGetField(Node, 'attr').StringValue, Scope.Local)));
  if T = 'Lambda' then
    Exit(MakeFunctionObj(Node, Scope, '', False));
  { f(...) }
  if T = 'Call' then
    Exit(EvalCall(Node, Scope));
  { X[Y] }
  if T = 'Subscript' then
  begin
    L := EvalNode(AstGetField(Node, 'value'), Scope);
    Sl := EvalNode(AstGetField(Node, 'slice'), Scope);
    { an item of a tuple of objects, by its place }
    if (L.Kind = okTuple) and (Sl.Kind = okData) and
      (Sl.Value.Kind = jkNumber) and (Sl.Value.NumberValue >= 0) and
      (Sl.Value.NumberValue < Length(L.Items)) then
      Exit(L.Items[Trunc(Sl.Value.NumberValue)]);
    { a value of a dict, by its str key }
    if (L.Kind = okDict) and IsStrObj(Sl) then
    begin
      if not NsFind(L.Dict, Sl.Value.StringValue, Result) then
        raise EPyKeyError.Create(PyRepr(Sl));
      Exit;
    end;
    { a form of the Typing unit }
    if Assigned(PyTypingSubscript) and ((L.TypingForm <> '') or
      (IsClass(L) and L.Builtin)) then
      Exit(PyTypingSubscript(L, Sl));
    { X[A, B] has a tuple of items, X[A] just one }
    if Sl.Kind = okTuple then
      Items := Sl.Items
    else if (Sl.Kind = okData) and IsPyTuple(Sl.Value) then
    begin
      Items := nil;
      { a tuple of plain values: make an object of each }
      for V in Sl.Value.Items do
        AddObj(Items, PyData(V));
    end
    else
      Items := TPyObjArray.Create(Sl);
    { a __class_getitem__ written in Pascal }
    if IsClass(L) and MroLookup(L, '__class_getitem__', R) and
      ((R.Kind = okClassMethod) and (PyIsNative(R.Func) or
      IsClass(R.Func) and Assigned(R.Func.Native)) or
      (R.Kind = okClassMethodDescriptor) and Assigned(R.Native)) then
      Exit(PyCall(DescriptorGet(R, nil, L), TPyObjArray.Create(Sl),
        Default(TPyNamespace)));
    { one that a class inherits from list, dict, tuple and so on }
    if Assigned(PyTypingSubscript) and IsClass(L) and
      MroLookup(L, '__class_getitem__', R) and
      (R.Kind = okClassMethodDescriptor) then
      Exit(PyTypingSubscript(L, Sl));
    Exit(Subscript(L, Items));
  end;
  { X | Y }
  if (T = 'BinOp') and (AstNodeType(AstGetField(Node, 'op')) = 'BitOr') then
  begin
    L := EvalNode(AstGetField(Node, 'left'), Scope);
    R := EvalNode(AstGetField(Node, 'right'), Scope);
    if Assigned(PyTypingOr) then
      Exit(PyTypingOr(L, R));
    { without the Typing unit, a union of typing forms is Union[...] }
    if (L.Kind = okTyping) or (R.Kind = okTyping) then
      Exit(Subscript(PyGetAttr(PyModule('typing'), 'Union'),
        TPyObjArray.Create(L, R)));
    { two classes: int | str }
    Parts := nil;
    AddStr(Parts, TypeRepr(L));
    AddStr(Parts, TypeRepr(R));
    Result := NewObj(okUnion);
    Result.ModuleName := 'types';
    Result.Text := JoinStr(Parts, ' | ');
    Exit;
  end;
  if (T = 'Tuple') or (T = 'List') then
  begin
    { a list of plain values is one value }
    try
      Exit(PyData(AstLiteralEvalNode(Node)));
    except
      on Exception do ;
    { it holds names or calls: evaluate each item }
    end;
    Result := PyTupleOf(EvalList(AstGetField(Node, 'elts'), Scope));
    { a list of objects is a tuple of the model that is a list }
    Result.IsList := T = 'List';
    Exit;
  end;
  { everything else must be a literal }
  try
    V := AstLiteralEvalNode(Node);
  except
    on E: Exception do
    begin
      { a dict display of str keys and objects }
      if T = 'Dict' then
        Exit(EvalDictDisplay(Node, Scope));
      raise EPyObjectsError.CreateFmt('the model cannot evaluate %s',
        [AstUnparse(Node)]);
    end;
  end;
  Result := PyData(V);
end;

{ the Ast of a string annotation, evaluated }
function EvalString(const S: string; const Scope: TScope): TPyObj;
var
  Tree: TJsonValue;
{ the tree of an expression has one node, in body }
begin
  Tree := AstParse(S, 'eval');
  Result := EvalNode(AstGetField(Tree, 'body'), Scope);
end;

{ yield in a function body, not in a nested scope }
function HasYield(const Node: TJsonValue; Top: Boolean): Boolean;
var
  T: string;
  Names: TStringArray;
  Vals: TAstNodeArray;
  I, J: Integer;
begin
  T := AstNodeType(Node);
  { found one }
  if (T = 'Yield') or (T = 'YieldFrom') then
    Exit(True);
  { a function or class inside has its own yields }
  if (not Top) and ((T = 'FunctionDef') or (T = 'AsyncFunctionDef') or
    (T = 'Lambda') or (T = 'ClassDef')) then
    Exit(False);
  AstIterFields(Node, Names, Vals);
  for I := 0 to High(Vals) do
  begin
    { decorators, defaults and annotations run outside the function }
    if Top and ((Names[I] = 'decorator_list') or (Names[I] = 'args') or
      (Names[I] = 'returns')) then
      Continue;
    { a field is a list of nodes, a single node or a plain value }
    if Vals[I].Kind = jkArray then
    begin
      for J := 0 to High(Vals[I].Items) do
        if AstIsNode(Vals[I].Items[J]) and HasYield(Vals[I].Items[J], False)
        then
          Exit(True);
    end
    else if AstIsNode(Vals[I]) and HasYield(Vals[I], False) then
      Exit(True);
  end;
  Result := False;
end;

{ the docstring of a body, nil when there is none }
function DocstringOf(const Body: TJsonValue): TPyObj;
var
  First, V: TJsonValue;
begin
  Result := nil;
  { a lambda's body is no list }
  if (Body.Kind <> jkArray) or (Length(Body.Items) = 0) then
    Exit;
  First := Body.Items[0];
  if AstNodeType(First) <> 'Expr' then
    Exit;
  { a str literal standing alone as the first statement }
  V := AstGetField(First, 'value');
  if (AstNodeType(V) = 'Constant') and
    (AstGetField(V, 'value').Kind = jkString) and
    { bytes and the like do not count; a u'' string does }
    ((JGet(V, '_ckind').StringValue = '') or
    (JGet(V, '_ckind').StringValue = 'u')) then
    Result := PyStr(AstGetField(V, 'value').StringValue);
end;

{ the name of a parameter node }
function ArgName(const A: TJsonValue): string;
begin
  Result := AstGetField(A, 'arg').StringValue;
end;

{ an annotation is evaluated like any other expression, but after
  "from __future__ import annotations" it stays a text }
function EvalAnnotation(const A: TJsonValue; const Scope: TScope): TPyObj;
var
  Items: TPyObjArray;
begin
  if (Scope.Globals <> nil) and
    (Scope.Globals.Flags and CO_FUTURE_ANNOTATIONS <> 0) then
    Exit(PyStr(Ast.AstUnparse(A)));
  { def f(*args: *Ts): the one item of *Ts }
  if Ast.AstNodeType(A) = 'Starred' then
  begin
    Items := StarItems(EvalNode(Ast.AstGetField(A, 'value'), Scope));
    if Length(Items) = 0 then
      raise EPyValueError.Create('not enough values to unpack (expected 1, ' +
        'got 0)');
    if Length(Items) > 1 then
      raise EPyValueError.Create('too many values to unpack (expected 1)');
    Exit(Items[0]);
  end;
  Result := EvalNode(A, Scope);
end;

{ the function object a def or lambda makes }
function MakeFunctionObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string; Nested: Boolean): TPyObj;
var
  T: string;
  Args, A, Decs, Body: TJsonValue;
  Code, F: TPyObj;
  Defs: TPyObjArray;
  KwDefs, Anns: TPyNamespace;
  I: Integer;
  IsAsync, IsLambda, Gen: Boolean;
  KwOnly, KwDefaultsNode: TJsonValue;
  AnnScope: TScope;

  { the name of a parameter; a private one has that of the class }
  function ParamName(const A: TJsonValue): string;
  begin
    Result := ScopeName(ArgName(A), Scope.Local);
  end;

  { note the annotation of one parameter, if it has one }
  procedure Ann(const ArgNode: TJsonValue);
  var
    AnnNode: TJsonValue;
  begin
    AnnNode := AstGetField(ArgNode, 'annotation');
    if AnnNode.Kind <> jkNull then
      NsSet(Anns, ParamName(ArgNode), EvalAnnotation(AnnNode, AnnScope));
  end;

begin
  { which of the three forms it is }
  T := AstNodeType(Node);
  IsAsync := T = 'AsyncFunctionDef';
  IsLambda := T = 'Lambda';
  F := NewObj(okFunction);
  F.Node := Node;
  { all lambdas have the same name }
  if IsLambda then
    F.Name := '<lambda>'
  else
    F.Name := AstGetField(Node, 'name').StringValue;
  F.QualName := QualPrefix + F.Name;
  F.ModuleName := Scope.Globals.Name;
  F.Globals := Scope.Globals;
  { the code object: names and places }
  Code := NewObj(okCode);
  F.CodeObj := Code;
  Code.Name := F.Name;
  Code.QualName := F.QualName;
  Code.FileName := Scope.Globals.FileName;
  Code.FirstLineno := JGet(Node, '_lineno').IntValue;
  if not IsLambda then
  begin
    Decs := AstGetField(Node, 'decorator_list');
    { CPython counts from the first decorator, not from the def }
    if Length(Decs.Items) > 0 then
      Code.FirstLineno := JGet(Decs.Items[0], '_lineno').IntValue;
  end;
  { co_varnames: positional, keyword-only, *args, **kwargs }
  Args := AstGetField(Node, 'args');
  Code.VarNames := nil;
  A := AstGetField(Args, 'posonlyargs');
  Code.PosOnlyCount := Length(A.Items);
  for I := 0 to High(A.Items) do
    AddStr(Code.VarNames, ParamName(A.Items[I]));
  A := AstGetField(Args, 'args');
  for I := 0 to High(A.Items) do
    AddStr(Code.VarNames, ParamName(A.Items[I]));
  { co_argcount includes the positional-only ones }
  Code.ArgCount := Length(Code.VarNames);
  KwOnly := AstGetField(Args, 'kwonlyargs');
  Code.KwOnlyCount := Length(KwOnly.Items);
  for I := 0 to High(KwOnly.Items) do
    AddStr(Code.VarNames, ParamName(KwOnly.Items[I]));
  { every function has these two flags }
  Code.Flags := CO_OPTIMIZED or CO_NEWLOCALS or
    (Scope.Globals.Flags and CO_FUTURE_ANNOTATIONS);
  if AstGetField(Args, 'vararg').Kind <> jkNull then
  begin
    Code.Flags := Code.Flags or CO_VARARGS;
    AddStr(Code.VarNames, ParamName(Ast.AstGetField(Args, 'vararg')));
  end;
  if AstGetField(Args, 'kwarg').Kind <> jkNull then
  begin
    Code.Flags := Code.Flags or CO_VARKEYWORDS;
    AddStr(Code.VarNames, ParamName(Ast.AstGetField(Args, 'kwarg')));
  end;
  if Nested then
    Code.Flags := Code.Flags or CO_NESTED;
  Body := AstGetField(Node, 'body');
  { a lambda's body is a single expression }
  if IsLambda then
    Gen := HasYield(Body, False)
  else
    Gen := HasYield(Node, True);
  { yield and async together decide what a call gives back }
  if IsAsync and Gen then
    Code.Flags := Code.Flags or CO_ASYNC_GENERATOR
  else if IsAsync then
    Code.Flags := Code.Flags or CO_COROUTINE
  else if Gen then
    Code.Flags := Code.Flags or CO_GENERATOR;
  { defaults, evaluated in the defining scope }
  Defs := EvalList(AstGetField(Args, 'defaults'), Scope);
  if Length(Defs) > 0 then
    F.Defaults := PyTupleOf(Defs);
  { defaults of the keyword-only parameters }
  KwDefs := Default(TPyNamespace);
  KwDefaultsNode := AstGetField(Args, 'kw_defaults');
  { null: this one has no default }
  for I := 0 to High(KwOnly.Items) do
    if KwDefaultsNode.Items[I].Kind <> jkNull then
      NsSet(KwDefs, ParamName(KwOnly.Items[I]),
        EvalNode(KwDefaultsNode.Items[I], Scope));
  if Length(KwDefs.Names) > 0 then
    F.KwDefaults := PyDictOf(KwDefs);
  { what the body can see of the scopes around it }
  F.Outer := SeenTypeParams(Scope);
  F.Closure := Scope.Local;
  { annotations, in the order of the compiler; they see the type
    parameters, which the defaults do not }
  AnnScope := TypeParamScope(Node, Scope, F.Params);
  for I := 0 to High(AnnScope.Own.Names) do
    NsSet(F.Outer, AnnScope.Own.Names[I], AnnScope.Own.Objs[I]);
  Anns := Default(TPyNamespace);
  { a lambda has no annotations and no docstring }
  if not IsLambda then
  begin
    A := AstGetField(Args, 'posonlyargs');
    for I := 0 to High(A.Items) do
      Ann(A.Items[I]);
    A := AstGetField(Args, 'args');
    for I := 0 to High(A.Items) do
      Ann(A.Items[I]);
    if AstGetField(Args, 'vararg').Kind <> jkNull then
      Ann(AstGetField(Args, 'vararg'));
    for I := 0 to High(KwOnly.Items) do
      Ann(KwOnly.Items[I]);
    if AstGetField(Args, 'kwarg').Kind <> jkNull then
      Ann(AstGetField(Args, 'kwarg'));
    { the result goes last, under the name return }
    if AstGetField(Node, 'returns').Kind <> jkNull then
      NsSet(Anns, 'return', EvalAnnotation(AstGetField(Node, 'returns'),
        AnnScope));
    F.Doc := DocstringOf(Body);
  end;
  Code.Doc := F.Doc;
  F.Annotations := PyDictOf(Anns);
  Result := F;
end;

function ApplyDecorator(Dec, F: TPyObj; const Scope: TScope): TPyObj;
  forward;

procedure ExecBody(const Body: TJsonValue; const Scope: TScope;
  Target: TPyObj; const QualPrefix: string); forward;

{ calls a module function used as a decorator: its body defines an inner
  function and returns it }
function CallUserDecorator(D, Arg: TPyObj): TPyObj;
var
  Body, S, Inner, Decs: TJsonValue;
  Params: TJsonValue;
  Frame: TPyObj;
  Scope: TScope;
  I, J: Integer;
  T, RetName: string;
  Fn, Dec: TPyObj;
  Decorated: TPyObjArray;
begin
  { only a decorator with exactly one parameter can be followed }
  Params := AstGetField(AstGetField(D.Node, 'args'), 'args');
  if Length(Params.Items) <> 1 then
    raise EPyObjectsError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
  { the local names of the call }
  Frame := NewObj(okDict);
  NsSet(Frame.Dict, ArgName(Params.Items[0]), Arg);
  Scope.Local := Frame;
  { the globals are those of the module the decorator is in }
  Scope.Globals := PyModule(D.ModuleName);
  Body := AstGetField(D.Node, 'body');
  RetName := '';
  { step through the body: a def, then a return of a name }
  for I := 0 to High(Body.Items) do
  begin
    S := Body.Items[I];
    T := AstNodeType(S);
    { skip the docstring }
    if (I = 0) and (T = 'Expr') and (DocstringOf(Body) <> nil) then
      Continue;
    if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
    begin
      Inner := S;
      { its qualified name goes through the outer function }
      Fn := MakeFunctionObj(Inner, Scope, D.QualName + '.<locals>.', True);
      Decs := AstGetField(Inner, 'decorator_list');
      { left over: always empty here }
      Decorated := nil;
      { the decorator nearest to the def is applied first }
      for J := High(Decs.Items) downto 0 do
      begin
        Dec := EvalNode(Decs.Items[J], Scope);
        Fn := ApplyDecorator(Dec, Fn, Scope);
      end;
      NsSet(Frame.Dict, Fn.Name, Fn);
      if Length(Decorated) = 0 then ;
      NsSet(Frame.Dict, AstGetField(Inner, 'name').StringValue, Fn);
    end
    else if T = 'Assign' then
      { a local name of the decorator }
      ExecBody(Json.JsonArray([S]), Scope, Frame, '')
    else if (T = 'Return') and
      (AstNodeType(AstGetField(S, 'value')) = 'Name') then
    begin
      RetName := AstGetField(AstGetField(S, 'value'), 'id').StringValue;
      Break;
    end
    else
      { any other statement would need a real interpreter }
      raise EPyObjectsError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
  end;
  { the returned name must be one the body made }
  if not NsFind(Frame.Dict, RetName, Result) then
    raise EPyObjectsError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
end;

{ functools.update_wrapper }
procedure UpdateWrapper(Wrapper, Wrapped: TPyObj);
var
  V: TPyObj;
  I: Integer;
begin
  { copy the fields directly }
  if Wrapped.Kind = okFunction then
  begin
    Wrapper.ModuleName := Wrapped.ModuleName;
    Wrapper.Name := Wrapped.Name;
    Wrapper.QualName := Wrapped.QualName;
    Wrapper.Doc := Wrapped.Doc;
    Wrapper.Annotations := Wrapped.Annotations;
    Wrapper.Params := Wrapped.Params;
    { and what was set on the function (__dict__.update) }
    for I := 0 to High(Wrapped.Dict.Names) do
      NsSet(Wrapper.Dict, Wrapped.Dict.Names[I], Wrapped.Dict.Objs[I]);
  end
  else
  { another kind of object: ask it for each attribute }
  begin
    V := PyGetAttrDef(Wrapped, '__module__', nil);
    if IsStrObj(V) then
      Wrapper.ModuleName := V.Value.StringValue;
    V := PyGetAttrDef(Wrapped, '__name__', nil);
    if IsStrObj(V) then
      Wrapper.Name := V.Value.StringValue;
    V := PyGetAttrDef(Wrapped, '__qualname__', nil);
    if IsStrObj(V) then
      Wrapper.QualName := V.Value.StringValue;
    V := PyGetAttrDef(Wrapped, '__doc__', nil);
    Wrapper.Doc := V;
    V := PyGetAttrDef(Wrapped, '__type_params__', nil);
    if V <> nil then
      Wrapper.Params := V.Items;
  end;
  { how inspect finds the original again }
  NsSet(Wrapper.Dict, '__wrapped__', Wrapped);
end;

procedure PyUpdateWrapper(Wrapper, Wrapped: TPyObj);
begin
  UpdateWrapper(Wrapper, Wrapped);
end;

{ what @Dec makes of the function or class F }
function ApplyDecorator(Dec, F: TPyObj; const Scope: TScope): TPyObj;
var
  R: TPyObj;
begin
  { the three built-in decorators put F into a descriptor }
  if IsClass(Dec) and Dec.Builtin then
  begin
    if Dec.Name = 'staticmethod' then
    begin
      R := NewObj(okStaticMethod);
      R.Func := F;
      Exit(R);
    end;
    if Dec.Name = 'classmethod' then
    begin
      R := NewObj(okClassMethod);
      R.Func := F;
      Exit(R);
    end;
    if Dec.Name = 'property' then
    begin
      R := NewObj(okProperty);
      R.Func := F;
      Exit(R);
    end;
  end;
  { this one only sets a mark }
  if (Dec.Kind = okWraps) and (Dec.Name = 'abstractmethod') then
  begin
    F.IsAbstractMethod := True;
    Exit(F);
  end;
  { abstractclassmethod, abstractstaticmethod and abstractproperty:
    callable.__isabstractmethod__ = True, then the descriptor }
  if (Dec.Kind = okWraps) and (Dec.Name = ABSTRACT_DECORATORS[0]) then
  begin
    F.IsAbstractMethod := True;
    R := NewObj(okClassMethod);
    R.Func := F;
    Exit(R);
  end;
  if (Dec.Kind = okWraps) and (Dec.Name = ABSTRACT_DECORATORS[1]) then
  begin
    F.IsAbstractMethod := True;
    R := NewObj(okStaticMethod);
    R.Func := F;
    Exit(R);
  end;
  if (Dec.Kind = okWraps) and (Dec.Name = ABSTRACT_DECORATORS[2]) then
  begin
    F.IsAbstractMethod := True;
    R := NewObj(okProperty);
    R.Func := F;
    Exit(R);
  end;
  { a decorator written in Pascal: call it }
  if PyIsNative(Dec) or (IsClass(Dec) and HasNativeInit(Dec)) then
    Exit(PyCall(Dec, TPyObjArray.Create(F), Default(TPyNamespace)));
  { functools.wraps(g): make F look like g }
  if (Dec.Kind = okWraps) and (Dec.Name = 'wraps()') then
  begin
    UpdateWrapper(F, Dec.Func);
    Exit(F);
  end;
  { one from the module's own source }
  if IsFunction(Dec) and (Dec.Node.Kind <> jkNull) then
    Exit(CallUserDecorator(Dec, F));
  { does nothing; keeps the compiler from noting an unused parameter }
  if Scope.Globals = nil then ;
  raise EPyObjectsError.CreateFmt('the model cannot apply the decorator %s',
    [PyRepr(Dec)]);
end;

{ getattr(V, '__isabstractmethod__', False), by the kind }
function IsAbstractValue(V: TPyObj): Boolean;
var
  A: TPyObj;
begin
  case V.Kind of
    { a descriptor asks the function inside it }
    okFunction: Result := V.IsAbstractMethod;
    okStaticMethod, okClassMethod, okProperty:
      Result := V.Func.IsAbstractMethod;
    { an object with its own flag, set to True }
    okInstance:
      Result := NsFind(V.Dict, '__isabstractmethod__', A) and
        (A.Kind = okData) and (A.Value.Kind = jkBool) and A.Value.BoolValue;
  else
    Result := False;
  end;
end;

{ the same for a value that can be nil or a bound method }
function PyIsAbstract(V: TPyObj): Boolean;
begin
  if V = nil then
    Exit(False);
  if V.Kind = okMethod then
    V := V.Func;
  Result := IsAbstractValue(V);
end;

{ true for ABCMeta and for metaclasses that derive from it }
function IsABCMeta(Meta: TPyObj): Boolean;
var
  Mro: TPyObjArray;
  I: Integer;
begin
  if Meta = nil then
    Exit(False);
  Mro := ComputeMro(Meta);
  for I := 0 to High(Mro) do
    if (Mro[I].ModuleName = 'abc') and (Mro[I].Name = 'ABCMeta') then
      Exit(True);
  Result := False;
end;

{ the metaclass of a class: Meta given, or the most derived of those
  of the bases; nil for type }
function WinningMeta(Meta: TPyObj; const Bases: TPyObjArray): TPyObj;
var
  I: Integer;
  B: TPyObj;
begin
  if Meta = nil then
    for I := 0 to High(Bases) do
    begin
      { the most derived metaclass }
      B := Bases[I].MetaClass;
      { take it when it derives from the best one so far }
      if (B <> nil) and ((Meta = nil) or InObjs(ComputeMro(B), Meta)) then
        Meta := B;
    end;
  { type is noted as nil everywhere }
  if Meta = TypeCls then
    Meta := nil;
  Result := Meta;
end;

{ type_new_slots: a member descriptor for each name in __slots__ }
procedure AddSlotMembers(C: TPyObj);
var
  V, It, O, Base: TPyObj;
  Items: TPyObjArray;
  Names: TStringArray;
  S: string;
begin
  if not NsFind(C.Dict, '__slots__', V) then
    Exit;
  Items := SlotItems(V);
  { objects of different sizes have no place for them }
  Base := BestBase(C);
  if (Length(Items) > 0) and TypeIsVarSized(Base) then
    raise EPyTypeError.CreateFmt('nonempty __slots__ not supported for ' +
      'subtype of ''%s''', [PyTpName(Base)]);
  Names := nil;
  for It in Items do
  begin
    if not IsStrObj(It) then
      raise EPyTypeError.CreateFmt('__slots__ items must be strings, ' +
        'not ''%s''', [PyTpName(PyTypeOf(It))]);
    if not PyIsIdentifier(It.Value.StringValue) then
      raise EPyTypeError.Create('__slots__ must be identifiers');
    if (It.Value.StringValue = '__dict__') and PyHasInstanceDict(Base) or
      (It.Value.StringValue = '__weakref__') and ClassHasWeakRef(Base) then
      raise EPyTypeError.CreateFmt('%s slot disallowed: we already got one',
        [It.Value.StringValue]);
    S := MangleName(C.Name, It.Value.StringValue);
    { these two are getset descriptors, see PyClassDict }
    if (S = '__dict__') or (S = '__weakref__') then
      Continue;
    if NsFind(C.Dict, S, O) and (S <> '__qualname__') then
      raise EPyValueError.CreateFmt('%s in __slots__ conflicts with ' +
        'class variable', [StringX.PythonReprStr(S)]);
    AddStr(Names, S);
  end;
  SortStrs(Names);
  for S in Names do
  begin
    O := NewObj(okMemberDescriptor);
    O.Name := S;
    O.QualName := C.QualName + '.' + S;
    O.ModuleName := C.ModuleName;
    O.Cls := C;
    NsSet(C.Dict, S, O);
  end;
end;

{ what type_new and ABCMeta.__new__ do once the namespace is made }
procedure FinishClass(C: TPyObj);
var
  V: TPyObj;
  I, J: Integer;
begin
  AddSlotMembers(C);
  { type_new: a class that defines __eq__ and not __hash__ is unhashable }
  if NsFind(C.Dict, '__eq__', V) and not NsFind(C.Dict, '__hash__', V) then
    NsSet(C.Dict, '__hash__', PyNone);
  { ABCMeta.__new__: the abstract methods }
  if IsABCMeta(C.MetaClass) then
  begin
    C.HasAbstractMethods := True;
    C.AbstractMethods := nil;
    { the class's own first }
    for I := 0 to High(C.Dict.Names) do
      if IsAbstractValue(C.Dict.Objs[I]) then
        AddStr(C.AbstractMethods, C.Dict.Names[I]);
    { then those of the bases that it does not replace }
    for I := 0 to High(C.Bases) do
      if C.Bases[I].HasAbstractMethods then
        for J := 0 to High(C.Bases[I].AbstractMethods) do
          if MroLookup(C, C.Bases[I].AbstractMethods[J], V) and
            IsAbstractValue(V) and not
            InStrs(C.AbstractMethods, C.Bases[I].AbstractMethods[J]) then
            AddStr(C.AbstractMethods, C.Bases[I].AbstractMethods[J]);
  end;
end;

function PyNewClass(const Name: string; const Bases: TPyObjArray;
  const Dict: TPyNamespace; const ModuleName: string;
  Meta: TPyObj): TPyObj;
var
  V: TPyObj;
begin
  PyBuiltins;
  Result := NewObj(okClass);
  { until the namespace says otherwise }
  Result.Name := Name;
  Result.QualName := Name;
  Result.ModuleName := ModuleName;
  Result.Bases := Bases;
  { every class derives from object }
  if Length(Bases) = 0 then
    Result.Bases := TPyObjArray.Create(ObjectCls);
  Result.MetaClass := WinningMeta(Meta, Result.Bases);
  Result.Dict.Names := Copy(Dict.Names);
  Result.Dict.Objs := Copy(Dict.Objs);
  { type_new takes __qualname__ and __doc__ out of the namespace }
  if NsFind(Result.Dict, '__qualname__', V) then
  begin
    Result.QualName := V.Value.StringValue;
    NsDelete(Result.Dict, '__qualname__');
  end;
  { __module__ is kept as a field, not in the namespace }
  if NsFind(Result.Dict, '__module__', V) then
    Result.ModuleName := V.Value.StringValue;
  NsDelete(Result.Dict, '__module__');
  if NsFind(Result.Dict, '__doc__', V) then
    Result.Doc := V;
  { these raise when the bases do not fit together }
  CheckBases(Result);
  ComputeMro(Result);
  FinishClass(Result);
end;

{ type.__new__ calls super(C).__init_subclass__(): one written in
  Pascal is called }
procedure InitSubclass(C: TPyObj);
var
  Mro: TPyObjArray;
  I: Integer;
  V: TPyObj;
begin
  { from the first base on: the class's own one is not for itself }
  Mro := ComputeMro(C);
  for I := 1 to High(Mro) do
    if NsFind(Mro[I].Dict, '__init_subclass__', V) then
    begin
      if (V.Kind = okClassMethod) and PyIsNative(V.Func) or
        (V.Kind = okClassMethodDescriptor) and Assigned(V.Native) then
        PyCall(DescriptorGet(V, nil, C), nil, Default(TPyNamespace));
      { only the first one found counts }
      Exit;
    end;
end;

{ run a class statement }
function MakeClassObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string): TPyObj;
var
  C, Meta, V, MetaNew: TPyObj;
  Bases, OrigBases, NewBases, Vars: TPyObjArray;
  Resolved: Boolean;
  Kws: TJsonValue;
  I: Integer;
  Inner, Heading: TScope;
  Decs: TJsonValue;
  ClassKw, NS: TPyNamespace;
begin
  C := NewObj(okClass);
  C.Name := AstGetField(Node, 'name').StringValue;
  C.QualName := QualPrefix + C.Name;
  C.ModuleName := Scope.Globals.Name;
  { the bases are evaluated before anything else; they see the type
    parameters, and class C[T] has the base Generic[T] after its own }
  Heading := TypeParamScope(Node, Scope, Vars);
  Bases := EvalList(Ast.AstGetField(Node, 'bases'), Heading);
  if Length(Vars) > 0 then
    AddObj(Bases, PyTypingGenericBase(Vars));
  { types.resolve_bases: __mro_entries__ of the bases that are not
    classes, and __orig_bases__ }
  OrigBases := Bases;
  Resolved := False;
  if Assigned(PyMroEntries) then
  begin
    NewBases := nil;
    for I := 0 to High(Bases) do
      { a class stays; others, such as Generic[T], say what to use }
      if IsClass(Bases[I]) then
        AddObj(NewBases, Bases[I])
      else
      begin
        Resolved := True;
        for V in PyMroEntries(Bases[I], Bases) do
          AddObj(NewBases, V);
      end;
    Bases := NewBases;
  end;
  if Length(Bases) = 0 then
    Bases := TPyObjArray.Create(ObjectCls);
  C.Bases := Bases;
  Meta := nil;
  ClassKw := Default(TPyNamespace);
  Kws := AstGetField(Node, 'keywords');
  { metaclass= is taken out, the rest goes to the metaclass }
  for I := 0 to High(Kws.Items) do
    if AstGetField(Kws.Items[I], 'arg').StringValue = 'metaclass' then
      Meta := EvalNode(Ast.AstGetField(Kws.Items[I], 'value'), Heading)
    else
      NsSet(ClassKw, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(Ast.AstGetField(Kws.Items[I], 'value'), Heading));
  C.MetaClass := WinningMeta(Meta, Bases);
  C.Doc := DocstringOf(AstGetField(Node, 'body'));
  { only to raise an error for bad bases before the body runs }
  CheckBases(C);
  ComputeMro(C);
  { the body runs with the class as its local names }
  Inner.Local := C;
  Inner.Globals := Scope.Globals;
  Inner.Own := Default(TPyNamespace);
  Inner.Outer := SeenTypeParams(Heading);
  { names the body can use }
  NsSet(C.Dict, '__module__', PyStr(C.ModuleName));
  NsSet(C.Dict, '__qualname__', PyStr(C.QualName));
  if Length(Vars) > 0 then
    NsSet(C.Dict, '__type_params__', PyTupleOf(Vars));
  { only when __mro_entries__ changed something }
  if Resolved then
    NsSet(C.Dict, '__orig_bases__', PyTupleOf(OrigBases));
  ExecBody(AstGetField(Node, 'body'), Inner, C, C.QualName + '.');
  { a metaclass whose __new__ is written in Pascal makes the class:
    Meta.__new__(Meta, name, bases, namespace, **kwds) }
  if (C.MetaClass <> nil) and MroLookup(C.MetaClass, '__new__', MetaNew) and
    (MetaNew.Kind = okStaticMethod) and PyIsNative(MetaNew.Func) then
  begin
    { hand the namespace over, with the docstring in it }
    NS := C.Dict;
    if (C.Doc <> nil) and not NsFind(NS, '__doc__', V) then
      NsSet(NS, '__doc__', C.Doc);
    { V is now the class made here, C the one that counts }
    V := C;
    C := PyCall(MetaNew.Func, TPyObjArray.Create(C.MetaClass,
      PyStr(C.Name), PyTupleOf(Bases), PyDictOf(NS)), ClassKw);
    { the class the body ran in is no subclass of anything, and the
      __class__ of its methods is the new one }
    V.Bases := nil;
    for I := 0 to High(NS.Objs) do
    begin
      MetaNew := NS.Objs[I];
      if (MetaNew.Kind in [okProperty, okStaticMethod, okClassMethod]) and
        (MetaNew.Func <> nil) then
        MetaNew := MetaNew.Func;
      if (MetaNew.Kind = okFunction) and (MetaNew.Closure = V) then
        MetaNew.Closure := C;
    end;
  end
  else
  { the usual way: type or ABCMeta }
  begin
    NsDelete(C.Dict, '__module__');
    NsDelete(C.Dict, '__qualname__');
    FinishClass(C);
    InitSubclass(C);
  end;
  { class decorators: only those written in Pascal can be called }
  Decs := AstGetField(Node, 'decorator_list');
  { the lowest decorator first }
  for I := High(Decs.Items) downto 0 do
  begin
    V := EvalNode(Decs.Items[I], Scope);
    if not PyIsNative(V) then
      raise EPyObjectsError.Create('the model cannot apply class decorators');
    C := PyCall(V, TPyObjArray.Create(C), Default(TPyNamespace));
  end;
  Result := C;
end;

{ run an import or from ... import statement }
procedure ImportNames(const S: TJsonValue; Target: TPyObj);
var
  T, ModName, AsName, Name: string;
  Names: TJsonValue;
  I, P: Integer;
  M, V: TPyObj;
begin
  T := AstNodeType(S);
  Names := AstGetField(S, 'names');
  { import a, b as c }
  if T = 'Import' then
  begin
    for I := 0 to High(Names.Items) do
    begin
      ModName := AstGetField(Names.Items[I], 'name').StringValue;
      AsName := AstGetField(Names.Items[I], 'asname').StringValue;
      { nil when the model does not know it }
      M := PyModule(ModName);
      if M = nil then
        raise EPyObjectsError.CreateFmt('the model has no module %s',
          [ModName]);
      if AsName = '' then
      begin
        AsName := ModName;
        { import a.b makes the name a, when the model has that module }
        P := Pos('.', ModName);
        if P > 0 then
        begin
          V := PyModule(Copy(ModName, 1, P - 1));
          if V <> nil then
          begin
            AsName := V.Name;
            M := V;
          end;
        end;
      end;
      NsSet(Target.Dict, AsName, M);
    end;
    Exit;
  end;
  { from M import a, b as c }
  ModName := AstGetField(S, 'module').StringValue;
  { a statement for the compiler too }
  if (ModName = '__future__') and (Target.Kind = okModule) then
    for I := 0 to High(Names.Items) do
      if Ast.AstGetField(Names.Items[I], 'name').StringValue =
        'annotations' then
        Target.Flags := Target.Flags or CO_FUTURE_ANNOTATIONS;
  M := PyModule(ModName);
  if M = nil then
    raise EPyObjectsError.CreateFmt('the model has no module %s', [ModName]);
  for I := 0 to High(Names.Items) do
  begin
    Name := AstGetField(Names.Items[I], 'name').StringValue;
    AsName := AstGetField(Names.Items[I], 'asname').StringValue;
    if AsName = '' then
      AsName := Name;
    { raises when the module has no such name }
    V := PyGetAttr(M, Name);
    NsSet(Target.Dict, AsName, V);
  end;
end;

{ Obj.Name = V, for a function, a class, an instance or a module }
procedure SetAttribute(Obj: TPyObj; const Name: string; V: TPyObj);
begin
  if (Obj.Kind = okInstance) and not PyHasInstanceDict(Obj.Cls) or
    not (Obj.Kind in [okFunction, okClass, okInstance, okModule]) or
    (Obj.Kind = okClass) and IsStaticClass(Obj) then
    raise EPyObjectsError.CreateFmt('the model does not set %s of %s',
      [Name, PyRepr(Obj)]);
  { what the model keeps in fields }
  if (Obj.Kind in [okFunction, okClass]) and IsStrObj(V) then
    case Name of
      '__name__': begin Obj.Name := V.Value.StringValue; Exit; end;
      '__qualname__': begin Obj.QualName := V.Value.StringValue; Exit; end;
      '__module__': begin Obj.ModuleName := V.Value.StringValue; Exit; end;
    end;
  if Name = '__doc__' then
  begin
    if Obj.Kind = okClass then
      PySetClassDoc(Obj, V)
    else
      Obj.Doc := V;
    Exit;
  end;
  if Obj.Kind = okFunction then
    case Name of
      '__defaults__': begin Obj.Defaults := V; Exit; end;
      '__kwdefaults__': begin Obj.KwDefaults := V; Exit; end;
      '__annotations__': begin Obj.Annotations := V; Exit; end;
      '__type_params__': begin Obj.Params := V.Items; Exit; end;
    end;
  NsSet(Obj.Dict, Name, V);
end;

{ a Call node whose function is one written in Pascal }
function IsNativeCall(const Node: TJsonValue; const Scope: TScope): Boolean;
var
  F: TPyObj;
begin
  if AstNodeType(Node) <> 'Call' then
    Exit(False);
  { finding the function must not raise: then it is just no call }
  try
    F := EvalNode(AstGetField(Node, 'func'), Scope);
  except
    on Exception do
      Exit(False);
  end;
  Result := PyIsNative(F);
end;

procedure ExecBody(const Body: TJsonValue; const Scope: TScope;
  Target: TPyObj; const QualPrefix: string);
var
  I, J: Integer;
  S, Targets, Decs, Test: TJsonValue;
  T: string;
  F, Dec, V, AnnDict: TPyObj;
  TestVal: TJsonValue;
  Truth: Boolean;

  procedure Store(const Name: string; O: TPyObj);
  begin
    NsSet(Target.Dict, ScopeName(Name, Target), O);
  end;

begin
  { statement by statement; each kind has its branch }
  for I := 0 to High(Body.Items) do
  begin
    S := Body.Items[I];
    T := AstNodeType(S);
    if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
    begin
      { make the function, then wrap it in its decorators }
      F := MakeFunctionObj(S, Scope, QualPrefix, False);
      Decs := AstGetField(S, 'decorator_list');
      for J := High(Decs.Items) downto 0 do
      begin
        Dec := EvalNode(Decs.Items[J], Scope);
        F := ApplyDecorator(Dec, F, Scope);
      end;
      Store(Ast.AstGetField(S, 'name').StringValue, F);
    end
    else if T = 'ClassDef' then
      Store(Ast.AstGetField(S, 'name').StringValue,
        MakeClassObj(S, Scope, QualPrefix))
    else if T = 'Assign' then
    begin
      { a = b = value: evaluated once, given to every name }
      V := EvalNode(AstGetField(S, 'value'), Scope);
      Targets := AstGetField(S, 'targets');
      for J := 0 to High(Targets.Items) do
        if AstNodeType(Targets.Items[J]) = 'Name' then
          Store(Ast.AstGetField(Targets.Items[J], 'id').StringValue, V)
        else if Ast.AstNodeType(Targets.Items[J]) = 'Attribute' then
          SetAttribute(EvalNode(Ast.AstGetField(Targets.Items[J], 'value'),
            Scope), Ast.AstGetField(Targets.Items[J], 'attr').StringValue, V)
        else
          raise EPyObjectsError.Create('the model assigns to names only');
    end
    else if T = 'AnnAssign' then
    begin
      if AstNodeType(AstGetField(S, 'target')) <> 'Name' then
        raise EPyObjectsError.Create('the model annotates names only');
      { __annotations__ is made when first needed }
      if not NsFind(Target.Dict, '__annotations__', AnnDict) then
      begin
        AnnDict := NewObj(okDict);
        NsSet(Target.Dict, '__annotations__', AnnDict);
      end;
      NsSet(AnnDict.Dict, ScopeName(Ast.AstGetField(
        Ast.AstGetField(S, 'target'), 'id').StringValue, Target),
        EvalAnnotation(Ast.AstGetField(S, 'annotation'), Scope));
      { x: int without a value makes no name }
      if AstGetField(S, 'value').Kind <> jkNull then
        Store(Ast.AstGetField(Ast.AstGetField(S, 'target'), 'id')
          .StringValue, EvalNode(AstGetField(S, 'value'), Scope));
    end
    else if (T = 'Import') or (T = 'ImportFrom') then
      ImportNames(S, Target)
    else if (T = 'TypeAlias') and Assigned(PyTypingTypeAlias) then
      { type X = ...: the value is evaluated when it is asked for }
      NsSet(Target.Dict, Ast.AstGetField(Ast.AstGetField(S, 'name'), 'id')
        .StringValue, PyTypingTypeAlias(S, Scope.Globals, Scope.Local,
        SeenTypeParams(Scope)))
    else if T = 'If' then
    begin
      { only a constant can be tested }
      Test := AstGetField(S, 'test');
      try
        TestVal := AstLiteralEvalNode(Test);
      except
        on Exception do
          raise EPyObjectsError.Create('the model needs a constant if test');
      end;
      { Python's truth of a plain value }
      case TestVal.Kind of
        jkNull: Truth := False;
        jkBool: Truth := TestVal.BoolValue;
        jkNumber: Truth := TestVal.NumberValue <> 0;
        jkString: Truth := TestVal.StringValue <> '';
        jkArray: Truth := Length(TestVal.Items) > 0;
      else
        { an object with a mark, such as a complex number }
        Truth := True;
      end;
      { run one of the two branches in the same place }
      if Truth then
        ExecBody(AstGetField(S, 'body'), Scope, Target, QualPrefix)
      else
        ExecBody(AstGetField(S, 'orelse'), Scope, Target, QualPrefix);
    end
    else if (T = 'Expr') and IsNativeCall(AstGetField(S, 'value'), Scope)
    then
      { a call of a function written in Pascal, such as ABC.register(C) }
      EvalNode(AstGetField(S, 'value'), Scope)
    else if (T = 'Expr') or (T = 'Pass') then
    begin
      { a docstring or another expression statement: not run }
    end
    else
      raise EPyObjectsError.CreateFmt('the model does not run %s statements',
        [T]);
  end;
end;

{ 'a', 'b', and 'c': the names in an error message }
function ArgNameList(const Names: array of string; First, Last: Integer):
  string;
var
  I: Integer;
begin
  Result := '';
  for I := First to Last do
  begin
    { two names have only "and" between them }
    if I > First then
      if Last - First = 1 then
        Result := Result + ' and '
      else if I = Last then
        Result := Result + ', and '
      else
        Result := Result + ', ';
    Result := Result + '''' + Names[I] + '''';
  end;
end;

{ check a call of a function written in Pascal }
procedure PyCheckArgs(const Fn: string; const Args: TPyObjArray;
  const Kwargs: TPyNamespace; const Names: array of string;
  Required: Integer; VarArgs: Boolean);
var
  N, Missing: Integer;
  S: string;
begin
  { these functions take no keywords }
  if Length(Kwargs.Names) > 0 then
    raise TypeErr(Format('%s() got an unexpected keyword argument ''%s''',
      [Fn, Kwargs.Names[0]]));
  { too few: name those that are missing }
  N := Length(Args);
  if N < Required then
  begin
    Missing := Required - N;
    S := 'arguments';
    if Missing = 1 then
      S := 'argument';
    raise TypeErr(Format('%s() missing %d required positional %s: %s',
      [Fn, Missing, S, ArgNameList(Names, N, Required - 1)]));
  end;
  { too many: the words depend on how many are optional }
  if not VarArgs and (N > Length(Names)) then
  begin
    if Required < Length(Names) then
      S := Format('from %d to %d positional arguments', [Required,
        Length(Names)])
    else if Required = 1 then
      S := '1 positional argument'
    else
      S := Format('%d positional arguments', [Required]);
    raise TypeErr(Format('%s() takes %s but %d were given', [Fn, S, N]));
  end;
end;

{ a native function: the def is only read, never run }
function PyMakeNative(const DefSource: string; Globals: TPyObj;
  const QualPrefix: string; Func: TPyNativeFunc): TPyObj;
var
  Scope: TScope;
  Tree: TJsonValue;
begin
  Scope.Local := nil;
  Scope.Globals := Globals;
  Tree := AstParse(DefSource);
  { the first statement of the text is the def }
  Result := MakeFunctionObj(AstGetField(Tree, 'body').Items[0], Scope,
    QualPrefix, False);
  Result.Native := Func;
end;

{ put a registered function into its module or class }
procedure MakeNative(const Row: TNativeRow);
var
  Parts: TStringArray;
  Owner, Globals, F: TPyObj;
  I: Integer;
  Prefix: string;
begin
  { the first part is a module, the rest leads to the class }
  Parts := Row.Owner.Split(['.']);
  Owner := PyModule(Parts[0]);
  if Owner = nil then
    raise EPyObjectsError.CreateFmt('no modelled module %s', [Parts[0]]);
  Globals := Owner;
  Prefix := '';
  for I := 1 to High(Parts) do
  begin
    Owner := PyGetAttr(Owner, Parts[I]);
    Prefix := Prefix + Parts[I] + '.';
  end;
  F := PyMakeNative(Row.DefSource, Globals, Prefix, Row.Func);
  NsSet(Owner.Dict, F.Name, F);
end;

procedure MakeNatives;
var
  I: Integer;
begin
  for I := 0 to High(NativeRows) do
    MakeNative(NativeRows[I]);
end;

{ exec of a def }
function PyExecDef(const Source: string; Globals, Locals: TPyObj;
  const QualPrefix: string): TPyObj;
var
  Scope: TScope;
  Tree: TJsonValue;
begin
  PyBuiltins;
  Scope.Local := Locals;
  Scope.Globals := Globals;
  Tree := AstParse(Source);
  Result := MakeFunctionObj(AstGetField(Tree, 'body').Items[0], Scope,
    QualPrefix, False);
end;

procedure PyExecIn(const Source: string; M: TPyObj);
var
  Scope: TScope;
begin
  PyBuiltins;
  Scope.Local := nil;
  Scope.Globals := M;
  ExecBody(Ast.AstGetField(Ast.AstParse(Source), 'body'), Scope, M, '');
end;

function PyCurrentModule: TPyObj;
begin
  Result := CurrentModule;
end;

function PyLoadModule(const Name, FileName, Source: string): TPyObj;
var
  M, Outer: TPyObj;
  Tree: TJsonValue;
  Scope: TScope;
begin
  { the modelled modules must exist for the imports }
  PyBuiltins;
  M := NewObj(okModule);
  M.Name := Name;
  M.FileName := FileName;
  { inspect.getsource reads the lines }
  M.Lines := SourceLinesOf(Source);
  Tree := AstParse(Source);
  M.Doc := DocstringOf(AstGetField(Tree, 'body'));
  { entered before the body runs, so that it can import itself }
  NsSet(Modules, Name, M);
  Scope.Local := nil;
  Scope.Globals := M;
  { an import inside can load another module: remember this one }
  Outer := CurrentModule;
  CurrentModule := M;
  try
    ExecBody(AstGetField(Tree, 'body'), Scope, M, '');
  finally
    CurrentModule := Outer;
  end;
  Result := M;
end;

{ evaluate a text in a module }
function PyEval(const Source: string; Module: TPyObj): TPyObj;
var
  Scope: TScope;
  Outer: TPyObj;
begin
  PyBuiltins;
  Scope.Local := nil;
  Scope.Globals := Module;
  { the code runs in Module: it is the caller's module of what it calls }
  Outer := CurrentModule;
  if (Module <> nil) and (Module.Kind = okModule) then
    CurrentModule := Module;
  try
    Result := EvalString(Source, Scope);
  finally
    CurrentModule := Outer;
  end;
end;

function PySubclasses(Cls: TPyObj): TPyObjArray;
var
  I: Integer;
  O: TPyObj;
begin
  Result := nil;
  { nothing was ever made }
  if AllObjs = nil then
    Exit;
  { AllObjs is in the order of making }
  for I := 0 to AllObjs.Count - 1 do
  begin
    O := TPyObj(AllObjs[I]);
    if (O.Kind = okClass) and InObjs(O.Bases, Cls) then
      AddObj(Result, O);
  end;
end;

{ true when a call ends in a Pascal function }
function PyIsNative(F: TPyObj): Boolean;
begin
  { look inside a method or partial }
  if F.Kind in [okMethod, okPartial] then
    Exit(PyIsNative(F.Func));
  Result := (F.Kind in [okFunction, okBuiltin, okMethodDescriptor,
    okWrapperDescriptor, okMethodWrapper]) and Assigned(F.Native);
end;

function PyCall(F: TPyObj; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Kw: TPyNamespace;
  I: Integer;
  Init: TPyObj;
begin
  if (F.Kind in [okFunction, okBuiltin, okMethodDescriptor,
    okWrapperDescriptor, okMethodWrapper]) and Assigned(F.Native) then
  begin
    { a function made inside another one: what it keeps goes first }
    if (F.Kind = okFunction) and (F.SelfObj <> nil) then
      Exit(F.Native(Concat(TPyObjArray.Create(F.SelfObj), Args), Kwargs));
    { a bound method of a built-in class: its self first }
    if (F.Kind in [okBuiltin, okMethodWrapper]) and (F.Cls <> nil) then
      { a descriptor bound to an object has a class, a function has not }
      Exit(F.Native(Concat(TPyObjArray.Create(F.SelfObj), Args), Kwargs));
    Exit(F.Native(Args, Kwargs));
  end;
  { a bound method: self goes before the arguments }
  if (F.Kind = okMethod) and (PyIsNative(F.Func) or
    IsClass(F.Func) and Assigned(F.Func.Native)) then
    Exit(PyCall(F.Func, Concat(TPyObjArray.Create(F.SelfObj), Args),
      Kwargs));
  { functools.partial of one: its arguments first, its keywords updated }
  if (F.Kind = okPartial) and PyIsNative(F.Func) then
  begin
    Kw.Names := Copy(F.Keywords.Names);
    Kw.Objs := Copy(F.Keywords.Objs);
    for I := 0 to High(Kwargs.Names) do
      { keywords of the call win over those kept }
      NsSet(Kw, Kwargs.Names[I], Kwargs.Objs[I]);
    Exit(PyCall(F.Func, Concat(F.Items, Args), Kw));
  end;
  { calling a class makes an instance }
  if IsClass(F) then
  begin
    if HasNoNew(F) then
      raise TypeErr(Format('cannot create ''%s'' instances',
        [PyTpName(F)]));
    if Assigned(F.Native) then
      Exit(F.Native(Args, Kwargs));
    { type.__call__ }
    if HasNativeInit(F) and MroLookup(F, '__init__', Init) then
    { make the object, then run __init__ on it }
    begin
      Result := PyNewInstance(F);
      PyCall(Init, Concat(TPyObjArray.Create(Result), Args), Kwargs);
      Exit;
    end;
    if HasObjectNew(F) then
    begin
      if (Length(Args) > 0) or (Length(Kwargs.Names) > 0) then
        raise TypeErr(F.Name + '() takes no arguments');
      Exit(PyNewInstance(F));
    end;
  end;
  { only Pascal functions can be called }
  raise EPyObjectsError.CreateFmt('the model cannot call %s', [PyRepr(F)]);
end;

{ these three make the built-ins first, if need be }
function PyModules: TPyNamespace;
begin
  PyBuiltins;
  Result := Modules;
end;

function PyObjectClass: TPyObj;
begin
  PyBuiltins;
  Result := ObjectCls;
end;

function PyTypeClass: TPyObj;
begin
  PyBuiltins;
  Result := TypeCls;
end;

function PyEvalIn(const Source: string; Globals, Local: TPyObj): TPyObj;
var
  Scope: TScope;
begin
  PyBuiltins;
  Scope.Local := Local;
  Scope.Globals := Globals;
  Result := EvalString(Source, Scope);
end;

{ evaluate an expression that has been parsed before }
function PyEvalNodeIn(const Node: TJsonValue; Globals, Local: TPyObj): TPyObj;
var
  Scope: TScope;
begin
  PyBuiltins;
  Scope.Local := Local;
  Scope.Globals := Globals;
  Result := EvalNode(Node, Scope);
end;

{ free what is left when the program ends }
finalization
  PyObjectsReset;
end.
