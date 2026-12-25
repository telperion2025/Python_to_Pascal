unit Neighbors;

{ Neighbors - the rows of a table that are most like a row, and what follows
  from them, as in sklearn.neighbors, sklearn.impute.KNNImputer and
  pyod.models.knn.

    Search := TNeighborSearch.Create(X);
    Search.Nearest(X, 5, Rows, Distances);    the 5 nearest of each row

    Finder := TKnnOutliers.Create(0.1);       a tenth of them is unusual
    Finder.Fit(Scaled);
    ... Finder.Scores[Row], Finder.Outliers[Row]

    Imputer := TKnnImputer.Create(5);         missing: the mean of the
    Imputer.Fit(X);                           5 nearest rows that have it
    Full := Imputer.Transform(X);

    Model := TKnnRegressor.Create(5);         as every model of the unit
    Model.Fit(X, Y);                          MachineLearning

  A matrix has one array for each column (TMlMatrix). Columns should be on
  one scale: see TScaler. Rows at the same distance come in their order in
  the data; scikit-learn leaves that order open.

  Own code; a k-d tree finds the neighbours in up to 20 columns, above that
  and for nmCosine all distances are computed.

  Goldens: src/neighbors_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning;

type
  TNeighborMetric = (nmEuclidean, nmManhattan, nmChebyshev, nmCosine);
  TRowLists = array of TIntArray;
  TDistanceLists = array of TDoubleArray;

  TNeighborSearch = class
  private
    type
      TBranch = record
        { the rows FOrder[First..Last] }
        First, Last: Integer;
        { -1: a leaf }
        Column: Integer;
        Border: Double;
        Left, Right: Integer;
      end;
    var
    { one array for each row }
    FPoints: TDistanceLists;
    FColumns: Integer;
    FMetric: TNeighborMetric;
    FOrder: TIntArray;
    FBranches: array of TBranch;
    FBranchCount: Integer;
    function Grow(First, Last: Integer): Integer;
    function RankOf(const A, B: TDoubleArray): Double;
    function PartOf(Difference: Double): Double;
    function Finished(Rank: Double): Double;
    procedure Find(const Point: TDoubleArray; Count, Without: Integer;
      out Rows: TIntArray; out Distances: TDoubleArray);
    function Prepared(const X: TMlMatrix): TDistanceLists;
  public
    constructor Create(const X: TMlMatrix;
      Metric: TNeighborMetric = nmEuclidean);
    { for each row of X the Count nearest rows, the nearest first }
    procedure Nearest(const X: TMlMatrix; Count: Integer;
      out Rows: TRowLists; out Distances: TDistanceLists);
    { for each row of the data itself, without the row }
    procedure NearestOthers(Count: Integer; out Rows: TRowLists;
      out Distances: TDistanceLists);
    { all rows within the distance Radius, in the order of the data }
    function Within(const X: TMlMatrix; Radius: Double): TRowLists;
    function RowCount: Integer;
  end;

  { kwUniform: every neighbour counts the same; kwDistance: by 1 / distance }
  TNeighborWeights = (kwUniform, kwDistance);

  { the mean of the neighbours }
  TKnnRegressor = class(TRegressor)
  private
    FSearch: TNeighborSearch;
    FY: TDoubleArray;
  public
    Neighbors: Integer;
    Weights: TNeighborWeights;
    Metric: TNeighborMetric;
    constructor Create(ANeighbors: Integer = 5);
    destructor Destroy; override;
    { W is not used: the method knows no weights of rows }
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Predict(const X: TMlMatrix): TDoubleArray; override;
    function Clone: TRegressor; override;
  end;

  { the class that most neighbours have; among equals the lowest }
  TKnnClassifier = class
  private
    FSearch: TNeighborSearch;
    { places in Classes }
    FY: TIntArray;
    FClasses: TIntArray;
  public
    Neighbors: Integer;
    Weights: TNeighborWeights;
    Metric: TNeighborMetric;
    constructor Create(ANeighbors: Integer = 5);
    destructor Destroy; override;
    procedure Fit(const X: TMlMatrix; const Y: TIntArray);
    function Predict(const X: TMlMatrix): TIntArray;
    { a column for each of Classes }
    function Probabilities(const X: TMlMatrix): TMlMatrix;
    { sorted }
    property Classes: TIntArray read FClasses;
  end;

  { which distance is the score of a row: to the farthest of its
    neighbours, or the mean or the median of all }
  TKnnScore = (ksLargest, ksMean, ksMedian);

  TKnnOutliers = class
  private
    FSearch: TNeighborSearch;
    FScores: TDoubleArray;
    FOutliers: TIntArray;
    FThreshold: Double;
    function ScoreOf(const Distances: TDoubleArray): Double;
  public
    Neighbors: Integer;
    { the share of outliers to expect }
    Contamination: Double;
    Score: TKnnScore;
    Metric: TNeighborMetric;
    constructor Create(AContamination: Double = 0.1);
    destructor Destroy; override;
    procedure Fit(const X: TMlMatrix);
    { of other rows }
    function Decision(const X: TMlMatrix): TDoubleArray;
    function Predict(const X: TMlMatrix): TIntArray;
    { of the rows that Fit has seen: the higher, the more unusual }
    property Scores: TDoubleArray read FScores;
    { 1 for an outlier, otherwise 0 }
    property Outliers: TIntArray read FOutliers;
    { rows with a higher score are outliers }
    property Threshold: Double read FThreshold;
  end;

  { Fills a missing value with the mean of the nearest rows that have it.
    The distance of two rows is taken over the columns that both have, and
    enlarged by the share of those that they do not. }
  TKnnImputer = class
  private
    { one array for each column }
    FX: TMlMatrix;
    FMeans: TDoubleArray;
  public
    Neighbors: Integer;
    Weights: TNeighborWeights;
    constructor Create(ANeighbors: Integer = 5);
    procedure Fit(const X: TMlMatrix);
    { A column in which Fit has seen no value at all stays as it is }
    function Transform(const X: TMlMatrix): TMlMatrix;
  end;

implementation

uses
  Math, Tables;

const
  { a branch with fewer rows is searched row by row }
  cLeafRows = 16;
  { with more columns than this, a tree looks at almost all rows }
  cTreeColumns = 20;

procedure CheckCount(Count, Rows: Integer);
begin
  { the same messages as scikit-learn }
  if Count < 1 then
    raise EMlError.CreateFmt('Expected n_neighbors > 0. Got %d', [Count]);
  if Count > Rows then
    raise EMlError.CreateFmt('Expected n_neighbors <= n_samples_fit, but' +
      ' n_neighbors = %d, n_samples_fit = %d', [Count, Rows]);
end;

{ ---- TNeighborSearch }

constructor TNeighborSearch.Create(const X: TMlMatrix;
  Metric: TNeighborMetric);
var
  I: Integer;
begin
  inherited Create;
  FMetric := Metric;
  FColumns := Length(X);
  if MachineLearning.MatrixRows(X) = 0 then
    raise EMlError.Create('There are no rows to search in');
  FPoints := Prepared(X);
  SetLength(FOrder, Length(FPoints));
  { the tree orders the numbers of the rows; the rows stay where they are }
  for I := 0 to High(FOrder) do
    FOrder[I] := I;
  { the border of a branch says nothing about an angle, so no tree for
    nmCosine }
  if (Metric <> nmCosine) and (FColumns <= cTreeColumns) then
    Grow(0, High(FOrder));
end;

{ the rows as arrays; for nmCosine they get the length 1 }
function TNeighborSearch.Prepared(const X: TMlMatrix): TDistanceLists;
var
  Row, C: Integer;
  Size: Double;
begin
  Result := nil;
  if Length(X) <> FColumns then
    raise EMlError.CreateFmt('X has %d features, but the search was made' +
      ' for %d', [Length(X), FColumns]);
  MachineLearning.CheckNoMissing(X);
  SetLength(Result, MachineLearning.MatrixRows(X), FColumns);
  for Row := 0 to High(Result) do
  begin
    for C := 0 to FColumns - 1 do
      Result[Row][C] := X[C][Row];
    if FMetric = nmCosine then
    begin
      { all rows with the length 1, so that only their direction counts }
      Size := 0;
      for C := 0 to FColumns - 1 do
        Size := Size + Sqr(Result[Row][C]);
      { a row of zeros has no direction and stays as it is }
      if Size > 0 then
        for C := 0 to FColumns - 1 do
          Result[Row][C] := Result[Row][C] / Sqrt(Size);
    end;
  end;
end;

function TNeighborSearch.Grow(First, Last: Integer): Integer;
var
  C, I, J, Low_, High_, Middle, Best: Integer;
  Least, Most, Width, Value: Double;
  B: TBranch;

  procedure Swap(A, B: Integer);
  var
    Row: Integer;
  begin
    Row := FOrder[A];
    FOrder[A] := FOrder[B];
    FOrder[B] := Row;
  end;

begin
  { the number is taken before the branches below take theirs }
  Result := FBranchCount;
  Inc(FBranchCount);
  { room for more than one, so that the array rarely moves }
  if FBranchCount > Length(FBranches) then
    SetLength(FBranches, 2 * FBranchCount + 8);
  B := Default(TBranch);
  B.First := First;
  B.Last := Last;
  { no column: a leaf }
  B.Column := -1;
  Width := 0;
  { split by the column with the widest range of values }
  if Last - First >= cLeafRows then
    for C := 0 to FColumns - 1 do
    begin
      Least := FPoints[FOrder[First]][C];
      Most := Least;
      for I := First + 1 to Last do
      begin
        Value := FPoints[FOrder[I]][C];
        if Value < Least then
          Least := Value
        else if Value > Most then
          Most := Value;
      end;
      { when all rows are equal, no column has a width, and this is a leaf }
      if Most - Least > Width then
      begin
        Width := Most - Least;
        B.Column := C;
      end;
    end;
  if B.Column >= 0 then
  begin
    { the middle row by the widest column, the lower ones before it }
    Middle := (First + Last) div 2;
    Low_ := First;
    High_ := Last;
    { quickselect: only the part that holds the middle place is ordered
      further }
    while Low_ < High_ do
    begin
      Best := (Low_ + High_) div 2;
      Value := FPoints[FOrder[Best]][B.Column];
      I := Low_;
      J := High_;
      repeat
        while FPoints[FOrder[I]][B.Column] < Value do
          Inc(I);
        while FPoints[FOrder[J]][B.Column] > Value do
          Dec(J);
        if I <= J then
        begin
          Swap(I, J);
          Inc(I);
          Dec(J);
        end;
      until I > J;
      { the middle place lies in the lower part }
      if Middle <= J then
        High_ := J
      { or in the upper part }
      else if Middle >= I then
        Low_ := I
      { or between them, where all values are equal }
      else
        Break;
    end;
    { the lower half goes up to this value, equal ones may stand on both sides
      }
    B.Border := FPoints[FOrder[Middle]][B.Column];
    B.Left := Self.Grow(First, Middle);
    B.Right := Self.Grow(Middle + 1, Last);
  end;
  { only now, as the calls above may have moved the array }
  FBranches[Result] := B;
end;

{ what orders the rows as their distance does, but is faster }
function TNeighborSearch.RankOf(const A, B: TDoubleArray): Double;
var
  C: Integer;
begin
  Result := 0;
  { the square root of the Euclidean distance is left out: it keeps the order
    }
  case FMetric of
    nmEuclidean:
      for C := 0 to FColumns - 1 do
        Result := Result + Sqr(A[C] - B[C]);
    nmManhattan:
      for C := 0 to FColumns - 1 do
        Result := Result + Abs(A[C] - B[C]);
    nmChebyshev:
      for C := 0 to FColumns - 1 do
        Result := Max(Result, Abs(A[C] - B[C]));
    nmCosine:
    begin
      for C := 0 to FColumns - 1 do
        { the rows have the length 1, so this is the cosine of their angle }
        Result := Result + A[C] * B[C];
      { rounding can give a little less than 0 }
      Result := Max(0, 1 - Result);
    end;
  end;
end;

{ the least rank of a point that is so far away in one column }
function TNeighborSearch.PartOf(Difference: Double): Double;
begin
  if FMetric = nmEuclidean then
    Result := Sqr(Difference)
  else
    Result := Abs(Difference);
end;

{ from the rank to the distance itself }
function TNeighborSearch.Finished(Rank: Double): Double;
begin
  if FMetric = nmEuclidean then
    Result := Sqrt(Rank)
  else
    Result := Rank;
end;

{ Without: a row that does not count, or -1 }
procedure TNeighborSearch.Find(const Point: TDoubleArray;
  Count, Without: Integer; out Rows: TIntArray;
  out Distances: TDoubleArray);
var
  Used: Integer;
  { the results, for the inner routines }
  Best: TIntArray;
  Ranks: TDoubleArray;

  procedure Try_(Row: Integer);
  var
    Rank: Double;
    I: Integer;
  begin
    if Row = Without then
      Exit;
    Rank := RankOf(Point, FPoints[Row]);
    { the list is full: only a better row gets in, in the place of the last
      one }
    if Used = Count then
    begin
      I := Count - 1;
      { of rows at the same distance the first one wins }
      if (Rank > Ranks[I]) or ((Rank = Ranks[I]) and (Row > Best[I])) then
        Exit;
    end
    else
    begin
      I := Used;
      Inc(Used);
    end;
    { insertion into the sorted list }
    while (I > 0) and ((Ranks[I - 1] > Rank) or
      ((Ranks[I - 1] = Rank) and (Best[I - 1] > Row))) do
    begin
      Ranks[I] := Ranks[I - 1];
      Best[I] := Best[I - 1];
      Dec(I);
    end;
    Ranks[I] := Rank;
    Best[I] := Row;
  end;

  procedure Visit(Index: Integer);
  var
    I, Near, Far: Integer;
    Difference: Double;
  begin
    if FBranches[Index].Column < 0 then
    begin
      for I := FBranches[Index].First to FBranches[Index].Last do
        Try_(FOrder[I]);
      Exit;
    end;
    { on which side of the border the point lies, and how far from it }
    Difference := Point[FBranches[Index].Column] - FBranches[Index].Border;
    Near := FBranches[Index].Left;
    Far := FBranches[Index].Right;
    if Difference > 0 then
    begin
      Near := Far;
      Far := FBranches[Index].Left;
    end;
    { the near side first, as it soon gives a good last place to compare with
      }
    Visit(Near);
    { a row at the same distance may have a lower number }
    if (Used < Count) or (PartOf(Difference) <= Ranks[Count - 1]) then
      Visit(Far);
  end;

var
  I: Integer;
begin
  Used := 0;
  Best := nil;
  Ranks := nil;
  SetLength(Best, Count);
  SetLength(Ranks, Count);
  if FBranchCount > 0 then
    Visit(0)
  else
    { without a tree, every row is tried }
    for I := 0 to High(FPoints) do
      Try_(I);
  for I := 0 to Count - 1 do
    Ranks[I] := Finished(Ranks[I]);
  Rows := Best;
  Distances := Ranks;
end;

procedure TNeighborSearch.Nearest(const X: TMlMatrix; Count: Integer;
  out Rows: TRowLists; out Distances: TDistanceLists);
var
  Points: TDistanceLists;
  I: Integer;
begin
  { each point may find itself among the rows }
  CheckCount(Count, Length(FPoints));
  Points := Prepared(X);
  SetLength(Rows, Length(Points));
  SetLength(Distances, Length(Points));
  for I := 0 to High(Points) do
    Find(Points[I], Count, -1, Rows[I], Distances[I]);
end;

procedure TNeighborSearch.NearestOthers(Count: Integer; out Rows: TRowLists;
  out Distances: TDistanceLists);
var
  I: Integer;
begin
  { one less, as no row counts for itself }
  CheckCount(Count, High(FPoints));
  SetLength(Rows, Length(FPoints));
  SetLength(Distances, Length(FPoints));
  for I := 0 to High(FPoints) do
    Find(FPoints[I], Count, I, Rows[I], Distances[I]);
end;

function TNeighborSearch.Within(const X: TMlMatrix; Radius: Double):
  TRowLists;
var
  Points: TDistanceLists;
  I, Row, N: Integer;
begin
  Result := nil;
  Points := Prepared(X);
  SetLength(Result, Length(Points));
  for I := 0 to High(Points) do
  begin
    SetLength(Result[I], Length(FPoints));
    N := 0;
    for Row := 0 to High(FPoints) do
      { every row is compared, as the tree only looks for a fixed number }
      if Finished(RankOf(Points[I], FPoints[Row])) <= Radius then
      begin
        Result[I][N] := Row;
        Inc(N);
      end;
    SetLength(Result[I], N);
  end;
end;

function TNeighborSearch.RowCount: Integer;
begin
  Result := Length(FPoints);
end;

{ ---- weights }

{ how much each neighbour counts. One at the distance 0 is the same row: only
  such ones count then. }
function WeightsOf(const Distances: TDoubleArray; Kind: TNeighborWeights):
  TDoubleArray;
var
  I: Integer;
  Same: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(Distances));
  Same := False;
  for I := 0 to High(Distances) do
    Same := Same or (Distances[I] = 0);
  for I := 0 to High(Distances) do
    if Kind = kwUniform then
      Result[I] := 1
    else if Same then
      Result[I] := Ord(Distances[I] = 0)
    else
      Result[I] := 1 / Distances[I];
end;

{ ---- TKnnRegressor }

constructor TKnnRegressor.Create(ANeighbors: Integer);
begin
  inherited Create;
  Neighbors := ANeighbors;
end;

destructor TKnnRegressor.Destroy;
begin
  FSearch.Free;
  inherited Destroy;
end;

{ the weights W are checked but not used, as in scikit-learn }
procedure TKnnRegressor.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);
begin
  MachineLearning.CheckData(X, Y, W);
  FreeAndNil(FSearch);
  { to fit is only to store the rows; the work is done by Predict }
  FSearch := TNeighborSearch.Create(X, Metric);
  FY := Copy(Y);
end;

function TKnnRegressor.Predict(const X: TMlMatrix): TDoubleArray;
var
  Rows: TRowLists;
  Distances: TDistanceLists;
  Shares: TDoubleArray;
  I, K: Integer;
  Sum, Whole: Double;
begin
  Result := nil;
  if FSearch = nil then
    raise EMlError.Create('The model is not fitted');
  FSearch.Nearest(X, Neighbors, Rows, Distances);
  SetLength(Result, Length(Rows));
  for I := 0 to High(Rows) do
  begin
    Shares := WeightsOf(Distances[I], Weights);
    { the mean of the values of the neighbours by their weights }
    Sum := 0;
    Whole := 0;
    for K := 0 to High(Shares) do
    begin
      Sum := Sum + Shares[K] * FY[Rows[I][K]];
      Whole := Whole + Shares[K];
    end;
    Result[I] := Sum / Whole;
  end;
end;

function TKnnRegressor.Clone: TRegressor;
var
  Copy_: TKnnRegressor;
begin
  { the settings, but not the rows it has learnt }
  Copy_ := TKnnRegressor.Create(Neighbors);
  Copy_.Weights := Weights;
  Copy_.Metric := Metric;
  Result := Copy_;
end;

{ ---- TKnnClassifier }

constructor TKnnClassifier.Create(ANeighbors: Integer);
begin
  inherited Create;
  Neighbors := ANeighbors;
end;

destructor TKnnClassifier.Destroy;
begin
  FSearch.Free;
  inherited Destroy;
end;

procedure TKnnClassifier.Fit(const X: TMlMatrix; const Y: TIntArray);
var
  I, K: Integer;
begin
  if Length(Y) <> MachineLearning.MatrixRows(X) then
    raise EMlError.CreateFmt('X has %d rows, but Y has %d',
      [MachineLearning.MatrixRows(X), Length(Y)]);
  FreeAndNil(FSearch);
  FSearch := TNeighborSearch.Create(X, Metric);
  FClasses := nil;
  { the sorted list of the different classes }
  for I := 0 to High(Y) do
  begin
    K := Length(FClasses);
    while (K > 0) and (FClasses[K - 1] > Y[I]) do
      Dec(K);
    if (K = 0) or (FClasses[K - 1] <> Y[I]) then
      Insert(Y[I], FClasses, K);
  end;
  SetLength(FY, Length(Y));
  { each row gets the place of its class in that list }
  for I := 0 to High(Y) do
  begin
    K := 0;
    while FClasses[K] <> Y[I] do
      Inc(K);
    FY[I] := K;
  end;
end;

function TKnnClassifier.Probabilities(const X: TMlMatrix): TMlMatrix;
var
  Rows: TRowLists;
  Distances: TDistanceLists;
  Shares: TDoubleArray;
  I, K: Integer;
  Whole: Double;
begin
  Result := nil;
  if FSearch = nil then
    raise EMlError.Create('The model is not fitted');
  FSearch.Nearest(X, Neighbors, Rows, Distances);
  SetLength(Result, Length(FClasses), Length(Rows));
  for I := 0 to High(Rows) do
  begin
    Shares := WeightsOf(Distances[I], Weights);
    Whole := 0;
    for K := 0 to High(Shares) do
      Whole := Whole + Shares[K];
    { each neighbour gives its share to its own class }
    for K := 0 to High(Shares) do
      Result[FY[Rows[I][K]]][I] := Result[FY[Rows[I][K]]][I] +
        Shares[K] / Whole;
  end;
end;

function TKnnClassifier.Predict(const X: TMlMatrix): TIntArray;
var
  Shares: TMlMatrix;
  I, K, Best: Integer;
begin
  Result := nil;
  Shares := Probabilities(X);
  SetLength(Result, MachineLearning.MatrixRows(Shares));
  for I := 0 to High(Result) do
  begin
    Best := 0;
    for K := 1 to High(Shares) do
      { of equal shares the lower class wins }
      { sums of the same shares in another order are equal }
      if Shares[K][I] > Shares[Best][I] + 1E-12 then
        Best := K;
    Result[I] := FClasses[Best];
  end;
end;

{ ---- TKnnOutliers }

constructor TKnnOutliers.Create(AContamination: Double);
begin
  inherited Create;
  { as in PyOD }
  Neighbors := 5;
  Contamination := AContamination;
end;

destructor TKnnOutliers.Destroy;
begin
  FSearch.Free;
  inherited Destroy;
end;

function TKnnOutliers.ScoreOf(const Distances: TDoubleArray): Double;
var
  I: Integer;
begin
  case Score of
    { half of the neighbours are closer than this }
    ksMedian: Result := MachineLearning.Quantile(Distances, 0.5);
    ksMean:
    begin
      Result := 0;
      for I := 0 to High(Distances) do
        Result := Result + Distances[I];
      Result := Result / Length(Distances);
    end;
  else
    { the distance of the farthest of the neighbours }
    Result := Distances[High(Distances)];
  end;
end;

procedure TKnnOutliers.Fit(const X: TMlMatrix);
var
  Rows: TRowLists;
  Distances: TDistanceLists;
  I: Integer;
begin
  { at least half of the rows have to be normal }
  if not ((Contamination > 0) and (Contamination <= 0.5)) then
    raise EMlError.CreateFmt('contamination must be in (0, 0.5], got: %g',
      [Contamination]);
  FreeAndNil(FSearch);
  FSearch := TNeighborSearch.Create(X, Metric);
  { without the row itself, which would have the distance 0 }
  FSearch.NearestOthers(Neighbors, Rows, Distances);
  SetLength(FScores, Length(Rows));
  for I := 0 to High(Rows) do
    FScores[I] := ScoreOf(Distances[I]);
  { so many rows lie above it as the contamination says }
  FThreshold := MachineLearning.Quantile(FScores, 1 - Contamination);
  SetLength(FOutliers, Length(Rows));
  for I := 0 to High(Rows) do
    FOutliers[I] := Ord(FScores[I] > FThreshold);
end;

function TKnnOutliers.Decision(const X: TMlMatrix): TDoubleArray;
var
  Rows: TRowLists;
  Distances: TDistanceLists;
  I: Integer;
begin
  Result := nil;
  if FSearch = nil then
    raise EMlError.Create('The model is not fitted');
  { for new rows, where all the learnt ones count }
  FSearch.Nearest(X, Neighbors, Rows, Distances);
  SetLength(Result, Length(Rows));
  for I := 0 to High(Rows) do
    Result[I] := ScoreOf(Distances[I]);
end;

function TKnnOutliers.Predict(const X: TMlMatrix): TIntArray;
var
  Found: TDoubleArray;
  I: Integer;
begin
  Result := nil;
  Found := Decision(X);
  SetLength(Result, Length(Found));
  for I := 0 to High(Found) do
    Result[I] := Ord(Found[I] > FThreshold);
end;

{ ---- TKnnImputer }

constructor TKnnImputer.Create(ANeighbors: Integer);
begin
  inherited Create;
  Neighbors := ANeighbors;
end;

procedure TKnnImputer.Fit(const X: TMlMatrix);
var
  C, I, N: Integer;
begin
  if Neighbors < 1 then
    raise EMlError.CreateFmt('Expected n_neighbors > 0. Got %d',
      [Neighbors]);
  if MachineLearning.MatrixRows(X) = 0 then
    raise EMlError.Create('There are no rows to learn from');
  FX := nil;
  SetLength(FX, Length(X));
  SetLength(FMeans, Length(X));
  for C := 0 to High(X) do
  begin
    { the rows are kept, as the neighbours come from them }
    FX[C] := Copy(X[C]);
    FMeans[C] := 0;
    { the mean of a column stands in when there is no neighbour }
    N := 0;
    for I := 0 to High(X[C]) do
      if not Tables.TableIsNaN(X[C][I]) then
      begin
        FMeans[C] := FMeans[C] + X[C][I];
        Inc(N);
      end;
    if N > 0 then
      FMeans[C] := FMeans[C] / N
    else
      { a column without any value stays missing }
      FMeans[C] := Tables.TableNaN;
  end;
end;

function TKnnImputer.Transform(const X: TMlMatrix): TMlMatrix;
var
  Known, Has: array of array of Boolean;
  Distances, Near, Values, Shares: TDoubleArray;
  Row, C, I, K, Used, Both: Integer;
  Sum, Whole, D: Double;
  Any: Boolean;

begin
  Result := nil;
  Known := nil;
  Has := nil;
  Distances := nil;
  Near := nil;
  Values := nil;
  if FX = nil then
    raise EMlError.Create('The imputer is not fitted');
  if Length(X) <> Length(FX) then
    raise EMlError.CreateFmt('X has %d features, but the imputer was made' +
      ' for %d', [Length(X), Length(FX)]);
  SetLength(Result, Length(X));
  SetLength(Known, Length(X), Length(FX[0]));
  SetLength(Has, Length(X), MachineLearning.MatrixRows(X));
  for C := 0 to High(X) do
  begin
    Result[C] := Copy(X[C]);
    { which values the learnt rows have, and which the new ones }
    for I := 0 to High(Known[C]) do
      Known[C][I] := not Tables.TableIsNaN(FX[C][I]);
    for I := 0 to High(Has[C]) do
      Has[C][I] := not Tables.TableIsNaN(X[C][I]);
  end;
  SetLength(Distances, Length(FX[0]));
  SetLength(Near, Neighbors);
  SetLength(Values, Neighbors);
  for Row := 0 to MachineLearning.MatrixRows(X) - 1 do
  begin
    Any := False;
    for C := 0 to High(X) do
      Any := Any or not Has[C][Row];
    if not Any then
      { a complete row needs no neighbours }
      Continue;
    { -1: no column that both rows have }
    { the distance to each learnt row, by the columns that both have }
    for I := 0 to High(Distances) do
    begin
      Both := 0;
      Sum := 0;
      for C := 0 to High(X) do
        if Has[C][Row] and Known[C][I] then
        begin
          Sum := Sum + Sqr(X[C][Row] - FX[C][I]);
          Inc(Both);
        end;
      Distances[I] := -1;
      if Both > 0 then
        { scaled up, as if the other columns differed as much as these }
        Distances[I] := Sqrt(Sum * (Length(X) / Both));
    end;
    for C := 0 to High(X) do
    begin
      if Has[C][Row] then
        { each missing value looks for its own neighbours }
        Continue;
      Used := 0;
      for I := 0 to High(Distances) do
      begin
        D := Distances[I];
        { a neighbour must have a value in this very column }
        if (D < 0) or not Known[C][I] then
          Continue;
        if Used = Neighbors then
        begin
          { not closer than the last one of a full list }
          if D >= Near[Used - 1] then
            Continue;
          K := Used - 1;
        end
        else
        begin
          K := Used;
          Inc(Used);
        end;
        { insertion by the distance, the closest first }
        while (K > 0) and (Near[K - 1] > D) do
        begin
          Near[K] := Near[K - 1];
          Values[K] := Values[K - 1];
          Dec(K);
        end;
        Near[K] := D;
        Values[K] := FX[C][I];
      end;
      if Used = 0 then
      begin
        { no row with a distance has this column }
        Result[C][Row] := FMeans[C];
        Continue;
      end;
      Sum := 0;
      Whole := 0;
      Shares := WeightsOf(Copy(Near, 0, Used), Weights);
      for K := 0 to Used - 1 do
      begin
        Sum := Sum + Shares[K] * Values[K];
        Whole := Whole + Shares[K];
      end;
      Result[C][Row] := Sum / Whole;
    end;
  end;
end;

end.
