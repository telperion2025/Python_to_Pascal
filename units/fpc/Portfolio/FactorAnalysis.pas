unit FactorAnalysis;

{ FactorAnalysis - does a factor tell something about the returns that
  follow it? Splits the assets of each day into quantiles by their factor
  and compares what they returned afterwards: the information coefficient,
  the returns of the quantiles and of a portfolio weighted by the factor,
  and how much the quantiles change from day to day.

  What chapter 8 of "Python for Algorithmic Trading Cookbook" does with
  Alphalens. Own code, not translated; the numbers agree with
  alphalens-reloaded 0.5.1.

    Data := FactorAnalysis.CleanFactor(Factor, Close, [5, 10, 21]);
    Ic := FactorAnalysis.InformationCoefficient(Data);
    Table := FactorAnalysis.InformationSummary(Ic);

  Factor and Close are panels, [Asset][Bar], over the same bars. A forward
  return over 5 periods is that from the close of the bar of the factor to
  the close 5 bars later.

  Differences from Alphalens:
    - Periods are counted in bars and named by their number, not by a time
      such as '5D'.
    - A day on which the quantiles can not be formed, because too many
      assets have the same factor, is left out like there, but it is an
      error only when the loss as a whole is above MaxLoss.
    - What Alphalens gives for days that are not in the data is NaN here
      too, or the day is left out; no calendar is guessed.

  Not here: the average cumulative return around an event and the output
  for Pyfolio.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Factors;

type
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TPanel = Factors.TPanel;

  TCleanOptions = record
    { Quantiles with the same number of assets each; QuantileEdges instead
      gives their bounds, such as 0, 0.1, 0.9, 1. When Bins is above 0, the
      range of the factor is cut in Bins parts of the same width;
      BinEdges gives their bounds. }
    Quantiles, Bins: Integer;
    QuantileEdges, BinEdges: TDoubleArray;
    { Halves the quantiles between the values below 0 and the others }
    ZeroAware: Boolean;
    { The group of each asset, such as its sector: a number from 0 on. nil:
      no groups. ByGroup forms the quantiles in each group. }
    Groups: TIntArray;
    ByGroup: Boolean;
    { Leaves out returns of an asset that are further from its mean than
      that many deviations; 0 keeps them all }
    FilterZ: Double;
    { The part of the factor values that may be lost }
    MaxLoss: Double;
  end;

  { A row for each bar and asset with a factor and all of its forward
    returns, in the order of the bars and then of the assets }
  TFactorData = record
    Periods: TIntArray;          { ascending }
    Bars, Assets: TIntArray;
    Values: TDoubleArray;        { the factor }
    Quantiles: TIntArray;        { from 1 on }
    Groups: TIntArray;           { nil without groups }
    Forward: TPanel;             { [Period][Row] }
    Loss: Double;                { the part of the values left out }
  end;

  { A number for each period and each of the bars }
  TPeriodSeries = record
    Periods: TIntArray;
    Bars: TIntArray;
    Values: TPanel;              { [Period][Number of the bar in Bars] }
  end;

  TInformation = record
    Period: Integer;
    Mean, Std, RiskAdjusted: Double;     { the last is Mean / Std }
    TStat, PValue: Double;       { of a mean of 0 }
    Skew, Kurtosis: Double;
  end;
  TInformationTable = array of TInformation;

  { How the assets of a day are weighted: woLongShort takes off the mean,
    so that the weights add up to 0; woGroupNeutral does so in each group;
    woEqual gives all assets of a side the same weight. The absolute
    weights of a day add up to 1. }
  TWeightOption = (woLongShort, woGroupNeutral, woEqual);
  TWeightOptions = set of TWeightOption;

  { [Period][Quantile - 1] }
  TQuantileReturns = record
    Periods: TIntArray;
    Means, Errors: TPanel;       { Errors: the standard error of Means }
  end;

  TAlphaBeta = record
    Period: Integer;
    Alpha: Double;               { for a year of 252 bars }
    Beta: Double;
  end;
  TAlphaBetas = array of TAlphaBeta;

const
  cLongShort = [woLongShort];

function CleanOptions(Quantiles: Integer = 5): TCleanOptions;
{ get_clean_factor_and_forward_returns }
function CleanFactor(const Factor, Close: TPanel;
  const Periods: array of Integer): TFactorData; overload;
function CleanFactor(const Factor, Close: TPanel;
  const Periods: array of Integer; const Options: TCleanOptions):
  TFactorData; overload;
function QuantileCount(const Data: TFactorData): Integer;

{ ---- Information coefficient ---- }
{ factor_information_coefficient: Spearman's rank correlation of the factor
  with the returns that follow, for each bar. GroupAdjust takes the mean of
  its group off each return. Group: only the assets of that group. }
function InformationCoefficient(const Data: TFactorData;
  GroupAdjust: Boolean = False; Group: Integer = -1): TPeriodSeries;
{ plot_information_table }
function InformationSummary(const Ic: TPeriodSeries): TInformationTable;

{ ---- Returns ---- }
{ factor_weights: a weight for each row }
function FactorWeights(const Data: TFactorData;
  Options: TWeightOptions = cLongShort): TDoubleArray;
{ factor_returns(by_asset=True): [Period][Row] }
function FactorReturnsByAsset(const Data: TFactorData;
  Options: TWeightOptions = cLongShort): TPanel;
{ factor_returns }
function FactorReturns(const Data: TFactorData;
  Options: TWeightOptions = cLongShort): TPeriodSeries;
{ factor_cumulative_returns: starts from 1. Period is one of
  Data.Periods. }
function CumulativeFactorReturns(const Returns: TPeriodSeries;
  Period: Integer): TDoubleArray;
{ mean_return_by_quantile. Demeaned takes the mean of the bar off each
  return, GroupAdjust that of the group. Group: only that group. }
function MeanReturnByQuantile(const Data: TFactorData;
  Demeaned: Boolean = True; GroupAdjust: Boolean = False;
  Group: Integer = -1): TQuantileReturns;
{ The same with by_date=True, for one quantile }
function QuantileReturns(const Data: TFactorData; Quantile: Integer;
  Demeaned: Boolean = True; GroupAdjust: Boolean = False;
  Group: Integer = -1): TPeriodSeries;
{ compute_mean_returns_spread: half of the difference between the mean
  returns of two quantiles, so that both sides together are 100 percent of
  the money }
function QuantileSpread(const Data: TFactorData; Upper, Lower: Integer;
  Demeaned: Boolean = True; GroupAdjust: Boolean = False): TPeriodSeries;
{ factor_alpha_beta: the returns of the factor against the mean return of
  all assets }
function FactorAlphaBeta(const Data: TFactorData;
  Options: TWeightOptions = cLongShort): TAlphaBetas;

{ ---- Turnover ---- }
{ quantile_turnover: the part of the assets in the quantile that were not
  in it Lag bars before. A value for each bar from the first to the last
  one of the data; NaN when one of the two bars has no such quantile. }
function QuantileTurnover(const Data: TFactorData; Quantile: Integer;
  Lag: Integer = 1): TDoubleArray;
{ factor_rank_autocorrelation: the correlation of the ranks with those Lag
  bars before, for the same bars }
function RankAutocorrelation(const Data: TFactorData;
  Lag: Integer = 1): TDoubleArray;

implementation

uses
  Math, MathX, StatsModels, RiskMetrics;

{ ---- Helpers ---- }

{ Mean and sample deviation of the values that are there }
procedure MeanStd(const X: TDoubleArray; out Mean, Std: Double;
  out Count: Integer);
var
  I: Integer;
  Lowest, Highest: Double;
begin
  Count := 0;
  Mean := 0.0;
  Std := 0.0;
  Lowest := Math.Infinity;
  Highest := -Lowest;
  for I := 0 to High(X) do
    if not Math.IsNan(X[I]) then
    begin
      Mean := Mean + X[I];
      Lowest := Math.Min(Lowest, X[I]);
      Highest := Math.Max(Highest, X[I]);
      Inc(Count);
    end;
  if Count = 0 then
  begin
    Mean := MathX.NaN;
    Std := MathX.NaN;
    Exit;
  end;
  Mean := Mean / Count;
  if Count = 1 then
  begin
    Std := MathX.NaN;
    Exit;
  end;
  if Lowest = Highest then
    Exit;
  for I := 0 to High(X) do
    if not Math.IsNan(X[I]) then
      Std := Std + Sqr(X[I] - Mean);
  Std := Sqrt(Std / (Count - 1));
end;

{ Ranks from 1, equal values with the mean of theirs }
function AverageRanks(const X: TDoubleArray): TDoubleArray;
var
  Order: TIntArray;
  I, J, K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  Order := StatsModels.StatsArgSort(X);
  I := 0;
  while I <= High(X) do
  begin
    J := I;
    while (J < High(X)) and (X[Order[J + 1]] = X[Order[I]]) do
      Inc(J);
    for K := I to J do
      Result[Order[K]] := 0.5 * (I + J) + 1.0;
    I := J + 1;
  end;
end;

{ Pearson's correlation; NaN when a side does not vary }
function Correlation(const X, Y: TDoubleArray): Double;
var
  I: Integer;
  MeanX, MeanY, Sxx, Syy, Sxy: Double;
begin
  if Length(X) < 2 then
    Exit(MathX.NaN);
  MeanX := StatsModels.StatsMean(X);
  MeanY := StatsModels.StatsMean(Y);
  Sxx := 0.0;
  Syy := 0.0;
  Sxy := 0.0;
  for I := 0 to High(X) do
  begin
    Sxx := Sxx + Sqr(X[I] - MeanX);
    Syy := Syy + Sqr(Y[I] - MeanY);
    Sxy := Sxy + (X[I] - MeanX) * (Y[I] - MeanY);
  end;
  if (Sxx = 0.0) or (Syy = 0.0) then
    Exit(MathX.NaN);
  Result := EnsureRange(Sxy / (Sqrt(Sxx) * Sqrt(Syy)), -1.0, 1.0);
end;

{ The row after the last one of the bar that starts at First }
function BarEnd(const Data: TFactorData; First: Integer): Integer;
begin
  Result := First + 1;
  while (Result <= High(Data.Bars)) and
    (Data.Bars[Result] = Data.Bars[First]) do
    Inc(Result);
end;

{ The rows where each bar starts, and at the end the number of rows }
function BarStarts(const Data: TFactorData): TIntArray;
var
  Count, Row: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Data.Bars) + 1);
  Count := 0;
  Row := 0;
  while Row <= High(Data.Bars) do
  begin
    Result[Count] := Row;
    Inc(Count);
    Row := BarEnd(Data, Row);
  end;
  Result[Count] := Length(Data.Bars);
  SetLength(Result, Count + 1);
end;

procedure CheckGroups(const Data: TFactorData; Needed: Boolean);
  { entry point }
begin
  if Needed and (Data.Groups = nil) and (Length(Data.Bars) > 0) then
    raise EFactorError.Create('the factor data have no groups');
end;

{ ---- Quantiles ---- }

function CleanOptions(Quantiles: Integer): TCleanOptions;
begin
  Result := Default(TCleanOptions);
  Result.Quantiles := Quantiles;
  Result.FilterZ := 20.0;
  Result.MaxLoss := 0.35;
end;

{ The value at the part Q of the sorted values, linear in between. Takes
  the same steps as NumPy, since a value often falls right on the edge of a
  quantile and must come out on the same side of it. }
function QuantileOf(const Sorted: TDoubleArray; Q: Double): Double;
var
  Place, Rest, Step: Double;
  Below: Integer;
begin
  Q := Q * 100.0;
  Q := Q / 100.0;
  Place := (Length(Sorted) - 1) * Q;
  Below := Trunc(Place);
  if Below >= High(Sorted) then
    Exit(Sorted[High(Sorted)]);
  Rest := Place - Below;
  Step := Sorted[Below + 1] - Sorted[Below];
  if Rest >= 0.5 then
    Result := Sorted[Below + 1] - Step * (1.0 - Rest)
  else
    Result := Sorted[Below] + Step * Rest;
end;

{ Edges of N parts of the same width }
function EvenEdges(First, Last: Double; N: Integer): TDoubleArray;
var
  I: Integer;
  Step: Double;
begin
  Result := nil;
  SetLength(Result, N + 1);
  Step := (Last - First) / N;
  for I := 0 to N do
    Result[I] := I * Step + First;
  Result[N] := Last;
end;

{ Numbers the bins of the values from 1 on, 0 outside of them. False when
  two edges are the same. WithLowest puts the first edge into bin 1. }
function PutInBins(const X, Edges: TDoubleArray; WithLowest: Boolean;
  out Bins: TIntArray): Boolean;
var
  I, J: Integer;
begin
  Bins := nil;
  SetLength(Bins, Length(X));
  for J := 1 to High(Edges) do
    if Edges[J] <= Edges[J - 1] then
      Exit(False);
  for I := 0 to High(X) do
  begin
    J := 0;
    while (J <= High(Edges)) and (Edges[J] < X[I]) do
      Inc(J);
    if J > High(Edges) then
      J := 0;
    if WithLowest and (X[I] = Edges[0]) then
      J := 1;
    Bins[I] := J;
  end;
  Result := True;
end;

{ pd.qcut or pd.cut into Parts; False when it can not be done }
function SplitValues(const X: TDoubleArray; const Options: TCleanOptions;
  Parts: Integer; out Bins: TIntArray): Boolean;
var
  Order: TIntArray;
  Sorted, Edges: TDoubleArray;
  I: Integer;
  Lowest, Highest: Double;
begin
  Bins := nil;
  if (Length(X) = 0) or (Parts < 1) then
    Exit(False);
  Order := StatsModels.StatsArgSort(X);
  Sorted := nil;
  SetLength(Sorted, Length(X));
  for I := 0 to High(X) do
    Sorted[I] := X[Order[I]];
  if Options.BinEdges <> nil then
    Exit(PutInBins(X, Options.BinEdges, False, Bins));
  if Options.Bins > 0 then
  begin
    Lowest := Sorted[0];
    Highest := Sorted[High(Sorted)];
    if Lowest = Highest then
    begin
      { a small room around the only value }
      if Lowest = 0.0 then
      begin
        Lowest := -0.001;
        Highest := 0.001;
      end
      else
      begin
        Lowest := Lowest - 0.001 * Abs(Lowest);
        Highest := Highest + 0.001 * Abs(Highest);
      end;
      Edges := EvenEdges(Lowest, Highest, Parts);
    end
    else
    begin
      Edges := EvenEdges(Lowest, Highest, Parts);
      Edges[0] := Edges[0] - (Highest - Lowest) * 0.001;
    end;
    Exit(PutInBins(X, Edges, False, Bins));
  end;
  if Options.QuantileEdges <> nil then
    Edges := Copy(Options.QuantileEdges)
  else
    Edges := EvenEdges(0.0, 1.0, Parts);
  for I := 0 to High(Edges) do
    Edges[I] := QuantileOf(Sorted, Edges[I]);
  Result := PutInBins(X, Edges, True, Bins);
end;

function SplitAll(const X: TDoubleArray; const Options: TCleanOptions):
  TIntArray;
var
  Parts, Half, I, Side: Integer;
  Rows: array[0..1] of TIntArray;
  Values: array[0..1] of TDoubleArray;
  Bins: TIntArray;
begin
  Result := nil;
  SetLength(Result, Length(X));
  Parts := Options.Quantiles;
  if Options.Bins > 0 then
    Parts := Options.Bins;
  if not Options.ZeroAware then
  begin
    if SplitValues(X, Options, Parts, Bins) then
      Result := Bins;
    Exit;
  end;
  Half := Parts div 2;
  for Side := 0 to 1 do
  begin
    Rows[Side] := nil;
    Values[Side] := nil;
  end;
  for I := 0 to High(X) do
  begin
    Side := Ord(X[I] >= 0.0);
    SetLength(Rows[Side], Length(Rows[Side]) + 1);
    Rows[Side][High(Rows[Side])] := I;
    SetLength(Values[Side], Length(Values[Side]) + 1);
    Values[Side][High(Values[Side])] := X[I];
  end;
  for Side := 0 to 1 do
  begin
    if not SplitValues(Values[Side], Options, Half, Bins) then
    begin
      { without one of the sides the day is left out }
      for I := 0 to High(Result) do
        Result[I] := 0;
      Exit;
    end;
    for I := 0 to High(Bins) do
      if Bins[I] > 0 then
        Result[Rows[Side][I]] := Bins[I] + Side * Half;
  end;
end;

{ ---- Clean data ---- }

procedure CheckEdges(const Edges: TDoubleArray; const Name: string);
  { entry point }
var
  I: Integer;
begin
  if Edges = nil then
    Exit;
  if Length(Edges) < 2 then
    raise EFactorError.Create(Name + ' needs two edges or more');
  for I := 0 to High(Edges) do
    if Math.IsNan(Edges[I]) then
      raise EFactorError.Create(Name + ' has a missing value')
    else if (I > 0) and (Edges[I] <= Edges[I - 1]) then
      raise EFactorError.Create(Name + ' must go up');
end;

procedure CheckOptions(const O: TCleanOptions; AssetCount: Integer);
  { entry point }
var
  I: Integer;
begin
  if (O.Quantiles < 1) or (O.Bins < 0) then
    raise EFactorError.Create('there must be a quantile at least');
  if O.ZeroAware and ((O.QuantileEdges <> nil) or (O.BinEdges <> nil)) then
    raise EFactorError.Create('ZeroAware needs a number of quantiles, not ' +
      'their edges');
  CheckEdges(O.QuantileEdges, 'QuantileEdges');
  CheckEdges(O.BinEdges, 'BinEdges');
  if (O.QuantileEdges <> nil) and ((O.QuantileEdges[0] < 0.0) or
    (O.QuantileEdges[High(O.QuantileEdges)] > 1.0)) then
    raise EFactorError.Create('QuantileEdges must be from 0 to 1');
  if (O.Groups <> nil) and (Length(O.Groups) <> AssetCount) then
    raise EFactorError.CreateFmt('%d groups for %d assets',
      [Length(O.Groups), AssetCount]);
  for I := 0 to High(O.Groups) do
    if O.Groups[I] < 0 then
      raise EFactorError.Create('a group must be 0 or above');
  if O.ByGroup and (O.Groups = nil) then
    raise EFactorError.Create('ByGroup needs groups');
end;

{ prices.ffill().pct_change(Period).shift(-Period), without the values
  that are too far off }
function ForwardOf(const Close: TDoubleArray; Period: Integer;
  FilterZ: Double; const Factor: TDoubleArray): TDoubleArray;
var
  Filled: TDoubleArray;
  I, Count: Integer;
  Mean, Std: Double;
begin
  Filled := Copy(Close);
  for I := 1 to High(Filled) do
    if Math.IsNan(Filled[I]) then
      Filled[I] := Filled[I - 1];
  Result := nil;
  SetLength(Result, Length(Close));
  for I := 0 to High(Result) do
  begin
    Result[I] := MathX.NaN;
    if (I + Period <= High(Filled)) and not Math.IsNan(Filled[I]) then
      if Filled[I] <> 0.0 then
        Result[I] := Filled[I + Period] / Filled[I] - 1.0;
  end;
  if (FilterZ <= 0.0) or (Factor = nil) then
    Exit;
  MeanStd(Result, Mean, Std, Count);
  if Count < 2 then
    Exit;
  for I := 0 to High(Result) do
    if not Math.IsNan(Result[I]) then
      if Abs(Result[I] - Mean) > FilterZ * Std then
        Result[I] := MathX.NaN;
end;

function CleanFactor(const Factor, Close: TPanel;
  const Periods: array of Integer): TFactorData;
begin
  Result := CleanFactor(Factor, Close, Periods, CleanOptions);
end;

function CleanFactor(const Factor, Close: TPanel;
  const Periods: array of Integer; const Options: TCleanOptions):
  TFactorData;  { entry point }
var
  Forward: array of TPanel = nil;        { [Period][Asset][Bar] }
  Bars, I, J, P, Row, Kept, Total, Group, LastGroup: Integer;
  Members: TIntArray = nil;
  Values: TDoubleArray = nil;
  Bins, Starts: TIntArray;
  Complete: Boolean;

  procedure Resize(Count: Integer);
  var
    K: Integer;
  begin
    SetLength(Result.Bars, Count);
    SetLength(Result.Assets, Count);
    SetLength(Result.Values, Count);
    SetLength(Result.Quantiles, Count);
    if Options.Groups <> nil then
      SetLength(Result.Groups, Count);
    for K := 0 to High(Result.Forward) do
      SetLength(Result.Forward[K], Count);
  end;

begin
  Result := Default(TFactorData);
  Bars := Factors.PanelBars(Factor);
  if (Length(Close) <> Length(Factor)) or
    (Factors.PanelBars(Close) <> Bars) then
    raise EFactorError.Create('factor and prices differ in size');
  if Length(Periods) = 0 then
    raise EFactorError.Create('there must be a period at least');
  CheckOptions(Options, Length(Factor));
  { the periods in order }
  for I := 0 to High(Periods) do
  begin
    if Periods[I] < 1 then
      raise EFactorError.CreateFmt('a period must be at least 1, not %d',
        [Periods[I]]);
    J := Length(Result.Periods);
    SetLength(Result.Periods, J + 1);
    while (J > 0) and (Result.Periods[J - 1] > Periods[I]) do
    begin
      Result.Periods[J] := Result.Periods[J - 1];
      Dec(J);
    end;
    Result.Periods[J] := Periods[I];
  end;
  SetLength(Forward, Length(Result.Periods));
  SetLength(Result.Forward, Length(Result.Periods));
  for P := 0 to High(Forward) do
  begin
    SetLength(Forward[P], Length(Close));
    for I := 0 to High(Close) do
      Forward[P][I] := ForwardOf(Close[I], Result.Periods[P],
        Options.FilterZ, Factor[I]);
  end;
  { the rows that are complete }
  Resize(Length(Factor) * Bars);
  Row := 0;
  Total := 0;
  for J := 0 to Bars - 1 do
    for I := 0 to High(Factor) do
    begin
      if Math.IsNan(Factor[I][J]) then
        Continue;
      Inc(Total);
      Complete := True;
      for P := 0 to High(Forward) do
        Complete := Complete and not Math.IsNan(Forward[P][I][J]);
      if not Complete then
        Continue;
      Result.Bars[Row] := J;
      Result.Assets[Row] := I;
      Result.Values[Row] := Factor[I][J];
      if Options.Groups <> nil then
        Result.Groups[Row] := Options.Groups[I];
      for P := 0 to High(Forward) do
        Result.Forward[P][Row] := Forward[P][I][J];
      Inc(Row);
    end;
  Resize(Row);
  { their quantiles }
  LastGroup := 0;
  if Options.ByGroup then
    for I := 0 to High(Options.Groups) do
      LastGroup := Math.Max(LastGroup, Options.Groups[I]);
  Starts := BarStarts(Result);
  for J := 0 to High(Starts) - 1 do
    for Group := 0 to LastGroup do
    begin
      SetLength(Members, 0);
      SetLength(Values, 0);
      for I := Starts[J] to Starts[J + 1] - 1 do
        if not Options.ByGroup or (Result.Groups[I] = Group) then
        begin
          SetLength(Members, Length(Members) + 1);
          Members[High(Members)] := I;
          SetLength(Values, Length(Values) + 1);
          Values[High(Values)] := Result.Values[I];
        end;
      Bins := SplitAll(Values, Options);
      for I := 0 to High(Members) do
        Result.Quantiles[Members[I]] := Bins[I];
    end;
  { without those that have none }
  Kept := 0;
  for I := 0 to Row - 1 do
    if Result.Quantiles[I] > 0 then
    begin
      Result.Bars[Kept] := Result.Bars[I];
      Result.Assets[Kept] := Result.Assets[I];
      Result.Values[Kept] := Result.Values[I];
      Result.Quantiles[Kept] := Result.Quantiles[I];
      if Options.Groups <> nil then
        Result.Groups[Kept] := Result.Groups[I];
      for P := 0 to High(Forward) do
        Result.Forward[P][Kept] := Result.Forward[P][I];
      Inc(Kept);
    end;
  Resize(Kept);
  if Total = 0 then
    raise EFactorError.Create('the factor has no values');
  Result.Loss := (Total - Kept) / Total;
  if Result.Loss > Options.MaxLoss then
    raise EFactorError.CreateFmt('%d percent of the factor values are ' +
      'lost, more than the %d percent of MaxLoss; the prices must go on ' +
      'after the last factor, and the assets must differ enough to form ' +
      'quantiles', [Round(100.0 * Result.Loss),
      Round(100.0 * Options.MaxLoss)]);
end;

function QuantileCount(const Data: TFactorData): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Data.Quantiles) do
    Result := Math.Max(Result, Data.Quantiles[I]);
end;

{ The forward returns less the mean of their bar, or of their group }
function Demean(const Data: TFactorData; ByGroup: Boolean): TPanel;
var
  Starts: TIntArray;
  Done: array of Boolean = nil;
  I, J, K, P, Count: Integer;
  Mean: Double;

  function Same(A, B: Integer): Boolean;
  begin
    Result := not ByGroup or (Data.Groups[A] = Data.Groups[B]);
  end;

begin
  Result := nil;
  SetLength(Result, Length(Data.Forward));
  Starts := BarStarts(Data);
  for P := 0 to High(Result) do
  begin
    Result[P] := Copy(Data.Forward[P]);
    Done := nil;
    SetLength(Done, Length(Data.Bars));
    for J := 0 to High(Starts) - 1 do
      for I := Starts[J] to Starts[J + 1] - 1 do
      begin
        if Done[I] then
          Continue;
        Mean := 0.0;
        Count := 0;
        for K := I to Starts[J + 1] - 1 do
          if Same(I, K) then
          begin
            Mean := Mean + Data.Forward[P][K];
            Inc(Count);
          end;
        Mean := Mean / Count;
        for K := I to Starts[J + 1] - 1 do
          if Same(I, K) then
          begin
            Result[P][K] := Data.Forward[P][K] - Mean;
            Done[K] := True;
          end;
      end;
  end;
end;

{ A series with room for each bar of the data }
function NewSeries(const Data: TFactorData; const Starts: TIntArray):
  TPeriodSeries;
var
  J: Integer;
begin
  Result.Periods := Copy(Data.Periods);
  Result.Values := Factors.NewPanel(Length(Data.Periods), High(Starts));
  Result.Bars := nil;
  SetLength(Result.Bars, High(Starts));
  for J := 0 to High(Result.Bars) do
    Result.Bars[J] := Data.Bars[Starts[J]];
end;

{ Leaves out the bars without a value in any period }
procedure DropEmpty(var S: TPeriodSeries);
var
  J, P, Kept: Integer;
  Any: Boolean;
begin
  Kept := 0;
  for J := 0 to High(S.Bars) do
  begin
    Any := False;
    for P := 0 to High(S.Values) do
      Any := Any or not Math.IsNan(S.Values[P][J]);
    if not Any then
      Continue;
    S.Bars[Kept] := S.Bars[J];
    for P := 0 to High(S.Values) do
      S.Values[P][Kept] := S.Values[P][J];
    Inc(Kept);
  end;
  SetLength(S.Bars, Kept);
  for P := 0 to High(S.Values) do
    SetLength(S.Values[P], Kept);
end;

{ ---- Information coefficient ---- }

function InformationCoefficient(const Data: TFactorData;
  GroupAdjust: Boolean; Group: Integer): TPeriodSeries;
var
  Starts: TIntArray;
  Returns: TPanel;
  X: TDoubleArray = nil;
  Y: TDoubleArray = nil;
  I, J, P, Count: Integer;
begin
  CheckGroups(Data, GroupAdjust or (Group >= 0));
  Starts := BarStarts(Data);
  Result := NewSeries(Data, Starts);
  Returns := Data.Forward;
  if GroupAdjust then
    Returns := Demean(Data, True);
  for P := 0 to High(Returns) do
    for J := 0 to High(Result.Bars) do
    begin
      Count := Starts[J + 1] - Starts[J];
      SetLength(X, Count);
      SetLength(Y, Count);
      Count := 0;
      for I := Starts[J] to Starts[J + 1] - 1 do
        if (Group < 0) or (Data.Groups[I] = Group) then
        begin
          X[Count] := Data.Values[I];
          Y[Count] := Returns[P][I];
          Inc(Count);
        end;
      SetLength(X, Count);
      SetLength(Y, Count);
      Result.Values[P][J] := Correlation(AverageRanks(X), AverageRanks(Y));
    end;
  if Group >= 0 then
    DropEmpty(Result);
end;

function InformationSummary(const Ic: TPeriodSeries): TInformationTable;
var
  P, I, Count: Integer;
  X: TDoubleArray;
begin
  Result := nil;
  SetLength(Result, Length(Ic.Periods));
  for P := 0 to High(Result) do
  begin
    Result[P].Period := Ic.Periods[P];
    MeanStd(Ic.Values[P], Result[P].Mean, Result[P].Std, Count);
    Result[P].RiskAdjusted := MathX.NaN;
    Result[P].TStat := MathX.NaN;
    Result[P].PValue := MathX.NaN;
    Result[P].Skew := MathX.NaN;
    Result[P].Kurtosis := MathX.NaN;
    if Count < 2 then
      Continue;
    if Result[P].Std = 0.0 then
      Continue;
    X := nil;
    SetLength(X, Count);
    Count := 0;
    for I := 0 to High(Ic.Values[P]) do
      if not Math.IsNan(Ic.Values[P][I]) then
      begin
        X[Count] := Ic.Values[P][I];
        Inc(Count);
      end;
    Result[P].RiskAdjusted := Result[P].Mean / Result[P].Std;
    Result[P].TStat := Result[P].RiskAdjusted * Sqrt(Count);
    Result[P].PValue := 2.0 * StatsModels.StudentSf(Abs(Result[P].TStat),
      Count - 1);
    Result[P].Skew := RiskMetrics.ReturnSkew(X);
    Result[P].Kurtosis := RiskMetrics.ReturnKurtosis(X);
  end;
end;

{ ---- Returns ---- }

{ Makes the absolute weights of the rows add up to 1 }
procedure ScaleWeights(var W: TDoubleArray; const Rows: TIntArray);
var
  I: Integer;
  Total: Double;
begin
  Total := 0.0;
  for I := 0 to High(Rows) do
    Total := Total + Abs(W[Rows[I]]);
  for I := 0 to High(Rows) do
    if Total = 0.0 then
      W[Rows[I]] := 0.0
    else
      W[Rows[I]] := W[Rows[I]] / Total;
end;

{ The weights of some rows from their factors }
procedure WeighRows(var W: TDoubleArray; const Rows: TIntArray;
  LongShort, Equal: Boolean);
var
  X: TDoubleArray = nil;
  I, Above, Below: Integer;
  Middle: Double;
  Same: Boolean;
begin
  if Length(Rows) = 0 then
    Exit;
  SetLength(X, Length(Rows));
  Same := True;
  for I := 0 to High(Rows) do
  begin
    X[I] := W[Rows[I]];
    Same := Same and (X[I] = X[0]);
  end;
  Middle := 0.0;
  if LongShort then
    if Same then
      Middle := X[0]
    else if Equal then
      Middle := StatsModels.StatsMedian(X)
    else
      Middle := StatsModels.StatsMean(X);
  Above := 0;
  Below := 0;
  for I := 0 to High(Rows) do
  begin
    X[I] := X[I] - Middle;
    Above := Above + Ord(X[I] > 0.0);
    Below := Below + Ord(X[I] < 0.0);
  end;
  for I := 0 to High(Rows) do
  begin
    if Equal then
    begin
      X[I] := Math.Sign(X[I]);
      if LongShort and (X[I] > 0.0) then
        X[I] := X[I] / Above
      else if LongShort and (X[I] < 0.0) then
        X[I] := X[I] / Below;
    end;
    W[Rows[I]] := X[I];
  end;
  ScaleWeights(W, Rows);
end;

function FactorWeights(const Data: TFactorData;
  Options: TWeightOptions): TDoubleArray;
var
  Starts: TIntArray;
  Rows: TIntArray = nil;
  I, J, Group, LastGroup, Count: Integer;
  ByGroup: Boolean;
begin
  ByGroup := woGroupNeutral in Options;
  CheckGroups(Data, ByGroup);
  Result := Copy(Data.Values);
  LastGroup := 0;
  if ByGroup then
    for I := 0 to High(Data.Groups) do
      LastGroup := Math.Max(LastGroup, Data.Groups[I]);
  Starts := BarStarts(Data);
  for J := 0 to High(Starts) - 1 do
  begin
    for Group := 0 to LastGroup do
    begin
      SetLength(Rows, Starts[J + 1] - Starts[J]);
      Count := 0;
      for I := Starts[J] to Starts[J + 1] - 1 do
        if not ByGroup or (Data.Groups[I] = Group) then
        begin
          Rows[Count] := I;
          Inc(Count);
        end;
      SetLength(Rows, Count);
      WeighRows(Result, Rows, woLongShort in Options, woEqual in Options);
    end;
    if ByGroup then
    begin
      SetLength(Rows, Starts[J + 1] - Starts[J]);
      for I := 0 to High(Rows) do
        Rows[I] := Starts[J] + I;
      ScaleWeights(Result, Rows);
    end;
  end;
end;

function FactorReturnsByAsset(const Data: TFactorData;
  Options: TWeightOptions): TPanel;
var
  W: TDoubleArray;
  P, I: Integer;
begin
  W := FactorWeights(Data, Options);
  Result := nil;
  SetLength(Result, Length(Data.Forward));
  for P := 0 to High(Result) do
  begin
    SetLength(Result[P], Length(W));
    for I := 0 to High(W) do
      Result[P][I] := W[I] * Data.Forward[P][I];
  end;
end;

function FactorReturns(const Data: TFactorData;
  Options: TWeightOptions): TPeriodSeries;
var
  Starts: TIntArray;
  Parts: TPanel;
  P, I, J: Integer;
  Total: Double;
begin
  Starts := BarStarts(Data);
  Result := NewSeries(Data, Starts);
  Parts := FactorReturnsByAsset(Data, Options);
  for P := 0 to High(Parts) do
    for J := 0 to High(Result.Bars) do
    begin
      Total := 0.0;
      for I := Starts[J] to Starts[J + 1] - 1 do
        Total := Total + Parts[P][I];
      Result.Values[P][J] := Total;
    end;
end;

{ The number of Period in the list }
function PeriodIndex(const Periods: TIntArray; Period: Integer): Integer;
  { entry point }
begin
  for Result := 0 to High(Periods) do
    if Periods[Result] = Period then
      Exit;
  raise EFactorError.CreateFmt('the data have no period %d', [Period]);
end;

function CumulativeFactorReturns(const Returns: TPeriodSeries;
  Period: Integer): TDoubleArray;
begin
  Result := RiskMetrics.CumReturns(
    Returns.Values[PeriodIndex(Returns.Periods, Period)], 1.0);
end;

function QuantileReturns(const Data: TFactorData; Quantile: Integer;
  Demeaned, GroupAdjust: Boolean; Group: Integer): TPeriodSeries;
var
  Starts: TIntArray;
  Returns: TPanel;
  P, I, J, Count: Integer;
  Total: Double;
begin
  CheckGroups(Data, GroupAdjust or (Group >= 0));
  Starts := BarStarts(Data);
  Result := NewSeries(Data, Starts);
  Returns := Data.Forward;
  if Demeaned or GroupAdjust then
    Returns := Demean(Data, GroupAdjust);
  for P := 0 to High(Returns) do
    for J := 0 to High(Result.Bars) do
    begin
      Total := 0.0;
      Count := 0;
      for I := Starts[J] to Starts[J + 1] - 1 do
        if (Data.Quantiles[I] = Quantile) and
          ((Group < 0) or (Data.Groups[I] = Group)) then
        begin
          Total := Total + Returns[P][I];
          Inc(Count);
        end;
      if Count > 0 then
        Result.Values[P][J] := Total / Count;
    end;
end;

function MeanReturnByQuantile(const Data: TFactorData; Demeaned,
  GroupAdjust: Boolean; Group: Integer): TQuantileReturns;
var
  S: TPeriodSeries;
  Q, P, Count, Quantiles: Integer;
  Mean, Std: Double;
begin
  Quantiles := QuantileCount(Data);
  Result.Periods := Copy(Data.Periods);
  Result.Means := Factors.NewPanel(Length(Data.Periods), Quantiles);
  Result.Errors := Factors.NewPanel(Length(Data.Periods), Quantiles);
  for Q := 1 to Quantiles do
  begin
    S := QuantileReturns(Data, Q, Demeaned, GroupAdjust, Group);
    for P := 0 to High(S.Values) do
    begin
      MeanStd(S.Values[P], Mean, Std, Count);
      Result.Means[P][Q - 1] := Mean;
      if Count > 1 then
        Result.Errors[P][Q - 1] := Std / Sqrt(Count);
    end;
  end;
end;

function QuantileSpread(const Data: TFactorData; Upper, Lower: Integer;
  Demeaned, GroupAdjust: Boolean): TPeriodSeries;
var
  Under: TPeriodSeries;
  P, J: Integer;
begin
  Result := QuantileReturns(Data, Upper, Demeaned, GroupAdjust);
  Under := QuantileReturns(Data, Lower, Demeaned, GroupAdjust);
  for P := 0 to High(Result.Values) do
    for J := 0 to High(Result.Bars) do
      if Math.IsNan(Result.Values[P][J]) or
        Math.IsNan(Under.Values[P][J]) then
        Result.Values[P][J] := MathX.NaN
      else
        Result.Values[P][J] :=
          (Result.Values[P][J] - Under.Values[P][J]) / 2.0;
end;

function FactorAlphaBeta(const Data: TFactorData;
  Options: TWeightOptions): TAlphaBetas;
var
  Starts: TIntArray;
  Returns: TPeriodSeries;
  X: TStatsMatrix = nil;
  Fit: TDoubleArray;
  P, I, J, Rank: Integer;
begin
  Starts := BarStarts(Data);
  Returns := FactorReturns(Data, Options);
  Result := nil;
  SetLength(Result, Length(Data.Periods));
  for P := 0 to High(Result) do
  begin
    Result[P].Period := Data.Periods[P];
    Result[P].Alpha := MathX.NaN;
    Result[P].Beta := MathX.NaN;
    X := nil;
    SetLength(X, 2);
    SetLength(X[0], Length(Returns.Bars));
    SetLength(X[1], Length(Returns.Bars));
    for J := 0 to High(Returns.Bars) do
    begin
      X[0][J] := 1.0;
      for I := Starts[J] to Starts[J + 1] - 1 do
        X[1][J] := X[1][J] + Data.Forward[P][I];
      X[1][J] := X[1][J] / (Starts[J + 1] - Starts[J]);
    end;
    if Length(Returns.Bars) < 2 then
      Continue;
    Fit := StatsModels.LeastSquares(Returns.Values[P], X, Rank);
    if Rank < 2 then
      Continue;
    if Fit[0] > -1.0 then
      Result[P].Alpha := Math.Power(1.0 + Fit[0],
        252.0 / Data.Periods[P]) - 1.0;
    Result[P].Beta := Fit[1];
  end;
end;

{ ---- Turnover ---- }

{ The first row of each bar from the first to the last one of the data, -1
  for a bar without rows }
function RowsByBar(const Data: TFactorData; Lag: Integer): TIntArray;
  { entry point }
var
  I: Integer;
begin
  if Lag < 1 then
    raise EFactorError.Create('Lag must be at least 1');
  Result := nil;
  if Length(Data.Bars) = 0 then
    Exit;
  SetLength(Result, Data.Bars[High(Data.Bars)] - Data.Bars[0] + 1);
  for I := 0 to High(Result) do
    Result[I] := -1;
  for I := High(Data.Bars) downto 0 do
    Result[Data.Bars[I] - Data.Bars[0]] := I;
end;

function QuantileTurnover(const Data: TFactorData; Quantile,
  Lag: Integer): TDoubleArray;
var
  Rows, Now, Before: TIntArray;
  I, J, New: Integer;

  function Members(First: Integer): TIntArray;
  var
    K: Integer;
  begin
    Result := nil;
    if First < 0 then
      Exit;
    for K := First to BarEnd(Data, First) - 1 do
      if Data.Quantiles[K] = Quantile then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Data.Assets[K];
      end;
  end;

begin
  Rows := RowsByBar(Data, Lag);
  Result := nil;
  SetLength(Result, Length(Rows));
  for J := 0 to High(Rows) do
  begin
    Result[J] := MathX.NaN;
    if J < Lag then
      Continue;
    Now := Members(Rows[J]);
    Before := Members(Rows[J - Lag]);
    if (Now = nil) or (Before = nil) then
      Continue;
    New := 0;
    for I := 0 to High(Now) do
      New := New + Ord(not Factors.HasAsset(Before, Now[I]));
    Result[J] := New / Length(Now);
  end;
end;

function RankAutocorrelation(const Data: TFactorData;
  Lag: Integer): TDoubleArray;
var
  Rows: TIntArray;
  Ranks: array of TDoubleArray = nil;
  X: TDoubleArray = nil;
  Y: TDoubleArray = nil;
  I, J, A, B, Count: Integer;
begin
  Rows := RowsByBar(Data, Lag);
  Result := nil;
  SetLength(Result, Length(Rows));
  SetLength(Ranks, Length(Rows));
  for J := 0 to High(Rows) do
    if Rows[J] >= 0 then
      Ranks[J] := AverageRanks(Copy(Data.Values, Rows[J],
        BarEnd(Data, Rows[J]) - Rows[J]));
  for J := 0 to High(Rows) do
  begin
    Result[J] := MathX.NaN;
    if J < Lag then
      Continue;
    if (Rows[J] < 0) or (Rows[J - Lag] < 0) then
      Continue;
    { the assets that both bars have; they are sorted by number }
    SetLength(X, Length(Ranks[J]));
    SetLength(Y, Length(Ranks[J]));
    Count := 0;
    I := 0;
    for A := 0 to High(Ranks[J]) do
    begin
      B := Data.Assets[Rows[J] + A];
      while (I <= High(Ranks[J - Lag])) and
        (Data.Assets[Rows[J - Lag] + I] < B) do
        Inc(I);
      if (I <= High(Ranks[J - Lag])) and
        (Data.Assets[Rows[J - Lag] + I] = B) then
      begin
        X[Count] := Ranks[J][A];
        Y[Count] := Ranks[J - Lag][I];
        Inc(Count);
      end;
    end;
    SetLength(X, Count);
    SetLength(Y, Count);
    Result[J] := Correlation(X, Y);
  end;
end;

end.
