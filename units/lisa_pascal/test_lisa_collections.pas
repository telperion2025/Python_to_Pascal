program test_lisa_collections;

{ Console test runner for the lisa_collections unit (Lisa Pascal).
  Goldens mirror CPython collections behaviour (see FPC
  CollectionsX tests). NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_hashmap, lisa_collections;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: lisa_Deque;
  C: lisa_CounterS;
  M: lisa_ChainMap;
  V: Double;
  Items, KeysOut, Elems: lisa_KeyList;
  CountsOut: lisa_CountsArray;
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
  lisa_DequeInit(D, 0);
  Check(lisa_DequeLength(D) = 0, 'deque empty');
  Check(not lisa_DequePop(D, V), 'pop empty deque fails');
  Check(lisa_LastError = lisa_CErrEmpty, 'pop empty error code');
  Check(lisa_DequeAppend(D, 1.0), 'append 1');
  Check(lisa_DequeAppend(D, 2.0), 'append 2');
  Check(lisa_DequeAppendLeft(D, 0.0), 'appendleft 0');
  Check(lisa_DequeLength(D) = 3, 'deque length 3');
  Check(lisa_DequeGet(D, 0, V) and (V = 0.0), 'deque[0] golden');
  Check(lisa_DequeGet(D, -1, V) and (V = 2.0), 'deque[-1] golden');
  Check(lisa_DequePop(D, V) and (V = 2.0), 'pop right golden');
  Check(lisa_DequePopLeft(D, V) and (V = 0.0), 'pop left golden');
  { deque now [1] }
  lisa_DequeAppend(D, 2.0);
  lisa_DequeAppend(D, 3.0);
  lisa_DequeRotate(D, 1);
  Check(lisa_DequeGet(D, 0, V) and (V = 3.0), 'rotate(1) golden');
  Check(lisa_DequeGet(D, 2, V) and (V = 2.0), 'rotate(1) tail golden');
  lisa_DequeRotate(D, -1);
  Check(lisa_DequeGet(D, 0, V) and (V = 1.0), 'rotate(-1) golden');
  lisa_DequeReverse(D);
  Check(lisa_DequeGet(D, 0, V) and (V = 3.0), 'reverse golden');
  Check(lisa_DequeGet(D, 2, V) and (V = 1.0), 'reverse tail golden');
  lisa_DequeClear(D);
  Check(lisa_DequeLength(D) = 0, 'deque clear');

  { maxlen discards from the opposite end }
  lisa_DequeInit(D, 3);
  lisa_DequeAppend(D, 1.0);
  lisa_DequeAppend(D, 2.0);
  lisa_DequeAppend(D, 3.0);
  lisa_DequeAppend(D, 4.0);
  Check(lisa_DequeLength(D) = 3, 'maxlen length golden');
  Check(lisa_DequeGet(D, 0, V) and (V = 2.0), 'maxlen append discards left');
  lisa_DequeAppendLeft(D, 0.0);
  Check(lisa_DequeGet(D, 0, V) and (V = 0.0), 'maxlen appendleft golden');
  Check(lisa_DequeGet(D, 2, V) and (V = 3.0),
    'maxlen appendleft discards right');

  { ---- Counter (strings) ---- }
  lisa_CounterSInit(C);
  Check(lisa_CounterSGet(C, 'a') = 0, 'counter missing reads 0 golden');
  Items[0] := 'a';
  Items[1] := 'b';
  Items[2] := 'a';
  Items[3] := 'c';
  Items[4] := 'a';
  Items[5] := 'b';
  lisa_CounterSUpdate(C, Items, 6);
  Check(lisa_CounterSGet(C, 'a') = 3, 'counter a golden');
  Check(lisa_CounterSGet(C, 'b') = 2, 'counter b golden');
  Check(lisa_CounterSTotal(C) = 6, 'counter total golden');
  N := lisa_CounterSMostCommon(C, 0, KeysOut, CountsOut);
  Check(N = 3, 'most_common length golden');
  Check((KeysOut[0] = 'a') and (CountsOut[0] = 3),
    'most_common first golden');
  Check((KeysOut[1] = 'b') and (CountsOut[1] = 2),
    'most_common second golden');
  N := lisa_CounterSMostCommon(C, 1, KeysOut, CountsOut);
  Check((N = 1) and (KeysOut[0] = 'a'), 'most_common n=1 golden');
  N := lisa_CounterSElements(C, Elems);
  Check(N = 6, 'elements length golden');
  Check((Elems[0] = 'a') and (Elems[1] = 'a') and (Elems[2] = 'a') and
    (Elems[3] = 'b') and (Elems[4] = 'b') and (Elems[5] = 'c'),
    'elements order golden');

  { ---- ChainMap ---- }
  lisa_ChainInit(M);
  Check(lisa_ChainMapCount(M) = 1, 'chain one map golden');
  lisa_ChainSet(M, 'x', 1.0);
  lisa_ChainSet(M, 'y', 2.0);
  Check(lisa_ChainPushFront(M), 'chain push front');
  Check(lisa_ChainMapCount(M) = 2, 'chain two maps golden');
  Check(lisa_ChainGet(M, 'x', V) and (V = 1.0), 'chain sees through golden');
  lisa_ChainSet(M, 'x', 99.0);
  Check(lisa_ChainGet(M, 'x', V) and (V = 99.0),
    'chain set writes first map golden');
  Check(lisa_ChainDelete(M, 'x'), 'chain delete first map');
  Check(lisa_ChainGet(M, 'x', V) and (V = 1.0),
    'chain delete reveals parent golden');
  Check(not lisa_ChainDelete(M, 'x'),
    'chain delete again fails in first map golden');
  Check(not lisa_ChainGet(M, 'missing', V), 'chain missing golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
