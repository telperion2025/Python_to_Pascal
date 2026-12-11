program bench_ndarray;
{ NDArray benchmark: arange(1M) * 1.5 + 2.25, sum. FPC side uses the
  NDArray unit; Python side uses NumPy. See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, NDArray;
const
  N = 1000000;
  REPS = 20;
var
  Rep: Integer;
  T0: QWord;
  TotalMs: Int64;
  A, B: TNDArray;
  S: Double;
begin
  TotalMs := 0;
  S := 0;
  for Rep := 1 to REPS do
  begin
    T0 := GetTickCount64;
    A := NDArrayArange(0, N, 1);
    B := NDArrayAddScalar(NDArrayMulScalar(A, 1.5), 2.25);
    S := NDArraySumAll(B);
    TotalMs := TotalMs + (GetTickCount64 - T0);
  end;
  WriteLn('ndarray_fpc: n=', N, ' avg_ms=', Format('%.1f', [TotalMs / REPS]),
    ' sum=', Format('%.4f', [S]));
end.
