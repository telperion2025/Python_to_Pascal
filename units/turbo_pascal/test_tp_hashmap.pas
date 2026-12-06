program test_tp_hashmap;

{ Console test runner for the tp_hashmap unit (Turbo Pascal dialect).
  Semantics mirror the FPC HashMap unit (insertion order, dict-like
  update/delete). Build: fpc test_tp_hashmap.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_hashmap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: tp_Map;
  V: Double;
  K: tp_Key;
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

function KeyOfInt(N: Integer): tp_Key;
var
  Rev, S: tp_Key;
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

  tp_MapInit(M);
  Check(tp_MapCount(M) = 0, 'init empty');
  Check(not tp_MapGet(M, 'a', V), 'get missing false');
  Check(not tp_MapContains(M, 'a'), 'contains missing false');

  Check(tp_MapPut(M, 'a', 1.0), 'put a');
  Check(tp_MapPut(M, 'b', 2.0), 'put b');
  Check(tp_MapCount(M) = 2, 'count two');
  Check(tp_MapPut(M, 'a', 10.0), 'update a');
  Check(tp_MapCount(M) = 2, 'update keeps count');
  Check(tp_MapGet(M, 'a', V) and (V = 10.0), 'updated value golden');
  Check(tp_MapKeyAtOrder(M, 0, K) and (K = 'a'), 'order first golden');
  Check(tp_MapKeyAtOrder(M, 1, K) and (K = 'b'), 'order second golden');
  Check(not tp_MapKeyAtOrder(M, 2, K), 'order out of range false');

  Check(tp_MapDelete(M, 'a'), 'delete a');
  Check(not tp_MapGet(M, 'a', V), 'deleted key missing');
  Check(tp_MapCount(M) = 1, 'count after delete');
  Check(tp_MapKeyAtOrder(M, 0, K) and (K = 'b'), 'order after delete');
  Check(not tp_MapDelete(M, 'a'), 'delete missing false');
  Check(tp_MapPut(M, 'a', 3.0), 're-put a');
  Check(tp_MapKeyAtOrder(M, 1, K) and (K = 'a'),
    're-put goes to end golden');

  { Bulk insert/delete with tombstone reuse }
  tp_MapInit(M);
  for I := 0 to 199 do
    tp_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(tp_MapCount(M) = 200, 'bulk count golden');
  Check(tp_MapGet(M, 'k57', V) and (V = 85.5), 'bulk get golden');
  Check(tp_MapGet(M, 'k199', V) and (V = 298.5), 'bulk get last golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      tp_MapDelete(M, KeyOfInt(I));
  Check(tp_MapCount(M) = 100, 'bulk after deletes golden');
  Check(not tp_MapGet(M, 'k0', V), 'bulk deleted missing');
  Check(tp_MapGet(M, 'k57', V) and (V = 85.5),
    'bulk survivor after tombstones golden');
  Check(tp_MapKeyAtOrder(M, 0, K) and (K = 'k1'),
    'bulk order after deletes golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      tp_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(tp_MapCount(M) = 200, 'bulk refill count golden');
  Check(tp_MapGet(M, 'k198', V) and (V = 297.0), 'bulk refilled golden');

  { Full table }
  tp_MapInit(M);
  for I := 0 to tp_MaxSlots - 1 do
    tp_MapPut(M, KeyOfInt(I), I);
  Check(tp_MapCount(M) = tp_MaxSlots, 'full count golden');
  Check(not tp_MapPut(M, 'overflow', 1.0), 'put into full fails');
  Check(tp_LastError = tp_ErrMapFull, 'full error code golden');
  Check(tp_MapDelete(M, 'k0'), 'delete from full');
  Check(tp_MapPut(M, 'overflow', 1.0), 'put reuses tombstone golden');
  Check(tp_MapGet(M, 'overflow', V) and (V = 1.0), 'tombstone reuse get');

  tp_MapClear(M);
  Check(tp_MapCount(M) = 0, 'clear empties');
  Check(tp_LastError = tp_ErrNone, 'clear resets error');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
