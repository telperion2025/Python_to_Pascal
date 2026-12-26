unit ForecastHierarchy;

{ Forecasts of series that add up: shops to towns, towns to the country.
  Forecasts made for each of them alone do not add up, and reconciliation
  makes them. "Modern Time Series Forecasting with Python" (2nd edition)
  points to it in chapter 17; the methods are those of the Python package
  hierarchicalforecast, written here from their formulas.

      H := ForecastHierarchy.MakeHierarchy([['North', 'North', 'South'],
        ['Bergen', 'Oslo', 'Rome']]);
      All := ForecastHierarchy.SumUp(H, [Bergen, Oslo, Rome]);
      ... a forecast for each of the six series in All ...
      Good := ForecastHierarchy.Reconcile(H, Forecasts, rmWlsStruct);

  The rows are the series: first the total, then the groups of each level,
  and at last the bottom series.

  Differences from hierarchicalforecast:
    - No limits for the reconciled forecasts; no middle-out, no sparse
      matrices, no emint, no mint_cov and no ERM.
    - Groups need not be nested, except for rmTopDownForecasts.

  Goldens: src/forecasttools_goldens.py, from hierarchicalforecast 1.5.3. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsModels;

type
  EHierarchyError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  { A series in each row }
  TSeriesSet = StatsModels.TStatsMatrix;

  THierarchy = record
    Names: TStringArray;         { of all series }
    Levels: TIntArray;           { 0 is the total }
    { The bottom series that each is the sum of }
    Members: array of TIntArray;
    BottomCount: Integer;
  end;

  TReconcileMethod = (
    rmBottomUp,          { sums of the bottom forecasts }
    rmTopDownAverage,    { the total, shared out by the mean of the shares
                           in the past (average_proportions) }
    rmTopDownTotals,     { by the shares of the means (proportion_averages) }
    rmTopDownForecasts,  { by the shares of the forecasts, level by level }
    rmOls,               { MinTrace: the smallest change }
    rmWlsStruct,         { errors grow with the number of bottom series }
    rmWlsVar,            { by the variance of each series' errors }
    rmMintShrink);       { by their covariance, shrunk to be stable }

{ Each level gives the group of every bottom series, the last level their own
  names. The total is added. }
function MakeHierarchy(const Levels: array of TStringArray;
  const TotalName: string = 'Total'): THierarchy;
{ All series from the bottom ones }
function SumUp(const H: THierarchy; const Bottom: array of TDoubleArray):
  TSeriesSet;
{ Forecasts: a row for each series. Actual, for rmTopDownAverage,
  rmTopDownTotals, rmWlsVar and rmMintShrink, are the values of the past;
  Fitted, for the last two, the forecasts one step ahead for them. }
function Reconcile(const H: THierarchy; const Forecasts: TSeriesSet;
  Method: TReconcileMethod; const Actual: TSeriesSet = nil;
  const Fitted: TSeriesSet = nil): TSeriesSet;
{ The greatest distance between a series and the sum of its members }
function Incoherence(const H: THierarchy; const Series: TSeriesSet): Double;

implementation

uses
  Math;

function MakeHierarchy(const Levels: array of TStringArray;
  const TotalName: string): THierarchy;  { entry point }

  function Find(const Name: string; First: Integer): Integer;
  begin
    { only the names of the level in work: two levels may use the same name }
    for Result := First to High(MakeHierarchy.Names) do
      if MakeHierarchy.Names[Result] = Name then
        Exit;
    Result := -1;
  end;

  procedure Add(const Name: string; Level: Integer);
  var
    N: Integer;
  begin
    N := Length(MakeHierarchy.Names);
    SetLength(MakeHierarchy.Names, N + 1);
    SetLength(MakeHierarchy.Levels, N + 1);
    SetLength(MakeHierarchy.Members, N + 1);
    MakeHierarchy.Names[N] := Name;
    MakeHierarchy.Levels[N] := Level;
  end;

var
  Level, I, First, Row: Integer;
begin
  Result := Default(THierarchy);
  if (Length(Levels) = 0) or (Length(Levels[0]) = 0) then
    raise EHierarchyError.Create('MakeHierarchy: no series');
  Result.BottomCount := Length(Levels[0]);
  { the first row is the total, with every bottom series as a member }
  Add(TotalName, 0);
  for I := 0 to Result.BottomCount - 1 do
    Result.Members[0] := Concat(Result.Members[0], TIntArray.Create(I));
  for Level := 0 to High(Levels) do
  begin
    if Length(Levels[Level]) <> Result.BottomCount then
      raise EHierarchyError.Create('MakeHierarchy: each level names a group ' +
        'for every bottom series');
    { the rows of this level begin here }
    First := Length(Result.Names);
    { a new name is a new group; a known one gets one member more }
    for I := 0 to Result.BottomCount - 1 do
    begin
      Row := Find(Levels[Level][I], First);
      if Row < 0 then
      begin
        Add(Levels[Level][I], Level + 1);
        Row := High(Result.Names);
      end
      { the last level is that of the series themselves, so its names are
        unique }
      else if Level = High(Levels) then
        raise EHierarchyError.CreateFmt('MakeHierarchy: two bottom series ' +
          'are called %s', [Levels[Level][I]]);
      Result.Members[Row] := Concat(Result.Members[Row],
        TIntArray.Create(I));
    end;
  end;
end;

function SumUp(const H: THierarchy; const Bottom: array of TDoubleArray):
  TSeriesSet;  { entry point }
var
  Row, Item, I: Integer;
begin
  if (Length(Bottom) <> H.BottomCount) or (H.BottomCount = 0) then
    raise EHierarchyError.CreateFmt('SumUp: %d bottom series are needed',
      [H.BottomCount]);
  for Item := 1 to High(Bottom) do
    if Length(Bottom[Item]) <> Length(Bottom[0]) then
      raise EHierarchyError.Create('SumUp: the series differ in length');
  Result := nil;
  SetLength(Result, Length(H.Names), Length(Bottom[0]));
  { each row is the sum of its members; a bottom series has only itself }
  for Row := 0 to High(Result) do
    for Item in H.Members[Row] do
      for I := 0 to High(Bottom[0]) do
        Result[Row][I] := Result[Row][I] + Bottom[Item][I];
end;

function Incoherence(const H: THierarchy; const Series: TSeriesSet): Double;
  { entry point }
var
  Sums: TSeriesSet;
  Row, I: Integer;
begin
  { sum up the last rows, which are the bottom series, and compare }
  Sums := SumUp(H, Copy(Series, Length(Series) - H.BottomCount,
    H.BottomCount));
  Result := 0.0;
  for Row := 0 to High(Sums) do
    for I := 0 to High(Sums[Row]) do
      Result := Math.Max(Result, Abs(Sums[Row][I] - Series[Row][I]));
end;

procedure CheckSet(const H: THierarchy; const Series: TSeriesSet;
  const What: string);
var
  Row: Integer;
begin
  { the same rows in the same order as the hierarchy }
  if Length(Series) <> Length(H.Names) then
    raise EHierarchyError.CreateFmt('Reconcile: %s has %d rows, but there ' +
      'are %d series', [What, Length(Series), Length(H.Names)]);
  for Row := 0 to High(Series) do
  begin
    if Length(Series[Row]) <> Length(Series[0]) then
      raise EHierarchyError.CreateFmt('Reconcile: the rows of %s differ in ' +
        'length', [What]);
    StatsModels.StatsCheckFinite(Series[Row], 1, 'Reconcile');
  end;
end;

function ShareOut(const H: THierarchy; const Total: TDoubleArray;
  const Actual: TSeriesSet; Method: TReconcileMethod): TSeriesSet;
var
  Share, Sum: Double;
  First, K, I: Integer;
begin
  { the bottom series are the last rows }
  First := Length(H.Names) - H.BottomCount;
  Result := nil;
  SetLength(Result, H.BottomCount, Length(Total));
  { the mean of the total in the past }
  Sum := StatsModels.StatsMean(Actual[0]);
  for K := 0 to H.BottomCount - 1 do
  begin
    Share := 0.0;
    { the mean of the shares, or the share of the means }
    if Method = rmTopDownAverage then
      for I := 0 to High(Actual[0]) do
      begin
        { no share of nothing }
        if Actual[0][I] = 0.0 then
          raise EHierarchyError.Create('Reconcile: a total of 0 has no ' +
            'shares');
        Share := Share + Actual[First + K][I] / Actual[0][I] /
          Length(Actual[0]);
      end
    else
    begin
      if Sum = 0.0 then
        raise EHierarchyError.Create('Reconcile: a total of 0 has no shares');
      Share := StatsModels.StatsMean(Actual[First + K]) / Sum;
    end;
    { every step of the forecast of the total is split in the same way }
    for I := 0 to High(Total) do
      Result[K][I] := Share * Total[I];
  end;
end;

{ Each group gets its share of the group above, by the forecasts }
function ShareByForecasts(const H: THierarchy; const Forecasts: TSeriesSet):
  TSeriesSet;
var
  Good: TSeriesSet;
  Parents: TIntArray;
  Sum: Double;
  Row, Above, Other, Item, I: Integer;
  Found: Boolean;
begin
  Parents := nil;
  SetLength(Parents, Length(H.Names));
  { find the group of the level above that contains this one }
  for Row := 1 to High(H.Names) do
  begin
    Parents[Row] := -1;
    for Above := 0 to Row - 1 do
    begin
      if H.Levels[Above] <> H.Levels[Row] - 1 then
        Continue;
      Found := False;
      for Item in H.Members[Above] do
        { one member is enough to find it; the loop below checks all of them }
        Found := Found or (Item = H.Members[Row][0]);
      if Found then
        Parents[Row] := Above;
    end;
    { every member must lie in the same group above, or the shares would be
      wrong }
    for I in H.Members[Row] do
    begin
      Found := False;
      for Item in H.Members[Parents[Row]] do
        Found := Found or (Item = I);
      if not Found then
        raise EHierarchyError.CreateFmt('Reconcile: %s lies in several ' +
          'groups of the level above', [H.Names[Row]]);
    end;
  end;
  Good := Copy(Forecasts);
  { from the top down: Good[Parents[Row]] is ready before it is used }
  for Row := 1 to High(H.Names) do
  begin
    Good[Row] := Copy(Forecasts[Row]);
    for I := 0 to High(Good[Row]) do
    begin
      Sum := 0.0;
      { the forecasts of all groups with the same parent }
      for Other := 1 to High(H.Names) do
        if (H.Levels[Other] = H.Levels[Row]) and
          (Parents[Other] = Parents[Row]) then
          Sum := Sum + Forecasts[Other][I];
      if Sum = 0.0 then
        raise EHierarchyError.Create('Reconcile: forecasts of 0 have no ' +
          'shares');
      { the share of this group in its siblings, times what the parent got }
      Good[Row][I] := Good[Parents[Row]][I] * Forecasts[Row][I] / Sum;
    end;
  end;
  Result := Copy(Good, Length(Good) - H.BottomCount, H.BottomCount);
end;

{ The covariance of the errors, its correlations drawn towards 0 as far as
  the estimate of Schaefer and Strimmer says }
function ShrunkCovariance(const Errors: TSeriesSet): TSeriesSet;
const
  cRidge = 2e-8;
var
  Means, Spreads: TDoubleArray;
  Mean, Doubt, Strength, Product, Shrink: Double;
  I, J, K, N, M: Integer;
begin
  M := Length(Errors);
  N := Length(Errors[0]);
  if N < 3 then
    raise EHierarchyError.Create('Reconcile: rmMintShrink needs three values ' +
      'of the past or more');
  Result := nil;
  Means := nil;
  Spreads := nil;
  SetLength(Result, M, M);
  SetLength(Means, M);
  SetLength(Spreads, M);
  { the mean and the standard deviation of the errors of each series }
  for I := 0 to M - 1 do
  begin
    Means[I] := StatsModels.StatsMean(Errors[I]);
    for K := 0 to N - 1 do
      Spreads[I] := Spreads[I] + Sqr(Errors[I][K] - Means[I]) / N;
    Spreads[I] := Sqrt(Spreads[I]);
  end;
  Doubt := 0.0;
  Strength := 0.0;
  for I := 0 to M - 1 do
    { the matrix is symmetric, so half of it is enough }
    for J := 0 to I do
    begin
      Mean := 0.0;
      for K := 0 to N - 1 do
        Mean := Mean + (Errors[I][K] - Means[I]) * (Errors[J][K] -
          Means[J]) / N;
      { with N - 1, while the correlation below uses N }
      Result[I][J] := Mean * N / (N - 1);
      if I = J then
        Continue;
      { the correlation; the small number avoids a division by 0 }
      Mean := Mean / ((Spreads[I] + cRidge) * (Spreads[J] + cRidge));
      Strength := Strength + Sqr(Mean);
      { how much the products of the single steps vary: that is how uncertain
        the correlation is }
      for K := 0 to N - 1 do
      begin
        Product := (Errors[I][K] - Means[I]) * (Errors[J][K] - Means[J]) /
          ((Spreads[I] + cRidge) * (Spreads[J] + cRidge));
        Doubt := Doubt + Sqr(Product - Mean);
      end;
    end;
  { uncertain and weak correlations are drawn towards 0 the most }
  Shrink := 1.0 - Math.Max(0.0, Math.Min(1.0, Doubt / (Double(N) * (N - 1)) /
    (Strength + cRidge)));
  for I := 0 to M - 1 do
  begin
    { a series without errors still needs a variance above 0 }
    Result[I][I] := Math.Max(Result[I][I], cRidge);
    for J := 0 to I - 1 do
    begin
      { only the covariances shrink; the variances stay }
      Result[I][J] := Result[I][J] * Shrink;
      Result[J][I] := Result[I][J];
    end;
  end;
end;

{ Solves A x = b for each column of B, A symmetric and positive }
procedure Solve(var A, B: TSeriesSet);
var
  I, J, K, Pivot: Integer;
  Held: TDoubleArray;
  Factor: Double;
begin
  for I := 0 to High(A) do
  begin
    { the row with the largest number in this column comes first }
    Pivot := I;
    for J := I + 1 to High(A) do
      if Abs(A[J][I]) > Abs(A[Pivot][I]) then
        Pivot := J;
    if Abs(A[Pivot][I]) < 1e-300 then
      raise EHierarchyError.Create('Reconcile: the errors of the series ' +
        'leave the result open; take another method');
    { swapping rows only moves references }
    Held := A[I];
    A[I] := A[Pivot];
    A[Pivot] := Held;
    Held := B[I];
    B[I] := B[Pivot];
    B[Pivot] := Held;
    { remove column I from the rows below }
    for J := I + 1 to High(A) do
    begin
      Factor := A[J][I] / A[I][I];
      if Factor = 0.0 then
        Continue;
      for K := I to High(A) do
        A[J][K] := A[J][K] - Factor * A[I][K];
      for K := 0 to High(B[J]) do
        B[J][K] := B[J][K] - Factor * B[I][K];
    end;
  end;
  { the last unknown first, and each one before it from those }
  for I := High(A) downto 0 do
    for K := 0 to High(B[I]) do
    begin
      for J := I + 1 to High(A) do
        B[I][K] := B[I][K] - A[I][J] * B[J][K];
      B[I][K] := B[I][K] / A[I][I];
    end;
end;

{ The smallest change, in the measure of the weights W, that makes the
  forecasts add up. With U the conditions "group minus members = 0" it is
  W U (U' W U)^-1 U' forecasts. }
function MinTrace(const H: THierarchy; const Forecasts, W: TSeriesSet):
  TSeriesSet;
var
  WU, A, B: TSeriesSet;
  Groups, I, J, K, Item, First: Integer;
begin
  { one condition for each group: it equals the sum of its members }
  Groups := Length(H.Names) - H.BottomCount;
  First := Groups;
  WU := nil;
  A := nil;
  B := nil;
  SetLength(WU, Length(W), Groups);
  { W U: the column of the group less the columns of its members }
  for I := 0 to High(W) do
    for J := 0 to Groups - 1 do
    begin
      WU[I][J] := W[I][J];
      for Item in H.Members[J] do
        WU[I][J] := WU[I][J] - W[I][First + Item];
    end;
  SetLength(A, Groups, Groups);
  SetLength(B, Groups, Length(Forecasts[0]));
  { A is U' W U, and B is U' times the forecasts, which is how far each group
    is off }
  for I := 0 to Groups - 1 do
  begin
    A[I] := Copy(WU[I]);
    B[I] := Copy(Forecasts[I]);
    for Item in H.Members[I] do
    begin
      for J := 0 to Groups - 1 do
        A[I][J] := A[I][J] - WU[First + Item][J];
      for K := 0 to High(B[I]) do
        B[I][K] := B[I][K] - Forecasts[First + Item][K];
    end;
  end;
  Solve(A, B);
  Result := nil;
  SetLength(Result, H.BottomCount);
  { only the bottom series are corrected, as the rest is their sum }
  for I := 0 to H.BottomCount - 1 do
  begin
    Result[I] := Copy(Forecasts[First + I]);
    for J := 0 to Groups - 1 do
      for K := 0 to High(Result[I]) do
        Result[I][K] := Result[I][K] - WU[First + I][J] * B[J][K];
  end;
end;

function Reconcile(const H: THierarchy; const Forecasts: TSeriesSet;
  Method: TReconcileMethod; const Actual, Fitted: TSeriesSet): TSeriesSet;
  { entry point }
var
  Errors, W: TSeriesSet;
  Sum: Double;
  I, K: Integer;
begin
  { all forecasts must be there and finite }
  CheckSet(H, Forecasts, 'Forecasts');
  if Method in [rmTopDownAverage, rmTopDownTotals, rmWlsVar, rmMintShrink]
    then
    CheckSet(H, Actual, 'Actual');
  case Method of
    { only the bottom forecasts count }
    rmBottomUp:
      Exit(SumUp(H, Copy(Forecasts, Length(Forecasts) - H.BottomCount,
        H.BottomCount)));
    rmTopDownAverage, rmTopDownTotals:
      Exit(SumUp(H, ShareOut(H, Forecasts[0], Actual, Method)));
    rmTopDownForecasts:
      Exit(SumUp(H, ShareByForecasts(H, Forecasts)));
  end;
  { the others weigh the forecasts by how reliable they are }
  W := nil;
  if Method in [rmOls, rmWlsStruct] then
  begin
    SetLength(W, Length(H.Names), Length(H.Names));
    { all alike, or by the number of members }
    for I := 0 to High(W) do
      if Method = rmOls then
        W[I][I] := 1.0
      else
        W[I][I] := Length(H.Members[I]);
  end
  else
  begin
    { by the errors of the model in the past }
    CheckSet(H, Fitted, 'Fitted');
    if Length(Fitted[0]) <> Length(Actual[0]) then
      raise EHierarchyError.Create('Reconcile: Actual and Fitted differ in ' +
        'length');
    Errors := nil;
    SetLength(Errors, Length(H.Names), Length(Actual[0]));
    for I := 0 to High(Errors) do
      for K := 0 to High(Errors[I]) do
        Errors[I][K] := Actual[I][K] - Fitted[I][K];
    if Method = rmMintShrink then
      W := ShrunkCovariance(Errors)
    else
    begin
      SetLength(W, Length(H.Names), Length(H.Names));
      { only the variance of each series; the small number keeps it above 0 }
      for I := 0 to High(W) do
      begin
        Sum := 0.0;
        for K := 0 to High(Errors[I]) do
          Sum := Sum + Sqr(Errors[I][K]);
        W[I][I] := Sum / Length(Errors[I]) + 2e-8;
      end;
    end;
  end;
  { sum the corrected bottom series up, so that all levels agree }
  Result := SumUp(H, MinTrace(H, Forecasts, W));
end;

end.
