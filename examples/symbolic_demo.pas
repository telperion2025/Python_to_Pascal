program symbolic_demo;

{ SymbolicX demo: algebra with letters in place of numbers. The examples are
  those of a first course in calculus. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SymbolicX, SymbolicPolys, SymbolicSimplify, SymbolicSolvers,
  SymbolicIntegrals;

{ the solutions in one line }
function Listed(const Solutions: TExprArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Solutions) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Solutions[I].ToString;
  end;
end;

var
  X, Y, A, F, G, Slope: TExpr;
  Points: TExprArray;
  Pairs: TSolutions;
  I: Integer;

begin
  X := SymbolicX.Symbol('x');
  Y := SymbolicX.Symbol('y');

  { an expression is written in Pascal, or read from a text }
  F := X ** 2 * SymbolicX.Sin(X) + 1 / X;
  WriteLn('written:       ', F.ToString);
  G := SymbolicX.ParseExpr('(x + 1)**3 - (x - 1)**3');
  WriteLn('read:          ', G.ToString);

  { other forms of the same value }
  WriteLn('multiplied:    ', SymbolicPolys.Expand(G).ToString);
  WriteLn('factors:       ', SymbolicPolys.Factor(
    SymbolicX.ParseExpr('x**4 - 5*x**2 + 4')).ToString);
  WriteLn('fractions:     ', SymbolicPolys.Apart(
    SymbolicX.ParseExpr('(3*x + 5)/(x**2 - 1)'), X).ToString);
  WriteLn('simpler:       ', SymbolicSimplify.Simplify(
    SymbolicX.ParseExpr('(sin(x)**4 - cos(x)**4)/(sin(x) + cos(x))')).
    ToString);

  { a curve: where it is flat, and how high it is there }
  F := X ** 3 - 6 * X ** 2 + 9 * X + 2;
  Slope := SymbolicX.Diff(F, X);
  WriteLn('curve:         ', F.ToString);
  WriteLn('its slope:     ', Slope.ToString);
  Points := SymbolicSolvers.Solve(Slope, X);
  for I := 0 to High(Points) do
    WriteLn('flat at x = ', Points[I].ToString, ', height ',
      SymbolicX.Subs(F, X, Points[I]).ToString);

  { solutions are exact: roots stay roots }
  WriteLn('x**2 = x + 1:  ', Listed(SymbolicSolvers.Solve(X ** 2, X + 1,
    X)));
  WriteLn('4**x = 10:     ', Listed(SymbolicSolvers.Solve(
    SymbolicX.ParseExpr('4**x - 10'), X)));

  { a circle and a line }
  Pairs := SymbolicSolvers.SolveSystem([X ** 2 + Y ** 2 - 25, Y - X - 1],
    [X, Y]);
  for I := 0 to High(Pairs) do
    WriteLn('they meet at   (', Listed(Pairs[I]), ')');

  { integrals, without limits and with them }
  F := SymbolicX.ParseExpr('x**2*exp(-x)');
  WriteLn('integral:      ', SymbolicIntegrals.Integrate(F, X).ToString);
  WriteLn('from 0 to oo:  ', SymbolicIntegrals.Integrate(F, X, 0,
    SymbolicX.Infinity).ToString);
  { a is positive, which decides what the integral is }
  A := SymbolicX.Symbol('a', [saPositive]);
  WriteLn('of a bell:     ', SymbolicIntegrals.Integrate(
    SymbolicX.Exp(-A * X ** 2), X, SymbolicX.NegativeInfinity,
    SymbolicX.Infinity).ToString);

  { numbers where no formula exists }
  WriteLn('cos(x) = x at  ', SymbolicSolvers.FindRoot(
    SymbolicX.Cos(X) - X, X, 1): 0: 12);
  WriteLn('exp(-1)*pi is  ', SymbolicX.Evaluate(
    SymbolicX.Pi / SymbolicX.E): 0: 12);
end.
