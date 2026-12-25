unit MlBoost;

{ MlBoost - gradient boosting of decision trees as LightGBM does it.

  TGradientBoosting is LGBMRegressor of LightGBM 4.7, the model that wins
  most comparisons in "Modern Time Series Forecasting with Python":

    Model := MlBoost.TGradientBoosting.Create;
    try
      Model.LeafCount := 63;
      Model.Fit(X, Y);
      Forecast := Model.Predict(XTest);
    finally
      Model.Free;
    end;

  Each tree corrects the errors of the trees before it. Features are cut
  into at most MaxBins ranges, and a tree grows by splitting the leaf that
  gains most. Missing values (NaN) need no filling: every split sends them
  to the better side. Categorical names the columns that hold categories as
  whole numbers from 0 on; their splits separate sets of categories.

  The cutting into ranges, the search for splits, the objectives, and the
  random numbers are translated from LightGBM's sources (MIT licence, see
  LICENSE-lightgbm.txt), so the same settings give the same trees.

  Differences from LightGBM:
    - Where two splits are equally good up to rounding, the other one may
      be taken: the sums are added up in another order.
    - The ranges are cut from all rows; LightGBM takes 200000 at random if
      there are more.
    - Base holds the first guess, which LightGBM adds to the first tree.

  Not here: classification and ranking, other kinds of boosting (DART,
  random forest), monotone constraints, linear trees, extra trees, several
  processors, models saved to files.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, MlTree;

type
  TBoostObjective = (
    boSquared,     { regression: forecasts the mean }
    boAbsolute,    { regression_l1: forecasts the median }
    boHuber,       { huber: squared up to HuberLimit, absolute beyond }
    boQuantile);   { quantile: forecasts the quantile QuantileLevel }

  TGradientBoosting = class(TTreeEnsemble)
  private
    FValidX: TMlMatrix;
    FValidY: TDoubleArray;
    FPatience: Integer;
    FHistory: TDoubleArray;
  public
    Objective: TBoostObjective;
    QuantileLevel: Double;
    HuberLimit: Double;
    TreeCount: Integer;            { n_estimators }
    LearningRate: Double;
    LeafCount: Integer;            { num_leaves: at most per tree }
    MaxDepth: Integer;             { 0: no limit }
    MinSamplesLeaf: Integer;       { min_child_samples }
    MinWeightLeaf: Double;         { min_child_weight }
    MinGain: Double;               { min_split_gain }
    L1, L2: Double;                { reg_alpha, reg_lambda }
    FeatureShare: Double;          { colsample_bytree: drawn for each tree }
    RowShare: Double;              { subsample: the rows drawn }
    RowEvery: Integer;             { subsample_freq: draw them anew after so
                                     many trees; 0: take all rows }
    MaxBins: Integer;
    MinSamplesBin: Integer;        { min_data_in_bin }
    Categorical: TIntArray;        { columns with categories }
    MaxOneHot: Integer;            { max_cat_to_onehot }
    CategorySmooth: Double;        { cat_smooth }
    CategoryL2: Double;            { cat_l2 }
    CategoryMax: Integer;          { max_cat_threshold }
    MinSamplesGroup: Integer;      { min_data_per_group }
    { random_state; -1: LightGBM's own seeds }
    Seed: Integer;
    { Importance: the gain of the splits instead of their number }
    ImportanceByGain: Boolean;
    constructor Create(ATreeCount: Integer = 100;
      ALearningRate: Double = 0.1);
    { Stop when the error on these rows has not fallen for Patience trees,
      and keep the trees up to the best. Call it before Fit. }
    procedure StopEarly(const X: TMlMatrix; const Y: TDoubleArray;
      Patience: Integer);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Importance: TDoubleArray; override;
    function Clone: TRegressor; override;
    { After StopEarly: the error on its rows with each number of trees }
    property History: TDoubleArray read FHistory;
  end;

{ The upper limits of the ranges that a feature is cut into. The last is
  infinite. Missing values are left out. }
function BinLimits(const Values: TDoubleArray; MaxBins: Integer = 255;
  MinSamplesBin: Integer = 3): TDoubleArray;

implementation

uses
  Math, MathX, StatsModels;

const
  cTiny = 1e-15;
  cNearZero = 1.0000000180025095e-35;   { 1e-35 in single precision }
  cBlock = 1024;

type
  TBins = record
    Limits: TDoubleArray;      { a number belongs to the first range whose
                                 limit is not below it }
    HasMissing: Boolean;       { the last range holds the missing values }
    IsCategory: Boolean;
    Categories: TIntArray;     { the category of each range; range 0 takes
                                 what is missing or rare }
    Count: Integer;
    Usable: Boolean;
    { LightGBM does not store range 0 if it is the usual one; its rows are
      what the other ranges leave over }
    FirstImplied: Boolean;
  end;

  TSplitInfo = record
    Feature, Limit: Integer;
    Chosen: TIntArray;         { ranges that go left, for a category }
    MissingLeft: Boolean;
    Gain: Double;
    LeftGradient, LeftHessian, LeftOutput: Double;
    RightGradient, RightHessian, RightOutput: Double;
  end;

  { A leaf of the tree that is growing. Its rows lie in TBooster.FRows. }
  TLeafState = record
    First, Count, Depth, Node: Integer;
    Gradient, Hessian, Output: Double;
    Histogram: TDoubleArray;   { gradient and hessian of each range }
    Splittable: array of Boolean;
    Best: TSplitInfo;
  end;

{ ---- Random numbers ---- }

type
  TBoostRandom = record
    State: UInt32;
  end;

function NextShort(var R: TBoostRandom): Integer;
begin
  { the generator of LightGBM, whose numbers must agree }
  R.State := UInt32((UInt64(214013) * R.State + 2531011) and $FFFFFFFF);
  Result := Integer((R.State shr 16) and $7FFF);
end;

function NextFraction(var R: TBoostRandom): Double;
begin
  { 15 bits, so the fraction is below 1 }
  Result := NextShort(R) / 32768.0;
end;

function NextLong(var R: TBoostRandom): Integer;
begin
  R.State := UInt32((UInt64(214013) * R.State + 2531011) and $FFFFFFFF);
  Result := Integer(R.State and $7FFFFFFF);
end;

{ K of the numbers from 0 to N - 1, marked }
procedure DrawSome(var R: TBoostRandom; N, K: Integer;
  out Marked: TIntArray);
var
  I, V, Taken: Integer;
begin
  Marked := nil;
  SetLength(Marked, N);
  if (K > N) or (K <= 0) then
    Exit;
  Taken := 0;
  if K = N then
  begin
    for I := 0 to N - 1 do
      Marked[I] := 1;
    Exit;
  end;
  { many of them: go through all and decide for each }
  if (K > 1) and (K > N / Math.Log2(K)) then
  begin
    for I := 0 to N - 1 do
      { the chance adjusts, so that exactly K are taken in the end }
      if NextFraction(R) < (K - Taken) / (N - I) then
      begin
        Marked[I] := 1;
        Inc(Taken);
      end;
    Exit;
  end;
  { few of them: the method of Floyd, where each draw gives a new number }
  for I := N - K to N - 1 do
  begin
    V := NextLong(R) mod (I + 1);
    if Marked[V] = 0 then
      Marked[V] := 1
    else
      Marked[I] := 1;
  end;
end;

{ ---- Cutting into ranges ---- }

function RoundUp(X: Double): Integer;
begin
  { halves up, unlike Round of Pascal }
  Result := Trunc(X + 0.5);
end;

function JustAbove(X: Double): Double;
begin
  Result := MathX.Nextafter(X, MathX.Inf);
end;

procedure Append(var A: TDoubleArray; Value: Double);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := Value;
end;

procedure AppendLimit(var A: TDoubleArray; Low, High: Double);
var
  Value: Double;
begin
  { a little above the middle, so that a value at the middle belongs below }
  Value := JustAbove((Low + High) / 2.0);
  { only if it differs from the last limit by more than rounding }
  if (Length(A) = 0) or not (Value <= JustAbove(A[System.High(A)])) then
    Append(A, Value);
end;

{ Ranges with about the same number of rows for the values from First on }
function CutEvenly(const Values: TDoubleArray; const Counts: TIntArray;
  First, ValueCount, MaxBins, Total, MinSamples: Integer): TDoubleArray;
var
  Uppers, Lowers: TDoubleArray;
  Frequent: array of Boolean;
  Mean: Double;
  I, InBin, RestBins, RestRows, Used, Before: Integer;
begin
  Result := nil;
  InBin := 0;
  { few values: one range for each of them, if it has enough rows }
  if ValueCount <= MaxBins then
  begin
    for I := First to First + ValueCount - 2 do
    begin
      { collect rows until there are enough }
      InBin := InBin + Counts[I];
      if InBin >= MinSamples then
      begin
        Before := Length(Result);
        AppendLimit(Result, Values[I], Values[I + 1]);
        if Length(Result) > Before then
          InBin := 0;
      end;
    end;
    { the last range is open }
    Append(Result, MathX.Inf);
    Exit;
  end;
  if MinSamples > 0 then
    MaxBins := Math.Max(1, Math.Min(MaxBins, Total div MinSamples));
  { the number of rows that a range should have }
  Mean := Total / MaxBins;
  RestBins := MaxBins;
  RestRows := Total;
  { A value with that many rows gets a range of its own }
  Frequent := nil;
  SetLength(Frequent, ValueCount);
  for I := 0 to ValueCount - 1 do
    if Counts[First + I] >= Mean then
    begin
      Frequent[I] := True;
      Dec(RestBins);
      RestRows := RestRows - Counts[First + I];
    end;
  { the other values share the ranges that are left }
  if RestBins > 0 then
    Mean := RestRows / RestBins
  else
    Mean := MathX.Inf;
  Uppers := nil;
  Lowers := nil;
  SetLength(Uppers, MaxBins + 1);
  SetLength(Lowers, MaxBins + 1);
  Used := 0;
  Lowers[0] := Values[First];
  for I := 0 to ValueCount - 2 do
  begin
    if not Frequent[I] then
      RestRows := RestRows - Counts[First + I];
    InBin := InBin + Counts[First + I];
    { close the range: the value is frequent, there are enough rows, or a
      frequent value comes next and half is enough }
    if Frequent[I] or (InBin >= Mean) or
      (Frequent[I + 1] and (InBin >= Math.Max(1.0, Mean * 0.5))) then
    begin
      Uppers[Used] := Values[First + I];
      Inc(Used);
      { the limit will lie between these two }
      Lowers[Used] := Values[First + I + 1];
      if Used >= MaxBins - 1 then
        Break;
      InBin := 0;
      if not Frequent[I] then
      begin
        { adjust to what is really left }
        Dec(RestBins);
        if RestBins > 0 then
          Mean := RestRows / RestBins
        else
          Mean := MathX.Inf;
      end;
    end;
  end;
  { the limits lie halfway between the ranges }
  for I := 0 to Used - 1 do
    AppendLimit(Result, Uppers[I], Lowers[I + 1]);
  Append(Result, MathX.Inf);
end;

{ The different values in ascending order with their numbers. Zero gets its
  place between negative and positive values even if it does not occur. }
procedure CountValues(const Column: TDoubleArray; out Values: TDoubleArray;
  out Counts: TIntArray; out Missing: Integer);
var
  Order: TIntArray;
  Sorted: TDoubleArray;
  I, N, Zeros, Used: Integer;

  procedure Add(Value: Double; Count: Integer);
  begin
    if Used = Length(Values) then
    begin
      SetLength(Values, 2 * Used + 8);
      SetLength(Counts, Length(Values));
    end;
    Values[Used] := Value;
    Counts[Used] := Count;
    Inc(Used);
  end;

begin
  Values := nil;
  Counts := nil;
  Used := 0;
  Missing := 0;
  Zeros := 0;
  N := 0;
  Sorted := nil;
  SetLength(Sorted, Length(Column));
  { count the missing and the zeros apart, and sort the rest }
  for I := 0 to High(Column) do
    if Math.IsNan(Column[I]) then
      Inc(Missing)
    else if Abs(Column[I]) <= cNearZero then
      Inc(Zeros)
    else
    begin
      Sorted[N] := Column[I];
      Inc(N);
    end;
  SetLength(Sorted, N);
  Order := StatsModels.StatsArgSort(Sorted);
  Sorted := MachineLearning.TakeValues(Sorted, Order);
  { zero comes before positive values }
  if (N = 0) or ((Sorted[0] > 0.0) and (Zeros > 0)) then
    Add(0.0, Zeros);
  if N > 0 then
    Add(Sorted[0], 1);
  for I := 1 to N - 1 do
    { a value that differs from the one before by more than rounding }
    if not (Sorted[I] <= JustAbove(Sorted[I - 1])) then
    begin
      { here the sign changes, so zero has its place in between }
      if (Sorted[I - 1] < 0.0) and (Sorted[I] > 0.0) then
        Add(0.0, Zeros);
      Add(Sorted[I], 1);
    end
    else
    begin
      { the same value for LightGBM; the larger one stays }
      Values[Used - 1] := Sorted[I];
      Inc(Counts[Used - 1]);
    end;
  { zero comes after negative values }
  if (N > 0) and (Sorted[N - 1] < 0.0) and (Zeros > 0) then
    Add(0.0, Zeros);
  SetLength(Values, Used);
  SetLength(Counts, Used);
end;

{ Negative values, zero, and positive values get ranges of their own }
function CutAroundZero(const Values: TDoubleArray; const Counts: TIntArray;
  MaxBins, Total, MinSamples: Integer): TDoubleArray;
var
  Right: TDoubleArray;
  LeftRows, ZeroRows, RightRows, LeftEnd, RightStart, I, Room: Integer;
begin
  { how many rows lie below, at and above zero }
  Result := nil;
  LeftRows := 0;
  ZeroRows := 0;
  RightRows := 0;
  { the end of the negative values and the start of the positive ones }
  LeftEnd := Length(Values);
  RightStart := -1;
  for I := High(Values) downto 0 do
    if Values[I] <= -cNearZero then
      LeftRows := LeftRows + Counts[I]
    else
    begin
      LeftEnd := I;
      if Values[I] > cNearZero then
      begin
        RightRows := RightRows + Counts[I];
        RightStart := I;
      end
      else
        ZeroRows := ZeroRows + Counts[I];
    end;
  { the negative values get their part of the ranges }
  if (LeftEnd > 0) and (MaxBins > 1) then
  begin
    Room := Math.Max(1,
      Trunc(LeftRows / (Total - ZeroRows) * (MaxBins - 1)));
    Result := CutEvenly(Values, Counts, 0, LeftEnd, Room, LeftRows,
      MinSamples);
    { their last range ends just below zero }
    Result[High(Result)] := -cNearZero;
  end;
  Room := MaxBins - 1 - Length(Result);
  if (RightStart >= 0) and (Room > 0) then
  begin
    Right := CutEvenly(Values, Counts, RightStart,
      Length(Values) - RightStart, Room, RightRows, MinSamples);
    { the range of zero itself }
    Append(Result, cNearZero);
    for I := 0 to High(Right) do
      Append(Result, Right[I]);
  end
  else
    Append(Result, MathX.Inf);
end;

function BinLimits(const Values: TDoubleArray; MaxBins: Integer;
  MinSamplesBin: Integer): TDoubleArray;  { entry point }
var
  Distinct: TDoubleArray;
  Counts: TIntArray;
  Missing: Integer;
begin
  if MaxBins < 2 then
    raise EMlError.Create('MaxBins must be at least 2');
  CountValues(Values, Distinct, Counts, Missing);
  { missing values take one range for themselves }
  Result := CutAroundZero(Distinct, Counts, MaxBins - Ord(Missing > 0),
    Length(Values) - Missing, MinSamplesBin);
end;

function BinOf(const Bins: TBins; Value: Double): Integer; forward;

{ Is range 0 the one that most rows are in, or that a zero is in when no
  range has most of the rows? }
function IsFirstImplied(const Bins: TBins; const InBin: TIntArray;
  Total: Integer): Boolean;
var
  I, Most: Integer;
begin
  Most := 0;
  for I := 1 to High(InBin) do
    if InBin[I] > InBin[Most] then
      Most := I;
  { no range has most of the rows }
  if InBin[Most] / Total < 0.7 then
    Most := BinOf(Bins, 0.0);
  Result := Most = 0;
end;

function MakeBins(const Column: TDoubleArray; IsCategory: Boolean;
  MaxBins, MinSamplesBin, MinSamplesLeaf: Integer): TBins;
var
  Values: TDoubleArray;
  Counts, InBin, Whole, WholeCounts: TIntArray;
  Missing, Total, I, J, N, V, C, Wanted, Used, Left: Integer;
begin
  Result.Limits := nil;
  Result.Categories := nil;
  Result.IsCategory := IsCategory;
  Result.Usable := False;
  Result.FirstImplied := False;
  Total := Length(Column);
  CountValues(Column, Values, Counts, Missing);
  InBin := nil;
  if not IsCategory then
  begin
    { numbers: cut into ranges and count the rows in each }
    Result.HasMissing := Missing > 0;
    Result.Limits := CutAroundZero(Values, Counts,
      MaxBins - Ord(Missing > 0), Total - Missing, MinSamplesBin);
    Result.Count := Length(Result.Limits) + Ord(Missing > 0);
    SetLength(InBin, Result.Count);
    J := 0;
    for I := 0 to High(Values) do
    begin
      { both lists ascend, so one way through is enough }
      while (J < High(Result.Limits)) and (Values[I] > Result.Limits[J]) do
        Inc(J);
      InBin[J] := InBin[J] + Counts[I];
    end;
    if Missing > 0 then
      InBin[Result.Count - 1] := Missing;
  end
  else
  { categories: whole numbers from 0 on }
  begin
    Whole := nil;
    WholeCounts := nil;
    SetLength(Whole, Length(Values));
    SetLength(WholeCounts, Length(Values));
    N := 0;
    for I := 0 to High(Values) do
    begin
      if Values[I] >= 2147483647.0 then
        raise EMlError.Create('a category must be a number below 2147483647');
      { negative ones count as missing }
      if Values[I] <= -1.0 then
      begin
        Missing := Missing + Counts[I];
        Continue;
      end;
      V := Trunc(Values[I]);
      { 1.2 and 1.7 are the same category }
      if (N = 0) or (Whole[N - 1] <> V) then
      begin
        Whole[N] := V;
        WholeCounts[N] := Counts[I];
        Inc(N);
      end
      else
        WholeCounts[N - 1] := WholeCounts[N - 1] + Counts[I];
    end;
    { the most frequent first }
    for I := 1 to N - 1 do
    begin
      V := Whole[I];
      C := WholeCounts[I];
      J := I - 1;
      while (J >= 0) and (WholeCounts[J] < C) do
      begin
        Whole[J + 1] := Whole[J];
        WholeCounts[J + 1] := WholeCounts[J];
        Dec(J);
      end;
      Whole[J + 1] := V;
      WholeCounts[J + 1] := C;
    end;
    { the last hundredth of the rows is left to the rare categories }
    Wanted := RoundUp(Single(Single(Total - Missing) * Single(0.99)));
    MaxBins := Math.Min(MaxBins, N + Ord(Missing > 0));
    SetLength(Result.Categories, N + 1);
    { range 0 has no category of its own }
    Result.Categories[0] := -1;
    SetLength(InBin, N + 1);
    Result.Count := 1;
    Used := 0;
    I := 0;
    { take categories until 99 percent of the rows are covered }
    while (I < N) and ((Used < Wanted) or (Result.Count < MaxBins)) do
    begin
      { the first two are always taken, later ones only if they are frequent
        enough }
      if (WholeCounts[I] < MinSamplesBin) and (I > 1) then
        Break;
      Result.Categories[Result.Count] := Whole[I];
      InBin[Result.Count] := WholeCounts[I];
      Used := Used + WholeCounts[I];
      Inc(Result.Count);
      Inc(I);
    end;
    SetLength(Result.Categories, Result.Count);
    SetLength(InBin, Result.Count);
    { all other rows: missing or rare }
    InBin[0] := Total - Used;
    Result.HasMissing := (I < N) or (Missing > 0);
  end;
  { one range cannot be split }
  if Result.Count <= 1 then
    Exit;
  { A feature that no split can use is left out }
  if IsCategory and (Result.Count > 2) then
  begin
    Result.Usable := True;
    Exit;
  end;
  Result.FirstImplied := IsFirstImplied(Result, InBin, Total);
  { is there a split with enough rows on both sides? }
  Left := 0;
  for I := 0 to Result.Count - 2 do
  begin
    Left := Left + InBin[I];
    if (Left >= MinSamplesLeaf) and (Total - Left >= MinSamplesLeaf) then
      Result.Usable := True;
  end;
end;

function BinOf(const Bins: TBins; Value: Double): Integer;
var
  Low, High, Middle, Category: Integer;
begin
  if Bins.IsCategory then
  begin
    { missing and unknown categories go to range 0 }
    if Math.IsNan(Value) or (Value <= -1.0) then
      Exit(0);
    Category := Trunc(Value);
    for Result := 1 to Bins.Count - 1 do
      if Bins.Categories[Result] = Category then
        Exit;
    Exit(0);
  end;
  { a missing value has the last range, if there were any in the training }
  if Math.IsNan(Value) then
  begin
    if Bins.HasMissing then
      Exit(Bins.Count - 1);
    Value := 0.0;
  end;
  { search the first limit that is not below the value }
  Low := 0;
  High := System.High(Bins.Limits);
  while Low < High do
  begin
    Middle := (Low + High) div 2;
    if Value <= Bins.Limits[Middle] then
      High := Middle
    else
      Low := Middle + 1;
  end;
  Result := Low;
end;

{ ---- Percentiles for the leaves ---- }

{ Alpha counts from below. Single: round as LightGBM does with targets. }
function PlainPercentile(const Values: TDoubleArray; Alpha: Double;
  Rounded: Boolean): Double;
var
  Order: TIntArray;
  Place, Upper, Lower, Part: Double;
  N, I: Integer;
begin
  N := Length(Values);
  if N = 1 then
    Exit(Values[0]);
  Order := StatsModels.StatsArgSort(Values);
  { from the largest value downwards }
  { LightGBM counts from the top, which matters for the rounding }
  Place := (N - 1) * (1.0 - Alpha);
  I := Trunc(Place) + 1;
  { the lowest value }
  if I >= N then
    Exit(Values[Order[0]]);
  Part := Place - (I - 1);
  Upper := Values[Order[N - I]];
  Lower := Values[Order[N - 1 - I]];
  { the target is stored in single precision there }
  if Rounded then
    Result := Single(Upper - Single(Upper - Lower) * Part)
  else
    Result := Upper - (Upper - Lower) * Part;
end;

function WeightedPercentile(const Values, Weights: TDoubleArray;
  Alpha: Double): Double;
var
  Order: TIntArray;
  Sums: TDoubleArray;
  Limit, Below, Above: Double;
  I, N: Integer;
begin
  N := Length(Values);
  if N = 1 then
    Exit(Values[0]);
  Order := StatsModels.StatsArgSort(Values);
  Sums := nil;
  SetLength(Sums, N);
  { the running sums of the weights }
  Sums[0] := Weights[Order[0]];
  for I := 1 to N - 1 do
    Sums[I] := Sums[I - 1] + Weights[Order[I]];
  { the place where the sum passes the wanted share }
  Limit := Sums[N - 1] * Alpha;
  I := 0;
  while (I < N - 1) and (Sums[I] <= Limit) do
    Inc(I);
  if (I = 0) or (I = N - 1) then
    Exit(Values[Order[I]]);
  Below := Values[Order[I - 1]];
  Above := Values[Order[I]];
  Result := Below;
  { between two values only if there is enough weight, as in LightGBM }
  if Sums[I] - Sums[I - 1] >= 1.0 then
    Result := (Limit - Sums[I - 1]) / (Sums[I] - Sums[I - 1]) *
      (Above - Below) + Below;
end;

{ ---- One tree ---- }

type
  TBooster = class
  private
    O: TGradientBoosting;
    FBins: array of TBins;
    FBinOf: array of array of Word;
    FStart: TIntArray;         { where the ranges of a feature begin }
    FUsable, FTaken: TIntArray;
    FY, FW, FScore: TDoubleArray;
    FGradient, FHessian: TDoubleArray;
    FRows, FHeld: TIntArray;
    FRowCount, FHistogramSize: Integer;
    FLeaves: array of TLeafState;
    FLeafCount: Integer;
    FTree: TRegressionTree;
    FNodeCount: Integer;
    FFeatureRandom: TBoostRandom;
    FRowRandoms: array of TBoostRandom;
    FRedraw: Boolean;
    procedure CutFeatures(const X: TMlMatrix);
    procedure DrawRows(Iteration: Integer);
    procedure DrawFeatures;
    procedure SetGradients;
    procedure FillHistogram(var Leaf: TLeafState; const Used: TIntArray);
    function LeafGain(Gradient, Hessian, L2: Double): Double;
    function LeafOutput(Gradient, Hessian, L2: Double): Double;
    procedure SearchNumbers(var Leaf: TLeafState; F: Integer;
      FromRight, MissingApart: Boolean; Shift, Hessian: Double;
      var Best: TSplitInfo);
    procedure SearchCategories(var Leaf: TLeafState; F: Integer;
      Shift, Hessian: Double; var Best: TSplitInfo);
    procedure SearchLeaf(Index: Integer; const Used: TIntArray);
    procedure SearchChildren(Left, Right: Integer;
      const Parent: array of Boolean);
    procedure SplitLeaf(Index: Integer);
    procedure RenewOutputs;
  public
    constructor Create(AOwner: TGradientBoosting; const X: TMlMatrix;
      const Y, W: TDoubleArray);
    function FirstGuess: Double;
    { nil if nothing is worth a split }
    function GrowTree(Iteration: Integer): TRegressionTree;
    { No random choice can change the outcome of another try }
    function IsSettled: Boolean;
    procedure AddToScores(const Tree: TRegressionTree;
      const X: TMlMatrix);
  end;

constructor TBooster.Create(AOwner: TGradientBoosting; const X: TMlMatrix;
  const Y, W: TDoubleArray);
var
  R: TBoostRandom;
  RowSeed, FeatureSeed, I: Integer;
begin
  inherited Create;
  O := AOwner;
  SetLength(FY, Length(Y));
  for I := 0 to High(Y) do
    { LightGBM stores targets and weights in single precision }
    FY[I] := Single(Y[I]);
  if W <> nil then
  begin
    SetLength(FW, Length(W));
    for I := 0 to High(W) do
      FW[I] := Single(W[I]);
  end;
  SetLength(FScore, Length(Y));
  SetLength(FGradient, Length(Y));
  SetLength(FHessian, Length(Y));
  SetLength(FRows, Length(Y));
  SetLength(FHeld, Length(Y));
  { its default seeds; another Seed gives new ones by the same rule }
  RowSeed := 3;
  FeatureSeed := 2;
  if O.Seed >= 0 then
  begin
    R.State := UInt32(O.Seed);
    NextShort(R);
    RowSeed := NextShort(R) mod 32767;
    NextShort(R);
    FeatureSeed := NextShort(R) mod 32767;
  end;
  FFeatureRandom.State := UInt32(FeatureSeed);
  { each block of rows has its own generator, for the threads of LightGBM }
  SetLength(FRowRandoms, (Length(Y) + cBlock - 1) div cBlock);
  for I := 0 to High(FRowRandoms) do
    FRowRandoms[I].State := UInt32(RowSeed + I);
  FRedraw := True;
  CutFeatures(X);
  { LightGBM draws once before the first tree }
  DrawFeatures;
end;

procedure TBooster.CutFeatures(const X: TMlMatrix);
var
  IsCategory: array of Boolean;
  I, J, N: Integer;
begin
  IsCategory := nil;
  SetLength(IsCategory, Length(X));
  for I := 0 to High(O.Categorical) do
  begin
    J := O.Categorical[I];
    if (J < 0) or (J > High(X)) then
      raise EMlError.CreateFmt('there is no column %d for categories', [J]);
    IsCategory[J] := True;
  end;
  SetLength(FBins, Length(X));
  SetLength(FBinOf, Length(X));
  SetLength(FStart, Length(X));
  SetLength(FUsable, Length(X));
  FHistogramSize := 0;
  N := 0;
  for J := 0 to High(X) do
  { the ranges are found once, before the first tree }
  begin
    FBins[J] := MakeBins(X[J], IsCategory[J], O.MaxBins, O.MinSamplesBin,
      O.MinSamplesLeaf);
    { no tree can use this feature, so it takes no room }
    if not FBins[J].Usable then
      Continue;
    FUsable[N] := J;
    Inc(N);
    FStart[J] := FHistogramSize;
    { two numbers for each range: the sums of slope and curvature }
    FHistogramSize := FHistogramSize + 2 * FBins[J].Count;
    SetLength(FBinOf[J], Length(X[J]));
    for I := 0 to High(X[J]) do
      { from now on only the numbers of the ranges are needed }
      FBinOf[J][I] := BinOf(FBins[J], X[J][I]);
  end;
  SetLength(FUsable, N);
end;

function TBooster.IsSettled: Boolean;
begin
  { the next try would use the same rows and features }
  Result := (Length(FUsable) = 0) or ((O.FeatureShare >= 1.0) and
    not ((O.RowShare < 1.0) and (O.RowEvery > 0)));
end;

procedure TBooster.DrawRows(Iteration: Integer);
var
  I: Integer;
begin
  { all rows, in their order }
  if (O.RowShare >= 1.0) or (O.RowEvery <= 0) then
  begin
    for I := 0 to High(FRows) do
      FRows[I] := I;
    FRowCount := Length(FRows);
    Exit;
  end;
  { The rows are taken in another order while a tree grows, so FHeld keeps
    those that were drawn }
  if FRedraw or (Iteration mod O.RowEvery = 0) then
  begin
    FRowCount := 0;
    for I := 0 to High(FHeld) do
      { each row is taken by its own chance, so their number varies }
      if NextFraction(FRowRandoms[I div cBlock]) < O.RowShare then
      begin
        FHeld[FRowCount] := I;
        Inc(FRowCount);
      end;
    FRedraw := False;
  end;
end;

procedure TBooster.DrawFeatures;
var
  Marked: TIntArray;
  I, N: Integer;
begin
  { all of them, if there is no share }
  FTaken := FUsable;
  if (O.FeatureShare >= 1.0) or (Length(FUsable) = 0) then
    Exit;
  { other features for each tree }
  DrawSome(FFeatureRandom, Length(FUsable),
    Math.Max(1, RoundUp(Length(FUsable) * O.FeatureShare)), Marked);
  FTaken := nil;
  SetLength(FTaken, Length(FUsable));
  N := 0;
  for I := 0 to High(FUsable) do
    if Marked[I] <> 0 then
    begin
      FTaken[N] := FUsable[I];
      Inc(N);
    end;
  SetLength(FTaken, N);
end;

{ The first guess for all rows }
function TBooster.FirstGuess: Double;
var
  Total: Double;
  I: Integer;
begin
  if O.Objective in [boSquared, boHuber] then
  begin
    { the squared error is smallest at the mean }
    Result := 0.0;
    Total := 0.0;
    for I := 0 to High(FY) do
      if FW = nil then
      begin
        Result := Result + FY[I];
        Total := Total + 1.0;
      end
      else
      begin
        Result := Result + FY[I] * FW[I];
        Total := Total + FW[I];
      end;
    if not (Total > 0.0) then
      raise EMlError.Create('all weights are 0');
    Result := Result / Total;
  end
  else
  begin
    { the others start from their quantile, the median for absolute errors }
    Total := 0.5;
    if O.Objective = boQuantile then
      Total := Single(O.QuantileLevel);
    if FW = nil then
      Result := PlainPercentile(FY, Total, True)
    else
      Result := Single(WeightedPercentile(FY, FW, Total));
  end;
  if Abs(Result) <= cTiny then
    Result := 0.0;
  { all rows start from the same forecast }
  for I := 0 to High(FScore) do
    FScore[I] := Result;
end;

{ The slope of the loss, and its curvature, in single precision }
procedure TBooster.SetGradients;
var
  Difference, Weight, Slope: Double;
  Level: Single;
  I: Integer;
begin
  Level := O.QuantileLevel;
  Weight := 1.0;
  for I := 0 to High(FY) do
  begin
    if FW <> nil then
      Weight := FW[I];
    { how far the forecast lies above the target }
    Difference := FScore[I] - FY[I];
    { the rounding in each case follows LightGBM }
    case O.Objective of
      boSquared:
        if FW = nil then
          Slope := Difference
        else
          Slope := Single(Single(Difference) * Weight);
      { only the direction counts }
      boAbsolute:
        Slope := Math.Sign(Difference) * Weight;
      boHuber:
        { like the squared error near 0, like the absolute one further away }
        if Abs(Difference) <= O.HuberLimit then
          Slope := Difference * Weight
        else
          Slope := Math.Sign(Difference) * Weight * O.HuberLimit;
    else
      if Single(Difference) >= 0.0 then
        { for a quantile, errors above and below have different prices }
        Slope := Single(1.0 - Level) * Weight
      else
        Slope := -Level * Weight;
    end;
    FGradient[I] := Single(Slope);
    { the curvature is the weight, also where the loss has none }
    FHessian[I] := Weight;
  end;
end;

procedure TBooster.FillHistogram(var Leaf: TLeafState;
  const Used: TIntArray);
var
  Gradient, Hessian, Target: PDouble;
  Bin: PWord;
  Row: PInteger;
  I, U, F, Slot: Integer;
begin
  if Leaf.Histogram = nil then
    SetLength(Leaf.Histogram, FHistogramSize);
  { pointers, since most of the time is spent in the loop below }
  Gradient := @FGradient[0];
  Hessian := @FHessian[0];
  for U := 0 to High(Used) do
  begin
    F := Used[U];
    Target := @Leaf.Histogram[FStart[F]];
    { the features of this leaf only, the others keep old numbers }
    for I := 0 to 2 * FBins[F].Count - 1 do
      Target[I] := 0.0;
    Bin := @FBinOf[F][0];
    Row := @FRows[Leaf.First];
    for I := 0 to Leaf.Count - 1 do
    begin
      { each range has its slope first, then its curvature }
      Slot := 2 * Integer(Bin[Row[I]]);
      Target[Slot] := Target[Slot] + Gradient[Row[I]];
      Target[Slot + 1] := Target[Slot + 1] + Hessian[Row[I]];
    end;
  end;
end;

{ What is left of a gradient after the penalty on absolute values }
function Shrunk(Gradient, L1: Double): Double;
begin
  Result := Math.Max(0.0, Abs(Gradient) - L1);
  if Gradient < 0.0 then
    Result := -Result;
end;

function TBooster.LeafGain(Gradient, Hessian, L2: Double): Double;
begin
  if O.L1 > 0.0 then
    Gradient := Shrunk(Gradient, O.L1);
  { the larger, the more the loss falls when this leaf gets its best value }
  Result := Gradient * Gradient / (Hessian + L2);
end;

function TBooster.LeafOutput(Gradient, Hessian, L2: Double): Double;
begin
  if O.L1 > 0.0 then
    Gradient := Shrunk(Gradient, O.L1);
  { a step against the slope, shorter for a high curvature or penalty }
  Result := -Gradient / (Hessian + L2);
end;

procedure FinishSplit(var Best: TSplitInfo; Booster: TBooster;
  Gradient, Hessian, LeftGradient, LeftHessian, L2, Gain: Double);
begin
  Best.Gain := Gain;
  Best.LeftOutput := Booster.LeafOutput(LeftGradient, LeftHessian, L2);
  { cTiny was added to avoid a division by 0 and is taken out again }
  Best.LeftGradient := LeftGradient;
  Best.LeftHessian := LeftHessian - cTiny;
  Best.RightGradient := Gradient - LeftGradient;
  Best.RightHessian := Hessian - LeftHessian;
  Best.RightOutput := Booster.LeafOutput(Best.RightGradient,
    Best.RightHessian, L2);
  Best.RightHessian := Best.RightHessian - cTiny;
end;

{ Tries every limit of a feature. FromRight: the right side is added up, so
  missing values stay left; otherwise they stay right. }
procedure TBooster.SearchNumbers(var Leaf: TLeafState; F: Integer;
  FromRight, MissingApart: Boolean; Shift, Hessian: Double;
  var Best: TSplitInfo);
var
  H: PDouble;
  PerRow, SideGradient, SideHessian, OtherGradient, OtherHessian, Gain,
    Highest, BestGradient, BestHessian: Double;
  T, Last, Step, Rows, BestLimit: Integer;
begin
  H := @Leaf.Histogram[FStart[F]];
  { LightGBM does not count rows in a range but estimates them by the
    curvature }
  PerRow := Leaf.Count / Hessian;
  SideGradient := 0.0;
  SideHessian := cTiny;
  Rows := 0;
  Highest := -MathX.Inf;
  BestLimit := -1;
  BestGradient := 0.0;
  BestHessian := 0.0;
  if FromRight then
  begin
    { start behind the missing values, which lie in the last range }
    T := FBins[F].Count - 1 - Ord(MissingApart);
    Last := 1;
    Step := -1;
  end
  else
  begin
    T := 0;
    Last := FBins[F].Count - 2;
    Step := 1;
    if FBins[F].FirstImplied then
    begin
      { The number of rows in range 0 is what the others leave over }
      Rows := Leaf.Count - RoundUp(H[1] * PerRow);
      for BestLimit := 1 to FBins[F].Count - 1 do
        Rows := Rows - RoundUp(H[2 * BestLimit + 1] * PerRow);
      BestLimit := -1;
    end;
  end;
  { the last range of either side is left out, or the other side would be
    empty }
  while (Last - T) * Step >= 0 do
  begin
    SideGradient := SideGradient + H[2 * T];
    SideHessian := SideHessian + H[2 * T + 1];
    Rows := Rows + RoundUp(H[2 * T + 1] * PerRow);
    T := T + Step;
    { too few rows on this side yet }
    if (Rows < O.MinSamplesLeaf) or (SideHessian < O.MinWeightLeaf) then
      Continue;
    OtherHessian := Hessian - SideHessian;
    { too few on the other side, and it only gets worse from here }
    if (Leaf.Count - Rows < O.MinSamplesLeaf) or
      (OtherHessian < O.MinWeightLeaf) then
      Break;
    OtherGradient := Leaf.Gradient - SideGradient;
    { the same sum, but in the order of LightGBM for equal rounding }
    if FromRight then
      Gain := LeafGain(OtherGradient, OtherHessian, O.L2) +
        LeafGain(SideGradient, SideHessian, O.L2)
    else
      Gain := LeafGain(SideGradient, SideHessian, O.L2) +
        LeafGain(OtherGradient, OtherHessian, O.L2);
    { no better than not splitting at all }
    if Gain <= Shift then
      Continue;
    { the children need to look at this feature, too }
    Leaf.Splittable[F] := True;
    if Gain > Highest then
    begin
      Highest := Gain;
      if FromRight then
      begin
        BestLimit := T;                    { T is one further by now }
        BestGradient := OtherGradient;
        BestHessian := OtherHessian;
      end
      else
      begin
        BestLimit := T - 1;
        BestGradient := SideGradient;
        BestHessian := SideHessian;
      end;
    end;
  end;
  { keep the better one of both directions }
  if (BestLimit >= 0) and (Highest > Best.Gain + Shift) then
  begin
    Best.Limit := BestLimit;
    Best.MissingLeft := FromRight and
      (MissingApart or not FBins[F].HasMissing);
    FinishSplit(Best, Self, Leaf.Gradient, Hessian, BestGradient,
      BestHessian, O.L2, Highest - Shift);
  end;
end;

procedure TBooster.SearchCategories(var Leaf: TLeafState; F: Integer;
  Shift, Hessian: Double; var Best: TSplitInfo);
var
  H: PDouble;
  Order: TIntArray;
  Keys: TDoubleArray;
  PerRow, L2, SideGradient, SideHessian, OtherHessian, Gain, Highest,
    BestGradient, BestHessian: Double;
  T, I, N, Most, Direction, Rows, Group, BestEnd, BestDirection,
    BestBin, Bin: Integer;
begin
  H := @Leaf.Histogram[FStart[F]];
  PerRow := Leaf.Count / Hessian;
  L2 := O.L2;
  Highest := -MathX.Inf;
  BestGradient := 0.0;
  BestHessian := 0.0;
  BestBin := -1;
  BestEnd := -1;
  BestDirection := 1;
  Order := nil;
  N := 0;
  if FBins[F].Count <= O.MaxOneHot then
  { few categories: a simple question }
  begin
    { one category against the others }
    for T := 1 to FBins[F].Count - 1 do
    begin
      Rows := RoundUp(H[2 * T + 1] * PerRow);
      if (Rows < O.MinSamplesLeaf) or (H[2 * T + 1] < O.MinWeightLeaf) or
        (Leaf.Count - Rows < O.MinSamplesLeaf) then
        Continue;
      OtherHessian := Hessian - H[2 * T + 1] - cTiny;
      if OtherHessian < O.MinWeightLeaf then
        Continue;
      Gain := LeafGain(Leaf.Gradient - H[2 * T], OtherHessian, L2) +
        LeafGain(H[2 * T], H[2 * T + 1] + cTiny, L2);
      if (Gain > Shift) and (Gain > Highest) then
      begin
        Highest := Gain;
        BestBin := T;
        BestGradient := H[2 * T];
        BestHessian := H[2 * T + 1] + cTiny;
      end;
    end;
    if BestBin < 0 then
      Exit;
  end
  else
  begin
    { too rare in this leaf, so they are left out }
    { the categories in the order of their mean, some from either end }
    SetLength(Order, FBins[F].Count);
    for T := 1 to FBins[F].Count - 1 do
      if RoundUp(H[2 * T + 1] * PerRow) >= O.CategorySmooth then
      begin
        Order[N] := T;
        Inc(N);
      end;
    SetLength(Order, N);
    Keys := nil;
    SetLength(Keys, N);
    for I := 0 to N - 1 do
      { the slope per curvature, smoothed for rare categories }
      Keys[I] := H[2 * Order[I]] /
        (H[2 * Order[I] + 1] + O.CategorySmooth);
    { insertion sort, which keeps the order of equal ones }
    for I := 1 to N - 1 do
    begin
      Gain := Keys[I];
      Bin := Order[I];
      T := I - 1;
      while (T >= 0) and (Keys[T] > Gain) do
      begin
        Keys[T + 1] := Keys[T];
        Order[T + 1] := Order[T];
        Dec(T);
      end;
      Keys[T + 1] := Gain;
      Order[T + 1] := Bin;
    end;
    { a stronger penalty, as so many choices overfit easily }
    L2 := L2 + O.CategoryL2;
    { the smaller half at most; the others go right }
    Most := Math.Min(O.CategoryMax, (N + 1) div 2);
    for I := 0 to 1 do
    begin
      { 1: from the lowest mean on, -1: from the highest one }
      Direction := 1 - 2 * I;
      SideGradient := 0.0;
      SideHessian := cTiny;
      Rows := 0;
      Group := 0;
      for T := 0 to Math.Min(N, Most) - 1 do
      begin
        Bin := Order[T];
        if Direction < 0 then
          Bin := Order[N - 1 - T];
        SideGradient := SideGradient + H[2 * Bin];
        SideHessian := SideHessian + H[2 * Bin + 1];
        Rows := Rows + RoundUp(H[2 * Bin + 1] * PerRow);
        Group := Group + RoundUp(H[2 * Bin + 1] * PerRow);
        if (Rows < O.MinSamplesLeaf) or (SideHessian < O.MinWeightLeaf) then
          Continue;
        OtherHessian := Hessian - SideHessian;
        if (Leaf.Count - Rows < O.MinSamplesLeaf) or
          (Leaf.Count - Rows < O.MinSamplesGroup) or
          (OtherHessian < O.MinWeightLeaf) then
          Break;
        { try a limit only after enough new rows }
        if Group < O.MinSamplesGroup then
          Continue;
        Group := 0;
        Gain := LeafGain(SideGradient, SideHessian, L2) +
          LeafGain(Leaf.Gradient - SideGradient, OtherHessian, L2);
        if (Gain > Shift) and (Gain > Highest) then
        begin
          Highest := Gain;
          BestEnd := T;
          BestDirection := Direction;
          BestGradient := SideGradient;
          BestHessian := SideHessian;
        end;
      end;
    end;
    if BestEnd < 0 then
      Exit;
  end;
  Leaf.Splittable[F] := True;
  Best.MissingLeft := False;
  Best.Chosen := nil;
  { the ranges that go left }
  if BestBin >= 0 then
  begin
    SetLength(Best.Chosen, 1);
    Best.Chosen[0] := BestBin;
  end
  else
  begin
    SetLength(Best.Chosen, BestEnd + 1);
    { the same end of the list that was found above }
    for I := 0 to BestEnd do
      if BestDirection > 0 then
        Best.Chosen[I] := Order[I]
      else
        Best.Chosen[I] := Order[N - 1 - I];
  end;
  FinishSplit(Best, Self, Leaf.Gradient, Hessian, BestGradient, BestHessian,
    L2, Highest - Shift);
end;

function NothingFound: TSplitInfo;
begin
  { any real feature wins against this number }
  Result.Feature := MaxInt;
  Result.Limit := 0;
  Result.Chosen := nil;
  Result.MissingLeft := False;
  Result.Gain := -MathX.Inf;
  Result.LeftGradient := 0.0;
  Result.LeftHessian := 0.0;
  Result.LeftOutput := 0.0;
  Result.RightGradient := 0.0;
  Result.RightHessian := 0.0;
  Result.RightOutput := 0.0;
end;

{ The best split of a leaf over the features in Used }
procedure TBooster.SearchLeaf(Index: Integer; const Used: TIntArray);
var
  Trial: TSplitInfo;
  Hessian, Shift: Double;
  U, F: Integer;
begin
  FLeaves[Index].Best := NothingFound;
  Hessian := FLeaves[Index].Hessian + 2.0 * cTiny;
  { what the leaf gains as it is, and the least improvement }
  Shift := LeafGain(FLeaves[Index].Gradient, Hessian, O.L2) + O.MinGain;
  for U := 0 to High(Used) do
  begin
    F := Used[U];
    Trial := NothingFound;
    Trial.Feature := F;
    if FBins[F].IsCategory then
      SearchCategories(FLeaves[Index], F, Shift, Hessian, Trial)
    { missing values: try them on either side }
    else if FBins[F].HasMissing and (FBins[F].Count > 2) then
    begin
      SearchNumbers(FLeaves[Index], F, True, True, Shift, Hessian, Trial);
      SearchNumbers(FLeaves[Index], F, False, True, Shift, Hessian, Trial);
    end
    else
      SearchNumbers(FLeaves[Index], F, True, False, Shift, Hessian, Trial);
    { the first one of equal features stays }
    if Trial.Gain > FLeaves[Index].Best.Gain then
      FLeaves[Index].Best := Trial;
  end;
end;

{ Prepares both sides of a new split. Right < 0: Left is the root. }
procedure TBooster.SearchChildren(Left, Right: Integer;
  const Parent: array of Boolean);
var
  Used: TIntArray;
  Small, Large, I, N, F, U: Integer;
  Whole: TDoubleArray;
begin
  FLeaves[Left].Best := NothingFound;
  if Right >= 0 then
    FLeaves[Right].Best := NothingFound;
  { the tree is deep enough }
  if (O.MaxDepth > 0) and (FLeaves[Left].Depth >= O.MaxDepth) then
    Exit;
  { no room for a split on either side }
  if (FLeaves[Left].Count < 2 * O.MinSamplesLeaf) and
    ((Right < 0) or (FLeaves[Right].Count < 2 * O.MinSamplesLeaf)) then
    Exit;
  { What no split could use above cannot be used below }
  Used := nil;
  SetLength(Used, Length(FTaken));
  N := 0;
  for U := 0 to High(FTaken) do
    if (Right < 0) or Parent[FTaken[U]] then
    begin
      Used[N] := FTaken[U];
      Inc(N);
    end;
  SetLength(Used, N);
  SetLength(FLeaves[Left].Splittable, Length(FBins));
  for F := 0 to High(FBins) do
    FLeaves[Left].Splittable[F] := False;
  { the root has no other side }
  if Right < 0 then
  begin
    FillHistogram(FLeaves[Left], Used);
    SearchLeaf(Left, Used);
    Exit;
  end;
  SetLength(FLeaves[Right].Splittable, Length(FBins));
  for F := 0 to High(FBins) do
    FLeaves[Right].Splittable[F] := False;
  Small := Right;
  Large := Left;
  if FLeaves[Left].Count < FLeaves[Right].Count then
  begin
    Small := Left;
    Large := Right;
  end;
  { Left still holds the sums of both. Add up the smaller side; what
    remains is the larger one. }
  Whole := FLeaves[Left].Histogram;
  FLeaves[Left].Histogram := FLeaves[Right].Histogram;
  FLeaves[Right].Histogram := nil;
  if Small = Right then
  begin
    FLeaves[Right].Histogram := FLeaves[Left].Histogram;
    FLeaves[Left].Histogram := nil;
  end;
  FillHistogram(FLeaves[Small], Used);
  for U := 0 to High(Used) do
    for I := FStart[Used[U]] to
      FStart[Used[U]] + 2 * FBins[Used[U]].Count - 1 do
      Whole[I] := Whole[I] - FLeaves[Small].Histogram[I];
  FLeaves[Large].Histogram := Whole;
  SearchLeaf(Small, Used);
  { both searches add to what is marked as splittable }
  SearchLeaf(Large, Used);
end;

{ Turns a leaf into a node with two leaves: itself and a new one }
procedure TBooster.SplitLeaf(Index: Integer);
var
  Best: TSplitInfo;
  Parent: array of Boolean;
  GoLeft: array of Boolean;
  Held: TIntArray;
  Value: Double;
  First, Count, I, J, Row, N, M, Fresh, Node: Integer;
begin
  Best := FLeaves[Index].Best;
  { before the search below overwrites it }
  Parent := Copy(FLeaves[Index].Splittable);
  First := FLeaves[Index].First;
  Count := FLeaves[Index].Count;
  { the side of each range }
  GoLeft := nil;
  SetLength(GoLeft, FBins[Best.Feature].Count);
  if FBins[Best.Feature].IsCategory then
    for I := 0 to High(Best.Chosen) do
      GoLeft[Best.Chosen[I]] := True
  else
  begin
    for I := 0 to Best.Limit do
      GoLeft[I] := True;
    { the last range does not follow the limit }
    if FBins[Best.Feature].HasMissing then
      GoLeft[FBins[Best.Feature].Count - 1] := Best.MissingLeft;
  end;
  { keep the order of the rows on both sides }
  Held := nil;
  SetLength(Held, Count);
  N := 0;
  M := 0;
  for I := First to First + Count - 1 do
  begin
    Row := FRows[I];
    if GoLeft[FBinOf[Best.Feature][Row]] then
    begin
      FRows[First + N] := Row;
      Inc(N);
    end
    else
    begin
      Held[M] := Row;
      Inc(M);
    end;
  end;
  for I := 0 to M - 1 do
    FRows[First + N + I] := Held[I];
  { the node }
  Node := FLeaves[Index].Node;
  FTree[Node].Feature := Best.Feature;
  FTree[Node].Gain := Best.Gain + O.MinGain;
  if FBins[Best.Feature].IsCategory then
  begin
    FTree[Node].Missing := mrRight;
    SetLength(FTree[Node].Categories, Length(Best.Chosen));
    for I := 0 to High(Best.Chosen) do
    begin
      { in ascending order }
      Row := FBins[Best.Feature].Categories[Best.Chosen[I]];
      J := I - 1;
      while (J >= 0) and (FTree[Node].Categories[J] > Row) do
      begin
        FTree[Node].Categories[J + 1] := FTree[Node].Categories[J];
        Dec(J);
      end;
      FTree[Node].Categories[J + 1] := Row;
    end;
  end
  else
  begin
    Value := FBins[Best.Feature].Limits[Best.Limit];
    { no limit above: 1e300 is written by LightGBM as well }
    if Math.IsInfinite(Value) then
      Value := 1e300;
    FTree[Node].Threshold := Value;
    { no missing values in the training: later ones count as 0, as in LightGBM
      }
    if not FBins[Best.Feature].HasMissing then
      FTree[Node].Missing := mrAsZero
    else if Best.MissingLeft then
      FTree[Node].Missing := mrLeft
    else
      FTree[Node].Missing := mrRight;
  end;
  FTree[Node].Left := FNodeCount;
  FTree[Node].Right := FNodeCount + 1;
  { its leaves }
  { the left side stays in the place of the old leaf }
  Fresh := FLeafCount;
  Inc(FLeafCount);
  FLeaves[Fresh].First := First + N;
  FLeaves[Fresh].Count := M;
  FLeaves[Fresh].Depth := FLeaves[Index].Depth + 1;
  FLeaves[Fresh].Node := FNodeCount + 1;
  FLeaves[Fresh].Gradient := Best.RightGradient;
  FLeaves[Fresh].Hessian := Best.RightHessian;
  FLeaves[Fresh].Output := Best.RightOutput;
  FLeaves[Index].Count := N;
  FLeaves[Index].Depth := FLeaves[Fresh].Depth;
  FLeaves[Index].Node := FNodeCount;
  FLeaves[Index].Gradient := Best.LeftGradient;
  FLeaves[Index].Hessian := Best.LeftHessian;
  FLeaves[Index].Output := Best.LeftOutput;
  { both start as leaves without a value }
  for I := FNodeCount to FNodeCount + 1 do
  begin
    FTree[I].Feature := -1;
    FTree[I].Left := -1;
    FTree[I].Right := -1;
    FTree[I].Missing := mrRight;
    FTree[I].Categories := nil;
  end;
  FTree[FNodeCount].Count := N;
  { the number of rows, for the means and for SHAP }
  FTree[FNodeCount].Cover := N;
  FTree[FNodeCount + 1].Count := M;
  FTree[FNodeCount + 1].Cover := M;
  FNodeCount := FNodeCount + 2;
  SearchChildren(Index, Fresh, Parent);
end;

{ For the loss on absolute values and quantiles the best value of a leaf is
  a quantile of its errors }
procedure TBooster.RenewOutputs;
var
  Errors, Weights: TDoubleArray;
  Level: Double;
  L, I, Row: Integer;
begin
  Level := 0.5;
  if O.Objective = boQuantile then
    Level := Single(O.QuantileLevel);
  Errors := nil;
  Weights := nil;
  for L := 0 to FLeafCount - 1 do
  begin
    SetLength(Errors, FLeaves[L].Count);
    if FW <> nil then
      SetLength(Weights, FLeaves[L].Count);
    for I := 0 to FLeaves[L].Count - 1 do
    begin
      Row := FRows[FLeaves[L].First + I];
      { what the trees so far leave over }
      Errors[I] := FY[Row] - FScore[Row];
      if FW <> nil then
        Weights[I] := FW[Row];
    end;
    if FW = nil then
      FLeaves[L].Output := PlainPercentile(Errors, Level, False)
    else
      FLeaves[L].Output := WeightedPercentile(Errors, Weights, Level);
  end;
end;

{ equal gains: the feature with the lower number }
function Better(const A, B: TSplitInfo): Boolean;
begin
  if A.Gain <> B.Gain then
    Result := A.Gain > B.Gain
  else
    Result := A.Feature < B.Feature;
end;

function TBooster.GrowTree(Iteration: Integer): TRegressionTree;
var
  Gradient, Hessian: Double;
  I, L, Best: Integer;
  Rows: TIntArray;
begin
  SetGradients;
  DrawRows(Iteration);
  { the drawn rows go to the front, FHeld keeps them for the next tree }
  if (O.RowShare < 1.0) and (O.RowEvery > 0) then
  begin
    Rows := FHeld;
    for I := 0 to FRowCount - 1 do
      FRows[I] := Rows[I];
  end;
  Result := nil;
  if (Length(FUsable) = 0) or (FRowCount = 0) then
    Exit;
  DrawFeatures;
  { the sums of the root }
  Gradient := 0.0;
  Hessian := 0.0;
  for I := 0 to FRowCount - 1 do
  begin
    Gradient := Gradient + FGradient[FRows[I]];
    Hessian := Hessian + FHessian[FRows[I]];
  end;
  if Length(FLeaves) < O.LeafCount then
    SetLength(FLeaves, O.LeafCount);
  FTree := nil;
  { a tree with N leaves has 2 N - 1 nodes }
  SetLength(FTree, 2 * O.LeafCount - 1);
  FTree[0].Feature := -1;
  FTree[0].Left := -1;
  FTree[0].Right := -1;
  FTree[0].Count := FRowCount;
  FTree[0].Cover := FRowCount;
  FNodeCount := 1;
  FLeafCount := 1;
  FLeaves[0].First := 0;
  FLeaves[0].Count := FRowCount;
  FLeaves[0].Depth := 0;
  FLeaves[0].Node := 0;
  FLeaves[0].Gradient := Gradient;
  FLeaves[0].Hessian := Hessian;
  SearchChildren(0, -1, []);
  { always split the leaf that gains most, not level by level }
  while FLeafCount < O.LeafCount do
  begin
    Best := 0;
    for L := 1 to FLeafCount - 1 do
      if Better(FLeaves[L].Best, FLeaves[Best].Best) then
        Best := L;
    { no split is worth it }
    if not (FLeaves[Best].Best.Gain > 0.0) then
      Break;
    SplitLeaf(Best);
  end;
  { nothing was split, so there is no tree }
  if FLeafCount = 1 then
    Exit;
  if O.Objective in [boAbsolute, boQuantile] then
    RenewOutputs;
  for L := 0 to FLeafCount - 1 do
    { only a part of the best step, against overfitting }
    FTree[FLeaves[L].Node].Value := FLeaves[L].Output * O.LearningRate;
  SetLength(FTree, FNodeCount);
  { the value of a node is the mean over its leaves: MlInspect uses it }
  for I := FNodeCount - 1 downto 0 do
    if FTree[I].Feature >= 0 then
      FTree[I].Value := (FTree[FTree[I].Left].Value *
        FTree[FTree[I].Left].Cover + FTree[FTree[I].Right].Value *
        FTree[FTree[I].Right].Cover) / FTree[I].Cover;
  Result := FTree;
end;

procedure TBooster.AddToScores(const Tree: TRegressionTree;
  const X: TMlMatrix);
var
  I: Integer;
begin
  for I := 0 to High(FScore) do
    { the new tree learns from what is left over after this one }
    FScore[I] := FScore[I] +
      Tree[MlTree.TreeLeaf(Tree, X, I, False)].Value;
end;

{ ---- TGradientBoosting ---- }

constructor TGradientBoosting.Create(ATreeCount: Integer;
  ALearningRate: Double);
begin
  inherited Create;
  { the defaults of LightGBM }
  Objective := boSquared;
  QuantileLevel := 0.9;
  HuberLimit := 0.9;
  TreeCount := ATreeCount;
  LearningRate := ALearningRate;
  LeafCount := 31;
  MinSamplesLeaf := 20;
  MinWeightLeaf := 1e-3;
  FeatureShare := 1.0;
  RowShare := 1.0;
  MaxBins := 255;
  MinSamplesBin := 3;
  MaxOneHot := 4;
  CategorySmooth := 10.0;
  CategoryL2 := 10.0;
  CategoryMax := 32;
  MinSamplesGroup := 100;
  Seed := -1;
end;

procedure TGradientBoosting.StopEarly(const X: TMlMatrix;
  const Y: TDoubleArray; Patience: Integer);  { entry point }
begin
  if Patience < 1 then
    raise EMlError.Create('Patience must be at least 1');
  MachineLearning.CheckData(X, Y, nil);
  { kept until Fit, which looks at the loss of these rows after each tree }
  FValidX := X;
  FValidY := Y;
  FPatience := Patience;
end;

function MeanLoss(O: TGradientBoosting; const Y, Forecast: TDoubleArray):
  Double;
var
  Difference: Double;
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(Y) do
  begin
    Difference := Forecast[I] - Single(Y[I]);
    { the measures that LightGBM reports for each objective }
    case O.Objective of
      boSquared:
        Result := Result + Sqr(Difference);
      boAbsolute:
        Result := Result + Abs(Difference);
      boHuber:
        if Abs(Difference) <= O.HuberLimit then
          Result := Result + 0.5 * Sqr(Difference)
        else
          Result := Result + O.HuberLimit *
            (Abs(Difference) - 0.5 * O.HuberLimit);
    else
      if Difference > 0.0 then
        Result := Result + (1.0 - O.QuantileLevel) * Difference
      else
        Result := Result - O.QuantileLevel * Difference;
    end;
  end;
  Result := Result / Length(Y);
end;

procedure TGradientBoosting.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  Booster: TBooster;
  Tree: TRegressionTree;
  Valid: TDoubleArray;
  Loss, Lowest: Double;
  I, Round, Used, Best: Integer;
begin
  MachineLearning.CheckData(X, Y, W);
  if (TreeCount < 1) or (LeafCount < 2) then
    raise EMlError.Create('TreeCount must be at least 1 and LeafCount 2');
  { the number of a range must fit into a Word }
  if (MaxBins < 2) or (MaxBins > 65535) then
    raise EMlError.Create('MaxBins must lie between 2 and 65535');
  if (MinSamplesLeaf < 1) or (MinWeightLeaf < 0.0) or (L1 < 0.0) or
    (L2 < 0.0) then
    raise EMlError.Create('MinSamplesLeaf must be at least 1; ' +
      'MinWeightLeaf, L1 and L2 must not be below 0');
  if not ((FeatureShare > 0.0) and (FeatureShare <= 1.0) and
    (RowShare > 0.0) and (RowShare <= 1.0)) then
    raise EMlError.Create('FeatureShare and RowShare must be above 0 and ' +
      'at most 1');
  if not ((QuantileLevel > 0.0) and (QuantileLevel < 1.0)) then
    raise EMlError.Create('QuantileLevel must lie between 0 and 1');
  if (FPatience > 0) and (Length(FValidX) <> Length(X)) then
    raise EMlError.CreateFmt('the rows for StopEarly have %d columns, ' +
      'the others %d', [Length(FValidX), Length(X)]);
  Clear;
  FHistory := nil;
  FFeatureCount := Length(X);
  Valid := nil;
  Used := 0;
  Best := 0;
  Lowest := MathX.Inf;
  Booster := TBooster.Create(Self, X, Y, W);
  try
    { the forecast before the first tree }
    FBase := Booster.FirstGuess;
    { the forecasts for the other rows are carried on tree by tree }
    SetLength(Valid, Length(FValidY));
    for I := 0 to High(Valid) do
      Valid[I] := FBase;
    SetLength(FTrees, TreeCount);
    if FPatience > 0 then
      SetLength(FHistory, TreeCount);
    for Round := 0 to TreeCount - 1 do
    begin
      { A failed try does not count for the drawing of rows }
      Tree := Booster.GrowTree(Used);
      if Tree <> nil then
      begin
        Booster.AddToScores(Tree, X);
        FTrees[Used] := Tree;
        Inc(Used);
      end;
      if FPatience > 0 then
      begin
        if Tree <> nil then
          for I := 0 to High(Valid) do
            Valid[I] := Valid[I] +
              Tree[MlTree.TreeLeaf(Tree, FValidX, I, False)].Value;
        Loss := MeanLoss(Self, FValidY, Valid);
        FHistory[Round] := Loss;
        if Loss < Lowest then
        begin
          Lowest := Loss;
          Best := Round;
        end;
        if Round - Best >= FPatience then
        begin
          SetLength(FHistory, Round + 1);
          Break;
        end;
      end
      { without other rows or features, every later try would fail as well }
      else if (Tree = nil) and Booster.IsSettled then
        Break;
    end;
  finally
    Booster.Free;
  end;
  { the trees after the best round are dropped }
  if FPatience > 0 then
    Used := Math.Min(Used, Best + 1);
  SetLength(FTrees, Used);
end;

function TGradientBoosting.Importance: TDoubleArray;
var
  T, I: Integer;
begin
  if FFeatureCount = 0 then
    raise EMlError.Create('the model is not fitted yet');
  Result := nil;
  SetLength(Result, FFeatureCount);
  for T := 0 to High(FTrees) do
    for I := 0 to High(FTrees[T]) do
      if FTrees[T][I].Feature >= 0 then
        { by the gain, or by the number of splits }
        if ImportanceByGain then
          Result[FTrees[T][I].Feature] := Result[FTrees[T][I].Feature] +
            FTrees[T][I].Gain
        else
          Result[FTrees[T][I].Feature] := Result[FTrees[T][I].Feature] +
            1.0;
end;

function TGradientBoosting.Clone: TRegressor;
var
  R: TGradientBoosting;
begin
  R := TGradientBoosting.Create(TreeCount, LearningRate);
  R.Objective := Objective;
  R.QuantileLevel := QuantileLevel;
  R.HuberLimit := HuberLimit;
  R.LeafCount := LeafCount;
  R.MaxDepth := MaxDepth;
  R.MinSamplesLeaf := MinSamplesLeaf;
  R.MinWeightLeaf := MinWeightLeaf;
  R.MinGain := MinGain;
  R.L1 := L1;
  R.L2 := L2;
  R.FeatureShare := FeatureShare;
  R.RowShare := RowShare;
  R.RowEvery := RowEvery;
  R.MaxBins := MaxBins;
  R.MinSamplesBin := MinSamplesBin;
  R.Categorical := Copy(Categorical);
  R.MaxOneHot := MaxOneHot;
  R.CategorySmooth := CategorySmooth;
  R.CategoryL2 := CategoryL2;
  R.CategoryMax := CategoryMax;
  R.MinSamplesGroup := MinSamplesGroup;
  R.Seed := Seed;
  R.ImportanceByGain := ImportanceByGain;
  { also what StopEarly has set, for cross-validation }
  R.FValidX := FValidX;
  R.FValidY := FValidY;
  R.FPatience := FPatience;
  Result := R;
end;

end.
