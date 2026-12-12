unit Abc;

{ Abc - Pascal port of Python's abc module (subset).

  Ported from CPython 3.12 Lib/abc.py over the _abc
  registry semantics: virtual subclass registration
  (register() returning the class, transitive through
  registered bases and real subclasses of registered
  classes), issubclass/isinstance checks against an ABC
  with the real class hierarchy, and the global cache
  token version that changes whenever any registry is
  mutated (abc.get_cache_token()).

  Documented gaps and adaptations:
  - Registries are TABCMeta instances bound to one base
    class each (mirroring per-ABC registries in CPython),
    but all instances share one global (base, sub) pair
    store and version counter, which is what makes
    transitive virtual registration work across metas.
  - Abstractness is compile-time: Pascal abstract virtual
    methods already prevent instantiation of incomplete
    subclasses, so __abstractmethods__ computation and
    the runtime instantiation TypeError are not
    reproduced. TABC is a plain marker base class (the
    CPython ABC class is directly instantiable).
    abstractmethod as a runtime marker is not ported.
  - __subclasshook__ customization is not ported (no
    per-class hook dispatch in the Pascal model).
  - isinstance(None, X) / issubclass(NoneType, X) are
    modelled with a TObject stand-in: a nil instance
    counts as an instance of TObject only.
  - There is no unregister (none exists in 3.12 either). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EABCError = class(Exception);
  EABCTypeError = class(EABCError);

  { Marker base mirroring abc.ABC. }
  TABC = class
  end;

  TABCMeta = class
  private
    FBase: TClass;
  public
    constructor Create(Base: TClass);
    function RegisterClass(Sub: TClass): TClass;
    function IsSubclass(Sub: TClass): Boolean;
    function IsInstance(Obj: TObject): Boolean;
    function CacheToken: Int64;
    property BaseClass: TClass read FBase;
  end;

{ Global cache token (abc.get_cache_token): changes
  whenever any registry registers a class. }
function ABCCacheToken: Int64;

{ Convenience on a shared default store keyed by base:
  register Sub as a virtual subclass of Base. }
function ABCRegister(Base, Sub: TClass): TClass;
function ABCIsSubclass(Sub, Base: TClass): Boolean;
function ABCIsInstance(Obj: TObject; Base: TClass): Boolean;

implementation

type
  TRegPair = record
    Base: TClass;
    Sub: TClass;
  end;

var
  GPairs: array of TRegPair;
  GVersion: Int64 = 0;

function PairExists(Base, Sub: TClass): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(GPairs) do
    if (GPairs[I].Base = Base) and (GPairs[I].Sub = Sub) then
      Exit(True);
end;

procedure AddPair(Base, Sub: TClass);
begin
  if PairExists(Base, Sub) then
    Exit;
  SetLength(GPairs, Length(GPairs) + 1);
  GPairs[High(GPairs)].Base := Base;
  GPairs[High(GPairs)].Sub := Sub;
  Inc(GVersion);
end;

function ABCCacheToken: Int64;
begin
  Result := GVersion;
end;

constructor TABCMeta.Create(Base: TClass);
begin
  inherited Create;
  FBase := Base;
end;

function TABCMeta.CacheToken: Int64;
begin
  Result := ABCCacheToken;
end;

function TABCMeta.RegisterClass(Sub: TClass): TClass;
begin
  if Sub = nil then
    raise EABCTypeError.Create('Can only register classes');
  AddPair(FBase, Sub);
  Result := Sub;
end;

function ABCRegister(Base, Sub: TClass): TClass;
begin
  if Sub = nil then
    raise EABCTypeError.Create('Can only register classes');
  AddPair(Base, Sub);
  Result := Sub;
end;

{ BFS over: real ancestors of Sub, then virtual parents
  via the global pair store (transitively). }
function IsSubclassWalk(Sub, Base: TClass): Boolean;
var
  Queue: array of TClass;
  Seen: array of TClass;
  I, N: Integer;
  Cur, P: TClass;

  function IsSeen(C: TClass): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to High(Seen) do
      if Seen[K] = C then
        Exit(True);
  end;

  procedure Push(C: TClass);
  begin
    if C = nil then
      Exit;
    if IsSeen(C) then
      Exit;
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := C;
    SetLength(Queue, Length(Queue) + 1);
    Queue[High(Queue)] := C;
  end;

begin
  Result := False;
  Queue := nil;
  Seen := nil;
  Push(Sub);
  N := 0;
  while N < Length(Queue) do
  begin
    Cur := Queue[N];
    Inc(N);
    if Cur = Base then
      Exit(True);
    P := Cur.ClassParent;
    Push(P);
    for I := 0 to High(GPairs) do
      if GPairs[I].Sub = Cur then
        Push(GPairs[I].Base);
  end;
end;

function TABCMeta.IsSubclass(Sub: TClass): Boolean;
begin
  if Sub = nil then
    raise EABCTypeError.Create(
      'issubclass() arg 1 must be a class');
  Result := IsSubclassWalk(Sub, FBase);
end;

function TABCMeta.IsInstance(Obj: TObject): Boolean;
begin
  if Obj = nil then
    Exit(FBase = TObject);
  Result := IsSubclassWalk(Obj.ClassType, FBase);
end;

function ABCIsSubclass(Sub, Base: TClass): Boolean;
begin
  if Sub = nil then
    raise EABCTypeError.Create(
      'issubclass() arg 1 must be a class');
  Result := IsSubclassWalk(Sub, Base);
end;

function ABCIsInstance(Obj: TObject; Base: TClass): Boolean;
begin
  if Obj = nil then
    Exit(Base = TObject);
  Result := IsSubclassWalk(Obj.ClassType, Base);
end;

end.
