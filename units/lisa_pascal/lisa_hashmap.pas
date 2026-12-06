unit lisa_hashmap;

{ lisa_hashmap - Lisa Pascal (Clascal-era) dialect hash map subset (M9).

  Down-port subset of units/fpc/HashMap/HashMap.pas (own
  infrastructure): insertion-ordered string->Double map with open
  addressing and linear probing, in a fixed 512-slot table (no
  growth; Put fails with lisa_ErrMapFull when no slot is available).
  Keys are short strings (max 63 chars, truncated by the type).
  Deletion leaves tombstones that probes skip; reinsertion reuses
  them. Hash is djb2 reduced modulo the table size at each step
  (the FPC unit's FNV-1a over byte keys is not reproduced; probe
  behaviour and observable ordering match).

  Error handling: unit-global lisa_LastError:
    0 = no error
    1 = map full (Put found no slot)

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_hashmap (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxSlots = 512;
  lisa_ErrNone = 0;
  lisa_ErrMapFull = 1;

type
  lisa_Key = string[63];

  lisa_Map = record
    Keys: array[0..lisa_MaxSlots - 1] of lisa_Key;
    Values: array[0..lisa_MaxSlots - 1] of Double;
    State: array[0..lisa_MaxSlots - 1] of Integer; { 0 empty, 1 used, 2 tomb }
    Order: array[0..lisa_MaxSlots - 1] of Integer;
    OrderCount: Integer;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

procedure lisa_MapInit(var M: lisa_Map);
procedure lisa_MapClear(var M: lisa_Map);
function lisa_MapPut(var M: lisa_Map; K: lisa_Key; V: Double): Boolean;
function lisa_MapGet(var M: lisa_Map; K: lisa_Key;
  var V: Double): Boolean;
function lisa_MapContains(var M: lisa_Map; K: lisa_Key): Boolean;
function lisa_MapDelete(var M: lisa_Map; K: lisa_Key): Boolean;
function lisa_MapCount(var M: lisa_Map): Integer;
function lisa_MapKeyAtOrder(var M: lisa_Map; Index: Integer;
  var K: lisa_Key): Boolean;

implementation

function HashKey(K: lisa_Key): Integer;
var
  I: Integer;
  H: Integer;
begin
  H := 5381 mod lisa_MaxSlots;
  for I := 1 to Length(K) do
    H := ((H * 33) + Ord(K[I])) mod lisa_MaxSlots;
  HashKey := H;
end;

procedure lisa_MapClear(var M: lisa_Map);
var
  I: Integer;
begin
  for I := 0 to lisa_MaxSlots - 1 do
  begin
    M.State[I] := 0;
    M.Keys[I] := '';
    M.Values[I] := 0.0;
  end;
  M.OrderCount := 0;
  M.Count := 0;
  lisa_LastError := lisa_ErrNone;
end;

procedure lisa_MapInit(var M: lisa_Map);
begin
  lisa_MapClear(M);
end;

function FindSlot(var M: lisa_Map; K: lisa_Key;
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
  while Probe < lisa_MaxSlots do
  begin
    Slot := (Home + Probe) mod lisa_MaxSlots;
    if M.State[Slot] = 1 then
    begin
      if M.Keys[Slot] = K then
      begin
        Found := True;
        Probe := lisa_MaxSlots;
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
      Probe := lisa_MaxSlots;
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

function lisa_MapPut(var M: lisa_Map; K: lisa_Key; V: Double): Boolean;
var
  Slot: Integer;
  Found: Boolean;
begin
  lisa_LastError := lisa_ErrNone;
  Found := FindSlot(M, K, Slot);
  if Found then
  begin
    M.Values[Slot] := V;
    lisa_MapPut := True;
  end
  else if Slot < 0 then
  begin
    lisa_LastError := lisa_ErrMapFull;
    lisa_MapPut := False;
  end
  else
  begin
    M.Keys[Slot] := K;
    M.Values[Slot] := V;
    M.State[Slot] := 1;
    M.Order[M.OrderCount] := Slot;
    M.OrderCount := M.OrderCount + 1;
    M.Count := M.Count + 1;
    lisa_MapPut := True;
  end;
end;

function lisa_MapGet(var M: lisa_Map; K: lisa_Key;
  var V: Double): Boolean;
var
  Slot: Integer;
  Found: Boolean;
begin
  lisa_LastError := lisa_ErrNone;
  Found := FindSlot(M, K, Slot);
  if Found then
  begin
    V := M.Values[Slot];
    lisa_MapGet := True;
  end
  else
  begin
    V := 0.0;
    lisa_MapGet := False;
  end;
end;

function lisa_MapContains(var M: lisa_Map; K: lisa_Key): Boolean;
var
  Slot: Integer;
begin
  lisa_MapContains := FindSlot(M, K, Slot);
end;

function lisa_MapDelete(var M: lisa_Map; K: lisa_Key): Boolean;
var
  Slot, I, J: Integer;
  Found: Boolean;
begin
  lisa_LastError := lisa_ErrNone;
  Found := FindSlot(M, K, Slot);
  if not Found then
    lisa_MapDelete := False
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
    lisa_MapDelete := True;
  end;
end;

function lisa_MapCount(var M: lisa_Map): Integer;
begin
  lisa_MapCount := M.Count;
end;

function lisa_MapKeyAtOrder(var M: lisa_Map; Index: Integer;
  var K: lisa_Key): Boolean;
begin
  if (Index < 0) or (Index >= M.OrderCount) then
  begin
    K := '';
    lisa_MapKeyAtOrder := False;
  end
  else
  begin
    K := M.Keys[M.Order[Index]];
    lisa_MapKeyAtOrder := True;
  end;
end;

end.
