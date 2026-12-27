program test_StatisticsExact;

{ Console test runner for the StatisticsExact unit. The expected results are
  those of CPython 3.12 (src/statistics_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, Json, PyErrors, BigNum, Fractions, DecimalX, Statistics,
  StatisticsExact;

{$I statisticsexact_goldens.inc}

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

{ numbers such as i:3 f:0.5 q:1/3 d:0.1 }
function ParseNumbers(const Text: string): TStatNumbers;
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
    case Words[I][1] of
      'i': Result[I] := StatisticsExact.FromBig(BigNum.BigFromString(W));
      'q': Result[I] := Fractions.FractionFromString(W);
      'd': Result[I] := DecimalX.Decimal(W);
    else
      case W of
        'inf': Result[I] := MathX.Inf;
        '-inf': Result[I] := -MathX.Inf;
        'nan': Result[I] := MathX.NaN;
      else
        Result[I] := Json.PythonFloatParse(W);
      end;
    end;
  end;
end;

function JoinNumbers(const Values: array of TStatNumber): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
    Result := Result + ' ' + StatisticsExact.ReprOf(Values[I]);
  Delete(Result, 1, 1);
end;

function JoinLine(const R: TLinearRegression): string;
begin
  Result := Json.PythonFloatRepr(R.Slope) + ' ' +
    Json.PythonFloatRepr(R.Intercept);
end;

function RunCase(const Name, Arg: string; const X, Y: TStatNumbers): string;
var
  R: TStatNumber;
  D: TNormalDist;
begin
  case Name of
    'mean': R := StatisticsExact.Mean(X);
    'fmean': R := StatisticsExact.FMean(X);
    'fmean_w': R := StatisticsExact.FMeanWeighted(X, Y);
    'geometric': R := StatisticsExact.GeometricMean(X);
    'harmonic': R := StatisticsExact.HarmonicMean(X);
    'harmonic_w': R := StatisticsExact.HarmonicMeanWeighted(X, Y);
    'median': R := StatisticsExact.Median(X);
    'median_low': R := StatisticsExact.MedianLow(X);
    'median_high': R := StatisticsExact.MedianHigh(X);
    'grouped': R := StatisticsExact.MedianGrouped(X, 2.0);
    'mode': R := StatisticsExact.Mode(X);
    'variance': R := StatisticsExact.Variance(X);
    'variance_c': R := StatisticsExact.VarianceWithXbar(X, Y[0]);
    'pvariance': R := StatisticsExact.Pvariance(X);
    'pvariance_c': R := StatisticsExact.PvarianceWithMu(X, Y[0]);
    'stdev': R := StatisticsExact.Stdev(X);
    'stdev_c': R := StatisticsExact.StdevWithXbar(X, Y[0]);
    'pstdev': R := StatisticsExact.Pstdev(X);
    'pstdev_c': R := StatisticsExact.PstdevWithMu(X, Y[0]);
    'covariance': R := StatisticsExact.Covariance(X, Y);
    'correlation': R := StatisticsExact.Correlation(X, Y);
    'ranked': R := StatisticsExact.Correlation(X, Y, cmRanked);
    'multimode': Exit(JoinNumbers(StatisticsExact.Multimode(X)));
    'exclusive':
      Exit(JoinNumbers(StatisticsExact.Quantiles(X, StrToInt(Arg))));
    'inclusive':
      Exit(JoinNumbers(StatisticsExact.Quantiles(X, StrToInt(Arg),
        qmInclusive)));
    'from_samples':
      begin
        D := StatisticsExact.NormalDistFromSamples(X);
        Exit(Json.PythonFloatRepr(D.Mu) + ' ' +
          Json.PythonFloatRepr(D.Sigma));
      end;
    'regression': Exit(JoinLine(StatisticsExact.LinearRegression(X, Y)));
  else
    Exit(JoinLine(StatisticsExact.LinearRegression(X, Y, True)));
  end;
  Result := StatisticsExact.ReprOf(R);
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
      on E: EPyTypeError do
        Got := 'TypeError: ' + E.Message;
      on E: EPyOverflowError do
        Got := 'OverflowError';
      on E: EDecimalSignal do
        Got := 'ArithmeticError';
      on E: EFractionZeroDivision do
        Got := 'ArithmeticError';
      on E: EFractionError do
        Got := 'OverflowError';
      on E: EMathError do
        { a ValueError of math.fsum }
        if E.Message = '-inf + inf in fsum' then
          Got := 'Error: ' + E.Message
        else
          Got := 'OverflowError';
    end;
    { the order of the two types is not fixed in Python }
    if Pos('TypeError: don''t know how to coerce', Got) = 1 then
      Got := 'TypeError: don''t know how to coerce';
    Check(SameResult(P[0], P[4], Got), P[0] + ' ' + P[1] + ' ' +
      Copy(P[2], 1, 200) + ' / ' + Copy(P[3], 1, 200) + ': expected ' +
      P[4] + ', got ' + Got);
  end;
end;

{ the ways to make data, with the examples of Python's documentation }
procedure TestMakers;
var
  Mixed: TStatNumbers = nil;
begin
  Check(StatisticsExact.ReprOf(StatisticsExact.Mean(
    StatisticsExact.Integers([1, 2, 3, 4, 4]))) = '2.8', 'mean of ints');
  Check(StatisticsExact.ReprOf(StatisticsExact.Mean(
    StatisticsExact.Floats([-1.0, 2.5, 3.25, 5.75]))) = '2.625',
    'mean of floats');
  Check(StatisticsExact.ReprOf(StatisticsExact.Mean(
    StatisticsExact.FractionList(['3/7', '1/21', '5/3', '1/3']))) =
    'Fraction(13, 21)', 'mean of fractions');
  Check(StatisticsExact.ReprOf(StatisticsExact.Mean(
    StatisticsExact.DecimalList(['0.5', '0.75', '0.625', '0.375']))) =
    'Decimal(''0.5625'')', 'mean of decimals');
  SetLength(Mixed, 3);
  Mixed[0] := 1;
  Mixed[1] := Fractions.FractionInt(1, 2);
  Mixed[2] := 0.25;
  Check(StatisticsExact.ReprOf(StatisticsExact.Mean(Mixed)) =
    '0.5833333333333334', 'mean of a mixture');
end;

begin
  PassCount := 0;
  FailCount := 0;
  Dots := DefaultFormatSettings;
  Dots.DecimalSeparator := '.';
  TestGoldens;
  TestMakers;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
