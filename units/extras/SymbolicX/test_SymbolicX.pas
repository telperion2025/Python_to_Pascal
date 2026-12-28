program test_SymbolicX;

{ Compares the units of SymbolicX with what sympy 1.14.0 answers
  (symbolicx_goldens.inc), and tests what the texts there cannot show:
  symbols with assumptions, values as numbers, and errors. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, Math, CMath, TestKit, SymbolicX, SymbolicPolys, SymbolicSimplify,
  SymbolicSolvers, SymbolicIntegrals;

{$I symbolicx_goldens.inc}

type
  TParts = array of string;

function P(const Text: string): TExpr;
begin
  Result := SymbolicX.ParseExpr(Text);
end;

function SplitAt(const Text: string; Sep: Char): TParts;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(Text) + 1 do
    if (I > Length(Text)) or (Text[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(Text, Start, I - Start);
      Start := I + 1;
    end;
end;

function Expressions(const Text: string): TExprArray;
var
  Parts: TParts;
  I: Integer;
begin
  Result := nil;
  if Text = '' then
    Exit;
  Parts := SplitAt(Text, ';');
  for I := 0 to High(Parts) do
    SymbolicX.AppendExpr(Result, P(Parts[I]));
end;

function Join(const List: TExprArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(List) do
  begin
    if I > 0 then
      Result := Result + '; ';
    Result := Result + List[I].ToString;
  end;
end;

{ ---- the same text as sympy ---- }

function TextResult(const Op, Text: string; const X: TExpr): string;
var
  F: TExpr;
begin
  F := P(Text);
  case Op of
    'parse': ;
    'diff': F := SymbolicX.Diff(F, X);
    'diff2': F := SymbolicX.Diff(F, X, 2);
    'ops': F := SymbolicX.CountOps(F);
    'expand': F := SymbolicPolys.Expand(F);
    'factor': F := SymbolicPolys.Factor(F);
    'cancel': F := SymbolicPolys.Cancel(F);
    'together': F := SymbolicPolys.Together(F);
    'apart': F := SymbolicPolys.Apart(F, X);
    'collect': F := SymbolicPolys.Collect(SymbolicPolys.Expand(F), X);
    'expandlog': F := SymbolicPolys.ExpandLog(F, True);
    'expandtrig': F := SymbolicPolys.ExpandTrig(F);
  else
    raise Exception.Create('no test for ' + Op);
  end;
  Result := F.ToString;
end;

procedure TestTexts;
var
  I: Integer;
  X: TExpr;
  Found: string;
begin
  X := SymbolicX.Symbol('x');
  for I := 0 to High(TEXT_GOLDENS) do
  begin
    try
      Found := TextResult(TEXT_GOLDENS[I].Op, TEXT_GOLDENS[I].Text, X);
    except
      on E: Exception do
        Found := E.ClassName + ': ' + E.Message;
    end;
    TestKit.CheckStr(TEXT_GOLDENS[I].Found, Found, TEXT_GOLDENS[I].Op + ' ' +
      TEXT_GOLDENS[I].Text);
    { what was written can be read; a number goes into a sum then, as in
      sympy, so that the text may be another }
    if (TEXT_GOLDENS[I].Op = 'parse') and (Pos('zoo', Found) = 0) and
      (Pos('nan', Found) = 0) then
      TestKit.Check((P(Found) = P(TEXT_GOLDENS[I].Text)) or
        SymbolicPolys.Expand(P(Found) - P(TEXT_GOLDENS[I].Text)).IsZero,
        'again ' + Found);
  end;
end;

{ ---- the same value as sympy ---- }

{ every element of A has its partner in B }
function SameSet(const A: TExprArray; B: TExprArray): Boolean;
var
  I, J: Integer;
  Found: Boolean;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
  begin
    Found := False;
    for J := 0 to High(B) do
      if not Found and SymbolicSimplify.SameValue(A[I], B[J]) then
      begin
        Found := True;
        B[J] := SymbolicX.Symbol('taken');
      end;
    Result := Result and Found;
  end;
end;

procedure TestSystem(const Text, Expected: string);
var
  Parts, Rows: TParts;
  Found: TSolutions;
  Row: TExprArray;
  I, J, K, Good: Integer;
  Same: Boolean;
begin
  Parts := SplitAt(Text, '|');
  Found := SymbolicSolvers.SolveSystem(Expressions(Parts[0]),
    Expressions(Parts[1]));
  Rows := nil;
  if Expected <> '' then
    Rows := SplitAt(Expected, '|');
  Good := 0;
  for I := 0 to High(Rows) do
  begin
    Row := Expressions(Rows[I]);
    for J := 0 to High(Found) do
    begin
      Same := True;
      for K := 0 to High(Row) do
        Same := Same and SymbolicSimplify.SameValue(Row[K], Found[J][K]);
      if Same then
        Inc(Good);
    end;
  end;
  TestKit.CheckInt(Length(Rows), Length(Found), 'solutions of ' + Text);
  TestKit.CheckInt(Length(Rows), Good, 'solutions like sympy''s of ' + Text);
end;

procedure TestValues;
var
  I: Integer;
  X, F, G: TExpr;
  List: TExprArray;
  Op, Text, Expected: string;
begin
  X := SymbolicX.Symbol('x');
  for I := 0 to High(VALUE_GOLDENS) do
  begin
    Op := VALUE_GOLDENS[I].Op;
    Text := VALUE_GOLDENS[I].Text;
    Expected := VALUE_GOLDENS[I].Found;
    try
      case Op of
        'solve':
          begin
            List := SymbolicSolvers.Solve(P(Text), X);
            TestKit.Check(SameSet(List, Expressions(Expected)), 'solve ' +
              Text + ' is ' + Join(List) + ', not ' + Expected);
          end;
        'system': TestSystem(Text, Expected);
        'number':
          TestKit.Check(System.Abs(SymbolicX.Evaluate(P(Text),
            [X, SymbolicX.Symbol('y'), SymbolicX.Symbol('z')],
            [3 / 7, 5 / 4, 11 / 8]) - StrToFloat(Expected,
            DefaultFormatSettings)) <= 1e-9 * (1 + System.Abs(StrToFloat(
            Expected, DefaultFormatSettings))), 'the value of ' + Text);
      else
        if Op = 'definite' then
        begin
          List := Expressions(Text);
          G := SymbolicIntegrals.Integrate(List[0], X, List[1], List[2]);
          TestKit.Check(not SymbolicIntegrals.HasIntegral(G), 'found: ' +
            Text);
        end
        else
        begin
          F := P(Text);
          case Op of
            'simplify': G := SymbolicSimplify.Simplify(F);
            'trigsimp': G := SymbolicSimplify.TrigSimp(F);
            'powsimp': G := SymbolicSimplify.PowSimp(F);
            'logcombine': G := SymbolicSimplify.LogCombine(F);
            'radsimp': G := SymbolicSimplify.RadSimp(F);
            'sqrtdenest': G := SymbolicSimplify.SqrtDenest(F);
          else
            raise Exception.Create('no test for ' + Op);
          end;
          { and not longer than sympy's }
          TestKit.Check(SymbolicX.CountOps(G) <=
            SymbolicX.CountOps(P(Expected)) + 1, Op + ' ' + Text + ' is ' +
            G.ToString + ', longer than ' + Expected);
        end;
        TestKit.Check(SymbolicSimplify.SameValue(G, P(Expected)), Op + ' ' +
          Text + ' is ' + G.ToString + ', not ' + Expected);
      end;
    except
      on E: Exception do
        TestKit.Check(False, Op + ' ' + Text + ': ' + E.ClassName + ' ' +
          E.Message);
    end;
  end;
end;

{ ---- integrals ---- }

procedure TestIntegrals;
const
  { the derivative of the result must be the function again }
  FOUND: array[0..86] of string = ('0', '5', 'x**2', '1/x', '1/(x**2+1)',
    '1/(x**2-2)', 'x/(x**2+1)', '1/(x**3+1)', '1/(x**4+1)', '1/(x**6+1)',
    '(x**2+1)/(x**3-x)', 'x**3/(x-1)**2', '1/(x**2+x+1)**2',
    '1/(x**2+1)**3', '1/(x**2+a**2)', '1/(a*x+b)', '1/(x*(x**2+1)**2)',
    'x*exp(x)', 'x**2*exp(-3*x)', 'x*exp(x**2)', 'exp(-x**2)',
    'x**2*exp(-x**2)', 'exp(x)*(1/x-1/x**2)', 'exp(1/x)/x**2',
    'exp(-x**2+x)', 'sin(x)**2', 'sin(x)**3', 'sin(x)**2*cos(x)**3',
    'sin(2*x)*cos(3*x)', 'sin(3*x)**2', 'tan(x)', 'tan(x)**2', 'tan(x)**3',
    'sec(x)', '1/sin(x)', '1/(2+cos(x))', '1/(1+sin(x))',
    '1/(sin(x)+cos(x))', '1/(1+cos(x)**2)', 'x**2*cos(x)', 'x*sin(x)**2',
    'exp(2*x)*cos(3*x)', 'x*exp(x)*sin(x)', 'exp(-a*x)*cos(b*x)',
    'x/cos(x)**2', 'x*tan(x)**2', 'log(x)**2', 'x**2*log(x)', 'log(x)/x**2',
    '1/(x*log(x))', 'log(x**2+1)', 'x*atan(x)', 'x*asin(x)', 'acos(x)',
    'atan(x)/x**2', 'erf(x)', 'sin(log(x))', 'log(sin(x))*cos(x)',
    'sqrt(x)*log(x)', 'x*sqrt(x+1)', '1/(1+sqrt(x))', '1/(x*sqrt(x+1))',
    'exp(sqrt(x))', 'x**(1/3)/(1+x)', 'x*sqrt(a+b*x)', '1/sqrt(1-x**2)',
    '1/sqrt(x**2-1)', 'sqrt(x**2+2*x)', 'x**2*sqrt(1-x**2)',
    'x**3/sqrt(x**2+4)', '1/(x**2+1)**(3/2)', '1/(x*sqrt(x**2+1))',
    '1/(x*sqrt(x**2-1))', 'sqrt(a**2-x**2)', '1/sqrt(3*x**2+2*x+1)',
    'x*2**x', 'a**x', 'x**n', '1/(1+exp(x))', '1/(exp(x)+exp(-x))',
    'x*cosh(x)', 'sinh(x)**2', 'tanh(x)', 'asinh(x)', 'atanh(x)', 'Abs(x)',
    'sqrt(tan(x))');
  LEFT_: array[0..4] of string = ('exp(x)/x', 'sin(x)/x', 'x**x',
    '1/(x**3+x+1)', 'exp(x**2)');
var
  I: Integer;
  X, A, F, G: TExpr;
begin
  X := SymbolicX.Symbol('x');
  for I := 0 to High(FOUND) do
  begin
    F := P(FOUND[I]);
    G := SymbolicIntegrals.Integrate(F, X);
    TestKit.Check(not SymbolicIntegrals.HasIntegral(G) and
      SymbolicSimplify.SameValue(SymbolicX.Diff(G, X), F), 'integral of ' +
      FOUND[I] + ': ' + G.ToString);
  end;
  for I := 0 to High(LEFT_) do
  begin
    F := P(LEFT_[I]);
    TestKit.CheckStr('Integral(' + F.ToString + ', x)',
      SymbolicIntegrals.Integrate(F, X).ToString, 'left ' + LEFT_[I]);
  end;
  { term by term, numbers in front }
  TestKit.CheckStr('x**2/2 + 3*Integral(exp(x)/x, x)',
    SymbolicIntegrals.Integrate(P('x + 3*exp(x)/x'), X).ToString,
    'one term is left');
  { an integral that is left can be differentiated }
  F := P('sin(x)/x');
  TestKit.CheckStr(F.ToString, SymbolicX.Diff(SymbolicIntegrals.Integrate(F,
    X), X).ToString, 'derivative of an integral');
  { no value: a pole inside or at infinity }
  F := P('1/x');
  TestKit.Check(SymbolicIntegrals.HasIntegral(SymbolicIntegrals.Integrate(F,
    X, -1, 1)), '1/x around 0');
  TestKit.Check(SymbolicIntegrals.HasIntegral(SymbolicIntegrals.Integrate(
    P('1/x**3'), X, -1, 1)), '1/x**3 around 0');
  TestKit.Check(SymbolicIntegrals.HasIntegral(SymbolicIntegrals.Integrate(F,
    X, 1, SymbolicX.Infinity)), '1/x to infinity');
  TestKit.Check(SymbolicIntegrals.HasIntegral(SymbolicIntegrals.Integrate(
    P('tan(x)'), X, 0, SymbolicX.Pi)), 'tan over its pole');
  TestKit.CheckStr('2', SymbolicIntegrals.Integrate(P('exp(-Abs(x))'), X,
    SymbolicX.NegativeInfinity, SymbolicX.Infinity).ToString, 'Abs');
  TestKit.CheckStr('0', SymbolicIntegrals.Integrate(F, X, 3, 3).ToString,
    'from 3 to 3');
  { a symbol that is known to be positive }
  A := SymbolicX.Symbol('a', [saPositive]);
  TestKit.CheckStr('pi/(2*a)', SymbolicIntegrals.Integrate(
    SymbolicX.Whole(1) / (X ** 2 + A ** 2), X, 0,
    SymbolicX.Infinity).ToString, '1/(x**2 + a**2)');
  TestKit.CheckStr('sqrt(pi)/sqrt(a)', SymbolicIntegrals.Integrate(
    SymbolicX.Exp(-A * X ** 2), X, SymbolicX.NegativeInfinity,
    SymbolicX.Infinity).ToString, 'exp(-a*x**2)');
  { numbers }
  TestKit.CheckNear(3.0591165396459534, SymbolicIntegrals.NIntegrate(
    P('exp(x)/x'), X, 1, 2), 'exp(x)/x in numbers', 1e-10);
  TestKit.CheckNear(System.Sqrt(System.Pi), SymbolicIntegrals.
    NIntegrate(P('exp(-x**2)'), X, SymbolicX.NegativeInfinity, SymbolicX.Infinity), 'exp(-x**2)', 1e-9);
  try
    SymbolicIntegrals.NIntegrate(F, X, 0, 1);
    TestKit.Check(False, 'no error for 1/x from 0');
  except
    on EIntegralError do
      TestKit.Check(True, 'no value');
  end;
end;

{ ---- assumptions, values, errors ---- }

procedure CheckText(const Expected: string; const F: TExpr);
begin
  TestKit.CheckStr(Expected, F.ToString, Expected);
end;

procedure TestAssumptions;
var
  X, N, R, M, Y: TExpr;
  List: TExprArray;
begin
  X := SymbolicX.Symbol('x', [saPositive]);
  R := SymbolicX.Symbol('r', [saReal]);
  N := SymbolicX.Symbol('n', [saInteger]);
  M := SymbolicX.Symbol('m', [saNegative]);
  Y := SymbolicX.Symbol('y');
  CheckText('x', SymbolicX.Sqrt(X ** 2));
  CheckText('Abs(r)', SymbolicX.Sqrt(R ** 2));
  CheckText('sqrt(y**2)', SymbolicX.Sqrt(Y ** 2));
  CheckText('x', SymbolicX.Abs(X));
  CheckText('-m', SymbolicX.Abs(M));
  CheckText('1', SymbolicX.Sign(X));
  CheckText('r', SymbolicX.Log(SymbolicX.Exp(R)));
  CheckText('log(exp(y))', SymbolicX.Log(SymbolicX.Exp(Y)));
  CheckText('0', SymbolicX.Sin(N * SymbolicX.Pi));
  CheckText('sqrt(x)*sqrt(y)', SymbolicX.Sqrt(X * Y));
  CheckText('y**(2*n)', (Y ** 2) ** N);
  CheckText('log(x) + 1', SymbolicPolys.ExpandLog(SymbolicX.Log(X *
    SymbolicX.E)));
  TestKit.Check(X <> SymbolicX.Symbol('x'), 'x and a positive x differ');
  { solutions that X cannot be are left out }
  List := SymbolicSolvers.Solve(X ** 2 - 4, X);
  TestKit.CheckStr('2', Join(List), 'a positive x');
  List := SymbolicSolvers.Solve(R ** 2 + 1, R);
  TestKit.CheckInt(0, Length(List), 'a real x');
  { names in a text }
  TestKit.CheckStr('x', SymbolicX.ParseExpr('sqrt(x**2)', [X]).ToString,
    'a known symbol');
end;

{ a number with a point is exact here, and no Float as in sympy }
procedure TestDecimals;
begin
  CheckText('x/2', P('0.5*x'));
  CheckText('5/4', P('1.25'));
  CheckText('1000*x', P('1e3*x'));
  CheckText('1/10', P('0.3 - 0.2'));
end;

procedure TestExpressions;
var
  X, Y, F, G: TExpr;
  All: TExprArray;
  Z: TComplex;
begin
  X := SymbolicX.Symbol('x');
  Y := SymbolicX.Symbol('y');
  F := X ** 2 * SymbolicX.Sin(X) - 3 * Y / 2;
  CheckText('x**2*sin(x) - 3*y/2', F);
  TestKit.Check(F.IsAdd and (F.ArgCount = 2) and not F.IsMul, 'a sum');
  CheckText('-2*x', F * 0 - 2 * X);
  G := F;
  F := F + 1;
  TestKit.Check((G <> F) and (G = F - 1), 'a TExpr does not change');
  { subs }
  CheckText('y**2 + y', SymbolicX.Subs(P('x**4 + x**2'), X ** 2, Y));
  CheckText('4', SymbolicX.Subs(P('x**2'), X, 2));
  CheckText('-x + y', SymbolicX.Subs(X - Y, [X, Y], [Y, X]) * -1 * -1);
  CheckText('5*pi', SymbolicX.Subs(P('5*x'), X, SymbolicX.Pi));
  { values }
  TestKit.CheckNear(2 * System.Sin(2) * 2, SymbolicX.Evaluate(P(
    'x**2*sin(x)'), X, 2), 'x**2*sin(x)', 1e-15);
  TestKit.CheckNear(3.7, SymbolicX.Evaluate(P('x + y/10'), [X, Y],
    [3.5, 2]), 'two symbols', 1e-14);
  Z := SymbolicX.EvaluateComplex(P('exp(I*pi/2)'));
  TestKit.CheckNear(1, Z.Im, 'exp(I*pi/2)', 1e-15);
  All := SymbolicX.FreeSymbols(P('z*a + b**x + 3'));
  TestKit.CheckStr('a; b; x; z', Join(All), 'free symbols');
  TestKit.Check(SymbolicX.Has(P('sin(x*y)'), Y) and not SymbolicX.Has(P(
    'sin(x*y)'), P('z')), 'has');
  All := SymbolicX.Symbols('x y z');
  TestKit.CheckStr('x; y; z', Join(All), 'symbols');
end;

procedure TestPolynomials;
var
  X, Q, R, C: TExpr;
  List: TExprArray;
  Factors: TExprFactors;
begin
  X := SymbolicX.Symbol('x');
  CheckText('x - 1', SymbolicPolys.PolyGcd(P('x**2 - 1'), P(
    'x**2 - 3*x + 2')));
  CheckText('x**3 - 2*x**2 - x + 2', SymbolicPolys.PolyLcm(P('x**2 - 1'),
    P('x**2 - 3*x + 2')));
  SymbolicPolys.PolyDiv(P('x**3 + 1'), P('x - 2'), X, Q, R);
  CheckText('x**2 + 2*x + 4', Q);
  CheckText('9', R);
  List := SymbolicPolys.Coefficients(P('a*x**2 + 3*x - b'), X);
  TestKit.CheckStr('-b; 3; a', Join(List), 'coefficients');
  TestKit.CheckInt(5, SymbolicPolys.Degree(P('(x + 1)**5'), X), 'degree');
  Factors := SymbolicPolys.FactorList(P('2*x**3 + 4*x**2 + 2*x'), C);
  CheckText('2', C);
  TestKit.CheckInt(2, Length(Factors), 'two factors');
  CheckText('x + y', SymbolicPolys.Numerator(P('1/x + 1/y')));
  CheckText('x*y', SymbolicPolys.Denominator(P('1/x + 1/y')));
  Factors := SymbolicPolys.FactorInteger(P('600851475143').Value.Num);
  TestKit.CheckInt(4, Length(Factors), 'the factors of 600851475143');
  CheckText('6857', Factors[3].Expr);
end;

procedure TestNumbers;
var
  X: TExpr;
  Z: TComplexArray;
  Roots: TSymbolicRoots;
begin
  X := SymbolicX.Symbol('x');
  Z := SymbolicSolvers.NRoots(P('x**5 - x - 1'), X);
  TestKit.CheckInt(5, Length(Z), 'five roots');
  TestKit.CheckNear(1.1673039782614187, Z[0].Re, 'the real one', 1e-14);
  TestKit.CheckNear(0, Z[0].Im, 'is real', 0);
  TestKit.CheckNear(-0.7648844336005847, Z[1].Re, 'the next', 1e-13);
  TestKit.CheckNear(-0.3524715460317263, Z[1].Im, 'the next', 1e-13);
  Z := SymbolicSolvers.NRoots(P('x**3*(x - 2)'), X);
  TestKit.CheckNear(0, Z[2].Re, '0 three times', 0);
  TestKit.CheckNear(2, Z[3].Re, 'and 2', 1e-14);
  TestKit.CheckNear(0.7390851332151607, SymbolicSolvers.FindRoot(P(
    'cos(x) - x'), X, 1), 'cos(x) = x', 1e-14);
  TestKit.CheckNear(0.5671432904097838, SymbolicSolvers.FindRoot(P(
    'x*exp(x) - 1'), X, 1), 'x*exp(x) = 1', 1e-14);
  Roots := SymbolicSolvers.PolyRoots(P('(x - 1)*(x - 2)**3'), X);
  TestKit.CheckInt(2, Length(Roots), 'two roots');
  TestKit.CheckInt(4, Roots[0].Count + Roots[1].Count, 'once and thrice');
  TestKit.CheckStr('-sqrt(3); sqrt(3)', Join(SymbolicSolvers.Solve(X ** 2,
    SymbolicX.Whole(3), X)), 'x**2 = 3');
end;

procedure TestSameValue;
begin
  TestKit.Check(SymbolicSimplify.SameValue(P('sin(2*x)'), P(
    '2*sin(x)*cos(x)')), 'sin(2*x)');
  TestKit.Check(SymbolicSimplify.SameValue(P('sqrt(3 + 2*sqrt(2))'), P(
    '1 + sqrt(2)')), 'nested roots');
  TestKit.Check(not SymbolicSimplify.SameValue(P('sin(2*x)'), P(
    '2*sin(x)')), 'not sin(2*x)');
  TestKit.Check(not SymbolicSimplify.SameValue(P('sqrt(x**2)'), P('x')),
    'not for a negative x');
  TestKit.Check(not SymbolicSimplify.SameValue(P('pi'), P('355/113')),
    'not pi');
end;

type
  TFailing = procedure;

procedure NoFormula;
begin
  SymbolicSolvers.Solve(P('x**5 - x - 1'), P('x'));
end;

procedure NoWay;
begin
  SymbolicSolvers.Solve(P('x*exp(x) - 1'), P('x'));
end;

procedure NoSymbol;
begin
  SymbolicSolvers.Solve(P('x - 1'), P('2*x'));
end;

procedure NoSymbolToIntegrate;
begin
  SymbolicIntegrals.Integrate(P('x - 1'), P('2*x'));
end;

procedure SymbolLeft;
begin
  SymbolicX.Evaluate(P('x + 1'));
end;

procedure NotReal;
begin
  SymbolicX.Evaluate(P('sqrt(-2)'));
end;

procedure NoPolynomial;
begin
  SymbolicPolys.Coefficients(P('sin(x)'), P('x'));
end;

procedure NoNumber;
begin
  P('x').Value;
end;

procedure NoRoot;
begin
  SymbolicSolvers.FindRoot(P('x**2 + 1'), P('x'), 0.5);
end;

procedure Fails(Proc: TFailing; Kind: ExceptClass; const What: string);
begin
  try
    Proc();
    TestKit.Check(False, 'no error: ' + What);
  except
    on E: Exception do
      TestKit.CheckStr(Kind.ClassName, E.ClassName, What);
  end;
end;

procedure TestErrors;
const
  BAD: array[0..11] of string = ('', 'x +', '(x', 'x)', 'x y', '2x',
    'sin x', 'foo(x)', 'x ** ', '3..2', 'x $ y', 'sin()');
var
  I: Integer;
begin
  for I := 0 to High(BAD) do
    try
      P(BAD[I]);
      TestKit.Check(False, 'no error for "' + BAD[I] + '"');
    except
      on EExprParseError do
        TestKit.Check(True, BAD[I]);
    end;
  Fails(@NoFormula, ESolveError, 'a root without a formula');
  Fails(@NoWay, ESolveError, 'no way');
  Fails(@NoSymbol, ESymbolicError, 'no symbol');
  Fails(@NoSymbolToIntegrate, ESymbolicError, 'no symbol to integrate');
  Fails(@SymbolLeft, ESymbolicError, 'a symbol is left');
  Fails(@NotReal, ESymbolicError, 'not real');
  Fails(@NoPolynomial, EPolyError, 'no polynomial');
  Fails(@NoNumber, ESymbolicError, 'no number');
  Fails(@NoRoot, ESolveError, 'no root');
end;

begin
  DefaultFormatSettings.DecimalSeparator := '.';
  TestTexts;
  TestValues;
  TestIntegrals;
  TestAssumptions;
  TestDecimals;
  TestExpressions;
  TestPolynomials;
  TestNumbers;
  TestSameValue;
  TestErrors;
  Halt(TestKit.TestFinish);
end.
