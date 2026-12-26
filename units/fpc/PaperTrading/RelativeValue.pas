unit RelativeValue;

{ RelativeValue - the trade of a refiner's share against the crack spread,
  from chapter 12 of "Python for Algorithmic Trading Cookbook", and its
  parts for other pairs: where the last price stands in the ones before it,
  the difference of two such ranks, and how far that is from its mean.

  Own code after the description in the book; the numbers agree with pandas
  2.3.3.

  Difference from the book: its loop also closes a long position when the
  signal is below 0, right after it was opened there, since it does not
  tell long from short. Here a long position is closed at a signal of 0 or
  above, a short one at 0 or below, as the text of the book says.

  Goldens: src/papertrading_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ERelativeValueError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

{ The 1:2:3 crack spread: one of heating oil and two of gasoline less three
  of crude oil }
function CrackSpread(const HeatingOil, Gasoline, CrudeOil: TDoubleArray):
  TDoubleArray;
{ X.rolling(Window).rank(pct=True): the rank of the last value of each
  window over Window, the mean rank for equal ones; NaN while there are
  too few values or one of them is missing }
function RollingPercentRank(const X: TDoubleArray; Window: Integer):
  TDoubleArray;
{ (X - X.rolling(Window).mean()) / X.rolling(Window).std() }
function RollingZScore(const X: TDoubleArray; Window: Integer):
  TDoubleArray;
{ The z-score of the rank of Share less the rank of Spread: below 0 when
  the share lags behind }
function RankSpreadSignal(const Share, Spread: TDoubleArray;
  Window: Integer = 60): TDoubleArray;
{ The position after a signal: 1 long, -1 short, 0 none. Holding is the one
  before. NaN keeps it. }
function NextHolding(Signal: Double; Holding: Integer;
  Threshold: Double = 2): Integer;
{ The position after each of the signals, starting without one }
function HoldingsOf(const Signals: TDoubleArray; Threshold: Double = 2):
  TIntArray;

implementation

uses
  Math, MathX;

procedure CheckWindow(Window: Integer);  { entry point }
begin
  if Window < 1 then
    raise ERelativeValueError.Create('Window must be 1 or more');
end;

procedure CheckLengths(const A, B: TDoubleArray);  { entry point }
begin
  if Length(A) <> Length(B) then
    raise ERelativeValueError.CreateFmt('series of %d and %d values',
      [Length(A), Length(B)]);
end;

function CrackSpread(const HeatingOil, Gasoline,
  CrudeOil: TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  CheckLengths(HeatingOil, Gasoline);
  CheckLengths(HeatingOil, CrudeOil);
  Result := nil;
  SetLength(Result, Length(HeatingOil));
  for I := 0 to High(Result) do
    { Three barrels of crude oil make about one of heating oil and two of
      gasoline, so this is what the refiner earns with three barrels }
    Result[I] := HeatingOil[I] + 2.0 * Gasoline[I] - 3.0 * CrudeOil[I];
end;

function RollingPercentRank(const X: TDoubleArray;
  Window: Integer): TDoubleArray;
var
  I, J, Less, Same: Integer;
  Missing: Boolean;
begin
  CheckWindow(Window);
  Result := nil;
  SetLength(Result, Length(X));
  { Each window is counted anew. That takes Window steps for each value, but
    no rounding builds up from one window to the next. }
  for I := 0 to High(X) do
  begin
    { Stays NaN as long as there are fewer than Window values }
    Result[I] := MathX.NaN;
    if I < Window - 1 then
      Continue;
    { How many values of the window are below the last one, and how many are
      equal to it, itself included }
    Less := 0;
    Same := 0;
    Missing := False;
    for J := I - Window + 1 to I do
      { NaN is tested for first, as comparisons with it raise an exception;
        one missing value is enough to spoil the window }
      if Math.IsNan(X[J]) then
        Missing := True
      else if not Missing and not Math.IsNan(X[I]) then
        if X[J] < X[I] then
          Inc(Less)
        else if X[J] = X[I] then
          Inc(Same);
    { Equal values share the mean of their ranks: Less + 1 to Less + Same, so
      Less + (Same + 1) / 2 }
    if not Missing then
      Result[I] := (Less + (Same + 1) / 2.0) / Window;
  end;
end;

function RollingZScore(const X: TDoubleArray;
  Window: Integer): TDoubleArray;
var
  I, J: Integer;
  Mean, Squares: Double;
begin
  CheckWindow(Window);
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
  begin
    Result[I] := MathX.NaN;
    { The deviation of a sample needs two values }
    if (I < Window - 1) or (Window < 2) then
      Continue;
    Mean := 0.0;
    for J := I - Window + 1 to I do
      Mean := Mean + X[J];
    Mean := Mean / Window;
    { A missing value makes the sum NaN, and so shows here }
    if Math.IsNan(Mean) then
      Continue;
    Squares := 0.0;
    for J := I - Window + 1 to I do
      Squares := Squares + Sqr(X[J] - Mean);
    { All values equal: no deviation to measure the distance with, so the
      result stays NaN }
    if Squares > 0.0 then
      { Window - 1, the deviation of a sample, as pandas takes it }
      Result[I] := (X[I] - Mean) / Sqrt(Squares / (Window - 1));
  end;
end;

function RankSpreadSignal(const Share, Spread: TDoubleArray;
  Window: Integer): TDoubleArray;
var
  Ranks, Other: TDoubleArray;
  I: Integer;
begin
  { Both series must cover the same days }
  CheckLengths(Share, Spread);
  Ranks := RollingPercentRank(Share, Window);
  Other := RollingPercentRank(Spread, Window);
  { Below 0 when the share stands lower in its own past than the spread does
    in its. NaN in one of them makes the difference NaN. }
  for I := 0 to High(Ranks) do
    Ranks[I] := Ranks[I] - Other[I];
  Result := RollingZScore(Ranks, Window);
end;

function NextHolding(Signal: Double; Holding: Integer;
  Threshold: Double): Integer;  { entry point }
begin
  if Math.IsNan(Threshold) or (Threshold <= 0.0) then
    raise ERelativeValueError.Create('Threshold must be above 0');
  { Only the direction counts, not the number of shares }
  Result := Math.Sign(Holding);
  { No signal: keep what there is }
  if Math.IsNan(Signal) then
    Exit;
  { The lag that the position was opened for is made up: close it. A new one
    is opened by the next signal at the earliest. }
  if (Result > 0) and (Signal >= 0.0) then
    Result := 0
  else if (Result < 0) and (Signal <= 0.0) then
    Result := 0
  { Without a position: buy the share when it lags far behind, sell it short
    when it is far ahead }
  else if Result = 0 then
    if Signal <= -Threshold then
      Result := 1
    else if Signal >= Threshold then
      Result := -1;
end;

function HoldingsOf(const Signals: TDoubleArray;
  Threshold: Double): TIntArray;
var
  I, Now: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Signals));
  Now := 0;
  for I := 0 to High(Signals) do
  begin
    { Each position depends on the one before, so this goes in order }
    Now := NextHolding(Signals[I], Now, Threshold);
    Result[I] := Now;
  end;
end;

end.
