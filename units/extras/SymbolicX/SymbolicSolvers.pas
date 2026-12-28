unit SymbolicSolvers;

{ SymbolicSolvers - equations and systems of equations with the expressions
  of SymbolicX, after sympy.solvers and sympy.polys.polyroots (sympy 1.14.0,
  Copyright (c) 2006-2023 SymPy Development Team, BSD licence,
  LICENSE-sympy.txt; units/extras).

    SymbolicSolvers.Solve(ParseExpr('x**2 - 2'), X)     -sqrt(2), sqrt(2)
    SymbolicSolvers.Solve(ParseExpr('a*x + b'), X)      -b/a
    SymbolicSolvers.SolveSystem([X + Y - 3, X - Y - 1], [X, Y])   2, 1

  An expression stands for the equation expression = 0, as in sympy. Solve
  finds the roots of polynomials up to the fourth degree and of many higher
  ones, and solves equations with fractions, roots, powers, exp, log and
  trigonometric functions. Each solution of an equation with roots or
  functions is put into the equation again; what does not fit is left out.

  As in sympy, an equation with sin, cos or tan has endless solutions, of
  which one period is given: Solve(sin(x)) is 0 and pi.

  ESolveError is raised when no way to solve the equation is known, so an empty
  result does mean that there is no solution (or that every value is one, as
  for 0 = 0: sympy gives an empty list there too).

  Differences: the three real roots of a cubic are given with cos and acos,
  sympy writes them with cube roots of complex numbers (its option
  trig=True does it this way). There is no RootOf for the roots that have
  no formula, and no LambertW for x*exp(x) = 1: ESolveError; NRoots and
  FindRoot give the numbers. No inequalities. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, BigNum, Fractions, CMath, SymbolicX, SymbolicPolys,
  SymbolicSimplify;

type
  { no way to solve it is known }
  ESolveError = class(ESymbolicError);

  TSymbolicRoot = record
    Value: TExpr;
    { how often it is a root }
    Count: Integer;
  end;
  TSymbolicRoots = array of TSymbolicRoot;
  { the values of the unknowns, one row for each solution }
  TSolutions = array of TExprArray;
  TComplexArray = array of TComplex;

{ solve(F, X): the values of X for which F is 0 }
function Solve(const F, X: TExpr): TExprArray; overload;
{ solve(Eq(Left, Right), X) }
function Solve(const Left, Right, X: TExpr): TExprArray; overload;
{ solve([...], [...]): all equations at once. An unknown that can have any
  value stands for itself in the row }
function SolveSystem(const Equations, Unknowns: array of TExpr): TSolutions;
{ roots(): the roots of a polynomial and how often each is one }
function PolyRoots(const F, X: TExpr): TSymbolicRoots;
{ Poly(F, X).nroots(): all roots of a polynomial with numbers as coefficients,
  as Doubles; the real ones first }
function NRoots(const F, X: TExpr): TComplexArray;
{ nsolve(F, X, Start): a value of X near Start for which F is 0, by Newton's
  method }
function FindRoot(const F, X: TExpr; Start: Double): Double;

{ ---- for the units of this directory ---- }

{ linear equations, one in each row: the numbers before the unknowns, and
  last what they add up to. Empty when they cannot all be true }
function SolveLinear(Rows: TSolutions; const Unknowns: array of TExpr):
  TSolutions;
{ the square root of a product, with the even powers taken out: a*sqrt(b)
  for a**2*b, also when a may be negative }
function RootOfProduct(const F: TExpr): TExpr;

implementation

const
  { an equation may need others to be solved first, but not without end }
  MAX_DEPTH = 24;

function One: TExpr; inline;
begin
  Result := SymbolicX.Whole(1);
end;

function Inverse(const F: TExpr): TExpr; inline;
begin
  Result := SymbolicX.PowOf(F, SymbolicX.Whole(-1));
end;

function IsNegative(const F: TExpr): Boolean;
begin
  Result := SymbolicX.SignsOf(F) = [sgNegative];
end;

function IsPositive(const F: TExpr): Boolean;
begin
  Result := SymbolicX.SignsOf(F) = [sgPositive];
end;

procedure Unsolved(const F: TExpr);
begin
  raise ESolveError.Create('no way is known to solve ' + F.ToString +
    ' = 0');
end;

{ a new one, when no solution in List is the same }
procedure AddSolution(var List: TExprArray; const F: TExpr);
var
  K: Integer;
begin
  for K := 0 to High(List) do
    if List[K] = F then
      Exit;
  SymbolicX.AppendExpr(List, F);
end;

procedure AddSolutions(var List: TExprArray; const More: TExprArray);
var
  K: Integer;
begin
  for K := 0 to High(More) do
    AddSolution(List, More[K]);
end;

procedure SortSolutions(var List: TExprArray);
var
  K, J: Integer;
  T: TExpr;
begin
  for K := 1 to High(List) do
  begin
    T := List[K];
    J := K - 1;
    while (J >= 0) and (SymbolicX.SortKeyCompare(List[J], T) > 0) do
    begin
      List[J + 1] := List[J];
      Dec(J);
    end;
    List[J + 1] := T;
  end;
end;

{ ---- the roots of polynomials ---- }

{ exp(2*pi*I*K/N) as a sum }
function UnitRoot(K, N: Int64): TExpr;
var
  A: TExpr;
begin
  A := SymbolicX.Rational(2 * K, N) * SymbolicX.Pi;
  Result := SymbolicX.Cos(A) + SymbolicX.I * SymbolicX.Sin(A);
end;

function RootOfProduct(const F: TExpr): TExpr;
var
  Args, Outs, Rest: TExprArray;
  B, X: TExpr;
  K: Integer;
begin
  if (F.Kind <> ekNumber) and IsNegative(F) then
    Exit(SymbolicX.I * RootOfProduct(-F));
  Outs := nil;
  Rest := nil;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, X);
    X := X / SymbolicX.Whole(2);
    if X.IsInteger and (Args[K].Kind = ekPow) then
      SymbolicX.AppendExpr(Outs, SymbolicX.PowOf(B, X))
    else
      SymbolicX.AppendExpr(Rest, Args[K]);
  end;
  SymbolicX.AppendExpr(Outs, SymbolicX.Sqrt(SymbolicX.MulOf(Rest)));
  Result := SymbolicX.MulOf(Outs);
end;

{ a coefficient in a short form }
function Tidy(const F: TExpr): TExpr;
begin
  if F.Kind = ekNumber then
    Exit(F);
  try
    if SymbolicX.IsConstantExpr(F) then
      Result := SymbolicSimplify.Simplify(F)
    else
      Result := SymbolicPolys.Factor(F);
  except
    on EPolyLimit do
      Result := F;
  end;
end;

function IsZeroValue(const F: TExpr): Boolean;
begin
  Result := F.IsZero or ((F.Kind <> ekNumber) and
    SymbolicPolys.IsZeroFraction(F));
end;

{ the roots of a polynomial with the coefficients C, lowest first; False when
  no formula is known for them }
function RootsOf(const C: TExprArray; out List: TExprArray): Boolean; forward;

{ A*x**2 + B*x + C }
procedure QuadraticRoots(const A, B, C: TExpr; out R0, R1: TExpr);
var
  D, H, S: TExpr;
begin
  if B.IsZero then
  begin
    S := RootOfProduct(Tidy(-C / A));
    R0 := -S;
    R1 := S;
    Exit;
  end;
  H := Tidy(-B / (SymbolicX.Whole(2) * A));
  D := Tidy(B * B - SymbolicX.Whole(4) * A * C);
  D := SymbolicSimplify.FactorTerms(RootOfProduct(D) /
    (SymbolicX.Whole(2) * A));
  R0 := H - D;
  R1 := H + D;
  if IsNegative(A) then
  begin
    H := R0;
    R0 := R1;
    R1 := H;
  end;
end;

{ x**N = A }
procedure BinomialRoots(const A: TExpr; N: Integer; var List: TExprArray);
var
  Alpha, X: TExpr;
  K: Integer;
begin
  X := SymbolicX.Rational(1, N);
  if IsNegative(A) then
    { with the angle pi/N }
    Alpha := SymbolicX.PowOf(-A, X)
  else
    Alpha := SymbolicX.PowOf(A, X);
  for K := 0 to N - 1 do
    if IsNegative(A) then
      SymbolicX.AppendExpr(List, SymbolicPolys.Expand(Alpha *
        UnitRoot(2 * K + 1, 2 * N)))
    else
      SymbolicX.AppendExpr(List, SymbolicPolys.Expand(Alpha *
        UnitRoot(K, N)));
end;

{ x**3 + A*x**2 + B*x + C }
procedure CubicRoots(const A, B, C: TExpr; var List: TExprArray);
var
  P, Q, D, U, W, S, Third, D0, D1: TExpr;
  K: Integer;
  Omega: array[0..2] of TExpr;
begin
  Third := A / SymbolicX.Whole(3);
  P := Tidy(B - A * Third);
  Q := Tidy(C - Third * B + SymbolicX.Rational(2, 27) *
    SymbolicX.PowOf(A, SymbolicX.Whole(3)));
  S := SymbolicX.I * SymbolicX.Sqrt(SymbolicX.Whole(3)) /
    SymbolicX.Whole(2);
  Omega[0] := One;
  Omega[1] := SymbolicX.Rational(-1, 2) + S;
  Omega[2] := SymbolicX.Rational(-1, 2) - S;
  if IsZeroValue(P) then
  begin
    BinomialRoots(-Q, 3, List);
    for K := High(List) - 2 to High(List) do
      List[K] := List[K] - Third;
    Exit;
  end;
  if IsZeroValue(Q) then
  begin
    W := RootOfProduct(Tidy(-P));
    SymbolicX.AppendExpr(List, -Third);
    SymbolicX.AppendExpr(List, -W - Third);
    SymbolicX.AppendExpr(List, W - Third);
    Exit;
  end;
  { Q**2/4 + P**3/27: negative when there are three real roots }
  D := Tidy(Q * Q / SymbolicX.Whole(4) + SymbolicX.PowOf(P,
    SymbolicX.Whole(3)) / SymbolicX.Whole(27));
  if IsNegative(D) and SymbolicX.IsReal(P) and SymbolicX.IsReal(Q) then
  begin
    W := SymbolicX.Acos(SymbolicSimplify.RadSimp(SymbolicX.Rational(3, 2) *
      Q / P * SymbolicX.Sqrt(SymbolicX.Whole(-3) / P)));
    U := SymbolicX.Whole(2) * SymbolicX.Sqrt(-P / SymbolicX.Whole(3));
    for K := 0 to 2 do
      SymbolicX.AppendExpr(List, U * SymbolicX.Cos(W / SymbolicX.Whole(3) -
        SymbolicX.Rational(2 * K, 3) * SymbolicX.Pi) - Third);
    Exit;
  end;
  if IsNegative(Q) then
  begin
    U := -SymbolicX.PowOf(-Q / SymbolicX.Whole(2) + SymbolicX.Sqrt(D),
      SymbolicX.Rational(1, 3));
    for K := 0 to 2 do
    begin
      W := U * Omega[K];
      SymbolicX.AppendExpr(List, -W + P / SymbolicX.Whole(3) / W - Third);
    end;
    Exit;
  end;
  D0 := A * A - SymbolicX.Whole(3) * B;
  D1 := SymbolicX.Whole(2) * SymbolicX.PowOf(A, SymbolicX.Whole(3)) -
    SymbolicX.Whole(9) * A * B + SymbolicX.Whole(27) * C;
  W := SymbolicX.PowOf((D1 + SymbolicX.Sqrt(D1 * D1 - SymbolicX.Whole(4) *
    SymbolicX.PowOf(D0, SymbolicX.Whole(3)))) / SymbolicX.Whole(2),
    SymbolicX.Rational(1, 3));
  for K := 0 to 2 do
    SymbolicX.AppendExpr(List, -(A + Omega[K] * W + D0 / W / Omega[K]) /
      SymbolicX.Whole(3));
end;

{ x**4 + A*x**3 + B*x**2 + C*x + D, with D <> 0 }
procedure QuarticRoots(const A, B, C, D: TExpr; var List: TExprArray);
var
  E, F, G, M, Quarter, P, Q, R, W, U, Y, S1, S2, Z0, Z1, Best, V: TExpr;
  Roots: TExprArray;
  K, J: Integer;
begin
  { x**2 + D/x**2 and x + (C/A)/x: two quadratic equations }
  if not A.IsZero then
  begin
    M := Tidy(C / A);
    if IsZeroValue(M * M - D) then
    begin
      QuadraticRoots(One, A, B - SymbolicX.Whole(2) * M, Z0, Z1);
      for K := 0 to 1 do
      begin
        V := Z0;
        if K = 1 then
          V := Z1;
        QuadraticRoots(One, -V, M, S1, S2);
        SymbolicX.AppendExpr(List, S1);
        SymbolicX.AppendExpr(List, S2);
      end;
      Exit;
    end;
  end;
  { without the cubic term: x**4 + E*x**2 + F*x + G }
  Quarter := A / SymbolicX.Whole(4);
  E := Tidy(B - SymbolicX.Rational(3, 8) * A * A);
  F := Tidy(C + A * (A * A / SymbolicX.Whole(8) - B / SymbolicX.Whole(2)));
  G := Tidy(D - Quarter * (A * (SymbolicX.Rational(3, 64) * A * A - B /
    SymbolicX.Whole(4)) + C));
  if IsZeroValue(F) then
  begin
    QuadraticRoots(One, E, G, Z0, Z1);
    S1 := SymbolicSimplify.SqrtDenest(RootOfProduct(Z0));
    S2 := SymbolicSimplify.SqrtDenest(RootOfProduct(Z1));
    SymbolicX.AppendExpr(List, -S1 - Quarter);
    SymbolicX.AppendExpr(List, -S2 - Quarter);
    SymbolicX.AppendExpr(List, S1 - Quarter);
    SymbolicX.AppendExpr(List, S2 - Quarter);
    Exit;
  end;
  if IsZeroValue(G) then
  begin
    SymbolicX.AppendExpr(List, -Quarter);
    J := Length(List);
    CubicRoots(SymbolicX.Whole(0), E, F, List);
    for K := J to High(List) do
      List[K] := List[K] - Quarter;
    Exit;
  end;
  { Descartes and Euler: a resolvent with a rational root }
  if (E.Kind = ekNumber) and (F.Kind = ekNumber) and (G.Kind = ekNumber) then
  begin
    Y := SymbolicX.Symbol('_y');
    Roots := nil;
    P := SymbolicPolys.Factor(SymbolicX.Whole(64) * SymbolicX.PowOf(Y,
      SymbolicX.Whole(3)) + SymbolicX.Whole(32) * E * Y * Y +
      (SymbolicX.Whole(4) * E * E - SymbolicX.Whole(16) * G) * Y - F * F);
    Best := SymbolicX.Whole(0);
    Roots := SymbolicX.FactorsOf(P);
    for K := 0 to High(Roots) do
    begin
      SymbolicX.AsBaseExp(Roots[K], P, Q);
      if SymbolicPolys.Degree(P, Y) = 1 then
      begin
        Q := -SymbolicX.Subs(P, Y, SymbolicX.Whole(0)) /
          SymbolicX.Diff(P, Y);
        if Best.IsZero or IsPositive(Q - Best) then
          Best := Q;
      end;
    end;
    if not Best.IsZero then
    begin
      W := SymbolicX.Sqrt(Best);
      Q := -F * W / (SymbolicX.Whole(4) * Best);
      P := -Best - E / SymbolicX.Whole(2);
      S1 := SymbolicX.Sqrt(P + Q);
      S2 := SymbolicX.Sqrt(P - Q);
      SymbolicX.AppendExpr(List, W - S1 - Quarter);
      SymbolicX.AppendExpr(List, -W - S2 - Quarter);
      SymbolicX.AppendExpr(List, -W + S2 - Quarter);
      SymbolicX.AppendExpr(List, W + S1 - Quarter);
      Exit;
    end;
  end;
  { Ferrari }
  P := Tidy(-E * E / SymbolicX.Whole(12) - G);
  Q := Tidy(-SymbolicX.PowOf(E, SymbolicX.Whole(3)) / SymbolicX.Whole(108) +
    E * G / SymbolicX.Whole(3) - F * F / SymbolicX.Whole(8));
  if IsZeroValue(P) then
    Y := SymbolicX.Rational(-5, 6) * E - SymbolicX.PowOf(Q,
      SymbolicX.Rational(1, 3))
  else
  begin
    R := -Q / SymbolicX.Whole(2) + SymbolicX.Sqrt(Q * Q /
      SymbolicX.Whole(4) + SymbolicX.PowOf(P, SymbolicX.Whole(3)) /
      SymbolicX.Whole(27));
    U := SymbolicX.PowOf(R, SymbolicX.Rational(1, 3));
    Y := SymbolicX.Rational(-5, 6) * E + U - P / U / SymbolicX.Whole(3);
  end;
  W := SymbolicX.Sqrt(E + SymbolicX.Whole(2) * Y);
  for K := 0 to 1 do
  begin
    V := SymbolicX.Whole(2 * K - 1);
    R := SymbolicX.Sqrt(-(SymbolicX.Whole(3) * E + SymbolicX.Whole(2) * Y +
      V * SymbolicX.Whole(2) * F / W));
    SymbolicX.AppendExpr(List, (V * W + R) / SymbolicX.Whole(2) - Quarter);
    SymbolicX.AppendExpr(List, (V * W - R) / SymbolicX.Whole(2) - Quarter);
  end;
end;

{ whether the polynomial has only roots of x**N = 1, each once; it has whole
  coefficients and no factor }
function CyclotomicOrder(const C: TExprArray): Integer;
var
  K, J, D, Totient, M, P: Integer;
  Power, Q, R: TExprArray;
begin
  Result := 0;
  D := High(C);
  if not C[D].IsOne or not (C[0].IsOne) then
    Exit;
  for K := 0 to D do
    if not C[K].IsInteger or not (C[K] = C[D - K]) then
      Exit;
  for K := D + 1 to 6 * D + 6 do
  begin
    { phi(K) = D }
    Totient := K;
    M := K;
    P := 2;
    while M > 1 do
    begin
      if M mod P = 0 then
      begin
        Totient := Totient div P * (P - 1);
        while M mod P = 0 do
          M := M div P;
      end;
      Inc(P);
    end;
    if Totient <> D then
      Continue;
    Power := nil;
    SetLength(Power, K + 1);
    for J := 0 to K do
      Power[J] := SymbolicX.Whole(0);
    Power[0] := SymbolicX.Whole(-1);
    Power[K] := One;
    SymbolicPolys.UDivMod(Power, C, Q, R);
    if Length(R) = 0 then
      Exit(K);
  end;
end;

{ x**M times a polynomial in x + 1/x: the coefficients of that one }
function HalfPalindrome(const C: TExprArray): TExprArray;
var
  Rest, Power, T: TExprArray;
  M, K, J: Integer;
begin
  { x**k + 1/x**k is a polynomial in y = x + 1/x: take away
    C[M + k]*(x + 1/x)**k from the highest k on }
  M := High(C) div 2;
  Rest := Copy(C);
  Result := nil;
  SetLength(Result, M + 1);
  for K := M downto 0 do
  begin
    Result[K] := Rest[M + K];
    { (x**2 + 1)**K*x**(M - K) }
    Power := nil;
    SymbolicX.AppendExpr(Power, Rest[M + K]);
    T := nil;
    SymbolicX.AppendExpr(T, One);
    SymbolicX.AppendExpr(T, SymbolicX.Whole(0));
    SymbolicX.AppendExpr(T, One);
    for J := 1 to K do
      Power := SymbolicPolys.UMul(Power, T);
    for J := 0 to High(Power) do
      Rest[M - K + J] := SymbolicPolys.Normal(Rest[M - K + J] - Power[J]);
  end;
end;

function RootsOf(const C: TExprArray; out List: TExprArray): Boolean;
var
  K, N, Step, Low: Integer;
  A, B, Z0, Z1: TExpr;
  M, Sub, Half: TExprArray;
  Same: Boolean;

  { the greatest common divisor of the exponents }
  function Gcd(X, Y: Integer): Integer;
  var
    T: Integer;
  begin
    while Y <> 0 do
    begin
      T := X mod Y;
      X := Y;
      Y := T;
    end;
    Result := X;
  end;

begin
  List := nil;
  Result := True;
  Low := 0;
  while (Low < High(C)) and C[Low].IsZero do
    Inc(Low);
  if Low > 0 then
  begin
    Result := RootsOf(Copy(C, Low, Length(C)), List);
    SymbolicX.AppendExpr(List, SymbolicX.Whole(0));
    Exit;
  end;
  N := High(C);
  if N <= 0 then
    Exit;
  if N = 1 then
  begin
    SymbolicX.AppendExpr(List, Tidy(-C[0] / C[1]));
    Exit;
  end;
  if N = 2 then
  begin
    QuadraticRoots(C[2], C[1], C[0], Z0, Z1);
    SymbolicX.AppendExpr(List, Z0);
    SymbolicX.AppendExpr(List, Z1);
    Exit;
  end;
  { 1 in front }
  M := nil;
  SetLength(M, N + 1);
  Step := 0;
  for K := 0 to N do
  begin
    M[K] := SymbolicPolys.Normal(C[K] / C[N]);
    if not M[K].IsZero then
      Step := Gcd(K, Step);
  end;
  M[N] := One;
  if Step = N then
  begin
    BinomialRoots(-M[0], N, List);
    Exit;
  end;
  if (Step > 1) and (N <> 4) then
  begin
    { a polynomial in x**Step }
    Sub := nil;
    for K := 0 to N div Step do
      SymbolicX.AppendExpr(Sub, C[K * Step]);
    Result := RootsOf(Sub, Half);
    for K := 0 to High(Half) do
      if Step = 2 then
      begin
        A := SymbolicSimplify.SqrtDenest(RootOfProduct(Half[K]));
        SymbolicX.AppendExpr(List, -A);
        SymbolicX.AppendExpr(List, A);
      end
      else
        BinomialRoots(Half[K], Step, List);
    Exit;
  end;
  { (x + B)**N = A and the like }
  if N > 4 then
  begin
    K := CyclotomicOrder(M);
    if K > 0 then
    begin
      for Low := 1 to K - 1 do
        if Gcd(K, Low) = 1 then
          SymbolicX.AppendExpr(List, UnitRoot(Low, K));
      Exit;
    end;
    B := M[N - 1] / SymbolicX.Whole(N);
    if not B.IsZero then
    begin
      { x - B for x }
      Sub := nil;
      Half := nil;
      SymbolicX.AppendExpr(Half, -B);
      SymbolicX.AppendExpr(Half, One);
      for K := N downto 0 do
      begin
        Sub := SymbolicPolys.UMul(Sub, Half);
        if Length(Sub) = 0 then
          SetLength(Sub, 1);
        Sub[0] := SymbolicPolys.Normal(Sub[0] + M[K]);
        Sub := SymbolicPolys.UTrim(Sub);
      end;
      Step := 0;
      for K := 0 to High(Sub) do
        if not Sub[K].IsZero then
          Step := Gcd(K, Step);
      if Step > 1 then
      begin
        Result := RootsOf(Sub, List);
        for K := 0 to High(List) do
          List[K] := List[K] - B;
        Exit;
      end;
    end;
    Same := not Odd(N);
    for K := 0 to N do
      Same := Same and (M[K] = M[N - K]);
    if Same then
    begin
      Result := RootsOf(HalfPalindrome(M), Half);
      for K := 0 to High(Half) do
      begin
        { x + 1/x = Half[K] }
        QuadraticRoots(One, -Half[K], One, Z0, Z1);
        SymbolicX.AppendExpr(List, Z0);
        SymbolicX.AppendExpr(List, Z1);
      end;
      Exit;
    end;
  end;
  case N of
    3: CubicRoots(M[2], M[1], M[0], List);
    4: QuarticRoots(M[3], M[2], M[1], M[0], List);
  else
    Result := False;
  end;
end;

function PolyRoots(const F, X: TExpr): TSymbolicRoots;
var
  C: TExpr;
  Factors: TExprFactors;
  List: TExprArray;
  K, J: Integer;
begin
  Result := nil;
  if not SymbolicX.Has(F, X) then
    Exit;
  Factors := SymbolicPolys.FactorList(F, C);
  for K := 0 to High(Factors) do
  begin
    if not SymbolicX.Has(Factors[K].Expr, X) then
      Continue;
    if not RootsOf(SymbolicPolys.Coefficients(Factors[K].Expr, X),
      List) then
      raise ESolveError.Create('there is no formula for the roots of ' +
        Factors[K].Expr.ToString + '; NRoots gives the numbers');
    for J := 0 to High(List) do
    begin
      SetLength(Result, Length(Result) + 1);
      if SymbolicPolys.Degree(Factors[K].Expr, X) <= 2 then
        List[J] := SymbolicSimplify.Simplify(List[J]);
      Result[High(Result)].Value := List[J];
      Result[High(Result)].Count := Factors[K].Count;
    end;
  end;
end;

{ ---- one equation ---- }

{ whether the solution V fits into F = 0 where Den may not be 0. What cannot be
  decided, because of other symbols, fits }
function Fits(const F, Den, X, V: TExpr): Boolean;
var
  G: TExpr;
  Zeros, Others: Integer;
begin
  if V.IsConstant('nan') or V.IsConstant('zoo') or V.IsConstant('oo') or
    V.IsConstant('-oo') then
    Exit(False);
  if not Den.IsOne then
  begin
    G := SymbolicX.Subs(Den, X, V);
    if SymbolicSimplify.IsZeroForm(G) then
      Exit(False);
    SymbolicSimplify.CountZeros(G, Zeros, Others);
    if (Zeros > 0) and (Others = 0) then
      Exit(False);
  end;
  G := SymbolicX.Subs(F, X, V);
  if G.IsZero then
    Exit(True);
  SymbolicSimplify.CountZeros(G, Zeros, Others);
  Result := (Zeros > 0) or (Others = 0);
end;

function SolveAny(const F, X: TExpr; Depth: Integer): TExprArray; forward;

{ the arguments of f in f(argument) = V, or [] when there are none }
function InverseValues(const Name: string; const V: TExpr): TExprArray;
var
  Pi, Two: TExpr;
begin
  Result := nil;
  Pi := SymbolicX.Pi;
  Two := SymbolicX.Whole(2);
  case Name of
    'sin':
      begin
        AddSolution(Result, SymbolicX.Asin(V));
        AddSolution(Result, Pi - SymbolicX.Asin(V));
      end;
    'cos':
      begin
        AddSolution(Result, SymbolicX.Acos(V));
        AddSolution(Result, Two * Pi - SymbolicX.Acos(V));
      end;
    'tan': AddSolution(Result, SymbolicX.Atan(V));
    'cot':
      if V.IsZero then
        AddSolution(Result, Pi / Two)
      else
        AddSolution(Result, SymbolicX.Atan(Inverse(V)));
    'csc':
      if not V.IsZero then
        Result := InverseValues('sin', Inverse(V));
    'sec':
      if not V.IsZero then
        Result := InverseValues('cos', Inverse(V));
    'asin': AddSolution(Result, SymbolicX.Sin(V));
    'acos': AddSolution(Result, SymbolicX.Cos(V));
    'atan': AddSolution(Result, SymbolicX.Tan(V));
    'sinh': AddSolution(Result, SymbolicX.Asinh(V));
    'cosh':
      begin
        AddSolution(Result, SymbolicX.Acosh(V));
        AddSolution(Result, -SymbolicX.Acosh(V));
      end;
    'tanh': AddSolution(Result, SymbolicX.Atanh(V));
    'coth': AddSolution(Result, SymbolicX.Atanh(Inverse(V)));
    'asinh': AddSolution(Result, SymbolicX.Sinh(V));
    'acosh': AddSolution(Result, SymbolicX.Cosh(V));
    'atanh': AddSolution(Result, SymbolicX.Tanh(V));
    'log': AddSolution(Result, SymbolicX.Exp(V));
    'exp':
      if not V.IsZero then
        AddSolution(Result, SymbolicX.Log(V));
    'Abs':
      begin
        AddSolution(Result, -V);
        AddSolution(Result, V);
      end;
  else
    raise ESolveError.Create('no inverse is known for ' + Name);
  end;
end;

{ the values of X for which G, which has X inside, is V }
function Invert(const G, V, X: TExpr; Depth: Integer): TExprArray;
var
  B, E: TExpr;
  Args: TExprArray;
  K: Integer;
begin
  Result := nil;
  if G = X then
  begin
    AddSolution(Result, V);
    Exit;
  end;
  if G.Kind = ekFunction then
  begin
    if G.IsFunction('exp') and SymbolicX.Has(G.Arg(0), SymbolicX.I) then
      { exp(I*x) = V }
      AddSolutions(Result, SolveAny(G.Arg(0) - SymbolicX.Log(V), X,
        Depth + 1))
    else
    begin
      Args := InverseValues(G.Name, V);
      for K := 0 to High(Args) do
        AddSolutions(Result, SolveAny(G.Arg(0) - Args[K], X, Depth + 1));
    end;
    Exit;
  end;
  if G.Kind = ekPow then
  begin
    B := G.Arg(0);
    E := G.Arg(1);
    if not SymbolicX.Has(E, X) then
      Exit(SolveAny(B - SymbolicX.PowOf(V, Inverse(E)), X, Depth + 1));
    if not SymbolicX.Has(B, X) then
    begin
      if V.IsZero then
        Exit;
      Exit(SolveAny(E - SymbolicSimplify.Simplify(SymbolicPolys.ExpandLog(
        SymbolicX.Log(V) / SymbolicX.Log(B))), X, Depth + 1));
    end;
  end;
  if G.Kind in [ekAdd, ekMul] then
    Exit(SolveAny(G - V, X, Depth + 1));
  Unsolved(G - V);
end;

{ the functions with X inside }
procedure FunctionsWith(const F, X: TExpr; var Parts: TExprArray);
var
  K: Integer;
begin
  if not SymbolicX.Has(F, X) then
    Exit;
  if F.Kind = ekFunction then
  begin
    AddSolution(Parts, F);
    Exit;
  end;
  for K := 0 to F.ArgCount - 1 do
    FunctionsWith(F.Arg(K), X, Parts);
end;

function IsCircular(const F: TExpr): Boolean;
begin
  Result := F.IsFunction('sin') or F.IsFunction('cos') or
    F.IsFunction('tan') or F.IsFunction('cot') or F.IsFunction('sec') or
    F.IsFunction('csc');
end;

{ sin(x) and cos(x) with t for tan(x/2) }
threadvar
  HalfTan: TExpr;

function HalfTanRule(const F: TExpr; out R: TExpr): Boolean;
var
  T, S, C: TExpr;
begin
  Result := IsCircular(F);
  if not Result then
    Exit;
  T := HalfTan;
  S := SymbolicX.Whole(2) * T / (One + T * T);
  C := (One - T * T) / (One + T * T);
  case F.Name of
    'sin': R := S;
    'cos': R := C;
    'tan': R := S / C;
    'cot': R := C / S;
    'sec': R := Inverse(C);
    'csc': R := Inverse(S);
  end;
end;

{ equations with several of sin, cos, tan of one angle; False when it is
  another one }
function SolveCircular(const F, X: TExpr; const Parts: TExprArray;
  Depth: Integer; out List: TExprArray): Boolean;
var
  K: Integer;
  A, G, T, S, C: TExpr;
  Values, Terms: TExprArray;
begin
  List := nil;
  Result := False;
  for K := 0 to High(Parts) do
    if not IsCircular(Parts[K]) then
      Exit;
  A := Parts[0].Arg(0);
  for K := 1 to High(Parts) do
    if Parts[K].Arg(0) <> A then
    begin
      { sin(2*x) and sin(x) }
      G := SymbolicPolys.ExpandTrig(F);
      if G = F then
        Exit;
      List := SolveAny(G, X, Depth + 1);
      Exit(True);
    end;
  T := SymbolicX.Symbol('_t');
  S := SymbolicX.Sin(A);
  C := SymbolicX.Cos(A);
  { a*sin(x) + b*cos(x): tan(x) = -b/a }
  if F.Kind = ekAdd then
  begin
    Terms := SymbolicX.TermsOf(F);
    if Length(Terms) = 2 then
    begin
      G := Terms[0] / Terms[1];
      if SymbolicX.HasFunction(Terms[0], 'cos') then
        G := Inverse(G);
      G := G * C / S;
      if not SymbolicX.Has(G, X) then
      begin
        List := SolveAny(A - SymbolicX.Atan(-Inverse(G)), X, Depth + 1);
        Exit(True);
      end;
    end;
  end;
  { only even powers of one of them }
  G := SymbolicX.Subs(F, S * S, One - C * C);
  if not SymbolicX.Has(G, S) and not SymbolicX.HasFunction(G, 'tan') then
  begin
    List := SolveAny(G, X, Depth + 1);
    Exit(True);
  end;
  G := SymbolicX.Subs(F, C * C, One - S * S);
  if not SymbolicX.Has(G, C) and not SymbolicX.HasFunction(G, 'tan') then
  begin
    List := SolveAny(G, X, Depth + 1);
    Exit(True);
  end;
  HalfTan := T;
  G := SymbolicX.MapExpr(F, @HalfTanRule);
  if SymbolicX.Has(G, X) then
    Exit;
  Values := SolveAny(G, T, Depth + 1);
  for K := 0 to High(Values) do
    AddSolutions(List, SolveAny(A - SymbolicX.Whole(2) *
      SymbolicX.Atan(Values[K]), X, Depth + 1));
  { tan(pi/2) has no value }
  Values := SolveAny(A - SymbolicX.Pi, X, Depth + 1);
  for K := 0 to High(Values) do
    if Fits(F, One, X, Values[K]) then
      AddSolution(List, Values[K]);
  Result := True;
end;

{ A = B where both are products of powers with X in the exponents:
  2**x = 3*5**x }
function SolveByLogs(const F, X: TExpr; Depth: Integer;
  out List: TExprArray): Boolean;
var
  Terms: TExprArray;
  L: TExpr;
begin
  List := nil;
  Result := False;
  Terms := SymbolicX.TermsOf(F);
  if Length(Terms) <> 2 then
    Exit;
  L := SymbolicPolys.ExpandLog(SymbolicX.Log(SymbolicSimplify.PowSimp(
    -Terms[0] / Terms[1])), True);
  L := SymbolicPolys.Expand(L);
  if SymbolicX.HasFunction(L, 'exp') then
    Exit;
  try
    if SymbolicPolys.Degree(L, X) = 1 then
    begin
      List := SolveAny(L, X, Depth + 1);
      Result := True;
    end;
  except
    on EPolyError do ;
  end;
end;

{ equations with logarithms of different things }
function SolveLogs(const F, X: TExpr; Depth: Integer;
  out List: TExprArray): Boolean;
var
  G, Rest, Front, Inner: TExpr;
  Terms, Args, Others: TExprArray;
  K, J, Logs: Integer;
begin
  List := nil;
  Result := False;
  G := SymbolicSimplify.LogCombine(F, True);
  Terms := SymbolicX.TermsOf(G);
  Logs := 0;
  Others := nil;
  Front := One;
  Inner := One;
  for K := 0 to High(Terms) do
    if SymbolicX.Has(Terms[K], X) then
    begin
      Inc(Logs);
      Args := SymbolicX.FactorsOf(Terms[K]);
      for J := 0 to High(Args) do
        if Args[J].IsFunction('log') and SymbolicX.Has(Args[J], X) then
          Inner := Args[J].Arg(0)
        else
          Front := Front * Args[J];
    end
    else
      SymbolicX.AppendExpr(Others, Terms[K]);
  if (Logs <> 1) or Inner.IsOne or SymbolicX.Has(Front, X) then
    Exit;
  Rest := SymbolicX.AddOf(Others);
  List := SolveAny(Inner - SymbolicX.Exp(-Rest / Front), X, Depth + 1);
  Result := True;
end;

{ P = Even + Odd_*g with g the variable number V, which P has at most once }
procedure SplitOdd(const P: TPoly; V: Integer; out Even, Odd_: TPoly);
var
  K: Integer;
  M, Q: TPoly;
begin
  Even := Default(TPoly);
  Odd_ := Default(TPoly);
  for K := 0 to High(P.Mons) do
  begin
    M := Default(TPoly);
    SetLength(M.Mons, 1);
    SetLength(M.Coeffs, 1);
    M.Mons[0] := P.Mons[K];
    M.Coeffs[0] := P.Coeffs[K];
    if SymbolicPolys.PolyDegree(M, V) = 0 then
      Even := SymbolicPolys.PolyAdd(Even, M)
    else if SymbolicPolys.PolyDivides(M, SymbolicPolys.PolyVar(V), Q) then
      Odd_ := SymbolicPolys.PolyAdd(Odd_, Q);
  end;
end;

{ G = 0 for a factor of the numerator }
function SolveFactor(const G, X: TExpr; Depth: Integer): TExprArray;
var
  Ring: TPolyRing;
  With_: array of Integer;
  K, J, V, L, N: Integer;
  C, Values, Parts, List: TExprArray;
  T, Gen, H, A, B: TExpr;
  Num, Den, P: TPoly;
begin
  Result := nil;
  if not SymbolicX.Has(G, X) or (G = X) then
  begin
    if G = X then
      AddSolution(Result, SymbolicX.Whole(0));
    Exit;
  end;
  try
    Ring := SymbolicPolys.MakeRing([G]);
  except
    on EPolyError do
      Unsolved(G);
  end;
  With_ := nil;
  for K := 0 to High(Ring.Gens) do
    if SymbolicX.Has(Ring.Gens[K].Expr, X) then
    begin
      SetLength(With_, Length(With_) + 1);
      With_[High(With_)] := K;
    end;
  if Length(With_) = 1 then
  begin
    Gen := Ring.Gens[With_[0]].Expr;
    if Gen = X then
      C := SymbolicPolys.Coefficients(G, X)
    else
    begin
      { a polynomial in Gen }
      T := SymbolicX.Symbol('_u');
      SymbolicPolys.ToFraction(G, Ring, Num, Den);
      Ring.Gens[With_[0]].Expr := T;
      Ring.Gens[With_[0]].Base := T;
      Ring.Gens[With_[0]].Tail := One;
      Ring.Gens[With_[0]].Root := 1;
      Ring.JoinExp := False;
      H := SymbolicPolys.FromPoly(Num, Ring);
      { it may have factors now }
      Values := SolveAny(H, T, Depth + 1);
      for K := 0 to High(Values) do
      begin
        { the square root of x is not negative }
        if (Gen.Kind = ekPow) and (Gen.Arg(1).Kind = ekNumber) and
          not Fits(SymbolicX.PowOf(SymbolicX.PowOf(T, Inverse(Gen.Arg(1))),
          Gen.Arg(1)) - T, One, T, Values[K]) then
          Continue;
        AddSolutions(Result, Invert(Gen, Values[K], X, Depth + 1));
      end;
      Exit;
    end;
    if not RootsOf(C, Values) then
      raise ESolveError.Create('there is no formula for the roots of ' +
        G.ToString + '; NRoots gives the numbers');
    if High(C) <= 2 then
      for K := 0 to High(Values) do
        Values[K] := SymbolicSimplify.Simplify(Values[K]);
    AddSolutions(Result, Values);
    Exit;
  end;
  { roots of something with X }
  for J := 0 to High(With_) do
  begin
    V := With_[J];
    L := Ring.Gens[V].RelPower;
    if L = 0 then
    begin
      { x and x**(1/3) would be one variable: this is sqrt(sin(x)) or so }
      if (Ring.Gens[V].Root > 1) and Ring.Gens[V].Tail.IsOne then
        Unsolved(G);
      Continue;
    end;
    SymbolicPolys.ToFraction(G, Ring, Num, Den);
    if L = 2 then
    begin
      { A + B*g = 0: A**2 - B**2*g**2 = 0 }
      P := Num;
      SplitOdd(P, V, Num, Den);
      Num := SymbolicPolys.PolySub(SymbolicPolys.PolyMul(Num, Num),
        SymbolicPolys.PolyMul(SymbolicPolys.PolyMul(Den, Den),
        Ring.Gens[V].RelPoly));
      H := SymbolicPolys.FromPoly(SymbolicPolys.Reduce(Num, Ring), Ring);
    end
    else
    begin
      { A + B*g**N = 0: A**L = (-B)**L*(g**L)**N }
      H := SymbolicPolys.FromPoly(Num, Ring);
      T := SymbolicX.Symbol('_u');
      A := SymbolicX.Subs(H, Ring.Gens[V].Expr, T);
      if not SymbolicPolys.TryCoefficients(A, T, C) then
        Unsolved(G);
      N := 0;
      for K := 1 to High(C) do
        if not C[K].IsZero then
        begin
          if N > 0 then
            Unsolved(G);
          N := K;
        end;
      if N = 0 then
        Unsolved(G);
      B := SymbolicX.PowOf(Ring.Gens[V].Expr, SymbolicX.Whole(L));
      H := SymbolicX.PowOf(C[0], SymbolicX.Whole(L)) -
        SymbolicX.PowOf(-C[N], SymbolicX.Whole(L)) *
        SymbolicX.PowOf(B, SymbolicX.Whole(N));
    end;
    Values := SolveAny(H, X, Depth + 1);
    for K := 0 to High(Values) do
      if Fits(G, One, X, Values[K]) then
        AddSolution(Result, Values[K]);
    Exit;
  end;
  Parts := nil;
  FunctionsWith(G, X, Parts);
  if SymbolicX.HasFunction(G, 'sinh') or SymbolicX.HasFunction(G, 'cosh') or
    SymbolicX.HasFunction(G, 'tanh') then
  begin
    H := SymbolicSimplify.HyperToExp(G);
    if H <> G then
      Exit(SolveAny(H, X, Depth + 1));
  end;
  if (Length(Parts) > 0) and SolveCircular(G, X, Parts, Depth, List) then
    Exit(List);
  if SymbolicX.HasFunction(G, 'log') and SolveLogs(G, X, Depth, List) then
    Exit(List);
  if SolveByLogs(G, X, Depth, List) then
    Exit(List);
  { log(x) - log(log(x) - 1) - 3: one function takes away all others }
  T := SymbolicX.Symbol('_v');
  for K := 0 to High(Parts) do
  begin
    FunctionsWith(Parts[K].Arg(0), X, Parts);
    for J := 0 to High(Parts) do
    begin
      H := SymbolicX.Subs(G, Parts[J], T);
      if SymbolicX.Has(H, X) then
        Continue;
      Values := SolveAny(H, T, Depth + 1);
      for V := 0 to High(Values) do
        AddSolutions(Result, Invert(Parts[J], Values[V], X, Depth + 1));
      Exit;
    end;
  end;
  Unsolved(G);
end;

{ whether F has X only as in a polynomial or a fraction }
function IsRational(const F, X: TExpr): Boolean;
var
  K: Integer;
begin
  if not SymbolicX.Has(F, X) or (F = X) then
    Exit(True);
  if F.Kind = ekPow then
    Exit(F.Arg(1).IsInteger and IsRational(F.Arg(0), X));
  Result := F.Kind in [ekAdd, ekMul];
  for K := 0 to F.ArgCount - 1 do
    Result := Result and IsRational(F.Arg(K), X);
end;

{ 4**x is 2**(2*x), and 6**x is 2**x*3**x }
function PrimeRule(const F: TExpr; out R: TExpr): Boolean;
var
  Primes: TExprFactors;
  Args: TExprArray;
  K: Integer;
begin
  Result := False;
  if (F.Kind <> ekPow) or not F.Arg(0).IsInteger or
    SymbolicX.IsConstantExpr(F.Arg(1)) or not IsPositive(F.Arg(0)) then
    Exit;
  Primes := SymbolicPolys.FactorInteger(F.Arg(0).Value.Num);
  Args := nil;
  for K := 0 to High(Primes) do
    SymbolicX.AppendExpr(Args, SymbolicX.PowOf(Primes[K].Expr,
      SymbolicX.Whole(Primes[K].Count) * F.Arg(1)));
  R := SymbolicX.MulOf(Args);
  Result := R <> F;
end;

function SolveAny(const F, X: TExpr; Depth: Integer): TExprArray;
var
  Num, Den, C, G: TExpr;
  List, Values: TExprArray;
  Factors: TExprFactors;
  Terms: TExprArray;
  K, J: Integer;
  Check: Boolean;
begin
  Result := nil;
  if Depth > MAX_DEPTH then
    Unsolved(F);
  if F = X then
  begin
    AddSolution(Result, SymbolicX.Whole(0));
    Exit;
  end;
  if not SymbolicX.Has(F, X) then
    Exit;
  Check := not IsRational(F, X);
  { x + A }
  if F.Kind = ekAdd then
  begin
    Terms := SymbolicX.TermsOf(F);
    J := -1;
    for K := 0 to High(Terms) do
      if SymbolicX.Has(Terms[K], X) then
        if (Terms[K] = X) and (J = -1) then
          J := K
        else
          J := -2;
    if J >= 0 then
    begin
      Terms[J] := SymbolicX.Whole(0);
      AddSolution(Result, -SymbolicX.AddOf(Terms));
      Exit;
    end;
  end;
  try
    Num := SymbolicPolys.Together(SymbolicX.MapExpr(F, @PrimeRule));
    Den := SymbolicPolys.Denominator(Num);
    Num := SymbolicPolys.Numerator(Num);
    List := nil;
    Terms := SymbolicX.FactorsOf(Num);
    for K := 0 to High(Terms) do
    begin
      if not SymbolicX.Has(Terms[K], X) then
        Continue;
      SymbolicX.AsBaseExp(Terms[K], C, G);
      if G.IsInteger and IsPositive(G) then
        Factors := SymbolicPolys.FactorList(C, G)
      else
        Factors := SymbolicPolys.FactorList(Terms[K], G);
      for J := 0 to High(Factors) do
        if Factors[J].Count > 0 then
          AddSolutions(List, SolveFactor(Factors[J].Expr, X, Depth));
    end;
  except
    on EPolyLimit do
      Unsolved(F);
  end;
  Values := nil;
  for K := 0 to High(List) do
    if Check then
    begin
      if Fits(F, Den, X, List[K]) then
        AddSolution(Values, List[K]);
    end
    else if Den.IsOne or not SymbolicX.Has(Den, X) or
      Fits(SymbolicX.Whole(0), Den, X, List[K]) then
      AddSolution(Values, List[K]);
  Result := Values;
end;

function Solve(const F, X: TExpr): TExprArray;
var
  List: TExprArray;
  K, J: Integer;
  Same: Boolean;
begin
  if X.Kind <> ekSymbol then
    raise ESymbolicError.Create('the unknown must be a symbol, not ' +
      X.ToString);
  List := SolveAny(F, X, 0);
  Result := nil;
  for K := 0 to High(List) do
  begin
    { what X can be: a positive X is not -2 }
    if SymbolicX.SignsOf(List[K]) * SymbolicX.SignsOf(X) = [] then
      Continue;
    { more than two roots of a polynomial are long, and their form shows
      where they come from }
    if (Length(List) <= 2) or (SymbolicX.CountOps(List[K]) < 12) then
      List[K] := SymbolicSimplify.Simplify(List[K]);
    Same := False;
    for J := 0 to High(Result) do
      Same := Same or (Result[J] = List[K]) or
        (SymbolicX.IsConstantExpr(List[K]) and
        SymbolicX.IsConstantExpr(Result[J]) and
        SymbolicSimplify.SameValue(Result[J], List[K]));
    if not Same then
      SymbolicX.AppendExpr(Result, List[K]);
  end;
  SortSolutions(Result);
end;

function Solve(const Left, Right, X: TExpr): TExprArray;
begin
  Result := Solve(Left - Right, X);
end;

{ ---- systems ---- }

{ the unknowns are not in the denominators or functions, and none is
  multiplied by another: C[K] is what stands before the unknown K, the last
  one the rest }
function LinearRow(const F: TExpr; const Unknowns: array of TExpr;
  out C: TExprArray): Boolean;
var
  K, J: Integer;
  G: TExpr;
  P: TExprArray;
begin
  C := nil;
  Result := False;
  G := F;
  for K := 0 to High(Unknowns) do
  begin
    if not SymbolicPolys.TryCoefficients(G, Unknowns[K], P) or
      (Length(P) > 2) then
      Exit;
    if Length(P) = 2 then
    begin
      for J := 0 to High(Unknowns) do
        if SymbolicX.Has(P[1], Unknowns[J]) then
          Exit;
      SymbolicX.AppendExpr(C, P[1]);
    end
    else
      SymbolicX.AppendExpr(C, SymbolicX.Whole(0));
    G := SymbolicX.Whole(0);
    if Length(P) > 0 then
      G := P[0];
  end;
  SymbolicX.AppendExpr(C, -G);
  Result := True;
end;

{ Gauss and Jordan }
function SolveLinear(Rows: TSolutions; const Unknowns: array of TExpr):
  TSolutions;
var
  Row, Col, K, J, N, Best: Integer;
  T: TExprArray;
  F: TExpr;
  Pivots: array of Integer;
  V: TExprArray;
begin
  Result := nil;
  N := Length(Unknowns);
  Row := 0;
  Pivots := nil;
  for Col := 0 to N - 1 do
  begin
    Best := -1;
    for K := Row to High(Rows) do
      if not Rows[K][Col].IsZero and ((Best < 0) or
        (SymbolicX.CountOps(Rows[K][Col]) <
        SymbolicX.CountOps(Rows[Best][Col]))) then
        Best := K;
    if Best < 0 then
      Continue;
    T := Rows[Best];
    Rows[Best] := Rows[Row];
    F := T[Col];
    for J := 0 to N do
      T[J] := SymbolicPolys.Normal(T[J] / F);
    T[Col] := One;
    Rows[Row] := T;
    for K := 0 to High(Rows) do
      if (K <> Row) and not Rows[K][Col].IsZero then
      begin
        F := Rows[K][Col];
        for J := 0 to N do
          Rows[K][J] := SymbolicPolys.Normal(Rows[K][J] - F * T[J]);
      end;
    SetLength(Pivots, Row + 1);
    Pivots[Row] := Col;
    Inc(Row);
  end;
  { 0 = something }
  for K := Row to High(Rows) do
    if not SymbolicPolys.Normal(Rows[K][N]).IsZero then
      Exit;
  V := nil;
  for K := 0 to N - 1 do
    SymbolicX.AppendExpr(V, Unknowns[K]);
  for K := 0 to High(Pivots) do
  begin
    T := nil;
    SymbolicX.AppendExpr(T, Rows[K][N]);
    for J := 0 to N - 1 do
      if (J <> Pivots[K]) and not Rows[K][J].IsZero then
        SymbolicX.AppendExpr(T, -Rows[K][J] * Unknowns[J]);
    F := SymbolicX.AddOf(T);
    V[Pivots[K]] := Tidy(F);
    if (F.Kind = ekAdd) and (SymbolicX.CountOps(F) <=
      SymbolicX.CountOps(V[Pivots[K]])) then
      V[Pivots[K]] := F;
  end;
  SetLength(Result, 1);
  Result[0] := V;
end;

function IsPolynomialIn(const F, X: TExpr; out C: TExprArray): Boolean;
begin
  try
    Result := SymbolicPolys.TryCoefficients(F, X, C);
  except
    on ESymbolicError do
      Result := False;
  end;
end;

function UnknownsIn(const F: TExpr; const Unknowns: TExprArray): Integer;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to High(Unknowns) do
    Inc(Result, Ord(SymbolicX.Has(F, Unknowns[K])));
end;

{ equations that are no longer linear: one unknown after the other. Known
  are the unknowns that have no equation yet }
function SolveByParts(Equations: TExprArray; const Unknowns: TExprArray;
  Depth: Integer): TSolutions;
var
  K, J, U, BestK, BestU, Cost, BestCost: Integer;
  Changed: Boolean;
  C, D, Q, R, Values, Rest, Left, Row, List: TExprArray;
  Part: TSolutions;
  F: TExpr;
begin
  Result := nil;
  if Depth > MAX_DEPTH then
    raise ESolveError.Create('no way is known to solve the system');
  { what is 0 for certain goes out; what cannot be 0 ends it }
  List := nil;
  for K := 0 to High(Equations) do
  begin
    F := Equations[K];
    if IsZeroValue(F) then
      Continue;
    F := SymbolicPolys.Numerator(SymbolicPolys.Cancel(F));
    if UnknownsIn(F, Unknowns) = 0 then
    begin
      if SymbolicSimplify.SameValue(F, SymbolicX.Whole(0)) then
        Continue;
      Exit;
    end;
    AddSolution(List, F);
  end;
  Equations := List;
  if Length(Equations) = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := Copy(Unknowns);
    Exit;
  end;
  { a lower power of an unknown by the rest of a division }
  repeat
    Changed := False;
    for U := 0 to High(Unknowns) do
      for K := 0 to High(Equations) do
        for J := 0 to High(Equations) do
          if (J <> K) and not Changed and IsPolynomialIn(Equations[K],
            Unknowns[U], C) and IsPolynomialIn(Equations[J], Unknowns[U],
            D) and (Length(C) >= Length(D)) and (Length(D) > 2) and
            (D[High(D)].Kind = ekNumber) then
          begin
            SymbolicPolys.UDivMod(C, D, Q, R);
            F := SymbolicPolys.FromCoefficients(R, Unknowns[U]);
            { it must become easier: fewer unknowns, or shorter }
            if (UnknownsIn(F, Unknowns) >= UnknownsIn(Equations[K],
              Unknowns)) and ((UnknownsIn(F, Unknowns) = 1) or
              (SymbolicX.CountOps(F) >= SymbolicX.CountOps(
              Equations[K]))) then
              Continue;
            Equations[K] := F;
            Changed := True;
          end;
    if Changed then
      Exit(SolveByParts(Equations, Unknowns, Depth + 1));
  until not Changed;
  { the equation and the unknown that are the easiest }
  BestCost := MaxInt;
  BestK := 0;
  BestU := 0;
  for K := 0 to High(Equations) do
    for U := 0 to High(Unknowns) do
    begin
      if not SymbolicX.Has(Equations[K], Unknowns[U]) then
        Continue;
      Cost := 5000;
      if IsPolynomialIn(Equations[K], Unknowns[U], C) then
      begin
        Cost := 100 * Length(C);
        if C[High(C)].Kind <> ekNumber then
          Inc(Cost, 50);
      end;
      { an equation with one unknown only }
      if UnknownsIn(Equations[K], Unknowns) = 1 then
        Cost := Cost div 10;
      Inc(Cost, SymbolicX.CountOps(Equations[K]));
      if Cost < BestCost then
      begin
        BestCost := Cost;
        BestK := K;
        BestU := U;
      end;
    end;
  Values := SolveAny(Equations[BestK], Unknowns[BestU], Depth + 1);
  Left := nil;
  for U := 0 to High(Unknowns) do
    if U <> BestU then
      SymbolicX.AppendExpr(Left, Unknowns[U]);
  for K := 0 to High(Values) do
  begin
    Rest := nil;
    for J := 0 to High(Equations) do
      if J <> BestK then
        SymbolicX.AppendExpr(Rest, SymbolicX.Subs(Equations[J],
          Unknowns[BestU], Values[K]));
    Part := SolveByParts(Rest, Left, Depth + 1);
    for J := 0 to High(Part) do
    begin
      Row := nil;
      for U := 0 to High(Unknowns) do
        if U < BestU then
          SymbolicX.AppendExpr(Row, Part[J][U])
        else if U > BestU then
          SymbolicX.AppendExpr(Row, Part[J][U - 1])
        else
          SymbolicX.AppendExpr(Row, SymbolicX.Subs(Values[K], Left,
            Part[J]));
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Row;
    end;
  end;
end;

function SolveSystem(const Equations, Unknowns: array of TExpr): TSolutions;
var
  Rows, All: TSolutions;
  Row, List, Names: TExprArray;
  K, J, L, Order: Integer;
  Linear, Good: Boolean;
  F, Den: TExpr;
begin
  for K := 0 to High(Unknowns) do
    if Unknowns[K].Kind <> ekSymbol then
      raise ESymbolicError.Create('the unknown must be a symbol, not ' +
        Unknowns[K].ToString);
  Linear := True;
  Rows := nil;
  SetLength(Rows, Length(Equations));
  for K := 0 to High(Equations) do
    Linear := Linear and LinearRow(Equations[K], Unknowns, Rows[K]);
  if Linear then
    Exit(SolveLinear(Rows, Unknowns));
  List := nil;
  Names := nil;
  for K := 0 to High(Equations) do
    SymbolicX.AppendExpr(List, Equations[K]);
  for K := 0 to High(Unknowns) do
    SymbolicX.AppendExpr(Names, Unknowns[K]);
  try
    All := SolveByParts(List, Names, 0);
  except
    on EPolyLimit do
      raise ESolveError.Create('no way is known to solve the system');
  end;
  { only what fits into all equations }
  Result := nil;
  for K := 0 to High(All) do
  begin
    Good := True;
    for J := 0 to High(All[K]) do
      if SymbolicX.CountOps(All[K][J]) < 60 then
        All[K][J] := SymbolicSimplify.Simplify(SymbolicSimplify.SqrtDenest(
          All[K][J]));
    for J := 0 to High(Equations) do
    begin
      Den := SymbolicPolys.Denominator(Equations[J]);
      F := SymbolicX.Subs(Equations[J], Names, All[K]);
      Good := Good and Fits(F, SymbolicX.Subs(Den, Names, All[K]),
        SymbolicX.Symbol('_none'), One);
    end;
    for J := 0 to High(Names) do
      Good := Good and (SymbolicX.SignsOf(All[K][J]) *
        SymbolicX.SignsOf(Names[J]) <> []);
    for L := 0 to High(Result) do
    begin
      Order := 0;
      for J := 0 to High(Names) do
        if Result[L][J] = All[K][J] then
          Inc(Order);
      Good := Good and (Order < Length(Names));
    end;
    if Good then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := All[K];
    end;
  end;
  { in the order of the first unknown, then the second, ... }
  for K := 1 to High(Result) do
  begin
    Row := Result[K];
    J := K - 1;
    while J >= 0 do
    begin
      Order := 0;
      for L := 0 to High(Names) do
        if Order = 0 then
          Order := SymbolicX.SortKeyCompare(Result[J][L], Row[L]);
      if Order <= 0 then
        Break;
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Row;
  end;
end;

{ ---- numbers ---- }

function NRoots(const F, X: TExpr): TComplexArray;
var
  C: TExprArray;
  A: TComplexArray;
  Z: TComplexArray;
  N, K, J, Round_, Zeros: Integer;
  P, D, S, W, T: TComplex;
  Radius, Move, Scale: Double;
  Done: Boolean;

  { the order of nroots: real ones first }
  function Before(const U, V: TComplex): Boolean;
  begin
    if (U.Im = 0) <> (V.Im = 0) then
      Exit(U.Im = 0);
    if U.Re <> V.Re then
      Exit(U.Re < V.Re);
    if System.Abs(U.Im) <> System.Abs(V.Im) then
      Exit(System.Abs(U.Im) < System.Abs(V.Im));
    Result := U.Im < V.Im;
  end;

begin
  Result := nil;
  C := SymbolicPolys.Coefficients(F, X);
  N := High(C);
  if N < 0 then
    raise ESymbolicError.Create('every number is a root of 0');
  A := nil;
  SetLength(A, N + 1);
  for K := 0 to N do
    A[K] := SymbolicX.EvaluateComplex(C[K]);
  Zeros := 0;
  while (Zeros < N) and (A[Zeros].Re = 0) and (A[Zeros].Im = 0) do
    Inc(Zeros);
  A := Copy(A, Zeros, N + 1 - Zeros);
  N := High(A);
  Z := nil;
  SetLength(Z, N);
  { Aberth: all roots at once, from a circle that is about as large as they
    are }
  Radius := 0;
  for K := 0 to N - 1 do
    if CMath.CAbs(A[K]) > 0 then
      Radius := Math.Max(Radius, Math.Power(CMath.CAbs(A[K]) /
        CMath.CAbs(A[N]), 1 / (N - K)));
  for K := 0 to N - 1 do
    Z[K] := CMath.ComplexFrom(Radius * System.Cos(2 * System.Pi * K / N +
      0.4), Radius * System.Sin(2 * System.Pi * K / N + 0.4));
  for Round_ := 1 to 500 do
  begin
    Done := True;
    for K := 0 to N - 1 do
    begin
      P := A[N];
      D := CMath.ComplexFrom(0, 0);
      Scale := CMath.CAbs(A[N]);
      for J := N - 1 downto 0 do
      begin
        D := CMath.CAdd(CMath.CMul(D, Z[K]), P);
        P := CMath.CAdd(CMath.CMul(P, Z[K]), A[J]);
        Scale := Scale * CMath.CAbs(Z[K]) + CMath.CAbs(A[J]);
      end;
      { as near to 0 as a Double can tell }
      if CMath.CAbs(P) <= 1e-16 * Scale then
        Continue;
      if CMath.CAbs(D) = 0 then
        D := CMath.ComplexFrom(1e-30, 0);
      W := CMath.CDiv(P, D);
      S := CMath.ComplexFrom(0, 0);
      for J := 0 to N - 1 do
        if J <> K then
        begin
          T := CMath.CSub(Z[K], Z[J]);
          if CMath.CAbs(T) = 0 then
            T := CMath.ComplexFrom(1e-12 * (1 + Radius), 0);
          S := CMath.CAdd(S, CMath.CDiv(CMath.ComplexFrom(1, 0), T));
        end;
      T := CMath.CSub(CMath.ComplexFrom(1, 0), CMath.CMul(W, S));
      if CMath.CAbs(T) > 1e-12 then
        W := CMath.CDiv(W, T);
      Z[K] := CMath.CSub(Z[K], W);
      Move := CMath.CAbs(W);
      if Move > 1e-15 * CMath.CAbs(Z[K]) then
        Done := False;
    end;
    if Done then
      Break;
  end;
  { real coefficients: a root that is as good as real is real }
  Done := True;
  for K := 0 to N do
    Done := Done and (A[K].Im = 0);
  for K := 0 to N - 1 do
  begin
    if System.Abs(Z[K].Im) < 1e-14 * System.Abs(Z[K].Re) then
      Z[K].Im := 0
    else if Done and (System.Abs(Z[K].Im) < 1e-6 * System.Abs(Z[K].Re)) then
    begin
      { real when there is no other root on the other side }
      Move := MaxDouble;
      for J := 0 to N - 1 do
        if J <> K then
          Move := Math.Min(Move, Math.Hypot(Z[K].Re - Z[J].Re, Z[K].Im +
            Z[J].Im));
      if Move > System.Abs(Z[K].Im) then
        Z[K].Im := 0;
    end;
    if System.Abs(Z[K].Re) < 1e-14 * System.Abs(Z[K].Im) then
      Z[K].Re := 0;
  end;
  for K := 1 to Zeros do
  begin
    SetLength(Z, Length(Z) + 1);
    Z[High(Z)] := CMath.ComplexFrom(0, 0);
  end;
  for K := 1 to High(Z) do
  begin
    T := Z[K];
    J := K - 1;
    while (J >= 0) and Before(T, Z[J]) do
    begin
      Z[J + 1] := Z[J];
      Dec(J);
    end;
    Z[J + 1] := T;
  end;
  Result := Z;
end;

function FindRoot(const F, X: TExpr; Start: Double): Double;
var
  D: TExpr;
  K, J: Integer;
  V, Slope, Step, Next, W: Double;

  { the value, or NaN where there is none }
  function Value(const G: TExpr; At: Double): Double;
  begin
    try
      Result := SymbolicX.Evaluate(G, X, At);
    except
      on ESymbolicError do
        Result := Math.NaN;
      on EMathError do
        Result := Math.NaN;
      on ECMathError do
        Result := Math.NaN;
    end;
  end;

begin
  D := SymbolicX.Diff(F, X);
  Result := Start;
  V := Value(F, Result);
  if Math.IsNan(V) then
    raise ESolveError.Create('the equation has no value at the start');
  for K := 1 to 200 do
  begin
    if V = 0 then
      Exit;
    Slope := Value(D, Result);
    if Math.IsNan(Slope) or (Slope = 0) then
      { a little aside }
      Step := 1e-4 * (1 + System.Abs(Result))
    else
      Step := -V / Slope;
    { half the step as long as it does not come nearer }
    W := Math.NaN;
    Next := Result;
    for J := 1 to 40 do
    begin
      Next := Result + Step;
      W := Value(F, Next);
      if not Math.IsNan(W) and (System.Abs(W) < System.Abs(V)) then
        Break;
      Step := Step / 2;
    end;
    if Math.IsNan(W) or (System.Abs(W) >= System.Abs(V)) then
      Break;
    Result := Next;
    V := W;
    if System.Abs(Step) <= 1e-16 * System.Abs(Result) then
      Break;
  end;
  { no better value beside it: a root when F changes its sign there or is very
    small }
  Step := 1e-9 * (1 + System.Abs(Result));
  W := Value(F, Result - Step);
  Slope := Value(F, Result + Step);
  if (V = 0) or (not Math.IsNan(W) and not Math.IsNan(Slope) and
    ((W > 0) <> (Slope > 0)) and (System.Abs(V) <= System.Abs(W) +
    System.Abs(Slope))) or (System.Abs(V) < 1e-14) then
    Exit;
  raise ESolveError.CreateFmt('no root was found from %g', [Start]);
end;

end.
