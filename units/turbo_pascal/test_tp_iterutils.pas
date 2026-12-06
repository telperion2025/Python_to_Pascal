program test_tp_iterutils;

{ Console test runner for the tp_iterutils unit (Turbo Pascal).
  Goldens mirror CPython itertools behaviour (see FPC IterUtils
  tests). Build: fpc test_tp_iterutils.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_iterutils;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, S, OutBuf: tp_Buffer;
  L, OutList: tp_BatchList;
  Groups: tp_GroupList;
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

function BufEq(var X: tp_Buffer; const Expected: array of Double;
  N: Integer): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := X.Count = N;
  if Ok then
    for I := 0 to N - 1 do
      if X.Data[I] <> Expected[I] then
        Ok := False;
  BufEq := Ok;
end;

procedure FillA;
begin
  tp_BufferInit(A);
  A.Data[0] := 1.0;
  A.Data[1] := 2.0;
  A.Data[2] := 3.0;
  A.Data[3] := 4.0;
  A.Count := 4;
end;

begin
  PassCount := 0;
  FailCount := 0;

  tp_CountN(10.0, 5.0, 3, OutBuf);
  Check(BufEq(OutBuf, [10.0, 15.0, 20.0], 3), 'count golden');
  tp_CountN(0.0, 1.0, -1, OutBuf);
  Check(tp_LastError = tp_ErrNegativeCount, 'count negative error');

  FillA;
  tp_CycleN(A, 6, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0, 1.0, 2.0], 6),
    'cycle golden');
  tp_RepeatValue(9.0, 3, OutBuf);
  Check(BufEq(OutBuf, [9.0, 9.0, 9.0], 3), 'repeat golden');

  FillA;
  tp_Accumulate(A, tp_OpAdd, OutBuf);
  Check(BufEq(OutBuf, [1.0, 3.0, 6.0, 10.0], 4), 'accumulate golden');
  tp_Accumulate(A, tp_OpMul, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 6.0, 24.0], 4), 'accumulate mul golden');
  tp_AccumulateInit(A, tp_OpAdd, 100.0, OutBuf);
  Check(BufEq(OutBuf, [100.0, 101.0, 103.0, 106.0, 110.0], 5),
    'accumulate initial golden');

  tp_BufferInit(B);
  B.Data[0] := 5.0;
  B.Data[1] := 6.0;
  B.Count := 2;
  tp_Chain2(A, B, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6),
    'chain golden');

  tp_BufferInit(S);
  S.Data[0] := 1.0;
  S.Data[1] := 0.0;
  S.Data[2] := 1.0;
  S.Data[3] := 0.0;
  S.Count := 4;
  tp_Compress(A, S, OutBuf);
  Check(BufEq(OutBuf, [1.0, 3.0], 2), 'compress golden');

  tp_BufferInit(A);
  A.Data[0] := -1.0;
  A.Data[1] := -2.0;
  A.Data[2] := 3.0;
  A.Data[3] := -4.0;
  A.Count := 4;
  tp_DropWhile(tp_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [3.0, -4.0], 2), 'dropwhile golden');
  tp_TakeWhile(tp_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [-1.0, -2.0], 2), 'takewhile golden');
  tp_FilterFalse(tp_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [3.0], 1), 'filterfalse golden');

  FillA;
  tp_IsliceRange(A, 1, 4, 2, OutBuf);
  Check(BufEq(OutBuf, [2.0, 4.0], 2), 'islice step golden');
  tp_IsliceRange(A, 0, 99, 1, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0], 4), 'islice clamp golden');
  tp_IsliceRange(A, -1, 4, 1, OutBuf);
  Check(tp_LastError = tp_ErrIslice, 'islice negative error');

  tp_Pairwise(A, L);
  Check(L.Count = 3, 'pairwise count golden');
  Check((L.Batches[0].Data[0] = 1.0) and
    (L.Batches[0].Data[1] = 2.0) and
    (L.Batches[2].Data[0] = 3.0) and
    (L.Batches[2].Data[1] = 4.0), 'pairwise values golden');

  tp_Batched(A, 3, False, L);
  Check(L.Count = 2, 'batched count golden');
  Check(L.Batches[1].Count = 1, 'batched ragged golden');
  tp_Batched(A, 3, True, L);
  Check(tp_LastError = tp_ErrIncompleteBatch, 'batched strict error');

  tp_BufferInit(B);
  B.Data[0] := 10.0;
  B.Count := 1;
  tp_ZipLongest2(A, B, -1.0, L);
  Check(L.Count = 4, 'zip_longest count golden');
  Check((L.Batches[1].Data[1] = -1.0) and
    (L.Batches[3].Data[0] = 4.0), 'zip_longest fill golden');

  { Combinations / permutations / product / groupby / starmap }
  B.Count := 4;
  B.Data[0] := 1.0;
  B.Data[1] := 2.0;
  B.Data[2] := 3.0;
  B.Data[3] := 4.0;
  tp_Combinations(B, 2, L);
  Check(L.Count = 6, 'combinations count golden');
  Check((L.Batches[5].Data[0] = 3.0) and
    (L.Batches[5].Data[1] = 4.0), 'combinations last golden');
  tp_CombinationsWithReplacement(B, 2, L);
  Check(L.Count = 10, 'combinations_with_replacement count golden');
  Check((L.Batches[9].Data[0] = 4.0) and
    (L.Batches[9].Data[1] = 4.0), 'cwr last golden');
  B.Count := 3;
  tp_Permutations(B, 2, L);
  Check(L.Count = 6, 'permutations count golden');
  Check((L.Batches[3].Data[0] = 2.0) and
    (L.Batches[3].Data[1] = 3.0), 'permutations order golden');
  tp_Permutations(B, 3, L);
  Check(L.Count = 6, 'permutations full count golden');

  L.Count := 2;
  tp_BufferInit(L.Batches[0]);
  tp_BufferAppend(L.Batches[0], 1.0);
  tp_BufferAppend(L.Batches[0], 2.0);
  tp_BufferInit(L.Batches[1]);
  tp_BufferAppend(L.Batches[1], 3.0);
  tp_BufferAppend(L.Batches[1], 4.0);
  tp_Product(L, OutList);
  Check(OutList.Count = 4, 'product count golden');
  Check((OutList.Batches[2].Data[0] = 2.0) and
    (OutList.Batches[2].Data[1] = 3.0), 'product order golden');

  B.Count := 5;
  B.Data[0] := 1.0;
  B.Data[1] := 1.0;
  B.Data[2] := 2.0;
  B.Data[3] := 3.0;
  B.Data[4] := 3.0;
  tp_GroupBy(B, tp_PredTruthy, Groups);
  Check(Groups.Count = 3, 'groupby count golden');
  Check((Groups.Groups[0].Key = 1.0) and
    (Groups.Groups[0].Items.Count = 2) and
    (Groups.Groups[2].Items.Count = 2), 'groupby values golden');

  L.Count := 2;
  tp_BufferInit(L.Batches[0]);
  tp_BufferAppend(L.Batches[0], 2.0);
  tp_BufferAppend(L.Batches[0], 3.0);
  tp_BufferInit(L.Batches[1]);
  tp_BufferAppend(L.Batches[1], 3.0);
  tp_BufferAppend(L.Batches[1], 2.0);
  tp_Starmap(tp_OpPow, L, OutBuf);
  Check((OutBuf.Count = 2) and (OutBuf.Data[0] = 8.0) and
    (OutBuf.Data[1] = 9.0), 'starmap golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
