program test_mac_collections;

{ Console test runner for the mac_collections unit (Macintosh Pascal).
  Goldens mirror CPython collections behaviour (see FPC
  CollectionsX tests). Build: fpc mac_hashmap.pas, then
  fpc mac_collections.pas, then this test.
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_hashmap, mac_collections;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: mac_Deque;
  C: mac_CounterS;
  M: mac_ChainMap;
  V: Double;
  Items, KeysOut, Elems: mac_KeyList;
  CountsOut: mac_CountsArray;
  N: Integer;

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

begin
  PassCount := 0;
  FailCount := 0;

  { ---- deque ---- }
  mac_DequeInit(D, 0);
  Check(mac_DequeLength(D) = 0, 'deque empty');
  Check(not mac_DequePop(D, V), 'pop empty deque fails');
  Check(mac_LastError = mac_CErrEmpty, 'pop empty error code');
  Check(mac_DequeAppend(D, 1.0), 'append 1');
  Check(mac_DequeAppend(D, 2.0), 'append 2');
  Check(mac_DequeAppendLeft(D, 0.0), 'appendleft 0');
  Check(mac_DequeLength(D) = 3, 'deque length 3');
  Check(mac_DequeGet(D, 0, V) and (V = 0.0), 'deque[0] golden');
  Check(mac_DequeGet(D, -1, V) and (V = 2.0), 'deque[-1] golden');
  Check(mac_DequePop(D, V) and (V = 2.0), 'pop right golden');
  Check(mac_DequePopLeft(D, V) and (V = 0.0), 'pop left golden');
  { deque now [1] }
  mac_DequeAppend(D, 2.0);
  mac_DequeAppend(D, 3.0);
  mac_DequeRotate(D, 1);
  Check(mac_DequeGet(D, 0, V) and (V = 3.0), 'rotate(1) golden');
  Check(mac_DequeGet(D, 2, V) and (V = 2.0), 'rotate(1) tail golden');
  mac_DequeRotate(D, -1);
  Check(mac_DequeGet(D, 0, V) and (V = 1.0), 'rotate(-1) golden');
  mac_DequeReverse(D);
  Check(mac_DequeGet(D, 0, V) and (V = 3.0), 'reverse golden');
  Check(mac_DequeGet(D, 2, V) and (V = 1.0), 'reverse tail golden');
  mac_DequeClear(D);
  Check(mac_DequeLength(D) = 0, 'deque clear');

  { maxlen discards from the opposite end }
  mac_DequeInit(D, 3);
  mac_DequeAppend(D, 1.0);
  mac_DequeAppend(D, 2.0);
  mac_DequeAppend(D, 3.0);
  mac_DequeAppend(D, 4.0);
  Check(mac_DequeLength(D) = 3, 'maxlen length golden');
  Check(mac_DequeGet(D, 0, V) and (V = 2.0), 'maxlen append discards left');
  mac_DequeAppendLeft(D, 0.0);
  Check(mac_DequeGet(D, 0, V) and (V = 0.0), 'maxlen appendleft golden');
  Check(mac_DequeGet(D, 2, V) and (V = 3.0),
    'maxlen appendleft discards right');

  { ---- Counter (strings) ---- }
  mac_CounterSInit(C);
  Check(mac_CounterSGet(C, 'a') = 0, 'counter missing reads 0 golden');
  Items[0] := 'a';
  Items[1] := 'b';
  Items[2] := 'a';
  Items[3] := 'c';
  Items[4] := 'a';
  Items[5] := 'b';
  mac_CounterSUpdate(C, Items, 6);
  Check(mac_CounterSGet(C, 'a') = 3, 'counter a golden');
  Check(mac_CounterSGet(C, 'b') = 2, 'counter b golden');
  Check(mac_CounterSTotal(C) = 6, 'counter total golden');
  N := mac_CounterSMostCommon(C, 0, KeysOut, CountsOut);
  Check(N = 3, 'most_common length golden');
  Check((KeysOut[0] = 'a') and (CountsOut[0] = 3),
    'most_common first golden');
  Check((KeysOut[1] = 'b') and (CountsOut[1] = 2),
    'most_common second golden');
  N := mac_CounterSMostCommon(C, 1, KeysOut, CountsOut);
  Check((N = 1) and (KeysOut[0] = 'a'), 'most_common n=1 golden');
  N := mac_CounterSElements(C, Elems);
  Check(N = 6, 'elements length golden');
  Check((Elems[0] = 'a') and (Elems[1] = 'a') and (Elems[2] = 'a') and
    (Elems[3] = 'b') and (Elems[4] = 'b') and (Elems[5] = 'c'),
    'elements order golden');

  { ---- ChainMap ---- }
  mac_ChainInit(M);
  Check(mac_ChainMapCount(M) = 1, 'chain one map golden');
  mac_ChainSet(M, 'x', 1.0);
  mac_ChainSet(M, 'y', 2.0);
  Check(mac_ChainPushFront(M), 'chain push front');
  Check(mac_ChainMapCount(M) = 2, 'chain two maps golden');
  Check(mac_ChainGet(M, 'x', V) and (V = 1.0), 'chain sees through golden');
  mac_ChainSet(M, 'x', 99.0);
  Check(mac_ChainGet(M, 'x', V) and (V = 99.0),
    'chain set writes first map golden');
  Check(mac_ChainDelete(M, 'x'), 'chain delete first map');
  Check(mac_ChainGet(M, 'x', V) and (V = 1.0),
    'chain delete reveals parent golden');
  Check(not mac_ChainDelete(M, 'x'),
    'chain delete again fails in first map golden');
  Check(not mac_ChainGet(M, 'missing', V), 'chain missing golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
