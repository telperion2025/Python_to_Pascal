unit Gc;

{ Gc - Pascal port of CPython 3.12's gc: Modules/gcmodule.c, and of
  Objects/object.c and typeobject.c what an object does when its last
  reference goes.

    type
      TNode = class(TGcObject)
        Next: IUnknown;
      end;

    A.Next := B; B.Next := A;        a cycle
    A := nil; B := nil;              nobody has it any more
    GcCollect;                       2: both were freed

  Interfaces are counted references, so that cycles of them are never freed.
  This is the collector of CPython for them. It finds the same objects, in
  the same order, and in the same generations.

  - The collector sees the objects of TGcObject and its descendants, which
    takes the place of TInterfacedObject. They are tracked from the
    beginning of the constructor.
  - tp_traverse and tp_clear come from the compiler's table of the fields
    that need finalization. Fields, records, static arrays and dynamic
    arrays are followed to interfaces and to variants with an interface. An
    object that keeps references elsewhere overrides Traverse and GcClear.
  - What is not seen keeps an object alive and never frees one that is in
    use: an interface to a TGcObject inside any other object, or in a
    dynamic array that more than one variable shares. So a cycle through
    these is not found. References that do not count, such as a variable of
    a class type, are not seen either: an object that was never assigned to
    an interface is taken to be in use, but one of a cycle that only such a
    variable knows is garbage.
  - __del__ is Del. It is called once, before the destructor, when the last
    reference goes or when the collector has found the object. It can bring
    the object back by assigning it to an interface that lives on. Free
    calls it too, but then the object cannot come back.
  - The collector sets the references of garbage to nil, and the destructors
    run after that.
  - tp_del, which makes a cycle uncollectable, is the function
    GcUncollectable, which returns False unless a class overrides it.
  - Automatic collection runs when an object is created, as in Python, but
    only as long as the program has no second thread, because there is no
    global interpreter lock. GcAutoWithThreads permits it nevertheless.
    During a collection no other thread may use objects that are tracked.
  - Weak references of the unit Weakref to garbage are cleared before
    anything else, and their callbacks are called unless they are garbage
    too. They are counted as garbage as in Python, but not listed.
  - An object that dies while more than 50 others are dying waits until
    these are gone (the trashcan of CPython), so that a long list does not
    overflow the stack.
  - What Python writes to sys.stderr goes to GcDebugWrite. Exceptions in Del
    and in callbacks go to OnUnraisable of Weakref.
  - At the end of the program there is a last collection; Python's warning
    about uncollectable objects is not there.
  - get_objects and the like return pointers that are not counted.

  Exceptions: ValueError with Python's texts; EGcError when an object is
  freed that interfaces still have. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, TypInfo, PyErrors, Weakref;

const
  GC_NUM_GENERATIONS = 3;

  { flags of GcSetDebug: print collection statistics, print collectable
    objects, print uncollectable objects, save all garbage in GcGarbage }
  GC_DEBUG_STATS = 1;
  GC_DEBUG_COLLECTABLE = 2;
  GC_DEBUG_UNCOLLECTABLE = 4;
  GC_DEBUG_SAVEALL = 32;
  GC_DEBUG_LEAK = GC_DEBUG_COLLECTABLE or GC_DEBUG_UNCOLLECTABLE or
    GC_DEBUG_SAVEALL;

type
  { Free of an object that interfaces have }
  EGcError = class(Exception);

  TGcObject = class;

  { visitproc }
  TGcVisit = procedure(const Ref: IUnknown) of object;

  { PyGC_Head }
  PGcHead = ^TGcHead;
  TGcHead = record
    Next, Prev: PGcHead;             { both nil: not tracked }
    Owner: TGcObject;
    Refs: PtrInt;
    Finalized, Collecting, Unreachable: Boolean;
  end;

  TGcObject = class(TObject, IUnknown)
  private
    FRefCount: LongInt;
    FGc: TGcHead;
    FConstructed, FDying: Boolean;
    function HasDel: Boolean;
    function CallDel: Boolean;
    procedure ClearFields;
    procedure Deallocate;
    procedure Bury;
  protected
    function QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref {$ELSE} const
      {$ENDIF} IId: TGuid; out Obj): LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _AddRef: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    function _Release: LongInt;
      {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
    { __del__ }
    procedure Del; virtual;
    { tp_traverse: calls Visit with every counted reference that the object
      has, exactly once for each }
    procedure Traverse(Visit: TGcVisit); virtual;
    { tp_clear: gives up those references }
    procedure GcClear; virtual;
    { True: the collector leaves a cycle with the object alone, and puts it
      in GcGarbage }
    function GcUncollectable: Boolean; virtual;
  public
    class function NewInstance: TObject; override;
    procedure FreeInstance; override;
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;
    property RefCount: LongInt read FRefCount;
  end;

  TGcObjects = array of TObject;
  TGcReferences = array of IUnknown;
  TGcTriple = array[0..GC_NUM_GENERATIONS - 1] of Integer;

  TGcStats = record
    Collections, Collected, Uncollectable: PtrInt;
  end;
  TGcStatsArray = array[0..GC_NUM_GENERATIONS - 1] of TGcStats;

  { Phase is 'start' or 'stop' }
  TGcInfo = record
    Generation: Integer;
    Collected, Uncollectable: PtrInt;
  end;
  TGcCallback = procedure(const Phase: string; const Info: TGcInfo)
    of object;
  TGcCallbacks = array of TGcCallback;

  TGcWrite = procedure(const Text: string);

var
  { objects which the collector found to be unreachable but could not free }
  GcGarbage: TGcReferences = nil;
  { called before and after a collection; may be changed }
  GcCallbacks: TGcCallbacks = nil;
  { gets what the debug flags print; nil: the standard error stream }
  GcDebugWrite: TGcWrite = nil;
  { automatic collection also in a program with several threads }
  GcAutoWithThreads: Boolean = False;

{ Enable automatic garbage collection. }
procedure GcEnable;
{ Disable automatic garbage collection. }
procedure GcDisable;
{ Returns true if automatic garbage collection is enabled. }
function GcIsEnabled: Boolean;
{ Run the garbage collector: the generations up to Generation. The number of
  unreachable objects is returned. ValueError if the generation number is
  invalid. }
function GcCollect(Generation: Integer = 2): PtrInt;
{ the current collection counts }
function GcGetCount: TGcTriple;
{ Sets the collection thresholds. Setting threshold0 to zero disables
  collection. }
procedure GcSetThreshold(Threshold0: Integer);
procedure GcSetThreshold(Threshold0, Threshold1: Integer); overload;
procedure GcSetThreshold(Threshold0, Threshold1, Threshold2: Integer);
  overload;
function GcGetThreshold: TGcTriple;
procedure GcSetDebug(Flags: Integer);
function GcGetDebug: Integer;
{ one record for each generation }
function GcGetStats: TGcStatsArray;
{ the objects tracked by the collector in a generation; -1: in all }
function GcGetObjects(Generation: PtrInt = -1): TGcObjects;
{ the tracked objects that directly refer to any of Objs }
function GcGetReferrers(const Objs: array of TObject): TGcObjects;
{ the objects that Objs directly refer to }
function GcGetReferents(const Objs: array of TObject): TGcObjects;
{ whether the object is tracked by the garbage collector }
function GcIsTracked(Obj: TObject): Boolean;
{ whether the garbage collector has already finalized the object }
function GcIsFinalized(Obj: TObject): Boolean;
{ PyObject_GC_Track and PyObject_GC_UnTrack; an object without references
  need not be tracked }
procedure GcTrack(Obj: TGcObject);
procedure GcUntrack(Obj: TGcObject);
{ Freeze all current tracked objects and ignore them for future
  collections. }
procedure GcFreeze;
{ Unfreeze all objects in the permanent generation. }
procedure GcUnfreeze;
function GcGetFreezeCount: PtrInt;

procedure GcAddCallback(Callback: TGcCallback);
{ ValueError when it is not there }
procedure GcRemoveCallback(Callback: TGcCallback);

implementation

const
  { _PyTrash_UNWIND_LEVEL }
  TrashLevel = 50;

type
  TGeneration = record
    Head: TGcHead;
    Threshold, Count: Integer;
  end;

  TWeakSeen = record
    Obj: TObject;                    { of the weak reference }
    Ref: Pointer;                    { IWeakRef, not counted }
    Seen, Count: LongInt;
  end;

  { the visitors with what they need }
  TVisitor = class
  public
    Target: PGcHead;
    Found: TGcObjects;
    FoundCount: Integer;
    Objs: TGcObjects;
    Hit: Boolean;
    Weak: array of TWeakSeen;
    WeakCount: Integer;
    procedure Decref(const Ref: IUnknown);
    procedure Reachable(const Ref: IUnknown);
    procedure Move(const Ref: IUnknown);
    procedure Referrers(const Ref: IUnknown);
    procedure Referents(const Ref: IUnknown);
    procedure WeakRefs(const Ref: IUnknown);
  end;

var
  Generations: array[0..GC_NUM_GENERATIONS - 1] of TGeneration;
  Permanent: TGcHead;
  Stats: TGcStatsArray;
  Enabled: Boolean = True;
  Collecting: Boolean = False;
  Debug: Integer = 0;
  LongLivedTotal: PtrInt = 0;
  LongLivedPending: PtrInt = 0;
  { of the lists; not held while code of the user runs }
  Lock: TRTLCriticalSection;

threadvar
  TrashNesting: Integer;
  TrashLater: PGcHead;

{ ---- the lists ---- }

procedure ListInit(List: PGcHead);
begin
  { a ring: the head points to itself when there is nothing else }
  List^.Next := List;
  List^.Prev := List;
end;

function ListIsEmpty(List: PGcHead): Boolean;
begin
  Result := List^.Next = List;
end;

procedure ListAppend(Node, List: PGcHead);
begin
  { the place before the head is the end }
  Node^.Prev := List^.Prev;
  Node^.Next := List;
  List^.Prev^.Next := Node;
  List^.Prev := Node;
end;

{ Remove node from the list it's currently in; it is no longer tracked }
procedure ListRemove(Node: PGcHead);
begin
  Node^.Prev^.Next := Node^.Next;
  Node^.Next^.Prev := Node^.Prev;
  { nil tells that it is in no list }
  Node^.Next := nil;
  Node^.Prev := nil;
end;

procedure ListMove(Node, List: PGcHead);
begin
  ListRemove(Node);
  ListAppend(Node, List);
end;

{ append list From onto list Into; From becomes an empty list }
procedure ListMerge(From, Into: PGcHead);
begin
  { hook the first and the last one of the other ring in }
  if not ListIsEmpty(From) then
  begin
    Into^.Prev^.Next := From^.Next;
    From^.Next^.Prev := Into^.Prev;
    Into^.Prev := From^.Prev;
    Into^.Prev^.Next := Into;
  end;
  ListInit(From);
end;

function ListSize(List: PGcHead): PtrInt;
var
  Node: PGcHead;
begin
  Result := 0;
  Node := List^.Next;
  while Node <> List do
  begin
    Inc(Result);
    Node := Node^.Next;
  end;
end;

procedure ListAppendObjects(List: PGcHead; var Objs: TGcObjects;
  var Count: Integer);
var
  Node: PGcHead;
begin
  Node := List^.Next;
  while Node <> List do
  begin
    { grow to double size, so that many objects stay cheap }
    if Count = Length(Objs) then
      SetLength(Objs, Count * 2 + 16);
    Objs[Count] := Node^.Owner;
    Inc(Count);
    Node := Node^.Next;
  end;
end;

{ ---- the references in an object ---- }

{ the object that an interface belongs to; nil if it is not of this compiler }
function ObjectOf(const Ref: IUnknown): TObject;
var
  P: Pointer;
begin
  P := nil;
  { an interface of the compiler can tell its object }
  if Ref.QueryInterface(IObjectInstance, P) <> S_OK then
    P := nil;
  Result := TObject(P);
end;

function GcObjectOf(const Ref: IUnknown): TGcObject;
var
  Obj: TObject;
begin
  Obj := ObjectOf(Ref);
  { other objects cannot be part of a cycle that is found here }
  if Obj is TGcObject then
    Result := TGcObject(Obj)
  else
    Result := nil;
end;

{ the data after the kind and the name of a type }
function DataOf(Info: PTypeInfo): Pointer;
begin
  Result := PByte(Info) + 2 + PByte(Info)[1];
  {$IFDEF FPC_REQUIRES_PROPER_ALIGNMENT}
  Result := Align(Result, SizeOf(QWord));
  {$ENDIF}
end;

procedure Walk(Data: Pointer; Info: PTypeInfo; Visit: TGcVisit); forward;

{ the managed fields of a record or of the part of an object that one class
  has; Info is what the compiler made for its initialization }
procedure WalkFields(Data: Pointer; Info: PTypeInfo; Visit: TGcVisit);
var
  Init: PRecInitData;
  Field: PInitManagedField;
  I: Integer;
begin
  Init := DataOf(Info);
  { newer compilers put a second table before this one }
  if Init^.Terminator <> nil then
    { the information about the record, whose first field is this }
    Init := DataOf(PTypeInfo(Init^.Terminator));
  Field := PInitManagedField(PByte(Init) + SizeOf(TRecInitData));
  { each field that holds something the compiler counts }
  for I := 1 to Init^.ManagedFieldCount do
  begin
    Walk(PByte(Data) + Field^.FldOffset, Field^.TypeRef, Visit);
    Inc(Field);
  end;
end;

{ calls Visit with the references in Data. Without Visit they are given up:
  first the place is cleared, then the reference released, because that can
  run any code. }
procedure Walk(Data: Pointer; Info: PTypeInfo; Visit: TGcVisit);
var
  Items: Pointer;
  Ref: IUnknown;
  Element: PTypeInfo;
  Arr: ^TArrayTypeData;
  Value: Variant;
  I, Size: SizeInt;
begin
  case Info^.Kind of
    tkInterface:
      { an interface, unless it is nil }
      if PPointer(Data)^ <> nil then
        if Assigned(Visit) then
          Visit(IUnknown(PPointer(Data)^))
        else
        begin
          { take it over without counting, so that it is released once }
          Pointer(Ref) := PPointer(Data)^;
          PPointer(Data)^ := nil;
          Ref := nil;
        end;
    tkVariant:
      { a variant can hold an interface too }
      if (PVarData(Data)^.VType = varUnknown) and
        (PVarData(Data)^.VUnknown <> nil) then
        if Assigned(Visit) then
          Visit(IUnknown(PVarData(Data)^.VUnknown))
        else
        begin
          TVarData(Value) := PVarData(Data)^;
          PVarData(Data)^.VType := varEmpty;
          { this releases the interface }
          Value := Unassigned;
        end;
    tkArray:
    begin
      Arr := DataOf(Info);
      Element := Arr^.ElType;
      { elements without references need no visit }
      if (Arr^.ElCount > 0) and (Element <> nil) then
      begin
        Size := Arr^.Size div Arr^.ElCount;
        for I := 0 to Arr^.ElCount - 1 do
          Walk(PByte(Data) + I * Size, Element, Visit);
      end;
    end;
    tkDynArray:
    { nil for an array without elements }
    begin
      Items := PPointer(Data)^;
      Element := GetTypeData(Info)^.ElType;
      { of a shared array nobody knows who has the references }
      if (Items <> nil) and (Element <> nil) and
        { the count of the array stands two places before the elements }
        (PPtrInt(Items)[-2] = 1) then
      begin
        Size := GetTypeData(Info)^.ElSize;
        for I := 0 to DynArraySize(Items) - 1 do
          Walk(PByte(Items) + I * Size, Element, Visit);
      end;
    end;
    tkRecord, tkObject: WalkFields(Data, Info, Visit);
  end;
end;

{ subtype_traverse, subtype_clear: the class of the object comes first }
procedure WalkObject(Obj: TGcObject; Visit: TGcVisit);
var
  C: TClass;
begin
  C := Obj.ClassType;
  while C <> TGcObject do
  begin
    { a class may have no field that counts }
    if PVmt(C)^.vInitTable <> nil then
      WalkFields(Obj, PVmt(C)^.vInitTable, Visit);
    C := C.ClassParent;
  end;
end;

{ ---- the visitors ---- }

{ visit_decref }
procedure TVisitor.Decref(const Ref: IUnknown);
var
  Obj: TGcObject;
begin
  Obj := GcObjectOf(Ref);
  { We're only interested in gc_refs for objects in the generation being
    collected }
  if (Obj <> nil) and Obj.FGc.Collecting then
    { one reference comes from within, so take it off }
    Dec(Obj.FGc.Refs);
end;

{ visit_reachable }
procedure TVisitor.Reachable(const Ref: IUnknown);
var
  Obj: TGcObject;
begin
  Obj := GcObjectOf(Ref);
  { Ignore objects in other generation. This also skips objects "to the
    left" of the current position in move_unreachable's scan of the 'young'
    list }
  if (Obj = nil) or not Obj.FGc.Collecting then
    Exit;
  if Obj.FGc.Unreachable then
  begin
    { This had gc_refs = 0 when move_unreachable got to it, but turns out
      it's reachable after all. Move it back to move_unreachable's 'young'
      list, and move_unreachable will eventually get to it again. }
    Obj.FGc.Unreachable := False;
    ListMove(@Obj.FGc, Target);
    Obj.FGc.Refs := 1;
  end
  else if Obj.FGc.Refs = 0 then
    { This is in move_unreachable's 'young' list, but the traversal hasn't
      yet gotten to it. }
    Obj.FGc.Refs := 1;
end;

{ visit_move }
procedure TVisitor.Move(const Ref: IUnknown);
var
  Obj: TGcObject;
begin
  Obj := GcObjectOf(Ref);
  { all that a finalizer can reach has to stay too }
  if (Obj <> nil) and Obj.FGc.Collecting then
  begin
    ListMove(@Obj.FGc, Target);
    Obj.FGc.Collecting := False;
  end;
end;

{ referrersvisit }
procedure TVisitor.Referrers(const Ref: IUnknown);
var
  Obj: TObject;
  I: Integer;
begin
  { one of the objects that the caller asks for }
  Obj := ObjectOf(Ref);
  if Obj <> nil then
    for I := 0 to High(Objs) do
      if Objs[I] = Obj then
        Hit := True;
end;

{ referentsvisit }
procedure TVisitor.Referents(const Ref: IUnknown);
var
  Obj: TObject;
begin
  Obj := ObjectOf(Ref);
  if Obj = nil then
    Exit;
  if FoundCount = Length(Found) then
    SetLength(Found, FoundCount * 2 + 4);
  Found[FoundCount] := Obj;
  Inc(FoundCount);
end;

{ notes the weak references }
procedure TVisitor.WeakRefs(const Ref: IUnknown);
var
  Obj: TObject;
  Weakly: IWeakRef;
begin
  Obj := ObjectOf(Ref);
  { only objects that are weak references are wanted }
  if (Obj = nil) or (Obj is TGcObject) or
    not Supports(Ref, IWeakRef, Weakly) then
    Exit;
  if WeakCount = Length(Weak) then
    SetLength(Weak, WeakCount * 2 + 16);
  { not counted, as it would change the numbers looked at }
  Weak[WeakCount].Obj := Obj;
  Weak[WeakCount].Ref := Pointer(Weakly);
  Weak[WeakCount].Seen := 1;
  { without Weakly }
  Weak[WeakCount].Count := Weakly._AddRef - 2;
  Weakly._Release;
  Inc(WeakCount);
end;

{ ---- the parts of a collection ---- }

procedure DebugWrite(const Text: string);
{ the caller may take the text }
begin
  if Assigned(GcDebugWrite) then
    GcDebugWrite(Text)
  else
    Write(StdErr, Text);
end;

procedure DebugCycle(const Msg: string; Obj: TGcObject);
begin
  DebugWrite('gc: ' + Msg + ' <' + Obj.ClassName + ' 0x' +
    LowerCase(IntToHex(PtrUInt(Obj), 1)) + '>' + LineEnding);
end;

procedure AppendGarbage(Obj: TGcObject);
begin
  SetLength(GcGarbage, Length(GcGarbage) + 1);
  { the list holds a reference, so the object stays alive }
  GcGarbage[High(GcGarbage)] := Obj as IUnknown;
end;

{ Set all gc_refs = ob_refcnt. After this, gc_refs is > 0 and Collecting is
  set for all objects in containers. }
procedure UpdateRefs(Containers: PGcHead);
var
  Node: PGcHead;
begin
  Node := Containers^.Next;
  while Node <> Containers do
  begin
    { as if all references came from outside }
    Node^.Refs := Node^.Owner.FRefCount;
    if Node^.Refs <= 0 then
      { no interface has it yet, so that a variable must have it }
      Node^.Refs := High(PtrInt) div 2;
    Node^.Collecting := True;
    Node := Node^.Next;
  end;
end;

{ Subtract internal references from gc_refs. The ones with gc_refs > 0 are
  directly reachable from outside containers, and so can't be collected. }
procedure SubtractRefs(Containers: PGcHead; Visitor: TVisitor);
var
  Node: PGcHead;
begin
  Node := Containers^.Next;
  while Node <> Containers do
  begin
    Node^.Owner.Traverse(@Visitor.Decref);
    Node := Node^.Next;
  end;
end;

{ Move the unreachable objects from young to unreachable. After this, no
  object in young is Collecting, and those in unreachable are. }
procedure MoveUnreachable(Young, Unreachable: PGcHead; Visitor: TVisitor);
var
  Node, Next: PGcHead;
begin
  Visitor.Target := Young;
  Node := Young^.Next;
  while Node <> Young do
  begin
    if Node^.Refs <> 0 then
    begin
      { Node is definitely reachable from outside the original 'young'. Mark
        it as such, and traverse its pointers to find any other objects that
        may be directly reachable from it. The call to Traverse may append
        objects to young. }
      Node^.Owner.Traverse(@Visitor.Reachable);
      Node^.Collecting := False;
      Next := Node^.Next;
    end
    else
    begin
      { This *may* be unreachable. To make progress, assume it is. Reachable
        will eventually move it back into young if it is not. }
      Next := Node^.Next;
      ListMove(Node, Unreachable);
      Node^.Unreachable := True;
    end;
    Node := Next;
  end;
end;

{ Deduce which objects among "base" are unreachable from outside the list
  and move them to 'unreachable'. }
procedure DeduceUnreachable(Base, Unreachable: PGcHead);
var
  Visitor: TVisitor;
begin
  Visitor := TVisitor.Create;
  try
    UpdateRefs(Base);
    SubtractRefs(Base, Visitor);
    ListInit(Unreachable);
    MoveUnreachable(Base, Unreachable, Visitor);
  finally
    Visitor.Free;
  end;
end;

{ Move the objects in unreachable that are uncollectable, and what is
  reachable from them, into Finalizers; clears the Unreachable of all }
procedure MoveLegacyFinalizers(Unreachable, Finalizers: PGcHead);
var
  Node, Next: PGcHead;
  Visitor: TVisitor;
begin
  Node := Unreachable^.Next;
  while Node <> Unreachable do
  begin
    Node^.Unreachable := False;
    Next := Node^.Next;
    if Node^.Owner.GcUncollectable then
    begin
      Node^.Collecting := False;
      ListMove(Node, Finalizers);
    end;
    Node := Next;
  end;
  if ListIsEmpty(Finalizers) then
    Exit;
  Visitor := TVisitor.Create;
  try
    Visitor.Target := Finalizers;
    Node := Finalizers^.Next;
    while Node <> Finalizers do
    begin
      { Note that the finalizers list may grow during this. }
      Node^.Owner.Traverse(@Visitor.Move);
      Node := Node^.Next;
    end;
  finally
    Visitor.Free;
  end;
end;

procedure SortWeak(Visitor: TVisitor; Left, Right: Integer);
var
  I, J: Integer;
  Middle: PtrUInt;
  T: TWeakSeen;
begin
  while Left < Right do
  { the usual quick sort, by address }
  begin
    I := Left;
    J := Right;
    Middle := PtrUInt(Visitor.Weak[(Left + Right) div 2].Obj);
    repeat
      while PtrUInt(Visitor.Weak[I].Obj) < Middle do
        Inc(I);
      while PtrUInt(Visitor.Weak[J].Obj) > Middle do
        Dec(J);
      if I <= J then
      begin
        T := Visitor.Weak[I];
        Visitor.Weak[I] := Visitor.Weak[J];
        Visitor.Weak[J] := T;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    SortWeak(Visitor, Left, J);
    Left := I;
  end;
end;

{ leaves in Weak the weak references that only objects of List have, in the
  order of their addresses. In CPython they are objects of the list. }
procedure FindWeakGarbage(List: PGcHead; Visitor: TVisitor);
var
  Node: PGcHead;
  I, N: Integer;
begin
  { begin with an empty list }
  Visitor.WeakCount := 0;
  Node := List^.Next;
  while Node <> List do
  begin
    { one entry for each reference to a weak reference }
    Node^.Owner.Traverse(@Visitor.WeakRefs);
    Node := Node^.Next;
  end;
  if Visitor.WeakCount = 0 then
    Exit;
  SortWeak(Visitor, 0, Visitor.WeakCount - 1);
  { put entries for the same one together and count them }
  N := 0;
  for I := 1 to Visitor.WeakCount - 1 do
    if Visitor.Weak[I].Obj = Visitor.Weak[N].Obj then
      Inc(Visitor.Weak[N].Seen)
    else
    begin
      Inc(N);
      Visitor.Weak[N] := Visitor.Weak[I];
    end;
  Visitor.WeakCount := 0;
  for I := 0 to N do
    { all references come from objects of the list, so it is trash too }
    if Visitor.Weak[I].Seen >= Visitor.Weak[I].Count then
    begin
      Visitor.Weak[Visitor.WeakCount] := Visitor.Weak[I];
      Inc(Visitor.WeakCount);
    end;
end;

function IsWeakGarbage(Visitor: TVisitor; const Ref: IWeakRef): Boolean;
var
  Obj: TObject;
  Low, High, I: Integer;
begin
  Obj := ObjectOf(Ref);
  Low := 0;
  High := Visitor.WeakCount - 1;
  { half the part that is left, as the entries are sorted }
  while Low <= High do
  begin
    I := (Low + High) div 2;
    if Visitor.Weak[I].Obj = Obj then
      Exit(True);
    if PtrUInt(Visitor.Weak[I].Obj) < PtrUInt(Obj) then
      Low := I + 1
    else
      High := I - 1;
  end;
  Result := False;
end;

{ Clear all weakrefs to unreachable objects, and if such a weakref has a
  callback, invoke it if necessary. Returns how many weak references are
  gone with that. }
function HandleWeakRefs(Unreachable: PGcHead): PtrInt;
var
  Node: PGcHead;
  Visitor: TVisitor;
  Refs, ToCall: TWeakRefArray;
  I, Count: Integer;
begin
  Result := 0;
  ToCall := nil;
  Count := 0;
  Visitor := TVisitor.Create;
  try
    FindWeakGarbage(Unreachable, Visitor);
    { A weakref inside the unreachable set must be cleared, or else its
      callback could see objects that were cleared }
    for I := 0 to Visitor.WeakCount - 1 do
      ForgetWeakRef(IWeakRef(Visitor.Weak[I].Ref));
    { We cannot invoke any callbacks until all weakrefs to unreachable
      objects are cleared, lest the callback resurrect an unreachable object
      via a still-active weakref. }
    Node := Unreachable^.Next;
    while Node <> Unreachable do
    begin
      Refs := ForgetWeakRefs(Node^.Owner);
      for I := 0 to High(Refs) do
        { it may be that the weakref is trash too, and then there's no need
          to call it, and it would not be safe }
        if Refs[I].HasCallback and not IsWeakGarbage(Visitor, Refs[I]) then
        begin
          if Count = Length(ToCall) then
            SetLength(ToCall, Count * 2 + 8);
          ToCall[Count] := Refs[I];
          Inc(Count);
        end;
      Node := Node^.Next;
    end;
    Refs := nil;
  finally
    Visitor.Free;
  end;
  { the callbacks run without the lock }
  { they can't reference unreachable objects }
  for I := 0 to Count - 1 do
  begin
    CallForgotten(ToCall[I]);
    ToCall[I]._AddRef;
    { only this list still has it }
    if ToCall[I]._Release = 1 then
      Inc(Result);
    ToCall[I] := nil;
  end;
end;

{ Run first-time finalizers (if any) on all the objects in collectable. Note
  that this may remove some (or even all) of the objects from the list, due
  to refcounts falling to 0. }
procedure FinalizeGarbage(Collectable: PGcHead);
var
  Seen: TGcHead;
  Node: PGcHead;
  Obj: TGcObject;
begin
  ListInit(@Seen);
  while not ListIsEmpty(Collectable) do
  begin
    Node := Collectable^.Next;
    Obj := Node^.Owner;
    ListMove(Node, @Seen);
    if not Node^.Finalized and Obj.HasDel then
    { the object must stay while its finalizer runs }
    begin
      Obj._AddRef;
      Obj.CallDel;
      Obj._Release;
    end;
  end;
  ListMerge(@Seen, Collectable);
end;

{ Handle objects that may have resurrected after a call to
  'FinalizeGarbage', moving them to 'Old' and placing the rest on
  'StillUnreachable'. }
procedure HandleResurrectedObjects(Unreachable, StillUnreachable,
  Old: PGcHead);
var
  Node: PGcHead;
begin
  Node := Unreachable^.Next;
  while Node <> Unreachable do
  { look at them once more, as a finalizer may have saved some }
  begin
    Node^.Collecting := False;
    Node := Node^.Next;
  end;
  DeduceUnreachable(Unreachable, StillUnreachable);
  Node := StillUnreachable^.Next;
  while Node <> StillUnreachable do
  begin
    Node^.Unreachable := False;
    Node := Node^.Next;
  end;
  { what is reachable again goes back to the living ones }
  ListMerge(Unreachable, Old);
end;

{ Break reference cycles by clearing the containers involved. This is tricky
  business as the lists can be changing and we don't know which objects may
  be freed. }
procedure DeleteGarbage(Collectable, Old: PGcHead);
var
  Node: PGcHead;
  Obj: TGcObject;
begin
  while not ListIsEmpty(Collectable) do
  begin
    Node := Collectable^.Next;
    Obj := Node^.Owner;
    { for a look at the trash, nothing is freed }
    if Debug and GC_DEBUG_SAVEALL <> 0 then
      AppendGarbage(Obj)
    else
    { it must stay while its fields are given up }
    begin
      Obj._AddRef;
      try
        Obj.GcClear;
      except
        on E: Exception do
          WriteUnraisable(E);
      end;
      Obj._Release;
    end;
    if Collectable^.Next = Node then
    begin
      { object is still alive, move it, it may die later }
      Node^.Collecting := False;
      ListMove(Node, Old);
    end;
  end;
end;

procedure ShowStatsEachGeneration;
var
  Text: string;
  I: Integer;
begin
  Text := 'gc: objects in each generation:';
  for I := 0 to GC_NUM_GENERATIONS - 1 do
    Text := Text + ' ' + IntToStr(ListSize(@Generations[I].Head));
  DebugWrite(Text + LineEnding + 'gc: objects in permanent generation: ' +
    IntToStr(ListSize(@Permanent)) + LineEnding);
end;

function ElapsedText(Seconds: Double): string;
var
  Settings: TFormatSettings;
begin
  Settings := DefaultFormatSettings;
  { with a dot, whatever the country of the user }
  Settings.DecimalSeparator := '.';
  Result := FloatToStrF(Seconds, ffFixed, 18, 4, Settings);
end;

{ This is the main function. Read this to understand how the collection
  process works. }
function CollectMain(Generation: Integer; out Collected,
  Uncollectable: PtrInt): PtrInt;
var
  Unreachable, Finalizers, FinalUnreachable: TGcHead;
  Young, Old, Node: PGcHead;
  Visitor: TVisitor;
  T1: QWord;
  I: Integer;
  M, N: PtrInt;
begin
  M := 0;
  N := 0;
  T1 := 0;
  if Debug and GC_DEBUG_STATS <> 0 then
  begin
    DebugWrite('gc: collecting generation ' + IntToStr(Generation) + '...' +
      LineEnding);
    ShowStatsEachGeneration;
    T1 := GetTickCount64;
  end;

  EnterCriticalSection(Lock);
  try
    { update collection and allocation counters }
    if Generation + 1 < GC_NUM_GENERATIONS then
      Inc(Generations[Generation + 1].Count);
    for I := 0 to Generation do
      Generations[I].Count := 0;
    { merge younger generations with one we are currently collecting }
    for I := 0 to Generation - 1 do
      ListMerge(@Generations[I].Head, @Generations[Generation].Head);
    { handy references }
    Young := @Generations[Generation].Head;
    if Generation < GC_NUM_GENERATIONS - 1 then
      Old := @Generations[Generation + 1].Head
    else
      Old := Young;
    DeduceUnreachable(Young, @Unreachable);
    { Move reachable objects to next generation. }
    if Young <> Old then
    begin
      if Generation = GC_NUM_GENERATIONS - 2 then
        Inc(LongLivedPending, ListSize(Young));
      ListMerge(Young, Old);
    end
    else
    begin
      LongLivedPending := 0;
      LongLivedTotal := ListSize(Young);
    end;
    { All objects in unreachable are trash, but objects reachable from those
      that say so can't safely be deleted. }
    ListInit(@Finalizers);
    MoveLegacyFinalizers(@Unreachable, @Finalizers);
  finally
    LeaveCriticalSection(Lock);
  end;

  { Print debugging information. }
  if Debug and GC_DEBUG_COLLECTABLE <> 0 then
  begin
    Node := Unreachable.Next;
    while Node <> @Unreachable do
    begin
      DebugCycle('collectable', Node^.Owner);
      Node := Node^.Next;
    end;
  end;

  { Clear weakrefs and invoke callbacks as necessary. }
  Inc(M, HandleWeakRefs(@Unreachable));
  { Call Del on objects which have one. }
  FinalizeGarbage(@Unreachable);
  { Handle any objects that may have resurrected after the call to
    'FinalizeGarbage' and continue the collection with the objects that are
    still unreachable }
  EnterCriticalSection(Lock);
  try
    HandleResurrectedObjects(@Unreachable, @FinalUnreachable, Old);
  finally
    LeaveCriticalSection(Lock);
  end;

  { Call GcClear on objects in the FinalUnreachable set. This will cause the
    reference cycles to be broken. It may also cause some objects in
    finalizers to be freed. }
  Inc(M, ListSize(@FinalUnreachable));
  Visitor := TVisitor.Create;
  try
    FindWeakGarbage(@FinalUnreachable, Visitor);
    Inc(M, Visitor.WeakCount);
  finally
    Visitor.Free;
  end;
  DeleteGarbage(@FinalUnreachable, Old);

  { Collect statistics on uncollectable objects found and print debugging
    information. }
  Node := Finalizers.Next;
  while Node <> @Finalizers do
  begin
    Inc(N);
    if Debug and GC_DEBUG_UNCOLLECTABLE <> 0 then
      DebugCycle('uncollectable', Node^.Owner);
    Node := Node^.Next;
  end;
  if Debug and GC_DEBUG_STATS <> 0 then
    { the time counts milliseconds only }
    DebugWrite('gc: done, ' + IntToStr(N + M) + ' unreachable, ' +
      IntToStr(N) + ' uncollectable, ' +
      ElapsedText((GetTickCount64 - T1) / 1000) + 's elapsed' + LineEnding);

  { Append instances in the uncollectable set to the reachable list of
    garbage. The programmer has to deal with this if they insist on creating
    this type of structure. }
  Node := Finalizers.Next;
  while Node <> @Finalizers do
  begin
    if (Debug and GC_DEBUG_SAVEALL <> 0) or Node^.Owner.GcUncollectable then
      AppendGarbage(Node^.Owner);
    Node := Node^.Next;
  end;
  EnterCriticalSection(Lock);
  ListMerge(@Finalizers, Old);
  LeaveCriticalSection(Lock);

  Collected := M;
  Uncollectable := N;
  Inc(Stats[Generation].Collections);
  Inc(Stats[Generation].Collected, M);
  Inc(Stats[Generation].Uncollectable, N);
  Result := N + M;
end;

procedure InvokeCallbacks(const Phase: string; Generation: Integer;
  Collected, Uncollectable: PtrInt);
var
  Info: TGcInfo;
  Callback: TGcCallback;
  I: Integer;
begin
  Info.Generation := Generation;
  { the same record for all of them }
  Info.Collected := Collected;
  Info.Uncollectable := Uncollectable;
  I := 0;
  { it may change }
  while I < Length(GcCallbacks) do
  begin
    { a copy, as the callback may take itself out }
    Callback := GcCallbacks[I];
    try
      Callback(Phase, Info);
    except
      on E: Exception do
        WriteUnraisable(E);
    end;
    Inc(I);
  end;
end;

{ Perform garbage collection of a generation and invoke progress
  callbacks. }
function CollectWithCallback(Generation: Integer): PtrInt;
var
  Collected, Uncollectable: PtrInt;
begin
  InvokeCallbacks('start', Generation, 0, 0);
  Result := CollectMain(Generation, Collected, Uncollectable);
  InvokeCallbacks('stop', Generation, Collected, Uncollectable);
end;

procedure CollectGenerations;
var
  I: Integer;
begin
  { Find the oldest generation (highest numbered) where the count exceeds the
    threshold. Objects in that generation and generations younger than it
    will be collected. }
  for I := GC_NUM_GENERATIONS - 1 downto 0 do
    if Generations[I].Count > Generations[I].Threshold then
    begin
      { Avoid quadratic performance degradation in number of tracked objects:
        we only trigger a full collection if the ratio of long_lived_pending
        to long_lived_total is above 25%. }
      if (I = GC_NUM_GENERATIONS - 1) and
        (LongLivedPending < LongLivedTotal div 4) then
        Continue;
      CollectWithCallback(I);
      Break;
    end;
end;

{ False: a collection is running, or a thread has just started one }
function BeginCollecting: Boolean;
begin
  EnterCriticalSection(Lock);
  Result := not Collecting;
  Collecting := True;
  LeaveCriticalSection(Lock);
end;

{ ---- TGcObject ---- }

procedure Track(Node: PGcHead);
begin
  EnterCriticalSection(Lock);
  if Node^.Next = nil then
    ListAppend(Node, @Generations[0].Head);
  Node^.Collecting := False;
  Node^.Unreachable := False;
  LeaveCriticalSection(Lock);
end;

procedure Untrack(Node: PGcHead);
begin
  EnterCriticalSection(Lock);
  if Node^.Next <> nil then
    ListRemove(Node);
  Node^.Collecting := False;
  LeaveCriticalSection(Lock);
end;

class function TGcObject.NewInstance: TObject;
var
  Obj: TGcObject;
begin
  Result := inherited NewInstance;
  Obj := TGcObject(Result);
  { the reference of the one who makes it }
  Obj.FRefCount := 1;
  Obj.FGc.Owner := Obj;
  { _PyObject_GC_Link }
  EnterCriticalSection(Lock);
  Inc(Generations[0].Count);
  LeaveCriticalSection(Lock);
  Track(@Obj.FGc);
  { too many new objects: a good time to look for trash }
  if (Generations[0].Count > Generations[0].Threshold) and Enabled and
    (Generations[0].Threshold <> 0) and
    (GcAutoWithThreads or not IsMultiThread) and BeginCollecting then
    try
      CollectGenerations;
    finally
      Collecting := False;
    end;
end;

procedure TGcObject.AfterConstruction;
begin
  { all is made, so the counting belongs to the interfaces now }
  FConstructed := True;
  InterlockedDecrement(FRefCount);
end;

procedure TGcObject.FreeInstance;
begin
  Untrack(@FGc);
  { give up the fields while the lists no longer know the object }
  ClearFields;
  EnterCriticalSection(Lock);
  if Generations[0].Count > 0 then
    Dec(Generations[0].Count);
  { one new object less }
  LeaveCriticalSection(Lock);
  inherited FreeInstance;
end;

procedure TGcObject.BeforeDestruction;
begin
  { False if the constructor has failed }
  if FConstructed then
  begin
    { Free is only right when no interface has the object }
    if FRefCount <> 0 then
      raise EGcError.Create('TGcObject.Free: an interface still has ' +
        'the object');
    if HasDel then
      CallDel;
    { the method has stored a reference to the object }
    if FRefCount <> 0 then
      raise EGcError.Create('TGcObject.Free: Del has kept the ' +
        'object');
  end;
  FDying := True;
  Untrack(@FGc);
{ nobody may find it any more }
end;

function TGcObject.QueryInterface({$IFDEF FPC_HAS_CONSTREF} constref {$ELSE}
  const {$ENDIF} IId: TGuid; out Obj): LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  if GetInterface(IId, Obj) then
    Result := S_OK
  else
    Result := LongInt(E_NOINTERFACE);
end;

function TGcObject._AddRef: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  Result := InterlockedIncrement(FRefCount);
end;

function TGcObject._Release: LongInt;
  {$IFDEF WINDOWS} stdcall {$ELSE} cdecl {$ENDIF};
begin
  { the last reference is gone, so the object dies }
  Result := InterlockedDecrement(FRefCount);
  if (Result = 0) and not FDying then
    Deallocate;
end;

procedure TGcObject.Del;
begin
{ empty: a class below may put its last work here }
end;

procedure TGcObject.Traverse(Visit: TGcVisit);
begin
  WalkObject(Self, Visit);
end;

procedure TGcObject.GcClear;
begin
  ClearFields;
end;

procedure TGcObject.ClearFields;
begin
  { without a visitor the references are given up }
  WalkObject(Self, nil);
end;

function TGcObject.GcUncollectable: Boolean;
begin
  Result := False;
end;

{ tp_finalize is there }
function TGcObject.HasDel: Boolean;
var
  Mine: procedure of object;
begin
  Mine := @Del;
  { a class below has put its own method in this place }
  Result := TMethod(Mine).Code <> CodePointer(@TGcObject.Del);
end;

{ PyObject_CallFinalizerFromDealloc: whether the object is still dead }
function TGcObject.CallDel: Boolean;
begin
  { the method may use references to the object }
  InterlockedIncrement(FRefCount);
  if not FGc.Finalized then
  { it runs only once }
  begin
    FGc.Finalized := True;
    try
      Del;
    except
      on E: Exception do
        WriteUnraisable(E);
    end;
  end;
  Result := InterlockedDecrement(FRefCount) = 0;
end;

{ subtype_dealloc }
procedure TGcObject.Deallocate;
var
  Node: PGcHead;
begin
  Untrack(@FGc);
  { too many objects die within each other, so put this one aside }
  if TrashNesting >= TrashLevel then
  begin
    { _PyTrash_thread_deposit_object }
    FGc.Prev := TrashLater;
    TrashLater := @FGc;
    Exit;
  end;
  Inc(TrashNesting);
  try
    { this may lead to the end of other objects }
    Bury;
  finally
    Dec(TrashNesting);
    { back at the first one, so now those that were put aside }
    if (TrashNesting = 0) and (TrashLater <> nil) then
    begin
      { _PyTrash_thread_destroy_chain }
      Inc(TrashNesting);
      try
        while TrashLater <> nil do
        begin
          Node := TrashLater;
          TrashLater := Node^.Prev;
          Node^.Prev := nil;
          Node^.Owner.Deallocate;
        end;
      finally
        Dec(TrashNesting);
      end;
    end;
  end;
end;

procedure TGcObject.Bury;
begin
  if HasDel then
  begin
    { the method may keep the object, so it has to be in a list }
    Track(@FGc);
    if not CallDel then
      { resurrected }
      Exit;
    Untrack(@FGc);
  end;
  Destroy;
end;

{ ---- the functions of the module ---- }

procedure GcEnable;
begin
  Enabled := True;
end;

procedure GcDisable;
begin
  Enabled := False;
end;

function GcIsEnabled: Boolean;
begin
  Result := Enabled;
end;

function GcCollect(Generation: Integer): PtrInt;
begin
  if (Generation < 0) or (Generation >= GC_NUM_GENERATIONS) then
    raise EPyValueError.Create('invalid generation');
  { already collecting, don't do anything }
  { one collection at a time }
  if not BeginCollecting then
    Exit(0);
  try
    Result := CollectWithCallback(Generation);
  finally
    Collecting := False;
  end;
end;

function GcGetCount: TGcTriple;
var
  I: Integer;
begin
  { without the lock, as the numbers are only a hint }
  for I := 0 to GC_NUM_GENERATIONS - 1 do
    Result[I] := Generations[I].Count;
end;

procedure GcSetThreshold(Threshold0: Integer);
begin
  Generations[0].Threshold := Threshold0;
end;

procedure GcSetThreshold(Threshold0, Threshold1: Integer);
begin
  Generations[0].Threshold := Threshold0;
  Generations[1].Threshold := Threshold1;
end;

procedure GcSetThreshold(Threshold0, Threshold1, Threshold2: Integer);
begin
  Generations[0].Threshold := Threshold0;
  Generations[1].Threshold := Threshold1;
  Generations[2].Threshold := Threshold2;
end;

function GcGetThreshold: TGcTriple;
var
  I: Integer;
begin
  for I := 0 to GC_NUM_GENERATIONS - 1 do
    Result[I] := Generations[I].Threshold;
end;

procedure GcSetDebug(Flags: Integer);
begin
  Debug := Flags;
end;

function GcGetDebug: Integer;
begin
  Result := Debug;
end;

function GcGetStats: TGcStatsArray;
begin
  Result := Stats;
end;

function GcGetObjects(Generation: PtrInt): TGcObjects;
var
  I, Count: Integer;
begin
  Result := nil;
  Count := 0;
  if Generation >= GC_NUM_GENERATIONS then
    raise EPyValueError.Create('generation parameter must be less than ' +
      'the number of available generations (' +
      IntToStr(GC_NUM_GENERATIONS) + ')');
  if Generation < -1 then
    raise EPyValueError.Create('generation parameter cannot be negative');
  EnterCriticalSection(Lock);
  try
    { -1 stands for all generations }
    for I := 0 to GC_NUM_GENERATIONS - 1 do
      if (Generation = -1) or (Generation = I) then
        ListAppendObjects(@Generations[I].Head, Result, Count);
  finally
    LeaveCriticalSection(Lock);
  end;
  SetLength(Result, Count);
end;

function GcGetReferrers(const Objs: array of TObject): TGcObjects;
var
  Visitor: TVisitor;
  All: TGcObjects;
  I, Count: Integer;
begin
  Result := nil;
  Count := 0;
  { only objects that this unit knows can be found }
  All := GcGetObjects;
  Visitor := TVisitor.Create;
  try
    SetLength(Visitor.Objs, Length(Objs));
    for I := 0 to High(Objs) do
      Visitor.Objs[I] := Objs[I];
    { there cannot be more than these }
    SetLength(Result, Length(All));
    for I := 0 to High(All) do
    begin
      Visitor.Hit := False;
      TGcObject(All[I]).Traverse(@Visitor.Referrers);
      if Visitor.Hit then
      begin
        Result[Count] := All[I];
        Inc(Count);
      end;
    end;
  finally
    Visitor.Free;
  end;
  SetLength(Result, Count);
end;

function GcGetReferents(const Objs: array of TObject): TGcObjects;
var
  Visitor: TVisitor;
  I: Integer;
begin
  Visitor := TVisitor.Create;
  try
    for I := 0 to High(Objs) do
      { all other objects do not tell what they hold }
      if Objs[I] is TGcObject then
        TGcObject(Objs[I]).Traverse(@Visitor.Referents);
    Result := Visitor.Found;
    SetLength(Result, Visitor.FoundCount);
  finally
    Visitor.Free;
  end;
end;

function GcIsTracked(Obj: TObject): Boolean;
begin
  { it is in some list }
  Result := (Obj is TGcObject) and (TGcObject(Obj).FGc.Next <> nil);
end;

function GcIsFinalized(Obj: TObject): Boolean;
begin
  Result := (Obj is TGcObject) and TGcObject(Obj).FGc.Finalized;
end;

procedure GcTrack(Obj: TGcObject);
begin
  Track(@Obj.FGc);
end;

procedure GcUntrack(Obj: TGcObject);
begin
  Untrack(@Obj.FGc);
end;

procedure GcFreeze;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  { a frozen object is never looked at again }
  for I := 0 to GC_NUM_GENERATIONS - 1 do
  begin
    ListMerge(@Generations[I].Head, @Permanent);
    Generations[I].Count := 0;
  end;
  LeaveCriticalSection(Lock);
end;

procedure GcUnfreeze;
begin
  EnterCriticalSection(Lock);
  { back to the oldest generation }
  ListMerge(@Permanent, @Generations[GC_NUM_GENERATIONS - 1].Head);
  LeaveCriticalSection(Lock);
end;

function GcGetFreezeCount: PtrInt;
begin
  EnterCriticalSection(Lock);
  Result := ListSize(@Permanent);
  LeaveCriticalSection(Lock);
end;

procedure GcAddCallback(Callback: TGcCallback);
begin
  SetLength(GcCallbacks, Length(GcCallbacks) + 1);
  GcCallbacks[High(GcCallbacks)] := Callback;
end;

procedure GcRemoveCallback(Callback: TGcCallback);
var
  I, J: Integer;
begin
  for I := 0 to High(GcCallbacks) do
    { the same method of the same object }
    if (TMethod(GcCallbacks[I]).Code = TMethod(Callback).Code) and
      (TMethod(GcCallbacks[I]).Data = TMethod(Callback).Data) then
    begin
      for J := I to High(GcCallbacks) - 1 do
        GcCallbacks[J] := GcCallbacks[J + 1];
      SetLength(GcCallbacks, Length(GcCallbacks) - 1);
      Exit;
    end;
  raise EPyValueError.Create('list.remove(x): x not in list');
end;

{ _PyGC_Init }
procedure Init;
var
  I: Integer;
begin
  InitCriticalSection(Lock);
  for I := 0 to GC_NUM_GENERATIONS - 1 do
    ListInit(@Generations[I].Head);
  ListInit(@Permanent);
  { the numbers of CPython }
  GcSetThreshold(700, 10, 10);
end;

{ _PyGC_CollectNoFail, at the end of the program. The lists and the lock
  stay, because an object may still die later. }
procedure LastCollection;
var
  Collected, Uncollectable: PtrInt;
begin
  { no code of the user at the end }
  GcCallbacks := nil;
  if BeginCollecting then
    CollectMain(GC_NUM_GENERATIONS - 1, Collected, Uncollectable);
  { let go of all that was kept for a look }
  GcGarbage := nil;
  Enabled := False;
end;

initialization
  Init;
finalization
  LastCollection;
end.
