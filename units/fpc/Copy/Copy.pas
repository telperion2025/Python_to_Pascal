unit Copy;

{ Copy - Pascal port of Python's copy module.

  The object model: the module copy of the PyObjects model is the
  definitions of Lib/copy.py of CPython 3.12.13 (copy_source.inc,
  written by src/copy_goldens.py), and copy, deepcopy, _reconstruct,
  _copy_immutable, _deepcopy_atomic and _keep_alive are translated below
  over the model (CpCopy, CpDeepCopy, CpReconstruct), with the
  _deepcopy_list/_tuple/_dict/_method helpers. They reduce through
  copyreg's dispatch_table and object.__reduce_ex__ (CrObjectReduceEx
  of CopyReg). Deviations:
  - _copy_dispatch and _deepcopy_dispatch are the type names of the
    model's values and objects; the module has no such dicts;
  - the items of a list, dict or tuple of the value model are values,
    so a copy shares them (identity inside a value is not observable);
  - memo is an okDict keyed by decimal ids; _keep_alive keeps a tuple;
  - _reconstruct calls Pascal functions, classes and getattr. The hooks
    of a class (__copy__, __deepcopy__, __reduce_ex__, __reduce__,
    __getstate__, __setstate__, __getnewargs_ex__, __getnewargs__, and
    append and __setitem__ for the items of a reduction) are called when
    they are written in Pascal (TPyObj.Native, PyMakeNative). The model
    does not run Python bodies: those raise EPyObjectsError.

  The TJsonValue API below (CopyValue, DeepCopyValue):

  Ported from CPython 3.12 Lib/copy.py: shallow copy()
  (_copy_dispatch semantics: atomic types returned as-is,
  list/dict shallow-copied) and deepcopy() with a memo
  (_deepcopy_dispatch: atomic types, list and dict
  transliterations, memo check/store with caller-supplied
  memo support).

  Documented gaps and adaptations:
  - Values are TJsonValue trees. There is no tuple/set/
    bytes/custom-object kind, so the __copy__/__deepcopy__/
    __reduce_ex__ hook paths and _reconstruct are not
    representable and never trigger here; every TJsonValue
    kind is copyable. ECopyError exists for parity with
    CPython's Error type (message 'un(shallow)copyable
    object of type ...' / 'un(deep)copyable ...').
  - Memo identity is the storage pointer of the source
    container's element array (record assignment aliases
    share storage, matching Python object identity for
    shared subtrees). Empty containers have no storage to
    key on, so a shared empty list/dict is copied twice
    instead of once (CPython memoizes it by id).
  - Cyclic structures are unrepresentable in the tree
    model, so memoisation happens after the recursive copy
    completes (CPython stores before recursing for cycles).
  - Shallow copies share nested container storage exactly
    as Python shares element objects. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, PyErrors, PyObjects, CopyReg;

type
  ECopyError = class(Exception);
  { backward-compat alias mirroring CPython's error = Error }
  ECopyErrorAlias = ECopyError;

  TCopyMemo = class
  private
    FKeys: array of Pointer;
    FSrcs: array of TJsonValue;
    FVals: array of TJsonValue;
  public
    constructor Create;
    function Count: Integer;
    procedure Clear;
    function Lookup(KeyPtr: Pointer;
      out V: TJsonValue): Boolean;
    procedure Store(KeyPtr: Pointer;
      const Src, Val: TJsonValue);
  end;

function CopyValue(const V: TJsonValue): TJsonValue;
function DeepCopyValue(const V: TJsonValue;
  Memo: TCopyMemo = nil): TJsonValue;

{ ---- the object model (see the header) ---- }

{ copy as the object model runs it: the definitions of Lib/copy.py,
  with the functions below in place of its Python ones }
function CopyModule: TPyObj;
{ copy.copy(X) }
function CpCopy(X: TPyObj): TPyObj;
{ copy.deepcopy(X, Memo); Memo nil or None for a new one, or an okDict
  whose keys are the decimal ids }
function CpDeepCopy(X: TPyObj; Memo: TPyObj = nil): TPyObj;
{ copy._reconstruct(X, Memo, Func, Args, State, ListIter, DictIter);
  Memo nil for a shallow copy; State, ListIter and DictIter nil or None }
function CpReconstruct(X, Memo, Func: TPyObj; const Args: TPyObjArray;
  State, ListIter, DictIter: TPyObj): TPyObj;

implementation

uses
  StringX;

constructor TCopyMemo.Create;
begin
  inherited Create;
  FKeys := nil;
  FSrcs := nil;
  FVals := nil;
end;

function TCopyMemo.Count: Integer;
begin
  Result := Length(FKeys);
end;

procedure TCopyMemo.Clear;
begin
  FKeys := nil;
  FSrcs := nil;
  FVals := nil;
end;

function TCopyMemo.Lookup(KeyPtr: Pointer;
  out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := JsonNull;
  { nil marks an empty array, which has no address to remember }
  if KeyPtr = nil then
    Exit;
  for I := 0 to High(FKeys) do
    if FKeys[I] = KeyPtr then
    begin
      V := FVals[I];
      Result := True;
      Exit;
    end;
end;

procedure TCopyMemo.Store(KeyPtr: Pointer;
  const Src, Val: TJsonValue);
begin
  { nil marks an empty array, which has no address to remember }
  if KeyPtr = nil then
    Exit;
  SetLength(FKeys, Length(FKeys) + 1);
  SetLength(FSrcs, Length(FSrcs) + 1);
  SetLength(FVals, Length(FVals) + 1);
  FKeys[High(FKeys)] := KeyPtr;
  { keeping Src keeps its array alive, so the address is not used again }
  FSrcs[High(FSrcs)] := Src;
  FVals[High(FVals)] := Val;
end;

function ArrayIdentityPtr(const V: TJsonValue): Pointer;
begin
  Result := nil;
  if V.Kind = jkArray then
  begin
    if Length(V.Items) > 0 then
      { the address of the first item stands for the identity of the array }
      Result := @V.Items[0];
  end
  else if V.Kind = jkObject then
  begin
    if Length(V.Values) > 0 then
      Result := @V.Values[0];
  end;
end;

function CopyValue(const V: TJsonValue): TJsonValue;
begin
  case V.Kind of
    jkArray:
      begin
        Result := V;
        { a new array, but the items themselves are shared }
        Result.Items := System.Copy(V.Items);
      end;
    jkObject:
      begin
        Result := V;
        Result.Keys := System.Copy(V.Keys);
        Result.Values := System.Copy(V.Values);
      end;
  else
    { numbers, strings and the like have nothing that could be shared }
    Result := V;
  end;
end;

function DeepCopyInternal(const V: TJsonValue;
  Memo: TCopyMemo): TJsonValue;
var
  Ptr: Pointer;
  Found: TJsonValue;
  I: Integer;
begin
  case V.Kind of
    jkArray:
      begin
        Ptr := ArrayIdentityPtr(V);
        { met before: the same copy again, so that shared parts stay shared }
        if Memo.Lookup(Ptr, Found) then
          Exit(Found);
        Result := JsonArray([]);
        for I := 0 to High(V.Items) do
        begin
          SetLength(Result.Items, Length(Result.Items) + 1);
          Result.Items[High(Result.Items)] :=
            DeepCopyInternal(V.Items[I], Memo);
        end;
        { a value can not contain itself, so storing at the end is enough }
        Memo.Store(Ptr, V, Result);
      end;
    jkObject:
      begin
        Ptr := ArrayIdentityPtr(V);
        if Memo.Lookup(Ptr, Found) then
          Exit(Found);
        Result := JsonObject([], []);
        for I := 0 to High(V.Keys) do
        begin
          SetLength(Result.Keys, Length(Result.Keys) + 1);
          SetLength(Result.Values, Length(Result.Values) + 1);
          Result.Keys[High(Result.Keys)] := V.Keys[I];
          Result.Values[High(Result.Values)] :=
            DeepCopyInternal(V.Values[I], Memo);
        end;
        Memo.Store(Ptr, V, Result);
      end;
  else
    { atomic: NoneType/bool/int/float/str (_deepcopy_atomic) }
    Result := V;
  end;
end;

function DeepCopyValue(const V: TJsonValue;
  Memo: TCopyMemo): TJsonValue;
var
  Owned: TCopyMemo;
begin
  if Memo = nil then
  begin
    { a memo of its own for this one call }
    Owned := TCopyMemo.Create;
    try
      Result := DeepCopyInternal(V, Owned);
    finally
      Owned.Free;
    end;
  end
  else
    Result := DeepCopyInternal(V, Memo);
end;

{ ---- the object model ---- }

{$I copy_source.inc}

const
  { the classes of _copy_dispatch that _copy_immutable copies, and those
    of _deepcopy_dispatch that _deepcopy_atomic copies, by type name }
  COPY_IMMUTABLE: array[0..18] of string = ('NoneType', 'int', 'float',
    'bool', 'complex', 'str', 'tuple', 'bytes', 'frozenset', 'type',
    'range', 'slice', 'property', 'builtin_function_or_method',
    'ellipsis', 'NotImplementedType', 'function', 'code',
    'weakref.ReferenceType');
  DEEPCOPY_ATOMIC: array[0..15] of string = ('NoneType', 'ellipsis',
    'NotImplementedType', 'int', 'float', 'bool', 'complex', 'bytes',
    'str', 'code', 'type', 'range', 'builtin_function_or_method',
    'function', 'weakref.ReferenceType', 'property');

var
  CpMod: TPyObj = nil;
  CpGeneration: Integer = -1;

function TypeErr(const Msg: string): EPyTypeError;
begin
  Result := EPyTypeError.Create(Msg);
end;

function ModelErr(const Msg: string): EPyObjectsError;
begin
  Result := EPyObjectsError.Create(Msg);
end;

procedure EnsureModule;
begin
  { loaded for the first time, or again after a reset of the model }
  if (CpMod = nil) or (CpGeneration <> PyObjectsGeneration) then
    PyModule('copy');
end;

function CopyModule: TPyObj;
begin
  EnsureModule;
  Result := CpMod;
end;

function InNames(const A: array of string; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

{ type(x).__name__ of a built-in value or object of the model }
function BuiltinTypeName(X: TPyObj): string;
begin
  if X.Kind = okInstance then
    { an instance is never in the tables of names }
    Result := ''
  else if X.Kind = okClass then
    Result := 'type'
  else
    Result := X.TypeName;
end;

function ObjectAttr(const Name: string): TPyObj;
begin
  { Result already holds the attribute }
  if not NsFind(PyObjectClass.Dict, Name, Result) then
    raise ModelErr('no object.' + Name);
end;

{ the key of memo for an object: id(x) }
function IdKey(X: TPyObj): string;
begin
  Result := IntToStr(PtrUInt(Pointer(X)));
end;

{ a mutable value (list, dict, set, bytearray) in a value of the value
  model }
function HasMutable(const V: TJsonValue): Boolean;
var
  I: Integer;
  T: string;
begin
  if V.Kind = jkArray then
  begin
    { a list; only tuples are looked into }
    if not IsPyTuple(V) then
      Exit(True);
    for I := 0 to High(V.Items) do
      if HasMutable(V.Items[I]) then
        Exit(True);
    Exit(False);
  end;
  if V.Kind = jkObject then
  begin
    { no mark at all means a plain dict }
    T := JGet(V, '_lit').StringValue;
    Exit((T = '') or (T = 'dict') or (T = 'set') or (T = 'bytearray'));
  end;
  Result := False;
end;

{ func(*args) for the callables a reduction gives: Pascal functions
  (copyreg.__newobj__) and getattr }
function CallReduced(F: TPyObj; const Args: TPyObjArray): TPyObj;
begin
  { getattr is not run by the model, so it is done here }
  if (F.Kind = okBuiltin) and (F.Name = 'getattr') and
    (F.SelfObj = PyBuiltins) then
  begin
    if (Length(Args) <> 2) or not IsStrObj(Args[1]) then
      raise ModelErr('the model calls getattr(obj, name) only');
    Exit(PyGetAttr(Args[0], Args[1].Value.StringValue));
  end;
  Result := PyCall(F, Args, Default(TPyNamespace));
end;

{ the items of a list or tuple; Refuse is the message for all others }
function ItemsOf(O: TPyObj;
  const Refuse: string = '''%s'' object is not iterable'): TPyObjArray;
var
  I: Integer;
begin
  Result := nil;
  if O.Kind = okTuple then
    { a copy, as the caller may change the array }
    Exit(System.Copy(O.Items));
  if (O.Kind = okData) and (O.Value.Kind = jkArray) then
  begin
    for I := 0 to High(O.Value.Items) do
      AddObj(Result, PyData(O.Value.Items[I]));
    Exit;
  end;
  raise TypeErr(Format(Refuse, [O.TypeName]));
end;


{ the reduction of x: dispatch_table, __reduce_ex__(4) or __reduce__ }
function Reduce(X, Cls: TPyObj): TPyObj;
var
  Reductor: TPyObj;
begin
  Reductor := CrDispatchGet(Cls);
  { a function that was registered for the class goes first }
  if Reductor <> nil then
    Exit(PyCall(Reductor, TPyObjArray.Create(X), Default(TPyNamespace)));
  if MroLookup(Cls, '__reduce_ex__', Reductor) and
    { the method of object is written in Pascal }
    (Reductor = ObjectAttr('__reduce_ex__')) then
    Result := CrObjectReduceEx(X, 4)
  else
    { a method of the class itself, called with protocol 4 }
    Result := PyCall(PyGetAttr(X, '__reduce_ex__'),
      TPyObjArray.Create(PyData(JsonInt(4))), Default(TPyNamespace));
end;

function CpReconstruct(X, Memo, Func: TPyObj; const Args: TPyObjArray;
  State, ListIter, DictIter: TPyObj): TPyObj;
var
  Deep: Boolean;
  A, Pair: TPyObjArray;
  I: Integer;
  SlotState, S: TPyObj;
  Names: TPyNamespace;
begin
  { with a memo, everything is copied in depth }
  Deep := Memo <> nil;
  A := System.Copy(Args);
  if Deep then
    for I := 0 to High(A) do
      A[I] := CpDeepCopy(A[I], Memo);
  Result := CallReduced(Func, A);
  if Deep then
    { before the state is copied, as the state may refer to x }
    NsSet(Memo.Dict, IdKey(X), Result);
  if (State <> nil) and not IsNone(State) then
  begin
    if Deep then
      State := CpDeepCopy(State, Memo);
    { the class knows itself how to take its state }
    if PyHasAttr(Result, '__setstate__') then
      PyCall(PyGetAttr(Result, '__setstate__'), TPyObjArray.Create(State),
        Default(TPyNamespace))
    else
    begin
      SlotState := nil;
      { a pair holds the state of __dict__ and that of the slots }
      if PyObjects.PyTypeOf(State).Name = 'tuple' then
      begin
        Pair := ItemsOf(State);
        if Length(Pair) = 2 then
        begin
          State := Pair[0];
          SlotState := Pair[1];
        end;
      end;
      if not IsNone(State) then
      begin
        { y.__dict__.update(state) }
        if not CopyReg.CrDictItems(State, Names) then
          raise ModelErr('the model updates a __dict__ from a dict of ' +
            'strings only');
        for I := 0 to High(Names.Names) do
          PyObjects.NsSet(Result.Dict, Names.Names[I], Names.Objs[I]);
      end;
      if (SlotState <> nil) and not IsNone(SlotState) then
      begin
        { setattr(y, key, value) for the slot state's items }
        if not CopyReg.CrDictItems(SlotState, Names) then
          raise ModelErr('the model sets slots from a dict of strings ' +
            'only');
        for I := 0 to High(Names.Names) do
          PyObjects.NsSet(Result.Dict, Names.Names[I], Names.Objs[I]);
      end;
    end;
  end;
  if (ListIter <> nil) and not PyObjects.IsNone(ListIter) then
  begin
    A := ItemsOf(ListIter);
    for I := 0 to High(A) do
    begin
      S := A[I];
      if Deep then
        S := CpDeepCopy(S, Memo);
      PyObjects.PyCall(PyObjects.PyGetAttr(Result, 'append'),
        TPyObjArray.Create(S), Default(TPyNamespace));
    end;
  end;
  if (DictIter <> nil) and not PyObjects.IsNone(DictIter) then
  begin
    A := ItemsOf(DictIter);
    for I := 0 to High(A) do
    begin
      { for key, value in dictiter }
      Pair := ItemsOf(A[I], 'cannot unpack non-iterable %s object');
      if Length(Pair) < 2 then
        raise EPyValueError.CreateFmt('not enough values to unpack ' +
          '(expected 2, got %d)', [Length(Pair)]);
      if Length(Pair) > 2 then
        raise EPyValueError.Create('too many values to unpack (expected 2)');
      if Deep then
      begin
        Pair[0] := CpDeepCopy(Pair[0], Memo);
        Pair[1] := CpDeepCopy(Pair[1], Memo);
      end;
      { y[key] = value }
      if not PyObjects.MroLookup(PyObjects.PyTypeOf(Result), '__setitem__',
        S) then
        raise TypeErr(Format('''%s'' object does not support item ' +
          'assignment', [Result.TypeName]));
      PyObjects.PyCall(S, TPyObjArray.Create(Result, Pair[0], Pair[1]),
        Default(TPyNamespace));
    end;
  end;
end;

const
  RECONSTRUCT_ARGS: array[0..6] of string = ('x', 'memo', 'func', 'args',
    'state', 'listiter', 'dictiter');

{ _reconstruct(x, memo, *rv) }
function ReconstructRv(X, Memo, Rv: TPyObj): TPyObj;
var
  Items, All: TPyObjArray;
  I: Integer;
begin
  { a string is dealt with by the callers }
  if (Rv.Kind <> okTuple) and not ((Rv.Kind = okData) and
    (Rv.Value.Kind = jkArray)) then
    raise TypeErr(Format('Value after * must be an iterable, not %s',
      [Rv.TypeName]));
  Items := ItemsOf(Rv);
  All := TPyObjArray.Create(X, PyNone);
  for I := 0 to High(Items) do
    PyObjects.AddObj(All, Items[I]);
  PyObjects.PyCheckArgs('_reconstruct', All, Default(TPyNamespace),
    RECONSTRUCT_ARGS, 4, False);
  { missing parts of the reduction become nil }
  for I := Length(Items) to 4 do
    PyObjects.AddObj(Items, nil);
  Result := CpReconstruct(X, Memo, Items[0], ItemsOf(Items[1]), Items[2],
    Items[3], Items[4]);
end;

function CpCopy(X: TPyObj): TPyObj;
var
  Cls, Copier, Rv: TPyObj;
  Name: string;
begin
  EnsureModule;
  Cls := PyTypeOf(X);
  { copier = _copy_dispatch.get(cls) }
  Name := BuiltinTypeName(X);
  { a value that can not change is its own copy }
  if InNames(COPY_IMMUTABLE, Name) then
    Exit(X);
  if (X.Kind = okData) and InNames(['list', 'dict', 'set', 'bytearray'],
    Name) then
    { a new object for the same value; values are copied when changed }
    Exit(PyData(X.Value));
  if X.Kind = okDict then
    Exit(PyDictOf(X.Dict));
  if X.Kind = okClass then
    { issubclass(cls, type) }
    Exit(X);
  if MroLookup(Cls, '__copy__', Copier) then
    Exit(PyCall(Copier, TPyObjArray.Create(X), Default(TPyNamespace)));
  Rv := Reduce(X, Cls);
  { a string as reduction means: this very object }
  if IsStrObj(Rv) then
    Exit(X);
  Result := ReconstructRv(X, nil, Rv);
end;

procedure KeepAlive(X, Memo: TPyObj);
var
  L: TPyObj;
begin
  { the list under the id of the memo itself, as in Python }
  if NsFind(Memo.Dict, IdKey(Memo), L) and (L.Kind = okTuple) then
    AddObj(L.Items, X)
  else
    NsSet(Memo.Dict, IdKey(Memo), PyTupleOf(TPyObjArray.Create(X)));
end;

function DeepcopyTuple(X, Memo: TPyObj): TPyObj;
var
  Y: TPyObjArray;
  I: Integer;
begin
  { copy all items first }
  Y := nil;
  for I := 0 to High(X.Items) do
    AddObj(Y, CpDeepCopy(X.Items[I], Memo));
  { a copy of the tuple may have been made on the way }
  if NsFind(Memo.Dict, IdKey(X), Result) then
    Exit;
  { a tuple whose items are all the same needs no copy }
  for I := 0 to High(X.Items) do
    if X.Items[I] <> Y[I] then
      Exit(PyTupleOf(Y));
  Result := X;
end;

function DeepcopyDict(X, Memo: TPyObj): TPyObj;
var
  I: Integer;
begin
  Result := NewObj(okDict);
  { before the items, so that a dict may contain itself }
  NsSet(Memo.Dict, IdKey(X), Result);
  for I := 0 to High(X.Dict.Names) do
    NsSet(Result.Dict, X.Dict.Names[I], CpDeepCopy(X.Dict.Objs[I], Memo));
end;

function DeepcopyMethod(X, Memo: TPyObj): TPyObj;
var
  S: TPyObj;
begin
  { type(x)(x.__func__, deepcopy(x.__self__, memo)) }
  S := CpDeepCopy(X.SelfObj, Memo);
  Result := NewObj(okMethod);
  Result.Func := X.Func;
  Result.SelfObj := S;
end;

function CpDeepCopy(X: TPyObj; Memo: TPyObj): TPyObj;
var
  Cls, Copier, Rv: TPyObj;
  Name: string;
begin
  EnsureModule;
  { the first call of all has no memo yet }
  if (Memo = nil) or IsNone(Memo) then
    Memo := NewObj(okDict)
  else if Memo.Kind <> okDict then
    raise ModelErr('the model keeps a memo in a dict of the model');
  { copied before: the same copy again }
  if NsFind(Memo.Dict, IdKey(X), Result) then
    Exit;
  Cls := PyTypeOf(X);
  { copier = _deepcopy_dispatch.get(cls) }
  Name := BuiltinTypeName(X);
  if InNames(DEEPCOPY_ATOMIC, Name) then
    Result := X
  else if (X.Kind = okData) and (Name = 'list') then
  begin
    { _deepcopy_list: the items of a value are values }
    Result := PyData(X.Value);
    NsSet(Memo.Dict, IdKey(X), Result);
  end
  else if (X.Kind = okData) and (Name = 'tuple') then
  begin
    { a tuple of values that can not change is its own copy }
    if HasMutable(X.Value) then
      Result := PyData(X.Value)
    else
      Result := X;
  end
  else if (X.Kind = okData) and (Name = 'dict') then
  begin
    Result := PyData(X.Value);
    NsSet(Memo.Dict, IdKey(X), Result);
  end
  else if X.Kind = okTuple then
    Result := DeepcopyTuple(X, Memo)
  else if X.Kind = okDict then
    Result := DeepcopyDict(X, Memo)
  else if X.Kind = okMethod then
    Result := DeepcopyMethod(X, Memo)
  else if X.Kind = okClass then
    Result := X
  else
  begin
    if MroLookup(Cls, '__deepcopy__', Copier) then
      Result := PyCall(PyGetAttr(X, '__deepcopy__'),
        TPyObjArray.Create(Memo), Default(TPyNamespace))
    else
    begin
      Rv := Reduce(X, Cls);
      { a string as reduction means: this very object }
      if IsStrObj(Rv) then
        Result := X
      else
        Result := ReconstructRv(X, Memo, Rv);
    end;
  end;
  { nothing to remember when the object is its own copy }
  if Result <> X then
  begin
    NsSet(Memo.Dict, IdKey(X), Result);
    { x has to live as long as the memo, or its id might be used again }
    KeepAlive(X, Memo);
  end;
end;

{ ---- the functions of the module ---- }

function Copy_(const Args: TPyObjArray; const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('copy', Args, Kwargs, ['x'], 1, False);
  Result := CpCopy(Args[0]);
end;

function DeepCopy_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  Memo: TPyObj;
begin
  PyCheckArgs('deepcopy', Args, Kwargs, ['x', 'memo', '_nil'], 1, False);
  Memo := nil;
  if Length(Args) > 1 then
    { the third argument is accepted and not used }
    Memo := Args[1];
  Result := CpDeepCopy(Args[0], Memo);
end;

function Reconstruct_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
var
  A: array[0..6] of TPyObj;
  I: Integer;
  Memo: TPyObj;
begin
  PyObjects.PyCheckArgs('_reconstruct', Args, Kwargs, RECONSTRUCT_ARGS, 4,
    False);
  for I := 0 to 6 do
    if I <= High(Args) then
      A[I] := Args[I]
    else
      A[I] := nil;
  Memo := A[1];
  { None and a missing memo are the same }
  if IsNone(Memo) then
    Memo := nil;
  Result := CpReconstruct(A[0], Memo, A[2], ItemsOf(A[3]), A[4], A[5],
    A[6]);
end;

function Identity_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_copy_immutable', Args, Kwargs, ['x'], 1, False);
  Result := Args[0];
end;

function Atomic_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_deepcopy_atomic', Args, Kwargs, ['x', 'memo'], 2, False);
  Result := Args[0];
end;

function KeepAlive_(const Args: TPyObjArray;
  const Kwargs: TPyNamespace): TPyObj;
begin
  PyCheckArgs('_keep_alive', Args, Kwargs, ['x', 'memo'], 2, False);
  if Args[1].Kind <> okDict then
    raise ModelErr('the model keeps a memo in a dict of the model');
  KeepAlive(Args[0], Args[1]);
  Result := PyNone;
end;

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
begin
  CpMod := M;
  { remembered, to notice a reset of the model }
  CpGeneration := PyObjectsGeneration;
  SetNative(M, 'copy', @Copy_);
  SetNative(M, 'deepcopy', @DeepCopy_);
  SetNative(M, '_reconstruct', @Reconstruct_);
  SetNative(M, '_copy_immutable', @Identity_);
  SetNative(M, '_deepcopy_atomic', @Atomic_);
  SetNative(M, '_keep_alive', @KeepAlive_);
end;

initialization
  { the source is loaded when the module is first used }
  PyRegisterModuleSource('copy', 'copy.py', COPY_SOURCE, @AfterLoad);

end.
