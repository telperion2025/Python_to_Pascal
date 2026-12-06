program test_mac_iterutils;

{ Console test runner for the mac_iterutils unit (Macintosh Pascal).
  Goldens mirror CPython itertools behaviour (see FPC IterUtils
  tests). Build: fpc test_mac_iterutils.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_iterutils;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, S, OutBuf: mac_Buffer;
  L: mac_BatchList;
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

function BufEq(var X: mac_Buffer; const Expected: array of Double;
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
  mac_BufferInit(A);
  A.Data[0] := 1.0;
  A.Data[1] := 2.0;
  A.Data[2] := 3.0;
  A.Data[3] := 4.0;
  A.Count := 4;
end;

begin
  PassCount := 0;
  FailCount := 0;

  mac_CountN(10.0, 5.0, 3, OutBuf);
  Check(BufEq(OutBuf, [10.0, 15.0, 20.0], 3), 'count golden');
  mac_CountN(0.0, 1.0, -1, OutBuf);
  Check(mac_LastError = mac_ErrNegativeCount, 'count negative error');

  FillA;
  mac_CycleN(A, 6, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0, 1.0, 2.0], 6),
    'cycle golden');
  mac_RepeatValue(9.0, 3, OutBuf);
  Check(BufEq(OutBuf, [9.0, 9.0, 9.0], 3), 'repeat golden');

  FillA;
  mac_Accumulate(A, mac_OpAdd, OutBuf);
  Check(BufEq(OutBuf, [1.0, 3.0, 6.0, 10.0], 4), 'accumulate golden');
  mac_Accumulate(A, mac_OpMul, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 6.0, 24.0], 4), 'accumulate mul golden');
  mac_AccumulateInit(A, mac_OpAdd, 100.0, OutBuf);
  Check(BufEq(OutBuf, [100.0, 101.0, 103.0, 106.0, 110.0], 5),
    'accumulate initial golden');

  mac_BufferInit(B);
  B.Data[0] := 5.0;
  B.Data[1] := 6.0;
  B.Count := 2;
  mac_Chain2(A, B, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6),
    'chain golden');

  mac_BufferInit(S);
  S.Data[0] := 1.0;
  S.Data[1] := 0.0;
  S.Data[2] := 1.0;
  S.Data[3] := 0.0;
  S.Count := 4;
  mac_Compress(A, S, OutBuf);
  Check(BufEq(OutBuf, [1.0, 3.0], 2), 'compress golden');

  mac_BufferInit(A);
  A.Data[0] := -1.0;
  A.Data[1] := -2.0;
  A.Data[2] := 3.0;
  A.Data[3] := -4.0;
  A.Count := 4;
  mac_DropWhile(mac_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [3.0, -4.0], 2), 'dropwhile golden');
  mac_TakeWhile(mac_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [-1.0, -2.0], 2), 'takewhile golden');
  mac_FilterFalse(mac_PredNegative, A, OutBuf);
  Check(BufEq(OutBuf, [3.0], 1), 'filterfalse golden');

  FillA;
  mac_IsliceRange(A, 1, 4, 2, OutBuf);
  Check(BufEq(OutBuf, [2.0, 4.0], 2), 'islice step golden');
  mac_IsliceRange(A, 0, 99, 1, OutBuf);
  Check(BufEq(OutBuf, [1.0, 2.0, 3.0, 4.0], 4), 'islice clamp golden');
  mac_IsliceRange(A, -1, 4, 1, OutBuf);
  Check(mac_LastError = mac_ErrIslice, 'islice negative error');

  mac_Pairwise(A, L);
  Check(L.Count = 3, 'pairwise count golden');
  Check((L.Batches[0].Data[0] = 1.0) and
    (L.Batches[0].Data[1] = 2.0) and
    (L.Batches[2].Data[0] = 3.0) and
    (L.Batches[2].Data[1] = 4.0), 'pairwise values golden');

  mac_Batched(A, 3, False, L);
  Check(L.Count = 2, 'batched count golden');
  Check(L.Batches[1].Count = 1, 'batched ragged golden');
  mac_Batched(A, 3, True, L);
  Check(mac_LastError = mac_ErrIncompleteBatch, 'batched strict error');

  mac_BufferInit(B);
  B.Data[0] := 10.0;
  B.Count := 1;
  mac_ZipLongest2(A, B, -1.0, L);
  Check(L.Count = 4, 'zip_longest count golden');
  Check((L.Batches[1].Data[1] = -1.0) and
    (L.Batches[3].Data[0] = 4.0), 'zip_longest fill golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
