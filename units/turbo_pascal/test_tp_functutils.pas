program test_tp_functutils;

{ Console test runner for the tp_functutils unit (Turbo Pascal).
  Goldens mirror CPython functools (see FPC FunctUtils tests,
  including the lru_cache probe sequence).
  Build: fpc tp_mathx.pas, tp_hashmap.pas, tp_functutils.pas,
  then this test. Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_mathx, tp_hashmap, tp_functutils;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B, OutBuf: tp_DBuffer;
  P: tp_PartialBinary;
  Cache: tp_LRUCache;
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

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff: Double;
begin
  Diff := Expected - Actual;
  if Diff < 0.0 then
    Diff := -Diff;
  Check(Diff <= 1.0E-12, Msg);
end;

procedure Fill1234;
begin
  B.Count := 4;
  B.Data[0] := 1.0;
  B.Data[1] := 2.0;
  B.Data[2] := 3.0;
  B.Data[3] := 4.0;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Fill1234;
  CheckNear(10.0, tp_Reduce(B, tp_OpAdd), 'reduce sum golden');
  CheckNear(24.0, tp_Reduce(B, tp_OpMul), 'reduce product golden');
  CheckNear(106.0, tp_ReduceInit(B, tp_OpAdd, 96.0),
    'reduce initial golden');
  B.Count := 0;
  CheckNear(0.0, tp_Reduce(B, tp_OpAdd), 'reduce empty returns 0');
  Check(tp_FLastError = tp_FErrEmpty, 'reduce empty error code');
  CheckNear(100.0, tp_ReduceInit(B, tp_OpAdd, 100.0),
    'reduce empty with initial golden');

  tp_MakePartialBinary(tp_OpPow, 2.0, P);
  CheckNear(8.0, tp_CallPartialBinaryWith(P, 3.0),
    'partial preset first golden');
  tp_MakePartialBinary2(tp_OpPow, 2.0, 3.0, P);
  CheckNear(8.0, tp_CallPartialBinary(P), 'partial both golden');
  CheckNear(16.0, tp_CallPartialBinaryWith(P, 4.0),
    'partial override golden');
  tp_MakePartialBinary(tp_OpAdd, 1.0, P);
  CheckNear(0.0, tp_CallPartialBinary(P), 'partial missing returns 0');
  Check(tp_FLastError = tp_FErrEmpty, 'partial missing error code');

  B.Count := 3;
  B.Data[0] := 3.0;
  B.Data[1] := 1.0;
  B.Data[2] := 2.0;
  tp_SortWithComparator(B, tp_CmpAsc, OutBuf);
  Check((OutBuf.Data[0] = 1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = 3.0), 'sort ascending golden');
  tp_SortWithComparator(B, tp_CmpDesc, OutBuf);
  Check((OutBuf.Data[0] = 3.0) and (OutBuf.Data[2] = 1.0),
    'sort descending golden');
  B.Count := 4;
  B.Data[0] := 3.0;
  B.Data[1] := -1.0;
  B.Data[2] := 2.0;
  B.Data[3] := -2.0;
  tp_SortByKey(B, tp_KeyAbs, OutBuf);
  Check((OutBuf.Data[0] = -1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = -2.0) and (OutBuf.Data[3] = 3.0),
    'sort by abs stable golden');

  { LRU cache: CPython probe sequence with maxsize=2 on square }
  Check(tp_LRUCreate(tp_FnSquare, 2, Cache), 'lru create ok');
  CheckNear(1.0, tp_LRUCall(Cache, 1.0), 'lru value 1 golden');
  CheckNear(4.0, tp_LRUCall(Cache, 2.0), 'lru value 2 golden');
  CheckNear(1.0, tp_LRUCall(Cache, 1.0), 'lru hit golden');
  CheckNear(9.0, tp_LRUCall(Cache, 3.0), 'lru value 3 golden');
  CheckNear(4.0, tp_LRUCall(Cache, 2.0), 'lru evicted 2 golden');
  CheckNear(1.0, tp_LRUCall(Cache, 1.0), 'lru evicted 1 golden');
  Check(tp_LRUHits(Cache) = 1, 'lru hits golden');
  Check(tp_LRUMisses(Cache) = 5, 'lru misses golden');
  Check(tp_LRUSize(Cache) = 2, 'lru size golden');
  Check(tp_LRUMaxSize(Cache) = 2, 'lru maxsize golden');
  Check(not tp_LRUIsUnbounded(Cache), 'lru bounded golden');

  Check(tp_LRUCreate(tp_FnIdentity, 0, Cache), 'lru0 create ok');
  tp_LRUCall(Cache, 5.0);
  tp_LRUCall(Cache, 5.0);
  Check((tp_LRUHits(Cache) = 0) and (tp_LRUMisses(Cache) = 2) and
    (tp_LRUSize(Cache) = 0), 'lru maxsize0 stats golden');

  Check(tp_LRUCreate(tp_FnIdentity, -3, Cache), 'lru neg create ok');
  Check(tp_LRUMaxSize(Cache) = 0, 'lru negative behaves as 0 golden');

  Check(tp_LRUCreateUnbounded(tp_FnDouble, Cache), 'lru unbounded ok');
  CheckNear(2.0, tp_LRUCall(Cache, 1.0), 'unbounded value golden');
  CheckNear(2.0, tp_LRUCall(Cache, 1.0), 'unbounded hit golden');
  CheckNear(4.0, tp_LRUCall(Cache, 2.0), 'unbounded second golden');
  Check(tp_LRUIsUnbounded(Cache), 'unbounded flag golden');
  tp_LRUClear(Cache);
  Check((tp_LRUHits(Cache) = 0) and (tp_LRUMisses(Cache) = 0) and
    (tp_LRUSize(Cache) = 0), 'lru clear golden');

  Check(tp_LRUCreateDefault(tp_FnIdentity, Cache), 'lru default ok');
  Check(tp_LRUMaxSize(Cache) = 128, 'lru default maxsize golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
