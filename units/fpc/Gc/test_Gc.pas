program test_Gc;

{ Tests for Gc, against what real CPython 3.12 answered to the same steps
  (src/gc_goldens.py), and of what only the port has: references in records,
  arrays and variants, objects that no interface has, Free, and threads. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  SysUtils, Variants, Classes, PyErrors, ServerKit, TestKit, Threading,
  Weakref, Gc;

type
  TNode = class(TGcObject)
  public
    { traversed in this order }
    A, B, C: IUnknown;
    Name: string;
    Ref: IWeakRef;
    constructor Create(const AName: string); virtual;
  end;
  TNodeClass = class of TNode;

  { prints in Del, with the name of A when it is there }
  TPrinter = class(TNode)
  protected
    procedure Del; override;
  end;

  { comes back when it dies, for the first time }
  TPhoenix = class(TNode)
  protected
    procedure Del; override;
  end;

  TBreaker = class(TNode)
  protected
    procedure Del; override;
  end;

  TFailing = class(TNode)
  protected
    procedure Del; override;
  end;

  TStubborn = class(TNode)
  protected
    function GcUncollectable: Boolean; override;
  end;

  { names with counted references, in the order of insertion }
  TNamed = record
    Name: string;
    Ref: IUnknown;
  end;
  TNames = array of TNamed;

  { a callback of a weak reference }
  TCallback = class
  public
    What, RefName: string;
    procedure Called(const Ref: IWeakRef);
  end;

  TCallbacks = class
  public
    Log: string;
    procedure Print(const Phase: string; const Info: TGcInfo);
    procedure Boom(const Phase: string; const Info: TGcInfo);
    procedure Remove(const Phase: string; const Info: TGcInfo);
    procedure Note(const Phase: string; const Info: TGcInfo);
  end;

{$I gc_goldens.inc}

var
  Objs, Refs: TNames;
  WeakCallbacks: TList;
  Phases: TCallbacks;
  Base: TGcStatsArray;
  HasBase: Boolean = False;
  BaseFrozen: PtrInt = 0;
  Printed: string = '';

{ ---- names ---- }

function IndexOf(const Names: TNames; const Name: string): Integer;
begin
  Result := High(Names);
  while (Result >= 0) and (Names[Result].Name <> Name) do
    Dec(Result);
end;

procedure Put(var Names: TNames; const Name: string; const Ref: IUnknown);
var
  I: Integer;
  Old: IUnknown;
begin
  I := IndexOf(Names, Name);
  if I < 0 then
  begin
    I := Length(Names);
    SetLength(Names, I + 1);
    Names[I].Name := Name;
  end;
  Old := Names[I].Ref;
  Names[I].Ref := Ref;
  Old := nil;
end;

procedure Remove(var Names: TNames; const Name: string);
var
  I, J: Integer;
  Old: IUnknown;
begin
  I := IndexOf(Names, Name);
  if I < 0 then
    raise EPyKeyError.Create('''' + Name + '''');
  Old := Names[I].Ref;
  for J := I to High(Names) - 1 do
    Names[J] := Names[J + 1];
  SetLength(Names, Length(Names) - 1);
  Old := nil;
end;

{ dict.clear }
procedure Clear(var Names: TNames);
var
  Old: TNames;
  I: Integer;
begin
  Old := Names;
  Names := nil;
  for I := 0 to High(Old) do
    Old[I].Ref := nil;
end;

function Find(const Name: string): TNode;
var
  I: Integer;
begin
  I := IndexOf(Objs, Name);
  if I < 0 then
    Exit(nil);
  Result := Objs[I].Ref as TNode;
end;

{ KeyError when it is not there }
function Get(const Name: string): TNode;
begin
  Result := Find(Name);
  if Result = nil then
    raise EPyKeyError.Create('''' + Name + '''');
end;

function NamesOf(const Items: TGcObjects): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
    if Items[I] is TNode then
      Result := Result + ' ' + TNode(Items[I]).Name;
  Delete(Result, 1, 1);
end;

{ ---- the kinds of nodes ---- }

constructor TNode.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
end;

procedure TPrinter.Del;
begin
  if A = nil then
    KitPrint('__del__ ' + Name + ' None')
  else
    KitPrint('__del__ ' + Name + ' ' + (A as TNode).Name);
end;

procedure TPhoenix.Del;
begin
  KitPrint('back ' + Name);
  Put(Objs, Name, Self);
end;

procedure TBreaker.Del;
begin
  A := nil;
  B := nil;
  C := nil;
  KitPrint('broken ' + Name);
end;

procedure TFailing.Del;
begin
  raise EPyValueError.Create('boom');
end;

function TStubborn.GcUncollectable: Boolean;
begin
  Result := True;
end;

function KindOf(const Name: string): TNodeClass;
begin
  case Name of
    'printer': Result := TPrinter;
    'phoenix': Result := TPhoenix;
    'breaker': Result := TBreaker;
    'failing': Result := TFailing;
    'stubborn': Result := TStubborn;
  else
    Result := TNode;
  end;
end;

{ ---- callbacks ---- }

procedure TCallback.Called(const Ref: IWeakRef);
begin
  KitPrint('callback ' + What + ' ' + KitBool(Ref.Call = nil));
  if What = 'drop' then
    Remove(Refs, RefName);
end;

procedure TCallbacks.Print(const Phase: string; const Info: TGcInfo);
begin
  KitPrint(Format('%s %d %d %d', [Phase, Info.Generation, Info.Collected,
    Info.Uncollectable]));
end;

procedure TCallbacks.Boom(const Phase: string; const Info: TGcInfo);
begin
  KitPrint('boom ' + Phase);
  if Info.Generation >= 0 then
    raise EPyValueError.Create('boom');
end;

procedure TCallbacks.Remove(const Phase: string; const Info: TGcInfo);
begin
  if Info.Generation >= 0 then
    KitPrint('remove ' + Phase);
  GcRemoveCallback(@Remove);
end;

procedure TCallbacks.Note(const Phase: string; const Info: TGcInfo);
begin
  Log := Log + Format(' %s %d %d', [Phase, Info.Generation,
    Info.Collected]);
end;

procedure PrintUnraisable(E: Exception);
begin
  KitPrint('unraisable ' + (E as EPyError).PyName + ': ' + E.Message);
end;

procedure PrintFinalize(Data: Pointer);
begin
  KitPrint('finalize ' + TCallback(Data).What);
end;

{ without addresses, times and the sizes of the generations }
procedure DebugPrint(const Text: string);
var
  S: string;
  I, J: Integer;
begin
  Printed := Printed + Text;
  I := Pos(LineEnding, Printed);
  while I > 0 do
  begin
    S := Copy(Printed, 1, I - 1);
    Delete(Printed, 1, I + Length(LineEnding) - 1);
    J := Pos(' 0x', S);
    if J > 0 then
    begin
      S := Copy(S, 1, J - 1) + '>';
      { the classes are not called T... in Python }
      J := Pos('<T', S);
      Delete(S, J + 1, 1);
    end;
    J := Pos('generation: ', S);
    if J > 0 then
      S := Copy(S, 1, J + 11) + '<size>';
    if Copy(S, Length(S) - 8, 9) = 's elapsed' then
    begin
      J := LastDelimiter(',', S);
      Check(S[Length(S) - 13] = '.', 'the time has four digits');
      S := Copy(S, 1, J + 1) + '<time> elapsed';
    end;
    KitPrint(S);
    I := Pos(LineEnding, Printed);
  end;
end;

{ ---- the verbs ---- }

procedure MakeNodes(const A: TStringArray);
var
  I, P: Integer;
  Name: string;
begin
  for I := 0 to High(A) do
  begin
    P := Pos(':', A[I] + ':');
    Name := Copy(A[I], 1, P - 1);
    Put(Objs, Name, KindOf(Copy(A[I], P + 1, MaxInt)).Create(Name));
  end;
end;

procedure SetLink(Node: TNode; Slot: Char; const Ref: IUnknown);
var
  Old: IUnknown;
begin
  case Slot of
    'a':
    begin
      Old := Node.A;
      Node.A := Ref;
    end;
    'b':
    begin
      Old := Node.B;
      Node.B := Ref;
    end;
  else
    Old := Node.C;
    Node.C := Ref;
  end;
  Old := nil;
end;

procedure MakeLinks(const A: TStringArray);
var
  I, P: Integer;
  Target: TNode;
begin
  for I := 0 to High(A) do
  begin
    { x.slot=y }
    P := Pos('.', A[I]);
    Target := Find(Copy(A[I], P + 3, MaxInt));
    if Target = nil then
      SetLink(Get(Copy(A[I], 1, P - 1)), A[I][P + 1], nil)
    else
      SetLink(Get(Copy(A[I], 1, P - 1)), A[I][P + 1], Target);
  end;
end;

function ObjectsOf(const A: TStringArray): TGcObjects;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := Get(A[I]);
end;

function GarbageText: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(GcGarbage) do
    Result := Result + ' ' + (GcGarbage[I] as TNode).Name;
  Delete(Result, 1, 1);
end;

{ list.clear, which begins at the end }
procedure ClearRefs(var List: TGcReferences);
var
  Old: TGcReferences;
  I: Integer;
begin
  Old := List;
  List := nil;
  for I := High(Old) downto 0 do
    Old[I] := nil;
end;

function ThresholdText(const A: TStringArray): string;
var
  T: TGcTriple;
begin
  case Length(A) of
    0: ;
    1: GcSetThreshold(StrToInt(A[0]));
    2: GcSetThreshold(StrToInt(A[0]), StrToInt(A[1]));
  else
    GcSetThreshold(StrToInt(A[0]), StrToInt(A[1]), StrToInt(A[2]));
  end;
  T := GcGetThreshold;
  Result := Format('%d %d %d', [T[0], T[1], T[2]]);
end;

{ since the last time }
function StatsText: string;
var
  Now: TGcStatsArray;
  I: Integer;
begin
  Now := GcGetStats;
  if not HasBase then
    Base := Now;
  HasBase := True;
  Result := '';
  for I := 0 to High(Now) do
    Result := Result + Format(' %d %d %d', [
      Now[I].Collections - Base[I].Collections,
      Now[I].Collected - Base[I].Collected,
      Now[I].Uncollectable - Base[I].Uncollectable]);
  Delete(Result, 1, 1);
  Base := Now;
end;

procedure SetCallbacks(const A: TStringArray);
var
  I: Integer;
begin
  GcCallbacks := nil;
  for I := 0 to High(A) do
    case A[I] of
      'log': GcAddCallback(@Phases.Print);
      'boom': GcAddCallback(@Phases.Boom);
      'remove': GcAddCallback(@Phases.Remove);
    end;
end;

procedure MakeWeak(const A: TStringArray);
var
  Callback: TCallback;
  Ref: IWeakRef;
begin
  if KitArg(A, 2) <> '' then
  begin
    Callback := TCallback.Create;
    Callback.What := A[2];
    Callback.RefName := A[0];
    WeakCallbacks.Add(Callback);
    Ref := WeakRefTo(Get(A[1]), @Callback.Called);
  end
  else
    Ref := WeakRefTo(Get(A[1]));
  if KitArg(A, 3) <> '' then
    Get(A[3]).Ref := Ref
  else
    Put(Refs, A[0], Ref);
end;

function CallText(const Name: string): string;
var
  Obj: TObject;
begin
  Obj := (Refs[IndexOf(Refs, Name)].Ref as IWeakRef).Call;
  if Obj = nil then
    Exit('None');
  Result := (Obj as TNode).Name;
end;

procedure MakeFinalizer(const A: TStringArray);
var
  Callback: TCallback;
begin
  Callback := TCallback.Create;
  Callback.What := A[1];
  WeakCallbacks.Add(Callback);
  Finalizer(Get(A[0]), @PrintFinalize, Callback);
end;

{ nodes, each with the next one }
procedure MakeChain(const A: TStringArray);
var
  Kind: TNodeClass;
  First, Last: IUnknown;
  Node, Previous: TNode;
  I: Integer;
begin
  Kind := KindOf(A[1]);
  Node := Kind.Create('n0');
  First := Node;
  for I := 1 to StrToInt(A[0]) - 1 do
  begin
    Previous := Node;
    Node := Kind.Create('n' + IntToStr(I));
    Previous.A := Node;
  end;
  Last := Node;
  if KitArg(A, 2) <> '' then
    (Last as TNode).A := First;
  Put(Objs, 'chain', First);
end;

{ a graph, some of whose nodes are kept }
procedure MakeRandom(const A: TStringArray);
var
  Nodes: TGcReferences;
  Kinds: TStringArray;
  X: Int64;
  I, From, Slot: Integer;
  Node: TNode;

  function Rnd(M: Integer): Integer;
  begin
    X := (X * 1103515245 + 12345) mod 2147483648;
    Result := (X shr 8) mod M;
  end;

begin
  X := StrToInt(A[2]);
  Kinds := KitArg(A, 3, 'node').Split([',']);
  Nodes := nil;
  SetLength(Nodes, StrToInt(A[0]));
  for I := 0 to High(Nodes) do
    Nodes[I] := KindOf(Kinds[I mod Length(Kinds)]).Create('n' +
      IntToStr(I));
  for I := 1 to StrToInt(A[1]) do
  begin
    { in the order in which Python evaluates it }
    From := Rnd(Length(Nodes));
    Slot := Rnd(3);
    SetLink(Nodes[From] as TNode, 'abc'[Slot + 1],
      Nodes[Rnd(Length(Nodes))]);
  end;
  for I := 1 to Length(Nodes) div 8 do
  begin
    Node := Nodes[Rnd(Length(Nodes))] as TNode;
    Put(Objs, Node.Name, Node);
  end;
  for I := High(Nodes) downto 0 do
    Nodes[I] := nil;
end;

{ creates nodes with automatic collection }
function AutoText(const A: TStringArray): string;
var
  Kept: TGcReferences;
  Old: TGcTriple;
  Node: TNode;
  Last: IUnknown;
  I: Integer;
begin
  Kept := nil;
  SetLength(Kept, StrToInt(A[0]));
  Old := GcGetThreshold;
  GcCollect;
  GcAddCallback(@Phases.Note);
  ThresholdText(Copy(A, 3, 3));
  GcCollect(0);
  GcCollect(0);
  GcCollect(0);
  Phases.Log := '';
  GcEnable;
  for I := 0 to High(Kept) do
  begin
    Node := TNode.Create('');
    Last := Node;
    if A[1] = '1' then
      Node.A := Last;
    if A[2] = '1' then
      Kept[I] := Last;
  end;
  GcDisable;
  GcCallbacks := nil;
  GcSetThreshold(Old[0], Old[1], Old[2]);
  Result := Phases.Log;
  Delete(Result, 1, 1);
end;

procedure CloseAll;
var
  All: TGcObjects;
  Nodes: TGcReferences;
  I: Integer;
begin
  GcSetDebug(0);
  GcCallbacks := nil;
  ClearRefs(GcGarbage);
  Clear(Refs);
  All := GcGetObjects;
  Nodes := nil;
  SetLength(Nodes, Length(All));
  for I := 0 to High(All) do
    Nodes[I] := All[I] as TNode;
  for I := 0 to High(Nodes) do
    with Nodes[I] as TNode do
    begin
      A := nil;
      B := nil;
      C := nil;
      Ref := nil;
    end;
  for I := High(Nodes) downto 0 do
    Nodes[I] := nil;
  while Length(Objs) > 0 do
    Clear(Objs);
  for I := 0 to WeakCallbacks.Count - 1 do
    TObject(WeakCallbacks[I]).Free;
  WeakCallbacks.Clear;
  GcCollect;
  ClearRefs(GcGarbage);
  HasBase := False;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  I: Integer;
begin
  Result := 'None';
  case Verb of
    '': CloseAll;
    'new': MakeNodes(A);
    'link': MakeLinks(A);
    'del':
      for I := 0 to High(A) do
        Remove(Objs, A[I]);
    'collect': Result := IntToStr(GcCollect(StrToInt(KitArg(A, 0, '2'))));
    'objects':
      Result := NamesOf(GcGetObjects(StrToInt(KitArg(A, 0, '-1'))));
    'alive':
    begin
      Result := '';
      for I := 0 to High(Objs) do
        Result := Result + ' ' + Objs[I].Name;
      Delete(Result, 1, 1);
    end;
    'referrers': Result := NamesOf(GcGetReferrers(ObjectsOf(A)));
    'referents': Result := NamesOf(GcGetReferents(ObjectsOf(A)));
    'tracked': Result := KitBool(GcIsTracked(Get(A[0])));
    'finalized': Result := KitBool(GcIsFinalized(Get(A[0])));
    'garbage': Result := GarbageText;
    'cleargarbage': ClearRefs(GcGarbage);
    'debug':
    begin
      if KitArg(A, 0) <> '' then
        GcSetDebug(StrToInt(A[0]));
      Result := IntToStr(GcGetDebug);
    end;
    'threshold': Result := ThresholdText(A);
    'enable':
    begin
      if KitArg(A, 0) = '1' then
        GcEnable
      else if KitArg(A, 0) = '0' then
        GcDisable;
      Result := KitBool(GcIsEnabled);
    end;
    'stats': Result := StatsText;
    'freeze':
    begin
      BaseFrozen := GcGetFreezeCount;
      GcFreeze;
      Result := KitBool(GcGetFreezeCount > BaseFrozen);
    end;
    'callbacks': SetCallbacks(A);
    'weak': MakeWeak(A);
    'call': Result := CallText(A[0]);
    'finalize': MakeFinalizer(A);
    'chain': MakeChain(A);
    'random': MakeRandom(A);
    'auto': Result := AutoText(A);
  else
    Result := 'unknown verb';
  end;
end;

{ ---- what only the port has ---- }

type
  TInner = record
    Text: string;
    Items: array of IUnknown;
    One: IUnknown;
  end;

  TWide = class(TNode)
  public
    Inner: TInner;
    Many: array of TInner;
    Fixed: array[0..2] of IUnknown;
    Value: Variant;
    Texts: array of string;
    destructor Destroy; override;
  end;

  { a reference that is not in a field }
  THolder = class(TNode)
  private
    FOther: Pointer;
  protected
    procedure Traverse(Visit: TGcVisit); override;
    procedure GcClear; override;
  public
    procedure Hold(const Other: IUnknown);
    destructor Destroy; override;
  end;

  TPlain = class(TInterfacedObject)
  public
    Ref: IUnknown;
  end;

  THalf = class(TNode)
  public
    constructor Create(const AName: string); override;
  end;

  TWorker = class
  public
    procedure Work;
  end;

var
  Destroyed: Integer = 0;

destructor TWide.Destroy;
begin
  InterlockedIncrement(Destroyed);
  inherited Destroy;
end;

procedure THolder.Traverse(Visit: TGcVisit);
begin
  inherited Traverse(Visit);
  if FOther <> nil then
    Visit(IUnknown(FOther));
end;

procedure THolder.GcClear;
var
  Old: IUnknown;
begin
  inherited GcClear;
  Pointer(Old) := FOther;
  FOther := nil;
  Old := nil;
end;

procedure THolder.Hold(const Other: IUnknown);
begin
  Other._AddRef;
  FOther := Pointer(Other);
end;

destructor THolder.Destroy;
begin
  GcClear;
  inherited Destroy;
end;

constructor THalf.Create(const AName: string);
begin
  inherited Create(AName);
  raise EPyValueError.Create(AName);
end;

{ two nodes; X has Y in the place Where, and Y has X }
procedure MakePair(Where: Integer);
var
  X, Y: TWide;
  RX, RY: IUnknown;
begin
  X := TWide.Create('x');
  Y := TWide.Create('y');
  RX := X;
  RY := Y;
  X.Texts := ['one', 'two'];
  X.Inner.Text := 'text';
  Y.A := X;
  case Where of
    0: X.C := RY;
    1: X.Inner.One := RY;
    2:
    begin
      SetLength(X.Inner.Items, 3);
      X.Inner.Items[1] := RY;
    end;
    3:
    begin
      SetLength(X.Many, 3);
      X.Many[1].One := RY;
    end;
    4:
    begin
      SetLength(X.Many, 2);
      X.Many[0].Text := 'text';
      SetLength(X.Many[1].Items, 1);
      X.Many[1].Items[0] := RY;
    end;
    5: X.Fixed[2] := RY;
    6: X.Value := RY;
  end;
  CheckStr(NamesOf(GcGetReferents([X])), 'y', 'referents ' +
    IntToStr(Where));
  CheckStr(NamesOf(GcGetReferrers([Y])), 'x', 'referrers ' +
    IntToStr(Where));
  CheckInt(GcCollect, 0, 'nothing to collect ' + IntToStr(Where));
end;

procedure TestPlaces;
var
  I: Integer;
begin
  for I := 0 to 6 do
  begin
    Destroyed := 0;
    MakePair(I);
    CheckInt(Length(GcGetObjects), 2, 'the pair ' + IntToStr(I));
    CheckInt(GcCollect, 2, 'collected ' + IntToStr(I));
    CheckInt(Destroyed, 2, 'destroyed ' + IntToStr(I));
    CheckInt(Length(GcGetObjects), 0, 'nothing left ' + IntToStr(I));
  end;
end;

procedure MakeHolders;
var
  X, Y: THolder;
  RX, RY: IUnknown;
begin
  X := THolder.Create('x');
  Y := THolder.Create('y');
  RX := X;
  RY := Y;
  X.Hold(RY);
  Y.Hold(RX);
end;

{ the cycle goes through an object that the collector does not know }
procedure MakePlain(out Plain: TPlain);
var
  X: TNode;
  RX: IUnknown;
begin
  X := TNode.Create('x');
  RX := X;
  Plain := TPlain.Create;
  X.A := Plain;
  Plain.Ref := RX;
end;

procedure MakeShared(out Items: TGcReferences);
var
  X: TWide;
  RX: IUnknown;
begin
  X := TWide.Create('x');
  RX := X;
  Items := [RX];
  X.Inner.Items := Items;
end;

procedure TestLimits;
var
  Plain: TPlain;
  Items: TGcReferences;
  Node: TNode;
  Old: IUnknown;
begin
  MakeHolders;
  CheckInt(GcCollect, 2, 'Traverse and GcClear');

  MakePlain(Plain);
  CheckInt(GcCollect, 0, 'a cycle through another object is not found');
  Old := Plain.Ref;
  Plain.Ref := nil;
  Old := nil;
  CheckInt(Length(GcGetObjects), 0, 'it can be broken');

  Node := TNode.Create('x');
  CheckInt(GcCollect, 0, 'an object without references is in use');
  Node.A := TNode.Create('y');
  CheckInt(GcCollect, 0, 'and what it has');
  Node.Free;
  CheckInt(Length(GcGetObjects), 0, 'Free');

  Node := TNode.Create('x');
  Old := Node;
  try
    Node.Free;
    Check(False, 'Free with a reference');
  except
    on EGcError do
      Check(True, 'Free with a reference');
  end;
  CheckStr((Old as TNode).Name, 'x', 'the object is still there');
  Old := nil;
  CheckInt(Length(GcGetObjects), 0, 'the object is gone');

  try
    THalf.Create('half');
    Check(False, 'a constructor that fails');
  except
    on E: EPyValueError do
      CheckStr(E.Message, 'half', 'a constructor that fails');
  end;
  CheckInt(Length(GcGetObjects), 0, 'nothing is left of it');

  MakeShared(Items);
  CheckInt(GcCollect, 0, 'an array that is shared');
  Items := nil;
  CheckInt(GcCollect, 1, 'and that is not any more');

  Node := TNode.Create('x');
  Old := Node;
  GcUntrack(Node);
  Check(not GcIsTracked(Node), 'GcUntrack');
  CheckInt(Length(GcGetObjects), 0, 'an untracked object');
  GcTrack(Node);
  Check(GcIsTracked(Node), 'GcTrack');
  Old := nil;
  Check(not GcIsTracked(nil) and not GcIsFinalized(nil), 'nil');
end;

procedure TestCount;
var
  Node: TNode;
  Old: IUnknown;
  N: TGcTriple;
begin
  GcCollect;
  N := GcGetCount;
  CheckInt(N[0] + N[1] + N[2], 0, 'counts after a collection');
  Node := TNode.Create('x');
  Old := Node;
  CheckInt(GcGetCount[0], 1, 'one object');
  GcCollect(0);
  N := GcGetCount;
  CheckInt(N[0], 0, 'count 0');
  CheckInt(N[1], 1, 'count 1');
  Old := nil;
  CheckInt(GcGetCount[0], 0, 'not less than zero');
  GcFreeze;
  CheckInt(GcGetFreezeCount, 0, 'nothing to freeze');
  Node := TNode.Create('y');
  Old := Node;
  GcFreeze;
  CheckInt(GcGetFreezeCount, 1, 'a frozen object');
  GcUnfreeze;
  CheckInt(GcGetFreezeCount, 0, 'no longer');
  CheckStr(NamesOf(GcGetObjects(2)), 'y', 'it is in the oldest');
end;

procedure TWorker.Work;
var
  X, Y: TWide;
  RX, RY: IUnknown;
  I: Integer;
begin
  for I := 1 to 2000 do
  begin
    X := TWide.Create('x');
    Y := TWide.Create('y');
    RX := X;
    RY := Y;
    X.A := RY;
    { every other pair is a cycle }
    if Odd(I) then
      Y.A := RX;
  end;
end;

procedure TestThreads;
var
  Worker: TWorker;
  Threads: array[0..3] of TThrThread;
  I: Integer;
begin
  Destroyed := 0;
  GcEnable;
  Worker := TWorker.Create;
  for I := 0 to High(Threads) do
    Threads[I] := TThrThread.CreateTarget(@Worker.Work);
  for I := 0 to High(Threads) do
    Threads[I].Start;
  for I := 0 to High(Threads) do
  begin
    Threads[I].Join;
    Threads[I].Free;
  end;
  GcDisable;
  Worker.Free;
  CheckInt(Destroyed, 8000, 'freed by the threads');
  CheckInt(GcCollect, 8000, 'cycles of the threads');
  CheckInt(Destroyed, 16000, 'all are freed');
end;

begin
  PassCount := 0;
  FailCount := 0;
  OnUnraisable := @PrintUnraisable;
  GcDebugWrite := @DebugPrint;
  WeakCallbacks := TList.Create;
  Phases := TCallbacks.Create;
  Check(GcIsEnabled, 'enabled at first');
  GcDisable;
  TestPlaces;
  TestLimits;
  TestCount;
  KitRun(STEPS, @Handle);
  CloseAll;
  GcUnfreeze;
  CheckInt(GcCollect, 2, 'the frozen cycle');
  TestThreads;
  Phases.Free;
  WeakCallbacks.Free;
  Halt(TestFinish);
end.
