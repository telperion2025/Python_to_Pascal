program test_IterUtils;

{ Console test runner for the IterUtils unit.
  Golden values were generated from real CPython 3.12 (itertools) on
  2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, IterUtils;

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

procedure CheckArray(const Expected: array of Double;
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

procedure CheckRows(const ExpectedFlat: array of Double;
  RowLen: Integer; const Actual: TDoubleArrays;
  const What: string);
var
  I, J: Integer;
  Ok: Boolean;
begin
  Ok := (RowLen > 0) and
    (Length(Actual) * RowLen = Length(ExpectedFlat));
  if Ok then
    for I := 0 to High(Actual) do
    begin
      if Length(Actual[I]) <> RowLen then
        Ok := False;
      for J := 0 to RowLen - 1 do
        if Ok and (Actual[I][J] <> ExpectedFlat[I * RowLen + J]) then
          Ok := False;
    end;
  Check(Ok, What);
end;

function LessThan3(const X: Double): Boolean;
begin
  Result := X < 3;
end;

function IsOdd(const X: Double): Boolean;
begin
  Result := Trunc(X) mod 2 <> 0;
end;

function MulFunc(const A, B: Double): Double;
begin
  Result := A * B;
end;

function PowFunc(const A, B: Double): Double;
begin
  Result := MathX.Pow(A, B);
end;

function DecadeKey(const X: Double): Double;
begin
  Result := Trunc(X / 10);
end;

var
  R: TDoubleArray;
  Rows: TDoubleArrays;
  Groups: TGroupArray;
  Pairs: TDoubleArrays;
  Singles: TDoubleArrays;

begin
  PassCount := 0;
  FailCount := 0;

  // === count / cycle / repeat ===

  CountN(10, 5, 4, R);
  CheckArray([10, 15, 20, 25], R, 'count golden');
  CycleN([1, 2], 5, R);
  CheckArray([1, 2, 1, 2, 1], R, 'cycle golden');
  CycleN([], 5, R);
  Check(Length(R) = 0, 'cycle empty golden');
  RepeatValue(7, -1, R);
  Check(Length(R) = 0, 'repeat negative golden');
  RepeatValue(7, 3, R);
  CheckArray([7, 7, 7], R, 'repeat golden');

  // === accumulate ===

  Accumulate([1, 2, 3, 4], R);
  CheckArray([1, 3, 6, 10], R, 'accumulate golden');
  AccumulateInitial([1, 2], 100, R);
  CheckArray([100, 101, 103], R, 'accumulate initial golden');
  AccumulateFunc([1, 2, 3, 4], @MulFunc, R);
  CheckArray([1, 2, 6, 24], R, 'accumulate func golden');
  AccumulateFuncInitial([1, 2], @MulFunc, 10, R);
  CheckArray([10, 10, 20], R, 'accumulate func+initial golden');
  Accumulate([], R);
  Check(Length(R) = 0, 'accumulate empty golden');

  // === chain ===

  Chain2([1, 2], [3], R);
  CheckArray([1, 2, 3], R, 'chain2 golden');
  SetLength(Singles, 3);
  Singles[0] := nil; SetLength(Singles[0], 2);
  Singles[0][0] := 1; Singles[0][1] := 2;
  Singles[1] := nil; SetLength(Singles[1], 1);
  Singles[1][0] := 3;
  Singles[2] := nil;
  ChainAll(Singles, R);
  CheckArray([1, 2, 3], R, 'chain all golden');

  // === combinations / permutations / product ===

  Combinations([10, 20, 30, 40], 2, Rows);
  CheckRows([10, 20, 10, 30, 10, 40, 20, 30, 20, 40, 30, 40], 2, Rows,
    'combinations golden');
  Combinations([1, 2], 0, Rows);
  Check((Length(Rows) = 1) and (Length(Rows[0]) = 0),
    'combinations r=0 golden');
  Combinations([1, 2], 5, Rows);
  Check(Length(Rows) = 0, 'combinations r>len golden');
  CombinationsWithReplacement([10, 20, 30], 2, Rows);
  CheckRows([10, 10, 10, 20, 10, 30, 20, 20, 20, 30, 30, 30], 2, Rows,
    'combinations_with_replacement golden');
  Permutations([10, 20, 30], 2, Rows);
  CheckRows([10, 20, 10, 30, 20, 10, 20, 30, 30, 10, 30, 20], 2, Rows,
    'permutations r=2 golden');
  Permutations([1, 2, 3], Rows);
  CheckRows([1, 2, 3, 1, 3, 2, 2, 1, 3, 2, 3, 1, 3, 1, 2, 3, 2, 1], 3,
    Rows, 'permutations full golden');

  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 1; Pairs[0][1] := 2;
  Pairs[1] := nil; SetLength(Pairs[1], 2);
  Pairs[1][0] := 3; Pairs[1][1] := 4;
  Product(Pairs, Rows);
  CheckRows([1, 3, 1, 4, 2, 3, 2, 4], 2, Rows, 'product golden');
  SetLength(Pairs, 0);
  Product(Pairs, Rows);
  Check((Length(Rows) = 1) and (Length(Rows[0]) = 0),
    'product no inputs golden');
  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 1; Pairs[0][1] := 2;
  Pairs[1] := nil;
  Product(Pairs, Rows);
  Check(Length(Rows) = 0, 'product empty input golden');

  // === compress / predicates ===

  Compress([10, 20, 30, 40], [1, 0, 1], R);
  CheckArray([10, 30], R, 'compress golden');
  DropWhile(@LessThan3, [1, 2, 3, 1], R);
  CheckArray([3, 1], R, 'dropwhile golden');
  TakeWhile(@LessThan3, [1, 2, 3, 1], R);
  CheckArray([1, 2], R, 'takewhile golden');
  FilterFalse(@IsOdd, [1, 2, 3, 4], R);
  CheckArray([2, 4], R, 'filterfalse golden');
  FilterFalse(nil, [0, 1, 2, 0, 3], R);
  CheckArray([0, 0], R, 'filterfalse none golden');

  // === groupby ===

  GroupBy([1, 1, 2, 3, 3, 1], Groups);
  Check((Length(Groups) = 4) and (Groups[0].Key = 1) and
    (Groups[1].Key = 2) and (Groups[2].Key = 3) and
    (Groups[3].Key = 1) and (Length(Groups[0].Items) = 2) and
    (Length(Groups[2].Items) = 2), 'groupby golden');
  GroupBy([10, 11, 20, 21], @DecadeKey, Groups);
  Check((Length(Groups) = 2) and (Groups[0].Key = 1) and
    (Groups[1].Key = 2) and (Length(Groups[0].Items) = 2) and
    (Groups[1].Items[1] = 21), 'groupby key golden');

  // === islice ===

  IsliceRange([0, 1, 2, 3, 4, 5], 1, 5, 2, R);
  CheckArray([1, 3], R, 'islice range golden');
  Islice([0, 1, 2, 3], 2, R);
  CheckArray([0, 1], R, 'islice stop golden');

  // === starmap / tee / zip_longest / pairwise / batched ===

  SetLength(Pairs, 2);
  Pairs[0] := nil; SetLength(Pairs[0], 2);
  Pairs[0][0] := 2; Pairs[0][1] := 3;
  Pairs[1] := nil; SetLength(Pairs[1], 2);
  Pairs[1][0] := 2; Pairs[1][1] := 4;
  Starmap(@PowFunc, Pairs, R);
  CheckArray([8, 16], R, 'starmap golden');

  Tee([1, 2, 3], 2, Rows);
  CheckRows([1, 2, 3, 1, 2, 3], 3, Rows, 'tee golden');

  ZipLongest2([1, 2, 3], [10], -1, Rows);
  CheckRows([1, 10, 2, -1, 3, -1], 2, Rows, 'zip_longest fill golden');
  Pairwise([1, 2, 3, 4], Rows);
  CheckRows([1, 2, 2, 3, 3, 4], 2, Rows, 'pairwise golden');

  Batched([1, 2, 3, 4, 5], 2, Rows);
  Check((Length(Rows) = 3) and (Length(Rows[0]) = 2) and
    (Length(Rows[1]) = 2) and (Length(Rows[2]) = 1) and
    (Rows[2][0] = 5), 'batched golden');
  BatchedStrict([1, 2, 3, 4], 2, Rows);
  Check(Length(Rows) = 2, 'batched strict exact fit golden');

  // === Errors ===

  try
    Combinations([1, 2], -1, Rows);
    Check(False, 'combinations r<0 raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'r must be non-negative',
        'combinations r<0 raises');
  end;
  try
    IsliceRange([0, 1, 2], -1, 2, 1, R);
    Check(False, 'islice negative raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message =
        'Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.',
        'islice negative raises');
  end;
  try
    IsliceRange([0, 1, 2], 0, 3, -1, R);
    Check(False, 'islice neg step raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message =
        'Step for islice() must be a positive integer or None.',
        'islice neg step raises');
  end;
  try
    BatchedStrict([1, 2, 3], 2, Rows);
    Check(False, 'batched strict incomplete raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'batched(): incomplete batch',
        'batched strict incomplete raises');
  end;
  try
    Batched([1], 0, Rows);
    Check(False, 'batched n=0 raises (no exception)');
  except
    on E: EIterError do
      Check(E.Message = 'n must be at least one',
        'batched n=0 raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
