unit ForecastOptim;

{ ForecastOptim - minimizers of a function of several variables, for the
  models of ForecastEts and ForecastArima.

  Bfgs is translated from SciPy 1.18.1: _minimize_bfgs of
  optimize/_optimize.py with a gradient by forward differences, the line
  searches of optimize/_linesearch.py and DCSRCH of optimize/_dcsrch.py
  (after MINPACK-2 by Averick, Carter and More'). License: BSD-3-Clause,
  see LICENSE-scipy.txt.
  NelderMead is translated from statsforecast 2.1.1
  (include/statsforecast/nelder_mead.h, Nixtla). License: Apache-2.0, see
  LICENSE-statsforecast.txt. The changes are listed in NOTICE.md.
  NelderMeadPlain is translated from SciPy 1.18.1, _minimize_neldermead of
  optimize/_optimize.py.

  Differences from Python: a function that returns NaN or infinity ends
  the first line search, which has the same effect there. The caller must
  mask floating point exceptions if the function can cause them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes;

type
  TDoubleArray = PyTypes.TDoubleArray;
  TObjective = function(const X: TDoubleArray): Double of object;

  TMinimum = record
    X: TDoubleArray;
    Value: Double;
    Iterations: Integer;
    { Of Bfgs, as in SciPy: 0 success, 1 too many iterations, 2 the line
      search found nothing better (usual when the tolerance is small),
      3 not a number }
    Status: Integer;
  end;

{ scipy.optimize.minimize(F, X0, method='BFGS', tol=, options=
  dict(maxiter=)). Central takes the gradient from both sides of a point,
  which needs twice the values of F but bears more noise in them; SciPy
  has it as jac='3-point', with another step. }
function Bfgs(F: TObjective; const X0: TDoubleArray; Tolerance: Double = 1e-5;
  MaxIterations: Integer = 0; Central: Boolean = False): TMinimum;

{ The adaptive method of Nelder and Mead within bounds. It stops when the
  standard deviation of the corners' values falls below Tolerance. }
function NelderMead(F: TObjective; const X0, Lower, Upper: TDoubleArray;
  Tolerance: Double = 1e-4; MaxIterations: Integer = 1000): TMinimum;

{ scipy.optimize.minimize(F, X0, method='Nelder-Mead', options=dict(xatol=,
  fatol=, maxiter=)). F may return infinity where X is not allowed. }
function NelderMeadPlain(F: TObjective; const X0: TDoubleArray;
  Tolerance: Double = 1e-4; MaxIterations: Integer = 0): TMinimum;

implementation

uses
  Math, MathX;

function IsUsual(X: Double): Boolean;
begin
  Result := not (Math.IsNan(X) or Math.IsInfinite(X));
end;

function DotProduct(const A, B: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(A) do
    Result := Result + A[I] * B[I];
end;

{ ---- Line searches ---- }

type
  { The function along the line X + S * P }
  TLine = class
  private
    FFunction: TObjective;
    FX, FP: TDoubleArray;
    FGradient: TDoubleArray;     { at the last point of Slope }
    FLastS, FLastValue: Double;
    FHasLast: Boolean;
    FCentral: Boolean;
    function CentralGradientAt(const X: TDoubleArray): TDoubleArray;
    function At(S: Double): TDoubleArray;
  public
    constructor Create(F: TObjective; Central: Boolean);
    procedure SetLine(const X, P: TDoubleArray);
    function Value(S: Double): Double;
    function Slope(S: Double): Double;
    { Forward or central differences; ValueAtX is F(X) }
    function GradientAt(const X: TDoubleArray; ValueAtX: Double):
      TDoubleArray;
  end;

constructor TLine.Create(F: TObjective; Central: Boolean);
begin
  inherited Create;
  FCentral := Central;
  FFunction := F;
end;

procedure TLine.SetLine(const X, P: TDoubleArray);
begin
  FX := X;
  FP := P;
  { the value remembered from the line before is of no use on this one }
  FHasLast := False;
end;

function TLine.At(S: Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FX));
  for I := 0 to High(Result) do
    Result[I] := FX[I] + S * FP[I];
end;

function TLine.Value(S: Double): Double;
begin
  Result := FFunction(At(S));
  { Slope is usually asked for the same step next, which saves a call }
  FLastS := S;
  FLastValue := Result;
  FHasLast := True;
end;

function TLine.CentralGradientAt(const X: TDoubleArray): TDoubleArray;
const
  cStep = 6.0554544523933395e-6;  { the cube root of the rounding }
var
  Point: TDoubleArray;
  I: Integer;
  Step, Above: Double;
begin
  Result := nil;
  SetLength(Result, Length(X));
  Point := Copy(X);
  for I := 0 to High(X) do
  begin
    { a step in proportion to large numbers, so that rounding does not swallow
      it }
    Step := cStep * Math.Max(1.0, System.Abs(X[I]));
    { one number at a time; the others stay as they are }
    Point[I] := X[I] + Step;
    Above := FFunction(Point);
    Point[I] := X[I] - Step;
    { both sides of the point: the error falls with the square of the step }
    Result[I] := (Above - FFunction(Point)) / (2.0 * Step);
    Point[I] := X[I];
  end;
end;

function TLine.GradientAt(const X: TDoubleArray; ValueAtX: Double):
  TDoubleArray;
const
  { the square root of the rounding of a Double, as in SciPy }
  cStep = 1.4901161193847656e-8;
var
  Point: TDoubleArray;
  I: Integer;
  Step: Double;
begin
  if FCentral then
    Exit(CentralGradientAt(X));
  Result := nil;
  SetLength(Result, Length(X));
  Point := Copy(X);
  for I := 0 to High(X) do
  begin
    { the number is so large that adding the step changes nothing }
    Point[I] := X[I] + cStep;
    if Point[I] = X[I] then
    begin
      Step := cStep * Math.Max(1.0, System.Abs(X[I]));
      if X[I] < 0.0 then
        Step := -Step;
      Point[I] := X[I] + Step;
    end;
    { divided by the step after rounding, not the one that was meant }
    Result[I] := (FFunction(Point) - ValueAtX) / (Point[I] - X[I]);
    Point[I] := X[I];
  end;
end;

function TLine.Slope(S: Double): Double;
begin
  { use the value at S if it is the last one computed }
  if not (FHasLast and (FLastS = S)) then
    Value(S);
  { kept, as the search needs the whole gradient at the step that it accepts }
  FGradient := GradientAt(At(S), FLastValue);
  { the slope along the line is the gradient times its direction }
  Result := DotProduct(FGradient, FP);
end;

type
  { A step with the value and the slope there }
  TStep = record
    S, F, G: Double;
  end;

function MakeStep(S, F, G: Double): TStep;
begin
  Result.S := S;
  Result.F := F;
  Result.G := G;
end;

{ dcstep: a safeguarded next step in New.S; Best and Other bound the
  interval that contains the minimizer once Bracketed }
procedure NextStep(var Best, Other: TStep; var New: TStep;
  var Bracketed: Boolean; StepMin, StepMax: Double);
var
  Theta, S, Gamma, P, Q, R, Cubic, Secant, Step: Double;
  Opposite: Boolean;

  { gamma of the cubic through New and another step }
  function Root(SlopeThere: Double; Clip: Boolean): Double;
  var
    Inner: Double;
  begin
    { divided by the largest of the three, so that the squares cannot overflow
      }
    S := Math.Max(System.Abs(Theta), Math.Max(System.Abs(SlopeThere),
      System.Abs(New.G)));
    Inner := Sqr(Theta / S) - (SlopeThere / S) * (New.G / S);
    { rounding can make this slightly negative }
    if Clip then
      Inner := Math.Max(0.0, Inner);
    Result := S * System.Sqrt(Inner);
  end;

begin
  { slopes of opposite signs have a minimum between them }
  Opposite := ((New.G < 0.0) and (Best.G > 0.0)) or
    ((New.G > 0.0) and (Best.G < 0.0));
  if New.F > Best.F then
  begin
    { a higher value: the minimum is bracketed }
    { the cubic through both values with both slopes; Cubic is where it has
      its minimum }
    Theta := 3.0 * (Best.F - New.F) / (New.S - Best.S) + Best.G + New.G;
    Gamma := Root(Best.G, False);
    if New.S < Best.S then
      { the side on which the minimum lies decides the sign of the root }
      Gamma := -Gamma;
    P := (Gamma - Best.G) + Theta;
    Q := ((Gamma - Best.G) + Gamma) + New.G;
    R := P / Q;
    Cubic := Best.S + R * (New.S - Best.S);
    { the minimum of the parabola through both values and the slope at Best }
    Secant := Best.S + ((Best.G / ((Best.F - New.F) / (New.S - Best.S) +
      Best.G)) / 2.0) * (New.S - Best.S);
    { the one closer to the best step so far, or the middle of the two }
    if System.Abs(Cubic - Best.S) <= System.Abs(Secant - Best.S) then
      Step := Cubic
    else
      Step := Cubic + (Secant - Cubic) / 2.0;
    Bracketed := True;
  end
  else if Opposite then
  begin
    { a lower value and a slope of opposite sign: bracketed too }
    Theta := 3.0 * (Best.F - New.F) / (New.S - Best.S) + Best.G + New.G;
    Gamma := Root(Best.G, False);
    if New.S > Best.S then
      Gamma := -Gamma;
    P := (Gamma - New.G) + Theta;
    Q := ((Gamma - New.G) + Gamma) + Best.G;
    R := P / Q;
    Cubic := New.S + R * (Best.S - New.S);
    { the point where a straight line through both slopes becomes 0 }
    Secant := New.S + (New.G / (New.G - Best.G)) * (Best.S - New.S);
    { here the step further from New is the better guess }
    if System.Abs(Cubic - New.S) > System.Abs(Secant - New.S) then
      Step := Cubic
    else
      Step := Secant;
    Bracketed := True;
  end
  else if System.Abs(New.G) < System.Abs(Best.G) then
  begin
    { a lower value and a smaller slope of the same sign }
    Theta := 3.0 * (Best.F - New.F) / (New.S - Best.S) + Best.G + New.G;
    Gamma := Root(Best.G, True);
    if New.S > Best.S then
      Gamma := -Gamma;
    P := (Gamma - New.G) + Theta;
    { the cubic may have no minimum in this direction; then the limit is the
      step }
    Q := (Gamma + (Best.G - New.G)) + Gamma;
    R := P / Q;
    if (R < 0.0) and (Gamma <> 0.0) then
      Cubic := New.S + R * (Best.S - New.S)
    else if New.S > Best.S then
      Cubic := StepMax
    else
      Cubic := StepMin;
    Secant := New.S + (New.G / (New.G - Best.G)) * (Best.S - New.S);
    { within the interval take the closer step, but stay clear of the far end
      }
    if Bracketed then
    begin
      if System.Abs(Cubic - New.S) < System.Abs(Secant - New.S) then
        Step := Cubic
      else
        Step := Secant;
      if New.S > Best.S then
        Step := Math.Min(New.S + 0.66 * (Other.S - New.S), Step)
      else
        Step := Math.Max(New.S + 0.66 * (Other.S - New.S), Step);
    end
    { without an interval yet, take the longer step within the limits }
    else
    begin
      if System.Abs(Cubic - New.S) > System.Abs(Secant - New.S) then
        Step := Cubic
      else
        Step := Secant;
      Step := Math.Min(Math.Max(Step, StepMin), StepMax);
    end;
  end
  else if Bracketed then
  begin
    { a lower value and a slope that does not decrease }
    { the cubic through New and the far end of the interval }
    Theta := 3.0 * (New.F - Other.F) / (Other.S - New.S) + Other.G + New.G;
    Gamma := Root(Other.G, False);
    if New.S > Other.S then
      Gamma := -Gamma;
    P := (Gamma - New.G) + Theta;
    Q := ((Gamma - New.G) + Gamma) + Other.G;
    R := P / Q;
    Step := New.S + R * (Other.S - New.S);
  end
  { still going down and no end in sight: as far as allowed }
  else if New.S > Best.S then
    Step := StepMax
  else
    Step := StepMin;

  { the interval for the next round: the lowest point, and the one across the
    minimum from it }
  if New.F > Best.F then
    Other := New
  else
  begin
    if Opposite then
      Other := Best;
    Best := New;
  end;
  New.S := Step;
end;

const
  { the value must fall by at least this part of what the slope promises }
  cSufficient = 1e-4;            { c1 }
  { the slope must shrink to at most this part of the first one }
  cCurvature = 0.9;              { c2 }
  cStepMin = 1e-100;
  cStepMax = 1e100;

{ DCSRCH: a step that satisfies the strong Wolfe conditions }
function SearchWolfe1(Line: TLine; First, Value0, Slope0: Double;
  out Found: TStep): Boolean;
const
  cTolerance = 1e-14;
var
  Best, Other, New, BestM, OtherM, NewM: TStep;
  GTest, FTest, Low, High, Width, Width1: Double;
  Bracketed, FirstStage: Boolean;
  Round: Integer;
begin
  Result := False;
  Found := MakeStep(0.0, Value0, Slope0);
  { the line must go down from its start }
  if (First < cStepMin) or (First > cStepMax) or (Slope0 >= 0.0) then
    Exit;
  Bracketed := False;
  FirstStage := True;
  { the slope of the line below which a value counts as low enough }
  GTest := cSufficient * Slope0;
  Width := cStepMax - cStepMin;
  Width1 := Width / 0.5;
  Best := MakeStep(0.0, Value0, Slope0);
  Other := Best;
  Low := 0.0;
  { before there is an interval the step may grow to five times the first }
  High := First + 4.0 * First;
  New.S := First;
  { 100 rounds as in SciPy, where the first call only sets things up }
  for Round := 2 to 100 do
  begin
    New.F := Line.Value(New.S);
    New.G := Line.Slope(New.S);
    if not (IsUsual(New.F) and IsUsual(New.G)) then
      Exit;
    { the highest value that is still accepted at this step }
    FTest := Value0 + New.S * GTest;
    { once a point is low enough and no longer goes down, the plain function
      is used }
    if FirstStage and (New.F <= FTest) and (New.G >= 0.0) then
      FirstStage := False;
    { both conditions of Wolfe hold: low enough, and flat enough }
    if (New.F <= FTest) and
      (System.Abs(New.G) <= cCurvature * -Slope0) then
    begin
      Found := New;
      Exit(True);
    end;
    { rounding errors, or the interval or its limits are reached }
    if (Bracketed and ((New.S <= Low) or (New.S >= High) or
        (High - Low <= cTolerance * High))) or
      ((New.S = cStepMax) and (New.F <= FTest) and (New.G <= GTest)) or
      ((New.S = cStepMin) and ((New.F > FTest) or (New.G >= GTest))) then
      Exit;

    if FirstStage and (New.F <= Best.F) and (New.F > FTest) then
    begin
      { a modified function predicts the step }
      { the function less the line FTest: its minimum is a step that is low
        enough }
      BestM := MakeStep(Best.S, Best.F - Best.S * GTest, Best.G - GTest);
      OtherM := MakeStep(Other.S, Other.F - Other.S * GTest,
        Other.G - GTest);
      NewM := MakeStep(New.S, New.F - New.S * GTest, New.G - GTest);
      NextStep(BestM, OtherM, NewM, Bracketed, Low, High);
      { back to the values of the function itself }
      Best := MakeStep(BestM.S, BestM.F + BestM.S * GTest,
        BestM.G + GTest);
      Other := MakeStep(OtherM.S, OtherM.F + OtherM.S * GTest,
        OtherM.G + GTest);
      New.S := NewM.S;
    end
    else
      NextStep(Best, Other, New, Bracketed, Low, High);
    if not IsUsual(New.S) then
      Exit;

    if Bracketed then
    begin
      { the interval has not shrunk by a third in two rounds, so halve it }
      if System.Abs(Other.S - Best.S) >= 0.66 * Width1 then
        New.S := Best.S + 0.5 * (Other.S - Best.S);
      { the widths of the last two rounds }
      Width1 := Width;
      Width := System.Abs(Other.S - Best.S);
      Low := Math.Min(Best.S, Other.S);
      High := Math.Max(Best.S, Other.S);
    end
    else
    begin
      { no interval yet: the next step is 1.1 to 4 times further than the last
        move }
      Low := New.S + 1.1 * (New.S - Best.S);
      High := New.S + 4.0 * (New.S - Best.S);
    end;
    New.S := Math.Min(Math.Max(New.S, cStepMin), cStepMax);
    { no room left: end with the best step found }
    if Bracketed and ((New.S <= Low) or (New.S >= High) or
      (High - Low <= cTolerance * High)) then
      New.S := Best.S;
  end;
end;

{ The minimizer of the cubic through three points with the slope at the
  first; NaN when there is none }
function CubicMinimum(const A: TStep; B, FB, C, FC: Double): Double;
var
  DB, DC, Denominator, P, Q, R1, R2: Double;
begin
  Result := MathX.NaN;
  DB := B - A.S;
  DC := C - A.S;
  { 0 when two of the points are the same }
  Denominator := Sqr(DB * DC) * (DB - DC);
  { what remains of each value after the straight line from the first point }
  R1 := FB - A.F - A.G * DB;
  R2 := FC - A.F - A.G * DC;
  if (Denominator = 0.0) or not (IsUsual(R1) and IsUsual(R2)) then
    Exit;
  { P and Q belong to P x^3 + Q x^2 + slope x + value, with x measured from
    the first point }
  P := (Sqr(DC) * R1 - Sqr(DB) * R2) / Denominator;
  Q := (-DC * Sqr(DC) * R1 + DB * Sqr(DB) * R2) / Denominator;
  { a parabola, or a cubic that only rises or falls: no minimum }
  if (P = 0.0) or not (IsUsual(P) and IsUsual(Q)) or
    (Q * Q - 3.0 * P * A.G < 0.0) then
    Exit;
  Result := A.S + (-Q + System.Sqrt(Q * Q - 3.0 * P * A.G)) / (3.0 * P);
end;

{ The same for the parabola through two points }
function QuadraticMinimum(const A: TStep; B, FB: Double): Double;
var
  DB, P: Double;
begin
  Result := MathX.NaN;
  DB := B - A.S;
  if (DB = 0.0) or not IsUsual(FB) then
    Exit;
  { the curvature; without it there is no minimum }
  P := (FB - A.F - A.G * DB) / (DB * DB);
  if (P <> 0.0) and IsUsual(P) then
    Result := A.S - A.G / (2.0 * P);
end;

{ _zoom: Low has the lowest value so far, the other end is HighS }
function Zoom(Line: TLine; Low: TStep; HighS, HighF, Value0,
  Slope0: Double; out Found: TStep): Boolean;
var
  Round: Integer;
  New: TStep;
  Width, Check, Left, Right, RecentS, RecentF: Double;

  function Outside(S, Margin: Double): Boolean;
  begin
    Result := not IsUsual(S) or (S > Right - Margin) or (S < Left + Margin);
  end;

begin
  Result := False;
  Found := Low;
  { a third point for the cubic: the end that was replaced last }
  RecentS := 0.0;
  RecentF := Value0;
  for Round := 0 to 10 do
  begin
    Width := HighS - Low.S;
    { HighS may be on either side of Low }
    Left := Math.Min(Low.S, HighS);
    Right := Math.Max(Low.S, HighS);
    New.S := MathX.NaN;
    { in the first round there are only two points }
    if Round > 0 then
      New.S := CubicMinimum(Low, HighS, HighF, RecentS, RecentF);
    { the cubic when it is well inside, then the parabola, then the middle }
    if Outside(New.S, 0.2 * Width) then
    begin
      Check := 0.1 * Width;
      New.S := QuadraticMinimum(Low, HighS, HighF);
      if Outside(New.S, Check) then
        New.S := Low.S + 0.5 * Width;
    end;
    New.F := Line.Value(New.S);
    { not low enough: New becomes the far end }
    if not IsUsual(New.F) or
      (New.F > Value0 + cSufficient * New.S * Slope0) or
      (New.F >= Low.F) then
    begin
      RecentF := HighF;
      RecentS := HighS;
      HighS := New.S;
      HighF := New.F;
    end
    else
    begin
      New.G := Line.Slope(New.S);
      if not IsUsual(New.G) then
        Exit;
      { low enough and flat enough }
      if System.Abs(New.G) <= -cCurvature * Slope0 then
      begin
        Found := New;
        Exit(True);
      end;
      { the slope at New points away from the far end, so the minimum is
        between New and the old low point }
      if New.G * (HighS - Low.S) >= 0.0 then
      begin
        RecentF := HighF;
        RecentS := HighS;
        HighS := Low.S;
        HighF := Low.F;
      end
      else
      begin
        RecentF := Low.F;
        RecentS := Low.S;
      end;
      { New is the lowest point now }
      Low := New;
    end;
  end;
end;

{ scalar_search_wolfe2, the fallback }
function SearchWolfe2(Line: TLine; First, Value0, Slope0: Double;
  out Found: TStep): Boolean;
var
  Round: Integer;
  Before, New: TStep;
begin
  Result := False;
  Before := MakeStep(0.0, Value0, Slope0);
  Found := Before;
  New := MakeStep(First, Line.Value(First), 0.0);
  { double the step until the interval contains a good one }
  for Round := 0 to 9 do
  begin
    if New.S = 0.0 then
      Exit;
    { too high: a good step lies between the last two }
    if not IsUsual(New.F) or
      (New.F > Value0 + cSufficient * New.S * Slope0) or
      ((New.F >= Before.F) and (Round > 0)) then
      Exit(Zoom(Line, Before, New.S, New.F, Value0, Slope0, Found));
    New.G := Line.Slope(New.S);
    if not IsUsual(New.G) then
      Exit;
    { this step is good itself }
    if System.Abs(New.G) <= -cCurvature * Slope0 then
    begin
      Found := New;
      Exit(True);
    end;
    { low but already going up: the minimum was passed }
    if New.G >= 0.0 then
      Exit(Zoom(Line, New, Before.S, Before.F, Value0, Slope0, Found));
    Before := New;
    New.S := 2.0 * Before.S;
    New.F := Line.Value(New.S);
  end;
  { not converged, but SciPy takes the last step }
  if not IsUsual(New.F) then
    Exit;
  New.G := Line.Slope(New.S);
  Found := New;
  Result := IsUsual(New.G);
end;

{ ---- BFGS ---- }

function LargestSize(const X: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    { Math.Max does not pass NaN on in every order, so it is tested here }
    if Math.IsNan(X[I]) then
      Exit(X[I])
    else
      Result := Math.Max(Result, System.Abs(X[I]));
end;

type
  TSquare = array of TDoubleArray;

{ H := (I - R S Y') H (I - R Y S') + R S S' for a symmetric H }
procedure UpdateInverse(var H: TSquare; const S, Y: TDoubleArray;
  R: Double);
var
  HY: TDoubleArray = nil;
  I, J: Integer;
  YHY: Double;
begin
  SetLength(HY, Length(S));
  for I := 0 to High(S) do
    HY[I] := DotProduct(H[I], Y);
  YHY := DotProduct(Y, HY);
  { the product multiplied out; as H is symmetric, one vector H Y is enough }
  for I := 0 to High(S) do
    for J := 0 to High(S) do
      H[I][J] := H[I][J] - R * (S[I] * HY[J] + HY[I] * S[J]) +
        R * (R * YHY + 1.0) * S[I] * S[J];
end;

function Bfgs(F: TObjective; const X0: TDoubleArray; Tolerance: Double;
  MaxIterations: Integer; Central: Boolean): TMinimum;
var
  Line: TLine;
  H: TSquare = nil;
  G, P, S, Y: TDoubleArray;
  Before, First, Slope0, Curvature, Size, Old: Double;
  Found: TStep;
  I, N: Integer;
begin
  N := Length(X0);
  if MaxIterations <= 0 then
    MaxIterations := 200 * N;
  Result.X := Copy(X0);
  Result.Iterations := 0;
  Result.Status := 0;
  P := nil;
  S := nil;
  Y := nil;
  SetLength(P, N);
  SetLength(S, N);
  SetLength(Y, N);
  SetLength(H, N, N);
  { without knowledge of the curvature the first direction is straight
    downhill }
  for I := 0 to N - 1 do
    H[I][I] := 1.0;
  Line := TLine.Create(F, Central);
  try
    Result.Value := F(X0);
    G := Line.GradientAt(X0, Result.Value);
    Size := LargestSize(G);
    { no value or no slope at the start: nothing can be done from here }
    if not (IsUsual(Result.Value) and IsUsual(Size)) then
    begin
      Result.Status := 3;
      Exit;
    end;
    { the first step is about 1 long }
    Before := Result.Value + System.Sqrt(DotProduct(G, G)) / 2.0;
    while (Size > Tolerance) and (Result.Iterations < MaxIterations) do
    begin
      { the direction: the inverse of the curvature times the slope }
      for I := 0 to N - 1 do
        P[I] := -DotProduct(H[I], G);
      Line.SetLine(Result.X, Copy(P));
      Slope0 := DotProduct(G, P);
      First := 1.0;
      { guess from the last gain how far the next step goes; SciPy adds the
        1.01 }
      if Slope0 <> 0.0 then
        First := Math.Min(1.0, 1.01 * 2.0 * (Result.Value - Before) /
          Slope0);
      if not IsUsual(First) or (First < 0.0) then
        First := 1.0;
      Old := Result.Value;
      { the careful search first, then the simple one }
      if not SearchWolfe1(Line, First, Old, Slope0, Found) and
        not SearchWolfe2(Line, First, Old, Slope0, Found) then
      { no step along this line lowers the value; the caller still gets the
        best point }
      begin
        Result.Status := 2;
        Exit;
      end;
      Before := Old;
      Result.Value := Found.F;
      { a new array, as the line keeps a reference to the old one }
      Result.X := Copy(Result.X);
      for I := 0 to N - 1 do
      begin
        { S is the move, and Y the change of the gradient on the way }
        S[I] := Found.S * P[I];
        Result.X[I] := Result.X[I] + S[I];
        Y[I] := Line.FGradient[I] - G[I];
      end;
      G := Line.FGradient;
      Inc(Result.Iterations);
      Size := LargestSize(G);
      if Size <= Tolerance then
        Exit;
      { the point did not move, so it will not move again }
      if Found.S * System.Sqrt(DotProduct(P, P)) <= 0.0 then
        Exit;
      Curvature := DotProduct(Y, S);
      { 1 / 0 is replaced by a large number, as in SciPy }
      if Curvature = 0.0 then
        UpdateInverse(H, S, Y, 1000.0)
      else
        UpdateInverse(H, S, Y, 1.0 / Curvature);
    end;
    if Result.Iterations >= MaxIterations then
      Result.Status := 1;
  finally
    Line.Free;
  end;
end;

{ ---- Nelder-Mead ---- }

function NelderMead(F: TObjective; const X0, Lower, Upper: TDoubleArray;
  Tolerance: Double; MaxIterations: Integer): TMinimum;
var
  N, I, J, Round, Best, Found, Second, Worst: Integer;
  Simplex: array of TDoubleArray = nil;
  Values, Sums, Centre, Reflected, Other: TDoubleArray;
  Expansion, Contraction, Shrinkage, V, VOther: Double;

  function Clamp(X: Double; K: Integer): Double;
  begin
    { a corner beyond a bound is moved onto it }
    Result := Math.Min(Math.Max(X, Lower[K]), Upper[K]);
  end;

  { Centre + Scale * (Target - Centre), within the bounds }
  function Move(const Target: TDoubleArray; Scale: Double): TDoubleArray;
  var
    K: Integer;
  begin
    Result := nil;
    SetLength(Result, N);
    for K := 0 to N - 1 do
      Result[K] := Clamp(Centre[K] + Scale * (Target[K] - Centre[K]), K);
  end;

  { The best corner, the worst and the one before it }
  procedure Order;
  var
    K: Integer;
  begin
    { one pass is enough: the corners need no complete order }
    Best := 0;
    Worst := 0;
    for K := 1 to N do
    begin
      if Values[K] < Values[Best] then
        Best := K;
      { of equal ones the last is the worst }
      if Values[K] >= Values[Worst] then
        Worst := K;
    end;
    Second := Best;
    for K := 0 to N do
      { the worst of the others }
      if (K <> Worst) and (Values[K] >= Values[Second]) then
        Second := K;
  end;

  function Spread: Double;
  var
    K: Integer;
    Mean: Double;
  begin
    Mean := 0.0;
    for K := 0 to N do
      Mean := Mean + Values[K];
    Mean := Mean / (N + 1);
    { a corner with an infinite or NaN value: the search is not over }
    if not IsUsual(Mean) then
      Exit(MathX.Inf);
    Result := 0.0;
    for K := 0 to N do
      Result := Result + Sqr(Values[K] - Mean);
    { the standard deviation of the values at the corners }
    Result := System.Sqrt(Result / (N + 1));
  end;

  procedure Put(Corner: Integer; const X: TDoubleArray; Value: Double);
  begin
    Simplex[Corner] := X;
    Values[Corner] := Value;
  end;

begin
  N := Length(X0);
  { factors that depend on the number of dimensions, which helps with many of
    them (Gao and Han) }
  Expansion := 1.0 + 2.0 / N;
  Contraction := 0.75 - 1.0 / (2 * N);
  Shrinkage := 1.0 - 1.0 / N;
  Values := nil;
  Centre := nil;
  Sums := nil;
  SetLength(Centre, N);
  SetLength(Values, N + 1);
  SetLength(Simplex, N + 1);
  { N + 1 corners: the start with one number changed in each, and the start
    itself }
  for I := 0 to N do
  begin
    SetLength(Sums, 0);
    { cleared and set again, so that each corner has its own array }
    SetLength(Sums, N);
    for J := 0 to N - 1 do
      Sums[J] := Clamp(X0[J], J);
    if I < N then
    begin
      { 5 percent more; a number that is 0 needs a step of its own }
      if Sums[I] = 0.0 then
        Sums[I] := 1e-4
      else
        Sums[I] := Sums[I] * 1.05;
      Sums[I] := Clamp(Sums[I], I);
    end;
    Simplex[I] := Sums;
    Values[I] := F(Sums);
    Sums := nil;
  end;

  Result.Status := 1;
  Result.Iterations := MaxIterations;
  Order;
  Found := Best;
  for Round := 1 to MaxIterations do
  begin
    { as in Python a better corner of the last step does not count }
    { so the best is noted before the step }
    Found := Best;
    if Spread < Tolerance then
    begin
      Result.Status := 0;
      Result.Iterations := Round;
      Break;
    end;
    { the centre of all corners but the worst }
    for J := 0 to N - 1 do
    begin
      V := 0.0;
      for I := 0 to N do
        V := V + Simplex[I][J];
      Centre[J] := (V - Simplex[Worst][J]) / N;
    end;
    { mirror the worst corner at the centre }
    Reflected := Move(Simplex[Worst], -1.0);
    V := F(Reflected);
    { better than the second worst: take it }
    if (Values[Best] <= V) and (V < Values[Second]) then
      Put(Worst, Reflected, V)
    { better than all: try to go further the same way }
    else if V < Values[Best] then
    begin
      Other := Move(Reflected, Expansion);
      VOther := F(Other);
      if VOther < V then
        Put(Worst, Other, VOther)
      else
        Put(Worst, Reflected, V);
    end
    { still poor: try a point closer to the centre, on the better side of it }
    else
    begin
      if (Values[Second] <= V) and (V < Values[Worst]) then
      begin
        Other := Move(Reflected, Contraction);
        VOther := F(Other);
        if VOther <= V then
        begin
          Put(Worst, Other, VOther);
          Order;
          Continue;
        end;
      end
      else
      { the mirrored point is even worse, so stay on the side of the worst
        corner }
      begin
        Other := Move(Reflected, -Contraction);
        VOther := F(Other);
        if VOther < Values[Worst] then
        begin
          Put(Worst, Other, VOther);
          Order;
          Continue;
        end;
      end;
      { nothing helped: all corners move towards the best one }
      for I := 0 to N do
        if I <> Best then
        begin
          for J := 0 to N - 1 do
            Simplex[I][J] := Clamp(Simplex[Best][J] + Shrinkage *
              (Simplex[I][J] - Simplex[Best][J]), J);
          Values[I] := F(Simplex[I]);
        end;
    end;
    Order;
  end;
  Result.X := Simplex[Found];
  Result.Value := Values[Found];
end;

function NelderMeadPlain(F: TObjective; const X0: TDoubleArray;
  Tolerance: Double; MaxIterations: Integer): TMinimum;
var
  Corners: array of TDoubleArray = nil;
  Values, Centre, Tried, Other: TDoubleArray;
  Value, OtherValue: Double;
  N, I, J, Round: Integer;

  { Sorts the corners by their value, equal ones in their old order }
  procedure Sort;
  var
    Held: TDoubleArray;
    HeldValue: Double;
    A, B: Integer;
  begin
    { insertion sort; after most steps only one corner is out of place }
    for A := 1 to N do
    begin
      Held := Corners[A];
      HeldValue := Values[A];
      B := A - 1;
      while (B >= 0) and (Values[B] > HeldValue) do
      begin
        Corners[B + 1] := Corners[B];
        Values[B + 1] := Values[B];
        Dec(B);
      end;
      Corners[B + 1] := Held;
      Values[B + 1] := HeldValue;
    end;
  end;

  { Is the simplex small, in place and in value? }
  function Small: Boolean;
  var
    A, K: Integer;
  begin
    Result := False;
    for A := 1 to N do
    begin
      { written with "not" so that NaN is not small }
      if not (Values[A] - Values[0] <= Tolerance) then
        Exit;
      for K := 0 to N - 1 do
        if not (Abs(Corners[A][K] - Corners[0][K]) <= Tolerance) then
          Exit;
    end;
    Result := True;
  end;

  { Away from the worst corner by Scale, seen from the centre }
  function Beyond(Scale: Double): TDoubleArray;
  var
    K: Integer;
  begin
    Result := nil;
    SetLength(Result, N);
    for K := 0 to N - 1 do
      { Centre + Scale * (Centre - worst corner) }
      Result[K] := (1.0 + Scale) * Centre[K] - Scale * Corners[N][K];
  end;

  function ValueAt(const X: TDoubleArray): Double;
  begin
    Result := F(X);
    { so that a point without a value is always the worst }
    if Math.IsNan(Result) then
      Result := MathX.Inf;
  end;

begin
  N := Length(X0);
  if MaxIterations <= 0 then
    MaxIterations := 200 * N;
  SetLength(Corners, N + 1);
  Values := nil;
  SetLength(Values, N + 1);
  { the start, and N corners with one number changed by 5 percent }
  for I := 0 to N do
  begin
    Corners[I] := Copy(X0);
    if I > 0 then
      if X0[I - 1] <> 0.0 then
        Corners[I][I - 1] := 1.05 * X0[I - 1]
      else
        Corners[I][I - 1] := 0.00025;
    Values[I] := ValueAt(Corners[I]);
  end;
  Sort;
  Centre := nil;
  SetLength(Centre, N);
  Round := 1;
  while (Round < MaxIterations) and not Small do
  begin
    { the centre of all corners but the last, which is the worst }
    for J := 0 to N - 1 do
    begin
      Centre[J] := 0.0;
      for I := 0 to N - 1 do
        Centre[J] := Centre[J] + Corners[I][J];
      Centre[J] := Centre[J] / N;
    end;
    { the mirrored corner }
    Tried := Beyond(1.0);
    Value := ValueAt(Tried);
    { the best so far: try twice as far }
    if Value < Values[0] then
    begin
      Other := Beyond(2.0);
      OtherValue := ValueAt(Other);
      if OtherValue < Value then
      begin
        Tried := Other;
        Value := OtherValue;
      end;
    end
    { not better than the second worst: try halfway }
    else if Value >= Values[N - 1] then
    begin
      { on the side of the mirrored corner when that was better than the worst
        }
      if Value < Values[N] then
      begin
        Tried := Beyond(0.5);
        OtherValue := ValueAt(Tried);
        if OtherValue > Value then
          Tried := nil;
      end
      else
      { on the side of the worst corner otherwise }
      begin
        Tried := Beyond(-0.5);
        OtherValue := ValueAt(Tried);
        if OtherValue >= Values[N] then
          Tried := nil;
      end;
      Value := OtherValue;
    end;
    { also when the mirrored corner was neither very good nor poor }
    if Tried <> nil then
    begin
      Corners[N] := Tried;
      Values[N] := Value;
    end
    else
      { nothing helped: everything moves towards the best corner }
      for I := 1 to N do
      begin
        Tried := nil;
        SetLength(Tried, N);
        for J := 0 to N - 1 do
          Tried[J] := Corners[0][J] + 0.5 * (Corners[I][J] - Corners[0][J]);
        Corners[I] := Tried;
        Values[I] := ValueAt(Tried);
      end;
    Inc(Round);
    Sort;
  end;
  Result.X := Corners[0];
  Result.Value := Values[0];
  Result.Iterations := Round;
  { 1 when it ran out of rounds }
  Result.Status := Ord(Round >= MaxIterations);
end;

end.
