unit Inspect;

{ Inspect - Pascal port of Python's inspect module.

  Translation of CPython 3.12.13 Lib/inspect.py (PSF) over a model of
  Python objects. The functions follow inspect.py in its order and keep
  its names and control flow: the type predicates (ismodule ... isabstract),
  getmro, unwrap, indentsize, getdoc with _finddoc and _findclass,
  cleandoc, getfile, getmodulename, getsourcefile, getmodule, findsource
  with _ClassFinder, getcomments, BlockFinder and getblock (over the
  Tokenize unit), getsourcelines, getsource, walktree, getclasstree,
  getfullargspec, formatannotation, formatannotationrelativeto,
  getcallargs with _missing_arguments and _too_many, get_annotations,
  and the signature machinery: _signature_get_user_defined_method,
  _signature_get_partial, _signature_bound_method, _signature_is_builtin,
  _signature_is_functionlike, _signature_strip_non_python_syntax,
  _signature_fromstr, _signature_from_builtin, _signature_from_function,
  _signature_from_callable, Parameter, BoundArguments and Signature.

  The object model (an adaptation; Pascal has no Python objects):
  - TPyObj is a Python object of one of the kinds inspect tells apart:
    module, class, instance, function, code, bound method, built-in
    function or method, method / classmethod / slot-wrapper descriptor,
    method-wrapper, getset and member descriptor, functools.partial,
    property, staticmethod, classmethod, typing forms, generic aliases,
    union types, tuples and dicts of objects, and plain values (the
    TJsonValue model of Ast.literal_eval).
  - InspectLoadModule builds a module from Python source, as importing
    it would: it runs the module's definitions through the Ast unit -
    def, async def, lambda, class (bases, metaclass, nested classes),
    assignments, annotated assignments, imports of the modelled modules
    (functools, abc, typing, os, sys) and if statements with a constant
    test. Default values and annotations are evaluated: literals, names,
    attributes, typing subscriptions, generic aliases, X | Y unions,
    functools.partial calls and lambdas. Decorators: staticmethod,
    classmethod, property, abc.abstractmethod, functools.wraps(f), and
    module functions whose body defines an inner function (optionally
    decorated with functools.wraps of the parameter) and returns it.
    Other code is not run, and a construct the model cannot evaluate
    raises EInspectError when the module is loaded.
  - The built-in module, classes, functions and methods come from a
    table recorded from CPython 3.12 (inspect_builtins.inc) with their
    __text_signature__; built-in objects have no docstrings in the model
    (functools.partial's is given).
  - Reprs of objects that CPython prints with an address print 0x?.
  - getattr follows the descriptor protocol of the model's kinds;
    properties are not called, so an instance attribute that is a
    property raises AttributeError.
  - str.isidentifier accepts any non-ASCII letter (no Unicode tables).

  Not translated: frames, tracebacks, coroutine and generator objects
  (currentframe, stack, getframeinfo, getouterframes, getinnerframes,
  trace, getgeneratorstate, getcoroutinestate, getasyncgenstate and
  their locals), getmembers, getmembers_static, classify_class_attrs,
  getattr_static, getclosurevars, formatargvalues, getargvalues and
  the command line. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Ast, StringX, Tokenize;

type
  EInspectError = class(Exception);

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
    SelfObj: TPyObj;            { __self__ }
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
    function Repr: string;
    function TypeName: string;
  end;

  TParamKind = (pkPositionalOnly, pkPositionalOrKeyword, pkVarPositional,
    pkKeywordOnly, pkVarKeyword);

  { Parameter: Default and Annotation are nil for Parameter.empty }
  TParameter = record
    Name: string;
    Kind: TParamKind;
    Default: TPyObj;
    Annotation: TPyObj;
  end;

  TParameterArray = array of TParameter;

  { Signature: ReturnAnnotation is nil for Signature.empty }
  TSignature = record
    Parameters: TParameterArray;
    ReturnAnnotation: TPyObj;
  end;

  TBoundArguments = record
    Signature: TSignature;
    Arguments: TPyNamespace;
  end;

  TFullArgSpec = record
    Args: TStringArray;
    VarArgs, VarKw: string;     { '' for None }
    Defaults: TPyObj;           { okTuple, nil for None }
    KwOnlyArgs: TStringArray;
    KwOnlyDefaults: TPyObj;     { okDict, nil for None }
    Annotations: TPyObj;        { okDict }
  end;

  TStopFunc = function(F: TPyObj): Boolean;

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

{ ---- the object model ---- }

function PyData(const V: TJsonValue): TPyObj;
function PyNone: TPyObj;
function PyStr(const S: string): TPyObj;
function PyTupleOf(const Items: TPyObjArray): TPyObj;
function PyDictOf(const NS: TPyNamespace): TPyObj;
function IsNone(O: TPyObj): Boolean;
procedure NsSet(var NS: TPyNamespace; const Name: string; O: TPyObj);
function NsFind(const NS: TPyNamespace; const Name: string;
  out O: TPyObj): Boolean;
function NsIndex(const NS: TPyNamespace; const Name: string): Integer;
procedure NsDelete(var NS: TPyNamespace; const Name: string);
{ sys.modules }
function InspectModule(const Name: string): TPyObj;
function InspectBuiltins: TPyObj;
{ import a module from Python source (see the header) }
function InspectLoadModule(const Name, FileName, Source: string): TPyObj;
{ getattr(Obj, Name); raises EPyAttributeError }
function PyGetAttr(Obj: TPyObj; const Name: string): TPyObj;
function PyGetAttrDef(Obj: TPyObj; const Name: string;
  Default: TPyObj): TPyObj;
function PyHasAttr(Obj: TPyObj; const Name: string): Boolean;
{ object.__new__(Cls) }
function PyNewInstance(Cls: TPyObj): TPyObj;
function PyTypeOf(Obj: TPyObj): TPyObj;
function PyCallable(Obj: TPyObj): Boolean;
function PyRepr(Obj: TPyObj): string;
{ eval(Source) in the namespace of Module (nil: the builtins), for the
  expressions the model evaluates (see the header) }
function PyEval(const Source: string; Module: TPyObj = nil): TPyObj;
{ frees every object of the model and forgets the loaded modules }
procedure InspectReset;

{ ---- inspect ---- }

function IsModule(O: TPyObj): Boolean;
function IsClass(O: TPyObj): Boolean;
function IsMethod(O: TPyObj): Boolean;
function IsMethodDescriptor(O: TPyObj): Boolean;
function IsDataDescriptor(O: TPyObj): Boolean;
function IsMemberDescriptor(O: TPyObj): Boolean;
function IsGetSetDescriptor(O: TPyObj): Boolean;
function IsFunction(O: TPyObj): Boolean;
function IsGeneratorFunction(O: TPyObj): Boolean;
function IsCoroutineFunction(O: TPyObj): Boolean;
function IsAsyncGenFunction(O: TPyObj): Boolean;
function IsCode(O: TPyObj): Boolean;
function IsBuiltin(O: TPyObj): Boolean;
function IsMethodWrapper(O: TPyObj): Boolean;
function IsRoutine(O: TPyObj): Boolean;
function IsAbstract(O: TPyObj): Boolean;
function GetMro(Cls: TPyObj): TPyObjArray;
function Unwrap(Func: TPyObj; Stop: TStopFunc = nil): TPyObj;
function IndentSize(const Line: string): Integer;
{ getdoc: Found is False for None }
function GetDoc(O: TPyObj; out Found: Boolean): string;
function CleanDoc(const Doc: string): string;
function GetFile(O: TPyObj): string;
{ getmodulename: Found is False for None }
function GetModuleName(const Path: string; out Found: Boolean): string;
{ getsourcefile: '' for None }
function GetSourceFile(O: TPyObj): string;
{ getmodule: nil for None }
function GetModule(O: TPyObj; const FileName: string = ''): TPyObj;
function FindSource(O: TPyObj; out LNum: Integer): TStringArray;
{ getcomments: Found is False for None }
function GetComments(O: TPyObj; out Found: Boolean): string;
function GetBlock(const Lines: TStringArray): TStringArray;
function GetSourceLines(O: TPyObj; out LNum: Integer): TStringArray;
function GetSource(O: TPyObj): string;
{ getclasstree, as its repr() }
function GetClassTree(const Classes: TPyObjArray;
  Unique: Boolean = False): string;
function GetFullArgSpec(Func: TPyObj): TFullArgSpec;
function FullArgSpecRepr(const Spec: TFullArgSpec): string;
function FormatAnnotation(Annotation: TPyObj;
  const BaseModule: string = ''): string;
{ formatannotationrelativeto(Obj)(Annotation) }
function FormatAnnotationRelativeTo(Obj, Annotation: TPyObj): string;
{ getcallargs: an okDict of the values }
function GetCallArgs(Func: TPyObj; const Positional: TPyObjArray;
  const Named: TPyNamespace): TPyObj;
{ get_annotations: an okDict }
function GetAnnotations(Obj: TPyObj; EvalStr: Boolean = False): TPyObj;

{ Parameter }
function ParamKindName(K: TParamKind): string;
function ParamKindDescription(K: TParamKind): string;
function MakeParameter(const Name: string; Kind: TParamKind;
  Default: TPyObj = nil; Annotation: TPyObj = nil): TParameter;
{ Parameter(name, kind) where kind is an int or a string (Python's
  ValueError for others) }
function MakeParameterOfKind(const Name: string; KindValue: TPyObj;
  Default: TPyObj = nil; Annotation: TPyObj = nil): TParameter;
function ParameterReplaceKind(const P: TParameter;
  Kind: TParamKind): TParameter;
function ParameterReplaceDefault(const P: TParameter;
  Default: TPyObj): TParameter;
function ParameterStr(const P: TParameter): string;
function ParameterRepr(const P: TParameter): string;

{ Signature }
function MakeSignature(const Params: TParameterArray;
  ReturnAnnotation: TPyObj = nil;
  ValidateParameters: Boolean = True): TSignature;
function SignatureReplace(const Sig: TSignature;
  const Params: TParameterArray): TSignature;
function SignatureStr(const Sig: TSignature): string;
function SignatureRepr(const Sig: TSignature): string;
function SignatureBind(const Sig: TSignature; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TBoundArguments;
function SignatureBindPartial(const Sig: TSignature;
  const Args: TPyObjArray; const Kwargs: TPyNamespace): TBoundArguments;
{ signature(obj, follow_wrapped=..., eval_str=...) }
function Signature(Obj: TPyObj; FollowWrapped: Boolean = True;
  EvalStr: Boolean = False): TSignature;
{ _signature_fromstr(Signature, Obj, S) }
function SignatureFromStr(Obj: TPyObj; const S: string;
  SkipBoundArg: Boolean = True): TSignature;

{ BoundArguments }
function BoundArgs(const BA: TBoundArguments): TPyObjArray;
function BoundKwargs(const BA: TBoundArguments): TPyNamespace;
procedure BoundApplyDefaults(var BA: TBoundArguments);
function BoundRepr(const BA: TBoundArguments): string;

{ keyword.iskeyword and str.isidentifier }
function PyIsKeyword(const S: string): Boolean;
function PyIsIdentifier(const S: string): Boolean;

implementation

uses
  Re;

type
  TBuiltinRow = record
    Path, Kind, TextSig, Bases: string;
  end;

{$I inspect_builtins.inc}

const
  PARTIAL_DOC = 'partial(func, *args, **keywords) - new function with ' +
    'partial application' + #10 + 'of the given arguments and keywords.';

var
  AllObjs: TList = nil;
  Modules: TPyNamespace;
  BuiltinsMod: TPyObj = nil;
  ObjectCls, TypeCls: TPyObj;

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

function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function ValueErr(const Msg: string): EPyValueError;
begin
  Result := EPyValueError.Create(Msg);
end;

{ ---- namespaces ---- }

function NsIndex(const NS: TPyNamespace; const Name: string): Integer;
var
  I: Integer;
begin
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
  for J := I to High(NS.Names) - 1 do
  begin
    NS.Names[J] := NS.Names[J + 1];
    NS.Objs[J] := NS.Objs[J + 1];
  end;
  SetLength(NS.Names, Length(NS.Names) - 1);
  SetLength(NS.Objs, Length(NS.Objs) - 1);
end;

{ ---- objects ---- }

function NewObj(K: TPyKind): TPyObj;
begin
  if AllObjs = nil then
    AllObjs := TList.Create;
  Result := TPyObj.Create;
  Result.Kind := K;
  Result.Value := JsonNull;
  Result.Node := JsonNull;
  AllObjs.Add(Result);
end;

function PyData(const V: TJsonValue): TPyObj;
begin
  Result := NewObj(okData);
  Result.Value := V;
end;

function PyNone: TPyObj;
begin
  Result := PyData(JsonNull);
end;

function PyStr(const S: string): TPyObj;
begin
  Result := PyData(JsonString(S));
end;

function PyTupleOf(const Items: TPyObjArray): TPyObj;
begin
  Result := NewObj(okTuple);
  Result.Items := Copy(Items);
end;

function PyDictOf(const NS: TPyNamespace): TPyObj;
begin
  Result := NewObj(okDict);
  Result.Dict.Names := Copy(NS.Names);
  Result.Dict.Objs := Copy(NS.Objs);
end;

function IsNone(O: TPyObj): Boolean;
begin
  Result := (O = nil) or ((O.Kind = okData) and (O.Value.Kind = jkNull));
end;

function IsStrObj(O: TPyObj): Boolean;
begin
  Result := (O <> nil) and (O.Kind = okData) and (O.Value.Kind = jkString);
end;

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
  if V.Kind = jkObject then
  begin
    T := JGet(V, '_lit').StringValue;
    if T = 'ellipsis' then
      Exit('ellipsis');
    if T <> '' then
      Exit(T);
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

function ModuleQual(O: TPyObj): string;
begin
  if O.ModuleName = 'builtins' then
    Result := O.QualName
  else
    Result := O.ModuleName + '.' + O.QualName;
end;

function TPyObj.TypeName: string;
begin
  case Kind of
    okData: Result := DataClassName(Value);
    okTuple: Result := 'tuple';
    okDict: Result := 'dict';
    okModule: Result := 'module';
    okClass:
      if MetaClass = nil then
        Result := 'type'
      else
        Result := MetaClass.Name;
    okInstance: Result := Cls.Name;
    okFunction: Result := 'function';
    okCode: Result := 'code';
    okMethod: Result := 'method';
    okBuiltin: Result := 'builtin_function_or_method';
    okMethodDescriptor: Result := 'method_descriptor';
    okClassMethodDescriptor: Result := 'classmethod_descriptor';
    okWrapperDescriptor: Result := 'wrapper_descriptor';
    okMethodWrapper: Result := 'method-wrapper';
    okGetSetDescriptor: Result := 'getset_descriptor';
    okMemberDescriptor: Result := 'member_descriptor';
    okPartial: Result := 'partial';
    okProperty: Result := 'property';
    okStaticMethod: Result := 'staticmethod';
    okClassMethod: Result := 'classmethod';
    okTyping: Result := Name;
    okGenericAlias: Result := 'GenericAlias';
    okUnion: Result := 'UnionType';
    okMappingProxy: Result := 'mappingproxy';
    okWraps: Result := 'partial';
  end;
end;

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

function TPyObj.Repr: string;
var
  Parts: TStringArray;
  I: Integer;
begin
  case Kind of
    okData: Result := AstLiteralRepr(Value);
    okTuple:
      begin
        Parts := nil;
        for I := 0 to High(Items) do
          AddStr(Parts, PyRepr(Items[I]));
        if Length(Parts) = 1 then
          Result := '(' + Parts[0] + ',)'
        else
          Result := '(' + JoinStr(Parts, ', ') + ')';
      end;
    okDict: Result := DictRepr(Dict);
    okModule:
      if Builtin then
        Result := Format('<module %s (built-in)>', [PythonReprStr(Name)])
      else
        Result := Format('<module %s from %s>', [PythonReprStr(Name),
          PythonReprStr(FileName)]);
    okClass: Result := Format('<class ''%s''>', [ModuleQual(Self)]);
    okInstance: Result := Format('<%s object at 0x?>', [ModuleQual(Cls)]);
    okFunction: Result := Format('<function %s at 0x?>', [QualName]);
    okCode: Result := Format('<code object %s at 0x?, file "%s", line %d>',
      [Name, FileName, FirstLineno]);
    okMethod: Result := Format('<bound method %s of %s>',
      [PyGetAttr(Func, '__qualname__').Value.StringValue, PyRepr(SelfObj)]);
    okBuiltin:
      if (SelfObj = nil) or (SelfObj.Kind = okModule) then
        Result := Format('<built-in function %s>', [Name])
      else
        Result := Format('<built-in method %s of %s object at 0x?>',
          [Name, SelfObj.TypeName]);
    okMethodDescriptor, okClassMethodDescriptor:
      Result := Format('<method ''%s'' of ''%s'' objects>', [Name, Cls.Name]);
    okWrapperDescriptor:
      Result := Format('<slot wrapper ''%s'' of ''%s'' objects>',
        [Name, Cls.Name]);
    okMethodWrapper:
      Result := Format('<method-wrapper ''%s'' of %s object at 0x?>',
        [Name, SelfObj.TypeName]);
    okGetSetDescriptor:
      Result := Format('<attribute ''%s'' of ''%s'' objects>',
        [Name, Cls.Name]);
    okMemberDescriptor:
      Result := Format('<member ''%s'' of ''%s'' objects>', [Name, Cls.Name]);
    okPartial, okWraps:
      begin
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
    okMappingProxy: Result := 'mappingproxy(' + DictRepr(Dict) + ')';
  end;
end;

function PyRepr(Obj: TPyObj): string;
begin
  if Obj = nil then
    Result := 'None'
  else
    Result := Obj.Repr;
end;

procedure InspectReset;
var
  I: Integer;
begin
  if AllObjs <> nil then
  begin
    for I := 0 to AllObjs.Count - 1 do
      TPyObj(AllObjs[I]).Free;
    FreeAndNil(AllObjs);
  end;
  Modules.Names := nil;
  Modules.Objs := nil;
  BuiltinsMod := nil;
  ObjectCls := nil;
  TypeCls := nil;
end;

{ ---- the built-in objects ---- }

function NewClass(const Name, QualName, ModuleName: string): TPyObj;
begin
  Result := NewObj(okClass);
  Result.Name := Name;
  Result.QualName := QualName;
  Result.ModuleName := ModuleName;
end;

function NewModule(const Name: string; IsBuiltin: Boolean): TPyObj;
begin
  Result := NewObj(okModule);
  Result.Name := Name;
  Result.Builtin := IsBuiltin;
  NsSet(Modules, Name, Result);
end;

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
  NsFind(BuiltinsMod.Dict, 'object', ObjectCls);
  NsFind(BuiltinsMod.Dict, 'type', TypeCls);
  for I := 0 to High(BUILTIN_ROWS) do
  begin
    Row := BUILTIN_ROWS[I];
    if Row.Kind = 'class' then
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
      if Row.Kind = 'method_descriptor' then
        O := NewObj(okMethodDescriptor)
      else if Row.Kind = 'classmethod_descriptor' then
        O := NewObj(okClassMethodDescriptor)
      else if Row.Kind = 'wrapper_descriptor' then
        O := NewObj(okWrapperDescriptor)
      else if Row.Kind = 'builtin_function_or_method' then
      begin
        O := NewObj(okBuiltin);
        O.SelfObj := Owner;
      end
      else if Row.Kind = 'staticmethod' then
      begin
        { a staticmethod of a built-in function, as getattr gives it }
        O := NewObj(okBuiltin);
        O.SelfObj := Owner;
        O.StaticSelf := True;
      end
      else if Row.Kind = 'getset_descriptor' then
        O := NewObj(okGetSetDescriptor)
      else
        O := NewObj(okMemberDescriptor);
      O.Name := Copy(Row.Path, P + 1, MaxInt);
      O.QualName := Owner.Name + '.' + O.Name;
      O.ModuleName := 'builtins';
      O.Cls := Owner;
      O.TextSig := Row.TextSig;
      NsSet(Owner.Dict, O.Name, O);
    end;
  end;
  { the modelled standard modules }
  MD := NewModule('functools', False);
  MD.FileName := 'functools.py';
  C := NewClass('partial', 'partial', 'functools');
  C.Bases := TPyObjArray.Create(ObjectCls);
  C.Doc := PyStr(PARTIAL_DOC);
  NsSet(MD.Dict, 'partial', C);
  O := NewObj(okWraps);
  O.Name := 'wraps';
  NsSet(MD.Dict, 'wraps', O);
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
  O := NewObj(okWraps);
  O.Name := 'abstractmethod';
  NsSet(MD.Dict, 'abstractmethod', O);
  MD := NewModule('typing', False);
  Names := ['Any', 'List', 'Dict', 'Set', 'FrozenSet', 'Tuple', 'Type',
    'Optional', 'Union', 'Callable', 'Iterable', 'Iterator', 'Sequence',
    'Mapping', 'MutableMapping', 'MutableSequence', 'Generator',
    'ClassVar', 'Final', 'Literal'];
  for J := 0 to High(Names) do
  begin
    O := NewObj(okTyping);
    O.Name := Names[J];
    O.ModuleName := 'typing';
    O.Text := 'typing.' + Names[J];
    NsSet(MD.Dict, Names[J], O);
  end;
  MD := NewModule('sys', True);
  NsSet(MD.Dict, 'maxsize', PyData(JsonInt(High(Int64))));
  MD := NewModule('os', False);
  NsSet(MD.Dict, 'sep', PyStr(PathDelim));
end;

function InspectBuiltins: TPyObj;
begin
  if BuiltinsMod = nil then
    MakeBuiltins;
  Result := BuiltinsMod;
end;

function InspectModule(const Name: string): TPyObj;
begin
  InspectBuiltins;
  if not NsFind(Modules, Name, Result) then
    Result := nil;
end;

function BuiltinClass(const Name: string): TPyObj;
begin
  if not NsFind(InspectBuiltins.Dict, Name, Result) then
    Result := ObjectCls;
end;

{ ---- C3 linearization (type.mro) ---- }

function ComputeMro(Cls: TPyObj): TPyObjArray;
var
  Seqs: array of TPyObjArray;
  I, J, K: Integer;
  Cand: TPyObj;
  Found, InTail: Boolean;
begin
  Result := nil;
  AddObj(Result, Cls);
  Seqs := nil;
  for I := 0 to High(Cls.Bases) do
  begin
    SetLength(Seqs, Length(Seqs) + 1);
    Seqs[High(Seqs)] := ComputeMro(Cls.Bases[I]);
  end;
  SetLength(Seqs, Length(Seqs) + 1);
  Seqs[High(Seqs)] := Copy(Cls.Bases);
  while True do
  begin
    Found := False;
    for I := 0 to High(Seqs) do
      if Length(Seqs[I]) > 0 then
        Found := True;
    if not Found then
      Break;
    Cand := nil;
    for I := 0 to High(Seqs) do
    begin
      if Length(Seqs[I]) = 0 then
        Continue;
      Cand := Seqs[I][0];
      InTail := False;
      for J := 0 to High(Seqs) do
        for K := 1 to High(Seqs[J]) do
          if Seqs[J][K] = Cand then
            InTail := True;
      if not InTail then
        Break;
      Cand := nil;
    end;
    if Cand = nil then
      raise TypeErr('Cannot create a consistent method resolution order (MRO)');
    AddObj(Result, Cand);
    for I := 0 to High(Seqs) do
      if (Length(Seqs[I]) > 0) and (Seqs[I][0] = Cand) then
        Seqs[I] := Copy(Seqs[I], 1, MaxInt);
  end;
end;

{ ---- attributes ---- }

function PyTypeOf(Obj: TPyObj): TPyObj;
begin
  case Obj.Kind of
    okData: Result := BuiltinClass(DataClassName(Obj.Value));
    okTuple: Result := BuiltinClass('tuple');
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
    okPartial:
      Result := PyGetAttr(InspectModule('functools'), 'partial');
  else
    Result := ObjectCls;
  end;
end;

{ the class attribute Name found along the MRO, unbound }
function MroLookup(Cls: TPyObj; const Name: string; out O: TPyObj): Boolean;
var
  Mro: TPyObjArray;
  I: Integer;
begin
  Mro := ComputeMro(Cls);
  for I := 0 to High(Mro) do
    if NsFind(Mro[I].Dict, Name, O) then
      Exit(True);
  O := nil;
  Result := False;
end;

function NewMethod(Func, SelfObj: TPyObj): TPyObj;
begin
  Result := NewObj(okMethod);
  Result.Func := Func;
  Result.SelfObj := SelfObj;
end;

function NewBoundBuiltin(Desc, SelfObj: TPyObj): TPyObj;
begin
  Result := NewObj(okBuiltin);
  Result.Name := Desc.Name;
  Result.QualName := Desc.QualName;
  Result.ModuleName := '';
  Result.SelfObj := SelfObj;
  Result.TextSig := Desc.TextSig;
  Result.Cls := Desc.Cls;
end;

{ descriptor.__get__(instance, owner); Instance nil for a class access }
function DescriptorGet(V, Instance, Owner: TPyObj): TPyObj;
var
  W: TPyObj;
begin
  Result := V;
  case V.Kind of
    okFunction:
      if Instance <> nil then
        Result := NewMethod(V, Instance);
    okClassMethod:
      Result := NewMethod(V.Func, Owner);
    okStaticMethod:
      Result := V.Func;
    okProperty:
      if Instance <> nil then
        raise EPyAttributeError.Create('the model does not call properties');
    okMethodDescriptor:
      if Instance <> nil then
        Result := NewBoundBuiltin(V, Instance);
    okClassMethodDescriptor:
      Result := NewBoundBuiltin(V, Owner);
    okWrapperDescriptor:
      if Instance <> nil then
      begin
        W := NewObj(okMethodWrapper);
        W.Name := V.Name;
        W.SelfObj := Instance;
        W.Cls := V.Cls;
        W.TextSig := V.TextSig;
        Result := W;
      end;
  end;
end;

function AttrError(Obj: TPyObj; const Name: string): EPyAttributeError;
begin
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

function TryGetAttr(Obj: TPyObj; const Name: string; out R: TPyObj): Boolean;
var
  V, C: TPyObj;
begin
  R := nil;
  Result := True;
  case Obj.Kind of
    okModule:
      begin
        if Name = '__name__' then
          Exit(TryGetAttr(PyStr(Obj.Name), '', R) or True)
        else if NsFind(Obj.Dict, Name, R) then
          Exit(True);
        if Name = '__doc__' then
        begin
          R := Obj.Doc;
          if R = nil then
            R := PyNone;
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
          R := NewObj(okMappingProxy);
          R.Dict := Obj.Dict;
        end
        else if Name = '__text_signature__' then
        begin
          if Obj.TextSig = '' then
            R := PyNone
          else
            R := PyStr(Obj.TextSig);
        end
        else if Name = '__mro__' then
          R := PyTupleOf(ComputeMro(Obj))
        else if Name = '__bases__' then
          R := PyTupleOf(Obj.Bases)
        else if MroLookup(Obj, Name, V) then
          R := DescriptorGet(V, nil, Obj)
        else if MroLookup(PyTypeOf(Obj), Name, V) then
          R := DescriptorGet(V, Obj, PyTypeOf(Obj));
        if R <> nil then
          Exit;
      end;
    okInstance, okData, okTuple, okDict, okPartial:
      begin
        C := PyTypeOf(Obj);
        if (Obj.Kind = okPartial) and (Name = 'func') then
        begin
          R := Obj.Func;
          Exit;
        end;
        if (Obj.Kind = okInstance) and NsFind(Obj.Dict, Name, R) then
          Exit;
        if (Name = '__doc__') or (Name = '__module__') then
          Exit(TryGetAttr(C, Name, R));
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
          R := PyStr(Obj.ModuleName)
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
        else if Name = '__text_signature__' then
        begin
          if Obj.TextSig = '' then
            R := PyNone
          else
            R := PyStr(Obj.TextSig);
        end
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
        else if Name = '__doc__' then
          R := PyNone;
        if R <> nil then
          Exit;
      end;
    okStaticMethod, okClassMethod:
      begin
        if Name = '__func__' then
          R := Obj.Func
        else if Name = '__wrapped__' then
          R := Obj.Func
        else if (Name = '__isabstractmethod__') then
          R := PyData(JsonBool(Obj.Func.IsAbstractMethod));
        if R <> nil then
          Exit;
      end;
    okProperty:
      begin
        if Name = 'fget' then
          R := Obj.Func
        else if Name = '__doc__' then
          Exit(TryGetAttr(Obj.Func, '__doc__', R));
        if R <> nil then
          Exit;
      end;
    okCode:
      begin
        if Name = 'co_firstlineno' then
          R := PyData(JsonInt(Obj.FirstLineno))
        else if Name = 'co_filename' then
          R := PyStr(Obj.FileName)
        else if Name = 'co_name' then
          R := PyStr(Obj.Name);
        if R <> nil then
          Exit;
      end;
    okTyping, okGenericAlias, okUnion:
      begin
        if Name = '__module__' then
          R := PyStr(Obj.ModuleName);
        if R <> nil then
          Exit;
      end;
  end;
  Result := False;
end;

function PyGetAttr(Obj: TPyObj; const Name: string): TPyObj;
begin
  if not TryGetAttr(Obj, Name, Result) then
    raise AttrError(Obj, Name);
end;

function PyGetAttrDef(Obj: TPyObj; const Name: string;
  Default: TPyObj): TPyObj;
begin
  try
    if not TryGetAttr(Obj, Name, Result) then
      Result := Default;
  except
    on EPyAttributeError do
      Result := Default;
  end;
end;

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

function PyNewInstance(Cls: TPyObj): TPyObj;
var
  V: TPyObj;
begin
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
  Result := NewObj(okInstance);
  Result.Cls := Cls;
  Result.Callable := MroLookup(Cls, '__call__', V) and
    (V.Kind = okFunction);
end;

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

function PyIsKeyword(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(KEYWORDS) do
    if KEYWORDS[I] = S then
      Exit(True);
  Result := False;
end;

function PyIsIdentifier(const S: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  if S = '' then
    Exit(False);
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C in ['a'..'z', 'A'..'Z', '_']) or (Ord(C) >= 128) then
      Continue;
    if (C in ['0'..'9']) and (I > 1) then
      Continue;
    Exit(False);
  end;
  Result := True;
end;

{ ---- type-checking ---- }

function IsModule(O: TPyObj): Boolean;
begin
  Result := O.Kind = okModule;
end;

function IsClass(O: TPyObj): Boolean;
begin
  Result := O.Kind = okClass;
end;

function IsMethod(O: TPyObj): Boolean;
begin
  Result := O.Kind = okMethod;
end;

{ hasattr(type(object), "__get__") and not hasattr(tp, "__set__") }
function TypeHasGet(O: TPyObj): Boolean;
begin
  Result := O.Kind in [okFunction, okMethodDescriptor,
    okClassMethodDescriptor, okWrapperDescriptor, okStaticMethod,
    okClassMethod, okProperty, okGetSetDescriptor, okMemberDescriptor,
    okMethod];
end;

function TypeHasSet(O: TPyObj): Boolean;
begin
  Result := O.Kind in [okProperty, okGetSetDescriptor, okMemberDescriptor];
end;

function IsMethodDescriptor(O: TPyObj): Boolean;
begin
  if IsClass(O) or IsMethod(O) or IsFunction(O) then
    Exit(False);
  Result := TypeHasGet(O) and not TypeHasSet(O);
end;

function IsDataDescriptor(O: TPyObj): Boolean;
begin
  if IsClass(O) or IsMethod(O) or IsFunction(O) then
    Exit(False);
  Result := TypeHasSet(O);
end;

function IsMemberDescriptor(O: TPyObj): Boolean;
begin
  Result := O.Kind = okMemberDescriptor;
end;

function IsGetSetDescriptor(O: TPyObj): Boolean;
begin
  Result := O.Kind = okGetSetDescriptor;
end;

function IsFunction(O: TPyObj): Boolean;
begin
  Result := O.Kind = okFunction;
end;

{ functools._unwrap_partial }
function UnwrapPartial(F: TPyObj): TPyObj;
begin
  Result := F;
  while Result.Kind = okPartial do
    Result := Result.Func;
end;

function HasCodeFlag(F: TPyObj; Flag: Integer): Boolean;
begin
  while IsMethod(F) do
    F := F.Func;
  F := UnwrapPartial(F);
  if not (IsFunction(F) or (F.Kind = okFunction)) then
    Exit(False);
  Result := (F.CodeObj.Flags and Flag) <> 0;
end;

function IsGeneratorFunction(O: TPyObj): Boolean;
begin
  Result := HasCodeFlag(O, CO_GENERATOR);
end;

function IsCoroutineFunction(O: TPyObj): Boolean;
begin
  Result := HasCodeFlag(O, CO_COROUTINE);
end;

function IsAsyncGenFunction(O: TPyObj): Boolean;
begin
  Result := HasCodeFlag(O, CO_ASYNC_GENERATOR);
end;

function IsCode(O: TPyObj): Boolean;
begin
  Result := O.Kind = okCode;
end;

function IsBuiltin(O: TPyObj): Boolean;
begin
  Result := O.Kind = okBuiltin;
end;

function IsMethodWrapper(O: TPyObj): Boolean;
begin
  Result := O.Kind = okMethodWrapper;
end;

function IsRoutine(O: TPyObj): Boolean;
begin
  Result := IsBuiltin(O) or IsFunction(O) or IsMethod(O) or
    IsMethodDescriptor(O) or IsMethodWrapper(O);
end;

function IsAbstract(O: TPyObj): Boolean;
begin
  if not IsClass(O) then
    Exit(False);
  Result := O.HasAbstractMethods and (Length(O.AbstractMethods) > 0);
end;

function GetMro(Cls: TPyObj): TPyObjArray;
begin
  Result := ComputeMro(Cls);
end;

function DefaultStop(F: TPyObj): Boolean;
begin
  Result := False;
end;

function Unwrap(Func: TPyObj; Stop: TStopFunc): TPyObj;
var
  F: TPyObj;
  Memo: TPyObjArray;
  RecursionLimit: Integer;
begin
  if Stop = nil then
    Stop := @DefaultStop;
  F := Func;
  Memo := nil;
  AddObj(Memo, F);
  RecursionLimit := 1000;
  while (not Stop(Func)) and PyHasAttr(Func, '__wrapped__') do
  begin
    Func := PyGetAttr(Func, '__wrapped__');
    if InObjs(Memo, Func) or (Length(Memo) >= RecursionLimit) then
      raise ValueErr(Format('wrapper loop when unwrapping %s', [PyRepr(F)]));
    AddObj(Memo, Func);
  end;
  Result := Func;
end;

{ -------------------------------------------------- source code extraction }

function ExpandTabs(const S: string): string;
var
  I, Col: Integer;
begin
  Result := '';
  Col := 0;
  for I := 1 to Length(S) do
    if S[I] = #9 then
    begin
      Result := Result + StringOfChar(' ', 8 - Col mod 8);
      Inc(Col, 8 - Col mod 8);
    end
    else
    begin
      Result := Result + S[I];
      if (S[I] = #10) or (S[I] = #13) then
        Col := 0
      else if (Ord(S[I]) and $C0) <> $80 then
        Inc(Col);
    end;
end;

function IsPySpace(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13, #28, #29, #30, #31];
end;

function LStrip(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and IsPySpace(S[I]) do
    Inc(I);
  Result := Copy(S, I, MaxInt);
end;

function RStrip(const S: string): string;
var
  I: Integer;
begin
  I := Length(S);
  while (I >= 1) and IsPySpace(S[I]) do
    Dec(I);
  Result := Copy(S, 1, I);
end;

function Strip(const S: string): string;
begin
  Result := LStrip(RStrip(S));
end;

{ len() in characters }
function PyLen(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function IndentSize(const Line: string): Integer;
var
  ExpLine: string;
begin
  ExpLine := ExpandTabs(Line);
  Result := PyLen(ExpLine) - PyLen(LStrip(ExpLine));
end;

function FindClass(Func: TPyObj): TPyObj;
var
  Cls: TPyObj;
  Names: TStringArray;
  I: Integer;
begin
  Cls := InspectModule(PyGetAttr(Func, '__module__').Value.StringValue);
  if Cls = nil then
    Exit(nil);
  Names := PyGetAttr(Func, '__qualname__').Value.StringValue.Split(['.']);
  for I := 0 to High(Names) - 1 do
    Cls := PyGetAttr(Cls, Names[I]);
  if not IsClass(Cls) then
    Exit(nil);
  Result := Cls;
end;

function FindDoc(Obj: TPyObj; out Doc: TPyObj): Boolean;
var
  Cls, Base, Self_: TPyObj;
  Name: string;
  Mro: TPyObjArray;
  I: Integer;
begin
  Doc := nil;
  Cls := nil;
  Name := '';
  if IsClass(Obj) then
  begin
    Mro := ComputeMro(Obj);
    for I := 0 to High(Mro) do
    begin
      Base := Mro[I];
      if Base <> ObjectCls then
      begin
        Doc := PyGetAttrDef(Base, '__doc__', nil);
        if not IsNone(Doc) then
          Exit(True);
      end;
    end;
    Exit(False);
  end;
  if IsMethod(Obj) then
  begin
    Name := Obj.Func.Name;
    Self_ := Obj.SelfObj;
    if IsClass(Self_) and (PyGetAttrDef(PyGetAttrDef(Self_, Name, nil),
      '__func__', nil) = Obj.Func) then
      Cls := Self_
    else
      Cls := PyTypeOf(Self_);
  end
  else if IsFunction(Obj) then
  begin
    Name := Obj.Name;
    Cls := FindClass(Obj);
    if (Cls = nil) or (PyGetAttrDef(Cls, Name, nil) <> Obj) then
      Exit(False);
  end
  else if IsBuiltin(Obj) then
  begin
    Name := Obj.Name;
    Self_ := Obj.SelfObj;
    if IsClass(Self_) and (Self_.ModuleName + '.' + Self_.QualName =
      Obj.QualName) then
      Cls := Self_
    else if (Self_ = nil) or IsModule(Self_) then
      Exit(False)
    else
      Cls := PyTypeOf(Self_);
  end
  else if Obj.Kind = okProperty then
  begin
    Exit(False);
  end
  else if IsMethodDescriptor(Obj) or (Obj.Kind in [okGetSetDescriptor,
    okMemberDescriptor]) then
  begin
    Name := Obj.Name;
    Cls := Obj.Cls;
  end
  else
    Exit(False);
  if Cls = nil then
    Exit(False);
  Mro := ComputeMro(Cls);
  for I := 0 to High(Mro) do
  begin
    Base := Mro[I];
    if NsFind(Base.Dict, Name, Doc) then
    begin
      Doc := PyGetAttrDef(Doc, '__doc__', nil);
      if not IsNone(Doc) then
        Exit(True);
    end;
  end;
  Doc := nil;
  Result := False;
end;

function GetDoc(O: TPyObj; out Found: Boolean): string;
var
  Doc: TPyObj;
begin
  Result := '';
  Doc := PyGetAttrDef(O, '__doc__', nil);
  if IsNone(Doc) then
  begin
    if not FindDoc(O, Doc) then
    begin
      Found := False;
      Exit;
    end;
  end;
  if not IsStrObj(Doc) then
  begin
    Found := False;
    Exit;
  end;
  Found := True;
  Result := CleanDoc(Doc.Value.StringValue);
end;

function CleanDoc(const Doc: string): string;
var
  Lines: TStringArray;
  Margin, Content, Indent, I: Integer;
begin
  Lines := ExpandTabs(Doc).Split([#10]);
  { find minimum indentation of any non-blank lines after first line }
  Margin := MaxInt;
  for I := 1 to High(Lines) do
  begin
    Content := PyLen(LStrip(Lines[I]));
    if Content > 0 then
    begin
      Indent := PyLen(Lines[I]) - Content;
      if Indent < Margin then
        Margin := Indent;
    end;
  end;
  { remove indentation }
  if Length(Lines) > 0 then
    Lines[0] := LStrip(Lines[0]);
  if Margin < MaxInt then
    for I := 1 to High(Lines) do
      Lines[I] := Copy(Lines[I], Margin + 1, MaxInt);
  { remove any trailing or leading blank lines }
  while (Length(Lines) > 0) and (Lines[High(Lines)] = '') do
    SetLength(Lines, Length(Lines) - 1);
  while (Length(Lines) > 0) and (Lines[0] = '') do
    Lines := Copy(Lines, 1, MaxInt);
  Result := JoinStr(Lines, #10);
end;

function GetFile(O: TPyObj): string;
var
  Module: TPyObj;
begin
  if IsModule(O) then
  begin
    if (not O.Builtin) and (O.FileName <> '') then
      Exit(O.FileName);
    raise TypeErr(Format('%s is a built-in module', [PyRepr(O)]));
  end;
  if IsClass(O) then
  begin
    Module := InspectModule(O.ModuleName);
    if (Module <> nil) and (not Module.Builtin) and (Module.FileName <> '')
    then
      Exit(Module.FileName);
    if O.ModuleName = '__main__' then
      raise EPyOSError.Create('source code not available');
    raise TypeErr(Format('%s is a built-in class', [PyRepr(O)]));
  end;
  if IsMethod(O) then
    O := O.Func;
  if IsFunction(O) then
    O := O.CodeObj;
  if IsCode(O) then
    Exit(O.FileName);
  raise TypeErr(Format('module, class, method, function, traceback, ' +
    'frame, or code object was expected, got %s', [O.TypeName]));
end;

const
  { importlib.machinery.all_suffixes() on Linux }
  ALL_SUFFIXES: array[0..4] of string = ('.py', '.pyc',
    '.cpython-312-x86_64-linux-gnu.so', '.abi3.so', '.so');

function BaseName(const Path: string): string;
var
  I: Integer;
begin
  I := Length(Path);
  while (I >= 1) and (Path[I] <> '/') do
    Dec(I);
  Result := Copy(Path, I + 1, MaxInt);
end;

function GetModuleName(const Path: string; out Found: Boolean): string;
var
  FName: string;
  Order: array[0..4] of Integer;
  I, J, T: Integer;
  Suffix: string;
begin
  FName := BaseName(Path);
  { try longest suffixes first, in case they overlap }
  for I := 0 to 4 do
    Order[I] := I;
  for I := 0 to 3 do
    for J := I + 1 to 4 do
      if (Length(ALL_SUFFIXES[Order[J]]) > Length(ALL_SUFFIXES[Order[I]])) or
        ((Length(ALL_SUFFIXES[Order[J]]) = Length(ALL_SUFFIXES[Order[I]])) and
        (ALL_SUFFIXES[Order[J]] < ALL_SUFFIXES[Order[I]])) then
      begin
        T := Order[I];
        Order[I] := Order[J];
        Order[J] := T;
      end;
  for I := 0 to 4 do
  begin
    Suffix := ALL_SUFFIXES[Order[I]];
    if (Length(FName) >= Length(Suffix)) and
      (Copy(FName, Length(FName) - Length(Suffix) + 1, MaxInt) = Suffix) then
    begin
      Found := True;
      Exit(Copy(FName, 1, Length(FName) - Length(Suffix)));
    end;
  end;
  Found := False;
  Result := '';
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, MaxInt) = Suffix);
end;

{ the module whose source file is FileName (linecache.cache) }
function ModuleOfFile(const FileName: string): TPyObj;
var
  I: Integer;
begin
  for I := 0 to High(Modules.Objs) do
    if (Modules.Objs[I].FileName = FileName) and
      (Length(Modules.Objs[I].Lines) > 0) then
      Exit(Modules.Objs[I]);
  Result := nil;
end;

function GetSourceFile(O: TPyObj): string;
var
  FileName: string;
begin
  FileName := GetFile(O);
  if EndsWith(FileName, '.pyc') then
    FileName := Copy(FileName, 1, Length(FileName) - 4) + '.py'
  else if EndsWith(FileName, '.cpython-312-x86_64-linux-gnu.so') or
    EndsWith(FileName, '.abi3.so') or EndsWith(FileName, '.so') then
    Exit('');
  { return a filename found in the linecache even if it doesn't exist on
    disk }
  if ModuleOfFile(FileName) <> nil then
    Exit(FileName);
  Result := '';
end;

function GetModule(O: TPyObj; const FileName: string): TPyObj;
var
  M: TPyObj;
begin
  if IsModule(O) then
    Exit(O);
  if PyHasAttr(O, '__module__') then
  begin
    M := PyGetAttr(O, '__module__');
    if IsStrObj(M) then
      Exit(InspectModule(M.Value.StringValue));
    Exit(nil);
  end;
  if FileName <> '' then
    Exit(ModuleOfFile(FileName));
  Result := nil;
end;

{ _ClassFinder over the Ast: the line of the class (or its first
  decorator), 0-based, or -1 }
function ClassFinder(const Node: TJsonValue; const QualName: string;
  var Stack: TStringArray): Integer;
var
  T: string;
  Names: TStringArray;
  Vals: TAstNodeArray;
  I, J: Integer;
  Decs: TJsonValue;

  function VisitChildren: Integer;
  var
    K, L: Integer;
  begin
    AstIterFields(Node, Names, Vals);
    for K := 0 to High(Vals) do
      if Vals[K].Kind = jkArray then
      begin
        for L := 0 to High(Vals[K].Items) do
          if AstIsNode(Vals[K].Items[L]) then
          begin
            Result := ClassFinder(Vals[K].Items[L], QualName, Stack);
            if Result >= 0 then
              Exit;
          end;
      end
      else if AstIsNode(Vals[K]) then
      begin
        Result := ClassFinder(Vals[K], QualName, Stack);
        if Result >= 0 then
          Exit;
      end;
    Result := -1;
  end;

begin
  T := AstNodeType(Node);
  if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
  begin
    AddStr(Stack, AstGetField(Node, 'name').StringValue);
    AddStr(Stack, '<locals>');
    Result := VisitChildren;
    SetLength(Stack, Length(Stack) - 2);
    Exit;
  end;
  if T = 'ClassDef' then
  begin
    AddStr(Stack, AstGetField(Node, 'name').StringValue);
    if QualName = JoinStr(Stack, '.') then
    begin
      Decs := AstGetField(Node, 'decorator_list');
      if Length(Decs.Items) > 0 then
        J := JGet(Decs.Items[0], '_lineno').IntValue
      else
        J := JGet(Node, '_lineno').IntValue;
      Exit(J - 1);
    end;
    Result := VisitChildren;
    SetLength(Stack, Length(Stack) - 1);
    Exit;
  end;
  I := 0;
  if I = 0 then ;
  Result := VisitChildren;
end;

function FindSource(O: TPyObj; out LNum: Integer): TStringArray;
var
  FileName, QualName, Source: string;
  Module: TPyObj;
  Lines: TStringArray;
  Tree: TJsonValue;
  Stack: TStringArray;
  M: TReMatch;
  Line: string;
begin
  LNum := 0;
  FileName := GetSourceFile(O);
  if FileName = '' then
  begin
    FileName := GetFile(O);
    { allow filenames in form of "<something>" to pass through }
    if not ((Copy(FileName, 1, 1) = '<') and EndsWith(FileName, '>')) then
      raise EPyOSError.Create('source code not available');
  end;
  Module := GetModule(O, FileName);
  Lines := nil;
  if ModuleOfFile(FileName) <> nil then
    Lines := ModuleOfFile(FileName).Lines
  else if (Module <> nil) and (Module.FileName = FileName) then
    Lines := Module.Lines;
  if Length(Lines) = 0 then
    raise EPyOSError.Create('could not get source code');

  if IsModule(O) then
  begin
    LNum := 0;
    Exit(Lines);
  end;

  if IsClass(O) then
  begin
    QualName := O.QualName;
    Source := JoinStr(Lines, '');
    Tree := AstParse(Source);
    Stack := nil;
    LNum := ClassFinder(Tree, QualName, Stack);
    if LNum >= 0 then
      Exit(Lines);
    raise EPyOSError.Create('could not find class definition');
  end;

  if IsMethod(O) then
    O := O.Func;
  if IsFunction(O) then
    O := O.CodeObj;
  if IsCode(O) then
  begin
    LNum := O.FirstLineno - 1;
    while LNum > 0 do
    begin
      if LNum > High(Lines) then
        raise EPyOSError.Create('lineno is out of bounds');
      Line := Lines[LNum];
      M := ReMatch('^(\s*def\s)|(\s*async\s+def\s)|(.*(?<!\w)lambda(:|\s))' +
        '|^(\s*@)', Line);
      if M <> nil then
      begin
        M.Free;
        Break;
      end;
      LNum := LNum - 1;
    end;
    Exit(Lines);
  end;
  raise EPyOSError.Create('could not find code object');
end;

function GetComments(O: TPyObj; out Found: Boolean): string;
var
  Lines, Comments: TStringArray;
  LNum, Start, EndL, Indent: Integer;
  Comment: string;
begin
  Found := False;
  Result := '';
  try
    Lines := FindSource(O, LNum);
  except
    on EPyOSError do
      Exit;
    on EPyTypeError do
      Exit;
  end;

  if IsModule(O) then
  begin
    { look for a comment block at the top of the file }
    Start := 0;
    if (Length(Lines) > 0) and (Copy(Lines[0], 1, 2) = '#!') then
      Start := 1;
    while (Start < Length(Lines)) and ((Strip(Lines[Start]) = '') or
      (Strip(Lines[Start]) = '#')) do
      Start := Start + 1;
    if (Start < Length(Lines)) and (Copy(Lines[Start], 1, 1) = '#') then
    begin
      Comments := nil;
      EndL := Start;
      while (EndL < Length(Lines)) and (Copy(Lines[EndL], 1, 1) = '#') do
      begin
        AddStr(Comments, ExpandTabs(Lines[EndL]));
        EndL := EndL + 1;
      end;
      Found := True;
      Exit(JoinStr(Comments, ''));
    end;
  end
  { look for a preceding block of comments at the same indentation }
  else if LNum > 0 then
  begin
    Indent := IndentSize(Lines[LNum]);
    EndL := LNum - 1;
    if (EndL >= 0) and (Copy(LStrip(Lines[EndL]), 1, 1) = '#') and
      (IndentSize(Lines[EndL]) = Indent) then
    begin
      Comments := nil;
      AddStr(Comments, LStrip(ExpandTabs(Lines[EndL])));
      if EndL > 0 then
      begin
        EndL := EndL - 1;
        Comment := LStrip(ExpandTabs(Lines[EndL]));
        while (Copy(Comment, 1, 1) = '#') and
          (IndentSize(Lines[EndL]) = Indent) do
        begin
          Insert([Comment], Comments, 0);
          EndL := EndL - 1;
          if EndL < 0 then
            Break;
          Comment := LStrip(ExpandTabs(Lines[EndL]));
        end;
      end;
      while (Length(Comments) > 0) and (Strip(Comments[0]) = '#') do
        Delete(Comments, 0, 1);
      while (Length(Comments) > 0) and
        (Strip(Comments[High(Comments)]) = '#') do
        SetLength(Comments, Length(Comments) - 1);
      Found := True;
      Exit(JoinStr(Comments, ''));
    end;
  end;
end;

type
  EEndOfBlock = class(Exception);

  { BlockFinder: tokeneater detects the end of a code block }
  TBlockFinder = class
  public
    Indent: Integer;
    IsLambda: Boolean;
    Started: Boolean;
    PassLine: Boolean;
    InDecorator: Boolean;
    Last: Integer;
    BodyCol0: Integer; { -1 for None }
    constructor Create;
    procedure TokenEater(TokType: Integer; const Token: string;
      SRow, SCol, ERow, ECol: Integer);
  end;

constructor TBlockFinder.Create;
begin
  inherited Create;
  Indent := 0;
  IsLambda := False;
  Started := False;
  PassLine := False;
  InDecorator := False;
  Last := 1;
  BodyCol0 := -1;
end;

procedure TBlockFinder.TokenEater(TokType: Integer; const Token: string;
  SRow, SCol, ERow, ECol: Integer);
begin
  if (not Started) and (not InDecorator) then
  begin
    { skip any decorators }
    if Token = '@' then
      InDecorator := True
    { look for the first "def", "class" or "lambda" }
    else if (Token = 'def') or (Token = 'class') or (Token = 'lambda') then
    begin
      if Token = 'lambda' then
        IsLambda := True;
      Started := True;
    end;
    PassLine := True; { skip to the end of the line }
  end
  else if TokType = TOKEN_NEWLINE then
  begin
    PassLine := False; { stop skipping when a NEWLINE is seen }
    Last := SRow;
    if IsLambda then { lambdas always end at the first NEWLINE }
      raise EEndOfBlock.Create('');
    { hitting a NEWLINE when in a decorator without args ends the
      decorator }
    if InDecorator then
      InDecorator := False;
  end
  else if PassLine then
  begin
  end
  else if TokType = TOKEN_INDENT then
  begin
    if (BodyCol0 = -1) and Started then
      BodyCol0 := ECol;
    Indent := Indent + 1;
    PassLine := True;
  end
  else if TokType = TOKEN_DEDENT then
  begin
    Indent := Indent - 1;
    { the end of matching indent/dedent pairs end a block }
    if Indent <= 0 then
      raise EEndOfBlock.Create('');
  end
  else if TokType = TOKEN_COMMENT then
  begin
    if (BodyCol0 <> -1) and (SCol >= BodyCol0) then
      { include comments if indented at least as much as the block }
      Last := SRow;
  end
  else if (Indent = 0) and (TokType <> TOKEN_COMMENT) and
    (TokType <> TOKEN_NL) then
    { any other token on the same indentation level end the previous
      block as well, except the pseudo-tokens COMMENT and NL }
    raise EEndOfBlock.Create('');
  if ERow = 0 then ;
end;

function GetBlock(const Lines: TStringArray): TStringArray;
var
  BlockFinder: TBlockFinder;
  Tokens: TTokenizer;
  T: TTokenInfo;
begin
  BlockFinder := TBlockFinder.Create;
  Tokens := TTokenizer.Create(Lines);
  try
    try
      while Tokens.Next(T) do
        BlockFinder.TokenEater(T.TokType, T.Str, T.StartRow, T.StartCol,
          T.EndRow, T.EndCol);
    except
      on EEndOfBlock do ;
      on EIndentationError do ;
      { TabError is a subclass of IndentationError in Python }
      on ETabError do ;
      { a SyntaxError of the tokenizer comes as TokenError, which is not
        caught (CPython 3.12) }
    end;
    Result := Copy(Lines, 0, BlockFinder.Last);
  finally
    Tokens.Free;
    BlockFinder.Free;
  end;
end;

function GetSourceLines(O: TPyObj; out LNum: Integer): TStringArray;
var
  Lines: TStringArray;
begin
  O := Unwrap(O);
  Lines := FindSource(O, LNum);
  if IsModule(O) then
  begin
    LNum := 0;
    Exit(Lines);
  end;
  Result := GetBlock(Copy(Lines, LNum, MaxInt));
  LNum := LNum + 1;
end;

function GetSource(O: TPyObj): string;
var
  LNum: Integer;
begin
  Result := JoinStr(GetSourceLines(O, LNum), '');
end;

{ --------------------------------------------------- class tree extraction }

function SortedByModuleName(const Classes: TPyObjArray): TPyObjArray;
var
  I, J: Integer;
  T: TPyObj;
begin
  Result := Copy(Classes);
  { list.sort is stable: insertion sort }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and ((Result[J].ModuleName > T.ModuleName) or
      ((Result[J].ModuleName = T.ModuleName) and
      (Result[J].Name > T.Name))) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

type
  TChildren = record
    Parents: TPyObjArray;
    Kids: array of TPyObjArray;
  end;

function ChildIndex(const C: TChildren; P: TPyObj): Integer;
var
  I: Integer;
begin
  for I := 0 to High(C.Parents) do
    if C.Parents[I] = P then
      Exit(I);
  Result := -1;
end;

function WalkTree(const AClasses: TPyObjArray; const Children: TChildren):
  string;
var
  Classes: TPyObjArray;
  Parts: TStringArray;
  I, K: Integer;
begin
  Parts := nil;
  Classes := SortedByModuleName(AClasses);
  for I := 0 to High(Classes) do
  begin
    AddStr(Parts, '(' + PyRepr(Classes[I]) + ', ' +
      PyRepr(PyTupleOf(Classes[I].Bases)) + ')');
    K := ChildIndex(Children, Classes[I]);
    if K >= 0 then
      AddStr(Parts, WalkTree(Children.Kids[K], Children));
  end;
  Result := '[' + JoinStr(Parts, ', ') + ']';
end;

function GetClassTree(const Classes: TPyObjArray; Unique: Boolean): string;
var
  Children: TChildren;
  Roots: TPyObjArray;
  I, J, K: Integer;
  C, Parent: TPyObj;
begin
  Children.Parents := nil;
  Children.Kids := nil;
  Roots := nil;
  for I := 0 to High(Classes) do
  begin
    C := Classes[I];
    if Length(C.Bases) > 0 then
    begin
      for J := 0 to High(C.Bases) do
      begin
        Parent := C.Bases[J];
        K := ChildIndex(Children, Parent);
        if K < 0 then
        begin
          AddObj(Children.Parents, Parent);
          SetLength(Children.Kids, Length(Children.Kids) + 1);
          K := High(Children.Kids);
        end;
        if not InObjs(Children.Kids[K], C) then
          AddObj(Children.Kids[K], C);
        if Unique and InObjs(Classes, Parent) then
          Break;
      end;
    end
    else if not InObjs(Roots, C) then
      AddObj(Roots, C);
  end;
  for I := 0 to High(Children.Parents) do
    if not InObjs(Classes, Children.Parents[I]) then
      AddObj(Roots, Children.Parents[I]);
  Result := WalkTree(Roots, Children);
end;

{ ------------------------------------------------ argument list extraction }

function SignatureFromCallable(Obj: TPyObj; FollowWrapperChains,
  SkipBoundArg, EvalStr: Boolean): TSignature; forward;

function GetFullArgSpec(Func: TPyObj): TFullArgSpec;
var
  Sig: TSignature;
  PosOnlyArgs, Args: TStringArray;
  Defaults: TPyObjArray;
  KwDefaults, Annotations: TPyNamespace;
  I: Integer;
  P: TParameter;
begin
  try
    Sig := SignatureFromCallable(Func, False, False, False);
  except
    on E: Exception do
      raise TypeErr('unsupported callable');
  end;
  Result.VarArgs := '';
  Result.VarKw := '';
  PosOnlyArgs := nil;
  Args := nil;
  Result.KwOnlyArgs := nil;
  Annotations := Default(TPyNamespace);
  Defaults := nil;
  KwDefaults := Default(TPyNamespace);
  if Sig.ReturnAnnotation <> nil then
    NsSet(Annotations, 'return', Sig.ReturnAnnotation);
  for I := 0 to High(Sig.Parameters) do
  begin
    P := Sig.Parameters[I];
    case P.Kind of
      pkPositionalOnly:
        begin
          AddStr(PosOnlyArgs, P.Name);
          if P.Default <> nil then
            AddObj(Defaults, P.Default);
        end;
      pkPositionalOrKeyword:
        begin
          AddStr(Args, P.Name);
          if P.Default <> nil then
            AddObj(Defaults, P.Default);
        end;
      pkVarPositional: Result.VarArgs := P.Name;
      pkKeywordOnly:
        begin
          AddStr(Result.KwOnlyArgs, P.Name);
          if P.Default <> nil then
            NsSet(KwDefaults, P.Name, P.Default);
        end;
      pkVarKeyword: Result.VarKw := P.Name;
    end;
    if P.Annotation <> nil then
      NsSet(Annotations, P.Name, P.Annotation);
  end;
  if Length(KwDefaults.Names) = 0 then
    Result.KwOnlyDefaults := nil
  else
    Result.KwOnlyDefaults := PyDictOf(KwDefaults);
  if Length(Defaults) = 0 then
    Result.Defaults := nil
  else
    Result.Defaults := PyTupleOf(Defaults);
  Result.Args := Concat(PosOnlyArgs, Args);
  Result.Annotations := PyDictOf(Annotations);
end;

function StrListRepr(const A: TStringArray): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(A) do
    AddStr(Parts, PythonReprStr(A[I]));
  Result := '[' + JoinStr(Parts, ', ') + ']';
end;

function NameOrNone(const S: string): string;
begin
  if S = '' then
    Result := 'None'
  else
    Result := PythonReprStr(S);
end;

function FullArgSpecRepr(const Spec: TFullArgSpec): string;
begin
  Result := Format('FullArgSpec(args=%s, varargs=%s, varkw=%s, ' +
    'defaults=%s, kwonlyargs=%s, kwonlydefaults=%s, annotations=%s)',
    [StrListRepr(Spec.Args), NameOrNone(Spec.VarArgs),
    NameOrNone(Spec.VarKw), PyRepr(Spec.Defaults),
    StrListRepr(Spec.KwOnlyArgs), PyRepr(Spec.KwOnlyDefaults),
    PyRepr(Spec.Annotations)]);
end;

function FormatAnnotation(Annotation: TPyObj;
  const BaseModule: string): string;
var
  Text: string;
begin
  if (Annotation.Kind = okTyping) and (Annotation.ModuleName = 'typing') then
  begin
    { re.sub(r'[\w\.]+', text.removeprefix('typing.'), repr(annotation)) }
    Text := PyRepr(Annotation);
    Result := ReSub('(?:typing\.)?([\w\.]+)', '\1', Text);
    Exit;
  end;
  if Annotation.Kind = okGenericAlias then
    Exit(Annotation.Text);
  if IsClass(Annotation) then
  begin
    if (Annotation.ModuleName = 'builtins') or
      (Annotation.ModuleName = BaseModule) then
      Exit(Annotation.QualName);
    Exit(Annotation.ModuleName + '.' + Annotation.QualName);
  end;
  Result := PyRepr(Annotation);
end;

function FormatAnnotationRelativeTo(Obj, Annotation: TPyObj): string;
var
  Module: TPyObj;
  M: string;
begin
  Module := PyGetAttrDef(Obj, '__module__', nil);
  M := '';
  if IsStrObj(Module) then
    M := Module.Value.StringValue;
  Result := FormatAnnotation(Annotation, M);
end;

procedure MissingArguments(const FName: string; const ArgNames: TStringArray;
  Pos: Boolean; const Values: TPyNamespace);
var
  Names: TStringArray;
  I, Missing: Integer;
  S, Tail, Kind, Plural: string;
begin
  Names := nil;
  for I := 0 to High(ArgNames) do
    if NsIndex(Values, ArgNames[I]) < 0 then
      AddStr(Names, PythonReprStr(ArgNames[I]));
  Missing := Length(Names);
  if Missing = 1 then
    S := Names[0]
  else if Missing = 2 then
    S := Names[0] + ' and ' + Names[1]
  else
  begin
    Tail := Format(', %s and %s', [Names[High(Names) - 1],
      Names[High(Names)]]);
    SetLength(Names, Length(Names) - 2);
    S := JoinStr(Names, ', ') + Tail;
  end;
  if Pos then
    Kind := 'positional'
  else
    Kind := 'keyword-only';
  if Missing = 1 then
    Plural := ''
  else
    Plural := 's';
  raise TypeErr(Format('%s() missing %d required %s argument%s: %s',
    [FName, Missing, Kind, Plural, S]));
end;

procedure TooMany(const FName: string; const Args, KwOnly: TStringArray;
  const VarArgs: string; DefCount, Given: Integer;
  const Values: TPyNamespace);
var
  AtLeast, KwOnlyGiven, I: Integer;
  Plural: Boolean;
  Sig, KwOnlySig, S1, S2, S3, Was: string;
begin
  AtLeast := Length(Args) - DefCount;
  KwOnlyGiven := 0;
  for I := 0 to High(KwOnly) do
    if NsIndex(Values, KwOnly[I]) >= 0 then
      Inc(KwOnlyGiven);
  if VarArgs <> '' then
  begin
    Plural := AtLeast <> 1;
    Sig := Format('at least %d', [AtLeast]);
  end
  else if DefCount > 0 then
  begin
    Plural := True;
    Sig := Format('from %d to %d', [AtLeast, Length(Args)]);
  end
  else
  begin
    Plural := Length(Args) <> 1;
    Sig := IntToStr(Length(Args));
  end;
  KwOnlySig := '';
  if KwOnlyGiven > 0 then
  begin
    if Given <> 1 then
      S1 := 's'
    else
      S1 := '';
    if KwOnlyGiven <> 1 then
      S2 := 's'
    else
      S2 := '';
    KwOnlySig := Format(' positional argument%s (and %d keyword-only ' +
      'argument%s)', [S1, KwOnlyGiven, S2]);
  end;
  if Plural then
    S3 := 's'
  else
    S3 := '';
  if (Given = 1) and (KwOnlyGiven = 0) then
    Was := 'was'
  else
    Was := 'were';
  raise TypeErr(Format('%s() takes %s positional argument%s but %d%s %s given',
    [FName, Sig, S3, Given, KwOnlySig, Was]));
end;

function GetCallArgs(Func: TPyObj; const Positional: TPyObjArray;
  const Named: TPyNamespace): TPyObj;
var
  Spec: TFullArgSpec;
  Args, KwOnlyArgs, PossibleKwargs, Req: TStringArray;
  VarArgs, VarKw, FName, Kw: string;
  Arg2Value, VarKwDict: TPyNamespace;
  Pos: TPyObjArray;
  NumPos, NumArgs, NumDefaults, N, I, Missing: Integer;
  V, D: TPyObj;
begin
  Spec := GetFullArgSpec(Func);
  Args := Spec.Args;
  VarArgs := Spec.VarArgs;
  VarKw := Spec.VarKw;
  KwOnlyArgs := Spec.KwOnlyArgs;
  FName := PyGetAttr(Func, '__name__').Value.StringValue;
  Arg2Value := Default(TPyNamespace);
  VarKwDict := Default(TPyNamespace);
  Pos := Copy(Positional);
  if IsMethod(Func) and not IsNone(Func.SelfObj) then
    { implicit 'self' (or 'cls' for classmethods) argument }
    Insert([Func.SelfObj], Pos, 0);
  NumPos := Length(Pos);
  NumArgs := Length(Args);
  NumDefaults := 0;
  if Spec.Defaults <> nil then
    NumDefaults := Length(Spec.Defaults.Items);
  N := NumPos;
  if NumArgs < N then
    N := NumArgs;
  for I := 0 to N - 1 do
    NsSet(Arg2Value, Args[I], Pos[I]);
  if VarArgs <> '' then
    NsSet(Arg2Value, VarArgs, PyTupleOf(Copy(Pos, N, MaxInt)));
  PossibleKwargs := Concat(Args, KwOnlyArgs);
  if VarKw <> '' then
    NsSet(Arg2Value, VarKw, nil);
  for I := 0 to High(Named.Names) do
  begin
    Kw := Named.Names[I];
    V := Named.Objs[I];
    if not InStrs(PossibleKwargs, Kw) then
    begin
      if VarKw = '' then
        raise TypeErr(Format('%s() got an unexpected keyword argument %s',
          [FName, PythonReprStr(Kw)]));
      NsSet(VarKwDict, Kw, V);
      Continue;
    end;
    if NsIndex(Arg2Value, Kw) >= 0 then
      raise TypeErr(Format('%s() got multiple values for argument %s',
        [FName, PythonReprStr(Kw)]));
    NsSet(Arg2Value, Kw, V);
  end;
  if VarKw <> '' then
    NsSet(Arg2Value, VarKw, PyDictOf(VarKwDict));
  if (NumPos > NumArgs) and (VarArgs = '') then
    TooMany(FName, Args, KwOnlyArgs, VarArgs, NumDefaults, NumPos,
      Arg2Value);
  if NumPos < NumArgs then
  begin
    Req := Copy(Args, 0, NumArgs - NumDefaults);
    for I := 0 to High(Req) do
      if NsIndex(Arg2Value, Req[I]) < 0 then
        MissingArguments(FName, Req, True, Arg2Value);
    for I := 0 to NumDefaults - 1 do
      if NsIndex(Arg2Value, Args[NumArgs - NumDefaults + I]) < 0 then
        NsSet(Arg2Value, Args[NumArgs - NumDefaults + I],
          Spec.Defaults.Items[I]);
  end;
  Missing := 0;
  for I := 0 to High(KwOnlyArgs) do
    if NsIndex(Arg2Value, KwOnlyArgs[I]) < 0 then
    begin
      if (Spec.KwOnlyDefaults <> nil) and
        NsFind(Spec.KwOnlyDefaults.Dict, KwOnlyArgs[I], D) then
        NsSet(Arg2Value, KwOnlyArgs[I], D)
      else
        Missing := Missing + 1;
    end;
  if Missing > 0 then
    MissingArguments(FName, KwOnlyArgs, False, Arg2Value);
  Result := PyDictOf(Arg2Value);
end;

{ ---- the evaluator of the model (module loading, eval of annotations) ---- }

type
  TScope = record
    Local: TPyObj;   { a class, or an okDict of a function's locals; nil }
    Globals: TPyObj; { the module }
  end;

function EvalNode(const Node: TJsonValue; const Scope: TScope): TPyObj;
  forward;

function LookupName(const Name: string; const Scope: TScope): TPyObj;
begin
  if (Scope.Local <> nil) and NsFind(Scope.Local.Dict, Name, Result) then
    Exit;
  if (Scope.Globals <> nil) and NsFind(Scope.Globals.Dict, Name, Result) then
    Exit;
  if NsFind(InspectBuiltins.Dict, Name, Result) then
    Exit;
  if Name = 'None' then
    Exit(PyNone);
  raise EInspectError.CreateFmt('name ''%s'' is not defined', [Name]);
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
  Result := PyRepr(O);
end;

function NewTyping(const Text: string): TPyObj;
begin
  Result := NewObj(okTyping);
  Result.Name := '_GenericAlias';
  Result.ModuleName := 'typing';
  Result.Text := Text;
end;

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
    if Base.Name = 'Optional' then
      Exit(NewTyping('typing.Optional[' + TypeRepr(Args[0]) + ']'));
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
    Exit(NewTyping(Base.Text + '[' + JoinStr(Parts, ', ') + ']'));
  end;
  if IsClass(Base) and Base.Builtin then
  begin
    for I := 0 to High(Args) do
      AddStr(Parts, TypeRepr(Args[I]));
    Result := NewObj(okGenericAlias);
    Result.ModuleName := 'builtins';
    Result.Text := Base.Name + '[' + JoinStr(Parts, ', ') + ']';
    Exit;
  end;
  raise EInspectError.CreateFmt('the model cannot subscript %s',
    [PyRepr(Base)]);
end;

function EvalList(const Items: TJsonValue; const Scope: TScope):
  TPyObjArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Items.Items) do
    AddObj(Result, EvalNode(Items.Items[I], Scope));
end;

function MakeFunctionObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string; Nested: Boolean): TPyObj; forward;

function EvalCall(const Node: TJsonValue; const Scope: TScope): TPyObj;
var
  F: TPyObj;
  Args: TPyObjArray;
  Kws: TJsonValue;
  I: Integer;
begin
  F := EvalNode(AstGetField(Node, 'func'), Scope);
  Args := EvalList(AstGetField(Node, 'args'), Scope);
  Kws := AstGetField(Node, 'keywords');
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
      Result.Keywords := Result.Func.Keywords;
      Result.Keywords.Names := Copy(Result.Keywords.Names);
      Result.Keywords.Objs := Copy(Result.Keywords.Objs);
      Result.Func := Result.Func.Func;
    end;
    for I := 0 to High(Kws.Items) do
      NsSet(Result.Keywords, AstGetField(Kws.Items[I], 'arg').StringValue,
        EvalNode(AstGetField(Kws.Items[I], 'value'), Scope));
    Exit;
  end;
  if (F.Kind = okWraps) and (F.Name = 'wraps') then
  begin
    Result := NewObj(okWraps);
    Result.Name := 'wraps()';
    Result.Func := Args[0];
    Exit;
  end;
  raise EInspectError.CreateFmt('the model cannot call %s', [PyRepr(F)]);
end;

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
    Exit(PyGetAttr(EvalNode(AstGetField(Node, 'value'), Scope),
      AstGetField(Node, 'attr').StringValue));
  if T = 'Lambda' then
    Exit(MakeFunctionObj(Node, Scope, '', False));
  if T = 'Call' then
    Exit(EvalCall(Node, Scope));
  if T = 'Subscript' then
  begin
    L := EvalNode(AstGetField(Node, 'value'), Scope);
    Sl := EvalNode(AstGetField(Node, 'slice'), Scope);
    if Sl.Kind = okTuple then
      Items := Sl.Items
    else if (Sl.Kind = okData) and IsPyTuple(Sl.Value) then
    begin
      Items := nil;
      for V in Sl.Value.Items do
        AddObj(Items, PyData(V));
    end
    else
      Items := TPyObjArray.Create(Sl);
    Exit(Subscript(L, Items));
  end;
  if (T = 'BinOp') and (AstNodeType(AstGetField(Node, 'op')) = 'BitOr') then
  begin
    L := EvalNode(AstGetField(Node, 'left'), Scope);
    R := EvalNode(AstGetField(Node, 'right'), Scope);
    if (L.Kind = okTyping) or (R.Kind = okTyping) then
      Exit(Subscript(PyGetAttr(InspectModule('typing'), 'Union'),
        TPyObjArray.Create(L, R)));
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
    try
      Exit(PyData(AstLiteralEvalNode(Node)));
    except
      on Exception do ;
    end;
    Result := PyTupleOf(EvalList(AstGetField(Node, 'elts'), Scope));
    Exit;
  end;
  try
    V := AstLiteralEvalNode(Node);
  except
    on E: Exception do
      raise EInspectError.CreateFmt('the model cannot evaluate %s',
        [AstUnparse(Node)]);
  end;
  Result := PyData(V);
end;

{ the Ast of a string annotation, evaluated }
function EvalString(const S: string; const Scope: TScope): TPyObj;
var
  Tree: TJsonValue;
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
  if (T = 'Yield') or (T = 'YieldFrom') then
    Exit(True);
  if (not Top) and ((T = 'FunctionDef') or (T = 'AsyncFunctionDef') or
    (T = 'Lambda') or (T = 'ClassDef')) then
    Exit(False);
  AstIterFields(Node, Names, Vals);
  for I := 0 to High(Vals) do
  begin
    if Top and ((Names[I] = 'decorator_list') or (Names[I] = 'args') or
      (Names[I] = 'returns')) then
      Continue;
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

function DocstringOf(const Body: TJsonValue): TPyObj;
var
  First, V: TJsonValue;
begin
  Result := nil;
  if (Body.Kind <> jkArray) or (Length(Body.Items) = 0) then
    Exit;
  First := Body.Items[0];
  if AstNodeType(First) <> 'Expr' then
    Exit;
  V := AstGetField(First, 'value');
  if (AstNodeType(V) = 'Constant') and
    (AstGetField(V, 'value').Kind = jkString) and
    ((JGet(V, '_ckind').StringValue = '') or
    (JGet(V, '_ckind').StringValue = 'u')) then
    Result := PyStr(AstGetField(V, 'value').StringValue);
end;

function ArgName(const A: TJsonValue): string;
begin
  Result := AstGetField(A, 'arg').StringValue;
end;

function EvalAnnotation(const A: TJsonValue; const Scope: TScope): TPyObj;
begin
  Result := EvalNode(A, Scope);
end;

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

  procedure Ann(const ArgNode: TJsonValue);
  var
    AnnNode: TJsonValue;
  begin
    AnnNode := AstGetField(ArgNode, 'annotation');
    if AnnNode.Kind <> jkNull then
      NsSet(Anns, ArgName(ArgNode), EvalAnnotation(AnnNode, Scope));
  end;

begin
  T := AstNodeType(Node);
  IsAsync := T = 'AsyncFunctionDef';
  IsLambda := T = 'Lambda';
  F := NewObj(okFunction);
  F.Node := Node;
  if IsLambda then
    F.Name := '<lambda>'
  else
    F.Name := AstGetField(Node, 'name').StringValue;
  F.QualName := QualPrefix + F.Name;
  F.ModuleName := Scope.Globals.Name;
  Code := NewObj(okCode);
  F.CodeObj := Code;
  Code.Name := F.Name;
  Code.QualName := F.QualName;
  Code.FileName := Scope.Globals.FileName;
  Code.FirstLineno := JGet(Node, '_lineno').IntValue;
  if not IsLambda then
  begin
    Decs := AstGetField(Node, 'decorator_list');
    if Length(Decs.Items) > 0 then
      Code.FirstLineno := JGet(Decs.Items[0], '_lineno').IntValue;
  end;
  Args := AstGetField(Node, 'args');
  Code.VarNames := nil;
  A := AstGetField(Args, 'posonlyargs');
  Code.PosOnlyCount := Length(A.Items);
  for I := 0 to High(A.Items) do
    AddStr(Code.VarNames, ArgName(A.Items[I]));
  A := AstGetField(Args, 'args');
  for I := 0 to High(A.Items) do
    AddStr(Code.VarNames, ArgName(A.Items[I]));
  Code.ArgCount := Length(Code.VarNames);
  KwOnly := AstGetField(Args, 'kwonlyargs');
  Code.KwOnlyCount := Length(KwOnly.Items);
  for I := 0 to High(KwOnly.Items) do
    AddStr(Code.VarNames, ArgName(KwOnly.Items[I]));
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
  if IsLambda then
    Gen := HasYield(Body, False)
  else
    Gen := HasYield(Node, True);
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
  KwDefs := Default(TPyNamespace);
  KwDefaultsNode := AstGetField(Args, 'kw_defaults');
  for I := 0 to High(KwOnly.Items) do
    if KwDefaultsNode.Items[I].Kind <> jkNull then
      NsSet(KwDefs, ArgName(KwOnly.Items[I]),
        EvalNode(KwDefaultsNode.Items[I], Scope));
  if Length(KwDefs.Names) > 0 then
    F.KwDefaults := PyDictOf(KwDefs);
  { annotations, in the order of the compiler }
  Anns := Default(TPyNamespace);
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
    if AstGetField(Node, 'returns').Kind <> jkNull then
      NsSet(Anns, 'return', EvalAnnotation(AstGetField(Node, 'returns'),
        Scope));
    F.Doc := DocstringOf(Body);
  end;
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
  Params := AstGetField(AstGetField(D.Node, 'args'), 'args');
  if Length(Params.Items) <> 1 then
    raise EInspectError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
  Frame := NewObj(okDict);
  NsSet(Frame.Dict, ArgName(Params.Items[0]), Arg);
  Scope.Local := Frame;
  Scope.Globals := InspectModule(D.ModuleName);
  Body := AstGetField(D.Node, 'body');
  RetName := '';
  for I := 0 to High(Body.Items) do
  begin
    S := Body.Items[I];
    T := AstNodeType(S);
    if (I = 0) and (T = 'Expr') and (DocstringOf(Body) <> nil) then
      Continue;
    if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
    begin
      Inner := S;
      Fn := MakeFunctionObj(Inner, Scope, D.QualName + '.<locals>.', True);
      Decs := AstGetField(Inner, 'decorator_list');
      Decorated := nil;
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
      raise EInspectError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
  end;
  if not NsFind(Frame.Dict, RetName, Result) then
    raise EInspectError.CreateFmt('the model cannot call %s', [PyRepr(D)]);
end;

{ functools.update_wrapper }
procedure UpdateWrapper(Wrapper, Wrapped: TPyObj);
var
  V: TPyObj;
  I: Integer;
begin
  if Wrapped.Kind = okFunction then
  begin
    Wrapper.ModuleName := Wrapped.ModuleName;
    Wrapper.Name := Wrapped.Name;
    Wrapper.QualName := Wrapped.QualName;
    Wrapper.Doc := Wrapped.Doc;
    Wrapper.Annotations := Wrapped.Annotations;
    for I := 0 to High(Wrapped.Dict.Names) do
      NsSet(Wrapper.Dict, Wrapped.Dict.Names[I], Wrapped.Dict.Objs[I]);
  end
  else
  begin
    V := PyGetAttrDef(Wrapped, '__doc__', nil);
    Wrapper.Doc := V;
  end;
  NsSet(Wrapper.Dict, '__wrapped__', Wrapped);
end;

function ApplyDecorator(Dec, F: TPyObj; const Scope: TScope): TPyObj;
var
  R: TPyObj;
begin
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
  if (Dec.Kind = okWraps) and (Dec.Name = 'abstractmethod') then
  begin
    F.IsAbstractMethod := True;
    Exit(F);
  end;
  if (Dec.Kind = okWraps) and (Dec.Name = 'wraps()') then
  begin
    UpdateWrapper(F, Dec.Func);
    Exit(F);
  end;
  if IsFunction(Dec) and (Dec.Node.Kind <> jkNull) then
    Exit(CallUserDecorator(Dec, F));
  if Scope.Globals = nil then ;
  raise EInspectError.CreateFmt('the model cannot apply the decorator %s',
    [PyRepr(Dec)]);
end;

procedure ExecBody(const Body: TJsonValue; const Scope: TScope;
  Target: TPyObj; const QualPrefix: string); forward;

function IsAbstractValue(V: TPyObj): Boolean;
begin
  case V.Kind of
    okFunction: Result := V.IsAbstractMethod;
    okStaticMethod, okClassMethod, okProperty:
      Result := V.Func.IsAbstractMethod;
  else
    Result := False;
  end;
end;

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

function MakeClassObj(const Node: TJsonValue; const Scope: TScope;
  const QualPrefix: string): TPyObj;
var
  C, Meta, V, B: TPyObj;
  Bases: TPyObjArray;
  Kws: TJsonValue;
  I, J: Integer;
  Inner: TScope;
  Decs: TJsonValue;
begin
  C := NewObj(okClass);
  C.Name := AstGetField(Node, 'name').StringValue;
  C.QualName := QualPrefix + C.Name;
  C.ModuleName := Scope.Globals.Name;
  Bases := EvalList(AstGetField(Node, 'bases'), Scope);
  if Length(Bases) = 0 then
    Bases := TPyObjArray.Create(ObjectCls);
  C.Bases := Bases;
  Meta := nil;
  Kws := AstGetField(Node, 'keywords');
  for I := 0 to High(Kws.Items) do
    if AstGetField(Kws.Items[I], 'arg').StringValue = 'metaclass' then
      Meta := EvalNode(AstGetField(Kws.Items[I], 'value'), Scope);
  if Meta = nil then
    for I := 0 to High(Bases) do
    begin
      { the most derived metaclass }
      B := Bases[I].MetaClass;
      if (B <> nil) and ((Meta = nil) or InObjs(ComputeMro(B), Meta)) then
        Meta := B;
    end;
  if Meta = TypeCls then
    Meta := nil;
  C.MetaClass := Meta;
  C.Doc := DocstringOf(AstGetField(Node, 'body'));
  ComputeMro(C);
  Inner.Local := C;
  Inner.Globals := Scope.Globals;
  NsSet(C.Dict, '__module__', PyStr(C.ModuleName));
  NsSet(C.Dict, '__qualname__', PyStr(C.QualName));
  ExecBody(AstGetField(Node, 'body'), Inner, C, C.QualName + '.');
  NsDelete(C.Dict, '__module__');
  NsDelete(C.Dict, '__qualname__');
  { ABCMeta.__new__: the abstract methods }
  if IsABCMeta(Meta) then
  begin
    C.HasAbstractMethods := True;
    C.AbstractMethods := nil;
    for I := 0 to High(C.Dict.Names) do
      if IsAbstractValue(C.Dict.Objs[I]) then
        AddStr(C.AbstractMethods, C.Dict.Names[I]);
    for I := 0 to High(Bases) do
      if Bases[I].HasAbstractMethods then
        for J := 0 to High(Bases[I].AbstractMethods) do
          if MroLookup(C, Bases[I].AbstractMethods[J], V) and
            IsAbstractValue(V) and not
            InStrs(C.AbstractMethods, Bases[I].AbstractMethods[J]) then
            AddStr(C.AbstractMethods, Bases[I].AbstractMethods[J]);
  end;
  Decs := AstGetField(Node, 'decorator_list');
  if Length(Decs.Items) > 0 then
    raise EInspectError.Create('the model cannot apply class decorators');
  Result := C;
end;

procedure ImportNames(const S: TJsonValue; Target: TPyObj);
var
  T, ModName, AsName, Name: string;
  Names: TJsonValue;
  I: Integer;
  M, V: TPyObj;
begin
  T := AstNodeType(S);
  Names := AstGetField(S, 'names');
  if T = 'Import' then
  begin
    for I := 0 to High(Names.Items) do
    begin
      ModName := AstGetField(Names.Items[I], 'name').StringValue;
      AsName := AstGetField(Names.Items[I], 'asname').StringValue;
      M := InspectModule(ModName);
      if M = nil then
        raise EInspectError.CreateFmt('the model has no module %s',
          [ModName]);
      if AsName = '' then
        AsName := ModName;
      NsSet(Target.Dict, AsName, M);
    end;
    Exit;
  end;
  ModName := AstGetField(S, 'module').StringValue;
  M := InspectModule(ModName);
  if M = nil then
    raise EInspectError.CreateFmt('the model has no module %s', [ModName]);
  for I := 0 to High(Names.Items) do
  begin
    Name := AstGetField(Names.Items[I], 'name').StringValue;
    AsName := AstGetField(Names.Items[I], 'asname').StringValue;
    if AsName = '' then
      AsName := Name;
    V := PyGetAttr(M, Name);
    NsSet(Target.Dict, AsName, V);
  end;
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
  for I := 0 to High(Body.Items) do
  begin
    S := Body.Items[I];
    T := AstNodeType(S);
    if (T = 'FunctionDef') or (T = 'AsyncFunctionDef') then
    begin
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
      V := EvalNode(AstGetField(S, 'value'), Scope);
      Targets := AstGetField(S, 'targets');
      for J := 0 to High(Targets.Items) do
        if AstNodeType(Targets.Items[J]) = 'Name' then
          NsSet(Target.Dict, AstGetField(Targets.Items[J], 'id').StringValue,
            V)
        else
          raise EInspectError.Create('the model assigns to names only');
    end
    else if T = 'AnnAssign' then
    begin
      if AstNodeType(AstGetField(S, 'target')) <> 'Name' then
        raise EInspectError.Create('the model assigns to names only');
      if not NsFind(Target.Dict, '__annotations__', AnnDict) then
      begin
        AnnDict := NewObj(okDict);
        NsSet(Target.Dict, '__annotations__', AnnDict);
      end;
      NsSet(AnnDict.Dict, AstGetField(AstGetField(S, 'target'), 'id')
        .StringValue, EvalNode(AstGetField(S, 'annotation'), Scope));
      if AstGetField(S, 'value').Kind <> jkNull then
        NsSet(Target.Dict, AstGetField(AstGetField(S, 'target'), 'id')
          .StringValue, EvalNode(AstGetField(S, 'value'), Scope));
    end
    else if (T = 'Import') or (T = 'ImportFrom') then
      ImportNames(S, Target)
    else if T = 'If' then
    begin
      Test := AstGetField(S, 'test');
      try
        TestVal := AstLiteralEvalNode(Test);
      except
        on Exception do
          raise EInspectError.Create('the model needs a constant if test');
      end;
      case TestVal.Kind of
        jkNull: Truth := False;
        jkBool: Truth := TestVal.BoolValue;
        jkNumber: Truth := TestVal.NumberValue <> 0;
        jkString: Truth := TestVal.StringValue <> '';
        jkArray: Truth := Length(TestVal.Items) > 0;
      else
        Truth := True;
      end;
      if Truth then
        ExecBody(AstGetField(S, 'body'), Scope, Target, QualPrefix)
      else
        ExecBody(AstGetField(S, 'orelse'), Scope, Target, QualPrefix);
    end
    else if (T = 'Expr') or (T = 'Pass') then
    begin
      { a docstring or an expression statement: not run }
    end
    else
      raise EInspectError.CreateFmt('the model does not run %s statements',
        [T]);
  end;
end;

function InspectLoadModule(const Name, FileName, Source: string): TPyObj;
var
  M: TPyObj;
  Tree: TJsonValue;
  Scope: TScope;
begin
  InspectBuiltins;
  M := NewObj(okModule);
  M.Name := Name;
  M.FileName := FileName;
  M.Lines := SourceLinesOf(Source);
  Tree := AstParse(Source);
  M.Doc := DocstringOf(AstGetField(Tree, 'body'));
  NsSet(Modules, Name, M);
  Scope.Local := nil;
  Scope.Globals := M;
  ExecBody(AstGetField(Tree, 'body'), Scope, M, '');
  Result := M;
end;

function PyEval(const Source: string; Module: TPyObj): TPyObj;
var
  Scope: TScope;
begin
  InspectBuiltins;
  Scope.Local := nil;
  Scope.Globals := Module;
  Result := EvalString(Source, Scope);
end;

function GetAnnotations(Obj: TPyObj; EvalStr: Boolean): TPyObj;
var
  Ann, Uw, ObjGlobals, ObjLocals: TPyObj;
  Res: TPyNamespace;
  I: Integer;
  Scope: TScope;
  V: TPyObj;
begin
  ObjLocals := nil;
  ObjGlobals := nil;
  Uw := nil;
  if IsClass(Obj) then
  begin
    if not NsFind(Obj.Dict, '__annotations__', Ann) then
      Ann := nil;
    ObjGlobals := InspectModule(Obj.ModuleName);
    ObjLocals := Obj;
    Uw := Obj;
  end
  else if IsModule(Obj) then
  begin
    if not NsFind(Obj.Dict, '__annotations__', Ann) then
      Ann := NewObj(okDict);
    ObjGlobals := Obj;
  end
  else if PyCallable(Obj) then
  begin
    Ann := PyGetAttrDef(Obj, '__annotations__', nil);
    if Obj.Kind = okFunction then
      ObjGlobals := InspectModule(Obj.ModuleName);
    Uw := Obj;
  end
  else
    raise TypeErr(Format('%s is not a module, class, or callable.',
      [PyRepr(Obj)]));
  Res := Default(TPyNamespace);
  if IsNone(Ann) or (Length(Ann.Dict.Names) = 0) then
    Exit(PyDictOf(Res));
  if not EvalStr then
    Exit(PyDictOf(Ann.Dict));
  if Uw <> nil then
  begin
    while True do
    begin
      if PyHasAttr(Uw, '__wrapped__') then
      begin
        Uw := PyGetAttr(Uw, '__wrapped__');
        Continue;
      end;
      if Uw.Kind = okPartial then
      begin
        Uw := Uw.Func;
        Continue;
      end;
      Break;
    end;
    if Uw.Kind = okFunction then
      ObjGlobals := InspectModule(Uw.ModuleName);
  end;
  Scope.Globals := ObjGlobals;
  Scope.Local := ObjLocals;
  for I := 0 to High(Ann.Dict.Names) do
  begin
    V := Ann.Dict.Objs[I];
    if IsStrObj(V) then
      V := EvalString(V.Value.StringValue, Scope);
    NsSet(Res, Ann.Dict.Names[I], V);
  end;
  Result := PyDictOf(Res);
end;

{ ---- Parameter ---- }

function ParamKindName(K: TParamKind): string;
begin
  case K of
    pkPositionalOnly: Result := 'POSITIONAL_ONLY';
    pkPositionalOrKeyword: Result := 'POSITIONAL_OR_KEYWORD';
    pkVarPositional: Result := 'VAR_POSITIONAL';
    pkKeywordOnly: Result := 'KEYWORD_ONLY';
    pkVarKeyword: Result := 'VAR_KEYWORD';
  end;
end;

function ParamKindDescription(K: TParamKind): string;
begin
  case K of
    pkPositionalOnly: Result := 'positional-only';
    pkPositionalOrKeyword: Result := 'positional or keyword';
    pkVarPositional: Result := 'variadic positional';
    pkKeywordOnly: Result := 'keyword-only';
    pkVarKeyword: Result := 'variadic keyword';
  end;
end;

function AllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  if S = '' then
    Exit(False);
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
      Exit(False);
  Result := True;
end;

function MakeParameter(const Name: string; Kind: TParamKind;
  Default: TPyObj; Annotation: TPyObj): TParameter;
var
  N: string;
  IsKw: Boolean;
begin
  Result.Kind := Kind;
  if Default <> nil then
    if Kind in [pkVarPositional, pkVarKeyword] then
      raise ValueErr(Format('%s parameters cannot have default values',
        [ParamKindDescription(Kind)]));
  Result.Default := Default;
  Result.Annotation := Annotation;
  N := Name;
  if N = '' then
    raise EPyIndexError.Create('string index out of range');
  if (N[1] = '.') and AllDigits(Copy(N, 2, MaxInt)) then
  begin
    { implicit arguments generated by comprehensions }
    if Result.Kind <> pkPositionalOrKeyword then
      raise ValueErr(Format('implicit arguments must be passed as ' +
        'positional or keyword arguments, not %s',
        [ParamKindDescription(Result.Kind)]));
    Result.Kind := pkPositionalOnly;
    N := 'implicit' + Copy(N, 2, MaxInt);
  end;
  { C functions may have a positional-only parameter named a keyword }
  IsKw := PyIsKeyword(N) and (Result.Kind <> pkPositionalOnly);
  if IsKw or not PyIsIdentifier(N) then
    raise ValueErr(Format('%s is not a valid parameter name',
      [PythonReprStr(N)]));
  Result.Name := N;
end;

function MakeParameterOfKind(const Name: string; KindValue: TPyObj;
  Default: TPyObj; Annotation: TPyObj): TParameter;
var
  K: Int64;
begin
  { _ParameterKind(kind) }
  if (KindValue.Kind = okData) and (KindValue.Value.Kind = jkNumber) and
    KindValue.Value.IsInt then
  begin
    K := KindValue.Value.IntValue;
    if (K >= 0) and (K <= 4) then
      Exit(MakeParameter(Name, TParamKind(K), Default, Annotation));
  end;
  raise ValueErr(Format('value %s is not a valid Parameter.kind',
    [PyRepr(KindValue)]));
end;

function ParameterReplaceKind(const P: TParameter;
  Kind: TParamKind): TParameter;
begin
  Result := MakeParameter(P.Name, Kind, P.Default, P.Annotation);
end;

function ParameterReplaceDefault(const P: TParameter;
  Default: TPyObj): TParameter;
begin
  Result := MakeParameter(P.Name, P.Kind, Default, P.Annotation);
end;

function ParameterStr(const P: TParameter): string;
var
  Formatted: string;
begin
  Formatted := P.Name;
  { add annotation and default value }
  if P.Annotation <> nil then
    Formatted := Format('%s: %s', [Formatted, FormatAnnotation(P.Annotation)]);
  if P.Default <> nil then
  begin
    if P.Annotation <> nil then
      Formatted := Format('%s = %s', [Formatted, PyRepr(P.Default)])
    else
      Formatted := Format('%s=%s', [Formatted, PyRepr(P.Default)]);
  end;
  if P.Kind = pkVarPositional then
    Formatted := '*' + Formatted
  else if P.Kind = pkVarKeyword then
    Formatted := '**' + Formatted;
  Result := Formatted;
end;

function ParameterRepr(const P: TParameter): string;
begin
  Result := Format('<Parameter "%s">', [ParameterStr(P)]);
end;

{ ---- BoundArguments ---- }

function BoundArgs(const BA: TBoundArguments): TPyObjArray;
var
  I, J: Integer;
  P: TParameter;
  Arg: TPyObj;
begin
  Result := nil;
  for I := 0 to High(BA.Signature.Parameters) do
  begin
    P := BA.Signature.Parameters[I];
    if P.Kind in [pkVarKeyword, pkKeywordOnly] then
      Break;
    if not NsFind(BA.Arguments, P.Name, Arg) then
      { we're done here; other arguments will be mapped in kwargs }
      Break;
    if P.Kind = pkVarPositional then
    begin
      { *args }
      if Arg.Kind = okTuple then
        for J := 0 to High(Arg.Items) do
          AddObj(Result, Arg.Items[J]);
    end
    else
      AddObj(Result, Arg);
  end;
end;

function BoundKwargs(const BA: TBoundArguments): TPyNamespace;
var
  I, J: Integer;
  P: TParameter;
  Arg: TPyObj;
  KwargsStarted: Boolean;
begin
  Result := Default(TPyNamespace);
  KwargsStarted := False;
  for I := 0 to High(BA.Signature.Parameters) do
  begin
    P := BA.Signature.Parameters[I];
    if not KwargsStarted then
    begin
      if P.Kind in [pkVarKeyword, pkKeywordOnly] then
        KwargsStarted := True
      else if NsIndex(BA.Arguments, P.Name) < 0 then
      begin
        KwargsStarted := True;
        Continue;
      end;
    end;
    if not KwargsStarted then
      Continue;
    if NsFind(BA.Arguments, P.Name, Arg) then
    begin
      if P.Kind = pkVarKeyword then
      begin
        { **kwargs }
        for J := 0 to High(Arg.Dict.Names) do
          NsSet(Result, Arg.Dict.Names[J], Arg.Dict.Objs[J]);
      end
      else
        NsSet(Result, P.Name, Arg);
    end;
  end;
end;

procedure BoundApplyDefaults(var BA: TBoundArguments);
var
  NewArguments: TPyNamespace;
  I: Integer;
  P: TParameter;
  Val: TPyObj;
begin
  NewArguments := Default(TPyNamespace);
  for I := 0 to High(BA.Signature.Parameters) do
  begin
    P := BA.Signature.Parameters[I];
    if NsFind(BA.Arguments, P.Name, Val) then
      NsSet(NewArguments, P.Name, Val)
    else
    begin
      if P.Default <> nil then
        Val := P.Default
      else if P.Kind = pkVarPositional then
        Val := PyTupleOf(nil)
      else if P.Kind = pkVarKeyword then
        Val := PyDictOf(Default(TPyNamespace))
      else
        { this BoundArguments was likely produced by bind_partial }
        Continue;
      NsSet(NewArguments, P.Name, Val);
    end;
  end;
  BA.Arguments := NewArguments;
end;

function BoundRepr(const BA: TBoundArguments): string;
var
  Args: TStringArray;
  I: Integer;
begin
  Args := nil;
  for I := 0 to High(BA.Arguments.Names) do
    AddStr(Args, Format('%s=%s', [BA.Arguments.Names[I],
      PyRepr(BA.Arguments.Objs[I])]));
  Result := Format('<BoundArguments (%s)>', [JoinStr(Args, ', ')]);
end;

{ ---- Signature ---- }

function MakeSignature(const Params: TParameterArray;
  ReturnAnnotation: TPyObj; ValidateParameters: Boolean): TSignature;
var
  TopKind, Kind: TParamKind;
  SeenDefault: Boolean;
  I, J: Integer;
  Name: string;
begin
  if ValidateParameters then
  begin
    TopKind := pkPositionalOnly;
    SeenDefault := False;
    for I := 0 to High(Params) do
    begin
      Kind := Params[I].Kind;
      Name := Params[I].Name;
      if Kind < TopKind then
        raise ValueErr(Format('wrong parameter order: %s parameter before ' +
          '%s parameter', [ParamKindDescription(TopKind),
          ParamKindDescription(Kind)]))
      else if Kind > TopKind then
        TopKind := Kind;
      if Kind in [pkPositionalOnly, pkPositionalOrKeyword] then
      begin
        if Params[I].Default = nil then
        begin
          if SeenDefault then
            { no default for this parameter, but the previous parameter
              had a default }
            raise ValueErr('non-default argument follows default argument');
        end
        else
          SeenDefault := True;
      end;
      for J := 0 to I - 1 do
        if Params[J].Name = Name then
          raise ValueErr(Format('duplicate parameter name: %s',
            [PythonReprStr(Name)]));
    end;
  end;
  { an OrderedDict keyed by name: a later parameter of the same name
    replaces the earlier one in its place }
  Result.Parameters := nil;
  for I := 0 to High(Params) do
  begin
    J := 0;
    while (J < Length(Result.Parameters)) and
      (Result.Parameters[J].Name <> Params[I].Name) do
      Inc(J);
    if J < Length(Result.Parameters) then
      Result.Parameters[J] := Params[I]
    else
    begin
      SetLength(Result.Parameters, J + 1);
      Result.Parameters[J] := Params[I];
    end;
  end;
  Result.ReturnAnnotation := ReturnAnnotation;
end;

function SignatureReplace(const Sig: TSignature;
  const Params: TParameterArray): TSignature;
begin
  Result := MakeSignature(Params, Sig.ReturnAnnotation);
end;

function SignatureStr(const Sig: TSignature): string;
var
  Res: TStringArray;
  RenderPosOnlySeparator, RenderKwOnlySeparator: Boolean;
  I: Integer;
  P: TParameter;
  Formatted, Rendered: string;
begin
  Res := nil;
  RenderPosOnlySeparator := False;
  RenderKwOnlySeparator := True;
  for I := 0 to High(Sig.Parameters) do
  begin
    P := Sig.Parameters[I];
    Formatted := ParameterStr(P);
    if P.Kind = pkPositionalOnly then
      RenderPosOnlySeparator := True
    else if RenderPosOnlySeparator then
    begin
      { it's not a positional-only parameter, and there were pos-only
        params before }
      AddStr(Res, '/');
      RenderPosOnlySeparator := False;
    end;
    if P.Kind = pkVarPositional then
      { we won't need a '*' to separate keyword-only arguments }
      RenderKwOnlySeparator := False
    else if (P.Kind = pkKeywordOnly) and RenderKwOnlySeparator then
    begin
      { a keyword-only parameter with no '*args'-like parameter before }
      AddStr(Res, '*');
      RenderKwOnlySeparator := False;
    end;
    AddStr(Res, Formatted);
  end;
  if RenderPosOnlySeparator then
    { there were only positional-only parameters }
    AddStr(Res, '/');
  Rendered := Format('(%s)', [JoinStr(Res, ', ')]);
  if Sig.ReturnAnnotation <> nil then
    Rendered := Rendered + Format(' -> %s',
      [FormatAnnotation(Sig.ReturnAnnotation)]);
  Result := Rendered;
end;

function SignatureRepr(const Sig: TSignature): string;
begin
  Result := Format('<Signature %s>', [SignatureStr(Sig)]);
end;

function DoBind(const Sig: TSignature; const Args: TPyObjArray;
  const AKwargs: TPyNamespace; Partial: Boolean): TBoundArguments;
var
  Arguments, Kwargs: TPyNamespace;
  ParamIdx, ArgIdx, I, ExStart: Integer;
  PosOnlyParamInKwargs: TStringArray;
  Param, KwargsParam: TParameter;
  HasKwargsParam: Boolean;
  ArgVal: TPyObj;
  ArgType: string;
  Values: TPyObjArray;
begin
  Arguments := Default(TPyNamespace);
  Kwargs.Names := Copy(AKwargs.Names);
  Kwargs.Objs := Copy(AKwargs.Objs);
  ParamIdx := 0;
  ArgIdx := 0;
  ExStart := -1; { parameters_ex: the parameter where kwargs start }
  PosOnlyParamInKwargs := nil;
  while True do
  begin
    { iterate through the positional arguments and corresponding
      parameters }
    if ArgIdx >= Length(Args) then
    begin
      { no more positional arguments }
      if ParamIdx >= Length(Sig.Parameters) then
        Break;
      Param := Sig.Parameters[ParamIdx];
      Inc(ParamIdx);
      if Param.Kind = pkVarPositional then
        { that's OK, just empty *args; start parsing kwargs }
        Break
      else if NsIndex(Kwargs, Param.Name) >= 0 then
      begin
        if Param.Kind = pkPositionalOnly then
        begin
          if Param.Default = nil then
            raise TypeErr(Format('missing a required positional-only ' +
              'argument: %s', [PythonReprStr(Param.Name)]));
          { raise a TypeError once we are sure there is no **kwargs
            param later }
          AddStr(PosOnlyParamInKwargs, Param.Name);
          Continue;
        end;
        ExStart := ParamIdx - 1;
        Break;
      end
      else if (Param.Kind = pkVarKeyword) or (Param.Default <> nil) then
      begin
        { we have a default value for this parameter; start parsing
          kwargs with the current parameter }
        ExStart := ParamIdx - 1;
        Break;
      end
      else
      begin
        { no default, not VAR_KEYWORD, not VAR_POSITIONAL, not in
          kwargs }
        if Partial then
        begin
          ExStart := ParamIdx - 1;
          Break;
        end;
        if Param.Kind = pkKeywordOnly then
          ArgType := ' keyword-only'
        else
          ArgType := '';
        raise TypeErr(Format('missing a required%s argument: %s',
          [ArgType, PythonReprStr(Param.Name)]));
      end;
    end
    else
    begin
      { we have a positional argument to process }
      ArgVal := Args[ArgIdx];
      Inc(ArgIdx);
      if ParamIdx >= Length(Sig.Parameters) then
        raise TypeErr('too many positional arguments');
      Param := Sig.Parameters[ParamIdx];
      Inc(ParamIdx);
      if Param.Kind in [pkVarKeyword, pkKeywordOnly] then
        { we have no parameter for this positional argument }
        raise TypeErr('too many positional arguments');
      if Param.Kind = pkVarPositional then
      begin
        { an '*args'-like argument takes all positional arguments left }
        Values := nil;
        AddObj(Values, ArgVal);
        for I := ArgIdx to High(Args) do
          AddObj(Values, Args[I]);
        ArgIdx := Length(Args);
        NsSet(Arguments, Param.Name, PyTupleOf(Values));
        Break;
      end;
      if (NsIndex(Kwargs, Param.Name) >= 0) and
        (Param.Kind <> pkPositionalOnly) then
        raise TypeErr(Format('multiple values for argument %s',
          [PythonReprStr(Param.Name)]));
      NsSet(Arguments, Param.Name, ArgVal);
    end;
  end;

  { iterate through the remaining parameters to process keyword
    arguments }
  HasKwargsParam := False;
  KwargsParam := Default(TParameter);
  if ExStart >= 0 then
    I := ExStart
  else
    I := ParamIdx;
  while I < Length(Sig.Parameters) do
  begin
    Param := Sig.Parameters[I];
    Inc(I);
    if Param.Kind = pkVarKeyword then
    begin
      { memorize that we have a '**kwargs'-like parameter }
      KwargsParam := Param;
      HasKwargsParam := True;
      Continue;
    end;
    if Param.Kind = pkVarPositional then
      { named arguments don't refer to '*args'-like parameters }
      Continue;
    if NsFind(Kwargs, Param.Name, ArgVal) then
    begin
      NsDelete(Kwargs, Param.Name);
      NsSet(Arguments, Param.Name, ArgVal);
    end
    else if (not Partial) and (Param.Kind <> pkVarPositional) and
      (Param.Default = nil) then
      raise TypeErr(Format('missing a required argument: %s',
        [PythonReprStr(Param.Name)]));
  end;

  if Length(Kwargs.Names) > 0 then
  begin
    if HasKwargsParam then
      { process our '**kwargs'-like parameter }
      NsSet(Arguments, KwargsParam.Name, PyDictOf(Kwargs))
    else if Length(PosOnlyParamInKwargs) > 0 then
      raise TypeErr(Format('got some positional-only arguments passed as ' +
        'keyword arguments: %s', [PythonReprStr(JoinStr(
        PosOnlyParamInKwargs, ', '))]))
    else
      raise TypeErr(Format('got an unexpected keyword argument %s',
        [PythonReprStr(Kwargs.Names[0])]));
  end;
  Result.Signature := Sig;
  Result.Arguments := Arguments;
end;

function SignatureBind(const Sig: TSignature; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TBoundArguments;
begin
  Result := DoBind(Sig, Args, Kwargs, False);
end;

function SignatureBindPartial(const Sig: TSignature;
  const Args: TPyObjArray; const Kwargs: TPyNamespace): TBoundArguments;
begin
  Result := DoBind(Sig, Args, Kwargs, True);
end;

{ ---- the signature of callables ---- }

function IsNonUserDefinedCallable(O: TPyObj): Boolean;
begin
  { _NonUserDefinedCallables = (WrapperDescriptorType, MethodWrapperType,
    ClassMethodDescriptorType, BuiltinFunctionType) }
  Result := O.Kind in [okWrapperDescriptor, okMethodWrapper,
    okClassMethodDescriptor, okBuiltin];
end;

function SignatureGetUserDefinedMethod(Cls: TPyObj;
  const MethodName: string): TPyObj;
var
  Meth: TPyObj;
begin
  if MethodName = '__new__' then
    Meth := PyGetAttrDef(Cls, MethodName, nil)
  else if not MroLookup(Cls, MethodName, Meth) then
    Meth := nil;
  if (Meth = nil) or IsNonUserDefinedCallable(Meth) then
    Exit(nil);
  if MethodName <> '__new__' then
  begin
    { _descriptor_get(meth, cls) }
    if not IsClass(Meth) and TypeHasGet(Meth) then
      Meth := DescriptorGet(Meth, Cls, PyTypeOf(Cls));
  end;
  Result := Meth;
end;

function SignatureGetPartial(const WrappedSig: TSignature; Partial: TPyObj;
  const ExtraArgs: TPyObjArray): TSignature;
var
  OldParams, NewParams: TParameterArray;
  PartialArgs: TPyObjArray;
  PartialKeywords: TPyNamespace;
  BA: TBoundArguments;
  TransformToKwOnly: Boolean;
  I, J: Integer;
  Param: TParameter;
  ArgValue: TPyObj;

  function NewIndex(const Name: string): Integer;
  var
    K: Integer;
  begin
    for K := 0 to High(NewParams) do
      if NewParams[K].Name = Name then
        Exit(K);
    Result := -1;
  end;

  procedure PopNew(const Name: string);
  begin
    Delete(NewParams, NewIndex(Name), 1);
  end;

  procedure MoveToEnd(const Name: string);
  var
    K: Integer;
    P: TParameter;
  begin
    K := NewIndex(Name);
    P := NewParams[K];
    Delete(NewParams, K, 1);
    SetLength(NewParams, Length(NewParams) + 1);
    NewParams[High(NewParams)] := P;
  end;

begin
  OldParams := WrappedSig.Parameters;
  NewParams := Copy(OldParams);
  PartialArgs := Partial.Items;
  PartialKeywords := Partial.Keywords;
  if Length(ExtraArgs) > 0 then
    PartialArgs := Concat(ExtraArgs, PartialArgs);
  try
    BA := SignatureBindPartial(WrappedSig, PartialArgs, PartialKeywords);
  except
    on E: EPyTypeError do
      raise ValueErr(Format('partial object %s has incorrect arguments',
        [PyRepr(Partial)]));
  end;
  TransformToKwOnly := False;
  for I := 0 to High(OldParams) do
  begin
    Param := OldParams[I];
    if NsFind(BA.Arguments, Param.Name, ArgValue) then
    begin
      if Param.Kind = pkPositionalOnly then
      begin
        { a positional-only parameter bound by partial disappears }
        PopNew(Param.Name);
        Continue;
      end;
      if Param.Kind = pkPositionalOrKeyword then
      begin
        if NsIndex(PartialKeywords, Param.Name) >= 0 then
        begin
          { this parameter, and all parameters after it, become
            keyword-only (and var-positional is removed) }
          TransformToKwOnly := True;
          { set the new default value }
          J := NewIndex(Param.Name);
          NewParams[J] := ParameterReplaceDefault(Param, ArgValue);
        end
        else
        begin
          { was passed as a positional argument }
          PopNew(Param.Name);
          Continue;
        end;
      end;
      if Param.Kind = pkKeywordOnly then
      begin
        { set the new default value }
        J := NewIndex(Param.Name);
        NewParams[J] := ParameterReplaceDefault(Param, ArgValue);
      end;
    end;
    if TransformToKwOnly then
    begin
      if Param.Kind = pkPositionalOrKeyword then
      begin
        J := NewIndex(Param.Name);
        NewParams[J] := ParameterReplaceKind(NewParams[J], pkKeywordOnly);
        MoveToEnd(Param.Name);
      end
      else if Param.Kind in [pkKeywordOnly, pkVarKeyword] then
        MoveToEnd(Param.Name)
      else if Param.Kind = pkVarPositional then
        PopNew(Param.Name);
    end;
  end;
  Result := SignatureReplace(WrappedSig, NewParams);
end;

function SignatureBoundMethod(const Sig: TSignature): TSignature;
var
  Params: TParameterArray;
  Kind: TParamKind;
begin
  Params := Sig.Parameters;
  if (Length(Params) = 0) or (Params[0].Kind in [pkVarKeyword,
    pkKeywordOnly]) then
    raise ValueErr('invalid method signature');
  Kind := Params[0].Kind;
  if Kind in [pkPositionalOrKeyword, pkPositionalOnly] then
    { drop first parameter: '(p1, p2[, ...])' -> '(p2[, ...])' }
    Params := Copy(Params, 1, MaxInt)
  else if Kind <> pkVarPositional then
    raise ValueErr('invalid argument type');
  { a var-positional parameter: '(*args[, ...])' -> '(*args[, ...])' }
  Result := SignatureReplace(Sig, Params);
end;

function SignatureIsBuiltin(Obj: TPyObj): Boolean;
begin
  Result := IsBuiltin(Obj) or IsMethodDescriptor(Obj) or
    IsNonUserDefinedCallable(Obj) or (Obj = TypeCls) or (Obj = ObjectCls);
end;

function SignatureIsFunctionLike(Obj: TPyObj): Boolean;
begin
  { duck types of FunctionType (Cython functions) are not modelled }
  Result := False;
  if Obj = nil then ;
end;

{ _signature_strip_non_python_syntax }
function SignatureStripNonPythonSyntax(const Signature: string;
  out SelfParameter: Integer): string;
var
  Lines, Parts: TStringArray;
  Text: TStringArray;
  T: TTokenizer;
  Info: TTokenInfo;
  CurrentParameter, I: Integer;
begin
  SelfParameter := -1;
  if Signature = '' then
    Exit(Signature);
  Parts := Signature.Split([#10]);
  Lines := nil;
  for I := 0 to High(Parts) do
    if Parts[I] <> '' then
      AddStr(Lines, Parts[I]);
  Text := nil;
  CurrentParameter := 0;
  T := TTokenizer.Create(Lines);
  try
    while T.Next(Info) do
    begin
      if Info.TokType = TOKEN_OP then
        if Info.Str = ',' then
          CurrentParameter := CurrentParameter + 1;
      if (Info.TokType = TOKEN_OP) and (Info.Str = '$') then
      begin
        SelfParameter := CurrentParameter;
        Continue;
      end;
      AddStr(Text, Info.Str);
      if Info.Str = ',' then
        AddStr(Text, ' ');
    end;
  finally
    T.Free;
  end;
  Result := StringReplace(Strip(JoinStr(Text, '')), #10, '',
    [rfReplaceAll]);
end;

type
  ERewriteValue = class(Exception);

function SignatureFromStr(Obj: TPyObj; const S: string;
  SkipBoundArg: Boolean): TSignature;
var
  CleanSignature, Program_, ModuleName: string;
  SelfParameter: Integer;
  Module, F, Args, Defaults, A: TJsonValue;
  Parameters: TParameterArray;
  ModuleObj, SelfObj_: TPyObj;
  Kind: TParamKind;
  TotalNonKwArgs, RequiredNonKwArgs, I, DefIdx: Integer;
  SelfIsBound, SelfIsModule, Parsed: Boolean;
  MName: TPyObj;

  function InvalidSig: EPyValueError;
  begin
    Result := ValueErr(Format('%s builtin has invalid signature',
      [PyRepr(Obj)]));
  end;

  function ParseName(const Node: TJsonValue): string;
  begin
    if AstGetField(Node, 'annotation').Kind <> jkNull then
      raise ValueErr('Annotations are not currently supported');
    Result := AstGetField(Node, 'arg').StringValue;
  end;

  function WrapValue(const Text: string): TJsonValue;
  var
    Parts: TStringArray;
    V: TPyObj;
    K: Integer;
    Found: Boolean;
  begin
    { eval(s, module_dict), then eval(s, sys_module_dict) }
    Parts := Text.Split(['.']);
    V := nil;
    Found := False;
    if (ModuleObj <> nil) and NsFind(ModuleObj.Dict, Parts[0], V) then
      Found := True
    else if NsFind(InspectBuiltins.Dict, Parts[0], V) and (ModuleObj <> nil)
    then
      Found := True
    else
    begin
      V := InspectModule(Parts[0]);
      Found := V <> nil;
    end;
    if not Found then
      raise ERewriteValue.Create('');
    for K := 1 to High(Parts) do
    begin
      V := PyGetAttrDef(V, Parts[K], nil);
      if V = nil then
        raise ERewriteValue.Create('');
    end;
    if (V.Kind = okData) and (V.Value.Kind in [jkNull, jkBool, jkNumber,
      jkString]) then
      Exit(V.Value);
    if (V.Kind = okData) and (JGet(V.Value, '_lit').StringValue = 'bytes')
    then
      Exit(V.Value);
    raise ERewriteValue.Create('');
  end;

  { RewriteSymbolics: names and attributes as constants, + - | folded }
  function Rewrite(const Node: TJsonValue): TJsonValue;
  var
    T, Op: string;
    N: TJsonValue;
    Names: TStringArray;
    L, R: TJsonValue;
  begin
    T := AstNodeType(Node);
    if T = 'Attribute' then
    begin
      Names := nil;
      N := Node;
      while AstNodeType(N) = 'Attribute' do
      begin
        Insert([AstGetField(N, 'attr').StringValue], Names, 0);
        N := AstGetField(N, 'value');
      end;
      if AstNodeType(N) <> 'Name' then
        raise ERewriteValue.Create('');
      Insert([AstGetField(N, 'id').StringValue], Names, 0);
      Exit(WrapValue(JoinStr(Names, '.')));
    end;
    if T = 'Name' then
      Exit(WrapValue(AstGetField(Node, 'id').StringValue));
    if T = 'BinOp' then
    begin
      L := Rewrite(AstGetField(Node, 'left'));
      R := Rewrite(AstGetField(Node, 'right'));
      if not ((L.Kind = jkNumber) and L.IsInt and (R.Kind = jkNumber) and
        R.IsInt) then
        raise ERewriteValue.Create('');
      Op := AstNodeType(AstGetField(Node, 'op'));
      if Op = 'Add' then
        Exit(JsonInt(L.IntValue + R.IntValue));
      if Op = 'Sub' then
        Exit(JsonInt(L.IntValue - R.IntValue));
      if Op = 'BitOr' then
        Exit(JsonInt(L.IntValue or R.IntValue));
      raise ERewriteValue.Create('');
    end;
    Result := AstLiteralEvalNode(Node);
  end;

  procedure P(const NameNode, DefaultNode: TJsonValue);
  var
    Name: string;
    Def: TPyObj;
  begin
    Name := ParseName(NameNode);
    Def := nil;
    if DefaultNode.Kind <> jkNull then
    begin
      try
        Def := PyData(Rewrite(DefaultNode));
      except
        on ERewriteValue do
          raise InvalidSig;
        on EPyValueError do
          raise InvalidSig;
        on EValueError do
          raise InvalidSig;
      end;
    end;
    SetLength(Parameters, Length(Parameters) + 1);
    Parameters[High(Parameters)] := MakeParameter(Name, Kind, Def, nil);
  end;

begin
  CleanSignature := SignatureStripNonPythonSyntax(S, SelfParameter);
  Program_ := 'def foo' + CleanSignature + ': pass';
  Parsed := True;
  try
    Module := AstParse(Program_);
  except
    on ESyntaxError do
      Parsed := False;
  end;
  if not Parsed then
    raise InvalidSig;
  F := AstGetField(Module, 'body').Items[0];
  Parameters := nil;
  ModuleObj := nil;
  MName := PyGetAttrDef(Obj, '__module__', nil);
  if IsStrObj(MName) then
  begin
    ModuleName := MName.Value.StringValue;
    if ModuleName <> '' then
      ModuleObj := InspectModule(ModuleName);
  end;
  Args := AstGetField(F, 'args');
  { non-keyword-only parameters }
  TotalNonKwArgs := Length(AstGetField(Args, 'posonlyargs').Items) +
    Length(AstGetField(Args, 'args').Items);
  Defaults := AstGetField(Args, 'defaults');
  RequiredNonKwArgs := TotalNonKwArgs - Length(Defaults.Items);
  DefIdx := 0;
  Kind := pkPositionalOnly;
  A := AstGetField(Args, 'posonlyargs');
  for I := 0 to High(A.Items) do
  begin
    if DefIdx < RequiredNonKwArgs then
      P(A.Items[I], JsonNull)
    else
      P(A.Items[I], Defaults.Items[DefIdx - RequiredNonKwArgs]);
    Inc(DefIdx);
  end;
  Kind := pkPositionalOrKeyword;
  A := AstGetField(Args, 'args');
  for I := 0 to High(A.Items) do
  begin
    if DefIdx < RequiredNonKwArgs then
      P(A.Items[I], JsonNull)
    else
      P(A.Items[I], Defaults.Items[DefIdx - RequiredNonKwArgs]);
    Inc(DefIdx);
  end;
  { *args }
  if AstGetField(Args, 'vararg').Kind <> jkNull then
  begin
    Kind := pkVarPositional;
    P(AstGetField(Args, 'vararg'), JsonNull);
  end;
  { keyword-only arguments }
  Kind := pkKeywordOnly;
  A := AstGetField(Args, 'kwonlyargs');
  for I := 0 to High(A.Items) do
    P(A.Items[I], AstGetField(Args, 'kw_defaults').Items[I]);
  { **kwargs }
  if AstGetField(Args, 'kwarg').Kind <> jkNull then
  begin
    Kind := pkVarKeyword;
    P(AstGetField(Args, 'kwarg'), JsonNull);
  end;
  if SelfParameter >= 0 then
  begin
    { possibly strip the bound argument: always when it is a module,
      and when skip_bound_arg }
    SelfObj_ := PyGetAttrDef(Obj, '__self__', nil);
    SelfIsBound := not IsNone(SelfObj_);
    SelfIsModule := SelfIsBound and IsModule(SelfObj_);
    if SelfIsBound and (SelfIsModule or SkipBoundArg) then
      Delete(Parameters, 0, 1)
    else
      { for builtins, self parameter is always positional-only }
      Parameters[0] := ParameterReplaceKind(Parameters[0], pkPositionalOnly);
  end;
  Result := MakeSignature(Parameters, nil);
end;

function SignatureFromBuiltin(Func: TPyObj;
  SkipBoundArg: Boolean): TSignature;
var
  S: TPyObj;
begin
  if not SignatureIsBuiltin(Func) then
    raise TypeErr(Format('%s is not a Python builtin function',
      [PyRepr(Func)]));
  S := PyGetAttrDef(Func, '__text_signature__', nil);
  if IsNone(S) or not IsStrObj(S) or (S.Value.StringValue = '') then
    raise ValueErr(Format('no signature found for builtin %s',
      [PyRepr(Func)]));
  Result := SignatureFromStr(Func, S.Value.StringValue, SkipBoundArg);
end;

function SignatureFromFunction(Func: TPyObj; SkipBoundArg,
  EvalStr: Boolean): TSignature;
var
  FuncCode, Ann: TPyObj;
  PosCount, PosOnlyCount, KeywordOnlyCount, PosDefaultCount,
    NonDefaultCount, PosOnlyLeft, I, Index: Integer;
  ArgNames, Positional, KeywordOnly: TStringArray;
  Annotations: TPyObj;
  Parameters: TParameterArray;
  Kind: TParamKind;
  Name: string;
  Def: TPyObj;

  function AnnOf(const N: string): TPyObj;
  begin
    if not NsFind(Annotations.Dict, N, Result) then
      Result := nil;
  end;

  procedure Add(const P: TParameter);
  begin
    SetLength(Parameters, Length(Parameters) + 1);
    Parameters[High(Parameters)] := P;
  end;

begin
  if not IsFunction(Func) then
    raise TypeErr(Format('%s is not a Python function', [PyRepr(Func)]));
  FuncCode := Func.CodeObj;
  PosCount := FuncCode.ArgCount;
  ArgNames := FuncCode.VarNames;
  PosOnlyCount := FuncCode.PosOnlyCount;
  Positional := Copy(ArgNames, 0, PosCount);
  KeywordOnlyCount := FuncCode.KwOnlyCount;
  KeywordOnly := Copy(ArgNames, PosCount, KeywordOnlyCount);
  Annotations := GetAnnotations(Func, EvalStr);
  Ann := nil;
  if Ann = nil then ;
  if Func.Defaults <> nil then
    PosDefaultCount := Length(Func.Defaults.Items)
  else
    PosDefaultCount := 0;
  Parameters := nil;
  NonDefaultCount := PosCount - PosDefaultCount;
  PosOnlyLeft := PosOnlyCount;
  { non-keyword-only parameters w/o defaults }
  for I := 0 to NonDefaultCount - 1 do
  begin
    Name := Positional[I];
    if PosOnlyLeft > 0 then
      Kind := pkPositionalOnly
    else
      Kind := pkPositionalOrKeyword;
    Add(MakeParameter(Name, Kind, nil, AnnOf(Name)));
    if PosOnlyLeft > 0 then
      Dec(PosOnlyLeft);
  end;
  { ... w/ defaults }
  for I := NonDefaultCount to PosCount - 1 do
  begin
    Name := Positional[I];
    if PosOnlyLeft > 0 then
      Kind := pkPositionalOnly
    else
      Kind := pkPositionalOrKeyword;
    Add(MakeParameter(Name, Kind, Func.Defaults.Items[I - NonDefaultCount],
      AnnOf(Name)));
    if PosOnlyLeft > 0 then
      Dec(PosOnlyLeft);
  end;
  { *args }
  if (FuncCode.Flags and CO_VARARGS) <> 0 then
  begin
    Name := ArgNames[PosCount + KeywordOnlyCount];
    Add(MakeParameter(Name, pkVarPositional, nil, AnnOf(Name)));
  end;
  { keyword-only parameters }
  for I := 0 to High(KeywordOnly) do
  begin
    Name := KeywordOnly[I];
    Def := nil;
    if Func.KwDefaults <> nil then
      if not NsFind(Func.KwDefaults.Dict, Name, Def) then
        Def := nil;
    Add(MakeParameter(Name, pkKeywordOnly, Def, AnnOf(Name)));
  end;
  { **kwargs }
  if (FuncCode.Flags and CO_VARKEYWORDS) <> 0 then
  begin
    Index := PosCount + KeywordOnlyCount;
    if (FuncCode.Flags and CO_VARARGS) <> 0 then
      Inc(Index);
    Name := ArgNames[Index];
    Add(MakeParameter(Name, pkVarKeyword, nil, AnnOf(Name)));
  end;
  { a pure Python function: the parameters are not validated }
  Result := MakeSignature(Parameters, AnnOf('return'), False);
  if SkipBoundArg then ;
end;

function StopAtSignatureOrMethod(F: TPyObj): Boolean;
begin
  Result := PyHasAttr(F, '__signature__') or IsMethod(F);
end;

function SignatureFromCallable(Obj: TPyObj; FollowWrapperChains,
  SkipBoundArg, EvalStr: Boolean): TSignature;
var
  Sig: TSignature;
  Call, New, Init, Base, TextSig: TPyObj;
  Mro: TPyObjArray;
  I: Integer;
  InitObj, NewObj_: TPyObj;
  HasType: Boolean;

  function GetSignatureOf(O: TPyObj): TSignature;
  begin
    Result := SignatureFromCallable(O, FollowWrapperChains, SkipBoundArg,
      EvalStr);
  end;

begin
  if not PyCallable(Obj) then
    raise TypeErr(Format('%s is not a callable object', [PyRepr(Obj)]));

  if IsMethod(Obj) then
  begin
    { skip the first parameter of the underlying function (usually
      self or cls) }
    Sig := GetSignatureOf(Obj.Func);
    if SkipBoundArg then
      Exit(SignatureBoundMethod(Sig));
    Exit(Sig);
  end;

  { was this function wrapped by a decorator? }
  if FollowWrapperChains then
  begin
    { unwrap until we find an explicit signature or a MethodType }
    Obj := Unwrap(Obj, @StopAtSignatureOrMethod);
    if IsMethod(Obj) then
      { an unwrapped method: we might want to skip its first parameter }
      Exit(GetSignatureOf(Obj));
  end;

  { __signature__ and _partialmethod are not modelled }

  if IsFunction(Obj) or SignatureIsFunctionLike(Obj) then
    { a pure Python function }
    Exit(SignatureFromFunction(Obj, SkipBoundArg, EvalStr));

  if SignatureIsBuiltin(Obj) then
    Exit(SignatureFromBuiltin(Obj, SkipBoundArg));

  if Obj.Kind = okPartial then
  begin
    Sig := GetSignatureOf(Obj.Func);
    Exit(SignatureGetPartial(Sig, Obj, nil));
  end;

  if IsClass(Obj) then
  begin
    { obj is a class or a metaclass: an overloaded __call__ defined in its
      metaclass first }
    Call := SignatureGetUserDefinedMethod(PyTypeOf(Obj), '__call__');
    if Call <> nil then
      Exit(GetSignatureOf(Call));
    New := SignatureGetUserDefinedMethod(Obj, '__new__');
    Init := SignatureGetUserDefinedMethod(Obj, '__init__');
    { go through the MRO for a user-defined pure Python __new__ or
      __init__ }
    Mro := ComputeMro(Obj);
    for I := 0 to High(Mro) do
    begin
      Base := Mro[I];
      if (New <> nil) and (NsIndex(Base.Dict, '__new__') >= 0) then
      begin
        Sig := GetSignatureOf(New);
        if SkipBoundArg then
          Sig := SignatureBoundMethod(Sig);
        Exit(Sig);
      end
      else if (Init <> nil) and (NsIndex(Base.Dict, '__init__') >= 0) then
        Exit(GetSignatureOf(Init));
    end;
    { a class with no user-defined __init__, __new__ or class-level
      __call__: the first text signature along the MRO, but object }
    for I := 0 to High(Mro) - 1 do
    begin
      Base := Mro[I];
      TextSig := PyGetAttrDef(Base, '__text_signature__', nil);
      if (Base.Builtin) and (Base.TextSig <> '') then
        Exit(SignatureFromStr(Base, Base.TextSig, True));
      if TextSig = nil then ;
    end;
    { the last option: is its __init__ object.__init__ or type.__init__? }
    HasType := InObjs(Mro, TypeCls);
    if not HasType then
    begin
      { a class (not a metaclass), but no user-defined __init__ or
        __new__ for it }
      MroLookup(Obj, '__init__', InitObj);
      MroLookup(Obj, '__new__', NewObj_);
      if (InitObj <> nil) and (InitObj.Cls = ObjectCls) and
        (NewObj_ <> nil) and (NewObj_.Cls = ObjectCls) then
        { the signature of the 'object' builtin }
        Exit(GetSignatureOf(ObjectCls));
      raise ValueErr(Format('no signature found for builtin type %s',
        [PyRepr(Obj)]));
    end;
  end
  else
  begin
    { an object with __call__ }
    if MroLookup(PyTypeOf(Obj), '__call__', Call) then
    begin
      if TypeHasGet(Call) then
        Call := DescriptorGet(Call, Obj, PyTypeOf(Obj));
      Exit(GetSignatureOf(Call));
    end;
  end;
  raise ValueErr(Format('callable %s is not supported by signature',
    [PyRepr(Obj)]));
end;

function Signature(Obj: TPyObj; FollowWrapped, EvalStr: Boolean):
  TSignature;
begin
  Result := SignatureFromCallable(Obj, FollowWrapped, True, EvalStr);
end;

finalization
  InspectReset;
end.
