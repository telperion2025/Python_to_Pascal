unit Weakref;

{ Weakref - Pascal port of CPython 3.12's weakref: Objects/weakrefobject.c,
  Lib/weakref.py and Lib/_weakrefset.py.

    R := WeakRefTo(Node);              ref(node)
    if R.Call <> nil then ...          r() is not None
    Node.Free;                         now R.Call is nil

  An object of Python dies when its last reference goes. An object of Pascal
  dies when it is freed, or when the last interface to it goes, and that is
  what the references of this unit notice: any object can be the referent,
  and it needs to do nothing. For that, the first weak reference to an
  object of a class replaces the BeforeDestruction of that class in its
  method table by one that runs the original and then clears the weak
  references. The order is that of Python: first BeforeDestruction, as
  __del__, while the references are still good; then all of them are
  cleared; then the callbacks are called, the newest first; and then the
  destructor runs.

  - References are interfaces and are counted. A reference that nobody keeps
    is gone, and its callback is not called, as in Python. ref(x) is ref(x)
    holds for references without a callback.
  - Python calls objects equal with __eq__ and __hash__; here they are the
    virtual methods Equals and GetHashCode of TObject.
  - A proxy does not have the members of its referent: Target is the
    referent, or raises ReferenceError when it is dead.
  - A callback is a method or a plain procedure. An exception in it does not
    leave it; OnUnraisable gets it, or else its name and message go to the
    standard error stream.
  - The key and the value dictionary are generic in what they do not refer to
    weakly. They keep the order of insertion, and so does WeakSet, whose
    order is not defined in Python. Entries may die while a "for ... in"
    loop goes over them. deepcopy is not there.
  - What a finalizer calls has one argument, Data. FinalizeAtExit does what
    Python does at exit; it runs when this unit is finalized.
  - Threads: the references themselves can be used from any thread, but
    nothing keeps an object alive that Call has returned, except its owner.
  - A constructor that fails calls the destructor, and with it the callbacks.

  Exceptions: TypeError, KeyError and ReferenceError with Python's texts. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, TypInfo, Generics.Defaults, PyErrors;

type
  EPyReferenceError = class(EPyError)
  public
    function PyName: string; override;
  end;

  IWeakRef = interface;

  TWeakRefMethod = procedure(const Ref: IWeakRef) of object;
  TWeakRefProc = procedure(const Ref: IWeakRef);

  { ref, and what a proxy has in common with it }
  IWeakRef = interface
    ['{7A0E5C3D-1F65-4B7C-9D0B-3B0E3A6D9F11}']
    { the referent; nil for None }
    function Call: TObject;
    function HasCallback: Boolean;
    function IsProxy: Boolean;
    { hash(); TypeError when it was never asked for and the referent is
      dead }
    function HashCode: PtrInt;
    { ==: the referents are equal; of the dead only the same one }
    function EqualTo(const Other: IWeakRef): Boolean;
    function Repr: string;
    { for the container that it is in, as the key of Python's KeyedRef }
    function GetTag: PtrInt;
    procedure SetTag(Value: PtrInt);
    property Tag: PtrInt read GetTag write SetTag;
  end;

  { proxy }
  IWeakProxy = interface(IWeakRef)
    ['{7A0E5C3D-1F65-4B7C-9D0B-3B0E3A6D9F12}']
    { ReferenceError when it is dead }
    function Target: TObject;
  end;

  { WeakMethod: a reference to a method of an object, which on its own keeps
    a pointer to it only }
  IWeakMethod = interface(IWeakRef)
    ['{7A0E5C3D-1F65-4B7C-9D0B-3B0E3A6D9F13}']
    { with nil in Code and Data for None }
    function Method: TMethod;
  end;

  TWeakRefArray = array of IWeakRef;
  TWeakObjectArray = array of TObject;

  { what a finalizer calls }
  TFinalizeMethod = procedure(Data: Pointer) of object;
  TFinalizeProc = procedure(Data: Pointer);

  TFinalizeInfo = record
    Obj: TObject;
    Method: TFinalizeMethod;
    Proc: TFinalizeProc;
    Data: Pointer;
  end;

  { finalize: is kept until its object dies }
  IFinalizer = interface
    ['{7A0E5C3D-1F65-4B7C-9D0B-3B0E3A6D9F14}']
    { If alive then mark as dead and call the function; whether it was
      called }
    function Call: Boolean;
    { If alive then mark as dead and return what it has; otherwise False }
    function Detach(out Info: TFinalizeInfo): Boolean; overload;
    function Detach: Boolean; overload;
    { If alive then return what it has; otherwise False }
    function Peek(out Info: TFinalizeInfo): Boolean;
    { Whether finalizer is alive }
    function Alive: Boolean;
    { Whether finalizer should be called at exit }
    function GetAtExit: Boolean;
    procedure SetAtExit(Value: Boolean);
    function Repr: string;
    property AtExit: Boolean read GetAtExit write SetAtExit;
  end;

  TUnraisableHook = procedure(E: Exception);

  { a dictionary that keeps the order of insertion, for the containers below;
    entries can be removed while it is iterated over }
  generic TWeakTable<K, V> = class
  public
    type
      TEntry = record
        Hash: PtrInt;
        InUse: Boolean;
        Key: K;
        Value: V;
      end;
  private
    FEntries: array of TEntry;
    FIndex: array of Integer;
    FUsed, FCount, FIterating: Integer;
    procedure Rebuild;
    { the position in FIndex; that of a free place if Key is not there }
    function Place(Hash: PtrInt; const Key: K): Integer;
  protected
    function HashOf(const Key: K): PtrInt; virtual; abstract;
    function SameKey(const A, B: K): Boolean; virtual; abstract;
    function ReprOf(const Key: K): string; virtual; abstract;
  public
    { called when an entry has another number }
    procedure Moved(Entry: Integer); virtual;
    { the entry, -1 without one }
    function Find(const Key: K): Integer;
    { the entry of Key, which keeps the key that it has }
    function Store(const Key: K; const Value: V): Integer;
    procedure Drop(Entry: Integer);
    procedure Clear;
    { the first entry in use from Entry on, or -1 }
    function Next(Entry: Integer): Integer;
    function Last: Integer;
    function KeyOf(Entry: Integer): K;
    function ValueOf(Entry: Integer): V;
    procedure RaiseKeyError(const Key: K);
    procedure BeginLoop;
    procedure EndLoop;
    property Count: Integer read FCount;
  end;

  { a table with references as keys }
  generic TWeakKeyTable<V> = class(specialize TWeakTable<IWeakRef, V>)
  protected
    function HashOf(const Key: IWeakRef): PtrInt; override;
    function SameKey(const A, B: IWeakRef): Boolean; override;
    function ReprOf(const Key: IWeakRef): string; override;
  public
    { the callback of the keys }
    procedure Remove(const Ref: IWeakRef);
    { Key alive, from Entry on }
    function NextAlive(var Entry: Integer; out Obj: TObject): Boolean;
  end;

  { Mapping class that references keys weakly.

    Entries in the dictionary are discarded when there is no longer a strong
    reference to the key. This can be used to associate additional data with
    an object owned by other parts of an application without adding
    attributes to those objects. }
  generic TWeakKeyDictionary<V> = class
  public
    type
      TTable = specialize TWeakKeyTable<V>;
      TValues = array of V;
      TEnumerator = class
      private
        FTable: TTable;
        FEntry: Integer;
        FKey: TObject;
      public
        constructor Create(ATable: TTable);
        destructor Destroy; override;
        function MoveNext: Boolean;
        property Current: TObject read FKey;
      end;
  private
    FTable: TTable;
    function GetItem(Key: TObject): V;
    procedure SetItem(Key: TObject; const Value: V);
  public
    constructor Create;
    constructor Create(Other: TWeakKeyDictionary);
    destructor Destroy; override;
    function Count: Integer;
    function Contains(Key: TObject): Boolean;
    { d.get(key, default) }
    function Get(Key: TObject; const ADefault: V): V;
    function TryGet(Key: TObject; out Value: V): Boolean;
    { del d[key] }
    procedure Delete(Key: TObject);
    function Pop(Key: TObject): V; overload;
    function Pop(Key: TObject; const ADefault: V): V; overload;
    { the newest pair; KeyError when there is none }
    function PopItem(out Value: V): TObject;
    function SetDefault(Key: TObject; const ADefault: V): V;
    procedure Update(Other: TWeakKeyDictionary);
    procedure Clear;
    { the caller's }
    function Copy: TWeakKeyDictionary;
    function Keys: TWeakObjectArray;
    function Values: TValues;
    { Return a list of weak references to the keys. The references are not
      guaranteed to be 'live' at the time they are used. }
    function KeyRefs: TWeakRefArray;
    { goes over the keys }
    function GetEnumerator: TEnumerator;
    property Items[Key: TObject]: V read GetItem write SetItem; default;
  end;

  { a table with references as values }
  generic TWeakValueTable<K> = class(specialize TWeakTable<K, IWeakRef>)
  protected
    function HashOf(const Key: K): PtrInt; override;
    function SameKey(const A, B: K): Boolean; override;
    function ReprOf(const Key: K): string; override;
  public
    { tells the reference in the entry where it is }
    procedure Moved(Entry: Integer); override;
    { the callback of the values }
    procedure Remove(const Ref: IWeakRef);
    { a value alive, from Entry on }
    function NextAlive(var Entry: Integer; out Obj: TObject): Boolean;
  end;

  { Mapping class that references values weakly.

    Entries in the dictionary will be discarded when no strong reference to
    the value exists anymore }
  generic TWeakValueDictionary<K> = class
  public
    type
      TTable = specialize TWeakValueTable<K>;
      TKeys = array of K;
      TEnumerator = class
      private
        FTable: TTable;
        FEntry: Integer;
        FKey: K;
      public
        constructor Create(ATable: TTable);
        destructor Destroy; override;
        function MoveNext: Boolean;
        property Current: K read FKey;
      end;
  private
    FTable: TTable;
    function GetItem(const Key: K): TObject;
    procedure SetItem(const Key: K; Value: TObject);
  public
    constructor Create;
    constructor Create(Other: TWeakValueDictionary);
    destructor Destroy; override;
    function Count: Integer;
    function Contains(const Key: K): Boolean;
    { d.get(key, default) }
    function Get(const Key: K; ADefault: TObject = nil): TObject;
    { del d[key] }
    procedure Delete(const Key: K);
    { KeyError without ADefault }
    function Pop(const Key: K): TObject; overload;
    function Pop(const Key: K; ADefault: TObject): TObject; overload;
    { the newest pair; KeyError when there is none }
    function PopItem(out Key: K): TObject;
    function SetDefault(const Key: K; ADefault: TObject): TObject;
    procedure Update(Other: TWeakValueDictionary);
    procedure Clear;
    { the caller's }
    function Copy: TWeakValueDictionary;
    function Keys: TKeys;
    function Values: TWeakObjectArray;
    { Return a list of weak references to the values. }
    function ValueRefs: TWeakRefArray;
    { goes over the keys }
    function GetEnumerator: TEnumerator;
    property Items[const Key: K]: TObject read GetItem write SetItem;
      default;
  end;

  TWeakSetTable = class(specialize TWeakKeyTable<Boolean>)
  end;

  { a set that references its elements weakly }
  TWeakSet = class
  public
    type
      TEnumerator = class
      private
        FTable: TWeakSetTable;
        FEntry: Integer;
        FItem: TObject;
      public
        constructor Create(ATable: TWeakSetTable);
        destructor Destroy; override;
        function MoveNext: Boolean;
        property Current: TObject read FItem;
      end;
  private
    FTable: TWeakSetTable;
  public
    constructor Create;
    constructor Create(const Data: array of TObject);
    destructor Destroy; override;
    function Count: Integer;
    function Contains(Item: TObject): Boolean;
    procedure Add(Item: TObject);
    procedure Clear;
    { KeyError when the set is empty }
    function Pop: TObject;
    { KeyError when it is not there }
    procedure Remove(Item: TObject);
    procedure Discard(Item: TObject);
    { the elements that are alive }
    function ToArray: TWeakObjectArray;
    { the caller's, like the other sets that are returned; another set is
      passed as Other.ToArray }
    function Copy: TWeakSet;
    procedure Update(const Other: array of TObject);
    procedure DifferenceUpdate(const Other: array of TObject);
    procedure IntersectionUpdate(const Other: array of TObject);
    procedure SymmetricDifferenceUpdate(const Other: array of TObject);
    function Union(const Other: array of TObject): TWeakSet;
    function Difference(const Other: array of TObject): TWeakSet;
    function Intersection(const Other: array of TObject): TWeakSet;
    function SymmetricDifference(const Other: array of TObject): TWeakSet;
    function IsSubset(const Other: array of TObject): Boolean;
    function IsSuperset(const Other: array of TObject): Boolean;
    function IsDisjoint(const Other: array of TObject): Boolean;
    { == }
    function SameAs(Other: TWeakSet): Boolean;
    function Repr: string;
    function GetEnumerator: TEnumerator;
  end;

var
  { gets what is raised in a callback; nil: it is written to the standard
    error stream }
  OnUnraisable: TUnraisableHook = nil;

{ ref(object[, callback]): Create a weak reference to 'object'. When it is
  finalized, 'callback' is called with the reference. }
function WeakRefTo(Obj: TObject): IWeakRef;
function WeakRefTo(Obj: TObject; Callback: TWeakRefMethod): IWeakRef;
  overload;
function WeakRefTo(Obj: TObject; Callback: TWeakRefProc): IWeakRef; overload;
{ proxy(object[, callback]) }
function WeakProxyTo(Obj: TObject): IWeakProxy;
function WeakProxyTo(Obj: TObject; Callback: TWeakRefMethod): IWeakProxy;
  overload;
function WeakProxyTo(Obj: TObject; Callback: TWeakRefProc): IWeakProxy;
  overload;
{ WeakMethod(method[, callback]), for TMethod(Obj.Method) }
function WeakMethodTo(const Method: TMethod): IWeakMethod;
function WeakMethodTo(const Method: TMethod; Callback: TWeakRefMethod):
  IWeakMethod; overload;
function WeakMethodTo(const Method: TMethod; Callback: TWeakRefProc):
  IWeakMethod; overload;
{ Return the number of weak references to 'object'. }
function GetWeakRefCount(Obj: TObject): Integer;
{ Return a list of all weak reference objects pointing to 'object'. }
function GetWeakRefs(Obj: TObject): TWeakRefArray;

{ finalize(object, function): registers a function that is called when the
  object dies }
function Finalizer(Obj: TObject; Method: TFinalizeMethod;
  Data: Pointer = nil): IFinalizer;
function Finalizer(Obj: TObject; Proc: TFinalizeProc; Data: Pointer = nil):
  IFinalizer; overload;
{ calls the finalizers whose AtExit is set, the newest first; those that die
  later are not called }
procedure FinalizeAtExit;

{ PyObject_ClearWeakRefs: what happens after BeforeDestruction. Needed only
  for memory that is released without a destructor. }
procedure ClearWeakRefs(Obj: TObject);
{ _PyWeakref_ClearRef for each reference to Obj: they are cleared, and the
  callbacks are not called. For a garbage collector. }
function ForgetWeakRefs(Obj: TObject): TWeakRefArray;
{ the same for one reference }
procedure ForgetWeakRef(const Ref: IWeakRef);
{ calls the callback that a forgotten reference still has }
procedure CallForgotten(const Ref: IWeakRef);
{ PyErr_WriteUnraisable: gives E to OnUnraisable }
procedure WriteUnraisable(E: Exception);
{ repr() of a key: of a string, a number or a Boolean }
function ReprOfValue(Info: PTypeInfo; const Value): string;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ELSE} Windows, {$ENDIF} StringX;

const
  RefKind = 0;
  ProxyKind = 1;
  MethodKind = 2;

type
  TDestruction = procedure(Obj: TObject);

  { PyWeakReference }
  TWeakReference = class(TObject, IUnknown, IWeakRef, IWeakProxy,
    IWeakMethod)
  private
    FRefCount: LongInt;
    FObj: TObject;
    FPrev, FNext: TWeakReference;
    FKind: Integer;
    FMethodCallback: TWeakRefMethod;
    FProcCallback: TWeakRefProc;
    FCode: CodePointer;
    FHash, FTag: PtrInt;
    FHasHash: Boolean;
    { a new strong reference, unless the last one has just gone }
    function Revive: Boolean;
    procedure Notify;
  protected
    function QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref {$ELSE} const
      {$ENDIF} IId: TGuid; out Obj): LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _AddRef: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _Release: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
  public
    destructor Destroy; override;
    function Call: TObject;
    function HasCallback: Boolean;
    function IsProxy: Boolean;
    function HashCode: PtrInt;
    function EqualTo(const Other: IWeakRef): Boolean;
    function Repr: string;
    function GetTag: PtrInt;
    procedure SetTag(Value: PtrInt);
    function Target: TObject;
    function Method: TMethod;
  end;

  { an object with weak references, or a class with the method that was
    replaced }
  PLink = ^TLink;
  TLink = record
    Key: Pointer;
    Head: TWeakReference;
    Original: TDestruction;
    Next: PLink;
  end;

  { pointers to links }
  TPointerTable = record
    Buckets: array of PLink;
    Count: Integer;
    function Find(Key: Pointer): PLink;
    function Add(Key: Pointer): PLink;
    procedure Remove(Key: Pointer);
    procedure Free;
  end;

  { finalize }
  TFinalizerObject = class(TInterfacedObject, IFinalizer)
  private
    FInfo: TFinalizeInfo;
    FRef: IWeakRef;
    FAtExit: Boolean;
    FIndex: Integer;         { in Registry, -1 when dead }
    procedure Died(const Ref: IWeakRef);
    { takes it out of the registry; whether it was there }
    function Unregister: Boolean;
  public
    function Call: Boolean;
    function Detach(out Info: TFinalizeInfo): Boolean; overload;
    function Detach: Boolean; overload;
    function Peek(out Info: TFinalizeInfo): Boolean;
    function Alive: Boolean;
    function GetAtExit: Boolean;
    procedure SetAtExit(Value: Boolean);
    function Repr: string;
  end;

var
  { protects what follows and the lists of references }
  Lock: TRTLCriticalSection;
  Objects, Classes: TPointerTable;
  { finalize._registry, in the order of creation with nil for the dead }
  Registry: array of IFinalizer;
  RegistryUsed: Integer;
  ShutDown: Boolean;

function EPyReferenceError.PyName: string;
begin
  Result := 'ReferenceError';
end;

function AddressText(P: Pointer): string;
begin
  Result := '0x' + LowerCase(IntToHex(PtrUInt(P), 1));
end;

procedure WriteUnraisable(E: Exception);
var
  Name: string;
begin
  if Assigned(OnUnraisable) then
  begin
    OnUnraisable(E);
    Exit;
  end;
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName;
  WriteLn(StdErr, 'Exception ignored:');
  WriteLn(StdErr, Name, ': ', E.Message);
end;

{ ---- pointers to links ---- }

function BucketOf(Key: Pointer; Size: Integer): Integer;
begin
  Result := (PtrUInt(Key) shr 4 xor PtrUInt(Key) shr 12) and
    PtrUInt(Size - 1);
end;

function TPointerTable.Find(Key: Pointer): PLink;
begin
  Result := nil;
  if Buckets = nil then
    Exit;
  Result := Buckets[BucketOf(Key, Length(Buckets))];
  while (Result <> nil) and (Result^.Key <> Key) do
    Result := Result^.Next;
end;

function TPointerTable.Add(Key: Pointer): PLink;
var
  Old: array of PLink;
  I, J: Integer;
  P: PLink;
begin
  if Count >= Length(Buckets) then
  begin
    Old := Buckets;
    Buckets := nil;
    SetLength(Buckets, Length(Old) * 2 + 16 * Ord(Old = nil));
    for I := 0 to High(Old) do
      while Old[I] <> nil do
      begin
        P := Old[I];
        Old[I] := P^.Next;
        J := BucketOf(P^.Key, Length(Buckets));
        P^.Next := Buckets[J];
        Buckets[J] := P;
      end;
  end;
  New(Result);
  FillChar(Result^, SizeOf(Result^), 0);
  Result^.Key := Key;
  J := BucketOf(Key, Length(Buckets));
  Result^.Next := Buckets[J];
  Buckets[J] := Result;
  Inc(Count);
end;

procedure TPointerTable.Remove(Key: Pointer);
var
  Before: ^PLink;
  P: PLink;
begin
  Before := @Buckets[BucketOf(Key, Length(Buckets))];
  while (Before^ <> nil) and (Before^^.Key <> Key) do
    Before := @Before^^.Next;
  P := Before^;
  if P = nil then
    Exit;
  Before^ := P^.Next;
  Dispose(P);
  Dec(Count);
end;

procedure TPointerTable.Free;
var
  I: Integer;
  P: PLink;
begin
  for I := 0 to High(Buckets) do
    while Buckets[I] <> nil do
    begin
      P := Buckets[I];
      Buckets[I] := P^.Next;
      Dispose(P);
    end;
  Buckets := nil;
  Count := 0;
end;

{ ---- noticing that an object dies ---- }

{ takes the place of BeforeDestruction in the classes of referents }
procedure Destruction(Obj: TObject);
var
  P: PLink;
  Original: TDestruction;
begin
  EnterCriticalSection(Lock);
  P := Classes.Find(Obj.ClassType);
  Original := P^.Original;
  LeaveCriticalSection(Lock);
  Original(Obj);
  ClearWeakRefs(Obj);
end;

{$IFDEF UNIX}
function c_getpagesize: LongInt; cdecl; external 'c' name 'getpagesize';
{$ENDIF}

{ writes to the method table of a class, wherever the linker has put it }
procedure SetDestruction(C: TClass; Value: TDestruction);
var
  Slot: ^TDestruction;
  {$IFDEF UNIX}
  Start, Size: PtrUInt;
  {$ELSE}
  Old: DWORD;
  {$ENDIF}
begin
  Slot := @PVmt(C)^.vBeforeDestruction;
  {$IFDEF UNIX}
  Size := c_getpagesize;
  Start := PtrUInt(Slot) and not (Size - 1);
  if PtrUInt(Slot) + SizeOf(Pointer) > Start + Size then
    Size := Size * 2;
  if FpMprotect(Pointer(Start), Size, PROT_READ or PROT_WRITE) <> 0 then
    raise PyOSError(FpGetErrno);
  {$ELSE}
  if not VirtualProtect(Slot, SizeOf(Pointer), PAGE_READWRITE, @Old) then
    RaiseLastOSError;
  {$ENDIF}
  Slot^ := Value;
end;

{ with the lock held }
procedure Watch(C: TClass);
var
  P: PLink;
begin
  if Classes.Find(C) <> nil then
    Exit;
  P := Classes.Add(C);
  P^.Original := TDestruction(PVmt(C)^.vBeforeDestruction);
  SetDestruction(C, @Destruction);
end;

procedure UnwatchAll;
var
  I: Integer;
  P: PLink;
begin
  for I := 0 to High(Classes.Buckets) do
  begin
    P := Classes.Buckets[I];
    while P <> nil do
    begin
      SetDestruction(TClass(P^.Key), P^.Original);
      P := P^.Next;
    end;
  end;
end;

{ ---- the references ---- }

function TWeakReference.QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref
  {$ELSE} const {$ENDIF} IId: TGuid; out Obj): LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  if GetInterface(IId, Obj) then
    Result := S_OK
  else
    Result := LongInt(E_NOINTERFACE);
end;

function TWeakReference._AddRef: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  Result := InterlockedIncrement(FRefCount);
end;

function TWeakReference._Release: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  Result := InterlockedDecrement(FRefCount);
  if Result = 0 then
    Destroy;
end;

function TWeakReference.Revive: Boolean;
begin
  Result := InterlockedIncrement(FRefCount) > 1;
  if not Result then
    { another thread is about to destroy it, and waits for the lock }
    InterlockedDecrement(FRefCount);
end;

{ clear_weakref without the callback; with the lock held }
procedure Unlink(R: TWeakReference);
var
  P: PLink;
begin
  if R.FObj = nil then
    Exit;
  if R.FPrev <> nil then
    R.FPrev.FNext := R.FNext
  else
  begin
    P := Objects.Find(R.FObj);
    P^.Head := R.FNext;
    if P^.Head = nil then
      Objects.Remove(R.FObj);
  end;
  if R.FNext <> nil then
    R.FNext.FPrev := R.FPrev;
  R.FObj := nil;
  R.FPrev := nil;
  R.FNext := nil;
end;

destructor TWeakReference.Destroy;
begin
  EnterCriticalSection(Lock);
  Unlink(Self);
  LeaveCriticalSection(Lock);
  inherited Destroy;
end;

function TWeakReference.Call: TObject;
begin
  Result := FObj;
end;

function TWeakReference.HasCallback: Boolean;
begin
  Result := Assigned(FMethodCallback) or Assigned(FProcCallback);
end;

function TWeakReference.IsProxy: Boolean;
begin
  Result := FKind = ProxyKind;
end;

function TWeakReference.HashCode: PtrInt;
begin
  if FHasHash then
    Exit(FHash);
  if FKind = ProxyKind then
    raise EPyTypeError.Create('unhashable type: ''weakref.ProxyType''');
  if FObj = nil then
    raise EPyTypeError.Create('weak object has gone away');
  FHash := FObj.GetHashCode;
  FHasHash := True;
  Result := FHash;
end;

function TWeakReference.EqualTo(const Other: IWeakRef): Boolean;
var
  A, B: TObject;
  Ref: TWeakReference;
begin
  if Other = nil then
    Exit(False);
  if FKind = ProxyKind then
  begin
    { a proxy stands for its object }
    A := Target;
    if Other.IsProxy then
      B := (Other as IWeakProxy).Target
    else
      B := Other as TObject;
    Exit((A = B) or A.Equals(B));
  end;
  A := FObj;
  B := Other.Call;
  if (A = nil) or (B = nil) then
    Exit((Other as TObject) = Self);
  Result := (A = B) or A.Equals(B);
  Ref := Other as TWeakReference;
  if Result and (FKind = MethodKind) and (Ref.FKind = MethodKind) then
    Result := Ref.FCode = FCode;
end;

function TWeakReference.Repr: string;
var
  Name: string;
begin
  Name := 'NoneType';
  if FObj <> nil then
    Name := FObj.ClassName;
  if FKind = ProxyKind then
    { None has an address in Python }
    Exit('<weakproxy at ' + AddressText(Self) + ' to ' + Name + ' at ' +
      AddressText(FObj) + '>');
  Result := '<weakref at ' + AddressText(Self);
  if FObj = nil then
    Result := Result + '; dead>'
  else
    Result := Result + '; to ''' + Name + ''' at ' + AddressText(FObj) +
      '>';
end;

function TWeakReference.GetTag: PtrInt;
begin
  Result := FTag;
end;

procedure TWeakReference.SetTag(Value: PtrInt);
begin
  FTag := Value;
end;

function TWeakReference.Target: TObject;
begin
  Result := FObj;
  if Result = nil then
    raise EPyReferenceError.Create(
      'weakly-referenced object no longer exists');
end;

function TWeakReference.Method: TMethod;
begin
  Result.Data := FObj;
  Result.Code := FCode;
  if Result.Data = nil then
    Result.Code := nil;
end;

{ handle_callback; the callback is called once }
procedure TWeakReference.Notify;
var
  M: TWeakRefMethod;
  P: TWeakRefProc;
begin
  M := FMethodCallback;
  P := FProcCallback;
  FMethodCallback := nil;
  FProcCallback := nil;
  try
    if Assigned(M) then
      M(Self)
    else if Assigned(P) then
      P(Self);
  except
    on E: Exception do
      WriteUnraisable(E);
  end;
end;

{ the two references without a callback, which are the first in the list }
procedure GetBasicRefs(Head: TWeakReference; out Ref, Proxy: TWeakReference);
begin
  Ref := nil;
  Proxy := nil;
  if (Head <> nil) and (Head.FKind = RefKind) and not Head.HasCallback then
  begin
    Ref := Head;
    Head := Head.FNext;
  end;
  if (Head <> nil) and (Head.FKind = ProxyKind) and not Head.HasCallback then
    Proxy := Head;
end;

{ holds a strong reference, for the caller }
function NewReference(Obj: TObject; Kind: Integer;
  MethodCallback: TWeakRefMethod; ProcCallback: TWeakRefProc):
  TWeakReference;
var
  P: PLink;
  Ref, Proxy, Before: TWeakReference;
  Plain: Boolean;
begin
  if Obj = nil then
    raise EPyTypeError.Create(
      'cannot create weak reference to ''NoneType'' object');
  Plain := (Kind <> MethodKind) and not Assigned(MethodCallback) and
    not Assigned(ProcCallback);
  EnterCriticalSection(Lock);
  try
    Watch(Obj.ClassType);
    P := Objects.Find(Obj);
    if P = nil then
      P := Objects.Add(Obj);
    GetBasicRefs(P^.Head, Ref, Proxy);
    { We can re-use an existing reference. }
    if Plain then
    begin
      Result := Ref;
      if Kind = ProxyKind then
        Result := Proxy;
      if (Result <> nil) and Result.Revive then
        Exit;
    end;
    Result := TWeakReference.Create;
    Result.FRefCount := 1;
    Result.FObj := Obj;
    Result.FKind := Kind;
    Result.FMethodCallback := MethodCallback;
    Result.FProcCallback := ProcCallback;
    if Plain and (Kind = RefKind) then
      Before := nil
    else if Plain then
      Before := Ref
    else
    begin
      Before := Proxy;
      if Before = nil then
        Before := Ref;
    end;
    Result.FPrev := Before;
    if Before = nil then
    begin
      Result.FNext := P^.Head;
      P^.Head := Result;
    end
    else
    begin
      Result.FNext := Before.FNext;
      Before.FNext := Result;
    end;
    if Result.FNext <> nil then
      Result.FNext.FPrev := Result;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

{ gives the strong reference of NewReference away }
function AsRef(R: TWeakReference): IWeakRef;
begin
  Result := R;
  R._Release;
end;

function WeakRefTo(Obj: TObject): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, nil, nil));
end;

function WeakRefTo(Obj: TObject; Callback: TWeakRefMethod): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, Callback, nil));
end;

function WeakRefTo(Obj: TObject; Callback: TWeakRefProc): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, nil, Callback));
end;

function WeakProxyTo(Obj: TObject): IWeakProxy;
begin
  Result := AsRef(NewReference(Obj, ProxyKind, nil, nil)) as IWeakProxy;
end;

function WeakProxyTo(Obj: TObject; Callback: TWeakRefMethod): IWeakProxy;
begin
  Result := AsRef(NewReference(Obj, ProxyKind, Callback, nil)) as IWeakProxy;
end;

function WeakProxyTo(Obj: TObject; Callback: TWeakRefProc): IWeakProxy;
begin
  Result := AsRef(NewReference(Obj, ProxyKind, nil, Callback)) as IWeakProxy;
end;

function NewMethod(const Method: TMethod; MethodCallback: TWeakRefMethod;
  ProcCallback: TWeakRefProc): IWeakMethod;
var
  R: TWeakReference;
begin
  if (Method.Data = nil) or (Method.Code = nil) then
    raise EPyTypeError.Create('argument should be a bound method, not ' +
      '<class ''function''>');
  R := NewReference(TObject(Method.Data), MethodKind, MethodCallback,
    ProcCallback);
  R.FCode := Method.Code;
  Result := AsRef(R) as IWeakMethod;
end;

function WeakMethodTo(const Method: TMethod): IWeakMethod;
begin
  Result := NewMethod(Method, nil, nil);
end;

function WeakMethodTo(const Method: TMethod; Callback: TWeakRefMethod):
  IWeakMethod;
begin
  Result := NewMethod(Method, Callback, nil);
end;

function WeakMethodTo(const Method: TMethod; Callback: TWeakRefProc):
  IWeakMethod;
begin
  Result := NewMethod(Method, nil, Callback);
end;

function GetWeakRefs(Obj: TObject): TWeakRefArray;
var
  P: PLink;
  R: TWeakReference;
  N: Integer;
begin
  Result := nil;
  EnterCriticalSection(Lock);
  P := Objects.Find(Obj);
  if P <> nil then
  begin
    R := P^.Head;
    while R <> nil do
    begin
      if R.Revive then
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N] := R;
        R._Release;
      end;
      R := R.FNext;
    end;
  end;
  LeaveCriticalSection(Lock);
end;

function GetWeakRefCount(Obj: TObject): Integer;
var
  P: PLink;
  R: TWeakReference;
begin
  Result := 0;
  EnterCriticalSection(Lock);
  P := Objects.Find(Obj);
  if P <> nil then
  begin
    R := P^.Head;
    while R <> nil do
    begin
      Inc(Result);
      R := R.FNext;
    end;
  end;
  LeaveCriticalSection(Lock);
end;

function ForgetWeakRefs(Obj: TObject): TWeakRefArray;
var
  I: Integer;
begin
  Result := nil;
  if Objects.Count = 0 then
    Exit;
  EnterCriticalSection(Lock);
  Result := GetWeakRefs(Obj);
  for I := 0 to High(Result) do
    Unlink(Result[I] as TWeakReference);
  LeaveCriticalSection(Lock);
end;

procedure ForgetWeakRef(const Ref: IWeakRef);
begin
  EnterCriticalSection(Lock);
  Unlink(Ref as TWeakReference);
  LeaveCriticalSection(Lock);
end;

procedure CallForgotten(const Ref: IWeakRef);
begin
  (Ref as TWeakReference).Notify;
end;

procedure ClearWeakRefs(Obj: TObject);
var
  Refs: TWeakRefArray;
  I: Integer;
begin
  Refs := ForgetWeakRefs(Obj);
  for I := 0 to High(Refs) do
    CallForgotten(Refs[I]);
end;

{ ---- the table of the containers ---- }

procedure TWeakTable.Rebuild;
var
  I, J, N, Size: Integer;
begin
  { without the holes, unless a loop has a position in it }
  if FIterating = 0 then
  begin
    N := 0;
    for I := 0 to FUsed - 1 do
      if FEntries[I].InUse then
      begin
        if N < I then
        begin
          FEntries[N] := FEntries[I];
          FEntries[I] := Default(TEntry);
          Moved(N);
        end;
        Inc(N);
      end;
    FUsed := N;
  end;
  Size := 8;
  while Size < (FUsed + 1) * 2 do
    Size := Size * 2;
  SetLength(FEntries, Size div 2);
  SetLength(FIndex, Size);
  for I := 0 to Size - 1 do
    FIndex[I] := -1;
  for I := 0 to FUsed - 1 do
    if FEntries[I].InUse then
    begin
      J := FEntries[I].Hash and (Size - 1);
      while FIndex[J] <> -1 do
        J := (J + 1) and (Size - 1);
      FIndex[J] := I;
    end;
end;

function TWeakTable.Place(Hash: PtrInt; const Key: K): Integer;
var
  I: Integer;
begin
  Result := Hash and (Length(FIndex) - 1);
  repeat
    I := FIndex[Result];
    if (I = -1) or FEntries[I].InUse and (FEntries[I].Hash = Hash) and
      SameKey(FEntries[I].Key, Key) then
      Exit;
    Result := (Result + 1) and (Length(FIndex) - 1);
  until False;
end;

function TWeakTable.Find(const Key: K): Integer;
var
  Hash: PtrInt;
begin
  Hash := HashOf(Key);
  Hash := Hash xor (Hash shr 16);
  Result := -1;
  if FCount > 0 then
    Result := FIndex[Place(Hash, Key)];
end;

function TWeakTable.Store(const Key: K; const Value: V): Integer;
var
  Hash: PtrInt;
  J: Integer;
begin
  Hash := HashOf(Key);
  Hash := Hash xor (Hash shr 16);
  if FUsed >= Length(FEntries) then
    Rebuild;
  J := Place(Hash, Key);
  Result := FIndex[J];
  if Result >= 0 then
  begin
    FEntries[Result].Value := Value;
    Exit;
  end;
  Result := FUsed;
  FIndex[J] := Result;
  FEntries[Result].Hash := Hash;
  FEntries[Result].InUse := True;
  FEntries[Result].Key := Key;
  FEntries[Result].Value := Value;
  Inc(FUsed);
  Inc(FCount);
end;

{ the entry stays in FIndex, so that what comes after it is found }
procedure TWeakTable.Drop(Entry: Integer);
var
  Old: TEntry;
begin
  { what the entry had goes last, for that can lead back to here }
  Old := FEntries[Entry];
  FEntries[Entry] := Default(TEntry);
  if Old.InUse then
    Dec(FCount);
end;

procedure TWeakTable.Clear;
var
  I: Integer;
begin
  for I := 0 to FUsed - 1 do
    if FEntries[I].InUse then
      Drop(I);
end;

function TWeakTable.Next(Entry: Integer): Integer;
begin
  while (Entry < FUsed) and not FEntries[Entry].InUse do
    Inc(Entry);
  Result := Entry;
  if Entry >= FUsed then
    Result := -1;
end;

function TWeakTable.Last: Integer;
begin
  Result := FUsed - 1;
  while (Result >= 0) and not FEntries[Result].InUse do
    Dec(Result);
end;

function TWeakTable.KeyOf(Entry: Integer): K;
begin
  Result := FEntries[Entry].Key;
end;

function TWeakTable.ValueOf(Entry: Integer): V;
begin
  Result := FEntries[Entry].Value;
end;

procedure TWeakTable.Moved(Entry: Integer);
begin
  if Entry < 0 then
    Exit;
end;

procedure TWeakTable.RaiseKeyError(const Key: K);
begin
  raise EPyKeyError.Create(ReprOf(Key));
end;

procedure TWeakTable.BeginLoop;
begin
  Inc(FIterating);
end;

procedure TWeakTable.EndLoop;
begin
  Dec(FIterating);
end;

function TWeakKeyTable.HashOf(const Key: IWeakRef): PtrInt;
begin
  Result := Key.HashCode;
end;

function TWeakKeyTable.SameKey(const A, B: IWeakRef): Boolean;
begin
  Result := A.EqualTo(B);
end;

function TWeakKeyTable.ReprOf(const Key: IWeakRef): string;
begin
  Result := Key.Repr;
end;

procedure TWeakKeyTable.Remove(const Ref: IWeakRef);
var
  I: Integer;
begin
  I := Self.Find(Ref);
  if I >= 0 then
    Self.Drop(I);
end;

function TWeakKeyTable.NextAlive(var Entry: Integer; out Obj: TObject):
  Boolean;
begin
  Obj := nil;
  Entry := Self.Next(Entry);
  while Entry >= 0 do
  begin
    Obj := Self.KeyOf(Entry).Call;
    if Obj <> nil then
      Exit(True);
    Entry := Self.Next(Entry + 1);
  end;
  Result := False;
end;

function TWeakValueTable.HashOf(const Key: K): PtrInt;
type
  TComparer = specialize TEqualityComparer<K>;
begin
  Result := PtrInt(TComparer.Default.GetHashCode(Key));
end;

function TWeakValueTable.SameKey(const A, B: K): Boolean;
type
  TComparer = specialize TEqualityComparer<K>;
begin
  Result := TComparer.Default.Equals(A, B);
end;

function ReprOfValue(Info: PTypeInfo; const Value): string;
begin
  case Info^.Kind of
    tkAString: Result := PythonReprStr(AnsiString(Value));
    tkInteger:
      case GetTypeData(Info)^.OrdType of
        otSByte: Result := IntToStr(ShortInt(Value));
        otUByte: Result := IntToStr(Byte(Value));
        otSWord: Result := IntToStr(SmallInt(Value));
        otUWord: Result := IntToStr(Word(Value));
        otULong: Result := IntToStr(LongWord(Value));
      else
        Result := IntToStr(LongInt(Value));
      end;
    tkInt64: Result := IntToStr(Int64(Value));
    tkQWord: Result := IntToStr(QWord(Value));
    tkBool: Result := BoolToStr(Boolean(Value), 'True', 'False');
  else
    Result := '<' + Info^.Name + '>';
  end;
end;

function TWeakValueTable.ReprOf(const Key: K): string;
begin
  Result := ReprOfValue(TypeInfo(K), Key);
end;

procedure TWeakValueTable.Moved(Entry: Integer);
begin
  Self.ValueOf(Entry).Tag := Entry;
end;

procedure TWeakValueTable.Remove(const Ref: IWeakRef);
begin
  if Self.ValueOf(Ref.Tag) = Ref then
    Self.Drop(Ref.Tag);
end;

function TWeakValueTable.NextAlive(var Entry: Integer; out Obj: TObject):
  Boolean;
begin
  Obj := nil;
  Entry := Self.Next(Entry);
  while Entry >= 0 do
  begin
    Obj := Self.ValueOf(Entry).Call;
    if Obj <> nil then
      Exit(True);
    Entry := Self.Next(Entry + 1);
  end;
  Result := False;
end;

{ ---- WeakKeyDictionary ---- }

constructor TWeakKeyDictionary.TEnumerator.Create(ATable: TTable);
begin
  inherited Create;
  FTable := ATable;
  FEntry := -1;
  FTable.BeginLoop;
end;

destructor TWeakKeyDictionary.TEnumerator.Destroy;
begin
  FTable.EndLoop;
  inherited Destroy;
end;

function TWeakKeyDictionary.TEnumerator.MoveNext: Boolean;
begin
  Inc(FEntry);
  Result := FTable.NextAlive(FEntry, FKey);
end;

constructor TWeakKeyDictionary.Create;
begin
  inherited Create;
  FTable := TTable.Create;
end;

constructor TWeakKeyDictionary.Create(Other: TWeakKeyDictionary);
begin
  Create;
  Update(Other);
end;

destructor TWeakKeyDictionary.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

function TWeakKeyDictionary.Count: Integer;
begin
  Result := FTable.Count;
end;

function TWeakKeyDictionary.Contains(Key: TObject): Boolean;
begin
  Result := (Key <> nil) and (FTable.Find(WeakRefTo(Key)) >= 0);
end;

function TWeakKeyDictionary.TryGet(Key: TObject; out Value: V): Boolean;
var
  I: Integer;
begin
  Value := Default(V);
  I := FTable.Find(WeakRefTo(Key));
  Result := I >= 0;
  if Result then
    Value := FTable.ValueOf(I);
end;

function TWeakKeyDictionary.Get(Key: TObject; const ADefault: V): V;
begin
  if not TryGet(Key, Result) then
    Result := ADefault;
end;

function TWeakKeyDictionary.GetItem(Key: TObject): V;
begin
  if not TryGet(Key, Result) then
    FTable.RaiseKeyError(WeakRefTo(Key));
end;

procedure TWeakKeyDictionary.SetItem(Key: TObject; const Value: V);
begin
  FTable.Store(WeakRefTo(Key, @FTable.Remove), Value);
end;

procedure TWeakKeyDictionary.Delete(Key: TObject);
begin
  Pop(Key);
end;

function TWeakKeyDictionary.Pop(Key: TObject): V;
begin
  Result := GetItem(Key);
  FTable.Remove(WeakRefTo(Key));
end;

function TWeakKeyDictionary.Pop(Key: TObject; const ADefault: V): V;
begin
  Result := Get(Key, ADefault);
  FTable.Remove(WeakRefTo(Key));
end;

function TWeakKeyDictionary.PopItem(out Value: V): TObject;
var
  I: Integer;
begin
  repeat
    I := FTable.Last;
    if I < 0 then
      raise EPyKeyError.Create('''popitem(): dictionary is empty''');
    Result := FTable.KeyOf(I).Call;
    Value := FTable.ValueOf(I);
    FTable.Drop(I);
  until Result <> nil;
end;

function TWeakKeyDictionary.SetDefault(Key: TObject; const ADefault: V): V;
begin
  if not TryGet(Key, Result) then
  begin
    SetItem(Key, ADefault);
    Result := ADefault;
  end;
end;

procedure TWeakKeyDictionary.Update(Other: TWeakKeyDictionary);
var
  I: Integer;
  Obj: TObject;
begin
  if Other = Self then
    Exit;
  I := 0;
  while Other.FTable.NextAlive(I, Obj) do
  begin
    SetItem(Obj, Other.FTable.ValueOf(I));
    Inc(I);
  end;
end;

procedure TWeakKeyDictionary.Clear;
begin
  FTable.Clear;
end;

function TWeakKeyDictionary.Copy: TWeakKeyDictionary;
begin
  Result := TWeakKeyDictionary.Create(Self);
end;

function TWeakKeyDictionary.Keys: TWeakObjectArray;
var
  I, N: Integer;
  Obj: TObject;
begin
  Result := nil;
  SetLength(Result, Count);
  N := 0;
  I := 0;
  while FTable.NextAlive(I, Obj) do
  begin
    Result[N] := Obj;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function TWeakKeyDictionary.Values: TValues;
var
  I, N: Integer;
  Obj: TObject;
begin
  Result := nil;
  SetLength(Result, Count);
  N := 0;
  I := 0;
  while FTable.NextAlive(I, Obj) do
  begin
    Result[N] := FTable.ValueOf(I);
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function TWeakKeyDictionary.KeyRefs: TWeakRefArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  I := FTable.Next(0);
  for N := 0 to High(Result) do
  begin
    Result[N] := FTable.KeyOf(I);
    I := FTable.Next(I + 1);
  end;
end;

function TWeakKeyDictionary.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(FTable);
end;

{ ---- WeakValueDictionary ---- }

constructor TWeakValueDictionary.TEnumerator.Create(ATable: TTable);
begin
  inherited Create;
  FTable := ATable;
  FEntry := -1;
  FTable.BeginLoop;
end;

destructor TWeakValueDictionary.TEnumerator.Destroy;
begin
  FTable.EndLoop;
  inherited Destroy;
end;

function TWeakValueDictionary.TEnumerator.MoveNext: Boolean;
var
  Obj: TObject;
begin
  Inc(FEntry);
  Result := FTable.NextAlive(FEntry, Obj);
  if Result then
    FKey := FTable.KeyOf(FEntry);
end;

constructor TWeakValueDictionary.Create;
begin
  inherited Create;
  FTable := TTable.Create;
end;

constructor TWeakValueDictionary.Create(Other: TWeakValueDictionary);
begin
  Create;
  Update(Other);
end;

destructor TWeakValueDictionary.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

function TWeakValueDictionary.Count: Integer;
begin
  Result := FTable.Count;
end;

function TWeakValueDictionary.Get(const Key: K; ADefault: TObject):
  TObject;
var
  I: Integer;
begin
  Result := nil;
  I := FTable.Find(Key);
  if I >= 0 then
    Result := FTable.ValueOf(I).Call;
  if Result = nil then
    Result := ADefault;
end;

function TWeakValueDictionary.Contains(const Key: K): Boolean;
begin
  Result := Get(Key) <> nil;
end;

function TWeakValueDictionary.GetItem(const Key: K): TObject;
begin
  Result := Get(Key);
  if Result = nil then
    FTable.RaiseKeyError(Key);
end;

procedure TWeakValueDictionary.SetItem(const Key: K; Value: TObject);
var
  I: Integer;
begin
  I := FTable.Store(Key, WeakRefTo(Value, @FTable.Remove));
  FTable.Moved(I);
end;

procedure TWeakValueDictionary.Delete(const Key: K);
begin
  if FTable.Find(Key) < 0 then
    FTable.RaiseKeyError(Key);
  FTable.Drop(FTable.Find(Key));
end;

function TWeakValueDictionary.Pop(const Key: K): TObject;
begin
  Result := Pop(Key, nil);
  if Result = nil then
    FTable.RaiseKeyError(Key);
end;

function TWeakValueDictionary.Pop(const Key: K; ADefault: TObject): TObject;
var
  I: Integer;
begin
  Result := Get(Key, ADefault);
  I := FTable.Find(Key);
  if I >= 0 then
    FTable.Drop(I);
end;

function TWeakValueDictionary.PopItem(out Key: K): TObject;
var
  I: Integer;
begin
  repeat
    I := FTable.Last;
    if I < 0 then
      raise EPyKeyError.Create('''popitem(): dictionary is empty''');
    Key := FTable.KeyOf(I);
    Result := FTable.ValueOf(I).Call;
    FTable.Drop(I);
  until Result <> nil;
end;

function TWeakValueDictionary.SetDefault(const Key: K; ADefault: TObject):
  TObject;
begin
  Result := Get(Key);
  if Result = nil then
  begin
    SetItem(Key, ADefault);
    Result := ADefault;
  end;
end;

procedure TWeakValueDictionary.Update(Other: TWeakValueDictionary);
var
  I: Integer;
  Obj: TObject;
begin
  if Other = Self then
    Exit;
  I := 0;
  while Other.FTable.NextAlive(I, Obj) do
  begin
    SetItem(Other.FTable.KeyOf(I), Obj);
    Inc(I);
  end;
end;

procedure TWeakValueDictionary.Clear;
begin
  FTable.Clear;
end;

function TWeakValueDictionary.Copy: TWeakValueDictionary;
begin
  Result := TWeakValueDictionary.Create(Self);
end;

function TWeakValueDictionary.Keys: TKeys;
var
  I, N: Integer;
  Obj: TObject;
begin
  Result := nil;
  SetLength(Result, Count);
  N := 0;
  I := 0;
  while FTable.NextAlive(I, Obj) do
  begin
    Result[N] := FTable.KeyOf(I);
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function TWeakValueDictionary.Values: TWeakObjectArray;
var
  I, N: Integer;
  Obj: TObject;
begin
  Result := nil;
  SetLength(Result, Count);
  N := 0;
  I := 0;
  while FTable.NextAlive(I, Obj) do
  begin
    Result[N] := Obj;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function TWeakValueDictionary.ValueRefs: TWeakRefArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  I := FTable.Next(0);
  for N := 0 to High(Result) do
  begin
    Result[N] := FTable.ValueOf(I);
    I := FTable.Next(I + 1);
  end;
end;

function TWeakValueDictionary.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(FTable);
end;

{ ---- WeakSet ---- }

constructor TWeakSet.TEnumerator.Create(ATable: TWeakSetTable);
begin
  inherited Create;
  FTable := ATable;
  FEntry := -1;
  FTable.BeginLoop;
end;

destructor TWeakSet.TEnumerator.Destroy;
begin
  FTable.EndLoop;
  inherited Destroy;
end;

function TWeakSet.TEnumerator.MoveNext: Boolean;
begin
  Inc(FEntry);
  Result := FTable.NextAlive(FEntry, FItem);
end;

constructor TWeakSet.Create;
begin
  inherited Create;
  FTable := TWeakSetTable.Create;
end;

constructor TWeakSet.Create(const Data: array of TObject);
begin
  Create;
  Update(Data);
end;

destructor TWeakSet.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

function TWeakSet.Count: Integer;
begin
  Result := FTable.Count;
end;

function TWeakSet.Contains(Item: TObject): Boolean;
begin
  Result := (Item <> nil) and (FTable.Find(WeakRefTo(Item)) >= 0);
end;

procedure TWeakSet.Add(Item: TObject);
begin
  FTable.Store(WeakRefTo(Item, @FTable.Remove), True);
end;

procedure TWeakSet.Clear;
begin
  FTable.Clear;
end;

function TWeakSet.Pop: TObject;
var
  I: Integer;
begin
  repeat
    I := FTable.Next(0);
    if I < 0 then
      raise EPyKeyError.Create('''pop from empty WeakSet''');
    Result := FTable.KeyOf(I).Call;
    FTable.Drop(I);
  until Result <> nil;
end;

procedure TWeakSet.Remove(Item: TObject);
var
  I: Integer;
begin
  I := FTable.Find(WeakRefTo(Item));
  if I < 0 then
    FTable.RaiseKeyError(WeakRefTo(Item));
  FTable.Drop(I);
end;

procedure TWeakSet.Discard(Item: TObject);
begin
  FTable.Remove(WeakRefTo(Item));
end;

function TWeakSet.ToArray: TWeakObjectArray;
var
  I, N: Integer;
  Obj: TObject;
begin
  Result := nil;
  SetLength(Result, Count);
  N := 0;
  I := 0;
  while FTable.NextAlive(I, Obj) do
  begin
    Result[N] := Obj;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function TWeakSet.Copy: TWeakSet;
begin
  Result := TWeakSet.Create(ToArray);
end;

procedure TWeakSet.Update(const Other: array of TObject);
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    Add(Other[I]);
end;

procedure TWeakSet.DifferenceUpdate(const Other: array of TObject);
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    Discard(Other[I]);
end;

procedure TWeakSet.IntersectionUpdate(const Other: array of TObject);
var
  Both: TWeakSet;
  Item: TObject;
begin
  Both := TWeakSet.Create(Other);
  try
    for Item in ToArray do
      if not Both.Contains(Item) then
        Discard(Item);
  finally
    Both.Free;
  end;
end;

procedure TWeakSet.SymmetricDifferenceUpdate(const Other: array of TObject);
var
  Others: TWeakSet;
  Item: TObject;
begin
  { an element that Other has twice counts once }
  Others := TWeakSet.Create(Other);
  try
    for Item in Others.ToArray do
      if Contains(Item) then
        Discard(Item)
      else
        Add(Item);
  finally
    Others.Free;
  end;
end;

function TWeakSet.Union(const Other: array of TObject): TWeakSet;
begin
  Result := Copy;
  Result.Update(Other);
end;

function TWeakSet.Difference(const Other: array of TObject): TWeakSet;
begin
  Result := Copy;
  Result.DifferenceUpdate(Other);
end;

function TWeakSet.Intersection(const Other: array of TObject): TWeakSet;
var
  I: Integer;
begin
  Result := TWeakSet.Create;
  for I := 0 to High(Other) do
    if Contains(Other[I]) then
      Result.Add(Other[I]);
end;

function TWeakSet.SymmetricDifference(const Other: array of TObject):
  TWeakSet;
begin
  Result := Copy;
  Result.SymmetricDifferenceUpdate(Other);
end;

function TWeakSet.IsSubset(const Other: array of TObject): Boolean;
var
  Others: TWeakSet;
  Item: TObject;
begin
  Result := True;
  Others := TWeakSet.Create(Other);
  try
    for Item in ToArray do
      if not Others.Contains(Item) then
        Result := False;
  finally
    Others.Free;
  end;
end;

function TWeakSet.IsSuperset(const Other: array of TObject): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    if not Contains(Other[I]) then
      Exit(False);
  Result := True;
end;

function TWeakSet.IsDisjoint(const Other: array of TObject): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    if Contains(Other[I]) then
      Exit(False);
  Result := True;
end;

function TWeakSet.SameAs(Other: TWeakSet): Boolean;
begin
  Result := (Count = Other.Count) and IsSubset(Other.ToArray);
end;

function TWeakSet.Repr: string;
var
  I: Integer;
begin
  Result := '';
  I := FTable.Next(0);
  while I >= 0 do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + FTable.KeyOf(I).Repr;
    I := FTable.Next(I + 1);
  end;
  if Result = '' then
    Result := 'set()'
  else
    Result := '{' + Result + '}';
end;

function TWeakSet.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(FTable);
end;

{ ---- finalize ---- }

function NewFinalizer(Obj: TObject; Method: TFinalizeMethod;
  Proc: TFinalizeProc; Data: Pointer): IFinalizer;
var
  F: TFinalizerObject;
  I, N: Integer;
begin
  F := TFinalizerObject.Create;
  Result := F;
  F.FIndex := -1;
  F.FInfo.Obj := Obj;
  F.FInfo.Method := Method;
  F.FInfo.Proc := Proc;
  F.FInfo.Data := Data;
  F.FAtExit := True;
  F.FRef := WeakRefTo(Obj, @F.Died);
  EnterCriticalSection(Lock);
  try
    if RegistryUsed = Length(Registry) then
    begin
      { without those that are dead, or larger }
      N := 0;
      for I := 0 to RegistryUsed - 1 do
        if Registry[I] <> nil then
        begin
          if N < I then
          begin
            Registry[N] := Registry[I];
            Registry[I] := nil;
            (Registry[N] as TFinalizerObject).FIndex := N;
          end;
          Inc(N);
        end;
      RegistryUsed := N;
      SetLength(Registry, N * 2 + 16);
    end;
    F.FIndex := RegistryUsed;
    Registry[RegistryUsed] := Result;
    Inc(RegistryUsed);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function Finalizer(Obj: TObject; Method: TFinalizeMethod; Data: Pointer):
  IFinalizer;
begin
  Result := NewFinalizer(Obj, Method, nil, Data);
end;

function Finalizer(Obj: TObject; Proc: TFinalizeProc; Data: Pointer):
  IFinalizer;
begin
  Result := NewFinalizer(Obj, nil, Proc, Data);
end;

function TFinalizerObject.Unregister: Boolean;
var
  Self_: IFinalizer;
begin
  { the registry may have the last reference }
  Self_ := Self;
  EnterCriticalSection(Lock);
  Result := FIndex >= 0;
  if Result then
    Registry[FIndex] := nil;
  FIndex := -1;
  LeaveCriticalSection(Lock);
  Self_ := nil;
end;

procedure TFinalizerObject.Died(const Ref: IWeakRef);
begin
  if Ref <> nil then
    Call;
end;

function TFinalizerObject.Call: Boolean;
var
  Kept: IFinalizer;
begin
  Kept := Self;
  Result := Kept.Alive and Unregister and not ShutDown;
  if not Result then
    Exit;
  if Assigned(FInfo.Method) then
    FInfo.Method(FInfo.Data)
  else if Assigned(FInfo.Proc) then
    FInfo.Proc(FInfo.Data);
end;

function TFinalizerObject.Peek(out Info: TFinalizeInfo): Boolean;
begin
  Info := Default(TFinalizeInfo);
  Result := Alive and (FRef.Call <> nil);
  if Result then
    Info := FInfo;
end;

function TFinalizerObject.Detach(out Info: TFinalizeInfo): Boolean;
begin
  Result := Peek(Info) and Unregister;
end;

function TFinalizerObject.Detach: Boolean;
var
  Info: TFinalizeInfo;
begin
  Result := Detach(Info);
end;

function TFinalizerObject.Alive: Boolean;
begin
  Result := FIndex >= 0;
end;

function TFinalizerObject.GetAtExit: Boolean;
begin
  Result := Alive and FAtExit;
end;

procedure TFinalizerObject.SetAtExit(Value: Boolean);
begin
  FAtExit := Value;
end;

function TFinalizerObject.Repr: string;
var
  Obj: TObject;
begin
  Result := '<finalize object at ' + AddressText(Self);
  Obj := nil;
  if Alive then
    Obj := FRef.Call;
  if Obj = nil then
    Result := Result + '; dead>'
  else
    Result := Result + '; for ''' + Obj.ClassName + ''' at ' +
      AddressText(Obj) + '>';
end;

procedure FinalizeAtExit;
var
  I: Integer;
  F: IFinalizer;
begin
  repeat
    { new ones may come from what is called }
    I := RegistryUsed - 1;
    while (I >= 0) and ((Registry[I] = nil) or not Registry[I].AtExit) do
      Dec(I);
    if I < 0 then
      Break;
    F := Registry[I];
    try
      F.Call;
    except
      on E: Exception do
        WriteUnraisable(E);
    end;
  until False;
  F := nil;
  ShutDown := True;
end;

initialization
  InitCriticalSection(Lock);
finalization
  FinalizeAtExit;
  Registry := nil;
  UnwatchAll;
  Objects.Free;
  Classes.Free;
  DoneCriticalSection(Lock);
end.
