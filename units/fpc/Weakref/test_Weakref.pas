program test_Weakref;

{ Tests for Weakref, against what real CPython 3.12 answered to the same
  steps (src/weakref_goldens.py), and of what only the port has: destructors
  of any class, threads, and the order of BeforeDestruction. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, StringX, ServerKit, TestKit,
  Threading, Weakref;

type
  {$M+}
  TNode = class
  private
    FName: string;
    function GetSize: Integer;
  public
    constructor Create(const AName: string); virtual;
    function ToString: string; override;
    property Plain: string read FName;
  published
    function Hello: string;
    function Bye: string;
    property Name: string read FName write FName;
    property Size: Integer read GetSize;
  end;
  {$M-}
  TNodeClass = class of TNode;

  { equal when the names have the same first letter }
  TValue = class(TNode)
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: PtrInt; override;
  end;

  { BeforeDestruction is Python's __del__ }
  TDying = class(TNode)
  public
    procedure BeforeDestruction; override;
  end;

  { a subclass of ref }
  TLabelled = class(TWeakReference)
  public
    LabelText: string;
  end;

  TNodeText = function: string of object;

  { a callback: What is a label, or boom, or kill:object, or
    drop:reference, or new:object }
  TCallback = class
  public
    What: string;
    procedure Called(const Ref: IWeakRef);
    procedure Finalized(Data: Pointer);
  end;

  TKeyDict = specialize TWeakKeyDictionary<string>;
  TValueDict = specialize TWeakValueDictionary<string>;
  TObjectDict = specialize TWeakKeyDictionary<TValue>;
  TNodeProxy = specialize TWeakProxyOf<TNode>;
  TNumberDict = specialize TWeakValueDictionary<Integer>;

{$I weakref_goldens.inc}

var
  Objs, Boxes, Callbacks: TStringList;
  Refs, Fins: TStringList;           { the interfaces in TInterfaceBox }

type
  TInterfaceBox = class
  public
    Ref: IWeakRef;
    Fin: IFinalizer;
  end;

constructor TNode.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TNode.Hello: string;
begin
  Result := 'hello ' + FName;
end;

function TNode.Bye: string;
begin
  Result := 'bye ' + FName;
end;

function TNode.GetSize: Integer;
begin
  Result := Length(FName);
end;

function TNode.ToString: string;
begin
  Result := 'node ' + FName;
end;

function TValue.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TValue) and (TValue(Obj).FName[1] = FName[1]);
end;

function TValue.GetHashCode: PtrInt;
begin
  Result := Ord(FName[1]);
end;

{ ---- names ---- }

procedure Drop(List: TStringList; const Name: string);
var
  I: Integer;
  Obj: TObject;
begin
  I := List.IndexOf(Name);
  if I < 0 then
    Exit;
  Obj := List.Objects[I];
  List.Delete(I);
  Obj.Free;
end;

procedure Put(List: TStringList; const Name: string; Obj: TObject);
begin
  Drop(List, Name);
  List.AddObject(Name, Obj);
end;

function Find(List: TStringList; const Name: string): TObject;
var
  I: Integer;
begin
  I := List.IndexOf(Name);
  if I < 0 then
    Exit(nil);
  Result := List.Objects[I];
end;

function RefOf(const Name: string): IWeakRef;
begin
  if Find(Refs, Name) = nil then
    Exit(nil);
  Result := (Find(Refs, Name) as TInterfaceBox).Ref;
end;

procedure PutRef(const Name: string; const Ref: IWeakRef);
var
  Box: TInterfaceBox;
begin
  Box := TInterfaceBox.Create;
  Box.Ref := Ref;
  Put(Refs, Name, Box);
end;

function NameOf(Obj: TObject): string;
begin
  if Obj = nil then
    Exit('None');
  Result := (Obj as TNode).FName;
end;

function NamesOf(const Items: TWeakObjectArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
    Result := Result + ' ' + NameOf(Items[I]);
  Delete(Result, 1, 1);
end;

function NamesOf(const Items: TWeakRefArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
    Result := Result + ' ' + NameOf(Items[I].Call);
  Delete(Result, 1, 1);
end;

function Joined(const Items: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
    Result := Result + ' ' + Items[I];
  Delete(Result, 1, 1);
end;

function SortedNames(const Items: TWeakObjectArray): string;
var
  List: TStringList;
  I: Integer;
begin
  List := TStringList.Create;
  for I := 0 to High(Items) do
    List.Add(NameOf(Items[I]));
  List.Sort;
  Result := Joined(List.ToStringArray);
  List.Free;
end;

{ the names of Set_, which is freed }
function ShowAndFree(Set_: TWeakSet): string;
begin
  Result := SortedNames(Set_.ToArray);
  Set_.Free;
end;

{ without addresses }
function Normal(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
    if Copy(S, I, 2) = '0x' then
    begin
      Inc(I, 2);
      while (I <= Length(S)) and (S[I] in ['0'..'9', 'a'..'f']) do
        Inc(I);
      Result := Result + '<address>';
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
end;

{ ---- callbacks ---- }

procedure TDying.BeforeDestruction;
begin
  KitPrint('__del__ ' + FName + ' ' + KitBool((RefOf('r' + FName) <> nil) and
    (RefOf('r' + FName).Call <> nil)));
  inherited BeforeDestruction;
end;

function NewCallback(const What: string): TCallback;
begin
  Result := TCallback.Create;
  Result.What := What;
  Callbacks.AddObject('', Result);
end;

procedure Act(const What: string);
var
  P: Integer;
  Arg: string;
  Late: TCallback;
begin
  P := Pos(':', What + ':');
  Arg := Copy(What, P + 1, MaxInt);
  case Copy(What, 1, P - 1) of
    'boom': raise EPyValueError.Create('boom');
    'kill': Drop(Objs, Arg);
    'drop': Drop(Refs, Arg);
    'new':
    begin
      Late := NewCallback('late');
      Finalizer(Find(Objs, Arg), @Late.Finalized, Late);
    end;
  end;
end;

procedure TCallback.Called(const Ref: IWeakRef);
begin
  if Ref.IsProxy then
    KitPrint(What + ' proxy')
  else
    KitPrint(What + ' ' + KitBool(Ref.Call = nil));
  Act(What);
end;

procedure TCallback.Finalized(Data: Pointer);
begin
  KitPrint('finalize ' + TCallback(Data).What);
  Act(What);
end;

procedure PrintUnraisable(E: Exception);
begin
  KitPrint('unraisable ' + (E as EPyError).PyName + ': ' + E.Message);
end;

{ ---- references ---- }

{ the references to Obj by name, in their order }
function RefsText(Obj: TObject): string;
var
  All: TWeakRefArray;
  Names: TStringList;
  I, J: Integer;
begin
  Result := '';
  All := GetWeakRefs(Obj);
  for I := 0 to High(All) do
  begin
    Names := TStringList.Create;
    for J := 0 to Refs.Count - 1 do
      if RefOf(Refs[J]) = All[I] then
        Names.Add(Refs[J]);
    Names.Sort;
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Joined(Names.ToStringArray);
    Names.Free;
  end;
end;

procedure MakeRef(const A: TStringArray);
var
  Obj: TObject;
begin
  Obj := Find(Objs, A[1]);
  if KitArg(A, 2) = '' then
    PutRef(A[0], WeakRefTo(Obj))
  else
    PutRef(A[0], WeakRefTo(Obj, @NewCallback(A[2]).Called));
end;

procedure MakeProxy(const A: TStringArray);
var
  Obj: TObject;
begin
  Obj := Find(Objs, A[1]);
  if KitArg(A, 2) = '' then
    PutRef(A[0], WeakProxyTo(Obj))
  else
    PutRef(A[0], WeakProxyTo(Obj, @NewCallback(A[2]).Called));
end;

procedure MakeLabelled(const A: TStringArray);
var
  Obj: TObject;
  Ref: IWeakRef;
begin
  Obj := Find(Objs, A[1]);
  if KitArg(A, 3) = '' then
    Ref := Weakref.NewWeakRef(TLabelled, Obj)
  else
    Ref := Weakref.NewWeakRef(TLabelled, Obj, @NewCallback(A[3]).Called);
  (Ref as TLabelled).LabelText := A[2];
  PutRef(A[0], Ref);
end;

{ an attribute of the referent, through its proxy }
function MemberText(const A: TStringArray): string;
var
  P: IWeakProxy;
  M: TMethod;
begin
  P := RefOf(A[0]) as IWeakProxy;
  if (A[1] = 'hello') or (A[1] = 'bye') then
  begin
    M := P.MethodNamed(A[1]);
    Exit(TNodeText(M)());
  end;
  if KitArg(A, 2) <> '' then
    P[A[1]] := A[2];
  Result := P[A[1]];
end;

procedure MakeMethod(const A: TStringArray);
var
  Obj: TNode;
  Text: TNodeText;
begin
  Obj := Find(Objs, A[1]) as TNode;
  if A[2] = 'hello' then
    Text := @Obj.Hello
  else
    Text := @Obj.Bye;
  if KitArg(A, 3) = '' then
    PutRef(A[0], WeakMethodTo(TMethod(Text)))
  else
    PutRef(A[0], WeakMethodTo(TMethod(Text), @NewCallback(A[3]).Called));
end;

{ str(): a reference has its repr }
function RefText(const Ref: IWeakRef): string;
begin
  if Ref.IsProxy then
    Result := (Ref as IWeakProxy).Text
  else
    Result := Ref.Repr;
end;

function CallMethod(const Ref: IWeakRef): string;
var
  M: TMethod;
begin
  M := (Ref as IWeakMethod).Method;
  if M.Code = nil then
    Exit('None');
  Result := TNodeText(M)();
end;

{ ---- containers ---- }

{ a copy that does not share the text }
function CopyText(const S: string): string;
begin
  Result := S;
  UniqueString(Result);
end;

function KeyPairs(const A: TStringArray): TKeyDict.TPairs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, (Length(A) - 2) div 2);
  for I := 0 to High(Result) do
  begin
    Result[I].Key := Find(Objs, A[I * 2 + 2]);
    Result[I].Value := A[I * 2 + 3];
  end;
end;

function ValuePairs(const A: TStringArray): TValueDict.TPairs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, (Length(A) - 2) div 2);
  for I := 0 to High(Result) do
  begin
    Result[I].Key := A[I * 2 + 2];
    Result[I].Value := Find(Objs, A[I * 2 + 3]);
  end;
end;

function KeyText(const A: TStringArray): string;
var
  D: TKeyDict;
  O: TObject;
  V: string;
begin
  Result := 'None';
  D := Find(Boxes, A[0]) as TKeyDict;
  O := Find(Objs, KitArg(A, 2));
  case A[1] of
    'put': D[O] := A[3];
    'at': Result := D[O];
    'get': Result := D.Get(O, 'default');
    'in': Result := KitBool(D.Contains(O));
    'del': D.Delete(O);
    'pop': Result := D.Pop(O);
    'popd': Result := D.Pop(O, 'default');
    'popitem':
    begin
      O := D.PopItem(V);
      Result := NameOf(O) + ' ' + V;
    end;
    'setdefault': Result := D.SetDefault(O, A[3]);
    'update': D.Update(Find(Boxes, A[2]) as TKeyDict);
    'clear': D.Clear;
    'keys': Result := NamesOf(D.Keys);
    'values': Result := Joined(D.Values);
    'items':
    begin
      Result := '';
      for O in D do
        Result := Result + ' ' + NameOf(O) + '=' + D[O];
      Delete(Result, 1, 1);
    end;
    'keyrefs': Result := NamesOf(D.KeyRefs);
    'copy': Put(Boxes, A[2], D.Copy);
    'or': Put(Boxes, A[2], D.Merged(Find(Boxes, A[3]) as TKeyDict));
    'pairs': D.Update(KeyPairs(A));
    'eq': Result := KitBool(D.SameAs(Find(Boxes, A[2]) as TKeyDict));
    'deepcopy': Put(Boxes, A[2], D.DeepCopy(@CopyText));
    'repr': Result := D.Repr;
  else
    Result := 'unknown verb';
  end;
end;

function ValueText(const A: TStringArray): string;
var
  Pair: TValueDict.TPair;
  D: TValueDict;
  O: TObject;
  K: string;
begin
  Result := 'None';
  D := Find(Boxes, A[0]) as TValueDict;
  K := KitArg(A, 2);
  O := Find(Objs, KitArg(A, 3));
  case A[1] of
    'put': D[K] := O;
    'at': Result := NameOf(D[K]);
    'get': Result := NameOf(D.Get(K));
    'getd': Result := NameOf(D.Get(K, O));
    'in': Result := KitBool(D.Contains(K));
    'del': D.Delete(K);
    'pop': Result := NameOf(D.Pop(K));
    'popd': Result := NameOf(D.Pop(K, O));
    'popitem':
    begin
      O := D.PopItem(K);
      Result := K + ' ' + NameOf(O);
    end;
    'setdefault': Result := NameOf(D.SetDefault(K, O));
    'update': D.Update(Find(Boxes, K) as TValueDict);
    'clear': D.Clear;
    'keys': Result := Joined(D.Keys);
    'values': Result := NamesOf(D.Values);
    'valuerefs': Result := NamesOf(D.ValueRefs);
    'copy': Put(Boxes, K, D.Copy);
    'or': Put(Boxes, K, D.Merged(Find(Boxes, A[3]) as TValueDict));
    'pairs': D.Update(ValuePairs(A));
    'items':
    begin
      Result := '';
      for Pair in D.Pairs do
        Result := Result + ' ' + Pair.Key + '=' + NameOf(Pair.Value);
      Delete(Result, 1, 1);
    end;
    'eq': Result := KitBool(D.SameAs(Find(Boxes, K) as TValueDict));
    'deepcopy': Put(Boxes, K, D.DeepCopy(@CopyText));
    'repr': Result := D.Repr;
  else
    Result := 'unknown verb';
  end;
end;

function SetText(const A: TStringArray): string;
var
  S: TWeakSet;
  O: TObject;
  Other: array of TObject;
  I: Integer;
begin
  Result := 'None';
  S := Find(Boxes, A[0]) as TWeakSet;
  O := Find(Objs, KitArg(A, 2));
  Other := nil;
  SetLength(Other, Length(A) - 2);
  for I := 0 to High(Other) do
    Other[I] := Find(Objs, A[I + 2]);
  case A[1] of
    'add': S.Add(O);
    'in': Result := KitBool(S.Contains(O));
    'remove': S.Remove(O);
    'discard': S.Discard(O);
    'pop': Result := NameOf(S.Pop);
    'clear': S.Clear;
    'show': Result := SortedNames(S.ToArray);
    'copy': Put(Boxes, A[2], S.Copy);
    'eq': Result := KitBool(S.SameAs(Find(Boxes, A[2]) as TWeakSet));
    'lt': Result := KitBool(S.IsProperSubset(Other));
    'gt': Result := KitBool(S.IsProperSuperset(Other));
    'repr': Result := S.Repr;
    'update': S.Update(Other);
    'difference_update': S.DifferenceUpdate(Other);
    'intersection_update': S.IntersectionUpdate(Other);
    'symmetric_difference_update': S.SymmetricDifferenceUpdate(Other);
    'union': Result := ShowAndFree(S.Union(Other));
    'difference': Result := ShowAndFree(S.Difference(Other));
    'intersection': Result := ShowAndFree(S.Intersection(Other));
    'symmetric_difference':
      Result := ShowAndFree(S.SymmetricDifference(Other));
    'issubset': Result := KitBool(S.IsSubset(Other));
    'issuperset': Result := KitBool(S.IsSuperset(Other));
    'isdisjoint': Result := KitBool(S.IsDisjoint(Other));
  else
    Result := 'unknown verb';
  end;
end;

function MakeSet(const A: TStringArray): TWeakSet;
var
  I: Integer;
begin
  Result := TWeakSet.Create;
  for I := 1 to High(A) do
    Result.Add(Find(Objs, A[I]));
end;

function LoopText(const A: TStringArray): string;
var
  Box, X: TObject;
  K: string;
  Step: Integer;

  procedure Next(const Name: string);
  begin
    Result := Result + ' ' + Name;
    Inc(Step);
    if KitArg(A, Step) <> '' then
      Drop(Objs, A[Step]);
  end;

begin
  Result := '';
  Step := 0;
  Box := Find(Boxes, A[0]);
  if Box is TKeyDict then
    for X in TKeyDict(Box) do
      Next(NameOf(X))
  else if Box is TWeakSet then
    for X in TWeakSet(Box) do
      Next(NameOf(X))
  else
    for K in Box as TValueDict do
      Next(K);
  Delete(Result, 1, 1);
end;

function LenText(Box: TObject): string;
begin
  if Box is TKeyDict then
    Result := IntToStr(TKeyDict(Box).Count)
  else if Box is TWeakSet then
    Result := IntToStr(TWeakSet(Box).Count)
  else
    Result := IntToStr((Box as TValueDict).Count);
end;

{ ---- finalizers ---- }

procedure MakeFinalizer(const A: TStringArray);
var
  C: TCallback;
  Box: TInterfaceBox;
begin
  C := NewCallback(A[2]);
  Box := TInterfaceBox.Create;
  try
    Box.Fin := Finalizer(Find(Objs, A[1]), @C.Finalized, C);
  except
    Box.Free;
    raise;
  end;
  Put(Fins, A[0], Box);
end;

function FinalizerText(const A: TStringArray): string;
var
  F: IFinalizer;
  Info: TFinalizeInfo;
  Got: Boolean;
begin
  Result := 'None';
  F := (Find(Fins, A[0]) as TInterfaceBox).Fin;
  case A[1] of
    'call':
    begin
      Result := KitBool(F.Alive);
      F.Call;
      Check(not F.Call, 'a finalizer is called once');
    end;
    'alive': Result := KitBool(F.Alive);
    'peek', 'detach':
    begin
      if A[1] = 'peek' then
        Got := F.Peek(Info)
      else
        Got := F.Detach(Info);
      if Got then
        Result := NameOf(Info.Obj) + ' ' + TCallback(Info.Data).What;
    end;
    'atexit':
    begin
      if KitArg(A, 2) <> '' then
        F.AtExit := A[2] = '1';
      Result := KitBool(F.AtExit);
    end;
    'repr': Result := F.Repr;
    'drop': Drop(Fins, A[0]);
  else
    Result := 'unknown verb';
  end;
end;

procedure CloseAll;
var
  List: TStringList;
begin
  for List in [Fins, Refs, Boxes, Objs, Callbacks] do
    while List.Count > 0 do
      Drop(List, List[0]);
end;

function Perform(const Verb: string; const A: TStringArray): string;
const
  KINDS: array[0..2] of TNodeClass = (TNode, TValue, TDying);
var
  Name: string;
  Kind: TNodeClass;
begin
  Result := 'None';
  Name := KitArg(A, 0);
  Kind := KINDS[0];
  case Verb of
    'new':
    begin
      if KitArg(A, 1) = 'value' then
        Kind := KINDS[1]
      else if KitArg(A, 1) = 'dying' then
        Kind := KINDS[2];
      Put(Objs, Name, Kind.Create(Name));
    end;
    'del': Drop(Objs, Name);
    'ref': MakeRef(A);
    'proxy': MakeProxy(A);
    'labelled': MakeLabelled(A);
    'label': Result := (RefOf(Name) as TLabelled).LabelText;
    'text': Result := RefText(RefOf(Name));
    'eqobj': Result := KitBool((RefOf(Name) as IWeakProxy).EqualToObject(
      Find(Objs, A[1])));
    'member': Result := MemberText(A);
    'method': MakeMethod(A);
    'drop': Drop(Refs, Name);
    'call': Result := NameOf(RefOf(Name).Call);
    'mcall': Result := CallMethod(RefOf(Name));
    'target': Result := NameOf((RefOf(Name) as IWeakProxy).Target);
    'repr': Result := RefOf(Name).Repr;
    'same': Result := KitBool(RefOf(Name) = RefOf(A[1]));
    'eq': Result := KitBool(RefOf(Name).EqualTo(RefOf(A[1])));
    'hash': RefOf(Name).HashCode;
    'samehash':
      Result := KitBool(RefOf(Name).HashCode = RefOf(A[1]).HashCode);
    'count': Result := IntToStr(GetWeakRefCount(Find(Objs, Name)));
    'refs': Result := RefsText(Find(Objs, Name));
    'hascallback': Result := KitBool(RefOf(Name).HasCallback);
    'keydict':
      if KitArg(A, 1) = '' then
        Put(Boxes, Name, TKeyDict.Create)
      else
        Put(Boxes, Name, TKeyDict.Create(Find(Boxes, A[1]) as TKeyDict));
    'valuedict':
      if KitArg(A, 1) = '' then
        Put(Boxes, Name, TValueDict.Create)
      else
        Put(Boxes, Name,
          TValueDict.Create(Find(Boxes, A[1]) as TValueDict));
    'set': Put(Boxes, Name, MakeSet(A));
    'dropbox': Drop(Boxes, Name);
    'len': Result := LenText(Find(Boxes, Name));
    'k': Result := KeyText(A);
    'v': Result := ValueText(A);
    's': Result := SetText(A);
    'loop': Result := LoopText(A);
    'finalize': MakeFinalizer(A);
    'f': Result := FinalizerText(A);
    'exit': FinalizeAtExit;
    '': CloseAll;
  else
    Result := 'unknown verb';
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
begin
  try
    Result := Normal(Perform(Verb, A));
  except
    on E: Exception do
    begin
      E.Message := Normal(E.Message);
      raise;
    end;
  end;
end;

{ ---- what only the port has ---- }

type
  TQuiet = class
  public
    { calls neither the inherited method nor anything else }
    procedure BeforeDestruction; override;
  end;

  TFailing = class
  public
    constructor Create;
  end;

  TWorker = class
  public
    Dict: TKeyDict;
    procedure Work;
  end;

var
  Deaths: Integer;

procedure TQuiet.BeforeDestruction;
begin
end;

constructor TFailing.Create;
begin
  inherited Create;
  WeakRefTo(Self);
  PutRef('failing', WeakRefTo(Self));
  raise EPyValueError.Create('no');
end;

procedure CountDeath(const Ref: IWeakRef);
begin
  if Ref.Call = nil then
    InterlockedIncrement(Deaths);
end;

procedure TestClasses;
var
  Obj: TObject;
  Mine: IUnknown;
  List: TStringList;
  Ref, Other: IWeakRef;
  Numbers: TNumberDict;
  I: Integer;
begin
  Obj := TQuiet.Create;
  Ref := WeakRefTo(Obj, @CountDeath);
  Obj.Free;
  Check(Ref.Call = nil, 'an object that does not call inherited');
  CheckInt(Deaths, 1, 'its callback');

  Obj := TInterfacedObject.Create;
  Mine := Obj as TInterfacedObject;
  Ref := WeakRefTo(Obj);
  Check(Ref.Call = Obj, 'an interfaced object');
  Mine := nil;
  Check(Ref.Call = nil, 'an interfaced object, released');

  List := TStringList.Create;
  Ref := WeakRefTo(List);
  Other := WeakRefTo(TObject(List));
  Check(Ref = Other, 'one reference for an object');
  FreeAndNil(List);
  Check(Ref.Call = nil, 'an object of the RTL');

  { another object of the class, which nobody has a reference to }
  List := TStringList.Create;
  List.Free;
  Check(Other.Call = nil, 'an object without references');

  try
    TFailing.Create;
    Check(False, 'a constructor that fails');
  except
    on EPyValueError do
      Check(True, 'a constructor that fails');
  end;

  Numbers := TNumberDict.Create;
  Obj := TObject.Create;
  for I := 1 to 100 do
    Numbers[I * 7] := Obj;
  CheckInt(Numbers.Count, 100, 'numbers as keys');
  Check(Numbers[70] = Obj, 'a number as key');
  for I := 1 to 50 do
    Numbers.Delete(I * 7);
  Check(Numbers.Contains(357) and not Numbers.Contains(350), 'numbers left');
  Obj.Free;
  CheckInt(Numbers.Count, 0, 'numbers without values');
  try
    Numbers[7];
    Check(False, 'KeyError of a number');
  except
    on E: EPyKeyError do
      CheckStr(E.Message, '7', 'KeyError of a number');
  end;
  Numbers.Free;
end;

type
  TDoubler = class
  public
    Count: Integer;
    function CopyValue(const Value: TValue): TValue;
    function CopyKey(const Key: string): string;
  end;

function TDoubler.CopyValue(const Value: TValue): TValue;
begin
  Inc(Count);
  if Count > 2 then
    raise EPyValueError.Create('no copy');
  Result := TValue.Create(Value.Name);
end;

function TDoubler.CopyKey(const Key: string): string;
begin
  Inc(Count);
  Result := Key + Key;
end;

{ what the steps cannot say }
procedure TestMembers;
var
  Node: TNode;
  Old, Copied: TValue;
  P: TNodeProxy;
  D, E: TObjectDict;
  V, W: TValueDict;
  Doubler: TDoubler;
  Ref: IWeakRef;
  Text: string;
begin
  Node := TNode.Create('n');
  P := TNodeProxy.Create(Node);
  TestKit.CheckStr(P.Obj.Hello, 'hello n', 'a proxy of a known class');
  P.Obj.Name := 'm';
  TestKit.CheckStr(Node.Name, 'm', 'a field through the proxy');
  TestKit.Check(P.Proxy.Target = Node, 'the proxy inside');
  Ref := Weakref.WeakRefTo(Node, @CountDeath);
  TestKit.Check((Ref as TWeakReference).CallbackProc = @CountDeath,
    '__callback__');
  try
    Text := P.Proxy['Plain'];
    TestKit.Check(False, 'a property that is not published');
  except
    on E: EPyAttributeError do
      TestKit.CheckStr(E.Message, '''TNode'' object has no attribute ''Plain''',
        'a property that is not published');
  end;

  { objects as values are equal by Equals, and are copied by a method }
  D := TObjectDict.Create;
  Old := TValue.Create('v');
  Doubler := TDoubler.Create;
  D[Node] := Old;
  E := D.DeepCopy(@Doubler.CopyValue);
  Copied := E[Node];
  TestKit.Check((Copied <> Old) and D.SameAs(E), 'deepcopy with objects');
  Copied.Name := 'w';
  TestKit.Check(not D.SameAs(E), 'another value');
  E[Node] := nil;
  TestKit.Check(not D.SameAs(E) and not E.SameAs(D), 'nil as a value');
  E.Free;
  Doubler.Count := 2;
  try
    D.DeepCopy(@Doubler.CopyValue);
    TestKit.Check(False, 'a copy that fails');
  except
    on EPyValueError do
      TestKit.Check(True, 'a copy that fails');
  end;
  D.Free;
  Copied.Free;
  Old.Free;

  V := TValueDict.Create;
  V['k'] := Node;
  W := V.DeepCopy(@Doubler.CopyKey);
  TestKit.Check(W['kk'] = Node, 'the keys are copied');
  TestKit.Check(not W.SameAs(nil), 'no other');
  W.Free;
  Node.Free;
  TestKit.CheckInt(V.Count, 0, 'the value has gone');
  V.Free;
  Doubler.Free;
  try
    P.Obj.Hello;
    TestKit.Check(False, 'a dead proxy');
  except
    on E: EPyReferenceError do
      TestKit.CheckStr(E.Message, 'weakly-referenced object no longer exists',
        'a dead proxy');
  end;
end;

{ adding and removing many times }
procedure TestGrowth;
var
  D: TKeyDict;
  Items: array[0..999] of TObject;
  I, Round: Integer;
begin
  D := TKeyDict.Create;
  for Round := 1 to 5 do
  begin
    for I := 0 to High(Items) do
    begin
      Items[I] := TObject.Create;
      D[Items[I]] := IntToStr(I);
    end;
    for I := 0 to High(Items) do
      if I mod 10 <> 0 then
        Items[I].Free;
    CheckInt(D.Count, 100, 'one in ten is left');
    CheckStr(D[Items[990]], '990', 'the value of one of them');
    for I := 0 to High(Items) do
      if I mod 10 = 0 then
        Items[I].Free;
    CheckInt(D.Count, 0, 'none is left');
  end;
  D.Free;
end;

procedure TWorker.Work;
var
  I: Integer;
  Obj: TNode;
  Ref: IWeakRef;
begin
  for I := 1 to 3000 do
  begin
    Obj := TNode.Create('x');
    Ref := WeakRefTo(Obj, @CountDeath);
    Dict[Obj] := 'x';
    Obj.Free;
  end;
end;

{ objects of one class that die in several threads }
procedure TestThreads;
var
  Workers: array[0..3] of TWorker;
  Threads: array[0..3] of TThrThread;
  I: Integer;
begin
  Deaths := 0;
  for I := 0 to High(Workers) do
  begin
    Workers[I] := TWorker.Create;
    Workers[I].Dict := TKeyDict.Create;
    Threads[I] := TThrThread.CreateTarget(@Workers[I].Work);
    Threads[I].Start;
  end;
  for I := 0 to High(Workers) do
  begin
    Threads[I].Join;
    Threads[I].Free;
    CheckInt(Workers[I].Dict.Count, 0, 'the dictionary of a thread');
    Workers[I].Dict.Free;
    Workers[I].Free;
  end;
  CheckInt(Deaths, 12000, 'callbacks in threads');
end;

function NewList: TStringList;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
end;

begin
  PassCount := 0;
  FailCount := 0;
  OnUnraisable := @PrintUnraisable;
  Objs := NewList;
  Boxes := NewList;
  Callbacks := NewList;
  Refs := NewList;
  Fins := NewList;
  TestClasses;
  TestMembers;
  TestGrowth;
  TestThreads;
  KitRun(STEPS, @Handle);
  CloseAll;
  Objs.Free;
  Boxes.Free;
  Callbacks.Free;
  Refs.Free;
  Fins.Free;
  Halt(TestFinish);
end.
