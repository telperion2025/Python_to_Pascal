program test_lisa_hashmap;

{ Console test runner for the lisa_hashmap unit (Lisa Pascal dialect).
  Semantics mirror the FPC HashMap unit (insertion order, dict-like
  update/delete). NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_hashmap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: lisa_Map;
  V: Double;
  K: lisa_Key;
  I: Integer;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

function KeyOfInt(N: Integer): lisa_Key;
var
  Rev, S: lisa_Key;
  D: Integer;
begin
  Rev := '';
  if N = 0 then
    Rev := '0';
  while N > 0 do
  begin
    D := N mod 10;
    Rev := Rev + Chr(Ord('0') + D);
    N := N div 10;
  end;
  S := 'k';
  while Length(Rev) > 0 do
  begin
    S := S + Rev[Length(Rev)];
    Delete(Rev, Length(Rev), 1);
  end;
  KeyOfInt := S;
end;

begin
  PassCount := 0;
  FailCount := 0;

  lisa_MapInit(M);
  Check(lisa_MapCount(M) = 0, 'init empty');
  Check(not lisa_MapGet(M, 'a', V), 'get missing false');
  Check(not lisa_MapContains(M, 'a'), 'contains missing false');

  Check(lisa_MapPut(M, 'a', 1.0), 'put a');
  Check(lisa_MapPut(M, 'b', 2.0), 'put b');
  Check(lisa_MapCount(M) = 2, 'count two');
  Check(lisa_MapPut(M, 'a', 10.0), 'update a');
  Check(lisa_MapCount(M) = 2, 'update keeps count');
  Check(lisa_MapGet(M, 'a', V) and (V = 10.0), 'updated value golden');
  Check(lisa_MapKeyAtOrder(M, 0, K) and (K = 'a'), 'order first golden');
  Check(lisa_MapKeyAtOrder(M, 1, K) and (K = 'b'), 'order second golden');
  Check(not lisa_MapKeyAtOrder(M, 2, K), 'order out of range false');

  Check(lisa_MapDelete(M, 'a'), 'delete a');
  Check(not lisa_MapGet(M, 'a', V), 'deleted key missing');
  Check(lisa_MapCount(M) = 1, 'count after delete');
  Check(lisa_MapKeyAtOrder(M, 0, K) and (K = 'b'), 'order after delete');
  Check(not lisa_MapDelete(M, 'a'), 'delete missing false');
  Check(lisa_MapPut(M, 'a', 3.0), 're-put a');
  Check(lisa_MapKeyAtOrder(M, 1, K) and (K = 'a'),
    're-put goes to end golden');

  { Bulk insert/delete with tombstone reuse }
  lisa_MapInit(M);
  for I := 0 to 199 do
    lisa_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(lisa_MapCount(M) = 200, 'bulk count golden');
  Check(lisa_MapGet(M, 'k57', V) and (V = 85.5), 'bulk get golden');
  Check(lisa_MapGet(M, 'k199', V) and (V = 298.5), 'bulk get last golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      lisa_MapDelete(M, KeyOfInt(I));
  Check(lisa_MapCount(M) = 100, 'bulk after deletes golden');
  Check(not lisa_MapGet(M, 'k0', V), 'bulk deleted missing');
  Check(lisa_MapGet(M, 'k57', V) and (V = 85.5),
    'bulk survivor after tombstones golden');
  Check(lisa_MapKeyAtOrder(M, 0, K) and (K = 'k1'),
    'bulk order after deletes golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      lisa_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(lisa_MapCount(M) = 200, 'bulk refill count golden');
  Check(lisa_MapGet(M, 'k198', V) and (V = 297.0), 'bulk refilled golden');

  { Full table }
  lisa_MapInit(M);
  for I := 0 to lisa_MaxSlots - 1 do
    lisa_MapPut(M, KeyOfInt(I), I);
  Check(lisa_MapCount(M) = lisa_MaxSlots, 'full count golden');
  Check(not lisa_MapPut(M, 'overflow', 1.0), 'put into full fails');
  Check(lisa_LastError = lisa_ErrMapFull, 'full error code golden');
  Check(lisa_MapDelete(M, 'k0'), 'delete from full');
  Check(lisa_MapPut(M, 'overflow', 1.0), 'put reuses tombstone golden');
  Check(lisa_MapGet(M, 'overflow', V) and (V = 1.0), 'tombstone reuse get');

  lisa_MapClear(M);
  Check(lisa_MapCount(M) = 0, 'clear empties');
  Check(lisa_LastError = lisa_ErrNone, 'clear resets error');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
