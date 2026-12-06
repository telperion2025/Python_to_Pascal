program test_lisa_functutils;

{ Console test runner for the lisa_functutils unit (Lisa Pascal).
  Goldens mirror CPython functools (see FPC FunctUtils tests,
  including the lru_cache probe sequence).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_mathx, lisa_hashmap, lisa_functutils;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B, OutBuf: lisa_DBuffer;
  P: lisa_PartialBinary;
  Cache: lisa_LRUCache;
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
  CheckNear(10.0, lisa_Reduce(B, lisa_OpAdd), 'reduce sum golden');
  CheckNear(24.0, lisa_Reduce(B, lisa_OpMul), 'reduce product golden');
  CheckNear(106.0, lisa_ReduceInit(B, lisa_OpAdd, 96.0),
    'reduce initial golden');
  B.Count := 0;
  CheckNear(0.0, lisa_Reduce(B, lisa_OpAdd), 'reduce empty returns 0');
  Check(lisa_FLastError = lisa_FErrEmpty, 'reduce empty error code');
  CheckNear(100.0, lisa_ReduceInit(B, lisa_OpAdd, 100.0),
    'reduce empty with initial golden');

  lisa_MakePartialBinary(lisa_OpPow, 2.0, P);
  CheckNear(8.0, lisa_CallPartialBinaryWith(P, 3.0),
    'partial preset first golden');
  lisa_MakePartialBinary2(lisa_OpPow, 2.0, 3.0, P);
  CheckNear(8.0, lisa_CallPartialBinary(P), 'partial both golden');
  CheckNear(16.0, lisa_CallPartialBinaryWith(P, 4.0),
    'partial override golden');
  lisa_MakePartialBinary(lisa_OpAdd, 1.0, P);
  CheckNear(0.0, lisa_CallPartialBinary(P), 'partial missing returns 0');
  Check(lisa_FLastError = lisa_FErrEmpty, 'partial missing error code');

  B.Count := 3;
  B.Data[0] := 3.0;
  B.Data[1] := 1.0;
  B.Data[2] := 2.0;
  lisa_SortWithComparator(B, lisa_CmpAsc, OutBuf);
  Check((OutBuf.Data[0] = 1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = 3.0), 'sort ascending golden');
  lisa_SortWithComparator(B, lisa_CmpDesc, OutBuf);
  Check((OutBuf.Data[0] = 3.0) and (OutBuf.Data[2] = 1.0),
    'sort descending golden');
  B.Count := 4;
  B.Data[0] := 3.0;
  B.Data[1] := -1.0;
  B.Data[2] := 2.0;
  B.Data[3] := -2.0;
  lisa_SortByKey(B, lisa_KeyAbs, OutBuf);
  Check((OutBuf.Data[0] = -1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = -2.0) and (OutBuf.Data[3] = 3.0),
    'sort by abs stable golden');

  { LRU cache: CPython probe sequence with maxsize=2 on square }
  Check(lisa_LRUCreate(lisa_FnSquare, 2, Cache), 'lru create ok');
  CheckNear(1.0, lisa_LRUCall(Cache, 1.0), 'lru value 1 golden');
  CheckNear(4.0, lisa_LRUCall(Cache, 2.0), 'lru value 2 golden');
  CheckNear(1.0, lisa_LRUCall(Cache, 1.0), 'lru hit golden');
  CheckNear(9.0, lisa_LRUCall(Cache, 3.0), 'lru value 3 golden');
  CheckNear(4.0, lisa_LRUCall(Cache, 2.0), 'lru evicted 2 golden');
  CheckNear(1.0, lisa_LRUCall(Cache, 1.0), 'lru evicted 1 golden');
  Check(lisa_LRUHits(Cache) = 1, 'lru hits golden');
  Check(lisa_LRUMisses(Cache) = 5, 'lru misses golden');
  Check(lisa_LRUSize(Cache) = 2, 'lru size golden');
  Check(lisa_LRUMaxSize(Cache) = 2, 'lru maxsize golden');
  Check(not lisa_LRUIsUnbounded(Cache), 'lru bounded golden');

  Check(lisa_LRUCreate(lisa_FnIdentity, 0, Cache), 'lru0 create ok');
  lisa_LRUCall(Cache, 5.0);
  lisa_LRUCall(Cache, 5.0);
  Check((lisa_LRUHits(Cache) = 0) and (lisa_LRUMisses(Cache) = 2) and
    (lisa_LRUSize(Cache) = 0), 'lru maxsize0 stats golden');

  Check(lisa_LRUCreate(lisa_FnIdentity, -3, Cache), 'lru neg create ok');
  Check(lisa_LRUMaxSize(Cache) = 0, 'lru negative behaves as 0 golden');

  Check(lisa_LRUCreateUnbounded(lisa_FnDouble, Cache), 'lru unbounded ok');
  CheckNear(2.0, lisa_LRUCall(Cache, 1.0), 'unbounded value golden');
  CheckNear(2.0, lisa_LRUCall(Cache, 1.0), 'unbounded hit golden');
  CheckNear(4.0, lisa_LRUCall(Cache, 2.0), 'unbounded second golden');
  Check(lisa_LRUIsUnbounded(Cache), 'unbounded flag golden');
  lisa_LRUClear(Cache);
  Check((lisa_LRUHits(Cache) = 0) and (lisa_LRUMisses(Cache) = 0) and
    (lisa_LRUSize(Cache) = 0), 'lru clear golden');

  Check(lisa_LRUCreateDefault(lisa_FnIdentity, Cache), 'lru default ok');
  Check(lisa_LRUMaxSize(Cache) = 128, 'lru default maxsize golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
