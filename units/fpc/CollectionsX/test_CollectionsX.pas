program test_CollectionsX;

{ Console test runner for the CollectionsX unit.
  Golden values were generated from real CPython 3.12 (collections) on
  2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, HashMap, CollectionsX;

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

procedure CheckDoubles(const Expected: array of Double;
  const Actual: TDoubleArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

procedure CheckStrings(const Expected: array of string;
  const Actual: TStringArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

function FortyTwo: Double;
begin
  Result := 42;
end;

var
  D: TDeque;
  C: TCounterD;
  CS: TCounterS;
  DD: TDefaultDict;
  CM: TChainMap;
  M1, M2: THashMap;
  R: TDoubleArray;
  RS: TStringArray;
  KeysD: TDoubleArray;
  KeysS: TStringArray;
  Counts: TInt64Array;
  V: Double;

begin
  PassCount := 0;
  FailCount := 0;

  // === deque goldens ===

  D := NewDeque();
  DequeAppend(D, 1);
  DequeAppend(D, 2);
  DequeAppend(D, 3);
  Check(DequeLength(D) = 3, 'deque length golden');
  Check(DequePop(D) = 3, 'deque pop golden');
  Check(DequePopLeft(D) = 1, 'deque popleft golden');
  D := NewDeque();
  DequeExtendLeft(D, [1, 2, 3]);
  Check(DequeGet(D, 0) = 3, 'deque extendleft[0] golden');
  Check(DequeGet(D, 2) = 1, 'deque extendleft[2] golden');
  D := NewDeque();
  DequeExtend(D, [1, 2, 3]);
  DequeRotate(D);
  Check((DequeGet(D, 0) = 3) and (DequeGet(D, 1) = 1),
    'deque rotate right golden');
  DequeRotate(D, -1);
  Check((DequeGet(D, 0) = 1) and (DequeGet(D, 2) = 3),
    'deque rotate left golden');
  D := NewDeque(3);
  DequeExtend(D, [1, 2, 3]);
  DequeAppend(D, 4);
  Check((DequeLength(D) = 3) and (DequeGet(D, 0) = 2) and
    (DequeGet(D, 2) = 4), 'deque maxlen append golden');
  DequeAppendLeft(D, 0);
  Check((DequeGet(D, 0) = 0) and (DequeGet(D, 2) = 3),
    'deque maxlen appendleft golden');
  Check(DequeCount(D, 2) = 1, 'deque count golden');
  DequeRemove(D, 2);
  Check(DequeLength(D) = 2, 'deque remove golden');
  Check(DequeGet(D, -1) = 3, 'deque negative index golden');
  DequeReverse(D);
  Check(DequeGet(D, 0) = 3, 'deque reverse golden');

  // === Counter (Double) goldens ===

  C := CounterFromDoubles([1, 1, 2]);
  Check(CounterGetD(C, 1) = 2, 'counter count golden');
  Check(CounterGetD(C, 99) = 0, 'counter missing reads 0 golden');
  Check(CounterTotalD(C) = 3, 'counter total golden');
  CounterMostCommonAllD(C, KeysD, Counts);
  Check((Length(KeysD) = 2) and (KeysD[0] = 1) and (Counts[0] = 2) and
    (KeysD[1] = 2) and (Counts[1] = 1), 'counter most_common golden');
  CounterMostCommonD(C, 0, KeysD, Counts);
  Check(Length(KeysD) = 0, 'counter most_common(0) golden');
  CounterMostCommonD(C, -1, KeysD, Counts);
  Check(Length(KeysD) = 0, 'counter most_common(-1) golden');
  CounterElementsD(C, R);
  CheckDoubles([1, 1, 2], R, 'counter elements golden');
  CounterSubtractFrom(C, [1, 1, 1]);
  Check(CounterGetD(C, 1) = -1, 'counter subtract keeps negative golden');
  CounterElementsD(C, R);
  CheckDoubles([2], R, 'counter elements after subtract golden');

  C := CounterAddOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 3) and (CounterGetD(C, 2) = 1) and
    (CounterGetD(C, 3) = 1), 'counter add op golden');
  C := CounterMaxOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 2) and (CounterGetD(C, 3) = 1),
    'counter or op golden');
  C := CounterMinOpD(CounterFromDoubles([1, 1, 2]),
    CounterFromDoubles([1, 3]));
  Check((CounterGetD(C, 1) = 1) and (CounterGetD(C, 2) = 0) and
    (CounterGetD(C, 3) = 0), 'counter and op golden');

  // === Counter (string) goldens ===

  CS := CounterFromStrings(['b', 'a', 'b', 'c', 'a', 'b']);
  Check(CounterGetS(CS, 'b') = 3, 'counterS count golden');
  CounterMostCommonAllS(CS, KeysS, Counts);
  CheckStrings(['b', 'a', 'c'], KeysS, 'counterS most_common order golden');
  CounterElementsS(CS, RS);
  CheckStrings(['b', 'b', 'b', 'a', 'a', 'c'], RS,
    'counterS elements golden');

  // === defaultdict / ChainMap goldens ===

  DD := NewDefaultDict(@FortyTwo);
  Check(DefaultDictGet(DD, 7) = 42, 'defaultdict factory inserts golden');
  Check(DefaultDictGet(DD, 7) = 42, 'defaultdict stored golden');
  DefaultDictSet(DD, 7, 5);
  Check(DefaultDictGet(DD, 7) = 5, 'defaultdict set golden');
  DD := NewDefaultDict(nil);
  Check(DefaultDictGet(DD, 1) = 0, 'defaultdict nil factory is 0 golden');

  HashMapInit(M1);
  HashMapPutDouble(M1, 1, 10);
  HashMapPutDouble(M1, 2, 20);
  HashMapInit(M2);
  HashMapPutDouble(M2, 2, 99);
  HashMapPutDouble(M2, 3, 30);
  CM := NewChainMap(M2);
  ChainMapNewChild(CM, M1);
  Check(ChainMapGetDouble(CM, 2, V) and (V = 20),
    'chainmap first map wins golden');
  Check(ChainMapGetDouble(CM, 3, V) and (V = 30),
    'chainmap falls through golden');
  Check(not ChainMapGetDouble(CM, 9, V), 'chainmap missing golden');
  ChainMapPutDouble(CM, 2, 21);
  Check(ChainMapGetDouble(CM, 2, V) and (V = 21),
    'chainmap put writes first map golden');

  // === Errors ===

  D := NewDeque();
  try
    DequePop(D);
    Check(False, 'deque pop empty raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'pop from an empty deque',
        'deque pop empty raises');
  end;
  try
    DequePopLeft(D);
    Check(False, 'deque popleft empty raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'pop from an empty deque',
        'deque popleft empty raises');
  end;
  try
    NewDeque(-1);
    Check(False, 'deque maxlen<0 raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'maxlen must be non-negative',
        'deque maxlen<0 raises');
  end;
  try
    D := NewDeque();
    DequeAppend(D, 1);
    DequeRemove(D, 9);
    Check(False, 'deque remove missing raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'deque.remove(x): x not in deque',
        'deque remove missing raises');
  end;
  try
    D := NewDeque();
    DequeAppend(D, 1);
    DequeGet(D, 5);
    Check(False, 'deque index oob raises (no exception)');
  except
    on E: ECollectionsError do
      Check(E.Message = 'deque index out of range',
        'deque index oob raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
