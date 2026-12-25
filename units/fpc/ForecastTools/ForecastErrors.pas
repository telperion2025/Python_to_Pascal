unit ForecastErrors;

{ Error measures for forecasts, after chapters 4, 17 and 19 of "Modern Time
  Series Forecasting with Python" (2nd edition). The formulas are the usual
  ones; no code of the book is used.

      WriteLn(ForecastErrors.ErrorOf(feMape, Actual, Forecast));
      WriteLn(ForecastErrors.ErrorAgainst(frRelMae, Actual, Forecast,
        SeasonalNaive));
      WriteLn(ForecastErrors.ScaledError(Actual, Forecast, Train, 48));

  An error is the actual value minus the forecast, so that a positive bias
  means too low a forecast. Percentages are given in percent (12.5, not
  0.125).

  A division by zero gives NaN or infinity as in numpy and does not raise:
  the percent errors of a series with zeros, for example.

  The mean absolute error with sample weights, folds and R squared are in
  MachineLearning, limits of forecasts in ForecastConformal.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EErrorMeasureError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  { From the series and its forecast alone }
  TForecastError = (
    feMae,         { mean absolute error }
    feMdae,        { median }
    feGmae,        { geometric mean }
    feMse,         { mean squared error }
    feRmse,        { its root }
    feRmdse,       { root of the median }
    feGrmse,       { root of the geometric mean }
    feNrmse,       { RMSE by the mean of the absolute values }
    feMape,        { mean absolute error in percent of each value }
    feMdape,       { median }
    feWape,        { sum of the errors in percent of the sum of the values;
                     over several series it is the normalized deviation }
    feSmape,       { percent of the mean of value and forecast }
    feSmdape,      { median }
    feCfe,         { cumulative forecast error: the sum, with its sign }
    feBias,        { the same in percent of the sum of the values }
    feTracking);   { tracking signal: the sum by the mean absolute error }

  { Against the forecast of another method, usually a naive one }
  TRelativeError = (
    frMrae,        { mean of |error| / |error of the other| }
    frMdrae,       { median }
    frGmrae,       { geometric mean }
    frRelMae,      { MAE / MAE of the other }
    frRelRmse,
    frRelMape,
    frPercentBetter);  { steps in which the forecast is closer, in percent }

function ErrorOf(What: TForecastError; const Actual, Forecast: TDoubleArray):
  Double;
function ErrorAgainst(What: TRelativeError; const Actual, Forecast,
  Other: TDoubleArray): Double;
{ MASE, or RMSSE if Squared: the error by that of the forecast "as Period
  steps ago" over the training series }
function ScaledError(const Actual, Forecast, Train: TDoubleArray;
  Period: Integer = 1; Squared: Boolean = False): Double;
{ The sums of the last Window errors by their mean absolute value, for each
  step that has as many; NaN for those before. Watch for values outside
  -3.75 .. 3.75. }
function TrackingSignals(const Actual, Forecast: TDoubleArray;
  Window: Integer): TDoubleArray;

{ ---- Limits ---- }
{ The share of the values within the limits, from 0 to 1 }
function Coverage(const Actual, Lower, Upper: TDoubleArray): Double;
{ The mean distance of the limits }
function AverageLength(const Lower, Upper: TDoubleArray): Double;
{ The mean of the length plus 2 / Alpha for each unit that a value lies
  outside; limits of 90 percent have the Alpha 0.1 }
function IntervalScore(const Actual, Lower, Upper: TDoubleArray;
  Alpha: Double): Double;

implementation

uses
  Math, MathX, StatsModels;

procedure Check(const Actual, Other: TDoubleArray);
begin
  if Length(Actual) = 0 then
    raise EErrorMeasureError.Create('no values to compare');
  if Length(Actual) <> Length(Other) then
    raise EErrorMeasureError.CreateFmt('%d values but %d forecasts',
      [Length(Actual), Length(Other)]);
end;

{ As numpy divides }
function Ratio(A, B: Double): Double;
begin
  { NaN passes on, and a division by 0 gives infinity or NaN instead of an
    exception }
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(MathX.NaN);
  if B <> 0.0 then
    Exit(A / B);
  if A = 0.0 then
    Exit(MathX.NaN);
  if A > 0.0 then
    Exit(MathX.Inf);
  Result := -MathX.Inf;
end;

function HasNan(const X: TDoubleArray): Boolean;
var
  V: Double;
begin
  for V in X do
    if Math.IsNan(V) then
      Exit(True);
  Result := False;
end;

function HasInfinite(const X: TDoubleArray): Boolean;
var
  V: Double;
begin
  for V in X do
    if Math.IsInfinite(V) then
      Exit(True);
  Result := False;
end;

function MeanOf(const X: TDoubleArray): Double;
var
  V: Double;
begin
  if HasNan(X) then
    Exit(MathX.NaN);
  { all of them are ratios of absolute values, so never minus infinity }
  if HasInfinite(X) then
    Exit(MathX.Inf);
  { divided first, so that the sum cannot overflow }
  Result := 0.0;
  for V in X do
    Result := Result + V / Length(X);
end;

function MedianOf(const X: TDoubleArray): Double;
var
  Order: TIntArray;
  Middle: Integer;
begin
  if HasNan(X) then
    Exit(MathX.NaN);
  { half the values are smaller, half larger; for an even count the mean of
    the two in the middle }
  Order := StatsModels.StatsArgSort(X);
  Middle := Length(X) div 2;
  Result := X[Order[Middle]];
  if not Odd(Length(X)) and not Math.IsInfinite(Result) then
    Result := 0.5 * (Result + X[Order[Middle - 1]]);
end;

{ exp(mean(log(X))); 0 if one of them is 0 }
function GeometricMeanOf(const X: TDoubleArray): Double;
var
  V: Double;
begin
  if HasNan(X) then
    Exit(MathX.NaN);
  if HasInfinite(X) then
    Exit(MathX.Inf);
  Result := 0.0;
  { the logarithms are added, since a product of many values would overflow }
  for V in X do
  begin
    if V = 0.0 then
      Exit(0.0);
    Result := Result + Ln(V) / Length(X);
  end;
  Result := Exp(Result);
end;

function ErrorOf(What: TForecastError; const Actual, Forecast: TDoubleArray):
  Double;  { entry point }
var
  E, Size: TDoubleArray;
  Sum, SumAbs, SumActual, SumAbsActual: Double;
  I, N: Integer;
begin
  Check(Actual, Forecast);
  { one missing value makes the whole measure unknown }
  if HasNan(Actual) or HasNan(Forecast) then
    Exit(MathX.NaN);
  N := Length(Actual);
  E := nil;
  Size := nil;
  SetLength(E, N);
  SetLength(Size, N);
  Sum := 0.0;
  SumAbs := 0.0;
  SumActual := 0.0;
  SumAbsActual := 0.0;
  { the sums that several measures need, and the size of each error }
  for I := 0 to N - 1 do
  begin
    { above 0 when the forecast was too low }
    E[I] := Actual[I] - Forecast[I];
    Sum := Sum + E[I];
    SumAbs := SumAbs + Abs(E[I]);
    SumActual := SumActual + Actual[I];
    SumAbsActual := SumAbsActual + Abs(Actual[I]);
    case What of
      { the squared error }
      feMse, feRmse, feRmdse, feGrmse, feNrmse:
        Size[I] := Sqr(E[I]);
      feMape, feMdape:
        { in percent of the true value; infinite where that is 0 }
        Size[I] := Ratio(100.0 * Abs(E[I]), Abs(Actual[I]));
      feSmape, feSmdape:
        { in percent of the mean of both, hence the 200 }
        Size[I] := Ratio(200.0 * Abs(E[I]), Abs(Actual[I]) +
          Abs(Forecast[I]));
    else
      { the absolute error }
      Size[I] := Abs(E[I]);
    end;
  end;
  case What of
    feMae, feMse, feMape, feSmape:
      Result := MeanOf(Size);
    feMdae, feMdape, feSmdape:
      Result := MedianOf(Size);
    feGmae:
      Result := GeometricMeanOf(Size);
    { the root brings the squares back to the unit of the series }
    feRmse:
      Result := Sqrt(MeanOf(Size));
    feRmdse:
      Result := Sqrt(MedianOf(Size));
    feGrmse:
      Result := Sqrt(GeometricMeanOf(Size));
    { the root in relation to the mean size of the values }
    feNrmse:
      Result := Ratio(Sqrt(MeanOf(Size)), SumAbsActual / N);
    feWape:
      { all errors in relation to all values, so that a single 0 does no harm
        }
      Result := Ratio(100.0 * SumAbs, SumAbsActual);
    feCfe:
      { the plain sum: errors of both signs cancel out }
      Result := Sum;
    feBias:
      Result := Ratio(100.0 * Sum, SumActual);
  else
    { the tracking signal: the sum of the errors in units of the mean size }
    Result := Ratio(Sum, SumAbs / N);
  end;
end;

function ErrorAgainst(What: TRelativeError; const Actual, Forecast,
  Other: TDoubleArray): Double;  { entry point }
var
  Size: TDoubleArray;
  I, Better: Integer;
begin
  Check(Actual, Forecast);
  Check(Actual, Other);
  if HasNan(Actual) or HasNan(Forecast) or HasNan(Other) then
    Exit(MathX.NaN);
  { the quotient of the same measure for both forecasts; below 1 the first is
    better }
  case What of
    frRelMae:
      Exit(Ratio(ErrorOf(feMae, Actual, Forecast), ErrorOf(feMae, Actual,
        Other)));
    frRelRmse:
      Exit(Ratio(ErrorOf(feRmse, Actual, Forecast), ErrorOf(feRmse, Actual,
        Other)));
    frRelMape:
      Exit(Ratio(ErrorOf(feMape, Actual, Forecast), ErrorOf(feMape, Actual,
        Other)));
  end;
  Size := nil;
  SetLength(Size, Length(Actual));
  Better := 0;
  for I := 0 to High(Actual) do
  begin
    { or the quotient for each value }
    Size[I] := Ratio(Abs(Actual[I] - Forecast[I]), Abs(Actual[I] -
      Other[I]));
    if Abs(Actual[I] - Forecast[I]) < Abs(Actual[I] - Other[I]) then
      Inc(Better);
  end;
  case What of
    frMrae:
      Result := MeanOf(Size);
    frMdrae:
      Result := MedianOf(Size);
    frGmrae:
      Result := GeometricMeanOf(Size);
  else
    { the percentage of values where the first forecast was closer }
    Result := 100.0 * Better / Length(Actual);
  end;
end;

function ScaledError(const Actual, Forecast, Train: TDoubleArray;
  Period: Integer; Squared: Boolean): Double;  { entry point }
const
  cErrors: array[Boolean] of TForecastError = (feMae, feRmse);
begin
  if (Period < 1) or (Length(Train) <= Period) then
    raise EErrorMeasureError.CreateFmt('ScaledError: %d training values ' +
      'for a period of %d', [Length(Train), Period]);
  { in relation to the error of the seasonal naive forecast within the
    training data }
  Result := Ratio(ErrorOf(cErrors[Squared], Actual, Forecast),
    ErrorOf(cErrors[Squared], Copy(Train, Period, MaxInt),
    Copy(Train, 0, Length(Train) - Period)));
end;

function TrackingSignals(const Actual, Forecast: TDoubleArray;
  Window: Integer): TDoubleArray;  { entry point }
var
  I: Integer;
begin
  Check(Actual, Forecast);
  if Window < 1 then
    raise EErrorMeasureError.Create('TrackingSignals: no window');
  Result := nil;
  SetLength(Result, Length(Actual));
  { the first places have no whole window }
  for I := 0 to High(Result) do
    if I + 1 < Window then
      Result[I] := MathX.NaN
    else
      Result[I] := ErrorOf(feTracking, Copy(Actual, I + 1 - Window, Window),
        Copy(Forecast, I + 1 - Window, Window));
end;

function Coverage(const Actual, Lower, Upper: TDoubleArray): Double;
  { entry point }
var
  I, Within: Integer;
begin
  Check(Actual, Lower);
  Check(Actual, Upper);
  if HasNan(Actual) or HasNan(Lower) or HasNan(Upper) then
    Exit(MathX.NaN);
  Within := 0;
  for I := 0 to High(Actual) do
    { the limits themselves count as inside }
    if (Actual[I] >= Lower[I]) and (Actual[I] <= Upper[I]) then
      Inc(Within);
  Result := Within / Length(Actual);
end;

function AverageLength(const Lower, Upper: TDoubleArray): Double;
  { entry point }
var
  I: Integer;
begin
  Check(Lower, Upper);
  Result := 0.0;
  for I := 0 to High(Lower) do
    { the mean length, divided first against overflow }
    Result := Result + (Upper[I] - Lower[I]) / Length(Lower);
end;

function IntervalScore(const Actual, Lower, Upper: TDoubleArray;
  Alpha: Double): Double;  { entry point }
var
  I: Integer;
  Outside: Double;
begin
  Check(Actual, Lower);
  Check(Actual, Upper);
  if not ((Alpha > 0.0) and (Alpha < 1.0)) then
    raise EErrorMeasureError.Create('IntervalScore: Alpha lies between 0 ' +
      'and 1');
  Outside := 0.0;
  { how far the values lie outside, on either side }
  for I := 0 to High(Actual) do
    Outside := Outside + Math.Max(0.0, Lower[I] - Actual[I]) +
      Math.Max(0.0, Actual[I] - Upper[I]);
  { each unit outside costs 2 / Alpha, so a wide interval and a missed value
    are weighed against each other }
  Result := AverageLength(Lower, Upper) + 2.0 / Alpha * Outside /
    Length(Actual);
end;

end.
