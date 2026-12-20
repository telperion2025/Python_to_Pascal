unit IterUtils;

{ IterUtils - Free Pascal port of Python's itertools module.

  Translated from CPython Modules/_itertoolsmodule.c (3.12 branch,
  SHA 40533a4), per the Python_to_Pascal doctrine: translate the source
  as closely as possible; documented behaviour fills gaps. See
  NOTICE.md for attribution and the change summary (PSF-2.0; full
  license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Eager evaluation over Double arrays replaces Python's lazy
      iterators: count/cycle/repeat take an explicit take-count N,
      chain/product/etc materialise their full output. Element order
      and values match CPython at every position.
    - zip_longest's fillvalue is a Double (0.0 in the no-fill
      overload) where Python uses None.
    - dropwhile/takewhile require a non-nil predicate function
      (filterfalse accepts nil = truthiness, as filterfalse(None)).
    - starmap applies its binary function to the first two elements
      of each item.
    - Errors map to EIterError with CPython 3.12 message strings.
    - groupby compares keys by value; CPython's identity shortcut
      (the same NaN object twice is one group) has no Double
      equivalent, so a NaN key always starts a new group.
    - BatchedStrict is batched(strict=True) from CPython 3.13, an
      addition beyond the 3.12 API.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EIterError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TDoubleArrays = array of TDoubleArray;
  TUnaryFunc = function(const X: Double): Boolean;
  TBinaryFunc = function(const A, B: Double): Double;
  TKeyFunc = function(const X: Double): Double;

  TGroup = record
    Key: Double;
    Items: TDoubleArray;
  end;
  TGroupArray = array of TGroup;

procedure CountN(Start, Step: Double; N: Integer;
  out Result: TDoubleArray);
procedure CycleN(const A: array of Double; N: Integer;
  out Result: TDoubleArray);
procedure RepeatValue(X: Double; Times: Integer;
  out Result: TDoubleArray);

procedure Accumulate(const A: array of Double;
  out Result: TDoubleArray);
procedure AccumulateInitial(const A: array of Double;
  Initial: Double; out Result: TDoubleArray);
procedure AccumulateFunc(const A: array of Double; Func: TBinaryFunc;
  out Result: TDoubleArray);
procedure AccumulateFuncInitial(const A: array of Double;
  Func: TBinaryFunc; Initial: Double; out Result: TDoubleArray);

procedure Chain2(const A, B: array of Double;
  out Result: TDoubleArray);
procedure ChainAll(const Inputs: array of TDoubleArray;
  out Result: TDoubleArray);

procedure Combinations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
procedure CombinationsWithReplacement(const A: array of Double;
  R: Integer; out Result: TDoubleArrays);
procedure Permutations(const A: array of Double;
  out Result: TDoubleArrays);
procedure Permutations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
procedure Product(const Inputs: array of TDoubleArray;
  out Result: TDoubleArrays);

procedure Compress(const Data, Selectors: array of Double;
  out Result: TDoubleArray);
procedure DropWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
procedure TakeWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
procedure FilterFalse(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);

procedure GroupBy(const A: array of Double; KeyFunc: TKeyFunc;
  out Groups: TGroupArray);
procedure GroupBy(const A: array of Double; out Groups: TGroupArray);

procedure Islice(const A: array of Double; Stop: Integer;
  out Result: TDoubleArray);
procedure IsliceRange(const A: array of Double;
  Start, Stop, Step: Integer; out Result: TDoubleArray);

procedure Starmap(Func: TBinaryFunc;
  const Pairs: array of TDoubleArray; out Result: TDoubleArray);
procedure Tee(const A: array of Double; N: Integer;
  out Copies: TDoubleArrays);
procedure ZipLongest2(const A, B: array of Double; Fill: Double;
  out Result: TDoubleArrays);
procedure ZipLongest2(const A, B: array of Double;
  out Result: TDoubleArrays);
procedure ZipLongestAll(const Inputs: array of TDoubleArray;
  Fill: Double; out Result: TDoubleArrays);
procedure Pairwise(const A: array of Double;
  out Result: TDoubleArrays);
procedure Batched(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
procedure BatchedStrict(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);

implementation

uses
  MathX;

// ---- Infinite iterators (eager, take-count) -----------------------------

procedure CountN(Start, Step: Double; N: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
  Cnt: Double;
begin
  Result := nil;
  if N <= 0 then
    Exit;
  SetLength(Result, N);
  { count_next (slow mode): return cnt, then cnt = cnt + step, so
    floats accumulate by repeated addition }
  Cnt := Start;
  for I := 0 to N - 1 do
  begin
    Result[I] := Cnt;
    Cnt := Cnt + Step;
  end;
end;

procedure CycleN(const A: array of Double; N: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  Result := nil;
  if (Length(A) = 0) or (N <= 0) then
    Exit;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := A[I mod Length(A)];
end;

procedure RepeatValue(X: Double; Times: Integer;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  Result := nil;
  if Times <= 0 then
    Exit;
  SetLength(Result, Times);
  for I := 0 to Times - 1 do
    Result[I] := X;
end;

// ---- Accumulate ------------------------------------------------------------

procedure AccumulateCore(const A: array of Double; Func: TBinaryFunc;
  HasFunc: Boolean; HasInitial: Boolean; Initial: Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Acc: Double;
begin
  Result := nil;
  if HasInitial then
  begin
    SetLength(Result, Length(A) + 1);
    Result[0] := Initial;
    Acc := Initial;
    for I := 0 to High(A) do
    begin
      if HasFunc then
        Acc := Func(Acc, A[I])
      else
        Acc := Acc + A[I];
      Result[I + 1] := Acc;
    end;
  end
  else
  begin
    if Length(A) = 0 then
      Exit;
    SetLength(Result, Length(A));
    Result[0] := A[0];
    Acc := A[0];
    for I := 1 to High(A) do
    begin
      if HasFunc then
        Acc := Func(Acc, A[I])
      else
        Acc := Acc + A[I];
      Result[I] := Acc;
    end;
  end;
end;

procedure Accumulate(const A: array of Double;
  out Result: TDoubleArray);
begin
  AccumulateCore(A, nil, False, False, 0.0, Result);
end;

procedure AccumulateInitial(const A: array of Double;
  Initial: Double; out Result: TDoubleArray);
begin
  AccumulateCore(A, nil, False, True, Initial, Result);
end;

procedure AccumulateFunc(const A: array of Double; Func: TBinaryFunc;
  out Result: TDoubleArray);
begin
  if not Assigned(Func) then
    raise EIterError.Create('accumulate func must not be nil');
  AccumulateCore(A, Func, True, False, 0.0, Result);
end;

procedure AccumulateFuncInitial(const A: array of Double;
  Func: TBinaryFunc; Initial: Double; out Result: TDoubleArray);
begin
  if not Assigned(Func) then
    raise EIterError.Create('accumulate func must not be nil');
  AccumulateCore(A, Func, True, True, Initial, Result);
end;

// ---- Chain -------------------------------------------------------------------

procedure ChainAll(const Inputs: array of TDoubleArray;
  out Result: TDoubleArray);
var
  I, J, Total: Integer;
begin
  Result := nil;
  Total := 0;
  for I := 0 to High(Inputs) do
    Inc(Total, Length(Inputs[I]));
  SetLength(Result, Total);
  J := 0;
  for I := 0 to High(Inputs) do
  begin
    if Length(Inputs[I]) > 0 then
      Move(Inputs[I][0], Result[J], Length(Inputs[I]) * SizeOf(Double));
    Inc(J, Length(Inputs[I]));
  end;
end;

procedure Chain2(const A, B: array of Double;
  out Result: TDoubleArray);
var
  Inputs: array of TDoubleArray = nil;
begin
  SetLength(Inputs, 2);
  SetLength(Inputs[0], Length(A));
  if Length(A) > 0 then
    Move(A[0], Inputs[0][0], Length(A) * SizeOf(Double));
  SetLength(Inputs[1], Length(B));
  if Length(B) > 0 then
    Move(B[0], Inputs[1][0], Length(B) * SizeOf(Double));
  ChainAll(Inputs, Result);
end;

// ---- Combinations / permutations (index DFS, lexicographic) -----------------

procedure Combinations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  I: Integer;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Start, Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    for K := Start to Length(A) - (R - Depth) do
    begin
      Idx[Depth] := K;
      Gen(K + 1, Depth + 1);
    end;
  end;

begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  if R = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  if R > Length(A) then
    Exit;
  SetLength(Idx, R);
  for I := 0 to R - 1 do
    Idx[I] := I;
  Gen(0, 0);
end;

procedure CombinationsWithReplacement(const A: array of Double;
  R: Integer; out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Start, Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    for K := Start to Length(A) - 1 do
    begin
      Idx[Depth] := K;
      Gen(K, Depth + 1);
    end;
  end;

begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  if R = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  if Length(A) = 0 then
    Exit;
  SetLength(Idx, R);
  Gen(0, 0);
end;

procedure Permutations(const A: array of Double; R: Integer;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  Used: array of Boolean = nil;

  procedure Emit;
  var
    K: Integer;
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], R);
    for K := 0 to R - 1 do
      Result[High(Result)][K] := A[Idx[K]];
  end;

  procedure Gen(Depth: Integer);
  var
    K: Integer;
  begin
    if Depth = R then
    begin
      Emit;
      Exit;
    end;
    for K := 0 to Length(A) - 1 do
      if not Used[K] then
      begin
        Used[K] := True;
        Idx[Depth] := K;
        Gen(Depth + 1);
        Used[K] := False;
      end;
  end;

var
  I: Integer;
begin
  Result := nil;
  if R < 0 then
    raise EIterError.Create('r must be non-negative');
  if R = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  if R > Length(A) then
    Exit;
  SetLength(Idx, R);
  SetLength(Used, Length(A));
  for I := 0 to High(Used) do
    Used[I] := False;
  Gen(0);
end;

procedure Permutations(const A: array of Double;
  out Result: TDoubleArrays);
begin
  Permutations(A, Length(A), Result);
end;

// ---- Product ----------------------------------------------------------------

procedure Product(const Inputs: array of TDoubleArray;
  out Result: TDoubleArrays);
var
  Idx: array of Integer = nil;
  I, J: Integer;
  Total: Integer;
  Empty: Boolean;
begin
  Result := nil;
  if Length(Inputs) = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := nil;
    Exit;
  end;
  Empty := False;
  Total := 1;
  for I := 0 to High(Inputs) do
  begin
    if Length(Inputs[I]) = 0 then
      Empty := True;
    Total := Total * Length(Inputs[I]);
  end;
  if Empty then
    Exit;
  SetLength(Idx, Length(Inputs));
  for I := 0 to High(Idx) do
    Idx[I] := 0;
  SetLength(Result, Total);
  for I := 0 to Total - 1 do
  begin
    SetLength(Result[I], Length(Inputs));
    for J := 0 to High(Inputs) do
      Result[I][J] := Inputs[J][Idx[J]];
    { increment odometer, rightmost fastest }
    for J := High(Idx) downto 0 do
    begin
      Inc(Idx[J]);
      if Idx[J] < Length(Inputs[J]) then
        Break;
      Idx[J] := 0;
    end;
  end;
end;

// ---- Compress / predicates ---------------------------------------------------

procedure Compress(const Data, Selectors: array of Double;
  out Result: TDoubleArray);
var
  I, N: Integer;
begin
  Result := nil;
  N := Length(Data);
  if Length(Selectors) < N then
    N := Length(Selectors);
  for I := 0 to N - 1 do
    if MathX.IsNaN(Selectors[I]) or (Selectors[I] <> 0.0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Data[I];
    end;
end;

procedure DropWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Dropping: Boolean;
begin
  if not Assigned(Pred) then
    raise EIterError.Create('dropwhile predicate must not be nil');
  Result := nil;
  Dropping := True;
  for I := 0 to High(A) do
  begin
    if Dropping and Pred(A[I]) then
      Continue;
    Dropping := False;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

procedure TakeWhile(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
begin
  if not Assigned(Pred) then
    raise EIterError.Create('takewhile predicate must not be nil');
  Result := nil;
  for I := 0 to High(A) do
  begin
    if not Pred(A[I]) then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

procedure FilterFalse(Pred: TUnaryFunc; const A: array of Double;
  out Result: TDoubleArray);
var
  I: Integer;
  Keep: Boolean;
begin
  Result := nil;
  for I := 0 to High(A) do
  begin
    if Assigned(Pred) then
      Keep := not Pred(A[I])
    else
      Keep := (not MathX.IsNaN(A[I])) and (A[I] = 0.0);
    if Keep then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := A[I];
    end;
  end;
end;

// ---- GroupBy -------------------------------------------------------------------

procedure GroupBy(const A: array of Double; KeyFunc: TKeyFunc;
  out Groups: TGroupArray);
var
  I: Integer;
  K, PrevKey: Double;
  NewGroup: Boolean;
begin
  Groups := nil;
  PrevKey := 0.0;
  for I := 0 to High(A) do
  begin
    if Assigned(KeyFunc) then
      K := KeyFunc(A[I])
    else
      K := A[I];
    if Length(Groups) = 0 then
      NewGroup := True
    else if MathX.IsNaN(K) or MathX.IsNaN(PrevKey) then
      NewGroup := True
    else
      NewGroup := K <> PrevKey;
    if NewGroup then
    begin
      SetLength(Groups, Length(Groups) + 1);
      Groups[High(Groups)].Key := K;
      Groups[High(Groups)].Items := nil;
    end;
    SetLength(Groups[High(Groups)].Items,
      Length(Groups[High(Groups)].Items) + 1);
    Groups[High(Groups)].Items[High(Groups[High(Groups)].Items)] :=
      A[I];
    PrevKey := K;
  end;
end;

procedure GroupBy(const A: array of Double; out Groups: TGroupArray);
begin
  GroupBy(A, nil, Groups);
end;

// ---- Islice ----------------------------------------------------------------------

{ islice_new argument checks, in CPython's order: a stop of -1
  (PyNumber_AsSsize_t's error value) gets the "Stop argument"
  message; other negative indices get the "Indices" message }
procedure CheckIsliceIndices(Start, Stop, Step: Integer);
begin
  if Stop = -1 then
    raise EIterError.Create(
      'Stop argument for islice() must be None or an integer: 0 <= x <= sys.maxsize.');
  if (Start < 0) or (Stop < -1) then
    raise EIterError.Create(
      'Indices for islice() must be None or an integer: 0 <= x <= sys.maxsize.');
  if Step < 1 then
    raise EIterError.Create(
      'Step for islice() must be a positive integer or None.');
end;

procedure IsliceRange(const A: array of Double;
  Start, Stop, Step: Integer; out Result: TDoubleArray);
var
  I: Integer;
begin
  CheckIsliceIndices(Start, Stop, Step);
  Result := nil;
  I := Start;
  while I < Stop do
  begin
    if I > High(A) then
      Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
    Inc(I, Step);
  end;
end;

procedure Islice(const A: array of Double; Stop: Integer;
  out Result: TDoubleArray);
begin
  IsliceRange(A, 0, Stop, 1, Result);
end;

// ---- Starmap / tee / zip_longest / pairwise / batched ----------------------------

procedure Starmap(Func: TBinaryFunc;
  const Pairs: array of TDoubleArray; out Result: TDoubleArray);
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EIterError.Create('starmap func must not be nil');
  Result := nil;
  SetLength(Result, Length(Pairs));
  for I := 0 to High(Pairs) do
  begin
    if Length(Pairs[I]) < 2 then
      raise EIterError.Create(
        'starmap requires at least 2 elements per item');
    Result[I] := Func(Pairs[I][0], Pairs[I][1]);
  end;
end;

procedure Tee(const A: array of Double; N: Integer;
  out Copies: TDoubleArrays);
var
  I, J: Integer;
begin
  Copies := nil;
  if N < 0 then
    raise EIterError.Create('n must be >= 0');
  SetLength(Copies, N);
  for I := 0 to N - 1 do
  begin
    SetLength(Copies[I], Length(A));
    for J := 0 to High(A) do
      Copies[I][J] := A[J];
  end;
end;

procedure ZipLongestAll(const Inputs: array of TDoubleArray;
  Fill: Double; out Result: TDoubleArrays);
var
  I, J, MaxLen: Integer;
begin
  Result := nil;
  MaxLen := 0;
  for I := 0 to High(Inputs) do
    if Length(Inputs[I]) > MaxLen then
      MaxLen := Length(Inputs[I]);
  if MaxLen = 0 then
    Exit;
  SetLength(Result, MaxLen);
  for I := 0 to MaxLen - 1 do
  begin
    SetLength(Result[I], Length(Inputs));
    for J := 0 to High(Inputs) do
      if I <= High(Inputs[J]) then
        Result[I][J] := Inputs[J][I]
      else
        Result[I][J] := Fill;
  end;
end;

procedure ZipLongest2(const A, B: array of Double; Fill: Double;
  out Result: TDoubleArrays);
var
  Inputs: array of TDoubleArray = nil;
begin
  SetLength(Inputs, 2);
  SetLength(Inputs[0], Length(A));
  if Length(A) > 0 then
    Move(A[0], Inputs[0][0], Length(A) * SizeOf(Double));
  SetLength(Inputs[1], Length(B));
  if Length(B) > 0 then
    Move(B[0], Inputs[1][0], Length(B) * SizeOf(Double));
  ZipLongestAll(Inputs, Fill, Result);
end;

procedure ZipLongest2(const A, B: array of Double;
  out Result: TDoubleArrays);
begin
  ZipLongest2(A, B, 0.0, Result);
end;

procedure Pairwise(const A: array of Double;
  out Result: TDoubleArrays);
var
  I: Integer;
begin
  Result := nil;
  if Length(A) < 2 then
    Exit;
  SetLength(Result, Length(A) - 1);
  for I := 0 to Length(A) - 2 do
  begin
    SetLength(Result[I], 2);
    Result[I][0] := A[I];
    Result[I][1] := A[I + 1];
  end;
end;

procedure BatchedCore(const A: array of Double; N: Integer;
  Strict: Boolean; out Result: TDoubleArrays);
var
  I, J, Start: Integer;
begin
  Result := nil;
  if N < 1 then
    raise EIterError.Create('n must be at least one');
  Start := 0;
  while Start < Length(A) do
  begin
    SetLength(Result, Length(Result) + 1);
    SetLength(Result[High(Result)], 0);
    for J := 0 to N - 1 do
    begin
      if Start + J > High(A) then
      begin
        if Strict then
          raise EIterError.Create('batched(): incomplete batch');
        Break;
      end;
      SetLength(Result[High(Result)], Length(Result[High(Result)]) + 1);
      Result[High(Result)][High(Result[High(Result)])] := A[Start + J];
    end;
    Inc(Start, N);
  end;
  { strict with exact fit is fine; empty input yields no batches }
end;

procedure Batched(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
begin
  BatchedCore(A, N, False, Result);
end;

procedure BatchedStrict(const A: array of Double; N: Integer;
  out Result: TDoubleArrays);
begin
  BatchedCore(A, N, True, Result);
end;

end.
