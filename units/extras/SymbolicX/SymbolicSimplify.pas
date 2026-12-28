unit SymbolicSimplify;

{ SymbolicSimplify - shorter forms of the expressions of SymbolicX, after
  sympy.simplify (sympy 1.14.0, Copyright (c) 2006-2023 SymPy Development
  Team, BSD licence, LICENSE-sympy.txt; units/extras).

    SymbolicSimplify.Simplify(ParseExpr('sin(x)**2 + cos(x)**2'))    1
    SymbolicSimplify.Simplify(ParseExpr('(x**2 - 1)/(x - 1)'))       x + 1
    SymbolicSimplify.RadSimp(ParseExpr('1/(1 + sqrt(2))'))      -1 + sqrt(2)

  Simplify goes the way of sympy's simplify(): it makes several forms and
  keeps the one with the fewest operations. TrigSimp works another way than
  sympy's: sines and cosines become the variables of a polynomial with the
  rule sin**2 + cos**2 = 1, and the result is written as powers, as factors
  and with sums of angles; the shortest form wins. So the form of a result can
  be another than sympy's, the value is the same.

  Differences: no special functions (gamma, Bessel, ...), no nsimplify,
  and no ratio or measure to choose. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, BigNum, Fractions, CMath, SymbolicX, SymbolicPolys;

{ simplify() }
function Simplify(const F: TExpr): TExpr;
{ trigsimp(): rules for sin, cos, tan, sinh, cosh, ... }
function TrigSimp(const F: TExpr): TExpr;
{ powsimp(): powers of one base or, where it is certain, with one exponent are
  put together: exp(x)*exp(y) is exp(x + y) }
function PowSimp(const F: TExpr): TExpr;
{ logcombine(): log(x) + log(y) is log(x*y) where it is certain, or always
  with Force }
function LogCombine(const F: TExpr; Force: Boolean = False): TExpr;
{ radsimp(): no square roots below the line }
function RadSimp(const F: TExpr): TExpr;
{ sqrtdenest(): sqrt(3 + 2*sqrt(2)) is 1 + sqrt(2) }
function SqrtDenest(const F: TExpr): TExpr;
{ factor_terms(): what all terms have in common is taken out }
function FactorTerms(const F: TExpr): TExpr;
{ signsimp(): x - y and y - x are written with the same sum in products }
function SignSimp(const F: TExpr): TExpr;
{ whether A and B have the same value, whatever they look like. When the
  rules do not decide it, both are computed at some points, for real values of
  the symbols: True then means that they agree at all of them }
function SameValue(const A, B: TExpr): Boolean;

{ ---- for the units of this directory ---- }

{ at how many of some points F has the value 0, up to rounding, and at how
  many it has another one; points without a value do not count }
procedure CountZeros(const F: TExpr; out Zeros, Others: Integer);
{ 0 for certain by the rules for fractions, trigonometric functions, exp and
  log }
function IsZeroForm(const F: TExpr): Boolean;
{ F as Above/Below, without putting a sum together }
procedure SplitProduct(const F: TExpr; out Above, Below: TExpr);
{ sinh, cosh, tanh and coth written with exp }
function HyperToExp(const F: TExpr): TExpr;
{ tan, cot, sec, csc, tanh and coth written with sin, cos, sinh and cosh }
function TrigToSine(const F: TExpr): TExpr;

implementation

type
  TComplexArray = array of TComplex;

const
  { sines and cosines of more parts or of a higher power are left alone }
  MAX_ANGLE = 12;
  MAX_TRIG_TERMS = 400;

function One: TExpr; inline;
begin
  Result := SymbolicX.Whole(1);
end;

function MinusOne: TExpr; inline;
begin
  Result := SymbolicX.Whole(-1);
end;

function Inverse(const F: TExpr): TExpr; inline;
begin
  Result := SymbolicX.PowOf(F, SymbolicX.Whole(-1));
end;

{ the one that is written with fewer operations; A when they are equal }
function Shorter(const A, B: TExpr): TExpr;
begin
  if SymbolicX.CountOps(B) < SymbolicX.CountOps(A) then
    Result := B
  else
    Result := A;
end;

procedure SplitProduct(const F: TExpr; out Above, Below: TExpr);
var
  Args, Up, Down: TExprArray;
  B, X, C, R: TExpr;
  K: Integer;
begin
  Up := nil;
  Down := nil;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    if Args[K].Kind = ekNumber then
    begin
      SymbolicX.AppendExpr(Up, SymbolicX.Number(Args[K].Value.Num));
      SymbolicX.AppendExpr(Down, SymbolicX.Number(Args[K].Value.Den));
      Continue;
    end;
    SymbolicX.AsBaseExp(Args[K], B, X);
    SymbolicX.AsCoeffMul(X, C, R);
    if (C.Kind = ekNumber) and C.Value.Num.Negative then
      SymbolicX.AppendExpr(Down, SymbolicX.PowOf(B, -X))
    else
      SymbolicX.AppendExpr(Up, Args[K]);
  end;
  if (Length(Up) = 2) and (Up[1].Kind = ekAdd) then
    Above := SymbolicX.KeepCoeff(Up[0], Up[1])
  else
    Above := SymbolicX.MulOf(Up);
  Below := SymbolicX.MulOf(Down);
end;

{ ---- signs ---- }

function IsOdd(const F: TExpr): Boolean;
begin
  Result := not (F / SymbolicX.Whole(2)).IsInteger;
end;

function SignRule(const F: TExpr; out R: TExpr): Boolean;
var
  Args: TExprArray;
  B, X: TExpr;
  K: Integer;
  Minus: Boolean;
begin
  Result := False;
  if not (F.Kind in [ekMul, ekPow]) then
    Exit;
  Args := SymbolicX.FactorsOf(F);
  Minus := False;
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, X);
    if (B.Kind = ekAdd) and X.IsInteger and
      SymbolicX.CouldExtractMinus(B) then
    begin
      { (y - x)**3 is -(x - y)**3 }
      Args[K] := SymbolicX.PowOf(-B, X);
      if IsOdd(X) then
        Minus := not Minus;
      Result := True;
    end;
  end;
  if not Result then
    Exit;
  R := SymbolicX.MulOf(Args);
  if Minus then
    R := -R;
end;

function SignSimp(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @SignRule);
end;

{ ---- FactorTerms ---- }

{ as_content_primitive(clear=False): the positive number in front }
procedure ContentPrimitive(const F: TExpr; out C, P: TExpr);
var
  Args, List: TExprArray;
  A, B, X: TExpr;
  Q: TFraction;
  K: Integer;
  Plain: Boolean;
begin
  C := One;
  P := F;
  case F.Kind of
    ekNumber:
      if not F.IsZero then
      begin
        C := SymbolicX.Number(Fractions.FractionAbs(F.Value));
        P := F / C;
      end;
    ekAdd:
      begin
        Args := SymbolicX.TermsOf(F);
        for K := 0 to High(Args) do
        begin
          ContentPrimitive(Args[K], A, B);
          Args[K] := SymbolicX.KeepCoeff(A, B);
        end;
        P := SymbolicX.AddOf(Args);
        if P.Kind <> ekAdd then
          Exit;
        Q := SymbolicPolys.SumContent(P, P);
        if not Fractions.FractionIsInteger(Q) and (P.Kind = ekAdd) then
        begin
          { x/2 + 1 stays, x/2 + y/2 is (x + y)/2 }
          A := Inverse(SymbolicX.Number(Q.Den));
          List := SymbolicX.TermsOf(P);
          Plain := False;
          for K := 0 to High(List) do
          begin
            List[K] := SymbolicX.MulOf([A, List[K]]);
            SymbolicX.AsCoeffMul(List[K], B, X);
            Plain := Plain or B.IsInteger;
          end;
          if Plain then
          begin
            P := SymbolicX.AddOf(List);
            Q := Fractions.FractionBig(Q.Num, BigNum.BigFromInt64(1));
          end;
        end;
        C := SymbolicX.Number(Q);
      end;
    ekMul:
      begin
        Args := SymbolicX.FactorsOf(F);
        for K := 0 to High(Args) do
        begin
          ContentPrimitive(Args[K], A, B);
          C := C * A;
          Args[K] := B;
        end;
        P := SymbolicX.MulOf(Args);
      end;
    ekPow:
      if F.Arg(1).IsInteger and not (F.Arg(0).Kind = ekNumber) then
      begin
        ContentPrimitive(F.Arg(0), A, B);
        C := SymbolicX.PowOf(A, F.Arg(1));
        P := SymbolicX.PowOf(B, F.Arg(1));
      end;
  end;
end;

{ WithSign: -(x + y) stays a product }
function FactorTermsOf(const F: TExpr; WithSign: Boolean): TExpr;
var
  C, P: TExpr;
  Args: TExprArray;
  K: Integer;
  Negative: Boolean;
begin
  if (F.ArgCount = 0) or (F.Kind = ekIntegral) then
    Exit(F);
  if F.Kind in [ekPow, ekFunction] then
  begin
    Args := nil;
    SetLength(Args, F.ArgCount);
    for K := 0 to High(Args) do
      Args[K] := FactorTermsOf(F.Arg(K), WithSign);
    Exit(SymbolicX.Rebuild(F, Args));
  end;
  ContentPrimitive(F, C, P);
  if P.Kind = ekAdd then
  begin
    Args := SymbolicX.TermsOf(P);
    Negative := True;
    for K := 0 to High(Args) do
    begin
      Args[K] := FactorTermsOf(Args[K], WithSign);
      Negative := Negative and not Args[K].IsAdd and
        SymbolicX.CouldExtractMinus(Args[K]);
    end;
    if Negative then
    begin
      C := -C;
      for K := 0 to High(Args) do
        Args[K] := -Args[K];
    end;
    P := SymbolicPolys.GcdTerms(Args, False, False);
  end
  else if P.ArgCount > 0 then
  begin
    Args := nil;
    SetLength(Args, P.ArgCount);
    for K := 0 to High(Args) do
      Args[K] := FactorTermsOf(P.Arg(K), WithSign);
    P := SymbolicX.Rebuild(P, Args);
  end;
  if WithSign and (C = MinusOne) and (P.Kind = ekAdd) then
    Result := SymbolicX.RawMul([C, P])
  else
    Result := SymbolicX.KeepCoeff(C, P);
end;

function FactorTerms(const F: TExpr): TExpr;
begin
  Result := FactorTermsOf(F, True);
end;

{ ---- powers ---- }

function PowRule(const F: TExpr; out R: TExpr): Boolean;
var
  Args, Bases, Exps: TExprArray;
  B, X, C, T: TExpr;
  K, J: Integer;
  Plain: Boolean;
begin
  Result := False;
  if F.Kind <> ekMul then
    Exit;
  Args := SymbolicX.FactorsOf(F);
  Bases := nil;
  Exps := nil;
  { one base: exp(x)*exp(y) }
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, X);
    J := High(Bases);
    while (J >= 0) and (Bases[J] <> B) do
      Dec(J);
    if J < 0 then
    begin
      SymbolicX.AppendExpr(Bases, B);
      SymbolicX.AppendExpr(Exps, X);
    end
    else
      Exps[J] := Exps[J] + X;
  end;
  { one exponent: 2**x*3**x is 6**x, for bases that are not negative }
  for K := 0 to High(Bases) do
  begin
    if Exps[K].IsInteger or ([sgNegative, sgOther] *
      SymbolicX.SignsOf(Bases[K]) <> []) or Bases[K].IsOne then
      Continue;
    for J := K + 1 to High(Bases) do
    begin
      if [sgNegative, sgOther] * SymbolicX.SignsOf(Bases[J]) <> [] then
        Continue;
      T := Exps[J] / Exps[K];
      { sqrt(2)*sqrt(3) is no longer than sqrt(6), and Mul does it }
      Plain := (Exps[K].Kind = ekNumber) and (Bases[K].Kind = ekNumber) and
        (Bases[J].Kind = ekNumber);
      if (T.IsOne or (T = MinusOne)) and not Plain and
        not Bases[J].IsConstant('E') and not Bases[K].IsConstant('E') then
      begin
        Bases[K] := Bases[K] * SymbolicX.PowOf(Bases[J], T);
        Bases[J] := One;
      end;
    end;
  end;
  for K := 0 to High(Bases) do
  begin
    { 1/2**x is 2**(-x) }
    if (Bases[K].Kind = ekNumber) and (BigNum.BigBitLength(
      Bases[K].Value.Num) = 1) and
      not Bases[K].Value.Num.Negative and
      not Bases[K].IsOne and not Exps[K].IsInteger then
    begin
      Bases[K] := Inverse(Bases[K]);
      Exps[K] := -Exps[K];
    end;
    { 2*2**x is 2**(x + 1) only when that is shorter }
    Args[K] := SymbolicX.PowOf(Bases[K], Exps[K]);
  end;
  SetLength(Args, Length(Bases));
  C := SymbolicX.MulOf(Args);
  Result := C <> F;
  R := C;
end;

function PowSimp(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @PowRule);
end;

{ exp(x + y) is exp(x)*exp(y) }
function PowExpandRule(const F: TExpr; out R: TExpr): Boolean;
var
  B, X: TExpr;
  Args: TExprArray;
  K: Integer;
begin
  Result := False;
  if (F.Kind <> ekPow) and not F.IsFunction('exp') then
    Exit;
  SymbolicX.AsBaseExp(F, B, X);
  if X.Kind <> ekAdd then
    Exit;
  Args := SymbolicX.TermsOf(X);
  for K := 0 to High(Args) do
    Args[K] := SymbolicX.PowOf(B, Args[K]);
  R := SymbolicX.MulOf(Args);
  Result := True;
end;

{ ---- logarithms ---- }

threadvar
  ForceLogs: Boolean;

{ log(x) with an x that may go under another logarithm }
function IsGoodLog(const F: TExpr): Boolean;
begin
  Result := F.IsFunction('log') and (ForceLogs or
    SymbolicX.IsPositive(F.Arg(0)));
end;

function LogCombineRule(const F: TExpr; out R: TExpr): Boolean;
type
  TGroup = record
    Coeff, Inner: TExpr;
    Count: Integer;
  end;
var
  Terms, Args, Others, Fronts, Powers: TExprArray;
  Groups: array of TGroup;
  L, C: TExpr;
  K, J, Logs, Found: Integer;
begin
  Result := False;
  if not (F.Kind in [ekAdd, ekMul]) then
    Exit;
  Groups := nil;
  Others := nil;
  Terms := SymbolicX.TermsOf(F);
  for K := 0 to High(Terms) do
  begin
    { Fronts*log(Inner**Powers) }
    Fronts := nil;
    Powers := nil;
    Logs := 0;
    L := One;
    Args := SymbolicX.FactorsOf(Terms[K]);
    for J := 0 to High(Args) do
      if IsGoodLog(Args[J]) then
      begin
        Inc(Logs);
        L := Args[J].Arg(0);
      end
      else if (Args[J].Kind = ekNumber) and Args[J].Value.Num.Negative then
      begin
        SymbolicX.AppendExpr(Fronts, MinusOne);
        SymbolicX.AppendExpr(Powers, -Args[J]);
      end
      { 1/log(2) is better off in front than as an exponent }
      else if SymbolicX.HasFunction(Args[J], 'log') then
        SymbolicX.AppendExpr(Fronts, Args[J])
      else if SymbolicX.IsReal(Args[J]) or (ForceLogs and
        (sgOther in SymbolicX.SignsOf(Args[J])) and
        not SymbolicX.Has(Args[J], SymbolicX.I)) then
        SymbolicX.AppendExpr(Powers, Args[J])
      else
        SymbolicX.AppendExpr(Fronts, Args[J]);
    if Logs <> 1 then
    begin
      SymbolicX.AppendExpr(Others, Terms[K]);
      Continue;
    end;
    C := SymbolicX.MulOf(Fronts);
    L := SymbolicX.PowOf(L, SymbolicX.MulOf(Powers));
    Found := -1;
    for J := 0 to High(Groups) do
      if (Groups[J].Coeff = C) or (Groups[J].Coeff = -C) then
        Found := J;
    if Found < 0 then
    begin
      Found := Length(Groups);
      SetLength(Groups, Found + 1);
      Groups[Found].Coeff := C;
      Groups[Found].Inner := One;
      Groups[Found].Count := 0;
    end;
    if Groups[Found].Coeff <> C then
      L := Inverse(L);
    Groups[Found].Inner := Groups[Found].Inner * L;
    Inc(Groups[Found].Count);
  end;
  if Length(Groups) = 0 then
    Exit;
  { one logarithm of any value goes with those of positive ones }
  if (Length(Others) = 1) and Others[0].IsFunction('log') then
    for K := 0 to High(Groups) do
      if Groups[K].Coeff.IsOne then
      begin
        Groups[K].Inner := Groups[K].Inner * Others[0].Arg(0);
        Others := nil;
        Break;
      end;
  for K := 0 to High(Groups) do
  begin
    { -log(1/x) is log(x) }
    if SymbolicX.CouldExtractMinus(Groups[K].Coeff) then
    begin
      SplitProduct(Groups[K].Inner, L, C);
      if L.IsOne or (Groups[K].Count > 1) then
      begin
        Groups[K].Coeff := -Groups[K].Coeff;
        Groups[K].Inner := Inverse(Groups[K].Inner);
      end;
    end;
    SymbolicX.AppendExpr(Others, SymbolicX.MulOf([Groups[K].Coeff,
      SymbolicX.Log(Groups[K].Inner)]));
  end;
  R := SymbolicX.AddOf(Others);
  Result := R <> F;
end;

function LogCombine(const F: TExpr; Force: Boolean): TExpr;
begin
  ForceLogs := Force;
  Result := SymbolicX.MapExpr(F, @LogCombineRule);
end;

{ ---- roots ---- }

function DenestRule(const F: TExpr; out R: TExpr): Boolean;
var
  Terms: TExprArray;
  A, B, C, D, S: TExpr;
  Minus: Boolean;
begin
  { sqrt(A + B), where A and D = sqrt(A**2 - B**2) are fractions, is
    sqrt((A + D)/2) + sqrt((A - D)/2), with - for a negative B }
  Result := False;
  if (F.Kind <> ekPow) or (F.Arg(1).Kind <> ekNumber) or
    (F.Arg(0).Kind <> ekAdd) or
    (BigNum.BigToString(F.Arg(1).Value.Den) <> '2') then
    Exit;
  Terms := SymbolicX.TermsOf(F.Arg(0));
  if Length(Terms) <> 2 then
    Exit;
  A := Terms[0];
  B := Terms[1];
  { B may be I*b: then it is the root of a complex number }
  C := B;
  if SymbolicX.Has(B, SymbolicX.I) then
    C := -SymbolicX.I * B
  else if not SymbolicX.IsPositive(F.Arg(0)) then
    Exit;
  Minus := SymbolicX.SignsOf(C) = [sgNegative];
  if (A.Kind <> ekNumber) or not (B * B).IsNumber then
    Exit;
  C := A * A - B * B;
  if not C.IsNumber or C.Value.Num.Negative then
    Exit;
  D := SymbolicX.Sqrt(C);
  if not D.IsNumber then
    Exit;
  S := SymbolicX.Sqrt((A + D) / SymbolicX.Whole(2));
  C := SymbolicX.Sqrt((A - D) / SymbolicX.Whole(2));
  if Minus then
    C := -C;
  R := SymbolicPolys.Expand(SymbolicX.PowOf(S + C, SymbolicX.Whole(2) *
    F.Arg(1)));
  Result := True;
end;

function SqrtDenest(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @DenestRule);
end;

{ multiplies Num and Den until Den has no odd power of a square root g with
  g**2 = p, and with Symbols neither of sqrt(x) }
procedure RootsAway(const Ring: TPolyRing; Symbols: Boolean; var Num,
  Den: TPoly);
var
  V, K: Integer;
  Swap, M: TPoly;
  Odd: Boolean;
begin
  for V := 0 to High(Ring.Gens) do
  begin
    if (Ring.Gens[V].RelPower <> 2) and not (Symbols and
      (Ring.Gens[V].RelPower = 0) and (Ring.Gens[V].Root = 2) and
      Ring.Gens[V].Tail.IsOne and (Length(Den.Mons) > 1)) then
      Continue;
    { the denominator with -g for g }
    Swap := Default(TPoly);
    Odd := False;
    for K := 0 to High(Den.Mons) do
    begin
      M := Default(TPoly);
      SetLength(M.Mons, 1);
      SetLength(M.Coeffs, 1);
      M.Mons[0] := Den.Mons[K];
      M.Coeffs[0] := Den.Coeffs[K];
      if System.Odd(SymbolicPolys.PolyDegree(M, V)) then
      begin
        M := SymbolicPolys.PolyNeg(M);
        Odd := True;
      end;
      Swap := SymbolicPolys.PolyAdd(Swap, M);
    end;
    if not Odd then
      Continue;
    Num := SymbolicPolys.Reduce(SymbolicPolys.PolyMul(Num, Swap), Ring);
    Den := SymbolicPolys.Reduce(SymbolicPolys.PolyMul(Den, Swap), Ring);
    if SymbolicPolys.PolyIsZero(Den) then
      raise EPolyError.Create('division by zero');
    { x - sqrt(y) would go out of x**2 - y again }
    if Ring.Gens[V].RelPower = 2 then
      SymbolicPolys.LowestTerms(Num, Den);
  end;
end;

{ the fraction F without roots below the line; F itself when there are none }
function RadFraction(const F: TExpr): TExpr;
var
  Ring: TPolyRing;
  Num, Den: TPoly;
  A, B, C: TExpr;
begin
  Result := F;
  if not (F.Kind in [ekMul, ekPow]) then
    Exit;
  SplitProduct(F, A, B);
  if (B.Kind in [ekNumber, ekSymbol, ekConstant]) then
    Exit;
  try
    Ring := SymbolicPolys.MakeRing([A, B]);
    SymbolicPolys.ToFraction(B, Ring, Den, Num);
    RootsAway(Ring, True, Num, Den);
    C := SymbolicPolys.FromPoly(Den, Ring);
    if C = B then
      Exit;
    { all that is above the line, multiplied out }
    A := SymbolicPolys.Expand(A * SymbolicPolys.FromPoly(Num, Ring));
    if C.Kind = ekNumber then
      { (sqrt(3) + sqrt(5))/2 }
      Result := SymbolicPolys.GcdTerms(SymbolicX.TermsOf(A / C))
    else
      Result := A * Inverse(C);
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
end;

function RadSimp(const F: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
begin
  Result := RadFraction(F);
  if (Result.ArgCount = 0) or (Result.Kind = ekIntegral) or (Result <> F) then
    Exit;
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    Args[K] := RadSimp(F.Arg(K));
  Result := SymbolicX.Rebuild(F, Args);
end;

{ ---- sines and cosines ---- }

type
  { the part of an angle that all angles have a whole number of times }
  TAngle = record
    { Tail of the terms, and 1/Den as their unit }
    Tail: TExpr;
    Den: TBigNum;
    Hyper: Boolean;
    Unit_: TExpr;
    { the symbols that stand for its sine and cosine }
    S, C: TExpr;
  end;
  TAngles = array of TAngle;

{ sin and cos (sinh and cosh) for the others: tan(x) is sin(x)/cos(x) }
function ToSineRule(const F: TExpr; out R: TExpr): Boolean;
var
  X: TExpr;
begin
  Result := F.Kind = ekFunction;
  if not Result then
    Exit;
  X := F.Arg(0);
  case F.Name of
    'tan': R := SymbolicX.Sin(X) / SymbolicX.Cos(X);
    'cot': R := SymbolicX.Cos(X) / SymbolicX.Sin(X);
    'sec': R := Inverse(SymbolicX.Cos(X));
    'csc': R := Inverse(SymbolicX.Sin(X));
    'tanh': R := SymbolicX.Sinh(X) / SymbolicX.Cosh(X);
    'coth': R := SymbolicX.Cosh(X) / SymbolicX.Sinh(X);
  else
    Result := False;
  end;
end;

function TrigToSine(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @ToSineRule);
end;

{ sin(x)/cos(x) is tan(x), cos(x)/sin(x) is 1/tan(x) }
function ToTanRule(const F: TExpr; out R: TExpr): Boolean;
var
  Args: TExprArray;
  Bases, Exps: TExprArray;
  K, J: Integer;
  A, B, M: TBigNum;
  T: TExpr;
  Name: string;
begin
  Result := False;
  if F.Kind <> ekMul then
    Exit;
  Args := SymbolicX.FactorsOf(F);
  Bases := nil;
  Exps := nil;
  SetLength(Bases, Length(Args));
  SetLength(Exps, Length(Args));
  for K := 0 to High(Args) do
    SymbolicX.AsBaseExp(Args[K], Bases[K], Exps[K]);
  for K := 0 to High(Bases) do
  begin
    if Bases[K].IsFunction('sin') then
      Name := 'cos'
    else if Bases[K].IsFunction('sinh') then
      Name := 'cosh'
    else
      Continue;
    if not Exps[K].IsInteger then
      Continue;
    for J := 0 to High(Bases) do
      if Bases[J].IsFunction(Name) and Exps[J].IsInteger and
        (Bases[J].Arg(0) = Bases[K].Arg(0)) and
        (Exps[J].Value.Num.Negative <> Exps[K].Value.Num.Negative) then
      begin
        A := Exps[K].Value.Num;
        B := BigNum.BigNeg(Exps[J].Value.Num);
        { the one nearer to 0 }
        M := A;
        if BigNum.BigCompare(BigNum.BigAbs(B), BigNum.BigAbs(A)) < 0 then
          M := B;
        T := SymbolicX.Number(M);
        Exps[K] := Exps[K] - T;
        Exps[J] := Exps[J] + T;
        Name := StringReplace(Name, 'cos', 'tan', []);
        SymbolicX.AppendExpr(Args, SymbolicX.PowOf(SymbolicX.Func(Name,
          Bases[K].Arg(0)), T));
        Result := True;
        Break;
      end;
  end;
  if not Result then
    Exit;
  for K := 0 to High(Bases) do
    Args[K] := SymbolicX.PowOf(Bases[K], Exps[K]);
  R := SymbolicX.MulOf(Args);
end;

function IsTrigName(const Name: string; out Hyper: Boolean): Boolean;
begin
  Hyper := (Name = 'sinh') or (Name = 'cosh');
  Result := Hyper or (Name = 'sin') or (Name = 'cos');
end;

{ the angles inside of F, also of its powers, but not what is inside of other
  functions; False when there are none }
function CollectAngles(const F: TExpr; var List: TAngles): Boolean;
var
  K, J: Integer;
  Hyper: Boolean;
  Terms: TExprArray;
  C, T: TExpr;
  Q, M, G: TBigNum;
begin
  Result := False;
  if (F.Kind = ekFunction) and IsTrigName(F.Name, Hyper) then
  begin
    Terms := SymbolicX.TermsOf(F.Arg(0));
    for K := 0 to High(Terms) do
    begin
      SymbolicX.AsCoeffMul(Terms[K], C, T);
      if C.Kind <> ekNumber then
      begin
        C := One;
        T := Terms[K];
      end;
      J := High(List);
      while (J >= 0) and not ((List[J].Tail = T) and
        (List[J].Hyper = Hyper)) do
        Dec(J);
      if J < 0 then
      begin
        J := Length(List);
        SetLength(List, J + 1);
        List[J].Tail := T;
        List[J].Hyper := Hyper;
        List[J].Den := C.Value.Den;
      end
      else
      begin
        G := BigNum.BigGCD(List[J].Den, C.Value.Den);
        BigNum.BigFloorDivMod(C.Value.Den, G, Q, M);
        List[J].Den := BigNum.BigMul(List[J].Den, Q);
      end;
    end;
    Exit(True);
  end;
  if (F.Kind in [ekAdd, ekMul]) or ((F.Kind = ekPow) and
    F.Arg(1).IsInteger) then
    for K := 0 to F.ArgCount - 1 do
      Result := CollectAngles(F.Arg(K), List) or Result;
end;

{ the sine and the cosine of N times the angle, as polynomials in S and C }
procedure MultipleAngle(const A: TAngle; N: Integer; out S, C: TExpr);
var
  K: Integer;
  S1, S2, C2, D: TExpr;
begin
  S := SymbolicX.Whole(0);
  C := One;
  S1 := A.S;
  if N < 0 then
    S1 := -S1;
  { sin(a + b) and cos(a + b), or those of sinh and cosh }
  D := MinusOne;
  if A.Hyper then
    D := One;
  for K := 1 to System.Abs(N) do
  begin
    S2 := SymbolicPolys.Expand(S * A.C + C * S1);
    C2 := SymbolicPolys.Expand(C * A.C + D * S * S1);
    S := S2;
    C := C2;
  end;
end;

{ F with the symbols of the angles for its sines and cosines }
function ToAngleSymbols(const F: TExpr; const List: TAngles): TExpr;
var
  K, J, N: Integer;
  Hyper: Boolean;
  Terms, Args: TExprArray;
  C, T, S1, C1, S2, C2, D, W: TExpr;
begin
  Result := F;
  if (F.Kind = ekFunction) and IsTrigName(F.Name, Hyper) then
  begin
    Terms := SymbolicX.TermsOf(F.Arg(0));
    S1 := SymbolicX.Whole(0);
    C1 := One;
    D := MinusOne;
    if Hyper then
      D := One;
    for K := 0 to High(Terms) do
    begin
      SymbolicX.AsCoeffMul(Terms[K], C, T);
      if C.Kind <> ekNumber then
      begin
        C := One;
        T := Terms[K];
      end;
      J := High(List);
      while not ((List[J].Tail = T) and (List[J].Hyper = Hyper)) do
        Dec(J);
      C := C * SymbolicX.Number(List[J].Den);
      if BigNum.BigCompare(BigNum.BigAbs(C.Value.Num),
        BigNum.BigFromInt64(MAX_ANGLE)) > 0 then
        raise EPolyLimit.Create('too large a multiple of an angle');
      N := BigNum.BigToInt64(C.Value.Num);
      MultipleAngle(List[J], N, S2, C2);
      W := S1 * C2 + C1 * S2;
      C1 := C1 * C2 + D * S1 * S2;
      S1 := W;
    end;
    if (F.Name = 'sin') or (F.Name = 'sinh') then
      Result := S1
    else
      Result := C1;
    Exit;
  end;
  if (F.Kind in [ekAdd, ekMul]) or ((F.Kind = ekPow) and
    F.Arg(1).IsInteger) then
  begin
    Args := nil;
    SetLength(Args, F.ArgCount);
    for K := 0 to High(Args) do
      Args[K] := ToAngleSymbols(F.Arg(K), List);
    Result := SymbolicX.Rebuild(F, Args);
  end;
end;

function FromAngleSymbols(const F: TExpr; const List: TAngles): TExpr;
var
  Old, New: TExprArray;
  K: Integer;
begin
  Old := nil;
  New := nil;
  for K := 0 to High(List) do
  begin
    SymbolicX.AppendExpr(Old, List[K].S);
    SymbolicX.AppendExpr(Old, List[K].C);
    if List[K].Hyper then
    begin
      SymbolicX.AppendExpr(New, SymbolicX.Sinh(List[K].Unit_));
      SymbolicX.AppendExpr(New, SymbolicX.Cosh(List[K].Unit_));
    end
    else
    begin
      SymbolicX.AppendExpr(New, SymbolicX.Sin(List[K].Unit_));
      SymbolicX.AppendExpr(New, SymbolicX.Cos(List[K].Unit_));
    end;
  end;
  Result := SymbolicX.Subs(F, Old, New);
end;

{ the polynomial with sums of angles for products of sines and cosines:
  sin(x)*cos(x) is sin(2*x)/2 }
function SumsOfAngles(const F: TExpr; const List: TAngles): TExpr;
type
  { Coeff*(sin or cos of Trig)*(sinh or cosh of Hyper) }
  TPart = record
    Coeff, Trig, Hyper: TExpr;
    TrigSine, HyperSine: Boolean;
  end;
  TParts = array of TPart;
var
  Terms, Args, Outs: TExprArray;
  Parts: TParts;
  Rest, B, X: TExpr;
  K, J, M, N: Integer;
  Sine: Boolean;

  procedure Times(const A: TAngle; Sine: Boolean);
  var
    Next: TParts;
    P, Q: Integer;
    Half, U: TExpr;
    IsSine, Both: Boolean;
  begin
    Half := SymbolicX.Rational(1, 2);
    if Length(Parts) * 2 > MAX_TRIG_TERMS then
      raise EPolyLimit.Create('too many terms');
    Next := nil;
    SetLength(Next, 2 * Length(Parts));
    U := A.Unit_;
    for P := 0 to High(Parts) do
    begin
      Next[2 * P] := Parts[P];
      Next[2 * P + 1] := Parts[P];
      IsSine := Parts[P].TrigSine;
      if A.Hyper then
        IsSine := Parts[P].HyperSine;
      Both := IsSine and Sine;
      for Q := 2 * P to 2 * P + 1 do
      begin
        Next[Q].Coeff := Next[Q].Coeff * Half;
        { sin(a)*sin(b) = (cos(a - b) - cos(a + b))/2,
          sinh(a)*sinh(b) = (cosh(a + b) - cosh(a - b))/2,
          sin(a)*cos(b) = (sin(a + b) + sin(a - b))/2,
          cos(a)*sin(b) = (sin(a + b) - sin(a - b))/2 }
        if (Both and ((Q = 2 * P) <> A.Hyper)) or
          (not IsSine and Sine and (Q = 2 * P + 1)) then
          Next[Q].Coeff := -Next[Q].Coeff;
        if A.Hyper then
        begin
          if Q = 2 * P then
            Next[Q].Hyper := Next[Q].Hyper + U
          else
            Next[Q].Hyper := Next[Q].Hyper - U;
          Next[Q].HyperSine := IsSine <> Sine;
        end
        else
        begin
          if Q = 2 * P then
            Next[Q].Trig := Next[Q].Trig + U
          else
            Next[Q].Trig := Next[Q].Trig - U;
          Next[Q].TrigSine := IsSine <> Sine;
        end;
      end;
    end;
    Parts := Next;
  end;

begin
  Outs := nil;
  Terms := SymbolicX.TermsOf(F);
  for K := 0 to High(Terms) do
  begin
    Rest := One;
    Parts := nil;
    SetLength(Parts, 1);
    Parts[0].Coeff := One;
    Parts[0].Trig := SymbolicX.Whole(0);
    Parts[0].Hyper := SymbolicX.Whole(0);
    Parts[0].TrigSine := False;
    Parts[0].HyperSine := False;
    Args := SymbolicX.FactorsOf(Terms[K]);
    for J := 0 to High(Args) do
    begin
      SymbolicX.AsBaseExp(Args[J], B, X);
      M := High(List);
      while (M >= 0) and (List[M].S <> B) and (List[M].C <> B) do
        Dec(M);
      if M < 0 then
      begin
        Rest := Rest * Args[J];
        Continue;
      end;
      Sine := List[M].S = B;
      for N := 1 to BigNum.BigToInt64(X.Value.Num) do
        Times(List[M], Sine);
    end;
    for J := 0 to High(Parts) do
    begin
      if Parts[J].TrigSine then
        B := SymbolicX.Sin(Parts[J].Trig)
      else
        B := SymbolicX.Cos(Parts[J].Trig);
      if Parts[J].HyperSine then
        X := SymbolicX.Sinh(Parts[J].Hyper)
      else
        X := SymbolicX.Cosh(Parts[J].Hyper);
      SymbolicX.AppendExpr(Outs, SymbolicX.MulOf([Parts[J].Coeff, Rest, B,
        X]));
    end;
    if Length(Outs) > MAX_TRIG_TERMS then
      raise EPolyLimit.Create('too many terms');
  end;
  Result := SymbolicX.AddOf(Outs);
end;

{ how many sines, cosines, ... there are }
function CountTrig(const F: TExpr): Integer;
var
  K: Integer;
begin
  Result := 0;
  if F.Kind = ekFunction then
    case F.Name of
      'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'sinh', 'cosh', 'tanh',
        'coth': Result := 1;
    end;
  for K := 0 to F.ArgCount - 1 do
    Inc(Result, CountTrig(F.Arg(K)));
end;

{ the shorter one, first by the number of sines and cosines }
procedure Better(var Best: TExpr; const F: TExpr);
var
  A, B: Integer;
begin
  A := CountTrig(F);
  B := CountTrig(Best);
  if (A < B) or ((A = B) and (SymbolicX.CountOps(F) <
    SymbolicX.CountOps(Best))) then
    Best := F;
end;

var
  { makes the names of the symbols for the angles different }
  AngleNames: Integer;

function TrigShorter(const F: TExpr): TExpr;
var
  List: TAngles;
  G, Best, H: TExpr;
  Ring: TPolyRing;
  N0, D0, Num, Den, Sq: TPoly;
  K, V, W, Form, Serial: Integer;
  SIndex, CIndex: array of Integer;
  All: TExprArray;

  { the shortest way to write the polynomial }
  function BestForm(const P: TPoly): TExpr;
  var
    A, B: TExpr;
  begin
    A := SymbolicPolys.FromPoly(P, Ring);
    Result := FromAngleSymbols(A, List);
    try
      B := SymbolicPolys.Factor(A);
      Better(Result, FromAngleSymbols(B, List));
    except
      on EPolyLimit do ;
    end;
    try
      B := SumsOfAngles(A, List);
      Better(Result, B);
      Better(Result, SymbolicPolys.Factor(B));
    except
      on EPolyLimit do ;
      on EPolyError do ;
    end;
  end;

  procedure TryForm;
  var
    A, B, Q: TExpr;
    Args: TExprArray;
    J: Integer;
  begin
    A := BestForm(Num);
    B := BestForm(Den);
    Q := SymbolicX.MulOf([A, Inverse(B)]);
    Better(Best, Q);
    Better(Best, SymbolicX.MapExpr(Q, @ToTanRule));
    if SymbolicPolys.PolyIsOne(Den) then
      Exit;
    { every term over the denominator for itself }
    Args := SymbolicX.TermsOf(SymbolicPolys.FromPoly(Num, Ring));
    if Length(Args) > 12 then
      Exit;
    B := SymbolicPolys.FromPoly(Den, Ring);
    for J := 0 to High(Args) do
      Args[J] := SymbolicPolys.Cancel(Args[J] * Inverse(B));
    Q := FromAngleSymbols(SymbolicX.AddOf(Args), List);
    Better(Best, Q);
    Better(Best, SymbolicX.MapExpr(Q, @ToTanRule));
  end;

begin
  Best := F;
  Better(Best, SymbolicX.MapExpr(F, @ToTanRule));
  G := SymbolicX.MapExpr(F, @ToSineRule);
  Better(Best, G);
  List := nil;
  if not CollectAngles(G, List) or (Length(List) > 5) then
    Exit(Best);
  Serial := InterlockedIncrement(AngleNames);
  for K := 0 to High(List) do
  begin
    List[K].Unit_ := List[K].Tail * Inverse(SymbolicX.Number(List[K].Den));
    List[K].S := SymbolicX.Symbol(Format('_s%d_%d', [K, Serial]));
    List[K].C := SymbolicX.Symbol(Format('_c%d_%d', [K, Serial]));
  end;
  try
    H := ToAngleSymbols(G, List);
    { with all symbols, also those that H does not have }
    All := nil;
    for K := 0 to High(List) do
    begin
      SymbolicX.AppendExpr(All, List[K].S);
      SymbolicX.AppendExpr(All, List[K].C);
    end;
    Ring := SymbolicPolys.MakeRing([H, SymbolicX.AddOf(All)]);
    SIndex := nil;
    CIndex := nil;
    SetLength(SIndex, Length(List));
    SetLength(CIndex, Length(List));
    for K := 0 to High(List) do
    begin
      SIndex[K] := -1;
      CIndex[K] := -1;
      for V := 0 to High(Ring.Gens) do
      begin
        if Ring.Gens[V].Expr = List[K].S then
          SIndex[K] := V;
        if Ring.Gens[V].Expr = List[K].C then
          CIndex[K] := V;
      end;
    end;
    SymbolicPolys.ToFraction(H, Ring, N0, D0);
    { Form 0: no higher power of a cosine, 1: of a sine, 2 and 3: the same,
      and none at all below the line }
    for Form := 0 to 3 do
    begin
      for K := 0 to High(List) do
      begin
        if (SIndex[K] < 0) or (CIndex[K] < 0) then
          Continue;
        V := CIndex[K];
        W := SIndex[K];
        if Odd(Form) then
        begin
          V := SIndex[K];
          W := CIndex[K];
        end;
        Ring.Gens[W].RelPower := 0;
        Ring.Gens[V].RelPower := 2;
        Sq := SymbolicPolys.PolyPow(SymbolicPolys.PolyVar(W), 2);
        { cos**2 = 1 - sin**2, sin**2 = 1 - cos**2, cosh**2 = 1 + sinh**2,
          sinh**2 = cosh**2 - 1 }
        if not List[K].Hyper then
          Sq := SymbolicPolys.PolyNeg(Sq);
        if List[K].Hyper and Odd(Form) then
          Ring.Gens[V].RelPoly := SymbolicPolys.PolyAdd(Sq,
            SymbolicPolys.PolyFromInt(-1))
        else
          Ring.Gens[V].RelPoly := SymbolicPolys.PolyAdd(Sq,
            SymbolicPolys.PolyFromInt(1));
      end;
      Num := SymbolicPolys.Reduce(N0, Ring);
      Den := SymbolicPolys.Reduce(D0, Ring);
      if SymbolicPolys.PolyIsZero(Den) then
        raise EPolyError.Create('division by zero');
      SymbolicPolys.LowestTerms(Num, Den);
      if Form >= 2 then
      begin
        if SymbolicPolys.PolyIsOne(Den) then
          Break;
        RootsAway(Ring, False, Num, Den);
      end;
      if SymbolicPolys.PolyIsZero(Num) then
        Exit(SymbolicX.Whole(0));
      TryForm;
    end;
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
  Result := Best;
end;

{ exp(x) + exp(-x) is 2*cosh(x) }
function ExpPairRule(const F: TExpr; out R: TExpr): Boolean;
var
  Terms: TExprArray;
  K, J: Integer;
  A, B, H: TExpr;
  TwoX: TExpr;

  { the exponent of the only exp in T, and what stands before it }
  function ExpOf(const T: TExpr; out Front, X: TExpr): Boolean;
  var
    Args: TExprArray;
    M: Integer;
  begin
    Result := False;
    Args := SymbolicX.FactorsOf(T);
    for M := 0 to High(Args) do
      if Args[M].IsFunction('exp') and not Result then
      begin
        Result := True;
        X := Args[M].Arg(0);
        Args[M] := One;
      end;
    if Result then
      Front := SymbolicX.MulOf(Args);
  end;

var
  FA, FB, XA, XB: TExpr;
begin
  Result := False;
  if F.Kind <> ekAdd then
    Exit;
  Terms := SymbolicX.TermsOf(F);
  for K := 0 to High(Terms) do
  begin
    A := Terms[K];
    if not ExpOf(A, FA, XA) then
      Continue;
    for J := K + 1 to High(Terms) do
    begin
      B := Terms[J];
      if not ExpOf(B, FB, XB) or (XA <> -XB) then
        Continue;
      TwoX := XA;
      if SymbolicX.CouldExtractMinus(XA) then
      begin
        TwoX := XB;
        FB := FA;
        FA := FA * MinusOne;
        ExpOf(B, FA, XB);
      end;
      if FA = FB then
        H := SymbolicX.Cosh(TwoX)
      else if FA = -FB then
        H := SymbolicX.Sinh(TwoX)
      else
        Continue;
      Terms[K] := SymbolicX.MulOf([SymbolicX.Whole(2), FA, H]);
      Terms[J] := SymbolicX.Whole(0);
      Result := True;
      Break;
    end;
  end;
  if Result then
    R := SymbolicX.AddOf(Terms);
end;

{ sinh, cosh and tanh written with exp }
function ToExpRule(const F: TExpr; out R: TExpr): Boolean;
var
  A, B: TExpr;
begin
  Result := (F.Kind = ekFunction) and ((F.Name = 'sinh') or
    (F.Name = 'cosh') or (F.Name = 'tanh') or (F.Name = 'coth'));
  if not Result then
    Exit;
  A := SymbolicX.Exp(F.Arg(0));
  B := SymbolicX.Exp(-F.Arg(0));
  case F.Name of
    'sinh': R := (A - B) / SymbolicX.Whole(2);
    'cosh': R := (A + B) / SymbolicX.Whole(2);
    'tanh': R := (A - B) / (A + B);
    'coth': R := (A + B) / (A - B);
  end;
end;

{ all trigonometric functions written with exp, for SameValue }
function AllToExpRule(const F: TExpr; out R: TExpr): Boolean;
var
  A, B: TExpr;
begin
  if ToExpRule(F, R) then
    Exit(True);
  Result := (F.Kind = ekFunction) and ((F.Name = 'sin') or
    (F.Name = 'cos'));
  if not Result then
    Exit;
  A := SymbolicX.RawFunc('exp', SymbolicPolys.Expand(SymbolicX.I *
    F.Arg(0)));
  B := SymbolicX.RawFunc('exp', SymbolicPolys.Expand(-SymbolicX.I *
    F.Arg(0)));
  if F.Name = 'cos' then
    R := (A + B) / SymbolicX.Whole(2)
  else
    R := (B - A) * SymbolicX.I / SymbolicX.Whole(2);
end;

function HyperToExp(const F: TExpr): TExpr;
begin
  Result := SymbolicX.MapExpr(F, @ToExpRule);
end;

function HasHyper(const F: TExpr): Boolean;
begin
  Result := SymbolicX.HasFunction(F, 'sinh') or
    SymbolicX.HasFunction(F, 'cosh') or SymbolicX.HasFunction(F, 'tanh') or
    SymbolicX.HasFunction(F, 'coth');
end;

{ (exp(2*x) - 1)/(exp(2*x) + 1) is tanh(x): exp(x) + 1 is
  2*exp(x/2)*cosh(x/2) }
function ExpSumRule(const F: TExpr; out R: TExpr): Boolean;
var
  Args, Terms: TExprArray;
  B, X, A, C, U: TExpr;
  K, J: Integer;
begin
  Result := False;
  if not (F.Kind in [ekMul, ekPow]) then
    Exit;
  Args := SymbolicX.FactorsOf(F);
  for K := 0 to High(Args) do
  begin
    SymbolicX.AsBaseExp(Args[K], B, X);
    if (B.Kind <> ekAdd) or not X.IsInteger or (B.ArgCount <> 2) then
      Continue;
    Terms := SymbolicX.TermsOf(B);
    for J := 0 to 1 do
    begin
      A := Terms[J];
      C := A / Terms[1 - J];
      if C.Kind = ekMul then
      begin
        if C.Arg(0) <> MinusOne then
          Continue;
        C := -C;
      end;
      if not C.IsFunction('exp') then
        Continue;
      U := C.Arg(0);
      if SymbolicX.CouldExtractMinus(U) then
        Continue;
      C := SymbolicX.Exp(U / SymbolicX.Whole(2)) * SymbolicX.Whole(2) *
        Terms[1 - J];
      if A / Terms[1 - J] = SymbolicX.Exp(U) then
        C := C * SymbolicX.Cosh(U / SymbolicX.Whole(2))
      else
        C := -C * SymbolicX.Sinh(U / SymbolicX.Whole(2));
      Args[K] := SymbolicX.PowOf(C, X);
      Result := True;
      Break;
    end;
  end;
  if Result then
    R := PowSimp(SymbolicX.MulOf(Args));
end;

{ exptrigsimp() }
function ExpTrigSimp(const F: TExpr): TExpr;
var
  G: TExpr;
begin
  Result := F;
  if HasHyper(F) then
    try
      G := PowSimp(SymbolicPolys.Cancel(SymbolicX.MapExpr(F, @ToExpRule)));
      Result := Shorter(Result, G);
      Result := Shorter(Result, SymbolicPolys.Expand(G));
    except
      on EPolyLimit do ;
      on EPolyError do ;
    end;
  Result := Shorter(Result, SymbolicX.MapExpr(Result, @ExpPairRule));
  G := SymbolicX.MapExpr(SymbolicX.MapExpr(Result, @ExpSumRule), @ToTanRule);
  Result := Shorter(Result, G);
  Result := Shorter(Result, SymbolicX.MapExpr(Result, @ToTanRule));
end;

function TrigSimp(const F: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;

  { what is inside of roots, exponents and functions first }
  function Inside(const G: TExpr): TExpr;
  var
    Args: TExprArray;
    K: Integer;
  begin
    if G.ArgCount = 0 then
      Exit(G);
    Args := nil;
    SetLength(Args, G.ArgCount);
    for K := 0 to High(Args) do
      if (G.Kind in [ekAdd, ekMul]) or ((G.Kind = ekPow) and
        G.Arg(1).IsInteger) then
        Args[K] := Inside(G.Arg(K))
      else
        Args[K] := TrigSimp(G.Arg(K));
    Result := SymbolicX.Rebuild(G, Args);
  end;

begin
  if (F.ArgCount = 0) or (CountTrig(F) = 0) then
    Exit(F);
  if F.Kind = ekIntegral then
    Exit(F);
  Result := Inside(F);
  if CountTrig(Result) = 0 then
    Exit;
  Result := TrigShorter(Result);
  { a factor for itself }
  if Result.Kind = ekMul then
  begin
    Args := SymbolicX.FactorsOf(Result);
    for K := 0 to High(Args) do
      if Args[K].Kind <> ekNumber then
        Args[K] := TrigShorter(Args[K]);
    Better(Result, SymbolicX.MulOf(Args));
  end;
end;

{ ---- Simplify ---- }

{ what is inside of functions first }
function SimplifyInside(const F: TExpr): TExpr;
var
  Args: TExprArray;
  K: Integer;
begin
  if (F.ArgCount = 0) or (F.Kind = ekIntegral) then
    Exit(F);
  Args := nil;
  SetLength(Args, F.ArgCount);
  for K := 0 to High(Args) do
    if F.Kind = ekFunction then
      Args[K] := Simplify(F.Arg(K))
    else
      Args[K] := SimplifyInside(F.Arg(K));
  Result := SymbolicX.Rebuild(F, Args);
end;

{ together(deep=True) }
function DeepRule(const F: TExpr; out R: TExpr): Boolean;
begin
  Result := F.Kind = ekAdd;
  if Result then
  begin
    R := SymbolicPolys.Together(F);
    Result := R <> F;
  end;
end;

{ 2*(x + 1) is 2*x + 2 }
function HollowRule(const F: TExpr; out R: TExpr): Boolean;
begin
  Result := (F.Kind = ekMul) and (F.ArgCount = 2) and
    (F.Arg(0).Kind = ekNumber) and (F.Arg(1).Kind = ekAdd);
  if Result then
    R := SymbolicX.MulOf([F.Arg(0), F.Arg(1)]);
end;

{ the numbers with square roots below the line are taken away }
function NumbersUp(const F: TExpr): TExpr;
var
  Num, Den, W, A, B: TExpr;
begin
  Result := F;
  SplitProduct(F, Num, Den);
  if (Den.Kind <> ekAdd) or not SymbolicX.IsConstantExpr(Den) then
    Exit;
  W := RadSimp(Inverse(Den));
  SplitProduct(W, A, B);
  if not A.IsOne then
    Result := SymbolicPolys.Expand(Num * A) * Inverse(B);
end;

function Simplify(const F: TExpr): TExpr;
var
  G, A, B, C, S: TExpr;
begin
  if F.ArgCount = 0 then
    Exit(F);
  if F.Kind = ekIntegral then
    Exit(F);
  G := SimplifyInside(SignSimp(F));
  if not (G.Kind in [ekAdd, ekMul, ekPow]) and
    not G.IsFunction('exp') then
    Exit(G);
  try
    G := PowSimp(G);
    ContentPrimitive(G, C, S);
    G := SymbolicX.MulOf([C, S]);
    A := SymbolicPolys.Cancel(G);
    A := Shorter(A, SymbolicPolys.Cancel(SymbolicPolys.Expand(A)));
    B := Shorter(SymbolicX.MapExpr(G, @DeepRule),
      SymbolicX.MapExpr(A, @DeepRule));
    G := Shorter(Shorter(B, A), G);
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
  G := FactorTermsOf(G, False);
  if CountTrig(G) > 0 then
    G := TrigSimp(G);
  if SymbolicX.HasFunction(G, 'log') then
    G := Shorter(SymbolicPolys.ExpandLog(G), LogCombine(G));
  S := Shorter(PowSimp(G), G);
  try
    S := Shorter(S, SymbolicPolys.Cancel(S));
  except
    on EPolyLimit do ;
    on EPolyError do ;
  end;
  S := Shorter(Shorter(S, FactorTermsOf(S, False)),
    SymbolicX.MapExpr(SymbolicPolys.ExpandMul(S), @PowExpandRule));
  if (CountTrig(S) > 0) or SymbolicX.HasFunction(S, 'exp') then
    S := ExpTrigSimp(S);
  G := SymbolicX.MapExpr(S, @HollowRule);
  G := NumbersUp(G);
  if SymbolicX.CouldExtractMinus(G) then
  begin
    SplitProduct(G, A, B);
    { -x/(-y) }
    if not B.IsOne then
      G := SignSimp(SymbolicX.MulOf([-A, Inverse(-B)]));
  end;
  if 10 * SymbolicX.CountOps(G) > 17 * SymbolicX.CountOps(F) then
    G := F;
  Result := G;
end;

{ ---- SameValue ---- }

function IsZeroForm(const F: TExpr): Boolean;
var
  G: TExpr;
begin
  if F.IsZero then
    Exit(True);
  if SymbolicPolys.IsZeroFraction(F) then
    Exit(True);
  try
    G := SymbolicX.MapExpr(F, @ToSineRule);
    G := SymbolicX.MapExpr(G, @AllToExpRule);
    G := SymbolicPolys.ExpandLog(G);
    Result := SymbolicPolys.IsZeroFraction(G);
  except
    on EPolyLimit do
      Result := False;
    on EPolyError do
      Result := False;
  end;
end;

const
  { some values with nothing in common, in the order of use }
  POINTS: array[0..11] of Double = (0.7310586, 1.3132617, -0.5671433,
    2.2360680, -1.7320508, 0.2784645, 3.1622777, -2.6457513, 0.9159656,
    -0.4142136, 1.6180340, 4.1231056);

{ the values of the symbols Vars at the point number K }
procedure SetPoint(K: Integer; const Vars: TExprArray;
  out V: TComplexArray);
var
  J: Integer;
  W: Double;
  Signs: TSigns;
begin
  V := nil;
  SetLength(V, Length(Vars));
  for J := 0 to High(Vars) do
  begin
    W := POINTS[(K + 5 * J) mod Length(POINTS)] + 0.0137 * J;
    Signs := SymbolicX.SignsOf(Vars[J]);
    if not (sgNegative in Signs) then
      W := System.Abs(W)
    else if not (sgPositive in Signs) then
      W := -System.Abs(W);
    if SymbolicX.IsWhole(Vars[J]) then
      W := System.Round(W * 2);
    V[J] := CMath.ComplexFrom(W, 0);
  end;
end;

function IsFiniteValue(const Z: TComplex): Boolean;
begin
  Result := not (Math.IsNan(Z.Re) or Math.IsNan(Z.Im) or
    Math.IsInfinite(Z.Re) or Math.IsInfinite(Z.Im)) and
    (System.Abs(Z.Re) + System.Abs(Z.Im) < 1e100);
end;

{ the sum of Terms and of their sizes, for the point V; False when there is no
  value }
function SumAt(const Terms, Vars: TExprArray; const V: TComplexArray;
  out Total: TComplex; out Size: Double): Boolean;
var
  K: Integer;
  Z: TComplex;
begin
  Result := False;
  Total := CMath.ComplexFrom(0, 0);
  Size := 0;
  try
    for K := 0 to High(Terms) do
    begin
      Z := SymbolicX.EvaluateComplex(Terms[K], Vars, V);
      if not IsFiniteValue(Z) then
        Exit;
      Total.Re := Total.Re + Z.Re;
      Total.Im := Total.Im + Z.Im;
      Size := Size + System.Abs(Z.Re) + System.Abs(Z.Im);
    end;
    Result := True;
  except
    { a division by zero, or a value that is too large }
    on ESymbolicError do ;
    on EMathError do ;
    on ECMathError do ;
  end;
end;

procedure CountZeros(const F: TExpr; out Zeros, Others: Integer);
var
  Vars, Terms: TExprArray;
  V: TComplexArray;
  Total: TComplex;
  Size: Double;
  K: Integer;
begin
  Zeros := 0;
  Others := 0;
  Vars := SymbolicX.FreeSymbols(F);
  Terms := SymbolicX.TermsOf(F);
  for K := 0 to High(POINTS) do
  begin
    SetPoint(K, Vars, V);
    if SumAt(Terms, Vars, V, Total, Size) then
      if System.Abs(Total.Re) + System.Abs(Total.Im) > 1e-9 * Size then
        Inc(Others)
      else
        Inc(Zeros);
    if Length(Vars) = 0 then
      Break;
  end;
end;

function SameValue(const A, B: TExpr): Boolean;
var
  Vars, ListA, ListB: TExprArray;
  V: TComplexArray;
  X, Y: TComplex;
  K, Good: Integer;
  SizeA, SizeB: Double;
begin
  if IsZeroForm(A - B) then
    Exit(True);
  Result := False;
  Vars := SymbolicX.FreeSymbols(SymbolicX.RawAdd([A, B]));
  ListA := SymbolicX.TermsOf(A);
  ListB := SymbolicX.TermsOf(B);
  Good := 0;
  for K := 0 to High(POINTS) do
  begin
    SetPoint(K, Vars, V);
    if SumAt(ListA, Vars, V, X, SizeA) and SumAt(ListB, Vars, V, Y,
      SizeB) then
    begin
      if System.Abs(X.Re - Y.Re) + System.Abs(X.Im - Y.Im) > 1e-9 *
        (SizeA + SizeB) then
        Exit;
      Inc(Good);
    end;
    if Length(Vars) = 0 then
      Break;
  end;
  Result := Good > 0;
end;

end.
