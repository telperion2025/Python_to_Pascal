unit HashMap;

{ HashMap - insertion-ordered hash map (own infrastructure unit, not a
  Python port; prerequisite for CollectionsX).

  Per docs/ARCHITECTURE.md: open addressing with linear probing,
  power-of-two capacity with grow/rehash, insertion order preserved
  (CPython dict ordering guarantee), hash + equality as
  function-pointer fields. The FPC veneer (generic THashMap<TKey,
  TValue>) is deferred; the core here keys on raw byte strings with
  Double values, which covers the float- and string-keyed uses the
  data-science stack needs today. See NOTICE.md.

  Semantics mirror CPython dicts: assignment to an existing key keeps
  its insertion position; deletion removes it from the order; keys
  iterate in insertion order.

  Layers: this unit is entirely portable core. Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - function pointers (hash/equality) -> per-target equivalents
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EHashMapError = class(EArgumentException);
  TByteArray = PyTypes.TByteArray;
  TBytesArray = array of TByteArray;
  TDoubleArray = PyTypes.TDoubleArray;

  THashBytesFunc = function(const Key: TByteArray): UInt64;
  TEqualBytesFunc = function(const A, B: TByteArray): Boolean;

  THashMap = record
    Keys: TBytesArray;      { slot -> key bytes (nil slot = empty) }
    Values: TDoubleArray;   { slot -> value }
    Used: array of Boolean; { slot occupied }
    Tomb: array of Boolean; { slot tombstoned }
    Order: array of Integer;{ slot indices in insertion order }
    Count: Integer;
    TombCount: Integer;
    HashFunc: THashBytesFunc;
    EqualFunc: TEqualBytesFunc;
  end;

procedure HashMapInit(var M: THashMap;
  HashFunc: THashBytesFunc = nil; EqualFunc: TEqualBytesFunc = nil);
function HashMapCount(const M: THashMap): Integer;
function HashMapCapacity(const M: THashMap): Integer;
procedure HashMapPut(var M: THashMap; const Key: TByteArray;
  Value: Double);
function HashMapGet(const M: THashMap; const Key: TByteArray;
  out Value: Double): Boolean;
function HashMapContains(const M: THashMap;
  const Key: TByteArray): Boolean;
function HashMapDelete(var M: THashMap;
  const Key: TByteArray): Boolean;
procedure HashMapKeys(const M: THashMap; out Keys: TBytesArray);
procedure HashMapValues(const M: THashMap; out Values: TDoubleArray);
procedure HashMapClear(var M: THashMap);
procedure OrderedMoveToEnd(var M: THashMap; const Key: TByteArray;
  Last: Boolean);

{ Key encodings + typed conveniences. }
function DoubleKeyBytes(V: Double): TByteArray;
function StringKeyBytes(const S: string): TByteArray;
procedure HashMapPutDouble(var M: THashMap; Key: Double;
  Value: Double);
function HashMapGetDouble(const M: THashMap; Key: Double;
  out Value: Double): Boolean;
procedure HashMapPutString(var M: THashMap; const Key: string;
  Value: Double);
function HashMapGetString(const M: THashMap; const Key: string;
  out Value: Double): Boolean;

implementation

// ---- Private helpers ---------------------------------------------------

function DefaultHash(const Key: TByteArray): UInt64;
var
  I: Integer;
begin
  { FNV-1a 64-bit (intentional wraparound) }
  Result := UInt64(14695981039346656037);
  {$push}{$OVERFLOWCHECKS OFF}
  for I := 0 to High(Key) do
  begin
    Result := Result xor UInt64(Key[I]);
    Result := Result * UInt64(1099511628211);
  end;
  {$pop}
end;

function DefaultEqual(const A, B: TByteArray): Boolean;
var
  I: Integer;
begin
  if Length(A) <> Length(B) then
  begin
    Result := False;
    Exit;
  end;
  Result := True;
  for I := 0 to High(A) do
    if A[I] <> B[I] then
    begin
      Result := False;
      Exit;
    end;
end;

function HashOf(const M: THashMap; const Key: TByteArray): UInt64;
begin
  if Assigned(M.HashFunc) then
    Result := M.HashFunc(Key)
  else
    Result := DefaultHash(Key);
end;

function EqualOf(const M: THashMap; const A, B: TByteArray): Boolean;
begin
  if Assigned(M.EqualFunc) then
    Result := M.EqualFunc(A, B)
  else
    Result := DefaultEqual(A, B);
end;

function CapacityOf(const M: THashMap): Integer;
begin
  Result := Length(M.Keys);
end;

procedure AllocSlots(var M: THashMap; Cap: Integer);
var
  I: Integer;
begin
  SetLength(M.Keys, Cap);
  SetLength(M.Values, Cap);
  SetLength(M.Used, Cap);
  SetLength(M.Tomb, Cap);
  for I := 0 to Cap - 1 do
  begin
    M.Keys[I] := nil;
    M.Used[I] := False;
    M.Tomb[I] := False;
  end;
end;

{ Find slot for Key: returns slot index if present, else -1 and
  FirstFree (first tombstone-or-empty slot usable for insertion). }
function FindSlot(const M: THashMap; const Key: TByteArray;
  out FirstFree: Integer): Integer;
var
  Cap, Idx, Start: Integer;
begin
  Result := -1;
  FirstFree := -1;
  Cap := CapacityOf(M);
  if Cap = 0 then
    Exit;
  Start := Integer(HashOf(M, Key) and UInt64(Cap - 1));
  Idx := Start;
  while True do
  begin
    if not M.Used[Idx] then
    begin
      if M.Tomb[Idx] then
      begin
        if FirstFree < 0 then
          FirstFree := Idx;
      end
      else
      begin
        if FirstFree < 0 then
          FirstFree := Idx;
        Break;
      end;
    end
    else if EqualOf(M, M.Keys[Idx], Key) then
    begin
      Result := Idx;
      Exit;
    end;
    Idx := (Idx + 1) and (Cap - 1);
    if Idx = Start then
      Break;
  end;
end;

procedure Rehash(var M: THashMap; NewCap: Integer);
var
  OldKeys: TBytesArray;
  OldValues: TDoubleArray;
  OldOrder: array of Integer;
  I, Slot, FreeSlot: Integer;
  NewOrder: array of Integer = nil;
begin
  OldKeys := M.Keys;
  OldValues := M.Values;
  OldOrder := M.Order;
  AllocSlots(M, NewCap);
  M.Count := 0;
  M.TombCount := 0;
  SetLength(NewOrder, Length(OldOrder));
  for I := 0 to High(OldOrder) do
  begin
    Slot := FindSlot(M, OldKeys[OldOrder[I]], FreeSlot);
    { Slot must be -1 here (fresh table, key not yet inserted) }
    Slot := FreeSlot;
    M.Keys[Slot] := OldKeys[OldOrder[I]];
    M.Values[Slot] := OldValues[OldOrder[I]];
    M.Used[Slot] := True;
    NewOrder[I] := Slot;
    Inc(M.Count);
  end;
  M.Order := NewOrder;
end;

procedure MaybeGrow(var M: THashMap);
var
  Cap: Integer;
begin
  Cap := CapacityOf(M);
  if Cap = 0 then
  begin
    Rehash(M, 16);
    Exit;
  end;
  if (M.Count + M.TombCount + 1) * 3 > Cap * 2 then
    Rehash(M, Cap * 2);
end;

procedure OrderRemoveSlot(var M: THashMap; Slot: Integer);
var
  I, P: Integer;
begin
  P := -1;
  for I := 0 to High(M.Order) do
    if M.Order[I] = Slot then
      P := I;
  if P < 0 then
    raise EHashMapError.Create('internal: slot not in order list');
  for I := P to High(M.Order) - 1 do
    M.Order[I] := M.Order[I + 1];
  SetLength(M.Order, Length(M.Order) - 1);
end;

// ---- Public API ----------------------------------------------------------

procedure HashMapInit(var M: THashMap;
  HashFunc: THashBytesFunc; EqualFunc: TEqualBytesFunc);
begin
  M.Count := 0;
  M.TombCount := 0;
  M.Order := nil;
  M.HashFunc := HashFunc;
  M.EqualFunc := EqualFunc;
  AllocSlots(M, 16);
end;

function HashMapCount(const M: THashMap): Integer;
begin
  Result := M.Count;
end;

function HashMapCapacity(const M: THashMap): Integer;
begin
  Result := CapacityOf(M);
end;

procedure HashMapPut(var M: THashMap; const Key: TByteArray;
  Value: Double);
var
  Slot, FreeSlot: Integer;
begin
  if CapacityOf(M) = 0 then
    HashMapInit(M);
  Slot := FindSlot(M, Key, FreeSlot);
  if Slot >= 0 then
  begin
    M.Values[Slot] := Value;
    Exit;
  end;
  MaybeGrow(M);
  Slot := FindSlot(M, Key, FreeSlot);
  if Slot >= 0 then
  begin
    M.Values[Slot] := Value;
    Exit;
  end;
  Slot := FreeSlot;
  if M.Tomb[Slot] then
  begin
    M.Tomb[Slot] := False;
    Dec(M.TombCount);
  end;
  M.Keys[Slot] := Key;
  M.Values[Slot] := Value;
  M.Used[Slot] := True;
  SetLength(M.Order, Length(M.Order) + 1);
  M.Order[High(M.Order)] := Slot;
  Inc(M.Count);
end;

function HashMapGet(const M: THashMap; const Key: TByteArray;
  out Value: Double): Boolean;
var
  Slot, FreeSlot: Integer;
begin
  Value := 0.0;
  Slot := FindSlot(M, Key, FreeSlot);
  Result := Slot >= 0;
  if Result then
    Value := M.Values[Slot];
end;

function HashMapContains(const M: THashMap;
  const Key: TByteArray): Boolean;
var
  V: Double;
begin
  Result := HashMapGet(M, Key, V);
end;

function HashMapDelete(var M: THashMap;
  const Key: TByteArray): Boolean;
var
  Slot, FreeSlot: Integer;
begin
  Slot := FindSlot(M, Key, FreeSlot);
  Result := Slot >= 0;
  if not Result then
    Exit;
  M.Used[Slot] := False;
  M.Tomb[Slot] := True;
  M.Keys[Slot] := nil;
  Inc(M.TombCount);
  Dec(M.Count);
  OrderRemoveSlot(M, Slot);
end;

procedure HashMapKeys(const M: THashMap; out Keys: TBytesArray);
var
  I: Integer;
begin
  Keys := nil;
  SetLength(Keys, Length(M.Order));
  for I := 0 to High(M.Order) do
    Keys[I] := M.Keys[M.Order[I]];
end;

procedure HashMapValues(const M: THashMap; out Values: TDoubleArray);
var
  I: Integer;
begin
  Values := nil;
  SetLength(Values, Length(M.Order));
  for I := 0 to High(M.Order) do
    Values[I] := M.Values[M.Order[I]];
end;

procedure HashMapClear(var M: THashMap);
var
  HF: THashBytesFunc;
  EF: TEqualBytesFunc;
begin
  HF := M.HashFunc;
  EF := M.EqualFunc;
  M.Count := 0;
  M.TombCount := 0;
  M.Order := nil;
  AllocSlots(M, 16);
  M.HashFunc := HF;
  M.EqualFunc := EF;
end;

procedure OrderedMoveToEnd(var M: THashMap; const Key: TByteArray;
  Last: Boolean);
var
  Slot, FreeSlot, I, P: Integer;
  S: Integer;
begin
  Slot := FindSlot(M, Key, FreeSlot);
  if Slot < 0 then
    raise EHashMapError.Create('key not in ordered map');
  P := -1;
  for I := 0 to High(M.Order) do
    if M.Order[I] = Slot then
      P := I;
  if P < 0 then
    raise EHashMapError.Create('internal: slot not in order list');
  S := M.Order[P];
  for I := P to High(M.Order) - 1 do
    M.Order[I] := M.Order[I + 1];
  if Last then
    M.Order[High(M.Order)] := S
  else
  begin
    for I := High(M.Order) downto 1 do
      M.Order[I] := M.Order[I - 1];
    M.Order[0] := S;
  end;
end;

// ---- Key encodings / typed conveniences -------------------------------------

function DoubleKeyBytes(V: Double): TByteArray;
var
  Bits: UInt64;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 8);
  Move(V, Bits, SizeOf(Bits));
  for I := 0 to 7 do
  begin
    Result[I] := Byte(Bits and $FF);
    Bits := Bits shr 8;
  end;
end;

function StringKeyBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure HashMapPutDouble(var M: THashMap; Key: Double;
  Value: Double);
begin
  HashMapPut(M, DoubleKeyBytes(Key), Value);
end;

function HashMapGetDouble(const M: THashMap; Key: Double;
  out Value: Double): Boolean;
begin
  Result := HashMapGet(M, DoubleKeyBytes(Key), Value);
end;

procedure HashMapPutString(var M: THashMap; const Key: string;
  Value: Double);
begin
  HashMapPut(M, StringKeyBytes(Key), Value);
end;

function HashMapGetString(const M: THashMap; const Key: string;
  out Value: Double): Boolean;
begin
  Result := HashMapGet(M, StringKeyBytes(Key), Value);
end;

end.
