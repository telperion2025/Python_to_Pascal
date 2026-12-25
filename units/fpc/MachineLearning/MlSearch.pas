unit MlSearch;

{ MlSearch - looking for the best settings of a model.

  A TSearchSpace says what may vary and how:

    Space := MlSearch.TSearchSpace.Create;
    Space.AddInteger('leaves', 10, 100);
    Space.AddReal('rate', 0.01, 0.3, True);
    Space.AddChoice('objective', ['mae', 'mse']);

  Three ways of looking, as in the book on time series (chapter 10):

    Grid(Space)                 every combination (ParameterGrid)
    Draw(Space, Count, Seed)    some at random (ParameterSampler)
    TParzenStudy                each new trial is chosen after the results
                                of those before (TPESampler of Optuna)

  The first two give a list to go through. The third is asked and told:

    Study := MlSearch.TParzenStudy.Create(Space, 42);
    for I := 1 to 50 do
    begin
      Settings := Study.Ask;
      Model.LeafCount := Settings.AsInteger('leaves');
      ...
      Study.Tell(Settings, Loss);
    end;
    Settings := Study.Best;

  With the same seed the settings are those of scikit-learn 1.10 and of
  Optuna 5.1. The lowest result is the best; for a measure where higher is
  better, tell the negative value.

  Translated from: optuna 5.1.0 (samplers/_tpe), MIT licence, see
  LICENSE-optuna.txt; its truncated normal distribution stems from SciPy, see
  LICENSE-scipy.txt. The grid and the random draws are written after the
  documentation of scikit-learn.

  Differences:
    - Bounds are always included, as in Optuna. scipy.stats.randint(10, 100)
      of the book is AddInteger('x', 10, 99).
    - Optuna sorts equal values of earlier trials in an order that depends
      on the processor; here the order of the trials decides.

  Not here: parameters that exist only for some choices of others, stopping
  a trial early, several targets at once, storage of studies in databases.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, NumpyRandom;

type
  TParameterKind = (pkInteger, pkReal, pkChoice);

  TParameter = record
    Name: string;
    Kind: TParameterKind;
    Low, High: Double;
    Step: Double;              { 0: any real number }
    LogScale: Boolean;
    Choices: TStringArray;
  end;
  TParameters = array of TParameter;

  { One combination }
  TSettings = record
    Names: TStringArray;
    { The numbers; for a choice its index }
    Values: TDoubleArray;
    { The values as text }
    Texts: TStringArray;
    function IndexOf(const Name: string): Integer;
    function AsInteger(const Name: string): Integer;
    function AsReal(const Name: string): Double;
    function AsText(const Name: string): string;
    { name=value, name=value }
    function Describe: string;
  end;
  TSettingsArray = array of TSettings;

  TSearchSpace = class
  private
    FParameters: TParameters;
    procedure Add(const P: TParameter);
    function Sorted: TIntArray;
    function Combine(const Values: TDoubleArray): TSettings;
  public
    procedure AddInteger(const Name: string; Low, High: Integer;
      Step: Integer = 1; LogScale: Boolean = False);
    procedure AddReal(const Name: string; Low, High: Double;
      LogScale: Boolean = False);
    { The numbers Low, Low + Step and so on up to High }
    procedure AddSteps(const Name: string; Low, High, Step: Double);
    procedure AddChoice(const Name: string; const Choices: array of string);
    { A choice of numbers: AsReal and AsInteger give the number }
    procedure AddNumbers(const Name: string;
      const Numbers: array of Double);
    property Parameters: TParameters read FParameters;
  end;

  TKernels = record            { of one parameter: one per past trial, + 1 }
    Means, Widths: TDoubleArray;
    Shares: TMlMatrix;         { [choice][kernel] }
  end;
  TMixture = record
    Weights: TDoubleArray;
    Kernels: array of TKernels;
  end;

  TParzenStudy = class
  private
    FSpace: TSearchSpace;
    FOrder: TIntArray;
    FStart, FRandom: TNumpyRandom;
    FTrials: TSettingsArray;
    FResults: TDoubleArray;
    function StartValue(const P: TParameter): Double;
    function Mixture(const Rows: TIntArray): TMixture;
    function Candidates(const M: TMixture): TMlMatrix;
    function LogDensity(const M: TMixture; const X: TMlMatrix):
      TDoubleArray;
  public
    StartTrials: Integer;      { so many at random first }
    CandidateCount: Integer;
    { The space stays the caller's and must live as long as the study }
    constructor Create(ASpace: TSearchSpace; ASeed: UInt32 = 0);
    function Ask: TSettings;
    { Trials that Ask did not suggest may be told as well }
    procedure Tell(const Settings: TSettings; Value: Double);
    function Best: TSettings;
    function BestValue: Double;
    property Trials: TSettingsArray read FTrials;
    property Results: TDoubleArray read FResults;
  end;

{ Every combination. The names are taken in alphabetical order, and the last
  of them changes fastest. }
function Grid(Space: TSearchSpace): TSettingsArray;
{ Combinations drawn at random. If all parameters are lists of choices, no
  combination comes twice, and there are at most as many as exist. }
function Draw(Space: TSearchSpace; Count: Integer; ASeed: UInt32 = 0):
  TSettingsArray;

implementation

uses
  Math, MathX, StatsModels;

const
  cHalfLog2Pi = 0.91893853320467274178;

{ ---- TSettings ---- }

function TSettings.IndexOf(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = Name then
      Exit(I);
  raise EMlError.CreateFmt('there is no parameter %s', [Name]);
end;

function TSettings.AsReal(const Name: string): Double;
var
  Point: TFormatSettings;
  I: Integer;
begin
  I := IndexOf(Name);
  Point := DefaultFormatSettings;
  { the texts always have a point, whatever the country settings say }
  Point.DecimalSeparator := '.';
  if not TryStrToFloat(Texts[I], Result, Point) then
    raise EMlError.CreateFmt('%s is not a number but %s', [Name, Texts[I]]);
end;

function TSettings.AsInteger(const Name: string): Integer;
var
  Value: Double;
begin
  Value := AsReal(Name);
  if (Frac(Value) <> 0.0) or (Abs(Value) > MaxInt) then
    raise EMlError.CreateFmt('%s is not a whole number', [Name]);
  Result := Trunc(Value);
end;

function TSettings.AsText(const Name: string): string;
begin
  Result := Texts[IndexOf(Name)];
end;

function TSettings.Describe: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Names[I] + '=' + Texts[I];
  end;
end;

{ ---- TSearchSpace ---- }

{ The shortest text that reads back as the same number }
function NumberText(Value: Double): string;
var
  Point: TFormatSettings;
  Digits: Integer;
begin
  Point := DefaultFormatSettings;
  Point.DecimalSeparator := '.';
  { 6 digits are often enough, 17 always }
  for Digits := 6 to 17 do
  begin
    Result := FloatToStrF(Value, ffGeneral, Digits, 0, Point);
    if Double(StrToFloat(Result, Point)) = Value then
      Exit;
  end;
end;

procedure TSearchSpace.Add(const P: TParameter);
var
  I: Integer;
begin
  for I := 0 to High(FParameters) do
    if FParameters[I].Name = P.Name then
      raise EMlError.CreateFmt('there already is a parameter %s', [P.Name]);
  { the bounds of a list follow from its length }
  if P.Kind <> pkChoice then
  begin
    { also refuses NaN }
    if not (P.Low <= P.High) or Math.IsInfinite(P.Low) or
      Math.IsInfinite(P.High) then
      raise EMlError.CreateFmt('the bounds of %s are not in order',
        [P.Name]);
    if P.LogScale and not (P.Low > 0.0) then
      raise EMlError.CreateFmt('the logarithm needs %s to be above 0',
        [P.Name]);
  end;
  SetLength(FParameters, Length(FParameters) + 1);
  FParameters[High(FParameters)] := P;
end;

function NewParameter(const Name: string; Kind: TParameterKind;
  Low, High, Step: Double; LogScale: Boolean): TParameter;
begin
  Result.Name := Name;
  Result.Kind := Kind;
  Result.Low := Low;
  Result.High := High;
  Result.Step := Step;
  Result.LogScale := LogScale;
  Result.Choices := nil;
end;

procedure TSearchSpace.AddInteger(const Name: string; Low, High: Integer;
  Step: Integer; LogScale: Boolean);  { entry point }
begin
  if (Step < 1) or (LogScale and (Step <> 1)) then
    raise EMlError.Create('Step must be at least 1, and 1 on a ' +
      'logarithmic scale');
  { the last value that the steps reach }
  Add(NewParameter(Name, pkInteger, Low,
    High - (Int64(High) - Low) mod Step, Step, LogScale));
end;

procedure TSearchSpace.AddReal(const Name: string; Low, High: Double;
  LogScale: Boolean);  { entry point }
begin
  Add(NewParameter(Name, pkReal, Low, High, 0.0, LogScale));
end;

procedure TSearchSpace.AddSteps(const Name: string; Low, High, Step: Double);
  { entry point }
begin
  if not (Step > 0.0) or not (Low <= High) then
    raise EMlError.Create('Step must be above 0 and the bounds in order');
  { the same; 1e-9 forgives the rounding in the division }
  Add(NewParameter(Name, pkReal, Low,
    Low + Step * Int((High - Low) / Step + 1e-9), Step, False));
end;

procedure TSearchSpace.AddChoice(const Name: string;
  const Choices: array of string);  { entry point }
var
  P: TParameter;
  I: Integer;
begin
  if Length(Choices) = 0 then
    raise EMlError.CreateFmt('%s has nothing to choose from', [Name]);
  { a choice is stored as its number in the list }
  P := NewParameter(Name, pkChoice, 0.0, High(Choices), 1.0, False);
  SetLength(P.Choices, Length(Choices));
  for I := 0 to High(Choices) do
    P.Choices[I] := Choices[I];
  Add(P);
end;

procedure TSearchSpace.AddNumbers(const Name: string;
  const Numbers: array of Double);  { entry point }
var
  Texts: TStringArray;
  I: Integer;
begin
  Texts := nil;
  SetLength(Texts, Length(Numbers));
  for I := 0 to High(Numbers) do
    { numbers to choose from are choices as well, kept as texts }
    Texts[I] := NumberText(Numbers[I]);
  AddChoice(Name, Texts);
end;

{ The places of the parameters in the order of their names }
function TSearchSpace.Sorted: TIntArray;
var
  I, J, Held: Integer;
begin
  if FParameters = nil then
    raise EMlError.Create('there are no parameters');
  Result := nil;
  SetLength(Result, Length(FParameters));
  for I := 0 to High(Result) do
  { insertion sort, as there are only few parameters }
  begin
    Held := I;
    J := I - 1;
    while (J >= 0) and (CompareStr(FParameters[Result[J]].Name,
      FParameters[Held].Name) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Held;
  end;
end;

function TSearchSpace.Combine(const Values: TDoubleArray): TSettings;
var
  I: Integer;
begin
  Result := Default(TSettings);
  SetLength(Result.Names, Length(Values));
  SetLength(Result.Texts, Length(Values));
  { Values has the order of the parameters, not that of the names }
  Result.Values := Values;
  for I := 0 to High(Values) do
  begin
    Result.Names[I] := FParameters[I].Name;
    if FParameters[I].Kind = pkChoice then
      Result.Texts[I] := FParameters[I].Choices[Trunc(Values[I])]
    else
      Result.Texts[I] := NumberText(Values[I]);
  end;
end;

{ ---- Grid and random draws ---- }

function LevelCount(const P: TParameter): Int64;
begin
  { a step of 0 means any number }
  if P.Step = 0.0 then
    raise EMlError.CreateFmt('%s can be any number: a grid needs AddSteps ' +
      'or AddNumbers', [P.Name]);
  Result := Round((P.High - P.Low) / P.Step) + 1;
end;

function GridSize(Space: TSearchSpace): Int64;
var
  I: Integer;
begin
  Result := 1;
  { the product of all numbers of levels, watched for overflow }
  for I := 0 to High(Space.FParameters) do
  begin
    Result := Result * LevelCount(Space.FParameters[I]);
    if Result > MaxInt then
      raise EMlError.Create('the grid has too many combinations');
  end;
end;

function GridPoint(Space: TSearchSpace; const Order: TIntArray;
  Index: Int64): TSettings;
var
  Values: TDoubleArray;
  Levels: Int64;
  I, P: Integer;
begin
  Values := nil;
  SetLength(Values, Length(Order));
  { the index read as a number whose digits are the levels; the last name
    changes fastest }
  for I := High(Order) downto 0 do
  begin
    P := Order[I];
    Levels := LevelCount(Space.FParameters[P]);
    Values[P] := Space.FParameters[P].Low +
      (Index mod Levels) * Space.FParameters[P].Step;
    Index := Index div Levels;
  end;
  Result := Space.Combine(Values);
end;

function Grid(Space: TSearchSpace): TSettingsArray;  { entry point }
var
  Order: TIntArray;
  I: Integer;
begin
  Order := Space.Sorted;
  Result := nil;
  SetLength(Result, GridSize(Space));
  for I := 0 to High(Result) do
    Result[I] := GridPoint(Space, Order, I);
end;

function Draw(Space: TSearchSpace; Count: Integer; ASeed: UInt32):
  TSettingsArray;  { entry point }
var
  R: TNumpyRandom;
  Order, Chosen: TIntArray;
  Values: TDoubleArray;
  Q: Double;
  I, K: Integer;
  Lists: Boolean;
begin
  if Count < 0 then
    raise EMlError.Create('Count must not be negative');
  Order := Space.Sorted;
  NumpyRandom.Seed(R, ASeed);
  { with lists only, scikit-learn draws without repeating a combination }
  Lists := True;
  for I := 0 to High(Space.FParameters) do
    if Space.FParameters[I].Kind <> pkChoice then
      Lists := False;
  Result := nil;
  if Lists then
  begin
    { there cannot be more than the whole grid }
    Count := Math.Min(Int64(Count), GridSize(Space));
    Chosen := NumpyRandom.SampleDistinct(R, GridSize(Space), Count);
    SetLength(Result, Count);
    for I := 0 to Count - 1 do
      Result[I] := GridPoint(Space, Order, Chosen[I]);
    Exit;
  end;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    Values := nil;
    SetLength(Values, Length(Order));
    { the order of the names decides which parameter gets which random number
      }
    for K in Order do
      with Space.FParameters[K] do
        if (Step > 0.0) and not LogScale then
          Values[K] := Low + Step *
            NumpyRandom.RandInt(R, 0, LevelCount(Space.FParameters[K]))
        else
        begin
          Q := NumpyRandom.RandomSample(R);
          if not LogScale then
            Values[K] := Low + Q * (High - Low)
          else if Step = 0.0 then
            { evenly on the logarithmic scale }
            Values[K] := Exp(Ln(Low) + Q * (Ln(High) - Ln(Low)))
          else
            { whole numbers: half a step more at both ends, so that the limits
              are as likely as the others }
            Values[K] := Math.Min(High, Math.Max(Low, Round(Exp(
              Ln(Low - 0.5) + Q * (Ln(High + 0.5) - Ln(Low - 0.5))))));
        end;
    Result[I] := Space.Combine(Values);
  end;
end;

{ ---- Truncated normal distributions, in logarithms ---- }

{ Ln(1 - Exp(X)) for X below 0 }
function LogRest(X: Double): Double;
begin
  { nothing is left }
  if X >= 0.0 then
    Exit(-MathX.Inf);
  { Exp(X) is 0, and the logarithm of 1 is 0 }
  if X < -745.0 then
    Exit(0.0);
  { near 0 or far from it, each formula keeps its digits where the other one
    loses them }
  if X > -0.6931471805599453 then
    Result := Ln(-MathX.Expm1(X))
  else
    Result := MathX.Log1p(-Exp(X));
end;

{ The logarithm of the probability to be below A }
function LogBelow(A: Double): Double;
var
  Last, Sum, Numerator, Factor, Step: Double;
  I, Sign: Integer;
begin
  { nearly 1: Ln(1 - e) is about -e }
  if A > 6.0 then
    Exit(-StatsModels.NormCdf(-A));
  if A > -20.0 then
    Exit(Ln(StatsModels.NormCdf(A)));
  { far out: the series for the tail, whose terms have changing signs }
  Last := 0.0;
  Sum := 1.0;
  Numerator := 1.0;
  Factor := 1.0;
  Step := 1.0 / Sqr(A);
  Sign := 1;
  I := 0;
  while Abs(Last - Sum) > 2.220446049250313e-16 do
  begin
    Inc(I);
    Last := Sum;
    Sign := -Sign;
    Factor := Factor * Step;
    Numerator := Numerator * (2 * I - 1);
    Sum := Sum + Sign * Numerator * Factor;
  end;
  Result := -0.5 * Sqr(A) - Ln(-A) - cHalfLog2Pi + Ln(Sum);
end;

{ The logarithm of the probability to be between A and B }
function LogMass(A, B: Double): Double;
var
  Upper: Double;
begin
  { below the middle: a difference of two lower tails }
  if B <= 0.0 then
  begin
    Upper := LogBelow(B);
    Result := Upper + LogRest(LogBelow(A) - Upper);
  end
  { above it: the same with the upper tails, by symmetry }
  else if A > 0.0 then
  begin
    Upper := LogBelow(-A);
    Result := Upper + LogRest(LogBelow(-B) - Upper);
  end
  else
    { around the middle: all but both tails }
    Result := MathX.Log1p(-StatsModels.NormCdf(A) - StatsModels.NormCdf(-B));
end;

{ Ln(Exp(A) + Exp(B)) }
function LogSum(A, B: Double): Double;
var
  Larger, Gap: Double;
begin
  Larger := Math.Max(A, B);
  { the smaller one relative to the larger, so that nothing overflows }
  Gap := Math.Min(A, B) - Larger;
  if Gap < -745.0 then
    Exit(Larger);
  Result := Larger + MathX.Log1p(Exp(Gap));
end;

{ The X for which LogBelow(X) is Y }
function LogBelowInverse(Y: Double): Double;
const
  cRootOf3ByPi = 0.55132889542179204;
var
  Goal, Below, Move: Double;
  I: Integer;
  Flipped: Boolean;
begin
  { a probability of 1 }
  if Y >= 0.0 then
    Exit(MathX.Inf);
  { close to 1, work with the other tail and turn the sign at the end }
  Flipped := Y > -1e-2;
  Goal := Y;
  if Flipped then
    Goal := Ln(-MathX.Expm1(Y));
  { a first guess, for the tail and for the middle }
  if Goal < -5.0 then
    Result := -Sqrt(-2.0 * (Goal + cHalfLog2Pi))
  else
    Result := -cRootOf3ByPi * Ln(MathX.Expm1(-Goal));
  { Newton's method }
  for I := 1 to 100 do
  begin
    Below := LogBelow(Result);
    Move := (Below - Goal) * Exp(Below + 0.5 * Sqr(Result) + cHalfLog2Pi);
    Result := Result - Move;
    if Abs(Move) < 1e-8 * Abs(Result) then
      Break;
  end;
  if Flipped then
    Result := -Result;
end;

{ The value between A and B below which the share Q of the bell lies }
function TruncatedPpf(Q, A, B: Double): Double;
begin
  if Q <= 0.0 then
    Exit(A);
  { add the share to what lies below A; use the side on which the tail is
    small }
  if A < 0.0 then
    Result := LogBelowInverse(LogSum(LogBelow(A), Ln(Q) + LogMass(A, B)))
  else
    Result := -LogBelowInverse(LogSum(LogBelow(-B),
      MathX.Log1p(-Q) + LogMass(A, B)));
end;

{ ---- TParzenStudy ---- }

procedure RangeOf(const P: TParameter; out Low, High: Double);
begin
  { with steps, each value stands for the range of half a step on both sides }
  Low := P.Low - 0.5 * P.Step;
  High := P.High + 0.5 * P.Step;
  if P.LogScale then
  begin
    Low := Ln(Low);
    High := Ln(High);
  end;
end;

function ToStep(const P: TParameter; Value: Double): Double;
begin
  { back from the logarithm, to the nearest step, and into the bounds }
  if P.LogScale then
    Value := Exp(Value);
  if P.Step > 0.0 then
    Value := P.Low + Round((Value - P.Low) / P.Step) * P.Step;
  Result := Math.Min(P.High, Math.Max(P.Low, Value));
end;

constructor TParzenStudy.Create(ASpace: TSearchSpace; ASeed: UInt32);
begin
  inherited Create;
  FSpace := ASpace;
  FOrder := ASpace.Sorted;
  { two generators, one for the first trials and one for the candidates }
  NumpyRandom.Seed(FStart, ASeed);
  NumpyRandom.Seed(FRandom, ASeed);
  { the defaults of Optuna }
  StartTrials := 10;
  CandidateCount := 24;
end;

function TParzenStudy.StartValue(const P: TParameter): Double;
var
  Low, High, Q, Largest: Double;
  I: Integer;
begin
  if P.Kind = pkChoice then
  begin
    { the largest of several random numbers decides, as in Optuna }
    Result := 0.0;
    Largest := -1.0;
    for I := 0 to System.High(P.Choices) do
    begin
      Q := NumpyRandom.RandomSample(FStart);
      if Q > Largest then
      begin
        Largest := Q;
        Result := I;
      end;
    end;
    Exit;
  end;
  { there is nothing to choose }
  if P.Low = P.High then
    Exit(P.Low);
  { evenly over the range, on the logarithmic scale if that is wanted }
  RangeOf(P, Low, High);
  Result := ToStep(P, NumpyRandom.Uniform(FStart, Low, High));
end;

{ Bells around the values of these trials, and a wide one over everything }
function TParzenStudy.Mixture(const Rows: TIntArray): TMixture;
var
  P: TParameter;
  Means, Widths: TDoubleArray;
  Order: TIntArray;
  Low, High, Total, Left, Right, Narrowest: Double;
  Count, D, I, C, K: Integer;
begin
  Count := Length(Rows);
  Result := Default(TMixture);
  SetLength(Result.Weights, Count + 1);
  { The last 25 count fully, older ones less and less }
  Total := 1.0;
  for I := 0 to Count - 1 do
  begin
    Result.Weights[I] := 1.0;
    if I < Count - 25 then
      if Count - 25 = 1 then
        Result.Weights[I] := 1.0 / Count
      else
        Result.Weights[I] := 1.0 / Count +
          I * ((1.0 - 1.0 / Count) / (Count - 26));
    Total := Total + Result.Weights[I];
  end;
  { the last bell covers the whole range, so that nothing is impossible }
  Result.Weights[Count] := 1.0;
  for I := 0 to Count do
    Result.Weights[I] := Result.Weights[I] / Total;
  SetLength(Result.Kernels, Length(FOrder));
  for D := 0 to System.High(FOrder) do
  begin
    P := FSpace.FParameters[FOrder[D]];
    if P.Kind = pkChoice then
    { each trial favours its own choice, but leaves something for the others }
    begin
      SetLength(Result.Kernels[D].Shares, Length(P.Choices));
      Total := 1.0 + Length(P.Choices) / (Count + 1.0);
      for C := 0 to System.High(P.Choices) do
      begin
        SetLength(Result.Kernels[D].Shares[C], Count + 1);
        for I := 0 to Count - 1 do
          { the same small share for every choice }
          Result.Kernels[D].Shares[C][I] := 1.0 / (Count + 1.0) / Total;
        Result.Kernels[D].Shares[C][Count] := 1.0 / Length(P.Choices);
      end;
      for I := 0 to Count - 1 do
      begin
        { and much more for the one that was taken }
        C := Trunc(FTrials[Rows[I]].Values[FOrder[D]]);
        Result.Kernels[D].Shares[C][I] :=
          (1.0 / (Count + 1.0) + 1.0) / Total;
      end;
      Continue;
    end;
    RangeOf(P, Low, High);
    Means := nil;
    Widths := nil;
    SetLength(Means, Count);
    for I := 0 to Count - 1 do
    begin
      Means[I] := FTrials[Rows[I]].Values[FOrder[D]];
      if P.LogScale then
        Means[I] := Ln(Means[I]);
    end;
    Order := StatsModels.StatsArgSort(Means);
    SetLength(Means, Count + 1);
    SetLength(Widths, Count + 1);
    { no bell may become too narrow, or the search would stick to one place }
    Narrowest := (High - Low) / Math.Min(100.0, Count + 2.0);
    for I := 0 to Count - 1 do
    begin
      K := Order[I];
      { as wide as the larger distance to its neighbours }
      if I > 0 then
        Left := Means[K] - Means[Order[I - 1]]
      else
        Left := Means[K] - Low;
      if I < Count - 1 then
        Right := Means[Order[I + 1]] - Means[K]
      else
        Right := High - Means[K];
      { at the ends only the neighbour counts, not the bound }
      if Count >= 2 then
        if I = 0 then
          Left := 0.0
        else if I = Count - 1 then
          Right := 0.0;
      { kept between the narrowest and the whole range }
      Widths[K] := Math.Min(High - Low,
        Math.Max(Narrowest, Math.Max(Left, Right)));
    end;
    { the wide bell in the middle }
    Means[Count] := 0.5 * (Low + High);
    Widths[Count] := High - Low;
    Result.Kernels[D].Means := Means;
    Result.Kernels[D].Widths := Widths;
  end;
end;

{ Columns in the order of the names }
function TParzenStudy.Candidates(const M: TMixture): TMlMatrix;
var
  Active: TIntArray;
  P: TParameter;
  Low, High, Q, Sum, Mean, Width: Double;
  D, I, C: Integer;
begin
  { first draw for each candidate which bell it comes from }
  Active := NumpyRandom.ChoiceWeighted(FRandom, M.Weights, CandidateCount);
  Result := nil;
  SetLength(Result, Length(FOrder));
  for D := 0 to System.High(FOrder) do
    SetLength(Result[D], CandidateCount);
  { all choices before all numbers, as in Optuna, or the random numbers would
    not agree }
  for D := 0 to System.High(FOrder) do
  begin
    P := FSpace.FParameters[FOrder[D]];
    if P.Kind = pkChoice then
      for I := 0 to CandidateCount - 1 do
      begin
        Q := NumpyRandom.RandomSample(FRandom);
        { count the sums that lie below the random number }
        Sum := 0.0;
        for C := 0 to System.High(P.Choices) - 1 do
        begin
          Sum := Sum + M.Kernels[D].Shares[C][Active[I]];
          if Sum < Q then
            Result[D][I] := Result[D][I] + 1.0;
        end;
      end;
  end;
  for D := 0 to System.High(FOrder) do
  begin
    P := FSpace.FParameters[FOrder[D]];
    if P.Kind = pkChoice then
      Continue;
    RangeOf(P, Low, High);
    for I := 0 to CandidateCount - 1 do
    begin
      { a random number within the bell, cut off at the bounds }
      Q := NumpyRandom.RandomSample(FRandom);
      Mean := M.Kernels[D].Means[Active[I]];
      Width := M.Kernels[D].Widths[Active[I]];
      if High > Low then
        Q := TruncatedPpf(Q, (Low - Mean) / Width, (High - Mean) / Width) *
          Width + Mean
      else
        Q := Low;
      Result[D][I] := ToStep(P, Q);
    end;
  end;
end;

function TParzenStudy.LogDensity(const M: TMixture; const X: TMlMatrix):
  TDoubleArray;
var
  P: TParameter;
  Terms: TDoubleArray;
  Whole: TMlMatrix;
  Low, High, Mean, Width, Left, Right, Value, Largest, Sum: Double;
  D, I, K: Integer;
begin
  { how much of each bell lies within the bounds }
  Whole := nil;
  SetLength(Whole, Length(FOrder));
  for D := 0 to System.High(FOrder) do
  begin
    P := FSpace.FParameters[FOrder[D]];
    if (P.Kind = pkChoice) or (P.Low = P.High) then
      Continue;
    RangeOf(P, Low, High);
    SetLength(Whole[D], Length(M.Weights));
    for K := 0 to System.High(M.Weights) do
      Whole[D][K] := LogMass(
        (Low - M.Kernels[D].Means[K]) / M.Kernels[D].Widths[K],
        (High - M.Kernels[D].Means[K]) / M.Kernels[D].Widths[K]);
  end;
  Result := nil;
  SetLength(Result, Length(X[0]));
  Terms := nil;
  SetLength(Terms, Length(M.Weights));
  for I := 0 to System.High(Result) do
  begin
    Largest := -MathX.Inf;
    for K := 0 to System.High(Terms) do
    begin
      { the logarithm of a product: the terms of all parameters are added }
      Terms[K] := Ln(M.Weights[K]);
      for D := 0 to System.High(FOrder) do
      begin
        P := FSpace.FParameters[FOrder[D]];
        if P.Kind = pkChoice then
        begin
          Terms[K] := Terms[K] +
            Ln(M.Kernels[D].Shares[Trunc(X[D][I])][K]);
          Continue;
        end;
        if P.Low = P.High then
          Continue;
        Mean := M.Kernels[D].Means[K];
        Width := M.Kernels[D].Widths[K];
        Left := X[D][I] - 0.5 * P.Step;
        Right := X[D][I] + 0.5 * P.Step;
        if P.LogScale then
        begin
          Left := Ln(Left);
          Right := Ln(Right);
        end;
        { with steps a probability for the range, otherwise the density }
        if P.Step > 0.0 then
          Value := LogMass((Left - Mean) / Width, (Right - Mean) / Width)
        else
          Value := -0.5 * Sqr((Left - Mean) / Width) - cHalfLog2Pi -
            Ln(Width);
        { divided by what lies within the bounds }
        Terms[K] := Terms[K] + Value - Whole[D][K];
      end;
      Largest := Math.Max(Largest, Terms[K]);
    end;
    Sum := 0.0;
    for K := 0 to System.High(Terms) do
      { relative to the largest term, so that not all of them become 0 }
      Sum := Sum + Exp(Math.Max(-745.0, Terms[K] - Largest));
    Result[I] := Ln(Sum) + Largest;
  end;
end;

function TParzenStudy.Ask: TSettings;  { entry point }
var
  Values, Good, Bad: TDoubleArray;
  Order, GoodRows, BadRows: TIntArray;
  X: TMlMatrix;
  Below: TMixture;
  IsGood: array of Boolean;
  Count, Chosen, I, D: Integer;
begin
  Values := nil;
  SetLength(Values, Length(FOrder));
  { at the start there is nothing to learn from, so draw at random }
  if (Length(FTrials) < StartTrials) or (FTrials = nil) then
  begin
    for I := 0 to High(Values) do
      Values[I] := StartValue(FSpace.FParameters[I]);
    Exit(FSpace.Combine(Values));
  end;
  { The best tenth, at most 25, against the rest }
  Count := Math.Min((Length(FTrials) + 9) div 10, 25);
  { the smallest results are the best }
  Order := StatsModels.StatsArgSort(FResults);
  IsGood := nil;
  SetLength(IsGood, Length(FTrials));
  for I := 0 to Count - 1 do
    IsGood[Order[I]] := True;
  GoodRows := nil;
  BadRows := nil;
  SetLength(GoodRows, Count);
  SetLength(BadRows, Length(FTrials) - Count);
  Chosen := 0;
  D := 0;
  for I := 0 to High(FTrials) do
    if IsGood[I] then
    begin
      GoodRows[Chosen] := I;
      Inc(Chosen);
    end
    else
    begin
      BadRows[D] := I;
      Inc(D);
    end;
  Below := Mixture(GoodRows);
  { the candidates come from the good trials only }
  X := Candidates(Below);
  Good := LogDensity(Below, X);
  Bad := LogDensity(Mixture(BadRows), X);
  { the one that is much more likely among the good trials than among the bad
    ones }
  Chosen := 0;
  for I := 1 to High(Good) do
    if Good[I] - Bad[I] > Good[Chosen] - Bad[Chosen] then
      Chosen := I;
  { back to the order of the parameters }
  for D := 0 to High(FOrder) do
    Values[FOrder[D]] := X[D][Chosen];
  Result := FSpace.Combine(Values);
end;

procedure TParzenStudy.Tell(const Settings: TSettings; Value: Double);
  { entry point }
var
  P: TParameter;
  I: Integer;
begin
  { infinity is allowed, for a trial that failed }
  if Math.IsNan(Value) then
    raise EMlError.Create('the result of a trial is not a number');
  if Length(Settings.Values) <> Length(FOrder) then
    raise EMlError.Create('the settings do not belong to this study');
  for I := 0 to High(FOrder) do
  begin
    P := FSpace.FParameters[I];
    if (Settings.Names[I] <> P.Name) or (Settings.Values[I] < P.Low) or
      (Settings.Values[I] > P.High) then
      raise EMlError.CreateFmt('the settings do not belong to this study: ' +
        'see %s', [P.Name]);
  end;
  SetLength(FTrials, Length(FTrials) + 1);
  SetLength(FResults, Length(FTrials));
  FTrials[High(FTrials)] := Settings;
  FResults[High(FResults)] := Value;
end;

function BestIndex(const Results: TDoubleArray): Integer;
var
  I: Integer;
begin
  if Results = nil then
    raise EMlError.Create('no trial has a result yet');
  Result := 0;
  { the first one of equal results }
  for I := 1 to High(Results) do
    if Results[I] < Results[Result] then
      Result := I;
end;

function TParzenStudy.Best: TSettings;  { entry point }
begin
  Result := FTrials[BestIndex(FResults)];
end;

function TParzenStudy.BestValue: Double;  { entry point }
begin
  Result := FResults[BestIndex(FResults)];
end;

end.
