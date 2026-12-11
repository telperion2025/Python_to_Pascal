program test_HashMap;

{ Console test runner for the HashMap unit.
  Behaviour mirrors CPython dict semantics (insertion order, update
  keeps position, delete+reinsert appends at end). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, HashMap;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

function BytesToStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Char(B[I]);
end;

function KeysAsStrings(const M: THashMap): TStringArray;
var
  KB: TBytesArray;
  I: Integer;
begin
  HashMapKeys(M, KB);
  Result := nil;
  SetLength(Result, Length(KB));
  for I := 0 to High(KB) do
    Result[I] := BytesToStr(KB[I]);
end;

function KeysMatch(const M: THashMap;
  const Expected: array of string): Boolean;
var
  Got: TStringArray;
  I: Integer;
begin
  Got := KeysAsStrings(M);
  Result := Length(Got) = Length(Expected);
  if Result then
    for I := 0 to High(Expected) do
      if Got[I] <> Expected[I] then
        Result := False;
end;

function ConstHash(const Key: TByteArray): UInt64;
begin
  Result := 0;
  Result := Result + UInt64(Length(Key) * 0);
end;

function EqualFold(const A, B: TByteArray): Boolean;
var
  I: Integer;
  ca, cb: Byte;
begin
  if Length(A) <> Length(B) then
  begin
    Result := False;
    Exit;
  end;
  Result := True;
  for I := 0 to High(A) do
  begin
    ca := A[I];
    cb := B[I];
    if (ca >= Ord('A')) and (ca <= Ord('Z')) then
      Inc(ca, 32);
    if (cb >= Ord('A')) and (cb <= Ord('Z')) then
      Inc(cb, 32);
    if ca <> cb then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

var
  M: THashMap;
  V: Double;
  I: Integer;

begin
  PassCount := 0;
  FailCount := 0;

  // Basic put/get/order
  HashMapInit(M);
  Check(HashMapCount(M) = 0, 'empty count');
  Check(HashMapCapacity(M) = 16, 'initial capacity 16');
  HashMapPutString(M, 'a', 1);
  HashMapPutString(M, 'b', 2);
  HashMapPutString(M, 'c', 3);
  Check(HashMapCount(M) = 3, 'count after puts');
  Check(HashMapGetString(M, 'b', V) and (V = 2), 'get existing');
  Check(not HashMapGetString(M, 'zz', V), 'get missing is false');
  Check(HashMapContains(M, StringKeyBytes('a')), 'contains a');
  Check(KeysMatch(M, ['a', 'b', 'c']), 'insertion order');

  // Update keeps position
  HashMapPutString(M, 'b', 20);
  Check(HashMapCount(M) = 3, 'update keeps count');
  Check(KeysMatch(M, ['a', 'b', 'c']), 'update keeps order');
  Check(HashMapGetString(M, 'b', V) and (V = 20), 'update value');

  // Delete + reinsert appends at end (dict semantics)
  Check(HashMapDelete(M, StringKeyBytes('b')), 'delete existing true');
  Check(not HashMapDelete(M, StringKeyBytes('b')),
    'delete missing false');
  Check(KeysMatch(M, ['a', 'c']), 'order after delete');
  HashMapPutString(M, 'b', 22);
  Check(KeysMatch(M, ['a', 'c', 'b']), 'reinsert appends at end');

  // OrderedMoveToEnd
  OrderedMoveToEnd(M, StringKeyBytes('a'), True);
  Check(KeysMatch(M, ['c', 'b', 'a']), 'move_to_end last=True');
  OrderedMoveToEnd(M, StringKeyBytes('a'), False);
  Check(KeysMatch(M, ['a', 'c', 'b']), 'move_to_end last=False');
  try
    OrderedMoveToEnd(M, StringKeyBytes('zz'), True);
    Check(False, 'move missing key raises (no exception)');
  except
    on E: EHashMapError do
      Check(E.Message = 'key not in ordered map',
        'move missing key raises');
  end;

  // Growth + order preservation across rehash
  HashMapClear(M);
  Check(HashMapCount(M) = 0, 'clear empties');
  for I := 0 to 99 do
    HashMapPutString(M, 'k' + IntToStr(I), I);
  Check(HashMapCount(M) = 100, 'growth count 100');
  Check(HashMapCapacity(M) >= 128, 'growth grew capacity');
  Check(HashMapGetString(M, 'k0', V) and (V = 0), 'growth get first');
  Check(HashMapGetString(M, 'k57', V) and (V = 57), 'growth get middle');
  Check(HashMapGetString(M, 'k99', V) and (V = 99), 'growth get last');
  Check(KeysAsStrings(M)[0] = 'k0', 'growth order first preserved');
  Check(KeysAsStrings(M)[99] = 'k99', 'growth order last preserved');

  // Tombstone reuse under churn
  for I := 0 to 14 do
    HashMapDelete(M, StringKeyBytes('k' + IntToStr(I * 2)));
  Check(HashMapCount(M) = 85, 'churn count after deletes');
  for I := 0 to 14 do
    HashMapPutString(M, 'n' + IntToStr(I), 1000 + I);
  Check(HashMapCount(M) = 100, 'churn count after reinsert');
  Check(HashMapGetString(M, 'n7', V) and (V = 1007), 'churn get new key');
  Check(not HashMapGetString(M, 'k0', V), 'churn deleted key gone');
  Check(HashMapGetString(M, 'k1', V) and (V = 1), 'churn survivor intact');

  // Double keys
  HashMapClear(M);
  HashMapPutDouble(M, 1.5, 10);
  HashMapPutDouble(M, -2.25, 20);
  Check(HashMapGetDouble(M, 1.5, V) and (V = 10), 'double key get');
  Check(HashMapGetDouble(M, -2.25, V) and (V = 20), 'double key negative');
  Check(not HashMapGetDouble(M, 9.75, V), 'double key missing');

  // Custom hash: constant hash forces linear probing collisions
  HashMapInit(M, @ConstHash);
  for I := 0 to 9 do
    HashMapPutString(M, 'c' + IntToStr(I), I * 10);
  Check(HashMapCount(M) = 10, 'const-hash count');
  Check(HashMapGetString(M, 'c7', V) and (V = 70), 'const-hash get');
  Check(KeysMatch(M, ['c0', 'c1', 'c2', 'c3', 'c4', 'c5', 'c6', 'c7',
    'c8', 'c9']), 'const-hash order');

  // Custom equality: case-insensitive keys
  HashMapInit(M, nil, @EqualFold);
  HashMapPutString(M, 'Key', 1);
  HashMapPutString(M, 'KEY', 2);
  Check(HashMapCount(M) = 1, 'custom equal folds keys');
  Check(HashMapGetString(M, 'kEy', V) and (V = 2), 'custom equal update');

  // Empty key
  HashMapInit(M);
  HashMapPut(M, nil, 42);
  Check(HashMapGet(M, nil, V) and (V = 42), 'empty key roundtrip');
  Check(HashMapCount(M) = 1, 'empty key count');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
