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
  - A proxy does not have the members of its referent. Target is the
    referent, or raises ReferenceError when it is dead; Members gives the
    published properties by name, and MethodNamed the published methods.
    With TWeakProxyOf<T> the compiler knows the class: P.Obj.Name. Objects
    of Pascal are not callable, and so no proxy is.
  - A callback is a method or a plain procedure. An exception in it does not
    leave it; OnUnraisable gets it, or else its name and message go to the
    standard error stream.
  - The key and the value dictionary are generic in what they do not refer to
    weakly. They keep the order of insertion, and so does WeakSet, whose
    order is not defined in Python. Entries may die while a "for ... in"
    loop goes over them. deepcopy gets a function that copies one value or
    key. After IntersectionUpdate a WeakSet still notices when its elements
    die; that of Python counts the dead ones then.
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
    { str(p): the ToString of the referent }
    function Text: string;
    { p == Obj }
    function EqualToObject(Obj: TObject): Boolean;
    { a published property of the referent, by its name; AttributeError when
      it has none }
    function GetMember(const Name: string): Variant;
    procedure SetMember(const Name: string; const Value: Variant);
    { a published method of the referent, bound to it; it is only good while
      the referent lives }
    function MethodNamed(const Name: string): TMethod;
    property Members[const Name: string]: Variant read GetMember
      write SetMember; default;
  end;

  { WeakMethod: a reference to a method of an object, which on its own keeps
    a pointer to it only }
  IWeakMethod = interface(IWeakRef)
    ['{7A0E5C3D-1F65-4B7C-9D0B-3B0E3A6D9F13}']
    { with nil in Code and Data for None }
    function Method: TMethod;
  end;

  { PyWeakReference, the class of all references. A descendant can have more
    fields and methods, as a subclass of ref: NewWeakRef makes one. }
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
    function Repr: string; virtual;
    function GetTag: PtrInt;
    procedure SetTag(Value: PtrInt);
    function Target: TObject;
    function Text: string;
    function EqualToObject(Obj: TObject): Boolean;
    function GetMember(const Name: string): Variant;
    procedure SetMember(const Name: string; const Value: Variant);
    function MethodNamed(const Name: string): TMethod;
    function Method: TMethod;
    { __callback__: at most one of them is assigned, and none after the call }
    property CallbackMethod: TWeakRefMethod read FMethodCallback;
    property CallbackProc: TWeakRefProc read FProcCallback;
  end;
  TWeakReferenceClass = class of TWeakReference;

  TWeakRefArray = array of IWeakRef;
  TWeakObjectArray = array of TObject;

  { a proxy whose referent has a known class: P.Obj.Name is Python's p.name,
    with ReferenceError when it is dead }
  generic TWeakProxyOf<T> = record
  private
    FProxy: IWeakProxy;
  public
    class function Create(Referent: T): TWeakProxyOf; static;
    function Obj: T;
    property Proxy: IWeakProxy read FProxy;
  end;

  { == of two values: that of Equals for objects }
  generic TWeakValues<T> = class
  public
    class function Same(const A, B: T): Boolean; static;
  end;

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
      TPair = record
        Key: TObject;
        Value: V;
      end;
      TPairs = array of TPair;
      TCopyValue = function(const Value: V): V;
      TCopyValueMethod = function(const Value: V): V of object;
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
    procedure Update(Other: TWeakKeyDictionary); overload;
    { from the pairs of another mapping }
    procedure Update(const Other: array of TPair); overload;
    procedure Clear;
    { the caller's, like the two below }
    function Copy: TWeakKeyDictionary;
    { d | other }
    function Merged(Other: TWeakKeyDictionary): TWeakKeyDictionary;
    { deepcopy: the same keys with copies of the values, which CopyValue
      makes }
    function DeepCopy(CopyValue: TCopyValue): TWeakKeyDictionary; overload;
    function DeepCopy(CopyValue: TCopyValueMethod): TWeakKeyDictionary;
      overload;
    { ==: equal keys with equal values }
    function SameAs(Other: TWeakKeyDictionary): Boolean;
    function Repr: string;
    { d.items() }
    function Pairs: TPairs;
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
      TPair = record
        Key: K;
        Value: TObject;
      end;
      TPairs = array of TPair;
      TCopyKey = function(const Key: K): K;
      TCopyKeyMethod = function(const Key: K): K of object;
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
    procedure Update(Other: TWeakValueDictionary); overload;
    { from the pairs of another mapping }
    procedure Update(const Other: array of TPair); overload;
    procedure Clear;
    { the caller's, like the two below }
    function Copy: TWeakValueDictionary;
    { d | other }
    function Merged(Other: TWeakValueDictionary): TWeakValueDictionary;
    { deepcopy: copies of the keys, which CopyKey makes, with the same
      values }
    function DeepCopy(CopyKey: TCopyKey): TWeakValueDictionary; overload;
    function DeepCopy(CopyKey: TCopyKeyMethod): TWeakValueDictionary;
      overload;
    { ==: equal keys with equal values }
    function SameAs(Other: TWeakValueDictionary): Boolean;
    function Repr: string;
    { d.items() }
    function Pairs: TPairs;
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
    { < and > }
    function IsProperSubset(const Other: array of TObject): Boolean;
    function IsProperSuperset(const Other: array of TObject): Boolean;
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
{ a reference of a class of one's own; it is never shared }
function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject): IWeakRef;
function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject;
  Callback: TWeakRefMethod): IWeakRef; overload;
function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject;
  Callback: TWeakRefProc): IWeakRef; overload;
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
{ repr() of a dictionary }
function ReprOfDictionary(const Name: string; Dictionary: TObject): string;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ELSE} Windows, {$ENDIF} Variants, StringX;

{ the kinds of reference that one class stands for }
const
  RefKind = 0;
  ProxyKind = 1;
  MethodKind = 2;

type
  TDestruction = procedure(Obj: TObject);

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

{ an address as Python shows it }
function AddressText(P: Pointer): string;
begin
  Result := '0x' + LowerCase(IntToHex(PtrUInt(P), 1));
end;

{ an error in a callback has nobody to catch it: the hook or stderr gets it }
procedure WriteUnraisable(E: Exception);
var
  Name: string;
begin
  if Assigned(OnUnraisable) then
  begin
    OnUnraisable(E);
    Exit;
  end;
  { Python's name of the exception where it has one }
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName;
  WriteLn(StdErr, 'Exception ignored:');
  WriteLn(StdErr, Name, ': ', E.Message);
end;

{ ---- pointers to links ---- }

{ the lowest four bits of an address are always 0, so they are left out }
function BucketOf(Key: Pointer; Size: Integer): Integer;
begin
  { Size is a power of 2 }
  Result := (PtrUInt(Key) shr 4 xor PtrUInt(Key) shr 12) and
    PtrUInt(Size - 1);
end;

{ the link of a pointer, or nil }
function TPointerTable.Find(Key: Pointer): PLink;
begin
  Result := nil;
  if Buckets = nil then
    Exit;
  Result := Buckets[BucketOf(Key, Length(Buckets))];
  while (Result <> nil) and (Result^.Key <> Key) do
    Result := Result^.Next;
end;

{ a new link; the caller has made sure that the pointer has none }
function TPointerTable.Add(Key: Pointer): PLink;
var
  Old: array of PLink;
  I, J: Integer;
  P: PLink;
begin
  { as many links as buckets: double the buckets and spread the links again }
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
  { all fields start empty }
  New(Result);
  FillChar(Result^, SizeOf(Result^), 0);
  Result^.Key := Key;
  { at the front of its bucket }
  J := BucketOf(Key, Length(Buckets));
  Result^.Next := Buckets[J];
  Buckets[J] := Result;
  Inc(Count);
end;

{ before points to the pointer that leads to the link, so that the first }
procedure TPointerTable.Remove(Key: Pointer);
{ link of a bucket is no special case }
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

{ frees all links, not what they lead to }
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
  { the class is known, for this routine is only called through its table }
  EnterCriticalSection(Lock);
  P := Classes.Find(Obj.ClassType);
  Original := P^.Original;
  LeaveCriticalSection(Lock);
  { the method of the class itself goes first, then the callbacks }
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
  { the field of the method table that holds BeforeDestruction }
  Slot := @PVmt(C)^.vBeforeDestruction;
  {$IFDEF UNIX}
  { the table lies in memory that is read only: allow writing to its page, }
  Size := c_getpagesize;
  { or to two pages when the field crosses the border }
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
  { each class is changed once, at its first weak reference }
  if Classes.Find(C) <> nil then
    Exit;
  P := Classes.Add(C);
  { keep the method that was there, then put Destruction in its place }
  P^.Original := TDestruction(PVmt(C)^.vBeforeDestruction);
  SetDestruction(C, @Destruction);
end;

{ gives all classes their own method back, at the end of the program }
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

{ the interface methods, written out here because the count is also }
function TWeakReference.QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref
  { used by Revive }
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
  { the last strong reference has gone }
  if Result = 0 then
    Destroy;
end;

function TWeakReference.Revive: Boolean;
begin
  { a count that was 0 means that the object is being destroyed }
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
  { already unlinked, or its object is dead }
  if R.FObj = nil then
    Exit;
  { take it out of the list of the references to its object }
  if R.FPrev <> nil then
    R.FPrev.FNext := R.FNext
  else
  begin
    { it was the first one, which the table points to }
    P := Objects.Find(R.FObj);
    P^.Head := R.FNext;
    { no references are left: the object needs no entry }
    if P^.Head = nil then
      Objects.Remove(R.FObj);
  end;
  if R.FNext <> nil then
    R.FNext.FPrev := R.FPrev;
  R.FObj := nil;
  R.FPrev := nil;
  R.FNext := nil;
end;

{ a reference that goes before its object must leave the list }
destructor TWeakReference.Destroy;
begin
  EnterCriticalSection(Lock);
  Unlink(Self);
  LeaveCriticalSection(Lock);
  inherited Destroy;
end;

{ the object, or nil when it is dead }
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

{ the hash of the object, kept so that a dead key can still be found }
function TWeakReference.HashCode: PtrInt;
begin
  if FHasHash then
    Exit(FHash);
  { as Python, where a proxy can't be a key }
  if FKind = ProxyKind then
    raise EPyTypeError.Create('unhashable type: ''weakref.ProxyType''');
  { too late: the hash was never asked for while the object lived }
  if FObj = nil then
    raise EPyTypeError.Create('weak object has gone away');
  FHash := FObj.GetHashCode;
  FHasHash := True;
  Result := FHash;
end;

{ live references are equal when their objects are, dead ones only to }
function TWeakReference.EqualTo(const Other: IWeakRef): Boolean;
{ themselves }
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
  { one is dead: only the same reference is equal }
  if (A = nil) or (B = nil) then
    Exit((Other as TObject) = Self);
  Result := (A = B) or A.Equals(B);
  Ref := Other as TWeakReference;
  { references to methods must also name the same method }
  if Result and (FKind = MethodKind) and (Ref.FKind = MethodKind) then
    Result := Ref.FCode = FCode;
end;

{ the text of repr, with addresses and the name of the class }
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

{ the object of a proxy; an error when it is dead }
function TWeakReference.Target: TObject;
begin
  Result := FObj;
  if Result = nil then
    raise EPyReferenceError.Create(
      'weakly-referenced object no longer exists');
end;

{ str of the referent, which is not its Repr here }
function TWeakReference.Text: string;
begin
  Result := Target.ToString;
end;

function TWeakReference.EqualToObject(Obj: TObject): Boolean;
var
  Mine: TObject;
begin
  { a reference that is no proxy equals only references }
  if FKind <> ProxyKind then
    Exit(False);
  Mine := Target;
  Result := (Mine = Obj) or Mine.Equals(Obj);
end;

{ what getattr says of a name that is not there }
procedure NoAttribute(Obj: TObject; const Name: string);
begin
  raise EPyAttributeError.Create('''' + Obj.ClassName + ''' object has no ' +
    'attribute ''' + Name + '''');
end;

function TWeakReference.GetMember(const Name: string): Variant;
var
  Obj: TObject;
  Info: PPropInfo;
begin
  Obj := Target;
  Info := TypInfo.GetPropInfo(Obj, Name);
  if Info = nil then
    NoAttribute(Obj, Name);
  if Info^.GetProc = nil then
    raise EPyAttributeError.Create('unreadable attribute');
  Result := Variants.GetPropValue(Obj, Info, False);
end;

procedure TWeakReference.SetMember(const Name: string; const Value: Variant);
var
  Obj: TObject;
  Info: PPropInfo;
begin
  Obj := Target;
  Info := TypInfo.GetPropInfo(Obj, Name);
  if Info = nil then
    NoAttribute(Obj, Name);
  if Info^.SetProc = nil then
    raise EPyAttributeError.Create('property ''' + Name + ''' of ''' +
      Obj.ClassName + ''' object has no setter');
  Variants.SetPropValue(Obj, Info, Value);
end;

function TWeakReference.MethodNamed(const Name: string): TMethod;
begin
  Result.Data := Target;
  Result.Code := TObject(Result.Data).MethodAddress(Name);
  if Result.Code = nil then
    NoAttribute(TObject(Result.Data), Name);
end;

{ the method, or an empty one when its object is dead }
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
  { empty the fields first, so that the callback can't be called twice }
  M := FMethodCallback;
  P := FProcCallback;
  FMethodCallback := nil;
  FProcCallback := nil;
  try
    if Assigned(M) then
      M(Self)
    else if Assigned(P) then
      P(Self);
  { an error in a callback must not stop the destruction }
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
  { the plain reference is always first, the plain proxy after it }
  if (Head <> nil) and (Head.FKind = RefKind) and not Head.HasCallback and
    (Head.ClassType = TWeakReference) then
  begin
    Ref := Head;
    Head := Head.FNext;
  end;
  if (Head <> nil) and (Head.FKind = ProxyKind) and not Head.HasCallback then
    Proxy := Head;
end;

{ holds a strong reference, for the caller }
function NewReference(Obj: TObject; Kind: Integer;
  MethodCallback: TWeakRefMethod; ProcCallback: TWeakRefProc;
  AClass: TWeakReferenceClass = nil): TWeakReference;
var
  P: PLink;
  Ref, Proxy, Before: TWeakReference;
  Plain: Boolean;
begin
  if Obj = nil then
    raise EPyTypeError.Create(
      'cannot create weak reference to ''NoneType'' object');
  if AClass = nil then
    AClass := TWeakReference;
  { without a callback one reference serves all callers }
  Plain := (AClass = TWeakReference) and (Kind <> MethodKind) and
    not Assigned(MethodCallback) and not Assigned(ProcCallback);
  EnterCriticalSection(Lock);
  try
    { make sure that the death of the object will be noticed }
    Watch(Obj.ClassType);
    P := Objects.Find(Obj);
    if P = nil then
      P := Objects.Add(Obj);
    GetBasicRefs(P^.Head, Ref, Proxy);
    { We can re-use an existing reference. }
    { a reference that is just being destroyed can't be taken again }
    if Plain then
    begin
      Result := Ref;
      if Kind = ProxyKind then
        Result := Proxy;
      if (Result <> nil) and Result.Revive then
        Exit;
    end;
    { make a new one, with the strong reference for the caller }
    Result := AClass.Create;
    Result.FRefCount := 1;
    Result.FObj := Obj;
    Result.FKind := Kind;
    Result.FMethodCallback := MethodCallback;
    Result.FProcCallback := ProcCallback;
    { where it goes: a plain one first, a plain proxy second, and those with }
    if Plain and (Kind = RefKind) then
      { a callback right after these, so that the newest is called first }
      Before := nil
    else if Plain then
      Before := Ref
    else
    begin
      Before := Proxy;
      if Before = nil then
        Before := Ref;
    end;
    { link it in after Before, or at the head of the list }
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
  { the interface variable has its own reference now }
  Result := R;
  R._Release;
end;

{ the public routines differ only in kind and callback }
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

function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, nil, nil, AClass));
end;

function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject;
  Callback: TWeakRefMethod): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, Callback, nil, AClass));
end;

function NewWeakRef(AClass: TWeakReferenceClass; Obj: TObject;
  Callback: TWeakRefProc): IWeakRef;
begin
  Result := AsRef(NewReference(Obj, RefKind, nil, Callback, AClass));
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

{ a weak reference to a method: the object is weak, the code is kept }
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
  { the method can be set later, for such references are never shared }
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

{ getweakrefs: all references to the object, in their order }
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
      { leave out one that another thread is destroying }
      if R.Revive then
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        { the array holds it now, so the reference of Revive goes back }
        Result[N] := R;
        R._Release;
      end;
      R := R.FNext;
    end;
  end;
  LeaveCriticalSection(Lock);
end;

{ getweakrefcount: just the length of the list }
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

{ takes all references off the object without calling anything back; }
function ForgetWeakRefs(Obj: TObject): TWeakRefArray;
{ the caller gets them to do that }
var
  I: Integer;
begin
  Result := nil;
  { a quick way out for programs without weak references }
  if Objects.Count = 0 then
    Exit;
  EnterCriticalSection(Lock);
  Result := GetWeakRefs(Obj);
  for I := 0 to High(Result) do
    Unlink(Result[I] as TWeakReference);
  LeaveCriticalSection(Lock);
end;

{ the same for one reference }
procedure ForgetWeakRef(const Ref: IWeakRef);
begin
  EnterCriticalSection(Lock);
  Unlink(Ref as TWeakReference);
  LeaveCriticalSection(Lock);
end;

{ calls the callback of a reference that was forgotten }
procedure CallForgotten(const Ref: IWeakRef);
begin
  (Ref as TWeakReference).Notify;
end;

{ the object dies: all references are dead before the first callback runs }
procedure ClearWeakRefs(Obj: TObject);
var
  Refs: TWeakRefArray;
  I: Integer;
begin
  Refs := ForgetWeakRefs(Obj);
  for I := 0 to High(Refs) do
    CallForgotten(Refs[I]);
end;

{ ---- a proxy of a known class ---- }

class function TWeakProxyOf.Create(Referent: T): TWeakProxyOf;
begin
  Result.FProxy := WeakProxyTo(Referent);
end;

function TWeakProxyOf.Obj: T;
begin
  Result := T(FProxy.Target);
end;

{ ---- the table of the containers ---- }

class function TWeakValues.Same(const A, B: T): Boolean;
type
  TComparer = specialize TEqualityComparer<T>;
var
  X, Y: TObject;
begin
  if PTypeInfo(TypeInfo(T))^.Kind <> tkClass then
    Exit(TComparer.Default.Equals(A, B));
  X := TObject((@A)^);
  Y := TObject((@B)^);
  Result := (X = Y) or (X <> nil) and X.Equals(Y);
end;

function ReprOfDictionary(const Name: string; Dictionary: TObject): string;
begin
  Result := '<' + Name + ' at ' + AddressText(Dictionary) + '>';
end;

{ closes the holes and makes the table fit for more entries }
procedure TWeakTable.Rebuild;
var
  I, J, N, Size: Integer;
begin
  { without the holes, unless a loop has a position in it }
  if FIterating = 0 then
  begin
    { N is the next free place, never behind I }
    N := 0;
    for I := 0 to FUsed - 1 do
      if FEntries[I].InUse then
      begin
        if N < I then
        begin
          FEntries[N] := FEntries[I];
          FEntries[I] := Default(TEntry);
          { whoever keeps the place of an entry is told the new one }
          Moved(N);
        end;
        Inc(N);
      end;
    FUsed := N;
  end;
  { the index has at least twice as many places as entries }
  Size := 8;
  while Size < (FUsed + 1) * 2 do
    Size := Size * 2;
  SetLength(FEntries, Size div 2);
  SetLength(FIndex, Size);
  { -1 marks a free place in the index }
  for I := 0 to Size - 1 do
    FIndex[I] := -1;
  for I := 0 to FUsed - 1 do
    { enter each one by its hash; a taken place leads to the next one }
    if FEntries[I].InUse then
    begin
      J := FEntries[I].Hash and (Size - 1);
      while FIndex[J] <> -1 do
        J := (J + 1) and (Size - 1);
      FIndex[J] := I;
    end;
end;

{ the place in the index of the key, or the free one where it would go }
function TWeakTable.Place(Hash: PtrInt; const Key: K): Integer;
var
  I: Integer;
begin
  Result := Hash and (Length(FIndex) - 1);
  repeat
    I := FIndex[Result];
    { a hole matches no key, but the search goes on past it }
    if (I = -1) or FEntries[I].InUse and (FEntries[I].Hash = Hash) and
      SameKey(FEntries[I].Key, Key) then
      Exit;
    Result := (Result + 1) and (Length(FIndex) - 1);
  until False;
end;

{ the entry of the key, or -1 }
function TWeakTable.Find(const Key: K): Integer;
var
  Hash: PtrInt;
begin
  Hash := HashOf(Key);
  { bring high bits down, for only the low ones choose the place }
  Hash := Hash xor (Hash shr 16);
  Result := -1;
  { an empty table may have no index yet }
  if FCount > 0 then
    Result := FIndex[Place(Hash, Key)];
end;

{ sets the value of a key, new or old; returns its entry }
function TWeakTable.Store(const Key: K; const Value: V): Integer;
var
  Hash: PtrInt;
  J: Integer;
begin
  Hash := HashOf(Key);
  Hash := Hash xor (Hash shr 16);
  { all entries are used, holes included }
  if FUsed >= Length(FEntries) then
    Rebuild;
  J := Place(Hash, Key);
  Result := FIndex[J];
  { the key is there: only the value changes, as in a dict }
  if Result >= 0 then
  begin
    FEntries[Result].Value := Value;
    Exit;
  end;
  { a new entry goes to the end, which keeps the order of insertion }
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

{ one by one, since each release can call other code }
procedure TWeakTable.Clear;
var
  I: Integer;
begin
  for I := 0 to FUsed - 1 do
    if FEntries[I].InUse then
      Drop(I);
end;

{ the first entry in use from Entry on, or -1 }
function TWeakTable.Next(Entry: Integer): Integer;
begin
  while (Entry < FUsed) and not FEntries[Entry].InUse do
    Inc(Entry);
  Result := Entry;
  if Entry >= FUsed then
    Result := -1;
end;

{ the last entry in use, or -1 }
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

{ nothing to do here; the table of weak values needs it }
procedure TWeakTable.Moved(Entry: Integer);
begin
  if Entry < 0 then
    Exit;
end;

procedure TWeakTable.RaiseKeyError(const Key: K);
begin
  raise EPyKeyError.Create(ReprOf(Key));
end;

{ while a loop runs, the entries must stay where they are }
procedure TWeakTable.BeginLoop;
begin
  Inc(FIterating);
end;

procedure TWeakTable.EndLoop;
begin
  Dec(FIterating);
end;

{ in this table the keys are the weak references }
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

{ the callback of a dying key: its hash was kept, so it can be found }
procedure TWeakKeyTable.Remove(const Ref: IWeakRef);
var
  I: Integer;
begin
  I := Self.Find(Ref);
  if I >= 0 then
    Self.Drop(I);
end;

{ moves Entry to the next one whose object lives }
function TWeakKeyTable.NextAlive(var Entry: Integer; out Obj: TObject):
  Boolean;
begin
  Obj := nil;
  Entry := Self.Next(Entry);
  while Entry >= 0 do
  begin
    { a key may be dead and not yet removed }
    Obj := Self.KeyOf(Entry).Call;
    if Obj <> nil then
      Exit(True);
    Entry := Self.Next(Entry + 1);
  end;
  Result := False;
end;

{ in this table the values are the weak references; keys use the hash }
function TWeakValueTable.HashOf(const Key: K): PtrInt;
{ and comparison of their type }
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

{ repr of a key of a simple type, for the text of a KeyError }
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

{ the reference carries the number of its entry in its tag }
procedure TWeakValueTable.Moved(Entry: Integer);
begin
  Self.ValueOf(Entry).Tag := Entry;
end;

{ the callback of a dying value: the tag tells its entry at once }
procedure TWeakValueTable.Remove(const Ref: IWeakRef);
begin
  { the entry may hold another value by now }
  if Self.ValueOf(Ref.Tag) = Ref then
    Self.Drop(Ref.Tag);
end;

{ moves Entry to the next one whose value lives }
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

{ the loop variable starts before the first entry }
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

{ dead keys are passed over }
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

{ a copy of another dictionary }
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

{ nil has no weak reference, so it is never a key }
function TWeakKeyDictionary.Contains(Key: TObject): Boolean;
begin
  Result := (Key <> nil) and (FTable.Find(WeakRefTo(Key)) >= 0);
end;

{ the lookup that the others are built on }
function TWeakKeyDictionary.TryGet(Key: TObject; out Value: V): Boolean;
var
  I: Integer;
begin
  Value := Default(V);
  { a plain reference is enough to find the one with the callback }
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

{ the callback takes the entry out when the key dies }
procedure TWeakKeyDictionary.SetItem(Key: TObject; const Value: V);
begin
  FTable.Store(WeakRefTo(Key, @FTable.Remove), Value);
end;

procedure TWeakKeyDictionary.Delete(Key: TObject);
begin
  Pop(Key);
end;

{ the first form raises KeyError when the key is missing }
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

{ the newest entry, as dict.popitem }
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
  { one whose key has died is dropped and the next one tried }
  until Result <> nil;
end;

{ the value of the key, stored first when it is missing }
function TWeakKeyDictionary.SetDefault(Key: TObject; const ADefault: V): V;
begin
  if not TryGet(Key, Result) then
  begin
    SetItem(Key, ADefault);
    Result := ADefault;
  end;
end;

{ adds all living entries of the other one }
procedure TWeakKeyDictionary.Update(Other: TWeakKeyDictionary);
var
  I: Integer;
  Obj: TObject;
begin
  { nothing to do, and the loop would meet its own changes }
  if Other = Self then
    Exit;
  I := 0;
  while Other.FTable.NextAlive(I, Obj) do
  begin
    SetItem(Obj, Other.FTable.ValueOf(I));
    Inc(I);
  end;
end;

procedure TWeakKeyDictionary.Update(const Other: array of TPair);
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    SetItem(Other[I].Key, Other[I].Value);
end;

function TWeakKeyDictionary.Merged(Other: TWeakKeyDictionary):
  TWeakKeyDictionary;
begin
  Result := Copy;
  Result.Update(Other);
end;

function TWeakKeyDictionary.DeepCopy(CopyValue: TCopyValue):
  TWeakKeyDictionary;
var
  Pair: TPair;
begin
  Result := TWeakKeyDictionary.Create;
  try
    for Pair in Pairs do
      Result.SetItem(Pair.Key, CopyValue(Pair.Value));
  except
    Result.Free;
    raise;
  end;
end;

function TWeakKeyDictionary.DeepCopy(CopyValue: TCopyValueMethod):
  TWeakKeyDictionary;
var
  Pair: TPair;
begin
  Result := TWeakKeyDictionary.Create;
  try
    for Pair in Pairs do
      Result.SetItem(Pair.Key, CopyValue(Pair.Value));
  except
    Result.Free;
    raise;
  end;
end;

{ Mapping.__eq__ }
function TWeakKeyDictionary.SameAs(Other: TWeakKeyDictionary): Boolean;
type
  TSame = specialize TWeakValues<V>;
var
  Mine: TPairs;
  Theirs: V;
  I: Integer;
begin
  Mine := Pairs;
  Result := (Other <> nil) and (Length(Mine) = Length(Other.Pairs));
  if Result then
    for I := 0 to High(Mine) do
      if not Other.TryGet(Mine[I].Key, Theirs) or
        not TSame.Same(Mine[I].Value, Theirs) then
        Exit(False);
end;

function TWeakKeyDictionary.Repr: string;
begin
  Result := ReprOfDictionary('WeakKeyDictionary', Self);
end;

{ the living keys with their values }
function TWeakKeyDictionary.Pairs: TPairs;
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
    Result[N].Key := Obj;
    Result[N].Value := FTable.ValueOf(I);
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

procedure TWeakKeyDictionary.Clear;
begin
  FTable.Clear;
end;

function TWeakKeyDictionary.Copy: TWeakKeyDictionary;
begin
  Result := TWeakKeyDictionary.Create(Self);
end;

{ the living keys; an array, so that the caller can change the dictionary }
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
  { dead ones were passed over }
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

{ the references themselves, dead ones included }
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

{ a key counts only while its value lives }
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

{ a dead value counts as missing }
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

{ the callback takes the entry out when the value dies }
procedure TWeakValueDictionary.SetItem(const Key: K; Value: TObject);
var
  I: Integer;
begin
  I := FTable.Store(Key, WeakRefTo(Value, @FTable.Remove));
  { the reference must know its entry }
  FTable.Moved(I);
end;

{ unlike the others this one also finds a dead value }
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

{ with a default, a missing key is no error }
function TWeakValueDictionary.Pop(const Key: K; ADefault: TObject): TObject;
var
  I: Integer;
begin
  Result := Get(Key, ADefault);
  I := FTable.Find(Key);
  if I >= 0 then
    FTable.Drop(I);
end;

{ the newest entry whose value lives }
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

procedure TWeakValueDictionary.Update(const Other: array of TPair);
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    SetItem(Other[I].Key, Other[I].Value);
end;

function TWeakValueDictionary.Merged(Other: TWeakValueDictionary):
  TWeakValueDictionary;
begin
  Result := Copy;
  Result.Update(Other);
end;

function TWeakValueDictionary.DeepCopy(CopyKey: TCopyKey):
  TWeakValueDictionary;
var
  Pair: TPair;
begin
  Result := TWeakValueDictionary.Create;
  try
    for Pair in Pairs do
      Result.SetItem(CopyKey(Pair.Key), Pair.Value);
  except
    Result.Free;
    raise;
  end;
end;

function TWeakValueDictionary.DeepCopy(CopyKey: TCopyKeyMethod):
  TWeakValueDictionary;
var
  Pair: TPair;
begin
  Result := TWeakValueDictionary.Create;
  try
    for Pair in Pairs do
      Result.SetItem(CopyKey(Pair.Key), Pair.Value);
  except
    Result.Free;
    raise;
  end;
end;

{ Mapping.__eq__ }
function TWeakValueDictionary.SameAs(Other: TWeakValueDictionary): Boolean;
var
  Mine: TPairs;
  Theirs: TObject;
  I: Integer;
begin
  Mine := Pairs;
  Result := (Other <> nil) and (Length(Mine) = Length(Other.Pairs));
  if Result then
    for I := 0 to High(Mine) do
    begin
      Theirs := Other.Get(Mine[I].Key);
      if (Theirs <> Mine[I].Value) and ((Theirs = nil) or
        not Mine[I].Value.Equals(Theirs)) then
        Exit(False);
    end;
end;

function TWeakValueDictionary.Repr: string;
begin
  Result := ReprOfDictionary('WeakValueDictionary', Self);
end;

{ the keys of living values, with these }
function TWeakValueDictionary.Pairs: TPairs;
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
    Result[N].Key := FTable.KeyOf(I);
    Result[N].Value := Obj;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

procedure TWeakValueDictionary.Clear;
begin
  FTable.Clear;
end;

function TWeakValueDictionary.Copy: TWeakValueDictionary;
begin
  Result := TWeakValueDictionary.Create(Self);
end;

{ the keys of living values }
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

{ the references themselves, dead ones included }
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

{ the set is a table of weak keys whose values mean nothing }
procedure TWeakSet.Add(Item: TObject);
begin
  FTable.Store(WeakRefTo(Item, @FTable.Remove), True);
end;

procedure TWeakSet.Clear;
begin
  FTable.Clear;
end;

{ any element; here the oldest one that lives }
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

{ KeyError when it is missing; Discard does not mind }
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

{ from a list of the living elements }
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
  { what stays are the elements of Other, as in the C code, which matters
    for equal objects }
  Both := Intersection(Other);
  try
    Clear;
    for Item in Both.ToArray do
      Add(Item);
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

{ the operations below leave the set as it is and return a new one }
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

{ every element of this set must be in Other }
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

{ every element of Other must be in this set }
function TWeakSet.IsSuperset(const Other: array of TObject): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    if not Contains(Other[I]) then
      Exit(False);
  Result := True;
end;

{ an element more than once in Other counts once }
function TWeakSet.IsProperSubset(const Other: array of TObject): Boolean;
var
  Others: TWeakSet;
begin
  Others := TWeakSet.Create(Other);
  try
    Result := (Count < Others.Count) and IsSubset(Other);
  finally
    Others.Free;
  end;
end;

function TWeakSet.IsProperSuperset(const Other: array of TObject): Boolean;
var
  Others: TWeakSet;
begin
  Others := TWeakSet.Create(Other);
  try
    Result := (Count > Others.Count) and IsSuperset(Other);
  finally
    Others.Free;
  end;
end;

{ no element of Other is in this set }
function TWeakSet.IsDisjoint(const Other: array of TObject): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Other) do
    if Contains(Other[I]) then
      Exit(False);
  Result := True;
end;

{ the same number, and one within the other }
function TWeakSet.SameAs(Other: TWeakSet): Boolean;
begin
  Result := (Count = Other.Count) and IsSubset(Other.ToArray);
end;

{ the text of the underlying set of references }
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

{ a finalizer: it lives in the registry until it is called or detached }
function NewFinalizer(Obj: TObject; Method: TFinalizeMethod;
  Proc: TFinalizeProc; Data: Pointer): IFinalizer;
var
  F: TFinalizerObject;
  I, N: Integer;
begin
  F := TFinalizerObject.Create;
  Result := F;
  { not in the registry yet }
  F.FIndex := -1;
  F.FInfo.Obj := Obj;
  F.FInfo.Method := Method;
  F.FInfo.Proc := Proc;
  F.FInfo.Data := Data;
  F.FAtExit := True;
  { the death of the object calls Died }
  F.FRef := WeakRefTo(Obj, @F.Died);
  EnterCriticalSection(Lock);
  try
    { the array is full: close the holes, then make room }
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
    { enter it at the end; the registry now holds a reference }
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
    { the hole keeps the order of the others }
    Registry[FIndex] := nil;
  FIndex := -1;
  LeaveCriticalSection(Lock);
  { may free this object, so nothing may come after it }
  Self_ := nil;
end;

{ the callback of the weak reference }
procedure TFinalizerObject.Died(const Ref: IWeakRef);
begin
  if Ref <> nil then
    Call;
end;

{ calls the function, unless that was done before }
function TFinalizerObject.Call: Boolean;
var
  Kept: IFinalizer;
begin
  { stay alive during the call, after the registry has let go }
  Kept := Self;
  { Unregister says yes to one caller only, so it runs once }
  Result := Kept.Alive and Unregister and not ShutDown;
  if not Result then
    Exit;
  if Assigned(FInfo.Method) then
    FInfo.Method(FInfo.Data)
  else if Assigned(FInfo.Proc) then
    FInfo.Proc(FInfo.Data);
end;

{ the object and the function, while both are there }
function TFinalizerObject.Peek(out Info: TFinalizeInfo): Boolean;
begin
  Info := Default(TFinalizeInfo);
  Result := Alive and (FRef.Call <> nil);
  if Result then
    Info := FInfo;
end;

{ the same, and the finalizer is dead afterwards }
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

{ it is alive while it stands in the registry }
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

{ the text of repr }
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

{ at the end of the program: calls those still alive, the newest first }
procedure FinalizeAtExit;
var
  I: Integer;
  F: IFinalizer;
begin
  repeat
    { new ones may come from what is called }
    { search from the end each time }
    I := RegistryUsed - 1;
    while (I >= 0) and ((Registry[I] = nil) or not Registry[I].AtExit) do
      Dec(I);
    if I < 0 then
      Break;
    F := Registry[I];
    try
      F.Call;
    { the others still get their turn }
    except
      on E: Exception do
        WriteUnraisable(E);
    end;
  until False;
  F := nil;
  { from here on nothing is called any more }
  ShutDown := True;
end;

initialization
  InitCriticalSection(Lock);
finalization
  { the finalizers go first, while everything else still works }
  FinalizeAtExit;
  Registry := nil;
  { objects that are freed later must not come here any more }
  UnwatchAll;
  Objects.Free;
  Classes.Free;
  DoneCriticalSection(Lock);
end.
