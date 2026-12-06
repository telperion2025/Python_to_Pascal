program test_mac_hashmap;

{ Console test runner for the mac_hashmap unit (Macintosh Pascal dialect).
  Semantics mirror the FPC HashMap unit (insertion order, dict-like
  update/delete). Build: fpc test_mac_hashmap.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_hashmap;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  M: mac_Map;
  V: Double;
  K: mac_Key;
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

function KeyOfInt(N: Integer): mac_Key;
var
  Rev, S: mac_Key;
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

  mac_MapInit(M);
  Check(mac_MapCount(M) = 0, 'init empty');
  Check(not mac_MapGet(M, 'a', V), 'get missing false');
  Check(not mac_MapContains(M, 'a'), 'contains missing false');

  Check(mac_MapPut(M, 'a', 1.0), 'put a');
  Check(mac_MapPut(M, 'b', 2.0), 'put b');
  Check(mac_MapCount(M) = 2, 'count two');
  Check(mac_MapPut(M, 'a', 10.0), 'update a');
  Check(mac_MapCount(M) = 2, 'update keeps count');
  Check(mac_MapGet(M, 'a', V) and (V = 10.0), 'updated value golden');
  Check(mac_MapKeyAtOrder(M, 0, K) and (K = 'a'), 'order first golden');
  Check(mac_MapKeyAtOrder(M, 1, K) and (K = 'b'), 'order second golden');
  Check(not mac_MapKeyAtOrder(M, 2, K), 'order out of range false');

  Check(mac_MapDelete(M, 'a'), 'delete a');
  Check(not mac_MapGet(M, 'a', V), 'deleted key missing');
  Check(mac_MapCount(M) = 1, 'count after delete');
  Check(mac_MapKeyAtOrder(M, 0, K) and (K = 'b'), 'order after delete');
  Check(not mac_MapDelete(M, 'a'), 'delete missing false');
  Check(mac_MapPut(M, 'a', 3.0), 're-put a');
  Check(mac_MapKeyAtOrder(M, 1, K) and (K = 'a'),
    're-put goes to end golden');

  { Bulk insert/delete with tombstone reuse }
  mac_MapInit(M);
  for I := 0 to 199 do
    mac_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(mac_MapCount(M) = 200, 'bulk count golden');
  Check(mac_MapGet(M, 'k57', V) and (V = 85.5), 'bulk get golden');
  Check(mac_MapGet(M, 'k199', V) and (V = 298.5), 'bulk get last golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      mac_MapDelete(M, KeyOfInt(I));
  Check(mac_MapCount(M) = 100, 'bulk after deletes golden');
  Check(not mac_MapGet(M, 'k0', V), 'bulk deleted missing');
  Check(mac_MapGet(M, 'k57', V) and (V = 85.5),
    'bulk survivor after tombstones golden');
  Check(mac_MapKeyAtOrder(M, 0, K) and (K = 'k1'),
    'bulk order after deletes golden');
  for I := 0 to 199 do
    if (I mod 2) = 0 then
      mac_MapPut(M, KeyOfInt(I), I * 1.5);
  Check(mac_MapCount(M) = 200, 'bulk refill count golden');
  Check(mac_MapGet(M, 'k198', V) and (V = 297.0), 'bulk refilled golden');

  { Full table }
  mac_MapInit(M);
  for I := 0 to mac_MaxSlots - 1 do
    mac_MapPut(M, KeyOfInt(I), I);
  Check(mac_MapCount(M) = mac_MaxSlots, 'full count golden');
  Check(not mac_MapPut(M, 'overflow', 1.0), 'put into full fails');
  Check(mac_LastError = mac_ErrMapFull, 'full error code golden');
  Check(mac_MapDelete(M, 'k0'), 'delete from full');
  Check(mac_MapPut(M, 'overflow', 1.0), 'put reuses tombstone golden');
  Check(mac_MapGet(M, 'overflow', V) and (V = 1.0), 'tombstone reuse get');

  mac_MapClear(M);
  Check(mac_MapCount(M) = 0, 'clear empties');
  Check(mac_LastError = mac_ErrNone, 'clear resets error');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
