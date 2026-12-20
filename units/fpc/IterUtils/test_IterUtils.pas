program test_IterUtils;

{ Console test runner for the IterUtils unit.
  Golden values were generated from real CPython 3.12 (itertools) on
  2026-12-06, plus 3000 recorded cases in itertools_goldens.inc
  (src/itertools_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Json, PyTypes, IterUtils;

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

{$I itertools_goldens.inc}

function ItSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function ItHex(const H: string): Double;
var
  Bits: QWord;
begin
  Bits := QWord(StrToInt64('$' + H));
  Move(Bits, Result, SizeOf(Double));
end;

function ItList(const S: string): TDoubleArray;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  P := ItSplit(S, ',');
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := ItHex(P[I]);
end;

{ a list of lists joined by ';' (an empty string is no lists; an
  empty list between separators is kept) }
function ItLists(const S: string): TDoubleArrays;
var
  P: TStringArray;
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  P := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = ';') then
    begin
      SetLength(P, Length(P) + 1);
      P[High(P)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := ItList(P[I]);
end;

function ItShow(const A: TDoubleArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + PythonFloatRepr(A[I]);
  end;
end;

function ItShow2(const R: TDoubleArrays): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(R) do
  begin
    if I > 0 then
      Result := Result + '|';
    Result := Result + ItShow(R[I]);
  end;
end;

function PredPos(const X: Double): Boolean;
begin
  Result := X > 0;
end;

function PredLt2(const X: Double): Boolean;
begin
  Result := X < 2;
end;

function PredInt(const X: Double): Boolean;
begin
  Result := X = Int(X);
end;

function FnAdd(const A, B: Double): Double;
begin
  Result := A + B;
end;

function FnMul(const A, B: Double): Double;
begin
  Result := A * B;
end;

function FnSub(const A, B: Double): Double;
begin
  Result := A - B;
end;

{ Python max(a, b)/min(a, b): the first argument wins ties }
function FnMax(const A, B: Double): Double;
begin
  if B > A then
    Result := B
  else
    Result := A;
end;

function FnMin(const A, B: Double): Double;
begin
  if B < A then
    Result := B
  else
    Result := A;
end;

{ float(math.floor(x)) }
function KeyFloor(const X: Double): Double;
begin
  Result := System.Int(X);
  if X < Result then
    Result := Result - 1.0;
  if Result = 0 then
    Result := 0.0;
end;

function KeyAbs(const X: Double): Double;
begin
  Result := Abs(X);
end;

function CopySignD(X, Y: Double): Double;
var
  Bits: QWord;
begin
  X := Abs(X);
  Move(Y, Bits, SizeOf(Bits));
  if (Bits shr 63) = 1 then
    Result := -X
  else
    Result := X;
end;

{ Python float floor division x // 2 (floatobject.c _float_div_mod) }
function KeyHalf(const X: Double): Double;
const
  W = 2.0;
var
  Md, Dv, FloorDiv: Double;
begin
  Md := MathX.Fmod(X, W);
  Dv := (X - Md) / W;
  if Md <> 0 then
  begin
    if (W < 0) <> (Md < 0) then
      Dv := Dv - 1.0;
  end;
  if Dv <> 0 then
  begin
    FloorDiv := System.Int(Dv);
    if Dv < FloorDiv then
      FloorDiv := FloorDiv - 1.0;
    if Dv - FloorDiv > 0.5 then
      FloorDiv := FloorDiv + 1.0;
  end
  else
    FloorDiv := CopySignD(0.0, X / W);
  Result := FloorDiv;
end;

function ItPred(const N: string): TUnaryFunc;
begin
  if N = 'pos' then
    Result := @PredPos
  else if N = 'lt2' then
    Result := @PredLt2
  else
    Result := @PredInt;
end;

function ItFunc(const N: string): TBinaryFunc;
begin
  if N = 'add' then
    Result := @FnAdd
  else if N = 'mul' then
    Result := @FnMul
  else if N = 'sub' then
    Result := @FnSub
  else if N = 'max' then
    Result := @FnMax
  else
    Result := @FnMin;
end;

function ItRun(const Op: string): string;
var
  F: TStringArray;
  R: TDoubleArray;
  RR: TDoubleArrays;
  G: TGroupArray;
  I: Integer;
  Key: TKeyFunc;
begin
  F := ItSplit(Op + #1, #1);
  if F[0] = 'count' then
  begin
    CountN(ItHex(F[1]), ItHex(F[2]), StrToInt(F[3]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'cycle' then
  begin
    CycleN(ItList(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'repeat' then
  begin
    RepeatValue(ItHex(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'acc' then
  begin
    Accumulate(ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'acci' then
  begin
    AccumulateInitial(ItList(F[1]), ItHex(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'accf' then
  begin
    AccumulateFunc(ItList(F[1]), ItFunc(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'accfi' then
  begin
    AccumulateFuncInitial(ItList(F[1]), ItFunc(F[2]), ItHex(F[3]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'chain' then
  begin
    ChainAll(ItLists(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'comb' then
  begin
    Combinations(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'cwr' then
  begin
    CombinationsWithReplacement(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'perm' then
  begin
    Permutations(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'permall' then
  begin
    Permutations(ItList(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'product' then
  begin
    Product(ItLists(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'compress' then
  begin
    Compress(ItList(F[1]), ItList(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'dropwhile' then
  begin
    DropWhile(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'takewhile' then
  begin
    TakeWhile(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'filterfalse' then
  begin
    FilterFalse(ItPred(F[2]), ItList(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'groupby' then
  begin
    if F[2] = 'floor' then
      Key := @KeyFloor
    else if F[2] = 'abs' then
      Key := @KeyAbs
    else if F[2] = 'half' then
      Key := @KeyHalf
    else
      Key := nil;
    GroupBy(ItList(F[1]), Key, G);
    Result := '';
    for I := 0 to High(G) do
    begin
      if I > 0 then
        Result := Result + '|';
      Result := Result + PythonFloatRepr(G[I].Key) + ':' +
        ItShow(G[I].Items);
    end;
  end
  else if F[0] = 'islice' then
  begin
    Islice(ItList(F[1]), StrToInt(F[2]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'isliceR' then
  begin
    IsliceRange(ItList(F[1]), StrToInt(F[2]), StrToInt(F[3]),
      StrToInt(F[4]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'starmap' then
  begin
    Starmap(ItFunc(F[2]), ItLists(F[1]), R);
    Result := ItShow(R);
  end
  else if F[0] = 'tee' then
  begin
    Tee(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'ziplong' then
  begin
    ZipLongestAll(ItLists(F[1]), ItHex(F[2]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'pairwise' then
  begin
    Pairwise(ItList(F[1]), RR);
    Result := ItShow2(RR);
  end
  else if F[0] = 'batched' then
  begin
    Batched(ItList(F[1]), StrToInt(F[2]), RR);
    Result := ItShow2(RR);
  end
  else
    Result := 'BAD OP ' + F[0];
end;

procedure TestGoldens;
var
  N: Integer;
  Got: string;
begin
  for N := 0 to ItGoldenCount - 1 do
  begin
    try
      Got := ItRun(ItGoldenOps[N]);
    except
      on E: EIterError do
        Got := 'ERR ' + E.Message;
    end;
    if Got <> ItGoldenExpected[N] then
      Check(False, Format('golden %d %s (expected [%s], got [%s])',
        [N, StringReplace(ItGoldenOps[N], #1, ' ', [rfReplaceAll]),
         ItGoldenExpected[N], Got]))
    else
      Check(True, '');
  end;
end;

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

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
