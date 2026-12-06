program test_lisa_statistics;

{ Console test runner for the lisa_statistics unit (Lisa Pascal).
  Goldens were generated from real CPython statistics on
  2026-12-06. NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_mathx, lisa_bisect, lisa_statistics;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  Data, X, Y, OutBuf: lisa_DBuffer;
  Slope, Intercept: Double;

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

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff, Scale: Double;
begin
  Diff := lisa_Fabs(Expected - Actual);
  Scale := lisa_Fabs(Expected);
  if lisa_Fabs(Actual) > Scale then
    Scale := lisa_Fabs(Actual);
  Check(Diff <= Scale * 1.0E-12 + 1.0E-15, Msg);
  if Diff > Scale * 1.0E-12 + 1.0E-15 then
    WriteLn('  expected ', Expected, ' got ', Actual);
end;

procedure FillData;
begin
  Data.Count := 8;
  Data.Data[0] := 3.0;
  Data.Data[1] := 1.0;
  Data.Data[2] := 4.0;
  Data.Data[3] := 1.0;
  Data.Data[4] := 5.0;
  Data.Data[5] := 9.0;
  Data.Data[6] := 2.0;
  Data.Data[7] := 6.0;
end;

begin
  PassCount := 0;
  FailCount := 0;

  FillData;
  CheckNear(3.875, lisa_Mean(Data), 'mean golden');
  CheckNear(3.5, lisa_Median(Data), 'median golden');
  CheckNear(3.0, lisa_MedianLow(Data), 'median_low golden');
  CheckNear(4.0, lisa_MedianHigh(Data), 'median_high golden');
  CheckNear(6.609375, lisa_Pvariance(Data), 'pvariance golden');
  CheckNear(7.553571428571429, lisa_Variance(Data), 'variance golden');
  CheckNear(2.748376143938713, lisa_Stdev(Data), 'stdev golden');
  CheckNear(2.2464898595943836, lisa_HarmonicMean(Data),
    'harmonic golden');

  Check(lisa_Quantiles(Data, 4, False, OutBuf), 'quantiles ok');
  Check(OutBuf.Count = 3, 'quantiles count golden');
  CheckNear(1.25, OutBuf.Data[0], 'quantile exclusive 1 golden');
  CheckNear(3.5, OutBuf.Data[1], 'quantile exclusive 2 golden');
  CheckNear(5.75, OutBuf.Data[2], 'quantile exclusive 3 golden');
  Check(lisa_Quantiles(Data, 4, True, OutBuf), 'quantiles inclusive ok');
  CheckNear(1.75, OutBuf.Data[0], 'quantile inclusive 1 golden');
  CheckNear(5.25, OutBuf.Data[2], 'quantile inclusive 3 golden');

  X.Count := 4;
  X.Data[0] := 1.0;
  X.Data[1] := 2.0;
  X.Data[2] := 3.0;
  X.Data[3] := 4.0;
  Y.Count := 4;
  Y.Data[0] := 2.0;
  Y.Data[1] := 4.0;
  Y.Data[2] := 6.0;
  Y.Data[3] := 8.0;
  CheckNear(1.0, lisa_Correlation(X, Y), 'correlation golden');
  CheckNear(3.3333333333333335, lisa_Covariance(X, Y), 'covariance golden');
  CheckNear(2.5, lisa_PCovariance(X, Y), 'pcovariance golden');
  Check(lisa_LinearRegression(X, Y, False, Slope, Intercept),
    'regression ok');
  CheckNear(2.0, Slope, 'regression slope golden');
  CheckNear(0.0, Intercept, 'regression intercept golden');
  Check(lisa_LinearRegression(X, Y, True, Slope, Intercept),
    'regression proportional ok');
  CheckNear(2.0, Slope, 'regression proportional slope golden');

  { Mode / multimode }
  Data.Count := 5;
  Data.Data[0] := 1.0;
  Data.Data[1] := 2.0;
  Data.Data[2] := 2.0;
  Data.Data[3] := 3.0;
  Data.Data[4] := 1.0;
  CheckNear(1.0, lisa_Mode(Data), 'mode tie first golden');
  Check(lisa_Multimode(Data, OutBuf), 'multimode ok');
  Check(OutBuf.Count = 2, 'multimode count golden');
  Check((OutBuf.Data[0] = 1.0) and (OutBuf.Data[1] = 2.0),
    'multimode values golden');

  { Geometric mean }
  Data.Count := 3;
  Data.Data[0] := 1.0;
  Data.Data[1] := 2.0;
  Data.Data[2] := 4.0;
  CheckNear(2.0, lisa_GeometricMean(Data), 'geometric golden');

  { Median grouped: data [1,2,3,4], interval 1 }
  X.Count := 4;
  X.Data[0] := 1.0;
  X.Data[1] := 2.0;
  X.Data[2] := 3.0;
  X.Data[3] := 4.0;
  CheckNear(2.5, lisa_MedianGrouped(X, 1.0), 'median_grouped golden');

  { Spearman ranked correlation with ties }
  X.Count := 4;
  X.Data[0] := 1.0;
  X.Data[1] := 2.0;
  X.Data[2] := 3.0;
  X.Data[3] := 4.0;
  Y.Count := 4;
  Y.Data[0] := 10.0;
  Y.Data[1] := 20.0;
  Y.Data[2] := 20.0;
  Y.Data[3] := 40.0;
  Check(lisa_CorrelationRanked(X, Y) > 0.94, 'spearman positive golden');
  Check(lisa_CorrelationRanked(X, Y) < 0.95, 'spearman value golden');

  { Errors }
  Data.Count := 0;
  CheckNear(0.0, lisa_Mean(Data), 'mean empty returns 0');
  Check(lisa_StatLastError = lisa_SErrEmpty, 'mean empty error code');
  Data.Count := 1;
  Data.Data[0] := 5.0;
  CheckNear(0.0, lisa_Variance(Data), 'variance single returns 0');
  Check(lisa_StatLastError = lisa_SErrTwoPoints, 'variance error code');
  X.Count := 2;
  X.Data[0] := 1.0;
  X.Data[1] := 1.0;
  Y.Count := 2;
  Y.Data[0] := 2.0;
  Y.Data[1] := 3.0;
  CheckNear(0.0, lisa_Correlation(X, Y), 'correlation constant returns 0');
  Check(lisa_StatLastError = lisa_SErrConstant, 'correlation error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
