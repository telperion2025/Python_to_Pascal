program bench_sort;
{ Integer sort benchmark: 1M LCG values. FPC side uses an in-bench
  quicksort (no sort unit exists yet); Python side uses built-in
  sorted() (Timsort in C). See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils;
const
  N = 1000000;
  REPS = 5;
var
  A, Orig: array of Integer;
  I, Rep: Integer;
  State: Cardinal;
  T0: QWord;
  TotalMs: Int64;
  Checksum: Int64;

procedure QuickSort(L, R: Integer);
var
  I, J, P, T: Integer;
begin
  I := L; J := R; P := A[(L + R) div 2];
  repeat
    while A[I] < P do Inc(I);
    while A[J] > P do Dec(J);
    if I <= J then
    begin
      T := A[I]; A[I] := A[J]; A[J] := T;
      Inc(I); Dec(J);
    end;
  until I > J;
  if L < J then QuickSort(L, J);
  if I < R then QuickSort(I, R);
end;

begin
  SetLength(Orig, N);
  State := 123456789;
  for I := 0 to N - 1 do
  begin
    State := State * 1103515245 + 12345;
    Orig[I] := Integer((State shr 16) and $7FFF);
  end;
  TotalMs := 0;
  for Rep := 1 to REPS do
  begin
    A := Copy(Orig);
    T0 := GetTickCount64;
    QuickSort(0, N - 1);
    TotalMs := TotalMs + (GetTickCount64 - T0);
  end;
  Checksum := 0;
  for I := 0 to N - 1 do
    Checksum := Checksum + Int64(A[I]) * (I + 1);
  WriteLn('sort_fpc: n=', N, ' avg_ms=', Format('%.1f', [TotalMs / REPS]),
    ' checksum=', Checksum);
end.
