unit CopyReg;

{ CopyReg - Pascal port of Python's copyreg module.

  Ported from CPython 3.12 Lib/copyreg.py: the dispatch
  table for pickle reduction functions
  (pickle()/dispatch_table), constructor validation, and
  the extension-code registry (add_extension/
  remove_extension/clear_extension_cache with CPython
  error messages).

  The object model: the module copyreg of the PyObjects model is
  Lib/copyreg.py of CPython 3.12.13 (copyreg_source.inc, written by
  src/copyreg_model_goldens.py), and its functions pickle, constructor,
  _reconstructor, _reduce_ex, __newobj__, __newobj_ex__ and _slotnames
  are translated below over the model (CrPickle ... CrSlotNames), with
  object.__getstate__'s default (CrObjectGetState) and object.__new__'s
  checks of excess arguments and non-types. For Copy, CrObjectReduceEx
  is object.__reduce_ex__: copyreg._reduce_ex below protocol 2 and
  reduce_newobj of Objects/typeobject.c from 2. Deviations:
  - the model's dispatch_table is kept here (CrDispatchGet): the
    module's dispatch_table stays the empty dict (the value model has
    no dict with class keys);
  - pickle(complex, pickle_complex, complex), _HEAPTYPE and _new_type
    are set after the source runs (the model runs no calls of Python
    functions and no 1<<9); pickle_union is not registered (no class
    for types.UnionType);
  - base.__flags__ & _HEAPTYPE is read as the class's Builtin flag;
  - _reconstructor with a base other than object and _reduce_ex of an
    instance of a subclass of a built-in other than object raise
    EPyObjectsError (base.__new__(cls, state), base(self));
  - a model instance keeps its slot values in its namespace, so
    object.__getstate__ takes the names of _slotnames as the slots and
    the rest as the __dict__.

  Documented gaps and adaptations of the Pascal API:
  - Reduction functions of RegisterPickleReducer are method
    pointers taking and returning TJsonValue (the reduce tuple
    encoded as a JsonArray [callable-name, args, state?]); the
    constructor_ob argument of pickle() is represented by
    RegisterConstructor(Ok) validation only.
  - The extension cache populated by CPython's pickle
    module is modelled with CacheExtensionObject /
    GetExtensionCached helpers (documented additions);
    extension codes resolve to (module, name) pairs.
  - add_extension's int(code) conversion is mirrored by
    AddExtensionStr: ASCII whitespace, sign, digits with
    single underscores, CPython's invalid-literal ValueError
    text (Unicode digits and whitespace are not accepted).
  - ClearExtensionRegistry empties the registry (a
    Pascal-ergonomic addition; CPython code clears the
    module dicts directly).
  The extension registry is checked against 1500 scripted
  goldens recorded from CPython 3.12.13
  (src/copyreg_goldens.py), the object model against 117 steps
  (src/copyreg_model_goldens.py). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, PyErrors, PyObjects;

type
  ECopyRegError = class(Exception);
  ECopyRegTypeError = class(ECopyRegError);
  ECopyRegValueError = class(ECopyRegError);

  TReducerFunc = function(const V: TJsonValue): TJsonValue
    of object;

  TExtensionKey = record
    ModuleName: string;
    ObjName: string;
  end;

procedure RegisterPickleReducer(ClassType: TClass;
  Func: TReducerFunc);
procedure RegisterConstructor(Callable: Boolean);
function LookupReducer(ClassType: TClass): TReducerFunc;
function DispatchCount: Integer;
procedure ClearDispatchTable;

procedure AddExtension(const ModuleName, ObjName: string;
  Code: Int64);
procedure AddExtensionStr(const ModuleName, ObjName,
  CodeStr: string);
procedure RemoveExtension(const ModuleName, ObjName: string;
  Code: Int64);
procedure ClearExtensionCache;
{ _extension_registry.clear(); _inverted_registry.clear() - a
  Pascal-ergonomic addition for tests and embedders (CPython code
  reaches the module dicts directly) }
procedure ClearExtensionRegistry;
function ExtensionCount: Integer;
function ExtensionCodeFor(const ModuleName,
  ObjName: string; out Code: Int64): Boolean;
function ExtensionKeyFor(Code: Int64;
  out Key: TExtensionKey): Boolean;
function ExtensionCacheCount: Integer;
procedure CacheExtensionObject(Code: Int64;
  const V: TJsonValue);
function GetExtensionCached(Code: Int64;
  out V: TJsonValue): Boolean;

{ ---- the object model (see the header) ---- }

{ copyreg as the object model runs it: Lib/copyreg.py, with the
  functions below in place of its Python ones }
function CopyRegModule: TPyObj;
{ copyreg._slotnames(Cls): a list of str (cached in Cls.__slotnames__) }
function CrSlotNames(Cls: TPyObj): TPyObj;
{ copyreg.__newobj__(Cls, *Args) }
function CrNewObj(Cls: TPyObj; const Args: TPyObjArray): TPyObj;
{ copyreg.__newobj_ex__(Cls, Args, Kwargs) }
function CrNewObjEx(Cls: TPyObj; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
{ copyreg._reconstructor(Cls, Base, State) }
function CrReconstructor(Cls, Base, State: TPyObj): TPyObj;
{ copyreg._reduce_ex(Obj, Proto): the tuple (_reconstructor, args) or
  (_reconstructor, args, state) }
function CrReduceEx(Obj: TPyObj; Proto: Int64): TPyObj;
{ object.__getstate__(Obj) of the model: None, the __dict__, or
  (dict-or-None, slots) }
function CrObjectGetState(Obj: TPyObj): TPyObj;
{ object.__reduce_ex__(Obj, Proto) of the model: copyreg._reduce_ex
  for protocols 0 and 1, reduce_newobj's (copyreg.__newobj__, (cls,),
  state, None, None) from 2; a bound method's __reduce__ gives
  (getattr, (self, name)) }
function CrObjectReduceEx(Obj: TPyObj; Proto: Int64): TPyObj;
{ the items of a dict whose keys are strings, a dict of the model or a
  value; False for anything else }
function CrDictItems(D: TPyObj; out Items: TPyNamespace): Boolean;
{ copyreg.pickle(ObType, Func) and copyreg.constructor(Obj) }
procedure CrPickle(ObType, Func: TPyObj);
procedure CrConstructor(Obj: TPyObj);
{ copyreg.dispatch_table.get(ObType), nil when it has none }
function CrDispatchGet(ObType: TPyObj): TPyObj;

implementation

uses
  StringX;

type
  TDispatchEntry = record
    ClassType: TClass;
    Func: TReducerFunc;
  end;

  TExtensionEntry = record
    Key: TExtensionKey;
    Code: Int64;
  end;

  TCacheEntry = record
    Code: Int64;
    Value: TJsonValue;
  end;

var
  GDispatch: array of TDispatchEntry;
  GExtensions: array of TExtensionEntry;
  GCache: array of TCacheEntry;

function KeyRepr(const Key: TExtensionKey): string;
begin
  Result := '(' + PythonReprStr(Key.ModuleName) + ', ' +
    PythonReprStr(Key.ObjName) + ')';
end;

procedure RegisterPickleReducer(ClassType: TClass;
  Func: TReducerFunc);
var
  I: Integer;
begin
  { the nearest thing to "not callable" in Pascal }
  if TMethod(Func).Code = nil then
    raise ECopyRegTypeError.Create(
      'reduction functions must be callable');
  { a function that exists for the class is replaced }
  for I := 0 to High(GDispatch) do
    if GDispatch[I].ClassType = ClassType then
    begin
      GDispatch[I].Func := Func;
      Exit;
    end;
  SetLength(GDispatch, Length(GDispatch) + 1);
  GDispatch[High(GDispatch)].ClassType := ClassType;
  GDispatch[High(GDispatch)].Func := Func;
end;

procedure RegisterConstructor(Callable: Boolean);
begin
  if not Callable then
    raise ECopyRegTypeError.Create(
      'constructors must be callable');
end;

function LookupReducer(ClassType: TClass): TReducerFunc;
var
  I: Integer;
begin
  { no function: both halves of the method pointer are nil }
  FillChar(Result, SizeOf(Result), 0);
  for I := 0 to High(GDispatch) do
    if GDispatch[I].ClassType = ClassType then
      Exit(GDispatch[I].Func);
end;

function DispatchCount: Integer;
begin
  Result := Length(GDispatch);
end;

procedure ClearDispatchTable;
begin
  GDispatch := nil;
end;

function FindExtensionByKey(const ModuleName,
  ObjName: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GExtensions) do
    if (GExtensions[I].Key.ModuleName = ModuleName) and
      (GExtensions[I].Key.ObjName = ObjName) then
      Exit(I);
end;

function FindExtensionByCode(Code: Int64): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GExtensions) do
    if GExtensions[I].Code = Code then
      Exit(I);
end;

procedure AddExtension(const ModuleName, ObjName: string;
  Code: Int64);
var
  Key: TExtensionKey;
  IdxKey, IdxCode: Integer;
begin
  if (Code < 1) or (Code > $7FFFFFFF) then
    raise ECopyRegValueError.Create('code out of range');
  Key.ModuleName := ModuleName;
  Key.ObjName := ObjName;
  IdxKey := FindExtensionByKey(ModuleName, ObjName);
  IdxCode := FindExtensionByCode(Code);
  { the same pair once more }
  if (IdxKey >= 0) and (IdxCode >= 0) and
    (GExtensions[IdxKey].Code = Code) and
    (GExtensions[IdxCode].Key.ModuleName = ModuleName) and
    (GExtensions[IdxCode].Key.ObjName = ObjName) then
    Exit; { redundant registration is benign }
  { the pair is known under another code }
  if IdxKey >= 0 then
    raise ECopyRegValueError.Create(Format(
      'key %s is already registered with code %d',
      [KeyRepr(Key), GExtensions[IdxKey].Code]));
  { the code belongs to another pair }
  if IdxCode >= 0 then
    raise ECopyRegValueError.Create(Format(
      'code %d is already in use for key %s',
      [Code, KeyRepr(GExtensions[IdxCode].Key)]));
  SetLength(GExtensions, Length(GExtensions) + 1);
  GExtensions[High(GExtensions)].Key := Key;
  GExtensions[High(GExtensions)].Code := Code;
end;

procedure AddExtensionStr(const ModuleName, ObjName,
  CodeStr: string);
{ add_extension's int(code) for a str: surrounding whitespace, an
  optional sign, decimal digits with single underscores between them
  (leading zeros allowed); anything else is CPython's ValueError.
  Values beyond Int64 are clamped - they are out of range either way. }
var
  Code: Int64;
  I, A, B: Integer;
  Neg, PrevDigit: Boolean;
  S: string;

  procedure Invalid;
  begin
    raise ECopyRegValueError.Create(Format(
      'invalid literal for int() with base 10: %s',
      [PythonReprStr(CodeStr)]));
  end;

  function IsWs(C: Char): Boolean;
  begin
    Result := (C = ' ') or ((C >= #9) and (C <= #13)) or
      ((C >= #28) and (C <= #31));
  end;

begin
  S := CodeStr;
  A := 1;
  B := Length(S);
  { white space at both ends }
  while (A <= B) and IsWs(S[A]) do
    Inc(A);
  while (B >= A) and IsWs(S[B]) do
    Dec(B);
  Neg := False;
  Code := 0;
  I := A;
  if (I <= B) and ((S[I] = '-') or (S[I] = '+')) then
  begin
    Neg := S[I] = '-';
    Inc(I);
  end;
  { nothing but a sign, or nothing at all }
  if I > B then
    Invalid;
  PrevDigit := False;
  while I <= B do
  begin
    if S[I] = '_' then
    begin
      { an underscore has to stand between two digits }
      if (not PrevDigit) or (I = B) then
        Invalid;
      PrevDigit := False;
    end
    else if (S[I] >= '0') and (S[I] <= '9') then
    begin
      { the limit keeps the number within Int64; it is out of range anyway }
      if Code < 1000000000000 then
        Code := Code * 10 + (Ord(S[I]) - Ord('0'));
      PrevDigit := True;
    end
    else
      Invalid;
    Inc(I);
  end;
  if Neg then
    Code := -Code;
  AddExtension(ModuleName, ObjName, Code);
end;

procedure RemoveExtension(const ModuleName, ObjName: string;
  Code: Int64);
var
  IdxKey, IdxCode, I: Integer;
  Key: TExtensionKey;
begin
  Key.ModuleName := ModuleName;
  Key.ObjName := ObjName;
  IdxKey := FindExtensionByKey(ModuleName, ObjName);
  IdxCode := FindExtensionByCode(Code);
  { name and code must belong to the same entry }
  if (IdxKey < 0) or (IdxCode < 0) or (IdxKey <> IdxCode) then
    raise ECopyRegValueError.Create(Format(
      'key %s is not registered with code %d',
      [KeyRepr(Key), Code]));
  { close the gap }
  for I := IdxKey to High(GExtensions) - 1 do
    GExtensions[I] := GExtensions[I + 1];
  SetLength(GExtensions, Length(GExtensions) - 1);
  { the object in the cache goes with its code }
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      { the order does not matter, so the last one fills the gap }
      GCache[I] := GCache[High(GCache)];
      SetLength(GCache, Length(GCache) - 1);
      Break;
    end;
end;

procedure ClearExtensionRegistry;
begin
  GExtensions := nil;
end;

procedure ClearExtensionCache;
begin
  GCache := nil;
end;

function ExtensionCount: Integer;
begin
  Result := Length(GExtensions);
end;

function ExtensionCodeFor(const ModuleName,
  ObjName: string; out Code: Int64): Boolean;
var
  Idx: Integer;
begin
  Idx := FindExtensionByKey(ModuleName, ObjName);
  Result := Idx >= 0;
  if Result then
    Code := GExtensions[Idx].Code
  else
    Code := 0;
end;

function ExtensionKeyFor(Code: Int64;
  out Key: TExtensionKey): Boolean;
var
  Idx: Integer;
begin
  Idx := FindExtensionByCode(Code);
  Result := Idx >= 0;
  if Result then
    Key := GExtensions[Idx].Key
  else
  begin
    Key.ModuleName := '';
    Key.ObjName := '';
  end;
end;

function ExtensionCacheCount: Integer;
begin
  Result := Length(GCache);
end;

procedure CacheExtensionObject(Code: Int64;
  const V: TJsonValue);
var
  I: Integer;
begin
  { an object that exists for the code is replaced }
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      GCache[I].Value := V;
      Exit;
    end;
  SetLength(GCache, Length(GCache) + 1);
  GCache[High(GCache)].Code := Code;
  GCache[High(GCache)].Value := V;
end;

function GetExtensionCached(Code: Int64;
  out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := JsonNull;
  for I := 0 to High(GCache) do
    if GCache[I].Code = Code then
    begin
      V := GCache[I].Value;
      Exit(True);
    end;
end;

{ ---- the object model ---- }

{$I copyreg_source.inc}

const
  NL = #10;

var
  CrMod: TPyObj = nil;
  CrGeneration: Integer = -1;
  { dispatch_table of the model: classes and their reduction functions }
  DispatchKeys, DispatchFuncs: TPyObjArray;

function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function ModelErr(const Msg: string): EPyObjectsError;
begin
  Result := EPyObjectsError.Create(Msg);
end;

function Truth(O: TPyObj): Boolean;
begin
  { the same rules as bool() in Python }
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
  { any other object counts as true }
  Result := True;
end;

function ObjectAttr(const Name: string): TPyObj;
begin
  if not NsFind(PyObjectClass.Dict, Name, Result) then
    raise ModelErr('no object.' + Name);
end;

procedure EnsureModule;
begin
  { loaded for the first time, or again after a reset of the model }
  if (CrMod = nil) or (CrGeneration <> PyObjectsGeneration) then
    PyModule('copyreg');
end;

function CopyRegModule: TPyObj;
begin
  EnsureModule;
  Result := CrMod;
end;

function ModFunc(const Name: string): TPyObj;
begin
  EnsureModule;
  Result := PyGetAttr(CrMod, Name);
end;

{ ---- dispatch_table, pickle, constructor ---- }

function CrDispatchGet(ObType: TPyObj): TPyObj;
var
  I: Integer;
begin
  EnsureModule;
  { compared by identity, as each class exists once }
  for I := 0 to High(DispatchKeys) do
    if DispatchKeys[I] = ObType then
      Exit(DispatchFuncs[I]);
  Result := nil;
end;

procedure DispatchSet(ObType, Func: TPyObj);
var
  I: Integer;
begin
  { a function that exists for the class is replaced }
  for I := 0 to High(DispatchKeys) do
    if DispatchKeys[I] = ObType then
    begin
      DispatchFuncs[I] := Func;
      Exit;
    end;
  AddObj(DispatchKeys, ObType);
  AddObj(DispatchFuncs, Func);
end;

procedure CrConstructor(Obj: TPyObj);
begin
  if not PyCallable(Obj) then
    raise TypeErr('constructors must be callable');
end;

procedure CrPickle(ObType, Func: TPyObj);
begin
  EnsureModule;
  if not PyCallable(Func) then
    raise TypeErr('reduction functions must be callable');
  DispatchSet(ObType, Func);
end;

function Pickle_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('pickle', Args, Kwargs, ['ob_type', 'pickle_function',
    'constructor_ob'], 2, False);
  CrPickle(Args[0], Args[1]);
  { The constructor_ob function is a vestige of safe for unpickling.
    There is no reason for the caller to pass it anymore. }
  if (Length(Args) > 2) and not IsNone(Args[2]) then
    CrConstructor(Args[2]);
  Result := PyNone;
end;

function Constructor_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('constructor', Args, Kwargs, ['object'], 1, False);
  CrConstructor(Args[0]);
  Result := PyNone;
end;

{ ---- object.__new__ of the model ---- }

{ X.__new__(Cls, *Args, **Kwargs), X the class of the MRO of Cls (or of
  type(Cls)) that defines __new__ }
function CallNew(Cls: TPyObj; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  New, Init, T, C: TPyObj;
  Mro: TPyObjArray;
  All: TPyObjArray;
  I: Integer;
begin
  if Cls.Kind <> okClass then
  begin
    { cls.__new__ of an object that is not a class: the static __new__ of
      its type, which refuses it }
    T := PyTypeOf(Cls);
    Mro := ComputeMro(T);
    for C in Mro do
      if NsFind(C.Dict, '__new__', New) then
        raise TypeErr(Format('%s.__new__(X): X is not a type object (%s)',
          [C.Name, T.Name]));
    raise TypeErr(Format('''%s'' object has no attribute ''__new__''',
      [T.Name]));
  end;
  if not MroLookup(Cls, '__new__', New) then
    raise ModelErr('no __new__');
  { the class uses the __new__ of object }
  if New = ObjectAttr('__new__') then
  begin
    { object_new: excess arguments need an __init__ of the class }
    if (Length(Args) > 0) or (Length(Kwargs.Names) > 0) then
      if MroLookup(Cls, '__init__', Init) and
        (Init = ObjectAttr('__init__')) then
        raise TypeErr(Format('%s() takes no arguments', [Cls.Name]));
    Exit(PyNewInstance(Cls));
  end;
  if New.Kind = okBuiltin then
    raise ModelErr(Format('the model cannot make instances of %s',
      [Cls.Name]));
  { __new__ is a static method, so take the function out }
  if New.Kind = okStaticMethod then
    New := New.Func;
  { the class itself is the first argument }
  All := TPyObjArray.Create(Cls);
  for I := 0 to High(Args) do
    AddObj(All, Args[I]);
  Result := PyCall(New, All, Kwargs);
end;

function CrNewObj(Cls: TPyObj; const Args: TPyObjArray): TPyObj;
begin
  Result := CallNew(Cls, Args, Default(TPyNamespace));
end;

function CrNewObjEx(Cls: TPyObj; const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  Result := CallNew(Cls, Args, Kwargs);
end;

function ItemsOf(O: TPyObj): TPyObjArray;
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
  raise TypeErr(Format('''%s'' object is not iterable', [O.TypeName]));
end;

function CrDictItems(D: TPyObj; out Items: TPyNamespace): Boolean;
var
  V, Keys, Values: TJsonValue;
  Tag: string;
  I: Integer;
begin
  Items := Default(TPyNamespace);
  Result := True;
  if D.Kind = okDict then
  begin
    for I := 0 to High(D.Dict.Names) do
      PyObjects.NsSet(Items, D.Dict.Names[I], D.Dict.Objs[I]);
    Exit;
  end;
  if (D.Kind <> okData) or (D.Value.Kind <> jkObject) then
    Exit(False);
  V := D.Value;
  Tag := PyObjects.JGet(V, '_lit').StringValue;
  if Tag = '' then
  begin
    { a plain value: its keys are the keys }
    for I := 0 to High(V.Keys) do
      PyObjects.NsSet(Items, V.Keys[I], PyObjects.PyData(V.Values[I]));
    Exit;
  end;
  if Tag <> 'dict' then
    Exit(False);
  { a dict display: the keys and the values are lists }
  Keys := PyObjects.JGet(V, 'keys');
  Values := PyObjects.JGet(V, 'values');
  for I := 0 to High(Keys.Items) do
  begin
    if Keys.Items[I].Kind <> jkString then
      Exit(False);
    PyObjects.NsSet(Items, Keys.Items[I].StringValue,
      PyObjects.PyData(Values.Items[I]));
  end;
end;

function NewObj_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('__newobj__', Args, Kwargs, ['cls'], 1, True);
  { all arguments but the class }
  Result := CrNewObj(Args[0], Copy(Args, 1, MaxInt));
end;

function NewObjEx_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Kw: TPyNamespace;
begin
  PyCheckArgs('__newobj_ex__', Args, Kwargs, ['cls', 'args', 'kwargs'], 3,
    False);
  if not CrDictItems(Args[2], Kw) then
    { the message Python gives for a wrong "**" }
    raise TypeErr(Format('argument after ** must be a mapping, not %s',
      [Args[2].TypeName]));
  Result := CrNewObjEx(Args[0], ItemsOf(Args[1]), Kw);
end;

{ ---- _reconstructor ---- }

function CrReconstructor(Cls, Base, State: TPyObj): TPyObj;
var
  New: TPyObj;
begin
  if Base = PyObjectClass then
  begin
    { obj = object.__new__(cls) }
    if Cls.Kind <> okClass then
      raise TypeErr(Format('object.__new__(X): X is not a type object (%s)',
        [PyTypeOf(Cls).Name]));
    { a built-in type with a __new__ of its own needs that one }
    if MroLookup(Cls, '__new__', New) and (New.Kind = okBuiltin) and
      (New <> ObjectAttr('__new__')) then
      raise TypeErr(Format('object.__new__(%s) is not safe, use %s.__new__()',
        [Cls.Name, New.SelfObj.Name]));
    Result := PyNewInstance(Cls);
  end
  else
    { obj = base.__new__(cls, state); base.__init__(obj, state) }
    raise ModelErr(Format('the model cannot make a %s from a %s',
      [Cls.Name, Base.Name]));
end;

function Reconstructor_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_reconstructor', Args, Kwargs, ['cls', 'base', 'state'], 3,
    False);
  Result := CrReconstructor(Args[0], Args[1], Args[2]);
end;

{ ---- _slotnames ---- }

function CrSlotNames(Cls: TPyObj): TPyObj;
var
  Names: array of TJsonValue;
  Slots: TPyObjArray;
  Mro: TPyObjArray;
  C, S, Cached: TPyObj;
  Name, Stripped: string;
begin
  { Get the value from a cache in the class if possible }
  if NsFind(Cls.Dict, '__slotnames__', Cached) and not IsNone(Cached) then
    Exit(Cached);
  { Not cached -- calculate the value }
  Names := nil;
  if PyHasAttr(Cls, '__slots__') then
  begin
    { Slots found -- gather slot names from all base classes }
    Mro := ComputeMro(Cls);
    for C in Mro do
      { only a class with __slots__ of its own }
      if NsFind(C.Dict, '__slots__', S) then
      begin
        { if class has a single slot, it can be given as a string }
        if IsStrObj(S) then
          Slots := TPyObjArray.Create(S)
        else
          Slots := ItemsOf(S);
        for S in Slots do
        begin
          Name := S.Value.StringValue;
          { special descriptors }
          if (Name = '__dict__') or (Name = '__weakref__') then
            Continue
          { mangled names }
          else if Name.StartsWith('__') and not Name.EndsWith('__') then
          begin
            Stripped := C.Name;
            { the name of the class without the underscores in front }
            while (Stripped <> '') and (Stripped[1] = '_') do
              Delete(Stripped, 1, 1);
            { as Python stores a private name: _Class__name }
            if Stripped <> '' then
            begin
              SetLength(Names, Length(Names) + 1);
              Names[High(Names)] := JsonString('_' + Stripped + Name);
            end
            { a class named with underscores only: the name stays as it is }
            else
            begin
              SetLength(Names, Length(Names) + 1);
              Names[High(Names)] := JsonString(Name);
            end;
          end
          else
          begin
            SetLength(Names, Length(Names) + 1);
            Names[High(Names)] := JsonString(Name);
          end;
        end;
      end;
  end;
  Result := PyData(JsonArray(Names));
  { Cache the outcome in the class if at all possible: a built-in class
    refuses it }
  if not Cls.Builtin then
    NsSet(Cls.Dict, '__slotnames__', Result);
end;

function SlotNames_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_slotnames', Args, Kwargs, ['cls'], 1, False);
  Result := CrSlotNames(Args[0]);
end;

{ ---- object.__getstate__ and _reduce_ex ---- }

function InNames(const Names: TPyObjArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I].Value.StringValue = S then
      Exit(True);
  Result := False;
end;

function CrObjectGetState(Obj: TPyObj): TPyObj;
var
  SlotNames: TPyObjArray;
  State, V: TPyObj;
  Dict, Slots: TPyNamespace;
  I: Integer;
begin
  { object_getstate_default: the instance's attributes that are not
    slots are its __dict__ }
  if Obj.Kind <> okInstance then
    Exit(PyNone);
  { the names of all slots, whose values also lie in the dict here }
  SlotNames := ItemsOf(CrSlotNames(Obj.Cls));
  Dict := Default(TPyNamespace);
  Slots := Default(TPyNamespace);
  for I := 0 to High(Obj.Dict.Names) do
    if not InNames(SlotNames, Obj.Dict.Names[I]) then
      NsSet(Dict, Obj.Dict.Names[I], Obj.Dict.Objs[I]);
  { as in Python, None in place of an empty dict }
  if Length(Dict.Names) = 0 then
    State := PyNone
  else
    State := PyDictOf(Dict);
  { the slots that have a value }
  for I := 0 to High(SlotNames) do
    if NsFind(Obj.Dict, SlotNames[I].Value.StringValue, V) then
      NsSet(Slots, SlotNames[I].Value.StringValue, V);
  if Length(Slots.Names) > 0 then
    { a pair tells the state of the slots from that of the dict }
    State := PyTupleOf(TPyObjArray.Create(State, PyDictOf(Slots)));
  Result := State;
end;

function CrReduceEx(Obj: TPyObj; Proto: Int64): TPyObj;
var
  Cls, Base, New, State, GetState, Dict, Own, Rec: TPyObj;
  Mro: TPyObjArray;
  Found: Boolean;
begin
  EnsureModule;
  { protocols 2 and up are not for this function }
  if not (Proto < 2) then
    raise EPyAssertionError.Create('');
  Cls := PyTypeOf(Obj);
  Mro := ComputeMro(Cls);
  Found := False;
  Base := nil;
  for Base in Mro do
  begin
    { hasattr(base, '__flags__') and not base.__flags__ & _HEAPTYPE }
    if Base.Builtin then
    begin
      Found := True;
      Break;
    end;
    { also found where the base has __new__ of its own }
    New := PyGetAttr(Base, '__new__');
    if (New.Kind = okBuiltin) and (New.SelfObj = Base) then
    begin
      Found := True;
      Break;
    end;
  end;
  if not Found then
    Base := PyObjectClass; { not really reachable }
  if Base = PyObjectClass then
    State := PyNone
  else
  begin
    if Base = Cls then
      raise TypeErr(Format('cannot pickle %s object',
        [PythonReprStr(Cls.Name)]));
    { state = base(self) }
    raise ModelErr(Format('the model cannot call %s with a %s',
      [Base.Name, Cls.Name]));
  end;
  { getstate = self.__getstate__: object's in 3.12, or the class's }
  if not MroLookup(Cls, '__getstate__', GetState) then
    raise ModelErr('no __getstate__');
  if (GetState = ObjectAttr('__getstate__')) and
    Truth(PyGetAttrDef(Obj, '__slots__', PyNone)) then
    raise TypeErr('a class that defines __slots__ without ' +
      'defining __getstate__ cannot be pickled');
  if GetState = ObjectAttr('__getstate__') then
    Dict := CrObjectGetState(Obj)
  else
    Dict := PyCall(PyGetAttr(Obj, '__getstate__'), nil,
      Default(TPyNamespace));
  Own := PyTupleOf(TPyObjArray.Create(Cls, Base, State));
  Rec := ModFunc('_reconstructor');
  { a state that is empty or false is left out }
  if Truth(Dict) then
    Result := PyTupleOf(TPyObjArray.Create(Rec, Own, Dict))
  else
    Result := PyTupleOf(TPyObjArray.Create(Rec, Own));
end;

{ reduce_newobj of Objects/typeobject.c, for an object without
  __getnewargs_ex__ and __getnewargs__ }
{ _PyObject_GetNewArguments: the arguments for __new__ that __getnewargs_ex__
  or __getnewargs__ of the object gives. False when it has neither. }
function GetNewArguments(Obj: TPyObj; out Args: TPyObjArray;
  out Kwargs: TPyObj): Boolean;
var
  G, R: TPyObj;

  function IsTuple(O: TPyObj): Boolean;
  begin
    Result := PyObjects.PyTypeOf(O).Name = 'tuple';
  end;

begin
  Args := nil;
  Kwargs := nil;
  Result := True;
  if PyObjects.MroLookup(Obj.Cls, '__getnewargs_ex__', G) then
  begin
    R := PyObjects.PyCall(G, TPyObjArray.Create(Obj), Default(TPyNamespace));
    if not IsTuple(R) then
      raise TypeErr(Format('__getnewargs_ex__ should return a tuple, ' +
        'not ''%s''', [PyObjects.PyTypeOf(R).Name]));
    Args := ItemsOf(R);
    if Length(Args) <> 2 then
      raise EPyValueError.CreateFmt('__getnewargs_ex__ should return a ' +
        'tuple of length 2, not %d', [Length(Args)]);
    R := Args[0];
    Kwargs := Args[1];
    if not IsTuple(R) then
      raise TypeErr(Format('first item of the tuple returned by ' +
        '__getnewargs_ex__ must be a tuple, not ''%s''',
        [PyObjects.PyTypeOf(R).Name]));
    if PyObjects.PyTypeOf(Kwargs).Name <> 'dict' then
      raise TypeErr(Format('second item of the tuple returned by ' +
        '__getnewargs_ex__ must be a dict, not ''%s''',
        [PyObjects.PyTypeOf(Kwargs).Name]));
    Args := ItemsOf(R);
    Exit;
  end;
  if PyObjects.MroLookup(Obj.Cls, '__getnewargs__', G) then
  begin
    R := PyObjects.PyCall(G, TPyObjArray.Create(Obj), Default(TPyNamespace));
    if not IsTuple(R) then
      raise TypeErr(Format('__getnewargs__ should return a tuple, ' +
        'not ''%s''', [PyObjects.PyTypeOf(R).Name]));
    Args := ItemsOf(R);
    Exit;
  end;
  Result := False;
end;

function ReduceNewObj(Obj: TPyObj): TPyObj;
var
  Cls, G, State, Func, Kwargs: TPyObj;
  Args, NewArgs: TPyObjArray;
  Names: TPyNamespace;
  I: Integer;
begin
  if Obj.Kind <> okInstance then
  begin
    if Obj.Kind = okModule then
      { object_getstate with required: a module is bigger than object }
      raise TypeErr(Format('cannot pickle %s object',
        [PythonReprStr(Obj.TypeName)]));
    raise ModelErr(Format('the model cannot reduce a %s', [Obj.TypeName]));
  end;
  Cls := Obj.Cls;
  Func := nil;
  NewArgs := nil;
  PyObjects.AddObj(NewArgs, Cls);
  Names := Default(TPyNamespace);
  if GetNewArguments(Obj, Args, Kwargs) and (Kwargs <> nil) and
    not CrDictItems(Kwargs, Names) then
    raise ModelErr('the model takes keywords from a dict of strings only');
  if Length(Names.Names) > 0 then
  begin
    { keywords need the other function }
    Func := ModFunc('__newobj_ex__');
    PyObjects.AddObj(NewArgs, PyObjects.PyTupleOf(Args));
    PyObjects.AddObj(NewArgs, Kwargs);
  end
  else
  begin
    Func := ModFunc('__newobj__');
    for I := 0 to High(Args) do
      PyObjects.AddObj(NewArgs, Args[I]);
  end;
  { state = object_getstate(obj, required) }
  if not MroLookup(Cls, '__getstate__', G) then
    raise ModelErr('no __getstate__');
  if G = ObjectAttr('__getstate__') then
    State := CrObjectGetState(Obj)
  else
    State := PyCall(PyGetAttr(Obj, '__getstate__'), nil,
      Default(TPyNamespace));
  { func, args, state, and no items of a list or a dict }
  G := PyObjects.PyTupleOf(NewArgs);
  Result := PyObjects.PyTupleOf(TPyObjArray.Create(Func, G, State, PyNone,
    PyNone));
end;

function CrObjectReduceEx(Obj: TPyObj; Proto: Int64): TPyObj;
var
  R: TPyObj;
begin
  EnsureModule;
  if Obj.Kind = okMethod then
    { method.__reduce__: (getattr, (self, name)) }
    Exit(PyTupleOf(TPyObjArray.Create(PyGetAttr(PyBuiltins, 'getattr'),
      PyTupleOf(TPyObjArray.Create(Obj.SelfObj, PyStr(Obj.Func.Name))))));
  { a class's own __reduce__ is called }
  { object.__reduce_ex__ respects a __reduce__ of the class }
  if (Obj.Kind = okInstance) and MroLookup(Obj.Cls, '__reduce__', R) and
    (R <> ObjectAttr('__reduce__')) then
    Exit(PyCall(PyGetAttr(Obj, '__reduce__'), nil, Default(TPyNamespace)));
  if Proto >= 2 then
    Result := ReduceNewObj(Obj)
  else
    Result := CrReduceEx(Obj, Proto);
end;

function ReduceEx_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_reduce_ex', Args, Kwargs, ['self', 'proto'], 2, False);
  { the assertion on the protocol needs a number }
  if (Args[1].Kind <> okData) or (Args[1].Value.Kind <> jkNumber) then
    raise ModelErr('the model compares only numbers');
  Result := CrReduceEx(Args[0], Trunc(Args[1].Value.NumberValue));
end;

{ ---- the module ---- }

procedure SetNative(Owner: TPyObj; const Name: string;
  Func: TPyNativeFunc);
var
  F: TPyObj;
begin
  if not NsFind(Owner.Dict, Name, F) then
    raise ModelErr(Format('no %s in %s', [Name, Owner.Name]));
  { the Python body stays for its source; calls go to the Pascal function }
  F.Native := Func;
end;

procedure AfterLoad(M: TPyObj);
var
  IntNew: TPyObj;
begin
  CrMod := M;
  { remembered, to notice a reset of the model }
  CrGeneration := PyObjectsGeneration;
  { the table begins empty with each load }
  DispatchKeys := nil;
  DispatchFuncs := nil;
  SetNative(M, 'pickle', @Pickle_);
  SetNative(M, 'constructor', @Constructor_);
  SetNative(M, '_reconstructor', @Reconstructor_);
  SetNative(M, '_reduce_ex', @ReduceEx_);
  SetNative(M, '__newobj__', @NewObj_);
  SetNative(M, '__newobj_ex__', @NewObjEx_);
  SetNative(M, '_slotnames', @SlotNames_);
  { pickle(complex, pickle_complex, complex) }
  CrPickle(PyGetAttr(PyBuiltins, 'complex'), PyGetAttr(M, 'pickle_complex'));
  { _HEAPTYPE = 1<<9; _new_type = type(int.__new__) }
  NsSet(M.Dict, '_HEAPTYPE', PyData(JsonInt(1 shl 9)));
  IntNew := PyGetAttr(PyGetAttr(PyBuiltins, 'int'), '__new__');
  NsSet(M.Dict, '_new_type', PyTypeOf(IntNew));
end;

initialization
  PyRegisterModuleSource('copyreg', 'copyreg.py', COPYREG_SOURCE,
    @AfterLoad);

end.
