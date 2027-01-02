unit VmTypes;

{ VmTypes - the methods of object and type, and the small types around them.

  A translation of Objects/object.c, typeobject.c, descrobject.c,
  funcobject.c (classmethod, staticmethod), classobject.c (method),
  moduleobject.c, namespaceobject.c, weakrefobject.c, unionobject.c and
  genericaliasobject.c of CPython v3.12.13.

  Adaptations:
  - Sizes (__sizeof__, __basicsize__) are those of a 64-bit CPython for
    object itself; for other types they only grow with the slots.
  - A weak proxy passes the operators on through the protocols of VmCore. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  { an object with a few fields }
  TVmBox = class(TVmObj)
  public
    F: array[0..5] of TRef;
    N: Int64;
    B: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { fget, fset, fdel, doc, name; B: the doc is that of the getter }
  TVmProperty = class(TVmBox)
  end;
  { the callable }
  TVmStaticMethod = class(TVmBox)
  end;
  TVmClassMethod = class(TVmBox)
  end;
  { type, obj, obj_type }
  TVmSuper = class(TVmBox)
  end;
  { __func__, __self__ }
  TVmMethod = class(TVmBox)
  end;
  { origin, args, parameters; B: starred }
  TVmAlias = class(TVmBox)
  end;
  { args, parameters }
  TVmUnion = class(TVmBox)
  end;
  { the mapping }
  TVmProxy = class(TVmBox)
  end;
  TVmModule = class(TVmObj)
  end;
  TVmNamespace = class(TVmObj)
  end;

var
  tyProperty, tyStaticMethod, tyClassMethod, tySuper, tyMethod, tyAlias,
    tyAliasIter, tyUnion, tyMappingProxy, tyModule, tySimpleNamespace,
    tyWeakProxy, tyWeakCallableProxy: TVmType;
  { for super() without arguments: the type and the object, from the frame;
    set by VmEval }
  SuperArgs: procedure(out T, O: TRef) = nil;
  { sorted(list of str), set by VmSeq }
  SortList: procedure(L: TVmList) = nil;
  { warnings.warn(Msg, Category), set by VmEval }
  WarnHook: procedure(Category: TVmType; const Msg: string) = nil;
  { the other kinds of objects that "|" joins to a union }
  MoreUnionable: function(O: TVmObj): Boolean = nil;

function NewMethod(Func, SelfO: TVmObj): TRef;
function NewModule(const Name: string): TRef;
function NewNamespace: TRef;
function NewAlias(Origin, Args: TVmObj): TRef;
function NewUnion(Args: TVmTuple): TRef;
function UnionOr(A, B: TVmObj): TRef;
function NewMappingProxy(M: TVmObj): TRef;
function NewSuper(T: TVmType; O: TVmObj): TRef;
function MakeParameters(Args: TVmTuple): TRef;
function SubsParameters(SelfO: TVmObj; Args, Params: TVmTuple;
  Item: TVmObj): TRef;
{ PyObject_Dir of an object }
function Dir(O: TVmObj): TRef;
function IsAbstract(O: TVmObj): Boolean;
function ModuleName(O: TVmObj): string;
function ObjectNew(T: TVmType; const A: TArgs): TRef;
procedure ObjectInit(S: TVmObj; const A: TArgs);
function ObjectRepr(S: TVmObj): TRef;
function CommonReduce(O: TVmObj; Proto: Integer): TRef;
function ObjectGetState(O: TVmObj; Required: Boolean): TRef;
function Hex(P: Pointer): string;
function NewWeakRef(T: TVmType; O, Callback: TVmObj): TRef;
function GetClassItem(S: TVmObj; const A: TArgs): TRef;

{ tp_iter of an iterator: itself }
function MakeSelfIter(S: TVmObj): TRef;
function NoneIfNil(const R: TRef): TRef;
function GenericNew(T: TVmType; const A: TArgs): TRef;
{ types.BuiltinFunctionType of a module }
procedure AddFunc(M: TVmObj; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer = 0; Max: Integer = -1);

procedure InitTypes;

implementation

uses
  PyHash, StringX;

procedure TVmBox.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(F) do
    VmCore.PyVisit(V, F[I]);
end;

procedure TVmBox.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(F) do
    F[I] := nil;
end;

function Hex(P: Pointer): string;
var
  S: string;
begin
  S := LowerCase(HexStr(P));
  while (Length(S) > 1) and (S[1] = '0') do
    Delete(S, 1, 1);
  Result := '0x' + S;
end;

function Box(const R: TRef): TVmBox; inline;
begin
  Result := TVmBox(Ob(R));
end;

function NoneIfNil(const R: TRef): TRef;
begin
  Result := R;
  if Result = nil then
    Result := NoneO;
end;

function MakeSelfIter(S: TVmObj): TRef;
begin
  Result := S;
end;

procedure AddFunc(M: TVmObj; const Name: string; Fn: TCallFn;
  Kind: TMethKind; Min: Integer; Max: Integer);
var
  F: TRef;
begin
  F := NewNative(Name, Fn, Kind, Min, Max, M, Intern(ModuleName(M)));
  InstDict(M).PutS(Name, Ob(F));
end;

{ ---- object ---- }

function ObjectRepr(S: TVmObj): TRef;
var
  M: TRef;
  Q: string;
begin
  M := TypeModule(S.Typ);
  Q := TypeQualName(S.Typ);
  if (M <> nil) and IsStr(Ob(M)) and (SRef(M) <> 'builtins') then
    Result := NewStr('<' + SRef(M) + '.' + Q + ' object at ' + Hex(S) + '>')
  else
    Result := NewStr('<' + S.Typ.Name + ' object at ' + Hex(S) + '>');
end;

function ObjectStr(S: TVmObj): TRef;
var
  F: CodePointer;
begin
  F := S.Typ.S[sRepr];
  if F = nil then
    F := @ObjectRepr;
  Result := TUnaryFn(F)(S);
end;

function ObjectHash(S: TVmObj): Int64;
var
  V: QWord;
begin
  {$PUSH}{$Q-}{$R-}
  { the shift wraps around, as size_t does in C }
  V := QWord(PtrUInt(S));
  Result := Int64((V shr 4) or (V shl 60));
  {$POP}
  if Result = -1 then
    Result := -2;
end;

function ObjectRich(A, B: TVmObj; Op: Integer): TRef;
var
  R: TRef;
begin
  Result := NotImplO;
  if Op = opEq then
  begin
    if A = B then
      Result := TrueO;
  end
  else if (Op = opNe) and (A.Typ.S[sRich] <> nil) then
  begin
    R := TRichFn(A.Typ.S[sRich])(A, B, opEq);
    if Ob(R) <> NotImplO then
      Result := NewBool(not Truth(Ob(R)));
  end;
end;

function ObjectNew(T: TVmType; const A: TArgs): TRef;
var
  L: TRef;
  I: Integer;
  S: string;
begin
  if A.Total > 0 then
  begin
    if T.S[sNew] <> CodePointer(@VmTypes.ObjectNew) then
      raise TypeErr('object.__new__() takes exactly one argument (the type ' +
        'to instantiate)');
    if T.S[sInit] = CodePointer(@ObjectInit) then
      raise TypeErr(T.Name + '() takes no arguments');
  end;
  if tfAbstract in T.Flags then
  begin
    L := ListOf(Copy(ToRefs(T.Dict.Get(Sp[pAbstract]))));
    SortList(ListOfRef(L));
    S := '';
    for I := 0 to ListOfRef(L).Count - 1 do
    begin
      if I > 0 then
        S := S + ''', ''';
      S := S + StrS(ListOfRef(L).Item(I));
    end;
    raise TypeErr('Can''t instantiate abstract class ' + T.Name +
      ' without an implementation for abstract method' +
      BoolToStr(ListOfRef(L).Count > 1, 's', '') + ' ''' + S + '''');
  end;
  Result := Alloc(T);
end;

procedure ObjectInit(S: TVmObj; const A: TArgs);
begin
  if A.Total > 0 then
  begin
    if S.Typ.S[sInit] <> CodePointer(@VmTypes.ObjectInit) then
      raise TypeErr('object.__init__() takes exactly one argument (the ' +
        'instance to initialize)');
    if S.Typ.S[sNew] = CodePointer(@ObjectNew) then
      raise TypeErr(S.Typ.Name + '.__init__() takes exactly one argument ' +
        '(the instance to initialize)');
  end;
end;

function ObjectGetClass(S: TVmObj): TRef;
begin
  Result := S.Typ;
end;

{ compatible_for_assignment: the same class of Pascal and the same slots }
procedure ObjectSetClass(S, V: TVmObj);
var
  N, O: TVmType;
begin
  if V = nil then
    raise TypeErr('can''t delete __class__ attribute');
  if not IsType(V) then
    raise TypeErr('__class__ must be set to a class, not ''' + V.Typ.Name +
      ''' object');
  N := TVmType(V);
  O := S.Typ;
  if not (N.IsSub(tyModule) and O.IsSub(tyModule)) and
    ((tfImmutable in N.Flags) or (tfImmutable in O.Flags)) then
    raise TypeErr('__class__ assignment only supported for mutable types ' +
      'or ModuleType subclasses');
  if (N.ObjClass <> O.ObjClass) or (N.SlotCount <> O.SlotCount) or
    (N.Flags * [tfDict, tfWeak] <> O.Flags * [tfDict, tfWeak]) or
    ((SolidBase(N) <> SolidBase(O)) and
    not ((N.SlotNames <> nil) and (O.SlotNames <> nil) and
    (SolidBase(N).Base = SolidBase(O).Base) and
    EqBool(Ob(N.SlotNames), Ob(O.SlotNames)))) then
    raise TypeErr('__class__ assignment: ''' + N.Name +
      ''' object layout differs from ''' + O.Name + '''');
  S.SetType(N);
end;

function ObjectFormat(S: TVmObj; const A: TArgs): TRef;
begin
  if not IsStr(A.Arg(0)) then
    raise TypeErr('__format__() argument must be str, not ' +
      A.Arg(0).Typ.Name);
  if SOf(A.Arg(0)) <> '' then
    raise TypeErr('unsupported format string passed to ' + S.Typ.Name +
      '.__format__');
  Result := Str(S);
end;

{ object___sizeof___impl of typeobject.c: the basicsize of the type,
  plus ob_size times the itemsize for a variable object }
function ObjectSizeof(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmType;
  N: Int64;
begin
  T := S.Typ;
  N := T.BasicSize;
  if T.ItemSize > 0 then
  begin
    if S is TVmTuple then
      N := N + T.ItemSize * TVmTuple(S).Count
    else if S is TVmBytes then
      N := N + T.ItemSize * System.Length(TVmBytes(S).S);
  end;
  Result := NewInt(N);
end;

{ type___sizeof___impl: sizeof(PyTypeObject) for a static type; the
  size of a heap type with its cached keys is not the layout of this
  machine, and keeps the convention of ObjectSizeof }
function TypeSizeof(S: TVmObj; const A: TArgs): TRef;
begin
  if tfHeap in TVmType(S).Flags then
    Result := NewInt(16 + 8 * System.Length(S.FSlots))
  else
    Result := NewInt(416);
end;

function ReturnNone(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NoneO;
end;

function ReturnNotImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NotImplO;
end;

{ merge_class_dict }
procedure MergeClass(D: TVmDict; C: TVmObj);
var
  R, B: TRef;
  P, I: Integer;
  K, V: TVmObj;
  L: TRefs;
begin
  R := TryAttr(C, Sp[pDict]);
  if R <> nil then
  begin
    if Ob(R) is TVmProxy then
      R := Box(R).F[0];
    if IsDict(Ob(R)) then
    begin
      P := 0;
      while DictOf(R).Next(P, K, V) do
        D.Put(K, V);
    end
    else
    begin
      L := ToRefs(Ob(R));
      for I := 0 to High(L) do
        D.Put(Ob(L[I]), NoneO);
    end;
  end;
  B := TryAttr(C, Sp[pBases]);
  if B <> nil then
  begin
    L := ToRefs(Ob(B));
    for I := 0 to High(L) do
      MergeClass(D, Ob(L[I]));
  end;
end;

function KeyList(D: TVmDict): TRef;
var
  P: Integer;
  K, V: TVmObj;
begin
  Result := NewList;
  P := 0;
  while D.Next(P, K, V) do
    ListOfRef(Result).Append(K);
end;

function ObjectDir(S: TVmObj; const A: TArgs): TRef;
var
  D, R: TRef;
  P: Integer;
  K, V: TVmObj;
begin
  D := NewDict;
  R := TryAttr(S, Sp[pDict]);
  if (R <> nil) and IsDict(Ob(R)) then
  begin
    P := 0;
    while DictOf(R).Next(P, K, V) do
      DictOf(D).Put(K, V);
  end;
  R := TryAttr(S, Sp[pClass]);
  if R <> nil then
    MergeClass(DictOf(D), Ob(R));
  Result := KeyList(DictOf(D));
end;

function TypeDir(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
begin
  D := NewDict;
  MergeClass(DictOf(D), S);
  Result := KeyList(DictOf(D));
end;

function Dir(O: TVmObj): TRef;
var
  F, R: TRef;
begin
  F := LookupSpecial(O, '__dir__');
  if F = nil then
    raise TypeErr('object does not provide __dir__');
  R := Call0(Ob(F));
  Result := ListOf(Copy(ToRefs(Ob(R))));
  SortList(ListOfRef(Result));
end;

{ object_getstate_default }
function ObjectGetState(O: TVmObj; Required: Boolean): TRef;
var
  Names, M, V, D: TRef;
  I: Integer;
begin
  if Required and (tfItems in O.Typ.Flags) then
    raise TypeErr('cannot pickle ' + O.Typ.Name + ' objects');
  if (O.FDict = nil) or (DictOf(O.FDict).Count = 0) then
    Result := NoneO
  else
    Result := O.FDict;
  Names := O.Typ.Dict.GetS('__slotnames__');
  if Names = nil then
  begin
    M := ImportModule('copyreg');
    Names := CallMethod(Ob(M), '_slotnames', [O.Typ]);
    if (Ob(Names) <> NoneO) and not IsList(Ob(Names)) then
      raise TypeErr('copyreg._slotnames didn''t return a list or None');
  end;
  if Required and (O.ClassType <> TVmObj) and not (O is TVmNamespace) then
    raise TypeErr('cannot pickle ''' + O.Typ.Name + ''' object');
  if (Ob(Names) <> NoneO) and (ListOfRef(Names).Count > 0) then
  begin
    D := NewDict;
    for I := 0 to ListOfRef(Names).Count - 1 do
    begin
      V := TryAttr(O, TVmStr(ListOfRef(Names).Item(I)));
      if V <> nil then
        DictOf(D).Put(ListOfRef(Names).Item(I), Ob(V));
    end;
    if DictOf(D).Count > 0 then
      Result := Tuple2(Ob(Result), Ob(D));
  end;
end;

function ObjectGetStateM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := ObjectGetState(S, False);
end;

{ _PyObject_GetNewArguments, reduce_newobj and _PyObject_GetItemsIter }
function ReduceNewObj(O: TVmObj): TRef;
var
  Args, Kw, M, F, NewArgs, State, Li, Di, R: TRef;
  L: TRefs;
  I: Integer;
begin
  if O.Typ.S[sNew] = nil then
    raise TypeErr('cannot pickle ''' + O.Typ.Name + ''' object');
  R := LookupSpecial(O, '__getnewargs_ex__');
  if R <> nil then
  begin
    R := Call0(Ob(R));
    if not IsTuple(Ob(R)) then
      raise TypeErr('__getnewargs_ex__ should return a tuple, not ''' +
        Ob(R).Typ.Name + '''');
    if TupleOf(R).Count <> 2 then
      raise ValueErr(Format('__getnewargs_ex__ should return a tuple of ' +
        'length 2, not %d', [TupleOf(R).Count]));
    Args := TupleOf(R).A[0];
    Kw := TupleOf(R).A[1];
    if not IsTuple(Ob(Args)) then
      raise TypeErr('first item of the tuple returned by ' +
        '__getnewargs_ex__ must be a tuple, not ''' + Ob(Args).Typ.Name +
        '''');
    if not IsDict(Ob(Kw)) then
      raise TypeErr('second item of the tuple returned by ' +
        '__getnewargs_ex__ must be a dict, not ''' + Ob(Kw).Typ.Name + '''');
  end
  else
  begin
    R := LookupSpecial(O, '__getnewargs__');
    if R <> nil then
    begin
      Args := Call0(Ob(R));
      if not IsTuple(Ob(Args)) then
        raise TypeErr('__getnewargs__ should return a tuple, not ''' +
          Ob(Args).Typ.Name + '''');
    end;
  end;
  M := ImportModule('copyreg');
  if (Kw = nil) or (DictOf(Kw).Count = 0) then
  begin
    F := GetAttrS(Ob(M), '__newobj__');
    L := nil;
    SetLength(L, 1);
    L[0] := O.Typ;
    if Args <> nil then
    begin
      SetLength(L, 1 + TupleOf(Args).Count);
      for I := 0 to TupleOf(Args).Count - 1 do
        L[I + 1] := TupleOf(Args).A[I];
    end;
    NewArgs := NewTuple(L);
  end
  else
  begin
    F := GetAttrS(Ob(M), '__newobj_ex__');
    NewArgs := Tuple3(O.Typ, Ob(Args), Ob(Kw));
  end;
  R := LookupSpecial(O, '__getstate__');
  if (Ob(R) is TVmNative) and
    (CodePointer(TVmNative(Ob(R)).Fn) = CodePointer(@ObjectGetStateM)) then
    State := ObjectGetState(O, not ((Args <> nil) or IsList(O) or IsDict(O)))
  else
    State := CallMethod(O, '__getstate__', []);
  Li := NoneO;
  Di := NoneO;
  if IsList(O) then
    Li := Iter(O);
  if IsDict(O) then
  begin
    R := CallMethod(O, 'items', []);
    Di := Iter(Ob(R));
  end;
  L := nil;
  SetLength(L, 5);
  L[0] := F;
  L[1] := NewArgs;
  L[2] := State;
  L[3] := Li;
  L[4] := Di;
  Result := NewTuple(L);
end;

function CommonReduce(O: TVmObj; Proto: Integer): TRef;
var
  M, P: TRef;
begin
  if Proto >= 2 then
    Exit(ReduceNewObj(O));
  M := ImportModule('copyreg');
  P := NewInt(Proto);
  Result := CallMethod(Ob(M), '_reduce_ex', [O, Ob(P)]);
end;

function ObjectReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CommonReduce(S, 0);
end;

function ObjectReduceEx(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  D: TVmObj;
begin
  D := TypeLookupS(S.Typ, '__reduce__');
  if (D <> nil) and (D <> tyObject.Dict.GetS('__reduce__')) then
  begin
    R := GetAttrS(S, '__reduce__');
    Exit(Call0(Ob(R)));
  end;
  Result := CommonReduce(S, IntVal(A.Arg(0)));
end;

{ ---- type ---- }

function TypeRepr(S: TVmObj): TRef;
var
  M: TRef;
  T: TVmType;
begin
  T := TVmType(S);
  if T.MroRef = nil then
    Exit(NewStr('<class at ' + Hex(S) + '>'));
  if tfHeap in T.Flags then
    M := T.Dict.Get(Sp[pModule])
  else
    M := TypeModule(T);
  if (M <> nil) and IsStr(Ob(M)) and (SRef(M) <> 'builtins') then
    Result := NewStr('<class ''' + SRef(M) + '.' + TypeQualName(T) + '''>')
  else
    Result := NewStr('<class ''' + T.Name + '''>');
end;

function TypeCall(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmType;
  O: TVmObj;
begin
  T := TVmType(S);
  if T = tyType then
  begin
    if (A.N = 1) and (A.NKw = 0) then
      Exit(A.Arg(0).Typ);
    if A.N <> 3 then
      raise TypeErr('type() takes 1 or 3 arguments');
  end;
  if T.S[sNew] = nil then
    raise TypeErr('cannot create ''' + T.Name + ''' instances');
  Result := TNewFn(T.S[sNew])(T, A);
  O := Ob(Result);
  if not O.Typ.IsSub(T) then
    Exit;
  if O.Typ.S[sInit] <> nil then
    TInitFn(O.Typ.S[sInit])(O, A);
end;

procedure TypeInit(S: TVmObj; const A: TArgs);
begin
  if (A.NKw > 0) and (A.N = 1) then
    raise TypeErr('type.__init__() takes no keyword arguments');
  if (A.N <> 1) and (A.N <> 3) then
    raise TypeErr('type.__init__() takes 1 or 3 arguments');
end;

function TypeGetName(S: TVmObj): TRef;
begin
  if tfHeap in TVmType(S).Flags then
    Result := NewStr(TVmType(S).Name)
  else
    Result := NewStr(Copy(TVmType(S).Name,
      LastDelimiter('.', TVmType(S).Name) + 1, MaxInt));
end;

procedure CheckSetAttr(T: TVmType; V: TVmObj; const Name: string);
begin
  if tfImmutable in T.Flags then
    raise TypeErr('cannot set ''' + Name + ''' attribute of immutable type '''
      + T.Name + '''');
  if V = nil then
    raise TypeErr('cannot delete ''' + Name + ''' attribute of immutable ' +
      'type ''' + T.Name + '''');
end;

procedure TypeSetName(S, V: TVmObj);
begin
  CheckSetAttr(TVmType(S), V, '__name__');
  if not IsStr(V) then
    raise TypeErr('can only assign string to ' + TVmType(S).Name +
      '.__name__, not ''' + V.Typ.Name + '''');
  if Pos(#0, SOf(V)) > 0 then
    raise ValueErr('type name must not contain null characters');
  TVmType(S).Name := SOf(V);
end;

function TypeGetQual(S: TVmObj): TRef;
begin
  Result := NewStr(TypeQualName(TVmType(S)));
end;

procedure TypeSetQual(S, V: TVmObj);
begin
  CheckSetAttr(TVmType(S), V, '__qualname__');
  if not IsStr(V) then
    raise TypeErr('can only assign string to ' + TVmType(S).Name +
      '.__qualname__, not ''' + V.Typ.Name + '''');
  TVmType(S).QualName := V;
end;

function TypeGetModule(S: TVmObj): TRef;
begin
  Result := TypeModule(TVmType(S));
end;

procedure TypeSetModule(S, V: TVmObj);
begin
  CheckSetAttr(TVmType(S), V, '__module__');
  TypeModified(TVmType(S));
  TVmType(S).Dict.Put(Sp[pModule], V);
end;

function TypeGetBases(S: TVmObj): TRef;
begin
  Result := TVmType(S).Bases;
end;

function TypeGetMro(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmType(S).MroRef);
end;

function TypeGetBase(S: TVmObj): TRef;
begin
  Result := TVmType(S).Base;
  Result := NoneIfNil(Result);
end;

{ type_set_bases }
procedure TypeSetBases(S, V: TVmObj);
var
  T, B, NewBase, OldBase: TVmType;
  OldBases, Keep: TRef;
  I, J: Integer;

  procedure Mros(C: TVmType);
  var
    K: Integer;
  begin
    C.MroRef := ComputeMro(C);
    TypeModified(C);
    for K := 0 to High(C.Subs) do
      Mros(C.Subs[K]);
  end;

  procedure Fix(C: TVmType);
  var
    K: Integer;
  begin
    FixupSlots(C);
    for K := 0 to High(C.Subs) do
      Fix(C.Subs[K]);
  end;

  procedure Unhook(Bs: TVmTuple);
  var
    K, L: Integer;
    C: TVmType;
  begin
    for K := 0 to Bs.Count - 1 do
    begin
      C := TVmType(Bs.Item(K));
      for L := High(C.Subs) downto 0 do
        if C.Subs[L] = T then
          Delete(C.Subs, L, 1);
    end;
  end;

  procedure Hook(Bs: TVmTuple);
  var
    K: Integer;
  begin
    for K := 0 to Bs.Count - 1 do
      with TVmType(Bs.Item(K)) do
      begin
        SetLength(Subs, Length(Subs) + 1);
        Subs[High(Subs)] := T;
      end;
  end;

begin
  T := TVmType(S);
  CheckSetAttr(T, V, '__bases__');
  if not IsTuple(V) then
    raise TypeErr('can only assign tuple to ' + T.Name +
      '.__bases__, not ' + V.Typ.Name);
  if TVmTuple(V).Count = 0 then
    raise TypeErr('can only assign non-empty tuple to ' + T.Name +
      '.__bases__, not ()');
  for I := 0 to TVmTuple(V).Count - 1 do
  begin
    if not IsType(TVmTuple(V).Item(I)) then
      raise TypeErr(T.Name + '.__bases__ must be tuple of classes, not ''' +
        TVmTuple(V).Item(I).Typ.Name + '''');
    B := TVmType(TVmTuple(V).Item(I));
    if B.IsSub(T) then
      raise TypeErr('a __bases__ item causes an inheritance cycle');
  end;
  NewBase := BestBase(TVmTuple(V));
  if (NewBase.ObjClass <> T.Base.ObjClass) or
    (SolidBase(NewBase) <> SolidBase(T.Base)) then
    raise TypeErr('__bases__ assignment: ''' + NewBase.Name +
      ''' object layout differs from ''' + T.Base.Name + '''');
  OldBases := T.Bases;
  OldBase := T.Base;
  Keep := V;
  Unhook(TupleOf(OldBases));
  T.Bases := Keep;
  T.Base := NewBase;
  Hook(TVmTuple(V));
  try
    Mros(T);
  except
    Unhook(TVmTuple(V));
    T.Bases := OldBases;
    T.Base := OldBase;
    Hook(TupleOf(OldBases));
    for J := 0 to 0 do
      Mros(T);
    raise;
  end;
  Fix(T);
end;

function TypeGetAbstract(S: TVmObj): TRef;
begin
  Result := nil;
  if S <> tyType then
    Result := TVmType(S).Dict.Get(Sp[pAbstract]);
  if Result = nil then
    raise ErrVal(exAttributeError, Sp[pAbstract]);
end;

procedure TypeSetAbstract(S, V: TVmObj);
var
  T: TVmType;
  Abs_: Boolean;
begin
  T := TVmType(S);
  if tfImmutable in T.Flags then
    raise TypeErr('cannot set ''__abstractmethods__'' attribute of ' +
      'immutable type ''' + T.Name + '''');
  Abs_ := False;
  if V <> nil then
  begin
    Abs_ := Truth(V);
    T.Dict.Put(Sp[pAbstract], V);
  end
  else if not T.Dict.Del(Sp[pAbstract]) then
    raise ErrVal(exAttributeError, Sp[pAbstract]);
  TypeModified(T);
  if Abs_ then
    Include(T.Flags, tfAbstract)
  else
    Exclude(T.Flags, tfAbstract);
end;

function NewMappingProxy(M: TVmObj): TRef;
begin
  Result := TVmProxy.Create(tyMappingProxy);
  Box(Result).F[0] := M;
  Ob(Result).Track;
end;

function TypeGetDict(S: TVmObj): TRef;
begin
  Result := NewMappingProxy(TVmType(S).Dict);
end;

function TypeGetDoc(S: TVmObj): TRef;
var
  D: TVmObj;
begin
  D := TVmType(S).Dict.Get(Sp[pDoc]);
  if D = nil then
    Exit(NoneO);
  Result := D;
  if D.Typ.S[sGet] <> nil then
    Result := TTernaryFn(D.Typ.S[sGet])(D, nil, S);
end;

procedure TypeSetDoc(S, V: TVmObj);
begin
  CheckSetAttr(TVmType(S), V, '__doc__');
  TypeModified(TVmType(S));
  TVmType(S).Dict.Put(Sp[pDoc], V);
end;

function TypeGetSig(S: TVmObj): TRef;
begin
  Result := SigOfDoc(TVmType(S).Name, TVmType(S).Doc);
end;

function TypeGetAnn(S: TVmObj): TRef;
var
  D: TVmObj;
begin
  if not (tfHeap in TVmType(S).Flags) then
    raise ErrOf(exAttributeError, 'type object ''' + TVmType(S).Name +
      ''' has no attribute ''__annotations__''');
  D := TVmType(S).Dict.GetS('__annotations__');
  if D <> nil then
  begin
    Result := D;
    if D.Typ.S[sGet] <> nil then
      Result := TTernaryFn(D.Typ.S[sGet])(D, nil, S);
    Exit;
  end;
  Result := NewDict;
  TVmType(S).Dict.PutS('__annotations__', Ob(Result));
  TypeModified(TVmType(S));
end;

procedure TypeSetAnn(S, V: TVmObj);
var
  T: TVmType;
begin
  T := TVmType(S);
  if tfImmutable in T.Flags then
    raise TypeErr('cannot set ''__annotations__'' attribute of immutable ' +
      'type ''' + T.Name + '''');
  if V <> nil then
    T.Dict.PutS('__annotations__', V)
  else if not T.Dict.DelS('__annotations__') then
    raise ErrOf(exAttributeError, '__annotations__');
  TypeModified(T);
end;

function TypeGetParams(S: TVmObj): TRef;
var
  D: TVmObj;
begin
  D := nil;
  if tfHeap in TVmType(S).Flags then
    D := TVmType(S).Dict.Get(Sp[pTypeParams]);
  if D = nil then
    Result := EmptyTuple
  else
    Result := D;
end;

procedure TypeSetParams(S, V: TVmObj);
begin
  CheckSetAttr(TVmType(S), V, '__type_params__');
  TVmType(S).Dict.Put(Sp[pTypeParams], V);
  TypeModified(TVmType(S));
end;

function TypeFlagsOf(S: TVmObj): TRef;
var
  T: TVmType;
  F: Int64;

  procedure Bit(N: Integer; C: Boolean);
  begin
    if C then
      F := F or (Int64(1) shl N);
  end;

begin
  T := TVmType(S);
  F := 0;
  Bit(3, (tfWeak in T.Flags) and (tfHeap in T.Flags));
  Bit(4, (tfDict in T.Flags) and (tfHeap in T.Flags));
  Bit(5, tfSequence in T.Flags);
  Bit(6, tfMapping in T.Flags);
  Bit(7, T.S[sNew] = nil);
  Bit(8, tfImmutable in T.Flags);
  Bit(9, tfHeap in T.Flags);
  Bit(10, tfBase in T.Flags);
  Bit(12, True);
  Bit(14, tfGC in T.Flags);
  Bit(17, tfMethodDescr in T.Flags);
  Bit(20, tfAbstract in T.Flags);
  Bit(24, T.IsSub(tyInt));
  Bit(25, T.IsSub(tyList));
  Bit(26, T.IsSub(tyTuple));
  Bit(27, T.IsSub(tyBytes));
  Bit(28, T.IsSub(tyStr));
  Bit(29, T.IsSub(tyDict));
  Bit(30, T.IsSub(exBaseException));
  Bit(31, T.IsSub(tyType));
  Result := NewInt(F);
end;

function TypeBasicSize(S: TVmObj): TRef;
begin
  Result := NewInt(TVmType(S).BasicSize);
end;

function TypeItemSize(S: TVmObj): TRef;
begin
  Result := NewInt(TVmType(S).ItemSize);
end;

function TypeDictOffset(S: TVmObj): TRef;
begin
  Result := NewInt(-Ord(tfDict in TVmType(S).Flags));
end;

function TypeWeakOffset(S: TVmObj): TRef;
begin
  Result := NewInt(-32 * Ord(tfWeak in TVmType(S).Flags));
end;

function TypeMroM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := C3Mro(TVmType(S));
  Result := ListOf(Copy(TupleOf(Result).A));
end;

function TypeSubclasses(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
begin
  Result := NewList;
  for I := 0 to High(TVmType(S).Subs) do
    if TVmType(S).Subs[I].RefCount > 0 then
      ListOfRef(Result).Append(TVmType(S).Subs[I]);
end;

function TypePrepare(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewDict;
end;

function TypeInstCheck(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewBool(RecIsInstance(A.Arg(0), S));
end;

function TypeSubCheck(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewBool(RecIsSubclass(A.Arg(0), S));
end;

{ ---- None, NotImplemented, Ellipsis ---- }

function NoneRepr(S: TVmObj): TRef;
begin
  Result := Intern('None');
end;

function NoneBool(S: TVmObj): Boolean;
begin
  Result := False;
end;

function NoneHash(S: TVmObj): Int64;
begin
  Result := $FCA86420;
end;

function NoneNew(T: TVmType; const A: TArgs): TRef;
begin
  if A.Total > 0 then
    raise TypeErr('NoneType takes no arguments');
  Result := NoneO;
end;

function NotImplRepr(S: TVmObj): TRef;
begin
  Result := Intern('NotImplemented');
end;

function NotImplBool(S: TVmObj): Boolean;
begin
  if Assigned(WarnHook) then
    WarnHook(exDeprecationWarning, 'NotImplemented should not be used in a ' +
      'boolean context');
  Result := True;
end;

function NotImplNew(T: TVmType; const A: TArgs): TRef;
begin
  if A.Total > 0 then
    raise TypeErr('NotImplementedType takes no arguments');
  Result := NotImplO;
end;

function EllipsisRepr(S: TVmObj): TRef;
begin
  Result := Intern('Ellipsis');
end;

function EllipsisNew(T: TVmType; const A: TArgs): TRef;
begin
  if A.Total > 0 then
    raise TypeErr('EllipsisType takes no arguments');
  Result := EllipsisO;
end;

function ReprReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Repr(S);
end;

{ ---- builtin functions and the descriptors of static types ---- }

function NatSelf(S: TVmObj): TVmObj; inline;
begin
  Result := Ob(TVmNative(S).SelfRef);
end;

function NativeRepr(S: TVmObj): TRef;
var
  M: TVmObj;
begin
  M := NatSelf(S);
  if (M = nil) or (M is TVmModule) then
    Result := NewStr('<built-in function ' + TVmNative(S).Name + '>')
  else
    Result := NewStr('<built-in method ' + TVmNative(S).Name + ' of ' +
      M.Typ.Name + ' object at ' + Hex(M) + '>');
end;

function NativeRich(A, B: TVmObj; Op: Integer): TRef;
var
  Eq: Boolean;
begin
  if not (Op in [opEq, opNe]) or (A.Typ <> B.Typ) then
    Exit(NotImplO);
  Eq := (NatSelf(A) = NatSelf(B)) and
    (TVmNative(A).Name = TVmNative(B).Name) and
    (CodePointer(TVmNative(A).Fn) = CodePointer(TVmNative(B).Fn)) and
    (TVmNative(A).Wrapped = TVmNative(B).Wrapped) and
    (TVmNative(A).SlotIndex = TVmNative(B).SlotIndex);
  Result := NewBool(Eq = (Op = opEq));
end;

function NativeHash(S: TVmObj): Int64;
begin
  Result := Int64(PtrUInt(NatSelf(S)) shr 4) xor
    Int64(PtrUInt(TVmNative(S).Fn) shr 4) xor
    Int64(PtrUInt(TVmNative(S).Wrapped) shr 4);
end;

function NativeName(S: TVmObj): TRef;
begin
  Result := NewStr(TVmNative(S).Name);
end;

function NativeQual(S: TVmObj): TRef;
var
  M: TVmObj;
  T: TRef;
begin
  M := NatSelf(S);
  if (M = nil) or (M is TVmModule) then
    Exit(NewStr(TVmNative(S).Name));
  if not IsType(M) then
    M := M.Typ;
  T := GetAttr(M, Sp[pQualName]);
  Result := NewStr(StrS(Ob(T)) + '.' + TVmNative(S).Name);
end;

function NativeModule(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmNative(S).ModRef);
end;

procedure NativeSetModule(S, V: TVmObj);
begin
  TVmNative(S).ModRef := V;
end;

function NativeSelf(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmNative(S).SelfRef);
end;

function NativeDoc(S: TVmObj): TRef;
begin
  Result := TextOfDoc(TVmNative(S).Name, TVmNative(S).Doc);
end;

function NativeSig(S: TVmObj): TRef;
begin
  Result := SigOfDoc(TVmNative(S).Name, TVmNative(S).Doc);
end;

function NativeReduce(S: TVmObj; const A: TArgs): TRef;
var
  M, F, T: TRef;
begin
  if (NatSelf(S) = nil) or (NatSelf(S) is TVmModule) then
    Exit(NewStr(TVmNative(S).Name));
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'getattr');
  T := Tuple2(NatSelf(S), Intern(TVmNative(S).Name));
  Result := Tuple2(Ob(F), Ob(T));
end;

function DescrOwner(S: TVmObj): TVmType;
begin
  if S is TVmGetSet then
    Result := TVmGetSet(S).Owner
  else
    Result := TVmNative(S).Owner;
end;

function DescrName(S: TVmObj): string;
begin
  if S is TVmGetSet then
    Result := TVmGetSet(S).Name
  else
    Result := TVmNative(S).Name;
end;

function DescrGetName(S: TVmObj): TRef;
begin
  Result := NewStr(DescrName(S));
end;

function DescrObjClass(S: TVmObj): TRef;
begin
  Result := DescrOwner(S);
end;

function DescrQual(S: TVmObj): TRef;
var
  T: TRef;
begin
  T := GetAttr(DescrOwner(S), Sp[pQualName]);
  Result := NewStr(StrS(Ob(T)) + '.' + DescrName(S));
end;

function GetSetDoc(S: TVmObj): TRef;
begin
  if TVmGetSet(S).Doc = '' then
    Result := NoneO
  else
    Result := NewStr(TVmGetSet(S).Doc);
end;

function DescrReduce(S: TVmObj; const A: TArgs): TRef;
var
  M, F, T: TRef;
begin
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'getattr');
  T := Tuple2(DescrOwner(S), Intern(DescrName(S)));
  Result := Tuple2(Ob(F), Ob(T));
end;

function MethodDescrRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<method ''' + DescrName(S) + ''' of ''' +
    DescrOwner(S).Name + ''' objects>');
end;

function WrapperDescrRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<slot wrapper ''' + DescrName(S) + ''' of ''' +
    DescrOwner(S).Name + ''' objects>');
end;

function GetSetRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<attribute ''' + DescrName(S) + ''' of ''' +
    DescrOwner(S).Name + ''' objects>');
end;

function MemberRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<member ''' + DescrName(S) + ''' of ''' +
    DescrOwner(S).Name + ''' objects>');
end;

function MethodWrapperRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<method-wrapper ''' + TVmNative(S).Name + ''' of ' +
    NatSelf(S).Typ.Name + ' object at ' + Hex(NatSelf(S)) + '>');
end;

{ ---- cell ---- }

function CellRepr(S: TVmObj): TRef;
var
  V: TVmObj;
begin
  V := Ob(TVmCell(S).V);
  if V = nil then
    Result := NewStr('<cell at ' + Hex(S) + ': empty>')
  else
    Result := NewStr('<cell at ' + Hex(S) + ': ' + V.Typ.Name +
      ' object at ' + Hex(V) + '>');
end;

function CellGet(S: TVmObj): TRef;
begin
  Result := TVmCell(S).V;
  if Result = nil then
    raise ValueErr('Cell is empty');
end;

procedure CellSet(S, V: TVmObj);
begin
  TVmCell(S).V := V;
end;

function CellNew(T: TVmType; const A: TArgs): TRef;
var
  C: TVmCell;
begin
  CheckPos('cell', A, 0, 1);
  C := TVmCell.Create(tyCell);
  Result := C;
  if A.N > 0 then
    C.V := A.Arg(0);
  C.Track;
end;

function CellRich(A, B: TVmObj; Op: Integer): TRef;
var
  X, Y: TVmObj;
begin
  if not (B is TVmCell) then
    Exit(NotImplO);
  X := Ob(TVmCell(A).V);
  Y := Ob(TVmCell(B).V);
  if (X <> nil) and (Y <> nil) then
    Exit(RichCompare(X, Y, Op));
  { an empty one is less }
  case Op of
    opEq:
      Result := NewBool((X <> nil) = (Y <> nil));
    opNe:
      Result := NewBool((X <> nil) <> (Y <> nil));
    opLt:
      Result := NewBool(Ord(X <> nil) < Ord(Y <> nil));
    opLe:
      Result := NewBool(Ord(X <> nil) <= Ord(Y <> nil));
    opGt:
      Result := NewBool(Ord(X <> nil) > Ord(Y <> nil));
    else
      Result := NewBool(Ord(X <> nil) >= Ord(Y <> nil));
  end;
end;

{ ---- staticmethod, classmethod ---- }

{ functools_wraps of funcobject.c }
procedure Wraps(W, F: TVmObj);
const
  N: array[0..4] of string = ('__module__', '__name__', '__qualname__',
    '__doc__', '__annotations__');
var
  I: Integer;
  V: TRef;
begin
  for I := 0 to High(N) do
  begin
    V := TryAttrS(F, N[I]);
    if V <> nil then
      GenericSetAttr(W, Intern(N[I]), Ob(V));
  end;
end;

function IsAbstract(O: TVmObj): Boolean;
var
  R: TRef;
begin
  Result := False;
  if O = nil then
    Exit;
  R := TryAttrS(O, '__isabstractmethod__');
  Result := (R <> nil) and Truth(Ob(R));
end;

procedure StaticInit(S: TVmObj; const A: TArgs);
begin
  CheckNoKw('staticmethod', A);
  CheckPos('staticmethod', A, 1, 1);
  TVmBox(S).F[0] := A.Arg(0);
  Wraps(S, A.Arg(0));
end;

procedure ClassInit(S: TVmObj; const A: TArgs);
begin
  CheckNoKw('classmethod', A);
  CheckPos('classmethod', A, 1, 1);
  TVmBox(S).F[0] := A.Arg(0);
  Wraps(S, A.Arg(0));
end;

function GenericNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := Alloc(T);
  Ob(Result).Track;
end;

function StaticGet(D, O, T: TVmObj): TRef;
begin
  Result := TVmBox(D).F[0];
  if Result = nil then
    raise RuntimeErr('uninitialized staticmethod object');
end;

function StaticCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Call(Ob(TVmBox(S).F[0]), A);
end;

function ClassGet(D, O, T: TVmObj): TRef;
var
  F: TVmObj;
begin
  F := Ob(TVmBox(D).F[0]);
  if F = nil then
    raise RuntimeErr('uninitialized classmethod object');
  if T = nil then
    T := O.Typ;
  if F.Typ.S[sGet] <> nil then
    Exit(TTernaryFn(F.Typ.S[sGet])(F, T, T));
  Result := NewMethod(F, T);
end;

function StaticRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<staticmethod(' + ReprS(Ob(TVmBox(S).F[0])) + ')>');
end;

function ClassRepr(S: TVmObj): TRef;
begin
  Result := NewStr('<classmethod(' + ReprS(Ob(TVmBox(S).F[0])) + ')>');
end;

function BoxGet0(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmBox(S).F[0]);
end;

function BoxGet1(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmBox(S).F[1]);
end;

function BoxGet2(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmBox(S).F[2]);
end;

function BoxGet3(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmBox(S).F[3]);
end;

function BoxGet4(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmBox(S).F[4]);
end;

function BoxAbstract(S: TVmObj): TRef;
begin
  Result := NewBool(IsAbstract(Ob(TVmBox(S).F[0])));
end;

function MakeStatic(F: TVmObj): TRef;
begin
  Result := Call1(tyStaticMethod, F);
end;

function MakeClassM(F: TVmObj): TRef;
begin
  Result := Call1(tyClassMethod, F);
end;

{ the staticmethod of a builtin function, made before type() can be called }
function MakeStaticEarly(F: TVmObj): TRef;
begin
  Result := TVmStaticMethod.Create(tyStaticMethod);
  Box(Result).F[0] := F;
end;

function DictGet(S: TVmObj): TRef;
begin
  Result := InstDict(S);
end;

procedure DictSet(S, V: TVmObj);
begin
  if V = nil then
  begin
    S.FDict := nil;
    Exit;
  end;
  if not IsDict(V) then
    raise TypeErr('__dict__ must be set to a dictionary, not a ''' +
      V.Typ.Name + '''');
  S.FDict := V;
end;

{ ---- property ---- }

procedure PropInit(S: TVmObj; const A: TArgs);
var
  P: TObjs;
  B: TVmBox;
  I: Integer;
  D: TRef;
begin
  P := ParseKw('property', A, ['fget', 'fset', 'fdel', 'doc'], 0);
  B := TVmBox(S);
  for I := 0 to 4 do
    B.F[I] := nil;
  for I := 0 to 2 do
    if P[I] <> NoneO then
      B.F[I] := P[I];
  B.B := False;
  if (P[3] <> nil) and (P[3] <> NoneO) then
    D := P[3]
  else if B.F[0] <> nil then
  begin
    D := TryAttr(Ob(B.F[0]), Sp[pDoc]);
    if Ob(D) = NoneO then
      D := nil;
    if D <> nil then
      B.B := True;
  end;
  if S.Typ = tyProperty then
    B.F[3] := D
  else
  begin
    D := NoneIfNil(D);
    try
      SetAttr(S, Sp[pDoc], Ob(D));
    except
      on E: EVmError do
        if B.B or not ErrIs(E, exAttributeError) then
          raise;
    end;
  end;
end;

function PropWhat(S, O: TVmObj; const What: string): string;
begin
  Result := 'property';
  if TVmBox(S).F[4] <> nil then
    Result := Result + ' ' + ReprS(Ob(TVmBox(S).F[4]));
  Result := Result + ' of ' + PythonReprStr(TypeQualName(O.Typ)) +
    ' object has no ' + What;
end;

function PropGet(D, O, T: TVmObj): TRef;
begin
  if (O = nil) or (O = NoneO) then
    Exit(D);
  if TVmBox(D).F[0] = nil then
    raise ErrOf(exAttributeError, PropWhat(D, O, 'getter'));
  Result := Call1(Ob(TVmBox(D).F[0]), O);
end;

procedure PropSet(D, O, V: TVmObj);
begin
  if V = nil then
  begin
    if TVmBox(D).F[2] = nil then
      raise ErrOf(exAttributeError, PropWhat(D, O, 'deleter'));
    Call1(Ob(TVmBox(D).F[2]), O);
  end
  else
  begin
    if TVmBox(D).F[1] = nil then
      raise ErrOf(exAttributeError, PropWhat(D, O, 'setter'));
    Call2(Ob(TVmBox(D).F[1]), O, V);
  end;
end;

function PropCopy(S: TVmObj; Which: Integer; V: TVmObj): TRef;
var
  L: TRefs;
  I: Integer;
  B: TVmBox;
begin
  B := TVmBox(S);
  L := nil;
  SetLength(L, 4);
  for I := 0 to 2 do
    L[I] := NoneIfNil(B.F[I]);
  if V <> NoneO then
    L[Which] := V;
  if B.B and (Ob(L[0]) <> NoneO) then
    L[3] := NoneO
  else
    L[3] := NoneIfNil(B.F[3]);
  Result := CallRefs(S.Typ, L);
  if Ob(Result) is TVmProperty then
    Box(Result).F[4] := B.F[4];
end;

function PropGetter(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PropCopy(S, 0, A.Arg(0));
end;

function PropSetter(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PropCopy(S, 1, A.Arg(0));
end;

function PropDeleter(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PropCopy(S, 2, A.Arg(0));
end;

function PropSetName(S: TVmObj; const A: TArgs): TRef;
begin
  if A.N <> 2 then
    raise TypeErr(Format('__set_name__() takes 2 positional arguments but ' +
      '%d were given', [A.N]));
  TVmBox(S).F[4] := A.Arg(1);
  Result := NoneO;
end;

function PropAbstract(S: TVmObj): TRef;
begin
  Result := NewBool(IsAbstract(Ob(TVmBox(S).F[0])) or
    IsAbstract(Ob(TVmBox(S).F[1])) or IsAbstract(Ob(TVmBox(S).F[2])));
end;

procedure PropSetDoc(S, V: TVmObj);
begin
  TVmBox(S).F[3] := V;
end;

{ ---- bound methods ---- }

function NewMethod(Func, SelfO: TVmObj): TRef;
begin
  Result := TVmMethod.Create(tyMethod);
  Box(Result).F[0] := Func;
  Box(Result).F[1] := SelfO;
  Ob(Result).Track;
end;

function MethodNew(T: TVmType; const A: TArgs): TRef;
begin
  CheckPos('method', A, 2, 2);
  if not Callable(A.Arg(0)) then
    raise TypeErr('first argument must be callable');
  if A.Arg(1) = NoneO then
    raise TypeErr('instance must not be None');
  Result := NewMethod(A.Arg(0), A.Arg(1));
end;

function MethodCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallWithSelf(Ob(TVmBox(S).F[0]), Ob(TVmBox(S).F[1]), A);
end;

function MethodRepr(S: TVmObj): TRef;
var
  Q: TRef;
  N: string;
begin
  Q := TryAttr(Ob(TVmBox(S).F[0]), Sp[pQualName]);
  if Q = nil then
    Q := TryAttr(Ob(TVmBox(S).F[0]), Sp[pName]);
  N := '?';
  if (Q <> nil) and IsStr(Ob(Q)) then
    N := SRef(Q);
  Result := NewStr('<bound method ' + N + ' of ' +
    ReprS(Ob(TVmBox(S).F[1])) + '>');
end;

function MethodGetAttr(O, Name: TVmObj): TRef;
var
  D: TVmObj;
begin
  D := TypeLookup(O.Typ, AttrName(Name));
  if D <> nil then
  begin
    Result := D;
    if D.Typ.S[sGet] <> nil then
      Result := TTernaryFn(D.Typ.S[sGet])(D, O, O.Typ);
    Exit;
  end;
  Result := GetAttr(Ob(TVmBox(O).F[0]), Name);
end;

function MethodRich(A, B: TVmObj; Op: Integer): TRef;
var
  Eq: Boolean;
begin
  if not (Op in [opEq, opNe]) or not (B is TVmMethod) then
    Exit(NotImplO);
  Eq := EqBool(Ob(TVmBox(A).F[0]), Ob(TVmBox(B).F[0])) and
    (Ob(TVmBox(A).F[1]) = Ob(TVmBox(B).F[1]));
  Result := NewBool(Eq = (Op = opEq));
end;

function MethodHash(S: TVmObj): Int64;
begin
  Result := Int64(PtrUInt(Ob(TVmBox(S).F[1])) shr 4) xor
    HashOf(Ob(TVmBox(S).F[0]));
  if Result = -1 then
    Result := -2;
end;

function MethodDoc(S: TVmObj): TRef;
begin
  Result := GetAttr(Ob(TVmBox(S).F[0]), Sp[pDoc]);
end;

function MethodReduce(S: TVmObj; const A: TArgs): TRef;
var
  M, F, N, T: TRef;
begin
  N := GetAttr(Ob(TVmBox(S).F[0]), Sp[pName]);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'getattr');
  T := Tuple2(Ob(TVmBox(S).F[1]), Ob(N));
  Result := Tuple2(Ob(F), Ob(T));
end;

{ method_get: a method that is bound stays as it is }
function MethodGet(D, O, T: TVmObj): TRef;
begin
  Result := D;
end;

{ ---- super ---- }

function SuperCheck(T: TVmType; O: TVmObj): TVmType;
var
  C: TRef;
begin
  if IsType(O) and TVmType(O).IsSub(T) then
    Exit(TVmType(O));
  if O.Typ.IsSub(T) then
    Exit(O.Typ);
  C := TryAttr(O, Sp[pClass]);
  if (C <> nil) and IsType(Ob(C)) and TVmType(Ob(C)).IsSub(T) then
    Exit(TVmType(Ob(C)));
  raise TypeErr('super(type, obj): obj must be an instance or subtype of ' +
    'type');
end;

procedure SuperSet(S: TVmObj; T: TVmType; O: TVmObj);
var
  C: TVmType;
begin
  if O = NoneO then
    O := nil;
  C := nil;
  if O <> nil then
    C := SuperCheck(T, O);
  TVmBox(S).F[0] := T;
  TVmBox(S).F[1] := O;
  TVmBox(S).F[2] := C;
end;

procedure SuperInit(S: TVmObj; const A: TArgs);
var
  T, O: TRef;
begin
  CheckPos('super', A, 0, 2);
  if A.N = 0 then
  begin
    SuperArgs(T, O);
    SuperSet(S, TVmType(Ob(T)), Ob(O));
    Exit;
  end;
  if not IsType(A.Arg(0)) then
    raise TypeErr('super() argument 1 must be a type, not ' +
      A.Arg(0).Typ.Name);
  if A.N = 1 then
    SuperSet(S, TVmType(A.Arg(0)), nil)
  else
    SuperSet(S, TVmType(A.Arg(0)), A.Arg(1));
end;

function NewSuper(T: TVmType; O: TVmObj): TRef;
begin
  Result := TVmSuper.Create(tySuper);
  Ob(Result).Track;
  SuperSet(Ob(Result), T, O);
end;

{ super_getattro }
function SuperGetAttr(S, Name: TVmObj): TRef;
var
  Start: TVmType;
  M: TVmTuple;
  I: Integer;
  D, O: TVmObj;
  Keep: TRef;
begin
  Start := TVmType(Ob(TVmBox(S).F[2]));
  Name := AttrName(Name);
  if (Start <> nil) and (Name <> Sp[pClass]) then
  begin
    M := Start.Mro;
    Keep := M;
    I := 0;
    while (I < M.Count - 1) and (M.Item(I) <> Ob(TVmBox(S).F[0])) do
      Inc(I);
    Inc(I);
    while I < M.Count do
    begin
      D := TVmType(M.Item(I)).Dict.Get(Name);
      if D <> nil then
      begin
        Result := D;
        if D.Typ.S[sGet] <> nil then
        begin
          O := Ob(TVmBox(S).F[1]);
          if O = Start then
            O := nil;
          Result := TTernaryFn(D.Typ.S[sGet])(D, O, Start);
        end;
        Exit;
      end;
      Inc(I);
    end;
  end;
  Result := GenericGetAttr(S, Name);
end;

function SuperRepr(S: TVmObj): TRef;
var
  T: string;
begin
  T := 'NULL';
  if TVmBox(S).F[0] <> nil then
    T := TVmType(Ob(TVmBox(S).F[0])).Name;
  if TVmBox(S).F[2] <> nil then
    Result := NewStr('<super: <class ''' + T + '''>, <' +
      TVmType(Ob(TVmBox(S).F[2])).Name + ' object>>')
  else
    Result := NewStr('<super: <class ''' + T + '''>, NULL>');
end;

function SuperGet(D, O, T: TVmObj): TRef;
begin
  if (O = nil) or (O = NoneO) or (TVmBox(D).F[1] <> nil) then
    Exit(D);
  if D.Typ <> tySuper then
    Exit(Call2(D.Typ, Ob(TVmBox(D).F[0]), O));
  Result := NewSuper(TVmType(Ob(TVmBox(D).F[0])), O);
end;

{ ---- mappingproxy ---- }

function ProxyOf(S: TVmObj): TVmObj; inline;
begin
  Result := Ob(TVmBox(S).F[0]);
end;

function ProxyNew(T: TVmType; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := ParseKw('mappingproxy', A, ['mapping'], 1);
  if (P[0].Typ.S[mpSub] = nil) or IsList(P[0]) or IsTuple(P[0]) then
    raise TypeErr('mappingproxy() argument must be a mapping, not ' +
      P[0].Typ.Name);
  Result := NewMappingProxy(P[0]);
end;

function ProxyLen(S: TVmObj): Int64;
begin
  Result := LenOf(ProxyOf(S));
end;

function ProxySub(S, K: TVmObj): TRef;
begin
  Result := GetItem(ProxyOf(S), K);
end;

function ProxyContains(S, K: TVmObj): Boolean;
begin
  Result := Contains(ProxyOf(S), K);
end;

function ProxyIter(S: TVmObj): TRef;
begin
  Result := Iter(ProxyOf(S));
end;

function ProxyRepr(S: TVmObj): TRef;
begin
  Result := NewStr('mappingproxy(' + ReprS(ProxyOf(S)) + ')');
end;

function ProxyStr(S: TVmObj): TRef;
begin
  Result := Str(ProxyOf(S));
end;

function ProxyHash(S: TVmObj): Int64;
begin
  Result := HashOf(ProxyOf(S));
end;

function ProxyRich(A, B: TVmObj; Op: Integer): TRef;
begin
  Result := RichCompare(ProxyOf(A), B, Op);
end;

function ProxyOr(A, B: TVmObj): TRef;
begin
  if A is TVmProxy then
    A := ProxyOf(A);
  if B is TVmProxy then
    B := ProxyOf(B);
  Result := Binary(A, B, nbOr);
end;

function ProxyIOr(A, B: TVmObj): TRef;
begin
  raise TypeErr('''|='' is not supported by ' + A.Typ.Name +
    '; use ''|'' instead');
  Result := nil;
end;

function ProxyGet(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmObj;
begin
  D := NoneO;
  if A.N > 1 then
    D := A.Arg(1);
  Result := CallMethod(ProxyOf(S), 'get', [A.Arg(0), D]);
end;

function ProxyKeys(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallMethod(ProxyOf(S), 'keys', []);
end;

function ProxyValues(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallMethod(ProxyOf(S), 'values', []);
end;

function ProxyItems(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallMethod(ProxyOf(S), 'items', []);
end;

function ProxyCopy(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallMethod(ProxyOf(S), 'copy', []);
end;

function ProxyReversed(S: TVmObj; const A: TArgs): TRef;
begin
  Result := CallMethod(ProxyOf(S), '__reversed__', []);
end;

{ ---- module ---- }

function NewModule(const Name: string): TRef;
var
  D: TVmDict;
begin
  Result := TVmModule.Create(tyModule);
  D := InstDict(Ob(Result));
  D.PutS('__name__', Ob(NewStr(Name)));
  D.PutS('__doc__', NoneO);
  D.PutS('__package__', NoneO);
  D.PutS('__loader__', NoneO);
  D.PutS('__spec__', NoneO);
  Ob(Result).Track;
end;

procedure ModuleInit(S: TVmObj; const A: TArgs);
var
  P: TObjs;
  D: TVmDict;
begin
  P := ParseKw('module', A, ['name', 'doc'], 1);
  if not IsStr(P[0]) then
    raise TypeErr('module() argument ''name'' must be str, not ' +
      P[0].Typ.Name);
  D := InstDict(S);
  D.PutS('__name__', P[0]);
  if P[1] = nil then
    P[1] := NoneO;
  D.PutS('__doc__', P[1]);
  D.PutS('__package__', NoneO);
  D.PutS('__loader__', NoneO);
  D.PutS('__spec__', NoneO);
end;

function ModuleName(O: TVmObj): string;
var
  N: TVmObj;
begin
  Result := '?';
  if O.FDict = nil then
    Exit;
  N := DictOf(O.FDict).GetS('__name__');
  if (N <> nil) and IsStr(N) then
    Result := SOf(N);
end;

{ the attribute of an object, or nil when it has not one: getattr with
  a default of None }
function AttrOrNone(O: TVmObj; const Name: string): TVmObj;
var
  R: TRef;
begin
  R := VmCore.TryAttrS(O, Name);
  if R = nil then
    Result := nil
  else
    Result := Ob(R);
end;

{ _module_repr_from_spec of importlib._bootstrap, in Pascal }
function ModuleReprFromSpec(Spec: TVmObj): TRef;
var
  Name, Origin, Loader, HasLoc, P: TVmObj;
  R: TRef;
  N: string;
begin
  Name := AttrOrNone(Spec, 'name');
  if (Name = nil) or (Name = NoneO) then
    N := '''?'''
  else
    N := VmCore.ReprS(Name);
  Origin := AttrOrNone(Spec, 'origin');
  if (Origin = nil) or (Origin = NoneO) then
  begin
    Loader := AttrOrNone(Spec, 'loader');
    if (Loader = nil) or (Loader = NoneO) then
      Result := NewStr('<module ' + N + '>')
    else if Loader.Typ.Name = 'NamespaceLoader' then
    begin
      { a namespace package: list(loader._path) }
      P := AttrOrNone(Loader, '_path');
      if P = nil then
        P := NoneO;
      R := VmCore.Repr(P);
      Result := NewStr('<module ' + N + ' (namespace) from ' +
        SRef(R) + '>');
    end
    else
      Result := NewStr('<module ' + N + ' (' + VmCore.ReprS(Loader) +
        ')>')
  end
  else
  begin
    HasLoc := AttrOrNone(Spec, 'has_location');
    if (HasLoc <> nil) and Truth(HasLoc) then
      Result := NewStr('<module ' + N + ' from ' + VmCore.ReprS(Origin) +
        '>')
    else
      { spec.name!r and str(spec.origin), not the name above }
      Result := NewStr('<module ' + VmCore.ReprS(Name) + ' (' +
        VmCore.StrS(Origin) + ')>');
  end;
end;

{ _module_repr of importlib._bootstrap, in Pascal; a real
  _frozen_importlib in sys.modules does the work instead }
function ModuleRepr(S: TVmObj): TRef;
var
  M, Loader, Spec, Name, FileName: TVmObj;
  R: TRef;
  N: string;
begin
  M := nil;
  if Assigned(VmCore.FindModule) then
    M := Ob(VmCore.FindModule('_frozen_importlib'));
  if M <> nil then
    Exit(CallMethod(M, '_module_repr', [S]));
  Loader := AttrOrNone(S, '__loader__');
  Spec := AttrOrNone(S, '__spec__');
  if (Spec <> nil) and (Spec <> NoneO) and Truth(Spec) then
    Exit(ModuleReprFromSpec(Spec));
  Name := AttrOrNone(S, '__name__');
  if Name = nil then
    N := '''?'''
  else
    N := VmCore.ReprS(Name);
  FileName := AttrOrNone(S, '__file__');
  if FileName = nil then
  begin
    if (Loader = nil) or (Loader = NoneO) then
      Result := NewStr('<module ' + N + '>')
    else
      Result := NewStr('<module ' + N + ' (' + VmCore.ReprS(Loader) +
        ')>');
  end
  else
  begin
    R := VmCore.Repr(FileName);
    Result := NewStr('<module ' + N + ' from ' + SRef(R) + '>');
  end;
end;

function ModuleGetAttr(S, Name: TVmObj): TRef;
var
  G, N, Spec: TVmObj;
  R: TRef;
  T: string;
begin
  Result := GenericLookup(S, AttrName(Name));
  if Result <> nil then
    Exit;
  N := nil;
  if S.FDict <> nil then
  begin
    G := DictOf(S.FDict).GetS('__getattr__');
    if G <> nil then
      Exit(Call1(G, Name));
    N := DictOf(S.FDict).GetS('__name__');
  end;
  if (N <> nil) and IsStr(N) then
  begin
    T := '';
    Spec := DictOf(S.FDict).GetS('__spec__');
    if (Spec <> nil) and (Spec <> NoneO) then
    begin
      R := TryAttrS(Spec, '_initializing');
      if (R <> nil) and Truth(Ob(R)) then
        raise AttrErr(S, Name, 'partially initialized module ''' + SOf(N) +
          ''' has no attribute ''' + SOf(Name) + ''' (most likely due to a ' +
          'circular import)');
    end;
    raise AttrErr(S, Name, 'module ''' + SOf(N) + ''' has no attribute ''' +
      SOf(Name) + '''' + T);
  end;
  raise AttrErr(S, Name, 'module has no attribute ''' + SOf(Name) + '''');
end;

function ModuleDir(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
  G: TVmObj;
begin
  D := GetAttr(S, Sp[pDict]);
  if not IsDict(Ob(D)) then
    raise TypeErr('<module>.__dict__ is not a dictionary');
  G := DictOf(D).Get(Sp[pDir]);
  if G <> nil then
    Exit(Call0(G));
  Result := KeyList(DictOf(D));
end;

function ModuleGetAnn(S: TVmObj): TRef;
var
  D: TVmDict;
begin
  D := InstDict(S);
  Result := D.GetS('__annotations__');
  if Result = nil then
  begin
    Result := NewDict;
    D.PutS('__annotations__', Ob(Result));
  end;
end;

procedure ModuleSetAnn(S, V: TVmObj);
begin
  if V <> nil then
    InstDict(S).PutS('__annotations__', V)
  else if not InstDict(S).DelS('__annotations__') then
    raise ErrOf(exAttributeError, '__annotations__');
end;

function DictReadOnly(S: TVmObj): TRef;
begin
  Result := InstDict(S);
end;

{ ---- SimpleNamespace ---- }

function NewNamespace: TRef;
begin
  Result := TVmNamespace.Create(tySimpleNamespace);
  Ob(Result).Track;
end;

procedure NsInit(S: TVmObj; const A: TArgs);
var
  I: Integer;
begin
  if A.N > 0 then
    raise TypeErr('no positional arguments expected');
  for I := 0 to A.NKw - 1 do
    InstDict(S).Put(A.Kw.Item(I), A.Arg(A.N + I));
end;

function NsRepr(S: TVmObj): TRef;
var
  Name, T: string;
  P: Integer;
  K, V: TVmObj;
  Keys: TRef;
begin
  Name := S.Typ.Name;
  if S.Typ = tySimpleNamespace then
    Name := 'namespace';
  if not ReprEnter(S) then
    Exit(NewStr(Name + '(...)'));
  try
    Keys := KeyList(InstDict(S));
    T := '';
    for P := 0 to ListOfRef(Keys).Count - 1 do
    begin
      K := ListOfRef(Keys).Item(P);
      if not IsStr(K) or (SOf(K) = '') then
        Continue;
      V := InstDict(S).Get(K);
      if V = nil then
        Continue;
      if T <> '' then
        T := T + ', ';
      T := T + SOf(K) + '=' + ReprS(V);
    end;
    Result := NewStr(Name + '(' + T + ')');
  finally
    ReprLeave(S);
  end;
end;

function NsRich(A, B: TVmObj; Op: Integer): TRef;
begin
  if (A is TVmNamespace) and (B is TVmNamespace) then
    Result := RichCompare(InstDict(A), InstDict(B), Op)
  else
    Result := NotImplO;
end;

function NsReduce(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Tuple3(S.Typ, Ob(EmptyTuple), InstDict(S));
end;

{ ---- types.GenericAlias ---- }

function NewAlias(Origin, Args: TVmObj): TRef;
begin
  Result := TVmAlias.Create(tyAlias);
  Box(Result).F[0] := Origin;
  if IsTuple(Args) then
    Box(Result).F[1] := Args
  else
    Box(Result).F[1] := Tuple1(Args);
  Ob(Result).Track;
end;

{ __class_getitem__ of the builtin types }
function GetClassItem(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewAlias(S, A.Arg(0));
end;

function AliasNew(T: TVmType; const A: TArgs): TRef;
begin
  CheckNoKw('GenericAlias', A);
  CheckPos('GenericAlias', A, 2, 2);
  Result := Alloc(T);
  Box(Result).F[0] := A.Arg(0);
  if IsTuple(A.Arg(1)) then
    Box(Result).F[1] := A.Arg(1)
  else
    Box(Result).F[1] := Tuple1(A.Arg(1));
  Ob(Result).Track;
end;

function TypeText(P: TVmObj; InUnion: Boolean): string;
var
  Q, M, O, G: TRef;
begin
  if InUnion and (P = tyNone) then
    Exit('None');
  if not InUnion and (P = EllipsisO) then
    Exit('...');
  O := TryAttrS(P, '__origin__');
  if O <> nil then
  begin
    G := TryAttrS(P, '__args__');
    if G <> nil then
      Exit(ReprS(P));
  end;
  Q := TryAttr(P, Sp[pQualName]);
  if Q = nil then
    Exit(ReprS(P));
  M := TryAttr(P, Sp[pModule]);
  if (M = nil) or (Ob(M) = NoneO) then
    Exit(ReprS(P));
  Result := StrS(Ob(Q));
  if not IsStr(Ob(M)) or (SRef(M) <> 'builtins') then
    Result := StrS(Ob(M)) + '.' + Result;
end;

function AliasRepr(S: TVmObj): TRef;
var
  T: string;
  A: TVmTuple;
  I, J: Integer;
  L: TVmList;
begin
  T := '';
  if TVmBox(S).B then
    T := '*';
  T := T + TypeText(Ob(TVmBox(S).F[0]), False) + '[';
  A := TupleOf(TVmBox(S).F[1]);
  for I := 0 to A.Count - 1 do
  begin
    if I > 0 then
      T := T + ', ';
    if A.Item(I).Typ = tyList then
    begin
      L := TVmList(A.Item(I));
      T := T + '[';
      for J := 0 to L.Count - 1 do
      begin
        if J > 0 then
          T := T + ', ';
        T := T + TypeText(L.Item(J), False);
      end;
      T := T + ']';
    end
    else
      T := T + TypeText(A.Item(I), False);
  end;
  if A.Count = 0 then
    T := T + '()';
  Result := NewStr(T + ']');
end;

procedure AddOnce(var R: TRefs; O: TVmObj);
var
  I: Integer;
begin
  for I := 0 to High(R) do
    if Ob(R[I]) = O then
      Exit;
  SetLength(R, Length(R) + 1);
  R[High(R)] := O;
end;

function MakeParameters(Args: TVmTuple): TRef;
var
  R: TRefs;
  I, J: Integer;
  T: TVmObj;
  X: TRef;
begin
  R := nil;
  for I := 0 to Args.Count - 1 do
  begin
    T := Args.Item(I);
    if IsType(T) then
      Continue;
    X := TryAttrS(T, '__typing_subst__');
    if X <> nil then
      AddOnce(R, T)
    else
    begin
      X := TryAttrS(T, '__parameters__');
      if (X <> nil) and IsTuple(Ob(X)) then
        for J := 0 to TupleOf(X).Count - 1 do
          AddOnce(R, TupleOf(X).Item(J));
    end;
  end;
  Result := NewTuple(R);
end;

function TupleIndex(T: TVmTuple; O: TVmObj): Integer;
var
  I: Integer;
begin
  for I := 0 to T.Count - 1 do
    if T.Item(I) = O then
      Exit(I);
  Result := -1;
end;

procedure Push(var R: TRefs; O: TVmObj);
begin
  SetLength(R, Length(R) + 1);
  R[High(R)] := O;
end;

{ subs_tvars }
function SubsTVars(O: TVmObj; Params: TVmTuple; const Items: TRefs): TRef;
var
  P: TRef;
  R: TRefs;
  I, J, K: Integer;
  X, Pa: TVmObj;
begin
  P := TryAttrS(O, '__parameters__');
  if (P = nil) or not IsTuple(Ob(P)) or (TupleOf(P).Count = 0) then
    Exit(O);
  R := nil;
  for I := 0 to TupleOf(P).Count - 1 do
  begin
    X := TupleOf(P).Item(I);
    K := TupleIndex(Params, X);
    if K >= 0 then
    begin
      Pa := Params.Item(K);
      X := Ob(Items[K]);
      if (Pa.Typ.S[sIter] <> nil) and IsTuple(X) then
      begin
        for J := 0 to TVmTuple(X).Count - 1 do
          Push(R, TVmTuple(X).Item(J));
        Continue;
      end;
    end;
    Push(R, X);
  end;
  P := NewTuple(R);
  Result := GetItem(O, Ob(P));
end;

function SubsParameters(SelfO: TVmObj; Args, Params: TVmTuple;
  Item: TVmObj): TRef;
var
  R, Items, One: TRefs;
  It, X, U: TRef;
  I, J: Integer;
  A: TVmObj;
  Unpack: Boolean;
begin
  if Params.Count = 0 then
    raise TypeErr(ReprS(SelfO) + ' is not a generic class');
  { _unpack_args }
  if IsTuple(Item) then
    One := TVmTuple(Item).A
  else
  begin
    SetLength(One, 1);
    One[0] := Item;
  end;
  R := nil;
  for I := 0 to High(One) do
  begin
    A := Ob(One[I]);
    if not IsType(A) then
    begin
      X := TryAttrS(A, '__typing_unpacked_tuple_args__');
      if (X <> nil) and IsTuple(Ob(X)) and not ((TupleOf(X).Count > 0) and
        (TupleOf(X).Item(TupleOf(X).Count - 1) = EllipsisO)) then
      begin
        for J := 0 to TupleOf(X).Count - 1 do
          Push(R, TupleOf(X).Item(J));
        Continue;
      end;
    end;
    Push(R, A);
  end;
  It := NewTuple(R);
  for I := 0 to Params.Count - 1 do
  begin
    X := TryAttrS(Params.Item(I), '__typing_prepare_subst__');
    if (X <> nil) and (Ob(X) <> NoneO) then
    begin
      if not IsTuple(Ob(It)) then
        It := Tuple1(Ob(It));
      It := Call2(Ob(X), SelfO, Ob(It));
    end;
  end;
  if IsTuple(Ob(It)) then
    Items := TupleOf(It).A
  else
  begin
    Items := nil;
    SetLength(Items, 1);
    Items[0] := It;
  end;
  if Length(Items) <> Params.Count then
    raise TypeErr(Format('Too %s arguments for %s; actual %d, expected %d',
      [BoolToStr(Length(Items) > Params.Count, 'many', 'few'), ReprS(SelfO),
      Length(Items), Params.Count]));
  R := nil;
  for I := 0 to Args.Count - 1 do
  begin
    A := Args.Item(I);
    if IsType(A) then
    begin
      Push(R, A);
      Continue;
    end;
    U := TryAttrS(A, '__typing_is_unpacked_typevartuple__');
    Unpack := (U <> nil) and Truth(Ob(U));
    X := TryAttrS(A, '__typing_subst__');
    if X <> nil then
      X := Call1(Ob(X), Ob(Items[TupleIndex(Params, A)]))
    else
      X := SubsTVars(A, Params, Items);
    if Unpack then
      for J := 0 to TupleOf(X).Count - 1 do
        Push(R, TupleOf(X).Item(J))
    else
      Push(R, Ob(X));
  end;
  Result := NewTuple(R);
end;

function AliasParams(S: TVmObj): TRef;
begin
  if TVmBox(S).F[2] = nil then
    TVmBox(S).F[2] := MakeParameters(TupleOf(TVmBox(S).F[1]));
  Result := TVmBox(S).F[2];
end;

function AliasSub(S, K: TVmObj): TRef;
var
  N: TRef;
begin
  N := AliasParams(S);
  N := SubsParameters(S, TupleOf(TVmBox(S).F[1]), TupleOf(N), K);
  Result := NewAlias(Ob(TVmBox(S).F[0]), Ob(N));
  Box(Result).B := TVmBox(S).B;
end;

function AliasHash(S: TVmObj): Int64;
begin
  Result := HashOf(Ob(TVmBox(S).F[0])) xor HashOf(Ob(TVmBox(S).F[1]));
  if Result = -1 then
    Result := -2;
end;

function AliasCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Call(Ob(TVmBox(S).F[0]), A);
  { set_orig_class }
  try
    SetAttrS(Ob(Result), '__orig_class__', S);
  except
    on E: EVmError do
      if not ErrIs(E, exAttributeError) and not ErrIs(E, exTypeError) then
        raise;
  end;
end;

function AliasGetAttr(S, Name: TVmObj): TRef;
var
  N: string;
begin
  if IsStr(Name) then
  begin
    N := SOf(Name);
    if (N <> '__class__') and (N <> '__origin__') and (N <> '__args__') and
      (N <> '__unpacked__') and (N <> '__parameters__') and
      (N <> '__typing_unpacked_tuple_args__') and
      (N <> '__mro_entries__') and (N <> '__reduce_ex__') and
      (N <> '__reduce__') and (N <> '__copy__') and
      (N <> '__deepcopy__') then
      Exit(GetAttr(Ob(TVmBox(S).F[0]), Name));
  end;
  Result := GenericGetAttr(S, Name);
end;

function AliasRich(A, B: TVmObj; Op: Integer): TRef;
var
  Eq: Boolean;
begin
  if not (B is TVmAlias) or not (Op in [opEq, opNe]) then
    Exit(NotImplO);
  Eq := (TVmBox(A).B = TVmBox(B).B) and
    EqBool(Ob(TVmBox(A).F[0]), Ob(TVmBox(B).F[0])) and
    EqBool(Ob(TVmBox(A).F[1]), Ob(TVmBox(B).F[1]));
  Result := NewBool(Eq = (Op = opEq));
end;

function AliasIter(S: TVmObj): TRef;
begin
  Result := TVmBox.Create(tyAliasIter);
  Box(Result).F[0] := S;
  Ob(Result).Track;
end;

function AliasIterNext(S: TVmObj): TRef;
var
  O: TVmBox;
begin
  O := Box(TVmBox(S).F[0]);
  if O = nil then
    Exit(nil);
  Result := NewAlias(Ob(O.F[0]), Ob(O.F[1]));
  Box(Result).B := True;
  TVmBox(S).F[0] := nil;
end;

function AliasIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  M, F, T: TRef;
begin
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  if TVmBox(S).F[0] <> nil then
    T := Tuple1(Ob(TVmBox(S).F[0]))
  else
    T := Tuple1(Ob(EmptyTuple));
  Result := Tuple2(Ob(F), Ob(T));
end;

function AliasMroEntries(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Tuple1(Ob(TVmBox(S).F[0]));
end;

function AliasInstCheck(S: TVmObj; const A: TArgs): TRef;
begin
  raise TypeErr('isinstance() argument 2 cannot be a parameterized generic');
  Result := nil;
end;

function AliasSubCheck(S: TVmObj; const A: TArgs): TRef;
begin
  raise TypeErr('issubclass() argument 2 cannot be a parameterized generic');
  Result := nil;
end;

function AliasReduce(S: TVmObj; const A: TArgs): TRef;
var
  M, F, T: TRef;
begin
  if TVmBox(S).B then
  begin
    M := ImportModule('builtins');
    F := GetAttrS(Ob(M), 'next');
    T := NewAlias(Ob(TVmBox(S).F[0]), Ob(TVmBox(S).F[1]));
    T := Iter(Ob(T));
    T := Tuple1(Ob(T));
    Exit(Tuple2(Ob(F), Ob(T)));
  end;
  T := Tuple2(Ob(TVmBox(S).F[0]), Ob(TVmBox(S).F[1]));
  Result := Tuple2(tyAlias, Ob(T));
end;

function AliasDir(S: TVmObj; const A: TArgs): TRef;
const
  N: array[0..10] of string = ('__class__', '__origin__', '__args__',
    '__unpacked__', '__parameters__', '__typing_unpacked_tuple_args__',
    '__mro_entries__', '__reduce_ex__', '__reduce__', '__copy__',
    '__deepcopy__');
var
  I: Integer;
begin
  Result := Dir(Ob(TVmBox(S).F[0]));
  for I := 0 to High(N) do
    if not Contains(Ob(Result), Intern(N[I])) then
      ListOfRef(Result).Append(Intern(N[I]));
end;

function AliasUnpacked(S: TVmObj): TRef;
begin
  Result := NewBool(TVmBox(S).B);
end;

function AliasUnpackedArgs(S: TVmObj): TRef;
begin
  Result := NoneO;
  if TVmBox(S).B and (Ob(TVmBox(S).F[0]) = tyTuple) then
    Result := TVmBox(S).F[1];
end;

{ ---- types.UnionType ---- }

function Unionable(O: TVmObj): Boolean;
begin
  Result := (O = NoneO) or IsType(O) or (O is TVmAlias) or (O is TVmUnion) or
    (Assigned(MoreUnionable) and MoreUnionable(O));
end;

function NewUnion(Args: TVmTuple): TRef;
begin
  Result := TVmUnion.Create(tyUnion);
  Box(Result).F[0] := Args;
  Ob(Result).Track;
end;

function UnionOr(A, B: TVmObj): TRef;
var
  R: TRefs;
  T: TRef;

  procedure Add(O: TVmObj);
  var
    I: Integer;
  begin
    if O is TVmUnion then
    begin
      for I := 0 to TupleOf(TVmBox(O).F[0]).Count - 1 do
        Add(TupleOf(TVmBox(O).F[0]).Item(I));
      Exit;
    end;
    if O = NoneO then
      O := tyNone;
    for I := 0 to High(R) do
      if (Ob(R[I]) = O) or ((Ob(R[I]) is TVmAlias) and (O is TVmAlias) and
        EqBool(Ob(R[I]), O)) then
        Exit;
    Push(R, O);
  end;

var
  N: Integer;
begin
  if not Unionable(A) or not Unionable(B) then
    Exit(NotImplO);
  R := nil;
  Add(A);
  N := Length(R);
  Add(B);
  if Length(R) = N then
    { nothing new }
    Exit(A);
  T := NewTuple(R);
  Result := NewUnion(TupleOf(T));
end;

function UnionRepr(S: TVmObj): TRef;
var
  T: string;
  I: Integer;
  A: TVmTuple;
begin
  T := '';
  A := TupleOf(TVmBox(S).F[0]);
  for I := 0 to A.Count - 1 do
  begin
    if I > 0 then
      T := T + ' | ';
    T := T + TypeText(A.Item(I), True);
  end;
  Result := NewStr(T);
end;

function SetOf(const R: TRef; const Kind: string): TRef;
var
  M, F: TRef;
begin
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), Kind);
  Result := Call1(Ob(F), Ob(R));
end;

function UnionRich(A, B: TVmObj; Op: Integer): TRef;
var
  X, Y: TRef;
begin
  if not (B is TVmUnion) or not (Op in [opEq, opNe]) then
    Exit(NotImplO);
  X := SetOf(TVmBox(A).F[0], 'set');
  Y := SetOf(TVmBox(B).F[0], 'set');
  Result := RichCompare(Ob(X), Ob(Y), Op);
end;

function UnionHash(S: TVmObj): Int64;
var
  X: TRef;
begin
  X := SetOf(TVmBox(S).F[0], 'frozenset');
  Result := HashOf(Ob(X));
end;

function UnionParams(S: TVmObj): TRef;
begin
  if TVmBox(S).F[1] = nil then
    TVmBox(S).F[1] := MakeParameters(TupleOf(TVmBox(S).F[0]));
  Result := TVmBox(S).F[1];
end;

function UnionSub(S, K: TVmObj): TRef;
var
  N: TRef;
  I: Integer;
begin
  N := UnionParams(S);
  N := SubsParameters(S, TupleOf(TVmBox(S).F[0]), TupleOf(N), K);
  if TupleOf(N).Count = 0 then
    Exit(NewUnion(TupleOf(N)));
  Result := TupleOf(N).A[0];
  for I := 1 to TupleOf(N).Count - 1 do
    Result := Binary(Ob(Result), TupleOf(N).Item(I), nbOr);
end;

function UnionCheck(S, O: TVmObj; Inst: Boolean): TRef;
var
  I: Integer;
  A: TVmTuple;
  Fn: string;
begin
  A := TupleOf(TVmBox(S).F[0]);
  Fn := 'issubclass()';
  if Inst then
    Fn := 'isinstance()';
  for I := 0 to A.Count - 1 do
    if A.Item(I) is TVmAlias then
      raise TypeErr(Fn + ' argument 2 cannot be a parameterized generic');
  if not Inst and not IsType(O) then
    raise TypeErr('issubclass() arg 1 must be a class');
  for I := 0 to A.Count - 1 do
    if IsType(A.Item(I)) then
      if (Inst and IsInstance(O, A.Item(I))) or
        (not Inst and IsSubclass(O, A.Item(I))) then
        Exit(TrueO);
  Result := FalseO;
end;

function UnionInstCheck(S: TVmObj; const A: TArgs): TRef;
begin
  Result := UnionCheck(S, A.Arg(0), True);
end;

function UnionSubCheck(S: TVmObj; const A: TArgs): TRef;
begin
  Result := UnionCheck(S, A.Arg(0), False);
end;

{ ---- weak references ---- }

function NewWeakRef(T: TVmType; O, Callback: TVmObj): TRef;
var
  W: TVmWeak;
begin
  if not (tfWeak in O.Typ.Flags) then
    raise TypeErr('cannot create weak reference to ''' + O.Typ.Name +
      ''' object');
  if Callback = NoneO then
    Callback := nil;
  if (Callback = nil) then
  begin
    { one for all without a callback }
    W := O.FWeak;
    while W <> nil do
    begin
      if (W.Typ = T) and (W.Callback = nil) and ((T = tyWeakRef) or
        (T = tyWeakProxy) or (T = tyWeakCallableProxy)) and
        (W.RefCount > 0) then
        Exit(W);
      W := W.NextW;
    end;
  end;
  Result := Alloc(T);
  W := TVmWeak(Ob(Result));
  W.Callback := Callback;
  W.Attach(O);
  W.Track;
end;

function WeakNew(T: TVmType; const A: TArgs): TRef;
var
  Cb: TVmObj;
begin
  if T = tyWeakRef then
    CheckNoKw('ref', A);
  CheckPos('__new__', MakeArgs(nil, A.N, nil), 1, 2);
  Cb := nil;
  if A.N > 1 then
    Cb := A.Arg(1);
  Result := NewWeakRef(T, A.Arg(0), Cb);
end;

procedure WeakInit(S: TVmObj; const A: TArgs);
begin
  CheckNoKw('ref', A);
  CheckPos('__init__', A, 1, 2);
end;

function WeakCall(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('weakref', A);
  if A.N > 0 then
    raise TypeErr(Format('weakref() takes at most 0 arguments (%d given)',
      [A.N]));
  Result := TVmWeak(S).Target;
  Result := NoneIfNil(Result);
end;

function WeakRepr(S: TVmObj): TRef;
var
  T: TVmObj;
  N: TRef;
begin
  T := TVmWeak(S).Target;
  if T = nil then
    Exit(NewStr('<weakref at ' + Hex(S) + '; dead>'));
  N := TryAttr(T, Sp[pName]);
  if (N <> nil) and IsStr(Ob(N)) then
    Result := NewStr('<weakref at ' + Hex(S) + '; to ''' + T.Typ.Name +
      ''' at ' + Hex(T) + ' (' + SRef(N) + ')>')
  else
    Result := NewStr('<weakref at ' + Hex(S) + '; to ''' + T.Typ.Name +
      ''' at ' + Hex(T) + '>');
end;

function WeakHash(S: TVmObj): Int64;
begin
  with TVmWeak(S) do
  begin
    if not HashDone then
    begin
      if Target = nil then
        raise TypeErr('weak object has gone away');
      HashV := HashOf(Target);
      HashDone := True;
    end;
    Result := HashV;
  end;
end;

function WeakRich(A, B: TVmObj; Op: Integer): TRef;
var
  X, Y: TRef;
begin
  if not (Op in [opEq, opNe]) or not (B is TVmWeak) then
    Exit(NotImplO);
  X := TVmWeak(A).Target;
  Y := TVmWeak(B).Target;
  if (X = nil) or (Y = nil) then
    Exit(NewBool((A = B) = (Op = opEq)));
  Result := RichCompare(Ob(X), Ob(Y), Op);
end;

function WeakCallback(S: TVmObj): TRef;
begin
  Result := NoneIfNil(TVmWeak(S).Callback);
end;

{ proxies: every slot goes to the referent }
function Un(O: TVmObj): TVmObj;
begin
  Result := O;
  if (O <> nil) and ((O.Typ = tyWeakProxy) or (O.Typ = tyWeakCallableProxy))
    then
  begin
    Result := TVmWeak(O).Target;
    if Result = nil then
      raise ErrOf(exReferenceError, 'weakly-referenced object no longer ' +
        'exists');
  end;
end;

function PxRepr(S: TVmObj): TRef;
var
  T: TVmObj;
begin
  T := TVmWeak(S).Target;
  if T = nil then
    Result := NewStr('<weakproxy at ' + Hex(S) + ' to NoneType at ' +
      Hex(NoneO) + '>')
  else
    Result := NewStr('<weakproxy at ' + Hex(S) + ' to ' + T.Typ.Name +
      ' at ' + Hex(T) + '>');
end;

function PxStr(S: TVmObj): TRef;
begin
  Result := Str(Un(S));
end;

function PxGetAttr(S, N: TVmObj): TRef;
begin
  Result := GetAttr(Un(S), N);
end;

procedure PxSetAttr(S, N, V: TVmObj);
begin
  SetAttr(Un(S), N, V);
end;

function PxRich(A, B: TVmObj; Op: Integer): TRef;
begin
  Result := RichCompare(Un(A), Un(B), Op);
end;

function PxIter(S: TVmObj): TRef;
begin
  Result := Iter(Un(S));
end;

function PxNext(S: TVmObj): TRef;
begin
  if not IsIterator(Un(S)) then
    raise TypeErr('Weakref proxy referenced a non-iterator ''' +
      Un(S).Typ.Name + ''' object');
  Result := IterNext(Un(S));
end;

function PxCall(S: TVmObj; const A: TArgs): TRef;
begin
  Result := Call(Un(S), A);
end;

function PxLen(S: TVmObj): Int64;
begin
  Result := LenOf(Un(S));
end;

function PxBool(S: TVmObj): Boolean;
begin
  Result := Truth(Un(S));
end;

function PxSub(S, K: TVmObj): TRef;
begin
  Result := GetItem(Un(S), K);
end;

procedure PxAss(S, K, V: TVmObj);
begin
  SetItem(Un(S), K, V);
end;

function PxContains(S, V: TVmObj): Boolean;
begin
  Result := Contains(Un(S), V);
end;

function PxPow(A, B, C: TVmObj): TRef;
begin
  Result := Power(Un(A), Un(B), Un(C));
end;

function PxNbAdd(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbAdd);
end;

function PxNiAdd(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbAdd);
end;

function PxNbSub(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbSub);
end;

function PxNiSub(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbSub);
end;

function PxNbMul(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbMul);
end;

function PxNiMul(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbMul);
end;

function PxNbMod(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbMod);
end;

function PxNiMod(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbMod);
end;

function PxNbDivmod(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbDivmod);
end;

function PxNbLsh(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbLsh);
end;

function PxNiLsh(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbLsh);
end;

function PxNbRsh(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbRsh);
end;

function PxNiRsh(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbRsh);
end;

function PxNbAnd(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbAnd);
end;

function PxNiAnd(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbAnd);
end;

function PxNbXor(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbXor);
end;

function PxNiXor(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbXor);
end;

function PxNbOr(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbOr);
end;

function PxNiOr(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbOr);
end;

function PxNbFloorDiv(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbFloorDiv);
end;

function PxNiFloorDiv(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbFloorDiv);
end;

function PxNbTrueDiv(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbTrueDiv);
end;

function PxNiTrueDiv(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbTrueDiv);
end;

function PxNbMatMul(A, B: TVmObj): TRef;
begin
  Result := Binary(Un(A), Un(B), nbMatMul);
end;

function PxNiMatMul(A, B: TVmObj): TRef;
begin
  Result := InPlace(Un(A), Un(B), nbMatMul);
end;

function PxNbNeg(S: TVmObj): TRef;
begin
  Result := Unary(Un(S), nbNeg);
end;

function PxNbPos(S: TVmObj): TRef;
begin
  Result := Unary(Un(S), nbPos);
end;

function PxNbAbs(S: TVmObj): TRef;
begin
  Result := Unary(Un(S), nbAbs);
end;

function PxNbInvert(S: TVmObj): TRef;
begin
  Result := Unary(Un(S), nbInvert);
end;

function PxIndex(S: TVmObj): TRef;
begin
  Result := Index(Un(S));
end;

function PxInt(S: TVmObj): TRef;
begin
  Result := Call1(tyInt, Un(S));
end;

function PxFloat(S: TVmObj): TRef;
begin
  Result := Call1(tyFloat, Un(S));
end;

procedure SetProxySlots(T: TVmType);
begin
  T.S[nbAdd] := @PxNbAdd;
  T.S[niAdd] := @PxNiAdd;
  T.S[nbSub] := @PxNbSub;
  T.S[niSub] := @PxNiSub;
  T.S[nbMul] := @PxNbMul;
  T.S[niMul] := @PxNiMul;
  T.S[nbMod] := @PxNbMod;
  T.S[niMod] := @PxNiMod;
  T.S[nbDivmod] := @PxNbDivmod;
  T.S[nbLsh] := @PxNbLsh;
  T.S[niLsh] := @PxNiLsh;
  T.S[nbRsh] := @PxNbRsh;
  T.S[niRsh] := @PxNiRsh;
  T.S[nbAnd] := @PxNbAnd;
  T.S[niAnd] := @PxNiAnd;
  T.S[nbXor] := @PxNbXor;
  T.S[niXor] := @PxNiXor;
  T.S[nbOr] := @PxNbOr;
  T.S[niOr] := @PxNiOr;
  T.S[nbFloorDiv] := @PxNbFloorDiv;
  T.S[niFloorDiv] := @PxNiFloorDiv;
  T.S[nbTrueDiv] := @PxNbTrueDiv;
  T.S[niTrueDiv] := @PxNiTrueDiv;
  T.S[nbMatMul] := @PxNbMatMul;
  T.S[niMatMul] := @PxNiMatMul;
  T.S[nbNeg] := @PxNbNeg;
  T.S[nbPos] := @PxNbPos;
  T.S[nbAbs] := @PxNbAbs;
  T.S[nbInvert] := @PxNbInvert;
  T.S[sRepr] := @PxRepr;
  T.S[sStr] := @PxStr;
  T.S[sGetAttr] := @PxGetAttr;
  T.S[sSetAttr] := @PxSetAttr;
  T.S[sRich] := @PxRich;
  T.S[sIter] := @PxIter;
  T.S[sNext] := @PxNext;
  T.S[mpLen] := @PxLen;
  T.S[sqLen] := @PxLen;
  T.S[nbBool] := @PxBool;
  T.S[mpSub] := @PxSub;
  T.S[mpAss] := @PxAss;
  T.S[sqContains] := @PxContains;
  T.S[nbPow] := @PxPow;
  T.S[nbIndex] := @PxIndex;
  T.S[nbInt] := @PxInt;
  T.S[nbFloat] := @PxFloat;
  T.S[sHash] := @HashNotImpl;
end;

{ ---- the beginning ---- }

procedure InitTypes;
var
  T: TVmType;
begin
  tyStaticMethod := NewStatic('staticmethod', nil, TVmStaticMethod,
    [tfBase, tfDict]);
  tyStaticMethod.BasicSize := 32;
  MakeStaticMethod := @MakeStaticEarly;
  GenericAliasNew := @NewAlias;
  { object }
  T := tyObject;
  T.S[sRepr] := @ObjectRepr;
  T.S[sStr] := @ObjectStr;
  T.S[sHash] := @ObjectHash;
  T.S[sRich] := @ObjectRich;
  T.S[sNew] := @ObjectNew;
  T.S[sInit] := @ObjectInit;
  AddGet(T, '__class__', @ObjectGetClass, @ObjectSetClass);
  AddMethod(T, '__reduce_ex__', @ObjectReduceEx, mkOne);
  AddMethod(T, '__reduce__', @ObjectReduce, mkNoArgs);
  AddMethod(T, '__getstate__', @ObjectGetStateM, mkNoArgs);
  AddClassMethod(T, '__subclasshook__', @ReturnNotImpl, mkAny);
  AddClassMethod(T, '__init_subclass__', @ReturnNone, mkNoArgs);
  AddMethod(T, '__format__', @ObjectFormat, mkOne);
  AddMethod(T, '__sizeof__', @ObjectSizeof, mkNoArgs);
  AddMethod(T, '__dir__', @ObjectDir, mkNoArgs);
  T.Doc := 'The base class of the class hierarchy.'#10#10 +
    'When called, it accepts no arguments and returns a new featureless'#10 +
    'instance that has no instance attributes and cannot be given any.'#10;
  ReadyType(T);
  { type }
  T := tyType;
  T.S[sRepr] := @TypeRepr;
  T.S[sCall] := @TypeCall;
  T.S[sInit] := @TypeInit;
  T.S[nbOr] := @UnionOr;
  AddMethod(T, 'mro', @TypeMroM, mkNoArgs);
  AddMethod(T, '__subclasses__', @TypeSubclasses, mkNoArgs);
  AddClassMethod(T, '__prepare__', @TypePrepare, mkAny);
  AddMethod(T, '__instancecheck__', @TypeInstCheck, mkOne);
  AddMethod(T, '__subclasscheck__', @TypeSubCheck, mkOne);
  AddMethod(T, '__dir__', @TypeDir, mkNoArgs);
  AddMethod(T, '__sizeof__', @TypeSizeof, mkNoArgs);
  AddGet(T, '__basicsize__', @TypeBasicSize, nil, True);
  AddGet(T, '__itemsize__', @TypeItemSize, nil, True);
  AddGet(T, '__flags__', @TypeFlagsOf, nil, True);
  AddGet(T, '__weakrefoffset__', @TypeWeakOffset, nil, True);
  AddGet(T, '__base__', @TypeGetBase, nil, True);
  AddGet(T, '__dictoffset__', @TypeDictOffset, nil, True);
  AddGet(T, '__name__', @TypeGetName, @TypeSetName);
  AddGet(T, '__qualname__', @TypeGetQual, @TypeSetQual);
  AddGet(T, '__bases__', @TypeGetBases, @TypeSetBases);
  AddGet(T, '__mro__', @TypeGetMro, nil, False);
  AddGet(T, '__module__', @TypeGetModule, @TypeSetModule);
  AddGet(T, '__abstractmethods__', @TypeGetAbstract, @TypeSetAbstract);
  AddGet(T, '__dict__', @TypeGetDict);
  AddGet(T, '__doc__', @TypeGetDoc, @TypeSetDoc);
  AddGet(T, '__text_signature__', @TypeGetSig);
  AddGet(T, '__annotations__', @TypeGetAnn, @TypeSetAnn);
  AddGet(T, '__type_params__', @TypeGetParams, @TypeSetParams);
  ReadyType(T);
  { the singletons }
  T := tyNone;
  T.S[sRepr] := @NoneRepr;
  T.S[sHash] := @NoneHash;
  T.S[nbBool] := @NoneBool;
  T.S[sNew] := @NoneNew;
  ReadyType(T);
  T := tyNotImpl;
  T.S[sRepr] := @NotImplRepr;
  T.S[nbBool] := @NotImplBool;
  T.S[sNew] := @NotImplNew;
  AddMethod(T, '__reduce__', @ReprReduce, mkNoArgs);
  ReadyType(T);
  T := tyEllipsis;
  T.S[sRepr] := @EllipsisRepr;
  T.S[sNew] := @EllipsisNew;
  AddMethod(T, '__reduce__', @ReprReduce, mkNoArgs);
  ReadyType(T);
  { functions of Pascal }
  T := tyNative;
  T.S[sRepr] := @NativeRepr;
  T.S[sHash] := @NativeHash;
  T.S[sRich] := @NativeRich;
  AddGet(T, '__name__', @NativeName);
  AddGet(T, '__qualname__', @NativeQual);
  AddGet(T, '__self__', @NativeSelf);
  AddGet(T, '__doc__', @NativeDoc);
  AddGet(T, '__text_signature__', @NativeSig);
  AddGet(T, '__module__', @NativeModule, @NativeSetModule, True);
  AddMethod(T, '__reduce__', @NativeReduce, mkNoArgs);
  ReadyType(T);
  T := tyMethodDescr;
  T.S[sRepr] := @MethodDescrRepr;
  AddGet(T, '__objclass__', @DescrObjClass, nil, True);
  AddGet(T, '__name__', @DescrGetName, nil, True);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @NativeDoc);
  AddGet(T, '__text_signature__', @NativeSig);
  AddMethod(T, '__reduce__', @DescrReduce, mkNoArgs);
  ReadyType(T);
  T := tyClassMethodDescr;
  T.S[sRepr] := @MethodDescrRepr;
  AddGet(T, '__objclass__', @DescrObjClass, nil, True);
  AddGet(T, '__name__', @DescrGetName, nil, True);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @NativeDoc);
  AddGet(T, '__text_signature__', @NativeSig);
  AddMethod(T, '__reduce__', @DescrReduce, mkNoArgs);
  ReadyType(T);
  T := tyWrapperDescr;
  T.S[sRepr] := @WrapperDescrRepr;
  AddGet(T, '__objclass__', @DescrObjClass, nil, True);
  AddGet(T, '__name__', @DescrGetName, nil, True);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @NativeDoc);
  AddGet(T, '__text_signature__', @NativeSig);
  AddMethod(T, '__reduce__', @DescrReduce, mkNoArgs);
  ReadyType(T);
  T := tyMethodWrapper;
  T.S[sRepr] := @MethodWrapperRepr;
  T.S[sHash] := @NativeHash;
  T.S[sRich] := @NativeRich;
  AddGet(T, '__self__', @NativeSelf, nil, True);
  AddGet(T, '__objclass__', @DescrObjClass);
  AddGet(T, '__name__', @DescrGetName);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @NativeDoc);
  AddGet(T, '__text_signature__', @NativeSig);
  AddMethod(T, '__reduce__', @NativeReduce, mkNoArgs);
  ReadyType(T);
  T := tyGetSet;
  T.S[sRepr] := @GetSetRepr;
  AddGet(T, '__objclass__', @DescrObjClass, nil, True);
  AddGet(T, '__name__', @DescrGetName, nil, True);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @GetSetDoc);
  ReadyType(T);
  T := tyMember;
  T.S[sRepr] := @MemberRepr;
  AddGet(T, '__objclass__', @DescrObjClass, nil, True);
  AddGet(T, '__name__', @DescrGetName, nil, True);
  AddGet(T, '__qualname__', @DescrQual);
  AddGet(T, '__doc__', @GetSetDoc);
  AddMethod(T, '__reduce__', @DescrReduce, mkNoArgs);
  ReadyType(T);
  T := tyCell;
  T.S[sRepr] := @CellRepr;
  T.S[sRich] := @CellRich;
  T.S[sNew] := @CellNew;
  AddGet(T, 'cell_contents', @CellGet, @CellSet);
  ReadyType(T);
  { staticmethod and classmethod }
  T := tyStaticMethod;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @StaticInit;
  T.S[sGet] := @StaticGet;
  T.S[sCall] := @StaticCall;
  T.S[sRepr] := @StaticRepr;
  AddGet(T, '__func__', @BoxGet0, nil, True);
  AddGet(T, '__wrapped__', @BoxGet0, nil, True);
  AddGet(T, '__isabstractmethod__', @BoxAbstract);
  AddGet(T, '__dict__', @DictGet, @DictSet);
  ReadyType(T);
  tyClassMethod := NewStatic('classmethod', nil, TVmClassMethod,
    [tfBase, tfDict]);
  tyClassMethod.BasicSize := 32;
  T := tyClassMethod;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @ClassInit;
  T.S[sGet] := @ClassGet;
  T.S[sRepr] := @ClassRepr;
  AddGet(T, '__func__', @BoxGet0, nil, True);
  AddGet(T, '__wrapped__', @BoxGet0, nil, True);
  AddGet(T, '__isabstractmethod__', @BoxAbstract);
  AddGet(T, '__dict__', @DictGet, @DictSet);
  ReadyType(T);
  MakeStaticMethod := @MakeStatic;
  MakeClassMethod := @MakeClassM;
  tyProperty := NewStatic('property', nil, TVmProperty, [tfBase]);
  tyProperty.BasicSize := 64;
  T := tyProperty;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @PropInit;
  T.S[sGet] := @PropGet;
  T.S[sSet] := @PropSet;
  AddMethod(T, 'getter', @PropGetter, mkOne);
  AddMethod(T, 'setter', @PropSetter, mkOne);
  AddMethod(T, 'deleter', @PropDeleter, mkOne);
  AddMethod(T, '__set_name__', @PropSetName, mkAny);
  AddGet(T, 'fget', @BoxGet0, nil, True);
  AddGet(T, 'fset', @BoxGet1, nil, True);
  AddGet(T, 'fdel', @BoxGet2, nil, True);
  AddGet(T, '__doc__', @BoxGet3, @PropSetDoc, True);
  AddGet(T, '__isabstractmethod__', @PropAbstract);
  ReadyType(T);
  tyMethod := NewStatic('method', nil, TVmMethod, [tfWeak]);
  tyMethod.BasicSize := 48;
  T := tyMethod;
  T.S[sNew] := @MethodNew;
  T.S[sCall] := @MethodCall;
  T.S[sRepr] := @MethodRepr;
  T.S[sGetAttr] := @MethodGetAttr;
  T.S[sRich] := @MethodRich;
  T.S[sHash] := @MethodHash;
  T.S[sGet] := @MethodGet;
  AddGet(T, '__func__', @BoxGet0, nil, True);
  AddGet(T, '__self__', @BoxGet1, nil, True);
  AddGet(T, '__doc__', @MethodDoc);
  AddMethod(T, '__reduce__', @MethodReduce, mkNoArgs);
  ReadyType(T);
  tySuper := NewStatic('super', nil, TVmSuper, [tfBase]);
  tySuper.BasicSize := 40;
  tySuper.Flags := tySuper.Flags - [tfGC];
  T := tySuper;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @SuperInit;
  T.S[sGetAttr] := @SuperGetAttr;
  T.S[sRepr] := @SuperRepr;
  T.S[sGet] := @SuperGet;
  AddGet(T, '__thisclass__', @BoxGet0, nil, True);
  AddGet(T, '__self__', @BoxGet1, nil, True);
  AddGet(T, '__self_class__', @BoxGet2, nil, True);
  ReadyType(T);
  tyMappingProxy := NewStatic('mappingproxy', nil, TVmProxy, [tfMapping]);
  tyMappingProxy.BasicSize := 24;
  T := tyMappingProxy;
  T.S[sNew] := @ProxyNew;
  T.S[mpLen] := @ProxyLen;
  T.S[mpSub] := @ProxySub;
  T.S[sqContains] := @ProxyContains;
  T.S[sIter] := @ProxyIter;
  T.S[sRepr] := @ProxyRepr;
  T.S[sStr] := @ProxyStr;
  T.S[sHash] := @ProxyHash;
  T.S[sRich] := @ProxyRich;
  T.S[nbOr] := @ProxyOr;
  T.S[niOr] := @ProxyIOr;
  AddMethod(T, 'get', @ProxyGet, mkPos, 1, 2);
  AddMethod(T, 'keys', @ProxyKeys, mkNoArgs);
  AddMethod(T, 'values', @ProxyValues, mkNoArgs);
  AddMethod(T, 'items', @ProxyItems, mkNoArgs);
  AddMethod(T, 'copy', @ProxyCopy, mkNoArgs);
  AddClassMethod(T, '__class_getitem__', @GetClassItem, mkOne);
  AddMethod(T, '__reversed__', @ProxyReversed, mkNoArgs);
  ReadyType(T);
  tyModule := NewStatic('module', nil, TVmModule, [tfBase, tfDict, tfWeak]);
  tyModule.BasicSize := 56;
  T := tyModule;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @ModuleInit;
  T.S[sRepr] := @ModuleRepr;
  T.S[sGetAttr] := @ModuleGetAttr;
  AddMethod(T, '__dir__', @ModuleDir, mkNoArgs);
  AddGet(T, '__dict__', @DictReadOnly, nil, True);
  AddGet(T, '__annotations__', @ModuleGetAnn, @ModuleSetAnn);
  ReadyType(T);
  tySimpleNamespace := NewStatic('types.SimpleNamespace', nil, TVmNamespace,
    [tfBase, tfDict]);
  tySimpleNamespace.BasicSize := 24;
  T := tySimpleNamespace;
  T.S[sNew] := @GenericNew;
  T.S[sInit] := @NsInit;
  T.S[sRepr] := @NsRepr;
  T.S[sRich] := @NsRich;
  AddGet(T, '__dict__', @DictReadOnly, nil, True);
  AddMethod(T, '__reduce__', @NsReduce, mkNoArgs);
  ReadyType(T);
  tyAlias := NewStatic('types.GenericAlias', nil, TVmAlias,
    [tfBase, tfWeak]);
  tyAlias.BasicSize := 64;
  T := tyAlias;
  T.S[sNew] := @AliasNew;
  T.S[sRepr] := @AliasRepr;
  T.S[sHash] := @AliasHash;
  T.S[sCall] := @AliasCall;
  T.S[sGetAttr] := @AliasGetAttr;
  T.S[sRich] := @AliasRich;
  T.S[sIter] := @AliasIter;
  T.S[mpSub] := @AliasSub;
  T.S[nbOr] := @UnionOr;
  AddMethod(T, '__mro_entries__', @AliasMroEntries, mkOne);
  AddMethod(T, '__instancecheck__', @AliasInstCheck, mkOne);
  AddMethod(T, '__subclasscheck__', @AliasSubCheck, mkOne);
  AddMethod(T, '__reduce__', @AliasReduce, mkNoArgs);
  AddMethod(T, '__dir__', @AliasDir, mkNoArgs);
  AddGet(T, '__origin__', @BoxGet0, nil, True);
  AddGet(T, '__args__', @BoxGet1, nil, True);
  AddGet(T, '__unpacked__', @AliasUnpacked, nil, True);
  AddGet(T, '__parameters__', @AliasParams);
  AddGet(T, '__typing_unpacked_tuple_args__', @AliasUnpackedArgs);
  ReadyType(T);
  tyAliasIter := NewStatic('generic_alias_iterator', nil, TVmBox, []);
  tyAliasIter.BasicSize := 24;
  T := tyAliasIter;
  T.S[sIter] := @MakeSelfIter;
  T.S[sNext] := @AliasIterNext;
  AddMethod(T, '__reduce__', @AliasIterReduce, mkNoArgs);
  ReadyType(T);
  tyUnion := NewStatic('types.UnionType', nil, TVmUnion, []);
  tyUnion.BasicSize := 32;
  T := tyUnion;
  T.S[sRepr] := @UnionRepr;
  T.S[sHash] := @UnionHash;
  T.S[sRich] := @UnionRich;
  T.S[mpSub] := @UnionSub;
  T.S[nbOr] := @UnionOr;
  AddGet(T, '__args__', @BoxGet0, nil, True);
  AddGet(T, '__parameters__', @UnionParams);
  AddMethod(T, '__instancecheck__', @UnionInstCheck, mkOne);
  AddMethod(T, '__subclasscheck__', @UnionSubCheck, mkOne);
  ReadyType(T);
  { weak references }
  T := tyWeakRef;
  T.S[sNew] := @WeakNew;
  T.S[sInit] := @WeakInit;
  T.S[sCall] := @WeakCall;
  T.S[sRepr] := @WeakRepr;
  T.S[sHash] := @WeakHash;
  T.S[sRich] := @WeakRich;
  AddGet(T, '__callback__', @WeakCallback, nil, True);
  AddClassMethod(T, '__class_getitem__', @GetClassItem, mkOne);
  ReadyType(T);
  tyWeakProxy := NewStatic('weakref.ProxyType', nil, TVmWeak, []);
  tyWeakProxy.BasicSize := 64;
  SetProxySlots(tyWeakProxy);
  ReadyType(tyWeakProxy);
  tyWeakCallableProxy := NewStatic('weakref.CallableProxyType', nil, TVmWeak,
    []);
  tyWeakCallableProxy.BasicSize := 64;
  SetProxySlots(tyWeakCallableProxy);
  tyWeakCallableProxy.S[sCall] := @PxCall;
  ReadyType(tyWeakCallableProxy);
end;

end.
