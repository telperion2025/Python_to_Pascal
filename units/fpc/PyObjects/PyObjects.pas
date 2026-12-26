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
    and locals (a class, an okDict or nil) }
  TPyTypingTypeAlias = function(const Node: TJsonValue;
    Globals, Local: TPyObj): TPyObj;
var
  PyTypingSubscript: TPyTypingSubscript = nil;
  PyTypingOr: TPyTypingOr = nil;
  PyTypingIter: TPyTypingIter = nil;
  PyMroEntries: TPyMroEntries = nil;
  PyTypingTypeAlias: TPyTypingTypeAlias = nil;

{ the module whose source PyLoadModule is running, or nil }
function PyCurrentModule: TPyObj;
{ the function the def of Source makes, as exec(Source, Globals, Locals)
  would, with QualPrefix before its name; Locals is an okDict or nil }
function PyExecDef(const Source: string; Globals, Locals: TPyObj;
  const QualPrefix: string): TPyObj;
{ type(Name, Bases, Dict) with the metaclass Meta (nil: that of the
  bases), in the module ModuleName: the MRO, __hash__ = None for a class
  that defines __eq__ only, and abc's abstract methods }
function PyNewClass(const Name: string; const Bases: TPyObjArray;
  const Dict: TPyNamespace; const ModuleName: string;
  Meta: TPyObj): TPyObj;
{ the class attribute Name along the MRO of Cls, unbound }
function MroLookup(Cls: TPyObj; const Name: string; out O: TPyObj): Boolean;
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
function InStrs(const A: TStringArray; const S: string): Boolean;
function InObjs(const A: TPyObjArray; O: TPyObj): Boolean;

implementation

uses
  Re, Tokenize;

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
function PyTpName(Cls: TPyObj): string;
begin
  { a built-in class of another module: its tp_name has the module }
  if Cls.Builtin and (Cls.ModuleName <> 'builtins') then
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
    end;
  end;
  { keep the two classes that are used all the time }
  NsFind(BuiltinsMod.Dict, 'object', ObjectCls);
  NsFind(BuiltinsMod.Dict, 'type', TypeCls);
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
    else if Row.Kind <> 'function' then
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
  I: Integer;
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
        raise EPyAttributeError.Create('the model does not call properties');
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

{ the error for a missing attribute, in the words of CPython }
function AttrError(Obj: TPyObj; const Name: string): EPyAttributeError;
begin
  { a class and a module are named, other objects give their type }
  if Obj.Kind = okClass then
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
          R := Obj.Doc;
          if R = nil then
            R := PyNone;
        end
        else if Name = '__dict__' then
        begin
          { a view of the namespace; the arrays are copied when changed }
          R := NewObj(okMappingProxy);
          R.Dict := Obj.Dict;
        end
        else if Name = '__text_signature__' then
        begin
          { an empty text stands for None }
          if Obj.TextSig = '' then
            R := PyNone
          else
            R := PyStr(Obj.TextSig);
        end
        else if Name = '__mro__' then
          R := PyTupleOf(ComputeMro(Obj))
        else if Name = '__bases__' then
          R := PyTupleOf(Obj.Bases)
        { the class and its bases, then the metaclass }
        else if MroLookup(Obj, Name, V) then
          R := DescriptorGet(V, nil, Obj)
        else if MroLookup(PyTypeOf(Obj), Name, V) then
          R := DescriptorGet(V, Obj, PyTypeOf(Obj));
        if R <> nil then
          Exit;
      end;
    okInstance, okData, okTuple, okDict, okPartial:
      begin
        { an attribute of an instance }
        C := PyTypeOf(Obj);
        { partial.func, which is not in any table }
        if (Obj.Kind = okPartial) and (Name = 'func') then
        begin
          R := Obj.Func;
          Exit;
        end;
        { its own __dict__ goes before the class }
        if (Obj.Kind = okInstance) and NsFind(Obj.Dict, Name, R) then
          Exit;
        if (Obj.Kind = okInstance) and (Name = '__dict__') then
        begin
          R := PyDictOf(Obj.Dict);
          Exit;
        end;
        { these two are asked of the class }
        if (Name = '__doc__') or (Name = '__module__') then
          Exit(TryGetAttr(C, Name, R));
        { found in the class: bind it to the object }
        if MroLookup(C, Name, V) then
        begin
          R := DescriptorGet(V, Obj, C);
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
          (Obj.TypingForm <> 'special') then
          R := PyTupleOf(Obj.Params)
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
  end;

function EvalNode(const Node: TJsonValue; const Scope: TScope): TPyObj;
  forward;

{ local, global, built-in: the order Python uses }
function LookupName(const Name: string; const Scope: TScope): TPyObj;
begin
  if (Scope.Local <> nil) and NsFind(Scope.Local.Dict, Name, Result) then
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
      AstGetField(Node, 'attr').StringValue));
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
      (R.Kind = okClassMethod) and PyIsNative(R.Func) then
      Exit(PyCall(NewMethod(R.Func, L), TPyObjArray.Create(Sl),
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

{ an annotation is evaluated like any other expression }
function EvalAnnotation(const A: TJsonValue; const Scope: TScope): TPyObj;
var
  Items: TPyObjArray;
begin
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

  { note the annotation of one parameter, if it has one }
  procedure Ann(const ArgNode: TJsonValue);
  var
    AnnNode: TJsonValue;
  begin
    AnnNode := AstGetField(ArgNode, 'annotation');
    if AnnNode.Kind <> jkNull then
      NsSet(Anns, ArgName(ArgNode), EvalAnnotation(AnnNode, Scope));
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
    AddStr(Code.VarNames, ArgName(A.Items[I]));
  A := AstGetField(Args, 'args');
  for I := 0 to High(A.Items) do
    AddStr(Code.VarNames, ArgName(A.Items[I]));
  { co_argcount includes the positional-only ones }
  Code.ArgCount := Length(Code.VarNames);
  KwOnly := AstGetField(Args, 'kwonlyargs');
  Code.KwOnlyCount := Length(KwOnly.Items);
  for I := 0 to High(KwOnly.Items) do
    AddStr(Code.VarNames, ArgName(KwOnly.Items[I]));
  { every function has these two flags }
  Code.Flags := CO_OPTIMIZED or CO_NEWLOCALS;
  if AstGetField(Args, 'vararg').Kind <> jkNull then
  begin
    Code.Flags := Code.Flags or CO_VARARGS;
    AddStr(Code.VarNames, ArgName(AstGetField(Args, 'vararg')));
  end;
  if AstGetField(Args, 'kwarg').Kind <> jkNull then
  begin
    Code.Flags := Code.Flags or CO_VARKEYWORDS;
    AddStr(Code.VarNames, ArgName(AstGetField(Args, 'kwarg')));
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
      NsSet(KwDefs, ArgName(KwOnly.Items[I]),
        EvalNode(KwDefaultsNode.Items[I], Scope));
  if Length(KwDefs.Names) > 0 then
    F.KwDefaults := PyDictOf(KwDefs);
  { annotations, in the order of the compiler }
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
        Scope));
    F.Doc := DocstringOf(Body);
  end;
  Code.Doc := F.Doc;
  F.Annotations := PyDictOf(Anns);
  Result := F;
end;

function ApplyDecorator(Dec, F: TPyObj; const Scope: TScope): TPyObj;
  forward;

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

procedure ExecBody(const Body: TJsonValue; const Scope: TScope;
  Target: TPyObj; const QualPrefix: string); forward;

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

{ what type_new and ABCMeta.__new__ do once the namespace is made }
procedure FinishClass(C: TPyObj);
var
  V: TPyObj;
  I, J: Integer;
begin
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
  { raises when the bases do not fit together }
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
      if (V.Kind = okClassMethod) and PyIsNative(V.Func) then
        PyCall(V.Func, TPyObjArray.Create(C), Default(TPyNamespace));
      { only the first one found counts }
      Exit;
    end;
end;

{ run a class statement }
function MakeClassObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string): TPyObj;
var
  C, Meta, V, MetaNew: TPyObj;
  Bases, OrigBases, NewBases: TPyObjArray;
  Resolved: Boolean;
  Kws: TJsonValue;
  I: Integer;
  Inner: TScope;
  Decs: TJsonValue;
  ClassKw, NS: TPyNamespace;
begin
  C := NewObj(okClass);
  C.Name := AstGetField(Node, 'name').StringValue;
  C.QualName := QualPrefix + C.Name;
  C.ModuleName := Scope.Globals.Name;
  { the bases are evaluated before anything else }
  Bases := EvalList(AstGetField(Node, 'bases'), Scope);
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
      Meta := EvalNode(AstGetField(Kws.Items[I], 'value'), Scope)
    else
      NsSet(ClassKw, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
  C.MetaClass := WinningMeta(Meta, Bases);
  C.Doc := DocstringOf(AstGetField(Node, 'body'));
  { only to raise an error for bad bases before the body runs }
  ComputeMro(C);
  { the body runs with the class as its local names }
  Inner.Local := C;
  Inner.Globals := Scope.Globals;
  { names the body can use }
  NsSet(C.Dict, '__module__', PyStr(C.ModuleName));
  NsSet(C.Dict, '__qualname__', PyStr(C.QualName));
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
    if C.Doc <> nil then
      NsSet(NS, '__doc__', C.Doc);
    { V is now the class made here, C the one that counts }
    V := C;
    C := PyCall(MetaNew.Func, TPyObjArray.Create(C.MetaClass,
      PyStr(C.Name), PyTupleOf(Bases), PyDictOf(NS)), ClassKw);
    { the class the body ran in is no subclass of anything }
    V.Bases := nil;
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
  I: Integer;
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
        AsName := ModName;
      NsSet(Target.Dict, AsName, M);
    end;
    Exit;
  end;
  { from M import a, b as c }
  ModName := AstGetField(S, 'module').StringValue;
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
      NsSet(Target.Dict, AstGetField(S, 'name').StringValue, F);
    end
    else if T = 'ClassDef' then
      NsSet(Target.Dict, AstGetField(S, 'name').StringValue,
        MakeClassObj(S, Scope, QualPrefix))
    else if T = 'Assign' then
    begin
      { a = b = value: evaluated once, given to every name }
      V := EvalNode(AstGetField(S, 'value'), Scope);
      Targets := AstGetField(S, 'targets');
      for J := 0 to High(Targets.Items) do
        if AstNodeType(Targets.Items[J]) = 'Name' then
          NsSet(Target.Dict, AstGetField(Targets.Items[J], 'id').StringValue,
            V)
        else
          raise EPyObjectsError.Create('the model assigns to names only');
    end
    else if T = 'AnnAssign' then
    begin
      if AstNodeType(AstGetField(S, 'target')) <> 'Name' then
        raise EPyObjectsError.Create('the model assigns to names only');
      { __annotations__ is made when first needed }
      if not NsFind(Target.Dict, '__annotations__', AnnDict) then
      begin
        AnnDict := NewObj(okDict);
        NsSet(Target.Dict, '__annotations__', AnnDict);
      end;
      NsSet(AnnDict.Dict, AstGetField(AstGetField(S, 'target'), 'id')
        .StringValue, EvalNode(AstGetField(S, 'annotation'), Scope));
      { x: int without a value makes no name }
      if AstGetField(S, 'value').Kind <> jkNull then
        NsSet(Target.Dict, AstGetField(AstGetField(S, 'target'), 'id')
          .StringValue, EvalNode(AstGetField(S, 'value'), Scope));
    end
    else if (T = 'Import') or (T = 'ImportFrom') then
      ImportNames(S, Target)
    else if (T = 'TypeAlias') and Assigned(PyTypingTypeAlias) then
      { type X = ...: the value is evaluated when it is asked for }
      NsSet(Target.Dict, Ast.AstGetField(Ast.AstGetField(S, 'name'), 'id')
        .StringValue, PyTypingTypeAlias(S, Scope.Globals, Scope.Local))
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
  if (F.Kind = okMethod) and PyIsNative(F.Func) then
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
