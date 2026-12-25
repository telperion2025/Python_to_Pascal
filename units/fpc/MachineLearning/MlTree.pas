unit MlTree;

{ MlTree - decision trees, random forests and isolation forests.

  The trees of scikit-learn 1.10 that the book on time series uses, as
  models of MachineLearning:

    TDecisionTree      DecisionTreeRegressor, or with RandomSplits
                       ExtraTreeRegressor
    TRandomForest      RandomForestRegressor
    TIsolationForest   IsolationForest: finds outliers

  The search for splits and the use of random numbers follow scikit-learn's
  sources (BSD licence, see LICENSE-scikit-learn.txt), so that the same Seed
  gives the same trees. The features are rounded to single precision, as
  they are there. A missing value goes to the side where it fits best;
  where the training rows had none, to the side with more rows.

  TTreeEnsemble is the common base of the forests here and of the gradient
  boosting in MlBoost: a list of trees whose values add up. MlInspect
  explains the forecasts of every TTreeEnsemble.

  Differences from scikit-learn:
    - Where two splits are equally good, or differ by rounding only, the
      other one may be taken.
    - The settings that are off by default are missing, except MaxDepth,
      MinSamplesSplit, MinSamplesLeaf, MinGain (min_impurity_decrease) and
      MaxFeatures.

  Not here: classification, the criteria other than the squared error,
  pruning, out-of-bag estimates, categorical splits (MlBoost has them).

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, NumpyRandom;

type
  { What a node does with NaN }
  TMissingRule = (mrLeft, mrRight, mrAsZero);

  TTreeNode = record
    Feature: Integer;          { -1: a leaf }
    Threshold: Double;         { values up to it go left }
    { If not nil, the feature is a category: the numbers in here go left }
    Categories: TIntArray;
    Missing: TMissingRule;
    Left, Right: Integer;      { nodes of the same tree }
    Value: Double;             { the forecast of a leaf }
    Cover: Double;             { the weight of the training rows in it }
    Count: Integer;            { how many rows these are }
    Impurity: Double;          { their mean squared deviation (MlTree) }
    Gain: Double;              { what the split has gained }
  end;
  { Node 0 is the root }
  TRegressionTree = array of TTreeNode;
  TRegressionTrees = array of TRegressionTree;

  { Forecast = Base + Factor * the sum of the leaves }
  TTreeEnsemble = class(TRegressor)
  protected
    FTrees: TRegressionTrees;
    FBase, FFactor: Double;
    FSingle: Boolean;          { features are rounded to single precision }
    FFeatureCount: Integer;
    procedure Clear;
  public
    { Raises EMlError unless the model is fitted to that many columns }
    procedure CheckFitted(const X: TMlMatrix);
    function Predict(const X: TMlMatrix): TDoubleArray; override;
    { The leaf of a tree that each row ends in }
    function Leaves(const X: TMlMatrix; Tree: Integer): TIntArray;
    property Trees: TRegressionTrees read FTrees;
    property Base: Double read FBase;
    property Factor: Double read FFactor;
    property SinglePrecision: Boolean read FSingle;
    property FeatureCount: Integer read FFeatureCount;
  end;

  TDecisionTree = class(TTreeEnsemble)
  public
    MaxDepth: Integer;         { 0: no limit }
    MinSamplesSplit: Integer;  { a node with fewer rows stays a leaf }
    MinSamplesLeaf: Integer;
    MinGain: Double;
    { The share of the features to look at in each node }
    MaxFeatures: Double;
    { Draw the threshold of each feature at random and take the best }
    RandomSplits: Boolean;
    Seed: UInt32;
    constructor Create(AMaxDepth: Integer = 0);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    { The share of each feature in the decrease of the squared error }
    function Importance: TDoubleArray; override;
    function Clone: TRegressor; override;
    { The tree as text, one line per node }
    function AsText(const Names: TStringArray = nil): string;
  end;

  TRandomForest = class(TTreeEnsemble)
  public
    TreeCount: Integer;
    MaxDepth: Integer;
    MinSamplesSplit: Integer;
    MinSamplesLeaf: Integer;
    MaxFeatures: Double;
    { Each tree gets as many rows as there are, drawn with replacement;
      False: each gets all }
    Bootstrap: Boolean;
    Seed: UInt32;
    constructor Create(ATreeCount: Integer = 100);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    { The mean of what the trees say }
    function Importance: TDoubleArray; override;
    function Clone: TRegressor; override;
  end;

  { An outlier is separated from the other rows by a few random splits }
  TIsolationForest = class
  private
    FForest: TTreeEnsemble;
    FLengths: array of TDoubleArray;
    FNormal, FOffset: Double;
  public
    TreeCount: Integer;
    MaxSamples: Integer;       { the rows for each tree, at most all }
    { The share of outliers to expect; 0: those with a score below -0.5 }
    Contamination: Double;
    Seed: UInt32;
    constructor Create(AContamination: Double = 0.0);
    destructor Destroy; override;
    procedure Fit(const X: TMlMatrix);
    { From -1, an outlier, to 0; ordinary rows are near -0.5 or above }
    function Scores(const X: TMlMatrix): TDoubleArray;
    { The score minus the offset: below 0 for an outlier }
    function Decision(const X: TMlMatrix): TDoubleArray;
    { 1 for an outlier, otherwise 0 }
    function Outliers(const X: TMlMatrix): TIntArray;
    property Offset: Double read FOffset;
  end;

{ The leaf that a row ends in }
function TreeLeaf(const Tree: TRegressionTree; const X: TMlMatrix;
  Row: Integer; SinglePrecision: Boolean): Integer;
{ True if a value goes to the left child }
function GoesLeft(const Node: TTreeNode; Value: Double): Boolean;

implementation

uses
  Math, MathX;

const
  cSmallestStep = 1e-7;        { closer values count as the same }
  cLargestRandom = 2147483647;
  cEpsilon = 2.220446049250313e-16;

type
  TSingles = array of Single;
  TSingleMatrix = array of TSingles;

  TGrowOptions = record
    MaxDepth, MinSamplesSplit, MinSamplesLeaf, MaxFeatures: Integer;
    MinGain: Double;
    RandomSplits: Boolean;
  end;

  TSplit = record
    Feature, Position: Integer;
    Threshold: Double;
    MissingLeft: Boolean;
    LeftImpurity, RightImpurity, Gain: Double;
  end;

  { A node that is waiting to be split }
  TPending = record
    First, Last: Integer;      { Last is behind the last row }
    Depth, Parent, Constants: Integer;
    IsLeft: Boolean;
    Impurity: Double;
  end;

  { Grows one tree }
  TGrower = class
  private
    FX: TSingleMatrix;
    FHasMissing: array of Boolean;
    FY, FW: TDoubleArray;
    FOptions: TGrowOptions;
    FRandom: UInt32;
    FRows: TIntArray;
    FValues: TSingles;
    FRowsHeld: TIntArray;
    FValuesHeld: TSingles;
    FFeatures, FConstants: TIntArray;
    FTotal: Double;            { the weight of all rows }
    { of the node at hand }
    FFirst, FLast, FMissing: Integer;
    FSum, FSquares, FWeight: Double;
    { of the split at hand }
    FSumLeft, FWeightLeft: Double;
    FPosition: Integer;
    function NextRandom: UInt32;
    function RandomBelow(Low, High: Integer): Integer;
    procedure StartNode(First, Last: Integer);
    procedure MoveTo(Position: Integer);
    function Promise: Double;
    function LoadSorted(Feature: Integer): Boolean;
    procedure MissingToTheLeft;
    procedure Partition(const Split: TSplit);
    procedure FinishSplit(var Split: TSplit; Impurity: Double);
    function PickFeature(var Unseen, Drawn, Found: Integer;
      Known: Integer): Integer;
    procedure BestSplit(var Constants: Integer; Impurity: Double;
      out Best: TSplit);
    procedure RandomSplit(var Constants: Integer; Impurity: Double;
      out Best: TSplit);
  public
    constructor Create(const X: TSingleMatrix; const Y: TDoubleArray;
      const Options: TGrowOptions);
    function Grow(const W: TDoubleArray; ASeed: UInt32): TRegressionTree;
  end;

{ ---- Trees as such ---- }

function GoesLeft(const Node: TTreeNode; Value: Double): Boolean;
var
  I, Category: Integer;
begin
  if Math.IsNan(Value) then
  begin
    { a missing value goes where the split says, or counts as 0 }
    if Node.Missing <> mrAsZero then
      Exit(Node.Missing = mrLeft);
    Value := 0.0;
  end;
  if Node.Categories = nil then
    { numbers up to the threshold go left }
    Exit(Value <= Node.Threshold);
  { with categories the listed ones go left, all others right }
  Result := False;
  { the range of an Integer, so that Trunc cannot fail; -0.5 counts as 0 }
  if (Value > -1.0) and (Value < 2147483647.0) then
  begin
    Category := Trunc(Value);
    for I := 0 to High(Node.Categories) do
      if Node.Categories[I] = Category then
        Exit(True);
  end;
end;

function TreeLeaf(const Tree: TRegressionTree; const X: TMlMatrix;
  Row: Integer; SinglePrecision: Boolean): Integer;
var
  Value: Double;
begin
  Result := 0;
  { a leaf has no feature }
  while Tree[Result].Feature >= 0 do
  begin
    Value := X[Tree[Result].Feature][Row];
    { the thresholds were found in single precision, so the comparison needs
      it, too }
    if SinglePrecision and not Math.IsNan(Value) then
      Value := Single(Value);
    if GoesLeft(Tree[Result], Value) then
      Result := Tree[Result].Left
    else
      Result := Tree[Result].Right;
  end;
end;

{ ---- TTreeEnsemble ---- }

procedure TTreeEnsemble.Clear;
begin
  FTrees := nil;
  FBase := 0.0;
  FFactor := 1.0;
end;

procedure TTreeEnsemble.CheckFitted(const X: TMlMatrix);  { entry point }
begin
  if FFeatureCount = 0 then
    raise EMlError.Create('the model is not fitted yet');
  if Length(X) <> FFeatureCount then
    raise EMlError.CreateFmt('the model was fitted to %d columns, not %d',
      [FFeatureCount, Length(X)]);
end;

function TTreeEnsemble.Predict(const X: TMlMatrix): TDoubleArray;
var
  I, T: Integer;
begin
  CheckFitted(X);
  Result := nil;
  SetLength(Result, Length(X[0]));
  for T := 0 to High(FTrees) do
    for I := 0 to High(Result) do
      { a forest and a boosted model both add up their trees }
      Result[I] := Result[I] +
        FTrees[T][TreeLeaf(FTrees[T], X, I, FSingle)].Value;
  for I := 0 to High(Result) do
    { a forest takes the mean by a factor of 1 / trees }
    Result[I] := FBase + FFactor * Result[I];
end;

function TTreeEnsemble.Leaves(const X: TMlMatrix; Tree: Integer): TIntArray;
var
  I: Integer;
begin
  CheckFitted(X);
  if (Tree < 0) or (Tree > High(FTrees)) then
    raise EMlError.CreateFmt('there is no tree %d', [Tree]);
  Result := nil;
  SetLength(Result, Length(X[0]));
  for I := 0 to High(Result) do
    Result[I] := TreeLeaf(FTrees[Tree], X, I, FSingle);
end;

{ ---- TGrower ---- }

constructor TGrower.Create(const X: TSingleMatrix; const Y: TDoubleArray;
  const Options: TGrowOptions);
var
  I, J: Integer;
begin
  inherited Create;
  FX := X;
  FY := Y;
  FOptions := Options;
  SetLength(FHasMissing, Length(X));
  { columns without missing values take a faster way }
  for J := 0 to High(X) do
    for I := 0 to High(X[J]) do
      if Math.IsNan(X[J][I]) then
      begin
        FHasMissing[J] := True;
        Break;
      end;
  SetLength(FValues, Length(Y));
  SetLength(FValuesHeld, Length(Y));
  SetLength(FRowsHeld, Length(Y));
end;

{ The generator that scikit-learn has for its trees }
function TGrower.NextRandom: UInt32;
begin
  { the generator would stay at 0 for ever }
  if FRandom = 0 then
    FRandom := 1;
  { xorshift: 13, 17 and 5 are the numbers of Marsaglia }
  FRandom := FRandom xor UInt32((UInt64(FRandom) shl 13) and $FFFFFFFF);
  FRandom := FRandom xor (FRandom shr 17);
  FRandom := FRandom xor UInt32((UInt64(FRandom) shl 5) and $FFFFFFFF);
  Result := FRandom and $7FFFFFFF;
end;

function TGrower.RandomBelow(Low, High: Integer): Integer;
begin
  Result := Low + Integer(NextRandom mod UInt32(High - Low));
end;

procedure TGrower.StartNode(First, Last: Integer);
var
  Weight, Value: Double;
  P, I: Integer;
begin
  FFirst := First;
  FLast := Last;
  FMissing := 0;
  FSum := 0.0;
  FSquares := 0.0;
  FWeight := 0.0;
  Weight := 1.0;
  for P := First to Last - 1 do
  begin
    I := FRows[P];
    if FW <> nil then
      Weight := FW[I];
    { the sums of the weights, of w y and of w y^2 are enough for every split
      }
    Value := Weight * FY[I];
    FSum := FSum + Value;
    FSquares := FSquares + Value * FY[I];
    FWeight := FWeight + Weight;
  end;
  { no row on the left yet }
  MoveTo(First);
end;

{ The rows before Position go left }
procedure TGrower.MoveTo(Position: Integer);
var
  Weight: Double;
  P, I: Integer;
begin
  { back to the start }
  if Position = FFirst then
  begin
    FPosition := FFirst;
    FSumLeft := 0.0;
    FWeightLeft := 0.0;
    Exit;
  end;
  Weight := 1.0;
  { go on from the last position, or come back from the end if that is shorter
    }
  if Position - FPosition <= FLast - Position then
    for P := FPosition to Position - 1 do
    begin
      I := FRows[P];
      if FW <> nil then
        Weight := FW[I];
      FSumLeft := FSumLeft + Weight * FY[I];
      FWeightLeft := FWeightLeft + Weight;
    end
  else
  begin
    { shorter from the other end }
    FSumLeft := FSum;
    FWeightLeft := FWeight;
    for P := FLast - 1 downto Position do
    begin
      I := FRows[P];
      if FW <> nil then
        Weight := FW[I];
      FSumLeft := FSumLeft - Weight * FY[I];
      FWeightLeft := FWeightLeft - Weight;
    end;
  end;
  FPosition := Position;
end;

{ The larger, the smaller the squared error of the two sides }
function TGrower.Promise: Double;
begin
  { the rest of the squared error is the same for all splits }
  Result := FSumLeft * FSumLeft / FWeightLeft +
    Sqr(FSum - FSumLeft) / (FWeight - FWeightLeft);
end;

procedure SortBoth(var Values: TSingles; var Rows: TIntArray;
  First, Last: Integer);
var
  Pivot, Value: Single;
  I, J, Row: Integer;
begin
  { small parts are left to the insertion sort below }
  while Last - First > 16 do
  begin
    { the middle one of three }
    I := (First + Last) div 2;
    if ((Values[I] < Values[First]) <> (Values[I] < Values[Last])) then
      Pivot := Values[I]
    else if ((Values[First] < Values[I]) <>
      (Values[First] < Values[Last])) then
      Pivot := Values[First]
    else
      Pivot := Values[Last];
    I := First;
    J := Last;
    repeat
      while Values[I] < Pivot do
        Inc(I);
      while Values[J] > Pivot do
        Dec(J);
      if I <= J then
      { the rows move along with their values }
      begin
        Value := Values[I];
        Values[I] := Values[J];
        Values[J] := Value;
        Row := Rows[I];
        Rows[I] := Rows[J];
        Rows[J] := Row;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    { the shorter part first, so that the calls do not go deep }
    if J - First < Last - I then
    begin
      SortBoth(Values, Rows, First, J);
      First := I;
    end
    else
    begin
      SortBoth(Values, Rows, I, Last);
      Last := J;
    end;
  end;
  for I := First + 1 to Last do
  begin
    Value := Values[I];
    Row := Rows[I];
    J := I - 1;
    { only a few steps, as the parts are nearly in order }
    while (J >= First) and (Values[J] > Value) do
    begin
      Values[J + 1] := Values[J];
      Rows[J + 1] := Rows[J];
      Dec(J);
    end;
    Values[J + 1] := Value;
    Rows[J + 1] := Row;
  end;
end;

{ Sorts the rows of the node by a feature, the missing values at the end.
  True if the feature is the same everywhere. }
function TGrower.LoadSorted(Feature: Integer): Boolean;
var
  P, Last, Held: Integer;
begin
  FMissing := 0;
  if FHasMissing[Feature] then
  begin
    { swap missing values to the end, where Last moves down }
    P := FFirst;
    Last := FLast - 1;
    while P <= Last do
    begin
      if Math.IsNan(FX[Feature][FRows[Last]]) then
      begin
        Inc(FMissing);
        { the value does not matter, but a NaN would disturb the comparisons }
        FValues[Last] := 0.0;
        Dec(Last);
        Continue;
      end;
      if Math.IsNan(FX[Feature][FRows[P]]) then
      begin
        Held := FRows[P];
        FRows[P] := FRows[Last];
        FRows[Last] := Held;
        Inc(FMissing);
        FValues[Last] := 0.0;
        Dec(Last);
      end;
      FValues[P] := FX[Feature][FRows[P]];
      Inc(P);
    end;
  end
  else
    for P := FFirst to FLast - 1 do
      FValues[P] := FX[Feature][FRows[P]];
  { nothing but missing values }
  if FMissing = FLast - FFirst then
    Exit(True);
  Last := FLast - FMissing - 1;
  SortBoth(FValues, FRows, FFirst, Last);
  { with missing values there still is a split: present against missing }
  Result := (FMissing = 0) and
    (FValues[Last] <= Single(FValues[FFirst] + cSmallestStep));
end;

procedure TGrower.MissingToTheLeft;
var
  P, N: Integer;
begin
  { the others are held, and the missing ones move before them }
  N := FLast - FFirst - FMissing;
  for P := 0 to N - 1 do
  begin
    FRowsHeld[P] := FRows[FFirst + P];
    FValuesHeld[P] := FValues[FFirst + P];
  end;
  for P := 0 to FMissing - 1 do
  begin
    FRows[FFirst + P] := FRows[FFirst + N + P];
    FValues[FFirst + P] := 0.0;
  end;
  for P := 0 to N - 1 do
  begin
    FRows[FFirst + FMissing + P] := FRowsHeld[P];
    FValues[FFirst + FMissing + P] := FValuesHeld[P];
  end;
end;

{ Puts the rows of the left side before Position, the others behind }
procedure TGrower.Partition(const Split: TSplit);
var
  Value: Single;
  P, Last, Held: Integer;
  Left: Boolean;
begin
  P := FFirst;
  Last := FLast;
  { rows for the right side move to the end }
  while P < Last do
  begin
    Value := FX[Split.Feature][FRows[P]];
    if Math.IsNan(Value) then
      Left := Split.MissingLeft
    else
      Left := Value <= Split.Threshold;
    if Left then
      Inc(P)
    else
    begin
      Dec(Last);
      Held := FRows[P];
      FRows[P] := FRows[Last];
      FRows[Last] := Held;
    end;
  end;
end;

{ What the chosen split gains }
procedure TGrower.FinishSplit(var Split: TSplit; Impurity: Double);
var
  Squares, Weight, WeightRight: Double;
  P, I: Integer;
begin
  Partition(Split);
  { the rows are in another order now, so start from the beginning }
  MoveTo(FFirst);
  MoveTo(Split.Position);
  Squares := 0.0;
  Weight := 1.0;
  for P := FFirst to Split.Position - 1 do
  begin
    I := FRows[P];
    if FW <> nil then
      Weight := FW[I];
    Squares := Squares + Weight * FY[I] * FY[I];
  end;
  WeightRight := FWeight - FWeightLeft;
  { the variance on each side: the mean of the squares less the square of the
    mean }
  Split.LeftImpurity := Squares / FWeightLeft - Sqr(FSumLeft / FWeightLeft);
  Split.RightImpurity := (FSquares - Squares) / WeightRight -
    Sqr((FSum - FSumLeft) / WeightRight);
  { the fall of the variance, weighted by the share of the rows in this node }
  Split.Gain := FWeight / FTotal * (Impurity -
    WeightRight / FWeight * Split.RightImpurity -
    FWeightLeft / FWeight * Split.LeftImpurity);
end;

{ Draws a feature that this node has not looked at. FFeatures holds, in
  this order: constant features that were drawn; constant features of the
  nodes above; constant features found here; features still to draw from;
  features that were looked at, from Unseen on. The result is -1 if a known
  constant feature was drawn, otherwise its place in FFeatures. }
function TGrower.PickFeature(var Unseen, Drawn, Found: Integer;
  Known: Integer): Integer;
var
  Held: Integer;
begin
  Result := RandomBelow(Drawn, Unseen - Found);
  { one of the features that were constant in a node above }
  if Result < Known then
  begin
    Held := FFeatures[Drawn];
    FFeatures[Drawn] := FFeatures[Result];
    FFeatures[Result] := Held;
    Inc(Drawn);
    Exit(-1);
  end;
  { skip those that were found constant in this node }
  Result := Result + Found;
end;

procedure Exchange(var A: TIntArray; I, J: Integer);
var
  Held: Integer;
begin
  Held := A[I];
  A[I] := A[J];
  A[J] := Held;
end;

function NoSplit: TSplit;
begin
  Result.Feature := 0;
  Result.Position := -1;
  Result.Threshold := 0.0;
  Result.MissingLeft := False;
  Result.LeftImpurity := 0.0;
  Result.RightImpurity := 0.0;
  Result.Gain := 0.0;
end;

procedure TGrower.BestSplit(var Constants: Integer; Impurity: Double;
  out Best: TSplit);
var
  Highest, Now, Middle: Double;
  Unseen, Visited, Found, Drawn, Known, Place, Feature, Side, P, Last,
    Before, Lefts, Rights: Integer;
  Counted: Boolean;
begin
  Best := NoSplit;
  Highest := -MathX.Inf;
  Known := Constants;
  Unseen := Length(FFeatures);
  Visited := 0;
  Found := 0;
  Drawn := 0;
  { look at more features than MaxFeatures if the others were constant }
  while (Unseen > Constants) and ((Visited < FOptions.MaxFeatures) or
    (Visited <= Found + Drawn)) do
  begin
    Inc(Visited);
    Place := PickFeature(Unseen, Drawn, Found, Known);
    if Place < 0 then
      Continue;
    Feature := FFeatures[Place];
    if LoadSorted(Feature) then
    begin
      { constant here, so constant in all nodes below as well }
      Exchange(FFeatures, Place, Constants);
      Inc(Found);
      Inc(Constants);
      Continue;
    end;
    { looked at, so it moves to the end of the list }
    Dec(Unseen);
    Exchange(FFeatures, Unseen, Place);
    { a second round only if there are missing values }
    Counted := FMissing > 0;
    for Side := 0 to Ord(Counted) do
    begin
      { first the missing values on the right, then on the left }
      if Side = 1 then
        MissingToTheLeft;
      MoveTo(FFirst);
      Last := FLast;
      if Side = 0 then
        { the missing ones lie behind Last on the right }
        Last := FLast - FMissing;
      P := FFirst;
      if Side = 1 then
        P := FFirst + FMissing;
      while True do
      begin
        { one split more for all present values against the missing ones }
        if (Side = 0) and (P = Last) then
          Break;
        Inc(P);
        { no split between values that count as the same }
        while (P < Last) and
          (FValues[P] <= Single(FValues[P - 1] + cSmallestStep)) do
          Inc(P);
        if P >= FLast then
          Break;
        Before := P - 1;
        Lefts := P - FFirst;
        Rights := FLast - P;
        { both sides need enough rows }
        if (Lefts < FOptions.MinSamplesLeaf) or
          (Rights < FOptions.MinSamplesLeaf) then
          Continue;
        MoveTo(P);
        { weights of 0 do not count as rows }
        if (FWeightLeft <= 0.0) or (FWeight - FWeightLeft <= 0.0) then
          Continue;
        Now := Promise;
        if Now > Highest then
        begin
          Highest := Now;
          Best.Feature := Feature;
          Best.Position := P;
          { this split separates only missing from present }
          if P = Last then
            Middle := MathX.Inf
          else
          begin
            { halves first, so that the sum cannot overflow }
            Middle := FValues[Before] / 2.0 + FValues[P] / 2.0;
            { rounding could move the threshold up to the right value, which
              would go left then }
            if Middle = FValues[P] then
              Middle := FValues[Before];
          end;
          Best.Threshold := Middle;
          if Counted then
            Best.MissingLeft := Side = 1
          else
            { without missing values here, later ones follow the larger side }
            Best.MissingLeft := Lefts > Rights;
        end;
      end;
    end;
  end;
  if Best.Position >= 0 then
    FinishSplit(Best, Impurity);
  { The nodes below know the constant features of this one }
  { the features of the nodes above go back to their places, and those found
    here are noted }
  for P := 0 to Known - 1 do
    FFeatures[P] := FConstants[P];
  for P := Known to Known + Found - 1 do
    FConstants[P] := FFeatures[P];
end;

procedure TGrower.RandomSplit(var Constants: Integer; Impurity: Double;
  out Best: TSplit);
var
  Trial: TSplit;
  Highest, Now, Low, High, Value: Double;
  Unseen, Visited, Found, Drawn, Known, Place, P: Integer;
  Seen: Boolean;
begin
  Best := NoSplit;
  Trial := NoSplit;
  Highest := -MathX.Inf;
  Known := Constants;
  Unseen := Length(FFeatures);
  Visited := 0;
  Found := 0;
  Drawn := 0;
  while (Unseen > Constants) and ((Visited < FOptions.MaxFeatures) or
    (Visited <= Found + Drawn)) do
  begin
    Inc(Visited);
    Place := PickFeature(Unseen, Drawn, Found, Known);
    if Place < 0 then
      Continue;
    Trial.Feature := FFeatures[Place];
    FMissing := 0;
    Seen := False;
    Low := 0.0;
    { the smallest and the largest value in the node }
    High := 0.0;
    for P := FFirst to FLast - 1 do
      if Math.IsNan(FX[Trial.Feature][FRows[P]]) then
        Inc(FMissing)
      else
      begin
        Value := FX[Trial.Feature][FRows[P]];
        if not Seen or (Value < Low) then
          Low := Value;
        if not Seen or (Value > High) then
          High := Value;
        Seen := True;
      end;
    { the feature is constant }
    if not Seen or ((FMissing = 0) and (High <= Single(Low +
      cSmallestStep))) then
    begin
      Exchange(FFeatures, Place, Constants);
      Inc(Found);
      Inc(Constants);
      Continue;
    end;
    Dec(Unseen);
    Exchange(FFeatures, Unseen, Place);
    Trial.MissingLeft := False;
    { missing values go to a random side }
    if FMissing > 0 then
      Trial.MissingLeft := RandomBelow(0, 2) = 1;
    { a random threshold instead of the best one }
    Trial.Threshold := (High - Low) * NextRandom / cLargestRandom + Low;
    { with the largest value as threshold nothing would go right }
    if Trial.Threshold = High then
      Trial.Threshold := Low;
    Partition(Trial);
    { count the rows of the left side }
    Trial.Position := FFirst;
    for P := FFirst to FLast - 1 do
      if Math.IsNan(FX[Trial.Feature][FRows[P]]) then
        Inc(Trial.Position, Ord(Trial.MissingLeft))
      else if FX[Trial.Feature][FRows[P]] <= Trial.Threshold then
        Inc(Trial.Position);
    if (Trial.Position - FFirst < Math.Max(1, FOptions.MinSamplesLeaf)) or
      (FLast - Trial.Position < Math.Max(1, FOptions.MinSamplesLeaf)) then
      Continue;
    MoveTo(FFirst);
    MoveTo(Trial.Position);
    Now := Promise;
    if Now > Highest then
    begin
      Highest := Now;
      if FMissing = 0 then
        { without missing values here, later ones follow the larger side }
        Trial.MissingLeft := Trial.Position - FFirst >
          FLast - Trial.Position;
      Best := Trial;
    end;
  end;
  if Best.Position >= 0 then
    FinishSplit(Best, Impurity);
  { as in BestSplit }
  for P := 0 to Known - 1 do
    FFeatures[P] := FConstants[P];
  for P := Known to Known + Found - 1 do
    FConstants[P] := FFeatures[P];
end;

function TGrower.Grow(const W: TDoubleArray; ASeed: UInt32): TRegressionTree;
var
  Random: TNumpyRandom;
  Waiting: array of TPending;
  Node: TPending;
  Split: TSplit;
  Top, Used, I, J, N: Integer;
  Leaf: Boolean;

  procedure Push(First, Last, Depth, Parent, Constants: Integer;
    IsLeft: Boolean; Impurity: Double);
  begin
    { a stack of nodes, which grows when it is full }
    if Top = Length(Waiting) then
      SetLength(Waiting, 2 * Top + 8);
    Waiting[Top].First := First;
    Waiting[Top].Last := Last;
    Waiting[Top].Depth := Depth;
    Waiting[Top].Parent := Parent;
    Waiting[Top].Constants := Constants;
    Waiting[Top].IsLeft := IsLeft;
    Waiting[Top].Impurity := Impurity;
    Inc(Top);
  end;

begin
  NumpyRandom.Seed(Random, ASeed);
  { scikit-learn draws the start of its own generator from numpy }
  FRandom := UInt32(NumpyRandom.RandInt(Random, 0, cLargestRandom));
  FW := W;
  FRows := nil;
  SetLength(FRows, Length(FY));
  N := 0;
  FTotal := 0.0;
  for I := 0 to High(FY) do
    { rows with a weight of 0 take no part }
    if (W = nil) or (W[I] <> 0.0) then
    begin
      FRows[N] := I;
      Inc(N);
      if W = nil then
        FTotal := FTotal + 1.0
      else
        FTotal := FTotal + W[I];
    end;
  if N = 0 then
    raise EMlError.Create('all weights are 0');
  SetLength(FFeatures, Length(FX));
  SetLength(FConstants, Length(FX));
  for J := 0 to High(FX) do
    FFeatures[J] := J;
  Result := nil;
  Used := 0;
  Waiting := nil;
  Top := 0;
  { the root: all rows, no parent }
  Push(0, N, 0, -1, 0, False, 0.0);
  { until no node is waiting }
  while Top > 0 do
  begin
    Dec(Top);
    Node := Waiting[Top];
    StartNode(Node.First, Node.Last);
    { the variance of the root; the others know theirs from the split }
    if Node.Parent < 0 then
      Node.Impurity := FSquares / FWeight - Sqr(FSum / FWeight);
    if Used = Length(Result) then
      SetLength(Result, 2 * Used + 7);
    { every node starts as a leaf }
    Result[Used].Feature := -1;
    Result[Used].Left := -1;
    Result[Used].Right := -1;
    Result[Used].Missing := mrRight;
    Result[Used].Value := FSum / FWeight;
    Result[Used].Cover := FWeight;
    Result[Used].Count := Node.Last - Node.First;
    Result[Used].Impurity := Node.Impurity;
    { tell the parent where its child is }
    if Node.Parent >= 0 then
      if Node.IsLeft then
        Result[Node.Parent].Left := Used
      else
        Result[Node.Parent].Right := Used;
    { deep enough, too few rows, or nothing left to explain }
    Leaf := ((FOptions.MaxDepth > 0) and (Node.Depth >= FOptions.MaxDepth))
      or (Node.Last - Node.First < FOptions.MinSamplesSplit)
      or (Node.Last - Node.First < 2 * FOptions.MinSamplesLeaf)
      or (Node.Impurity <= cEpsilon);
    if not Leaf then
    begin
      if FOptions.RandomSplits then
        RandomSplit(Node.Constants, Node.Impurity, Split)
      else
        BestSplit(Node.Constants, Node.Impurity, Split);
      Leaf := (Split.Position < 0) or
        (Split.Gain + cEpsilon < FOptions.MinGain);
    end;
    if not Leaf then
    begin
      Result[Used].Feature := Split.Feature;
      Result[Used].Threshold := Split.Threshold;
      Result[Used].Gain := Split.Gain;
      if Split.MissingLeft then
        Result[Used].Missing := mrLeft;
      { the right side first, so that the left one is taken next: the order of
        scikit-learn }
      Push(Split.Position, Node.Last, Node.Depth + 1, Used, Node.Constants,
        False, Split.RightImpurity);
      Push(Node.First, Split.Position, Node.Depth + 1, Used, Node.Constants,
        True, Split.LeftImpurity);
    end;
    Inc(Used);
  end;
  { cut the spare room off }
  SetLength(Result, Used);
end;

{ ---- Shared by the models ---- }

function ToSingles(const X: TMlMatrix): TSingleMatrix;
var
  I, J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
  begin
    SetLength(Result[J], Length(X[J]));
    { the trees of scikit-learn work with single precision }
    for I := 0 to High(X[J]) do
      if Math.IsNan(X[J][I]) then
        Result[J][I] := Math.NaN
      else if Abs(X[J][I]) <= 3.4028234e38 then
        Result[J][I] := X[J][I]
      else
        raise EMlError.CreateFmt('row %d of column %d is too large for ' +
          'single precision', [I, J]);
  end;
end;

function FeaturesToTry(Share: Double; Count: Integer): Integer;
begin
  if not ((Share > 0.0) and (Share <= 1.0)) then
    raise EMlError.Create('MaxFeatures must be above 0 and at most 1');
  { a share of the features, but at least one }
  Result := Math.Max(1, Trunc(Share * Count));
end;

procedure CheckTreeOptions(MaxDepth, MinSamplesSplit,
  MinSamplesLeaf: Integer);
begin
  if MaxDepth < 0 then
    raise EMlError.Create('MaxDepth must not be below 0');
  if MinSamplesSplit < 2 then
    raise EMlError.Create('MinSamplesSplit must be at least 2');
  if MinSamplesLeaf < 1 then
    raise EMlError.Create('MinSamplesLeaf must be at least 1');
end;

{ The decrease of the squared error by each feature, adding up to 1 }
function TreeImportance(const Tree: TRegressionTree;
  FeatureCount: Integer): TDoubleArray;
var
  Total: Double;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FeatureCount);
  Total := 0.0;
  for I := 0 to High(Tree) do
    if Tree[I].Feature >= 0 then
      { what the split takes from the squared error }
      Result[Tree[I].Feature] := Result[Tree[I].Feature] +
        Tree[I].Cover * Tree[I].Impurity -
        Tree[Tree[I].Left].Cover * Tree[Tree[I].Left].Impurity -
        Tree[Tree[I].Right].Cover * Tree[Tree[I].Right].Impurity;
  for I := 0 to High(Result) do
    Total := Total + Result[I];
  { a tree without splits has no importance }
  if Total > 0.0 then
    for I := 0 to High(Result) do
      Result[I] := Result[I] / Total;
end;

{ ---- TDecisionTree ---- }

constructor TDecisionTree.Create(AMaxDepth: Integer);
begin
  inherited Create;
  MaxDepth := AMaxDepth;
  MinSamplesSplit := 2;
  MinSamplesLeaf := 1;
  MaxFeatures := 1.0;
end;

procedure TDecisionTree.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  Options: TGrowOptions;
  Grower: TGrower;
begin
  MachineLearning.CheckData(X, Y, W);
  CheckTreeOptions(MaxDepth, MinSamplesSplit, MinSamplesLeaf);
  Options.MaxDepth := MaxDepth;
  Options.MinSamplesSplit := MinSamplesSplit;
  Options.MinSamplesLeaf := MinSamplesLeaf;
  Options.MaxFeatures := FeaturesToTry(MaxFeatures, Length(X));
  Options.MinGain := MinGain;
  Options.RandomSplits := RandomSplits;
  Clear;
  { single precision also for the forecasts }
  FSingle := True;
  FFeatureCount := Length(X);
  Grower := TGrower.Create(ToSingles(X), Y, Options);
  try
    SetLength(FTrees, 1);
    FTrees[0] := Grower.Grow(W, Seed);
  finally
    Grower.Free;
  end;
end;

function TDecisionTree.Importance: TDoubleArray;
begin
  if FTrees = nil then
    raise EMlError.Create('the model is not fitted yet');
  Result := TreeImportance(FTrees[0], FFeatureCount);
end;

function TDecisionTree.Clone: TRegressor;
var
  R: TDecisionTree;
begin
  R := TDecisionTree.Create(MaxDepth);
  R.MinSamplesSplit := MinSamplesSplit;
  R.MinSamplesLeaf := MinSamplesLeaf;
  R.MinGain := MinGain;
  R.MaxFeatures := MaxFeatures;
  R.RandomSplits := RandomSplits;
  R.Seed := Seed;
  Result := R;
end;

function TDecisionTree.AsText(const Names: TStringArray): string;
var
  Text: string;

  procedure Add(Index, Depth: Integer; const Condition: string);
  var
    Node: TTreeNode;
    Name, Limit, Line: string;
  begin
    Node := FTrees[0][Index];
    Line := StringOfChar(' ', 2 * Depth) + Condition;
    { a leaf: its value ends the line }
    if Node.Feature < 0 then
    begin
      Str(Node.Value: 0: 4, Limit);
      Text := Text + Line + Limit + LineEnding;
      Exit;
    end;
    { a node: its condition without the colon, then both sides deeper }
    if Condition <> '' then
      Text := Text + Copy(Line, 1, Length(Line) - 2) + LineEnding;
    if Length(Names) > Node.Feature then
      Name := Names[Node.Feature]
    else
      Name := 'feature ' + IntToStr(Node.Feature);
    { this split only separates missing values }
    if Math.IsInfinite(Node.Threshold) then
    begin
      Add(Node.Left, Depth + 1, Name + ' present: ');
      Add(Node.Right, Depth + 1, Name + ' missing: ');
      Exit;
    end;
    Str(Node.Threshold: 0: 4, Limit);
    Add(Node.Left, Depth + 1, Name + ' <= ' + Limit + ': ');
    Add(Node.Right, Depth + 1, Name + ' > ' + Limit + ': ');
  end;

begin
  if FTrees = nil then
    raise EMlError.Create('the model is not fitted yet');
  Text := '';
  { -1, so that the first split is not indented }
  Add(0, -1, '');
  Result := Text;
end;

{ ---- TRandomForest ---- }

constructor TRandomForest.Create(ATreeCount: Integer);
begin
  inherited Create;
  TreeCount := ATreeCount;
  { the defaults of scikit-learn }
  MinSamplesSplit := 2;
  MinSamplesLeaf := 1;
  MaxFeatures := 1.0;
  Bootstrap := True;
end;

procedure TRandomForest.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  Options: TGrowOptions;
  Grower: TGrower;
  Random, Drawing: TNumpyRandom;
  Seeds, Rows: TIntArray;
  Weights, Shares: TDoubleArray;
  Total: Double;
  T, I: Integer;
begin
  MachineLearning.CheckData(X, Y, W);
  CheckTreeOptions(MaxDepth, MinSamplesSplit, MinSamplesLeaf);
  if TreeCount < 1 then
    raise EMlError.Create('a forest needs at least one tree');
  Options.MaxDepth := MaxDepth;
  Options.MinSamplesSplit := MinSamplesSplit;
  Options.MinSamplesLeaf := MinSamplesLeaf;
  Options.MaxFeatures := FeaturesToTry(MaxFeatures, Length(X));
  Options.MinGain := 0.0;
  Options.RandomSplits := False;
  Shares := nil;
  if W <> nil then
  { shares that add up to 1, for the drawing }
  begin
    Total := Math.Sum(W);
    if not (Total > 0.0) then
      raise EMlError.Create('all weights are 0');
    SetLength(Shares, Length(W));
    for I := 0 to High(W) do
      Shares[I] := W[I] / Total;
  end;
  Clear;
  FSingle := True;
  FFeatureCount := Length(X);
  { the forecast is the mean of all trees }
  FFactor := 1.0 / TreeCount;
  NumpyRandom.Seed(Random, Seed);
  { each tree has its own seed }
  Seeds := NumpyRandom.RandInts(Random, 0, cLargestRandom, TreeCount);
  Grower := TGrower.Create(ToSingles(X), Y, Options);
  try
    SetLength(FTrees, TreeCount);
    for T := 0 to TreeCount - 1 do
    begin
      Weights := W;
      if Bootstrap then
      begin
        { draw as many rows as there are, some of them several times }
        NumpyRandom.Seed(Drawing, UInt32(Seeds[T]));
        if W = nil then
          Rows := NumpyRandom.RandInts(Drawing, 0, Length(Y), Length(Y))
        else
          Rows := NumpyRandom.ChoiceWeighted(Drawing, Shares, Length(Y));
        Weights := nil;
        SetLength(Weights, Length(Y));
        { a row that was drawn twice counts double }
        for I := 0 to High(Rows) do
          Weights[Rows[I]] := Weights[Rows[I]] + 1.0;
      end;
      FTrees[T] := Grower.Grow(Weights, UInt32(Seeds[T]));
    end;
  finally
    Grower.Free;
  end;
end;

function TRandomForest.Importance: TDoubleArray;
var
  Part: TDoubleArray;
  Total: Double;
  T, J: Integer;
begin
  if FTrees = nil then
    raise EMlError.Create('the model is not fitted yet');
  Result := nil;
  SetLength(Result, FFeatureCount);
  for T := 0 to High(FTrees) do
  begin
    Part := TreeImportance(FTrees[T], FFeatureCount);
    for J := 0 to High(Result) do
      Result[J] := Result[J] + Part[J];
  end;
  { the mean over all trees, again adding up to 1 }
  Total := Math.Sum(Result);
  if Total > 0.0 then
    for J := 0 to High(Result) do
      Result[J] := Result[J] / Total;
end;

function TRandomForest.Clone: TRegressor;
var
  R: TRandomForest;
begin
  R := TRandomForest.Create(TreeCount);
  R.MaxDepth := MaxDepth;
  R.MinSamplesSplit := MinSamplesSplit;
  R.MinSamplesLeaf := MinSamplesLeaf;
  R.MaxFeatures := MaxFeatures;
  R.Bootstrap := Bootstrap;
  R.Seed := Seed;
  Result := R;
end;

{ ---- TIsolationForest ---- }

type
  { A forest whose trees are set from outside }
  TPlainForest = class(TTreeEnsemble)
  public
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
  end;

procedure TPlainForest.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);
begin
  MachineLearning.CheckData(X, Y, W);
  Clear;
end;

function TPlainForest.Clone: TRegressor;
begin
  Result := TPlainForest.Create;
end;

{ The mean depth at which a search among Count values ends }
function MeanDepth(Count: Integer): Double;
const
  cEuler = 0.57721566490153286061;
begin
  if Count <= 1 then
    Result := 0.0
  else if Count = 2 then
    Result := 1.0
  else
    { the harmonic number, approximated by the logarithm }
    Result := 2.0 * (Ln(Count - 1.0) + cEuler) -
      2.0 * (Count - 1.0) / Count;
end;

constructor TIsolationForest.Create(AContamination: Double);
begin
  inherited Create;
  Contamination := AContamination;
  { the defaults of scikit-learn }
  TreeCount := 100;
  MaxSamples := 256;
end;

destructor TIsolationForest.Destroy;
begin
  FForest.Free;
  inherited Destroy;
end;

procedure TIsolationForest.Fit(const X: TMlMatrix);  { entry point }
var
  Options: TGrowOptions;
  Grower: TGrower;
  Random, Drawing: TNumpyRandom;
  Forest: TPlainForest;
  Seeds, Rows, Depths: TIntArray;
  Y, Weights: TDoubleArray;
  T, I, Count, Samples: Integer;
begin
  Count := MachineLearning.MatrixRows(X);
  if (TreeCount < 1) or (MaxSamples < 1) then
    raise EMlError.Create('TreeCount and MaxSamples must be at least 1');
  if not ((Contamination >= 0.0) and (Contamination <= 0.5)) then
    raise EMlError.Create('Contamination must lie between 0 and 0.5');
  { the trees split at random, so any target will do that differs from row to
    row }
  NumpyRandom.Seed(Random, Seed);
  Y := nil;
  SetLength(Y, Count);
  for I := 0 to Count - 1 do
    Y[I] := NumpyRandom.RandomSample(Random);
  MachineLearning.CheckData(X, Y, nil);
  Samples := Math.Min(MaxSamples, Count);
  { as deep as a balanced tree would be; outliers end up alone much earlier }
  Options.MaxDepth := 0;
  while (1 shl Options.MaxDepth) < Math.Max(Samples, 2) do
    Inc(Options.MaxDepth);
  Options.MinSamplesSplit := 2;
  Options.MinSamplesLeaf := 1;
  Options.MaxFeatures := 1;
  Options.MinGain := 0.0;
  Options.RandomSplits := True;
  Forest := TPlainForest.Create;
  { a second Fit replaces the first forest }
  FreeAndNil(FForest);
  FForest := Forest;
  Forest.FSingle := True;
  Forest.FFeatureCount := Length(X);
  { the same start again, as in scikit-learn }
  NumpyRandom.Seed(Random, Seed);
  Seeds := NumpyRandom.RandInts(Random, 0, cLargestRandom, TreeCount);
  SetLength(FLengths, TreeCount);
  Grower := TGrower.Create(ToSingles(X), Y, Options);
  try
    SetLength(Forest.FTrees, TreeCount);
    for T := 0 to TreeCount - 1 do
    begin
      NumpyRandom.Seed(Drawing, UInt32(Seeds[T]));
      { each tree sees only a small sample, without repetitions }
      Rows := NumpyRandom.SampleDistinct(Drawing, Count, Samples);
      Weights := nil;
      SetLength(Weights, Count);
      for I := 0 to High(Rows) do
        Weights[Rows[I]] := 1.0;
      NumpyRandom.Seed(Drawing, UInt32(Seeds[T]));
      Forest.FTrees[T] := Grower.Grow(Weights,
        UInt32(NumpyRandom.RandInt(Drawing, 0, cLargestRandom)));
      { how deep each node lies, children being behind their parents }
      Depths := nil;
      SetLength(Depths, Length(Forest.FTrees[T]));
      SetLength(FLengths[T], Length(Depths));
      for I := 0 to High(Depths) do
      begin
        { several rows in a leaf: add the depth that they would still need }
        FLengths[T][I] := Depths[I] + MeanDepth(Forest.FTrees[T][I].Count);
        if Forest.FTrees[T][I].Feature >= 0 then
        begin
          Depths[Forest.FTrees[T][I].Left] := Depths[I] + 1;
          Depths[Forest.FTrees[T][I].Right] := Depths[I] + 1;
        end;
      end;
    end;
  finally
    Grower.Free;
  end;
  FNormal := TreeCount * MeanDepth(Samples);
  { the usual limit; with Contamination this share of the rows lies below it }
  FOffset := -0.5;
  if Contamination > 0.0 then
    FOffset := MachineLearning.Quantile(Scores(X), Contamination);
end;

function TIsolationForest.Scores(const X: TMlMatrix): TDoubleArray;
  { entry point }
var
  Leaf: TIntArray;
  T, I: Integer;
begin
  if FForest = nil then
    raise EMlError.Create('the model is not fitted yet');
  FForest.CheckFitted(X);
  Result := nil;
  SetLength(Result, Length(X[0]));
  for T := 0 to High(FLengths) do
  begin
    Leaf := FForest.Leaves(X, T);
    for I := 0 to High(Result) do
      { the depths of all trees added up }
      Result[I] := Result[I] + FLengths[T][Leaf[I]];
  end;
  for I := 0 to High(Result) do
    if FNormal > 0.0 then
      { short ways give values near -1, long ones near 0 }
      Result[I] := -Exp(-Ln(2.0) * Result[I] / FNormal)
    else
      Result[I] := -0.5;
end;

function TIsolationForest.Decision(const X: TMlMatrix): TDoubleArray;
var
  I: Integer;
begin
  Result := Scores(X);
  for I := 0 to High(Result) do
    { below 0 is an outlier }
    Result[I] := Result[I] - FOffset;
end;

function TIsolationForest.Outliers(const X: TMlMatrix): TIntArray;
var
  Values: TDoubleArray;
  I: Integer;
begin
  Values := Decision(X);
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Ord(Values[I] < 0.0);
end;

end.
