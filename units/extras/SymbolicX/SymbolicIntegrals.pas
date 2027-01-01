unit SymbolicIntegrals;

{ SymbolicIntegrals - integrals of the expressions of SymbolicX, after
  sympy.integrals (sympy 1.14.0, Copyright (c) 2006-2023 SymPy Development
  Team, BSD licence, LICENSE-sympy.txt; units/extras).

    SymbolicIntegrals.Integrate(ParseExpr('x*exp(x)'), X)
      x*exp(x) - exp(x)
    SymbolicIntegrals.Integrate(ParseExpr('exp(-x**2)'), X,
      NegativeInfinity, Infinity)
      sqrt(pi)

  Every antiderivative is differentiated and compared with the function
  before it is given back, and every integral between limits is compared with
  one computed in numbers. What does not pass, or for which no way is known,
  stays an integral, as in sympy: Integral(exp(x)/x, x). HasIntegral tells
  whether something is left, and NIntegrate computes a number.

  The ways are those that one learns: a table, partial fractions, a new
  variable, integration by parts, products of polynomials with exp, sin and
  cos, square roots of polynomials of the second degree, and rational
  functions of sin and cos or of exp. There is no complete algorithm (Risch)
  as in sympy, and no result has special functions other than erf. So some
  integrals that sympy finds stay unevaluated here. An antiderivative may
  look different from sympy's, by a constant or in form.

  No conditions are given: the integral of x**n is x**(n + 1)/(n + 1), which
  is not true for n = -1 (sympy writes a Piecewise there). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, BigNum, Fractions, CMath, SymbolicX, SymbolicPolys,
  SymbolicSimplify, SymbolicSolvers;

type
  { NIntegrate finds no value }
  EIntegralError = class(ESymbolicError);

{ integrate(F, X): a function whose derivative is F }
function Integrate(const F, X: TExpr): TExpr; overload;
{ integrate(F, (X, A, B)); the limits may be Infinity and NegativeInfinity }
function Integrate(const F, X, A, B: TExpr): TExpr; overload;
{ whether an Integral is left somewhere in F }
function HasIntegral(const F: TExpr): Boolean;
{ N(Integral(F, (X, A, B))): the integral as a Double; F may have no other
  symbols. EIntegralError when it does not converge }
function NIntegrate(const F, X, A, B: TExpr): Double;

implementation

const
  { how deep one way may lead to another, and how many are tried in all }
  MAX_DEPTH = 9;
  MAX_TRIES = 400;

threadvar
  Tries: Integer;

function One: TExpr; inline;
begin
  Result := SymbolicX.Whole(1);
end;

function Two: TExpr; inline;
begin
  Result := SymbolicX.Whole(2);
end;

function Inverse(const F: TExpr): TExpr; inline;
begin
  Result := SymbolicX.PowOf(F, SymbolicX.Whole(-1));
end;

function IsNegative(const F: TExpr): Boolean;
begin
  Result := SymbolicX.SignsOf(F) = [sgNegative];
end;

{ a coefficient in a short form }
function Tidy(const F: TExpr): TExpr;
begin
  Result := F;
  if F.Kind = ekNumber then
    Exit;
  try
    Result := SymbolicSimplify.RadSimp(SymbolicPolys.Cancel(F));
    if SymbolicX.CountOps(Result) > SymbolicX.CountOps(F) then
      Result := F;
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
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

{ the coefficients of F as a polynomial in X, lowest first }
function PolyIn(const F, X: TExpr; out C: TExprArray): Boolean;
begin
  C := nil;
  Result := IsRational(F, X);
  if Result then
    try
      Result := SymbolicPolys.TryCoefficients(F, X, C);
    except
      on ESymbolicError do
        Result := False;
    end;
end;

{ F = A*X + B with A <> 0 }
function IsLinear(const F, X: TExpr; out A, B: TExpr): Boolean;
var
  C: TExprArray;
begin
  Result := PolyIn(F, X, C) and (Length(C) = 2);
  if Result then
  begin
    A := C[1];
    B := C[0];
  end;
end;

{ F as a base and an exponent, where a power of a number with X above is one
  of E: 2**x is E**(x*log(2)) }
procedure AsExponential(const F, X: TExpr; out IsExp: Boolean;
  out Exponent: TExpr);
var
  B: TExpr;
begin
  IsExp := False;
  if F.IsFunction('exp') then
  begin
    IsExp := True;
    Exponent := F.Arg(0);
    Exit;
  end;
  if F.Kind <> ekPow then
    Exit;
  B := F.Arg(0);
  if SymbolicX.Has(B, X) or not SymbolicX.Has(F.Arg(1), X) then
    Exit;
  IsExp := True;
  if B.IsConstant('E') then
    Exponent := F.Arg(1)
  else
    Exponent := F.Arg(1) * SymbolicX.Log(B);
end;

{ ---- linear equations for unknown numbers ---- }

{ the numbers C with C[0]*Columns[0] + C[1]*Columns[1] + ... = Target, where
  all of them are fractions of polynomials in X }
function Combination(const Columns: TExprArray; const Target, X: TExpr;
  out C: TExprArray): Boolean;
var
  Rows, Found: TSolutions;
  Nums, Dens, Names, P: TExprArray;
  Den, G: TExpr;
  K, J, N, High_: Integer;
begin
  Result := False;
  C := nil;
  N := Length(Columns);
  Nums := nil;
  Dens := nil;
  SetLength(Nums, N + 1);
  SetLength(Dens, N + 1);
  Den := One;
  for K := 0 to N do
  begin
    if K < N then
      G := SymbolicPolys.Cancel(Columns[K])
    else
      G := SymbolicPolys.Cancel(Target);
    SymbolicSimplify.SplitProduct(G, Nums[K], Dens[K]);
    if not SymbolicX.Has(Dens[K], X) then
    begin
      Nums[K] := G;
      Dens[K] := One;
    end
    else
      Den := SymbolicPolys.PolyLcm(Den, Dens[K]);
  end;
  Rows := nil;
  High_ := -1;
  for K := 0 to N do
  begin
    if not PolyIn(SymbolicPolys.Cancel(Nums[K] * SymbolicPolys.Cancel(Den /
      Dens[K])), X, P) then
      Exit;
    while High_ < High(P) do
    begin
      Inc(High_);
      SetLength(Rows, High_ + 1);
      SetLength(Rows[High_], N + 1);
      for J := 0 to N do
        Rows[High_][J] := SymbolicX.Whole(0);
    end;
    for J := 0 to High(P) do
      Rows[J][K] := P[J];
  end;
  Names := nil;
  for K := 0 to N - 1 do
    SymbolicX.AppendExpr(Names, SymbolicX.Symbol('_k' + IntToStr(K)));
  Found := SymbolicSolvers.SolveLinear(Rows, Names);
  if Length(Found) = 0 then
    Exit;
  { an unknown that can be anything is 0 }
  for K := 0 to N - 1 do
  begin
    G := Found[0][K];
    for J := 0 to N - 1 do
      if SymbolicX.Has(G, Names[J]) then
        G := SymbolicX.Subs(G, Names[J], SymbolicX.Whole(0));
    SymbolicX.AppendExpr(C, G);
  end;
  Result := True;
end;

{ ---- fractions of polynomials ---- }

{ the real and the imaginary part of a number that is written with I; False
  when I is inside of something }
function SplitComplex(const F: TExpr; out Re_, Im_: TExpr): Boolean;
var
  Terms, A, B, Args: TExprArray;
  K, J: Integer;
  Turned: Boolean;
begin
  Result := False;
  A := nil;
  B := nil;
  Terms := SymbolicX.TermsOf(SymbolicPolys.Expand(F));
  for K := 0 to High(Terms) do
  begin
    Turned := False;
    Args := SymbolicX.FactorsOf(Terms[K]);
    for J := 0 to High(Args) do
      if Args[J] = SymbolicX.I then
      begin
        Turned := True;
        Args[J] := One;
      end
      else if not SymbolicX.IsReal(Args[J]) then
        Exit;
    if Turned then
      SymbolicX.AppendExpr(B, SymbolicX.MulOf(Args))
    else
      SymbolicX.AppendExpr(A, SymbolicX.MulOf(Args));
  end;
  Re_ := SymbolicX.AddOf(A);
  Im_ := SymbolicX.AddOf(B);
  Result := True;
end;

{ the integral of N/D for an irreducible D: with the roots of D when its degree
  is above 2 }
function LogsOfRoots(const N, D: TExprArray; const X: TExpr;
  var Outs: TExprArray): Boolean;
var
  Roots: TSymbolicRoots;
  F, DF, R, C, P, Q, A, B, NF: TExpr;
  K: Integer;
begin
  Result := False;
  F := SymbolicPolys.FromCoefficients(D, X);
  NF := SymbolicPolys.FromCoefficients(N, X);
  if not SymbolicX.IsConstantExpr(SymbolicX.Subs(F * NF, X, One)) then
    Exit;
  try
    Roots := SymbolicSolvers.PolyRoots(F, X);
  except
    on ESolveError do
      Exit;
  end;
  DF := SymbolicX.Diff(F, X);
  for K := 0 to High(Roots) do
  begin
    R := Roots[K].Value;
    { the integral would fill a page }
    if (SymbolicX.CountOps(R) > 24) or not SplitComplex(R, P, Q) then
      Exit;
    C := SymbolicSimplify.RadSimp(SymbolicPolys.Cancel(
      SymbolicX.Subs(NF, X, R) / SymbolicX.Subs(DF, X, R)));
    if not SplitComplex(C, A, B) then
      Exit;
    A := SymbolicSimplify.Simplify(A);
    B := SymbolicSimplify.Simplify(B);
    if Q.IsZero then
      SymbolicX.AppendExpr(Outs, A * SymbolicX.Log(X - P))
    else if not IsNegative(Q) then
    begin
      { (A + B*I)*log(x - P - Q*I) and its conjugate }
      if not A.IsZero then
        SymbolicX.AppendExpr(Outs, A * SymbolicX.Log(SymbolicPolys.Expand(
          (X - P) * (X - P) + Q * Q)));
      if not B.IsZero then
        SymbolicX.AppendExpr(Outs, SymbolicX.Whole(-2) * B * SymbolicX.Atan(
          SymbolicPolys.Expand(SymbolicSimplify.RadSimp((X - P) / Q))));
    end;
  end;
  Result := True;
end;

{ N/D where D has every factor once }
function LogPart(const N, D: TExprArray; const X: TExpr;
  out R: TExpr): Boolean;
type
  { factors with the same number before their logarithm }
  TGroup = record
    Coeff, Inner: TExpr;
  end;
var
  Groups: array of TGroup;
  Outs, P, Rest, S, T, G, Q, M, W: TExprArray;
  Factors: TExprFactors;
  C, A, B, Delta, Root, H, U: TExpr;
  K, J: Integer;

  procedure AddLog(const Coeff, Inner: TExpr);
  var
    I: Integer;
  begin
    for I := 0 to High(Groups) do
      if Groups[I].Coeff = Coeff then
      begin
        Groups[I].Inner := SymbolicPolys.Expand(Groups[I].Inner * Inner);
        Exit;
      end;
    SetLength(Groups, Length(Groups) + 1);
    Groups[High(Groups)].Coeff := Coeff;
    Groups[High(Groups)].Inner := Inner;
  end;

begin
  Result := False;
  Groups := nil;
  Outs := nil;
  Factors := SymbolicPolys.FactorList(SymbolicPolys.FromCoefficients(D, X),
    C);
  for K := 0 to High(Factors) do
  begin
    if not SymbolicX.Has(Factors[K].Expr, X) then
      Continue;
    if not PolyIn(Factors[K].Expr, X, P) then
      Exit;
    { N/D = M/P + ...: M is N times the inverse of the rest, modulo P }
    SymbolicPolys.UDivMod(D, P, Rest, W);
    if High(P) = High(D) then
      M := SymbolicPolys.UScale(N, Inverse(Rest[0]))
    else
    begin
      SymbolicPolys.UExtGcd(Rest, P, S, T, G);
      SymbolicPolys.UDivMod(SymbolicPolys.UMul(N, S), P, Q, M);
    end;
    if Length(M) = 0 then
      Continue;
    { a number times the derivative }
    T := SymbolicPolys.UDiff(P);
    SymbolicPolys.UDivMod(M, T, Q, W);
    if (Length(W) = 0) and (Length(Q) = 1) then
    begin
      AddLog(Q[0], Factors[K].Expr);
      Continue;
    end;
    if High(P) > 2 then
    begin
      if not LogsOfRoots(M, P, X, Outs) then
        Exit;
      Continue;
    end;
    { A*x**2 + B*x + P[0] }
    A := P[2];
    B := P[1];
    C := SymbolicX.Whole(0);
    if Length(M) = 2 then
      C := SymbolicPolys.Normal(M[1] / (Two * A));
    H := SymbolicPolys.Normal(M[0] - C * B);
    Delta := SymbolicPolys.Factor(SymbolicX.Whole(4) * A * P[0] - B * B);
    if IsNegative(Delta) then
    begin
      { two real roots }
      Root := SymbolicSolvers.RootOfProduct(-Delta);
      U := SymbolicSimplify.RadSimp(H / Root);
      SymbolicX.AppendExpr(Outs, SymbolicPolys.Expand(C + U) * SymbolicX.Log(
        SymbolicPolys.Expand(X + (B - Root) / (Two * A))));
      SymbolicX.AppendExpr(Outs, SymbolicPolys.Expand(C - U) * SymbolicX.Log(
        SymbolicPolys.Expand(X + (B + Root) / (Two * A))));
      Continue;
    end;
    Root := SymbolicSolvers.RootOfProduct(Delta);
    if not C.IsZero then
      AddLog(C, Factors[K].Expr);
    SymbolicX.AppendExpr(Outs, SymbolicSimplify.RadSimp(Two * H / Root) *
      SymbolicX.Atan(SymbolicPolys.Expand(SymbolicSimplify.RadSimp(
      SymbolicPolys.Cancel((Two * A * X + B) / Root)))));
  end;
  for J := 0 to High(Groups) do
    SymbolicX.AppendExpr(Outs, Groups[J].Coeff *
      SymbolicX.Log(Groups[J].Inner));
  R := SymbolicX.AddOf(Outs);
  Result := True;
end;

{ Horowitz and Ostrogradsky: the integral of N/D is a fraction and logarithms }
function RationalPart(const F, X: TExpr; out R: TExpr): Boolean;
var
  Num, Den, G: TExpr;
  N, D, Q, W, E, S, C, Cols: TExprArray;
  Outs: TExprArray;
  K: Integer;
begin
  Result := False;
  G := SymbolicPolys.Cancel(F);
  if not SymbolicX.Has(G, X) then
  begin
    R := G * X;
    Exit(True);
  end;
  SymbolicSimplify.SplitProduct(G, Num, Den);
  if not PolyIn(Num, X, N) or not PolyIn(Den, X, D) then
    Exit;
  Outs := nil;
  if Length(N) >= Length(D) then
  begin
    SymbolicPolys.UDivMod(N, D, Q, W);
    for K := 0 to High(Q) do
      SymbolicX.AppendExpr(Outs, Q[K] * SymbolicX.PowOf(X,
        SymbolicX.Whole(K + 1)) / SymbolicX.Whole(K + 1));
    N := W;
  end;
  if Length(N) > 0 then
  begin
    E := SymbolicPolys.UGcd(D, SymbolicPolys.UDiff(D));
    if Length(E) > 1 then
    begin
      SymbolicPolys.UDivMod(D, E, S, W);
      Num := SymbolicPolys.FromCoefficients(E, X);
      Den := SymbolicPolys.FromCoefficients(S, X);
      Cols := nil;
      for K := 0 to High(E) - 1 do
        SymbolicX.AppendExpr(Cols, SymbolicX.Diff(SymbolicX.PowOf(X,
          SymbolicX.Whole(K)) / Num, X));
      for K := 0 to High(S) - 1 do
        SymbolicX.AppendExpr(Cols, SymbolicX.PowOf(X, SymbolicX.Whole(K)) /
          Den);
      if not Combination(Cols, SymbolicPolys.FromCoefficients(N, X) /
        SymbolicPolys.FromCoefficients(D, X), X, C) then
        Exit;
      SymbolicX.AppendExpr(Outs, SymbolicPolys.Cancel(
        SymbolicPolys.FromCoefficients(SymbolicPolys.UTrim(Copy(C, 0,
        High(E))), X) / Num));
      N := SymbolicPolys.UTrim(Copy(C, High(E), High(S)));
      D := S;
    end;
    if Length(N) > 0 then
    begin
      if not LogPart(N, D, X, G) then
        Exit;
      SymbolicX.AppendExpr(Outs, G);
    end;
  end;
  R := SymbolicX.AddOf(Outs);
  Result := True;
end;

{ ---- the table ---- }

{ the integral of the function Name, by its argument U }
function TableEntry(const Name: string; const U: TExpr;
  out R: TExpr): Boolean;
var
  Sq: TExpr;
begin
  Result := True;
  Sq := U * U;
  case Name of
    'exp': R := SymbolicX.Exp(U);
    'log': R := U * SymbolicX.Log(U) - U;
    'sin': R := -SymbolicX.Cos(U);
    'cos': R := SymbolicX.Sin(U);
    'tan': R := -SymbolicX.Log(SymbolicX.Cos(U));
    'cot': R := SymbolicX.Log(SymbolicX.Sin(U));
    'sinh': R := SymbolicX.Cosh(U);
    'cosh': R := SymbolicX.Sinh(U);
    'tanh': R := SymbolicX.Log(SymbolicX.Cosh(U));
    'coth': R := SymbolicX.Log(SymbolicX.Sinh(U));
    'asin': R := U * SymbolicX.Asin(U) + SymbolicX.Sqrt(One - Sq);
    'acos': R := U * SymbolicX.Acos(U) - SymbolicX.Sqrt(One - Sq);
    'atan': R := U * SymbolicX.Atan(U) - SymbolicX.Log(Sq + One) / Two;
    'asinh': R := U * SymbolicX.Asinh(U) - SymbolicX.Sqrt(Sq + One);
    'acosh': R := U * SymbolicX.Acosh(U) - SymbolicX.Sqrt(U - One) *
      SymbolicX.Sqrt(U + One);
    'atanh': R := U * SymbolicX.Atanh(U) + SymbolicX.Log(One - Sq) / Two;
    'erf': R := U * SymbolicX.Erf(U) + SymbolicX.Exp(-Sq) /
      SymbolicX.Sqrt(SymbolicX.Pi);
    'Abs': R := U * SymbolicX.Abs(U) / Two;
    'sign': R := SymbolicX.Abs(U);
  else
    Result := False;
  end;
end;

{ f(a*x + b), (a*x + b)**n and c**(a*x + b) }
function FromTable(const F, X: TExpr; out R: TExpr): Boolean;
var
  A, B, U, N, G: TExpr;
  IsExp: Boolean;
begin
  Result := False;
  if F.Kind = ekFunction then
  begin
    if IsLinear(F.Arg(0), X, A, B) and TableEntry(F.Name, F.Arg(0), R) then
    begin
      R := R / A;
      Result := True;
    end;
    Exit;
  end;
  if F = X then
  begin
    R := X * X / Two;
    Exit(True);
  end;
  if F.Kind <> ekPow then
    Exit;
  U := F.Arg(0);
  N := F.Arg(1);
  if not SymbolicX.Has(N, X) and IsLinear(U, X, A, B) then
  begin
    if N = SymbolicX.Whole(-1) then
      R := SymbolicX.Log(U) / A
    else
      R := SymbolicX.PowOf(U, N + One) / (A * (N + One));
    Exit(True);
  end;
  AsExponential(F, X, IsExp, G);
  if IsExp and IsLinear(G, X, A, B) then
  begin
    R := F / A;
    Result := True;
  end;
end;

{ ---- polynomials with exp, sin and cos ---- }

type
  { Coeff times the sine or the cosine of Angle }
  TWave = record
    Coeff, Angle: TExpr;
    Sine: Boolean;
  end;
  TWaves = array of TWave;

{ a product of sines and cosines as a sum, over the angles together }
procedure TidyWaves(var W: TWaves); forward;

function WavesOf(const Args: TExprArray; const X: TExpr; out Rest: TExpr;
  out Waves: TWaves): Boolean;
var
  Next: TWaves;
  B, N, P, Q: TExpr;
  K, J, M: Integer;
  Sine: Boolean;
begin
  Result := False;
  Rest := One;
  Waves := nil;
  SetLength(Waves, 1);
  Waves[0].Coeff := One;
  Waves[0].Angle := SymbolicX.Whole(0);
  Waves[0].Sine := False;
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, N);
    Sine := B.IsFunction('sin');
    if not (Sine or B.IsFunction('cos')) or not SymbolicX.Has(B, X) then
    begin
      Rest := Rest * Args[K];
      Continue;
    end;
    if not N.IsInteger or IsNegative(N) or not IsLinear(B.Arg(0), X, P,
      Q) then
      Exit;
    for M := 1 to BigNum.BigToInt64(N.Value.Num) do
    begin
      if Length(Waves) > 200 then
        Exit;
      Next := nil;
      SetLength(Next, 2 * Length(Waves));
      for J := 0 to High(Waves) do
      begin
        { with a + b and with a - b }
        Next[2 * J].Angle := Waves[J].Angle + B.Arg(0);
        Next[2 * J + 1].Angle := Waves[J].Angle - B.Arg(0);
        Next[2 * J].Sine := Waves[J].Sine <> Sine;
        Next[2 * J + 1].Sine := Waves[J].Sine <> Sine;
        P := Waves[J].Coeff / Two;
        Q := P;
        { sin(a)*sin(b) = (cos(a - b) - cos(a + b))/2,
          cos(a)*sin(b) = (sin(a + b) - sin(a - b))/2 }
        if Waves[J].Sine and Sine then
          P := -P
        else if Sine then
          Q := -Q;
        Next[2 * J].Coeff := P;
        Next[2 * J + 1].Coeff := Q;
      end;
      Waves := Next;
      TidyWaves(Waves);
    end;
  end;
  Result := True;
end;

{ sin(-a) is -sin(a), and waves with the same angle are one }
procedure TidyWaves(var W: TWaves);
var
  K, J, N: Integer;
begin
  N := 0;
  for K := 0 to High(W) do
  begin
    if SymbolicX.CouldExtractMinus(W[K].Angle) then
    begin
      W[K].Angle := -W[K].Angle;
      if W[K].Sine then
        W[K].Coeff := -W[K].Coeff;
    end;
    if W[K].Angle.IsZero and W[K].Sine then
      Continue;
    J := 0;
    while (J < N) and not ((W[J].Angle = W[K].Angle) and
      (W[J].Sine = W[K].Sine)) do
      Inc(J);
    if J < N then
      W[J].Coeff := W[J].Coeff + W[K].Coeff
    else
    begin
      W[N] := W[K];
      Inc(N);
    end;
  end;
  SetLength(W, N);
end;

{ a polynomial times exp(a*x + b) times sin or cos of c*x + d }
function PolyExpWave(const P: TExprArray; const Front, A: TExpr;
  const W: TWave; const X: TExpr; out R: TExpr): Boolean;
var
  C, D, Det, S, T: TExpr;
  U, V, SumU, SumV, NewU, NewV: TExprArray;
begin
  { (U*cos + V*sin)*exp(a*x) has the derivative
    ((U' + a*U + c*V)*cos + (V' + a*V - c*U)*sin)*exp(a*x). So take U and V
    for the polynomial itself, then again for minus their derivatives }
  Result := False;
  C := SymbolicX.Whole(0);
  if SymbolicX.Has(W.Angle, X) and not IsLinear(W.Angle, X, C, D) then
    Exit;
  Det := SymbolicPolys.Normal(A * A + C * C);
  if Det.IsZero then
    Exit;
  U := nil;
  V := nil;
  if W.Sine then
    V := P
  else
    U := P;
  SumU := nil;
  SumV := nil;
  while (Length(U) > 0) or (Length(V) > 0) do
  begin
    { the inverse of (a c; -c a) }
    NewU := SymbolicPolys.UAdd(SymbolicPolys.UScale(U, A / Det),
      SymbolicPolys.UScale(V, -C / Det));
    NewV := SymbolicPolys.UAdd(SymbolicPolys.UScale(U, C / Det),
      SymbolicPolys.UScale(V, A / Det));
    SumU := SymbolicPolys.UAdd(SumU, NewU);
    SumV := SymbolicPolys.UAdd(SumV, NewV);
    U := SymbolicPolys.UScale(SymbolicPolys.UDiff(NewU),
      SymbolicX.Whole(-1));
    V := SymbolicPolys.UScale(SymbolicPolys.UDiff(NewV),
      SymbolicX.Whole(-1));
  end;
  S := SymbolicPolys.FromCoefficients(SumU, X);
  T := SymbolicPolys.FromCoefficients(SumV, X);
  if SymbolicX.Has(W.Angle, X) then
  begin
    S := S * SymbolicX.Cos(W.Angle);
    T := T * SymbolicX.Sin(W.Angle);
  end
  else if W.Sine then
    S := T * SymbolicX.Sin(W.Angle)
  else
    S := S * SymbolicX.Cos(W.Angle);
  if not SymbolicX.Has(W.Angle, X) then
    T := SymbolicX.Whole(0);
  R := SymbolicPolys.ExpandMul(W.Coeff * Front * (S + T));
  Result := True;
end;

function PolyExpTrig(const F, X: TExpr; out R: TExpr): Boolean;
var
  Args, P, Outs: TExprArray;
  Waves: TWaves;
  Rest, Front, Poly, A, B, G, T, Angle: TExpr;
  K, Count: Integer;
  IsExp, OneAngle: Boolean;
begin
  Result := False;
  Args := SymbolicX.FactorsOf(F);
  { sin(x)**2*cos(x): the result is written with x too, not with 2*x }
  OneAngle := True;
  Count := 0;
  Angle := SymbolicX.Whole(0);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], A, B);
    if A.IsFunction('sin') or A.IsFunction('cos') then
    begin
      OneAngle := OneAngle and (Angle.IsZero or (Angle = A.Arg(0)));
      Angle := A.Arg(0);
      Inc(Count, 1 + Ord(not B.IsOne));
    end;
  end;
  if OneAngle and (Count > 1) and (Angle <> X) then
  begin
    { the angle for the variable }
    if not IsLinear(Angle, X, A, B) then
      Exit;
    T := SymbolicX.Symbol('_a');
    Result := PolyExpTrig(SymbolicPolys.ExpandMul(SymbolicX.Subs(
      SymbolicX.Subs(F, Angle, T), X, (T - B) / A) / A), T, G);
    if Result then
      R := SymbolicX.Subs(G, T, Angle);
    Exit;
  end;
  if not WavesOf(Args, X, Rest, Waves) then
    Exit;
  Front := One;
  Poly := One;
  A := SymbolicX.Whole(0);
  Args := SymbolicX.FactorsOf(Rest);
  for K := 0 to High(Args) do
  begin
    AsExponential(Args[K], X, IsExp, G);
    if IsExp then
    begin
      if not IsLinear(G, X, B, T) then
        Exit;
      A := A + B;
      Front := Front * Args[K];
    end
    else
      Poly := Poly * Args[K];
  end;
  if (Front.IsOne and not SymbolicX.Has(Angle, X)) or
    not PolyIn(Poly, X, P) or (Length(P) > 40) then
    Exit;
  Outs := nil;
  for K := 0 to High(Waves) do
  begin
    if Waves[K].Coeff.IsZero then
      Continue;
    { the waves with the angle 0 are plain polynomials }
    if Front.IsOne and not SymbolicX.Has(Waves[K].Angle, X) then
    begin
      G := SymbolicX.Cos(Waves[K].Angle);
      if Waves[K].Sine then
        G := SymbolicX.Sin(Waves[K].Angle);
      if not RationalPart(Poly, X, T) then
        Exit;
      T := T * Waves[K].Coeff * G;
    end
    else if not PolyExpWave(P, Front, A, Waves[K], X, T) then
      Exit;
    SymbolicX.AppendExpr(Outs, T);
  end;
  R := SymbolicX.AddOf(Outs);
  if OneAngle and (Count > 1) then
    R := SymbolicPolys.ExpandTrig(R);
  Result := True;
end;

{ a fraction times exp(g): the integral is y*exp(g) with a fraction y, maybe
  and erf. y' + g'*y = the fraction }
function FractionExp(const F, X: TExpr; out R: TExpr): Boolean;
var
  Args, C, Cols, Basis, D, E: TExprArray;
  Rest, Front, G, H, DG, Num, Den, A, Erf_, Root: TExpr;
  K, M, Top: Integer;
  IsExp: Boolean;
begin
  Result := False;
  Args := SymbolicX.FactorsOf(F);
  Rest := One;
  Front := One;
  G := SymbolicX.Whole(0);
  for K := 0 to High(Args) do
  begin
    AsExponential(Args[K], X, IsExp, H);
    if IsExp then
    begin
      G := G + H;
      Front := Front * Args[K];
    end
    else
      Rest := Rest * Args[K];
  end;
  if G.IsZero or not IsRational(G, X) or not IsRational(Rest, X) then
    Exit;
  Rest := SymbolicPolys.Cancel(Rest);
  SymbolicSimplify.SplitProduct(Rest, Num, Den);
  if not PolyIn(Num, X, C) or not PolyIn(Den, X, D) then
    Exit;
  DG := SymbolicPolys.Cancel(SymbolicX.Diff(G, X));
  { the highest power that y can have }
  Top := High(C) - High(D) + 1;
  if PolyIn(DG, X, E) then
    Top := High(C) - High(D) - High(E);
  E := SymbolicPolys.UGcd(D, SymbolicPolys.UDiff(D));
  M := High(E) + Math.Max(Top, 0);
  if M > 24 then
    Exit;
  Den := SymbolicPolys.FromCoefficients(E, X);
  Basis := nil;
  Cols := nil;
  for K := 0 to M do
  begin
    H := SymbolicX.PowOf(X, SymbolicX.Whole(K)) / Den;
    SymbolicX.AppendExpr(Basis, H);
    SymbolicX.AppendExpr(Cols, SymbolicX.Diff(H, X) + DG * H);
  end;
  { exp(-x**2) itself }
  Erf_ := SymbolicX.Whole(0);
  if PolyIn(G, X, D) and (Length(D) = 3) then
  begin
    { A*x**2 + B*x + C = A*(x + B/(2*A))**2 + C - B**2/(4*A) }
    A := D[2];
    Root := SymbolicSolvers.RootOfProduct(SymbolicPolys.Factor(-A));
    if not SymbolicX.Has(Root, SymbolicX.I) then
      Erf_ := SymbolicX.Sqrt(SymbolicX.Pi) / (Two * Root) *
        SymbolicX.Exp(SymbolicPolys.Cancel(D[0] - D[1] * D[1] /
        (SymbolicX.Whole(4) * A))) * SymbolicX.Erf(SymbolicPolys.Expand(
        SymbolicSimplify.RadSimp(Root * (X + D[1] / (Two * A)))));
    if not Erf_.IsZero then
      SymbolicX.AppendExpr(Cols, One);
  end;
  if not Combination(Cols, Rest, X, C) then
    Exit;
  H := SymbolicX.Whole(0);
  for K := 0 to High(Basis) do
    H := H + C[K] * Basis[K];
  H := SymbolicPolys.Cancel(H);
  { every term with its own exp, as sympy writes it, unless it is a fraction }
  R := SymbolicPolys.ExpandMul(H * Front);
  if Length(C) > Length(Basis) then
    R := R + C[High(C)] * Erf_;
  Result := True;
end;

{ ---- square roots of A*x**2 + B*x + C ---- }

{ the integral of 1/sqrt(Q) }
function InverseRoot(const Q: TExprArray; const X: TExpr): TExpr;
var
  A, B, Delta, U, Root: TExpr;
begin
  A := Q[2];
  B := Q[1];
  Delta := SymbolicPolys.Factor(SymbolicX.Whole(4) * A * Q[0] - B * B);
  U := Two * A * X + B;
  if IsNegative(A) then
  begin
    Root := SymbolicSolvers.RootOfProduct(-Delta);
    B := SymbolicSolvers.RootOfProduct(-A);
    if SymbolicX.IsPositive(Root) then
      Exit(-Inverse(B) * SymbolicX.Asin(SymbolicPolys.Expand(
        SymbolicSimplify.RadSimp(U / Root))));
    { true for a negative root, too }
    Exit(-Inverse(B) * SymbolicX.Atan(SymbolicPolys.Cancel(U / (Two * B)) /
      SymbolicX.Sqrt(SymbolicPolys.FromCoefficients(Q, X))));
  end;
  Root := SymbolicSolvers.RootOfProduct(A);
  if SymbolicX.SignsOf(Delta) = [sgPositive] then
    Result := SymbolicX.Asinh(SymbolicPolys.Expand(SymbolicSimplify.RadSimp(
      U / SymbolicSolvers.RootOfProduct(Delta)))) / Root
  else
    Result := SymbolicX.Log(SymbolicPolys.Expand(U / Two) + Root *
      SymbolicX.Sqrt(SymbolicPolys.FromCoefficients(Q, X))) / Root;
end;

{ the integral of 1/((x - P)*sqrt(Q)) }
function InverseLinearRoot(const Q: TExprArray; const X, P: TExpr): TExpr;
var
  A, B, C, U, Root, S: TExpr;
begin
  { Q as a polynomial in U = x - P }
  A := Q[2];
  B := SymbolicPolys.Normal(Q[1] + Two * A * P);
  C := SymbolicPolys.Normal(Q[0] + Q[1] * P + A * P * P);
  U := X - P;
  S := SymbolicX.Sqrt(SymbolicPolys.FromCoefficients(Q, X));
  if C.IsZero then
    Exit(-Two * S / (B * U));
  if IsNegative(C) then
  begin
    Root := SymbolicSolvers.RootOfProduct(-C);
    Result := SymbolicX.Atan(SymbolicPolys.Expand(B * U + Two * C) / (Two *
      Root * S)) / Root;
  end
  else
  begin
    Root := SymbolicSolvers.RootOfProduct(C);
    Result := -SymbolicX.Log((SymbolicPolys.Expand(B * U / Two + C) + Root *
      S) / U) / Root;
  end;
end;

{ a fraction times an odd power of sqrt(Q) }
function QuadraticRoot(const F, X: TExpr; out R: TExpr): Boolean;
var
  Args, Q, C, Cols, Parts, P: TExprArray;
  Base, Rest, B, N, QE, Num, Den, E, H, S: TExpr;
  Factors: TExprFactors;
  K, M, Top: Integer;
begin
  Result := False;
  Base := SymbolicX.Whole(0);
  Rest := One;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, N);
    if (N.Kind = ekNumber) and not N.IsInteger and SymbolicX.Has(B, X) then
    begin
      if not Base.IsZero and (Base <> B) or not (N * Two).IsInteger then
        Exit;
      Base := B;
      { times sqrt(Q) for the 1/sqrt(Q) in front of all }
      Rest := Rest * SymbolicX.PowOf(B, N + SymbolicX.Rational(1, 2));
    end
    else
      Rest := Rest * Args[K];
  end;
  if Base.IsZero or not PolyIn(Base, X, Q) or (Length(Q) <> 3) or
    not IsRational(Rest, X) or SymbolicPolys.Normal(SymbolicX.Whole(4) *
    Q[2] * Q[0] - Q[1] * Q[1]).IsZero then
    Exit;
  QE := SymbolicPolys.FromCoefficients(Q, X);
  Rest := SymbolicPolys.Cancel(Rest);
  SymbolicSimplify.SplitProduct(Rest, Num, Den);
  if not PolyIn(Num, X, C) or not PolyIn(Den, X, P) then
    Exit;
  { the integral is y*sqrt(Q) and the two above; E is what y has below the
    line }
  E := One;
  Parts := nil;
  Factors := SymbolicPolys.FactorList(Den, H);
  for K := 0 to High(Factors) do
  begin
    B := Factors[K].Expr;
    if not SymbolicX.Has(B, X) then
      Continue;
    M := Factors[K].Count;
    if not SymbolicPolys.IsZeroFraction(SymbolicPolys.Cancel(QE / B) * B -
      QE) or IsRational(Inverse(SymbolicPolys.Cancel(QE / B)), X) and
      SymbolicX.Has(SymbolicPolys.Denominator(QE / B), X) then
    begin
      { no factor of Q }
      Dec(M);
      if not PolyIn(B, X, P) or (Length(P) <> 2) then
        Exit;
      SymbolicX.AppendExpr(Parts, SymbolicPolys.Normal(-P[0] / P[1]));
    end;
    E := E * SymbolicX.PowOf(B, SymbolicX.Whole(M));
  end;
  Top := SymbolicPolys.Degree(Num, X) - SymbolicPolys.Degree(Den, X);
  M := Math.Max(SymbolicPolys.Degree(SymbolicPolys.Expand(E), X), 0) +
    Math.Max(Top, 0) + 1;
  if M > 24 then
    Exit;
  Cols := nil;
  Args := nil;
  for K := 0 to M do
  begin
    H := SymbolicX.PowOf(X, SymbolicX.Whole(K)) / E;
    SymbolicX.AppendExpr(Args, H);
    SymbolicX.AppendExpr(Cols, SymbolicX.Diff(H, X) * QE + H *
      SymbolicX.Diff(QE, X) / Two);
  end;
  SymbolicX.AppendExpr(Cols, One);
  for K := 0 to High(Parts) do
    SymbolicX.AppendExpr(Cols, Inverse(X - Parts[K]));
  if not Combination(Cols, Rest, X, C) then
    Exit;
  H := SymbolicX.Whole(0);
  for K := 0 to M do
    H := H + C[K] * Args[K];
  S := SymbolicX.Sqrt(QE);
  R := SymbolicPolys.ExpandMul(SymbolicPolys.Cancel(H) * S);
  if not C[M + 1].IsZero then
    R := R + C[M + 1] * InverseRoot(Q, X);
  for K := 0 to High(Parts) do
    if not C[M + 2 + K].IsZero then
      R := R + C[M + 2 + K] * InverseLinearRoot(Q, X, Parts[K]);
  Result := True;
end;

{ ---- the search ---- }

function Anti(const F, X: TExpr; Depth: Integer; out R: TExpr): Boolean;
  forward;

{ the parts of F that can be a new variable: arguments, functions, what is
  under a root or in an exponent }
procedure Candidates(const F, X: TExpr; var List: TExprArray);
var
  K: Integer;

  procedure Put(const G: TExpr);
  var
    J: Integer;
  begin
    if (G = X) or not SymbolicX.Has(G, X) then
      Exit;
    for J := 0 to High(List) do
      if List[J] = G then
        Exit;
    SymbolicX.AppendExpr(List, G);
  end;

begin
  if not SymbolicX.Has(F, X) then
    Exit;
  case F.Kind of
    ekFunction:
      begin
        Put(F);
        Put(F.Arg(0));
      end;
    ekPow:
      begin
        Put(F.Arg(0));
        Put(F.Arg(1));
        if not SymbolicX.Has(F.Arg(0), X) then
          Put(F)
        else if F.Arg(1).IsInteger and (F.Arg(0) = X) and
          (F.Arg(1) <> SymbolicX.Whole(-1)) then
          Put(SymbolicX.PowOf(X, SymbolicX.Number(
            Fractions.FractionAbs(F.Arg(1).Value))));
      end;
  end;
  for K := 0 to F.ArgCount - 1 do
    Candidates(F.Arg(K), X, List);
end;

{ a new variable U for a part of F }
function NewVariable(const F, X: TExpr; Depth: Integer;
  out R: TExpr): Boolean;
var
  List: TExprArray;
  U, G, D, V, C, T: TExpr;
  K: Integer;
begin
  Result := False;
  U := SymbolicX.Symbol('_u' + IntToStr(Depth));
  List := nil;
  Candidates(F, X, List);
  for K := 0 to High(List) do
  begin
    V := List[K];
    { exp(-x) is 1/exp(x); 5*x and x + 1 bring nothing new }
    if V.IsFunction('exp') and SymbolicX.CouldExtractMinus(V.Arg(0)) then
      V := Inverse(V);
    { tanh(x)**2 is easier with exp }
    if IsLinear(V, X, C, T) or V.IsFunction('tanh') or
      V.IsFunction('coth') then
      Continue;
    D := SymbolicX.Diff(V, X);
    if D.IsZero or HasIntegral(D) then
      Continue;
    try
      G := SymbolicPolys.Cancel(F / D);
    except
      on EPolyLimit do
        Continue;
      on EPolyError do
        Continue;
    end;
    G := SymbolicX.Subs(G, V, U);
    if SymbolicX.Has(G, X) then
    begin
      { x**4 is (x**2)**2, and x = U - 1 for x + 1 }
      if (V.Kind = ekPow) and (V.Arg(0) = X) then
        G := SymbolicX.Subs(SymbolicPolys.Cancel(G), V, U);
      { x is exp(U) for U = log(x) }
      if SymbolicX.Has(G, X) and V.IsFunction('log') and
        (V.Arg(0) = X) then
        G := SymbolicX.Subs(G, X, SymbolicX.Exp(U));
      if SymbolicX.Has(G, X) then
        Continue;
    end;
    if Anti(G, U, Depth + 1, T) then
    begin
      { log(exp(x)) is x, but for a constant }
      if V.IsFunction('exp') then
        T := SymbolicX.Subs(T, SymbolicX.Log(U), V.Arg(0));
      R := SymbolicX.Subs(T, U, V);
      Exit(True);
    end;
    if Tries > MAX_TRIES then
      Exit;
  end;
end;

{ sin and cos of one angle, and nothing else with X. OnlyOdd: only when one of
  them has odd powers, as in sin(x)**3 }
function RationalTrig(const F, X: TExpr; OnlyOdd: Boolean;
  out R: TExpr): Boolean;
var
  Parts: TExprArray;
  G, H, A, B, Angle, S, C, T, W: TExpr;

  procedure Collect(const E: TExpr);
  var
    K, J: Integer;
  begin
    if not SymbolicX.Has(E, X) then
      Exit;
    if E.Kind = ekFunction then
    begin
      for J := 0 to High(Parts) do
        if Parts[J] = E then
          Exit;
      SymbolicX.AppendExpr(Parts, E);
      Exit;
    end;
    for K := 0 to E.ArgCount - 1 do
      Collect(E.Arg(K));
  end;

  { the integral of E by T, with V for T in the result }
  function ByVariable(const E, V: TExpr): Boolean;
  begin
    Result := RationalPart(E, T, W);
    if Result then
    begin
      { atan(tan(x)) is x, but for a constant }
      if V = SymbolicX.Tan(Angle) then
        W := SymbolicX.Subs(W, SymbolicX.Atan(T), Angle);
      R := SymbolicX.Subs(W, T, V) / A;
    end;
  end;

var
  K, J: Integer;
  AA, BB: TExpr;
begin
  Result := False;
  G := SymbolicSimplify.TrigToSine(F);
  Parts := nil;
  Collect(G);
  if Length(Parts) = 0 then
    Exit;
  Angle := Parts[0].Arg(0);
  for K := 0 to High(Parts) do
  begin
    if not (Parts[K].IsFunction('sin') or Parts[K].IsFunction('cos')) or
      not IsLinear(Parts[K].Arg(0), X, AA, BB) then
      Exit;
    { the smallest angle }
    H := Parts[K].Arg(0) / Angle;
    if (H.Kind = ekNumber) and not H.IsInteger then
      Angle := Parts[K].Arg(0);
  end;
  if not IsLinear(Angle, X, A, B) then
    Exit;
  if Length(Parts) > 1 then
  begin
    G := SymbolicPolys.ExpandTrig(G);
    Parts := nil;
    Collect(G);
    for J := 0 to High(Parts) do
      if Parts[J].Arg(0) <> Angle then
        Exit;
  end;
  S := SymbolicX.Symbol('_s');
  C := SymbolicX.Symbol('_c');
  T := SymbolicX.Symbol('_t');
  G := SymbolicX.Subs(G, [SymbolicX.Sin(Angle), SymbolicX.Cos(Angle)],
    [S, C]);
  if SymbolicX.Has(G, X) or not IsRational(G, S) or not IsRational(G, C) then
    Exit;
  G := SymbolicPolys.Cancel(G);
  { odd in the cosine: T = sin }
  if SymbolicPolys.IsZeroFraction(SymbolicX.Subs(G, C, -C) + G) then
  begin
    H := SymbolicPolys.Cancel(G / C);
    H := SymbolicX.Subs(H, [S, C], [T, SymbolicX.Sqrt(One - T * T)]);
    if ByVariable(H, SymbolicX.Sin(Angle)) then
      Exit(True);
  end;
  { odd in the sine: T = cos }
  if SymbolicPolys.IsZeroFraction(SymbolicX.Subs(G, S, -S) + G) then
  begin
    H := SymbolicPolys.Cancel(-G / S);
    H := SymbolicX.Subs(H, [S, C], [SymbolicX.Sqrt(One - T * T), T]);
    if ByVariable(H, SymbolicX.Cos(Angle)) then
      Exit(True);
  end;
  if OnlyOdd then
    Exit;
  if SymbolicPolys.IsZeroFraction(SymbolicX.Subs(G, [S, C], [-S, -C]) -
    G) then
  begin
    W := SymbolicX.Sqrt(One + T * T);
    H := SymbolicX.Subs(G, [S, C], [T / W, Inverse(W)]) / (One + T * T);
    if ByVariable(H, SymbolicX.Tan(Angle)) then
      Exit(True);
  end;
  W := Inverse(One + T * T);
  H := SymbolicX.Subs(G, [S, C], [Two * T * W, (One - T * T) * W]) * Two * W;
  Result := ByVariable(H, SymbolicX.Tan(Angle / Two));
end;

threadvar
  { for the function that MapExpr calls }
  RootBase, RootVar: TExpr;
  RootPower: Int64;

{ (a*x + b)**(p/q) is t**(p*n/q) }
function RootRule(const F: TExpr; out R: TExpr): Boolean;
begin
  Result := (F.Kind = ekPow) and (F.Arg(1).Kind = ekNumber) and
    (F.Arg(0) = RootBase);
  if Result then
    R := SymbolicX.PowOf(RootVar, F.Arg(1) * SymbolicX.Whole(RootPower));
end;

{ roots of a*x + b: the root is the new variable }
function LinearRoots(const F, X: TExpr; Depth: Integer;
  out R: TExpr): Boolean;
var
  Base, A, B, T, G: TExpr;
  N: Int64;
  Good: Boolean;

  procedure Look(const E: TExpr);
  var
    K: Integer;
    D, M, L: Int64;
  begin
    if not SymbolicX.Has(E, X) then
      Exit;
    if (E.Kind = ekPow) and (E.Arg(1).Kind = ekNumber) and
      not E.Arg(1).IsInteger then
    begin
      if (not Base.IsZero and (E.Arg(0) <> Base)) or
        (BigNum.BigBitLength(E.Arg(1).Value.Den) > 6) then
        Good := False;
      Base := E.Arg(0);
      if not Good then
        Exit;
      { the least common multiple }
      D := BigNum.BigToInt64(E.Arg(1).Value.Den);
      M := N;
      L := D;
      while L <> 0 do
      begin
        K := M mod L;
        M := L;
        L := K;
      end;
      N := N div M * D;
    end;
    for K := 0 to E.ArgCount - 1 do
      Look(E.Arg(K));
  end;

begin
  Result := False;
  Base := SymbolicX.Whole(0);
  N := 1;
  Good := True;
  Look(F);
  if not Good or (N = 1) or (N > 60) or not IsLinear(Base, X, A, B) then
    Exit;
  { positive, as a root is }
  T := SymbolicX.Symbol('_r' + IntToStr(Depth), [saPositive]);
  RootBase := Base;
  RootVar := T;
  RootPower := N;
  G := SymbolicX.MapExpr(F, @RootRule);
  G := SymbolicX.Subs(G, X, (SymbolicX.PowOf(T, SymbolicX.Whole(N)) - B) /
    A) * SymbolicX.Whole(N) / A * SymbolicX.PowOf(T, SymbolicX.Whole(N - 1));
  if Anti(G, T, Depth + 1, R) then
  begin
    R := SymbolicX.Subs(R, T, SymbolicX.PowOf(Base,
      SymbolicX.Rational(1, N)));
    Result := True;
  end;
end;

function IsForParts(const F, X: TExpr): Boolean;
begin
  Result := (F.Kind = ekFunction) and SymbolicX.Has(F, X);
  if Result then
    case F.Name of
      'log', 'asin', 'acos', 'atan', 'asinh', 'acosh', 'atanh', 'erf': ;
    else
      Result := False;
    end;
end;

{ the integral of u*v' is u*v minus the integral of u'*v }
function ByParts(const F, X: TExpr; Depth: Integer; out R: TExpr): Boolean;
var
  Args, C: TExprArray;
  U, DV, V, W, B, N: TExpr;
  K, Way: Integer;
  Good: Boolean;
begin
  Result := False;
  Args := SymbolicX.FactorsOf(F);
  { first logarithms and the like for u, then polynomials }
  for Way := 0 to 1 do
  begin
    U := One;
    DV := One;
    for K := 0 to High(Args) do
    begin
      SymbolicX.AsBaseExp(Args[K], B, N);
      if (Way = 0) and N.IsInteger and not IsNegative(N) and
        IsForParts(B, X) or (Way = 1) and PolyIn(Args[K], X, C) then
        U := U * Args[K]
      else
        DV := DV * Args[K];
    end;
    if U.IsOne or ((Way = 1) and DV.IsOne) then
      Continue;
    if not Anti(DV, X, Depth + 2, V) then
      Continue;
    try
      W := SymbolicPolys.Cancel(V * SymbolicX.Diff(U, X));
    except
      on EPolyLimit do
        Continue;
      on EPolyError do
        Continue;
    end;
    Good := Anti(W, X, Depth + 2, B);
    if not Good then
    begin
      { with roots below the line it may only look difficult }
      N := SymbolicSimplify.RadSimp(W);
      Good := (N <> W) and Anti(N, X, Depth + 2, B);
    end;
    if Good then
    begin
      R := SymbolicPolys.ExpandMul(U * V) - B;
      Exit(True);
    end;
  end;
end;

{ the sum of the integrals of the terms }
function AntiSum(const F, X: TExpr; Depth: Integer; out R: TExpr): Boolean;
var
  Terms, Outs: TExprArray;
  T: TExpr;
  K: Integer;
begin
  Result := False;
  Terms := SymbolicX.TermsOf(F);
  Outs := nil;
  for K := 0 to High(Terms) do
  begin
    if not Anti(Terms[K], X, Depth, T) then
      Exit;
    SymbolicX.AppendExpr(Outs, T);
  end;
  R := SymbolicX.AddOf(Outs);
  Result := True;
end;

{ one of the ways, for a product without constant factors }
function AntiProduct(const F, X: TExpr; Depth: Integer;
  out R: TExpr): Boolean;
var
  G: TExpr;
  Trig, Hyper: Boolean;
begin
  if FromTable(F, X, R) then
    Exit(True);
  if IsRational(F, X) then
    Exit(RationalPart(F, X, R));
  Trig := SymbolicX.HasFunction(F, 'sin') or SymbolicX.HasFunction(F,
    'cos') or SymbolicX.HasFunction(F, 'tan') or SymbolicX.HasFunction(F,
    'cot') or SymbolicX.HasFunction(F, 'sec') or SymbolicX.HasFunction(F,
    'csc');
  Hyper := SymbolicX.HasFunction(F, 'sinh') or SymbolicX.HasFunction(F,
    'cosh') or SymbolicX.HasFunction(F, 'tanh') or SymbolicX.HasFunction(F,
    'coth');
  { sin(x)**3 by a new variable, sin(x)**2 by the double angle }
  if Trig and (NewVariable(F, X, Depth, R) or RationalTrig(F, X, True,
    R)) then
    Exit(True);
  if PolyExpTrig(F, X, R) or FractionExp(F, X, R) then
    Exit(True);
  if Trig and RationalTrig(F, X, False, R) then
    Exit(True);
  if QuadraticRoot(F, X, R) then
    Exit(True);
  if not Trig and NewVariable(F, X, Depth, R) then
    Exit(True);
  if LinearRoots(F, X, Depth, R) then
    Exit(True);
  if ByParts(F, X, Depth, R) then
    Exit(True);
  { written in another way }
  G := SymbolicPolys.Expand(F);
  if (G.Kind = ekAdd) and (G <> F) and AntiSum(G, X, Depth + 1, R) then
    Exit(True);
  if Hyper then
  begin
    G := SymbolicSimplify.HyperToExp(F);
    if (G <> F) and Anti(SymbolicPolys.Expand(G), X, Depth + 1, R) then
    begin
      R := SymbolicSimplify.Simplify(R);
      Exit(True);
    end;
  end;
  if Trig then
  begin
    G := SymbolicSimplify.TrigToSine(F);
    if (G <> F) and Anti(G, X, Depth + 1, R) then
      Exit(True);
  end;
  G := SymbolicSimplify.Simplify(F);
  Result := (G <> F) and (Depth < 3) and Anti(G, X, Depth + 3, R);
end;

function Anti(const F, X: TExpr; Depth: Integer; out R: TExpr): Boolean;
var
  Args, Front, Rest: TExprArray;
  G, H: TExpr;
  K: Integer;
begin
  Result := False;
  Inc(Tries);
  if (Depth > MAX_DEPTH) or (Tries > MAX_TRIES) then
    Exit;
  if F.Kind = ekIntegral then
    Exit;
  if not SymbolicX.Has(F, X) then
  begin
    R := F * X;
    Exit(True);
  end;
  try
    Args := SymbolicX.FactorsOf(F);
    Front := nil;
    Rest := nil;
    for K := 0 to High(Args) do
      if SymbolicX.Has(Args[K], X) then
        SymbolicX.AppendExpr(Rest, Args[K])
      else
        SymbolicX.AppendExpr(Front, Args[K]);
    G := SymbolicX.MulOf(Rest);
    if (G.Kind = ekAdd) and not IsRational(G, X) then
    begin
      Result := AntiSum(G, X, Depth, H);
      if not Result then
        { one fraction may be easier than its terms }
        Result := Anti(SymbolicPolys.Cancel(G), X, Depth + 3, H);
    end
    else if (G.Kind = ekAdd) and SymbolicPolys.TryCoefficients(G, X,
      Args) then
      Result := AntiSum(G, X, Depth, H)
    else
      Result := AntiProduct(G, X, Depth, H);
    if Result then
      if Length(Front) = 0 then
        R := H
      else
        R := SymbolicPolys.ExpandMul(SymbolicX.MulOf(Front) * H);
  except
    on EPolyLimit do
      Result := False;
    on EPolyError do
      Result := False;
    on ESolveError do
      Result := False;
  end;
end;

{ whether the derivative of G is F: by the rules, or at all points where both
  have a value }
function IsAntiderivative(const G, F, X: TExpr): Boolean;
var
  D: TExpr;
  Zeros, Others: Integer;
begin
  D := SymbolicX.Diff(G, X) - F;
  if D.IsZero then
    Exit(True);
  if HasIntegral(D) then
    Exit(False);
  SymbolicSimplify.CountZeros(D, Zeros, Others);
  Result := (Others = 0) and ((Zeros > 0) or SymbolicSimplify.IsZeroForm(D));
end;

function HasIntegral(const F: TExpr): Boolean;
var
  K: Integer;
begin
  if F.Kind = ekIntegral then
    Exit(True);
  Result := False;
  for K := 0 to F.ArgCount - 1 do
    Result := Result or HasIntegral(F.Arg(K));
end;

procedure CheckVariable(const X: TExpr);
begin
  if X.Kind <> ekSymbol then
    raise ESymbolicError.Create('the variable must be a symbol, not ' +
      X.ToString);
end;

{ with everything in it checked }
function CheckedAnti(const F, X: TExpr; out R: TExpr): Boolean;
var
  Terms: TExprArray;
  K: Integer;
begin
  Tries := 0;
  Result := Anti(F, X, 0, R) and IsAntiderivative(R, F, X);
  if Result and (R.Kind = ekAdd) then
  begin
    { a number that is added has no meaning }
    Terms := SymbolicX.TermsOf(R);
    for K := 0 to High(Terms) do
      if not SymbolicX.Has(Terms[K], X) then
        Terms[K] := SymbolicX.Whole(0);
    R := SymbolicX.AddOf(Terms);
  end;
end;

{ Integral(F, X) with the constant factors in front }
function LeftIntegral(const F, X: TExpr): TExpr;
var
  Args, Front, Rest: TExprArray;
  K: Integer;
begin
  Args := SymbolicX.FactorsOf(F);
  Front := nil;
  Rest := nil;
  for K := 0 to High(Args) do
    if SymbolicX.Has(Args[K], X) then
      SymbolicX.AppendExpr(Rest, Args[K])
    else
      SymbolicX.AppendExpr(Front, Args[K]);
  Result := SymbolicX.RawIntegral(SymbolicX.MulOf(Rest), X);
  if Length(Front) > 0 then
    Result := SymbolicX.MulOf([SymbolicX.MulOf(Front), Result]);
end;

function Integrate(const F, X: TExpr): TExpr;
var
  Terms, Outs, Left: TExprArray;
  G, R: TExpr;
  K: Integer;
begin
  CheckVariable(X);
  if CheckedAnti(F, X, Result) then
    Exit;
  { what can be done, term by term }
  G := F;
  if G.Kind <> ekAdd then
    G := SymbolicPolys.Expand(F);
  Terms := SymbolicX.TermsOf(G);
  Outs := nil;
  Left := nil;
  if Length(Terms) > 1 then
    for K := 0 to High(Terms) do
      if CheckedAnti(Terms[K], X, R) then
        SymbolicX.AppendExpr(Outs, R)
      else
        SymbolicX.AppendExpr(Left, Terms[K]);
  if Length(Outs) = 0 then
  begin
    Left := nil;
    SymbolicX.AppendExpr(Left, F);
  end;
  for K := 0 to High(Left) do
    SymbolicX.AppendExpr(Outs, LeftIntegral(Left[K], X));
  Result := SymbolicX.AddOf(Outs);
end;

{ ---- numbers ---- }

{ the integral from A to B, where both may be infinite, by the tanh-sinh rule:
  it does not need a value at the ends. False when it does not settle }
function TanhSinh(const F, X: TExpr; A, B: Double; Levels: Integer;
  out V: Double): Boolean;
var
  Level, K, Failed: Integer;
  H, T, S, Total, Last, Before, Sum_, LastSum, W: Double;
  Left, Right: Boolean;

  { F at the place of T, times the derivative of the place }
  function Term(T: Double): Double;
  var
    Q, P, D, Y: Double;
  begin
    Result := 0;
    Q := System.Pi / 2 * Math.Sinh(T);
    D := System.Pi / 2 * Math.Cosh(T);
    if Math.IsInfinite(A) and Math.IsInfinite(B) then
    begin
      { x = sinh(Q) }
      if System.Abs(Q) > 300 then
        Exit;
      P := Math.Sinh(Q);
      D := D * Math.Cosh(Q);
    end
    else if Math.IsInfinite(B) or Math.IsInfinite(A) then
    begin
      { x = A + exp(Q), or B - exp(Q) }
      if System.Abs(Q) > 300 then
        Exit;
      Y := System.Exp(Q);
      D := D * Y;
      if Math.IsInfinite(B) then
        P := A + Y
      else
        P := B - Y;
    end
    else
    begin
      { x = A + (B - A)/(1 + exp(-2*Q)), measured from the nearer end }
      if System.Abs(Q) > 300 then
        Exit;
      Y := 1 / (1 + System.Exp(2 * System.Abs(Q)));
      if Q < 0 then
        P := A + (B - A) * Y
      else
        P := B - (B - A) * Y;
      D := D * (B - A) * 2 * Y * (1 - Y);
      if (P = A) or (P = B) then
        Exit;
    end;
    if D = 0 then
      Exit;
    try
      Y := SymbolicX.Evaluate(F, X, P);
      if Math.IsNan(Y) or Math.IsInfinite(Y) then
        Inc(Failed)
      else
        Result := Y * D;
    except
      on ESymbolicError do
        Inc(Failed);
      on EMathError do
        Inc(Failed);
      on ECMathError do
        Inc(Failed);
    end;
  end;

begin
  Result := False;
  V := 0;
  Failed := 0;
  H := 1;
  Total := Term(0);
  Last := 0;
  Before := 0;
  LastSum := 0;
  Left := Math.IsInfinite(A);
  Right := Math.IsInfinite(B);
  T := 6.2;
  if Left or Right then
    T := 5.2;
  Sum_ := System.Abs(Total);
  for K := 1 to System.Trunc(T) do
  begin
    S := Term(K);
    W := Term(-K);
    Total := Total + S + W;
    Sum_ := Sum_ + System.Abs(S) + System.Abs(W);
  end;
  for Level := 1 to Levels do
  begin
    H := H / 2;
    for K := 1 to System.Trunc(T / H) do
      if Odd(K) then
      begin
        S := Term(K * H);
        W := Term(-K * H);
        Total := Total + S + W;
        Sum_ := Sum_ + System.Abs(S) + System.Abs(W);
      end;
    if (Failed > 40) or (Sum_ > 1e200) then
      Exit;
    V := Total * H;
    { three steps agree. So must the sums of the sizes: those of 1/x around 0
      grow and grow, while the sum itself is 0 }
    if (Level > 3) and (System.Abs(V - Last) <= 1e-9 * Sum_ * H) and
      (System.Abs(Last - Before) <= 1e-6 * Sum_ * H) and
      (System.Abs(Sum_ * H - LastSum) <= 1e-3 * LastSum) then
      Exit(True);
    Before := Last;
    Last := V;
    LastSum := Sum_ * H;
  end;
end;

{ in one piece, or in halves where the function has a corner }
function Quadrature(const F, X: TExpr; A, B: Double; out V: Double): Boolean;
var
  Calls: Integer;
  Size: Double;

  function Piece(A, B: Double; Depth: Integer; out V: Double): Boolean;
  var
    M, P, Q: Double;
  begin
    Inc(Calls);
    if TanhSinh(F, X, A, B, 6, V) then
    begin
      Size := Size + System.Abs(V);
      Exit(True);
    end;
    Result := False;
    if (Depth > 45) or (Calls > 160) then
      Exit;
    if Math.IsInfinite(A) and Math.IsInfinite(B) then
      M := 0
    else if Math.IsInfinite(A) then
      M := B - (1 + System.Abs(B))
    else if Math.IsInfinite(B) then
      M := A + (1 + System.Abs(A))
    else
      M := (A + B) / 2;
    if not Piece(A, M, Depth + 1, P) or not Piece(M, B, Depth + 1, Q) then
      Exit;
    V := P + Q;
    Result := True;
  end;

begin
  Calls := 0;
  Size := 0;
  Result := Piece(A, B, 0, V);
end;

{ the value of a limit; infinities included }
function LimitValue(const F: TExpr): Double;
begin
  if F.IsConstant('oo') then
    Exit(Math.Infinity);
  if F.IsConstant('-oo') then
    Exit(Math.NegInfinity);
  Result := SymbolicX.Evaluate(F);
end;

function NumericIntegral(const F, X, A, B: TExpr; out V: Double): Boolean;
var
  Low, Top: Double;
begin
  V := 0;
  Low := LimitValue(A);
  Top := LimitValue(B);
  if Low = Top then
    Exit(True);
  if Low < Top then
    Exit(Quadrature(F, X, Low, Top, V));
  Result := Quadrature(F, X, Top, Low, V);
  V := -V;
end;

function NIntegrate(const F, X, A, B: TExpr): Double;
begin
  CheckVariable(X);
  if not NumericIntegral(F, X, A, B, Result) then
    raise EIntegralError.Create('the integral of ' + F.ToString +
      ' does not converge, or too slowly');
end;

{ ---- limits ---- }

type
  { how a product grows: like Coeff*exp(Rate(x))*x**Power*log(x)**Logs }
  TGrowth = record
    Coeff: TExpr;
    { polynomials, the highest coefficient decides }
    Rate: TExpr;
    Power, Logs: TExpr;
    { a wave between two numbers: no limit of its own }
    Waves: Boolean;
  end;

function LimitTo(const F, X: TExpr; out R: TExpr): Boolean; forward;

{ the sign of the highest coefficient of the polynomial F for x to infinity; 0
  when it is not known }
function LeadingSign(const F, X: TExpr): Integer;
var
  C: TExprArray;
  S: TSigns;
begin
  Result := 0;
  if not PolyIn(F, X, C) or (Length(C) = 0) then
    Exit;
  S := SymbolicX.SignsOf(C[High(C)]);
  if S = [sgPositive] then
    Result := 1
  else if S = [sgNegative] then
    Result := -1;
end;

function GrowthOf(const F, X: TExpr; out G: TGrowth): Boolean; forward;

{ F, which grows like a power, added to what is in G: the higher power
  wins }
function AddGrowth(const F, X: TExpr; var G: TGrowth): Boolean;
var
  H: TGrowth;
  D: TExpr;
begin
  Result := False;
  if not GrowthOf(F, X, H) or not H.Rate.IsZero or not H.Logs.IsZero or
    H.Waves or (H.Power.Kind <> ekNumber) then
    Exit;
  D := H.Power - G.Power;
  if D.IsZero then
    G.Coeff := SymbolicPolys.Normal(G.Coeff + H.Coeff)
  else if not IsNegative(D) then
  begin
    G.Power := H.Power;
    G.Coeff := H.Coeff;
  end;
  Result := True;
end;

function GrowthOf(const F, X: TExpr; out G: TGrowth): Boolean;
var
  Args, C: TExprArray;
  B, N, L: TExpr;
  K, J: Integer;
  Inner: TGrowth;
  IsExp: Boolean;
begin
  Result := False;
  G.Coeff := One;
  G.Rate := SymbolicX.Whole(0);
  G.Power := SymbolicX.Whole(0);
  G.Logs := SymbolicX.Whole(0);
  G.Waves := False;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    if not SymbolicX.Has(Args[K], X) then
    begin
      G.Coeff := G.Coeff * Args[K];
      Continue;
    end;
    AsExponential(Args[K], X, IsExp, L);
    if IsExp then
    begin
      if not PolyIn(L, X, C) then
        Exit;
      G.Rate := G.Rate + L;
      Continue;
    end;
    SymbolicX.AsBaseExp(Args[K], B, N);
    if SymbolicX.Has(N, X) then
      Exit;
    if B.IsFunction('sin') or B.IsFunction('cos') then
    begin
      G.Waves := True;
      if IsNegative(N) or not (N.Kind = ekNumber) then
        Exit;
      Continue;
    end;
    if PolyIn(B, X, C) then
    begin
      G.Coeff := G.Coeff * SymbolicX.PowOf(C[High(C)], N);
      G.Power := G.Power + N * SymbolicX.Whole(High(C));
      Continue;
    end;
    if B.IsFunction('log') then
    begin
      if not GrowthOf(B.Arg(0), X, Inner) or not Inner.Rate.IsZero or
        not Inner.Logs.IsZero or Inner.Waves then
        Exit;
      if Inner.Power.IsZero then
      begin
        L := SymbolicX.Log(Inner.Coeff);
        if L.IsZero then
          Exit;
        G.Coeff := G.Coeff * SymbolicX.PowOf(L, N);
      end
      else
      begin
        G.Coeff := G.Coeff * SymbolicX.PowOf(Inner.Power, N);
        G.Logs := G.Logs + N;
      end;
      Continue;
    end;
    if B.Kind = ekFunction then
    begin
      if not LimitTo(B, X, L) or L.IsZero then
        Exit;
      G.Coeff := G.Coeff * SymbolicX.PowOf(L, N);
      Continue;
    end;
    if B.Kind = ekAdd then
    begin
      { a sum with roots: x + sqrt(x**2 + 1). Only terms that do not take
        each other away }
      C := SymbolicX.TermsOf(B);
      Inner := Default(TGrowth);
      Inner.Power := SymbolicX.Whole(-1000);
      Inner.Coeff := SymbolicX.Whole(0);
      for J := 0 to High(C) do
        if not AddGrowth(C[J], X, Inner) then
          Exit;
      if Inner.Coeff.IsZero then
        Exit;
      G.Coeff := G.Coeff * SymbolicX.PowOf(Inner.Coeff, N);
      G.Power := G.Power + Inner.Power * N;
      Continue;
    end;
    Exit;
  end;
  Result := True;
end;

{ the limit of one product; Fails when it is infinite }
function TermLimit(const F, X: TExpr; out R: TExpr): Boolean;
var
  G: TGrowth;
  S: Integer;
begin
  Result := False;
  if not SymbolicX.Has(F, X) then
  begin
    R := F;
    Exit(True);
  end;
  R := SymbolicX.Whole(0);
  if not GrowthOf(F, X, G) then
    Exit;
  if SymbolicX.Has(G.Rate, X) then
  begin
    S := LeadingSign(G.Rate, X);
    Exit(S < 0);
  end;
  G.Coeff := G.Coeff * SymbolicX.Exp(G.Rate);
  if not G.Power.IsZero then
    Exit(IsNegative(G.Power));
  if not G.Logs.IsZero then
    Exit(IsNegative(G.Logs));
  if G.Waves then
    Exit;
  R := G.Coeff;
  Result := True;
end;

{ the limit of F for X to infinity }
function LimitTo(const F, X: TExpr; out R: TExpr): Boolean;
var
  Terms, Args, Outs, Rest: TExprArray;
  G: TGrowth;
  T, Front, Inner, Power: TExpr;
  K, J, S: Integer;
begin
  Result := False;
  if (F.Kind = ekFunction) and not F.IsFunction('exp') then
  begin
    { atan(oo) is pi/2 }
    if LimitTo(F.Arg(0), X, T) then
    begin
      R := SymbolicX.Func(F.Name, T);
      Exit(not (R.IsConstant('zoo') or R.IsConstant('nan') or
        R.IsConstant('oo') or R.IsConstant('-oo')));
    end;
    if not GrowthOf(F.Arg(0), X, G) or G.Waves or
      SymbolicX.Has(G.Rate, X) then
      Exit;
    S := 0;
    if SymbolicX.SignsOf(G.Coeff) = [sgPositive] then
      S := 1
    else if IsNegative(G.Coeff) then
      S := -1;
    if S = 0 then
      Exit;
    case F.Name of
      'atan': R := SymbolicX.Whole(S) * SymbolicX.Pi / Two;
      'erf', 'tanh': R := SymbolicX.Whole(S);
    else
      Exit;
    end;
    Exit(True);
  end;
  Terms := SymbolicX.TermsOf(SymbolicPolys.ExpandMul(F));
  Outs := nil;
  Rest := nil;
  { the logarithms that go to infinity may cancel: Power is what is left of
    log(x) }
  Power := SymbolicX.Whole(0);
  for K := 0 to High(Terms) do
  begin
    if TermLimit(Terms[K], X, T) then
    begin
      SymbolicX.AppendExpr(Outs, T);
      Continue;
    end;
    Front := One;
    Inner := One;
    Args := SymbolicX.FactorsOf(Terms[K]);
    for J := 0 to High(Args) do
      if SymbolicX.Has(Args[J], X) then
        Inner := Inner * Args[J]
      else
        Front := Front * Args[J];
    if not Inner.IsFunction('log') or not GrowthOf(Inner.Arg(0), X, G) or
      not G.Logs.IsZero or G.Waves or SymbolicX.Has(G.Rate, X) then
    begin
      SymbolicX.AppendExpr(Rest, Terms[K]);
      Continue;
    end;
    Power := Power + Front * G.Power;
    SymbolicX.AppendExpr(Outs, Front * SymbolicX.Log(G.Coeff));
  end;
  if (Length(Rest) > 0) or not SymbolicPolys.Normal(Power).IsZero then
    Exit;
  R := SymbolicX.AddOf(Outs);
  Result := not (SymbolicX.Has(R, SymbolicX.ComplexInfinity) or
    SymbolicX.Has(R, SymbolicX.NotANumber));
end;

function IsInfinite(const F: TExpr): Boolean;
begin
  Result := F.IsConstant('oo') or F.IsConstant('-oo') or
    F.IsConstant('zoo') or F.IsConstant('nan');
end;

{ the value of F at the limit A, coming from the side Side (1: from above) }
function ValueAt(const F, X, A: TExpr; Side: Integer; out R: TExpr): Boolean;
var
  T, G: TExpr;
begin
  T := SymbolicX.Symbol('_l', [saPositive]);
  if A.IsConstant('oo') then
    Exit(LimitTo(SymbolicX.Subs(F, X, T), T, R));
  if A.IsConstant('-oo') then
    Exit(LimitTo(SymbolicX.Subs(F, X, -T), T, R));
  R := SymbolicX.Subs(F, X, A);
  Result := not (SymbolicX.Has(R, SymbolicX.ComplexInfinity) or
    SymbolicX.Has(R, SymbolicX.NotANumber) or SymbolicX.Has(R,
    SymbolicX.Infinity) or SymbolicX.Has(R, SymbolicX.NegativeInfinity));
  if Result then
    Exit;
  { x = A + 1/t }
  G := SymbolicPolys.ExpandLog(SymbolicPolys.Together(SymbolicX.Subs(F, X,
    A + SymbolicX.Whole(Side) * Inverse(T))));
  Result := LimitTo(G, T, R);
end;

{ the places between A and B where a tangent in F jumps from oo to -oo }
function TangentJumps(const F, X, A, B: TExpr; out Tangent: TExpr;
  out Places: TExprArray): Boolean;
var
  List: TExprArray;
  P, Q, W: TExpr;
  K, N, First, Last: Integer;
  Low, Top, V: Double;
begin
  Result := False;
  Places := nil;
  List := nil;
  Candidates(F, X, List);
  Tangent := SymbolicX.Whole(0);
  for K := 0 to High(List) do
    if List[K].IsFunction('tan') then
      Tangent := List[K];
  if Tangent.IsZero or not IsLinear(Tangent.Arg(0), X, P, Q) or
    not SymbolicX.IsConstantExpr(P) or not SymbolicX.IsConstantExpr(Q) or
    not SymbolicX.IsConstantExpr(A) or not SymbolicX.IsConstantExpr(B) or
    IsInfinite(A) or IsInfinite(B) or IsNegative(P) then
    Exit;
  Low := SymbolicX.Evaluate(P * A + Q) / System.Pi - 0.5;
  Top := SymbolicX.Evaluate(P * B + Q) / System.Pi - 0.5;
  First := Math.Ceil(Low + 1e-9);
  Last := Math.Floor(Top - 1e-9);
  if (Last < First) or (Last - First > 50) then
    Exit;
  for N := First to Last do
  begin
    W := (SymbolicX.Rational(2 * N + 1, 2) * SymbolicX.Pi - Q) / P;
    V := SymbolicX.Evaluate(W);
    if not Math.IsNan(V) then
      SymbolicX.AppendExpr(Places, W);
  end;
  Result := Length(Places) > 0;
end;

{ F(B) - F(A), with the jumps of tan between them }
function Difference(const F, X, A, B: TExpr; out R: TExpr): Boolean;
var
  Low, Top, Tangent, T, G, U, V: TExpr;
  Places: TExprArray;
  K, SideA, SideB: Integer;
begin
  Result := False;
  SideA := 1;
  SideB := -1;
  if IsNegative(B - A) then
  begin
    SideA := -1;
    SideB := 1;
  end;
  if TangentJumps(F, X, A, B, Tangent, Places) then
  begin
    { at an end the tangent may be infinite too }
    T := SymbolicX.Symbol('_l', [saPositive]);
    G := SymbolicX.Whole(0);
    for K := 0 to High(Places) do
    begin
      if not LimitTo(SymbolicX.Subs(SymbolicX.Subs(F, Tangent, T), X,
        Places[K]), T, U) or not LimitTo(SymbolicX.Subs(SymbolicX.Subs(F,
        Tangent, -T), X, Places[K]), T, V) then
        Exit;
      G := G + U - V;
    end;
  end
  else
    G := SymbolicX.Whole(0);
  if not ValueAt(F, X, A, SideA, Low) or not ValueAt(F, X, B, SideB,
    Top) then
    Exit;
  R := Top - Low + G;
  Result := True;
end;

{ whether V is the integral of F from A to B, in numbers: for some values of
  the other symbols }
function FitsInNumbers(const V, F, X, A, B: TExpr): Boolean;
const
  POINTS: array[0..4] of Double = (1.3132617, 0.7310586, 2.2360680,
    0.2784645, 1.7320508);
var
  Vars, Values: TExprArray;
  K, J, Good: Integer;
  N, W: Double;
  Q: TExpr;
begin
  Result := False;
  Vars := nil;
  Values := SymbolicX.FreeSymbols(SymbolicX.RawAdd([V, F, A, B]));
  for K := 0 to High(Values) do
    if Values[K] <> X then
      SymbolicX.AppendExpr(Vars, Values[K]);
  Good := 0;
  for K := 0 to High(POINTS) do
  begin
    Values := nil;
    for J := 0 to High(Vars) do
    begin
      { as fractions }
      Q := SymbolicX.Rational(System.Round(1000 * POINTS[(K + 3 * J) mod
        Length(POINTS)]) + 7 * J, 1000);
      if SymbolicX.IsWhole(Vars[J]) then
        Q := SymbolicX.Whole(K + J + 1);
      if not (sgPositive in SymbolicX.SignsOf(Vars[J])) then
        Q := -Q;
      SymbolicX.AppendExpr(Values, Q);
    end;
    try
      if NumericIntegral(SymbolicX.Subs(F, Vars, Values), X,
        SymbolicX.Subs(A, Vars, Values), SymbolicX.Subs(B, Vars, Values),
        N) then
      begin
        W := SymbolicX.Evaluate(SymbolicX.Subs(V, Vars, Values));
        if System.Abs(W - N) > 1e-6 * (System.Abs(W) + System.Abs(N)) +
          1e-9 then
          Exit;
        Inc(Good);
      end;
    except
      on ESymbolicError do ;
      on EMathError do ;
      on ECMathError do ;
    end;
    if Length(Vars) = 0 then
      Break;
  end;
  Result := Good > 0;
end;

{ Abs(P) with P = a*x + b somewhere in F }
function FindAbs(const F, X: TExpr; out P: TExpr): Boolean;
var
  K: Integer;
  A, B: TExpr;
begin
  if F.IsFunction('Abs') and IsLinear(F.Arg(0), X, A, B) then
  begin
    P := F.Arg(0);
    Exit(True);
  end;
  Result := False;
  for K := 0 to F.ArgCount - 1 do
    if FindAbs(F.Arg(K), X, P) then
      Exit(True);
end;

function Integrate(const F, X, A, B: TExpr): TExpr;
var
  G, S, P, C, D: TExpr;
  Low, Top, Middle: Double;
begin
  CheckVariable(X);
  if A = B then
    Exit(SymbolicX.Whole(0));
  if SymbolicX.IsConstantExpr(A) and SymbolicX.IsConstantExpr(B) and
    FindAbs(F, X, P) and IsLinear(P, X, C, D) and
    SymbolicX.IsConstantExpr(P - C * X) and SymbolicX.IsConstantExpr(C) then
  begin
    { Abs(x) is -x below 0 and x above }
    Low := LimitValue(A);
    Top := LimitValue(B);
    D := -D / C;
    Middle := LimitValue(D);
    if IsNegative(C) then
      P := -P;
    G := SymbolicX.Subs(F, SymbolicX.RawFunc('Abs', P), P);
    S := SymbolicX.Subs(F, SymbolicX.RawFunc('Abs', P), -P);
    if Middle <= Math.Min(Low, Top) then
      G := Integrate(G, X, A, B)
    else if Middle >= Math.Max(Low, Top) then
      G := Integrate(S, X, A, B)
    else if Low < Top then
      G := Integrate(S, X, A, D) + Integrate(G, X, D, B)
    else
      G := Integrate(G, X, A, D) + Integrate(S, X, D, B);
    if not HasIntegral(G) then
      Exit(G);
  end;
  Result := SymbolicX.RawIntegral(F, X, A, B);
  if SymbolicX.Has(A, X) or SymbolicX.Has(B, X) or
    not CheckedAnti(F, X, G) then
    Exit;
  try
    if not Difference(G, X, A, B, S) or not FitsInNumbers(S, F, X, A,
      B) then
      Exit;
    G := SymbolicSimplify.Simplify(S);
    if (SymbolicX.CountOps(G) < SymbolicX.CountOps(S)) and
      SymbolicSimplify.SameValue(G, S) then
      S := G;
    Result := S;
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
end;

end.
