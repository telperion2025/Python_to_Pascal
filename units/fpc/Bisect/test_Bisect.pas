program test_Bisect;

{ Console test runner for the Bisect unit.
  Known-answer golden values were generated from real CPython 3.12
  (Modules/_bisectmodule.c semantics) on 2026-12-06. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, Bisect;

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

procedure CheckInt(Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected %d, got %d)', [Expected, Actual]));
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
  Check(Ok, What + Format(' (length %d, expected %d)',
    [Length(Actual), Length(Expected)]));
end;

function AbsKey(const Value: Double): Double;
begin
  Result := Abs(Value);
end;

var
  A: TDoubleArray;

begin
  PassCount := 0;
  FailCount := 0;

  // === bisect_left / bisect_right goldens ===

  CheckInt(0, BisectLeft([1, 2, 2, 3], 0.0), 'bisect_left below all');
  CheckInt(0, BisectRight([1, 2, 2, 3], 0.0), 'bisect_right below all');
  CheckInt(1, BisectLeft([1, 2, 2, 3], 2.0), 'bisect_left dup golden');
  CheckInt(3, BisectRight([1, 2, 2, 3], 2.0), 'bisect_right dup golden');
  CheckInt(3, BisectLeft([1, 2, 2, 3], 2.5), 'bisect_left between golden');
  CheckInt(3, BisectRight([1, 2, 2, 3], 2.5), 'bisect_right between golden');
  CheckInt(4, BisectLeft([1, 2, 2, 3], 4.0), 'bisect_left above all');
  CheckInt(4, BisectRight([1, 2, 2, 3], 4.0), 'bisect_right above all');
  CheckInt(3, Bisect.Bisect([1, 2, 2, 3], 2.0), 'bisect alias = bisect_right golden');

  // empty and one-element boundaries
  CheckInt(0, BisectLeft([], 1.0), 'bisect_left empty');
  CheckInt(0, BisectLeft([5], 5.0), 'bisect_left single equal');
  CheckInt(1, BisectRight([5], 5.0), 'bisect_right single equal');
  CheckInt(0, BisectLeft([5], 4.0), 'bisect_left single below');
  CheckInt(1, BisectLeft([5], 6.0), 'bisect_left single above');

  // lo/hi slicing
  CheckInt(2, BisectLeft([1, 2, 2, 3], 2.0, 2), 'bisect_left lo=2 golden');
  CheckInt(2, BisectRight([1, 2, 2, 3], 3.0, 0, 2), 'bisect_right hi=2 golden');
  CheckInt(3, BisectLeft([1, 2, 2, 3], 2.0, 3, 1), 'bisect_left lo>hi golden');
  CheckInt(5, BisectLeft([1, 2, 2, 3], 2.0, 5), 'bisect_left lo>len golden');
  CheckInt(1, BisectLeft([1, 2, 2, 3], 2.0, 0, -1), 'bisect_left explicit hi=-1');

  // hi past the end: CPython only raises if a probe actually lands
  // out of range; searching below all values probes in-range mids only.
  CheckInt(0, BisectLeft([1, 2, 3], 0.0, 0, 4), 'bisect_left hi>len no-probe golden');

  // === key= goldens (key applies to elements, not to x, in bisect_*) ===

  CheckInt(2, BisectLeft([1, -1, 2, -2, 3], 2.0, 0, -1, @AbsKey),
    'bisect_left key=abs golden');
  CheckInt(4, BisectRight([1, -1, 2, -2, 3], 2.0, 0, -1, @AbsKey),
    'bisect_right key=abs golden');
  CheckInt(2, BisectLeft([1, -1, 2, -2, 3], 1.5, 0, -1, @AbsKey),
    'bisect_left key=abs 1.5 golden');

  // === insort goldens ===

  SetLength(A, 0);
  Insort(A, 3.0);
  Insort(A, 1.0);
  Insort(A, 2.0);
  CheckArray([1, 2, 3], A, 'insort sequence into empty');

  A := nil;
  InsortRight(A, 2.0);
  InsortRight(A, 1.0);
  InsortLeft(A, 2.0);
  CheckArray([1, 2, 2], A, 'insort left/right mix');

  SetLength(A, 4);
  A[0] := 1; A[1] := 2; A[2] := 2; A[3] := 3;
  InsortRight(A, 2.0);
  CheckArray([1, 2, 2, 2, 3], A, 'insort_right duplicate golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := -2; A[2] := 3;
  InsortLeft(A, 2.0, 0, -1, @AbsKey);
  CheckArray([1, 2, -2, 3], A, 'insort_left key=abs golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := -2; A[2] := 3;
  InsortRight(A, 2.0, 0, -1, @AbsKey);
  CheckArray([1, -2, 2, 3], A, 'insort_right key=abs golden');

  SetLength(A, 3);
  A[0] := 1; A[1] := 2; A[2] := 3;
  Insort(A, 2.5, 0, 2);
  CheckArray([1, 2, 2.5, 3], A, 'insort lo/hi golden');

  SetLength(A, 2);
  A[0] := 1; A[1] := 2;
  Insort(A, 9.0, 5);
  CheckArray([1, 2, 9], A, 'insort lo>len clamps to append golden');

  // === Exceptions ===

  try
    BisectLeft([1, 2, 3], 2.0, -1);
    Check(False, 'bisect_left lo<0 raises (no exception)');
  except
    on E: EBisectError do
      Check(E.Message = 'lo must be non-negative', 'bisect_left lo<0 raises');
  end;

  try
    BisectRight([1, 2, 3], 99.0, 0, 4);
    Check(False, 'bisect_right hi probe out of range raises (no exception)');
  except
    on E: EBisectError do
      Check(E.Message = 'list index out of range',
        'bisect_right hi probe out of range raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
