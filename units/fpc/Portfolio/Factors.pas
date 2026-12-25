unit Factors;

{ Factors - numbers that rank many assets against each other on each day:
  the momentum, mean reversion and dollar volume factors, ranks, and the
  best and the worst assets of a day.

  What chapters 5, 7 and 12 of "Python for Algorithmic Trading Cookbook" do
  with the pipelines of Zipline. Own code, not translated; the numbers agree
  with zipline-reloaded 3.2.1.

  A TPanel holds a series for each asset, all over the same bars:
  Panel[Asset][Bar]. A missing value is NaN. All functions leave it out or
  give NaN for it; an infinite value raises EFactorError.

  A factor at a bar takes in the prices up to and including that bar. A
  pipeline of Zipline that runs before the market opens knows the prices up
  to the day before, so what it shows on a day is the factor of the bar
  before.

  Differences from Zipline:
    - An asset whose returns do not vary has no momentum and no mean
      reversion factor; Zipline gives an infinite one or NaN.
    - Of equal values the asset with the lower number ranks first, as in
      Zipline, also when the highest value has rank 1.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EFactorError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TPanel = array of TDoubleArray;        { [Asset][Bar] }

{ ---- Panels ---- }
{ The number of bars. Raises when the series differ in length or hold an
  infinite value. }
function PanelBars(const P: TPanel): Integer;
{ A panel of missing values }
function NewPanel(Assets, Bars: Integer): TPanel;
{ The values of all assets at one bar }
function PanelRow(const P: TPanel; Bar: Integer): TDoubleArray;
{ prices.pct_change(Period), prices.shift(Period) }
function PanelReturns(const Prices: TPanel; Period: Integer = 1): TPanel;
function PanelShift(const P: TPanel; Period: Integer): TPanel;

{ ---- Factors ---- }
{ The MomentumFactor of the book: the return from Window bars before to
  Skip bars before, less the return since then, over the deviation of the
  returns. The numbers of bars count both ends, as in Zipline, so the
  deviation is that of Window returns over ReturnsWindow - 1 bars. }
function MomentumFactor(const Close: TPanel; Window: Integer = 252;
  Skip: Integer = 21; ReturnsWindow: Integer = 126): TPanel;
{ The MeanReversion factor of the book: the last return over Month - 1
  bars, less the mean of the last Year such returns, over their deviation }
function MeanReversionFactor(const Close: TPanel; Month: Integer = 21;
  Year: Integer = 252): TPanel;
{ AverageDollarVolume(window_length=Window): a bar without a price or a
  volume counts as 0 }
function AverageDollarVolume(const Close, Volume: TPanel;
  Window: Integer = 30): TPanel;
{ The factor less its mean over the assets, and that over the deviation
  (ddof=0): Factor.demean() and zscore() }
function FactorDemean(const F: TPanel): TPanel;
function FactorZScore(const F: TPanel): TPanel;

{ ---- Choice of assets on one bar ---- }
{ Factor.rank(ascending=Ascending): 1 for the first; NaN stays NaN }
function RankAssets(const Values: TDoubleArray;
  Ascending: Boolean = True): TDoubleArray;
{ Factor.top(Count) and bottom(Count): the numbers of the assets, the most
  extreme one first; fewer when fewer have a value. Allowed leaves out the
  assets that are not in it; nil allows all. }
function TopAssets(const Values: TDoubleArray; Count: Integer;
  const Allowed: TIntArray = nil): TIntArray;
function BottomAssets(const Values: TDoubleArray; Count: Integer;
  const Allowed: TIntArray = nil): TIntArray;
{ The members of A that are in B too, in the order of A: the screen of a
  pipeline, which Zipline applies after the choice }
function AssetsInBoth(const A, B: TIntArray): TIntArray;
function HasAsset(const A: TIntArray; Asset: Integer): Boolean;

implementation

uses
  Math, MathX;

{ ---- Panels ---- }

function PanelBars(const P: TPanel): Integer;  { entry point }
var
  I, J: Integer;
begin
  Result := 0;
  if Length(P) = 0 then
    Exit;
  { All assets must have as many bars as the first one; that number is the
    result }
  Result := Length(P[0]);
  for I := 0 to High(P) do
  begin
    if Length(P[I]) <> Result then
      raise EFactorError.CreateFmt('asset %d has %d bars, the first one %d',
        [I, Length(P[I]), Result]);
    for J := 0 to Result - 1 do
      if Math.IsInfinite(P[I][J]) then
        raise EFactorError.CreateFmt('infinite value of asset %d at bar %d',
          [I, J]);
  end;
end;

function NewPanel(Assets, Bars: Integer): TPanel;
var
  I, J: Integer;
begin
  { A panel without any values: whoever fills it leaves NaN where nothing is
    known }
  Result := nil;
  SetLength(Result, Assets);
  for I := 0 to Assets - 1 do
  begin
    SetLength(Result[I], Bars);
    for J := 0 to Bars - 1 do
      Result[I][J] := MathX.NaN;
  end;
end;

function PanelRow(const P: TPanel; Bar: Integer): TDoubleArray;
  { entry point }
var
  I: Integer;
begin
  { One value of each asset on the same bar: the row that rankings work with }
  Result := nil;
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
  begin
    if (Bar < 0) or (Bar > High(P[I])) then
      raise EFactorError.CreateFmt('there is no bar %d', [Bar]);
    Result[I] := P[I][Bar];
  end;
end;

procedure CheckWindow(Window, Least: Integer; const Name: string);
  { entry point }
begin
  if Window < Least then
    raise EFactorError.CreateFmt('%s must be at least %d, not %d',
      [Name, Least, Window]);
end;

{ The return from A to B; NaN when one is missing or A is 0 }
function ReturnOf(A, B: Double): Double;
begin
  { NaN is tested for first, as the comparison below would raise an exception
    }
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(MathX.NaN);
  if A = 0.0 then
    Exit(MathX.NaN);
  Result := B / A - 1.0;
end;

function PanelReturns(const Prices: TPanel; Period: Integer): TPanel;
  { entry point }
var
  I, J, Bars: Integer;
begin
  CheckWindow(Period, 1, 'Period');
  Bars := PanelBars(Prices);
  Result := NewPanel(Length(Prices), Bars);
  for I := 0 to High(Prices) do
    { The first Period bars have no earlier price and stay NaN }
    for J := Period to Bars - 1 do
      Result[I][J] := ReturnOf(Prices[I][J - Period], Prices[I][J]);
end;

function PanelShift(const P: TPanel; Period: Integer): TPanel;
var
  I, J, Bars: Integer;
begin
  Bars := PanelBars(P);
  Result := NewPanel(Length(P), Bars);
  for I := 0 to High(P) do
    { Both bounds are checked, so a Period below 0 shifts towards the front }
    for J := 0 to Bars - 1 do
      if (J - Period >= 0) and (J - Period < Bars) then
        Result[I][J] := P[I][J - Period];
end;

{ ---- Factors ---- }

{ Mean and sum of squared deviations of the values from First to Last that
  are there; returns their number. Varies is False when they are all the
  same. }
function Spread(const X: TDoubleArray; First, Last: Integer;
  out Mean, Squares: Double; out Varies: Boolean): Integer;
var
  I: Integer;
  Lowest, Highest: Double;
begin
  Result := 0;
  Mean := 0.0;
  Squares := 0.0;
  { Kept for Varies only. Whether values differ is asked of them directly,
    since rounding can make the squares of equal ones a little more than 0. }
  Lowest := 0.0;
  Highest := 0.0;
  for I := First to Last do
    if not Math.IsNan(X[I]) then
    begin
      if Result = 0 then
      begin
        Lowest := X[I];
        Highest := X[I];
      end;
      Lowest := Math.Min(Lowest, X[I]);
      Highest := Math.Max(Highest, X[I]);
      Mean := Mean + X[I];
      Inc(Result);
    end;
  Varies := (Result > 0) and (Lowest <> Highest);
  if Result = 0 then
    Exit;
  Mean := Mean / Result;
  { A second pass around the finished mean is more exact than sums of squares
    }
  for I := First to Last do
    if not Math.IsNan(X[I]) then
      Squares := Squares + Sqr(X[I] - Mean);
end;

function MomentumFactor(const Close: TPanel; Window, Skip,
  ReturnsWindow: Integer): TPanel;  { entry point }
var
  Returns: TPanel;
  I, J, Count, Bars: Integer;
  Mean, Squares, Early, Late: Double;
  Varies: Boolean;
begin
  CheckWindow(Skip, 1, 'Skip');
  CheckWindow(Window, Skip + 1, 'Window');
  CheckWindow(ReturnsWindow, 2, 'ReturnsWindow');
  { A window of ReturnsWindow prices holds one return less }
  Returns := PanelReturns(Close, ReturnsWindow - 1);
  Bars := PanelBars(Close);
  Result := NewPanel(Length(Close), Bars);
  for I := 0 to High(Close) do
    for J := Window - 1 to Bars - 1 do
    begin
      { The long part of the window without its last days, then those last
        days alone. A rise that is only of late counts against the asset. }
      Early := ReturnOf(Close[I][J - Window + 1], Close[I][J - Skip + 1]);
      Late := ReturnOf(Close[I][J - Skip + 1], Close[I][J]);
      Count := Spread(Returns[I], J - Window + 1, J, Mean, Squares, Varies);
      { The difference over the deviation of the returns, so that calm and
        restless assets can be compared. Divided by Count, the deviation of
        all values, as np.nanstd does. }
      if Varies and not (Math.IsNan(Early) or Math.IsNan(Late)) then
        Result[I][J] := (Early - Late) / Sqrt(Squares / Count);
    end;
end;

function MeanReversionFactor(const Close: TPanel; Month,
  Year: Integer): TPanel;  { entry point }
var
  Returns: TPanel;
  I, J, Count, Bars: Integer;
  Mean, Squares: Double;
  Varies: Boolean;
begin
  CheckWindow(Month, 2, 'Month');
  CheckWindow(Year, 2, 'Year');
  { The return over the last month, for each bar }
  Returns := PanelReturns(Close, Month - 1);
  Bars := PanelBars(Close);
  Result := NewPanel(Length(Close), Bars);
  for I := 0 to High(Close) do
    for J := Year - 1 to Bars - 1 do
    begin
      { How such monthly returns were spread in the last year }
      Count := Spread(Returns[I], J - Year + 1, J, Mean, Squares, Varies);
      if Varies and not Math.IsNan(Returns[I][J]) then
        { Far above 0: the last month was unusually good, so a fall back to
          the mean is expected }
        Result[I][J] := (Returns[I][J] - Mean) / Sqrt(Squares / (Count - 1));
    end;
end;

function AverageDollarVolume(const Close, Volume: TPanel;
  Window: Integer): TPanel;  { entry point }
var
  I, J, K, Bars: Integer;
  Total: Double;
begin
  CheckWindow(Window, 1, 'Window');
  Bars := PanelBars(Close);
  if (Length(Volume) <> Length(Close)) or (PanelBars(Volume) <> Bars) then
    raise EFactorError.Create('prices and volumes differ in size');
  Result := NewPanel(Length(Close), Bars);
  for I := 0 to High(Close) do
    for J := Window - 1 to Bars - 1 do
    begin
      { The money traded in each bar. A bar with a missing value counts as 0,
        but is still part of the mean. }
      Total := 0.0;
      for K := J - Window + 1 to J do
        if not (Math.IsNan(Close[I][K]) or Math.IsNan(Volume[I][K])) then
          Total := Total + Close[I][K] * Volume[I][K];
      Result[I][J] := Total / Window;
    end;
end;

{ Takes the mean of all assets off each bar and, with Scale, divides by their
  deviation }
function Centred(const F: TPanel; Scale: Boolean): TPanel;
var
  I, J, Count, Bars: Integer;
  Row: TDoubleArray;
  Mean, Squares: Double;
  Varies: Boolean;
begin
  Bars := PanelBars(F);
  Result := NewPanel(Length(F), Bars);
  { From bar to bar, across the assets: values are compared with those of
    other assets on the same day }
  for J := 0 to Bars - 1 do
  begin
    Row := PanelRow(F, J);
    Count := Spread(Row, 0, High(Row), Mean, Squares, Varies);
    for I := 0 to High(F) do
      if not Math.IsNan(Row[I]) then
        if not Scale then
          Result[I][J] := Row[I] - Mean
        { Equal values can not be scaled and stay NaN }
        else if Varies then
          Result[I][J] := (Row[I] - Mean) / Sqrt(Squares / Count);
  end;
end;

function FactorDemean(const F: TPanel): TPanel;
begin
  Result := Centred(F, False);
end;

function FactorZScore(const F: TPanel): TPanel;
begin
  Result := Centred(F, True);
end;

{ ---- Choice of assets on one bar ---- }

{ The assets with a value, sorted by it; equal ones by their number }
function Ordered(const Values: TDoubleArray; Ascending: Boolean;
  const Allowed: TIntArray): TIntArray;
var
  Work: TIntArray = nil;
  I, Count, Width, Left, Middle, Right, A, B, K: Integer;

  { A comes before B, or is equal to it }
  function InOrder(A, B: Integer): Boolean;
  begin
    if Ascending then
      Result := Values[A] <= Values[B]
    else
      Result := Values[A] >= Values[B];
  end;

begin
  Result := nil;
  SetLength(Result, Length(Values));
  Count := 0;
  { Only the numbers of the assets are sorted, not the values. nil allows
    every asset, and an empty array is nil in Free Pascal, so an empty list
    allows all of them too. }
  for I := 0 to High(Values) do
    if not Math.IsNan(Values[I]) and
      ((Allowed = nil) or HasAsset(Allowed, I)) then
    begin
      Result[Count] := I;
      Inc(Count);
    end;
  SetLength(Result, Count);
  SetLength(Work, Count);
  { Merge sort from the bottom up: sorted runs of 1, 2, 4 and so on are merged
    in pairs. It keeps equal values in their old order. }
  Width := 1;
  while Width < Count do
  begin
    Left := 0;
    while Left < Count do
    begin
      { The second run can be shorter or missing at the end }
      Middle := Math.Min(Left + Width, Count);
      Right := Math.Min(Left + 2 * Width, Count);
      A := Left;
      B := Middle;
      for K := Left to Right - 1 do
        { Take from the first run while it has any and its next value is not
          behind that of the second; ties go to the first }
        if (B >= Right) or ((A < Middle) and
          InOrder(Result[A], Result[B])) then
        begin
          Work[K] := Result[A];
          Inc(A);
        end
        else
        begin
          Work[K] := Result[B];
          Inc(B);
        end;
      Left := Right;
    end;
    { The merged runs are the input of the next round }
    Result := Copy(Work);
    Width := 2 * Width;
  end;
end;

function RankAssets(const Values: TDoubleArray;
  Ascending: Boolean): TDoubleArray;
var
  Order: TIntArray;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := MathX.NaN;
  { The best one is the first; assets without a value keep NaN }
  Order := Ordered(Values, Ascending, nil);
  for I := 0 to High(Order) do
    Result[Order[I]] := I + 1;
end;

function TopAssets(const Values: TDoubleArray; Count: Integer;
  const Allowed: TIntArray): TIntArray;  { entry point }
begin
  CheckWindow(Count, 0, 'Count');
  { Copy takes fewer when there are not Count of them }
  Result := Copy(Ordered(Values, False, Allowed), 0, Count);
end;

function BottomAssets(const Values: TDoubleArray; Count: Integer;
  const Allowed: TIntArray): TIntArray;  { entry point }
begin
  CheckWindow(Count, 0, 'Count');
  Result := Copy(Ordered(Values, True, Allowed), 0, Count);
end;

function AssetsInBoth(const A, B: TIntArray): TIntArray;
var
  I, Count: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  Count := 0;
  { In the order of A }
  for I := 0 to High(A) do
    if HasAsset(B, A[I]) then
    begin
      Result[Count] := A[I];
      Inc(Count);
    end;
  SetLength(Result, Count);
end;

function HasAsset(const A: TIntArray; Asset: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(A) do
    if A[I] = Asset then
      Exit(True);
end;

end.
