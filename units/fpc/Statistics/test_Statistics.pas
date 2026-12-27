program test_Statistics;

{ Console test runner for the Statistics unit (M1).
  Known-answer golden values were generated from real CPython 3.12
  (Lib/statistics.py) on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, MathX, RandomX, PyTypes, Json, Fractions, Statistics;

{$I statistics_goldens.inc}

type
  TCaseParts = array[0..4] of string;

var
  PassCount, FailCount: Integer;
  Dots: TFormatSettings;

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
  { Combined absolute+relative tolerance: the absolute floor keeps
    near-zero expected values (especially exactly 0.0) meaningful. }
  Check(Abs(Expected - Actual) <= 1e-12 + Abs(Expected) * 1e-12, What +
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

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
begin
  Check(Statistics.NormalDistCdf(Statistics.NormalDist(0, 1e-5), 1e308)
    = 1.0, 'cdf far above');
  Check(Statistics.NormalDistCdf(Statistics.NormalDist(0, 1e-5), -1e308)
    = 0.0, 'cdf far below');
end;

{ the parts of a golden line: name|argument|x|y|result }
procedure SplitCase(const Line: string; out Parts: TCaseParts);
var
  I, P: Integer;
  Rest: string;
begin
  Rest := Line;
  for I := 0 to 3 do
  begin
    P := Pos('|', Rest);
    Parts[I] := Copy(Rest, 1, P - 1);
    Delete(Rest, 1, P);
  end;
  Parts[4] := Rest;
end;

{ equal, or for results of exp, log, pow and erf equal up to a relative
  distance of 1e-12: their last digits depend on the C library }
function SameResult(const Name, Expected, Got: string): Boolean;
var
  A, B: TStringArray;
  I: Integer;
  X, Y: Double;
begin
  if Expected = Got then
    Exit(True);
  Result := False;
  if Pos(' ' + Name + ' ', ' geometric nd_pdf nd_cdf nd_overlap ' +
      'nd_quantiles ') = 0 then
    Exit;
  A := Expected.Split([' ']);
  B := Got.Split([' ']);
  if Length(A) <> Length(B) then
    Exit;
  for I := 0 to High(A) do
    if A[I] <> B[I] then
    begin
      if not (TryStrToFloat(A[I], X, Dots) and
          TryStrToFloat(B[I], Y, Dots)) then
        Exit;
      if Abs(X - Y) > 1e-12 * Abs(X) + 1e-15 then
        Exit;
    end;
  Result := True;
end;

{ numbers such as f:0.5 f:inf }
function ParseNumbers(const Text: string): PyTypes.TDoubleArray;
var
  Words: TStringArray;
  I: Integer;
  W: string;
begin
  Result := nil;
  if Text = '' then
    Exit;
  Words := Text.Split([' ']);
  SetLength(Result, Length(Words));
  for I := 0 to High(Words) do
  begin
    W := Copy(Words[I], 3, MaxInt);
    case W of
      'inf': Result[I] := MathX.Inf;
      '-inf': Result[I] := -MathX.Inf;
      'nan': Result[I] := MathX.NaN;
    else
      Result[I] := Json.PythonFloatParse(W);
    end;
  end;
end;

function JoinFloats(const Values: array of Double): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
    Result := Result + ' ' + Json.PythonFloatRepr(Values[I]);
  Delete(Result, 1, 1);
end;

function JoinDist(const D: TNormalDist): string;
begin
  Result := JoinFloats([D.Mu, D.Sigma]);
end;

function JoinLine(const R: TLinearRegression): string;
begin
  Result := JoinFloats([R.Slope, R.Intercept]);
end;

function RunDist(const Name: string; const P, Q: TNormalDist;
  C: Double): string;
var
  Cuts: PyTypes.TDoubleArray;
begin
  case Name of
    'nd_repr': Result := Statistics.NormalDistRepr(P);
    'nd_hash': Result := IntToStr(Statistics.NormalDistHash(P));
    'nd_add': Result := JoinDist(Statistics.NormalDistAdd(P, Q));
    'nd_sub': Result := JoinDist(Statistics.NormalDistSub(P, Q));
    'nd_addc': Result := JoinDist(Statistics.NormalDistAddConst(P, C));
    'nd_rsubc': Result := JoinDist(Statistics.NormalDistRSubConst(C, P));
    'nd_mul': Result := JoinDist(Statistics.NormalDistMul(P, C));
    'nd_div': Result := JoinDist(Statistics.NormalDistDiv(P, C));
    'nd_neg': Result := JoinDist(Statistics.NormalDistNeg(P));
    'nd_eq': Result := IntToStr(Ord(Statistics.NormalDistEqual(P, Q)));
    'nd_pdf': Result := JoinFloats([Statistics.NormalDistPdf(P, C)]);
    'nd_cdf': Result := JoinFloats([Statistics.NormalDistCdf(P, C)]);
    'nd_z': Result := JoinFloats([Statistics.NormalDistZscore(P, C)]);
    'nd_overlap': Result := JoinFloats([Statistics.NormalDistOverlap(P, Q)]);
  else
    Statistics.NormalDistQuantiles(P, Cuts, 5);
    Result := JoinFloats(Cuts);
  end;
end;

{ functions with more than one list, or a list as the result }
function RunOther(const Name, Arg: string;
  const X, Y: PyTypes.TDoubleArray): string;
var
  R: PyTypes.TDoubleArray;
begin
  case Name of
    'multimode': Statistics.Multimode(X, R);
    'exclusive': Statistics.Quantiles(X, R, StrToInt(Arg));
    'inclusive': Statistics.Quantiles(X, R, StrToInt(Arg), qmInclusive);
    'from_samples': Exit(JoinDist(Statistics.NormalDistFromSamples(X)));
    'regression': Exit(JoinLine(Statistics.LinearRegression(X, Y)));
    'proportional':
      Exit(JoinLine(Statistics.LinearRegression(X, Y, True)));
  else
    Exit(RunDist(Name, Statistics.NormalDist(X[0], X[1]),
      Statistics.NormalDist(Y[0], Y[1]), Y[0]));
  end;
  Result := JoinFloats(R);
end;

function RunCase(const Name, Arg: string;
  const X, Y: PyTypes.TDoubleArray): string;
var
  R: Double;
begin
  case Name of
    'mean': R := Statistics.Mean(X);
    'fmean': R := Statistics.FMean(X);
    'fmean_w': R := Statistics.FMeanWeighted(X, Y);
    'geometric': R := Statistics.GeometricMean(X);
    'harmonic': R := Statistics.HarmonicMean(X);
    'harmonic_w': R := Statistics.HarmonicMeanWeighted(X, Y);
    'median': R := Statistics.Median(X);
    'median_low': R := Statistics.MedianLow(X);
    'median_high': R := Statistics.MedianHigh(X);
    'grouped': R := Statistics.MedianGrouped(X, 2.0);
    'mode': R := Statistics.Mode(X);
    'variance': R := Statistics.Variance(X);
    'variance_c': R := Statistics.VarianceWithXbar(X, Y[0]);
    'pvariance': R := Statistics.Pvariance(X);
    'pvariance_c': R := Statistics.PvarianceWithMu(X, Y[0]);
    'stdev': R := Statistics.Stdev(X);
    'stdev_c': R := Statistics.StdevWithXbar(X, Y[0]);
    'pstdev': R := Statistics.Pstdev(X);
    'pstdev_c': R := Statistics.PstdevWithMu(X, Y[0]);
    'covariance': R := Statistics.Covariance(X, Y);
    'correlation': R := Statistics.Correlation(X, Y);
    'ranked': R := Statistics.Correlation(X, Y, cmRanked);
  else
    Exit(RunOther(Name, Arg, X, Y));
  end;
  Result := JoinFloats([R]);
end;

procedure TestGoldens;
var
  I: Integer;
  P: TCaseParts;
  Got: string;
begin
  for I := 0 to High(Goldens) do
  begin
    SplitCase(Goldens[I], P);
    try
      Got := RunCase(P[0], P[1], ParseNumbers(P[2]), ParseNumbers(P[3]));
    except
      on E: EStatisticsError do
        Got := 'Error: ' + E.Message;
      { a result that no float can hold }
      on E: EFractionError do
        Got := 'OverflowError';
      on E: EMathError do
        { a ValueError of math.fsum }
        if E.Message = '-inf + inf in fsum' then
          Got := 'Error: ' + E.Message
        else
          Got := 'OverflowError';
    end;
    { Python returns the int 0 when a value is zero }
    if (Copy(P[0], 1, 8) = 'harmonic') and (P[4] = '0') then
      P[4] := '0.0';
    { ZeroDivisionError; float division by zero }
    if (P[4] = 'ArithmeticError') and
        (Got = 'Error: division by zero') then
      Got := P[4];
    Check(SameResult(P[0], P[4], Got), P[0] + ' ' + P[1] + ' ' +
      Copy(P[2], 1, 200) + ' / ' + Copy(P[3], 1, 200) + ': expected ' +
      P[4] + ', got ' + Got);
  end;
end;

var
  Cuts: TDoubleArray;
  Modes: TDoubleArray;
  Empty: TDoubleArray;
  LR: TLinearRegression;
  ND: TNormalDist;
  RS: TRandomState;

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
  CheckNear(3.0, FMeanWeighted([1, 2, 3, 4], [1, 2, 3, 4]),
    'fmean weighted golden');
  CheckNear(17.5, FMeanWeighted([10, 20], [1, 3]),
    'fmean weighted golden 2');
  CheckNear(60.0, HarmonicMeanWeighted([0, 60], [0, 100]),
    'harmonic_mean zero-weight golden');
  CheckNear(0.0, HarmonicMeanWeighted([0, 60], [5, 30]),
    'harmonic_mean weighted zero returns 0');

  CheckNear(3.0, Median([1, 3, 5]), 'median odd golden');
  CheckNear(4.0, Median([1, 3, 5, 7]), 'median even golden');
  CheckNear(3.0, MedianLow([1, 3, 5, 7]), 'median_low golden');
  CheckNear(5.0, MedianHigh([1, 3, 5, 7]), 'median_high golden');
  CheckNear(2.8333333333333335, MedianGrouped([2, 2, 3, 3, 3, 4]),
    'median_grouped golden');
  CheckNear(2.6666666666666665, MedianGrouped([2, 2, 3, 3, 3, 4], 2.0),
    'median_grouped interval=2 golden');
  CheckNear(2.9166666666666665, MedianGrouped([2, 2, 3, 3, 3, 4], 0.5),
    'median_grouped interval=0.5 golden');
  { unsorted input must behave like sorted input }
  CheckNear(3.0, Median([5, 1, 3]), 'median unsorted input');

  CheckNear(3.0, Mode([1, 1, 2, 3, 3, 3, 3, 4]), 'mode golden');
  CheckNear(3.0, Mode([3, 3, 1, 1, 2]), 'mode tie first-encountered golden');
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
  CheckNear(1.171334200612195,
    StdevWithXbar([2.75, 1.75, 1.25, 0.25, 0.5, 1.25, 3.5],
      Mean([2.75, 1.75, 1.25, 0.25, 0.5, 1.25, 3.5])),
    'stdev with xbar golden');
  CheckNear(0.986893273527251,
    PstdevWithMu([1.5, 2.5, 2.5, 2.75, 3.25, 4.75],
      Mean([1.5, 2.5, 2.5, 2.75, 3.25, 4.75])),
    'pstdev with mu golden');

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

  { boundary: two data points, both methods }
  Quantiles([10, 20], Cuts, 4, qmExclusive);
  Check(Length(Cuts) = 3, 'quantiles two-point exclusive count');
  if Length(Cuts) = 3 then
  begin
    CheckNear(7.5, Cuts[0], 'quantiles two-point exc [0]');
    CheckNear(15.0, Cuts[1], 'quantiles two-point exc [1]');
    CheckNear(22.5, Cuts[2], 'quantiles two-point exc [2]');
  end;
  Quantiles([10, 20], Cuts, 4, qmInclusive);
  Check(Length(Cuts) = 3, 'quantiles two-point inclusive count');
  if Length(Cuts) = 3 then
  begin
    CheckNear(12.5, Cuts[0], 'quantiles two-point inc [0]');
    CheckNear(15.0, Cuts[1], 'quantiles two-point inc [1]');
    CheckNear(17.5, Cuts[2], 'quantiles two-point inc [2]');
  end;
  { n=1 yields no cut points; omitted N/Method use the defaults 4/exclusive }
  Quantiles([1, 2, 3], Cuts, 1, qmExclusive);
  Check(Length(Cuts) = 0, 'quantiles n=1 gives empty cuts');
  Quantiles([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], Cuts);
  Check(Length(Cuts) = 3, 'quantiles defaults count');
  if Length(Cuts) = 3 then
    CheckNear(2.75, Cuts[0], 'quantiles defaults [0]');

  CheckNear(0.75,
    Covariance([1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 1, 2, 3, 1, 2, 3]),
    'covariance golden');
  CheckNear(-7.5,
    Covariance([9, 8, 7, 6, 5, 4, 3, 2, 1], [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    'covariance reversed golden');
  CheckNear(-1.0,
    Correlation([1, 2, 3, 4, 5, 6, 7, 8, 9], [9, 8, 7, 6, 5, 4, 3, 2, 1]),
    'correlation golden');
  CheckNear(1.0,
    Correlation([1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    'correlation self golden');
  CheckNear(0.6, Correlation([1, 2, 3, 4], [2, 1, 4, 3], cmRanked),
    'correlation ranked golden');
  CheckNear(1.0, Correlation([1, 2, 3, 4], [10, 20, 30, 40], cmRanked),
    'correlation ranked monotonic golden');
  CheckNear(-1.0, Correlation([1, 2, 3, 4], [40, 30, 20, 10], cmRanked),
    'correlation ranked reversed golden');
  CheckNear(0.9486832980505138,
    Correlation([1, 2, 2, 3], [1, 2, 3, 4], cmRanked),
    'correlation ranked ties golden');

  LR := LinearRegression([1, 2, 3, 4, 5], [2.1, 3.9, 6.2, 7.8, 10.4]);
  CheckNear(2.05, LR.Slope, 'linear_regression slope golden');
  CheckNear(-0.0699999999999994, LR.Intercept,
    'linear_regression intercept golden');

  { proportional mode (CPython linear_regression(..., proportional=True)) }
  LR := LinearRegression([1, 2, 3, 4, 5], [2.1, 3.9, 6.2, 7.8, 10.4], True);
  CheckNear(2.0309090909090908, LR.Slope,
    'linear_regression proportional slope golden');
  Check(LR.Intercept = 0.0, 'linear_regression proportional intercept is 0');
  LR := LinearRegression([1, 2, 3], [2, 4, 6], True);
  CheckNear(2.0, LR.Slope, 'linear_regression proportional exact golden');
  { constant nonzero x: proportional mode does not centre, so no raise }
  LR := LinearRegression([2, 2, 2], [1, 2, 3], True);
  CheckNear(1.0, LR.Slope, 'linear_regression proportional constant-x golden');

  // === NormalDist goldens ===
  ND := NormalDist();
  CheckNear(0.3989422804014327, NormalDistPdf(ND, 0), 'normaldist pdf(0) golden');
  CheckNear(0.5, NormalDistCdf(ND, 0), 'normaldist cdf(0) golden');
  CheckNear(0.8413447460685429, NormalDistCdf(ND, 1), 'normaldist cdf(1) golden');
  CheckNear(1.9599639845400536, NormalDistInvCdf(ND, 0.975), 'inv_cdf golden');
  CheckNear(-1.9599639845400538, NormalDistInvCdf(ND, 0.025), 'inv_cdf low golden');
  CheckNear(0.0, NormalDistInvCdf(ND, 0.5), 'inv_cdf(0.5) golden');
  CheckNear(-3.090232306167813, NormalDistInvCdf(ND, 0.001), 'inv_cdf tail golden');
  CheckNear(3.090232306167813, NormalDistInvCdf(ND, 0.999), 'inv_cdf upper tail golden');
  NormalDistQuantiles(ND, Cuts);
  Check(Length(Cuts) = 3, 'normaldist quantiles count');
  if Length(Cuts) = 3 then
  begin
    CheckNear(-0.6744897501960817, Cuts[0], 'normaldist quantiles[0] golden');
    CheckNear(0.0, Cuts[1], 'normaldist quantiles[1] golden');
    CheckNear(0.6744897501960817, Cuts[2], 'normaldist quantiles[2] golden');
  end;
  NormalDistQuantiles(ND, Cuts, 10);
  Check(Length(Cuts) = 9, 'normaldist quantiles(10) count');
  if Length(Cuts) = 9 then
  begin
    CheckNear(-1.2815515655446008, Cuts[0], 'normaldist quantiles(10)[0] golden');
    CheckNear(1.2815515655446008, Cuts[8], 'normaldist quantiles(10)[8] golden');
  end;
  CheckNear(0.8035050657330205,
    NormalDistOverlap(NormalDist(2.4, 1.6), NormalDist(3.2, 2.0)),
    'normaldist overlap docstring golden');
  CheckNear(1.0, NormalDistOverlap(ND, ND), 'normaldist overlap identical golden');
  ND := NormalDistFromSamples([1, 2, 3, 4, 5]);
  CheckNear(3.0, ND.Mu, 'normaldist from_samples mu golden');
  CheckNear(1.5811388300841898, ND.Sigma, 'normaldist from_samples sigma golden');
  CheckNear(2.5, NormalDistZscore(NormalDist(10, 2), 15), 'normaldist zscore golden');
  CheckNear(0.12098536225957168, NormalDistPdf(NormalDist(1, 2), 3),
    'normaldist pdf shifted golden');
  CheckNear(0.8413447460685429, NormalDistCdf(NormalDist(1, 2), 3),
    'normaldist cdf shifted golden');
  ND := NormalDist(7, 3);
  CheckNear(7.0, NormalDistMean(ND), 'normaldist mean property');
  CheckNear(7.0, NormalDistMedian(ND), 'normaldist median property');
  CheckNear(7.0, NormalDistMode(ND), 'normaldist mode property');
  CheckNear(3.0, NormalDistStdev(ND), 'normaldist stdev property');
  CheckNear(9.0, NormalDistVariance(ND), 'normaldist variance property');
  ND := NormalDistAdd(NormalDist(1, 2), NormalDist(3, 4));
  CheckNear(4.0, ND.Mu, 'normaldist add mu golden');
  CheckNear(4.47213595499958, ND.Sigma, 'normaldist add sigma golden');
  ND := NormalDistAddConst(NormalDist(1, 2), 5);
  CheckNear(6.0, ND.Mu, 'normaldist add_const mu golden');
  CheckNear(2.0, ND.Sigma, 'normaldist add_const sigma golden');
  ND := NormalDistSubConst(NormalDist(1, 2), 5);
  CheckNear(-4.0, ND.Mu, 'normaldist sub_const mu golden');
  ND := NormalDistMul(NormalDist(1, 2), -3);
  CheckNear(-3.0, ND.Mu, 'normaldist mul mu golden');
  CheckNear(6.0, ND.Sigma, 'normaldist mul sigma golden');
  ND := NormalDistDiv(NormalDist(2, 4), 2);
  CheckNear(1.0, ND.Mu, 'normaldist div mu golden');
  CheckNear(2.0, ND.Sigma, 'normaldist div sigma golden');
  ND := NormalDistNeg(NormalDist(1, 2));
  CheckNear(-1.0, ND.Mu, 'normaldist neg mu golden');
  Check(NormalDistEqual(NormalDist(1, 2), NormalDist(1, 2)),
    'normaldist equal golden');
  Check(not NormalDistEqual(NormalDist(1, 2), NormalDist(1, 3)),
    'normaldist not equal golden');
  NormalDistSamplesSeeded(NormalDist(10, 2), 3, 42, Cuts);
  Check(Length(Cuts) = 3, 'normaldist samples count');
  if Length(Cuts) = 3 then
  begin
    { 3.12 semantics: samples draws via Random.gauss (3.14 changed to
      inverse-CDF; this repo pins 3.12). }
    CheckNear(9.711819340844142, Cuts[0], 'normaldist samples seeded[0] golden');
    CheckNear(9.654192799336961, Cuts[1], 'normaldist samples seeded[1] golden');
    CheckNear(9.777368276864674, Cuts[2], 'normaldist samples seeded[2] golden');
  end;
  SeedInt(RS, 7);
  NormalDistSamples(NormalDist(), RS, 4, Cuts);
  Check(Length(Cuts) = 4, 'normaldist samples stateful count');
  if Length(Cuts) = 4 then
  begin
    CheckNear(-0.2558802884476004, Cuts[0], 'normaldist samples stateful[0] golden');
    CheckNear(0.511431512516514, Cuts[1], 'normaldist samples stateful[1] golden');
    CheckNear(-0.22609616478310476, Cuts[2], 'normaldist samples stateful[2] golden');
    CheckNear(-0.3150684223311854, Cuts[3], 'normaldist samples stateful[3] golden');
  end;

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
    Correlation([1, 1, 1], [1, 2, 3], cmRanked);
    Check(False, 'correlation ranked constant input raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'correlation ranked constant input raises');
  end;
  try
    LR := LinearRegression([2, 2, 2], [1, 2, 3]);
    Check(False, 'linear_regression constant x raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'linear_regression constant x raises');
  end;
  try
    LR := LinearRegression([0, 0], [1, 2], True);
    Check(False,
      'linear_regression proportional all-zero x raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'linear_regression proportional all-zero x raises');
  end;
  try
    Quantiles([1], Cuts, 4, qmExclusive);
    Check(False, 'quantiles one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'quantiles one point raises');
  end;
  try
    Quantiles([1, 2, 3], Cuts, 0, qmExclusive);
    Check(False, 'quantiles n=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'quantiles n=0 raises');
  end;
  try
    GeometricMean(Empty);
    Check(False, 'geometric_mean empty raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'geometric_mean empty raises');
  end;
  try
    GeometricMean([1, 0, 2]);
    Check(False, 'geometric_mean zero raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'geometric_mean zero raises');
  end;
  try
    GeometricMean([1, -2, 2]);
    Check(False, 'geometric_mean negative raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'geometric_mean negative raises');
  end;
  try
    FMeanWeighted([1, 2], [1]);
    Check(False, 'fmean weighted mismatch raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'fmean weighted mismatch raises');
  end;
  try
    FMeanWeighted([1, 2], [1, -1]);
    Check(False, 'fmean weighted zero-sum weights raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'fmean weighted zero-sum weights raises');
  end;
  try
    FMeanWeighted(Empty, Empty);
    Check(False, 'fmean weighted empty raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'fmean weighted empty raises');
  end;
  try
    HarmonicMeanWeighted([1, 2], [1]);
    Check(False, 'harmonic_mean weighted mismatch raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'harmonic_mean weighted mismatch raises');
  end;
  try
    HarmonicMeanWeighted([40, 60], [0, 0]);
    Check(False, 'harmonic_mean all-zero weights raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'harmonic_mean all-zero weights raises');
  end;
  try
    HarmonicMeanWeighted([40, 60], [-1, 2]);
    Check(False, 'harmonic_mean negative weight raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'harmonic_mean negative weight raises');
  end;
  { CPython's lazy _fail_neg returns 0 for [0, -1]: the ZeroDivisionError
    comes before the negative value is seen }
  Check(Statistics.HarmonicMean([0, -1]) = 0, 'harmonic_mean [0, -1] golden');
  try
    Pvariance(Empty);
    Check(False, 'pvariance empty raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'pvariance empty raises');
  end;
  try
    Covariance([1, 2], [1]);
    Check(False, 'covariance mismatch raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'covariance mismatch raises');
  end;
  try
    Correlation([1, 2], [1]);
    Check(False, 'correlation mismatch raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'correlation mismatch raises');
  end;
  try
    Correlation([1], [1]);
    Check(False, 'correlation one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'correlation one point raises');
  end;
  try
    LR := LinearRegression([1, 2], [1]);
    Check(False, 'linear_regression mismatch raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'linear_regression mismatch raises');
  end;
  try
    LR := LinearRegression([1], [1]);
    Check(False, 'linear_regression one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(True, 'linear_regression one point raises');
  end;

  try
    NormalDist(0, -1);
    Check(False, 'normaldist sigma<0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'sigma must be non-negative',
        'normaldist sigma<0 raises');
  end;
  try
    NormalDistPdf(NormalDist(0, 0), 0);
    Check(False, 'normaldist pdf sigma=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'pdf() not defined when sigma is zero',
        'normaldist pdf sigma=0 raises');
  end;
  try
    NormalDistCdf(NormalDist(0, 0), 0);
    Check(False, 'normaldist cdf sigma=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'cdf() not defined when sigma is zero',
        'normaldist cdf sigma=0 raises');
  end;
  try
    NormalDistInvCdf(NormalDist(), 0);
    Check(False, 'normaldist inv_cdf p=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'p must be in the range 0.0 < p < 1.0',
        'normaldist inv_cdf p=0 raises');
  end;
  try
    NormalDistInvCdf(NormalDist(), 1);
    Check(False, 'normaldist inv_cdf p=1 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'p must be in the range 0.0 < p < 1.0',
        'normaldist inv_cdf p=1 raises');
  end;
  try
    NormalDistZscore(NormalDist(0, 0), 1);
    Check(False, 'normaldist zscore sigma=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'zscore() not defined when sigma is zero',
        'normaldist zscore sigma=0 raises');
  end;
  try
    NormalDistOverlap(NormalDist(0, 0), NormalDist());
    Check(False, 'normaldist overlap sigma=0 raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'overlap() not defined when sigma is zero',
        'normaldist overlap sigma=0 raises');
  end;
  try
    ND := NormalDistDiv(NormalDist(1, 1), 0);
    Check(False, 'normaldist div by zero raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'division by zero',
        'normaldist div by zero raises');
  end;
  try
    ND := NormalDistFromSamples([5]);
    Check(False, 'normaldist from_samples one point raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'stdev requires at least two data points',
        'normaldist from_samples one point raises');
  end;
  try
    ND := NormalDistFromSamples(Empty);
    Check(False, 'normaldist from_samples empty raises (no exception)');
  except
    on E: EStatisticsError do
      Check(E.Message = 'stdev requires at least two data points',
        'normaldist from_samples empty raises');
  end;

  // === Edge cases: degenerate-but-valid ===

  CheckNear(5.0, Median([5]), 'median single element');
  CheckNear(0.0, Pvariance([7.25]), 'pvariance single element');
  CheckNear(7.25, Mean([7.25]), 'mean single element');
  Multimode(Empty, Modes);
  Check(Length(Modes) = 0, 'multimode empty');
  CheckNear(0.0, HarmonicMean([0]), 'harmonic_mean zero returns 0');

  Dots := DefaultFormatSettings;
  Dots.DecimalSeparator := '.';
  TestGoldens;
  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
