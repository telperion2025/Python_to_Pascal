program test_FunctUtils;

{ Console test runner for the FunctUtils unit.
  Golden values were generated from real CPython 3.12 (Lib/functools.py)
  on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, MathX, FunctUtils;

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

function AddFunc(const A, B: Double): Double;
begin
  Result := A + B;
end;

function MulFunc(const A, B: Double): Double;
begin
  Result := A * B;
end;

function PowFunc(const A, B: Double): Double;
begin
  Result := MathX.Pow(A, B);
end;

function CmpAsc(const A, B: Double): Integer;
begin
  if A < B then
    Result := -1
  else if A > B then
    Result := 1
  else
    Result := 0;
end;

function CmpDesc(const A, B: Double): Integer;
begin
  if A > B then
    Result := -1
  else if A < B then
    Result := 1
  else
    Result := 0;
end;

function AbsKey(const X: Double): Double;
begin
  Result := MathX.Fabs(X);
end;

var
  R: TDoubleArray;
  P2: TPartialBinary;

begin
  PassCount := 0;
  FailCount := 0;

  // === reduce goldens ===

  Check(Reduce([1, 2, 3, 4], @AddFunc) = 10, 'reduce sum golden');
  Check(Reduce([1, 2, 3, 4], @MulFunc) = 24, 'reduce product golden');
  Check(ReduceInit([1, 2, 3], @AddFunc, 100) = 106,
    'reduce with initial golden');
  Check(ReduceInit([], @AddFunc, 100) = 100,
    'reduce empty with initial golden');
  Check(Reduce([5], @AddFunc) = 5, 'reduce single golden');

  // === partial goldens ===

  P2 := MakePartialBinary(@PowFunc, 2);
  Check(CallPartialBinaryWith(P2, 3) = 8, 'partial preset first arg golden');
  P2 := MakePartialBinary2(@PowFunc, 2, 3);
  Check(CallPartialBinary(P2) = 8, 'partial preset both args golden');
  Check(CallPartialBinaryWith(P2, 4) = 16,
    'partial call-time arg overrides preset golden');

  // === cmp_to_key / sort goldens ===

  SortWithComparator([3, 1, 2], @CmpAsc, R);
  CheckArray([1, 2, 3], R, 'sort ascending comparator golden');
  SortWithComparator([3, 1, 2], @CmpDesc, R);
  CheckArray([3, 2, 1], R, 'sort descending comparator golden');
  SortByKey([3, -1, 2, -2], @AbsKey, R);
  CheckArray([-1, 2, -2, 3], R, 'sort by abs key stable golden');
  SortByKey([3, 1, 2], nil, R);
  CheckArray([1, 2, 3], R, 'sort by identity key golden');
  SortByKey([], @AbsKey, R);
  Check(Length(R) = 0, 'sort empty golden');

  // === Errors ===

  try
    Reduce([], @AddFunc);
    Check(False, 'reduce empty raises (no exception)');
  except
    on E: EFunctError do
      Check(E.Message =
        'reduce() of empty sequence with no initial value',
        'reduce empty raises');
  end;
  try
    Reduce([1], nil);
    Check(False, 'reduce nil func raises (no exception)');
  except
    on E: EFunctError do
      Check(True, 'reduce nil func raises');
  end;
  try
    P2 := MakePartialBinary(@PowFunc, 2);
    CallPartialBinary(P2);
    Check(False, 'partial missing arg raises (no exception)');
  except
    on E: EFunctError do
      Check(E.Message = 'partial requires 2 arguments',
        'partial missing arg raises');
  end;
  try
    SortWithComparator([1], nil, R);
    Check(False, 'sort nil comparator raises (no exception)');
  except
    on E: EFunctError do
      Check(True, 'sort nil comparator raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
