unit ForecastConformal;

{ Conformal prediction: limits for any forecast that hold the share of the
  values they promise, after chapter 17 of "Modern Time Series Forecasting
  with Python" (2nd edition). Written from the formulas and excerpts
  printed there.

  A calibration set, which the model has not learned from, shows how far off
  the forecasts are; the limits for new forecasts are as wide.

      Scores := ForecastConformal.ConformalScores(csResidual, Actual,
        Forecast);
      Limits := ForecastConformal.ConformalLimits(csResidual, NewForecast,
        ForecastConformal.ConformalQuantile(Scores, 0.1));

  Alpha is the share of values that may lie outside: 0.1 for limits of 90
  percent.

  Differences from the book:
    - With so few scores that none is large enough for Alpha the limits are
      infinite, where the code of the book fails (numpy refuses a quantile
      above 1).
    - TOnlineConformal has the window and the weights of the weighted
      method as well as the changing Alpha, so that the two can be used
      together. One object is for one series.
    - An Alpha that has drifted to 0 or below gives infinite limits, one at 1
      or above limits that are the forecast itself.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EConformalError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  { What a score is, and with it what A and B stand for below }
  TConformalScore = (
    csResidual,      { |actual - A|; A: the forecast }
    csQuantile,      { how far outside A .. B; A, B: forecasts of a lower and
                       an upper quantile (CQR) }
    csUncertainty);  { |actual - A| / B; B: a standard deviation or another
                       measure of the uncertainty, above 0 }

  TLimits = record
    Lower, Upper: TDoubleArray;
  end;

function ConformalScores(Kind: TConformalScore; const Actual, A:
  TDoubleArray; const B: TDoubleArray = nil): TDoubleArray;
{ The width that the limits need, in units of the score }
function ConformalQuantile(const Scores: TDoubleArray; Alpha: Double): Double;
{ The same where later scores count more: Weights has one for each score }
function WeightedQuantile(const Scores, Weights: TDoubleArray;
  Alpha: Double): Double;
{ Limits for new forecasts. No Limit lies on the wrong side of the other. }
function ConformalLimits(Kind: TConformalScore; const A: TDoubleArray;
  Width: Double; const B: TDoubleArray = nil): TLimits;

{ Weights for the last Count scores: 1 for the last one, and for each one
  before it Decay times that of the next. Decay 1: all the same. }
function DecayWeights(Count: Integer; Decay: Double = 0.5): TDoubleArray;

{ The standard deviation behind the upper limit of a normal distribution }
function DeviationFromLimit(Upper, Forecast, Level: Double): Double;

type
  { Limits for one series, step by step: Predict, then Update with the
    value that came. Each value becomes a new score. }
  TOnlineConformal = class
  private
    FKind: TConformalScore;
    FAlpha, FCurrent, FErrors, FWeights: Double;
    FScores: TDoubleArray;
    FLastA, FLastB, FLower, FUpper: Double;
    FWaiting: Boolean;
  public
    { Only the last Window scores; 0: all }
    Window: Integer;
    { Weights as DecayWeights gives them; 1: none }
    Decay: Double;
    { Adaptive conformal inference: after a value outside the limits Alpha
      falls by Gamma * (1 - Alpha), after one inside it rises by
      Gamma * Alpha. 0: Alpha stays. }
    Gamma: Double;
    { 0: only the last value moves Alpha; otherwise the weighted mean of all
      so far, where each counts Momentum times the next (0.95) }
    Momentum: Double;

    { Scores: those of the calibration set }
    constructor Create(AKind: TConformalScore; const AScores: TDoubleArray;
      AAlpha: Double = 0.1);
    procedure Predict(A, B: Double; out Lower, Upper: Double);
    procedure Update(Actual: Double);
    { Alpha as it is now }
    property Alpha: Double read FCurrent;
    property Scores: TDoubleArray read FScores;
  end;

implementation

uses
  Math, MathX, StatsModels;

procedure CheckAlpha(Alpha: Double);
begin
  if not ((Alpha > 0.0) and (Alpha < 1.0)) then
    raise EConformalError.Create('Alpha lies between 0 and 1');
end;

function ConformalScores(Kind: TConformalScore; const Actual, A:
  TDoubleArray; const B: TDoubleArray): TDoubleArray;  { entry point }
var
  I: Integer;
begin
  if (Length(A) <> Length(Actual)) or ((Kind <> csResidual) and (Length(B)
    <> Length(Actual))) then
    raise EConformalError.Create('ConformalScores: as many forecasts as ' +
      'values are needed');
  Result := nil;
  SetLength(Result, Length(Actual));
  for I := 0 to High(Actual) do
    { how far the value was from the forecast, measured in the way of each
      method }
    case Kind of
      csResidual:
        { the plain distance }
        Result[I] := Abs(Actual[I] - A[I]);
      csQuantile:
        { the distance outside of the interval A to B; negative inside of it }
        Result[I] := Math.Max(A[I] - Actual[I], Actual[I] - B[I]);
      csUncertainty:
        begin
          if not (B[I] > 0.0) then
            raise EConformalError.Create('ConformalScores: an uncertainty ' +
              'is not above 0');
          { the distance in units of the uncertainty }
          Result[I] := Abs(Actual[I] - A[I]) / B[I];
        end;
    end;
end;

function Sorted(const X: TDoubleArray): TDoubleArray;
var
  Order: TIntArray;
  I: Integer;
begin
  { the places in the order of the values }
  Order := StatsModels.StatsArgSort(X);
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := X[Order[I]];
end;

{ np.quantile(X, Q, method='higher'), Q from 0 to 1 }
function UpperQuantile(const X: TDoubleArray; Q: Double): Double;
var
  Place: Integer;
begin
  { numpy computes the place in double precision, too }
  Place := Math.Ceil(Double(Q * High(X)));
  Result := Sorted(X)[Math.EnsureRange(Place, 0, High(X))];
end;

procedure CheckScores(const Scores: TDoubleArray);
begin
  StatsModels.StatsCheckFinite(Scores, 1, 'conformal prediction');
end;

function ConformalQuantile(const Scores: TDoubleArray; Alpha: Double):
  Double;  { entry point }
var
  Q: Double;
begin
  CheckScores(Scores);
  CheckAlpha(Alpha);
  { one score more counts than there are: the one of the new value }
  Q := Double((Length(Scores) + 1) * Double(1.0 - Alpha));
  Q := Math.Ceil(Q) / Length(Scores);
  { too few scores for this level: only an interval without limits is sure to
    hold it }
  if Q > 1.0 then
    Exit(MathX.Inf);
  Result := UpperQuantile(Scores, Q);
end;

function WeightedQuantile(const Scores, Weights: TDoubleArray;
  Alpha: Double): Double;  { entry point }
var
  Order: TIntArray;
  Sum, All, W: Double;
  I: Integer;
begin
  CheckScores(Scores);
  CheckAlpha(Alpha);
  if Length(Weights) <> Length(Scores) then
    raise EConformalError.Create('WeightedQuantile: one weight for each ' +
      'score');
  { the sum of the weights, and a check of each }
  All := 0.0;
  for W in Weights do
  begin
    if not (W >= 0.0) then
      raise EConformalError.Create('WeightedQuantile: a weight is negative');
    All := All + W;
  end;
  if All = 0.0 then
    raise EConformalError.Create('WeightedQuantile: all weights are 0');
  { from the smallest score up, until the weights reach the level }
  Order := StatsModels.StatsArgSort(Scores);
  Sum := 0.0;
  for I := 0 to High(Order) do
  begin
    Sum := Sum + Weights[Order[I]];
    { a sum of equal weights may fall short by a rounding error }
    if Sum >= (1.0 - Alpha) * All * (1.0 - 1e-12) then
      Exit(Scores[Order[I]]);
  end;
  Result := Scores[Order[High(Order)]];
end;

procedure LimitsOf(Kind: TConformalScore; A, B, Width: Double;
  out Lower, Upper: Double);
var
  Middle: Double;
begin
  case Kind of
    csResidual:
      begin
        Lower := A - Width;
        Upper := A + Width;
      end;
    csQuantile:
      begin
        Lower := A - Width;
        Upper := B + Width;
      end;
  else
    if not (B > 0.0) then
      raise EConformalError.Create('conformal limits: an uncertainty is ' +
        'not above 0');
    Lower := A - Width * B;
    Upper := A + Width * B;
  end;
  { a negative score of CQR can bring them past each other }
  if Lower > Upper then
  begin
    Middle := 0.5 * (Lower + Upper);
    Lower := Middle;
    Upper := Middle;
  end;
end;

function ConformalLimits(Kind: TConformalScore; const A: TDoubleArray;
  Width: Double; const B: TDoubleArray): TLimits;  { entry point }
var
  Second: Double;
  I: Integer;
begin
  if Math.IsNan(Width) then
    raise EConformalError.Create('ConformalLimits: no width');
  if (Kind <> csResidual) and (Length(A) <> Length(B)) then
    raise EConformalError.Create('ConformalLimits: A and B must have the ' +
      'same length');
  Result := Default(TLimits);
  SetLength(Result.Lower, Length(A));
  SetLength(Result.Upper, Length(A));
  for I := 0 to High(A) do
  begin
    Second := 0.0;
    if Kind <> csResidual then
      Second := B[I];
    LimitsOf(Kind, A[I], Second, Width, Result.Lower[I], Result.Upper[I]);
  end;
end;

function DecayWeights(Count: Integer; Decay: Double): TDoubleArray;
  { entry point }
var
  I: Integer;
begin
  if (Count < 1) or not ((Decay > 0.0) and (Decay <= 1.0)) then
    raise EConformalError.Create('DecayWeights: a decay is above 0 and at ' +
      'most 1');
  Result := nil;
  SetLength(Result, Count);
  { the newest score counts in full }
  Result[Count - 1] := 1.0;
  { each older one counts a little less }
  for I := Count - 2 downto 0 do
    { tiny ones are nothing, and must not underflow }
    if Result[I + 1] > 1e-100 then
      Result[I] := Result[I + 1] * Decay;
end;

function DeviationFromLimit(Upper, Forecast, Level: Double): Double;
  { entry point }
begin
  if not ((Level > 0.0) and (Level < 100.0)) then
    raise EConformalError.Create('DeviationFromLimit: the level is a ' +
      'percentage');
  { the limit lies this many deviations from the middle; Level is in percent
    and has two sides }
  Result := (Upper - Forecast) / StatsModels.NormPpf(0.5 + Level / 200.0);
end;

{ ---- TOnlineConformal ---- }

constructor TOnlineConformal.Create(AKind: TConformalScore;
  const AScores: TDoubleArray; AAlpha: Double);
begin
  inherited Create;
  CheckAlpha(AAlpha);
  CheckScores(AScores);
  FKind := AKind;
  FScores := Copy(AScores);
  FAlpha := AAlpha;
  { the level in use, which Update moves }
  FCurrent := AAlpha;
  Decay := 1.0;
end;

procedure TOnlineConformal.Predict(A, B: Double; out Lower, Upper: Double);
  { entry point }
var
  Last: TDoubleArray;
  Width: Double;
begin
  { only the last scores, when there is a window }
  Last := FScores;
  if (Window > 0) and (Length(Last) > Window) then
    Last := Copy(Last, Length(Last) - Window, Window);
  { an adapted level can leave 0 to 1; then everything or nothing is inside }
  if FCurrent <= 0.0 then
    Width := MathX.Inf
  else if FCurrent >= 1.0 then
    Width := 0.0
  else if Decay < 1.0 then
    Width := WeightedQuantile(Last, DecayWeights(Length(Last), Decay),
      FCurrent)
  else
    Width := UpperQuantile(Last, 1.0 - FCurrent);
  LimitsOf(FKind, A, B, Width, Lower, Upper);
  { kept for the score of the true value }
  FLastA := A;
  FLastB := B;
  FLower := Lower;
  FUpper := Upper;
  FWaiting := True;
end;

procedure TOnlineConformal.Update(Actual: Double);  { entry point }
var
  Outside: Double;
begin
  { one value for each forecast }
  if not FWaiting then
    raise EConformalError.Create('TOnlineConformal: Predict comes before ' +
      'Update');
  if Math.IsNan(Actual) or Math.IsInfinite(Actual) then
    raise EConformalError.Create('TOnlineConformal: the value is not a ' +
      'number');
  FWaiting := False;
  { the score of this value counts from the next forecast on }
  FScores := Concat(FScores, ConformalScores(FKind, TDoubleArray.Create(
    Actual), TDoubleArray.Create(FLastA), TDoubleArray.Create(FLastB)));
  { 1 when the value fell outside of the limits }
  Outside := Ord((Actual < FLower) or (Actual > FUpper));
  if Momentum > 0.0 then
  begin
    { the weights of all errors so far, and the errors by their weights }
    FErrors := Momentum * FErrors + Outside;
    FWeights := Momentum * FWeights + 1.0;
    Outside := FErrors / FWeights;
  end;
  { too many misses make the level smaller and the interval wider, and the
    other way round }
  FCurrent := FCurrent + Gamma * (FAlpha - Outside);
end;

end.
