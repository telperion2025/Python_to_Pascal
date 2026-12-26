unit MlLinear;

{ MlLinear - linear models: least squares, ridge, lasso, elastic net.

  The linear models of scikit-learn 1.10 that the book on time series uses,
  as models of MachineLearning:

    TLinearRegression   ordinary least squares
    TRidge              with a penalty on the squares of the coefficients
    TRidgeCv            the same, choosing the penalty by leave-one-out
    TElasticNet         with a penalty on squares and absolute values;
                        L1Ratio 1 is the lasso, which sets coefficients to 0
    TElasticNetCv       the same, choosing the penalty by cross-validation;
                        with L1Ratio 1 it is LassoCV

  The penalties mean what they mean in scikit-learn:

    ridge         |y - Xw|^2 + Alpha |w|^2
    elastic net   |y - Xw|^2 / (2 n) + Alpha L1Ratio |w|_1
                    + Alpha (1 - L1Ratio) |w|^2 / 2

  The intercept is not penalised. Scale the features first (TPipeline with
  skStandard), or the penalty hits them unequally.

  Written after the documented formulas and checked against scikit-learn; no
  source is translated here. The coordinate descent works on the products
  of the columns (Friedman, Hastie, Tibshirani: "Regularization Paths for
  Generalized Linear Models via Coordinate Descent", 2010).

  Differences from scikit-learn:
    - TElasticNet stops when the duality gap is below Tolerance times the
      spread of y, with a Tolerance of 1e-10 instead of 1e-4, so the
      coefficients are right to many digits.
    - TElasticNetCv does the same on its path of penalties. In a close race
      scikit-learn may therefore pick a neighbouring one.
    - A search that does not settle raises EMlError instead of a warning.

  Not here: HuberRegressor, which the book only points to, positive
  coefficients, several targets.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsModels, MachineLearning;

type
  { Forecast = Intercept + sum of Coef times feature }
  TLinearModel = class(TRegressor)
  protected
    FCoef: TDoubleArray;
    FIntercept: Double;
  public
    { False: the line goes through 0 }
    FitIntercept: Boolean;
    constructor Create;
    function Predict(const X: TMlMatrix): TDoubleArray; override;
    { The absolute values of the coefficients: comparable only between
      features on the same scale }
    function Importance: TDoubleArray; override;
    property Coef: TDoubleArray read FCoef;
    property Intercept: Double read FIntercept;
  end;

  TLinearRegression = class(TLinearModel)
  public
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
  end;

  TRidge = class(TLinearModel)
  public
    Alpha: Double;
    constructor Create(AAlpha: Double = 1.0);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
  end;

  TRidgeCv = class(TLinearModel)
  private
    FAlpha, FBestError: Double;
  public
    { The penalties to choose from }
    Alphas: TDoubleArray;
    { No penalties: 0.1, 1 and 10 }
    constructor Create(const AAlphas: array of Double);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
    property Alpha: Double read FAlpha;
    { The mean squared error of forecasting each row without itself }
    property BestError: Double read FBestError;
  end;

  TElasticNet = class(TLinearModel)
  private
    FIterations: Integer;
  public
    Alpha, L1Ratio: Double;
    Tolerance: Double;
    MaxIterations: Integer;
    constructor Create(AAlpha: Double = 1.0; AL1Ratio: Double = 0.5);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
    property Iterations: Integer read FIterations;
  end;

  TElasticNetCv = class(TLinearModel)
  private
    FAlpha: Double;
    FAlphas, FErrors: TDoubleArray;
  public
    L1Ratio: Double;
    { How many penalties, from the smallest that sets all coefficients to 0
      down to SmallestShare of it }
    AlphaCount: Integer;
    SmallestShare: Double;
    Splits: Integer;           { the parts of the cross-validation }
    Tolerance: Double;
    MaxIterations: Integer;
    { AL1Ratio 1: LassoCV }
    constructor Create(AL1Ratio: Double = 1.0);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Clone: TRegressor; override;
    property Alpha: Double read FAlpha;
    property Alphas: TDoubleArray read FAlphas;
    { The mean squared error of each penalty }
    property Errors: TDoubleArray read FErrors;
  end;

implementation

uses
  Math;

type
  { The products of the centred columns: all that the penalised models need }
  TProducts = record
    XX: TMlMatrix;             { X'WX }
    XY: TDoubleArray;          { X'Wy }
    YY: Double;
    MeanX: TDoubleArray;
    MeanY, Weight: Double;
  end;

function WeightedMean(const V, W: TDoubleArray): Double;
var
  Sum, Total: Double;
  I: Integer;
begin
  { without weights each row counts the same }
  if W = nil then
    Exit(StatsModels.StatsMean(V));
  Sum := 0.0;
  Total := 0.0;
  for I := 0 to High(V) do
  begin
    Sum := Sum + W[I] * V[I];
    Total := Total + W[I];
  end;
  if not (Total > 0.0) then
    raise EMlError.Create('the weights add up to 0');
  Result := Sum / Total;
end;

{ The columns and the target minus their means. With weights each row is
  multiplied by the root of its weight, so that plain sums become weighted
  ones. }
procedure Centre(const X: TMlMatrix; const Y, W: TDoubleArray;
  WithMean: Boolean; out CX: TMlMatrix; out CY, MeanX: TDoubleArray;
  out MeanY: Double);
var
  Root: TDoubleArray;
  I, J: Integer;
begin
  Root := nil;
  if W <> nil then
  begin
    SetLength(Root, Length(W));
    for I := 0 to High(W) do
      { the products below multiply two values of a row, so each takes the
        root }
      Root[I] := Sqrt(W[I]);
  end;
  CX := nil;
  SetLength(CX, Length(X));
  MeanX := nil;
  SetLength(MeanX, Length(X));
  for J := 0 to High(X) do
  begin
    if WithMean then
      MeanX[J] := WeightedMean(X[J], W);
    SetLength(CX[J], Length(X[J]));
    for I := 0 to High(X[J]) do
    begin
      { the mean is 0 if there is no intercept }
      CX[J][I] := X[J][I] - MeanX[J];
      if Root <> nil then
        CX[J][I] := CX[J][I] * Root[I];
    end;
  end;
  MeanY := 0.0;
  if WithMean then
    MeanY := WeightedMean(Y, W);
  CY := nil;
  SetLength(CY, Length(Y));
  for I := 0 to High(Y) do
  begin
    CY[I] := Y[I] - MeanY;
    if Root <> nil then
      CY[I] := CY[I] * Root[I];
  end;
end;

function Dot(const A, B: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(A) do
    Result := Result + A[I] * B[I];
end;

function ProductsOf(const X: TMlMatrix; const Y, W: TDoubleArray;
  WithMean: Boolean): TProducts;
var
  CX: TMlMatrix;
  CY: TDoubleArray;
  I, J: Integer;
begin
  Centre(X, Y, W, WithMean, CX, CY, Result.MeanX, Result.MeanY);
  SetLength(Result.XX, Length(X));
  SetLength(Result.XY, Length(X));
  for I := 0 to High(X) do
    SetLength(Result.XX[I], Length(X));
  for I := 0 to High(X) do
  begin
    { the matrix is symmetric, so half of it is computed }
    for J := 0 to I do
    begin
      Result.XX[I][J] := Dot(CX[I], CX[J]);
      Result.XX[J][I] := Result.XX[I][J];
    end;
    Result.XY[I] := Dot(CX[I], CY);
  end;
  Result.YY := Dot(CY, CY);
  if W = nil then
    Result.Weight := Length(Y)
  else
    Result.Weight := Math.Sum(W);
end;

{ The lower factor of A + Alpha I }
function Factor(const A: TMlMatrix; Alpha: Double): TMlMatrix;
var
  Sum: Double;
  I, J, K: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
  begin
    SetLength(Result[I], I + 1);
    for J := 0 to I do
    begin
      { the method of Cholesky: L times its mirror image gives the matrix }
      Sum := A[I][J];
      if I = J then
        Sum := Sum + Alpha;
      for K := 0 to J - 1 do
        Sum := Sum - Result[I][K] * Result[J][K];
      if I <> J then
        Result[I][J] := Sum / Result[J][J]
      else if Sum > 0.0 then
        Result[I][I] := Sqrt(Sum)
      { a sum of 0 or less means that the matrix has no root }
      else
        raise EMlError.Create('the penalty is too small for features that ' +
          'depend on each other');
    end;
  end;
end;

{ Solves L z = B in place }
procedure Forwards(const L: TMlMatrix; var B: TDoubleArray);
var
  Sum: Double;
  I, K: Integer;
begin
  for I := 0 to High(B) do
  begin
    Sum := B[I];
    for K := 0 to I - 1 do
      Sum := Sum - L[I][K] * B[K];
    B[I] := Sum / L[I][I];
  end;
end;

function SolveFactored(const L: TMlMatrix; const B: TDoubleArray):
  TDoubleArray;
var
  Sum: Double;
  I, K: Integer;
begin
  Result := Copy(B);
  Forwards(L, Result);
  { now with the mirrored L, from the last row up }
  for I := High(B) downto 0 do
  begin
    Sum := Result[I];
    for K := I + 1 to High(B) do
      Sum := Sum - L[K][I] * Result[K];
    Result[I] := Sum / L[I][I];
  end;
end;

{ ---- TLinearModel ---- }

constructor TLinearModel.Create;
begin
  inherited Create;
  FitIntercept := True;
end;

function TLinearModel.Predict(const X: TMlMatrix): TDoubleArray;
  { entry point }
var
  I, J: Integer;
begin
  if FCoef = nil then
    raise EMlError.Create('the model is not fitted yet');
  if Length(X) <> Length(FCoef) then
    raise EMlError.CreateFmt('the model was fitted to %d columns, not %d',
      [Length(FCoef), Length(X)]);
  MachineLearning.CheckNoMissing(X);
  Result := nil;
  SetLength(Result, Length(X[0]));
  for I := 0 to High(Result) do
    Result[I] := FIntercept;
  for J := 0 to High(X) do
    { the penalised models set many coefficients to exactly 0 }
    if FCoef[J] <> 0.0 then
      for I := 0 to High(Result) do
        Result[I] := Result[I] + FCoef[J] * X[J][I];
end;

function TLinearModel.Importance: TDoubleArray;
var
  J: Integer;
begin
  { the sizes are only comparable if the features have the same scale }
  Result := Copy(FCoef);
  for J := 0 to High(Result) do
    Result[J] := Abs(Result[J]);
end;

function InterceptOf(const Coef, MeanX: TDoubleArray; MeanY: Double): Double;
begin
  { the fitted plane goes through the means }
  Result := MeanY - Dot(Coef, MeanX);
end;

procedure CheckAll(const X: TMlMatrix; const Y, W: TDoubleArray);
begin
  MachineLearning.CheckData(X, Y, W);
  MachineLearning.CheckNoMissing(X);
end;

{ ---- TLinearRegression ---- }

procedure TLinearRegression.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  CX: TMlMatrix;
  CY, MeanX: TDoubleArray;
  MeanY: Double;
  Rank, J, Rows: Integer;
begin
  CheckAll(X, Y, W);
  Centre(X, Y, W, FitIntercept, CX, CY, MeanX, MeanY);
  { With fewer rows than features, rows of zeros change nothing }
  Rows := Length(Y);
  if Rows < Length(X) then
  begin
    SetLength(CY, Length(X));
    for J := 0 to High(CX) do
      SetLength(CX[J], Length(X));
  end;
  { the limit of scikit-learn for columns that say nothing new }
  FCoef := StatsModels.LeastSquares(CY, CX, Rank, 2.220446049250313e-16 *
    Math.Max(Length(Y), Length(X)));
  FIntercept := InterceptOf(FCoef, MeanX, MeanY);
end;

function TLinearRegression.Clone: TRegressor;
begin
  Result := TLinearRegression.Create;
  TLinearRegression(Result).FitIntercept := FitIntercept;
end;

{ ---- TRidge ---- }

constructor TRidge.Create(AAlpha: Double);
begin
  inherited Create;
  Alpha := AAlpha;
end;

procedure TRidge.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  P: TProducts;
begin
  if not (Alpha > 0.0) then
    raise EMlError.Create('Alpha must be above 0; without a penalty use ' +
      'TLinearRegression');
  CheckAll(X, Y, W);
  P := ProductsOf(X, Y, W, FitIntercept);
  { (X'X + Alpha I) b = X'y }
  FCoef := SolveFactored(Factor(P.XX, Alpha), P.XY);
  FIntercept := InterceptOf(FCoef, P.MeanX, P.MeanY);
end;

function TRidge.Clone: TRegressor;
begin
  Result := TRidge.Create(Alpha);
  TRidge(Result).FitIntercept := FitIntercept;
end;

{ ---- TRidgeCv ---- }

constructor TRidgeCv.Create(const AAlphas: array of Double);
var
  I: Integer;
begin
  inherited Create;
  if Length(AAlphas) = 0 then
  begin
    SetLength(Alphas, 3);
    Alphas[0] := 0.1;
    Alphas[1] := 1.0;
    Alphas[2] := 10.0;
    Exit;
  end;
  SetLength(Alphas, Length(AAlphas));
  for I := 0 to High(AAlphas) do
    Alphas[I] := AAlphas[I];
end;

procedure TRidgeCv.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  P: TProducts;
  L, CX: TMlMatrix;
  Weights, Row, CY, MeanX: TDoubleArray;
  Leverage, Error, Residual, MeanY: Double;
  A, I, J: Integer;
begin
  CheckAll(X, Y, W);
  if Length(Alphas) = 0 then
    raise EMlError.Create('there is no penalty to choose from');
  P := ProductsOf(X, Y, W, FitIntercept);
  Centre(X, Y, W, FitIntercept, CX, CY, MeanX, MeanY);
  FCoef := nil;
  FBestError := 0.0;
  Row := nil;
  SetLength(Row, Length(X));
  for A := 0 to High(Alphas) do
  begin
    if not (Alphas[A] > 0.0) then
      raise EMlError.Create('Alpha must be above 0');
    { one factor for each penalty serves all rows }
    L := Factor(P.XX, Alphas[A]);
    Weights := SolveFactored(L, P.XY);
    { A row weighs Leverage in its own forecast. Without the row the error
      is the residual divided by the rest. }
    Error := 0.0;
    for I := 0 to High(Y) do
    begin
      Residual := CY[I];
      for J := 0 to High(X) do
      begin
        Row[J] := CX[J][I];
        Residual := Residual - Weights[J] * Row[J];
      end;
      Forwards(L, Row);
      { the length of L^-1 x: x' (X'X + Alpha I)^-1 x }
      Leverage := Dot(Row, Row);
      { the intercept has its share in the leverage, too }
      if FitIntercept then
        if W = nil then
          Leverage := Leverage + 1.0 / Length(Y)
        else
          Leverage := Leverage + W[I] / P.Weight;
      Error := Error + Sqr(Residual / (1.0 - Leverage));
    end;
    Error := Error / Length(Y);
    { the first one of equal penalties stays }
    if (FCoef = nil) or (Error < FBestError) then
    begin
      FCoef := Weights;
      FAlpha := Alphas[A];
      FBestError := Error;
    end;
  end;
  FIntercept := InterceptOf(FCoef, P.MeanX, P.MeanY);
end;

function TRidgeCv.Clone: TRegressor;
begin
  Result := TRidgeCv.Create(Alphas);
  TRidgeCv(Result).FitIntercept := FitIntercept;
end;

{ ---- Elastic net ---- }

{ Improves Coef until the duality gap is below Tolerance * y'y. L1 and L2
  are the penalties times the number of rows. Returns the rounds. }
function Descend(const P: TProducts; L1, L2, Tolerance: Double;
  MaxIterations: Integer; var Coef: TDoubleArray): Integer;
var
  { X'(y - X Coef), kept up to date }
  Slope: TDoubleArray;
  Old, New, Step, Largest, LargestStep, Gap, Scale, Residual, Absolute,
    Squares, Fitted, Raw: Double;
  I, J: Integer;
begin
  Slope := Copy(P.XY);
  for J := 0 to High(Coef) do
    if Coef[J] <> 0.0 then
      for I := 0 to High(Slope) do
        Slope[I] := Slope[I] - P.XX[J][I] * Coef[J];
  { a constant target needs no feature }
  if P.YY = 0.0 then
  begin
    for J := 0 to High(Coef) do
      Coef[J] := 0.0;
    Exit(0);
  end;
  for Result := 1 to MaxIterations do
  begin
    { the largest coefficient and the largest step of this round }
    Largest := 0.0;
    LargestStep := 0.0;
    for J := 0 to High(Coef) do
    begin
      { a constant column says nothing }
      if P.XX[J][J] <= 0.0 then
      begin
        Coef[J] := 0.0;
        Continue;
      end;
      Old := Coef[J];
      { the slope as if this coefficient were 0 }
      Raw := Slope[J] + P.XX[J][J] * Old;
      { the L1 penalty: a slope within it gives exactly 0, others are pulled
        towards 0 }
      New := 0.0;
      if Raw > L1 then
        New := (Raw - L1) / (P.XX[J][J] + L2)
      else if Raw < -L1 then
        New := (Raw + L1) / (P.XX[J][J] + L2);
      Step := New - Old;
      if Step <> 0.0 then
      { a coefficient that did not move leaves the slopes alone }
      begin
        Coef[J] := New;
        for I := 0 to High(Slope) do
          Slope[I] := Slope[I] - P.XX[J][I] * Step;
      end;
      Largest := Math.Max(Largest, Abs(New));
      LargestStep := Math.Max(LargestStep, Abs(Step));
    end;
    { the gap costs time, so look at it only when the steps have become small
      }
    if (LargestStep > 1e-4 * Largest) and (Result < MaxIterations) then
      Continue;
    { How far from the best at most }
    Largest := 0.0;
    Absolute := 0.0;
    Squares := 0.0;
    Fitted := 0.0;
    Residual := P.YY;
    for J := 0 to High(Coef) do
    begin
      Largest := Math.Max(Largest, Abs(Slope[J] - L2 * Coef[J]));
      Absolute := Absolute + Abs(Coef[J]);
      Squares := Squares + Sqr(Coef[J]);
      Fitted := Fitted + Coef[J] * P.XY[J];
      { the squared residuals from the products alone, without the rows }
      Residual := Residual - Coef[J] * (P.XY[J] + Slope[J]);
    end;
    { scale the residuals so that they are a valid point of the dual problem }
    Scale := 1.0;
    if Largest > L1 then
      Scale := L1 / Largest;
    { the value of the model less that of the dual problem, a bound for the
      error }
    Gap := 0.5 * Residual * (1.0 + Sqr(Scale)) + L1 * Absolute -
      Scale * (P.YY - Fitted) + 0.5 * L2 * (1.0 + Sqr(Scale)) * Squares;
    if Gap <= Tolerance * P.YY then
      Exit;
    { Nothing moves any more: rounding keeps the gap open }
    if LargestStep = 0.0 then
      Exit;
  end;
  raise EMlError.CreateFmt('the coefficients do not settle in %d rounds; ' +
    'scale the features, or raise Alpha or MaxIterations', [MaxIterations]);
end;

procedure CheckRatio(L1Ratio, Tolerance: Double; MaxIterations: Integer);
begin
  if not ((L1Ratio > 0.0) and (L1Ratio <= 1.0)) then
    raise EMlError.Create('L1Ratio must be above 0 and at most 1; for 0 ' +
      'use TRidge');
  if not (Tolerance > 0.0) or (MaxIterations < 1) then
    raise EMlError.Create('Tolerance and MaxIterations must be above 0');
end;

constructor TElasticNet.Create(AAlpha: Double; AL1Ratio: Double);
begin
  inherited Create;
  Alpha := AAlpha;
  L1Ratio := AL1Ratio;
  Tolerance := 1e-10;
  MaxIterations := 100000;
end;

procedure TElasticNet.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  P: TProducts;
begin
  CheckRatio(L1Ratio, Tolerance, MaxIterations);
  if not (Alpha > 0.0) then
    raise EMlError.Create('Alpha must be above 0; without a penalty use ' +
      'TLinearRegression');
  CheckAll(X, Y, W);
  P := ProductsOf(X, Y, W, FitIntercept);
  { start with all coefficients at 0 }
  FCoef := nil;
  SetLength(FCoef, Length(X));
  { the penalty is per row, while the products are sums }
  FIterations := Descend(P, Alpha * L1Ratio * P.Weight,
    Alpha * (1.0 - L1Ratio) * P.Weight, Tolerance, MaxIterations, FCoef);
  FIntercept := InterceptOf(FCoef, P.MeanX, P.MeanY);
end;

function TElasticNet.Clone: TRegressor;
var
  R: TElasticNet;
begin
  R := TElasticNet.Create(Alpha, L1Ratio);
  R.FitIntercept := FitIntercept;
  R.Tolerance := Tolerance;
  R.MaxIterations := MaxIterations;
  Result := R;
end;

{ ---- TElasticNetCv ---- }

constructor TElasticNetCv.Create(AL1Ratio: Double);
begin
  { the defaults of scikit-learn, but with a stricter tolerance }
  inherited Create;
  L1Ratio := AL1Ratio;
  AlphaCount := 100;
  SmallestShare := 1e-3;
  Splits := 5;
  Tolerance := 1e-8;
  MaxIterations := 100000;
end;

procedure TElasticNetCv.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  P: TProducts;
  Folds: TFolds;
  TrainX, TestX: TMlMatrix;
  TestY, TestW, TrainW, Weights: TDoubleArray;
  Largest, Error, Total, Shift, Forecast, Weight: Double;
  A, F, I, J, Best: Integer;
begin
  CheckRatio(L1Ratio, Tolerance, MaxIterations);
  if (AlphaCount < 1) or
    not ((SmallestShare > 0.0) and (SmallestShare < 1.0)) then
    raise EMlError.Create('AlphaCount must be at least 1 and ' +
      'SmallestShare between 0 and 1');
  CheckAll(X, Y, W);
  P := ProductsOf(X, Y, W, FitIntercept);
  { the penalty at which the first coefficient leaves 0 }
  Largest := 0.0;
  for J := 0 to High(X) do
    Largest := Math.Max(Largest, Abs(P.XY[J]));
  Largest := Math.Max(Largest / (P.Weight * L1Ratio), 1e-15);
  FAlphas := nil;
  SetLength(FAlphas, AlphaCount);
  { from there down, in equal steps of the logarithm }
  for A := 0 to AlphaCount - 1 do
    if A = 0 then
      FAlphas[A] := Largest
    else
      FAlphas[A] := Largest *
        Math.Power(SmallestShare, A / (AlphaCount - 1));
  FErrors := nil;
  SetLength(FErrors, AlphaCount);
  Folds := MachineLearning.KFold(Length(Y), Splits);
  for F := 0 to High(Folds) do
  begin
    TrainX := MachineLearning.TakeRows(X, Folds[F].Train);
    TestX := MachineLearning.TakeRows(X, Folds[F].Test);
    TestY := MachineLearning.TakeValues(Y, Folds[F].Test);
    TrainW := nil;
    TestW := nil;
    if W <> nil then
    begin
      TrainW := MachineLearning.TakeValues(W, Folds[F].Train);
      TestW := MachineLearning.TakeValues(W, Folds[F].Test);
    end;
    { only the training rows of this part }
    P := ProductsOf(TrainX, MachineLearning.TakeValues(Y, Folds[F].Train),
      TrainW, FitIntercept);
    Weights := nil;
    SetLength(Weights, Length(X));
    for A := 0 to AlphaCount - 1 do
    begin
      { each penalty starts from the coefficients of the one before }
      Descend(P, FAlphas[A] * L1Ratio * P.Weight,
        FAlphas[A] * (1.0 - L1Ratio) * P.Weight, Tolerance, MaxIterations,
        Weights);
      Shift := InterceptOf(Weights, P.MeanX, P.MeanY);
      Error := 0.0;
      Total := 0.0;
      for I := 0 to High(TestY) do
      begin
        Forecast := Shift;
        for J := 0 to High(X) do
          Forecast := Forecast + Weights[J] * TestX[J][I];
        Weight := 1.0;
        if TestW <> nil then
          Weight := TestW[I];
        Error := Error + Weight * Sqr(TestY[I] - Forecast);
        Total := Total + Weight;
      end;
      { the mean over all parts }
      if Total > 0.0 then
        FErrors[A] := FErrors[A] + Error / Total / Length(Folds);
    end;
  end;
  { from the strongest penalty on; the first one of equal errors stays }
  Best := 0;
  for A := 1 to AlphaCount - 1 do
    if FErrors[A] < FErrors[Best] then
      Best := A;
  FAlpha := FAlphas[Best];
  { once more with all rows and the chosen penalty }
  P := ProductsOf(X, Y, W, FitIntercept);
  FCoef := nil;
  SetLength(FCoef, Length(X));
  Descend(P, FAlpha * L1Ratio * P.Weight,
    FAlpha * (1.0 - L1Ratio) * P.Weight, Math.Min(Tolerance, 1e-10),
    MaxIterations, FCoef);
  FIntercept := InterceptOf(FCoef, P.MeanX, P.MeanY);
end;

function TElasticNetCv.Clone: TRegressor;
var
  R: TElasticNetCv;
begin
  R := TElasticNetCv.Create(L1Ratio);
  R.FitIntercept := FitIntercept;
  R.AlphaCount := AlphaCount;
  R.SmallestShare := SmallestShare;
  R.Splits := Splits;
  R.Tolerance := Tolerance;
  R.MaxIterations := MaxIterations;
  Result := R;
end;

end.
