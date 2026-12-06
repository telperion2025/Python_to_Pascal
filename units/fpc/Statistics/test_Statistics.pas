program test_Statistics;

{ Console test runner for the Statistics unit (M1).
  Known-answer golden values were generated from real CPython 3.12
  (Lib/statistics.py) on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, Math, Statistics;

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

procedure CheckNear(Expected, Actual: Double; const What: string);
begin
  Check(Abs(Expected - Actual) <= Abs(Expected) * 1e-12, What +
    Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

procedure CheckRaises(const What: string; const Data: array of Double);
begin
  try
    Mean(Data);
    Check(False, What + ' (no exception raised)');
  except
    on E: EStatisticsError do
      Check(True, What);
  end;
end;

var
  Cuts: TDoubleArray;
  Modes: TDoubleArray;
  Empty: TDoubleArray;
  LR: TLinearRegression;

begin
  PassCount := 0;
  FailCount := 0;
  SetLength(Empty, 0);

  // === Golden values (CPython 3.12) ===

  CheckNear(2.625, Mean([-1.0, 2.5, 3.25, 5.75]), 'mean golden');
  CheckNear(2.8, Mean([1, 2, 3, 4, 4]), 'mean golden 2');
  CheckNear(4.25, FMean([3.5, 4.0, 5.25]), 'fmean golden');
  CheckNear(36.000000000000014, GeometricMean([54, 24, 36]),
    'geometric_mean golden');
  CheckNear(48.0, HarmonicMean([40, 60]), 'harmonic_mean golden');
  CheckNear(56.0, HarmonicMeanWeighted([40, 60], [5, 30]),
    'harmonic_mean weighted golden');

  CheckNear(3.0, Median([1, 3, 5]), 'median odd golden');
  CheckNear(4.0, Median([1, 3, 5, 7]), 'median even golden');
  CheckNear(3.0, MedianLow([1, 3, 5, 7]), 'median_low golden');
  CheckNear(5.0, MedianHigh([1, 3, 5, 7]), 'median_high golden');
  CheckNear(2.8333333333333335, MedianGrouped([2, 2, 3, 3, 3, 4]),
    'median_grouped golden');
  { unsorted input must behave like sorted input }
  CheckNear(3.0, Median([5, 1, 3]), 'median unsorted input');

  CheckNear(3.0, Mode([1, 1, 2, 3, 3, 3, 3, 4]), 'mode golden');
  Multimode([1, 1, 2, 2, 3, 3], Modes);
  Check(Length(Modes) = 3, 'multimode count');
  if Length(Modes) = 3 then
  begin
    CheckNear(1.0, Modes[0], 'multimode[0]');
    CheckNear(2.0, Modes[1], 'multimode[1]');
    CheckNear(3.0, Modes[2], 'multimode[2]');
  end;

  CheckNear(4.389618434442793, Stdev([2.5, 3.25, 5.5, 11.25, 11.75]),
    'stdev golden');
  CheckNear(1.3720238095238095,
    Variance([2.75, 1.75, 1.25, 0.25, 0.5, 1.25, 3.5]), 'variance golden');
  CheckNear(1.3720238095238095,
    VarianceWithXbar([2.75, 1.75, 1.25, 0.25, 0.5, 1.25, 3.5],
      Mean([2.75, 1.75, 1.25, 0.25, 0.5, 1.25, 3.5])),
    'variance with xbar golden');
  CheckNear(1.25,
    Pvariance([0.0, 0.25, 0.25, 1.25, 1.5, 1.75, 2.75, 3.25]),
    'pvariance golden');
  CheckNear(0.986893273527251, Pstdev([1.5, 2.5, 2.5, 2.75, 3.25, 4.75]),
    'pstdev golden');

  Quantiles([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], Cuts, 4, qmExclusive);
  Check(Length(Cuts) = 3, 'quantiles exclusive count');
  if Length(Cuts) = 3 then
  begin
    CheckNear(2.75, Cuts[0], 'quantiles exc [0]');
    CheckNear(5.5, Cuts[1], 'quantiles exc [1]');
    CheckNear(8.25, Cuts[2], 'quantiles exc [2]');
  end;
  Quantiles([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], Cuts, 4, qmInclusive);
  Check(Length(Cuts) = 3, 'quantiles inclusive count');
  if Length(Cuts) = 3 then
  begin
    CheckNear(3.25, Cuts[0], 'quantiles inc [0]');
    CheckNear(5.5, Cuts[1], 'quantiles inc [1]');
    CheckNear(7.75, Cuts[2], 'quantiles inc [2]');
  end;

  CheckNear(0.75,
    Covariance([1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 1, 2, 3, 1, 2, 3]),
    'covariance golden');
  CheckNear(-1.0,
    Correlation([1, 2, 3, 4, 5, 6, 7, 8, 9], [9, 8, 7, 6, 5, 4, 3, 2, 1]),
    'correlation golden');
  CheckNear(1.0,
    Correlation([1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    'correlation self golden');

  LR := LinearRegression([1, 2, 3, 4, 5], [2.1, 3.9, 6.2, 7.8, 10.4]);
  CheckNear(2.05, LR.Slope, 'linear_regression slope golden');
  CheckNear(-0.0699999999999994, LR.Intercept,
    'linear_regression intercept golden');

  // === Edge cases: exceptions (StatisticsError) ===

  CheckRaises('mean of empty data raises', Empty);
  try
    Mode(Empty);
    Check(False, 'mode of empty data raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'mode of empty data raises');
  end;
  try
    Variance([1.0]);
    Check(False, 'variance with one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'variance with one point raises');
  end;
  try
    Median(Empty);
    Check(False, 'median of empty data raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'median of empty data raises');
  end;
  try
    HarmonicMean([40, -60]);
    Check(False, 'harmonic_mean negative raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'harmonic_mean negative raises');
  end;
  try
    Correlation([1, 1, 1], [1, 2, 3]);
    Check(False, 'correlation constant input raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'correlation constant input raises');
  end;
  try
    Quantiles([1], Cuts, 4, qmExclusive);
    Check(False, 'quantiles one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'quantiles one point raises');
  end;

  // === Edge cases: degenerate-but-valid ===

  CheckNear(5.0, Median([5]), 'median single element');
  CheckNear(0.0, Pvariance([7.25]), 'pvariance single element');
  CheckNear(7.25, Mean([7.25]), 'mean single element');
  Multimode(Empty, Modes);
  Check(Length(Modes) = 0, 'multimode empty');
  CheckNear(0.0, HarmonicMean([0]), 'harmonic_mean zero returns 0');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
