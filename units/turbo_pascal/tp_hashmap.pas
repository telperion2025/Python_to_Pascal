unit tp_hashmap;

{ tp_hashmap - Turbo Pascal dialect hash map subset (M9).

  Down-port subset of units/fpc/HashMap/HashMap.pas (own
  infrastructure): insertion-ordered string->Double map with open
  addressing and linear probing, in a fixed 512-slot table (no
  growth; Put fails with tp_ErrMapFull when no slot is available).
  Keys are short strings (max 63 chars, truncated by the type).
  Deletion leaves tombstones that probes skip; reinsertion reuses
  them. Hash is djb2 reduced modulo the table size at each step
  (the FPC unit's FNV-1a over byte keys is not reproduced; probe
  behaviour and observable ordering match).

  Error handling: unit-global tp_LastError:
    0 = no error
    1 = map full (Put found no slot)

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxSlots = 512;
  tp_ErrNone = 0;
  tp_ErrMapFull = 1;

type
  tp_Key = string[63];

  tp_Map = record
    Keys: array[0..tp_MaxSlots - 1] of tp_Key;
    Values: array[0..tp_MaxSlots - 1] of Double;
    State: array[0..tp_MaxSlots - 1] of Integer; { 0 empty, 1 used, 2 tomb }
    Order: array[0..tp_MaxSlots - 1] of Integer;
    OrderCount: Integer;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

procedure tp_MapInit(var M: tp_Map);
procedure tp_MapClear(var M: tp_Map);
function tp_MapPut(var M: tp_Map; K: tp_Key; V: Double): Boolean;
function tp_MapGet(var M: tp_Map; K: tp_Key;
  var V: Double): Boolean;
function tp_MapContains(var M: tp_Map; K: tp_Key): Boolean;
function tp_MapDelete(var M: tp_Map; K: tp_Key): Boolean;
function tp_MapCount(var M: tp_Map): Integer;
function tp_MapKeyAtOrder(var M: tp_Map; Index: Integer;
  var K: tp_Key): Boolean;

implementation

function HashKey(K: tp_Key): Integer;
var
  I: Integer;
  H: Integer;
begin
  H := 5381 mod tp_MaxSlots;
  for I := 1 to Length(K) do
    H := ((H * 33) + Ord(K[I])) mod tp_MaxSlots;
  HashKey := H;
end;

procedure tp_MapClear(var M: tp_Map);
var
  I: Integer;
begin
  for I := 0 to tp_MaxSlots - 1 do
  begin
    M.State[I] := 0;
    M.Keys[I] := '';
    M.Values[I] := 0.0;
  end;
  M.OrderCount := 0;
  M.Count := 0;
  tp_LastError := tp_ErrNone;
end;

procedure tp_MapInit(var M: tp_Map);
begin
  tp_MapClear(M);
end;

function FindSlot(var M: tp_Map; K: tp_Key;
  var Slot: Integer): Boolean;
var
  Home, Probe, FirstTomb: Integer;
  Found: Boolean;
begin
  Home := HashKey(K);
  FirstTomb := -1;
  Probe := 0;
  Slot := -1;
  Found := False;
  while Probe < tp_MaxSlots do
  begin
    Slot := (Home + Probe) mod tp_MaxSlots;
    if M.State[Slot] = 1 then
    begin
      if M.Keys[Slot] = K then
      begin
        Found := True;
        Probe := tp_MaxSlots;
      end;
    end
    else if M.State[Slot] = 2 then
    begin
      if FirstTomb < 0 then
        FirstTomb := Slot;
    end
    else
    begin
      if FirstTomb >= 0 then
        Slot := FirstTomb;
      Probe := tp_MaxSlots;
    end;
    Inc(Probe);
  end;
  if not Found then
  begin
    if (Slot < 0) or (M.State[Slot] = 1) then
      Slot := FirstTomb;
  end;
  FindSlot := Found;
end;

function tp_MapPut(var M: tp_Map; K: tp_Key; V: Double): Boolean;
var
  Slot: Integer;
  Found: Boolean;
begin
  tp_LastError := tp_ErrNone;
  Found := FindSlot(M, K, Slot);
  if Found then
  begin
    M.Values[Slot] := V;
    tp_MapPut := True;
  end
  else if Slot < 0 then
  begin
    tp_LastError := tp_ErrMapFull;
    tp_MapPut := False;
  end
  else
  begin
    M.Keys[Slot] := K;
    M.Values[Slot] := V;
    M.State[Slot] := 1;
    M.Order[M.OrderCount] := Slot;
    M.OrderCount := M.OrderCount + 1;
    M.Count := M.Count + 1;
    tp_MapPut := True;
  end;
end;

function tp_MapGet(var M: tp_Map; K: tp_Key;
  var V: Double): Boolean;
var
  Slot: Integer;
  Found: Boolean;
begin
  tp_LastError := tp_ErrNone;
  Found := FindSlot(M, K, Slot);
  if Found then
  begin
    V := M.Values[Slot];
    tp_MapGet := True;
  end
  else
  begin
    V := 0.0;
    tp_MapGet := False;
  end;
end;

function tp_MapContains(var M: tp_Map; K: tp_Key): Boolean;
var
  Slot: Integer;
begin
  tp_MapContains := FindSlot(M, K, Slot);
end;

function tp_MapDelete(var M: tp_Map; K: tp_Key): Boolean;
var
  Slot, I, J: Integer;
  Found: Boolean;
begin
  tp_LastError := tp_ErrNone;
  Found := FindSlot(M, K, Slot);
  if not Found then
    tp_MapDelete := False
  else
  begin
    M.State[Slot] := 2;
    M.Keys[Slot] := '';
    M.Values[Slot] := 0.0;
    M.Count := M.Count - 1;
    for I := 0 to M.OrderCount - 1 do
      if M.Order[I] = Slot then
      begin
        for J := I to M.OrderCount - 2 do
          M.Order[J] := M.Order[J + 1];
        M.OrderCount := M.OrderCount - 1;
      end;
    tp_MapDelete := True;
  end;
end;

function tp_MapCount(var M: tp_Map): Integer;
begin
  tp_MapCount := M.Count;
end;

function tp_MapKeyAtOrder(var M: tp_Map; Index: Integer;
  var K: tp_Key): Boolean;
begin
  if (Index < 0) or (Index >= M.OrderCount) then
  begin
    K := '';
    tp_MapKeyAtOrder := False;
  end
  else
  begin
    K := M.Keys[M.Order[Index]];
    tp_MapKeyAtOrder := True;
  end;
end;

end.
