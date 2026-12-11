program bench_statistics;
{ Statistics benchmark: mean+median+stdev over 200k doubles via the
  Statistics unit. Python counterpart uses the statistics module
  (exact Fraction arithmetic). See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Statistics;
const
  N = 200000;
  REPS = 20;
var
  Data: array of Double;
  I, Rep: Integer;
  State: Cardinal;
  T0: QWord;
  TotalMs: Int64;
  M, Med, Sd: Double;
begin
  SetLength(Data, N);
  State := 987654321;
  for I := 0 to N - 1 do
  begin
    State := Cardinal(UInt64(State) * UInt64(1103515245) + 12345);
    Data[I] := ((State shr 8) and $FFFFFF) / 16777216.0 * 1000.0;
  end;
  TotalMs := 0;
  for Rep := 1 to REPS do
  begin
    T0 := GetTickCount64;
    M := Mean(Data);
    Med := Median(Data);
    Sd := Stdev(Data);
    TotalMs := TotalMs + (GetTickCount64 - T0);
  end;
  WriteLn('statistics_fpc: n=', N, ' avg_ms=', Format('%.1f', [TotalMs / REPS]),
    ' mean=', Format('%.4f', [M]), ' median=', Format('%.4f', [Med]),
    ' stdev=', Format('%.4f', [Sd]));
end.
