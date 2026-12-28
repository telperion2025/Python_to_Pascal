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
  _signature_from_callable, Parameter, BoundArguments and Signature;
  getmembers, getmembers_static, classify_class_attrs, getattr_static,
  getclosurevars (the CodeNames unit finds the names that the bytecode
  would load), getargs, formatargvalues and BufferFlags.

  The objects are those of the PyObjects unit (an adaptation; Pascal
  has no Python objects), whose header says what the model holds and
  what PyLoadModule runs; InspectLoadModule, InspectModule and
  InspectReset are its earlier names. An instance attribute that is a
  property raises AttributeError, as properties are not called, unless
  the getter is written in Pascal; getmembers leaves such an attribute
  out.

  What the members show is what the model holds: a module has no
  __builtins__, __cached__, __loader__ and __spec__, the docstrings of
  built-in classes are None, and an object of a class with a __dir__ in
  Python source raises EInspectError. type.__basicsize__ and the other
  numbers of a class, and __closure__ of a function, have no value. A
  property of a metaclass in Python source does not hide the class's own
  attribute of that name, since it cannot be called. The sets of
  getclosurevars are sorted; a module that uses the name super outside
  of functions makes CPython compile super().x differently, which is
  not looked at.

  Not translated: frames, tracebacks, coroutine and generator objects
  (currentframe, stack, getframeinfo, getouterframes, getinnerframes,
  trace, getargvalues, getgeneratorstate, getcoroutinestate,
  getasyncgenstate and their locals) and the command line. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Ast, StringX, Tokenize,
  PyObjects;

type
  { the error of a module the model cannot load }
  EInspectError = EPyObjectsError;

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

  { inspect.Arguments }
  TArguments = record
    Args: TStringArray;
    VarArgs, VarKw: string;     { '' for None }
  end;

  { inspect.Attribute }
  TClassAttribute = record
    Name: string;
    Kind: string;               { 'class method', 'static method',
                                  'property', 'method' or 'data' }
    DefiningClass: TPyObj;
    Obj: TPyObj;
  end;

  TClassAttributeArray = array of TClassAttribute;

  { inspect.ClosureVars }
  TClosureVars = record
    Nonlocals, Globals, Builtins: TPyNamespace;
    Unbound: TStringArray;
  end;

  TPredicate = function(O: TPyObj): Boolean;
  { the formatting functions of formatargvalues }
  TFormatName = function(const Name: string): string;
  TFormatValue = function(Value: TPyObj): string;

  TStopFunc = function(F: TPyObj): Boolean;

const
  { inspect.BufferFlags }
  BUFFER_SIMPLE = $0;
  BUFFER_WRITABLE = $1;
  BUFFER_FORMAT = $4;
  BUFFER_ND = $8;
  BUFFER_STRIDES = $10 or BUFFER_ND;
  BUFFER_C_CONTIGUOUS = $20 or BUFFER_STRIDES;
  BUFFER_F_CONTIGUOUS = $40 or BUFFER_STRIDES;
  BUFFER_ANY_CONTIGUOUS = $80 or BUFFER_STRIDES;
  BUFFER_INDIRECT = $100 or BUFFER_STRIDES;
  BUFFER_CONTIG = BUFFER_ND or BUFFER_WRITABLE;
  BUFFER_CONTIG_RO = BUFFER_ND;
  BUFFER_STRIDED = BUFFER_STRIDES or BUFFER_WRITABLE;
  BUFFER_STRIDED_RO = BUFFER_STRIDES;
  BUFFER_RECORDS = BUFFER_STRIDES or BUFFER_WRITABLE or BUFFER_FORMAT;
  BUFFER_RECORDS_RO = BUFFER_STRIDES or BUFFER_FORMAT;
  BUFFER_FULL = BUFFER_INDIRECT or BUFFER_WRITABLE or BUFFER_FORMAT;
  BUFFER_FULL_RO = BUFFER_INDIRECT or BUFFER_FORMAT;
  BUFFER_READ = $100;
  BUFFER_WRITE = $200;

{ the names of the object model before it moved to the PyObjects unit:
  PyModule, PyBuiltins, PyLoadModule and PyObjectsReset }
function InspectModule(const Name: string): TPyObj;
function InspectBuiltins: TPyObj;
function InspectLoadModule(const Name, FileName, Source: string): TPyObj;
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
{ getmembers and getmembers_static: the attributes that Predicate accepts
  (nil: all of them), sorted by name; a name can come twice }
function GetMembers(O: TPyObj; Predicate: TPredicate = nil): TPyNamespace;
function GetMembersStatic(O: TPyObj;
  Predicate: TPredicate = nil): TPyNamespace;
function ClassifyClassAttrs(Cls: TPyObj): TClassAttributeArray;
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
function GetArgs(Co: TPyObj): TArguments;
{ formatargvalues: nil stands for the default of a formatting function }
function FormatArgValues(const Args: TStringArray;
  const VarArgs, VarKw: string; const Locals: TPyNamespace;
  FormatArg: TFormatName = nil; FormatVarArgs: TFormatName = nil;
  FormatVarKw: TFormatName = nil;
  FormatValue: TFormatValue = nil): string;
function GetClosureVars(Func: TPyObj): TClosureVars;
{ getattr_static: raises EPyAttributeError, or gives Default when it is
  not nil }
function GetAttrStatic(Obj: TPyObj; const Attr: string;
  Default: TPyObj = nil): TPyObj;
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

implementation

uses
  Re, CodeNames;

function InspectModule(const Name: string): TPyObj;
begin
  Result := PyModule(Name);
end;

function InspectBuiltins: TPyObj;
begin
  Result := PyBuiltins;
end;

function InspectLoadModule(const Name, FileName, Source: string): TPyObj;
begin
  Result := PyLoadModule(Name, FileName, Source);
end;

procedure InspectReset;
begin
  PyObjectsReset;
end;

function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

{ these two return the error, so that the caller can raise it }
function ValueErr(const Msg: string): EPyValueError;
begin
  Result := EPyValueError.Create(Msg);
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

function IsMethodDescriptor(O: TPyObj): Boolean;
begin
  { a class, a method and a function have other tests of their own }
  if IsClass(O) or IsMethod(O) or IsFunction(O) then
    Exit(False);
  { a method descriptor can be read through an object, but not set }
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
    { go in to the function that the partial calls }
    Result := Result.Func;
end;

function HasCodeFlag(F: TPyObj; Flag: Integer): Boolean;
begin
  while IsMethod(F) do
    { a method holds the function that has the code }
    F := F.Func;
  F := UnwrapPartial(F);
  if not (IsFunction(F) or (F.Kind = okFunction)) then
    { only code written in Python has flags }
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
  { a class is abstract while methods wait to be written }
  Result := O.HasAbstractMethods and (Length(O.AbstractMethods) > 0);
end;

type
  TAttrGetter = function(O: TPyObj; const Name: string): TPyObj;

{ isinstance(V, types.DynamicClassAttribute) }
function IsDynamicClassAttribute(V: TPyObj): Boolean;
var
  C: TPyObj;
begin
  if V.Kind = okInstance then
    for C in PyObjects.ComputeMro(V.Cls) do
      if (C.Name = 'DynamicClassAttribute') and (C.ModuleName = 'types') then
        Exit(True);
  Result := False;
end;

{ _getmembers }
function GetMembersWith(O: TPyObj; Predicate: TPredicate;
  Getter: TAttrGetter): TPyNamespace;
var
  Names, Processed: TStringArray;
  Mro: TPyObjArray;
  Base, Value: TPyObj;
  NS: TPyNamespace;
  Key: string;
  I, J: Integer;
  Found: Boolean;
begin
  Result.Names := nil;
  Result.Objs := nil;
  Processed := nil;
  Names := PyObjects.PyDir(O);
  Mro := nil;
  if IsClass(O) then
  begin
    Mro := GetMro(O);
    { add any DynamicClassAttributes to the list of names if object is a
      class; this may result in duplicate entries if, for example, a
      virtual attribute with the same name as a DynamicClassAttribute
      exists }
    for Base in O.Bases do
      for I := 0 to High(Base.Dict.Names) do
        if IsDynamicClassAttribute(Base.Dict.Objs[I]) then
          PyObjects.AddStr(Names, Base.Dict.Names[I]);
  end;
  for Key in Names do
  begin
    { First try to get the value via getattr. Some descriptors don't like
      calling their __get__, so fall back to looking in the __dict__. }
    try
      Value := Getter(O, Key);
      { handle the duplicate key }
      Found := not PyObjects.InStrs(Processed, Key);
    except
      on EPyAttributeError do
        Found := False;
    end;
    if not Found then
      for Base in Mro do
      begin
        NS := PyObjects.PyClassDict(Base);
        if PyObjects.NsFind(NS, Key, Value) then
        begin
          Found := True;
          Break;
        end;
      end;
    { could be a (currently) missing slot member, or a buggy __dir__;
      discard and move on }
    if not Found then
      Continue;
    if (Predicate = nil) or Predicate(Value) then
    begin
      PyObjects.AddStr(Result.Names, Key);
      PyObjects.AddObj(Result.Objs, Value);
    end;
    PyObjects.AddStr(Processed, Key);
  end;
  { a stable sort by name: nearly all of them are in order }
  for I := 1 to High(Result.Names) do
  begin
    Key := Result.Names[I];
    Value := Result.Objs[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result.Names[J], Key) > 0) do
    begin
      Result.Names[J + 1] := Result.Names[J];
      Result.Objs[J + 1] := Result.Objs[J];
      Dec(J);
    end;
    Result.Names[J + 1] := Key;
    Result.Objs[J + 1] := Value;
  end;
end;

function DynamicGetter(O: TPyObj; const Name: string): TPyObj;
begin
  Result := PyObjects.PyGetAttr(O, Name);
end;

function StaticGetter(O: TPyObj; const Name: string): TPyObj;
begin
  Result := GetAttrStatic(O, Name);
end;

function GetMembers(O: TPyObj; Predicate: TPredicate): TPyNamespace;
begin
  Result := GetMembersWith(O, Predicate, @DynamicGetter);
end;

function GetMembersStatic(O: TPyObj;
  Predicate: TPredicate): TPyNamespace;
begin
  Result := GetMembersWith(O, Predicate, @StaticGetter);
end;

function ClassifyClassAttrs(Cls: TPyObj): TClassAttributeArray;
var
  Mro, MetaMro, ClassBases, AllBases: TPyObjArray;
  Dicts: array of TPyNamespace;
  Names, Processed: TStringArray;
  C, Base, HomeCls, LastCls, GetObj, DictObj, O, V: TPyObj;
  Name, Kind: string;
  I, N: Integer;
begin
  Result := nil;
  Mro := GetMro(Cls);
  { for attributes stored in the metaclass }
  MetaMro := nil;
  for C in GetMro(PyObjects.PyTypeOf(Cls)) do
    if (C <> PyTypeClass) and (C <> PyObjects.PyObjectClass) then
      PyObjects.AddObj(MetaMro, C);
  ClassBases := nil;
  PyObjects.AddObj(ClassBases, Cls);
  for C in Mro do
    PyObjects.AddObj(ClassBases, C);
  AllBases := Copy(ClassBases);
  for C in MetaMro do
    PyObjects.AddObj(AllBases, C);
  Dicts := nil;
  SetLength(Dicts, Length(AllBases));
  for I := 0 to High(AllBases) do
    Dicts[I] := PyObjects.PyClassDict(AllBases[I]);
  Names := PyObjects.PyDir(Cls);
  { add any DynamicClassAttributes to the list of names; this may result
    in duplicate entries if, for example, a virtual attribute with the
    same name as a DynamicClassAttribute exists. }
  for Base in Mro do
    for I := 0 to High(Base.Dict.Names) do
    begin
      V := Base.Dict.Objs[I];
      if IsDynamicClassAttribute(V) and
        not PyObjects.IsNone(PyObjects.PyGetAttrDef(V, 'fget',
          PyObjects.PyNone)) then
        PyObjects.AddStr(Names, Base.Dict.Names[I]);
    end;
  Processed := nil;
  for Name in Names do
  begin
    { Get the object associated with the name, and where it was defined.
      Normal objects will be looked up with both getattr and directly in
      its class' dict (in case getattr fails [bug #1785], and also to look
      for a docstring). For DynamicClassAttributes on the second pass we
      only look in the class's dict.

      Getting an obj from the __dict__ sometimes reveals more than using
      getattr. Static and class methods are dramatic examples. }
    HomeCls := nil;
    GetObj := nil;
    DictObj := nil;
    if not PyObjects.InStrs(Processed, Name) and (Name <> '__dict__') then
    begin
      { __dict__ is special, don't want the proxy }
      try
        GetObj := PyObjects.PyGetAttr(Cls, Name);
      except
        on EPyError do
          GetObj := nil;
      end;
      { asking for __annotations__ makes them }
      if Name = '__annotations__' then
        Dicts[0] := PyObjects.PyClassDict(Cls);
      if GetObj <> nil then
      begin
        HomeCls := PyObjects.PyGetAttrDef(GetObj, '__objclass__', nil);
        if (HomeCls = nil) or not PyObjects.InObjs(ClassBases, HomeCls) then
        begin
          { if the resulting object does not live somewhere in the mro,
            drop it and search the mro manually }
          HomeCls := nil;
          LastCls := nil;
          { first look in the classes }
          for C in ClassBases do
            if PyObjects.PyGetAttrDef(C, Name, nil) = GetObj then
              LastCls := C;
          { then check the metaclasses: a __getattr__ in Python source is
            not run }
          if LastCls <> nil then
            HomeCls := LastCls;
        end;
      end;
    end;
    for I := 0 to High(AllBases) do
      if PyObjects.NsFind(Dicts[I], Name, V) then
      begin
        DictObj := V;
        if (HomeCls = nil) or not PyObjects.InObjs(MetaMro, HomeCls) then
          HomeCls := AllBases[I];
        Break;
      end;
    { unable to locate the attribute anywhere, most likely due to buggy
      custom __dir__; discard and move on }
    if HomeCls = nil then
      Continue;
    O := GetObj;
    if O = nil then
      O := DictObj;
    { Classify the object or its descriptor. }
    if (DictObj <> nil) and (DictObj.Kind in [okStaticMethod, okBuiltin]) then
    begin
      Kind := 'static method';
      O := DictObj;
    end
    else if (DictObj <> nil) and
      (DictObj.Kind in [okClassMethod, okClassMethodDescriptor]) then
    begin
      Kind := 'class method';
      O := DictObj;
    end
    else if (DictObj <> nil) and (DictObj.Kind = okProperty) then
    begin
      Kind := 'property';
      O := DictObj;
    end
    else if IsRoutine(O) then
      Kind := 'method'
    else
      Kind := 'data';
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N].Name := Name;
    Result[N].Kind := Kind;
    Result[N].DefiningClass := HomeCls;
    Result[N].Obj := O;
    PyObjects.AddStr(Processed, Name);
  end;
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
  { all functions seen so far, to notice a circle }
  AddObj(Memo, F);
  RecursionLimit := 1000;
  { each wrapper names what is inside it }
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
      { up to the next multiple of 8 }
      Result := Result + StringOfChar(' ', 8 - Col mod 8);
      Inc(Col, 8 - Col mod 8);
    end
    else
    begin
      Result := Result + S[I];
      if (S[I] = #10) or (S[I] = #13) then
        Col := 0
      { only the first byte of a character counts }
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
  { the width of what LStrip takes away }
  Result := PyLen(ExpLine) - PyLen(LStrip(ExpLine));
end;

function FindClass(Func: TPyObj): TPyObj;
var
  Cls: TPyObj;
  Names: TStringArray;
  I: Integer;
begin
  { the module first, then down the names with dots }
  Cls := InspectModule(PyGetAttr(Func, '__module__').Value.StringValue);
  if Cls = nil then
    Exit(nil);
  Names := PyGetAttr(Func, '__qualname__').Value.StringValue.Split(['.']);
  { the last part is the function itself }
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
      { every class has "object" below it, whose text is of no use }
      if Base <> PyObjectClass then
      begin
        Doc := PyGetAttrDef(Base, '__doc__', nil);
        if not IsNone(Doc) then
          Exit(True);
      end;
    end;
    Exit(False);
  end;
  { find the name of it and the class that it belongs to }
  if IsMethod(Obj) then
  begin
    Name := Obj.Func.Name;
    Self_ := Obj.SelfObj;
    { a class method: self is the class }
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
    { the class must still have this very function }
    if (Cls = nil) or (PyGetAttrDef(Cls, Name, nil) <> Obj) then
      Exit(False);
  end
  else if IsBuiltin(Obj) then
  begin
    Name := Obj.Name;
    Self_ := Obj.SelfObj;
    { a class method that is written in C }
    if IsClass(Self_) and (Self_.ModuleName + '.' + Self_.QualName =
      Obj.QualName) then
      Cls := Self_
    { a plain function, not a method, inherits no text }
    else if (Self_ = nil) or IsModule(Self_) then
      Exit(False)
    else
      { a method of an object }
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
  { the first class with this name and a text wins }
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
  { no text of its own, so use one from a class above }
  if IsNone(Doc) then
  begin
    if not FindDoc(O, Doc) then
    begin
      Found := False;
      Exit;
    end;
  end;
  { the attribute can be something else than a text }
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
  { count the indents with real spaces only }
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
  { the first line stands behind the quotes, so its indent differs }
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
    { a module without a file is part of the interpreter }
    if (not O.Builtin) and (O.FileName <> '') then
      Exit(O.FileName);
    raise TypeErr(Format('%s is a built-in module', [PyRepr(O)]));
  end;
  { a class lies in the file of its module }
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
  { from the method to its function, and then to the code }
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
  { back to the last slash }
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
  { sort the numbers: longer ones first, else by letters }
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
    { the name ends with it }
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
  Modules: TPyNamespace;
begin
  Modules := PyModules;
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
  { the source has the same name with another ending }
  if EndsWith(FileName, '.pyc') then
    FileName := Copy(FileName, 1, Length(FileName) - 4) + '.py'
  { a library in machine code has no source }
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
  { a module is its own answer }
  if IsModule(O) then
    Exit(O);
  { most objects name their module }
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
      { a list of nodes, such as the body }
      if Vals[K].Kind = jkArray then
      begin
        for L := 0 to High(Vals[K].Items) do
          if AstIsNode(Vals[K].Items[L]) then
          begin
            Result := ClassFinder(Vals[K].Items[L], QualName, Stack);
            { found, so stop looking }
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
    { a class in a function has <locals> in its full name }
    AddStr(Stack, AstGetField(Node, 'name').StringValue);
    AddStr(Stack, '<locals>');
    Result := VisitChildren;
    { leave the function again }
    SetLength(Stack, Length(Stack) - 2);
    Exit;
  end;
  if T = 'ClassDef' then
  begin
    AddStr(Stack, AstGetField(Node, 'name').StringValue);
    { the full name so far is the one that is looked for }
    if QualName = JoinStr(Stack, '.') then
    begin
      Decs := AstGetField(Node, 'decorator_list');
      { the first decorator belongs to the class }
      if Length(Decs.Items) > 0 then
        J := JGet(Decs.Items[0], '_lineno').IntValue
      else
        J := JGet(Node, '_lineno').IntValue;
      Exit(J - 1);
    end;
    { maybe it is a class inside this one }
    Result := VisitChildren;
    SetLength(Stack, Length(Stack) - 1);
    Exit;
  end;
  I := 0;
  { no effect: this keeps the compiler quiet about I }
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
  { the lines are kept with the module, not read from the disk }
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
    { only the parsed source shows where the class begins }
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
    { numbers in the code object begin at 1 }
    LNum := O.FirstLineno - 1;
    { go up from there to a line with def, lambda or a decorator }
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
  { without source there are no comments either }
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
    { the line for the shell is no comment }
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
    { only comments with the same indent as the object count }
    Indent := IndentSize(Lines[LNum]);
    EndL := LNum - 1;
    { the line right above must be a comment }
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
          { it stands above the others }
          Insert([Comment], Comments, 0);
          EndL := EndL - 1;
          if EndL < 0 then
            Break;
          Comment := LStrip(ExpandTabs(Lines[EndL]));
        end;
      end;
      { drop empty comment lines at both ends }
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
  { the rest of this line does not matter }
  begin
  end
  else if TokType = TOKEN_INDENT then
  begin
    { where the body begins, for comments after it }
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
  { no effect: the parameter is only there as in Python }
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
      { until the block ends, by the error or by the end of the text }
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
    { the last line that belongs to it }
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
  { the source of what is inside the wrappers }
  O := Unwrap(O);
  Lines := FindSource(O, LNum);
  if IsModule(O) then
  begin
    LNum := 0;
    Exit(Lines);
  end;
  { cut the block out of the rest of the file }
  Result := GetBlock(Copy(Lines, LNum, MaxInt));
  { the caller wants numbers from 1 }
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
    { the same object, not only an equal one }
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
    { its children follow as a list inside the list }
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
    { each class goes into the list of each base }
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
        { only once for each parent }
        if not InObjs(Children.Kids[K], C) then
          AddObj(Children.Kids[K], C);
        { once is enough when the parent is shown itself }
        if Unique and InObjs(Classes, Parent) then
          Break;
      end;
    end
    { "object" has no base }
    else if not InObjs(Roots, C) then
      AddObj(Roots, C);
  end;
  { a base that was not asked for becomes a root }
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
    { no wrappers, no bound arguments: just as it was written }
    Sig := SignatureFromCallable(Func, False, False, False);
  except
    { any error gets this one message }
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
    { stands among the others, under this name }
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
  { None instead of an empty one }
  if Length(KwDefaults.Names) = 0 then
    Result.KwOnlyDefaults := nil
  else
    Result.KwOnlyDefaults := PyDictOf(KwDefaults);
  if Length(Defaults) = 0 then
    Result.Defaults := nil
  else
    Result.Defaults := PyTupleOf(Defaults);
  { the old form knows no difference between these two kinds }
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
    { the pattern takes "typing." away wherever it is }
    { re.sub(r'[\w\.]+', text.removeprefix('typing.'), repr(annotation)) }
    Text := PyRepr(Annotation);
    Result := ReSub('(?:typing\.)?([\w\.]+)', '\1', Text);
    Exit;
  end;
  if Annotation.Kind = okGenericAlias then
    Exit(Annotation.Text);
  if IsClass(Annotation) then
  begin
    { the names of these need no module }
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
  { names from the same module go without it }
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
  { collect the names that have no value }
  for I := 0 to High(ArgNames) do
    if NsIndex(Values, ArgNames[I]) < 0 then
      AddStr(Names, PythonReprStr(ArgNames[I]));
  Missing := Length(Names);
  { the message has another form for one, two and more names }
  if Missing = 1 then
    S := Names[0]
  else if Missing = 2 then
    S := Names[0] + ' and ' + Names[1]
  else
  begin
    Tail := Format(', %s and %s', [Names[High(Names) - 1],
      Names[High(Names)]]);
    { the last two are in Tail already }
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
  { those without a default }
  AtLeast := Length(Args) - DefCount;
  KwOnlyGiven := 0;
  { the message names these too, when some were given }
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
  { this part has its own plural }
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
  { a copy, as self may be put in front }
  Pos := Copy(Positional);
  if IsMethod(Func) and not IsNone(Func.SelfObj) then
    { implicit 'self' (or 'cls' for classmethods) argument }
    Insert([Func.SelfObj], Pos, 0);
  NumPos := Length(Pos);
  NumArgs := Length(Args);
  NumDefaults := 0;
  if Spec.Defaults <> nil then
    NumDefaults := Length(Spec.Defaults.Items);
  { as many as there are names for }
  N := NumPos;
  if NumArgs < N then
    N := NumArgs;
  for I := 0 to N - 1 do
    NsSet(Arg2Value, Args[I], Pos[I]);
  { the rest goes into *args }
  if VarArgs <> '' then
    NsSet(Arg2Value, VarArgs, PyTupleOf(Copy(Pos, N, MaxInt)));
  PossibleKwargs := Concat(Args, KwOnlyArgs);
  { keeps its place in the order; the value comes later }
  if VarKw <> '' then
    NsSet(Arg2Value, VarKw, nil);
  for I := 0 to High(Named.Names) do
  begin
    Kw := Named.Names[I];
    V := Named.Objs[I];
    if not InStrs(PossibleKwargs, Kw) then
    begin
      { no **kwargs that could take it }
      if VarKw = '' then
        raise TypeErr(Format('%s() got an unexpected keyword argument %s',
          [FName, PythonReprStr(Kw)]));
      NsSet(VarKwDict, Kw, V);
      Continue;
    end;
    { it was given by position already }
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
    { those that need a value }
    Req := Copy(Args, 0, NumArgs - NumDefaults);
    for I := 0 to High(Req) do
      if NsIndex(Arg2Value, Req[I]) < 0 then
        MissingArguments(FName, Req, True, Arg2Value);
    { the last ones have defaults }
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
    { the names are only needed for the message }
    MissingArguments(FName, KwOnlyArgs, False, Arg2Value);
  Result := PyDictOf(Arg2Value);
end;

{ ---- argument lists ---- }

function GetArgs(Co: TPyObj): TArguments;
var
  NArgs, NKwArgs, N: Integer;
begin
  if not IsCode(Co) then
    raise TypeErr(Format('%s is not a code object', [PyObjects.PyRepr(Co)]));
  NArgs := Co.ArgCount;
  NKwArgs := Co.KwOnlyCount;
  { the keyword-only ones follow the others }
  Result.Args := Copy(Co.VarNames, 0, NArgs + NKwArgs);
  Result.VarArgs := '';
  Result.VarKw := '';
  N := NArgs + NKwArgs;
  if Co.Flags and CO_VARARGS <> 0 then
  begin
    Result.VarArgs := Co.VarNames[N];
    Inc(N);
  end;
  if Co.Flags and CO_VARKEYWORDS <> 0 then
    Result.VarKw := Co.VarNames[N];
end;

function FormatArgValues(const Args: TStringArray;
  const VarArgs, VarKw: string; const Locals: TPyNamespace;
  FormatArg, FormatVarArgs, FormatVarKw: TFormatName;
  FormatValue: TFormatValue): string;
var
  Specs: TStringArray;
  S: string;

  { a name as F writes it, with Stars before it when F is nil, and its
    value }
  function Convert(const Name, Stars: string; F: TFormatName): string;
  var
    V: TPyObj;
  begin
    if F = nil then
      Result := Stars + Name
    else
      Result := F(Name);
    if not PyObjects.NsFind(Locals, Name, V) then
      raise EPyKeyError.Create(StringX.PythonReprStr(Name));
    if FormatValue = nil then
      Result := Result + '=' + PyObjects.PyRepr(V)
    else
      Result := Result + FormatValue(V);
  end;

begin
  Specs := nil;
  for S in Args do
    PyObjects.AddStr(Specs, Convert(S, '', FormatArg));
  if VarArgs <> '' then
    PyObjects.AddStr(Specs, Convert(VarArgs, '*', FormatVarArgs));
  if VarKw <> '' then
    PyObjects.AddStr(Specs, Convert(VarKw, '**', FormatVarKw));
  Result := '(' + PyObjects.JoinStr(Specs, ', ') + ')';
end;

{ ---- getclosurevars ---- }

function GetClosureVars(Func: TPyObj): TClosureVars;
var
  Enclosing: TStringArray;
  Names: TCodeNames;
  ClassName, Name: string;
  GlobalNs: TPyNamespace;
  V: TPyObj;
begin
  Result.Nonlocals := Default(TPyNamespace);
  Result.Globals := Default(TPyNamespace);
  Result.Builtins := Default(TPyNamespace);
  Result.Unbound := nil;
  if IsMethod(Func) then
    Func := Func.Func;
  if not IsFunction(Func) then
    raise TypeErr(Format('%s is not a Python function',
      [PyObjects.PyRepr(Func)]));
  { the names of the functions around it, which its cells can hold: type
    parameters, __class__ in a method, the locals of a decorator }
  Enclosing := Copy(Func.Outer.Names);
  ClassName := '';
  if Func.Closure <> nil then
    if IsClass(Func.Closure) then
    begin
      ClassName := Func.Closure.Name;
      PyObjects.AddStr(Enclosing, '__class__');
    end
    else
      for Name in Func.Closure.Dict.Names do
        PyObjects.AddStr(Enclosing, Name);
  Names := CodeNames.CodeNamesOf(Func.Node, Enclosing, ClassName,
    Func.CodeObj.Flags and CO_FUTURE_ANNOTATIONS <> 0);
  for Name in Names.FreeVars do
  begin
    { the function around it is nearer than the type parameters }
    if (Name = '__class__') and (ClassName <> '') then
      V := Func.Closure
    else if (ClassName <> '') or (Func.Closure = nil) or
      not PyObjects.NsFind(Func.Closure.Dict, Name, V) then
      PyObjects.NsFind(Func.Outer, Name, V);
    PyObjects.NsSet(Result.Nonlocals, Name, V);
  end;
  { Global and builtin references are resolved by looking them up in
    __globals__ or __builtins__ }
  GlobalNs := Default(TPyNamespace);
  if Func.Globals <> nil then
    GlobalNs := PyObjects.PyModuleDict(Func.Globals);
  Result.Unbound := Copy(Names.Attributes);
  for Name in Names.Globals do
    if PyObjects.NsFind(GlobalNs, Name, V) then
      PyObjects.NsSet(Result.Globals, Name, V)
    else if PyObjects.NsFind(PyObjects.PyBuiltins.Dict, Name, V) then
      PyObjects.NsSet(Result.Builtins, Name, V)
    else if not PyObjects.InStrs(Result.Unbound, Name) then
      PyObjects.AddStr(Result.Unbound, Name);
  { a set in Python; here in order }
  PyObjects.SortStrs(Result.Unbound);
end;

{ ---- getattr_static ---- }

{ _check_instance: what the __dict__ of the object itself has }
function CheckInstance(Obj: TPyObj; const Attr: string;
  out V: TPyObj): Boolean;
begin
  V := nil;
  case Obj.Kind of
    okInstance:
      Result := PyObjects.PyHasInstanceDict(Obj.Cls) and
        PyObjects.NsFind(Obj.Dict, Attr, V);
    okFunction, okPartial:
      Result := PyObjects.NsFind(Obj.Dict, Attr, V);
    okModule:
      Result := PyObjects.NsFind(PyObjects.PyModuleDict(Obj), Attr, V);
  else
    Result := False;
  end;
end;

{ _shadowed_dict: a __dict__ in the class that hides the real one }
function ShadowedDict(Klass: TPyObj; out V: TPyObj): Boolean;
var
  C: TPyObj;
begin
  for C in PyObjects.ComputeMro(Klass) do
    if PyObjects.NsFind(PyObjects.PyClassDict(C), '__dict__', V) and
      not ((V.Kind = okGetSetDescriptor) and (V.Name = '__dict__') and
      (V.Cls = C)) then
      Exit(True);
  V := nil;
  Result := False;
end;

{ the namespace of a class along Mro }
function CheckMro(const Mro: TPyObjArray; const Attr: string;
  out V: TPyObj): Boolean;
var
  C, Shadow: TPyObj;
begin
  for C in Mro do
    if not ShadowedDict(PyObjects.PyTypeOf(C), Shadow) and
      PyObjects.NsFind(PyObjects.PyClassDict(C), Attr, V) then
      Exit(True);
  V := nil;
  Result := False;
end;

{ _check_class }
function CheckClass(Klass: TPyObj; const Attr: string;
  out V: TPyObj): Boolean;
begin
  Result := CheckMro(PyObjects.ComputeMro(Klass), Attr, V);
end;

function GetAttrStatic(Obj: TPyObj; const Attr: string;
  Default: TPyObj): TPyObj;
var
  ObjType, Klass, DictAttr, V, InstanceResult, KlassResult: TPyObj;
  HasInstance, HasKlass: Boolean;
begin
  InstanceResult := nil;
  HasInstance := False;
  ObjType := PyObjects.PyTypeOf(Obj);
  if not PyObjects.InObjs(PyObjects.ComputeMro(ObjType), PyTypeClass) then
  begin
    Klass := ObjType;
    if not ShadowedDict(Klass, DictAttr) or
      (DictAttr.Kind = okMemberDescriptor) then
      HasInstance := CheckInstance(Obj, Attr, InstanceResult);
  end
  else
    Klass := Obj;
  HasKlass := CheckClass(Klass, Attr, KlassResult);
  { a data descriptor of the class goes before the instance }
  if HasInstance and HasKlass and
    CheckClass(PyObjects.PyTypeOf(KlassResult), '__get__', V) and
    (CheckClass(PyObjects.PyTypeOf(KlassResult), '__set__', V) or
    CheckClass(PyObjects.PyTypeOf(KlassResult), '__delete__', V)) then
    Exit(KlassResult);
  if HasInstance then
    Exit(InstanceResult);
  if HasKlass then
    Exit(KlassResult);
  { for types we check the metaclass too }
  if (Obj = Klass) and
    CheckMro(PyObjects.ComputeMro(PyObjects.PyTypeOf(Klass)), Attr, V) then
    Exit(V);
  if Default <> nil then
    Exit(Default);
  raise EPyAttributeError.Create(Attr);
end;

function GetAnnotations(Obj: TPyObj; EvalStr: Boolean): TPyObj;
var
  TypeParams, P: TPyObj;
  Ann, Uw, ObjGlobals, ObjLocals: TPyObj;
  Res: TPyNamespace;
  I: Integer;
  V: TPyObj;
begin
  ObjLocals := nil;
  ObjGlobals := nil;
  Uw := nil;
  if IsClass(Obj) then
  begin
    { only its own, not those of a base class }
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
    { a callable without them gives None }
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
  { as they are, so some may be texts }
  if not EvalStr then
    Exit(PyDictOf(Ann.Dict));
  if Uw <> nil then
  begin
    { the names count where the inner function was written }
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
  { "Inject" type parameters into the local namespace (unless they are
    shadowed by assignments *in* the local namespace), as a way of
    emulating annotation scopes when calling `eval()` }
  TypeParams := PyObjects.PyGetAttrDef(Obj, '__type_params__', nil);
  if (TypeParams <> nil) and (Length(TypeParams.Items) > 0) then
  begin
    V := PyObjects.NewObj(okDict);
    for P in TypeParams.Items do
      PyObjects.NsSet(V.Dict,
        PyObjects.PyGetAttr(P, '__name__').Value.StringValue, P);
    if ObjLocals <> nil then
      for I := 0 to High(ObjLocals.Dict.Names) do
        PyObjects.NsSet(V.Dict, ObjLocals.Dict.Names[I],
          ObjLocals.Dict.Objs[I]);
    ObjLocals := V;
  end;
  for I := 0 to High(Ann.Dict.Names) do
  begin
    V := Ann.Dict.Objs[I];
    { a text is an expression that has to be worked out }
    if IsStrObj(V) then
      V := PyEvalIn(V.Value.StringValue, ObjGlobals, ObjLocals);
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
    { *args and **kwargs are empty by themselves }
    if Kind in [pkVarPositional, pkVarKeyword] then
      raise ValueErr(Format('%s parameters cannot have default values',
        [ParamKindDescription(Kind)]));
  Result.Default := Default;
  Result.Annotation := Annotation;
  N := Name;
  if N = '' then
    { the error that Python raises for name[0] }
    raise EPyIndexError.Create('string index out of range');
  { a name such as .0 }
  if (N[1] = '.') and AllDigits(Copy(N, 2, MaxInt)) then
  begin
    { implicit arguments generated by comprehensions }
    if Result.Kind <> pkPositionalOrKeyword then
      raise ValueErr(Format('implicit arguments must be passed as ' +
        'positional or keyword arguments, not %s',
        [ParamKindDescription(Result.Kind)]));
    Result.Kind := pkPositionalOnly;
    { .0 becomes implicit0 }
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
    { spaces around the sign only when there is an annotation }
    if P.Annotation <> nil then
      Formatted := Format('%s = %s', [Formatted, PyRepr(P.Default)])
    else
      Formatted := Format('%s=%s', [Formatted, PyRepr(P.Default)]);
  end;
  { the stars go in front of all }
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
    { the rest goes by name }
    if P.Kind in [pkVarKeyword, pkKeywordOnly] then
      Break;
    if not NsFind(BA.Arguments, P.Name, Arg) then
      { we're done here; other arguments will be mapped in kwargs }
      Break;
    if P.Kind = pkVarPositional then
    begin
      { *args }
      { one argument for each item }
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
      { after the first one by name, all others go by name too }
      if P.Kind in [pkVarKeyword, pkKeywordOnly] then
        KwargsStarted := True
      { a gap: those after it can only go by name }
      else if NsIndex(BA.Arguments, P.Name) < 0 then
      begin
        { this one has no value itself }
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
    { a value that was given stays }
    if NsFind(BA.Arguments, P.Name, Val) then
      NsSet(NewArguments, P.Name, Val)
    else
    begin
      if P.Default <> nil then
        Val := P.Default
      else if P.Kind = pkVarPositional then
        Val := PyTupleOf(nil)
      else if P.Kind = pkVarKeyword then
        { no more names, so an empty dict }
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
    { the kinds must come in the order of the type }
    TopKind := pkPositionalOnly;
    SeenDefault := False;
    for I := 0 to High(Params) do
    begin
      Kind := Params[I].Kind;
      Name := Params[I].Name;
      { this kind belongs further to the front }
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
      { each name only once }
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
    { look for the same name }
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
  { True while the sign / is still to come }
  RenderPosOnlySeparator := False;
  { True until a star has been written }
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
  { a copy, as names are taken out below }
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
          { the default is used, so nothing is bound here }
          Continue;
        end;
        { this one is looked at again in the second part }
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
        { in this mode an argument may be missing }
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
  { what is left goes to this one, if there is one }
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
    { it has got its values above }
    if Param.Kind = pkVarPositional then
      { named arguments don't refer to '*args'-like parameters }
      Continue;
    if NsFind(Kwargs, Param.Name, ArgVal) then
    begin
      { so that at the end only unknown names are left }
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
        { the first one is enough for the message }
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
  { __new__ is a static method, so read it in the normal way }
  if MethodName = '__new__' then
    Meth := PyGetAttrDef(Cls, MethodName, nil)
  else if not MroLookup(Cls, MethodName, Meth) then
    Meth := nil;
  { methods in C say nothing about their parameters }
  if (Meth = nil) or IsNonUserDefinedCallable(Meth) then
    Exit(nil);
  if MethodName <> '__new__' then
  begin
    { _descriptor_get(meth, cls) }
    { bind it, so that self is dropped later }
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
    { the copy is needed, since the place is deleted }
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
  { self, for a method }
  if Length(ExtraArgs) > 0 then
    PartialArgs := Concat(ExtraArgs, PartialArgs);
  { find out which parameters have got a value }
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
    { the old list stays, the new one shrinks and changes }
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
      { stay in order after those that were moved }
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
  { self must be there and must take a position }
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
    IsNonUserDefinedCallable(Obj) or (Obj = PyTypeClass) or (Obj = PyObjectClass);
end;

function SignatureIsFunctionLike(Obj: TPyObj): Boolean;
begin
  { duck types of FunctionType (Cython functions) are not modelled }
  Result := False;
  { no effect: this keeps the compiler quiet about Obj }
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
  { no self parameter so far }
  SelfParameter := -1;
  if Signature = '' then
    Exit(Signature);
  Parts := Signature.Split([#10]);
  Lines := nil;
  { empty lines would confuse the tokenizer }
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
      { the dollar sign marks self and is no Python }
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
  { all in one line }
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
  { a C function has no annotations }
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
    { the first part can be in three places, tried in this order }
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
    { only simple values can stand as a default }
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
    { a.b.c is nested from the right, so collect the names backwards }
    if T = 'Attribute' then
    begin
      Names := nil;
      N := Node;
      while AstNodeType(N) = 'Attribute' do
      begin
        Insert([AstGetField(N, 'attr').StringValue], Names, 0);
        N := AstGetField(N, 'value');
      end;
      { something else than plain names, such as a call }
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
      { only whole numbers can be folded }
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
    { a plain value }
    Result := AstLiteralEvalNode(Node);
  end;

  procedure P(const NameNode, DefaultNode: TJsonValue);
  var
    Name: string;
    Def: TPyObj;
  begin
    { this checks for an annotation as well }
    Name := ParseName(NameNode);
    Def := nil;
    { null stands for a missing default }
    if DefaultNode.Kind <> jkNull then
    begin
      try
        Def := PyData(Rewrite(DefaultNode));
      except
        { a default that cannot be worked out makes the whole text bad }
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
  { this takes out the dollar sign too }
  CleanSignature := SignatureStripNonPythonSyntax(S, SelfParameter);
  { let the parser do the work, on a function made of it }
  Program_ := 'def foo' + CleanSignature + ': pass';
  Parsed := True;
  try
    Module := AstParse(Program_);
  except
    on ESyntaxError do
      Parsed := False;
  end;
  { raised here, so that the parser's own error is gone }
  if not Parsed then
    raise InvalidSig;
  F := AstGetField(Module, 'body').Items[0];
  Parameters := nil;
  ModuleObj := nil;
  MName := PyGetAttrDef(Obj, '__module__', nil);
  if IsStrObj(MName) then
  begin
    ModuleName := MName.Value.StringValue;
    { the defaults can use names from this module }
    if ModuleName <> '' then
      ModuleObj := InspectModule(ModuleName);
  end;
  Args := AstGetField(F, 'args');
  { non-keyword-only parameters }
  TotalNonKwArgs := Length(AstGetField(Args, 'posonlyargs').Items) +
    Length(AstGetField(Args, 'args').Items);
  Defaults := AstGetField(Args, 'defaults');
  { the defaults belong to the last ones }
  RequiredNonKwArgs := TotalNonKwArgs - Length(Defaults.Items);
  DefIdx := 0;
  Kind := pkPositionalOnly;
  A := AstGetField(Args, 'posonlyargs');
  for I := 0 to High(A.Items) do
  begin
    { no default yet }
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
    { this list has null where there is no default }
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
  { a text that the C code gives for this purpose }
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
    { nil when there is none }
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
  { the names of the parameters come first in this list }
  ArgNames := FuncCode.VarNames;
  PosOnlyCount := FuncCode.PosOnlyCount;
  Positional := Copy(ArgNames, 0, PosCount);
  KeywordOnlyCount := FuncCode.KwOnlyCount;
  { they follow after those with a position }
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
  { so many are still to come }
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
      { one less }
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
    { its name comes after all others }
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
    { after *args, if that exists }
    Index := PosCount + KeywordOnlyCount;
    if (FuncCode.Flags and CO_VARARGS) <> 0 then
      Inc(Index);
    Name := ArgNames[Index];
    Add(MakeParameter(Name, pkVarKeyword, nil, AnnOf(Name)));
  end;
  { a pure Python function: the parameters are not validated }
  Result := MakeSignature(Parameters, AnnOf('return'), False);
  { no effect: the parameter is only there as in Python }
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
    { the same settings, for another object }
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
    { self is given already, so it is not shown }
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
    { what happens when the class is called }
    Call := SignatureGetUserDefinedMethod(PyTypeOf(Obj), '__call__');
    if Call <> nil then
      Exit(GetSignatureOf(Call));
    New := SignatureGetUserDefinedMethod(Obj, '__new__');
    Init := SignatureGetUserDefinedMethod(Obj, '__init__');
    { go through the MRO for a user-defined pure Python __new__ or
      __init__ }
    Mro := ComputeMro(Obj);
    for I := 0 to High(Mro) do
    { the class that is nearer decides between the two }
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
    { High - 1 leaves out "object" at the end }
    for I := 0 to High(Mro) - 1 do
    begin
      Base := Mro[I];
      TextSig := PyGetAttrDef(Base, '__text_signature__', nil);
      if (Base.Builtin) and (Base.TextSig <> '') then
        Exit(SignatureFromStr(Base, Base.TextSig, True));
      { no effect: this keeps the compiler quiet }
      if TextSig = nil then ;
    end;
    { the last option: is its __init__ object.__init__ or type.__init__? }
    { only a metaclass has "type" in its list }
    HasType := InObjs(Mro, PyTypeClass);
    if not HasType then
    begin
      { a class (not a metaclass), but no user-defined __init__ or
        __new__ for it }
      MroLookup(Obj, '__init__', InitObj);
      MroLookup(Obj, '__new__', NewObj_);
      if (InitObj <> nil) and (InitObj.Cls = PyObjectClass) and
        (NewObj_ <> nil) and (NewObj_.Cls = PyObjectClass) then
        { the signature of the 'object' builtin }
        Exit(GetSignatureOf(PyObjectClass));
      raise ValueErr(Format('no signature found for builtin type %s',
        [PyRepr(Obj)]));
    end;
  end
  else
  begin
    { an object with __call__ }
    if MroLookup(PyTypeOf(Obj), '__call__', Call) then
    begin
      { bind it to the object, so that self is dropped }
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

end.
