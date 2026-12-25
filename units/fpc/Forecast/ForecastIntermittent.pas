unit ForecastIntermittent;

{ ForecastIntermittent - forecasts of demand that is zero most of the time.

  Spare parts or slow sellers have many days without a sale. Exponential
  smoothing forecasts too much right after a sale and too little later. The
  methods here, which "Modern Time Series Forecasting with Python" lists in
  chapter 17, forecast the mean demand per step, the same for all steps:

    imCroston           the size of a sale and the time between two sales,
                        each smoothed by itself (CrostonClassic)
    imCrostonOptimized  the same with the best smoothing between 0.1 and 0.3
    imSba               Croston less five percent, which removes most of its
                        bias (Syntetos and Boylan)
    imTsb               the size of a sale and the chance of one: falls to 0
                        for a product that has died (Teunter, Syntetos,
                        Babai)
    imAdida             adds up the series over the mean time between sales,
                        smooths that, and divides again
    imImapa             the mean of ADIDA over all lengths up to that

  DemandPattern says whether a series needs them at all.

  Written after the documented behaviour of statsforecast 2.1.1 and checked
  against it.

  Not here: limits. statsforecast has only conformal ones; see
  ForecastConformal.

  Goldens: src/forecastmore_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Forecast;

type
  TDoubleArray = Forecast.TDoubleArray;

  TIntermittentMethod = (imCroston, imCrostonOptimized, imSba, imTsb,
    imAdida, imImapa);

  TDemandPattern = (
    dpSmooth,          { often, and about the same amount }
    dpIntermittent,    { seldom, about the same amount }
    dpErratic,         { often, but the amount varies }
    dpLumpy);          { seldom, and the amount varies }

const
  cIntermittentNames: array[TIntermittentMethod] of string = (
    'CrostonClassic', 'CrostonOptimized', 'CrostonSBA', 'TSB', 'ADIDA',
    'IMAPA');

{ Y must not be negative. SizeAlpha and ChanceAlpha are the smoothing of
  imTsb. The result has only Mean. }
function IntermittentForecast(const Y: TDoubleArray; Horizon: Integer;
  Method: TIntermittentMethod = imCroston; SizeAlpha: Double = 0.1;
  ChanceAlpha: Double = 0.1): TForecast;

{ The groups of Syntetos, Boylan and Croston (2005). Interval is the mean
  time between sales, with the border 1.32; Variation the squared
  coefficient of variation of the sales, with the border 0.49. }
function DemandPattern(const Y: TDoubleArray; out Interval,
  Variation: Double): TDemandPattern;

implementation

uses
  Math, StatsModels;

{ Exponential smoothing from the first value on }
function Smoothed(const X: TDoubleArray; Alpha: Double): Double;
var
  I: Integer;
begin
  Result := X[0];
  { The new value counts Alpha, all before it together the rest }
  for I := 1 to High(X) do
    Result := Alpha * X[I] + (1.0 - Alpha) * Result;
end;

{ The errors of the same smoothing, one step ahead: each value against the
  level before it }
function SquaredErrors(const X: TDoubleArray; Alpha: Double): Double;
var
  Level: Double;
  I: Integer;
begin
  Level := X[0];
  Result := 0.0;
  for I := 1 to High(X) do
  begin
    Result := Result + Sqr(X[I] - Level);
    Level := Alpha * X[I] + (1.0 - Alpha) * Level;
  end;
end;

{ With the best Alpha between 0.1 and 0.3, found by the golden section }
function BestSmoothed(const X: TDoubleArray): Double;
const
  cGolden = 1.61803398874989484820;
var
  A, B, C, D, ErrorC, ErrorD: Double;
begin
  A := 0.1;
  B := 0.3;
  { The golden section divides the range so that one of the two inner points
    can be used again after each step }
  C := B - (B - A) / cGolden;
  D := A + (B - A) / cGolden;
  ErrorC := SquaredErrors(X, C);
  ErrorD := SquaredErrors(X, D);
  while Abs(B - A) >= 1e-12 do
    { The lower error tells which end to give up; the point that stays moves
      over and only one new error is computed }
    if ErrorC < ErrorD then
    begin
      B := D;
      D := C;
      ErrorD := ErrorC;
      C := B - (B - A) / cGolden;
      ErrorC := SquaredErrors(X, C);
    end
    else if ErrorD < ErrorC then
    begin
      A := C;
      C := D;
      ErrorC := ErrorD;
      D := A + (B - A) / cGolden;
      ErrorD := SquaredErrors(X, D);
    end
    else
      { Equal errors: the range can not be narrowed any more }
      Break;
  Result := Smoothed(X, 0.5 * (A + B));
end;

{ Series with many zeros are easier to forecast in two parts: how much is
  sold, and how often }
{ The sales, and the steps from one to the next }
procedure Split(const Y: TDoubleArray; out Sizes, Gaps: TDoubleArray);
var
  I, Last, Count: Integer;
begin
  Sizes := nil;
  Gaps := nil;
  SetLength(Sizes, Length(Y));
  SetLength(Gaps, Length(Y));
  { The first gap counts from before the start of the series }
  Last := -1;
  Count := 0;
  for I := 0 to High(Y) do
    if Y[I] > 0.0 then
    begin
      Sizes[Count] := Y[I];
      Gaps[Count] := I - Last;
      Last := I;
      Inc(Count);
    end;
  SetLength(Sizes, Count);
  SetLength(Gaps, Count);
end;

{ The mean forecast per step from sums over Size steps }
function FromSums(const Y: TDoubleArray; Size: Integer): Double;
var
  Sums: TDoubleArray;
  First, I: Integer;
begin
  { The sums must end with the last value, so the first few values are left
    out when Size does not fit }
  First := Length(Y) mod Size;
  Sums := nil;
  SetLength(Sums, Length(Y) div Size);
  for I := First to High(Y) do
    Sums[(I - First) div Size] := Sums[(I - First) div Size] + Y[I];
  { Back from a sum over Size steps to one step }
  Result := BestSmoothed(Sums) / Size;
end;

procedure CheckDemand(const Y: TDoubleArray);
begin
  Forecast.CheckSeries(Y, 1, 'a forecast of demand');
  if Math.MinValue(Y) < 0.0 then
    raise EForecastError.Create('demand must not be negative');
end;

function IntermittentForecast(const Y: TDoubleArray; Horizon: Integer;
  Method: TIntermittentMethod; SizeAlpha, ChanceAlpha: Double): TForecast;
  { entry point }
var
  Sizes, Gaps, Chances, Mean: TDoubleArray;
  Value: Double;
  I, Size: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  CheckDemand(Y);
  { The conditions are written with "not" to refuse NaN as well }
  if (Method = imTsb) and not ((SizeAlpha > 0.0) and (SizeAlpha <= 1.0) and
    (ChanceAlpha > 0.0) and (ChanceAlpha <= 1.0)) then
    raise EForecastError.Create('the smoothing must be above 0 and at ' +
      'most 1');
  Split(Y, Sizes, Gaps);
  { Without any sale the forecast is 0 }
  Value := 0.0;
  if Sizes <> nil then
    case Method of
      imCroston, imSba:
      begin
        { The usual size over the usual distance: the demand per step }
        Value := Smoothed(Sizes, 0.1) / Smoothed(Gaps, 0.1);
        if Method = imSba then
          { Croston's quotient is a little too high; this is the correction of
            Syntetos and Boylan for Alpha 0.1 }
          Value := 0.95 * Value;
      end;
      imCrostonOptimized:
        Value := BestSmoothed(Sizes) / BestSmoothed(Gaps);
      imTsb:
      begin
        { Here the chance of a sale on a day is smoothed, not the distance, so
          that it falls when no sale comes for a long time }
        Chances := nil;
        SetLength(Chances, Length(Y));
        for I := 0 to High(Y) do
          Chances[I] := Ord(Y[I] > 0.0);
        Value := Smoothed(Sizes, SizeAlpha) * Smoothed(Chances,
          ChanceAlpha);
      end;
      imAdida, imImapa:
      begin
        { Sums over so many steps hold about one sale each, so few of them are
          0 }
        Size := Round(StatsModels.StatsMean(Gaps));
        if Method = imAdida then
          Value := FromSums(Y, Size)
        else
          { IMAPA: the mean of the forecasts from all sizes up to that one }
          for I := 1 to Size do
            Value := Value + FromSums(Y, I) / Size;
      end;
    end;
  Mean := nil;
  SetLength(Mean, Horizon);
  { The same demand is expected for every step }
  for I := 0 to Horizon - 1 do
    Mean[I] := Value;
  Result := Forecast.MakeForecast(Mean, nil, 0.0);
end;

function DemandPattern(const Y: TDoubleArray; out Interval,
  Variation: Double): TDemandPattern;  { entry point }
var
  Sizes, Gaps: TDoubleArray;
  Mean: Double;
  I: Integer;
begin
  CheckDemand(Y);
  Split(Y, Sizes, Gaps);
  if Length(Sizes) < 2 then
    raise EForecastError.Create('DemandPattern needs two sales or more');
  { How many steps there are for each sale }
  Interval := Length(Y) / Length(Sizes);
  Mean := StatsModels.StatsMean(Sizes);
  Variation := 0.0;
  for I := 0 to High(Sizes) do
    { The squared coefficient of variation of the sizes: how unequal the sales
      are }
    Variation := Variation + Sqr(Sizes[I] / Mean - 1.0) / High(Sizes);
  { The bounds of Syntetos and Boylan divide the demand into four kinds }
  if Interval < 1.32 then
    if Variation < 0.49 then
      Result := dpSmooth
    else
      Result := dpErratic
  else if Variation < 0.49 then
    Result := dpIntermittent
  else
    Result := dpLumpy;
end;

end.
