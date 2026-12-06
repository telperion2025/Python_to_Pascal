program test_tp_collections;

{ Console test runner for the tp_collections unit (Turbo Pascal).
  Goldens mirror CPython collections behaviour (see FPC
  CollectionsX tests). Build: fpc tp_hashmap.pas, then
  fpc tp_collections.pas, then this test.
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_hashmap, tp_collections;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: tp_Deque;
  C: tp_CounterS;
  M: tp_ChainMap;
  V: Double;
  Items, KeysOut, Elems: tp_KeyList;
  CountsOut: tp_CountsArray;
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
  tp_DequeInit(D, 0);
  Check(tp_DequeLength(D) = 0, 'deque empty');
  Check(not tp_DequePop(D, V), 'pop empty deque fails');
  Check(tp_LastError = tp_CErrEmpty, 'pop empty error code');
  Check(tp_DequeAppend(D, 1.0), 'append 1');
  Check(tp_DequeAppend(D, 2.0), 'append 2');
  Check(tp_DequeAppendLeft(D, 0.0), 'appendleft 0');
  Check(tp_DequeLength(D) = 3, 'deque length 3');
  Check(tp_DequeGet(D, 0, V) and (V = 0.0), 'deque[0] golden');
  Check(tp_DequeGet(D, -1, V) and (V = 2.0), 'deque[-1] golden');
  Check(tp_DequePop(D, V) and (V = 2.0), 'pop right golden');
  Check(tp_DequePopLeft(D, V) and (V = 0.0), 'pop left golden');
  { deque now [1] }
  tp_DequeAppend(D, 2.0);
  tp_DequeAppend(D, 3.0);
  tp_DequeRotate(D, 1);
  Check(tp_DequeGet(D, 0, V) and (V = 3.0), 'rotate(1) golden');
  Check(tp_DequeGet(D, 2, V) and (V = 2.0), 'rotate(1) tail golden');
  tp_DequeRotate(D, -1);
  Check(tp_DequeGet(D, 0, V) and (V = 1.0), 'rotate(-1) golden');
  tp_DequeReverse(D);
  Check(tp_DequeGet(D, 0, V) and (V = 3.0), 'reverse golden');
  Check(tp_DequeGet(D, 2, V) and (V = 1.0), 'reverse tail golden');
  tp_DequeClear(D);
  Check(tp_DequeLength(D) = 0, 'deque clear');

  { maxlen discards from the opposite end }
  tp_DequeInit(D, 3);
  tp_DequeAppend(D, 1.0);
  tp_DequeAppend(D, 2.0);
  tp_DequeAppend(D, 3.0);
  tp_DequeAppend(D, 4.0);
  Check(tp_DequeLength(D) = 3, 'maxlen length golden');
  Check(tp_DequeGet(D, 0, V) and (V = 2.0), 'maxlen append discards left');
  tp_DequeAppendLeft(D, 0.0);
  Check(tp_DequeGet(D, 0, V) and (V = 0.0), 'maxlen appendleft golden');
  Check(tp_DequeGet(D, 2, V) and (V = 3.0),
    'maxlen appendleft discards right');

  { ---- Counter (strings) ---- }
  tp_CounterSInit(C);
  Check(tp_CounterSGet(C, 'a') = 0, 'counter missing reads 0 golden');
  Items[0] := 'a';
  Items[1] := 'b';
  Items[2] := 'a';
  Items[3] := 'c';
  Items[4] := 'a';
  Items[5] := 'b';
  tp_CounterSUpdate(C, Items, 6);
  Check(tp_CounterSGet(C, 'a') = 3, 'counter a golden');
  Check(tp_CounterSGet(C, 'b') = 2, 'counter b golden');
  Check(tp_CounterSTotal(C) = 6, 'counter total golden');
  N := tp_CounterSMostCommon(C, 0, KeysOut, CountsOut);
  Check(N = 3, 'most_common length golden');
  Check((KeysOut[0] = 'a') and (CountsOut[0] = 3),
    'most_common first golden');
  Check((KeysOut[1] = 'b') and (CountsOut[1] = 2),
    'most_common second golden');
  N := tp_CounterSMostCommon(C, 1, KeysOut, CountsOut);
  Check((N = 1) and (KeysOut[0] = 'a'), 'most_common n=1 golden');
  N := tp_CounterSElements(C, Elems);
  Check(N = 6, 'elements length golden');
  Check((Elems[0] = 'a') and (Elems[1] = 'a') and (Elems[2] = 'a') and
    (Elems[3] = 'b') and (Elems[4] = 'b') and (Elems[5] = 'c'),
    'elements order golden');

  { ---- ChainMap ---- }
  tp_ChainInit(M);
  Check(tp_ChainMapCount(M) = 1, 'chain one map golden');
  tp_ChainSet(M, 'x', 1.0);
  tp_ChainSet(M, 'y', 2.0);
  Check(tp_ChainPushFront(M), 'chain push front');
  Check(tp_ChainMapCount(M) = 2, 'chain two maps golden');
  Check(tp_ChainGet(M, 'x', V) and (V = 1.0), 'chain sees through golden');
  tp_ChainSet(M, 'x', 99.0);
  Check(tp_ChainGet(M, 'x', V) and (V = 99.0),
    'chain set writes first map golden');
  Check(tp_ChainDelete(M, 'x'), 'chain delete first map');
  Check(tp_ChainGet(M, 'x', V) and (V = 1.0),
    'chain delete reveals parent golden');
  Check(not tp_ChainDelete(M, 'x'),
    'chain delete again fails in first map golden');
  Check(not tp_ChainGet(M, 'missing', V), 'chain missing golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
