unit MlCluster;

{ MlCluster - groups of similar rows, or of similar time series.

  What the book on time series uses to split many series into groups, each
  with a model of its own (chapter 10):

    TKMeans       k-means of scikit-learn 1.10, with its way of choosing the
                  first centres, so the same Seed gives the same groups
    TsneEmbed     t-SNE: puts rows with many features onto a plane so that
                  similar rows lie close together
    DtwDistance   dynamic time warping: how far two series are apart when
                  one of them may be stretched in time
    KMedoids      groups from distances alone, such as those of DtwDistance

  Written after the documented algorithms and checked against scikit-learn;
  no source is translated here.

  Differences from scikit-learn:
    - TsneEmbed computes all pairs (method='exact'), which takes a time
      that grows with the square of the number of rows. scikit-learn's
      default is an approximation for many thousands of rows.
    - t-SNE magnifies rounding errors. The picture has the same groups, not
      the same coordinates. JointProbabilities and the loss can be compared.

  The Window of DtwDistance is the largest difference of the two places, as
  in the literature. tslearn widens its radius by the difference of the
  lengths.

  Not here: HDBSCAN, which the book only names, clustering by the averages
  of warped series (tslearn), PCA as a model of its own.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, NumpyRandom;

type
  TKMeans = class
  private
    FCenters: TMlMatrix;
    FLabels: TIntArray;
    FInertia: Double;
    FIterations: Integer;
  public
    ClusterCount: Integer;
    Tries: Integer;            { n_init: the best of so many is taken }
    MaxIterations: Integer;
    Tolerance: Double;
    Seed: UInt32;
    constructor Create(AClusterCount: Integer = 8);
    procedure Fit(const X: TMlMatrix);
    { The nearest centre of each row }
    function Predict(const X: TMlMatrix): TIntArray;
    { Columns, with one row per cluster }
    property Centers: TMlMatrix read FCenters;
    property Labels: TIntArray read FLabels;
    { The sum of the squared distances to the centres }
    property Inertia: Double read FInertia;
    property Iterations: Integer read FIterations;
  end;

  TMetric = (
    meEuclidean,
    meCosine);         { 1 minus the cosine of the angle }

  TTsneOptions = record
    Perplexity: Double;        { how many neighbours a row has, about }
    Metric: TMetric;
    Iterations: Integer;
    LearningRate: Double;      { 0: from the number of rows }
    Exaggeration: Double;      { of the first 250 iterations }
    Dimensions: Integer;
    RandomStart: Boolean;      { False: start from the main directions }
    Seed: UInt32;
  end;

function TsneDefaults: TTsneOptions;
{ The columns of the new coordinates. Loss: the Kullback-Leibler divergence
  that is left. }
function TsneEmbed(const X: TMlMatrix; const Options: TTsneOptions;
  out Loss: Double): TMlMatrix;
{ How much t-SNE takes two rows for neighbours, from squared distances }
function JointProbabilities(const SquaredDistances: TMlMatrix;
  Perplexity: Double): TMlMatrix;

{ The distance of each row from each }
function PairDistances(const X: TMlMatrix;
  Metric: TMetric = meEuclidean): TMlMatrix;
{ The smallest root of the sum of squared differences when steps may be
  repeated. Window: how many steps apart two partners may be; -1: any. }
function DtwDistance(const A, B: TDoubleArray; Window: Integer = -1):
  Double;
{ The distances between all series }
function DtwDistances(const Series: TMlMatrix; Window: Integer = -1):
  TMlMatrix;
{ Groups around Count rows of the table of distances, such that the sum of
  the distances to them cannot be lowered by exchanging one of them. The
  result is the group of each row; Medoids are the rows in the middle. }
function KMedoids(const Distances: TMlMatrix; Count: Integer;
  out Medoids: TIntArray): TIntArray;

implementation

uses
  Math, MathX, StatsModels;

const
  cEpsilon = 2.220446049250313e-16;

{ ---- k-means ---- }

constructor TKMeans.Create(AClusterCount: Integer);
begin
  inherited Create;
  ClusterCount := AClusterCount;
  Tries := 1;
  MaxIterations := 300;
  Tolerance := 1e-4;
end;

function RowDistance(const X: TMlMatrix; Row: Integer;
  const Centers: TMlMatrix; Center: Integer): Double;
var
  J: Integer;
begin
  Result := 0.0;
  for J := 0 to High(X) do
    Result := Result + Sqr(X[J][Row] - Centers[J][Center]);
end;

function Nearest(const X: TMlMatrix; Row: Integer; const Centers: TMlMatrix;
  out Distance: Double): Integer;
var
  D: Double;
  C: Integer;
begin
  Result := 0;
  Distance := RowDistance(X, Row, Centers, 0);
  for C := 1 to High(Centers[0]) do
  begin
    D := RowDistance(X, Row, Centers, C);
    if D < Distance then
    begin
      Distance := D;
      Result := C;
    end;
  end;
end;

{ k-means++: the next centre is likely to be far from those before; the
  best of a few candidates is taken }
function FirstCenters(var R: TNumpyRandom; const X: TMlMatrix;
  Count: Integer): TMlMatrix;
var
  Even, Closest, Trial, Kept, Draws: TDoubleArray;
  Total, Best, Sum, Limit: Double;
  Rows, I, J, C, T, Trials, Candidate, Chosen: Integer;
begin
  Rows := Length(X[0]);
  Even := nil;
  SetLength(Even, Rows);
  for I := 0 to Rows - 1 do
    Even[I] := 1.0 / Rows;
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
    SetLength(Result[J], Count);
  Chosen := NumpyRandom.ChoiceWeighted(R, Even, 1)[0];
  for J := 0 to High(X) do
    Result[J][0] := X[J][Chosen];
  Closest := nil;
  SetLength(Closest, Rows);
  for I := 0 to Rows - 1 do
    Closest[I] := RowDistance(X, I, Result, 0);
  Trials := 2 + Trunc(Ln(Count));
  Draws := nil;
  SetLength(Draws, Trials);
  Kept := nil;
  for C := 1 to Count - 1 do
  begin
    Total := Math.Sum(Closest);
    for T := 0 to Trials - 1 do
      Draws[T] := NumpyRandom.RandomSample(R) * Total;
    Best := MathX.Inf;
    Chosen := 0;
    for T := 0 to Trials - 1 do
    begin
      Limit := Draws[T];
      Sum := 0.0;
      Candidate := Rows - 1;
      for I := 0 to Rows - 1 do
      begin
        Sum := Sum + Closest[I];
        if Sum >= Limit then
        begin
          Candidate := I;
          Break;
        end;
      end;
      for J := 0 to High(X) do
        Result[J][C] := X[J][Candidate];
      Trial := nil;
      SetLength(Trial, Rows);
      Sum := 0.0;
      for I := 0 to Rows - 1 do
      begin
        Trial[I] := Math.Min(Closest[I], RowDistance(X, I, Result, C));
        Sum := Sum + Trial[I];
      end;
      if Sum < Best then
      begin
        Best := Sum;
        Chosen := Candidate;
        Kept := Trial;
      end;
    end;
    Closest := Kept;
    for J := 0 to High(X) do
      Result[J][C] := X[J][Chosen];
  end;
end;

{ New centres: the means of their rows. An empty cluster gets the row that
  is farthest from its centre. }
function MeansOf(const X: TMlMatrix; const Labels: TIntArray;
  const Distances: TDoubleArray; Count: Integer): TMlMatrix;
var
  Sizes, Order: TIntArray;
  I, J, C, Last: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
    SetLength(Result[J], Count);
  Sizes := nil;
  SetLength(Sizes, Count);
  for I := 0 to High(Labels) do
  begin
    Inc(Sizes[Labels[I]]);
    for J := 0 to High(X) do
      Result[J][Labels[I]] := Result[J][Labels[I]] + X[J][I];
  end;
  Order := nil;
  Last := High(Labels);
  for C := 0 to Count - 1 do
    if Sizes[C] = 0 then
    begin
      if Order = nil then
        Order := StatsModels.StatsArgSort(Distances);
      I := Order[Last];
      Dec(Last);
      for J := 0 to High(X) do
      begin
        Result[J][C] := X[J][I];
        Result[J][Labels[I]] := Result[J][Labels[I]] - X[J][I];
      end;
      Inc(Sizes[C]);
      Dec(Sizes[Labels[I]]);
    end;
  for C := 0 to Count - 1 do
    if Sizes[C] > 0 then
      for J := 0 to High(X) do
        Result[J][C] := Result[J][C] / Sizes[C];
end;

{ The same groups under other numbers? }
function SameGroups(const A, B: TIntArray; Count: Integer): Boolean;
var
  Map: TIntArray;
  I: Integer;
begin
  Map := nil;
  SetLength(Map, Count);
  for I := 0 to High(Map) do
    Map[I] := -1;
  for I := 0 to High(A) do
    if Map[A[I]] = -1 then
      Map[A[I]] := B[I]
    else if Map[A[I]] <> B[I] then
      Exit(False);
  Result := True;
end;

procedure TKMeans.Fit(const X: TMlMatrix);  { entry point }
var
  R: TNumpyRandom;
  Centred, Middles, Fresh: TMlMatrix;
  Groups, Before: TIntArray;
  Distances, Means: TDoubleArray;
  Limit, Shift, Sum: Double;
  T, I, J, C, Round, Rows: Integer;
  Same: Boolean;
begin
  Rows := MachineLearning.MatrixRows(X);
  Distances := nil;
  SetLength(Distances, Rows);
  MachineLearning.CheckData(X, Distances, nil);
  MachineLearning.CheckNoMissing(X);
  if (ClusterCount < 1) or (ClusterCount > Rows) then
    raise EMlError.CreateFmt('%d clusters of %d rows', [ClusterCount, Rows]);
  if (Tries < 1) or (MaxIterations < 1) then
    raise EMlError.Create('Tries and MaxIterations must be at least 1');
  Means := nil;
  SetLength(Means, Length(X));
  Centred := nil;
  SetLength(Centred, Length(X));
  Limit := 0.0;
  for J := 0 to High(X) do
  begin
    Means[J] := StatsModels.StatsMean(X[J]);
    SetLength(Centred[J], Rows);
    for I := 0 to Rows - 1 do
    begin
      Centred[J][I] := X[J][I] - Means[J];
      Limit := Limit + Sqr(Centred[J][I]);
    end;
  end;
  Limit := Tolerance * Limit / Rows / Length(X);
  NumpyRandom.Seed(R, Seed);
  FLabels := nil;
  for T := 0 to Tries - 1 do
  begin
    Middles := FirstCenters(R, Centred, ClusterCount);
    Before := nil;
    Groups := nil;
    Same := False;
    Round := 0;
    while Round < MaxIterations do
    begin
      Inc(Round);
      Groups := nil;
      SetLength(Groups, Rows);
      for I := 0 to Rows - 1 do
        Groups[I] := Nearest(Centred, I, Middles, Distances[I]);
      Fresh := MeansOf(Centred, Groups, Distances, ClusterCount);
      Same := Before <> nil;
      if Same then
        for I := 0 to Rows - 1 do
          if Groups[I] <> Before[I] then
          begin
            Same := False;
            Break;
          end;
      Shift := 0.0;
      for J := 0 to High(X) do
        for C := 0 to ClusterCount - 1 do
          Shift := Shift + Sqr(Fresh[J][C] - Middles[J][C]);
      Middles := Fresh;
      if Same or (Shift <= Limit) then
        Break;
      Before := Groups;
    end;
    Sum := 0.0;
    for I := 0 to Rows - 1 do
    begin
      if not Same then
        Groups[I] := Nearest(Centred, I, Middles, Distances[I]);
      Sum := Sum + RowDistance(Centred, I, Middles, Groups[I]);
    end;
    if (FLabels = nil) or ((Sum < FInertia) and
      not SameGroups(Groups, FLabels, ClusterCount)) then
    begin
      FLabels := Groups;
      FCenters := Middles;
      FInertia := Sum;
      FIterations := Round;
    end;
  end;
  for J := 0 to High(X) do
    for C := 0 to ClusterCount - 1 do
      FCenters[J][C] := FCenters[J][C] + Means[J];
end;

function TKMeans.Predict(const X: TMlMatrix): TIntArray;  { entry point }
var
  Distance: Double;
  I: Integer;
begin
  if FCenters = nil then
    raise EMlError.Create('the model is not fitted yet');
  if Length(X) <> Length(FCenters) then
    raise EMlError.CreateFmt('the model was fitted to %d columns, not %d',
      [Length(FCenters), Length(X)]);
  MachineLearning.CheckNoMissing(X);
  Result := nil;
  SetLength(Result, Length(X[0]));
  for I := 0 to High(Result) do
    Result[I] := Nearest(X, I, FCenters, Distance);
end;

{ ---- Distances ---- }

function SquareOf(Size: Integer): TMlMatrix;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Size);
  for I := 0 to Size - 1 do
    SetLength(Result[I], Size);
end;

function PairDistances(const X: TMlMatrix; Metric: TMetric): TMlMatrix;
  { entry point }
var
  Lengths: TDoubleArray;
  Sum: Double;
  I, K, J, Rows: Integer;
begin
  Rows := MachineLearning.MatrixRows(X);
  Lengths := nil;
  SetLength(Lengths, Rows);
  MachineLearning.CheckData(X, Lengths, nil);
  MachineLearning.CheckNoMissing(X);
  Result := SquareOf(Rows);
  for I := 0 to Rows - 1 do
  begin
    Sum := 0.0;
    for J := 0 to High(X) do
      Sum := Sum + Sqr(X[J][I]);
    Lengths[I] := Sqrt(Sum);
  end;
  for I := 0 to Rows - 1 do
    for K := 0 to I - 1 do
    begin
      Sum := 0.0;
      if Metric = meEuclidean then
      begin
        for J := 0 to High(X) do
          Sum := Sum + Sqr(X[J][I] - X[J][K]);
        Sum := Sqrt(Sum);
      end
      else
      begin
        for J := 0 to High(X) do
          Sum := Sum + X[J][I] * X[J][K];
        if (Lengths[I] > 0.0) and (Lengths[K] > 0.0) then
          Sum := Sum / Lengths[I] / Lengths[K];
        Sum := Math.Min(2.0, Math.Max(0.0, 1.0 - Sum));
      end;
      Result[I][K] := Sum;
      Result[K][I] := Sum;
    end;
end;

function DtwDistance(const A, B: TDoubleArray; Window: Integer): Double;
  { entry point }
var
  Above, Row: TDoubleArray;
  Best: Double;
  I, J, First, Last: Integer;
begin
  if (Length(A) = 0) or (Length(B) = 0) then
    raise EMlError.Create('an empty series has no distance');
  if Window < 0 then
    Window := Length(A) + Length(B)
  else if Window < Abs(Length(A) - Length(B)) then
    raise EMlError.Create('the window is narrower than the difference of ' +
      'the lengths');
  Above := nil;
  SetLength(Above, Length(B) + 1);
  for J := 1 to Length(B) do
    Above[J] := MathX.Inf;
  for I := 1 to Length(A) do
  begin
    Row := nil;
    SetLength(Row, Length(B) + 1);
    for J := 0 to Length(B) do
      Row[J] := MathX.Inf;
    First := Math.Max(1, I - Window);
    Last := Math.Min(Length(B), I + Window);
    for J := First to Last do
    begin
      Best := Math.Min(Above[J - 1], Math.Min(Above[J], Row[J - 1]));
      Row[J] := Best + Sqr(A[I - 1] - B[J - 1]);
    end;
    Above := Row;
  end;
  Result := Sqrt(Above[Length(B)]);
end;

function DtwDistances(const Series: TMlMatrix; Window: Integer): TMlMatrix;
var
  I, J: Integer;
begin
  Result := SquareOf(Length(Series));
  for I := 0 to High(Series) do
    for J := 0 to I - 1 do
    begin
      Result[I][J] := DtwDistance(Series[I], Series[J], Window);
      Result[J][I] := Result[I][J];
    end;
end;

{ ---- Medoids ---- }

procedure CheckSquare(const D: TMlMatrix);
var
  I: Integer;
begin
  if Length(D) = 0 then
    raise EMlError.Create('there are no distances');
  for I := 0 to High(D) do
    if Length(D[I]) <> Length(D) then
      raise EMlError.Create('distances must have as many columns as rows');
end;

function CostOf(const D: TMlMatrix; const Medoids: TIntArray;
  Count: Integer): Double;
var
  Closest: Double;
  I, M: Integer;
begin
  Result := 0.0;
  for I := 0 to High(D) do
  begin
    Closest := D[I][Medoids[0]];
    for M := 1 to Count - 1 do
      Closest := Math.Min(Closest, D[I][Medoids[M]]);
    Result := Result + Closest;
  end;
end;

function KMedoids(const Distances: TMlMatrix; Count: Integer;
  out Medoids: TIntArray): TIntArray;  { entry point }
var
  Cost, Trial, Best: Double;
  M, I, K, Held, BestM, BestI: Integer;
  Used: array of Boolean;
begin
  CheckSquare(Distances);
  if (Count < 1) or (Count > Length(Distances)) then
    raise EMlError.CreateFmt('%d groups of %d rows',
      [Count, Length(Distances)]);
  Medoids := nil;
  SetLength(Medoids, Count);
  Used := nil;
  SetLength(Used, Length(Distances));
  Cost := MathX.Inf;
  { one after the other, each where it helps most }
  for M := 0 to Count - 1 do
  begin
    Best := MathX.Inf;
    BestI := 0;
    for I := 0 to High(Distances) do
      if not Used[I] then
      begin
        Medoids[M] := I;
        Trial := CostOf(Distances, Medoids, M + 1);
        if Trial < Best then
        begin
          Best := Trial;
          BestI := I;
        end;
      end;
    Medoids[M] := BestI;
    Used[BestI] := True;
    Cost := Best;
  end;
  { then exchange as long as that helps }
  repeat
    Best := Cost;
    BestM := -1;
    BestI := -1;
    for M := 0 to Count - 1 do
    begin
      Held := Medoids[M];
      for I := 0 to High(Distances) do
        if not Used[I] then
        begin
          Medoids[M] := I;
          Trial := CostOf(Distances, Medoids, Count);
          if Trial < Best * (1.0 - 1e-12) then
          begin
            Best := Trial;
            BestM := M;
            BestI := I;
          end;
        end;
      Medoids[M] := Held;
    end;
    if BestM >= 0 then
    begin
      Used[Medoids[BestM]] := False;
      Medoids[BestM] := BestI;
      Used[BestI] := True;
      Cost := Best;
    end;
  until BestM < 0;
  Result := nil;
  SetLength(Result, Length(Distances));
  for I := 0 to High(Distances) do
  begin
    K := 0;
    for M := 1 to Count - 1 do
      if Distances[I][Medoids[M]] < Distances[I][Medoids[K]] then
        K := M;
    Result[I] := K;
  end;
end;

{ ---- t-SNE ---- }

function TsneDefaults: TTsneOptions;
begin
  Result.Perplexity := 30.0;
  Result.Metric := meEuclidean;
  Result.Iterations := 1000;
  Result.LearningRate := 0.0;
  Result.Exaggeration := 12.0;
  Result.Dimensions := 2;
  Result.RandomStart := False;
  Result.Seed := 0;
end;

function JointProbabilities(const SquaredDistances: TMlMatrix;
  Perplexity: Double): TMlMatrix;  { entry point }
var
  Row: TDoubleArray;
  Narrow, Lowest, Highest, Sum, Mean, Excess, Wanted, Total: Double;
  I, J, Step, Size: Integer;
begin
  CheckSquare(SquaredDistances);
  Size := Length(SquaredDistances);
  if Size < 2 then
    raise EMlError.Create('there must be at least two rows');
  if not ((Perplexity > 0.0) and (Perplexity < Size)) then
    raise EMlError.Create('Perplexity must be above 0 and below the ' +
      'number of rows');
  Wanted := Ln(Perplexity);
  Result := SquareOf(Size);
  for I := 0 to Size - 1 do
  begin
    { how narrow the bell around row I must be to have that many
      neighbours in it }
    Row := Result[I];
    Lowest := 0.0;
    Highest := MathX.Inf;
    Narrow := 1.0;
    for Step := 1 to 100 do
    begin
      Sum := 0.0;
      for J := 0 to Size - 1 do
        if J <> I then
        begin
          Row[J] := Exp(-Math.Min(745.0, SquaredDistances[I][J] * Narrow));
          Sum := Sum + Row[J];
        end;
      if Sum = 0.0 then
        Sum := cEpsilon;
      Mean := 0.0;
      for J := 0 to Size - 1 do
      begin
        Row[J] := Row[J] / Sum;
        Mean := Mean + SquaredDistances[I][J] * Row[J];
      end;
      Excess := Ln(Sum) + Narrow * Mean - Wanted;
      if Abs(Excess) <= 1e-5 then
        Break;
      if Excess > 0.0 then
      begin
        Lowest := Narrow;
        if Math.IsInfinite(Highest) then
          Narrow := 2.0 * Narrow
        else
          Narrow := 0.5 * (Narrow + Highest);
      end
      else
      begin
        Highest := Narrow;
        Narrow := 0.5 * (Narrow + Lowest);
      end;
    end;
  end;
  Total := 0.0;
  for I := 0 to Size - 1 do
    for J := 0 to I - 1 do
    begin
      Result[I][J] := Result[I][J] + Result[J][I];
      Total := Total + 2.0 * Result[I][J];
    end;
  Total := Math.Max(Total, cEpsilon);
  for I := 0 to Size - 1 do
    for J := 0 to I - 1 do
    begin
      Result[I][J] := Math.Max(Result[I][J] / Total, cEpsilon);
      Result[J][I] := Result[I][J];
    end;
end;

{ The directions in which the rows spread most, by rotations that make the
  covariances vanish one after the other }
function MainDirections(const X: TMlMatrix; Count: Integer): TMlMatrix;
var
  A, V: TMlMatrix;
  Centred: TMlMatrix;
  Order: TIntArray;
  Spread: TDoubleArray;
  Mean, Off, Whole, Theta, T, C, S, P1, Q1: Double;
  Size, I, J, K, P, Q, Sweep, Largest: Integer;
begin
  Size := Length(X);
  Centred := SquareOf(0);
  SetLength(Centred, Size);
  for J := 0 to Size - 1 do
  begin
    Mean := StatsModels.StatsMean(X[J]);
    SetLength(Centred[J], Length(X[J]));
    for I := 0 to High(X[J]) do
      Centred[J][I] := X[J][I] - Mean;
  end;
  A := SquareOf(Size);
  V := SquareOf(Size);
  for P := 0 to Size - 1 do
  begin
    V[P][P] := 1.0;
    for Q := 0 to P do
    begin
      T := 0.0;
      for I := 0 to High(X[0]) do
        T := T + Centred[P][I] * Centred[Q][I];
      A[P][Q] := T;
      A[Q][P] := T;
    end;
  end;
  for Sweep := 1 to 60 do
  begin
    Off := 0.0;
    Whole := 0.0;
    for P := 0 to Size - 1 do
      for Q := 0 to Size - 1 do
      begin
        Whole := Whole + Sqr(A[P][Q]);
        if P <> Q then
          Off := Off + Sqr(A[P][Q]);
      end;
    if Off <= 1e-30 * Whole then
      Break;
    for P := 0 to Size - 2 do
      for Q := P + 1 to Size - 1 do
      begin
        if A[P][Q] = 0.0 then
          Continue;
        Theta := (A[Q][Q] - A[P][P]) / (2.0 * A[P][Q]);
        if Abs(Theta) > 1e150 then
          Continue;
        T := 1.0 / (Abs(Theta) + Sqrt(Theta * Theta + 1.0));
        if Theta < 0.0 then
          T := -T;
        C := 1.0 / Sqrt(T * T + 1.0);
        S := T * C;
        for K := 0 to Size - 1 do
        begin
          P1 := A[K][P];
          Q1 := A[K][Q];
          A[K][P] := C * P1 - S * Q1;
          A[K][Q] := S * P1 + C * Q1;
        end;
        for K := 0 to Size - 1 do
        begin
          P1 := A[P][K];
          Q1 := A[Q][K];
          A[P][K] := C * P1 - S * Q1;
          A[Q][K] := S * P1 + C * Q1;
          P1 := V[K][P];
          Q1 := V[K][Q];
          V[K][P] := C * P1 - S * Q1;
          V[K][Q] := S * P1 + C * Q1;
        end;
      end;
  end;
  Spread := nil;
  SetLength(Spread, Size);
  for P := 0 to Size - 1 do
    Spread[P] := -A[P][P];
  Order := StatsModels.StatsArgSort(Spread);
  Result := nil;
  SetLength(Result, Count);
  for K := 0 to Count - 1 do
  begin
    SetLength(Result[K], Length(X[0]));
    if K >= Size then
      Continue;
    Q := Order[K];
    Largest := 0;
    for P := 1 to Size - 1 do
      if Abs(V[P][Q]) > Abs(V[Largest][Q]) then
        Largest := P;
    S := 1.0;
    if V[Largest][Q] < 0.0 then
      S := -1.0;
    for I := 0 to High(X[0]) do
      for P := 0 to Size - 1 do
        Result[K][I] := Result[K][I] + S * V[P][Q] * Centred[P][I];
  end;
end;

{ The slope of the loss at the positions Z }
function Slopes(const P, Z: TMlMatrix; Enlarge: Double; out Loss: Double):
  TMlMatrix;
var
  Q: TMlMatrix;
  Power, Sum, D, Share, Pull, Freedom: Double;
  I, J, K, Rows: Integer;
begin
  Rows := Length(P);
  Freedom := Math.Max(1.0, Length(Z) - 1.0);
  Power := 0.5 * (Freedom + 1.0);
  Q := SquareOf(Rows);
  Sum := 0.0;
  for I := 1 to Rows - 1 do
    for J := 0 to I - 1 do
    begin
      D := 0.0;
      for K := 0 to High(Z) do
        D := D + Sqr(Z[K][I] - Z[K][J]);
      D := 1.0 / (1.0 + D / Freedom);
      if Power <> 1.0 then
        D := Math.Power(D, Power);
      Q[I][J] := D;
      Sum := Sum + 2.0 * D;
    end;
  Result := nil;
  SetLength(Result, Length(Z));
  for K := 0 to High(Z) do
    SetLength(Result[K], Rows);
  Loss := 0.0;
  for I := 1 to Rows - 1 do
    for J := 0 to I - 1 do
    begin
      Share := Math.Max(Q[I][J] / Sum, cEpsilon);
      Loss := Loss + 2.0 * Enlarge * P[I][J] *
        Ln(Enlarge * P[I][J] / Share);
      Pull := (Enlarge * P[I][J] - Share) * Q[I][J] *
        2.0 * (Freedom + 1.0) / Freedom;
      for K := 0 to High(Z) do
      begin
        D := Pull * (Z[K][I] - Z[K][J]);
        Result[K][I] := Result[K][I] + D;
        Result[K][J] := Result[K][J] - D;
      end;
    end;
end;

function TsneEmbed(const X: TMlMatrix; const Options: TTsneOptions;
  out Loss: Double): TMlMatrix;  { entry point }
const
  cFirstPhase = 250;
var
  R: TNumpyRandom;
  P, Slope, Step, Gain: TMlMatrix;
  Spread, Mean, Rate, Enlarge, Momentum, Best, Norm: Double;
  Round, BestRound, Patience, I, J, K, Rows: Integer;
begin
  if (Options.Iterations < cFirstPhase) or (Options.Dimensions < 1) then
    raise EMlError.CreateFmt('Iterations must be at least %d and ' +
      'Dimensions 1', [cFirstPhase]);
  P := PairDistances(X, Options.Metric);
  Rows := Length(P);
  for I := 0 to Rows - 1 do
    for J := 0 to Rows - 1 do
      P[I][J] := Sqr(P[I][J]);
  P := JointProbabilities(P, Options.Perplexity);
  Spread := 0.0;
  Result := nil;
  if not Options.RandomStart then
  begin
    Result := MainDirections(X, Options.Dimensions);
    Mean := StatsModels.StatsMean(Result[0]);
    for I := 0 to Rows - 1 do
      Spread := Spread + Sqr(Result[0][I] - Mean);
    Spread := Sqrt(Spread / Rows);
  end;
  if Spread < 1e-12 then
  begin
    NumpyRandom.Seed(R, Options.Seed);
    Result := nil;
    SetLength(Result, Options.Dimensions);
    for K := 0 to High(Result) do
      SetLength(Result[K], Rows);
    for I := 0 to Rows - 1 do
      for K := 0 to High(Result) do
        Result[K][I] := 1e-4 * NumpyRandom.StandardNormal(R);
  end
  else
    for K := 0 to High(Result) do
      for I := 0 to Rows - 1 do
        Result[K][I] := Result[K][I] / Spread * 1e-4;
  Rate := Options.LearningRate;
  if Rate <= 0.0 then
    Rate := Math.Max(Rows / Options.Exaggeration / 4.0, 50.0);
  Step := nil;
  Gain := nil;
  Enlarge := Options.Exaggeration;
  Momentum := 0.5;
  Patience := cFirstPhase;
  Best := MathX.Inf;
  BestRound := 0;
  Loss := 0.0;
  for Round := 0 to Options.Iterations - 1 do
  begin
    if (Round = 0) or (Round = cFirstPhase) then
    begin
      { the second phase starts afresh, without the exaggeration }
      SetLength(Step, Options.Dimensions);
      SetLength(Gain, Options.Dimensions);
      for K := 0 to High(Step) do
      begin
        SetLength(Step[K], Rows);
        SetLength(Gain[K], Rows);
        for I := 0 to Rows - 1 do
        begin
          Step[K][I] := 0.0;
          Gain[K][I] := 1.0;
        end;
      end;
      Best := MathX.Inf;
      BestRound := Round;
      if Round > 0 then
      begin
        Enlarge := 1.0;
        Momentum := 0.8;
        Patience := 300;
      end;
    end;
    Slope := Slopes(P, Result, Enlarge, Loss);
    Norm := 0.0;
    for K := 0 to High(Result) do
      for I := 0 to Rows - 1 do
      begin
        if Step[K][I] * Slope[K][I] < 0.0 then
          Gain[K][I] := Gain[K][I] + 0.2
        else
          Gain[K][I] := Math.Max(0.01, 0.8 * Gain[K][I]);
        Slope[K][I] := Slope[K][I] * Gain[K][I];
        Norm := Norm + Sqr(Slope[K][I]);
        Step[K][I] := Momentum * Step[K][I] - Rate * Slope[K][I];
        Result[K][I] := Result[K][I] + Step[K][I];
      end;
    if (Round + 1) mod 50 = 0 then
    begin
      if Loss < Best then
      begin
        Best := Loss;
        BestRound := Round;
      end
      else if (Round >= cFirstPhase) and (Round - BestRound > Patience) then
        Break;
      if (Round >= cFirstPhase) and (Sqrt(Norm) <= 1e-7) then
        Break;
    end;
  end;
end;

end.
