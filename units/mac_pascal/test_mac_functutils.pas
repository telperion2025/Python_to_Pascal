program test_mac_functutils;

{ Console test runner for the mac_functutils unit (Macintosh Pascal).
  Goldens mirror CPython functools (see FPC FunctUtils tests,
  including the lru_cache probe sequence).
  Build: fpc mac_mathx.pas, mac_hashmap.pas, mac_functutils.pas,
  then this test. Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_mathx, mac_hashmap, mac_functutils;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B, OutBuf: mac_DBuffer;
  P: mac_PartialBinary;
  Cache: mac_LRUCache;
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
  CheckNear(10.0, mac_Reduce(B, mac_OpAdd), 'reduce sum golden');
  CheckNear(24.0, mac_Reduce(B, mac_OpMul), 'reduce product golden');
  CheckNear(106.0, mac_ReduceInit(B, mac_OpAdd, 96.0),
    'reduce initial golden');
  B.Count := 0;
  CheckNear(0.0, mac_Reduce(B, mac_OpAdd), 'reduce empty returns 0');
  Check(mac_FLastError = mac_FErrEmpty, 'reduce empty error code');
  CheckNear(100.0, mac_ReduceInit(B, mac_OpAdd, 100.0),
    'reduce empty with initial golden');

  mac_MakePartialBinary(mac_OpPow, 2.0, P);
  CheckNear(8.0, mac_CallPartialBinaryWith(P, 3.0),
    'partial preset first golden');
  mac_MakePartialBinary2(mac_OpPow, 2.0, 3.0, P);
  CheckNear(8.0, mac_CallPartialBinary(P), 'partial both golden');
  CheckNear(16.0, mac_CallPartialBinaryWith(P, 4.0),
    'partial override golden');
  mac_MakePartialBinary(mac_OpAdd, 1.0, P);
  CheckNear(0.0, mac_CallPartialBinary(P), 'partial missing returns 0');
  Check(mac_FLastError = mac_FErrEmpty, 'partial missing error code');

  B.Count := 3;
  B.Data[0] := 3.0;
  B.Data[1] := 1.0;
  B.Data[2] := 2.0;
  mac_SortWithComparator(B, mac_CmpAsc, OutBuf);
  Check((OutBuf.Data[0] = 1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = 3.0), 'sort ascending golden');
  mac_SortWithComparator(B, mac_CmpDesc, OutBuf);
  Check((OutBuf.Data[0] = 3.0) and (OutBuf.Data[2] = 1.0),
    'sort descending golden');
  B.Count := 4;
  B.Data[0] := 3.0;
  B.Data[1] := -1.0;
  B.Data[2] := 2.0;
  B.Data[3] := -2.0;
  mac_SortByKey(B, mac_KeyAbs, OutBuf);
  Check((OutBuf.Data[0] = -1.0) and (OutBuf.Data[1] = 2.0) and
    (OutBuf.Data[2] = -2.0) and (OutBuf.Data[3] = 3.0),
    'sort by abs stable golden');

  { LRU cache: CPython probe sequence with maxsize=2 on square }
  Check(mac_LRUCreate(mac_FnSquare, 2, Cache), 'lru create ok');
  CheckNear(1.0, mac_LRUCall(Cache, 1.0), 'lru value 1 golden');
  CheckNear(4.0, mac_LRUCall(Cache, 2.0), 'lru value 2 golden');
  CheckNear(1.0, mac_LRUCall(Cache, 1.0), 'lru hit golden');
  CheckNear(9.0, mac_LRUCall(Cache, 3.0), 'lru value 3 golden');
  CheckNear(4.0, mac_LRUCall(Cache, 2.0), 'lru evicted 2 golden');
  CheckNear(1.0, mac_LRUCall(Cache, 1.0), 'lru evicted 1 golden');
  Check(mac_LRUHits(Cache) = 1, 'lru hits golden');
  Check(mac_LRUMisses(Cache) = 5, 'lru misses golden');
  Check(mac_LRUSize(Cache) = 2, 'lru size golden');
  Check(mac_LRUMaxSize(Cache) = 2, 'lru maxsize golden');
  Check(not mac_LRUIsUnbounded(Cache), 'lru bounded golden');

  Check(mac_LRUCreate(mac_FnIdentity, 0, Cache), 'lru0 create ok');
  mac_LRUCall(Cache, 5.0);
  mac_LRUCall(Cache, 5.0);
  Check((mac_LRUHits(Cache) = 0) and (mac_LRUMisses(Cache) = 2) and
    (mac_LRUSize(Cache) = 0), 'lru maxsize0 stats golden');

  Check(mac_LRUCreate(mac_FnIdentity, -3, Cache), 'lru neg create ok');
  Check(mac_LRUMaxSize(Cache) = 0, 'lru negative behaves as 0 golden');

  Check(mac_LRUCreateUnbounded(mac_FnDouble, Cache), 'lru unbounded ok');
  CheckNear(2.0, mac_LRUCall(Cache, 1.0), 'unbounded value golden');
  CheckNear(2.0, mac_LRUCall(Cache, 1.0), 'unbounded hit golden');
  CheckNear(4.0, mac_LRUCall(Cache, 2.0), 'unbounded second golden');
  Check(mac_LRUIsUnbounded(Cache), 'unbounded flag golden');
  mac_LRUClear(Cache);
  Check((mac_LRUHits(Cache) = 0) and (mac_LRUMisses(Cache) = 0) and
    (mac_LRUSize(Cache) = 0), 'lru clear golden');

  Check(mac_LRUCreateDefault(mac_FnIdentity, Cache), 'lru default ok');
  Check(mac_LRUMaxSize(Cache) = 128, 'lru default maxsize golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
