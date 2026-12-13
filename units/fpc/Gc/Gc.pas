unit Gc;

{ Gc - Pascal port of Python's gc module (subset).

  Ported from CPython 3.12 Lib/gc.py documented
  behaviour: threshold state (get_threshold/
  set_threshold with partial updates), enable/disable/
  isenabled flag, collect() returning the number of
  unreachable objects collected, get_stats() generation
  counters, freeze/unfreeze counters, and the callbacks
  list (append/remove only).

  Documented gaps and adaptations:
  - There is no cyclic garbage collector in this
    runtime: get_count() always returns (0, 0, 0) and
    collect() always returns 0 (it does increment the
    per-generation 'collections' counters in
    get_stats()).
  - get_referents/get_referrers/get_objects return
    empty results (no introspectable object graph).
  - gc callbacks are stored but never fired (collect is
    a no-op), unlike CPython's 'start-'/'stop-' phases.
  - set_threshold accepts negative and zero thresholds
    exactly as CPython does (they disable generation
    collections there; here they are inert state). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EGcError = class(Exception);
  EGcValueError = class(EGcError);

  TTriple = record
    V0, V1, V2: Int64;
  end;

  TGenStats = record
    Collections: Int64;
    Collected: Int64;
    Uncollectable: Int64;
  end;

  TGenStatsArray = array[0..2] of TGenStats;

var
  GCThreshold0: Int64 = 700;
  GCThreshold1: Int64 = 10;
  GCThreshold2: Int64 = 10;
  GCEnabled: Boolean = True;

function GcGetCount: TTriple;
function GcGetThreshold: TTriple;
procedure GcSetThreshold(T0: Int64;
  T1: Int64 = -2; T2: Int64 = -2);
function GcCollect(Generation: Integer = 2): Int64;
function GcIsEnabled: Boolean;
procedure GcEnable;
procedure GcDisable;
function GcGetStats: TGenStatsArray;
function GcFreezeCount: Int64;
procedure GcFreeze;
procedure GcUnfreeze;
function GcCallbacksCount: Integer;
procedure GcCallbackAppend(Callback: Pointer);
procedure GcCallbackRemove(Callback: Pointer);
function GcGetReferentsCount: Integer;
function GcGetReferrersCount: Integer;
function GcGetObjectsCount: Integer;

implementation

var
  GStats: TGenStatsArray;
  GFrozen: Int64 = 0;
  GCallbacks: array of Pointer;

function GcGetCount: TTriple;
begin
  Result.V0 := 0;
  Result.V1 := 0;
  Result.V2 := 0;
end;

function GcGetThreshold: TTriple;
begin
  Result.V0 := GCThreshold0;
  Result.V1 := GCThreshold1;
  Result.V2 := GCThreshold2;
end;

procedure GcSetThreshold(T0: Int64;
  T1: Int64; T2: Int64);
begin
  GCThreshold0 := T0;
  if T1 <> -2 then
    GCThreshold1 := T1;
  if T2 <> -2 then
    GCThreshold2 := T2;
end;

function GcCollect(Generation: Integer): Int64;
begin
  if (Generation < 0) or (Generation > 2) then
    raise EGcValueError.Create(Format(
      'invalid generation %d', [Generation]));
  Inc(GStats[Generation].Collections);
  Result := 0;
end;

function GcIsEnabled: Boolean;
begin
  Result := GCEnabled;
end;

procedure GcEnable;
begin
  GCEnabled := True;
end;

procedure GcDisable;
begin
  GCEnabled := False;
end;

function GcGetStats: TGenStatsArray;
begin
  Result := GStats;
end;

function GcFreezeCount: Int64;
begin
  Result := GFrozen;
end;

procedure GcFreeze;
begin
  Inc(GFrozen);
end;

procedure GcUnfreeze;
begin
  if GFrozen > 0 then
    Dec(GFrozen);
end;

function GcCallbacksCount: Integer;
begin
  Result := Length(GCallbacks);
end;

procedure GcCallbackAppend(Callback: Pointer);
begin
  SetLength(GCallbacks, Length(GCallbacks) + 1);
  GCallbacks[High(GCallbacks)] := Callback;
end;

procedure GcCallbackRemove(Callback: Pointer);
var
  I, Idx: Integer;
begin
  Idx := -1;
  for I := 0 to High(GCallbacks) do
    if GCallbacks[I] = Callback then
    begin
      Idx := I;
      Break;
    end;
  if Idx < 0 then
    raise EGcValueError.Create('list.remove(x): x not in list');
  for I := Idx to High(GCallbacks) - 1 do
    GCallbacks[I] := GCallbacks[I + 1];
  SetLength(GCallbacks, Length(GCallbacks) - 1);
end;

function GcGetReferentsCount: Integer;
begin
  Result := 0;
end;

function GcGetReferrersCount: Integer;
begin
  Result := 0;
end;

function GcGetObjectsCount: Integer;
begin
  Result := 0;
end;

initialization
  GStats[0].Collections := 0;
  GStats[0].Collected := 0;
  GStats[0].Uncollectable := 0;
  GStats[1] := GStats[0];
  GStats[2] := GStats[0];
  GFrozen := 0;
  GCallbacks := nil;

end.
